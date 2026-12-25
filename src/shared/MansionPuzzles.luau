--!strict
-- Grimsworth Manor's puzzles: their answers, clues and rules, in plain arithmetic (no Roblox calls)
-- so the server (server/Mansion), the screens (client/Mansion, client/Popups/Mansion) and the tests
-- all use the same rules. Where things are is shared/Mansion (the grounds) and shared/MansionRooms
-- (the rooms); the secret's steps are shared/SideQuests "manor".
--
-- Each puzzle done marks a saved key (server/SideQuests mark: "manor.<id>", each above 0 a flag of
-- its own name); the quest's steps need them, and each puzzle needs the one before it. What a player
-- is part way through (candles lit so far, books pulled, the organ's tune, the photo's board, the
-- seance's questions) is kept by the server while they're on it, and shown to their screen as the
-- player's "Mansion" attribute (encode/decode).

local P = {}

P.QUEST = "manor"
P.TITLE = "Master of Grimsworth"

-- The puzzles in the order they're met. ids are saved (as "manor.<id>"): never rename.
P.ORDER = { "lever", "key", "door", "clock", "books", "dinner", "seeds", "cellar", "organ", "photo", "attic", "seance" }
P.NAMES = {
	lever = "The graveyard's lever",
	key = "The crypt's candles",
	door = "The front door",
	clock = "The Foyer's clock",
	books = "The Library's shelf",
	dinner = "The Dining Hall's seats",
	seeds = "The Greenhouse's sundial",
	cellar = "The Wine Cellar's rack",
	organ = "The Music Room's organ",
	photo = "The Nursery's photo",
	attic = "The Attic's rafters",
	seance = "The Seance",
}
function P.key(id: string): string
	return `manor.{id}`
end
-- The puzzle before this one (nil for the first).
function P.before(id: string): string?
	local i = table.find(P.ORDER, id)
	if i and i > 1 then
		return P.ORDER[i - 1]
	end
	return nil
end
-- Whether a player's saved state has this puzzle done.
function P.done(st: { [string]: number }?, id: string): boolean
	return st ~= nil and (st[P.key(id)] or 0) > 0
end
-- Whether they can try it (the one before is done).
function P.ready(st: { [string]: number }?, id: string): boolean
	local b = P.before(id)
	return b == nil or P.done(st, b)
end
-- How many in a row are done (0..#ORDER): what they've reached.
function P.reached(st: { [string]: number }?): number
	local n = 0
	for _, id in P.ORDER do
		if not P.done(st, id) then
			break
		end
		n += 1
	end
	return n
end

-- ---- The crypt ----------------------------------------------------------------------------------

-- The candles by the coffins of the Raven, the Rose, the Key and the Moon (shared/Mansion CRESTS),
-- lit in the gate piers' order (shared/Mansion CRYPT_ORDER). A wrong one puts them all out.
-- lit: how many are lit so far; k: the coffin whose candle's lit next. Returns the new count and
-- "lit" | "out" | "done".
function P.lightCandle(order: { number }, lit: number, k: number): (number, string)
	if order[lit + 1] == k then
		lit += 1
		return lit, if lit >= #order then "done" else "lit"
	end
	return 0, "out"
end

-- ---- The front door -----------------------------------------------------------------------------

-- The door turns only at midnight (game/clock dayPhase, the Lantern Trail's window: about five
-- minutes of each twenty-minute day).
P.MID_FROM = 0.45
P.MID_TO = 0.7
function P.midnight(phase: number): boolean
	return phase >= P.MID_FROM and phase < P.MID_TO
end

-- ---- 1 The Foyer: the portraits and the grandfather clock ---------------------------------------

-- The family sat for their portraits together one winter evening; each painting shows the clock in
-- that person's room, and each clock was wrong in its own way (the brass plates say how). The hour
-- they sat is the answer.
P.CLOCK = { h = 9, m = 45 }
local PORTRAITS: { { id: string, name: string, shows: { number }?, plate: string } } = {
	{ id = "isadora", name = "LADY ISADORA", shows = { 9, 55 }, plate = "LADY ISADORA GRIMSWORTH\nKept her clock ten minutes fast, so as never to be late" },
	{ id = "edgar", name = "UNCLE EDGAR", shows = { 9, 30 }, plate = "EDGAR GRIMSWORTH\nNever once wound his clock: it lost a quarter of an hour" },
	{ id = "rose", name = "LITTLE ROSE", shows = { 3, 10 }, plate = "LITTLE ROSE\nHer clock stopped the winter she was taken from us" },
	{ id = "cornelius", name = "LORD CORNELIUS", shows = nil, plate = "LORD CORNELIUS GRIMSWORTH\nThe Great Grimsworth, master of illusion" },
}
P.PORTRAITS = PORTRAITS
P.CLOCK_PLAQUE = "The family sat for these portraits together, one winter evening in 1889.\nSet the clock to the hour they sat."
-- A clock face's time in five-minute steps: h 1..12, m 0..55.
function P.clockRight(h: number, m: number): boolean
	return h == P.CLOCK.h and m == P.CLOCK.m
end

-- ---- 2 The Library: five books in the poem's order ----------------------------------------------

P.POEM = {
	"First, the black birds that guard the cold.",
	"Then the trick he would never explain.",
	"A flower that bloomed in the snow,",
	"the book that keeps the time,",
	"and last, where every show must end.",
}
-- The shelves' books: the five the poem means (in its order), then the rest. ids are short.
P.BOOKS = {
	{ id = "b1", title = "Ravens of the North" },
	{ id = "b2", title = "The Vanishing Act" },
	{ id = "b3", title = "A Rose in Winter" },
	{ id = "b4", title = "Clocks and Keepers" },
	{ id = "b5", title = "The Final Curtain" },
	{ id = "d1", title = "Crows of the South" },
	{ id = "d2", title = "The Vanishing Coast" },
	{ id = "d3", title = "Rose Gardens of Summer" },
	{ id = "d4", title = "Keepers of the Lighthouse" },
	{ id = "d5", title = "The First Curtain" },
	{ id = "d6", title = "Winter Roads" },
	{ id = "d7", title = "A History of Magic" },
	{ id = "d8", title = "Birds of the Moor" },
	{ id = "d9", title = "The Card Sharp" },
	{ id = "d10", title = "Snowdrops and Frost" },
	{ id = "d11", title = "The Watchmaker's Apprentice" },
	{ id = "d12", title = "Stagecraft for Beginners" },
	{ id = "d13", title = "Owls of the Night" },
}
P.BOOK_ORDER = { "b1", "b2", "b3", "b4", "b5" }
function P.book(id: string): { id: string, title: string }?
	for _, b in P.BOOKS do
		if b.id == id then
			return b
		end
	end
	return nil
end
-- pulled: how many of the poem's are pulled so far; id: the book pulled now. Returns the new count
-- and "pulled" | "wrong" | "done".
function P.pullBook(pulled: number, id: string): (number, string)
	if P.BOOK_ORDER[pulled + 1] == id then
		pulled += 1
		return pulled, if pulled >= #P.BOOK_ORDER then "done" else "pulled"
	end
	return 0, "wrong"
end

-- ---- 3 The Dining Hall: six ghosts in their seats -----------------------------------------------

-- The table's seats: the head (the hearth end), two down the north side, the foot, two down the
-- south side.
P.SEATS = { "head", "n1", "n2", "foot", "s1", "s2" }
P.SEAT_NAMES = { head = "Head", n1 = "North 1", n2 = "North 2", foot = "Foot", s1 = "South 1", s2 = "South 2" }
P.GUESTS = { "isadora", "quill", "volta", "barrow", "pemberly", "edgar" }
P.GUEST_NAMES = {
	isadora = "Lady Isadora",
	quill = "Professor Quill",
	volta = "Madame Volta",
	barrow = "Captain Barrow",
	pemberly = "Duchess Pemberly",
	edgar = "Uncle Edgar",
}
P.GUEST_ICONS = { isadora = "👒", quill = "🎓", volta = "🔮", barrow = "⚓", pemberly = "👑", edgar = "🎩" }
-- The answer (seat -> guest). Reasoning: Isadora at the head; the seats beside the head are n1 and
-- s1: the Professor and the Duchess; Barrow as far from her as he can be: the foot; Volta, the
-- medium, on the north side: n2 (n1 is taken); the Duchess won't sit on Volta's side: s1, so the
-- Professor's n1; Edgar's left with s2.
P.DINNER = { head = "isadora", n1 = "quill", n2 = "volta", foot = "barrow", s1 = "pemberly", s2 = "edgar" }
-- The place cards' clues (one card by each seat, the host's letter on the mantel).
P.DINNER_CLUES = {
	"Lady Isadora always takes the head of the table.",
	"Nobody sits beside the head but the Professor and the Duchess.",
	"Captain Barrow and Lady Isadora are not speaking: seat them as far apart as can be.",
	"Madame Volta sits on the north side, nearer the windows and the moon.",
	"The Duchess will not sit on the same side as the medium.",
	"Uncle Edgar will take whatever chair is left.",
}
-- Which seats are beside which (round the table), and the far end from each.
P.BESIDE = { head = { "n1", "s1" }, n1 = { "head", "n2" }, n2 = { "n1", "foot" }, foot = { "n2", "s2" }, s1 = { "head", "s2" }, s2 = { "s1", "foot" } }
-- A seating (seat -> guest id) checked: true when every seat has its guest.
function P.dinnerRight(seating: { [string]: string }): boolean
	for _, seat in P.SEATS do
		if seating[seat] ~= P.DINNER[seat] then
			return false
		end
	end
	return true
end
-- Whether a seating keeps every clue (the tests check the answer is the only one that does).
function P.dinnerKeeps(seating: { [string]: string }): boolean
	local at: { [string]: string } = {}
	for seat, g in seating do
		if at[g] then
			return false
		end
		at[g] = seat
	end
	for _, g in P.GUESTS do
		if not at[g] then
			return false
		end
	end
	if at.isadora ~= "head" then
		return false
	end
	local beside = P.BESIDE.head
	for _, seat in beside do
		local g = seating[seat]
		if g ~= "quill" and g ~= "pemberly" then
			return false
		end
	end
	if at.barrow ~= "foot" then
		return false
	end
	if string.sub(at.volta, 1, 1) ~= "n" then
		return false
	end
	if string.sub(at.pemberly, 1, 1) == string.sub(at.volta, 1, 1) then
		return false
	end
	return true
end

-- ---- 4 The Greenhouse: four seeds and the sundial -----------------------------------------------

P.SEEDS = { "red", "blue", "gold", "white" }
P.SEED_NAMES = { red = "Red seed", blue = "Blue seed", gold = "Gold seed", white = "White seed" }
P.SEED_COLOURS = { red = "#c8323c", blue = "#3f6fd8", gold = "#e0b23a", white = "#f2efe6" }
P.DIRS = { "north", "east", "south", "west" }
-- The gardener's note: red greets the sunrise (east), blue looks to the pole star (north), gold
-- follows the noon sun (south), white waits for the sunset (west).
P.SUNDIAL = { east = "red", north = "blue", south = "gold", west = "white" }
P.GARDEN_NOTE = "Red greets the sunrise.\nBlue looks to the pole star.\nGold follows the noon sun.\nWhite waits for the sunset."
function P.seedKey(colour: string): string
	return `manor.seed.{colour}`
end
function P.sundialRight(planting: { [string]: string }): boolean
	for _, d in P.DIRS do
		if planting[d] ~= P.SUNDIAL[d] then
			return false
		end
	end
	return true
end
-- The snapping plants lunge in a rhythm off the server's clock (each its own phase): open for
-- SNAP_OPEN seconds, then a lunge for SNAP_BITE seconds. Walk past while they're shut.
P.SNAP_CYCLE = 3.2
P.SNAP_BITE = 1.0
function P.snapping(k: number, t: number): boolean
	local phase = (t + k * 0.83) % P.SNAP_CYCLE
	return phase >= P.SNAP_CYCLE - P.SNAP_BITE
end

-- ---- 5 The Wine Cellar: three vintages ----------------------------------------------------------

P.BOTTLES = {
	{ id = "w1", label = "GRIMSWORTH RED\n1884", year = 1884 },
	{ id = "w2", label = "GRIMSWORTH WHITE\n1871", year = 1871 },
	{ id = "w3", label = "OLD RUBY PORT\n1889", year = 1889 },
}
P.RACK_NOTE = "Three bottles hide in the dark.\nOldest first: the last figure of each year."
P.CODE = "149"
function P.codeRight(code: string): boolean
	return code == P.CODE
end

-- ---- 6 The Music Room: the music box's tune on the organ ----------------------------------------

-- The music box's eight symbols, and the organ keys they mean (the four torn pieces of the sheet
-- music about the room each give two).
P.SYMBOLS = { "moon", "raven", "rose", "key", "star", "skull", "candle", "eye" }
-- (Emoji every Roblox client draws: no newer joined ones like the black bird.)
P.SYMBOL_ICONS = { moon = "🌙", raven = "🐦", rose = "🌹", key = "🔑", star = "⭐", skull = "💀", candle = "🕯️", eye = "👀" }
P.NOTES = { "C", "D", "E", "F", "G", "A", "B", "C2" }
P.NOTE_NAMES = { C = "C", D = "D", E = "E", F = "F", G = "G", A = "A", B = "B", C2 = "High C" }
P.SHEET = { moon = "E", raven = "C", rose = "A", key = "G", star = "C2", skull = "D", candle = "B", eye = "F" }
P.SHEET_PIECES = { { "moon", "raven" }, { "rose", "key" }, { "star", "skull" }, { "candle", "eye" } }
P.TUNE_LEN = 6
-- A new tune: TUNE_LEN symbols (never the same twice running), from rnd() in [0, 1).
function P.newTune(rnd: () -> number): { string }
	local out = {}
	local last = ""
	while #out < P.TUNE_LEN do
		local s = P.SYMBOLS[math.floor(rnd() * #P.SYMBOLS) + 1] or P.SYMBOLS[1]
		if s ~= last then
			table.insert(out, s)
			last = s
		end
	end
	return out
end
-- The keys played (note names) against the tune.
function P.tuneRight(tune: { string }, keys: { string }): boolean
	if #keys ~= #tune then
		return false
	end
	for i, s in tune do
		if P.SHEET[s] ~= keys[i] then
			return false
		end
	end
	return true
end

-- ---- 7 The Nursery: the torn photograph ---------------------------------------------------------

-- A 3 by 3 sliding board: tile numbers 1..8 and 0 for the gap, read row by row; solved is 1..8 then
-- the gap. The toys shuffle it a little when the lights flicker (a few slides: always solvable).
P.SOLVED = { 1, 2, 3, 4, 5, 6, 7, 8, 0 }
P.FLICKER = 22 -- seconds between flickers while the board's open
local function gapAt(b: { number }): number
	return table.find(b, 0) or 9
end
-- The tiles that can slide into the gap.
function P.slidable(b: { number }): { number }
	local g = gapAt(b)
	local r, c = (g - 1) // 3, (g - 1) % 3
	local out = {}
	if r > 0 then
		table.insert(out, g - 3)
	end
	if r < 2 then
		table.insert(out, g + 3)
	end
	if c > 0 then
		table.insert(out, g - 1)
	end
	if c < 2 then
		table.insert(out, g + 1)
	end
	return out
end
-- Slides the tile at index i into the gap; false if it can't.
function P.slide(b: { number }, i: number): boolean
	if not table.find(P.slidable(b), i) then
		return false
	end
	local g = gapAt(b)
	b[g], b[i] = b[i], 0
	return true
end
-- n random slides (never straight back).
function P.shuffle(b: { number }, n: number, rnd: () -> number)
	local last = 0
	for _ = 1, n do
		local g = gapAt(b)
		local can = {}
		for _, i in P.slidable(b) do
			if i ~= last then
				table.insert(can, i)
			end
		end
		local i = can[math.floor(rnd() * #can) + 1] or can[1]
		P.slide(b, i)
		last = g
	end
end
function P.solved(b: { number }): boolean
	for i, v in P.SOLVED do
		if b[i] ~= v then
			return false
		end
	end
	return true
end
function P.newBoard(rnd: () -> number): { number }
	local b = table.clone(P.SOLVED)
	repeat
		P.shuffle(b, 40, rnd)
	until not P.solved(b)
	return b
end

-- ---- 8 The Attic: nothing to answer (the rafters, client/Mansion) -------------------------------

-- ---- 9 The Seance: three of the Lord's questions ------------------------------------------------

-- The answers are in the thirteen pages of his diary about the house (shared/MansionRooms DIARY).
P.QUESTIONS = {
	{ id = "q1", ask = "WHAT WAS MY DAUGHTER'S NAME?", answer = "ROSE" },
	{ id = "q2", ask = "WHICH BIRD GUARDS MY FAMILY'S CREST?", answer = "RAVEN" },
	{ id = "q3", ask = "WHO WAS MY WIFE?", answer = "ISADORA" },
	{ id = "q4", ask = "WHICH BROTHER DID I NEVER FORGIVE?", answer = "EDGAR" },
	{ id = "q5", ask = "WHAT HID MY LAST TRICK?", answer = "CABINET" },
	{ id = "q6", ask = "WHAT DID I NAME MY CAR?", answer = "PHANTASM" },
	{ id = "q7", ask = "IN WHAT YEAR DID I VANISH?", answer = "1891" },
	{ id = "q8", ask = "WHO KEEPS MY GATES?", answer = "MORTIMER" },
}
P.ASKED = 3
P.SEANCE_WAIT = 8 -- seconds after a wrong answer before the board answers again
function P.question(id: string): { id: string, ask: string, answer: string }?
	for _, q in P.QUESTIONS do
		if q.id == id then
			return q
		end
	end
	return nil
end
-- Three different questions, from rnd() in [0, 1).
function P.drawQuestions(rnd: () -> number): { string }
	local pool = {}
	for _, q in P.QUESTIONS do
		table.insert(pool, q.id)
	end
	local out = {}
	for _ = 1, P.ASKED do
		local i = math.floor(rnd() * #pool) + 1
		table.insert(out, table.remove(pool, i) :: string)
	end
	return out
end
-- What's typed on the talking board, tidied (letters and digits only, upper case).
function P.tidy(text: string): string
	return string.upper((string.gsub(text, "[^%w]", "")))
end
function P.answerRight(id: string, text: string): boolean
	local q = P.question(id)
	return q ~= nil and P.tidy(text) == q.answer
end

-- ---- What a player's part way through -----------------------------------------------------------

export type Progress = {
	candles: number, -- crypt candles lit, in order
	books: number, -- the poem's books pulled, in order
	tune: { string }, -- the music box's tune now
	board: { number }, -- the photo's board now
	asked: { string }, -- the seance's questions
	answered: number, -- how many of them answered
}
function P.fresh(): Progress
	return { candles = 0, books = 0, tune = {}, board = table.clone(P.SOLVED), asked = {}, answered = 0 }
end
function P.encode(p: Progress): string
	local board = {}
	for _, v in p.board do
		table.insert(board, tostring(v))
	end
	return `c={p.candles};b={p.books};t={table.concat(p.tune, ",")};p={table.concat(board, "")};q={table.concat(p.asked, ",")};a={p.answered}`
end
function P.decode(text: string?): Progress
	local p = P.fresh()
	local t = text or ""
	p.candles = tonumber(string.match(t, "c=(%d+)") or "") or 0
	p.books = tonumber(string.match(t, "b=(%d+)") or "") or 0
	for s in string.gmatch(string.match(t, "t=([%a,]*)") or "", "%a+") do
		if P.SHEET[s] then
			table.insert(p.tune, s)
		end
	end
	local board = string.match(t, "p=(%d%d%d%d%d%d%d%d%d)")
	if board then
		local b = {}
		for i = 1, 9 do
			table.insert(b, tonumber(string.sub(board, i, i)) or 0)
		end
		p.board = b
	end
	for id in string.gmatch(string.match(t, "q=([%w,]*)") or "", "%w+") do
		if P.question(id) then
			table.insert(p.asked, id)
		end
	end
	p.answered = tonumber(string.match(t, "a=(%d+)") or "") or 0
	return p
end

-- The player's "Mansion" attribute (server/Mansion encode): how many puzzles in a row are done,
-- their Progress, the seeds in hand and planted. "r=3;c=0;b=0;t=;p=123456780;q=;a=0;s=red;d=east:red"
function P.decodeAttr(text: string?): any
	local t = text or ""
	local out: any = P.decode(t)
	out.reached = tonumber(string.match(t, "^r=(%d+)") or "") or 0
	out.seeds = {}
	for c in string.gmatch(string.match(t, ";s=([%a,]*)") or "", "%a+") do
		if P.SEED_COLOURS[c] then
			out.seeds[c] = true
		end
	end
	out.planted = {}
	for d, c in string.gmatch(string.match(t, ";d=([%a:,]*)") or "", "(%a+):(%a+)") do
		if P.SUNDIAL[d] and P.SEED_COLOURS[c] then
			out.planted[d] = c
		end
	end
	return out
end

return P
