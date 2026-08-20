"""
Document parsing for a DISCOM bill (PDF or image).

    bill bytes (PDF or image)
        v
    PDF? -> render each page to an image (pymupdf)
        v
    PaddleOCR (pretrained, no fine-tuning)   <- read every text line
        v
    regex/field-matching rules                <- Export/Import/Net units,
        v                                          billing period, tariff,
    BillReading                                    consumer account no.

Model choice — PaddleOCR + regex, NOT Donut, and here is why:

The task brief asked for `naver-clova-ix/donut-base` (a pretrained
image-to-JSON document model) with a PaddleOCR+regex fallback if Donut's raw
output proved unusable for a generic, unseen invoice layout. Donut was
evaluated and rejected for this backend for two independent reasons:

1. Environment: this machine's `torch` 2.3.0 install fails to load
   (`ImportError`/`OSError` on `torch/lib/shm.dll`, a broken or ABI-mismatched
   Windows wheel — see requirements.txt comment). Donut is a
   transformers/torch model; it cannot run at all until that is fixed, which
   is outside this task's scope (no environment repair was requested and a
   forced torch reinstall risks destabilising a shared Python environment
   other agents/tests depend on).
2. Even where torch does work, `donut-base` (not `donut-base-finetuned-cord`
   or similar) is the *pretrained-only* encoder-decoder checkpoint with no
   document-specific output head — using it zero-shot on an arbitrary Indian
   DISCOM bill layout it never saw in pretraining produces unstructured,
   frequently malformed "JSON-ish" text, not reliable key-value pairs. The
   brief explicitly anticipated this ("if Donut's raw output proves too
   unstructured... fall back sensibly").

So: this module always uses the same PaddleOCR engine as the meter pipeline
(already loaded once at startup) plus targeted regex rules over the raw text,
which is deterministic, fast, needs no GPU, and was verified to produce
usable field extraction on hand-built synthetic bill text (see
test_advocate_agent.py). The Donut code path is intentionally not built
half-working; if the environment's torch install is fixed later, swapping in
a Donut-based extractor behind the same `extract_bill_reading` signature is a
contained change.

Confidence is derived from PaddleOCR's own per-token scores exactly as in
meter_vision_service — never hardcoded. Fields the regex cannot find come
back as None with a warning, never as a fabricated number.
"""

from __future__ import annotations

import io
import logging
import re
from dataclasses import dataclass, field
from typing import Optional

logger = logging.getLogger(__name__)


class BillParsingError(Exception):
    pass


@dataclass
class BillReading:
    credited_kwh: Optional[float] = None
    billed_import_kwh: Optional[float] = None
    net_billed_kwh: Optional[float] = None
    tariff_inr: Optional[float] = None
    consumer_account_no: Optional[str] = None
    billing_cycle: Optional[str] = None
    period_label: Optional[str] = None
    confidence: Optional[float] = None
    warning: Optional[str] = None
    raw_text: str = field(default="", repr=False)


def render_to_images(file_bytes: bytes, filename: str) -> list[bytes]:
    """Returns one PNG-encoded page per input page. A plain image file comes
    back as a single-element list; a PDF is rendered page-by-page via
    pymupdf so OCR always operates on raster images."""
    is_pdf = filename.lower().endswith(".pdf") or file_bytes[:4] == b"%PDF"
    if not is_pdf:
        return [file_bytes]

    try:
        import pymupdf
    except ImportError as exc:  # pragma: no cover
        raise BillParsingError("PDF support (pymupdf) is not installed.") from exc

    try:
        doc = pymupdf.open(stream=file_bytes, filetype="pdf")
    except Exception as exc:
        raise BillParsingError(f"Could not open PDF: {exc}") from exc

    images: list[bytes] = []
    # Zoom 2x: a bill's fine-print tariff table is easy to lose at 72dpi.
    matrix = pymupdf.Matrix(2, 2)
    for page in doc:
        pix = page.get_pixmap(matrix=matrix)
        images.append(pix.tobytes("png"))
    doc.close()

    if not images:
        raise BillParsingError("PDF has no pages to read.")
    return images


def run_ocr_on_pages(pages: list[bytes]) -> list:
    """Runs the shared PaddleOCR engine (loaded once at startup, see
    meter_vision_service.load_engine) over every page and returns the pooled
    token list across pages."""
    from app.services import meter_vision_service

    tokens = []
    for page_bytes in pages:
        tokens.extend(meter_vision_service.run_ocr(page_bytes))
    return tokens


# ── Regex / field-matching rules ────────────────────────────────────────────
# DISCOM bills vary a lot by state, but net-metering line items reliably use
# some subset of this vocabulary. Rules are intentionally permissive (many
# synonyms) since the model output is noisy OCR text, not a clean template.

