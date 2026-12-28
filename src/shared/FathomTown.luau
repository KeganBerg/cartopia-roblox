--!strict
-- Fathom (shared/Fathom) laid out for client/Farmland: the sea floor, the way down, the roads,
-- Lantern Street's shops, the promenade, and shared/FathomPlaces' places set down in it. Spots:
-- { x, y, z, yaw, make, close }. Plain arithmetic, so the tests and preview tools can use it.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local Fathom = shared("Fathom")
local F = shared("FathomKit")
local Places = shared("FathomPlaces")
local Glass = shared("FathomGlass")
local Street = shared("FathomStreet")
local Pumps = shared("FathomPumps")
local Kit = shared("IslandKit")

local Town = {}

type Out = { any }
export type Spot = { x: number, y: number, z: number, yaw: number, make: () -> Out, close: number?, wide: boolean?, kind: string, tag: string?, a: number, b: number }

local PI, HALF_PI = math.pi, math.pi / 2
local box, post, span, rod, hash, shade = Kit.box, Kit.post, Kit.span, Kit.rod, Kit.hash, Kit.shade
local slab, ring, disc = F.slab, F.ring, F.disc
local SINK = 0.6 -- (client/Farmland sets each spot this far into the ground: FarmProps.SINK)
local R = Fathom.ROAD
local BED = -0.3 -- the sand, a little under the roads
Town.BED = BED

local ASPHALT, KERB, PAVING = "#58717c", "#8fa5a6", "#8ba0a0"
local WHITE = "#dfeee9"

-- ---- Lantern Street -----------------------------------------------------------------------------

export type Lot = { side: number, b: number, shop: any }
local STREET_WALK = 9
local GLASS = 12 + STREET_WALK + 1 -- from the street's middle to a shop's glass
Town.GLASS = GLASS
local function shop(side: number, b: number, up: number, name: string, wall: string, paint: string, front: string, top: string, head: string, neon: string, stripe: { string }?, blade: string?): Lot
	return { side = side, b = b, shop = { name = name, w = 28, up = up, wall = wall, trim = "#f0e2c4", paint = paint, front = front, top = top, head = head, neon = neon, tc = "#fff1c9", stripe = stripe, blade = blade } }
end
-- Seven a side, an alley after the second and the fifth.
Town.LOTS = {
	shop(-1, -96, 1, "PEARL CAFE", "#e9a79a", "#a83f4a", "awning", "bracket", "key", "#ff7ac0", { "#e5654b", "#fff3e0" }),
	shop(-1, -126, 2, "DEEP DISCS", "#7fb6c2", "#2f4f8a", "tile", "deco", "flat", "#7ff0ff", nil, "DISCS"),
	shop(-1, -180, 1, "TIDE BOOKS", "#e6cf8f", "#2f6f5a", "wood", "step", "flat", "#ffd27a"),
	shop(-1, -210, 2, "THE GILDED FIN", "#d98fb0", "#6a2f5a", "tile", "deco", "flat", "#ff7ac0", nil, "HOTEL"),
	shop(-1, -240, 1, "SALTY'S SWEETS", "#a5d0b0", "#c8574a", "awning", "corbel", "arch", "#ffd27a", { "#ff86c2", "#fff3e0" }),
	shop(-1, -294, 2, "MARLOW & SON", "#c9b08a", "#2f5f66", "wood", "corbel", "key", "#7ff0ff"),
	shop(-1, -324, 1, "FLIPPERS", "#8fc4dc", "#1f6f8b", "awning", "bracket", "flat", "#7ff0ff", { "#2f8fb0", "#f4fbff" }),
	shop(1, -96, 2, "SHELL & CO", "#e6cf8f", "#3f6fa8", "awning", "bracket", "arch", "#ffd27a", { "#3f7fc0", "#fff3e0" }),
	shop(1, -126, 1, "POSTCARDS", "#a5d0b0", "#a8623a", "wood", "step", "flat", "#ffd27a"),
	shop(1, -180, 2, "BUBBLES BAR", "#d9a07a", "#2f7a7a", "tile", "deco", "flat", "#7ff0ff", nil, "BAR"),
	shop(1, -210, 1, "SEA LEGS SHOES", "#e9a79a", "#4a4a8a", "awning", "corbel", "key", "#ff7ac0", { "#6a5ac0", "#fff3e0" }),
	shop(1, -240, 2, "THE KITE SHOP", "#8fc4dc", "#c8452f", "wood", "bracket", "arch", "#ffd27a"),
	shop(1, -294, 1, "CORAL CURLS", "#d98fb0", "#8a3f6a", "tile", "deco", "flat", "#ff7ac0"),
	shop(1, -324, 2, "HARBOUR TOYS", "#c9b08a", "#b8483f", "awning", "corbel", "flat", "#ffd27a", { "#f0b83f", "#fff3e0" }, "TOYS"),
} :: { Lot }
-- The alleys, off both sides: the middle of each along the street.
Town.ALLEYS = { -153, -267 }

-- ---- Laying out ---------------------------------------------------------------------------------

local spots: { Spot }? = nil

local function spot(list: { Spot }, kind: string, a: number, b: number, yaw: number, close: number?, make: () -> Out, y: number?, tag: string?): Spot
	local x, z = Fathom.toWorld(a, b)
	local s: Spot = { x = x, y = Fathom.Y + (y or 0) + SINK, z = z, yaw = yaw, make = make, close = close, kind = kind, tag = tag, a = a, b = b }
	table.insert(list, s)
	return s
end

