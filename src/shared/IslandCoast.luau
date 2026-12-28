--!strict
-- Mango Key's countryside dressing (shared/Island has its ground and the Coast Road): palm groves
-- along the beaches and over the lowland, the road's low stone walls, wooden road signs and the
-- Sunset Lookout (a timber deck out over the sea side, with benches and a telescope). All as spots
-- for client/Farmland: { x, y, z, yaw, make, city } whose pieces are in shared/FarmProps' shape.
--
-- Each spot's frame sits at y = 0 (its y is SINK, 0.6), so its pieces carry their real heights.
-- Plain arithmetic, so the tests and the preview tools can use it.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Island = shared("Island")
local Kit = shared("IslandKit")
local Spots = shared("IslandSpots")
local Exit = shared("FathomExit")

local Coast = {}

type Piece = { [string]: any }
export type Spot = { x: number, y: number, z: number, yaw: number, make: () -> { Piece }, city: boolean?, kind: string }

local SINK = 0.6
local CELL = 192 -- studs per side of a dressing spot
local PALM_GRID = 34 -- one palm at most per this square
local hash = Island.hash

-- ---- Where palms grow ---------------------------------------------------------------------------

export type Palm = { x: number, z: number, y: number, seed: number, toward: number }

-- The palms over the island (not Port Sol's, which shared/IslandTown plants): thick along the
-- beaches' top edge, thinner across the lowland, none on the road, the town or Mount Ember's bare
-- slopes. Each leans out toward the sea.
local palmsCache: { Palm }? = nil
function Coast.palms(): { Palm }
	if palmsCache then
		return palmsCache
	end
	local out: { Palm } = {}
	local B = Island.BOX
	for ix = math.floor(B.x0 / PALM_GRID), math.ceil(B.x1 / PALM_GRID) do
		for iz = math.floor(B.z0 / PALM_GRID), math.ceil(B.z1 / PALM_GRID) do
			local jx = hash(ix, iz, 301) - 0.5
			local jz = hash(ix, iz, 302) - 0.5
			local x = (ix + 0.5 + jx * 0.8) * PALM_GRID
			local z = (iz + 0.5 + jz * 0.8) * PALM_GRID
			local _, s = Island.natural(x, z)
			if s < Island.BEACH * 0.55 then
				continue -- (the sand by the water stays open)
			end
			local chance
			if s < Island.BEACH + 40 then
				chance = 0.6 -- the beach's top edge
			else
				chance = 0.17
			end
			if hash(ix, iz, 303) > chance then
				continue
			end
			if Island.volcanoRise(x, z) > 24 then
				continue
			end
			if Island.townWeight(x, z) > 0.05 then
				continue
			end
			local rd = Island.road(x, z, 40)
			if rd and rd < Island.ROAD_HALF + 9 then
				continue
			end
			if Coast.onLookout(x, z, 14) then
				continue
			end
			if #Island.ember(x, z, Island.EMBER.half + 8) > 0 then
				continue -- (off Mount Ember's road)
			end
			if Exit.near(x, z, 4) then
				continue -- (Fathom's tunnel comes up here: shared/FathomExit)
			end
			if Spots.covers(x, z, 8) then
				continue -- (the coast spots plant their own: shared/IslandSpots)
			end
			if Island.airstrip(x, z) < 14 or Island.plantation(x, z) < 14 or Island.inDunes(x, z, 10) or Island.inMangroves(x, z, 6) then
				continue -- (the airstrip, the plantation and the dunes keep clear: shared/IslandSites)
			end
			if Island.jungleWeight(x, z) > 0.45 then
				continue -- (the jungle plants its own: shared/IslandJungle)
			end
			local td = Island.trail(x, z, 20)
			if td and td < Island.TRAIL_HALF + 4 then
				continue
			end
			local g = Island.sample(x, z).h
			local away = math.atan2(x - Island.X, z - Island.Z) -- (the frame's angle: u = sin, v = cos)
			table.insert(out, { x = x, z = z, y = g, seed = ix * 7919 + iz * 104729, toward = away + (hash(ix, iz, 304) - 0.5) * 1.2 })
		end
	end
	palmsCache = out
	return out
end

-- ---- The Sunset Lookout -------------------------------------------------------------------------

-- Where the lookout stands: on the road's sea side at its point furthest round from Port Sol.
local LOOKOUT_I = math.floor(#Island.ROAD * 0.5) + 1
local LOOK_LEN = 44 -- along the road
local LOOK_OUT = 26 -- out from the road's edge
Coast.LOOKOUT_I = LOOKOUT_I

function Coast.onLookout(x: number, z: number, margin: number?): boolean
	local p = Island.ROAD[LOOKOUT_I]
	local dx, dz = x - p.x, z - p.z
	local along = dx * p.tx + dz * p.tz
	local out = dx * p.nx + dz * p.nz
	local m = margin or 0
	return math.abs(along) < LOOK_LEN / 2 + m and out > Island.ROAD_HALF - m and out < Island.ROAD_HALF + LOOK_OUT + 4 + m
end

local DECK = "#a77b4f"
local DECK_DARK = "#7c5a39"

local function lookout(): { Piece }
	local p = Island.ROAD[LOOKOUT_I]
	local out: { Piece } = {}
	-- In the spot's frame (yaw 0, middle at the road's point), u = x, v = z: work along the road's
	-- tangent and its outward normal.
	local function at(along: number, outward: number): (number, number)
		return p.tx * along + p.nx * outward, p.tz * along + p.nz * outward
	end
	local face = math.atan2(p.nx, p.nz) -- toward the sea
	local top = p.y - 0.05
	local e0 = Island.ROAD_HALF + 1.5
	local e1 = e0 + LOOK_OUT
	local mo = (e0 + e1) / 2
	-- The deck: planks running out to sea, on a frame, over posts down to the ground.
	local cu, cv = at(0, mo)
	Kit.box(out, "LookoutDeck", "Block", cu, top - 0.35, cv, LOOK_LEN, 0.7, LOOK_OUT, DECK, "WoodPlanks", { lod = "both", solid = true, ry = face })
	for _, a in { -LOOK_LEN / 2 + 0.6, LOOK_LEN / 2 - 0.6 } do
		local u, v = at(a, mo)
		Kit.box(out, "LookoutBeam", "Block", u, top - 1.1, v, 1, 0.8, LOOK_OUT, DECK_DARK, "Wood", { lod = "near", ry = face })
	end
	for i = 0, 4 do
		local a = -LOOK_LEN / 2 + 1 + i * (LOOK_LEN - 2) / 4
		for _, o in { e0 + 1, (e0 + e1) / 2, e1 - 1 } do
			local u, v = at(a, o)
			local gx, gz = p.x + u, p.z + v
			local g = Island.sample(gx, gz).h
			local len = top - 0.7 - (g - 1.5)
			if len > 0.5 then
				Kit.post(out, "LookoutPost", u, g - 1.5, v, len, 1.1, DECK_DARK, "Wood", { lod = "near", solid = true })
			end
		end
	end
	-- Railings round the three sea sides, posts and two rails, a gap at the road.
	local function rail(a0: number, o0: number, a1: number, o1: number)
		local u0, v0 = at(a0, o0)
		local u1, v1 = at(a1, o1)
		for _, h in { 1.6, 3.2 } do
			Kit.span(out, "LookoutRail", "Block", { u0, top + h, v0 }, { u1, top + h, v1 }, 0.35, 0.3, DECK, "Wood", { lod = "near", solid = h > 3 })
		end
		local len = math.sqrt((u1 - u0) ^ 2 + (v1 - v0) ^ 2)
		local n = math.max(1, math.floor(len / 5.5))
		for i = 0, n do
			local t = i / n
			Kit.post(out, "LookoutBaluster", u0 + (u1 - u0) * t, top, v0 + (v1 - v0) * t, 3.5, 0.45, DECK_DARK, "Wood", { lod = "fine" })
		end
	end
	local L = LOOK_LEN / 2 - 0.3
	rail(-L, e0 + 0.3, -L, e1 - 0.3)
	rail(-L, e1 - 0.3, L, e1 - 0.3)
	rail(L, e1 - 0.3, L, e0 + 0.3)
	-- Two benches facing the sea, a coin telescope at the rail's middle, a sign at the road.
	for _, a in { -12, 12 } do
		local u, v = at(a, e1 - 8)
		Kit.bench(out, u, top, v, face)
	end
	do
		local u, v = at(0, e1 - 2.6)
		Kit.post(out, "TelescopeStand", u, top, v, 3.4, 0.5, "#2f5d7a", "Metal", { lod = "near", solid = true })
		Kit.box(out, "TelescopeHead", "Block", u, top + 3.8, v, 1.1, 1.2, 1.4, "#2f5d7a", "Metal", { lod = "near", ry = face })
		local fu, fv = math.sin(face), math.cos(face)
		Kit.rod(out, "TelescopeTube", { u - fu * 0.6, top + 4.1, v - fv * 0.6 }, { u + fu * 2.2, top + 4.6, v + fv * 2.2 }, 0.7, "#3b7aa0", "Metal", { lod = "near" })
		Kit.rod(out, "TelescopeLens", { u + fu * 2.2, top + 4.6, v + fv * 2.2 }, { u + fu * 2.35, top + 4.63, v + fv * 2.35 }, 0.75, "#cfe8f5", "Glass", { lod = "fine" })
	end
	do
		-- The name board on two posts at the deck's road edge, facing the road.
		local back = face + math.pi
		local u0, v0 = at(-5.5, e0 + 0.2)
		local u1, v1 = at(5.5, e0 + 0.2)
		Kit.post(out, "SignPost", u0, top, v0, 6.6, 0.6, DECK_DARK, "Wood", { lod = "near", solid = true })
		Kit.post(out, "SignPost", u1, top, v1, 6.6, 0.6, DECK_DARK, "Wood", { lod = "near", solid = true })
		local u, v = at(0, e0 + 0.2)
		local b = Kit.box(out, "LookoutSign", "Block", u, top + 5.4, v, 11.5, 2.2, 0.4, "#f3e3c2", "Wood", { lod = "near", ry = back })
		b.text, b.tc, b.font, b.both = "SUNSET LOOKOUT", "#7a4a22", "LuckiestGuy", true
	end
	return out
end

-- ---- Along the road ------------------------------------------------------------------------------

local WALL = { "#b9b0a2", "#a89f90", "#c4bcae" }

-- The road's dressing between points k0 and k1: low dry-stone walls on its sea side in runs (gaps
-- between), wooden posts with arrow boards pointing to Port Sol every so often. In a spot's frame
-- whose middle is at (mx, mz).
local function roadside(k0: number, k1: number, mx: number, mz: number): { Piece }
	local out: { Piece } = {}
	local pts = Island.ROAD
	local n = #pts
	local half = Island.ROAD_HALF
	for k = k0, k1 do
		local a, b = pts[(k - 1) % n + 1], pts[k % n + 1]
		local along = math.min(a.s, Island.ROAD_LENGTH - a.s)
		if along < Island.TOWN.half + 40 then
			continue
		end
		local lk = math.abs(k - LOOKOUT_I)
		if lk < 5 then
			continue
		end
		-- (No wall across a coast spot's way in or Buggy Dunes' gate, nor a sign in front of its arch.)
		if Spots.covers(a.x + a.nx * (half + 3), a.z + a.nz * (half + 3), 10) or Island.duneGate(a.x + a.nx * (half + 3), a.z + a.nz * (half + 3), 6) then
			continue
		end
		-- Walls in runs of 9 points with 3-point gaps; only where the ground falls away seaward
		-- (from the road's side the wall's top stands 1.8 over the road's edge).
		if (k // 3) % 4 ~= 3 then
			local o = half + 2.4
			local ax, az = a.x + a.nx * o, a.z + a.nz * o
			local bx, bz = b.x + b.nx * o, b.z + b.nz * o
			local ga = math.min(Island.sample(ax, az).h, a.y - 0.2)
			local gb = math.min(Island.sample(bx, bz).h, b.y - 0.2)
			local y0 = math.min(ga, gb) - 0.8
			local ya = a.y + 1.8
			local yb = b.y + 1.8
			local cx, cz = (ax + bx) / 2 - mx, (az + bz) / 2 - mz
			local ex, ez = bx - ax, bz - az
			local len = math.sqrt(ex * ex + ez * ez) + 0.6
			local ry = math.atan2(ex, ez)
			local topY = (ya + yb) / 2
			local col = WALL[k % #WALL + 1]
			Kit.box(out, "StoneWall", "Block", cx, (topY + y0) / 2, cz, 1.8, topY - y0, len, col, "Slate", { lod = "both", solid = true, ry = ry })
			Kit.box(out, "WallCap", "Block", cx, topY + 0.15, cz, 2.2, 0.3, len, "#d6cfc2", "Slate", { lod = "near", ry = ry })
		end
		-- Every 60 points (about 480 studs), a wooden arrow sign on the land side pointing the way
		-- round to Port Sol (the shorter way).
		if k % 60 == 30 then
			local o = -(half + 4)
			local sx, sz = a.x + a.nx * o - mx, a.z + a.nz * o - mz
			local gy = math.min(Island.sample(a.x + a.nx * o, a.z + a.nz * o).h, a.y)
			-- Which way along the road is the town: ahead (+t) if past halfway back round.
			local ahead = a.s > Island.ROAD_LENGTH / 2
			local dir = if ahead then 1 else -1
			Kit.post(out, "SignPost", sx, gy - 0.5, sz, 8.4, 0.6, "#6b4a2c", "Wood", { lod = "near", solid = true })
			-- The arrow board along the road, its tip a diamond turned in the board's plane.
			local tu, tv = a.tx * dir, a.tz * dir
			local b0 = Kit.box(out, "RoadSign", "Block", sx + tu * 0.6, gy + 6.6, sz + tv * 0.6, 7.4, 1.9, 0.35, "#f1dfb8", "Wood", { lod = "near", ry = math.atan2(-tv, tu) })
			b0.text, b0.tc, b0.ts, b0.font, b0.both = "PORT SOL", "#6b3f1d", "none", "LuckiestGuy", true
			local r2 = math.sqrt(0.5)
			local tip = Kit.box(out, "RoadSignTip", "Block", sx + tu * 4.3, gy + 6.6, sz + tv * 4.3, 1.34, 1.34, 0.35, "#f1dfb8", "Wood", { lod = "near" })
			Kit.orient(tip, { tu * r2, r2, tv * r2 }, { -tu * r2, r2, -tv * r2 }, { -tv, 0, tu })
		end
	end
	return out
end

-- ---- Spots ---------------------------------------------------------------------------------------

-- Every countryside spot: the road's dressing in runs of 40 points, the palms in CELL squares and
-- the lookout. Pieces are only made when asked for (make), so nothing heavy is held at require.
function Coast.spots(): { Spot }
	local out: { Spot } = {}
	local pts = Island.ROAD
	local n = #pts
	for k0 = 1, n, 40 do
		local k1 = math.min(n, k0 + 39)
		local mid = pts[(k0 + k1) // 2]
		table.insert(out, {
			x = mid.x,
			y = SINK,
			z = mid.z,
			yaw = 0,
			kind = "roadside",
			make = function()
				return roadside(k0, k1, mid.x, mid.z)
			end,
		})
	end
	local cells: { [number]: { Palm } } = {}
	local keys = {}
	for _, p in Coast.palms() do
		local key = math.floor(p.x / CELL) * 4096 + math.floor(p.z / CELL)
		if not cells[key] then
			cells[key] = {}
			table.insert(keys, key)
		end
		table.insert(cells[key], p)
	end
	table.sort(keys)
	for _, key in keys do
		local list = cells[key]
		local cx = (math.floor(list[1].x / CELL) + 0.5) * CELL
		local cz = (math.floor(list[1].z / CELL) + 0.5) * CELL
		table.insert(out, {
			x = cx,
			y = SINK,
			z = cz,
			yaw = 0,
			kind = "palms",
			city = true,
			make = function()
				local pieces: { Piece } = {}
				for _, p in list do
					Kit.palm(pieces, p.x - cx, p.y - 0.8, p.z - cz, p.seed, p.toward)
				end
				return pieces
			end,
		})
	end
	local lp = pts[LOOKOUT_I]
	table.insert(out, { x = lp.x, y = SINK, z = lp.z, yaw = 0, kind = "lookout", make = lookout })
	return Kit.dressSpots(out)
end

return Coast
