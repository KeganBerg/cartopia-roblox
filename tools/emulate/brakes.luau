--!nocheck
-- Every car's brakes stay behind its spokes: they go where its wheels stand (shared/Models/Wheels), whatever the
-- body does on its springs, and in the middle of them on a lowered or lifted car. (They went with the body, and came
-- out through the wheels as dark rings each time it dipped: Studio, 2026-12-29.)
--
--   lune run tools/emulate/brakes.luau build/place.rbxl [car,car]     (the model build's own place: it needs Catalog.BRAKES)

local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local CFrame = roblox.CFrame

local emu = Emu.load(process.args[1])
local RS = emu.game:GetService("ReplicatedStorage")
Emu.fakeMeshPacks(emu)
for _, m in emu.require(RS.Shared.Models.Meshes).MESHES do
	m.asset = if m.asset == 0 then 1 else m.asset
end
local Builder = emu.require(RS.Shared.Models.Builder)
Builder.loadMeshes(1)
Builder.previewMeshes = true
local Catalog = emu.require(RS.Shared.Models.Catalog)
local Wheels = emu.require(RS.Shared.Models.Wheels)
local Mods = emu.require(RS.Shared.Models.Mods)
assert(next(Catalog.BRAKES or {}), "no car has brakes: a place without the model build")

local only = process.args[2] and string.split(process.args[2], ",")
local cars, parts, bad, none = 0, 0, {}, {}
local function say(what)
	table.insert(bad, what)
end
for id in Catalog.WHEELS do
	if (only and not table.find(only, id)) or not Catalog.MODELS[id] then
		continue
	end
	local list = Catalog.BRAKES[id]
	if not list then
		table.insert(none, id)
		continue
	end
	cars += 1
	local model = Builder.build(id)
	local rig = Wheels.rig(model, id)
	if not rig then
		continue
	end
	if #rig.still ~= #list then
		say(`{id}: {#rig.still} of its {#list} brakes found`)
	end
	-- The body dips and leans; the wheels stay on the road, and so do its brakes.
	local road = CFrame.new(3, 1, 9)
	local dipped = road * CFrame.new(0, -0.26, 0) * CFrame.Angles(0.07, 0, 0.08)
	local pivot = model:GetPivot()
	local cfs, rel = {}, {}
	for i, p in rig.parts do
		rel[i] = pivot:ToObjectSpace(p.CFrame)
		cfs[i] = dipped * rel[i]
	end
	Wheels.into(rig, road, cfs)
	for _, b in rig.still do
		parts += 1
		local off = (cfs[b.index].Position - (road * rel[b.index]).Position).Magnitude
		if off > 0.001 then
			say(string.format("%s: its brakes went %.2f studs with the body", id, off))
		end
		-- (Behind the spokes: no further out than the wheels, no lower than them.)
		local p = rig.parts[b.index]
		local wide, low = 0, math.huge
		for _, c in rig.corners do
			for k, i in c.index do
				wide = math.max(wide, math.abs(c.rel[k].Position.X) + rig.parts[i].Size.X / 2)
				low = math.min(low, c.rel[k].Position.Y - rig.parts[i].Size.Y / 2)
			end
		end
		if math.abs(rel[b.index].Position.X) + p.Size.X / 2 > wide or rel[b.index].Position.Y - p.Size.Y / 2 < low then
			say(`{id}: its brakes stick out of its wheels`)
		end
	end
	-- Lowered and lifted.
	for stance in (Catalog.STANCE or {})[id] or {} do
		local m = Builder.build(id)
		Mods.fit(m, id, { stance }, Builder.build)
		local w, b = m:FindFirstChild(tostring(Catalog.WHEELS[id][1])), m:FindFirstChild(tostring(list[1]))
		local w0, b0 = model:FindFirstChild(w.Name), model:FindFirstChild(b.Name)
		local moved = (b.CFrame.Position.Y - b0.CFrame.Position.Y) - (w.CFrame.Position.Y - w0.CFrame.Position.Y)
		if math.abs(moved) > 0.03 then
			say(string.format("%s, %s: its brakes are %.2f studs off its wheels' middle", id, stance, moved))
		end
	end
end
table.sort(none)
print(`brakes: {cars} cars, {parts} parts; none drawn on {#none}: {table.concat(none, ", ")}`)
for _, b in bad do
	print("  " .. b)
end
assert(cars > 0 and #bad == 0, `{#bad} faults`)
