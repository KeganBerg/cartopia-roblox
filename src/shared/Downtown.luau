--!strict
-- Downtown Highvale's buildings and street furniture, on the blocks between shared/Landscape's
-- city streets (Landscape.CITY_LINES), in the farmland's -x/-z corner. Plain arithmetic, so the
-- tests and preview tools can use it; client/Farmland draws it by distance as it does the farms
-- (pieces in shared/FarmProps' shape, "near" / "mid" / "both").
--
-- Towers rise towards the world's corner, where the far land's skyline carries on past the edge,
-- and step down to low shops by the Farm Loop. The block by the avenues is Highvale Square: a park
-- with a fountain and the town's sign, the first thing seen driving in.
--
-- Each building is one spot: { x, y, z (its middle at street level), pieces (in its own frame, u = x,
-- v = z from its middle) }. Each block's street furniture (lamps, trees) is another spot.

local Downtown = {}

type Piece = { [string]: any }
export type Spot = { x: number, y: number, z: number, pieces: { Piece }, tall: number }

local function hash(a: number, b: number): number
	local n = bit32.bxor(a * 73856093 % 4294967296, b * 19349663 % 4294967296)
	n = bit32.bxor(n, bit32.rshift(n, 13))
	n = (n * 1103515) % 4294967296
	n = bit32.bxor(n, bit32.rshift(n, 16))
	return n / 4294967296
end

local HALF_PI = math.pi / 2
local WALLS = { "#90a4ae", "#d7ccc8", "#a3b8a8", "#b0bec5", "#bcaaa4", "#9fb3c8", "#c5b49a", "#8aa1b1", "#cfd8dc" }
local SHOPS = { "#c62828", "#2e7d32", "#1565c0", "#f9a825", "#6a1b9a", "#ef6c00" }
local GLASS = "#9fc6dc"
local SIDEWALK = 24 -- from a street's middle line to the edge of the lots

local function darker(hex: string, k: number): string
	local r, g, b = tonumber(string.sub(hex, 2, 3), 16) :: number, tonumber(string.sub(hex, 4, 5), 16) :: number, tonumber(string.sub(hex, 6, 7), 16) :: number
	return string.format("#%02x%02x%02x", math.floor(r * k), math.floor(g * k), math.floor(b * k))
end

-- One building w by d, h tall, in its own frame (street level y = 0).
local function building(w: number, d: number, h: number, seed: number, winter: boolean): { Piece }
	local out: { Piece } = {}
	local wall = WALLS[1 + math.floor(hash(seed, 1) * #WALLS)]
	local shop = SHOPS[1 + math.floor(hash(seed, 2) * #SHOPS)]
	local base = 14
	-- A shop floor: a darker band, glass all round, an awning over each side.
	table.insert(out, { n = "Shopfloor", s = "Block", u = 0, y = base / 2, v = 0, w = w, h = base, d = d, c = darker(wall, 0.7), lod = "both", solid = true })
	for _, side in { { 0, -1 }, { 0, 1 }, { -1, 0 }, { 1, 0 } } do
		local alongU = side[1] == 0
		local len = (if alongU then w else d) - 8
		local u, v = side[1] * (w / 2 + 0.2), side[2] * (d / 2 + 0.2)
		table.insert(out, { n = "Shopfront", s = "Block", u = u, y = 6, v = v, w = if alongU then len else 0.4, h = 8, d = if alongU then 0.4 else len, c = GLASS, m = "Glass", lod = "near" })
		local au, av = side[1] * (w / 2 + 2.5), side[2] * (d / 2 + 2.5)
		table.insert(out, { n = "Awning", s = "Block", u = au, y = 11.5, v = av, w = if alongU then len else 5, h = 0.6, d = if alongU then 5 else len, c = shop, m = "Fabric", lod = "near" })
	end
	-- The tower: windows all over (client/Farmland puts the window picture on "win" pieces), in one
	-- or two tiers, a cornice on each, plant on the roof.
	local tiers = if h > 140 and hash(seed, 3) < 0.7 then 2 else 1
	local y = base
	local tw, td = w, d
	for k = 1, tiers do
		local th = if tiers == 2 and k == 1 then (h - base) * 0.62 else h - y
		table.insert(out, { n = "Tower", s = "Block", u = 0, y = y + th / 2, v = 0, w = tw, h = th, d = td, c = wall, lod = "both", solid = true, win = true, shadow = true })
		table.insert(out, { n = "Cornice", s = "Block", u = 0, y = y + th - 1.5, v = 0, w = tw + 3, h = 3, d = td + 3, c = if winter then "#eef2f5" else darker(wall, 0.78), lod = "both" })
		y += th
		tw, td = tw * 0.72, td * 0.72
	end
	-- Roof plant.
	for k = 1, 2 + math.floor(hash(seed, 4) * 2) do
		local ru, rv = (hash(seed, 10 + k) - 0.5) * tw * 0.8, (hash(seed, 20 + k) - 0.5) * td * 0.8
		table.insert(out, { n = "Plant", s = "Block", u = ru, y = y + 3, v = rv, w = 8, h = 6, d = 6, c = "#9e9e9e", m = "Metal", lod = "near" })
	end
	if h > 180 then
		table.insert(out, { n = "Mast", s = "Cylinder", u = 0, y = y + 20, v = 0, w = 40, h = 1.6, d = 1.6, rz = HALF_PI, c = "#cfd8dc", m = "Metal", lod = "both" })
		table.insert(out, { n = "Light", s = "Ball", u = 0, y = y + 41, v = 0, w = 3, h = 3, d = 3, c = "#ff3030", m = "Neon", lod = "both" })
	end
	return out
end

-- A block's street furniture: lamps and trees along its sidewalks (block middle cx, cz; half its
-- span half). In its own frame (u = x - cx).
local function furniture(half: number, seed: number, winter: boolean, park: boolean): { Piece }
	local out: { Piece } = {}
	local edge = half - SIDEWALK + 4
	local leaf = if winter then "#e3eaee" else "#4f8a33"
	for side = 1, 4 do
		local k = 0
		local s = -edge + 12
		while s < edge - 8 do
			k += 1
			local u, v
			if side == 1 then
				u, v = s, -edge
			elseif side == 2 then
				u, v = s, edge
			elseif side == 3 then
				u, v = -edge, s
			else
				u, v = edge, s
			end
			if k % 2 == 1 then
				table.insert(out, { n = "LampPost", s = "Cylinder", u = u, y = 9, v = v, w = 18, h = 0.7, d = 0.7, rz = HALF_PI, c = "#37474f", m = "Metal", lod = "near", solid = true })
				table.insert(out, { n = "Lamp", s = "Block", u = u, y = 18.3, v = v, w = 2.2, h = 0.8, d = 2.2, c = "#fff3c4", m = "Neon", lod = "near" })
			elseif not park then
				table.insert(out, { n = "Trunk", s = "Cylinder", u = u, y = 4, v = v, w = 8, h = 1.2, d = 1.2, rz = HALF_PI, c = "#6d4c41", m = "Wood", lod = "near", solid = true })
				table.insert(out, { n = "Leaves", s = "Ball", u = u, y = 10, v = v, w = 8, h = 8, d = 8, c = leaf, m = if winter then "Snow" else "Grass", lod = "near" })
			end
			s += 22
		end
	end
	if park then
		-- Highvale Square: lawn, paths, a fountain, trees round it, benches and the town's sign.
		local inner = half - SIDEWALK
		table.insert(out, { n = "Lawn", s = "Block", u = 0, y = 0.4, v = 0, w = inner * 2, h = 0.8, d = inner * 2, c = if winter then "#e8eef2" else "#7cb342", m = if winter then "Snow" else "Grass", lod = "both" })
		table.insert(out, { n = "Path", s = "Block", u = 0, y = 0.5, v = 0, w = inner * 2, h = 0.8, d = 10, c = "#d7ccc8", lod = "near" })
		table.insert(out, { n = "Path", s = "Block", u = 0, y = 0.5, v = 0, w = 10, h = 0.8, d = inner * 2, c = "#d7ccc8", lod = "near" })
		table.insert(out, { n = "Basin", s = "Cylinder", u = 0, y = 1.6, v = 0, w = 3.2, h = 30, d = 30, rz = HALF_PI, c = "#bdbdbd", m = "Concrete", lod = "both", solid = true })
		table.insert(out, { n = "Water", s = "Cylinder", u = 0, y = 3.1, v = 0, w = 0.4, h = 26, d = 26, rz = HALF_PI, c = if winter then "#cfe8f5" else "#4fa3d1", m = if winter then "Ice" else "Glass", lod = "near" })
		table.insert(out, { n = "Column", s = "Cylinder", u = 0, y = 7, v = 0, w = 10, h = 3, d = 3, rz = HALF_PI, c = "#e0e0e0", m = "Marble", lod = "near" })
		table.insert(out, { n = "Bowl", s = "Cylinder", u = 0, y = 12, v = 0, w = 1.2, h = 10, d = 10, rz = HALF_PI, c = "#e0e0e0", m = "Marble", lod = "near" })
		for k = 0, 9 do
			local a = k / 10 * math.pi * 2
			local r = inner * 0.72
			table.insert(out, { n = "Trunk", s = "Cylinder", u = math.cos(a) * r, y = 5, v = math.sin(a) * r, w = 10, h = 1.6, d = 1.6, rz = HALF_PI, c = "#6d4c41", m = "Wood", lod = "near", solid = true })
			table.insert(out, { n = "Leaves", s = "Ball", u = math.cos(a) * r, y = 13, v = math.sin(a) * r, w = 13, h = 13, d = 13, c = leaf, m = if winter then "Snow" else "Grass", lod = "both" })
		end
		for _, b in { { 22, 0, 0 }, { -22, 0, 0 }, { 0, 22, HALF_PI }, { 0, -22, HALF_PI } } do
			table.insert(out, { n = "Bench", s = "Block", u = b[1], y = 1.6, v = b[2], w = 7, h = 0.6, d = 2.2, ry = b[3], c = "#8d6e63", m = "WoodPlanks", lod = "near", solid = true })
		end
		-- The sign faces the avenues' corner (+x, +z), at the square's corner by them.
		local sc = inner - 16
		-- (A part's front is its -Z side: turned -135 degrees, that looks along +x, +z.)
		local turn = -3 * math.pi / 4
		table.insert(out, { n = "Sign", s = "Block", u = sc, y = 9, v = sc, w = 46, h = 12, d = 2, ry = turn, c = "#1e3a5f", lod = "both", solid = true, text = "HIGHVALE" })
		for _, du in { -18, 18 } do
			-- Along the sign's own x: (cos turn, -sin turn).
			table.insert(out, { n = "SignPost", s = "Block", u = sc + du * math.cos(turn), y = 2, v = sc - du * math.sin(turn), w = 2, h = 4, d = 2, c = "#37474f", lod = "near" })
		end
	end
	return out
end

-- Every spot downtown. Landscape: shared/Landscape; season: Catalog.SEASON.
function Downtown.spots(Landscape: any, season: string?): { Spot }
	local out: { Spot } = {}
	local winter = season == "winter"
	local lines = Landscape.CITY_LINES
	local y = Landscape.CITY_Y
	local corner = lines[#lines]
	for i = 1, #lines - 1 do
		for j = 1, #lines - 1 do
			local cx, cz = (lines[i] + lines[i + 1]) / 2, (lines[j] + lines[j + 1]) / 2
			local half = math.abs(lines[i + 1] - lines[i]) / 2
			local seed = i * 31 + j * 7
			local park = i == 1 and j == 1
			table.insert(out, { x = cx, y = y, z = cz, pieces = furniture(half, seed, winter, park), tall = 0 })
			if park then
				continue
			end
			-- How tall here: rising towards the world's corner.
			local toCorner = math.sqrt((cx - corner) ^ 2 + (cz - corner) ^ 2)
			local peak = 70 + 260 * (1 - math.clamp(toCorner / 900, 0, 1))
			local lot = half - SIDEWALK - 3
			local split = hash(seed, 5)
			local lots: { { number } } = {}
			if split < 0.3 then
				lots = { { 0, 0, lot * 2, lot * 2 } }
			elseif split < 0.6 then
				local q = lot - 6
				lots = { { -lot / 2 - 1, 0, q, lot * 2 }, { lot / 2 + 1, 0, q, lot * 2 } }
			else
				local q = lot - 6
				for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
					table.insert(lots, { c[1] * (lot / 2 + 1), c[2] * (lot / 2 + 1), q, q })
				end
			end
			for k, l in lots do
				local s = seed * 10 + k
				local h = math.max(30, peak * (0.55 + 0.6 * hash(s, 6)))
				table.insert(out, { x = cx + l[1], y = y, z = cz + l[2], pieces = building(l[3], l[4], h, s, winter), tall = h })
			end
		end
	end
	return out
end

return Downtown
