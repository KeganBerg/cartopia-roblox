--!strict
-- Fathom, the town on the sea floor: where it stands, how it's laid out, how long a tank of air
-- lasts, and what a player has done there. shared/FathomKit is what it's built from, shared/
-- FathomTown lays it out for client/Farmland, shared/FathomGate is the way in; client/Fathom and
-- server/Fathom run the visit.
--
-- The town is far off from everything else in the world, so only a visitor standing in it ever has
-- any of it built. Plain arithmetic, so the tests and preview tools can use it.

local Fathom = {}

-- Shut until the whole secret can be played through: until then nothing of it shows anywhere, and
-- nobody can get in.
Fathom.OPEN = false

-- The town's frame: a = +x (east), b = +z (south), y = 0 the roads' top, from the middle of Town
-- Square.
Fathom.X, Fathom.Y, Fathom.Z = -30000, 20, -30000
-- As far as anyone can go: rock all round.
Fathom.WEST, Fathom.EAST, Fathom.NORTH, Fathom.SOUTH = -1060, 760, -470, 470
Fathom.ROOF = 230 -- the light on the water, far up

function Fathom.toWorld(a: number, b: number): (number, number)
	return Fathom.X + a, Fathom.Z + b
end
function Fathom.toTown(x: number, z: number): (number, number)
	return x - Fathom.X, z - Fathom.Z
end
-- Whether (x, z) is in the town, or within `out` studs of it.
function Fathom.near(x: number, z: number, out: number?): boolean
	local a, b = Fathom.toTown(x, z)
	local o = out or 0
	return a > Fathom.WEST - o and a < Fathom.EAST + o and b > Fathom.NORTH - o and b < Fathom.SOUTH + o
end

-- ---- The layout ---------------------------------------------------------------------------------

Fathom.ROAD = 11 -- half a road's width
Fathom.TUBE = 16 -- a glass tunnel's radius

-- The way down: the tunnel from the mouth, dark first, then glass. It drops from HIGH to the
-- town's level between two flats.
Fathom.WAY = { from = -1040, dark = -905, glass = -900, foot = -650, high = 62, start = -1015 }
-- The road's height in it at a.
function Fathom.wayY(a: number): number
	local W = Fathom.WAY
	local k = math.clamp((a - W.dark) / (W.foot - W.dark), 0, 1)
	return W.high * (1 - k * k * (3 - 2 * k))
end

-- Odessa's Dome: the one dry place left.
Fathom.DOME = { a = -580, b = 0, r = 66 }
Fathom.SQUARE = { a = 0, b = 0, r = 70 }
Fathom.CRACK = { a0 = -415, a1 = -295, deep = 90 }
Fathom.STREET = { b0 = -72, b1 = -352 } -- Lantern Street, along a = 0
Fathom.CIRCLE = { a = 0, b = -384, r = 34 } -- the turning circle at its top
Fathom.PROM = { b = 140, a0 = -240, a1 = 300 } -- the promenade
Fathom.CINEMA = { a = 150, b = 172 }
Fathom.BAND = { a = -90, b = 192 }
Fathom.FAIR = { a = 430, b = 120 }
Fathom.WHEEL = { a = 500, b = 150, r = 40 }
Fathom.CAROUSEL = { a = 372, b = 158, r = 17 }
Fathom.KELP = { a0 = 40, a1 = 640, b0 = 250, b1 = 440 }
Fathom.GATE = { a = 640, b = 0 } -- the Sea Gate, shut across the road out
Fathom.LAIR = { a = 215, b = -330 } -- the way into the Sleeper's cavern
Fathom.TRENCH = { a = -262, b = 178 } -- and into the Trench

