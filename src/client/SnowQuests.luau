--!strict
-- Snowcrest Peaks' everyday quests on this player's screen (shared/SnowQuests, shared/SideQuests
-- "lostskier", "cocoarun", "ploughpass"):
--   - the lost skier's flare after dark: a red glow and smoke rising out of the pines;
--   - Greta's tray of three cocoas in your hands, steaming less and less as they cool;
--   - Snowcat 4 waiting at the depot (or where you climbed out of it) with its prompt, the pass's
--     12 snowdrifts, each thrown aside in a burst of snow as you plough it, the snow curling off the
--     blade, and a card in the top-centre stack (client/RacewayHud) counting them.
-- People and lost things are shared/QuestProps' (client/SideQuests draws them); server/SnowQuests
-- decides what's ploughed.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local SQ = require(Shared:WaitForChild("SnowQuests")) :: any
local SnowPlaces = require(Shared:WaitForChild("SnowPlaces")) :: any
local Quests = require(Shared:WaitForChild("SideQuests")) :: any
local Ui = require(script.Parent.Ui) :: any
local Motion = require(script.Parent.Motion) :: any
local Farmland = require(script.Parent.Farmland) :: any
local Finds = require(script.Parent.Finds) :: any

local SnowQuests = {}

local W, H = 330, 64
local hex = Color3.fromHex
local SNOW, SHADE = hex("#f7fafc"), hex("#dfe9f2")
local PUFF = "rbxasset://textures/particles/smoke_main.dds"

type Card = { holder: Frame, count: TextLabel, place: TextLabel, fill: Frame }
local card: Card? = nil

local function root(): Instance?
	local pg = Players.LocalPlayer:FindFirstChild("PlayerGui")
	local hud = pg and pg:FindFirstChild("Cartopia")
	return hud and hud:FindFirstChild("Root")
end

local function layout()
	(require(script.Parent.RacewayHud) :: any).layout()
end

local function hideCard()
	if card then
		card.holder:Destroy()
		card = nil
		layout()
	end
end

-- The plough's card: how many drifts are gone, a bar of them, and what to do next.
local function showCard(n: number, words: string)
	local c = card
	if not c then
		local parent = root()
		if not parent then
			return
		end
		local shadow, face = Ui.shadowed({ Name = "PloughCard", ZIndex = 20, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 124), Size = UDim2.fromOffset(W, H), Parent = parent }, { radius = 16, stroke = 2.5, drop = 3, colors = "navy" })
		Ui.emojiIcon({ Text = "🚜", TextSize = 30, Position = UDim2.fromOffset(10, 0), Size = UDim2.fromOffset(38, H - 3), ZIndex = 21, Parent = face })
		local count = Ui.text({ Name = "Count", Text = "", TextSize = 24, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = hex("#ffd23f"), Position = UDim2.fromOffset(56, 6), Size = UDim2.fromOffset(84, 28), Stroke = 2, ZIndex = 21, Parent = face })
		local place = Ui.text({ Name = "Place", Text = "", TextSize = 16, Body = true, Weight = "heavy", TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(56, 35), Size = UDim2.new(1, -68, 0, 21), ZIndex = 21, Parent = face })
		local track = Ui.new("Frame", { Name = "Track", Position = UDim2.fromOffset(144, 13), Size = UDim2.new(1, -158, 0, 14), BackgroundColor3 = hex("#16264d"), BorderSizePixel = 0, ZIndex = 21, Parent = face }, { Ui.corner(7) })
		local fill = Ui.barFill(Ui.new("Frame", { Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = hex("#8fdcff"), BorderSizePixel = 0, ZIndex = 22, Parent = track }, { Ui.corner(7) }), 14)
		c = { holder = shadow, count = count, place = place, fill = fill }
		card = c
		pcall(Motion.pop, shadow)
		layout()
	end
	local cc = c :: Card
	Ui.setText(cc.count, `{n} / {SQ.DRIFTS}`)
	Ui.setText(cc.place, words)
	cc.fill.Visible = n > 0
	cc.fill.Size = UDim2.fromScale(math.max(n / SQ.DRIFTS, 0.09), 1)
end

-- For the previews (tools/emulate/snowquests.luau).
SnowQuests._card = showCard
SnowQuests._hide = hideCard

