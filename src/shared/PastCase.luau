--!strict
-- The mystery of Velora, 1955 (the time-travel secret; shared/Past is the town): Dottie Quill's car,
-- the Tomorrow, goes missing at nine, three hours before the Motor Show. Each clue leads to the next:
--
--   works  Quill Motor Works: the tyre marks on the floor, and which of a dozen trucks made them
--   diner  the Starlight Diner: which of the slips on the spike are the driver's, and the three songs
--          he played, in order
--   film   the Bijou's projector room: a cut newsreel put back together
--   photos the Velora Herald's darkroom: six pictures developed, then put in the order they were taken
--   calls  the Telephone Exchange: a busy hour at the switchboard, one call of which is the thief's
--   mast   Station VLRA's mast: up four ladders in the wind, to mend its aerial
--   radio  VLRA's tape machine: his own words cut into an order for his driver
--   safe   Steele Mansion: past four guards with flashlights to the study's safe (shared/PastManor)
--   tail   the ice truck followed from Steele's gates to the old cannery, unseen (shared/PastRun)
--   free   the cannery unlocked with the key from the safe, and the Tomorrow's engine woken
--   race   the Tomorrow raced round the ring road to the square before midnight
--   stage  the thief named on the show's stage, with the three proofs that point to him
--   home   the Tomorrow taken down Main Street at 155, home to today: the end of it
--
-- What's found stays found, evening after evening. Plain arithmetic and words, so the tests can play
-- it: server/PastCase checks every answer, client/PastCase draws the cards. What differs from player
-- to player comes from their user id, so a friend can help look but can't just read out the answer.

local Case = {}

Case.STEPS = { "works", "diner", "film", "photos", "calls", "mast", "radio", "safe", "tail", "free", "race", "stage", "home" }
-- Every flag kept with their side quests, "past55.<id>" (saved: never rename).
Case.KEYS = { "met", "works", "diner", "film", "photos", "calls", "mast", "radio", "safe", "tail", "free", "race", "stage", "home" }
function Case.key(id: string): string
	return `past55.{id}`
end
function Case.has(st: { [string]: number }?, id: string): boolean
	return st ~= nil and (st[Case.key(id)] or 0) > 0
end
-- The clue they're on (one past the last once all of them are found).
function Case.at(st: { [string]: number }?): number
	for i, id in Case.STEPS do
		if not Case.has(st, id) then
			return i
		end
	end
	return #Case.STEPS + 1
end

-- Whether clue `a` comes before clue `b` (or after it).
function Case.before(a: string, b: string): boolean
	return (table.find(Case.KEYS, a) or 0) < (table.find(Case.KEYS, b) or 0)
end
function Case.after(a: string, b: string): boolean
	return Case.before(b, a)
end

-- The player's "PastCase" attribute, and back.
function Case.encode(st: { [string]: number }?): string
	local out = {}
	for _, id in Case.KEYS do
		if Case.has(st, id) then
			table.insert(out, id)
		end
	end
	return table.concat(out, ",")
end
function Case.decode(text: string?): { [string]: boolean }
	local have: { [string]: boolean } = {}
	for id in string.gmatch(text or "", "%a+") do
		have[id :: string] = true
	end
	return have
end

Case.NAME = "The Missing Tomorrow"
-- What to do next, in a few words, for the card at the top of the screen.
Case.NEXT = {
	met = "Talk to Dottie at the Quill Motor Works",
	works = "Find the truck whose tires match Dottie's marks",
	diner = "Find out what the driver did at the Starlight Diner",
	film = "Get up to the Bijou's projector room",
	photos = "See the photographs at the Velora Herald",
	calls = "Take a seat at the Telephone Exchange",
	mast = "Climb the VLRA mast and mend the aerial",
	radio = "Cut his words into an order on Lou's tape machine",
	safe = "Slip into Steele Mansion by the back door and open the safe upstairs",
	tail = "Borrow a car and follow the ice truck from Steele's gates. Don't let him see you",
	free = "Unlock the Silver Fin Cannery with the brass key and wake the Tomorrow",
	race = "Race the Tomorrow round the ring road to the square before midnight",
	stage = "Name the thief from the show's stage in the square",
	home = "Take the Tomorrow down Main Street and reach 155 MPH to get home",
}
function Case.nextLine(have: { [string]: boolean }): string?
	if not have.met then
		return Case.NEXT.met
	end
	for _, id in Case.STEPS do
		if not have[id] then
			return (Case.NEXT :: any)[id]
		end
	end
	return nil
