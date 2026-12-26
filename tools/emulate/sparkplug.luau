--!nocheck
-- Draws Sparkplug Customs (shared/Sparkplug, built by server/World) and writes parts and cameras
-- for tools/emulate/render.mjs:
--
--   lune run tools/emulate/sparkplug.luau build/place.rbxl
--
-- writes build/sparkplug.json and build/sparkplug-<name>-cam.json (pass the camera file's text as
-- render.mjs's camera). SIGNS=1: a camera square in front of every sign's face too, with its words.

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
local S = emu.require(RS.Shared.Sparkplug)
TownView.sharedGround = true
World.build(game.Workspace, TownView.MEADOW, function(p)
	TownView.groundTexture(p, "meadow", Vector3.new(80, 0, 80))
end, TownView.GRASS)

local X0, X1, Z0, Z1 = S.CX - 420, S.CX + 420, S.CZ - 420, S.CZ + 380
local parts = {}
for _, d in game.Workspace:GetDescendants() do
	if d:IsA("BasePart") and d.Transparency < 1 then
		local p = d.CFrame.Position
		if p.X > X0 and p.X < X1 and p.Z > Z0 and p.Z < Z1 then
			table.insert(parts, Gui.partOf(d))
		end
	end
end
fs.writeFile("build/sparkplug.json", serde.encode("json", { parts = parts }))
print(`sparkplug: {#parts} parts drawn`)
local function w(x, y, z)
	local wx, wz = S.toWorld(x, z)
	return Vector3.new(wx, S.TOP + y, wz)
end
local function cam(name, from, at, fov)
	fs.writeFile(`build/sparkplug-{name}-cam.json`, serde.encode("json", { from = { from.X, from.Y, from.Z }, at = { at.X, at.Y, at.Z }, fov = fov or 60, far = 12000 }))
end
local kerb = S.ROAD_KERB - S.CZ
-- From the ring road, as you come along it.
cam("road", w(-200, 14, kerb - 40), w(-10, 12, -10), 60)
cam("front", w(-14, 16, kerb - 30), w(-14, 12, 0), 60)
cam("aerial", w(-160, 120, -230), w(0, 0, 0), 55)
cam("top", w(0, 500, 0), w(0, 0, -1), 60)
-- The warp spot, as you land.
do
	local s = S.warpSpot()
	local at = Vector3.new(s.x, s.y + 6, s.z)
	cam("warp", at + Vector3.new(0, 3, -16), at + Vector3.new(0, 2, 40), 70)
end
-- Into a bay, at a lift.
cam("bay", w(-22, 7, -40), w(-22, 4, 10), 70)
cam("inside", w(-60, 10, -16), w(10, 6, 20), 75)
cam("counter", w(30, 8, -26), w(52, 6, 20), 70)
cam("plug", w(10, 46, -50), w(42, 38, 8), 55)
cam("pylon", w(-60, 12, S.PYLON.z - 40), w(S.PYLON.x, 24, S.PYLON.z), 60)
cam("side", w(150, 20, -60), w(0, 10, 0), 60)
cam("wall", w(60, 9, -104), w(63, 5, -52), 60)
cam("podium", w(-70, 7, -96), w(-78, 6, -56), 60)

if process.env.SIGNS then
	local k = 0
	local NORMAL = { Front = Vector3.new(0, 0, -1), Back = Vector3.new(0, 0, 1), Left = Vector3.new(-1, 0, 0), Right = Vector3.new(1, 0, 0), Top = Vector3.new(0, 1, 0), Bottom = Vector3.new(0, -1, 0) }
	for _, d in game.Workspace:GetDescendants() do
		if d:IsA("SurfaceGui") and d.Parent and d.Parent:IsA("BasePart") then
			local p = d.Parent
			local c = p.CFrame.Position
			if c.X > X0 and c.X < X1 and c.Z > Z0 and c.Z < Z1 then
				local t = d:FindFirstChildOfClass("TextLabel")
				local face = tostring(d.Face):match("(%a+)$")
				local n = p.CFrame:VectorToWorldSpace(NORMAL[face] or Vector3.new(0, 0, 1))
				local sz = p.Size
				local span = math.max(sz.X, sz.Y, sz.Z)
				k += 1
				cam("sign" .. k, c + n * (span * 0.95 + 3) + Vector3.new(0, 0.5, 0), c, 55)
				print(`sign{k} {p.Name} {face} "{t and t.Text or ""}"`)
			end
		end
	end
end
