--!nocheck
-- Every street kit, seasonal dressing and city prop builder makes a real, detailed model (Kegan's
-- rule: no placeholder shapes, the detail of popular Roblox games): enough pieces, more than one
-- colour and material, every piece named and sized, standing on the ground it's given (nothing
-- hanging in the air or sunk out of sight). The same is checked placed in the world by
-- tools/check/assetdetail.mjs; this holds each builder on its own, every kind and season.

local StreetKit = require("../src/shared/StreetKit")
local DistrictKit = require("../src/shared/DistrictKit")
local StreetClutter = require("../src/shared/StreetClutter")
local Seasonal = require("../src/shared/Seasonal")
local Garage = require("../src/shared/Garage")
local PropDetail = require("../src/shared/PropDetail")

local GROUND = 10 -- the y each thing is put on

local function finite(x)
	return type(x) == "number" and x == x and x ~= math.huge and x ~= -math.huge
end

-- The checks every model must pass. min: fewest pieces; grounded: its lowest piece must reach the
-- ground (things hung on a post, like a wreath, aren't).
local function detailed(pieces, what, min, grounded)
	assert(#pieces >= min, `{what}: {#pieces} pieces, at least {min} expected`)
	local colours, looks = {}, {}
	local nc, nl = 0, 0
	local low = math.huge
	for i, p in pieces do
		assert(type(p.n) == "string" and p.n ~= "" and p.n ~= "Part", `{what}: piece {i} has no name`)
		for _, k in { "w", "h", "d" } do
			assert(finite(p[k]) and p[k] > 0, `{what}: {p.n} has a bad size {k}={p[k]}`)
		end
		for _, k in { "u", "y", "v" } do
			assert(p[k] == nil or finite(p[k]), `{what}: {p.n} has a bad position {k}`)
		end
		local c = string.lower(tostring(p.c))
		if not colours[c] then
			colours[c] = true
			nc += 1
		end
		local l = tostring(p.m) .. "/" .. tostring(p.s)
		if not looks[l] then
			looks[l] = true
			nl += 1
		end
		if p.y and not p.rx and p.s ~= "Model" then
			if not p.rz or p.rz == 0 then
				low = math.min(low, p.y - p.h / 2)
			elseif math.abs(math.abs(p.rz) - math.pi / 2) < 1e-3 then
				-- (Stood upright: an upright cylinder or post, its x up.)
				low = math.min(low, p.y - p.w / 2)
			end
		end
	end
	assert(nc >= 2, `{what}: one colour only`)
	-- (One material and shape is fine for a thing built of many pieces, a plank bench; not for a box.)
	assert(nl >= 2 or #pieces >= 6, `{what}: one material and shape only (a plain box)`)
	if grounded then
		assert(low <= GROUND + 0.6, `{what}: its lowest piece is {low - GROUND} studs over the ground`)
		assert(low >= GROUND - 3, `{what}: sunk {GROUND - low} studs into the ground`)
	end
end

local function make(fn)
	local out = {}
	fn(out)
	return out
end

return function(test)
	test("street lamps, shelters, subway entrances, gates and fountains are detailed", function()
		for name, look in StreetKit.LOOKS do
			for _, winter in { false, true } do
				local out = make(function(o)
					StreetKit.lamp(o, look, 0, 0, GROUND, 0, winter, 7, true)
				end)
				-- (A "model" district's lamp is the game's own lamp model; only its banner is built here.)
				detailed(out, `{name} lamp`, if look.kind == "model" then 1 else 8, look.kind ~= "model")
			end
		end
		detailed(make(function(o) StreetKit.shelter(o, 0, 0, GROUND, 0, "MAIN ST", 3) end), "bus shelter", 8, true)
		for _, winter in { false, true } do
			detailed(make(function(o) StreetKit.subway(o, 0, 0, GROUND, 0, "CENTRAL", winter) end), "subway entrance", 8, true)
			detailed(make(function(o) StreetKit.gate(o, -20, 0, 20, 0, GROUND, "CHINATOWN", winter) end), "district gate", 10, true)
			detailed(make(function(o) StreetKit.bull(o, 0, 0, GROUND, 0, winter) end), "bull statue", 8, true)
			detailed(make(function(o) StreetKit.fountain(o, 0, 0, GROUND, 8, winter) end), "fountain", 8, true)
		end
	end)

	test("every district's bins, benches and clocks are detailed", function()
		for name, kit in DistrictKit.KITS do
			for _, winter in { false, true } do
				detailed(make(function(o) DistrictKit.bin(o, kit, 0, 0, GROUND, 0, winter) end), `{name} bin`, 3, true)
				detailed(make(function(o) DistrictKit.bench(o, kit, 0, 0, GROUND, 0, winter) end), `{name} bench`, 5, true)
				if kit.clock then
					detailed(make(function(o) DistrictKit.clock(o, kit, 0, 0, GROUND, 0, winter) end), `{name} clock`, 5, true)
				end
			end
		end
	end)

	test("every kind of sidewalk clutter is detailed", function()
		for kind in StreetClutter.REACH do
			for _, winter in { false, true } do
				detailed(make(function(o) StreetClutter.put(o, kind, 0, 0, GROUND, 0, winter, 5) end), kind, 4, true)
			end
		end
	end)

	test("the seasonal dressing is detailed: wreaths, snowmen, harvest displays, tulip beds", function()
		detailed(make(function(o) Seasonal.wreath(o, 0, 0, GROUND, 0, 0.4, 9) end), "wreath", 4, false)
		for seed = 1, 4 do
			detailed(make(function(o) Seasonal.snowman(o, 0, 0, GROUND, 0, seed) end), "snowman", 10, true)
			detailed(make(function(o) Seasonal.harvest(o, 0, 0, GROUND, 0, seed) end), "harvest display", 6, true)
			detailed(make(function(o) Seasonal.tulips(o, 0, 0, GROUND, 0, 12, 4, seed) end), "tulip bed", 8, true)
		end
	end)

	test("a multi-storey car park has its decks, ramps, core and parked cars", function()
		for _, size in { { 64, 64 }, { 120, 90 }, { 170, 170 } } do
			assert(Garage.fits(size[1], size[2]), "fits")
			for _, winter in { false, true } do
				local pieces = Garage.pieces(size[1], size[2], GROUND, { 0, -1 }, 11, winter)
				detailed(pieces, `car park {size[1]}x{size[2]}`, 60, true)
				local top = -math.huge
				for _, p in pieces do
					top = math.max(top, p.y + p.h / 2)
					assert(math.abs(p.u) <= size[1] / 2 + 1 and math.abs(p.v) <= size[2] / 2 + 1, `{p.n} pokes out of its lot`)
				end
				assert(top >= GROUND + Garage.HEIGHT - 4, `only {top - GROUND} studs tall`)
			end
			assert(#Garage.cars(size[1], size[2], { 0, -1 }, 11) > 0, "cars parked in it")
		end
		assert(not Garage.fits(40, 40), "too small a lot")
	end)

	test("a crate's posts and braces stay on the crate, any size, turned with it", function()
		for _, s in { { 2, 2, 2 }, { 2.3, 0.9, 2 }, { 14, 10, 14 }, { 3.8, 2.6, 3 }, { 1, 0.8, 1.1 } } do
			local w, h, d = s[1], s[2], s[3]
			local trims = PropDetail.crate(w, h, d)
			assert(#trims >= 4, "four corner posts at least")
			for _, t in trims do
				-- (A brace's reach: its length along its turn, plus its thickness.)
				local c, sn = math.abs(math.cos(t.rz)), math.abs(math.sin(t.rz))
				local rx = t.w * c + t.h * sn
				local ry = t.w * sn + t.h * c
				assert(math.abs(t.x) + rx / 2 <= w / 2 + 0.11, `{t.n} off the crate's side ({w}x{h}x{d})`)
				assert(math.abs(t.y) + ry / 2 <= h / 2 + 0.02, `{t.n} over the crate's top ({w}x{h}x{d})`)
				assert(math.abs(t.z) + t.d / 2 <= d / 2 + 0.16, `{t.n} off the crate's face ({w}x{h}x{d})`)
			end
		end
		-- Turned a quarter: the posts sit at the turned corners.
		local p = { u = 5, y = 1, v = -3, w = 4, h = 2, d = 2, ry = math.pi / 2, lod = "fine" }
		for _, t in PropDetail.crateTrims(p) do
			assert(t.ry == p.ry and t.lod == "fine", "turned with it, in its lod")
			if t.n == "CratePost" then
				-- (Its x runs along -v now: the long side's corners are 2 along v, 1 along u.)
				assert(math.abs(math.abs(t.v - p.v) - 1.95) < 0.2, `post along v: {t.v - p.v}`)
				assert(math.abs(math.abs(t.u - p.u) - 0.95) < 0.2, `post along u: {t.u - p.u}`)
			end
		end
	end)
end
