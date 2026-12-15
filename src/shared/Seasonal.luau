--!strict
-- The city's seasonal dressing (Catalog.SEASON), for Meridian's streets and parks and Downtown
-- Highvale:
--
--   winter  an evergreen wreath with a red bow and berries on every street lamp's post, and
--           snowmen in the parks (coal eyes and buttons, a carrot nose, stick arms, a knitted
--           scarf, a top hat or a bobble hat)
--   spring  beds of tulips in the parks, in rows, behind a brick edging
--   fall    harvest displays in the parks: a hay bale with pumpkins and gourds on and round it,
--           bundled corn stalks either side
--   summer  (the lamps' hanging flower baskets, shared/StreetKit, are already out)
--
-- Every function puts pieces in shared/FarmProps' shape: (u, v) the thing's foot, y the ground's
-- top there, turn the way it faces (as shared/DistrictKit: the thing's front looks out along +t,
-- which is -v at turn 0).

local Seasonal = {}

type Piece = { [string]: any }

local HALF_PI = math.pi / 2

local function hash(a: number, b: number): number
	local n = bit32.bxor((a * 73856093) % 4294967296, (b * 19349663) % 4294967296)
	n = bit32.bxor(n, bit32.rshift(n, 13))
	n = (n * 1103515) % 4294967296
	n = bit32.bxor(n, bit32.rshift(n, 16))
	return n / 4294967296
end

local function placer(out: { Piece }, u: number, v: number, turn: number)
	local au, av = math.cos(turn), -math.sin(turn)
	local tu, tv = -math.sin(turn), -math.cos(turn)
	return function(p: Piece, a: number, t: number)
		p.u, p.v = u + au * a + tu * t, v + av * a + tv * t
		p.ry = turn + (p.ry or 0)
		p.lod = p.lod or "fine"
		table.insert(out, p)
	end
end

-- A wreath on a lamp post (post radius r, the wreath's middle h above y), on the post's street
-- side: a ring of evergreen tufts, red berries, a red bow at the bottom with two tails.
function Seasonal.wreath(out: { Piece }, u: number, v: number, y: number, turn: number, r: number, h: number)
	local put = placer(out, u, v, turn)
	local t = r + 0.42
	local R = 0.85
	-- (All of it only up close: "fine", one on every lamp.)
	local n = 8
	for k = 0, n - 1 do
		local f = k / n * math.pi * 2
		local c = if k % 2 == 0 then "#1f5a32" else "#2d6e3e"
		put({ n = "Wreath", s = "Egg", y = y + h + math.sin(f) * R, w = 0.8, h = 0.8, d = 0.8, c = c, m = "LeafyGrass" }, math.cos(f) * R, t)
	end
	for k = 0, 3 do
		local f = (k + 0.5) / 4 * math.pi * 2 + 0.3
		put({ n = "WreathBerry", s = "Ball", y = y + h + math.sin(f) * R * 0.95, w = 0.2, h = 0.2, d = 0.2, c = "#c62828", m = "SmoothPlastic" }, math.cos(f) * R * 0.95, t + 0.24)
	end
	-- The bow: two loops, a knot, two tails hanging.
	local by = y + h - R
	for _, s in { -1, 1 } do
		put({ n = "WreathBow", s = "Block", y = by + 0.05, w = 0.5, h = 0.34, d = 0.12, rz = s * 0.35, c = "#d32f2f", m = "Fabric" }, s * 0.3, t + 0.28)
		put({ n = "WreathBow", s = "Block", y = by - 0.4, w = 0.14, h = 0.55, d = 0.08, rz = s * 0.25, c = "#b71c1c", m = "Fabric" }, s * 0.14, t + 0.26)
	end
	put({ n = "WreathBow", s = "Egg", y = by + 0.05, w = 0.24, h = 0.24, d = 0.2, c = "#b71c1c", m = "Fabric" }, 0, t + 0.3)
	-- (It hangs from a wire round the post.)
	put({ n = "WreathWire", s = "Cylinder", y = y + h + R + 0.15, w = 0.06, h = r * 2 + 0.16, d = r * 2 + 0.16, rz = HALF_PI, c = "#3a3a3a", m = "Metal" }, 0, 0)
end

-- A snowman facing +t: three snowballs, coal eyes, smile and buttons, a carrot nose, stick arms
-- with twig fingers, a scarf with a tail, and a top hat (or a bobble hat, by seed).
Seasonal.SNOWMAN_REACH = 2.4 -- from its foot, its arms' reach
function Seasonal.snowman(out: { Piece }, u: number, v: number, y: number, turn: number, seed: number)
	local put = placer(out, u, v, turn)
	local snow, coal = "#f4f7f9", "#1c1c1c"
	put({ n = "SnowmanBase", s = "Ball", y = y + 1.4, w = 3.1, h = 3.1, d = 3.1, c = snow, m = "Snow", solid = true, lod = "near" }, 0, 0)
	put({ n = "SnowmanMid", s = "Ball", y = y + 3.55, w = 2.35, h = 2.35, d = 2.35, c = snow, m = "Snow", solid = true, lod = "near" }, 0, 0)
	put({ n = "SnowmanHead", s = "Ball", y = y + 5.25, w = 1.7, h = 1.7, d = 1.7, c = snow, m = "Snow", lod = "near" }, 0, 0)
	-- Face.
	for _, s in { -1, 1 } do
		put({ n = "SnowmanEye", s = "Ball", y = y + 5.5, w = 0.2, h = 0.2, d = 0.2, c = coal, m = "SmoothPlastic" }, s * 0.3, 0.74)
	end
	put({ n = "SnowmanNose", s = "Cylinder", y = y + 5.28, w = 0.75, h = 0.2, d = 0.2, ry = -HALF_PI, c = "#ef6c00", m = "SmoothPlastic" }, 0, 1.12)
	put({ n = "SnowmanNoseTip", s = "Cylinder", y = y + 5.28, w = 0.25, h = 0.11, d = 0.11, ry = -HALF_PI, c = "#ef6c00", m = "SmoothPlastic" }, 0, 1.55)
	for k = -2, 2 do
		put({ n = "SnowmanSmile", s = "Ball", y = y + 4.92 + math.abs(k) * 0.06, w = 0.12, h = 0.12, d = 0.12, c = coal, m = "SmoothPlastic" }, k * 0.15, 0.78 - math.abs(k) * 0.05)
	end
	for k = 0, 2 do
		put({ n = "SnowmanButton", s = "Ball", y = y + 2.7 + k * 0.6, w = 0.24, h = 0.24, d = 0.24, c = coal, m = "SmoothPlastic" }, 0, (if k == 0 then 1.38 elseif k == 1 then 1.2 else 1.12) - 0.02)
	end
	-- Stick arms out to the sides, up a little, with two twig fingers each.
	for _, s in { -1, 1 } do
		put({ n = "SnowmanArm", s = "Cylinder", y = y + 4.0, w = 1.7, h = 0.13, d = 0.13, rz = s * 0.45, c = "#5d4037", m = "Wood" }, s * 1.65, 0)
		put({ n = "SnowmanTwig", s = "Cylinder", y = y + 4.55, w = 0.5, h = 0.08, d = 0.08, rz = s * 1.1, c = "#5d4037", m = "Wood" }, s * 2.3, 0)
		put({ n = "SnowmanTwig", s = "Cylinder", y = y + 4.42, w = 0.45, h = 0.08, d = 0.08, rz = s * 0.05, c = "#5d4037", m = "Wood" }, s * 2.45, 0)
	end
	-- Scarf: a band round the neck and a tail down the front.
	local scarf = if seed % 3 == 0 then "#c62828" elseif seed % 3 == 1 then "#1565c0" else "#2e7d32"
	put({ n = "SnowmanScarf", s = "Cylinder", y = y + 4.5, w = 0.42, h = 1.75, d = 1.75, rz = HALF_PI, c = scarf, m = "Fabric" }, 0, 0)
	put({ n = "SnowmanScarfTail", s = "Block", y = y + 4.0, w = 0.4, h = 1.0, d = 0.14, rx = -0.25, c = scarf, m = "Fabric" }, 0.45, 0.95)
	for k = 0, 1 do
		put({ n = "SnowmanScarfStripe", s = "Block", y = y + 3.75 + k * 0.3, w = 0.42, h = 0.08, d = 0.16, rx = -0.25, c = "#fafafa", m = "Fabric" }, 0.45, 0.98 + k * 0.07)
	end
	if seed % 2 == 0 then
		put({ n = "SnowmanHatBrim", s = "Cylinder", y = y + 5.98, w = 0.1, h = 1.7, d = 1.7, rz = HALF_PI, c = coal, m = "SmoothPlastic" }, 0, 0)
		put({ n = "SnowmanHat", s = "Cylinder", y = y + 6.5, w = 0.95, h = 1.1, d = 1.1, rz = HALF_PI, c = coal, m = "SmoothPlastic" }, 0, 0)
		put({ n = "SnowmanHatBand", s = "Cylinder", y = y + 6.15, w = 0.2, h = 1.12, d = 1.12, rz = HALF_PI, c = scarf, m = "Fabric" }, 0, 0)
	else
		put({ n = "SnowmanHat", s = "Egg", y = y + 5.85, w = 1.55, h = 1.0, d = 1.55, c = scarf, m = "Fabric" }, 0, 0)
		put({ n = "SnowmanHatBrim", s = "Cylinder", y = y + 5.7, w = 0.25, h = 1.62, d = 1.62, rz = HALF_PI, c = "#fafafa", m = "Fabric" }, 0, 0)
		put({ n = "SnowmanBobble", s = "Ball", y = y + 6.45, w = 0.5, h = 0.5, d = 0.5, c = "#fafafa", m = "Fabric" }, 0, 0)
	end
end

-- A harvest display facing +t: a hay bale with pumpkins on it and round its foot, a few gourds,
-- and a bundle of corn stalks tied at each end.
Seasonal.HARVEST_REACH = 3.6
function Seasonal.harvest(out: { Piece }, u: number, v: number, y: number, turn: number, seed: number)
	local put = placer(out, u, v, turn)
	put({ n = "HayBale", s = "Block", y = y + 0.8, w = 3.6, h = 1.6, d = 1.9, c = "#d8b45a", m = "Fabric", solid = true, lod = "near" }, 0, 0)
	for _, a in { -1.1, 1.1 } do
		put({ n = "HayTwine", s = "Block", y = y + 0.8, w = 0.1, h = 1.62, d = 1.92, c = "#8d6e3f", m = "Fabric" }, a, 0)
	end
	put({ n = "HayTop", s = "Block", y = y + 1.62, w = 3.4, h = 0.06, d = 1.7, c = "#e3c46e", m = "Fabric" }, 0, 0)
	local function pumpkin(a: number, t: number, yy: number, s: number, c: string, lod: string?)
		put({ n = "Pumpkin", s = "Egg", y = yy + 0.42 * s, w = 1.15 * s, h = 0.85 * s, d = 1.15 * s, c = c, m = "SmoothPlastic", lod = lod }, a, t)
		-- Ribs: two narrower lobes across it.
		put({ n = "PumpkinRib", s = "Egg", y = yy + 0.43 * s, w = 0.55 * s, h = 0.9 * s, d = 1.2 * s, c = c, m = "SmoothPlastic" }, a, t)
		put({ n = "PumpkinStem", s = "Cylinder", y = yy + 0.92 * s, w = 0.25 * s, h = 0.14 * s, d = 0.14 * s, rz = HALF_PI + 0.2, c = "#5b6b2e", m = "Wood" }, a, t)
	end
	pumpkin(-0.6, 0.1, y + 1.65, 1.1, "#ef7d17", "near")
	pumpkin(0.75, -0.2, y + 1.65, 0.8, "#f08a24")
	pumpkin(-1.55, 1.35, y, 1.3, "#e8711a")
	pumpkin(0.4, 1.5, y, 0.9, "#f39a33")
	pumpkin(1.6, 1.25, y, 0.7, "#e8711a")
	-- Gourds: little white and green ones on the bale.
	for k, c in { "#f4efe1", "#6f8f3a", "#e9c64c" } do
		put({ n = "Gourd", s = "Egg", y = y + 1.85, w = 0.42, h = 0.36, d = 0.42, c = c, m = "SmoothPlastic" }, 1.3 + (k - 2) * 0.35, 0.5 + (k % 2) * 0.2)
	end
	-- Corn stalks: a sheaf at each end, tied round the middle, the stalks fanning out above and
	-- below the tie, a dry tassel on each.
	for _, e in { -1, 1 } do
		local n = 7
		for k = 0, n - 1 do
			local f = k / n * math.pi * 2 + hash(seed, k + e * 7)
			local tilt = 0.1 + 0.06 * hash(seed, k + e * 13)
			local len = 4.2 + 0.6 * hash(seed, k + e * 19)
			put({ n = "CornStalk", s = "Cylinder", y = y + len / 2, w = len, h = 0.16, d = 0.16, ry = f, rz = HALF_PI - tilt, c = if k % 2 == 0 then "#c9a85a" else "#b89a4e", m = "Grass", lod = if k == 0 then "near" else "fine" }, e * 2.25, -0.3)
			local reach = math.sin(tilt) * len / 2
			put({ n = "CornTassel", s = "Block", y = y + len + 0.1, w = 0.14, h = 0.7, d = 0.14, ry = f, rz = -tilt * 2.5, c = "#d9bf73", m = "Grass" }, e * 2.25 + math.cos(f) * reach, -0.3 + math.sin(f) * reach)
		end
		put({ n = "CornTie", s = "Cylinder", y = y + 1.6, w = 0.16, h = 0.6, d = 0.6, rz = HALF_PI, c = "#8d6e3f", m = "Fabric" }, e * 2.25, -0.3)
	end
end

-- A tulip bed w along a by d across, behind a low brick edging: rows of tulips in blocks of
-- colour on green stems with a leaf each.
function Seasonal.tulips(out: { Piece }, u: number, v: number, y: number, turn: number, w: number, d: number, seed: number)
	local put = placer(out, u, v, turn)
	put({ n = "TulipSoil", s = "Block", y = y + 0.1, w = w, h = 0.2, d = d, c = "#4e3726", m = "Ground", lod = "near" }, 0, 0)
	for _, s in { -1, 1 } do
		put({ n = "TulipEdge", s = "Block", y = y + 0.2, w = w + 0.5, h = 0.4, d = 0.25, c = "#9c4a34", m = "Brick", lod = "near" }, 0, s * (d / 2 + 0.12))
		put({ n = "TulipEdge", s = "Block", y = y + 0.2, w = 0.25, h = 0.4, d = d, c = "#9c4a34", m = "Brick" }, s * (w / 2 + 0.12), 0)
	end
	local colours = { "#e53935", "#fdd835", "#f06292", "#ffffff", "#8e24aa", "#fb8c00" }
	local cols, rows = math.max(2, math.floor(w / 1.1)), math.max(2, math.floor(d / 1.1))
	for i = 1, cols do
		-- Each block of a few columns its own colour.
		local c = colours[1 + (math.floor((i - 1) / 3) + seed) % #colours]
		for j = 1, rows do
			local a = -w / 2 + (i - 0.5) * w / cols
			local t = -d / 2 + (j - 0.5) * d / rows + (if i % 2 == 0 then 0.15 else -0.15)
			local hh = 0.9 + hash(seed + i, j) * 0.3
			put({ n = "TulipStem", s = "Cylinder", y = y + 0.2 + hh / 2, w = hh, h = 0.08, d = 0.08, rz = HALF_PI, c = "#4f8a33", m = "Grass" }, a, t)
			put({ n = "TulipBloom", s = "Egg", y = y + 0.25 + hh, w = 0.34, h = 0.45, d = 0.34, c = c, m = "SmoothPlastic" }, a, t)
			if (i + j) % 2 == 0 then
				put({ n = "TulipLeaf", s = "Block", y = y + 0.45, w = 0.12, h = 0.55, d = 0.3, rz = 0.3, ry = i, c = "#3f7a2a", m = "Grass" }, a + 0.08, t)
			end
		end
	end
end

return Seasonal
