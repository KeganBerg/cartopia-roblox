--!nocheck
-- Gem Rush (shared/GemRush, server/GemRush): every week's gems can be got and Gold can be won in every
-- gallery, the server's count is the client's, nothing counts out of order or quicker than a cart goes,
-- and each medal pays once a week, as Kegan approved.
local Rush = require("../src/shared/GemRush")
local Track = require("../src/shared/MineTrack")
local Mine = require("../src/shared/Mine")
local Gate = require("../src/shared/MineGate")
local Homes = require("../src/shared/Homes")
local Server = require("../src/server/Mine")
local GemRush = require("../src/server/GemRush")

-- A rider: hops for every gem in the air, brakes for hammers and bends, down each dead end and back.
-- tell(edge, marks, how, r): what client/GemRush says as it leaves each track.
local function ride(l, seed, miss, tell)
	math.randomseed(seed)
	local r, run = Track.ride(l.g), Rush.run(l)
	local plans, been, marks, t = {}, {}, {}, 0
	local function say(edge, how)
		if tell then
			tell(edge, table.concat(marks), how, t)
		end
		marks = {}
	end
	while t < 300 do
		t += 1 / 60
		local e, input = r.g.edges[r.edge], {}
		if e.L then
			local want
			for side, n in { L = e.L, R = e.R } do
				if r.g.edges[n].stop == "dead" and not been[n] then
					want = side
				end
			end
			local L, R = r.g.edges[e.L].stop == nil, r.g.edges[e.R].stop == nil
			input.side = want or (if L and R then (if seed % 2 == 0 then "L" else "R") elseif L then "L" else "R")
		end
		local gems = l.gems[r.edge]
		for i, g in gems do
			if g.k ~= "low" and (i == 1 or gems[i - 1].k == "low" or g.s - gems[i - 1].s > 9) then
				local key, mid = `{r.edge}{i}`, gems[i + 1].s
				local p = plans[key] or { late = (math.random() * 2 - 1) * miss * 8, skip = math.random() < miss }
				plans[key] = p
				if not p.done and r.s > mid - r.v * 0.32 + p.late and r.s < mid + 4 then
					p.done = true
					local gap = false
					for _, q in e.things do
						gap = gap or (q.k == "gap" and math.abs((q.s + q.e) / 2 - mid) < 1)
					end
					input.hop = gap or not p.skip
				end
			end
		end
		for _, q in e.things do
			if (q.k == "hammer" or q.k == "wheel") and q.s > r.s - 2 then
				local d = q.s - Track.HALF - 1.5 - r.s
				if d > 0 and d < r.v * r.v / 100 + 3 then
					local a, b = Track.stamp(q, r.t + (d + 10) / math.max(r.v, 14)), Track.stamp(q, r.t + d / math.max(r.v, 14))
					local p = (r.t / q.T + q.ph) % 1
					input.brake = not (a > 0.95 and b > 0.95 and p > 0.3 and p < 0.72)
				end
			elseif q.k == "bend" and r.s > q.s - 14 and r.s < q.e and r.v > q.max - 1 then
				input.brake = true
			end
		end
		local edge, s = r.edge, r.s
		local events = Track.step(r, input, 1 / 60)
		for _, q in Rush.pass(run, r, edge, s) do
			table.insert(marks, if q.got then "1" else "0")
		end
		local back = false
		for _, x in events do
			if x[1] == "crash" then
				Rush.crash(run)
				say(edge, "x")
				Track.back(r)
				back = true
				for _, p in plans do
					p.done = false
				end
			elseif x[1] == "page" then
				been[r.edge] = true
				say(edge, "d")
				Track.winch(r)
				back = true
			elseif x[1] == "done" then
				say(edge, "f")
				return run, t
			end
		end
		if r.edge ~= edge and r.mode == "ride" then
			if not back then
				say(edge, "o")
			end
			Rush.onto(run, r.edge)
		end
	end
	return nil, t
end

local function quests()
	local sq = { state = { [7] = {} }, loaded = { [7] = true } }
	function sq:mark(uid, key, value)
		local st = self.state[uid]
		if (st[key] or -math.huge) >= value then
			return false
		end
		st[key] = value
		return true
	end
	return sq
