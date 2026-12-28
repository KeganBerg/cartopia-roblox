--!strict
-- A multi-storey car park on a city lot (shared/Metro picks the lots: Garage.fits), in place of a
-- tower: open concrete decks with parapet bands round them, columns, a stair and lift core with the
-- big blue P, an entrance with a ticket booth and barrier on its first street side, deck lights,
-- and ramps you can drive up, deck to deck, to the roof. Pieces in shared/FarmProps' shape, in the
-- lot's frame (u, v from its middle; y = floor is the sidewalk's top); client/Farmland draws them.
--
-- The ramps run along v in two lanes either side of the middle: up from the ground in lane A (-u),
-- then turn and up again in lane B (+u), and so on; each deck is open over the ramp coming up
-- through it. Parked cars (Garage.cars) are the game's own traffic cars (client/CityProps).

local Garage = {}

type Piece = { [string]: any }

local HALF_PI = math.pi / 2

Garage.DECKS = 4 -- decks over the ground floor (the last is the roof)
Garage.STOREY = 12
Garage.SLAB = 0.9
Garage.HEIGHT = Garage.DECKS * Garage.STOREY + 3.6 -- to the roof parapet's top
local RAMP_HALF = 24 -- a ramp runs v from -RAMP_HALF to +RAMP_HALF
local LANE = { -13, -2 } -- lane A's u range; lane B is its mirror
local PARAPET = 3.2
local CONCRETE, BAND = "#bdb9b2", "#d6d2ca"

local function hash(a: number, b: number): number
	local n = bit32.bxor(a * 73856093 % 4294967296, b * 19349663 % 4294967296)
	n = bit32.bxor(n, bit32.rshift(n, 13))
	n = (n * 1103515) % 4294967296
	n = bit32.bxor(n, bit32.rshift(n, 16))
	return n / 4294967296
end

-- Whether a lot of this size can hold one (room for the ramps, parking each side and the core).
function Garage.fits(w: number, d: number): boolean
	return w >= 64 and d >= 64 and w <= 170 and d <= 170
end

-- Lane A (k odd) or B's u range for the ramp from deck k - 1 up to deck k.
local function lane(k: number): (number, number)
	if k % 2 == 1 then
		return LANE[1], LANE[2]
	end
	return -LANE[2], -LANE[1]
end

-- A slab w by d at height y with an open rectangle (u0..u1, v0..v1) in it, as four pieces.
local function holed(out: { Piece }, n: string, w: number, d: number, y: number, h: number, hole: { number }?, extra: Piece)
	local function add(u0: number, u1: number, v0: number, v1: number)
		if u1 - u0 < 0.5 or v1 - v0 < 0.5 then
			return
		end
		local p: Piece = { n = n, s = "Block", u = (u0 + u1) / 2, y = y, v = (v0 + v1) / 2, w = u1 - u0, h = h, d = v1 - v0 }
		for k, x in extra do
			p[k] = x
		end
		table.insert(out, p)
	end
	if not hole then
		add(-w / 2, w / 2, -d / 2, d / 2)
		return
	end
	local u0, u1, v0, v1 = hole[1], hole[2], hole[3], hole[4]
	add(-w / 2, u0, -d / 2, d / 2)
	add(u1, w / 2, -d / 2, d / 2)
	add(u0, u1, -d / 2, v0)
	add(u0, u1, v1, d / 2)
end

-- The stair and lift core's middle: the corner away from the entrance.
local function core(w: number, d: number, entry: { number }): (number, number)
	return if entry[1] ~= 0 then -entry[1] * (w / 2 - 6) else w / 2 - 6, if entry[2] ~= 0 then -entry[2] * (d / 2 - 6) else d / 2 - 6
end

