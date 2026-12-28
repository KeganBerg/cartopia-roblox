--!strict
-- When and how the late game's landmarks move (tools/townbuildings; drawn by client/LandmarkLife):
-- the Space Center's rocket, its swing arms and countdown, the Aquarium's dolphins, penguins and
-- fish, the Planetarium's orrery. Everything goes by the server's clock, so every player in a
-- server sees the same launch at the same moment. Plain arithmetic, so tests/landmarkshow can use it.
--
-- The launch: every ten minutes the rocket lifts off, climbs out of sight and, half a minute later,
-- comes back down on its flame and stands on its pad again, as today's boosters do.

local Show = {}

Show.EVERY = 600 -- seconds from one liftoff to the next
Show.LEAD = 12 -- the last seconds before it: arms back, steam, the board counting
Show.CLIMB = 14 -- liftoff to out of sight
Show.TOP = 1400 -- studs up it goes
Show.RETURN = 44 -- seconds after liftoff it comes back into sight
Show.LANDING = 16 -- ... and how long it takes down to the pad
Show.DOWN = Show.RETURN + Show.LANDING

-- Seconds since the last liftoff, and to the next.
function Show.clock(now: number): (number, number)
	local t = now % Show.EVERY
	return t, Show.EVERY - t
end

local function smooth(a: number, b: number, x: number): number
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end
Show.smooth = smooth

-- How far up the rocket is (studs), or nil while it's out of sight.
function Show.height(now: number): number?
	local t = Show.clock(now)
	if t < Show.CLIMB then
		return Show.TOP * (t / Show.CLIMB) ^ 2.6
	elseif t < Show.RETURN then
		return nil
	elseif t < Show.DOWN then
		return Show.TOP * ((Show.DOWN - t) / Show.LANDING) ^ 2.4
	end
	return 0
end

-- The engines' flame, 0..1: lit just before it leaves, and all the way down to the pad.
function Show.flame(now: number): number
	local t, left = Show.clock(now)
	if left < 1.5 then
		return 1 - left / 1.5
	elseif t < Show.CLIMB then
		return 1
	elseif t >= Show.RETURN and t < Show.DOWN then
		return 0.75
	end
	return 0
end

-- Smoke rolling off the pad, 0..1: steam from the vents first, then the blast while it's near.
function Show.smoke(now: number): number
	local _, left = Show.clock(now)
	local h = Show.height(now)
	local blast = if h then Show.flame(now) * (1 - smooth(60, 260, h)) else 0
	return math.max(blast, if left < Show.LEAD then 0.18 else 0)
end

-- How far the gantry's arms are swung out of the way, 0..1.
function Show.arms(now: number): number
	local t, left = Show.clock(now)
	if left <= Show.LEAD then
		return 1 - smooth(Show.LEAD - 6, Show.LEAD, left)
	end
	return 1 - smooth(Show.DOWN + 2, Show.DOWN + 8, t)
end

-- What the countdown board says.
function Show.board(now: number): string
	local t, left = Show.clock(now)
	if t < Show.CLIMB then
		return "LIFTOFF!"
	elseif t >= Show.RETURN and t < Show.DOWN then
		return "LANDING"
	elseif t >= Show.DOWN and t < Show.DOWN + 6 then
		return "TOUCHDOWN"
	end
	local s = math.ceil(left)
	return string.format("T-00:%02d:%02d", s // 60, s % 60)
end

-- A dolphin's leap: it goes round a circle whose middle is at the water, nose first, and is under
-- the pool the rest of the time. nil while it's under; else the turn from the top (radians, - on
-- the way up). n: which dolphin, so two never leap together.
Show.LEAP = 1.9 -- seconds over the water
Show.LEAP_EVERY = 5.2
function Show.leap(now: number, n: number): number?
	local t = (now + n * Show.LEAP_EVERY * 0.5) % Show.LEAP_EVERY
	if t > Show.LEAP then
		return nil
	end
	return (t / Show.LEAP - 0.5) * 2 * math.pi
end

-- A penguin on its shelf: lean (side to side), turn (about y) and hop (0..1).
function Show.penguin(now: number, n: number): (number, number, number)
	local t = now + n * 3.7
	-- (A waddle for a few seconds, then it stands and looks about.)
	local busy = smooth(0.2, 0.45, math.sin(t * 0.55 + n) * 0.5 + 0.5)
	local lean = math.sin(t * 7) * 0.13 * busy
	local turn = math.sin(t * 0.37 + n * 1.3) * 0.7
	local h = (t % 6.3) / 0.45
	local hop = if h < 1 then math.sin(h * math.pi) else 0
	return lean, turn, hop
end

-- Radians round: the tanks' fish (each at its own pace, n), the orrery's planets (1 is nearest the
-- sun and quickest), the moons on the dome's ring.
function Show.swim(now: number, n: number): number
	return (now * (0.16 + (n % 4) * 0.035)) % (2 * math.pi)
end
local ORBIT = { 0.62, 0.42, 0.29, 0.19 }
function Show.orbit(now: number, planet: number): number
	return (now * (ORBIT[planet] or 0.19)) % (2 * math.pi)
end
function Show.moons(now: number): number
	return (now * 0.07) % (2 * math.pi)
end

-- The observatory's telescope following a star, and the dishes sweeping the sky (radians about y).
function Show.scope(now: number): number
	return math.sin(now * 0.05) * 1.1
end
function Show.dish(now: number, n: number): number
	return math.sin(now * 0.11 + n * 2.1) * 0.8
end

-- How loud the quartet is at `d` studs from a Symphony Hall's doors, 0..1.
Show.HEAR, Show.HEAR_FULL = 130, 40
function Show.hear(d: number): number
	return 1 - smooth(Show.HEAR_FULL, Show.HEAR, d)
end

-- A piece's "Live" attribute ("<kind>:x,y,z,turn,size", web units; tools/models liveOf): its kind,
-- where the thing it belongs to stands, the way that's turned (radians) and its size.
export type Live = { kind: string, x: number, y: number, z: number, turn: number, size: number }
function Show.read(live: string): Live?
	local kind, list = string.match(live, "^(%w+):([%d%.,%-e]+)$")
	if not kind or not list then
		return nil
	end
	local n = {}
	for _, v in string.split(list, ",") do
		local x = tonumber(v)
		if not x then
			return nil
		end
		table.insert(n, x)
	end
	if #n ~= 5 then
		return nil
	end
	return { kind = kind, x = n[1], y = n[2], z = n[3], turn = n[4], size = n[5] }
end

return Show
