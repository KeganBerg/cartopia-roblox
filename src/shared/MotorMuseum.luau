--!strict
-- The Velora Motor Museum on the old town's front street (Kegan's approved plan, 2026-12-28): a walk-in
-- palace of old cars, free all day. A drive runs right round it (the Ring Gallery); inside that are the
-- Rotunda under its glass dome, the Hall of Lights, the Engine Hall and the Crash Lab. Sixteen exhibits
-- stand on numbered plinths, in different places every day. Plinth 17, in the middle, has been empty
-- since 1974.
--
-- Block space: a across the block (the city's u), l along it (the city's v), y over the street's top; the
-- block's middle at a = l = 0. The museum faces +l (its front doors on the street at v = 9,800).
--
-- Plain arithmetic: shared/MotorHalls (the pieces), shared/Metro (the block it takes), shared/Places, the
-- tests and the preview tools use it; client/MotorMuseum builds it.

local MotorMuseum = {}

-- Open since 2026-12-28. (false shuts the night: its door, quest, book page and prizes; the day museum stays.)
MotorMuseum.NIGHT_OPEN = true
MotorMuseum.NAME = "Velora Motor Museum"
MotorMuseum.I, MotorMuseum.J = 15, 1
MotorMuseum.KEY = "1900,1" -- shared/Metro.LANDMARKS' key ("<u line>,<j>")
MotorMuseum.BU, MotorMuseum.BV = 2090, 9610 -- the block's middle (city u, v)
MotorMuseum.YAW = -3 * math.pi / 4 -- shared/Metro.YAW
MotorMuseum.STREET_Y = 21 -- shared/Metro.Y
MotorMuseum.PLAZA = 0.4 -- the forecourt's top over the street (the sidewalks' height)
MotorMuseum.P = 1 -- the Ring Gallery's floor (cars drive in and out over a ramp)
MotorMuseum.F = 1.1 -- the halls' floors, laid on it
MotorMuseum.LOT = 166 -- the block's edge (inside the sidewalks)
-- The outer walls' faces, how round their corners are, and the walls round the halls (their middles).
MotorMuseum.A, MotorMuseum.L0, MotorMuseum.L1 = 148, -128, 108
MotorMuseum.ROUND = 34
MotorMuseum.IN_A, MotorMuseum.IN_L0, MotorMuseum.IN_L1 = 116, -96, 76
MotorMuseum.CEIL = 35 -- the ceilings
-- How near the camera must be to the block's middle for each lot of pieces (shared/MotorHalls' tiers).
MotorMuseum.NEAR, MotorMuseum.INSIDE, MotorMuseum.FINE = 760, 340, 230

-- ---------------------------------------------------------------------------------------------
-- The exhibits, by the number on their plinths. White: white-wall tyres. Seat (the open ones): where
-- the driver sits, ahead of the car's middle and up from its wheels (always 1.45 to the left).

export type Exhibit = { name: string, year: number, cylinders: number, roof: boolean, white: boolean, seat: { number }? }
MotorMuseum.EXHIBITS = {
	{ name = "Ambassador", year = 1930, cylinders = 8, roof = true, white = true },
	{ name = "Night Owl", year = 1938, cylinders = 8, roof = true, white = false },
	{ name = "Butterscotch", year = 1929, cylinders = 4, roof = true, white = true },
	{ name = "Marmalade", year = 1948, cylinders = 4, roof = true, white = false },
	{ name = "Commodore", year = 1932, cylinders = 8, roof = false, white = true, seat = { -2, 6.6 } },
	{ name = "Blue Comet", year = 1936, cylinders = 8, roof = false, white = false, seat = { -2, 6.6 } },
	{ name = "Buttercup", year = 1923, cylinders = 4, roof = false, white = true, seat = { -2, 6.6 } },
	{ name = "Skipper", year = 1926, cylinders = 4, roof = false, white = false, seat = { -2, 6.6 } },
	{ name = "Bluebelle", year = 1957, cylinders = 8, roof = true, white = true },
	{ name = "Rumble", year = 1970, cylinders = 8, roof = true, white = false },
	{ name = "Pickle", year = 1955, cylinders = 4, roof = true, white = true },
	{ name = "Hopscotch", year = 1963, cylinders = 4, roof = true, white = false },
	{ name = "Flamingo", year = 1959, cylinders = 8, roof = false, white = true, seat = { -0.6, 5.25 } },
	{ name = "Starling", year = 1965, cylinders = 8, roof = false, white = false, seat = { -0.6, 4.85 } },
	{ name = "Primrose", year = 1954, cylinders = 4, roof = false, white = true, seat = { -0.6, 4.85 } },
	{ name = "Sandpiper", year = 1972, cylinders = 4, roof = false, white = false, seat = { -1.4, 5.1 } },
} :: { Exhibit }

