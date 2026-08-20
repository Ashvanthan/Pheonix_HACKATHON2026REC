"""
Persists an uploaded evidence file (meter photo or bill document) and hands
back a URL the app can fetch it back from.

Storage choice — local disk, served through this API, NOT Firebase Storage:

`firebase-admin` is already a dependency and `firebase_credentials_path` /
`firebase_project_id` already exist in Settings (see app/core/config.py and
db_service.py), but those are wired for Firestore (the *database*), not
Firebase *Storage* — Storage is a separate product with its own bucket
provisioning, security rules and a `google-cloud-storage` transitive
dependency that is not installed here and was not part of what was actually
set up this session. Reaching for it now would mean provisioning a bucket
and credentials that don't exist yet, for a hackathon backend that already
has a perfectly serviceable disk.

So: every uploaded file is written under `backend/storage/evidence/` with a
random UUID filename (never the user's original filename — avoids path
traversal and collisions), and `GET /api/v1/advocate/evidence/{file_id}`
(see app/api/advocate.py) streams it back. `preview_url` is stored as an
absolute-path API route rather than a bare filename, so `ExtractionResult`
and `LedgerEntryModel` carry something the Flutter client can fetch directly
via its existing `ApiClient` base URL, matching how every other backend
artifact URL in this contract behaves.

This is intentionally the entire storage layer: no bucket, no ACL, no
expiry. Swapping this module's two functions for a real object-store client
later (Firebase Storage, S3, GCS) would not require any change to the
callers in advocate_agent.py or the response schemas, since both already
only deal in opaque URLs (CLAUDE.md's "additive only" contract rule).
"""

from __future__ import annotations

import logging
import mimetypes
import re
import uuid
from pathlib import Path
from typing import Optional

logger = logging.getLogger(__name__)

# backend/storage/evidence  (this file lives at backend/app/services/)
_STORAGE_ROOT = Path(__file__).resolve().parent.parent.parent / "storage" / "evidence"

_SAFE_EXT_RE = re.compile(r"^[A-Za-z0-9]{1,10}$")
_DEFAULT_EXT = "bin"


def _safe_extension(filename: Optional[str], content_type: Optional[str] = None) -> str:
    """Derives a short, filesystem-safe extension from the original filename
    (falling back to the declared content type), never trusting the rest of
    the filename — only the extension survives into the stored path."""
    if filename and "." in filename:
        candidate = filename.rsplit(".", 1)[-1].lower()
        if _SAFE_EXT_RE.match(candidate):
            return candidate

    if content_type:
        guessed = mimetypes.guess_extension(content_type)
        if guessed:
            return guessed.lstrip(".")

    return _DEFAULT_EXT


def save_evidence_file(
    file_bytes: bytes,
    *,
    original_filename: Optional[str] = None,
    content_type: Optional[str] = None,
) -> tuple[str, str]:
    """Writes `file_bytes` to disk and returns `(file_id, preview_url)`.

    `file_id` is the bare UUID (no extension) used to look the file back up;
    `preview_url` is the full API path the Flutter client can GET directly.
    """
    _STORAGE_ROOT.mkdir(parents=True, exist_ok=True)

    ext = _safe_extension(original_filename, content_type)
    file_id = uuid.uuid4().hex
    stored_name = f"{file_id}.{ext}"
    path = _STORAGE_ROOT / stored_name
    path.write_bytes(file_bytes)

    preview_url = f"/api/v1/advocate/evidence/{stored_name}"
    logger.info("Stored evidence file %s (%d bytes)", stored_name, len(file_bytes))
    return stored_name, preview_url


def resolve_evidence_path(stored_name: str) -> Optional[Path]:
    """Resolves a stored filename back to its path on disk, refusing anything
    that is not a plain filename directly under the evidence root (blocks
    `../` traversal from a crafted file_id)."""
    candidate = Path(stored_name)
    if candidate.name != stored_name or not stored_name:
        return None

    path = (_STORAGE_ROOT / stored_name).resolve()
    try:
        path.relative_to(_STORAGE_ROOT.resolve())
    except ValueError:
        return None

    if not path.is_file():
        return None
    return path