end
local function server(week)
	local sq, paid, clock = quests(), {}, { t = 345600 + week * 604800 + 3600 }
	for _, k in { Mine.DOOR_KEY, Mine.BIRD_KEY, Mine.OUT_KEY } do
		sq.state[7][k] = 1
	end
	local s = Server.new({
		sideQuests = sq,
		pay = function(_, coins, gems)
			table.insert(paid, { coins, gems })
			return true
		end,
		giveTitle = function()
			return true
		end,
		grantSkin = function()
			return true
		end,
		time = function()
			return clock.t
		end,
	})
	return s, paid, sq, clock
end
local function boardAt()
	return Mine.camp(Gate.RUSH.u - 4, 3, Gate.RUSH.v - 4)
end
-- A whole run through server/Mine, reported as the client does.
local function through(s, l, seed, miss, bend)
	local x, y, z = boardAt()
	local go = s:act(7, "rush", "", x, y, z, 1000, "Rider")
	assert(go == `go|{l.week}`, tostring(go))
	local last
	local run = ride(l, seed, miss, function(edge, marks, how, t)
		local u, h, v = Track.at(l.g.edges[edge], l.g.edges[edge].len)
		local at = Mine.at(l.gallery, u, h + 3, v)
		if bend then
			edge, marks, how, t = bend(edge, marks, how, t)
		end
		last = s:act(7, "gems", `{edge}|{marks}|{how}`, at.x, at.y, at.z, 1000 + t, "Rider")
	end)
	return last, run
end