-- What the reef and the rocks keep clear of: round spots { a, b, reach }.
local KEEP = {
	{ Fathom.DOME.a, Fathom.DOME.b, Fathom.DOME.r + 8 },
	{ Fathom.CINEMA.a, Fathom.CINEMA.b + 30, 54 },
	{ Fathom.BAND.a, Fathom.BAND.b, 26 },
	{ Fathom.WHEEL.a, Fathom.WHEEL.b, 34 },
	{ Fathom.CAROUSEL.a, Fathom.CAROUSEL.b, 25 },
	{ Fathom.FAIR.a, Fathom.FAIR.b - 26, 62 },
	{ Fathom.LAIR.a + 20, Fathom.LAIR.b - 54, 46 },
	{ 0, -404, 50 }, -- (the great lamps)
	{ Fathom.TRENCH.a, Fathom.TRENCH.b, 40 },
}
-- Whether something `reach` across can stand on the open sea floor at (a, b).
function Town.clear(a: number, b: number, reach: number): boolean
	local C = Fathom.CRACK
	if a > C.a0 - 16 - reach and a < C.a1 + 16 + reach then
		return false
	elseif a > -70 - reach and a < 70 + reach and b < -64 and b > -350 - reach then
		return false -- (Lantern Street's shops)
	elseif a < Fathom.WAY.foot + 40 and math.abs(b) < 26 + reach then
		return false
	elseif a > Fathom.GATE.a - 34 and math.abs(b) < 80 then
		return false
	elseif a > Fathom.CRACK.a0 - 80 - reach and a < Fathom.CRACK.a1 + 90 + reach and b < 0 and b > -396 - reach then
		return false -- (the Glass Roads)
	elseif Pumps.near(a, b, reach) then
		return false
	elseif Fathom.offRoad(a, b) < reach + 6 then
		return false
	end
	for _, k in KEEP do
		if (a - k[1]) ^ 2 + (b - k[2]) ^ 2 < (k[3] + reach) ^ 2 then
			return false
		end
	end
	for _, v in Fathom.VENTS do
		if (a - v.a) ^ 2 + (b - v.b) ^ 2 < (12 + reach) ^ 2 then
			return false
		end
	end
	return true
end

-- Whether (a, b), at the edge of road `id`, is on another road, the square or the turning circle.
function Town.crossed(id: string, a: number, b: number): boolean
	for _, r in Fathom.ROADS do
		if r.id ~= id then
			local da, db = r.a1 - r.a0, r.b1 - r.b0
			local l2 = da * da + db * db
			local t = ((a - r.a0) * da + (b - r.b0) * db) / l2
			if t > -0.001 and t < 1.001 and math.abs((a - r.a0) * db - (b - r.b0) * da) / math.sqrt(l2) < r.half + 0.9 then
				return true
			end
		end
	end
	if math.abs(a - Glass.LANE.a) < Glass.LANE.half + 0.9 and b < 0 and b > -62 then
		return true -- (the lane to the Glass Roads)
	end
	local S, C = Fathom.SQUARE, Fathom.CIRCLE
	return (a - S.a) ^ 2 + (b - S.b) ^ 2 < S.r ^ 2 or (a - C.a) ^ 2 + (b - C.b) ^ 2 < C.r ^ 2
end

-- A road from (a0, b0) to (a1, b1) in 60 stud lengths: asphalt, kerbs, a broken white line, and
-- sand drifted over its edges.
local function road(list: { Spot }, r: any)
	local da, db = r.a1 - r.a0, r.b1 - r.b0
	local len = math.sqrt(da * da + db * db)
	local n = math.max(1, math.floor(len / 60 + 0.5))
	local each = len / n
	local yaw = math.atan2(da, db)
	for i = 0, n - 1 do
		local t = (i + 0.5) / n
		local a, b = r.a0 + da * t, r.b0 + db * t
		spot(list, "road", a, b, yaw, 200, function()
			local out: Out = {}
			slab(out, "Road", -r.half, r.half, -each / 2, each / 2, 0, 1.2, ASPHALT, "Asphalt")
			for s = -1, 1, 2 do
				-- (No kerb across another road's mouth, or inside the square.)
				local from: number? = nil
				local N = 20
				for k = 0, N do
					local v = -each / 2 + (k + 0.5) * each / N
					local open = k == N or Town.crossed(r.id, a + math.sin(yaw) * v + math.cos(yaw) * s * r.half, b + math.cos(yaw) * v - math.sin(yaw) * s * r.half)
					if not open and not from then
						from = k
					elseif open and from then
						slab(out, "Kerb", s * r.half, s * (r.half + 0.9), -each / 2 + from * each / N, -each / 2 + k * each / N, 0.36, 1.4, KERB, "Concrete")
						from = nil
					end
				end
				for k = 0, 2 do
					local v = (k - 1) * each / 3 + hash(i, k + s) * 8
					local function mouth(q: number): boolean
						return Town.crossed(r.id, a + math.sin(yaw) * (v + q) + math.cos(yaw) * s * (r.half + 2), b + math.cos(yaw) * (v + q) - math.sin(yaw) * s * (r.half + 2))
					end
					if hash(i * 7 + k, r.a0 + r.b0 * 3 + s) < 0.6 and not (mouth(-12) or mouth(0) or mouth(12)) then
						local d = box(out, "SandDrift", "Egg", s * (r.half + 0.9), -0.05, v, 3 + 2.4 * hash(i, k), 1, 15 + 9 * hash(k, i), shade(F.SAND, 0.9), "Sand", { lod = "near" })
						d.ry = 0.1 * s
					end
				end
			end
			for k = 0, 3 do
				-- (None across another road or the square, or over a stream of bubbles' grate.)
				local v0 = -each / 2 + 4 + k * each / 4
				local clear = true
				for q = 0, 7, 3.5 do
					local da_, db_ = a + math.sin(yaw) * (v0 + q), b + math.cos(yaw) * (v0 + q)
					clear = clear and not Town.crossed(r.id, da_, db_)
					for _, w in Fathom.VENTS do
						clear = clear and (da_ - w.a) ^ 2 + (db_ - w.b) ^ 2 > 8 ^ 2
					end
				end
				if not clear then
					continue
				end
				slab(out, "RoadDash", -0.3, 0.3, v0, v0 + 7, 0.03, 0.2, WHITE, "SmoothPlastic", { solid = false, lod = "near" })
			end
			return out
		end)
	end
end

-- Lanterns down a road, `off` from its middle, both sides, turn about.
local function lanterns(list: { Spot }, a0: number, b0: number, a1: number, b1: number, off: number, step: number, y: number?)
	local da, db = a1 - a0, b1 - b0
	local len = math.sqrt(da * da + db * db)
	local n = math.floor(len / step)
	for i = 0, n do
		local t = if n == 0 then 0.5 else i / n
		local s = if i % 2 == 0 then 1 else -1
		local a, b = a0 + da * t - db / len * off * s, b0 + db * t + da / len * off * s
		if math.abs(a - Glass.LANE.a) < Glass.LANE.half + 4 and b < 0 and b > -62 then
			continue -- (the lane to the Glass Roads)
		end
		spot(list, "lantern", a, b, 0, 170, function()
			local out: Out = {}
			F.lantern(out, 0, 0, 0, math.atan2(-db * s, da * s) + HALF_PI, i % 2 == 0)
			return out
		end, y or BED)
	end
end

-- The way down: the last dark stretch of tunnel, then glass, out of the cliff and down to the dome.
local function way(list: { Spot })
	local W = Fathom.WAY
	-- (Each in a frame turned so its v runs east, down the tunnel.)
	spot(list, "tunnel", (W.from + W.dark) / 2, 0, HALF_PI, 260, function()
		return Places.tunnel((W.dark - W.from), true)
	end, W.high)
	local STEP = 25
	local n = math.floor((W.foot + 10 - W.glass) / STEP + 0.5)
	for i = 0, n - 1 do
		local a0 = W.glass + (W.foot + 10 - W.glass) * i / n
		local a1 = W.glass + (W.foot + 10 - W.glass) * (i + 1) / n
		local mid = (a0 + a1) / 2
		local y0, y1 = Fathom.wayY(a0), Fathom.wayY(a1)
		local s = spot(list, "way", mid, 0, HALF_PI, 230, function()
			local out: Out = {}
			F.tube(out, a0 - mid, a1 - mid, y0, y1, Fathom.TUBE, R, i, 0.03, 13, i < n - 1)
			-- (The trestle under it, down to the sand.)
			if y0 > 9 and i % 2 == 1 then
				for e = -1, 1, 2 do
					rod(out, "WayLeg", { e * 9, y0 - 1.4, a0 - mid }, { e * 13, BED - 2, a0 - mid }, 2.2, "#6f8a8c", "Concrete", { lod = "both", solid = true })
					F.reef(out, e * 14, BED, a0 - mid, 900 + i * 2 + e, 3, 2, 1.2)
				end
				box(out, "WayBeam", "Block", 0, y0 - 2, a0 - mid, 24, 2, 2.6, "#7f9a9a", "Concrete", { lod = "both" })
				for q = 1, math.floor(y0 / 18) do
					box(out, "WayBeam", "Block", 0, y0 - 2 - q * 17, a0 - mid, 21 + q * 2.4, 1.2, 1.4, "#6f8a8c", "Concrete", { lod = "both" })
				end
			end
			return out
		end)
		s.wide = true
	end
	-- The cliff it comes out of.
	for i = 0, 5 do
		local e = if i % 2 == 0 then -1 else 1
		local b = e * (74 + math.floor(i / 2) * 74)
		local s = spot(list, "cliff", W.glass - 34, b, 0, nil, function()
			local out: Out = {}
			for k = 0, 3 do
				local p = box(out, "CliffRock", "Block", (hash(i, k) - 0.5) * 16 - k * 7, 20 + k * 34, (hash(i, k + 9) - 0.5) * 12, 60 - k * 4, 44, 58, F.pick(F.ROCKS, i, k), "Slate", { lod = "both", solid = true })
				p.ry, p.rz = (hash(i, k + 20) - 0.5) * 0.5, (hash(i, k + 30) - 0.5) * 0.14
			end
			return out
		end, BED)
		s.wide = true
	end
	local s = spot(list, "cliff", W.glass - 30, 0, 0, nil, function()
		local out: Out = {}
		local top = W.high
		box(out, "CliffRock", "Block", 0, top / 2 - 4, 0, 50, top - 6, 44, F.ROCKS[1], "Slate", { lod = "both", solid = true })
		box(out, "CliffRock", "Block", -4, top + 52, 0, 50, 50, 60, F.ROCKS[2], "Slate", { lod = "both" })
		for e = -1, 1, 2 do
			local p = box(out, "CliffRock", "Block", 2, top + 12, e * 35, 46.3, 46, 24, F.ROCKS[3], "Slate", { lod = "both" })
			p.rx = e * 0.1
		end
		return out
	end, BED)
	s.wide = true
end

-- The crack in the sea floor: ragged walls going down into the dark, a glow at the bottom.
local function crack(list: { Spot })
	local C = Fathom.CRACK
	for i = -4, 4 do
		local b = i * 100
		local s = spot(list, "crack", (C.a0 + C.a1) / 2, b, 0, nil, function()
			local out: Out = {}
			local half = (C.a1 - C.a0) / 2
			for e = -1, 1, 2 do
				for k = 0, 3 do
					local v = -37.5 + k * 25
					for d = 0, 2 do
						local out_ = hash(i * 9 + k, d + e) * 7
						local p = box(out, "CrackWall", "Block", e * (half + 5 - out_ + 0), -8 - d * 30, v, 16 + d * 5, 32, 27, F.pick(F.ROCKS, i * 5 + k, d), "Slate", { lod = "both", solid = true })
						p.ry = (hash(i + k, d + 5) - 0.5) * 0.3
						-- (Its foot down through the bed.)
						if d == 2 then
							p.h, p.y = 46, -75
						end
						-- (Its top level with the sand.)
						if d == 0 then
							p.y = BED - 16.02 - (k % 2) * 0.03
						end
					end
					local tube = false -- (none growing up through a Glass Road)
					for _, q in Glass.CROSS do
						tube = tube or math.abs(b + v - q.b) < Glass.R + 6
					end
					if hash(i * 3 + k, e + 4) < 0.55 and not tube then
						F.reef(out, e * (half - 2), BED, v, 1200 + i * 10 + k * 2 + e, 2.4, 2, 1.1)
					end
				end
			end
			slab(out, "CrackBed", -half - 8, half + 8, -50, 50, -C.deep, 4, "#122c36", "Slate")
			for k = 0, 2 do
				local u, v = (hash(i, k + 60) - 0.5) * half * 1.4, (hash(i, k + 70) - 0.5) * 90
				local g = box(out, "CrackGlow", "Egg", u, -C.deep + 0.4, v, 14, 2, 10, if k == 1 then "#c86bfa" else "#3fd0c0", "Neon", { lod = "both", light = if k == 0 then { range = 54, brightness = 1.4, colour = "#3fd0c0" } else nil })
				g.ry = i + k
			end
			return out
		end)
		s.wide = true
	end
end

-- The road over the crack: glass, on brass-bound stone piers at its two ends.
local function bridge(list: { Spot })
	local C = Fathom.CRACK
	local n = 5
	for i = 0, n - 1 do
		local a0 = C.a0 - 6 + (C.a1 - C.a0 + 12) * i / n
		local a1 = C.a0 - 6 + (C.a1 - C.a0 + 12) * (i + 1) / n
		local mid = (a0 + a1) / 2
		local s = spot(list, "glassroad", mid, 0, HALF_PI, 220, function()
			local out: Out = {}
			F.tube(out, a0 - mid, a1 - mid, 0, 0, Fathom.TUBE, R, 50 + i, 0.34, 13, i < n - 1)
			return out
		end, 0.04)
		s.wide = true
	end
	for e = -1, 1, 2 do
		spot(list, "bridgehead", if e < 0 then C.a0 - 9 else C.a1 + 9, 0, e * HALF_PI, 220, function()
			local out: Out = {}
			for s = -1, 1, 2 do
				box(out, "HeadPier", "Block", s * 16.4, 8, 0, 5, 18, 6, "#8b9ea0", "Limestone", { lod = "both", solid = true })
				box(out, "HeadPierCap", "Block", s * 16.4, 17.4, 0, 6.2, 1, 7.2, F.BRASS, "Metal", { lod = "both" })
				box(out, "HeadPierLamp", "Ball", s * 16.4, 19.4, 0, 3, 3, 3, F.WARM, "Neon", { lod = "both", light = { range = 34, brightness = 1.3, colour = F.WARM } })
				F.crust(out, s * 16.4 - 2.5, s * 16.4 + 2.5, 0, -3, 30 + s, 6)
				F.reef(out, s * 22, BED, 2, 1300 + e * 2 + s, 3, 3, 1.3)
			end
			-- (Both arches read the same: the square ahead to whoever's driving in, the dome driving out.)
			Places.board(out, 0, 20, -0.4, 25, 3.4, if e < 0 then "TOWN SQUARE" else "ODESSA'S DOME", PI)
			Places.board(out, 0, 20, -1.2, 25, 3.4, if e < 0 then "ODESSA'S DOME" else "TOWN SQUARE", 0)
			for s = -1, 1, 2 do
				rod(out, "HeadBar", { s * 16.4, 16, -0.4 }, { s * 12, 20, -0.4 }, 0.6, F.VERDIGRIS, "Metal", { lod = "near" })
			end
			return out
		end)
	end
end

local function street(list: { Spot })
	local S = Fathom.STREET
	-- The sidewalks, with planters of coral, benches and lanterns; strings of lights over the road.
	local n = 7
	local each = (S.b0 - S.b1) / n
	for i = 0, n - 1 do
		local b = S.b0 - (i + 0.5) * each
		spot(list, "walk", 0, b, 0, 220, function()
			local out: Out = {}
			for s = -1, 1, 2 do
				slab(out, "Sidewalk", s * 12.9, s * (GLASS + 0.6), -each / 2, each / 2, 0.5, 1.4, PAVING, "Slate")
				for k = 0, 3 do
					slab(out, "PavingJoint", s * 13, s * (GLASS - 0.85), -each / 2 + k * 10 + 0.02, -each / 2 + k * 10 + 0.24, 0.53, 0.1, "#6f8688", "SmoothPlastic", { solid = false, lod = "fine" })
				end
				if (i + (if s > 0 then 1 else 0)) % 2 == 0 then
					F.lantern(out, s * 14.6, 0.5, 0, 0, true)
				else
					box(out, "Planter", "Block", s * 15, 1.4, 4, 2.6, 1.9, 6, "#a9bbb6", "Limestone", { lod = "near", solid = true })
					F.reef(out, s * 15, 2.3, 4, 1400 + i * 2 + s, 1.8, 3, 0.7)
					Kit.bench(out, s * 14.9, 0.5, -8, -s * HALF_PI)
				end
			end
			-- (Garlands of glass floats across the road, lit: over the shops' names, every other one.)
			if i % 2 == 1 then
				return out
			end
			local HANG = 27
			for s = -1, 1, 2 do
				post(out, "GarlandPole", s * (GLASS - 1), 0.5, 0, HANG, 0.4, F.VERDIGRIS, "Metal", { lod = "both", solid = true })
			end
			local prev = { -GLASS + 1, HANG, 0 }
			for k = 1, 10 do
				local t = k / 10
				local q = { (GLASS - 1) * (2 * t - 1), HANG - 14 * t * (1 - t), 0 }
				span(out, "GarlandLine", "Block", prev, q, 0.1, 0.1, "#2b3f44", "SmoothPlastic", { lod = "near" })
				if k < 10 then
					box(out, "GlassFloat", "Ball", q[1], q[2] - 0.9, q[3], 1.3, 1.3, 1.3, ({ "#58bfd0", "#cf6d9c", "#cfa75c", "#74cb88" })[(k + i) % 4 + 1], "Neon", { lod = "both" })
				end
				prev = q
			end
			return out
		end)
	end
	for i, l in Town.LOTS do
		-- (The two at the square's end, and the two at the top, have windows down their open side.)
		if l.b == -96 then
			l.shop.side = -l.side
		elseif l.b == -324 then
			l.shop.side = l.side
		end
		spot(list, "shop", l.side * GLASS, l.b, l.side * HALF_PI, 230, function()
			local out: Out = {}
			F.shop(out, l.shop, 400 + i)
			F.shopRoom(out, l.shop, 400 + i)
			return out
		end, 0.5)
	end
	-- The alleys: paved, a lamp at the back, crates, washing still on the line.
	for i, b in Town.ALLEYS do
		for s = -1, 1, 2 do
			spot(list, "alley", s * (GLASS + 16), b, s * HALF_PI, 200, function()
				local out: Out = {}
				slab(out, "AlleyFloor", -12, 12, -15.4, 20, 0, 1, "#6f868c", "Cobblestone")
				box(out, "AlleyEnd", "Block", 0, 7, 20.6, 25, 15, 1.2, "#7f9a9a", "Concrete", { lod = "both", solid = true })
				box(out, "AlleyCoping", "Block", 0, 14.8, 20.6, 25.6, 0.7, 2, "#a9bbb6", "Limestone", { lod = "near" })
				F.crust(out, -12, 12, 0, 19.9, 1500 + i * 2 + s, 6)
				Kit.crates(out, 8, 0, 15, 3, i + s)
				Kit.barrel(out, -9.6, 0, 16.4, "#5f7f86")
				F.reef(out, -9, 0, 8, 1510 + i * 2 + s, 2, 2, 0.9)
				rod(out, "WashingLine", { -12, 13, 2 }, { 12, 13, 2 }, 0.1, "#e9f0e4", "SmoothPlastic", { lod = "near" })
				for k = 0, 4 do
					box(out, "Washing", "Block", -8.4 + k * 4.2, 11.5 - (k % 2) * 0.4, 2, 2.6, 2.6 + (k % 2) * 0.8, 0.12, ({ "#e5654b", "#f6ead0", "#8fc4dc", "#f0b83f", "#d98fb0" })[k + 1], "Fabric", { lod = "near" })
				end
				return out
			end)
		end
	end
	-- The turning circle at its top, a brass seahorse in the middle.
	local C = Fathom.CIRCLE
	spot(list, "circle", C.a, C.b, 0, 240, function()
		local out: Out = {}
		disc(out, "Circle", 0, 0, C.r, 0.01, 1.2, ASPHALT, "Asphalt")
		ring(out, "Kerb", 0, 0, C.r + 0.45, 0.9, 0.36, 1.4, KERB, "Concrete", 36, nil, HALF_PI + 0.36, PI - 0.4)
		ring(out, "Kerb", 0, 0, C.r + 0.45, 0.9, 0.36, 1.4, KERB, "Concrete", 36, nil, PI - 0.4, PI * 2 - 0.38)
		disc(out, "Island", 0, 0, 11, 0.8, 1.6, "#a9bbb6", "Limestone")
		disc(out, "IslandSand", 0, 0, 10, 0.9, 0.3, F.SAND, "Sand", { solid = false })
		F.seahorse(out, 0, 0.8, 0, 0, 2)
		for k = 0, 5 do
			local an = k * PI / 3 + 0.4
			F.reef(out, math.sin(an) * 7.6, 0.9, math.cos(an) * 7.6, 1600 + k, 1.4, 2, 0.8)
		end
		return out
	end)
end

local function promenade(list: { Spot })
	local P = Fathom.PROM
	-- The boardwalk along its sea side, a railing, benches, striped huts and coin telescopes.
	local n = 9
	local each = (P.a1 - P.a0) / n
	for i = 0, n - 1 do
		local a = P.a0 + (i + 0.5) * each
		local gap = (math.abs(a - Fathom.BAND.a) < 34) or (math.abs(a - Fathom.CINEMA.a) < 62)
		spot(list, "boardwalk", a, P.b, 0, 200, function()
			local out: Out = {}
			slab(out, "Boardwalk", -each / 2, each / 2, 11.9, 26, 0.5, 1.2, "#8f7556", "WoodPlanks")
			for k = 0, math.floor(each / 2.4) do
				slab(out, "BoardGap", -each / 2 + k * 2.4 + 0.02, -each / 2 + k * 2.4 + 0.16, 11.9, 26, 0.52, 0.08, "#5f4a34", "SmoothPlastic", { solid = false, lod = "fine" })
			end
			-- (The town's side, open where the road from the square comes in.)
			local u0 = if a > 0 and a < each then -each / 2 + 12 else -each / 2
			local u1 = if a < 0 and a > -each then each / 2 - 12 else each / 2
			slab(out, "Sidewalk", u0, u1, -20, -11.9, 0.5, 1.2, PAVING, "Slate")
			if not gap then
				F.rail(out, { -each / 2, 0.5, 25.4 }, { each / 2, 0.5, 25.4 })
				Kit.bench(out, 6, 0.5, 16, 0)
				if i % 2 == 0 then
					-- (A telescope on its post.)
					post(out, "ScopePost", -10, 0.5, 22.6, 4, 0.8, F.VERDIGRIS, "Metal", { lod = "near", solid = true })
					rod(out, "Scope", { -10, 5, 21.6 }, { -10, 5.7, 24.8 }, 1.2, F.BRASS, "Metal", { lod = "near" })
					rod(out, "ScopeEye", { -10, 4.86, 21 }, { -10, 5, 21.6 }, 0.8, F.BRASS_DARK, "Metal", { lod = "near" })
				else
					Town.hut(out, -12, 18.5, i)
					Town.hut(out, -4, 18.5, i + 1)
				end
			end
			F.lantern(out, 0, 0.5, -15.4, HALF_PI, i % 2 == 0)
			return out
		end)
	end
end

-- A striped beach hut, its door to the road (-v).
function Town.hut(out: Out, u: number, v: number, seed: number)
	local c = ({ "#e5654b", "#3fa39a", "#f0b83f", "#5a7ac0", "#d98fb0" })[seed % 5 + 1]
	for k = 0, 5 do
		box(out, "HutWall", "Block", u - 2.75 + k * 1.1, 4, v, 1.1, 7, 6, if k % 2 == 0 then c else "#f6ead0", "WoodPlanks", { lod = "both", solid = true })
	end
	for s = -1, 1, 2 do
		local p = box(out, "HutRoof", "Block", u + s * 1.75, 8.35, v, 4.6, 0.4, 7, shade(c, 0.7), "Wood", { lod = "both" })
		p.rz = -s * 0.62
	end
	box(out, "HutGable", "Block", u, 7.9, v - 2.98, 3, 1.5, 0.1, "#f6ead0", "Wood", { lod = "near" })
	box(out, "HutDoor", "Block", u, 3.4, v - 3.1, 2.8, 5.6, 0.2, shade(c, 0.6), "Wood", { lod = "near" })
	box(out, "HutKnob", "Ball", u + 1, 3.4, v - 3.3, 0.3, 0.3, 0.3, F.BRASS, "Metal", { lod = "fine" })
	F.drape(out, u - 3.2, u + 3.2, 7.4, v - 3.2, seed)
end

-- The rock rising all round, where the light gives out: each stack's place and its three pieces.
local rim: { { a: number, b: number, make: () -> Out } }? = nil
local function rims(): { { a: number, b: number, make: () -> Out } }
	if rim then
		return rim
	end
	local list = {}
	for i = 0, 43 do
		local t = i / 44
		local a, b
		local A0, A1, B = -880, 772, 474
		local peri = 2 * (A1 - A0) + 2 * (2 * B)
		local d = t * peri
		if d < A1 - A0 then
			a, b = A0 + d, -B
		elseif d < A1 - A0 + 2 * B then
			a, b = A1, -B + d - (A1 - A0)
		elseif d < 2 * (A1 - A0) + 2 * B then
			a, b = A1 - (d - (A1 - A0) - 2 * B), B
		else
			a, b = A0, B - (d - 2 * (A1 - A0) - 2 * B)
		end
		if a > 740 and math.abs(b) < 60 then
			continue -- (the way out)
		elseif a < -860 and math.abs(b) < 90 then
			continue -- (the way in)
		end
		table.insert(list, { a = a, b = b, make = function(): Out
			local out: Out = {}
			for k = 0, 2 do
				local p = box(out, "RimRock", "Block", (hash(i, k) - 0.5) * 50, 18 + k * 30, (hash(i, k + 5) - 0.5) * 24, 92 - k * 16, 54, 60 - k * 9, F.pick(F.ROCKS, i, k + 10), "Slate", { lod = "both", solid = k == 0 })
				p.ry, p.rz, p.rx = (hash(i, k + 15) - 0.5) * 1.4, (hash(i, k + 25) - 0.5) * 0.3, (hash(i, k + 35) - 0.5) * 0.3
			end
			-- (Broken faces and fallen boulders round its foot.)
			for k = 0, 8 do
				local an = k * 0.7 + (hash(i, k + 45) - 0.5) * 0.5
				local size = 17 + 15 * hash(i, k + 55)
				local p = box(out, "RimCrag", "Block", math.sin(an) * 47, size * 0.2 + (if k % 3 == 1 then 22 else 0), math.cos(an) * 35, size, size * (0.8 + 0.7 * hash(i, k + 65)), size * 0.8, F.pick(F.ROCKS, i + k, k + 75), "Slate", { lod = "both" })
				p.ry, p.rz, p.rx = an + hash(i, k + 85), (hash(i, k + 95) - 0.5) * 1.1, (hash(i, k + 105) - 0.5) * 1.1
			end
			return out
		end })
	end
	rim = list
	return list
end

-- The open sea floor: sand in big slabs either side of the crack, dunes, rocks, reef and grass.
local function floor(list: { Spot })
	local C = Fathom.CRACK
	local function bed(a0: number, a1: number)
		local s = spot(list, "seabed", (a0 + a1) / 2, 0, 0, nil, function()
			local out: Out = {}
			local w = (a1 - a0) / 2
			slab(out, "SeaBed", -w, w, -480, 480, BED, 6, F.SAND, "Sand")
			return out
		end)
		s.wide = true
	end
	bed(-930, C.a0 - 8)
	bed(C.a1 + 8, 230)
	bed(230, 780)
	local CELL = 56
	for ia = -16, 13 do
		for ib = -8, 8 do
			local s0 = ia * 41 + ib * 977
			local a = ia * CELL + (hash(s0, 1) - 0.5) * 34
			local b = ib * CELL + (hash(s0, 2) - 0.5) * 34
			if a < -880 or a > 745 or math.abs(b) > 455 then
				continue
			end
			local K = Fathom.KELP
			local kelpy = a > K.a0 and a < K.a1 and b > K.b0 and b < K.b1
			local r = if kelpy then 9 else 13
			if not Town.clear(a, b, r) then
				continue
			end
			local yaw = hash(s0, 3) * 6
			local near = {}
			for _, r in rims() do
				if (r.a - a) ^ 2 + (r.b - b) ^ 2 < 110 ^ 2 then
					table.insert(near, r)
				end
			end
			spot(list, if kelpy then "kelp" else "reef", a, b, yaw, if kelpy then 170 else 150, function()
				local out: Out = {}
				-- (Sunk below its middle, so it runs out into the sand with no rim to see.)
				box(out, "Dune", "Egg", 0, BED - 1.3, 0, 47, 5.2, 31, shade(F.SAND, 0.97 + 0.05 * hash(s0, 4)), "Sand", { lod = "both" })
				if kelpy then
					for k = 0, 6 do
						local an, d = k * 0.9 + s0, 3 + 17 * hash(s0, 10 + k)
						F.kelp(out, math.sin(an) * d, 0, math.cos(an) * d, s0 + k, 20 + 26 * hash(s0, 30 + k))
					end
					F.rock(out, 4, BED, -5, s0, 5, false)
					F.reef(out, -4, 0, 5, s0, 7, 3, 1)
				else
					local kind = hash(s0, 5)
					if kind < 0.3 then
						F.rock(out, 0, BED, 0, s0, 9 + 8 * hash(s0, 6), true)
						F.reef(out, 0, BED + 0.6, 8, s0, 8, 4, 1.4)
					elseif kind < 0.85 then
						F.reef(out, 0, BED + 0.9, 0, s0, 11, 8, 1.3)
						F.rock(out, 8, BED, 4, s0, 4, false)
					else
						for k = 0, 2 do
							F.kelp(out, k * 4 - 4, BED, hash(s0, k + 40) * 6, s0 + k, 14 + 8 * hash(s0, k + 50))
						end
						F.reef(out, 3, BED + 0.4, 6, s0, 6, 3, 1)
					end
				end
				-- (What's grown into a boulder, or into the rock at the edge of it all, isn't drawn.)
				out = F.prune(out)
				for _, r in near do
					local rocks = r.make()
					for _, p in rocks do
						local du, dv = p.u + r.a - a, p.v + r.b - b
						p.u, p.v = du * math.cos(yaw) - dv * math.sin(yaw), du * math.sin(yaw) + dv * math.cos(yaw)
						p.y += BED
						p.ry = (p.ry or 0) - yaw
					end
					out = F.prune(out, rocks)
				end
				return out
			end)
		end
	end
	for _, r in rims() do
		spot(list, "rim", r.a, r.b, 0, nil, r.make, BED).wide = true
	end
end

-- ---- Everything ---------------------------------------------------------------------------------

function Town.spots(): { Spot }
	if spots then
		return spots
	end
	local list: { Spot } = {}
	floor(list)
	way(list)
	crack(list)
	bridge(list)
	local function add(kind: string, a: number, b: number, yaw: number, close: number?, make: () -> Out, y: number?): Spot
		return spot(list, kind, a, b, yaw, close, make, y)
	end
	Glass.spots(add)
	Street.spots(add)
	Pumps.spots(add)
	for _, r in Fathom.ROADS do
		if r.id ~= "bridge" then
			road(list, r)
		end
	end
	local D = Fathom.DOME
	local s = spot(list, "dome", D.a, D.b, 0, 320, Places.domeShell)
	s.wide = true
	-- (Home first, by name: client/Fathom puts the gears on its board and turns the record.)
	spot(list, "home", D.a, D.b, 0, 200, Places.domeHome, nil, "fathom:home").wide = true
	spot(list, "townsquare", 0, 0, 0, 260, Places.square, 0.03).wide = true
	local posts = {
		{ a = 20, b = 46, arms = { { "LANTERN STREET", PI } :: { any }, { "PROMENADE", 0 }, { "SEA GATE", HALF_PI }, { "ODESSA'S DOME", -HALF_PI } } },
		{ a = -18, b = 122, arms = { { "TOWN SQUARE", PI } :: { any }, { "THE ROYAL", HALF_PI }, { "BANDSTAND", -HALF_PI }, { "FUNFAIR", HALF_PI } } },
	} :: { any }
	for i, q in posts do
		spot(list, "signpost", q.a, q.b, 0, 200, function()
			local out: Out = {}
			F.signpost(out, 0, 0, 0, q.arms)
			return out
		end, if i == 2 then 0.5 else 0.03)
	end
	street(list)
	promenade(list)
	local C, B, W, K = Fathom.CINEMA, Fathom.BAND, Fathom.WHEEL, Fathom.CAROUSEL
	spot(list, "cinema", C.a, C.b, 0, 260, Places.cinema, 0.1, "fathom:cinema").wide = true
	spot(list, "bandstand", B.a, B.b, 0, 220, Places.bandstand, BED)
	spot(list, "wheel", W.a, W.b, 0, 260, Places.wheelFrame, BED).wide = true
	-- (client/FathomLife turns the wheel's rim, its cabins and the carousel.)
	spot(list, "carousel", K.a, K.b, 0, 220, function()
		return (Places.carousel())
	end, BED)
	for i = 1, #Places.STALLS do
		spot(list, "stall", 340 + i * 26, 92 - (i % 2) * 5, 0, 190, function()
			return Places.stall(i)
		end, BED)
	end
	-- The funfair's arch over its way in from the promenade.
	spot(list, "fairarch", Fathom.PROM.a1 + 14, Fathom.PROM.b, HALF_PI, 220, function()
		local out: Out = {}
		for e = -1, 1, 2 do
			box(out, "ArchPost", "Block", e * 15, 9, 0, 3, 18.6, 3, "#e5654b", "WoodPlanks", { lod = "both", solid = true })
			for k = 0, 2 do
				box(out, "ArchBand", "Block", e * 15, 3.6 + k * 5.4, 0, 3.2, 1.8, 3.2, "#f6ead0", "WoodPlanks", { lod = "both" })
			end
			box(out, "ArchBall", "Ball", e * 15, 20, 0, 3.2, 3.2, 3.2, F.WARM, "Neon", { lod = "both", light = { range = 34, brightness = 1.3, colour = F.WARM } })
		end
		box(out, "ArchSign", "Block", 0, 17.4, 0, 27, 5, 1, "#174a54", "Wood", { lod = "both", text = "FUNFAIR", tc = "#ffe9a8", ts = "#0b2a30", tw = 6, both = true, noFrame = true, dressed = true, glow = true })
		for k = 0, 13 do
			for _, y in { 14.7, 20.1 } do
				box(out, "ArchBulb", "Ball", -13 + k * 2, y, 0, 0.8, 0.8, 1.3, if k % 2 == 0 then "#ff7ac0" else F.WARM, "Neon", { lod = "near" })
			end
		end
		return out
	end, BED)
	lanterns(list, -500, 0, Fathom.CRACK.a0 - 30, 0, 16, 34)
	lanterns(list, Fathom.CRACK.a1 + 30, 0, -84, 0, 16, 42)
	lanterns(list, 84, 0, Fathom.GATE.a - 60, 0, 16, 44)
	lanterns(list, 34, Fathom.CIRCLE.b, 170, Fathom.CIRCLE.b, 14, 40)
	for _, v in Fathom.VENTS do
		spot(list, "vent", v.a, v.b, 0, 230, function()
			local out: Out = {}
			F.vent(out, 0, 0, 0)
			return out
		end, if Glass.court(v.a, v.b) or v.id == "pumps" then 0.09 elseif Fathom.offRoad(v.a, v.b) < 0 then 0.04 else BED + 0.06)
	end
	local G = Fathom.GATE
	spot(list, "seagate", G.a, G.b, HALF_PI, 320, Places.seaGate, 0, "fathom:gate").wide = true
	-- The Sleeper's cavern and the Trench: a mouth of rock on each.
	for i, q in { { Fathom.LAIR.a + 14, Fathom.LAIR.b - 54, HALF_PI }, { Fathom.TRENCH.a, Fathom.TRENCH.b, -HALF_PI * 0.5 } } do
		spot(list, "cave", q[1], q[2], q[3], 230, function()
			local out: Out = {}
			for k = 0, 8 do
				local an = -1.5 + k * 0.375
				local p = box(out, "CaveRock", "Block", math.sin(an) * 22, math.cos(an) * 20 - 1, 4 + 3 * hash(i, k), 14, 13, 18, F.pick(F.ROCKS, i + 30, k), "Slate", { lod = "both", solid = true })
				p.rz, p.ry = -an, (hash(i, k + 8) - 0.5) * 0.5
			end
			box(out, "CaveDark", "Block", 0, 6, 13, 36, 22, 2, "#061419", "SmoothPlastic", { lod = "both", solid = true })
			-- The hill of rock it goes into, so it's as solid from the side and the back.
			box(out, "CaveMound", "Egg", 0, 2, 27, 58, 48, 26, F.pick(F.ROCKS, i + 30, 20), "Slate", { lod = "both", solid = true })
			for k = 0, 10 do
				local an = -1.7 + k * 0.34
				local r = 21 + 3 * hash(i, k + 20)
				local s = 13 + 6 * hash(i, k + 31)
				local p = box(out, "CaveMound", "Egg", math.sin(an) * r, math.max(0, math.cos(an) * r - 3), 17 + 9 * hash(i, k + 42), s * 1.3, s, s * 1.5, F.pick(F.ROCKS, i + 30, k + 21), "Slate", { lod = "both" })
				p.ry, p.rz = hash(i, k + 53) * 3, -an * 0.7
			end
			F.reef(out, -20, 0, -7, 1700 + i, 4, 3, 1.2)
			F.reef(out, 20, 0, -7, 1710 + i, 4, 3, 1.2)
			-- (Its name on two posts out in front, by the way in.)
			for e = -1, 1, 2 do
				post(out, "CaveSignPost", -15 + e * 4.4, 0, -19, 8.4, 0.5, F.VERDIGRIS, "Metal", { lod = "both", solid = true })
			end
			Places.board(out, -15, 7.2, -19.4, 11.4, 2.6, if i == 1 then "KEEP QUIET" else "THE TRENCH", 0)
			Places.board(out, -15, 4.6, -19.4, 10, 1.8, if i == 1 then "IT'S ASLEEP" else "HORNS ON", 0, "#1f5a63")
			return out
		end, BED)
	end
	spots = list
	return list
end

return Town
