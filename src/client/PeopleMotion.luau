--!strict
-- How people move: plays the clips made in Blender (tools/anim/people.py, baked into
-- shared/PeopleMoves) on client/TownLife's figures. Walking and jogging keep each foot where it
-- lands; standing and sitting run through little things people do (shifting their weight, folding
-- their arms, checking the time, leaning on their knees), each person in an order of their own; and
-- going from one to another eases over rather than snapping.
--
--   PeopleMotion.pose(fig, what, now, stride?, seat?)  a Pose for TownLife.pose
--     what    "walk" or "jog" (stride: how far through their steps, in radians, as TownLife counts
--             it), "stand", "sit" (seat: how high the hips are), "chat" (standing, talking), or one
--             clip by name ("wave", "folded"...), looped
--     now     seconds, on any clock that runs on
--   PeopleMotion.steps(fig, what, studs)  how far through their steps walking that far takes someone
--             their size, so a foot on the ground stays there

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Moves = require(Shared:WaitForChild("PeopleMoves")) :: any

local PeopleMotion = {}

-- The clips' channels (tools/anim/people.py CHANNELS).
local SWAY, HIP, LEAN, TWIST, ROLL, NOD, LOOK, TILT = 1, 2, 3, 4, 5, 6, 7, 8
local LEG = { 9, 13 } -- (each: swing, knee, spread, foot)
local ARM = { 17, 21 } -- (each: pitch, out, turn, elbow)
local COUNT = 24

local EASE = 0.35 -- seconds from one kind of move into another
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

type State = { what: string, since: number, out: { number }, from: { number }? }

function PeopleMotion.steps(fig: any, what: string, studs: number): number
	return studs / fig.k * STEPS[what]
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

function PeopleMotion.pose(fig: any, what: string, now: number, stride: number?, seat: number?): any
	local seed: number = fig.seed or 0 -- (their own: from their name)
	local style = if fig.human then Moves.human else Moves.blocky
	local st: State? = fig.motion
	if not st then
		st = { what = what, since = now - 1, out = table.create(COUNT, 0) }
		fig.motion = st
	end
	local s = st :: State
	if s.what ~= what then
		s.from = table.clone(s.out)
		s.what = what
		s.since = now
	end
	local out = s.out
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
		local w = (now - s.since) / EASE
		if w >= 1 or w < 0 then
			s.from = nil
		else
			w = smooth(w)
			for c = 1, COUNT do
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

return PeopleMotion
