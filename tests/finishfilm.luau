--!nocheck
-- Tests for shared/FinishFilm: the finish of a drag race, filmed (client/DragStrip).

local FinishFilm = require("../src/shared/FinishFilm")

local DT = 1 / 60
local LANE = 7.5

return function(test)
	test("a car past the line brakes evenly to a stop inside its room, never backwards", function()
		for _, v0 in { 10, 90, 200, 330 } do
			for _, room in { 25, 115, 345 } do
				local run = FinishFilm.run(v0, room)
				local last, lastV = 0, math.huge
				for t = 0, 8, DT do
					local z, v = FinishFilm.at(run, t)
					assert(z >= last - 1e-6 and z <= room + 1e-6, `at {z} of {room}`)
					assert(v <= lastV + 1e-6 and v >= 0, "sped up again")
					last, lastV = z, v
				end
				assert(lastV == 0, "never stopped")
			end
		end
	end)

	test("the car stops clear of the street lamps, near where it would have", function()
		for strip, ranges in FinishFilm.CLEAR do
			for v0 = 60, 330, 5 do
				for _, short in { false, true } do
					local want = math.min(345, v0 * 1.2)
					local at = FinishFilm.rest(strip, want, short)
					assert(math.abs(at - want) <= 45, `{strip}: {at} for {want}`)
					assert(not short or at <= want, "a loser rolled further")
					local clear = false
					for _, r in ranges do
						clear = clear or (at >= r[1] and at <= r[2])
					end
					assert(clear or short or want < 125 or want > 315, `{strip}: by a lamp at {at}`)
				end
			end
		end
		assert(FinishFilm.rest("nowhere", 200) == 200)
	end)

	test("the slide comes round once, smoothly, and is over when the car stops", function()
		local run = FinishFilm.run(200, 345)
		local last = 0
		for t = 0, 6, DT do
			local k = FinishFilm.slide(run, t)
			assert(k >= last - 1e-9 and k - last < 0.03, `jumped {k - last}`)
			last = k
		end
		assert(last == 1 and FinishFilm.slide(run, run.time) > 0.99)
	end)

	test("the finish camera: one side of the car, off the kerb, one cut, no jolts", function()
		for _, side in { 1, -1 } do
			for _, won in { true, false } do
				local run = FinishFilm.run(200, 345, if won then 1.3 else 1.1)
				local shot, px, py, pz, cuts = 0, 0, 0, 0, 0
				for t = 0, 40, DT do
					local s, x, y, z, fov = FinishFilm.camera(t, won, side, true)
					if s > 0 then
						local far = math.sqrt(x * x + y * y + z * z)
						assert(x * side > 5, "crossed to the car's other side")
						-- (The road's edge is 16 studs from its middle; the lamps stand just past it.)
						local car = LANE - FinishFilm.TUCK * FinishFilm.slide(run, t)
						assert(car + math.abs(x) < 16.6, `over the kerb: {car + math.abs(x)} at {t}`)
						assert(z > 15 and y > 3 and far > 22 and far < 42, "too near or too far")
						assert(fov > 30 and fov < 70)
						if s == shot then
							local step = math.sqrt((x - px) ^ 2 + (y - py) ^ 2 + (z - pz) ^ 2)
							assert(step < 0.35, `jolted {step} at {t}`)
						else
							cuts += 1
						end
					end
					shot, px, py, pz = s, x, y, z
				end
				assert(cuts == (if won then 2 else 1), `{cuts} cuts`)
			end
		end
	end)
end
