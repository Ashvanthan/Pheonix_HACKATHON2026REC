"""
LLM layer for the Performance Agent.

The division of labour changed in v2, and the reason matters:

  Before, the LLM decided `status`, `cause`, `confidence` and
  `performance_score` outright. That made the diagnosis non-reproducible and
  hostage to an external API — the same telemetry could yield "soiling" on one
  call and "shading" on the next, and an outage meant no diagnosis at all.

  Now the deterministic rule engine (diagnosis_service) owns the verdict, and
  the LLM does two things it is genuinely better at:

    1. `review_diagnosis` — a second opinion. It sees the same evidence and
       the rules' conclusion, and may flag a *specific* alternative failure
       mode the rules under-weighted. It can nudge confidence and add a note.
       It cannot overturn a hardware verdict, because "sun is up and output is
       zero" is not a matter of opinion.

    2. `write_explanation` / `write_report_summary` — the prose the owner
       reads. Numbers come from the deterministic layer and are quoted, never
       invented.

Every call degrades safely: if the key is missing or the API fails, the agent
keeps the rule engine's verdict and falls back to templated prose.
"""

from __future__ import annotations

import json
import logging
from typing import Any, Optional

import httpx

from app.core.config import settings

logger = logging.getLogger(__name__)

VALID_STATUSES = {"normal", "warning", "critical"}
VALID_CAUSES = {"normal", "weather", "soiling", "shading", "clipping", "fault", "unknown"}


REVIEW_PROMPT = """You are a senior PV field engineer reviewing an automated diagnosis.

A deterministic rule engine has already classified a reading. Your job is to
check it against every way a rooftop solar system can underperform, and say
whether the rules missed something.

The full failure vocabulary you must consider:
- normal: output matches the physics model.
- weather: cloud, haze, rain or low seasonal sun. Unavoidable, not a fault.
- soiling: dust, bird droppings, pollen or salt on the glass. Loss is roughly
  constant through the day and grows over weeks without rain.
- shading: a fixed obstruction (tank, parapet, tree, pole) or new construction.
  Loss appears in the same narrow time window each day and clears outside it.
- clipping: DC array oversized against the inverter's AC limit. Output pins at
  a ceiling on bright days. This is correct behaviour, not a loss to fix.
- fault: inverter trip, MPPT failure, string or fuse outage, isolation fault,
  wiring or connector degradation, earth fault. Often a sudden step change or
  a stable fraction (a half, a third) of expected output.
- unknown: evidence is genuinely ambiguous.

Also weigh these, which are real but easily mistaken for the above:
- Panel degradation with age (~0.5%/year) is gradual and permanent, not a fault.
- High module temperature depresses output on hot, clear afternoons; that is
  physics, closest to "normal", not soiling.
- A partially shaded string can drag a whole MPPT input down, so shading can
  masquerade as a fault.
- Post-rain output often jumps because the rain washed the panels; a sudden
  improvement is evidence the earlier loss was soiling.

Respond with ONLY a compact JSON object, no prose, no markdown fences:
{"agrees": true, "alternative_cause": null, "confidence_adjustment": 0.0, "note": "..."}

Rules for your response:
- "agrees": true if the rule engine's cause is the best explanation.
- "alternative_cause": null when you agree; otherwise one value from the
  vocabulary above. Only disagree when the evidence positively supports a
  different cause — not merely because another is conceivable.
- "confidence_adjustment": between -0.2 and 0.2.
- "note": one short sentence of engineering reasoning, or "" if nothing to add.
"""


EXPLANATION_PROMPT = """You explain solar performance results to a homeowner in India.

You will be given a diagnosis and its supporting numbers. Write 2-3 sentences
that say what is happening, why, and what it means for them.

Rules:
- Use only the numbers given. Never invent or round differently.
- Plain language. No jargon like "performance ratio" or "irradiance"; say
  "output compared with what it should be" or "sunlight".
- Money in rupees as "Rs 42" style.
- No greeting, no sign-off, no bullet points. Prose only.
- If nothing is wrong, say so plainly and briefly without manufacturing concern.
"""


REPORT_PROMPT = """You write short performance summaries for a solar homeowner in India.

Given a period's totals and loss breakdown, write 3-4 sentences covering: how
the system did overall, where the losses went, and the single most useful
action (or that no action is needed).

Rules:
- Use only the numbers given.
- Plain language, no jargon. Money as "Rs 420".
- Distinguish losses they can recover (dust, shade, faults) from ones they
  cannot (weather, clipping). Never suggest paying to fix an unavoidable loss.
- Prose only, no headings or bullets.
"""


