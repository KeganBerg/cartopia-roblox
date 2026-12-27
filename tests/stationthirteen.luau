--!nocheck
-- Tests for Station 13 (shared/StationThirteen; Kegan's approved plan, 2026-12-27): that every
-- player's gate has one answer they can read off the hall, and that every trap can be got past.

local S = require("../src/shared/StationThirteen")

return function(test)
	test("station 13: the gate's code reads off the hall, and is a player's own", function()
		local seen, kinds = {}, 0
		for seed = 1, 400 do
			local h = S.hall(seed * 7919)
			local order = {}
			for k = 1, 4 do
				assert(h.points[k] >= 1 and h.points[k] <= S.EACH)
				local used = {}
				assert(#h.digits[k] == S.EACH)
				for _, d in h.digits[k] do
					assert(d >= 1 and d <= 9 and not used[d], "a number twice on one kind")
					used[d] = true
				end
				assert(not order[h.wheels[k]], "an item on two wheels")
				order[h.wheels[k]] = true
			end
			local code = S.code(h)
			assert(#code == 4 and S.opens(seed * 7919, code))
			assert(not S.opens(seed * 7919, "0000") and not S.opens(seed * 7919, 1234))
			if not seen[code] then
				seen[code] = true
				kinds += 1
			end
		end
		assert(kinds > 330, `only {kinds} different codes in 400`)
		assert(not S.opens(0, S.code(S.hall(0))), "no seed yet, no way in")
	end)

	test("station 13: every stretch of rail warns first and leaves time to cross", function()
		for k = 1, S.STRETCHES do
			for _, side in if S.halves(k) then { -1, 1 } else { 0 } do
				local clear, longest, was = 0, 0, nil
				for i = 0, 2000 do
					local what = S.arcAt(k, side, i * 0.01)
					assert(not (what == "live" and was == "clear"), "live without a warning")
					clear = if what == "clear" then clear + 0.01 else 0
					longest = math.max(longest, clear)
					was = what
				end
				-- (A stretch is 14 studs: under a second at a walk.)
				assert(longest >= 1.35, `stretch {k}: {longest}s clear`)
			end
			if S.halves(k) then
				for i = 0, 2000 do
					assert(not (S.arcAt(k, -1, i * 0.01) == "live" and S.arcAt(k, 1, i * 0.01) == "live"), "both halves live at once")
				end
			end
		end
	end)

	test("station 13: beams leave time between them and doors open wide enough", function()
		assert(#S.CAR == S.CARS)
		for k, kind in S.CAR do
			if kind == "roof" then
				local free, most = 0, 0
				for i = 0, 2000 do
					free = if S.beamAt(k, i * 0.01) then 0 else free + 0.01
					most = math.max(most, free)
				end
				assert(most >= S.BEAM_WARN + 1.8, `roof {k}: {most}s`)
			else
				for d = 1, S.DOORS do
					local open = 0
					for i = 0, 319 do
						if S.doorAt(k, d, i * 0.01) >= S.DOOR_CLEAR then
							open += 0.01
						end
					end
					assert(open > 1.4 and open < 2.2, `door {d}: {open}s`)
				end
			end
		end
	end)

	test("station 13: the brake can always be judged, and always needs judging", function()
		for uid = 1, 300 do
			for n = 0, 4 do
				local r = S.run(uid * 104729, n)
				local right = (r.mark - S.brakingLength(r)) / r.speed
				assert(right >= 3, `{right}s to look about`)
				assert(right <= 14, `{right}s is a long wait`)
				assert(S.stopped(r, right))
				-- A fair half: at least a third of a second in all, never a whole one.
				local half = S.STOP_WINDOW / r.speed
				assert(half * 2 > 0.33 and half * 2 < 0.6)
				assert(not S.stopped(r, right + half + 0.01) and not S.stopped(r, right - half - 0.01))
			end
		end
	end)

	test("station 13: rooms count in order", function()
		assert(S.done(nil) == 0 and S.done({}) == 0)
		assert(S.done({ ["station13.hall"] = 1 }) == 1)
		assert(S.done({ ["station13.tunnel"] = 1 }) == 0)
		assert(S.done({ ["station13.hall"] = 1, ["station13.tunnel"] = 1, ["station13.train"] = 1, ["station13.cab"] = 1, ["station13.depot"] = 1 }) == 5)
	end)
end
