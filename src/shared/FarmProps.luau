--!strict
-- What stands on each farmstead in the farmland (shared/Landscape.FARMS): a farmhouse, a red barn,
-- silos, fences, hay bales, a tractor, cows, a windmill or an orchard, by the farm's kind. Plain
-- arithmetic (no Roblox calls) so the tests and preview tools can use it; client/Farmland turns
-- the pieces into parts.
--
-- Each piece is in the yard's own frame: u along the road, y up from the yard's level, v away from
-- the road (the yard's middle is 0, 0; the road's middle is at v = -(YARD_GAP + YARD_D / 2)).
-- Everything faces the road. A piece is "near" (only drawn close up), "mid" (only drawn from
-- further off: a farm's simple shape) or "both".
--
-- Wedges are Roblox's: the slope runs down towards -Z (v) from the top of the +Z side.

local FarmProps = {}

export type Piece = {
	n: string, -- name
	s: string, -- "Block" | "Wedge" | "Cylinder" (axis along u, as Roblox's) | "Ball"
	u: number,
	y: number,
	v: number,
	w: number, -- size along u
	h: number, -- size up
	d: number, -- size along v
	ry: number?, -- turn about up (radians)
	rz: number?, -- turn about v (radians), after ry
	c: string, -- colour, hex
	m: string?, -- material (Enum.Material name), SmoothPlastic if nil
	solid: boolean?, -- cars and players bump into it
	lod: string, -- "near" | "mid" | "both"
	spin: number?, -- windmill blades: turns per second about the v axis through (u, y)
	shadow: boolean?,
	a: number?, -- an animal's piece: its index in FarmProps.cell's animals
	flap: number?, -- a bird's wing: which side
}

local function hash(a: number, b: number): number
	local n = bit32.bxor(a * 73856093 % 4294967296, b * 19349663 % 4294967296)
	n = bit32.bxor(n, bit32.rshift(n, 13))
	n = (n * 1103515) % 4294967296
	n = bit32.bxor(n, bit32.rshift(n, 16))
	return n / 4294967296
end

local HALF_PI = math.pi / 2

-- Colours. Roofs wear snow in winter.
local WALL = { "#f3ead8", "#e8d9b5", "#dfe7ea", "#f0e0d0" }
local ROOF = { "#6d4c41", "#455a64", "#7b5e57", "#5d4037" }
local BARN = { "#b23a2e", "#a5332a", "#9c3b2f" }
local TRIM = "#f5f2ea"
local SNOW = "#f2f5f8"
local GLASS = "#9fc6dc"
local DARK = "#4e342e"
local WOOD = "#8d6e63"
local HAY = "#d9b44a"

-- Adds a gable roof over a box w (along u) by d (along v) whose top is at y, ridge along u.
local function gable(out: { Piece }, name: string, u: number, y: number, v: number, w: number, d: number, rise: number, c: string, lod: string)
	local over = 1.5
	table.insert(out, { n = name, s = "Wedge", u = u, y = y + rise / 2, v = v - d / 4 - over / 2, w = w + over * 2, h = rise, d = d / 2 + over, c = c, lod = lod, solid = true, shadow = true })
	table.insert(out, { n = name, s = "Wedge", u = u, y = y + rise / 2, v = v + d / 4 + over / 2, w = w + over * 2, h = rise, d = d / 2 + over, ry = math.pi, c = c, lod = lod, solid = true, shadow = true })
end

local function house(out: { Piece }, u: number, v: number, seed: number, winter: boolean)
	local wall = WALL[1 + math.floor(hash(seed, 1) * #WALL)]
	local roof = if winter then SNOW else ROOF[1 + math.floor(hash(seed, 2) * #ROOF)]
	local W, H, D = 30, 15, 22
	table.insert(out, { n = "House", s = "Block", u = u, y = H / 2, v = v, w = W, h = H, d = D, c = wall, lod = "both", solid = true, shadow = true })
	gable(out, "Roof", u, H, v, W, D, 9, roof, "both")
	-- Chimney, door, porch and windows (near only).
	table.insert(out, { n = "Chimney", s = "Block", u = u + W / 2 - 5, y = H + 7, v = v + 4, w = 3, h = 10, d = 3, c = "#8d5b4c", m = "Brick", lod = "near" })
	table.insert(out, { n = "Door", s = "Block", u = u - 4, y = 3.5, v = v - D / 2 - 0.15, w = 4, h = 7, d = 0.4, c = DARK, lod = "near" })
	for _, wu in { u - 11, u + 4, u + 11 } do
		table.insert(out, { n = "Window", s = "Block", u = wu, y = 5, v = v - D / 2 - 0.15, w = 3.6, h = 3.6, d = 0.3, c = GLASS, m = "Glass", lod = "near" })
		table.insert(out, { n = "Window", s = "Block", u = wu, y = 11, v = v - D / 2 - 0.15, w = 3.6, h = 3, d = 0.3, c = GLASS, m = "Glass", lod = "near" })
	end
	table.insert(out, { n = "Porch", s = "Block", u = u - 4, y = 8, v = v - D / 2 - 3, w = 12, h = 0.6, d = 6, c = roof, lod = "near" })
	for _, pu in { u - 9.5, u + 1.5 } do
		table.insert(out, { n = "Post", s = "Block", u = pu, y = 4, v = v - D / 2 - 5.6, w = 0.7, h = 8, d = 0.7, c = TRIM, lod = "near" })
	end
	table.insert(out, { n = "Step", s = "Block", u = u - 4, y = 0.4, v = v - D / 2 - 3, w = 12, h = 0.8, d = 6, c = "#bcaaa4", lod = "near", solid = true })
end

local function barn(out: { Piece }, u: number, v: number, seed: number, winter: boolean)
	local red = BARN[1 + math.floor(hash(seed, 3) * #BARN)]
	local W, H, D = 38, 20, 30
	table.insert(out, { n = "Barn", s = "Block", u = u, y = H / 2, v = v, w = W, h = H, d = D, c = red, m = "WoodPlanks", lod = "both", solid = true, shadow = true })
	-- A gambrel roof: steep lower slopes, then a shallow top.
	local roof = if winter then SNOW else "#4e4a47"
	local lower = 7
	for _, side in { -1, 1 } do
		table.insert(out, { n = "Roof", s = "Wedge", u = u, y = H + lower / 2, v = v + side * (D / 2 - 2.5), w = W + 2, h = lower, d = 5 + 1, ry = if side > 0 then math.pi else 0, c = roof, lod = "near", solid = true, shadow = true })
	end
	gable(out, "Roof", u, H + lower, v, W, D - 10, 7, roof, "near")
	table.insert(out, { n = "Roof", s = "Block", u = u, y = H + lower / 2, v = v, w = W + 0.5, h = lower, d = D - 11, c = red, m = "WoodPlanks", lod = "near", solid = true })
	gable(out, "Roof", u, H, v, W, D, 14, roof, "mid")
	-- The big doors with white trim and an X brace, a hay-loft door above, trim at the corners.
	local f = v - D / 2 - 0.2
	table.insert(out, { n = "Door", s = "Block", u = u, y = 7, v = f, w = 14, h = 14, d = 0.4, c = red, m = "WoodPlanks", lod = "near" })
	for _, t in { { 0, 14.3, 15, 0.9 }, { -7.2, 7, 0.9, 14.6 }, { 7.2, 7, 0.9, 14.6 }, { 0, 7, 0.6, 14.4 } } do
		table.insert(out, { n = "Trim", s = "Block", u = u + t[1], y = t[2], v = f - 0.1, w = t[3], h = t[4], d = 0.3, c = TRIM, lod = "near" })
	end
	local diag = math.sqrt(14 ^ 2 + 14 ^ 2) / 2
	for _, a in { math.pi / 4, -math.pi / 4 } do
		for _, du in { -3.5, 3.5 } do
			table.insert(out, { n = "Brace", s = "Block", u = u + du, y = 7, v = f - 0.15, w = diag - 0.5, h = 0.7, d = 0.3, rz = a, c = TRIM, lod = "near" })
		end
	end
	table.insert(out, { n = "Loft", s = "Block", u = u, y = H + 1.5, v = f - 0.1, w = 6, h = 6, d = 0.3, c = TRIM, lod = "near" })
	table.insert(out, { n = "Loft", s = "Block", u = u, y = H + 1.5, v = f - 0.2, w = 4.6, h = 4.6, d = 0.3, c = DARK, lod = "near" })
	for _, cu in { -W / 2, W / 2 } do
		table.insert(out, { n = "Trim", s = "Block", u = u + cu, y = H / 2, v = f, w = 0.8, h = H, d = 0.8, c = TRIM, lod = "near" })
	end
end

local function silo(out: { Piece }, u: number, v: number, h: number, dia: number)
	table.insert(out, { n = "Silo", s = "Cylinder", u = u, y = h / 2, v = v, w = h, h = dia, d = dia, rz = HALF_PI, c = "#b0bec5", m = "DiamondPlate", lod = "both", solid = true, shadow = true })
	table.insert(out, { n = "Dome", s = "Ball", u = u, y = h, v = v, w = dia, h = dia, d = dia, c = "#78909c", m = "Metal", lod = "both", shadow = true })
	for k = 1, 3 do
		table.insert(out, { n = "Band", s = "Cylinder", u = u, y = h * k / 4, v = v, w = 0.6, h = dia + 0.3, d = dia + 0.3, rz = HALF_PI, c = "#90a4ae", lod = "near" })
	end
end

-- A wooden fence round a rectangle u0..u1, v0..v1 (a gap for a gate on the road side).
local function fence(out: { Piece }, u0: number, u1: number, v0: number, v1: number)
	local function run(a: number, b: number, fixed: number, alongU: boolean, gap: boolean)
		local len = b - a
		local mid = (a + b) / 2
		local function rail(y: number, from: number, to: number)
			local l, m = to - from, (from + to) / 2
			if alongU then
				table.insert(out, { n = "Rail", s = "Block", u = m, y = y, v = fixed, w = l, h = 0.5, d = 0.4, c = WOOD, lod = "near", solid = y < 2 })
			else
				table.insert(out, { n = "Rail", s = "Block", u = fixed, y = y, v = m, w = 0.4, h = 0.5, d = l, c = WOOD, lod = "near", solid = y < 2 })
			end
		end
		if gap then
			rail(1.6, a, mid - 6)
			rail(3.2, a, mid - 6)
			rail(1.6, mid + 6, b)
			rail(3.2, mid + 6, b)
		else
			rail(1.6, a, b)
			rail(3.2, a, b)
		end
		local n = math.max(1, math.floor(len / 12))
		for k = 0, n do
			local at = a + len * k / n
			if gap and math.abs(at - mid) < 6 then
				continue
			end
			if alongU then
				table.insert(out, { n = "Post", s = "Block", u = at, y = 2, v = fixed, w = 0.8, h = 4, d = 0.8, c = WOOD, lod = "near" })
			else
				table.insert(out, { n = "Post", s = "Block", u = fixed, y = 2, v = at, w = 0.8, h = 4, d = 0.8, c = WOOD, lod = "near" })
			end
		end
	end
	run(u0, u1, v0, true, true)
	run(u0, u1, v1, true, false)
	run(v0, v1, u0, false, false)
	run(v0, v1, u1, false, false)
end

local function bales(out: { Piece }, u: number, v: number, n: number, seed: number)
	for k = 1, n do
		local a = hash(seed, 10 + k) * math.pi
		table.insert(out, {
			n = "Bale",
			s = "Cylinder",
			u = u + (k - 1) % 3 * 6.5 + hash(seed, 20 + k) * 2,
			y = 2.4,
			v = v + math.floor((k - 1) / 3) * 7,
			w = 4.5,
			h = 4.8,
			d = 4.8,
			ry = a,
			c = HAY,
			m = "Fabric",
			lod = "near",
			solid = true,
		})
	end
end

local function tractor(out: { Piece }, u: number, v: number, seed: number)
	local body = if hash(seed, 30) < 0.5 then "#2e7d32" else "#c62828"
	table.insert(out, { n = "Tractor", s = "Block", u = u, y = 3.2, v = v, w = 4, h = 2.6, d = 9, c = body, lod = "near", solid = true })
	table.insert(out, { n = "Cab", s = "Block", u = u, y = 6.4, v = v + 2, w = 4.2, h = 4, d = 4, c = GLASS, m = "Glass", lod = "near" })
	table.insert(out, { n = "CabTop", s = "Block", u = u, y = 8.6, v = v + 2, w = 4.6, h = 0.5, d = 4.6, c = body, lod = "near" })
	for _, side in { -1, 1 } do
		table.insert(out, { n = "Wheel", s = "Cylinder", u = u + side * 2.8, y = 2.8, v = v + 2.5, w = 1.6, h = 5.6, d = 5.6, c = "#212121", lod = "near" })
		table.insert(out, { n = "Wheel", s = "Cylinder", u = u + side * 2.5, y = 1.6, v = v - 3, w = 1.2, h = 3.2, d = 3.2, c = "#212121", lod = "near" })
	end
end

local function cow(out: { Piece }, u: number, v: number, turn: number)
	local c, s = math.cos(turn), math.sin(turn)
	local function at(du: number, dv: number): (number, number)
		return u + du * c - dv * s, v + du * s + dv * c
	end
	local bu, bv = at(0, 0)
	table.insert(out, { n = "Cow", s = "Block", u = bu, y = 3.4, v = bv, w = 2.6, h = 2.4, d = 5, ry = -turn, c = "#fafafa", lod = "near" })
	local pu, pv = at(0.2, 0.6)
	table.insert(out, { n = "Patch", s = "Block", u = pu, y = 3.7, v = pv, w = 2.7, h = 1.4, d = 1.8, ry = -turn, c = "#212121", lod = "near" })
	local hu, hv = at(0, -3.1)
	table.insert(out, { n = "Head", s = "Block", u = hu, y = 4, v = hv, w = 1.6, h = 1.6, d = 1.8, ry = -turn, c = "#fafafa", lod = "near" })
	for _, l in { { -0.9, -1.8 }, { 0.9, -1.8 }, { -0.9, 1.8 }, { 0.9, 1.8 } } do
		local lu, lv = at(l[1], l[2])
		table.insert(out, { n = "Leg", s = "Block", u = lu, y = 1.1, v = lv, w = 0.6, h = 2.2, d = 0.6, ry = -turn, c = "#eeeeee", lod = "near" })
	end
end

local function tree(out: { Piece }, u: number, v: number, size: number, winter: boolean, fruit: boolean)
	table.insert(out, { n = "Trunk", s = "Cylinder", u = u, y = size * 0.45, v = v, w = size * 0.9, h = size * 0.16, d = size * 0.16, rz = HALF_PI, c = "#6d4c41", m = "Wood", lod = "near", solid = true })
	local leaf = if winter then "#e3eaee" elseif fruit then "#5b9a3c" else "#4f8a33"
	table.insert(out, { n = "Leaves", s = "Ball", u = u, y = size * 1.05, v = v, w = size * 0.9, h = size * 0.9, d = size * 0.9, c = leaf, m = if winter then "Snow" else "Grass", lod = "near" })
end

local function windmill(out: { Piece }, u: number, v: number, seed: number)
	local H = 42
	table.insert(out, { n = "Tower", s = "Block", u = u, y = H / 2, v = v, w = 8, h = H, d = 8, c = "#eceff1", lod = "both", solid = true, shadow = true })
	table.insert(out, { n = "Cap", s = "Wedge", u = u, y = H + 2.5, v = v - 2, w = 9, h = 5, d = 4, c = "#b23a2e", lod = "both" })
	table.insert(out, { n = "Cap", s = "Wedge", u = u, y = H + 2.5, v = v + 2, w = 9, h = 5, d = 4, ry = math.pi, c = "#b23a2e", lod = "both" })
	table.insert(out, { n = "Hub", s = "Ball", u = u, y = H - 3, v = v - 4.6, w = 2.4, h = 2.4, d = 2.4, c = "#424242", lod = "near" })
	local speed = 0.12 + 0.1 * hash(seed, 40)
	for k = 0, 3 do
		table.insert(out, { n = "Blade", s = "Block", u = u, y = H - 3, v = v - 5, w = 3.6, h = 34, d = 0.4, rz = k * HALF_PI, c = "#fafafa", lod = "both", spin = speed })
	end
	table.insert(out, { n = "Door", s = "Block", u = u, y = 3.5, v = v - 4.15, w = 3.6, h = 7, d = 0.3, c = DARK, lod = "near" })
end

-- ---------------------------------------------------------------------------------------------
-- Life in the fields: hedgerow trees and bushes along the field margins, copses, and animals
-- (sheep, cows and horses grazing in pastures, deer by the copses, birds circling), cell by cell.
-- Static pieces are in the world's frame (u = x, v = z, y the ground's height); an animal's pieces
-- carry a = its index in the animals list and are in its own frame (facing -v, feet at y = 0).

FarmProps.CELL = 400

export type Animal = { kind: string, x: number, y: number, z: number, r: number, speed: number, phase: number }

local function sheep(out: { Piece }, winter: boolean)
	local wool = if winter then "#ece7dc" else "#f5f1e8"
	table.insert(out, { n = "Sheep", s = "Block", u = 0, y = 2.1, v = 0, w = 2.8, h = 2.2, d = 3.8, c = wool, m = "Fabric", lod = "near" })
	table.insert(out, { n = "Head", s = "Block", u = 0, y = 2.7, v = -2.4, w = 1.2, h = 1.3, d = 1.4, c = "#3e3a36", lod = "near" })
	for _, lv in { -1.2, 1.2 } do
		table.insert(out, { n = "Legs", s = "Block", u = 0, y = 0.6, v = lv, w = 2, h = 1.2, d = 0.5, c = "#3e3a36", lod = "near" })
	end
end

local function horse(out: { Piece }, coat: string, small: boolean)
	local k = if small then 0.8 else 1
	table.insert(out, { n = "Body", s = "Block", u = 0, y = 4.6 * k, v = 0, w = 2.4 * k, h = 2.8 * k, d = 6.6 * k, c = coat, lod = "near" })
	table.insert(out, { n = "Neck", s = "Block", u = 0, y = 6.4 * k, v = -3.3 * k, w = 1.3 * k, h = 3.2 * k, d = 1.6 * k, c = coat, lod = "near" })
	table.insert(out, { n = "Head", s = "Block", u = 0, y = 7.6 * k, v = -4.4 * k, w = 1.2 * k, h = 1.3 * k, d = 2.8 * k, c = coat, lod = "near" })
	for _, l in { { -0.8, -2.6 }, { 0.8, -2.6 }, { -0.8, 2.6 }, { 0.8, 2.6 } } do
		table.insert(out, { n = "Leg", s = "Block", u = l[1] * k, y = 1.6 * k, v = l[2] * k, w = 0.55 * k, h = 3.2 * k, d = 0.55 * k, c = coat, lod = "near" })
	end
	if small then
		-- Antlers.
		for _, side in { -1, 1 } do
			table.insert(out, { n = "Antler", s = "Block", u = side * 0.6, y = 8.4, v = -3.6, w = 0.25, h = 1.8, d = 0.25, rz = side * 0.5, c = "#d7ccc8", lod = "near" })
		end
	else
		table.insert(out, { n = "Tail", s = "Block", u = 0, y = 4.2, v = 3.6, w = 0.5, h = 2.6, d = 0.5, c = "#3e2723", lod = "near" })
	end
end

local function bird(out: { Piece })
	table.insert(out, { n = "Bird", s = "Block", u = 0, y = 0, v = 0, w = 0.6, h = 0.6, d = 1.8, c = "#37474f", lod = "near" })
	for _, side in { -1, 1 } do
		table.insert(out, { n = "Wing", s = "Block", u = side * 1.4, y = 0.1, v = 0.1, w = 2.4, h = 0.15, d = 1, c = "#455a64", lod = "near", flap = side })
	end
end

-- The pieces and animals of farmland cell (ix, iz) (CELL studs square from ix * CELL, iz * CELL).
-- Land: shared/Landscape.
function FarmProps.cell(Land: any, ix: number, iz: number, season: string?): ({ Piece }, { Animal })
	local out: { Piece } = {}
	local animals: { Animal } = {}
	local winter = season == "winter"
	local C = FarmProps.CELL
	local x0, z0 = ix * C, iz * C
	local function ground(x: number, z: number, clear: number): number?
		local m = math.max(math.abs(x), math.abs(z))
		if m < Land.COUNTRY + 120 or m > Land.REACH - 50 or Land.cityDistance(x, z) < 40 then
			return nil
		end
		local s = Land.sample(x, z)
		if s.road < 26 + clear or (s.yard or 1000) < 10 + clear then
			return nil
		end
		return s.h
	end
	local function oak(x: number, z: number, size: number, salt: number)
		local y = ground(x, z, size * 0.5)
		if not y then
			return
		end
		local leaf = if winter then "#e3eaee" elseif hash(salt, 5) < 0.5 then "#4f8a33" else "#5f9a3a"
		table.insert(out, { n = "Trunk", s = "Cylinder", u = x, y = y + size * 0.4, v = z, w = size * 0.9, h = size * 0.16, d = size * 0.16, rz = HALF_PI, c = "#6d4c41", m = "Wood", lod = "near", solid = true })
		table.insert(out, { n = "Leaves", s = "Ball", u = x, y = y + size, v = z, w = size * 0.9, h = size * 0.9, d = size * 0.9, c = leaf, m = if winter then "Snow" else "Grass", lod = "both" })
	end
	local function bush(x: number, z: number, size: number)
		local y = ground(x, z, 2)
		if not y then
			return
		end
		table.insert(out, { n = "Bush", s = "Ball", u = x, y = y + size * 0.3, v = z, w = size, h = size, d = size, c = if winter then "#dfe6e9" else "#4a7f2e", m = if winter then "Snow" else "Grass", lod = "near" })
	end
	local seed = ix * 7919 + iz * 104729
	-- Hedgerows: along each field row's margin that crosses the cell.
	local FZ = Land.FIELD_Z
	for row = math.ceil(z0 / FZ), math.floor((z0 + C - 1) / FZ) do
		local z = row * FZ + 2.5
		local x = x0 + 13
		local k = 0
		while x < x0 + C do
			k += 1
			local h = hash(seed + row, k)
			if h < 0.2 then
				oak(x + h * 20, z, 11 + 7 * hash(seed, k + 50), seed + k)
			elseif h < 0.42 then
				bush(x + h * 10, z, 4 + 3 * hash(seed, k + 70))
			end
			x += 26
		end
	end
	-- A copse now and then, and deer by it.
	local copse: { number }? = nil
	if hash(seed, 1) < 0.35 then
		local cx, cz = x0 + 80 + hash(seed, 2) * (C - 160), z0 + 80 + hash(seed, 3) * (C - 160)
		local n = 6 + math.floor(hash(seed, 4) * 6)
		for k = 1, n do
			local a, r = hash(seed, 10 + k) * math.pi * 2, 8 + hash(seed, 20 + k) * 38
			oak(cx + math.cos(a) * r, cz + math.sin(a) * r, 12 + 8 * hash(seed, 30 + k), seed + 100 + k)
		end
		copse = { cx, cz }
	end
	local function herd(kind: string, cx: number, cz: number, n: number, spread: number)
		for k = 1, n do
			local x = cx + (hash(seed, 200 + k) - 0.5) * spread
			local z = cz + (hash(seed, 220 + k) - 0.5) * spread
			local y = ground(x, z, 12)
			if not y then
				continue
			end
			local a = #animals + 1
			local first = #out + 1
			if kind == "sheep" then
				sheep(out, winter)
			elseif kind == "cow" then
				cow(out, 0, 0, 0)
			elseif kind == "horse" then
				local coats = { "#6d4c41", "#3e2723", "#bcaaa4", "#8d6e63" }
				horse(out, coats[1 + math.floor(hash(seed, 240 + k) * #coats)], false)
			elseif kind == "deer" then
				horse(out, "#a1887f", true)
			else
				bird(out)
			end
			for q = first, #out do
				out[q].a = a
			end
			local isBird = kind == "bird"
			table.insert(animals, {
				kind = kind,
				x = x,
				y = if isBird then y + 38 + hash(seed, 260 + k) * 14 else y,
				z = z,
				r = if isBird then 40 + hash(seed, 280 + k) * 40 else 3 + hash(seed, 280 + k) * 8,
				speed = (if hash(seed, 300 + k) < 0.5 then -1 else 1) * (if isBird then 0.22 + 0.1 * hash(seed, 320 + k) else 0.03 + 0.05 * hash(seed, 320 + k)),
				phase = hash(seed, 340 + k) * math.pi * 2,
			})
		end
	end
	-- Grazing: a herd in a pasture, if the cell has one.
	for k = 1, 4 do
		local x, z = x0 + 40 + hash(seed, 400 + k) * (C - 80), z0 + 40 + hash(seed, 420 + k) * (C - 80)
		if Land.fieldKind(x, z) == "pasture" and ground(x, z, 20) then
			local h = hash(seed, 440)
			if h < 0.45 then
				herd("sheep", x, z, 5 + math.floor(hash(seed, 441) * 4), 40)
			elseif h < 0.72 then
				herd("cow", x, z, 3 + math.floor(hash(seed, 442) * 2), 50)
			else
				herd("horse", x, z, 2 + math.floor(hash(seed, 443) * 2), 50)
			end
			break
		end
	end
	if copse and hash(seed, 450) < 0.6 then
		herd("deer", copse[1] + 55, copse[2], 2 + math.floor(hash(seed, 451) * 2), 30)
	end
	if hash(seed, 460) < 0.3 then
		herd("bird", x0 + C / 2, z0 + C / 2, 4 + math.floor(hash(seed, 461) * 3), 30)
	end
	return out, animals
end

-- The pieces of one farm. farm: a Landscape.FARMS entry (kind, seed); season: Catalog.SEASON.
function FarmProps.pieces(kind: string, seed: number, season: string?): { Piece }
	local out: { Piece } = {}
	local winter = season == "winter"
	local flip = if hash(seed, 50) < 0.5 then 1 else -1 -- which side the house stands
	house(out, 44 * flip, 18, seed, winter)
	table.insert(out, { n = "Mailbox", s = "Block", u = 10, y = 3.6, v = -64, w = 1.4, h = 1.2, d = 2, c = "#c62828", lod = "near" })
	table.insert(out, { n = "MailPost", s = "Block", u = 10, y = 1.5, v = -64, w = 0.4, h = 3, d = 0.4, c = WOOD, lod = "near" })
	tree(out, 66 * flip, -10, 16, winter, false)
	tree(out, 22 * flip, 50, 14, winter, false)
	if kind == "windmill" then
		windmill(out, -36 * flip, 10, seed)
		bales(out, -20 * flip, -40, 3, seed)
		fence(out, math.min(-72 * flip, -50 * flip), math.max(-72 * flip, -50 * flip), 30, 58)
	elseif kind == "orchard" then
		for r = 0, 2 do
			for c = 0, 3 do
				tree(out, (-66 + c * 13) * flip, -36 + r * 15, 9, winter, true)
			end
		end
		barn(out, -38 * flip, 42, seed, winter)
	else
		barn(out, -22 * flip, 10, seed, winter)
		if kind ~= "hay" then
			silo(out, -50 * flip, 20, 34 + 8 * hash(seed, 60), 11)
		end
		if kind == "dairy" then
			silo(out, -50 * flip, 4, 28, 9)
			local u0, u1 = math.min(4 * flip, 30 * flip), math.max(4 * flip, 30 * flip)
			fence(out, u0, u1, -54, -26)
			for k = 1, 3 do
				cow(out, (u0 + u1) / 2 + (k - 2) * 7, -40 + (k % 2) * 4, hash(seed, 70 + k) * math.pi * 2)
			end
		elseif kind == "hay" then
			bales(out, -60 * flip, -38, 9, seed)
			tractor(out, 6 * flip, -30, seed)
		else
			tractor(out, 4 * flip, -32, seed)
			bales(out, -58 * flip, -40, 4, seed)
		end
	end
	return out
end

return FarmProps
