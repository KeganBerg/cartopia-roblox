--!strict
-- Halloran's Lab, the secret in the south cliffs: its rules (shared/CliffHall and LabRooms are its
-- rooms, LabDrive the driving; server/CliffLab keeps what a player has done, client/CliffLab draws
-- and runs it). A slate truck drives into the rock at night: flash its light pattern back and the
-- rock opens for good. Five experiments each hold a power core and a stopped clock. Set the cores in
-- the gravity wheel in the order the clocks stopped, drive all five in one last run, and the sixth
-- car, stuck to the ceiling since 1986, comes down.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Landscape = shared("Landscape")
local Hall = shared("CliffHall")
local Rooms = shared("LabRooms")

local Lab = {}

local LAB = Landscape.LAB

Lab.QUEST = "clifflab"
Lab.NAME = "Halloran's Lab"
Lab.CAR = "upside"
Lab.CAR_NAME = "The Upside"
Lab.AURA = "freefall"
Lab.TITLE = "Test Driver"
Lab.ORDER = Rooms.ORDER

-- Kegan's approved numbers (2026-12-27, "Build it as planned").
Lab.PRIZE = { car = Lab.CAR, aura = Lab.AURA, coins = 650000, gems = 6500 }
Lab.GOLD_PAY = 10000
Lab.ALL_GOLD = { coins = 75000, gems = 750, title = "Gravity Breaker" }
-- Seconds from GO to the core for gold; and what nobody does it under (server/CliffLab).
Lab.GOLD = { feather = 8, magnet = 28, bounce = 20, phase = 45, flip = 32 } :: { [string]: number }
Lab.FASTEST = { feather = 5, magnet = 15, bounce = 8, phase = 17, flip = 18 } :: { [string]: number }

-- ---- What's kept (with the side quests: a key's highest value is kept, so best times go in as -ms)

Lab.DOOR_KEY = "lab.door"
Lab.CORES_KEY = "lab.cores" -- all five are back
Lab.WHEEL_KEY = "lab.wheel"
Lab.UP_KEY = "lab.up" -- they've reached the sixth car
Lab.OUT_KEY = "lab.out" -- and driven it out
Lab.ALL_KEY = "lab.allgold"
function Lab.coreKey(id: string): string
	return `lab.core_{id}`
end
function Lab.goldKey(id: string): string
	return `lab.gold_{id}`
end
function Lab.bestKey(id: string): string
	return `lab.best_{id}`
end

export type State = {
	door: boolean, wheel: boolean, up: boolean, out: boolean, allGold: boolean,
	cores: { [string]: boolean }, gold: { [string]: boolean }, best: { [string]: number },
}

function Lab.fromState(st: { [string]: number }?): State
	local s = st or {}
	local function on(key: string): boolean
		return (s[key] or 0) > 0
	end
	local out: State = { door = on(Lab.DOOR_KEY), wheel = on(Lab.WHEEL_KEY), up = on(Lab.UP_KEY), out = on(Lab.OUT_KEY), allGold = on(Lab.ALL_KEY), cores = {}, gold = {}, best = {} }
	for _, id in Lab.ORDER do
		out.cores[id] = on(Lab.coreKey(id)) or nil :: any
		out.gold[id] = on(Lab.goldKey(id)) or nil :: any
		local b = s[Lab.bestKey(id)]
		out.best[id] = if b then -b else nil :: any
	end
	return out
end

-- As an attribute: "door,wheel,up,out,allGold|feather:1:0:7400|..." (core, gold, best in ms).
function Lab.encode(s: State): string
	local function bit(b: boolean?): string
		return if b then "1" else "0"
	end
	local parts = { bit(s.door) .. bit(s.wheel) .. bit(s.up) .. bit(s.out) .. bit(s.allGold) }
	for _, id in Lab.ORDER do
		table.insert(parts, `{id}:{bit(s.cores[id])}:{bit(s.gold[id])}:{s.best[id] or 0}`)
	end
	return table.concat(parts, "|")
end
function Lab.decode(text: string?): State
	local out = Lab.fromState(nil)
	for i, part in string.split(text or "", "|") do
		if i == 1 then
			out.door, out.wheel, out.up = string.sub(part, 1, 1) == "1", string.sub(part, 2, 2) == "1", string.sub(part, 3, 3) == "1"
			out.out, out.allGold = string.sub(part, 4, 4) == "1", string.sub(part, 5, 5) == "1"
		else
			local id, core, gold, best = string.match(part, "^(%a+):(%d):(%d):(%d+)$")
			if id and table.find(Lab.ORDER, id) then
				out.cores[id] = core == "1" or nil :: any
				out.gold[id] = gold == "1" or nil :: any
				local ms = tonumber(best) or 0
				out.best[id] = if ms > 0 then ms else nil :: any
			end
		end
	end
	return out
