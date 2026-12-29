--!nocheck
-- Tests for shared/DriftSparks: when a drift's sparks change colour and which way they fly.

local Sparks = require("../src/shared/DriftSparks")
local SLIDE = math.rad(35)

local function hold(r, secs, slip, held)
	local on, burst
	for _ = 1, math.floor(secs * 60 + 0.5) do
		local b
		on, b = Sparks.step(r, 1 / 60, slip, held)
		burst = burst or b
	end
	return on, burst
end

return function(test)
	test("drift sparks: gold, then orange, then blue, and a burst on letting go", function()
		local r = Sparks.new()
		assert(hold(r, 0.5, SLIDE, true) and Sparks.level(r.secs) == 1)
		hold(r, 1, SLIDE, true)
		assert(Sparks.level(r.secs) == 2)
		hold(r, 1, SLIDE, true)
		assert(Sparks.level(r.secs) == 3)
		local on, burst = Sparks.step(r, 1 / 60, SLIDE, false)
		assert(not on and burst == 3 and r.secs == 0, "bursts blue the moment it's let go")
		local _, again = hold(r, 1, SLIDE, false)
		assert(again == nil, "once")
	end)
	test("drift sparks: a flick never bursts, and driving straight never builds up", function()
		local r = Sparks.new()
		hold(r, 0.4, SLIDE, true)
		local _, burst = Sparks.step(r, 1 / 60, SLIDE, false)
		assert(burst == nil)
		local on = hold(r, 5, math.rad(3), true)
		assert(not on and r.secs == 0)
	end)
	test("drift sparks: swinging to the other side keeps the drift; another player's ends by itself", function()
		local r = Sparks.new()
		hold(r, 1.5, SLIDE, true)
		local _, burst = hold(r, 0.15, 0, true)
		assert(burst == nil)
		hold(r, 1, -SLIDE, true)
		assert(Sparks.level(r.secs) == 3)
		local o = Sparks.new()
		hold(o, 1.5, SLIDE, nil)
		local _, ended = hold(o, 1, 0, nil)
		assert(ended == 2)
	end)
	test("drift sparks: thrown back along the slide and to the outside of the bend", function()
		-- Turning right: the nose is right of where it's going, so it goes left and the outside is the left.
		local tx, tz, ox, oz = Sparks.ways(SLIDE)
		assert(tx < 0 and tz < 0 and ox < 0, "going ahead and left")
		assert(math.abs(tx * ox + tz * oz) < 1e-9, "square to each other")
		assert(Sparks.load(-2, SLIDE) == 1 and Sparks.load(2, SLIDE) < 1, "the left tyre carries it")
		local ux, _, px = Sparks.ways(-SLIDE)
		assert(ux > 0 and px > 0 and Sparks.load(2, -SLIDE) == 1, "and turning left, the other way round")
		assert(Sparks.load(0, SLIDE) == 1)
		assert(Sparks.strength(math.rad(9)) == 0 and Sparks.strength(math.rad(-50)) == 1)
	end)
end
