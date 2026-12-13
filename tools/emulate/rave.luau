--!nocheck
-- Runs Rave Mode (client/Rave + client/RaveFx) through the build-up, the drop and the fade-out
-- over the shared world, and checks the screen grade, bloom, laser rig and the hub's lights come
-- and go. Not a picture (Beams, lights and particles don't render in render.mjs): a smoke run.
--
--   rojo build -o build/place.rbxl && lune run tools/emulate/rave.luau build/place.rbxl

local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Instance, Vector3 = roblox.Instance, roblox.Vector3

local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local TownView = emu.require(SSS.Server.TownView)
local World = emu.require(SSS.Server.World)
TownView.sharedGround = true
World.build(game.Workspace, TownView.MEADOW, function() end, TownView.GRASS)

local player = Instance.new("Player")
player.Name = "Player1"
player.UserId = 1
local players = game:GetService("Players")
players.LocalPlayer = player
player.Parent = players
Instance.new("PlayerGui").Parent = player
local char = Instance.new("Model")
char.Name = "Player1"
local hrp = Instance.new("Part")
hrp.Name = "HumanoidRootPart"
hrp.Position = Vector3.new(20, 4, 30)
hrp.Parent = char
char.Parent = game.Workspace
player.Character = char

local Js = emu.require(RS.Shared.Game.__js)
local techno = emu.require(RS.Shared.Game.techno)
local NOW = 1765000000000
Js.setClock(function()
	return NOW
end)
roblox.implementMethod("RunService", "BindToRenderStep", function() end)
roblox.implementMethod("RunService", "UnbindFromRenderStep", function() end)
local fake = 0
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local Rave = emu.require(Client.Rave)
emu.require(Client.RaveFx).clock = function()
	return fake
end
local L = game:GetService("Lighting")

local function count(root, pred)
	local n = 0
	for _, d in root:GetDescendants() do
		if pred(d) then
			n += 1
		end
	end
	return n
end

Rave.startTest(NOW, NOW + 30000)
local t = 0
local seen = {}
for i = 1, 300 do
	NOW += 100
	t += 0.1
	fake += 0.1
	Rave.step(NOW, t)
	if i == 50 or i == 105 or i == 200 or i == 290 then
		local g, b = L:FindFirstChild("RaveGrade"), L:FindFirstChild("RaveBloom")
		local rig = game.Workspace:FindFirstChild("RaveRig")
		local beams = rig and count(rig, function(d)
			return d:IsA("Beam") and d.Enabled
		end) or 0
		local lights = rig and count(rig, function(d)
			return d:IsA("PointLight") and d.Brightness > 0
		end) or 0
		print("hub lights pulsing:", count(game.Workspace.World, function(d)
			return d:GetAttribute("RaveColor") ~= nil
		end))
		print(string.format("t=%4.1fs toDrop=%5d grade=%s sat=%.2f tint=%s bloom=%.2f beams=%d orbs=%d glitter=%.0f", t, techno.technoToDrop(NOW), tostring(g ~= nil), g and g.Saturation or 0, g and tostring(g.TintColor) or "-", b and b.Intensity or 0, beams, lights, rig and rig.Sky.Glitter.Rate or 0))
	end
end
-- Over: fade out, then everything tidied away.
-- (the window ends at 30 s)
for k = 1, 60 do
	NOW += 100
	t += 0.1
	fake += 0.1
	Rave.step(NOW, t)
end
print("after:", L:FindFirstChild("RaveGrade"), L:FindFirstChild("RaveBloom"), game.Workspace:FindFirstChild("RaveRig"))
assert(not L:FindFirstChild("RaveGrade") and not game.Workspace:FindFirstChild("RaveRig"), "tidied away")
print("ok")
