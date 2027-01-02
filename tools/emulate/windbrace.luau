--!nocheck
-- Films a player on foot near a tornado (shared/WindBrace), for film.mjs to draw, and checks it on small, normal
-- and tall bodies with the wind from all round: stood feet stay on the floor, the hand's in front of the face and
-- not in it, nothing jumps, and it all comes back.
--
--   lune run tools/emulate/windbrace.luau build/place.rbxl [build/windbrace.json]

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Instance, Vector3, CFrame = roblox.Instance, roblox.Vector3, roblox.CFrame
local Emu = require("./roblox")
local Gui = require("./gui")
local Body = require("./r15run")

local place, out = process.args[1], process.args[2]
local emu = Emu.load(place)
local game = emu.game
local Brace = emu.require(game:GetService("ReplicatedStorage").Shared.WindBrace)
local Motion = emu.require(game:GetService("StarterPlayer").StarterPlayerScripts.Client.AvatarMotion)
local DT = 1 / 60
local A = CFrame.Angles
local folder = Instance.new("Folder")
folder.Parent = game.Workspace


local function make(s, slim, helmet)
	local p = Body.new(s, folder, slim)
	if helmet then
		-- (A full helmet, visor and all, over the head.)
		local h = p.m:FindFirstChildOfClass("Accessory").Handle
		h.Size = p.m.Head.Size * 1.4
		h.HairAttachment.Position = p.m.Head.HairAttachment.Position
	end
	p.wind = Brace.new()
	p.legs = Motion._legs(p.m, p.body.thigh, p.body.shin)
	return p
