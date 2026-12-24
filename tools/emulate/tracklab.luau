--!nocheck
-- Draws the Track Lab (shared/TrackLab) in the Hub Circuit (built by server/World) and writes
-- parts and cameras for tools/emulate/render.mjs:
--
--   lune run tools/emulate/tracklab.luau build/place.rbxl
--
-- writes build/tracklab.json and build/tracklab-<name>-cam.json.

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Gui = require("./gui")
local Vector3 = roblox.Vector3
local CFrame = roblox.CFrame

local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local TownView = emu.require(SSS.Server.TownView)
local World = emu.require(SSS.Server.World)
local Lab = emu.require(RS.Shared.TrackLab)
TownView.sharedGround = true
World.build(game.Workspace, TownView.MEADOW, function(p)
	TownView.groundTexture(p, "meadow", Vector3.new(80, 0, 80))
end, TownView.GRASS)
local folder = roblox.Instance.new("Folder")
folder.Name = "TrackLab"
folder.Parent = game.Workspace
Lab.build(folder)
local n = 0
for _, d in folder:GetDescendants() do
	if d:IsA("BasePart") then
		n += 1
	end
end
print(`lab: {n} parts`)

local parts = {}
for _, d in game.Workspace:GetDescendants() do
	if d:IsA("BasePart") and d.Transparency < 1 then
		local p = d.CFrame.Position
		if p.X > -1500 and p.X < -500 and p.Z > 700 and p.Z < 1500 then
			table.insert(parts, Gui.partOf(d))
		end
	end
end
fs.writeFile("build/tracklab.json", serde.encode("json", { parts = parts }))
local function cam(name, from, at, fov)
	fs.writeFile(`build/tracklab-{name}-cam.json`, serde.encode("json", { from = { from.X, from.Y, from.Z }, at = { at.X, at.Y, at.Z }, fov = fov or 60, far = 6000 }))
end
local B = Lab.BASE
local function L(x, y, z)
	return B * Vector3.new(x, y, z)
end
-- Local frame: -z out of the front (toward the paddock), +z the back (the east straight).
cam("front", L(-14, 12, -110), L(-4, 8, 0), 55)
cam("frontnear", L(-10, 7, -58), L(-10, 9, -32), 65)
cam("back", L(10, 14, 120), L(0, 10, 0), 55)
cam("above", L(-60, 90, -120), L(0, 0, 0), 50)
cam("inside", L(-34, 9, -26), L(6, 3, 10), 70)
cam("table", L(-2, 9, -8), L(0, 3.5, 5), 65)
cam("bench", L(-6, 7, 6), L(-18, 6, 32), 70)
cam("bay", L(-8, 8, -24), L(22, 4, 10), 70)
cam("paddock", Vector3.new(-1200, 20, 1110), Vector3.new(-957, 8, 1070), 55)
