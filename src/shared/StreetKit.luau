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

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local StreetLight = shared("StreetLight")
local Nature = shared("Nature")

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
	light: string?, -- its lit glass (shared/StreetLight)
}

StreetKit.LOOKS = {
	old = { kind = "heritage", paint = "#1c1f22", trim = "#b8923a", banner = "#7a1f2b", bannerTc = "#f3e6c8", text = "OLD\nTOWN", basket = true },
	market = { kind = "heritage", paint = "#1f4a3a", trim = "#c9a24a", banner = "#b4561a", bannerTc = "#fff8e8", text = "MARKET\nST", basket = false },
	downtown = { kind = "model", paint = "#2b3035", trim = "#2b3035", banner = "#163a63", bannerTc = "#ffffff", text = "DOWN\nTOWN" },
	chinatown = { kind = "heritage", paint = "#9e1b16", trim = "#d4a53a", banner = "#b71c1c", bannerTc = "#f6cf5a", text = "CHINA\nTOWN", basket = false },
	financial = { kind = "model", paint = "#2b3035", trim = "#c9a45c", banner = "#0b2545", bannerTc = "#f2d27a", text = "FINANCIAL\nDISTRICT" },
	seaport = { kind = "heritage", paint = "#1d3346", trim = "#c9a24a", banner = "#1e6f8a", bannerTc = "#f4f1ea", text = "SEA\nPORT", basket = false },
	highvale = { kind = "heritage", paint = "#1c1f22", trim = "#b8923a", banner = "#1e4d7a", bannerTc = "#f3e6c8", text = "HIGH\nVALE", basket = true },
} :: { [string]: Look }

for name, look in StreetKit.LOOKS do
	look.light = StreetLight.LAMP[name]
