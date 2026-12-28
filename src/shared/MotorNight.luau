--!strict
-- Night at the Velora Motor Museum (Kegan's approved plan, 2026-12-28): what happens to whoever is still
-- inside when Marge locks up. This is what's saved and how each stop works (plain arithmetic, for
-- server/MotorNight, client/MotorNight and the tests), in shared/MotorMuseum's block space.
--
--   1. Closing Time     three hiding places, while Marge walks the front gallery with her torch.
--   2. Hall of Lights   turn three sculptures till their shadows make one car.
--   3. Engine Hall      up Big Six's pistons, which fire, to the spark on his head.
--   4. Crash Lab        three fuses past the Bumps, who move only when nobody's looking.
--   5. Ring Gallery     box Pip in with the shutters (shared/MotorChase).
--   6. The Rotunda      four facts, sixteen cars, one fake.
--   7. Sunrise Run      the real car out before the sun gets it (shared/MotorSunrise).
--
-- Two to five go in any order, each giving one fact about the fake. Which car is the fake is the
-- server's own pick for each player: a fact is only ever told by the server, once its hall is done.

local function shared(name: string): any
	local env = getfenv(1) :: any
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local M = shared("MotorMuseum")
local Halls = shared("MotorHalls")
local rng = shared("Prison").rng :: (number, number) -> (number) -> number

local Night = {}

Night.QUEST = "nightmuseum"
Night.TITLE = "Night Curator"
Night.FRIEND_TITLE = "Friend of the Exhibits"
Night.PRIZE = { car = "masquerade", aura = "nightparade", coins = 650000, gems = 6500 }

-- ---- What's saved ---------------------------------------------------------------------------------

-- The four halls and who's in them. (ids are saved: never rename.)
export type Hall = { id: string, name: string, who: string, hint: string, stuck: string }
Night.HALLS = {
	{ id = "lights", name = "Hall of Lights", who = "The Duchess", hint = "Turn the three sculptures until their shadows make one car.", stuck = "Look for the wheels, darling. They both sit on the ground." },
	{ id = "engine", name = "Engine Hall", who = "Big Six", hint = "Climb the pistons. Green is safe, orange is about to fire.", stuck = "Hop when the next piston is level with yours. Never wait on orange." },
	{ id = "crash", name = "Crash Lab", who = "The Bumps", hint = "Carry three fuses to the board. The Bumps only move when you look away.", stuck = "Walk a little, look round, walk a little more. They stop when you see them." },
	{ id = "chase", name = "Ring Gallery", who = "Pip", hint = "Drive over a glowing plate to drop its shutter. Box Pip in between two.", stuck = "Close one ahead of me, then the one behind me. I can't get through both!" },
} :: { Hall }
Night.INDEX = {} :: { [string]: number }
for i, h in Night.HALLS do
	Night.INDEX[h.id] = i
end

function Night.key(id: string): string
	return `motor.{id}`
end
Night.CLOSING_KEY = "motor.closing"
Night.FAKE_KEY = "motor.fake" -- the right car chosen
Night.OUT_KEY = "motor.out" -- driven out before sunrise
Night.PICK_KEY = "motor.pick" -- which car's the fake: PICK for each wrong choice, and its number
Night.PICK = 100
function Night.goldKey(id: string): string
	return `motor.gold.{id}`
end
Night.FRIEND_KEY = "motor.friend" -- all four rematches won, and paid

export type State = {
	closing: boolean,
	done: { boolean }, -- by hall
	facts: { boolean? }, -- by hall: what its exhibit said (Night.factsOf)
	fake: boolean,
	out: boolean,
	gold: { boolean },
	tries: number, -- wrong cars chosen so far
}

-- What a car is, a fact for each hall: a roof, eight cylinders, built before 1950, white-wall tyres.
function Night.factsOf(car: number): { boolean }
	local e = M.EXHIBITS[car]
	return { e.roof, e.cylinders == 8, e.year < 1950, e.white }
