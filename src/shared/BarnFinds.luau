--!strict
-- Barn finds (Roblox only; Kegan tapped "Build it as planned", 2026-12-24). Every week, from
-- Monday 00:00 UTC, five of the farmland's barns and one hidden old shed in the countryside's woods
-- each hold a rusty classic car under a tarp: the same barns and the same cars for everyone, so
-- friends can tip each other off ("the green barn with the giant sheep has a Silver Wing!").
--
--   find    Rusty's menu (Find cars tab) shows this week's six as pictures: each barn's paint with
--           its giant gate figure, the hidden shed as trees; the car's dark shape in its rarity's
--           colour; a tick once found. Tap one: a beam of light over it shows the way.
--   open    on foot, press E at the barn's closed doors: they slide open.
--   pull    hold E on the tarp for 2 seconds: it comes off and the exact car shows on a card.
--   tow     get back in your car: the rusty classic hooks on behind and you drive it into your
--           own town (towing holds your speed to TOW_SPEED). Warp, call or swap your car, or leave
--           the game, and it goes back to its barn, still yours to fetch until the week ends.
--   restore at home it joins Rusty's lot (data.STORAGE_MAX) and restores in a bay like any
--           rescued car (restore time and cost unchanged), then you name it.
--
-- Paid when the car rolls into your town (PAY by rarity, the shed its own), once per find; all six
-- in one week adds FULL_WEEK; finds over all weeks give MILESTONES. Prizes, odds and pay were
-- shown to Kegan before going in: ask him before changing any number here.
--
-- Plain arithmetic, so the tests, the server and the client share it: server/BarnFinds keeps each
-- player's record, checks pulls and deliveries and pays; client/BarnFinds draws the doors, the tarp,
-- the tow and the way there; client/Popups/BarnFinds the cards; client/Rescue the menu's card.

local roblox: any = (getfenv(1) :: any).game
local function shared(name: string): any
	return if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name))
		else (require :: any)("./" .. name)
end

local Landscape = shared("Landscape")
local FarmProps = shared("FarmProps")
local Sheds = shared("BarnSheds")

local BarnFinds = {}

BarnFinds.WEEK = 7 * 86400
-- 1970-01-05 00:00 UTC, the first Monday: weeks start then.
BarnFinds.MONDAY = 4 * 86400
BarnFinds.BARNS = 5 -- farm barns a week
BarnFinds.SLOTS = BarnFinds.BARNS + 1 -- and the shed, the last slot
-- Seconds to hold E on the tarp; how near (studs) your feet must be to it.
BarnFinds.HOLD = 2
BarnFinds.REACH = 13
-- Towing: your car's top speed and pull are held to this share.
BarnFinds.TOW_SPEED = 0.7
-- The "Barn find nearby!" card shows within this many studs of a find you haven't towed home.
BarnFinds.NEARBY = 300

-- What hides in the barns: the game's 10 classic rescue cars (data.ts rescueOnly), by rarity, and
-- each farm barn's chance of each rarity (out of 100). The hidden shed always holds a Rare.
BarnFinds.CARS = {
	common = { "bug", "woodie", "hauler", "cruiser" },
	scarce = { "buggy", "bandit", "speedster" },
	rare = { "lemans", "gullwing", "nightfall" },
} :: { [string]: { string } }
BarnFinds.ODDS = { { "common", 50 }, { "scarce", 35 }, { "rare", 15 } }
BarnFinds.RARITY_COLOR = { common = "#90a4ae", scarce = "#1e88e5", rare = "#ff9800" } :: { [string]: string }
BarnFinds.RARITY_NAME = { common = "Common", scarce = "Scarce", rare = "Rare" } :: { [string]: string }