end

-- ---- Chance that's always the same for the same player -------------------------------------------

local function roll(seed: number, k: number): number
	local x = math.sin((math.abs(seed) % 100003) * 12.9898 + k * 78.233) * 43758.5453
	return x - math.floor(x)
end
-- 1 to n in an order of the player's own.
local function shuffled(seed: number, n: number, salt: number): { number }
	local out: { number } = {}
	for i = 1, n do
		out[i] = i
	end
	for i = n, 2, -1 do
		local j = 1 + math.floor(roll(seed, salt + i) * i)
		out[i], out[j] = out[j], out[i]
	end
	return out
end
-- "3142" as { 3, 1, 4, 2 }, if it's 1 to n each once.
local function readOrder(text: any, n: number): { number }?
	if type(text) ~= "string" or #text ~= n then
		return nil
	end
	local out: { number }, seen: { [number]: boolean } = {}, {}
	for i = 1, n do
		local d = tonumber(string.sub(text, i, i))
		if not d or d < 1 or d > n or seen[d] then
			return nil
		end
		seen[d] = true
		out[i] = d
	end
	return out
end
-- An order to start from that isn't the right one (1, 2, 3 ...).
local function muddled(seed: number, n: number, salt: number): { number }
	local out = shuffled(seed, n, salt)
	local right = true
	for i, v in out do
		right = right and i == v
	end
	if right then
		out[1], out[n] = out[n], out[1]
	end
	return out
end
local function inOrder(text: any, n: number): boolean?
	local got = readOrder(text, n)
	if not got then
		return nil
	end
	for i, v in got do
		if i ~= v then
			return false
		end
	end
	return true
end

-- ---- 1: the tyre marks ---------------------------------------------------------------------------

-- A tyre's mark: its tread, how wide it is (1 to 3) and which edge a piece is missing from.
export type Mark = { tread: string, wide: number, nick: string }
Case.TREADS = { "zigzag", "bars", "blocks", "ribs" }
Case.NICKS = { "none", "left", "right" }

-- The dozen trucks standing in the four lots behind the shops (su, sv: which lot; bay: which of its
-- bays, shared/PastLand). No two leave the same mark; most share something with the one that matters.
export type Truck = { model: string, color: string, name: string, su: number, sv: number, bay: number, mark: Mark }
local function truck(model: string, color: string, name: string, su: number, sv: number, bay: number, tread: string, wide: number, nick: string): Truck
	return { model = model, color = color, name = name, su = su, sv = sv, bay = bay, mark = { tread = tread, wide = wide, nick = nick } }
end
Case.TRUCKS = {
	truck("svc:truck55", "#6b2a26", "the furniture truck", -1, -1, 1, "bars", 3, "left"),
	truck("svc:pickup55", "#5f8f4e", "the farmer's pickup", -1, -1, 5, "zigzag", 1, "none"),
	truck("svc:milkvan55", "#f4efe2", "the milk van", -1, -1, 10, "ribs", 2, "left"),
	truck("svc:pickup55", "#3d6a8a", "the plumber's pickup", 1, -1, 1, "zigzag", 2, "left"),
	truck("svc:truck55", "#40576b", "the ice truck", 1, -1, 9, "zigzag", 3, "left"),
	truck("svc:truck55", "#7a6a3a", "the coal truck", 1, -1, 12, "zigzag", 3, "right"),
	truck("svc:truck55", "#3f5f4a", "the grocer's truck", -1, 1, 1, "zigzag", 3, "none"),
	truck("svc:pickup55", "#a8332a", "the painter's pickup", -1, 1, 5, "blocks", 1, "right"),
	truck("svc:milkvan55", "#dfe8ea", "the laundry van", -1, 1, 10, "zigzag", 2, "none"),
	truck("svc:truck55", "#8a5a34", "the lumber truck", 1, 1, 0, "blocks", 3, "left"),
	truck("svc:pickup55", "#d98a3d", "the carpenter's pickup", 1, 1, 4, "ribs", 1, "none"),
	truck("svc:milkvan55", "#cfe0dc", "the baker's van", 1, 1, 12, "blocks", 2, "right"),
} :: { Truck }
Case.RIGHT_TRUCK = 5
Case.MARKS = Case.TRUCKS[Case.RIGHT_TRUCK].mark -- what's on Dottie's floor