local function thing(name: string, cf: CFrame, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.one
	p.CFrame = cf
	p.Parent = parent
	return p
end

local function spray(parent: Instance, rate: number, size: number, life: number): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = PUFF
	e.Color = ColorSequence.new(hex("#ffffff"), hex("#e4eef7"))
	e.LightEmission = 0.15
	e.LightInfluence = 0.9
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.4), NumberSequenceKeypoint.new(0.5, size), NumberSequenceKeypoint.new(1, size * 1.5) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(0.5, 0.45), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(life * 0.7, life)
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-40, 40)
	e.Rate = rate
	e.Parent = parent
	return e
end

-- ---- The drifts ------------------------------------------------------------------------------------

-- One snowdrift across its lane: a long smooth bank with a wind-blown crest, two lower shoulders and
-- lumps along its foot, and an orange marker pole with a flag at the road's edge. Its main part.
local function drift(m: Model, d: any): Part
	local part = Finds.part
	local ONE = Vector3.new(1, 1, 1)
	local s = d.side
	local function lump(name: string, x: number, y: number, z: number, w: number, h: number, dd: number, c: Color3, ry: number?)
		local p = part(m, name, ONE, CFrame.new(x, y, z) * CFrame.Angles(0, ry or 0, 0), c, Vector3.new(w, h, dd), Enum.Material.Snow)
		p.Reflectance = 0
		p.CastShadow = w > 6
		return p
	end
	local bank = lump("Bank", 0, 0.3, 0, 15, 7, 9, SNOW)
	lump("Crest", 1.2, 2.2, -0.9, 10.5, 4.6, 5.2, SNOW, 0.12)
	lump("CrestShade", 0.6, 1.5, 1.7, 11.5, 4.4, 4.6, SHADE, 0.1)
	lump("Shoulder", -5.6, 0, 1.2, 8, 4, 7.5, SNOW, -0.3)
	lump("Shoulder", 6.2, 0, -0.6, 7.4, 4.8, 8, SNOW, 0.35)
	for i, q in { { -6.4, 4.2, 1.7 }, { -2.2, 4.9, 1.3 }, { 2.9, 5.1, 1.9 }, { 6.6, 4.1, 1.4 }, { -4.1, -4.7, 1.5 }, { 4.4, -4.9, 1.6 } } do
		lump("Lump", q[1], 0.25, q[2], q[3] * 1.3, q[3], q[3] * 1.1, if i % 2 == 0 then SHADE else SNOW, i)
	end
	local pole = -s * 9.4
	for k = 0, 4 do
		part(m, "DriftPole", Vector3.new(0.34, 1.7, 0.34), CFrame.new(pole, 0.85 + k * 1.7, 0), if k % 2 == 0 then hex("#ef6c1a") else hex("#fafafa"))
	end
	part(m, "DriftFlag", Vector3.new(0.1, 1.5, 2.3), CFrame.new(pole, 7.5, 1.3), hex("#ef6c1a"), nil, Enum.Material.Fabric)
	return bank
end
SnowQuests._drift = drift

local function driftFrame(d: any): CFrame
	return CFrame.new(d.x, d.y, d.z) * CFrame.Angles(0, d.yaw, 0)
end

