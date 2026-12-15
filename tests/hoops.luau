--!nocheck
-- Tests for the Town League and its games (shared/HoopsLeague, shared/HoopsSim).

local League = require("../src/shared/HoopsLeague")
local Sim = require("../src/shared/HoopsSim")

return function(test)
	test("hoops: every team plays once a day, the Meteors at home in the arena", function()
		for d = 0, League.REGULAR_DAYS - 1 do
			local seen = {}
			local games = League.gamesOn(d)
			assert(#games == 4, "four games a league day")
			for _, g in games do
				assert(not seen[g.home] and not seen[g.away] and g.home ~= g.away, "each team once")
				seen[g.home], seen[g.away] = true, true
			end
			assert(games[1].featured and games[1].home == League.HOME, "the arena's game is the Meteors' at home")
		end
	end)
	test("hoops: a double round robin, then the top four's semis and a final", function()
		local met = {}
		for d = 0, League.REGULAR_DAYS - 1 do
			for _, g in League.gamesOn(d) do
				local k = math.min(g.home, g.away) * 10 + math.max(g.home, g.away)
				met[k] = (met[k] or 0) + 1
			end
		end
		for a = 1, 8 do
			for b = a + 1, 8 do
				assert(met[a * 10 + b] == 2, `{a} v {b} meet twice`)
			end
		end
		local semis = League.gamesOn(League.REGULAR_DAYS)
		assert(#semis == 2 and semis[1].kind == "semi", "two semis")
		local final = League.gamesOn(League.REGULAR_DAYS + 1)
		assert(#final == 1 and final[1].kind == "final", "one final")
		local top = League.standings(0, League.REGULAR_DAYS)
		local inSemis = {}
		for _, g in semis do
			inSemis[g.home], inSemis[g.away] = true, true
		end
		for k = 1, 4 do
			assert(inSemis[top[k].team], "the top four play the semis")
		end
		assert(League.gamesOn(League.SEASON_DAYS)[1].kind == "regular", "a new season after the final")
	end)
	test("hoops: the same game with or without the moves recorded", function()
		for d = 100, 108 do
			local g = League.featured(d)
			local a = Sim.play(League.TEAMS[g.home], League.TEAMS[g.away], g.seed, true)
			local b = Sim.play(League.TEAMS[g.home], League.TEAMS[g.away], g.seed, false)
			assert(a.final[1] == b.final[1] and a.final[2] == b.final[2], "same score")
			assert(a.final[1] ~= a.final[2], "somebody wins")
		end
	end)
	test("hoops: real-looking scores, and every game fits in its day", function()
		local lo, hi, most = math.huge, 0, 0
		for d = 0, 60 do
			for _, g in League.gamesOn(d) do
				local s = Sim.play(League.TEAMS[g.home], League.TEAMS[g.away], g.seed, false)
				lo = math.min(lo, s.final[1], s.final[2])
				hi = math.max(hi, s.final[1], s.final[2])
				most = math.max(most, s.length)
			end
		end
		assert(lo >= 15 and hi <= 80, `scores {lo}..{hi}`)
		assert(League.TIP + most < League.DAY - 30, `a game ends {League.TIP + most} s into a {League.DAY} s day`)
	end)
	test("hoops: tracks run forward in time and stay in the building", function()
		local g = League.featured(321)
		local s = Sim.play(League.TEAMS[g.home], League.TEAMS[g.away], g.seed, true)
		for a = 1, 19 do
			local T = s.tracks[a]
			assert(#T.t > 2, `actor {a} moves`)
			for i = 2, #T.t do
				assert(T.t[i] >= T.t[i - 1] - 1e-6, `actor {a} keyframes in order`)
				assert(math.abs(T.x[i]) < Sim.HALF_W + 12 and math.abs(T.z[i]) < Sim.HALF_L + 16, `actor {a} in the building`)
			end
		end
		for i = 2, #s.ball do
			assert(s.ball[i].t >= s.ball[i - 1].t - 1e-6, "ball in order")
		end
		local made, kinds = 0, {}
		for _, e in s.events do
			if e.kind == "score" then
				made += 1
				kinds[e.text] = true
			end
		end
		assert(made > 10, "baskets")
	end)
	test("hoops: the ball never goes back in time, refs never sprint, the handshake line keeps apart", function()
		for d = 0, 40 do
			local g = League.featured(d)
			local s = Sim.play(League.TEAMS[g.home], League.TEAMS[g.away], g.seed, true)
			for i = 2, #s.ball do
				assert(s.ball[i].t >= s.ball[i - 1].t - 1e-6, `day {d}: ball segment {i} goes back in time`)
			end
			for _, r in { 17, 18, 19 } do
				local T = s.tracks[r]
				for i = 2, #T.t do
					local dt = T.t[i] - T.t[i - 1]
					local dd = math.sqrt((T.x[i] - T.x[i - 1]) ^ 2 + (T.z[i] - T.z[i - 1]) ^ 2)
					assert(dt <= 0 or dd / dt < 30 or T.act[i] == "gone" or T.act[i - 1] == "gone", `day {d}: ref {r} at {dd / dt} studs/s`)
				end
			end
			-- The handshake line, half way along: each team's players stay apart.
			local t = s.length - 11
			for a = 1, 16 do
				for b = a + 1, 16 do
					local ax, az = Sim.at(s.tracks[a], t)
					local bx, bz = Sim.at(s.tracks[b], t)
					assert(math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2) > 1.2, `day {d}: {a} and {b} inside each other in the line`)
				end
			end
		end
	end)
	test("hoops: shot mix across a season looks like basketball", function()
		local att, made = {}, {}
		local KIND = { ["THREE!"] = "three", JUMPER = "shoot", LAYUP = "layup", ["DUNK!"] = "dunk" }
		for d = 0, 15 do
			local g = League.featured(d)
			local s = Sim.play(League.TEAMS[g.home], League.TEAMS[g.away], g.seed, true)
			for _, e in s.events do
				local k = if e.kind == "miss" then e.text elseif e.kind == "score" then KIND[e.text] else nil
				if k then
					att[k] = (att[k] or 0) + 1
					if e.kind == "score" then
						made[k] = (made[k] or 0) + 1
					end
				end
			end
		end
		local p3 = made.three / att.three
		assert(p3 > 0.22 and p3 < 0.45, `threes go in {p3}`)
		assert(att.three > 40 and att.dunk > 20 and att.layup > 40 and att.shoot > 40, "every kind of shot")
	end)
end
