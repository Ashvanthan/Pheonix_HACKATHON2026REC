# SolarNexus Backend — Agent 1 (Performance Agent)

Backend-only, per the Integration Contract. Currently implements **Agent 1**
only. Agents 2 and 3 are not built yet.

## What's different from the original design

The contract specifies IsolationForest (anomaly) + RandomForestClassifier
(cause) for this agent. Per your instruction, both are replaced by a single
LLM call to an **NVIDIA NIM (Nemotron)** model — `app/services/llm_service.py`.
Everything else that was already deterministic in the contract (expected-power
physics baseline, loss math, recommendation mapping) stays deterministic
Python, unchanged.

The external API contract (`/api/v1/performance/*`, field names, enums,
units) is untouched, so Flutter/frontend work doesn't need to know this
happened internally.

## Setup

```bash
cd backend
python -m venv .venv
source .venv/bin/activate      # Windows: .venv\Scripts\activate
pip install -r requirements.txt
cp .env.example .env
```

Edit `.env`:
- `NVIDIA_API_KEY` — **get a fresh key from https://build.nvidia.com and
  rotate/revoke the one you pasted in chat, since it's no longer private.**
- Leave `FIREBASE_CREDENTIALS_PATH` blank for now — the backend runs fine
  with an in-memory store until you hand me the Firebase service account.

Run:

```bash
uvicorn app.main:app --reload
```

Docs: http://localhost:8000/docs

## Endpoints (Agent 1 only, so far)

| Endpoint | Method | Notes |
|---|---|---|
| `/health` | GET | Liveness check |
| `/api/v1/performance/analyze` | POST | Runs the full agent flow on submitted telemetry, saves the result |
| `/api/v1/performance/current` | GET | `?system_id=...` — latest saved result |
| `/api/v1/performance/history` | GET | `?system_id=...&limit=...` — saved history |

Request/response bodies match `app/schemas/performance.py`, which mirrors
the contract doc's field names, units and enums exactly.

## Agent 1 flow

```
telemetry + weather (Open-Meteo, fetched here if not supplied)
        |
expected power / performance ratio   <- pvlib physics baseline (solar_service.py)
        |
status + cause + confidence + score  <- NVIDIA NIM / Nemotron (llm_service.py)
        |
energy loss (kWh) + financial loss (INR)  <- deterministic (performance_agent.py)
        |
recommendation_code                  <- rule engine, cause -> code mapping
```

If the LLM call fails (bad key, network, malformed response), the agent
falls back to a conservative rule-based result (`warning`/`unknown` below
0.85 PR, `normal` otherwise) with `confidence: 0.0` rather than crashing
the request — you'll see this in the logs as `LLM diagnosis failed`.

## Firebase (attach later)

`app/services/db_service.py` is written against a small interface
(`save_performance_result`, `get_latest_performance`,
`get_performance_history`). Right now it uses `InMemoryStore`
(resets on restart). Once you hand me the service-account JSON, set:

```env
FIREBASE_CREDENTIALS_PATH=/path/to/serviceAccount.json
FIREBASE_PROJECT_ID=your-project-id
```

and it switches to `FirestoreStore` automatically — no other file changes.
The Firestore collection layout already matches the contract's
`performance_results` table name.

## Not yet built

- Agent 2 (Advocate) and Agent 3 (Forecast) — say the word and I'll do the
  same treatment for those.
- `/dashboard`, `/alerts`, `/reports/*` endpoints.
- Auth middleware (contract requires authenticated requests; none is wired
  in yet since there's no auth provider specified beyond Supabase Auth,
  which you're replacing with Firebase).
- Mock mode (`APP_MODE=mock`) — flag is read into settings but not yet
  branched on anywhere.
