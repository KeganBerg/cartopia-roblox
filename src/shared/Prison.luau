--!strict
-- Blackgull Prison's rules (Kegan's approved plan, 2026-12-27): six challenges on the trail of inmate
-- 313, Ferris Vane, each giving up a part of the car Vane built in secret, then the hidden garage and
-- the Dark Drive. This is what's saved and how each puzzle works (plain arithmetic, for server/Prison,
-- client/Prison and the tests); where things stand is shared/PrisonPlaces and PrisonRooms, the island
-- itself shared/Blackgull.
--
--   1. The Yard            two lamps sweep the yard; turn the third onto the sensor over the main door.
--   2. Cell Block C        three record cards say which of 54 cells was Vane's; four levers each move
--                          several walkway gates.
--   3. Cell 313            knocks in pairs, row then column on the scratched letters, spell a word.
--   4. Between the Walls   climb; dig only while the foghorn sounds.
--   5. The Plate Shop      four presses, in the order that makes the panel on the sketch.
--   6. Lockdown            set four gates' timers to your own run, then run it.
--
-- Every player's puzzles are their own (from their user id), so a video can't give them away.
-- Finishing a challenge is saved at once.

local Prison = {}

Prison.QUEST = "blackgull"
Prison.TITLE = "Escape Artist"

export type Stage = { id: string, name: string, sub: string, part: string, partName: string, hint: string }
-- (ids are saved: never rename.)
Prison.STAGES = {
	{ id = "yard", name = "The Yard", sub = "Challenge 1 of 6", part = "headlights", partName = "Headlights", hint = "Stay out of the moving lights. Climb to the third lamp and shine it on the red sensor over the main door." },
	{ id = "block", name = "Cell Block C", sub = "Challenge 2 of 6", part = "grille", partName = "Grille", hint = "Find three record cards to learn which cell was Vane's. The levers open the gates on the way." },
	{ id = "cell", name = "Cell 313", sub = "Challenge 3 of 6", part = "seats", partName = "Seats", hint = "Count the knocks. The first number is the row, the second is the letter in it." },
	{ id = "walls", name = "Between the Walls", sub = "Challenge 4 of 6", part = "exhaust", partName = "Exhaust", hint = "Climb Vane's route. Only dig while the foghorn sounds." },
	{ id = "plates", name = "The Plate Shop", sub = "Challenge 5 of 6", part = "panels", partName = "Body panels", hint = "Put the four presses in the right order to make the shape on the sketch." },
	{ id = "lockdown", name = "Lockdown", sub = "Challenge 6 of 6", part = "engine", partName = "Engine", hint = "Practice the run, set each gate's timer to your own times, then pull the lever." },
} :: { Stage }
Prison.INDEX = {} :: { [string]: number }
for i, s in Prison.STAGES do
	Prison.INDEX[s.id] = i
end
-- (After them: the garage, where the six parts go on, and the drive out.)
Prison.GARAGE = { id = "garage", name = "Vane's Garage", sub = "Six parts, one car" }
Prison.DRIVE = { id = "drive", name = "The Dark Drive", sub = "Lights off" }

-- The saved keys, kept with the side quests (a flag each).
function Prison.key(id: string): string
	return `gull.{id}`
end
Prison.TIP_KEY = "gull.tip" -- they've read the map in the toolbox on Mango Key (shared/PrisonClue)
Prison.GATE_KEY = "gull.gate" -- the chain's off the tunnel gate
Prison.CAR_KEY = "gull.car" -- all six parts bolted on
Prison.OUT_KEY = "gull.out" -- through the last gate

-- Numbers of a player's own: the same every time for the same player and salt, each a call away.
function Prison.rng(userId: number, salt: number): (number) -> number
	local s = (math.abs(math.floor(userId)) % 2147483647 * 48271 + salt * 40692 + 31313) % 2147483647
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
local rng = Prison.rng

local function shuffled(r: (number) -> number, n: number): { number }
	local out = {}
	for i = 1, n do
		out[i] = i
	end
	for i = n, 2, -1 do
		local j = r(i)
		out[i], out[j] = out[j], out[i]
	end
	return out