-- The places they stand (block a, l), and the way their plaques look out (da, dl): four round the
-- Rotunda, four in each hall.
export type Slot = { a: number, l: number, da: number, dl: number, hall: string }
MotorMuseum.PLINTH_R, MotorMuseum.PLINTH_H = 11.5, 2
MotorMuseum.SLOTS = {
	{ a = -30, l = -31, da = 0.7, dl = 0.9, hall = "rotunda" },
	{ a = 30, l = -31, da = -0.7, dl = 0.9, hall = "rotunda" },
	{ a = -30, l = 47, da = 0.7, dl = -0.9, hall = "rotunda" },
	{ a = 30, l = 47, da = -0.7, dl = -0.9, hall = "rotunda" },
	{ a = -67, l = 29, da = 0, dl = -1, hall = "lights" },
	{ a = -98, l = 29, da = 0, dl = -1, hall = "lights" },
	{ a = -67, l = 60, da = 0, dl = -1, hall = "lights" },
	{ a = -98, l = 60, da = 0, dl = -1, hall = "lights" },
	{ a = -67, l = -74, da = 0, dl = 1, hall = "engine" },
	{ a = -98, l = -74, da = 0, dl = 1, hall = "engine" },
	{ a = 67, l = -74, da = 0, dl = 1, hall = "engine" },
	{ a = 98, l = -74, da = 0, dl = 1, hall = "engine" },
	{ a = 67, l = 29, da = 0, dl = -1, hall = "crash" },
	{ a = 98, l = 29, da = 0, dl = -1, hall = "crash" },
	{ a = 67, l = 60, da = 0, dl = -1, hall = "crash" },
	{ a = 98, l = 60, da = 0, dl = -1, hall = "crash" },
} :: { Slot }
MotorMuseum.PLINTH17 = { a = 0, l = 8, r = 14, h = 2.6 }

-- Which exhibit stands in each slot on a day (days since 1970): a fresh shuffle every day, the same for
-- everyone.
function MotorMuseum.arrangement(day: number): { number }
	local list: { number } = {}
	for i = 1, #MotorMuseum.EXHIBITS do
		list[i] = i
	end
	local s = (day * 7919 + 104729) % 233280
	for i = #list, 2, -1 do
		s = (s * 9301 + 49297) % 233280
		local j = 1 + math.floor(s / 233280 * i)
		list[i], list[j] = list[j], list[i]
	end
	return list
end
function MotorMuseum.today(unix: number): number
	return math.floor(unix / 86400)
end

-- ---------------------------------------------------------------------------------------------

local COS, SIN = math.cos(MotorMuseum.YAW), math.sin(MotorMuseum.YAW)
-- Block (a, l) to the world (x, z), and back; a height y over the street to the world's.
function MotorMuseum.toWorld(a: number, l: number): (number, number)
	local u, v = MotorMuseum.BU + a, MotorMuseum.BV + l
	return u * COS + v * SIN, -u * SIN + v * COS
