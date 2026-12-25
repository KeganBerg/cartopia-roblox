--!strict
-- After Dark's drift battles on this player's screen (shared/AfterDark; server/AfterDark keeps the
-- score):
--   - While the meet's on, tonight's drift box is painted on the street by the meet's way in, in the
--     Night Owls' cyan, with "STOP HERE / DRIFT BATTLE" over it. The Night Owl you're up against
--     waits in their car just past it, and a sign on the sidewalk says what to do and shows
--     tonight's best drifts on this server.
--   - Stopped in the box, F (or the prompt on their car) starts it: 3, 2, 1, then 30 seconds to
--     drift anywhere. The Night Owl tails you (their car follows your line a moment behind, as in a
--     real tandem). The card up top: your points filling a bar to their score, and the clock.
--   - Then the result: you and them, both scores, and what you won.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AD = require(Shared:WaitForChild("AfterDark")) :: any
local Ui = require(script.Parent.Ui) :: any
local Motion = require(script.Parent.Motion) :: any
local Sfx = require(script.Parent.Sounds.Sfx) :: any

local Battle = {}

local NEAR = 420 -- the box, the sign and the waiting car within this of the box
local TAIL = 0.75 -- seconds: the Night Owl follows your line this far behind
local CYAN = Color3.fromHex(AD.CYAN)

local player = Players.LocalPlayer

local function hudRoot(): Instance?
	local pg = player:FindFirstChild("PlayerGui")
	local hud = pg and pg:FindFirstChild("Cartopia")
	return hud and hud:FindFirstChild("Root")
end

local function toast(text: string)
	local root = hudRoot()
	local list = root and root:FindFirstChild("Toasts")
	if not list then
		return
	end
	local t = Ui.toast(list, text, math.floor(os.clock() * 10) % 100000)
	task.delay(4, function()
		Motion.out(t)
	end)
end

local function sfx(name: string)
	pcall(function()
		local f = Sfx[name]
		if type(f) == "function" then
			f()
		end
	end)
end

local function layout()
	pcall(function()
		(require(script.Parent.RacewayHud) :: any).layout()
	end)
end

local folder: Folder? = nil
local function holder(): Folder
	if not folder or not folder.Parent then
		local f = Instance.new("Folder")
		f.Name = "AfterDarkBattle"
		f.Parent = workspace
		folder = f
	end
	return folder :: Folder
end

local function boxCf(b: any, y: number?): CFrame
	local p = Vector3.new(b.x, (y or b.y), b.z)
	return CFrame.lookAt(p, p + Vector3.new(b.dx, 0, b.dz))
end