end

-- ---- What's done --------------------------------------------------------------------------------------

export type State = { tip: boolean, gate: boolean, done: number, car: boolean, out: boolean }

-- From what's saved with their side quests: the challenges are done in order.
function Prison.fromState(saved: { [string]: any }?): State
	local q = saved or {}
	local function has(k: string): boolean
		return (q[k] or 0) > 0
	end
	local n = 0
	for i, s in Prison.STAGES do
		if has(Prison.key(s.id)) then
			n = i
		else
			break
		end
	end
	return { tip = has(Prison.TIP_KEY), gate = has(Prison.GATE_KEY), done = n, car = has(Prison.CAR_KEY), out = has(Prison.OUT_KEY) }
end
function Prison.encode(s: State): string
	return `{if s.gate then 1 else 0},{s.done},{if s.car then 1 else 0},{if s.out then 1 else 0},{if s.tip then 1 else 0}`
end
function Prison.decode(text: string?): State
	local p = string.split(text or "", ",")
	return { tip = p[5] == "1", gate = p[1] == "1", done = math.clamp(tonumber(p[2]) or 0, 0, #Prison.STAGES), car = p[3] == "1", out = p[4] == "1" }
end

-- ---- The foghorn --------------------------------------------------------------------------------------

-- It sounds for HORN.sound seconds every HORN.every; the lamps flicker HORN.warn before.
Prison.HORN = { every = 22, sound = 6.5, warn = 2 }
-- At time t (the server's clock): sounding, about to (lamps flicker), and how long until that changes.
function Prison.horn(t: number): (boolean, boolean, number)
	local H = Prison.HORN
	local at = t % H.every
	if at < H.sound then
		return true, false, H.sound - at
	end
	local left = H.every - at
	return false, left <= H.warn, left
end

-- ---- 1. The Yard --------------------------------------------------------------------------------------

-- Each sweeping lamp's pool of light goes round a loop of points in the yard (the island's own frame),
-- slowing at each one: { u, v, seconds to the next }.
Prison.LAMPS = {
	{ tower = 1, r = 13, loop = { { -30, 188, 3.4 }, { -112, 176, 2 }, { -74, 170, 1.8 }, { -140, 128, 2.6 }, { -176, 78, 3 }, { -96, 84, 3 }, { -60, 140, 2.6 } } },
	{ tower = 2, r = 13, loop = { { 26, 176, 3 }, { -18, 142, 2.4 }, { 20, 98, 2.6 }, { 20, 56, 3 }, { 84, 70, 3 }, { 150, 122, 3 }, { 78, 160, 3 } } },
	-- (And the back two, over the sea and the shore: only to look at.)
	{ tower = 3, r = 17, loop = { { -330, -230, 6 }, { -190, -300, 6 }, { -60, -330, 7 }, { -180, -262, 6 } } },
	{ tower = 4, r = 17, loop = { { 330, -230, 7 }, { 190, -320, 6 }, { 60, -300, 6 }, { 250, -250, 6 } } },
} :: { { tower: number, r: number, loop: { { number } } } }
-- Where lamp k's pool is at time t: u, v.
function Prison.lampAt(k: number, t: number): (number, number)
	local loop = Prison.LAMPS[k].loop
	local all = 0
	for _, p in loop do
		all += p[3]
	end
	local at = t % all
	for i, p in loop do
		if at < p[3] then
			local q = loop[i % #loop + 1]
			local e = at / p[3]
			e = e * e * (3 - 2 * e)
			return p[1] + (q[1] - p[1]) * e, p[2] + (q[2] - p[2]) * e
		end
		at -= p[3]
	end
	return loop[1][1], loop[1][2]
end
-- Places in the yard the light can't reach: behind crates, benches, the cart, the platform's legs.
-- { u, v, how far round it }.
Prison.COVER = {
	{ -4, 164, 8 }, { -26, 118, 9 }, { -100, 147, 7 }, { -92, 98, 7 }, { -120, 98, 7 }, { -120, 202, 7 }, { -70, 86, 8 }, { -150, 168, 7 }, { 18, 78, 9 }, { 44, 168, 9 }, { 176, 68, 8 }, { 183, 108, 6 }, { 183, 132, 6 },
} :: { { number } }
-- Whether someone standing at (u, v) is hidden.
function Prison.hidden(u: number, v: number): boolean
	for _, c in Prison.COVER do
		if (u - c[1]) ^ 2 + (v - c[2]) ^ 2 < c[3] * c[3] then
			return true
		end
	end
	return false
end
-- The lamp (1 or 2) whose light is on someone standing at (u, v), if one is.
function Prison.spotted(u: number, v: number, t: number): number?
	if Prison.hidden(u, v) then
		return nil
	end
	for k = 1, 2 do
		local a, b = Prison.lampAt(k, t)
		local r = Prison.LAMPS[k].r - 2.5 -- (its soft edge forgives)
		if (u - a) ^ 2 + (v - b) ^ 2 < r * r then
			return k
		end
	end
	return nil
end
-- The third lamp's platform: whether a sweeping lamp's light is over it at time t, or will be within
-- `ahead` seconds. (Whoever's got hold of the lamp then is seen; let go, and the rail hides them.)
Prison.DECK = { u = -68, v = 176, r = 15 }
function Prison.deckLit(t: number, ahead: number?): boolean
	local D = Prison.DECK
	for k = 1, 2 do
		for q = 0, ahead or 0, 0.25 do
			local u, v = Prison.lampAt(k, t + q)
			if (u - D.u) ^ 2 + (v - D.v) ^ 2 < D.r * D.r then
				return true
			end
		end
	end
	return false
end
-- Held on the sensor this long opens the main door; how near the beam's middle has to pass (studs).
Prison.AIM = { hold = 3, near = 4.6, fade = 0.35 }

-- ---- 2. Cell Block C ----------------------------------------------------------------------------------

-- Three floors, a row of nine cells along each side (side 1 the north, 2 the south): cells 1 to 54,
-- floor by floor, north side first, west to east. Each cell in a row has a different keepsake.
Prison.ROW = 9
Prison.THINGS = { "birdcage", "guitar", "globe", "cactus", "radio", "boxing gloves", "telescope", "easel", "goldfish bowl" }
function Prison.cellNo(floor: number, side: number, k: number): number
	return (floor - 1) * 18 + (side - 1) * 9 + k
end
function Prison.cellOf(n: number): (number, number, number)
	local i = n - 1
	return math.floor(i / 18) + 1, math.floor(i % 18 / 9) + 1, i % 9 + 1
end

-- The walkways as a map. On floors 2 and 3 each side is three stretches (cells 1-3, 4-6, 7-9), a gate
-- between each two; a gated bridge crosses between the sides' middle stretches; the stairs at the
-- west end reach every first stretch, the stairs at the east end every last one of the north side.
export type Gate = { a: number, b: number, floor: number, side: number, at: number } -- at: 1, 2 along its side; 3 the bridge
local function node(floor: number, side: number, part: number): number
	return (floor - 2) * 6 + (side - 1) * 3 + part
end
Prison.node = node
Prison.GATES = {} :: { Gate }
for floor = 2, 3 do
	for side = 1, 2 do
		for at = 1, 2 do
			table.insert(Prison.GATES, { a = node(floor, side, at), b = node(floor, side, at + 1), floor = floor, side = side, at = at })
		end
	end
	table.insert(Prison.GATES, { a = node(floor, 1, 2), b = node(floor, 2, 2), floor = floor, side = 0, at = 3 })
end
local STAIRS = { { node(2, 1, 3), node(3, 1, 3) } }
local STARTS = { node(2, 1, 1), node(2, 2, 1), node(3, 1, 1), node(3, 2, 1) }
Prison.LEVERS = 4

export type Block = {
	cell: number, -- Vane's
	floor: number,
	side: number,
	k: number,
	things: { [number]: { number } }, -- by row (floor * 2 + side - 2): the keepsake (THINGS) in each cell
	levers: { { number } }, -- the gates each lever moves
	start: { boolean }, -- open at first, by gate
}
-- Which gates stand open with the levers as they are.
function Prison.gates(b: Block, levers: { boolean }): { boolean }
	local open = table.clone(b.start)
	for i, on in levers do
		if on then
			for _, g in b.levers[i] do
				open[g] = not open[g]
			end
		end
	end
	return open
end
-- Whether the walkway outside cell n can be reached from the ground.
function Prison.reaches(open: { boolean }, n: number): boolean
	local floor, side, k = Prison.cellOf(n)
	if floor == 1 then
		return true
	end
	local want = node(floor, side, math.ceil(k / 3))
	local seen: { [number]: boolean } = {}
	local queue = table.clone(STARTS)
	for _, s in queue do
		seen[s] = true
	end
	while #queue > 0 do
		local at = table.remove(queue) :: number
		if at == want then
			return true
		end
		local function to(m: number)
			if not seen[m] then
				seen[m] = true
				table.insert(queue, m)
			end
		end
		for i, g in Prison.GATES do
			if open[i] then
				if g.a == at then
					to(g.b)
				elseif g.b == at then
					to(g.a)
				end
			end
		end
		for _, s in STAIRS do
			if s[1] == at then
				to(s[2])
			elseif s[2] == at then
				to(s[1])
			end
		end
	end
	return false
end
function Prison.combo(i: number): { boolean }
	local out = {}
	for k = 1, Prison.LEVERS do
		out[k] = math.floor(i / 2 ^ (k - 1)) % 2 == 1
	end
	return out
end
local blocks: { [number]: Block } = {}
function Prison.block(userId: number): Block
	local kept = blocks[userId]
	if kept then
		return kept
	end
	local r = rng(userId, 200)
	-- (Upstairs, past the first gate, and never at a row's end: somebody lived either side.)
	local floor, side, k = 1 + r(2), r(2), 3 + r(5)
	local cell = Prison.cellNo(floor, side, k)
	local things = {}
	for row = 1, 6 do
		things[row] = shuffled(r, Prison.ROW)
	end
	local best: Block? = nil
	for _ = 1, 4000 do
		local levers = {}
		for i = 1, Prison.LEVERS do
			local order = shuffled(r, #Prison.GATES)
			local mine = { order[1], order[2], order[3] }
			table.sort(mine)
			levers[i] = mine
		end
		local start = {}
		for i = 1, #Prison.GATES do
			start[i] = r(3) == 1
		end
		local b: Block = { cell = cell, floor = floor, side = side, k = k, things = things, levers = levers, start = start }
		-- Two or three ways to set the levers get there, none with fewer than two pulled.
		local ways, few = 0, false
		for i = 0, 2 ^ Prison.LEVERS - 1 do
			local on = Prison.combo(i)
			if Prison.reaches(Prison.gates(b, on), cell) then
				ways += 1
				local n = 0
				for _, q in on do
					n += if q then 1 else 0
				end
				few = few or n < 2
			end
		end
		if ways >= 1 and ways <= 4 and not few then
			best = b
			break
		end
	end
	local b = best :: Block
	blocks[userId] = b
	return b
end
-- The three record cards, in the order they're numbered.
function Prison.cards(userId: number): { { title: string, text: string } }
	local b = Prison.block(userId)
	local row = b.things[b.floor * 2 + b.side - 2]
	return {
		{ title = "Floor", text = if b.floor == 2 then "Inmate 313 sleeps on the middle floor." else "Inmate 313 sleeps on the top floor." },
		{ title = "Side", text = if b.side == 1 then "313's window looks north, to the foghorn." else "313's window looks south, to the yard." },
		{ title = "Neighbors", text = `Inmate 313 sleeps between the {Prison.THINGS[row[b.k - 1]]} and the {Prison.THINGS[row[b.k + 1]]}.` },
	}
end

-- ---- 3. Cell 313 --------------------------------------------------------------------------------------

-- The letters scratched on the wall: five rows of five, no K (C does for it, as prisoners really did).
Prison.GRID = { "ABCDE", "FGHIJ", "LMNOP", "QRSTU", "VWXYZ" }
Prison.WORDS = { "SPOON", "TIDAL", "NIGHT", "GULLS", "ESCAPE", "TUNNEL", "SHOVEL", "WHISTLE", "COAST", "STORM", "MOTOR", "WHEEL", "ENGINE", "PISTON", "LANTERN", "SILVER", "GHOST", "HARBOR", "ANCHOR", "FREEDOM", "BONNET", "TURBO", "MIDNIGHT", "CANTEEN" }
function Prison.word(userId: number): string
	-- (Four to six letters: short enough to keep in your head on a phone.)
	local short = {}
	for _, w in Prison.WORDS do
		if #w <= 6 then
			table.insert(short, w)
		end
	end
	return short[rng(userId, 300)(#short)]
end
function Prison.pair(letter: string): (number, number)
	for row, line in Prison.GRID do
		local col = string.find(line, letter, 1, true)
		if col then
			return row, col
		end
	end
	return 0, 0
end
-- The knocks of a word, one after another, on its `round`th time through (from 0): { at, letter,
-- first number or second }, and how long the whole of it takes. Each time it's a little quicker.
Prison.KNOCK = { gap = 0.5, between = 1.1, letter = 1.9, quicker = 0.88, least = 0.55, rest = 3 }
function Prison.knocks(word: string, round: number): ({ { at: number, letter: number, part: number } }, number)
	local K = Prison.KNOCK
	local speed = math.max(K.least, K.quicker ^ round)
	local out, t = {}, 0.6
	for i = 1, #word do
		local row, col = Prison.pair(string.sub(word, i, i))
		for part, n in { row, col } do
			for _ = 1, n do
				table.insert(out, { at = t, letter = i, part = part })
				t += K.gap * speed
			end
			t += (if part == 1 then K.between else K.letter) * speed - K.gap * speed
		end
	end
	return out, t + K.rest
end

-- ---- 4. Between the Walls -----------------------------------------------------------------------------

Prison.DIGS = 3 -- blocked places on the way up
Prison.DIG = { swings = 4, each = 0.9 } -- swings of the spoon to clear one, and seconds each takes
-- Whether a swing at time t is heard.
function Prison.heard(t: number): boolean
	local sounding, _, left = Prison.horn(t)
	-- (The last echo covers a swing begun in time.)
	return not (sounding or left > Prison.HORN.every - Prison.HORN.sound - 0.4)
end

-- ---- 5. The Plate Shop --------------------------------------------------------------------------------

-- A sheet is a grid of cells: 0 gone, 1 flat, 2 folded double, 3 stamped. Each press does one thing to
-- it, to the sheet as it comes: so the order matters.
Prison.PRESSES = {
	{ id = "bend", name = "BEND", colour = "#e0a23a", says = "Folds the right edge over" },
	{ id = "turn", name = "TURN", colour = "#3f8fd0", says = "Turns it a quarter right" },
	{ id = "cut", name = "CUT", colour = "#d2504a", says = "Cuts the top right corner off" },
	{ id = "press", name = "STAMP", colour = "#58ad64", says = "Stamps the bottom left" },
}
export type Sheet = { { number } } -- rows of cells, top first
Prison.PANELS = { { name = "Door", w = 4, h = 3 }, { name = "Hood", w = 3, h = 4 }, { name = "Roof", w = 4, h = 4 } }
function Prison.sheet(panel: number): Sheet
	local P = Prison.PANELS[panel]
	local out = {}
	for i = 1, P.h do
		out[i] = table.create(P.w, 1)
	end
	return out
end
function Prison.work(s: Sheet, press: string): Sheet
	local h, w = #s, #s[1]
	local out: Sheet = {}
	if press == "turn" then
		for i = 1, w do
			out[i] = {}
			for j = 1, h do
				out[i][j] = s[h + 1 - j][i]
			end
		end
		return out
	end
	for i = 1, h do
		out[i] = table.clone(s[i])
	end
	if press == "bend" then
		for i = 1, h do
			local over = out[i][w]
			out[i][w] = nil
			if over > 0 then
				-- (Folded onto its neighbour: double there, whatever was there before.)
				out[i][w - 1] = 2
			end
		end
	elseif press == "cut" then
		out[1][w] = 0
	elseif press == "press" and out[h][1] > 0 then
		out[h][1] = 3
	end
	return out
end
function Prison.pressed(panel: number, order: { number }): Sheet
	local s = Prison.sheet(panel)
	for _, k in order do
		s = Prison.work(s, Prison.PRESSES[k].id)
	end
	return s
end
function Prison.sameSheet(a: Sheet, b: Sheet): boolean
	if #a ~= #b or #a[1] ~= #b[1] then
		return false
	end
	for i, row in a do
		for j, c in row do
			if b[i][j] ~= c then
				return false
			end
		end
	end
	return true
end
-- The order that makes a player's sketch for a panel (others may make the same shape: they count too).
-- Never the presses as they stand on the line.
function Prison.order(userId: number, panel: number): { number }
	local r = rng(userId, 500 + panel)
	local plain = Prison.pressed(panel, { 1, 2, 3, 4 })
	while true do
		local o = shuffled(r, 4)
		if not Prison.sameSheet(Prison.pressed(panel, o), plain) then
			return o
		end
	end
end
function Prison.sketch(userId: number, panel: number): Sheet
	return Prison.pressed(panel, Prison.order(userId, panel))
end

-- ---- 6. Lockdown ---------------------------------------------------------------------------------------

-- Four gates down a corridor. Each opens at its dial's time after the lever's pulled, for WINDOW
-- seconds. The stretches between them are a different length, and differently blocked, for each player.
Prison.LOCK = { gates = 4, window = 2.6, step = 0.5, most = 40, least = 1 }
Prison.LOCK_CELL = 16 -- studs along the corridor to a step of a stretch
-- Each stretch's rows of barriers: how many steps it is (3 to 5), and on each which side's open (-1, 1).
function Prison.lockdown(userId: number): { { number } }
	local r = rng(userId, 600)
	local out = {}
	for i = 1, Prison.LOCK.gates do
		local rows = {}
		local n = 2 + r(3)
		local side = if r(2) == 1 then -1 else 1
		for k = 1, n do
			-- (Mostly from side to side; now and then straight on.)
			if k > 1 and r(4) > 1 then
				side = -side
			end
			rows[k] = side
		end
		out[i] = rows
	end
	return out
end
function Prison.lockLength(userId: number): number
	local n = 0
	for _, s in Prison.lockdown(userId) do
		n += #s
	end
	return n * Prison.LOCK_CELL
end
-- What a dial's turned to, kept to its steps and limits.
function Prison.dial(at: number): number
	local L = Prison.LOCK
	return math.clamp(math.floor(at / L.step + 0.5) * L.step, L.least, L.most)
end
-- How long you may stand waiting at a shut gate before the alarm hears you: so a dial set far too late
-- is no use, nor one set too early.
Prison.LOCK_WAIT = 4
-- The dials as the server's told them ("6.5|13|21.5|28"), or nil if they aren't four rising times.
function Prison.dials(text: string): { number }?
	local out = {}
	for q in string.gmatch(text, "[^|]+") do
		local n = tonumber(q)
		if not n or n ~= Prison.dial(n) or (out[#out] and n <= out[#out]) then
			return nil
		end
		table.insert(out, n)
	end
	return if #out == Prison.LOCK.gates then out else nil
end
-- The least a run to gate i could take a player, going as fast as anyone can (studs a second).
Prison.LOCK_FAST = 48
-- Whether gate i, its dial at `at` seconds, stands open `t` seconds after the lever.
function Prison.lockOpen(at: number, t: number): boolean
	return t >= at and t < at + Prison.LOCK.window
end

return Prison
