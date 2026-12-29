--!nocheck
-- Lap races whose car the server sees late (server/LapPasses, server/LapRaces). A car is driven
-- round each track as an AI driver drives it, while its place and its device's reports reach the
-- server late, in hops or held up: every race must end with the time really driven and never be
-- called off or sent back. A car that cuts the track still is, and reports alone win nothing.

local LapCount = require("../src/shared/LapCount")
local LapRace = require("../src/shared/LapRace")
local TrackKit = require("../src/shared/TrackKit")
local LapPasses = require("../src/server/LapPasses")

local LAPS = 2

local function soon(t)
	return t + 0.1
end
-- When what's sent at t (s from GO) reaches the server.
local NETS = {
	good = soon,
	["3 s late"] = function(t)
		return t + 3
	end,
	["7 s late"] = function(t)
		return t + 7
	end,
	["held up 4 s"] = function(t)
		return if t > 8 and t < 12 then 12.1 else soon(t)
	end,
	["held up 6 s"] = function(t)
		return if t > 8 and t < 14 then 14.1 else soon(t)
	end,
	["2 s hops"] = function(t)
		return math.ceil(t / 2) * 2 + 0.1
	end,
	["held up again and again"] = function(t)
		return if t > 20 then math.ceil(t / 4) * 4 + 0.1 else soon(t)
	end,
	["only its place held up"] = function(t, kind)
		return if kind == "place" and t > 5 and t < 11 then 11.1 else soon(t)
	end,
	["its reports later than its place"] = function(t, kind)
		-- (Reports always come in the order they were sent.)
		return if kind == "pass" and t > 8 and t < 14 then 14.1 elseif t > 8 and t < 12 then 12.1 else soon(t)
	end,
}

