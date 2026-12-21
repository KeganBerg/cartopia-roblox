--!strict
-- Strange Signals, the Star Circle secret's long chain (Kegan's approved plan, 2026-12-18): the
-- crop circle and the silo's radio, then three more circles on other farms (one a night, each with
-- a star sign burned into it), then the old radios at three cliff camps (each, tuned right, reads
-- out one number of a place in the sky), then Stargazer Point's telescope at night: aim it there
-- and match the four signs to their stars, and a falling star lands in the south woods with the
-- Starseeker in its crater. Plain arithmetic, so the tests, the server (server/StarCircle checks
-- the tuning and the telescope) and the client (client/StarCircle draws the dial and the sky) share
-- it. Where things are is shared/SideQuests (the quest's steps).

local StarCircle = {}

-- The four star signs, burned into the four crop circles and hung in the sky by the telescope's
-- target. Stars in a -1..1 box (x right, y up), lines between them by index.
export type Sign = { id: string, name: string, stars: { { number } }, lines: { { number } } }
StarCircle.SIGNS = {
	{
		id = "hare",
		name = "The Hare",
		stars = { { -0.75, -0.25 }, { -0.2, -0.35 }, { 0.35, -0.15 }, { 0.55, 0.3 }, { 0.3, 0.85 }, { 0.75, 0.8 }, { -0.35, 0.15 } },
		lines = { { 1, 2 }, { 2, 3 }, { 3, 4 }, { 4, 5 }, { 4, 6 }, { 2, 7 }, { 7, 4 } },
	},
	{
		id = "anvil",
		name = "The Anvil",
		stars = { { -0.85, 0.45 }, { 0.85, 0.45 }, { 0.55, 0.05 }, { 0.3, -0.45 }, { -0.3, -0.45 }, { -0.55, 0.05 } },
		lines = { { 1, 2 }, { 2, 3 }, { 3, 4 }, { 4, 5 }, { 5, 6 }, { 6, 1 } },
	},
	{
		id = "kite",
		name = "The Kite",
		stars = { { 0, 0.9 }, { 0.45, 0.25 }, { 0, -0.3 }, { -0.45, 0.25 }, { 0.15, -0.65 }, { -0.2, -0.9 } },
		lines = { { 1, 2 }, { 2, 3 }, { 3, 4 }, { 4, 1 }, { 3, 5 }, { 5, 6 } },
	},
	{
		id = "crown",
		name = "The Crown",
		stars = { { -0.8, -0.4 }, { 0.8, -0.4 }, { 0.8, 0.5 }, { 0.4, 0.05 }, { 0, 0.75 }, { -0.4, 0.05 }, { -0.8, 0.5 } },
		lines = { { 1, 2 }, { 2, 3 }, { 3, 4 }, { 4, 5 }, { 5, 6 }, { 6, 7 }, { 7, 1 } },
	},
} :: { Sign }
StarCircle.signById = {} :: { [string]: Sign }
for _, s in StarCircle.SIGNS do
	StarCircle.signById[s.id] = s
end

-- The radios at the cliff camps (shared/Landscape.CAMPS kinds), in the order the chain visits
-- them. Each plays its number only on its own frequency (FM, 87.5 to 108.0, in tenths). Nobody
-- tells you the frequencies (Kegan's "real challenge" pick, 2026-12-21: the silo used to read them
-- out): you sweep the dial yourself, past the other stations on the band, for the voice.
export type Radio = { kind: string, camp: string, freq: number, number: number, what: string, words: string }
StarCircle.RADIOS = {
	{ kind = "ranger", camp = "Ironcrag Ranger Station", freq = 91.3, number = 214, what = "Bearing", words = "two... one... four" },
	{ kind = "lookout", camp = "Eagle Rock Lookout", freq = 103.7, number = 38, what = "Height", words = "three... eight" },
	{ kind = "quarry", camp = "Old Granite Quarry", freq = 87.9, number = 4, what = "Zoom", words = "four" },
} :: { Radio }
StarCircle.radioByKind = {} :: { [string]: Radio }
for _, r in StarCircle.RADIOS do
	StarCircle.radioByKind[r.kind] = r
end
StarCircle.FM_LO, StarCircle.FM_HI = 87.5, 108.0
-- Where a camp's radio stands on its pad (u along, v toward the cliff: shared/Landscape's camp
-- frame), clear of the camp's own things (tests/starcircle).
StarCircle.RADIO_AT = { 38, -38 }
StarCircle.NEAR = 14 -- studs from the radio or the telescope to use it

-- A dial reading rounded to the tenth it shows.
function StarCircle.snapFreq(f: number): number
	return math.clamp(math.floor(f * 10 + 0.5) / 10, StarCircle.FM_LO, StarCircle.FM_HI)
end

-- How far either side of a station its signal carries (megahertz): narrow, so sweeping the
-- dial in big jumps steps right over it.
StarCircle.WIDTH = 0.4

