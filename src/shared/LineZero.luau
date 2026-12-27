--!strict
-- The Citywide Mystery's first case, "Line Zero" (Kegan's approved plan and prizes, 2026-12-27).
-- In 1978 the last train on Line Zero left Velora Square at midnight and never arrived. Now
-- someone calling themselves The Conductor leaves a clue somewhere on the map every Monday, the
-- same day for everyone. Solve them on Detective Nora Quill's case board in Velora Square; after
-- the last, the line's bricked-up station opens for every server at once.
--
-- This module is the rules alone (tests/linezero): the calendar, each player's own puzzles, what a
-- clue pays, and the record kept for each player. server/LineZero checks and pays;
-- client/LineZero draws the board's face, the station maps, the carriage's tags and Nora;
-- client/Popups/LineZero has the cards. The board itself is shared/CaseBoard, the carriage
-- shared/LostCarriage, the signal box shared/SignalBox; the phones are the city's own.
--
-- The repo is public, so nobody's answer is in here: each player's puzzles come from a random seed
-- made on the server and kept in their record (never sent), and only what they've seen so far
-- reaches their screen (LineZero.view).

local roblox: any = (getfenv(1) :: any).game
local function shared(name: string): any
	if roblox then
		return require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)("./" .. name)
end

local LineZero = {}

-- ---------------------------------------------------------------------------------------------
-- The calendar (UTC). Every Monday from START a clue opens; all of them stay open for latecomers.

local DAY = 86400
LineZero.WEEK = 7 * DAY
LineZero.START = 1799020800 -- Monday, January 4, 2027, 00:00 UTC
LineZero.OPENING = 1801332000 -- Saturday, January 30, 2027, 18:00 UTC: Station 13
-- How many of the four clues are in the game yet (the next parts of the build raise it).
LineZero.BUILT = 4

export type Clue = {
	id: string,
	name: string,
	flag: string, -- its Explorer's Book page (shared/ExplorerBook, how.key)
	evidence: string, -- what solving it puts on the board
	story: string, -- and what that says
	hints: { string }, -- Nora's: from Monday, from Wednesday, from Friday
}

LineZero.CLUES = {
	{
		id = "dot",
		name = "The 13th Dot",
		flag = "case.linezero.1",
		evidence = "A torn train ticket",
		story = "One way to Ashgate, 1978. That station isn't on any map.",
		hints = {
			"Someone scratched a letter into every subway map. Read all ten, then spell the missing station.",
			"The last train left Velora Square at midnight. Anything earlier was a different train.",
			"Start at Velora Square, 12:00. Then follow the times, past one o'clock.",
		},
	},
	{
		id = "carriage",
		name = "The Lost Carriage",
		flag = "case.linezero.2",
		evidence = "The driver's logbook",
		story = "The last page says: \"Listen for the phones at night.\"",
		hints = {
			"This came in the post. Find that carriage in the farmland, and see what's under its floor.",
			"Look behind the carriage. That farm has a giant horse at its gate and a purple barn.",
			"It's Wildflower Farm, on the east side of the Farm Loop.",
		},
	},
	{
		id = "call",
		name = "The Midnight Call",
		flag = "case.linezero.3",
		evidence = "The Conductor's tape",
		story = "The voice says: \"Find the signal box by the highway. Turn its power back on.\"",
		hints = {
			"After dark, payphones ring across Velora. Answer one, then race to the next before it stops.",
			"The first phone is the one nearest my board. There are five, so bring a car.",
			"Each phone plays two notes. After the fifth, play all ten back in order.",
		},
	},
	{
		id = "signal",
		name = "The Signal Box",
		flag = "case.linezero.4",
		evidence = "The brass Line Zero key",
		story = "The tag on it says: \"Station 13.\" Keep it safe.",
		hints = {
			"There's an old signal box by the highway, just outside Velora. Its power went off in 1978.",
			"Each lever moves the switches with its letter. Trace the light's way before you send it.",
			"Work back from the green lamp. Every lever counts, and only one setting gets the light home.",
		},
	},
} :: { Clue }

