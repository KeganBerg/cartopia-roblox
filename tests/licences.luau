--!nocheck
-- Tests for the racing licences (shared/Licences, Kegan's pick 2026-12-15): which chapters they
-- open, who keeps them, par times that follow the car, and the server's judging of a run.

local L = require("../src/shared/Licences")
local R = require("../src/shared/Raceway")
local data = require("../src/shared/Game/data")

local function save(passed, raced)
	local campaign = {}
	for _, ci in raced or {} do
		campaign[data.campaignRaceId(data.CAMPAIGN[ci + 1], 0)] = 1
	end
	return { stats = { licence = passed }, campaign = campaign }
end

-- Drives a run along the lap's middle (lateral `side`) from s0 at `speed`, 10 looks a second,
-- `slip` degrees of slide inside [d0, d1]; stops (speed 0) once past `stopAt` if given.
local function drive(run, s0, s1, speed, opts)
	opts = opts or {}
	local t, s = 0, s0
	while s <= s1 + 200 do
		local x, z, dx, dz = R.at(s)
		local side = opts.side or 0
		x, z = x - dz * side, z + dx * side
		local slip = if opts.drift and s >= opts.drift[1] and s <= opts.drift[2] then opts.slip or 20 else 0
		local v = speed
		if opts.stopAt and s >= opts.stopAt then
			v = 0
		end
		local res = L.step(run, x, z, v, slip, t)
		if res then
			return res
		end
		if v == 0 then
			t += 0.1
			if t > 400 then
				return nil
			end
		else
			s += speed * 0.1
			t += 0.1
		end
	end
	return nil
end

return function(test)
	test("licences: six, one for each chapter after the first", function()
		assert(#L.LIST == 6, "six licences")
		assert(L.forChapter(0) == nil, "chapter 1 needs none")
		for ci = 1, #data.CAMPAIGN - 1 do
			local lic, n = L.forChapter(ci)
			assert(lic and n == ci, `chapter {ci + 1}`)
		end
	end)

	test("licences: held once passed or its chapter raced; taken in order", function()
		assert(L.has(save(0), data, 0), "none needed")
		assert(not L.has(save(0), data, 1), "rookie not held")
		assert(L.has(save(2), data, 1) and L.has(save(2), data, 2) and not L.has(save(2), data, 3), "passed 2")
		-- Raced chapter 5 (ci 4) before licences: licences 1-4 kept.
		local old = save(0, { 4 })
		assert(L.has(old, data, 4) and L.has(old, data, 1) and not L.has(old, data, 5), "grandfathered")
		assert(L.canTake(save(0), data, 1) and not L.canTake(save(0), data, 2), "in order")
		assert(L.chapterOk(save(0), data, 0) and not L.chapterOk(save(0), data, 1), "chapter gate")
	end)

	test("licences: par follows the car, a starter car gets more time", function()
		local lap = L.LIST[5].test
		local slow, fast = L.par(lap, 30), L.par(lap, 110)
		assert(slow > fast, `par {slow} vs {fast}`)
		assert(fast > 30 and slow < 90, `par range {fast}-{slow}`)
	end)

	test("licences: a clean lap passes, going off the track fails", function()
		local run = L.newRun(1, 50, 0)
		local res = drive(run, -20, R.LENGTH, 60)
		assert(res and res.pass, `clean lap: {res and res.why}`)
		run = L.newRun(1, 50, 0)
		res = drive(run, -20, R.LENGTH, 60, { side = 40 })
		assert(res and not res.pass and res.why == "Off the track", `off: {res and res.why}`)
	end)

	test("licences: too slow fails a par lap", function()
		local run = L.newRun(5, 60, 0)
		local res = drive(run, -20, R.LENGTH, 30)
		assert(res and not res.pass and res.why == "Slower than par", `slow: {res and res.why}`)
		run = L.newRun(5, 60, 0)
		res = drive(run, -20, R.LENGTH, 110)
		assert(res and res.pass, `fast: {res and res.why}`)
	end)

	test("licences: the brake test wants full speed then a stop in the box", function()
		local b = L.LIST[2].test.box
		local top = L.newRun(2, 60, 0).top
		local run = L.newRun(2, 60, 0)
		local res = drive(run, -20, 600, top, { stopAt = (b[1] + b[2]) / 2 })
		assert(res and res.pass, `stopped in the box: {res and res.why}`)
		run = L.newRun(2, 60, 0)
		res = drive(run, -20, 600, top)
		assert(res and not res.pass and res.why == "You overshot the box", `overshot: {res and res.why}`)
		run = L.newRun(2, 60, 0)
		res = drive(run, -20, 600, top * 0.5, { stopAt = (b[1] + b[2]) / 2 })
		assert(res and not res.pass and res.why == "Too slow before braking", `slow: {res and res.why}`)
	end)

	test("licences: the hairpin drift needs the slide", function()
		local t = L.LIST[4].test
		local run = L.newRun(4, 60, 0)
		local res = drive(run, t.from - 20, t.to, 60, { drift = t.drift, slip = 25 })
		assert(res and res.pass, `drifted: {res and res.why}`)
		run = L.newRun(4, 60, 0)
		res = drive(run, t.from - 20, t.to, 60)
		assert(res and not res.pass and string.find(res.why, "Drift"), `no drift: {res and res.why}`)
	end)

	test("licences: the champion lap ends stopped in the box past the line", function()
		local t = L.LIST[6].test
		local run = L.newRun(6, 90, 0)
		local res = drive(run, -20, R.LENGTH + 150, 120, { stopAt = (t.box[1] + t.box[2]) / 2 })
		assert(res and res.pass, `champion: {res and res.why}`)
	end)

	test("licences: wrong way and cutting fail", function()
		local run = L.newRun(1, 50, 0)
		local x, z = R.at(-20)
		assert(L.step(run, x, z, 0, 0, 0) == nil)
		x, z = R.at(5)
		assert(L.step(run, x, z, 40, 0, 0.1) == nil, "started")
		x, z = R.at(-60)
		local res = L.step(run, x, z, 40, 0, 0.2)
		assert(res and res.why == "Wrong way!", `wrong way: {res and res.why}`)
	end)
end
