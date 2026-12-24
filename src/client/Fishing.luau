--!strict
-- Fishing on each screen (rules in shared/Fishing, the server's side in server/Fishing, the deck
-- shared/FishingDeck, the cards Popups/Fishing):
--   • Old Pete on the Lakeside deck (a client/QuestFolk figure with his rod): his prompt gives the
--     free Starter Rod, then a tip;
--   • a Fish prompt on each glowing mark (E, or tap it on a phone);
--   • fishing: the town's buttons step aside (client/Exploring), the avatar stands at the mark
--     facing the water with the rod up and the camera over its shoulder, and one big button does
--     everything: hold to cast (the power bar runs up and down; let go in the green band for a
--     Perfect Cast), wait for the bobber to dunk, tap, then hold and let go to keep the fish in the
--     green zone on the reel bar until the catch bar fills;
--   • everyone fishing (their "Fishing" attribute) holds a rod, and their bobber and line show while
--     it's out ("FishCast").

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rules = require(Shared:WaitForChild("Fishing")) :: any
local FishModels = require(Shared:WaitForChild("FishModels")) :: any
local Catalog = require(Shared:WaitForChild("Models"):WaitForChild("Catalog")) :: any
local QuestFolk = require(script.Parent.QuestFolk) :: any
local Ui = require(script.Parent.Ui) :: any
local Icons = require(script.Parent.Icons) :: any
local Motion = require(script.Parent.Motion) :: any
local Sfx = require(script.Parent.Sounds.Sfx) :: any

local Fishing = {}

local player = Players.LocalPlayer

-- The player attribute client/Exploring lists: while it's set the town's buttons step aside.
Fishing.ATTR = "FishingNow"
Fishing.PETE_PROMPT = "PetePrompt"
Fishing.MARK_PROMPT = "FishPrompt"

-- The power bar's trip up and back (s), and how far the green zone moves a second while held.
Fishing.SWING = 1.3
Fishing.LIFT = 1.15
Fishing.DROP = 1.0

local remote: RemoteFunction? = nil
local function ask(op: string, a: any?, b: any?): any
	if not remote then
		local folder = ReplicatedStorage:FindFirstChild("Cartopia")
		remote = folder and folder:FindFirstChild("Fish") :: RemoteFunction?
	end
	if not remote then
		return { ok = false, why = "busy" }
	end
	local ok, res = pcall(function()
		return (remote :: RemoteFunction):InvokeServer(op, a, b)
	end)
	return if ok and type(res) == "table" then res else { ok = false, why = "busy" }
end

Fishing.ask = function(op: string, a: any?, b: any?): any
	return ask(op, a, b)
end

function Fishing.record(): any
	return Rules.decode(player:GetAttribute("Fish")) or Rules.clean(nil)
end

local function hasRod(): boolean
	return Fishing.record().rods.starter == true
end

local function winter(): boolean
	return Catalog.SEASON == "winter"
end

local function character(): (Model?, BasePart?, Humanoid?)
	local c = player.Character
	local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	return c, root, hum
end

local function onFoot(): boolean
	local _, root, hum = character()
	return root ~= nil and hum ~= nil and hum.Health > 0 and not hum.Sit and hum.SeatPart == nil and player:GetAttribute("Driving") ~= true
end

-- ---- Rods, lines and bobbers (everyone's) ------------------------------------------------------

type Gear = { rodId: string?, rod: Model, tip: Attachment, weld: Weld, shoulder: Instance?, c0: CFrame?, bobber: Model?, beam: Beam?, ring: Attachment?, at: Vector3?, dunk: number }
local gear: { [Player]: Gear } = {}

local function markOf(where: any): (any, any)
	if type(where) ~= "string" then
		return nil, nil
	end
	local sid, n = string.match(where, "^(%w+):(%d+)$")
	local spot = sid and Rules.spot(sid)
	local mk = spot and spot.marks[tonumber(n) or 0]
	return spot, mk
end

-- The shoulder's rest offset, read and set. A Motor6D's is its C0; with Roblox's avatar joint
-- upgrade the joint is an AnimationConstraint whose C0 can't be set, and its parent-side
-- attachment's CFrame plays the same part (Studio play-test 2026-12-24: setting C0 there threw
-- every frame and froze the player).
local function shoulderGet(j: Instance): CFrame?
	if j:IsA("Motor6D") then
		return j.C0
	elseif j:IsA("AnimationConstraint") and j.Attachment0 then
		return j.Attachment0.CFrame
	end
	return nil
