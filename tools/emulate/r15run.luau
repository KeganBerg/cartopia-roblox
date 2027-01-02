--!nocheck
-- The stand-in R15 body (r15.luau) with its joints, running, jumping and standing: for tools that film what the
-- game lays over a player's own animations. The run is a stand-in for Roblox's own, which can't be read here.
--
--   local p = Body.new(size, folder)      p.stand: its root's height; p.body: its legs, for shared/AvatarFeel
--   Body.step(p, root, speed, air, dt, over)   `over(pose)` may change the pose: a CFrame a joint

local roblox = require("@lune/roblox")
local Instance, Vector3, CFrame = roblox.Instance, roblox.Vector3, roblox.CFrame
local rig = require("./r15")
local A = CFrame.Angles

local Body = {}

-- Parent part, child part, the attachment both have.
local JOINTS = {
	{ "Waist", "LowerTorso", "UpperTorso" }, { "Neck", "UpperTorso", "Head" },
}
for _, side in { "Left", "Right" } do
	for _, j in { { "Hip", "LowerTorso", "UpperLeg" }, { "Knee", "UpperLeg", "LowerLeg" }, { "Ankle", "LowerLeg", "Foot" }, { "Shoulder", "UpperTorso", "UpperArm" }, { "Elbow", "UpperArm", "LowerArm" }, { "Wrist", "LowerArm", "Hand" } } do
		table.insert(JOINTS, { side .. j[1], if j[2]:find("Torso") then j[2] else side .. j[2], side .. j[3] })
	end
end
local function at(part, name)
	return CFrame.new(part:FindFirstChild(name .. "RigAttachment").Position)
end

local SKIN, SHIRT, TROUSERS, SHOE, HAIR = "#e0a878", "#e8503a", "#2f4a78", "#f2f2f2", "#3b2519"
function Body.new(s, folder, slim)
	local m = rig(s, slim)
	m.Parent = folder
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			local n = p.Name
			p.Color = roblox.Color3.fromHex(if n == "Handle" then HAIR elseif n:find("Foot") then SHOE elseif n:find("Leg") or n == "LowerTorso" then TROUSERS elseif n:find("UpperTorso") or n:find("UpperArm") then SHIRT else SKIN)
		end
	end
	-- (The boxes overlap at the joints with their sides level, which flickers: each a hair slimmer than the last.)
	for n, k in { LowerTorso = 0.985, UpperArm = 0.99, LowerArm = 0.95, Hand = 0.91, UpperLeg = 0.965, LowerLeg = 0.93, Foot = 0.96 } do
		for _, e in { "", "Left", "Right" } do
			local p = m:FindFirstChild(e .. n)
			if p then
				p.Size *= Vector3.new(k, 1, k)
			end
		end
	end
	local leg = m.LeftUpperLeg
	local thigh = math.abs(leg.LeftHipRigAttachment.Position.Y - leg.LeftKneeRigAttachment.Position.Y)
	local low = m.LeftLowerLeg
	local shin = math.abs(low.LeftKneeRigAttachment.Position.Y - low.LeftAnkleRigAttachment.Position.Y)
	local foot = m.LeftFoot
	return { m = m, s = s, stand = thigh + shin - m.LowerTorso.LeftHipRigAttachment.Position.Y + foot.LeftAnkleRigAttachment.Position.Y + foot.Size.Y / 2, body = { hip = (thigh + shin) * 1.28, thigh = thigh, shin = shin }, phase = 0 }
end

-- (A stand-in for Roblox's run: legs, arms and a little bounce.)
local function runPose(p, k)
	local c, t = p.phase, {}
	t.Root = CFrame.new(0, math.abs(math.sin(c)) * 0.12 * k * p.s, 0)
	for _, side in { "Left", "Right" } do
		local q = c + if side == "Left" then 0 else math.pi
		local w = math.sin(q)
		t[side .. "Hip"] = A((w * 0.85 + 0.15) * k, 0, 0)
		t[side .. "Knee"] = A(-(0.35 + 0.75 * math.max(0, math.cos(q))) * k, 0, 0)
		t[side .. "Ankle"] = A(0.15 * k, 0, 0)
		t[side .. "Shoulder"] = A(-w * 0.9 * k, 0, 0)
		t[side .. "Elbow"] = A(0.5 * k, 0, 0)
	end
	return t
end
local function airPose(p)
	local t = runPose(p, 0)
	t.LeftHip, t.LeftKnee, t.RightHip, t.RightKnee = A(0.7, 0, 0), A(-0.9, 0, 0), A(-0.1, 0, 0), A(-0.4, 0, 0)
	t.LeftShoulder, t.RightShoulder = A(0.6, 0, -0.5), A(0.6, 0, 0.5)
	return t
end

local function draw(p, root, t)
	local cf = { LowerTorso = root * (t.Root or CFrame.new()) }
	for _, j in JOINTS do
		local a, b = p.m[j[2]], p.m[j[3]]
		cf[j[3]] = cf[j[2]] * at(a, j[1]) * (t[j[1]] or CFrame.new()) * at(b, j[1]):Inverse()
	end
	for n, c in cf do
		p.m[n].CFrame = c
	end
	local h = p.m:FindFirstChildOfClass("Accessory").Handle
	h.CFrame = cf.Head * CFrame.new(p.m.Head.HairAttachment.Position) * CFrame.new(h.HairAttachment.Position):Inverse()
end

function Body.step(p, root, speed, air, dt, over)
	p.phase += speed * dt * 0.42 / p.s
	local t = if air then airPose(p) else runPose(p, math.min(1, speed / 20))
	if p.last then
		for n, c in t do
			t[n] = p.last[n] and p.last[n]:Lerp(c, 1 - 0.55 ^ (dt * 60)) or c
		end
	end
	p.last = table.clone(t)
	if over then
		over(t)
	end
	draw(p, root, t)
end

return Body