end
-- How each fact is put, true or not.
Night.SAYS = {
	{ "The fake has a roof.", "The fake has no roof." },
	{ "The fake has 8 cylinders.", "The fake has 4 cylinders." },
	{ "The fake was built before 1950.", "The fake was built after 1950." },
	{ "The fake has white-wall tires.", "The fake has plain black tires." },
}
function Night.says(hall: number, yes: boolean): string
	return Night.SAYS[hall][if yes then 1 else 2]
end
-- Whether a car still fits what's been said.
function Night.fits(car: number, facts: { boolean? }): boolean
	local is = Night.factsOf(car)
	for i = 1, #Night.HALLS do
		if facts[i] ~= nil and facts[i] ~= is[i] then
			return false
		end
	end
	return true
end

function Night.pickOf(saved: number?): (number?, number)
	local n = saved or 0
	local car = n % Night.PICK
	return if car >= 1 and car <= #M.EXHIBITS then car else nil, math.floor(n / Night.PICK)
end

-- From what's saved with their side quests.
function Night.fromState(saved: { [string]: any }?): State
	local q = saved or {}
	local function has(k: string): boolean
		return (q[k] or 0) > 0
	end
	local car, tries = Night.pickOf(q[Night.PICK_KEY])
	local is = if car then Night.factsOf(car) else {}
	local done: { boolean }, facts: { boolean? }, gold: { boolean } = {}, {}, {}
	for i, h in Night.HALLS do
		done[i] = has(Night.key(h.id))
		facts[i] = if done[i] then is[i] else nil
		gold[i] = has(Night.goldKey(h.id))
	end
	return { closing = has(Night.CLOSING_KEY), done = done, facts = facts, fake = has(Night.FAKE_KEY), out = has(Night.OUT_KEY), gold = gold, tries = tries }
end
-- As it goes to the player: a fact is "-" until it's been told.
function Night.encode(s: State): string
	local function bit(b: boolean?): string
		return if b then "1" else "0"
	end
	local done, facts, gold = "", "", ""
	for i = 1, #Night.HALLS do
		done ..= bit(s.done[i])
		facts ..= if s.facts[i] == nil then "-" else bit(s.facts[i])
		gold ..= bit(s.gold[i])
	end
	return `{bit(s.closing)}|{done}|{facts}|{bit(s.fake)}|{bit(s.out)}|{gold}|{s.tries}`
end
function Night.decode(text: string?): State
	local p = string.split(text or "", "|")
	local s: State = { closing = p[1] == "1", done = {}, facts = {}, fake = p[4] == "1", out = p[5] == "1", gold = {}, tries = tonumber(p[7]) or 0 }
	for i = 1, #Night.HALLS do
		s.done[i] = string.sub(p[2] or "", i, i) == "1"
		local f = string.sub(p[3] or "", i, i)
		s.facts[i] = if f == "1" then true elseif f == "0" then false else nil
		s.gold[i] = string.sub(p[6] or "", i, i) == "1"
	end
	return s
end
function Night.allDone(s: State): boolean
	for i = 1, #Night.HALLS do
		if not s.done[i] then
			return false
		end
	end
	return true
end
-- After this many goes at a hall its exhibit helps (Hall.stuck).
Night.HINT_AFTER = 3
Night.FREEZE = 60 -- seconds the cars won't talk after a wrong choice

-- ---- 1. Closing Time ------------------------------------------------------------------------------

