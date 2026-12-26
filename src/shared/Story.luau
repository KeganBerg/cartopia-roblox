--!strict
-- Story missions, "Meridian Nights" (Kegan's approved plan, 2026-12-24: "Build it as shown").
--
-- You roll into Meridian with a starter car. A street crew, the Chrome Kings, run the city's roads
-- and are squeezing out everyone you meet. Chapter by chapter you make friends, find out what their
-- boss is up to and beat him in a midnight race to become King of Meridian.
--
-- Each mission is a quest like a Side Quest (shared/SideQuests: the server moves it on and pays it,
-- 600 coins + 200 a level), with:
--   story = { ch, m }       its chapter and its place in it (missions open one after another)
--   talk = { start, finish } what the cast say as it starts and as it ends, a line at a time, on
--                           client/Popups/Story's talk card (a face, a name, one short line)
--   giver.drawn             the cast are drawn by client/Story (a gold star over whoever has the next
--                           mission), not by shared/QuestProps
-- The last mission of each chapter carries the chapter's prize (Kegan's numbers): its pay plus
-- the chapter's coins, gems and item, on the chapter card.
--
-- Plain arithmetic: shared/SideQuests, the server, the client and the tests share it.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Metro = shared("Metro")
local Harbour = shared("Harbour")
local CityQuests = shared("CityQuests")
local CityRoute = shared("CityRoute")
local StoryRace = shared("StoryRace")
local Chase = shared("Chase")
local CityStreets = shared("CityStreets")
local Phantom = shared("Phantom")
local Sewer = shared("Sewer")
local Baked = shared("Baked")

local Story = {}

Story.NAME = "Meridian Nights"
Story.STAR = "#ffd23f" -- the star over the cast, the story's cards
Story.KINGS = "#8e44ff" -- the Chrome Kings' purple

