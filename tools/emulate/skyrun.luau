--!nocheck
-- The Rooftop Run and the Sky Climb (shared/SkyRun) as client/SkyRun builds them round a player
-- standing at one of the course's checkpoints, for tools/emulate/render.mjs:
--
--   lune run tools/emulate/skyrun.luau build/place.rbxl build/skyrun.json [checkpoint] [from]
--   node tools/emulate/render.mjs <web> build/skyrun.json build/skyrun.png - "$(cat build/skyrun-cam.json)"
--
-- checkpoint: its number (1 = the first on the roofs; default the crow's nest), or "street" (the
-- alley by the fire escape). from: "behind" (default, over the shoulder toward the next one) or
-- "far" (well back, to see the climb). Models without their meshes here come out as their parts'
-- boxes (Builder.previewMeshes), which render.mjs draws as plain blocks without build/meshes.json.

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Gui = require("./gui")
local Instance, Vector3, CFrame = roblox.Instance, roblox.Vector3, roblox.CFrame

local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local Sky = emu.require(RS.Shared.SkyRun)

local world = Instance.new("Folder")
world.Name = "World"
world:SetAttribute("Reach", 6300)
world.Parent = game.Workspace
local player = Instance.new("Player")
player.Name = "Player1"
player.UserId = 1
local players = game:GetService("Players")
players.LocalPlayer = player
player.Parent = players

local checks = Sky.checks()
local which = process.args[3] or tostring(#Sky.rooftopChecks())
local at, look
if which == "street" then
	local w = Sky.WARP
	at = Vector3.new(w.x, w.y + 5, w.z)
	look = Vector3.new(w.lx, w.y + 12, w.lz)
else
	local i = math.clamp(tonumber(which) or 1, 1, #checks)
	local c, n = checks[i], checks[math.min(i + 1, #checks)]
	at = Vector3.new(c.x, c.y + 4, c.z)
	look = if n ~= c then Vector3.new(n.x, n.y + 3, n.z) else Vector3.new(c.x + 10, c.y, c.z)
end
local cam = Instance.new("Camera")
cam.ViewportSize = roblox.Vector2.new(1280, 800)
cam.CFrame = CFrame.new(at)
game.Workspace.CurrentCamera = cam

-- (Meshes not here count as in: built with their boxes, or the meshes in build/meshes.json.)
emu.require(RS.Shared.Models.Builder).previewMeshes = true
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local SkyRun = emu.require(Client.SkyRun)
SkyRun.start()
for _ = 1, 5 do
	Emu.resumeWaits()
end
assert(SkyRun.step, "client/SkyRun never got going")
for _ = 1, 60 do
	SkyRun.step(0.3)
	for _ = 1, 30 do
		Emu.resumeWaits()
	end
end

local folder = game.Workspace:FindFirstChild("SkyRun")
assert(folder, "no course built")
assert(folder:GetAttribute("RoofKeep") == true, "the course must carry RoofKeep")
local parts, lights, models, trusses, prompts = {}, {}, 0, 0, 0
for _, d in folder:GetDescendants() do
	if d:IsA("BasePart") and d.Transparency < 1 then
		table.insert(parts, Gui.partOf(d))
	end
	if d:IsA("TrussPart") then
		trusses += 1
	end
	if d:IsA("Model") then
		models += 1
	end
	if d:IsA("ProximityPrompt") then
		prompts += 1
	end
	if d:IsA("PointLight") then
		local p = d.Parent.CFrame.Position
		table.insert(lights, { at = { p.X, p.Y, p.Z }, color = d.Color:ToHex(), range = d.Range, brightness = d.Brightness })
	end
end
print(`{#parts} parts drawn, {trusses} trusses, {models} models, {prompts} prompts`)
local dir = (look - at).Unit
local from = if process.args[4] == "far" then at - dir * 120 + Vector3.new(0, 50, 0) else at - dir * 30 + Vector3.new(0, 12, 0)
local out = process.args[2] or "build/skyrun.json"
fs.writeFile(out, serde.encode("json", { parts = parts, lights = lights }))
fs.writeFile(string.gsub(out, "%.json$", "-cam.json"), serde.encode("json", { from = { from.X, from.Y, from.Z }, at = { look.X, look.Y, look.Z }, fov = 60, far = 4000 }))
