--!strict
-- How Meridian Arena's basketball players move (client/ArenaGame draws them; shared/HoopsSim
-- says where each one is and what they're doing, keyframe to keyframe).
--
--   - Where: HoopsSim spreads each move evenly over its beat, so a player with two seconds to
--     drift three studs would glide at walking pace the whole time. Here a move is re-timed the
--     way a player makes it: a beat to react, a burst at a real gait (walk, jog, run, sprint,
--     a defensive slide), then planted on the spot until the next one. The keyframes themselves
--     never move, so the game (and the league's results) are just as HoopsSim plays them.
--   - Legs: a real run cycle (the knee folds as the leg swings through, the stance leg pushes,
--     the arms pump against the legs with bent elbows, the body bobs and leans with speed), a
--     backpedal, and a defender's side shuffle (feet apart and together, never crossing) picked
--     from which way the body moves against which way it faces. The hips sit at exactly the
--     height the legs reach, so shoes stay on the floor.
--   - Arms bend at the elbow (the figure's forearm and hand ride their own bone here), so a jump
--     shot has its dip, the ball up to the set point, the elbow under it, the push and flick at
--     the top of the jump and the follow-through; a layup drives one knee and lays it in one
--     handed; a dunk cocks the ball back and throws it down; passes push out from the chest.
--   - A jump is a jump: it takes off when the legs have loaded, flies a parabola peaking at the
--     release, and lands with the knees soaking it up, even if the game moves on mid-air.

local Motion = {}

local THIGH, SHIN = 0.115, 0.1 -- (TownLife's figure: hip to knee, knee to ankle)
local SOLE = 0.033 -- ankle to the bottom of the shoe
local SINK = 0.008 -- (TownLife stands its figures this far into the floor)
local UPPER = 0.1 -- shoulder to elbow (the hand rides 0.205 below the shoulder)
local SHOULDER = Vector3.new(0.105, 0.255, 0)
local HIDDEN = CFrame.new(0, -10000, 0)
local NEAR = 90

local function clamp01(x: number): number
	return math.clamp(x, 0, 1)
end
local function smooth(x: number): number
	x = clamp01(x)
	return x * x * (3 - 2 * x)
end
local function lerp(a: number, b: number, w: number): number
	return a + (b - a) * w
end
local function h01(k: number, salt: number): number
	local n = bit32.bxor(k * 73856093 % 4294967296, salt * 19349663 % 4294967296)
	n = bit32.bxor(n, bit32.rshift(n, 13))
	n = (n * 1103515) % 4294967296
	n = bit32.bxor(n, bit32.rshift(n, 16))
	return n / 4294967296
end

-- ---- The figure: forearms of their own --------------------------------------------------------

-- Moves the forearm, hand (and anything on the wrist) of TownLife's figure onto two new bones,
-- 10 and 11, hinged at the elbow. Call once, after every part is on the figure.
function Motion.rig(fig: any)
	local K = fig.k
	for _, b in fig.bits do
		if (b.bone == 8 or b.bone == 9) and b.off.Position.Y < -0.08 * K then
			b.bone += 2
			b.off = CFrame.new(0, UPPER * K, 0) * b.off
		end
	end
	fig.elbows = true
end

-- ---- Poses ---------------------------------------------------------------------------------

-- A shoulder's turn: `pitch` swings the arm forward (negative) or back, `roll` out to the side.
local function arm(roll: number, pitch: number): CFrame
	return CFrame.Angles(pitch, 0, 0) * CFrame.Angles(0, 0, roll)
end
Motion.arm = arm

export type Leg = { number } -- { swing (negative = forward), knee bend, spread (out to the side) }
export type Pose = {
	hip: number?, -- (nil: wherever the legs reach the floor)
	lean: number,
	twist: number,
	nod: number,
	look: number,
	roll: number, -- the body tipped to one side
	legs: { Leg },
	arms: { CFrame },
	elbows: { number },
}

local function still(): Pose
	return {
		hip = nil,
		lean = 0,
		twist = 0,
		nod = 0,
		look = 0,
		roll = 0,
		legs = { { 0, 0.08, 0.04 }, { 0, 0.08, 0.04 } },
		arms = { arm(-0.1, 0.05), arm(0.1, 0.05) },
		elbows = { 0.2, 0.2 },
	}
end
Motion.still = still

-- How far below the hips a leg's sole is (figure units).
local function drop(l: Leg): number
	local a1, a2 = l[1], l[1] + l[2]
	return (THIGH * math.cos(a1) + (SHIN + SOLE) * math.cos(a2)) * math.cos(l[3] or 0)
end

function Motion.blend(a: Pose, b: Pose, w: number): Pose
	local legs = {}
	for i = 1, 2 do
		local la, lb = a.legs[i], b.legs[i]
		legs[i] = { lerp(la[1], lb[1], w), lerp(la[2], lb[2], w), lerp(la[3] or 0, lb[3] or 0, w) }
	end
	local hip: number? = nil
	if a.hip and b.hip then
		hip = lerp(a.hip, b.hip, w)
	elseif b.hip and w > 0.5 then
		hip = b.hip
	elseif a.hip and w <= 0.5 then
		hip = a.hip
	end
	return {
		hip = hip,
		lean = lerp(a.lean, b.lean, w),
		twist = lerp(a.twist, b.twist, w),
		nod = lerp(a.nod, b.nod, w),
		look = lerp(a.look, b.look, w),
		roll = lerp(a.roll, b.roll, w),
		legs = legs,
		arms = { a.arms[1]:Lerp(b.arms[1], w), a.arms[2]:Lerp(b.arms[2], w) },
		elbows = { lerp(a.elbows[1], b.elbows[1], w), lerp(a.elbows[2], b.elbows[2], w) },
	}
end

-- Places a rigged figure's parts as `p` has it standing at `base` (the floor under it, facing
-- +z) into the lists BulkMoveTo takes; returns its bones (1 hips, 2 torso, 3 head, 4/5 thighs,
-- 6/7 shins, 8/9 upper arms, 10/11 forearms). Small parts only within NEAR of `eye`.
function Motion.pose(fig: any, base: CFrame, p: Pose, eye: Vector3?, list: { BasePart }?, cfs: { CFrame }?): { CFrame }
	local K = fig.k
	local hipY = p.hip
	if hipY == nil then
		hipY = math.max(drop(p.legs[1]), drop(p.legs[2])) - SINK
	end
	local near = eye == nil or (eye - base.Position).Magnitude < NEAR
	local hips = base * CFrame.new(0, (hipY :: number) * K, 0) * CFrame.Angles(0, 0, p.roll)
	local torso = hips * CFrame.Angles(p.lean, p.twist, 0)
	local head = torso * CFrame.new(0, 0.36 * K, 0) * CFrame.Angles(p.nod - p.lean * 0.6, p.look - p.twist * 0.7, -p.roll * 0.6)
	local bones = { hips, torso, head }
	for i, s in { -1, 1 } do
		local l = p.legs[i]
		local thigh = hips * CFrame.new(s * 0.045 * K, 0, 0) * CFrame.Angles(l[1], 0, s * (l[3] or 0))
		bones[3 + i] = thigh
		bones[5 + i] = thigh * CFrame.new(0, -THIGH * K, 0) * CFrame.Angles(l[2], 0, 0)
		local up = torso * CFrame.new(s * SHOULDER.X * K, SHOULDER.Y * K, 0) * p.arms[i]
		bones[7 + i] = up
		bones[9 + i] = up * CFrame.new(0, -UPPER * K, 0) * CFrame.Angles(-p.elbows[i], 0, 0)
	end
	if not list then
		return bones -- (measuring only)
	end
	if near then
		for _, b in fig.bits do
			table.insert(list, b.part)
			table.insert(cfs :: { CFrame }, bones[b.bone] * b.off)
		end
	else
		for _, b in fig.bits do
			if not b.near then
				table.insert(list, b.part)
				table.insert(cfs :: { CFrame }, bones[b.bone] * b.off)
			elseif fig.near then
				table.insert(list, b.part)
				table.insert(cfs :: { CFrame }, HIDDEN)
			end
		end
	end
	fig.near = near
	fig.shown = true
	return bones
end

-- Where a hand holds the ball (bones from pose()): the palm's middle.
function Motion.hand(fig: any, bones: { CFrame }, i: number): Vector3
	local K = fig.k
	return (bones[9 + i] * CFrame.new(0, -(0.205 - UPPER + 0.01) * K, 0.03 * K)).Position
end

-- ---- Moving between keyframes -------------------------------------------------------------------

-- The speed (studs/s) each act's moves are made at, when the beat leaves time to spare.
local GAIT: { [string]: number } = {
	walk = 4.8,
	jog = 10,
	run = 15,
	sprint = 23,
	dribble = 14,
	def = 10,
	guard = 9,
	slide = 11,
	box = 8,
	screen = 7,
	post = 5,
	idle = 11,
	ref = 8,
	inbound = 6,
	huddle = 5,
	hi5 = 6,
	clap = 6,
	pass = 6,
}
-- Acts whose moves are part of the act itself (a layup's last steps, a jump): never re-timed.
local KEEP: { [string]: boolean } = {
	layup = true,
	dunk = true,
	floater = true,
	hook = true,
	putback = true,
	shoot = true,
	three = true,
	heave = true,
	rebound = true,
	block = true,
	contest = true,
	tip = true,
	scoop = true,
	ft = true,
	hang = true,
	celebrate = true,
	sit = true,
	toss = true,
}

-- Actor a's place at time t on its track (HoopsSim's), moving the way a player does: x, z, act,
-- face, tau (seconds into the act), the keyframe index.
function Motion.at(tr: any, t: number, hint: number?, a: number): (number, number, string, number, number, number)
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
		return tr.x[1], tr.z[1], tr.act[1], tr.face[1], 0, 1
	end
	if i >= n then
		return tr.x[n], tr.z[n], tr.act[n], tr.face[n], t - T[n], n
	end
	local act = tr.act[i]
	local t0, t1 = T[i], T[i + 1]
	local x0, z0, x1, z1 = tr.x[i], tr.z[i], tr.x[i + 1], tr.z[i + 1]
	local dur = t1 - t0
	local d = math.sqrt((x1 - x0) ^ 2 + (z1 - z0) ^ 2)
	local e
	if dur <= 1e-4 or d < 1e-3 then
		e = 1
	else
		local v = GAIT[act] or 12
		local need = d / dur
		if KEEP[act] or need >= v * 0.85 or d < 0.5 then
			-- Already a hustle (or part of the act): the whole beat, starting and stopping.
			local f = (t - t0) / dur
			e = f * f * (3 - 2 * f) * 0.35 + f * 0.65
		else
			-- A beat to react, then off at its gait: speeding up, a steady run, slowing into
			-- the spot (a quarter of the time each way), and planted there.
			local move = math.max(d / v / 0.8, 0.25)
			local react = math.min(dur - move, 0.08 + 0.22 * h01(a, i))
			react = math.max(0, react)
			local u = math.clamp((t - t0 - react) / math.min(move, dur), 0, 1)
			-- (Trapezoid speed: s = distance covered, 0..1.)
			local q = 0.25
			if u < q then
				e = u * u / (2 * q * (1 - q))
			elseif u > 1 - q then
				local w = 1 - u
				e = 1 - w * w / (2 * q * (1 - q))
			else
				e = (u - q / 2) / (1 - q)
			end
		end
	end
	return x0 + (x1 - x0) * e, z0 + (z1 - z0) * e, act, tr.face[i], t - t0, i
end

-- ---- Jumps ------------------------------------------------------------------------------------

-- Each jumping act: where in it (0..1 of its length) the feet leave the floor (`go`) and where it
-- peaks (`top`, the release); it lands as far after the top as it took off before it.
local JUMPS: { [string]: { go: number, top: number } } = {
	shoot = { go = 0.24, top = 0.5 },
	three = { go = 0.26, top = 0.5 },
	floater = { go = 0.18, top = 0.5 },
	hook = { go = 0.2, top = 0.55 },
	layup = { go = 0.1, top = 0.55 },
	dunk = { go = 0.12, top = 0.6 },
	putback = { go = 0.08, top = 0.5 },
	heave = { go = 0.25, top = 0.55 },
	rebound = { go = 0.12, top = 0.5 },
	block = { go = 0.12, top = 0.5 },
	contest = { go = 0.16, top = 0.5 },
	tip = { go = 0.15, top = 0.55 },
}
Motion.JUMPS = JUMPS

export type Jump = { at: number, up: number, go: number, top: number, kind: string }

-- How high a jump that started (its act did) at `at` has a player at time `t`, and where in it they
-- are: "load" (crouching), "air", "land" (knees soaking it up), or nil once it's over.
function Motion.jumpAt(j: Jump, t: number, dur: number): (number, string?, number)
	local f = (t - j.at) / dur
	local land = 2 * j.top - j.go
	if f < j.go then
		return 0, "load", f / j.go
	elseif f < land then
		local w = (f - j.top) / (j.top - j.go)
		return j.up * math.max(0, 1 - w * w), "air", (f - j.go) / (land - j.go)
	elseif f < land + 0.22 then
		return 0, "land", (f - land) / 0.22
	end
	return 0, nil, 1
end

-- ---- The body for an act ----------------------------------------------------------------------

-- How much an actor moving at `speed` studs/s is stepping rather than standing (0..1): eased in,
-- so a player drifting at a shuffle's pace never flickers between the two.
local function stepping(speed: number): number
	return smooth((speed - 0.25) / 1.4)
end

-- Feet and legs for moving at `fwd`/`side` studs/s (against the way the body faces), stride at
-- `phase`; `low` 0..1 how crouched (a defensive stance).
local function legsFor(p: Pose, fwd: number, side: number, phase: number, low: number)
	local speed = math.sqrt(fwd * fwd + side * side)
	local amp = clamp01(speed / 14)
	local g = stepping(speed)
	-- Standing: a crouch for defenders, a little bend otherwise, the feet a touch apart.
	local k0 = 0.12 + 0.85 * low
	local s0 = 0.06 + 0.16 * low
	local standLean = 0.02 + 0.3 * low
	if g <= 0 then
		p.legs = { { -k0 * 0.5, k0, s0 }, { -k0 * 0.5, k0, s0 } }
		p.lean = standLean
		return
	end
	local sp = math.max(speed, 1e-3)
	local wf = math.max(0, fwd) / sp
	local wb = math.max(0, -fwd) / sp
	local ws = math.abs(side) / sp
	-- Forward: the run.
	local run: { Leg } = {}
	local A = 0.3 + 0.62 * amp
	for i = 1, 2 do
		local ph = phase + (if i == 1 then 0 else math.pi)
		local swing = -A * math.sin(ph)
		local fold = math.max(0, math.cos(ph))
		local knee = 0.12 + amp * 0.25 + (0.25 + 1.45 * amp) * fold * fold + k0 * 0.4
		run[i] = { swing - k0 * 0.25, knee, s0 * 0.5 }
	end
	-- Back: short quick steps, the weight forward.
	local back: { Leg } = {}
	for i = 1, 2 do
		local ph = phase + (if i == 1 then 0 else math.pi)
		local swing = 0.32 * math.sin(ph)
		local knee = 0.35 + 0.5 * math.max(0, -math.cos(ph)) + k0 * 0.5
		back[i] = { swing - 0.2 - k0 * 0.3, knee, s0 * 0.6 }
	end
	-- Sideways: the feet push apart and draw together (never crossing), low.
	local slide: { Leg } = {}
	local spread = 0.2 + 0.16 * math.sin(phase)
	for i = 1, 2 do
		local lift = math.max(0, math.sin(phase + (if (side > 0) == (i == 2) then 0 else math.pi))) * 0.25
		slide[i] = { -0.38 - lift * 0.5, 0.78 + lift, spread }
	end
	for i = 1, 2 do
		local r, b, s = run[i], back[i], slide[i]
		p.legs[i] = {
			lerp(-k0 * 0.5, r[1] * wf + b[1] * wb + s[1] * ws, g),
			lerp(k0, r[2] * wf + b[2] * wb + s[2] * ws, g),
			lerp(s0, r[3] * wf + b[3] * wb + s[3] * ws, g),
		}
	end
	-- The arms pump against the legs (bent at the elbow), the body leans into the run and its
	-- shoulders turn with the arms.
	local pump = (math.sin(phase) * (0.25 + 0.75 * amp) * wf + math.sin(phase) * 0.25 * wb) * g
	p.arms = { arm(-0.1 - 0.05 * amp, lerp(0.05, -0.15, g) + pump * 0.95), arm(0.1 + 0.05 * amp, lerp(0.05, -0.15, g) - pump * 0.95) }
	p.elbows = { lerp(0.2, 0.9 + 0.65 * amp, g), lerp(0.2, 0.9 + 0.65 * amp, g) }
	p.twist = -0.16 * amp * math.sin(phase) * wf * g
	p.lean = lerp(standLean, (0.05 + 0.24 * amp) * wf + 0.22 * wb + 0.3 * ws + 0.25 * low, g)
	p.roll = -side / sp * 0.06 * ws * g
end

-- An act's own way of standing (`legs`), eased out as the actor starts stepping (`g`).
local function standLegs(p: Pose, legs: { Leg }, g: number)
	for i = 1, 2 do
		local a, b = p.legs[i], legs[i]
		p.legs[i] = { lerp(b[1], a[1], g), lerp(b[2], a[2], g), lerp(b[3], a[3], g) }
	end
end

-- What an actor is doing, as a pose: `act` for `tau` seconds (its length `dur` for jumps), moving
-- `fwd`/`side` studs/s against its facing, stride `phase`, `jump` (Motion.jumpAt's lift, part
-- and progress) if in one, `k` the actor (for little differences), `clock` seconds, and `ex`
-- extras: dq (the dribble's 0..1 cycle), catch (0..1 reaching for a ball on its way).
function Motion.body(act: string, tau: number, dur: number, fwd: number, side: number, phase: number, k: number, clock: number, part: string?, prog: number, ex: any): Pose
	local p = still()
	local low = if act == "guard" or act == "def" or act == "slide" or act == "box" then 1 elseif act == "post" then 0.6 else 0
	legsFor(p, fwd, side, phase, low)
	local speed = math.sqrt(fwd * fwd + side * side)
	local g = stepping(speed)
	-- A little life when standing about: breathing, weight from foot to foot.
	local still01 = 1 - g
	if still01 > 0 then
		local b = math.sin(clock * 1.7 + k * 1.3) * still01
		p.legs[1][2] += 0.04 * b
		p.legs[2][2] -= 0.04 * b
		p.roll += 0.012 * b
		p.nod = 0.03 * math.sin(clock * 0.9 + k) * still01
		p.look = 0.18 * math.sin(clock * 0.37 + k * 2.1) * still01
	end
	local f = if dur > 0 then clamp01(tau / dur) else 0
	if act == "dribble" then
		-- Low over it, the right hand pushing it down each bounce (forearm and wrist), the left
		-- arm out guarding it.
		local dq = ex.dq or 0
		local push = math.sin(math.pi * dq) -- (0 at the top, 1 at the floor)
		p.arms[2] = arm(0.28, -0.55 + 0.25 * push)
		p.elbows[2] = 1.25 - 0.85 * push
		p.arms[1] = arm(-0.55, -0.75)
		p.elbows[1] = 0.6
		p.lean += 0.14
		standLegs(p, { { -0.35, 0.55, 0.16 }, { -0.25, 0.5, 0.16 } }, g)
	elseif act == "guard" or act == "def" or act == "slide" then
		-- The stance: low, wide, hands active (one up at the ball on the man with it).
		local wave = math.sin(clock * 3.2 + k) * 0.25
		if act == "guard" then
			p.arms = { arm(-0.7, -0.6 - wave * 0.6), arm(0.4, -1.9 + wave) }
			p.elbows = { 0.5, 0.3 }
		else
			p.arms = { arm(-0.95 - wave, -0.45), arm(0.95 + wave, -0.6 + wave * 0.5) }
			p.elbows = { 0.45, 0.45 }
		end
		standLegs(p, { { -0.45, 0.95, 0.24 }, { -0.45, 0.95, 0.24 } }, g)
		p.lean = lerp(0.32, p.lean, g)
	elseif act == "box" then
		-- Butt down into him, arms out wide and bent.
		p.arms = { arm(-1.15, -0.25), arm(1.15, -0.25) }
		p.elbows = { 1.1, 1.1 }
		standLegs(p, { { -0.55, 1.05, 0.28 }, { -0.55, 1.05, 0.28 } }, g)
		p.lean = lerp(0.4, p.lean, g)
	elseif act == "screen" then
		p.arms = { arm(0.35, -0.35), arm(-0.35, -0.35) }
		p.elbows = { 1.6, 1.6 }
		p.legs = { { -0.1, 0.25, 0.22 }, { -0.1, 0.25, 0.22 } }
	elseif act == "post" then
		p.arms = { arm(-1.0, -0.5), arm(0.5, -0.9) }
		p.elbows = { 0.9, 0.6 }
		standLegs(p, { { -0.35, 0.7, 0.26 }, { -0.35, 0.7, 0.26 } }, g)
		p.lean = 0.25
	elseif act == "pass" then
		-- From the chest, the arms punching out straight, thumbs down.
		local push = smooth(tau / 0.14)
		p.arms = { arm(0.35 - 0.2 * push, -1.0 - 0.45 * push), arm(-0.35 + 0.2 * push, -1.0 - 0.45 * push) }
		p.elbows = { lerp(1.9, 0.15, push), lerp(1.9, 0.15, push) }
		standLegs(p, { { -0.45, 0.4, 0.08 }, { 0.2, 0.25, 0.08 } }, g) -- (a step into it)
		p.lean += 0.08 * push
	elseif act == "inbound" then
		p.arms = { arm(0.2, -2.6), arm(-0.2, -2.6) }
		p.elbows = { 0.8, 0.8 }
	elseif act == "scoop" then
		p.lean = 0.75
		p.arms = { arm(0.2, -1.1), arm(-0.2, -1.1) }
		p.elbows = { 0.3, 0.3 }
		p.legs = { { -0.6, 1.1, 0.2 }, { -0.4, 0.9, 0.2 } }
	elseif act == "tipset" or act == "ftset" then
		-- Crouched, hands on knees, ready.
		p.legs = { { -0.55, 1.0, 0.14 }, { -0.55, 1.0, 0.14 } }
		p.lean = 0.5
		p.arms = { arm(0.12, -0.75), arm(-0.12, -0.75) }
		p.elbows = { 0.25, 0.25 }
	elseif act == "toss" then
		p.arms = { arm(-0.1, 0.05), arm(0.1, -2.8) }
		p.elbows = { 0.2, 0.1 }
	elseif act == "shoot" or act == "three" or act == "heave" or act == "ft" then
		-- The jump shot (and the free throw, feet down): dip with the ball at the waist, up to the
		-- set point (above the forehead, elbow under it), the push and the flick at the top, the
		-- follow-through held (wrist dropped, "hand in the cookie jar"), then down.
		local J = JUMPS[act] or { go = 0.35, top = 0.6 }
		local rel = J.top
		local set = smooth(f / (rel * 0.85))
		local flick = smooth((f - rel + 0.04) / 0.1)
		local down = smooth((f - 0.86) / 0.14)
		local raise = lerp(-0.7, -2.45, set)
		p.arms[2] = arm(lerp(0.15, 0.05, set), lerp(raise, -2.75, flick))
		p.elbows[2] = lerp(lerp(1.5, 1.75, set), 0.05, flick)
		-- (The guide hand on the ball's side, coming off it at the release and staying up.)
		p.arms[1] = arm(lerp(-0.25, -0.5, set) - 0.2 * flick, lerp(-0.8, -2.25, set))
		p.elbows[1] = lerp(1.3, 1.5, set) - 0.5 * flick
		if down > 0 then
			p.arms[2] = p.arms[2]:Lerp(arm(0.12, -0.3), down)
			p.elbows[2] = lerp(p.elbows[2], 0.5, down)
			p.arms[1] = p.arms[1]:Lerp(arm(-0.12, -0.3), down)
			p.elbows[1] = lerp(p.elbows[1], 0.5, down)
		end
		p.nod = -0.18 * set -- (eyes on the rim)
		if act == "ft" then
			-- A dip and rise with the knees, feet down.
			local dip = math.sin(math.pi * clamp01(f / rel))
			p.legs = { { -0.35 * dip, 0.75 * dip + 0.1, 0.12 }, { -0.35 * dip, 0.75 * dip + 0.1, 0.12 } }
			p.lean = 0.08 + 0.12 * dip
		end
	elseif act == "floater" then
		-- One hand, pushed up high and soft off the fingertips.
		local up = smooth(f / 0.5)
		p.arms[2] = arm(0.1, lerp(-1.0, -2.85, up))
		p.elbows[2] = lerp(1.6, 0.1, up)
		p.arms[1] = arm(-0.5, lerp(-0.9, -1.6, up))
		p.elbows[1] = 0.8
	elseif act == "hook" then
		-- Side on, the guarding arm up into the man, the ball swept over the head.
		local sweep = smooth((f - 0.2) / 0.4)
		p.arms[2] = arm(lerp(0.7, 2.9, sweep), lerp(-0.6, -0.2, sweep))
		p.elbows[2] = lerp(1.3, 0.1, sweep)
		p.arms[1] = arm(-1.1, -1.1)
		p.elbows[1] = 1.2
		p.twist = 0.5
	elseif act == "layup" or act == "putback" then
		-- Off one foot, the other knee driving up, the ball carried up in the right hand and laid
		-- in off the glass at the top.
		local up = smooth(f / 0.55)
		p.arms[2] = arm(0.15, lerp(-1.1, -2.95, up))
		p.elbows[2] = lerp(1.7, 0.15, up)
		p.arms[1] = arm(-0.35, lerp(-0.9, -1.4, up))
		p.elbows[1] = 0.9
	elseif act == "dunk" then
		-- Up with the ball cocked back behind the head in both hands, then thrown down.
		local cock = smooth(f / 0.45)
		local slam = smooth((f - 0.5) / 0.12)
		local a2 = lerp(lerp(-1.4, -3.3, cock), -2.3, slam)
		p.arms = { arm(-0.25, a2), arm(0.25, a2) }
		p.elbows = { lerp(lerp(1.2, 1.1, cock), 0.15, slam), lerp(lerp(1.2, 1.1, cock), 0.15, slam) }
		p.lean = -0.1 * cock + 0.25 * slam
	elseif act == "hang" then
		-- Hanging off the rim a moment after the dunk.
		p.arms = { arm(-0.12, -3.0), arm(0.12, -3.0) }
		p.elbows = { 0.2, 0.2 }
		p.legs = { { -0.35, 0.9, 0.1 }, { -0.1, 0.5, 0.1 } }
	elseif act == "rebound" or act == "tip" then
		-- Both hands up for it; caught at the top and pulled down to the chin, elbows out.
		local grab = smooth((f - 0.55) / 0.2)
		p.arms = { arm(lerp(-0.25, -0.5, grab), lerp(-2.95, -1.3, grab)), arm(lerp(0.25, 0.5, grab), lerp(-2.95, -1.3, grab)) }
		p.elbows = { lerp(0.15, 1.9, grab), lerp(0.15, 1.9, grab) }
	elseif act == "block" then
		local swat = smooth((f - 0.45) / 0.12)
		p.arms = { arm(-0.3, -2.2), arm(0.1, lerp(-3.05, -2.3, swat)) }
		p.elbows = { 0.6, 0.05 }
	elseif act == "contest" then
		-- A hand straight up in the shooter's face, the other back.
		p.arms = { arm(-0.5, -1.1), arm(0.05, -3.0) }
		p.elbows = { 0.9, 0.05 }
	elseif act == "celebrate" then
		local pump = math.sin(clock * 8 + k) * 0.3
		p.arms = { arm(-2.5 - pump, -0.25), arm(2.5 + pump, -0.25) }
		p.elbows = { 0.6 + pump, 0.6 - pump }
		p.nod = -0.25
	elseif act == "hi5" then
		p.arms[2] = arm(0.25, -2.4)
		p.elbows[2] = 0.3
	elseif act == "huddle" then
		p.lean = 0.4
		p.arms = { arm(-1.15, -0.9), arm(1.15, -0.9) }
		p.elbows = { 0.4, 0.4 }
		p.nod = 0.25
	elseif act == "clap" then
		local c = 0.32 + math.sin(clock * 9 + k) * 0.14
		p.arms = { arm(c, -1.0), arm(-c, -1.0) }
		p.elbows = { 1.2, 1.2 }
	elseif act == "sit" then
		p.arms = { arm(0.15, -0.55), arm(-0.15, -0.55) }
		p.elbows = { 0.7, 0.7 }
		p.look = math.sin(clock * 0.3 + k) * 0.3
	elseif act == "ref" then
		-- A ref's hands behind the back now and then.
		p.arms = { arm(0.25, 0.4):Lerp(p.arms[1], g), arm(-0.25, 0.4):Lerp(p.arms[2], g) }
		p.elbows = { lerp(1.4, p.elbows[1], g), lerp(1.4, p.elbows[2], g) }
	elseif act == "idle" or act == "run" or act == "walk" or act == "jog" or act == "sprint" then
		-- Off the ball and planted: a hand up calling for it now and then, or hands on hips in a
		-- dead ball.
		if ex.wait and ex.wait > 1.2 then
			local w = smooth((ex.wait - 1.2) / 0.4) * (1 - g)
			if h01(k, math.floor(clock / 4)) < 0.35 then
				p.arms[2] = p.arms[2]:Lerp(arm(0.3, -2.5), w)
				p.elbows[2] = lerp(p.elbows[2], 0.4, w)
			end
		end
	end
	-- Catching: both hands out to meet the ball.
	local c = ex.catch or 0
	if c > 0 then
		local reach = arm(0.3, -1.25)
		local reachL = arm(-0.3, -1.25)
		p.arms[1] = p.arms[1]:Lerp(reachL, c)
		p.arms[2] = p.arms[2]:Lerp(reach, c)
		p.elbows[1] = lerp(p.elbows[1], 0.45, c)
		p.elbows[2] = lerp(p.elbows[2], 0.45, c)
	end
	-- Jumps: legs load (a crouch, arms swinging back), extend in the air, and soak up the landing.
	if part == "load" then
		local w = smooth(prog)
		local deep = if act == "layup" or act == "putback" then 0.6 else 1.0
		p.legs = { { lerp(p.legs[1][1], -0.55 * deep, w), lerp(p.legs[1][2], 1.05 * deep, w), 0.12 }, { lerp(p.legs[2][1], -0.55 * deep, w), lerp(p.legs[2][2], 1.05 * deep, w), 0.12 } }
		p.lean += 0.22 * w * deep
	elseif part == "air" then
		if act == "layup" or act == "putback" then
			-- The drive knee up, the take-off leg trailing.
			p.legs = { { 0.25, 0.35, 0.05 }, { -1.25, 1.55, 0.05 } }
		elseif act == "dunk" or act == "hang" then
			p.legs = { { -0.5, 1.1, 0.12 }, { -0.25, 0.85, 0.12 } }
		else
			local tuck = math.sin(math.pi * prog)
			p.legs = { { -0.08 - 0.12 * tuck, 0.1 + 0.4 * tuck, 0.07 }, { -0.05 - 0.1 * tuck, 0.1 + 0.32 * tuck, 0.07 } }
		end
		p.lean *= 0.4
	elseif part == "land" then
		local w = math.sin(math.pi * clamp01(prog)) -- (down and back up)
		p.legs = { { lerp(p.legs[1][1], -0.5, w), lerp(p.legs[1][2], 0.95, w), 0.14 }, { lerp(p.legs[2][1], -0.5, w), lerp(p.legs[2][2], 0.95, w), 0.14 } }
		p.lean += 0.2 * w
	end
	return p
end

-- Leg-cycle speed (radians/s) for moving at `speed` studs/s, for a figure `k` studs per unit: a
-- longer stride the faster they go and the taller they are, so the feet keep pace with the floor.
function Motion.cadence(speed: number, k: number): number
	if speed < 0.4 then
		return 0
	end
	local hz = math.clamp(0.95 + 0.032 * speed, 0.95, 1.75)
	return 2 * math.pi * hz * (k / 7.68) ^ -0.35
end

Motion.GAIT = GAIT
Motion.KEEP = KEEP
return Motion
