-- The Sundown Badlands' canyon rally (desert step 3): the dirt track lies where a car can drive it,
-- nothing stands on it, the stages chain, the medal times are fair, the Championship opens on
-- Silver everywhere, the server keeps time on the same code as Mango Key's, and Kegan's prizes.
return function(test)
	local Desert = require("../src/shared/Desert")
	local Landscape = require("../src/shared/Landscape")
	local Rally = require("../src/shared/DesertRally")
	local Server = require("../src/server/DesertRally")
	local IslandServer = require("../src/server/IslandRaces")

	local SHAPES = { Block = true, Cylinder = true, Ball = true, Egg = true, Wedge = true, CornerWedge = true }
	local LODS = { near = true, mid = true, both = true, fine = true }
	local function sane(where: string, pieces: { any })
		for _, p in pieces do
			assert(SHAPES[p.s], `{where}: {p.n} is a {tostring(p.s)}`)
			assert(p.w > 0 and p.h > 0 and p.d > 0, `{where}: {p.n} has no size`)
			assert(type(p.c) == "string" and string.match(p.c, "^#%x%x%x%x%x%x$"), `{where}: {p.n} colour {tostring(p.c)}`)
			assert(LODS[p.lod], `{where}: {p.n} lod {tostring(p.lod)}`)
			for _, k in { "u", "y", "v" } do
				assert(p[k] == p[k] and math.abs(p[k]) < 1e5, `{where}: {p.n} {k} is {p[k]}`)
			end
			if p.text then
				assert(p.font, `{where}: {p.n} "{p.text}" in the default font`)
			end
		end
	end

	test("desertrally: the dirt track stays in the open desert, gentle enough to drive, down the canyon's floor", function()
		local pts, len = Desert.trackPoints()
		assert(len > 6000 and len < 10000, `the track is {len} studs`)
		for i, p in pts do
			local x, z = Desert.toWorld(p[1], p[2])
			assert(Desert.reachable(x, z), `point {i} ({p[1]}, {p[2]}) is outside the desert's walls`)
			assert(Desert.inward(x, z) > Desert.CLIFF_RUN + Desert.APRON + Desert.TRACK_HALF + 2, `point {i} runs up the cliffs' scree`)
			-- Its bed as drawn (the ground's top there) is the track's own level.
			local h = Desert.sample(x, z).h
			assert(math.abs(h - p[3]) < 0.6, `point {i}: the ground is {h - p[3]} off the bed`)
			-- (It carries straight on from the Mesa Road's end; nowhere else does it meet a road.)
			assert(p[4] < 40 or Landscape.road(x, z) > Landscape.SHOULDER + Desert.TRACK_HALF, `point {i} runs on a road`)
			if i > 1 then
				local g = math.abs(p[3] - pts[i - 1][3]) / Desert.TRACK_STEP
				local kicker = false
				for _, lip in Desert.JUMPS do
					kicker = kicker or (p[4] > lip - Desert.KICK_RUN - 8 and p[4] < lip + Desert.KICK_DROP + 8)
				end
				-- (Steeper only up a kicker's face and off its lip, or the canyon's ramps.)
				assert(kicker or g < 0.36, `point {i}: a {g} slope`)
			end
			-- Down Rattlesnake Canyon it keeps to the floor, clear of the walls.
			local cd, depth = Desert.canyon(p[1], p[2])
			if cd < 120 and depth > 10 then
				assert(cd < Desert.CANYON_FLOOR - Desert.TRACK_HALF + 2, `point {i} runs {cd} off the canyon's middle`)
			end
			-- Never into the Coyote gorge.
			local gd, gdepth = Desert.gorge(p[1], p[2])
			assert(gdepth < 2 or gd > Desert.GORGE_FLOOR + Desert.GORGE_WALL + Desert.TRACK_HALF, `point {i} drops into the gorge`)
		end
		-- The ground beside it is dirt; a stud past its edge, desert again.
		local p = pts[200]
		local x, z = Desert.toWorld(p[1], p[2])
		assert(Desert.material(x, z, Desert.sample(x, z), 0, "summer") == "Mud", "the track isn't dirt")
		local ox, oz = Desert.toWorld(p[1] - p[6] * 40, p[2] + p[5] * 40)
		assert(Desert.material(ox, oz, Desert.sample(ox, oz), 0, "summer") ~= "Mud", "dirt 40 studs off the track")
	end)

	test("desertrally: every kicker is on a straight, clear of the arches, and lifts off the bed", function()
		local champ = assert(Rally.get("champ"))
		local path = Rally.path(champ)
		for _, lip in Desert.JUMPS do
			local i = math.floor(lip / Desert.TRACK_STEP + 0.5) + 1
			for k = i - 6, i + 3 do
				local r = Rally.bendAt(path, k, 3)
				assert(r > 300, `the kicker at {lip} sits on a bend (radius {r})`)
			end
			for _, race in Rally.LIST do
				local s0, s1 = Rally.range(race)
				assert(math.abs(lip - s0) > 100 and math.abs(lip - s1) > 100, `the kicker at {lip} is by {race.id}'s arch`)
			end
			assert(Desert.kick(lip) > Desert.KICK_H - 0.1 and Desert.kick(lip + Desert.KICK_DROP + 1) == 0, "the kicker's shape")
		end
	end)

	test("desertrally: nothing of the desert's places stands on the track (the railway crosses it on planks)", function()
		local Town = require("../src/shared/DesertTown")
		local Sites = require("../src/shared/DesertSites")
		local DPlaces = require("../src/shared/DesertPlaces")
		local planks = 0
		for _, list in { Town.spots(), Sites.spots(), DPlaces.spots() } do
			for _, s in list do
				local c, sn = math.cos(s.yaw), math.sin(s.yaw)
				for _, p in s.make() do
					local wx, wz = s.x + p.u * c + p.v * sn, s.z - p.u * sn + p.v * c
					local u, v = Desert.frame(wx, wz)
					local d, _, at = Desert.track(u, v)
					-- (The Mesa Road's paint runs to its end, where the track carries on.)
					if d < Desert.TRACK_HALF + 2 and not (s.kind == "roadpaint" and at < 1) then
						if p.n == "CrossingPlank" then
							planks += 1
						else
							assert(p.n == "Rail", `{s.kind}: {p.n} stands on the rally's track at ({math.floor(u)}, {math.floor(v)})`)
						end
					end
				end
			end
		end
		assert(planks >= 6, "no level crossing where the railway meets the track")
		-- The hoodoos stand off it, the track weaving through their valley.
		local through = 0
		for _, h in DPlaces.hoodooSpots() do
			assert(Desert.track(h[1], h[2]) > Desert.TRACK_HALF + 8, "a hoodoo on the track")
		end
		for _, p in Desert.trackPoints() do
			local H = DPlaces.HOODOO
			if ((p[1] - H.u) / H.ru) ^ 2 + ((p[2] - H.v) / H.rv) ^ 2 < 0.7 then
				through += 1
			end
		end
		assert(through > 20, "Hoodoo Havoc doesn't go through Hoodoo Valley")
	end)

	test("desertrally: the co-driver calls every bend and jump, in order, over the track", function()
		local jumps, pins = 0, 0
		for _, race in Rally.LIST do
			local list = Rally.calls(race)
			assert(#list >= 4, `{race.id}: only {#list} calls`)
			local last = -1
			for _, c in list do
				assert(c.s >= last, "out of order")
				last = c.s
				local u, v = Desert.frame(c.x, c.z)
				assert(Desert.track(u, v) < 5, `{race.id}: "{c.word}" is off the track`)
				if race.id == "champ" then
					jumps += if c.word == "JUMP" then 1 else 0
					pins += if string.find(c.word, "HAIRPIN") then 1 else 0
				end
			end
		end
		assert(jumps == #Desert.JUMPS and pins >= 1, `{jumps} jumps, {pins} hairpins`)
	end)

	test("desertrally: the stages chain along the track, their medal times fair, checkpoints close, the hairpin pinned", function()
		assert(#Rally.LIST == 4, "three stages and the Championship")
		local last = -1
		for _, race in Rally.LIST do
			local s0, s1 = Rally.range(race)
			assert(s1 > s0 + 1500, `{race.id} is only {s1 - s0} studs`)
			if race.id ~= "champ" then
				assert(s0 > last, `{race.id} overlaps the stage before`)
				last = s1
			end
			local t = race.times
			assert(t.gold < t.silver and t.silver < t.bronze, `{race.id}: medal times out of order`)
			local bot = Rally.botTime(race)
			assert(t.gold >= bot * 1.1 and t.gold <= bot * 1.25, `{race.id}: Gold {t.gold} s against the bot's {bot}`)
			assert(Rally.length(race) / t.gold < IslandServer.FASTEST * 0.7, `{race.id}: Gold is out of reach`)
			assert(Rally.medal(race, t.gold - 0.01) == "gold" and Rally.medal(race, t.bronze + 0.01) == nil, `{race.id}: medal()`)
			local path = Rally.path(race)
			local cps = Rally.checkpoints(race)
			for i = 2, #cps do
				local d = math.sqrt((cps[i][1] - cps[i - 1][1]) ^ 2 + (cps[i][3] - cps[i - 1][3]) ^ 2)
				assert(d < Rally.STEP + 20, `{race.id}: checkpoint {i} {d} studs from the last`)
			end
			assert(cps[#cps] == path[#path], `{race.id}: the last checkpoint isn't the finish`)
			-- The car waits behind the line, facing along it.
			local sx, _, sz, dx, dz = Rally.startSpot(race)
			local ax, _, az = Rally.arch(race)
			local back = (ax - sx) * dx + (az - sz) * dz
			assert(back > 10 and back < 20, `{race.id}: the car starts {back} studs behind the line`)
		end
		-- The hairpin into Rattlesnake Canyon has a checkpoint at its apex.
		local rattle = assert(Rally.get("rattle"))
		local pinned = false
		for _, c in Rally.checkpoints(rattle) do
			local u, v = Desert.frame(c[1], c[3])
			pinned = pinned or ((u - 1745) ^ 2 + (v - 10545) ^ 2 < 40 * 40)
		end
		assert(pinned, "the hairpin can be cut")
		-- The Championship's time is about the three stages' together.
		local sum = 0
		for _, id in { "mesa", "rattle", "hoodoo" } do
			sum += assert(Rally.get(id)).times.gold
		end
		local champ = assert(Rally.get("champ"))
		assert(champ.times.gold < sum and champ.times.gold > sum * 0.85, `Championship Gold {champ.times.gold} s, the stages' {sum}`)
	end)

	test("desertrally: the Championship opens on Silver on every stage; a whole run on the server's clock", function()
		local champ = assert(Rally.get("champ"))
		assert(Rally.locked(champ, Rally.decode(nil)), "open with no medals")
		assert(Rally.locked(champ, { mesa = 2, rattle = 3, hoodoo = 1 }), "open with a Bronze")
		assert(Rally.locked(champ, { mesa = 2, rattle = 3, hoodoo = 2 }) == nil, "shut with Silver everywhere")
		assert(Rally.locked(assert(Rally.get("mesa")), {}) == nil, "a stage is shut")

		local race = assert(Rally.get("hoodoo"))
		local self = Server.new()
		local sx, _, sz = Rally.startSpot(race)
		local e = self:begin(7, "hoodoo", 0, sx, sz)
		assert(e.op == "count", "countdown")
		local path = Rally.path(race)
		local now = Rally.COUNT
		local cpSeen, done = 0, nil
		local speed = 70
		local i, carry = 1, 0
		local x, z = sx, sz
		while not done and now < 400 do
			now += 0.1
			local left = speed * 0.1 + carry
			while i < #path do
				local a, b = path[i], path[i + 1]
				local seg = math.sqrt((b[1] - a[1]) ^ 2 + (b[3] - a[3]) ^ 2)
				if left < seg then
					x, z = a[1] + (b[1] - a[1]) * left / seg, a[3] + (b[3] - a[3]) * left / seg
					break
				end
				left -= seg
				i += 1
				x, z = path[i][1], path[i][3]
			end
			carry = left
			if i >= #path then
				x, z = path[#path][1] + path[#path][4] * 10, path[#path][3] + path[#path][5] * 10
			end
			local evs, fin = self:step({ [7] = { x = x, z = z, driving = true } }, now)
			for _, ev in evs[7] or {} do
				assert(ev.op == "cp", `run ended early: {ev.op} {tostring(ev.why)}`)
				cpSeen += 1
			end
			if #fin > 0 then
				done = fin[1]
			end
		end
		assert(done and done[2] == "hoodoo", "never finished")
		assert(cpSeen == #Rally.checkpoints(race) - 1, `{cpSeen} checkpoints of {#Rally.checkpoints(race) - 1}`)
		local secs = done[3] / 1000
		assert(math.abs(secs - Rally.length(race) / speed) < 1.5, `finish time {secs} s`)
	end)

	test("desertrally: Kegan's prizes: 10,000 per first Gold; Gold on all four gives the Dust Devil, 50,000 and Canyon Rally Champ", function()
		assert(Rally.FIRST_GOLD == 10000, "first Gold isn't Kegan's 10,000")
		local P = Rally.ALL_GOLD
		assert(P.car == "dustdevil" and P.coins == 50000 and P.title == "Canyon Rally Champ", "the all-Gold prize isn't Kegan's")
		local cars = io and io.open and io.open("tools/rollcars/cars.mjs")
		if cars then
			local src = cars:read("*a")
			cars:close()
			assert(string.find(src, "id: 'dustdevil'", 1, true) and string.find(src, "price: 520000", 1, true), "the Dust Devil isn't in tools/rollcars at 520,000")
		end
		local st = {}
		local function apply(marks)
			for _, m in marks do
				st[m[1]] = math.max(st[m[1]] or -math.huge, m[2])
			end
		end
		for _, id in { "mesa", "rattle", "hoodoo" } do
			local r, m = Server.result(st, id, assert(Rally.get(id)).times.gold * 1000 - 100)
			assert(r.firstGold and not r.allGold, `{id}: first Gold`)
			apply(m)
		end
		local r, m = Server.result(st, "champ", 70000)
		assert(r.allGold and r.firstGold, "Gold on all four didn't give the prize")
		apply(m)
		assert(not Server.result(st, "champ", 69000).allGold, "the prize given twice")
		for k in st do
			assert(string.match(k, "^[%w_]+%.[%w_]+$") and #k <= 40, `save key {k} would be dropped`)
		end
		assert(string.match(Rally.CAR_KEY, "^[%w_]+%.[%w_]+$"), "car key would be dropped")
		-- Kept apart from Mango Key's.
		assert(not string.find(Rally.medalKey("mesa"), "island", 1, true), "the rally's keys are the island's")
		local medals = Rally.decode(Server.medals(st))
		assert(medals.champ.rank == 3 and medals.mesa.rank == 3, "DesertMedals round trip")
	end)

	test("desertrally: the ghost rivals drive each stage at their medal's pace, start to finish", function()
		for _, race in Rally.LIST do
			for _, medal in Rally.MEDALS do
				local T = (race.times :: any)[medal]
				local x0, _, z0, _, _, d0 = Rally.ghostAt(race, medal, 0)
				local sx, _, sz = Rally.arch(race)
				assert(not d0 and (x0 - sx) ^ 2 + (z0 - sz) ^ 2 < 1, `{race.id} {medal}: the ghost doesn't start on the line`)
				local _, _, _, _, _, dMid = Rally.ghostAt(race, medal, T * 0.99)
				local _, _, _, _, _, dEnd = Rally.ghostAt(race, medal, T + 0.01)
				assert(not dMid and dEnd, `{race.id} {medal}: the ghost doesn't finish at {T} s`)
				-- Always forward along the track.
				local lastS = -1
				for t = 0, T, 0.5 do
					local x, _, z = Rally.ghostAt(race, medal, t)
					local u, v = Desert.frame(x, z)
					local d, _, s = Desert.track(u, v)
					assert(d < 1, `{race.id} {medal}: the ghost is {d} off the track at {t} s`)
					assert(s >= lastS - 1, `{race.id} {medal}: the ghost went backwards at {t} s`)
					lastS = s
				end
			end
		end
		assert(Rally.RIVALS.gold and Rally.RIVALS.silver and Rally.RIVALS.bronze, "a ghost with no name")
	end)

	test("desertrally: arches, boards, chevrons and crossbucks: detailed, lettered in the game's fonts, on the ground", function()
		local count: { [string]: number } = {}
		local names: { [string]: boolean } = {}
		for _, sp in Rally.spots() do
			local pieces = sp.make()
			sane(sp.kind, pieces)
			count[sp.kind] = (count[sp.kind] or 0) + 1
			local min = ({ rallyarch = 80, rallyboard = 20, chevron = 6, crossbuck = 6 })[sp.kind]
			assert(min and #pieces >= min, `a {sp.kind} is too plain ({#pieces} pieces)`)
			for _, p in pieces do
				if p.n == "GantrySign" then
					names[p.text] = true
				end
			end
			-- (Chevrons and crossbucks stand off the dirt, on the ground there.)
			if sp.kind == "chevron" or sp.kind == "crossbuck" then
				local u, v = Desert.frame(sp.x, sp.z)
				assert(Desert.track(u, v) > Desert.TRACK_HALF + 2, `a {sp.kind} stands on the track`)
				assert(math.abs(sp.y - 0.6 - Desert.sample(sp.x, sp.z).h) < 0.01, `a {sp.kind} floats`)
			end
		end
		assert(count.rallyarch == 7, `{count.rallyarch} arches (4 starts, 3 finishes)`)
		assert(count.rallyboard == 4, "a board for each race")
		assert(count.crossbuck == 2, "a crossbuck each side of the railway")
		assert((count.chevron or 0) >= 30, `only {count.chevron} chevrons`)
		for _, race in Rally.LIST do
			assert(names[string.upper(race.name)], `{race.name}'s arch isn't lettered`)
		end
		assert(names.FINISH, "no FINISH arch")
		-- Every hairpin gets the most chevrons.
		local tight = 0
		for _, n in Rally.paceNotes() do
			if n[4] == 1 then
				tight += 1
			end
		end
		assert(tight >= 1, "the canyon hairpin has no pace note")
	end)
end
