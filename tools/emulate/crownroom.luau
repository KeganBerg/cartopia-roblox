--!nocheck
-- Pictures Joe's Cistern's far end (client/RatJoe): the vault, the King's Crown room behind it and
-- the flood, as the game draws them, from a camera inside.
--
--   [STEP=7|99] [FLOOD=0..1] [VIEW=crown|door|vault|hall] lune run tools/emulate/crownroom.luau build/place.rbxl [out.json]
--   node tools/emulate/render.mjs <web> build/crownroom.json build/crown.png - '<camera printed>'

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Gui = require("./gui")
local Instance, Vector3, CFrame = roblox.Instance, roblox.Vector3, roblox.CFrame

local frames = {}
for _, name in { "RenderStepped", "Heartbeat" } do
	roblox.implementProperty("RunService", name, function()
		return {
			Connect = function(_, fn)
				table.insert(frames, fn)
				return { Disconnect = function() end, Connected = true }
			end,
		}
	end)
end
local Emu = require("./roblox")
local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local Sewer = emu.require(RS.Shared.Sewer)
local Metro = emu.require(RS.Shared.Metro)
local out = process.args[2] or "build/crownroom.json"

local player = Instance.new("Player")
Instance.new("PlayerGui").Parent = player
local hud = Instance.new("ScreenGui")
hud.Name = "Cartopia"
hud.Parent = player.PlayerGui
local root = Instance.new("Frame")
root.Name = "Root"
root.Parent = hud
game:GetService("Players").LocalPlayer = player
player.Parent = game:GetService("Players")

local STEP = tonumber(process.env.STEP or "7")
local env = {}
function env.part(parent, name, size, cf, colour, mat, shape, solid)
	local q = Instance.new("Part")
	q.Name = name
	q.Anchored = true
	q.Size = size
	q.CFrame = cf
	q.Color = roblox.Color3.fromHex(colour)
	pcall(function()
		q.Material = (roblox.Enum.Material :: any)[mat or "SmoothPlastic"]
	end)
	if shape then
		q.Shape = shape
	end
	q.Parent = parent
	return q
end
function env.sign() end
-- (client/Sewer's caged lamp: its bulb, enough for a picture.)
function env.cagedLamp(parent, cf, colour)
	return env.part(parent, "Bulb", Vector3.new(1, 1, 1), cf, colour, "Neon", roblox.Enum.PartType.Ball)
end
function env.say() end
function env.step()
	return STEP
end
function env.onStep() end
function env.prompt() end
function env.travel() end
local RatJoe = emu.require(Client.RatJoe)
local f = Instance.new("Folder")
f.Name = "Cistern"
f.Parent = game.Workspace
RatJoe.build(f, env)
Emu.resumeWaits()
-- (Tweens: the gates jump to where they end.)
for _ = 1, 3 do
	for _, fn in frames do
		pcall(fn, 0.05)
	end
end
local flood = tonumber(process.env.FLOOD or "0")
if flood > 0 then
	local w = f:FindFirstChild("Flood")
	local c = Sewer.ARENA
	w.CFrame = CFrame.new(c.x, c.y - 0.3 + flood * 3.4, c.z) * CFrame.Angles(0, 0, math.pi / 2)
	w.Transparency = 0.3
end

-- The vault's frame: +z from the hall into the vault and on into the Crown room.
local a = Sewer.VAULT_A
local function at(r, y)
	local p = Sewer.arenaPoint(r, a, y)
	return Vector3.new(p.x, p.y, p.z)
end
local R, D, CD = Sewer.ARENA_R, Sewer.VAULT_DEPTH, Sewer.CROWN_DEPTH
local VIEW = process.env.VIEW or "crown"
local eye, look
if VIEW == "crown" then
	eye, look = at(R + 1 + D + 1.4 + 3, 9), at(R + 1 + D + 1.4 + CD - 4, 5)
elseif VIEW == "door" then
	eye, look = at(R + 1 + 6, 8), at(R + 1 + D + 1.4, 6)
elseif VIEW == "throne" then
	eye, look = at(R + 1 + D + 1.4 + CD - 6, 10), at(R + 1 + D + 1.4 + 2, 4)
else
	eye, look = at(R - 60, 30), at(R - 10, 0)
end
-- (A little to the side, so it isn't flat on.)
local side = Vector3.new(math.cos(a + math.pi / 2), 0, math.sin(a + math.pi / 2))
local u, v = Metro.toWorld(0, 0)
local _ = u + v
eye += (look - eye).Unit:Cross(Vector3.new(0, 1, 0)) * tonumber(process.env.SIDE or "3")
local parts = {}
for _, p in f:GetDescendants() do
	if p:IsA("BasePart") and p.Transparency < 1 and (p.CFrame.Position - look).Magnitude < 160 then
		table.insert(parts, Gui.partOf(p))
	end
end
fs.writeFile(out, serde.encode("json", { parts = parts }))
print(`  parts {#parts}`)
print(`  camera: {serde.encode("json", { from = { eye.X, eye.Y, eye.Z }, at = { look.X, look.Y, look.Z }, fov = 70 })}`)
