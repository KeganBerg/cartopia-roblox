--!strict
-- Station 13, "Ashgate": the end of the Citywide Mystery's first case, "Line Zero" (Kegan's approved
-- plan, 2026-12-27; shared/LineZero has the clues and the calendar). It opens for every server at
-- LineZero.OPENING and stays open. Anyone can ride there and look round the ticket hall; the gate to
-- the tracks takes what all four clues gave. This is the rules and what's saved (plain arithmetic, for
-- server/StationThirteen, client/StationThirteen and tests/stationthirteen).
--
--   1. The Ticket Hall    each item points at one thing in the hall with a number on it: the ticket at a
--                         booth, the logbook at a locker, the tape at a poster, the key at a hook. The
--                         gate's four wheels show which item's number goes where.
--   2. The Dark Tunnel    the live rail arcs over the track, stretch by stretch; the lamps by a stretch
--                         light just before it does.
--   3. The Last Train     six carriages, back to front, over the roofs and through the aisles: beams,
--                         swinging doors and gaps.
--   4. The Driver's Cab   put the brake on once, at the right moment, to stop in the hidden depot.
--   5. The Depot          Leroy, his guitar, and the Express Zero on the last wagon.
--
-- The repo is public: the gate's code comes from the player's own random seed (LineZero's record),
-- which only the server has. Everything else is told by where they are and how long it took.

local Station = {}

Station.QUEST = "station13"
Station.TITLE = "Case Closed"

export type Room = { id: string, name: string, sub: string, hint: string }
-- (ids are saved: never rename. hint: what Detective Quill says over the radio when asked.)
Station.ROOMS = {
	{ id = "hall", name = "Ashgate Ticket Hall", sub = "Station 13", hint = "Each thing we found points at something in here with a number on it. The gate shows the order." },
	{ id = "tunnel", name = "The Dark Tunnel", sub = "Room 2 of 5", hint = "The lamps turn red just before the rail sparks. Wait between the stretches, then go." },
	{ id = "train", name = "The Last Train", sub = "Room 3 of 5", hint = "Get down between the roofs when a beam comes. Inside, follow a door as it swings away." },
	{ id = "cab", name = "The Driver's Cab", sub = "Room 4 of 5", hint = "One pull on the brake. The faster she's going, the sooner you need it." },
	{ id = "depot", name = "The Hidden Depot", sub = "Room 5 of 5", hint = "Go and say hello. He's been waiting a long time." },
} :: { Room }
Station.INDEX = {} :: { [string]: number }
for i, r in Station.ROOMS do
	Station.INDEX[r.id] = i
end

-- The saved keys, kept with the side quests (a flag each).
function Station.key(id: string): string
	return `station13.{id}`
end
-- How many rooms they've finished, in order, from their saved flags.
function Station.done(saved: { [string]: any }?): number
	local n = 0
	for i, r in Station.ROOMS do
		if not saved or not saved[Station.key(r.id)] then
			break
		end
		n = i
	end
	return n
end

-- Numbers of a player's own: the same every time for the same seed and salt, each a call away.
local function rng(seed: number, salt: number): (number) -> number
	local s = (math.abs(math.floor(seed)) % 2147483647 * 48271 + salt * 69621 + 12345) % 2147483647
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
	return function(n: number): number
		return math.floor(step() / 2147483647 * n) % n + 1
	end
end

-- ---- 1. The ticket hall -------------------------------------------------------------------------------

Station.ITEMS = { "ticket", "logbook", "tape", "key" }
Station.EACH = 6 -- booths, lockers, posters and hooks
Station.POSTERS = { "The Lighthouse", "The Circus", "The Racing Car", "The Mountain", "The Orchestra", "The Balloon" }
Station.LOCKERS = { "BAKER", "COLE", "FINCH", "HOLT", "LANE", "MOSS" }
Station.HOOKS = { "star", "moon", "sun", "bell", "crown", "anchor" }

-- What item k (ITEMS' order) says, pointing at the n-th of its six.
function Station.says(k: number, n: number): string
	if k == 1 then
		return `Booth {string.sub("ABCDEF", n, n)}`
	elseif k == 2 then
		local who = Station.LOCKERS[n]
		return `{string.sub(who, 1, 1)}{string.lower(string.sub(who, 2))}'s locker`
	elseif k == 3 then
		return `{(string.gsub(Station.POSTERS[n], "^The ", ""))} poster`
	end
	return `{string.upper(string.sub(Station.HOOKS[n], 1, 1))}{string.sub(Station.HOOKS[n], 2)} hook`
end

-- points: which of the six each item means, in ITEMS' order. digits[item][n]: the number on each (all
-- six of a kind different). wheels[w]: the item (1 to 4) wheel w wants.
export type Hall = { points: { number }, digits: { { number } }, wheels: { number } }
function Station.hall(seed: number): Hall
	local pick = rng(seed, 1300)
	local function shuffled(n: number): { number }
		local t = table.create(n, 0)
		for i = 1, n do
			t[i] = i
		end
		for i = n, 2, -1 do
			local j = pick(i)
			t[i], t[j] = t[j], t[i]
		end
		return t
	end
	local points, digits = {}, {}
	for k = 1, #Station.ITEMS do
		points[k] = pick(Station.EACH)
		local all = shuffled(9)
		digits[k] = { all[1], all[2], all[3], all[4], all[5], all[6] }
	end
	return { points = points, digits = digits, wheels = shuffled(#Station.ITEMS) }
end
function Station.code(h: Hall): string
	local out = {}
	for w, k in h.wheels do
		out[w] = tostring(h.digits[k][h.points[k]])
	end
	return table.concat(out)
end
function Station.opens(seed: number, text: any): boolean
	return seed > 0 and type(text) == "string" and text == Station.code(Station.hall(seed))
end

-- ---- 2. The dark tunnel -------------------------------------------------------------------------------

Station.STRETCHES = 7
Station.ARC_BEAT = 4.2 -- seconds from one arc on a stretch to its next
Station.ARC_WARN = 0.9 -- its lamps red before it
Station.ARC_ON = 1.3
-- Stretch k at time t: "clear", "warn" or "live", and how far through that (0 to 1). side: which half of
-- the track it covers (0 all of it, -1 left, 1 right). The first three cover the whole track one by one;
-- from the fourth on they take turns by halves, the other half half a beat later.
function Station.arcAt(k: number, side: number, t: number): (string, number)
	local beat = Station.ARC_BEAT - (if k >= 6 then 0.6 else 0)
	local off = k * 0.37 + (if side > 0 then 0.5 else 0)
	local at = ((t / beat + off) % 1) * beat
	if at < Station.ARC_WARN then
		return "warn", at / Station.ARC_WARN
	elseif at < Station.ARC_WARN + Station.ARC_ON then
		return "live", (at - Station.ARC_WARN) / Station.ARC_ON
	end
	return "clear", (at - Station.ARC_WARN - Station.ARC_ON) / (beat - Station.ARC_WARN - Station.ARC_ON)
end
function Station.halves(k: number): boolean
	return k >= 4
end

-- ---- 3. The last train --------------------------------------------------------------------------------

Station.CARS = 6
-- What's in the way on each carriage, back to front: its roof (beams come over) or its aisle (doors).
Station.CAR = { "roof", "aisle", "roof", "aisle", "roof", "roof" }
-- The beams hang from the tunnel's roof and she runs under them, so they come at one steady speed, front
-- to back over the whole train: where each is along it (studs from its back end) at time t.
Station.BEAM_SPEED = 55
Station.BEAM_BEAT = 4.6 -- seconds from one beam to the next
Station.BEAM_FROM, Station.BEAM_TO = 420, -30
function Station.beams(t: number): { number }
	local out = {}
	local at = t % Station.BEAM_BEAT
	while true do
		local v = Station.BEAM_FROM - at * Station.BEAM_SPEED
		if v < Station.BEAM_TO then
			return out
		end
		table.insert(out, v)
		at += Station.BEAM_BEAT
	end
end
Station.DOORS = 3 -- to an aisle
Station.DOOR_BEAT = 3.2
-- How far open aisle door d of carriage k is at time t (0 shut across the aisle, 1 clear of it).
function Station.doorAt(k: number, d: number, t: number): number
	return 0.5 - 0.5 * math.cos((t / Station.DOOR_BEAT + d * 0.31 + k * 0.17) * 2 * math.pi)
end
Station.DOOR_CLEAR = 0.45 -- open this far, you fit through

-- ---- 4. The driver's cab ------------------------------------------------------------------------------

Station.STOP_WINDOW = 20 -- studs either side of the depot's mark that count
Station.SLOWEST, Station.FASTEST = 58, 82
export type Run = { speed: number, slow: number, mark: number }
-- Run n (0, 1, ...) of a player's: how fast she's going (studs a second), how hard the brake takes hold,
-- and how far off the depot's mark is. A new one each try, so it can't be learnt by counting.
function Station.run(userId: number, n: number): Run
	local pick = rng(userId, 1340 + n)
	local speed = Station.SLOWEST + pick(Station.FASTEST - Station.SLOWEST + 1) - 1
	local slow = 13 + pick(5) - 1
	local mark = 620 + pick(260)
	return { speed = speed, slow = slow, mark = mark }
end
function Station.brakingLength(r: Run): number
	return r.speed * r.speed / (2 * r.slow)
end
-- Braked `at` seconds in: how far past the mark she stops (negative: short of it).
function Station.stopsAt(r: Run, at: number): number
	return r.speed * at + Station.brakingLength(r) - r.mark
end
function Station.stopped(r: Run, at: number): boolean
	return at >= 0 and math.abs(Station.stopsAt(r, at)) <= Station.STOP_WINDOW
end

return Station
