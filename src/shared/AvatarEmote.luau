--!strict
-- A player's wave, cheer or sit: what their body does, and how it comes and goes. client/Emotes says which;
-- client/AvatarMotion lays it over Roblox's own animation, as it does the rest.

local AvatarIdle = require("./AvatarIdle")

local AvatarEmote = {}

AvatarEmote.LIST = { "wave", "cheer", "sit" }
-- Seconds one goes on for. (Sitting: till they get up.)
local LASTS: { [string]: number } = { wave = 2.5, cheer = 2.45 }
local IN: { [string]: number } = { wave = 0.28, cheer = 0.24, sit = 0.55 }
local OUT: { [string]: number } = { wave = 0.34, cheer = 0.3, sit = 0.38 }
local HOPS, HOP = 4, 0.52 -- a cheer's: how many, and the seconds each takes

export type State = { what: string?, t: number, off: number?, from: number }

function AvatarEmote.new(): State
	return { what = nil, t = 0, off = nil, from = 0 }
end

function AvatarEmote.known(what: unknown): boolean
	return type(what) == "string" and table.find(AvatarEmote.LIST, what) ~= nil
end

local function ease(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

-- How much of it's on (0 to 1).
function AvatarEmote.on(s: State): number
	local what = s.what
	if not what then
		return 0
	end
	local k = ease(s.t / IN[what])
	return if s.off then s.from * (1 - ease(s.off / OUT[what])) else k
end

-- They start one. `there`: they've been at it (someone already sat as you come by).
function AvatarEmote.begin(s: State, what: string, there: boolean?)
	s.what, s.t, s.off, s.from = what, if there then IN[what] else 0, nil, 0
end

-- They stop, from wherever they'd got to.
function AvatarEmote.stop(s: State)
	if s.what and not s.off then
		s.from = AvatarEmote.on(s)
		s.off = 0
	end
end

-- One frame.
function AvatarEmote.step(s: State, dt: number)
	local what = s.what
	if not what then
		return
	end
	s.t += dt
	if s.off then
		s.off += dt
		if s.off >= OUT[what] then
			s.what, s.off = nil, nil
		end
	elseif LASTS[what] and s.t >= LASTS[what] - OUT[what] then
		AvatarEmote.stop(s)
	end
end

-- Each joint's turn while it's on, and how much of the way to take it there.
function AvatarEmote.pose(s: State, body: AvatarIdle.Body): ({ [string]: CFrame }, number)
	local A = CFrame.Angles
	local t: { [string]: CFrame } = {}
	local k = AvatarEmote.on(s)
	local long = body.thigh + body.shin
	if s.what == "wave" then
		-- The arm out to the side and up from the elbow, palm forward; the forearm swings, the hand a little behind it.
		local w = s.t * math.pi * 2 * 1.9
		t.RightShoulder = A(0, 0, 2.02) * A(0, -1.5, 0)
		t.RightElbow = A(0.56 + math.sin(w) * 0.44, 0, 0)
		t.RightWrist = A(math.sin(w - 0.8) * 0.22, 0, 0)
		t.Neck = A(0.05, -0.06, -0.07 + math.sin(w * 0.5) * 0.02)
		t.Waist = A(0, -0.05, 0.045)
		return t, k
	elseif s.what == "cheer" then
		-- Little hops, both fists going up with them: knees give, off the floor, and knees give again.
		local n = s.t / HOP
		local u = if n < HOPS then n % 1 else 0
		local air = math.clamp((u - 0.28) / 0.5, 0, 1)
		local up = 4 * air * (1 - air) * 0.3 * long * k
		local dip = (if u < 0.28 then math.sin(u / 0.28 * math.pi) else math.sin(math.clamp((u - 0.78) / 0.22, 0, 1) * math.pi) * 0.6) * 0.14 * long * k
		local root = CFrame.new(0, up - dip, 0)
		t.Root = root
		-- (Toes and knees trail a little in the air.)
		AvatarIdle.legs(t, root, body, function(e: number): Vector3
			return Vector3.new(e * 0.03 * long, up * 0.82, up * 0.25)
		end)
		local punch = math.sin(math.clamp((u - 0.12) / 0.6, 0, 1) * math.pi)
		for _, e in { -1, 1 } do
			local side = if e < 0 then "Left" else "Right"
			t[side .. "Shoulder"] = A(0.15, 0, e * (2.2 + punch * 0.4)) * A(0, -e * 0.9, 0)
			t[side .. "Elbow"] = A(0.72 - punch * 0.67, 0, 0)
			t[side .. "Wrist"] = CFrame.identity
		end
		t.Neck = A(0.12 + punch * 0.1, 0, 0)
		t.Waist = A(0.06 * punch, 0, 0)
		return t, k
	elseif s.what == "sit" then
		-- Down onto the floor, knees up and feet flat in front. (Worked out for each moment on the way, so the feet
		-- never leave the floor.) The hands on their knees: client/AvatarMotion, which knows where those are.
		local root = CFrame.new(0, -k * (body.seat or long), k * long * 0.2)
		t.Root = root * A(0.06 * k, 0, 0)
		AvatarIdle.legs(t, t.Root, body, function(e: number): Vector3
			return Vector3.new(e * 0.1 * long * k, (body.sunk or 0) * k, -0.66 * long * k)
		end)
		local breath = math.sin(s.t * 1.6) * 0.012
		t.Waist = A((-0.14 + breath) * k, 0, 0)
		t.Neck = A((0.06 - breath) * k, 0, 0)
		return t, math.min(1, k * 5)
	end
	return t, 0
end

return AvatarEmote
