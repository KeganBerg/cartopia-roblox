--!nocheck
-- The Temple of the Stone Serpent's puzzles (shared/Serpent): every player's own can be solved, none is
-- solved already, and the rules are what the rooms say.
local S = require("../src/shared/Serpent")

return function(test)
	local ids = {}
	for k = 1, 60 do
		table.insert(ids, 1000 + k * 7919 * 131)
	end
	table.insert(ids, 1)
	table.insert(ids, 9999999999)
	table.insert(ids, 0)

	test("serpent: rooms are saved in order, and read back", function()
		assert(#S.ROOMS == 7)
		local saved = { ["serpent.walls"] = 1, ["serpent.idol"] = 1, ["serpent.cisterns"] = 1 }
		assert(S.fromState(saved).done == 2, "a room can't be skipped")
		local s = S.decode(S.encode({ done = 5, out = true }))
		assert(s.done == 5 and s.out)
		assert(S.decode(nil).done == 0 and not S.decode("").out)
	end)

	test("serpent: the walls always leave a side free, and warn before every strike", function()
		for _, id in { 1, 77, 1234567 } do
			for k = 1, S.WALLS do
				local lit = 0
				local was = { 0, 0 }
				local left, right = 0, 0
				for f = 0, 60 * 30 do
					local a, b, eyes = S.wallAt(id, k, 1e6 + f / 60)
					assert(a == 0 or b == 0, "both sides out at once")
					lit = if eyes ~= 0 then lit + 1 / 60 else lit
					if f > 0 and ((a > 0 and was[1] == 0) or (b > 0 and was[2] == 0)) then
						assert(eyes == (if a > 0 then -1 else 1), "the wrong eyes")
						if f > 200 then
							assert(lit > 1, `only {lit} s of warning`)
						end
					end
					if a == 1 then left += 1 end
					if b == 1 then right += 1 end
					if eyes == 0 then lit = 0 end
					was = { a, b }
				end
				assert(left > 100 and right > 100, "one side never strikes")
			end
		end
	end)

	test("serpent: the heavy stone can always be found in two weighings", function()
		for _, id in ids do
			local h = S.heavy(id, 0)
			assert(h >= 1 and h <= 9)
			local a = S.weigh(h, { 1, 2, 3 }, { 4, 5, 6 })
			local three = if a < 0 then { 1, 2, 3 } elseif a > 0 then { 4, 5, 6 } else { 7, 8, 9 }
			local b = S.weigh(h, { three[1] }, { three[2] })
			assert((if b < 0 then three[1] elseif b > 0 then three[2] else three[3]) == h)
		end
		local moved = 0
		for round = 1, 20 do
			moved += if S.heavy(5, round) ~= S.heavy(5, round - 1) then 1 else 0
		end
		assert(moved > 10, "a shuffle hardly moves it")
		assert(S.stones("147")[3] == 7 and S.stones("11") == nil and S.stones("a") == nil and #S.stones("") == 0)
	end)

	test("serpent: every fork has one right sign, and both branches get used", function()
		local left = 0
		for _, id in ids do
			local last
			for _, f in S.forks(id, 0) do
				assert(f.sign ~= f.wrong, "both signs the same")
				assert(f.sign ~= last, "the same sign twice running")
				last = f.sign
				left += if f.safe < 0 then 1 else 0
			end
		end
		assert(left > #ids and left < #ids * 3)
	end)

	test("serpent: the cisterns come to 4 and 4 in seven pours at best", function()
		local seen = { ["8,0,0"] = 0 }
		local ring = { S.full() }
		local best
		while #ring > 0 and not best do
			local q = table.remove(ring, 1)
			local n = seen[table.concat(q, ",")]
			if S.level(q) then
				best = n
			end
			for a = 1, 3 do
				for b = 1, 3 do
					local c = table.clone(q)
					if S.pour(c, a, b) > 0 and not seen[table.concat(c, ",")] then
						assert(c[1] + c[2] + c[3] == 8)
						seen[table.concat(c, ",")] = n + 1
						table.insert(ring, c)
					end
				end
			end
		end
		assert(best == 7 and S.POURS >= best + 4, `{best}`)
	end)

	test("serpent: every player's halls take some working out, and never shut anyone in", function()
		local few, many = math.huge, 0
		for k = 1, 25 do
			local n, open = S.hallSolve(S.halls(ids[k]))
			assert(n and open, `player {ids[k]} can be shut in`)
			few, many = math.min(few, n), math.max(many, n)
		end
		assert(few >= 5 and many <= 9, `{few} to {many} levers`)
	end)

	test("serpent: every player's heart has a way from the mouth to the seal, not open yet", function()
		for k = 1, 400 do
			local h = S.heart(k * 104729 + 3)
			local _, won = S.flow(h)
			assert(not won, "open already")
			-- (Turn each stone of the way till it joins the next.)
			local N = S.HEART
			for n, i in h.path do
				local prev, nxt = h.path[n - 1], h.path[n + 1]
				local function dir(a, b)
					return if b == a + N then 1 elseif b == a + 1 then 2 elseif b == a - N then 3 else 4
				end
				local need = { if prev then dir(i, prev) else 3, if nxt then dir(i, nxt) else 1 }
				local ok = false
				for _ = 1, 4 do
					local s = S.sides(h.stones[i])
					if s[need[1]] and s[need[2]] then
						ok = true
						break
					end
					S.turn(h, i)
				end
				assert(ok, "a stone of the way can't join it")
			end
			local _, now = S.flow(h)
			assert(now, "the way doesn't run")
		end
	end)

	-- ---- The rooms and the server ----------------------------------------------------------------
	local R = require("../src/shared/SerpentRooms")
	local Server = require("../src/server/Serpent")
	local function world()
		local sq = { state = { [5] = {} }, loaded = { [5] = true } }
		function sq.mark(self, uid, key, v)
			self.state[uid][key] = v
		end
		return Server.new({ sideQuests = sq }), sq.state[5]
	end
	local function stand(id, u, y, v)
		local p = R.at(id, u, y + 3, v)
		return p.x, p.y, p.z
	end

	test("serpent: the rooms are hollows of their own, under the valley and over the void", function()
		local list = {}
		for id, r in R.ROOMS do
			assert(r.y + r.high < -30 and r.y + r.low > -450, id)
			table.insert(list, r)
			local I, O = R.IN[id], R.OUT[id] or { u = 0, y = R.COIL.TURNS * R.COIL.RISE, v = R.COIL.V }
			assert(R.where(stand(id, I.u, I.y, I.v)) == id and R.where(stand(id, O.u, O.y, O.v)) == id, id)
		end
		for i, a in list do
			for j = i + 1, #list do
				local b = list[j]
				local apart = math.abs(a.x - b.x) >= a.half + b.half or a.z + a.z1 <= b.z + b.z0 or b.z + b.z1 <= a.z + a.z0
				assert(apart, "two rooms overlap")
			end
		end
	end)

	test("serpent: the pieces are all there, sized, and not too many", function()
		for id, r in R.ROOMS do
			local list = R.pieces(id)
			assert(#list > 400 and #list < 4600, `{id}: {#list}`)
			for _, p in list do
				assert(p.w > 0 and p.h > 0 and p.d > 0, `{id}: {p.n} has no size`)
				assert(p.u == p.u and p.y == p.y and p.v == p.v, `{id}: {p.n} is nowhere`)
				assert(math.abs(p.u) < r.half + 16 and p.v > r.z0 - 14 and p.v < r.z1 + 14, `{id}: {p.n} is outside`)
			end
		end
	end)

	test("serpent: a slab leaves room to stand, and the forks' ways stay clear", function()
		local L = R.SLAB
		assert(L.half * 2 - L.travel - 7 >= 4, "no room beside a slab")
		for i = 2, #R.SLABS do
			assert(R.SLABS[i] - R.SLABS[i - 1] - L.deep >= 4.5, "nowhere to wait between two slabs")
		end
		-- (Nothing solid in either branch, in the middle of the way, from knee to head.)
		local list = R.pieces("boulder")
		for v = 10, R.RUN.len - 4, 6 do
			for _, s in { -1, 1 } do
				local u, y = R.runU(v, s), R.runY(v)
				for _, p in list do
					if p.solid and not p.rx and math.abs(p.y - y - 4) < p.h / 2 + 1 then
						local du, dv = u - p.u, v - p.v
						local c, sn = math.cos(p.ry or 0), math.sin(p.ry or 0)
						local a, b = du * c - dv * sn, du * sn + dv * c
						assert(math.abs(a) > p.w / 2 + 1 or math.abs(b) > p.d / 2 + 1, `{p.n} blocks the run at {v}`)
					end
				end
			end
		end
	end)

	test("serpent: the server only takes a room that's really been done, in order", function()
		local s, saved = world()
		local x, y, z = stand("walls", 0, 0, R.OUT.walls.v - 5)
		s:seen(5, x, y, z, 100)
		assert(s:act(5, "done", "walls", x, y, z, 101) == nil, "too quick")
		assert(s:act(5, "done", "walls", stand("walls", 0, 0, 10)) == nil)
		assert(s:act(5, "done", "boulder", x, y, z, 120) == nil, "not that room")
		assert(s:act(5, "done", "walls", x, y, z, 120) == "open" and saved["serpent.walls"] == 1)
		local bx, by, bz = stand("boulder", 0, R.OUT.boulder.y, R.OUT.boulder.v - 5)
		s:seen(5, bx, by, bz, 200)
		assert(s:act(5, "done", "boulder", bx, by, bz, 300) == nil, "a room was skipped")
	end)

	test("serpent: weighing, swapping and pouring on the server", function()
		local s, saved = world()
		saved["serpent.walls"] = 1
		local x, y, z = stand("idol", 0, 0, 20)
		local heavy = S.heavy(5, 0)
		local ans = s:act(5, "weigh", "123|456", x, y, z, 10)
		assert(ans == `{S.weigh(heavy, { 1, 2, 3 }, { 4, 5, 6 })},2`, ans)
		assert(s:act(5, "weigh", "12|23", x, y, z, 10) == nil and s:act(5, "weigh", "1|23", x, y, z, 10) == nil)
		s:act(5, "weigh", "1|2", x, y, z, 10)
		s:act(5, "weigh", "1|2", x, y, z, 10)
		assert(s:act(5, "weigh", "1|2", x, y, z, 10) == "none")
		assert(s:act(5, "swap", tostring(heavy % 9 + 1), x, y, z, 10) == "darts")
		assert(s:look(5) == "1,0,8/0/0,0", s:look(5))
		assert(s:act(5, "swap", tostring(S.heavy(5, 1)), x, y, z, 10) == "open" and saved["serpent.idol"] == 1)
		saved["serpent.boulder"] = 1
		x, y, z = stand("cisterns", 0, 0, 20)
		assert(s:act(5, "pour", "2>3", x, y, z, 10) == "no")
		local last
		for _, m in { "1>2", "2>3", "3>1", "2>3", "1>2", "2>3", "3>1" } do
			last = s:act(5, "pour", m, x, y, z, 10)
		end
		assert(last == "4/4/0,7,open" and saved["serpent.cisterns"] == 1, last)
		assert(s:act(5, "drain", "", x, y, z, 10) == "8/0/0")
		for k = 1, S.POURS do
			last = s:act(5, "pour", if k % 2 == 1 then "1>2" else "2>1", x, y, z, 10)
		end
		assert(string.find(last, ",out") and s:look(5) == "2,0,8/0/0,0", last)
	end)

	test("serpent: the watchers catch a straight walk, and each shield hides whoever's behind it", function()
		local W = S.WATCH
		local through = 0
		for uid = 1, 60 do
			local blocks = {}
			for k, r in S.rails(uid) do
				blocks[k] = { u = r.u, v = r.v }
				assert(r.v + r.notches * W.notch + W.deep / 2 < W.len - 14, "a shield runs to the door")
			end
			assert(not S.spotted(uid, 0, 8, uid, blocks), "seen in the way in")
			local held, caught = 0, false
			for i = 0, 180 do
				held = if S.spotted(uid, 0, 9 + i * 0.8, uid * 1.7 + i * 0.05, blocks) then held + 0.05 else 0
				caught = caught or held > S.SEEN
			end
			if not caught then
				through += 1
			end
			-- At every notch there's somewhere behind the shield that's safe for as long as they like.
			for k, r in S.rails(uid) do
				for n = 0, r.notches do
					blocks[k].v = r.v + n * W.notch
					local safe = false
					for du = -5, 5 do
						local ok = true
						for t = 0, 60, 0.5 do
							if S.spotted(uid, r.u + du, blocks[k].v - 4.5, t, blocks) then
								ok = false
								break
							end
						end
						safe = safe or ok
					end
					assert(safe, `player {uid}: no shelter behind shield {k} at notch {n}`)
				end
			end
		end
		assert(through <= 6, `{through} of 60 just walked through`)
	end)

	test("serpent: the heart opens only for water that really reaches the seal", function()
		local s, saved = world()
		for _, id in { "walls", "idol", "boulder", "cisterns", "watchers", "halls" } do
			saved["serpent." .. id] = 1
		end
		local x, y, z = stand("heart", 0, 0, 60)
		s:seen(5, x, y, z, 100)
		local h = S.heart(5)
		local function digits()
			local out = {}
			for i, q in h.stones do
				out[i] = tostring(q.turn)
			end
			return table.concat(out)
		end
		assert(s:act(5, "heart", digits(), x, y, z, 120) == nil, "opened as it was")
		-- (Turned stone by stone along the way.)
		for n, i in h.path do
			local function side(j)
				return ({ [5] = 1, [1] = 2, [-5] = 3, [-1] = 4 })[j - i]
			end
			local a, b = side(h.path[n - 1] or i - 5), side(h.path[n + 1] or i + 5)
			while not (S.sides(h.stones[i])[a] and S.sides(h.stones[i])[b]) do
				S.turn(h, i)
			end
		end
		assert(s:act(5, "heart", digits(), x, y, z, 101) == nil, "too quick")
		assert(s:act(5, "heart", "4" .. string.sub(digits(), 2), x, y, z, 120) == nil)
		assert(s:act(5, "heart", digits(), x, y, z, 120) == "open" and saved["serpent.heart"] == 1)
	end)

	test("serpent: the drive out can be won at an easy pace, and a slow one is shut in", function()
		local R = require("../src/shared/SerpentRooms")
		local F = require("../src/shared/CarFeel")
		local C = R.COIL
		-- Drives the real car's steering from the lift, aiming a little way up the road round what's fallen.
		local function drive(cap)
			local s, saved = world()
			for _, q in S.ROOMS do
				saved["serpent." .. q.id] = 1
			end
			local x, y, z = stand("coil", 0, 0, 9)
			assert(s:act(5, "wake", "", x, y, z, 0) == "far")
			x, y, z = stand("coil", 14, 0, C.V)
			assert(s:act(5, "wake", "", x, y, z, 0) == "go")
			local ends = s:begin(5, 0)
			assert(s:racing(5) and s:act(5, "wake", "", x, y, z, 0) == nil)
			local u, h, v, yaw = 0, 0, C.V, C.CAR.yaw
			local car, tune, now, along, lead = F.new(), F.tune(144), 0, 0, 0
			while now < 70 do
				now += 1 / 30
				local ahead = if along < 0.5 then 0 else along + 1.6
				local off = 0
				for _, q in C.FALLEN do
					if math.abs(q[1] - (along + 2)) < 5 then
						off = -q[2] * 7
					end
				end
				local tu, _, tv = R.coilRoad(ahead, C.R + off)
				if lead < 1 then
					-- (Round the arrows on the floor first.)
					lead = math.min(1, lead + math.max(car.speed, 4) / 30 / (math.pi * C.R / 2))
					if lead < 0.86 then
						tu, tv = R.coilLead(lead + 0.14)
					end
				end
				local d = (math.atan2(tu - u, tv - v) - yaw + math.pi) % (2 * math.pi) - math.pi
				car = F.step(car, 1 / 30, if car.speed < (if lead < 1 then math.min(cap, 34) else cap) then 1 else 0, math.clamp(-d * 3, -1, 1), false, tune)
				yaw -= car.turn / 30
				u += math.sin(yaw) * car.speed / 30
				v += math.cos(yaw) * car.speed / 30
				along = math.max(along, R.coilAlong(u, h, v))
				h = along / 36 * C.RISE
				local r = math.sqrt(u * u + (v - C.V) ^ 2)
				assert(along < 0.5 or (r > C.R - C.HALF + 2 and r < C.OUTER - 2), `off the road at {along} ({r})`)
				for _, q in C.FALLEN do
					if math.abs(along - q[1]) < 0.4 then
						assert(math.abs(r - C.R - q[2] * 8.4) > 9, `into the fallen column at {q[1]}: {r}`)
					end
				end
				local x1, y1, z1 = stand("coil", u, h, v)
				local over = s:drive(5, x1, y1, z1, true, now)
				if over then
					return over, now - s.WARM, saved["serpent.out"], ends
				end
			end
			return "never", now
		end
		local over, t, out = drive(58)
		assert(over == "won" and out == 1 and t < 34, `{over} after {t}`)
		over, t, out = drive(42)
		assert(over == "won" and t < 45, `an easy pace: {over} after {t}`)
		over, t, out = drive(22)
		assert(over == "late" and not out, `slow: {over}`)
		-- Left the wheel, or taken straight to the top.
		local s, saved = world()
		for _, q in S.ROOMS do
			saved["serpent." .. q.id] = 1
		end
		s:begin(5, 0)
		local x, y, z = stand("coil", 0, 0, C.V)
		assert(s:drive(5, x, y, z, true, 1) == nil and s:drive(5, x, y, z, false, 1.1) == "left")
		s:begin(5, 0)
		local u, h, v = R.coilRoad(C.END)
		x, y, z = stand("coil", u, h, v)
		assert(s:drive(5, x, y, z, true, 1) == nil and not saved["serpent.out"], "jumped to the end")
	end)

	test("serpent: the leap clears the temple and the river, and lands in the glade", function()
		local P = require("../src/shared/ValleyPlaces")
		local V = require("../src/shared/LostValley")
		local river = false
		for i = 0, 40 do
			local x, y, z = P.leapAt(i / 40)
			local g = V.sample(x, z)
			assert(y >= g.h - 0.7, `into the ground at {i}`)
			river = river or g.river < 14
			if i < 34 and i > 6 then
				assert(y > g.h + 24, `too low over the trees at {i}: {y - g.h}`)
			end
		end
		assert(river, "the river's not under it")
		local x, y, z = P.leapAt(1)
		assert(math.abs(y - V.sample(x, z).h) < 1.5 and (x - V.GLADE.x) ^ 2 + (z - V.GLADE.z) ^ 2 < 60 ^ 2)
	end)

	test("serpent: the quest starts at Pilar or at the first room beaten, and pays once", function()
		local Quests = require("../src/shared/SideQuests")
		local SideQuests = require("../src/server/SideQuests")
		local q = Quests.byId.stoneserpent
		assert(q.prize.car == "basilisk" and q.prize.aura == "emeraldcoil" and q.prize.coins == 700000 and q.prize.gems == 7000 and q.title == S.TITLE)
		local paid = require("../src/shared/SideQuests").reward(q, 30)
		assert(paid.coins == 0 and paid.bucks == 0, "the prize is all of it, to the coin")
		for _, skip in { false, true } do
			local paid = {}
			local sq = SideQuests.new(nil, function(_, quest)
				table.insert(paid, quest.id)
				return true
			end)
			local U = 51
			sq:load(U)
			local function poll(x, y, z)
				return sq:touch(U, x, z, y, SideQuests.flags(sq.progress[U], false, false, false, false, sq.state[U]))
			end
			local a = q.steps[1]
			assert(SideQuests.watched(a.x, a.z), "the camp isn't watched")
			if not skip then
				poll(a.x + 4, a.y, a.z)
				assert(sq.progress[U].stoneserpent == 2, "Pilar didn't start it")
			end
			for i, r in S.ROOMS do
				local x, y, z = -6700, -290, 7000
				poll(x, y, z)
				assert((sq.progress[U].stoneserpent or 2) == i + 1 or (skip and i == 1), `before room {i}`)
				sq:mark(U, S.key(r.id), 1)
				poll(x, y, z)
				assert(sq.progress[U].stoneserpent == i + 2, `room {i}: step {sq.progress[U].stoneserpent}`)
			end
			assert(#paid == 0, "paid before the leap")
			sq:mark(U, S.OUT_KEY, 1)
			for _ = 1, 3 do
				poll(0, 0, 0)
			end
			assert(#paid == 1 and paid[1] == "stoneserpent" and sq.progress[U].stoneserpent == Quests.DONE, `paid {#paid} times`)
		end
	end)

	test("serpent: a rumour, a findable secret, its Warp spot at the camp, a page in the Explorer's Book", function()
		local Places = require("../src/shared/Places")
		local Book = require("../src/shared/ExplorerBook")
		local Prefs = require("../src/server/Prefs")
		local P = require("../src/shared/ValleyPlaces")
		local V = require("../src/shared/LostValley")
		local rumour, page = false, false
		for _, r in Places.RUMOURS do
			rumour = rumour or r.id == "stoneserpent"
		end
		for _, p in Book.PAGES do
			page = page or p.id == "secret:stoneserpent"
		end
		assert(rumour and page and Places.FINDABLE.stoneserpent and Prefs.FINDABLE.stoneserpent, "not in the book")
		local R = require("../src/shared/SerpentRooms")
		local I = R.IN.walls
		local w = R.at("walls", I.u, I.y + 3, I.v)
		assert(Places.entered("stoneserpent", w.x, w.y, w.z) and Places.underground(w.x, w.y, w.z), "not found in the first room")
		assert(not Places.entered("stoneserpent", P.MOUTH_OUT.x, P.MOUTH_OUT.y, P.MOUTH_OUT.z), "found from the gorge")
		local s = Places.secretSpot("stoneserpent")
		assert(s and math.abs(s.y - V.sample(s.x, s.z).h) < 0.5 and V.reachable(s.x, s.z), "the Warp spot isn't on the ground")
		for _, sp in P.spots() do
			for _, p in sp.make() do
				if sp.y + p.y - (p.h or 0) / 2 < s.y + 5 and sp.y + p.y + (p.h or 0) / 2 > s.y + 0.6 then
					local dx, dz = sp.x + p.u - s.x, sp.z + p.v - s.z
					assert(dx * dx + dz * dz > 9, `the Warp spot's in {p.n}`)
				end
			end
		end
	end)
end
