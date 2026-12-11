--!strict
-- Car Soccer's 1 v 1 matches (2026-12-11, Kegan: "only two users can challenge at a time using
-- their cars, no other cars are allowed on the pitch during games but users are allowed to sit in
-- stands and spectate"). Plain rules, no instances: server/Soccer feeds it where everyone is and
-- acts on the events it hands back (moving cars, shutting the gates, the scoreboard). Tested by
-- tests/soccer.luau.
--
--   open       no match. Anyone can knock the ball about (practice: goals don't count). A player
--              in their car on a side's pad (shared/SoccerField.padAt) takes that side; leaving
--              the pad (or the car) gives it up.
--   countdown  both sides taken: the two cars go to kick-off, the gates shut, everyone else is
--              moved off the pitch. COUNTDOWN seconds, then
--   live       only the two players can touch the ball. First to SoccerField.WIN goals, or the
--              leader when LENGTH runs out (level = a draw). A player who leaves the game, or is
--              out of their car or off the pitch for GRACE seconds, loses.
--   over       the result shows for OVER seconds, then the gates open again.

local SoccerField = (if (getfenv(1) :: any).game
	then require((getfenv(1) :: any).game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("SoccerField"))
	else (require :: any)("./SoccerField")) :: any

local SoccerMatch = {}

SoccerMatch.COUNTDOWN = 4
SoccerMatch.LENGTH = 240 -- seconds of play at most
SoccerMatch.GRACE = 5
SoccerMatch.OVER = 7

export type Side = string -- "blue" or "orange"
export type Phase = "open" | "countdown" | "live" | "over"
-- Where a player is: in a car or not, and where on the ground.
export type Seen = { car: boolean, x: number, z: number }
export type Event = {
	kind: string, -- join, leave, countdown, cancel, start, goal, practice, finish, reset
	side: Side?,
	id: number?,
	winner: Side?, -- finish: nil = a draw
	reason: string?, -- finish: "goals", "time", "left"
}
export type Match = {
	phase: Phase,
	at: number, -- when the phase began
	blue: number?,
	orange: number?,
	score: { blue: number, orange: number },
	away: { [number]: number }, -- live: since when a player has been out of their car / off the pitch
}

local SIDES: { Side } = { "blue", "orange" }

local function other(side: Side): Side
	return if side == "blue" then "orange" else "blue"
end
SoccerMatch.other = other

function SoccerMatch.new(): Match
	return { phase = "open", at = 0, blue = nil, orange = nil, score = { blue = 0, orange = 0 }, away = {} }
end

-- The side a player is on, or nil.
function SoccerMatch.sideOf(m: Match, id: number): Side?
	if m.blue == id then
		return "blue"
	elseif m.orange == id then
		return "orange"
	end
	return nil
end

-- Whether the pitch is shut to everyone but the two players (gates barred, others moved off).
function SoccerMatch.locked(m: Match): boolean
	return m.phase == "countdown" or m.phase == "live"
end

-- Whether a player may be on the pitch right now.
function SoccerMatch.allowed(m: Match, id: number): boolean
	return not SoccerMatch.locked(m) or SoccerMatch.sideOf(m, id) ~= nil
end

-- Whether a player's knock moves the ball right now.
function SoccerMatch.canKick(m: Match, id: number): boolean
	if m.phase == "open" then
		return true
	end
	return m.phase == "live" and SoccerMatch.sideOf(m, id) ~= nil
end

-- Seconds of play left (live only).
function SoccerMatch.left(m: Match, now: number): number
	if m.phase ~= "live" then
		return SoccerMatch.LENGTH
	end
	return math.max(0, SoccerMatch.LENGTH - (now - m.at))
end

local function finish(m: Match, now: number, winner: Side?, reason: string, out: { Event })
	m.phase = "over"
	m.at = now
	m.away = {}
	table.insert(out, { kind = "finish", winner = winner, reason = reason })
end

-- Moves the match on: people is everyone in the server, by user id. Returns what happened.
function SoccerMatch.tick(m: Match, now: number, people: { [number]: Seen }): { Event }
	local out: { Event } = {}
	if m.phase == "open" then
		-- Taken sides first: give a side up when its player is gone, out of the car or off the pad.
		for _, side in SIDES do
			local id = m[side]
			if id then
				local p = people[id]
				if not p or not p.car or SoccerField.padAt(p.x, p.z) ~= side then
					m[side] = nil
					table.insert(out, { kind = "leave", side = side, id = id })
				end
			end
		end
		-- Then free sides: the first player in a car on the pad takes it (lowest id first, so it's
		-- the same every tick).
		local ids = {}
		for id in people do
			table.insert(ids, id)
		end
		table.sort(ids)
		for _, id in ids do
			local p = people[id]
			local side = if p.car then SoccerField.padAt(p.x, p.z) else nil
			if side and not m[side] and not SoccerMatch.sideOf(m, id) then
				m[side] = id
				table.insert(out, { kind = "join", side = side, id = id })
			end
		end
		if m.blue and m.orange then
			m.phase = "countdown"
			m.at = now
			m.score = { blue = 0, orange = 0 }
			m.away = {}
			table.insert(out, { kind = "countdown" })
		end
	elseif m.phase == "countdown" then
		for _, side in SIDES do
			local id = m[side]
			local p = if id then people[id] else nil
			if not p or not p.car then
				-- Called off: that side is free again; the other keeps theirs if still on the pad.
				m[side] = nil
				m.phase = "open"
				m.at = now
				table.insert(out, { kind = "cancel", side = side, id = id })
				return out
			end
		end
		if now - m.at >= SoccerMatch.COUNTDOWN then
			m.phase = "live"
			m.at = now
			table.insert(out, { kind = "start" })
		end
	elseif m.phase == "live" then
		for _, side in SIDES do
			local id = m[side] :: number
			local p = people[id]
			if not p then
				finish(m, now, other(side), "left", out)
				return out
			end
			if p.car and SoccerField.onPitch(p.x, p.z) then
				m.away[id] = nil
			else
				m.away[id] = m.away[id] or now
				if now - m.away[id] >= SoccerMatch.GRACE then
					finish(m, now, other(side), "left", out)
					return out
				end
			end
		end
		if now - m.at >= SoccerMatch.LENGTH then
			local s = m.score
			finish(m, now, if s.blue > s.orange then "blue" elseif s.orange > s.blue then "orange" else nil, "time", out)
		end
	elseif m.phase == "over" then
		if now - m.at >= SoccerMatch.OVER then
			m.phase = "open"
			m.at = now
			m.blue, m.orange = nil, nil
			m.score = { blue = 0, orange = 0 }
			table.insert(out, { kind = "reset" })
		end
	end
	return out
end

-- A ball in a goal, scoring for `side`: a goal in a live match (and the win at SoccerField.WIN),
-- or just practice.
function SoccerMatch.goal(m: Match, side: Side, now: number): { Event }
	local out: { Event } = {}
	if m.phase ~= "live" then
		table.insert(out, { kind = "practice", side = side })
		return out
	end
	m.score[side] += 1
	table.insert(out, { kind = "goal", side = side })
	if m.score[side] >= SoccerField.WIN then
		finish(m, now, side, "goals", out)
	end
	return out
end

return SoccerMatch
