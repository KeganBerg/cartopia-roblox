--!strict
-- The CARS page, as the web game's CarsPage (ui/Menus.tsx, garage-env.css): one full-screen menu
-- standing in the Cartopia Motors showroom, with My Cars, For Sale, Collection, Call Cards and
-- Crates tabs on a dark strip. The car list floats on the left, the picked car turns on the
-- turntable in the middle with its PI, and its details sit on the right: upgrades for your own
-- cars (My Cars), colours and Buy for the dealership (For Sale).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

local Game = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game")
local store = require(Game.store) :: any
local data = require(Game.data) :: any
local Licence = require(ReplicatedStorage.Shared:WaitForChild("Licence")) :: any
local raceCar = require(Game.raceCar) :: any
local Remote = require(script.Parent.Remote)
local Ui = require(script.Parent.Ui)
local Icons = require(script.Parent.Icons)
local Kit = require(script.Parent.GarageKit)
local Thumb = require(script.Parent.Thumb)
local TapTip = require(script.Parent.TapTip)
local Confirm = require(script.Parent.Confirm)
local Collection = require(script.Parent.Collection)
local CrateDepot = require(script.Parent.Crates)
local CallCards = require(script.Parent.CallCards)
local PaintShop = require(script.Parent.PaintShop)
local HatShop = require(script.Parent.HatShop)
local ModShop = require(script.Parent.ModShop)
local CustomShop = require(script.Parent.CustomShop)
local TrimShop = require(script.Parent.TrimShop)
local SkinShop = require(script.Parent.SkinShop)
local Dyno = require(script.Parent.Dyno)
local MirrorFloor = require(script.Parent.MirrorFloor)
local Paint = require(ReplicatedStorage.Shared.Models.Paint)
local GetIn = require(script.Parent.GetIn) :: any
local Trade = require(script.Parent.Panels.Trade) :: any
local RaceUnlocks = require(ReplicatedStorage.Shared:WaitForChild("RaceUnlocks")) :: any
local CrewPaint = require(ReplicatedStorage.Shared:WaitForChild("CrewPaint")) :: any

local Cars = {}

-- The last selectedCar the garage opened on (see selected in the garage below).
local seenPick: string? = nil

local LINE = Ui.LINE
local GLASS = Color3.fromHex("#f2f6fb")
local NO_UPGRADES = { engine = 0, turbo = 0, tires = 0, weight = 0 }

-- One small icon per business, as ui/buildingIcons.ts, for a car's favourite jobs.
local BUILDING_ICONS: { [string]: string } = {
	academy = "🚦", arcade = "🕹️", bodyshop = "🎨", bowling = "🎳", burger = "🍔", carwash = "🧽", cinema = "🎬", club = "🕺",
	coffee = "☕", diner = "🥞", donut = "🍩", firehouse = "🚒", glasstower = "🏙️", helipad = "🚁", highschool = "🏫", hospital = "🏥",
	hq = "🏢", icecream = "🍦", junkyard = "🧲", lube = "🛢️", market = "🛒", motel = "🛏️", offices = "💼", parkade = "🅿️",
	parts = "⚙️", pizza = "🍕", police = "🚓", school = "🎒", stadium = "🏟️", tacos = "🌮", tires = "🛞", tuner = "🔧", university = "🎓",
	muffler = "💨", brakes = "🛑", wraps = "🎞️", dynolab = "📈", engines = "🔩", racefab = "🏎️",
	laundry = "🧺", vet = "🐾", postoffice = "📮", library = "📚", busdepot = "🚌", cityhall = "🏛️",
	grandhotel = "🛎️", aquarium = "🐠", planetarium = "🪐", symphony = "🎻", spacecenter = "🚀",
	minigolf = "⛳", pool = "🏊", funfair = "🎡", waterpark = "🌊", haunted = "👻",
}
local BODY_LABEL: { [string]: string } = { dogvan = "Dog van", ev = "EV", suv = "SUV", icecream = "Ice cream", parcel = "Parcel van", monster = "Monster truck" }
local function bodyLabel(b: string): string
	return BODY_LABEL[b] or (b:sub(1, 1):upper() .. b:sub(2))
end

-- Reopens on the tab, car and filters it was left on, as the web does.
local lastTab = "garage"
local lastSale: string? = nil
-- The Rivals tab's picked chapter (its boss's car).
local lastRival: number? = nil
local garageView = { kind = "all", sort = "pi" }
-- The stacks of same-model cars opened in the list (by model), kept while the game runs.
local openStacks: { [string]: boolean } = {}
-- (Previews set the list back to All / Top PI.)
Cars.view = garageView
local saleView = { kind = "all", sort = "level" }
local CAR_SORTS = { { id = "pi", label = "Top PI" }, { id = "pi-low", label = "Low PI" }, { id = "name", label = "A–Z" }, { id = "new", label = "Newest" } }
local SALE_SORTS = { { id = "level", label = "Level" }, { id = "cheap", label = "Price ↑" }, { id = "dear", label = "Price ↓" }, { id = "pi", label = "Top PI" }, { id = "name", label = "A–Z" } }

-- What stands on the wall's left (the list and the PI badge) and right (the details card); the
-- sign sits midway between them.
local WALL_L, WALL_R = 346, 413
local SIGN_X = (WALL_L - WALL_R) / 2

-- The showroom behind the menus: brick wall, the Cartopia Motors sign, the floor and turntable.
local function room(parent: Instance): Frame
	local r = Ui.new("Frame", { Name = "Room", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromHex("#0f141d"), BorderSizePixel = 0, ZIndex = 0, Parent = parent })
	-- The showroom wall (garage-env.css): brick down to a dark baseboard, the sign in the middle
	-- with race numbers either side.
	Ui.new("Frame", { Size = UDim2.new(1, 0, 0, 240), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, Parent = r }, { Ui.gradient("#8c4f3e", "#6e3a2d") })
	-- Mortar lines, so the wall reads as brick.
	for i = 1, 10 do
		Ui.new("Frame", { Position = UDim2.fromOffset(0, i * 22), Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = Color3.fromHex("#5a2f25"), BackgroundTransparency = 0.35, BorderSizePixel = 0, Parent = r })
	end
	Ui.new("Frame", { Position = UDim2.fromOffset(0, 240), Size = UDim2.new(1, 0, 0, 50), BackgroundColor3 = Color3.fromHex("#2a2f38"), BorderSizePixel = 0, Parent = r })
	Ui.new("Frame", { Position = UDim2.fromOffset(0, 290), Size = UDim2.new(1, 0, 1, -290), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, Parent = r }, { Ui.gradient("#7b8494", "#4b5260") })
	local sign = Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, SIGN_X, 0, 124), Size = UDim2.fromOffset(336, 86), BackgroundColor3 = Color3.fromHex("#151b2c"), BorderSizePixel = 0, ZIndex = 2, Parent = r }, {
		Ui.corner(4),
		Ui.stroke(4, Color3.fromHex("#e8743b")),
	})
	local signText = Ui.text({ Text = "CARTOPIA MOTORS", TextSize = 32, TextColor3 = Color3.fromHex("#ffcf5a"), Size = UDim2.fromScale(1, 1), Parent = sign })
	local function number(x: number, n: string, bg: string, fg: string): Frame
		local card = Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, x, 0, 152), Size = UDim2.fromOffset(60, 86), BackgroundColor3 = Color3.fromHex("#f4f4f4"), BorderSizePixel = 0, Parent = r }, { Ui.corner(3) })
		Ui.new("Frame", { Position = UDim2.fromOffset(4, 4), Size = UDim2.new(1, -8, 1, -22), BackgroundColor3 = Color3.fromHex(bg), BorderSizePixel = 0, Parent = card }, {
			Ui.text({ Text = n, TextSize = 44, TextColor3 = Color3.fromHex(fg), Size = UDim2.fromScale(1, 1) }),
		})
		-- The chequered strip along the bottom.
		for i = 0, 5 do
			Ui.new("Frame", { Position = UDim2.new(0, 4 + i * 9, 1, -16), Size = UDim2.fromOffset(9, 6), BackgroundColor3 = Color3.fromHex(if i % 2 == 0 then "#1b1b1b" else "#f4f4f4"), BorderSizePixel = 0, Parent = card })
			Ui.new("Frame", { Position = UDim2.new(0, 4 + i * 9, 1, -10), Size = UDim2.fromOffset(9, 6), BackgroundColor3 = Color3.fromHex(if i % 2 == 0 then "#f4f4f4" else "#1b1b1b"), BorderSizePixel = 0, Parent = card })
		end
		return card
	end
	local seven = number(SIGN_X - 206, "7", "#d32f2f", "#ffffff")
	local one = number(SIGN_X + 208, "1", "#1e4fbf", "#ffd84a")
	-- The wall between the PI badge and the details card is narrower on a phone: with no room for
	-- the race numbers they step aside, and past that the sign shrinks to fit.
	local function fitWall()
		local px = r.AbsoluteSize.X
		if px <= 1 then
			local cam = workspace.CurrentCamera
			px = if cam then cam.ViewportSize.X else 0
		end
		if px <= 1 then
			return
		end
		local free = px / Ui.scaleOf(r) - WALL_L - WALL_R
		local both = free >= 336 + 2 * 68 + 16
		seven.Visible = both
		one.Visible = both
		local w = math.clamp(math.floor(free - 24), 160, 336)
		sign.Size = UDim2.fromOffset(w, 86)
		Ui.setTextSize(signText, Ui.fitSize("CARTOPIA MOTORS", 32, w - 40, 12))
	end
	fitWall()
	r:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitWall)
	-- The turntable: a pale disc with a darker rim, seen from above at an angle.
	Ui.new("Frame", { Name = "Turntable", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 560), Size = UDim2.fromOffset(980, 340), BackgroundColor3 = Color3.fromHex("#c9d3e0"), BackgroundTransparency = 0.35, BorderSizePixel = 0, Parent = r }, { Ui.round() })
	Ui.new("Frame", { Name = "Turntable", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 552), Size = UDim2.fromOffset(820, 280), BackgroundColor3 = Color3.fromHex("#8d97a8"), BorderSizePixel = 0, Parent = r }, { Ui.round(), Ui.stroke(3, Color3.fromHex("#dfe7f1"), 0.3) })
	return r
end

-- A floating glass card (the list and the details), as .garage-list / .garage-detail.
local function glass(parent: Instance, name: string, props: { [string]: any }): Frame
	local shadow = Ui.new("Frame", { Name = name, BackgroundColor3 = Ui.BLACK, BackgroundTransparency = 0.75, BorderSizePixel = 0, ZIndex = 2, Parent = parent }, { Ui.corner(16) })
	for k, v in props do
		(shadow :: any)[k] = v
	end
	local g = Ui.new("Frame", { Name = "Glass", Position = UDim2.fromOffset(0, -4), Size = UDim2.fromScale(1, 1), BackgroundColor3 = GLASS, BackgroundTransparency = 0.08, ZIndex = 2, Parent = shadow }, { Ui.corner(16) })
	return g
end

