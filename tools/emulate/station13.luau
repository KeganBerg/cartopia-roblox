--!nocheck
-- Station 13's rooms in 3D (shared/StationRooms), one scene file per view, for render.mjs:
--   lune run tools/emulate/station13.luau build/place.rbxl
--   node tools/emulate/render.mjs /tmp/web build/station13-<view>.json out.png - "$(cat build/station13-<view>.cam)"
-- VIEWS=hall,gate picks some.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local CFrame = roblox.CFrame
local Emu = require("./roblox")
local Gui = require("./gui")
local emu = Emu.load(process.args[1] or "build/place.rbxl")
require("./faces")(emu)
local game = emu.game
local SH = game:GetService("ReplicatedStorage").Shared
local Farmland = emu.require(game:GetService("StarterPlayer").StarterPlayerScripts.Client.Farmland)
local Rooms = emu.require(SH.StationRooms)
local Station = emu.require(SH.StationThirteen)

local lightsOf = {}
local function build(into, pieces, frame)
	lightsOf[into] = lightsOf[into] or {}
	local lights = lightsOf[into]
	for _, p in pieces do
		local ok, part = pcall(Farmland.makePart, p, frame or CFrame.new())
		if ok and part then
			table.insert(into, Gui.partOf(part))
			if p.light then
				local at = part.CFrame.Position
				table.insert(lights, { kind = "PointLight", at = { at.X, at.Y, at.Z }, color = p.light.colour, range = p.light.range, brightness = p.light.brightness * 0.3 })
			end
		else
			print(p.n, part)
		end
	end
end
local hall = {}
build(hall, Rooms.pieces("hall"))
print("hall", #hall)
build(hall, Rooms.hallNumbers(Station.hall(4242).digits))
for _, s in { -1, 1 } do
	build(hall, Rooms.leaf(s), CFrame.new(s * -Rooms.GATE.w / 2, 0, Rooms.GATE.v))
end
local tunnel, train, cab, depot = {}, {}, {}, {}
build(tunnel, Rooms.pieces("tunnel"))
for k = 1, Station.STRETCHES do
	for _, side in if Station.halves(k) then { -1, 1 } else { 0 } do
		build(tunnel, Rooms.arcLamps(k, side))
	end
end
build(train, Rooms.pieces("train"))
for n = 0, 12 do
	build(train, Rooms.passing(), CFrame.new(0, 0, -14 + n * Rooms.PASS))
end
build(train, Rooms.beam(), CFrame.new(0, 0, 40))
for k, kind in Station.CAR do
	if kind == "aisle" then
		for d = 1, Station.DOORS do
			local along, s = Rooms.doorAt(d)
			local v0 = Rooms.carAt(k)
			build(train, Rooms.aisleDoor(), CFrame.new(s * Rooms.DOORWAY / 2, Rooms.TRAIN.deck, v0 + along) * CFrame.Angles(0, if s < 0 then 0 else math.pi, 0) * CFrame.Angles(0, s * (0.4 + d * 0.4), 0))
		end
	end
end
build(cab, Rooms.pieces("cab"))
for n = 0, 7 do
	build(cab, Rooms.passing(true), CFrame.new(0, 0, 14 + n * Rooms.PASS))
end
build(depot, Rooms.pieces("depot"))
print("tunnel", #tunnel, "train", #train, "cab", #cab, "depot", #depot)
local R = Rooms.TRAIN.roof
local VIEWS = {
	tunnel = { tunnel, { 0, 8, 3 }, { 0, 5, 60 }, 75 },
	tunnelend = { tunnel, { 4, 7, 168 }, { 0, 8, 207 }, 70 },
	roof = { train, { 0, R + 9, -10 }, { 0, R + 1, 30 }, 75 },
	gap = { train, { 0, R + 8, 30 }, { 0, 8, 52 }, 70 },
	aisle = { train, { 0, 11, 52 }, { 0, 8, 80 }, 80 },
	ladder = { train, { 0, 10, 90 }, { 0, 11, 101 }, 85 },
	cab = { cab, { 0, 12, -4.5 }, { 0, 9, 9 }, 85 },
	depot = { depot, { 2, 12, 4 }, { 0, 7, 70 }, 78 },
	wagon = { depot, { 4, 9, 34 }, { 14, 6, 80 }, 75 },
	nose = { depot, { -8, 8, 78 }, { -28, 8, 50 }, 65 },
	hall = { hall, { 0, 9, 1 }, { 0, 9, 60 }, 75 },
	gate = { hall, { 0, 8, 62 }, { 0, 9, 96 }, 70 },
	booths = { hall, { 4, 8, 34 }, { -34, 8, 34 }, 65 },
	posters = { hall, { -4, 9, 34 }, { 34, 9, 34 }, 65 },
	back = { hall, { 0, 9, 40 }, { 0, 8, 0 }, 70 },
	clock = { hall, { 14, 8, 26 }, { 0, 10, 48 }, 60 },
}
for name, v in VIEWS do
	if not process.env.VIEWS or table.find(string.split(process.env.VIEWS, ","), name) then
		fs.writeFile(`build/station13-{name}.json`, serde.encode("json", { parts = v[1], lights = lightsOf[v[1]], night = { sun = 0.05, ambient = 0.9 } }))
		fs.writeFile(`build/station13-{name}.cam`, serde.encode("json", { from = v[2], at = v[3], fov = v[4], near = 0.3 }))
	end
end
