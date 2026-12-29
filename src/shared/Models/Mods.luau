--!strict
-- Fits a car's mods (the web's CarMods and its Rims and Stance looks) onto a built car.
--
-- Each mod's own parts are a model of their own ("mod:<car>:<mod>", tools/models/export.test.tsx),
-- drawn with that mod alone on the car. A mod can also take some of the car's own parts away (a
-- roof rack goes where the roof gear was): Catalog.MOD_DROPS lists those, and the mod's model
-- carries the redrawn stand-ins (the car's trim without the roof gear), one for each part taken
-- away (standIn finds which). Two mods that take the same part away would both bring a stand-in,
-- so only the first, in slot order, keeps its own.
-- The lofted cars (Catalog.MOD_REDRAWS: Sparkplug Customs' builds and the rares on their bodies) are
-- cut finer: whatever a mod takes away is a part of its own there, and the mod's model holds only what
-- it adds, so any set of mods goes together. MOD_REDRAWS lists the few parts of it that are the car
-- redrawn (a number plate moved up over a body kit).
-- A stance lifts or drops the body over bigger or smaller tyres.

local Catalog = require(script.Parent.Catalog)
local data = require(script.Parent.Parent.Game.data) :: any

local Mods = {}

-- Written by the model build (tools/models/build.mjs); empty in a build from before mods.
local MOD_DROPS: { [string]: any } = (Catalog :: any).MOD_DROPS or {}
local MOD_REDRAWS: { [string]: any } = (Catalog :: any).MOD_REDRAWS or {}
local WHEELS: { [string]: any } = (Catalog :: any).WHEELS or {}
local BRAKES: { [string]: any } = (Catalog :: any).BRAKES or {}
local RIMS: { [string]: any } = (Catalog :: any).RIMS or {}
local STANCE: { [string]: any } = (Catalog :: any).STANCE or {}

-- Which mod's stand-ins win when two take the same part away.
local ORDER = { spoiler = 1, kit = 2, hood = 3, exhaust = 4, lights = 5, rims = 6, tires = 7, stance = 8 }

-- A text key for a car's fitted mods (for caches of built cars).
function Mods.key(mods: { string }?): string
	if not mods or #mods == 0 then
		return ""
	end
	local list = table.clone(mods)
	table.sort(list)
	return table.concat(list, ",")
end

-- How far apart two parts' entries are, in place and size together.
local function apart(a: { any }, b: { any }): number
	local d = 0
	for _, f in { 2, 3, 4, 9, 10, 11 } do
		d += math.abs(a[f] - b[f])
	end
	return d
end

-- The mod part (index into its model's entry `own`) that redraws the car's part `old`, not one
-- already taken: the nearest in place and size in the same look. A mod's model brings one redraw
-- per part it takes away; its own pieces can share that look (a wing's blade is in the body's
-- paint), so the look alone doesn't tell them apart. With `anyLook`, a redraw whose look changed
-- counts too when it's close (a body redrawn in a slightly other paint tone).
local function standIn(own: { { any } }, old: { any }, taken: { [number]: number }, anyLook: boolean): number?
	local best, bestD = nil, math.huge
	for k, p in own do
		if not taken[k] and p[12] == old[12] then
			local d = apart(p, old)
			if d < bestD then
				best, bestD = k, d
			end
		end
	end
	if best or not anyLook then
		return best
	end
	local near = 0.15 * (old[9] + old[10] + old[11])
	for k, p in own do
		if not taken[k] then
			local d = apart(p, old)
			if d < near and d < bestD then
				best, bestD = k, d
			end
		end
	end
	return best
end

-- Cars whose roof wings the web draws standing off the roof: the height of the roof they belong on.
-- Bonecrusher's (Kegan, 2026-12-17): the web stands its wings on the tips of the iron crest round
-- the coach roof, so they floated almost a stud over the roof itself, daylight under their legs.
-- (Its coach roof is flat from the last window back, where every wing stands.)
local ROOF: { [string]: number } = {
	bonecrusher = 4.605,
}

-- How far to bring a car's wing down so its legs stand on the roof (0 for every other car): from
-- its own pieces' lowest point (not the car parts it redraws), sunk a hair so no seam shows.
local function seatDrop(carId: string, own: { { any } }, standFor: { [number]: number }): number
	local roof = ROOF[carId]
	if not roof then
		return 0
	end
	local low = math.huge
	for k, p in own do
		if not standFor[k] then
			low = math.min(low, p[3] - p[10] / 2)
		end
	end
	return if low < math.huge and low > roof then low - roof + 0.02 else 0
end

-- Fits `mods` onto a freshly built car `model` of type `carId` (its parts untouched since
-- Builder.build). build: Builder.build. Comes after Paint.apply, Panels.apply and Paint.wearHat:
-- mod parts in the body colour take the car's paint, rims its rim colour, and a stance carries the
-- stripes and hat with the body.
function Mods.fit(model: Model, carId: string, mods: { string }?, build: (string) -> Model?)
	if not mods or #mods == 0 then
		return
	end
	local list = {}
	for _, id in mods do
		local d = data.modDef(id)
		if d then
			table.insert(list, d)
		end
	end
	table.sort(list, function(a: any, b: any)
		return (ORDER[a.slot] or 9) < (ORDER[b.slot] or 9)
	end)
	local parts = Catalog.MODELS[carId]
	local drops = MOD_DROPS[carId] or {}
	local redraws = MOD_REDRAWS[carId]
	local pivot = model:GetPivot()
	local painted: BasePart? = nil
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d:GetAttribute("Paint") then
			painted = d
			break
		end
	end
	local wheels: { [BasePart]: boolean } = {}
	-- The tyres' looks (the wheel parts that aren't rims), so a rim colour (Panels) skips them.
	local rimSet: { [number]: boolean } = {}
	for _, i in RIMS[carId] or {} do
		rimSet[i] = true
	end
	local tyreLooks: { [number]: boolean } = {}
	for _, i in WHEELS[carId] or {} do
		local w = model:FindFirstChild(tostring(i))
		if w and w:IsA("BasePart") then
			wheels[w] = true
		end
		if not rimSet[i] and parts and parts[i] then
			tyreLooks[parts[i][12]] = true
		end
	end
	local rimColor = model:GetAttribute("RimColor")
	local claimed: { [number]: boolean } = {}
	local gone: { [number]: boolean } = {}
	local stance: any = nil
	for _, d in list do
		if d.slot == "stance" then
			stance = d
			continue
		end
		local name = `mod:{carId}:{d.id}`
		local m = build(name)
		local own = Catalog.MODELS[name]
		-- Which of the mod's parts stand in for the car parts it takes away (standFor[k] = i), and
		-- whether each stand-in is kept: only where this mod is first to take that part away, and
		-- not where custom paint panels already took its place.
		local standFor: { [number]: number } = {}
		local keep: { [number]: boolean } = {}
		for _, i in drops[d.id] or {} do
			keep[i] = not claimed[i] and model:FindFirstChild(tostring(i)) ~= nil
			claimed[i] = true
			gone[i] = true
			local k = not (redraws and redraws[d.id]) and own and parts and parts[i] and standIn(own, parts[i], standFor, d.slot ~= "rims")
			if k then
				standFor[k] = i
			end
		end
		if not m or not own then
			continue
		end
		local folder = Instance.new("Model")
		folder.Name = `Mod {d.id}`
		local seat = if d.slot == "spoiler" then seatDrop(carId, own, standFor) else 0
		for _, p in m:GetChildren() do
			local i = tonumber(p.Name)
			local look = i and own[i] and own[i][12]
			local stands = i and standFor[i]
			local redrawn = i and redraws and redraws[d.id] and table.find(redraws[d.id], i)
			if p:IsA("BasePart") and not (stands and not keep[stands]) then
				p.CFrame = pivot * (if stands or redrawn then p.CFrame else CFrame.new(0, -seat, 0) * p.CFrame)
				if stands or redrawn then
					-- The car's own part redrawn, not the mod's: a mod skin leaves it be (Skins).
					p:SetAttribute("StandIn", true)
					-- (Which one: a car's door is cut out of them, client/CarDoor.)
					p:SetAttribute("For", stands)
				end
				if p:GetAttribute("Paint") and painted then
					p.Color = painted.Color
					p.Material = painted.Material
					p.MaterialVariant = painted.MaterialVariant
					p.Reflectance = painted.Reflectance
				end
				if d.slot == "rims" then
					wheels[p] = true
					if typeof(rimColor) == "Color3" and not (look and tyreLooks[look]) then
						p.Color = rimColor
					end
				end
				p.Parent = folder
			end
		end
		m:Destroy()
		folder.Parent = model
	end
	for i in gone do
		local p = model:FindFirstChild(tostring(i))
		if p then
			wheels[p :: BasePart] = nil
			p:Destroy()
		end
	end
	if stance then
		local rise = (STANCE[carId] or {})[stance.id]
		local look = data.STANCE[stance.id]
		if rise then
			local tyre = look and look.tyre or 1
			-- (Its brakes stay in the middle of the wheels.)
			local hub = 0
			for p in wheels do
				hub = math.max(hub, pivot:ToObjectSpace(p.CFrame).Y)
			end
			local brakes: { [BasePart]: boolean } = {}
			for _, i in BRAKES[carId] or {} do
				local b = model:FindFirstChild(tostring(i))
				if b and b:IsA("BasePart") then
					brakes[b] = true
				end
			end
			for _, p in model:GetDescendants() do
				if p:IsA("BasePart") then
					local at = pivot:ToObjectSpace(p.CFrame)
					if wheels[p] then
						-- The wheel grows (or shrinks) about the road under it.
						p.Size *= tyre
						p.CFrame = pivot * (CFrame.new(0, at.Y * (tyre - 1), 0) * at)
					elseif brakes[p] and hub > 0 then
						p.CFrame = pivot * (CFrame.new(0, hub * (tyre - 1), 0) * at)
					else
						p.CFrame = pivot * (CFrame.new(0, rise, 0) * at)
					end
				end
			end
		end
	end
end

return Mods