-- Every road: from, to (a, b), half its width.
export type Road = { id: string, a0: number, b0: number, a1: number, b1: number, half: number }
local R = Fathom.ROAD
Fathom.ROADS = {
	{ id = "west", a0 = -516, b0 = 0, a1 = Fathom.CRACK.a0, b1 = 0, half = R },
	{ id = "bridge", a0 = Fathom.CRACK.a0, b0 = 0, a1 = Fathom.CRACK.a1, b1 = 0, half = R },
	{ id = "square", a0 = Fathom.CRACK.a1, b0 = 0, a1 = -60, b1 = 0, half = R },
	{ id = "street", a0 = 0, b0 = -60, a1 = 0, b1 = Fathom.CIRCLE.b, half = 12 },
	{ id = "south", a0 = 0, b0 = 60, a1 = 0, b1 = Fathom.PROM.b, half = R },
	{ id = "prom", a0 = Fathom.PROM.a0, b0 = Fathom.PROM.b, a1 = Fathom.PROM.a1, b1 = Fathom.PROM.b, half = R },
	{ id = "east", a0 = 60, b0 = 0, a1 = Fathom.GATE.a, b1 = 0, half = R },
	{ id = "lair", a0 = 0, b0 = Fathom.LAIR.b - 54, a1 = Fathom.LAIR.a, b1 = Fathom.LAIR.b - 54, half = 9 },
} :: { Road }

-- How far (a, b) is from the nearest road's edge (negative on it).
function Fathom.offRoad(a: number, b: number): number
	local best = math.huge
	for _, r in Fathom.ROADS do
		local da, db = r.a1 - r.a0, r.b1 - r.b0
		local t = math.clamp(((a - r.a0) * da + (b - r.b0) * db) / (da * da + db * db), 0, 1)
		best = math.min(best, math.sqrt((a - r.a0 - da * t) ^ 2 + (b - r.b0 - db * t) ^ 2) - r.half)
	end
	local S, C = Fathom.SQUARE, Fathom.CIRCLE
	best = math.min(best, math.sqrt((a - S.a) ^ 2 + (b - S.b) ^ 2) - S.r)
	return math.min(best, math.sqrt((a - C.a) ^ 2 + (b - C.b) ^ 2) - C.r)
end

-- ---- Air ----------------------------------------------------------------------------------------

