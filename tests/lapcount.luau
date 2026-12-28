--!nocheck
-- Counting laps in a race (shared/LapCount, server/LapRaces): every way round a track finishes, the
-- finish is the line itself, a real cut is sent back, and no lap clock starts after a race.

local LapCount = require("../src/shared/LapCount")
local LapRace = require("../src/shared/LapRace")
local TrackKit = require("../src/shared/TrackKit")
local Laps = require("../src/server/Raceway")
local HubRace = require("../src/server/HubRace")
local Ev = require("../src/shared/HubEvents")
local HC = require("../src/shared/HubCircuit")
local R = require("../src/shared/Raceway")

return function(test)
	local OWN = LapRace.CUSTOM .. "LAPCT"
	LapRace.custom(OWN, { p = TrackKit.encode(TrackKit.sample()), stage = 1, name = "Oval" })

	-- Drives `laps` laps from the grid, `lane(s)` studs off the middle at s, at `speed`, looked at
	-- ten times a second. Returns how it ended, when, where along the lap, and everything sent.
	local function drive(id, laps, lane, speed)
		local track = LapRace.track(id)
		local run = LapCount.new(track, laps, 100)
		local s, t = -LapRace.back(track, LapRace.ME), 100
		local seen = {}
		while s < track.length * laps + 200 do
			local x, z, dx, dz = track.at(s)
			local o = lane(s)
			local what, at = LapCount.step(run, x - dz * o, track.y, z + dx * o, t)
			if what then
				table.insert(seen, what)
			end
			if what == "finish" or what == "gone" or what == "cut" then
				return what, at, s, run, seen
			end
			s += speed * 0.1
			t += 0.1
		end
		return nil, nil, s, run, seen
	end

	test("lapcount: every lane round every track finishes, at the line, slow or fast", function()
		for _, id in { "hub", "raceway", OWN } do
			local track = LapRace.track(id)
			local lanes = if id == OWN then { 0, 15, -15 } else { 0, 18, -18, 40, -40, 50, -50 }
			for _, o in lanes do
				for _, speed in { 35, 90, 170 } do
					for _, laps in { 1, 3 } do
						local what, at, s, run = drive(id, laps, function()
							return o
						end, speed)
						assert(what == "finish", `{id} lane {o} at {speed}, {laps} laps: {what} at cp {run.next}/{#run.points}`)
						local past = s - track.length * laps
						assert(past >= -1 and past <= speed * 0.1 + 1, `{id} lane {o}: finished {past} studs past the line`)
						assert(run.bestLap and run.bestLap <= at - 100, "a best lap")
					end
				end
			end
		end
	end)

	test("lapcount: sliding out into the gravel at one corner doesn't lose the race", function()
		local what = drive("hub", 3, function(s)
			return if s > 1400 and s < 1700 then 45 else 0
		end, 90)
		assert(what == "finish", `gravel: {what}`)
	end)

	test("lapcount: a cut across is sent back, and the race finishes from there", function()
		local track = LapRace.track("hub")
		local run = LapCount.new(track, 1, 0)
		local s, t, sent = -50, 0, 0
		local jumped = false
		local finished = false
		while t < 400 do
			if not jumped and s > 800 then
				s, jumped = 1400, true -- straight across to further on
			end
			local x, z = track.at(s)
			local what = LapCount.step(run, x, track.y, z, t)
			if what == "cut" then
				sent += 1
				local c = LapCount.backSpot(run, LapRace.ME)
				LapCount.sent(run, c.x, c.z, t)
				local _, cs = track.nearest(c.x, c.z)
				s = cs
				assert(s < 820 and s > 600, `back to {s}`)
			elseif what == "finish" then
				finished = true
				break
			end
			s += 8
			t += 0.1
		end
		assert(sent == 1 and finished, `sent back {sent}, finished {finished}`)
		-- Cut before the first checkpoint: back to the grid slot.
		local fresh = LapCount.new(track, 1, 0)
		local g = track.grid[LapRace.ME]
		assert(LapCount.backSpot(fresh, LapRace.ME) == g, "the grid slot")
	end)

	test("lapcount: driving the wrong way counts nothing and warping away ends it", function()
		local track = LapRace.track("raceway")
		local run = LapCount.new(track, 1, 0)
		for k = 0, 60 do
			local x, z = track.at(-40 - k * 9)
			local what = LapCount.step(run, x, track.y, z, k * 0.1)
			assert(what == nil, `backwards: {what}`)
		end
		assert(run.next == 1)
		assert(LapCount.step(run, 0, 0, 5000, 7) == "gone", "gone")
	end)

	test("lapcount: the quickest real lap is never thrown out", function()
		-- (The plan is a perfect run on the racing line in a car past any in the game: 10% is plenty.)
		for _, id in { "hub", "raceway", OWN } do
			local track = LapRace.track(id)
			local best = LapRace.plan(id, 3, { pi = 200, pace = 1, slot = 1 }, 1)
			assert(track.minLap * 3 < best.finish * 0.9, `{id}: {track.minLap * 3} vs {best.finish}`)
		end
		assert(Ev.RACE2.length / Ev.RACE2.fastest < LapRace.plan("hub", 3, { pi = 200, pace = 1, slot = 1 }, 1).finish * 0.9, "the Grand Prix's too")
	end)

	test("lapcount: a car wedged off the road is put back, one parked on it isn't", function()
		for _, id in { "hub", "raceway" } do
			local track = LapRace.track(id)
			for _, o in { 0, 40 } do
				local run = LapCount.new(track, 1, 0)
				local t, s, what = 0, -14, nil
				while s < 300 do
					t += 0.1
					s += 8
					local x, z = track.at(s)
					LapCount.step(run, x, 0, z, t)
				end
				local passed = run.next - 1
				local x, z, dx, dz = track.at(s)
				local from = t
				while t < from + 20 and what ~= "stuck" do
					t += 0.1
					what = LapCount.step(run, x - dz * o, 0, z + dx * o, t)
				end
				if o == 0 then
					assert(what == nil, "stopped on the road: left alone")
				else
					assert(what == "stuck" and t - from < LapCount.STUCK_FOR + 0.5, `{id}: {what} after {t - from}`)
					local b = LapCount.backSpot(run, 1)
					assert(b == run.points[passed], "back at the last checkpoint")
					LapCount.sent(run, b.x, b.z, t)
					assert(LapCount.step(run, b.x, 0, b.z, t + 0.3) == nil and run.next == passed + 1, "and carries on")
				end
			end
		end
	end)

	test("lapcount: a Grand Prix finishes through the gravel, at the line", function()
		for _, v in { { Ev.RACE2, Ev.onGrid2, "hub", HC.GRID[1] }, { Ev.RACE, Ev.onGrid, "raceway", R.WORLD_GRID[1] } } do
			local track = LapRace.track(v[3])
			local race = HubRace.new(v[1], 1400, v[2])
			race:open({ start = 0, closeAt = 600 })
			race:tick(1, "Ann", v[4].x, v[4].z, 0, true, 5, "d")
			local t = race.heat.goAt
			local done, at = false, nil
			local s = -14
			while s < track.length * 3 + 100 and not done do
				local x, z, dx, dz = track.at(s)
				local o = if s > 0 then 45 else 0
				for _, e in race:tick(1, "Ann", x - dz * o, z + dx * o, 90, true, t, "d") do
					if e.op == "done" then
						done, at = true, s - track.length * 3
					end
				end
				s += 9
				t += 0.1
			end
			assert(done and at >= 0 and at < 12, `{v[3]}: done {done} at {at}`)
		end
	end)

	test("lapcount: no lap clock starts after a race till the car leaves the track", function()
		for _, T in { HC, R } do
			local track = LapRace.track(if T == HC then "hub" else "raceway")
			local L = Laps.laps(T)
			local t = 0
			local function roll(from, to, driving, busy)
				local out = {}
				for s = from, to, 8 do
					t += 0.1
					local x, z = track.at(s)
					for _, e in Laps.tick(L, 1, x, z, driving, busy, t) do
						table.insert(out, e.op)
					end
				end
				return out
			end
			assert(#roll(-200, -10, true, true) == 0, "racing")
			-- The race ends just short of the line, and the car rolls on over it, and round again.
			assert(#roll(-10, track.length + 60, true, false) == 0, "no clock after a race")
			-- Out of the car and back in: free laps again.
			roll(60, 68, false, false)
			assert(roll(-60, 60, true, false)[1] == "start", "free laps are back")
		end
	end)
end