return function(test)
	local WEEK = Rush.week(1798416000) -- (Monday 28 December 2026)

	test("gem rush: a new gallery every Monday, all four in any four weeks of a turn", function()
		assert(Rush.week(1798416000 - 1) == WEEK - 1 and Rush.left(1798416000) == 604800 and Rush.left(1798416000 - 1) == 1)
		for w = WEEK, WEEK + 40 do
			assert(Rush.gallery(w) ~= Rush.gallery(w + 1), "the same twice running")
		end
		for w = 0, 80, 4 do
			local seen = {}
			for k = 0, 3 do
				seen[Rush.gallery(w + k)] = true
			end
			assert(seen.violet and seen.mill and seen.sump and seen.black)
		end
	end)

	test("gem rush: the prizes are as Kegan approved", function()
		local P = Rush.PAY
		assert(P[1].coins == 5000 and P[1].gems == 0 and P[2].coins == 10000 and P[2].gems == 0 and P[3].coins == 20000 and P[3].gems == 100)
		assert(Rush.TITLE == "Gem Rush Champion" and Rush.TIMES == 5)
		local it = Homes.item("gold-canary")
		assert(it and it.wall and it.earn and not it.coins and not it.gems)
	end)

	test("gem rush: every week has gems along every track, none where nobody can get them", function()
		for w = WEEK, WEEK + 103 do
			local l = Rush.layout(w)
			assert(l.best < GemRush.MOST and l.goals[1] > 0 and l.goals[1] < l.goals[2] and l.goals[2] < l.goals[3] and l.goals[3] < l.best, `week {w}`)
			for name, e in l.g.edges do
				local gems = l.gems[name]
				assert(#gems >= 3, `week {w}: {name} is bare`)
				assert(#gems <= 58, `week {w}: {name} has too many to say in one go`)
				for i, g in gems do
					assert(g.s > 10 and g.s < e.len, `week {w}: {name}`)
					local before = gems[i - 1]
					assert(not before or g.s - before.s > 4, `week {w}: {name}: two on top of each other`)
					for _, q in e.things do
						if g.k == "low" and q.k == "gap" then
							assert(g.s < q.s - 4 or g.s > q.e + 4, `week {w}: {name}: a gem over the gap, on no rails`)
						elseif g.k ~= "low" and (q.k == "hammer" or (q.k == "bend")) then
							assert(g.s < q.s - 20 or g.s > (q.e or q.s) + 7, `week {w}: {name}: a hop under a {q.k}`)
						end
					end
				end
			end
		end
	end)

	test("gem rush: a good ride wins Gold in every gallery, a careless one doesn't", function()
		for w = WEEK, WEEK + 3 do
			local l = Rush.layout(w)
			local top, low = 0, math.huge
			for seed = 1, 6 do
				local good, poor = ride(l, seed, 0), ride(l, seed, 0.6)
				top = math.max(top, if good then good.score else 0)
				low = math.min(low, if poor then poor.score else math.huge)
			end
			assert(top >= l.goals[3] and top <= l.best, `{l.gallery}: {top} of {l.best}, gold {l.goals[3]}`)
			assert(low < l.goals[3], `{l.gallery}: too easy ({low})`)
		end
	end)

	test("gem rush: the server counts what the client did, crashes and dead ends too", function()
		for w = WEEK, WEEK + 3 do
			local l = Rush.layout(w)
			for seed = 1, 4 do
				local s = server(w)
				local last, run = through(s, l, seed, (seed - 1) * 0.12)
				if run then
					assert(string.match(last, "^end|(%d+)|") == tostring(run.score), `{l.gallery} {seed}: {last} is not {run.score}`)
				end
			end
		end
	end)

	test("gem rush: only from its board, once out of the mine, and only what a cart can do", function()
		local l = Rush.layout(WEEK + 1)
		local s, _, sq = server(WEEK + 1)
		local x, y, z = boardAt()
		sq.state[7][Mine.OUT_KEY] = nil
		assert(s:act(7, "rush", "", x, y, z, 1, "R") == nil, "before they're out")
		sq.state[7][Mine.OUT_KEY] = 1
		assert(s:act(7, "rush", "", x + 90, y, z, 1, "R") == nil, "from far off")
		assert(s:act(7, "gems", "in|1|o", x, y, z, 1, "R") == nil, "no run")
		-- Quicker than the rails; a gem too many; a track that doesn't follow; the end first.
		assert(through(s, l, 1, 0, function(e, m, h, t)
			return e, m, h, t * 0.2
		end) ~= nil)
		assert(#s.rush.stunts:top() == 0, "too quick, and it counted")
		through(s, l, 1, 0, function(e, m, h, t)
			return e, m .. "1", h, t
		end)
		through(s, l, 1, 0, function(e, m, h, t)
			return "out", string.rep("1", #l.gems.out), "f", t
		end)
		assert(#s.rush.stunts:top() == 0, "it counted")
	end)

	test("gem rush: each medal pays once a week, and the first Gold gives the canary", function()
		local w = WEEK
		local l = Rush.layout(w)
		local s, paid, sq, clock = server(w)
		local function finish(share)
			local run = Rush.run(l)
			run.score = math.floor(l.best * share)
			return s.rush:finish(7, "Rider", run)
		end
		local a = finish(0.3)
		assert(a.medal == 1 and a.coins == 5000 and a.gems == 0 and a.beat and a.place == 1 and not a.first)
		local b = finish(0.25)
		assert(b.coins == 0 and not b.beat and #paid == 1)
		local c = finish(0.9)
		assert(c.medal == 3 and c.coins == 30000 and c.gems == 100 and c.first)
		local d = finish(0.95)
		assert(d.coins == 0 and d.gems == 0 and not d.first and d.beat and #paid == 2)
		assert(s.rush:legend(7))
		local kept = Rush.decode(Rush.encode(s.rush:kept(7), w), w)
		assert(kept.medal == 3 and kept.gold and kept.best == d.score)
		-- Monday: all of it again, but the canary's already theirs.
		clock.t += 604800
		assert(s.rush:kept(7).medal == 0 and Rush.decode(Rush.encode(kept, w), w + 1).medal == 0)
		l = Rush.layout(w + 1)
		local e = finish(0.9)
		assert(e.coins == 35000 and e.gems == 100 and not e.first and e.place == 1)
		-- (It couldn't be paid: still to be won.)
		clock.t += 604800
		l = Rush.layout(w + 2)
		s.opts.pay = function()
			return false
		end
		assert(finish(0.9).coins == 0 and s.rush:kept(7).medal == 0 and sq.state[7][Rush.GOLD_KEY] == 1)
	end)

	test("gem rush: what the server says, the client reads", function()
		local r = { score = 5210, medal = 3, coins = 35000, gems = 100, first = true, best = 5210, beat = true, place = nil }
		assert(GemRush.say(r) == "end|5210|3|35000|100|1|5210|1|0")
	end)
end
