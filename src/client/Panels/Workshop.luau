--!strict
-- The Sparkplug Customs builder (Kegan approved the plan 2026-12-25; rules and prices in
-- shared/Workshop, the sale in server/Workshop). Opened from a lift's BUILD prompt
-- (client/Popups/Workshop). A full-screen stage: the car big in the middle, turning slowly (drag
-- to spin it), the ten steps across the top (on a phone: the step's name between arrows, and
-- a dot each), the step's choices along the bottom (each with its picture and its price, or OWNED,
-- or the level it unlocks at), and the car's PI, power, grip and weight with the price and BUILD
-- on the right. The TWO-TONE step has the second colour's paints over its choices, and the NAME step
-- the name box and the paints.
--
-- arg: { lift = number?, uid = string? }: uid, the car you're sat in (a build of yours opens on it).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Ui = require(script.Parent.Parent.Ui)
local Icons = require(script.Parent.Parent.Icons) :: any
local Sfx = require(script.Parent.Parent.Sounds.Sfx) :: any

local Shared = ReplicatedStorage:WaitForChild("Shared")
local W = require(Shared:WaitForChild("Workshop")) :: any
local NameWait = require(Shared:WaitForChild("NameWait")) :: any
local CustomCars = require(Shared:WaitForChild("CustomCars")) :: any
local Sparkplug = require(Shared:WaitForChild("Sparkplug")) :: any
local Builder = require(Shared:WaitForChild("Models"):WaitForChild("Builder")) :: any