local function plain(parent: Instance, name: string, size: Vector3, cf: CFrame, colour: string, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = cf
	p.Color = Color3.fromHex(colour)
	p.Material = material or Enum.Material.SmoothPlastic
	p.Parent = parent
	return p
end

-- ---- The box, the sign and the waiting car --------------------------------------------------------

local scene: { spot: string, model: Model, board: Frame?, car: Model?, owl: number?, bb: BillboardGui? }? = nil

-- The sign's "tonight's best" rows from the server's board (workspace AfterDarkBoard).
local function boardRows(): { { any } }
	local raw = workspace:GetAttribute("AfterDarkBoard")
	if type(raw) ~= "string" then
		return {}
	end
	local ok, t = pcall(function()
		return HttpService:JSONDecode(raw)
	end)
	return if ok and type(t) == "table" and type(t.rows) == "table" then t.rows else {}
end

local function drawBoard(list: Frame)
	for _, c in list:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	local rows = boardRows()
	if #rows == 0 then
		Ui.text({ Text = "Be the first tonight!", TextSize = 30, Size = UDim2.new(1, 0, 0, 44), TextColor3 = Color3.fromHex("#cfe9f5"), Body = true, Weight = "heavy", Parent = list })
		return
	end
	for i = 1, math.min(3, #rows) do
		local r = rows[i]
		local row = Ui.new("Frame", { Size = UDim2.new(1, 0, 0, 44), Position = UDim2.fromOffset(0, (i - 1) * 48), BackgroundTransparency = 1, Parent = list })
		Ui.text({ Text = tostring(i), TextSize = 32, Size = UDim2.fromOffset(40, 44), TextColor3 = Color3.fromHex(if i == 1 then AD.AMBER else "#cfe9f5"), Stroke = 2, Parent = row })
		local name = Ui.text({ Text = tostring(r[1]), TextSize = 30, TextScaled = true, Position = UDim2.fromOffset(48, 0), Size = UDim2.new(1, -200, 1, 0), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Ui.WHITE, Body = true, Weight = "heavy", Parent = row })
		Ui.new("UITextSizeConstraint", { MaxTextSize = 30, MinTextSize = 16, Parent = name })
		Ui.text({ Text = Ui.commas(tonumber(r[2]) or 0), TextSize = 32, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.fromOffset(144, 44), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = CYAN, Stroke = 2, Parent = row })
	end
end

local signFace: (gui: Instance) -> Frame

-- The sign on the sidewalk by the box: the title, what to do, tonight's best.
local function buildSign(parent: Instance, spot: any): Frame?
	local b = spot.box
	local y = b.y
	local base = Vector3.new(b.sx, y, b.sz)
	-- (Facing the box's middle, across the street.)
	local face = CFrame.lookAt(base, Vector3.new(b.x, y, b.z))
	local W, H, LEG = 12, 8.4, 4.2
	for _, sd in { -1, 1 } do
		plain(parent, "OwlSignPost", Vector3.new(0.5, LEG + H, 0.5), face * CFrame.new(sd * (W / 2 - 0.6), (LEG + H) / 2, 0.35), "#1b2030", Enum.Material.Metal)
		plain(parent, "OwlSignFoot", Vector3.new(1.4, 0.3, 1.4), face * CFrame.new(sd * (W / 2 - 0.6), 0.15, 0.35), "#2a3142", Enum.Material.Metal)
	end
	local board = plain(parent, "OwlSign", Vector3.new(W, H, 0.4), face * CFrame.new(0, LEG + H / 2, 0), AD.INK, Enum.Material.SmoothPlastic)
	-- Neon edges, cyan and pink, as the meet's.
	plain(parent, "OwlSignNeon", Vector3.new(W + 0.3, 0.18, 0.18), face * CFrame.new(0, LEG + H + 0.05, -0.15), AD.CYAN, Enum.Material.Neon)
	plain(parent, "OwlSignNeon", Vector3.new(W + 0.3, 0.18, 0.18), face * CFrame.new(0, LEG - 0.05, -0.15), AD.PINK, Enum.Material.Neon)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "OwlSignGui"
	gui.Face = Enum.NormalId.Front
	gui.CanvasSize = Vector2.new(600, 420)
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.LightInfluence = 0
	gui.MaxDistance = 260
	gui.Parent = board
	return signFace(gui)
end

-- The sign's face (600 x 420).
function signFace(gui: Instance): Frame
	local bg = Ui.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromHex(AD.INK), Parent = gui })
	Ui.gradient("#1a2340", "#0b0f1c").Parent = bg
	Ui.text({ Text = "DRIFT BATTLE", TextSize = 64, Position = UDim2.fromOffset(0, 16), Size = UDim2.new(1, 0, 0, 70), TextColor3 = CYAN, Stroke = 3, Parent = bg })
	Ui.text({ Text = "Stop in the box to drift or race", TextSize = 30, Position = UDim2.fromOffset(0, 92), Size = UDim2.new(1, 0, 0, 36), TextColor3 = Ui.WHITE, Body = true, Weight = "heavy", Parent = bg })
	-- (A soft pink rule, fading out at both ends.)
	local rule = Ui.new("Frame", { Position = UDim2.new(0.08, 0, 0, 142), Size = UDim2.new(0.84, 0, 0, 3), BackgroundColor3 = Color3.fromHex(AD.PINK), Parent = bg })
	Ui.new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, 0.25), NumberSequenceKeypoint.new(0.75, 0.25), NumberSequenceKeypoint.new(1, 1) }), Parent = rule })
	Ui.text({ Text = "TONIGHT'S BEST", TextSize = 34, Position = UDim2.fromOffset(0, 156), Size = UDim2.new(1, 0, 0, 40), TextColor3 = Color3.fromHex(AD.AMBER), Stroke = 2, Parent = bg })
	local list = Ui.new("Frame", { Name = "Rows", Position = UDim2.new(0.08, 0, 0, 206), Size = UDim2.new(0.84, 0, 0, 150), BackgroundTransparency = 1, Parent = bg })
	drawBoard(list)
	return list