-- When clue k opens.
function LineZero.opensAt(k: number): number
	return LineZero.START + (k - 1) * LineZero.WEEK
end

-- How many clues are open at t (0 before the first Monday).
function LineZero.live(t: number): number
	if t < LineZero.START then
		return 0
	end
	return math.min(LineZero.BUILT, #LineZero.CLUES, math.floor((t - LineZero.START) / LineZero.WEEK) + 1)
end

-- Seconds until the next clue opens, or nil when there's none to wait for.
function LineZero.untilNext(t: number): number?
	local k = LineZero.live(t) + 1
	if k > #LineZero.CLUES then
		return nil
	end
	return math.max(0, LineZero.opensAt(k) - t)
end

-- Which of Nora's hints clue k has reached at t: 1 from Monday, 2 from Wednesday, 3 from Friday.
function LineZero.hintLevel(k: number, t: number): number
	local days = (t - LineZero.opensAt(k)) / DAY
	return if days >= 4 then 3 elseif days >= 2 then 2 else 1
end

function LineZero.hint(k: number, t: number): string
	local c = LineZero.CLUES[k]
	return c.hints[LineZero.hintLevel(k, t)] or c.hints[1] or ""
end

-- A wait in words short enough for a note on the board: "6d 4h", "4h 12m", "12:09".
function LineZero.wait(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	local d, h, m = s // DAY, s % DAY // 3600, s % 3600 // 60
	if d > 0 then
		return `{d}d {h}h`
	elseif h > 0 then
		return `{h}h {m}m`
	end
	return string.format("%d:%02d", m, s % 60)
end

-- Who minds the case (client/StoryTalk draws their face; the look's in shared/SideQuests.LOOKS).
LineZero.CAST = { nora = { name = "Detective Quill", colour = "#4a6a94", look = "noraquill" } }

-- What Nora says with nothing for you to do: before the first clue, and between two.
LineZero.SAY = {
	before = "Someone calling themselves The Conductor wrote to me. Clue one lands Monday.",
	between = "Good work. The Conductor's next clue lands Monday.",
	last = "That's all four. Now we wait for Station 13 to open.",
	open = "Station 13 is open! Take any subway to Ashgate. All four things open its gate.",
	closed = "The last ride is finished. Case closed. I couldn't have done it without you.",
}

-- ---------------------------------------------------------------------------------------------
-- What a clue pays (Kegan's OK, 2026-12-27), once each.
LineZero.PAY = { coins = 25000, gems = 250 }
-- All four solved before Station 13 opens.
LineZero.FIRST_TITLE = "First Passenger"

-- The city's power meter: every solve in the whole game fills it a little, and if it's full when
-- Station 13 opens, everyone who's solved a clue gets the potion (shared/RollOdds.POTIONS). How many
-- solves fill it is set once, from how many real players solved the first clue in its first week, and
-- the meter shows from then on. It never decides whether the station opens.
LineZero.POWER = { from = LineZero.START + LineZero.WEEK, per = 2.5, least = 20, potion = "super" }
function LineZero.powerTarget(first: number): number
	return math.max(LineZero.POWER.least, math.ceil(first * LineZero.POWER.per))
end

-- ---------------------------------------------------------------------------------------------
-- Each player's puzzles, from their seed.

-- A small random stream: next(n) is 1 to n.
local function stream(seed: number, salt: number): (n: number) -> number
	local s = (math.floor(seed) * 7919 + salt * 104729 + 12345) % 2147483647
	if s == 0 then
		s = 1
	end
	local function step(): number
		s = s * 48271 % 2147483647
		return s
	end
	for _ = 1, 5 do
		step()
	end
	return function(n: number): number
		return math.floor(step() / 2147483647 * n) % n + 1
	end
end

local function shuffled(list: { any }, pick: (n: number) -> number): { any }
	local out = table.clone(list)
	for i = #out, 2, -1 do
		local j = pick(i)
		out[i], out[j] = out[j], out[i]
	end
	return out
end

-- Clue 1, The 13th Dot. The station wiped off every map, one letter of it scratched on each of
-- seven subway maps. The last train's timetable gives the order: it left Velora Square at 12:00, so
-- that map has the first letter and the rest follow by time, past one o'clock. The other three
-- maps' trains ran before midnight, and their letters aren't in the name.
LineZero.WORD = "ASHGATE"
LineZero.STATIONS = 10
LineZero.FIRST = 6 -- Velora Square in shared/Metro.stations()
local FAKES = { "R", "N", "L", "O", "D", "M", "B", "K", "C", "U" }

export type Dots = {
	letters: { string }, -- each station's letter
	minutes: { number }, -- each station's time, minutes from midnight (before it: negative)
	order: { number }, -- the seven real stations, first letter first
}

function LineZero.dots(seed: number): Dots
	local pick = stream(seed, 1)
	local others = {}
	for i = 1, LineZero.STATIONS do
		if i ~= LineZero.FIRST then
			table.insert(others, i)
		end
	end
	others = shuffled(others, pick)
	local fakes = shuffled(FAKES, pick)
	local letters: { string }, minutes: { number } = table.create(LineZero.STATIONS, ""), table.create(LineZero.STATIONS, 0)
	local order = { LineZero.FIRST }
	letters[LineZero.FIRST] = string.sub(LineZero.WORD, 1, 1)
	local at = 0
	for n = 2, #LineZero.WORD do
		local st = others[n - 1]
		-- (11 to 14 minutes apart: always past one o'clock by the end.)
		at += 10 + pick(4)
		letters[st], minutes[st] = string.sub(LineZero.WORD, n, n), at
		table.insert(order, st)
	end
	local before = 0
	for n = #LineZero.WORD, #others do
		local st = others[n]
		before -= 6 + pick(9)
		letters[st], minutes[st] = fakes[n], before
	end
	return { letters = letters, minutes = minutes, order = order }
end

-- Minutes from midnight on the timetable's clock: "12:24", "1:07", "11:48".
function LineZero.clock(minutes: number): string
	local m = minutes % 720
	local h = m // 60
	return string.format("%d:%02d", if h == 0 then 12 else h, m % 60)
end

-- Whether these stations, in this order, spell it. (Its two As may go either way round.)
function LineZero.spells(seed: number, picked: any): boolean
	if type(picked) ~= "table" or #picked ~= #LineZero.WORD then
		return false
	end
	local d = LineZero.dots(seed)
	local used: { [number]: boolean } = {}
	for n = 1, #LineZero.WORD do
		local st = picked[n]
		if type(st) ~= "number" or used[st] or d.letters[st] ~= string.sub(LineZero.WORD, n, n) then
			return false
		end
		used[st] = true
	end
	return true
end

-- Clue 2, The Lost Carriage. Its hatch shows four stickers in order. Each is on a suitcase, each
-- suitcase has its owner's name, and each owner's reserved seat has a number: the four seats open it.
LineZero.SEATS = 9
LineZero.PEOPLE = { "BAKER", "COLE", "DIAZ", "FINCH", "GRANT", "HOLT", "IVES", "LANE", "MOSS" }
LineZero.CASES = {
	{ id = "red", colour = "#c0392b", sticker = "🍒" },
	{ id = "blue", colour = "#2b6cb0", sticker = "🐳" },
	{ id = "green", colour = "#2f8f4e", sticker = "🍀" },
	{ id = "yellow", colour = "#e0a92e", sticker = "🌻" },
}

export type Luggage = {
	seats: { number }, -- who has each seat (an index into PEOPLE)
	owners: { number }, -- whose each suitcase is
	marks: { number }, -- the hatch's stickers, left to right (indexes into CASES)
}

function LineZero.luggage(seed: number): Luggage
	local pick = stream(seed, 2)
	local all = {}
	for i = 1, #LineZero.PEOPLE do
		all[i] = i
	end
	local seats = shuffled(all, pick)
	local owners = shuffled(all, pick)
	return { seats = seats, owners = { owners[1], owners[2], owners[3], owners[4] }, marks = shuffled({ 1, 2, 3, 4 }, pick) }
end

function LineZero.hatchCode(seed: number): { number }
	local l = LineZero.luggage(seed)
	local out = {}
	for i, mark in l.marks do
		out[i] = table.find(l.seats, l.owners[mark]) or 0
	end
	return out
end

function LineZero.opensHatch(seed: number, digits: any): boolean
	if type(digits) ~= "table" or #digits ~= 4 then
		return false
	end
	for i, d in LineZero.hatchCode(seed) do
		if digits[i] ~= d then
			return false
		end
	end
	return true
end

-- Clue 3, The Midnight Call. After dark (shared/Game/clock) the first of five payphones rings;
-- answering it plays two notes and sets the next one ringing, for as long as a starter car needs to
-- get there. Too late, and it's back to the first. After the fifth, the ten notes are played back
-- on that phone's keys, five keys to a phone.
-- (The city's own payphones, shared/StreetClutter: the kerb post's place in the city's frame, and
-- the way its front faces. tests/linezero holds them to where the city draws them.)
LineZero.PHONES = {
	{ u = -290, v = 9780, fu = 0, fv = -1 },
	{ u = -780, v = 10622, fu = -1, fv = 0 },
	{ u = -318, v = 11668, fu = 0, fv = -1 },
	{ u = 342, v = 12100, fu = 0, fv = 1 },
	{ u = 822, v = 11340, fu = 0, fv = 1 },
}
LineZero.KEYS = {
	{ colour = "#e53935", semi = 0 },
	{ colour = "#f9a825", semi = 2 },
	{ colour = "#43a047", semi = 4 },
	{ colour = "#1e88e5", semi = 7 },
	{ colour = "#8e44ad", semi = 9 },
}
LineZero.NOTES = 2 -- a phone's
LineZero.ANSWER = 20 -- seconds to hear a phone out, get back in and stop at the next
LineZero.PACE = 28 -- studs a second through the streets: a starter car's, corners and traffic in it

-- How long phone n (2 to 5) rings once the one before it's answered.
function LineZero.ringFor(n: number): number
	local a, b = LineZero.PHONES[n - 1], LineZero.PHONES[n]
	return LineZero.ANSWER + math.ceil((math.abs(a.u - b.u) + math.abs(a.v - b.v)) / LineZero.PACE)
end

-- The player's tune: ten keys (1 to 5), never one twice running.
function LineZero.tune(seed: number): { number }
	local pick = stream(seed, 3)
	local out: { number } = {}
	local was = 0
	for i = 1, #LineZero.PHONES * LineZero.NOTES do
		local k = pick(if was == 0 then #LineZero.KEYS else #LineZero.KEYS - 1)
		if was ~= 0 and k >= was then
			k += 1
		end
		out[i], was = k, k
	end
	return out
end

function LineZero.playsTune(seed: number, keys: any): boolean
	local tune = LineZero.tune(seed)
	if type(keys) ~= "table" or #keys ~= #tune then
		return false
	end
	for i, k in tune do
		if keys[i] ~= k then
			return false
		end
	end
	return true
end

-- Clue 4, The Signal Box: three boards of old track. The light runs left to right along the lanes;
-- where it meets a switch that's thrown it crosses to the lane beside it. Each lever throws every
-- switch with its letter. A gap in the rails crashes the light, and so does any end but the green
-- lamp's.
LineZero.BOARDS = {
	{ lanes = 3, cols = 5, levers = 3, switches = 6, gaps = 2 },
	{ lanes = 4, cols = 7, levers = 4, switches = 9, gaps = 4 },
	{ lanes = 4, cols = 9, levers = 5, switches = 13, gaps = 5 },
}
LineZero.LEVERS = {
	{ letter = "A", colour = "#e53935" },
	{ letter = "B", colour = "#1e88e5" },
	{ letter = "C", colour = "#f9a825" },
	{ letter = "D", colour = "#43a047" },
	{ letter = "E", colour = "#8e44ad" },
}

export type Switch = { c: number, lane: number, lever: number, thrown: boolean } -- between lane and lane + 1
export type Track = {
	lanes: number,
	cols: number,
	levers: number,
	from: number, -- the light's lane
	goal: number, -- the green lamp's
	switches: { Switch }, -- as they lie with no lever pulled
	gaps: { { number } }, -- { column, lane }: the rail's out after that column
}

-- Sends the light over a track with these levers pulled: its lane at the start and after each
-- column it got past, and whether it got home.
function LineZero.run(t: Track, pulled: { boolean }): ({ number }, boolean)
	local lane = t.from
	local path = { lane }
	for c = 1, t.cols do
		for _, s in t.switches do
			if s.c == c and (s.lane == lane or s.lane + 1 == lane) then
				if s.thrown ~= (pulled[s.lever] == true) then
					lane = if s.lane == lane then lane + 1 else s.lane
				end
				break
			end
		end
		table.insert(path, lane)
		for _, g in t.gaps do
			if g[1] == c and g[2] == lane then
				return path, false
			end
		end
	end
	return path, lane == t.goal
end

-- Every lever setting that gets the light home, as numbers (lever 1 is bit 1).
function LineZero.answers(t: Track): { number }
	local out = {}
	for n = 0, 2 ^ t.levers - 1 do
		local pulled = {}
		for i = 1, t.levers do
			pulled[i] = n // 2 ^ (i - 1) % 2 == 1
		end
		local _, home = LineZero.run(t, pulled)
		if home then
			table.insert(out, n)
		end
	end
	return out
end

-- The player's board n: tried over until just one setting works, and not the one it starts in.
function LineZero.track(seed: number, n: number): Track
	local B = LineZero.BOARDS[n]
	local pick = stream(seed, 3 + n)
	local best: Track? = nil
	local fewest = math.huge
	for _ = 1, 600 do
		-- One switch in every column first, then the rest where there's room beside it.
		local switches: { Switch } = {}
		local taken: { [number]: boolean } = {}
		local function put(c: number): boolean
			local lane = pick(B.lanes - 1)
			for l = lane - 1, lane + 1 do
				if taken[c * 10 + l] then
					return false
				end
			end
			taken[c * 10 + lane] = true
			local i = #switches
			table.insert(switches, { c = c, lane = lane, lever = i % B.levers + 1, thrown = pick(2) == 1 })
			return true
		end
		for c = 1, B.cols do
			put(c)
		end
		for _ = 1, 30 do
			if #switches >= B.switches then
				break
			end
			put(pick(B.cols))
		end
		-- (Whose switch is whose: shuffled, so a lever's aren't always as far apart.)
		local levers = {}
		for i, s in switches do
			levers[i] = s.lever
		end
		for i, l in shuffled(levers, pick) do
			switches[i].lever = l
		end
		local pulled, any = {}, false
		for i = 1, B.levers do
			pulled[i] = pick(2) == 1
			any = any or pulled[i]
		end
		local t: Track = { lanes = B.lanes, cols = B.cols, levers = B.levers, from = pick(B.lanes), goal = 0, switches = switches, gaps = {} }
		local path = LineZero.run(t, pulled)
		t.goal = path[#path]
		for _ = 1, 40 do
			if #t.gaps >= B.gaps then
				break
			end
			local c, lane = pick(B.cols - 1), pick(B.lanes)
			local free = path[c + 1] ~= lane
			for _, g in t.gaps do
				if g[2] == lane and math.abs(g[1] - c) < 2 then
					free = false
				end
			end
			if free then
				table.insert(t.gaps, { c, lane })
			end
		end
		local count = #LineZero.answers(t)
		if any and count < fewest and not select(2, LineZero.run(t, {})) then
			best, fewest = t, count
			if count == 1 then
				break
			end
		end
	end
	return best :: Track
end

-- A wrong answer stops the next try for this long (seconds).
LineZero.JAM = { 20, 45, 3, 2 }

-- ---------------------------------------------------------------------------------------------
-- The record kept for each player.

export type Record = {
	seed: number, -- 0: not made yet (the server gives them one)
	solved: { number }, -- when each clue was solved (0: not yet)
	read: { boolean }, -- the station maps they've read
	seen: number, -- the newest clue whose NEW CLUE card they've had
	heard: boolean, -- they've answered all five phones
	boards: number, -- the signal box's boards they've got the light over (the third solves it)
	bonus: boolean, -- they've had the full meter's potion
}

function LineZero.clean(raw: any): Record
	local rec: Record = { seed = 0, solved = {}, read = {}, seen = 0, heard = false, boards = 0, bonus = false }
	local t: any = if type(raw) == "table" then raw else {}
	if type(t.seed) == "number" and t.seed >= 1 and t.seed < 2147483647 then
		rec.seed = math.floor(t.seed)
	end
	for k = 1, #LineZero.CLUES do
		local at = type(t.solved) == "table" and t.solved[k]
		rec.solved[k] = if type(at) == "number" and at > 0 then math.floor(at) else 0
	end
	for i = 1, LineZero.STATIONS do
		rec.read[i] = type(t.read) == "table" and t.read[i] == true
	end
	if type(t.seen) == "number" then
		rec.seen = math.clamp(math.floor(t.seen), 0, #LineZero.CLUES + 1) -- (one more: Station 13's)
	end
	rec.heard = t.heard == true
	rec.bonus = t.bonus == true
	if type(t.boards) == "number" and t.boards == t.boards then
		rec.boards = math.clamp(math.floor(t.boards), 0, #LineZero.BOARDS - 1)
	end
	return rec
end

function LineZero.solvedCount(rec: Record): number
	local n = 0
	for _, at in rec.solved do
		if at > 0 then
			n += 1
		end
	end
	return n
end

-- Whether they solved all four before Station 13 opened, and whether they'd solved any by then.
function LineZero.early(rec: Record, all: boolean): boolean
	for _, at in rec.solved do
		local before = at > 0 and at < LineZero.OPENING
		if before ~= all then
			return not all
		end
	end
	return all
end

-- What the player's own screen may know at t (the "LineZero" attribute, JSON): how many clues are
-- open, which they've solved, and of each open puzzle only what stands in the world for them.
export type View = {
	live: number,
	solved: { boolean },
	seen: number,
	letters: { string }?, -- "" for a map not read yet
	times: { string }?,
	luggage: Luggage?,
	tune: { number }?, -- once they've heard it all
	boards: number?, -- the signal box's boards done, and the one that's up
	track: Track?,
	hall: { digits: { { number } }, wheels: { number }, points: { number }? }?, -- Station 13's, once it's open
}

-- Whether Station 13 is open at t (every server's, at once, for good).
function LineZero.opened(t: number): boolean
	return t >= LineZero.OPENING
end

function LineZero.view(rec: Record, t: number): View
	local live = LineZero.live(t)
	local solved = {}
	for k, at in rec.solved do
		solved[k] = at > 0
	end
	local out: View = { live = live, solved = solved, seen = rec.seen }
	if live >= 1 and rec.seed > 0 then
		local d = LineZero.dots(rec.seed)
		local letters, times = {}, {}
		for i = 1, LineZero.STATIONS do
			letters[i] = if rec.read[i] then d.letters[i] else ""
			times[i] = LineZero.clock(d.minutes[i])
		end
		out.letters, out.times = letters, times
	end
	if live >= 2 and rec.seed > 0 then
		out.luggage = LineZero.luggage(rec.seed)
	end
	if live >= 3 and rec.seed > 0 and rec.heard then
		out.tune = LineZero.tune(rec.seed)
	end
	if live >= 4 and rec.seed > 0 then
		out.boards = if solved[4] then #LineZero.BOARDS else rec.boards
		if not solved[4] then
			out.track = LineZero.track(rec.seed, rec.boards + 1)
		end
	end
	if rec.seed > 0 and LineZero.opened(t) then
		-- (Anyone can look round the ticket hall; what the four things point at takes having them.)
		local h = shared("StationThirteen").hall(rec.seed)
		out.hall = { digits = h.digits, wheels = h.wheels, points = if LineZero.solvedCount(rec) == #LineZero.CLUES then h.points else nil }
	end
	return out
end

-- The newest open clue still to solve, or nil.
function LineZero.current(view: View): number?
	for k = view.live, 1, -1 do
		if not view.solved[k] then
			return k
		end
	end
	return nil
end

-- ---------------------------------------------------------------------------------------------
-- Where things stand (world space). Worked out once, when first asked for.

export type Spot = { x: number, y: number, z: number, yaw: number }

LineZero.BOARD_REACH = 16 -- how near the board (or Nora) its prompt shows
LineZero.MAP_REACH = 10 -- and a station's map
LineZero.HATCH_REACH = 9
LineZero.PHONE_REACH = 12
LineZero.LEVER_REACH = 9

export type Places = { board: Spot, nora: Spot, maps: { Spot }, hatch: Spot, carriage: Spot, phones: { Spot }, signal: Spot, levers: Spot }
local places: Places? = nil
function LineZero.places(): Places
	if places then
		return places
	end
	local Metro = shared("Metro")
	local CaseBoard = shared("CaseBoard")
	local LostCarriage = shared("LostCarriage")
	local SignalBox = shared("SignalBox")
	local maps: { Spot } = {}
	local square: any = nil
	for i, st in Metro.stations() do
		-- The route map on the glass inside each station's way in (shared/StreetKit.subway), from the
		-- way in's middle: 1.7 further back, 6.4 to the left; it faces across the steps.
		local u, v = Metro.toCity(st.x, st.z)
		local x, z = Metro.toWorld(u + 1.7, v + 6.4)
		maps[i] = { x = x, y = Metro.Y + 7.9, z = z, yaw = Metro.YAW }
		if st.name == "Velora Square" then
			square = { u = u - 9.5, v = v + 146 }
		end
	end
	local function at(a: number, b: number, y: number): Spot
		local u, v = CaseBoard.at(a, b)
		local x, z = Metro.toWorld(square.u + u, square.v + v)
		return { x = x, y = Metro.Y + 0.8 + y, z = z, yaw = Metro.YAW + CaseBoard.TURN }
	end
	local phones: { Spot } = {}
	for i, p in LineZero.PHONES do
		local x, z = Metro.toWorld(p.u, p.v)
		local fx, fz = Metro.toWorld(p.u + p.fu, p.v + p.fv)
		phones[i] = { x = x, y = Metro.Y + 1, z = z, yaw = math.atan2(x - fx, z - fz) }
	end
	local b = SignalBox.site()
	local lu, lv = SignalBox.LEVERS.u, SignalBox.LEVERS.v
	local bc, bs = math.cos(b.yaw), math.sin(b.yaw)
	local c = LostCarriage.SITE
	local hu, hv = LostCarriage.HATCH.u, LostCarriage.HATCH.v
	local cs, sn = math.cos(c.yaw), math.sin(c.yaw)
	local got = {
		board = at(0, 0, 0),
		nora = at(CaseBoard.NORA.a, CaseBoard.NORA.b, 0),
		maps = maps,
		carriage = { x = c.x, y = c.y, z = c.z, yaw = c.yaw },
		phones = phones,
		signal = b,
		levers = { x = b.x + lu * bc + lv * bs, y = b.y + SignalBox.FLOOR, z = b.z - lu * bs + lv * bc, yaw = b.yaw },
		hatch = { x = c.x + hu * cs + hv * sn, y = c.y + LostCarriage.FLOOR, z = c.z - hu * sn + hv * cs, yaw = c.yaw },
	}
	places = got
	return got
end

return LineZero
