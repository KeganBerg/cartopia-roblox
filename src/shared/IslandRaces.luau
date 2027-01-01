--!strict
-- Mango Key's three races (step 3 of Kegan's approved plan, 2026-12-23): solo runs against the
-- clock from glowing start arches, a best-time board beside each, Bronze, Silver and Gold times.
--
--   Coast Road Lap        one full lap of the island on the Coast Road, from the arch past Port Sol
--   Mount Ember Hillclimb from the Coast Road up the switchbacks to the crater rim, against the clock
--   Buggy Dunes Dash      two laps of the dunes course over its jumps, in a rental buggy (shared/
--                         IslandRentals), so every player races the same car
--
-- Prizes (approved): each race's first Gold pays 10,000 coins; Gold on all three gives the Dune
-- Runner (a buggy to keep, PI 112), 50,000 coins and the title Island Racer.
--
-- A race starts at its arch's prompt (client/IslandRaces): server/IslandRaces puts the player's car
-- (or, for the dunes, a rental buggy) on the start line, counts down and keeps the time from where
-- it sees the car, checkpoint by checkpoint, as server/Phantom does. client/Trials draws the rings,
-- the timer and the route guide.
--
-- Plain arithmetic, so the tests and preview tools can use it.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Island = shared("Island")
local Kit = shared("IslandKit")

local Races = {}

type Piece = { [string]: any }

local HALF_PI = math.pi / 2

-- Medals, best first.
Races.MEDALS = { "gold", "silver", "bronze" }
Races.MEDAL_NAME = { gold = "GOLD", silver = "SILVER", bronze = "BRONZE" }
Races.MEDAL_COLOR = { gold = "#ffd23f", silver = "#dfe6ee", bronze = "#e0915a" }
-- Saved as a number (server/SideQuests mark keeps the highest): 3 gold, 2 silver, 1 bronze.
Races.RANK = { gold = 3, silver = 2, bronze = 1 }

-- The prizes (Kegan's approved plan).
Races.FIRST_GOLD = 10000
Races.ALL_GOLD = { car = "dunerunner", carName = "Dune Runner", coins = 50000, title = "Island Racer" }

Races.COUNT = 3 -- seconds of countdown
Races.LOST = 45 -- seconds without the next checkpoint: the run is called off
Races.JUMP = 400 -- studs in one look: a warp, not driving
Races.REACH = 40 -- how close to the start arch the race can be started
Races.STEP = 260 -- the longest gap between checkpoints along a route

-- Keep ids stable: medals and best times are saved under them. The times were set from a driving
-- bot (shared/CarFeel, flat out with boost, perfect lines; tests/island): Gold is about 15% over
-- the bot in a PI 100 car (the dunes: the rental buggy), so it takes a quick car driven well.
export type Race = {
	id: string,
	name: string,
	color: string,
	times: { gold: number, silver: number, bronze: number }, -- seconds
	radius: number, -- how close (across the ground) a checkpoint must be passed
	rental: string?, -- raced in this rental (shared/IslandRentals), whatever you drove up in
	laps: number,
}
Races.LIST = {
	{ id = "coast", name = "Coast Road Lap", color = "#29c5f6", times = { gold = 38, silver = 46, bronze = 60 }, radius = 30, laps = 1 },
	{ id = "ember", name = "Mount Ember Hillclimb", color = "#ff6a3d", times = { gold = 47, silver = 54, bronze = 68 }, radius = 16, laps = 1 },
	{ id = "dunes", name = "Buggy Dunes Dash", color = "#ffb300", times = { gold = 23, silver = 26, bronze = 31 }, radius = 22, rental = "buggy", laps = 2 },
} :: { Race }

function Races.get(id: any): Race?
	for _, r in Races.LIST do
		if r.id == id then
			return r
		end
	end
	return nil
end

-- The medal a time (seconds) earns, or nil.
function Races.medal(race: Race, secs: number): string?
	for _, m in Races.MEDALS do
		if secs <= (race.times :: any)[m] then
			return m
		end
	end
	return nil
end

-- Save keys (server/SideQuests state, "name.part" only): the best medal's rank and the best time (negative ms, so
-- higher is better).
function Races.medalKey(id: string): string
	return `islandRace.{id}`
end
function Races.bestKey(id: string): string
	return `islandBest.{id}`
end
Races.ALL_KEY = "islandRace.all"
Races.CAR_KEY = "islandRace.car" -- the Dune Runner went into their garage

-- A time as the boards and cards show it: "0:38.21".
function Races.clock(ms: number): string
	local secs = ms / 1000
	return string.format("%d:%05.2f", math.floor(secs / 60), secs % 60)