end
function MotorMuseum.toBlock(x: number, z: number): (number, number)
	local u, v = x * COS - z * SIN, x * SIN + z * COS
	return u - MotorMuseum.BU, v - MotorMuseum.BV
end
function MotorMuseum.worldY(y: number): number
	return MotorMuseum.STREET_Y + y
end
-- A spot in the world: { x, y (its floor), z, yaw (the way a person there faces) } from block (a, l),
-- standing at height y, facing (da, dl).
function MotorMuseum.spot(a: number, l: number, y: number, da: number?, dl: number?): { [string]: number }
	local x, z = MotorMuseum.toWorld(a, l)
	local fx, fz = MotorMuseum.toWorld(a + (da or 0), l + (dl or 1))
	return { x = x, y = MotorMuseum.worldY(y), z = z, yaw = math.atan2(fx - x, fz - z), a = a, l = l }
end
-- Whether a world point is inside the museum's walls (margin: that much further out), or on its block.
function MotorMuseum.inside(x: number, z: number, margin: number?): boolean
	local a, l = MotorMuseum.toBlock(x, z)
	local m = margin or 0
	return math.abs(a) < MotorMuseum.A + m and l > MotorMuseum.L0 - m and l < MotorMuseum.L1 + m
end
function MotorMuseum.onBlock(x: number, z: number): boolean
	local a, l = MotorMuseum.toBlock(x, z)
	return math.abs(a) < MotorMuseum.LOT and math.abs(l) < MotorMuseum.LOT
end

-- Which room block (a, l) is in.
function MotorMuseum.hallAt(a: number, l: number): string?
	if math.abs(a) > MotorMuseum.A or l < MotorMuseum.L0 or l > MotorMuseum.L1 then
		return nil
	elseif math.abs(a) > MotorMuseum.IN_A or l < MotorMuseum.IN_L0 or l > MotorMuseum.IN_L1 then
		return "ring"
	elseif l < -50 then
		return "engine"
	elseif math.abs(a) < 48 then
		return "rotunda"
	end
	return if a < 0 then "lights" else "crash"
end

