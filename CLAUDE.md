# CLAUDE.md — SolarNexus

> Application Dependencies & Integration Contract
> Frontend + Backend + 3 AI Agents + Database + Models + APIs
> Hackathon team document · Version 1.0 · 19 August 2026

This file is the shared technical contract for SolarNexus. It defines
dependencies, responsibilities, ML models, database boundaries, API
contracts and development rules so frontend and backend developers
(and Claude Code sessions working in either repo) can work in parallel
without collisions.

**Primary rule:** Frontend builds against FastAPI contracts. Backend
preserves published paths, field names, units and enum values even
when internal implementation changes.

**MVP rule:** Keep one Flutter app, one FastAPI app and one Supabase
project. The three agents are Python modules/services inside the
backend, not separate microservices.

---

## 1. Overall architecture

```
Flutter
  │ HTTPS/JSON
  ▼
FastAPI /api/v1
  ├── Performance Agent ── pvlib + Isolation Forest + Random Forest
  ├── Advocate Agent ──── billing rules + optional LLM explanation
  └── Forecast Agent ──── Open-Meteo + XGBoost + optimization rules
  │
  ├── Supabase PostgreSQL / Auth / Storage
  ├── Open-Meteo
  ├── PVDAQ / synthetic development data
  └── LLM provider (explanation only)
```

---

## 2. Complete technology / dependency map

| Layer | Technology / dependency | Purpose | Owner |
|---|---|---|---|
| Frontend | Flutter + Dart | Mobile/web UI | Frontend |
| Frontend | dio | HTTP/API client | Frontend |
| Frontend | fl_chart | Charts | Frontend |
| Frontend | flutter_localizations + intl | Tamil/English | Frontend |
| Frontend | flutter_riverpod | State management | Frontend |
| Frontend | supabase_flutter | Auth/client integration | Frontend |
| Backend | Python + FastAPI + Uvicorn | REST API | Backend |
| Backend | Pydantic + pydantic-settings | Validation/config | Backend |
| Backend | httpx | External API calls | Backend |
| Data | Pandas + NumPy | Data processing/features | Agents |
| Agent 1 | pvlib | PV/physics baseline | Performance |
| Agent 1 | scikit-learn IsolationForest | Anomaly detection | Performance |
| Agent 1 | scikit-learn RandomForestClassifier | Cause classification | Performance |
| Agent 3 | XGBoost XGBRegressor | Solar generation forecast | Forecast |
| Models | joblib | Save/load model artifacts | Backend |
| DB | Supabase PostgreSQL/Auth/Storage | Persistent data | Backend |
| Weather | Open-Meteo | Weather/current/forecast | Backend |
| LLM | OpenAI-compatible provider (optional) | Human-language explanation | Backend |

---

## 3. Frontend dependencies

```yaml
dependencies:
  flutter:
    sdk: flutter
  cupertino_icons:
  dio:
  supabase_flutter:
  fl_chart:
  flutter_localizations:
    sdk: flutter
  intl:
  geolocator:
  flutter_riverpod:
  shared_preferences:
```

### Frontend responsibilities
- Own screens, widgets, charts, navigation, state and localization.
- Call the backend through **one** `ApiService`/`ApiClient` layer; screens must not make raw HTTP calls.
- Do NOT call Open-Meteo or ML models directly from Flutter.
- Do NOT calculate performance diagnosis, billing discrepancies or ML forecasts in Flutter.
- Render using stable response codes/enums rather than parsing English sentences.
- Support loading, empty, stale, unauthorized and service-unavailable states.
- Keep secrets such as Supabase service-role keys and LLM keys out of the app.

---

## 4. Backend dependencies

```
fastapi
uvicorn[standard]
pydantic
pydantic-settings
python-dotenv
httpx
numpy
pandas
scikit-learn
xgboost
pvlib
joblib
supabase
# optional:
openai
```

### Backend responsibilities
- Expose all application endpoints under `/api/v1`.
- Validate requests/responses with Pydantic schemas.
- Load ML artifacts once at startup; do NOT train on every request.
- Own agent execution, business calculations, external API calls and database writes.
- Return stable JSON contracts and controlled errors.
- Use environment variables for secrets and configuration.

---

## 5. Agent 1 — Performance Agent

**Purpose:** detect abnormal PV performance, identify likely cause, quantify loss and recommend an action.

**Inputs/features**
- Actual power, expected power, DC power, voltage and current.
- GHI, cloud cover, ambient temperature and module temperature.
- Performance ratio, power loss kWh, power loss percentage.
- Hour, day of week, day of year, rolling 1-hour and 4-hour PR.

