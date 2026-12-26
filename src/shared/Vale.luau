--!strict
-- The Comet Vault, Hollowmere Lodge's secret (step 6 of Kegan's approved Snowcrest Peaks plan,
-- 2026-12-26). In 1931 Augustin Vale, who owned the lodge, won the Alpine Cup in his silver racer,
-- the Silver Comet. That winter the Frostfall Expedition left from his lodge and never came back.
-- He sealed the east wing, drove the Comet up onto the glacier one night and was never seen again.
--
--   1. Old Bertil at the front desk tells the story: five ski pins, one for every climb.
--   2. The pins (any order): the summit ridge in the wind; twelve hidden flags down Devil's Drop in
--      one run; Steamvale's cave past the steam vents; the Old Line's cabin along its cable; a mark
--      under Lake Glassmere's ice that shows only after dark.
--   3. The altitude clock in the lobby: each pin has its height stamped on it. Lowest to highest;
--      a wrong one and it spits them all out. The east wing opens.
--   4. The ballroom's piano: six posters in the village's shops, each with a year and a painted
--      note. The six in date order; a wrong note starts the song again. The cellar opens.
--   5. The cellar's cage lift down into the glacier.
--   6. The crevasses: ice bridges, cracking slabs, a wind tunnel, three checkpoints, Vale's journal.
--   7. The vault: the lever frees the Comet from its ice, and there are 75 seconds to drive it up the
--      tunnel and out of the glacier's snout.
--
-- This is the rules and what's saved (plain arithmetic, for server/Vale, client/Vale and the tests).
-- Where things stand is shared/ValePlaces, the glacier's inside shared/ValeCaves.

local Vale = {}

Vale.QUEST = "cometvault"
Vale.TITLE = "Keeper of the Peak"

-- ---- The pins --------------------------------------------------------------------------------------

export type Pin = { name: string, height: number, icon: string, colour: string, clue: string }
-- (ids are saved: never rename.)
Vale.PINS = {
	lake = { name = "Glassmere Pin", height = 1640, icon = "❄️", colour = "#7fd4ff", clue = "Lake Glassmere, after dark: something glows under the ice" },
	steam = { name = "Steamvale Pin", height = 1780, icon = "♨️", colour = "#ffb46b", clue = "The cave behind Steamvale's pools, past the steam" },
	line = { name = "Old Line Pin", height = 2150, icon = "🚡", colour = "#d9685f", clue = "The cabin still hanging on the Old Cable Line" },
	drop = { name = "Devil's Pin", height = 2410, icon = "🚩", colour = "#ffd23f", clue = "Twelve gold flags down Devil's Drop, all in one run" },
	ridge = { name = "Summit Pin", height = 2960, icon = "🏔️", colour = "#e9f1f8", clue = "The end of Mount Halvard's windy ridge" },
} :: { [string]: Pin }
-- Lowest to highest: the clock's answer.
Vale.ORDER = { "lake", "steam", "line", "drop", "ridge" }

