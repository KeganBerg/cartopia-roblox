--!nocheck
-- Writes Velora City's and Downtown Highvale's pieces as JSON on stdout, for
-- tools/check/cityfit.mjs: every spot's pieces (shared/Metro.spots, shared/Downtown.spots, as
-- client/Farmland builds them), the world-space ground and walls (Metro.fixed, MetroEdge.fixed),
-- the towers (Metro.towers) and the game's own models along the streets (Metro.props,
-- Downtown.props).
--
--   luau tools/check/citydump.luau [season] > city.json

local Metro = require("../../src/shared/Metro")
local Downtown = require("../../src/shared/Downtown")
local Landscape = require("../../src/shared/Landscape")
local MetroEdge = require("../../src/shared/MetroEdge")
local SuburbStreets = require("../../src/shared/SuburbStreets")
local Interiors = require("../../src/shared/Interiors")
local Floors = require("../../src/shared/Floors")
local FarmProps = require("../../src/shared/FarmProps")
local Homes = require("../../src/shared/Homes")
local HomeTowers = require("../../src/shared/HomeTowers")
local HomeRooms = require("../../src/shared/HomeRooms")
local HomeFurniture = require("../../src/shared/HomeFurniture")

local args = ({ ... } :: any)
local season = args[1] or "winter"

local function enc(v: any): string
	local t = type(v)
	if t == "number" then
		if v ~= v or v == math.huge or v == -math.huge then
			return "0"
		end
		return string.format("%.4f", v)
	elseif t == "string" then
		return '"' .. v:gsub("\\", "\\\\"):gsub('"', '\\"'):gsub("\n", "\\n") .. '"'
	elseif t == "boolean" then
		return tostring(v)
	elseif t == "table" then
		if #v > 0 or next(v) == nil then
			local o = {}
			for i, x in ipairs(v) do
				o[i] = enc(x)
			end
			return "[" .. table.concat(o, ",") .. "]"
		end
		local o = {}
		for k, x in pairs(v) do
			if type(x) ~= "function" then
				table.insert(o, enc(tostring(k)) .. ":" .. enc(x))
			end
		end
		return "{" .. table.concat(o, ",") .. "}"
	end
	return "null"
end

-- Furnished rooms and farm props on their own, each standing on y = ground: every shop kind at a
-- narrow, middling and wide frontage, a spread of tower floors, the farms' props.
local rooms = {}
local function room(name: string, pieces: any, ground: number)
	-- (Some return (pieces, spots).)
	table.insert(rooms, { name = name, pieces = pieces, ground = ground })
end
for _, k in Interiors.ALL do
	for _, W in { 22, 34, 48 } do
		room(`{k} shop, {W} wide`, (Interiors.unit(k, W, 7)), 0)
	end
