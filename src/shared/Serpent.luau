--!strict
-- The Temple of the Stone Serpent, the Lost Valley's secret (Kegan's approved plan, 2026-12-27): seven
-- rooms, a puzzle in each, and the Basilisk at the end. This is the rules and what's saved (plain
-- arithmetic, for server/Serpent, client/Serpent and the tests); where things stand is
-- shared/SerpentRooms, the valley outside shared/LostValley.
--
--   1. The Breathing Walls  blocks slam from the sides; the serpent whose eyes light is about to strike.
--   2. The Golden Idol      nine stones, one as heavy as the idol, three weighings on the balance.
--                           Swap that stone for the idol; the wrong one, and the stones shuffle.
--   3. The Boulder Run      a boulder behind you, a fork ahead: the mural by the door shows, in order,
--                           which sign to follow.
--   4. The Three Cisterns   8, 5 and 3 measures: pour until two hold 4 each, and the room floods and
--                           floats you up. Out of pours and it all drains back.
--   5. The Watchers         stone heads turning; push the blocks and stay out of their sight.
--   6. The Shifting Halls   levers slide whole rows of halls with you inside them.
--   7. The Serpent's Heart  step on the floor's stones to turn their channels, till the green water
--                           runs from the serpent's mouth to the seal. It all turns back every 90 s.
--
-- Every player's puzzles are their own (from their user id), so nobody can copy a friend's answer.
-- Finishing a room is saved at once: they're let back in at the next one.

local Serpent = {}

Serpent.QUEST = "stoneserpent"
Serpent.TITLE = "Serpent Keeper"