end
function Lab.count(s: State): number
	local n = 0
	for _, id in Lab.ORDER do
		if s.cores[id] then
			n += 1
		end
	end
	return n
end

-- ---- The five clocks --------------------------------------------------------------------------------

-- A steady roll for a player: the same on their screen and the server.
local function roll(seed: number): () -> number
	local x = seed % 2147483646 + 1
	return function(): number
		x = x * 48271 % 2147483647
		return x / 2147483647
	end
end

-- When each core was pulled that night, in minutes past twelve (12:05 to 5:55): five times at least
-- 25 minutes apart, on the five minutes, shared out among the chambers differently for every player.
function Lab.times(userId: number): { [string]: number }
	local r = roll(math.abs(userId) * 7919 + 1986)
	r()
	r()
	local spare = { r(), r(), r(), r(), r(), r() }
	local sum = 0
	for _, q in spare do
		sum += q
	end
	-- (350 minutes to fill: four gaps of 25 at least, the rest dealt out.)
	local at, times = 5, {}
	for i = 1, 5 do
		at += math.floor(spare[i] / sum * 240 / 5) * 5
		times[i] = at
		at += 25
	end
	local ids = table.clone(Lab.ORDER)
	for i = 5, 2, -1 do
		local k = math.floor(r() * i) + 1
		ids[i], ids[k] = ids[k], ids[i]
	end
	local out: { [string]: number } = {}
	for i, id in ids do
		out[id] = times[i]
	end
	return out
end
-- The chambers in the order their clocks stopped: how the cores go into the wheel.
function Lab.wheelOrder(userId: number): { string }
	local t = Lab.times(userId)
	local ids = table.clone(Lab.ORDER)
	table.sort(ids, function(a, b)
		return t[a] < t[b]
	end)
	return ids
end
Lab.WHEEL_WAIT = 60 -- seconds after a wrong order

-- ---- The rock that opens ----------------------------------------------------------------------------
-- The Terrain that sinks out of the way (client/CliffLab): nx by ny by nz voxels from (x, y, z), its
-- lowest row the ground's own. server/Landscape says what it's made of once it stands (attribute
-- ROCK_KEY on ReplicatedStorage, Lab.packRock), so every client puts it back just as it was.
Lab.ROCK = { x = LAB.x - 18, y = LAB.floor - 4, z = LAB.face - 2, nx = 9, ny = 8, nz = 3 }
Lab.ROCK_KEY = "CliffRock"
-- mats[x][y][z]: material numbers; full[x][y][z]: how full, 0..1.
function Lab.packRock(mats: any, full: any): string
	local out = {}
	local R = Lab.ROCK
	for x = 1, R.nx do
		for y = 1, R.ny do
			for z = 1, R.nz do
				table.insert(out, string.format("%d:%d", mats[x][y][z], math.floor(full[x][y][z] * 255 + 0.5)))
			end
		end
	end
	return table.concat(out, ",")
