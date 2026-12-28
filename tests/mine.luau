--!nocheck
-- Canary Deep's rules (shared/Mine, MineTrack) and what the server takes (server/Mine): the rooms
-- are clear of every other secret, every player's Deep Line and beams can be solved (and not by
-- counting signs), nothing counts out of order or from somewhere else, and nothing pays twice.
local Mine = require("../src/shared/Mine")
local Track = require("../src/shared/MineTrack")
local Veins = require("../src/shared/MineVeins")
local Rooms = require("../src/shared/MineRooms")
local Deep = require("../src/shared/MineDeep")
local Gate = require("../src/shared/MineGate")
local Landscape = require("../src/shared/Landscape")
local Server = require("../src/server/Mine")

return function(test)
	local ids = { 0, 1, 9999999999 }
	for k = 1, 40 do
		table.insert(ids, 1000 + k * 7919 * 131)
	end

	test("mine: what's done is saved in order, and read back", function()
		local s = Mine.fromState({ [Mine.DOOR_KEY] = 1, [Mine.key("violet")] = 1, [Mine.pageKey("mill")] = 1, [Mine.veinKey(Mine.VEINS[5].id)] = 1, [Mine.BEST_KEY] = -312400 })
		local t = Mine.decode(Mine.encode(s))
		assert(t.door and not t.bird and t.rooms.violet and not t.rooms.mill and t.pages.mill and t.veins[Mine.VEINS[5].id] and t.best == 312400)
		assert(Mine.count(t.veins) == 1 and not Mine.decode(nil).door)
	end)

	test("mine: the prizes are as Kegan approved, and there are 12 veins, three a gallery", function()
		local p = Mine.PRIZE
		assert(p.car == "motherlode" and p.aura == "gemvein" and p.coins == 600000 and p.gems == 6000 and Mine.TITLE == "Runaway Legend")
		assert(#Mine.VEINS == 12 and #Veins.LIST == 12 and Mine.VEIN_PAY == 5000)
		assert(Veins.PRIZE.coins == 75000 and Veins.PRIZE.gems == 750 and Veins.PRIZE.skin == "geode")
	end)

	test("mine: its rooms are deep in the rock, clear of each other and of every other secret", function()
		local others = {}
		for name, f in { Sewer = "inside", Catacombs = "inside", Depths = "inside", IceCave = "inside", Bunker = "inside", Cove = "inGrotto", IslandTemple = "inside", SandglassCity = "inside", Sandglass = "inDeep", ValeCaves = "inside", CliffLab = "inside", SerpentRooms = "where", StationRooms = "where", PrisonDeep = "where" } do
			others[name] = require(`../src/shared/{name}`)[f]
		end
		for id, r in Mine.ROOMS do
			for i = 0, 6 do
				for j = 0, 10 do
					for k = 0, 3 do
						local x, y, z = r.x + (i / 3 - 1) * r.hu, r.y + r.low + (r.high - r.low) * k / 3, r.z + (j / 5 - 1) * r.hv
						-- (The ride out climbs to just under the quarry.)
						assert(Mine.inside(id, x, y, z) and (id == "climb" or Mine.where(x, y, z) ~= nil), `{id}: not in itself`)
						for name, inside in others do
							assert(not inside(x, y, z), `{id} runs into {name} at {x},{y},{z}`)
						end
						assert(y < -4 or id == "climb", `{id} comes up to the land`)
						assert(Landscape.sample(x, z).h > y + 6, `{id} comes out of the ground at {x},{y},{z}`)
					end
				end
			end
		end
		for a, r in Mine.ROOMS do
			for b, q in Mine.ROOMS do
				if a < b and a ~= "climb" and b ~= "climb" then
					local apart = math.abs(r.x - q.x) > r.hu + q.hu or math.abs(r.z - q.z) > r.hv + q.hv or r.y + r.low > q.y + q.high or q.y + q.low > r.y + r.high
					assert(apart, `{a} and {b} run into each other`)
				end
			end
		end
		assert(Mine.where(Mine.CAMP.x, Mine.CAMP.y + 3, Mine.CAMP.z) == nil, "the camp isn't in the mine")
	end)

	test("mine: everything drawn has a distance it's drawn to, and stays in its room", function()
		local function check(what, list)
			assert(#list > 0, what)
			for _, p in list do
				assert(p.lod, `{what}: {p.n} would never be drawn`)
				assert(p.w > 0 and p.h > 0 and p.d > 0, `{what}: {p.n} has no size`)
			end
		end
		for id in Mine.ROOMS do
			local list = if id == "deep" or id == "car" or id == "climb" then Deep.pieces(id) else Rooms.pieces(id)
			if id ~= "climb" then
				check(id, list)
			end
		end
		-- (The ride out, a stretch at a time; and none of it up into the land's own rock, which goes 12
		-- studs down from its lowest ground nearby: server/Landscape.)
		local C = Mine.ROOMS.climb
		for k = 1, Deep.CHUNKS do
			local list = Deep.chunk(k)
			check(`the ride out {k}`, list)
			for _, p in list do
				local x, z = C.x + p.u, C.z + p.v
				local low = math.min(Landscape.sample(x - 4, z - 4).h, Landscape.sample(x + 4, z - 4).h, Landscape.sample(x - 4, z + 4).h, Landscape.sample(x + 4, z + 4).h)
				assert(C.y + p.y + math.min(p.w, p.h, p.d) / 2 < low - 12, `the ride out {k}: {p.n} is in the land's rock at {x},{z}`)
			end
		end
		for _, q in Track.CLIMB.edges.up.things do
			if q.k == "split" then
				check("a split", Deep.split(q, "L"))
			end
		end
		check("the fall", Deep.fall())
		check("the boards", Gate.pieces(false, false))
		check("the open mouth", Gate.pieces(true, true))
	end)

	test("mine: every Deep Line can be solved in the player's own order, never by counting signs", function()
		for _, id in ids do
			for seed = 1, 6 do
				for n = 1, Mine.FORKS do
					local f = Mine.fork(id, seed * 991, n)
					assert(Mine.solve(f.tracks, f.shown, Mine.trust(id)) == f.good)
					local many, best, most = 0, 0, 0
					for _ in f.shown do
						many += 1
					end
					for t = 1, 3 do
						local k = 0
						for s in f.shown do
							k += if f.tracks[t][s] then 1 else 0
						end
						if k > most then
							best, most = 1, k
						elseif k == most then
							best += 1
						end
					end
					assert(many == (if n <= 2 then 2 elseif n <= 4 then 3 else 4))
					if many >= 3 then
						local mine = 0
						for s in f.shown do
							mine += if f.tracks[f.good][s] then 1 else 0
						end
						assert(mine < most or best >= 2, "the most signs gives it away")
					end
				end
			end
		end
	end)

	test("mine: every pile of beams can be cleared, one or two free at the start", function()
		for _, id in ids do
			local order, level = Mine.pile(id)
			assert(#order == 7 and #level == 7)
			local gone, left = {}, 7
			while left > 0 do
				local free = {}
				for i = 1, 7 do
					if not gone[i] and Mine.free(order, gone, i) then
						table.insert(free, i)
					end
				end
				assert(#free > 0, "stuck")
				assert(left < 7 or #free <= 3, "too easy")
				gone[free[1]] = true
				left -= 1
			end
		end
	end)

	local function fresh()
		local paid = { coins = 0, gems = 0, skins = {}, titles = {} }
		local sq = { state = { [7] = {}, [8] = {} }, loaded = { [7] = true, [8] = true } }
		function sq:mark(userId, key, value)
			local st = self.state[userId]
			if st[key] and st[key] >= value then
				return false
			end
			st[key] = value
			return true
		end
		local seed = 0
		local server = Server.new({
			sideQuests = sq,
			pay = function(_, coins, gems)
				paid.coins += coins
				paid.gems += gems
				return true
			end,
			giveTitle = function(_, t)
				table.insert(paid.titles, t)
				return true
			end,
			grantSkin = function(_, s)
				table.insert(paid.skins, s)
				return true
			end,
			seed = function()
				seed += 1
				return seed
			end,
		})
		return server, paid, sq
	end
	local function done(room)
		local g = if room == "climb" then Track.CLIMB else Track.GALLERIES[room]
		local e = g.edges[if room == "climb" then "up" else "out"]
		local u, y, v = Track.at(e, e.len)
		local p = Mine.at(room, u, y + 3, v)
		return p.x, p.y, p.z
	end
	local function page(room)
		local e = Track.GALLERIES[room].edges.page
		local u, y, v = Track.at(e, e.len)
		local p = Mine.at(room, u, y + 3, v)
		return p.x, p.y, p.z
	end

	test("mine: played in order it all counts, once; out of order or from elsewhere it doesn't", function()
		local server, paid, sq = fresh()
		local lamp = Mine.at("lamp", Rooms.LAMP.bench.u, 3, Rooms.LAMP.bench.v)
		-- Not the bird before the boards, nor the boards from across the farms.
		assert(server:act(7, "bird", "", lamp.x, lamp.y, lamp.z, 1) == nil)
		assert(server:act(7, "push", "", 0, 31, 0, 1) == nil)
		local bx, by, bz = Mine.camp(0, 3, 24)
		assert(server:act(7, "push", "", bx, by, bz, 1) == "open")
		assert(server:act(7, "ride", "violet", lamp.x, lamp.y, lamp.z, 2) == nil, "no ride without the canary")
		assert(server:act(7, "bird", "", lamp.x, lamp.y, lamp.z, 3) == "open")
		assert(server:act(7, "ride", "mill", lamp.x, lamp.y, lamp.z, 4) == nil, "no skipping ahead")
		local t = 10
		for _, room in Mine.GALLERIES do
			assert(server:act(7, "ride", room, lamp.x, lamp.y, lamp.z, t) == "go", room)
			local x, y, z = done(room)
			assert(server:act(7, "done", room, x, y, z, t + 3) == nil, `{room} in three seconds`)
			assert(server:act(7, "done", room, lamp.x, lamp.y, lamp.z, t + 40) == nil, `{room} from the Lamp Room`)
			for _, q in Mine.VEINS do
				local at = Veins.byId[q.id]
				local got = server:act(7, "vein", q.id, at.x, at.y, at.z, t + 41)
				assert((got ~= nil) == (q.gallery == room), `{q.id} in {room}`)
				assert(server:act(7, "vein", q.id, at.x, at.y, at.z, t + 42) == nil, "a vein pays twice")
			end
			if room ~= "sump" then
				local px, py, pz = page(room)
				assert(server:act(7, "page", room, px, py, pz, t + 43) == "got")
			end
			assert(server:act(7, "done", room, x, y, z, t + 44) == "open", room)
			t += 60
		end
		assert(paid.coins == 12 * 5000 + 75000 and paid.gems == 750 and #paid.skins == 1 and paid.skins[1] == "geode", `{paid.coins} coins, {paid.gems} gems`)
		-- The Deep Line waits for every page.
		assert(server:act(7, "deep", "", lamp.x, lamp.y, lamp.z, t) == nil)
		assert(server:act(7, "ride", "sump", lamp.x, lamp.y, lamp.z, t) == "go")
		local px, py, pz = page("sump")
		assert(server:act(7, "page", "sump", px, py, pz, t + 20) == "got")
		local go = server:act(7, "deep", "", lamp.x, lamp.y, lamp.z, t + 30)
		local seed, n = string.match(go, "^go|(%d+)|(%d)$")
		seed, n, t = tonumber(seed), tonumber(n), t + 40
		assert(n == 1)
		local d = Mine.at("deep", 0, 3, 0)
		-- Five right, one wrong: back to the lantern at the half, not to the start.
		for k = 1, 5 do
			assert(server:act(7, "fork", `{k}|{Mine.fork(7, seed, k).good}`, d.x, d.y, d.z, t) == "good")
			t += 3
		end
		local wrong = Mine.fork(7, seed, 6).good % 3 + 1
		seed, n = string.match(server:act(7, "fork", `6|{wrong}`, d.x, d.y, d.z, t), "^bad|(%d+)|(%d)$")
		seed, t = tonumber(seed), t + 3
		assert(tonumber(n) == Mine.HALF + 1)
		assert(server:act(7, "climb", "", d.x, d.y, d.z, t) == nil, "no riding out without the car")
		for k = Mine.HALF + 1, 8 do
			assert(server:act(7, "fork", `{k}|{Mine.fork(7, seed, k).good}`, d.x, d.y, d.z, t) == (if k == 8 then "open" else "good"))
			t += 3
		end
		-- The beams: the wrong one brings the pile down again.
		local car = Mine.at("car", Deep.CAR.u, 3, Deep.CAR.v)
		local order = Mine.pile(7)
		local gone, left = {}, 7
		local stuck
		for i = 1, 7 do
			if not Mine.free(order, gone, i) then
				stuck = i
			end
		end
		assert(server:act(7, "lift", tostring(stuck), car.x, car.y, car.z, t) == "drop")
		while left > 0 do
			for i = 1, 7 do
				if not gone[i] and Mine.free(order, gone, i) then
					left -= 1
					gone[i] = true
					assert(server:act(7, "lift", tostring(i), car.x, car.y, car.z, t) == (if left == 0 then "open" else "up"))
					break
				end
			end
		end
		assert(string.match(server:act(7, "climb", "", car.x, car.y, car.z, t), "^go|"))
		local x, y, z = done("climb")
		assert(server:act(7, "out", "", x, y, z, t + 5) == nil, "out in five seconds")
		assert(server:act(7, "out", "", x, y, z, t + 60) ~= nil)
		assert(sq.state[7][Mine.OUT_KEY] == 1)
		-- And nobody else got any of it.
		assert(next(sq.state[8]) == nil)
	end)

	test("mine: the ground's cut clear at its mouth, all the way in, and closed beside and behind it", function()
		local Land = require("../src/shared/Landscape")
		-- (As server/Landscape fills its columns: their own height there, the slot at the pad's level.)
		for v = 47, 66, 2 do
			for u = -6, 6, 2 do
				local x, _, z = Mine.camp(u, 0, v)
				local floor, slot = Land.quarryMouth(x, z)
				assert(floor and math.abs(floor - Mine.CAMP.y) < 1, `not the pad's level at {u},{v}`)
				assert(slot or Land.sample(x, z).h < floor + 1, `the rock stands at {u},{v} before the boards`)
			end
		end
		-- Drawn, rock stands 2 studs out of its columns: none of it in front of the tunnel's dark end
		-- (Studio, 2026-12-28), and the rock closed again over the clear columns behind that.
		for u = -6, 6, 4 do
			local x, _, z = Mine.camp(u, 0, 70.5)
			local floor, slot, roof = Land.quarryMouth(x, z)
			assert(floor and slot and roof and roof > floor + 14.4 and roof < floor + 24, `not closed over the dark end at {u}`)
			x, _, z = Mine.camp(u, 0, 66.5)
			floor, slot, roof = Land.quarryMouth(x, z)
			assert(slot and not roof, "a roof of rock over the slot, which its own stone roofs")
		end
		for _, q in { { 10, 60 }, { -10, 60 }, { 0, 74 } } do
			local x, _, z = Mine.camp(q[1], 0, q[2])
			local floor, slot = Land.quarryMouth(x, z)
			assert(floor and not slot and Land.sample(x, z).h > floor + 14, `open rock at {q[1]},{q[2]}`)
		end
		assert(Land.quarryMouth(0, 0) == nil)
	end)

	test("mine: nothing on the floor stands in the car, and its way in is clear", function()
		local Deep = require("../src/shared/MineDeep")
		local function clear(list: { any })
			for _, p in list do
				if (p.n == "Boulder" or p.n == "RestStone") and p.y - p.h / 2 < 8 then
					local room = Deep.carRoom(p.u, p.v)
					assert(room > 0.35 * math.max(p.w, p.d), `{p.n} at {p.u}, {p.v}, {room} from the car`)
				end
			end
		end
		clear(Deep.pieces("car"))
		for id = 1, 20 do
			local order, level = Mine.pile(id)
			clear(Deep.rests(order, level))
		end
		for i = 1, #Mine.BEAMS do
			local _, y = Deep.beamAt(i, 0)
			assert(y - Mine.BEAM / 2 > 8.1, "a beam through the car's top")
		end
	end)

	test("mine: dark behind every room's rock", function()
		local Rooms = require("../src/shared/MineRooms")
		for _, id in Mine.LINE do
			local n = 0
			for _, p in if id == "climb" then require("../src/shared/MineDeep").behind() else Rooms.pieces(id) do
				if p.n == "Backing" then
					n += 1
				end
			end
			assert(id ~= "climb" or #Rooms.pieces(id) == 0)
			assert(n == 6, `{id} has {n} of its six dark sides`)
		end
	end)

	test("mine: the ride out's forks: down the side picked, round the rock, and back on the line", function()
		local C, F = Track.CLIMB.edges.up, Track.FORK
		for _, q in C.things do
			if q.k ~= "split" then
				continue
			end
			local rocks = {}
			for k = 1, Deep.CHUNKS do
				if k * Deep.CHUNK > q.s - 60 and (k - 1) * Deep.CHUNK < q.s + 60 then
					for _, p in Deep.chunk(k) do
						if p.n == "SplitRock" then
							table.insert(rocks, p)
						end
					end
				end
			end
			assert(#rocks == 4, `{#rocks} rocks at fork {q.id}`)
			for _, pick in { "L", "R" } do
				local list = table.clone(rocks)
				for _, p in Deep.split(q, pick) do
					if p.n == "SplitPost" or p.n == "SplitGlow" or p.n == "SplitFill" or p.n == "Boulder" then
						table.insert(list, p)
					end
				end
				local lu, lv
				for s = q.s + F.from - 10, q.s + F.to + 10 do
					local u, _, v, yaw = Track.on(C, s, pick)
					assert(lu == nil or math.sqrt((u - lu) ^ 2 + (v - lv) ^ 2) < 1.6, "a jump sideways")
					lu, lv = u, v
					for _, p in list do
						-- (The car's middle, corners and sides, in the piece's own way of facing. The wrong
						-- side's rubble is where it stops.)
						if s > q.s + F.from - 9 then
							for _, a in { -4.8, 0, 4.8 } do
								for _, b in { -8, -4, 0, 4, 8 } do
									local du = u + math.cos(yaw) * a + math.sin(yaw) * b - p.u
									local dv = v - math.sin(yaw) * a + math.cos(yaw) * b - p.v
									local c, n = math.cos(p.ry or 0), math.sin(p.ry or 0)
									local x, z = du * c - dv * n, du * n + dv * c
									assert(math.abs(x) > p.w / 2 or math.abs(z) > p.d / 2, `fork {q.id} {pick}: through {p.n} {s - q.s} past it, {a}, {b}`)
								end
							end
						end
					end
				end
			end
			-- No changing your mind between them; the wrong side comes down.
			local r = Track.ride(Track.CLIMB, { [q.id] = "L" })
			r.s, r.v, r.pick = q.s + F.from + 1, 40, "L"
			Track.step(r, { side = "R" }, 1 / 60)
			assert(r.pick == "L")
			r.s = q.s + F.from - 3
			Track.step(r, { side = "R" }, 1 / 60)
			assert(r.pick == "R")
			local why
			for _ = 1, 200 do
				for _, e in Track.step(r, {}, 1 / 60) do
					why = why or (e[1] == "crash" and e[2])
				end
			end
			assert(why == "fall", tostring(why))
		end
	end)
end
