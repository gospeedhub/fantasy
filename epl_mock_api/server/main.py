from fastapi import FastAPI, HTTPException
from fastapi.staticfiles import StaticFiles
from fastapi.middleware.cors import CORSMiddleware
import json, os

BASE = os.path.dirname(os.path.dirname(__file__))
DATA = os.path.join(BASE, "data")

app = FastAPI(title="Mock Fantasy League API", version="1.0")

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# Serve images
app.mount("/static", StaticFiles(directory=os.path.join(BASE, "images")), name="static")

def load_json(name):
    with open(os.path.join(DATA, name), "r") as f:
        return json.load(f)

@app.get("/players")
def list_players(teamId: int | None = None, position: str | None = None, q: str | None = None):
    data = load_json("players.json")
    out = data
    if teamId:
        out = [p for p in out if p["teamId"] == teamId]
    if position:
        out = [p for p in out if p["position"].upper() == position.upper()]
    if q:
        ql = q.lower()
        out = [p for p in out if ql in p["name"].lower()]
    return out

@app.get("/players/{pid}")
def get_player(pid: int):
    data = load_json("players.json")
    for p in data:
        if p["id"] == pid:
            return p
    raise HTTPException(404, "Player not found")

@app.get("/players/{pid}/statistics")
def player_stats(pid: int):
    data = load_json("player_stats.json")
    if str(pid) in data:
        return data[str(pid)]
    # some dumps use int keys; try direct
    return data.get(pid) or HTTPException(404, "No stats")

@app.get("/teams")
def list_teams():
    return load_json("teams.json")

@app.get("/teams/{tid}")
def get_team(tid: int):
    for t in load_json("teams.json"):
        if t["id"] == tid:
            return t
    raise HTTPException(404, "Team not found")

@app.post("/teams")
def create_team(team: dict):
    teams = load_json("teams.json")
    team["id"] = max(t["id"] for t in teams) + 1
    teams.append(team)
    with open(os.path.join(DATA, "teams.json"), "w") as f:
        json.dump(teams, f, indent=2)
    return team

@app.put("/teams")
def update_team(team: dict):
    teams = load_json("teams.json")
    for i, t in enumerate(teams):
        if t["id"] == team.get("id"):
            teams[i] = team
            with open(os.path.join(DATA, "teams.json"), "w") as f:
                json.dump(teams, f, indent=2)
            return team
    raise HTTPException(404, "Team not found")

@app.get("/fixtures")
def fixtures():
    return load_json("fixtures.json")

@app.get("/fixtures/{fid}")
def fixture(fid: int):
    for f in load_json("fixtures.json"):
        if f["id"] == fid:
            return f
    raise HTTPException(404, "Fixture not found")

@app.get("/matches/cm")
def matches_completed():
    return load_json("matches_completed.json")

@app.get("/matches/up")
def matches_upcoming():
    return load_json("matches_upcoming.json")

@app.get("/standings")
def standings():
    return load_json("standings.json")

@app.get("/points")
def points(playerId: int | None = None):
    data = load_json("points.json")
    if playerId is None:
        return data
    return {str(playerId): data.get(str(playerId)) or data.get(playerId)}

@app.put("/points")
def update_points(payload: dict):
    data = load_json("points.json")
    data.update({str(k): v for k, v in payload.items()})
    with open(os.path.join(DATA, "points.json"), "w") as f:
        json.dump(data, f, indent=2)
    return {"updated": len(payload)}

@app.post("/users")
def register(user: dict):
    users = load_json("users.json")
    user["id"] = max(u["id"] for u in users) + 1
    users.append(user)
    with open(os.path.join(DATA, "users.json"), "w") as f:
        json.dump(users, f, indent=2)
    return user

@app.post("/users/login")
def login(user: dict):
    # mock login: any email passes
    return {"token": "mock-jwt-token", "user": user}

@app.get("/users/{uid}/teams")
def user_teams(uid: int):
    data = load_json("user_teams.json")
    return data.get(str(uid)) or {}

@app.get("/transfers")
def list_transfers():
    return load_json("transfers.json")

@app.post("/transfers")
def create_transfer(t: dict):
    trs = load_json("transfers.json")
    t["id"] = max([tr["id"] for tr in trs] or [0]) + 1
    trs.append(t)
    with open(os.path.join(DATA, "transfers.json"), "w") as f:
        json.dump(trs, f, indent=2)
    return t

@app.get("/trades")
def list_trades():
    return load_json("trades.json")

@app.post("/trades")
def create_trade(t: dict):
    trs = load_json("trades.json")
    t["id"] = max([tr["id"] for tr in trs] or [0]) + 1
    trs.append(t)
    with open(os.path.join(DATA, "trades.json"), "w") as f:
        json.dump(trs, f, indent=2)
    return t

@app.get("/historical-stats")
def historical():
    return load_json("historical_stats.json")

@app.get("/notifications")
def notifications():
    return load_json("notifications.json")

@app.get("/how-to-play")
def how_to_play():
    return load_json("how_to_play.json")

@app.get("/leaderboard")
def leaderboard():
    return load_json("leaderboard.json")