-- A chip like the web's .skill-tag / .loves-tag / .body-chip.
local function tag(parent: Instance, order: number, text: string, bg: string, fg: string, edge: string?): Frame
	local f = Kit.chip(parent, { { text = text } }, bg, fg, { LayoutOrder = order }, 15)
	if edge then
		Ui.stroke(1.5, Color3.fromHex(edge)).Parent = f
	end
	return f
end

local function traits(parent: Instance, def: any, y: number, body: boolean): Frame
	local row = Ui.new("Frame", { Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, 28), BackgroundTransparency = 1, ZIndex = 3, Parent = parent }, {
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	if body then
		tag(row, 1, bodyLabel(def.body), "#eceff1", "#37474f")
	end
	if def.skill then
		local sk = data.SKILLS[def.skill]
		if sk then
			-- Tapped, the skill and the loves tags explain themselves (client/TapTip).
			TapTip.skill(tag(row, 2, `{sk.icon} {sk.name}`, "#ede7f6", "#4527a0"), def.skill)
		end
	end
	if def.likes and #def.likes > 0 then
		-- A heart and how many jobs it loves (a row of tiny emoji read as a jumble, and some
		-- phones can't draw them all); a tap names them.
		local n = #def.likes
		TapTip.loves(Kit.chip(row, { { kind = "heart", text = if n == 1 then "1 job" else `{n} jobs` } }, "#fde4ef", "#ad1457", { LayoutOrder = 3 }, 15), def.likes, BUILDING_ICONS)
	end
	return row
end

-- The list's two filter boxes (the web's selects): a tap steps to the next choice.
local function picker(parent: Instance, icon: string, x: number, label: string, onTap: () -> ()): TextLabel
	local b = Ui.new("TextButton", { Text = "", AutoButtonColor = false, Position = UDim2.new(x, if x > 0 then 3 else 0, 0, 0), Size = UDim2.new(0.5, -3, 0, 34), BackgroundColor3 = Ui.WHITE, ZIndex = 3, Parent = parent }, {
		Ui.corner(10),
		Ui.stroke(1.5, Ui.EDGE),
	})
	Icons.draw(icon, b, 14, Ui.BLUE, Ui.WHITE, UDim2.new(0, 10, 0.5, 0), Vector2.new(0, 0.5)).ZIndex = 3
	local t = Ui.text({ Text = label, TextSize = Ui.fitSize(label, 13, 66, 9), TextColor3 = LINE, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(28, 0), Size = UDim2.new(1, -52, 1, 0), ZIndex = 3, Parent = b })
	-- (Drawn, not "▾": Roblox's font shows that as a dot.)
	local down = Icons.draw("back", b, 12, Color3.fromHex("#607d8b"), Ui.WHITE, UDim2.new(1, -14, 0.5, 0), Vector2.new(0.5, 0.5))
	down.Rotation = -90
	down.ZIndex = 3
	b.Activated:Connect(onTap)
	return t
end

-- One row in the car list: picture, name, and a line under it.
-- count: how many copies the row stands for (2+: a gold "x2" badge on the picture); open: its
-- copies are listed under it.
local function listItem(parent: Instance, order: number, model: string, color: string, name: string, sub: { Kit.Item }, right: string?, selected: boolean, dim: boolean, onTap: () -> (), owned: boolean?, count: number?, open: boolean?)
	local h = 62
	local b = Ui.new("TextButton", {
		Text = "",
		AutoButtonColor = false,
		LayoutOrder = order,
		Size = UDim2.new(1, -4, 0, h),
		BackgroundColor3 = if selected then Color3.fromHex("#eaf3ff") else Ui.WHITE,
		ZIndex = 3,
		Parent = parent,
	}, { Ui.corner(12), Ui.stroke(2, if selected then Color3.fromHex("#2f7ff0") else Ui.EDGE) })
	local box = Ui.new("Frame", { Position = UDim2.fromOffset(6, 5), Size = UDim2.fromOffset(60, 52), BackgroundColor3 = Color3.fromHex("#e9f1fb"), ZIndex = 3, Parent = b }, { Ui.corner(10) })
	local pic = Thumb.new("Cars", model, UDim2.fromScale(1, 1), Color3.fromHex(color))
	pic.ZIndex = 3
	if dim then
		pic.ImageTransparency = 0.45
	end
	pic.Parent = box
	if count and count > 1 then
		local badge = Ui.new("Frame", { Name = "Count", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, 6, 1, 3), Size = UDim2.fromOffset(if count > 9 then 38 else 32, 22), BackgroundColor3 = Ui.WHITE, ZIndex = 4, Parent = box }, {
			Ui.round(),
			Ui.gradient("#ffd84d", "#ffad14"),
			Ui.new("UIStroke", { Thickness = 2, Color = Color3.fromHex("#8a4b00") }),
		})
		Ui.text({ Text = `x{count}`, TextSize = 16, Stroke = 1.5, Size = UDim2.fromScale(1, 1), ZIndex = 4, Parent = badge })
	end
	if open then
		b.BackgroundColor3 = Color3.fromHex("#f2f7ff")
	end
	local ink = if dim then Color3.fromHex("#78849a") else LINE
	local hasSub = #sub > 0
	local nameW = -80 - (if right then 52 elseif owned then 26 else 0)
	-- (A name too long for one line shrinks until its two lines fit the space, up to 16px: at 16
	-- two lines spilled over the row's top edge.)
	local nameLabel = Ui.text({ Text = name, Body = true, Weight = "heavy", TextSize = 16, TextScaled = true, TextColor3 = ink, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true, TextYAlignment = if hasSub then Enum.TextYAlignment.Bottom else Enum.TextYAlignment.Center, Position = UDim2.fromOffset(74, 3), Size = UDim2.new(1, nameW, 0, if hasSub then 32 else h - 8), ZIndex = 3, Parent = b })
	Ui.new("UITextSizeConstraint", { MaxTextSize = 16, MinTextSize = 11, Parent = nameLabel })
	if hasSub then
		Kit.line(b, sub, 14, { color = if dim then Color3.fromHex("#5f6f86") else LINE, align = "left" }, { Position = UDim2.fromOffset(74, 36), Size = UDim2.new(1, -80, 0, 20) })
	end
	if right then
		-- The car's PI, as the stage's blue badge.
		local pi = Ui.new("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(44, 30), ZIndex = 3, Parent = b }, { Ui.corner(8), Ui.gradient("#3d8bff", "#1e5fd0"), Ui.new("UIStroke", { Thickness = 1.5, Color = Color3.fromHex("#123d8a") }) })
		Ui.text({ Text = right, TextSize = 17, Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = pi })
	elseif owned then
		Kit.icon("check", b, 22, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 6) })
	end
	b.Activated:Connect(onTap)
	return b
end

-- One copy in an opened stack, under its row: its own picture (paint), its upgrade levels and mods,
-- what it's doing (race car, on show, at work, in a trade) and its PI.
local function copyItem(parent: Instance, order: number, r: any, selected: boolean, doing: { Kit.Item }, onTap: () -> ())
	local holder = Ui.new("Frame", { Name = "Copy", LayoutOrder = order, Size = UDim2.new(1, -4, 0, 50), BackgroundTransparency = 1, ZIndex = 3, Parent = parent })
	-- The stack's rail down the left, so the copies read as part of the row above.
	Ui.new("Frame", { Position = UDim2.fromOffset(9, -6), Size = UDim2.new(0, 4, 1, 6), BackgroundColor3 = Color3.fromHex("#bcd3f2"), BorderSizePixel = 0, ZIndex = 3, Parent = holder }, { Ui.round() })
	local b = Ui.new("TextButton", {
		Text = "",
		AutoButtonColor = false,
		Position = UDim2.fromOffset(20, 0),
		Size = UDim2.new(1, -20, 1, 0),
		BackgroundColor3 = if selected then Color3.fromHex("#eaf3ff") else Ui.WHITE,
		ZIndex = 3,
		Parent = holder,
	}, { Ui.corner(11), Ui.stroke(2, if selected then Color3.fromHex("#2f7ff0") else Ui.EDGE) })
	local box = Ui.new("Frame", { Position = UDim2.fromOffset(5, 4), Size = UDim2.fromOffset(50, 42), BackgroundColor3 = Color3.fromHex("#e9f1fb"), ZIndex = 3, Parent = b }, { Ui.corner(9) })
	local pic = Thumb.new("Cars", r.c.model, UDim2.fromScale(1, 1), Color3.fromHex(r.c.color))
	pic.ZIndex = 3
	pic.Parent = box
	local levels = 0
	for _, v in r.c.upgrades or {} do
		levels += v
	end
	local items: { Kit.Item } = { { kind = "tune", text = tostring(levels) } }
	if #(r.c.mods or {}) > 0 then
		table.insert(items, { kind = "mods", text = tostring(#r.c.mods) })
	end
	for _, it in doing do
		table.insert(items, it)
	end
	Kit.line(b, items, 14, { color = LINE, align = "left" }, { Position = UDim2.fromOffset(62, 0), Size = UDim2.new(1, -116, 1, 0) })
	local pi = Ui.new("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(44, 30), ZIndex = 3, Parent = b }, { Ui.corner(8), Ui.gradient("#3d8bff", "#1e5fd0"), Ui.new("UIStroke", { Thickness = 1.5, Color = Color3.fromHex("#123d8a") }) })
	Ui.text({ Text = tostring(r.pi), TextSize = 17, Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = pi })
	b.Activated:Connect(onTap)
end

-- A white garage button with its words in red (selling).
local function redWords(face: Instance)
	local label = face:FindFirstChild("Line")
	if label then
		for _, t in label:GetChildren() do
			if t:IsA("TextLabel") then
				t.TextColor3 = Color3.fromHex("#c62828")
			end
		end
	end
end

-- tab: the tab to open on, or { car = uid, paint = colour } for the garage's Paint tab with that
-- colour tried on the car (after winning it from a paint rival), or { car = uid, tab = "mods" |
-- "tune" | "custom" } for that car on one of the garage's tabs (a Tuner Trial's missing part).
function Cars.open(ctx: any, tab: any): Instance
	local s0 = store.useGame.getState()
	local paintPick = if type(tab) == "table" then tab else nil
	local current: string = if paintPick then "garage" else tab or lastTab
	CallCards.reset()
	CrateDepot.reset()
	local overlay = Ui.new("TextButton", { Name = "Panel", Text = "", AutoButtonColor = false, ZIndex = 20, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = ctx.gui })
	-- The whole page: it doesn't press or grow like a button (it grew past the screen's edges).
	overlay:SetAttribute("NoMotion", true)
	local page = Ui.new("Frame", { Name = "Cars", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromHex("#0f141d"), BorderSizePixel = 0, Parent = overlay })
	local showroom = room(page)
	-- The title bar, as every menu's, square-cornered across the top of the screen.
	local head = Ui.new("Frame", { Name = "Head", Size = UDim2.new(1, 0, 0, 61), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, ZIndex = 5, Parent = page }, {
		Ui.gradient(Ui.COLORS.head[1], Ui.COLORS.head[2]),
	})
	Ui.new("Frame", { Size = UDim2.new(1, 0, 0, 3), Position = UDim2.new(0, 0, 1, -3), BorderSizePixel = 0, BackgroundColor3 = LINE, ZIndex = 6, Parent = head })
	Ui.new("Frame", { BorderSizePixel = 0, BackgroundColor3 = Ui.WHITE, BackgroundTransparency = 0.65, Position = UDim2.fromOffset(0, 0), Size = UDim2.new(1, 0, 0, 3), ZIndex = 6, Parent = head })
	local title = Ui.text({ Name = "Title", Text = "Cars", TextSize = 32, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(18, 6), Size = UDim2.fromOffset(300, 47), Stroke = 3, Shadow = 4, ZIndex = 6, Parent = head })
	-- Roblox's own buttons (menu, chat) sit over the bar's left end: the title starts after them.
	local tabRow: ScrollingFrame? = nil
	local function clearTopbar()
		local barLeft, barHeight = Ui.topbarInset()
		local hudScale = (ctx.gui :: Instance):FindFirstChildOfClass("UIScale")
		local k = if hudScale then hudScale.Scale else 1
		local left = if barHeight > 0 then barLeft / k + 6 else 0
		title.Position = UDim2.fromOffset(math.max(18, left), 6)
		-- On a phone they hang past the bar onto the first tabs too: those start after them.
		if tabRow then
			local x = if barHeight / k > 66 then math.max(0, left - 14) else 0
			tabRow.Position = UDim2.fromOffset(x, 0)
			tabRow.Size = UDim2.new(1, -x, 1, 0)
		end
	end
	clearTopbar()
	local topbarChanged = GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(clearTopbar)
	overlay.Destroying:Connect(function()
		topbarChanged:Disconnect()
	end)
	Ui.closeButton({ Name = "Close", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(42, 42), ZIndex = 6, Parent = head }, ctx.close)
	local extras = Ui.new("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -66, 0.5, -1), Size = UDim2.fromOffset(240, 34), BackgroundTransparency = 1, ZIndex = 6, Parent = head }, {
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 14), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local power = Ui.new("Frame", { Size = UDim2.fromOffset(92, 34), BackgroundColor3 = Color3.fromHex("#0a1e46"), BackgroundTransparency = 0.55, LayoutOrder = 1, ZIndex = 6, Parent = extras }, {
		Ui.round(),
		Ui.stroke(2, LINE, 0.45),
	})
	-- The garage's power: a bolt and the number.
	Kit.icon("bolt", power, 24, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 8, 0.5, 0), ZIndex = 6 })
	local powerText = Ui.text({ Text = "0", TextSize = 18, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(36, 0), Size = UDim2.new(1, -40, 1, 0), ZIndex = 6, Parent = power })
	local hasJobs = false
	for _, b in s0.buildings do
		local d = data.buildingDef(b.def)
		if d.jobSeconds and d.kind ~= "obstacle" then
			hasJobs = true
		end
	end
	if #s0.cars > 0 and hasJobs then
		local auto = Ui.new("TextButton", { Name = "Auto", Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(102, 36), BackgroundColor3 = Color3.fromHex("#effbea"), LayoutOrder = 2, ZIndex = 6, Parent = extras }, {
			Ui.round(),
			Ui.stroke(2.5, Color3.fromHex("#2e7d32")),
		})
		Kit.line(auto, { { kind = "car", text = "AUTO" } }, 17, { color = LINE }, { ZIndex = 6 })
		auto.Activated:Connect(function()
			-- Auto jobs: the best car on every business, cars that love a place first.
			local ok = Remote.act("autoAssign")
			if ok then
				ctx.toast("Best car on every business")
			end
		end)
	end

	local content = Ui.new("Frame", { Name = "Content", Position = UDim2.fromOffset(0, 113), Size = UDim2.new(1, 0, 1, -113), BackgroundTransparency = 1, ZIndex = 2, Parent = page })
	-- The stage's turning and its drag/zoom handlers (dropped whenever the stage is redrawn).
	local spin: { RBXScriptConnection } = {}
	-- The dyno run on the stage now (set up with the stage below).
	local dynoOn: { car: string, before: number, overlay: Instance }? = nil
	-- The turntable car and how far round it has turned (kept while the same car is shown).
	local turnModel: string? = nil
	local turnAngle = 0.7
	-- How high the camera looks down from (radians) and how far out it sits (1 = the usual framing):
	-- a drag turns and tilts the car, the mouse wheel or a pinch zooms.
	local TILT0 = math.atan(0.5)
	local turnTilt = TILT0
	local turnZoom = 1
	-- When the player last touched the car: it only turns on its own after a little rest.
	local handled = -math.huge
	local function unspin()
		for _, c in spin do
			c:Disconnect()
		end
		table.clear(spin)
	end
	local function clear()
		unspin()
		-- (The painted turntable shows again on pages without the 3D one.)
		for _, f in showroom:GetChildren() do
			if f.Name == "Turntable" then
				(f :: Frame).Visible = true
			end
		end
		for _, c in content:GetChildren() do
			c:Destroy()
		end
	end

	-- The car on the turntable, turning slowly, framed in the space between the two cards.
	local function stage(model: string, job: Paint.Job, pi: number, owned: number?, hat: any?, mods: { string }?, panels: any?, trim: any?, skin: string?, modSkin: any?)
		local v = Thumb.car(model, UDim2.new(1, -700, 1, -40), job, hat, mods, panels, trim, skin, modSkin)
		v.Position = UDim2.fromOffset(280, 10)
		v.ZIndex = 1
		v.Parent = content
		-- Trying on a paint, hat or part redraws the stage: the same car carries on from where it
		-- had turned to instead of jumping back to the start. Only the camera moves (the car's
		-- parts never do), the cheap way for a ViewportFrame to animate on a phone.
		if turnModel ~= model then
			turnModel = model
			turnAngle = 0.7
			turnTilt = TILT0
			turnZoom = 1
		end
		do
			-- The car and its camera: there at once, or once the model library reaches this player.
			local cam: Camera? = nil
			local centre = Vector3.zero
			local dist = 0
			local function place()
				if not cam then
					local m = v:FindFirstChildOfClass("Model")
					local c = v:FindFirstChildOfClass("Camera")
					if not (m and c) then
						return
					end
					local cf, ext = m:GetBoundingBox()
					centre = cf.Position
					-- The turntable is 3D, under the car in its own picture, so it turns and zooms
					-- with it (a painted one stayed put while the car shrank off it).
					local size = math.max(ext.X, ext.Z) * 1.15
					local floor = cf.Position.Y - ext.Y / 2
					local discs: { BasePart } = {}
					local function disc(d: number, top: number, color: string)
						local p = Instance.new("Part")
						table.insert(discs, p)
						p.Shape = Enum.PartType.Cylinder
						p.Anchored = true
						p.Material = Enum.Material.SmoothPlastic
						p.Color = Color3.fromHex(color)
						p.Size = Vector3.new(0.5, d, d)
						p.CFrame = CFrame.new(cf.Position.X, top - 0.25, cf.Position.Z) * CFrame.Angles(0, 0, math.pi / 2)
						p.Parent = v
					end
					disc(size * 1.12, floor - 0.06, "#c9d3e0")
					disc(size, floor, "#8d97a8")
					-- The car mirrored in the polished turntable (client/MirrorFloor).
					MirrorFloor.add(m, floor, discs)
					for _, f in showroom:GetChildren() do
						if f.Name == "Turntable" then
							(f :: Frame).Visible = false
						end
					end
					dist = (c.CFrame.Position - centre).Magnitude * 0.92
					cam = c
				end
				local c = math.cos(turnTilt)
				local dir = Vector3.new(math.cos(turnAngle) * c, math.sin(turnTilt), math.sin(turnAngle) * c);
				(cam :: Camera).CFrame = CFrame.lookAt(centre + dir * dist * turnZoom, centre)
			end
			place()
			table.insert(spin, RunService.RenderStepped:Connect(function(dt: number)
				-- Turns slowly on its own, except while (and just after) the player handles it.
				if os.clock() - handled > 2.5 then
					-- A long hitch (a page building) moves it a short way on, never a big jump.
					turnAngle = (turnAngle + math.min(dt, 0.1) * 0.5) % (math.pi * 2)
				end
				place()
			end))
			-- Drag (mouse or one finger) to spin the car round and tilt it; the wheel or a two
			-- finger pinch zooms in and out. Active, so a drag here never turns the town camera.
			v.Active = true
			local held: { [InputObject]: Vector3 } = {}
			local function count(): number
				local n = 0
				for _ in held do
					n += 1
				end
				return n
			end
			local function zoomBy(k: number)
				turnZoom = math.clamp(turnZoom * k, 0.55, 2.4)
				handled = os.clock()
			end
			table.insert(spin, v.InputBegan:Connect(function(input: InputObject)
				local t = input.UserInputType
				if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
					held[input] = input.Position
					handled = os.clock()
				end
			end))
			table.insert(spin, v.InputChanged:Connect(function(input: InputObject)
				if input.UserInputType == Enum.UserInputType.MouseWheel then
					zoomBy(if input.Position.Z > 0 then 0.88 else 1 / 0.88)
				end
			end))
			table.insert(spin, UserInputService.InputChanged:Connect(function(input: InputObject)
				local t = input.UserInputType
				local key: InputObject? = nil
				if t == Enum.UserInputType.Touch and held[input] then
					key = input
				elseif t == Enum.UserInputType.MouseMovement then
					for i in held do
						if i.UserInputType == Enum.UserInputType.MouseButton1 then
							key = i
						end
					end
				end
				if not key then
					return
				end
				local was = held[key]
				local now = input.Position
				if count() >= 2 then
					-- Two fingers: the gap between them grows to zoom in, shrinks to zoom out.
					local other: Vector3? = nil
					for i, p in held do
						if i ~= key then
							other = p
						end
					end
					if other then
						local before = (Vector2.new(was.X, was.Y) - Vector2.new(other.X, other.Y)).Magnitude
						local after = (Vector2.new(now.X, now.Y) - Vector2.new(other.X, other.Y)).Magnitude
						if before > 8 and after > 8 then
							zoomBy(before / after)
						end
					end
				else
					local d = now - was
					turnAngle = (turnAngle + d.X * 0.012) % (math.pi * 2)
					turnTilt = math.clamp(turnTilt + d.Y * 0.008, 0.02, 1.25)
					handled = os.clock()
				end
				held[key] = now
			end))
			table.insert(spin, UserInputService.InputEnded:Connect(function(input: InputObject)
				-- (A mouse button's release may come as another object: any left release lets go.)
				for i in held do
					if i == input or (input.UserInputType == Enum.UserInputType.MouseButton1 and i.UserInputType == Enum.UserInputType.MouseButton1) then
						held[i] = nil
						handled = os.clock()
					end
				end
			end))
		end
		local badge = Ui.new("Frame", { Name = "PI", Position = UDim2.fromOffset(286, 14), Size = UDim2.fromOffset(60, 46), BackgroundColor3 = Ui.WHITE, Visible = dynoOn == nil, ZIndex = 3, Parent = content }, {
			Ui.corner(9),
			Ui.stroke(2.5, Ui.WHITE),
			Ui.gradient("#3d8bff", "#1e5fd0"),
		})
		Ui.text({ Text = tostring(pi), TextSize = 26, Position = UDim2.fromOffset(0, 3), Size = UDim2.new(1, 0, 0, 28), ZIndex = 3, Parent = badge })
		Ui.text({ Text = "PI", TextSize = 13, Position = UDim2.fromOffset(0, 29), Size = UDim2.new(1, 0, 0, 14), ZIndex = 3, Parent = badge })
		if owned and owned > 0 then
			-- Owned: a tick (and how many, past one).
			Kit.chip(content, { { kind = "check", text = if owned > 1 then `×{owned}` else nil } }, "#ffffff", "#2e7d32", { Name = "Owned", Position = UDim2.fromOffset(286, 66) }, 16)
		end
	end

	-- After an upgrade or a part goes on, the car does a dyno pull over the stage showing its old and
	-- new time and PI (Dyno, the web's DynoOverlay); the PI badge steps aside while it runs. Only a
	-- gain right after a tap on this page counts, not a save arriving from elsewhere.
	local lastPi: { car: string, pi: number }? = nil
	local tapped = -math.huge
	local dynoLayer = Ui.new("Frame", { Name = "DynoStage", Position = UDim2.fromOffset(280, 123), Size = UDim2.new(1, -700, 1, -153), BackgroundTransparency = 1, ZIndex = 3, Parent = page })
	local function stopDyno()
		if dynoOn then
			local o = dynoOn.overlay
			dynoOn = nil
			o:Destroy()
		end
		local pi = content:FindFirstChild("PI")
		if pi then
			(pi :: Frame).Visible = true
		end
	end
	local function checkDyno(c: any, pi: number)
		local was = lastPi
		lastPi = { car = c.uid, pi = pi }
		if not was or was.car ~= c.uid then
			stopDyno()
			return
		end
		if pi <= was.pi or os.clock() - tapped > 1.5 then
			return
		end
		local before = if dynoOn and dynoOn.car == c.uid then dynoOn.before else was.pi
		stopDyno()
		local run = { before = before, after = pi, model = c.model }
		local overlay
		overlay = Dyno.show(dynoLayer, run, function()
			if dynoOn and dynoOn.overlay == overlay then
				stopDyno()
			end
		end)
		dynoOn = { car = c.uid, before = before, overlay = overlay }
		local badge = content:FindFirstChild("PI")
		if badge then
			(badge :: Frame).Visible = false
		end
	end
	-- Any tap or click while the page is up (on its buttons too) counts as one.
	local tapConn = UserInputService.InputBegan:Connect(function(input: InputObject)
		local t = input.UserInputType
		if t == Enum.UserInputType.Touch or t == Enum.UserInputType.MouseButton1 then
			tapped = os.clock()
		end
	end)

	local render: () -> ()
	-- Switches the tab strip's highlight (set once the tabs are made below).
	local pickTab: (string) -> () = function() end

	-- ── My Cars ───────────────────────────────────────────────────────────────────────────────
	-- The car shown first is always the one DRIVE puts you in. A car just added (selectedCar, as
	-- after a rescue) becomes that car, once: an old selectedCar never overrides a later pick.
	if s0.selectedCar and s0.selectedCar ~= seenPick then
		seenPick = s0.selectedCar
		GetIn.choose(s0.selectedCar)
	end
	local selected: string? = GetIn.driveUid()
	local garageTab = "tune"
	-- A paint job being tried on in the Paint tab (the car's uid and the job).
	local painting: { uid: string, job: Paint.Job }? = nil
	-- A hat being tried on in the Hats tab (false: trying no hat).
	local hatting: { uid: string, hat: any }? = nil
	-- A mod part being tried on in the Mods tab.
	local modding: { uid: string, id: string }? = nil
	-- Custom paint being tried on in the Custom tab.
	local customing: { uid: string, panels: any }? = nil
	-- Trim being tried on in the Trim tab.
	local trimming: { uid: string, trim: any }? = nil
	-- A body skin being tried on in the Paint tab, and a mod skin in the Mods tab (skin false:
	-- trying none).
	local skinning: { uid: string, skin: SkinShop.Trying }? = nil
	local modSkinning: { uid: string, slot: string, skin: SkinShop.Trying }? = nil
	-- Cars whose mod meshes have been asked for (they load the first time a car needs them).
	local asked: { [string]: boolean } = {}
	if paintPick then
		for _, c in s0.cars do
			if c.uid == paintPick.car then
				selected, garageTab = c.uid, paintPick.tab or "paint"
				if paintPick.paint then
					local job = table.clone(Paint.jobOf(c))
					job.color = paintPick.paint
					painting = { uid = c.uid, job = job }
				end
			end
		end
	end
	local function garage()
		local s = store.useGame.getState()
		local rows = {}
		local kinds: { { id: string, label: string } } = { { id = "all", label = `All ({#s.cars})` } }
		local counts: { [string]: number } = {}
		for i, c in s.cars do
			local d = data.carDef(c.model)
			table.insert(rows, { c = c, d = d, i = i, pi = data.performance(d, c.upgrades, c.mods) })
			counts[d.body] = (counts[d.body] or 0) + 1
		end
		local bodies = {}
		for b, n in counts do
			if n > 1 then
				table.insert(bodies, b)
			end
		end
		table.sort(bodies)
		for _, b in bodies do
			table.insert(kinds, { id = b, label = `{bodyLabel(b)} ({counts[b]})` })
		end
		local kind = garageView.kind
		local okKind = false
		for _, k in kinds do
			if k.id == kind then
				okKind = true
			end
		end
		if not okKind then
			kind = "all"
		end
		local list = {}
		for _, r in rows do
			if kind == "all" or r.d.body == kind then
				table.insert(list, r)
			end
		end
		local sort = garageView.sort
		table.sort(list, function(a, b)
			if sort == "pi-low" then
				return if a.pi ~= b.pi then a.pi < b.pi else a.i < b.i
			elseif sort == "name" then
				return a.d.name < b.d.name
			elseif sort == "new" then
				return a.i > b.i
			end
			return if a.pi ~= b.pi then a.pi > b.pi else a.i < b.i
		end)
		local car
		for _, r in rows do
			if r.c.uid == selected then
				car = r
			end
		end
		car = car or list[1] or rows[1]
		if not car then
			local empty = glass(content, "Empty", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 40), Size = UDim2.fromOffset(420, 120) })
			Kit.line(empty, { { kind = "car", text = "No cars yet" } }, 22, { color = LINE }, { Size = UDim2.new(1, 0, 0, 60), Position = UDim2.fromOffset(0, 10) })
			Ui.text({ Text = "Buy one under For Sale", Body = true, Weight = "heavy", TextSize = 16, TextColor3 = LINE, Position = UDim2.fromOffset(0, 66), Size = UDim2.new(1, 0, 0, 30), ZIndex = 3, Parent = empty })
			return
		end
		local tryJob = if painting and painting.uid == car.c.uid and garageTab == "paint" then painting.job else nil
		local tryHat = if hatting and hatting.uid == car.c.uid and garageTab == "hats" then hatting.hat else nil
		local tryMod = if modding and modding.uid == car.c.uid and garageTab == "mods" then modding.id else nil
		local mods = ModShop.withMod(car.c.mods, tryMod)
		local tryPanels = if customing and customing.uid == car.c.uid and garageTab == "custom" then customing.panels else nil
		local panels = tryPanels or car.c.panels
		local tryTrim = if trimming and trimming.uid == car.c.uid and garageTab == "trim" then trimming.trim else nil
		local trim = tryTrim or car.c.trim
		local trySkin: SkinShop.Trying = if skinning and skinning.uid == car.c.uid and garageTab == "paint" then skinning.skin else nil
		local skin = if trySkin == nil then car.c.skin elseif trySkin == false then nil else trySkin
		local tryModSkin = if modSkinning and modSkinning.uid == car.c.uid and garageTab == "mods" then modSkinning else nil
		local modSkin = car.c.modSkin
		if tryModSkin then
			modSkin = table.clone(modSkin or {})
			modSkin[tryModSkin.slot] = tryModSkin.skin or nil
		end
		-- (A car in crew colours: new trim keeps them on, a new colour, skin or design takes them off.)
		local job = tryJob or Paint.jobOf(car.c)
		if CrewPaint.of(car.c) then
			local want = table.clone(car.c)
			want.color, want.panels, want.trim, want.skin = job.color, panels, trim, skin
			local got = (CrewPaint.after({ car.c }, { want }) or { want })[1]
			job = table.clone(job)
			job.color, panels, trim, skin = got.color, got.panels, got.trim, got.skin
		end
		checkDyno(car.c, car.pi)
		stage(car.c.model, job, car.pi, nil, if tryHat == nil then car.c.hat elseif tryHat == false then nil else tryHat, mods, panels, trim, skin, modSkin)
		-- The car's mod and custom paint meshes, the first time it shows them or opens the Mods or
		-- Custom tab: drawn again once in.
		if not asked[car.c.model] and (#mods > 0 or panels ~= nil or garageTab == "mods" or garageTab == "custom") then
			asked[car.c.model] = true
			local model = car.c.model
			task.spawn(function()
				Remote.meshesFor(model)
				task.wait(0.5)
				if page.Parent then
					render()
				end
			end)
		end

		local listCard = glass(content, "List", { Position = UDim2.fromOffset(12, 16), Size = UDim2.new(0, 260, 1, -28) })
		local filters = Ui.new("Frame", { Position = UDim2.fromOffset(8, 8), Size = UDim2.new(1, -16, 0, 34), BackgroundTransparency = 1, ZIndex = 3, Parent = listCard })
		local kindLabel = "All"
		for _, k in kinds do
			if k.id == kind then
				kindLabel = k.label
			end
		end
		local sortLabel = "Top PI"
		for _, o in CAR_SORTS do
			if o.id == sort then
				sortLabel = o.label
			end
		end
		picker(filters, "filter", 0, kindLabel, function()
			for i, k in kinds do
				if k.id == kind then
					garageView.kind = kinds[i % #kinds + 1].id
				end
			end
			render()
		end)
		picker(filters, "sort", 0.5, sortLabel, function()
			for i, o in CAR_SORTS do
				if o.id == sort then
					garageView.sort = CAR_SORTS[i % #CAR_SORTS + 1].id
				end
			end
			render()
		end)
		local scroll = Ui.scroller({ Position = UDim2.fromOffset(8, 50), Size = UDim2.new(1, -12, 1, -58), ZIndex = 3, Parent = listCard })
		Ui.new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = scroll })
		Ui.new("UIPadding", { PaddingTop = UDim.new(0, 2), PaddingLeft = UDim.new(0, 2), Parent = scroll })
		local function pick(uid: string)
			selected = uid
			-- DRIVE (and V) bring the car you picked.
			GetIn.choose(uid)
			render()
		end
		-- Same-model cars stack into one row with a count, in the list's order (its first copy is
		-- the one the sort put highest). A tap opens the stack: each copy, with its own paint,
		-- parts and mods, can still be picked, raced, sold or traded.
		local stacks: { { model: string, rows: { any } } } = {}
		local stackOf: { [string]: any } = {}
		for _, r in list do
			local st = stackOf[r.c.model]
			if not st then
				st = { model = r.c.model, rows = {} }
				stackOf[r.c.model] = st
				table.insert(stacks, st)
			end
			table.insert(st.rows, r)
		end
		-- Cars "sell duplicates" never touches: the race car, cars on show, at work, in a trade,
		-- and the one DRIVE brings.
		local busy: { [string]: Kit.Item } = {}
		for u in Trade.offered() do
			busy[u] = { kind = "lock" }
		end
		for _, b in s.buildings do
			if b.car then
				busy[b.car] = busy[b.car] or { kind = "town" }
			end
		end
		for _, u in s.showcase or {} do
			busy[u] = busy[u] or { kind = "star" }
		end
		local racingNow = Licence.raceCarOf(data, raceCar, s.cars, s.raceCar, s.level)
		if racingNow then
			busy[racingNow.uid] = { kind = "flag" }
		end
		local driveNow = GetIn.driveUid()
		-- The copies a stack can sell: all but its best (highest PI, then most work done, then
		-- the oldest) and the busy ones, only for cars the garage can sell at all.
		local function extrasOf(st: any): { any }
			local out = {}
			local d = st.rows[1].d
			if #st.rows < 2 or d.bucks or d.parked or (data.sellValue(st.model) or 0) <= 0 then
				return out
			end
			local function work(r: any): number
				local n = #(r.c.mods or {})
				for _, v in r.c.upgrades or {} do
					n += v
				end
				return n
			end
			local best = st.rows[1]
			for _, r in st.rows do
				if r.pi > best.pi or (r.pi == best.pi and (work(r) > work(best) or (work(r) == work(best) and r.i < best.i))) then
					best = r
				end
			end
			for _, r in st.rows do
				if r ~= best and not busy[r.c.uid] and r.c.uid ~= driveNow then
					table.insert(out, r)
				end
			end
			return out
		end
		-- "Sell duplicates?" with the cars going and the coins coming, always asked.
		local function sellMany(rows: { any })
			local total = 0
			for _, r in rows do
				total += data.sellValue(r.c.model)
			end
			Confirm.ask(overlay, {
				pref = "askSell",
				always = true,
				icon = "💰",
				title = if #rows == 1 then "Sell 1 duplicate?" else `Sell {#rows} duplicates?`,
				ok = "Sell",
				bodyHeight = 112,
				body = function(box: Frame)
					local strip = Ui.new("Frame", { Size = UDim2.new(1, 0, 0, 38), BackgroundTransparency = 1, ZIndex = 41, Parent = box }, {
						Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }),
					})
					local shown = if #rows > 6 then 5 else #rows
					for i = 1, shown do
						local c = rows[i].c
						local tile = Ui.new("Frame", { LayoutOrder = i, Size = UDim2.fromOffset(46, 38), BackgroundColor3 = Color3.fromHex("#e9f1fb"), ZIndex = 41, Parent = strip }, { Ui.corner(8) })
						local pic = Thumb.new("Cars", c.model, UDim2.fromScale(1, 1), Color3.fromHex(c.color))
						pic.ZIndex = 41
						pic.Parent = tile
					end
					if #rows > shown then
						local more = Ui.new("Frame", { LayoutOrder = 99, Size = UDim2.fromOffset(46, 38), BackgroundColor3 = Color3.fromHex("#e9f1fb"), ZIndex = 41, Parent = strip }, { Ui.corner(8) })
						Ui.text({ Text = `+{#rows - shown}`, TextSize = 18, TextColor3 = LINE, Size = UDim2.fromScale(1, 1), ZIndex = 41, Parent = more })
					end
					Kit.line(box, { { kind = "coin", text = Ui.commas(total) } }, 20, { color = LINE }, { Position = UDim2.fromOffset(0, 42), Size = UDim2.new(1, 0, 0, 28), ZIndex = 41 })
					Ui.text({ Text = "Your best of each stays", Body = true, Weight = "heavy", TextSize = 15, TextColor3 = LINE, Position = UDim2.fromOffset(0, 72), Size = UDim2.new(1, 0, 0, 20), ZIndex = 41, Parent = box })
				end,
				onOk = function()
					task.spawn(function()
						local sold = 0
						for _, r in rows do
							local ok = Remote.act("sellCar", r.c.uid)
							if ok then
								sold += 1
							end
							if r.c.uid == selected then
								selected = nil
							end
							-- (Gently: the server takes a burst of actions, then about 10 a second.)
							task.wait(0.15)
						end
						if sold > 0 then
							ctx.toast(if sold == 1 then "Sold 1 duplicate" else `Sold {sold} duplicates`)
						end
						if page.Parent then
							render()
						end
					end)
				end,
			})
		end
		local function sellButton(order: number, label: string, rows: { any })
			local total = 0
			for _, r in rows do
				total += data.sellValue(r.c.model)
			end
			local holder = Ui.new("Frame", { Name = "SellDupes", LayoutOrder = order, Size = UDim2.new(1, -4, 0, 46), BackgroundTransparency = 1, ZIndex = 3, Parent = scroll })
			local _, face = Kit.button({ Position = UDim2.fromOffset(20, 2), Size = UDim2.new(1, -20, 0, 40), Parent = holder }, "white", { { text = label }, { kind = "coin", text = Ui.commas(total) } }, function()
				sellMany(rows)
			end, 15)
			face.ZIndex = 3
			redWords(face)
		end
		local order = 0
		local allExtras: { any } = {}
		for _, st in stacks do
			local n = #st.rows
			local top = st.rows[1]
			order += 1
			local extras = extrasOf(st)
			for _, r in extras do
				table.insert(allExtras, r)
			end
			if n == 1 then
				listItem(scroll, order, top.c.model, top.c.color, top.d.name, {}, tostring(top.pi), top == car, false, function()
					pick(top.c.uid)
				end)
				continue
			end
			local open = openStacks[st.model] == true
			local holds = table.find(st.rows, car) ~= nil
			local model = st.model
			listItem(scroll, order, top.c.model, top.c.color, top.d.name, {}, tostring(top.pi), holds and not open, false, function()
				if open then
					openStacks[model] = nil
					render()
				else
					openStacks[model] = true
					if holds then
						render()
					else
						pick(top.c.uid)
					end
				end
			end, nil, n, open)
			if open then
				for _, r in st.rows do
					order += 1
					copyItem(scroll, order, r, r == car, if busy[r.c.uid] then { busy[r.c.uid] } else {}, function()
						pick(r.c.uid)
					end)
				end
				if #extras > 0 then
					order += 1
					sellButton(order, if #extras == 1 then "SELL EXTRA" else `SELL {#extras} EXTRAS`, extras)
				end
			end
		end
		-- Every stack's extras at once, at the end of the list.
		if #allExtras > 0 then
			sellButton(order + 1, "SELL DUPES", allExtras)
		end

		-- The details: name, traits, the racing and show-off toggles, then the tabs.
		local detail = glass(content, "Detail", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 16), Size = UDim2.new(0, 400, 1, -28) })
		local pad = Ui.new("Frame", { Position = UDim2.fromOffset(12, 12), Size = UDim2.new(1, -24, 1, -24), BackgroundTransparency = 1, ZIndex = 3, Parent = detail })
		-- (A long name is written a little smaller: the two buttons beside it leave 260 px.)
		-- A car you built shows its number after its name, smaller (Sparkplug Customs' "No. 0042").
		local build = if car.d.custom and type(car.c.build) == "table" then car.c.build else nil
		if build and type(build.serial) == "number" then
			local safe = string.gsub(car.d.name, "[&<>\"']", { ["&"] = "&amp;", ["<"] = "&lt;", [">"] = "&gt;", ['"'] = "&quot;", ["'"] = "&apos;" })
			local no = string.format("No. %04d", math.floor(build.serial))
			local size = Ui.fitSize(car.d.name, 28, 256 - Ui.textWidth(" " .. no, 18), 16)
			Ui.text({ Text = `{safe} <font size="{math.min(size, 18)}">{no}</font>`, RichText = true, TextSize = size, TextColor3 = LINE, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Size = UDim2.new(1, -116, 0, 32), ZIndex = 3, Parent = pad })
		else
			Ui.text({ Text = car.d.name, TextSize = Ui.fitSize(car.d.name, 28, 256, 16), TextColor3 = LINE, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Size = UDim2.new(1, -116, 0, 32), ZIndex = 3, Parent = pad })
		end
		traits(pad, car.d, 40, false)
		local racing = Licence.raceCarOf(data, raceCar, s.cars, s.raceCar, s.level)
		local isRace = racing ~= nil and racing.uid == car.c.uid
		local onShow = table.find(s.showcase or {}, car.c.uid) ~= nil
		-- Race with it / show it off: a flag and a star beside the name, lit up (green, gold) when
		-- on, so the tabs and their list get the room on a phone. Each says what it is under its
		-- icon, and every tap answers with a toast (an icon that did nothing read as broken).
		local function wordUnder(face: TextButton, word: string, lit: boolean)
			local line = face:FindFirstChild("Line") :: Frame?
			if line then
				line.Size = UDim2.new(1, 0, 0, 30)
			end
			Ui.text({ Name = "Word", Text = word, TextSize = 12, TextColor3 = if lit then Ui.WHITE else LINE, Stroke = if lit then 1.5 else nil, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -3), Size = UDim2.new(1, 0, 0, 14), ZIndex = 4, Parent = face })
		end
		-- A car above their level races once they reach its Showroom level (shared/Licence): a navy
		-- lock over the level instead of the flag over RACE. Driving it is never locked.
		local raceNeed = if Licence.ok(data, car.c.model, s.level) then nil else Licence.need(data, car.c.model)
		local raceProps = { Name = "Race", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -58, 0, 0), Size = UDim2.fromOffset(52, 46), Parent = pad }
		local _, raceFace = Kit.button(raceProps, if raceNeed then "navy" elseif isRace then "green" else "white", { { kind = if raceNeed then "lock" else "flag" } }, function()
			if raceNeed then
				ctx.toast(`Race the {car.d.name} from level {raceNeed}. You can drive it any time!`)
				return
			end
			if isRace then
				ctx.toast(`{car.d.name} is already your race car`)
				return
			end
			Remote.act("setRaceCar", car.c.uid)
			ctx.toast(`{car.d.name} is your race car`)
			render()
		end, 18)
		raceFace.ZIndex = 3
		wordUnder(raceFace, if raceNeed then `LV {raceNeed}` else "RACE", isRace or raceNeed ~= nil)
		TapTip.hold(raceFace, if raceNeed then `Races from level {raceNeed}` elseif isRace then "Your race car" else "Race with this car")
		local _, showFace = Kit.button({ Name = "Show", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.fromOffset(52, 46), Parent = pad }, if onShow then "gold" else "white", { { kind = "star" } }, function()
			Remote.act("toggleShowcase", car.c.uid)
			ctx.toast(if onShow then `{car.d.name} is off show` else `{car.d.name} is on show in your town`)
			render()
		end, 18)
		wordUnder(showFace, "SHOW", false)
		TapTip.hold(showFace, if onShow then "On show in your town" else "Show it off in your town")
		-- On foot out in the world: DRIVE brings this car to the road beside you and sits you in it
		-- (client/GetIn.spawn), RECALL the one you got out of. Under the turntable, big and green.
		-- SELL sits beside it (white, red words): it was the last row of the Upgrades list, out of
		-- sight under five cards on a phone (Studio phone check 2026-12-25).
		local call = GetIn.stateOf(car.c.uid)
		local hasCall = call == "spawn" or call == "recall"
		local SELL_W = 180
		if hasCall then
			local uid = car.c.uid
			local callX = if car.d.bucks then -70 else -70 - (SELL_W + 12) / 2
			local _, callFace = Kit.button({ Name = "CallCar", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, callX, 1, -22), Size = UDim2.fromOffset(230, 58), Parent = content }, "green", { { kind = "car" }, { text = if call == "recall" then "RECALL" else "DRIVE" } }, function()
				task.spawn(function()
					if GetIn.spawn(uid) then
						ctx.close()
					end
				end)
			end, 26)
			TapTip.hold(callFace, if call == "recall" then "Bring it back to you" else "Bring it to you")
		end
		if car.d.custom then
			-- A Sparkplug Customs build is never sold: SCRAP takes it apart, its parts back on your
			-- shelf at the workshop (free to fit to your next build).
			local scrapX = if hasCall then -70 + (230 + 12) / 2 else -70
			local _, scrapFace = Kit.button({ Name = "Scrap", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, scrapX, 1, -22), Size = UDim2.fromOffset(SELL_W, 58), Parent = content }, "white", { { text = "SCRAP" } }, function()
				local uid, c, d = car.c.uid, car.c, car.d
				Confirm.ask(overlay, {
					pref = "askScrap",
					always = true,
					icon = "🔧",
					title = "Scrap this car?",
					ok = "Scrap it",
					bodyHeight = 64,
					body = function(box: Frame)
						local thumb = Thumb.car(c.model, UDim2.fromOffset(84, 44), { color = c.color, finish = c.finish, stripe = c.stripe }, nil, c.mods, c.panels)
						thumb.ZIndex = 41
						thumb.Parent = box
						Ui.text({ Text = `{d.name}: its parts stay on your shelf`, Body = true, Weight = "heavy", TextSize = 15, TextWrapped = true, TextColor3 = LINE, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(94, 0), Size = UDim2.new(1, -94, 1, 0), ZIndex = 41, Parent = box })
					end,
					onOk = function()
						task.spawn(function()
							local folder = ReplicatedStorage:FindFirstChild("Cartopia")
							local rf = folder and folder:FindFirstChild("Workshop") :: RemoteFunction?
							local ok, res = pcall(function()
								return (rf :: RemoteFunction):InvokeServer("scrap", uid)
							end)
							if not (ok and type(res) == "table" and res.ok) then
								ctx.toast(if ok and type(res) == "table" and res.why == "busy" then "Keep at least one other car to scrap this one" else "Try again in a moment")
								return
							end
							selected = nil
							render()
						end)
					end,
				})
			end, 20)
			TapTip.hold(scrapFace, "Take it apart: its parts stay on your shelf")
			local label = scrapFace:FindFirstChild("Line")
			if label then
				for _, t in label:GetChildren() do
					if t:IsA("TextLabel") then
						t.TextColor3 = Color3.fromHex("#c62828")
					end
				end
			end
		elseif not car.d.bucks then
			local value = math.floor(car.d.price * 0.5)
			local sellX = if hasCall then -70 + (230 + 12) / 2 else -70
			local _, sellFace = Kit.button({ Name = "Sell", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, sellX, 1, -22), Size = UDim2.fromOffset(SELL_W, 58), Parent = content }, "white", { { text = "SELL" }, { kind = "coin", text = Ui.commas(value) } }, function()
				local uid, c, d = car.c.uid, car.c, car.d
				-- "Sell this car?" first (Confirm, Settings > Ask first > Selling a car), as the web.
				Confirm.ask(overlay, {
					pref = "askSell",
					icon = "💰",
					title = "Sell this car?",
					ok = `Sell for {Ui.commas(value)}`,
					bodyHeight = 64,
					body = function(box: Frame)
						local thumb = Thumb.car(c.model, UDim2.fromOffset(84, 44), { color = c.color, finish = c.finish, stripe = c.stripe }, nil, c.mods, c.panels)
						thumb.Position = UDim2.fromOffset(0, 0)
						thumb.ZIndex = 41
						thumb.Parent = box
						Ui.text({ Text = d.name, Body = true, Weight = "heavy", TextSize = 16, TextColor3 = LINE, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(94, 0), Size = UDim2.new(1, -94, 1, 0), ZIndex = 41, Parent = box })
					end,
					onOk = function()
						Remote.act("sellCar", uid)
						selected = nil
						render()
					end,
				})
			end, 20)
			TapTip.hold(sellFace, "Sell this car for coins")
			local label = sellFace:FindFirstChild("Line")
			if label then
				for _, t in label:GetChildren() do
					if t:IsA("TextLabel") then
						t.TextColor3 = Color3.fromHex("#c62828")
					end
				end
			end
		end

		-- The tabs: the game's own drawn icons (emoji like the wing for Mods didn't exist on every
		-- phone, so tabs showed a gap), the word under each.
		local tabs = Ui.new("Frame", { Name = "GarageTabs", Position = UDim2.fromOffset(0, 80), Size = UDim2.new(1, 0, 0, 66), BackgroundColor3 = Ui.SEG, ZIndex = 3, Parent = pad }, {
			Ui.corner(14),
			Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4) }),
			Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalFlex = Enum.UIFlexAlignment.Fill, Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }),
		})
		local GTABS = { { "tune", "Upgrades" }, { "mods", "Mods" }, { "paint", "Paint" }, { "custom", "Custom" }, { "trim", "Trim" }, { "hats", "Hats" } }
		for i, t in GTABS do
			local on = garageTab == t[1]
			local b = Ui.new("TextButton", { Name = t[1], Text = "", AutoButtonColor = false, LayoutOrder = i, Size = UDim2.fromOffset(40, 58), BackgroundColor3 = Ui.WHITE, BackgroundTransparency = if on then 0 else 1, ZIndex = 3, Parent = tabs }, { Ui.corner(11) })
			if on then
				Ui.stroke(2.5, Ui.BLUE).Parent = b
			end
			Kit.icon(t[1], b, 30, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 4) })
			-- (10px: "Upgrades" at 13 ran past its tab's edges; every tab's word is the same size,
			-- on a phone too, where Ui.crisp would grow the short ones more.)
			Ui.text({ Text = t[2], Body = true, Weight = "heavy", TextSize = 10, TextColor3 = if on then LINE else Color3.fromHex("#3d5272"), Position = UDim2.fromOffset(3, 36), Size = UDim2.new(1, -6, 0, 18), ZIndex = 3, Parent = b }):SetAttribute("CrispMax", 13)
			b.Activated:Connect(function()
				if garageTab ~= t[1] then
					HatShop.reset()
					ModShop.reset()
					CustomShop.reset()
					skinning = nil
					modSkinning = nil
				end
				garageTab = t[1]
				render()
			end)
		end
		local y = 156
		if garageTab == "tune" then
			-- Upgrades: one card per part, its level as chunky bars, the price on a big button.
			local list = Ui.scroller({ Name = "Tune", Position = UDim2.fromOffset(-6, y - 4), Size = UDim2.new(1, 10, 1, -y + 4), ZIndex = 3, Parent = pad })
			-- (Room inside the list for the cards' outlines, which it would cut off.)
			Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingTop = UDim.new(0, 4), Parent = list })
			Ui.new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = list })
			for i, u in data.UPGRADE_SLOTS do
				local lvl = car.c.upgrades[u.id] or 0
				local row = Ui.new("Frame", { Name = u.id, LayoutOrder = i, Size = UDim2.new(1, -8, 0, 66), BackgroundColor3 = Ui.WHITE, ZIndex = 3, Parent = list }, { Ui.corner(14), Ui.stroke(2, Kit.CARD_EDGE) })
				-- (Shrinks to its room rather than run under the price: "WEIGHT REDUCTION" touched
				-- its button on a phone, Studio check 2026-12-25.)
				local nameL = Ui.text({ Text = u.name, TextSize = 20, TextScaled = true, TextColor3 = LINE, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(12, 7), Size = UDim2.new(1, -176, 0, 26), ZIndex = 3, Parent = row })
				Ui.new("UITextSizeConstraint", { MaxTextSize = 20, MinTextSize = 13, Parent = nameL })
				local pips = Ui.new("Frame", { Position = UDim2.fromOffset(12, 38), Size = UDim2.fromOffset(data.MAX_UPGRADE * 26, 16), BackgroundTransparency = 1, ZIndex = 3, Parent = row }, {
					Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }),
				})
				for p = 1, data.MAX_UPGRADE do
					local lit = p <= lvl
					Ui.new("Frame", { Size = UDim2.fromOffset(22, 16), BackgroundColor3 = Color3.fromHex(if lit then "#ff9f1a" else "#e3e9f0"), LayoutOrder = p, ZIndex = 3, Parent = pips }, { Ui.corner(5), Ui.stroke(1.5, Color3.fromHex(if lit then "#c46a00" else "#c9d3de")) })
				end
				if lvl < data.MAX_UPGRADE then
					local cost = data.upgradeCost(car.d, lvl)
					local broke = s.coins < cost.coins or s.parts < cost.parts
					local _, f = Kit.price({ Name = "Go", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(150, 46), Parent = row }, { coins = cost.coins, parts = cost.parts }, function()
						if broke then
							ctx.open("need", if s.coins < cost.coins then { res = "coins", missing = cost.coins - s.coins, what = "that upgrade" } else { res = "parts", missing = cost.parts - s.parts, what = "that upgrade" })
							return
						end
						Remote.act("upgradeCar", car.c.uid, u.id)
						render()
					end)
					f.ZIndex = 3
				else
					Kit.chip(row, { { kind = "check", text = "MAX" } }, "#e8f5e9", "#2e7d32", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0) }, 18)
				end
			end
			Ui.new("Frame", { LayoutOrder = 99, Size = UDim2.new(1, 0, 0, 6), BackgroundTransparency = 1, Parent = list })
			return
		elseif garageTab == "mods" then
			local space = Ui.new("Frame", { Name = "Shop", Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 4, 1, -y), BackgroundTransparency = 1, ZIndex = 3, Parent = pad })
			ModShop.draw(space, ctx, car.c, tryMod, function(id: string?)
				modding = if id then { uid = car.c.uid, id = id } else nil
				render()
			end, tryModSkin, function(t: { slot: string, skin: SkinShop.Trying }?)
				modSkinning = if t then { uid = car.c.uid, slot = t.slot, skin = t.skin } else nil
				render()
			end)
			return
		elseif garageTab == "custom" then
			local space = Ui.new("Frame", { Name = "Shop", Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 4, 1, -y), BackgroundTransparency = 1, ZIndex = 3, Parent = pad })
			CustomShop.draw(space, ctx, car.c, panels, function(p: any)
				customing = if p then { uid = car.c.uid, panels = p } else nil
				render()
			end)
			return
		elseif garageTab == "trim" then
			local space = Ui.new("Frame", { Name = "Shop", Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 4, 1, -y), BackgroundTransparency = 1, ZIndex = 3, Parent = pad })
			TrimShop.draw(space, ctx, car.c, trim, function(t: any)
				trimming = if t then { uid = car.c.uid, trim = t } else nil
				render()
			end)
			return
		elseif garageTab == "hats" then
			local space = Ui.new("Frame", { Name = "Shop", Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 4, 1, -y), BackgroundTransparency = 1, ZIndex = 3, Parent = pad })
			HatShop.draw(space, ctx, car.c, tryHat, function(h: any)
				hatting = if h == nil then nil else { uid = car.c.uid, hat = h }
				render()
			end)
			return
		elseif garageTab == "paint" then
			local space = Ui.new("Frame", { Name = "Shop", Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 4, 1, -y), BackgroundTransparency = 1, ZIndex = 3, Parent = pad })
			PaintShop.draw(space, ctx, car.c, tryJob or Paint.jobOf(car.c), function(job: Paint.Job?)
				painting = if job then { uid = car.c.uid, job = job } else nil
				render()
			end, function(list: Instance)
				SkinShop.body(list, 0, car.c, (tryJob or Paint.jobOf(car.c)).color, trySkin, function(t: SkinShop.Trying)
					skinning = if t == nil then nil else { uid = car.c.uid, skin = t }
					render()
				end)
			end)
			return
		end
	end

	-- ── For Sale ──────────────────────────────────────────────────────────────────────────────
	local colorFor: { [string]: string } = {}
	local function sale()
		local s = store.useGame.getState()
		local gate = store.gateLevel(s)
		local rusty = store.hasRusty(s)
		local owned: { [string]: number } = {}
		for _, c in s.cars do
			owned[c.model] = (owned[c.model] or 0) + 1
		end
		local forSale = {}
		for i, c in data.CARS do
			if not c.rescueOnly and not c.season and not c.secret and not c.pack then
				table.insert(forSale, c)
			end
		end
		local function afford(c: any): boolean
			return s.coins >= c.price and s.bucks >= (c.bucks or 0)
		end
		local function canBuy(c: any): boolean
			return rusty and gate >= c.unlockLevel and afford(c)
		end
		local counts: { [string]: number } = {}
		local nBuy, nNew = 0, 0
		for _, c in forSale do
			counts[c.body] = (counts[c.body] or 0) + 1
			if canBuy(c) then
				nBuy += 1
			end
			if not owned[c.id] then
				nNew += 1
			end
		end
		local kinds = { { id = "all", label = `All ({#forSale})` }, { id = "buy", label = `Can buy ({nBuy})` }, { id = "new", label = `Not owned ({nNew})` } }
		local bodies = {}
		for b, n in counts do
			if n > 1 then
				table.insert(bodies, b)
			end
		end
		table.sort(bodies)
		for _, b in bodies do
			table.insert(kinds, { id = b, label = `{bodyLabel(b)} ({counts[b]})` })
		end
		local kind = saleView.kind
		local list = {}
		for i, c in forSale do
			local keep = kind == "all" or (if kind == "buy" then canBuy(c) elseif kind == "new" then not owned[c.id] else c.body == kind)
			if keep then
				table.insert(list, { c = c, i = i, gate = if gate < c.unlockLevel then c.unlockLevel else 0, pi = data.performance(c, NO_UPGRADES), cost = c.price + (c.bucks or 0) * (data.GEM_BUILD_COINS or 100) })
			end
		end
		local sort = saleView.sort
		table.sort(list, function(a, b)
			if sort == "cheap" then
				return a.cost < b.cost
			elseif sort == "dear" then
				return a.cost > b.cost
			elseif sort == "pi" then
				return a.pi > b.pi
			elseif sort == "name" then
				return a.c.name < b.c.name
			end
			return if a.gate ~= b.gate then a.gate < b.gate else a.i < b.i
		end)
		local row = list[1]
		for _, r in list do
			if r.c.id == lastSale then
				row = r
			end
		end
		if not row then
			return
		end
		local c = row.c
		lastSale = c.id
		local color = colorFor[c.id] or c.colors[1]
		local locked = gate < c.unlockLevel
		stage(c.id, { color = color }, row.pi, owned[c.id])

		local listCard = glass(content, "List", { Position = UDim2.fromOffset(12, 16), Size = UDim2.new(0, 260, 1, -28) })
		local filters = Ui.new("Frame", { Position = UDim2.fromOffset(8, 8), Size = UDim2.new(1, -16, 0, 34), BackgroundTransparency = 1, ZIndex = 3, Parent = listCard })
		local kindLabel, sortLabel = "All", "Level"
		for _, k in kinds do
			if k.id == kind then
				kindLabel = k.label
			end
		end
		for _, o in SALE_SORTS do
			if o.id == sort then
				sortLabel = o.label
			end
		end
		picker(filters, "filter", 0, kindLabel, function()
			local at = 1
			for i, k in kinds do
				if k.id == kind then
					at = i
				end
			end
			saleView.kind = kinds[at % #kinds + 1].id
			render()
		end)
		picker(filters, "sort", 0.5, sortLabel, function()
			for i, o in SALE_SORTS do
				if o.id == sort then
					saleView.sort = SALE_SORTS[i % #SALE_SORTS + 1].id
				end
			end
			render()
		end)
		local scroll = Ui.scroller({ Position = UDim2.fromOffset(8, 50), Size = UDim2.new(1, -12, 1, -58), ZIndex = 3, Parent = listCard })
		Ui.new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = scroll })
		Ui.new("UIPadding", { PaddingTop = UDim.new(0, 2), PaddingLeft = UDim.new(0, 2), Parent = scroll })
		for i, r in list do
			local x = r.c
			local lock = gate < x.unlockLevel
			local n = owned[x.id] or 0
			local price: Kit.Item = if (x.bucks or 0) > 0 then { kind = "bucks", text = Ui.commas(x.bucks) } else { kind = "coin", text = Ui.commas(x.price) }
			listItem(scroll, i, x.id, colorFor[x.id] or x.colors[1], x.name, if lock then { { kind = "lock", text = `LV {x.unlockLevel}` } } else { { text = `PI {r.pi}` }, price }, nil, r == row, lock, function()
				lastSale = x.id
				render()
			end, n > 0)
		end

		local detail = glass(content, "Detail", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 16), Size = UDim2.fromOffset(400, if rusty then 204 else 218) })
		local pad = Ui.new("Frame", { Position = UDim2.fromOffset(12, 12), Size = UDim2.new(1, -24, 1, -24), BackgroundTransparency = 1, ZIndex = 3, Parent = detail })
		Ui.text({ Text = c.name, TextSize = 28, TextColor3 = LINE, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Size = UDim2.new(1, 0, 0, 32), ZIndex = 3, Parent = pad })
		traits(pad, c, 38, true)
		local dots = Ui.new("Frame", { Position = UDim2.fromOffset(2, 78), Size = UDim2.new(1, 0, 0, 40), BackgroundTransparency = 1, ZIndex = 3, Parent = pad }, {
			Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder, VerticalAlignment = Enum.VerticalAlignment.Center }),
		})
		for i, hex in c.colors do
			local sel = hex == color
			local d = Ui.new("TextButton", { Text = "", AutoButtonColor = false, LayoutOrder = i, Size = UDim2.fromOffset(30, 30), BackgroundColor3 = Color3.fromHex(hex), ZIndex = 3, Parent = dots }, {
				Ui.round(),
				Ui.stroke(if sel then 3 else 1, if sel then Color3.fromHex("#ff9f1a") else Color3.fromHex("#90a4ae")),
			})
			-- The white ring inside the outline, as the web's swatches.
			Ui.new("Frame", { Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, ZIndex = 3, Parent = d }, { Ui.round(), Ui.stroke(2.5, Ui.WHITE) })
			d.Activated:Connect(function()
				colorFor[c.id] = hex
				render()
			end)
		end
		if not rusty then
			local box = Ui.new("Frame", { Position = UDim2.fromOffset(0, 128), Size = UDim2.new(1, 0, 0, 62), BackgroundColor3 = Ui.WHITE, ZIndex = 3, Parent = pad }, {
				Ui.corner(14),
				Ui.stroke(2.5, Color3.fromHex("#ff9f1a")),
			})
			Kit.icon("tune", box, 34, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 12, 0.5, 0) })
			Ui.text({ Text = "Build Rusty's Rescue first", Body = true, Weight = "heavy", TextSize = 15, TextColor3 = LINE, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(56, 0), Size = UDim2.new(1, -228, 1, 0), ZIndex = 3, Parent = box })
			local _, b = Kit.button({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(150, 44), Parent = box }, "green", { { text = "BUILD" }, { kind = "coin", text = Ui.commas(data.buildingDef("rescue").price) } }, function()
				ctx.open("shop", "rescue")
			end, 15)
			b.ZIndex = 3
		else
			local items: { Kit.Item }, kindName
			if locked then
				items, kindName = { { kind = "lock", text = `LEVEL {c.unlockLevel}` } }, "navy"
			else
				items = { { text = "BUY" }, if (c.bucks or 0) > 0 then { kind = "bucks", text = Ui.commas(c.bucks) } else { kind = "coin", text = Ui.commas(c.price) } }
				kindName = if not afford(c) then "red" elseif (c.bucks or 0) > 0 then "ten" else "green"
			end
			Kit.button({ Name = "Buy", Position = UDim2.fromOffset(0, 126), Size = UDim2.new(1, 0, 0, 52), Parent = pad }, kindName, items, function()
				if locked then
					ctx.open("need", { res = "level", missing = c.unlockLevel, what = c.name })
				elseif not afford(c) then
					ctx.open("need", if s.bucks < (c.bucks or 0) then { res = "bucks", missing = (c.bucks or 0) - s.bucks, what = c.name } else { res = "coins", missing = c.price - s.coins, what = c.name })
				else
					local ok = Remote.act("buyCar", c.id, color)
					if ok then
						ctx.toast("New car! It's parked by your garage.")
						render()
					end
				end
			end, 22)
		end
	end

	-- ── Rivals: each campaign boss's own car, for sale once you've beaten them (shared/RaceUnlocks)
	local function rivals()
		local s = store.useGame.getState()
		local n = #RaceUnlocks.BOSSES
		local sel = lastRival
		if not sel or not RaceUnlocks.BOSSES[sel] then
			-- The first beaten boss whose car you haven't bought, else the next boss to beat.
			for ci = 1, n do
				if RaceUnlocks.beaten(data, s.campaign, ci) and not RaceUnlocks.owned(s.cars, ci) then
					sel = ci
					break
				end
			end
			sel = sel or RaceUnlocks.nextBoss(data, s.campaign) or 1
		end
		local ci: number = sel :: number
		lastRival = ci
		-- A boss not beaten yet shows their car as a dark shape: what you're racing for. Bosses past
		-- the next one stay a mystery (no name).
		local function paintOf(i: number): string
			return RaceUnlocks.BOSSES[i].paint
		end
		local function shade(holder: Instance)
			for _, d in holder:GetDescendants() do
				if d:IsA("ViewportFrame") then
					d.ImageColor3 = Color3.fromHex("#1b2340")
					d.ImageTransparency = 0.45
				end
			end
		end
		local function titleOf(i: number): string
			return if RaceUnlocks.known(data, s.campaign, i) then RaceUnlocks.carTitle(data, i) else "Mystery Car"
		end
		local bossName, model = RaceUnlocks.boss(data, ci)
		local def = data.carDef(model)
		local beaten = RaceUnlocks.beaten(data, s.campaign, ci)
		local mine = RaceUnlocks.owned(s.cars, ci)
		local price = RaceUnlocks.price(data, ci)
		local pi = data.performance(def, NO_UPGRADES)
		stage(model, { color = paintOf(ci) }, pi, if mine then 1 else nil)
		if not beaten then
			for _, d in content:GetChildren() do
				if d:IsA("ViewportFrame") then
					d.ImageColor3 = Color3.fromHex("#1b2340")
					d.ImageTransparency = 0.2
				end
			end
		end

		local listCard = glass(content, "List", { Position = UDim2.fromOffset(12, 16), Size = UDim2.new(0, 260, 1, -28) })
		Ui.text({ Name = "Head", Text = "Beat a boss, buy their car", Body = true, Weight = "heavy", TextSize = 15, TextColor3 = LINE, TextWrapped = true, Position = UDim2.fromOffset(10, 8), Size = UDim2.new(1, -20, 0, 34), ZIndex = 3, Parent = listCard })
		local scroll = Ui.scroller({ Position = UDim2.fromOffset(8, 50), Size = UDim2.new(1, -12, 1, -58), ZIndex = 3, Parent = listCard })
		Ui.new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = scroll })
		Ui.new("UIPadding", { PaddingTop = UDim.new(0, 2), PaddingLeft = UDim.new(0, 2), Parent = scroll })
		for i = 1, n do
			local _, m = RaceUnlocks.boss(data, i)
			local won = RaceUnlocks.beaten(data, s.campaign, i)
			local have = RaceUnlocks.owned(s.cars, i) ~= nil
			local sub: { Kit.Item } = if not won then { { kind = "lock", text = `CHAPTER {i}` } } elseif have then { { text = "OWNED" } } else { { kind = "coin", text = Ui.commas(RaceUnlocks.price(data, i)) } }
			local item = listItem(scroll, i, m, paintOf(i), titleOf(i), sub, nil, i == ci, not won, function()
				lastRival = i
				render()
			end, have)
			if not won and item then
				shade(item)
			end
		end

		local detail = glass(content, "Detail", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 16), Size = UDim2.fromOffset(400, 204) })
		local pad = Ui.new("Frame", { Position = UDim2.fromOffset(12, 12), Size = UDim2.new(1, -24, 1, -24), BackgroundTransparency = 1, ZIndex = 3, Parent = detail })
		local known = RaceUnlocks.known(data, s.campaign, ci)
		Ui.text({ Name = "Title", Text = titleOf(ci), TextSize = 28, TextColor3 = LINE, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Size = UDim2.new(1, 0, 0, 32), ZIndex = 3, Parent = pad })
		if known then
			traits(pad, def, 38, true)
		end
		Ui.text({ Name = "Boss", Text = if known then `{def.name}, Chapter {ci} boss` else `Chapter {ci} boss`, Body = true, Weight = "heavy", TextSize = 16, TextColor3 = Color3.fromHex("#5f6f86"), TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(2, 84), Size = UDim2.new(1, 0, 0, 24), ZIndex = 3, Parent = pad })
		local items: { Kit.Item }, kindName
		if not beaten then
			items, kindName = { { kind = "lock", text = if known then `BEAT {string.upper(bossName)}` else `BEAT CHAPTER {ci}` } }, "navy"
		elseif mine then
			items, kindName = { { text = "IN YOUR GARAGE" } }, "navy"
		else
			items = { { text = "BUY" }, { kind = "coin", text = Ui.commas(price) } }
			kindName = if (s.coins or 0) < price then "red" else "green"
		end
		Kit.button({ Name = "Buy", Position = UDim2.fromOffset(0, 126), Size = UDim2.new(1, 0, 0, 52), Parent = pad }, kindName, items, function()
			if not beaten then
				-- To the campaign, where the boss waits.
				ctx.open("race", "campaign")
			elseif mine then
				lastTab = "garage"
				current = "garage"
				pickTab("garage")
				render()
			elseif (s.coins or 0) < price then
				ctx.open("need", { res = "coins", missing = price - (s.coins or 0), what = RaceUnlocks.carTitle(data, ci) })
			else
				local ok, why = Remote.rivalCar(ci)
				if ok then
					ctx.toast(`{RaceUnlocks.carTitle(data, ci)} is yours! It's parked by your garage.`)
					render()
				elseif why == "coins" then
					ctx.open("need", { res = "coins", missing = price - (s.coins or 0), what = RaceUnlocks.carTitle(data, ci) })
				end
			end
		end, 22)
	end

	-- Four tabs, and beside them the two pages of the picked one (Kegan's pick, 2026-12-28: seven
	-- tabs were a row to read through). A page keeps its own id: ctx.open("cars", "rivals") still works.
	local TABS = {
		{ id = "garage", label = "🔧 My Cars", pages = { { id = "garage", label = "Garage" }, { id = "book", label = "Collection" } } },
		{ id = "shop", label = "🚘 Dealer", pages = { { id = "shop", label = "For Sale" }, { id = "rivals", label = "Rivals" } } },
		{ id = "cards", label = "🃏 Style", pages = { { id = "cards", label = "Call Cards" }, { id = "flair", label = "Flair" } } },
		{ id = "crates", label = "📦 Crates", pages = { { id = "crates", label = "Crates" } } },
	}
	local tabOf: { [string]: any } = {}
	for _, t in TABS do
		for _, pg in t.pages do
			tabOf[pg.id] = t
		end
	end
	if not tabOf[current] then
		current = "garage"
	end
	render = function()
		clear()
		-- The crate depot is a real 3D room behind the menu: the page goes see-through for it.
		showroom.Visible = current ~= "crates" and current ~= "flair"
		if current ~= "garage" then
			lastPi = nil
			stopDyno()
		end
		page.BackgroundTransparency = if current == "crates" then 1 else 0
		local s = store.useGame.getState()
		Ui.setText(powerText, Ui.compact(data.garagePower(s.cars)))
		if current == "shop" then
			sale()
		elseif current == "rivals" then
			rivals()
		elseif current == "book" then
			-- A missing car: its card in For Sale when the dealer sells it.
			Collection.draw(content, ctx, function(model: string)
				local def = data.carDef(model)
				if def.season then
					-- The season's car: the Star Pass's last tier.
					ctx.open("season")
				elseif Collection.rankCar(model) then
					-- A Town Rank's: the ranks.
					ctx.open("townrank")
				elseif def.roll then
					-- A Lucky Roll car: the machine.
					ctx.open("roll")
				elseif def.secret then
					pickTab("crates")
					current = "crates"
					render()
				elseif not def.rescueOnly and not def.season and not def.pack then
					lastSale = model
					pickTab("shop")
					current = "shop"
					render()
				elseif def.rescueOnly and store.hasRusty(store.useGame.getState()) then
					ctx.open("rescue")
				else
					ctx.toast(`{def.name}: {Collection.where(def)}`)
				end
			end)
		elseif current == "crates" then
			CrateDepot.draw(content, ctx)
		elseif current == "flair" then
			-- Flair (boost trails, win celebrations) lives here with your cars since the Race menu's
			-- rebuild (required on use: it is one of the Race menu's page modules).
			local Flair = require(script.Parent.RacePages.Flair) :: any
			-- (On a light sheet like the Race menu's: its headings and chips are dark ink.)
			local sheet = Ui.new("Frame", { Name = "FlairSheet", Position = UDim2.fromOffset(8, 8), Size = UDim2.new(1, -16, 1, -16), BackgroundColor3 = Color3.fromHex("#eef4fb"), ZIndex = 3, Parent = content }, { Ui.corner(16) })
			local holder = Ui.new("Frame", { Name = "Flair", Position = UDim2.fromOffset(12, 12), Size = UDim2.new(1, -20, 1, -20), BackgroundTransparency = 1, ZIndex = 3, Parent = sheet })
			Flair.draw(holder, ctx, { show = function()
				render()
			end })
		elseif current == "cards" then
			-- Your race car turns on the stage; its card is picked on the right.
			local car = Licence.raceCarOf(data, raceCar, s.cars, s.raceCar, s.level)
			if car then
				local d = data.carDef(car.model)
				stage(car.model, Paint.jobOf(car), data.performance(d, car.upgrades, car.mods), nil, car.hat)
			end
			CallCards.draw(content, ctx, function()
				CrateDepot.reset()
				pickTab("crates")
				current = "crates"
				lastTab = "crates"
				render()
			end, render)
		else
			garage()
		end
	end
	local SUBS_W = 330
	local subs = Ui.new("Frame", { Name = "Pages", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 61), Size = UDim2.fromOffset(SUBS_W, 52), BackgroundColor3 = Color3.fromHex("#0f141d"), BackgroundTransparency = 0.28, BorderSizePixel = 0, Parent = page })
	local function go(id: string)
		if current ~= id then
			CrateDepot.reset()
			CallCards.reset()
		end
		current = id
		lastTab = id
		pickTab(id)
		render()
	end
	local _tabs, light
	_tabs, light = Ui.tabs(page, TABS, tabOf[current].id, function(id)
		-- (A tap on the tab you're in keeps the page of it you're on.)
		if tabOf[current].id ~= id then
			go(id)
		end
	end, { dark = true, position = UDim2.fromOffset(0, 61), size = UDim2.new(1, -SUBS_W, 0, 52) })
	-- Lights a page's tab, and its half of the switch beside the tabs.
	pickTab = function(id: string)
		light(tabOf[id].id)
		subs:ClearAllChildren()
		if #tabOf[id].pages > 1 then
			Ui.seg(subs, { Name = "Seg", Position = UDim2.fromOffset(4, 6), Size = UDim2.new(1, -14, 0, 38), TextSize = 17 }, tabOf[id].pages, id, go)
		end
	end
	pickTab(current)
	tabRow = _tabs
	clearTopbar()
	-- Buying, upgrading or selling comes back as a new town: redraw with it.
	local conn = Remote.changed:Connect(function()
		if overlay.Parent then
			render()
		end
	end)
	overlay.Destroying:Connect(function()
		conn:Disconnect()
		tapConn:Disconnect()
		unspin()
	end)
	render()
	return overlay
end

return Cars
