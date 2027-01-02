--!nocheck
-- Films a player running about with and without client/AvatarMotion, side by side, for film.mjs to draw.
--
--   lune run tools/emulate/avatarmotion.luau build/place.rbxl build/avatar.json [size 1] [stub|tall]
--
-- The walk under it is a stand-in for Roblox's own (which can't be read here). What's laid over it is the
-- real module's, run each frame on a jointed body. They set off, sprint, bend left and right, jump, and stop.

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Instance, Vector3, CFrame = roblox.Instance, roblox.Vector3, roblox.CFrame
local Emu = require("./roblox")
local Gui = require("./gui")
local rig = require("./r15")

local place, out = process.args[1], process.args[2]
local s = tonumber(process.args[3] or "") or 1
local emu = Emu.load(place)
local game = emu.game
local Feel = emu.require(game:GetService("ReplicatedStorage").Shared.AvatarFeel)
local FPS = 60
local A = CFrame.Angles

-- What it does to a body, before the film: feet stay put as the knees bend, a left turn leans left and looks
-- left, nothing's put on twice, and a joint comes back to its own.
do
	local near = function(a, b) return (a - b).Magnitude < 1e-3 end
	local body, st = { hip = 2.1, thigh = 0.83, shin = 0.75 }, Feel.new()
	for _, dip in { 0.1, 0.4, 0.8 } do
		st.dip = dip
		local t = Feel.adds(st, body)
		local foot = t.Root * t.LeftHip * CFrame.new(0, -body.thigh, 0) * t.LeftKnee * CFrame.new(0, -body.shin, 0) * t.LeftAnkle
		assert(near(foot.Position, Vector3.new(0, -body.thigh - body.shin, 0)) and foot.UpVector.Y > 0.9999, `foot moved at {dip}`)
	end
	st = Feel.new()
	st.roll, st.turn = 0.15, 2
	local t = Feel.adds(st, body)
	assert(t.Root.UpVector.X < -0.05 and t.Neck.LookVector.X < 0, "left is left")
	local Motion = emu.require(game:GetService("StarterPlayer").StarterPlayerScripts.Client.AvatarMotion)
	local own = A(0.3, 0, 0)
	local joint = { name = "Waist", it = { Transform = own, Parent = true }, base = CFrame.new(), put = nil }
	local add = { Waist = A(0, 0, 0.2) }
	for _ = 1, 100 do
		Motion._lay({ joint }, add)
	end
	assert(near(joint.it.Transform.UpVector, (add.Waist * own).UpVector), "put on twice")
	joint.it.Transform = A(0.5, 0, 0) -- (its animation moves on)
	Motion._lay({ joint }, add)
	assert(near(joint.it.Transform.UpVector, (add.Waist * A(0.5, 0, 0)).UpVector), "follows its animation")
	Motion._off({ joint })
	assert(near(joint.it.Transform.UpVector, A(0.5, 0, 0).UpVector), "comes back")
	print("checks ok")
end

-- Parent part, child part, the attachment both have.
local JOINTS = {
	{ "Waist", "LowerTorso", "UpperTorso" }, { "Neck", "UpperTorso", "Head" },
}
for _, side in { "Left", "Right" } do
	for _, j in { { "Hip", "LowerTorso", "UpperLeg" }, { "Knee", "UpperLeg", "LowerLeg" }, { "Ankle", "LowerLeg", "Foot" }, { "Shoulder", "UpperTorso", "UpperArm" }, { "Elbow", "UpperArm", "LowerArm" }, { "Wrist", "LowerArm", "Hand" } } do
		table.insert(JOINTS, { side .. j[1], if j[2]:find("Torso") then j[2] else side .. j[2], side .. j[3] })
	end
end
local folder = Instance.new("Folder")
folder.Parent = game.Workspace

local function at(part, name)
	return CFrame.new(part:FindFirstChild(name .. "RigAttachment").Position)
end

local SKIN, SHIRT, TROUSERS, SHOE, HAIR = "#e0a878", "#e8503a", "#2f4a78", "#f2f2f2", "#3b2519"
local function person(x, with)
	local m = rig(s)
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
	return { m = m, x = x, with = with, state = Feel.new(), body = { hip = (thigh + shin) * 1.28, thigh = thigh, shin = shin }, phase = 0 }
