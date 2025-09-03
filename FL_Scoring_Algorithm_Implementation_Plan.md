# Fantasy League Scoring Algorithm – Implementation Plan (v1.0)

**Purpose.** This document defines a production-ready design for computing fantasy points from real match data and surfacing them in your application (backend + frontend). It aligns with your app’s API surface and scoring guidance in your document, including points for goals, assists, defensive actions, clean sheets, goalkeeper saves, cards, and optional granularity like shots on target and key passes.

_Last updated: 2025-09-01T04:01:43 (local build)_

---

## 1) Scope & Goals

- Convert **real-world player actions** into **fantasy points** that drive leaderboards and user standings.
- Support **weekly, monthly, and season** rankings, with deterministic recomputation when stats are corrected.
- Provide **transparent breakdowns** to users (how each point was earned).
- Keep rules **configurable** without code changes.

**Out of scope (v1.0):** official licensing of live stats feeds and non-free images/logos.

---

## 2) Scoring Rule Set (House Rules v1.0)

We combine your general scoring model (granular events like SOT/KP) with FPL-like position scaling for goals, and standard clean sheet & GK saves logic. All points are integers.

### 2.1 Position-Scaled Attacking
- **Goal scored**: `FWD: +4`, `MID: +5`, `DEF/GK: +6`
- **Assist (all positions)**: `+3`

### 2.2 Attacking Granularity
- **Shot on Target (SOT)**: `+1` each (optional toggle)
- **Key Pass (KP)**: `+1` each (optional toggle)

> Toggle SOT/KP on/off via config to match competitions that prefer classic FPL scoring (SOT/KP contribute to bonus only).

### 2.3 Defensive
- **Clean Sheet** (≥60 mins on pitch): `DEF/GK: +4`, `MID: +1`
- **Goal Conceded (DEF/GK)**: `-1` per **2** conceded (rounded down)
- **Tackle**: `+1` each (optional)
- **Block**: `+1` each (optional)
- **Interception**: `+1` each (optional)
- **Clearance**: `+1` each (optional)

### 2.4 Goalkeeping
- **Save**: `+1` per **3** saves (integer division)
- **Penalty Save**: `+5`

### 2.5 Discipline
- **Yellow Card**: `-1`
- **Red Card**: `-3`

### 2.6 Minutes Played (Optional Add-on)
- `1–59 mins`: `+1`
- `≥60 mins`: `+2`  
  Used by many fantasy games for consistency; make it a configurable module so rules can remain faithful to your core spec if preferred.

### 2.7 Bonus (Future Module)
- **Bonus Points System (BPS)**: `0–3` per match, driven by advanced metrics (passing, chance creation, etc.). Implement as a separate stage to keep v1.0 simple.

### 2.8 Tie-breakers
- Order for weekly/monthly winner tie-break: **(1)** total goals by lineup, **(2)** total assists, **(3)** fewest red cards, **(4)** fewest yellow cards, **(5)** coin flip/manual adjudication. (Configurable.)

---

## 3) Data Model

You can implement this in PostgreSQL, MySQL, or MongoDB. Here’s a relational model that works well with analytics.

### 3.1 Core Tables

**players**  
- `player_id (PK)`, `name`, `position` (`GK|DEF|MID|FWD`), `team_id`, nationality, meta

**teams**  
- `team_id (PK)`, `name`, `short_name`, etc.

**matches**  
- `match_id (PK)`, `home_team_id`, `away_team_id`, `kickoff`, `status` (`SCHEDULED|LIVE|FT`), `gw` (gameweek)

**player_match_stats** (raw, one row per player per match)  
- `player_id (FK)`, `match_id (FK)`, minutes, goals, assists, shots_on_target, key_passes, clean_sheet (bool), tackles, blocks, interceptions, clearances, saves, penalty_saves, goals_against, yellow_cards, red_cards, …  
- `source_hash` (for idempotency), `ingested_at`

**scoring_rulesets** (JSON config per season/competition)  
- `ruleset_id (PK)`, `season`, `is_active`, `config_json` (see §8.1)

**player_match_points** (derived)  
- `player_id`, `match_id`, `ruleset_id`, `points_total`, `breakdown_json` (per-metric contributions), `computed_at`  
- **PK**: (`player_id`, `match_id`, `ruleset_id`)

**user_teams**  
- `user_id`, `season`, `formation`, budget info, etc.

**user_lineups**  
- `user_id`, `gw`, `player_id`, `role` (`starter|bench`), `is_captain`, `is_vice`

