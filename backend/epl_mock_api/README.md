# Mock Fantasy League API (EPL)

This project is a **self-contained mock backend** for your fantasy sports app. It ships with:
- Rich JSON datasets for **EPL teams**, **players**, **fixtures**, **matches**, **standings**, **points**, **users**, **user teams**, **transfers**, **trades**, **historical stats**, **notifications**, **how-to-play**, and **leaderboard**.
- **Team badges** and **player photos** (synthetic, generated locally).
- A **FastAPI** server exposing endpoints aligned with your spec.

## Quick Start

1. Create and activate a Python environment (optional but recommended):
   ```bash
   python3 -m venv .venv
   source .venv/bin/activate  # Windows: .venv\Scripts\activate
   ```
2. Install dependencies:
   ```bash
   pip install -r requirements.txt
   ```
3. Run the API:
   ```bash
   uvicorn server.main:app --reload --port 8000
   ```
4. Open the interactive docs:
   - Swagger UI: http://localhost:8000/docs
   - Redoc: http://localhost:8000/redoc

## Static Assets
- Team badges: `/static/badges/<id>_<short>.png`
- Player photos: `/static/players/<playerId>.png`

## Endpoints (covered)
- `GET /players` (filters: `teamId`, `position`, `q`)
- `GET /players/{id}`
- `GET /players/{id}/statistics`
- `GET /teams`, `GET /teams/{id}`, `POST /teams`, `PUT /teams`
- `GET /fixtures`, `GET /fixtures/{id}`
- `GET /matches/cm`, `GET /matches/up`
- `GET /standings`
- `GET, PUT /points`
- `POST /users`, `POST /users/login`
- `GET /users/{id}/teams`
- `GET, POST /transfers`
- `GET, POST /trades`
- `GET /historical-stats`
- `GET /notifications`
- `GET /how-to-play`
- `GET /leaderboard`

## Notes
- Data are **synthetic** but realistic; use them to **simulate and test** app behavior.
- You can edit any JSON file under `data/` while the server is running.
- CORS is enabled for development convenience.

## Project Structure
```
epl_mock_api/
├── data/
├── images/
│   ├── badges/
│   └── players/
├── server/
│   └── main.py
└── requirements.txt
```