-- Three places to hide in the front gallery, in order: beside the round sofa, behind Marge's own desk,
-- behind the old pumps.
export type Hide = { a: number, l: number, r: number, name: string }
Night.HIDES = {
	{ a = 46, l = 83, r = 3.6, name = "The sofa" },
	{ a = -36, l = 80, r = 3.6, name = "The ticket desk" },
	{ a = -67, l = 79.2, r = 3.6, name = "The old pumps" },
} :: { Hide }
-- Marge's walk: up and down the gallery at l, from one end to the other, a look back over her shoulder
-- half way (a moment's warning first), a pause at each end. Her torch swings as she goes.
Night.MARGE = { l = 97, east = 74, west = -92, speed = 9, warn = 0.9, look = 1.8, pause = 1.6, swing = 0.38, reach = 54, half = 0.4, near = 7 }
local W = Night.MARGE
local IN = 0.45 -- (how far in towards the wall her torch points)
local LEG = (W.east - W.west) / 2 / W.speed -- half a gallery
local LEGS = LEG * 2 + W.warn + W.look + W.pause -- one way, and the turn at its end
Night.LAP = LEGS * 2
export type Torch = { a: number, l: number, da: number, dl: number, mood: string, walking: boolean }
-- Where she is t seconds in, which way her torch points, and her mood: "walk", "hm" (about to look
-- back), "look". She sets off west from the middle of the doors' east side, her back to the first place.
function Night.marge(t: number): Torch
	local at = (t + LEG * 0.7) % Night.LAP
	local back = at >= LEGS
	if back then
		at -= LEGS
	end
	local dir = if back then 1 else -1
	local from = if back then W.west else W.east
	local swing = math.sin(t * 1.7) * W.swing
	local a, mood, turn, walking = from, "walk", 0, true
	if at < LEG then
		a = from + dir * at * W.speed
	elseif at < LEG + W.warn then
		a, mood, walking = from + dir * LEG * W.speed, "hm", false
	elseif at < LEG + W.warn + W.look then
		a, mood, turn, walking = from + dir * LEG * W.speed, "look", math.pi, false
	elseif at < LEGS - W.pause then
		a = from + dir * (at - W.warn - W.look) * W.speed
	else
		-- (Round she comes, by the front windows.)
		a, walking = from + dir * LEG * 2 * W.speed, false
		turn = (math.pi + 2 * IN) * (at - (LEGS - W.pause)) / W.pause * dir
	end
	-- (The way she looks: along the gallery, a little in towards the wall the hiding places are by.)
	local way = (if dir > 0 then -IN else math.pi + IN) + turn + swing
	return { a = a, l = W.l, da = math.cos(way), dl = math.sin(way), mood = mood, walking = walking }
end
-- Whether her torch is on someone at (a, l), out of hiding.
function Night.lit(t: number, a: number, l: number): boolean
	local g = Night.marge(t)
	local da, dl = a - g.a, l - g.l
	local d = math.sqrt(da * da + dl * dl)
	if d < 0.01 then
		return true
	end
	return d < W.reach and math.acos(math.clamp((da * g.da + dl * g.dl) / d, -1, 1)) < W.half
end
-- Whether she's caught them: in her torch, or so near she hears them.
function Night.seen(t: number, a: number, l: number): boolean
	local g = Night.marge(t)
	return Night.lit(t, a, l) or (a - g.a) ^ 2 + (l - g.l) ^ 2 < W.near * W.near
end
function Night.hideAt(a: number, l: number): number?
	for i, h in Night.HIDES do
		if (a - h.a) ^ 2 + (l - h.l) ^ 2 < h.r * h.r then
			return i
		end
	end
	return nil
end
Night.CLOSING_LEAST = 12 -- the least seconds it takes anyone

-- ---- 2. Hall of Lights ----------------------------------------------------------------------------

Night.TURNS = 8 -- positions each sculpture has
Night.ROUNDS = 3
Night.LIGHT_EVERY = 11 -- in round 3 her lamps swing on this often, and the shadows turn with them
export type Shadows = { from: { number }, drift: { number } }
-- A round's own start: how far round each sculpture is to begin with (0: its shadow's in place), and in
-- round 3 how far each shadow turns when the light moves.
function Night.shadows(userId: number, round: number): Shadows
	local r = rng(userId, 700 + round)
	local from, drift = {}, {}
	for i = 1, 3 do
		-- (Two notches off or more to begin with, either way.)
		from[i] = 1 + r(Night.TURNS - 3)
		drift[i] = if round == 3 then -r(2) else 0
	end
	return { from = from, drift = drift }