end

-- A player's IslandMedals attribute (server/IslandRaces medals): each race's best medal rank
-- (0 none, 1 bronze .. 3 gold) and best time in ms (nil: never finished).
function Races.decode(s: any): { [string]: { rank: number, best: number? } }
	local out = {}
	for _, r in Races.LIST do
		out[r.id] = { rank = 0 }
	end
	if type(s) ~= "string" then
		return out
	end
	for id, rank, best in string.gmatch(s, "(%w+)=(%d+):(%d+)") do
		if out[id] then
			local b = tonumber(best) or 0
			out[id] = { rank = tonumber(rank) or 0, best = if b > 0 then b else nil }
		end
	end
	return out
end

-- The medal for a rank (3 gold, 2 silver, 1 bronze), or nil.
function Races.medalOf(rank: number): string?
	return if rank >= 3 then "gold" elseif rank == 2 then "silver" elseif rank == 1 then "bronze" else nil
end

-- ---- The routes ----------------------------------------------------------------------------------

Races.COAST_S = 230 -- the Coast Road Lap's arch: along the road from Port Sol's middle, past the town
Races.EMBER_K = 8 -- the hillclimb's arch: this point up the Ember road (just off the Coast Road)
Races.DUNES_A = -HALF_PI -- the dunes dash's arch: where the lane meets the loop

-- A route's middle line, densely: { x, y, z, dx, dz } points from the start line to the finish.
local function coastPath(): { { number } }
	local out = {}
	local L = Island.ROAD_LENGTH
	local n = math.ceil(L / 8)
	for i = 0, n do
		local x, z, y, tx, tz = Island.alongRoad(Races.COAST_S + L * i / n, 0)
		table.insert(out, { x, y, z, tx, tz })
	end
	return out
end

local function emberPath(): { { number } }
	local out = {}
	local pts = Island.EMBER_ROAD
	for k = Races.EMBER_K, #pts do
		local p = pts[k]
		table.insert(out, { p.x, p.y, p.z, p.tx, p.tz })
	end
	return out
end

local function dunesPoint(a: number): { number }
	local u, v, tu, tv = Island.duneLoopAt(a)
	local F = Island.DUNES_FRAME
	local x, z = Island.frameWorld(F, u, v)
	local dx, dz = F.tx * tu + F.nx * tv, F.tz * tu + F.nz * tv
	local h = Island.duneHeight(u, v)
	return { x, h, z, dx, dz }
end

local function dunesPath(laps: number): { { number } }
	local out = {}
	local n = 90 * laps
	for i = 0, n do
		table.insert(out, dunesPoint(Races.DUNES_A + 2 * math.pi * laps * i / n))
	end
	return out
end

local paths: { [string]: { { number } } } = {}
function Races.path(race: Race): { { number } }
	local p = paths[race.id]
	if not p then
		p = if race.id == "coast" then coastPath() elseif race.id == "ember" then emberPath() else dunesPath(race.laps)
		paths[race.id] = p
	end
	return p
end

-- How long a route is, in studs.
function Races.length(race: Race): number
	local p = Races.path(race)
	local d = 0
	for i = 2, #p do
		d += math.sqrt((p[i][1] - p[i - 1][1]) ^ 2 + (p[i][3] - p[i - 1][3]) ^ 2)
	end
	return d
end

