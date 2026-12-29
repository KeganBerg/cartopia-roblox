--!nocheck
-- Tests for shared/ExhaustPops (when a car's exhaust crackles and how big), with the real gearbox and car
-- behind it, and every car's pipes in Catalog.EXHAUSTS.

local ExhaustPops = require("../src/shared/ExhaustPops")
local EngineNote = require("../src/shared/EngineNote")
local CarFeel = require("../src/shared/CarFeel")
local RollOdds = require("../src/shared/RollOdds")
local data = require("../src/shared/Game/data")
local Catalog = require("../src/shared/Models/Catalog")

local function dice(seed)
	return function()
		seed = (seed * 16807) % 2147483647
		return seed / 2147483647
	end
end

-- Drives a car through { seconds, throttle } legs; every pop with its time.
local function drive(class, pi, level, legs, fps, seed)
	local p, tune = EngineNote.PROFILES[class], CarFeel.tune(pi)
	local car, note, s = CarFeel.new(), EngineNote.new(p), ExhaustPops.new()
	local rand, dt, t, pops = dice(seed or 7), 1 / (fps or 60), 0, {}
	for _, leg in legs do
		for _ = 1, math.floor(leg[1] / dt) do
			car = CarFeel.step(car, dt, leg[2], 0, false, tune)
			note = EngineNote.step(note, p, dt, car.speed, tune.top, math.max(0, leg[2]))
			t += dt
			local pop = ExhaustPops.step(s, dt, level, EngineNote.rev(p, note.rpm), math.max(0, leg[2]), note.shifted, car.speed, rand)
			if pop then
				table.insert(pops, { t = t, kind = pop.kind, force = pop.force })
			end
		end
	end
	return pops
end
local function count(pops, kind, from, to)
	local n = 0
	for _, p in pops do
		if p.kind == kind and p.t >= (from or 0) and p.t < (to or math.huge) then
			n += 1
		end
	end
	return n
end

local function eq(a, b, what)
	assert(a == b, `{what or ""} {tostring(a)}, not {tostring(b)}`)
end

return function(test)
	test("exhaust: a flat-out pull pops at the shifts and nowhere else", function()
		for class in EngineNote.PROFILES do
			if class == "electric" then
				continue
			end
			local pops = drive(class, 80, 1, { { 14, 1 } })
			assert(count(pops, "shift") >= 2, `{class}: {count(pops, "shift")} shift pops`)
			eq(count(pops, "crackle"), 0, class)
		end
	end)

	test("exhaust: lifting off crackles as many times as the level says, then stops", function()
		for level, look in ExhaustPops.LEVELS do
			for seed = 1, 12 do
				local pops = drive("sport", 80, level, { { 6, 1 }, { 4, 0 } }, 60, seed * 991)
				local n = count(pops, "crackle", 6)
				assert(n >= look.pops[1] and n <= look.pops[2], `level {level}: {n}`)
				for _, p in pops do
					assert(p.t < 6 + 0.1 + look.pops[2] * 0.26, "a crackle long after")
					assert(p.force > 0 and p.force <= 1, "force")
				end
			end
		end
	end)

	test("exhaust: the same at 30 and 144 frames a second", function()
		for _, fps in { 30, 144 } do
			local pops = drive("super", 100, 6, { { 6, 1 }, { 3, 0 } }, fps)
			assert(count(pops, "shift") >= 2 and count(pops, "crackle", 6) >= 5, `at {fps}`)
		end
	end)

	test("exhaust: quiet when cruising, crawling, braking from slow, reversing or tapping", function()
		eq(#drive("sport", 80, 6, { { 12, 0.45 }, { 3, 0 } }), 0, "gentle driving")
		eq(#drive("sport", 80, 6, { { 0.3, 1 }, { 2, 0 } }), 0, "a tap from standing")
		eq(#drive("sport", 80, 6, { { 4, -1 }, { 2, 0 } }), 0, "reverse")
	end)

	test("exhaust: back on the throttle cuts a lift's crackle short, and it can't machine-gun", function()
		local cut = drive("super", 100, 6, { { 6, 1 }, { 0.2, 0 }, { 1.5, 1 } })
		assert(count(cut, "crackle", 6.25) <= ExhaustPops.LEVELS[6].extra, "carried on under power")
		local legs = { { 6, 1 } }
		for _ = 1, 20 do
			table.insert(legs, { 0.5, 1 })
			table.insert(legs, { 0.1, 0 })
		end
		local n = #drive("super", 100, 6, legs) - #drive("super", 100, 6, { { 6, 1 } })
		assert(n <= 24, `{n} pops in 12 seconds of tapping`)
	end)

	test("exhaust: rarer is bigger, and every car has a level", function()
		for i = 2, #ExhaustPops.LEVELS do
			local a, b = ExhaustPops.LEVELS[i - 1], ExhaustPops.LEVELS[i]
			assert(b.long > a.long and b.wide > a.wide and b.pops[2] >= a.pops[2] and b.light > a.light and b.sparks >= a.sparks, `level {i}`)
		end
		local order = { common = 1, uncommon = 1, rare = 2, epic = 3, legendary = 4, mythic = 5, celestial = 6, divine = 6 }
		for _, c in data.CARS do
			local tier = RollOdds.tierOf(c.id)
			local rank = tier and RollOdds.rankOf(tier)
			local level = ExhaustPops.level(rank, c.power)
			if rank and order[rank] then
				eq(level, order[rank], c.id)
			else
				assert(level >= 3 and level <= 6, c.id)
			end
			assert(ExhaustPops.level(rank, c.power, true) >= level, c.id)
		end
		eq(ExhaustPops.customLevel(40), 1)
		eq(ExhaustPops.customLevel(130, true), 6)
	end)

	test("exhaust: every car's pipes, stock and with each exhaust mod, are on the car", function()
		local v = function(x, y, z)
			return { x = x, y = y, z = z }
		end
		local cars = {}
		for _, c in data.CARS do
			table.insert(cars, c.id)
		end
		for id in Catalog.EXHAUSTS do
			if id:sub(1, 3) == "cw_" then
				table.insert(cars, id)
			end
		end
		assert(#cars > 155, `{#cars} cars`)
		local pipes, missing = 0, {}
		for _, id in cars do
			local parts = Catalog.MODELS[id]
			local list = Catalog.EXHAUSTS[id]
			if not parts then
				continue
			end
			if not list then
				table.insert(missing, id)
				continue
			end
			local lo, hi = { math.huge, math.huge, math.huge }, { -math.huge, -math.huge, -math.huge }
			for _, p in parts do
				local reach = math.max(p[9], p[10], p[11]) / 2
				for k = 1, 3 do
					lo[k] = math.min(lo[k], p[k + 1] - reach)
					hi[k] = math.max(hi[k], p[k + 1] + reach)
				end
			end
			for _, m in data.MODS do
				if m.slot == "exhaust" and Catalog.MODELS[`mod:{id}:{m.id}`] then
					assert(list[m.id], `{id} has no pipes for {m.id}`)
				end
			end
			for mod, text in list do
				for _, tip in ExhaustPops.tips(text, v) do
					pipes += 1
					local at = { tip.at.x, tip.at.y, tip.at.z }
					for k = 1, 3 do
						assert(at[k] > lo[k] - 1.6 and at[k] < hi[k] + 1.6, `{id} {mod}: a pipe off the car`)
					end
					local len = math.sqrt(tip.out.x ^ 2 + tip.out.y ^ 2 + tip.out.z ^ 2)
					assert(math.abs(len - 1) < 0.03, `{id} {mod}: which way`)
					assert(tip.out.z < 0.1, `{id} {mod}: fire towards the driver`)
					assert(tip.r > 0.05 and tip.r < 0.7, `{id} {mod}: radius {tip.r}`)
				end
			end
		end
		eq(table.concat(missing, " "), "", "cars with no entry:")
		assert(pipes > 1500, `{pipes} pipes`)
	end)

	test("exhaust: a flame is out of the pipe at once and dies away to nothing", function()
		assert(ExhaustPops.shape(0.02) > 0.5 and ExhaustPops.shape(0.14) == 1)
		local last = 1
		for t = 0.14, 0.99, 0.05 do
			assert(ExhaustPops.shape(t) <= last)
			last = ExhaustPops.shape(t)
		end
		eq(ExhaustPops.shape(1), 0)
		-- The calm one never jumps: under a tenth of its brightness in a sixtieth of a second.
		local step = 1 / 60 / ExhaustPops.CALM_LIFE
		for t = 0, 1, step do
			assert(math.abs(ExhaustPops.calmShape(t + step) - ExhaustPops.calmShape(t)) < 0.1)
		end
	end)

	test("exhaust: another player's throttle is read off how the car moves", function()
		eq(ExhaustPops.guess(0, 20, 50, 100), 1)
		eq(ExhaustPops.guess(1, -20, 80, 100), 0)
		eq(ExhaustPops.guess(1, 0, 60, 100), 1)
		eq(ExhaustPops.guess(0, 0, 60, 100), 0)
		eq(ExhaustPops.guess(0, 0, 99, 100), 1)
	end)
end
