--!nocheck
-- Mango Key's Temple of the Sun (shared/IslandTemple, server/IslandTemple, the "temple" secret in
-- shared/SideQuests): a scripted playthrough. Every mask on a stand that rests on something, every
-- stepping stone and ledge out to the sea stack reachable with a real avatar's jump and clear of its
-- rock, the Ember Shaft's course hop by hop with nothing over your head, the masks taken and set in
-- the carving's order (a wrong one drops them all), the quest walked from Old Kimo to the Sun Vault
-- and its prize paid exactly once; the shrine's stairway over the ground; the secret findable.

local Island = require("../src/shared/Island")
local Temple = require("../src/shared/IslandTemple")
local Spots = require("../src/shared/IslandSpots")
local Town = require("../src/shared/IslandTown")
local Sites = require("../src/shared/IslandSites")
local Jungle = require("../src/shared/IslandJungle")
local Ember = require("../src/shared/IslandEmber")
local Coast = require("../src/shared/IslandCoast")
local Quests = require("../src/shared/SideQuests")
local Places = require("../src/shared/Places")
local Book = require("../src/shared/ExplorerBook")
local Server = require("../src/server/IslandTemple")
local SideQuests = require("../src/server/SideQuests")

-- A real avatar: JumpPower 50, gravity 196.2, WalkSpeed 16 (as tests/cove.luau).
local V, G, WALK = 50, 196.2, 16
local function reach(rise)
	local d = V * V - 2 * G * rise
	if d < 0 then
		return -1
	end
	return WALK * (V + math.sqrt(d)) / G
end

-- A box's half reach along a direction (dx, dz): w across its local x, d along its local z.
local function halfAlong(b, dx, dz)
	local c, s = math.cos(b.yaw), math.sin(b.yaw)
	return math.abs(dx * c - dz * s) * b.w / 2 + math.abs(dx * s + dz * c) * b.d / 2
end
-- The gap edge to edge from one top to the next (centre line).
local function gap(a, b)
	local dx, dz = b.x - a.x, b.z - a.z
	local m = math.sqrt(dx * dx + dz * dz)
	if m < 1e-6 then
		return 0
	end
	dx, dz = dx / m, dz / m
	return m - halfAlong(a, dx, dz) - halfAlong(b, dx, dz)
end