**Pipeline**
```
PV telemetry + weather
        ↓
Expected power / Performance Ratio        (pvlib)
        ↓
Isolation Forest → normal / anomaly
        ↓
If anomaly: weather + pattern analysis
        ↓
Random Forest → likely cause + confidence
        ↓
Energy loss + INR loss
        ↓
Recommendation + performance score
```

**Component map**

| Component | Technology | Role |
|---|---|---|
| Expected output | pvlib + physics/rules | Expected generation baseline |
| Anomaly detection | IsolationForest | Normal vs abnormal |
| Diagnosis | RandomForestClassifier | weather / soiling / shading / clipping / fault |
| Loss calculation | Python deterministic logic | kWh and INR loss |
| Recommendation | Rule engine | Cleaning/inspection/monitoring action |

---

## 6. Agent 2 — Advocate Agent

**Purpose:** verify export/billing credits, detect under-compensation and prepare an understandable dispute/review.

**Dependencies**
```
pandas
numpy
supabase
pydantic
fastapi
# optional:
openai
```

**Model strategy**
- No ML model is required for the MVP.
- Use deterministic calculations for exported units, credited units, tariff and financial difference.
- Use rules to flag discrepancies.
- Use an LLM ONLY to explain the discrepancy or draft a message — the LLM never decides numeric values.

**Pipeline**
```
Billing/export records
        ↓
Normalize units and period
        ↓
Calculate expected credit
        ↓
Compare actual vs expected
        ↓
Verified OR discrepancy
        ↓
Optional LLM explanation/draft
        ↓
User action
```

---

## 7. Agent 3 — Forecast & Optimization Agent

**Purpose:** forecast next-week solar generation, compare it with consumption and recommend actions to avoid shortage.

**Features**
- Forecast GHI, cloud cover, rain probability and temperature.
- Daylight hours, system capacity and performance ratio.
- Day/week/month/season features.
- 7-day and 28-day historical generation/consumption averages.

**Pipeline**
```
7-day weather forecast + historical data
                 ↓
           Feature engineering
                 ↓
              XGBoost
                 ↓
        7 daily generation values
                 ↓
         Weekly generation total
                 ↓
     Compare against consumption baseline
                 ↓
          Shortage / surplus
                 ↓
        Severity + recommendation
```

**Component map**

| Component | Technology | Role |
|---|---|---|
| Generation forecast | XGBoost XGBRegressor | Predict daily solar generation |
| Consumption baseline | 7/28-day rolling averages initially | Estimate weekly demand |
| Shortfall | Deterministic calculation | Consumption − predicted generation |
| Severity | Rules | info / warning / critical |
| Optimization | Rules | battery / self-consumption / grid / load reduction |

---

## 8. Database dependencies and ownership

> **Collision rule:** Frontend must not build agent screens around raw database tables. FastAPI is the contract boundary.

| Table | Purpose | Owner | Frontend access |
|---|---|---|---|
| profiles | User profile, language, location | DB/Backend | API |
| solar_systems | Capacity, inverter, location, battery | DB/Backend | API |
| pv_readings | PV telemetry | Agent 1/Backend | API |
| weather_cache | Normalized weather | Backend | API |
| performance_results | Performance Agent output | Agent 1 | API |
| billing_records | Billing/export input | Agent 2 | API |
| advocate_results | Billing discrepancy output | Agent 2 | API |
| energy_forecasts | Agent 3 predictions | Agent 3 | API |
| alerts | All agent alerts | Backend | API |
| agent_reports | Weekly/monthly summaries | Backend | API |

---

## 9. API contract

All endpoints use `/api/v1`. JSON uses `snake_case`. Units are fixed and documented.

| Endpoint | Method | Purpose |
|---|---|---|
| `/api/v1/dashboard` | GET | Dashboard summary |
| `/api/v1/performance/current` | GET | Latest Performance result |
| `/api/v1/performance/history` | GET | Performance history |
| `/api/v1/performance/analyze` | POST | Analyze supplied telemetry |
| `/api/v1/forecast/7day` | GET | 7-day prediction + shortage |
| `/api/v1/forecast/history` | GET | Forecast history |
| `/api/v1/advocate/current` | GET | Latest billing result |
| `/api/v1/advocate/analyze` | POST | Analyze billing/export |
| `/api/v1/alerts` | GET | User alerts |
| `/api/v1/reports/weekly` | GET | Weekly report |
| `/api/v1/reports/monthly` | GET | Monthly report |

---