-- The checkpoints, in order (the first past the start line, the last the finish): every STEP
-- studs along, and at every hairpin's apex on the hillclimb (so its zig-zags can't be cut).
local cps: { [string]: { { number } } } = {}
function Races.checkpoints(race: Race): { { number } }
	local c = cps[race.id]
	if c then
		return c
	end
	c = {}
	local p = Races.path(race)
	local step = if race.id == "ember" then 120 elseif race.id == "dunes" then 110 else Races.STEP
	local run = 0
	local hairpin: { [number]: boolean } = {}
	if race.id == "ember" then
		-- (The middle point of each hairpin: its leg number ends in .5.)
		local pts = Island.EMBER_ROAD
		local i = Races.EMBER_K
		while i <= #pts do
			local leg = pts[i].leg
			if leg % 1 ~= 0 then
				local j = i
				while j < #pts and pts[j + 1].leg == leg do
					j += 1
				end
				hairpin[(i + j) // 2 - Races.EMBER_K + 1] = true
				i = j + 1
			else
				i += 1
			end
		end
	end
	-- (A hairpin's apex or the finish right after an ordinary checkpoint takes its place.)
	local pinned: { [number]: boolean } = {}
	local function add(pt: { number }, pin: boolean)
		local last = c[#c]
		if last and not pinned[#c] and (pt[1] - last[1]) ^ 2 + (pt[3] - last[3]) ^ 2 < 40 * 40 then
			c[#c] = pt
		else
			table.insert(c, pt)
		end
		pinned[#c] = pin
	end
	for i = 2, #p - 1 do
		run += math.sqrt((p[i][1] - p[i - 1][1]) ^ 2 + (p[i][3] - p[i - 1][3]) ^ 2)
		if run >= step or hairpin[i] then
			add(p[i], hairpin[i] == true)
			run = 0
		end
	end
	add(p[#p], true)
	cps[race.id] = c
	return c
end

-- Where the car is put to start: on the middle line, `back` studs behind the start line, facing
-- along it. Returns its pivot and the way it faces.
function Races.startSpot(race: Race): (number, number, number, number, number)
	local p = Races.path(race)[1]
	local back = 16
	local x, z = p[1] - p[4] * back, p[3] - p[5] * back
	local y = p[2]
	if race.id == "coast" then
		local _, _, ry = Island.alongRoad(Races.COAST_S - back, 0)
		y = ry
	elseif race.id == "dunes" then
		local u, v = Island.frameLocal(Island.DUNES_FRAME, x, z)
		y = Island.duneHeight(u, v)
	end
	return x, y, z, p[4], p[5]
end

-- The start arch's place: the start line's middle and the yaw whose +z runs along the route.
function Races.arch(race: Race): (number, number, number, number)
	local p = Races.path(race)[1]
	return p[1], p[2], p[3], math.atan2(p[4], p[5])
end

-- The road's half width at the arch (its posts stand clear of it).
local HALVES = { coast = Island.ROAD_HALF, ember = Island.EMBER.half, dunes = Island.DUNES.loop.half }
function Races.half(race: Race): number
	return HALVES[race.id]
end

-- The best-time board: beside the start, on the side away from the sea for the coast lap, its
-- face toward the cars waiting on the line. Returns the face's middle and the yaw whose -z (the
-- face) looks back down the route; w, h its face's size.
Races.BOARD = { w = 13, h = 9.5, up = 7.2 }
function Races.board(race: Race): (number, number, number, number)
	local p = Races.path(race)[1]
	local side = if race.id == "coast" then -1 else 1
	-- (Across: the route's right-hand side, t x up.)
	local rx, rz = p[5], -p[4]
	if race.id == "coast" then
		-- The coast road's inland side: against the road's out direction.
		local _, _, _, _, _, nx, nz = Island.alongRoad(Races.COAST_S, 0)
		rx, rz = -nx, -nz
		side = 1
	end
	local off = Races.half(race) + 13
	local x, z = p[1] + rx * side * off - p[4] * 8, p[3] + rz * side * off - p[5] * 8
	local g = Island.sample(x, z).h
	if race.id == "dunes" then
		local u, v = Island.frameLocal(Island.DUNES_FRAME, x, z)
		g = Island.duneHeight(u, v)
	end
	return x, g + Races.BOARD.up, z, math.atan2(p[4], p[5])
end

-- ---- The arches and boards -----------------------------------------------------------------------

local WOOD, WOOD_DARK, ROPE = "#8a6a48", "#5e4630", "#c9a66b"
local FROND = { "#2f8f3a", "#3aa046", "#2a7d34" }

-- The ground's height at world (x, z) (the dunes' own sand where it's theirs).
local function ground(x: number, z: number): number
	if Island.inDunes(x, z) then
		local u, v = Island.frameLocal(Island.DUNES_FRAME, x, z)
		return (Island.duneHeight(u, v))
	end
	return Island.sample(x, z).h
end

-- A glowing start arch over the route, in a frame at the start line (+z along the route, u
-- across, y up from the road's top there): two thick timber posts on stone feet, rope-bound, a
-- flaming torch and a tuft of palm fronds on each; a bamboo beam and the race's name on a board
-- between two more; neon strips down the posts' faces and along the beam in the race's colour;
-- a row of chequered pennants under the board; the chequered start line painted on the road.
-- feet: the ground's height (frame y) under each post's foot, left then right.
local function archPieces(race: Race, span: number, feet: { number }, title: string?, lineY: (number) -> number): { Piece }
	local out: { Piece } = {}
	local box, post = Kit.box, Kit.post
	local H = 17 -- the beam's height over the road
	local glow = race.color
	for i, sd in { -1, 1 } do
		local u = sd * span / 2
		local g = feet[i]
		-- Its stone foot, the post up from it to over the beam, rope bands.
		box(out, "ArchFoot", "Block", u, g + 0.6, 0, 3.6, 2.4, 3.6, "#8f8a80", "Slate", { lod = "both", solid = true })
		box(out, "ArchFootCap", "Block", u, g + 1.95, 0, 3.9, 0.3, 3.9, "#a8a397", "Slate", { lod = "near" })
		post(out, "ArchPost", u, g + 1.8, 0, H + 3.2 - g - 1.8, 2.2, WOOD, "Wood", { lod = "both", solid = true })
		for _, y in { 4.5, 9.5, H - 1.2 } do
			if y > g + 2.6 then
				post(out, "ArchRope", u, y, 0, 0.7, 2.45, ROPE, "Fabric", { lod = "fine" })
			end
		end
		-- The neon strip down the post's face toward the cars coming, and its back.
		for _, f in { -1, 1 } do
			box(out, "ArchGlow", "Block", u, (g + 2.4 + H) / 2, f * 1.12, 0.5, H - g - 2.4, 0.12, glow, "Neon", { lod = "both" })
		end
		-- The torch on top: a cup and a flame that glows after dark.
		local top = H + 3.2
		box(out, "ArchTorchCup", "Cylinder", u, top + 0.5, 0, 1.0, 1.6, 1.6, "#4a3424", "Wood", { lod = "near", rz = HALF_PI })
		box(out, "ArchFlame", "Ball", u, top + 1.5, 0, 1.3, 1.6, 1.3, "#ffb347", "Neon", { lod = "near", lamp = "#ffb347", t = 0.1 })
		-- Fronds fanning out round it.
		for k = 0, 4 do
			local a = k / 5 * math.pi * 2 + sd * 0.4
			local len = 4.2
			Kit.blade(out, "ArchFrond", { u, top + 0.6, 0 }, { u + math.cos(a) * len, top - 0.6, math.sin(a) * len }, 1.1, 0.3, 0, FROND[k % 3 + 1], "Grass", { lod = "near" })
		end
	end
	-- The beams across: bamboo above and below the name board.
	Kit.rod(out, "ArchBeam", { -span / 2, H, 0 }, { span / 2, H, 0 }, 1.1, "#c9a46a", "Wood", { lod = "both" })
	Kit.rod(out, "ArchBeam", { -span / 2, H + 2.6, 0 }, { span / 2, H + 2.6, 0 }, 0.8, "#c9a46a", "Wood", { lod = "near" })
	for k = -3, 3 do
		post(out, "ArchBamboo", k * span / 8, H + 0.4, 0, 1.9, 0.18, WOOD_DARK, "Wood", { lod = "fine" })
	end
	box(out, "ArchGlowBeam", "Block", 0, H - 0.62, 0, span - 2.4, 0.14, 0.5, glow, "Neon", { lod = "both" })
	-- (Hung on the beams' front, toward the cars coming up to the line.)
	box(out, "ArchSign", "Block", 0, H + 1.3, -0.72, math.min(span - 5, #(title or race.name) * 1.25 + 4), 2.3, 0.3, "#163a52", "Wood", {
		lod = "both",
		text = string.upper(title or race.name),
		font = "LuckiestGuy",
		tc = "#ffffff",
		frameEnds = true,
	})
	-- Chequered pennants hanging under the beam.
	local n = math.floor(span / 2.4)
	for k = 0, n - 1 do
		local u = -span / 2 + 2.2 + k * (span - 4.4) / math.max(n - 1, 1)
		box(out, "ArchPennant", "Wedge", u, H - 1.55, 0, 0.06, 1.5, 1.1, if k % 2 == 0 then "#111111" else "#ffffff", "Fabric", { lod = "fine", rx = math.pi, ry = HALF_PI })
	end
	-- The start line across the road, two rows of squares.
	local cols = math.floor((span - 6) / 1.6)
	local w = (span - 6) / cols
	for row = 0, 1 do
		for k = 0, cols - 1 do
			local u = -(span - 6) / 2 + (k + 0.5) * w
			box(out, "StartLine", "Block", u, lineY(u) + 0.04, 0.8 - row * 1.6, w, 0.08, 1.6, if (k + row) % 2 == 0 then "#111111" else "#f4f4f0", "SmoothPlastic", { lod = "near" })
		end
	end
	return Kit.dressSigns(out)
end

-- The best-time board on its two legs (its face's middle at y = BOARD.up over the ground, the
-- face toward -z): a dark panel framed in timber under a header with BEST TIMES and the medal
-- times beside. The names and times themselves are drawn on it by client/IslandRaces.
local function boardPieces(race: Race): { Piece }
	local out: { Piece } = {}
	local box, post = Kit.box, Kit.post
	local B = Races.BOARD
	local y = B.up
	for _, sd in { -1, 1 } do
		-- (Up through the thatch to its ridge: the roof stands on them.)
		post(out, "BoardLeg", sd * (B.w / 2 - 1), -1.2, 0.5, y + B.h / 2 + 5.4, 0.8, WOOD, "Wood", { lod = "both", solid = true })
		box(out, "BoardFoot", "Block", sd * (B.w / 2 - 1), 0, 0.5, 2, 0.6, 2, "#8f8a80", "Slate", { lod = "near" })
	end
	box(out, "BoardPanel", "Block", 0, y, 0.2, B.w, B.h, 0.4, "#13283d", "SmoothPlastic", { lod = "both", solid = true, noFrame = true })
	-- Its timber frame, standing proud of the face.
	for _, sd in { -1, 1 } do
		box(out, "BoardFrame", "Block", sd * (B.w / 2 + 0.3), y, 0.2, 0.6, B.h + 1.2, 0.8, WOOD_DARK, "Wood", { lod = "near" })
		box(out, "BoardFrame", "Block", 0, y + sd * (B.h / 2 + 0.3), 0.2, B.w, 0.6, 0.8, WOOD_DARK, "Wood", { lod = "near" })
	end
	-- The header on top, in the race's colour, and a glowing strip under it.
	box(out, "BoardHead", "Block", 0, y + B.h / 2 + 1.75, 0.2, B.w - 1, 2.3, 0.3, race.color, "Wood", {
		lod = "both",
		text = "BEST TIMES",
		font = "LuckiestGuy",
		tc = "#ffffff",
		both = true,
	})
	box(out, "BoardGlow", "Block", 0, y - B.h / 2 - 0.75, 0.0, B.w - 1, 0.25, 0.2, race.color, "Neon", { lod = "near" })
	-- A little palm-thatch roof over it all.
	for _, f in { -1, 1 } do
		box(out, "BoardThatch", "Block", 0, y + B.h / 2 + 3.6 + 0.2, 0.2 + f * 1.2, B.w + 2.4, 0.3, 2.8, "#c8a25e", "Grass", { lod = "near", rx = f * 0.45 })
	end
	box(out, "BoardRidge", "Cylinder", 0, y + B.h / 2 + 4.25, 0.2, B.w + 2.6, 0.5, 0.5, "#8a6a48", "Wood", { lod = "near" })
	return Kit.dressSigns(out)
end

-- The arches (start, and the hillclimb's finish up at the rim) and boards as spots for client/
-- Farmland and the asset checks.
function Races.spots(_season: string?): { { [string]: any } }
	local out = {}
	local function addArch(race: Race, p: { number }, title: string?)
		local x, y, z = p[1], p[2], p[3]
		local yaw = math.atan2(p[4], p[5])
		local half = Races.half(race)
		local span = (half + 5) * 2
		local feet = {}
		for i, sd in { -1, 1 } do
			-- (Across: frame +u is the yaw's +x.)
			local fx, fz = x + math.cos(yaw) * sd * span / 2, z - math.sin(yaw) * sd * span / 2
			feet[i] = ground(fx, fz) - y
		end
		table.insert(out, {
			x = x,
			y = y + 0.6,
			z = z,
			yaw = yaw,
			kind = "racearch",
			make = function()
				return archPieces(race, span, feet, title, function(u: number): number
					-- (On the dunes the sand rolls across the course: each square on it.)
					if race.id ~= "dunes" then
						return 0
					end
					return ground(x + math.cos(yaw) * u, z - math.sin(yaw) * u) - y + 0.12
				end)
			end,
		})
	end
	for _, race in Races.LIST do
		addArch(race, Races.path(race)[1], nil)
		if race.id == "ember" then
			local p = Races.path(race)
			addArch(race, p[#p], "FINISH")
		end
		local bx, by, bz, yaw = Races.board(race)
		table.insert(out, {
			x = bx,
			y = by - Races.BOARD.up + 0.6,
			z = bz,
			yaw = yaw,
			kind = "raceboard",
			make = function()
				return boardPieces(race)
			end,
		})
	end
	return out
end

-- Whether a race can't be run just now: the Hillclimb, while Mount Ember erupts down its road
-- (shared/Eruption).
function Races.shut(race: Race, unix: number): boolean
	return race.id == "ember" and (shared("Eruption") :: any).shut(unix)
end

return Races
