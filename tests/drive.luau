--!nocheck
-- Tests for shared/CarFeel: the driving feel out in the world (client/CarDrive).

local CarFeel = require("../src/shared/CarFeel")

local DT = 1 / 60

local function run(s, seconds, throttle, steer, boost, tune)
	for _ = 1, math.floor(seconds / DT + 0.5) do
		s = CarFeel.step(s, DT, throttle, steer, boost, tune)
	end
	return s
end

return function(test)
	test("pulls away smoothly and settles at the top speed", function()
		local s = run(CarFeel.new(), 1, 1, 0, false)
		assert(s.speed > 20 and s.speed < 35, `after 1 s: {s.speed}`)
		s = run(s, 3, 1, 0, false)
		assert(s.speed > 55, `after 4 s: {s.speed}`)
		s = run(s, 10, 1, 0, false)
		assert(math.abs(s.speed - CarFeel.TOP) < 0.01, `top: {s.speed}`)
		assert(CarFeel.TOP < 110, "slower than before")
	end)

	test("boost raises the top speed, then eases back down", function()
		local s = run(CarFeel.new(), 15, 1, 0, true)
		assert(math.abs(s.speed - CarFeel.TOP * CarFeel.BOOST) < 0.01, `boost top: {s.speed}`)
		s = run(s, 0.5, 1, 0, false)
		assert(s.speed < CarFeel.TOP * CarFeel.BOOST and s.speed > CarFeel.TOP, `easing: {s.speed}`)
		s = run(s, 5, 1, 0, false)
		assert(math.abs(s.speed - CarFeel.TOP) < 0.01, `back to top: {s.speed}`)
	end)

	test("coasts, brakes, then backs up slowly", function()
		local s = run(CarFeel.new(), 10, 1, 0, false)
		local c = run(s, 1, 0, 0, false)
		assert(c.speed < s.speed and c.speed > s.speed - 20, `coast: {c.speed}`)
		local b = run(s, 0.9, -1, 0, false)
		assert(b.speed >= 0 and b.speed < 5, `nearly stopped by braking in 0.9 s: {b.speed}`)
		b = run(b, 10, -1, 0, false)
		assert(math.abs(b.speed + CarFeel.REVERSE) < 0.01, `reverse: {b.speed}`)
		b = run(b, 1, 1, 0, false)
		assert(b.speed >= 0, "forward brakes a reversing car first")
		local stop = run(s, 30, 0, 0, false)
		assert(stop.speed == 0, "rolls to a stop")
	end)

	test("steers gradually, never spins in place, gentler at speed", function()
		local still = run(CarFeel.new(), 1, 0, 1, false)
		assert(still.turn == 0, "no turning standing still")
		assert(still.steer == 1, "wheel fully turned after a second")
		local first = CarFeel.step(CarFeel.new(), DT, 0, 1, false)
		assert(first.steer < 0.2, "a key press turns the wheel in, not all at once")
		local slow = run(CarFeel.new(), 0.6, 1, 0, false)
		slow = run(slow, 1, 0.3, 1, false)
		local fast = run(CarFeel.new(), 15, 1, 0, false)
		fast = run(fast, 1, 1, 1, false)
		local rSlow = slow.speed / slow.turn
		local rFast = fast.speed / fast.turn
		assert(rFast > rSlow * 2.5, `wider circle when fast: {rSlow} vs {rFast}`)
		assert(fast.turn <= CarFeel.MAX_TURN and fast.turn > 0.9, `snappy turn at top speed: {fast.turn}`)
		-- Quick to bite: the wheel is fully in within a fifth of a second, and flicking it the
		-- other way swaps sides about as fast.
		local bite = run(fast, 0.2, 1, 1, false)
		assert(bite.steer == 1, `full lock in 0.2 s: {bite.steer}`)
		local flick = run(bite, 0.35, 1, -1, false)
		assert(flick.steer < -0.9, `flicked the other way in 0.35 s: {flick.steer}`)
		local centred = run(bite, 0.15, 1, 0, false)
		assert(math.abs(centred.steer) < 1e-6, `straight again 0.15 s after letting go: {centred.steer}`)
		-- The swing has weight: it rolls in over a few frames instead of snapping, and settles.
		local straight = run(CarFeel.new(), 15, 1, 0, false)
		local roll = run(straight, 0.1, 1, 1, false)
		assert(roll.turn > 0 and roll.turn < 0.4, `rolls into the turn: {roll.turn}`)
		local settle = run(straight, 0.8, 1, 1, false)
		local after = CarFeel.step(settle, DT, 1, 1, false)
		assert(after.turn >= settle.turn - 1e-9, "no wobble once in the turn")
		-- The fastest cars, boosting, still corner (not a wide drift across the road).
		local tune = CarFeel.tune(150)
		local top = run(CarFeel.new(), 20, 1, 0, true, tune)
		top = run(top, 0.5, 1, 1, true, tune)
		assert(top.turn >= CarFeel.TURN_TOP - 0.02, `top car, boosting: {top.turn}`)
		local back = run(CarFeel.new(), 3, -1, 1, false)
		assert(back.turn < 0, "backing up with right lock swings the nose the other way")
	end)

	test("loses speed against a wall", function()
		local s = run(CarFeel.new(), 10, 1, 0, false)
		CarFeel.blocked(s, 0)
		assert(s.speed <= 6, `blocked: {s.speed}`)
		local free = run(CarFeel.new(), 10, 1, 0, false)
		CarFeel.blocked(free, free.speed - 1)
		assert(math.abs(free.speed - CarFeel.TOP) < 0.01, "unchanged when free")
	end)

	test("a car's PI sets its top speed and pull: higher PI, faster car", function()
		local data = require("../src/shared/Game/data")
		local STOCK = { engine = 0, turbo = 0, tires = 0, weight = 0 }
		local MAXED = { engine = 5, turbo = 5, tires = 5, weight = 5 }
		local cheap, best = math.huge, -math.huge
		for _, c in data.CARS do
			local pi = data.performance(c, STOCK)
			cheap, best = math.min(cheap, pi), math.max(best, pi)
		end
		local lo, hi = CarFeel.tune(cheap), CarFeel.tune(best)
		assert(lo.top >= CarFeel.TOP_MIN and lo.top < 60, `cheapest car top: {lo.top}`)
		assert(hi.top > 95 and hi.top <= CarFeel.TOP_MAX, `best car top: {hi.top}`)
		-- Every step up in PI is a step up in speed, upgrades included.
		local last = CarFeel.tune(0)
		for pi = 1, 200 do
			local t = CarFeel.tune(pi)
			assert(t.top >= last.top and t.accel >= last.accel, `PI {pi} not slower than {pi - 1}`)
			last = t
		end
		local pip = data.carDef("pip")
		assert(CarFeel.tune(data.performance(pip, MAXED)).top > CarFeel.tune(data.performance(pip, STOCK)).top, "upgrades speed a car up")
		-- Driven flat out, the better car really is faster, and quicker off the line.
		local a = run(CarFeel.new(), 15, 1, 0, false, lo)
		local b = run(CarFeel.new(), 15, 1, 0, false, hi)
		assert(math.abs(a.speed - lo.top) < 0.01 and math.abs(b.speed - hi.top) < 0.01, `tops {a.speed} {b.speed}`)
		local a1 = run(CarFeel.new(), 2, 1, 0, false, lo)
		local b1 = run(CarFeel.new(), 2, 1, 0, false, hi)
		assert(b1.speed > a1.speed * 1.5, `after 2 s: {a1.speed} vs {b1.speed}`)
		-- Boost still lifts each car's own top speed by the same share.
		local boosted = run(CarFeel.new(), 20, 1, 0, true, lo)
		assert(math.abs(boosted.speed - lo.top * CarFeel.BOOST) < 0.01, `boosted: {boosted.speed}`)
		-- No PI known: the old middle-of-the-road car.
		local none = CarFeel.tune(nil)
		assert(none.top == CarFeel.TOP and none.accel == CarFeel.ACCEL, "fallback")
	end)
end
