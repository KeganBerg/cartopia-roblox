--!nocheck
-- A probe pod (client/StormChase) up close on a patch of road: three of them, waiting (red), a
-- hit (green) and yours (with its yellow ring).
--   lune run tools/emulate/storm3d.luau build/place.rbxl build/storm3d.json
--   node tools/emulate/render.mjs <web> build/storm3d.json out.png
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Instance, Vector3, CFrame = roblox.Instance, roblox.Vector3, roblox.CFrame
local Emu = require("./roblox")
local Gui = require("./gui")
local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local player = Instance.new("Player")
Instance.new("PlayerGui").Parent = player
game:GetService("Players").LocalPlayer = player

local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local Chase = emu.require(client.StormChase)
local road = Instance.new("Part")
road.Size = Vector3.new(60, 1, 40)
road.CFrame = CFrame.new(0, -0.5, 0)
road.Color = roblox.Color3.fromHex("#3d4148")
road.Material = roblox.Enum.Material.Asphalt
road.Parent = game.Workspace
local a = Chase._pod(Vector3.new(-7, 0, 0), false)
local b = Chase._pod(Vector3.new(0, 0, 2), true)
local c = Chase._pod(Vector3.new(7, 0, 0), false)
c.light.Color = roblox.Color3.fromHex("#3ee08f")
local parts = {}
for _, p in game.Workspace:GetDescendants() do
	if p:IsA("BasePart") and p.Transparency < 1 then
		table.insert(parts, Gui.partOf(p))
	end
end
local _ = a and b
local eye = Vector3.new(4, 7, 16)
fs.writeFile(process.args[2] or "build/storm3d.json", serde.encode("json", { parts = parts, camera = { from = { eye.X, eye.Y, eye.Z }, at = { 0, 2.5, 0 }, fov = 45, near = 0.2 } }))
print("ok", #parts)
