#!/usr/bin/env python3
"""Turns a throwaway COPY of the repo into the prize films' Studio check: linezerobuild's in-memory
saves and tools/studio/cardfilm's script.

  python tools/studio/cardfilmbuild.py <copy>      (the copy must be under the temp folder)
  python tools/studio/cardfilmbuild.py <copy> "sewer manor past55"
      measures those films by itself, 7 minutes into Play (Studio's frame rate isn't steady before),
      and prints them as CARDFILM lines: Studio's own log keeps them if the link to it drops
  rojo build <copy> -o <copy>/cardfilm.rbxl

Play it only when it says FAKECHECK real=0. Never publish what it builds."""
import json, pathlib, subprocess, sys

if len(sys.argv) not in (2, 3):
    sys.exit(__doc__)
root = pathlib.Path(sys.argv[1]).resolve()
if subprocess.run([sys.executable, str(pathlib.Path(__file__).with_name("linezerobuild.py")), str(root)]).returncode:
    sys.exit(1)
# (Daily Rewards, the Daily Spin and the flashing lights notice would come up over the film: with
# them gone nobody has to click in the game view.)
for name, old in {
    "LoginRewards": "local function tryNow(ctx: any)\n",
    "DailySpin": "function DailySpin.tryOpen(ctx: any)\n",
    "FlashWarning": "local function queue(ctx: any)\n",
}.items():
    f = root / f"src/client/Popups/{name}.luau"
    s = f.read_text(encoding="utf-8")
    if s.count(old) != 1:
        sys.exit(f"cardfilmbuild: {name} has changed, look for: {old}")
    f.write_text(s.replace(old, old + "\tif true then\n\t\treturn\n\tend\n"), encoding="utf-8", newline="\n")
p = root / "default.project.json"
d = json.loads(p.read_text(encoding="utf-8"))
d["name"] = "CartopiaCardFilm"
d["tree"]["StarterPlayer"]["StarterPlayerScripts"]["CardFilmCheck"] = {"$path": "tools/studio/cardfilm.client.luau"}
p.write_text(json.dumps(d, indent=2), encoding="utf-8")

# A label, so nobody takes it for the game, and the films to measure by itself.
ids = sys.argv[2] if len(sys.argv) == 3 else ""
c = root / "tools/studio/cardfilm.client.luau"
c.write_text(c.read_text(encoding="utf-8") + """
do
	local gui = Instance.new("ScreenGui")
	gui.DisplayOrder, gui.ResetOnSpawn = 1000, false
	local l = Instance.new("TextLabel")
	l.Text, l.TextSize, l.TextColor3 = "TEST BUILD", 14, Color3.new(0, 0, 0)
	l.BackgroundColor3 = Color3.fromRGB(90, 230, 90)
	l.AnchorPoint, l.Position, l.Size = Vector2.new(0, 1), UDim2.fromScale(0, 1), UDim2.fromOffset(110, 20)
	l.Parent = gui
	gui.Parent = player.PlayerGui
	local ids = %s
	if ids ~= "" then
		task.delay(420, function()
			player:SetAttribute("CfGo", ids)
		end)
	end
end
""" % json.dumps(ids), encoding="utf-8")