end

-- The box: four soft painted lines, DRIFT painted between them, and the words over it.
local function buildBox(parent: Instance, spot: any)
	local b = spot.box
	local cf = boxCf(b, b.y + 0.06)
	local half, long = AD.BOX_WIDE / 2, AD.BOX_LONG / 2
	for _, s in { { 0, -long, half * 2 + 0.9, 0.9 }, { 0, long, half * 2 + 0.9, 0.9 }, { -half, 0, 0.9, long * 2 }, { half, 0, 0.9, long * 2 } } do
		-- (Lit lines, so the box reads on a dark street.)
		local p = plain(parent, "OwlBoxLine", Vector3.new(s[3], 0.1, s[4]), cf * CFrame.new(s[1], 0, s[2]), AD.CYAN, Enum.Material.Neon)
		p.Transparency = 0.25
	end
	-- (DRIFT painted on the road in the box, reading from the way in.)
	local paint = plain(parent, "OwlBoxWord", Vector3.new(half * 2 - 2, 0.05, 8), cf * CFrame.new(0, 0, 0), "#000000")
	paint.Transparency = 1
	local g = Instance.new("SurfaceGui")
	g.Face = Enum.NormalId.Top
	g.CanvasSize = Vector2.new(400, 320)
	g.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	g.LightInfluence = 0.2
	g.MaxDistance = 300
	g.Parent = paint
	Ui.text({ Text = "DRIFT", TextSize = 150, Size = UDim2.fromScale(1, 1), TextColor3 = CYAN, TextTransparency = 0.15, Rotation = 180, Parent = g })
	local label = plain(parent, "OwlBoxLabel", Vector3.new(1, 1, 1), cf * CFrame.new(0, 6, 0), "#000000")
	label.Transparency = 1
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(240, 64)
	bb.MaxDistance = 320
	bb.LightInfluence = 0
	bb.Name = "OwlBoxBillboard"
	bb.Adornee = label
	bb.Parent = label
	Ui.text({ Text = "STOP HERE\nDRIFT OR RACE", TextSize = 24, Size = UDim2.fromScale(1, 1), TextColor3 = CYAN, Stroke = 2.5, StrokeColor = Ui.LINE, Parent = bb })
end

