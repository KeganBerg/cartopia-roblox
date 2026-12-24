--!nocheck
-- Draws a build-your-own track's stage (shared/TrackStage) with a demo lap that uses every piece,
-- in each look, and writes parts and cameras for tools/emulate/render.mjs:
--
--   lune run tools/emulate/trackstage.luau build/place.rbxl [theme]
--
-- writes build/trackstage-<theme>.json and build/trackstage-<name>-cam.json. BUILDING=1 draws
-- the builder's grid. PIECE=<kind> draws one tray preview instead (build/trackpiece-<kind>.json).

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Gui = require("./gui")
local Vector3 = roblox.Vector3

local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local TrackKit = emu.require(RS.Shared.TrackKit)
local TrackStage = emu.require(RS.Shared.TrackStage)
local theme = process.args[2] or "raceway"

-- The demo lap (every road piece) and some scenery.
local DEMO = "S321s421o521s621j721s921kb32rb40sb50xb60rb72sb80lb90wac1s9c3b8c3s6d3B5d3c3c0s3b2s3a2s392s382s372c363s461s561s661s761s861s961sa61sc61cd61sd52sd42sd32sd22cd12sc13sb13sa13s913s813s713s613s513s413s313c213c220"
local pieces = TrackKit.decode(DEMO)
for _, s in { { "stand", 4, 3, 2 }, { "stand", 5, 3, 2 }, { "stand", 6, 3, 2 }, { "lights", 7, 3, 0 }, { "flags", 8, 4, 0 }, { "tyres", 9, 3, 0 }, { "trees", 6, 9, 0 }, { "trees", 7, 9, 0 }, { "trees", 5, 10, 0 }, { "trees", 8, 10, 0 }, { "tyres", 12, 3, 0 }, { "stand", 6, 7, 0 }, { "stand", 7, 7, 0 }, { "lights", 9, 7, 0 }, { "trees", 0, 8, 0 }, { "trees", 0, 10, 0 }, { "flags", 4, 14, 0 } } do
	table.insert(pieces, { k = s[1], x = s[2], z = s[3], r = s[4] })
end
assert(TrackKit.valid(pieces))
local walk = TrackKit.walk(pieces)
assert(walk.closed and walk.problem == nil, `demo walk {walk.problem}`)
local origin = Vector3.new(0, 0, 0)

local parts = {}
local function collect(root)
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 then
			table.insert(parts, Gui.partOf(d))
		end
	end
end

if process.env.PIECE then
	local m = TrackStage.preview(process.env.PIECE, theme)
	m.Parent = game.Workspace
	collect(m)
	fs.writeFile(`build/trackpiece-{process.env.PIECE}.json`, serde.encode("json", { parts = parts }))
	local size = TrackStage.previewSize(process.env.PIECE)
	local pv = m.WorldPivot.Position
	fs.writeFile(`build/trackpiece-{process.env.PIECE}-cam.json`, serde.encode("json", { from = { pv.X + size * 0.55, size * 0.75, pv.Z - size * 0.75 }, at = { pv.X, 0, pv.Z }, fov = 50, far = 4000 }))
	print(`piece {process.env.PIECE}: {#parts} parts`)
	return
end

local stage = TrackStage.build(pieces, walk, { origin = origin, theme = theme, name = "Thunder Canyon", building = process.env.BUILDING ~= nil, parent = game.Workspace })
collect(stage)
fs.writeFile(`build/trackstage-{theme}.json`, serde.encode("json", { parts = parts }))
print(`stage {theme}: {#parts} parts drawn, {stage:GetAttribute("Parts")} made`)

local line = TrackKit.line(pieces, walk)
print(`lap {math.floor(line.length)} studs`)
local function cam(name, from, at, fov)
	fs.writeFile(`build/trackstage-{name}-cam.json`, serde.encode("json", { from = { from.X, from.Y, from.Z }, at = { at.X, at.Y, at.Z }, fov = fov or 60, far = 8000 }))
end
local T = TrackKit.TILE
local mid = 8 * T
cam("aerial", Vector3.new(mid + 200, 900, -500), Vector3.new(mid, 0, mid * 0.8), 55)
cam("top", Vector3.new(mid, 1700, mid - 1), Vector3.new(mid, 0, mid), 50)
-- Driver's eye on the grid, looking at the gantry.
local gx, gy, gz, dx, dz = TrackKit.at(line, -40)
cam("grid", Vector3.new(gx, gy + 6, gz), Vector3.new(gx + dx * 60, gy + 8, gz + dz * 60), 70)
-- Chase view at the jump's run-up.
local function along(s, back, up, ahead)
	local x, y, z, ddx, ddz = TrackKit.at(line, s)
	return Vector3.new(x - ddx * back, y + up, z - ddz * back), Vector3.new(x + ddx * ahead, y + 4, z + ddz * ahead)
end
local function sOf(kind)
	for _, pt in line.points do
		if pt.kind == kind then
			return (pt.s - line.startS) % line.length
		end
	end
	return 0
end
local f, a = along(sOf("jump") + 10, 30, 12, 60)
cam("jump", f, a, 70)
f, a = along(sOf("loop") + 10, 60, 14, 50)
cam("loop", f, a, 70)
f, a = along(sOf("ramp") + 8, 30, 10, 60)
cam("bridge", f, a, 70)
f, a = along(sOf("bank") + 4, 26, 10, 60)
cam("bank", f, a, 70)
-- From over the stands at the start.
cam("stands", Vector3.new(5 * T, 60, 1.5 * T - 90), Vector3.new(5.5 * T, 10, 3.5 * T), 60)
