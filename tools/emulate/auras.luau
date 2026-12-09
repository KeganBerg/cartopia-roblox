--!nocheck
-- Every Lucky Roll aura (client/Auras) on a stand-in player, in two rows on a plain lawn, for
-- tools/emulate/render.mjs (particles and the rings' beams pictured from the values the game set;
-- name tags and car trails aren't drawn there):
--
--   lune run tools/emulate/auras.luau build/place.rbxl
--
-- writes build/auras.json and build/auras-cam.json.

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Gui = require("./gui")
local W = require("./weatherShot")
local Vector3, CFrame, Color3 = roblox.Vector3, roblox.CFrame, roblox.Color3

local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local Auras = emu.require(Client.Auras)
local RollOdds = emu.require(game:GetService("ReplicatedStorage").Shared.RollOdds)

local folder = roblox.Instance.new("Folder")
folder.Name = "Auras"
folder.Parent = game.Workspace
local function block(name, size, at, color, parent, shape)
	local p = roblox.Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = at
	p.Color = Color3.fromHex(color)
	p.Anchored = true
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end
block("Lawn", Vector3.new(120, 1, 60), CFrame.new(0, -0.5, 0), "#5aa846", folder)

-- Rarest last: the bottom row ends with the Rainbow Crown.
local ids = {}
local tiers = RollOdds.tiersOf("auras")
for i = #tiers, 1, -1 do
	for _, id in tiers[i].cars do
		table.insert(ids, id)
	end
end
for i, id in ids do
	local row = if i <= 7 then 0 else 1
	local col = if row == 0 then i - 4 else i - 11
	local x, z = col * 12 + (if row == 1 then 6 else 0), row * 20 - 10
	local m = roblox.Instance.new("Model")
	m.Name = id
	m.Parent = folder
	local root = block("HumanoidRootPart", Vector3.new(2, 2, 1), CFrame.new(x, 3, z), "#ffffff", m)
	root.Transparency = 1
	block("Torso", Vector3.new(2, 2, 1), CFrame.new(x, 3, z), "#2f6fd6", m)
	local head = block("Head", Vector3.new(1.2, 1.2, 1.2), CFrame.new(x, 4.6, z), "#f5c99b", m, roblox.Enum.PartType.Ball)
	block("LeftLeg", Vector3.new(1, 2, 1), CFrame.new(x - 0.5, 1, z), "#253a5e", m)
	block("RightLeg", Vector3.new(1, 2, 1), CFrame.new(x + 0.5, 1, z), "#253a5e", m)
	block("LeftArm", Vector3.new(1, 2, 1), CFrame.new(x - 1.5, 3, z), "#f5c99b", m)
	block("RightArm", Vector3.new(1, 2, 1), CFrame.new(x + 1.5, 3, z), "#f5c99b", m)
	local tier = RollOdds.tierOf(id, "auras")
	Auras.build(id, root, head, 1, RollOdds.AURA_NAMES[id], tier.color)
end

local parts = {}
for _, d in folder:GetDescendants() do
	if d:IsA("BasePart") and d.Transparency < 1 then
		table.insert(parts, Gui.partOf(d))
	end
end
local fx = W.effects(folder)
fs.writeFile("build/auras.json", serde.encode("json", { parts = parts, effects = fx }))
fs.writeFile("build/auras-cam.json", serde.encode("json", { from = { 0, 16, 58 }, at = { 0, 4, -2 }, fov = 62 }))
-- Close up on each row: the commoner seven at the back, the rarer six in front.
fs.writeFile("build/auras-back-cam.json", serde.encode("json", { from = { 0, 9, 16 }, at = { 0, 3.5, -10 }, fov = 75 }))
fs.writeFile("build/auras-front-cam.json", serde.encode("json", { from = { 6, 9, 34 }, at = { 6, 3.5, 10 }, fov = 75 }))
print(`auras: {#ids} auras, {#fx.emitters} emitters, {#fx.beams} ring beams`)

-- The looks themselves (client/Auras.LOOKS, as the game reads them) for tools/emulate/aurafx.mjs,
-- which plays the particles over time.
-- Plain JSON: Vector3s as {x, y, z}; spark sizes scaled as the game scales them.
local function plain(v)
	if typeof(v) == "Vector3" then
		return { v.X, v.Y, v.Z }
	elseif type(v) == "table" then
		local out = {}
		for k, x in v do
			out[k] = plain(x)
		end
		return out
	end
	return v
end
local function scaled(list)
	for _, e in list do
		local k = if e.locked then 1 else Auras.SPARK_SCALE
		e.size = { e.size[1] * k, e.size[2] * k }
		e.spread = e.spread or 0
		e.accel = e.accel or { 0, 0, 0 }
		e.light, e.spin, e.drag = e.light or 0, e.spin or 0, e.drag or 0
	end
end
local looks = {}
for id, look in Auras.LOOKS do
	local l = plain(look)
	scaled(l.emit)
	for _, o in l.orbits or {} do
		scaled(o.emit)
	end
	local tier = RollOdds.tierOf(id, "auras")
	l.name, l.tier, l.tierColor = RollOdds.AURA_NAMES[id], tier.name, tier.color
	looks[id] = l
end
fs.writeFile("build/aura-looks.json", serde.encode("json", looks))