**user_gw_points** (derived)  
- `user_id`, `gw`, `ruleset_id`, `points_total`, `breakdown_json`

**leaderboards**  
- `scope` (`weekly|monthly|season`), `scope_key` (e.g., `2024-09`), `user_id`, `points_total`, `rank`

### 3.2 Indexing
- `player_match_stats (match_id, player_id)`; `player_match_points (match_id)`; `user_lineups (gw, user_id)`; `user_gw_points (gw)`.
- Composite indexes ensure fast recompute by match or by gameweek.

---

## 4) Calculation Pipeline

### 4.1 Ingestion
- Consume provider stats (batch or webhook) → write to **player_match_stats** (raw).  
- Reject duplicates using **source_hash**: e.g., SHA-256 of `{{provider}}:{{match_id}}:{{player_id}}:{{payload_version}}`.

### 4.2 Points Engine
- Deterministic pure function: `points, breakdown = score(stats, ruleset)` (see §8.2).  
- For each `player_match_stats` row with `status IN ('LIVE','FT')`, compute and upsert into **player_match_points**.

### 4.3 Lineup Aggregation
- For each **user_lineups** in a gameweek, sum the players’ **player_match_points**.  
- Apply lineup rules (captain x2, vice fallback, bench boost, etc. — add in later).  
- Write to **user_gw_points**; update **leaderboards**.

### 4.4 Idempotency & Late Corrections
- If a provider updates stats, write a new `player_match_stats` row (or overwrite) and re-run scoring for affected match → cascade recompute of user totals & leaderboards.  
- Keep **breakdown_json** per player-match and per user-gw for audit.

### 4.5 Scheduling
- **Cron/Worker** tasks:  
  - `ingest-live` (every minute during matches)  
  - `compute-points` (every 2 minutes during matches, then once at FT and next morning for corrections)  
  - `rollup-leaderboards` (nightly)  

---

## 5) API Surface (Backend)

Use/extend your existing endpoints. All responses include `ruleset_id` when relevant.

- `GET /players/{{id}}/statistics` → **player_match_stats** rollups for the season.  
- `PUT /points` → accepts `{{ player_id: points }}` for admin/testing or bulk recompute triggers.  
- `GET /points?playerId=...` → returns the current points for targeted players.  
- `GET /standings` → team standings (if required).  
- `GET /leaderboard?scope=weekly&key=2024-09-01..2024-09-07` → user rankings.

**New (recommended):**
- `GET /config/scoring` → returns active ruleset JSON.  
- `PUT /config/scoring` (admin) → stage a new ruleset for next GW.  
- `POST /ingest/events` (admin/batch) → push match events/stats for testing environments.  
- `POST /recompute?match_id=...` (admin) → force recompute cascade for a match.

**Response example (`/players/{{id}}/statistics` merged view):**
```json
{
  "playerId": 123,
  "season": "2024/25",
  "totals": {
    "goals": 8, "assists": 5, "sot": 26, "keyPasses": 19,
    "cleanSheets": 7, "saves": 0, "goalsAgainst": 0,
    "yellowCards": 3, "redCards": 0
  },
  "fantasy": {
    "rulesetId": "v1.0",
    "pointsTotal": 134,
    "breakdown": {
      "goals": 40, "assists": 15, "sot": 26, "keyPasses": 19,
      "cleanSheets": 28, "cards": -3, "minutes": 9
    }
  }
}
```

---

## 6) Frontend Integration (Flutter)

### 6.1 Data Flow
- `PlayersListScreen` → uses `GET /players` + `/players/{{id}}/statistics` to render current season stats + points.  
- `TeamBuilder` → shows **projected** points using the same scoring function client-side (for “what-if” draft).  
- `MatchCenter` → polls or subscribes to updates (WebSocket/eventstream) to display live per-metric increments.

### 6.2 Presentation
- **Player Card**: show `pointsTotal`, `pointsDeltaLive`, and tappable **breakdown drawer**.  
- **Team Preview**: aggregate current lineup points; warn when over budget; show formation compliance.  
- **Leaderboard**: weekly/monthly toggle; search and pin friends.

### 6.3 Client-Side Projection
Bundle a mirror of the scoring config and a small pure function to compute **projected** points locally. The server remains the source of truth.

