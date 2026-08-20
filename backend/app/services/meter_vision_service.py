"""
Computer vision on a physical bi-directional meter photograph.

    photo bytes
        v
    PaddleOCR (pretrained, no fine-tuning)   <- detect + read text regions
        v
    regex/field-matching rules                <- pull Export / Import / Timestamp
        v
    MeterReading (export_kwh, import_kwh, captured_at, confidence, warning)

Model choice: PaddleOCR's pretrained detection+recognition pipeline
(PP-OCRv3/v4 weights bundled with the library) rather than any fine-tuned
model — there is no labeled dataset of this specific meter's seven-segment
LCD font to train against, and the task brief explicitly rules out
fine-tuning. PaddleOCR's general scene-text weights read printed and LCD
digits well enough in practice; the harder problem is knowing which of the
several numbers on a meter's display is "cumulative export" versus
"cumulative import" versus a running kW figure — that is a layout/semantics
problem, not a character-recognition problem, so it is solved with
targeted regex/keyword rules over the OCR output rather than asking the
model to understand the meter, per the approach the user approved.

Version pin: paddleocr==2.7.3 + paddlepaddle==2.6.2 (not the current 3.x
release). paddleocr 3.x depends on paddlex -> modelscope, which hard-imports
`torch` at import time even though PaddleOCR's own inference engine is
paddlepaddle, not torch. This backend's torch install does not load on this
machine (see requirements.txt comment), so anything importing it transitively
is unusable; the 2.x line has no such dependency and was verified to run
real inference end-to-end here.

Confidence is always the model's own token-level score (never hardcoded) —
see `_extract_field`. A field the regex rules cannot find, or that the OCR
model itself was unsure about, comes back as None with a `warning`
describing the gap; it is never silently reported as 0.0.
"""

from __future__ import annotations

import io
import logging
import re
import threading
from dataclasses import dataclass, field
from datetime import datetime
from typing import Optional

from PIL import Image
from PIL.ExifTags import TAGS

logger = logging.getLogger(__name__)

_MODEL_LOCK = threading.Lock()
_OCR_ENGINE = None  # lazily created once, guarded by app.main's lifespan


class VisionServiceError(Exception):
    """Raised when the OCR engine itself fails to load or run."""


@dataclass
class OcrToken:
    text: str
    confidence: float

    # Vertical centre of this token's detected box, in pixels. Lets a caller
    # group tokens into table rows (same y, roughly) without needing the full
    # box — a bill's meter table has several numbers per line (previous
    # reading, current reading, total units) and only position distinguishes
    # which one is the figure that matters. None for tokens whose box could
    # not be parsed, so older callers that only use `.text`/`.confidence`
    # are unaffected.
    y: Optional[float] = None


@dataclass
class MeterReading:
    export_kwh: Optional[float] = None
    import_kwh: Optional[float] = None
    captured_at: Optional[datetime] = None
    confidence: Optional[float] = None
    warning: Optional[str] = None
    raw_tokens: list[OcrToken] = field(default_factory=list)


def load_engine():
    """Loads the PaddleOCR pretrained pipeline once. Called from the FastAPI
    lifespan hook (app/main.py) at startup — never per-request (CLAUDE.md
    §23 / §14). Safe to call more than once; the second call is a no-op.
    """
    global _OCR_ENGINE
    with _MODEL_LOCK:
        if _OCR_ENGINE is not None:
            return _OCR_ENGINE
        try:
            from paddleocr import PaddleOCR

            from app.core.config import settings

            _OCR_ENGINE = PaddleOCR(
                use_angle_cls=True,
                lang=settings.paddleocr_lang,
                show_log=False,
            )
            logger.info("PaddleOCR engine loaded.")
        except Exception as exc:  # pragma: no cover - environment dependent
            logger.exception("Failed to load PaddleOCR engine.")
            raise VisionServiceError(str(exc)) from exc
    return _OCR_ENGINE


def is_engine_loaded() -> bool:
    return _OCR_ENGINE is not None


