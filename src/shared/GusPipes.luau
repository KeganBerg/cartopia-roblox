--!strict
-- The Keeper's Pipes: a secret inside the secret sewer under Meridian (shared/Sewer). Kegan,
-- 2026-12-21: "a new pipe system found in the sewers that leads to Gus's quarters", its vent on a
-- wall far from the other secret entrances.
--
-- A rusted vent low on the end wall of the maze's far south corner, cell (0, 10) (ten cells from
-- the drain you climb down and ten from the Catacombs' ossuary gate), pries open (client/GusPipes)
-- onto a riveted duct, then the Water Works' old pressure mains under the city's edge: the pump
-- room, three mains with a big valve at each dead end, an iron stair down, false turns (a fallen
-- main, a flooded one), and a burst main full of scalding steam between the pump room and the
-- keeper's door. Shut all three valves and the steam dies away: through the round hatch is Gus's
-- home down here, lived in for years, with his old Water Works truck in its bay. The secret Side
-- Quest "The Keeper's Pipes" (shared/SideQuests "gus"): the vent, the chalkboard, the pressure run, Gus's door, his chest.
--
-- Everything is plain arithmetic, so tests and preview tools can use it. Pieces are shared/Sewer's
-- world pieces ({ n, s, x, y, z, w, h, d, ry, rz, c, m, ... }), in segments built only near the
-- player (client/GusPipes). Laid out in one frame: a along the maze's -v edge (city -u), l out of
-- the vent's wall into the rock (city -v), y over the sewer's floor; every chamber's floor, wall
-- and opening is a number here.

local env = (getfenv(1) :: any)
local function shared(name: string): any
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local PropDetail = shared("PropDetail")

-- A wooden crate piece p put at (x, y, z) with put (its middle there), with its corner posts and
-- braces (shared/PropDetail) turned with it.
local function crate(put: (any, number, number, number) -> any, p: any, x: number, y: number, z: number)
	put(p, x, y, z)
	local ry = p.ry or 0
	local c, s = math.cos(ry), math.sin(ry)
	for _, t in PropDetail.crate(p.w, p.h, p.d) do
		put({ n = t.n, s = "Block", w = t.w, h = t.h, d = t.d, ry = ry, rz = if t.rz ~= 0 then t.rz else nil, c = PropDetail.POST, m = "Wood" }, x + t.x * c + t.z * s, y + t.y, z - t.x * s + t.z * c)
	end
end
local Sewer = shared("Sewer")
local Metro = shared("Metro")

local GusPipes = {}

type Piece = { [string]: any }

local HALF_PI = math.pi / 2
local hash, shade = Sewer.hash, Sewer.shade

-- The vent's wall: cell (0, 10)'s +j side (shared/Sewer.VENT builds its opening).
GusPipes.CELL = { Sewer.VENT[1], Sewer.VENT[2] }
-- The frame's origin: the end wall's outer face (the side away from the cell), on the vent's middle.
local CU, CV = Sewer.cellCity(Sewer.VENT[1], Sewer.VENT[2])
CV -= Sewer.HALF + 0.5 + 0.5
GusPipes.CU, GusPipes.CV = CU, CV
local Y0 = Sewer.FLOOR

-- A frame writer at frame (a0, l0), turned `rot` from the main frame (0: same axes; HALF_PI: its
-- l runs along the main frame's +a, its a along -l), floor y0 over the sewer's floor.
local function sub(out: { Piece }, a0: number, l0: number, rot: number, y0: number?)
	return Sewer.frame(out, CU - a0, CV - l0, math.pi + rot, Y0 + (y0 or 0))
end

-- Main frame (a, y, l) -> world (x, y, z).
function GusPipes.world(a: number, y: number, l: number): { x: number, y: number, z: number }
	local x, z = Metro.toWorld(CU - a, CV - l)
	return { x = x, y = Y0 + y, z = z }
end
-- World (x, z) -> main frame (a, l).
function GusPipes.toFrame(x: number, z: number): (number, number)
	local u, v = Metro.toCity(x, z)
	return CU - u, CV - v
end

-- ---- Sizes ---------------------------------------------------------------------------------------

GusPipes.R = 4.4 -- a main's inside radius
GusPipes.AXIS = 2.9 -- its middle over its walkway
GusPipes.DOOR_W, GusPipes.DOOR_H = 5.2, 6.4 -- a bulkhead's manway into a main (inside its circle)
GusPipes.DUCT_W, GusPipes.DUCT_H = 6, 7 -- the vent's duct (and the vent's opening in the wall)
GusPipes.DUCT_LEN = 30
GusPipes.LOW = -6 -- the lower mains' walkways (down the iron stair)

