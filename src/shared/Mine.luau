--!strict
-- Canary Deep, the abandoned mine under the Old Granite Quarry: its rules (shared/MineTrack has its
-- rails and the ride, shared/MineRooms its rooms; server/Mine keeps what a player has done, client/Mine
-- draws and runs it).
--
-- The boards over the mine's mouth give way to a loaded ore cart. Behind them: the Lamp Room, where a
-- brass canary is wound up and hung on a cart; four galleries, each with three gem veins and a dead end
-- hiding a page of Birdie Pettibone's logbook; the Deep Line, eight forks where the signs disagree and
-- the pages say which to believe; her car under the fallen beams; and the climb out with the mine
-- coming down behind.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local Track = shared("MineTrack")

local Mine = {}

-- Open to everyone since 2026-12-28 (false shuts the boards at the quarry and takes it out of every list).
Mine.OPEN = true

Mine.QUEST = "canarydeep"
Mine.NAME = "Canary Deep"
Mine.CAR = "motherlode"
Mine.CAR_NAME = "The Motherlode"
Mine.AURA = "gemvein"
Mine.TITLE = "Runaway Legend"

-- Kegan's approved numbers (2026-12-28, "Build it as planned").
Mine.PRIZE = { car = Mine.CAR, aura = Mine.AURA, coins = 600000, gems = 6000 }
Mine.VEIN_PAY = 5000
Mine.ALL_VEINS = { coins = 75000, gems = 750, event = "veins" } -- and the Geode paint

-- ---- Where it is ------------------------------------------------------------------------------------------------

-- The rooms, one deeper than the next, inside the west cliffs behind the camp. (Every room has a place
-- of its own: two players in two rooms never see each other through the rock.) hu, hv: half its floor;
-- low, high: from its own y 0.
export type Room = { x: number, y: number, z: number, hu: number, hv: number, low: number, high: number, name: string, sub: string, icon: string, colour: string }
Mine.ROOMS = {
	lamp = { x = -5990, y = -80, z = -1400, hu = 48, hv = 34, low = -8, high = 34, name = "The Lamp Room", sub = "Nobody has clocked in since 1928", icon = "🏮", colour = "#ffd35c" },
	violet = { x = -6155, y = -140, z = -1160, hu = 132, hv = 162, low = -46, high = 84, name = "Violet Cut", sub = "Throw the switches early", icon = "💜", colour = "#c07bff" },
	mill = { x = -6105, y = -190, z = -870, hu = 184, hv = 97, low = -10, high = 62, name = "Stamp Mill", sub = "The hammers never stopped", icon = "🔨", colour = "#ff8a3d" },
	sump = { x = -6167, y = -230, z = -1508, hu = 118, hv = 168, low = -16, high = 62, name = "The Sump", sub = "Hop where the track is gone", icon = "💧", colour = "#3fe0a0" },
	black = { x = -6105, y = -290, z = -1790, hu = 182, hv = 78, low = -10, high = 54, name = "Blackdamp", sub = "Trust the canary", icon = "🦇", colour = "#4fa8ff" },
	deep = { x = -6137, y = -350, z = -1960, hu = 72, hv = 51, low = -10, high = 44, name = "The Deep Line", sub = "Eight forks, and the signs disagree", icon = "📖", colour = "#ffe9c9" },
	car = { x = -5936, y = -390, z = -1960, hu = 62, hv = 58, low = -10, high = 52, name = "Birdie's Workshop", sub = "Something copper is under the beams", icon = "💎", colour = "#ff9be6" },
	climb = { x = -6090, y = -384, z = -1400, hu = 150, hv = 580, low = -20, high = 372, name = "The Ride Out", sub = "Don't look back", icon = "💥", colour = "#ffe08a" },
} :: { [string]: Room }
Mine.GALLERIES = { "violet", "mill", "sump", "black" } -- in order
Mine.LINE = { "violet", "mill", "sump", "black", "deep", "car", "climb" }

function Mine.at(id: string, u: number, y: number, v: number): { x: number, y: number, z: number }
	local r = Mine.ROOMS[id]
	return { x = r.x + u, y = r.y + y, z = r.z + v }
