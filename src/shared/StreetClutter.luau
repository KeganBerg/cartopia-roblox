--!strict
-- The everyday things on a city sidewalk, between the lamps, trees and benches (shared/Metro's
-- furniture slots, Downtown Highvale's):
--
--   bikeshare  a "VELORA BIKES" dock: a kiosk with a lit screen and four teal hire bikes in
--              their docks (baskets, saddles, chain guards)
--   scooters   two or three lime-green hire e-scooters stood on their kickstands
--   utility    a green street cabinet on a concrete pad: vents, a lock, a stuck-on poster
--   payphone   a payphone on a post under its hood: handset on its cord, keypad, coin slot
--   mapboard   a "YOU ARE HERE" map board, the city's streets on both faces
--
-- StreetClutter.put(out, kind, u, v, y, turn, winter, seed): (u, v) its middle on the furniture
-- line, y the sidewalk's top, turn the way to the street (0: the street is to -v; as
-- shared/DistrictKit). Pieces in shared/FarmProps' shape; the solid ones stop players and cars.
-- StreetClutter.REACH[kind]: how far it reaches along the kerb either way.

local StreetClutter = {}

type Piece = { [string]: any }

local HALF_PI = math.pi / 2

StreetClutter.KINDS = { "bikeshare", "scooters", "utility", "payphone", "mapboard" }
StreetClutter.REACH = { bikeshare = 6.0, scooters = 3.2, utility = 1.8, payphone = 1.4, mapboard = 1.4 } :: { [string]: number }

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

type Put = (Piece, number, number) -> ()

local DARK, STEEL, RUBBER = "#2b2f33", "#9aa2a9", "#1d1f21"

-- A bicycle along a, its middle at (a, t), wheels on the ground: tyres and rims, a frame of
-- tubes, saddle, handlebars, a front basket and a chain guard in the colour.
local function bike(put: Put, y: number, a: number, t: number, colour: string, ry: number)
	local function at(da: number): (number, number)
		return a + math.cos(ry) * da, t + math.sin(ry) * da
	end
	local R = 0.85
	for _, da in { -1.35, 1.35 } do
		local pa, pt = at(da)
		put({ n = "BikeTyre", s = "Cylinder", y = y + R, w = 0.16, h = R * 2, d = R * 2, ry = ry + HALF_PI, c = RUBBER, m = "SmoothPlastic" }, pa, pt)
		put({ n = "BikeRim", s = "Cylinder", y = y + R, w = 0.18, h = R * 1.6, d = R * 1.6, ry = ry + HALF_PI, c = "#c8ced3", m = "Metal" }, pa, pt)
		put({ n = "BikeHub", s = "Cylinder", y = y + R, w = 0.26, h = 0.24, d = 0.24, ry = ry + HALF_PI, c = DARK, m = "Metal" }, pa, pt)
	end
	-- Frame: down tube, top tube, seat tube, the stays to the back wheel, the fork.
	local function tube(n: string, da0: number, y0: number, da1: number, y1: number, d: number, c: string)
		local len = math.sqrt((da1 - da0) ^ 2 + (y1 - y0) ^ 2)
		local pa, pt = at((da0 + da1) / 2)
		put({ n = n, s = "Cylinder", y = y + (y0 + y1) / 2, w = len, h = d, d = d, ry = ry, rz = math.atan2(y1 - y0, da1 - da0), c = c, m = "Metal" }, pa, pt)
	end
	tube("BikeFrame", 0.9, 2.05, -0.15, 1.0, 0.17, colour)
	tube("BikeFrame", 0.9, 1.95, -0.35, 1.85, 0.15, colour)
	tube("BikeFrame", -0.35, 2.2, -0.15, 1.0, 0.15, colour)
	tube("BikeFrame", -0.15, 1.0, -1.35, R, 0.1, colour)
	tube("BikeFrame", -0.35, 1.85, -1.35, R, 0.1, colour)
	tube("BikeFork", 0.9, 2.2, 1.35, R, 0.12, STEEL)
	-- Saddle and its post, bars and grips, the basket over the front wheel, the chain guard.
	local sa, st = at(-0.4)
	put({ n = "BikeSaddle", s = "Egg", y = y + 2.38, w = 0.7, h = 0.18, d = 0.34, ry = ry, c = DARK, m = "SmoothPlastic" }, sa, st)
	local ha, ht = at(0.85)
	put({ n = "BikeBars", s = "Cylinder", y = y + 2.45, w = 1.1, h = 0.09, d = 0.09, ry = ry + HALF_PI, c = STEEL, m = "Metal" }, ha, ht)
	local ba, bt = at(1.45)
	put({ n = "BikeBasket", s = "Block", y = y + 2.1, w = 0.65, h = 0.4, d = 0.75, ry = ry, c = "#4a5056", m = "DiamondPlate" }, ba, bt)
	local ga, gt = at(-0.55)
	put({ n = "BikeGuard", s = "Block", y = y + 0.95, w = 0.9, h = 0.3, d = 0.06, ry = ry, c = colour, m = "SmoothPlastic" }, ga, gt)