Fathom.TANK = 60 -- seconds of air
Fathom.BOOST = 2 -- how many times as fast boosting uses it
Fathom.AMBER, Fathom.RED = 20, 10
Fathom.FILL = 30 -- seconds of air a second in a stream of bubbles (full from empty in two)
Fathom.SPEED = 40 -- every car's top speed under water, studs a second
Fathom.ACCEL = 34
Fathom.GRAVITY = 74 -- floaty (the world's is 196.2)

-- Where bubbles rise (a, b): drive through for air.
export type Vent = { id: string, a: number, b: number }
Fathom.VENT_REACH = 9
Fathom.VENTS = {
	{ id = "west", a = -440, b = 0 },
	{ id = "bridge", a = -278, b = 0 },
	{ id = "square", a = -48, b = 30 },
	{ id = "square2", a = 48, b = -30 },
	{ id = "street", a = 0, b = -194 },
	{ id = "top", a = 22, b = -384 },
	{ id = "lair", a = 180, b = -384 },
	{ id = "promwest", a = -200, b = 140 },
	{ id = "promeast", a = 205, b = 140 },
	{ id = "east", a = 190, b = 0 },
	{ id = "fair", a = 400, b = 64 },
	{ id = "gate", a = 560, b = 0 },
	-- (In the Glass Roads' courts, shared/FathomGlass.)
	{ id = "glass2", a = -258, b = -115 },
	{ id = "glass3", a = -452, b = -185 },
	{ id = "glass4", a = -258, b = -255 },
	{ id = "glass5", a = -452, b = -325 },
	{ id = "glass6", a = -270, b = -346 },
	{ id = "pumps", a = 300, b = 256 },
	{ id = "kelp", a = 250, b = 330 },
	{ id = "kelp2", a = 500, b = 350 },
} :: { Vent }

-- Whether a player at (a, y, b) is out of the water: in the way down, or under Odessa's Dome.
function Fathom.dry(a: number, y: number, b: number): boolean
	local D = Fathom.DOME
	if a < Fathom.WAY.foot + 8 then
		return true
	end
	return (a - D.a) ^ 2 + (b - D.b) ^ 2 < (D.r - 1) ^ 2 and y < D.r
end
-- The stream of bubbles (a, b) is in, if it is.
function Fathom.vent(a: number, b: number): Vent?
	for _, v in Fathom.VENTS do
		if (a - v.a) ^ 2 + (b - v.b) ^ 2 < Fathom.VENT_REACH ^ 2 then
			return v
		end
	end
	return nil
end
-- What's left of `air` after dt seconds.
function Fathom.breathe(air: number, dt: number, dry: boolean, venting: boolean, boosting: boolean): number
	if dry then
		return Fathom.TANK
	elseif venting then
		return math.min(Fathom.TANK, air + Fathom.FILL * dt)
	end
	return math.max(0, air - dt * (if boosting then Fathom.BOOST else 1))
end
-- The gauge's colour for that much air: "blue", "amber", "red".
function Fathom.level(air: number): string
	return if air <= Fathom.RED then "red" elseif air <= Fathom.AMBER then "amber" else "blue"
end

-- Where they're set down when the air runs out: the last place they breathed (a stream, or the
-- dome), facing the way on.
export type Rest = { a: number, b: number, yaw: number }
Fathom.HOME = { a = -560, b = 0, yaw = -math.pi / 2 } :: Rest -- (yaw: a car's, nose to -z at 0)
function Fathom.rest(id: string?): Rest
	for _, v in Fathom.VENTS do
		if v.id == id then
			-- (Beside the stream, its nose to it.)
			return { a = v.a, b = v.b, yaw = Fathom.HOME.yaw }
		end
	end
	return Fathom.HOME
end

-- Odessa Marlow, the last engineer, in her dome; what she says, a line further each time they talk.
Fathom.ODESSA_LOOK = { skin = "#a9714b", shirt = "#f0e2c4", pants = "#2f5f66", top = "jacket", coat = "#3f7f86", hair = "bun", hairColour = "#d9d5cc", glasses = true, pose = "wave" }
local HINTS: { [string]: string } = {
	glass = "The brass fish over the Glass Roads point where the current's running. Set off when they point your way.",
	street = "The lantern fish love headlights, if you go slowly. Tuck into an alley when the eel comes by.",
	trench = "It's black as ink in the Trench. Sound your horn, and the walls will show themselves for a moment.",
	rising = "Five pumps lift the road to the big wheel, and every one of them moves more than one piece.",
}
function Fathom.odessa(s: State, said: number): string
	local n = Fathom.gears(s)
	if s.won then
		return "Hear that? Dry road all the way to Mango Key, and the lamps lit. Come and see me any time, warden."
	elseif n == #Fathom.GEARS then
		return if s.open then "It's open! Everything down here will come up that tunnel behind you, so don't stop. The Maelstrom's on the square. I'll be fine in here, dear." else "All four gears! That unlocks the cave at the top of Lantern Street, where the gate's switch is. Go quietly: something very big is asleep in there."
	elseif n > 0 and said % 2 == 1 then
		return if n == 3 then "Three gears in, one to go. I can almost hear the pumps." else `{if n == 1 then "One gear" else "Two gears"} back on the board, {#Fathom.GEARS - n} to find. You're good at this.`
	end
	local lines = {
		"A visitor! I've had the kettle on for years. Odessa Marlow, last engineer in Fathom.",
		"This was a holiday town, halfway to Mango Key by road. The tunnel cracked in its first week. Everyone got out, and the ferry took over.",
		"I can drain it, but the Sea Gate's four brass gears washed off: over the glass roads, up Lantern Street, down the Trench and round the big wheel.",
		"Your car holds a minute of air, and boosting burns it twice as fast. Drive through any stream of bubbles to fill up.",
	}
	-- (Then a word on each one still to do.)
	for _, id in Fathom.GEARS do
		if not s.gears[id] then
			table.insert(lines, HINTS[id])
		end
	end
	return lines[(math.max(said, 1) - 1) % #lines + 1]
end

-- What nobody ever sees: a floor under everything, along the way down and over the bridge, and walls
-- round it all. Built by the server (so a car can be called and got out of there) and by each
-- visitor's own game before they land, whatever's still being built round them. rz: tipped, east
-- end down by that much.
export type Bound = { a: number, b: number, y: number, w: number, h: number, d: number, tilt: number }
Fathom.FLOOR = -0.66 -- the floor's top (the sand's a hair over it)
function Fathom.bounds(): { Bound }
	local out: { Bound } = {}
	local function put(a0: number, a1: number, b0: number, b1: number, y0: number, y1: number)
		table.insert(out, { a = (a0 + a1) / 2, b = (b0 + b1) / 2, y = (y0 + y1) / 2, w = a1 - a0, h = y1 - y0, d = b1 - b0, tilt = 0 })
	end
	local W, C = Fathom.WAY, Fathom.CRACK
	local N, S, T = Fathom.NORTH, Fathom.SOUTH, Fathom.FLOOR
	put(W.foot - 4, C.a0 + 2, N, S, T - 4, T)
	put(C.a1 - 2, Fathom.EAST, N, S, T - 4, T)
	put(C.a0, C.a1, N, S, -C.deep + 2, -C.deep + 6)
	put(C.a0 - 2, C.a1 + 2, -Fathom.ROAD, Fathom.ROAD, -4.06, -0.06)
	-- (The way down: flat, then in short tipped lengths, with walls and a roof to keep to it.)
	put(W.from, W.dark, -14, 14, W.high - 4.06, W.high - 0.06)
	local n = 14
	for i = 0, n - 1 do
		local a0, a1 = W.dark + (W.foot - W.dark) * i / n, W.dark + (W.foot - W.dark) * (i + 1) / n
		local y0, y1 = Fathom.wayY(a0), Fathom.wayY(a1)
		local len, tilt = math.sqrt((a1 - a0) ^ 2 + (y0 - y1) ^ 2), math.atan2(y0 - y1, a1 - a0)
		table.insert(out, { a = (a0 + a1) / 2, b = 0, y = (y0 + y1) / 2 - 0.06 - 2 / math.cos(tilt), w = len + 0.3, h = 4, d = 28, tilt = tilt })
	end
	for e = -1, 1, 2 do
		put(W.from, W.foot, if e < 0 then -20 else 14.6, if e < 0 then -14.6 else 20, -4, W.high + 24)
	end
	put(W.from - 8, W.from, -20, 20, W.high - 4, W.high + 30)
	-- (Round the town: high enough that nothing floats over.)
	put(W.foot - 14, W.foot - 4, N, -20, -6, 120)
	put(W.foot - 14, W.foot - 4, 20, S, -6, 120)
	put(Fathom.EAST, Fathom.EAST + 10, N, S, -6, 120)
	put(W.foot - 14, Fathom.EAST + 10, N - 10, N, -100, 120)
	put(W.foot - 14, Fathom.EAST + 10, S, S + 10, -100, 120)
	return out
end

-- The light down here (client/Fathom sets it): one cool colour from every side, and the water
-- closing in blue beyond a few hundred studs. dry: under Odessa's Dome and in the way down.
Fathom.LOOK = { ambient = "#7fb0c4", fog = "#0d4d66", from = 40, to = 560, exposure = 0.1 }
Fathom.SURFACE = "#8fe3ea" -- the light on the water, far up
Fathom.DRY = { ambient = "#9fb4b8", fog = "#0d4d66", from = 90, to = 640, exposure = 0.1 }

-- ---- What they've done --------------------------------------------------------------------------

-- Kept with the side quests (server/SideQuests), a number each.
Fathom.QUEST = "fathom"
Fathom.SEEN, Fathom.TRIES, Fathom.TOKEN, Fathom.PAID = "fathom.seen", "fathom.tries", "fathom.token", "fathom.paid"
Fathom.GEARS = { "glass", "street", "trench", "rising" }
function Fathom.gearKey(id: string): string
	return "fathom.gear." .. id
end
Fathom.LAMP = "fathom.lamp." -- and 1, 2 or 3: Lantern Street's great lamps
Fathom.SWITCH = "fathom.gate" -- the Sea Gate's switch thrown
Fathom.WON = "fathom.won"
-- The car on the square's stand, lent for the drive out (server/Fathom) and theirs after it.
Fathom.CAR = { id = "fathom", model = "maelstrom", name = "THE MAELSTROM", color = "#1450a8", pi = 144 }
Fathom.CATCHES = 3 -- the token's on the line by this catch at the Seaport

export type State = { seen: boolean, token: boolean, paid: boolean, gears: { [string]: boolean }, lamps: { [number]: boolean }, open: boolean, won: boolean }
local function has(s: any, key: string): boolean
	return (tonumber(s and s[key]) or 0) > 0
end
function Fathom.fromState(s: any): State
	local gears: { [string]: boolean } = {}
	for _, id in Fathom.GEARS do
		gears[id] = has(s, Fathom.gearKey(id))
	end
	local lamps: { [number]: boolean } = {}
	for k = 1, 3 do
		lamps[k] = has(s, Fathom.LAMP .. k)
	end
	return { seen = has(s, Fathom.SEEN), token = has(s, Fathom.TOKEN), paid = has(s, Fathom.PAID), gears = gears, lamps = lamps, open = has(s, Fathom.SWITCH), won = has(s, Fathom.WON) }
end
-- As one word on the player ("sp" and the gears' first letters), and back.
function Fathom.encode(s: State): string
	local out = (if s.seen then "s" else "") .. (if s.token then "t" else "") .. (if s.paid then "p" else "") .. (if s.open then "g" else "") .. (if s.won then "w" else "")
	for i, id in Fathom.GEARS do
		if s.gears[id] then
			out ..= tostring(i)
		end
	end
	for k, c in { "a", "b", "c" } do
		if s.lamps[k] then
			out ..= c
		end
	end
	return out
end
function Fathom.decode(text: any): State
	local t = if type(text) == "string" then text else ""
	local function on(c: string): boolean
		return string.find(t, c, 1, true) ~= nil
	end
	local gears: { [string]: boolean } = {}
	for i, id in Fathom.GEARS do
		gears[id] = on(tostring(i))
	end
	local lamps = { on("a"), on("b"), on("c") }
	return { seen = on("s"), token = on("t"), paid = on("p"), gears = gears, lamps = lamps, open = on("g"), won = on("w") }
end
function Fathom.gears(s: State): number
	local n = 0
	for _, id in Fathom.GEARS do
		n += if s.gears[id] then 1 else 0
	end
	return n
end

-- What's next, for the HUD's quest card.
local LEFT: { [string]: string } = { glass = "the Glass Roads", street = "Lantern Street", trench = "the Trench", rising = "the big wheel" }
function Fathom.nextLine(s: State): string?
	if s.won then
		return nil
	end
	local left = {}
	for _, id in Fathom.GEARS do
		if not s.gears[id] then
			table.insert(left, LEFT[id])
		end
	end
	if #left == 0 then
		return if s.open then "The Sea Gate is open! Take the Maelstrom from Town Square and drive through it" else "All four gears are in. The Sea Gate's switch is in the cave past Lantern Street"
	end
	local last = table.remove(left) :: string
	return `Find the brass {if #left == 0 then "gear" else "gears"}: {if #left == 0 then last else `{table.concat(left, ", ")} and {last}`}`
end

-- Whether a catch at the Seaport brings the token up: only once they've seen the machine that wants
-- it, one catch in three, and always by the third.
function Fathom.hooked(s: State, tries: number, roll: number): boolean
	return s.seen and not s.token and (tries + 1 >= Fathom.CATCHES or roll < 1 / 3)
end

return Fathom
