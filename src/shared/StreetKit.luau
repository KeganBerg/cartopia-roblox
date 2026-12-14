--!strict
-- Street lamps of the cities' parts of town (shared/Metro's districts, Downtown Highvale), built
-- from pieces in shared/FarmProps' shape so client/Farmland draws them by distance:
--   heritage  Old Town and Market Street: a cast-iron post on a fluted plinth, a four-paned
--             lantern on top under a cap and finial, a hanging flower basket in the warm seasons
--   model     Downtown: the game's own street lamp (a prop, shared/Metro's), only the banner here
-- Each carries its part of town's banner (both faces) on brackets out toward the street, so a
-- driver reads where they are. Lantern glass is marked lamp (their night colour):
-- client/WindowLights lights them at night.
--
-- (u, v) is the lamp's foot, y the sidewalk's top there, turn the way to the street (0: the street
-- is to -v; as shared/Metro's toStreet).

local StreetKit = {}

type Piece = { [string]: any }

local HALF_PI = math.pi / 2

export type Look = {
	kind: string, -- "heritage" or "modern"
	paint: string, -- post colour
	trim: string, -- bands, finial
	banner: string?, -- banner colour (no banner if nil)
	bannerTc: string?,
	text: string?, -- the banner's words
	basket: boolean?, -- a hanging flower basket
}

StreetKit.LOOKS = {
	old = { kind = "heritage", paint = "#1c1f22", trim = "#b8923a", banner = "#7a1f2b", bannerTc = "#f3e6c8", text = "OLD\nTOWN", basket = true },
	market = { kind = "heritage", paint = "#1f4a3a", trim = "#c9a24a", banner = "#e0782a", bannerTc = "#fff8e8", text = "MARKET\nST", basket = false },
	downtown = { kind = "model", paint = "#2b3035", trim = "#2b3035", banner = "#163a63", bannerTc = "#ffffff", text = "DOWN\nTOWN" },
	highvale = { kind = "heritage", paint = "#1c1f22", trim = "#b8923a", banner = "#1e4d7a", bannerTc = "#f3e6c8", text = "HIGH\nVALE", basket = true },
} :: { [string]: Look }

-- The heights a festoon of lights hangs from (over the lamp's foot), for Market Street.
StreetKit.HANG = 14.2

local FLOWERS = { "#e53950", "#f6c445", "#b450d6", "#ff8a3d", "#f5f5f5" }

local function hash(a: number, b: number): number
	local n = bit32.bxor(a * 73856093 % 4294967296, b * 19349663 % 4294967296)
	n = bit32.bxor(n, bit32.rshift(n, 13))
	n = (n * 1103515) % 4294967296
	n = bit32.bxor(n, bit32.rshift(n, 16))
	return n / 4294967296
end

-- banner: whether this one carries the banner (streets hang them on every other lamp).
function StreetKit.lamp(out: { Piece }, look: Look, u: number, v: number, y: number, turn: number, winter: boolean, seed: number, banner: boolean)
	-- along: the kerb's way; toward: out to the street.
	local au, av = math.cos(turn), -math.sin(turn)
	local tu, tv = -math.sin(turn), -math.cos(turn)
	local function at(a: number, t: number): (number, number)
		return u + au * a + tu * t, v + av * a + tv * t
	end
	local function put(p: Piece, a: number, t: number)
		p.u, p.v = at(a, t)
		p.lod = p.lod or "near"
		table.insert(out, p)
	end
	local paint, trim = look.paint, look.trim
	local top = 15
	if look.kind == "model" then
		-- The game's own street lamp stands here (a prop): only its banner is ours.
		top = 17
	else
		local H = 15
		top = H
		put({ n = "LanternPlinth", s = "Cylinder", y = y + 1.2, w = 2.4, h = 1.9, d = 1.9, rz = HALF_PI, c = paint, m = "Metal", solid = true, lod = "fine" }, 0, 0)
		put({ n = "LanternFoot", s = "Cylinder", y = y + 0.25, w = 0.5, h = 2.5, d = 2.5, rz = HALF_PI, c = paint, m = "Metal", lod = "fine" }, 0, 0)
		put({ n = "LanternRing", s = "Cylinder", y = y + 2.5, w = 0.4, h = 1.4, d = 1.4, rz = HALF_PI, c = trim, m = "Metal", lod = "fine" }, 0, 0)
		put({ n = "LanternPost", s = "Cylinder", y = y + 2.4 + (H - 2.4) / 2, w = H - 2.4, h = 0.75, d = 0.75, rz = HALF_PI, c = paint, m = "Metal", solid = true }, 0, 0)
		put({ n = "LanternRing", s = "Cylinder", y = y + 8.2, w = 0.4, h = 1.05, d = 1.05, rz = HALF_PI, c = trim, m = "Metal", lod = "fine" }, 0, 0)
		-- The lantern: a collar, four panes of glass in a frame, a wide cap, a finial.
		put({ n = "LanternBase", s = "Cylinder", y = y + H + 0.2, w = 0.5, h = 1.5, d = 1.5, rz = HALF_PI, c = paint, m = "Metal", lod = "fine" }, 0, 0)
		put({ n = "LanternGlass", s = "Block", y = y + H + 1.7, w = 1.5, h = 2.5, d = 1.5, ry = turn + math.pi / 4, c = "#f4e3b0", m = "Glass", t = 0.15, lamp = "#ffd27a" }, 0, 0)
		for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
			local r = 0.75
			local ca, ct = (c[1] - c[2]) * r * 0.707, (c[1] + c[2]) * r * 0.707
			put({ n = "LanternFrame", s = "Block", y = y + H + 1.7, w = 0.16, h = 2.6, d = 0.16, ry = turn + math.pi / 4, c = paint, m = "Metal", lod = "fine" }, ca, ct)
		end
		put({ n = "LanternCap", s = "Cylinder", y = y + H + 3.2, w = 0.5, h = 2.5, d = 2.5, rz = HALF_PI, c = paint, m = "Metal", lod = "fine" }, 0, 0)
		put({ n = "LanternHood", s = "Cylinder", y = y + H + 3.7, w = 0.5, h = 1.5, d = 1.5, rz = HALF_PI, c = paint, m = "Metal", lod = "fine" }, 0, 0)
		put({ n = "LanternFinial", s = "Ball", y = y + H + 4.2, w = 0.6, h = 0.6, d = 0.6, c = trim, m = "Metal", lod = "fine" }, 0, 0)
		if look.basket and not winter then
			-- A basket of flowers on a scroll bracket, on the kerb's side away from the banner.
			put({ n = "BasketArm", s = "Block", y = y + 11.4, w = 2.6, h = 0.18, d = 0.18, ry = turn, c = paint, m = "Metal", lod = "fine" }, 1.3, 0)
			put({ n = "BasketChain", s = "Block", y = y + 10.7, w = 0.1, h = 1.4, d = 0.1, ry = turn, c = paint, m = "Metal", lod = "fine" }, 2.4, 0)
			put({ n = "Basket", s = "Ball", y = y + 9.6, w = 1.9, h = 1.4, d = 1.9, c = "#3f6e2e", m = "LeafyGrass", lod = "fine" }, 2.4, 0)
			for k = 1, 4 do
				local a = k / 4 * math.pi * 2 + seed
				local c = FLOWERS[1 + math.floor(hash(seed, k) * #FLOWERS)]
				put({ n = "Flowers", s = "Ball", y = y + 9.95 + 0.2 * hash(seed, k + 9), w = 0.65, h = 0.65, d = 0.65, c = c, m = "SmoothPlastic", lod = "fine" }, 2.4 + math.cos(a) * 0.6, math.sin(a) * 0.6)
			end
		end
	end
	if look.banner and banner then
		-- The banner hangs out toward the street on two rods, its faces along the kerb.
		local bh = 6
		local by = y + top - 5
		for _, ry in { by + bh / 2 + 0.2, by - bh / 2 - 0.2 } do
			put({ n = "BannerRod", s = "Block", y = ry, w = 3.6, h = 0.16, d = 0.16, ry = turn + HALF_PI, c = trim, m = "Metal", lod = "fine" }, 0, 1.9)
		end
		put({ n = "Banner", s = "Block", y = by, w = 3.2, h = bh, d = 0.08, ry = turn + HALF_PI, c = look.banner, m = "Fabric", text = look.text, both = true, font = "Oswald", tc = look.bannerTc, ts = "none", pad = 0.03 }, 0, 2.1)
	end
end

-- Posters on the bus shelters' lit ad panels: the game's own places and invented brands.
local ADS = {
	{ "RACE AT\nCARTOPIA\nRACEWAY", "#d84315", "#ffffff" },
	{ "TURBO\nCOLA", "#c62828", "#fff3e0" },
	{ "TRY THE\nLUCKY\nROLL", "#6a1b9a", "#ffe082" },
	{ "DRIFT\nNIGHTS", "#0d47a1", "#80deea" },
	{ "FRESH\nFROM THE\nFARMS", "#2e7d32", "#fffde7" },
	{ "MERIDIAN\nCITY ZOO", "#ef6c00", "#ffffff" },
}

-- A bus shelter at (u, v) on the furniture line, its open side to the street (turn as lamp's):
-- a steel roof with the stop's name along its front, glass at the back, a lit ad panel at one
-- end, a bench inside and the BUS STOP sign at the kerb. Reaches 1 toward the shops and 4 out
-- toward the street from (u, v).
StreetKit.SHELTER_LEN = 12
function StreetKit.shelter(out: { Piece }, u: number, v: number, y: number, turn: number, name: string, seed: number)
	local au, av = math.cos(turn), -math.sin(turn)
	local tu, tv = -math.sin(turn), -math.cos(turn)
	local function put(p: Piece, a: number, t: number)
		p.u, p.v = u + au * a + tu * t, v + av * a + tv * t
		p.ry = turn + (p.ry or 0)
		p.lod = p.lod or "near"
		table.insert(out, p)
	end
	local L, steel = StreetKit.SHELTER_LEN, "#2f3438"
	local back, front = -0.8, 3.4
	local mid = (back + front) / 2
	put({ n = "ShelterRoof", s = "Block", y = y + 8.6, w = L + 0.6, h = 0.35, d = front - back + 1, c = steel, m = "Metal" }, 0, mid + 0.3)
	put({ n = "ShelterRoofGlass", s = "Block", y = y + 8.36, w = L - 0.4, h = 0.12, d = front - back - 0.2, c = "#b9d3e0", m = "Glass", t = 0.4, lod = "fine" }, 0, mid + 0.3)
	for _, a in { -L / 2 + 0.2, L / 2 - 0.2 } do
		for _, t in { back, front } do
			put({ n = "ShelterPost", s = "Block", y = y + 4.3, w = 0.28, h = 8.4, d = 0.28, c = steel, m = "Metal", solid = true }, a, t)
		end
	end
	put({ n = "ShelterGlass", s = "Block", y = y + 4.7, w = L - 0.6, h = 6.2, d = 0.12, c = "#a9c7d6", m = "Glass", t = 0.55, solid = true }, 0, back)
	put({ n = "ShelterRail", s = "Block", y = y + 1.6, w = L - 0.6, h = 0.18, d = 0.18, c = steel, m = "Metal", lod = "fine" }, 0, back + 0.05)
	-- The end panel: a lit poster on both faces.
	local ad = ADS[1 + seed % #ADS]
	put({ n = "ShelterAdFrame", s = "Block", y = y + 4.4, w = 0.45, h = 6.6, d = front - back - 0.4, c = steel, m = "Metal", solid = true }, L / 2 - 0.2, mid)
	put({ n = "ShelterAd", s = "Block", y = y + 4.4, w = front - back - 1, h = 5.9, d = 0.6, ry = HALF_PI, c = ad[2], m = "SmoothPlastic", text = ad[1], both = true, font = "Bangers", tc = ad[3], ts = "none", glow = true, pad = 0.06 }, L / 2 - 0.2, mid)
	-- The stop's name along the roof's front.
	put({ n = "ShelterName", s = "Block", y = y + 8.1, w = L - 1, h = 0.9, d = 0.12, c = "#163a63", m = "SmoothPlastic", text = name, font = "Oswald", tc = "#ffffff", ts = "none", pad = 0.08 }, 0, front + 0.2)
	-- A bench along the back glass.
	put({ n = "ShelterBench", s = "Block", y = y + 1.85, w = L - 4, h = 0.3, d = 1.3, c = "#8d6e63", m = "WoodPlanks", solid = true }, -1, back + 0.9)
	for _, a in { -L / 2 + 2.6, L / 2 - 4.6 } do
		put({ n = "ShelterBenchLeg", s = "Block", y = y + 0.85, w = 0.25, h = 1.7, d = 1, c = steel, m = "Metal", lod = "fine" }, a, back + 0.9)
	end
	-- The BUS STOP sign by the kerb, at the roof's upstream end.
	put({ n = "BusStopPole", s = "Cylinder", y = y + 5, w = 10, h = 0.35, d = 0.35, rz = HALF_PI, c = "#8c969e", m = "Metal", solid = true }, -L / 2 - 1.5, front + 0.6)
	-- (Its faces look along the kerb, to the bus coming.)
	put({ n = "BusStopSign", s = "Block", y = y + 9.1, w = 1.6, h = 1.9, d = 0.12, ry = HALF_PI, c = "#163a63", m = "SmoothPlastic", text = "BUS\nSTOP", both = true, font = "Oswald", tc = "#ffffff", ts = "none", pad = 0.08 }, -L / 2 - 1.5, front + 0.6)
end

-- A subway entrance (Meridian Metro, client/Popups/Subway rides it): a green steel and glass
-- pavilion on a granite plinth, open at the front, stairs going down inside into the dark, white
-- tiles, the green SUBWAY fascia with the station's name under it and a pair of globe lamps at the
-- way in. (u, v): the middle of its front edge, y the ground's top there, turn: the way it faces
-- out (as lamp's). It reaches StreetKit.SUBWAY_DEPTH back and SUBWAY_WIDTH / 2 either side.
StreetKit.SUBWAY_WIDTH, StreetKit.SUBWAY_DEPTH = 14, 12
function StreetKit.subway(out: { Piece }, u: number, v: number, y: number, turn: number, name: string, winter: boolean)
	local au, av = math.cos(turn), -math.sin(turn)
	local tu, tv = -math.sin(turn), -math.cos(turn)
	local function put(p: Piece, a: number, b: number)
		-- a across, b back from the front edge.
		p.u, p.v = u + au * a - tu * b, v + av * a - tv * b
		p.ry = turn + (p.ry or 0)
		p.lod = p.lod or "near"
		table.insert(out, p)
	end
	local W, D = StreetKit.SUBWAY_WIDTH, StreetKit.SUBWAY_DEPTH
	local green, granite, tile = "#1f5e3b", "#9e9a93", "#ece8dd"
	local P = 1.8 -- the plinth's top over the ground
	local WELL = 4 -- the stair well's half width
	-- The plinth round the well (granite), with a step up at the front.
	put({ n = "SubwayPlinth", s = "Block", y = y + P / 2, w = W, h = P, d = 3, c = granite, m = "Granite", solid = true }, 0, 1.5)
	put({ n = "SubwayPlinth", s = "Block", y = y + P / 2, w = W, h = P, d = 1, c = granite, m = "Granite", solid = true }, 0, D - 0.5)
	for _, sd in { -1, 1 } do
		put({ n = "SubwayPlinth", s = "Block", y = y + P / 2, w = W / 2 - WELL, h = P, d = D - 4, c = granite, m = "Granite", solid = true }, sd * (WELL + (W / 2 - WELL) / 2), 3 + (D - 4) / 2)
	end
	put({ n = "SubwayStep", s = "Block", y = y + P / 4, w = W - 2, h = P / 2, d = 1.2, c = granite, m = "Granite", solid = true }, 0, -0.6)
	-- Down into the well: three steps, then the dark.
	for k = 1, 3 do
		put({ n = "SubwayStair", s = "Block", y = y + (P - k * 0.45) / 2, w = WELL * 2, h = P - k * 0.45, d = 1.5, c = "#8d8a84", m = "Concrete", solid = true }, 0, 3 + (k - 0.5) * 1.5)
	end
	put({ n = "SubwayDark", s = "Block", y = y + 0.15, w = WELL * 2, h = 0.3, d = D - 8.5, c = "#0c0d0e", m = "SmoothPlastic", solid = true }, 0, 7.5 + (D - 8.5) / 2)
	-- White tiles down the well's sides and back, the way down signed.
	for _, sd in { -1, 1 } do
		put({ n = "SubwayTiles", s = "Block", y = y + P + 1.2, w = 0.3, h = 2.4, d = D - 4, c = tile, m = "CeramicTiles" }, sd * (WELL + 0.15), 3 + (D - 4) / 2)
	end
	put({ n = "SubwayBack", s = "Block", y = y + 4.6, w = WELL * 2 + 0.6, h = 9.2, d = 0.4, c = tile, m = "CeramicTiles", solid = true }, 0, D - 1.2)
	put({ n = "SubwayToTrains", s = "Block", y = y + 6.4, w = 6, h = 1.2, d = 0.1, c = "#1b1b1b", m = "SmoothPlastic", text = "TO TRAINS", font = "Oswald", tc = "#ffffff", ts = "none", pad = 0.12 }, 0, D - 1.45)
	-- The pavilion: posts, glass sides and back, a roof with the fascia.
	local H = 10
	for _, c in { { -1, 0.3 }, { 1, 0.3 }, { -1, D - 0.3 }, { 1, D - 0.3 } } do
		put({ n = "SubwayPost", s = "Block", y = y + P + H / 2, w = 0.6, h = H, d = 0.6, c = green, m = "Metal", solid = true }, c[1] * (W / 2 - 0.3), c[2])
	end
	for _, sd in { -1, 1 } do
		put({ n = "SubwayGlass", s = "Block", y = y + P + H / 2, w = 0.15, h = H - 0.6, d = D - 1.2, c = "#a9c7d6", m = "Glass", t = 0.5, solid = true }, sd * (W / 2 - 0.3), D / 2)
		put({ n = "SubwayRail", s = "Block", y = y + P + 3, w = 0.18, h = 0.18, d = D - 4, c = green, m = "Metal", lod = "fine" }, sd * (WELL + 0.6), 3 + (D - 4) / 2)
	end
	put({ n = "SubwayGlass", s = "Block", y = y + P + H / 2, w = W - 1.2, h = H - 0.6, d = 0.15, c = "#a9c7d6", m = "Glass", t = 0.5 }, 0, D - 0.3)
	put({ n = "SubwayRoof", s = "Block", y = y + P + H + 0.3, w = W + 1, h = 0.6, d = D + 1, c = green, m = "Metal", solid = true }, 0, D / 2)
	if winter then
		put({ n = "SubwayRoofSnow", s = "Block", y = y + P + H + 0.75, w = W + 0.8, h = 0.3, d = D + 0.8, c = "#eef2f5", m = "Snow" }, 0, D / 2)
	end
	put({ n = "SubwayFascia", s = "Block", y = y + P + H - 0.9, w = W - 0.6, h = 1.8, d = 0.3, c = green, m = "Metal", text = "SUBWAY", font = "Oswald", tc = "#ffffff", ts = "none", glow = true, pad = 0.12 }, 0, -0.2)
	put({ n = "SubwayName", s = "Block", y = y + P + H - 2.4, w = W - 3, h = 1, d = 0.2, c = "#0f2d1c", m = "SmoothPlastic", text = name, font = "Oswald", tc = "#f3e6c8", ts = "none", pad = 0.1 }, 0, -0.1)
	-- The globe lamps either side of the way in.
	for _, sd in { -1, 1 } do
		put({ n = "SubwayGlobePost", s = "Cylinder", y = y + 4, w = 8, h = 0.45, d = 0.45, rz = math.pi / 2, c = green, m = "Metal", solid = true }, sd * (W / 2 + 1.2), -0.8)
		put({ n = "SubwayGlobe", s = "Ball", y = y + 8.6, w = 1.6, h = 1.6, d = 1.6, c = "#e8f5e9", m = "Glass", t = 0.1, lamp = "#b9f6ca" }, sd * (W / 2 + 1.2), -0.8)
	end
	-- The route map inside, on the glass by the way down (close up only).
	put({ n = "SubwayMap", s = "Block", y = y + P + 4, w = 0.2, h = 3.4, d = 4.4, c = "#f5f5f5", m = "SmoothPlastic", lod = "fine" }, -(W / 2 - 0.6), 3.2)
end

-- A festoon of bulbs hung across a street from (u0, v0) to (u1, v1), y over the lamp's foot at
-- each end, sagging sag in the middle.
function StreetKit.festoon(out: { Piece }, u0: number, v0: number, u1: number, v1: number, y: number, sag: number, seed: number)
	local du, dv = u1 - u0, v1 - v0
	local len = math.sqrt(du * du + dv * dv)
	local ry = math.atan2(-du, -dv) -- local -z along the run
	local half = len / 2
	local tilt = math.atan2(sag, half)
	for k, s in { 0.25, 0.75 } do
		local mu, mv = u0 + du * s, v0 + dv * s
		-- (Local -z runs from start to end: the first half falls, the second rises; a turn of -tilt
		-- about x tips -z down.)
		table.insert(out, { n = "Festoon", s = "Block", u = mu, y = y - sag / 2, v = mv, w = 0.12, h = 0.12, d = math.sqrt(half * half + sag * sag), ry = ry, rx = if k == 1 then -tilt else tilt, c = "#1e1e1e", m = "SmoothPlastic", lod = "near" })
	end
	local n = math.max(2, math.floor(len / 4))
	local WARM = { "#ffd98a", "#ffe9b8", "#ffc970" }
	for k = 1, n - 1 do
		local s = k / n
		local drop = sag * (1 - math.abs(s * 2 - 1))
		local c = WARM[1 + (k + seed) % #WARM]
		table.insert(out, { n = "Bulb", s = "Ball", u = u0 + du * s, y = y - drop - 0.35, v = v0 + dv * s, w = 0.55, h = 0.7, d = 0.55, c = "#f2e6c4", m = "Glass", lamp = c, lod = "fine" })
	end
end

return StreetKit