## 10. Stable response contracts

### Performance response
```json
{
  "agent_type": "performance",
  "status": "warning",
  "cause": "soiling",
  "confidence": 0.84,
  "performance_score": 78,
  "actual_power_kw": 2.31,
  "expected_power_kw": 2.78,
  "performance_ratio": 0.83,
  "energy_loss_kwh": 3.4,
  "financial_loss_inr": 22.10,
  "recommendation_code": "CLEAN_PANELS",
  "timestamp": "2026-08-19T10:15:00+05:30"
}
```

### Forecast response
```json
{
  "agent_type": "forecast",
  "severity": "warning",
  "predicted_generation_kwh": 40.0,
  "historical_consumption_kwh": 75.0,
  "shortfall_kwh": 35.0,
  "battery_capacity_kwh": 5.0,
  "forecast_period_days": 7,
  "daily_forecast": [
    {"date": "2026-08-20", "predicted_generation_kwh": 5.8,
     "cloud_cover_pct": 60, "ghi_wm2": 300}
  ],
  "recommendation_code": "REDUCE_USAGE_AND_PREPARE_BACKUP"
}
```

### Advocate response
```json
{
  "agent_type": "advocate",
  "status": "discrepancy",
  "exported_kwh": 120.0,
  "credited_kwh": 105.0,
  "expected_credit_kwh": 120.0,
  "difference_kwh": 15.0,
  "financial_impact_inr": 97.50,
  "recommendation_code": "REVIEW_BILL",
  "explanation": "15 kWh appears to be missing from the credited export."
}
```

---

## 11. Shared enums and recommendation codes

| Field | Allowed values |
|---|---|
| `performance.status` | `normal`, `warning`, `critical` |
| `performance.cause` | `normal`, `weather`, `soiling`, `shading`, `clipping`, `fault`, `unknown` |
| `forecast.severity` | `info`, `warning`, `critical` |
| `advocate.status` | `verified`, `discrepancy`, `needs_review` |
| `recommendation_code` | `CLEAN_PANELS`, `CHECK_SHADING`, `CHECK_INVERTER`, `MONITOR`, `PREPARE_BACKUP`, `REDUCE_USAGE`, `REVIEW_BILL` |

---

## 12. Error contract

```json
{
  "error": {
    "code": "WEATHER_SERVICE_UNAVAILABLE",
    "message": "Weather data is temporarily unavailable.",
    "request_id": "abc123"
  }
}
```

| Code | Meaning |
|---|---|
| 400 | invalid request |
| 401 | unauthenticated |
| 403 | unauthorized |
| 404 | not found |
| 422 | validation error |
| 503 | dependency unavailable |

**Frontend must never display backend stack traces.**

---

## 13. Environment variables

```bash
# Backend
SUPABASE_URL=
SUPABASE_SERVICE_ROLE_KEY=
WEATHER_BASE_URL=https://api.open-meteo.com
MODEL_DIR=./app/ml/models
DEFAULT_TARIFF_INR=6.50
OPENAI_API_KEY=          # optional

# Flutter
API_BASE_URL=
SUPABASE_URL=
SUPABASE_ANON_KEY=
```

**Security:** the service-role key and LLM key are backend-only. Flutter gets only public/anon configuration.

---

## 14. ML model artifacts

| Agent | Model | Artifact | Runtime |
|---|---|---|---|
| Performance | Isolation Forest | `.joblib` | FastAPI |
| Performance | Random Forest Classifier | `.joblib` | FastAPI |
| Forecast | XGBoost Regressor | `.joblib` | FastAPI |

- Models are trained offline and loaded for inference.
- Store model artifacts in backend model storage; never bundle them into Flutter.
- Record `model_version` in agent results.
- Training datasets remain outside the mobile application.

---

## 15. Data sources

| Data | Source | Agent | Use |
|---|---|---|---|
| PV telemetry | PVDAQ / synthetic / user telemetry | Performance | Actual system behavior |
| Weather | Open-Meteo | Performance + Forecast | Current/history/forecast weather |
| Consumption | User telemetry / utility history / synthetic | Forecast | Demand baseline |
| Billing/export | User billing/meter records | Advocate | Credit verification |
| System profile | Supabase | All | Capacity/location/battery/tariff |

---

## 16. Parallel development / collision prevention

- Use feature branches: `feature/frontend-*`, `feature/backend-*`, `feature/agent1-*`, `feature/agent2-*`, `feature/agent3-*`.
- Database changes must be migrations, not undocumented manual edits.
- API changes require updating this document AND frontend DTOs together.
- Agent internals can change freely if external contracts stay stable.

