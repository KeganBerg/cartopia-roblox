--!nonstrict
-- Sandglass City (shared/Sandglass, shared/SandglassCity, server/Sandglass, the "sandglass" secret in
-- shared/SideQuests): the shards' spots and rules, the climb, the storms, the city's rooms, that
-- every puzzle can be solved and is checked, and the whole chain from Mae to the prize.

local Sand = require("../src/shared/Sandglass")
local City = require("../src/shared/SandglassCity")
local Desert = require("../src/shared/Desert")
local Places = require("../src/shared/Places")
local Quests = require("../src/shared/SideQuests")
local Server = require("../src/server/Sandglass")

local SideQuests = require("../src/server/SideQuests")

local UID = 122354

-- A player's server side: at(spot) then act.
local function world(phase, now)
	local g = { phase = phase or 0, now = now or 1000 }
	local sq = { state = { [UID] = {} }, loaded = { [UID] = true } }
	function sq:mark(uid, key, v)
		self.state[uid][key] = v
	end
	g.sq = sq
	g.s = Server.new({ sideQuests = sq, phase = function()
		return g.phase
	end, now = function()
		return g.now
	end })
	function g.act(action, a, sp, pi)
		return g.s:act(UID, action, a, sp.x, sp.y + 3, sp.z, pi)
	end
	function g.has(id)
		return Sand.has(sq.state[UID], id)
	end
	return g
end

-- The court's answer, found by trying (floor by floor, from the top).
local function solve()
	local states = City.startStates()
	for f = #City.FLOORS, 1, -1 do
		local mine = {}
		for k, m in City.MIRRORS do
			if m.floor == f then
				table.insert(mine, k)
			end
		end
		local ok, tries, ways = false, 4 ^ #mine, 0
		local found
		for n = 0, tries - 1 do
			local r = n
			for _, k in mine do
				states[k] = r % 4 + 1
				r = r // 4
			end
			local segs, through = City.trace(states)
			-- (Through this floor: the beam gets down to the next, or the gate.)
			local reached = through
			for _, s in segs do
				if f > 1 and s[2][2] < (f - 1) * City.FLOOR_H then
					reached = true
				end
			end
			if reached then
				ways += 1
				ok = true
				found = table.clone(states)
			end
		end
		if not ok then
			return nil, f
		end
		states = found
		assert(ways >= 1 and ways / tries < 0.05, `floor {f}: {ways} of {tries}`)
	end
	return states
end

