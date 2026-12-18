--!strict
-- A basketball game, played out move by move from a seed (shared/HoopsLeague's games, drawn in
-- Meridian Arena by client/Arena). Plain arithmetic and its own random numbers: the same seed gives
-- the same game on every server and every screen, so nobody has to send it anywhere.
--
-- What happens is real basketball, on a court of real size (studs = metres x M):
--   - a jump ball to start; the ball brought up the floor; the offence spreads to its spots (one of
--     a few sets) and swings the ball round, cuts, a pick and roll
--   - then a three, a pull-up jumper, a drive to the rim (a layup, a dunk, a floater, or a kick-out
--     to the open shooter when help comes), a post-up hook
--   - shots go up in arcs and drop or rim out; bigs crash the boards, defenders box out, the
--     rebound is fought for; blocks, steals and fast breaks; shooting fouls, and-ones and free
--     throws with everyone on the lane
--   - four 3-minute quarters with breaks at the benches (subs in the 2nd and 4th), overtime if level,
--     then the winners celebrate, the handshake line, and off to the locker rooms
--
-- Sim.play(home, away, seed, rec) -> the game: its final score, its periods, events (play by play)
-- and, with rec, every actor's track (keyframes) and the ball's. Times are seconds from the tip
-- (the intro before it is negative). Actors: 1..8 the home roster, 9..16 the away roster, 17..19
-- the referees. A keyframe (t, x, z, act, face): there at t, doing `act` until its next keyframe
-- while moving there; face 0 = the way they're moving, -1 = the rim they attack, -2 = the ball,
-- > 0 that actor. Court space: x across (sidelines at +-HALF_W), z along (baselines at +-HALF_L),
-- y up from the floor's top, the middle of the court at 0. The home team attacks +z in the first
-- half.

local Sim = {}

local M = 2.94 -- studs per metre (a 1.8 m townsperson is 5.3 studs)
Sim.M = M
Sim.HALF_W = 7.62 * M
Sim.HALF_L = 14.325 * M
Sim.RIM_Z = Sim.HALF_L - 1.575 * M -- the rim's middle from the court's
Sim.RIM_Y = 3.05 * M
Sim.RIM_R = 0.229 * M
Sim.BOARD_Z = Sim.HALF_L - 1.22 * M
Sim.THREE_R = 7.24 * M
Sim.CORNER_X = Sim.HALF_W - 0.91 * M -- where the arc's straight sides run
Sim.LANE_HALF = 2.44 * M
Sim.FT_Z = Sim.HALF_L - 5.8 * M -- the free throw line
Sim.CIRCLE_R = 1.8 * M
Sim.BALL = 0.24 * M
Sim.FLOOR_BALL = 0.36 -- the ball's middle when it lies on the floor
-- The benches, on the -x sideline: home at -z, away at +z; the locker room tunnels behind them.
Sim.BENCH_X = -(Sim.HALF_W + 6.5)
Sim.BENCH_Z = { { -16, -4.8 }, { 4.8, 16 } }
-- (The arena's -x corners: shared/Arena cuts a tunnel through the bowl there.)
Sim.TUNNEL = { { -29.5, -51.5 }, { -29.5, 51.5 } }

Sim.Q = 180 -- a quarter (seconds, played as they come)
Sim.OT = 60
Sim.BREAK = { 15, 45, 15 } -- after Q1, at half time, after Q3
Sim.OT_BREAK = 15
Sim.MAX_OT = 2
Sim.INTRO = 30 -- the intro starts this long before the tip
Sim.OUTRO = 22 -- after the final buzzer: celebrations, the handshakes, off the court

-- How high each jumping act takes a player (studs at its top) and how long it lasts; the ball
-- leaves the hand at `rel` of the act. Client/Arena poses from the same table.
Sim.ACTS = {
	shoot = { up = 1.1, dur = 0.9, rel = 0.5 },
	three = { up = 0.9, dur = 0.95, rel = 0.5 },
	layup = { up = 2.1, dur = 0.85, rel = 0.55 },
	dunk = { up = 2.9, dur = 0.75, rel = 0.6 },
	hook = { up = 0.9, dur = 0.85, rel = 0.55 },
	floater = { up = 1.3, dur = 0.8, rel = 0.5 },
	putback = { up = 2.2, dur = 0.7, rel = 0.5 },
	heave = { up = 0.6, dur = 0.8, rel = 0.55 },
	rebound = { up = 2.1, dur = 0.8, rel = 0.5 },
	block = { up = 2.4, dur = 0.8, rel = 0.5 },
	contest = { up = 1.2, dur = 0.8, rel = 0.5 },
	tip = { up = 2.6, dur = 0.9, rel = 0.55 },
	ft = { up = 0, dur = 1.2, rel = 0.6 },
	celebrate = { up = 0.8, dur = 1.6, rel = 0 },
}

export type Player = {
	name: string,
	short: string,
	num: number,
	role: number,
	height: number,
	shoot: number,
	mid: number,
	finish: number,
	dunk: number,
	pass: number,
	def: number,
	reb: number,
	ft: number,
	skin: string,
	hair: string,
}
export type Event = { t: number, kind: string, team: number, a: number, pts: number, text: string, score: { number } }
export type Period = { n: number, start: number, stop: number, name: string }
export type Track = { t: { number }, x: { number }, z: { number }, act: { string }, face: { number } }
export type Ball = { t: number, k: string, a: number?, d: boolean?, t1: number?, p0: { number }?, p1: { number }?, h: number? }
export type Game = {
	final: { number },
	periods: { Period },
	events: { Event },
	length: number, -- the tip to the last player off the floor
	tracks: { Track },
	ball: { Ball },
	stats: { { pts: number, reb: number, ast: number, blk: number, stl: number } },
	heights: { number },
}

-- ---- Random numbers (xorshift32: the same on every Luau) ---------------------------------------

local function rngOf(seed: number): () -> number
	local s = seed % 4294967296
	if s == 0 then
		s = 2463534242
	end
	return function(): number
		s = bit32.bxor(s, bit32.lshift(s, 13))
		s = bit32.bxor(s, bit32.rshift(s, 17))
		s = bit32.bxor(s, bit32.lshift(s, 5))
		return s / 4294967296
	end
end

local function clampCourt(x: number, z: number): (number, number)
	return math.clamp(x, -Sim.HALF_W + 0.8, Sim.HALF_W - 0.8), math.clamp(z, -Sim.HALF_L + 0.8, Sim.HALF_L - 0.8)
end

local function dist(ax: number, az: number, bx: number, bz: number): number
	return math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2)
end

-- ---- The game ---------------------------------------------------------------------------------

local REFS = { 17, 18, 19 }
local REF_H = 1.82 * M

-- Offensive sets, in the attack frame (x, how far up the court toward the rim attacked): each
-- role's spot. ("three" spots are behind the arc.)
local RZ = Sim.RIM_Z
local SETS = {
	{ { 0, RZ - 24 }, { 15.5, RZ - 15 }, { -15.5, RZ - 15 }, { -19.6, RZ + 1.5 }, { 7.6, RZ - 2.5 } }, -- spread, a big on the block
	{ { 0, RZ - 24.5 }, { 19.6, RZ + 1.5 }, { -19.6, RZ + 1.5 }, { -6.8, Sim.FT_Z }, { 6.8, Sim.FT_Z } }, -- horns
	{ { 1.5, RZ - 24 }, { 19.6, RZ + 1 }, { -15.5, RZ - 15 }, { -7.8, RZ - 2 }, { 7, RZ - 10 } }, -- a big each side
	{ { -2, RZ - 24 }, { 15.5, RZ - 15 }, { -19.6, RZ + 1.5 }, { 19.6, RZ + 1.5 }, { -7.6, RZ - 2.5 } },
}