end
local function shoulderSet(j: Instance, cf: CFrame)
	pcall(function()
		if j:IsA("Motor6D") then
			j.C0 = cf
		elseif j:IsA("AnimationConstraint") and j.Attachment0 then
			j.Attachment0.CFrame = cf
		end
	end)
end

local function dropGear(p: Player)
	local g = gear[p]
	if not g then
		return
	end
	gear[p] = nil
	if g.shoulder and g.c0 and g.shoulder.Parent then
		shoulderSet(g.shoulder, g.c0)
	end
	g.rod:Destroy()
	if g.bobber then
		g.bobber:Destroy()
	end
end

local function holdRod(p: Player): Gear?
	local c = p.Character
	local hand = c and (c:FindFirstChild("RightHand") or c:FindFirstChild("Right Arm")) :: BasePart?
	if not c or not hand then
		return nil
	end
	local old = gear[p]
	local rec = if p == player then Fishing.record() else Rules.decode(p:GetAttribute("Fish"))
	local rodId = if rec then rec.rod else "starter"
	-- (The weld holds the rod to the hand: Part0 is the hand. A new rod bought or picked mid-way is
	-- built afresh.)
	if old and old.rod.Parent and old.weld.Parent and old.weld.Part0 == hand and old.rodId == rodId then
		return old
	end
	dropGear(p)
	-- The rod along the hand's -Y (the fingers), turned up and out ahead.
	local grip = hand.CFrame * CFrame.new(0, -0.15, -0.1) * CFrame.Angles(-math.rad(80), 0, 0)
	local model, tipOff = FishModels.rod(rodId, grip, workspace)
	model.Name = "FishingRod_" .. p.Name
	local main = model.PrimaryPart :: BasePart
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = false
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Massless = true
			if d ~= main then
				local w = Instance.new("WeldConstraint")
				w.Part0, w.Part1 = main, d
				w.Parent = d
			end
		end
	end
	local weld = Instance.new("Weld")
	weld.Part0 = hand
	weld.Part1 = main
	weld.C0 = hand.CFrame:ToObjectSpace(main.CFrame)
	weld.Parent = main
	local tip = Instance.new("Attachment")
	tip.Name = "RodTip"
	tip.CFrame = main.CFrame:ToObjectSpace(grip * tipOff)
	tip.Parent = main
	model.Parent = c
	-- The arm up, holding the rod out in front (R15: the shoulder; R6: the arm's joint).
	local shoulder: Instance? = nil
	local upper = c:FindFirstChild("RightUpperArm")
	if upper then
		shoulder = upper:FindFirstChild("RightShoulder")
	else
		local torso = c:FindFirstChild("Torso")
		shoulder = torso and torso:FindFirstChild("Right Shoulder")
	end
	local c0 = if shoulder then shoulderGet(shoulder) else nil
	local g: Gear = { rodId = rodId, rod = model, tip = tip, weld = weld, shoulder = if c0 then shoulder else nil, c0 = c0, dunk = 0 }
	-- (Kept before anything else can go wrong, so a rod is never built twice.)
	gear[p] = g
	if shoulder and c0 and upper then
		shoulderSet(shoulder, c0 * CFrame.Angles(math.rad(55), 0, 0))
	end
	return g
end

local function bobberFor(g: Gear, at: Vector3)
	if g.bobber and g.at and (g.at - at).Magnitude < 0.01 then
		return
	end
	if g.bobber then
		g.bobber:Destroy()
	end
	local m = FishModels.bobber(CFrame.new(at), workspace, 1.4)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
	local ring = Instance.new("Attachment")
	ring.Name = "LineEnd"
	ring.Position = Vector3.new(0, 0.35, 0)
	ring.Parent = m.PrimaryPart
	local beam = Instance.new("Beam")
	beam.Attachment0 = g.tip
	beam.Attachment1 = ring
	beam.Width0, beam.Width1 = 0.04, 0.03
	beam.Color = ColorSequence.new(Color3.fromHex("#f2f6fa"))
	beam.Transparency = NumberSequence.new(0.2)
	beam.FaceCamera = true
	beam.Segments = 16
	beam.CurveSize0 = -1.2
	beam.CurveSize1 = 0.6
	beam.LightInfluence = 0.6
	beam.Parent = m
	g.bobber, g.beam, g.ring, g.at = m, beam, ring, at
end

local function clearBobber(g: Gear)
	if g.bobber then
		g.bobber:Destroy()
	end
	g.bobber, g.beam, g.ring, g.at = nil, nil, nil, nil
end

-- ---- Old Pete and the marks ---------------------------------------------------------------------

local pete: any = nil
local petePrompt: ProximityPrompt? = nil
local markPrompts: { ProximityPrompt } = {}

local function promptPart(name: string, at: Vector3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.new(1, 1, 1)
	p.CFrame = CFrame.new(at)
	return p
end

local folder: Folder? = nil
local function buildWorld()
	local f = Instance.new("Folder")
	f.Name = "Fishing"
	folder = f
	local P = Rules.PETE
	pete = QuestFolk.build("oldpete", Rules.PETE_LOOK, CFrame.new(P.x, P.y, P.z) * CFrame.Angles(0, P.yaw, 0), f)
	QuestFolk.setHold(pete, "rod")
	local pp = Instance.new("ProximityPrompt")
	pp.Name = Fishing.PETE_PROMPT
	pp.ObjectText = Rules.PETE_NAME
	pp.ActionText = "Get a free rod"
	pp.KeyboardKeyCode = Enum.KeyCode.E
	pp.HoldDuration = 0
	pp.MaxActivationDistance = Rules.PETE_REACH
	pp.RequiresLineOfSight = false
	pp.Parent = pete.head
	petePrompt = pp
	for _, spot in Rules.SPOTS do
		if not spot.open then
			continue
		end
		for i, mk in spot.marks do
			local part = promptPart(`FishMark{i}`, Vector3.new(mk.x, mk.y + 2.4, mk.z))
			local mp = Instance.new("ProximityPrompt")
			mp.Name = Fishing.MARK_PROMPT
			mp.ObjectText = spot.name
			mp.ActionText = "Fish"
			mp.KeyboardKeyCode = Enum.KeyCode.E
			mp.HoldDuration = 0
			mp.MaxActivationDistance = Rules.MARK_REACH + 1
			mp.RequiresLineOfSight = false
			mp:SetAttribute("Spot", spot.id)
			mp:SetAttribute("Mark", i)
			mp.Parent = part
			part.Parent = f
			table.insert(markPrompts, mp)
		end
	end
	f.Parent = workspace
end

-- ---- Fishing mode ------------------------------------------------------------------------------

type Mode = {
	spot: any,
	mark: any,
	markNo: number,
	phase: string, -- "ready", "power", "fly", "wait", "bite", "reel", "busy"
	power: number,
	powerT: number,
	holding: boolean,
	landing: Vector3?,
	biteAt: number,
	biteEnd: number,
	reel: any,
	fish: number, -- reel bar: the fish 0..1
	fishV: number,
	turnIn: number,
	zone: number, -- the green zone's middle 0..1
	zoneV: number,
	catchFill: number,
	reelStart: number,
	camT: number,
}
local mode: Mode? = nil
local controls: any = nil
local ui: any = nil
local ctxRef: any = nil
local hooks: any = nil

local function getControls(): any
	if controls then
		return controls
	end
	local ok, found = pcall(function()
		local module = player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule", 5)
		return module and (require(module :: ModuleScript) :: any):GetControls()
	end)
	if ok then
		controls = found
	end
	return controls
end

local function status(text: string)
	if ui then
		ui.status.Text = text
	end
end

local function paintButton(label: string, kind: string)
	if not ui then
		return
	end
	ui.label.Text = label
	-- (RODS only while the rod is out and not cast.)
	ui.rods.Visible = mode ~= nil and mode.phase == "ready"
	local cols = Ui.COLORS[kind] or Ui.COLORS.green
	local grad = ui.face:FindFirstChildOfClass("UIGradient")
	if grad then
		grad.Color = ColorSequence.new(Color3.fromHex(cols[1]), Color3.fromHex(cols[2]))
	end
end

local function showBars(power: boolean, reel: boolean)
	if not ui then
		return
	end
	ui.power.Visible = power
	ui.reel.Visible = reel
end

local function toReady()
	local m = mode
	if not m then
		return
	end
	m.phase = "ready"
	m.holding = false
	m.power = 0
	showBars(false, false)
	paintButton("HOLD TO CAST", "green")
	-- (The button says what to press; over it, where you're fishing.)
	status(m.spot.name)
	local g = gear[player]
	if g then
		clearBobber(g)
	end
end

local function stopFishing(tell: boolean)
	local m = mode
	if not m then
		return
	end
	mode = nil
	if tell then
		task.spawn(ask, "stop")
	end
	player:SetAttribute(Fishing.ATTR, nil)
	local c = getControls()
	if c then
		pcall(c.Enable, c)
	end
	local cam = workspace.CurrentCamera
	cam.CameraType = Enum.CameraType.Custom
	local _, _, hum = character()
	if hum then
		cam.CameraSubject = hum
	end
	if ui then
		ui.frame:Destroy()
		ui = nil
	end
	dropGear(player)
end

-- The over-the-shoulder view, looking out where the bobber goes.
local function cameraFor(m: Mode): CFrame
	local mk = m.mark
	local look = Vector3.new(-math.sin(mk.yaw), 0, -math.cos(mk.yaw))
	local right = Vector3.new(-look.Z, 0, look.X)
	local feet = Vector3.new(mk.x, mk.y, mk.z)
	local target = m.landing or (feet + look * 16 + Vector3.new(0, Rules.water(m.spot.id) - mk.y, 0))
	-- Behind and over the right shoulder, aimed a little under the bobber's spot so the water
	-- (and the bobber) sit above the middle of the screen, clear of the panel at the bottom
	-- (Studio play-test 2026-12-24: it mostly showed the deck and the player's head).
	local eye = feet - look * 7 + right * 3 + Vector3.new(0, 7.5, 0)
	return CFrame.lookAt(eye, target - Vector3.new(0, 2.5, 0))
end

local function buildUi(ctx: any)
	local root = ctx.gui
	local W = 560
	local frame = Ui.new("Frame", { Name = "FishPanel", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -18), Size = UDim2.fromOffset(W, 200), BackgroundTransparency = 1, Parent = root })
	local statusL = Ui.text({ Name = "Status", Text = "", TextSize = 34, Stroke = 3, StrokeColor = Ui.LINE, Position = UDim2.fromOffset(0, 0), Size = UDim2.new(1, 0, 0, 40), Parent = frame })
	-- The power bar: a rounded bar with the Perfect band and a marker running up and back.
	local power = Ui.new("Frame", { Name = "Power", Position = UDim2.fromOffset(40, 66), Size = UDim2.new(1, -80, 0, 30), BackgroundColor3 = Color3.fromHex("#1b2a4a"), Visible = false, Parent = frame }, { Ui.round(), Ui.stroke(3, Ui.WHITE) })
	local fill = Ui.new("Frame", { Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = Ui.WHITE, Parent = power }, { Ui.round(), Ui.gradient("#ffd84a", "#ff9f1a") })
	local band = Ui.new("Frame", { Name = "Perfect", Position = UDim2.fromScale(Rules.PERFECT[1], 0), Size = UDim2.fromScale(Rules.PERFECT[2] - Rules.PERFECT[1], 1), BackgroundColor3 = Color3.fromHex("#6ee05a"), BackgroundTransparency = 0.15, Parent = power }, { Ui.corner(8) })
	Ui.text({ Name = "PerfectWord", Text = "PERFECT", TextSize = 14, Stroke = 2, StrokeColor = Color3.fromHex("#1d6b22"), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, -2), Size = UDim2.fromOffset(90, 18), Parent = band })
	-- The reel bar: the water's band, the green zone you move, the fish swimming, the catch bar.
	local reel = Ui.new("Frame", { Name = "Reel", Position = UDim2.fromOffset(30, 46), Size = UDim2.new(1, -60, 0, 58), BackgroundTransparency = 1, Visible = false, Parent = frame })
	local water = Ui.new("Frame", { Name = "Water", Size = UDim2.new(1, 0, 0, 38), BackgroundColor3 = Ui.WHITE, ClipsDescendants = true, Parent = reel }, { Ui.round(), Ui.stroke(3, Ui.WHITE), Ui.gradient("#3d8fd1", "#1f5a96") })
	local zone = Ui.new("Frame", { Name = "Zone", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0.3, 0, 1, -6), BackgroundColor3 = Color3.fromHex("#6ee05a"), BackgroundTransparency = 0.2, Parent = water }, { Ui.round(), Ui.stroke(2.5, Color3.fromHex("#d7ffcf")) })
	local fishIcon = Ui.new("Frame", { Name = "Fish", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(34, 34), BackgroundTransparency = 1, Parent = water })
	local vp = Ui.new("ViewportFrame", { Name = "FishPic", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Ambient = Color3.fromHex("#c8d4e0"), LightDirection = Vector3.new(-0.4, -1, -0.6), Parent = fishIcon })
	local cam = Instance.new("Camera")
	cam.FieldOfView = 30
	cam.CFrame = CFrame.lookAt(Vector3.new(0, 0, 6), Vector3.new(0, 0, 0))
	cam.Parent = vp
	vp.CurrentCamera = cam
	local catchBar = Ui.new("Frame", { Name = "Catch", Position = UDim2.new(0, 0, 1, -14), Size = UDim2.new(1, 0, 0, 14), BackgroundColor3 = Color3.fromHex("#1b2a4a"), Parent = reel }, { Ui.round(), Ui.stroke(2, Ui.WHITE) })
	local catchFill = Ui.new("Frame", { Name = "Fill", Size = UDim2.fromScale(0.3, 1), BackgroundColor3 = Ui.WHITE, Parent = catchBar }, { Ui.round(), Ui.gradient("#8ef05c", "#2fae35") })
	-- The one big button.
	local shadow, face = Ui.button({ Name = "Action", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 0), Size = UDim2.fromOffset(300, 84) }, "green", nil, { radius = 22, stroke = 3, drop = 5, strokeColor = Color3.fromHex("#1d6b22") })
	shadow.Parent = frame
	local label = Ui.text({ Name = "Label", Text = "HOLD TO CAST", TextSize = 32, Stroke = 3, StrokeColor = Color3.fromHex("#0f2a12"), Size = UDim2.fromScale(1, 1), Parent = face })
	-- Put the rod away.
	local exitS, exitF = Ui.button({ Name = "Leave", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0.5, 168, 1, -12), Size = UDim2.fromOffset(60, 60) }, "red", function()
		pcall(Sfx.click)
		stopFishing(true)
	end, { radius = 30, stroke = 3, drop = 4, strokeColor = Color3.fromHex("#8a1020") })
	exitS.Parent = frame
	-- (A drawn X, like every close button: Luckiest Guy has no "✕".)
	Icons.draw("close", exitF, 26, Ui.WHITE, nil, UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
	-- RODS: Old Pete's rods (buy or swap), only while the rod is out and not cast.
	local rodsS = Ui.button({ Name = "Rods", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(0.5, -168, 1, -12), Size = UDim2.fromOffset(84, 60) }, "menu", function()
		if mode and mode.phase == "ready" and hooks and hooks.shop then
			pcall(Sfx.click)
			hooks.shop()
		end
	end, { radius = 18, stroke = 3, drop = 4, strokeColor = Color3.fromHex("#9a5a00"), text = "RODS", textSize = 22, textStroke = 2.5, textStrokeColor = Color3.fromHex("#5a3300") })
	rodsS.Parent = frame
	ui = { frame = frame, status = statusL, power = power, fill = fill, reel = reel, zone = zone, fishIcon = fishIcon, fishVp = vp, catchFill = catchFill, face = face, label = label, rods = rodsS }
	return face
end

local function setReelFish(rarity: string)
	if not ui then
		return
	end
	for _, c in ui.fishVp:GetChildren() do
		if c:IsA("Model") then
			c:Destroy()
		end
	end
	-- The fight's fish is a silhouette in the rarity's colour (which fish it is shows when it's landed).
	local m = FishModels.fish(Rules.fishAt(mode and mode.spot.id or "lake")[1].id, CFrame.Angles(0, -math.pi / 2, 0), ui.fishVp, 2.6 / 2.2)
	local col = Color3.fromHex(Rules.rarity(rarity).color)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Color = col
			d.Material = Enum.Material.SmoothPlastic
		elseif d:IsA("Light") then
			d.Enabled = false
		end
	end
end

local function press(down: boolean)
	local m = mode
	if not m then
		return
	end
	m.holding = down
	if down then
		if m.phase == "ready" then
			m.phase = "power"
			m.powerT = 0
			showBars(true, false)
			paintButton("LET GO!", "menu")
			status("Let go in the green")
		elseif m.phase == "bite" then
			m.phase = "busy"
			task.spawn(function()
				local res = ask("hook")
				local mm = mode
				if not mm or mm ~= m then
					return
				end
				if not res.ok then
					pcall(Sfx.error)
					status(if res.why == "early" then "Too soon! It swam off" else "Too slow! It got away")
					task.wait(1.2)
					if mode == m then
						toReady()
					end
					return
				end
				local r = res.data
				m.reel = r
				m.phase = "reel"
				m.fish, m.fishV, m.turnIn = 0.5, 0, 0
				m.zone, m.zoneV = 0.5, 0
				m.catchFill = Rules.REEL_START
				m.reelStart = os.clock()
				ui.zone.Size = UDim2.new(math.clamp(r.zone, 0.12, 0.6), 0, 1, -6)
				setReelFish(r.rarity)
				showBars(false, true)
				paintButton("HOLD TO REEL", "garage")
				status("Keep it in the green!")
				pcall(Sfx.play, "fish-hook")
			end)
		elseif m.phase == "wait" then
			-- Tapped before any bite: the fish is scared off.
			m.phase = "busy"
			task.spawn(function()
				ask("hook")
				if mode == m then
					pcall(Sfx.error)
					status("Too soon! Wait for the splash")
					task.wait(1.1)
					if mode == m then
						toReady()
					end
				end
			end)
		end
	else
		if m.phase == "power" then
			local p = m.power
			m.phase = "fly"
			showBars(false, false)
			local perfect = p >= Rules.PERFECT[1] and p <= Rules.PERFECT[2]
			paintButton("WAIT…", "navy")
			status(if perfect then "PERFECT CAST!" else "Nice cast!")
			pcall(Sfx.play, "fish-cast")
			task.spawn(function()
				local res = ask("cast", p)
				local mm = mode
				if not mm or mm ~= m then
					return
				end
				if not res.ok then
					status("Try again")
					task.wait(0.8)
					if mode == m then
						toReady()
					end
					return
				end
				local x, y, z = Rules.landing(m.spot.id, m.mark, p, winter())
				m.landing = Vector3.new(x, y, z)
				local wait = res.data.wait
				m.biteAt = os.clock() + wait
				m.biteEnd = m.biteAt + Rules.HOOK_WINDOW
				-- The bobber flies out on an arc, then sits bobbing.
				local g = holdRod(player)
				if g then
					local from = g.tip.WorldPosition
					local t0 = os.clock()
					bobberFor(g, from)
					while mode == m and os.clock() - t0 < Rules.FLY do
						local k = (os.clock() - t0) / Rules.FLY
						local pos = from:Lerp(m.landing :: Vector3, k) + Vector3.new(0, math.sin(k * math.pi) * 4, 0)
						if g.bobber then
							g.bobber:PivotTo(CFrame.new(pos))
						end
						RunService.RenderStepped:Wait()
					end
					if mode ~= m then
						return
					end
					g.at = m.landing
					pcall(Sfx.play, "fish-plop")
				end
				m.phase = "wait"
				status("Wait for a bite…")
			end)
		end
	end
end

local function startFishing(spot: any, markNo: number)
	if mode or not ctxRef then
		return
	end
	local mk = spot.marks[markNo]
	local res = ask("start", spot.id, markNo)
	if not res.ok then
		if res.why == "no rod" then
			ctxRef.toast("🎣 Get a free rod from Old Pete first!")
		elseif res.why == "seated" then
			ctxRef.toast("🎣 Get out of the car to fish")
		end
		return
	end
	local _, root = character()
	if not root then
		return
	end
	local m: Mode = { spot = spot, mark = mk, markNo = markNo, phase = "ready", power = 0, powerT = 0, holding = false, landing = nil, biteAt = 0, biteEnd = 0, reel = nil, fish = 0.5, fishV = 0, turnIn = 0, zone = 0.5, zoneV = 0, catchFill = 0, reelStart = 0, camT = 0 }
	mode = m
	player:SetAttribute(Fishing.ATTR, true)
	local c = getControls()
	if c then
		pcall(c.Disable, c)
	end
	-- Stand on the mark facing the water.
	root.AssemblyLinearVelocity = Vector3.zero
	root.CFrame = CFrame.new(mk.x, mk.y + 3, mk.z) * CFrame.Angles(0, mk.yaw, 0)
	holdRod(player)
	local face = buildUi(ctxRef)
	face.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			press(true)
		end
	end)
	face.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			press(false)
		end
	end)
	local cam = workspace.CurrentCamera
	cam.CameraType = Enum.CameraType.Scriptable
	local want = cameraFor(m)
	if Motion.live() then
		TweenService:Create(cam, TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { CFrame = want }):Play()
	else
		cam.CFrame = want
	end
	cam.Focus = CFrame.new(Vector3.new(mk.x, mk.y, mk.z))
	toReady()
	pcall(Sfx.equip)