end

local function bikeshare(put: Put, y: number, winter: boolean)
	local teal = "#11867f"
	-- The base rail along the kerb and four docks.
	put({ n = "DockRail", s = "Block", y = y + 0.12, w = 11.6, h = 0.24, d = 3.2, c = "#5f6970", m = "Metal", solid = true }, 0, -0.1)
	for k = 0, 3 do
		local a = -3.6 + k * 2.05
		put({ n = "DockPost", s = "Block", y = y + 1.1, w = 0.4, h = 1.8, d = 0.45, c = "#5f6970", m = "Metal", solid = true }, a, -1.5)
		put({ n = "DockLight", s = "Block", y = y + 1.8, w = 0.24, h = 0.14, d = 0.47, c = "#4caf50", m = "Neon" }, a, -1.5)
		-- Each bike stands at right angles to the kerb, its front wheel up against the dock.
		bike(put, y + 0.24, a, 0.55, teal, -HALF_PI)
	end
	-- The kiosk at the end: a teal post with a lit screen and a card reader on the sidewalk side, the
	-- name on top both ways.
	put({ n = "DockKiosk", s = "Block", y = y + 2.6, w = 1.2, h = 5.2, d = 0.7, c = teal, m = "SmoothPlastic", solid = true, lod = "near" }, 5.3, 0)
	put({ n = "DockScreen", s = "Block", y = y + 3.6, w = 0.85, h = 0.85, d = 0.06, ry = math.pi, c = "#7fe3ff", m = "Neon", lamp = "#7fe3ff" }, 5.3, -0.36)
	put({ n = "DockReader", s = "Block", y = y + 2.75, w = 0.45, h = 0.35, d = 0.12, ry = math.pi, c = DARK, m = "SmoothPlastic" }, 5.3, -0.4)
	put({ n = "DockSign", s = "Block", y = y + 4.75, w = 1.15, h = 0.75, d = 0.74, c = teal, m = "SmoothPlastic", text = "VELORA\nBIKES", both = true, tc = "#ffffff", ts = "#0b4d49", pad = 0.06 }, 5.3, 0)
	if winter then
		put({ n = "DockSnow", s = "Block", y = y + 5.25, w = 1.25, h = 0.1, d = 0.8, c = "#eef2f5", m = "Snow" }, 5.3, 0)
	end
end

-- An e-scooter along a: deck, wheels, the stem up to the bars, a kickstand, lean ry.
local function scooter(put: Put, y: number, a: number, t: number, ry: number)
	local lime = "#7cc400"
	local function at(da: number): (number, number)
		return a + math.cos(ry) * da, t + math.sin(ry) * da
	end
	local da, dt = at(0)
	put({ n = "ScooterDeck", s = "Block", y = y + 0.45, w = 2.1, h = 0.22, d = 0.55, ry = ry, c = DARK, m = "SmoothPlastic" }, da, dt)
	put({ n = "ScooterTrim", s = "Block", y = y + 0.45, w = 2.12, h = 0.08, d = 0.57, ry = ry, c = lime, m = "SmoothPlastic" }, da, dt)
	for _, e in { -1.15, 1.15 } do
		local wa, wt = at(e)
		put({ n = "ScooterWheel", s = "Cylinder", y = y + 0.38, w = 0.22, h = 0.76, d = 0.76, ry = ry + HALF_PI, c = RUBBER, m = "SmoothPlastic" }, wa, wt)
	end
	local sa, st = at(1.05)
	put({ n = "ScooterStem", s = "Cylinder", y = y + 2.05, w = 3.2, h = 0.2, d = 0.2, ry = ry, rz = HALF_PI + 0.12, c = lime, m = "Metal" }, sa, st)
	local ba, bt = at(0.86)
	put({ n = "ScooterBars", s = "Cylinder", y = y + 3.62, w = 1.3, h = 0.12, d = 0.12, ry = ry + HALF_PI, c = DARK, m = "Metal" }, ba, bt)
	put({ n = "ScooterLight", s = "Block", y = y + 3.3, w = 0.12, h = 0.2, d = 0.3, ry = ry, c = "#fffde7", m = "Neon" }, ba + math.cos(ry) * 0.14, bt + math.sin(ry) * 0.14)