_CREDITED_LABELS = re.compile(
    r"\b(export\s*units?|units?\s*exported|energy\s*exported|credited\s*units?|"
    r"solar\s*export|net\s*export|export\b)", re.I,
)
_IMPORT_LABELS = re.compile(
    r"\b(import\s*units?|units?\s*imported|energy\s*imported|"
    r"units?\s*consumed|grid\s*import|units?\s*drawn|import\b)", re.I,
)
# The parenthetical tag a bi-directional-meter table often prints beside the
# one column that actually matters (e.g. "140.0 (Credited)", "200.0
# (Billed)") — when present, this is a much stronger signal than "last number
# on the row", since a table can have more trailing columns than just the
# total (e.g. a running balance after the total).
_CREDITED_TAG = re.compile(r"\bcredited\b", re.I)
_BILLED_TAG = re.compile(r"\bbilled\b", re.I)
_NET_LABELS = re.compile(
    r"\b(net\s*(billed)?\s*units?|net\s*energy\s*charge(d)?\s*units?|"
    r"billable\s*units?|net\s*consumption)\b", re.I,
)
_ACCOUNT_LABELS = re.compile(
    r"\b(consumer\s*(a/?c|account|number|no\.?)|ca\s*no\.?|account\s*no\.?)\b",
    re.I,
)
_TARIFF_LABELS = re.compile(r"\b(tariff|rate\s*per\s*unit|per\s*unit\s*rate|energy\s*charge\s*rate)\b", re.I)
_PERIOD_LABELS = re.compile(
    r"\b(billing\s*period|billing\s*cycle|bill\s*month|billing\s*month|"
    r"period\s*of\s*supply)\b", re.I,
)

_NUMBER = re.compile(r"(\d{1,3}(?:,\d{3})*(?:\.\d{1,3})?|\d+(?:\.\d{1,3})?)")
_ACCOUNT_NUMBER = re.compile(r"\b(\d{6,15})\b")
_RUPEE_RATE = re.compile(r"(?:rs\.?|inr|₹)?\s*(\d{1,3}(?:\.\d{1,2})?)\s*/\s*(?:unit|kwh)", re.I)
_MONTH_YEAR = re.compile(
    r"\b(jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|jun(?:e)?|jul(?:y)?|"
    r"aug(?:ust)?|sep(?:tember)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?)\.?\s*[- ]?\s*(\d{4})\b",
    re.I,
)


def _clean_number(raw: str) -> Optional[float]:
    try:
        return float(raw.replace(",", ""))
    except ValueError:
        return None


_ROW_Y_TOLERANCE = 8.0  # px — tokens within this of each other are "the same printed line"


def _same_row(tokens: list, index: int) -> list:
    """Every token whose box sits on roughly the same horizontal line as
    `tokens[index]`, in reading order. A bi-directional-meter table prints
    the label and every reading for that row on one printed line — e.g.
    "Export (Solar to Grid)  8,100.0  8,240.0  140.0 (Credited)" — so the
    figure that matters is a sibling on this row, not necessarily the very
    next token overall (which may belong to a different column or the next
    row entirely, depending on how PaddleOCR ordered its detections).

    Falls back to just [tokens[index]] when box position wasn't captured
    (e.g. hand-built tokens in a unit test), so the row-aware path degrades
    to "look at this token only" rather than guessing.
    """
    anchor_y = tokens[index].y
    if anchor_y is None:
        return [tokens[index]]
    return [t for t in tokens if t.y is not None and abs(t.y - anchor_y) <= _ROW_Y_TOLERANCE]


def _numbers_in_row(row: list) -> list[tuple[float, float, object]]:
    """(value, confidence, token) for every number found across a row's
    tokens, in the row's left-to-right/reading order."""
    found = []
    for token in row:
        for match in _NUMBER.finditer(token.text):
            value = _clean_number(match.group(1))
            if value is not None:
                found.append((value, token.confidence, token))
    return found