end
function Mine.into(id: string, x: number, y: number, z: number): (number, number, number)
	local r = Mine.ROOMS[id]
	return x - r.x, y - r.y, z - r.z
end
function Mine.inside(id: string, x: number, y: number, z: number): boolean
	local u, h, v = Mine.into(id, x, y, z)
	local r = Mine.ROOMS[id]
	return math.abs(u) <= r.hu + 6 and math.abs(v) <= r.hv + 6 and h >= r.low - 12 and h <= r.high + 6
end
-- Whether a place is in one of the mine's rooms, and which (the climb runs past the others: last).
function Mine.where(x: number, y: number, z: number): string?
	if y > -4 or x < -6300 or x > -5860 then
		return nil
	end
	for _, id in { "lamp", "violet", "mill", "sump", "black", "deep", "car", "climb" } do
		if Mine.inside(id, x, y, z) then
			return id
		end
	end
	return nil
end

-- How the light is in each (client/DayNight.setIndoor).
Mine.LOOKS = {
	lamp = { ambient = "#7d6a57", fog = "#1d1510" },
	violet = { ambient = "#7a66a8", fog = "#1c1030" },
	mill = { ambient = "#8a6a52", fog = "#24150c" },
	sump = { ambient = "#5f8580", fog = "#0d2224" },
	black = { ambient = "#343c50", fog = "#07090f" },
	deep = { ambient = "#94868a", fog = "#171015" },
	car = { ambient = "#8a707c", fog = "#20141c" },
	climb = { ambient = "#7a6455", fog = "#1b120d" },
} :: { [string]: { ambient: string, fog: string } }

-- The quarry camp's own frame (shared/FarmProps quarry: u along the cliff, v into it), as shared/
-- Landscape puts it down.
Mine.CAMP = { x = -5859.5, y = 31.6, z = -1400, ox = -1, oz = 0, ax = 0, az = 1 }
function Mine.camp(u: number, y: number, v: number): (number, number, number)
	local c = Mine.CAMP
	return c.x + c.ax * u + c.ox * v, c.y + y, c.z + c.az * u + c.oz * v
end
function Mine.intoCamp(x: number, z: number): (number, number)
	local c = Mine.CAMP
	local dx, dz = x - c.x, z - c.z
	return dx * c.ax + dz * c.az, dx * c.ox + dz * c.oz
end
-- The rails there, from the cart's end to the boards; the stack the stones come from.
Mine.CART = { from = 26, boards = 55.6, rest = 47 } -- v of its middle: where it stands, where it hits, where it rolls back to
Mine.STONES = 4 -- as many as it takes
Mine.MOUTH = { u = 0, v = 63 } -- just inside

-- The air shaft over the mouth, on the second bench, and the flight over the camp onto its track.
Mine.SHAFT = { u = 19, y = 48.4, v = 74 }
do
	local ax, ay, az = Mine.camp(Mine.SHAFT.u, Mine.SHAFT.y, Mine.SHAFT.v - 6)
	Mine.LAUNCH = { x = ax, y = ay, z = az }
	Mine.LANDING = { x = -5778, y = 31.4, z = -1404 }
	local dx, dz = Mine.LANDING.x - ax, Mine.LANDING.z - az
	Mine.LAUNCH.yaw = math.atan2(-dx, -dz)
	Mine.LEAP = { time = 3.2, high = 22 }
end
function Mine.leapAt(t: number): (number, number, number, number)
	local A, B, L = Mine.LAUNCH, Mine.LANDING, Mine.LEAP
	local flat = math.sqrt((B.x - A.x) ^ 2 + (B.z - A.z) ^ 2)
	return A.x + (B.x - A.x) * t, A.y + (B.y - A.y) * t + 4 * L.high * t * (1 - t), A.z + (B.z - A.z) * t, math.atan2(B.y - A.y + 4 * L.high * (1 - 2 * t), flat)
end

-- ---- What's kept (with the side quests: "mine.*", a key's highest value) ------------------------------------------------

Mine.DOOR_KEY = "mine.door"
Mine.BIRD_KEY = "mine.bird"
Mine.HALF_KEY = "mine.half" -- the Deep Line's lantern after four forks
Mine.OUT_KEY = "mine.out"
Mine.BEST_KEY = "mine.best" -- the climb's best time, as -ms
Mine.ALL_KEY = "mine.allveins"
function Mine.key(room: string): string
	return `mine.room_{room}`