end
local lobbies = Metro.lobbies()
for i = 1, #lobbies, 4 do
	local plan = Floors.plan(lobbies[i], i)
	for k = 1, #plan, math.max(1, #plan // 6) do
		room(`{plan[k].kind} floor {k} of lobby tower {i}`, (Floors.room(plan[k])), 0)
	end
	-- (And its roof, shared/Rooftops: every set piece and the parapet stand on it.)
	if plan[#plan].kind == "roof" then
		room(`roof of lobby tower {i}`, (Floors.room(plan[#plan])), 0)
	end
end
-- Players' homes: a storey of each tier (shell, halls, every flat furnished as shown), and every
-- piece of furniture on its own.
local towers = HomeTowers.list(Metro, Downtown, Landscape)
-- (Penthouses: the first, the deepest and the shallowest, and one turned across its tower, since
-- their rooms come and go with the floor's size.)
local storeys = {}
for _, tier in { "loft", "apartment" } do
	table.insert(storeys, { tier, HomeTowers.storey(HomeTowers.flats(towers, tier)[1].f) })
end
do
	local deep, shallow, turned
	for _, e in HomeTowers.flats(towers, "penthouse") do
		local st = HomeTowers.storey(e.f)
		if not deep or st.T > deep.T then deep = st end
		if not shallow or st.T < shallow.T then shallow = st end
		if not turned and math.abs(math.sin(st.turn)) > 0.5 and st.T > 120 then turned = st end
	end
	table.insert(storeys, { "penthouse", HomeTowers.storey(HomeTowers.flats(towers, "penthouse")[1].f) })
	table.insert(storeys, { "penthouse deep", deep })
	table.insert(storeys, { "penthouse shallow", shallow })
	if turned then table.insert(storeys, { "penthouse turned", turned }) end
end
for _, e in storeys do
	local tier, st = e[1], e[2]
	local pieces = {}
	for _, list in { HomeRooms.shell(st, "#cfd8dc"), HomeRooms.inside(st) } do
		table.move(list, 1, #list, #pieces + 1, pieces)
	end
	if st.tier ~= "penthouse" then
		local list = HomeRooms.flat(st, st.flats[1], true)
		table.move(list, 1, #list, #pieces + 1, pieces)
	end
	room(`{tier} home storey`, pieces, 0)
end
for _, it in Homes.ITEMS do
	local out = {}
	HomeFurniture.draw(HomeRooms.kit(out, 0, 0, 0, 1), it, "#e53935")
	room(`home furniture {it.id}`, out, 0)
end
for _, k in FarmProps.GALLERY do
	if k ~= "bird" then
		room(`farm {k}`, FarmProps.gallery(k, season), FarmProps.SINK)
	end
end
for _, k in { "farm", "orchard", "windmill", "dairy", "vineyard", "ranch" } do
	room(`{k} farmstead`, FarmProps.pieces(k, 3, season), FarmProps.SINK)
end

local rings = {}
for _, t in towers do
	local x, y, z, yaw = HomeTowers.ringAt(t)
	local tries = {}
	for a = -12, 12, 2 do
		local tx, _, tz = HomeTowers.ringAt(t, a)
		table.insert(tries, { a = a, x = tx, z = tz })
	end
	table.insert(rings, { key = t.key, x = x, y = y, z = z, yaw = yaw, r = HomeTowers.RING_R, tries = tries })
end

-- The businesses' FOR LEASE hoops (client/Business, shared/BizSpots): each cafe's by its door, each
-- cart pitch's hoop and the cart itself, checked as the homes' rings are.
local BizSpots = require("../../src/shared/BizSpots")
for _, s in (function()
	local all = {}
	for _, kind in { "cafe", "diner" } do
		for _, x in BizSpots.list(kind) do
			table.insert(all, x)
		end
	end
	return all
end)() do
	local tries = {}
	local half = s.shop.w / 2 - 3
	for a = -half, half, 2 do
		if math.abs(a) >= 4 then
			local tx, tz = BizSpots.out(s.x, s.z, s.yaw, a, -4.5)
			table.insert(tries, { a = a, x = tx, z = tz })
		end
	end
	table.insert(rings, { key = `{s.kind} {s.key}`, x = s.ring.x, y = s.y, z = s.ring.z, yaw = s.yaw, r = BizSpots.RING_R, tries = tries })
end
-- Market St Supply's props on its sidewalk (client/Business buildDepot: BizSpots.DEPOT_PROPS there).
-- (And Seaport Supply's, Auto Row's parts depot.)
for _, dd in BizSpots.depots() do
	local d = dd.stop
	-- (BizSpots.DEPOT_PROPS_PARTS: Seaport Supply's board by the kerb's middle.)
	local props = { pallet = { 7.5, 0.6, 2.3 }, stack = { 11, 0.4, 2.2 }, board = { if dd.sort == "parts" then 1 else -7.5, 1.2, 3.4 } }
	if dd.sort == "food" then
		-- (The TOP BUSINESS board beside Market St's supply board: BizSpots.DEPOT_PROPS.top.)
		props.top = { -16, 3, 4.2 }
	end
	for name, p in props do
		local c, sn = math.cos(d.yaw), math.sin(d.yaw)
		local x = d.x + p[1] * c + p[2] * sn
		local z = d.z - p[1] * sn + p[2] * c
		table.insert(rings, { key = `{dd.sort} depot {name}`, x = x, y = d.y, z = z, yaw = d.yaw, r = p[3], tries = {} })
	end
end
for _, s in BizSpots.list("cart") do
	local y = Metro.Y + 1.5
	table.insert(rings, { key = `cart hoop {s.key}`, x = s.ring.x, y = y, z = s.ring.z, yaw = s.yaw, r = BizSpots.RING_R, tries = {} })
	table.insert(rings, { key = `cart {s.key}`, x = s.x, y = y, z = s.z, yaw = s.yaw, r = 3.2, tries = {} })
end

-- The blue signs to the Mango Key ferry (shared/Signposts.ferry): the post's foot and the panel.
local ferrySigns = {}
do
	local Signposts = require("../../src/shared/Signposts")
	for i, s in Signposts.ferry() do
		local px, pz, mx, mz = Signposts.frame(s)
		table.insert(ferrySigns, { i = i, y = s.y, px = px, pz = pz, mx = mx, mz = mz, yaw = math.atan2(s.dx, s.dz), low = Signposts.CLEAR, w = Signposts.WIDTH, h = Signposts.ROW + 2.4 })
	end
end

print(enc({
	rooms = rooms,
	ferrySigns = ferrySigns,
	homeRings = rings,
	season = season,
	metro = Metro.spots(season),
	downtown = Downtown.spots(Landscape, season),
	metroFixed = Metro.fixed(season),
	edgeFixed = MetroEdge.fixed(season),
	streetFixed = SuburbStreets.fixed(MetroEdge, season),
	metroProps = Metro.props(),
	downtownProps = Downtown.props(Landscape),
	towers = Metro.towers(false),
}))
