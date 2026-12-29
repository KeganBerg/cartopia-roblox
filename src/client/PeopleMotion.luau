--!strict
-- How people move: plays the clips made in Blender (tools/anim/people.py, baked into
-- shared/PeopleMoves) on client/TownLife's figures. Walking and jogging keep each foot where it
-- lands; standing and sitting run through little things people do (shifting their weight, folding
-- their arms, checking the time, leaning on their knees), each person in an order of their own; and
-- going from one to another eases over rather than snapping.
--
--   PeopleMotion.pose(fig, what, now, stride?, seat?, effort?)  a Pose for TownLife.pose
--     what    "walk" or "jog" (stride: how far through their steps, in radians, as TownLife counts
--             it), "stand", "sit" (seat: how high the hips are), "chat" (standing, talking), or one
--             clip by name ("wave", "folded"...), looped
--             "round": stepping round where they stand (stride: from PeopleMotion.shuffle)
--     now     seconds, on any clock that runs on
--             effort: how much of a stride they take (nil: a full one), from PeopleMotion.effort
--   PeopleMotion.steps(fig, what, studs, effort?)  how far through their steps walking that far takes
--             someone their size, so a foot on the ground stays there
--   PeopleMotion.pace(v, top, room, dt)  their speed a moment on: nobody's off at full pace in one
--             step, nor stops dead (room: how many studs till they've to stand still)
--   PeopleMotion.turn(fig, heading, want, dt, v)  the way they face a moment on, and how much is left to turn

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Moves = require(Shared:WaitForChild("PeopleMoves")) :: any

local PeopleMotion = {}

-- The clips' channels (tools/anim/people.py CHANNELS).
local SWAY, HIP, LEAN, TWIST, ROLL, NOD, LOOK, TILT = 1, 2, 3, 4, 5, 6, 7, 8
local LEG = { 9, 13 } -- (each: swing, knee, spread, foot)
local ARM = { 17, 21 } -- (each: pitch, out, turn, elbow)
local COUNT = 24
local YAW = 25 -- (after the clips' own: how far each leg's turned under the hips, left and right)
local ALL = 26

local EASE = 0.35 -- seconds from one kind of move into another
local SEAT = 0.75 -- and down onto a seat, or up off it
local GO, SLOW = 9, 7 -- studs a second squared: picking up their pace, and easing off it
local LEAST = 0.35 -- the shortest step anyone takes, of a full stride
local ROUND = 0.7 -- radians each step takes them round, turning where they stand
local SLOT = 9.5 -- seconds each standing or sitting clip gets (one that's done early rests)
local TAU = 2 * math.pi
-- Radians of stride to the figure unit (tools/anim/people.py's gaits: a loop is TAU over this).
local STEPS: { [string]: number } = { walk = 14, jog = 10 }

-- What people standing, sitting and chatting get up to, the likeliest more than once.
local LISTS: { [string]: { string } } = {
	stand = { "shift", "folded", "shift", "hips", "watch", "shift", "think" },
	sit = { "sit", "sitForward", "sit", "sitTalk" },
	chat = { "talk", "shift", "talk", "folded", "talk", "hips" },
}

type State = { what: string, since: number, out: { number }, from: { number }?, ease: number? }

local still: { [any]: { number } } = {} -- (each style, stood still)


function PeopleMotion.steps(fig: any, what: string, studs: number, effort: number?): number
	return studs / fig.k * STEPS[what] / (effort or 1)
end

function PeopleMotion.effort(v: number, top: number): number
	return math.clamp(v / math.max(top, 0.1), LEAST, 1)
end

function PeopleMotion.pace(v: number, top: number, room: number, dt: number): number
	-- (Never so slow that they don't get there.)
	local want = math.min(top, math.max(0.9, math.sqrt(2 * SLOW * math.max(room, 0))))
	return v + math.clamp(want - v, -2 * SLOW * dt, GO * dt)
end

function PeopleMotion.turn(fig: any, heading: number, want: number, dt: number, v: number): (number, number)
	local left = (want - heading + math.pi) % TAU - math.pi
	-- (On the spot they step round, a foot off the ground before they're turning fast; walking, they
	-- swing into it.)
	local quick = 6
	if v <= 0.5 then
		quick = if math.abs(left) < 0.05 then 0 else math.min(3.6, (fig.spin or 0) + 9 * dt)
		fig.spin = quick
		quick = math.max(quick, 0.3)
	end
	local most = quick * dt
	local by = math.clamp(left * math.min(1, dt * 9), -most, most)
	return heading + by, left - by
end

-- Stepping round on the spot by `by` radians: how far through their steps that takes them.
function PeopleMotion.shuffle(fig: any, by: number): number
	if by ~= 0 then
		fig.side = math.sign(by)
	end
	return math.abs(by) / ROUND * math.pi
end

local function smooth(x: number): number
	return x * x * (3 - 2 * x)
end

-- Reads a clip `u` of the way through (0 to 1; it loops) into `out`.
local function read(clip: any, u: number, out: { number })
	local n = clip.n
	local f = (u % 1) * n
	local i = math.floor(f)
	local w = f - i
	local a, b = i % n + 1, (i + 1) % n + 1
	local ch = clip.ch
	for c = 1, COUNT do
		local v = ch[c]
		if type(v) == "table" then
			local x = v[a]
			out[c] = x + (v[b] - x) * w
		else
			out[c] = v
		end
	end
end

local function stood(style: any): { number }
	local rest = still[style]
	if not rest then
		rest = table.create(COUNT, 0)
		read(style.shift, 0, rest)
		still[style] = rest
	end
	return rest
end

function PeopleMotion.pose(fig: any, what: string, now: number, stride: number?, seat: number?, effort: number?): any
	local seed: number = fig.seed or 0 -- (their own: from their name)
	local style = if fig.human then Moves.human else Moves.blocky
	local st: State? = fig.motion
	if not st then
		st = { what = what, since = now - 1, out = table.create(ALL, 0) }
		fig.motion = st
	end
	local s = st :: State
	if s.what ~= what then
		s.from = table.clone(s.out)
		s.ease = if what == "sit" or s.what == "sit" then SEAT else EASE
		s.what = what
		s.since = now
	end
	local out = s.out
	out[YAW], out[YAW + 1] = 0, 0
	local list = LISTS[what]
	local gait = what == "walk" or what == "jog"
	if gait then
		-- (TownLife's stride has side A's leg furthest forward at a quarter turn: that's where its
		-- heel lands, which is where the clip starts.)
		read(style[what], (stride or 0) / TAU - 0.25, out)
		-- No two people walk quite alike: how much they swing their arms and turn their shoulders,
		-- and how upright they are.
		local k = 0.8 + (seed % 97) / 97 * 0.45
		out[TWIST] *= k
		out[LEAN] += (seed % 53) / 53 * 0.05 - 0.025
		for _, c in ARM do
			out[c] *= k
			out[c + 3] *= 0.75 + (seed % 71) / 71 * 0.6
		end
		if effort and effort < 1 then
			-- (Short steps: part way between standing and a full stride.)
			local rest = stood(style)
			for c = 1, COUNT do
				out[c] = rest[c] + (out[c] - rest[c]) * effort
			end
		end
	elseif what == "round" then
		-- One foot stays where it is while they turn over it, and the other's lifted round ahead.
		local rest, side = stood(style), fig.side or 1
		for c = 1, COUNT do
			out[c] = rest[c]
		end
		for i, c in LEG do
			local u = ((stride or 0) / math.pi + i - 1) % 2
			if u < 1 then
				out[YAW + i - 1] = side * ROUND * (0.5 - u)
			else
				local up = math.sin((u - 1) * math.pi)
				out[YAW + i - 1] = side * ROUND * (smooth(u - 1) - 0.5)
				out[c] -= 0.3 * up
				out[c + 1] += 0.62 * up
			end
		end
	elseif list then
		local t = now + seed % 1009 * 1.37
		local slot = math.floor(t / SLOT)
		local clip = style[list[(slot * 5 + seed + slot // #list * 3) % #list + 1]]
		read(clip, math.min((t % SLOT) * clip.fps / clip.n, 1), out)
	else
		local clip = style[what]
		read(clip, (now - s.since) * clip.fps / clip.n, out)
	end
	if seat then
		out[HIP] = seat
	end
	local from = s.from
	if from then
		local w = (now - s.since) / (s.ease or EASE)
		if w >= 1 or w < 0 then
			s.from = nil
		else
			w = smooth(w)
			for c = 1, ALL do
				out[c] = from[c] + (out[c] - from[c]) * w
			end
		end
	end
	local legs, arms = {}, {}
	for i, side in { -1, 1 } do
		local l, a = LEG[i], ARM[i]
		legs[i] = { out[l], out[l + 1], out[l + 2] }
		arms[i] = CFrame.Angles(0, 0, side * out[a + 1]) * CFrame.Angles(out[a], 0, 0) * CFrame.Angles(0, -side * out[a + 2], 0)
	end
	return {
		exact = true,
		sway = out[SWAY],
		hip = out[HIP],
		lean = out[LEAN],
		twist = out[TWIST],
		roll = out[ROLL],
		nod = out[NOD],
		look = out[LOOK],
		tilt = out[TILT],
		legs = legs,
		feet = { out[LEG[1] + 3], out[LEG[2] + 3] },
		yaw = { out[YAW], out[YAW + 1] },
		arms = arms,
		elbows = { out[ARM[1] + 3], out[ARM[2] + 3] },
	}
end

-- A guard on their round at `pace` studs a second (too quick for a stroll: a steady trot) or stood
-- at the end of it, a flashlight held up in their right hand and their eyes where it points.
function PeopleMotion.guard(fig: any, walking: boolean, now: number, pace: number): any
	local pose = PeopleMotion.pose(fig, if walking then "jog" else "shift", now, if walking then PeopleMotion.steps(fig, "jog", now * pace) else nil)
	pose.lean *= 0.5
	pose.twist *= 0.35
	pose.look = math.sin(now * 0.7) * 0.12
	pose.nod = 0.04
	pose.arms[2] = CFrame.Angles(-1.25 - math.sin(now * 1.6) * 0.02, 0, 0) * CFrame.Angles(0, 0, 0.04)
	pose.elbows[2] = 0
	return pose
end

local function mix(a: number, b: number, w: number): number
	return a + (b - a) * w
end

-- How far a leg bent `a` at the hip and `b` at the knee, spread `out`, reaches down (figure units).
local function reach(fig: any, a: number, b: number, out: number): number
	return (fig.thigh * math.cos(a) + fig.shin * math.cos(a + b)) * math.cos(out)
end

-- Someone gliding on ice skates, `stride` of the way through their pushes (radians): riding one bent
-- leg while the other pushes out to the side behind, then swings back in under them. Their weight goes
-- over to the skate they're riding, and they glide off a little that way. Also returns that weight
-- (-1 to 1, their +x side), for whoever stands them on the ice. `clasped`: hands behind their back.
function PeopleMotion.skate(fig: any, stride: number, clasped: boolean): (any, number)
	local u = stride / TAU
	local weight = -math.sin(stride)
	local legs, feet, arms = {}, {}, {}
	local low = 0
	for i, side in { -1, 1 } do
		local v = (u + (if side > 0 then 0.5 else 0)) % 1
		local swing, knee, spread, foot = -0.55, 0.95, 0, 0
		if v > 0.45 and v < 0.75 then
			-- The push: out and back till the leg's straight.
			local w = smooth((v - 0.45) / 0.3)
			swing, knee, spread, foot = mix(-0.55, 0.22, w), mix(0.95, 0.12, w), 0.45 * w, 0.2 * w
		elseif v >= 0.75 then
			-- And back in, the skate just off the ice.
			local w = smooth((v - 0.75) / 0.25)
			swing, spread, foot = mix(0.22, -0.55, w), 0.45 * (1 - w), 0.2 * (1 - w)
			knee = mix(0.12, 0.95, w) + math.sin(math.pi * w) * 0.45
		end
		legs[i] = { swing, knee, spread }
		feet[i] = foot
		low = math.max(low, reach(fig, swing, knee, spread))
		arms[i] = if clasped
			then CFrame.Angles(0.55, 0, 0) * CFrame.Angles(0, 0, -side * 0.22)
			else CFrame.Angles(0, 0, side * (0.3 + 0.1 * math.abs(weight))) * CFrame.Angles(side * weight * 0.6 - 0.1, 0, 0)
	end
	return {
		exact = true,
		sway = 0,
		hip = low + fig.ankle,
		lean = 0.3,
		twist = weight * 0.14,
		roll = -weight * 0.05,
		nod = -0.24,
		look = 0,
		tilt = 0,
		legs = legs,
		feet = feet,
		arms = arms,
		elbows = if clasped then { 0, 0 } else { 0.55 + weight * 0.2, 0.55 - weight * 0.2 },
	}, weight
end

-- Someone on skis, knees bent `bend` radians and tipped `lean` into a turn (to their +x side positive;
-- they're stood tipped over that far): the outside leg long and the inside one folded up, so both skis
-- are on the snow, and their chest held back upright over them. `push`: -1 to 1, planting one pole and
-- then the other (0 gliding).
function PeopleMotion.ski(fig: any, bend: number, lean: number, push: number): any
	local full = fig.thigh + fig.shin
	-- (Both shares of the leg bent alike, so the boot stays under the hip.)
	local hip = full * math.cos(bend)
	local apart = fig.hx * math.tan(math.clamp(lean, -0.6, 0.6))
	local legs, arms = {}, {}
	for i, side in { -1, 1 } do
		local a = math.acos(math.clamp((hip - side * apart) / full, 0.45, 0.995))
		legs[i] = { -a, 2 * a, 0 }
		arms[i] = CFrame.Angles(0, 0, side * 0.34) * CFrame.Angles(-0.32 + side * push * 0.45, 0, 0)
	end
	local fold = 0.18 + bend * 0.55
	return {
		exact = true,
		flat = true,
		sway = 0,
		hip = hip + fig.ankle,
		lean = fold,
		twist = -lean * 0.25,
		roll = lean * 0.45,
		nod = -fold * 0.6,
		look = lean * 0.5,
		tilt = lean * 0.25,
		legs = legs,
		arms = arms,
		elbows = { 0.85 + push * 0.3, 0.85 - push * 0.3 },
	}
end

-- Someone swimming, face down (or lying on a board, `paddling` with both arms), their hips `hip` up from
-- their feet. (Whoever draws them lays them flat on the water.)
function PeopleMotion.swim(now: number, paddling: boolean, hip: number): any
	-- (Each arm comes over out of the water with its elbow bent, reaches ahead, and pulls down through it;
	-- the body rolls with it, and now and then they turn their head up for air.)
	local arms, legs, elbows = {}, {}, {}
	for i, sd in { -1, 1 } do
		local stroke = if paddling then now * 2.4 else now * 2.2 + i * math.pi
		arms[i] = CFrame.Angles(0, 0, sd * 0.15) * CFrame.Angles(stroke % (2 * math.pi), 0, 0)
		elbows[i] = 0.2 + math.max(0, math.sin(stroke)) * 1.1
		local kick = if paddling then 0.05 else math.sin(now * 6 + i * math.pi) * 0.22
		legs[i] = { kick, if paddling then 0.1 else 0.22 + math.sin(now * 6 + i * math.pi - 1.2) * 0.18 }
	end
	local roll = if paddling then 0 else math.sin(now * 2.2)
	return { hip = hip, lean = if paddling then -0.16 else 0, twist = roll * 0.28, nod = -0.9, look = math.max(0, roll) ^ 3 * (if not paddling and math.floor(now * 2.2 / (2 * math.pi)) % 2 == 0 then 0.9 else 0), legs = legs, arms = arms, elbows = elbows }
end

-- Where someone riding or driving looks: into the bend they're taking, ahead over the brakes, and about
-- them now and then when they're stood waiting. `at` is their vehicle's place this frame. Returns how
-- far to turn, tip over and nod their head (radians, for a Pose's look, tilt and nod).
function PeopleMotion.rider(fig: any, at: CFrame, now: number): (number, number, number)
	local look = at.LookVector
	local yaw = math.atan2(-look.X, -look.Z)
	local r = fig.ride
	if not r or now <= r.now or now - r.now > 0.5 or (at.Position - r.at).Magnitude > 30 then
		-- (Just come into view, or put somewhere else.)
		r = { yaw = yaw, at = at.Position, now = now, turn = 0, speed = 0, slow = 0, still = 0 }
		fig.ride = r
		return 0, 0, 0
	end
	local dt = now - r.now
	local turned = (yaw - r.yaw + math.pi) % TAU - math.pi
	local speed = (at.Position - r.at).Magnitude / dt
	local e = 1 - math.exp(-5 * dt)
	r.turn += (math.clamp(turned / dt * 0.55, -0.6, 0.6) - r.turn) * e
	r.slow += (math.clamp((r.speed - speed) / dt * 0.004, -0.04, 0.12) - r.slow) * e
	r.speed += (speed - r.speed) * e
	r.still += ((if speed < 1 then 1 else 0) - r.still) * (1 - math.exp(-2 * dt))
	r.yaw, r.at, r.now = yaw, at.Position, now
	-- (A look one way, back ahead, a look the other.)
	local k = now * 0.55 + (fig.seed or 0) % 97
	local about = math.sin(k) * math.max(0, math.sin(k * 0.37)) ^ 0.5 * 0.6 * r.still
	return r.turn + about, -r.turn * 0.25, r.slow
end

return PeopleMotion