end

local function landed(m: Mode, ok: boolean)
	m.phase = "busy"
	task.spawn(function()
		local res = ask("land", ok)
		if mode ~= m then
			return
		end
		local g = gear[player]
		if res.ok then
			pcall(Sfx.play, "fish-splash")
			status("Caught!")
			if g then
				clearBobber(g)
			end
			if hooks and hooks.caught then
				hooks.caught(res.data)
			end
			task.wait(0.4)
		else
			pcall(Sfx.lose)
			status(if res.why == "town not loaded" then "Your town is still loading" else "It got away!")
			task.wait(1.2)
		end
		if mode == m then
			toReady()
		end
	end)
end

local function step(dt: number)
	local m = mode
	if not m then
		return
	end
	if not onFoot() then
		stopFishing(true)
		return
	end
	local cam = workspace.CurrentCamera
	if cam.CameraType == Enum.CameraType.Scriptable then
		local want = cameraFor(m)
		cam.CFrame = cam.CFrame:Lerp(want, math.min(1, dt * 3))
		cam.Focus = CFrame.new(m.landing or Vector3.new(m.mark.x, m.mark.y, m.mark.z))
	end
	local now = os.clock()
	if m.phase == "power" then
		m.powerT += dt
		local k = (m.powerT % Fishing.SWING) / Fishing.SWING
		m.power = 1 - math.abs(1 - 2 * k)
		if ui then
			ui.fill.Size = UDim2.fromScale(math.max(0.02, m.power), 1)
		end
	elseif m.phase == "wait" then
		if now >= m.biteAt then
			m.phase = "bite"
			paintButton("TAP!", "shop")
			status("A bite!")
			pcall(Sfx.play, "fish-bite")
			if ui and Motion.live() then
				Motion.pop(ui.face, 1.12)
			end
		end
	elseif m.phase == "bite" then
		if now > m.biteEnd + 0.15 then
			m.phase = "busy"
			task.spawn(function()
				ask("hook")
				if mode == m then
					status("Too slow! It got away")
					task.wait(1.1)
					if mode == m then
						toReady()
					end
				end
			end)
		end
	elseif m.phase == "reel" then
		local r = m.reel
		-- The fish: drifts toward a spot it picks, picking a new one `turn` times a second.
		m.turnIn -= dt
		if m.turnIn <= 0 then
			m.turnIn = (0.5 + math.random()) / r.turn
			m.fishV = (math.random() * 2 - 1) * r.speed * 2
		end
		m.fish += m.fishV * dt
		if m.fish < 0.05 then
			m.fish, m.fishV = 0.05, math.abs(m.fishV)
		elseif m.fish > 0.95 then
			m.fish, m.fishV = 0.95, -math.abs(m.fishV)
		end
		-- The zone: lifts while held, drops when let go, with a little weight.
		local target = if m.holding then Fishing.LIFT else -Fishing.DROP
		m.zoneV += (target - m.zoneV) * math.min(1, dt * 6)
		local half = math.clamp(r.zone, 0.12, 0.6) / 2
		m.zone = math.clamp(m.zone + m.zoneV * dt, half, 1 - half)
		if (m.zone <= half and m.zoneV < 0) or (m.zone >= 1 - half and m.zoneV > 0) then
			m.zoneV = 0
		end
		local inside = math.abs(m.fish - m.zone) <= half
		m.catchFill += (if inside then r.gain else -Rules.REEL_LOSE) * dt
		if ui then
			ui.zone.Position = UDim2.fromScale(m.zone, 0.5)
			ui.fishIcon.Position = UDim2.fromScale(m.fish, 0.5)
			ui.fishIcon.Rotation = math.clamp(m.fishV * 40, -18, 18)
			ui.catchFill.Size = UDim2.fromScale(math.clamp(m.catchFill, 0.02, 1), 1)
		end
		local g = gear[player]
		if g and g.bobber and g.at then
			g.bobber:PivotTo(CFrame.new((g.at :: Vector3) + Vector3.new((m.fish - 0.5) * 1.6, -0.25 + math.sin(now * 14) * 0.08, 0)))
		end
		if m.catchFill >= 1 and now - m.reelStart >= Rules.reelMin(r.rarity) + 0.5 then
			landed(m, true)
		elseif m.catchFill <= 0 or now - m.reelStart > Rules.REEL_MAX - 1 then
			landed(m, false)
		end
	end
