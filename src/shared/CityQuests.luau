--!strict
-- The everyday Side Quests in Meridian City (Kegan's approved plan, 2026-12-18: "quests galore",
-- at the usual pay). Where their people stand and where each stop is, worked out from the city
-- itself (shared/Metro, shared/Businesses, shared/Harbour), so they move with it. Plain
-- arithmetic: shared/SideQuests makes the quests from these, shared/QuestProps puts the people and
-- things at them, and the tests check every spot.
--
--   CityQuests.fares()      Sal the cabbie at the Lollipop Lodge by the city's square, and five
--                           fares across the city, each to drive before the meter runs out
--   CityQuests.dumplings()  Auntie Mei's dim sum shop in Chinatown and four shops to take hot
--                           dumplings to, each before they go cold
--   CityQuests.crates()     Foreman Hank in the Seaport's container yard, and five crates, each to
--                           carry to its boat before the horn
--   CityQuests.biscuit()    Tess by the city's square, and the trail her lost dog left round the
--                           blocks behind it
--   CityQuests.busker()     Leroy at Meridian Square's subway steps, and where his guitar, its case
--                           and his strings ended up
--   CityQuests.paint()      Zia's blank wall on a park's edge, and four shops with her paint colours
--   CityQuests.cats()       Captain Reyes at the fire station, and three park trees with a cat stuck
--                           up each (a ladder, a stack of crates, a ladder a firefighter holds)
--   CityQuests.torn()       the Midnight Museum secret's five torn pieces of The Midnight Garden
--                           round the city (shared/Museum, shared/SideQuests "museum")
--   CityQuests.mascot()     Comet, the Meteors' mascot, on the arena's plaza, and the four parts of
--                           his costume left round downtown
--
-- A stand: { x, y, z (the sidewalk's top), yaw (the way a person standing there faces: +v of a
-- QuestProps group, out of the shop toward the street), u, v (the city's frame), name?, kind?,
-- district? }. A shop's door is at the business's (x, z); its yaw faces in, so out is -(sin, cos).

local roblox: any = (getfenv(1) :: any).game
local function shared(name: string): any
	return if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name))
		else (require :: any)("./" .. name)
end
local Metro = shared("Metro")
local Businesses = shared("Businesses")
local Harbour = shared("Harbour")
local CityServices = shared("CityServices")
local Museum = shared("Museum")

local CityQuests = {}

export type Stand = { x: number, y: number, z: number, yaw: number, u: number, v: number, name: string?, kind: string?, district: string?, key: string? }

CityQuests.OUT = 4 -- how far out of a shop's door its people stand
CityQuests.STOP = 6.5 -- how far out of the door a stop's spot is (a car at the kerb reaches it)
-- The heights a player's middle must be between at a city stop (not the sewer under the street,
-- not a rooftop over it: shared/SideQuests' band).
CityQuests.BAND = { Metro.Y - 3, Metro.Y + 40 }

-- Out of a business's door, `out` studs toward the street and `side` along the shop front.
local function atShop(b: any, out: number, side: number): Stand
	local ox, oz = -math.sin(b.yaw), -math.cos(b.yaw)
	-- (Along the front: out turned a quarter to the left.)
	local sx, sz = oz, -ox
	local x, z = b.x + ox * out + sx * side, b.z + oz * out + sz * side
	local u, v = Metro.toCity(x, z)
	return { x = x, y = b.y, z = z, yaw = math.atan2(ox, oz), u = u, v = v, name = b.name, kind = b.kind, district = b.district, key = b.key }
end
CityQuests.atShop = atShop

-- Blocks along the streets, as a car drives them (the city's streets are a grid): the distance
-- from one stand to another.
local function blocks(a: Stand, b: Stand): number
	return math.abs(a.u - b.u) + math.abs(a.v - b.v)
end
CityQuests.blocks = blocks

-- Seconds to drive from a to b in time: the starter car's pace on city streets with the corners
-- (about 34 studs a second), plus a little to get going, in whole fives.
function CityQuests.driveTime(a: Stand, b: Stand): number
	return math.ceil((14 + blocks(a, b) / 34) / 5) * 5
end

-- Seconds to run from a to b (on the quays: no streets), at a jog with the turns.
function CityQuests.runTime(a: Stand, b: Stand): number
	local d = math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2)
	return math.ceil((8 + d / 13) / 5) * 5