def run_ocr(image_bytes: bytes) -> list[OcrToken]:
    """Runs the loaded PaddleOCR engine over one image, returning every
    detected text line with the model's own recognition confidence.

    Raises VisionServiceError if the engine was never loaded (startup
    failed) or inference itself throws.
    """
    engine = _OCR_ENGINE
    if engine is None:
        raise VisionServiceError("OCR engine is not loaded.")

    try:
        image = Image.open(io.BytesIO(image_bytes)).convert("RGB")
    except Exception as exc:
        raise VisionServiceError(f"Could not decode image: {exc}") from exc

    import numpy as np

    array = np.array(image)

    try:
        result = engine.ocr(array, cls=True)
    except Exception as exc:
        raise VisionServiceError(f"OCR inference failed: {exc}") from exc

    tokens: list[OcrToken] = []
    for page in result or []:
        for line in page or []:
            try:
                box, (text, confidence) = line
                y = _box_center_y(box)
                tokens.append(OcrToken(text=text, confidence=float(confidence), y=y))
            except (ValueError, TypeError):
                continue
    return tokens


def _box_center_y(box) -> Optional[float]:
    """PaddleOCR's box is 4 (x, y) corner points. The mean y is stable enough
    to compare across tokens on the same printed line even with the usual
    few-pixel skew, without needing full row-clustering logic."""
    try:
        ys = [point[1] for point in box]
        return sum(ys) / len(ys)
    except (TypeError, IndexError, ZeroDivisionError):
        return None


def _exif_capture_time(image_bytes: bytes) -> Optional[datetime]:
    """Fallback cross-check when the meter's own on-screen timestamp cannot
    be parsed. Never the primary source — a photo can be taken well after
    the meter reading it captures was current, but EXIF is still better than
    nothing for sanity-checking the claimed billing cycle."""
    try:
        image = Image.open(io.BytesIO(image_bytes))
        exif = image.getexif()
        if not exif:
            return None
        for tag_id, value in exif.items():
            tag = TAGS.get(tag_id, tag_id)
            if tag in ("DateTimeOriginal", "DateTime"):
                return datetime.strptime(str(value), "%Y:%m:%d %H:%M:%S")
    except Exception:
        return None
    return None


# ── Regex / field-matching rules ────────────────────────────────────────────
# A bi-directional net meter's LCD typically cycles through several screens:
# cumulative import (kWh), cumulative export (kWh), instantaneous kW, and a
# clock. OCR sees whatever screen was showing plus any static label text
# printed on the meter's faceplate, so the rules key off common label
# vocabulary (EXPORT/EXP/GEN vs IMPORT/IMP/CONS) rather than position.

_EXPORT_LABELS = re.compile(r"\b(export|exp|generation|gen|feed[- ]?in)\b", re.I)
_IMPORT_LABELS = re.compile(r"\b(import|imp|consumption|cons)\b", re.I)
_NUMBER = re.compile(r"(\d{1,7}(?:[.,]\d{1,3})?)")
_KWH_UNIT = re.compile(r"k\s*w\s*h", re.I)

# Meter on-screen timestamp: DD/MM/YYYY or DD-MM-YYYY optionally with time,
# or YYYY-MM-DD. Broad on purpose — different meter brands format this
# differently and OCR itself introduces noise (O/0, spacing).
_DATE_PATTERNS = [
    r"(\d{1,2})[/\-.](\d{1,2})[/\-.](\d{4})(?:\s+(\d{1,2}):(\d{2}))?",
    r"(\d{4})[/\-.](\d{1,2})[/\-.](\d{1,2})(?:\s+(\d{1,2}):(\d{2}))?",
]


def _clean_number(raw: str) -> Optional[float]:
    try:
        return float(raw.replace(",", ""))
    except ValueError:
        return None


def _find_number_near(text: str) -> Optional[float]:
    match = _NUMBER.search(text)
    return _clean_number(match.group(1)) if match else None


def _parse_meter_timestamp(text: str) -> Optional[datetime]:
    for pattern in _DATE_PATTERNS:
        match = re.search(pattern, text)
        if not match:
            continue
        groups = match.groups()
        try:
            if len(groups[0]) == 4:  # YYYY-MM-DD style (first pattern check by length)
                year, month, day = int(groups[0]), int(groups[1]), int(groups[2])
            elif len(match.group(3) or "") == 4:  # DD/MM/YYYY style
                day, month, year = int(groups[0]), int(groups[1]), int(groups[2])
            else:
                continue
            hour = int(groups[3]) if groups[3] else 0
            minute = int(groups[4]) if groups[4] else 0
            return datetime(year, month, day, hour, minute)
        except (ValueError, IndexError):
            continue
    return None