-- The rooms ({ a, l } middle, w across a, d along l, h tall, y floor), the mains between them and
-- the stubs that go nowhere. A main: from one room's wall to the next ({ a, l, axis "a"|"l",
-- from, to, y }), its manways in both walls. Kept on this list so the tests can walk it.
export type Room = { id: string, a: number, l: number, w: number, d: number, h: number, y: number, kind: string }
export type Main = { id: string, axis: string, at: number, from: number, to: number, y: number, kind: string? }
GusPipes.ROOMS = {
	{ id = "pump", a = 0, l = 41, w = 22, d = 22, h = 15, y = 0, kind = "pump" },
	{ id = "elbowW", a = -34, l = 41, w = 14, d = 14, h = 10, y = 0, kind = "elbow" },
	{ id = "valve1", a = -34, l = 126, w = 14, d = 14, h = 10, y = 0, kind = "valve" },
	-- (Its floor is the lower mains': the way in is up on a landing, an iron stair down.)
	{ id = "stair", a = 44, l = 44, w = 14, d = 22, h = 19, y = -6, kind = "stair" },
	{ id = "lowJ", a = 44, l = 94, w = 14, d = 14, h = 10, y = -6, kind = "elbow" },
	{ id = "valve2", a = 70, l = 94, w = 14, d = 14, h = 10, y = -6, kind = "valve" },
	{ id = "elbowN", a = 44, l = 152, w = 14, d = 14, h = 10, y = -6, kind = "elbow" },
	{ id = "valve3", a = 0, l = 152, w = 14, d = 14, h = 10, y = -6, kind = "valve" },
	{ id = "home", a = 6, l = 115, w = 48, d = 28, h = 14, y = 0, kind = "home" },
} :: { Room }
local ROOM: { [string]: Room } = {}
for _, r in GusPipes.ROOMS do
	ROOM[r.id] = r
end
GusPipes.ROOM = ROOM

-- (Each main runs from one room's inside wall face to the next's.)
GusPipes.MAINS = {
	-- The pump room to the west elbow, then north to valve I.
	{ id = "w1", axis = "a", at = 41, from = -11, to = -27, y = 0 },
	{ id = "w2", axis = "l", at = -34, from = 48, to = 119, y = 0 },
	-- East: to the stair's landing, then down there north to the low junction, east to valve II,
	-- north to the far elbow and back west to valve III (behind Gus's home).
	{ id = "e1", axis = "a", at = 39, from = 11, to = 37, y = 0 },
	{ id = "e2", axis = "l", at = 44, from = 55, to = 87, y = -6 },
	{ id = "e3", axis = "a", at = 94, from = 51, to = 63, y = -6 },
	{ id = "e4", axis = "l", at = 44, from = 101, to = 145, y = -6 },
	{ id = "e5", axis = "a", at = 152, from = 37, to = 7, y = -6 },
	-- The burst main: the pump room straight to Gus's door (steam till the valves are shut).
	{ id = "burst", axis = "l", at = 0, from = 52, to = 101, y = 0, kind = "burst" },
	-- Going nowhere: a fallen main south of the west elbow, a flooded one west of the low junction.
	{ id = "fallen", axis = "l", at = -34, from = 34, to = 15, y = 0, kind = "fallen" },
	{ id = "flooded", axis = "a", at = 94, from = 37, to = 24, y = -6, kind = "flooded" },
} :: { Main }

-- The three valves (mains I, II and III): their rooms' end walls (away from the way in).
GusPipes.VALVES = { "valve1", "valve2", "valve3" }

-- The pressure run (Kegan's "real challenge" pick, 2026-12-21; server/GusPipes keeps it): each
-- main's wheel is painted its own colour, and Gus's chalkboard in the pump room draws the three
-- colours in the order they must be shut (not I, II, III). Shut one out of turn and the pressure
-- surges: every main springs open again. Once the first is shut, the pressure builds: shut the
-- other two within PRESSURE seconds or they all blow open. Steam jets in the mains puff in turn;
-- step in one and you're scalded back to the pump room (client/GusPipes).
GusPipes.PAINT = { "#2f6fb3", "#e0b020", "#b3261e" } -- main I blue, II yellow, III red
GusPipes.PAINT_NAME = { "blue", "yellow", "red" }
GusPipes.ORDER = { 3, 2, 1 } -- red, yellow, blue
GusPipes.PRESSURE = 60 -- seconds from the first main shut to the last
GusPipes.SHUT_KEY = "gus.shut" -- the quest state the server marks once all three are shut in time
GusPipes.NEAR = 7 -- studs from a valve's wheel to turn it

-- The steam jets: in a main (its id), `d` studs along it from its `from` end, each puffing
-- PERIOD seconds apart (on for ON), a little out of step with the one before.
GusPipes.JETS = {
	{ main = "w2", d = 20 },
	{ main = "w2", d = 46 },
	{ main = "e1", d = 13 },
	{ main = "e2", d = 16 },
	{ main = "e4", d = 13 },
	{ main = "e4", d = 31 },
	{ main = "e5", d = 15 },
}
GusPipes.JET_PERIOD = 3.2
GusPipes.JET_ON = 1.3
GusPipes.JET_WARN = 0.5 -- a hiss and a few wisps this long before it blasts
GusPipes.JET_HALF = 2.2 -- studs along the main either side of the jet that scald

-- A player's run (server/GusPipes keeps one each): the mains shut so far, in turn, and when the
-- first was shut. Turning main k at time now: "shut" (right, more to go), "done" (the third, in
-- time), "already" (shut already: nothing), or "surge" (out of turn, or the minute's up: every
-- main springs open again and the run starts over).
export type Run = { shut: { number }, t0: number? }
function GusPipes.newRun(): Run
	return { shut = {} }
end
function GusPipes.late(run: Run, now: number): boolean
	return run.t0 ~= nil and now > run.t0 + GusPipes.PRESSURE
end
function GusPipes.turn(run: Run, k: number, now: number): string
	if GusPipes.late(run, now) then
		run.shut, run.t0 = {}, nil
		return "surge"
	end
	if table.find(run.shut, k) then
		return "already"
	end
	if k ~= GusPipes.ORDER[#run.shut + 1] then
		run.shut, run.t0 = {}, nil
		return "surge"
	end
	table.insert(run.shut, k)
	if #run.shut == 1 then
		run.t0 = now
	end
	return if #run.shut >= #GusPipes.ORDER then "done" else "shut"
end

-- Jet k at server time t: "on", "warn" or nil.
function GusPipes.jetState(k: number, t: number): string?
	local ph = (t + k * 1.37) % GusPipes.JET_PERIOD
	if ph < GusPipes.JET_ON then
		return "on"
	elseif ph > GusPipes.JET_PERIOD - GusPipes.JET_WARN then
		return "warn"
	end
	return nil
end
-- Where the burst main's steam stands (l), till all three are shut.
GusPipes.STEAM_L = 66
-- The quest's spots: the vent (in the maze cell, by the wall), each valve's room, Gus's chest.
GusPipes.CHEST = { a = -9, l = 126.6 } -- against the home's back wall, by his bed
GusPipes.TRUCK = { a = 21, l = 115 } -- the truck's bay (the home's east end)

-- The home's spots (its frame: room middle; used by the client too).
local HOME = ROOM.home

-- Is (x, y, z) in the pipes or the home? margin: studs further.
local BOX = { a0 = -43, a1 = 79, l0 = -0.5, l1 = 161 }
GusPipes.BOX = BOX
function GusPipes.inside(x: number, y: number, z: number, margin: number?): boolean
	local m = margin or 0
	local f = y - Y0
	if f < GusPipes.LOW - 4 - m or f > 17 + m then
		return false
	end
	local a, l = GusPipes.toFrame(x, z)
	return a > BOX.a0 - m and a < BOX.a1 + m and l > BOX.l0 - m and l < BOX.l1 + m
end

-- Jet k's place in the main frame: (a, l) of its middle, the main's walkway height y, and the
-- main's axis ("a" or "l": the way along it).
local MAIN: { [string]: Main } = {}
for _, m in GusPipes.MAINS do
	MAIN[m.id] = m
end
GusPipes.MAIN = MAIN
function GusPipes.jetAt(k: number): (number, number, number, string)
	local j = GusPipes.JETS[k]
	local m = MAIN[j.main]
	local along = m.from + (if m.to > m.from then 1 else -1) * j.d
	if m.axis == "l" then
		return m.at, along, m.y, "l"
	end
	return along, m.at, m.y, "a"
end

-- Whether (x, y, z) is in jet k's blast (the main's whole bore, JET_HALF either side of it).
function GusPipes.inJet(k: number, x: number, y: number, z: number): boolean
	local ja, jl, jy, axis = GusPipes.jetAt(k)
	local f = y - Y0 - jy
	if f < -1 or f > GusPipes.AXIS + GusPipes.R then
		return false
	end
	local a, l = GusPipes.toFrame(x, z)
	local along, across = if axis == "l" then l - jl else a - ja, if axis == "l" then a - ja else l - jl
	return math.abs(along) < GusPipes.JET_HALF and math.abs(across) < GusPipes.R
end

-- Gus's chalkboard in the pump room (on its east wall, 7.4 along), and Gus's door: the burst
-- main's pump-room end and its home end.
function GusPipes.boardAt(): { x: number, y: number, z: number }
	local r = ROOM.pump
	return GusPipes.world(r.a + r.w / 2 - 3, r.y, r.l + 7.4)
end

-- The quest's step spots (world), in order: the vent (in the cell, a few studs in front of it),
-- Gus's chalkboard, the burst main's mouth in the pump room (once the run's done), Gus's door
-- into his home, and the chest.
function GusPipes.spots(): { { x: number, y: number, z: number } }
	local out = {}
	local vent = GusPipes.world(0, 0, -6)
	table.insert(out, vent)
	table.insert(out, GusPipes.boardAt())
	local b = MAIN.burst
	table.insert(out, GusPipes.world(0, 0, b.from - 4))
	table.insert(out, GusPipes.world(0, HOME.y, b.to + 3))
	table.insert(out, GusPipes.world(GusPipes.CHEST.a, HOME.y, GusPipes.CHEST.l - 3))
	return out
end

-- ---- Looks ---------------------------------------------------------------------------------------

-- Old Water Works iron: rust-brown mains, darker riveted bands, steel walkways; the rooms in the
-- sewer's soot-brown brick, the home warmer.
local IRON, IRON_D, RUST = "#5d3b26", "#3a271b", "#7a4a2a"
local STEEL, STEEL_D = "#4a4f52", "#2f3436"
local BRICK, BRICK_D = "#4f3529", "#3b271e"
local BRASS, BRASS_D = "#a27b3a", "#6e5224"
local LAMP = "#ffc98a"
GusPipes.LAMP = LAMP

-- ---- Pieces --------------------------------------------------------------------------------------

-- A main `len` long round the frame's l = 0, its walkway at y = 0: iron slats round the circle,
-- riveted bands, a diamond-plate walkway across its bottom, Gus's work lights on a cable along its
-- top, grime. (Its walkway stops a stud short each end: the rooms' floors reach under their walls.)
-- `kind`: nil, "burst", "fallen" or "flooded" (a foot of black water over the walkway); `lights`:
-- how many work lights (0 for none).
local function main(put: any, len: number, seed: number, kind: string?, lights: number?)
	local R, C = GusPipes.R, GusPipes.AXIS
	local N = 12
	local RS = R + 0.5
	local slat = 2 * RS * math.sin(math.pi / N) + 0.32
	for k = 0, N - 1 do
		local phi = (k + 0.5) * 2 * math.pi / N
		local tone = 0.86 + 0.24 * hash(seed, k)
		put({ n = "Main", s = "Block", w = slat, h = 1, d = len - 0.1, rz = phi - HALF_PI, c = shade(IRON, tone), m = "CorrodedMetal", solid = true, wall = true }, RS * math.cos(phi), C + RS * math.sin(phi), 0)
	end
	-- Riveted bands every ~9 studs (inside the bore, a hair proud of the slats; none under the
	-- walkway, where nobody sees them).
	local bands = math.max(1, math.floor(len / 9))
	local RB = R - 0.1
	local bw = 2 * RB * math.sin(math.pi / N) + 0.06
	for b = 1, bands do
		local l = -len / 2 + (b - 0.5) * len / bands
		for k = 0, N - 1 do
			local phi = (k + 0.5) * 2 * math.pi / N
			if C + RB * math.sin(phi) > 0.6 then
				put({ n = "Band", s = "Block", w = bw, h = 0.2, d = 0.7, rz = phi - HALF_PI, c = IRON_D, m = "Metal" }, RB * math.cos(phi), C + RB * math.sin(phi), l)
			end
		end
	end
	-- The walkway: diamond plate across the bore's bottom, an angle-iron kerb each side.
	local half = math.sqrt(R * R - C * C) + 0.3
	local wl = len - 1.9
	put({ n = "Walkway", s = "Block", w = half * 2, h = 0.4, d = wl, c = STEEL, m = "DiamondPlate", solid = true }, 0, -0.2, 0)
	for _, sd in { -1, 1 } do
		put({ n = "Kerb", s = "Block", w = 0.3, h = 0.45, d = wl, c = STEEL_D, m = "Metal" }, sd * (half - 0.5), 0.12, 0)
	end
	-- Rust and wet down the sides.
	for k = 1, 3 do
		local sd = if hash(seed, 20 + k) < 0.5 then -1 else 1
		local l = (hash(seed, 30 + k) - 0.5) * (len - 5)
		-- (Flat on one of the slats' faces, 15 or 45 degrees up the side.)
		local phi = if hash(seed, 40 + k) < 0.5 then math.pi / 12 else math.pi / 4
		local RR = R - 0.02 * k
		put({ n = "Rust", s = "Block", w = 0.05, h = 1.4 + hash(seed, 50 + k) * 1.0, d = 0.8 + hash(seed, 60 + k) * 1.4, rz = sd * phi, c = if k == 2 then "#8a4f22" else "#2d241a", m = "CorrodedMetal" }, sd * RR * math.cos(phi), C + RR * math.sin(phi), l)
	end
	-- Puddles on the walkway, drips off the crown.
	if kind ~= "flooded" then
		for k = 1, if hash(seed, 70) < 0.5 then 1 else 2 do
			local r = 0.8 + hash(seed, 71 + k) * 0.8
			put({ n = "Puddle", s = "Cylinder", w = 0.04, h = r * 1.5, d = r, rz = HALF_PI, ry = hash(seed, 75 + k) * 3, c = "#1b2520", m = "Glass", t = 0.3 }, (hash(seed, 80 + k) - 0.5) * 2.4, 0.02, (hash(seed, 85 + k) - 0.5) * (len - 4))
		end
	end
	put({ n = "Drips", s = "Block", w = 3, h = 0.2, d = len * 0.8, c = "#000000", t = 1, fx = "drip" }, 0, C + R - 0.9, 0)
	-- Gus's work lights: a cable along the crown, a caged bulb on a drop every ~13 studs.
	local n = lights or math.max(1, math.floor(len / 13))
	if n > 0 then
		local top = C + R - 0.15
		put({ n = "Cable", s = "Cylinder", w = len - 0.6, h = 0.14, d = 0.14, ry = HALF_PI, c = "#1b1b1b", m = "Plastic" }, 0.9, top - 0.1, 0)
		for k = 1, n do
			local l = -len / 2 + (k - 0.5) * len / n
			local dead = kind == "fallen" or kind == "flooded"
			put({ n = "Drop", s = "Block", w = 0.08, h = 0.62, d = 0.08, c = "#1b1b1b", m = "Plastic" }, 0.9, top - 0.45, l)
			put({ n = "Socket", s = "Cylinder", w = 0.3, h = 0.3, d = 0.3, rz = HALF_PI, c = "#2a2a2a", m = "Metal" }, 0.9, top - 0.9, l)
			put({ n = "Bulb", s = "Ball", w = 0.34, h = 0.42, d = 0.34, c = if dead then "#5a4a3a" else LAMP, m = if dead then "Glass" else "Neon", lamp = if dead then nil else { colour = LAMP, range = 16, brightness = 0.85, flicker = hash(seed, 90 + k) < 0.25 } }, 0.9, top - 1.25, l)
			for q = 0, 1 do
				put({ n = "Guard", s = "Block", w = 0.05, h = 0.6, d = 0.5, ry = q * HALF_PI, c = "#2a2a2a", m = "Metal" }, 0.9, top - 1.25, l)
			end
		end
	end
	if kind == "flooded" then
		-- Black water a foot over the walkway, scum drifting, a sunken barrel, mist.
		put({ n = "Water", s = "Block", w = half * 2 + 0.6, h = 0.8, d = len - 0.4, c = "#1c2b27", m = "Glass", t = 0.08 }, 0, 0.4, 0)
		for k = 1, 3 do
			local r = 0.4 + hash(seed, 100 + k) * 0.5
			local l = (hash(seed, 110 + k) - 0.5) * len
			put({ n = "Scum", s = "Cylinder", w = 0.03, h = r * 1.5, d = r, rz = HALF_PI, ry = hash(seed, 120 + k) * 3, c = "#4d5634", m = "Fabric", drift = { len = len, l = l } }, (hash(seed, 130 + k) - 0.5) * 3, 0.82, l)
		end
		put({ n = "Barrel", s = "Cylinder", w = 2.4, h = 2.0, d = 2.0, rz = 0.35, c = "#2e5e3a", m = "Metal" }, -1.7, 0.7, 0)
		put({ n = "Mist", s = "Block", w = 5, h = 0.4, d = len, c = "#000000", t = 1, fx = "mist" }, 0, 1.1, 0)
	end
end
GusPipes.main = main

-- The flat bulkhead in a room's wall where a main comes in, its manway (a door inside the bore's
-- circle) framed in riveted iron, a bolted flange ring round the main's mouth on the room's face.
-- In a frame whose l runs along the main toward the room (+l: into the room), the wall's middle at
-- l = 0, y = 0 the main's walkway. (The room's floor runs under it: no sill of its own.)
local function manway(put: any)
	local R, C = GusPipes.R, GusPipes.AXIS
	local DW, DH = GusPipes.DOOR_W, GusPipes.DOOR_H
	local side = R + 1.2
	local top = C + R + 1.2
	for _, e in { -1, 1 } do
		put({ n = "Bulkhead", s = "Block", w = side - DW / 2, h = top + 0.4, d = 0.6, c = STEEL, m = "Metal", solid = true, wall = true }, e * (DW / 2 + (side - DW / 2) / 2), (top - 0.4) / 2, 0)
	end
	put({ n = "Bulkhead", s = "Block", w = DW, h = top - DH, d = 0.6, c = STEEL, m = "Metal", solid = true, wall = true }, 0, (DH + top) / 2, 0)
	-- The manway's frame on both faces.
	for _, f in { -1, 1 } do
		local l = f * 0.37
		for _, e in { -1, 1 } do
			put({ n = "Frame", s = "Block", w = 0.45, h = DH + 0.2, d = 0.14, c = STEEL_D, m = "Metal" }, e * (DW / 2 + 0.22), (DH + 0.2) / 2, l)
		end
		put({ n = "Frame", s = "Block", w = DW + 0.9, h = 0.45, d = 0.14, c = STEEL_D, m = "Metal" }, 0, DH + 0.22, l)
	end
	-- The flange ring and its bolts, on the room's face.
	local RF = R + 0.75
	local N = 12
	local bw = 2 * RF * math.sin(math.pi / N) + 0.08
	for k = 0, N - 1 do
		local phi = (k + 0.5) * 2 * math.pi / N
		local y = C + RF * math.sin(phi)
		if y > 0.25 then
			put({ n = "Flange", s = "Block", w = bw, h = 0.5, d = 0.36, rz = phi - HALF_PI, c = IRON_D, m = "CorrodedMetal" }, RF * math.cos(phi), y, 0.48)
			if k % 2 == 0 then
				put({ n = "Bolt", s = "Ball", w = 0.28, h = 0.28, d = 0.28, c = BRASS_D, m = "Metal" }, RF * math.cos(phi), y, 0.68)
			end
		end
	end
end

-- A brass plate (its words toward +l when `into` is 1, -l when -1) with two rivets.
local function plate(put: any, a: number, y: number, l: number, into: number, text: string, w: number?)
	local pw = w or 4.4
	put({ n = "Plate", s = "Block", w = pw, h = 1.1, d = 0.12, c = BRASS, m = "Metal" }, a, y, l)
	-- (The words on a clear sheet just proud of it, narrower than the plate: clear of the rivets.)
	put({ n = "PlateText", s = "Block", w = pw - 1.0, h = 1.1, d = 0.02, c = "#000000", t = 1, text = text, textFace = if into > 0 then "Back" else "Front", tc = "#3a2a10" }, a, y, l + into * 0.08)
	for _, e in { -1, 1 } do
		put({ n = "Rivet", s = "Ball", w = 0.18, h = 0.18, d = 0.18, c = BRASS_D, m = "Metal" }, a + e * (pw / 2 - 0.25), y, l + into * 0.08)
	end
end
GusPipes.plate = plate

-- An old caged bulkhead light on a wall whose face is at l = 0 (+l into the room).
local function wallLamp(put: any, a: number, y: number, flicker: boolean?, colour: string?, range: number?)
	local col = colour or LAMP
	put({ n = "LampBase", s = "Block", w = 0.9, h = 1.3, d = 0.24, c = STEEL_D, m = "Metal" }, a, y + 0.25, 0.12)
	put({ n = "LampArm", s = "Block", w = 0.22, h = 0.22, d = 0.66, c = STEEL_D, m = "Metal" }, a, y + 0.55, 0.57)
	put({ n = "LampHood", s = "Cylinder", w = 0.2, h = 1.1, d = 1.1, rz = HALF_PI, c = STEEL_D, m = "Metal" }, a, y + 0.5, 1.0)
	put({ n = "LampGlass", s = "Ball", w = 0.8, h = 0.8, d = 0.8, c = shade(col, 0.85), m = "Glass", t = 0.45 }, a, y, 1.0)
	put({ n = "Bulb", s = "Ball", w = 0.34, h = 0.34, d = 0.34, c = col, m = "Neon", lamp = { colour = col, range = range or 22, brightness = 1.5, flicker = flicker == true } }, a, y + 0.02, 1.0)
	for k = 0, 1 do
		put({ n = "LampCage", s = "Block", w = 0.06, h = 0.84, d = 0.88, ry = k * HALF_PI, c = STEEL_D, m = "Metal" }, a, y - 0.02, 1.0)
	end
end
GusPipes.wallLamp = wallLamp

-- A pendant light hanging from a ceiling at height h over (a, l): chain, hood, globe, bulb.
local function pendant(put: any, a: number, l: number, h: number, drop: number, flicker: boolean?)
	local y = h - drop
	put({ n = "Chain", s = "Block", w = 0.1, h = drop - 0.7, d = 0.1, c = STEEL_D, m = "Metal" }, a, h - (drop - 0.7) / 2, l)
	put({ n = "LampHood", s = "Cylinder", w = 0.3, h = 1.6, d = 1.6, rz = HALF_PI, c = STEEL_D, m = "Metal" }, a, y + 0.55, l)
	put({ n = "LampGlass", s = "Ball", w = 0.8, h = 0.8, d = 0.8, c = shade(LAMP, 0.85), m = "Glass", t = 0.45 }, a, y, l)
	put({ n = "Bulb", s = "Ball", w = 0.36, h = 0.36, d = 0.36, c = LAMP, m = "Neon", lamp = { colour = LAMP, range = 22, brightness = 1.4, flicker = flicker == true } }, a, y + 0.03, l)
end

-- A pressure gauge on a wall whose face is at l = 0 (+l into the room): a brass-rimmed white
-- dial with a red sector, its needle at `k` (0 to 1: nothing to the red).
local function gauge(put: any, a: number, y: number, k: number, size: number?)
	local s = size or 1
	put({ n = "GaugeStem", s = "Cylinder", w = 0.6 * s, h = 0.22 * s, d = 0.22 * s, ry = HALF_PI, c = BRASS_D, m = "Metal" }, a, y, 0.3 * s)
	put({ n = "GaugeRim", s = "Cylinder", w = 0.2 * s, h = 1.3 * s, d = 1.3 * s, ry = HALF_PI, c = BRASS, m = "Metal" }, a, y, 0.7 * s)
	put({ n = "GaugeFace", s = "Cylinder", w = 0.04 * s, h = 1.1 * s, d = 1.1 * s, ry = HALF_PI, c = "#ece4cc", m = "SmoothPlastic" }, a, y, 0.81 * s)
	put({ n = "GaugeRed", s = "Block", w = 0.3 * s, h = 0.14 * s, d = 0.02 * s, rz = -0.7, c = "#b3261e", m = "SmoothPlastic" }, a + 0.3 * s, y + 0.24 * s, 0.84 * s)
	local ang = math.rad(225) - k * math.rad(270) -- lower left round to lower right
	put({ n = "Needle", s = "Block", w = 0.44 * s, h = 0.06 * s, d = 0.03 * s, rz = ang, c = "#1b1b1b", m = "SmoothPlastic" }, a + math.cos(ang) * 0.2 * s, y + math.sin(ang) * 0.2 * s, 0.86 * s)
	put({ n = "GaugePin", s = "Cylinder", w = 0.05 * s, h = 0.12 * s, d = 0.12 * s, ry = HALF_PI, c = "#1b1b1b", m = "Metal" }, a, y, 0.88 * s)
end
GusPipes.gauge = gauge

export type Open = { side: string, at: number, y: number, kind: string }
local TURN = { s = 0, n = math.pi, w = HALF_PI, e = -HALF_PI }
local OPPOSITE = { s = "n", n = "s", w = "e", e = "w" }
-- A writer on a room's wall `side` (its face at l = 0, +l into the room, a along the wall: left to
-- right seen from inside), at `along` from the wall's middle.
local function onWall(out: { Piece }, r: Room, side: string, along: number?, y: number?)
	local hw, hd = r.w / 2, r.d / 2
	local t = along or 0
	-- (Seen from inside: the s wall's a runs +a; n's -a; w's -l... see TURN.)
	local a, l
	if side == "s" then
		a, l = r.a + t, r.l - hd
	elseif side == "n" then
		a, l = r.a - t, r.l + hd
	elseif side == "w" then
		a, l = r.a - hw, r.l - t
	else
		a, l = r.a + hw, r.l + t
	end
	return sub(out, a, l, TURN[side], r.y + (y or 0))
end
GusPipes.onWall = onWall

-- A room in its own frame (middle a = l = 0, floor y = 0): floor, ceiling, four walls (brick, or
-- riveted steel for the small iron rooms) with their openings cut, piers in the corners, ceiling
-- beams, a damp band.
local function room(put: any, r: Room, opens: { Open }, look: string)
	local hw, hd, h = r.w / 2, r.d / 2, r.h
	local wall = if look == "iron" then STEEL else BRICK
	local wm = if look == "iron" then "Metal" else "Brick"
	put({ n = "Floor", s = "Block", w = r.w + 1.9, h = 2, d = r.d + 1.9, c = if look == "iron" then STEEL else "#4b4943", m = if look == "iron" then "DiamondPlate" else "Concrete", solid = true }, 0, -1, 0)
	put({ n = "Ceiling", s = "Block", w = r.w + 1.9, h = 1, d = r.d + 1.9, c = shade(wall, 0.85), m = wm, solid = true, wall = true }, 0, h + 0.5, 0)
	local walls: { [string]: any } = {
		s = { a = 0, l = -hd - 0.5, len = r.w + 2, along = "a", into = 1 },
		n = { a = 0, l = hd + 0.5, len = r.w + 2, along = "a", into = -1 },
		w = { a = -hw - 0.5, l = 0, len = r.d, along = "l", into = 1 },
		e = { a = hw + 0.5, l = 0, len = r.d, along = "l", into = -1 },
	}
	for side, wd in walls do
		local spans = {}
		for _, o in opens do
			if o.side == side then
				local ow = if o.kind == "duct" then GusPipes.DUCT_W else (GusPipes.R + 1.2) * 2
				local oh = if o.kind == "duct" then GusPipes.DUCT_H else GusPipes.AXIS + GusPipes.R + 1.2
				local at = o.at
				table.insert(spans, { at - ow / 2, at + ow / 2, o.y + oh, o.y })
			end
		end
		table.sort(spans, function(x, y)
			return x[1] < y[1]
		end)
		local function block(x0: number, x1: number, y0: number, y1: number)
			-- (Floor and ceiling stop a shade inside the walls; a piece wholly in the floor is left out.)
			y0 = math.max(y0, -1.9)
			if x1 - x0 < 0.05 or y1 - y0 < 0.05 or y1 <= 0.01 then
				return
			end
			local mid, len = (x0 + x1) / 2, x1 - x0
			if wd.along == "a" then
				put({ n = "Wall", s = "Block", w = len, h = y1 - y0, d = 1, c = wall, m = wm, solid = true, wall = true }, wd.a + mid, (y0 + y1) / 2, wd.l)
			else
				put({ n = "Wall", s = "Block", w = 1, h = y1 - y0, d = len, c = wall, m = wm, solid = true, wall = true }, wd.a, (y0 + y1) / 2, wd.l + mid)
			end
		end
		local x = -wd.len / 2
		for _, sp in spans do
			block(x, sp[1], -2, h)
			block(sp[1], sp[2], sp[3], h)
			block(sp[1], sp[2], -2, sp[4])
			x = sp[2]
		end
		block(x, wd.len / 2, -2, h)
		-- Riveted plate seams up the small iron rooms' walls (clear of the openings), one along
		-- under the ceiling.
		if look == "iron" then
			local inset = wd.into * 0.56
			local x0 = -wd.len / 2 + (if wd.along == "a" then 2.2 else 1.2) + 1.2
			for sx = x0, wd.len / 2 - 2.2, 3.4 do
				local clear = true
				for _, sp in spans do
					if sx > sp[1] - 0.4 and sx < sp[2] + 0.4 then
						clear = false
					end
				end
				if clear then
					if wd.along == "a" then
						put({ n = "Seam", s = "Block", w = 0.18, h = h - 1.6, d = 0.12, c = STEEL_D, m = "Metal" }, wd.a + sx, (h - 1.6) / 2 + 0.2, wd.l + inset)
					else
						put({ n = "Seam", s = "Block", w = 0.12, h = h - 1.6, d = 0.18, c = STEEL_D, m = "Metal" }, wd.a + inset, (h - 1.6) / 2 + 0.2, wd.l + sx)
					end
				end
			end
			-- (Broken round each opening: its plate hangs there.)
			local edge = if wd.along == "a" then 2.2 else 1.2
			local cuts = { { -wd.len / 2 + edge, 0 } }
			for _, sp in spans do
				cuts[#cuts][2] = sp[1] - 0.4
				table.insert(cuts, { sp[2] + 0.4, 0 })
			end
			cuts[#cuts][2] = wd.len / 2 - edge
			for _, cut in cuts do
				local c0, c1 = cut[1], cut[2]
				if c1 - c0 > 0.6 then
					local cm, sl = (c0 + c1) / 2, c1 - c0
					if wd.along == "a" then
						put({ n = "Seam", s = "Block", w = sl, h = 0.18, d = 0.12, c = STEEL_D, m = "Metal" }, wd.a + cm, h - 1.2, wd.l + inset)
					else
						put({ n = "Seam", s = "Block", w = 0.12, h = 0.18, d = sl, c = STEEL_D, m = "Metal" }, wd.a + inset, h - 1.2, wd.l + cm)
					end
				end
			end
		end
		-- A damp band low along it, clear of the openings and the piers.
		local dx = -wd.len / 2 + (if wd.along == "a" then 2.2 else 1.2)
		local bands = {}
		for _, sp in spans do
			if sp[4] < 0.5 then
				table.insert(bands, { dx, sp[1] - 0.3 })
				dx = sp[2] + 0.3
			end
		end
		table.insert(bands, { dx, wd.len / 2 - (if wd.along == "a" then 2.2 else 1.2) })
		for _, b in bands do
			if b[2] - b[1] > 0.8 then
				local mid, len = (b[1] + b[2]) / 2, b[2] - b[1]
				if wd.along == "a" then
					put({ n = "Damp", s = "Block", w = len, h = 1.0, d = 0.1, c = shade(wall, 0.55), m = wm }, wd.a + mid, 0.5, wd.l + wd.into * 0.55)
				else
					put({ n = "Damp", s = "Block", w = 0.1, h = 1.0, d = len, c = shade(wall, 0.55), m = wm }, wd.a + wd.into * 0.55, 0.5, wd.l + mid)
				end
			end
		end
	end
	for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		put({ n = "Pier", s = "Block", w = 1.2, h = h, d = 1.2, c = if look == "iron" then STEEL_D else BRICK_D, m = wm, solid = true }, c[1] * (hw - 0.6), h / 2, c[2] * (hd - 0.6))
	end
	-- (Never one across the middle: the side walls' plates sit there over the manways.)
	local beams = math.max(2, math.floor(r.d / 8 + 0.5))
	for b = 1, beams do
		local l = -hd + (b - 0.5) * r.d / beams
		put({ n = "Beam", s = "Block", w = r.w, h = 0.9, d = 0.7, c = STEEL_D, m = "Metal" }, 0, h - 0.45, l)
	end
end

-- A valve on a room's end wall (writer on that wall, +l into the room): the main out of the wall
-- into a body between bolted flanges, a bonnet, the stem out to a big red wheel (client/GusPipes
-- spins the Wheel* pieces round WheelHub's middle), a gauge, its number plate, a relief pipe whose
-- steam (client) stops once it's shut, a lamp over it.
local function valveWall(put: any, k: number)
	local y = 3.6
	put({ n = "ValveMain", s = "Cylinder", w = 11, h = 1.9, d = 1.9, c = RUST, m = "CorrodedMetal" }, 0, y, 1.15)
	for _, e in { -1, 1 } do
		put({ n = "Clamp", s = "Block", w = 0.5, h = 2.3, d = 0.4, c = STEEL_D, m = "Metal" }, e * 4.6, y, 0.2)
		put({ n = "Flange", s = "Cylinder", w = 0.4, h = 3.0, d = 3.0, c = "#5a3328", m = "Metal" }, e * 1.5, y, 1.15)
		for b = 0, 3 do
			local ang = b * HALF_PI + math.pi / 4
			put({ n = "Bolt", s = "Ball", w = 0.3, h = 0.3, d = 0.3, c = "#c9a23a", m = "Metal" }, e * 1.75, y + math.cos(ang) * 1.15, 1.15 + math.sin(ang) * 1.15)
		end
	end
	put({ n = "ValveBody", s = "Block", w = 2.6, h = 2.5, d = 2.5, c = "#8a3a2a", m = "Metal" }, 0, y, 1.3)
	-- (Its paint: a band round the body, the wheel's colour, so the chalkboard's order reads.)
	for _, e in { -1, 1 } do
		put({ n = "PaintBand", s = "Block", w = 0.4, h = 2.56, d = 2.56, c = GusPipes.PAINT[k], m = "Metal" }, e * 1.0, y, 1.3)
	end
	put({ n = "Bonnet", s = "Block", w = 1.4, h = 1.4, d = 1.2, c = "#6e2e22", m = "Metal" }, 0, y, 3.1)
	put({ n = "Stem", s = "Cylinder", w = 1.5, h = 0.5, d = 0.5, ry = HALF_PI, c = "#6b6f72", m = "Metal" }, 0, y, 4.4)
	local wl = 5.1
	local RW = 1.5
	for b = 0, 11 do
		local th = b * math.pi / 6
		put({ n = "WheelRim", s = "Block", w = 0.84, h = 0.24, d = 0.24, rz = th + HALF_PI, c = GusPipes.PAINT[k], m = "CorrodedMetal" }, math.cos(th) * RW, y + math.sin(th) * RW, wl)
	end
	for b = 0, 2 do
		put({ n = "WheelSpoke", s = "Block", w = RW * 2, h = 0.16, d = 0.16, rz = b * math.pi / 3, c = shade(GusPipes.PAINT[k], 0.72), m = "CorrodedMetal" }, 0, y, wl)
	end
	put({ n = "WheelHub", s = "Cylinder", w = 0.5, h = 0.7, d = 0.7, ry = HALF_PI, c = "#2f3436", m = "Metal" }, 0, y, wl)
	put({ n = "WheelKnob", s = "Cylinder", w = 0.7, h = 0.3, d = 0.3, ry = HALF_PI, c = "#1b1b1b", m = "Metal" }, RW * math.cos(0.5), y + RW * math.sin(0.5), wl + 0.45)
	local names = { "I", "II", "III" }
	plate(put, 0, 7.0, 0.1, 1, `MAIN {names[k]}`, 3.6)
	gauge(put, 3.6, 5.4, 0.92)
	put({ n = "Relief", s = "Cylinder", w = 4.4, h = 0.6, d = 0.6, rz = HALF_PI, c = "#6b4227", m = "CorrodedMetal" }, -3.6, 4.6 + 0.2, 0.5)
	put({ n = "ReliefElbow", s = "Ball", w = 0.66, h = 0.66, d = 0.66, c = "#6b4227", m = "CorrodedMetal" }, -3.6, 7.0, 0.5)
	put({ n = "ReliefMouth", s = "Cylinder", w = 0.7, h = 0.72, d = 0.72, ry = HALF_PI, c = "#4a2e1c", m = "CorrodedMetal" }, -3.6, 7.0, 0.95)
	put({ n = "ReliefSteam", s = "Block", w = 0.4, h = 0.4, d = 0.4, c = "#000000", t = 1, steam = "relief", valve = k }, -3.6, 7.0, 1.5)
	wallLamp(put, 0, 8.6, false)
end

-- The vent's duct: riveted steel plate from the wall's outer face (l = 0) to the pump room's south
-- wall's outer face: floor, walls, roof, seams with rivet rows, rust runs, scrapes where Gus dragged
-- things in, a bare bulb on its flex half way, a dust draft drifting out toward the maze, chalk.
local function duct(put: any)
	local W, H = GusPipes.DUCT_W, GusPipes.DUCT_H
	local L = ROOM.pump.l - ROOM.pump.d / 2 - 1
	local l0 = L / 2
	put({ n = "DuctFloor", s = "Block", w = W + 1.2, h = 1, d = L, c = STEEL, m = "DiamondPlate", solid = true }, 0, -0.5, l0)
	put({ n = "DuctRoof", s = "Block", w = W + 1.2, h = 0.6, d = L, c = STEEL, m = "Metal", solid = true, wall = true }, 0, H + 0.3, l0)
	for _, sd in { -1, 1 } do
		put({ n = "DuctWall", s = "Block", w = 0.6, h = H, d = L, c = STEEL, m = "Metal", solid = true, wall = true }, sd * (W / 2 + 0.3), H / 2, l0)
		put({ n = "Damp", s = "Block", w = 0.06, h = 0.8, d = L - 0.6, c = "#2a2d2b", m = "Metal" }, sd * (W / 2 - 0.03), 0.4, l0)
	end
	for k = 1, math.floor(L / 5) do
		local l = k * 5 - 1
		for _, sd in { -1, 1 } do
			put({ n = "Seam", s = "Block", w = 0.16, h = H - 0.16, d = 0.4, c = STEEL_D, m = "Metal" }, sd * (W / 2 - 0.08), (H - 0.16) / 2, l)
			for q = 0, 3 do
				put({ n = "Rivet", s = "Ball", w = 0.18, h = 0.18, d = 0.18, c = STEEL_D, m = "Metal" }, sd * (W / 2 - 0.1), 0.9 + q * 1.7, l + 0.4)
			end
		end
		put({ n = "Seam", s = "Block", w = W, h = 0.16, d = 0.4, c = STEEL_D, m = "Metal" }, 0, H - 0.08, l)
	end
	for k = 1, 4 do
		local sd = if k % 2 == 0 then -1 else 1
		local l = 3 + hash(5, k) * (L - 6)
		put({ n = "Rust", s = "Block", w = 0.05, h = 1.6 + hash(6, k) * 1.6, d = 0.6 + hash(7, k), c = if k == 3 then "#7a4a2a" else "#3a2c20", m = "CorrodedMetal" }, sd * (W / 2 - 0.02), H - 1.0 - (1.6 + hash(6, k) * 1.6) / 2, l)
	end
	for _, sc in { { -0.4, 6 }, { 0.5, 6.6 }, { 0, 20 } } do
		put({ n = "Scrape", s = "Block", w = 0.12, h = 0.02, d = 3.4, ry = sc[1] * 0.2, c = "#6e7275", m = "Metal" }, sc[1], 0.01, sc[2])
	end
	put({ n = "Puddle", s = "Cylinder", w = 0.04, h = 2.4, d = 1.6, rz = HALF_PI, ry = 0.4, c = "#1b2520", m = "Glass", t = 0.3 }, 1.2, 0.02, 13)
	-- Crates Gus stacked by the wall, his old lantern.
	crate(put, { n = "Crate", s = "Block", w = 1.8, h = 1.4, d = 1.6, ry = 0.12, c = "#6d4f33", m = "WoodPlanks", solid = true }, -1.9, 0.7, 23)
	crate(put, { n = "Crate", s = "Block", w = 1.2, h = 1.0, d = 1.2, ry = -0.25, c = "#7a5a3a", m = "WoodPlanks" }, -2.0, 1.9, 23.1)
	put({ n = "Lantern", s = "Block", w = 0.6, h = 0.8, d = 0.6, c = "#2f3436", m = "Metal" }, 2.3, 0.4, 25)
	put({ n = "LanternTop", s = "Wedge", w = 0.6, h = 0.3, d = 0.6, c = "#2f3436", m = "Metal" }, 2.3, 0.95, 25)
	put({ n = "LanternGlass", s = "Block", w = 0.66, h = 0.5, d = 0.66, c = "#d9b36a", m = "Glass", t = 0.4 }, 2.3, 0.42, 25)
	-- The bare bulb on its flex.
	put({ n = "Flex", s = "Block", w = 0.06, h = 1.4, d = 0.06, c = "#1b1b1b", m = "Plastic" }, 0, H - 0.7, 14.5)
	put({ n = "Socket", s = "Cylinder", w = 0.3, h = 0.28, d = 0.28, rz = HALF_PI, c = "#2a2a2a", m = "Metal" }, 0, H - 1.55, 14.5)
	put({ n = "Bulb", s = "Ball", w = 0.34, h = 0.42, d = 0.34, c = LAMP, m = "Neon", lamp = { colour = LAMP, range = 16, brightness = 0.8, flicker = true } }, 0, H - 1.9, 14.5)
	put({ n = "Draft", s = "Block", w = W - 1, h = 3, d = L - 4, c = "#000000", t = 1, fx = "draft" }, 0, 2.5, l0)
	put({ n = "Chalk", s = "Block", w = 0.05, h = 1.4, d = 3.6, c = "#000000", t = 1, text = "G. HOME", textFace = "Left", tc = "#d8d4c4", font = "hand" }, W / 2 - 0.03, 4.4, 4.5)
end

-- The pump room (its own frame): the Water Works' old beam pump in the south-west corner (stone
-- bed, cylinder, column, rocking beam, flywheel), the header main across the ceiling with drops,
-- gauges and plates by each way on, Gus's chalkboard, coal, a bench with oil cans, a floor drain.
local function pumpRoom(out: { Piece }, put: any, r: Room)
	local hw, hd = r.w / 2, r.d / 2
	-- The pump, its cylinder lying along a, the beam over it on a column, the flywheel in front.
	local pa, pl = -6.4, -8.2
	put({ n = "PumpBed", s = "Block", w = 6.4, h = 1.2, d = 4.4, c = "#5f5a52", m = "Concrete", solid = true }, pa, 0.6, pl)
	put({ n = "PumpCyl", s = "Cylinder", w = 4.2, h = 2.6, d = 2.6, c = "#3a4a3a", m = "Metal", solid = true }, pa + 0.6, 2.5, pl)
	for _, e in { -1, 1 } do
		put({ n = "CylEnd", s = "Cylinder", w = 0.36, h = 3.1, d = 3.1, c = "#2a3a2a", m = "Metal" }, pa + 0.6 + e * 2.1, 2.5, pl)
	end
	put({ n = "Column", s = "Block", w = 0.9, h = 7.8 - 1.2, d = 0.9, c = "#2f3a2f", m = "Metal", solid = true }, pa - 2.6, 1.2 + (7.8 - 1.2) / 2, pl)
	put({ n = "RockBeam", s = "Block", w = 8.4, h = 0.8, d = 0.6, c = "#3a4a3a", m = "Metal" }, pa + 0.4, 8.2, pl)
	put({ n = "Rod", s = "Block", w = 0.3, h = 4.0, d = 0.3, c = "#6b6f72", m = "Metal" }, pa + 2.6, 5.8, pl)
	put({ n = "Crosshead", s = "Block", w = 0.8, h = 0.5, d = 0.8, c = "#6b6f72", m = "Metal" }, pa + 2.6, 4.0, pl)
	-- The flywheel: in the a-y plane, standing on the floor in front of the bed (axle along l).
	local fa, fl, fy, FR = pa, pl + 3.3, 2.6, 2.3
	for k = 0, 15 do
		local th = k * math.pi / 8
		put({ n = "FlyRim", s = "Block", w = 2 * FR * math.sin(math.pi / 16) + 0.3, h = 0.5, d = 0.7, rz = th + HALF_PI, c = "#2b2b2b", m = "Metal" }, fa + math.cos(th) * FR, fy + math.sin(th) * FR, fl)
	end
	for k = 0, 3 do
		put({ n = "FlySpoke", s = "Block", w = FR * 2, h = 0.3, d = 0.3, rz = k * math.pi / 4, c = "#3a3a3a", m = "Metal" }, fa, fy, fl)
	end
	put({ n = "FlyHub", s = "Cylinder", w = 1.0, h = 1.1, d = 1.1, ry = HALF_PI, c = "#6b6f72", m = "Metal" }, fa, fy, fl)
	-- (The axle runs back into the cylinder's side.)
	put({ n = "Axle", s = "Cylinder", w = 2.2, h = 0.45, d = 0.45, ry = HALF_PI, c = "#6b6f72", m = "Metal" }, fa, fy, fl - 1.05)
	-- (Its plate on the bed's front.)
	plate(put, pa, 0.6, pl + 2.26, 1, "MERIDIAN WATER WORKS 1911", 5.8)
	-- The header main along the ceiling, drops down toward the side ways, a run to the north.
	put({ n = "Header", s = "Cylinder", w = r.w - 1.6, h = 2.2, d = 2.2, c = RUST, m = "CorrodedMetal" }, 0, 12.6, 4.5)
	for _, e in { -1, 1 } do
		put({ n = "HeaderCap", s = "Cylinder", w = 0.5, h = 2.8, d = 2.8, c = IRON_D, m = "Metal" }, e * (hw - 1.0), 12.6, 4.5)
		put({ n = "HeaderDrop", s = "Cylinder", w = 3.0, h = 1.1, d = 1.1, rz = HALF_PI, c = RUST, m = "CorrodedMetal" }, e * (hw - 3.2), 10.4, 4.5)
		put({ n = "DropFlange", s = "Cylinder", w = 0.3, h = 1.6, d = 1.6, rz = HALF_PI, c = IRON_D, m = "Metal" }, e * (hw - 3.2), 8.95, 4.5)
		put({ n = "DropCap", s = "Cylinder", w = 0.4, h = 1.3, d = 1.3, rz = HALF_PI, c = IRON_D, m = "Metal" }, e * (hw - 3.2), 8.6, 4.5)
	end
	for _, e in { -1, 1 } do
		put({ n = "Hanger", s = "Block", w = 0.2, h = r.h - 13.7, d = 0.2, c = STEEL_D, m = "Metal" }, e * 4, 13.7 + (r.h - 13.7) / 2, 4.5)
	end
	-- The coal heap and its shovel (north-west), a bucket.
	put({ n = "Coal", s = "Egg", w = 4.2, h = 1.6, d = 3.2, c = "#141414", m = "Slate" }, -hw + 2.6, 0.3, hd - 2.4)
	put({ n = "Coal", s = "Egg", w = 2.4, h = 1.2, d = 2.0, c = "#1b1b1b", m = "Slate" }, -hw + 4.4, 0.3, hd - 3.8)
	put({ n = "ShovelHaft", s = "Block", w = 0.16, h = 3.2, d = 0.16, rz = 0.5, c = "#5a3a22", m = "Wood" }, -hw + 1.5, 1.6, hd - 1.2)
	put({ n = "ShovelBlade", s = "Block", w = 1.0, h = 0.9, d = 0.12, rz = 0.5, c = "#4a4f52", m = "Metal" }, -hw + 0.75, 0.3 + 0.1, hd - 1.2)
	put({ n = "Bucket", s = "Cylinder", w = 1.0, h = 1.1, d = 1.1, rz = HALF_PI, c = "#6b6f72", m = "Metal" }, 3.2, 0.5, -hd + 2.2)
	put({ n = "Drain", s = "Cylinder", w = 0.04, h = 2.6, d = 2.6, rz = HALF_PI, c = "#0d1311", m = "Slate" }, 2, 0.02, 0)
	for k = -2, 2 do
		put({ n = "Grate", s = "Block", w = 0.24, h = 0.08, d = 2.4 - math.abs(k) * 0.5, c = "#3b4246", m = "Metal" }, 2 + k * 0.5, 0.06, 0)
	end
	-- The north wall: its plate over the way to Gus's door, a big gauge, the bench with oil cans.
	local north = onWall(out, r, "n")
	plate(north, 0, 9.4, 0.06, 1, "KEEPER'S QUARTERS", 6.4)
	gauge(north, 8.4, 6.2, 1, 1.6)
	north({ n = "Bench", s = "Block", w = 4.4, h = 0.3, d = 1.5, c = "#5a3a22", m = "WoodPlanks", solid = true }, -7.6, 1.6, 0.95)
	for _, e in { -1, 1 } do
		north({ n = "BenchLeg", s = "Block", w = 0.3, h = 1.45, d = 1.1, c = "#3a2616", m = "Wood" }, -7.6 + e * 1.8, 0.72, 0.95)
	end
	for k, q in { { -9.0, 0.6 }, { -7.9, 0.75 }, { -6.6, 0.55 } } do
		north({ n = "OilCan", s = "Cylinder", w = 0.9, h = q[2], d = q[2], rz = HALF_PI, c = if k == 2 then "#b3261e" else "#2e6a3a", m = "Metal" }, q[1], 2.2, 0.9)
	end
	-- West wall: its plate and gauge for main I, a lamp. East: main II and III's, the chalkboard.
	local west = onWall(out, r, "w")
	plate(west, 0, 9.4, 0.06, 1, "MAIN I", 3.4)
	gauge(west, -7.0, 6.4, 0.97, 1.3)
	wallLamp(west, 7.6, 10.4, false)
	local east = onWall(out, r, "e", 0, 0)
	plate(east, -2, 9.4, 0.06, 1, "MAINS II AND III", 5.6)
	wallLamp(east, -8.6, 10.4, true)
	east({ n = "Board", s = "Block", w = 5.0, h = 3.4, d = 0.2, c = "#1f2a22", m = "Slate" }, 7.4, 4.6, 0.1)
	-- Gus's chalk: the three wheels' colours as rings, in the order to shut them, arrows between,
	-- his warning under them (the pressure run, server/GusPipes).
	east({ n = "Chalk", s = "Block", w = 4.6, h = 0.6, d = 0.04, c = "#000000", t = 1, text = "SHUT 'EM IN THIS ORDER", textFace = "Back", tc = "#e6e2d2", font = "hand" }, 7.4, 5.85, 0.22)
	for i, k in GusPipes.ORDER do
		local a = 7.4 + (i - 2) * 1.55
		east({ n = "ChalkRing", s = "Cylinder", w = 0.03, h = 1.0, d = 1.0, ry = HALF_PI, c = "#e6e2d2", m = "SmoothPlastic" }, a, 4.75, 0.215)
		east({ n = "ChalkDot", s = "Cylinder", w = 0.04, h = 0.78, d = 0.78, ry = HALF_PI, c = GusPipes.PAINT[k], m = "SmoothPlastic" }, a, 4.75, 0.225)
		if i < #GusPipes.ORDER then
			east({ n = "Chalk", s = "Block", w = 0.5, h = 0.5, d = 0.04, c = "#000000", t = 1, text = ">", textFace = "Back", tc = "#e6e2d2", font = "hand" }, a + 0.78, 4.75, 0.22)
		end
	end
	east({ n = "Chalk", s = "Block", w = 4.6, h = 1.1, d = 0.04, c = "#000000", t = 1, text = "WRONG ONE AND THEY ALL BLOW.\nYOU'VE ONE MINUTE. G.", textFace = "Back", tc = "#e6e2d2", font = "hand" }, 7.4, 3.6, 0.22)
	for _, e in { -1, 1 } do
		east({ n = "BoardFrame", s = "Block", w = 0.24, h = 3.8, d = 0.26, c = "#5a3a22", m = "Wood" }, 7.4 + e * 2.62, 4.6, 0.13)
	end
	east({ n = "BoardFrame", s = "Block", w = 5.48, h = 0.24, d = 0.26, c = "#5a3a22", m = "Wood" }, 7.4, 6.62, 0.13)
	east({ n = "BoardLedge", s = "Block", w = 5.48, h = 0.16, d = 0.6, c = "#5a3a22", m = "Wood" }, 7.4, 2.82, 0.3)
	east({ n = "ChalkStick", s = "Block", w = 0.5, h = 0.14, d = 0.14, ry = 0.3, c = "#efece2", m = "SmoothPlastic" }, 8.4, 2.97, 0.35)
	-- South wall: a lamp each side of the duct.
	local south = onWall(out, r, "s")
	wallLamp(south, -7.4, 10.4, false)
end

-- ---- Gus's home -----------------------------------------------------------------------------------

-- The maze as Gus drew it (on the pinboard in his home): its passages as ink strips, merged into
-- runs, in a frame whose a' is the board's left to right and y its height (cell (i, j) at a' =
-- -(i - 5) * p, y = (j - 5) * p round the board's middle, as you'd see it facing north).
local function mazeInk(put: any, a0: number, y0: number, l: number, p: number)
	local N = Sewer.N
	local function at(i: number, j: number): (number, number)
		return a0 - (i - (N - 1) / 2) * p, y0 + (j - (N - 1) / 2) * p
	end
	local ink, th = "#3a2c1c", p * 0.34
	-- Runs along i (each row j), then along j (each column i).
	for j = 0, N - 1 do
		local i = 0
		while i < N - 1 do
			if Sewer.isOpen(i, j, 1, 0) then
				local s = i
				while i < N - 1 and Sewer.isOpen(i, j, 1, 0) do
					i += 1
				end
				local x0, y = at(s, j)
				local x1 = at(i, j)
				put({ n = "Ink", s = "Block", w = math.abs(x1 - x0) + th, h = th, d = 0.02, c = ink, m = "SmoothPlastic" }, (x0 + x1) / 2, y, l)
			else
				i += 1
			end
		end
	end
	for i = 0, N - 1 do
		local j = 0
		while j < N - 1 do
			if Sewer.isOpen(i, j, 0, 1) then
				local s = j
				while j < N - 1 and Sewer.isOpen(i, j, 0, 1) do
					j += 1
				end
				local x, y0b = at(i, s)
				local _, y1 = at(i, j)
				put({ n = "Ink", s = "Block", w = th, h = math.abs(y1 - y0b) + th, d = 0.02, c = ink, m = "SmoothPlastic" }, x, (y0b + y1) / 2, l)
			else
				j += 1
			end
		end
	end
	-- The heart as a blot, the drain, the valves as red Xs, his vent circled in red.
	local hx, hy = at(5, 5)
	put({ n = "InkHeart", s = "Cylinder", w = 0.02, h = p * 2.6, d = p * 2.6, ry = HALF_PI, c = ink, m = "SmoothPlastic" }, hx, hy, l)
	for _, v in Sewer.maze().valves do
		local x, y = at(v[1], v[2])
		for _, r in { 0.785, -0.785 } do
			put({ n = "InkX", s = "Block", w = p * 0.9, h = p * 0.2, d = 0.02, rz = r, c = "#b3261e", m = "SmoothPlastic" }, x, y, l + 0.01)
		end
	end
	local vx, vy = at(Sewer.VENT[1], Sewer.VENT[2])
	put({ n = "InkVent", s = "Cylinder", w = 0.02, h = p * 0.9, d = p * 0.9, ry = HALF_PI, c = "#b3261e", m = "SmoothPlastic" }, vx, vy, l + 0.01)
	local dx, dy = at(0, 0)
	put({ n = "InkDrain", s = "Block", w = p * 0.6, h = p * 0.6, d = 0.02, c = "#2f6a3a", m = "SmoothPlastic" }, dx, dy, l + 0.01)
end

-- A chair at (a, l) facing `face` (yaw in the frame: 0 its back toward -l, so it faces +l).
local function chair(out: { Piece }, frameA: number, frameL: number, y0: number, a: number, l: number, face: number, colour: string)
	local cp = sub(out, frameA + a, frameL + l, face, y0)
	cp({ n = "ChairSeat", s = "Block", w = 1.7, h = 0.24, d = 1.7, c = colour, m = "Wood" }, 0, 1.9, 0)
	for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		cp({ n = "ChairLeg", s = "Block", w = 0.18, h = 1.78, d = 0.18, c = shade(colour, 0.7), m = "Wood" }, c[1] * 0.7, 0.89, c[2] * 0.7)
	end
	for _, e in { -1, 1 } do
		cp({ n = "ChairPost", s = "Block", w = 0.18, h = 1.9, d = 0.18, c = shade(colour, 0.7), m = "Wood" }, e * 0.7, 2.97, -0.7)
	end
	cp({ n = "ChairBack", s = "Block", w = 1.6, h = 0.5, d = 0.16, c = colour, m = "Wood" }, 0, 3.6, -0.7)
	cp({ n = "ChairBack", s = "Block", w = 1.6, h = 0.24, d = 0.16, c = colour, m = "Wood" }, 0, 2.7, -0.7)
end

-- Gus's home (its own frame: middle at a = l = 0, floor y = 0; the hatch from the burst main in the
-- south wall at a = HATCH). West, where he lived: his bed, Joe's basket, the stove, his armchair,
-- the table, his shelves, the map he drew, his letter, the prize chest. East: the bay with his old
-- Water Works truck (client/GusPipes parks the prize car there), the workbench, the bricked-up
-- depot ramp behind its shutter.
local function home(out: { Piece }, put: any, r: Room)
	local hw, hd = r.w / 2, r.d / 2
	local BAY = 4 -- where the bay starts (a)
	-- The floor: planks where he lived, concrete in the bay (the room's own floor taken away).
	for i = #out, 1, -1 do
		if out[i].n == "Floor" then
			table.remove(out, i)
			break
		end
	end
	put({ n = "Floor", s = "Block", w = BAY + hw + 0.95, h = 2, d = r.d + 1.9, c = "#5a4130", m = "WoodPlanks", solid = true }, (-hw - 0.95 + BAY) / 2, -1, 0)
	put({ n = "Floor", s = "Block", w = hw + 0.95 - BAY, h = 2, d = r.d + 1.9, c = "#55585a", m = "Concrete", solid = true }, (BAY + hw + 0.95) / 2, -1, 0)
	put({ n = "Hazard", s = "Block", w = 0.6, h = 0.04, d = r.d - 2.4, c = "#e0b020", m = "SmoothPlastic" }, BAY + 0.6, 0.02, 0)
	put({ n = "OilStain", s = "Cylinder", w = 0.03, h = 4.6, d = 3.2, rz = HALF_PI, ry = 0.3, c = "#1d1f20", m = "SmoothPlastic" }, GusPipes.TRUCK.a - r.a + 0.6, 0.015, 1.4)
	-- The bay's iron columns and the beam they hold up.
	for _, e in { -1, 1 } do
		put({ n = "Column", s = "Block", w = 0.9, h = r.h - 1.8, d = 0.9, c = STEEL_D, m = "Metal", solid = true }, BAY, (r.h - 1.8) / 2, e * 5.5)
		put({ n = "ColumnFoot", s = "Block", w = 1.4, h = 0.3, d = 1.4, c = STEEL_D, m = "Metal" }, BAY, 0.15, e * 5.5)
	end
	put({ n = "LongBeam", s = "Block", w = 0.8, h = 0.9, d = r.d, c = STEEL_D, m = "Metal" }, BAY, r.h - 1.35, 0)
	-- Pipes along the ceiling, on hangers.
	for k, q in { { p = -11.2, r = 1.1, c = RUST }, { p = -9.6, r = 0.6, c = "#33503f" } } do
		put({ n = "CeilPipe", s = "Cylinder", w = r.w, h = q.r, d = q.r, c = q.c, m = if k == 1 then "CorrodedMetal" else "Metal" }, 0, 12.1, q.p)
	end
	for _, a in { -16, -4, 8, 20 } do
		put({ n = "Hanger", s = "Block", w = 0.16, h = r.h - 12.1, d = 0.16, c = STEEL_D, m = "Metal" }, a, 12.1 + (r.h - 12.1) / 2, -11.2)
	end

	-- ---- The south wall: the hatch, his coat, his shelves, the calendar.
	local HATCH = 0 - r.a
	local south = onWall(out, r, "s")
	-- The round hatch swung open against the room (wheel to the room), its hinges.
	local la, ll = HATCH + GusPipes.DOOR_W / 2 + 0.55, 3.6
	put({ n = "Hatch", s = "Cylinder", w = 0.5, h = 6.6, d = 6.6, c = "#4a4f52", m = "Metal" }, la, 3.4, -hd + ll)
	put({ n = "HatchRim", s = "Cylinder", w = 0.3, h = 7.0, d = 7.0, c = IRON_D, m = "Metal" }, la - 0.12, 3.4, -hd + ll)
	put({ n = "HatchHub", s = "Cylinder", w = 0.6, h = 0.8, d = 0.8, c = "#2f3436", m = "Metal" }, la - 0.55, 3.4, -hd + ll)
	for _, sp in { { 4.2, 0.24 }, { 0.24, 4.2 } } do
		put({ n = "HatchSpoke", s = "Block", w = 0.24, h = sp[1], d = sp[2], c = "#b3261e", m = "CorrodedMetal" }, la - 0.6, 3.4, -hd + ll)
	end
	for k = 0, 7 do
		local th = k * math.pi / 4
		put({ n = "HatchKnob", s = "Ball", w = 0.42, h = 0.42, d = 0.42, c = "#b3261e", m = "CorrodedMetal" }, la - 0.6, 3.4 + math.sin(th) * 2.1, -hd + ll + math.cos(th) * 2.1)
	end
	for _, y in { 1.4, 5.4 } do
		put({ n = "Hinge", s = "Block", w = 0.6, h = 0.8, d = 0.8, c = STEEL_D, m = "Metal" }, la, y, -hd + 0.3)
		put({ n = "HingeArm", s = "Block", w = 0.3, h = 0.3, d = 0.9, c = STEEL_D, m = "Metal" }, la, y, -hd + 0.6 + 0.45 - 0.2)
	end
	-- His coat and hard hat on hooks right of the hatch, one boot under them (Joe had the other).
	local ca = HATCH + 9.6
	south({ n = "HookRail", s = "Block", w = 3.6, h = 0.4, d = 0.2, c = "#5a3a22", m = "Wood" }, ca, 7.0, 0.1)
	for _, e in { -1.1, 1.1 } do
		south({ n = "Hook", s = "Block", w = 0.16, h = 0.16, d = 0.6, c = BRASS_D, m = "Metal" }, ca + e, 6.8, 0.5)
	end
	south({ n = "Coat", s = "Block", w = 1.7, h = 3.0, d = 0.6, c = "#e0b020", m = "Fabric" }, ca - 1.1, 5.0, 0.55)
	south({ n = "CoatBand", s = "Block", w = 1.72, h = 0.3, d = 0.62, c = "#c9cdd0", m = "SmoothPlastic" }, ca - 1.1, 4.2, 0.55)
	for _, e in { -1, 1 } do
		south({ n = "Sleeve", s = "Block", w = 0.45, h = 2.4, d = 0.5, c = "#d4a41c", m = "Fabric" }, ca - 1.1 + e * 1.05, 5.0, 0.55)
	end
	south({ n = "HardHat", s = "Ball", w = 1.3, h = 1.0, d = 1.3, c = "#f2b632", m = "SmoothPlastic" }, ca + 1.1, 6.6, 0.75)
	south({ n = "HatBrim", s = "Cylinder", w = 0.1, h = 1.7, d = 1.7, rz = HALF_PI, c = "#e0a422", m = "SmoothPlastic" }, ca + 1.1, 6.35, 0.75)
	south({ n = "Boot", s = "Block", w = 0.9, h = 1.5, d = 0.9, c = "#2b3a2a", m = "Rubber" }, ca, 0.75, 0.7)
	south({ n = "BootToe", s = "Block", w = 0.9, h = 0.6, d = 1.0, c = "#2b3a2a", m = "Rubber" }, ca, 0.3, 1.6)
	-- Shelves west of the hatch: planks on brackets, tins, jars, cheese, books, a lantern.
	local sa = HATCH - 11.6
	for k, y in { 2.4, 4.4, 6.4 } do
		south({ n = "Shelf", s = "Block", w = 6.4, h = 0.2, d = 1.3, c = "#6a4a2e", m = "WoodPlanks" }, sa, y, 0.65)
		for _, e in { -1, 1 } do
			south({ n = "Bracket", s = "Block", w = 0.16, h = 0.7, d = 1.0, c = STEEL_D, m = "Metal" }, sa + e * 2.8, y - 0.45, 0.5)
		end
		local seed = 40 + k
		local x = sa - 2.9
		local n = 0
		while x < sa + 2.6 and n < 7 do
			n += 1
			local kind = math.floor(hash(seed, n) * 4)
			local top = y + 0.1
			if kind == 0 then
				local h = 0.8 + hash(seed, n + 10) * 0.3
				south({ n = "Tin", s = "Cylinder", w = h, h = 0.6, d = 0.6, rz = HALF_PI, c = ({ "#b3261e", "#2e6aa8", "#c9a23a", "#3a7a3a" })[1 + n % 4], m = "Metal" }, x + 0.35, top + h / 2, 0.7)
				x += 0.8
			elseif kind == 1 then
				south({ n = "Jar", s = "Cylinder", w = 1.0, h = 0.7, d = 0.7, rz = HALF_PI, c = "#9fb37a", m = "Glass", t = 0.35 }, x + 0.4, top + 0.5, 0.7)
				south({ n = "JarLid", s = "Cylinder", w = 0.14, h = 0.74, d = 0.74, rz = HALF_PI, c = "#c9a23a", m = "Metal" }, x + 0.4, top + 1.07, 0.7)
				x += 0.9
			elseif kind == 2 then
				for b = 0, 2 do
					south({ n = "Book", s = "Block", w = 0.3, h = 1.1 - b * 0.1, d = 0.9, c = ({ "#6a2a2a", "#2a4a6a", "#4a5a2a" })[b + 1], m = "SmoothPlastic" }, x + 0.2 + b * 0.32, top + (1.1 - b * 0.1) / 2, 0.65)
				end
				x += 1.1
			else
				south({ n = "Cheese", s = "Wedge", w = 0.9, h = 0.55, d = 0.8, c = "#f2c94c", m = "SmoothPlastic" }, x + 0.45, top + 0.275, 0.7)
				x += 1.0
			end
		end
	end
	south({ n = "Calendar", s = "Block", w = 1.8, h = 2.4, d = 0.06, c = "#efe6cf", m = "SmoothPlastic", text = "DECEMBER. JOE'S BIRTHDAY THE 9TH!", textFace = "Back", tc = "#3a2a10", font = "hand" }, HATCH - 15.6, 6.4, 0.03)
	south({ n = "Pin", s = "Ball", w = 0.18, h = 0.18, d = 0.18, c = "#c0392b", m = "SmoothPlastic" }, HATCH - 15.6, 7.45, 0.1)

	-- ---- The west wall: the stove, the photos.
	local west = onWall(out, r, "w")
	-- (The west writer's a' runs along -l: a' = -l.)
	local sl = -1.0
	local sa2 = 2.0 -- how far out from the wall the stove stands
	west({ n = "StovePlate", s = "Block", w = 3.2, h = 0.14, d = 3.2, c = "#2b2b2b", m = "Slate" }, -sl, 0.07, sa2)
	for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		west({ n = "StoveLeg", s = "Block", w = 0.3, h = 0.6, d = 0.3, c = "#1b1b1b", m = "Metal" }, -sl + c[1] * 0.7, 0.44, sa2 + c[2] * 0.7)
	end
	west({ n = "Stove", s = "Cylinder", w = 2.4, h = 2.2, d = 2.2, rz = HALF_PI, c = "#2a2a2a", m = "Metal" }, -sl, 1.94, sa2)
	west({ n = "StoveBelly", s = "Cylinder", w = 1.0, h = 2.5, d = 2.5, rz = HALF_PI, c = "#232323", m = "Metal" }, -sl, 1.7, sa2)
	west({ n = "StoveTop", s = "Cylinder", w = 0.24, h = 2.6, d = 2.6, rz = HALF_PI, c = "#1b1b1b", m = "Metal" }, -sl, 3.26, sa2)
	west({ n = "StoveDoor", s = "Block", w = 1.0, h = 0.9, d = 0.12, c = "#1b1b1b", m = "Metal" }, -sl, 1.8, sa2 + 1.28)
	west({ n = "Embers", s = "Block", w = 0.7, h = 0.5, d = 0.04, c = "#ff8a3a", m = "Neon", lamp = { colour = "#ff9a4a", range = 18, brightness = 1.3, flicker = true } }, -sl, 1.78, sa2 + 1.36)
	for k = -1, 1 do
		west({ n = "Grate", s = "Block", w = 0.08, h = 0.6, d = 0.06, c = "#111111", m = "Metal" }, -sl + k * 0.22, 1.78, sa2 + 1.4)
	end
	west({ n = "Kettle", s = "Cylinder", w = 0.9, h = 1.0, d = 1.0, rz = HALF_PI, c = "#6b6f72", m = "Metal" }, -sl + 0.3, 3.83, sa2)
	west({ n = "KettleLid", s = "Ball", w = 0.5, h = 0.3, d = 0.5, c = "#4a4f52", m = "Metal" }, -sl + 0.3, 4.3, sa2)
	west({ n = "Spout", s = "Block", w = 0.6, h = 0.2, d = 0.2, rz = 0.6, c = "#6b6f72", m = "Metal" }, -sl + 0.95, 3.95, sa2)
	west({ n = "Chimney", s = "Cylinder", w = 6.0, h = 0.8, d = 0.8, rz = HALF_PI, c = "#2a2a2a", m = "Metal" }, -sl - 0.7, 3.4 + 3.0, sa2)
	west({ n = "ChimneyElbow", s = "Ball", w = 0.9, h = 0.9, d = 0.9, c = "#2a2a2a", m = "Metal" }, -sl - 0.7, 9.4, sa2)
	west({ n = "ChimneyRun", s = "Cylinder", w = sa2 + 0.2, h = 0.8, d = 0.8, ry = HALF_PI, c = "#2a2a2a", m = "Metal" }, -sl - 0.7, 9.4, (sa2 - 0.2) / 2)
	west({ n = "ChimneyCollar", s = "Cylinder", w = 0.2, h = 1.2, d = 1.2, ry = HALF_PI, c = "#1b1b1b", m = "Metal" }, -sl - 0.7, 9.4, 0.1)
	west({ n = "Scuttle", s = "Cylinder", w = 0.9, h = 1.1, d = 1.1, rz = HALF_PI, c = "#1b1b1b", m = "Metal" }, -sl - 2.4, 0.45, 1.0)
	west({ n = "ScuttleCoal", s = "Egg", w = 0.9, h = 0.4, d = 0.9, c = "#141414", m = "Slate" }, -sl - 2.4, 0.95, 1.0)
	-- Photos over the bed: him and Joe, and the old crew.
	for k, ph in { { p = -8.0, t = "ME & JOE. DAY 1" }, { p = -10.6, t = "W.W. CREW '87" } } do
		local pa = -ph.p
		west({ n = "PhotoFrame", s = "Block", w = 2.0, h = 2.4, d = 0.12, c = "#5a3a22", m = "Wood" }, pa, 6.4 - (k - 1) * 0.3, 0.06)
		west({ n = "Photo", s = "Block", w = 1.6, h = 2.0, d = 0.06, c = "#c8b48a", m = "SmoothPlastic", text = ph.t, textFace = "Back", tc = "#3a2a10", font = "hand" }, pa, 6.4 - (k - 1) * 0.3, 0.13)
	end

	-- ---- The bed (north-west corner), Joe's basket, the chest, his letter, the map he drew.
	local ba, bl = -hw + 2.5, hd - 3.9
	for _, c in { { -1, 1, 3.6 }, { 1, 1, 3.6 }, { -1, -1, 2.4 }, { 1, -1, 2.4 } } do
		put({ n = "BedPost", s = "Block", w = 0.3, h = c[3], d = 0.3, c = "#3a3d40", m = "Metal" }, ba + c[1] * 1.95, c[3] / 2, bl + c[2] * 3.4)
	end
	for _, q in { { 1, 3.0 }, { 1, 2.2 }, { -1, 2.0 } } do
		put({ n = "BedRail", s = "Block", w = 3.9, h = 0.16, d = 0.16, c = "#3a3d40", m = "Metal" }, ba, q[2], bl + q[1] * 3.4)
	end
	put({ n = "BedFrame", s = "Block", w = 3.9, h = 0.3, d = 6.8, c = "#3a3d40", m = "Metal" }, ba, 1.0, bl)
	put({ n = "Mattress", s = "Block", w = 3.7, h = 0.7, d = 6.5, c = "#d9d2bf", m = "Fabric", solid = true }, ba, 1.5, bl)
	put({ n = "Pillow", s = "Egg", w = 2.6, h = 0.6, d = 1.2, c = "#efe8d6", m = "Fabric" }, ba, 2.05, bl + 2.5)
	local quilt = { "#8e3b2e", "#3d5a80", "#b8860b", "#4a6b3a", "#7a4a6a", "#c2a878" }
	for qi = 0, 1 do
		for qj = 0, 2 do
			put({ n = "Quilt", s = "Block", w = 1.9, h = 0.12, d = 1.6, c = quilt[1 + qi * 3 + qj], m = "Fabric" }, ba - 0.95 + qi * 1.9, 1.91, bl - 2.8 + qj * 1.6)
		end
	end
	put({ n = "QuiltFold", s = "Block", w = 3.86, h = 0.5, d = 0.5, c = "#8e3b2e", m = "Fabric" }, ba, 1.62, bl + 1.6 - 0.25)
	put({ n = "Suitcase", s = "Block", w = 2.2, h = 0.7, d = 1.6, ry = 0.2, c = "#6a4a2e", m = "Leather" }, ba + 0.2, 0.35, bl - 0.6)
	-- Joe's basket at the bed's foot, his blanket, his little top hat, his bowl with his name.
	local ja, jl = ba + 0.4, bl - 5.3
	put({ n = "Basket", s = "Cylinder", w = 0.9, h = 2.4, d = 2.4, rz = HALF_PI, c = "#8a6a3a", m = "Wood" }, ja, 0.45, jl)
	put({ n = "BasketRim", s = "Cylinder", w = 0.24, h = 2.6, d = 2.6, rz = HALF_PI, c = "#6a4e2a", m = "Wood" }, ja, 0.92, jl)
	put({ n = "Blanket", s = "Egg", w = 2.0, h = 0.5, d = 2.0, c = "#7aa0c4", m = "Fabric" }, ja, 0.95, jl)
	put({ n = "TopHat", s = "Cylinder", w = 0.6, h = 0.5, d = 0.5, rz = HALF_PI, c = "#1b1b1b", m = "Fabric" }, ja + 1.8, 0.33, jl + 0.3)
	put({ n = "TopHatBrim", s = "Cylinder", w = 0.06, h = 0.8, d = 0.8, rz = HALF_PI, c = "#1b1b1b", m = "Fabric" }, ja + 1.8, 0.05, jl + 0.3)
	put({ n = "TopHatBand", s = "Cylinder", w = 0.12, h = 0.52, d = 0.52, rz = HALF_PI, c = "#b3261e", m = "Fabric" }, ja + 1.8, 0.18, jl + 0.3)
	put({ n = "Bowl", s = "Cylinder", w = 0.4, h = 1.1, d = 1.1, rz = HALF_PI, c = "#c0392b", m = "SmoothPlastic" }, ja + 1.6, 0.2, jl - 1.4)
	put({ n = "BowlName", s = "Block", w = 0.9, h = 0.3, d = 0.04, c = "#000000", t = 1, text = "JOE", textFace = "Front", tc = "#f2f2f2" }, ja + 1.6, 0.2, jl - 1.95)
	-- The prize chest against the north wall (client/GusPipes opens its lid once it's yours).
	local cha, chl = GusPipes.CHEST.a - r.a, GusPipes.CHEST.l - r.l
	put({ n = "ChestBody", s = "Block", w = 3.2, h = 1.8, d = 2.2, c = "#6a4426", m = "WoodPlanks", solid = true }, cha, 0.9, chl)
	put({ n = "ChestLid", s = "Cylinder", w = 3.22, h = 2.2, d = 2.2, c = "#5e3c22", m = "WoodPlanks", lid = true }, cha, 1.8, chl)
	for _, e in { -1.2, 0, 1.2 } do
		put({ n = "ChestBand", s = "Block", w = 0.24, h = 1.84, d = 2.24, c = "#2f3436", m = "Metal" }, cha + e, 0.9, chl)
		put({ n = "ChestLidBand", s = "Cylinder", w = 0.24, h = 2.26, d = 2.26, c = "#2f3436", m = "Metal", lid = true }, cha + e, 1.8, chl)
	end
	put({ n = "ChestLock", s = "Block", w = 0.6, h = 0.7, d = 0.14, c = BRASS, m = "Metal" }, cha, 1.55, chl - 1.14)
	put({ n = "Keyhole", s = "Block", w = 0.12, h = 0.3, d = 0.04, c = "#0d0b09", m = "SmoothPlastic" }, cha, 1.5, chl - 1.22)
	-- The board over it saying exactly what's in it (Kegan's rule: show the exact prize).
	local north = onWall(out, r, "n")
	-- (The north writer's a' runs along -a.)
	north({ n = "PrizeBoard", s = "Block", w = 5.6, h = 2.6, d = 0.16, c = "#3b2a1a", m = "Wood", text = "FOR WHOEVER GETS THROUGH: MY TRUCK, THE GUSHER. 175,000 COINS, 1,750 GEMS, MY LAMPLIGHT. G.", textFace = "Back", tc = "#f0e2b8", font = "hand" }, -cha, 5.4, 0.08)
	north({ n = "BoardRope", s = "Block", w = 0.08, h = 1.6, d = 0.08, rz = 0.6, c = "#8a7a5a", m = "Fabric" }, -cha - 1.6, 7.2, 0.1)
	north({ n = "BoardRope", s = "Block", w = 0.08, h = 1.6, d = 0.08, rz = -0.6, c = "#8a7a5a", m = "Fabric" }, -cha + 1.6, 7.2, 0.1)
	north({ n = "BoardNail", s = "Ball", w = 0.24, h = 0.24, d = 0.24, c = "#4a4440", m = "Metal" }, -cha, 7.85, 0.1)
	-- His letter, pinned up by the map.
	north({ n = "Letter", s = "Block", w = 3.4, h = 4.0, d = 0.05, rz = -0.03, c = "#f7efd8", m = "SmoothPlastic", text = "To whoever got through my pipes: I've gone topside. Couldn't watch what Joe became. Be kind to him, he was only ever hungry. My truck's yours. Gus", textFace = "Back", tc = "#1a120a", font = "hand" }, -cha + 5.4, 5.4, 0.03)
	north({ n = "Pin", s = "Ball", w = 0.18, h = 0.18, d = 0.18, c = "#c0392b", m = "SmoothPlastic" }, -cha + 5.4, 7.25, 0.1)
	-- The map he drew of the maze: cork, a sheet, the passages in ink, valves crossed in red.
	local ma = -cha + 11.6
	north({ n = "Cork", s = "Block", w = 6.6, h = 5.6, d = 0.2, c = "#a07850", m = "Fabric" }, ma, 6.4, 0.1)
	north({ n = "CorkFrame", s = "Block", w = 6.9, h = 0.25, d = 0.26, c = "#5a3a22", m = "Wood" }, ma, 9.25, 0.13)
	north({ n = "CorkFrame", s = "Block", w = 6.9, h = 0.25, d = 0.26, c = "#5a3a22", m = "Wood" }, ma, 3.55, 0.13)
	north({ n = "MapSheet", s = "Block", w = 5.4, h = 5.0, d = 0.04, c = "#e6d8b4", m = "Fabric" }, ma, 6.25, 0.22)
	north({ n = "MapTitle", s = "Block", w = 4.6, h = 0.5, d = 0.02, c = "#000000", t = 1, text = "UNDER MERIDIAN. MINE.", textFace = "Back", tc = "#3a2c1c", font = "hand" }, ma, 8.4, 0.25)
	mazeInk(north, ma, 5.95, 0.25, 0.4)
	for _, c in { { -1, 1 }, { 1, 1 }, { -1, -1 }, { 1, -1 } } do
		north({ n = "Pin", s = "Ball", w = 0.2, h = 0.2, d = 0.2, c = "#c0392b", m = "SmoothPlastic" }, ma + c[1] * 2.5, 6.25 + c[2] * 2.3, 0.3)
	end

	-- ---- The armchair by the stove, its rug, a side table with his radio, a standard lamp.
	local aa, al = -hw + 7.2, sl
	put({ n = "Rug", s = "Cylinder", w = 0.06, h = 7.4, d = 7.4, rz = HALF_PI, c = "#6a4a2a", m = "Fabric" }, aa - 1.4, 0.03, al)
	put({ n = "RugInner", s = "Cylinder", w = 0.06, h = 5.2, d = 5.2, rz = HALF_PI, c = "#8a3a2a", m = "Fabric" }, aa - 1.4, 0.07, al)
	local chairCol = "#7a2e2a"
	put({ n = "ArmSeat", s = "Block", w = 2.6, h = 0.9, d = 2.6, c = chairCol, m = "Fabric", solid = true }, aa, 1.05, al)
	put({ n = "ArmBack", s = "Block", w = 0.8, h = 2.8, d = 2.6, c = chairCol, m = "Fabric" }, aa + 1.3 + 0.0, 2.3, al)
	for _, e in { -1, 1 } do
		put({ n = "ArmRest", s = "Block", w = 2.6, h = 0.8, d = 0.5, c = shade(chairCol, 0.9), m = "Fabric" }, aa + 0.1, 1.9, al + e * 1.4)
	end
	put({ n = "Patch", s = "Block", w = 0.06, h = 0.9, d = 0.9, ry = 0.0, c = "#b38b5a", m = "Fabric" }, aa + 0.87, 2.8, al + 0.4)
	for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		put({ n = "ArmLeg", s = "Block", w = 0.25, h = 0.6, d = 0.25, c = "#3a2616", m = "Wood" }, aa + c[1] * 1.1, 0.3, al + c[2] * 1.1)
	end
	local ta, tl = aa + 0.4, al - 2.8
	put({ n = "SideTop", s = "Cylinder", w = 0.16, h = 1.6, d = 1.6, rz = HALF_PI, c = "#5a3a22", m = "Wood" }, ta, 2.3, tl)
	put({ n = "SidePole", s = "Block", w = 0.2, h = 2.2, d = 0.2, c = "#3a2616", m = "Wood" }, ta, 1.12, tl)
	put({ n = "SideFoot", s = "Cylinder", w = 0.12, h = 1.0, d = 1.0, rz = HALF_PI, c = "#3a2616", m = "Wood" }, ta, 0.06, tl)
	put({ n = "Radio", s = "Block", w = 1.0, h = 0.7, d = 0.55, c = "#6a3a1e", m = "Wood" }, ta, 2.73, tl)
	put({ n = "RadioGrille", s = "Block", w = 0.04, h = 0.45, d = 0.4, c = "#c8b48a", m = "Fabric" }, ta - 0.51, 2.75, tl - 0.05)
	put({ n = "RadioKnob", s = "Cylinder", w = 0.1, h = 0.16, d = 0.16, c = "#e8e0c8", m = "SmoothPlastic" }, ta - 0.54, 2.62, tl + 0.18)
	-- (On the chair's far side from Gus's prize board, so it never stands in front of it.)
	local sla, sll = aa - 2.6, al + 1.4
	put({ n = "LampFoot", s = "Cylinder", w = 0.14, h = 1.1, d = 1.1, rz = HALF_PI, c = "#2b2b2b", m = "Metal" }, sla, 0.07, sll)
	put({ n = "LampPole", s = "Block", w = 0.14, h = 4.6, d = 0.14, c = BRASS_D, m = "Metal" }, sla, 2.4, sll)
	put({ n = "LampShade", s = "Cylinder", w = 1.2, h = 1.6, d = 1.6, rz = HALF_PI, c = "#d8b878", m = "Fabric", t = 0.12 }, sla, 5.0, sll)
	put({ n = "Bulb", s = "Ball", w = 0.4, h = 0.4, d = 0.4, c = "#ffd89a", m = "Neon", lamp = { colour = "#ffcf90", range = 20, brightness = 1.2 } }, sla, 4.75, sll)

	-- ---- The table and two chairs, his supper, his log.
	local tba, tbl = -hw + 14.5, 3.5
	put({ n = "TableTop", s = "Block", w = 4.4, h = 0.25, d = 3.0, c = "#6a4a2e", m = "WoodPlanks", solid = true }, tba, 3.1, tbl)
	for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		put({ n = "TableLeg", s = "Block", w = 0.25, h = 2.97, d = 0.25, c = "#4a3220", m = "Wood" }, tba + c[1] * 1.9, 1.49, tbl + c[2] * 1.2)
	end
	chair(out, r.a + tba, r.l + tbl - 2.6, r.y, 0, 0, 0, "#6a4a2e")
	chair(out, r.a + tba + 0.6, r.l + tbl + 2.7, r.y, 0, 0, math.pi + 0.25, "#5e4128")
	local tt = 3.225
	put({ n = "Mug", s = "Cylinder", w = 0.6, h = 0.5, d = 0.5, rz = HALF_PI, c = "#e8e0c8", m = "SmoothPlastic" }, tba - 1.4, tt + 0.3, tbl - 0.6)
	put({ n = "MugHandle", s = "Block", w = 0.12, h = 0.34, d = 0.3, c = "#e8e0c8", m = "SmoothPlastic" }, tba - 1.12, tt + 0.3, tbl - 0.6)
	put({ n = "Plate", s = "Cylinder", w = 0.06, h = 1.1, d = 1.1, rz = HALF_PI, c = "#f2f2f2", m = "SmoothPlastic" }, tba - 0.4, tt + 0.03, tbl - 0.5)
	put({ n = "Crust", s = "Wedge", w = 0.5, h = 0.16, d = 0.7, ry = 1.1, c = "#d9a35b", m = "SmoothPlastic" }, tba - 0.4, tt + 0.14, tbl - 0.5)
	put({ n = "Bottle", s = "Cylinder", w = 1.0, h = 0.4, d = 0.4, rz = HALF_PI, c = "#2e5a34", m = "Glass", t = 0.25 }, tba + 1.5, tt + 0.5, tbl + 0.8)
	put({ n = "Candle", s = "Cylinder", w = 0.5, h = 0.18, d = 0.18, rz = HALF_PI, c = "#efe4c4", m = "SmoothPlastic" }, tba + 1.5, tt + 1.25, tbl + 0.8)
	put({ n = "Flame", s = "Egg", w = 0.14, h = 0.3, d = 0.14, c = "#ffb347", m = "Neon" }, tba + 1.5, tt + 1.65, tbl + 0.8)
	put({ n = "LogCover", s = "Block", w = 2.4, h = 0.08, d = 1.7, ry = 0.15, c = "#3b2a1a", m = "Leather" }, tba + 0.4, tt + 0.04, tbl + 0.5)
	for _, e in { -1, 1 } do
		put({ n = "LogPage", s = "Block", w = 1.1, h = 0.06, d = 1.55, ry = 0.15, rz = e * 0.06, c = "#efe2c0", m = "Fabric" }, tba + 0.4 + e * 0.58, tt + 0.12, tbl + 0.5 - e * 0.09)
	end
	put({ n = "TornStubs", s = "Block", w = 0.08, h = 0.12, d = 1.5, ry = 0.15, c = "#e6d6ae", m = "Fabric" }, tba + 0.4, tt + 0.16, tbl + 0.5)
	put({ n = "Pen", s = "Cylinder", w = 0.8, h = 0.08, d = 0.08, ry = 0.6, c = "#1b1b1b", m = "SmoothPlastic" }, tba + 1.3, tt + 0.06, tbl - 0.2)
	-- A bucket catching a drip from the pipes overhead.
	put({ n = "Bucket", s = "Cylinder", w = 1.0, h = 1.1, d = 1.1, rz = HALF_PI, c = "#6b6f72", m = "Metal" }, -2.6, 0.5, -10.6)
	put({ n = "BucketWater", s = "Cylinder", w = 0.04, h = 0.95, d = 0.95, rz = HALF_PI, c = "#1c2b27", m = "Glass", t = 0.1 }, -2.6, 0.82, -10.6)
	put({ n = "Drips", s = "Block", w = 0.4, h = 0.2, d = 0.4, c = "#000000", t = 1, fx = "drip" }, -2.6, 11.5, -10.6)

	-- ---- The bay: the workbench and pegboard on the east wall, drums and tyres, the shutter.
	local east = onWall(out, r, "e")
	-- (The east writer's a' runs along +l.)
	local wb = -7.0
	east({ n = "BenchTop", s = "Block", w = 7.0, h = 0.3, d = 2.2, c = "#6a4a2e", m = "WoodPlanks", solid = true }, wb, 3.0, 1.1)
	for _, e in { -1, 1 } do
		east({ n = "BenchLeg", s = "Block", w = 0.3, h = 2.85, d = 1.8, c = "#4a3220", m = "Wood" }, wb + e * 3.2, 1.42, 1.1)
	end
	east({ n = "BenchShelf", s = "Block", w = 6.4, h = 0.2, d = 1.8, c = "#5a3a22", m = "WoodPlanks" }, wb, 0.8, 1.1)
	east({ n = "Vice", s = "Block", w = 0.8, h = 0.7, d = 0.9, c = "#2e6aa8", m = "Metal" }, wb + 2.6, 3.5, 1.7)
	east({ n = "ViceJaw", s = "Block", w = 0.9, h = 0.3, d = 0.2, c = "#6b6f72", m = "Metal" }, wb + 2.6, 3.95, 2.2)
	east({ n = "Toolbox", s = "Block", w = 1.8, h = 0.9, d = 0.9, c = "#b3261e", m = "Metal" }, wb - 1.8, 3.6, 1.0)
	east({ n = "ToolboxHandle", s = "Block", w = 1.0, h = 0.14, d = 0.14, c = "#1b1b1b", m = "Metal" }, wb - 1.8, 4.15, 1.0)
	east({ n = "Pegboard", s = "Block", w = 6.4, h = 3.2, d = 0.14, c = "#b8996a", m = "Wood" }, wb, 6.0, 0.07)
	-- Tools on the board: spanners, a hammer, a saw, a coil of hose.
	for k = 0, 3 do
		local ta2 = wb - 2.4 + k * 0.6
		east({ n = "Spanner", s = "Block", w = 0.16, h = 1.2 + k * 0.2, d = 0.06, c = "#9aa0a4", m = "Metal" }, ta2, 6.4, 0.17)
		east({ n = "SpannerJaw", s = "Block", w = 0.36, h = 0.22, d = 0.06, c = "#9aa0a4", m = "Metal" }, ta2, 6.4 + (1.2 + k * 0.2) / 2, 0.17)
	end
	east({ n = "HammerHaft", s = "Block", w = 0.16, h = 1.6, d = 0.08, c = "#6a4a2e", m = "Wood" }, wb + 0.4, 6.0, 0.18)
	east({ n = "HammerHead", s = "Block", w = 0.8, h = 0.3, d = 0.2, c = "#3a3d40", m = "Metal" }, wb + 0.4, 6.8, 0.2)
	east({ n = "Saw", s = "Block", w = 2.0, h = 0.6, d = 0.04, rz = 0.1, c = "#b8bec4", m = "Metal" }, wb + 2.0, 6.8, 0.17)
	east({ n = "SawHandle", s = "Block", w = 0.5, h = 0.6, d = 0.1, c = "#6a4a2e", m = "Wood" }, wb + 3.1, 6.9, 0.18)
	east({ n = "Hose", s = "Cylinder", w = 0.3, h = 1.6, d = 1.6, ry = HALF_PI, c = "#2b5a2b", m = "Rubber" }, wb + 2.0, 5.2, 0.3)
	wallLamp(east, wb, 9.6, false)
	east({ n = "Poster", s = "Block", w = 3.2, h = 4.2, d = 0.05, c = "#efe6cf", m = "SmoothPlastic", text = "MERIDIAN WATER WORKS. SAFETY FIRST! WEAR YOUR HAT.", textFace = "Back", tc = "#1f3a5a" }, 3.4, 6.2, 0.03)
	-- Drums and a stack of tyres in the bay's south-east corner.
	local da, dl = hw - 2.2, -hd + 2.2
	for k, q in { { p = 0, r = 0, c = "#b3261e" }, { p = -2.2, r = 0.2, c = "#2e6aa8" } } do
		put({ n = "Drum", s = "Cylinder", w = 3.0, h = 2.0, d = 2.0, rz = HALF_PI, c = q.c, m = "Metal" }, da + q.p, 1.5, dl + q.r)
		put({ n = "DrumHoop", s = "Cylinder", w = 0.16, h = 2.06, d = 2.06, rz = HALF_PI, c = shade(q.c, 0.7), m = "Metal" }, da + q.p, 1.0 + k * 0.05, dl + q.r)
	end
	for k = 0, 2 do
		put({ n = "Tyre", s = "Cylinder", w = 0.8, h = 2.6, d = 2.6, rz = HALF_PI, c = "#1b1b1b", m = "Rubber" }, da - 0.6, 0.4 + k * 0.82, dl + 3.0)
	end
	-- The depot ramp's shutter in the north wall of the bay (bricked up behind: the truck came in
	-- this way, years ago), its frame and sign.
	local sha = -(GusPipes.TRUCK.a - r.a)
	for k = 0, 7 do
		north({ n = "Shutter", s = "Block", w = 11.0, h = 1.06, d = 0.2, c = if k % 2 == 0 then "#6b7073" else "#5f6467", m = "Metal" }, sha, 0.53 + k * 1.06, 0.1)
	end
	for _, e in { -1, 1 } do
		north({ n = "ShutterPost", s = "Block", w = 0.6, h = 9.2, d = 0.5, c = STEEL_D, m = "Metal" }, sha + e * 5.8, 4.6, 0.25)
	end
	north({ n = "ShutterBox", s = "Block", w = 12.2, h = 1.2, d = 1.1, c = STEEL_D, m = "Metal" }, sha, 9.0 + 0.6, 0.55)
	north({ n = "ShutterHandle", s = "Block", w = 1.2, h = 0.2, d = 0.3, c = "#1b1b1b", m = "Metal" }, sha, 0.9, 0.3)
	north({ n = "Chain", s = "Block", w = 0.12, h = 8.2, d = 0.12, c = "#4a4440", m = "Metal" }, sha + 6.6, 5.0, 0.4)
	plate(north, sha, 11.0, 0.06, 1, "W.W. DEPOT RAMP", 5.0)

	-- ---- Lights: two pendants over the living side, one over the truck.
	pendant(put, -hw + 9.5, 4.0, r.h, 3.4, false)
	pendant(put, -6.0, -6.0, r.h, 3.4, true)
	pendant(put, GusPipes.TRUCK.a - r.a, -3.0, r.h, 3.0, false)
end

-- ---- The rest of the rooms -----------------------------------------------------------------------

-- A room's openings: each main ending at one of its walls (o.y: the main's walkway over the room's
-- floor), the duct into the pump room's south wall. o.main: the main.
local function opensOf(r: Room): { Open }
	local out = {}
	local hw, hd = r.w / 2, r.d / 2
	for _, m in GusPipes.MAINS do
		for _, v in { m.from, m.to } do
			local side
			if m.axis == "a" and math.abs(m.at - r.l) < hd then
				side = if math.abs(v - (r.a + hw)) < 0.01 then "e" elseif math.abs(v - (r.a - hw)) < 0.01 then "w" else nil
			elseif m.axis == "l" and math.abs(m.at - r.a) < hw then
				side = if math.abs(v - (r.l + hd)) < 0.01 then "n" elseif math.abs(v - (r.l - hd)) < 0.01 then "s" else nil
			end
			if side then
				local at = if m.axis == "a" then m.at - r.l else m.at - r.a
				table.insert(out, { side = side, at = at, y = m.y - r.y, kind = "main", main = m } :: any)
			end
		end
	end
	if r.id == "pump" then
		table.insert(out, { side = "s", at = 0, y = 0, kind = "duct" })
	end
	return out
end
GusPipes.opensOf = opensOf

-- onWall's `along` for an opening's `at` (the walls' own left-to-right, seen from inside).
local function alongOf(side: string, at: number): number
	return if side == "s" or side == "e" then at else -at
end

-- The plate over each manway, saying where it goes (the pump room and the home have their own).
local SIGNS: { [string]: string } = {
	["elbowW:w1"] = "PUMP ROOM",
	["elbowW:w2"] = "MAIN I VALVE",
	["elbowW:fallen"] = "CONDEMNED",
	["valve1:w2"] = "PUMP ROOM",
	["stair:e1"] = "PUMP ROOM",
	["stair:e2"] = "MAINS II AND III",
	["lowJ:e2"] = "PUMP ROOM",
	["lowJ:e3"] = "MAIN II VALVE",
	["lowJ:e4"] = "MAIN III",
	["lowJ:flooded"] = "CONDEMNED",
	["valve2:e3"] = "PUMP ROOM",
	["elbowN:e4"] = "PUMP ROOM",
	["elbowN:e5"] = "MAIN III VALVE",
	["valve3:e5"] = "PUMP ROOM",
}
GusPipes.SIGNS = SIGNS

-- Risers: two thin pipes up a free wall (face at l = 0), bracketed, an elbow into the ceiling.
local function risers(put: any, a: number, h: number)
	for k, q in { { p = -0.7, r = 0.7, c = RUST }, { p = 0.7, r = 0.5, c = "#33503f" } } do
		put({ n = "Riser", s = "Cylinder", w = h, h = q.r, d = q.r, rz = HALF_PI, c = q.c, m = if k == 1 then "CorrodedMetal" else "Metal" }, a + q.p, h / 2, 0.75)
		for _, y in { 2.2, h - 2.4 } do
			put({ n = "Bracket", s = "Block", w = q.r + 0.3, h = 0.25, d = 0.75, c = STEEL_D, m = "Metal" }, a + q.p, y, 0.38)
		end
	end
end

-- An old iron stool, a thermos and a tin cup: Gus sat by his valves.
local function stool(put: any, a: number, l: number)
	put({ n = "StoolSeat", s = "Cylinder", w = 0.25, h = 1.3, d = 1.3, rz = HALF_PI, c = "#5a3a22", m = "Wood" }, a, 1.9, l)
	for k = 0, 2 do
		local th = k * 2 * math.pi / 3
		put({ n = "StoolLeg", s = "Block", w = 0.14, h = 1.8, d = 0.14, c = STEEL_D, m = "Metal" }, a + math.cos(th) * 0.45, 0.9, l + math.sin(th) * 0.45)
	end
	put({ n = "Thermos", s = "Cylinder", w = 0.95, h = 0.42, d = 0.42, rz = HALF_PI, c = "#2e6a3a", m = "Metal" }, a + 0.95, 0.48, l + 0.4)
	put({ n = "ThermosCap", s = "Cylinder", w = 0.26, h = 0.46, d = 0.46, rz = HALF_PI, c = "#b8bec4", m = "Metal" }, a + 0.95, 1.08, l + 0.4)
	put({ n = "Cup", s = "Cylinder", w = 0.36, h = 0.36, d = 0.36, rz = HALF_PI, c = "#b8bec4", m = "Metal" }, a - 0.1, 2.2, l - 0.1)
end

-- An elbow room's free walls: risers, a gauge, a lamp; a pendant when every wall has a way on.
local function elbowRoom(out: { Piece }, put: any, r: Room, opens: { Open }, seed: number)
	local used = {}
	for _, o in opens do
		used[o.side] = true
	end
	local lit = false
	for _, side in { "w", "n", "e", "s" } do
		if not used[side] then
			local wall = onWall(out, r, side)
			risers(wall, -3.4, r.h)
			gauge(wall, 2.6, 4.6, hash(seed, #side) * 0.4 + 0.5, 1.1)
			wallLamp(wall, 0.6, 7.4, lit)
			lit = true
		end
	end
	if not lit then
		pendant(put, 1.5, 1.5, r.h, 2.6, true)
	end
	-- A drain in the floor.
	put({ n = "Drain", s = "Cylinder", w = 0.04, h = 1.6, d = 1.6, rz = HALF_PI, c = "#0d1311", m = "Slate" }, -2.4, 0.02, 2.4)
	for k = -1, 1 do
		put({ n = "Grate", s = "Block", w = 0.2, h = 0.08, d = 1.4 - math.abs(k) * 0.4, c = "#3b4246", m = "Metal" }, -2.4 + k * 0.42, 0.06, 2.4)
	end
end

-- A valve room: the valve on the wall across from the way in, his stool by it.
local function valveRoom(out: { Piece }, put: any, r: Room, opens: { Open }, k: number)
	local wall = onWall(out, r, OPPOSITE[opens[1].side])
	valveWall(wall, k)
	-- His stool to the valve's right, seen from the way in.
	local hw = r.w / 2
	stool(wall, hw - 2.6, 3.4)
	-- Chalk tallies on the wall: how many times he's had to shut it.
	wall({ n = "Chalk", s = "Block", w = 1.4, h = 0.9, d = 0.04, c = "#000000", t = 1, text = "IIII IIII II", textFace = "Back", tc = "#d8d4c4", font = "hand" }, -4.9, 4.2, 0.03)
	-- A crate of spare packing in a corner on the way-in side.
	local opp = onWall(out, r, opens[1].side)
	crate(opp, { n = "Crate", s = "Block", w = 1.6, h = 1.2, d = 1.4, ry = 0.2 * k, c = "#6d4f33", m = "WoodPlanks", solid = true }, -hw + 2.2, 0.6, 1.9)
end

-- The stair room: the way in up on a steel landing over its south half, an iron stair down to the
-- lower mains' floor, handrails, pipes under the landing.
local function stairRoom(out: { Piece }, put: any, r: Room, opens: { Open })
	local hw, hd = r.w / 2, r.d / 2
	local top = 6 -- the landing's floor (the upper mains' walkways)
	local edge = 0.5 -- where the landing stops (l) and the stair starts
	local SW = 4 -- the stair's half width
	local steps = 8
	local rise, run = top / steps, 1.0
	put({ n = "Landing", s = "Block", w = r.w, h = 0.4, d = edge + hd, c = STEEL, m = "DiamondPlate", solid = true }, 0, top - 0.2, (edge - hd) / 2)
	for _, l in { -hd + 3, edge - 0.4 } do
		put({ n = "LandingBeam", s = "Block", w = r.w, h = 0.8, d = 0.5, c = STEEL_D, m = "Metal" }, 0, top - 0.8, l)
	end
	for _, e in { -1, 1 } do
		put({ n = "Post", s = "Block", w = 0.5, h = top - 0.8, d = 0.5, c = STEEL_D, m = "Metal", solid = true }, e * (SW + 0.6), (top - 0.8) / 2, edge - 0.4)
		-- The landing's rail beside the stair's head.
		local ra = e * (SW + (hw - SW) / 2)
		put({ n = "Rail", s = "Block", w = hw - SW, h = 0.18, d = 0.18, c = "#c9a23a", m = "Metal" }, ra, top + 3.0, edge - 0.15)
		put({ n = "Rail", s = "Block", w = hw - SW, h = 0.12, d = 0.12, c = "#c9a23a", m = "Metal" }, ra, top + 1.6, edge - 0.15)
		put({ n = "RailWall", s = "Block", w = hw - SW, h = 3.0, d = 0.2, c = "#000000", t = 1, solid = true }, ra, top + 1.5, edge - 0.15)
		for _, a in { e * (SW + 0.1), e * (hw - 0.4) } do
			put({ n = "Baluster", s = "Block", w = 0.16, h = 3.0, d = 0.16, c = "#8a6a2a", m = "Metal" }, a, top + 1.5, edge - 0.15)
		end
	end
	-- The steps: diamond-plate treads, each a step down and on.
	for k = 1, steps do
		local y = top - k * rise
		if y > 0.01 then -- (the last step down is the floor itself)
			put({ n = "Tread", s = "Block", w = SW * 2, h = 0.3, d = run + 0.06, c = STEEL, m = "DiamondPlate", solid = true }, 0, y - 0.15, edge + (k - 0.5) * run)
		end
		put({ n = "Nosing", s = "Block", w = SW * 2, h = 0.08, d = 0.14, c = "#c9a23a", m = "Metal" }, 0, y + 0.02, edge + (k - 1) * run + 0.1)
	end
	-- Stringers and handrails down both sides (laid along l, tipped down the slope).
	local len = math.sqrt((steps * run) ^ 2 + top ^ 2)
	local slope = math.atan2(top, steps * run)
	local midL, midY = edge + steps * run / 2, top / 2
	for _, e in { -1, 1 } do
		put({ n = "Stringer", s = "Block", w = len, h = 0.7, d = 0.22, ry = HALF_PI, rz = slope, c = STEEL_D, m = "Metal" }, e * (SW + 0.12), midY - 0.35, midL)
		put({ n = "Handrail", s = "Cylinder", w = len, h = 0.2, d = 0.2, ry = HALF_PI, rz = slope, c = "#c9a23a", m = "Metal" }, e * (SW + 0.12), midY + 3.0, midL)
		put({ n = "RailWall", s = "Block", w = len, h = 3.0, d = 0.2, ry = HALF_PI, rz = slope, c = "#000000", t = 1, solid = true }, e * (SW + 0.12), midY + 1.5, midL)
		for q = 1, 3 do
			local f = q / 4
			put({ n = "Baluster", s = "Block", w = 0.16, h = 3.0, d = 0.16, c = "#8a6a2a", m = "Metal" }, e * (SW + 0.12), top * (1 - f) + 1.5, edge + steps * run * f)
		end
	end
	-- Under the landing: old pipes along the floor, a drum, a tool crate.
	put({ n = "FloorPipe", s = "Cylinder", w = r.w - 2.4, h = 1.2, d = 1.2, c = RUST, m = "CorrodedMetal" }, 0, 0.6, -hd + 1.4)
	put({ n = "Drum", s = "Cylinder", w = 2.6, h = 1.9, d = 1.9, rz = HALF_PI, c = "#2e5e8a", m = "Metal" }, -hw + 1.6, 1.3, -3.6)
	crate(put, { n = "Crate", s = "Block", w = 1.8, h = 1.4, d = 1.6, ry = 0.15, c = "#6d4f33", m = "WoodPlanks", solid = true }, hw - 1.8, 0.7, -4.0)
	-- Lamps: one at the landing, one down by the stair's foot; the lower mains' plate.
	local north = onWall(out, r, "n")
	wallLamp(north, -4.6, 7.6, false)
	local east = onWall(out, r, "e")
	wallLamp(east, -5.0, top + 5.4, true)
	plate(east, -5.0, top + 3.6, 0.06, 1, "LOWER MAINS", 4.4)
	gauge(north, 4.6, 4.4, 0.8, 1.2)
end

-- The burst main's tear, its steam (client/GusPipes: on till the three valves are shut), a wall of
-- it no one walks through, a warning sign hung on chains on the pump room's side.
local function burst(put: any, len: number)
	local R, C = GusPipes.R, GusPipes.AXIS
	local at = GusPipes.STEAM_L - (ROOM.pump.l + ROOM.pump.d / 2 + len / 2)
	-- The split along the crown, its torn lips peeled in.
	put({ n = "Split", s = "Block", w = 1.0, h = 0.3, d = 3.4, c = "#0b0b0b", m = "Slate" }, 0.6, C + R + 0.05, at)
	for _, e in { -1, 1 } do
		put({ n = "Torn", s = "Wedge", w = 0.16, h = 0.9, d = 2.8, rz = e * 0.6, c = "#8a4f22", m = "CorrodedMetal" }, 0.6 + e * 0.75, C + R - 0.35, at)
	end
	put({ n = "Scald", s = "Block", w = 3.6, h = 0.04, d = 4.4, c = "#9a8c78", m = "Slate" }, 0, 0.03, at)
	put({ n = "Steam", s = "Block", w = 1.4, h = 1.0, d = 2.6, c = "#000000", t = 1, steam = "burst" }, 0.6, C + R - 0.8, at)
	put({ n = "SteamGlow", s = "Block", w = 0.2, h = 0.2, d = 0.2, c = "#000000", t = 1, steam = "glow", lamp = { colour = "#ffe0b8", range = 14, brightness = 0.9, flicker = true } }, 0, C, at)
	put({ n = "Blocker", s = "Block", w = R * 2, h = C + R, d = 3.2, c = "#000000", t = 1, solid = true, blocker = true }, 0, (C + R) / 2, at)
	-- DANGER sign hung across the bore, toward the pump room.
	local sl = at - 5
	put({ n = "Warn", s = "Block", w = 3.4, h = 1.6, d = 0.12, c = "#e0b020", m = "SmoothPlastic", text = "DANGER: STEAM", textFace = "Front", tc = "#1b1b1b" }, 0, 4.4, sl)
	put({ n = "WarnEdge", s = "Block", w = 3.6, h = 1.8, d = 0.08, c = "#1b1b1b", m = "SmoothPlastic" }, 0, 4.4, sl + 0.09)
	for _, e in { -1, 1 } do
		put({ n = "Chain", s = "Block", w = 0.1, h = C + R - 5.3, d = 0.1, rz = e * 0.12, c = "#4a4440", m = "Metal" }, e * 1.45, 5.2 + (C + R - 5.3) / 2 - 0.05, sl)
	end
	put({ n = "Bucket", s = "Cylinder", w = 1.0, h = 1.0, d = 1.0, rz = HALF_PI, c = "#6b6f72", m = "Metal" }, -2.2, 0.5, sl - 2)
end

-- The fallen main's cave-in at its far end (the writer's +l runs from its room to that end), rubble
-- down the walkway toward the room, a bent slat, rags, one old boot, two red eyes in the dark.
local function fallen(put: any, len: number)
	local R, C = GusPipes.R, GusPipes.AXIS
	local e0 = len / 2
	put({ n = "Cave", s = "Block", w = R * 2 + 1.6, h = C + R + 1, d = 3.2, c = "#3a342e", m = "Rock", solid = true, wall = true }, 0, (C + R + 1) / 2 - 0.5, e0 - 1.6)
	for k = 1, 9 do
		local w = 1.0 + hash(17, k) * 2.4
		local a = (hash(18, k) - 0.5) * (R * 1.6)
		local back = hash(19, k) * 4.6 -- how far from the fall
		local y = math.max(0, 3.2 - back) * 0.5 + w * 0.3
		put({ n = "Rubble", s = if k % 3 == 0 then "Block" else "Egg", w = w, h = w * 0.7, d = w * 0.9, ry = hash(20, k) * 3, rz = (hash(21, k) - 0.5) * 0.6, c = if k % 2 == 0 then "#4a423a" else "#5a5048", m = "Rock", solid = k <= 4 }, a, y, e0 - 3.2 - back)
	end
	put({ n = "Bent", s = "Block", w = 0.8, h = 0.3, d = 5.2, ry = 0.25, rz = 0.9, c = shade(IRON, 0.9), m = "CorrodedMetal" }, -1.4, 1.4, e0 - 5.6)
	put({ n = "Rags", s = "Egg", w = 1.2, h = 0.3, d = 0.9, ry = 0.7, c = "#5a5246", m = "Fabric" }, 1.6, 0.12, e0 - 8.4)
	put({ n = "Boot", s = "Block", w = 0.55, h = 0.6, d = 1.1, ry = 0.5, c = "#2a1f16", m = "Leather" }, -1.0, 0.3, e0 - 9.6)
	put({ n = "BootToe", s = "Ball", w = 0.55, h = 0.45, d = 0.6, ry = 0.5, c = "#2a1f16", m = "Leather" }, -1.25, 0.22, e0 - 10.1)
	for _, e in { -1, 1 } do
		put({ n = "Eye", s = "Ball", w = 0.13, h = 0.1, d = 0.1, c = "#ff3b2e", m = "Neon" }, 0.9 + e * 0.17, 2.1, e0 - 3.25)
	end
	-- A plate on the fall: no way on.
	plate(put, 0, 5.6, e0 - 3.28, -1, "CONDEMNED", 3.6)
end

-- The flooded main's iron end cap at its far end (+l), its plate, a weir board at the room end
-- holding the water back.
local function flooded(put: any, len: number)
	local R, C = GusPipes.R, GusPipes.AXIS
	local e0 = len / 2
	put({ n = "Cap", s = "Cylinder", w = 0.6, h = (R + 0.6) * 2, d = (R + 0.6) * 2, ry = HALF_PI, c = IRON_D, m = "CorrodedMetal", solid = true, wall = true }, 0, C, e0 - 0.42)
	for k = 0, 11 do
		local th = (k + 0.5) * math.pi / 6
		local y = C + (R - 0.4) * math.sin(th)
		if y > 0.9 then
			put({ n = "Bolt", s = "Ball", w = 0.3, h = 0.3, d = 0.3, c = BRASS_D, m = "Metal" }, (R - 0.4) * math.cos(th), y, e0 - 0.78)
		end
	end
	plate(put, 0, C + 1.2, e0 - 0.78, -1, "MAIN IV: CONDEMNED", 4.8)
	put({ n = "Weir", s = "Block", w = 7.4, h = 1.0, d = 0.3, c = "#4a3a2a", m = "WoodPlanks", solid = true }, 0, 0.5, -len / 2 + 0.9)
end

-- ---- Segments ------------------------------------------------------------------------------------

export type Segment = { id: string, x: number, y: number, z: number, r: number, pieces: { Piece } }
local cache: { Segment }? = nil

-- Every segment of the pipes and the home (the duct, each main, each room with its manways and
-- plates), their world middles and reach. Built once, on first ask.
function GusPipes.segments(): { Segment }
	if cache then
		return cache
	end
	local out: { Segment } = {}
	local function add(id: string, a: number, y: number, l: number, r: number, pieces: { Piece })
		local w = GusPipes.world(a, y, l)
		table.insert(out, { id = id, x = w.x, y = w.y, z = w.z, r = r, pieces = pieces })
	end
	-- The duct.
	do
		local ps = {}
		duct(sub(ps, 0, 0, 0, 0))
		local L = ROOM.pump.l - ROOM.pump.d / 2 - 1
		add("duct", 0, 0, L / 2, L / 2 + 4, ps)
	end
	-- The mains.
	for k, m in GusPipes.MAINS do
		local ps = {}
		local mid = (m.from + m.to) / 2
		local len = math.abs(m.to - m.from)
		-- (A writer whose l runs along the main from `from` to `to`.)
		local put
		if m.axis == "l" then
			put = sub(ps, m.at, mid, if m.to > m.from then 0 else math.pi, m.y)
		else
			put = sub(ps, mid, m.at, if m.to > m.from then HALF_PI else -HALF_PI, m.y)
		end
		main(put, len, 300 + k, m.kind, if m.kind == "burst" then 3 else nil)
		-- Its steam jets (the pressure run): a split in the crown with a cracked collar, the jet's
		-- steam piece under it (client/GusPipes puffs it in turn and scalds whoever's in it).
		for k, j in GusPipes.JETS do
			if j.main == m.id then
				local jl = j.d - len / 2
				local cy = GusPipes.AXIS + GusPipes.R
				put({ n = "JetCollar", s = "Block", w = 3.4, h = 0.5, d = 1.6, c = IRON_D, m = "CorrodedMetal" }, 0, cy - 0.35, jl)
				put({ n = "JetSplit", s = "Block", w = 1.6, h = 0.2, d = 0.5, c = "#120d0a", m = "SmoothPlastic" }, 0, cy - 0.62, jl)
				for _, e in { -1, 1 } do
					put({ n = "JetBolt", s = "Ball", w = 0.26, h = 0.26, d = 0.26, c = "#8a6a3a", m = "Metal" }, e * 1.4, cy - 0.62, jl)
				end
				put({ n = "JetStain", s = "Block", w = 2.6, h = 0.05, d = 2.4, c = "#1d1a17", m = "Slate" }, 0, 0.03, jl)
				put({ n = "JetSteam", s = "Block", w = 1.4, h = 0.4, d = 1.4, c = "#000000", t = 1, steam = "jet", jet = k }, 0, cy - 0.9, jl)
			end
		end
		if m.kind == "burst" then
			burst(put, len)
		elseif m.kind == "fallen" then
			fallen(put, len)
		elseif m.kind == "flooded" then
			flooded(put, len)
		end
		if m.axis == "l" then
			add(m.id, m.at, m.y, mid, len / 2 + 6, ps)
		else
			add(m.id, mid, m.y, m.at, len / 2 + 6, ps)
		end
	end
	-- The rooms.
	for k, r in GusPipes.ROOMS do
		local ps = {}
		local put = sub(ps, r.a, r.l, 0, r.y)
		local opens = opensOf(r)
		local look = if r.kind == "elbow" or r.kind == "valve" then "iron" else "brick"
		room(put, r, opens, look)
		if r.kind == "pump" then
			pumpRoom(ps, put, r)
		elseif r.kind == "home" then
			home(ps, put, r)
		elseif r.kind == "stair" then
			stairRoom(ps, put, r, opens)
		elseif r.kind == "valve" then
			valveRoom(ps, put, r, opens, table.find(GusPipes.VALVES, r.id) :: number)
		else
			elbowRoom(ps, put, r, opens, 400 + k)
		end
		for _, o in opens do
			if o.kind == "main" then
				local wall = onWall(ps, r, o.side, alongOf(o.side, o.at), o.y)
				manway(wall)
				local sign = SIGNS[`{r.id}:{(o :: any).main.id}`]
				if sign then
					plate(wall, 0, 9.0, 0.06, 1, sign, 4.4)
				end
			end
		end
		add(r.id, r.a, r.y, r.l, math.sqrt(r.w * r.w + r.d * r.d) / 2 + 4, ps)
	end
	cache = out
	return out
end

-- Valve k's wheel's hub (world): where its prompt hangs and the server measures from. (The valve
-- stands on the wall across the room from its way in, the wheel 5.1 out from it: valveRoom.)
local wheels: { [number]: { x: number, y: number, z: number } } = {}
function GusPipes.wheelAt(k: number): { x: number, y: number, z: number }
	if wheels[k] then
		return wheels[k]
	end
	local r = ROOM[GusPipes.VALVES[k]]
	local tmp: { Piece } = {}
	local wall = onWall(tmp, r, OPPOSITE[opensOf(r)[1].side])
	wall({ n = "Probe", s = "Block", w = 1, h = 1, d = 1 }, 0, 3.6, 5.1)
	local at = { x = tmp[1].x, y = tmp[1].y, z = tmp[1].z }
	wheels[k] = at
	return at
end

return GusPipes
