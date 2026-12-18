--!nocheck
-- Draws the Cartopia Dragway (shared/Dragway, built by server/World) and writes parts and cameras
-- for tools/emulate/render.mjs:
--
--   lune run tools/emulate/dragway.luau build/place.rbxl
--
-- writes build/dragway.json and build/dragway-<name>-cam.json.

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
local SSS = game:GetService("ServerScriptService")
local TownView = emu.require(SSS.Server.TownView)
local World = emu.require(SSS.Server.World)
local Dragway = emu.require(RS.Shared.Dragway)
TownView.sharedGround = true
local world = World.build(game.Workspace, TownView.MEADOW, function(p)
	TownView.groundTexture(p, "meadow", Vector3.new(80, 0, 80))
end, TownView.GRASS)

local parts = {}
for _, d in game.Workspace:GetDescendants() do
	if d:IsA("BasePart") and d.Transparency < 1 then
		local p = d.CFrame.Position
		if p.X > 300 and p.X < 2300 and p.Z > -2300 and p.Z < 300 then
			table.insert(parts, Gui.partOf(d))
		end
	end
end
fs.writeFile("build/dragway.json", serde.encode("json", { parts = parts }))
print(`dragway: {#parts} parts drawn`)
local function w(u, y, s)
	local x, z = Dragway.toWorld(u, s)
	return Vector3.new(x, y, z)
end
local function cam(name, from, at, fov)
	fs.writeFile(`build/dragway-{name}-cam.json`, serde.encode("json", { from = { from.X, from.Y, from.Z }, at = { at.X, at.Y, at.Z }, fov = fov or 60, far = 12000 }))
end
-- From high over the hub's corner, looking down the whole strip.
cam("above", w(-160, 260, -420), w(0, 0, 520), 55)
-- Straight down over the cell.
cam("top", Vector3.new(1400, 1900, -1399), Vector3.new(1400, 0, -1400), 50)
-- In a car rolling into lane 1, under the arch.
cam("arrive", w(7.5, 7, -170), w(7.5, 6, 40), 70)
-- In lane 1's box, looking at the tree and up the strip.
cam("line", w(7.5, 5, -16), w(0, 10, 60), 70)
-- From the grandstand, over the line.
cam("stand", w(80, 26, 160), w(-10, 4, 20), 65)
-- Down the strip from the finish gantry back toward the line.
cam("finish", w(-14, 14, 1060), w(0, 20, 980), 70)
-- The fan zone and timing tower, from the return road.
cam("fan", w(-40, 10, 260), w(-120, 10, 40), 65)
-- Low over the hub-side crossroads, looking at the drive in from the ring road.
cam("road", Vector3.new(1150, 22, -660), w(0, 8, -80), 65)
