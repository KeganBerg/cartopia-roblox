--!strict
-- What a skier or snowboarder looks like, for everyone near the camera (client/Skiing moves you;
-- this draws you and everyone else): skis with boots and poles, or a board, worn while a player's
-- "Ski" attribute says so (server/SkiRuns), their body bent the way they're riding, snow kicked up
-- off the edges and tracks left behind.
--
-- The pose is set on every screen from the skier's own root part (its height, tilt and speed), so
-- nothing more than Roblox's usual character movement has to be sent.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Snow = require(Shared:WaitForChild("Snowcrest")) :: any
local Runs = require(Shared:WaitForChild("SnowRuns")) :: any
local Detail = require(script.Parent.Detail) :: any

local SkiGear = {}

local NEAR = 320 -- drawn this close to the camera
local HIDDEN = CFrame.new(0, -10000, 0)
local player = Players.LocalPlayer

-- How you're riding right now (client/Skiing sets it each step): crouch 0..1, tuck 0..1, air, and
-- fallen (0..1: how far over).
SkiGear.mine = nil :: { crouch: number, tuck: number, air: boolean, fallen: number }?

local COLORS = { "#e53935", "#1e88e5", "#fdd835", "#43a047", "#8e24aa", "#fb8c00", "#00acc1", "#ec407a" }
local DARK, BOOT = "#23272c", "#2f353c"

type Bit = { part: BasePart, on: string, rest: CFrame }
type Set = {
	kind: string,
	model: Model,
	bits: { Bit },
	joints: { [string]: Instance },
	character: Model,
	hip: number, -- root's middle over its soles, standing
	thigh: number,
	shin: number,
	crouch: number,
	tuck: number,
	air: number,
	roll: number,
	sprays: { ParticleEmitter },
	trails: { Trail },
	folderParts: { BasePart },
}
local sets: { [Player]: Set } = {}