return function(test)
	local OWN = LapRace.CUSTOM .. "LAPPS"
	LapRace.custom(OWN, { p = TrackKit.encode(TrackKit.sample()), stage = 1, name = "Oval" })

	-- Drives the race. o.cut = { from, to }: straight across from one place on the lap to another.
	-- o.lie(i, t): what the device reports instead (nil: the truth). o.parked: never moves.
	local function drive(id, pi, net, o)
		o = o or {}
		local track = LapRace.track(id)
		local plan = LapRace.plan(id, LAPS, { pi = pi, pace = 1, slot = LapRace.ME }, 1)
		local total = track.length * LAPS
		local run = LapPasses.new(track, LAPS, 100)
		local r = { sent = 0, plan = plan, run = run }
		local mail = {}
		local passed, wasX, wasZ = 0, nil, nil
		local sx, sz = track.at(-plan.back)
		LapPasses.step(run, sx, track.y, sz, 99.9) -- (on the grid)
		-- (d: along the race, moved on at the speed the plan has there; skip: put back or cut.)
		local d, cut = -plan.back, false
		for n = 0, math.ceil((plan.finish * 1.6 + 60) * 30) do
			local t = n / 30
			if not o.parked and t > 0 then
				local v = if d < total then LapRace.speedAt(plan, LapRace.timeAt(plan, math.max(d + plan.back, 0.5))) else 60
				d += math.max(v, 8) / 30
			end
			if o.cut and not cut and d > o.cut[1] then
				d, cut = o.cut[2], true
			end
			if d > total + 300 then
				d = total + 300
			end
			local x, z = track.at(d)
			if n % 2 == 0 then
				table.insert(mail, { net(t, "place"), "place", x, z })
			end
			-- (client/LapRun's watch.)
			while wasX and passed < #run.points do
				local c = run.points[passed + 1]
				local f = LapCount.crossed(wasX, wasZ, x, z, c, track.reach or LapCount.REACH)
				if not f and (passed + 1) % run.per ~= 0 then
					f = LapCount.near(wasX, wasZ, x, z, c, track.radius)
				end
				if not f then
					break
				end
				passed += 1
				if passed == #run.points then
					r.truth = t
				end
				if not o.silent then
					table.insert(mail, { net(t, "pass"), "pass", passed, 100 + t })
				end
			end
			wasX, wasZ = x, z
			if o.lie then
				local i, at = o.lie(t, run)
				if i then
					LapPasses.pass(run, i, 100 + at, 100 + t)
				end
			end
			local rest = {}
			for _, m in mail do
				if m[1] > t then
					table.insert(rest, m)
				elseif m[2] == "place" then
					sx, sz = m[3], m[4]
				elseif m[2] == "pass" then
					LapPasses.pass(run, m[3], m[4], 100 + t)
				else
					d, passed, wasX, wasZ = m[3], m[4], nil, nil -- put back
				end
			end
			mail = rest
			if n % 3 == 0 then
				local what, at = LapPasses.step(run, sx, track.y, sz, 100 + t)
				if what == "finish" or what == "gone" then
					r.what, r.secs, r.at = what, at and at - 100, t
					break
				elseif what == "cut" or what == "stuck" then
					r.sent += 1
					local c = LapCount.backSpot(run, LapRace.ME)
					LapPasses.sent(run, c.x, c.z, 100 + t)
					local lap = (run.next - 1) // run.per
					local _, s = track.nearest(c.x, c.z, c.y)
					if (run.next - 1) % run.per == 0 and s > track.length / 2 then
						s -= track.length
					end
					table.insert(mail, { t + (net(t, "back") - t), "back", lap * track.length + s, run.next - 1 })
				end
			end
		end
		return r
	end

	test("lap races: a car seen late or in hops finishes, in the time it really drove", function()
		for _, id in { "hub", "raceway", OWN } do
			for _, pi in { 40, 95 } do
				for name, net in NETS do
					local r = drive(id, pi, net)
					local at = `{id}, PI {pi}, {name}`
					assert(r.what == "finish", `{at}: {r.what} at {r.run.next - 1}/{#r.run.points}`)
					assert(r.sent == 0, `{at}: sent back {r.sent} times`)
					assert(math.abs(r.secs - r.truth) < 0.15, `{at}: timed {r.secs}, drove {r.truth}`)
					assert(r.run.bestLap and r.run.bestLap <= r.secs / LAPS + 0.2 and r.run.bestLap > r.run.track.minLap, `{at}: best lap {r.run.bestLap} of {r.secs}`)
				end
			end
		end
	end)

	test("lap races: with no reports only what the server sees counts, as before", function()
		for _, id in { "hub", "raceway", OWN } do
			local r = drive(id, 60, soon, { silent = true })
			assert(r.what == "finish" and r.sent == 0 and math.abs(r.secs - r.truth) < 0.25, `{id}: {r.what} {r.secs} {r.truth}`)
			assert(r.run.bestLap, "a best lap")
		end
	end)

	-- Straight across the infield where the lap doubles back: where from and to (studs round).
	local function shortcut(id)
		local track = LapRace.track(id)
		local L = track.length
		local cut, short = nil, math.huge
		for a = 0.1, 0.7, 0.02 do
			local x, z = track.at(a * L)
			local u, v = track.at(a * L + 500)
			local w = math.sqrt((x - u) ^ 2 + (z - v) ^ 2)
			if w < short then
				cut, short = { a * L, a * L + 500 }, w
			end
		end
		assert(short < LapCount.JUMP, `{id}: {short} across`)
		return cut
	end

	test("lap races: cutting the track is still sent back, once, however late the car's seen", function()
		for _, id in { "hub", "raceway" } do
			local cut = shortcut(id)
			for name, net in NETS do
				local r = drive(id, 60, net, { cut = cut })
				assert(r.sent == 1, `{id}, {name}: sent back {r.sent} times, {r.what}`)
				assert(r.what == "finish" and r.secs > r.plan.finish, `{id}, {name}: {r.what} in {r.secs}`)
			end
		end
	end)

	test("lap races: reports of corners never driven win nothing", function()
		-- The device reports every checkpoint as fast as it's let to; the car cuts across, or never moves.
		for _, o in { { cut = shortcut("hub") }, { parked = true } } do
			o.silent = true
			o.lie = function(t, run)
				local i = (run.passes and run.passes.i or 0) + 1
				return if i <= #run.points then i else nil, t
			end
			local r = drive("hub", 60, soon, o)
			if o.parked then
				assert(r.what == nil, `parked: {r.what}`)
			else
				assert(r.sent >= 1, `sent back {r.sent}: {r.what}`)
			end
		end
	end)
end