end
function Mine.pageKey(gallery: string): string
	return `mine.page_{gallery}`
end
function Mine.veinKey(id: string): string
	return `mine.vein_{id}`
end
Mine.VEINS = {} :: { { id: string, gallery: string } }
for _, id in Mine.GALLERIES do
	local list = {}
	for _, name in Track.GALLERIES[id].order do
		for _, q in Track.GALLERIES[id].edges[name].things do
			if q.k == "vein" then
				table.insert(list, { id = q.id, gallery = id })
			end
		end
	end
	table.sort(list, function(a, b)
		return a.id < b.id
	end)
	for _, q in list do
		table.insert(Mine.VEINS, q)
	end
end

export type State = { door: boolean, bird: boolean, half: boolean, out: boolean, all: boolean, best: number, rooms: { [string]: boolean }, pages: { [string]: boolean }, veins: { [string]: boolean } }

function Mine.fromState(st: { [string]: number }?): State
	local s = st or {}
	local function on(key: string): boolean
		return (s[key] or 0) > 0
	end
	local out: State = { door = on(Mine.DOOR_KEY), bird = on(Mine.BIRD_KEY), half = on(Mine.HALF_KEY), out = on(Mine.OUT_KEY), all = on(Mine.ALL_KEY), best = -(s[Mine.BEST_KEY] or 0), rooms = {}, pages = {}, veins = {} }
	for _, id in Mine.LINE do
		out.rooms[id] = on(Mine.key(id))
	end
	for _, id in Mine.GALLERIES do
		out.pages[id] = on(Mine.pageKey(id))
	end
	for _, q in Mine.VEINS do
		out.veins[q.id] = on(Mine.veinKey(q.id))
	end
	return out
end
-- As a player attribute: "door bird half out all|rooms|pages|veins|best ms", each a row of 0s and 1s.
function Mine.encode(s: State): string
	local function bits(list: { boolean }): string
		local t = {}
		for i, b in list do
			t[i] = if b then "1" else "0"
		end
		return table.concat(t)
	end
	local rooms, pages, veins = {}, {}, {}
	for i, id in Mine.LINE do
		rooms[i] = s.rooms[id] == true
	end
	for i, id in Mine.GALLERIES do
		pages[i] = s.pages[id] == true
	end
	for i, q in Mine.VEINS do
		veins[i] = s.veins[q.id] == true
	end
	return `{bits({ s.door, s.bird, s.half, s.out, s.all })}|{bits(rooms)}|{bits(pages)}|{bits(veins)}|{math.floor(s.best)}`
end
function Mine.decode(text: string?): State
	local out = Mine.fromState(nil)
	local p = string.split(text or "", "|")
	if #p < 5 then
		return out
	end
	local function on(k: number, i: number): boolean
		return string.sub(p[k], i, i) == "1"
	end
	out.door, out.bird, out.half, out.out, out.all = on(1, 1), on(1, 2), on(1, 3), on(1, 4), on(1, 5)
	for i, id in Mine.LINE do
		out.rooms[id] = on(2, i)
	end
	for i, id in Mine.GALLERIES do
		out.pages[id] = on(3, i)
	end
	for i, q in Mine.VEINS do
		out.veins[q.id] = on(4, i)
	end
	out.best = tonumber(p[5]) or 0
	return out
end
function Mine.count(t: { [string]: boolean }): number
	local n = 0
	for _, b in t do
		n += if b then 1 else 0
	end
	return n
end
-- Whether they can ride to a room: everything before it done (the Deep Line: every page too).
function Mine.can(s: State, room: string): boolean
	if not s.door or not s.bird then
		return false
	end
	for _, id in Mine.LINE do
		if id == room then
			return room ~= "deep" or Mine.missing(s) == nil
		elseif not s.rooms[id] then
			return false
		end
	end
	return false
end
-- The first gallery whose page they haven't got.
function Mine.missing(s: State): string?
	for _, id in Mine.GALLERIES do
		if not s.pages[id] then
			return id
		end
	end
	return nil