-- Where the Night Owl waits: just past the box, in its lane, facing the same way.
local function waitCf(spot: any): CFrame
	local b = spot.box
	local ahead = AD.BOX_LONG / 2 + 14
	-- (The game's car models face +z: turned round from lookAt's -z, as client/StoryRace's.)
	return boxCf({ x = b.x + b.dx * ahead, z = b.z + b.dz * ahead, dx = b.dx, dz = b.dz }, b.y) * CFrame.Angles(0, math.pi, 0)
end

local remote: RemoteEvent? = nil

local function setOwl(spot: any, owlIx: number)
	local sc = scene
	if not sc or (sc.owl == owlIx and sc.car and sc.car.Parent) then
		return
	end
	if sc.car then
		sc.car:Destroy()
		sc.car = nil
	end
	local owl = AD.OWLS[owlIx]
	local Meet = require(script.Parent.AfterDark) :: any
	local car = Meet.showCar({ 0, 0, 0, owl.car, owl.paint, owl.glow }, waitCf(spot), sc.model, true)
	if not car then
		return
	end
	sc.car, sc.owl = car, owlIx
	local hit = car:FindFirstChild("Hit") :: BasePart?
	if hit then
		hit.CanCollide = false
		local p = Instance.new("ProximityPrompt")
		p.ActionText = "Drift battle"
		p.ObjectText = owl.name
		p.KeyboardKeyCode = Enum.KeyCode.F
		p.GamepadKeyCode = Enum.KeyCode.ButtonX
		p.HoldDuration = 0
		p.MaxActivationDistance = 34
		p.RequiresLineOfSight = false
		p.Triggered:Connect(function()
			if remote then
				remote:FireServer("battle")
			end
		end)
		p.Parent = hit
	end
end

local function clearScene()
	if scene then
		scene.model:Destroy()
		scene = nil
	end
end

local function buildScene(spot: any)
	clearScene()
	local m = Instance.new("Model")
	m.Name = `OwlBox_{spot.id}`
	buildBox(m, spot)
	local board = buildSign(m, spot)
	m.Parent = holder()
	scene = { spot = spot.id, model = m, board = board, bb = m:FindFirstChild("OwlBoxBillboard", true) :: BillboardGui? }
end

-- ---- The battle ---------------------------------------------------------------------------------

local battle: { goAt: number, owl: number, went: boolean, ended: number?, trail: { { any } } }? = nil
local hud: { frame: Frame, fill: Frame, pts: TextLabel, clock: TextLabel, big: TextLabel, owl: any }? = nil
local card: Frame? = nil

local function closeHud()
	if hud then
		hud.frame:Destroy()
		hud = nil
		layout()
	end
end

-- The card up top: the Night Owl's face and score, your points on the bar, the clock.
local function openHud(owlIx: number)
	closeHud()
	local parent = hudRoot()
	if not parent then
		return
	end
	local owl = AD.OWLS[owlIx]
	local W, H = 420, 128
	local shadow, face = Ui.shadowed({ Name = "AfterDarkDrift", ZIndex = 40, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 12), Size = UDim2.fromOffset(W, H), Parent = parent }, { radius = 18, stroke = 3, drop = 5, dark = 0.35, color = Ui.WHITE })
	Ui.gradient("#1a2a4a", "#0b0f1c").Parent = face
	local StoryTalk = require(script.Parent.StoryTalk) :: any
	StoryTalk.portrait(owl.id, face, 40, UDim2.fromOffset(14, 6), 42)
	Ui.text({ Text = "DRIFT BATTLE", TextSize = 22, Position = UDim2.fromOffset(62, 10), Size = UDim2.new(0.6, -62, 0, 26), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = CYAN, Stroke = 1.5, Parent = face })
	local clock = Ui.text({ Text = `⏱ {AD.BATTLE}`, TextSize = 26, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -18, 0, 8), Size = UDim2.fromOffset(90, 30), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = Ui.WHITE, Stroke = 2, Parent = face })
	local bar = Ui.new("Frame", { Position = UDim2.fromOffset(18, 52), Size = UDim2.new(1, -36, 0, 24), BackgroundColor3 = Color3.fromHex("#070a14"), Parent = face })
	Ui.round().Parent = bar
	local fill = Ui.new("Frame", { Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = CYAN, Parent = bar })
	Ui.round().Parent = fill
	Ui.gradient("#9ff0ff", "#1aa8d6").Parent = fill
	local pts = Ui.text({ Text = "0", TextSize = 28, Position = UDim2.fromOffset(18, 84), Size = UDim2.new(0.5, -18, 0, 34), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = CYAN, Stroke = 2, Parent = face })
	Ui.text({ Text = `{string.upper(owl.name)} {Ui.commas(owl.target)}`, TextSize = 28, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -18, 0, 84), Size = UDim2.new(0.5, -18, 0, 34), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = Color3.fromHex(AD.PINK), Stroke = 2, Parent = face })
	local big = Ui.text({ Text = "", TextSize = 64, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, 8), Size = UDim2.fromOffset(200, 70), TextColor3 = Ui.WHITE, Stroke = 4, Shadow = 5, Parent = face })
	hud = { frame = shadow, fill = fill, pts = pts, clock = clock, big = big, owl = owl }
	layout()
	Motion.pop(shadow)