Pseudo-Dart function (projection only):
```dart
int projectPoints(Stats s, String position, Rules r) {
  int pts = 0;
  pts += s.goals * (position == 'FWD' ? 4 : position == 'MID' ? 5 : 6);
  pts += s.assists * 3;
  if (r.enableSOT) pts += s.sot;
  if (r.enableKP)  pts += s.keyPasses;
  if (s.minutes >= 60) {
    if (r.enableMinutes) pts += 2;
    if (s.cleanSheet) pts += (position == 'MID' ? 1 : (position == 'GK' || position == 'DEF') ? 4 : 0);
  } else if (r.enableMinutes && s.minutes > 0) {
    pts += 1;
  }
  if (position == 'GK' || position == 'DEF') {
    pts += (s.goalsAgainst ~/ 2) * -1;
  }
  if (position == 'GK') {
    pts += (s.saves ~/ 3);
    pts += s.penaltySaves * 5;
  }
  pts -= s.yellowCards;
  pts -= s.redCards * 3;
  return pts;
}
```

---

## 7) Edge Cases & Policy

- **Minutes threshold**: Clean sheet points only if `minutes ≥ 60` and `goalsAgainst == 0` while player on pitch.  
- **Substitutions**: Only minutes and events while on pitch count; keep raw provider timestamps for audit.  
- **Double/Blank GWs**: Use `gw` key on matches; aggregation sums over all matches in a GW.  
- **Rescinded Cards / Data Corrections**: Re-ingest corrected stats → recompute cascade.  
- **Own Goals & Penalties Missed**: Keep as optional negative metrics; off by default in v1.0.  
- **Captain/Vice & Chips**: Future module—add multiplicative modifiers after per-player sums.

---

## 8) Configuration & Code

### 8.1 Ruleset JSON (configurable at runtime)
```json
{
  "id": "v1.0",
  "enableSOT": true,
  "enableKP": true,
  "enableMinutes": true,
  "points": {
    "goal": { "FWD": 4, "MID": 5, "DEF": 6, "GK": 6 },
    "assist": 3,
    "cleanSheet": { "DEF": 4, "GK": 4, "MID": 1 },
    "gcPerTwo": -1,
    "savePerThree": 1,
    "penaltySave": 5,
    "yellow": -1,
    "red": -3,
    "minutes": { "under60": 1, "overEqual60": 2 }
  },
  "optional": {
    "tackle": 1,
    "block": 1,
    "interception": 1,
    "clearance": 1
  }
}
```

### 8.2 Backend Scoring Function (Python-like pseudocode)
```python
def score_player(stats: dict, position: str, rules: dict) -> tuple[int, dict]:
    P = rules["points"]
    b = {}

    # Goals & assists
    gpts = P["goal"][position] * stats.get("goals", 0); b["goals"] = gpts
    apts = P["assist"] * stats.get("assists", 0);       b["assists"] = apts

    # Optional attacking granularity
    if rules.get("enableSOT"): b["sot"] = stats.get("sot", 0) * 1
    if rules.get("enableKP"):  b["kp"]  = stats.get("keyPasses", 0) * 1

    # Minutes & clean sheet
    mins = stats.get("minutes", 0)
    if rules.get("enableMinutes"):
        b["minutes"] = P["minutes"]["overEqual60"] if mins >= 60 else (P["minutes"]["under60"] if mins > 0 else 0)

    if mins >= 60 and stats.get("cleanSheet", False):
        if position in ("DEF", "GK"): b["cleanSheet"] = P["cleanSheet"][position]
        elif position == "MID":       b["cleanSheet"] = P["cleanSheet"]["MID"]

    # Conceded goals
    if position in ("DEF","GK"):
        b["goalsAgainst"] = (stats.get("goalsAgainst", 0) // 2) * P["gcPerTwo"]

    # GK extras
    if position == "GK":
        b["saves"] = (stats.get("saves", 0) // 3) * P["savePerThree"]
        b["penaltySaves"] = stats.get("penaltySaves", 0) * P["penaltySave"]

    # Cards
    b["yellow"] = stats.get("yellowCards", 0) * P["yellow"]
    b["red"]    = stats.get("redCards", 0) * P["red"]

    # Optional defensive granular
    for k in ("tackle","block","interception","clearance"):
        if k in rules.get("optional", {}):
            b[k] = stats.get(k + "s", 0) * rules["optional"][k]

    total = sum(b.values())
    return total, b
```

### 8.3 Compute & Persist
- Wrap the scoring function in a service that:
  1. Fetches `ruleset` (cache in memory for 60s).  
  2. Reads `player_match_stats` rows for a given match.  
  3. Computes `player_match_points` with breakdown.  
  4. Triggers **user_gw_points** & **leaderboards** rollups.