end
-- The furthest room they've still to do (the climb, once it's all done).
function Mine.nextRoom(s: State): string
	for _, id in Mine.LINE do
		if not s.rooms[id] and id ~= "climb" then
			return id
		end
	end
	return "climb"
end

-- ---- Rolls -------------------------------------------------------------------------------------------------------------

function Mine.roll(seed: number): () -> number
	local x = math.floor(math.abs(seed)) % 2147483646 + 1
	return function(): number
		x = x * 48271 % 2147483647
		return x / 2147483647
	end
end
local function shuffle(list: { any }, r: () -> number)
	for i = #list, 2, -1 do
		local j = math.floor(r() * i) + 1
		list[i], list[j] = list[j], list[i]
	end
end

-- ---- The logbook ----------------------------------------------------------------------------------------------------------

-- The four signs, each taught by one gallery's page.
Mine.SIGNS = {
	rails = { gallery = "violet", name = "Bright rails", good = "Rails that carts still use are bright.", bad = "Dead ones go rusty.", short = "the rails" },
	props = { gallery = "mill", name = "Notched props", good = "I cut a notch in every safe prop.", bad = "Cracked props mean the roof is going.", short = "my notches" },
	water = { gallery = "sump", name = "Running water", good = "Water always runs down to the deep.", bad = "A dry track goes nowhere.", short = "the water" },
	bird = { gallery = "black", name = "The canary", good = "My canary sings when the air is good.", bad = "When she goes quiet, turn back.", short = "my canary" },
} :: { [string]: { gallery: string, name: string, good: string, bad: string, short: string } }
Mine.SIGN_OF = { violet = "rails", mill = "props", sump = "water", black = "bird" } :: { [string]: string }
local SIGN_LIST = { "rails", "props", "water", "bird" }

-- The order Birdie trusts them in, most first: a player's own.
function Mine.trust(userId: number): { string }
	local r = Mine.roll(userId * 7919 + 1928)
	r()
	r()
	local list = table.clone(SIGN_LIST)
	shuffle(list, r)
	return list
end
-- What a gallery's page says at its foot: which sign she trusts less, right after this one.
function Mine.note(userId: number, gallery: string): string
	local order = Mine.trust(userId)
	local i = table.find(order, Mine.SIGN_OF[gallery]) :: number
	if i == #order then
		return "I only go by this when nothing else can tell me."
	end
	return `When they disagree, I trust this over {Mine.SIGNS[order[i + 1]].short}.`
end

-- ---- The Deep Line --------------------------------------------------------------------------------------------------------------

Mine.FORKS = 8
Mine.HALF = 4 -- the lantern after this many

export type Fork = { shown: { [string]: boolean }, tracks: { { [string]: boolean } }, good: number }
-- Which track an order of trust leads to: the most trusted sign's first, crossing off what it rules out.
function Mine.solve(tracks: { { [string]: boolean } }, shown: { [string]: boolean }, order: { string }): number?
	local left = { 1, 2, 3 }
	for _, s in order do
		if shown[s] then
			local keep = {}
			for _, t in left do
				if tracks[t][s] then
					table.insert(keep, t)
				end
			end
			if #keep > 0 then
				left = keep
			end
			if #left == 1 then
				return left[1]
			end
		end
	end
	return nil
end
local function score(t: { [string]: boolean }, shown: { [string]: boolean }): number
	local n = 0
	for _, s in SIGN_LIST do
		n += if shown[s] and t[s] then 1 else 0
	end
	return n
