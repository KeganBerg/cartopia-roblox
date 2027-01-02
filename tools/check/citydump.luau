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
	-- (What hangs on a wall has its wall here.)
	if it.wall then
		HomeRooms.kit(out, 0, 0, 0, 1):box("Wall", 0, 0, it.d / 2 + 0.25, it.w + 2, 10, 0.5, "#cfd8dc", "SmoothPlastic")
	end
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

-- The windows client/Facades builds up close, on a spread of whole buildings: every row building over
-- a low street's shops (they stand wall to wall, so their windows meet) and Highvale's towers, each
-- with its spot's other pieces round it: { name, pieces, ground }.
local Facades = require("../../src/shared/Facades")
local PLAN = { { 0, -1 }, { 0, 1 }, { -1, 0 }, { 1, 0 } } -- (client/Facades' SIDES: front, back, left, right)
local GLAZED_TO = 130 -- (a tower's windows this far up: they repeat from there)
local function glazed(name: string, pieces: { any }): any
	local out, boxes = table.clone(pieces), {}
	for _, p in pieces do
		if p.win then
			table.insert(boxes, { p = p, x = p.u, z = p.v, y0 = p.y - p.h / 2, y1 = p.y + p.h / 2, w = p.w, d = p.d, yaw = 0, seed = p.seed })
		end
	end
	for _, b in boxes do
		local others = {}
		for _, o in boxes do
			if o ~= b then
				table.insert(others, o)
			end
		end
		local style = Facades.style(b.p.seed, b.p.c)
		for k, n in PLAN do
			local side = n[1] ~= 0
			local across, half = if side then b.d else b.w, if side then b.w / 2 else b.d / 2
			-- (x across the face is up x out, as in the client's frame.)
			local ax, az = n[2], -n[1]
			local fx, fz = b.x + n[1] * half, b.z + n[2] * half
			local f = Facades.face(across, b.p.h, b.p.c, b.p.seed * 4 + k, style)
			Facades.ends(f, { x = fx, y = b.y0, z = fz, ax = ax, az = az }, others, b.p.blind)
			local nci, ncj = Facades.chunks(f)
			for ci = 0, nci - 1 do
				for cj = 0, ncj - 1 do
					-- (A chunk inside another building isn't built, as in the client.)
					local x0, x1, y0, y1 = Facades.rect(f, ci, cj)
					if y0 > GLAZED_TO then
						continue
					end
					local foot = math.max(y0, (f.first or 0) * f.cv)
					local hid = true
					for m = x0 + f.cu / 8, x1, f.cu * 3 / 8 do
						for _, at in if foot < y1 then { (foot + y1) / 2 } else {} do
							local y = b.y0 + at
							local px, pz = fx + ax * m + n[1] * 2.5, fz + az * m + n[2] * 2.5
							local within = false
							for _, o in others do
								within = within or (math.abs(px - o.x) < o.w / 2 and math.abs(pz - o.z) < o.d / 2 and y > o.y0 and y < o.y1)
							end
							hid = hid and within
						end
					end
					if hid then
						continue
					end
					for _, q in Facades.chunk(f, ci, cj) do
						table.insert(out, { n = "Win" .. q.n, s = "Block", u = fx + ax * q.x + n[1] * q.z, y = b.y0 + q.y - Facades.DROP[k], v = fz + az * q.x + n[2] * q.z, w = if side then q.d else q.w, h = q.h, d = if side then q.w else q.d, c = q.c, m = q.m, t = q.t, lod = "near" })
					end
				end
			end
		end
	end
	return { name = name, pieces = out, ground = 0 }
end
local glazing = {}
local function glaze(town: string, spots: { any }, step: number, towers: { any }?)
	local byPlace, order = {}, {}
	for _, sp in spots do
		local key = `{math.floor(sp.x)},{math.floor(sp.z)}`
		local g = byPlace[key]
		if not g then
			g = { pieces = {}, win = false, at = sp }
			byPlace[key] = g
			table.insert(order, g)
		end
		for _, p in sp.pieces or {} do
			table.insert(g.pieces, p)
			g.win = g.win or p.win == true
		end
	end
	-- (And client/Horizon's towers, each with the lot it stands on.)
	for _, r in towers or {} do
		local best, near = nil, math.huge
		for _, g in order do
			local far = (g.at.x - r[1]) ^ 2 + (g.at.z - r[3]) ^ 2
			if far < near then
				best, near = g, far
			end
		end
		if best and r[4] >= 12 and r[6] >= 12 then
			local c, s = math.cos(r[7]), math.sin(r[7])
			local dx, dz = r[1] - best.at.x, r[3] - best.at.z
			table.insert(best.pieces, { n = "Tower", s = "Block", u = dx * c - dz * s, y = r[2] - best.at.y + 0.6, v = dx * s + dz * c, w = r[4], h = r[5], d = r[6], c = r[8], lod = "both", win = true, seed = r[9] })
			best.win = true
		end
	end
	local k = 0
	for _, g in order do
		if g.win then
			k += 1
			if k % step == 1 then
				table.insert(glazing, glazed(`{town} windows {k}`, g.pieces))
			end
		end
	end
end
local metroSpots, downtownSpots = Metro.spots(season), Downtown.spots(Landscape, season)
glaze("Velora", metroSpots, 14, Metro.towers(true))
glaze("Highvale", downtownSpots, 8)

print(enc({
	rooms = rooms,
	glazing = glazing,
	ferrySigns = ferrySigns,
	homeRings = rings,
	season = season,
	metro = metroSpots,
	downtown = downtownSpots,
	metroFixed = Metro.fixed(season),
	edgeFixed = MetroEdge.fixed(season),
	streetFixed = SuburbStreets.fixed(MetroEdge, season),
	metroProps = Metro.props(),
	downtownProps = Downtown.props(Landscape),
	towers = Metro.towers(false),
}))