end

-- Everyone's gear, each frame: rods for whoever is fishing, bobbers bobbing (dunking on a bite).
local function stepGear(dt: number)
	local now = os.clock()
	for _, p in Players:GetPlayers() do
		local where = p:GetAttribute("Fishing")
		local mine = p == player
		local fishing = if mine then mode ~= nil else where ~= nil
		if not fishing then
			if gear[p] then
				dropGear(p)
			end
			continue
		end
		local g = holdRod(p)
		if not g then
			continue
		end
		if not mine then
			local cast = p:GetAttribute("FishCast")
			local spot, mk = markOf(where)
			if type(cast) == "number" and spot and mk then
				local x, y, z = Rules.landing(spot.id, mk, cast, winter())
				bobberFor(g, Vector3.new(x, y, z))
			elseif g.bobber then
				clearBobber(g)
			end
		end
		if g.bobber and g.at then
			local m = if mine then mode else nil
			local phase = if m then m.phase else "wait"
			if phase ~= "reel" and phase ~= "fly" then
				local dunk = if phase == "bite" then -0.45 + math.sin(now * 22) * 0.12 else math.sin(now * 2.2 + p.UserId % 7) * 0.06
				g.bobber:PivotTo(CFrame.new((g.at :: Vector3) + Vector3.new(0, dunk, 0)) * CFrame.Angles(math.sin(now * 1.7) * 0.08, 0, math.cos(now * 1.3) * 0.08))
			end
		end
	end
	local _ = dt