end

local meridian: { any }? = nil
local function shops(): { any }
	if meridian then
		return meridian
	end
	local out = {}
	for _, b in Businesses.all() do
		-- (Not in the Cartopia Raceway's arena: its streets are closed.)
		-- (And on a street, its door on the sidewalk: not in from a tower's plaza.)
		if string.sub(b.key, 1, 2) == "m:" and not Metro.inArena(b.x, b.z, 40) then
			local u, v = Metro.toCity(b.x, b.z)
			local off = math.huge
			for _, l in Metro.U_LINES do
				off = math.min(off, math.abs(u - l))
			end
			for _, l in Metro.V_LINES do
				off = math.min(off, math.abs(v - l))
			end
			-- (Not on the city's outer streets: the rim's cliffs are close behind them.)
			local outer = math.min(math.abs(u - Metro.U0), math.abs(u - Metro.U1), math.abs(v - Metro.V0), math.abs(v - Metro.V1))
			if off < 30 and outer > 40 then
				table.insert(out, b)
			end
		end
	end
	-- (By key: the same order everywhere.)
	table.sort(out, function(a, c)
		return a.key < c.key
	end)
	meridian = out
	return out
end

-- The business of a kind (and district, if given) whose street distance from `from` is nearest
-- `want`, not one already used.
local pick: (from: Stand, kind: string, district: string?, want: number, used: { [string]: boolean }) -> any
function pick(from: Stand, kind: string, district: string?, want: number, used: { [string]: boolean }): any
	local best, bestD = nil, math.huge
	for _, b in shops() do
		if b.kind == kind and (district == nil or b.district == district) and not used[b.key] then
			local s = atShop(b, 0, 0)
			local d = math.abs(blocks(from, s) - want)
			if d < bestD then
				best, bestD = b, d
			end
		end
	end
	if not best and district then
		-- (None of that kind on that district's streets: anywhere.)
		return pick(from, kind, nil, want, used)
	end
	assert(best, `no {kind} in Meridian`)
	used[best.key] = true
	return best
end

-- (For shared/Story's errands too.)
CityQuests.pick = pick
CityQuests.shops = shops

-- The business of a kind nearest (u, v) in the city's frame.
local function nearest(kind: string, u: number, v: number): any
	local best, bestD = nil, math.huge
	for _, b in shops() do
		if b.kind == kind then
			local bu, bv = Metro.toCity(b.x, b.z)
			local d = math.abs(bu - u) + math.abs(bv - v)
			if d < bestD then
				best, bestD = b, d
			end
		end
	end
	return best
end

-- ---- Rush Hour Fares ----------------------------------------------------------------------------
-- Sal's cab is in the shop, and five fares are waiting: drive each in your own car. Sal stands at
-- the taxi rank outside the hotel by the city's square; each fare waits at the kerb where the last
-- one got out.
export type Fare = { stop: Stand, wait: Stand, who: string, look: string, does: string, kind: string, time: number }
CityQuests.FARES = {
	{ who = "Mrs. Pennywhistle", look = "fare1", kind = "bistro", district = "market", want = 1000, does = "is off to lunch at" },
	{ who = "Dash", look = "fare2", kind = "gallery", district = "downtown", want = 1100, does = "has a painting to hang at" },
	{ who = "Coach Bruno", look = "fare3", kind = "gym", district = nil, want = 900, does = "is late for his class at" },
	{ who = "Mr. Sterling", look = "fare4", kind = "hotel", district = nil, want = 1100, does = "is checking in at" },
	{ who = "DJ Nova", look = "fare5", kind = "vinyl", district = "old", want = 1200, does = "has a crate of records for" },
} :: { { [string]: any } }
local faresCache: any = nil
function CityQuests.fares(): { rank: Stand, sal: Stand, fares: { Fare } }
	if faresCache then
		return faresCache
	end
	-- The hotel nearest the city's square (the first block right of the highway's end).
	local U, V = Metro.U_LINES, Metro.V_LINES
	local su, sv = (U[10] + U[11]) / 2, (V[1] + V[2]) / 2
	local hotel = nearest("hotel", su, sv)
	local sal = atShop(hotel, CityQuests.OUT, -7)
	local rank = atShop(hotel, CityQuests.STOP, 0)
	local used: { [string]: boolean } = { [hotel.key] = true }
	local out: { Fare } = {}
	local from = rank
	for _, f in CityQuests.FARES do
		local b = pick(from, f.kind, f.district, f.want, used)
		local stop = atShop(b, CityQuests.STOP, 0)
		table.insert(out, { stop = stop, wait = atShop(b, CityQuests.OUT, 5), who = f.who, look = f.look, does = f.does, kind = f.kind, time = CityQuests.driveTime(from, stop) })
		from = stop
	end
	faresCache = { rank = rank, sal = sal, fares = out }
	return faresCache
end

-- ---- Dumpling Dash ------------------------------------------------------------------------------
-- Auntie Mei's dim sum shop in Chinatown, and four shops round about that ordered: take each its
-- basket before it goes cold. Gone cold, it's back to Mei's for a hot one.
export type Order = { stop: Stand, who: Stand, name: string, look: string, kind: string, time: number }
CityQuests.ORDERS = {
	{ kind = "herbal", want = 420, look = "orderA" },
	{ kind = "tea", want = 560, look = "orderB" },
	{ kind = "games", want = 480, look = "orderC" },
	{ kind = "florist", want = 640, look = "orderD" },
}
local dumplingsCache: any = nil
function CityQuests.dumplings(): { shop: Stand, mei: Stand, orders: { Order } }
	if dumplingsCache then
		return dumplingsCache
	end
	-- The dim sum shop nearest Chinatown's middle (shared/Metro.CHINATOWN: blocks i 1 to 4, j 4 to 7).
	local U, V = Metro.U_LINES, Metro.V_LINES
	local C = Metro.CHINATOWN
	local cu, cv = (U[C[1]] + U[C[2] + 1]) / 2, (V[C[3]] + V[C[4] + 1]) / 2
	local b0 = nearest("dimsum", cu, cv)
	local shop = atShop(b0, CityQuests.STOP, 0)
	-- (Out past the dim sum shop's awning, before its door and clear of Chinatown's lantern posts, so
	-- her ❗ and her cart stay clear of them: tools/check/giverclear.mjs.)
	local mei = atShop(b0, CityQuests.OUT + 4, 0)
	local used: { [string]: boolean } = { [b0.key] = true }
	local out: { Order } = {}
	local from = shop
	for _, o in CityQuests.ORDERS do
		local b = pick(from, o.kind, "chinatown", o.want, used)
		local stop = atShop(b, CityQuests.STOP, 0)
		-- (Long enough from the last shop, or from Mei's with a hot basket after one went cold.)
		local time = math.max(CityQuests.driveTime(from, stop), CityQuests.driveTime(shop, stop))
		table.insert(out, { stop = stop, who = atShop(b, CityQuests.OUT, -5), name = b.name, look = o.look, kind = o.kind, time = time })
		from = stop
	end
	dumplingsCache = { shop = shop, mei = mei, orders = out }
	return dumplingsCache
end

-- ---- Dockside Crates ----------------------------------------------------------------------------
-- The Seaport's harbour (shared/Harbour): Foreman Hank by a pallet of five crates between the
-- container stacks and the cranes; each crate stencilled with its boat's name, to carry to it
-- before the horn. In the harbour block's frame (u, v from its middle), on the quays' top.
export type Boat = { name: string, stop: Stand, drop: Stand, time: number }
local function harbourStand(u: number, v: number, face: number): Stand
	local hu, hv = Metro.harbourBlock()
	local x, z = Metro.toWorld(hu + u, hv + v)
	-- (face: a turn in the city's frame, from +v; the world's yaw adds the city's own.)
	return { x = x, y = Metro.Y - 0.6 + Harbour.G, z = z, yaw = Metro.YAW + face, u = hu + u, v = hv + v }
end
CityQuests.harbourStand = harbourStand
local B = Harbour.BASIN
local P = Harbour.PIER
-- Each boat (shared/Harbour.build: where it's moored) and where its crate goes down, on the quay
-- or deck beside it. face: the way someone there faces (toward the boat).
CityQuests.BOATS = {
	{ name = "SALTY SUE", u = B.u0 - 7, v = 76, face = math.pi / 2 }, -- the trawler, on the west quay
	{ name = "BIG BERTHA", u = P.u - P.w / 2 + 3, v = 10, face = -math.pi / 2 }, -- the tug, on the pier
	{ name = "LITTLE TOOT", u = 112, v = B.v0 - 6, face = 0 }, -- the other tug, on the south quay
	{ name = "SEA BREEZE", u = Harbour.JETTY.u, v = Harbour.JETTY.v0 + 10, face = -math.pi / 2 }, -- a yacht, on the jetty
	{ name = "LIGHTHOUSE", u = Harbour.HEAD.u, v = Harbour.HEAD.v - 7, face = math.pi }, -- the lighthouse, on the pier's head
}
local cratesCache: any = nil
function CityQuests.crates(): { yard: Stand, hank: Stand, pallet: Stand, boats: { Boat } }
	if cratesCache then
		return cratesCache
	end
	-- (Between the container stacks and the cranes' rails, west of the first crane.)
	local yard = harbourStand(-92, -96, 0)
	local hank = harbourStand(-100, -104, math.pi / 2)
	local pallet = harbourStand(-92, -103, 0)
	local out: { Boat } = {}
	for _, b in CityQuests.BOATS do
		local stop = harbourStand(b.u, b.v, b.face)
		table.insert(out, { name = b.name, stop = stop, drop = stop, time = CityQuests.runTime(yard, stop) })
	end
	cratesCache = { yard = yard, hank = hank, pallet = pallet, boats = out }
	return cratesCache
end

-- A chain of shops: each the kind asked for (district too, if given) about `want` along the streets
-- from the last; { stop (on the sidewalk), thing (where a thing lies by its door), name, kind } each.
local function chain(from: Stand, list: { { [string]: any } }, used: { [string]: boolean }): { { [string]: any } }
	local out = {}
	for _, e in list do
		local b = pick(from, e.kind, e.district, e.want, used)
		local stop = atShop(b, CityQuests.STOP, 0)
		table.insert(out, { stop = stop, thing = atShop(b, CityQuests.OUT, e.side or 5), name = b.name, kind = b.kind })
		from = stop
	end
	return out
end

-- A stand on a park block's edge (i, j: shared/Metro's block), `side` (+1 or -1) along u ("u") or
-- v ("v") from its middle, `along` studs along that edge, facing out to the street.
local function parkStand(i: number, j: number, axis: string, side: number, along: number, inset: number?): Stand
	local U, V = Metro.U_LINES, Metro.V_LINES
	local bu, bv = (U[i] + U[i + 1]) / 2, (V[j] + V[j + 1]) / 2
	local d = Metro.STEP / 2 - (inset or 22)
	local u = if axis == "u" then bu + side * d else bu + along
	local v = if axis == "v" then bv + side * d else bv + along
	local x, z = Metro.toWorld(u, v)
	-- (Facing out: +u is a quarter turn from +v in the city's frame.)
	local face = if axis == "v" then (if side > 0 then 0 else math.pi) else (if side > 0 then math.pi / 2 else -math.pi / 2)
	return { x = x, y = Metro.Y + 0.4, z = z, yaw = Metro.YAW + face, u = u, v = v }
end
CityQuests.parkStand = parkStand

-- ---- Where's Biscuit? ---------------------------------------------------------------------------
-- Tess on the city's square's edge: her dog Biscuit slipped his lead. His trail runs past four
-- shops round the blocks behind it (paw prints, a tipped bin, a dug-up planter), and he's begging
-- at the burger bar at the end of it.
CityQuests.TRAIL = {
	{ kind = "bagels", want = 360 },
	{ kind = "deli", want = 380 },
	{ kind = "florist", want = 360 },
	{ kind = "burgers", want = 400 },
}
local biscuitCache: any = nil
function CityQuests.biscuit(): { tess: Stand, trail: { any } }
	if biscuitCache then
		return biscuitCache
	end
	-- (The square: the first block right of the highway's end; its side on the next street up.)
	local tess = parkStand(10, 1, "v", 1, -60)
	biscuitCache = { tess = tess, trail = chain(tess, CityQuests.TRAIL, {}) }
	return biscuitCache
end

-- ---- Busker's Blues -----------------------------------------------------------------------------
-- Leroy plays by Meridian Square's subway steps. Someone ran off with his guitar; it, its case and
-- his strings turned up at three shops round about.
CityQuests.LOST = {
	{ kind = "vinyl", want = 320 },
	{ kind = "bistro", want = 360 },
	{ kind = "gallery", want = 380 },
}
local buskerCache: any = nil
function CityQuests.busker(): { leroy: Stand, lost: { any } }
	if buskerCache then
		return buskerCache
	end
	local st: any = nil
	for _, s in Metro.stations() do
		if s.name == "Meridian Square" then
			st = s
		end
	end
	-- (Beside the steps' way in, on the path, facing the street the way you come up: exitYaw.)
	local yaw = st.exitYaw + math.pi
	local fx, fz = math.sin(yaw), math.cos(yaw)
	-- (Off to the side of the path: a quarter turn from facing.)
	local x, z = st.exitX + fz * 7 + fx * 2, st.exitZ - fx * 7 + fz * 2
	local u, v = Metro.toCity(x, z)
	local leroy: Stand = { x = x, y = Metro.Y + 0.4, z = z, yaw = yaw, u = u, v = v, name = st.name }
	buskerCache = { leroy = leroy, lost = chain(leroy, CityQuests.LOST, {}) }
	return buskerCache
end

-- ---- Paint the Town -----------------------------------------------------------------------------
-- Zia, a street artist, by a big blank wall on the edge of the park at Market's corner (block i 7,
-- j 2): four colours to fetch from the shops that have them, then her mural goes up.
CityQuests.COLOURS = {
	{ kind = "florist", want = 380, colour = "#e53935", name = "Rose Red" },
	{ kind = "juice", want = 360, colour = "#fdd835", name = "Lemon Yellow" },
	{ kind = "tea", want = 400, colour = "#43a047", name = "Matcha Green" },
	{ kind = "vinyl", want = 380, colour = "#1e88e5", name = "Record Blue" },
}
local paintCache: any = nil
function CityQuests.paint(): { zia: Stand, wall: Stand, shops: { any } }
	if paintCache then
		return paintCache
	end
	local wall = parkStand(7, 2, "v", -1, 30, 34)
	local zia = parkStand(7, 2, "v", -1, 4, 24)
	paintCache = { zia = zia, wall = wall, shops = chain(zia, CityQuests.COLOURS, {}) }
	return paintCache
end

-- ---- Mascot Mix-Up ------------------------------------------------------------------------------
-- Comet, the Meridian Meteors' mascot, on the arena's plaza by its doors (shared/Arena: the front
-- faces Meridian Ave, u 0), out of his costume: its head, gloves, tail and shoes went missing
-- round downtown.
CityQuests.COSTUME = {
	{ kind = "boutique", want = 380, part = "head" },
	{ kind = "gym", want = 400, part = "gloves" },
	{ kind = "juice", want = 360, part = "tail" },
	{ kind = "shoes", want = 380, part = "shoes" },
}
local mascotCache: any = nil
function CityQuests.mascot(): { comet: Stand, parts: { any } }
	if mascotCache then
		return mascotCache
	end
	-- (On the plaza, inside the block's lots, beside the doors: the arena's middle is v 11130.)
	local u, v = -34, 11130 + 26
	local x, z = Metro.toWorld(u, v)
	local comet: Stand = { x = x, y = Metro.Y + 0.4, z = z, yaw = Metro.YAW + math.pi / 2, u = u, v = v }
	mascotCache = { comet = comet, parts = chain(comet, CityQuests.COSTUME, {}) }
	return mascotCache
end

-- ---- Cat Up a Tree -----------------------------------------------------------------------------
-- Captain Reyes outside the fire station (shared/CityServices): three cats stuck up park trees
-- (the city's own street trees, client/CityProps' "tree@1"), each on a bough out at the canopy's
-- edge. Up the first by a ladder, the second by a stack of crates (on foot), the third by a ladder
-- a firefighter holds. In each tree's frame (+v out from the trunk to the bough, y over its foot):
CityQuests.BOUGH_Y = 10 -- the bough's top
CityQuests.LADDER_H = 12 -- the ladder's climbable truss (whole studs: 2 a side), its foot on the ground
CityQuests.CRATE_H = 2.5 -- each crate in the stairs (4 stacks: 2.5, 5, 7.5, 10)
CityQuests.TREES = {
	{ u = -854, v = 10036, how = "ladder" },
	{ u = 119, v = 9698, how = "crates" },
	{ u = -820, v = 10119, how = "crew" },
}
export type Tree = { x: number, y: number, z: number, yaw: number, scale: number, out: number, how: string, bough: Stand }
-- The bough's middle, out from the trunk (r: the canopy's edge for a tree of this scale).
function CityQuests.boughOut(scale: number): number
	return 6 * scale + 0.3
end
local catsCache: any = nil
function CityQuests.cats(): { reyes: Stand, trees: { Tree } }
	if catsCache then
		return catsCache
	end
	local fire: any = nil
	for _, b in CityServices.buildings() do
		if b.id == "firehouse" then
			fire = b
		end
	end
	-- (Out on the forecourt, to the side of the bays: its front faces +u.)
	local u, v = fire.u + fire.front + 8, fire.v + 30
	local x, z = Metro.toWorld(u, v)
	local reyes: Stand = { x = x, y = Metro.Y + 0.4, z = z, yaw = Metro.YAW + math.pi / 2, u = u, v = v }
	local props = Metro.props()
	local trees: { Tree } = {}
	for _, t in CityQuests.TREES do
		-- The park tree there, and the way out from it with most room (nothing else within the
		-- bough, the ladder or the crates' reach).
		local tx, tz = Metro.toWorld(t.u, t.v)
		local tree: any, best = nil, math.huge
		for _, q in props do
			if q.name == "tree@1" then
				local d = (q.x - tx) ^ 2 + (q.z - tz) ^ 2
				if d < best then
					tree, best = q, d
				end
			end
		end
		local out = CityQuests.boughOut(tree.scale)
		local bestYaw, room = 0, -1
		for k = 0, 15 do
			local yaw = k / 16 * math.pi * 2
			local sx, sz = math.sin(yaw), math.cos(yaw)
			local least = math.huge
			for _, q in props do
				if q ~= tree and q.name ~= "car" then
					-- (Along the line from the trunk out past the ladder or the crates.)
					for r = out - 2, out + 13, 3 do
						least = math.min(least, (q.x - (tree.x + sx * r)) ^ 2 + (q.z - (tree.z + sz * r)) ^ 2)
					end
				end
			end
			if least > room then
				bestYaw, room = yaw, least
			end
		end
		local bx, bz = tree.x + math.sin(bestYaw) * out, tree.z + math.cos(bestYaw) * out
		local bu, bv = Metro.toCity(bx, bz)
		table.insert(trees, {
			x = tree.x,
			y = tree.y,
			z = tree.z,
			yaw = bestYaw,
			scale = tree.scale,
			out = out,
			how = t.how,
			bough = { x = bx, y = tree.y + CityQuests.BOUGH_Y, z = bz, yaw = bestYaw, u = bu, v = bv },
		})
	end
	catsCache = { reyes = reyes, trees = trees }
	return catsCache
end

-- ---- The Midnight Garden's torn pieces (the Midnight Museum secret, shared/Museum) ---------------
-- The thief tore the museum's famous painting in five and dropped the pieces across the city: a
-- Chinatown noodle bar's steamer, a fishmonger's crate stack in the Seaport, a bank's revolving
-- door in the Financial district, the arena's lost-and-found box, and a crate of records outside an
-- old-town record shop. Each has a symbol and a number on its back: the order of the vault's
-- plates (shared/Museum.ORDER).
export type Torn = { stop: Stand, thing: Stand, name: string, kind: string, symbol: string, number: number, where: string }
CityQuests.TORN = {
	{ kind = "ramen", district = "chinatown", want = 1500, symbol = "Moon", where = "steamer" },
	{ kind = "fish", district = "seaport", want = 2400, symbol = "Sun", where = "crates" },
	{ kind = "bank", district = "financial", want = 1200, symbol = "Star", where = "door" },
	{ arena = true, symbol = "Eye", where = "lostfound" },
	{ kind = "vinyl", district = "old", want = 1400, symbol = "Comet", where = "records" },
}
local tornCache: any = nil
function CityQuests.torn(): { Torn }
	if tornCache then
		return tornCache
	end
	-- (Not a shop another city quest already stops at.)
	local used: { [string]: boolean } = {}
	local function take(list: { any }, field: string)
		for _, e in list do
			local st = e[field]
			if st and st.key then
				used[st.key] = true
			end
		end
	end
	take(CityQuests.fares().fares, "stop")
	take(CityQuests.dumplings().orders, "stop")
	take(CityQuests.biscuit().trail, "stop")
	take(CityQuests.busker().lost, "stop")
	take(CityQuests.paint().shops, "stop")
	take(CityQuests.mascot().parts, "stop")
	used[CityQuests.dumplings().shop.key or ""] = true
	-- (Each symbol's number: where it comes in the plates' order.)
	local number: { [string]: number } = {}
	for k, i in Museum.ORDER do
		number[Museum.SYMBOLS[i]] = k
	end
	local g = Museum.spots().guard
	local u0, v0 = Metro.toCity(g.x, g.z)
	local from: Stand = { x = g.x, y = g.y, z = g.z, yaw = g.yaw, u = u0, v = v0 }
	local out: { Torn } = {}
	for _, t in CityQuests.TORN do
		if t.arena then
			-- The arena's lost-and-found, on its plaza the other side of the doors from Comet
			-- (CityQuests.mascot: the arena's middle is v 11130).
			local u, v = -34, 11130 - 26
			local x, z = Metro.toWorld(u, v)
			local stop: Stand = { x = x, y = Metro.Y + 0.4, z = z, yaw = Metro.YAW + math.pi / 2, u = u, v = v }
			local tu, tv = u - 4, v
			local tx, tz = Metro.toWorld(tu, tv)
			local thing: Stand = { x = tx, y = stop.y, z = tz, yaw = stop.yaw, u = tu, v = tv }
			table.insert(out, { stop = stop, thing = thing, name = "Meridian Arena", kind = "arena", symbol = t.symbol, number = number[t.symbol], where = t.where })
			from = stop
		else
			local b = pick(from, t.kind, t.district, t.want, used)
			local stop = atShop(b, CityQuests.STOP, 0)
			table.insert(out, { stop = stop, thing = atShop(b, CityQuests.OUT, 5), name = b.name, kind = b.kind, symbol = t.symbol, number = number[t.symbol], where = t.where })
			from = stop
		end
	end
	tornCache = out
	return out
end

return CityQuests
