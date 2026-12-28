--!nocheck
-- Tests for shared/Suspension: how a car's body rides over its wheels.

local Suspension = require("../src/shared/Suspension")

local DT = 1 / 60
local STILL = { ahead = 0, side = 0, y = 0 }

local function run(s, seconds, d, under)
	for _ = 1, math.floor(seconds / DT + 0.5) do
		Suspension.step(s, DT, d, under)
	end
	return s
end

-- How far the body is down over its lowest wheel, and up over its highest (studs).
local function room(s)
	local low, top = math.huge, -math.huge
	for i, w in s.wheels do
		local r = s.h + s.r * w.x - s.p * w.z - s.lift[i]
		low, top = math.min(low, r), math.max(top, r)
	end
	return low, top
end

return function(test)
	test("suspension: a parked car sits still and level", function()
		local s = run(Suspension.new(), 2, STILL, { 0, 0, 0, 0 })
		assert(s.h == 0 and s.p == 0 and s.r == 0 and s.y == 0)
	end)

	test("suspension: rolls out of a bend, dives on the brakes, squats pulling away", function()
		local s = run(Suspension.new(), 2, { ahead = 0, side = 60, y = 0 })
		assert(s.r > 0.03, `turning right, the right side comes up: {s.r}`)
		assert(s.roll == 0, "and the wheels stay flat on the road")
		s = run(Suspension.new(), 2, { ahead = -60, side = 0, y = 0 })
		assert(s.p < -0.03, `nose down braking: {s.p}`)
		s = run(Suspension.new(), 2, { ahead = 30, side = 0, y = 0 })
		assert(s.p > 0.015, `nose up pulling away: {s.p}`)
	end)

	test("suspension: lies along a hill, whichever way it's facing", function()
		-- 1 in 5, the nose uphill (wheels: front left, front right, back left, back right).
		local s = run(Suspension.new(), 2, STILL, { 1, 1, -1, -1 })
		assert(math.abs(s.pitch - math.atan(0.2)) < 0.01, `up the hill: {s.pitch}`)
		assert(math.abs(s.p) < 0.003 and math.abs(s.h) < 0.01, "settled on it")
		s = run(Suspension.new(), 2, STILL, { -0.6, 0.6, -0.6, 0.6 })
		assert(math.abs(s.roll - math.atan(0.2)) < 0.01, `across it: {s.roll}`)
	end)

	test("suspension: climbing a steady hill doesn't leave it squashed", function()
		local s = Suspension.new()
		for i = 1, 180 do
			Suspension.step(s, DT, { ahead = 0, side = 0, y = i * 9 * DT }, { 1, 1, -1, -1 })
		end
		assert(math.abs(s.h) < 0.01, `{s.h}`)
	end)

	test("suspension: lands on its springs, bobs back up and settles within a second and a half", function()
		local s = Suspension.new()
		local y = 6
		run(s, 0.2, { ahead = 0, side = 0, y = y }, {})
		local v = 0
		while y > 0 do
			v += 100 * DT
			y = math.max(0, y - v * DT)
			Suspension.step(s, DT, { ahead = 0, side = 0, y = y }, if y > 0.5 then {} else { 0, 0, 0, 0 })
		end
		local lowest = 0
		for _ = 1, 90 do
			Suspension.step(s, DT, STILL, { 0, 0, 0, 0 })
			lowest = math.min(lowest, s.h)
		end
		assert(lowest < -0.12, `sinks: {lowest}`)
		assert(math.abs(s.h) < 0.015, `settled: {s.h}`)
	end)

	test("suspension: the body never drops onto a tyre or lifts off its wheels, whatever it's put through", function()
		local s = Suspension.new()
		local seed = 5
		local function rnd()
			seed = (seed * 16807) % 2147483647
			return seed / 2147483647 * 2 - 1
		end
		for i = 1, 4000 do
			if i % 20 == 0 then
				Suspension.jolt(s, rnd() * 80, rnd() * 80)
			end
			local dt = if i % 7 == 0 then 1 / 15 else DT
			Suspension.step(s, dt, { ahead = rnd() * 90, side = rnd() * 90, y = rnd() * 2 }, { rnd() * 2, rnd() * 2, rnd() * 2, if i % 3 == 0 then nil else rnd() })
			local low, top = room(s)
			assert(low > -Suspension.BUMP - 1e-6, `step {i}: {low} studs into the arch`)
			assert(top < Suspension.DROOP + 1e-6, `step {i}: {top} studs over its wheel`)
			assert(s.h == s.h and math.abs(s.pitch) <= Suspension.STEEP)
		end
	end)

	-- Up a ramp and off its end, as CarDrive measures it: the ground under each wheel, or nothing in reach.
	local function jump(each)
		local s = Suspension.new()
		local SPEED, RISE, LONG = 90, 4, 24
		local function ground(at)
			return if at > 0 and at < LONG then RISE * at / LONG else 0
		end
		local y, v, at = 0, 0, -30
		for _ = 1, 150 do
			at += SPEED * DT
			local floor = ground(at)
			if y > floor + 0.05 then
				v -= 196 * DT
				y = math.max(y + v * DT, floor)
			else
				v = if at > 0 and at < LONG then SPEED * RISE / LONG else 0
				y = floor
			end
			local under = {}
			for i, w in s.wheels do
				local h = ground(at - w.z) - y
				under[i] = if h >= -Suspension.REACH then h else nil
			end
			Suspension.step(s, DT, { ahead = 0, side = 0, y = y, speed = SPEED }, under)
			each(s, at, y)
		end
		return s
	end

	test("suspension: flies off a ramp nose up and lands without a flick", function()
		local last, flew, down = nil, 0, 0
		local s = jump(function(s, at, y)
			if at > 24 and y > 1 then
				flew += 1
				assert(s.pitch + s.p > -0.06, `diving at {at}: {math.deg(s.pitch + s.p)} degrees`)
				assert(math.abs(s.y) < 1, `off its path by {s.y}`)
			end
			if at > 24 and y == 0 then
				down = math.min(down, s.h)
			end
			local tilt = s.pitch + s.p
			assert(last == nil or math.abs(tilt - last) < 0.09, `flicked {math.deg(tilt - (last or 0))} degrees at {at}`)
			last = tilt
		end)
		assert(flew > 5, `in the air for {flew} frames`)
		assert(down < -0.05, `sinks on landing: {down}`)
		assert(math.abs(s.pitch) < 0.01 and math.abs(s.p) < 0.03, "level again")
	end)

	test("suspension: getting in rocks it towards the driver's side, then it's still", function()
		local s = Suspension.new()
		Suspension.board(s)
		run(s, 0.12, STILL)
		assert(s.h < -0.02 and s.r > 0.01, `down on the left: {s.h}, {s.r}`)
		run(s, 1.5, STILL)
		assert(math.abs(s.h) < 0.01 and math.abs(s.r) < 0.003, "settled")
	end)

	test("suspension: a motorbike leans into its bends", function()
		local s = Suspension.new({ { x = 0, z = -3 }, { x = 0, z = 3 } })
		assert(s.bike)
		run(s, 2, { ahead = 0, side = 60, y = 0 })
		assert(s.lean > 0.2, `into the bend: {s.lean}`)
		assert(s.r == 0, "not out of it")
	end)
end
