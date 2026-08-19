"""
LLM-based anomaly detection + cause diagnosis for the Performance Agent.

This replaces the IsolationForest (anomaly) + RandomForestClassifier
(cause) pair from the original design. The LLM call is the ONLY place
in this agent that isn't a deterministic calculation — it decides
`status`, `cause`, `confidence` and `performance_score`. Loss math and
the recommendation mapping stay deterministic Python (see
agents/performance_agent.py), matching the contract's rule that the
LLM explains/decides classification, not the numeric loss values.

Uses NVIDIA's OpenAI-compatible NIM endpoint (build.nvidia.com) with
a Nemotron model. The API key is read from the environment only —
never hardcode it here.
"""

import json
import logging
from typing import Any

import httpx

from app.core.config import settings

logger = logging.getLogger(__name__)

VALID_STATUSES = {"normal", "warning", "critical"}
VALID_CAUSES = {"normal", "weather", "soiling", "shading", "clipping", "fault", "unknown"}

SYSTEM_PROMPT = """You are the diagnostic core of a solar PV Performance Agent.
Given telemetry, weather and a computed performance ratio, decide:
1. status: one of "normal", "warning", "critical"
2. cause: one of "normal", "weather", "soiling", "shading", "clipping", "fault", "unknown"
3. confidence: float 0.0-1.0, your confidence in the cause classification
4. performance_score: integer 0-100, overall health score (100 = performing exactly as expected)

Guidance:
- performance_ratio near 1.0 -> status "normal", cause "normal".
- Moderate underperformance (roughly 0.70-0.90 PR) with high cloud cover -> likely "weather".
- Persistent moderate underperformance with clear skies, gradual trend -> likely "soiling".
- Sudden localized power dips despite clear skies -> likely "shading".
- Power flattening at a ceiling despite higher irradiance -> likely "clipping".
- Sharp unexplained drop with clear skies and no other cause fitting -> likely "fault".
- If evidence is ambiguous or conflicting, use "unknown" with lower confidence.

Respond with ONLY a compact JSON object, no prose, no markdown fences:
{"status": "...", "cause": "...", "confidence": 0.0, "performance_score": 0}
"""


class LLMServiceError(Exception):
    pass


def _build_user_prompt(features: dict[str, Any]) -> str:
    return "Telemetry and context:\n" + json.dumps(features, indent=2, default=str)


async def diagnose_performance(features: dict[str, Any]) -> dict[str, Any]:
    """
    Calls the NVIDIA NIM Nemotron model to classify performance status/cause.

    Returns a dict: {status, cause, confidence, performance_score}.
    Raises LLMServiceError if the API call fails or the key is missing —
    callers should catch this and fall back to a safe "unknown" result
    rather than letting the whole request 500.
    """
    if not settings.nvidia_api_key:
        raise LLMServiceError("NVIDIA_API_KEY is not configured")

    payload = {
        "model": settings.nvidia_model,
        "messages": [
            {"role": "system", "content": SYSTEM_PROMPT},
            {"role": "user", "content": _build_user_prompt(features)},
        ],
        "temperature": 0.2,
        "top_p": 0.9,
        "max_tokens": 200,
    }
    headers = {
        "Authorization": f"Bearer {settings.nvidia_api_key}",
        "Content-Type": "application/json",
    }
    url = f"{settings.nvidia_api_base_url}/chat/completions"

    try:
        async with httpx.AsyncClient(timeout=20.0) as client:
            resp = await client.post(url, headers=headers, json=payload)
            resp.raise_for_status()
            data = resp.json()
    except httpx.HTTPError as exc:
        raise LLMServiceError(f"NVIDIA NIM request failed: {exc}") from exc

    try:
        content = data["choices"][0]["message"]["content"].strip()
        # Strip accidental markdown fences defensively.
        if content.startswith("```"):
            content = content.strip("`")
            content = content.split("\n", 1)[-1] if "\n" in content else content
        parsed = json.loads(content)
    except (KeyError, IndexError, json.JSONDecodeError) as exc:
        raise LLMServiceError(f"Could not parse LLM response: {exc}") from exc

    status = parsed.get("status")
    cause = parsed.get("cause")
    confidence = parsed.get("confidence")
    score = parsed.get("performance_score")

    if status not in VALID_STATUSES or cause not in VALID_CAUSES:
        raise LLMServiceError(f"LLM returned invalid enum values: {parsed}")

    try:
        confidence = max(0.0, min(1.0, float(confidence)))
        score = max(0, min(100, int(score)))
    except (TypeError, ValueError) as exc:
        raise LLMServiceError(f"LLM returned non-numeric confidence/score: {parsed}") from exc

    return {
        "status": status,
        "cause": cause,
        "confidence": confidence,
        "performance_score": score,
    }