class LLMServiceError(Exception):
    pass


async def _chat(system_prompt: str, user_content: str, max_tokens: int) -> str:
    """One completion call. Raises LLMServiceError on any failure."""
    if not settings.nvidia_api_key:
        raise LLMServiceError("NVIDIA_API_KEY is not configured")

    payload = {
        "model": settings.nvidia_model,
        "messages": [
            {"role": "system", "content": system_prompt},
            {"role": "user", "content": user_content},
        ],
        "temperature": 0.2,
        "top_p": 0.9,
        "max_tokens": max_tokens,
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
    except (KeyError, IndexError) as exc:
        raise LLMServiceError(f"Malformed LLM response: {exc}") from exc

    if content.startswith("```"):
        content = content.strip("`")
        content = content.split("\n", 1)[-1] if "\n" in content else content
    return content.strip()


async def review_diagnosis(
    *, features: dict[str, Any], rule_cause: str, rule_status: str, reasoning: str
) -> dict[str, Any]:
    """Second opinion on the rule engine's verdict.

    Returns {agrees, alternative_cause, confidence_adjustment, note}.
    Raises LLMServiceError so the caller can keep the deterministic result.
    """
    user = (
        "Telemetry and recent context:\n"
        + json.dumps(features, indent=2, default=str)
        + f"\n\nRule engine verdict: status={rule_status}, cause={rule_cause}"
        + f"\nRule engine reasoning: {reasoning}"
    )
    content = await _chat(REVIEW_PROMPT, user, max_tokens=220)

    try:
        parsed = json.loads(content)
    except json.JSONDecodeError as exc:
        raise LLMServiceError(f"Could not parse review response: {exc}") from exc

    alternative = parsed.get("alternative_cause")
    if alternative is not None and alternative not in VALID_CAUSES:
        raise LLMServiceError(f"Review returned an invalid cause: {alternative}")

    try:
        adjustment = float(parsed.get("confidence_adjustment", 0.0))
    except (TypeError, ValueError):
        adjustment = 0.0

    return {
        "agrees": bool(parsed.get("agrees", True)),
        "alternative_cause": alternative,
        "confidence_adjustment": max(-0.2, min(0.2, adjustment)),
        "note": str(parsed.get("note", ""))[:400],
    }


async def write_explanation(context: dict[str, Any]) -> str:
    """Homeowner-facing prose for the current verdict."""
    return await _chat(
        EXPLANATION_PROMPT,
        json.dumps(context, indent=2, default=str),
        max_tokens=220,
    )


async def write_report_summary(context: dict[str, Any]) -> str:
    """Homeowner-facing prose for a weekly or monthly report."""
    return await _chat(
        REPORT_PROMPT,
        json.dumps(context, indent=2, default=str),
        max_tokens=300,
    )


# ── Deterministic fallbacks ─────────────────────────────────────────────
# Used whenever the LLM is unavailable. The app must never show an empty
# explanation just because an external API is down.

def fallback_explanation(
    *,
    cause: str,
    reasoning: str,
    energy_loss_kwh: float,
    financial_loss_inr: float,
) -> str:
    if energy_loss_kwh <= 0.01:
        return reasoning
    return (
        f"{reasoning} That has cost about {energy_loss_kwh:.1f} kWh so far, "
        f"roughly Rs {financial_loss_inr:.0f}."
    )


def fallback_report_summary(
    *,
    period: str,
    generation_kwh: float,
    loss_kwh: float,
    recoverable_kwh: float,
    financial_loss_inr: float,
    dominant_cause: str,
) -> str:
    label = "week" if period == "week" else "month"
    if loss_kwh <= 0.01:
        return (
            f"Your system generated {generation_kwh:.0f} kWh this {label} and tracked "
            "expectations throughout. Nothing needs attention."
        )
    recoverable_note = (
        f" About {recoverable_kwh:.0f} kWh of that was recoverable."
        if recoverable_kwh > 0.01
        else " None of that loss was avoidable."
    )
    return (
        f"Your system generated {generation_kwh:.0f} kWh this {label} and lost about "
        f"{loss_kwh:.0f} kWh, worth roughly Rs {financial_loss_inr:.0f}. The largest "
        f"single cause was {dominant_cause}.{recoverable_note}"
    )
