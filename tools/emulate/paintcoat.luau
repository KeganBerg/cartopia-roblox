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
-- (No uploaded meshes here: boxes stand in, or stripes, panels and mods would come out empty.)
Builder.previewMeshes = true
local Paint = emu.require(Shared.Models.Paint)
local data = emu.require(Shared.Game.data)
local on = Paint.coated()
local checked, bad = 0, {}

local Color3 = require("@lune/roblox").Color3
local FLAKES = {}
for _, s in emu.require(Shared.Models.PaintCoat).sets do
	FLAKES[s.variant] = true
end
local RED = Color3.fromHex("#e53935")

-- Off by more than the eye (and the bright paints' small step) allows.
local function far(a, b)
	return math.max(math.abs(a.R - b.R), math.abs(a.G - b.G), math.abs(a.B - b.B)) > 0.1
end

local function check(m, what, want, look)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d:GetAttribute("Paint") then
			checked += 1
			if (FLAKES[d.MaterialVariant] == true) ~= want or (not want and d.MaterialVariant ~= "") then
				table.insert(bad, `{what}: [{d.MaterialVariant}]`)
				return
			end
			if look and far(Paint.look(d), look) then
				table.insert(bad, `{what}: looks {Paint.look(d)}, not {look}`)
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
		Builder.paint(m, RED)
		Builder.paint(m, RED)
		check(m, `{def.id} stock`, on, RED)
		for _, f in { "gloss", "matte", "chrome", "gold", "diamond", "galaxy", "void", "cosmic", "gloss" } do
			Paint.apply(m, { color = "#e53935", finish = f })
			check(m, `{def.id} {f}`, on and f == "gloss", f == "gloss" and RED or nil)
		end
	end
end

-- The whole look on every car: stripes, painted panels, then every mod it takes, one of each slot.
local Panels = emu.require(Shared.Models.Panels)
local Mods = emu.require(Shared.Models.Mods)
local Trim = emu.require(Shared.Models.Trim)
local PANELS = { body = {}, hood = { color = "#1e88e5" }, doors = { color = "#ffd54f" }, roof = { color = "#fafafa" } }
local dressed, stripesSeen, modsSeen, panelsSeen = 0, 0, 0, 0
local function dress(id, what)
	for _, f in { "gloss", "matte", "chrome" } do
		for round = 1, 4 do
			local m = Builder.build(id)
			Paint.apply(m, { color = "#e53935", finish = f, stripe = "#ffffff" }, Builder.build(`stripe:{id}`))
			Panels.apply(m, id, PANELS, f, Builder.build)
			Trim.apply(m, id, { handles = "body" }, "#e53935")
			-- A different mod of each slot every round.
			local bySlot, fit = {}, {}
			for _, d in data.MODS do
				if Builder.has(`mod:{id}:{d.id}`) then
					bySlot[d.slot] = bySlot[d.slot] or {}
					table.insert(bySlot[d.slot], d.id)
				end
			end
			for _, ids in bySlot do
				table.insert(fit, ids[(round - 1) % #ids + 1])
			end
			Mods.fit(m, id, fit, Builder.build)
			dressed += 1
			local want = on and f == "gloss"
			check(m, `{what} dressed {f}`, want)
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") then
					local folder = d.Parent.Name
					if folder == "Stripes" or folder == "Panels" then
						if folder == "Stripes" then stripesSeen += 1 else panelsSeen += 1 end
						if (FLAKES[d.MaterialVariant] == true) ~= want then
							table.insert(bad, `{what} {f} {folder}: [{d.MaterialVariant}]`)
						end
					elseif d:GetAttribute("Paint") then
						if string.sub(folder, 1, 4) == "Mod " then modsSeen += 1 end
					elseif d.MaterialVariant ~= "" then
						-- Glass, tyres, lamps, rims: never coated.
						table.insert(bad, `{what} {f}: unpainted {folder}/{d.Name} is coated`)
					end
				end
			end
		end
	end
end
for _, def in data.CARS do
	if Builder.has(def.id) then
		dress(def.id, def.id)
	end
end
print(`dressed {dressed} looks: {stripesSeen} stripe, {panelsSeen} panel and {modsSeen} mod parts`)

-- Sparkplug Customs builds.
local CustomCars = emu.require(Shared.CustomCars)
local Catalog = emu.require(Shared.Models.Catalog)
CustomCars.install(data, Catalog)
local customs = 0
for name in table.clone(Catalog.MODELS) do
	local base, front = string.match(name, "^kit:(.-):front:(.+)$")
	if base then
		for other in Catalog.MODELS do
			local back = string.match(other, `^kit:{base}:back:(.+)$`)
			if back then
				local parts = table.clone(Catalog.MODELS[base])
				for _, k in { name, other } do
					for _, p in Catalog.MODELS[k] do table.insert(parts, p) end
				end
				Catalog.MODELS["cwtest"] = parts
				Builder.forget("cwtest")
				local m = Builder.build("cwtest")
				Paint.apply(m, { color = "#fafafa", finish = "gloss" })
				check(m, `{base}/{front}/{back}`, on, Color3.fromHex("#fafafa"))
				customs += 1
				break
			end
		end
	end
end
Catalog.MODELS["cwtest"] = nil
print(`{customs} custom builds`)

-- Every paint in the shop keeps its colour under the coat.
if on then
	local worn = {}
	for _, p in data.PAINTS do
		local c = Color3.fromHex(p.color)
		local v, lifted = Paint.coat(c)
		worn[v] = (worn[v] or 0) + 1
		for _, set in emu.require(Shared.Models.PaintCoat).sets do
			if set.variant == v then
				local seen = Color3.new(lifted.R / set.gain, lifted.G / set.gain, lifted.B / set.gain)
				if far(seen, c) then
					table.insert(bad, `{p.name} {p.color}: looks {seen}`)
				end
			end
		end
	end
	for v, n in worn do
		print(v, n, "shop paints")
	end
end

-- Menu pictures recolour a library car that wears its coat already (client/Thumb).
local thumbs = 0
local tok, twhy = pcall(function()
	local RS = emu.game:GetService("ReplicatedStorage")
	local Instance = require("@lune/roblox").Instance
	local lib = RS:FindFirstChild("ModelLibrary") or Instance.new("Folder")
	lib.Name = "ModelLibrary"
	lib.Parent = RS
	local shelf = lib:FindFirstChild("Cars") or Instance.new("Folder")
	shelf.Name = "Cars"
	shelf.Parent = lib
	for _, def in data.CARS do
		if Builder.has(def.id) then
			local m = Builder.build(def.id)
			-- A black car on the shelf, the hardest one to recolour.
			Builder.paint(m, Color3.fromHex("#161616"))
			m.Name = def.id
			m.Parent = shelf
		end
	end
	local Thumb = emu.require(emu.game:GetService("StarterPlayer").StarterPlayerScripts.Client.Thumb)
	local UDim2 = require("@lune/roblox").UDim2
	for _, def in data.CARS do
		if shelf:FindFirstChild(def.id) then
			for _, hex in { "#fafafa", "#e53935", "#161616" } do
				local vp = Thumb.new("Cars", def.id, UDim2.new(1, 0, 1, 0), Color3.fromHex(hex))
				check(vp, `{def.id} picture {hex}`, on, Color3.fromHex(hex))
				thumbs += 1
			end
		end
	end
end)
if not tok then
	table.insert(bad, "menu pictures: " .. tostring(twhy))
end
print(`{thumbs} menu pictures`)

-- Phones draw the pictures larger, and go back.
local ok, why = pcall(function()
	local Client = emu.game:GetService("StarterPlayer").StarterPlayerScripts.Client
	local Detail = emu.require(Client.Detail)
	local PaintFlake = emu.require(Client.PaintFlake)
	local MS = emu.game:GetService("MaterialService")
	for v in FLAKES do
		local own = MS:FindFirstChild(v).StudsPerTile
		for _, low in { true, false, true, true, false } do
			Detail.low = function() return low end
			PaintFlake.refresh()
			local want = own * (if on and low then PaintFlake.PHONE else 1)
			if math.abs(MS:FindFirstChild(v).StudsPerTile - want) > 0.01 then
				table.insert(bad, `phone={low}: {v} at {MS:FindFirstChild(v).StudsPerTile}, not {want}`)
			end
		end
	end
end)
if not ok then
	table.insert(bad, "phones: " .. tostring(why))
end

print(`coat {if on then "on" else "off"}: {cars} cars, {checked} painted parts checked, {#bad} wrong`)
for i = 1, math.min(#bad, 20) do
	print("  " .. bad[i])
end
if #bad > 0 or cars == 0 or customs == 0 or thumbs == 0 or stripesSeen == 0 or panelsSeen == 0 or modsSeen == 0 then
	process.exit(1)
end
