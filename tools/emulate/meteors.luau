--!nocheck
-- Shooting stars (client/SkyExtras) only in open sky: from four camera poses, how many frames show
-- one and whether either end ever dips under the horizon. Looking down on the town or at the
-- ground there must be none; HITS=1 blocks every line of sight towards +x (a stand-in building).
--
--   rojo build -o build/place.rbxl && lune run tools/emulate/meteors.luau
local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Vector3, CFrame = roblox.Vector3, roblox.CFrame
local function lookAt(at, target)
	local look = (target - at).Unit
	local right = look:Cross(Vector3.new(0, 1, 0)).Unit
	local up2 = right:Cross(look)
	local back = -look
	return CFrame.new(at.X, at.Y, at.Z, right.X, up2.X, back.X, right.Y, up2.Y, back.Y, right.Z, up2.Z, back.Z)
end
local emu = Emu.load("build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local extras = emu.require(RS.Shared.Game.skyExtras)
extras.skyPins:add("meteor")
local hits = process.env.HITS == "1"
roblox.implementMethod("Workspace", "Raycast", function(_, origin, dir)
	if hits and dir.X > 0 then return { Position = origin } end
	return nil
end)
local SX = emu.require(client.SkyExtras)
local cam = game.Workspace.CurrentCamera
cam.FieldOfView = 60
local poses = {
	{ "on foot, looking level", lookAt(Vector3.new(0, 8, 0), Vector3.new(0, 8, -100)) },
	{ "on foot, tilted up", lookAt(Vector3.new(0, 8, 0), Vector3.new(0, 40, -100)) },
	{ "bird's-eye, looking down", lookAt(Vector3.new(750, 800, 750), Vector3.new(0, 0, 0)) },
	{ "looking at the ground", lookAt(Vector3.new(0, 30, 0), Vector3.new(0, 0, -40)) },
}
local t = 0
for _, pose in poses do
	cam.CFrame = pose[2]
	local shown, below, frames = 0, 0, 0
	for i = 1, 3000 do
		t += 0.1
		SX.tick(t, true)
		local s = cam:FindFirstChild("ShootingStar")
		if s then
			local b = s:FindFirstChildOfClass("Beam")
			frames += 1
			for _, a in { b.Attachment0, b.Attachment1 } do
				if a.Position.Unit.Y < 0.12 then below += 1 end
			end
			if frames == 1 then print(`  first: tail {b.Attachment0.Position} head {b.Attachment1.Position} widths {b.Width0} {b.Width1}`) end
		end
	end
	print(`{pose[1]}: {frames} frames with a shooting star, {below} ends under the horizon`)
end
for _, g in game:GetService("StarterGui"):GetDescendants() do
	if g.Name == "ShootingStar" then
		print("a shooting star is still drawn on the screen")
	end
end