-- Marge, who runs the ticket desk (Old Mo's sister: he guards the art museum), on the story's talk card
-- (client/StoryTalk), and what she tells you, one after another.
-- And the ones who only talk at night (model: shared/MotorShapes', groups: the parts of it in the
-- picture, seen from yaw degrees round and pitch degrees up; box: only that much of it, client/MotorKit.face).
local CAR = { "body", "eyes", "wheel1", "wheel2", "wheel3", "wheel4" }
MotorMuseum.CAST = {
	marge = { name = "Marge", colour = "#7a4f9a", look = "marge" },
	duchess = { name = "The Duchess", colour = "#2f7a68", model = "duchess", groups = CAR, yaw = 164, pitch = 9 },
	bigsix = { name = "Big Six", colour = "#b3402c", model = "bigsix", groups = { "body", "eyes" }, yaw = 12, pitch = 4, box = { 0, 52.5, 4, 31, 24, 8 } },
	bumps = { name = "The Bumps", colour = "#e0a92e", model = "dummywave", yaw = 16, pitch = 6, box = { 0.16, 4.7, 0, 4.4, 4.2, 1.5 } },
	pip = { name = "Pip", colour = "#d8322b", model = "pip", groups = CAR, yaw = 160, pitch = 12 },
}
MotorMuseum.SAY = {
	"Welcome to the Velora Motor Museum! Tickets are free, love. Go on in!",
	"The cars with no roof? Hop in and have a sit!",
	"Say hello to the Duchess. She's our oldest car, and she knows it.",
	"Plinth 17? Our best car stood there. One night in 1974 it was just gone.",
	"My brother Mo guards the art museum. He says his paintings move at night. Ha!",
}

MotorMuseum.DESK = { a = -36, l = 85 } -- the ticket desk's middle; Marge stands behind it
MotorMuseum.MARGE = { a = -36, l = 80.6, y = 0.6 } -- (y: her step, over the floor)
MotorMuseum.CLOCK = { a = 0, y = 29.4, l = 105.2 } -- the clock over the front doors, seen from inside
-- Where visitors stand and sit, a room at a time (client/InsidePeople's spots, a and b from the room's
-- middle): by the plaques, at the ticket desk, on the benches.
-- (Each in a stretch where the Sunrise Run keeps to the inner side: shared/MotorRing.SUNS.)
MotorMuseum.BENCHES = { { a = 143.2, l = -80, da = -1, dl = 0 }, { a = 143.2, l = 60, da = -1, dl = 0 }, { a = -143.2, l = 20, da = 1, dl = 0 }, { a = -28, l = -123, da = 0, dl = 1 }, { a = 28, l = -123, da = 0, dl = 1 } }
MotorMuseum.BENCH_SEAT = 2.4 -- over the floor
function MotorMuseum.visitors(): { { a: number, l: number, spots: { any } } }
	local rooms = {
		rotunda = { a = 0, l = 8, spots = {} },
		lights = { a = -82, l = 12, spots = {} },
		engine = { a = 0, l = -66, spots = {} },
		crash = { a = 82, l = 12, spots = {} },
		lobby = { a = -36, l = 92, spots = {} },
		east = { a = 131, l = 8, spots = {} },
		west = { a = -131, l = 8, spots = {} },
		north = { a = 0, l = -112, spots = {} },
	} :: { [string]: any }
	local function stand(room: string, a: number, l: number, da: number, dl: number)
		local r = rooms[room]
		local ring = room == "lobby" or room == "east" or room == "west" or room == "north"
		table.insert(r.spots, { a = a - r.a, b = l - r.l, turn = math.atan2(da, dl), role = "look", y = if ring then MotorMuseum.P else MotorMuseum.F })
	end
	for _, s in MotorMuseum.SLOTS do
		-- (To one side of the plaque and a step back from it, looking at the car.)
		local len = math.sqrt(s.da * s.da + s.dl * s.dl)
		local da, dl = s.da / len, s.dl / len
		local out = MotorMuseum.PLINTH_R + 4.6
		for _, side in { -3.6, 3.6 } do
			stand(s.hall, s.a + da * out - dl * side, s.l + dl * out + da * side, -da, -dl)
		end
	end
	stand("lights", -81, -30, 1, 0.3)
	stand("engine", -12, -61, 0, -1)
	stand("engine", 8, -61, 0, -1)
	stand("crash", 60, 2, 0.6, -0.8)
	stand("lobby", -40, 91, 0, -1)
	stand("lobby", -44, 94, 0.3, -1)
	stand("west", -122, -24, -1, -0.6)
	for _, q in { { "east", 122, 0, -1, 0 }, { "east", 122, -40, -1, 0 }, { "north", -21, -121, 0, 1 }, { "north", 42, -103, 0, 1 } } :: { { any } } do
		stand(q[1], q[2], q[3], q[4], q[5])
	end
	for _, b in MotorMuseum.BENCHES do
		local r = rooms[if b.a > 140 then "east" elseif b.a < -140 then "west" else "north"]
		for _, e in { -2, 2 } do
			table.insert(r.spots, { a = b.a + (if b.da == 0 then e else 0) - r.a, b = b.l + (if b.da == 0 then 0 else e) - r.l, turn = math.atan2(b.da, b.dl), seat = MotorMuseum.P + MotorMuseum.BENCH_SEAT })
		end
	end
	local list = {}
	for _, name in { "rotunda", "lights", "engine", "crash", "lobby", "east", "west", "north" } do
		table.insert(list, rooms[name])
	end
	return list
end

-- Where the Warp menu's Go! puts you: on the forecourt, facing the doors.
function MotorMuseum.front(): { [string]: number }
	return MotorMuseum.spot(0, 150, MotorMuseum.PLAZA, 0, -1)
end

return MotorMuseum