export type Room = { id: string, name: string, sub: string, hint: string }
-- (ids are saved: never rename. hint: a page of Pilar's notebook.)
Serpent.ROOMS = {
	{ id = "walls", name = "The Breathing Walls", sub = "Room 1 of 7", hint = "A serpent's eyes light up just before it strikes. Stand by the one that's dark." },
	{ id = "idol", name = "The Golden Idol", sub = "Room 2 of 7", hint = "Weigh three against three. The heavy stone is in the pan that sinks, or in neither." },
	{ id = "boulder", name = "The Boulder Run", sub = "Room 3 of 7", hint = "The mural by the door shows four signs. Learn them in order before you run." },
	{ id = "cisterns", name = "The Three Cisterns", sub = "Room 4 of 7", hint = "Eight, five and three. Start by filling the five." },
	{ id = "watchers", name = "The Watchers", sub = "Room 5 of 7", hint = "They can't see through stone. Push a block ahead of you and stay behind it." },
	{ id = "halls", name = "The Shifting Halls", sub = "Room 6 of 7", hint = "Each lever slides one whole row. The stone model shows where the doorways line up." },
	{ id = "heart", name = "The Serpent's Heart", sub = "Room 7 of 7", hint = "Start at the serpent's mouth and lead the water on, one stone at a time." },
} :: { Room }
-- What's after the last room: the way out, in the Basilisk (shared/SerpentCoil).
Serpent.EXIT = { id = "coil", name = "The Serpent's Coil", sub = "The way out" }
Serpent.INDEX = {} :: { [string]: number }
for i, r in Serpent.ROOMS do
	Serpent.INDEX[r.id] = i
end

-- The saved keys, kept with the side quests (a flag each).
function Serpent.key(id: string): string
	return `serpent.{id}`
end
Serpent.OUT_KEY = "serpent.out" -- landed in the glade in the Basilisk

-- Numbers of a player's own: the same every time for the same player and salt, each a call away.
function Serpent.rng(userId: number, salt: number): (number) -> number
	local s = (math.abs(math.floor(userId)) % 2147483647 * 48271 + salt * 69621 + 12345) % 2147483647
	if s == 0 then
		s = 1
	end
	local function step(): number
		s = s * 48271 % 2147483647
		return s
	end
	for _ = 1, 3 do
		step()
	end
	-- (1 .. n)
	return function(n: number): number
		return math.floor(step() / 2147483647 * n) % n + 1
	end
end

-- ---- What's done ------------------------------------------------------------------------------------

export type State = { done: number, out: boolean }

-- From what's saved with their side quests: how many rooms are done, in order.
function Serpent.fromState(saved: { [string]: any }?): State
	local q = saved or {}
	local n = 0
	for i, r in Serpent.ROOMS do
		if (q[Serpent.key(r.id)] or 0) > 0 then
			n = i
		else
			break
		end
	end
	return { done = n, out = (q[Serpent.OUT_KEY] or 0) > 0 }
end
function Serpent.encode(s: State): string
	return `{s.done},{if s.out then 1 else 0}`
end
function Serpent.decode(text: string?): State
	local parts = string.split(text or "", ",")
	return { done = math.clamp(tonumber(parts[1]) or 0, 0, #Serpent.ROOMS), out = parts[2] == "1" }
end

-- ---- 1. The Breathing Walls -------------------------------------------------------------------------

-- Six pairs of serpent blocks along the hall. In each, one side at a time slams out over all but the
-- other side's edge, holds, and draws back; then the other. Its eyes light WARN seconds before.
Serpent.WALLS = 6
Serpent.WALL_BEAT = 3.4 -- seconds from one side's strike to the other's
Serpent.WALL_WARN = 1.15
Serpent.WALL_SLAM = 0.16
Serpent.WALL_HOLD = 0.7
Serpent.WALL_BACK = 0.8
-- Pair k at time t for a player: how far out each side is (0 .. 1), and which side's eyes are lit
-- (-1, 1, or 0).
function Serpent.wallAt(userId: number, k: number, t: number): (number, number, number)
	local r = Serpent.rng(userId, 100 + k)
	local first = if r(2) == 1 then -1 else 1
	-- (Each pair strikes a little after the last, so there's always a next step to time.)
	local beat = Serpent.WALL_BEAT
	local p = t + k * 1.3 + r(10) * 0.05
	local n = math.floor(p / beat)
	local at = p - n * beat
	local side = if n % 2 == 0 then first else -first
	local out, eyes = 0, 0
	local hit = Serpent.WALL_WARN
	if at < hit then
		eyes = side
	elseif at < hit + Serpent.WALL_SLAM then
		eyes = side
		out = (at - hit) / Serpent.WALL_SLAM
		out *= out
	elseif at < hit + Serpent.WALL_SLAM + Serpent.WALL_HOLD then
		out = 1
	elseif at < hit + Serpent.WALL_SLAM + Serpent.WALL_HOLD + Serpent.WALL_BACK then
		local q = (at - hit - Serpent.WALL_SLAM - Serpent.WALL_HOLD) / Serpent.WALL_BACK
		out = 1 - q * q * (3 - 2 * q)
	end
	return if side < 0 then out else 0, if side > 0 then out else 0, eyes
end

-- ---- 2. The Golden Idol ------------------------------------------------------------------------------

Serpent.STONES = 9
Serpent.WEIGHINGS = 3
-- The stone as heavy as the idol, this time round (round goes up each time they're shuffled).
function Serpent.heavy(userId: number, round: number): number
	return Serpent.rng(userId, 200 + round)(Serpent.STONES)
end
-- A list of stones from its text ("147"), or nil if it isn't one.
function Serpent.stones(text: string): { number }?
	if not string.match(text, "^[1-9]*$") or #text > Serpent.STONES then
		return nil
	end
	local out, seen = {}, {}
	for i = 1, #text do
		local n = tonumber(string.sub(text, i, i)) :: number
		if seen[n] then
			return nil
		end
		seen[n] = true
		table.insert(out, n)
	end
	return out
end
-- The pans loaded with these: -1 the left sinks, 1 the right, 0 level. (All but one weigh the same; the
-- heavy one half as much again.)
function Serpent.weigh(heavy: number, left: { number }, right: { number }): number
	local l = #left + (if table.find(left, heavy) then 0.5 else 0)
	local r = #right + (if table.find(right, heavy) then 0.5 else 0)
	return if l > r then -1 elseif r > l then 1 else 0
end

-- ---- 3. The Boulder Run ------------------------------------------------------------------------------

Serpent.FORKS = 4
Serpent.SIGNS = { "sun", "moon", "frog", "bird" }
-- At each fork: the safe branch (-1 left, 1 right), the sign carved over it, and the other one's.
export type Fork = { safe: number, sign: string, wrong: string }
function Serpent.forks(userId: number, round: number): { Fork }
	local r = Serpent.rng(userId, 300 + round)
	local out = {}
	local last = ""
	for _ = 1, Serpent.FORKS do
		local a = r(#Serpent.SIGNS)
		if Serpent.SIGNS[a] == last then
			a = a % #Serpent.SIGNS + 1
		end
		local b = (a + r(#Serpent.SIGNS - 1) - 1) % #Serpent.SIGNS + 1
		last = Serpent.SIGNS[a]
		table.insert(out, { safe = if r(2) == 1 then -1 else 1, sign = last, wrong = Serpent.SIGNS[b] })
	end
	return out
end

-- ---- 4. The Three Cisterns ---------------------------------------------------------------------------

Serpent.TANKS = { 8, 5, 3 }
Serpent.POURS = 12 -- as many as they get (seven will do it)
function Serpent.full(): { number }
	return { 8, 0, 0 }
end
-- Pours tank a into tank b until a's empty or b's full: how much went (0: nothing could).
function Serpent.pour(levels: { number }, a: number, b: number): number
	if a == b or not levels[a] or not levels[b] then
		return 0
	end
	local n = math.min(levels[a], Serpent.TANKS[b] - levels[b])
	levels[a] -= n
	levels[b] += n
	return n
end
function Serpent.level(levels: { number }): boolean
	return levels[1] == 4 and levels[2] == 4
end
-- Where each tank stands for a player: places[1..3] = which tank is at the left, middle and right.
function Serpent.places(userId: number): { number }
	local r = Serpent.rng(userId, 400)
	local all = { { 1, 2, 3 }, { 2, 1, 3 }, { 3, 1, 2 }, { 1, 3, 2 }, { 2, 3, 1 }, { 3, 2, 1 } }
	return all[r(#all)]
end

-- ---- 5. The Watchers ---------------------------------------------------------------------------------

-- A hall WATCH.half wide each way and WATCH.len long. Stone heads turn from side to side; a block on a
-- rail is pushed ahead a notch at a time and hides whoever's in its shadow. Each rail stops short, and
-- the next block waits across the hall. Half the players have it all the other way round.
Serpent.SEEN = 0.45 -- seconds in a watcher's sight before it has you
Serpent.WATCH = { half = 34, len = 160, notch = 9, push = 0.8, wide = 11, deep = 5 }
-- (u, v): where its eyes are; face: the middle of its look (radians round from +v); swing: how far it
-- turns each way; half: half its sight's width; range: how far it sees.
export type Watcher = { u: number, v: number, face: number, swing: number, half: number, range: number }
export type Rail = { u: number, v: number, notches: number }
local WATCHERS: { Watcher } = {
	{ u = 31, v = 72, face = math.pi + 0.86, swing = 0.42, half = 0.24, range = 62 },
	{ u = -31, v = 101, face = math.pi - 0.86, swing = 0.42, half = 0.24, range = 62 },
	{ u = 31, v = 151, face = math.pi + 0.86, swing = 0.42, half = 0.24, range = 62 },
	{ u = -31, v = 151, face = math.pi - 0.95, swing = 0.4, half = 0.2, range = 40 },
}
local RAILS: { Rail } = {
	{ u = -15, v = 26, notches = 4 },
	{ u = 15, v = 68, notches = 4 },
	{ u = -13, v = 108, notches = 3 },
}
function Serpent.mirror(userId: number): number
	return if Serpent.rng(userId, 500)(2) == 1 then 1 else -1
end
function Serpent.watchers(userId: number): { Watcher }
	local m = Serpent.mirror(userId)
	local out = {}
	for k, w in WATCHERS do
		out[k] = { u = w.u * m, v = w.v, face = if m == 1 then w.face else 2 * math.pi - w.face, swing = w.swing, half = w.half, range = w.range }
	end
	return out
end
function Serpent.rails(userId: number): { Rail }
	local m = Serpent.mirror(userId)
	local out = {}
	for k, r in RAILS do
		out[k] = { u = r.u * m, v = r.v, notches = r.notches }
	end
	return out
end
-- Which way watcher k looks at time t: it holds one side, turns, holds the other.
function Serpent.gazeAt(userId: number, k: number, t: number): number
	local w = WATCHERS[k]
	local period = 7.5 + (k % 3) * 0.8
	local p = ((t + k * 2.1 + userId % 97 * 0.31) % period) / period
	local function ease(q: number): number
		return q * q * (3 - 2 * q)
	end
	local s
	if p < 0.3 then
		s = -1
	elseif p < 0.5 then
		s = -1 + 2 * ease((p - 0.3) / 0.2)
	elseif p < 0.8 then
		s = 1
	else
		s = 1 - 2 * ease((p - 0.8) / 0.2)
	end
	local m = Serpent.mirror(userId)
	return (if m == 1 then w.face else 2 * math.pi - w.face) + s * w.swing * m
end
-- How far a look from (u, v) along `angle` goes before a block stops it. blocks: { u, v } middles.
function Serpent.sight(u: number, v: number, angle: number, range: number, blocks: { { u: number, v: number } }): number
	local du, dv = math.sin(angle), math.cos(angle)
	local W = Serpent.WATCH
	local best = range
	-- (The hall's own walls.)
	if math.abs(du) > 1e-4 then
		best = math.min(best, ((if du > 0 then W.half else -W.half) - u) / du)
	end
	for _, b in blocks do
		local near, far = 0, math.huge
		for _, q in { { u, du, b.u, W.wide / 2 }, { v, dv, b.v, W.deep / 2 } } do
			local d = if math.abs(q[2]) < 1e-6 then 1e-6 else q[2]
			local t1, t2 = (q[3] - q[4] - q[1]) / d, (q[3] + q[4] - q[1]) / d
			near, far = math.max(near, math.min(t1, t2)), math.min(far, math.max(t1, t2))
		end
		if near < far and near > 0 then
			best = math.min(best, near)
		end
	end
	return best
end
-- Whether any watcher sees someone at (u, v) at time t: which one.
function Serpent.spotted(userId: number, u: number, v: number, t: number, blocks: { { u: number, v: number } }): number?
	for k, w in Serpent.watchers(userId) do
		local du, dv = u - w.u, v - w.v
		local d = math.sqrt(du * du + dv * dv)
		if d < w.range then
			local a = math.atan2(du, dv)
			local off = (a - Serpent.gazeAt(userId, k, t) + math.pi) % (2 * math.pi) - math.pi
			if math.abs(off) < w.half and Serpent.sight(w.u, w.v, a, w.range, blocks) >= d - 0.5 then
				return k
			end
		end
	end
	return nil
end

-- ---- 6. The Shifting Halls ---------------------------------------------------------------------------

-- Four rows of halls between the way in and the way out, HALL_WIDE cells showing. Each row is a strip
-- of cells that slides by one cell at a time, HALL_SLOTS places, round and round. A cell's doorways are
-- N (toward the way out), S, E and W; a lever stands in some cells and slides its row.
Serpent.HALL_ROWS = 4
Serpent.HALL_WIDE = 5
Serpent.HALL_SLOTS = 3
export type Cell = { n: boolean, s: boolean, e: boolean, w: boolean, lever: number? }
export type Halls = { rows: { { Cell } }, at: { number }, start: number, goal: number }

local function shallow(t: { number }): string
	return table.concat(t, "")
end
-- The strip's cell (1 .. wide + slots - 1) that's in column c (1 .. wide) with its row at place o (0 up).
function Serpent.hallCell(c: number, o: number): number
	return c + Serpent.HALL_SLOTS - 1 - o
end
-- What can be done from cell i of row r with the rows at `at`: the moves, each { r, i, at }. A step into
-- the next cell, or the lever pulled.
function Serpent.hallMoves(h: Halls, r: number, i: number, at: { number }): { { r: number, i: number, at: { number }, lever: number? } }
	local out = {}
	local cell = h.rows[r][i]
	local c = i - (Serpent.HALL_SLOTS - 1) + at[r]
	if cell.e and h.rows[r][i + 1] and h.rows[r][i + 1].w then
		table.insert(out, { r = r, i = i + 1, at = at })
	end
	if cell.w and h.rows[r][i - 1] and h.rows[r][i - 1].e then
		table.insert(out, { r = r, i = i - 1, at = at })
	end
	if c >= 1 and c <= Serpent.HALL_WIDE then
		for _, q in { { r + 1, "n", "s" }, { r - 1, "s", "n" } } do
			local nr = q[1] :: number
			local row = h.rows[nr]
			if row and (cell :: any)[q[2]] then
				local j = Serpent.hallCell(c, at[nr])
				if row[j] and (row[j] :: any)[q[3]] then
					table.insert(out, { r = nr, i = j, at = at })
				end
			end
		end
	end
	if cell.lever then
		local moved = table.clone(at)
		moved[cell.lever] = (moved[cell.lever] + 1) % Serpent.HALL_SLOTS
		table.insert(out, { r = r, i = i, at = moved, lever = cell.lever })
	end
	return out
end
-- The fewest levers from the way in to the way out (nil: can't be done), and whether every place that
-- can be reached can still get out from there.
function Serpent.hallSolve(h: Halls): (number?, boolean)
	local function code(r: number, i: number, at: { number }): string
		return `{r}.{i}.{shallow(at)}`
	end
	local first = { r = 1, i = Serpent.hallCell(h.start, h.at[1]), at = h.at }
	if not h.rows[1][first.i].s then
		return nil, false
	end
	local seen: { [string]: number } = { [code(1, first.i, h.at)] = 0 }
	local back: { [string]: { string } } = {}
	local goals: { string } = {}
	local best: number? = nil
	-- (Fewest levers: steps cost nothing, so what's at hand is taken from the front.)
	local ring = { first }
	local pulls = 0
	while #ring > 0 do
		local nextRing = {}
		local k = 1
		while k <= #ring do
			local q = ring[k]
			k += 1
			local me = code(q.r, q.i, q.at)
			if q.r == Serpent.HALL_ROWS and h.rows[q.r][q.i].n and q.i - (Serpent.HALL_SLOTS - 1) + q.at[q.r] == h.goal then
				if not best then
					best = pulls
				end
				table.insert(goals, me)
			end
			for _, m in Serpent.hallMoves(h, q.r, q.i, q.at) do
				local c = code(m.r, m.i, m.at)
				local from = back[c]
				if not from then
					from = {}
					back[c] = from
				end
				table.insert(from, me)
				if not seen[c] then
					seen[c] = pulls
					table.insert(if m.lever then nextRing else ring, m)
				end
			end
		end
		ring = nextRing :: any
		pulls += 1
	end
	-- (Back from the ways out: every place seen that's never met is a dead end for good.)
	local ok: { [string]: boolean } = {}
	local todo = table.clone(goals)
	for _, g in goals do
		ok[g] = true
	end
	while #todo > 0 do
		local g = table.remove(todo) :: string
		for _, b in back[g] or {} do
			if not ok[b] then
				ok[b] = true
				table.insert(todo, b)
			end
		end
	end
	for c in seen do
		if not ok[c] then
			return best, false
		end
	end
	return best, #goals > 0
end
-- A player's own halls: made from their numbers, and the first ones that take between 5 and 9 levers and
-- never shut anyone in.
local hallCache: { [number]: Halls } = {}
function Serpent.halls(userId: number): Halls
	local had = hallCache[userId]
	if had then
		return had
	end
	local cells = Serpent.HALL_WIDE + Serpent.HALL_SLOTS - 1
	local fallback: Halls? = nil
	for try = 1, 600 do
		local r = Serpent.rng(userId, 600 + try)
		local rows = {}
		for row = 1, Serpent.HALL_ROWS do
			local list: { Cell } = {}
			for i = 1, cells do
				list[i] = { n = false, s = false, e = false, w = false }
			end
			-- Halls two or three cells long, a doorway or two off each, a lever in every one.
			local i = 1
			while i <= cells do
				local long = math.min(cells - i + 1, 1 + r(2))
				for k = i, i + long - 2 do
					list[k].e, list[k + 1].w = true, true
				end
				list[i + r(long) - 1].n = true
				list[i + r(long) - 1].s = true
				local at = i + r(long) - 1
				-- (Its own row mostly; now and then a neighbour's.)
				local which = if r(3) > 1 then row else math.clamp(row + (if r(2) == 1 then 1 else -1), 1, Serpent.HALL_ROWS)
				list[at].lever = which
				i += long
			end
			rows[row] = list
		end
		local h: Halls = { rows = rows, at = { r(3) - 1, r(3) - 1, r(3) - 1, r(3) - 1 }, start = 3, goal = 3 }
		local n, open = Serpent.hallSolve(h)
		if n and open then
			fallback = fallback or h
			if n >= 5 and n <= 9 then
				fallback = h
				break
			end
		end
	end
	hallCache[userId] = fallback :: Halls
	return fallback :: Halls
end

-- ---- 7. The Serpent's Heart --------------------------------------------------------------------------

Serpent.HEART = 5 -- stones each way
Serpent.HEART_TIME = 90
-- A stone's channel: "I" straight across, "L" round a corner, "T" three ways; turn 0 .. 3 quarter turns.
export type Stone = { kind: string, turn: number }
export type Heart = { stones: { Stone }, from: number, to: number, path: { number } }
-- (Sides: 1 north (+z, toward the seal), 2 east, 3 south, 4 west.)
local OPEN = { I = { 1, 3 }, L = { 1, 2 }, T = { 1, 2, 4 } } :: { [string]: { number } }
function Serpent.sides(s: Stone): { [number]: boolean }
	local out = {}
	for _, d in OPEN[s.kind] do
		out[(d - 1 + s.turn) % 4 + 1] = true
	end
	return out
end
function Serpent.stoneAt(col: number, row: number): number
	return (row - 1) * Serpent.HEART + col
end
local STEP = { { 0, 1 }, { 1, 0 }, { 0, -1 }, { -1, 0 } }
-- The stones the water runs through from the serpent's mouth (under the first row, at column from), in
-- the order it reaches them, and whether it comes out at the seal.
function Serpent.flow(h: Heart): ({ number }, boolean)
	local N = Serpent.HEART
	local wet: { [number]: boolean } = {}
	local order: { number } = {}
	local first = Serpent.stoneAt(h.from, 1)
	if not Serpent.sides(h.stones[first])[3] then
		return order, false
	end
	wet[first] = true
	table.insert(order, first)
	local won = false
	local k = 1
	while k <= #order do
		local i = order[k]
		k += 1
		local col, row = (i - 1) % N + 1, (i - 1) // N + 1
		local open = Serpent.sides(h.stones[i])
		if row == N and col == h.to and open[1] then
			won = true
		end
		for d = 1, 4 do
			local c, r = col + STEP[d][1], row + STEP[d][2]
			if open[d] and c >= 1 and c <= N and r >= 1 and r <= N then
				local j = Serpent.stoneAt(c, r)
				if not wet[j] and Serpent.sides(h.stones[j])[(d + 1) % 4 + 1] then
					wet[j] = true
					table.insert(order, j)
				end
			end
		end
	end
	return order, won
end
-- A player's own floor: a way worked out from mouth to seal, its stones turned out of true, the rest any
-- kind. path: the way's stones (for the tests).
function Serpent.heart(userId: number): Heart
	local N = Serpent.HEART
	for try = 1, 50 do
		local r = Serpent.rng(userId, 700 + try)
		local from, to = r(N), r(N)
		-- The way up: along each row to where it climbs to the next.
		local path = {}
		local col = from
		local arrive: { [number]: { number } } = {}
		local cameBy = 3
		for row = 1, N do
			local up = if row == N then to else r(N)
			while true do
				local i = Serpent.stoneAt(col, row)
				local go = if up > col then 2 elseif up < col then 4 else 1
				arrive[i] = { cameBy, go }
				table.insert(path, i)
				if go == 1 then
					cameBy = 3
					break
				end
				cameBy = if go == 2 then 4 else 2
				col += if go == 2 then 1 else -1
			end
		end
		if #path < 11 or #path > 17 then
			continue
		end
		local stones: { Stone } = {}
		for i = 1, N * N do
			local a = arrive[i]
			if a then
				local straight = (a[1] - a[2]) % 2 == 0
				stones[i] = { kind = if straight then "I" elseif r(5) == 1 then "T" else "L", turn = r(4) - 1 }
			else
				stones[i] = { kind = ({ "I", "L", "L", "T" })[r(4)], turn = r(4) - 1 }
			end
		end
		local h: Heart = { stones = stones, from = from, to = to, path = path }
		local wet, won = Serpent.flow(h)
		if not won and #wet < 5 then
			return h
		end
	end
	error("no heart") -- (never: tests/serpent tries thousands of players)
end
-- Steps on stone i: a quarter turn.
function Serpent.turn(h: Heart, i: number)
	local s = h.stones[i]
	if s then
		s.turn = (s.turn + 1) % 4
	end
end

return Serpent