-- Paid on top of the car when it rolls into your town (Kegan's approved table, 2026-12-24).
export type Pay = { coins: number, xp: number, gems: number }
BarnFinds.PAY = {
	common = { coins = 1000, xp = 50, gems = 0 },
	scarce = { coins = 2500, xp = 100, gems = 0 },
	rare = { coins = 6000, xp = 200, gems = 10 },
	shed = { coins = 6000, xp = 200, gems = 20 },
} :: { [string]: Pay }
-- All six towed home in one week: a Lucky Potion (2x luck, 5 min: shared/RollOdds.POTIONS) and gems.
BarnFinds.FULL_WEEK = { potion = "lucky", gems = 25 }
-- Once-ever prizes for barn finds towed home over all weeks.
BarnFinds.MILESTONES = {
	{ at = 5, title = "Barn Hunter" },
	{ at = 15, aura = "rustdust" },
	{ at = 30, title = "Barn Legend", car = "hayloft" },
}
BarnFinds.AURA_NAME = "Rust Dust"
BarnFinds.CAR_NAME = "Hayloft Special"

local function hash(a: number, b: number, c: number?): number
	local h = math.sin(a * 127.1 + b * 311.7 + (c or 0) * 74.7) * 43758.5453
	return h - math.floor(h)
end

function BarnFinds.weekOf(t: number): number
	return math.floor((t - BarnFinds.MONDAY) / BarnFinds.WEEK)
end
-- When week w starts and ends (os.time seconds).
function BarnFinds.weekStart(w: number): number
	return BarnFinds.MONDAY + w * BarnFinds.WEEK
end
function BarnFinds.weekEnds(w: number): number
	return BarnFinds.weekStart(w + 1)
end

-- ---------------------------------------------------------------------------------------------
-- Where: the barns

-- The barn's middle in its farm's frame (shared/FarmProps.pieces: orchards stand it further back).
function BarnFinds.barnUV(f: any): (number, number)
	local flip = FarmProps.flip(f.seed)
	if f.kind == "orchard" then
		return -38 * flip, 42
	end
	return -22 * flip, 10
end
BarnFinds.BARN_W, BarnFinds.BARN_D = 38, 30 -- FarmProps' barn
BarnFinds.FLOOR = 1.8 -- its floor over the yard frame

-- Farm (u, v, y over the yard frame) to world, as client/Farmland places the farm's pieces: the
-- frame stands at the yard's level less FarmProps.SINK, its X along the road (ax, az), Z away.
function BarnFinds.farmPoint(f: any, u: number, y: number, v: number): (number, number, number)
	return f.x + f.ax * u + f.ox * v, f.y - FarmProps.SINK + y, f.z + f.az * u + f.oz * v
end

-- Every farm that has a barn (a windmill farm has none), in order round the world's middle.
local barnFarms: { any }? = nil
function BarnFinds.barnFarms(): { any }
	if barnFarms then
		return barnFarms
	end
	local list = {}
	for _, f in Landscape.FARMS do
		if f.kind ~= "windmill" then
			table.insert(list, f)
		end
	end
	table.sort(list, function(a, b)
		return math.atan2(a.z, a.x) < math.atan2(b.z, b.x)
	end)
	barnFarms = list
	return list
end

-- ---------------------------------------------------------------------------------------------
-- This week's finds

export type Slot = {
	slot: number, -- 1..BARNS the barns, SLOTS the shed
	kind: string, -- "barn" | "shed"
	farm: any?, -- the barn's farm (shared/Landscape.FARMS entry)
	shed: any?, -- the shed (shared/BarnSheds entry)
	id: string, -- saved in no record: for logs and tests ("farm12", "shed3")
	model: string, -- the car (data.carDef id)
	rarity: string, -- "common" | "scarce" | "rare"
	-- Where the car stands (world), the way its nose points (yaw, radians: a car model faces +Z),
	-- the floor's level under it, and the doorway's middle (world) the doors are opened from.
	x: number,
	y: number,
	z: number,
	yaw: number,
	door: { number },
	lamp: { number }, -- the lantern's spot on the floor (world)
	-- The building's look for the menu's picture: paint colour and figure emoji (a barn), or none.
	paint: string?,
	icon: string,
}

-- From this week on, a week's barns never repeat a car while its rarity has another not yet used
-- (the rarity odds are unchanged). Earlier weeks keep the cars they were given.
BarnFinds.VARIED_FROM = 2973 -- Monday 2026-12-28

local function rollCar(r1: number, r2: number, used: { [string]: boolean }?): (string, string)
	local roll, acc = r1 * 100, 0
	local rarity = "common"
	for _, o in BarnFinds.ODDS do
		acc += o[2]
		if roll < acc then
			rarity = o[1]
			break
		end
	end
	local list = BarnFinds.CARS[rarity]
	local k = math.floor(r2 * #list) % #list
	if used then
		for step = 0, #list - 1 do
			local id = list[1 + (k + step) % #list]
			if not used[id] then
				used[id] = true
				return id, rarity
			end
		end
	end
	return list[1 + k], rarity
end

-- Where the car stands in a barn (farm u, v; nose along +u or -u): in the front half, clear of the
-- stalls (-u wall), the loft's ladder and posts (behind), the workbench and buckets (+u wall). The
-- wheelbarrow that stands there is moved aside while a car is in (client/BarnFinds).
BarnFinds.CAR_U, BarnFinds.CAR_V = -1, -7.5 -- from the barn's middle
-- The barn's pieces (shared/FarmProps barnInside) moved out of the car's way while it's there.
BarnFinds.MOVE_ASIDE = { Barrow = true, BarrowWheel = true, BarrowHandle = true } :: { [string]: boolean }
-- The room a car takes (studs, at the size cars are driven: server/Drive.SCALE): along its nose,
-- across, up. The longest classic (the Liberty Endurance GT) is about 14 long.
BarnFinds.CAR_BOX = { 15, 7.4, 5.5 }
-- The warm lantern on the floor by the car (client/BarnFinds), so the inside shows at night: beside
-- the car's front wheel, on the doorway's side. Returns (u, v) in the barn's or shed's own frame
-- (the barn's middle; the shed's middle), from the car's spot and which way its nose points.
BarnFinds.LAMP_SIDE = 1.2 -- studs out from the car's side
BarnFinds.LAMP_BOX = { 1, 1.9, 1 } -- the lantern's room (across, high, across)
function BarnFinds.barnLamp(turn: number): (number, number)
	return BarnFinds.CAR_U + turn * BarnFinds.CAR_BOX[1] * 0.22, BarnFinds.CAR_V - BarnFinds.CAR_BOX[2] / 2 - BarnFinds.LAMP_SIDE
end

local function barnSlot(i: number, f: any, model: string, rarity: string, turn: number): Slot
	local bu, bv = BarnFinds.barnUV(f)
	local look = FarmProps.look(f.kind, f.seed)
	local x, y, z = BarnFinds.farmPoint(f, bu + BarnFinds.CAR_U, BarnFinds.FLOOR, bv + BarnFinds.CAR_V)
	local dx, _, dz = BarnFinds.farmPoint(f, bu, 0, bv - BarnFinds.BARN_D / 2 - 2)
	-- (The farm's +u is (ax, az); a car model's nose is its +Z, so yaw = atan2(dir.x, dir.z).)
	local yaw = math.atan2(f.ax * turn, f.az * turn)
	local lu, lv = BarnFinds.barnLamp(turn)
	local lx, ly, lz = BarnFinds.farmPoint(f, bu + lu, BarnFinds.FLOOR, bv + lv)
	return {
		lamp = { lx, ly, lz },
		slot = i,
		kind = "barn",
		farm = f,
		id = `farm{f.seed}`,
		model = model,
		rarity = rarity,
		x = x,
		y = y,
		z = z,
		yaw = yaw,
		door = { dx, f.y - FarmProps.SINK, dz },
		paint = look.paint.c,
		icon = look.figure.icon,
	}
end

-- The shed's floor over its ground's highest point, and the car's spot in it (shed u, v: nose to
-- the doors at -v). (shared/BarnShed builds the shed round it.)
BarnFinds.SHED_FLOOR = 0.6
BarnFinds.SHED_CAR_V = -1.5
function BarnFinds.shedLamp(): (number, number)
	return BarnFinds.CAR_BOX[2] / 2 + BarnFinds.LAMP_SIDE, BarnFinds.SHED_CAR_V - BarnFinds.CAR_BOX[1] * 0.22
end

function BarnFinds.shedPoint(s: any, u: number, y: number, v: number): (number, number, number)
	local c, n = math.cos(s.yaw), math.sin(s.yaw)
	-- (CFrame.Angles(0, yaw, 0): its X is (cos, 0, -sin), its Z (sin, 0, cos).)
	return s.x + c * u + n * v, s.y + y, s.z - n * u + c * v
end

local function shedSlot(i: number, s: any, model: string): Slot
	local x, y, z = BarnFinds.shedPoint(s, 0, BarnFinds.SHED_FLOOR, BarnFinds.SHED_CAR_V)
	local dx, _, dz = BarnFinds.shedPoint(s, 0, 0, -12)
	local lu, lv = BarnFinds.shedLamp()
	local lx, ly, lz = BarnFinds.shedPoint(s, lu, BarnFinds.SHED_FLOOR, lv)
	return {
		lamp = { lx, ly, lz },
		slot = i,
		kind = "shed",
		shed = s,
		id = s.id,
		model = model,
		rarity = "rare",
		x = x,
		y = y,
		z = z,
		-- (Nose to the doors, the shed's -Z.)
		yaw = s.yaw + math.pi,
		door = { dx, s.y, dz },
		paint = nil,
		icon = "🌲",
	}
end

local cache: { [number]: { Slot } } = {}
-- Week w's six finds (the barns first, then the shed). The barns are one from each fifth of the
-- way round the world, so they're spread out; the shed goes round all twelve before any repeats.
function BarnFinds.slots(w: number): { Slot }
	local got = cache[w]
	if got then
		return got
	end
	local out: { Slot } = {}
	local farms = BarnFinds.barnFarms()
	local n = #farms
	local spin = math.floor(hash(w, 1) * n)
	local used: { [string]: boolean }? = if w >= BarnFinds.VARIED_FROM then {} else nil
	for i = 1, BarnFinds.BARNS do
		local lo = math.floor((i - 1) * n / BarnFinds.BARNS)
		local hi = math.floor(i * n / BarnFinds.BARNS) - 1
		local k = lo + math.floor(hash(w, 2, i) * (hi - lo + 1)) % (hi - lo + 1)
		local f = farms[(k + spin) % n + 1]
		local model, rarity = rollCar(hash(w, 3, i), hash(w, 4, i), used)
		local turn = if hash(w, 5, i) < 0.5 then 1 else -1
		table.insert(out, barnSlot(i, f, model, rarity, turn))
	end
	local s = Sheds[(w * 5) % #Sheds + 1]
	local rare = BarnFinds.CARS.rare
	table.insert(out, shedSlot(BarnFinds.SLOTS, s, rare[1 + math.floor(hash(w, 6) * #rare) % #rare]))
	cache[w] = out
	-- (Keep the cache small: a long-running server sees a new week now and then.)
	cache[w - 2] = nil
	return out
end

function BarnFinds.slot(w: number, i: number): Slot?
	return BarnFinds.slots(w)[i]
end

-- The pay for towing slot's car home.
function BarnFinds.payFor(slot: Slot): Pay
	return if slot.kind == "shed" then BarnFinds.PAY.shed else BarnFinds.PAY[slot.rarity]
end

-- Whether feet at (x, y, z) can pull slot's tarp.
function BarnFinds.canPull(slot: Slot, x: number, y: number, z: number): boolean
	return (x - slot.x) ^ 2 + (z - slot.z) ^ 2 <= BarnFinds.REACH * BarnFinds.REACH and math.abs(y - slot.y) < 8
end

-- ---------------------------------------------------------------------------------------------
-- A player's record: { week, got (slots towed home this week), total (over all weeks), full (the
-- week the full-week prize was paid), ms (milestones given, by index) }

export type Record = { week: number, got: { number }, total: number, full: number, ms: { number } }

function BarnFinds.clean(raw: any): Record
	local r: Record = { week = -1, got = {}, total = 0, full = -1, ms = {} }
	if type(raw) ~= "table" then
		return r
	end
	r.week = if type(raw.week) == "number" then raw.week else -1
	r.total = if type(raw.total) == "number" then math.max(0, math.floor(raw.total)) else 0
	r.full = if type(raw.full) == "number" then raw.full else -1
	for _, k in (if type(raw.got) == "table" then raw.got else {}) do
		if type(k) == "number" and k >= 1 and k <= BarnFinds.SLOTS and not table.find(r.got, k) then
			table.insert(r.got, k)
		end
	end
	for _, k in (if type(raw.ms) == "table" then raw.ms else {}) do
		if type(k) == "number" and BarnFinds.MILESTONES[k] and not table.find(r.ms, k) then
			table.insert(r.ms, k)
		end
	end
	return r
end

-- Slots towed home in week w.
function BarnFinds.gotIn(r: Record, w: number): { number }
	return if r.week == w then r.got else {}
end
function BarnFinds.has(r: Record, w: number, slot: number): boolean
	return r.week == w and table.find(r.got, slot) ~= nil
end

-- The record after towing slot home in week w (a copy), whether that finished the week (all six:
-- the full-week prize, once), and the milestones newly reached (indexes). nil if already got.
function BarnFinds.deliver(r: Record, w: number, slot: number): (Record?, boolean, { number })
	if BarnFinds.has(r, w, slot) then
		return nil, false, {}
	end
	local got = if r.week == w then table.clone(r.got) else {}
	table.insert(got, slot)
	local new: Record = { week = w, got = got, total = r.total + 1, full = r.full, ms = table.clone(r.ms) }
	local full = #got >= BarnFinds.SLOTS and r.full ~= w
	if full then
		new.full = w
	end
	local won = {}
	for i, m in BarnFinds.MILESTONES do
		if new.total >= m.at and not table.find(new.ms, i) then
			table.insert(new.ms, i)
			table.insert(won, i)
		end
	end
	return new, full, won
end

-- The record as the player's "Barn" attribute: "week|got,got|total".
function BarnFinds.encode(r: Record): string
	return `{r.week}|{table.concat(r.got, ",")}|{r.total}`
end
function BarnFinds.decode(s: any): Record
	local r: Record = { week = -1, got = {}, total = 0, full = -1, ms = {} }
	if type(s) ~= "string" then
		return r
	end
	local w, g, t = string.match(s, "^(%-?%d+)|([%d,]*)|(%d+)$")
	if not w then
		return r
	end
	r.week = tonumber(w) :: number
	r.total = tonumber(t) :: number
	for _, k in string.split(g :: string, ",") do
		local n = tonumber(k)
		if n then
			table.insert(r.got, n)
		end
	end
	return r
end

-- The tow as the player's "BarnTow" attribute ("week:slot:model") and back.
function BarnFinds.towTag(w: number, slot: number, model: string): string
	return `{w}:{slot}:{model}`
end
function BarnFinds.readTow(s: any): (number?, number?, string?)
	if type(s) ~= "string" then
		return nil, nil, nil
	end
	local w, k, m = string.match(s, "^(%-?%d+):(%d+):([%w_]+)$")
	if not w then
		return nil, nil, nil
	end
	return tonumber(w), tonumber(k), m
end

-- Short time left: "3D 4H", "5H 20M", "12M".
function BarnFinds.left(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	local d, h, m = seconds // 86400, (seconds % 86400) // 3600, (seconds % 3600) // 60
	if d > 0 then
		return `{d}D {h}H`
	elseif h > 0 then
		return `{h}H {m}M`
	end
	return `{math.max(1, m)}M`
end

return BarnFinds