-- The garage's pieces. entry: its entrance side { fu, fv } (out from the middle).
-- White lines between the parking bays on deck k (its top at y): the bays Garage.cars fills,
-- 8 apart down each long side, clear of the core and the entrance; none under the roof's snow.
local function paintBays(out: { Piece }, w: number, d: number, y: number, entry: { number }, k: number, winter: boolean)
	local cu, cv = core(w, d, entry)
	for _, sd in { -1, 1 } do
		if winter and k == Garage.DECKS and sd < 0 then
			continue
		end
		local u = sd * (w / 2 - 7.5)
		local v = -d / 2 + 10
		local n = 0
		while v < d / 2 - 10 and n < 6 do
			local clear = not (math.abs(u - cu) < 12 and math.abs(v - cv) < 10)
			if k == 0 and entry[1] == sd and math.abs(v) < 16 then
				clear = false
			end
			if clear then
				for _, e in { -4, 4 } do
					table.insert(out, { n = "GarageBay", s = "Block", u = u, y = y + 0.03, v = v + e, w = 10, h = 0.06, d = 0.25, c = "#eeeeee", m = "SmoothPlastic", lod = "fine" })
				end
			end
			v += 8
			n += 1
		end
	end
end

function Garage.pieces(w: number, d: number, floor: number, entry: { number }, seed: number, winter: boolean): { Piece }
	local out: { Piece } = {}
	local S, T = Garage.STOREY, Garage.SLAB
	local function put(p: Piece)
		p.lod = p.lod or "near"
		table.insert(out, p)
	end
	-- Ground floor: concrete over the block's cobbles, low walls round it but at the entrance.
	put({ n = "GarageFloor", s = "Block", u = 0, y = floor + 0.25, v = 0, w = w, h = 0.5, d = d, c = "#9e9a94", m = "Concrete", lod = "both", solid = true })
	for k = 1, Garage.DECKS do
		local y = floor + k * S
		-- The deck, open over the ramp coming up through it (headroom for the cars on it).
		local u0, u1 = lane(k)
		local dir = if k % 2 == 1 then 1 else -1 -- ramp k climbs toward +v (A) or -v (B)
		-- (Open from where a car's roof would reach it to the landing, where the ramp meets it.)
		local hole = if dir > 0 then { u0 - 0.5, u1 + 0.5, -8, RAMP_HALF } else { u0 - 0.5, u1 + 0.5, -RAMP_HALF, 8 }
		holed(out, "GarageDeck", w, d, y - T / 2, T, hole, { c = CONCRETE, m = "Concrete", lod = "both", solid = true })
		-- The ramp up to it: a wedge from the deck below to this one.
		local run = RAMP_HALF * 2
		local slope = math.atan2(S, run)
		local len = math.sqrt(run * run + S * S)
		put({ n = "GarageRamp", s = "Block", u = (u0 + u1) / 2, y = y - S / 2 - T / 2, v = 0, w = u1 - u0, h = T, d = len, rx = dir * -slope, c = "#a9a59e", m = "Concrete", solid = true })
		-- Parapet bands round the deck's edge (solid: nobody drives off).
		for _, sd in { -1, 1 } do
			put({ n = "GarageBand", s = "Block", u = 0, y = y + PARAPET / 2, v = sd * (d / 2 - 0.4), w = w, h = PARAPET, d = 0.8, c = BAND, m = "Concrete", lod = "both", solid = true })
			put({ n = "GarageBand", s = "Block", u = sd * (w / 2 - 0.4), y = y + PARAPET / 2, v = 0, w = 0.8, h = PARAPET, d = d - 1.6, c = BAND, m = "Concrete", lod = "both", solid = true })
		end
		-- Painted bays along both long sides (as Garage.cars parks them), close up only.
		paintBays(out, w, d, y, entry, k, winter)
		-- Lights under the deck above (lit at night), close up only.
		if k < Garage.DECKS then
			for _, q in { { -w * 0.3, -d * 0.3 }, { w * 0.3, -d * 0.3 }, { -w * 0.3, d * 0.3 }, { w * 0.3, d * 0.3 } } do
				put({ n = "GarageLight", s = "Block", u = q[1], y = y + S - T - 0.15, v = q[2], w = 4, h = 0.25, d = 0.8, c = "#e9eef2", m = "Glass", lamp = "#f2f6ff", lod = "fine" })
			end
		end
	end
	paintBays(out, w, d, floor + 0.5, entry, 0, winter)
	-- Ground floor walls: low, open across the middle of the entrance side.
	local GW = 1.4
	for _, f in { { 0, -1 }, { 0, 1 }, { -1, 0 }, { 1, 0 } } do
		local alongU = f[2] ~= 0
		local len = if alongU then w else d
		local at = if alongU then d / 2 - 0.4 else w / 2 - 0.4
		local spans = { { -len / 2, len / 2 } }
		if f[1] == entry[1] and f[2] == entry[2] then
			spans = { { -len / 2, -13 }, { 13, len / 2 } }
		end
		for _, sp in spans do
			local mid, l = (sp[1] + sp[2]) / 2, sp[2] - sp[1]
			put({ n = "GarageWall", s = "Block", u = if alongU then mid else f[1] * at, y = floor + GW / 2, v = if alongU then f[2] * at else mid, w = if alongU then l else 0.8, h = GW, d = if alongU then 0.8 else l, c = BAND, m = "Concrete", solid = true })
		end
	end
	-- Columns up the outside (a little proud of the parapet bands), at the corners and every 24 or so along each side.
	local top = Garage.DECKS * S
	for _, f in { { 0, -1 }, { 0, 1 }, { -1, 0 }, { 1, 0 } } do
		local alongU = f[2] ~= 0
		local len = if alongU then w else d
		local n = math.max(2, math.floor(len / 24 + 0.5))
		for k = 0, n - 1 do
			local a = -len / 2 + 1 + k * (len - 2) / n
			put({ n = "GarageColumn", s = "Block", u = if alongU then a else f[1] * (w / 2 - 0.85), y = floor + top / 2, v = if alongU then f[2] * (d / 2 - 0.85) else a, w = 1.8, h = top, d = 1.8, c = CONCRETE, m = "Concrete", solid = true })
		end
	end
	-- The stair and lift core at the corner away from the entrance, the big P on top.
	local cu, cv = core(w, d, entry)
	local coreH = top + 8
	put({ n = "GarageCore", s = "Block", u = cu, y = floor + coreH / 2, v = cv, w = 11, h = coreH, d = 11, c = "#8f7f72", m = "Brick", lod = "both", solid = true })
	put({ n = "GarageCoreCap", s = "Block", u = cu, y = floor + coreH + 0.4, v = cv, w = 12, h = 0.8, d = 12, c = "#6f6259", m = "Concrete", lod = "near" })
	-- (Box signs face out of the garage on both of the core's outer sides, deep enough to stand clear
	-- of the top deck's parapet band: a flat one was half buried in it.)
	for _, f in { { if cu > 0 then 1 else -1, 0 }, { 0, if cv > 0 then 1 else -1 } } do
		local ry = if f[1] ~= 0 then (if f[1] > 0 then -HALF_PI else HALF_PI) else (if f[2] > 0 then math.pi else 0)
		put({ n = "GarageP", s = "Block", u = cu + f[1] * 6.05, y = floor + coreH - 4.5, v = cv + f[2] * 6.05, w = 8, h = 8, d = 1.1, ry = ry, c = "#1565c0", m = "SmoothPlastic", text = "P", font = "Oswald", tc = "#ffffff", ts = "none", glow = true, pad = 0.04, lod = "both" })
	end
	-- The entrance: the PARKING sign over it, a ticket booth and a barrier arm on each lane.
	local fu, fv = entry[1], entry[2]
	local alongU = fv ~= 0
	local face = if alongU then d / 2 else w / 2
	local function at(a: number, b: number): (number, number)
		-- a along the face, b in from it.
		return if alongU then a else fu * (face - b), if alongU then fv * (face - b) else a
	end
	local sry = if fu ~= 0 then (if fu > 0 then -HALF_PI else HALF_PI) else (if fv > 0 then math.pi else 0)
	do
		local u, v = at(0, -0.6)
		put({ n = "GarageSign", s = "Block", u = u, y = floor + S - 2.2, v = v, w = 26, h = 3, d = 0.4, ry = sry, c = "#0d47a1", m = "SmoothPlastic", text = "PARKING", font = "Oswald", tc = "#ffffff", ts = "none", glow = true, pad = 0.1 })
	end
	do
		local u, v = at(0, 5)
		put({ n = "GarageBooth", s = "Block", u = u, y = floor + 4.1, v = v, w = 3.6, h = 7.2, d = 3.6, ry = sry, c = "#eceff1", m = "SmoothPlastic", solid = true })
		put({ n = "GarageBoothRoof", s = "Block", u = u, y = floor + 7.9, v = v, w = 4.6, h = 0.4, d = 4.6, ry = sry, c = "#37474f", m = "Metal" })
		put({ n = "GarageBoothGlass", s = "Block", u = u, y = floor + 5.4, v = v, w = 3.7, h = 2.4, d = 3.7, ry = sry, c = "#9fc6dc", m = "Glass", t = 0.45, lod = "fine" })
	end
	for _, sd in { -1, 1 } do
		-- The arm stands up (open): no one waits at the barrier.
		local u, v = at(sd * 2.6, 6)
		put({ n = "GarageBarrier", s = "Block", u = u, y = floor + 1.4, v = v, w = 0.9, h = 2.8, d = 0.9, ry = sry, c = "#ffc107", m = "Metal" })
		local au, av = at(sd * 2.6, 6)
		put({ n = "GarageArm", s = "Block", u = au, y = floor + 6.2, v = av, w = 0.35, h = 7, d = 0.35, ry = sry, c = "#e53935", m = "SmoothPlastic", lod = "fine" })
	end
	-- Lamp posts on the roof deck.
	local ry = floor + Garage.DECKS * S
	for _, q in { { -w / 2 + 6, -d / 2 + 6 }, { w / 2 - 6, d / 2 - 6 }, { -w / 2 + 6, d / 2 - 6 } } do
		if math.abs(q[1] - cu) < 8 and math.abs(q[2] - cv) < 8 then
			continue
		end
		put({ n = "RoofLampPost", s = "Cylinder", u = q[1], y = ry + 6, v = q[2], w = 12, h = 0.5, d = 0.5, rz = HALF_PI, c = "#455a64", m = "Metal", solid = true })
		put({ n = "RoofLamp", s = "Block", u = q[1], y = ry + 12.2, v = q[2], w = 2.4, h = 0.5, d = 1.2, c = "#e9eef2", m = "Glass", lamp = "#fff1cf" })
	end
	if winter then
		-- Snow on the roof deck's open parts, a hand's depth, kept off the ramp's hole.
		-- (On the -u half: the roof's own ramp comes up through lane B, on +u.)
		local u0, u1 = -w / 2 + 1, -LANE[1] - 0.5
		put({ n = "RoofSnow", s = "Block", u = (u0 + u1) / 2, y = ry + 0.3, v = 0, w = u1 - u0, h = 0.6, d = d - 3, c = "#eef2f5", m = "Snow", lod = "near" })
	end
	return out
end

-- The cars parked in it: { du, dv, y (over the floor), turn (from the lot's frame), seed } each,
-- nose to the parapet down both long sides of each deck (not the ground floor's entrance side).
function Garage.cars(w: number, d: number, entry: { number }, seed: number): { { number } }
	local out = {}
	local cu, cv = core(w, d, entry)
	for k = 0, Garage.DECKS do
		local y = k * Garage.STOREY + (if k == 0 then 0.5 else 0)
		for _, sd in { -1, 1 } do
			local v = -d / 2 + 10
			local n = 0
			while v < d / 2 - 10 and n < 6 do
				local u = sd * (w / 2 - 7.5)
				-- (Clear of the core, and of the entrance's way in on the ground floor.)
				local clear = not (math.abs(u - cu) < 12 and math.abs(v - cv) < 10)
				if k == 0 and entry[1] == sd and math.abs(v) < 16 then
					clear = false
				end
				if clear and hash(seed * 7 + k * 3 + (if sd > 0 then 1 else 0), n) < 0.55 then
					table.insert(out, { u, v, y, if sd > 0 then HALF_PI else -HALF_PI, seed * 100 + k * 20 + n * 2 + (if sd > 0 then 1 else 0) })
				end
				v += 8
				n += 1
			end
		end
	end
	return out
end

return Garage