### Team ownership

| Team | Works on | Must preserve |
|---|---|---|
| Frontend | Screens, widgets, charts, localization, state, API client | API paths, field names, units, enum values |
| Backend | FastAPI, schemas, auth, DB services | Published response contracts |
| Agent 1 | ML training, pvlib, diagnosis | Performance response contract |
| Agent 2 | Billing rules, optional LLM | Advocate response contract |
| Agent 3 | XGBoost, forecast, optimization | Forecast response contract |
| DB | Migrations, indexes, RLS | API semantics |

---

## 17. Mock mode — essential for parallel work

Frontend should never wait for trained models or final database logic. FastAPI should expose mock responses using the **exact production schemas**.

```
APP_MODE=mock

GET /api/v1/dashboard
GET /api/v1/performance/current
GET /api/v1/forecast/7day
GET /api/v1/advocate/current
```

- Mock and production responses must have identical fields and enums.
- Frontend can finish ALL screens against mock mode.
- Backend replaces mock services internally without requiring Flutter changes.

---

## 18. Recommended project structure

```
solarnexus/
├── frontend/                  # Flutter
├── backend/
│   ├── app/
│   │   ├── api/
│   │   ├── agents/
│   │   ├── ml/models/
│   │   ├── services/
│   │   ├── schemas/
│   │   └── main.py
│   └── requirements.txt
├── ml/
│   ├── performance/
│   └── forecast/
├── data/
│   └── sample/
├── docs/
│   └── API_CONTRACT.md
└── README.md
```

---

## 19. End-to-end working sequence

```
User → Flutter login
     → FastAPI dashboard
     → identify user + solar system
     → Agent 1: telemetry + weather → anomaly → diagnosis → loss
     → Agent 3: forecast + history → XGBoost → 7-day generation
     → Agent 3: generation vs consumption → shortage/surplus
     → Agent 2: billing/export → discrepancy check
     → save results to Supabase
     → FastAPI returns stable JSON
     → Flutter renders cards/charts/alerts
     → English/Tamil recommendation
```

---

## 20. Entire application requirements checklist

- [ ] Flutter SDK + Dart
- [ ] Python virtual environment
- [ ] FastAPI + Uvicorn
- [ ] Supabase PostgreSQL + Auth + Storage
- [ ] Open-Meteo access
- [ ] PVDAQ/synthetic development data
- [ ] Agent 1: pvlib + scikit-learn + Isolation Forest + Random Forest
- [ ] Agent 2: deterministic billing calculations + optional LLM
- [ ] Agent 3: XGBoost + historical generation/consumption
- [ ] Saved ML artifacts + model versions
- [ ] Shared Pydantic schemas and Flutter DTOs
- [ ] English/Tamil localization
- [ ] Environment variables and secret management
- [ ] Git branch ownership and database migrations
- [ ] Mock API mode
- [ ] API contract tests

---

## 21. Definition of Done

- [ ] Frontend runs completely in mock mode.
- [ ] Frontend switches to real FastAPI by changing `API_BASE_URL` only.
- [ ] Every endpoint returns the documented schema.
- [ ] All numeric fields use fixed units.
- [ ] ML models load once at backend startup.
- [ ] Database migrations reproduce the required schema.
- [ ] No secret keys are shipped in Flutter.
- [ ] Agent failures return controlled errors.
- [ ] Localization uses stable translation keys.
- [ ] Full demo works from login → dashboard → agent result → recommendation.

---

## 22. Final team rule

The most important boundary is: **Flutter → FastAPI → Agents/Database.**

Frontend developers should not depend directly on agent internals or raw
database schemas. Backend developers can change models, feature
engineering and database implementation behind the API contract. This
allows both teams to develop in parallel with minimal merge and
integration collisions.

---

## 23. Notes for Claude Code sessions

- If working in the `frontend/` (Flutter) repo: never add HTTP calls
  outside `ApiService`/`ApiClient`; always build/verify against
  `APP_MODE=mock` responses first; match field names and enums in
  Section 10–11 exactly; do not invent new response fields.
- If working in the `backend/` (FastAPI) repo: implement mock responses
  (Section 17) before wiring real ML/DB logic, so the endpoint shape is
  locked early; keep agent logic inside `app/agents/`, never inline in
  route handlers; load `.joblib` models once at startup (Section 14),
  never per-request.
- Any change to an endpoint path, field name, unit, or enum value is a
  **contract change** — update this file in the same commit as the code
  change, on both repos if applicable.