-- ---- The cast ----------------------------------------------------------------------------------
-- Who's who: their name on the talk card, the colour behind their face, and how they look (the
-- Side Quests' townsfolk: client/QuestFolk). Sal, Mei, Gus and Captain Reyes are the townsfolk
-- players already know (their quests' looks in shared/SideQuests.LOOKS).
export type Cast = { name: string, colour: string, look: string }
Story.CAST = {
	maya = { name = "Maya Cruz", colour = "#ff6a13", look = "maya" },
	jett = { name = "Jett", colour = "#8e44ff", look = "jett" },
	steele = { name = "Victor Steele", colour = "#3a3f4a", look = "steele" },
	sal = { name = "Sal the Cabbie", colour = "#fdd835", look = "fares" },
	mei = { name = "Auntie Mei", colour = "#c62828", look = "dumplings" },
	reyes = { name = "Captain Reyes", colour = "#b71c1c", look = "cats" },
	gus = { name = "Gus", colour = "#8fbf6a", look = "gus" },
	rook = { name = "Rook", colour = "#b78bff", look = "rook" },
	vix = { name = "Vix", colour = "#f06cff", look = "vix" },
} :: { [string]: Cast }

-- Their looks (shared/SideQuests merges these into LOOKS for client/QuestFolk).
Story.LOOKS = {
	-- Maya: a young mechanic in orange overalls, a bandana, a spanner in hand.
	maya = { skin = "#c68642", shirt = "#ff6a13", pants = "#ff6a13", top = "jacket", coat = "#e65100", hair = "ponytail", hairColour = "#2b1d17", hat = "beanie", hatColour = "#1c2733", hold = "clipboard", pose = "wave" },
	-- Jett: the Chrome Kings' cocky rookie, purple jacket, shades, slicked hair.
	jett = { skin = "#f1c27d", shirt = "#212121", pants = "#1c1c24", top = "jacket", coat = "#8e44ff", hair = "short", hairColour = "#1b1b22", glasses = true, pose = "hold" },
	-- Rook: a Kings street racer, a purple racing jacket over black, a backwards cap.
	rook = { skin = "#8d5524", shirt = "#111114", pants = "#1c1c24", top = "jacket", coat = "#5b2a86", hair = "cap", hairColour = "#0f0f12", hatColour = "#2a1238", pose = "hold" },
	-- Vix: the Kings' track ace, a plum race suit, a high ponytail, shades.
	vix = { skin = "#f1c27d", shirt = "#7b1fa2", pants = "#4a148c", top = "jacket", coat = "#7b1fa2", hair = "ponytail", hairColour = "#c2185b", glasses = true, pose = "hold" },
	-- Victor Steele: the Kings' boss, a charcoal suit and silver hair.
	steele = { skin = "#e0ac69", shirt = "#cfd8dc", pants = "#263238", top = "jacket", coat = "#2b2f38", hair = "short", hairColour = "#cfd8dc", glasses = true, beard = "#9e9e9e", pose = "hold" },
	-- Gus: the old sewer keeper (shared/Sewer's lore), green work coat, flat cap, a long grey beard,
	-- his maps of the tunnels in hand.
	-- The Grand Rivoli Hotel's three caught in the smoke (Chapter 4): a guest in a white robe, the
	-- bellhop in his red jacket and a chef in whites.
	guest1 = { skin = "#f1c27d", shirt = "#f4f4f4", pants = "#e8e8e8", top = "jacket", coat = "#f4f4f4", hair = "bun", hairColour = "#6d4c41", pose = "wave" },
	guest2 = { skin = "#8d5524", shirt = "#c62828", pants = "#1c1c24", top = "jacket", coat = "#b71c1c", hair = "short", hairColour = "#1b1b1b", hat = "flat", hatColour = "#b71c1c", pose = "wave" },
	guest3 = { skin = "#e0ac69", shirt = "#fafafa", pants = "#37474f", top = "jacket", coat = "#fafafa", hair = "short", hairColour = "#3e2723", hat = "top", hatColour = "#fafafa", pose = "wave" },
	gus = { skin = "#d9a66b", shirt = "#8d9a6a", pants = "#3e4a3a", top = "jacket", coat = "#5d7b4f", hair = "short", hairColour = "#bdbdbd", hat = "flat", hatColour = "#3e4a3a", beard = "#cfcfcf", hold = "map", pose = "wave" },
}

-- ---- The chapters ------------------------------------------------------------------------------
-- Their names and prizes (Kegan's, 2026-12-24). paint: a colour only the story gives (Story.PAINTS).
export type Chapter = { n: number, name: string, prize: { coins: number, gems: number, paint: string?, title: string?, aura: string?, car: string? } }
Story.CHAPTERS = {
	{ n = 1, name = "New in Town", prize = { coins = 25000, gems = 250, paint = "cruzorange" } },
	{ n = 2, name = "Friends in Low Places", prize = { coins = 50000, gems = 500, title = "Street Name" } },
	{ n = 3, name = "Under the City", prize = { coins = 100000, gems = 1000, aura = "sewerglow" } },
	{ n = 4, name = "The Big Fire", prize = { coins = 150000, gems = 1500, title = "Hero of Meridian" } },
	{ n = 5, name = "King of Meridian", prize = { coins = 500000, gems = 5000, car = "kingsway", aura = "kingscrown", title = "King of Meridian" } },
} :: { Chapter }

-- The prize cars' names, for the cards (the converted catalogue has them too, once published).
Story.CAR_NAMES = { kingsway = "Kingsway GT" }

-- The story's own paints: a colour for any car, open once its chapter's done (client/PaintShop,
-- server "storyPaint").
-- (After Dark's Midnight Chrome is here too, open at its Street Rep rank: shared/AfterDark.RANKS;
-- finish: the finish it's given in as a prize.)
export type Paint = { id: string, name: string, color: string, chapter: number?, rank: number?, finish: string? }
Story.PAINTS = {
	{ id = "cruzorange", name = "Cruz Orange", color = "#ff6a13", chapter = 1 },
	{ id = "midnightchrome", name = "Midnight Chrome", color = "#1f2a5c", rank = 3, finish = "chrome" },
} :: { Paint }
-- Whether a paint's open: its chapter done (progress: quest id -> step), or its After Dark rank
-- reached (rank: the player's ranks paid, server/AfterDark).
function Story.paintOpen(p: Paint, progress: { [string]: number }, rank: number?): boolean
	if p.chapter then
		return Story.chapterDone(p.chapter, progress)
	end
	return (rank or 0) >= (p.rank or math.huge)
end
function Story.paintById(id: string): Paint?
	for _, p in Story.PAINTS do
		if p.id == id then
			return p
		end
	end
	return nil
end

-- ---- Places ------------------------------------------------------------------------------------

export type Stand = { x: number, y: number, z: number, yaw: number, u: number, v: number, name: string? }

-- A stand in the harbour block's frame (shared/Harbour: u, v from its middle), facing `face`
-- (a turn in the city's frame from +v: -pi/2 faces -u).
local function harbour(u: number, v: number, face: number): Stand
	return CityQuests.harbourStand(u, v, face)
end

-- A stand on the street at city (u, v) (the road's top), facing along (du, dv).
local function street(u: number, v: number, du: number, dv: number, name: string?): Stand
	local x, z = Metro.toWorld(u, v)
	local wx, wz = Metro.toWorld(u + du, v + dv)
	return { x = x, y = Metro.Y, z = z, yaw = math.atan2(wx - x, wz - z), u = u, v = v, name = name }
end

-- Maya's garage, Cruz Customs (shared/Harbour.CRUZ): she stands on the apron by the open bay,
-- facing Laurel Ave.
local C = Harbour.CRUZ
local mayaCache: Stand? = nil
function Story.maya(): Stand
	if not mayaCache then
		mayaCache = harbour(C.u - C.w / 2 - 3.5, C.v + C.bay + C.door / 2 + 2.2, -math.pi / 2)
	end
	return mayaCache :: Stand
end
-- The open bay's middle, inside (where a car pulls in).
function Story.bay(): Stand
	return harbour(C.u - 2, C.v + C.bay, -math.pi / 2)
end

-- Every business Meridian's quests can send you to, picked by kind and street distance
-- (shared/CityQuests.pick); a stop at its kerb.
local function shopStop(from: Stand, kind: string, district: string?, want: number, used: { [string]: boolean }): Stand
	local b = CityQuests.pick(from, kind, district, want, used)
	local s = CityQuests.atShop(b, CityQuests.STOP, 0)
	return s
end

-- ---- Chapter 1: New in Town --------------------------------------------------------------------

export type Talk = { who: string, line: string }

local ch1: any = nil
function Story.chapter1(): any
	if ch1 then
		return ch1
	end
	local maya = Story.maya()
	local U, V = Metro.U_LINES, Metro.V_LINES
	-- 1. The tour: the ferry dock, the Raceway's wall on Mill St, Park Street's start arch.
	local ferry = harbour(Harbour.ARRIVE.u, Harbour.ARRIVE.v, 0)
	local raceway = street((U[10] + U[13]) / 2, V[2], -1, 0, "the Raceway")
	local arch = street(Metro.RACE.u0 + 140, Metro.RACE.v, 1, 0, "Park Street")
	-- 2. The parts: three shops a courier left them at, each before it shuts.
	local used: { [string]: boolean } = {}
	local parts = {
		shopStop(maya, "fish", "seaport", 700, used),
		nil :: any,
		nil :: any,
	}
	parts[2] = shopStop(parts[1], "books", nil, 900, used)
	parts[3] = shopStop(parts[2], "tea", nil, 900, used)
	-- 3. The tail: a car park across town to duck into.
	local hide: Stand? = nil
	do
		local best, bd = nil, math.huge
		for _, p in CityRoute.places() do
			if p.kind == "garage" then
				local d = math.abs(math.abs(p.u - maya.u) + math.abs(p.v - maya.v) - 3000)
				if d < bd then
					best, bd = p, d
				end
			end
		end
		assert(best, "no car park in Meridian")
		local x, z = Metro.toWorld(best.u, best.v)
		hide = { x = x, y = Metro.Y, z = z, yaw = 0, u = best.u, v = best.v, name = best.name }
	end
	-- 4. Jett's race (shared/StoryRace "jett1"): he waits on the sidewalk by the start box.
	local race = StoryRace.byId.jett1
	ch1 = { maya = maya, ferry = ferry, raceway = raceway, arch = arch, parts = parts, hide = hide :: Stand, jett = race.giver, race = race }
	return ch1
end

-- ---- Chapter 2: Friends in Low Places ----------------------------------------------------------

-- A stand at the kerb of the street nearest city (u, v), on the side toward (u, v): `out` studs
-- from the street's middle, facing along the street.
local function kerbSide(u: number, v: number, out: number): Stand
	local d = CityStreets.MERIDIAN
	local x, z = Metro.toWorld(u, v)
	local lx, lz = CityStreets.toLocal(d, x, z)
	local bx, bdx = d.xs[1], math.huge
	for _, l in d.xs do
		if math.abs(l - lx) < bdx then
			bx, bdx = l, math.abs(l - lx)
		end
	end
	local bz, bdz = d.zs[1], math.huge
	for _, l in d.zs do
		if math.abs(l - lz) < bdz then
			bz, bdz = l, math.abs(l - lz)
		end
	end
	local kx, kz, fx, fz
	if bdx <= bdz then
		kx, kz = bx + (if lx >= bx then 1 else -1) * out, lz
		fx, fz = 0, 1
	else
		kx, kz = lx, bz + (if lz >= bz then 1 else -1) * out
		fx, fz = 1, 0
	end
	local wx, wz = CityStreets.toWorld(d, kx, kz)
	local ax, az = CityStreets.toWorld(d, kx + fx, kz + fz)
	local su, sv = Metro.toCity(wx, wz)
	return { x = wx, y = Metro.Y, z = wz, yaw = math.atan2(ax - wx, az - wz), u = su, v = sv }
end
Story.kerbSide = kerbSide

-- The Chrome Kings' roadblocks on a fare from a to b: on the shortest way along the streets (as
-- the GPS routes it, shared/Chase in Meridian's frame), the stretch of street half way along is
-- shut; then half way along the way round it, another. Returns the stretches (shared/Chase.stretch
-- keys, with each one's middle in the world and the way along it) and the way round's length in
-- studs (and the shortest way's, unblocked).
export type Block = { key: string, x: number, z: number, dx: number, dz: number, half: number }
function Story.roadblocks(a: Stand, b: Stand, n: number): ({ Block }, number, number)
	local d = CityStreets.MERIDIAN
	local ax, az = CityStreets.toLocal(d, a.x, a.z)
	local bx, bz = CityStreets.toLocal(d, b.x, b.z)
	local function len(pts: { { number } }): number
		local l = 0
		for k = 2, #pts do
			l += math.abs(pts[k][1] - pts[k - 1][1]) + math.abs(pts[k][2] - pts[k - 1][2])
		end
		return l
	end
	local saved = d.blocked
	local set: { [string]: boolean } = {}
	d.blocked = set
	local out: { Block } = {}
	local first = Chase.route(d, ax, az, bx, bz)
	local direct = len(first)
	local last = direct
	for _ = 1, n do
		local pts = Chase.route(d, ax, az, bx, bz)
		-- (The crossings it drives through: every point but the street spot it ends on.)
		local cross = {}
		for k = 1, #pts - 1 do
			table.insert(cross, pts[k])
		end
		-- Stretches between crossings next to each other, not the first or last (where you start
		-- and stop), nearest the middle of the way.
		local cands: { any } = {}
		local total = len(pts)
		local run = 0
		for k = 2, #cross do
			local p, q = cross[k - 1], cross[k]
			local i1, j1 = Chase.crossing(d, p[1], p[2])
			local i2, j2 = Chase.crossing(d, q[1], q[2])
			local seg = math.abs(q[1] - p[1]) + math.abs(q[2] - p[2])
			-- (Walk the crossings in between: the way runs straight through some.)
			local di, dj = math.sign(i2 - i1), math.sign(j2 - j1)
			local i, j = i1, j1
			while i ~= i2 or j ~= j2 do
				local ni, nj = i + di, j + dj
				if k > 2 or i ~= i1 or j ~= j1 then
					local mx, mz = (d.xs[i] + d.xs[ni]) / 2, (d.zs[j] + d.zs[nj]) / 2
					local along = run + math.abs(mx - p[1]) + math.abs(mz - p[2])
					local far = math.abs(along - total / 2)
					local endsNear = (ni == i2 and nj == j2 and k == #cross)
					if not endsNear then
						table.insert(cands, { key = Chase.stretch(i, j, ni, nj), x = mx, z = mz, dx = ni - i, dz = nj - j, i = i, j = j, far = far })
					end
				end
				i, j = ni, nj
			end
			run += seg
		end
		-- (Nearest the middle first; the next one along if blocking it leaves no fair way round.)
		table.sort(cands, function(p, q)
			return p.far < q.far
		end)
		local best, round = nil, nil
		for _, c in cands do
			set[c.key] = true
			local r = Chase.route(d, ax, az, bx, bz)
			-- (Still a way through, and not a long way round: a roadblock to get past, not a trip
			-- across town.)
			if (#r > 1 or (math.abs(ax - bx) + math.abs(az - bz) < 1)) and len(r) <= direct * 1.5 + 200 then
				best, round = c, r
				break
			end
			set[c.key] = nil
		end
		if not best or not round then
			break
		end
		last = len(round)
		local wx, wz = CityStreets.toWorld(d, best.x, best.z)
		local wx2, wz2 = CityStreets.toWorld(d, best.x + best.dx, best.z + best.dz)
		local half = CityStreets.halfAt(d, if best.dx ~= 0 then "x" else "z", if best.dx ~= 0 then best.z else best.x, if best.dx ~= 0 then best.x else best.z)
		table.insert(out, { key = best.key, x = wx, z = wz, dx = wx2 - wx, dz = wz2 - wz, half = half })
	end
	d.blocked = saved
	return out, last, direct
end

local ch2: any = nil
function Story.chapter2(): any
	if ch2 then
		return ch2
	end
	local D = CityQuests.dumplings()
	local mei = D.mei
	local F = CityQuests.fares()
	local sal = F.sal
	-- 1. The clues: three Chinatown shops round Mei's, then her van in a car park across town.
	local used: { [string]: boolean } = { [D.shop.key or ""] = true }
	local clues = {
		shopStop(mei, "herbal", "chinatown", 520, used),
		nil :: any,
		nil :: any,
	}
	clues[2] = shopStop(clues[1], "games", "chinatown", 600, used)
	clues[3] = shopStop(clues[2], "bagels", nil, 900, used)
	local lot: Stand? = nil
	do
		local best, bd = nil, math.huge
		for _, p in CityRoute.places() do
			if p.kind == "garage" then
				local dd = math.abs(math.abs(p.u - clues[3].u) + math.abs(p.v - clues[3].v) - 900)
				if dd < bd then
					best, bd = p, dd
				end
			end
		end
		assert(best, "no car park in Meridian")
		-- (The van at the kerb outside its way in; Mei on the sidewalk by it.)
		local van = kerbSide(best.u, best.v, Metro.KERB - 3.4)
		van.name = best.name
		lot = van
	end
	local van = lot :: Stand
	-- Mei waits on the sidewalk beside her van, facing it.
	local du, dv = van.u, van.v
	local side = kerbSide(du, dv, Metro.KERB + 5)
	local meiVan: Stand = { x = side.x, y = Metro.Y + 0.4, z = side.z, yaw = math.atan2(van.x - side.x, van.z - side.z), u = side.u, v = side.v }
	-- (Along the kerb past the van's back doors, where she's seen from the road too.)
	do
		local fx, fz = math.sin(van.yaw), math.cos(van.yaw)
		meiVan.x -= fx * 17
		meiVan.z -= fz * 17
		meiVan.u, meiVan.v = Metro.toCity(meiVan.x, meiVan.z)
		meiVan.yaw = math.atan2(van.x - meiVan.x, van.z - meiVan.z)
	end
	-- 2. The tow: back to Mei's shop door.
	local home = D.shop
	-- 3. Sal's fares round the Kings' roadblocks.
	local fused: { [string]: boolean } = {}
	local fares = {}
	local from = F.rank
	for k, f in { { "bank", "financial", 1300 }, { "gallery", "downtown", 1200 }, { "sushi", "market", 1300 } } do
		local st = shopStop(from, f[1], f[2], f[3], fused)
		local blocks, round, direct = Story.roadblocks(from, st, 2)
		-- (The way round, at the starter car's pace on the streets: shared/CityQuests.driveTime.)
		local time = math.ceil((14 + round / 34 + 6) / 5) * 5
		table.insert(fares, { stop = st, blocks = blocks, time = time, round = round, direct = direct, who = ({ "a banker", "an artist", "a chef" })[k] })
		from = st
	end
	-- 4. Jett's drift duel (shared/StoryRace "jett2").
	local duel = StoryRace.byId.jett2
	ch2 = { mei = mei, shop = home, clues = clues, van = van, meiVan = meiVan, sal = sal, rank = F.rank, fares = fares, jett = duel.giver, duel = duel }
	return ch2
end

-- ---- Chapter 3: Under the City -----------------------------------------------------------------

-- The Kings' truck: from the street by Cruz Customs to the street by Meridian Square's drain
-- (shared/Sewer.GRATE), along the streets at a steady truck's pace. Its line (as the GPS's:
-- shared/CityRoute), s and t along it (shared/Phantom), and its time.
Story.TRUCK = { car = "trail", color = "#5a2a8f", pace = 22, slack = 1.45, ahead = 25 }

-- The cars the story drives down the streets on a step's clock (the step's `driver`): the Kings'
-- truck to follow (Chapter 3), Captain Reyes's fire truck to beat to the fire and the Kings'
-- getaway car to chase (Chapter 4). kings: a Kings car (their purple glow under it).
Story.DRIVERS = {
	truck = { car = Story.TRUCK.car, color = Story.TRUCK.color, pace = Story.TRUCK.pace, slack = Story.TRUCK.slack, kings = true },
	fire = { car = "fireline", color = "#d32f2f", pace = 26, slack = 1.3, kings = false },
	getaway = { car = "kitsune", color = Story.KINGS, pace = 34, slack = 1.3, kings = true },
}

-- A route along the streets from stand a to stand b (as the GPS drives it: shared/CityRoute),
-- driven at a driver's pace: its line, s and t along it (shared/Phantom), its time and its stop.
local function route(a: Stand, b: Stand, d: any, name: string): any
	local s0 = CityRoute.snap(a.u, a.v)
	assert(s0, `no street by {name}'s start`)
	local s1 = CityRoute.snap(b.u, b.v)
	assert(s1, `no street by {name}'s end`)
	local corners = CityRoute.find(s0.u, s0.v, nil, nil, { stop = s1 } :: any)
	assert(corners, `no way for {name}`)
	local lane = CityRoute.lane(corners)
	local line: { { number } } = {}
	for _, p in lane do
		table.insert(line, { p[1], p[3], p[2] })
	end
	local path = Phantom.dense(line, 4)
	local sAt, tAt, time = Phantom.profile(path, d.pace)
	for i = 1, #tAt do
		tAt[i] *= d.slack
	end
	time *= d.slack
	local last = path[#path]
	local ex, ez = last[1], last[2]
	local eu, ev = Metro.toCity(ex, ez)
	return { path = path, s = sAt, t = tAt, time = time, stop = { x = ex, y = Metro.Y, z = ez, yaw = 0, u = eu, v = ev, name = name } :: Stand }
end

-- The Kings' truck: from the street by Cruz Customs to the street by Meridian Square's drain
-- (shared/Sewer.GRATE), along the streets at a steady truck's pace.
local truckCache: any = nil
function Story.truck(): any
	if truckCache then
		return truckCache
	end
	local maya = Story.maya()
	local gu, gv = Sewer.GRATE_U, Sewer.GRATE_V
	local gx, gz = Metro.toWorld(gu, gv)
	truckCache = route(maya, { x = gx, y = Metro.Y, z = gz, yaw = 0, u = gu, v = gv }, Story.DRIVERS.truck, "the Kings' truck")
	return truckCache
end

-- A driver's route (Story.DRIVERS' key).
local driveCache: { [string]: any } = {}
local chapter4: () -> any
function Story.drive(key: string): any
	if key == "truck" then
		return Story.truck()
	end
	if not driveCache[key] then
		local c4 = chapter4()
		driveCache[key] = if key == "fire" then c4.fireRoute else c4.getawayRoute
	end
	return driveCache[key]
end

-- Where a driver is t seconds after it pulls away (x, y, z, and the way it faces).
function Story.driverAt(key: string, t: number): (number, number, number, number, number)
	local tr = Story.drive(key)
	local n = #tr.path
	local i = 1
	if t >= tr.time then
		i = n - 1
	elseif t > 0 then
		local lo, hi = 1, n
		while hi - lo > 1 do
			local mid = (lo + hi) // 2
			if tr.t[mid] <= t then
				lo = mid
			else
				hi = mid
			end
		end
		i = lo
	end
	local a, b = tr.path[i], tr.path[math.min(n, i + 1)]
	local f = 0
	if t >= tr.time then
		f = 1
	elseif t > 0 and tr.t[i + 1] and tr.t[i + 1] > tr.t[i] then
		f = (t - tr.t[i]) / (tr.t[i + 1] - tr.t[i])
	end
	local dx, dz = b[1] - a[1], b[2] - a[2]
	local l = math.max(1e-6, math.sqrt(dx * dx + dz * dz))
	return a[1] + dx * f, a[3] + (b[3] - a[3]) * f, a[2] + dz * f, dx / l, dz / l
end

function Story.truckAt(t: number): (number, number, number, number, number)
	return Story.driverAt("truck", t)
end

-- A spot in the sewer maze's cell (i, j) (shared/Sewer), on the walkway clear of the water
-- channels (they run from the cell's middle out through its openings): in a corner of the cell,
-- one with walls on both sides if it has one. Faces the cell's middle.
local function sewerSpot(i: number, j: number, w: number?): Stand
	local u, v = Sewer.cellCity(i, j)
	local off = w or (Sewer.CHANNEL + 2.4)
	-- (Grid +i is city -u, +j is city -v.)
	-- (Litter, puddles and bottles on the walkway: a corner clear of them, so nobody stands in a can.)
	local small = {}
	for _, p in Sewer.cell(i, j) do
		if math.max(p.w or 0, p.h or 0, p.d or 0) <= 3 and (p.y or 0) < Sewer.FLOOR + 4 then
			table.insert(small, p)
		end
	end
	local best, bestScore = { 1, 1 }, -math.huge
	for _, q in { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
		local score = 0
		if not Sewer.isOpen(i, j, -q[1], 0) then
			score += 1
		end
		if not Sewer.isOpen(i, j, 0, -q[2]) then
			score += 1
		end
		local x, z = Metro.toWorld(u + q[1] * off, v + q[2] * off)
		for _, p in small do
			if (p.x - x) ^ 2 + (p.z - z) ^ 2 < 3.2 ^ 2 then
				score -= 10
			end
		end
		if score > bestScore then
			best, bestScore = q, score
		end
	end
	local su, sv = u + best[1] * off, v + best[2] * off
	local x, z = Metro.toWorld(su, sv)
	local mx, mz = Metro.toWorld(u, v)
	return { x = x, y = Sewer.FLOOR, z = z, yaw = math.atan2(mx - x, mz - z), u = su, v = sv }
end

-- Steps from cell to cell through the maze (shared/Sewer: its open walls), from (i, j).
local function mazeDist(i0: number, j0: number): { [string]: number }
	local dist = { [`{i0},{j0}`] = 0 }
	local queue = { { i0, j0 } }
	local head = 1
	while head <= #queue do
		local c = queue[head]
		head += 1
		for _, d in Sewer.DIRS do
			local a, b = c[1] + d[1], c[2] + d[2]
			if a >= 0 and b >= 0 and a < Sewer.N and b < Sewer.N and Sewer.isOpen(c[1], c[2], d[1], d[2]) and dist[`{a},{b}`] == nil then
				dist[`{a},{b}`] = dist[`{c[1]},{c[2]}`] + 1
				table.insert(queue, { a, b })
			end
		end
	end
	return dist
end

local ch3: any = nil
function Story.chapter3(): any
	if ch3 then
		return ch3
	end
	local maya = Story.maya()
	local tr = Story.truck()
	-- Maya waits by the drain on the square's lawn (shared/Sewer.GRATE), a step off it.
	local g = Sewer.GRATE
	local gu, gv = Metro.toCity(g.x, g.z)
	local mx, mz = Metro.toWorld(gu - 4, gv - 4)
	local mayaDrain: Stand = { x = mx, y = Sewer.LAWN_Y, z = mz, yaw = math.atan2(g.x - mx, g.z - mz), u = gu - 4, v = gv - 4 }
	-- The maze: cells nobody else uses (the valves, the ladders out, Gus's log pages, the way in,
	-- the sealed arch, the vent), its dead ends.
	local maze = Sewer.maze()
	local taken: { [string]: boolean } = { ["0,0"] = true, [`{Sewer.SEALED[1]},{Sewer.SEALED[2]}`] = true, [`{Sewer.VENT[1]},{Sewer.VENT[2]}`] = true, ["5,3"] = true }
	for _, list in { maze.valves, maze.ladders } do
		for _, c in list do
			taken[`{c[1]},{c[2]}`] = true
		end
	end
	for _, p in Sewer.logPages() do
		local i, j = Sewer.toCell(p.x, p.z)
		taken[`{math.floor(i + 0.5)},{math.floor(j + 0.5)}`] = true
	end
	local fromIn = mazeDist(0, 0)
	-- (Not in or next to the heart's lift room, nor next to what's taken.)
	local function free(i: number, j: number): boolean
		if math.abs(i - Sewer.MID_I) <= 1 and math.abs(j - Sewer.MID_J) <= 1 then
			return false
		end
		for di = -1, 1 do
			for dj = -1, 1 do
				if math.abs(di) + math.abs(dj) <= 1 and taken[`{i + di},{j + dj}`] then
					return false
				end
			end
		end
		return true
	end
	local cells = {}
	for i = 0, Sewer.N - 1 do
		for j = 0, Sewer.N - 1 do
			local key = `{i},{j}`
			if fromIn[key] and free(i, j) then
				table.insert(cells, { i, j, fromIn[key] })
			end
		end
	end
	table.sort(cells, function(a, b)
		if a[3] ~= b[3] then
			return a[3] < b[3]
		end
		return a[1] * 100 + a[2] < b[1] * 100 + b[2]
	end)
	-- Gus: the free cell nearest five cells in from the way in (a dead end if one's as near).
	local gusCell, bd = cells[1], math.huge
	for _, e in cells do
		local open = 0
		for _, d in Sewer.DIRS do
			if Sewer.isOpen(e[1], e[2], d[1], d[2]) then
				open += 1
			end
		end
		local score = math.abs(e[3] - 5) + (if open == 1 then 0 else 0.5)
		if score < bd then
			gusCell, bd = e, score
		end
	end
	assert(gusCell, "no cell for Gus")
	local gus = sewerSpot(gusCell[1], gusCell[2])
	-- The ledger's pages: the farthest free cells from Gus, in three different quarters of the maze.
	local fromGus = mazeDist(gusCell[1], gusCell[2])
	table.sort(cells, function(a, b)
		local da, db = fromGus[`{a[1]},{a[2]}`] or 0, fromGus[`{b[1]},{b[2]}`] or 0
		if da ~= db then
			return da > db
		end
		return a[1] * 100 + a[2] < b[1] * 100 + b[2]
	end)
	local pages, quarters = {}, {}
	local function take(e: { number })
		table.insert(pages, { i = e[1], j = e[2], at = sewerSpot(e[1], e[2]), far = fromGus[`{e[1]},{e[2]}`] })
	end
	for _, e in cells do
		local q = (if e[1] < 5 then 0 else 1) + (if e[2] < 5 then 0 else 2)
		if not quarters[q] and e ~= gusCell and #pages < 3 then
			quarters[q] = true
			take(e)
		end
	end
	assert(#pages == 3, "not three cells for the ledger")
	-- Nearest first from Gus, so the hunt goes out and round.
	table.sort(pages, function(a, b)
		return a.far < b.far
	end)
	-- The way out from Gus when the Kings open the floodgates: the ladder out nearest him through
	-- the maze, run before the water rises (shared/Sewer.exits).
	local exit, ed = nil, math.huge
	for _, e in Sewer.exits() do
		local dd = fromGus[`{e.i},{e.j}`]
		if dd and dd < ed then
			exit, ed = e, dd
		end
	end
	assert(exit, "no ladder out")
	-- (Running at a jog through the maze's turns: about 11 studs a second, cell to cell.)
	local floodTime = math.ceil((10 + ed * Sewer.CELL / 11) / 5) * 5
	local out: Stand = { x = exit.x, y = exit.y, z = exit.z, yaw = exit.ry, u = 0, v = 0, name = "the ladder out" }
	ch3 = { maya = maya, truck = tr, mayaDrain = mayaDrain, grate = g, arrive = Sewer.ARRIVE, gus = gus, gusCell = gusCell, pages = pages, exit = out, exitCell = { exit.i, exit.j }, floodTime = floodTime }
	return ch3
end

-- ---- Chapter 4: The Big Fire -------------------------------------------------------------------

-- Victor Steele's tower: the Financial district's tallest (shared/Metro.lobbies), its lobby door
-- on the street and its roof (shared/Floors' roof floor, reached by lift: client/Lifts), with a
-- spot on the roof clear of the terrace's things where Steele stands, by the lift.
local towerCache: any = nil
function Story.steeleTower(): any
	if towerCache then
		return towerCache
	end
	local Floors = shared("Floors")
	local best = nil
	for _, t in Metro.lobbies() do
		if t.unit.district == "financial" and (not best or t.top > best.top) then
			best = t
		end
	end
	assert(best, "no tower in the Financial district")
	local plan = Floors.plan(best, best.unit.seed)
	local roof = plan[#plan]
	assert(roof.kind == "roof", "Steele's tower has no roof")
	-- (In the roof's frame: u across, v in, the lift's doors facing +v. The first spot out in front
	-- of the doors with nothing standing within 3 studs.)
	-- (Anything standing up from the deck, not what's overhead like the lift's canopy.)
	local things = {}
	for _, p in Floors.room(roof) do
		local y, h = p.y or 0, p.h or 0
		if y + h / 2 > 0.3 and y - h / 2 < 7 then
			table.insert(things, p)
		end
	end
	local function clear(u: number, v: number): boolean
		for _, p in things do
			-- (Its footprint, turned if it's turned, and 2 studs round it.)
			-- (A quarter turn swaps its sides; a slant one takes its longer side both ways.)
			local sn, cs = math.abs(math.sin(p.ry or 0)), math.abs(math.cos(p.ry or 0))
			local w, d = (p.w or 0) / 2, (p.d or 0) / 2
			local hw, hd = w, d
			if sn > 0.95 then
				hw, hd = d, w
			elseif sn > 0.3 and cs > 0.3 then
				hw, hd = math.max(w, d), math.max(w, d)
			end
			hw, hd = hw + 2, hd + 2
			if math.abs(p.u - u) < hw and math.abs(p.v - v) < hd then
				return false
			end
		end
		-- (Nor in one of the tower's roof plant rooms, shared/Metro's: play-test 3 found him inside
		-- one, out of sight. 12 x 9 studs: half its diagonal and some room round.)
		local c, sn = math.cos(roof.yaw), math.sin(roof.yaw)
		local x, z = roof.x + u * c + v * sn, roof.z - u * sn + v * c
		for _, pl in best.plants or {} do
			if (x - pl[1]) ^ 2 + (z - pl[2]) ^ 2 < 11 ^ 2 then
				return false
			end
		end
		return math.abs(u) < roof.W / 2 - 5 and math.abs(v) < roof.D / 2 - 5
	end
	-- (Beside the walk out of the lift, not in its doorway: he turns to face you stepping out.)
	local su, sv = 3, 12
	local found = false
	-- (Nearest a spot beside the walk out of the lift first, then further round the roof.)
	local cands = {}
	for v = 9, 22, 1 do
		for u = -18, 18, 1.5 do
			table.insert(cands, { u, v, (u - 3) ^ 2 + (v - 12) ^ 2 })
		end
	end
	table.sort(cands, function(a, b)
		return a[3] < b[3]
	end)
	for _, c in cands do
		if math.abs(c[1]) > 1.5 and clear(c[1], c[2]) then
			su, sv, found = c[1], c[2], true
			break
		end
	end
	-- (u, v in the roof's frame to the world: CFrame.Angles(0, yaw) turns +u to (cos, -sin).)
	local c, sn = math.cos(roof.yaw), math.sin(roof.yaw)
	local function world(u: number, v: number): (number, number)
		return roof.x + u * c + v * sn, roof.z - u * sn + v * c
	end
	local sx, sz = world(su, sv)
	local lx, lz = world(0, 4.8)
	local steele: Stand = { x = sx, y = roof.y, z = sz, yaw = math.atan2(lx - sx, lz - sz), u = 0, v = 0 }
	steele.u, steele.v = Metro.toCity(sx, sz)
	local door = best.unit
	local du, dv = Metro.toCity(door.x, door.z)
	local lobby: Stand = { x = door.x, y = Metro.Y + 0.4, z = door.z, yaw = 0, u = du, v = dv, name = "Steele Tower" }
	towerCache = { roof = roof, steele = steele, lobby = lobby, top = best.top, clear = found }
	return towerCache
end

local ch4: any = nil
function chapter4(): any
	if ch4 then
		return ch4
	end
	-- 1. The fire at the docks: a Seaport hotel, set alight by the Kings; Captain Reyes's fire truck
	-- races there from the fire station and you beat it to clear the way.
	local reyes = CityQuests.cats().reyes
	local used: { [string]: boolean } = {}
	local hotel = CityQuests.pick(reyes, "hotel", "seaport", 0, used)
	local front = CityQuests.atShop(hotel, CityQuests.STOP, 0)
	front.name = hotel.name
	local fireRoute = route(reyes, front, Story.DRIVERS.fire, "the fire truck")
	-- (Its pace on the clock: a quarter slower than a starter car's fair time there, so a starter
	-- car driven well beats it, and the step's clock is when it arrives.)
	local function retime(r: any, want: number)
		local k = want / r.time
		for i = 1, #r.t do
			r.t[i] *= k
		end
		r.time = want
	end
	local fireTime = math.ceil(CityQuests.driveTime(reyes, front) * 1.25 / 5) * 5
	retime(fireRoute, fireTime)
	-- Reyes at the fire: on the sidewalk a little along from the door.
	local reyesFire = CityQuests.atShop(hotel, 5, 14)
	-- 2. Three people out front in the smoke, along the hotel's frontage.
	local people = {
		-- (Close to its front, clear of the parked cars at the kerb: play-test 3 found the chef in one.)
		CityQuests.atShop(hotel, 2.5, -16),
		CityQuests.atShop(hotel, 2.5, 2),
		CityQuests.atShop(hotel, 2.5, 24),
	}
	-- 3. The getaway (the plan: "chase the getaway car out of the city"): a Kings car parked at the
	-- kerb by the hotel flees to one of the city's gates (Metro.GATES), a fair drive away; keep it
	-- in sight to the gate. Reyes then meets you at Steele's tower in the Financial district.
	local getawayFrom = CityQuests.atShop(hotel, CityQuests.STOP + 4, -34)
	local tower = Story.steeleTower()
	local lobby = tower.lobby
	local hideout: Stand = nil :: any
	local bestD = math.huge
	for _, g in Metro.GATES do
		local alongU = g[3] == 0
		local out = if alongU then g[4] else g[3]
		-- (On the gate's street, 20 studs in from the city's edge.)
		local gu = if alongU then g[1] else (if out < 0 then Metro.U0 else Metro.U1) - out * 20
		local gv = if alongU then (if out < 0 then Metro.V0 else Metro.V1) - out * 20 else g[2]
		local st = kerbSide(gu, gv, Metro.KERB - 4)
		local d = math.abs(CityQuests.blocks(getawayFrom, st) - 1500)
		if d < bestD then
			hideout, bestD = st, d
		end
	end
	assert(hideout, "no gate out of Meridian")
	hideout.name = "the city gate"
	local getawayRoute = route(getawayFrom, hideout, Story.DRIVERS.getaway, "the getaway car")
	-- (Quick, but a starter car can keep it in sight: its time a starter car's fair time there.)
	retime(getawayRoute, CityQuests.driveTime(getawayFrom, hideout))
	-- Reyes waits on the sidewalk outside Steele's tower.
	local reyesTower = kerbSide(lobby.u, lobby.v, Metro.KERB + 5)
	-- (On the paving, not in it: the bricks by the tower stand 0.4 over the street.)
	reyesTower.y = Metro.Y + 0.4
	-- 4. Steele's tower: in at its lobby, up the lift to the roof.
	ch4 = {
		reyes = reyes,
		hotel = hotel,
		front = front,
		fireRoute = fireRoute,
		fireTime = fireTime,
		reyesFire = reyesFire,
		people = people,
		getawayFrom = getawayFrom,
		getawayRoute = getawayRoute,
		hideout = hideout,
		reyesTower = reyesTower,
		tower = tower,
	}
	return ch4
end
Story.chapter4 = function(): any
	return chapter4()
end

-- ---- The quests --------------------------------------------------------------------------------

-- A step at a stand in Meridian (on its streets: not the sewer under them).
local function step(st: Stand, text: string, extra: { [string]: any }?): any
	local out: { [string]: any } = { x = st.x, y = st.y, z = st.z, text = text, band = CityQuests.BAND }
	if extra then
		for k, v in extra do
			out[k] = v
		end
	end
	return out
end

local function withReach(r: number, g: any): any
	g.reach = r
	return g
end
local function giver(who: string, st: Stand, say: string, thanks: string): any
	-- (reach: a race's giver also answers from its start box, shared/StoryRace.)
	return { name = Story.CAST[who].name, x = st.x, y = st.y, z = st.z, yaw = st.yaw, say = say, thanks = thanks, city = true, drawn = true, star = true, cast = who, reach = (st :: any).reach }
end

-- The missions in order (shared/SideQuests adds them to its list). Ids are saved: never rename.
local function missions(): { any }
	local out = {}
	local c = Story.chapter1()
	local function add(q: any)
		local prev = out[#out]
		if prev then
			q.after = { id = prev.id, step = 99 }
		end
		table.insert(out, q)
	end
	-- 1.1 New in Town: Maya sends you round the city to see what you've got.
	add({
		id = "story1a",
		name = "New in Town",
		secret = false,
		story = { ch = 1, m = 1 },
		giver = giver("maya", c.maya, "New in town? Let's see you drive. Lap the city and come back.", "Not bad at all. Welcome to Cruz Customs!"),
		steps = {
			step(c.ferry, "Drive to the ferry dock at the end of the Seaport."),
			step(c.raceway, "Cruise past the Cartopia Raceway on Mill St."),
			step(c.arch, "Hit the half-mile arch on Park Street."),
		},
		finish = "Maya's impressed.",
		talk = {
			start = {
				{ who = "maya", line = "New in town? Nice ride." },
				{ who = "maya", line = "Lap the city for me: the ferry, the Raceway, Park Street." },
			},
			finish = {
				{ who = "maya", line = "Not bad! I'm Maya. This is my garage." },
			},
		},
	})
	-- 1.2 Parts Run: three parts left at the wrong shops, each before it shuts.
	do
		local steps = {}
		local from = c.maya
		for k, st in c.parts do
			table.insert(steps, step(st, `Part {k} of 3: grab it at {st.name} before it shuts!`, {
				timed = CityQuests.driveTime(from, st) + 10,
				restart = "giver",
				late = "Too late, it shut! Back to Maya's to try again.",
			}))
			from = st
		end
		add({
			id = "story1b",
			name = "Parts Run",
			secret = false,
			story = { ch = 1, m = 2 },
			giver = giver("maya", c.maya, "A courier dropped my parts all over town! Grab all three.", "Every part! Now I can fix the lift."),
			steps = steps,
			finish = "Maya's lift is working again.",
			talk = {
				start = {
					{ who = "maya", line = "A courier dropped my parts all over town!" },
					{ who = "maya", line = "Grab all three before the shops shut." },
				},
				finish = {
					{ who = "maya", line = "Every part! You're quick." },
				},
			},
		})
	end
	-- 1.3 Shake the Tail: the Chrome Kings follow you out; lose them in a car park.
	add({
		id = "story1c",
		name = "Shake the Tail",
		secret = false,
		story = { ch = 1, m = 3 },
		giver = giver("maya", c.maya, "Purple cars outside. That's the Chrome Kings. Lose them!", "You lost them! Jett won't like that."),
		steps = {
			step(c.hide, `Lose the Chrome Kings: duck into {c.hide.name}!`, {
				timed = CityQuests.driveTime(c.maya, c.hide),
				restart = "giver",
				reach = 22,
				late = "They boxed you in! Back to Maya's to shake them again.",
				chase = true,
			}),
		},
		finish = "The Chrome Kings lost you.",
		talk = {
			start = {
				{ who = "maya", line = "Uh oh. Purple cars. That's the Chrome Kings." },
				{ who = "maya", line = "They run these streets. Lose them!" },
			},
			finish = {
				{ who = "maya", line = "You lost them! Their rookie Jett won't like that." },
				{ who = "maya", line = "He wants a race. He's waiting by the Seaport." },
			},
		},
	})
	-- 1.4 Jett's Challenge: two laps round the Seaport against the Kings' rookie (shared/StoryRace).
	add({
		id = "story1d",
		name = "Jett's Challenge",
		secret = false,
		story = { ch = 1, m = 4, chapter = 1 },
		giver = giver("jett", c.jett, "So you're the one who lost my crew. Race me. Two laps.", "...Lucky. Steele will hear about this."),
		steps = {
			step(c.race.boxStand, "Stop in the box by Jett's car and press RACE. Beat him!", { needs = StoryRace.key(c.race), anywhere = true }),
		},
		stay = true,
		finish = "You beat Jett!",
		race = "jett1",
		prize = Story.CHAPTERS[1].prize,
		talk = {
			start = {
				{ who = "jett", line = "So you're the one who lost my crew." },
				{ who = "jett", line = "Race me. Two laps. Loser leaves town." },
			},
			finish = {
				{ who = "jett", line = "...Lucky. Steele will hear about this." },
				{ who = "maya", line = "You beat Jett! Take my own paint: Cruz Orange." },
			},
		},
	})

	-- ---- Chapter 2: Friends in Low Places ----
	local c2 = Story.chapter2()
	-- 2.1 Mei's Missing Van: the Kings took it. Three clues round Chinatown, then the van.
	do
		-- (Each step says what the last clue turned up.)
		local FOUND = {
			"",
			"Purple tyre marks outside the herbalist! ",
			"A Chrome Kings bandana by the games shop! ",
		}
		local steps = {}
		for k, st in c2.clues do
			table.insert(steps, step(st, `{FOUND[k]}Clue {k} of 3: look round {st.name}.`, { clue = k }))
		end
		table.insert(steps, step(c2.van, `The baker saw a red van with purple plates! Find it outside {c2.van.name}.`, { reach = 18, van = true }))
		add({
			id = "story2a",
			name = "Mei's Missing Van",
			secret = false,
			story = { ch = 2, m = 1 },
			giver = giver("mei", c2.mei, "The Chrome Kings took my delivery van! Find it for me.", "My van! Oh, thank you."),
			covers = "dumplings",
			steps = steps,
			stay = true,
			finish = "You found Mei's van!",
			talk = {
				start = {
					{ who = "mei", line = "Maya sent you? Good. The Chrome Kings took my van!" },
					{ who = "mei", line = "They left clues all over town. Follow them!" },
				},
				finish = {
					{ who = "mei", line = "My van! They took the keys, the rats." },
				},
			},
		})
	end
	-- 2.2 Tow It Home: hook the van up and get it back to Mei's before the Kings catch you.
	add({
		id = "story2b",
		name = "Tow It Home",
		secret = false,
		story = { ch = 2, m = 2 },
		giver = giver("mei", c2.meiVan, "No keys! Hook it to your car and tow it home. Quick!", "Home safe! You're family now."),
		steps = {
			step(c2.shop, "Tow Mei's van back to her shop before the Kings catch you!", {
				timed = math.ceil(CityQuests.driveTime(c2.van, c2.shop) * 1.5 / 5) * 5,
				restart = "giver",
				late = "The Kings took the van back! Mei's waiting by it again.",
				chase = true,
				tow = true,
			}),
		},
		stay = true,
		finish = "Mei's van is home!",
		talk = {
			start = {
				{ who = "mei", line = "No keys! Hook it to your car and tow it." },
				{ who = "mei", line = "The Kings will come for it. Drive fast!" },
			},
			finish = {
				{ who = "mei", line = "Home safe! You're family now." },
				{ who = "mei", line = "Sal at the cab rank needs help too." },
			},
		},
	})
	-- 2.3 Roadblock Fares: the Kings have blocked Sal's streets. Three fares, round the roadblocks.
	do
		local steps = {}
		for k, f in c2.fares do
			table.insert(steps, step(f.stop, `Fare {k} of 3: {f.who} to {f.stop.name}. The Kings blocked the way: go round!`, {
				timed = f.time,
				restart = "giver",
				late = "The meter ran out! Back to Sal's rank to try again.",
				roadblocks = k,
			}))
		end
		add({
			id = "story2c",
			name = "Roadblock Fares",
			secret = false,
			story = { ch = 2, m = 3 },
			giver = giver("sal", c2.sal, "The Kings blocked my streets! Drive three fares round them.", "Three fares, three tips! The Kings can't stop us."),
			covers = "fares",
			steps = steps,
			finish = "Sal's fares got through!",
			talk = {
				start = {
					{ who = "sal", line = "The Chrome Kings blocked my streets!" },
					{ who = "sal", line = "Three fares. Drive round the roadblocks, beat the meter." },
				},
				finish = {
					{ who = "sal", line = "Three fares, three tips! Nice driving, kid." },
					{ who = "sal", line = "Jett's in the Financial district, showing off." },
				},
			},
		})
	end
	-- 2.4 Drift Duel: Jett's own game, in the Kings' streets (shared/StoryRace "jett2").
	add({
		id = "story2d",
		name = "Drift Duel",
		secret = false,
		story = { ch = 2, m = 4, chapter = 2 },
		giver = giver("jett", c2.jett, "You got lucky last time. Drift me. Longer drift wins.", "...Fine. You've got a name now."),
		steps = {
			step(c2.duel.boxStand, "Stop in the box by Jett's car and press DRIFT. Out-drift him!", { needs = StoryRace.key(c2.duel), anywhere = true }),
		},
		stay = true,
		finish = "You out-drifted Jett!",
		race = "jett2",
		prize = Story.CHAPTERS[2].prize,
		talk = {
			start = {
				{ who = "jett", line = "You got lucky last time." },
				{ who = "jett", line = "Drift me. Hold DRIFT round the corners. Longest drift wins." },
			},
			finish = {
				{ who = "jett", line = "...Fine. You've got a name on these streets now." },
				{ who = "maya", line = "Everyone's talking about you. Street Name!" },
			},
		},
	})

	-- ---- Chapter 3: Under the City ----
	local c3 = Story.chapter3()
	-- 3.1 Follow That Truck: a Kings truck leaves at night. Tail it, don't lose it.
	add({
		id = "story3a",
		name = "Follow That Truck",
		secret = false,
		story = { ch = 3, m = 1 },
		giver = giver("maya", c3.maya, "A Kings truck is leaving. Follow it, but don't lose it!", "They went down a drain? Gus would know why."),
		steps = {
			step(c3.truck.stop, "Follow the Kings' purple truck! Don't lose it.", {
				timed = math.ceil((c3.truck.time + Story.TRUCK.ahead) / 5) * 5,
				restart = "giver",
				late = "You lost the truck! Back to Maya's to try again.",
				hidden = true,
				reach = 30,
				truck = true,
				driver = "truck",
			}),
		},
		stay = true,
		finish = "The truck stopped by Meridian Square.",
		talk = {
			start = {
				{ who = "maya", line = "A Kings truck leaves here every night." },
				{ who = "maya", line = "Follow it. Not too close, and don't lose it!" },
			},
			finish = {
				{ who = "maya", line = "They carried boxes down the drain in the square?" },
				{ who = "maya", line = "Meet me there. I know who lives down there." },
			},
		},
	})
	-- 3.2 Find Gus: down the drain into the tunnels, to the old keeper.
	add({
		id = "story3b",
		name = "Find Gus",
		secret = false,
		story = { ch = 3, m = 2 },
		giver = giver("maya", c3.mayaDrain, "Old Gus lives down there. Find him. Watch your step!", "Gus! You're alive!"),
		steps = {
			{ x = c3.arrive.x, y = c3.arrive.y, z = c3.arrive.z, text = "Climb down the drain on the square.", band = { Sewer.FLOOR - 4, Sewer.FLOOR + 14 }, reach = 8 },
			{ x = c3.gus.x, y = c3.gus.y, z = c3.gus.z, text = "Find Gus in the tunnels. Follow his lamp light!", band = { Sewer.FLOOR - 4, Sewer.FLOOR + 14 }, reach = 9, gusLight = true },
		},
		stay = true,
		finish = "You found Gus!",
		talk = {
			start = {
				{ who = "maya", line = "Old Gus kept these tunnels for years." },
				{ who = "maya", line = "Go find him. He'll know what the Kings are hiding." },
			},
			finish = {
				{ who = "gus", line = "Visitors! It's been years. Did Maya send you?" },
				{ who = "gus", line = "The Kings dump boxes down here. Steele's books!" },
			},
		},
	})
	-- 3.3 Steele's Ledger: the Kings tore it up and hid the pages round the maze.
	do
		local steps = {}
		for k, p in c3.pages do
			table.insert(steps, { x = p.at.x, y = p.at.y, z = p.at.z, text = `Page {k} of 3 of Steele's ledger. Search the tunnels' dead ends!`, band = { Sewer.FLOOR - 4, Sewer.FLOOR + 14 }, reach = 7, hidden = true, page = k })
		end
		add({
			id = "story3c",
			name = "Steele's Ledger",
			secret = false,
			story = { ch = 3, m = 3 },
			giver = giver("gus", c3.gus, "Steele's ledger! The Kings tore it up. Three pages are down here.", "All three! Steele's been buying up the whole city."),
			steps = steps,
			finish = "Gus reads Steele's ledger.",
			talk = {
				start = {
					{ who = "gus", line = "Steele's secret ledger! The Kings tore it up." },
					{ who = "gus", line = "Three pages, hidden in the dead ends. Bring them here." },
				},
				finish = {
					{ who = "gus", line = "All three! Steele's buying up the whole city." },
				},
			},
		})
	end
	-- 3.4 Flood!: the Kings open the floodgates. Run for the ladder before the water rises.
	add({
		id = "story3d",
		name = "Flood!",
		secret = false,
		story = { ch = 3, m = 4, chapter = 3 },
		giver = giver("gus", c3.gus, "They heard us! They're opening the floodgates. Run!", "Out in one piece! The tunnels gave you their glow."),
		steps = {
			{ x = c3.exit.x, y = c3.exit.y, z = c3.exit.z, text = "The water's rising! Run for the nearest ladder out!", band = { Sewer.FLOOR - 4, Sewer.FLOOR + 14 }, reach = 7, timed = c3.floodTime, restart = "giver", late = "The water caught you! Gus pulled you back. Try again!", flood = true },
		},
		stay = true,
		finish = "You escaped the flood!",
		prize = Story.CHAPTERS[3].prize,
		talk = {
			start = {
				{ who = "gus", line = "Hear that? The Kings are opening the floodgates!" },
				{ who = "gus", line = "Run for the ladder. Go, go, go!" },
			},
			finish = {
				{ who = "gus", line = "Made it! I'm right behind you." },
				{ who = "maya", line = "You're glowing like the tunnels! Take it: Sewer Glow." },
			},
		},
	})

	-- ---- Chapter 4: The Big Fire ----
	local c4 = chapter4()
	local T = c4.tower
	-- 4.1 Beat the Fire Truck: the Kings set a Seaport hotel alight. Get there before
	-- Reyes's fire truck and clear the way.
	-- (The hotel's name as its sign has it, in words: "GRAND LINWOOD HOTEL" -> "Grand Linwood Hotel".)
	local hotelName = string.gsub(string.lower(c4.hotel.name), "(%a)([%w']*)", function(a: string, b: string): string
		return string.upper(a) .. b
	end)
	add({
		id = "story4a",
		driving = true, -- (in your car: its clock runs from the start)
		name = "Beat the Fire Truck",
		secret = false,
		story = { ch = 4, m = 1 },
		-- (Reach: pulling up in your car on the street, Reyes on the sidewalk.)
		giver = withReach(22, giver("reyes", c4.reyes, `Get in your car! The {hotelName} is on fire. Beat my truck there!`, "Good driving! Now help me get folks out.")),
		steps = {
			step(c4.front, `Race to the {c4.hotel.name}! Get there before the fire truck.`, {
				timed = c4.fireTime,
				restart = "giver",
				late = "The fire truck beat you there! Back to Captain Reyes to try again.",
				reach = 22,
				chase = false,
				driver = "fire",
			}),
		},
		stay = true,
		finish = "You beat the fire truck!",
		talk = {
			start = {
				{ who = "reyes", line = `The {hotelName} is on fire. The Kings did it!` },
				{ who = "reyes", line = "Race my fire truck there and clear the way. Go!" },
			},
			finish = {
				{ who = "reyes", line = "You beat my truck! Hoses out, people first." },
			},
		},
	})
	-- 4.2 Rescue!: three people out front in the smoke. Get each one clear, on foot.
	local rescue = {}
	for k, p in c4.people do
		table.insert(rescue, step(p, if k == 1 then "Three people are stuck in the smoke! Reach each one on foot." else `{k - 1} of 3 safe! Find the next one in the smoke.`, { reach = 7, rescue = k }))
	end
	add({
		id = "story4b",
		name = "Rescue!",
		secret = false,
		story = { ch = 4, m = 2 },
		giver = giver("reyes", c4.reyesFire, "Three people are still in the smoke. Get them out!", "Everyone's safe. You're a hero!"),
		steps = rescue,
		finish = "Everyone's out safe!",
		talk = {
			start = {
				{ who = "reyes", line = "Three people are stuck out front in the smoke!" },
				{ who = "reyes", line = "Get out of your car and lead each one to safety." },
			},
			finish = {
				{ who = "reyes", line = "All three safe. The whole city saw that!" },
			},
		},
	})
	-- 4.3 Chase the Getaway: the Kings who lit it speed off. Keep them in sight out of the city.
	add({
		id = "story4c",
		driving = true, -- (in your car: its clock runs from the start)
		name = "Chase the Getaway",
		secret = false,
		story = { ch = 4, m = 3 },
		giver = withReach(22, giver("reyes", c4.reyesFire, "Get in your car! That purple car, the firestarters. After them!", "Their plates are Steele's. Meet me at his tower!")),
		steps = {
			step(c4.hideout, "Chase the purple getaway car! Don't lose it.", {
				timed = math.ceil((c4.getawayRoute.time + 15) / 5) * 5,
				restart = "giver",
				late = "They got away! Back to Captain Reyes to try again.",
				hidden = true,
				reach = 30,
				driver = "getaway",
			}),
		},
		stay = true,
		finish = "You chased them out of the city!",
		talk = {
			start = {
				{ who = "reyes", line = "That purple car! Those are the firestarters." },
				{ who = "reyes", line = "Chase them. Don't let them out of your sight!" },
			},
			finish = {
				{ who = "reyes", line = "They're gone, but I got their plates." },
				{ who = "reyes", line = "The car's Steele's. Meet me at his tower!" },
			},
		},
	})
	-- 4.4 Steele's Rooftop: up the tower's lift to the roof, where Steele is waiting.
	local R = T.roof
	add({
		id = "story4d",
		name = "Steele's Rooftop",
		secret = false,
		story = { ch = 4, m = 4, chapter = 4 },
		giver = giver("reyes", c4.reyesTower, "Steele's on the roof. Take the lift up!", "Midnight, then. The whole city's behind you."),
		steps = {
			step(T.lobby, "Go into Steele Tower's lobby on foot.", { reach = 10 }),
			{ x = T.steele.x, y = T.steele.y, z = T.steele.z, text = "Ride the lift to the ROOF. Steele's up there!", band = { R.y - 3, R.y + 20 }, reach = 12, hidden = true, meet = "steele", yaw = T.steele.yaw },
		},
		stay = true,
		finish = "You faced Victor Steele!",
		prize = Story.CHAPTERS[4].prize,
		talk = {
			start = {
				{ who = "reyes", line = "Steele's up on the roof. Take the lift." },
				{ who = "reyes", line = "I'll hold the door. Go!" },
			},
			finish = {
				{ who = "steele", line = "So you're the one messing up my city." },
				{ who = "steele", line = "Race me at midnight. Win, and it's yours." },
				{ who = "reyes", line = "The whole city's cheering for you. Hero of Meridian!" },
			},
		},
	})

	-- ---- Chapter 5: King of Meridian ----
	-- Three races to earn the midnight one: two Kings racers, then Jett, who joins your side.
	-- 5.1 Highway Run: Rook, from a Meridian street out down the highway.
	local function raceMission(o: any)
		local r = StoryRace.byId[o.race]
		add({
			id = o.id,
			name = o.name,
			secret = false,
			story = o.story,
			giver = giver(o.who, r.giver, o.say, o.thanks),
			steps = {
				-- (Which car wins, before you try: play-test 3 raced Chapter 5 in a starter.)
				step(r.boxStand, if r.need then `{o.text} Bring a PI {r.need}+ car!` else o.text, { needs = StoryRace.key(r), anywhere = true }),
			},
			stay = true,
			finish = o.finish,
			race = o.race,
			prize = o.prize,
			talk = o.talk,
		})
	end
	raceMission({
		id = "story5a",
		name = "Highway Run",
		story = { ch = 5, m = 1 },
		race = "kings1",
		who = "rook",
		say = "Steele wants you off his roads. Race me out the highway.",
		thanks = "...You're fast. Vix won't go easy.",
		text = "Stop in the box by Rook's car and press RACE. Beat him to Highvale!",
		finish = "You beat Rook!",
		talk = {
			start = {
				{ who = "rook", line = "Steele wants you off his roads." },
				{ who = "rook", line = "Out the city gate, down the highway. First to Highvale." },
			},
			finish = {
				{ who = "rook", line = "...You're fast. Vix won't go easy." },
			},
		},
	})
	-- 5.2 Raceway Duel: Vix, two laps of the Cartopia Raceway.
	raceMission({
		id = "story5b",
		name = "Raceway Duel",
		story = { ch = 5, m = 2 },
		race = "kings2",
		who = "vix",
		say = "Two laps of the Raceway. Nobody beats me here.",
		thanks = "Nobody... until now.",
		text = "Stop in the box on the start line by Vix's car and press RACE. Two laps!",
		finish = "You beat Vix!",
		talk = {
			start = {
				{ who = "vix", line = "So you're the one Steele's worried about." },
				{ who = "vix", line = "Two laps. Nobody beats me on this track." },
			},
			finish = {
				{ who = "vix", line = "Nobody... until now." },
			},
		},
	})
	-- 5.3 Old Road Showdown: Jett one last time, through Hollow Peak Tunnel and back. He joins you.
	raceMission({
		id = "story5c",
		name = "Old Road Showdown",
		story = { ch = 5, m = 3 },
		race = "jett3",
		who = "jett",
		say = "One last race. Through the tunnel and back.",
		thanks = "You're the real deal. I'm with you now.",
		text = "Stop in the box by Jett's car and press RACE. Through the tunnel and back!",
		finish = "You beat Jett! He's on your side now.",
		talk = {
			start = {
				{ who = "jett", line = "One last race. Just you and me." },
				{ who = "jett", line = "Through Hollow Peak Tunnel and back. Go!" },
			},
			finish = {
				{ who = "jett", line = "You're the real deal. I'm done with Steele." },
				{ who = "jett", line = "He races at night in downtown. I'll be cheering." },
			},
		},
	})
	-- 5.4 Midnight Race: Victor Steele in his Kingsway GT, two laps of downtown, after dark only.
	raceMission({
		id = "story5d",
		name = "Midnight Race",
		story = { ch = 5, m = 4, chapter = 5 },
		race = "steele",
		who = "steele",
		say = "Two laps of downtown, after dark. Win, and the Kingsway's yours.",
		thanks = "...The city's yours. King of Meridian.",
		text = "After dark, stop in the box by Steele's car and press RACE. Two laps!",
		finish = "You beat Victor Steele!",
		prize = Story.CHAPTERS[5].prize,
		talk = {
			start = {
				{ who = "steele", line = "You made it this far. Impressive." },
				{ who = "steele", line = "Come back after dark. Two laps of downtown." },
				{ who = "steele", line = "Win, and my Kingsway GT is yours." },
			},
			finish = {
				{ who = "steele", line = "...The city's yours." },
				{ who = "maya", line = "You did it! King of Meridian!" },
			},
		},
	})
	return out
end
-- (Worked out when the game is published: shared/Baked.)
local list: { any }? = nil
function Story.quests(): { any }
	local got = list
	if not got then
		got = Baked.get("story", missions) :: { any }
		for _, q in got :: { any } do
			-- (A chapter's last mission pays the chapter's own prize, the very same table.)
			if q.story.chapter then
				q.prize = Story.CHAPTERS[q.story.chapter].prize
			end
		end
		list = got
	end
	return got :: { any }
end

-- Every mission by id.
Story.byId = {} :: { [string]: any }
for _, q in Story.quests() do
	Story.byId[q.id] = q
end

-- The chapter a mission ends, or nil.
function Story.chapterOf(q: any): Chapter?
	local s = q and q.story
	return if s and s.chapter then Story.CHAPTERS[s.chapter] else nil
end

-- Whether a chapter is done for this progress (quest id -> step).
function Story.chapterDone(n: number, progress: { [string]: number }): boolean
	for _, q in Story.quests() do
		if q.story.chapter == n then
			return (progress[q.id] or 0) >= 99
		end
	end
	return false
end

-- The townsfolk Side Quests whose giver a story mission's giver stands in for while it's the
-- mission to do (shared/Story covers: Auntie Mei, Sal): client/SideQuests leaves theirs out then.
function Story.covered(progress: { [string]: number }): { [string]: boolean }
	local out: { [string]: boolean } = {}
	local q = Story.next(progress)
	if q and q.covers then
		out[q.covers] = true
	end
	return out
end

-- The mission to do next (the first not done), or nil once the story's done so far.
function Story.next(progress: { [string]: number }): any
	for _, q in Story.quests() do
		if (progress[q.id] or 0) < 99 then
			return q
		end
	end
	return nil
end

-- Whether the mission to do next has its race at secret place `id` (shared/Places secretSpot):
-- then the Warp's way there is open for it before the player's found it (server's "secret").
function Story.opensSecret(progress: { [string]: number }, id: string): boolean
	local q = Story.next(progress)
	local r = q and q.race and StoryRace.byId[q.race]
	return r ~= nil and r.where == "oldroad" and id == "tunnel"
end

return Story