local Panel = {}
Panel.id = "workshop"
Panel._view = nil :: any -- (the emulator's previews: a view to show instead of asking)
Panel._step = nil :: number? -- (and the step to open on)


local NAVY = Color3.fromHex("#1b2550")
local NAVY_DEEP = Color3.fromHex("#0e1534")
local CARD = Color3.fromHex("#26336b")
local CARD_EDGE = Color3.fromHex("#0b1230")
local GOLD = Color3.fromHex("#ffd23f")
local GREEN = Color3.fromHex("#5ee86a")
local MUTED = Color3.fromHex("#9fb0e0")

-- The server's reasons, in a few words (coins and gems: the server opens the "need more" card).
local WHY: { [string]: string? } = {
	far = "Drive onto a lift at Sparkplug Customs",
	level = "Level up to fit that part",
	slots = "Every build slot is full",
	name = "Give your car a name first",
	filter = "That name isn't allowed",
	build = "Those parts don't fit together",
	none = "That car isn't yours",
	busy = "Try again in a moment",
	["slow down"] = "Try again in a moment",
	spoiler = "Take the spoiler off in the garage first",
	hood = "Take the hood mod off in the garage first",
}

-- Where the camera looks from for each step (the car's front faces +z in its drawing).
local FRONT_YAW = math.rad(62)
local REAR_YAW = math.rad(62 + 180)
local SIDE_YAW = math.rad(90)
local STEP_YAW: { [string]: number } = { BACK = REAR_YAW, ROOF = SIDE_YAW }
local function yawOf(step: number): number
	return STEP_YAW[W.STEPS[step]] or FRONT_YAW
end

-- ---- Talking to the server ---------------------------------------------------------------------

local remote: RemoteFunction? = nil
local function ask(op: string, a: any?, b: any?): any
	if not remote then
		local folder = ReplicatedStorage:FindFirstChild("Cartopia")
		remote = folder and folder:FindFirstChild(W.REMOTE) :: RemoteFunction?
	end
	if not remote then
		return { ok = false, why = "busy" }
	end
	local ok, res = pcall(function()
		return (remote :: RemoteFunction):InvokeServer(op, a, b)
	end)
	return if ok and type(res) == "table" then res else { ok = false, why = "busy" }
end

-- Each base car's front and back pieces, asked for once (their meshes load on the server).
local asked: { [string]: boolean } = {}
local function meshes(base: string)
	if asked[base] then
		return
	end
	asked[base] = true
	task.spawn(function()
		pcall(function()
			(require(script.Parent.Parent.Remote) :: any).meshesFor(base)
		end)
	end)
end

-- ---- Pictures ----------------------------------------------------------------------------------

local function copy(b: any): any
	return table.clone(b)
end

-- A build's drawing in a picture frame, its camera looking from `yaw`, `zoom` times its size
-- away, aimed `aim` of the way from its middle to its nose (+z), from `rise` up. Returns the model and camera.
local function picture(vp: ViewportFrame, b: any, yaw: number, zoom: number, aim: number?, rise: number?): (Model?, Camera?)
	meshes(W.base(b))
	local name = CustomCars.preview(b)
	local m = name and Builder.build(name, Color3.fromHex(b.color or W.COLORS[1]))
	if not m then
		return nil, nil
	end
	m.Parent = vp
	local cf, ext = m:GetBoundingBox()
	local centre = cf.Position + Vector3.new(0, -ext.Y * 0.08, ext.Z * 0.5 * (aim or 0))
	local cam = Instance.new("Camera")
	cam.FieldOfView = 30
	local dist = ext.Magnitude * zoom
	local dir = Vector3.new(math.sin(yaw), rise or 0.42, math.cos(yaw)).Unit
	cam.CFrame = CFrame.lookAt(centre + dir * dist, centre)
	cam.Parent = vp
	vp.CurrentCamera = cam
	return m, cam
end

local function viewport(props: { [string]: any }): ViewportFrame
	local vp = Instance.new("ViewportFrame")
	vp.BackgroundTransparency = 1
	vp.Ambient = Color3.fromRGB(150, 158, 190)
	vp.LightColor = Color3.fromRGB(255, 250, 240)
	vp.LightDirection = Vector3.new(-0.6, -1, -0.8)
	for k, v in props do
		(vp :: any)[k] = v
	end
	return vp
end

-- A weight: a purple plate marked KG, drawn (no icon for it in the sheet).
local function weightIcon(parent: Instance, size: number): Frame
	local f = Ui.new("Frame", { Name = "Weight", BackgroundColor3 = Color3.fromHex("#b07cff"), Size = UDim2.fromOffset(size, size), ZIndex = 25, Parent = parent }, { Ui.corner(size * 0.28), Ui.stroke(2, Color3.fromHex("#2a1757")) })
	Ui.text({ Name = "Kg", Text = "KG", TextSize = math.floor(size * 0.4), Stroke = 1.5, StrokeColor = Color3.fromHex("#2a1757"), Size = UDim2.fromScale(1, 1), ZIndex = 26, Parent = f })
	return f
end

-- ---- The menu ----------------------------------------------------------------------------------

function Panel.open(ctx: any, arg: any): Instance
	local gui = ctx.gui :: Instance
	local scale = gui:FindFirstChildOfClass("UIScale")
	local s = if scale then scale.Scale else 1
	local abs = (gui :: any).AbsoluteSize :: Vector2
	local SW, SH = abs.X / s, abs.Y / s
	local phone = s < 0.8 or SW < 1000

	local overlay = Ui.new("TextButton", { Name = "Panel", Text = "", AutoButtonColor = false, ZIndex = 20, Size = UDim2.fromScale(1, 1), BackgroundColor3 = NAVY_DEEP, BackgroundTransparency = 0, BorderSizePixel = 0, Parent = gui })
	overlay:SetAttribute("NoMotion", true)
	-- The stage fills the screen (the HUD hides under it: client/Hud sheetBox).
	local stageBg = Ui.new("Frame", { Name = "Stage", Size = UDim2.fromScale(1, 1), BackgroundColor3 = NAVY, BorderSizePixel = 0, ZIndex = 20, Parent = overlay })
	stageBg:SetAttribute("SinkTaps", true)
	Ui.new("UIGradient", { Color = ColorSequence.new(Color3.fromHex("#2b3a7a"), Color3.fromHex("#0f1638")), Rotation = 90, Parent = stageBg })
	-- A soft pool of light on the floor under the car.
	Ui.new("Frame", { Name = "Pool", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.6, 0), Size = UDim2.new(0.86, 0, 0.5, 0), BackgroundColor3 = Color3.fromHex("#3446a0"), BackgroundTransparency = 0.55, ZIndex = 20, Parent = stageBg }, { Ui.round() })

	local alive = true
	local conns: { RBXScriptConnection } = {}
	local function close()
		ctx.close()
	end
	overlay.Destroying:Connect(function()
		alive = false
		for _, c in conns do
			c:Disconnect()
		end
	end)

	-- ── State ──
	local view: any = nil -- the server's: { shelf, slots, built, cars, level }
	local b: any = W.starter()
	local editing: string? = nil -- the uid of the build being refitted (nil: a new car)
	local saved: any = nil -- that build as it is now (to tell what changed)
	local step = 1
	local busy = false

	local function level(): number
		return (view and view.level) or 1
	end
	-- What's on the shelf, with (on a refit) the parts already on the car.
	local function shelfNow(): { [string]: boolean }
		local out = table.clone((view and view.shelf) or {})
		if editing and saved then
			for _, k in W.parts(saved) do
				out[k] = true
			end
		end
		return out
	end
	local function owned(key: string): boolean
		return W.free(key) or shelfNow()[key] == true
	end
	local function cost(): number
		local c = W.cost(b, shelfNow())
		if editing and saved and W.cleanName(b.name) ~= saved.name then
			c += W.RENAME
		end
		return c
	end

	-- ── The car, big ──
	local stage = viewport({ Name = "Car", Size = UDim2.new(1, 0, 1, if phone then -150 else -170), Position = UDim2.fromOffset(0, if phone then 40 else 60), ZIndex = 21, Active = true, Parent = overlay })
	local turn = yawOf(1)
	local handled = 0
	local carCam: Camera? = nil
	local centre = Vector3.zero
	local dist = 10
	local function placeCam()
		if carCam then
			local dir = Vector3.new(math.sin(turn), 0.36, math.cos(turn)).Unit
			carCam.CFrame = CFrame.lookAt(centre + dir * dist, centre)
		end
	end
	local function drawCar()
		for _, c in stage:GetChildren() do
			c:Destroy()
		end
		local m, cam = picture(stage, b, turn, 2.1)
		if m and cam then
			local cf, ext = m:GetBoundingBox()
			centre = cf.Position + Vector3.new(0, -ext.Y * 0.12, 0)
			dist = ext.Magnitude * (if phone then 2.0 else 2.15)
			carCam = cam
			-- The floor: a dark disc with a light rim, so the car stands on something.
			local floor = cf.Position.Y - ext.Y / 2
			for _, d: any in { { 1.5, -0.06, "#3a4ba8" }, { 1.34, 0, "#24317a" } } :: { any } do
				local p = Instance.new("Part")
				p.Shape = Enum.PartType.Cylinder
				p.Anchored = true
				p.Material = Enum.Material.SmoothPlastic
				p.Color = Color3.fromHex(d[3])
				local size = math.max(ext.X, ext.Z) * d[1]
				p.Size = Vector3.new(0.4, size, size)
				p.CFrame = CFrame.new(cf.Position.X, floor + d[2] - 0.2, cf.Position.Z) * CFrame.Angles(0, 0, math.pi / 2)
				p.Parent = stage
			end
			placeCam()
		end
	end
	table.insert(conns, RunService.RenderStepped:Connect(function(dt: number)
		if os.clock() - handled > 3 then
			turn += math.min(dt, 0.1) * 0.25
		end
		placeCam()
	end))
	-- Drag to spin.
	local dragging: InputObject? = nil
	local lastX = 0
	table.insert(conns, stage.InputBegan:Connect(function(input: InputObject)
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
			dragging = input
			lastX = input.Position.X
			handled = os.clock()
		end
	end))
	table.insert(conns, UserInputService.InputChanged:Connect(function(input: InputObject)
		if not dragging then
			return
		end
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseMovement or (t == Enum.UserInputType.Touch and input == dragging) then
			turn -= (input.Position.X - lastX) * 0.012
			lastX = input.Position.X
			handled = os.clock()
		end
	end))
	table.insert(conns, UserInputService.InputEnded:Connect(function(input: InputObject)
		if input == dragging or input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = nil
		end
	end))

	-- ── The top: steps, title, close ──
	local top = Ui.new("Frame", { Name = "Top", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, if phone then 96 else 118), ZIndex = 22, Parent = overlay })
	Ui.closeButton({ Name = "Close", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 12), Size = UDim2.fromOffset(46, 46), ZIndex = 23, Parent = top }, close)
	-- The title: the body's name big in gold, the car's number small beside it.
	local titleRow = Ui.new("Frame", { Name = "TitleRow", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, if phone then 80 else 66), Size = UDim2.fromOffset(520, 38), ZIndex = 23, Parent = top }, {
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Bottom, Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local title = Ui.text({ Name = "Title", Text = "", TextSize = if phone then 28 else 34, TextColor3 = GOLD, Stroke = 2.5, StrokeColor = Ui.LINE, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 38), LayoutOrder = 1, ZIndex = 23, Parent = titleRow })
	local numberText = Ui.text({ Name = "Number", Text = "", TextSize = if phone then 18 else 20, Stroke = 2, StrokeColor = Ui.LINE, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 30), LayoutOrder = 2, ZIndex = 23, Parent = titleRow })
	-- Laptop: a tab a step, the longest word's wider (all ten clear the builds on the left and Close).
	local TAB, WIDE, TAB_GAP = 85, 100, 6
	local function tabW(name: string): number
		return if #name > 6 then WIDE else TAB
	end
	local tabsW = -TAB_GAP
	for _, name in W.STEPS do
		tabsW += tabW(name) + TAB_GAP
	end
	local tabs = Ui.new("Frame", { Name = "Steps", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 14), Size = UDim2.fromOffset(if phone then 360 else tabsW, 44), ZIndex = 23, Parent = top })
	local render: () -> () = function() end
	local function goStep(n: number)
		step = math.clamp(n, 1, #W.STEPS)
		turn = yawOf(step)
		handled = 0
		render()
	end
	local stepLabel: TextLabel? = nil
	local dots: { Frame } = {}
	local tabFaces: { TextButton } = {}
	-- (Phone: the arrows hide at the first and last steps.)
	local prevArrow: GuiObject? = nil
	local nextArrow: GuiObject? = nil
	if phone then
		prevArrow = Ui.button({ Name = "Prev", Position = UDim2.fromOffset(0, -2), Size = UDim2.fromOffset(58, 50), ZIndex = 23, Parent = tabs }, "garage", function()
			goStep(step - 1)
		end, { text = "<", textSize = 34, textStroke = 2.5, textStrokeColor = Ui.LINE })
		nextArrow = Ui.button({ Name = "Next", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, -2), Size = UDim2.fromOffset(58, 50), ZIndex = 23, Parent = tabs }, "garage", function()
			goStep(step + 1)
		end, { text = ">", textSize = 34, textStroke = 2.5, textStrokeColor = Ui.LINE })
		stepLabel = Ui.text({ Name = "Step", Text = "", TextSize = 38, TextColor3 = GOLD, Stroke = 3, StrokeColor = Ui.LINE, Position = UDim2.fromOffset(64, 0), Size = UDim2.new(1, -128, 1, 0), ZIndex = 23, Parent = tabs })
		local row = Ui.new("Frame", { Name = "Dots", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, 8), Size = UDim2.fromOffset(#W.STEPS * 18, 12), ZIndex = 23, Parent = tabs }, {
			Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
		})
		for i = 1, #W.STEPS do
			table.insert(dots, Ui.new("Frame", { Name = `Dot{i}`, LayoutOrder = i, Size = UDim2.fromOffset(10, 10), BackgroundColor3 = MUTED, ZIndex = 23, Parent = row }, { Ui.round(), Ui.stroke(1.5, Ui.LINE) }))
		end
	else
		local tabX = 0
		for i, name in W.STEPS do
			local _, face = Ui.button({ Name = name, Position = UDim2.fromOffset(tabX, 0), Size = UDim2.fromOffset(tabW(name), 40), ZIndex = 23, Parent = tabs }, "garage", function()
				goStep(i)
			end, { text = name, textSize = 17, textStroke = 2, textStrokeColor = Ui.LINE, radius = 12 }, nil)
			table.insert(tabFaces, face)
			tabX += tabW(name) + TAB_GAP
		end
	end

	-- ── The right: the car's numbers, price and BUILD ──
	local cardW, cardH = if phone then 236 else 260, if phone then 262 else 292
	local card = Ui.new("Frame", { Name = "Numbers", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -18, 1, -18), Size = UDim2.fromOffset(cardW, cardH), BackgroundColor3 = CARD, ZIndex = 22, Parent = overlay }, { Ui.corner(18), Ui.stroke(3, CARD_EDGE) })
	local piRow = Ui.new("Frame", { Name = "PI", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 10), Size = UDim2.new(1, 0, 0, 44), ZIndex = 23, Parent = card })
	local piBadge = Ui.new("Frame", { Name = "Badge", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(0.5, -4, 0.5, 0), Size = UDim2.fromOffset(46, 34), BackgroundColor3 = Color3.fromHex("#ff8a1a"), ZIndex = 23, Parent = piRow }, { Ui.corner(9), Ui.stroke(2.5, Ui.LINE) })
	Ui.text({ Text = "PI", TextSize = 22, Stroke = 2, StrokeColor = Ui.LINE, Size = UDim2.fromScale(1, 1), ZIndex = 24, Parent = piBadge })
	local piText = Ui.text({ Name = "Value", Text = "", TextSize = 38, Stroke = 3, StrokeColor = Ui.LINE, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.new(0.5, 6, 0, 0), Size = UDim2.new(0.5, -6, 1, 0), ZIndex = 23, Parent = piRow })
	local bars: { Frame } = {}
	local BAR_COLORS = { "#ff8a1a", "#36b4ff", "#b07cff" }
	for i = 1, 3 do
		local y = (if phone then 58 else 62) + (i - 1) * (if phone then 28 else 34)
		local holder = Ui.new("Frame", { Name = `Bar{i}`, BackgroundTransparency = 1, Position = UDim2.fromOffset(16, y), Size = UDim2.new(1, -32, 0, 26), ZIndex = 23, Parent = card })
		if i == 1 then
			Icons.picture("bolt", holder, 24).ZIndex = 24
		elseif i == 2 then
			Icons.picture("tires", holder, 24).ZIndex = 24
		else
			weightIcon(holder, 24).Position = UDim2.fromOffset(0, 1)
		end
		local track = Ui.new("Frame", { Name = "Track", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 36, 0.5, 0), Size = UDim2.new(1, -36, 0, 12), BackgroundColor3 = NAVY_DEEP, ZIndex = 23, Parent = holder }, { Ui.round() })
		table.insert(bars, Ui.new("Frame", { Name = "Fill", Size = UDim2.fromScale(0.5, 1), BackgroundColor3 = Color3.fromHex(BAR_COLORS[i]), ZIndex = 24, Parent = track }, { Ui.round() }))
	end
	local priceRow = Ui.new("Frame", { Name = "Price", BackgroundTransparency = 1, Position = UDim2.new(0, 0, 1, if phone then -110 else -122), Size = UDim2.new(1, 0, 0, 36), ZIndex = 23, Parent = card })
	local priceLine = Ui.new("Frame", { Name = "Line", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(200, 36), ZIndex = 23, Parent = priceRow }, {
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local coin = Icons.picture("coin", priceLine, 28)
	coin.LayoutOrder = 1
	coin.ZIndex = 24
	local priceText = Ui.text({ Name = "Amount", Text = "", TextSize = 28, Stroke = 2.5, StrokeColor = Ui.LINE, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 36), LayoutOrder = 2, ZIndex = 24, Parent = priceLine })
	local buildShadow, buildFace = Ui.button({ Name = "Build", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16), Size = UDim2.new(1, -32, 0, if phone then 56 else 62), ZIndex = 23, Parent = card }, "green", nil, { text = "BUILD", textSize = if phone then 28 else 32, textStroke = 2.5, textStrokeColor = Color3.fromHex("#0f3a14") })
	local buildLabel = buildFace:FindFirstChild("Label") :: TextLabel
	local _ = buildShadow

	-- ── The left top: your builds (NEW, each car, a slot to open) ──
	local builds = Ui.new("Frame", { Name = "Builds", BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 12), Size = UDim2.fromOffset(if phone then 118 else 150, 220), ZIndex = 23, Parent = overlay }, {
		Ui.new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
	})

	-- ── The bottom: the step's choices ──
	-- Tiles sized so the row ends on half a tile at its right edge (more to scroll to), never a sliver.
	local GAP = 10
	local rowW = SW - cardW - 46
	local baseW, tileH = if phone then 126 else 148, if phone then 132 else 150
	local fit = math.floor((rowW - 4 - baseW / 2) / (baseW + GAP)) + 1
	local tileW = math.floor((rowW - 4 - fit * GAP) / (fit + 0.5))
	local shelf = Ui.new("ScrollingFrame", {
		Name = "Choices",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 10, 1, -14),
		Size = UDim2.new(0, rowW + 4, 0, tileH + 8),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 0,
		ScrollingDirection = Enum.ScrollingDirection.X,
		AutomaticCanvasSize = Enum.AutomaticSize.X,
		CanvasSize = UDim2.new(),
		ElasticBehavior = Enum.ElasticBehavior.Never,
		ZIndex = 22,
		Parent = overlay,
	}, {
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, GAP), VerticalAlignment = Enum.VerticalAlignment.Bottom, SortOrder = Enum.SortOrder.LayoutOrder }),
		Ui.new("UIPadding", { PaddingBottom = UDim.new(0, 4), PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 2) }),
	})
	local nameBox: TextBox? = nil
	local second: Frame? = nil
	local scrolledTo: number? = nil -- the step the row was last scrolled for
	local rowAt = Vector2.zero

	local function say(text: string)
		if ctx.toast then
			ctx.toast(text)
		end
	end

	-- Whether the car being refitted wears a garage mod of a kind (W.spoilered, W.hooded).
	local function fitted(kind: (any) -> boolean): boolean
		for _, c in (view and view.cars) or {} do
			if c.uid == editing and kind(c.mods) then
				return true
			end
		end
		return false
	end

	-- The choices for the step: { key, label, picked, apply(build), pic(tile) }.
	local function choices(): { any }
		local out: { any } = {}
		local body = W.body(b.body)
		local name = W.STEPS[step]
		if name == "BODY" then
			for _, p in W.BODIES do
				local t = copy(b)
				t.body = p.id
				if not table.find(p.fronts, t.front) then
					t.front = "stock"
				end
				-- (Its own hood goes with it, unless another was picked.)
				if W.hoodKey(b.body, W.hoodOf(b)) == "hood:own" then
					t.hood = p.hood
				end
				table.insert(out, { key = `body:{p.id}`, label = string.upper(p.name), picked = b.body == p.id, build = t, yaw = FRONT_YAW, zoom = 1.25 })
			end
		elseif name == "FRONT" then
			for _, id in body.fronts do
				local t = copy(b)
				t.front = id
				table.insert(out, { key = `front:{id}`, label = string.upper(W.FRONTS[id].name), picked = b.front == id, build = t, yaw = math.rad(30), zoom = 0.72, aim = 0.55 })
			end
		elseif name == "HOOD" then
			-- (A hood mod fitted in the garage covers these.)
			local mod = fitted(W.hooded)
			for _, p in W.HOODS do
				local t = copy(b)
				t.hood = p.id
				local on = W.hoodOf(b) == p.id
				table.insert(out, { key = W.hoodKey(b.body, p.id), label = string.upper(p.name), picked = on, build = t, yaw = math.rad(32), zoom = 0.8, aim = 0.4, rise = 0.75, blocked = if mod and not on then "hood" else nil })
			end
		elseif name == "TWO-TONE" then
			for _, p in W.TONES do
				local t = copy(b)
				t.tone = p.id
				table.insert(out, { key = `tone:{p.id}`, label = string.upper(p.name), picked = W.toneOf(b) == p.id, build = t, yaw = FRONT_YAW, zoom = 1.15, rise = 0.6 })
			end
		elseif name == "BACK" then
			-- (A spoiler fitted in the garage stands in for these: only the Clean back goes with it.)
			local spoiler = fitted(W.spoilered)
			for _, p in W.BACKS do
				local t = copy(b)
				t.back = p.id
				table.insert(out, { key = `back:{p.id}`, label = string.upper(p.name), picked = b.back == p.id, build = t, yaw = math.rad(180 + 30), zoom = 0.78, aim = -0.5, blocked = if spoiler and p.id ~= "clean" then "spoiler" else nil })
			end
		elseif name == "ROOF" then
			for _, r in body.roofs do
				local t = copy(b)
				t.roof = r
				table.insert(out, { key = `roof:{b.body}:{r}`, label = string.upper(W.ROOFS[b.body][r]), picked = b.roof == r, build = t, yaw = math.rad(90), zoom = 1.05 })
			end
		elseif name == "ENGINE" then
			for _, p in W.ENGINES do
				table.insert(out, { key = `engine:{p.id}`, label = string.upper(p.name), picked = b.engine == p.id, field = "engine", value = p.id, icon = "bolt", stat = p.power })
			end
		elseif name == "TIRES" then
			for _, p in W.TYRES do
				table.insert(out, { key = `tyres:{p.id}`, label = string.upper(p.name), picked = b.tyres == p.id, field = "tyres", value = p.id, icon = "tires", stat = p.grip })
			end
		elseif name == "PANELS" then
			for _, p in W.PANELS do
				table.insert(out, { key = `panels:{p.id}`, label = string.upper(p.name), picked = b.panels == p.id, field = "panels", value = p.id, icon = "weight", stat = -p.weight })
			end
		end
		return out
	end

	-- One choice's tile: its picture, its name, and its price, OWNED or its level.
	local function tile(c: any, order: number)
		local price, lv = W.part(c.key)
		local have = owned(c.key)
		local locked = (lv or 1) > level() or c.blocked ~= nil
		local edge = if c.picked then GREEN else CARD_EDGE
		local t = Ui.new("TextButton", { Name = c.key, Text = "", AutoButtonColor = false, LayoutOrder = order, Size = UDim2.fromOffset(tileW, tileH), BackgroundColor3 = CARD, ZIndex = 23, Parent = shelf }, { Ui.corner(14), Ui.stroke(if c.picked then 4 else 3, edge) })
		local foot = 34
		if c.build then
			local vp = viewport({ Name = "Pic", Position = UDim2.fromOffset(4, 4), Size = UDim2.new(1, -8, 1, -foot - 26), ZIndex = 24, Parent = t })
			picture(vp, c.build, c.yaw, c.zoom, c.aim, c.rise)
		else
			local holder = Ui.new("Frame", { Name = "Pic", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 8), Size = UDim2.new(1, 0, 0, 34), ZIndex = 24, Parent = t })
			local icon: GuiObject = if c.icon == "weight" then weightIcon(holder, 32) else Icons.picture(c.icon, holder, 34)
			icon.AnchorPoint = Vector2.new(0.5, 0)
			icon.Position = UDim2.new(0.5, 0, 0, 0)
			icon.ZIndex = 25
			local words = if c.stat == 0 then "STOCK" elseif c.stat > 0 then (if c.icon == "bolt" then tostring(c.stat) else `+{c.stat}`) else tostring(c.stat)
			Ui.text({ Name = "Stat", Text = words, TextSize = 22, Stroke = 2, StrokeColor = Ui.LINE, Position = UDim2.fromOffset(0, 45), Size = UDim2.new(1, 0, 0, 24), ZIndex = 25, Parent = t })
		end
		Ui.text({ Name = "Name", Text = c.label, TextSize = Ui.fitSize(c.label, 18, tileW - 14, 12), Stroke = 2, StrokeColor = Ui.LINE, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -foot - 2), Size = UDim2.new(1, -10, 0, 22), ZIndex = 25, Parent = t })
		-- The foot: the price, OWNED or FREE, or the level it unlocks at.
		local footBar = Ui.new("Frame", { Name = "Foot", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, foot), BackgroundColor3 = if locked then Color3.fromHex("#141b3d") else Color3.fromHex("#1d2858"), ZIndex = 24, Parent = t }, { Ui.corner(12) })
		local row = Ui.new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 25, Parent = footBar }, {
			Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }),
		})
		if c.blocked then
			Ui.text({ Text = if c.blocked == "hood" then "HOOD MOD ON" else "SPOILER ON", TextSize = 17, TextColor3 = GOLD, Stroke = 2, StrokeColor = Ui.LINE, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, foot), ZIndex = 26, Parent = row })
		elseif locked then
			local lock = Icons.picture("lock", row, 20)
			lock.LayoutOrder = 1
			lock.ZIndex = 26
			Ui.text({ Text = `LVL {lv}`, TextSize = 20, TextColor3 = GOLD, Stroke = 2, StrokeColor = Ui.LINE, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, foot), LayoutOrder = 2, ZIndex = 26, Parent = row })
		elseif (price or 0) == 0 then
			Ui.text({ Text = "FREE", TextSize = 20, Stroke = 2, StrokeColor = Ui.LINE, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, foot), ZIndex = 26, Parent = row })
		elseif have then
			Ui.text({ Text = "OWNED", TextSize = 20, TextColor3 = GREEN, Stroke = 2, StrokeColor = Ui.LINE, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, foot), ZIndex = 26, Parent = row })
		else
			local cn = Icons.picture("coin", row, 20)
			cn.LayoutOrder = 1
			cn.ZIndex = 26
			Ui.text({ Text = Ui.commas(price :: number), TextSize = 20, Stroke = 2, StrokeColor = Ui.LINE, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, foot), LayoutOrder = 2, ZIndex = 26, Parent = row })
		end
		if c.picked then
			local tick = Ui.new("Frame", { Name = "Picked", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -6, 0, 6), Size = UDim2.fromOffset(26, 26), BackgroundColor3 = Color3.fromHex("#2fae35"), ZIndex = 26, Parent = t }, { Ui.round(), Ui.stroke(2, Ui.WHITE) })
			local ck = Icons.picture("check", tick, 18)
			ck.AnchorPoint = Vector2.new(0.5, 0.5)
			ck.Position = UDim2.fromScale(0.5, 0.5)
			ck.ZIndex = 27
		end
		Ui.onTap(t, function()
			if c.blocked then
				say(WHY[c.blocked] :: string)
				return
			elseif locked then
				say(`Unlocks at level {lv}`)
				return
			end
			if c.build then
				b = c.build
			else
				b[c.field] = c.value
			end
			pcall(Sfx.play, "click")
			render()
		end)
	end

	-- A row of the paints, setting b[field] ("color", or "color2" for the second colour).
	local function paints(parent: Instance, at: UDim2, boxW: number, field: string): Frame
		local gap = if phone then 6 else 8
		local row = Ui.new("Frame", { Name = "Paints", BackgroundTransparency = 1, Position = at, Size = UDim2.fromOffset(boxW, 52), ZIndex = 23, Parent = parent }, {
			Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, gap), VerticalAlignment = Enum.VerticalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }),
		})
		local dot = math.min(44, math.floor((boxW - 8 * gap) / #W.COLORS))
		for i, hex in W.COLORS do
			local on = (b[field] or (if field == "color2" then W.COLOR2 else W.COLORS[1])) == hex
			local sw = Ui.new("TextButton", { Name = `Paint{i}`, Text = "", AutoButtonColor = false, LayoutOrder = i, Size = UDim2.fromOffset(dot, dot), BackgroundColor3 = Color3.fromHex(hex), ZIndex = 24, Parent = row }, { Ui.round(), Ui.stroke(if on then 4 else 2.5, if on then GREEN else Ui.LINE) })
			Ui.onTap(sw, function()
				b[field] = hex
				pcall(Sfx.play, "click")
				render()
			end)
		end
		return row
	end

	-- The NAME step: the name box and the paints.
	local function nameStep()
		local boxW = math.min(SW - cardW - 60, 420)
		local wrap = Ui.new("Frame", { Name = "NameStep", BackgroundTransparency = 1, Size = UDim2.fromOffset(boxW + 8, tileH), LayoutOrder = 1, ZIndex = 23, Parent = shelf })
		local holder = Ui.new("Frame", { Name = "Box", Position = UDim2.fromOffset(2, 4), Size = UDim2.fromOffset(boxW, 54), BackgroundColor3 = Ui.WHITE, ZIndex = 23, Parent = wrap }, { Ui.corner(14), Ui.stroke(3, CARD_EDGE) })
		local box = Instance.new("TextBox")
		box.Name = "Name"
		box.BackgroundTransparency = 1
		box.Position = UDim2.fromOffset(14, 0)
		box.Size = UDim2.new(1, -28, 1, 0)
		box.FontFace = Ui.HEAVY
		box.TextSize = 26
		box.TextColor3 = Ui.INK
		box.PlaceholderText = "Name your car"
		box.PlaceholderColor3 = Color3.fromHex("#8a97b5")
		box.Text = b.name or ""
		box.ClearTextOnFocus = false
		box.TextXAlignment = Enum.TextXAlignment.Left
		box.ZIndex = 24
		box.Parent = holder
		nameBox = box
		box:GetPropertyChangedSignal("Text"):Connect(function()
			if #box.Text > W.NAME_LEN then
				box.Text = string.sub(box.Text, 1, W.NAME_LEN)
			end
			b.name = box.Text
			-- (Just the price: a rename on a refit costs.)
			local c = cost()
			priceText.Text = if c > 0 then Ui.commas(c) else "FREE"
			coin.Visible = c > 0
		end)
		paints(wrap, UDim2.fromOffset(2, 68), boxW, "color")
	end

	-- The left top: your builds.
	local function drawBuilds()
		for _, c in builds:GetChildren() do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
		if not view then
			return
		end
		local mine = view.cars or {}
		if #mine == 0 then
			return
		end
		local function chip(order: number, words: string, on: boolean, colors: string, fn: () -> ()): GuiObject
			local _, face = Ui.button({ Name = `Build{order}`, LayoutOrder = order, Size = UDim2.new(1, 0, 0, 40), ZIndex = 23, Parent = builds }, if on then "tab" else colors, fn, { text = words, textSize = Ui.fitSize(words, 18, (if phone then 118 else 150) - 16, 12), textStroke = 2, textStrokeColor = Ui.LINE, radius = 12 })
			return face
		end
		for i, c in mine do
			chip(i, W.number(c.build.serial), editing == c.uid, "navy", function()
				editing = c.uid
				saved = copy(c.build)
				b = copy(c.build)
				render()
			end)
		end
		if #mine < view.slots then
			chip(10, "NEW CAR", editing == nil, "green", function()
				editing = nil
				saved = nil
				b = W.starter()
				render()
			end)
		else
			local price = W.nextSlot(view.slots)
			if price then
				-- "+ SLOT", then the drawn coin (or gem) and the price.
				local amount = if price.coins then Ui.compact(price.coins) else tostring(price.gems)
				local face = chip(11, "", false, "navy", function()
					if busy then
						return
					end
					busy = true
					local res = ask("slot")
					busy = false
					if not alive then
						return
					end
					if res.ok then
						view.slots = res.data
						editing = nil
						saved = nil
						b = W.starter()
						render()
					elseif res.why and WHY[res.why] then
						say(WHY[res.why] :: string)
					end
				end)
				local row = Ui.new("Frame", { Name = "Words", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -8, 1, 0), ZIndex = 25, Parent = face }, {
					Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder }),
				})
				local small = if phone then 15 else 17
				Ui.text({ Name = "Slot", Text = "+ SLOT", TextSize = small, Stroke = 2, StrokeColor = Ui.LINE, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 30), LayoutOrder = 1, ZIndex = 25, Parent = row })
				local icon = Icons.picture(if price.coins then "coin" else "bucks", row, small + 3)
				icon.LayoutOrder = 2
				icon.ZIndex = 26
				Ui.text({ Name = "Amount", Text = amount, TextSize = small, Stroke = 2, StrokeColor = Ui.LINE, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 30), LayoutOrder = 3, ZIndex = 25, Parent = row })
			end
		end
	end

	render = function()
		if not alive then
			return
		end
		-- The steps.
		local name = W.STEPS[step]
		if prevArrow and nextArrow then
			prevArrow.Visible = step > 1
			nextArrow.Visible = step < #W.STEPS
		end
		if stepLabel then
			stepLabel.Text = name
			for i, d in dots do
				d.BackgroundColor3 = if i == step then GOLD elseif i < step then GREEN else MUTED
				d.Size = if i == step then UDim2.fromOffset(12, 12) else UDim2.fromOffset(10, 10)
			end
		end
		for i, face in tabFaces do
			local colors = Ui.COLORS[if i == step then "tab" elseif i < step then "green" else "garage"]
			local g = face:FindFirstChildOfClass("UIGradient")
			if g then
				g.Color = Ui.seq(colors[1], colors[2])
			end
		end
		-- The title: the body and the car's number.
		local body = W.body(b.body)
		title.Text = string.upper(body and body.name or "")
		numberText.Text = if editing and saved then string.upper(W.number(saved.serial)) else ""
		numberText.Visible = numberText.Text ~= ""
		-- The car.
		drawCar()
		-- The numbers.
		local power, grip, weight = W.stats(b)
		piText.Text = tostring(W.pi(b))
		bars[1].Size = UDim2.fromScale(math.clamp(power / 100, 0.04, 1), 1)
		bars[2].Size = UDim2.fromScale(math.clamp(grip / 100, 0.04, 1), 1)
		bars[3].Size = UDim2.fromScale(math.clamp(weight / 100, 0.04, 1), 1)
		local c = cost()
		priceText.Text = if c > 0 then Ui.commas(c) else "FREE"
		coin.Visible = c > 0
		local lockKey, lockLv = W.reach(b, level())
		local same = editing ~= nil and saved ~= nil and W.cost(b, { }) == W.cost(saved, {}) and b.body == saved.body and b.roof == saved.roof and b.front == saved.front and b.back == saved.back and b.engine == saved.engine and b.tyres == saved.tyres and b.panels == saved.panels and (b.name == saved.name) and (b.color == saved.color) and W.hoodOf(b) == W.hoodOf(saved) and W.toneOf(b) == W.toneOf(saved) and (W.toneOf(b) == "none" or b.color2 == saved.color2)
		if lockKey then
			buildLabel.Text = `LVL {lockLv}`
		elseif same then
			buildLabel.Text = "DONE"
		else
			buildLabel.Text = if editing then "REFIT" else "BUILD"
		end
		-- The choices.
		local list = choices()
		local kept = shelf.CanvasPosition.X
		for _, ch in shelf:GetChildren() do
			if ch:IsA("GuiObject") then
				ch:Destroy()
			end
		end
		nameBox = nil
		if second then
			second:Destroy()
			second = nil
		end
		-- (The second colour's paints, over the choices, once there's something to paint with it.)
		if name == "TWO-TONE" and W.toneOf(b) ~= "none" then
			second = paints(overlay, UDim2.new(0, 16, 1, -14 - tileH - 8 - 58), math.min(rowW, 440), "color2")
		end
		if name == "NAME" then
			nameStep()
		else
			for i, ch in list do
				tile(ch, i)
			end
		end
		-- (A new step opens on its picked tile; a tap on the same step leaves the row where it was.)
		if scrolledTo ~= step then
			scrolledTo = step
			local at = 0
			for i, ch in list do
				if ch.picked then
					at = math.max(0, (i - 1) * (tileW + GAP) - (rowW - tileW) / 2)
				end
			end
			rowAt = Vector2.new(at, 0)
		else
			rowAt = Vector2.new(kept, 0)
		end
		shelf.CanvasPosition = rowAt
		-- (Again once the new tiles are laid out: the row can't scroll past an empty one.)
		task.delay(0.03, function()
			if alive and scrolledTo == step then
				shelf.CanvasPosition = rowAt
			end
		end)
		drawBuilds()
	end

	-- BUILD: a new car, or the refit.
	Ui.onTap(buildFace, function()
		if busy or not view then
			return
		end
		local lockKey, lockLv = W.reach(b, level())
		if lockKey then
			say(`Unlocks at level {lockLv}`)
			return
		end
		if not W.cleanName(b.name) then
			say(WHY.name :: string)
			goStep(#W.STEPS)
			return
		end
		if buildLabel.Text == "DONE" then
			close()
			return
		end
		busy = true
		buildLabel.Text = "..."
		local res = ask("build", b, editing)
		busy = false
		if not alive then
			return
		end
		if not res.ok then
			local why = if res.why then WHY[res.why] or NameWait.words(res.why) else nil
			if why then
				say(why)
			end
			render()
			return
		end
		pcall(Sfx.play, "unlock")
		pcall(function()
			(require(script.Parent.Parent.Juice) :: any).celebrate(2)
		end)
		local uid = res.data.uid
		local wasEditing = editing
		close()
		-- A new car stands on the lift it was built on, nose to the bay door, with you in it (the car
		-- you were in goes back to your town); a refit comes back on the car you're sat in by itself.
		if not wasEditing then
			local lift = Sparkplug.lifts()[if type(arg) == "table" and type(arg.lift) == "number" then arg.lift else 2]
			local at = if lift then CFrame.new(lift[1], Sparkplug.TOP, lift[2]) * CFrame.Angles(0, math.pi, 0) else nil
			task.delay(0.4, function()
				pcall(function()
					(require(script.Parent.Parent.GetIn) :: any).spawn(uid, nil, at)
				end)
			end)
		end
	end)

	-- The server's view, then the first picture.
	title.Text = "SPARKPLUG CUSTOMS"
	task.spawn(function()
		local res = if Panel._view then { ok = true, data = Panel._view } else ask("view")
		if not alive then
			return
		end
		if not res.ok then
			say(WHY[res.why or "busy"] or "Try again in a moment")
			close()
			return
		end
		view = res.data
		-- The car you're sat in, if it's a build of yours; else a new build if there's a slot;
		-- else your first build.
		local mine = view.cars or {}
		local pick: any = nil
		for _, c in mine do
			if type(arg) == "table" and arg.uid ~= nil and c.uid == arg.uid then
				pick = c
			end
		end
		if not pick and #mine >= view.slots then
			pick = mine[1]
		end
		if pick then
			editing = pick.uid
			saved = copy(pick.build)
			b = copy(pick.build)
		end
		if Panel._step then
			step = Panel._step
			turn = yawOf(step)
		end
		render()
	end)
	local _ = SH
	return overlay
end

return Panel
