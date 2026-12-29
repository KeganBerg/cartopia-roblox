--!nocheck
-- shared/SpeedFeel: the chase camera's sense of speed, and what's stirred up behind the car.
return function(test)
	local S = require("../src/shared/SpeedFeel")
	local CarFeel = require("../src/shared/CarFeel")
	local Drift = require("../src/shared/Drift")

	-- A whole drive at `fps`: away, flat out, a held right-hand drift, hard on the brakes, stopped.
	local function drive(fps, calm, boost)
		local dt = 1 / fps
		local car, d, c, yaw, tune = CarFeel.new(), Drift.new(), S.new(), 0, CarFeel.tune(90)
		local log = {}
		for i = 1, math.floor(14 * fps) do
			local t = i * dt
			local gas = if t < 8 then 1 elseif t < 11 then -1 else 0
			if t >= 8 and car.speed <= 0.5 then
				gas = 0
			end
			local held = t > 5 and t < 7
			car = CarFeel.step(car, dt, gas, if held then 0.8 else 0, boost == true, tune)
			local before = yaw
			yaw -= car.turn * dt
			yaw, car.speed = Drift.step(d, dt, before, yaw, car.speed, if held then 0.8 else 0, held)
			S.step(c, dt, car.speed, car.accel, 0, d.slip, calm == true)
			table.insert(log, { t = t, back = c.back, dip = c.dip, lean = c.lean, speed = car.speed })
		end
		return log
	end
	local function at(log, t)
		return log[math.clamp(math.floor(t * #log / 14 + 0.5), 1, #log)]
	end

	test("speed feel: it falls back pulling away, dips and comes in on the brakes, and settles", function()
		local log = drive(60)
		assert(at(log, 1.2).back > 2 and at(log, 4.8).back > at(log, 1.2).back, "it doesn't fall back")
		assert(at(log, 4.8).dip < 0.01, "it dips on the throttle")
		local most = 0
		for _, r in log do
			most = math.max(most, r.dip)
			assert(r.back > -S.CLOSE - 0.01 and r.back < S.BACK + S.SURGE + 0.01, `back {r.back}`)
		end
		assert(most > 0.5, `only {most} of a dip`)
		local last = log[#log]
		assert(math.abs(last.back) < 0.1 and last.dip < 0.01 and math.abs(last.lean) < 0.001, "it doesn't settle")
	end)

	test("speed feel: it leans into the drift, gently, and straightens after it", function()
		local log = drive(60)
		local lean = at(log, 6.8).lean
		assert(lean > math.rad(1.5) and lean < math.rad(5), `{math.deg(lean)} degrees`)
		assert(math.abs(at(log, 4.8).lean) < 0.001)
		-- (No faster than the eye takes for a tilt: 12 degrees a second.)
		for i = 2, #log do
			assert(math.abs(log[i].lean - log[i - 1].lean) * 60 < math.rad(12), `a jerk at {log[i].t}`)
			assert(math.abs(log[i].back - log[i - 1].back) * 60 < 14, `a lurch at {log[i].t}`)
		end
		local c = S.new()
		for _ = 1, 120 do
			S.step(c, 1 / 60, 80, 0, 0, -math.rad(40), false)
		end
		assert(c.lean < -math.rad(1.5), "left-hand drifts lean the wrong way")
	end)

	test("speed feel: the same at 30, 60 and 144 frames a second", function()
		local a, b, c = drive(30), drive(60), drive(144)
		for t = 1, 13 do
			assert(math.abs(at(a, t).back - at(b, t).back) < 0.7 and math.abs(at(c, t).back - at(b, t).back) < 0.7, `back at {t}`)
			assert(math.abs(at(a, t).dip - at(b, t).dip) < 0.12 and math.abs(at(c, t).dip - at(b, t).dip) < 0.12, `dip at {t}`)
		end
	end)

	test("speed feel: Reduce motion keeps it still, and turned on mid-drive it goes back", function()
		for _, r in drive(60, true, true) do
			assert(r.back == 0 and r.dip == 0 and r.lean == 0)
		end
		local c = S.new()
		for _ = 1, 200 do
			S.step(c, 1 / 60, 100, 20, 0, 0.6, false)
		end
		assert(c.back > 5)
		for _ = 1, 240 do
			S.step(c, 1 / 60, 100, 20, 0, 0.6, true)
		end
		assert(math.abs(c.back) < 0.05 and math.abs(c.lean) < 0.001)
	end)

	test("speed feel: pushing against a wall doesn't move the camera", function()
		local c = S.new()
		for _ = 1, 120 do
			S.step(c, 1 / 60, 0.5, 40, 0, 0, false)
		end
		assert(c.back < 0.3, c.back)
	end)

	test("speed wake: nothing at a town pace, small and few at any speed, something for every place", function()
		assert(S.wake(0) == 0 and S.wake(35) == 0 and S.wake(-20) == 0 and S.wake(60) > 0.1 and S.wake(200) == 1)
		for _, s in { "winter", "spring", "summer", "fall" } do
			for _, p in { false, "desert", "island", "snow" } do
				local w = S.wakeOf(s, p or nil)
				local rate = 0
				for _, k in w.bits do
					rate += k.rate
					assert(k.size <= 0.5 and #k.colours == 2, "big enough to hide the road")
				end
				assert(rate <= 50 and #w.dust == 2, `{rate} a second`)
				assert(#w.bits > 0 or p == "desert")
			end
		end
	end)

	test("speed wake: the two rolls mirror each other, stay off the road and turn the way they move", function()
		for a = 0, 6.2, 0.1 do
			local x, y, vx, vy = S.roll(a, 1)
			local x2, y2 = S.roll(a, -1)
			assert(math.abs(x + x2) < 1e-9 and y == y2 and y > 0.4 and x > 0)
			local nx, ny = S.roll(a + 1e-4, 1)
			assert((nx - x) * vx + (ny - y) * vy > 0, `backwards at {a}`)
		end
	end)
end