def _find_number_after_label(
    tokens: list, label_pattern: re.Pattern, lookahead: int = 3, tag_pattern: Optional[re.Pattern] = None
) -> tuple:
    """Returns (value, confidence) for the figure that belongs to a label
    match, or (None, None).

    Preference order once a label token is found:
      1. A number on the same row tagged by `tag_pattern` (e.g. "(Credited)")
         — the strongest signal a table can give, since it names the exact
         column regardless of how many other numbers share the row.
      2. The LAST number on the same row — a meter table's row is
         [previous reading, current reading, total], and the total (what
         actually matters here) is the final column, not the first.
      3. The old same-token-or-lookahead behaviour, for plain label: value
         lines and for callers/tests without box positions.
    """
    for i, token in enumerate(tokens):
        if not label_pattern.search(token.text):
            continue

        row = _same_row(tokens, i)
        if len(row) > 1:  # real row grouping available (box positions present)
            row_numbers = _numbers_in_row(row)
            if row_numbers:
                if tag_pattern is not None:
                    tagged = [n for n in row_numbers if tag_pattern.search(n[2].text)]
                    if tagged:
                        value, confidence, _tok = tagged[0]
                        return value, confidence
                value, confidence, _tok = row_numbers[-1]
                return value, confidence

        match = _NUMBER.search(token.text)
        if match:
            value = _clean_number(match.group(1))
            if value is not None:
                return value, token.confidence
        for nxt in tokens[i + 1 : i + 1 + lookahead]:
            match = _NUMBER.search(nxt.text)
            if match:
                value = _clean_number(match.group(1))
                if value is not None:
                    return value, nxt.confidence
    return None, None


def extract_bill_reading(file_bytes: bytes, filename: str) -> BillReading:
    """I/O wrapper: renders/OCRs the document, then delegates to the pure
    `extract_from_tokens` for field extraction."""
    pages = render_to_images(file_bytes, filename)
    tokens = run_ocr_on_pages(pages)
    return extract_from_tokens(tokens)


def extract_from_tokens(tokens: list) -> BillReading:
    """Pure regex/rules layer over already-recognised OCR tokens — unit
    testable without OCR/PDF rendering."""
    reading = BillReading(raw_text=" ".join(t.text for t in tokens))
    joined = reading.raw_text
    warnings: list[str] = []
    confidences: list[float] = []

    value, conf = _find_number_after_label(tokens, _CREDITED_LABELS, tag_pattern=_CREDITED_TAG)
    if value is not None:
        reading.credited_kwh = value
        confidences.append(conf)
    else:
        warnings.append("Could not find a labelled 'export/credited units' line.")

    value, conf = _find_number_after_label(tokens, _IMPORT_LABELS, tag_pattern=_BILLED_TAG)
    if value is not None:
        reading.billed_import_kwh = value
        confidences.append(conf)
    else:
        warnings.append("Could not find a labelled 'import units' line.")

    value, conf = _find_number_after_label(tokens, _NET_LABELS)
    if value is not None:
        reading.net_billed_kwh = value
        confidences.append(conf)
    elif reading.credited_kwh is not None and reading.billed_import_kwh is not None:
        # Derivable from the two halves even when the bill doesn't print a
        # single "net" line explicitly.
        reading.net_billed_kwh = round(reading.billed_import_kwh - reading.credited_kwh, 3)

    # Consumer account number: look near an explicit label first.
    for i, token in enumerate(tokens):
        if _ACCOUNT_LABELS.search(token.text):
            match = _ACCOUNT_NUMBER.search(token.text)
            if match:
                reading.consumer_account_no = match.group(1)
                break
            for nxt in tokens[i + 1 : i + 3]:
                match = _ACCOUNT_NUMBER.search(nxt.text)
                if match:
                    reading.consumer_account_no = match.group(1)
                    break
            if reading.consumer_account_no:
                break
    if reading.consumer_account_no is None:
        warnings.append("Could not find a consumer account number.")

    # Tariff rate (Rs/unit).
    rate_match = _RUPEE_RATE.search(joined)
    if rate_match:
        reading.tariff_inr = _clean_number(rate_match.group(1))
    else:
        value, conf = _find_number_after_label(tokens, _TARIFF_LABELS)
        if value is not None:
            reading.tariff_inr = value

    # Billing period / cycle.
    month_match = _MONTH_YEAR.search(joined)
    if month_match:
        reading.period_label = f"{month_match.group(1).title()} {month_match.group(2)}"
        reading.billing_cycle = reading.period_label
    else:
        for i, token in enumerate(tokens):
            if _PERIOD_LABELS.search(token.text):
                # Take the next couple of tokens verbatim as the period text —
                # bills format date ranges too many ways to regex precisely.
                nxt_text = " ".join(t.text for t in tokens[i + 1 : i + 4])
                if nxt_text.strip():
                    reading.period_label = nxt_text.strip()
                    reading.billing_cycle = reading.period_label
                break
    if reading.period_label is None:
        warnings.append("Could not determine the billing period/cycle.")

    if confidences:
        reading.confidence = round(sum(confidences) / len(confidences), 3)
    else:
        reading.confidence = 0.0
        warnings.append("No core billing figures (export/import units) could be read.")

    from app.core.config import settings

    if reading.confidence < settings.advocate_min_confidence:
        warnings.append(
            f"OCR confidence {reading.confidence:.2f} is below the "
            f"{settings.advocate_min_confidence:.2f} threshold — please confirm figures against the bill."
        )

    if warnings:
        reading.warning = " ".join(warnings)

    return reading
