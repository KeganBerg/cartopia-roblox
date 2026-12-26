--!nocheck
-- Which paint every stock car and finish ends up in (Models/Paint, Panels, Mods, Builder.paint).
-- Fails if a gloss car misses the clear coat when it's on, or if anything carries it when it's off
-- or in another finish.
--
--   lune run tools/emulate/paintcoat.luau build/place.rbxl

local process = require("@lune/process")
local Emu = require("./roblox")
local emu = Emu.load(process.args[1] or "build/place.rbxl")
local Shared = emu.game:GetService("ReplicatedStorage").Shared
local Builder = emu.require(Shared.Models.Builder)
local Paint = emu.require(Shared.Models.Paint)
local data = emu.require(Shared.Game.data)
local on = Paint.coated()
local checked, bad = 0, {}

local function check(m, what, want)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d:GetAttribute("Paint") then
			checked += 1
			if d.MaterialVariant ~= (if want then Paint.VARIANT else "") then
				table.insert(bad, `{what}: [{d.MaterialVariant}]`)
				return
			end
		end
	end
end

local cars = 0
for _, def in data.CARS do
	local m = Builder.has(def.id) and Builder.build(def.id)
	if m then
		cars += 1
		local painted = false
		for _, d in m:GetDescendants() do
			painted = painted or (d:IsA("BasePart") and d:GetAttribute("Paint") == true)
		end
		if not painted then
			print("no painted parts:", def.id)
		end
		Builder.paint(m, Color3 and Color3.new(1, 0, 0) or require("@lune/roblox").Color3.new(1, 0, 0))
		check(m, `{def.id} stock`, on)
		for _, f in { "gloss", "matte", "chrome", "gold", "diamond", "galaxy", "void", "cosmic", "gloss" } do
			Paint.apply(m, { color = "#e53935", finish = f })
			check(m, `{def.id} {f}`, on and f == "gloss")
		end
	end
end
print(`coat {if on then "on" else "off"}: {cars} cars, {checked} painted parts checked, {#bad} wrong`)
for i = 1, math.min(#bad, 20) do
	print("  " .. bad[i])
end
if #bad > 0 or cars == 0 then
	process.exit(1)
end