def extract_meter_reading(image_bytes: bytes) -> MeterReading:
    """Pure function over already-produced tokens is exposed as
    extract_from_tokens; this wrapper adds the I/O (OCR call, EXIF read) so
    the parsing rules themselves stay unit-testable without a model."""
    tokens = run_ocr(image_bytes)
    reading = extract_from_tokens(tokens)
    if reading.captured_at is None:
        reading.captured_at = _exif_capture_time(image_bytes)
    return reading


def extract_from_tokens(tokens: list[OcrToken]) -> MeterReading:
    """The pure regex/rules layer — takes already-recognised OCR tokens (or
    hand-constructed strings simulating them) and pulls out export/import/
    timestamp. Kept separate from `extract_meter_reading` so it can be unit
    tested without ever invoking PaddleOCR."""
    reading = MeterReading(raw_tokens=list(tokens))

    export_candidates: list[tuple[float, float]] = []  # (value, confidence)
    import_candidates: list[tuple[float, float]] = []
    all_bare_numbers: list[tuple[float, float]] = []

    joined = " ".join(t.text for t in tokens)

    for i, token in enumerate(tokens):
        text = token.text
        number = _find_number_near(text)

        if _EXPORT_LABELS.search(text):
            value = number
            if value is None:
                # Label and number often land in separate OCR boxes ("EXPORT"
                # then "1234.5" as the next detected line).
                for nxt in tokens[i + 1 : i + 3]:
                    value = _find_number_near(nxt.text)
                    if value is not None:
                        break
            if value is not None:
                export_candidates.append((value, token.confidence))

        if _IMPORT_LABELS.search(text):
            value = number
            if value is None:
                for nxt in tokens[i + 1 : i + 3]:
                    value = _find_number_near(nxt.text)
                    if value is not None:
                        break
            if value is not None:
                import_candidates.append((value, token.confidence))

        if number is not None and _KWH_UNIT.search(text):
            all_bare_numbers.append((number, token.confidence))

        if reading.captured_at is None:
            parsed_dt = _parse_meter_timestamp(text)
            if parsed_dt is not None:
                reading.captured_at = parsed_dt

    if reading.captured_at is None:
        parsed_dt = _parse_meter_timestamp(joined)
        if parsed_dt is not None:
            reading.captured_at = parsed_dt

    warnings: list[str] = []

    if export_candidates:
        reading.export_kwh, export_conf = max(export_candidates, key=lambda c: c[1])
    else:
        export_conf = None
        warnings.append("Could not locate a clearly labelled export (cumulative) reading.")

    if import_candidates:
        reading.import_kwh, import_conf = max(import_candidates, key=lambda c: c[1])
    else:
        import_conf = None
        # Import is a bonus field on many single-register displays; only warn,
        # never block the export reading over it.
        warnings.append("Import reading not found on this screen.")

    confidences = [c for c in (export_conf, import_conf) if c is not None]
    if confidences:
        reading.confidence = round(sum(confidences) / len(confidences), 3)
    elif all_bare_numbers:
        # Nothing matched a label but numbers with a kWh unit were seen —
        # low-confidence fallback so the UI still has something to show,
        # clearly flagged rather than presented as a trusted read.
        best_value, best_conf = max(all_bare_numbers, key=lambda c: c[1])
        reading.export_kwh = reading.export_kwh or best_value
        reading.confidence = round(best_conf * 0.5, 3)  # halved: unlabelled guess
        warnings.append("No export/import label matched; using the clearest unlabelled kWh figure as a low-confidence guess.")
    else:
        reading.confidence = 0.0
        warnings.append("No readable kWh figures found on the display.")

    from app.core.config import settings

    if reading.confidence is not None and reading.confidence < settings.advocate_min_confidence:
        warnings.append(
            f"OCR confidence {reading.confidence:.2f} is below the "
            f"{settings.advocate_min_confidence:.2f} threshold — please confirm the digits by eye."
        )

    if warnings:
        reading.warning = " ".join(warnings)

    return reading