---

## 9) Observability

- **Logs**: structured logs for each recompute (match_id, count updated, elapsed).  
- **Metrics**: Prometheus counters for ingested rows, scored rows, recomputes, and latency.  
- **Tracing**: instrument ingestion → scoring → rollup to find bottlenecks.

---

## 10) Testing Strategy

- **Unit tests**: per-metric test vectors (see §10.1).  
- **Golden tests**: full-match snapshots with expected totals.  
- **Property tests**: invariants (e.g., removing all events yields 0).  
- **Load tests**: score 10k players across multi-match GWs.  
- **Contract tests**: ensure API shapes remain stable.

### 10.1 Example Test Vectors
```json
[
  {
    "name": "FWD scores a brace + 1 assist (90')",
    "position": "FWD",
    "stats": {"goals": 2, "assists": 1, "minutes": 90, "sot": 3},
    "expect": 4*2 + 3 + 2  + 3  # goals + assist + minutes + SOT
  },
  {
    "name": "GK clean sheet with 4 saves (90')",
    "position": "GK",
    "stats": {"minutes": 90, "cleanSheet": true, "saves": 4, "goalsAgainst": 0},
    "expect": 4 + 1 + 2  # CS + (4//3)*1 + minutes
  },
  {
    "name": "DEF concedes 3, plays 70'",
    "position": "DEF",
    "stats": {"minutes": 70, "goalsAgainst": 3},
    "expect": 2 + (-1)  # minutes + floor(3/2)*-1
  }
]
```

---

## 11) Deployment & Operations

- **Config toggles** (feature flags): enable/disable SOT/KP/minutes/BPS per competition.  
- **Blue/Green ruleset rollout**: store upcoming ruleset and activate at GW boundary.  
- **Backfills**: one-off job to rescore historical data (per season).  
- **Backups**: daily snapshots of rules and derived tables.

---

## 12) Rollout Plan

1. Implement scoring engine + ruleset loader.  
2. Backfill previous GWs using mock provider data.  
3. Wire `GET /points`, `PUT /points`, `GET /players/{{id}}/statistics` to derived store.  
4. Expose breakdowns in the UI.  
5. Enable SOT/KP toggles and minutes points after initial pilot.  
6. Add captains/bench-boost modules, then BPS.

---

## Appendix A – Minimal SQL DDL (sketch)

```sql
CREATE TABLE scoring_rulesets (
  ruleset_id TEXT PRIMARY KEY,
  season TEXT NOT NULL,
  is_active BOOLEAN DEFAULT FALSE,
  config_json JSONB NOT NULL
);

CREATE TABLE player_match_stats (
  player_id BIGINT NOT NULL,
  match_id BIGINT NOT NULL,
  minutes INT DEFAULT 0,
  goals INT DEFAULT 0,
  assists INT DEFAULT 0,
  sot INT DEFAULT 0,
  key_passes INT DEFAULT 0,
  clean_sheet BOOLEAN DEFAULT FALSE,
  tackles INT DEFAULT 0,
  blocks INT DEFAULT 0,
  interceptions INT DEFAULT 0,
  clearances INT DEFAULT 0,
  saves INT DEFAULT 0,
  penalty_saves INT DEFAULT 0,
  goals_against INT DEFAULT 0,
  yellow_cards INT DEFAULT 0,
  red_cards INT DEFAULT 0,
  source_hash TEXT,
  ingested_at TIMESTAMP DEFAULT now(),
  PRIMARY KEY (player_id, match_id)
);

CREATE TABLE player_match_points (
  player_id BIGINT NOT NULL,
  match_id BIGINT NOT NULL,
  ruleset_id TEXT NOT NULL,
  points_total INT NOT NULL,
  breakdown_json JSONB NOT NULL,
  computed_at TIMESTAMP DEFAULT now(),
  PRIMARY KEY (player_id, match_id, ruleset_id)
);
```

---

## Appendix B – Example Breakdown (per player-match)

```json
{
  "playerId": 1005,
  "matchId": 99871,
  "rulesetId": "v1.0",
  "breakdown": {
    "goals": 10,
    "assists": 3,
    "sot": 2,
    "kp": 1,
    "cleanSheet": 0,
    "goalsAgainst": 0,
    "saves": 0,
    "penaltySaves": 0,
    "yellow": 0,
    "red": 0,
    "minutes": 2
  },
  "pointsTotal": 18
}
```

---

### End of document