end
-- How far round each shadow is after `turns` presses at each sculpture, the light having moved
-- `moves` times. In round 2 turning one turns the next along too.
function Night.shadowAt(userId: number, round: number, turns: { number }, moves: number): { number }
	local s = Night.shadows(userId, round)
	local out = {}
	for i = 1, 3 do
		local n = s.from[i] + turns[i] + s.drift[i] * moves
		if round == 2 and i > 1 then
			n += turns[i - 1]
		end
		out[i] = n % Night.TURNS
	end
	return out
end
function Night.shadowRight(at: { number }): boolean
	return at[1] == 0 and at[2] == 0 and at[3] == 0
end
-- "r|a,b,c|m" from the client: the round, presses at each, times the light has moved.
function Night.shadowAnswer(text: string): (number?, { number }, number)
	local r, a, b, c, m = string.match(text, "^([1-3])|(%d%d?%d?),(%d%d?%d?),(%d%d?%d?)|(%d%d?%d?)$")
	if not r then
		return nil, {}, 0
	end
	return tonumber(r), { tonumber(a) :: number, tonumber(b) :: number, tonumber(c) :: number }, tonumber(m) :: number
end

-- ---- 3. Engine Hall -------------------------------------------------------------------------------

local B = Halls.BIG_SIX
Night.REV = 8 -- seconds a turn of his crank takes
Night.FIRE = { warn = 2.4, burst = 0.45 } -- a piston's ring is orange this long before it fires
-- Pistons 1, 4 and 5 fire on one turn, 2, 3 and 6 on the next (as a real six does).
local OFF = { 0, 1, 1, 0, 0, 1 }
Night.PISTON_TOP = 3 * B.k -- a piston's top over its rod's small end
function Night.crank(t: number): number
	return t / Night.REV * math.pi * 2
end
-- How high piston i's top is over the hall's floor.
function Night.pistonTop(i: number, t: number): number
	local _, _, top = Halls.stroke(i, Night.crank(t))
	return top + Night.PISTON_TOP
end
-- "safe", "warn" or "fire" (and seconds until that piston next fires).
function Night.piston(i: number, t: number): (string, number)
	local round = 2 * Night.REV
	local at = (t + B.phase[i] / (2 * math.pi) * Night.REV + OFF[i] * Night.REV) % round
	local left = round - at
	if at < Night.FIRE.burst then
		return "fire", left
	end
	return if left < Night.FIRE.warn then "warn" else "safe", left
end
-- The yellow ladder's landing at his left end, the ledge at his right (the checkpoint), the valves along
-- the front of his head back to the left, and the spark on top. Heights over the hall's floor.
Night.LANDING = { a = -46, l = -74, w = 10.4, d = 9, y = 27 }
Night.LEDGE = { a = 46.4, l = -74, w = 11, d = 10, y = 31 }
export type Valve = { a: number, l: number, y: number, r: number }
Night.VALVES = {} :: { Valve }
for i = 0, 7 do
	table.insert(Night.VALVES, { a = 37 - i * 10.4, l = -66.2, y = 34.4 + i * 1.75, r = 2.7 })
end
Night.HEAD_Y = 48.4 -- the top of his head
Night.SPARK = { a = B.a + B.first, l = B.l, y = 50 }
-- The valves pop shut, two in every four at a time, a moment's warning first: how far down valve i is
-- (0 up, 1 down) at time t, and whether it's about to go.
Night.VALVE = { every = 5.2, down = 1.3, warn = 1.2, drop = 3 }
function Night.valve(i: number, t: number): (number, boolean)
	local V = Night.VALVE
	local at = (t + (i % 4) * V.every / 4) % V.every
	if at < V.down then
		return math.clamp(math.min(at, V.down - at) / 0.2, 0, 1), false
	end
	return 0, V.every - at < V.warn
end
Night.ENGINE_LEAST = 14

-- ---- 4. Crash Lab ---------------------------------------------------------------------------------