end

function Fishing.start(ctx: any, on: { caught: (result: any) -> (), rod: () -> (), shop: (() -> ())? })
	ctxRef = ctx
	hooks = on
	buildWorld()
	Players.PlayerRemoving:Connect(dropGear)
	-- Old Pete's prompt says what he has for you; the marks' prompts show only on foot.
	local function refresh()
		if petePrompt then
			petePrompt.ActionText = if hasRod() then "Buy rods" else "Get a free rod"
		end
		local can = onFoot() and mode == nil
		for _, mp in markPrompts do
			mp.Enabled = can
		end
	end
	player:GetAttributeChangedSignal("Fish"):Connect(refresh)
	player:GetAttributeChangedSignal("Driving"):Connect(refresh)
	ProximityPromptService.PromptTriggered:Connect(function(p: ProximityPrompt)
		if p == petePrompt then
			if hasRod() then
				if on.shop then
					on.shop()
				end
				return
			end
			task.spawn(function()
				local res = ask("rod")
				if res.ok then
					on.rod()
				else
					ctx.toast("🎣 Old Pete is busy, try again")
				end
			end)
		elseif p.Name == Fishing.MARK_PROMPT then
			local spot = Rules.spot(p:GetAttribute("Spot") :: any)
			local n = p:GetAttribute("Mark") :: any
			if not spot or type(n) ~= "number" then
				return
			end
			if not hasRod() then
				ctx.toast("🎣 Get a free rod from Old Pete first!")
				return
			end
			task.spawn(startFishing, spot, n)
		end
	end)
	-- Space and E work the big button on a keyboard.
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if mode and (input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.E) then
			press(true)
		end
		local _ = processed
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if mode and (input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.E) then
			press(false)
		end
	end)
	player.CharacterRemoving:Connect(function()
		stopFishing(true)
	end)
	local lastRefresh = 0
	RunService.RenderStepped:Connect(function(dt: number)
		step(dt)
		stepGear(dt)
		local now = os.clock()
		if pete then
			local _, root = character()
			if root and (root.Position - pete.base.Position).Magnitude < 160 then
				QuestFolk.update(pete, now, root.Position)
			end
		end
		if now - lastRefresh > 0.5 then
			lastRefresh = now
			refresh()
		end
	end)
	refresh()