end

-- How they go: speed, turning and height at a time.
local function course(t)
	local speed = if t < 0.5 then 0 elseif t < 6.7 then math.min(26, (t - 0.5) * 80) else math.max(0, 26 - (t - 6.7) * 110)
	local turn = if t > 1.6 and t < 2.9 then 1.9 elseif t > 3.1 and t < 4.4 then -1.9 else 0
	local function hop(from)
		local u = t - from
		local y = 50 * u - 98.1 * u * u
		return if u > 0 and y > 0 then y else 0, if u > 0 and y > 0 then 50 - 196.2 * u else 0
	end
	local y1, v1 = hop(5)
	local y2, v2 = hop(7.5)
	return speed, turn, y1 + y2, v1 + v2
end

-- (A stand-in for Roblox's run: legs, arms and a little bounce.)
local function runPose(p, k)
	local c, t = p.phase, {}
	t.Root = CFrame.new(0, math.abs(math.sin(c)) * 0.12 * k * s, 0)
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

local people = { person(-3.2, false), person(3.2, true) }
local stand = s * (0.2 + 0.83 + 0.75 + 0.1 + 0.15)
local order, parts, frames, cams = {}, {}, {}, {}
for _, d in folder:GetDescendants() do
	if d:IsA("BasePart") then
		table.insert(order, d)
		table.insert(parts, Gui.partOf(d))
	end
end
-- (Posts to run past, so the bends and the speed can be seen.)
for i = 0, 50 do
	for _, e in { -1, 1 } do
		local d = Instance.new("Part")
		d.Size, d.Color = Vector3.new(0.5, 0.06, 2.4), roblox.Color3.fromHex("#8f897c")
		d.CFrame = CFrame.new(e * 9, 0.03, -i * 6)
		table.insert(order, d)
		table.insert(parts, Gui.partOf(d))
	end
end
local heading, pos, seen, high = 0, Vector3.zero, nil, 0
for f = 0, math.floor(8.8 * FPS) - 1 do
	local t = f / FPS
	local speed, turn, y, vy = course(t)
	heading += turn / FPS
	local face = A(0, heading, 0)
	local v = face:VectorToWorldSpace(Vector3.new(0, vy, -speed))
	pos += Vector3.new(v.X, 0, v.Z) / FPS
	for _, p in people do
		p.phase += speed / FPS * 0.42 / s
		local t2 = if y > 0 then airPose(p) else runPose(p, math.min(1, speed / 20))
		p.air = (p.air or 0) + ((if y > 0 then 1 else 0) - (p.air or 0)) * 0.25
		if p.last then
			for n, c in t2 do
				t2[n] = p.last[n] and p.last[n]:Lerp(c, 0.45) or c
			end
		end
		p.last = table.clone(t2)
		if p.with then
			Feel.step(p.state, v, 1 / FPS, true)
			for n, c in Feel.adds(p.state, p.body) do
				t2[n] = c * (t2[n] or CFrame.new())
			end
		end
		-- (Both run the same line, side by side.)
		draw(p, CFrame.new(pos.X, stand + y, pos.Z) * CFrame.new(p.x, 0, 0) * face, t2)
	end
	seen = if seen then seen:Lerp(pos, 0.3) else pos
	local up = math.max(0, y - 2) * 0.8
	high = high + (up - high) * 0.2
	local eye = seen + Vector3.new(6.5, 6, 18)
	cams[f + 1] = { from = { eye.X, eye.Y, eye.Z }, at = { seen.X, 3 + high, seen.Z } }
	local row = {}
	for i, d in order do
		local c = { d.CFrame:GetComponents() }
		for j = 1, 12 do
			row[(i - 1) * 12 + j] = math.round(c[j] * 10000) / 10000
		end
	end
	frames[f + 1] = row
end
fs.writeFile(out, serde.encode("json", { fps = FPS, parts = parts, frames = frames, cams = cams, width = 24 }))
print(`filmed {#frames} frames`)