-- What's different about truck k's mark, for "not this one": the first thing that's off, or nil.
function Case.wrongAbout(k: number): string?
	local m, r = Case.TRUCKS[k].mark, Case.MARKS
	if m.tread ~= r.tread then
		return "The tread is a different pattern"
	elseif m.wide ~= r.wide then
		return "These tires are too narrow"
	elseif m.nick ~= r.nick then
		return if m.nick == "none" then "No piece missing from these" else "The missing piece is on the other side"
	end
	return nil
end

-- ---- 2: the diner's slips and the jukebox --------------------------------------------------------

Case.SONGS = {
	"Moonlight Motor", "Two Straws", "Chrome Heart", "Sugar Hill Hop", "Blue Neon Blues",
	"Saturday Shoes", "Drive-In Darling", "Rocket Rock", "Lonesome Mile", "Cherry Lane",
}
-- The spike by the till: six slips, three of them his. In the ice truck's cab lay a napkin that says
-- how he takes it (black coffee, cherry pie), so those are the ones, and their times say in what order.
Case.ORDER = "Black coffee and cherry pie"
export type Slip = { time: string, items: { string }, song: number, his: boolean }
local HIS_TIMES = { "7:10 PM", "7:40 PM", "8:20 PM" }
local OTHER = {
	{ time = "7:25 PM", items = { "Coffee, cream", "Cherry pie" } },
	{ time = "7:55 PM", items = { "Black coffee", "Apple pie" } },
	{ time = "8:35 PM", items = { "Strawberry shake", "Cherry pie" } },
}
-- The three songs he played, in order.
function Case.songs(userId: number): { number }
	local s = shuffled(userId, #Case.SONGS, 40)
	return { s[1], s[2], s[3] }
end
-- The slips, as they're stuck on the spike.
function Case.slips(userId: number): { Slip }
	local s = shuffled(userId, #Case.SONGS, 40)
	local all: { Slip } = {}
	for i, t in HIS_TIMES do
		table.insert(all, { time = t, items = { "Black coffee", "Cherry pie" }, song = s[i], his = true })
	end
	for i, o in OTHER do
		table.insert(all, { time = o.time, items = o.items, song = s[3 + i], his = false })
	end
	local out = {}
	for i, k in shuffled(userId, 6, 90) do
		out[i] = all[k]
	end
	return out
end
-- "4-9-1", the songs picked: right or not (nil: not three songs).
function Case.songsRight(userId: number, text: any): boolean?
	if type(text) ~= "string" or #text > 12 then
		return nil
	end
	local got: { number } = {}
	for d in string.gmatch(text, "%d+") do
		table.insert(got, tonumber(d) :: number)
	end
	local want = Case.songs(userId)
	if #got ~= #want then
		return nil
	end
	for i, k in want do
		if got[i] ~= k then
			return false
		end
	end
	return true
end

-- ---- 3: the newsreel -----------------------------------------------------------------------------

-- Six frames of the reel, first to last: the parade float rolls by from left to right, the balloon a
-- child let go of climbs, and the ice truck turns in behind on the fifth.
Case.FRAMES = 6
Case.TELL = 5
export type Frame = { float: number, balloon: number, truck: number? }
function Case.frame(k: number): Frame
	local t = (k - 1) / (Case.FRAMES - 1)
	return { float = 0.12 + 0.74 * t, balloon = 0.2 + 0.7 * t, truck = if k >= Case.TELL then 0.14 + 0.16 * (k - Case.TELL) else nil }
end
function Case.reel(userId: number): { number }
	return muddled(userId, Case.FRAMES, 130)
end
function Case.reelRight(text: any): boolean?
	return inOrder(text, Case.FRAMES)
end

-- ---- 4: the Herald's photographs -----------------------------------------------------------------

-- In the order they were taken. Some have a clock in them; the rest go by the light: shadows grow as
-- the sun goes down, then it's the lamps, then the moon climbing.
export type Photo = { what: string, clock: string?, sun: number, shadow: number, moon: number? }
Case.PHOTOS = {
	{ what = "Dottie polishes the Tomorrow", clock = "7:05", sun = 1, shadow = 0.35 },
	{ what = "Children round the show stage", sun = 0.75, shadow = 0.7 },
	{ what = "The queue at the Bijou", clock = "8:00", sun = 0.45, shadow = 1 },
	{ what = "Street lamps come on", sun = 0.15, shadow = 0, moon = 0.1 },
	{ what = "The ice truck at the Motor Works", clock = "8:55", sun = 0, shadow = 0, moon = 0.35 },
	{ what = "A man in the phone booth", sun = 0, shadow = 0, moon = 0.7 },
} :: { Photo }
function Case.prints(userId: number): { number }
	return muddled(userId, #Case.PHOTOS, 170)
end
function Case.photosRight(text: any): boolean?
	return inOrder(text, #Case.PHOTOS)
end
-- Developing one: seconds in the tray till it's ready, and till it's gone black.
Case.DEVELOP = 4
Case.SPOILT = 6.5
function Case.developed(seconds: number): string
	return if seconds < Case.DEVELOP then "early" elseif seconds <= Case.SPOILT then "ready" else "late"
end

-- ---- 5: the switchboard --------------------------------------------------------------------------

Case.LINES = { "Bank", "Bakery", "Bijou", "Diner", "Doctor", "Herald", "Hotel", "Police" }
Case.CALLS = 14 -- how many come in; the last is his
Case.LIVES = 3 -- wrong or lost calls until you're off the board
Case.RUNG = 0.6 -- seconds between one call and the next
-- How long call k waits.
function Case.patience(k: number): number
	return 6.5 - 3.7 * (k - 1) / (Case.CALLS - 1)
end
-- Who each call of one go at the board is for. Never the same line twice running.
function Case.board(seed: number): { number }
	local out: { number } = {}
	for k = 1, Case.CALLS do
		local n = 1 + math.floor(roll(seed, 300 + k * 7) * #Case.LINES)
		if n == out[k - 1] then
			n = n % #Case.LINES + 1
		end
		out[k] = n
	end
	return out
end
-- The lines plugged in ("3" a line, "0" one that rang out), the whole go: enough of them right?
function Case.boardRight(seed: number, text: any): boolean?
	if type(text) ~= "string" or #text ~= Case.CALLS or string.find(text, "%D") then
		return nil
	end
	local want = Case.board(seed)
	local missed = 0
	for k = 1, Case.CALLS do
		if tonumber(string.sub(text, k, k)) ~= want[k] then
			missed += 1
		end
	end
	-- (His own call can't be one of the ones you lost.)
	return missed < Case.LIVES and tonumber(string.sub(text, Case.CALLS, Case.CALLS)) == want[Case.CALLS]
end
-- The least time a whole go can take a person.
Case.BOARD_TIME = Case.CALLS * Case.RUNG

-- ---- 6: the mast and the tape ---------------------------------------------------------------------

-- The wind up the mast (shared/PastClues.MAST), the same for everyone at server time t: calm, then
-- "warn" as it gets up, then "gust". Anyone still climbing in a gust loses their grip and lands on
-- the deck below; hold still and it goes by.
Case.WIND = { every = 7, warn = 1.3, gust = 1.7 }
Case.GRIP = 0.3 -- seconds of climbing in a gust that a hand can stand
Case.LEE = 18 -- no wind to speak of this near the ground
function Case.wind(t: number): string
	local w = Case.WIND
	local x = t % w.every
	return if x < w.every - w.warn - w.gust then "calm" elseif x < w.every - w.gust then "warn" else "gust"
end

-- What the Exchange's recorder caught, piece by piece, and the four that make an order of it.
Case.TAPE = { "THE CAR", "IS SAFE", "NOBODY", "MOVE", "HER", "UNTIL", "YOU HEAR ME", "ON VLRA", "AT", "TEN" }
Case.CUT = { 4, 5, 9, 10 }
-- How many pieces of tape a second go by once n are cut.
function Case.tapeSpeed(n: number): number
	return 0.85 + 0.17 * n
end
-- The pieces kept, "4-5-9-10": the order or not (nil: not four pieces).
function Case.cutRight(text: any): boolean?
	if type(text) ~= "string" or #text > 12 then
		return nil
	end
	local got: { number } = {}
	for d in string.gmatch(text, "%d+") do
		table.insert(got, tonumber(d) :: number)
	end
	if #got ~= #Case.CUT then
		return nil
	end
	for i, k in Case.CUT do
		if got[i] ~= k then
			return false
		end
	end
	return true
end

-- ---- 7: the safe ------------------------------------------------------------------------------------

Case.DIAL = 40 -- numbers round the dial
-- The three numbers that open it for this player, each well away from the last.
function Case.combo(userId: number): { number }
	local out: { number } = {}
	local at = 0
	for i = 1, 3 do
		at = (at + 9 + math.floor(roll(userId, 210 + i) * 22)) % Case.DIAL
		out[i] = at
	end
	return out
end
-- How far round the dial a is from b (0 to half of it).
function Case.dialOff(a: number, b: number): number
	local d = math.abs(a - b) % Case.DIAL
	return math.min(d, Case.DIAL - d)
end
-- How loud the lock ticks with the dial at `at` and `want` the number it's waiting for (0 to 1).
function Case.tick(at: number, want: number): number
	return math.clamp(1 - Case.dialOff(at, want) / 9, 0, 1) ^ 1.6
end
-- "12-33-7": right or not (nil: not three numbers).
function Case.comboRight(userId: number, text: any): boolean?
	if type(text) ~= "string" or #text > 12 then
		return nil
	end
	local got: { number } = {}
	for d in string.gmatch(text, "%d+") do
		table.insert(got, tonumber(d) :: number)
	end
	if #got ~= 3 then
		return nil
	end
	for i, k in Case.combo(userId) do
		if got[i] ~= k then
			return false
		end
	end
	return true
end

-- ---- 9: waking the engine ---------------------------------------------------------------------------

-- Three things to catch, one after another: the needle swings to and fro across its gauge (0 to 1)
-- and has to be stopped in the green.
export type Wake = { name: string, every: number, at: number, half: number }
Case.WAKE = {
	{ name = "Fuel", every = 2.6, at = 0.62, half = 0.13 },
	{ name = "Spark", every = 2, at = 0.36, half = 0.11 },
	{ name = "Starter", every = 1.5, at = 0.74, half = 0.1 },
} :: { Wake }
-- Where the needle is t seconds into swinging.
function Case.needle(w: Wake, t: number): number
	return 0.5 - 0.5 * math.cos(t / w.every * math.pi * 2)
end
function Case.caught(w: Wake, x: number): boolean
	return math.abs(x - w.at) <= w.half
end

-- ---- 10: who did it ---------------------------------------------------------------------------------

export type Suspect = { name: string, who: string, suit: string, tie: string, hair: string, skin: string, hat: boolean?, long: boolean?, tash: boolean? }
Case.SUSPECTS = {
	{ name = "Mayor Pruitt", who = "Runs the Motor Show", suit = "#3f5f4a", tie = "#d9a520", hair = "#d9d6cf", tash = true, skin = "#e6b48e" },
	{ name = "Vera Lane", who = "The Herald's reporter", suit = "#b5475a", tie = "#f4ead2", long = true, hair = "#7a3f24", skin = "#c98f68" },
	{ name = "Augustus Steele", who = "Owns Steele Motors", suit = "#2b2f3a", tie = "#9c2b3a", hair = "#5a5f66", hat = true, skin = "#efc4a0" },
	{ name = "Buck Calloway", who = "Dottie's old racing rival", suit = "#c98a2d", tie = "#2f6f73", hair = "#2b211c", skin = "#8a5a3c" },
} :: { Suspect }
Case.THIEF = 3
-- What they've found: the first three are his alone, the rest only lead to his driver.
Case.PROOFS = {
	"His voice on the phone tape",
	"Dottie's drawings, in his safe",
	"The cannery's key, in his safe",
	"The napkin from the diner",
	"The tire marks on the floor",
	"The newsreel of the ice truck",
}
Case.NEEDED = 3
-- The proofs in the order this player sees them.
function Case.table(userId: number): { number }
	return shuffled(userId, #Case.PROOFS, 250)
end
-- "3:1-2-3", a suspect and three proofs: right or not (nil: not one and three).
function Case.accuseRight(text: any): boolean?
	if type(text) ~= "string" or #text > 12 then
		return nil
	end
	local who, rest = string.match(text, "^(%d):([%d%-]+)$")
	if not who or not Case.SUSPECTS[tonumber(who) :: number] then
		return nil
	end
	local n, right = 0, tonumber(who) == Case.THIEF
	local seen: { [number]: boolean } = {}
	for d in string.gmatch(rest :: string, "%d+") do
		local k = tonumber(d) :: number
		if not Case.PROOFS[k] or seen[k] then
			return nil
		end
		seen[k] = true
		n += 1
		right = right and k <= Case.NEEDED
	end
	if n ~= Case.NEEDED then
		return nil
	end
	return right
end

-- ---- What people say -----------------------------------------------------------------------------

-- One line a page; the last tells them where to go next.
Case.SAYS = {
	met = {
		"I turned my back for five minutes and she was gone. The Tomorrow. Eleven years of my life.",
		"The whole town thinks I hid her because she doesn't run. She runs. Oh, she runs.",
		"Somebody backed a truck in here. Look at these marks. A dozen trucks are parked behind the shops tonight.",
	},
	works = {
		"The ice truck. Same tread, same width, same missing piece.",
		"There's a napkin on the seat, from the Starlight Diner: black coffee and cherry pie.",
	},
	diner = {
		"Those three songs, in that order? He played them all night. Couldn't sit still.",
		"He kept asking about the Bijou's newsreel. Then I heard somebody cut a piece out of it.",
	},
	film = {
		"There. Behind the parade float: the ice truck, turning in at the Motor Works.",
		"And a flash from the sidewalk. Someone from the Herald was taking pictures.",
	},
	photos = {
		"So the truck was there at five to nine. And straight after, a man in the phone booth.",
		"Every call in Velora goes through the Telephone Exchange.",
	},
	calls = {
		"\"The car is safe. Nobody move her until you hear me on VLRA at ten.\" And it's all on the Exchange's tape.",
		"His driver listens to VLRA. But the wind has knocked the station off the air. Someone has to climb that mast.",
	},
	mast = {
		"We're back on the air! I've been talking to nobody since the wind got up.",
		"You've got a voice on tape, and you'd like it to say something else? My machine's all yours. I never saw a thing.",
	},
	radio = {
		"\"Move her at ten.\" His own voice, all over Velora.",
		"Lou's phone rings. It's the driver: \"Boss? The key's still in your safe, up at the big house on the hill.\"",
	},
	safe = {
		"A brass key with no name on it. And Dottie's own drawings, with her name scratched out.",
		"An engine starts up by the gates. The ice truck! Follow it, and it'll lead you to whatever this key opens.",
	},
	tail = {
		"The old Silver Fin Cannery. It's been shut for years, and there's a light on inside.",
		"Big doors, and a heavy padlock. Time to see what that brass key opens.",
	},
	race = {
		"You brought her home! One minute to midnight, and the whole town's out to see her.",
		"Now tell them who took her. The stage is all yours.",
	},
	stage = {
		"Augustus Steele! \"That car would have finished Steele Motors,\" he says. The officer has heard enough.",
		"You're a long way from home, aren't you? They've cleared Main Street for you. Take her down it at 155, and don't lift.",
		"Leave something of yours here first. Sal's picking the diner's neon, there's a tree to plant and wet cement to sign, all round the square.",
	},
} :: { [string]: { string } }

-- Nana June, by the empty statue base in today's Old Town: before they've been to 1955, once they
-- have, and once it's solved.
Case.JUNE = {
	before = {
		"Ninety years I've lived in this town. There was going to be a statue right here. Then the car vanished.",
		"My aunt Dottie built it. They said she lost it, and they scratched her name off. She never got over it.",
		"Take this. It's Route 55, in 1955. They say if you go fast enough out there, the old town lets you in.",
	},
	during = { "You've seen it? The old town? Then you can still find out who took the Tomorrow. Route 55 will let you back in." },
	after = {
		"Look at her. That's my aunt Dottie, and that's the Tomorrow. That's how it always was, wasn't it?",
		"The Starlight never closed, either. Go and have some pie. 1955's still there on Route 55, if you miss it.",
		"Folks left postcards all over town that night, twenty of them. I'd love to know what you get for finding every one.",
	},
} :: { [string]: { string } }

return Case
