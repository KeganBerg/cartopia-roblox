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

local lights = {}
local function build(into, pieces, frame)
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
local VIEWS = {
	hall = { hall, { 0, 9, 1 }, { 0, 9, 60 }, 75 },
	gate = { hall, { 0, 8, 62 }, { 0, 9, 96 }, 70 },
	booths = { hall, { 4, 8, 34 }, { -34, 8, 34 }, 65 },
	posters = { hall, { -4, 9, 34 }, { 34, 9, 34 }, 65 },
	back = { hall, { 0, 9, 40 }, { 0, 8, 0 }, 70 },
	clock = { hall, { 14, 8, 26 }, { 0, 10, 48 }, 60 },
}
for name, v in VIEWS do
	if not process.env.VIEWS or table.find(string.split(process.env.VIEWS, ","), name) then
		fs.writeFile(`build/station13-{name}.json`, serde.encode("json", { parts = v[1], lights = lights, night = { sun = 0.05, ambient = 0.9 } }))
		fs.writeFile(`build/station13-{name}.cam`, serde.encode("json", { from = v[2], at = v[3], fov = v[4], near = 0.3 }))
	end
end