end
-- (nil, nil, 0 if it isn't whole.) Third: how full it is altogether.
function Lab.unpackRock(text: any): (any, any, number)
	local R = Lab.ROCK
	local cells = if type(text) == "string" then string.split(text, ",") else {}
	if #cells ~= R.nx * R.ny * R.nz then
		return nil, nil, 0
	end
	local mats: any, full: any, sum, i = {}, {}, 0, 0
	for x = 1, R.nx do
		mats[x], full[x] = {}, {}
		for y = 1, R.ny do
			mats[x][y], full[x][y] = {}, {}
			for z = 1, R.nz do
				i += 1
				local m, q = string.match(cells[i], "^(%d+):(%d+)$")
				if not m then
					return nil, nil, 0
				end
				mats[x][y][z], full[x][y][z] = tonumber(m), tonumber(q) :: number / 255
				sum += full[x][y][z]
			end
		end
	end
	return mats, full, sum
end

-- ---- The truck and its signal -----------------------------------------------------------------------

Lab.FLASHES = 5
Lab.LONG = 0.38 -- seconds held: longer than this is a long flash
-- Tonight's pattern, "S" and "L" (night: shared/SideQuests.nightId): two or three of each, and a
-- different one every night for twenty nights.
local PATTERNS = {}
for n = 0, 2 ^ Lab.FLASHES - 1 do
	local text, longs = "", 0
	for i = 0, Lab.FLASHES - 1 do
		local long = n // 2 ^ i % 2 == 1
		longs += if long then 1 else 0
		text ..= if long then "L" else "S"
	end
	if longs == 2 or longs == 3 then
		table.insert(PATTERNS, text)
	end
end
function Lab.pattern(night: number): string
	return PATTERNS[night * 7 % #PATTERNS + 1]
end

-- Where a car stops to flash: square in front of the rock.
Lab.SPOT = { x = LAB.x, y = LAB.floor, z = LAB.face - 34 }
Lab.SPOT_REACH = 22

-- The truck's way: along the Farm Loop from the west, up the track to the spot, then on into the rock.
local LOOP = Landscape.ROADS[Landscape.FARM_ROAD]
Lab.PATH = {} :: { { x: number, y: number, z: number, d: number } }
Lab.PAST = {} :: { { x: number, y: number, z: number, d: number } } -- and on past the turning, if it's seen you
do
	-- (The loop's points on its long south side, going +x.)
	local side = {}
	for _, p in LOOP do
		if p[2] > 5000 and p[1] > LAB.x - 1000 and p[1] < LAB.x + 700 then
			table.insert(side, { x = p[1], y = p[3], z = p[2] })
		end
	end
	table.sort(side, function(a, b)
		return a.x < b.x
	end)
	local function add(list: any, x: number, y: number, z: number)
		local last = list[#list]
		local d = if last then last.d + math.sqrt((x - last.x) ^ 2 + (y - last.y) ^ 2 + (z - last.z) ^ 2) else 0
		if not last or d - last.d > 1 then
			table.insert(list, { x = x, y = y, z = z, d = d })
		end
	end
	local LANE = 7 -- to the right of the road's middle, going +x (right is +z)
	for _, p in side do
		if p.x < LAB.x - 26 then
			add(Lab.PATH, p.x, p.y, p.z + LANE)
		end
		add(Lab.PAST, p.x, p.y, p.z + LANE)
	end
	Lab.TURN = Lab.PATH[#Lab.PATH].d
	-- (Round the corner in an arc onto the track.)
	local e = Lab.PATH[#Lab.PATH]
	local tz = e.z + 26
	local tx = Landscape.labTrackX(math.max(tz, LAB.z0))
	for i = 1, 7 do
		local t = i / 8
		local x = (1 - t) ^ 2 * e.x + 2 * t * (1 - t) * tx + t * t * tx
		local z = (1 - t) ^ 2 * e.z + 2 * t * (1 - t) * e.z + t * t * tz
		local d, top = Landscape.labTrack(x, z)
		add(Lab.PATH, x, if top and d < 14 then top else e.y, z)
	end
	for z = math.ceil(tz / 8) * 8, LAB.face - 34, 8 do
		local x = Landscape.labTrackX(z)
		local _, top = Landscape.labTrack(x, z)
		add(Lab.PATH, x, top or e.y, z)
	end
	add(Lab.PATH, LAB.x, LAB.floor, LAB.face - 34)
	Lab.STOP = Lab.PATH[#Lab.PATH].d
	add(Lab.PATH, LAB.x, LAB.floor, LAB.face + 60)
end

-- A spot `d` studs along a way, and its heading (yaw about y: 0 looks along -z).
function Lab.along(list: { any }, d: number): (number, number, number, number)
	local n = #list
	d = math.clamp(d, 0, list[n].d)
	local lo, hi = 1, n - 1
	while lo < hi do
		local mid = (lo + hi + 1) // 2
		if list[mid].d <= d then
			lo = mid
		else
			hi = mid - 1
		end
	end
	local a, b = list[lo], list[lo + 1]
	local t = (d - a.d) / math.max(b.d - a.d, 0.01)
	return a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t, a.z + (b.z - a.z) * t, math.atan2(-(b.x - a.x), -(b.z - a.z))
end

Lab.DOOR_TIME = 2.6 -- seconds the rock takes to roll aside
Lab.TRUCK_SPEED = 58
Lab.TRACK_SPEED = 34
Lab.EVERY = 96 -- seconds between runs
Lab.NOTICE = 38 -- studs: this close behind it on the road, it's seen you
Lab.FLASH_GAP = 0.34
Lab.SHORT_ON, Lab.LONG_ON = 0.2, 0.7
-- When the truck has got where, in seconds from its run's start.
Lab.AT_TURN = Lab.TURN / Lab.TRUCK_SPEED
Lab.AT_STOP = Lab.AT_TURN + (Lab.STOP - Lab.TURN) / Lab.TRACK_SPEED
function Lab.flashEnd(pattern: string): number
	local t = Lab.AT_STOP + 1.4
	for i = 1, #pattern do
		t += (if string.sub(pattern, i, i) == "L" then Lab.LONG_ON else Lab.SHORT_ON) + Lab.FLASH_GAP
	end
	return t
end
-- The truck `t` seconds into a run (spooked: it saw somebody): how far along which way, whether its
-- full beams flash, how far open the rock is for it (0..1); nil once it's gone.
function Lab.truck(t: number, pattern: string, spooked: boolean): ({ any }?, number, boolean, number)
	if t < 0 then
		return nil, 0, false, 0
	end
	if spooked then
		local d = t * Lab.TRUCK_SPEED
		return if d < Lab.PAST[#Lab.PAST].d then Lab.PAST else nil, d, false, 0
	end
	if t < Lab.AT_TURN then
		return Lab.PATH, t * Lab.TRUCK_SPEED, false, 0
	elseif t < Lab.AT_STOP then
		return Lab.PATH, Lab.TURN + (t - Lab.AT_TURN) * Lab.TRACK_SPEED, false, 0
	end
	local on = false
	local at = Lab.AT_STOP + 1.4
	for i = 1, #pattern do
		local long = if string.sub(pattern, i, i) == "L" then Lab.LONG_ON else Lab.SHORT_ON
		if t >= at and t < at + long then
			on = true
		end
		at += long + Lab.FLASH_GAP
	end
	local open = math.clamp((t - at - 0.4) / Lab.DOOR_TIME, 0, 1)
	local go = at + 0.4 + Lab.DOOR_TIME
	if t < go then
		return Lab.PATH, Lab.STOP, on, open
	end
	local d = Lab.STOP + (t - go) * 22
	local gone = d >= Lab.PATH[#Lab.PATH].d
	-- (In, and the rock rolls shut behind it.)
	local shut = go + (Lab.PATH[#Lab.PATH].d - Lab.STOP) / 22
	return if gone then nil else Lab.PATH, d, false, 1 - math.clamp((t - shut + 0.6) / Lab.DOOR_TIME, 0, 1)
end

-- ---- Places in the world ----------------------------------------------------------------------------

-- The hall's frame: u, y, v (shared/CliffHall) to the world and back.
function Lab.world(u: number, y: number, v: number): (number, number, number)
	return LAB.x + u, LAB.floor + y, LAB.face + v
end
function Lab.into(x: number, y: number, z: number): (number, number, number)
	return x - LAB.x, y - LAB.floor, z - LAB.face
end
-- Inside the rock: the tunnel, the hall and its rooms.
function Lab.inHall(x: number, y: number, z: number): boolean
	local u, h, v = Lab.into(x, y, z)
	if h < -8 or h > Hall.H + 4 or v < 2 or v > Hall.V1 + 4 then
		return false
	elseif v < Hall.V0 then
		return math.abs(u) < Hall.TUNNEL_W + 4 and h < Hall.TUNNEL_H + 4
	end
	return u < Hall.W + 8 and u > -Hall.W - Hall.ROOM_DEEP - 4
end
-- Anywhere of the lab's: "hall", or the experiment (or last run) they're in.
function Lab.where(x: number, y: number, z: number): string?
	if x < LAB.x - 420 or x > LAB.x + 480 or z < LAB.face - 80 then
		return nil
	end
	return if Lab.inHall(x, y, z) then "hall" else Rooms.where(x, y, z)
end
function Lab.inside(x: number, y: number, z: number): boolean
	return Lab.where(x, y, z) ~= nil
end
-- In front of a gate, nose to the hall.
function Lab.gateOut(id: string): (number, number, number)
	for i, g in Hall.GATES do
		if g.id == id then
			return Lab.world(-Hall.W + 26, 0, Hall.GATE_V[i])
		end
	end
	return Lab.world(0, 0, Hall.V0 + 20)
end
-- The gate a car at (x, y, z) is driving into, nil for none.
function Lab.gateAt(x: number, y: number, z: number): string?
	local u, h, v = Lab.into(x, y, z)
	if h > 14 or h < -2 or u > -Hall.W + 11 or u < -Hall.W - 4 then
		return nil
	end
	for i, g in Hall.GATES do
		if math.abs(v - Hall.GATE_V[i]) < 11 then
			return g.id
		end
	end
	return nil
end
do
	local W = Hall.WHEEL
	local x, y, z = Lab.world(W.u, 3, W.v - 22)
	Lab.DESK = { x = x, y = y, z = z }
	local U = Hall.UPSIDE
	local ux, uy, uz = Lab.world(U.u, U.y - 5, U.v)
	Lab.UPSIDE = { x = ux, y = uy, z = uz }
	-- Where it comes down to, and where a player's put beside it.
	local dx, dy, dz = Lab.world(U.u, 0, U.v)
	Lab.DOWN = { x = dx, y = dy, z = dz }
	-- Out on the track, in front of the rock.
	Lab.OUTSIDE = { x = LAB.x, y = LAB.floor, z = LAB.face - 34 }
end

-- ---- The last run -----------------------------------------------------------------------------------

Lab.RUN_TIME = 90

-- ---- Words ------------------------------------------------------------------------------------------

-- The five cassettes (their recorders: shared/CliffHall "log:1".."log:5").
Lab.LOGS = {
	{ room = "reception", title = "Night log 1", text = "Halloran, October 1986. Five experiments, five cores, one gravity wheel. Tonight we wake it. If this works, a road can go anywhere." },
	{ room = "lockers", title = "Night log 2", text = "Wendell brought tea. I pulled each core myself, one after another, and every time the clock in that chamber stopped dead. Odd. I shall write the times down in the morning." },
	{ room = "workshop", title = "Night log 3", text = "The sixth car has my magnet wheels. She took the wall like it was a Sunday lane. Then the lights dipped, and she did not come down." },
	{ room = "control", title = "Night log 4", text = "The wheel only turns when the cores go in the way they came out: the first one pulled goes first. Get it wrong and it throws all five on the floor." },
	{ room = "office", title = "Night log 5", text = "They are sealing the lab. She is still up there with her keys in. Somebody will have to go and get her. All five, in one drive. I know it can be done." },
}
Lab.NOTES = {
	book = "Visitor book, 1986. Thirty names, all signed out. One is scratched through: I. HALLORAN, in 21:40, never out.",
	board = "Her sums fill the board. At the bottom, underlined twice: up = down?",
	safe = "The safe is open and nearly empty. One photograph: six cars in a row. On the back, in pencil: \"she liked the sixth best.\"",
	locker = "Half a torn photo is taped inside: a woman in a lab coat, laughing, upside down.",
	crate = "A steel-banded crate, stamped BUNKER 9. Whoever sent it wanted heavy things to weigh nothing.",
	core = "One lamp for each core you bring back.",
}

-- What Wendell says next (s: their state, seed: turns through his small talk).
function Lab.wendell(s: State, seed: number): string
	local n = Lab.count(s)
	if s.out then
		return ({ "Forty years I looked up at that car. The ceiling looks bare now. Good.", "She'd have liked you, the doctor would. Kettle's on.", "Five golds, and I'll put your name on the board myself." })[seed % 3 + 1]
	elseif s.up then
		return "You got her down! Take her out through the tunnel. She's waited long enough."
	elseif s.wheel then
		return "The wheel's awake! All five, one drive, up the wall to the ceiling. Go to the desk when you're ready."
	elseif n >= 5 then
		return ({ "All five! Now the wheel. She always set them the way the night went.", "Every clock stopped when its core came out. First to stop goes in first.", "Mind the one in the maze. It's hung back to front." })[seed % 3 + 1]
	elseif n == 0 then
		return "Well, a visitor. The doctor's experiments still run. Drive your car into any gate and see what it does to it."
	end
	local hints = {
		feather = "Feather Field: line up from the left, hit the ramp at a steady speed, not flat out. Through all four rings or the core stays shut.",
		magnet = "Magnet Mile: the pale plates switch off on a beat. There's always one lane lit.",
		bounce = "Bounce Shaft: hold the button as you land and you'll go twice as high. Up first, then over.",
		phase = "The maze: work it backwards. What colour is the last wall before the core?",
		flip = "Flip Tunnel: flip early. It takes a moment to land on the other side.",
	} :: { [string]: string }
	local left = {}
	for _, id in Lab.ORDER do
		if not s.cores[id] then
			table.insert(left, id)
		end
	end
	return hints[left[seed % #left + 1]]
end

return Lab
