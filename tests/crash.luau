--!nocheck
-- Tests for shared/Crash: car-to-car hits out in the world (client/Crashes).

local Crash = require("../src/shared/Crash")

local function body(vx, vz, hl, hw, still)
	local m, i = Crash.mass(hl, hw)
	return { vx = vx, vz = vz, w = 0, m = if still then math.huge else m, i = if still then math.huge else i }
end

return function(test)
	test("crash: boxes apart don't hit, overlapping ones do", function()
		local a = Crash.box(0, 0, 0, 1, 7, 3.5)
		assert(Crash.hit(a, Crash.box(0, 15, 0, 1, 7, 3.5)) == nil, "nose to tail with a gap")
		assert(Crash.hit(a, Crash.box(7.6, 0, 0, 1, 7, 3.5)) == nil, "side by side with a gap")
		local h = Crash.hit(a, Crash.box(0, 13, 0, 1, 7, 3.5))
		assert(h, "nose into tail")
		assert(math.abs(h.nz - 1) < 1e-6 and math.abs(h.nx) < 1e-6, "pushed along the road")
		assert(math.abs(h.depth - 1) < 1e-6, "1 stud deep")
		-- A turned box: its corner pokes into the other's side.
		local t = Crash.box(9, 0, 1, 1, 7, 3.5)
		local h2 = Crash.hit(a, t)
		assert(h2 and h2.nx > 0.5, "pushed out sideways")
	end)

	test("crash: ramming a stopped car shoves it on and slows the rammer", function()
		local a = Crash.box(0, 0, 0, 1, 7, 3.5)
		local b = Crash.box(0, 13.5, 0, 1, 7, 3.5)
		local ba, bb = body(0, 60, 7, 3.5), body(0, 0, 7, 3.5)
		local h = Crash.hit(a, b)
		local closing = Crash.bump(a, ba, b, bb, h)
		assert(math.abs(closing - 60) < 1e-6, "closing speed " .. closing)
		assert(bb.vz > 30 and bb.vz < 60, "hit car shoved on: " .. bb.vz)
		assert(ba.vz > 0 and ba.vz < 30, "rammer slowed: " .. ba.vz)
		-- Momentum is kept.
		assert(math.abs(ba.vz * ba.m + bb.vz * bb.m - 60 * ba.m) < 1e-6, "momentum")
		assert(math.abs(bb.w) < 1e-6, "a square hit doesn't spin it")
		-- Moving apart already: nothing happens.
		assert(Crash.bump(a, ba, b, bb, h) == 0, "no second bump")
	end)

	test("crash: a heavy truck shoves a small car further than the other way round", function()
		local function shove(hlA, hwA, hlB, hwB)
			local a = Crash.box(0, 0, 0, 1, hlA, hwA)
			local b = Crash.box(0, hlA + hlB - 0.5, 0, 1, hlB, hwB)
			local ba, bb = body(0, 50, hlA, hwA), body(0, 0, hlB, hwB)
			Crash.bump(a, ba, b, bb, Crash.hit(a, b))
			return bb.vz
		end
		local truck = shove(10, 4.5, 6, 3)
		local car = shove(6, 3, 10, 4.5)
		assert(truck > car * 2, `truck {truck} vs car {car}`)
	end)

	test("crash: clipping a car's corner spins it", function()
		local a = Crash.box(0, 0, 0, 1, 7, 3.5)
		-- Its tail corner, off to the right of the rammer's nose.
		local b = Crash.box(5.5, 13.5, 0, 1, 7, 3.5)
		local ba, bb = body(0, 60, 7, 3.5), body(0, 0, 7, 3.5)
		local h = Crash.hit(a, b)
		assert(h, "touching")
		Crash.bump(a, ba, b, bb, h)
		assert(math.abs(bb.w) > 0.2, "spun: " .. bb.w)
	end)

	test("crash: something that isn't pushed (another player's car) only pushes", function()
		local a = Crash.box(0, 0, 0, 1, 7, 3.5)
		local b = Crash.box(0, 13, 0, 1, 7, 3.5)
		local ba, bb = body(0, 40, 7, 3.5, true), body(0, 0, 7, 3.5)
		Crash.bump(a, ba, b, bb, Crash.hit(a, b))
		assert(ba.vz == 40, "the pusher keeps its speed")
		assert(math.abs(bb.vz - 40 * 1.3) < 1e-6, "the car is shoved: " .. bb.vz)
		local da, db = Crash.apart(math.huge, bb.m, 1)
		assert(da == 0 and db == 1, "only the pushed car moves apart")
		local ea, eb = Crash.apart(10, 10, 1)
		assert(ea == 0.5 and eb == 0.5, "equal cars split it")
	end)

	test("crash: a side swipe drags the other car along and turns it", function()
		-- Driving past at 60, its side just catching a stopped car's.
		local a = Crash.box(0, 0, 0, 1, 7, 3.5)
		local b = Crash.box(6.6, 8, 0, 1, 7, 3.5)
		local ba, bb = body(0, 60, 7, 3.5), body(0, 0, 7, 3.5)
		local dragged, turned = 0, 0
		-- A few frames of the scrape (it moves on and they're pushed apart).
		for _ = 1, 6 do
			local h = Crash.hit(a, b)
			if not h then
				break
			end
			Crash.bump(a, ba, b, bb, h)
			local _, on = Crash.apart(ba.m, bb.m, h.depth)
			a = Crash.box(a.x + ba.vx / 30, a.z + ba.vz / 30, 0, 1, 7, 3.5)
			b = Crash.box(b.x + bb.vx / 30 + h.nx * on, b.z + bb.vz / 30 + h.nz * on, 0, 1, 7, 3.5)
			dragged, turned = bb.vz, bb.w
		end
		assert(dragged > 10, "dragged along: " .. dragged)
		assert(math.abs(turned) > 0.3, "turned: " .. turned)
		assert(bb.vx > 2, "pushed aside: " .. bb.vx)
		assert(ba.vz < 60, "the swiper loses some speed")
	end)
end
