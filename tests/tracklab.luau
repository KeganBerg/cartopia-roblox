--!nocheck
-- Build-your-own tracks on the server (server/TrackLab): the store, slots, stages and lap timing.
local TrackKit = require("../src/shared/TrackKit")
local Server = require("../src/server/TrackLab")

local function fresh(failRead: boolean?)
	local mem = {}
	local clock = 0
	local s = Server.new({
		now = function()
			clock += 1
			return clock
		end,
		read = function(key)
			if failRead then
				return false
			end
			return mem[key]
		end,
		update = function(key, fn)
			local v = fn(mem[key])
			if v ~= nil then
				mem[key] = v
			end
			return true
		end,
	})
	return s, mem
end

-- Drives the test lap at `speed` studs a second from the grid: returns what step said, in order.
local function drive(s, id, laps, speed, skipFrom, skipTo)
	local line = s.tests[id].line
	local out = {}
	local t = 0
	local dt = 0.1
	local start = -12
	local dist = start
	while dist < line.length * laps + 20 do
		local d = dist
		if skipFrom and d % line.length > skipFrom and d % line.length < skipTo then
			-- (A cut: straight across, far off the road.)
			d = skipTo
			dist = math.floor(dist / line.length) * line.length + skipTo
		end
		local x, y, z = TrackKit.at(line, d)
		local what, ms = s:step(id, x, y, z, t)
		if what then
			table.insert(out, { what, ms })
		end
		t += dt
		dist += speed * dt
	end
	return out
end

return function(test)
	test("tracklab: a failed load never saves over the record", function()
		local s, mem = fresh(true)
		assert(s:load(7) == false)
		local rec, why = s:save(7, 1, TrackKit.encode(TrackKit.sample()), 1, 1, "raceway")
		assert(rec == nil and why == "store", tostring(why))
		assert(next(mem) == nil, "nothing written")
	end)

	test("tracklab: save, rename, bin, slot limit", function()
		local s, mem = fresh()
		assert(s:load(7))
		local p = TrackKit.encode(TrackKit.sample())
		local rec = assert(s:save(7, 1, p, 3, 4, "snow"))
		assert(rec.slots[1].p == p and rec.slots[1].th == "snow" and not rec.slots[1].ok)
		assert(mem.u_7.slots[1].a == 3)
		local _, why = s:save(7, 4, p, 1, 1, "raceway")
		assert(why == "slot", "4th slot needs the extra slots")
		_, why = s:save(7, 2, p, 99, 1, "raceway")
		assert(why == "name")
		_, why = s:save(7, 2, p, 1, 1, "lava")
		assert(why == "theme")
		_, why = s:save(7, 2, "zzzz", 1, 1, "raceway")
		assert(why == "pieces")
		rec = assert(s:bin(7, 1))
		assert(rec.slots[1] == nil)
		-- A record from the store is cleaned: junk slots dropped.
		local clean = Server.clean({ extra = true, slots = { { p = p, a = 2, b = 2, th = "neon", ok = true, best = 41000 }, "junk", { p = "S000S000" } } })
		assert(clean.extra and clean.slots[1].ok and clean.slots[1].best == 41000)
		assert(clean.slots[2] == nil and clean.slots[3] == nil, "two starts on one square isn't a track")
		assert(Server.slotCount(clean) == TrackKit.SLOTS + TrackKit.EXTRA_SLOTS)
	end)

	test("tracklab: stages are one per player", function()
		local s = fresh()
		local seen = {}
		for id = 1, TrackKit.STAGES do
			local i = s:stage(id)
			assert(i and not seen[i])
			seen[i] = true
		end
		assert(s:stage(999) == nil, "all taken")
		s:freeStage(3)
		assert(s:stage(999) ~= nil, "a freed stage is given out again")
		assert(s:stage(1) == s:stage(1), "same stage kept")
	end)

	test("tracklab: a clean lap is timed and marks the slot", function()
		local s, mem = fresh()
		s:load(7)
		local p = TrackKit.encode(TrackKit.sample())
		s:save(7, 1, p, 1, 1, "raceway")
		local go = assert(s:test(7, 1))
		assert(go.grid and go.stage)
		local line = s.tests[7].line
		local speed = 60
		local out = drive(s, 7, 2, speed)
		assert(out[1][1] == "line", `first the line, got {out[1] and out[1][1]}`)
		assert(out[2][1] == "lap", "then a lap")
		local want = line.length / speed * 1000
		assert(math.abs(out[2][2] - want) < 250, `lap {out[2][2]} vs {want}`)
		assert(mem.u_7.slots[1].ok == true and mem.u_7.slots[1].best == out[2][2])
		-- Changing the pieces takes the clean lap away again.
		s:stop(7)
		local pieces = TrackKit.sample()
		table.insert(pieces, { k = "trees", x = 0, z = 0, r = 0 })
		s:save(7, 1, TrackKit.encode(pieces), 1, 1, "raceway")
		assert(mem.u_7.slots[1].ok == false and mem.u_7.slots[1].best == nil)
	end)

	test("tracklab: cutting the lap or driving too fast doesn't count", function()
		local s, mem = fresh()
		s:load(7)
		s:save(7, 1, TrackKit.encode(TrackKit.sample()), 1, 1, "raceway")
		s:test(7, 1)
		local line = s.tests[7].line
		local out = drive(s, 7, 2, 60, line.length * 0.3, line.length * 0.7)
		for _, o in out do
			assert(o[1] ~= "lap", "a cut lap isn't a lap")
		end
		assert(not mem.u_7.slots[1].ok)
		s:stop(7)
		s:test(7, 1)
		out = drive(s, 7, 2, TrackKit.FASTEST * 1.5)
		for _, o in out do
			assert(o[1] ~= "lap", "quicker than any car")
		end
	end)

	test("tracklab: open tracks can't be driven", function()
		local s = fresh()
		s:load(7)
		local pieces = TrackKit.sample()
		table.remove(pieces, 3)
		s:save(7, 1, TrackKit.encode(pieces), 1, 1, "raceway")
		local go, why = s:test(7, 1)
		assert(go == nil and why == "open", tostring(why))
	end)
	test("tracklab: no Hub Circuit tree grows in the Lab or its forecourt", function()
		local HC = require("../src/shared/HubCircuit")
		local Lab = require("../src/shared/TrackLab")
		for _, t in HC.trees() do
			assert(not Lab.inside(t[1], t[2], 6), `tree at {t[1]}, {t[2]}`)
		end
	end)
end
