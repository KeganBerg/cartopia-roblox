#!/usr/bin/env python3
"""Turns a throwaway COPY of the repo into the crews' Studio check for two players (hudbuild.py's in-memory
saves and quiet pop-ups, tools/studio/crewtour's two scripts): headquarters, squads and a showdown.

  python tools/studio/crewbuild.py <copy>      (the copy must be under the temp folder)
  rojo build <copy> -o <copy>/crew.rbxl

It prints FAKECHECK: play the place only when it says real=0 (Server & Clients, 2 players). The server
prints CREWTOUR ok/FAIL for each step. Never publish what it builds."""
import json, pathlib, runpy, sys

here = pathlib.Path(__file__).resolve().parent
if len(sys.argv) != 2:
    sys.exit(__doc__)
runpy.run_path(str(here / "hudbuild.py"), run_name="__main__")  # stops here if a store is left
root = pathlib.Path(sys.argv[1]).resolve()


def swap(file, old, new):
    f = root / file
    s = f.read_text(encoding="utf-8")
    if s.count(old) != 1:
        sys.exit(f"crewbuild: {file} has changed, look for: {old}")
    f.write_text(s.replace(old, new), encoding="utf-8", newline="\n")


# (Nothing opens itself over the town.)
for name, old in {
    "LoginRewards": "function LoginRewards.start(ctx: any)\n",
    "FirstWelcome": "function FirstWelcome.start(ctx: any)\n",
    "Bought": "function Bought.start(ctx: any)\n",
}.items():
    swap(f"src/client/Popups/{name}.luau", old, old + "\tif true then\n\t\treturn\n\tend\n")
# What the tour needs to reach.
swap("src/server/init.server.luau", "-- Invite rewards (server/Invites): a new player who joined from", ";(_G :: any).CrewTour = { crews = crews, towns = towns, store = require(Game.store), hooks = QuestHooks }\n-- Invite rewards (server/Invites): a new player who joined from")
# A showdown down the first straight only, so the tour just holds W.
swap("src/server/TeamUp.luau", 'route.id, route.name = "showdown", "Crew Showdown"\n', 'route.id, route.name = "showdown", "Crew Showdown"\n\troute.points, route.length = { route.points[1] }, 300\n')
swap("src/client/CarDrive.luau", "\tif UserInputService:GetFocusedTextBox() then\n\t\tmove = Vector3.zero\n", "\tmove = (_G :: any).CtMove or move\n\tif UserInputService:GetFocusedTextBox() then\n\t\tmove = Vector3.zero\n")
p = root / "default.project.json"
d = json.loads(p.read_text(encoding="utf-8"))
d["name"] = "CartopiaCrewCheck"
d["tree"]["ServerScriptService"].pop("ChaseTour", None)
players = d["tree"]["StarterPlayer"]["StarterPlayerScripts"]
players.pop("ChaseTour", None)
players.pop("HudTour", None)
d["tree"]["ServerScriptService"]["CrewTour"] = {"$path": "tools/studio/crewtour.server.luau"}
players["CrewTour"] = {"$path": "tools/studio/crewtour.client.luau"}
p.write_text(json.dumps(d, indent=2), encoding="utf-8")
print("crewbuild: ready")