end

-- For previews (tools/emulate): the panel in a phase, without the server.
function Fishing._preview(ctx: any, phase: string)
	ctxRef = ctx
	local spot = Rules.SPOTS[1]
	mode = { spot = spot, mark = spot.marks[1], markNo = 1, phase = "ready", power = 0, powerT = 0, holding = false, landing = nil, biteAt = 0, biteEnd = 0, reel = nil, fish = 0.5, fishV = 0, turnIn = 0, zone = 0.5, zoneV = 0, catchFill = 0, reelStart = 0, camT = 0 }
	buildUi(ctx)
	toReady()
	if phase ~= "ready" then
		mode.phase = if phase == "power" then "power" elseif phase == "bite" then "bite" else "reel"
	end
	if phase == "power" then
		showBars(true, false)
		ui.fill.Size = UDim2.fromScale(0.62, 1)
		paintButton("LET GO!", "menu")
		status("Let go in the green")
	elseif phase == "bite" then
		paintButton("TAP!", "shop")
		status("A bite!")
	elseif phase == "reel" then
		showBars(false, true)
		ui.zone.Size = UDim2.new(0.3, 0, 1, -6)
		ui.zone.Position = UDim2.fromScale(0.42, 0.5)
		ui.fishIcon.Position = UDim2.fromScale(0.5, 0.5)
		ui.catchFill.Size = UDim2.fromScale(0.64, 1)
		setReelFish("rare")
		paintButton("HOLD TO REEL", "garage")
		status("Keep it in the green!")
	end
	return ui
end

return Fishing