end

local function setPts(pts: number)
	if not hud then
		return
	end
	hud.pts.Text = Ui.commas(pts)
	hud.fill.Size = UDim2.new(math.clamp(pts / hud.owl.target, 0, 1), 0, 1, 0)
end

local function closeCard()
	if card then
		card:Destroy()
		card = nil
	end
end

-- The result: you and the Night Owl, both scores; a win's coins, XP and Rep; your best.
local function showCard(e: any)
	closeCard()
	local parent = hudRoot()
	local owl = AD.OWLS[tonumber(e.owl) or 1]
	if not parent or not owl then
		return
	end
	local won = e.op == "won"
	local paid = won and (tonumber(e.coins) or 0) > 0
	local H = if won then 300 else 276
	local shadow, face = Ui.shadowed({ Name = "AfterDarkResult", ZIndex = 50, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(440, H), Parent = parent }, { radius = 22, stroke = 3, drop = 6, dark = 0.35, color = Ui.WHITE })
	Ui.gradient("#1a2a4a", "#0b0f1c").Parent = face
	Ui.text({ Text = "DRIFT BATTLE", TextSize = 20, Position = UDim2.fromOffset(0, 14), Size = UDim2.new(1, 0, 0, 24), TextColor3 = CYAN, Stroke = 1.5, Parent = face })
	Ui.text({ Text = if won then "YOU WIN!" else `{string.upper(owl.name)} WINS`, TextSize = 46, Position = UDim2.fromOffset(0, 42), Size = UDim2.new(1, 0, 0, 52), TextColor3 = if won then Color3.fromHex("#7CFC6A") else Ui.WHITE, Stroke = 3, Shadow = 5, Parent = face })
	local row = Ui.new("Frame", { Position = UDim2.fromOffset(30, 104), Size = UDim2.new(1, -60, 0, 64), BackgroundTransparency = 1, Parent = face })
	local function score(x: number, label: string, v: number, c: Color3)
		Ui.text({ Text = label, TextSize = 16, Body = true, Weight = "heavy", Position = UDim2.new(x, 0, 0, 0), Size = UDim2.new(0.5, 0, 0, 20), TextColor3 = Color3.fromHex("#cfe0f0"), Parent = row })
		Ui.text({ Text = Ui.commas(v), TextSize = 34, Position = UDim2.new(x, 0, 0, 22), Size = UDim2.new(0.5, 0, 0, 40), TextColor3 = c, Stroke = 2, Parent = row })
	end
	score(0, "YOU", tonumber(e.pts) or 0, if won then Color3.fromHex("#7CFC6A") else Ui.WHITE)
	score(0.5, string.upper(owl.name), tonumber(e.target) or owl.target, Color3.fromHex(AD.PINK))
	if paid then
		-- What it paid, centred: coins, XP, Rep.
		local line = Ui.new("Frame", { Position = UDim2.fromOffset(20, 178), Size = UDim2.new(1, -40, 0, 34), BackgroundTransparency = 1, Parent = face })
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 22), Parent = line })
		for _, it in { { `💰 {Ui.commas(e.coins)}`, "#ffd23f" }, { `+{e.xp} XP`, "#9ff0ff" }, { `+{e.rep} REP`, AD.AMBER } } do
			local t = Ui.text({ Text = it[1], TextSize = 28, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 34), TextColor3 = Color3.fromHex(it[2]), Stroke = 2, Parent = line })
			t.Size = UDim2.fromOffset(Ui.textWidth(it[1], 28) + 6, 34)
		end
	else
		local next = if won then "Five paid wins a night. Drift on for the board!" else "Stop in the box and drift again!"
		Ui.text({ Text = next, TextSize = 17, Body = true, Weight = "heavy", Position = UDim2.fromOffset(20, 180), Size = UDim2.new(1, -40, 0, 24), TextColor3 = Color3.fromHex("#ffd23f"), Parent = face })
	end
	Ui.buy({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16), Size = UDim2.fromOffset(150, 42), Parent = face }, "OK", "green", closeCard)
	card = shadow
	Motion.pop(shadow)
	-- (A win's card stays until OK: its XP can level you up, and the Level Up card opens over it;
	-- play-test 2026-12-24. A loss's goes by itself.)
	if not won then
		local mine = shadow
		task.delay(10, function()
			if card == mine then
				closeCard()
			end
		end)
	end
end

local WHY_NO = {
	box = "Stop your car in the cyan DRIFT box first",
	car = "Get in your car to drift",
	closed = "🌙 The Night Owls only come out at night",
	busy = "You're already drifting!",
}
local WHY_CANCEL = {
	["false"] = "You left the box before GO! Stop in it and try again",
	car = "Battle off: you left your car",
	warp = "Battle off",
	quit = "You left the battle",
	dawn = "Dawn! The Night Owls have gone home",
}

-- No police chase while a battle's on, nor just after it (client/Police reads this): play-test
-- 2026-12-24, busted on the street the moment a battle ended.
local calmUntil = 0
local function calm(on: boolean)
	if on then
		player:SetAttribute("AfterDarkBattle", true)
		return
	end
	local mine = os.clock() + 6
	calmUntil = mine
	task.delay(6, function()
		if calmUntil == mine and not battle then
			player:SetAttribute("AfterDarkBattle", nil)
		end
	end)
end

local function endBattle()
	if battle then
		battle.ended = workspace:GetServerTimeNow()
	end
	calm(false)
	closeHud()
end

local function onEvent(e: any)
	if type(e) ~= "table" then
		return
	end
	if e.op == "count" then
		closeCard()
		battle = { goAt = tonumber(e.goAt) or workspace:GetServerTimeNow(), owl = tonumber(e.owl) or 1, went = false, trail = {} }
		-- (Onto the box's middle line, facing along it, camera behind.)
		local open, spot = (require(script.Parent.AfterDark) :: any).state()
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if open and root then
			local b = spot.box
			local at = Vector3.new(b.x, root.Position.Y, b.z)
			pcall(function()
				(require(script.Parent.CarDrive) :: any).place(CFrame.lookAt(at, at + Vector3.new(b.dx, 0, b.dz)))
			end)
		end
		calm(true)
		openHud(battle.owl)
		sfx("unlock")
	elseif e.op == "drift" then
		setPts(tonumber(e.pts) or 0)
	elseif e.op == "won" then
		setPts(tonumber(e.pts) or 0)
		endBattle()
		showCard(e)
		pcall(function()
			Sfx.win()
		end)
	elseif e.op == "lost" then
		endBattle()
		showCard(e)
		sfx("lose")
	elseif e.op == "cancel" then
		battle = nil
		calm(false)
		closeHud()
		toast(WHY_CANCEL[e.why] or "Battle off")
		if e.why == "false" then
			sfx("error")
		end
	elseif e.op == "no" then
		toast(WHY_NO[e.why] or "Not now")
		sfx("error")
	end
end

-- Whether a drift battle's on (the AFTER DARK card stays away).
function Battle.active(): boolean
	return battle ~= nil
end

-- The remote's other news (a rank's prize: client/Popups/AfterDark listens through this).
Battle.onRank = nil :: ((n: number) -> ())?

function Battle.start()
	task.spawn(function()
		local remotes = ReplicatedStorage:WaitForChild("Cartopia")
		local rem = remotes:WaitForChild("AfterDark", 60) :: RemoteEvent?
		if not rem then
			return
		end
		remote = rem
		rem.OnClientEvent:Connect(function(e: any)
			if type(e) == "table" and e.op == "rank" then
				if Battle.onRank then
					pcall(Battle.onRank, tonumber(e.n) or 0)
				end
				return
			end
			local ok, err = pcall(onEvent, e)
			if not ok then
				warn("AfterDark battle:", err)
			end
		end)
	end)
	workspace:GetAttributeChangedSignal("AfterDarkBoard"):Connect(function()
		if scene and scene.board then
			pcall(drawBoard, scene.board)
		end
	end)

	local look = 0
	RunService.RenderStepped:Connect(function(dt: number)
		local now = workspace:GetServerTimeNow()
		local bt = battle
		local character = player.Character
		local car = character and character:FindFirstChild("Car") :: Model?
		-- The result card steps out of the way while another pop-up is up (Level Up from a win's
		-- XP: the two overlapped; play-test 2026-12-24) and comes back after.
		if card and card.Parent then
			card.Visible = card.Parent:FindFirstChild("Popup") == nil
		end
		-- The words over the box hide while you're at it or battling (they'd sit over your car
		-- and your head title: play-test 2026-12-24).
		if scene then
			local bb = scene.bb
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local sp = AD.byId[scene.spot]
			if bb and sp and sp.box then
				local near = root ~= nil and (Vector2.new(root.Position.X, root.Position.Z) - Vector2.new(sp.box.x, sp.box.z)).Magnitude < 24
				bb.Enabled = not near and bt == nil
			end
		end
		if bt then
			local t = now - bt.goAt
			if hud then
				if t < 0 then
					hud.big.Text = tostring(math.ceil(-t))
				elseif t < 1 then
					hud.big.Text = "GO!"
				else
					hud.big.Text = ""
				end
				hud.clock.Text = `⏱ {math.max(0, math.ceil(AD.BATTLE - math.max(0, t)))}`
			end
			-- The tandem: the Night Owl on your line, TAIL seconds behind (from GO; till then and
			-- for its first moments it eases out of where it waited).
			local sc = scene
			if sc and sc.car and car and not bt.ended then
				table.insert(bt.trail, { now, car:GetPivot() })
				while #bt.trail > 2 and bt.trail[2][1] < now - TAIL do
					table.remove(bt.trail, 1)
				end
				if t > 0 and #bt.trail > 0 and bt.trail[1][1] <= now - TAIL + 0.05 then
					local target = bt.trail[1][2] :: CFrame
					local cur = sc.car:GetPivot()
					local k = math.clamp(t / 2, 0, 1)
					sc.car:PivotTo(cur:Lerp(target, 0.15 + 0.85 * k))
				end
			end
			if bt.ended and now - bt.ended > 3 then
				battle = nil
				-- (Back to where it waits.)
				if scene and scene.car then
					local open, spot = (require(script.Parent.AfterDark) :: any).state()
					if open then
						scene.car:PivotTo(waitCf(spot))
					end
				end
			end
			return
		end
		look -= dt
		if look > 0 then
			return
		end
		look = 0.5
		local ok, err = pcall(function()
			local open, spot = (require(script.Parent.AfterDark) :: any).state()
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local near = open and root ~= nil and (root.Position.X - spot.box.x) ^ 2 + (root.Position.Z - spot.box.z) ^ 2 < NEAR * NEAR
			if not near then
				clearScene()
				return
			end
			if not scene or scene.spot ~= spot.id then
				buildScene(spot)
			end
			local wins = player:GetAttribute("AfterDarkWins")
			setOwl(spot, math.clamp((if type(wins) == "number" then wins else 0) + 1, 1, #AD.OWLS))
			-- (Out of the road while a rival race is on: it sets off through where they wait.)
			if scene and scene.car then
				local racing = (require(script.Parent.AfterDarkRace) :: any).active()
				scene.car.Parent = if racing then nil else scene.model
			end
		end)
		if not ok then
			warn("AfterDark box:", err)
		end
	end)
end

-- (tools/emulate puts things where a preview wants them.)
Battle._card = showCard
Battle._hud = function(owlIx: number, pts: number, left: number)
	openHud(owlIx)
	setPts(pts)
	if hud then
		hud.clock.Text = `⏱ {left}`
	end
end
Battle._signFace = function(gui: Instance)
	return signFace(gui)
end
Battle._scene = function(spot: any, owlIx: number)
	buildScene(spot)
	setOwl(spot, owlIx)
	return scene and scene.model
end

return Battle
