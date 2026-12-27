--!nocheck
-- Tests for Station 13 (shared/StationThirteen; Kegan's approved plan, 2026-12-27): that every
-- player's gate has one answer they can read off the hall, and that every trap can be got past.

local S = require("../src/shared/StationThirteen")

local Rooms = require("../src/shared/StationRooms")
local Server = require("../src/server/StationThirteen")
local SQ = require("../src/server/SideQuests")
local LineZero = require("../src/shared/LineZero")

return function(test)
	test("station 13: played through on the server, each room only from inside it, in order", function()
		local paid = {}
		local sq = SQ.new(nil, function(_, q)
			table.insert(paid, q.id)
			return true
		end)
		sq:load(7)
		local open, seed = false, nil
		local s = Server.new({
			sideQuests = sq,
			open = function()
				return open
			end,
			seed = function()
				return seed
			end,
		})
		local function at(room, o)
			local w = Rooms.at(room, o.u, o.y, o.v)
			return w.x, w.y, w.z
		end
		local function ask(action, arg, room, o, now)
			local x, y, z = at(room, o)
			return s:act(7, action, arg, x, y, z, now)
		end
		local function touch(room, o)
			local x, y, z = at(room, o)
			sq:touch(7, x, z, y, SQ.flags(sq.progress[7], false, false, false, false, sq.state[7]))
		end
		local code = S.code(S.hall(4242))
		assert(ask("gate", code, "hall", Rooms.WHEELS, 10) == nil, "before it opens")
		open = true
		assert(ask("gate", code, "hall", Rooms.WHEELS, 10) == "items", "without the four things")
		seed = 4242
		assert(ask("gate", code, "hall", Rooms.IN.hall, 10) == nil, "from across the hall")
		touch("hall", Rooms.IN.hall)
		assert(ask("gate", "0000", "hall", Rooms.WHEELS, 20) == "wrong")
		assert(ask("gate", code, "hall", Rooms.WHEELS, 21) == "jam")
		assert(ask("done", "tunnel", "tunnel", Rooms.OUT.tunnel, 22) == nil, "past a shut gate")
		assert(ask("gate", code, "hall", Rooms.WHEELS, 30) == "open" and s:done(7) == 1)
		for i, id in { "tunnel", "train" } do
			s:seen(7, select(1, at(id, Rooms.IN[id])), select(2, at(id, Rooms.IN[id])), select(3, at(id, Rooms.IN[id])), 100 * i)
			touch(id, Rooms.IN[id])
			assert(ask("done", id, id, Rooms.OUT[id], 100 * i + 2) == nil, "too quick")
			assert(ask("done", id, id, Rooms.IN[id], 100 * i + 40) == nil, "from the start")
			assert(ask("done", id, id, Rooms.OUT[id], 100 * i + 41) == "open" and s:done(7) == i + 1)
		end
		touch("cab", Rooms.IN.cab)
		local function run(now)
			local t = string.split(ask("start", "", "cab", Rooms.IN.cab, now), ",")
			local r = { speed = tonumber(t[1]), slow = tonumber(t[2]), mark = tonumber(t[3]) }
			return (r.mark - S.brakingLength(r)) / r.speed
		end
		local right = run(400)
		assert(ask("brake", right + 1, "cab", Rooms.IN.cab, 400 + right + 1) == "over")
		assert(ask("brake", right, "cab", Rooms.IN.cab, 400 + right + 2) == nil, "twice on one run")
		right = run(500)
		assert(ask("brake", right, "cab", Rooms.IN.cab, 503 + right) == nil, "a time that isn't now")
		right = run(600)
		assert(ask("brake", right - 1, "cab", Rooms.IN.cab, 600 + right - 1) == "short")
		right = run(700)
		assert(ask("brake", right, "cab", Rooms.IN.cab, 700.2 + right) == "open" and s:done(7) == 4)
		touch("depot", Rooms.IN.depot)
		touch("depot", Rooms.WAGON)
		assert(#paid == 0, "paid before Leroy")
		assert(ask("leroy", "", "depot", Rooms.LEROY, 800) == "open" and s:done(7) == 5)
		touch("depot", Rooms.WAGON)
		assert(#paid == 1 and paid[1] == "station13" and sq:title(7) == "Case Closed")
	end)

	test("station 13: what the four things point at is only told to those who have them", function()
		local rec = LineZero.clean({ seed = 4242, solved = { 1, 1, 1, 0 } })
		assert(LineZero.view(rec, LineZero.OPENING - 1).hall == nil)
		local h = LineZero.view(rec, LineZero.OPENING).hall
		assert(h and h.digits and h.wheels and h.points == nil)
		rec.solved[4] = 5
		assert(#LineZero.view(rec, LineZero.OPENING).hall.points == 4)
	end)

	test("station 13: the rooms stand clear of one another and hold what's in them", function()
		local list = {}
		for id, r in Rooms.ROOMS do
			table.insert(list, { id = id, r = r })
		end
		assert(#list == #S.ROOMS)
		for i, a in list do
			for j = i + 1, #list do
				local b = list[j]
				assert(math.abs(a.r.x - b.r.x) >= a.r.half + b.r.half, `{a.id} and {b.id} share ground`)
			end
			for _, spot in { Rooms.IN[a.id], Rooms.OUT[a.id] } do
				local w = Rooms.at(a.id, spot.u, spot.y, spot.v)
				assert(Rooms.where(w.x, w.y, w.z) == a.id, `{a.id}: a spot outside it`)
			end
		end
	end)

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
				-- Between one beam and the next there's time to walk half a roof (hatch to end) and more.
				local v0, v1 = Rooms.carAt(k)
				local free, most, seen = 0, 0, false
				for i = 0, 2000 do
					local over = false
					for _, v in S.beams(i * 0.01) do
						over = over or (v > v0 - 2 and v < v1 + 2)
					end
					seen = seen or over
					free = if over then 0 else free + 0.01
					most = math.max(most, free)
				end
				assert(seen and most >= 22 / 16 + 1.8, `roof {k}: {most}s`)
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
				-- A fair half: about half a second in all (a phone's thumb needs it), never a whole one.
				local half = S.STOP_WINDOW / r.speed
				assert(half * 2 >= 0.55 and half * 2 < 0.85)
				assert(not S.stopped(r, right + half + 0.01) and not S.stopped(r, right - half - 0.01))
			end
		end
	end)

	test("station 13: its rooms are under empty land, clear of every other hidden room", function()
		local Landscape, Metro, Edge = require("../src/shared/Landscape"), require("../src/shared/Metro"), require("../src/shared/MetroEdge")
		local Away = { require("../src/shared/LostValley"), require("../src/shared/Desert"), require("../src/shared/Snowcrest") }
		-- (Whoever's ground it is would lift players up to it: client/LandCatch.)
		for id, r in Rooms.ROOMS do
			for x = r.x - r.half - 60, r.x + r.half + 60, 20 do
				for z = r.z + r.z0 - 60, r.z + r.z1 + 60, 20 do
					assert(math.max(math.abs(x), math.abs(z)) > Landscape.REACH, `{id} is under the countryside`)
					assert(not Metro.inside(x, z) and not Edge.reachable(x, z), `{id} is under Velora`)
					for _, land in Away do
						assert(not land.near(x, z, 100), `{id} is under other land`)
					end
				end
			end
			for _, other in { require("../src/shared/SerpentRooms"), require("../src/shared/ValeCaves") } do
				for name, o in other.ROOMS do
					local apart = math.abs(o.x - r.x) > o.half + r.half + 100 or o.z + o.z0 > r.z + r.z1 + 100 or r.z + r.z0 > o.z + o.z1 + 100
					assert(apart, `{id} is beside {name}`)
				end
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
