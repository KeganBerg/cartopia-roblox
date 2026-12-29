--!nocheck
-- Tests for the Breakaway (shared/Breakaway, server/Breakaway): its ways are whole and on the ground,
-- a chase can be won in the car its place takes and not in a much slower one, one link a day, the last
-- chase's leap and hold, and that nobody's chase is anybody else's.

local B = require("../src/shared/Breakaway")
local Server = require("../src/server/Breakaway")
local Landscape = require("../src/shared/Landscape")

local DAY = 20000
local DT = 0.1

-- A driver after it: along its way at a share of what their car can do, seeing it as the server does.
local function driver(k, pi, skill)
	return { k = k, pi = pi, skill = skill, s = 0, v = 0, gone = false }
end
local function drive(d, S, dt)
	local w = B.way(d.k)
	-- (Which way round it is from here: ahead or, doubled back, behind.)
	local ahead = (S.s - d.s) * S.dir
	local dir = if math.abs(S.s - d.s) < 30 then S.dir elseif S.s > d.s then 1 else -1
	local want = B.limitAt(w, d.s, d.pi) * d.skill
	if math.abs(S.s - d.s) < 14 then
		want = math.min(want, S.v)
	end
	if dir ~= (d.dir or dir) then
		d.v = 0 -- (turning round)
		d.turn = 1.2
	end
	d.dir = dir
	if (d.turn or 0) > 0 then
		d.turn -= dt
		return
	end
	d.v += math.clamp(want - d.v, -120 * dt, 40 * dt)
	d.s += d.v * dir * dt
end
local function carOf(d, more)
	local w = B.way(d.k)
	local x, y, z = B.at(w, d.s)
	local c = { x = x, y = y, z = z, speed = math.max(10, d.v), driving = true }
	for k, v in more or {} do
		c[k] = v
	end
	return c
end
local function at(k, s)
	local S = Server.new((k - 1) * B.DWELL)
	S.s, S.lo, S.hi = s or 0, s or 0, s or 0
	return S
end
-- One chase with one driver: how it ended, and how long it took.
local function chase(k, pi, skill, s, st)
	local S = at(k, s)
	local d = driver(k, pi, skill)
	d.s, d.v = S.s - 80, 60
	local now = (k - 1) * B.DWELL
	for i = 1, 2400 do
		now += DT
		drive(d, S, DT)
		for _, o in S:step(DT, now, { [1] = carOf(d) }, { [1] = st or {} }, DAY) do
			local op = o[2].op
			if op == "link" or op == "away" or op == "dry" then
				return op, i * DT, S, d, now
			end
		end
	end
	return "never", 240
end