-- Ploughed: snow bursts off it and it slides out to the verge, sinking to a low bank and gone.
local function throwAside(m: Model, d: any)
	local frame = driftFrame(d)
	local at = thing("Burst", frame * CFrame.new(0, 2.5, 0), m)
	at.Size = Vector3.new(12, 2, 5)
	local e = spray(at, 0, 5.5, 1.5)
	e.Speed = NumberRange.new(12, 24)
	e.SpreadAngle = Vector2.new(50, 35)
	e.Acceleration = Vector3.new(0, -26, 0)
	e.EmissionDirection = Enum.NormalId.Top
	e:Emit(38)
	-- (d.side +1 is to the road's right looking down it, the frame's -x.)
	local away = frame:VectorToWorldSpace(Vector3.new(-d.side * 15, 0, 5))
	local info = TweenInfo.new(0.75, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") and p ~= at then
			local pole = string.sub(p.Name, 1, 5) == "Drift"
			TweenService:Create(p, info, {
				CFrame = if pole then p.CFrame * CFrame.new(0, -1, 0) else p.CFrame + away - Vector3.new(0, 2.6, 0),
				Size = if pole then p.Size else p.Size * Vector3.new(0.8, 0.35, 0.9),
				Transparency = 1,
			}):Play()
		end
	end
	task.delay(2.4, function()
		m:Destroy()
	end)
end

-- Snowcat 4 standing at frame, its nose to -z.
local function cat(frame: CFrame): Model
	local m = Instance.new("Model")
	m.Name = "Snowcat4"
	local pieces = {}
	SnowPlaces.snowcat(pieces, 0, 0, 0, SQ.CAT_COLOR, "4")
	for _, p in pieces do
		local part = Farmland.makePart(p, frame) :: BasePart
		part.CanTouch = false
		part.CanQuery = false
		part.CanCollide = p.solid == true
		part.Parent = m
	end
	return m
end
SnowQuests._cat = cat

function SnowQuests.start()
	local player = Players.LocalPlayer
	local RaceLock = require(script.Parent.RaceLock) :: any
	local Sfx = require(script.Parent.Sounds.Sfx) :: any
	local clock = require(Shared:WaitForChild("Game"):WaitForChild("clock")) :: any
	SQ.register(require(Shared:WaitForChild("Models"):WaitForChild("Catalog")))
	local drifts = SQ.drifts()
	local P = SQ.plough()
	local folder = Instance.new("Folder")
	folder.Name = "SnowQuests"
	folder.Parent = workspace

	local progress: { [string]: number } = {}
	local function read()
		progress = Quests.decode(player:GetAttribute("SideQuests") :: string?)
	end
	player:GetAttributeChangedSignal("SideQuests"):Connect(read)
	read()

	local function menuOpen(): boolean
		local r = root()
		return r ~= nil and (r:FindFirstChild("Panel") ~= nil or (r.Parent :: Instance):FindFirstChild("Panel") ~= nil)
	end
	local function hrp(): BasePart?
		local character = player.Character
		return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	end
	local function toast(text: string)
		local Hud = require(script.Parent:WaitForChild("Hud")) :: any
		if Hud.toast then
			Hud.toast(text)
		end
	end

	-- ---- Snowcat 4, waiting -----------------------------------------------------------------------
	local parked: { model: Model, key: string }? = nil
	local busy = false
	local WHY = { race = "🏁 Finish your race first", far = "🚜 Come closer to the snowcat", soon = "🚜 One moment..." }
	local function climb()
		if busy then
			return
		end
		busy = true
		-- (You're set down where the parked one stands, before its Rental attribute has cleared it
		-- away: solid still, it shoved the ride off down the road by itself.)
		local was = parked
		local solid: { BasePart } = {}
		if was then
			for _, d in was.model:GetDescendants() do
				if d:IsA("BasePart") and d.CanCollide then
					d.CanCollide = false
					table.insert(solid, d)
				end
			end
		end
		local remotes = ReplicatedStorage:FindFirstChild("Cartopia")
		local fn = remotes and remotes:FindFirstChild("Snowcat") :: RemoteFunction?
		local ok, good, why = false, nil, nil
		if fn then
			ok, good, why = pcall(function()
				return fn:InvokeServer()
			end)
		end
		busy = false
		if not (ok and good == true) then
			for _, d in solid do
				d.CanCollide = true
			end
			toast(WHY[why] or "🚜 Can't climb in here")
		end
	end
	local function park(on: boolean)
		local text = player:GetAttribute("SnowcatAt")
		local key = if on then (if type(text) == "string" then text else "depot") else ""
		if parked and parked.key == key then
			return
		end
		if parked then
			parked.model:Destroy()
			parked = nil
		end
		if not on then
			return
		end
		local x, y, z, yaw = P.cat.x, P.cat.y, P.cat.z, P.yaw
		if type(text) == "string" then
			local q = string.split(text, ",")
			x, y, z, yaw = tonumber(q[1]) or x, tonumber(q[2]) or y, tonumber(q[3]) or z, tonumber(q[4]) or yaw
		end
		-- (Its pieces' nose is -z; yaw is the way it faces.)
		local frame = CFrame.new(x, y, z) * CFrame.Angles(0, yaw + math.pi, 0)
		local m = cat(frame)
		local spot = thing("ClimbIn", frame * CFrame.new(0, 5, 0), m)
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Climb in"
		prompt.ObjectText = "Snowcat 4"
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
		prompt.HoldDuration = 0.3
		prompt.MaxActivationDistance = SQ.CAT_REACH
		prompt.RequiresLineOfSight = false
		prompt.Triggered:Connect(climb)
		prompt.Parent = spot
		m.Parent = folder
		parked = { model = m, key = key }
	end

	-- ---- The drifts and their card ----------------------------------------------------------------
	local banks: { [number]: Model } = {}
	local known: number? = nil
	local function showDrifts(on: boolean, mask: number)
		for i, d in drifts do
			local gone = bit32.btest(mask, 2 ^ (i - 1))
			local m = banks[i]
			if on and not gone and not m then
				m = Instance.new("Model")
				m.Name = `Drift{i}`
				m.PrimaryPart = drift(m, d)
				m:PivotTo(driftFrame(d) * CFrame.new(0, 0.3, 0))
				m.Parent = folder
				banks[i] = m
			elseif m and (gone or not on) then
				banks[i] = nil
				if gone and on and known then
					throwAside(m, d)
					Sfx.play("snow-hit", { volume = 0.5, speed = 0.8 })
				else
					m:Destroy()
				end
			end
		end
		known = if on then mask else nil
	end
	-- The words under the count: which way the nearest drift still there is.
	local function words(mask: number, at: Vector3): string
		if player:GetAttribute("Rental") ~= "snowcat" then
			return "Climb back into Snowcat 4"
		end
		local best, bi = math.huge, 0
		local here, hs = math.huge, 0
		for i, d in drifts do
			local far = (Vector2.new(at.X, at.Z) - Vector2.new(d.x, d.z)).Magnitude
			if far < here then
				here, hs = far, i
			end
			if not bit32.btest(mask, 2 ^ (i - 1)) and far < best then
				best, bi = far, i
			end
		end
		if bi > 0 and bi < hs then
			return "You missed one! Turn back"
		end
		return if hs <= 1 and here > 260 then "Head down Whitepine Pass" else "Follow the pass down"
	end

	task.spawn(function()
		while true do
			task.wait(0.15)
			local here = player:GetAttribute("InSnowcrest") == true
			local step = progress.ploughpass or 0
			local on = here and (step == 1 or step == 2)
			local mask = (player:GetAttribute("PloughDrifts") or 0) :: number
			park(on and player:GetAttribute("Rental") ~= "snowcat")
			-- (The last one still flies aside as the quest finishes.)
			if here and known and step >= Quests.DONE then
				showDrifts(true, SQ.ALL)
				known = nil
			elseif not (on and step == 2 and player:GetAttribute("PloughDrifts") == nil) then
				-- (On step 2 until the server's said which are gone, they stay as they were.)
				showDrifts(on, mask)
			end
			local p = hrp()
			if on and step == 2 and p and RaceLock.active() ~= true and not menuOpen() then
				showCard(SQ.count(mask), words(mask, p.Position))
			else
				hideCard()
			end
		end
	end)

	-- ---- The flare, the tray and the blade's snow ---------------------------------------------------
	local S = SQ.skier()
	local flare: { part: Part, beam: Beam, light: PointLight }? = nil
	local function makeFlare()
		local p = thing("FlareGlow", CFrame.new(S.skier.x, S.skier.y + 6, S.skier.z), folder)
		local a, b = Instance.new("Attachment"), Instance.new("Attachment")
		b.Position = Vector3.new(5, SQ.FLARE_UP, 3)
		a.Parent, b.Parent = p, p
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = a, b
		beam.Width0, beam.Width1 = 3, 26
		beam.FaceCamera = true
		beam.Segments = 1
		beam.LightEmission = 0.35
		beam.LightInfluence = 0
		beam.Color = ColorSequence.new(hex("#ff1f14"), hex("#e8261a"))
		beam.Parent = p
		local light = Instance.new("PointLight")
		light.Range = 38
		light.Color = hex("#ff2a1c")
		light.Shadows = false
		light.Parent = p
		local smoke = spray(p, 7, 6, 5)
		smoke.Color = ColorSequence.new(hex("#f0382a"), hex("#c4574c"))
		smoke.LightEmission = 0.15
		smoke.Speed = NumberRange.new(7, 11)
		smoke.SpreadAngle = Vector2.new(9, 9)
		flare = { part = p, beam = beam, light = light }
	end

	-- The seconds left on the cocoas (server/SideQuests "QuestLeg"), or nil.
	local function cocoaLeft(): number?
		local raw = player:GetAttribute("QuestLeg")
		local ends = if type(raw) == "string" then string.match(raw, "cocoarun=1:([%d%.%-]+)") else nil
		local left = ends and (tonumber(ends) :: number) - workspace:GetServerTimeNow()
		return if left and left > 0 then left else nil
	end
	local tray: { model: Model, char: Model, steam: { ParticleEmitter }, joints: { { m: any, cf: CFrame } } }? = nil
	local function dropTray()
		if tray then
			tray.model:Destroy()
			tray = nil
		end
	end
	local function makeTray(char: Model)
		local torso = char:FindFirstChild("UpperTorso") :: BasePart?
		if not torso then
			return
		end
		local QuestFolk = require(script.Parent.QuestFolk) :: any
		local m, mugs = QuestFolk.tray()
		local steam = {}
		for _, at in mugs do
			local a = Instance.new("Attachment")
			a.Position = at
			a.Parent = m.PrimaryPart
			local e = spray(a, 5, 0.55, 1.5)
			e.Speed = NumberRange.new(1, 1.7)
			e.SpreadAngle = Vector2.new(12, 12)
			table.insert(steam, e)
		end
		local w = Instance.new("Weld")
		w.Part0, w.Part1 = torso, m.PrimaryPart
		w.C0 = CFrame.new(0, -torso.Size.Y * 0.2, -torso.Size.Z / 2 - 1.05)
		w.Parent = m
		m.Parent = char
		-- Both arms out under it: upper arms a little forward, forearms level.
		local joints = {}
		for name, cf in { RightShoulder = CFrame.Angles(0.5, 0, 0.06), LeftShoulder = CFrame.Angles(0.5, 0, -0.06), RightElbow = CFrame.Angles(1.0, 0, 0), LeftElbow = CFrame.Angles(1.0, 0, 0), RightWrist = CFrame.identity, LeftWrist = CFrame.identity } do
			-- (The avatar's joints are Motor6Ds, or AnimationConstraints with Roblox's newer rig.)
			local j = char:FindFirstChild(name, true) :: any
			if j and (j:IsA("Motor6D") or j:IsA("AnimationConstraint")) then
				table.insert(joints, { m = j, cf = cf })
			end
		end
		tray = { model = m, char = char, steam = steam, joints = joints }
	end
	-- (After the walk's animation, so the arms stay under the tray.)
	RunService.Stepped:Connect(function()
		local t = tray
		if t then
			for _, j in t.joints do
				j.m.Transform = j.cf
			end
		end
	end)

	-- The snow curling off the blade while the snowcat moves: a little on the ploughed road, more
	-- through a drift.
	local blade: { part: Part, left: ParticleEmitter, right: ParticleEmitter }? = nil
	RunService.Heartbeat:Connect(function()
		local here = player:GetAttribute("InSnowcrest") == true
		local lit = here and progress.lostskier == 3 and clock.isNight(DateTime.now().UnixTimestampMillis)
		if lit and not flare then
			makeFlare()
		elseif not lit and flare then
			flare.part:Destroy()
			flare = nil
		end
		if flare then
			local k = SQ.flare(os.clock())
			flare.beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1 - 0.6 * k), NumberSequenceKeypoint.new(0.5, 1 - 0.32 * k), NumberSequenceKeypoint.new(1, 1) })
			flare.light.Brightness = 1.3 * k
		end

		local left = if here and progress.cocoarun == 1 then cocoaLeft() else nil
		local char = player.Character
		local free = player:GetAttribute("Driving") ~= true and player:GetAttribute("Ski") == nil
		if tray and (not left or not free or tray.char ~= char or not tray.model.Parent) then
			dropTray()
		end
		if left and free and char and not tray then
			makeTray(char)
		end
		if tray and left then
			for _, e in tray.steam do
				e.Rate = 0.4 + 5.6 * SQ.steam(left)
			end
		end

		local p = hrp()
		if here and p and player:GetAttribute("Rental") == "snowcat" then
			local b = blade
			if not b then
				local part = thing("BladeSnow", p.CFrame, folder)
				local function side(x: number): ParticleEmitter
					local a = Instance.new("Attachment")
					a.CFrame = CFrame.new(x * 6.4, 0.4, 0) * CFrame.Angles(0, 0, -x * 0.95)
					a.Parent = part
					local e = spray(a, 0, 3, 0.9)
					e.Speed = NumberRange.new(9, 15)
					e.SpreadAngle = Vector2.new(18, 18)
					e.Acceleration = Vector3.new(0, -30, 0)
					return e
				end
				b = { part = part, left = side(-1), right = side(1) }
				blade = b
			end
			local bb = b :: any
			local humanoid = (p.Parent :: Instance):FindFirstChildOfClass("Humanoid")
			local up = if humanoid then humanoid.HipHeight + p.Size.Y / 2 else 3
			bb.part.CFrame = p.CFrame * CFrame.new(0, -up, -10)
			local speed = p.AssemblyLinearVelocity.Magnitude
			local close = false
			for i, d in drifts do
				if banks[i] and (Vector2.new(p.Position.X, p.Position.Z) - Vector2.new(d.x, d.z)).Magnitude < 26 then
					close = true
				end
			end
			local rate = if speed < 6 then 0 else math.min(speed / 60, 1) * (if close then 110 else 34)
			bb.left.Rate, bb.right.Rate = rate, rate
		elseif blade then
			blade.part:Destroy()
			blade = nil
		end
	end)
end

return SnowQuests