return function(test)
	test("sandglass: the quest, its prize and its flags as planned", function()
		local q = Quests.byId.sandglass
		assert(q and q.secret and q.title == "Keeper of the Sands" and #q.steps == 8, "no quest")
		for _, id in Sand.KEYS do
			assert(string.match(Sand.key(id), "^[%w_]+%.[%w_]+$"), `{id}: not a side-quest key`)
		end
		for _, s in q.steps do
			assert(#s.text < 230 and not string.find(s.text, "·", 1, true), "a step's words")
		end
		assert(Quests.LOOKS.mae, "Mae has no look")
		assert(Places.secretSpot("sandglass") and Places.FINDABLE.sandglass, "not in the Warp menu's secrets")
	end)

	test("sandglass: the hours and the storms", function()
		assert(Sand.midday(0) and Sand.midday(0.95) and not Sand.midday(0.3), "midday")
		assert(Sand.sunset(0.28) and not Sand.sunset(0.5) and not Sand.sunset(0), "sunset")
		assert(Sand.night(0.5) and not Sand.night(0.1), "night")
		local blowing = 0
		for t = 0, Sand.STORM_PERIOD - 1 do
			local k, left = Sand.storm(1798288000 + t)
			assert(k >= 0 and k <= 1 and left > 0 and left <= Sand.STORM_PERIOD, "storm")
			if k > 0 then
				blowing += 1
			end
		end
		assert(math.abs(blowing - Sand.STORM_LAST) <= 2, `{blowing} s of storm`)
		assert(Sand.stormAt(Sand.GATE_UV.u, Sand.GATE_UV.v) > 0.98 and Sand.stormAt(0, 9600) < 0.3, "where it blows")
	end)

	test("sandglass: every spot on the desert's ground", function()
		for name, s in { mae = Sand.MAE, dial = Sand.DIAL, foot = Sand.MESA_FOOT, out = Sand.GATE_OUT, minein = Sand.MINE_IN, mineout = Sand.MINE_OUT, m1 = Sand.MIRAGES[1], m2 = Sand.MIRAGES[2], m3 = Sand.MIRAGES[3], m4 = Sand.MIRAGES[4] } do
			local g = Desert.sample(s.x, s.z).h
			assert(math.abs(s.y - g) < 2.5, `{name}: {s.y} over ground {g}`)
			assert(Desert.reachable(s.x, s.z), `{name}: out of the desert`)
		end
		for _, m in Sand.MIRAGES do
			assert(Sand.onPan(m.x, m.z), "a mirage off the pan")
		end
	end)

	test("sandglass: Eagle Mesa's climb: every hop a real jump, off the rock, onto the top", function()
		local L = Sand.CLIMB
		for i, l in L do
			-- (Its middle's out of the rock, its back edge into it.)
			local g = Desert.sample(l.x, l.z).h
			assert(g < l.y + 0.5, `ledge {i}: under the rock ({g} over {l.y})`)
			if i > 1 then
				local a = L[i - 1]
				local d = math.sqrt((l.x - a.x) ^ 2 + (l.z - a.z) ^ 2)
				assert(l.y - a.y <= 5, `hop {i}: {l.y - a.y} up`)
				assert(d - (l.w + a.w) / 2 < 8 and d - (l.w + a.w) / 2 > 0.5, `hop {i}: {d - (l.w + a.w) / 2} across`)
			end
		end
		assert(L[1].y - Desert.sample(L[1].x, L[1].z).h < 6.5, "the first ledge is out of reach")
		local last, S = L[#L], Sand.MESA_SHARD
		local top = Desert.sample(S.x, S.z).h
		assert(math.abs(top - last.y) < 7, `the top is {top - last.y} over the last ledge`)
		assert(#Sand.camps() == 2, "camps")
	end)

	test("sandglass: the shards, each only the right way", function()
		local g = world()
		-- The safe.
		assert(g.act("safe", "123", Sand.SAFE) == "wrong", "a wrong code")
		assert(g.act("safe", table.concat(Sand.CODE, ""), Sand.DIAL) == nil, "from across the desert")
		assert(g.act("safe", table.concat(Sand.CODE, ""), Sand.SAFE) == "right" and g.has("safe"), "the code")
		-- The shaft: pump, drain and sluice to the mark, found by trying.
		assert(g.act("mine", nil, Sand.MINE_SHARD) == nil, "the cage is shut")
		local seen, queue, way = { [Sand.WATER_START] = true }, { { Sand.WATER_START } }, nil
		while #queue > 0 and not way do
			local n = table.remove(queue, 1)
			for k = 1, 3 do
				local to, r = Sand.pull(n[1], k)
				if not seen[to] then
					seen[to] = true
					local w = table.clone(n)
					w[1] = to
					table.insert(w, k)
					if r == "mark" then
						way = w
						break
					end
					table.insert(queue, w)
				end
			end
		end
		assert(way and #way - 1 >= 4, `the shaft: {if way then #way - 1 else "no way"} pulls`)
		for i = 2, #way do
			local r = g.act("lever", way[i], Sand.LEVER_AT[way[i]])
			assert(r == (if i == #way then "mark" else "moved"), `pull {i - 1}: {r}`)
		end
		assert(g.act("mine", nil, Sand.MINE_SHARD) == "took", "the mine's shard")
		assert(g.act("mesa", nil, Sand.MESA_FOOT) == nil and g.act("mesa", nil, Sand.MESA_SHARD) == "took", "the mesa's")
		-- The mirage.
		local m, pi = Sand.MIRAGES[1], 80
		local function drive(speed)
			for i = 0, 15 do
				g.now += 0.1
				g.s:look(UID, m.x + i * 0.1 * speed, m.z)
			end
		end
		drive(Sand.mirageSpeed(pi) * 0.6)
		assert(g.act("salt", nil, m, pi) == "slow" and g.act("salt", nil, m) == nil, "slow, or on foot")
		drive(Sand.mirageSpeed(pi) * 1.05)
		g.phase = 0.5
		assert(g.act("salt", nil, m, pi) == "hour", "by night")
		g.phase = 0
		assert(g.act("salt", nil, m, pi) == "took" and not g.has("shards"), "flat out")
		-- The canyon.
		assert(g.act("glyph", 1, Sand.GLYPHS[1]) == "day", "by day")
		g.phase = 0.5
		assert(g.act("glyph", 1, Sand.GLYPHS[1]) == "lit" and g.act("glyph", 3, Sand.GLYPHS[3]) == "out", "out of order")
		for k = 1, 6 do
			assert(g.act("glyph", k, Sand.GLYPHS[k]) == (if k == 6 then "took" else "lit"), `mark {k}`)
		end
		assert(g.has("shards"), "all five")
		-- (Its attribute reads back.)
		local s = Sand.decode(g.s:encode(UID))
		assert(Sand.shardsHeld(s) == 5 and s.have.shards and not s.have.dial, "the attribute")
	end)

	test("sandglass: a mirage can be caught by every car, on the pan", function()
		local P = Desert.SALT
		for pi = 20, 150, 10 do
			assert(Sand.mirageSpeed(pi) < 330, `PI {pi}: {Sand.mirageSpeed(pi)}`)
		end
		assert(P.ru > 200, "no run-up")
	end)

	test("sandglass: the Mirror Court has an answer, and isn't solved already", function()
		local _, through = City.trace(City.startStates())
		assert(not through, "solved at the start")
		local states, stuck = solve()
		assert(states, `floor {stuck} can't be solved`)
		local _, now = City.trace(states)
		assert(now, "the answer doesn't reach the gate")
		local _, kept = City.trace(City.readStates(City.SOLVED))
		assert(kept, "City.SOLVED isn't: " .. City.packStates(states))
		local back = City.readStates(City.packStates(states))
		assert(back and City.packStates(back) == City.packStates(states), "packing")
	end)

	test("sandglass: the Hall's stones can be crossed", function()
		-- Row to row: some stone within a jump of each before it, and the islands between.
		local pads = {}
		for _, t in City.TILES do
			table.insert(pads, { u0 = t.u - t.w / 2, u1 = t.u + t.w / 2, v0 = t.v - t.d / 2, v1 = t.v + t.d / 2 })
		end
		for _, i in City.ISLES do
			table.insert(pads, { u0 = -16, u1 = 16, v0 = i.v0, v1 = i.v1, isle = true })
		end
		local on = { [#City.TILES + 1] = true }
		local grew = true
		while grew do
			grew = false
			for a in table.clone(on) do
				for b, q in pads do
					if not on[b] then
						local p = pads[a]
						local du = math.max(0, q.u0 - p.u1, p.u0 - q.u1)
						local dv = math.max(0, q.v0 - p.v1, p.v0 - q.v1)
						if math.sqrt(du * du + dv * dv) < 9 then
							on[b] = true
							grew = true
						end
					end
				end
			end
		end
		assert(on[#pads], "the far side is out of reach")
		for k = 1, #City.TILES do
			assert(on[k], `stone {k} is out of reach`)
		end
	end)

	test("sandglass: the rings' signs: each player's own, never the first", function()
		local seen = {}
		for uid = 1, 60 do
			local a = City.answer(uid * 7919)
			for k = 1, 3 do
				assert(a[k] >= 2 and a[k] <= #City.SIGNS and a[k] % 1 == 0, `{uid}: sign {a[k]}`)
			end
			seen[table.concat(a, "")] = true
		end
		local n = 0
		for _ in seen do
			n += 1
		end
		assert(n > 30, `only {n} answers`)
	end)

	test("sandglass: the way out can be run in time, its gaps jumped", function()
		local at16 = City.PATH_LEN / 16
		assert(at16 < City.ESCAPE - 10, `{at16} s at a walk`)
		assert(City.PATH_LEN / 24 < City.ESCAPE and City.front(0) == 0 and City.front(City.ESCAPE) >= City.PATH_LEN - 1, "the sand")
		for t = 0, City.ESCAPE do
			assert(t * 16 > City.front(t) or t < 3, `caught at a steady run at {t} s`)
		end
		for _, q in City.GAPS do
			assert(q.len <= 8, "a gap too wide")
		end
		assert(not City.escaped(0, 50) and not City.escaped(1000, 1003) and City.escaped(1000, 1070) and not City.escaped(1000, 1120), "the clock")
	end)

	test("sandglass: dial at sunset, gate in a storm, room by room to the prize", function()
		local g = world(0.5, 1798288200 - 1798288200 % 600 + 300)
		assert(g.act("dial", nil, Sand.DIAL) == "few", "no shards")
		for _, id in Sand.SHARDS do
			g.sq:mark(UID, Sand.key(id), 1)
		end
		g.sq:mark(UID, Sand.key("shards"), 1)
		assert(g.act("dial", nil, Sand.DIAL) == "early", "at midnight")
		assert(g.act("gate", nil, Sand.GATE) == "sealed", "before the dial")
		g.phase = 0.28
		assert(g.act("dial", nil, Sand.DIAL) == "set", "at sunset")
		assert(g.act("gate", nil, Sand.GATE) == "shut", "no storm")
		g.now += 360
		assert(g.act("gate", nil, Sand.GATE) == "in", "in the storm")
		g.now += 300
		assert(g.act("gate", nil, Sand.GATE) == "in", "and any time after")
		-- Not out of order.
		local states = City.packStates((solve()))
		assert(g.act("court", states, City.COURT_SWITCH) == nil and g.act("prize", nil, City.PRIZE) == nil, "skipped ahead")
		assert(g.act("hall", nil, City.START.hall) == nil and g.act("hall", nil, City.HALL_END) == "done", "the hall")
		assert(g.act("court", City.packStates(City.startStates()), City.COURT_SWITCH) == "no", "the mirrors as they were")
		assert(g.act("court", states, City.COURT_SWITCH) == "done", "the mirrors")
		assert(g.act("rings", "111", City.RING_SPOT) == "no" and g.act("rings", table.concat(City.answer(UID), ""), City.RING_SPOT) == "done", "the rings")
		assert(g.act("out", nil, City.OUT) == nil, "out without the prize")
		assert(g.act("prize", nil, City.PRIZE) == "run", "the prize")
		g.now += 100
		assert(g.act("out", nil, City.OUT) == "late" and not g.has("out"), "too slow")
		assert(g.act("prize", nil, City.PRIZE) == "run", "again")
		g.now += 70
		assert(g.act("out", nil, City.OUT) == "done" and g.has("out"), "out")
	end)

	test("sandglass: walked from Mae to the end on the server; the prize paid exactly once", function()
		local paid = 0
		local sq = SideQuests.new(nil, function(_, q)
			assert(q.id == "sandglass", q.id)
			paid += 1
			return true
		end)
		sq:load(UID)
		local q = Quests.byId.sandglass
		local function walk(i)
			local s = q.steps[i]
			return sq:touch(UID, s.x, s.z, s.y + 3, SideQuests.flags(sq.progress[UID], false, false, false, false, sq.state[UID]))
		end
		walk(1)
		for i, id in { "shards", "dial", "gate", "hall", "court", "rings", "out" } do
			walk(i + 1)
			assert(sq.progress[UID].sandglass == i + 1, `step {i + 1} without {id}`)
			sq:mark(UID, Sand.key(id), 1)
			walk(i + 1)
		end
		assert(sq.progress[UID].sandglass >= Quests.DONE and paid == 1, `paid {paid}`)
		walk(8)
		assert(paid == 1, "paid twice")
	end)

	test("sandglass: played without ever meeting Dusty Mae, or with every step's spot missed, the prize still comes once", function()
		local paid = 0
		local sq = SideQuests.new(nil, function()
			paid += 1
			return true
		end)
		sq:load(UID)
		local q = Quests.byId.sandglass
		local function tick(s, dx)
			return sq:touch(UID, s.x + dx, s.z, s.y + 3, SideQuests.flags(sq.progress[UID], false, false, false, false, sq.state[UID]))
		end
		-- (One shard alone starts nothing: Mae's still worth finding.)
		sq:mark(UID, Sand.key("safe"), 1)
		tick(q.steps[2], 300)
		assert(not sq.progress[UID].sandglass, "started by one shard")
		for i, id in { "shards", "dial" } do
			sq:mark(UID, Sand.key(id), 1)
			tick(q.steps[2], 300)
			assert(sq.progress[UID].sandglass == i + 2, `after {id}: {sq.progress[UID].sandglass}`)
		end
		sq:mark(UID, Sand.key("gate"), 1)
		tick(q.steps[4], 0)
		for _, id in { "hall", "court", "rings", "out" } do
			sq:mark(UID, Sand.key(id), 1)
			tick(q.steps[4], 120)
		end
		tick(q.steps[4], 120)
		assert(sq.progress[UID].sandglass >= Quests.DONE and paid == 1, `paid {paid}`)
		-- A player who did it all before the quest noticed.
		local sq2 = SideQuests.new(nil, function()
			paid += 1
			return true
		end)
		sq2:load(UID)
		for _, id in { "shards", "dial", "gate", "hall", "court", "rings", "out" } do
			sq2:mark(UID, Sand.key(id), 1)
		end
		sq2:touch(UID, q.steps[8].x + 200, q.steps[8].z, 10, SideQuests.flags(sq2.progress[UID], false, false, false, false, sq2.state[UID]))
		assert(sq2.progress[UID].sandglass >= Quests.DONE and paid == 2, "not paid when it came all at once")
	end)

	test("sandglass: every room drawn of real parts, each spot on its floor, the city deep under the sand", function()
		for id, make in City.PIECES do
			local list = make()
			assert(#list > 300 and #list < 2200, `{id}: {#list} pieces`)
			for _, p in list do
				assert(p.w > 0 and p.h > 0 and p.d > 0 and p.u == p.u and p.y == p.y and p.v == p.v, `{id}: {p.n}`)
			end
		end
		for id, s in City.START do
			assert(City.roomAt(s.x, s.y + 3, s.z) == id, `{id} starts in {City.roomAt(s.x, s.y + 3, s.z)}`)
			assert(City.inside(s.x, s.y, s.z), id)
		end
		assert(City.roomAt(City.OUT.x, City.OUT.y + 3, City.OUT.z) == "run", "the way out")
		assert(City.AT.y + 110 < Desert.sample(City.AT.x, City.AT.z).h - 60, "it shows above ground")
	end)
end