function Sim.play(home: any, away: any, seed: number, rec: boolean): Game
	local rnd = rngOf(seed)
	local teams = { home, away }
	-- Each actor's player (nil for refs), team and height (studs).
	local who: { Player? } = {}
	local teamOf: { number } = {}
	local H: { number } = {}
	for t = 1, 2 do
		for k = 1, 8 do
			local a = (t - 1) * 8 + k
			local pl = teams[t].roster[k]
			who[a] = pl
			teamOf[a] = t
			H[a] = pl.height * M
		end
	end
	for _, r in REFS do
		teamOf[r] = 0
		H[r] = REF_H
	end

	local tracks: { Track } = {}
	local pos: { { number } } = {}
	for a = 1, 19 do
		tracks[a] = { t = {}, x = {}, z = {}, act = {}, face = {} }
		pos[a] = { 0, 0 }
	end
	local ball: { Ball } = {}
	local events: { Event } = {}
	local periods: { Period } = {}
	local stats = {}
	for a = 1, 16 do
		stats[a] = { pts = 0, reb = 0, ast = 0, blk = 0, stl = 0 }
	end
	local score = { 0, 0 }
	local now = -Sim.INTRO
	local period = 0
	local pend = 0
	local holder = 17
	local lineup: { { number } } = { {}, {} }
	local onCourt: { [number]: boolean } = {}

	-- A keyframe (only recorded with rec; where actors are is always kept).
	local function key(a: number, t: number, x: number, z: number, act: string, face: number)
		pos[a] = { x, z }
		if not rec then
			return
		end
		local tr = tracks[a]
		local n = #tr.t
		if n > 0 and t - tr.t[n] < 1e-4 then
			tr.x[n], tr.z[n], tr.act[n], tr.face[n] = x, z, act, face
			return
		end
		table.insert(tr.t, t)
		table.insert(tr.x, x)
		table.insert(tr.z, z)
		table.insert(tr.act, act)
		table.insert(tr.face, face)
	end
	local function ballSeg(b: Ball)
		if not rec then
			return
		end
		local n = #ball
		-- Never back in time: something that happens to the ball while it's still in the air (a
		-- buzzer as it drops through the net) waits until it comes down.
		if n > 0 then
			local prev = ball[n]
			local free = prev.t1 or prev.t
			if b.t < free - 1e-4 then
				local late = free - b.t
				b.t = free
				if b.t1 then
					b.t1 += late
				end
			end
		end
		if n > 0 and b.t - ball[n].t < 1e-4 then
			ball[n] = b
			return
		end
		table.insert(ball, b)
	end
	local inHands = false -- (the ball's last segment: in someone's hands, or a flight)
	local function hold(a: number, dribble: boolean, at: number?)
		holder = a
		inHands = true
		ballSeg({ t = at or now, k = "hold", a = a, d = dribble })
	end
	-- Where the ball's last flight ends (kept with or without rec: plays read it).
	local lastLand: { number } = { 0, Sim.FLOOR_BALL, 0 }
	local function arc(t0: number, t1: number, p0: { number }, p1: { number }, h: number)
		lastLand = p1
		inHands = false
		ballSeg({ t = t0, k = "arc", t1 = t1, p0 = p0, p1 = p1, h = h })
	end
	local function event(kind: string, team: number, a: number, pts: number, text: string)
		table.insert(events, { t = now, kind = kind, team = team, a = a, pts = pts, text = text, score = { score[1], score[2] } })
	end

	-- Which way team t attacks this period: +1 toward +z.
	local function dirOf(t: number): number
		local d = if period <= 2 then 1 elseif period <= 4 then -1 elseif period % 2 == 1 then 1 else -1
		return if t == 1 then d else -d
	end
	-- Attack frame to court, for team t.
	local function W(t: number, x: number, zz: number): (number, number)
		local s = dirOf(t)
		return s * x, s * zz
	end
	local function rimOf(t: number): number
		return dirOf(t) * RZ
	end
	local function other(t: number): number
		return 3 - t
	end

	-- ---- Beats: everyone on the floor (and the refs) gets a keyframe at its end ------------------
	type Move = { x: number, z: number, act: string, face: number }
	local plan: { [number]: Move } = {}
	local offence = 1
	local function go(a: number, x: number, z: number, act: string, face: number?)
		plan[a] = { x = x, z = z, act = act, face = face or 0 }
	end
	local function stay(a: number, act: string, face: number?)
		local p = plan[a]
		local x, z = pos[a][1], pos[a][2]
		if p then
			x, z = p.x, p.z
		end
		plan[a] = { x = x, z = z, act = act, face = face or 0 }
	end
	local function target(a: number): (number, number)
		local p = plan[a]
		if p then
			return p.x, p.z
		end
		return pos[a][1], pos[a][2]
	end

	-- A defender's spot on their man (between him and the rim; tight on the ball).
	local function guardSpot(d: number, m: number): (number, number)
		local mx, mz = target(m)
		local rz = rimOf(offence)
		local dx, dz = 0 - mx, rz - mz
		local L = math.max(0.01, math.sqrt(dx * dx + dz * dz))
		local gap = if m == holder then math.min(3.2, L * 0.5) else math.clamp(L * 0.3, 3, 7.5)
		local x, z = mx + dx / L * gap, mz + dz / L * gap
		if m ~= holder then
			local bx, bz = target(holder)
			x += (bx - x) * 0.18
			z += (bz - z) * 0.18
		end
		return x, z
	end

	-- The refs keep up with the ball: the lead on the baseline ahead, the trail behind, the centre
	-- across the floor.
	local function refSpots()
		local bx, bz = target(holder)
		local s = dirOf(offence)
		local lx = math.clamp(bx * 0.6 + 6, -Sim.HALF_W + 4, Sim.HALF_W - 2)
		go(REFS[1], lx, s * (Sim.HALF_L + 1.6), if math.abs(bz - s * Sim.HALF_L) < 30 then "ref" else "run", -2)
		go(REFS[2], Sim.HALF_W + 1.6, math.clamp(bz - s * 10, -Sim.HALF_L, Sim.HALF_L), "ref", -2)
		go(REFS[3], -Sim.HALF_W - 1.6, math.clamp(bz + s * 6, -Sim.HALF_L + 6, Sim.HALF_L - 6), "ref", -2)
	end

	-- Who a ball flight this beat starts or ends on (their spots can't be nudged).
	local pinned: { [number]: boolean } = {}
	local REF_SPEED = 20 -- studs/s: the refs jog to keep up, never sprint across the floor
	local PLAYER_SPEED = 27 -- studs/s: a sprint (9 m/s)
	local GAP = 1.6 -- how close two players end a beat (closer only on the ball)

	local function beat(dur: number)
		if not plan[REFS[1]] then
			refSpots()
		end
		-- The refs go as far as they can in the time.
		for _, r in REFS do
			local p = plan[r]
			if p and not pinned[r] then
				local d = dist(pos[r][1], pos[r][2], p.x, p.z)
				local cap = REF_SPEED * dur
				if d > cap then
					local f = cap / d
					p.x = pos[r][1] + (p.x - pos[r][1]) * f
					p.z = pos[r][2] + (p.z - pos[r][2]) * f
				end
				if d / dur > 6 and p.act == "ref" then
					p.act = "run"
				end
			end
		end
		local def = other(offence)
		for r = 1, 5 do
			local d = lineup[def][r]
			if not plan[d] then
				local m = lineup[offence][r]
				local x, z = guardSpot(d, m)
				plan[d] = { x = x, z = z, act = if m == holder then "guard" else "def", face = m }
			end
			local o = lineup[offence][r]
			if not plan[o] then
				plan[o] = { x = pos[o][1], z = pos[o][2], act = "idle", face = -1 }
			end
		end
		-- Defenders (and anyone else off the ball) run no faster than a sprint.
		for a, p in plan do
			if a <= 16 and not pinned[a] and a ~= holder then
				local d = dist(pos[a][1], pos[a][2], p.x, p.z)
				local cap = PLAYER_SPEED * dur
				if d > cap then
					local f = cap / d
					p.x = pos[a][1] + (p.x - pos[a][1]) * f
					p.z = pos[a][2] + (p.z - pos[a][2]) * f
				end
			end
		end
		-- Nobody ends a beat inside anyone else: nudge pairs apart (the ball's people stay put).
		local ids = {}
		for a in plan do
			table.insert(ids, a)
		end
		table.sort(ids)
		local tight = { guard = true, block = true, contest = true, rebound = true, tip = true }
		for _ = 1, 4 do
			for i = 1, #ids do
				for j = i + 1, #ids do
					local a, b = ids[i], ids[j]
					local pa, pb = plan[a], plan[b]
					local gap = if tight[pa.act] or tight[pb.act] then 1.2 else GAP
					local dx, dz = pb.x - pa.x, pb.z - pa.z
					local L = math.sqrt(dx * dx + dz * dz)
					if L < gap then
						local wa = if pinned[a] or a == holder then 0 else 1
						local wb = if pinned[b] or b == holder then 0 else 1
						if wa + wb > 0 then
							if L < 1e-3 then
								dx, dz, L = (if a < b then 1 else -1), 0, 1
							end
							local push = (gap - L) / (wa + wb)
							pa.x, pa.z = pa.x - dx / L * push * wa, pa.z - dz / L * push * wa
							pb.x, pb.z = pb.x + dx / L * push * wb, pb.z + dz / L * push * wb
						end
					end
				end
			end
		end
		for a, p in plan do
			key(a, now, pos[a][1], pos[a][2], p.act, p.face)
			key(a, now + dur, p.x, p.z, "idle", p.face)
		end
		now += dur
		table.clear(plan)
		table.clear(pinned)
	end
	-- How long a beat needs so nobody planned runs faster than `speed`.
	local function need(speed: number, min: number): number
		local most = 0
		for a, p in plan do
			if a <= 16 then
				most = math.max(most, dist(pos[a][1], pos[a][2], p.x, p.z))
			end
		end
		return math.max(min, most / speed)
	end

	local function hand(a: number): { number }
		pinned[a] = true
		local x, z = target(a)
		return { x, H[a] * 0.62, z }
	end

	-- The ball tossed over to actor r from wherever it is (its holder's hands, or where its last
	-- flight came down), caught at `at`: never a jump into their hands. (Reads no one's plan
	-- and pins nobody, so the game's plays are just as they were.)
	local function tossTo(r: number, t0: number)
		if holder == r then
			return
		end
		local from: { number }
		if inHands and holder then
			local hx, hz = target(holder)
			from = { hx, H[holder] * 0.62, hz }
		else
			from = { lastLand[1], lastLand[2], lastLand[3] }
		end
		local keep = lastLand
		local rx, rz = target(r)
		-- (A firm two-handed toss: ~30 studs/s, a little arc.)
		local at = t0 + math.clamp(dist(from[1], from[3], rx, rz) / 30, 0.45, 1.3)
		ballSeg({ t = t0, k = "arc", t1 = at, p0 = from, p1 = { rx, H[r] * 0.62, rz }, h = 0.8 })
		lastLand = keep
		hold(r, false, at)
	end

	-- Is (x, z) a three for team t?
	local function isThree(t: number, x: number, z: number): boolean
		local rz = rimOf(t)
		return dist(x, z, 0, rz) > Sim.THREE_R + 0.3 or (math.abs(x) > Sim.CORNER_X - 0.2 and math.abs(z) > Sim.HALF_L - 14.2)
	end

	-- The defender nearest (x, z) of team t (ignoring `but`).
	local function nearest(t: number, x: number, z: number, but: number?): (number, number)
		local best, bd = lineup[t][1], math.huge
		for _, a in lineup[t] do
			if a ~= but then
				local ax, az = target(a)
				local d = dist(ax, az, x, z)
				if d < bd then
					best, bd = a, d
				end
			end
		end
		return best, bd
	end
	local function pl(a: number): Player
		return who[a] :: Player
	end
	local function roleOf(a: number): number
		for r = 1, 5 do
			if lineup[teamOf[a]][r] == a then
				return r
			end
		end
		return 1
	end

	-- ---- Scoring -------------------------------------------------------------------------------

	local lastPasser: number? = nil
	local function scored(a: number, pts: number, text: string)
		local t = teamOf[a]
		score[t] += pts
		stats[a].pts += pts
		if lastPasser and teamOf[lastPasser] == t and lastPasser ~= a and pts >= 2 then
			stats[lastPasser].ast += 1
		end
		event("score", t, a, pts, text)
	end

	-- The ball drops through the net at team t's rim and bounces under it; then `taker` (if any)
	-- picks it up.
	local function throughNet(t: number, at: number)
		local rz = rimOf(t)
		local s = dirOf(t)
		local floor = Sim.FLOOR_BALL
		arc(at, at + 0.42, { 0, Sim.RIM_Y, rz }, { 0.4, floor, rz - s * 0.6 }, 0)
		arc(at + 0.42, at + 0.9, { 0.4, floor, rz - s * 0.6 }, { 1.2, floor, rz - s * 2.4 }, 1.8)
		arc(at + 0.9, at + 1.25, { 1.2, floor, rz - s * 2.4 }, { 1.8, floor, rz - s * 3.6 }, 0.7)
	end

	-- ---- Free throws ---------------------------------------------------------------------------

	-- Shooter `a` (team t) takes n free throws at t's rim. Returns whether the last went in.
	local function freeThrows(a: number, n: number): boolean
		local t = teamOf[a]
		local d = other(t)
		local s = dirOf(t)
		local rz = rimOf(t)
		-- Everyone to their places: the lane (defence nearest the rim), the rest back past the arc.
		local laneZ = { RZ - 2.2, RZ - 5.4, RZ - 8.6 }
		local fx, fz = W(t, 0, Sim.FT_Z - 1)
		go(a, fx, fz, "walk", -1)
		local lo, ld = 1, 1
		for r = 1, 5 do
			local o = lineup[t][r]
			if o ~= a then
				if r >= 4 and lo <= 2 then
					local x, z = W(t, (if lo == 1 then 1 else -1) * (Sim.LANE_HALF + 1), laneZ[2])
					go(o, x, z, "walk", -1)
					lo += 1
				else
					local x, z = W(t, (r - 2.5) * 7, Sim.FT_Z - 9)
					go(o, x, z, "walk", -1)
				end
			end
			local dd = lineup[d][r]
			if ld <= 3 and r >= 3 then
				local side = if ld == 1 then 1 elseif ld == 2 then -1 else 1
				local zz = if ld <= 2 then laneZ[1] else laneZ[3]
				local x, z = W(t, side * (Sim.LANE_HALF + 1), zz)
				go(dd, x, z, "walk", -1)
				ld += 1
			else
				local x, z = W(t, (r - 1.5) * 6, Sim.FT_Z - 11)
				go(dd, x, z, "walk", -1)
			end
		end
		go(REFS[1], s * -4, s * (Sim.HALF_L + 1.6), "ref", -2)
		go(REFS[2], Sim.HALF_W + 1.6, rz - s * 16, "ref", -2)
		go(REFS[3], -Sim.HALF_W - 1.6, rz - s * 16, "ref", -2)
		beat(need(7, 2.4))
		-- The ref gathers the ball.
		arc(now - 0.8, now - 0.2, lastLand, hand(REFS[1]), 1.2)
		hold(REFS[1], false, now - 0.2)
		local made = false
		for k = 1, n do
			-- The ref bounces it to the shooter; he sets, shoots.
			local p0 = hand(REFS[1])
			arc(now, now + 0.7, p0, hand(a), 0.4)
			hold(a, false, now + 0.7)
			stay(a, "ftset", -1)
			beat(1.1)
			local A = Sim.ACTS.ft
			local rel = now + A.dur * A.rel
			made = rnd() < 0.5 + 0.38 * pl(a).ft
			stay(a, "ft", -1)
			if k == n and not made then
				-- Live: the lane comes in on the release.
				for r = 1, 5 do
					local dd = lineup[d][r]
					local px, pz = target(dd)
					go(dd, px * 0.85, pz + (rz - pz) * 0.18, "box", -2)
				end
			end
			local land = rel + 0.95
			arc(rel, land, { fx, H[a] * 1.05, fz }, { 0, Sim.RIM_Y + (if made then 0 else 0.2), rz - s * (if made then 0 else Sim.RIM_R) }, 3.2)
			beat(land - now)
			if made then
				score[t] += 1
				stats[a].pts += 1
				event("ft", t, a, 1, "FREE THROW")
				throughNet(t, now)
				if k < n then
					tossTo(REFS[1], now + 0.65)
					beat(1.3)
				end
			elseif k < n then
				event("ftmiss", t, a, 0, "")
				local p = { 0.8, Sim.FLOOR_BALL, rz - s * 3 }
				arc(now, now + 0.6, { 0, Sim.RIM_Y, rz - s * Sim.RIM_R }, p, 1.5)
				tossTo(REFS[1], now + 0.7)
				beat(1.3)
			end
		end
		return made
	end

	-- ---- Shots ---------------------------------------------------------------------------------

	type Shot = { made: boolean, fouled: boolean, blocked: boolean, by: number? }
	local SHOT_TEXT = { three = "THREE!", shoot = "JUMPER", layup = "LAYUP", dunk = "DUNK!", hook = "HOOK SHOT", floater = "FLOATER", putback = "PUTBACK!", heave = "FROM DOWNTOWN!" }

	-- Shooter a takes a `kind` shot from where he is (team t's rim). Returns what happened; the
	-- ball ends at rest under the net (made), loose (missed: the caller rebounds) or with the
	-- free throws taken.
	local function shoot(a: number, kind: string): (string, number?)
		local t = teamOf[a]
		local d = other(t)
		local s = dirOf(t)
		local rz = rimOf(t)
		local sx, sz = target(a)
		local range = dist(sx, sz, 0, rz)
		local three = kind == "three" or kind == "heave"
		local me = pl(a)
		-- The closest defender contests.
		local cd, cdist = nearest(d, sx, sz)
		local cpl = pl(cd)
		local contest = math.clamp(1 - (cdist - 2) / 7, 0, 1)
		local tall = (H[cd] - H[a]) / M -- metres taller than the shooter
		-- The odds.
		local rating = if three then me.shoot elseif kind == "shoot" then me.mid elseif kind == "hook" or kind == "floater" then me.mid * 0.5 + me.finish * 0.5 else me.finish
		local base = ({ three = 0.27, shoot = 0.34, layup = 0.5, dunk = 0.9, hook = 0.4, floater = 0.38, putback = 0.52, heave = 0.04 } :: any)[kind] :: number
		local p = base + (if kind == "heave" then 0 else 0.22 * rating) - contest * (if kind == "dunk" then 0.05 else 0.11)
		local inside = kind == "layup" or kind == "dunk" or kind == "putback" or kind == "floater" or kind == "hook"
		local blockP = if inside then (0.05 + 0.08 * cpl.def + 0.08 * math.max(0, tall)) * contest else 0.012 * contest
		local foulP = if inside then 0.11 else (if kind == "heave" then 0 else 0.035)
		local rBlock, rMake, rFoul = rnd(), rnd(), rnd()
		local blocked = rBlock < blockP
		local made = not blocked and rMake < p
		local fouled = rFoul < foulP

		local A = Sim.ACTS[kind] or Sim.ACTS.shoot
		local rel = now + A.dur * A.rel
		local top = H[a] * 1.12 + A.up
		-- The defender goes up with him (a block try on drives).
		local cx, cz = target(cd)
		local tx, tz = sx + (cx - sx) * 0.4, sz + (cz - sz) * 0.4
		if dist(tx, tz, sx, sz) < 1.6 then
			tx, tz = sx + (0 - sx) * 0.1, sz + (rz - sz) * 0.1
		end
		go(cd, tx, tz, if inside then "block" else "contest", a)
		stay(a, if kind == "putback" then "putback" else kind, -1)
		-- Off the ball: bigs head for the glass (not on a dunk), the others hold.
		if kind ~= "dunk" then
			for r = 4, 5 do
				local o = lineup[t][r]
				if o ~= a then
					local ox, oz = target(o)
					local nx, nz = W(t, (if ox * s > 0 then 1 else -1) * 5.5, RZ - 5)
					go(o, ox + (nx - ox) * 0.6, oz + (nz - oz) * 0.6, "run", -2)
				end
			end
		end
		lastPasser = if kind == "putback" then nil else lastPasser
		if blocked then
			-- Swatted at the release: out to the side, loose.
			beat(rel - now)
			stats[cd].blk += 1
			event("block", d, cd, 0, "BLOCKED!")
			local bx, bz = clampCourt(sx + (rnd() - 0.5) * 18, sz - s * (6 + rnd() * 8))
			arc(now, now + 0.75, { sx, top, sz }, { bx, Sim.FLOOR_BALL, bz }, 2.5)
			stay(a, "idle", -2)
			beat(A.dur * (1 - A.rel))
			return "loose", nil
		end
		-- The ball's flight: a dunk is pushed down through, a layup kissed off the glass, the rest
		-- arc in.
		local flight = if kind == "dunk" then 0.15 elseif kind == "layup" or kind == "putback" then 0.42 else 0.6 + range / 38
		local peak = if kind == "dunk" then 0 elseif kind == "layup" or kind == "putback" then 1.4 else 3 + range * 0.12
		if kind == "heave" then
			peak = 10
		end
		local land = rel + flight
		local rimX, rimZ = 0, rz
		if not made then
			-- Rims out: off the front or back iron.
			local side = if rnd() < 0.55 then -1 else 1
			rimX = (rnd() - 0.5) * Sim.RIM_R
			rimZ = rz + s * side * Sim.RIM_R
		end
		arc(rel, land, { sx, top, sz }, { rimX, Sim.RIM_Y + (if made then 0 else 0.15), rimZ }, peak)
		beat(math.max(0.2, A.dur - (now - (rel - A.dur * A.rel))))
		-- Shooter lands; the rest box out while it's in the air.
		local def = d
		for r = 1, 5 do
			local dd = lineup[def][r]
			local m = lineup[t][r]
			local mx, mz = target(m)
			if dist(mx, mz, 0, rz) < 20 and not made then
				go(dd, mx + (0 - mx) * 0.18, mz + (rz - mz) * 0.22, "box", -2)
			end
		end
		if land > now then
			stay(a, if made and (kind == "three" or kind == "dunk" or kind == "heave") then "celebrate" else "idle", -2)
			if kind == "dunk" and made then
				stay(a, "hang", -1)
			end
			beat(land - now)
		end
		if made then
			local pts = if three then 3 else 2
			local text = SHOT_TEXT[kind] or "BUCKET"
			if fouled then
				text = "AND ONE!"
			end
			scored(a, pts, text)
			throughNet(t, now)
			if kind == "dunk" then
				stay(a, "hang", -1)
				beat(0.45)
			end
			if fouled then
				event("foul", d, cd, 0, "FOUL")
				local last = freeThrows(a, 1)
				if not last then
					return "miss", nil
				end
			end
			return "made", nil
		end
		if fouled then
			event("foul", d, cd, 0, "FOUL")
			local last = freeThrows(a, if three then 3 else 2)
			if not last then
				return "miss", nil
			end
			return "made", nil
		end
		event("miss", t, a, 0, kind)
		return "miss", nil
	end

	-- ---- Rebounds ------------------------------------------------------------------------------

	-- The ball comes off the rim (or lies loose): who gets it. Returns the rebounder.
	local function rebound(t: number, loose: boolean): number
		local rz = rimOf(t)
		local s = dirOf(t)
		local x, z
		local land: number
		if loose then
			-- (It's already on its way to the floor: the last arc's end.)
			x, z = lastLand[1], lastLand[3]
			land = now + 0.5
		else
			local long = rnd() < 0.18
			local ang = (rnd() - 0.5) * 2.6
			local r = if long then 12 + rnd() * 7 else 3 + rnd() * 7
			x, z = clampCourt(math.sin(ang) * r, rz - s * math.cos(ang) * r)
			land = now + 0.8 + r * 0.02
			arc(now, land, lastLand, { x, H[1] * 1.25, z }, 2.6 + r * 0.08)
		end
		-- Everyone near goes for it; weights favour the defence (boxed out) and the bigs.
		local best, bw = lineup[1][1], -1
		local cands = {}
		for tt = 1, 2 do
			for r = 1, 5 do
				local a = lineup[tt][r]
				local ax, az = target(a)
				local dd = dist(ax, az, x, z)
				local w = (0.25 + pl(a).reb) * (if tt == t then 1 else 2.7) / (1 + dd * 0.35) * (0.6 + rnd() * 0.8)
				table.insert(cands, { a = a, d = dd })
				if w > bw then
					best, bw = a, w
				end
			end
		end
		-- The winner gets to the spot; the nearest others close in.
		for _, c in cands do
			if c.a == best then
				go(c.a, x, z, "run", -2)
			elseif c.d < 12 then
				local ax, az = target(c.a)
				go(c.a, ax + (x - ax) * 0.45, az + (z - az) * 0.45, "run", -2)
			end
		end
		beat(math.max(0.3, land - now - 0.35))
		stay(best, if loose then "scoop" else "rebound", -2)
		beat(0.5)
		hold(best, false, now - (if loose then 0.1 else 0.2))
		stats[best].reb += 1
		lastPasser = nil
		return best
	end

	-- ---- Possessions ---------------------------------------------------------------------------

	local function left(): number
		return pend - now
	end

	-- Moves team t's five (but the holder) to set `set`'s spots (attack frame), with a touch of
	-- jitter; the holder to his own spot dribbling.
	local function toSpots(t: number, set: { { number } }, act: string)
		for r = 1, 5 do
			local a = lineup[t][r]
			local sp = set[r]
			local x, z = W(t, sp[1] + (rnd() - 0.5) * 2, sp[2] + (rnd() - 0.5) * 2)
			go(a, x, z, if a == holder then "dribble" else act, if a == holder then -1 else -2)
		end
	end

	-- A pass from `from` to `to`, who's heading for (tx, tz) this beat.
	local function pass(from: number, to: number, dur: number)
		stay(from, "pass", to)
		local p0 = hand(from)
		local p1 = hand(to)
		local d = dist(p0[1], p0[3], p1[1], p1[3])
		arc(now + 0.12, now + dur, p0, p1, 0.4 + d * 0.015)
		hold(to, false, now + dur)
		lastPasser = from
	end

	-- A steal: the defender jumps the pass or pokes the dribble; returns the thief.
	local function stolen(t: number, chance: number): number?
		if rnd() >= chance then
			return nil
		end
		local d = other(t)
		local hx, hz = target(holder)
		local thief = nearest(d, hx, hz)
		return thief
	end

	local playFrom: (t: number, how: string, extra: number?) -> ()

	-- Off the ball, the others shuffle (a step or two) so it's never a still life.
	local function shuffle(t: number)
		for r = 1, 5 do
			local a = lineup[t][r]
			if a ~= holder and not plan[a] then
				local x, z = target(a)
				local nx, nz = clampCourt(x + (rnd() - 0.5) * 4, z + (rnd() - 0.5) * 3)
				go(a, nx, nz, "run", -2)
			end
		end
	end

	-- A fast break: team t has it near its own end (or wherever): the holder pushes it up, the
	-- wings run ahead; finish at the rim (or a pass ahead for the dunk).
	local function fastBreak(t: number): string
		local s = dirOf(t)
		local rz = rimOf(t)
		local hx, hz = target(holder)
		-- Up to the other end's top of the arc / the lanes.
		local mates = {}
		for r = 1, 5 do
			local a = lineup[t][r]
			if a ~= holder then
				table.insert(mates, a)
			end
		end
		local lead = mates[1]
		-- The quickest wing out.
		for _, m in mates do
			if pl(m).role == 2 or pl(m).role == 3 then
				lead = m
				break
			end
		end
		local mx, mz = W(t, 0, RZ - 14)
		go(holder, hx + (mx - hx) * 0.55, hz + (mz - hz) * 0.55, "dribble", -1)
		local lx, lz = W(t, (if hx * s > 0 then -1 else 1) * 10, RZ - 12)
		go(lead, lx, lz, "sprint", -1)
		for k, m in mates do
			if m ~= lead then
				local x, z = W(t, (k - 2.5) * 9, RZ - 30 - k * 3)
				go(m, x, z, "run", -1)
			end
		end
		-- The defence sprints back.
		local d = other(t)
		for r = 1, 5 do
			local dd = lineup[d][r]
			local x, z = target(dd)
			go(dd, x * 0.6, z + (rz - z) * 0.5, "sprint", -1)
		end
		beat(need(24, 1.4))
		if left() < 2.5 then
			return "clock"
		end
		local finisher = holder
		if rnd() < 0.4 then
			-- Ahead to the runner, in stride.
			local fx, fz = W(t, (if lx * s > 0 then 1 else -1) * 4, RZ - 5)
			go(lead, fx, fz, "sprint", -1)
			pass(holder, lead, 0.55)
			beat(0.55)
			finisher = lead
		else
			local fx, fz = W(t, (rnd() - 0.5) * 4, RZ - 5)
			go(holder, fx, fz, "dribble", -1)
			beat(need(22, 0.8))
		end
		local me = pl(finisher)
		local kind = if rnd() < me.dunk * 0.45 then "dunk" else "layup"
		local ex, ez = W(t, (rnd() - 0.5) * 2, RZ - (if kind == "dunk" then 1.2 else 2.2))
		go(finisher, ex, ez, kind, -1)
		local r = shoot(finisher, kind)
		return r
	end

	-- Drive: the holder takes it to the rim; returns the shot's result (or "kick" to a shooter).
	local function drive(t: number): string
		local s = dirOf(t)
		local rz = rimOf(t)
		local a = holder
		local me = pl(a)
		local hx, hz = target(a)
		-- The lane: from where he is toward the rim, finishing 3 studs off it.
		local dx, dz = 0 - hx, rz - hz
		local L = math.max(1, math.sqrt(dx * dx + dz * dz))
		local midx, midz = hx + dx / L * (L * 0.5), hz + dz / L * (L * 0.5)
		go(a, midx, midz, "dribble", -1)
		-- His man is a step behind him.
		local def = other(t)
		local myMan = lineup[def][roleOf(a)]
		go(myMan, midx - dx / L * 2 + dz / L * 2, midz - dz / L * 2 - dx / L * 2, "slide", a)
		shuffle(t)
		beat(need(20, 0.7))
		local thief = stolen(t, 0.02 + 0.025 * pl(myMan).def)
		if thief then
			stats[thief].stl += 1
			event("steal", def, thief, 0, "STEAL!")
			hold(thief, true)
			return "steal"
		end
		-- Help comes from the nearest other defender: if he leaves a shooter open, maybe kick it.
		local helper, hd = nearest(def, 0, rz - s * 6, myMan)
		local open: number? = nil
		local mates = lineup[t]
		for r = 1, 5 do
			local m = mates[r]
			if m ~= a and lineup[def][r] == helper then
				local x, z = target(m)
				if isThree(t, x, z) then
					open = m
				end
			end
		end
		local fx, fz = hx + dx / L * (L - 3.4), hz + dz / L * (L - 3.4)
		local hx2, hz2 = fx + (0 - fx) * 0.2, fz - s * 2.4
		go(helper, hx2, hz2, "slide", a)
		if open and rnd() < 0.42 + me.pass * 0.25 then
			-- Jump, kick it out, and the shooter lets it fly.
			go(a, fx + (midx - fx) * 0.5, fz + (midz - fz) * 0.5, "dribble", -1)
			beat(0.45)
			local ox, oz = target(open)
			stay(open, "idle", a)
			pass(a, open, 0.55 + dist(ox, oz, fx, fz) / 60)
			-- His man scrambles back out.
			local oman = lineup[def][roleOf(open)]
			go(oman, ox + (0 - ox) * 0.15, oz + (rz - oz) * 0.15, "run", open)
			beat(0.55 + dist(ox, oz, fx, fz) / 60)
			return shoot(open, "three")
		end
		-- Finish.
		local kind
		if me.dunk > 0.45 and rnd() < me.dunk * (if hd > 6 then 0.4 else 0.18) then
			kind = "dunk"
		elseif hd < 4 and rnd() < 0.4 then
			kind = "floater"
		else
			kind = "layup"
		end
		local reach = if kind == "dunk" then 1.3 elseif kind == "floater" then 6 else 2.4
		local ex, ez = (fx / math.max(0.01, math.abs(fx))) * math.min(math.abs(fx), 2.5), rz - s * reach
		if math.abs(fx) < 0.01 then
			ex = 0
		end
		go(a, ex, ez, kind, -1)
		return shoot(a, kind)
	end

	-- Pull-up: a dribble or two toward the elbow, and up.
	local function pullUp(t: number): string
		local a = holder
		local hx, hz = target(a)
		local rz = rimOf(t)
		local tx, tz = hx + (0 - hx) * 0.35, hz + (rz - hz) * 0.3
		go(a, tx, tz, "dribble", -1)
		shuffle(t)
		beat(need(16, 0.7))
		return shoot(a, if isThree(t, tx, tz) then "three" else "shoot")
	end

	-- Post-up: the big backs his man down, then a hook (or spins to the rim).
	local function postUp(t: number): string
		local a = holder
		local s = dirOf(t)
		local rz = rimOf(t)
		local hx, hz = target(a)
		local def = other(t)
		local man = lineup[def][roleOf(a)]
		local tx, tz = hx * 0.75, hz + (rz - hz) * 0.25
		go(a, tx, tz, "post", -1)
		go(man, tx + (0 - tx) * 0.12, tz + s * 1.6, "def", a)
		shuffle(t)
		beat(1.3)
		if rnd() < 0.35 then
			go(a, tx * 0.3, rz - s * 2.2, if pl(a).dunk > 0.6 and rnd() < 0.3 then "dunk" else "layup", -1)
			local kind = plan[a].act
			return shoot(a, kind)
		end
		return shoot(a, "hook")
	end

	-- The half-court offence: spots, swings, cuts, maybe a pick and roll, then the shot.
	local function halfCourt(t: number, passes: number): string
		local s = dirOf(t)
		local rz = rimOf(t)
		local set = SETS[math.floor(rnd() * #SETS) + 1]
		toSpots(t, set, "run")
		beat(need(15, 1.6))
		local swung = 0
		local pnr = false
		while true do
			if left() < 5 then
				-- The clock: let it fly from wherever.
				local hx, hz = target(holder)
				local far = dist(hx, hz, 0, rz) > 36
				return shoot(holder, if far then "heave" elseif isThree(t, hx, hz) then "three" else "shoot")
			end
			local a = holder
			local me = pl(a)
			local hx, hz = target(a)
			local three = isThree(t, hx, hz)
			local role = roleOf(a)
			local nearRim = dist(hx, hz, 0, rz) < 12
			-- What he'd like to do.
			local wThree = if three then me.shoot * 1.7 * (if swung == 0 then 0.6 else 1) else 0
			local wMid = (if three then 0.3 else 0.9) * me.mid
			local wDrive = (me.finish + me.dunk) * 0.32
			local wPost = if nearRim and role >= 4 then 1.3 else 0
			local wPass = if swung < passes then 1.3 else 0.25
			local wPnr = if not pnr and role == 1 and swung <= 1 then 0.6 else 0
			local total = wThree + wMid + wDrive + wPost + wPass + wPnr
			local r = rnd() * total
			if r < wPass then
				-- Swing it to a teammate; the others relocate.
				local opts = {}
				for k = 1, 5 do
					local m = lineup[t][k]
					if m ~= a then
						table.insert(opts, m)
					end
				end
				local to = opts[math.floor(rnd() * #opts) + 1]
				-- Sometimes a cutter first: through the lane and out the other side.
				if rnd() < 0.25 then
					local cutter = opts[math.floor(rnd() * #opts) + 1]
					if cutter ~= to then
						local cx, cz = target(cutter)
						local ox, oz = W(t, -cx * s * 0.9 + (rnd() - 0.5) * 3, RZ - 3)
						go(cutter, ox, oz, "run", -2)
						go(cutter, ox, oz, "run", -2)
						local back = { -cx * s, 0 }
						back[2] = if math.abs(cx) > 14 then RZ + 1 else RZ - 15
						local bx, bz = W(t, back[1], back[2])
						beat(need(16, 0.9))
						go(cutter, bx, bz, "run", -2)
					end
				end
				local tx, tz = target(to)
				local thief = stolen(t, 0.012 + 0.03 * pl(lineup[other(t)][roleOf(to)]).def * (dist(hx, hz, tx, tz) / 30))
				shuffle(t)
				local dur = 0.45 + dist(hx, hz, tx, tz) / 55
				if thief then
					-- Picked off.
					local ix, iz = hx + (tx - hx) * 0.55, hz + (tz - hz) * 0.55
					go(thief, ix, iz, "sprint", -2)
					stay(a, "pass", to)
					arc(now + 0.12, now + dur * 0.6, hand(a), { ix, H[thief] * 0.62, iz }, 0.3)
					hold(thief, true, now + dur * 0.6)
					beat(dur)
					stats[thief].stl += 1
					event("steal", other(t), thief, 0, "STEAL!")
					return "steal"
				end
				pass(a, to, dur)
				beat(dur)
				swung += 1
			elseif r < wPass + wPnr then
				-- Pick and roll: the centre comes up to screen, the guard comes off it, the big
				-- rolls to the rim.
				pnr = true
				local c = lineup[t][5]
				local sx, sz = hx + (rnd() < 0.5 and 3 or -3), hz + (rz - hz) / math.max(1, math.abs(rz - hz)) * 2.2
				go(c, sx, sz, "run", -2)
				stay(a, "dribble", -1)
				beat(need(14, 1.0))
				stay(c, "screen", -2)
				local ux, uz = hx + (sx - hx) * 2.2, hz + (rz - hz) * 0.35
				go(a, ux, uz, "dribble", -1)
				beat(0.9)
				go(c, (rnd() - 0.5) * 4, rz - s * 5, "run", -1)
				beat(0.8)
				local roll = rnd()
				if roll < 0.35 then
					-- Hit the roller.
					local cx, cz = target(c)
					go(c, cx * 0.5, rz - s * 2, "run", -1)
					pass(a, c, 0.5)
					beat(0.5)
					local kind = if pl(c).dunk > 0.5 and rnd() < 0.45 then "dunk" else "layup"
					go(c, 0, rz - s * (if kind == "dunk" then 1.2 else 2.3), kind, -1)
					return shoot(c, kind)
				elseif roll < 0.65 then
					return shoot(a, if isThree(t, ux, uz) then "three" else "shoot")
				end
				return drive(t)
			elseif r < wPass + wPnr + wPost then
				return postUp(t)
			elseif r < wPass + wPnr + wPost + wThree then
				stay(a, "idle", -1)
				beat(0.25)
				return shoot(a, "three")
			elseif r < wPass + wPnr + wPost + wThree + wMid then
				return pullUp(t)
			else
				return drive(t)
			end
		end
	end

	-- Bring it up: from an inbound under the other rim, an outlet, or wherever the holder is.
	local function bringUp(t: number)
		local s = dirOf(t)
		local hx, hz = target(holder)
		-- Up past half court, toward the top of the arc.
		local tx, tz = W(t, (rnd() - 0.5) * 8, RZ - 30)
		go(holder, tx, tz, "dribble", -1)
		for r = 1, 5 do
			local a = lineup[t][r]
			if a ~= holder then
				local x, z = target(a)
				local nx, nz = W(t, x * s * 0.8, RZ - 22 + (r - 3) * 4)
				go(a, nx, nz, "run", -1)
			end
		end
		local d = other(t)
		for r = 1, 5 do
			local dd = lineup[d][r]
			local x, z = target(dd)
			local nx, nz = W(t, x * s * 0.7, RZ - 16 - r)
			go(dd, nx, nz, "run", -2)
		end
		local L = dist(hx, hz, tx, tz)
		beat(math.max(1.6, L / 13))
	end

	-- After a basket: team t inbounds under the other rim (where it was scored on).
	local function inbound(t: number)
		local s = dirOf(t)
		local inb = lineup[t][4]
		local pg = lineup[t][1]
		local bx, bz = W(t, 3.5, -(Sim.HALF_L + 1.4))
		local px, pz = W(t, -5, -RZ + 6)
		go(inb, bx, bz, "run", -2)
		go(pg, px, pz, "run", -2)
		-- The scorers get back.
		local d = other(t)
		for r = 1, 5 do
			local dd = lineup[d][r]
			local x, z = target(dd)
			go(dd, x * 0.8, z * 0.6 + s * 10 * 0.4, "run", -2)
		end
		for r = 2, 5 do
			local a = lineup[t][r]
			if a ~= inb then
				local x, z = target(a)
				go(a, x * 0.8, z * 0.5, "run", -1)
			end
		end
		beat(need(16, 1.3))
		-- Picks it up off the floor and passes it in.
		arc(now - 0.05, now + 0.3, lastLand, hand(inb), 0.6)
		hold(inb, false, now + 0.3)
		stay(inb, "inbound", pg)
		beat(0.55)
		pass(inb, pg, 0.55)
		local ix, iz = W(t, 2, -RZ + 3)
		go(inb, ix, iz, "run", -1)
		beat(0.55)
		hold(pg, true)
	end

	-- Plays from team t having the ball (`how`: "inbound" after a basket, "board" a defensive
	-- rebound, "steal", "period" a period's start) until it changes hands or the period ends.
	playFrom = function(t: number, how: string)
		while left() > 1.2 do
			offence = t
			if how == "inbound" then
				inbound(t)
			end
			local result
			if (how == "steal" or (how == "board" and rnd() < 0.25)) and left() > 6 then
				result = fastBreak(t)
			else
				if how ~= "period" then
					bringUp(t)
				end
				if left() <= 1.2 then
					break
				end
				result = halfCourt(t, math.floor(rnd() * 3) + 1)
			end
			if result == "made" then
				t = other(t)
				how = "inbound"
			elseif result == "steal" then
				t = teamOf[holder]
				how = "steal"
			elseif result == "miss" or result == "loose" then
				offence = t
				local rb = rebound(t, result == "loose")
				local rt = teamOf[rb]
				if rt == t then
					-- Offensive board: a putback if he's right there, else reset.
					local x, z = target(rb)
					if dist(x, z, 0, rimOf(t)) < 7 and rnd() < 0.55 and left() > 2 then
						local r2 = shoot(rb, "putback")
						if r2 == "made" then
							t = other(t)
							how = "inbound"
						elseif r2 == "miss" or r2 == "loose" then
							how = "rebound"
							-- One more scramble.
							local rb2 = rebound(t, r2 == "loose")
							t = teamOf[rb2]
							how = if t == offence then "reset" else "board"
						end
					else
						how = "reset"
					end
					if how == "reset" then
						-- Out to the point; run it again.
						local pg = lineup[t][1]
						if pg ~= holder then
							local px, pz = W(t, 0, RZ - 24)
							go(pg, px, pz, "run", -1)
							pass(holder, pg, 0.7)
							beat(0.7)
						end
						how = "period"
					end
				else
					t = rt
					how = "board"
				end
			elseif result == "clock" then
				break
			end
		end
		-- Run out the clock where they are.
		if pend > now then
			stay(holder, "dribble", -1)
			beat(pend - now)
		end
	end

	-- ---- Periods, benches, the intro and the outro ---------------------------------------------

	-- Which of the 8 chairs each player has: the three on the bench at once (6-8 in the 1st and
	-- 3rd, 1, 3, 4 in the 2nd and 4th) a chair apart, so they never sit shoulder to shoulder.
	local CHAIR = { 1, 6, 3, 5, 7, 0, 2, 4 }
	local function benchSeat(a: number): (number, number)
		local t = teamOf[a]
		local k = CHAIR[(a - 1) % 8 + 1]
		local z0, z1 = Sim.BENCH_Z[t][1], Sim.BENCH_Z[t][2]
		return Sim.BENCH_X, z0 + (z1 - z0) * k / 7
	end
	-- Lineups by period: the starters, with the bench's three on in the 2nd and 4th.
	local function lineupFor(t: number, p: number): { number }
		local base = (t - 1) * 8
		if p == 2 or p == 4 then
			return { base + 6, base + 2, base + 7, base + 8, base + 5 }
		end
		return { base + 1, base + 2, base + 3, base + 4, base + 5 }
	end
	local function setLineups(p: number)
		for t = 1, 2 do
			lineup[t] = lineupFor(t, p)
		end
		table.clear(onCourt)
		for t = 1, 2 do
			for _, a in lineup[t] do
				onCourt[a] = true
			end
		end
	end
	-- Everyone not on the floor sits on the bench.
	local function benchSit(at: number)
		for a = 1, 16 do
			if not onCourt[a] then
				local x, z = benchSeat(a)
				key(a, at, x, z, "sit", 0)
			end
		end
	end

	-- The intro: everyone at the benches, the starters run out one by one as they're called, then
	-- to the jump ball.
	local function intro()
		setLineups(1)
		for a = 1, 16 do
			local x, z = benchSeat(a)
			key(a, now, x + 2.0, z, "clap", 0) -- (in front of their chairs)
		end
		for k, r in REFS do
			key(r, now, -Sim.HALF_W - 2, (k - 2) * 6, "ref", 0)
		end
		hold(REFS[1], false)
		-- Called out: away first, then home, a starter every ~1.6 s, into a line across the court
		-- on their own side of the centre.
		local order = {}
		for r = 1, 5 do
			table.insert(order, lineup[2][r])
		end
		for r = 1, 5 do
			table.insert(order, lineup[1][r])
		end
		local t0 = now
		for k, a in order do
			local t = teamOf[a]
			local x0, z0 = pos[a][1], pos[a][2]
			local i = (k - 1) % 5
			local z = (if t == 1 then -1 else 1) * 3.2
			local x = -12 + i * 6
			local start = t0 + 1 + (k - 1) * 1.6
			key(a, start, x0, z0, "jog", 0)
			key(a, start + 2.4, x, z, "idle", 0)
		end
		now = t0 + 1 + 10 * 1.6 + 2.4
		-- Bench sits down; the lines face each other.
		benchSit(now + 0.5)
		for _, a in order do
			key(a, now, pos[a][1], pos[a][2], "clap", if teamOf[a] == 1 then 0 else 0)
		end
		for k, r in REFS do
			key(r, now, -Sim.HALF_W - 2, (k - 2) * 6, "walk", 0)
		end
		-- Then to the circle for the tip, the rest round it on their own halves.
		local wait = -6 - now
		if wait > 0 then
			now += wait
		end
	end

	-- The jump ball: centres in the circle; returns the team that wins it.
	local function jumpBall(tipAt: number): number
		offence = 1
		for t = 1, 2 do
			local side = if dirOf(t) > 0 then -1 else 1 -- their own half
			for r = 1, 5 do
				local a = lineup[t][r]
				if r == 5 then
					go(a, 0, side * 1.6, "tipset", lineup[3 - t][5])
				else
					local ang = (r - 2.5) * 0.9
					go(a, math.sin(ang) * 10, side * (Sim.CIRCLE_R + 2 + math.abs(math.cos(ang)) * 3), "idle", -2)
				end
			end
		end
		go(REFS[1], 0.6, 0, "toss", -2)
		go(REFS[2], Sim.HALF_W + 1.6, -10, "ref", -2)
		go(REFS[3], -Sim.HALF_W - 1.6, 10, "ref", -2)
		hold(REFS[1], false)
		beat(math.max(0.5, tipAt - now))
		now = math.max(now, tipAt)
		-- Up it goes; both centres rise.
		local c1, c2 = lineup[1][5], lineup[2][5]
		local w1 = (H[c1] / M + pl(c1).reb) / (H[c1] / M + pl(c1).reb + H[c2] / M + pl(c2).reb)
		local win = if rnd() < w1 then 1 else 2
		local top = Sim.ACTS.tip
		arc(now, now + top.dur * top.rel + 0.25, { 0.6, 5.2, 0 }, { 0, H[c1] * 1.25 + top.up, 0 }, 3)
		stay(c1, "tip", c2)
		stay(c2, "tip", c1)
		go(REFS[1], 3, 0, "walk", -2)
		beat(top.dur * top.rel + 0.25)
		-- Tapped to the winner's guard.
		local pg = lineup[win][1]
		local tapper = lineup[win][5]
		local px, pz = target(pg)
		arc(now, now + 0.6, { 0, H[tapper] * 1.25 + top.up, 0 }, { px, H[pg] * 0.62, pz }, 0.8)
		hold(pg, true, now + 0.6)
		beat(top.dur * (1 - top.rel))
		beat(0.35)
		event("tip", win, pg, 0, "TIP-OFF")
		return win
	end

	-- Off to the benches for a break of `len` seconds, then out again for period p.
	local function breakTo(p: number, len: number)
		local stop = pend + len
		-- Walk off; the ball's tossed to the ref.
		tossTo(REFS[2], now)
		for a = 1, 16 do
			local x, z = benchSeat(a)
			if onCourt[a] then
				key(a, now, pos[a][1], pos[a][2], "walk", 0)
				key(a, now + 3.5, x + 2.4, z, "huddle", 0)
			end
		end
		for k, r in REFS do
			key(r, now, pos[r][1], pos[r][2], "walk", 0)
			key(r, now + 3.5, Sim.HALF_W + 2, (k - 2) * 8, "ref", 0)
		end
		-- The new five, out of their seats and into the huddle too.
		setLineups(p)
		for a = 1, 16 do
			local x, z = benchSeat(a)
			if onCourt[a] and pos[a][1] < Sim.BENCH_X + 0.5 then
				key(a, now + 1, x, z, "walk", 0)
				key(a, now + 3.5, x + 2.4, z, "huddle", 0)
			end
		end
		now += 3.5
		benchSit(now + 0.5)
		-- Huddled for most of it, then out to their spots just before the period starts.
		now = stop - 5
	end

	-- Period start positions with team t inbounding from the sideline at half court.
	local function sidelineStart(t: number)
		offence = t
		local s = dirOf(t)
		local inb = lineup[t][2]
		go(inb, Sim.HALF_W + 1.2, -s * 2, "inbound", lineup[t][1])
		toSpots(t, SETS[1], "run")
		go(inb, Sim.HALF_W + 1.2, -s * 2, "inbound", lineup[t][1])
		local px, pz = W(t, 6, -2)
		go(lineup[t][1], px, pz, "run", -2)
		hold(REFS[2], false)
		beat(math.max(0.5, pend - Sim.Q - now))
		-- (Period clocks start as the ball comes in.)
		arc(now, now + 0.4, hand(REFS[2]), hand(inb), 0.5)
		hold(inb, false, now + 0.4)
		beat(0.6)
		pass(inb, lineup[t][1], 0.6)
		local ix, iz = W(t, 12, 4)
		go(inb, ix, iz, "run", -1)
		beat(0.6)
		hold(lineup[t][1], true)
	end

	-- ---- The game ------------------------------------------------------------------------------

	intro()
	local tipWinner = 1
	local start = 0
	local p = 1
	while true do
		period = p
		local len = if p <= 4 then Sim.Q else Sim.OT
		pend = start + len
		table.insert(periods, { n = p, start = start, stop = pend, name = if p <= 4 then `Q{p}` elseif p == 5 then "OT" else `OT{p - 4}` })
		if p == 1 or p >= 5 then
			if p >= 5 then
				-- Overtime: a jump ball (back in the circle with a little time to walk out).
			end
			local w = jumpBall(start)
			tipWinner = if p == 1 then w else tipWinner
			-- (The clock started at the toss: pend stays.)
			hold(lineup[w][1], true)
			playFrom(w, "period")
		else
			-- The possession arrow: Q2 and Q4 to the team that lost the tip, Q3 to its winner.
			local t = if p == 3 then tipWinner else other(tipWinner)
			sidelineStart(t)
			playFrom(t, "period")
		end
		now = math.max(now, pend)
		event("period", 0, 0, 0, `END OF {periods[#periods].name}`)
		if p >= 4 and score[1] ~= score[2] then
			break
		end
		if p >= 4 + Sim.MAX_OT then
			-- (Still level after the last overtime: the home crowd's buzzer-beater, by the hosts'
			-- best shooter, decides it. Very rare.)
			score[1] += 1
			event("score", 1, lineup[1][2], 1, "WINNER!")
			break
		end
		local brk = if p == 1 then Sim.BREAK[1] elseif p == 2 then Sim.BREAK[2] elseif p == 3 then Sim.BREAK[3] else Sim.OT_BREAK
		breakTo(p + 1, brk)
		start = pend + brk
		now = start - 5
		-- Out to the floor (the tip or sideline set-up walks them there).
		p += 1
		setLineups(p)
	end
	local endAt = now
	local winner = if score[1] > score[2] then 1 else 2
	event("final", winner, 0, 0, "FINAL")

	-- The outro: the winners celebrate in a bunch at centre court, then both teams' handshake line
	-- (every player, bench too), then off down their tunnels.
	tossTo(REFS[2], now)
	for a = 1, 16 do
		local t = teamOf[a]
		local x, z = pos[a][1], pos[a][2]
		if t == winner then
			local k = (a - 1) % 8
			key(a, now, x, z, "run", 0)
			key(a, now + 2, math.sin(k * 0.8) * 4, math.cos(k * 0.8) * 4 + (if t == 1 then -3 else 3), "celebrate", 0)
			key(a, now + 6, math.sin(k * 0.8) * 4, math.cos(k * 0.8) * 4 + (if t == 1 then -3 else 3), "walk", 0)
		else
			key(a, now, x, z, "walk", 0)
			key(a, now + 6, x * 0.5, z * 0.5, "walk", 0)
		end
	end
	now += 6
	-- The line: home along z = -1 left to right, away along z = +1 right to left.
	for a = 1, 16 do
		local t = teamOf[a]
		local k = (a - 1) % 8
		local sgn = if t == 1 then 1 else -1
		key(a, now, pos[a][1], pos[a][2], "walk", 0)
		key(a, now + 2, -sgn * (14 + k * 2), -sgn * 1.1, "hi5", 0)
		-- (Everyone walks the same way, so each line keeps its spacing as it passes the other.)
		key(a, now + 8, -sgn * (14 + k * 2) + sgn * 30, -sgn * 1.1, "walk", 0)
	end
	now += 8
	for a = 1, 16 do
		local tun = Sim.TUNNEL[teamOf[a]]
		local d = dist(pos[a][1], pos[a][2], tun[1], tun[2])
		key(a, now + (a % 8) * 0.25, pos[a][1], pos[a][2], "walk", 0)
		key(a, now + (a % 8) * 0.25 + d / 6, tun[1], tun[2], "gone", 0)
	end
	for k, r in REFS do
		key(r, now, pos[r][1], pos[r][2], "walk", 0)
		key(r, now + 8, Sim.TUNNEL[1][1] - 2, Sim.TUNNEL[1][2] + 2 * k, "gone", 0)
	end
	now += Sim.OUTRO - 14
	local heights = {}
	for a = 1, 19 do
		heights[a] = H[a]
	end
	return {
		final = { score[1], score[2] },
		periods = periods,
		events = events,
		length = math.max(now, endAt + Sim.OUTRO),
		tracks = tracks,
		ball = ball,
		stats = stats,
		heights = heights,
	}
end

-- ---- Reading a game back (the client draws from these) -------------------------------------------

-- An actor's place and act at time t: x, z, act, the act's progress (0..1 between its keyframe
-- and the next), face code, and the keyframe index (pass back `hint` to start the search there).
function Sim.at(tr: Track, t: number, hint: number?): (number, number, string, number, number, number)
	local T = tr.t
	local n = #T
	if n == 0 then
		return 0, 0, "gone", 0, 0, 1
	end
	local i = math.clamp(hint or 1, 1, n)
	if T[i] > t then
		i = 1
	end
	while i < n and T[i + 1] <= t do
		i += 1
	end
	if t < T[1] then
		return tr.x[1], tr.z[1], tr.act[1], 0, tr.face[1], 1
	end
	if i >= n then
		return tr.x[n], tr.z[n], tr.act[n], 1, tr.face[n], n
	end
	local t0, t1 = T[i], T[i + 1]
	local f = if t1 > t0 then (t - t0) / (t1 - t0) else 1
	-- Eased so runs start and stop (a touch), linear in the middle.
	local e = f * f * (3 - 2 * f) * 0.35 + f * 0.65
	return tr.x[i] + (tr.x[i + 1] - tr.x[i]) * e, tr.z[i] + (tr.z[i + 1] - tr.z[i]) * e, tr.act[i], f, tr.face[i], i
end

-- The ball at time t: x, y, z, the holder (if held), dribbling?, and the segment index.
function Sim.ballAt(list: { Ball }, t: number, hint: number?): (number, number, number, number?, boolean, number)
	local n = #list
	if n == 0 then
		return 0, -100, 0, nil, false, 1
	end
	local i = math.clamp(hint or 1, 1, n)
	if list[i].t > t then
		i = 1
	end
	while i < n and list[i + 1].t <= t do
		i += 1
	end
	local b = list[i]
	if b.k == "arc" and b.p0 and b.p1 then
		local t1 = b.t1 or b.t
		local f = if t1 > b.t then math.clamp((t - b.t) / (t1 - b.t), 0, 1) else 1
		local p0, p1 = b.p0, b.p1
		local y = p0[2] + (p1[2] - p0[2]) * f + 4 * (b.h or 0) * f * (1 - f)
		if t > t1 then
			-- Rolling to a stop where it landed.
			return p1[1], math.max(p1[2], Sim.FLOOR_BALL), p1[3], nil, false, i
		end
		return p0[1] + (p1[1] - p0[1]) * f, y, p0[3] + (p1[3] - p0[3]) * f, nil, false, i
	end
	return 0, 0, 0, b.a, b.d == true, i
end

-- The score at time t, and the last event before it.
function Sim.scoreAt(g: Game, t: number): ({ number }, Event?)
	local last: Event? = nil
	for _, e in g.events do
		if e.t > t then
			break
		end
		last = e
	end
	if last then
		return last.score, last
	end
	return { 0, 0 }, nil
end

-- The period and its clock (seconds left) at time t; nil before the tip. In a break: the period
-- just ended, 0 left, and `brk` true.
function Sim.clockAt(g: Game, t: number): (Period?, number, boolean)
	local prev: Period? = nil
	for _, p in g.periods do
		if t < p.start then
			return prev, 0, prev ~= nil
		end
		if t <= p.stop then
			return p, p.stop - t, false
		end
		prev = p
	end
	return prev, 0, true
end

return Sim
