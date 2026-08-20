"""
NOT part of the automated test suite. This is a manual smoke test to prove
the real PaddleOCR wiring works end-to-end against an actual photo/PDF —
run it by hand, not via `python -m unittest`.

Usage:
    python test_advocate_vision_smoke.py meter path/to/meter_photo.jpg
    python test_advocate_vision_smoke.py bill  path/to/bill.pdf
    python test_advocate_vision_smoke.py bill  path/to/bill_photo.jpg

With no arguments, it generates a synthetic meter-display image on the fly
(PIL-rendered text) and runs the full pipeline against that, so the wiring
can be sanity-checked even without a real photo on hand — this still
exercises the real PaddleOCR model (unlike test_advocate_agent.py, which
never touches the model at all).
"""

import sys

from app.services import bill_parsing_service, meter_vision_service


def _synthetic_meter_image() -> bytes:
    import io

    from PIL import Image, ImageDraw

    img = Image.new("RGB", (500, 200), "white")
    d = ImageDraw.Draw(img)
    d.text((20, 20), "NET METER", fill="black")
    d.text((20, 60), "EXPORT kWh 3452.7", fill="black")
    d.text((20, 100), "IMPORT kWh 1290.3", fill="black")
    d.text((20, 140), "19/08/2026 10:15", fill="black")
    buf = io.BytesIO()
    img.save(buf, format="PNG")
    return buf.getvalue()


def main() -> None:
    mode = sys.argv[1] if len(sys.argv) > 1 else "meter"
    path = sys.argv[2] if len(sys.argv) > 2 else None

    print("Loading PaddleOCR engine (first run downloads pretrained weights)...")
    meter_vision_service.load_engine()
    print("Engine loaded.\n")

    if mode == "meter":
        if path:
            with open(path, "rb") as f:
                image_bytes = f.read()
            print(f"Running meter OCR against real file: {path}")
        else:
            image_bytes = _synthetic_meter_image()
            print("No file given — running against a synthetic in-memory meter image.")

        reading = meter_vision_service.extract_meter_reading(image_bytes)
        print("\n--- Meter extraction result ---")
        print(f"  export_kwh   = {reading.export_kwh}")
        print(f"  import_kwh   = {reading.import_kwh}")
        print(f"  confidence   = {reading.confidence}")
        print(f"  captured_at  = {reading.captured_at}")
        print(f"  warning      = {reading.warning}")
        print(f"  raw tokens   = {[(t.text, round(t.confidence, 2)) for t in reading.raw_tokens]}")

    elif mode == "bill":
        if not path:
            print("bill mode requires a file path: python test_advocate_vision_smoke.py bill <path>")
            sys.exit(1)
        with open(path, "rb") as f:
            file_bytes = f.read()
        print(f"Running bill extraction against real file: {path}")

        reading = bill_parsing_service.extract_bill_reading(file_bytes, path)
        print("\n--- Bill extraction result ---")
        print(f"  credited_kwh        = {reading.credited_kwh}")
        print(f"  billed_import_kwh   = {reading.billed_import_kwh}")
        print(f"  net_billed_kwh      = {reading.net_billed_kwh}")
        print(f"  tariff_inr          = {reading.tariff_inr}")
        print(f"  consumer_account_no = {reading.consumer_account_no}")
        print(f"  period_label        = {reading.period_label}")
        print(f"  confidence          = {reading.confidence}")
        print(f"  warning             = {reading.warning}")

    else:
        print("First argument must be 'meter' or 'bill'.")
        sys.exit(1)


if __name__ == "__main__":
    main()
