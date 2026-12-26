-- shared/SkiFeel: a bot skis every run (shared/SnowRuns) gate to gate, over the kickers.
return function(test)
	local Snow = require("../src/shared/Snowcrest")
	local Runs = require("../src/shared/SnowRuns")
	local Races = require("../src/shared/SkiRaces")
	local Feel = require("../src/shared/SkiFeel")

	local function ground(x, z)
		local u, v = Snow.frame(x, z)
		return Snow.sample(x, z).h + Runs.kicker(u, v)
	end

	-- tuck: tucks whenever it can. Returns its time, gates missed, the most air, the hardest landing, the top speed.
	local function run(key, tuck, board)
		local x, y, z, dx, dz = Races.start(key)
		local s = Feel.new(x, y, z, math.atan2(-dx, -dz))
		local marks = Races.marks(key)
		local nextI, missed, t, air, hard, top = 1, 0, 0, 0, 0, 0
		local dt = 1 / 30
		local len = Runs.line(key).len
		while t < 260 do
			local u, v = Snow.frame(s.x, s.z)
			local _, _, _, at = Runs.near(u, v)
			local m = marks[nextI]
			-- Aim: along the run a second ahead, eased over to the next gate as it nears.
			local ahead = math.clamp(s.speed * 0.75, 14, 45)
			local au, av = Runs.at(key, math.min(len, at + ahead))
			local along = (m.u - u) * m.du + (m.v - v) * m.dv
			if nextI < #marks and along < 60 then
				local w = math.clamp((60 - along) / 35, 0, 1)
				au, av = au + (m.u + m.du * 4 - au) * w, av + (m.v + m.dv * 4 - av) * w
			end
			local ax, az = Snow.toWorld(au, av)
			local want = math.atan2(-(ax - s.x), -(az - s.z))
			local d = (want - s.yaw + math.pi) % (2 * math.pi) - math.pi
			local steer = math.clamp(-d * 3, -1, 1)
			local off = Runs.near(u, v) or 50
			local px, pz = s.x, s.z
			Feel.step(s, { steer = steer, tuck = tuck and math.abs(d) < 0.3, brake = math.abs(d) > 0.45 and s.speed > 28, jump = false, push = true }, dt, ground, off, board)
			t += dt
			if s.air then
				air = math.max(air, s.airTime)
			end
			hard = math.max(hard, s.landed)
			top = math.max(top, s.speed)
			local pu, pv = Snow.frame(px, pz)
			local nu, nv = Snow.frame(s.x, s.z)
			local a0 = (pu - m.u) * m.du + (pv - m.v) * m.dv
			local a1 = (nu - m.u) * m.du + (nv - m.v) * m.dv
			local across = -(nu - m.u) * m.dv + (nv - m.v) * m.du
			if a0 < 0 and a1 >= 0 and math.abs(across) < Races.WIDE then
				if math.abs(across) > m.half then
					missed += 1
				end
				nextI += 1
				if nextI > #marks then
					return t, missed, air, hard, top
				end
			end
		end
		error(`{key}: stuck before gate {nextI} at {math.round(s.x)},{math.round(s.z)}, {s.speed} studs a second`)
	end

	test("skifeel: Gold is there for a clean, tucked run, and out of reach of one that never tucks", function()
		for _, r in Runs.LIST do
			for _, board in { false, true } do
				local t, missed, air, hard, top = run(r.key, true, board)
				print(string.format("    %s %s: %.1f s (gold %d), %d gates missed, %.1f s of air, landing %.0f, top %.0f", r.key, if board then "board" else "skis", t, r.gold, missed, air, hard, top))
				assert(missed == 0, `{r.key}: the bot missed {missed} gates`)
				assert(t < r.gold * 0.97 and t > r.gold * 0.62, `{r.key}: a perfect run takes {t} s for a gold of {r.gold}`)
				assert(hard < Feel.SLAM, `{r.key}: a clean run lands at {hard}`)
				if r.jumps then
					assert(air > 0.6, `{r.key}'s kickers only give {air} s of air`)
				end
			end
			local t0 = run(r.key, true)
			local slow = run(r.key, false)
			print(string.format("    %s standing: %.1f s", r.key, slow))
			assert(slow <= r.bronze and slow > t0 * 1.08, `{r.key}: just skiing down takes {slow} s, past bronze`)
		end
	end)

	test("skifeel: you can stop with the snowplough, push along the flat and hop", function()
		local flat = function()
			return 0
		end
		local s = Feel.new(0, 0, 0, 0)
		local go = { steer = 0, tuck = false, brake = false, jump = false, push = true }
		for _ = 1, 120 do
			Feel.step(s, go, 1 / 60, flat, 0)
		end
		assert(s.speed > 8 and s.speed < 16, `pushes along at {s.speed}`)
		go.push, go.brake = false, true
		for _ = 1, 90 do
			Feel.step(s, go, 1 / 60, flat, 0)
		end
		assert(s.speed == 0)
		go.brake, go.jump = false, true
		Feel.step(s, go, 1 / 60, flat, 0)
		go.jump = false
		assert(s.air)
		local high = 0
		for _ = 1, 90 do
			Feel.step(s, go, 1 / 60, flat, 0)
			high = math.max(high, s.y)
		end
		assert(high > 3 and high < 6 and not s.air and s.y == 0, `hops {high}`)
	end)
end
