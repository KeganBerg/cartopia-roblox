--!nocheck
-- Mount Ember's eruptions (shared/Eruption, server/Eruption): the week by New York's clock, summer and
-- winter; a car at the run's one speed gets down ahead of the lava, and further ahead by the old lava
-- tongues; the server watches every run for itself; and each medal pays once a week, as Kegan approved.
local E = require("../src/shared/Eruption")
local EK = require("../src/shared/EruptionKit")
local F = require("../src/shared/CarFeel")
local Homes = require("../src/shared/Homes")
local Island = require("../src/shared/Island")
local Places = require("../src/shared/Places")
local Races = require("../src/shared/IslandRaces")
local Server = require("../src/server/Eruption")

local NOON = 1798304400 -- Saturday, December 26, 2026, 12:00 in New York

-- A driver: down the road from the line, looking ahead and braking for the bends. boost, cut (takes the
-- tongues that are crusted over). each(x, y, z, t): every step. The seconds taken, and the closest the lava got.
local function drive(boost, cut, each)
	local x, _, z, dx, dz = E.at(-9)
	local yaw, s, t, d, close, cuts = math.atan2(-dx, -dz), F.new(), 0, -9, math.huge, 0
	local on = nil
	while t < 150 do
		local tx, _, tz = E.at(d + 8 + math.abs(s.speed) * 0.33)
		if cut and not on then
			for _, c in E.CHUTES do
				if d > c.d - 8 and d < c.d + 20 and E.chute(c, t + 0.5) == "crust" then
					on = c
					cuts += 1
				end
			end
		end
		if on then
			tx, _, tz = E.at(on.to + 6)
		end
		local e = (math.atan2(-(tx - x), -(tz - z)) - yaw + math.pi) % (2 * math.pi) - math.pi
		local _, _, _, ax, az = E.at(d + 10 + s.speed * 0.8)
		local _, _, _, bx, bz = E.at(d)
		local turn = math.acos(math.clamp(ax * bx + az * bz, -1, 1))
		local most = if on then 22 elseif turn > 0.5 then 25 elseif turn > 0.25 then 34 else 99
		if cut and not on then
			for _, c in E.CHUTES do
				if d > c.d - 34 and d < c.d and E.chute(c, t + 1) ~= "old" then
					most = 24
				end
			end
		end
		s = F.step(s, 1 / 60, if s.speed > most + 2 then -1 elseif s.speed > most then 0 else 1, math.clamp(-e * 3.2, -1, 1), boost and most > 60, E.MEDIUM)
		yaw -= s.turn / 60
		x -= math.sin(yaw) * s.speed / 60
		z -= math.cos(yaw) * s.speed / 60
		t += 1 / 60
		local y
		if on then
			local bx2, by, bz2 = E.at(on.to)
			y = by
			if (x - bx2) ^ 2 + (z - bz2) ^ 2 < 14 ^ 2 then
				d, on = on.to, nil
			end
		else
			local best, at = math.huge, d
			for k = -10, 20 do
				local px, _, pz = E.at(d + k)
				local q = (px - x) ^ 2 + (pz - z) ^ 2
				if q < best then
					best, at = q, d + k
				end
			end
			d = at
			local _, roadY = E.at(d)
			y = roadY
		end
		close = math.min(close, d - E.front(t))
		if each and each(x, y, z, t) then
			break
		end
		if d >= E.FINISH + 8 then
			break
		end
	end
	return t, close, cuts
end

local function sideQuests()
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
local function server(at)
	local clock, paid, sq = { t = at }, {}, sideQuests()
	local s = Server.new({ sideQuests = sq, pay = function(_, coins, gems)
		table.insert(paid, { coins, gems })
		return true
	end, time = function()
		return clock.t
	end })
	return s, clock, paid, sq
end

