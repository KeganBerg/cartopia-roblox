--!nocheck
-- Runs Snowcrest Peaks' life (client/SnowLife) with the player up there and the camera at each of its
-- places in turn, and checks it: everybody built and drawn when the camera's near, nobody drawn far
-- off, smoke and steam on near and off far, everything put away on leaving.
--
--   lune run tools/emulate/snowlife.luau build/place.rbxl [phone] [out.json]
--
-- With out.json, the figures' parts (world CFrames, sizes, colours) are written for a picture.

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Instance, Vector3 = roblox.Instance, roblox.Vector3

local emu = Emu.load(process.args[1] or "build/place.rbxl")
local phone = process.args[2] == "phone"
local out = process.args[if phone then 3 else 2]
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local Builder = emu.require(RS.Shared.Models.Builder)
local Folk = emu.require(RS.Shared.SnowFolk)

local player = Instance.new("Player")
Instance.new("PlayerGui").Parent = player
game:GetService("Players").LocalPlayer = player
Emu.fakeMeshPacks(emu)
Builder.loadMeshes(1)
emu.require(Client.Detail).low = function()
	return phone
end
local SnowLife = emu.require(Client.SnowLife)
local step = SnowLife.attach()

local problems = {}
local function problem(msg)
	if #problems < 25 then
		table.insert(problems, msg)
	end
end
local function shown(part)
	return part.CFrame.Position.Y > -1000
end

step(0.1, Vector3.zero)
if #SnowLife._folk() > 0 then
	problem("built before anyone went up there")
end
player:SetAttribute("InSnowcrest", true)
local dump = {}
local t = 0
for i, o in Folk.people() do
	for _ = 1, 3 do
		local x, y, z = Folk.at(o, t)
		step(1 / 30, Vector3.new(x + 12, y + 8, z + 12))
		t += 1 / 30
	end
	local folk = SnowLife._folk()
	for _, f in folk do
		if f.one ~= o then
			continue
		end
		if not f.shown then
			problem(`{o.kind} {i} not drawn with the camera beside them`)
		end
		local x, y, z = Folk.at(o, t)
		local low = math.huge
		for _, b in f.fig.bits do
			local p = b.part.CFrame.Position
			low = math.min(low, p.Y)
			if (p - Vector3.new(x, y, z)).Magnitude > 8 then
				problem(`{o.kind} {i} drawn away from where they are`)
				break
			end
		end
		if (o.kind == "walk" or o.kind == "stand") and math.abs(low - y) > 0.7 then
			problem(`{o.kind} {i}'s feet are {low - y} off the ground`)
		end
		local list = {}
		for _, d in f.fig.model:GetDescendants() do
			if d:IsA("BasePart") and shown(d) then
				local mesh = d:FindFirstChildWhichIsA("SpecialMesh")
				local shape = if mesh then "Egg" elseif d:IsA("Part") and d.Shape.Name ~= "Block" then d.Shape.Name else "Block"
				local s = d.Size
				if mesh then
					s = Vector3.new(s.X * mesh.Scale.X, s.Y * mesh.Scale.Y, s.Z * mesh.Scale.Z)
				end
				table.insert(dump, { f = { 0, 0, 0, 0 }, p = { n = d.Name, s = shape, u = 0, y = 0, v = 0, w = s.X, h = s.Y, d = s.Z, c = "#" .. d.Color:ToHex(), m = "SmoothPlastic", mat12 = { d.CFrame:GetComponents() } } })
			end
		end
		local _ = list
	end
end
local folk, puffs = SnowLife._folk()
local parts = 0
for _, f in folk do
	parts += #f.fig.bits + #f.props
end
print(`{#folk} people ({parts} parts), {#puffs} chimneys and pools`)
if #folk ~= (if phone then math.ceil(#Folk.people() / 2) else #Folk.people()) then
	problem(`{#folk} people built`)
end
for i, p in puffs do
	for _ = 1, 20 do
		step(1 / 30, p.at + Vector3.new(40, 10, 0))
	end
	if not p.emitter.Enabled then
		problem(`{p.emitter.Name} {i} not rising with the camera beside it`)
	end
end
player:SetAttribute("InSnowcrest", nil)
step(1 / 30, Vector3.zero)
for i, f in folk do
	for _, d in f.fig.model:GetDescendants() do
		if d:IsA("BasePart") and shown(d) then
			problem(`{f.one.kind} {i} still showing after leaving`)
			break
		end
	end
end
for _, p in puffs do
	if p.emitter.Enabled then
		problem(`{p.emitter.Name} still rising after leaving`)
	end
end
if out then
	fs.writeFile(out, serde.encode("json", dump))
end
if #problems > 0 then
	for _, p in problems do
		print("PROBLEM", p)
	end
	process.exit(1)
end
print("snow life: ok")
