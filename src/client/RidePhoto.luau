--!strict
-- The ride photo of Canary Deep (shared/Mine): its owner thrown clear of the mountain on the tail of
-- The Motherlode, arms in the air, boards and stones flying round them, as a coaster's camera would
-- catch it. The same picture on the card as they land (client/Popups/MineCards.photoCard) and in the
-- frame on their wall at home (shared/HomeFurniture "ride-photo", hung by client/HomeView), where
-- everyone who visits sees it. It stands still: a ViewportFrame draws it once.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Mine = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Mine")) :: any
local Ui = require(script.Parent.Ui)

local RidePhoto = {}

RidePhoto.ASPECT = 3.9 / 2.5 -- the frame's opening (shared/HomeFurniture)
-- Where the rider sits on the car's tail: up from its wheels, back from its middle, in car lengths.
RidePhoto.SEAT = { up = 0.31, back = 0.19 }

-- ---- The rider ------------------------------------------------------------------------------------

-- Sitting down with both arms up: how each joint turns (an R15 body's, then a blocky R6 one's).
local POSE: { [string]: CFrame } = {
	-- (Round to the camera from the waist, arms wide: from the side one arm hid the face.)
	Waist = CFrame.Angles(0, math.rad(-46), 0),
	RightShoulder = CFrame.Angles(math.rad(172), 0, math.rad(38)),
	LeftShoulder = CFrame.Angles(math.rad(172), 0, math.rad(-38)),
	RightElbow = CFrame.Angles(math.rad(14), 0, 0),
	LeftElbow = CFrame.Angles(math.rad(6), 0, 0),
	RightHip = CFrame.Angles(math.rad(52), 0, math.rad(58)),
	LeftHip = CFrame.Angles(math.rad(52), 0, math.rad(-58)),
	RightKnee = CFrame.Angles(math.rad(-58), 0, 0),
	LeftKnee = CFrame.Angles(math.rad(-74), 0, 0),
	Neck = CFrame.Angles(math.rad(8), math.rad(-10), 0),
	["Right Shoulder"] = CFrame.Angles(0, 0, math.rad(158)),
	["Left Shoulder"] = CFrame.Angles(0, 0, math.rad(-166)),
	["Right Hip"] = CFrame.Angles(0, 0, math.rad(82)),
	["Left Hip"] = CFrame.Angles(0, 0, math.rad(-82)),
}
local KEEP = { "BasePart", "JointInstance", "AnimationConstraint", "SpecialMesh", "Decal", "Humanoid", "Clothing", "ShirtGraphic", "BodyColors", "CharacterMesh", "Accessory", "SurfaceAppearance", "Attachment", "WrapLayer", "WrapTarget", "Bone" }