end
-- `from`: the way to the funnel, as they face.
local function step(p, root, wind, from, speed)
	Brace.step(p.wind, DT, wind, from, speed or 0, true)
	Body.step(p, root, speed or 0, false, DT, function(pose)
		if p.wind.on > 0 then
			for n, c in Brace.adds(p.wind, p.legs) do
				pose[n] = c * (pose[n] or CFrame.new())
			end
			local k = Brace.arm(p.wind)
			if k > 0 then
				-- (Where the chest and the head are is last frame's, as it is in the game.)
				for n, c in Motion.shield(p.m, p.wind) do
					pose[n] = (pose[n] or CFrame.new()):Lerp(c, k)
				end
			end
		end
	end)
end

for _, kind in { { 0.7 }, { 1 }, { 1.35 }, { 1, slim = true }, { 1, slim = true, helmet = true }, { 1, helmet = true } } do
	local s = kind[1]
	for turn = 0, 315, 45 do
		local yaw = math.rad(turn)
		local from = Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
		local p = make(s, kind.slim, kind.helmet)
		local root = CFrame.new(0, p.stand, 0)
		step(p, root, 0, from)
		local foot, head = p.m.LeftFoot.CFrame.Position.Y, p.m.Head.CFrame.Position
		local home = head
		local low, high, fast, near = 0, 0, 0, math.huge
		for f = 1, 60 * 6 do
			step(p, root, if f < 200 then 1 else 0, from)
			for _, n in { "LeftFoot", "RightFoot" } do
				local y = p.m[n].CFrame.Position.Y - foot
				low, high = math.min(low, y), math.max(high, y)
			end
			local h = p.m.Head.CFrame.Position
			fast = math.max(fast, (h - head).Magnitude / DT)
			head = h
			if f > 90 and f < 200 and Brace.arm(p.wind) > 0.9 then
				local hand = p.m[if p.wind.side < 0 then "LeftHand" else "RightHand"]
				local at = p.m.Head.CFrame:PointToObjectSpace(hand.CFrame.Position)
				local half = (if kind.helmet then p.m:FindFirstChildOfClass("Accessory").Handle else p.m.Head).Size / 2
				near = math.min(near, Vector3.new(math.max(0, math.abs(at.X) - half.X), math.max(0, math.abs(at.Y) - half.Y), math.max(0, math.abs(at.Z) - half.Z)).Magnitude)
			end
		end
		print(string.format((if kind.slim then "slim " else "") .. (if kind.helmet then "helmet " else "") .. "size %.2f wind from %3d: feet %.2f to %.2f, head at most %.1f studs a second, hand %.2f from the head", s, turn, low, high, fast, near))
		assert(low > -0.07 * s and high < 0.09 * s, "a foot's off the floor, or through it")
		assert(fast < 9 * s, "the head jumps")
		assert(near > 0.12 * s, "the hand's in the head")
		assert(p.wind.on == 0 and (head - home).Magnitude < 0.02 * s, "doesn't come back")
		p.m:Destroy()
	end
end
-- The game's own frame (client/AvatarMotion), from the wave they're told to do to the wind: what each joint's left at.
do
	local p = make(1)
	local attr, wind, joints = {}, 0, {}
	local speed = 0
	local who = { GetAttribute = function(_, n) return attr[n] end }
	local root = { CFrame = CFrame.new(0, p.stand, 0), Position = Vector3.new(0, p.stand, 0), AssemblyLinearVelocity = Vector3.zero, Anchored = false }
	local humanoid = { Sit = false, PlatformStand = false, Health = 100, GetState = function() return roblox.Enum.HumanoidStateType.Running end, FindFirstChildOfClass = function() return nil end }
	for _, side in { "", "Left", "Right" } do
		for _, n in if side == "" then { "Root", "Waist", "Neck" } else { "Hip", "Knee", "Ankle", "Shoulder", "Elbow", "Wrist" } do
			table.insert(joints, { name = side .. n, it = { Transform = CFrame.new(), Parent = true }, base = CFrame.new() })
		end
	end
	local Shared = game:GetService("ReplicatedStorage").Shared
	local set = { character = p.m, humanoid = humanoid, root = root, joints = joints, body = p.body, state = emu.require(Shared.AvatarFeel).new(), at = root.Position,
		idle = emu.require(Shared.AvatarIdle).new(1), legs = p.legs, own = {}, bow = 0, bowSide = 1, looked = 0, free = false, cold = false,
		emote = emu.require(Shared.AvatarEmote).new(), brace = Brace.new() }
	Motion.wind = function()
		return wind, Vector3.new(0, 0, -1)
	end
	local function run(seconds)
		for _ = 1, seconds * 60 do
			root.AssemblyLinearVelocity = Vector3.new(0, 0, -speed)
			Motion._one(who, set, DT, true, 10, false)
		end
		local most = 0
		for _, j in joints do
			local c = j.it.Transform
			most = math.max(most, c.Position.Magnitude, math.acos(math.clamp(c.LookVector:Dot(Vector3.new(0, 0, -1)), -1, 1)))
		end
		return most
	end
	assert(run(1) < 0.01, "still to begin with")
	attr.Emote = "wave#1"
	assert(run(1) > 0.5, "waves")
	assert(run(3) < 0.01, "and stops by itself")
	attr.Emote = "sit#2"
	assert(run(3) > 1, "sits")
	wind = 1
	run(1)
	assert(set.emote.what == "sit" and set.brace.on < 0.05, "sat down, they don't brace")
	speed = 10
	run(1)
	assert(set.emote.what == nil and set.brace.on > 0.5, "up and off, into the wind")
	speed = 0
	run(1)
	assert(Brace.arm(set.brace) > 0.9, "stood in it, an arm up")
	wind = 0
	assert(run(4) < 0.01, "and back to nothing")
end
print("checks ok")
if not out then
	return
end
-- Walks up to it from out of its reach, stands, and looks away and back.
local floor = Instance.new("Part")
floor.Size, floor.CFrame, floor.Color = Vector3.new(30, 0.1, 60), CFrame.new(0, -0.05, 0), roblox.Color3.fromHex("#6f8a55")
floor.Parent = folder
local q = make(1)
-- (Leaves on the wind, so it's seen.)
local leaves = {}
for i = 1, 26 do
	local l = Instance.new("Part")
	l.Size, l.Color = Vector3.new(0.34, 0.04, 0.2), roblox.Color3.fromHex(({ "#a5692f", "#7d8f3a", "#c08a3c" })[i % 3 + 1])
	l.Parent = folder
	leaves[i] = { l, (i * 7.3) % 15 - 7.5, (i * 3.7) % 6 + 0.3, (i * 11.9) % 60, i }
end
local order, parts, frames = {}, {}, {}
for _, d in folder:GetDescendants() do
	if d:IsA("BasePart") then
		table.insert(order, d)
		table.insert(parts, Gui.partOf(d))
	end
end
local z, yaw, speed = 21, 0, 0
for f = 1, 60 * 9 do
	local t = f / 60
	speed += ((if t < 3 then 7 else 0) - speed) * 0.15
	z -= speed * DT
	yaw += ((if t > 6 and t < 7.6 then 1.2 else 0) - yaw) * 0.08
	local root = CFrame.new(0, q.stand, z) * A(0, yaw, 0)
	step(q, root, math.clamp(t / 4.5, 0, 1), root:VectorToObjectSpace(Vector3.new(0, 0, -1)), speed)
	local blow = math.clamp(t / 4.5, 0, 1)
	for _, l in leaves do
		l[4] += (4 + 26 * blow) * DT
		local i = l[5]
		local far = if blow * 26 < i - 6 then -50 else 0
		l[1].CFrame = CFrame.new(l[2] + math.sin(t * 2 + i) * 0.6, math.max(0.1, l[3] + math.sin(t * 3 + i * 2) * 0.5) + far, l[4] % 60 - 30) * A(t * (5 + i % 4), t * 3 + i, t * (4 + i % 3))
	end
	local row = {}
	for i, d in order do
		local c = { d.CFrame:GetComponents() }
		for j = 1, 12 do
			row[(i - 1) * 12 + j] = math.round(c[j] * 10000) / 10000
		end
	end
	frames[f] = row
end
fs.writeFile(out, serde.encode("json", { fps = 60, parts = parts, frames = frames, width = 24 }))
print(`filmed {#frames} frames`)