-- The island's solid pieces (as tests/island's seashells), the temple's own left out.
local CELL = 16
local function grid(extra)
	local g = {}
	local function key(i, j)
		return i * 100000 + j
	end
	local lists = {}
	for _, mod in { Town, Spots, Sites, Jungle, Ember, Coast } do
		table.insert(lists, if mod == Town then mod.spots("summer") else mod.spots())
	end
	if extra then
		table.insert(lists, extra)
	end
	for _, list in lists do
		for _, sp in list do
			local c, sn = math.cos(sp.yaw or 0), math.sin(sp.yaw or 0)
			for _, p in (sp.pieces or (sp.make and sp.make()) or {}) do
				if p.lod ~= "mid" and (p.t or 0) <= 0.9 and math.abs(p.rx or 0) <= 0.6 and (p.s == "Cylinder" or math.abs(p.rz or 0) <= 0.6) then
					local w, h, d = p.w or 1, p.h or 1, p.d or 1
					local circle = nil
					if p.s == "Cylinder" and math.abs(math.abs(p.rz or 0) - math.pi / 2) < 0.15 then
						h, circle = w, d / 2
					elseif p.s == "Ball" then
						circle = math.max(w, d) / 2
					end
					local x, z = sp.x + p.u * c + p.v * sn, sp.z - p.u * sn + p.v * c
					local y = sp.y - 0.6 + p.y
					local yaw = (sp.yaw or 0) + (p.ry or 0)
					local b = { x = x, z = z, lo = y - h / 2, hi = y + h / 2, c = math.cos(yaw), s = math.sin(yaw), hw = w / 2, hd = d / 2, circle = circle, n = p.n, tag = p.tag }
					local r = circle or math.sqrt(w * w + d * d) / 2
					for i = math.floor((x - r) / CELL), math.floor((x + r) / CELL) do
						for j = math.floor((z - r) / CELL), math.floor((z + r) / CELL) do
							g[key(i, j)] = g[key(i, j)] or {}
							table.insert(g[key(i, j)], b)
						end
					end
				end
			end
		end
	end
	local function inside(b, x, z, pad)
		if b.circle then
			return (x - b.x) ^ 2 + (z - b.z) ^ 2 <= (b.circle + pad) ^ 2
		end
		local dx, dz = x - b.x, z - b.z
		return math.abs(dx * b.c - dz * b.s) <= b.hw + pad and math.abs(dx * b.s + dz * b.c) <= b.hd + pad
	end
	local G = {}
	-- The highest top under (x, z) at or below ceil (the ground's if nothing): its height and name.
	function G.top(x, z, ceil)
		local top, who = Island.sample(x, z).h, "ground"
		for _, b in g[key(math.floor(x / CELL), math.floor(z / CELL))] or {} do
			if inside(b, x, z, 0) and b.hi <= ceil and b.hi > top then
				top, who = b.hi, b.n
			end
		end
		return top, who
	end
	-- Anything solid at (x, y, z) (within pad across)?
	function G.hit(x, y, z, pad)
		for _, b in g[key(math.floor(x / CELL), math.floor(z / CELL))] or {} do
			if b.lo < y and b.hi > y and inside(b, x, z, pad or 0) then
				return b.n
			end
		end
		return nil
	end
	return G
end

return function(test)
	test("temple: the masks, the prize and the keys as planned", function()
		assert(#Temple.IDS == 4 and #Temple.ORDER == 4, "four masks")
		for _, id in Temple.ORDER do
			local m = Temple.MASKS[id]
			assert(m and m.name and m.icon and m.colour, `{id}: half a mask`)
			assert(Temple.SPOTS[id], `{id}: nowhere`)
			assert(string.match(Temple.key(id), "^[%w_]+%.[%w_]+$"), `{id}: not a side-quest key`)
		end
		for _, k in { Temple.MASKS_KEY, Temple.OPEN_KEY } do
			assert(string.match(k, "^[%w_]+%.[%w_]+$"), `{k}: not a side-quest key`)
		end
		-- Kegan's approved prize (2026-12-23).
		local q = Quests.byId.temple
		assert(q and q.secret and q.title == "Keeper of the Sun", "no temple quest")
		local p = q.prize
		assert(p.car == "sunscale" and p.aura == "solarflare" and p.coins == 400000 and p.gems == 4000, "the prize changed")
		local RollOdds = require("../src/shared/RollOdds")
		local t = RollOdds.tierOf("solarflare", "auras")
		assert(t and t.secret and t.luck == 1.7 and RollOdds.AURA_NAMES.solarflare == "Solar Flare", "Solar Flare isn't a x1.7 secret aura")
		-- Every step's band round where you'd stand, the last three hidden until reached.
		for i, st in q.steps do
			local stand = st.y + 3
			assert(st.band and stand >= st.band[1] and stand <= st.band[2], `step {i}: standing there isn't in its band`)
			assert(not string.find(st.text, "·"), `step {i}: a dot`)
			assert(SideQuests.watched(st.x, st.z), `step {i}: not watched`)
		end
		assert(q.steps[3].needs == Temple.MASKS_KEY and q.steps[4].needs == Temple.OPEN_KEY, "the altar and the door need their flags")
	end)

	test("temple: every piece a real part, detailed, and each mask on a stand that rests on something", function()
		local spots = Temple.spots()
		local n = 0
		for _, sp in spots do
			for _, p in sp.pieces or sp.make() do
				n += 1
				assert(p.w > 0 and p.h > 0 and p.d > 0 and p.w < 2048 and p.h < 2048 and p.d < 2048, `{p.n}: size`)
				assert(type(p.c) == "string" and string.match(p.c, "^#%x%x%x%x%x%x$"), `{p.n}: colour`)
				assert(p.lod == "near" or p.lod == "both" or p.lod == "fine" or p.lod == "mid", `{p.n}: lod {tostring(p.lod)}`)
			end
		end
		assert(n > 550, `only {n} pieces`)
		-- The stands: each mask's plinth foot on the surface under it (sunk at most 1.5).
		local G = grid(nil)
		local feet = {}
		for _, sp in spots do
			local c, sn = math.cos(sp.yaw or 0), math.sin(sp.yaw or 0)
			for _, p in sp.pieces or sp.make() do
				if p.n == "MaskPlinth" then
					local x, z = sp.x + p.u * c + p.v * sn, sp.z - p.u * sn + p.v * c
					table.insert(feet, { x = x, z = z, foot = sp.y - 0.6 + p.y - p.h / 2, top = sp.y - 0.6 + p.y + p.h / 2 })
				end
			end
		end
		for _, id in Temple.IDS do
			local s = Temple.SPOTS[id]
			local f = nil
			for _, q in feet do
				if (q.x - s.x) ^ 2 + (q.z - s.z) ^ 2 < 0.5 then
					f = q
				end
			end
			assert(f, `{id}: no stand`)
			assert(s.y - f.top > 0.9 and s.y - f.top < 1.6, `{id}: floats {s.y - f.top} over its stand`)
			local top, who = G.top(s.x, s.z, f.foot + 1.5)
			assert(f.foot - top > -1.5 and f.foot - top < 0.35, `{id}: its stand's foot is {f.foot - top} over {who}`)
			-- Nothing of the island's in the mask's space.
			for _, dy in { 0, 1 } do
				local hit = G.hit(s.x, s.y + dy, s.z, 0.6)
				assert(not hit, `{id}: inside {hit}`)
			end
		end
	end)

	test("temple: out to the sea stack and up it on foot, each hop a real jump, clear of its rock", function()
		local G = grid(nil)
		local prev = nil
		for i, s in Temple.STONES do
			assert(s.y > Island.WATER + 0.8, `stone {i}: under the water`)
			if prev then
				local rise = s.y - prev.y
				assert(rise <= 4.5, `stone {i}: a {rise} climb`)
				local g = gap(prev, s)
				assert(g <= reach(rise) - 2, `stone {i}: a {g} gap for a {reach(rise)} jump`)
			end
			if s.ledge then
				-- Room over its outer half for a player (nothing of the rock pile's there).
				local St = Temple.STACK
				local dx, dz = s.x - St.x, s.z - St.z
				local m = math.sqrt(dx * dx + dz * dz)
				dx, dz = dx / m, dz / m
				for _, out in { 0.6, 1.4 } do
					for _, side in { -1.2, 0, 1.2 } do
						local x, z = s.x + dx * out - dz * side, s.z + dz * out + dx * side
						for _, up in { 0.5, 2, 3.5, 4.8 } do
							local hit = G.hit(x, s.y + up, z, 0.2)
							assert(not hit, `ledge {i}: {hit} over it ({up} up)`)
						end
					end
				end
			end
			prev = s
		end
		-- The last ledge reaches the top, the first stone from the beach.
		local last = Temple.STONES[#Temple.STONES]
		assert(Temple.STACK.y - last.y <= 4.5, "the stack's top is out of reach")
		local first = Temple.STONES[1]
		local top = G.top(first.x, first.z - 0, first.y + 10)
		assert(first.y - Island.WATER < 4.5, "the first stone is out of reach of the shallows")
		assert(top <= first.y + 0.01, "the first stone is buried")
	end)

	test("temple: the Ember Shaft's course: every hop a real jump, nothing over your head, the lava under it all", function()
		local C = Temple.COURSE
		assert(C[1].kind == "start" and C[#C].kind == "finish", "start and finish")
		local checks, crumbles = 0, 0
		for i = 2, #C do
			local a, b = C[i - 1], C[i]
			local rise = b.y - a.y
			assert(rise <= 0.5, `hop {i}: climbs {rise}`)
			local g = gap(a, b)
			assert(g >= 0.5, `hop {i}: touches the one before`)
			assert(g <= reach(rise) - 2.5, `hop {i}: a {g} gap for a {reach(rise)} jump`)
			-- Never two crumbling hops in a row (one to stand on while one falls).
			if b.kind == "crumble" then
				crumbles += 1
				assert(a.kind ~= "crumble", `hop {i}: two crumbling in a row`)
			elseif b.kind == "check" then
				checks += 1
			end
			assert(b.y > Temple.SHAFT.lava + 5, `hop {i}: in the lava`)
			-- Inside the shaft, its wall behind it.
			local r = math.sqrt((b.x - Temple.SHAFT.x) ^ 2 + (b.z - Temple.SHAFT.z) ^ 2)
			assert(r + 3 < Temple.SHAFT.r + 2, `hop {i}: through the wall`)
			assert(Temple.inShaft(b.x, b.y + 3, b.z), `hop {i}: not in the shaft`)
		end
		assert(checks == 2 and crumbles >= 6, `{checks} checkpoints, {crumbles} crumbling`)
		-- Head room: no hop over another closer than 8 studs up.
		for i, a in C do
			for j, b in C do
				if j > i then
					local d = math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2)
					if d < (math.max(a.w, a.d) + math.max(b.w, b.d)) / 2 then
						assert(math.abs(a.y - b.y) > 8, `hops {i} and {j}: {math.abs(a.y - b.y)} apart, one over the other`)
					end
				end
			end
		end
		-- Every checkpoint (and the start) puts you on its hop, facing the next.
		for i, h in C do
			if h.kind == "check" or h.kind == "start" then
				local to = Temple.backTo(i)
				assert(math.abs(to.x - h.x) < 0.01 and to.y - h.y > 2 and to.y - h.y < 4, `checkpoint {i}`)
			end
		end
		-- The crumbling hops are tagged (the client finds them by it), the rest drawn with the shaft.
		local list = {}
		Temple.hopPieces(list, 0, 0, C[3], 3)
		assert(C[3].kind == "crumble" and list[1].tag == "crumble:3", "crumble tag")
		-- The vault off the finish, its floor level with it; the lava is the shaft's.
		local W = Temple.VAULT
		assert(math.abs(W.y - C[#C].y) < 0.01, "the vault's floor isn't the finish's")
		assert(Temple.inVault(Temple.CHEST.x, Temple.CHEST.y, Temple.CHEST.z) and Temple.inVault(Temple.CAR.x, Temple.CAR.y, Temple.CAR.z), "the chest or the car outside the vault")
		assert(Temple.inLava(Temple.SHAFT.x, Temple.SHAFT.lava, Temple.SHAFT.z) and not Temple.inLava(C[5].x, C[5].y + 3, C[5].z), "lava")
		-- Walkable from the finish ledge into the vault: nothing solid across the landing, the bridge
		-- or the gate (the shaft's wall is open there) at a player's height.
		local Gt = grid(Temple.spots())
		local f = C[#C]
		local c, sn = math.cos(W.yaw), math.sin(W.yaw)
		local fv = (f.x - W.x) * sn + (f.z - W.z) * c
		local ax, az = Temple.vaultWorld(0, fv)
		local bx, bz = Temple.vaultWorld(0, -W.len + 4)
		for t = 0, 2, 0.05 do
			-- (Over the landing to the bridge's middle, then along it through the gate.)
			local x, z
			if t <= 1 then
				x, z = f.x + (ax - f.x) * t, f.z + (az - f.z) * t
			else
				x, z = ax + (bx - ax) * (t - 1), az + (bz - az) * (t - 1)
			end
			for _, up in { 1, 3, 5 } do
				local hit = Gt.hit(x, f.y + up, z, 0.4)
				assert(not hit or string.find(hit, "Ledge") or string.find(hit, "Landing") or string.find(hit, "Bridge") == 1, `the way into the vault is blocked by {hit} ({t})`)
			end
		end
		-- The whole thing hollow: inside the mountain, under its ground.
		for _, p in { C[1], C[#C], { x = W.x, y = W.y + W.high, z = W.z } } do
			assert(p.y + 8 < Island.sample(p.x, p.z).h - 12, "the shaft or vault pokes through the ground")
		end
		local Cv = Temple.CAVE
		assert(Cv.y + Cv.high < Island.sample(Cv.x, Cv.z).h - 12, "the cave pokes through the ground")
	end)

	test("temple: the masks taken, set on the altar in the carving's order; a wrong one drops them all", function()
		local s = Temple.fresh()
		local function at(id)
			local p = Temple.SPOTS[id]
			return p.x, p.y, p.z
		end
		local dx, dy, dz = at("dawn")
		assert(Temple.take(s, "dawn", dx + 40, dy, dz) == "far", "taken from 40 studs")
		for _, id in Temple.IDS do
			assert(Temple.take(s, id, at(id)) == "took", `{id}: not taken`)
			assert(Temple.take(s, id, at(id)) == "have", `{id}: taken twice`)
		end
		assert(Temple.count(s) == 4, "not four held")
		local A = Temple.ALTAR
		assert(Temple.place(s, "dawn", A.x + 40, A.y + 3, A.z) == "far", "placed from 40 studs")
		assert(Temple.place(s, "dawn", A.x, A.y + 3, A.z) == "set")
		assert(Temple.place(s, "dusk", A.x, A.y + 3, A.z) == "wrong", "the wrong mask went on")
		assert(#s.set == 0, "a wrong one left masks on")
		for k, id in Temple.ORDER do
			local r = Temple.place(s, id, A.x, A.y + 3, A.z)
			assert(r == (if k == 4 then "open" else "set"), `{id}: {r}`)
		end
		assert(s.open, "not open")
		-- Kept as text and back.
		local back = Temple.decode(Temple.encode(s))
		assert(back.open and Temple.count(back) == 4, "encode/decode")
		assert(Temple.count(Temple.decode("have=dawn,bogus;set=;open=0")) == 1, "a bogus mask kept")
		-- Not without the masks.
		local none = Temple.fresh()
		assert(Temple.place(none, "dawn", A.x, A.y + 3, A.z) ~= "set", "set a mask nobody had")
	end)

	test("temple: walked from Old Kimo to the Sun Vault on the server; the prize paid exactly once", function()
		local paid = {}
		local sq = SideQuests.new(nil, function(uid, q)
			table.insert(paid, { uid = uid, id = q.id })
			return true
		end)
		local server = Server.new({ sideQuests = sq })
		local U = 41
		assert(server:act(U, "take", "dawn", 0, 0, 0) == nil, "acted before loading")
		sq:load(U)
		local q = Quests.byId.temple
		local function walk(i)
			local st = q.steps[i]
			return sq:touch(U, st.x, st.z, st.y + 3, SideQuests.flags(sq.progress[U], false, false, false, false, sq.state[U]))
		end
		-- Old Kimo, the map.
		-- (progress: the step a player is on next.)
		walk(1)
		assert(sq.progress[U].temple == 2, `kimo: step {sq.progress[U].temple}`)
		walk(2)
		assert(sq.progress[U].temple == 3, "the map")
		-- The altar does nothing without the masks.
		walk(3)
		assert(sq.progress[U].temple == 3, "the altar's step without the masks")
		for _, id in Temple.IDS do
			local p = Temple.SPOTS[id]
			assert(server:act(U, "take", id, p.x + 30, p.y, p.z) == "far", `{id}: taken from afar`)
			assert(server:act(U, "take", id, p.x, p.y, p.z) == "took", `{id}: not taken`)
			assert(sq.state[U][Temple.key(id)] == 1, `{id}: not saved`)
		end
		assert(sq.state[U][Temple.MASKS_KEY] == 1, "all four not flagged")
		walk(3)
		assert(sq.progress[U].temple == 4, "the altar")
		-- The door stays shut until the altar's done.
		walk(4)
		assert(sq.progress[U].temple == 4, "through a sealed door")
		local A = Temple.ALTAR
		assert(server:act(U, "place", "noon", A.x, A.y + 3, A.z) == "wrong")
		for k, id in Temple.ORDER do
			assert(server:act(U, "place", id, A.x, A.y + 3, A.z) == (if k == 4 then "open" else "set"), `{id}: not set`)
		end
		assert(sq.state[U][Temple.OPEN_KEY] == 1, "the door's flag")
		walk(4)
		assert(sq.progress[U].temple == 5, "the door")
		walk(5)
		assert(sq.progress[U].temple == Quests.DONE, "not finished at the chest")
		assert(#paid == 1 and paid[1].id == "temple", `paid {#paid} times`)
		-- Walking it again, rejoining, a catch-up: nothing more.
		for i = 1, 5 do
			walk(i)
		end
		assert(not sq:owed(U) and #sq:catchUp(U) == 0, "owed again")
		assert(#paid == 1, `paid {#paid} times`)
		-- Rejoining keeps the masks (from the saved keys); the altar's set is only this server's.
		server:forget(U)
		local s = server:state(U)
		assert(Temple.count(s) == 4 and s.open, "the masks or the door lost on a rejoin")
	end)

	test("temple: the shrine's stairway stands over the ground, the altar on its terrace, the door's prompt by it", function()
		local D = Temple.DOOR
		local steps, last = 0, nil
		for _, sp in Temple.spots() do
			local c, sn = math.cos(sp.yaw or 0), math.sin(sp.yaw or 0)
			for _, p in sp.pieces or sp.make() do
				if p.n == "ShrineStep" then
					steps += 1
					local x, z = sp.x + p.u * c + p.v * sn, sp.z - p.u * sn + p.v * c
					local top = sp.y - 0.6 + p.y + p.h / 2
					-- Its tread clear of the ground across its width (the trench cut for it).
					for _, side in { -2.5, 0, 2.5 } do
						local gx, gz = x - D.dz * side, z + D.dx * side
						local g = Island.sample(gx, gz).h
						assert(top - g > 0.2, `a step's tread {top - g} over the ground`)
					end
					if last then
						assert(top - last > 0.5 and top - last < 1.3, `a {top - last} step`)
					end
					last = top
				end
			end
		end
		assert(steps >= 8, `{steps} steps`)
		assert(last and math.abs(last - Temple.ALTAR.y) < 1.4, `the stairway ends {last} by a terrace at {Temple.ALTAR.y}`)
		-- The door's prompt on the threshold; the altar on the rim's flat.
		local P = Temple.DOOR_PROMPT
		assert(math.sqrt((P.x - D.x) ^ 2 + (P.z - D.z) ^ 2) < 7, "the door's prompt is far from it")
		local A = Temple.ALTAR
		assert(math.abs(Island.sample(A.x, A.z).h - A.y) < 1.5, "the altar floats or is buried")
	end)

	test("temple: a rowboat on the beach rows out to Old Margaret's deck by the Moon Mask, and back", function()
		local B, S, A, K, M = Temple.ROW_BEACH, Temple.ROW_SHORE, Temple.ROW_ARRIVE, Temple.ROW_BACK, Temple.ROW_MOORED
		assert(B.y > Island.WATER + 0.3, `the beach rowboat sits in the sea ({B.y})`)
		assert(S.y - 3 > Island.WATER + 0.3, "you land back on the beach in the sea")
		assert((S.x - B.x) ^ 2 + (S.z - B.z) ^ 2 < 10 ^ 2, "you land back far from the rowboat")
		local moon = Temple.SPOTS.moon
		local d = math.sqrt((A.x - moon.x) ^ 2 + (A.z - moon.z) ^ 2)
		assert(d < 14, `you arrive {d} from the Moon Mask`)
		assert(math.sqrt((K.x - A.x) ^ 2 + (K.z - A.z) ^ 2) < 8, "the row back prompt is out of reach of where you land")
		assert(math.sqrt((K.x - M.x) ^ 2 + (K.z - M.z) ^ 2) < 6, "the row back prompt is far from the moored boat")
		local kinds = {}
		for _, sp in Temple.spots() do
			kinds[sp.kind] = sp
		end
		assert(kinds.templerow and kinds.templemoored, "the rowboats aren't drawn")
		local n, sign = 0, false
		for _, p in kinds.templerow.make() do
			n += 1
			if p.n == "RowSign" then
				sign = p.text == "TO THE WRECK"
			end
		end
		assert(n >= 20 and sign, `the beach rowboat has {n} pieces and no sign`)
	end)

	test("temple: a rumour, a findable secret, its Warp spot on the rim, a page in the Explorer's Book", function()
		local rumour = false
		for _, r in Places.RUMOURS do
			rumour = rumour or r.id == "temple"
		end
		assert(rumour, "no rumour")
		assert(Places.FINDABLE.temple, "not findable")
		local W = Temple.VAULT
		assert(Places.entered("temple", W.x, W.y + 3, W.z) and Places.entered("temple", Temple.COURSE[1].x, Temple.COURSE[1].y + 3, Temple.COURSE[1].z), "not found inside")
		assert(not Places.entered("temple", Temple.ALTAR.x, Temple.ALTAR.y + 3, Temple.ALTAR.z), "found from the rim")
		assert(Places.underground(W.x, W.y + 3, W.z) and Places.underground(Temple.CAVE.x, Temple.CAVE.y + 3, Temple.CAVE.z), "the vault or cave isn't underground")
		local spot = Places.secretSpot("temple")
		assert(spot and math.abs(spot.y - Island.sample(spot.x, spot.z).h) < 1.5, "the Warp spot isn't on the ground")
		local page = false
		for _, p in Book.PAGES do
			page = page or p.id == "secret:temple"
		end
		assert(page, "no book page")
	end)
end