end

local function scooters(put: Put, y: number, seed: number)
	local n = 2 + seed % 2
	for k = 0, n - 1 do
		scooter(put, y, -1.6 + k * 1.6, 0, -HALF_PI + 0.12 * (k - 1))
	end
end

local function utility(put: Put, y: number, seed: number)
	local green = "#41614b"
	put({ n = "CabinetPad", s = "Block", y = y + 0.12, w = 3.4, h = 0.24, d = 2.0, c = "#a3a09a", m = "Concrete" }, 0, 0)
	put({ n = "Cabinet", s = "Block", y = y + 2.04, w = 3.0, h = 3.6, d = 1.5, c = green, m = "Metal", solid = true, lod = "near" }, 0, 0)
	put({ n = "CabinetLid", s = "Block", y = y + 3.92, w = 3.15, h = 0.16, d = 1.65, c = "#37543f", m = "Metal" }, 0, 0)
	-- Doors, vents, a lock and a sticker on its street and shop faces.
	put({ n = "CabinetSeam", s = "Block", y = y + 2.04, w = 0.06, h = 3.2, d = 1.52, c = "#2c4232", m = "Metal" }, 0, 0)
	for _, s in { -1, 1 } do
		for k = 0, 3 do
			put({ n = "CabinetVent", s = "Block", y = y + 3.3 - k * 0.2, w = 1.0, h = 0.07, d = 0.04, c = "#2c4232", m = "Metal" }, s * 0.75, s * 0.77)
		end
		put({ n = "CabinetLock", s = "Cylinder", y = y + 2.2, w = 0.08, h = 0.2, d = 0.2, ry = HALF_PI, c = "#c0c6cc", m = "Metal" }, s * 0.2, s * 0.77)
	end
	local posters = { { "LOST CAT\nCALL MAX", "#fff59d", "#212121" }, { "BAND\nTONIGHT", "#ff8a65", "#1a1a1a" }, { "GARAGE\nSALE", "#80deea", "#102027" } }
	local p = posters[1 + seed % #posters]
	put({ n = "CabinetPoster", s = "Block", y = y + 2.0, w = 0.9, h = 1.1, d = 0.04, ry = math.pi, c = p[2], m = "SmoothPlastic", text = p[1], tc = p[3], ts = "none", font = "PermanentMarker", pad = 0.08 }, -0.75, -0.78)
end

local function payphone(put: Put, y: number)
	-- A post behind, an open hood (back, sides, roof) round the phone, which faces the shops.
	local red = "#c62828"
	put({ n = "PhonePost", s = "Block", y = y + 1.75, w = 0.35, h = 3.5, d = 0.35, c = "#8c969e", m = "Metal", solid = true, lod = "near" }, 0, 0.35)
	put({ n = "PhoneBack", s = "Block", y = y + 4.4, w = 2.0, h = 2.6, d = 0.12, c = red, m = "SmoothPlastic", lod = "near" }, 0, 0.5)
	for _, e in { -1, 1 } do
		put({ n = "PhoneSide", s = "Block", y = y + 4.4, w = 0.1, h = 2.6, d = 1.3, c = red, m = "SmoothPlastic", lod = "near" }, e * 0.95, -0.09)
	end
	put({ n = "PhoneRoof", s = "Block", y = y + 5.75, w = 2.1, h = 0.12, d = 1.4, c = red, m = "SmoothPlastic", lod = "near" }, 0, -0.09)
	put({ n = "PhoneSign", s = "Block", y = y + 6.1, w = 2.0, h = 0.55, d = 0.5, c = "#1d1f21", m = "SmoothPlastic", text = "PHONE", both = true, tc = "#ffffff", ts = "none", font = "Oswald", pad = 0.06, lod = "near" }, 0, -0.09)
	put({ n = "PhoneShelf", s = "Block", y = y + 3.25, w = 1.8, h = 0.1, d = 0.7, c = "#8c969e", m = "Metal", lod = "near" }, 0, 0.1)
	put({ n = "PhoneBody", s = "Block", y = y + 4.25, w = 0.95, h = 1.5, d = 0.4, c = "#3a3d40", m = "Metal", lod = "near" }, 0, 0.24)
	put({ n = "PhoneKeys", s = "Block", y = y + 4.1, w = 0.5, h = 0.6, d = 0.04, c = "#c0c6cc", m = "Metal", lod = "near" }, 0.05, 0.03)
	put({ n = "PhoneSlot", s = "Block", y = y + 4.8, w = 0.3, h = 0.06, d = 0.04, c = "#111111", m = "Metal", lod = "near" }, 0.15, 0.03)
	put({ n = "PhoneHandset", s = "Block", y = y + 4.25, w = 0.22, h = 1.0, d = 0.25, c = "#1d1f21", m = "SmoothPlastic", lod = "near" }, -0.45, -0.02)
	put({ n = "PhoneCord", s = "Cylinder", y = y + 3.6, w = 0.45, h = 0.08, d = 0.08, rz = HALF_PI, c = "#5f6468", m = "Metal", lod = "near" }, -0.38, 0.05)
end

local function mapboard(put: Put, y: number, winter: boolean)
	local frame = "#163a63"
	put({ n = "MapFoot", s = "Block", y = y + 0.15, w = 2.4, h = 0.3, d = 0.9, c = "#5f6970", m = "Concrete" }, 0, 0)
	put({ n = "MapFrame", s = "Block", y = y + 3.2, w = 2.2, h = 5.8, d = 0.5, c = frame, m = "SmoothPlastic", solid = true, lod = "near" }, 0, 0)
	put({ n = "MapHead", s = "Block", y = y + 5.5, w = 2.0, h = 0.8, d = 0.52, c = frame, m = "SmoothPlastic", text = "VELORA", both = true, tc = "#ffffff", ts = "none", font = "Oswald", pad = 0.12 }, 0, 0)
	-- The map: parks green, the river blue, streets pale, the YOU ARE HERE dot, on both faces.
	for _, s in { -1, 1 } do
		local t = s * 0.27
		local ry = if s > 0 then 0 else math.pi
		put({ n = "MapPanel", s = "Block", y = y + 3.2, w = 1.9, h = 3.4, d = 0.04, ry = ry, c = "#efe8d8", m = "SmoothPlastic" }, 0, t)
		for k = 0, 3 do
			put({ n = "MapStreet", s = "Block", y = y + 1.85 + k * 0.85, w = 1.9, h = 0.1, d = 0.05, ry = ry, c = "#ffffff", m = "SmoothPlastic" }, 0, t)
			put({ n = "MapStreet", s = "Block", y = y + 3.2, w = 0.1, h = 3.4, d = 0.05, ry = ry, c = "#ffffff", m = "SmoothPlastic" }, -0.75 + k * 0.5, t)
		end
		put({ n = "MapPark", s = "Block", y = y + 4.1, w = 0.42, h = 0.7, d = 0.055, ry = ry, c = "#8bc34a", m = "SmoothPlastic" }, s * 0.5, t)
		put({ n = "MapRiver", s = "Block", y = y + 2.25, w = 1.9, h = 0.22, d = 0.055, rz = 0.18, ry = ry, c = "#64b5f6", m = "SmoothPlastic" }, 0, t)
		put({ n = "MapHere", s = "Cylinder", y = y + 3.15, w = 0.06, h = 0.24, d = 0.24, ry = ry + HALF_PI, c = "#e53935", m = "Neon" }, s * 0.1, t * 1.12)
		put({ n = "MapHereText", s = "Block", y = y + 1.35, w = 1.7, h = 0.4, d = 0.06, ry = ry, c = frame, m = "SmoothPlastic", text = "YOU ARE HERE", tc = "#ffffff", ts = "none", font = "Oswald", pad = 0.08 }, 0, t * 1.05)
	end
	if winter then
		put({ n = "MapSnow", s = "Block", y = y + 6.15, w = 2.2, h = 0.1, d = 0.55, c = "#eef2f5", m = "Snow" }, 0, 0)
	end
end

-- Which thing for a furniture slot, from a number r in [0, 1); map: a map board already stands on
-- this block (one a block is enough). Old Town keeps its old payphones and has no hire bikes.
function StreetClutter.pick(district: string?, r: number, map: boolean): string
	local kind
	if r < 0.22 then
		kind = if district == "old" then "payphone" else "bikeshare"
	elseif r < 0.44 then
		kind = "scooters"
	elseif r < 0.66 then
		kind = "utility"
	elseif r < 0.83 then
		kind = "payphone"
	else
		kind = "mapboard"
	end
	if kind == "mapboard" and map then
		kind = "utility"
	end
	return kind
end

function StreetClutter.put(out: { Piece }, kind: string, u: number, v: number, y: number, turn: number, winter: boolean, seed: number)
	local put = placer(out, u, v, turn)
	if kind == "bikeshare" then
		bikeshare(put, y, winter)
	elseif kind == "scooters" then
		scooters(put, y, seed)
	elseif kind == "utility" then
		utility(put, y, seed)
	elseif kind == "payphone" then
		payphone(put, y)
	else
		mapboard(put, y, winter)
	end
end

return StreetClutter