-- The fuses are in a box by the way in; the board's on the far wall. Dummies out on each trip.
Night.BOX = { a = 56.5, l = 18 }
Night.TRIPS = { 4, 5, 6 }
Night.BUMP = { speed = { 11, 12, 13 }, touch = 3.3, apart = 5, start = 16, carry = 14, board = 7 }
-- On the last trip the lights go for a moment every so often: nobody sees anything then.
Night.FLICKER = { every = 7, dark = 0.55, warn = 0.8 }
function Night.dark(trip: number, t: number): (boolean, boolean)
	if trip < 3 then
		return false, false
	end
	local at = t % Night.FLICKER.every
	return at > Night.FLICKER.every - Night.FLICKER.dark, at > Night.FLICKER.every - Night.FLICKER.dark - Night.FLICKER.warn
end
-- What stands in the lab, as far as a dummy's concerned: { a, l, how far to keep off }.
local SOLID = { { 82.5, -45, 11 }, { 82.5, 0, 7 }, { 56, -44, 5 }, { 111, -45, 4 } }
export type Bump = { a: number, l: number }
-- One step for a dummy nobody's looking at, after whoever's at (a, l). others: the rest of them.
function Night.bumpStep(b: Bump, others: { Bump }, a: number, l: number, speed: number, dt: number): Bump
	local da, dl = a - b.a, l - b.l
	local d = math.sqrt(da * da + dl * dl)
	if d < 0.05 then
		return { a = b.a, l = b.l }
	end
	local va, vl = da / d, dl / d
	local function off(oa: number, ol: number, r: number)
		local xa, xl = b.a - oa, b.l - ol
		local e = math.sqrt(xa * xa + xl * xl)
		if e < r and e > 0.01 then
			local k = (r - e) / r * 2.2
			va += xa / e * k
			vl += xl / e * k
			-- (And round it, whichever way's nearer.)
			local side = if xa * dl - xl * da > 0 then 1 else -1
			va -= xl / e * k * side
			vl += xa / e * k * side
		end
	end
	for _, o in others do
		if o ~= b then
			off(o.a, o.l, Night.BUMP.apart)
		end
	end
	for _, s in SOLID do
		off(s[1], s[2], s[3])
	end
	local n = math.max(0.01, math.sqrt(va * va + vl * vl))
	local go = math.min(speed * dt, d)
	local to = { a = math.clamp(b.a + va / n * go, 52, 113), l = math.clamp(b.l + vl / n * go, -46, 22) }
	-- (Never through one another.)
	for _, o in others do
		if o ~= b then
			local new = (to.a - o.a) ^ 2 + (to.l - o.l) ^ 2
			if new < 6 and new < (b.a - o.a) ^ 2 + (b.l - o.l) ^ 2 then
				return { a = b.a, l = b.l }
			end
		end
	end
	return to
end
function Night.bumpTouch(b: Bump, a: number, l: number): boolean
	return (b.a - a) ^ 2 + (b.l - l) ^ 2 < Night.BUMP.touch ^ 2
end
Night.CRASH_LEAST = 12

-- ---- Rematches ------------------------------------------------------------------------------------

-- The time to beat at each of the four, in seconds, once the night's won: 10,000 coins the first time,
-- and all four on top of that (Kegan's approved numbers, 2026-12-28).
Night.GOLD = { lights = 75, engine = 60, crash = 80, chase = 100 }
Night.GOLD_PAY = 10000
Night.ALL_GOLD = { coins = 75000, gems = 750, title = Night.FRIEND_TITLE }

-- Where each hall's exhibit is met (its go begins there), and how near counts as being at it.
Night.MEET = {
	lights = { a = -78, l = -30, r = 11 },
	engine = { a = -46, l = -61, r = 13 },
	crash = { a = Night.BOX.a, l = Night.BOX.l, r = 10 },
	chase = { a = -131, l = -14, r = 14 },
} :: { [string]: { a: number, l: number, r: number } }
Night.DOOR = { a = -M.A - 4, l = Halls.SIDE_DOOR.l } -- Marge's side door, outside it
Night.DOOR_IN = { a = -M.A + 9, l = Halls.SIDE_DOOR.l } -- and inside

return Night