-- The saved keys, kept with the side quests (a flag each: shared/SideQuests' steps need them).
function Vale.key(id: string): string
	return `vale.{id}`
end
Vale.PINS_KEY = "vale.pins" -- all five held
Vale.CLOCK_KEY = "vale.clock" -- set in the clock: the east wing's open
Vale.SONG_KEY = "vale.song" -- the song played: the cellar's open
Vale.OUT_KEY = "vale.out" -- the Comet's out of the glacier

-- ---- The song --------------------------------------------------------------------------------------

-- The six posters: the shop each hangs in, its year, what it says and its note.
export type Poster = { shop: string, where: string, year: number, note: string, words: string }
Vale.POSTERS = {
	{ shop = "tickets", where = "the ticket hall", year = 1925, note = "E", words = "RIDE THE NEW LINE" },
	{ shop = "bakery", where = "Little Strudel", year = 1926, note = "G", words = "WINTER BALL" },
	{ shop = "rentals", where = "Powder Hound", year = 1927, note = "A", words = "SKI SNOWCREST" },
	{ shop = "inn", where = "the Sleepy Marmot Inn", year = 1928, note = "C", words = "SLEEP ABOVE THE CLOUDS" },
	{ shop = "gear", where = "Summit Supply", year = 1929, note = "A", words = "THE HALVARD CLIMB" },
	{ shop = "cafe", where = "Fondue & Fireside", year = 1930, note = "G", words = "THE ALPINE CUP" },
} :: { Poster }
-- The piano's keys, low to high (the last is the high C the song goes up to), each with how much
-- faster than the first its sound plays.
export type Key = { id: string, name: string, pitch: number }
Vale.KEYS = {} :: { Key }
for _, k in { { "C", 0 }, { "D", 2 }, { "E", 4 }, { "F", 5 }, { "G", 7 }, { "A", 9 }, { "B", 11 }, { "C2", 12 } } :: { { any } } do
	table.insert(Vale.KEYS, { id = k[1], name = string.sub(k[1], 1, 1), pitch = 2 ^ (k[2] / 12) })
end
Vale.SONG = {} :: { string }
for _, p in Vale.POSTERS do
	table.insert(Vale.SONG, p.note)
end

-- ---- A player's state ------------------------------------------------------------------------------

export type State = {
	have: { [string]: boolean }, -- pins held
	set: { string }, -- pins in the clock so far (this visit's; all of them once it's done)
	notes: number, -- notes of the song played right so far
	clock: boolean,
	song: boolean,
	out: boolean,
}

function Vale.fresh(): State
	return { have = {}, set = {}, notes = 0, clock = false, song = false, out = false }
end

-- What's saved with their side quests, as a state.
function Vale.fromState(saved: { [string]: any }?): State
	local s = Vale.fresh()
	local q = saved or {}
	for _, id in Vale.ORDER do
		s.have[id] = if (q[Vale.key(id)] or 0) > 0 then true else nil :: any
	end
	s.clock = (q[Vale.CLOCK_KEY] or 0) > 0
	s.song = (q[Vale.SONG_KEY] or 0) > 0
	s.out = (q[Vale.OUT_KEY] or 0) > 0
	if s.clock then
		s.set = table.clone(Vale.ORDER)
	end
	return s
end

function Vale.count(s: State): number
	local n = 0
	for _, id in Vale.ORDER do
		if s.have[id] then
			n += 1
		end
	end
	return n
end

-- A pin into the clock's next socket: "set", "open" (the last), "wrong" (they all drop back out), or
-- "no" (not theirs, in already, or the clock's done). It takes them only once all five are held.
function Vale.place(s: State, id: string): string
	if s.clock or not s.have[id] or table.find(s.set, id) then
		return "no"
	end
	if Vale.count(s) < #Vale.ORDER then
		return "few"
	end
	if Vale.ORDER[#s.set + 1] ~= id then
		s.set = {}
		return "wrong"
	end
	table.insert(s.set, id)
	if #s.set == #Vale.ORDER then
		s.clock = true
		return "open"
	end
	return "set"
end

-- A key pressed on the piano: "note" (right), "open" (the song's done), "wrong" (from the start
-- again; a wrong note that's the song's first counts as it), or "no".
function Vale.press(s: State, note: string): string
	local known = false
	for _, k in Vale.KEYS do
		known = known or k.id == note
	end
	if not known or not s.clock or s.song then
		return "no"
	end
	-- (Either C is the song's C.)
	local played = if note == "C2" then "C" else note
	if Vale.SONG[s.notes + 1] ~= played then
		s.notes = if Vale.SONG[1] == played then 1 else 0
		return "wrong"
	end
	s.notes += 1
	if s.notes == #Vale.SONG then
		s.song = true
		return "open"
	end
	return "note"
end

-- As the player's "Vale" attribute: "<pins held>|<pins in the clock>|<notes right>|<c><s><o>".
function Vale.encode(s: State): string
	local have = {}
	for _, id in Vale.ORDER do
		if s.have[id] then
			table.insert(have, id)
		end
	end
	return `{table.concat(have, ",")}|{table.concat(s.set, ",")}|{s.notes}|{if s.clock then 1 else 0}{if s.song then 1 else 0}{if s.out then 1 else 0}`
end

function Vale.decode(text: string?): State
	local s = Vale.fresh()
	local have, set, notes, flags = string.match(text or "", "^([%a,]*)|([%a,]*)|(%d+)|(%d%d%d)$")
	if not have then
		return s
	end
	for id in string.gmatch(have, "%a+") do
		if Vale.PINS[id] then
			s.have[id] = true
		end
	end
	for id in string.gmatch(set :: string, "%a+") do
		if Vale.PINS[id] then
			table.insert(s.set, id)
		end
	end
	s.notes = tonumber(notes) or 0
	s.clock = string.sub(flags :: string, 1, 1) == "1"
	s.song = string.sub(flags :: string, 2, 2) == "1"
	s.out = string.sub(flags :: string, 3, 3) == "1"
	return s
end

return Vale
