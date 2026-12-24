--!strict
-- Team heists in Meridian (Kegan's pick, plan and prizes approved 2026-12-24, "Build it as shown").
-- A crew of one to four friends plans a job at the planning table in The Hideout (the garage behind
-- the Meridian Reserve, shared/Reserve), rolls out to the bank, cracks it (the Hacker matches the
-- alarm panel's wires, the Driller keeps the vault drill cool), carries the cash bags out to the
-- getaway van one at a time, and then has to lose the police (the chase is server/Chase and
-- client/Police's, forced on for the heist). Every crew member who gets away is paid the WHOLE take
-- (no split); busted loses only the heist's take.
--
--   server/Heists      the crews, the lobby, the jobs, the bags, the alarm, the pay and records
--   client/Heist       the bank's heist props from the server, the wires and drill on the card,
--                      the bag on your back (slow walking), the vault hidden while it's open
--   client/Popups/Heist the plan card, the crew card in the top stack, the result card
--
-- Built in parts (the plan's build order): 1 the Reserve building, The Hideout and the Corner Bank
-- Job; 2 the Meridian Reserve heist (guards, cameras, vault door); 3 the Diamond Exchange; 4 the
-- Bullion car, the titles and the BIGGEST SCORE board. A heist is offered only once it's `ready`.
--
-- Plain arithmetic (the heists, the pay, the bank's spots, the drill, the records), so the tests can
-- use it and the server and every client agree.

local env = (getfenv(1) :: any)
local function shared(name: string): any
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Heists = {}

---------------------------------------------------------------------------------------------------
-- The heists (Kegan approved 2026-12-24). Pay: a bag is worth `bagUnits` units, one unit grows with
-- the player's level like the police chases' bounty (150 + 25 a level: 400 at level 10), and every
-- escaper gets the whole take.

export type Def = {
	id: string,
	name: string,
	icon: string,
	stars: number, -- the wanted stars the alarm brings
	bags: number,
	bagUnits: number,
	xp: number,
	gems: number,
	crewMin: number,
	crewMax: number,
	-- Escaped heists of another kind first (the Diamond Exchange after three Reserve heists).
	needs: { [string]: number }?,
	ready: boolean, -- built and offered at the table
}

Heists.LIST = {
	{ id = "corner", name = "Corner Bank Job", icon = "🏦", stars = 2, bags = 6, bagUnits = 0.5, xp = 80, gems = 0, crewMin = 1, crewMax = 4, ready = true },
	{ id = "reserve", name = "Meridian Reserve", icon = "🏛", stars = 3, bags = 10, bagUnits = 1, xp = 160, gems = 5, crewMin = 1, crewMax = 4, ready = true },
	{ id = "diamond", name = "Diamond Exchange", icon = "💎", stars = 4, bags = 14, bagUnits = 1.5, xp = 280, gems = 15, crewMin = 2, crewMax = 4, needs = { reserve = 3 }, ready = true },
} :: { Def }
Heists.BY_ID = {} :: { [string]: Def }
for _, d in Heists.LIST do
	Heists.BY_ID[d.id] = d
end

-- One unit of coins at this level (the police chase's: 150 + 25 a level).
function Heists.unit(level: number): number
	return 150 + 25 * math.max(1, math.floor(level))
end

export type Pay = { coins: number, xp: number, gems: number }

-- What one escaper is paid for `bags` bags in the van at their level. Nothing in the van, nothing.
function Heists.pay(d: Def, bags: number, level: number): Pay
	local n = math.clamp(math.floor(bags), 0, d.bags)
	if n <= 0 then
		return { coins = 0, xp = 0, gems = 0 }
	end
	return { coins = math.floor(n * d.bagUnits * Heists.unit(level) + 0.5), xp = d.xp, gems = d.gems }
end

-- The whole take (every bag in the van), as the plan card shows it.
function Heists.take(d: Def, level: number): Pay
	return Heists.pay(d, d.bags, level)
end

---------------------------------------------------------------------------------------------------
-- The clock and the rules.

Heists.LOBBY = 30 -- seconds the crew lobby waits before rolling out (the planner can go sooner)
Heists.ALARM = 180 -- seconds inside before the alarm goes off on its own
Heists.FOOT_GRACE = 20 -- seconds after the alarm before the police reach anyone still on foot
Heists.ROLL_OFF = 160 -- studs from the bank's door at the wheel: the getaway's begun (the alarm)
Heists.GETAWAY = 140 -- studs from the bank's door: only past this can the police lose a crew (no getting away
-- by hiding in the bank)
Heists.COOLDOWN = 15 * 60 -- seconds between two of the same heist, for each player
Heists.END_AFTER = 15 * 60 -- a heist still going this long after the roll-out is over
Heists.NEAR = 12 -- studs from a job's spot to work it
Heists.BAG_NEAR = 9 -- studs from a bag (or the van's back doors) to grab (or load) it
Heists.HACK_MIN = 3 -- seconds: the wires can't be matched quicker than this
Heists.DRILL_TIME = 20 -- seconds of drilling opens the vault
Heists.HEAT_TIME = 6 -- seconds of drilling from cold to jammed
Heists.HOT = 0.7 -- heat from here on is red: COOL works (and the drill jams at 1)
Heists.SLOW = 0.6 -- walking pace with a bag on your back
Heists.WIRES = { "#ff4d5e", "#3fa9ff", "#ffd23f", "#4be37a" } -- the panel's four wires

-- The wires' sockets for a panel, shuffled by `seed`: sockets[i] is the wire (1..4) that goes in
-- socket i. Never already in order.
function Heists.sockets(seed: number): { number }
	local s = { 1, 2, 3, 4 }
	local x = math.floor(math.abs(seed)) % 2147483647 + 1
	for i = 4, 2, -1 do
		x = (x * 48271) % 2147483647
		local j = x % i + 1
		s[i], s[j] = s[j], s[i]
	end
	if s[1] == 1 and s[2] == 2 and s[3] == 3 and s[4] == 4 then
		s[1], s[2] = 2, 1
	end
	return s
end

-- The drill after `dt` seconds with someone at it: progress (0..1) goes up while it isn't jammed;
-- heat rises until it jams at 1 (COOL brings it back to 0).
function Heists.drill(progress: number, heat: number, dt: number): (number, number)
	if heat >= 1 then
		return progress, 1
	end
	return math.min(1, progress + dt / Heists.DRILL_TIME), math.min(1, heat + dt / Heists.HEAT_TIME)
end

-- Whether COOL works at this heat (only once it's red).
function Heists.canCool(heat: number): boolean
	return heat >= Heists.HOT
end

---------------------------------------------------------------------------------------------------
-- Where: the Corner Bank Job's bank (one of Meridian's bank shops, a new one every hour), and the
-- spots inside it in the shop's own frame (shared/Interiors: a across its front, b in from the
-- glass, the bank's vault on the back wall at a = -W/2 + 7).

export type Bank = {
	key: string,
	seed: number,
	name: string,
	district: string?,
	x: number,
	y: number,
	z: number,
	yaw: number,
	w: number,
	-- The getaway van's spot at the kerb outside.
	cx: number,
	cy: number,
	cz: number,
	site: string?, -- "reserve": the Meridian Reserve (its block's frame), not a bank shop
}

local BANKS: { Bank }? = nil
function Heists.banks(): { Bank }
	if BANKS then
		return BANKS
	end
	local Businesses = shared("Businesses")
	local Jobs = shared("Jobs")
	local out: { Bank } = {}
	for _, b in Businesses.all() do
		if b.kind ~= "bank" or string.sub(b.key, 1, 2) ~= "m:" or (b.w or 0) < 26 then
			continue
		end
		local stop = Jobs.stop(b.key)
		if not stop then
			continue
		end
		table.insert(out, { key = b.key, seed = tonumber(string.sub(b.key, 3)) or 0, name = b.name, district = b.district, x = b.x, y = b.y, z = b.z, yaw = b.yaw, w = b.w, cx = stop.cx, cy = stop.cy, cz = stop.cz })
	end
	table.sort(out, function(a, c)
		return a.seed < c.seed
	end)
	BANKS = out
	return out
end

-- This hour's corner bank (`t` in seconds: os.time()). Every server picks the same one.
function Heists.cornerBank(t: number): Bank
	local list = Heists.banks()
	local hour = math.floor(t / 3600)
	-- (A stride through the list, so two hours running are in different parts of the city.)
	local i = (hour * 37) % #list + 1
	return list[i]
end

-- Seconds until the corner bank changes.
function Heists.nextBank(t: number): number
	return 3600 - (math.floor(t) % 3600)
end

Heists.DEPTH = 30 -- (shared/Interiors.DEPTH: the shop's back wall)

-- A point in a bank's own frame (a across, y up from the street, b in from the glass) in the world.
function Heists.toWorld(bank: Bank, a: number, y: number, b: number): (number, number, number)
	local c, s = math.cos(bank.yaw), math.sin(bank.yaw)
	return bank.x + a * c + b * s, bank.y + y, bank.z - a * s + b * c
end

-- A world point in a bank's frame.
function Heists.toBank(bank: Bank, x: number, z: number): (number, number)
	local c, s = math.cos(bank.yaw), math.sin(bank.yaw)
	local dx, dz = x - bank.x, z - bank.z
	return dx * c - dz * s, dx * s + dz * c
end

export type Spots = {
	vault: { a: number, y: number, b: number, r: number },
	hinge: number, -- the vault door's hinge, at a (on the side away from the room's middle)
	panel: { a: number, y: number, b: number },
	drill: { a: number, y: number, b: number },
	bags: { { a: number, b: number } },
	door: { a: number, b: number, y: number? }, -- just outside the glass, where the crew arrives
	face: number?, -- the vault door's front face, at b (the drill's bit reaches it)
	monitors: { a: number, y: number, b: number }?, -- the security room's screens (LOOP)
	floor: number?, -- the floor's height over the street (0 in a bank shop)
	keys: { { a: number, y: number, b: number } }?, -- the Diamond Exchange's two key switches (no drill)
}

-- The spots in a bank `w` wide (Interiors' bank: vault at a = -W/2 + 7 on the back wall, the teller
-- counter at b = D - 9, min(W - 8, 30) long; the safe deposit boxes at a = W/2 - 6).
function Heists.spots(w: number, bags: number): Spots
	local D = Heists.DEPTH
	local va = -w / 2 + 7
	local out: Spots = {
		vault = { a = va, y = 5.6, b = D - 0.8, r = 4.5 },
		hinge = va - 4.6,
		panel = { a = va + 7.4, y = 4.6, b = D - 0.32 },
		drill = { a = va + 1.8, y = 5.6, b = D - 3.8 },
		bags = {},
		door = { a = 0, b = -6 },
	}
	-- The bags in two rows on the floor in front of the open vault (clear of the door's swing, which
	-- sweeps the -a side, and of the teller counter at b = D - 10.2).
	for k = 0, bags - 1 do
		local row, col = k // 3, k % 3
		table.insert(out.bags, { a = va + 0.6 + col * 2.4, b = D - 4.2 - row * 2.2 })
	end
	return out
end

---------------------------------------------------------------------------------------------------
-- The Meridian Reserve heist (part 2): the landmark bank itself (shared/Reserve). Its "bank" frame
-- is the Reserve's block frame, so a spot's (a, y, b) is the block's (a, y over the street, l).
-- The crew arrives on the loading dock beside the van, hacks the alarm panel by the roll-up door,
-- drills the big round vault door from the back offices and carries ten bags out through the bay
-- to the van. Two guards walk set routes and two cameras sweep: anyone seen for SEEN_TIME trips the
-- alarm early. LOOP at the security room's screens blinds the cameras for LOOP_TIME.

Heists.SEEN_TIME = 1.2 -- seconds in a guard's or camera's sight before the alarm goes
Heists.LOOP_TIME = 45 -- seconds the cameras show a loop after LOOP

local RP = 4 -- (shared/Reserve.P: the bank's floors over the street)

function Heists.reserveSite(): Bank
	local Reserve = shared("Reserve")
	local x, z = Reserve.toWorld(0, 0)
	local vx, vz = Reserve.toWorld(Reserve.VAN.a, Reserve.VAN.l)
	return { key = "reserve", seed = 380007, name = "Meridian Reserve", district = "financial", x = x, y = Reserve.STREET_Y, z = z, yaw = Reserve.YAW, w = 0, cx = vx, cy = Reserve.STREET_Y + Reserve.G, cz = vz, site = "reserve" }
end

-- The bank heist `id` hits at time `t` (os.time()): this hour's corner bank, or the Reserve.
function Heists.site(id: string, t: number): Bank?
	if id == "corner" then
		return Heists.cornerBank(t)
	elseif id == "reserve" then
		return Heists.reserveSite()
	elseif id == "diamond" then
		return Heists.exchangeSite()
	end
	return nil
end

-- The Reserve's spots (block a, l; y over the street).
function Heists.reserveSpots(bags: number): Spots
	local out: Spots = {
		vault = { a = -16, y = RP + 7.2, b = -7, r = 7 },
		hinge = -23.6,
		panel = { a = 42, y = RP + 5, b = -45.6 },
		drill = { a = -13, y = RP + 5, b = 1.6 },
		bags = {},
		door = { a = 36, b = -52, y = RP },
		face = -2.8,
		monitors = { a = 56, y = RP + 3.4, b = -38.6 },
		floor = RP,
	}
	-- Two rows of five on the vault's floor just inside its door (clear of the cash pallets at
	-- l = -27 and the gold racks down the side walls).
	for k = 0, bags - 1 do
		local row, col = k // 5, k % 5
		table.insert(out.bags, { a = -22 + col * 3, b = -12.5 - row * 3.2 })
	end
	return out
end

---------------------------------------------------------------------------------------------------
-- The Diamond Exchange (shared/Exchange): its laser hall and its two keys. No drill: the vault's
-- cage opens when both keys are turned together, by two of the crew.

Heists.KEY_WINDOW = 1.5 -- seconds between the two keys' turns: closer, the cage's gate goes up
Heists.LASER_NEAR = 0.9 -- studs from a beam's line that a body touches it

function Heists.exchangeSite(): Bank
	local Exchange = shared("Exchange")
	local x, z = Exchange.toWorld(0, 0)
	local vx, vz = Exchange.toWorld(Exchange.VAN.a, Exchange.VAN.l)
	return { key = "exchange", seed = 380006, name = "Diamond Exchange", district = "financial", x = x, y = Exchange.STREET_Y, z = z, yaw = Exchange.YAW, w = 0, cx = vx, cy = Exchange.STREET_Y + Exchange.PLAZA, cz = vz, site = "exchange" }
end

-- The Exchange's spots (block a, l; y over the street).
function Heists.exchangeSpots(bags: number): Spots
	local Exchange = shared("Exchange")
	local EP = Exchange.P
	local K = Exchange.KEYS
	local C = Exchange.CAGE
	local out: Spots = {
		-- (The cage's gate: where the bags are put back if dropped, the vault "door".)
		vault = { a = (C.gate0 + C.gate1) / 2, y = EP + 7.5, b = C.l1, r = 8 },
		hinge = C.gate0,
		panel = { a = 56, y = EP + 5, b = Exchange.L0 - 1.9 },
		-- (No drill here: its spot is the first key's, never used.)
		drill = { a = K[1].a, y = EP + 4, b = K[1].l - 2.4 },
		bags = {},
		door = { a = 46, b = -58, y = EP },
		floor = EP,
		keys = { { a = K[1].a, y = EP + 4, b = K[1].l - 2.4 }, { a = K[2].a, y = EP + 4, b = K[2].l - 2.4 } },
	}
	-- Two rows of seven in the cage, behind its gate (clear of the shelves, the sorting table and
	-- the drawers).
	for k = 0, bags - 1 do
		local row, col = k // 7, k % 7
		table.insert(out.bags, { a = -47 + col * 3, b = -41 + row * 3.5 })
	end
	return out
end

-- Where laser z is at time t (seconds into the heist): its a, or nil while it's off.
function Heists.laserAt(z: { [string]: any }, t: number): number?
	if z.kind == "blink" then
		local x = (t + (z.phase or 0)) % (z.on + z.off)
		return if x < z.on then z.a else nil
	elseif z.kind == "sweep" then
		return z.a0 + (z.a1 - z.a0) * (1 - math.cos(2 * math.pi * t / z.period)) / 2
	end
	return z.a
end

-- Whether moving from (a0, l0) to (a1, l1) through the laser hall, the body's root `rh0`..`rh1`
-- over the floor (3 standing), touches a beam that's on at time t. A body spans 3 under its root to
-- 2 over it, so a low beam is jumped and a blinking one gone through while it's off.
function Heists.laserHit(t: number, a0: number, l0: number, rh0: number, a1: number, l1: number, rh1: number): boolean
	local Exchange = shared("Exchange")
	if Exchange.room(a0, l0) ~= "lasers" and Exchange.room(a1, l1) ~= "lasers" then
		return false
	end
	for _, z in Exchange.lasers() do
		local la = Heists.laserAt(z, t)
		if la then
			local rh: number? = nil
			if math.abs(a1 - la) < Heists.LASER_NEAR then
				rh = rh1
			elseif (a0 - la) * (a1 - la) < 0 then
				local f = (la - a0) / (a1 - a0)
				local lc = l0 + (l1 - l0) * f
				if Exchange.room(la, lc) == "lasers" then
					rh = rh0 + (rh1 - rh0) * f
				end
			end
			if rh and z.h > rh - 3 and z.h < rh + 2 then
				return true
			end
		end
	end
	return false
end

-- The spots for a heist at this bank.
function Heists.spotsAt(bank: Bank, bags: number): Spots
	if bank.site == "reserve" then
		return Heists.reserveSpots(bags)
	elseif bank.site == "exchange" then
		return Heists.exchangeSpots(bags)
	end
	return Heists.spots(bank.w, bags)
end

-- Which of the Reserve's back rooms (block a, l) is in: walls stop a guard's or camera's sight.
function Heists.room(a: number, l: number): string?
	if l > -43 and l < -7 then
		if a > -71 and a < 11 then
			return "vault"
		elseif a > 12 and a < 40 then
			return "bay"
		elseif a > 41 and a < 71 then
			return "security"
		end
		return nil
	end
	if l >= -7 and l < 17 and a > -71 and a < 71 then
		return "offices"
	end
	return nil
end

-- Each room's floor (a0, a1, l0, l1): what a guard or camera in it can see as far as.
Heists.ROOMS = {
	vault = { -71, 11, -43, -7 },
	bay = { 12, 40, -43, -7 },
	security = { 41, 71, -43, -7 },
	offices = { -71, 71, -7, 17 },
} :: { [string]: { number } }

-- How far from (a, l) along angle `dir` sight reaches, at most `range`: to its room's wall.
function Heists.reach(a: number, l: number, dir: number, range: number): number
	local room = Heists.room(a, l)
	local r = room and Heists.ROOMS[room]
	if not r then
		return 0
	end
	local da, dl = math.cos(dir), math.sin(dir)
	local best = range
	if da > 1e-6 then
		best = math.min(best, (r[2] - a) / da)
	elseif da < -1e-6 then
		best = math.min(best, (r[1] - a) / da)
	end
	if dl > 1e-6 then
		best = math.min(best, (r[4] - l) / dl)
	elseif dl < -1e-6 then
		best = math.min(best, (r[3] - l) / dl)
	end
	return math.max(0, best)
end

export type Guard = { route: { { number } }, speed: number, pause: number, range: number, half: number }
export type Camera = { a: number, l: number, aim: number, sweep: number, period: number, range: number, half: number }

-- A facing is an angle in the block's floor: direction (cos, sin) along (a, l).
Heists.GUARDS = {
	-- The bay: round the aisle between the pallet racks and the mail cart, behind the pallet jack.
	{ route = { { 18, -38 }, { 31, -38 }, { 31, -8.6 }, { 18, -8.6 } }, speed = 5, pause = 2.5, range = 18, half = math.rad(38) },
	-- The back offices: along the aisle from the bay's opening to the security room's door and back
	-- (crossing to the vault means timing it; it never sees as far as the drill at the vault door).
	{ route = { { 14, 3.5 }, { 36, 3.5 } }, speed = 5, pause = 3, range = 18, half = math.rad(38) },
} :: { Guard }

Heists.CAMERAS = {
	-- High on the vault's wall, sweeping the offices in front of the vault door.
	{ a = 6, l = -5.6, aim = math.rad(130), sweep = math.rad(35), period = 9, range = 26, half = math.rad(24) },
	-- In the bay's corner by the roll-up door, sweeping the bay.
	{ a = 38.4, l = -42, aim = math.rad(120), sweep = math.rad(32), period = 8, range = 28, half = math.rad(22) },
} :: { Camera }

-- Where guard g is `t` seconds into the heist: a, l and its facing. It walks its route's corners in
-- turn (a two-corner route back and forth), pausing at each, looking on along the next leg for the
-- pause's second half.
function Heists.guardAt(g: Guard, t: number): (number, number, number)
	local r = g.route
	local legs = {}
	local n = #r
	local loop = 0
	for i = 1, n do
		local p, q = r[i], r[i % n + 1]
		local len = math.sqrt((q[1] - p[1]) ^ 2 + (q[2] - p[2]) ^ 2)
		legs[i] = { p = p, q = q, len = len, dir = math.atan2(q[2] - p[2], q[1] - p[1]) }
		loop += len / g.speed + g.pause
	end
	local x = t % loop
	for i = 1, n do
		local leg = legs[i]
		local walk = leg.len / g.speed
		if x < walk then
			local f = x / walk
			return leg.p[1] + (leg.q[1] - leg.p[1]) * f, leg.p[2] + (leg.q[2] - leg.p[2]) * f, leg.dir
		end
		x -= walk
		if x < g.pause then
			local face = if x < g.pause / 2 then leg.dir else legs[i % n + 1].dir
			return leg.q[1], leg.q[2], face
		end
		x -= g.pause
	end
	return r[1][1], r[1][2], legs[1].dir
end

-- Where camera c looks `t` seconds into the heist.
function Heists.cameraAt(c: Camera, t: number): number
	return c.aim + c.sweep * math.sin(2 * math.pi * t / c.period)
end

-- Whether something at (oa, ol) facing `face` sees (pa, pl): in range, inside its cone, same room.
function Heists.sees(oa: number, ol: number, face: number, range: number, half: number, pa: number, pl: number): boolean
	local da, dl = pa - oa, pl - ol
	local d = math.sqrt(da * da + dl * dl)
	if d > range or d < 0.5 then
		return false
	end
	local room = Heists.room(oa, ol)
	if room == nil or Heists.room(pa, pl) ~= room then
		return false
	end
	local dot = (da * math.cos(face) + dl * math.sin(face)) / d
	return dot >= math.cos(half)
end

-- Whether anyone watching sees a crew member at (a, l) `t` seconds in (cameras not while looped).
-- Also which: "guard" or "camera".
function Heists.watched(t: number, a: number, l: number, looped: boolean): string?
	for _, g in Heists.GUARDS do
		local ga, gl, face = Heists.guardAt(g, t)
		if Heists.sees(ga, gl, face, g.range, g.half, a, l) then
			return "guard"
		end
	end
	if not looped then
		for _, c in Heists.CAMERAS do
			if Heists.sees(c.a, c.l, Heists.cameraAt(c, t), c.range, c.half, a, l) then
				return "camera"
			end
		end
	end
	return nil
end

-- A world point in the Reserve's block (a, l).
function Heists.blockOf(x: number, z: number): (number, number)
	local Reserve = shared("Reserve")
	return Reserve.toBlock(x, z)
end

---------------------------------------------------------------------------------------------------
-- Each player's heist record (the "Heists_v1" DataStore): counts for the titles and prizes (part 4),
-- the biggest single take, when each heist was last done (the cooldown), and pay owed to a crew
-- member who dropped out before the crew got away (paid when they're next in).

export type Owed = { heist: string, bags: number, at: number }
export type Record = {
	heists: number, -- heists rolled out on
	escaped: number,
	busted: number,
	planned: number, -- escaped heists they planned (MASTERMIND at 10)
	best: number, -- the biggest single take in coins (the weekly board's, part 4)
	done: { [string]: number }, -- escaped heists of each kind
	last: { [string]: number }, -- os.time() each heist last rolled out (the cooldown)
	owed: { [string]: Owed },
	paidOwed: { [string]: number },
	car: boolean, -- the Bullion's been given (at CAR_AFTER escapes)
}

function Heists.fresh(): Record
	return { heists = 0, escaped = 0, busted = 0, planned = 0, best = 0, done = {}, last = {}, owed = {}, paidOwed = {}, car = false }
end

local function num(v: any, lo: number, hi: number): number
	return if type(v) == "number" and v == v then math.clamp(math.floor(v), lo, hi) else lo
end

function Heists.clean(raw: any): Record
	local r = Heists.fresh()
	if type(raw) ~= "table" then
		return r
	end
	r.heists = num(raw.heists, 0, 1e9)
	r.escaped = num(raw.escaped, 0, 1e9)
	r.busted = num(raw.busted, 0, 1e9)
	r.planned = num(raw.planned, 0, 1e9)
	r.best = num(raw.best, 0, 1e12)
	r.car = raw.car == true
	for _, k in { "done", "last" } do
		local t = raw[k]
		if type(t) == "table" then
			for id, v in t do
				if type(id) == "string" and Heists.BY_ID[id] then
					(r :: any)[k][id] = num(v, 0, 1e12)
				end
			end
		end
	end
	if type(raw.paidOwed) == "table" then
		for id, v in raw.paidOwed do
			if type(id) == "string" then
				r.paidOwed[id] = num(v, 0, 1e12)
			end
		end
	end
	if type(raw.owed) == "table" then
		for id, o in raw.owed do
			if type(id) == "string" and type(o) == "table" and Heists.BY_ID[o.heist] and not r.paidOwed[id] then
				r.owed[id] = { heist = o.heist, bags = num(o.bags, 0, Heists.BY_ID[o.heist].bags), at = num(o.at, 0, 1e12) }
			end
		end
	end
	return r
end

-- Two records of the same player (two servers): the bigger of each count; owed pay that either has
-- paid is paid.
function Heists.merge(a: Record, b: Record): Record
	local r = Heists.fresh()
	for _, k in { "heists", "escaped", "busted", "planned", "best" } do
		(r :: any)[k] = math.max((a :: any)[k], (b :: any)[k])
	end
	for _, k in { "done", "last", "paidOwed" } do
		for _, src in { a, b } do
			for id, v in (src :: any)[k] do
				(r :: any)[k][id] = math.max((r :: any)[k][id] or 0, v)
			end
		end
	end
	for _, src in { a, b } do
		for id, o in src.owed do
			if not r.paidOwed[id] then
				r.owed[id] = o
			end
		end
	end
	-- (Paid ids a month old are let go: nothing owed is ever that old.)
	local newest = 0
	for _, v in r.paidOwed do
		newest = math.max(newest, v)
	end
	for id, v in r.paidOwed do
		if v < newest - 30 * 86400 then
			r.paidOwed[id] = nil
		end
	end
	return r
end

-- Seconds until this player may roll out on heist `id` again (0: now).
function Heists.cooldown(rec: Record, id: string, t: number): number
	local last = rec.last[id]
	if not last then
		return 0
	end
	return math.max(0, last + Heists.COOLDOWN - t)
end

-- Whether a heist is open to this player: built, and what it needs done.
function Heists.unlocked(rec: Record, d: Def): boolean
	if not d.ready then
		return false
	end
	local needs: { [string]: number } = d.needs or {}
	for id, n in needs do
		if (rec.done[id] or 0) < n then
			return false
		end
	end
	return true
end

-- What a locked heist still waits on: the first heist it needs more of, how many done of how many.
function Heists.need(rec: Record, d: Def): { id: string, have: number, of: number }?
	local needs: { [string]: number } = d.needs or {}
	for _, e in Heists.LIST do
		local n = needs[e.id]
		if n and (rec.done[e.id] or 0) < n then
			return { id = e.id, have = rec.done[e.id] or 0, of = n }
		end
	end
	return nil
end

---------------------------------------------------------------------------------------------------
-- The prizes besides the take (part 4, Kegan's "Build it as shown" 2026-12-24): three titles, the
-- Gold Bag badge and the Bullion car.

-- The titles, in the order they're usually earned (the last one earned shows over the head).
Heists.TITLES = {
	{ id = "safecracker", name = "Safecracker" }, -- the first heist got away with
	{ id = "mastermind", name = "Mastermind" }, -- 10 escaped heists they planned
	{ id = "diamondhands", name = "Diamond Hands" }, -- the first Diamond Exchange got away with
}
Heists.MASTERMIND_AT = 10
Heists.BADGE_AT = 25 -- escaped heists for the Gold Bag badge
Heists.CAR = "bullion"
Heists.CAR_AFTER = 20 -- escaped heists for the Bullion

-- 12345 -> "12,345" (the board's takes).
function Heists.commas(n: number): string
	local s = tostring(math.floor(n))
	local out = s
	while true do
		local k
		out, k = string.gsub(out, "^(-?%d+)(%d%d%d)", "%1,%2")
		if k == 0 then
			break
		end
	end
	return out
end

-- Whether a record has title `id`.
function Heists.hasTitle(rec: Record, id: string): boolean
	if id == "safecracker" then
		return rec.escaped >= 1
	elseif id == "mastermind" then
		return rec.planned >= Heists.MASTERMIND_AT
	elseif id == "diamondhands" then
		return (rec.done.diamond or 0) >= 1
	end
	return false
end

-- The best title a record has (the one over their head): the rarest, or nil.
function Heists.titleOf(rec: Record): string?
	for i = #Heists.TITLES, 1, -1 do
		local t = Heists.TITLES[i]
		if Heists.hasTitle(rec, t.id) then
			return t.name
		end
	end
	return nil
end

-- A title `after` has that `before` didn't (the rarest if more than one), or nil.
function Heists.newTitle(before: Record, after: Record): string?
	for i = #Heists.TITLES, 1, -1 do
		local t = Heists.TITLES[i]
		if Heists.hasTitle(after, t.id) and not Heists.hasTitle(before, t.id) then
			return t.name
		end
	end
	return nil
end

-- The Gold Bag badge: 25 escaped heists.
function Heists.badge(rec: Record): boolean
	return rec.escaped >= Heists.BADGE_AT
end

-- The Bullion's owed: 20 escaped heists and not given yet.
function Heists.carDue(rec: Record): boolean
	return rec.escaped >= Heists.CAR_AFTER and not rec.car
end

-- A record after rolling out on heist `id` at `t`.
function Heists.rolled(rec: Record, id: string, t: number): Record
	local r = Heists.clean(rec)
	r.heists += 1
	r.last[id] = t
	return r
end

-- A record after getting away from heist `id` with `coins`; planned: they were the planner.
function Heists.escape(rec: Record, id: string, coins: number, planned: boolean): Record
	local r = Heists.clean(rec)
	r.escaped += 1
	r.done[id] = (r.done[id] or 0) + 1
	r.best = math.max(r.best, math.floor(coins))
	if planned then
		r.planned += 1
	end
	return r
end

function Heists.bust(rec: Record): Record
	local r = Heists.clean(rec)
	r.busted += 1
	return r
end

-- A record owed a dropped crew member's take (`id`: the crew and the player, once each).
function Heists.owe(rec: Record, id: string, heist: string, bags: number, t: number): Record
	local r = Heists.clean(rec)
	if not r.paidOwed[id] then
		r.owed[id] = { heist = heist, bags = bags, at = t }
	end
	return r
end

-- A record with its owed pay paid (returns it and what was owed, oldest first).
function Heists.payOwed(rec: Record, t: number): (Record, { Owed })
	local r = Heists.clean(rec)
	local list = {}
	local ids = {}
	for id, o in r.owed do
		table.insert(ids, id)
		table.insert(list, o)
	end
	for _, id in ids do
		r.owed[id] = nil
		r.paidOwed[id] = t
	end
	table.sort(list, function(x, y)
		return x.at < y.at
	end)
	return r, list
end

return Heists
