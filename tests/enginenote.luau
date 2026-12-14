--!nocheck
-- Tests for shared/EngineNote (the gearbox behind a car's sound) and shared/EngineSounds (the real
-- engine recordings it plays: client/EngineSound).

local EngineNote = require("../src/shared/EngineNote")
local EngineSounds = require("../src/shared/EngineSounds")
local CarFeel = require("../src/shared/CarFeel")

-- Full throttle from a standstill to the top speed: the gears it went through, the revs before
-- and after each shift, the highest revs, and how long it took.
local function pull(class: string, pi: number)
	local p = EngineNote.PROFILES[class]
	local tune = CarFeel.tune(pi)
	local car = CarFeel.new()
	local s = EngineNote.new(p)
	local dt = 1 / 60
	local shifts, peak, t = {}, 0, 0
	local last = s.rpm
	for _ = 1, 60 * 40 do
		car = CarFeel.step(car, dt, 1, 0, false, tune)
		local before = s.rpm
		s = EngineNote.step(s, p, dt, car.speed, tune.top, 1)
		t += dt
		if s.shifted then
			table.insert(shifts, { gear = s.gear, at = before, t = t })
		end
		peak = math.max(peak, s.rpm)
		last = s.rpm
		if car.speed >= tune.top - 0.5 and s.shifting == 0 then
			break
		end
	end
	return { p = p, shifts = shifts, peak = peak, gear = s.gear, last = last, s = s }
end

return function(test)
	test("engine: full throttle runs up through every gear, shifting near the redline, never past it", function()
		for _, class in { "compact", "muscle", "sport", "super", "offroad" } do
			local r = pull(class, if class == "super" then 120 else 70)
			assert(#r.shifts >= r.p.gears - 2, `{class}: {#r.shifts} shifts for {r.p.gears} gears`)
			assert(r.peak <= r.p.red + 1, `{class}: revs {r.peak} past red {r.p.red}`)
			for _, sh in r.shifts do
				assert(sh.at > r.p.shift * 0.85, `{class}: shifted into {sh.gear} at only {math.floor(sh.at)} rpm`)
			end
		end
	end)

	test("engine: revs drop after each shift", function()
		for _, class in { "compact", "sport", "super" } do
			local p = EngineNote.PROFILES[class]
			local tune = CarFeel.tune(80)
			local car, s = CarFeel.new(), EngineNote.new(p)
			local shifts, dropped = 0, 0
			local peak, low = nil, nil
			for _ = 1, 60 * 20 do
				car = CarFeel.step(car, 1 / 60, 1, 0, false, tune)
				local before = s.rpm
				s = EngineNote.step(s, p, 1 / 60, car.speed, tune.top, 1)
				if s.shifted then
					shifts += 1
					peak, low = before, s.rpm
				elseif peak and s.shifting > 0 then
					low = math.min(low, s.rpm)
				elseif peak then
					if low < peak * 0.88 then
						dropped += 1
					end
					peak = nil
				end
			end
			assert(shifts >= 2 and dropped == shifts, `{class}: revs dropped on {dropped} of {shifts} shifts`)
		end
	end)

	test("engine: every gear lasts long enough to hear (a quarter second or more)", function()
		for _, class in { "compact", "muscle", "sport", "super", "offroad" } do
			local r = pull(class, 120)
			for i = 2, #r.shifts do
				local gap = r.shifts[i].t - r.shifts[i - 1].t
				assert(gap >= 0.25, `{class}: gear {r.shifts[i - 1].gear} lasted {gap} s`)
			end
		end
	end)

	test("engine: a starter car takes longer through the gears than a supercar", function()
		local function firstTwo(class, pi)
			local r = pull(class, pi)
			return r.shifts[2] and r.shifts[2].t or math.huge
		end
		assert(firstTwo("compact", 30) > firstTwo("super", 120), "slow car shifts later")
	end)

	test("engine: idles when stopped, electric cars never shift", function()
		local p = EngineNote.PROFILES.compact
		local s = EngineNote.new(p)
		for _ = 1, 120 do
			s = EngineNote.step(s, p, 1 / 60, 0, 70, 0)
		end
		assert(math.abs(s.rpm - p.idle) < 50, `idle {s.rpm}`)
		local e = pull("electric", 80)
		assert(#e.shifts == 0, "electric shifts")
		assert(EngineNote.profileOf("compact", "ev").electric, "ev body is electric")
	end)

	test("engine sounds: every recording at a soft, playable volume", function()
		local function check(clip, target, what)
			assert(type(clip.id) == "number" and clip.id > 0, `{what} id`)
			local g = EngineSounds.gain(clip, target)
			assert(g > 0 and g <= 10, `{what} gain {g}`)
			assert(target <= -36, `{what} stays soft ({target})`)
		end
		for name, e in EngineSounds.ENGINES do
			assert(#e.ladder >= 1, name)
			for i, clip in e.ladder do
				check(clip, e.target, `{name} {clip.name}`)
				if i > 1 then
					assert(clip.rpm > e.ladder[i - 1].rpm, `{name} ladder climbs`)
				end
			end
		end
		for _, k in { "ROLL", "GRAVEL", "WIND", "SKID", "SHIFT" } do
			check(EngineSounds[k], EngineSounds[k].target, k)
		end
	end)

	test("engine sounds: the two loops either side of the revs play", function()
		local ladder = EngineSounds.ENGINES.offroad.ladder
		local a, b, t = EngineSounds.rungs(ladder, 2500)
		assert(ladder[a].rpm == 2000 and ladder[b].rpm == 3000 and math.abs(t - 0.5) < 1e-6, "2500 between 2000 and 3000")
		local a1, _, t1 = EngineSounds.rungs(ladder, 500)
		assert(a1 == 1 and t1 == 0, "under the ladder: the lowest")
		local _, b2, t2 = EngineSounds.rungs(ladder, 9000)
		assert(b2 == #ladder and t2 == 1, "over it: the highest")
		assert(EngineSounds.pitch(1500, 1500) == 1, "own rpm, own pitch")
		assert(EngineSounds.pitch(100000, 1500) == EngineSounds.PITCH_MAX, "pitch held")
	end)
end