-- A copy of someone's body, posed, its hips at the origin and facing -Z (nil: no body to copy).
local function rider(player: Player?): Model?
	local character = player and player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not character or not root then
		return nil
	end
	local was = character.Archivable
	character.Archivable = true
	local copy = character:Clone() :: Model?
	character.Archivable = was
	if not copy then
		return nil
	end
	for _, d in copy:GetDescendants() do
		local keep = false
		for _, class in KEEP do
			keep = keep or d:IsA(class)
		end
		if not keep then
			d:Destroy()
		end
	end
	local links: { { a: BasePart, b: BasePart, to: CFrame } } = {}
	for _, d in copy:GetDescendants() do
		if d:IsA("JointInstance") and d.Part0 and d.Part1 then
			local a, b = d.Part0 :: BasePart, d.Part1 :: BasePart
			table.insert(links, { a = a, b = b, to = d.C0 * (POSE[d.Name] or CFrame.identity) * d.C1:Inverse() })
		elseif d:IsA("AnimationConstraint") and d.Attachment0 and d.Attachment1 then
			-- (Roblox's newer bodies: a joint between two attachments.)
			local a, b = d.Attachment0 :: Attachment, d.Attachment1 :: Attachment
			if a.Parent and b.Parent and a.Parent:IsA("BasePart") and b.Parent:IsA("BasePart") then
				table.insert(links, { a = a.Parent, b = b.Parent, to = a.CFrame * (POSE[d.Name] or CFrame.identity) * b.CFrame:Inverse() })
			end
		elseif d:IsA("BasePart") then
			d.Anchored = true
			d.LocalTransparencyModifier = 0
			-- (Auras and the like are parts of their own, not a body's or something worn.)
			if d.Parent ~= copy and not (d.Parent :: Instance):IsA("Accessory") then
				d.Transparency = 1
			end
		end
	end
	local first = copy:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not first then
		copy:Destroy()
		return nil
	end
	-- From the hips outwards, joint by joint.
	first.CFrame = CFrame.identity
	local set: { BasePart } = { first }
	local k = 1
	while k <= #set do
		local p = set[k]
		for _, l in links do
			local other = if l.a == p then l.b elseif l.b == p then l.a else nil
			local known = other == nil
			for _, q in set do
				known = known or q == other
			end
			if not known and other then
				other.CFrame = p.CFrame * (if other == l.b then l.to else l.to:Inverse())
				table.insert(set, other)
			end
		end
		k += 1
	end
	-- (Hats and hair however they're fixed on: by the attachment they share with the body.)
	for _, worn in copy:GetChildren() do
		local handle = if worn:IsA("Accessory") then worn:FindFirstChildWhichIsA("BasePart") else nil
		if handle and not table.find(set, handle) then
			for _, mine in handle:GetChildren() do
				local spot = if mine:IsA("Attachment") then mine else nil
				for _, body in if spot then set else {} do
					local theirs = body:FindFirstChild((spot :: Attachment).Name)
					if theirs and theirs:IsA("Attachment") and body.Parent == copy then
						handle.CFrame = body.CFrame * theirs.CFrame * (spot :: Attachment).CFrame:Inverse()
						break
					end
				end
			end
		end
	end
	first.Transparency = 1
	copy.Name = "Rider"
	return copy
end

-- ---- The picture ------------------------------------------------------------------------------------

local function block(parent: Instance, name: string, cf: CFrame, size: Vector3, hex: string, material: Enum.Material?, shape: Enum.PartType?, t: number?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CastShadow = false
	if shape then
		p.Shape = shape
	end
	p.Size = size
	p.CFrame = cf
	p.Color = Color3.fromHex(hex)
	p.Material = material or Enum.Material.SmoothPlastic
	p.Transparency = t or 0
	p.Parent = parent
	return p
end

-- (Even numbers from 0 to 1, the same in every photo.)
local function hash(i: number, k: number): number
	local x = math.sin(i * 127.1 + k * 311.7) * 43758.5453
	return x - math.floor(x)
end

-- The quarry behind them: benches of cut rock with snow on their lips, pines on top, the air shaft
-- they came out of with its dust still hanging, and what they brought out with them.
local function quarry(m: Instance)
	local Slate, Wood, Snow = Enum.Material.Slate, Enum.Material.WoodPlanks, Enum.Material.Snow
	local ROCK = { "#8d7263", "#9a7d6b", "#7f6658", "#a3866f" }
	for bench = 0, 3 do
		local z, top = 26 + bench * 9, -13 + bench * 8.5
		for i = -7, 7 do
			local h = 14 + hash(i, bench) * 1.6
			local d = 9 + hash(i, bench + 9) * 3
			local x = i * 9 + (hash(i, bench + 4) - 0.5) * 2
			block(m, "Bench", CFrame.new(x, top - h / 2 + hash(i, bench), -(z + (hash(i, bench + 7) - 0.5) * 2)) * CFrame.Angles(0, (hash(i, bench + 2) - 0.5) * 0.16, 0), Vector3.new(9.8, h, d), ROCK[(i + bench * 3) % 4 + 1], Slate)
			block(m, "Lip", CFrame.new(x, top + hash(i, bench) + 0.3, -(z - 0.4)) * CFrame.Angles(0, (hash(i, bench + 2) - 0.5) * 0.16, 0), Vector3.new(9.9, 0.9, d + 0.7), "#f4f8ff", Snow)
		end
	end
	for i = 0, 10 do
		local x, z, s = -58 + i * 11.5 + hash(i, 31) * 5, -(54 + hash(i, 32) * 4), 0.8 + hash(i, 33) * 0.6
		block(m, "Trunk", CFrame.new(x, 13.5, z), Vector3.new(0.9, 4, 0.9) * s, "#5b4030", Enum.Material.Wood)
		for k = 0, 2 do
			-- (Two blocks across each other make each skirt of branches; the top one snowed on.)
			for q = 0, 1 do
				local wide = (4.6 - k * 1.3) * s
				block(m, "Pine", CFrame.new(x, 15.4 + k * 2.1 * s, z) * CFrame.Angles(0, q * 0.785, 0), Vector3.new(wide, 2.2 * s, wide), if k == 2 then "#e6eff4" else "#3f6b4c", Slate)
			end
		end
	end
	-- The shaft's mouth, up on the second bench, and the dust they burst out of.
	local mouth = CFrame.new(-17, 1.8, -29.5) * CFrame.Angles(0, 0.25, 0)
	block(m, "Shaft", mouth, Vector3.new(9, 8, 1), "#140e0c")
	for _, e in { -1, 1 } do
		block(m, "ShaftPost", mouth * CFrame.new(e * 4.7, -0.2, 0.7), Vector3.new(1.2, 8.6, 1.2), "#7a5638", Wood)
	end
	block(m, "ShaftLintel", mouth * CFrame.new(0, 4.4, 0.8), Vector3.new(12, 1.3, 1.4), "#6b4a30", Wood)
	for i = 1, 11 do
		local k = i / 11
		local r = 4.6 - 3 * k
		block(m, "Dust", mouth:Lerp(CFrame.new(-3, -2.4, -3), k) * CFrame.new((hash(i, 41) - 0.5) * 4, (hash(i, 42) - 0.5) * 3 - 0.6, 2), Vector3.new(r, r, r), if i % 2 == 0 then "#d9c4a8" else "#c8b092", nil, Enum.PartType.Ball, 0.35 + 0.4 * k)
	end
	-- Boards, stones and gems, all still in the air.
	for i = 1, 15 do
		local x, y, z = -12 + hash(i, 51) * 25, -5.4 + hash(i, 52) * 12, -5 - hash(i, 53) * 11
		local turn = CFrame.Angles(hash(i, 54) * 6, hash(i, 55) * 6, hash(i, 56) * 6)
		if i % 3 == 0 then
			block(m, "Gem", CFrame.new(x, y, z) * turn, Vector3.new(0.5, 1.1, 0.5), if i % 2 == 0 then "#ff7ae0" else "#b06bff", Enum.Material.Neon)
		elseif i % 3 == 1 then
			block(m, "FlyingBoard", CFrame.new(x, y, z) * turn, Vector3.new(4 + hash(i, 57) * 2.5, 0.9, 0.24), if i % 2 == 0 then "#a1764a" else "#8d6748", Wood)
		else
			local s = 0.8 + hash(i, 58)
			block(m, "FlyingStone", CFrame.new(x, y, z) * turn, Vector3.new(s * 1.2, s, s), ROCK[i % 4 + 1], Slate)
		end
	end
end

-- The brass canary, flying free beside them.
local function canary(m: Instance, at: CFrame)
	block(m, "Bird", at, Vector3.new(0.85, 0.85, 0.85), "#ffd23f", nil, Enum.PartType.Ball)
	block(m, "BirdHead", at * CFrame.new(0, 0.42, -0.42), Vector3.new(0.58, 0.58, 0.58), "#ffdf66", nil, Enum.PartType.Ball)
	block(m, "BirdBeak", at * CFrame.new(0, 0.38, -0.76), Vector3.new(0.14, 0.14, 0.26), "#f0862c")
	block(m, "BirdTail", at * CFrame.new(0, 0.05, 0.6) * CFrame.Angles(0.35, 0, 0), Vector3.new(0.34, 0.1, 0.7), "#e8ad25")
	for _, e in { -1, 1 } do
		-- (Three feathers to a wing, each longer than the one behind it.)
		for k = 0, 2 do
			local l = 1.15 - k * 0.26
			block(m, "BirdWing", at * CFrame.new(e * 0.28, 0.12, -0.08 + k * 0.2) * CFrame.Angles(0, -e * k * 0.24, e * (0.8 - k * 0.1)) * CFrame.new(e * l / 2, 0, 0), Vector3.new(l, 0.09, 0.24), if k == 1 then "#e8ad25" else "#f3b92c")
		end
		block(m, "BirdEye", at * CFrame.new(e * 0.22, 0.5, -0.62), Vector3.new(0.12, 0.12, 0.12), "#2a1d12", nil, Enum.PartType.Ball)
	end
end

-- Fills `parent` with someone's photo: w its width in pixels. It comes in as their car and body do.
function RidePhoto.put(parent: GuiObject, player: Player?, name: string, w: number): Frame
	local h = w / RidePhoto.ASPECT
	local f = Ui.new("Frame", { Name = "RidePhoto", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ClipsDescendants = true, Parent = parent }, {
		Ui.new("UIGradient", { Rotation = 90, Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromHex("#5f9fe0")),
			ColorSequenceKeypoint.new(0.45, Color3.fromHex("#ffd9a0")),
			ColorSequenceKeypoint.new(1, Color3.fromHex("#f29a5c")),
		}) }),
	})
	local vp = Ui.new("ViewportFrame", { Name = "Picture", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Ambient = Color3.fromHex("#a79aa6"), LightColor = Color3.fromHex("#fff0d6"), LightDirection = Vector3.new(-0.5, -0.8, -0.75), ZIndex = 2, Parent = f })
	local cam = Instance.new("Camera")
	cam.FieldOfView = 37
	cam.CFrame = CFrame.lookAt(Vector3.new(5, -1.2, 21), Vector3.new(-0.3, 1.1, 0))
	cam.Parent = vp
	vp.CurrentCamera = cam
	local world = Instance.new("Model")
	world.Name = "Quarry"
	quarry(world)
	-- The car, nose up and to the right, on its way over the camp.
	local at = CFrame.new(0.4, -1.4, 0) * CFrame.Angles(0, math.rad(-62), 0) * CFrame.Angles(math.rad(17), 0, math.rad(-7))
	canary(world, CFrame.new(-8, 5.4, 0.5) * CFrame.Angles(0.2, math.rad(-70), 0.15))
	world.Parent = vp
	local long = 13
	task.spawn(function()
		local hq = require(script.Parent.DesertHQ) :: any
		for _ = 1, 40 do
			if not f.Parent then
				return
			end
			local car = hq.build(CFrame.identity, Mine.CAR) :: Model?
			if car then
				-- (Built standing on the origin, at the length of a plinth's car, its nose along +Z.)
				local _, size = car:GetBoundingBox()
				local k = long / math.max(size.X, size.Z)
				local pivot = car:GetPivot()
				car:ScaleTo(car:GetScale() * k)
				car:PivotTo(at * CFrame.Angles(0, math.pi, 0) * CFrame.new(pivot.Position * k) * pivot.Rotation)
				car.Parent = vp
				break
			end
			task.wait(0.75)
		end
	end)
	task.spawn(function()
		for _ = 1, 40 do
			if not f.Parent then
				return
			end
			local who = rider(player)
			if who then
				local scale = who:GetScale()
				-- (Turned a little to the camera.)
				who:PivotTo(at * CFrame.new(0, long * RidePhoto.SEAT.up + 0.5 * scale, long * RidePhoto.SEAT.back) * CFrame.Angles(0, math.rad(-24), 0))
				who.Parent = vp
				break
			end
			task.wait(0.75)
		end
	end)
	-- The strip along the foot: whose it is, and where.
	local strip = Ui.new("Frame", { Name = "Strip", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0.17), BackgroundColor3 = Color3.fromHex("#2a1a12"), BackgroundTransparency = 0.18, BorderSizePixel = 0, ZIndex = 3, Parent = f })
	Ui.text({ Name = "Who", Text = name, TextSize = math.floor(h * 0.1), Stroke = math.max(1.5, h * 0.008), TextColor3 = Ui.WHITE, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromScale(0.035, 0), Size = UDim2.fromScale(0.47, 1), ZIndex = 4, Parent = strip })
	Ui.text({ Name = "Where", Text = Mine.NAME, TextSize = math.floor(h * 0.1), Stroke = math.max(1.5, h * 0.008), TextColor3 = Color3.fromHex("#ffd35c"), TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromScale(0.53, 0), Size = UDim2.fromScale(0.435, 1), ZIndex = 4, Parent = strip })
	return f
end

-- On a frame's glass at home (its RideSpot): the photo of whoever lives there.
-- (Kept in PlayerGui and shown on the glass: a ViewportFrame draws nothing on a SurfaceGui that's in
-- the world itself. Seen in Studio, 2026-12-29.)
local hung: { [BasePart]: SurfaceGui } = {}
function RidePhoto.on(part: BasePart, userId: number, name: string)
	if not part.Parent or hung[part] then
		return
	end
	local gui = Instance.new("SurfaceGui")
	gui.Name = "RideGui"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 120
	gui.LightInfluence = 0.25
	gui.MaxDistance = 70
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ClipsDescendants = true
	gui.ResetOnSpawn = false
	gui.Active = false
	gui.Adornee = part
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	hung[part] = gui
	part.Destroying:Connect(function()
		hung[part] = nil
		gui:Destroy()
	end)
	local all = Ui.new("Frame", { Name = "All", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = gui })
	RidePhoto.put(all, Players:GetPlayerByUserId(userId), name, part.Size.X * 120)
end

-- The owner's best Gem Rush score, on the plate of their gold canary (shared/HomeFurniture).
function RidePhoto.score(part: BasePart, userId: number)
	if not part.Parent or part:FindFirstChild("ScoreGui") then
		return
	end
	local Rush = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GemRush")) :: any
	local owner = Players:GetPlayerByUserId(userId)
	local best = Rush.decode(if owner then owner:GetAttribute(Rush.ATTR) else nil, 0).best
	local gui = Instance.new("SurfaceGui")
	gui.Name = "ScoreGui"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 120
	gui.LightInfluence = 0.25
	gui.MaxDistance = 60
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = part
	local label = Ui.text({ Name = "Score", Text = if best > 0 then Ui.commas(best) else "GEM RUSH", TextSize = 50, TextColor3 = Color3.fromHex("#ffd35c"), Stroke = 0, Size = UDim2.fromScale(1, 1), Parent = gui })
	if owner then
		local link = owner:GetAttributeChangedSignal(Rush.ATTR):Connect(function()
			local now = Rush.decode(owner:GetAttribute(Rush.ATTR), 0).best
			if now > 0 then
				Ui.setText(label, Ui.commas(now))
			end
		end)
		part.Destroying:Connect(function()
			link:Disconnect()
		end)
	end
end

return RidePhoto