local function part(model: Model, name: string, size: Vector3, color: string, material: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape or Enum.PartType.Block
	p.Size = size
	p.Color = Color3.fromHex(color)
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CFrame = HIDDEN
	p.Parent = model
	return p
end

-- ---- The gear ------------------------------------------------------------------------------------

-- Everything on a ski is placed from the middle of the boot's sole: -Z the way it points.
local function skiBits(model: Model, side: string, color: string, k: number): { Bit }
	local bits: { Bit } = {}
	local function add(name: string, size: Vector3, at: CFrame, c: string, m: Enum.Material?, shape: Enum.PartType?)
		table.insert(bits, { part = part(model, name, size, c, m, shape), on = side, rest = at })
	end
	local w = 0.52 * k
	add("Ski", Vector3.new(w, 0.12, 4.6 * k), CFrame.new(0, 0.07, -0.25 * k), color)
	add("SkiTip", Vector3.new(w, 0.12, 0.8 * k), CFrame.new(0, 0.18, -2.9 * k) * CFrame.Angles(0.32, 0, 0), color)
	add("SkiNose", Vector3.new(0.12, w, w), CFrame.new(0, 0.305, -3.28 * k) * CFrame.Angles(0.32, 0, 0) * CFrame.Angles(0, 0, math.pi / 2), color, nil, Enum.PartType.Cylinder)
	add("SkiTail", Vector3.new(w, 0.12, 0.4 * k), CFrame.new(0, 0.1, 2.2 * k) * CFrame.Angles(-0.16, 0, 0), color)
	add("SkiStripe", Vector3.new(w * 0.34, 0.03, 2 * k), CFrame.new(0, 0.14, -1.7 * k), "#ffffff")
	add("SkiEdge", Vector3.new(w + 0.03, 0.04, 4.6 * k), CFrame.new(0, 0.02, -0.25 * k), "#b9c2c9", Enum.Material.Metal)
	add("SkiPlate", Vector3.new(w * 0.9, 0.12, 1.9 * k), CFrame.new(0, 0.19, 0), DARK)
	add("BindingToe", Vector3.new(w * 0.95, 0.26, 0.34 * k), CFrame.new(0, 0.36, -0.86 * k), "#cfd8dc", Enum.Material.Metal)
	add("BindingHeel", Vector3.new(w * 0.8, 0.4, 0.34 * k), CFrame.new(0, 0.42, 0.84 * k), "#cfd8dc", Enum.Material.Metal)
	return bits
end

local function boardBits(model: Model, color: string, k: number): { Bit }
	local bits: { Bit } = {}
	local function add(name: string, size: Vector3, at: CFrame, c: string, m: Enum.Material?, shape: Enum.PartType?)
		table.insert(bits, { part = part(model, name, size, c, m, shape), on = "Board", rest = at })
	end
	local w = 1.35 * k
	add("Board", Vector3.new(w, 0.14, 3.9 * k), CFrame.new(0, 0.08, 0), color)
	add("BoardBase", Vector3.new(w + 0.04, 0.05, 3.9 * k), CFrame.new(0, 0.02, 0), DARK)
	for _, e in { -1, 1 } do
		add("BoardTip", Vector3.new(0.14, w, w), CFrame.new(0, 0.16, e * 2.0 * k) * CFrame.Angles(-e * 0.16, 0, 0) * CFrame.Angles(0, 0, math.pi / 2), color, nil, Enum.PartType.Cylinder)
		add("BoardPrint", Vector3.new(w * 0.7, 0.03, 0.5 * k), CFrame.new(0, 0.155, e * 0.1 * k), if e < 0 then "#ffffff" else DARK)
		add("BoardDisc", Vector3.new(w * 0.86, 0.12, 0.9 * k), CFrame.new(0, 0.2, e * 0.95 * k), DARK)
		add("BoardBack", Vector3.new(0.14, 0.95 * k, 0.72 * k), CFrame.new(-w * 0.42, 0.6 * k, e * 0.95 * k) * CFrame.Angles(0, 0, 0.14), DARK)
		add("BoardStrap", Vector3.new(0.5, 0.12, 0.96 * k), CFrame.new(w * 0.16, 0.72 * k, e * 0.95 * k) * CFrame.Angles(0, 0, -0.3), "#ffffff")
	end
	return bits
end

local function poleBits(model: Model, side: string, color: string, k: number): { Bit }
	-- (From the hand: +Y up the pole, its point a leg's length below.)
	local bits: { Bit } = {}
	local function add(name: string, size: Vector3, at: CFrame, c: string, m: Enum.Material?, shape: Enum.PartType?)
		table.insert(bits, { part = part(model, name, size, c, m, shape), on = side, rest = at })
	end
	local up = CFrame.Angles(0, 0, math.pi / 2)
	add("PoleShaft", Vector3.new(3.5 * k, 0.11, 0.11), CFrame.new(0, -1.65 * k, 0) * up, "#cfd8dc", Enum.Material.Metal, Enum.PartType.Cylinder)
	add("PoleGrip", Vector3.new(0.75 * k, 0.24, 0.24), CFrame.new(0, 0.05, 0) * up, DARK, nil, Enum.PartType.Cylinder)
	add("PoleBand", Vector3.new(0.4, 0.14, 0.14), CFrame.new(0, -1.1 * k, 0) * up, color, nil, Enum.PartType.Cylinder)
	add("PoleBasket", Vector3.new(0.07, 0.5, 0.5), CFrame.new(0, -3.1 * k, 0) * up, color, nil, Enum.PartType.Cylinder)
	return bits
end

-- A hard boot over each foot, to the foot's own size.
local function bootBits(model: Model, side: string, foot: BasePart, color: string): { Bit }
	local s = foot.Size
	local out: { Bit } = {}
	local function add(name: string, size: Vector3, at: CFrame, c: string)
		table.insert(out, { part = part(model, name, size, c), on = side .. "Foot", rest = at })
	end
	local h = math.max(s.Y, 0.35)
	add("BootSole", Vector3.new(s.X * 1.12, 0.16, s.Z * 1.12), CFrame.new(0, -s.Y / 2 + 0.06, 0), DARK)
	add("BootShell", Vector3.new(s.X * 1.1, h * 1.15, s.Z * 1.06), CFrame.new(0, 0.03, 0), BOOT)
	add("BootCuff", Vector3.new(s.X * 1.14, h * 1.5, s.Z * 0.66), CFrame.new(0, h * 1.15, s.Z * 0.16), BOOT)
	add("BootBuckle", Vector3.new(s.X * 1.18, 0.11, s.Z * 0.5), CFrame.new(0, h * 1.35, s.Z * 0.06), color)
	return out
end

-- ---- On and off ----------------------------------------------------------------------------------

local JOINTS = { "Root", "Waist", "Neck", "LeftHip", "RightHip", "LeftKnee", "RightKnee", "LeftAnkle", "RightAnkle", "LeftShoulder", "RightShoulder", "LeftElbow", "RightElbow", "LeftWrist", "RightWrist" }

local function drop(p: Player)
	local s = sets[p]
	if not s then
		return
	end
	sets[p] = nil
	-- (The joints go back to Roblox's own animations by themselves: each frame sets them again.)
	for _, j in s.joints do
		pcall(function()
			(j :: any).Transform = CFrame.identity
		end)
	end
	-- The tracks stay and fade.
	for _, t in s.trails do
		t.Enabled = false
	end
	for _, b in s.bits do
		b.part.CFrame = HIDDEN
	end
	task.delay(12, function()
		s.model:Destroy()
	end)
end

local function wear(p: Player, kind: string): Set?
	local character = p.Character
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (character and hum and root) then
		return nil
	end
	local lf, rf = character:FindFirstChild("LeftFoot"), character:FindFirstChild("RightFoot")
	local ul, ll = character:FindFirstChild("LeftUpperLeg"), character:FindFirstChild("LeftLowerLeg")
	if not (lf and lf:IsA("BasePart") and rf and rf:IsA("BasePart") and ul and ul:IsA("BasePart") and ll and ll:IsA("BasePart")) then
		return nil -- (not all of them here yet)
	end
	local color = COLORS[p.UserId % #COLORS + 1]
	local model = Instance.new("Model")
	model.Name = "SkiGear"
	local hip = hum.HipHeight + root.Size.Y / 2
	local k = math.clamp(hip / 3, 0.8, 1.4)
	local bits: { Bit } = {}
	local function take(list: { Bit })
		for _, b in list do
			table.insert(bits, b)
		end
	end
	if kind == "board" then
		take(boardBits(model, color, k))
	else
		take(skiBits(model, "Left", color, k))
		take(skiBits(model, "Right", color, k))
		take(poleBits(model, "LeftPole", color, k))
		take(poleBits(model, "RightPole", color, k))
	end
	take(bootBits(model, "Left", lf, color))
	take(bootBits(model, "Right", rf, color))
	local joints: { [string]: Instance } = {}
	for _, d in character:GetDescendants() do
		if (d:IsA("Motor6D") or d:IsA("AnimationConstraint")) and table.find(JOINTS, d.Name) and not joints[d.Name] then
			joints[d.Name] = d
		end
	end
	local function reach(b: BasePart, top: string, foot: string): number
		local a = b:FindFirstChild(top) :: Attachment?
		local c = b:FindFirstChild(foot) :: Attachment?
		return if a and c then math.max(0.2, math.abs(a.Position.Y - c.Position.Y)) else b.Size.Y * 0.8
	end
	-- Snow off each edge, and a flat trail behind each ski.
	local sprays: { ParticleEmitter } = {}
	local trails: { Trail } = {}
	local carriers: { BasePart } = {}
	for i = 1, (if kind == "board" then 1 else 2) do
		local c = part(model, "SnowKick", Vector3.new(if kind == "board" then 1.2 else 0.5, 0.2, 2.6), "#ffffff")
		c.Transparency = 1
		local e = Instance.new("ParticleEmitter")
		e.Name = "Kick"
		e.Texture = "rbxasset://textures/particles/smoke_main.dds"
		e.Color = ColorSequence.new(Color3.fromHex("#f7fbff"))
		e.LightInfluence = 1
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 2.4) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(0.5, 0.7), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime = NumberRange.new(0.35, 0.75)
		e.Speed = NumberRange.new(5, 11)
		e.SpreadAngle = Vector2.new(35, 35)
		e.Acceleration = Vector3.new(0, -14, 0)
		e.Drag = 2
		e.Rotation = NumberRange.new(0, 360)
		e.RotSpeed = NumberRange.new(-60, 60)
		e.Rate = 0
		e.Parent = c
		table.insert(sprays, e)
		local w = c.Size.X / 2
		local a0 = Instance.new("Attachment")
		local a1 = Instance.new("Attachment")
		a0.Position, a1.Position = Vector3.new(-w, 0, 1.2), Vector3.new(w, 0, 1.2)
		a0.Parent, a1.Parent = c, c
		local t = Instance.new("Trail")
		t.Name = "Track"
		t.Attachment0, t.Attachment1 = a0, a1
		t.Color = ColorSequence.new(Color3.fromHex("#b4c6d8"))
		t.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(0.8, 0.6), NumberSequenceKeypoint.new(1, 1) })
		t.LightInfluence = 1
		t.Lifetime = 9
		t.MinLength = 0.6
		t.FaceCamera = false
		t.Enabled = false
		t.Parent = c
		table.insert(trails, t)
		table.insert(carriers, c)
	end
	model.Parent = workspace
	local s: Set = {
		kind = kind,
		model = model,
		bits = bits,
		joints = joints,
		character = character,
		hip = hip,
		thigh = reach(ul, "LeftHipRigAttachment", "LeftKneeRigAttachment"),
		shin = reach(ll, "LeftKneeRigAttachment", "LeftAnkleRigAttachment"),
		crouch = 0.3,
		tuck = 0,
		air = 0,
		roll = 0,
		sprays = sprays,
		trails = trails,
		folderParts = carriers,
	}
	sets[p] = s
	return s
end

-- ---- The pose ------------------------------------------------------------------------------------

-- How far the hips come down for a crouch (0..1) with legs this long, and the two legs' angles.
function SkiGear.bend(crouch: number, thigh: number, shin: number): (number, number, number)
	local hip = crouch * 1.15
	local ankle = math.asin(math.clamp(thigh * math.sin(hip) / shin, -0.95, 0.95))
	return thigh * (1 - math.cos(hip)) + shin * (1 - math.cos(ankle)), hip, ankle
end

local BOARD_TURN = -1.35 -- a snowboarder stands side on
local SPREAD = 0.3

-- How far your root's middle is over the snow for a crouch (client/Skiing stands you by it).
function SkiGear.height(p: Player, crouch: number): number?
	local s = sets[p]
	if not s then
		return nil
	end
	local d = SkiGear.bend(crouch, s.thigh, s.shin)
	local legs = s.thigh + s.shin - d
	local splay = if s.kind == "board" then legs * (1 - math.cos(SPREAD)) else 0
	return s.hip - d - splay + (if s.kind == "board" then 0.26 else 0.25)
end

local function pose(s: Set, crouch: number, tuck: number, air: number, fallen: number, roll: number, now: number)
	local _, hip, ankle = SkiGear.bend(crouch, s.thigh, s.shin)
	local t: { [string]: CFrame } = {}
	local A = CFrame.Angles
	local lean = 0.22 + crouch * 0.45 + tuck * 0.5
	if s.kind == "board" then
		t.Root = A(0, BOARD_TURN, 0)
		for _, e in { -1, 1 } do
			local side = if e < 0 then "Left" else "Right"
			t[side .. "Hip"] = A(hip, 0, 0) * A(0, 0, e * SPREAD)
			t[side .. "Knee"] = A(-(hip + ankle), 0, 0)
			t[side .. "Ankle"] = A(ankle, 0, 0) * A(0, 0, -e * SPREAD)
			-- Arms out for balance, the front one ahead, higher in the air.
			t[side .. "Shoulder"] = A(0.25 + 0.5 * tuck, 0, 0) * A(0, 0, e * (0.75 + 0.5 * air - 0.3 * tuck))
			t[side .. "Elbow"] = A(0.55 + 0.3 * tuck, 0, 0)
		end
		t.Waist = A(-lean * 0.7, 0.3, 0) * A(0, 0, -roll * 0.35)
		t.Neck = A(0.15, 0.8, 0)
	else
		t.Root = CFrame.identity
		for _, e in { -1, 1 } do
			local side = if e < 0 then "Left" else "Right"
			-- (Legs a little apart; in a turn the inside knee bends more.)
			local apart = e * (0.07 + 0.08 * air)
			t[side .. "Hip"] = A(hip, 0, 0) * A(0, 0, apart)
			t[side .. "Knee"] = A(-(hip + ankle), 0, 0)
			t[side .. "Ankle"] = A(ankle, 0, 0) * A(0, 0, -apart)
			t[side .. "Shoulder"] = A(0.75 + 0.55 * tuck, 0, 0) * A(0, 0, e * (0.38 - 0.3 * tuck + 0.55 * air))
			t[side .. "Elbow"] = A(0.95 + 0.75 * tuck - 0.3 * air, 0, 0)
		end
		t.Waist = A(-lean, 0, 0) * A(0, 0, -roll * 0.4)
		t.Neck = A(lean * 0.75, 0, 0)
	end
	if fallen > 0 then
		-- Down in the snow: arms thrown up and out.
		for _, e in { -1, 1 } do
			local side = if e < 0 then "Left" else "Right"
			t[side .. "Shoulder"] = (t[side .. "Shoulder"] :: CFrame):Lerp(A(2.2 + 0.2 * math.sin(now * 9 + e), 0, 0) * A(0, 0, e * 0.9), fallen)
			t[side .. "Elbow"] = (t[side .. "Elbow"] :: CFrame):Lerp(A(0.4, 0, 0), fallen)
		end
		t.Waist = (t.Waist :: CFrame):Lerp(CFrame.identity, fallen)
	end
	for name, j in s.joints do
		(j :: any).Transform = t[name] or CFrame.identity
	end
end

local function ground(x: number, z: number): number
	local u, v = Snow.frame(x, z)
	return Snow.sample(x, z).h + Runs.kicker(u, v)
end

-- Before physics (after Roblox's own animations): everyone's body.
local function stepPoses(dt: number)
	local cam = workspace.CurrentCamera
	local eye = if cam then cam.CFrame.Position else Vector3.zero
	local now = os.clock()
	for _, p in Players:GetPlayers() do
		local kind = p:GetAttribute("Ski")
		local character = p.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local s: Set? = sets[p]
		local want = (kind == "ski" or kind == "board") and root ~= nil and (root.Position - eye).Magnitude < NEAR
		if s and (not want or s.kind ~= kind or s.character ~= character) then
			drop(p)
			s = nil
		end
		if not (want and root and character) then
			continue
		end
		if not s then
			s = wear(p, kind :: string)
			if not s then
				continue
			end
		end
		local set = s :: Set
		local hum = character:FindFirstChildOfClass("Humanoid")
		if hum and hum.Sit then
			continue -- (on a chair: Roblox's own sitting)
		end
		local mine = if p == player then SkiGear.mine else nil
		local v = root.AssemblyLinearVelocity
		local speed = Vector3.new(v.X, 0, v.Z).Magnitude
		local crouch, tuck, air, fallen
		if mine then
			crouch, tuck, air, fallen = mine.crouch, mine.tuck, if mine.air then 1 else 0, mine.fallen
		else
			local off = root.Position.Y - ground(root.Position.X, root.Position.Z)
			air = if off > set.hip + 1.6 then 1 else 0
			fallen = if root.CFrame.UpVector.Y < 0.35 then 1 else 0
			tuck = if speed > 34 and air == 0 then 1 else 0
			-- As bent as it takes for their feet to reach the snow from where they are.
			crouch = 0.35
			if air == 0 and fallen == 0 then
				-- (Stood on a floor over the snow, a lift's platform, your body holds you your own height
				-- up: knees bent by the thickness of what's under your boots.)
				off = math.min(off, set.hip)
				local lo, hi = 0, 0.9
				for _ = 1, 6 do
					local mid = (lo + hi) / 2
					if (SkiGear.height(p, mid) or 0) > off * root.CFrame.UpVector.Y then
						lo = mid
					else
						hi = mid
					end
				end
				crouch = lo
			end
		end
		local a = 1 - math.exp(-9 * dt)
		-- (Your own crouch is already eased, and stands you at the right height.)
		set.crouch = if mine then crouch else set.crouch + (crouch - set.crouch) * a
		set.tuck += (tuck - set.tuck) * a
		set.air += (air - set.air) * a
		local roll = math.asin(math.clamp(root.CFrame.RightVector.Y, -1, 1))
		set.roll += (roll - set.roll) * a
		pose(set, set.crouch, set.tuck, set.air, fallen, set.roll, now)
	end
end

-- Where each piece of gear hangs from: the soles, the hands, or the board under both feet.
local function holds(s: Set, c: Instance, root: BasePart, lf: BasePart, rf: BasePart, sitting: boolean): { [string]: CFrame }
	local at: { [string]: CFrame } = { LeftFoot = lf.CFrame, RightFoot = rf.CFrame }
	local up = root.CFrame.UpVector
	local function sole(f: BasePart): Vector3
		return f.CFrame.Position - (if sitting then f.CFrame.UpVector else up) * (f.Size.Y / 2 + 0.25)
	end
	local flat = root.CFrame.Rotation
	if s.kind == "board" then
		local mid = sole(lf):Lerp(sole(rf), 0.5)
		-- (On a chair it hangs across under you.)
		at.Board = CFrame.new(mid) * (if sitting then lf.CFrame.Rotation * CFrame.Angles(0, math.pi / 2, 0) else flat)
		return at
	end
	at.Left = CFrame.new(sole(lf)) * (if sitting then lf.CFrame.Rotation else flat)
	at.Right = CFrame.new(sole(rf)) * (if sitting then rf.CFrame.Rotation else flat)
	for _, side in { "Left", "Right" } do
		local hand = c:FindFirstChild(side .. "Hand") :: BasePart?
		local h = if hand then hand.CFrame.Position else root.CFrame.Position
		-- Pointing down and back; flat back in a tuck; across the lap on a chair.
		local back = if sitting then 1.35 else 0.55 + 0.85 * s.tuck
		local out = (if side == "Left" then -1 else 1) * (if sitting then 0.1 else 0.12 + 0.3 * s.air)
		at[side .. "Pole"] = CFrame.new(h) * flat * CFrame.Angles(-back, 0, out)
	end
	return at
end

-- Each frame, after the bodies have moved: the gear on their feet and hands.
local function stepGear()
	local parts: { BasePart } = {}
	local cfs: { CFrame } = {}
	local low = Detail.low()
	for p, s in sets do
		local c = s.character
		local root = c:FindFirstChild("HumanoidRootPart") :: BasePart?
		local lf, rf = c:FindFirstChild("LeftFoot") :: BasePart?, c:FindFirstChild("RightFoot") :: BasePart?
		if not (root and lf and rf) then
			continue
		end
		local hum = c:FindFirstChildOfClass("Humanoid")
		local sitting = hum ~= nil and hum.Sit
		local at = holds(s, c, root, lf, rf, sitting)
		for _, b in s.bits do
			local to = at[b.on]
			if to then
				table.insert(parts, b.part)
				table.insert(cfs, to * b.rest)
			end
		end
		-- The snow it throws, and its tracks.
		local v = root.AssemblyLinearVelocity
		local speed = Vector3.new(v.X, 0, v.Z).Magnitude
		local mine = if p == player then SkiGear.mine else nil
		local down = not sitting and (if mine then not mine.air else s.air < 0.5) and speed > 3
		local lean = math.abs(root.CFrame.RightVector.Y)
		for i, carrier in s.folderParts do
			local base = if s.kind == "board" then at.Board elseif i == 1 then at.Left else at.Right
			table.insert(parts, carrier)
			table.insert(cfs, base * CFrame.new(0, 0.06, 0))
			s.trails[i].Enabled = down
			local rate = if down and speed > 12 then math.clamp(speed / 50, 0, 1) * (10 + 170 * math.clamp(lean * 1.9, 0, 1)) else 0
			s.sprays[i].Rate = if low then rate * 0.4 else rate
			s.sprays[i].EmissionDirection = if root.CFrame.RightVector.Y > 0 then Enum.NormalId.Right else Enum.NormalId.Left
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- A burst of snow at a place (a landing, a fall).
function SkiGear.puff(n: number)
	local s = sets[player]
	if s then
		for _, e in s.sprays do
			e:Emit(n)
		end
	end
end

function SkiGear.start()
	RunService.PreSimulation:Connect(function(dt: number)
		-- (Only up here: nobody has skis on anywhere else.)
		if player:GetAttribute("InSnowcrest") == true or next(sets) ~= nil then
			stepPoses(dt)
		end
	end)
	RunService.RenderStepped:Connect(function()
		if next(sets) ~= nil then
			stepGear()
		end
	end)
	Players.PlayerRemoving:Connect(drop)
end

-- (Previews.)
SkiGear._bits = { ski = skiBits, board = boardBits, pole = poleBits, boot = bootBits }
SkiGear._pose = pose
SkiGear._holds = holds

return SkiGear
