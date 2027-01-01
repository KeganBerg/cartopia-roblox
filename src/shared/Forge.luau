--!strict
-- The hidden forge under Mount Ember, on Mango Key (Kegan's approved plan, 2026-12-29). Beat the lava
-- down the mountain once (shared/Eruption) and the lowest lava tube cracks open for good. Behind it is
-- the works Iggy Vance built in 1931 to pour a car out of the volcano itself. This is the rules and
-- what's saved (plain arithmetic, for server/Forge, client/Forge and the tests); where things stand is
-- shared/ForgeRooms.
--
--   1. The Cooling Hall  three channels of lava. A valve wets a line of it into black rock, for a few
--                        seconds: cross before it melts.
--   2. The Furnaces      levers open and shut stone gates, two or three at a time: get the lava to all
--                        three furnaces without flooding the walk to the bellows. Then pump the big, middle
--                        and small bellows to the beat Tavi's needle draws.
--   3. The Pour          tip the pot and hold the stream steady till the mould's full. Too much on the
--                        floor and it's poured again.
--   4. The Splashdown    drive the glowing car up the tunnel ahead of the lava, out through the hillside,
--                        over the Coast Road and into the sea.
--
-- Every player's channels and gates are their own (from their user id). A finished room is saved at once:
-- they're let back in at the next one.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local Serpent = shared("Serpent")
local Eruption = shared("Eruption")

local Forge = {}

Forge.OPEN = true
Forge.QUEST = "emberforge"
Forge.NAME = "The Ember Forge"
Forge.TITLE = "Forged in Fire"
Forge.PRIZE = { car = "caldera", aura = "firefall", coins = 600000, gems = 6000 }

export type Room = { id: string, name: string, sub: string }
-- (ids are saved: never rename.)
Forge.ROOMS = {
	{ id = "cooling", name = "The Cooling Hall", sub = "Room 1 of 3" },
	{ id = "furnaces", name = "The Furnaces", sub = "Room 2 of 3" },
	{ id = "pour", name = "The Pour", sub = "Room 3 of 3" },
} :: { Room }
Forge.EXIT = { id = "splash", name = "The Splashdown", sub = "The way out" } :: Room
Forge.INDEX = {} :: { [string]: number }
for i, r in Forge.ROOMS do
	Forge.INDEX[r.id] = i
end

-- The saved keys, kept with the side quests (a flag each).
function Forge.key(id: string): string
	return `forge.{id}`
end
Forge.OUT_KEY = "forge.out" -- down in the sea in the Caldera
Forge.DOOR_KEY = Eruption.OUT_KEY -- got away from the lava once

export type State = { door: boolean, done: number, out: boolean }
function Forge.fromState(saved: { [string]: any }?): State
	local q = saved or {}
	local n = 0
	for i, r in Forge.ROOMS do
		if (q[Forge.key(r.id)] or 0) > 0 then
			n = i
		else
			break
		end
	end
	return { door = (q[Forge.DOOR_KEY] or 0) > 0, done = n, out = (q[Forge.OUT_KEY] or 0) > 0 }
end
function Forge.encode(s: State): string
	return `{if s.door then 1 else 0},{s.done},{if s.out then 1 else 0}`
end
function Forge.decode(text: any): State
	local parts = string.split(if type(text) == "string" then text else "", ",")
	return { door = parts[1] == "1", done = math.clamp(math.floor(tonumber(parts[2]) or 0), 0, #Forge.ROOMS), out = parts[3] == "1" }
end

-- ---- 1. The Cooling Hall ----------------------------------------------------------------------------

-- A channel is `rows` rows of lava across the hall, LANES pads to a row. A valve's sprinklers hang over the
-- pads it wets; those are rock for COOL seconds and glow through again for the last WARN of them.
Forge.LANES = 3
Forge.PAD = { w = 9, d = 8 }
Forge.COOL = 9
Forge.WARN = 2.6
export type Pad = { row: number, lane: number }
export type Channel = { v: number, rows: number, valves: { { Pad } } }
-- (v: where each starts along the hall; the banks between are 14 studs.)
local CHANNELS = { { v = 24, rows = 3 }, { v = 62, rows = 5 }, { v = 116, rows = 6 } }
Forge.HALL = 180

-- A way over: a lane for each row, never more than one lane from the last.
local function wander(r: (number) -> number, rows: number): { number }
	local out = { r(Forge.LANES) }
	for i = 2, rows do
		out[i] = math.clamp(out[i - 1] + r(3) - 2, 1, Forge.LANES)
	end
	return out
end
function Forge.channels(userId: number): { Channel }
	local r = Serpent.rng(userId, 1100)
	local out = {}
	-- The first: one valve, the whole way.
	do
		local c = CHANNELS[1]
		local pads = {}
		for row, lane in wander(r, c.rows) do
			table.insert(pads, { row = row, lane = lane })
		end
		out[1] = { v = c.v, rows = c.rows, valves = { pads } }
	end
	-- The second: three valves, and only one whose sprinklers go all the way.
	do
		local c = CHANNELS[2]
		local good = r(3)
		local valves = {}
		for k = 1, 3 do
			local gap = r(c.rows - 2) + 1 -- (the row it stops at, and the one after it)
			local pads = {}
			for row, lane in wander(r, c.rows) do
				if k == good or (row ~= gap and row ~= gap + 1) then
					table.insert(pads, { row = row, lane = lane })
				end
			end
			valves[k] = pads
		end
		out[2] = { v = c.v, rows = c.rows, valves = valves }
	end
	-- The third: three valves, two rows each, all wanted at once.
	do
		local c = CHANNELS[3]
		local way = wander(r, c.rows)
		local order = { 1, 2, 3 }
		for k = 3, 2, -1 do
			local j = r(k)
			order[k], order[j] = order[j], order[k]
		end
		local valves = {}
		for k = 1, 3 do
			local a = order[k] * 2 - 1
			valves[k] = { { row = a, lane = way[a] }, { row = a + 1, lane = way[a + 1] } }
		end
		out[3] = { v = c.v, rows = c.rows, valves = valves }
	end
	return out
end
-- A pad's middle: u, v.
function Forge.pad(c: Channel, p: Pad): (number, number)
	return (p.lane - (Forge.LANES + 1) / 2) * Forge.PAD.w, c.v + (p.row - 0.5) * Forge.PAD.d
end
-- How set a pad is `t` seconds after its valve was turned: 0 lava, 1 rock you can stand on, and how much
-- of the glow is back in it (0 .. 1).
function Forge.set(t: number): (number, number)
	if t < 0 or t >= Forge.COOL then
		return 0, 1
	end
	return math.min(1, t / 0.7), math.clamp((t - Forge.COOL + Forge.WARN) / Forge.WARN, 0, 1)
end

-- ---- 2. The Furnaces ---------------------------------------------------------------------------------

-- Four channels run down from the trough at the back, a gate at the head of each (1 .. 4), and a cross
-- channel with a gate of its own between each and the next (5: 1 and 2, 6: 2 and 3, 7: 3 and 4). Three end in
-- a furnace, the fourth on the walk to the bellows. One furnace's own gate is under a rockfall for good.
-- Each of the five levers turns two or three gates over.
Forge.COLS = 4
Forge.GATES = 7
Forge.LEVERS = 5
export type Works = { drain: number, jam: number, open: { boolean }, levers: { { number } } }
-- The gates once the levers in `pulled` ("10110") are over.
function Forge.gates(w: Works, pulled: string): { boolean }
	local open = table.clone(w.open)
	for k, turns in w.levers do
		if string.sub(pulled, k, k) == "1" then
			for _, g in turns do
				open[g] = not open[g]
			end
		end
	end
	return open
end
-- Which of the four channels run.
function Forge.runs(open: { boolean }): { boolean }
	local hot = { open[1], open[2], open[3], open[4] }
	for _ = 1, Forge.COLS do
		for c = 1, Forge.COLS - 1 do
			if open[Forge.COLS + c] and (hot[c] or hot[c + 1]) then
				hot[c], hot[c + 1] = true, true
			end
		end
	end
	return hot
end
function Forge.lit(w: Works, pulled: string): boolean
	for c, hot in Forge.runs(Forge.gates(w, pulled)) do
		if hot == (c == w.drain) then
			return false
		end
	end
	return true
end
-- The fewest levers that do it, or nil.
function Forge.fewest(w: Works): number?
	local best: number? = nil
	for n = 0, 2 ^ Forge.LEVERS - 1 do
		local s, count = "", 0
		for k = 0, Forge.LEVERS - 1 do
			local on = bit32.extract(n, k) == 1
			s ..= if on then "1" else "0"
			count += if on then 1 else 0
		end
		if (not best or count < best) and Forge.lit(w, s) then
			best = count
		end
	end
	return best
end
local worksCache: { [number]: Works } = {}
function Forge.works(userId: number): Works
	local had = worksCache[userId]
	if had then
		return had
	end
	for try = 1, 400 do
		local r = Serpent.rng(userId, 1200 + try)
		-- (An end channel's the walk: the other three can always be joined up.)
		local drain = if r(2) == 1 then 1 else 4
		local jam = r(3) + (if drain == 1 then 1 else 0)
		local open = {}
		for g = 1, Forge.GATES do
			open[g] = g ~= jam and r(2) == 1
		end
		local levers = {}
		for k = 1, Forge.LEVERS do
			local turns: { number } = {}
			while #turns < 2 + (k % 2) do
				local g = r(Forge.GATES)
				if g ~= jam and not table.find(turns, g) then
					table.insert(turns, g)
				end
			end
			table.sort(turns)
			levers[k] = turns
		end
		local w: Works = { drain = drain, jam = jam, open = open, levers = levers }
		local n = Forge.fewest(w)
		if n and n >= 3 then
			worksCache[userId] = w
			return w
		end
	end
	error("no works") -- (never: tests/forge tries thousands of players)
end

-- The bellows: as Tavi's needle draws them this week (3 the big one, 1 the small), "312213".
function Forge.beat(userId: number, week: number): string
	return table.concat(Eruption.beat(userId, week) :: any, "")
end

-- ---- 3. The Pour ---------------------------------------------------------------------------------------

-- Hold and the pot tips, let go and it swings back. Over its lip the metal runs: in the band and the mould
-- fills, over it and it splashes on the floor, under it and it barely trickles.
Forge.LIP = 0.22
Forge.FILL = 15 -- seconds in the band to fill it
Forge.SPILL = 3.2 -- how much on the floor before it's poured again
export type Pour = { tilt: number, turn: number, fill: number, spill: number, t: number }
function Forge.pot(): Pour
	return { tilt = 0, turn = 0, fill = 0, spill = 0, t = 0 }
end
function Forge.flow(p: Pour): number
	return math.clamp((p.tilt - Forge.LIP) / (1 - Forge.LIP), 0, 1)
end
-- The band (its foot and its head, as flow): it drifts as the mould fills, and narrows.
function Forge.band(userId: number, fill: number): (number, number)
	local mid = 0.5 + 0.2 * math.sin(fill * 11 + userId % 63 * 0.1)
	local half = 0.19 - 0.05 * fill
	return mid - half, mid + half
end
-- A moment of it: "full", "spilt" (start again) or nil.
function Forge.step(userId: number, p: Pour, hold: boolean, dt: number): string?
	p.t += dt
	p.turn += (if hold then 1.15 else -1.35) * dt
	p.turn = math.clamp(p.turn * math.exp(-1.6 * dt), -0.7, 0.55)
	p.tilt += p.turn * dt
	if p.tilt <= 0 then
		p.tilt, p.turn = 0, math.max(0, p.turn)
	elseif p.tilt >= 1 then
		p.tilt, p.turn = 1, math.min(0, p.turn)
	end
	local flow = Forge.flow(p)
	local low, high = Forge.band(userId, p.fill)
	if flow > high then
		p.spill += (0.5 + (flow - high) * 3) * dt
		p.fill += dt / Forge.FILL * 0.5
	elseif flow >= low then
		p.fill += dt / Forge.FILL
	elseif flow > 0 then
		p.fill += dt / Forge.FILL * 0.3
	end
	if p.spill >= Forge.SPILL then
		return "spilt"
	elseif p.fill >= 1 then
		p.fill = 1
		return "full"
	end
	return nil
end

return Forge