return function(test)
	test("breakaway: each way round is whole, on the ground, and has its tricks", function()
		assert(#B.PLACES == 5)
		for k, p in B.PLACES do
			local w = B.way(k)
			assert(w.closed and w.len > 3000, `{p.id}: {w.len} studs`)
			local most = 0
			for i = 1, #w.x do
				local j = i % #w.x + 1
				most = math.max(most, math.sqrt((w.x[i] - w.x[j]) ^ 2 + (w.z[i] - w.z[j]) ^ 2))
				assert(w.y[i] == w.y[i], `{p.id}: no ground at {i}`)
			end
			assert(most < 40, `{p.id}: a gap of {most}`)
			local seen = {}
			for _, m in w.marks do
				seen[m.what] = true
			end
			assert(p.id ~= "farms" or (seen.corn and seen.leap), "no corn or ditches")
			assert(p.id ~= "snowcrest" or seen.ice, "no ice")
			assert(p.id ~= "badlands" or seen.jump, "no canyon")
			-- Its weave never jumps, start to end, and stays on a street.
			local before = B.weave(k, w, -2)
			for s = 0, w.len, 2 do
				local o = B.weave(k, w, s)
				assert(math.abs(o - before) < 1 and math.abs(o) < 8, `{p.id}: weaves {before} to {o} at {s}`)
				before = o
			end
		end
	end)

	test("breakaway: it drives on from each place to the next along the world's roads", function()
		for k in B.PLACES do
			local w = B.road(k, 1200)
			assert(#w.x > 4 and w.len > 300, `{k}: {w.len}`)
			local x, _, z = B.at(w, w.len)
			local tx, _, tz = B.at(B.way(k % 5 + 1), 0)
			assert(math.sqrt((x - tx) ^ 2 + (z - tz) ^ 2) < 40, `{k}: ends off the next way`)
			assert(B.road(k, 1200) == w, "worked out twice")
			assert(w.len / B.TRAVEL < 120, "too long on the road")
		end
		for t = 0, 3000, 600 do
			local k, untilAt = B.due(t + 1)
			assert(k == t // 600 % 5 + 1 and untilAt == t + 600)
		end
	end)

	test("breakaway: a fair drive in the car each place takes wins its link; a far slower car can't", function()
		for k, p in B.PLACES do
			for _, s in { 0.1, 0.45, 0.8 } do
				local from = math.floor(B.way(k).len * s)
				local got, took = chase(k, p.pi, 0.93, from)
				assert(got == "link", `{p.id} from {from} in a {p.pi}: {got} after {took}`)
				assert(took >= B.TANK - 1 and took < 150, `{p.id}: {took} s`)
				local slow, t2 = chase(k, p.pi - 30, 0.9, from)
				assert(slow == "away", `{p.id} from {from} in a {p.pi - 30}: {slow} after {t2}`)
			end
		end
	end)

	test("breakaway: one link a day, one from each place, then the last chase, then once a day", function()
		local st = {}
		assert(B.chaseFor(st, 1, DAY) == "link")
		st[B.linkKey(1)], st[B.DAY_KEY] = 1, DAY
		assert(select(2, B.chaseFor(st, 2, DAY)) == "today")
		assert(B.chaseFor(st, 2, DAY + 1) == "link")
		assert(select(2, B.chaseFor(st, 1, DAY + 1)) == "have")
		for k = 2, 5 do
			st[B.linkKey(k)] = 1
		end
		assert(B.chaseFor(st, 3, DAY) == "final")
		st[B.WON_KEY], st[B.AGAIN_KEY] = 1, DAY
		assert(select(2, B.chaseFor(st, 3, DAY)) == "again")
		assert(B.chaseFor(st, 3, DAY + 1) == "final")
		local back = B.decode(B.encode(st))
		for key, v in st do
			assert(back[key] == v, `{key}: {back[key]} not {v}`)
		end
		assert(next(B.decode(nil)) == nil and next(B.decode("junk")) == nil)
		-- Kegan's numbers.
		assert(B.LINK_PAY.coins == 15000 and B.LINK_PAY.gems == 150)
		assert(B.PRIZE.coins == 700000 and B.PRIZE.gems == 7000 and B.PRIZE.car == "breakaway")
		assert(B.AGAIN_PAY.coins == 2500 and B.AGAIN_PAY.gems == 10 and B.DWELL == 600 and B.LOSE == 8 and B.HOLD == 15)
	end)

	local function all()
		local st = {}
		for k = 1, 5 do
			st[B.linkKey(k)] = 1
		end
		return st
	end

	test("breakaway: the last chase: run dry, leap in, hold it on the road for fifteen seconds", function()
		local got, _, S, d, now = chase(1, 105, 0.95, 4000, all())
		assert(got == "dry", got)
		d.s = S.s - 10 * S.dir
		assert(not S:leap(2, carOf(d), now), "someone else's leap")
		assert(S:leap(1, carOf(d), now) and S:holding(1))
		assert(not S:leap(1, carOf(d), now), "twice")
		local won, held = false, 0
		for _ = 1, 400 do
			now += DT
			d.v = 60
			d.s += 60 * DT
			for _, o in S:step(DT, now, { [1] = carOf(d, { riding = true }) }, { [1] = all() }, DAY) do
				won = won or o[2].op == "won"
			end
			if won then
				break
			end
			held += DT
		end
		assert(won and held > 14 and held < 16, `won {won} after {held}`)
		assert(S.mode == "gone")
		-- A minute later it's loose again.
		S:step(DT, now + 30, {}, {}, DAY)
		assert(S.mode == "gone")
		S:step(DT, now + B.GONE + 1, {}, {}, DAY)
		assert(S.mode == "roam", S.mode)
	end)

	test("breakaway: off the road or too slow, it throws you, and you can leap again", function()
		local got, _, S, d, now = chase(2, 105, 0.95, 9000, all())
		assert(got == "dry", got)
		d.s = S.s
		assert(S:leap(1, carOf(d), now))
		local thrown = false
		for i = 1, 100 do
			now += DT
			local c = carOf(d, { riding = true, speed = 5 })
			for _, o in S:step(DT, now, { [1] = c }, { [1] = all() }, DAY) do
				thrown = thrown or o[2].op == "thrown"
			end
			if thrown then
				assert(i * DT > 3, "thrown before it's even moving")
				break
			end
		end
		assert(thrown and S.mode == "bolt" and S.chases[1].dry)
		d.s = S.s
		assert(S:leap(1, carOf(d), now), "no second go")
	end)

	test("breakaway: two after it each earn their own; one's leap keeps the other's tank", function()
		local S = at(1, 6000)
		local now = 0
		local a, b = driver(1, 60, 0.95), driver(1, 60, 0.95)
		a.s, b.s, a.v, b.v = 5930, 5910, 60, 60
		local won = {}
		for _ = 1, 1500 do
			now += DT
			drive(a, S, DT)
			drive(b, S, DT)
			for _, o in S:step(DT, now, { [1] = carOf(a), [2] = carOf(b) }, { [1] = if won[1] then { [B.DAY_KEY] = DAY } else {}, [2] = if won[2] then { [B.DAY_KEY] = DAY } else {} }, DAY) do
				if o[2].op == "link" then
					won[o[1]] = true
				end
			end
		end
		assert(won[1] and won[2], "both should have a link")
		-- Someone with nothing to win here doesn't set it off.
		local T = at(1, 6000)
		a.s = 5960
		local why
		for _, o in T:step(DT, now, { [1] = carOf(a) }, { [1] = { [B.DAY_KEY] = DAY } }, DAY) do
			why = why or o[2].why
		end
		assert(why == "today" and T.mode == "roam")
		-- A racer isn't in it, nor someone in a tunnel far under it.
		T = at(1, 6000)
		T:step(DT, now, { [1] = carOf(a, { busy = true }) }, { [1] = {} }, DAY)
		assert(T.mode == "roam")
		local c = carOf(a)
		c.y -= 120
		T:step(DT, now, { [1] = c }, { [1] = {} }, DAY)
		assert(T.mode == "roam")
		-- Kept for whoever was still running it down when it's caught.
		local U = at(1, 6000)
		U.chases = { [1] = { what = "final", fuel = 60, far = 0, dry = 20, gap = 5 }, [2] = { what = "link", fuel = 41, far = 0, gap = 40 } }
		U.mode = "bolt"
		a.s = 6000
		assert(U:leap(1, carOf(a), now))
		U.hold.t = 14.95
		U:step(DT, now + 1, { [1] = carOf(a, { riding = true, speed = 60 }), [2] = carOf(b) }, { [1] = all(), [2] = {} }, DAY)
		assert(U.mode == "gone" and U.kept[2].fuel == 41)
	end)

	test("breakaway: it pulls over for a car coming at it, and back after; never by a ditch", function()
		local w = B.way(1)
		for _, off in { 0, 3, -3, 8, -8 } do
			local S = at(1, 6000)
			S.mode, S.chases = "bolt", { [2] = { what = "link", fuel = 0, far = 0, gap = 50 } }
			local x, y, z, dx, dz = B.at(w, 6110)
			local car = { x = x - dz * off, y = y, z = z + dx * off, vx = 0, vz = 0, speed = 0, driving = true, busy = true }
			local near, most = math.huge, 0
			for i = 1, 60 do
				S.spunAt = i * DT
				S.v = math.max(S.v, 60)
				S:step(DT, i * DT, { [1] = car }, { [1] = {} }, DAY)
				local bx, _, bz = S:where()
				near = math.min(near, math.sqrt((bx - car.x) ^ 2 + (bz - car.z) ^ 2))
				most = math.max(most, math.abs(S.side))
			end
			assert(near > 8.5, `{off}: only {near} from its middle to theirs`)
			assert(most <= Server.ROOM.country, `{off}: {most} off its line`)
			assert(S.side == 0, `{off}: it never went back`)
		end
		local f = B.way(2)
		for _, m in f.marks do
			if m.what == "leap" then
				local S = at(2, m.s - 60)
				local x, y, z = B.at(f, m.s - 10)
				assert(S:pull(DT, { [1] = { x = x, y = y, z = z, speed = 0, driving = true } }) == 0)
			end
		end
	end)

	test("breakaway: it moves on when its time's up, but not from under a chase", function()
		local S = at(1, 0)
		local now, modes = 0, {}
		for _ = 1, 8000 do
			now += DT
			S:step(DT, now, {}, {}, DAY)
			modes[S.mode] = true
		end
		assert(modes.travel and S.k == 2 and S.mode == "roam", `{S.k} {S.mode}`)
		local T = at(1, 3000)
		T.next = 0
		T.chases = { [1] = { what = "link", fuel = 5, far = 0, gap = 50 } }
		local d = driver(1, 60, 1)
		d.s = 2960
		T:step(DT, 700, { [1] = carOf(d) }, { [1] = {} }, DAY)
		assert(T.mode == "bolt" and T.k == 1)
	end)
end