end
-- One fork of a try: two signs to read at the first two, three at the next two, then all four. Two of
-- them are always needed; with three or more, going by the most good signs isn't enough.
function Mine.fork(userId: number, seed: number, n: number): Fork
	local order = Mine.trust(userId)
	local r = Mine.roll(seed * 31 + n * 7867 + 11)
	r()
	r()
	local many = if n <= 2 then 2 elseif n <= 4 then 3 else 4
	while true do
		local pick = table.clone(SIGN_LIST)
		shuffle(pick, r)
		local shown: { [string]: boolean } = {}
		for i = 1, many do
			shown[pick[i]] = true
		end
		local tracks: { { [string]: boolean } } = {}
		for t = 1, 3 do
			tracks[t] = {}
			for _, s in SIGN_LIST do
				tracks[t][s] = shown[s] == true and r() < 0.5
			end
		end
		local good = Mine.solve(tracks, shown, order)
		local first: string? = nil
		for _, s in order do
			if shown[s] and not first then
				first = s
			end
		end
		if good and first then
			local n1, best, ties, every = 0, 0, 0, true
			for t = 1, 3 do
				n1 += if tracks[t][first] then 1 else 0
				best = math.max(best, score(tracks[t], shown))
			end
			for t = 1, 3 do
				ties += if score(tracks[t], shown) == best then 1 else 0
			end
			-- (Each sign shown says something: neither all three tracks good nor none.)
			for s in shown do
				local k = 0
				for t = 1, 3 do
					k += if tracks[t][s] then 1 else 0
				end
				every = every and k > 0 and k < 3
			end
			local mine = score(tracks[good], shown)
			if every and n1 == 2 and (many < 3 or (many == 3 and (mine < best or ties >= 2)) or (many == 4 and mine < best)) then
				return { shown = shown, tracks = tracks, good = good }
			end
		end
	end
end

-- The climb's good ways, at each of its forks.
function Mine.splits(seed: number): { [string]: string }
	local r = Mine.roll(seed * 53 + 5)
	r()
	local out = {}
	for i = 1, Track.SPLITS do
		out[tostring(i)] = if r() < 0.5 then "L" else "R"
	end
	return out
end

-- ---- The beams over the car ------------------------------------------------------------------------------------------------------------

-- Seven beams across the car, each { u, v (its middle), turn, len }, dropped one on another in an order
-- of the player's own; where two cross, the later one lies on the earlier.
Mine.BEAMS = {
	{ u = -7, v = -7, turn = 0.35, len = 30 },
	{ u = 7, v = 6, turn = 0.2, len = 30 },
	{ u = -2, v = 9, turn = -0.55, len = 28 },
	{ u = 5, v = -8, turn = -0.4, len = 28 },
	{ u = -8, v = 2, turn = 1.35, len = 26 },
	{ u = 8, v = 0, turn = 1.75, len = 26 },
	{ u = 0, v = 0, turn = 0.8, len = 32 },
} :: { { [string]: number } }
Mine.BEAM = 1.9 -- how thick
-- Whether two beams cross, seen from above.
function Mine.cross(i: number, j: number): boolean
	local a, b = Mine.BEAMS[i], Mine.BEAMS[j]
	local ax, az, bx, bz = math.cos(a.turn), -math.sin(a.turn), math.cos(b.turn), -math.sin(b.turn)
	local d = ax * bz - az * bx
	if math.abs(d) < 0.05 then
		return false
	end
	local px, pz = b.u - a.u, b.v - a.v
	local s, t = (px * bz - pz * bx) / d, (px * az - pz * ax) / d
	return math.abs(s) < a.len / 2 - 0.4 and math.abs(t) < b.len / 2 - 0.4
end
-- The order they fell in, and how many beams high each one lies.
function Mine.pile(userId: number): ({ number }, { number })
	local r = Mine.roll(userId * 4447 + 77)
	r()
	r()
	local order: { number } = { 1, 2, 3, 4, 5, 6, 7 }
	-- (Dropped so that at the start just one or two can be lifted.)
	for _ = 1, 40 do
		shuffle(order, r)
		local free = 0
		for i = 1, #order do
			free += if Mine.free(order, {}, i) then 1 else 0
		end
		if free <= 2 then
			break
		end
	end
	local level: { number } = {}
	for k, i in order do
		local up = 0
		for q = 1, k - 1 do
			local j = order[q]
			if Mine.cross(i, j) then
				up = math.max(up, level[j] + 1)
			end
		end
		level[i] = up
	end
	return order, level
end
-- Whether a beam has nothing (still there) lying on it.
function Mine.free(order: { number }, gone: { [number]: boolean }, i: number): boolean
	local k = table.find(order, i) :: number
	for q = k + 1, #order do
		if not gone[order[q]] and Mine.cross(i, order[q]) then
			return false
		end
	end
	return true
end

return Mine
