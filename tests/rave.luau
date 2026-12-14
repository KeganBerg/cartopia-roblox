--!nocheck
-- Tests for Rave Mode's timing (shared/RaveTime, and the converted game/techno.ts) and the town
-- weather schedule (game/weather.ts) the client modules draw.

local Js = require("../src/shared/Game/__js")
local G = "../src/shared/Game/"

local NOW = 1760000000000
Js.setClock(function()
	return NOW
end)

local function near(a, b, eps)
	assert(math.abs(a - b) <= (eps or 1e-9), `{a} ~= {b}`)
end

return function(test)
	local RaveTime = require("../src/shared/RaveTime")
	local techno = require(G .. "techno")
	local clock = require(G .. "clock")
	local weather = require(G .. "weather")

	test("techno: our own track's tempo and build-up, as on the web", function()
		assert(techno.TECHNO_BPM == 150, `bpm {techno.TECHNO_BPM}`)
		near(techno.SIXTEENTH_MS, 100)
		assert(techno.BUILD_MS == 10000)
		assert(techno.CYCLE_BARS == 24)
		assert(techno.WEEKLY.day == 5 and techno.WEEKLY.hour == 22 and techno.WEEKLY.minutes == 1)
	end)

	test("techno: the beat kicks on the drop and flashes, builds up before it", function()
		local drop = NOW + 10000
		local b = techno.technoBeat(drop, drop)
		assert(b.n == 0 and b.beat == 0 and b.bar == 0 and b.section == "drop")
		near(b.kick, 1)
		near(b.drop, 1)
		local before = techno.technoBeat(drop - 5000, drop)
		near(before.build, 0.5)
		assert(before.kick == 0, "no kick in the build-up")
		-- The breakdown (bars 20-23 of each cycle) has no kick.
		local brk = techno.technoBeat(drop + 21 * techno.BAR_MS, drop)
		assert(brk.section == "break" and brk.kick == 0)
		assert(techno.technoBeat(drop + 400, drop).side == -1)
	end)

	test("techno: starting a rave pulls the town clock into the night, and back after", function()
		local day = clock.dayPhase(NOW)
		techno.startEvent("techno", { from = NOW, ["until"] = NOW + RaveTime.BUTTON_MS })
		assert(techno.technoOn(NOW))
		near(techno.technoToDrop(NOW), 10000)
		NOW += 6000
		near(clock.dayPhase(NOW), 0.5, 1e-6)
		NOW += RaveTime.BUTTON_MS
		assert(not techno.technoOn(NOW))
		techno.stopEvent("techno")
		NOW += 7000
		near(clock.dayPhase(NOW), clock.naturalPhase(NOW), 1e-9)
		assert(day == day)
	end)

	test("rave button: 68.2 seconds from the press, a second press changes nothing", function()
		local w = RaveTime.press(1000, nil, 10000)
		assert(w.from == 1000 and w.drop == 11000 and w.to == 69200)
		local again = RaveTime.press(30000, w, 10000)
		assert(again == w, "a press while on keeps the rave")
		local later = RaveTime.press(70000, w, 10000)
		assert(later.from == 70000, "a press after it ended starts a new one")
	end)

	test("weekly rave: Friday 10 pm local, a minute, with the ten seconds before", function()
		-- A UTC calendar for the test (the client uses the device's own).
		local function date(s)
			return os.date("!*t", s)
		end
		local function time(t)
			-- os.time reads local time; turn the UTC fields into epoch seconds by hand.
			local days = 0
			local y, m, d = t.year, t.month, t.day
			if m <= 2 then
				y -= 1
				m += 12
			end
			days = 365 * y + y // 4 - y // 100 + y // 400 + (153 * (m - 3) + 2) // 5 + d - 719469
			return days * 86400 + t.hour * 3600 + t.min * 60 + t.sec
		end
		-- 2026-10-16 is a Friday.
		local drop = time({ year = 2026, month = 10, day = 16, hour = 22, min = 0, sec = 0 }) * 1000
		assert(os.date("!*t", drop // 1000).wday == 6, "a Friday")
		local w = RaveTime.weekly(drop + 30000, techno.WEEKLY, 10000, date, time)
		assert(w and w.drop == drop and w.from == drop - 10000 and w.to == drop + 60000)
		assert(RaveTime.weekly(drop - 5000, techno.WEEKLY, 10000, date, time), "on through the build-up")
		assert(RaveTime.weekly(drop - 20000, techno.WEEKLY, 10000, date, time) == nil)
		assert(RaveTime.weekly(drop + 61000, techno.WEEKLY, 10000, date, time) == nil)
		assert(RaveTime.weekly(drop - 86400000, techno.WEEKLY, 10000, date, time) == nil, "not on Thursday")
	end)

	test("weather: the schedule rolls every kind the town shows, and the feel adds up", function()
		local seen = {}
		local t = NOW
		for _ = 1, 20000 do
			seen[weather.spellKind(math.floor(t / weather.SPELL_MS), "spring")] = true
			t += weather.SPELL_MS
		end
		for _, k in { "clear", "rain", "storm", "drizzle", "fog", "clearing", "mist" } do
			assert(seen[k], `spring never rolled {k}`)
		end
		local w = weather.weatherNow(NOW)
		local sum = 0
		for _, k in weather.WEATHER_KINDS do
			sum += w.mix[k]
		end
		near(sum, 1, 1e-6)
		weather.setCalmSky(true)
		local calm = weather.weatherNow(NOW + 20 * 60 * 1000)
		assert(calm.mix.clear > 0.99 and calm.rain == 0, "the tutorial's sky is clear")
		weather.setCalmSky(false)
	end)

	test("rave lights: the beat grid lands on the recording's kicks", function()
		-- Kick onsets in audio/rave/drop-loop.mp3, seconds after the loop starts (= the drop), read
		-- off its low-end energy: the first two, the last one before the break, then the break.
		local drop = NOW + 5000
		local function beatAt(audioS)
			return techno.technoBeat(drop + audioS * 1000 - RaveTime.FIRST_BEAT_MS, drop)
		end
		for _, loop in { 0, 38.4, 384 } do
			for _, kickS in { 0.3, 0.7, 31.9 } do
				local b = beatAt(loop + kickS + 0.01)
				assert(b.kick > 0.9, `kick swell at {loop + kickS}: {b.kick}`)
				local before = beatAt(loop + kickS - 0.05)
				assert(before.kick < 0.75, `no fresh kick just before {loop + kickS}: {before.kick}`)
			end
			-- The recording's 4-bar break (no kick from 32.3 s to the loop's end) is techno's.
			for _, quiet in { 32.5, 35, 38.2 } do
				local b = beatAt(loop + quiet)
				assert(b.section == "break" and b.kick == 0, `break at {loop + quiet}: {b.section} {b.kick}`)
			end
		end
		-- The drop flash peaks on the first kick, not 0.3 s before it.
		assert(beatAt(0.3).drop > 0.99, "drop flash on the first kick")
		near(RaveTime.FIRST_BEAT_MS + 24 * techno.BAR_MS, 300 + 38400, 1e-6)
	end)

	test("rave lights: follow the playing sound and change colour smoothly on the beat", function()
		near(RaveTime.drift(10.05, 10), 0.05, 1e-9)
		near(RaveTime.drift(0.52, 38.88, 38.4), 0.04, 1e-9) -- just after the loop wrapped
		near(RaveTime.drift(38.86, 0.52, 38.4), -0.06, 1e-9) -- just before
		near(RaveTime.slide(0), 0)
		near(RaveTime.slide(90), 1)
		near(RaveTime.slide(500), 1)
		near(RaveTime.slide(45), 0.5)
		-- On the beat it's still the last beat's colour, then it slides 67 degrees in 90 ms.
		near(RaveTime.hue(3, 0), 134)
		near(RaveTime.hue(3, 200), 201)
		local last = RaveTime.hue(3, 0)
		for ms = 10, 90, 10 do
			local h = RaveTime.hue(3, ms)
			assert(h >= last and h - last < 20, `smooth at {ms} ms: {last} -> {h}`)
			last = h
		end
		assert(RaveTime.hue(-5, 0) >= 0 and RaveTime.hue(-5, 0) < 360, "before the drop too")
	end)

	test("rave music: small drift is left alone, a sound is never moved twice in a row", function()
		-- 80 ms of drift used to move the sound every frame (the music cut in and out).
		assert(not RaveTime.needsSeek(0.08, math.huge), "small drift stays")
		assert(not RaveTime.needsSeek(0.3, math.huge), "a short hitch stays")
		assert(RaveTime.needsSeek(1.2, math.huge), "a slow load or real hitch is fixed")
		assert(not RaveTime.needsSeek(1.2, 0.05), "not again before the last move has settled")
		assert(RaveTime.needsSeek(1.2, RaveTime.SEEK_REST), "but again once it has")
	end)
end