end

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
		put({ n = "LanternGlass", s = "Block", y = y + H + 1.7, w = 1.5, h = 2.5, d = 1.5, ry = turn + math.pi / 4, c = "#f4e3b0", m = "Glass", t = 0.15, lamp = look.light or "#ffd27a" }, 0, 0)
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
			-- (Its liner, a bush of leaves spilling over it, two kinds of bloom: shared/Nature's meshes.)
			put({ n = "Basket", s = "Ball", y = y + 9.5, w = 1.7, h = 1.3, d = 1.7, c = "#4a3626", m = "Fabric", lod = "fine" }, 2.4, 0)
			local bu, bv = at(2.4, 0)
			local spin, tint = hash(seed, 5) * math.pi * 2, if hash(seed, 6) < 0.5 then "#5d953d" else "#6a9f41"
			local bush = ({ "shrubA", "shrubB", "shrubC" })[1 + math.floor(hash(seed, 7) * 3)]
			for _, q in { { "core", "#38652a" }, { "leaf", tint }, { "shade", "#427530" } } do
				table.insert(out, Nature.piece("BasketLeaves", bush, q[1], bu, y + 9.15, bv, 2.5, 1.9, spin, q[2], "SmoothPlastic", "fine"))
			end
			local first = 1 + math.floor(hash(seed, 1) * #FLOWERS)
			for k, name in { "flowerA", "flowerB" } do
				table.insert(out, Nature.piece("Flowers", name, "petal", bu, y + 9.3, bv, 1.9, 1.5, spin + k * 2, FLOWERS[1 + (first + k) % #FLOWERS], "SmoothPlastic", "fine"))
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
	{ "VELORA\nCITY ZOO", "#ef6c00", "#ffffff" },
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
	-- (Back 0.8 out from the furniture line: clear of the shops' awnings over the sidewalk.)
	local back, front = 0.8, 3.6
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
	-- (Its faces look along the kerb, to the bus coming; it is clamped to the pole's side, the
	-- pole at its edge, so the pole never crosses the lettering.)
	put({ n = "BusStopSign", s = "Block", y = y + 9.1, w = 1.6, h = 1.9, d = 0.12, ry = HALF_PI, c = "#163a63", m = "SmoothPlastic", text = "BUS\nSTOP", both = true, font = "Oswald", tc = "#ffffff", ts = "none", pad = 0.08 }, -L / 2 - 1.5, front + 0.6 - 0.98)
	for _, dy in { -0.6, 0.6 } do
		put({ n = "BusStopClamp", s = "Block", y = y + 9.1 + dy, w = 0.5, h = 0.22, d = 0.5, c = "#8c969e", m = "Metal", lod = "fine" }, -L / 2 - 1.5, front + 0.6 - 0.1)
	end
end

-- A subway entrance (Velora Metro, client/Popups/Subway rides it): a green steel and glass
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
	-- (Its panes are clear plastic: Roblox leaves out whatever lettering is behind real Glass.)
	for _, sd in { -1, 1 } do
		put({ n = "SubwayGlass", s = "Block", y = y + P + H / 2, w = 0.15, h = H - 0.6, d = D - 1.2, c = "#a9c7d6", m = "SmoothPlastic", t = 0.5, solid = true }, sd * (W / 2 - 0.3), D / 2)
		put({ n = "SubwayRail", s = "Block", y = y + P + 3, w = 0.18, h = 0.18, d = D - 4, c = green, m = "Metal", lod = "fine" }, sd * (WELL + 0.6), 3 + (D - 4) / 2)
	end
	put({ n = "SubwayGlass", s = "Block", y = y + P + H / 2, w = W - 1.2, h = H - 0.6, d = 0.15, c = "#a9c7d6", m = "SmoothPlastic", t = 0.5 }, 0, D - 0.3)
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
	-- The route map inside, on the glass by the way down, over the handrail (close up only;
	-- client/LineZero draws it).
	put({ n = "SubwayMap", s = "Block", y = y + P + 5.3, w = 0.2, h = 3.4, d = 4.4, c = "#f5f5f5", m = "SmoothPlastic", lod = "fine" }, -(W / 2 - 0.6), 3.2)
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

-- A string of round red paper lanterns across a Chinatown street, from (u0, v0) to (u1, v1) at
-- height y, sagging by sag in the middle: two wires, a lantern about every 5 studs (gold caps, a
-- red tassel), lit warm red after dark (client/WindowLights, as the lamps' glass).
function StreetKit.lanterns(out: { Piece }, u0: number, v0: number, u1: number, v1: number, y: number, sag: number, seed: number)
	local du, dv = u1 - u0, v1 - v0
	local len = math.sqrt(du * du + dv * dv)
	local ry = math.atan2(-du, -dv)
	local half = len / 2
	local tilt = math.atan2(sag, half)
	for k, s in { 0.25, 0.75 } do
		table.insert(out, { n = "LanternWire", s = "Block", u = u0 + du * s, y = y - sag / 2, v = v0 + dv * s, w = 0.12, h = 0.12, d = math.sqrt(half * half + sag * sag), ry = ry, rx = if k == 1 then -tilt else tilt, c = "#1e1e1e", m = "SmoothPlastic", lod = "near" })
	end
	local n = math.max(3, math.floor(len / 5))
	for k = 1, n - 1 do
		local s = k / n
		local drop = sag * (1 - math.abs(s * 2 - 1))
		local u, v = u0 + du * s, v0 + dv * s
		local top = y - drop
		local big = (k + seed) % 3 == 0
		local size = if big then 1.9 else 1.5
		local h = size * 0.85
		table.insert(out, { n = "LanternCap", s = "Cylinder", u = u, y = top - 0.25, v = v, w = 0.3, h = size * 0.5, d = size * 0.5, rz = HALF_PI, c = "#d4a53a", m = "Metal", lod = "fine" })
		table.insert(out, { n = "StreetLantern", s = "Ball", u = u, y = top - 0.35 - h / 2, v = v, w = size, h = h, d = size, c = "#c8302a", m = "SmoothPlastic", lamp = "#ff6b4a", lod = "near" })
		table.insert(out, { n = "LanternCap", s = "Cylinder", u = u, y = top - 0.4 - h, v = v, w = 0.3, h = size * 0.5, d = size * 0.5, rz = HALF_PI, c = "#d4a53a", m = "Metal", lod = "fine" })
		table.insert(out, { n = "Tassel", s = "Block", u = u, y = top - 1.05 - h, v = v, w = 0.16, h = 0.9, d = 0.16, c = "#e53935", m = "SmoothPlastic", lod = "fine" })
	end
end

-- A Chinatown gate over a street: two red lacquer columns on stone drums with guardian lions,
-- carved beams in red and gold across the road, the name on a gold-framed plaque between them,
-- brackets under a double roof of green glazed tiles with ridges and turned-up ends, lanterns
-- hanging under the lower beam. (u0, v0) and (u1, v1) are the columns' feet (on each sidewalk's
-- furniture line), y the sidewalk's top; the road runs between them.
StreetKit.GATE_CLEAR = 22 -- its lower beam's underside over the sidewalk (well over any truck)
function StreetKit.gate(out: { Piece }, u0: number, v0: number, u1: number, v1: number, y: number, name: string, winter: boolean)
	local du, dv = u1 - u0, v1 - v0
	local len = math.sqrt(du * du + dv * dv)
	local au, av = du / len, dv / len -- across the road, column to column
	local tu, tv = -av, au -- along the road
	local ry = math.atan2(-du, -dv) + HALF_PI -- a part's x across the road
	local mu, mv = (u0 + u1) / 2, (v0 + v1) / 2
	local RED, GOLD, STONE = "#a8231d", "#d4a53a", "#8f8a82"
	local TILE, RIDGE = "#2f7d57", "#1f5e40"
	local SNOW = "#eef2f4"
	local function put(p: Piece, a: number, t: number)
		-- a: across from the middle; t: along the road.
		p.u, p.v = mu + au * a + tu * t, mv + av * a + tv * t
		p.ry = ry + (p.ry or 0)
		p.lod = p.lod or "near"
		table.insert(out, p)
	end
	local half = len / 2
	local C = StreetKit.GATE_CLEAR
	-- The columns, their drums, gold bands and a lion either side of each (along the road).
	for _, sd in { -1, 1 } do
		local a = sd * half
		put({ n = "GateDrum", s = "Cylinder", y = y + 1, w = 2, h = 3.6, d = 3.6, rz = HALF_PI, c = STONE, m = "Concrete", solid = true }, a, 0)
		put({ n = "GateColumn", s = "Cylinder", y = y + 2 + (C + 1 - 2) / 2, w = C + 1 - 2, h = 2.6, d = 2.6, rz = HALF_PI, c = RED, m = "SmoothPlastic", solid = true }, a, 0)
		for _, by in { 3, C - 1.5 } do
			put({ n = "GateBand", s = "Cylinder", y = y + by, w = 0.5, h = 2.8, d = 2.8, rz = HALF_PI, c = GOLD, m = "Metal", lod = "fine" }, a, 0)
		end
		for _, st in { -1, 1 } do
			local t = st * 3.4
			put({ n = "GateLionPlinth", s = "Block", y = y + 1.1, w = 2.2, h = 2.2, d = 2.2, c = STONE, m = "Concrete", solid = true }, a, t)
			put({ n = "GateLion", s = "Ball", y = y + 2.9, w = 1.7, h = 1.5, d = 2, c = "#b9b2a6", m = "Concrete" }, a, t)
			put({ n = "GateLionHead", s = "Ball", y = y + 4.1, w = 1.5, h = 1.4, d = 1.4, c = "#b9b2a6", m = "Concrete" }, a, t - st * 0.4)
			put({ n = "GateLionMane", s = "Ball", y = y + 4.2, w = 1.8, h = 1.3, d = 0.9, c = "#a39b8e", m = "Concrete", lod = "fine" }, a, t - st * 0.1)
			put({ n = "GateLionPaw", s = "Ball", y = y + 2.4, w = 0.7, h = 0.7, d = 0.7, c = "#a39b8e", m = "Concrete", lod = "fine" }, a + 0.45, t - st * 0.85)
		end
	end
	-- The beams: a lower one, the plaque over it, a top one; gold edges.
	local span = len + 3.2
	put({ n = "GateBeam", s = "Block", y = y + C + 0.8, w = span, h = 1.6, d = 2.2, c = RED, m = "SmoothPlastic" }, 0, 0)
	for _, e in { -1, 1 } do
		put({ n = "GateBeamTrim", s = "Block", y = y + C + 0.8, w = span, h = 0.3, d = 0.2, c = GOLD, m = "Metal", lod = "fine" }, 0, e * 1.15)
	end
	put({ n = "GateBeam", s = "Block", y = y + C + 5.4, w = span + 2, h = 1.4, d = 2.4, c = RED, m = "SmoothPlastic" }, 0, 0)
	for _, e in { -1, 1 } do
		put({ n = "GateBeamTrim", s = "Block", y = y + C + 5.4, w = span + 2, h = 0.3, d = 0.2, c = GOLD, m = "Metal", lod = "fine" }, 0, e * 1.25)
	end
	-- Between the beams: a panel of red and gold with the plaque in the middle, both faces.
	put({ n = "GatePanel", s = "Block", y = y + C + 3.1, w = len - 1, h = 3, d = 1.2, c = "#7a1612", m = "SmoothPlastic" }, 0, 0)
	for k = 1, 5 do
		local a = -len / 2 + 0.5 + k * (len - 1) / 6
		if math.abs(a) > 8 then
			put({ n = "GatePanelPost", s = "Block", y = y + C + 3.1, w = 0.5, h = 3, d = 1.5, c = GOLD, m = "Metal", lod = "fine" }, a, 0)
		end
	end
	put({ n = "GatePlaqueFrame", s = "Block", y = y + C + 3.3, w = 15.6, h = 4.6, d = 1.7, c = GOLD, m = "Metal" }, 0, 0)
	put({ n = "GatePlaque", s = "Block", y = y + C + 3.3, w = 14.6, h = 3.6, d = 1.9, c = "#8e1b17", m = "SmoothPlastic", text = name, both = true, font = "LuckiestGuy", tc = "#f6cf5a", ts = "#3a1205", glow = true, pad = 0.08 }, 0, 0)
	-- Brackets under the eaves, then the lower roof: a slab each way, tile ribs, a ridge, ends turned up.
	local function roof(ry0: number, w: number, deep: number, tilt: number, k0: number)
		for _, st in { -1, 1 } do
			local cy = y + ry0 - math.sin(tilt) * deep / 2
			local ct = st * math.cos(tilt) * deep / 2
			put({ n = "GateRoof", s = "Block", y = cy, w = w, h = 0.5, d = deep, rx = st * tilt, c = TILE, m = "SmoothPlastic" }, 0, ct)
			local nr = math.floor(w / 2)
			for k = 0, nr - 1 do
				put({ n = "GateRoofTile", s = "Block", y = cy + 0.4, w = 0.6, h = 0.35, d = deep, rx = st * tilt, c = RIDGE, m = "SmoothPlastic", lod = "fine" }, -w / 2 + (k + 0.5) * w / nr, ct)
			end
			if winter then
				put({ n = "GateRoofSnow", s = "Block", y = cy + 0.55, w = w - 0.6, h = 0.3, d = deep - 0.6, rx = st * tilt, c = SNOW, m = "Snow" }, 0, ct)
			end
			local ey, et = y + ry0 - math.sin(tilt) * deep, st * math.cos(tilt) * deep
			put({ n = "GateRoofEdge", s = "Cylinder", y = ey, w = w, h = 0.7, d = 0.7, c = RIDGE, m = "SmoothPlastic" }, 0, et)
			for _, sd in { -1, 1 } do
				put({ n = "GateRoofTip", s = "Block", y = ey + 0.7, w = 3, h = 0.55, d = 1.2, rz = sd * 0.5, c = RIDGE, m = "SmoothPlastic" }, sd * (w / 2 + 1), et)
				put({ n = "GateTipBall", s = "Ball", y = ey + 1.6, w = 0.7, h = 0.7, d = 0.7, c = GOLD, m = "Metal", lod = "fine" }, sd * (w / 2 + 2.3), et)
			end
		end
		put({ n = "GateRoofRidge", s = "Block", y = y + ry0 + 0.3, w = w + 1, h = 1, d = 1.2, c = RIDGE, m = "SmoothPlastic" }, 0, 0)
		for _, sd in { -1, 1 } do
			put({ n = "GateRidgeEnd", s = "Block", y = y + ry0 + 1.2, w = 2.2, h = 0.8, d = 1, rz = sd * 0.6, c = RIDGE, m = "SmoothPlastic" }, sd * (w / 2 + 0.9), 0)
		end
	end
	local nb = math.max(4, math.floor(span / 5))
	for k = 0, nb do
		local a = -span / 2 + k * span / nb
		put({ n = "GateBracket", s = "Block", y = y + C + 6.6, w = 0.8, h = 1, d = 3.4, c = GOLD, m = "SmoothPlastic", lod = "fine" }, a, 0)
	end
	roof(C + 7.8, span + 1.8, 4.2, 0.42, 0)
	-- The upper roof over the plaque, shorter and higher.
	put({ n = "GateUpperPost", s = "Block", y = y + C + 9.6, w = 1, h = 2.4, d = 1, c = RED, m = "SmoothPlastic" }, -6, 0)
	put({ n = "GateUpperPost", s = "Block", y = y + C + 9.6, w = 1, h = 2.4, d = 1, c = RED, m = "SmoothPlastic" }, 6, 0)
	put({ n = "GateUpperBeam", s = "Block", y = y + C + 11.1, w = 16, h = 0.8, d = 1.8, c = RED, m = "SmoothPlastic" }, 0, 0)
	roof(C + 12.4, 17, 3.4, 0.45, 1)
	-- Lanterns under the lower beam, both sides of the plaque's line.
	for k = 1, 4 do
		local a = -len / 2 + k * len / 5
		local top = y + C
		put({ n = "GateLanternCord", s = "Block", y = top - 0.4, w = 0.08, h = 0.8, d = 0.08, c = "#1b1b1b", m = "Metal", lod = "fine" }, a, 0)
		put({ n = "GateLanternCap", s = "Cylinder", y = top - 0.9, w = 0.3, h = 1.1, d = 1.1, rz = HALF_PI, c = GOLD, m = "Metal", lod = "fine" }, a, 0)
		put({ n = "GateStreetLantern", s = "Ball", y = top - 2.05, w = 2.2, h = 1.9, d = 2.2, c = "#c8302a", m = "SmoothPlastic", lamp = "#ff6b4a" }, a, 0)
		put({ n = "GateLanternCap", s = "Cylinder", y = top - 3.15, w = 0.3, h = 1.1, d = 1.1, rz = HALF_PI, c = GOLD, m = "Metal", lod = "fine" }, a, 0)
		put({ n = "GateTassel", s = "Block", y = top - 3.9, w = 0.18, h = 1.2, d = 0.18, c = "#e53935", m = "SmoothPlastic", lod = "fine" }, a, 0)
	end
end

-- The Financial District's bronze bull on a polished stone plinth (the towers' plazas), head down,
-- side on to the street, its name on a bronze plate on the plinth's street face. (u, v): its
-- middle; y: the ground's top; turn: the way to the street (as lamp's).
function StreetKit.bull(out: { Piece }, u: number, v: number, y: number, turn: number, winter: boolean)
	local au, av = math.cos(turn), -math.sin(turn)
	local tu, tv = -math.sin(turn), -math.cos(turn)
	local function put(p: Piece, a: number, t: number)
		p.u, p.v = u + au * a + tu * t, v + av * a + tv * t
		p.ry = turn + (p.ry or 0)
		p.lod = p.lod or "near"
		table.insert(out, p)
	end
	local BRONZE, LIGHT, STONE = "#8c6a3c", "#c9a45c", "#2e3035"
	local top = y + 2.4
	put({ n = "BullPlinth", s = "Block", y = y + 1.2, w = 12, h = 2.4, d = 5.4, c = STONE, m = "SmoothPlastic", solid = true }, 0, 0)
	put({ n = "BullPlinthCap", s = "Block", y = top - 0.1, w = 12.4, h = 0.3, d = 5.8, c = "#3a3d42", m = "SmoothPlastic", lod = "fine" }, 0, 0)
	put({ n = "BullPlate", s = "Block", y = y + 1.2, w = 6, h = 1, d = 0.12, c = LIGHT, m = "Metal", text = "THE VELORA BULL", font = "Bodoni", tc = "#1c1d21", ts = "none", pad = 0.1, lod = "fine" }, 0, 2.75)
	if winter then
		put({ n = "BullSnow", s = "Block", y = top + 0.1, w = 11.6, h = 0.2, d = 5, c = "#eef2f4", m = "Snow", lod = "fine" }, 0, 0)
	end
	-- Legs: the front pair reaching forward, the back pair pushing off; dark hooves.
	for _, leg in { { 2.7, 0.95, -0.3 }, { 2.4, -0.95, -0.18 }, { -2.7, 0.95, 0.3 }, { -2.5, -0.95, 0.22 } } do
		local a, t, lean = leg[1], leg[2], leg[3]
		put({ n = "BullLeg", s = "Cylinder", y = top + 1.6, w = 3.4, h = 0.95, d = 0.95, rz = math.pi / 2 - lean, c = BRONZE, m = "Metal" }, a - lean * 1.6, t)
		put({ n = "BullHoof", s = "Block", y = top + 0.25, w = 1.1, h = 0.5, d = 1, c = "#3b2a18", m = "Metal", lod = "fine" }, a - lean * 3.2, t)
	end
	-- Body: barrel, hump over the shoulders, rump, a low neck and head.
	put({ n = "BullBody", s = "Ball", y = top + 4.3, w = 7.4, h = 3.8, d = 3.6, c = BRONZE, m = "Metal", solid = true }, 0, 0)
	put({ n = "BullHump", s = "Ball", y = top + 5.1, w = 3.8, h = 3.6, d = 3.8, c = BRONZE, m = "Metal" }, 2.3, 0)
	put({ n = "BullRump", s = "Ball", y = top + 4.6, w = 3.4, h = 3.4, d = 3.4, c = BRONZE, m = "Metal" }, -2.8, 0)
	put({ n = "BullNeck", s = "Ball", y = top + 4.3, w = 2.8, h = 2.6, d = 2.6, c = BRONZE, m = "Metal" }, 3.9, 0)
	put({ n = "BullHead", s = "Ball", y = top + 3.4, w = 2.6, h = 2.1, d = 2.1, rz = -0.5, c = BRONZE, m = "Metal" }, 5.1, 0)
	put({ n = "BullMuzzle", s = "Ball", y = top + 2.6, w = 1.4, h = 1.3, d = 1.6, c = LIGHT, m = "Metal" }, 6, 0)
	for _, sd in { -1, 1 } do
		put({ n = "BullEye", s = "Ball", y = top + 3.7, w = 0.3, h = 0.3, d = 0.3, c = "#2b1d10", m = "Metal", lod = "fine" }, 5.5, sd * 0.85)
		put({ n = "BullEar", s = "Ball", y = top + 4.3, w = 0.5, h = 0.4, d = 0.9, c = BRONZE, m = "Metal", lod = "fine" }, 4.7, sd * 1.25)
		-- Horns: out to the side, then sweeping forward and up to a pale tip.
		put({ n = "BullHorn", s = "Cylinder", y = top + 4.2, w = 1.7, h = 0.45, d = 0.45, ry = math.pi / 2, rz = sd * 0.35, c = "#d8c49a", m = "Metal" }, 5.0, sd * 1.5)
		put({ n = "BullHorn", s = "Cylinder", y = top + 4.85, w = 1.3, h = 0.32, d = 0.32, rz = 0.8, c = "#e8dcc0", m = "Metal", lod = "fine" }, 5.5, sd * 2.2)
	end
	-- The tail, curling up off the rump, a tuft at its end.
	put({ n = "BullTail", s = "Cylinder", y = top + 5.6, w = 2.6, h = 0.28, d = 0.28, rz = -0.9, c = BRONZE, m = "Metal", lod = "fine" }, -4.6, 0)
	put({ n = "BullTuft", s = "Ball", y = top + 6.6, w = 0.7, h = 0.9, d = 0.7, c = BRONZE, m = "Metal", lod = "fine" }, -5.4, 0)
end

-- A city fountain (Velora's plazas and parks, Highvale Square): an eight-sided granite pool on a
-- low step, panelled sides under a pale coping, a pedestal carrying two cream bowls. Warm seasons:
-- sheets of water fall from each bowl into the one below, a jet sprays from the finial and the pool
-- splashes (client/Farmland's spray). Winter: the pool and bowls frozen smooth (plain glossy ice,
-- no texture to show seams), snow on the coping and bowls, icicles under the bowls' rims.
-- (u, v): its middle, y the ground's top, r the pool's outer reach (to a side's middle). far: its
-- step and walls also drawn from afar (a park's, a square's middle piece).
local TAN8 = math.tan(math.pi / 8)
function StreetKit.fountain(out: { Piece }, u: number, v: number, y: number, r: number, winter: boolean, far: boolean?)
	local function put(p: Piece)
		p.lod = p.lod or "near"
		table.insert(out, p)
	end
	-- A solid octagon (four bars across it, crossing; each a little higher, so none fight).
	local function octagon(n: string, a: number, h: number, top: number, c: string, m: string, lod: string?, t: number?, solid: boolean?)
		for k = 0, 3 do
			put({ n = n, s = "Block", u = u, y = top - h / 2 + k * 0.01, v = v, w = a * 2, h = h, d = a * 2 * TAN8, ry = k * math.pi / 4, c = c, m = m, lod = lod, t = t, solid = solid })
		end
	end
	-- An eight-sided ring of bars: a to the bars' middles, each th thick.
	local function ring(n: string, a: number, th: number, h: number, top: number, c: string, m: string, lod: string?, solid: boolean?)
		for k = 0, 7 do
			local ang = k * math.pi / 4
			put({ n = n, s = "Block", u = u + math.sin(ang) * a, y = top - h / 2, v = v + math.cos(ang) * a, w = 2 * (a + th / 2) * TAN8 + 0.02, h = h, d = th, ry = ang, c = c, m = m, lod = lod, solid = solid })
		end
	end
	local k = r / 11 -- (sizes below for a pool of 11)
	local granite, coping, cream, bronze = "#b5afa5", "#ddd6c9", "#ece4d4", "#a9834f"
	local water = if winter then "#d4ebf6" else "#3a93c6"
	local fall = "#bfe9ff"
	local snow = "#f3f7f9"
	local wallLod = if far then "both" else "near"
	-- The step and the pool's sides.
	local step = y + 0.5
	octagon("FountainStep", r + 1.4, 0.5, step, "#8f8a82", "Granite", wallLod, nil, true)
	local wall = 2.4
	local top = step + wall
	ring("FountainWall", r - 0.6, 1.2, wall, top, granite, "Granite", wallLod, true)
	ring("FountainCoping", r - 0.55, 1.9, 0.4, top + 0.4, coping, "Marble", "near", true)
	-- A sunk panel on each side, close up.
	ring("FountainPanel", r + 0.02, 0.1, wall - 0.9, top - 0.45, "#a39d93", "Granite", "fine")
	if winter then
		ring("FountainSnow", r - 0.55, 1.7, 0.22, top + 0.62, snow, "SmoothPlastic", "fine")
	end
	-- The water (or ice): a smooth top a little under the coping.
	local surface = top - 0.45
	-- (Frozen, it's solid ice to walk on; in the warm seasons a player who hops in wades.)
	octagon("FountainWater", r - 1.1, 0.3, surface, water, "Glass", "near", nil, winter)
	-- The pedestal: an eight-sided plinth in the pool, a column with bronze bands.
	octagon("FountainPlinth", 1.5 * k, surface + 0.7 - step, surface + 0.7, granite, "Granite", "near", nil, true)
	local b1 = surface + 5 * k -- the lower bowl's rim
	local b2 = b1 + 3.6 * k -- the upper bowl's rim
	local function drum(n: string, d: number, h: number, at: number, c: string, lod: string?, t: number?, m: string?, solid: boolean?)
		put({ n = n, s = "Cylinder", u = u, y = at, v = v, w = h, h = d, d = d, rz = HALF_PI, c = c, m = m or "SmoothPlastic", lod = lod, t = t, solid = solid })
	end
	-- (The pedestal's column and the bowls are solid, as the pool's walls are: a player who hops in
	-- walks round them, not through them.)
	drum("FountainColumn", 1.5 * k, b1 - surface, (b1 + surface) / 2 - 0.4, cream, nil, nil, nil, true)
	drum("FountainBand", 1.5 * k + 0.3, 0.3, surface + 1.2, bronze, "fine")
	drum("FountainBand", 1.5 * k + 0.3, 0.3, b1 - 2.6 * k, bronze, "fine")
	-- A bowl: a foot, its curved underside in two drums, the rim, a bronze lip, its water or ice.
	local function bowl(d: number, rim: number, icicles: number)
		drum("FountainBowl", d * 0.36, 0.5, rim - 1.5, cream, nil, nil, nil, true)
		drum("FountainBowl", d * 0.66, 0.6, rim - 0.95, cream, nil, nil, nil, true)
		drum("FountainBowl", d, 0.7, rim - 0.35, cream, nil, nil, nil, true)
		drum("FountainLip", d + 0.3, 0.22, rim - 0.12, bronze, "fine")
		drum("FountainBowlWater", d - 0.8, 0.1, rim + 0.03, water, "near", nil, "Glass")
		if winter then
			drum("FountainBowlSnow", d * 0.5, 0.25, rim + 0.15, snow, "fine")
			for q = 0, icicles - 1 do
				local a = (q + 0.5) * math.pi * 2 / icicles
				local len = 0.7 + 0.8 * ((q * 7) % 5) / 4
				put({ n = "Icicle", s = "Cylinder", u = u + math.cos(a) * (d / 2 - 0.15), y = rim - 0.7 - len / 2, v = v + math.sin(a) * (d / 2 - 0.15), w = len, h = 0.22, d = 0.22, rz = HALF_PI, c = "#e3f4fb", m = "Glass", t = 0.2, lod = "fine" })
			end
		end
	end
	local d1, d2 = 7 * k, 3.8 * k
	bowl(d1, b1, 12)
	drum("FountainColumn", 0.9 * k, b2 - b1, (b1 + b2) / 2, cream, nil, nil, nil, true)
	bowl(d2, b2, 8)
	-- The finial: a stem and a ball, the jet coming out of its top.
	drum("FountainStem", 0.5 * k, 0.9 * k, b2 + 0.45 * k, bronze)
	local jet = { rate = math.floor(10 + 6 * k), speed = 9 + 4 * k, life = 1.1, spread = 7, size = 0.5 + 0.35 * k }
	put({ n = "FountainFinial", s = "Ball", u = u, y = b2 + 1.1 * k, v = v, w = 0.9 * k, h = 0.9 * k, d = 0.9 * k, c = bronze, m = "Metal", spray = if winter then nil else jet })
	if not winter then
		-- Sheets of water off each bowl's rim, into the bowl or pool below, and splashes there.
		drum("FountainSheet", d1 + 0.25, b1 - 0.5 - surface, (b1 - 0.5 + surface) / 2, fall, "near", 0.72)
		drum("FountainSheet", d2 + 0.25, b2 - 0.5 - b1, (b2 - 0.5 + b1) / 2, fall, "near", 0.72)
		drum("FountainFoam", d1 + 1.2, 0.08, surface + 0.05, "#e9f8ff", "near", 0.35)
		put({ n = "FountainSplash", s = "Ball", u = u + d1 / 2, y = surface, v = v, w = 0.4, h = 0.4, d = 0.4, c = fall, t = 1, spray = { rate = math.floor(8 + 4 * k), speed = 4, life = 0.6, spread = 70, size = 0.6 + 0.3 * k } })
		put({ n = "FountainSplash", s = "Ball", u = u - d1 / 2, y = surface, v = v, w = 0.4, h = 0.4, d = 0.4, c = fall, t = 1, spray = { rate = math.floor(8 + 4 * k), speed = 4, life = 0.6, spread = 70, size = 0.6 + 0.3 * k } })
	end
end

return StreetKit