-- The other stations each camp's set picks up (frequency, what's playing): music and talk, never
-- the numbers, at least a megahertz from the voice.
StarCircle.DECOYS = {
	ranger = { { 95.6, "♪ ...the Valley Swing Hour... ♪" }, { 100.9, "...frost on the high roads tonight..." } },
	lookout = { { 89.4, "♪ a slow old country waltz ♪" }, { 97.2, "...Highvale Farm Market, open daily..." } },
	quarry = { { 94.1, "...lost dog, answers to Biscuit..." }, { 106.3, "♪ a brass band, crackling ♪" } },
} :: { [string]: { { any } } }

local function strength(at: number, f: number): number
	local d = math.abs(StarCircle.snapFreq(f) - at)
	return math.max(0, 1 - d / StarCircle.WIDTH) ^ 2
end

-- How strong a radio's own signal (the voice with the numbers) is at a dial reading: 1 on it,
-- fading to 0 WIDTH away.
function StarCircle.signal(kind: string, f: number): number
	local r = StarCircle.radioByKind[kind]
	if not r then
		return 0
	end
	return strength(r.freq, f)
end

-- The strongest station on a camp's set at a dial reading: its strength (the meter), and what
-- it's playing (a decoy's words) or nil for the voice itself (or nothing there).
function StarCircle.station(kind: string, f: number): (number, string?)
	local best, words = StarCircle.signal(kind, f), nil
	for _, d in StarCircle.DECOYS[kind] or {} do
		local s = strength(d[1], f)
		if s > best then
			best, words = s, d[2]
		end
	end
	return best, words
end

function StarCircle.tuned(kind: string, f: number): boolean
	local r = StarCircle.radioByKind[kind]
	return r ~= nil and math.abs(StarCircle.snapFreq(f) - r.freq) < 0.05
end

-- The telescope: bearing 0..359 (degrees round from north), height 0..90 (degrees up), zoom 1..6.
-- Its field of view is FOV / zoom degrees across.
StarCircle.AIM = { bearing = 214, height = 38, zoom = 4 }
StarCircle.FOV = 64

function StarCircle.aimed(bearing: number, height: number, zoom: number): boolean
	local a = StarCircle.AIM
	return math.floor(bearing + 0.5) % 360 == a.bearing and math.floor(height + 0.5) == a.height and math.floor(zoom + 0.5) == a.zoom
end

-- Where each sign hangs in the sky (bearing, height of its middle; size: its box's half width in
-- degrees), round the target, so all four fit the telescope's round view at the right zoom (16
-- degrees across).
StarCircle.SKY = {
	{ sign = "kite", bearing = 210.4, height = 41.4, size = 2.4 },
	{ sign = "crown", bearing = 217.6, height = 41.4, size = 2.3 },
	{ sign = "hare", bearing = 210.4, height = 34.6, size = 2.5 },
	{ sign = "anvil", bearing = 217.6, height = 34.6, size = 2.2 },
}

-- Whether a set of matches (sky slot -> sign id) puts every sign on its own stars.
function StarCircle.matched(matches: { [number]: string }): boolean
	if type(matches) ~= "table" then
		return false
	end
	for i, slot in StarCircle.SKY do
		if matches[i] ~= slot.sign then
			return false
		end
	end
	return true
end

-- A tiny steady hash (0..1), for the sky's other stars.
local function hash(a: number, b: number): number
	local n = bit32.bxor(a * 73856093 % 4294967296, b * 19349663 % 4294967296)
	n = bit32.bxor(n, bit32.rshift(n, 13))
	n = (n * 1103515) % 4294967296
	n = bit32.bxor(n, bit32.rshift(n, 16))
	return n / 4294967296
end

-- The sky's background stars in a patch of it (bearing, height, brightness 0..1): the same every
-- time, so the view is a real place you pan across. Each whole-degree square holds 0 to 2.
function StarCircle.stars(b0: number, b1: number, h0: number, h1: number): { { number } }
	local out = {}
	for hb = math.floor(b0), math.floor(b1) do
		for hh = math.max(0, math.floor(h0)), math.min(89, math.floor(h1)) do
			local key = hb % 360
			for k = 0, 1 do
				if hash(key * 7 + k, hh * 13 + 5) < 0.55 then
					local b = hb + hash(key + 31 * k, hh + 101)
					local h = hh + hash(key + 57, hh * 3 + 17 * k)
					table.insert(out, { b, h, 0.25 + 0.75 * hash(key * 5 + 3, hh + 7 * k) ^ 2 })
				end
			end
		end
	end
	return out
end

-- The steps' needs (shared/SideQuests Step.needs): set by the server in the player's quest state
-- (server/SideQuests mark: "star.<kind>" once tuned, "star.scope" once the telescope's done).
function StarCircle.tuneKey(kind: string): string
	return `star.{kind}`
end
StarCircle.SCOPE_KEY = "star.scope"

return StarCircle