return function(test)
	test("eruption: wakes over New York's week and blows on Saturday at noon, summer and winter", function()
		assert(E.weekend(E.week(NOON)) == NOON, "December's isn't at noon")
		local july = 1783180800 -- Saturday, July 4, 2026, 12:00 in New York
		assert(E.weekend(E.week(july)) == july, "July's isn't at noon")
		assert(E.week(NOON - 5.5 * 86400 + 1) == E.week(NOON) and E.week(NOON - 5.5 * 86400 - 1) == E.week(NOON) - 1, "a week doesn't start on Monday")
		local last = -1
		for h = 0, 131 do
			local l = E.level(NOON - 5.5 * 86400 + h * 3600)
			assert(l >= last, "it calms down again")
			last = l
		end
		assert(E.level(NOON) == 1 and E.state(NOON - 61).phase == "calm" and E.state(NOON - 30).phase == "warn" and E.state(NOON + 5).phase == "on")
	end)

	test("eruption: blows again every 20 minutes till Sunday's midnight, and never twice at once", function()
		local from, to = E.weekend(E.week(NOON))
		local at, n, was = E.next(from - 100), 0, nil
		while at < to do
			assert(at + E.OVER <= to, "one runs on into Monday")
			if was then
				assert(at - was >= 1200 and at - was <= 1800, `{at - was} s between two`)
			end
			was, n = at, n + 1
			at = E.next(at + E.OVER + 1)
		end
		assert(n >= 100, `only {n} in a weekend`)
		assert(at == E.weekend(E.week(NOON) + 1), "then it's not next Saturday's")
		for _, w in E.WAVES do
			local go = E.nextWave(NOON + w - 20)
			assert(go == NOON + w, "a wave can't be joined")
		end
	end)

	test("eruption: every car's whole inside its start box, all pointing one way, clear of the rest", function()
		local Shapes = require("../src/shared/CarShape") :: any
		local wide, long = 0, 0
		local B = E.BOX
		for id, c in Shapes do
			assert(c[1] + 0.4 <= B.wide - 2 * B.paint, `{id} is {c[1]} wide: it covers its box's paint`)
			assert(c[3] + B.nose + 0.4 <= B.long, `{id} is {c[3]} long: it sticks out of its box`)
			wide, long = math.max(wide, c[1]), math.max(long, c[3])
		end
		-- The widest abreast, the longest nose to tail: room between them still.
		assert(2 * B.side - wide > 3 and B.apart - long > 4, "no room between two cars")
		assert(2 * B.side - B.wide > 1 and B.apart - B.long > 2, "the boxes touch")
		local _, _, _, hx, hz = E.at(B.front)
		for i = 1, E.SLOTS do
			local d, u = E.slot(i)
			assert(E.onGrid(d) and d < 0 and d - B.long > E.LIP + 10, `box {i} is at {d}`)
			assert(math.abs(u) + B.wide / 2 < E.GRID_HALF - 0.6, `box {i} is painted over the road's edge line`)
			for back = 0, B.long, 2 do
				local _, _, _, dx, dz = E.at(d - back)
				assert(dx * hx + dz * hz > 0.99995, `the road bends in box {i}, {back} back`)
			end
		end
	end)

	test("eruption: a full wave sends the next one down to the wave after, never into a taken box", function()
		local run = setmetatable({ down = {}, tried = {}, long = { [1] = 21.7, [3] = 12 } }, { __index = Server })
		local waves = #E.WAVES
		for uid = 1, E.SLOTS * waves do
			local go = run:join(uid, NOON - 30)
			assert(go == NOON + E.WAVES[(uid - 1) // E.SLOTS + 1], `{uid} is down for {go}`)
		end
		assert(run:join(99, NOON - 30) == nil and run.down[99] == nil, "one too many")
		assert(run:join(2, NOON - 30) == NOON, "asking twice loses the place")
		local order = run:called(NOON - 5)
		assert(#order == E.SLOTS and order[1][1] == 3 and order[E.SLOTS][1] == 1, "the longest car isn't at the back")
		-- Caught, and down again: somebody who's had no go yet takes their place, and they go a wave later.
		local s = setmetatable({ down = {}, tried = {}, runs = {}, long = {} }, { __index = Server })
		local t = NOON + 20
		for uid = 1, E.SLOTS do
			s:begin(uid, NOON, 0, 0)
			assert(s:again(uid, t) == NOON + E.WAVES[2], "not down again")
		end
		local go, moved, to = s:join(50, t)
		assert(go == NOON + E.WAVES[2] and moved == 1 and to == NOON + E.WAVES[3], `{go} {moved} {to}`)
		go, moved = s:join(1, t)
		assert(go == NOON + E.WAVES[3] and moved == nil, "a repeat try pushed somebody out")
		-- (Everything full of first-timers: nobody's moved.)
		for uid = 51, 50 + 2 * E.SLOTS do
			s:join(uid, t)
		end
		assert(s:join(99, t) == nil, "pushed a first-timer out")
		assert(E.after(t) == NOON + 1800, "the next eruption's at half past")
		-- (Asking just as a wave's cars are being put on the line: the wave after.)
		local late = setmetatable({ down = {}, tried = {}, runs = {}, long = {} }, { __index = Server })
		late:join(1, NOON - 30)
		for k = 65, 1, -1 do
			late:called(NOON - k / 10)
			assert(late:join(2, NOON - k / 10) == NOON + E.WAVES[2], `into a taken box {k / 10} s before`)
			late.down[2] = nil
		end
	end)

	test("eruption: every screen counts the places left", function()
		local s = setmetatable({ down = {}, tried = {}, runs = {}, long = {} }, { __index = Server })
		local t = NOON - 30
		local go, left, all = E.free(s:places(t), t, true)
		assert(go == NOON and left == E.SLOTS and all == 3 * E.SLOTS, "not all free")
		s:join(1, t)
		go, left, all = E.free(s:places(t), t, true)
		assert(go == NOON and left == E.SLOTS - 1 and all == 3 * E.SLOTS - 1, "one's gone")
		for uid = 2, E.SLOTS do
			s:join(uid, t)
		end
		go, left = E.free(s:places(t), t, true)
		assert(go == NOON + E.WAVES[2] and left == E.SLOTS, "a full wave's still offered")
		for uid = E.SLOTS + 1, 3 * E.SLOTS do
			s:join(uid, t)
		end
		go, left, all = E.free(s:places(t), t, true)
		assert(go == nil and left == 0 and all == 0, "full, and it doesn't say")
		-- (A first-timer can have the place of somebody who's had a go; somebody else who has can't.)
		s.tried[1] = NOON
		assert(E.free(s:places(t), t, true) == NOON and E.free(s:places(t), t, false) == nil, "first-timers")
	end)

	test("eruption: each car in the car park has a space of its own, clear of what stands there", function()
		local Ember = require("../src/shared/IslandEmber") :: any
		local P = Island.EMBER_PARK
		local cars = {}
		for i = 1, #E.PARK do
			local at = E.parkAt(cars)
			local x, _, z = E.parking(at)
			for _, c in cars do
				assert(math.abs(c.u - E.PARK[at][1]) > 10.15 or math.abs(c.v - E.PARK[at][2]) > 15.6, `{i} cars in, two in one space`)
			end
			table.insert(cars, { x = x, z = z, u = E.PARK[at][1], v = E.PARK[at][2] })
		end
		for _, s in Ember.spots() do
			if s.kind == "emberpark" then
				for _, p in s.make() do
					local long = math.max(p.w, p.d)
					if p.y + p.h / 2 > P.y + 0.7 and p.y - p.h / 2 < P.y + 8 and long < 30 then
						for _, c in cars do
							assert(math.abs(p.u - c.u) > 4.6 + math.min(p.w, p.d) / 2 or math.abs(p.v - c.v) > 8.2 + math.min(p.w, p.d) / 2, `a {p.n} stands in the space at {c.u}, {c.v}`)
						end
					end
				end
			end
		end
	end)

	test("eruption: a clean drive beats the lava; Gold takes boost and nerve; a tongue saves seconds", function()
		local slow, close = drive(false, false)
		assert(close > 0, "a clean drive's caught")
		assert(E.medal(E.lead(slow)) >= 1, `a clean drive takes {slow} s`)
		local quick = drive(true, false)
		assert(E.medal(E.lead(quick)) == 3, `Gold can't be won: {E.lead(quick)} s ahead`)
		assert(E.medal(E.lead(E.REACH - 1)) == 1, "a narrow escape isn't Bronze")
		local short, _, cuts = drive(true, true)
		assert(cuts >= 1, "no tongue's ever cold when a car comes by")
		assert(short < quick - 1, `the tongues save {quick - short} s over {cuts}`)
		assert(short > E.LEAST, `{short} s is quicker than the server believes`)
	end)

	test("eruption: the tongues go from one leg to the next below, miss no gate, and burn before and after", function()
		for _, c in E.CHUTES do
			assert(c.a[2] > c.b[2] + 6, "one isn't downhill")
			for _, g in E.GATES do
				assert(g[4] <= c.d + 6 or g[4] >= c.to - 6, `the gate at {g[4]} is on the bend a tongue skips`)
			end
			assert(E.chute(c, -5) == "old" and E.chute(c, c.from - 1) == "fire" and E.chute(c, (c.from + c.till) / 2) == "crust" and E.chute(c, c.till + 1) == "fire")
			local x, y, z = E.chuteAt(c, 0.5)
			assert(E.onChute(x, y + 2, z) == c and E.inWay(x, z, 0), "nobody's ever on it")
		end
	end)

	test("eruption: rocks land ahead of the lava, never on a bend, and always leave a way by", function()
		for w = 0, 5 do
			local go = NOON + w * 120
			local rocks = E.rocks(go)
			assert(#rocks >= 8, `only {#rocks} rocks`)
			for i, q in rocks do
				assert(q.d > E.front(q.t) + 40, "one lands in the lava")
				assert(E.HALF + math.abs(q.u) - q.r > 5.5, "one shuts the road")
				for j = 1, i - 1 do
					assert(math.abs(rocks[j].d - q.d) > 40 or math.abs(rocks[j].t - q.t) > E.LIES, "two lie side by side")
				end
			end
		end
	end)

	test("eruption: the server sees a whole run home and says how far ahead it was", function()
		local s = server(NOON)
		local go = s:join(7, NOON - 30)
		assert(go == NOON and #s:called(NOON - 10) == 0, "called too soon")
		local c = s:called(NOON - 5)
		assert(#c == 1 and c[1][1] == 7 and #s:called(NOON - 4) == 0, "not called once")
		local x, y, z = E.at(-9)
		s:begin(7, go, x, z)
		assert(s:racing(7))
		s:step({ [7] = { x = x, y = y, z = z, driving = true } }, NOON - 1)
		local out, last = nil, 0
		local took = drive(true, false, function(cx, cy, cz, t)
			if t - last >= 0.1 then
				last = t
				local r = s:step({ [7] = { x = cx, y = cy, z = cz, driving = true } }, NOON + t)
				if #r > 0 then
					out = r[1]
					return true
				end
			end
			return false
		end)
		assert(out and out[2] == "home", `the run ended "{out and out[2]}" after {took} s`)
		assert(math.abs(out[3] - took) < 1.5 and not s:racing(7))
	end)

	test("eruption: stood still it's caught; out of the car, off the road or flown down, the run's over", function()
		local x, y, z = E.at(60)
		local function run(move, till)
			local s = server(NOON)
			local lx, _, lz = E.at(-9)
			s:begin(7, NOON, lx, lz)
			for t = -1, till, 0.1 do
				local r = s:step({ [7] = move(t) }, NOON + t)
				if #r > 0 then
					return r[1][2], t
				end
			end
			return nil
		end
		local ax, ay, az = E.at(-9)
		assert(run(function()
			return { x = ax, y = ay, z = az, driving = true }
		end, 20) == "caught")
		assert(run(function()
			return { x = ax, y = ay, z = az, driving = false }
		end, 5) == "car")
		assert(run(function()
			return nil
		end, 5) == "car", "gone from the game")
		local fx, fy, fz = E.at(E.FINISH)
		local how, when = run(function(t)
			return if t < 3 then { x = ax, y = ay, z = az, driving = true } else { x = fx, y = fy, z = fz, driving = true }
		end, 120)
		assert(how == "warp" or how == "caught", `straight to the finish: {how} at {when}`)
		local _ = x + y + z
	end)

	test("eruption: medals pay once a week, the first Gold brings the lamp, an escape's kept for good", function()
		local s, clock, paid = server(NOON + 60)
		local e = s:finish(7, "A", E.REACH - 3)
		assert(e.medal == 1 and e.coins == 5000 and e.gems == 0 and e.out and not e.first)
		e = s:finish(7, "A", E.REACH - 20)
		assert(e.medal == 3 and e.coins == 30000 and e.gems == 100 and e.first and not e.out, "silver and gold together")
		e = s:finish(7, "A", E.REACH - 21)
		assert(e.coins == 0 and e.gems == 0 and not e.first and e.best == 2100 and #paid == 2, "paid twice in a week")
		local k = s:kept(7)
		assert(k.medal == 3 and k.escaped and k.gold)
		local week = E.week(clock.t)
		local back = E.decode(E.encode(k, week), week)
		assert(back.medal == 3 and back.best == k.best and back.escaped and back.gold)
		assert(E.decode(E.encode(k, week), week + 1).medal == 0, "last week's medal still shows")
		clock.t += 7 * 86400
		e = s:finish(7, "A", E.REACH - 20)
		assert(e.coins == 35000 and e.gems == 100 and not e.first and not e.out, "a new week doesn't pay")
		local lamp = Homes.item("bottled-ember")
		assert(lamp and lamp.earn, "the lamp's for sale")
	end)

	test("eruption: the Hillclimb's shut while it blows, and Mount Ember's on the Warp map once found", function()
		assert(Races.shut(Races.get("ember"), NOON + 10) and not Races.shut(Races.get("ember"), NOON - 3600))
		assert(not Races.shut(Races.get("coast") or Races.LIST[1], NOON + 10) or (Races.get("coast") or Races.LIST[1]).id == "ember", "another race shuts too")
		local p, s = Places.get("mountember"), Places.spot("mountember")
		assert(p.warp and s and Places.FINDABLE.mountember)
		local d, _, off = E.where(s.x, s.y, s.z)
		assert(d < E.LIP - 12 or off > E.HALF + 5, "you're warped into the lava's way")
		assert(math.abs(s.dx ^ 2 + s.dz ^ 2 - 1) < 0.01)
	end)

	test("eruption: everything new stands clear of the road, and Tavi's needle is each player's own", function()
		for i, b in EK.boards do
			local d = math.huge
			for _, u in { -EK.BOARD.w / 2 - 0.7, EK.BOARD.w / 2 + 0.7 } do
				local x, z = EK.world(b, u, 0)
				for _, q in E.PATH do
					d = math.min(d, math.sqrt((q.x - x) ^ 2 + (q.z - z) ^ 2))
				end
			end
			assert(d > E.HALF + 0.5, `board {i} is {d} from the road's middle`)
		end
		local seen = {}
		for uid = 1, 40 do
			local b = E.beat(uid, 2973)
			assert(#b == E.BEATS)
			for _, k in b do
				assert(k == 1 or k == 2 or k == 3)
			end
			seen[table.concat(b)] = true
		end
		local n = 0
		for _ in seen do
			n += 1
		end
		assert(n > 25, `only {n} patterns in 40 players`)
		assert(Island.EMBER_PARK.wide / 2 > math.abs(EK.TAVI.u), "Tavi's off the car park")
	end)

	test("eruption: the card calls from the minute before till there's no wave left to catch", function()
		local at = E.next(1798304448)
		for _, q in { { -61, false }, { -59, true }, { 0, true }, { 200, true }, { 216, false }, { 400, false } } do
			assert(E.calls(at + q[1]) == q[2], `{q[1]} s from it`)
		end
		-- (Long enough, once there, to drive to the line and put your name down.)
		assert(E.WAVES[#E.WAVES] - 215 >= 20)
	end)
end
