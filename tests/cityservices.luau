--!nocheck
-- Tests for shared/CityServices, Velora's civic buildings: drawn at the city's scale for the
-- towns' models (doors about 8 studs, as the suburbs' homes), each footprint matches its model,
-- they stand inside their blocks' lots, the fire station's bays open onto a clear driveway
-- (Metro.DRIVES) and a fire engine fits through them.

local Metro = require("../src/shared/Metro")
local MetroEdge = require("../src/shared/MetroEdge")
local CityServices = require("../src/shared/CityServices")

local function levels(id)
	return require(`../src/server/Levels/{id}`)
end

-- The model's footprint { x0, x1, z0, z1 } as tools/models measures it (parts' boxes, unturned).
local function footprint(m)
	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	for _, p in m do
		if type(p) == "table" and type(p[9]) == "number" then
			x0, x1 = math.min(x0, p[2] - p[9] / 2), math.max(x1, p[2] + p[9] / 2)
			z0, z1 = math.min(z0, p[4] - p[11] / 2), math.max(z1, p[4] + p[11] / 2)
		end
	end
	return { x0, x1, z0, z1 }
end

return function(test)
	test("cityservices: footprints match the models", function()
		for name, f in CityServices.FOOT do
			local id = string.match(name, "^(%a+)@")
			local m = levels(id)[name]
			assert(m, `no model {name}`)
			local g = footprint(m)
			-- (The space the city keeps for it: the model never sticks out of it, nor leaves a wide gap,
			-- like the bus depot's buses, a little shorter since they're the city's own.)
			for i = 1, 4 do
				local out = if i % 2 == 0 then g[i] - f[i] else f[i] - g[i]
				assert(out < 0.3 and out > -1.5, `{name} footprint {i}: {f[i]} vs the model's {g[i]}`)
			end
		end
	end)

	test("cityservices: one scale with the suburbs (doors about 8 studs)", function()
		assert(CityServices.SCALE >= 1.15 and CityServices.SCALE <= 1.4, `scale {CityServices.SCALE}`)
		-- (The town models' doors: police 7.4, fire station 6.6, city hall 9.2 (its grand doors).)
		assert(math.abs(7.4 * CityServices.SCALE - 8.5) < 1, "police door")
		for kind, s in MetroEdge.SCALES do
			assert(s >= 1 and s <= 1.8, `{kind} scale {s}`)
		end
		assert(MetroEdge.MAIL_SCALE < 1, "mailboxes come down to waist height")
	end)

	test("cityservices: inside their blocks' lots", function()
		for _, b in CityServices.buildings() do
			local bu = Metro.STEP * math.floor(b.u / Metro.STEP) + Metro.STEP / 2
			local bv = Metro.V0 + Metro.STEP * math.floor((b.v - Metro.V0) / Metro.STEP) + Metro.STEP / 2
			local along = b.face == "+u" or b.face == "-u"
			local du, dv = math.abs(b.u - bu), math.abs(b.v - bv)
			local hu = if along then b.d / 2 + math.abs(b.front - b.d / 2) else b.w / 2
			local hv = if along then b.w / 2 else b.d / 2 + math.abs(b.front - b.d / 2)
			assert(du + hu <= 163 and dv + hv <= 163, `{b.name} spills out of its block ({du + hu}, {dv + hv})`)
		end
	end)

	test("cityservices: the fire station's bays open onto a clear driveway, an engine fits", function()
		local fire
		for _, b in CityServices.buildings() do
			if b.id == "firehouse" then
				fire = b
			end
		end
		assert(fire and fire.face == "+u", "fire station facing the avenue")
		-- Its bay doors (the model's two 18 x 11.2 openings at x -18 and 6), in the city's frame:
		-- facing +u the model's +x runs along -v.
		local s = fire.scale
		local bv = Metro.V0 + Metro.STEP * math.floor((fire.v - Metro.V0) / Metro.STEP) + Metro.STEP / 2
		local key = `{Metro.STEP * math.floor(fire.u / Metro.STEP)},{math.floor((fire.v - Metro.V0) / Metro.STEP) + 1}`
		assert(Metro.DRIVES[key], `no driveway on block {key}`)
		local d = Metro.DRIVES[key][1]
		for _, x in { -18, 6 } do
			local a, z = fire.v - bv - (x + 9) * s, fire.v - bv - (x - 9) * s
			assert(a >= d[2] and z <= d[3], `bay at {a}..{z} outside the driveway {d[2]}..{d[3]}`)
		end
		-- The city's fire engine (fireline, 8.7 wide, 8.1 tall, drawn at 0.8) through an 18 x 11.2 bay.
		assert(18 * s > 8.7 * 0.8 + 6 and 11.2 * s > 8.1 * 0.8 + 3, "engine fits its bay")
	end)
end
