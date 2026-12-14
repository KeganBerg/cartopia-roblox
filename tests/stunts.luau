--!nocheck
-- Tests for the hub's stunt park: shared/StuntScore (tricks, chains, landings), shared/StuntPark's
-- layout, and server/Stunts (the weekly top runs, in memory).

local StuntScore = require("../src/shared/StuntScore")
local StuntPark = require("../src/shared/StuntPark")
local Stunts = require("../src/server/Stunts")

return function(test)
	test("a clean jump scores air, spins and flips", function()
		local tricks = StuntScore.jump(1.5, math.pi * 2.05, math.pi * 2 + 0.3)
		assert(tricks, "landed")
		assert(#tricks == 3, `{#tricks} tricks`)
		assert(tricks[1].points == 180, `air {tricks[1].points}`)
		assert(tricks[2].name == "360 Spin" and tricks[2].points == 300, tricks[2].name)
		assert(tricks[3].name == "Backflip" and tricks[3].points == 400, tricks[3].name)
		local front = StuntScore.jump(1, 0, -math.pi * 4)
		assert(front and front[2].name == "Double Frontflip" and front[2].points == 800, "double front")
	end)

	test("landing on the roof is a wipeout; a hop is nothing", function()
		assert(StuntScore.jump(1.2, 0, math.pi) == nil, "half flip crashes")
		assert(StuntScore.jump(1.2, 0, math.pi * 2 - math.rad(70)) == nil, "70 degrees short crashes")
		assert(StuntScore.jump(1.2, 0, math.pi * 2 - math.rad(40)) ~= nil, "40 degrees short lands")
		local hop = StuntScore.jump(0.1, 0, 0)
		assert(hop and #hop == 0, "a bump scores nothing")
	end)

	test("a let-go flip finishes the way it was going, or tips back", function()
		local tau = 2 * math.pi
		assert(StuntScore.restFlip(tau * 0.3, 1) == tau, "past a quarter: on round to a backflip")
		assert(StuntScore.restFlip(tau * 0.2, 1) == 0, "short of a quarter: back level")
		assert(StuntScore.restFlip(-tau * 1.3, -1) == -tau * 2, "front: on to the double")
		assert(StuntScore.restFlip(-tau * 0.1, -1) == 0, "front: back level")
		assert(StuntScore.restFlip(tau * 0.6, 0) == tau, "no way yet: nearest")
		-- Every rest is a clean landing.
		for _, a in { 0.4, 1.7, -2.2, 5.9 } do
			local tricks = StuntScore.jump(1, 0, StuntScore.restFlip(a, 1))
			assert(tricks ~= nil, `rest of {a} lands`)
		end
	end)

	test("chains multiply and run out", function()
		local c = StuntScore.new()
		StuntScore.add(c, { name = "A", points = 100 }, 0)
		assert(StuntScore.total(c) == 100)
		StuntScore.add(c, { name = "B", points = 100 }, 1)
		StuntScore.add(c, { name = "C", points = 100 }, 2)
		assert(StuntScore.total(c) == 600, `x2 of 300: {StuntScore.total(c)}`)
		assert(not StuntScore.done(c, 4), "still linking")
		assert(StuntScore.done(c, 2 + StuntScore.CHAIN), "ran out")
		assert(StuntScore.mult(50) == StuntScore.MAX_MULT)
		assert(not StuntScore.done(StuntScore.new(), 100), "empty chains never bank")
	end)

	test("drifts need a moment of sliding", function()
		assert(StuntScore.drift(0.5, 50) == nil)
		local pts = 0
		for _ = 1, 120 do
			pts += StuntScore.driftPoints(1 / 60, 70)
		end
		local d = StuntScore.drift(2, pts)
		assert(d and d.points == 180, `2 s at full speed: {d and d.points}`)
	end)

	test("the park sits in the meadow off the hub, clear of roads and towns", function()
		local x0, x1, z0, z1 = StuntPark.rectXZ()
		-- Off the hub's square (+-160) and its spoke roads (|x|, |z| < 25), inside the ring road
		-- (its kerb at 700 - 25).
		assert(x1 < -160 and z0 > 160, "off the square")
		assert(x0 > -675 and z1 < 675, "inside the ring road")
		assert(StuntPark.inside(-380, 380) and not StuntPark.inside(0, 0))
		-- The loop's way in and out stay on the pad.
		for k = 0, 16 do
			local feet = StuntPark.loopPoint(k / 16 * 2 * math.pi)
			assert(StuntPark.inside(feet.x, feet.z), "loop on the pad")
		end
		local entry = StuntPark.loopPoint(0)
		local exit = StuntPark.loopPoint(2 * math.pi)
		assert(math.abs(entry.y - StuntPark.TOP) < 1e-6 and math.abs(exit.y - StuntPark.TOP) < 1e-6, "on the ground both ends")
		assert(math.abs(exit.z - entry.z - StuntPark.LOOP.shift) < 1e-6, "comes out beside the way in")
		local top = StuntPark.loopPoint(math.pi)
		assert(math.abs(top.y - StuntPark.TOP - 2 * StuntPark.LOOP.r) < 1e-6, "over the top")
	end)

	test("every ramp's launch speeds land on its landing (with lighter gravity in flight)", function()
		local g = 196.2 * (1 - StuntPark.FLOAT)
		-- Where a car off the lip comes back down to height `land` (studs past the lip).
		local function reach(kick, speed, lipH, landH)
			local up = math.min(StuntPark.LIFT + kick * speed, StuntPark.MAX_UP)
			-- lipH + up t - g t^2 / 2 = landH
			local t = (up + math.sqrt(up * up + 2 * g * (lipH - landH))) / g
			return speed * t
		end
		local K, M = StuntPark.LAUNCH.Kicker, StuntPark.LAUNCH.MegaRamp
		-- The Kicker: lip at x -336, 8 high; landing deck x -410..-416 (8 high), ramp down to -452.
		for _, v in { K[1], K[2] } do
			local d = reach(StuntPark.KICK, v, 8, 4)
			assert(d >= 74 and d <= 116, `Kicker at {v}: {d}`)
		end
		-- The Mega Ramp: lip at z 340, 16 high; deck z 420..430 (16 high), ramp down to 480.
		for _, v in { M[1], M[2] } do
			local d = reach(StuntPark.MEGA, v, 16, 8)
			assert(d >= 80 and d <= 140, `Mega at {v}: {d}`)
		end
		assert(StuntPark.LOOP.minSpeed <= 35, "the loop takes an ordinary run-up")
	end)

	test("the board keeps each player's best run this week", function()
		local t, week = 0, "2026-W50"
		local s = Stunts.new(nil, function()
			return t
		end, function()
			return week
		end, StuntScore.MAX_RUN)
		assert(#s:top() == 0)
		local best, beat = s:submit(1, "Ann", 1200)
		assert(best == 1200 and beat)
		best, beat = s:submit(1, "Ann", 900)
		assert(best == 1200 and not beat, "a worse run doesn't replace it")
		s:submit(2, "Bo", 3000)
		t += 60
		local rows = s:top()
		assert(#rows == 2 and rows[1].name == "Bo" and rows[1].points == 3000 and rows[2].place == 2)
		assert(s:placeOf(1) == 2 and s:placeOf(3) == nil)
		week = "2026-W51"
		assert(s:best(1) == 0, "a new week starts fresh")
		assert(Stunts.format(1234567) == "1,234,567" and Stunts.format(999) == "999")
	end)

	test("runs a client sends are checked", function()
		local t = 0
		local s = Stunts.new(nil, function()
			return t
		end, function()
			return "w"
		end, StuntScore.MAX_RUN)
		assert(s:check(1, 500, 2) == 500)
		assert(s:check(1, 500, 2) == nil, "too soon after the last")
		t += 5
		assert(s:check(1, StuntScore.MAX_RUN + 1, 2) == nil, "too big")
		t += 5
		assert(s:check(1, 10.5, 2) == nil, "not whole")
		t += 5
		assert(s:check(1, "9", 2) == nil, "not a number")
		t += 5
		assert(s:check(1, 0 / 0, 2) == nil, "nan")
		t += 5
		assert(s:check(1, 100, 0) == nil, "no tricks")
	end)
end
