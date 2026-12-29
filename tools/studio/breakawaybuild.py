#!/usr/bin/env python3
"""Turns a throwaway COPY of the repo into the Breakaway's Studio check: the police chases' build
(in-memory saves, a way to stand the player anywhere in a car) with tools/studio/breakawaytour's two
scripts, which play the whole hunt by themselves a minute into Play, stand-ins for other players too.

  python tools/studio/breakawaybuild.py <copy>      (the copy must be under the temp folder)
  python tools/studio/breakawaybuild.py <copy> short   (two chases, then one that times its marks: about 4 min)
  rojo build <copy> -o <copy>/breakaway.rbxl

It prints FAKECHECK: play the place only when it says real=0. Never publish what it builds."""
import json, pathlib, runpy, sys

here = pathlib.Path(__file__).resolve().parent
short = sys.argv[2:] == ["short"]
if len(sys.argv) != 2 and not short:
    sys.exit(__doc__)
sys.argv = sys.argv[:2]
runpy.run_path(str(here / "chasebuild.py"), run_name="__main__")  # stops here if a store is left
root = pathlib.Path(sys.argv[1]).resolve()


def patch(name, swaps):
    f = root / name
    s = f.read_text(encoding="utf-8")
    for old, new in swaps:
        if s.count(old) != 1:
            sys.exit(f"breakawaybuild: {name} has changed, look for: {old}")
        s = s.replace(old, new)
    f.write_text(s, encoding="utf-8", newline="\n")


# The tour's hold on the server's one: its state, the day, and stand-ins for other players.
patch("src/server/Breakaway.luau", [
    ("return B.day(DateTime.now().UnixTimestampMillis)", "return B.day(DateTime.now().UnixTimestampMillis) + ((_G :: any).BkDay or 0)"),
    ("\ttell()\n\tinfo.Parent = ReplicatedStorage\n", "\ttell()\n\tinfo.Parent = ReplicatedStorage\n\t;(_G :: any).Bk = { self = self, quests = quests, tell = tell }\n"),
    ("\t\tlocal ok, out = pcall(self.step,", "\t\tfor uid, c in ((_G :: any).BkFakes or {}) :: any do\n\t\t\tcars[uid] = c\n\t\tend\n\t\tlocal ok, out = pcall(self.step,"),
    ("\t\t\tlocal player = Players:GetPlayerByUserId(o[1])\n", "\t\t\tlocal player = Players:GetPlayerByUserId(o[1])\n\t\t\tif (_G :: any).BkSay then\n\t\t\t\t(_G :: any).BkSay(o[1], o[2])\n\t\t\tend\n"),
])
# (Nothing opens itself over the pictures: nobody clicks in the game view.)
for name, old in {
    "LoginRewards": "local function tryNow(ctx: any)\n",
    "DailySpin": "function DailySpin.tryOpen(ctx: any)\n",
    "FlashWarning": "local function queue(ctx: any)\n",
    "FirstWelcome": "function FirstWelcome.start(ctx: any)\n",
    "Bought": "function Bought.start(ctx: any)\n",  # (the account's own passes, new to an empty save)
}.items():
    patch(f"src/client/Popups/{name}.luau", [(old, old + "\tif true then\n\t\treturn\n\tend\n")])
# (A town past the tutorial, so its cards don't come up over the chase.)
old = "\t\tself.store.useGame.getState().tick(self.now())\n\tend)\n\tself.opening = false\n"
patch("src/server/Towns.luau", [(old, "\t\tself.store.useGame.setState({ tutorial = Tutorial.DONE, level = 12 })\n" + old)])
if short:
    f = root / "tools/studio/breakawaytour.client.luau"
    s = f.read_text(encoding="utf-8")
    a, b = s.index("\t\t-- A link in each place:"), s.index("\tend, debug.traceback)")
    s = s[:a] + """\t\tfor _, c in { { 4, 600, 0, { { beside = { 14, 26, 6 } }, { beside = { -14, 20, 4 } } } }, { 5, 600, 15, { { beside = { -14, 34, 10 } } } } } do
\t\t\task:InvokeServer("day")
\t\t\tchase(c[1], c[2], c[3], c[4])
\t\t\twait_(8)
\t\tend
\t\t-- Its marks there and gone, five seconds each, on one drive.
\t\task:InvokeServer("day")
\t\tlocal on = true
\t\tlocal turns = task.spawn(function()
\t\t\twhile true do
\t\t\t\tworkspace:SetAttribute("NoMarks", if on then nil else true)
\t\t\t\ttask.wait(1.5)
\t\t\t\tlocal n, t = 0, os.clock()
\t\t\t\twhile os.clock() - t < 3.5 do
\t\t\t\t\tRunService.RenderStepped:Wait()
\t\t\t\t\tn += 1
\t\t\t\tend
\t\t\t\tlocal f = workspace:FindFirstChild("Breakaway")
\t\t\t\tprint(string.format("BKFPS marks=%s fps=%.1f parts=%d", tostring(on), n / (os.clock() - t), if f then #f:GetChildren() else 0))
\t\t\t\ton = not on
\t\t\tend
\t\tend)
\t\tchase(5, 600, 0, {})
\t\ttask.cancel(turns)
""" + s[b:]
    f.write_text(s, encoding="utf-8", newline="\n")
    patch("src/client/Breakaway.luau", [
        ("local function drawTrail()\n", "local function drawTrail()\n\tif workspace:GetAttribute(\"NoMarks\") then\n\t\tClient.clearTrail()\n\t\tClient.dropTip()\n\t\treturn\n\tend\n"),
        ("side: number)\n\tlocal count = math.floor(w.len / PIECE)\n", "side: number)\n\tif workspace:GetAttribute(\"NoMarks\") then\n\t\treturn\n\tend\n\tlocal count = math.floor(w.len / PIECE)\n"),
    ])
p = root / "default.project.json"
d = json.loads(p.read_text(encoding="utf-8"))
d["name"] = "CartopiaBreakawayCheck"
d["tree"]["ServerScriptService"]["BreakawayTour"] = {"$path": "tools/studio/breakawaytour.server.luau"}
d["tree"]["StarterPlayer"]["StarterPlayerScripts"]["BreakawayTour"] = {"$path": "tools/studio/breakawaytour.client.luau"}
p.write_text(json.dumps(d, indent=2), encoding="utf-8")
print("breakawaybuild: ready")
