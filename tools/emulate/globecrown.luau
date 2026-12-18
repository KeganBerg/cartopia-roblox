--!nocheck
-- The Globe Tower (the landmark a merged block of level 10 houses becomes) with its globe redrawn
-- (shared/Models/GlobeCrown): builds "landmark:globe", checks the old flat lettered strip is gone
-- and the globe's parts turn about its axis as client/GlobeSpin turns them, and writes a scene for
-- render.mjs, the globe turned a little.
--
--   rojo build -o build/place.rbxl && lune run tools/emulate/globecrown.luau build/place.rbxl
--   node tools/emulate/render.mjs <web repo> build/shot-globecrown.json out.png "" '{"from":[..],"at":[..]}'

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Emu = require("./roblox")
local Gui = require("./gui")
local CFrame = roblox.CFrame

local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
Emu.fakeMeshPacks(emu)
local Builder = emu.require(RS.Shared.Models.Builder)
Builder.previewMeshes = true
Builder.loadMeshes(1)

local m = Builder.build("landmark:globe")
assert(m, "landmark:globe not built")
m.Parent = game.Workspace
local globe = m:FindFirstChild("Globe")
assert(globe, "no Globe group: GlobeCrown.dress didn't run")
local axis = globe:FindFirstChild("GlobeAxis")
assert(axis, "no GlobeAxis")

-- The ring's lettering only on the panels now: no flat strip left on the band's box (the
-- entrance's DAILY GLOBE marquee has no star).
local strips, panels, land = 0, 0, 0
for _, d in m:GetDescendants() do
	if d:IsA("TextLabel") and d.Text:find("DAILY GLOBE") and d.Text:find("★") then
		if d.Parent.Parent.Name == "Band" then
			panels += 1
		else
			strips += 1
		end
	end
	if d:IsA("BasePart") and d.Name == "Land" then
		land += 1
	end
end
print(`panels {panels}, old strips {strips}, land {land}`)
assert(strips == 0, "the old lettered strip is still there")
assert(panels == 32 and land == 15, "panels/land")

-- Turn it as client/GlobeSpin does, a quarter of a second at a time; every turning part stays at
-- the same distance from the axis (nothing drifts off) and actually moves.
local turnAt = tonumber(process.env.TURN or "0.7")
local moved = 0
for _, p in globe:GetChildren() do
	local at = p:GetAttribute("GlobeAt")
	if at then
		local before = p.CFrame.Position
		p.CFrame = axis.CFrame * CFrame.Angles(0, turnAt, 0) * at
		local r0 = (before - axis.CFrame.Position).Magnitude
		local r1 = (p.CFrame.Position - axis.CFrame.Position).Magnitude
		assert(math.abs(r0 - r1) < 0.01, `{p.Name} drifted {r0} -> {r1}`)
		if (p.CFrame.Position - before).Magnitude > 0.01 then
			moved += 1
		end
	end
end
print(`turned: {moved} parts moved`)

local parts = {}
for _, d in game.Workspace:GetDescendants() do
	if d:IsA("BasePart") and d.Transparency < 1 then
		table.insert(parts, Gui.partOf(d))
	end
end
-- Ground under it, as a town lot.
table.insert(parts, { shape = "Block", cf = { 0, -0.5, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, size = { 400, 1, 400 }, color = "dfe7ea", transparency = 0, material = "SmoothPlastic" })
fs.writeFile("build/shot-globecrown.json", serde.encode("json", { parts = parts }))
print(`wrote build/shot-globecrown.json ({#parts} parts)`)
