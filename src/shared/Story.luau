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
} :: { [string]: Cast }

-- Their looks (shared/SideQuests merges these into LOOKS for client/QuestFolk).
Story.LOOKS = {
	-- Maya: a young mechanic in orange overalls, a bandana, a spanner in hand.
	maya = { skin = "#c68642", shirt = "#ff6a13", pants = "#ff6a13", top = "jacket", coat = "#e65100", hair = "ponytail", hairColour = "#2b1d17", hat = "beanie", hatColour = "#1c2733", hold = "clipboard", pose = "wave" },
	-- Jett: the Chrome Kings' cocky rookie, purple jacket, shades, slicked hair.
	jett = { skin = "#f1c27d", shirt = "#212121", pants = "#1c1c24", top = "jacket", coat = "#8e44ff", hair = "short", hairColour = "#1b1b22", glasses = true, pose = "hold" },
	-- Victor Steele: the Kings' boss, a charcoal suit and silver hair.
	steele = { skin = "#e0ac69", shirt = "#cfd8dc", pants = "#263238", top = "jacket", coat = "#2b2f38", hair = "short", hairColour = "#cfd8dc", glasses = true, beard = "#9e9e9e", pose = "hold" },
	-- Gus: the old sewer keeper (shared/Sewer's lore), green work coat, flat cap, a long grey beard,
	-- his maps of the tunnels in hand.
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
	{ n = 5, name = "King of Meridian", prize = { coins = 500000, gems = 5000, car = "kingsway", aura = "crown", title = "King of Meridian" } },
} :: { Chapter }

-- The story's own paints: a colour for any car, open once its chapter's done (client/PaintShop,
-- server "storyPaint").
export type Paint = { id: string, name: string, color: string, chapter: number }
Story.PAINTS = {
	{ id = "cruzorange", name = "Cruz Orange", color = "#ff6a13", chapter = 1 },
} :: { Paint }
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
local truckCache: any = nil
function Story.truck(): any
	if truckCache then
		return truckCache
	end
	local maya = Story.maya()
	local s0 = CityRoute.snap(maya.u, maya.v)
	assert(s0, "no street by Cruz Customs")
	local s1 = CityRoute.snap(Sewer.GRATE_U, Sewer.GRATE_V)
	assert(s1, "no street by the drain")
	local corners = CityRoute.find(s0.u, s0.v, nil, nil, { stop = s1 } :: any)
	assert(corners, "no way from Cruz Customs to the drain")
	local lane = CityRoute.lane(corners)
	local line: { { number } } = {}
	for _, p in lane do
		table.insert(line, { p[1], p[3], p[2] })
	end
	local path = Phantom.dense(line, 4)
	local sAt, tAt, time = Phantom.profile(path, Story.TRUCK.pace)
	for i = 1, #tAt do
		tAt[i] *= Story.TRUCK.slack
	end
	time *= Story.TRUCK.slack
	local last = path[#path]
	local ex, ez = last[1], last[2]
	local eu, ev = Metro.toCity(ex, ez)
	truckCache = { path = path, s = sAt, t = tAt, time = time, stop = { x = ex, y = Metro.Y, z = ez, yaw = 0, u = eu, v = ev, name = "the Kings' truck" } :: Stand }
	return truckCache
end

-- Where the truck is t seconds after it pulls away (x, y, z, and the way it faces).
function Story.truckAt(t: number): (number, number, number, number, number)
	local tr = Story.truck()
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

local function giver(who: string, st: Stand, say: string, thanks: string): any
	-- (reach: a race's giver also answers from its start box, shared/StoryRace.)
	return { name = Story.CAST[who].name, x = st.x, y = st.y, z = st.z, yaw = st.yaw, say = say, thanks = thanks, city = true, drawn = true, star = true, cast = who, reach = (st :: any).reach }
end

-- The missions in order (shared/SideQuests adds them to its list). Ids are saved: never rename.
local list: { any }? = nil
function Story.quests(): { any }
	if list then
		return list
	end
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
	list = out
	return out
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

return Story
