--!strict
-- The Menu (the web game's AccountPanel, ui/Account.tsx, with CityLook and the Settings tabs) and
-- the "How to get ..." sheet (NeedPanel, ui/Need.tsx) that opens when the player is short.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local Game = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game")
local store = require(Game.store) :: any
local data = require(Game.data) :: any
local TownFuel = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("TownFuel")) :: any
local cityLook = require(Game.cityLook) :: any
local NeonTown = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("NeonTown")) :: any
local StreetLamps = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("StreetLamps"))
local AuraTextures = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("AuraTextures")) :: any
local Pictures = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Pictures")) :: any
local Remote = require(script.Parent.Remote)
local Ui = require(script.Parent.Ui)
local Icons = require(script.Parent.Icons)
local Bank = require(script.Parent.Bank)
local Confirm = require(script.Parent.Confirm)
local Mixer = require(script.Parent.Sounds.Mixer)
local Motion = require(script.Parent.Motion)
local Sfx = require(script.Parent.Sounds.Sfx)
local Prefs = require(script.Parent.Prefs)
local Lang = require(script.Parent.Lang)
local Jobs = require(script.Parent.Jobs)
local Placement = require(script.Parent.Placement)
local TownCamera = require(script.Parent.TownCamera) :: any
local FlashWarning = require(script.Parent.Popups.FlashWarning)
local wheel = require(Game.wheel) :: any

local Menu = {}

local W = 560
-- A street light card's picture, height over width.
local LAMP_ASPECT = 0.955
local GAP = 10
local lastTab = "town"

local function now(): number
	return workspace:GetServerTimeNow() * 1000
end

-- A panel whose body is one scrolling column; returns the overlay, the column, and a function
-- that sizes the sheet to its content (as the web's panels hug what's in them).
local function column(parent: Instance, top: number): ScrollingFrame
	local list = Ui.scroller({ Name = "List", Position = UDim2.fromOffset(-6, top), Size = UDim2.new(1, 12, 1, -top), Parent = parent })
	Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6), PaddingTop = UDim.new(0, 2), PaddingBottom = UDim.new(0, 6), Parent = list })
	Ui.new("UIListLayout", { Padding = UDim.new(0, GAP), SortOrder = Enum.SortOrder.LayoutOrder, Parent = list })
	return list
end

local function clear(list: Instance)
	for _, c in list:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
end

local function h3(list: Instance, order: number, text: string): number
	Ui.text({ Text = text, TextSize = 24, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, 0, 0, 32), LayoutOrder = order, Parent = list })
	return 32
end

-- ── Town tab ────────────────────────────────────────────────────────────────────────────────

-- The ✔ badge and orange outline on the picked card.
local function picked(card: GuiObject, on: boolean)
	local s = card:FindFirstChildOfClass("UIStroke")
	if s then
		s.Color = if on then Color3.fromHex("#ff8f00") else Ui.LINE
		s.Transparency = if on then 0 else 0.86
	end
	if on then
		Ui.new("Frame", { Name = "Picked", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -5, 0, 5), Size = UDim2.fromOffset(22, 22), BackgroundColor3 = Color3.fromHex("#ff8f00"), ZIndex = 3, Parent = card }, {
			Ui.round(),
		})
		Icons.draw("check", card:FindFirstChild("Picked") :: Instance, 14, Ui.WHITE, nil, UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
	end
end

-- A picture card with a name under it (.cl-card); `art` draws the picture.
local function card(grid: Instance, order: number, name: string, on: boolean, picH: number, art: (Frame) -> (), onClick: () -> ())
	-- (The card itself is the colour under the name, and the picture's own top corners are round:
	-- Roblox doesn't clip to round corners, so square ones stuck out of the card's.)
	local c = Ui.new("TextButton", { Name = name, Text = "", AutoButtonColor = false, LayoutOrder = order, BackgroundColor3 = if on then Ui.PICK else Ui.WHITE, ClipsDescendants = true, Parent = grid }, {
		Ui.corner(14),
		Ui.stroke(3, Ui.LINE, 0.86),
	})
	local pic = Ui.new("Frame", { Name = "Pic", Size = UDim2.new(1, 0, 0, picH), BorderSizePixel = 0, BackgroundColor3 = Color3.fromHex("#141a33"), Parent = c }, { Ui.corner(14) })
	art(pic)
	local foot = Ui.new("Frame", { Position = UDim2.fromOffset(0, picH), Size = UDim2.new(1, 0, 1, -picH), BackgroundTransparency = 1, Parent = c })
	Ui.text({ Text = name, TextSize = 17, TextColor3 = Ui.INK, TextTruncate = Enum.TextTruncate.AtEnd, Size = UDim2.fromScale(1, 1), Parent = foot })
	picked(c, on)
	c.Activated:Connect(onClick)
end

-- The lamps themselves (shared/StreetLamps, the same models the town stands up), lit in the picked
-- colour against a night sky. Mixed shows all three.
local LAMP_KINDS: { StreetLamps.Kind } = { "lantern", "cobra", "globe" }
local function lampArt(post: string, tone: string): (Frame) -> ()
	return function(pic: Frame)
		local c = Color3.fromHex(tone)
		pic.BackgroundColor3 = Ui.WHITE
		Ui.gradient("#141b3d", "#34406f").Parent = pic
		-- The street they stand on (square, so the picture meets the name below in a straight line).
		Ui.new("Frame", { Name = "Street", Position = UDim2.new(0, 0, 1, -16), Size = UDim2.new(1, 0, 0, 16), BorderSizePixel = 0, BackgroundColor3 = Color3.fromHex("#4a5166"), Parent = pic })
		local mixed = post == "auto"
		local kinds: { StreetLamps.Kind } = if mixed then LAMP_KINDS else { post :: StreetLamps.Kind }
		local vp = Ui.new("ViewportFrame", { Name = "Lamps", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Ambient = Color3.fromHex("#9aa3bd"), LightColor = Color3.fromHex("#ffffff"), LightDirection = Vector3.new(-1, -0.6, -0.5), ZIndex = 3 }) :: ViewportFrame
		-- Straight on from the side, 21 studs of height in view (the tall arm lamp stands further off, and
		-- the three together more, so the tick in the corner is clear of them), the feet 1.6 up from the bottom.
		local TALL, UNDER, FOV = if mixed then 25 elseif post == "cobra" then 23.5 else 21, 1.6, 12
		local mid = TALL / 2 - UNDER
		local cam = Instance.new("Camera")
		cam.FieldOfView = FOV
		cam.CFrame = CFrame.lookAt(Vector3.new(TALL / 2 / math.tan(math.rad(FOV / 2)), mid, 0), Vector3.new(0, mid, 0))
		cam.Parent = vp
		vp.CurrentCamera = cam
		for i, kind in kinds do
			local lamp = StreetLamps.build(kind, tone)
			local bulb = lamp:FindFirstChild("Lamp") :: BasePart
			-- (Always lit here: the night's own switch, client/WindowLights, leaves it alone.)
			bulb:RemoveTag("Lantern")
			bulb.Color = c
			bulb.Material = Enum.Material.Neon
			-- Across the picture (its right is -Z); an arm lamp steps back so it's centred with its arm.
			local z = if mixed then (2 - i) * 7 else 0
			lamp:PivotTo(CFrame.new(0, 0, z + (if kind == "cobra" then 2.4 else 0)))
			lamp.Parent = vp
			-- Its glow: the auras' soft round light, behind it.
			local glow = Ui.new("ImageLabel", {
				Name = "Glow",
				BackgroundTransparency = 1,
				AnchorPoint = Vector2.new(0.5, 0.5),
				SizeConstraint = Enum.SizeConstraint.RelativeYY,
				Size = UDim2.fromScale(0.85, 0.85),
				-- (Studs across go by the picture's height, as the camera's do.)
				Position = UDim2.fromScale(0.5 - bulb.CFrame.Position.Z / TALL * LAMP_ASPECT, 1 - (bulb.CFrame.Position.Y + UNDER) / TALL),
				ImageColor3 = c,
				ImageTransparency = 0.25,
				ZIndex = 2,
			}) :: ImageLabel
			glow:SetAttribute("Key", "auratex:glow")
			Pictures.set(glow, "Image", AuraTextures.glow.id)
			glow.Parent = pic
		end
		vp.Parent = pic
	end
end

-- Three little shops in a theme's colour (or their own colours).
local function themeArt(color: string?): (Frame) -> ()
	return function(pic: Frame)
		pic.BackgroundColor3 = Color3.fromHex("#bfe3f7")
		Ui.new("Frame", { Position = UDim2.new(0, 0, 1, -12), Size = UDim2.new(1, 0, 0, 12), BorderSizePixel = 0, BackgroundColor3 = Color3.fromHex("#dfe5ec"), Parent = pic })
		local own = { "#f4f3ee", "#d6463c", "#5aa96a" }
		local hs = { 0.5, 0.66, 0.56 }
		for i = 1, 3 do
			local base = Color3.fromHex(if color then color else own[i])
			local x = 0.12 + (i - 1) * 0.27
			local house = Ui.new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(x, 0, 1, -8), Size = UDim2.fromScale(0.24, hs[i]), BorderSizePixel = 0, BackgroundColor3 = base, Parent = pic }, { Ui.corner(2) })
			Ui.new("Frame", { Position = UDim2.fromScale(0, 0), Size = UDim2.new(1, 0, 0, 4), BorderSizePixel = 0, BackgroundColor3 = base:Lerp(Ui.BLACK, 0.25), Parent = house })
			Ui.new("Frame", { Position = UDim2.fromScale(0.2, 0.45), Size = UDim2.fromScale(0.6, 0.22), BorderSizePixel = 0, BackgroundColor3 = Color3.fromHex("#7fb7e0"), Parent = house })
		end
	end
end

-- The Inferno theme (shared/Inferno, the Catacombs' prize): scorched charcoal-red shops under a
-- burning sky, embers drifting up, windows glowing like coals; locked, a padlock over it.
local function infernoArt(locked: boolean): (Frame) -> ()
	return function(pic: Frame)
		pic.BackgroundColor3 = Color3.fromHex("#2a0805")
		Ui.new("UIGradient", { Color = ColorSequence.new(Color3.fromHex("#ff6a1a"), Color3.fromHex("#3a0a06")), Rotation = -90, Parent = pic })
		Ui.new("Frame", { Position = UDim2.new(0, 0, 1, -12), Size = UDim2.new(1, 0, 0, 12), BorderSizePixel = 0, BackgroundColor3 = Color3.fromHex("#1c0806"), Parent = pic })
		local hs = { 0.5, 0.66, 0.56 }
		for i = 1, 3 do
			local base = Color3.fromHex(if i == 2 then "#3a1410" else "#4a1a12")
			local x = 0.12 + (i - 1) * 0.27
			local house = Ui.new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(x, 0, 1, -8), Size = UDim2.fromScale(0.24, hs[i]), BorderSizePixel = 0, BackgroundColor3 = base, Parent = pic }, { Ui.corner(2) })
			Ui.new("Frame", { Position = UDim2.fromScale(0, 0), Size = UDim2.new(1, 0, 0, 4), BorderSizePixel = 0, BackgroundColor3 = Color3.fromHex("#ff7a2a"), Parent = house })
			Ui.new("Frame", { Position = UDim2.fromScale(0.2, 0.45), Size = UDim2.fromScale(0.6, 0.22), BorderSizePixel = 0, BackgroundColor3 = Color3.fromHex("#ffb04a"), Parent = house })
		end
		for k = 1, 7 do
			local x = (k * 0.137) % 1
			local y = 0.12 + ((k * 0.29) % 0.5)
			Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, y), Size = UDim2.fromOffset(4, 4), BackgroundColor3 = Color3.fromHex("#ffcf6a"), Parent = pic }, { Ui.round() })
		end
		if locked then
			-- (Round like the picture under it, or its corners stick out of the card.)
			Ui.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Ui.BLACK, BackgroundTransparency = 0.45, BorderSizePixel = 0, Parent = pic }, { Ui.corner(14) })
			Ui.text({ Text = "🔒", TextSize = 34, Size = UDim2.fromScale(1, 1), Parent = pic })
		end
	end
end

-- The Neon theme (shared/NeonTown): three dark shops at night, their roof lines, corners, signs and
-- windows glowing in its colours.
local function neonArt(pic: Frame)
	pic.BackgroundColor3 = Ui.WHITE
	Ui.new("UIGradient", { Color = ColorSequence.new(Color3.fromHex("#130e2c"), Color3.fromHex("#5b2a78")), Rotation = 90, Parent = pic })
	Ui.new("Frame", { Position = UDim2.new(0, 0, 1, -12), Size = UDim2.new(1, 0, 0, 12), BorderSizePixel = 0, BackgroundColor3 = Color3.fromHex("#0f0c1e"), Parent = pic })
	local hs = { 0.5, 0.66, 0.56 }
	for i = 1, 3 do
		local pair = NeonTown.PAIRS[i]
		local a, b = Color3.fromHex(pair[1]), Color3.fromHex(pair[2])
		local house = Ui.new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0.12 + (i - 1) * 0.27, 0, 1, -8), Size = UDim2.fromScale(0.24, hs[i]), BorderSizePixel = 0, BackgroundColor3 = Color3.fromHex(NeonTown.WALLS[i]), Parent = pic })
		Ui.new("Frame", { Size = UDim2.new(0, 2, 1, 0), BorderSizePixel = 0, BackgroundColor3 = b, Parent = house })
		Ui.new("Frame", { Position = UDim2.new(1, -2, 0, 0), Size = UDim2.new(0, 2, 1, 0), BorderSizePixel = 0, BackgroundColor3 = b, Parent = house })
		Ui.new("Frame", { Size = UDim2.new(1, 0, 0, 3), BorderSizePixel = 0, BackgroundColor3 = a, Parent = house })
		Ui.new("Frame", { Position = UDim2.fromScale(0.2, 0.42), Size = UDim2.fromScale(0.6, 0.22), BorderSizePixel = 0, BackgroundColor3 = b:Lerp(Ui.WHITE, 0.25), Parent = house })
	end
end

-- A town name as long as it may be: 24 bytes, as the server keeps, never cut inside a letter (an
-- accented one takes two or more).
local NAME_MAX = 24
local function fitName(text: string): string
	while #text > NAME_MAX do
		local last = utf8.offset(text, -1)
		text = string.sub(text, 1, (last or #text) - 1)
	end
	return text
end

local function townTab(ctx: any, list: Instance, s: any): number
	local h = 0
	local order = 0
	local function add(height: number)
		order += 1
		h += height + GAP
	end
	add(32)
	h3(list, order, "🏙️ Town name")
	add(60)
	local row = Ui.new("Frame", { Name = "TownName", LayoutOrder = order, Size = UDim2.new(1, 0, 0, 60), BackgroundTransparency = 1, Parent = list })
	local field = Ui.new("Frame", { Size = UDim2.new(1, -134, 1, -4), Position = UDim2.fromOffset(0, 2), BackgroundColor3 = Color3.fromHex("#eaf1fb"), Parent = row }, {
		Ui.corner(14),
		Ui.stroke(3, Ui.EDGE),
	})
	local box = Ui.new("TextBox", {
		Text = s.townName,
		PlaceholderText = "Town name",
		ClearTextOnFocus = false,
		FontFace = Ui.BODY,
		TextSize = 24,
		TextColor3 = Ui.INK,
		TextXAlignment = Enum.TextXAlignment.Left,
		ClipsDescendants = true,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(14, 0),
		Size = UDim2.new(1, -28, 1, 0),
		Parent = field,
	})
	box.Name = "NameBox"
	local function typed(): string
		return (string.gsub(string.gsub(box.Text, "^%s+", ""), "%s+$", ""))
	end
	local saving = false
	local function save()
		local name = typed()
		if saving or name == "" or name == store.useGame.getState().townName then
			return
		end
		saving = true
		-- (Refused, a toast says why and the words stay in the box to change.)
		if Remote.act("renameTown", name) then
			ctx.toast("Town name saved")
		end
		saving = false
	end
	-- Grey until the name changes (two buttons in one spot, one shown).
	local function saveButton(kind: string): Frame
		return (Ui.buy({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 2), Size = UDim2.fromOffset(120, 52), Parent = row }, "Save", kind, save, 22))
	end
	local ready, waiting = saveButton("green"), saveButton("grey")
	local function dim()
		local name = typed()
		local same = name == "" or name == store.useGame.getState().townName
		ready.Visible = not same
		waiting.Visible = same
	end
	box:GetPropertyChangedSignal("Text"):Connect(function()
		local cut = fitName(box.Text)
		if cut ~= box.Text then
			box.Text = cut -- (fires this again)
			return
		end
		dim()
	end)
	box.FocusLost:Connect(function(enter: boolean)
		if enter then
			save()
		end
	end)
	dim()

	local lights = s.lights or {}
	local tone = cityLook.lightTone(lights)
	local post = cityLook.lampPost(lights)
	local function saved()
		ctx.toast("Town colours changed")
	end
	local function setLights(newTone: any, newPost: string)
		if newTone.id == tone.id and newPost == post then
			return
		end
		if Remote.act("setLights", { tone = newTone.id, post = newPost }) and newTone.id ~= tone.id then
			-- (By day the lamps are off, so say when the colour shows.)
			ctx.toast(`{newTone.name} street lights, lit every night`)
		end
	end
	add(32)
	h3(list, order, "💡 Street lights")
	local cardW = (W - 28 - 30) / 4
	add(cardW + 34)
	local lamps = Ui.new("Frame", { Name = "Lamps", LayoutOrder = order, Size = UDim2.new(1, 0, 0, cardW + 34), BackgroundTransparency = 1, Parent = list }, {
		Ui.new("UIGridLayout", { CellSize = UDim2.new(0.25, -8, 1, 0), CellPadding = UDim2.fromOffset(10, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	for i, p in cityLook.LAMP_POSTS do
		card(lamps, i, p.name, post == p.id, cardW - 6, lampArt(p.id, tone.c), function()
			setLights(tone, p.id)
		end)
	end
	add(56)
	local bulbs = Ui.new("Frame", { Name = "Bulbs", LayoutOrder = order, Size = UDim2.new(1, 0, 0, 56), BackgroundTransparency = 1, Parent = list }, {
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalFlex = Enum.UIFlexAlignment.Fill, Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	for i, t in cityLook.LIGHT_TONES do
		local on = tone.id == t.id
		local b = Ui.new("TextButton", { Name = t.name, Text = "", AutoButtonColor = false, LayoutOrder = i, Size = UDim2.new(0, 40, 1, 0), BackgroundTransparency = 1, Parent = bulbs })
		local ring = Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 4), Size = UDim2.fromOffset(48, 48), BackgroundColor3 = Ui.WHITE, Parent = b }, {
			Ui.round(),
			Ui.stroke(if on then 3 else 2, if on then Color3.fromHex("#ff8f00") else Ui.LINE, if on then 0 else 0.82),
			Ui.new("Frame", { Position = UDim2.fromOffset(3, 3), Size = UDim2.new(1, -6, 1, -6), BackgroundColor3 = Color3.fromHex(t.c) }, { Ui.round() }),
		})
		if on then
			Icons.draw("check", ring, 24, Ui.INK, nil, UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
		end
		b.Activated:Connect(function()
			setLights(t, post)
		end)
	end
	add(32)
	h3(list, order, "🎨 Town colours")
	local themes = { { id = "own", name = "Own colours", c = nil :: string? } }
	for _, t in cityLook.COLOR_THEMES do
		table.insert(themes, { id = t.id, name = t.name, c = t.c })
	end
	local Inferno = require(ReplicatedStorage.Shared:WaitForChild("Inferno")) :: any
	local hellOpen = Inferno.unlocked(Players.LocalPlayer)
	local picH = math.floor(cardW * 220 / 360)
	-- (Three across when that fills every row, as with the nine there are now; else four.)
	local cols = if #themes % 4 ~= 0 and #themes % 3 == 0 then 3 else 4
	local rowsN = math.ceil(#themes / cols)
	local gridH = rowsN * (picH + 34) + (rowsN - 1) * 10
	add(gridH)
	local grid = Ui.new("Frame", { Name = "Themes", LayoutOrder = order, Size = UDim2.new(1, 0, 0, gridH), BackgroundTransparency = 1, Parent = list }, {
		Ui.new("UIGridLayout", { CellSize = UDim2.new(1 / cols, -math.ceil(10 * (cols - 1) / cols), 0, picH + 34), CellPadding = UDim2.fromOffset(10, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	for i, t in themes do
		local on = if t.id == "own" then s.cityTheme == nil else s.cityTheme == t.id
		local hell = t.id == Inferno.ID
		card(grid, i, t.name, on, picH, if hell then infernoArt(not hellOpen) elseif t.id == NeonTown.ID then neonArt else themeArt(t.c), function()
			if hell and not hellOpen then
				Sfx.error()
				ctx.toast("Conquer the Catacombs to unlock the Inferno theme 💀")
				return
			end
			Remote.act("setCityTheme", if t.id == "own" then nil else t.id)
			saved()
		end)
	end
	return h
end

-- ── Settings, Account and Help tabs ─────────────────────────────────────────────────────────

local HEAD = 46
-- A titled white card of rows (.set-group): returns the card and a function adding a row.
local function group(list: Instance, order: number, icon: string, title: string): (Frame, (number, boolean?) -> Frame)
	local g = Ui.new("Frame", { Name = title, LayoutOrder = order, Size = UDim2.new(1, 0, 0, HEAD), BackgroundColor3 = Ui.WHITE, ClipsDescendants = true, Parent = list }, {
		Ui.corner(16),
		Ui.stroke(2.5, Ui.TAB_EDGE),
	})
	local headBar = Ui.new("Frame", { Size = UDim2.new(1, 0, 0, HEAD), BorderSizePixel = 0, BackgroundColor3 = Ui.WHITE, Parent = g }, {
		Ui.gradient("#f4f8fd", "#e6eef9"),
	})
	-- (Rounded like the card: ClipsDescendants cuts square, so its corners poked out past the outline.)
	Ui.roundTop(headBar, 16, "#f4f8fd", "#e6eef9")
	-- (Apart, so the gap stays the same in every language.)
	Ui.text({ Text = icon, TextSize = 22, Position = UDim2.fromOffset(14, 0), Size = UDim2.new(0, 28, 1, 0), Parent = headBar })
	Ui.text({ Text = title, TextSize = 22, TextColor3 = Color3.fromHex("#24406b"), TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(50, 0), Size = UDim2.new(1, -64, 1, 0), Parent = headBar })
	local y = HEAD
	-- joined: no line above it (a note under its control, as the web's .set-note).
	return g, function(height: number, joined: boolean?): Frame
		local r = Ui.new("Frame", { Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, height), BackgroundTransparency = 1, Parent = g })
		y += height
		g.Size = UDim2.new(1, 0, 0, y)
		return r
	end
end

local function label(row: Frame, text: string, sub: string?)
	Ui.text({ Text = text, TextSize = 20, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(14, if sub then 6 else 0), Size = UDim2.new(1, -100, if sub then 0 else 1, if sub then 26 else 0), Parent = row })
	if sub then
		Ui.text({ Text = sub, Body = true, Weight = "heavy", TextSize = 16, TextColor3 = Color3.fromHex("#37506a"), TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true, Position = UDim2.fromOffset(14, 34), Size = UDim2.new(1, -100, 0, 22), Parent = row })
	end
end

-- The web's on/off switch: green when on, the knob slides right.
local function switch(row: Frame, on: boolean, onChange: (boolean) -> ())
	local sw = Ui.new("TextButton", { Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.fromOffset(64, 38), BackgroundColor3 = Ui.WHITE, Parent = row }, {
		Ui.round(),
		Ui.stroke(2.5),
	})
	local grad = Ui.gradient("#cfd8dc", "#cfd8dc")
	grad.Parent = sw
	local knob = Ui.new("Frame", { Size = UDim2.fromOffset(28, 28), AnchorPoint = Vector2.new(0, 0.5), BackgroundColor3 = Ui.WHITE, Parent = sw }, {
		Ui.round(),
		Ui.stroke(2),
		Ui.gradient("#ffffff", "#e3ecf7"),
	})
	local state = on
	local function paint(slide: boolean?)
		local at = UDim2.new(0, if state then 32 else 4, 0.5, 0)
		if slide and Motion.live() then
			Motion.tween(knob, 0.16, { Position = at })
		else
			knob.Position = at
		end
		grad.Color = if state then Ui.seq("#8ef05c", "#2fae35") else Ui.seq("#cfd8dc", "#cfd8dc")
	end
	paint()
	sw.Activated:Connect(function()
		state = not state
		paint(true)
		onChange(state)
	end)
end

-- The web's volume slider (Menu > Settings > Sound): 0 to 100 in steps of 5, green up to the knob,
-- faded while its sound is off. Drag or tap along it. (Its ends stay a knob's half clear of the
-- on/off button beside it.)
local function slider(row: Frame, value: number, enabled: boolean, onChange: (number) -> ())
	local track = Ui.new("TextButton", { Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 172, 0.5, 0), Size = UDim2.new(1, -172 - 96, 0, 44), BackgroundTransparency = 1, Parent = row })
	local bar = Ui.new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.new(1, 0, 0, 14), BackgroundColor3 = Color3.fromHex("#c9d6e6"), BorderSizePixel = 0, Parent = track }, { Ui.round() })
	local fill = Ui.new("Frame", { Size = UDim2.fromScale(value, 1), BackgroundColor3 = Color3.fromHex("#43a047"), BorderSizePixel = 0, Parent = bar }, { Ui.round() })
	local knob = Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(value, 0.5), Size = UDim2.fromOffset(28, 28), BackgroundColor3 = Ui.WHITE, Parent = bar }, {
		Ui.round(),
		Ui.stroke(2),
	})
	local v = value
	local function paint()
		fill.Size = UDim2.fromScale(v, 1)
		knob.Position = UDim2.fromScale(v, 0.5)
		local fade = if enabled then 0 else 0.6
		fill.BackgroundTransparency = fade
		-- (Solid, or the bar shows through it.)
		knob.BackgroundColor3 = if enabled then Ui.WHITE else Color3.fromHex("#e3eaf3")
		bar.BackgroundTransparency = fade
	end
	paint()
	local function at(x: number)
		local w = math.max(1, bar.AbsoluteSize.X)
		local next = math.clamp(math.round((x - bar.AbsolutePosition.X) / w * 20) / 20, 0, 1)
		if next ~= v then
			v = next
			paint()
			onChange(v)
		end
	end
	local dragging: InputObject? = nil
	-- The list stays still while a finger is on the slider.
	local scroller = row:FindFirstAncestorWhichIsA("ScrollingFrame")
	local function hold(on: boolean)
		if scroller then
			scroller.ScrollingEnabled = not on
		end
	end
	track.InputBegan:Connect(function(input)
		if not enabled then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = input
			hold(true)
			at(input.Position.X)
		end
	end)
	local moved = UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input == dragging) then
			at(input.Position.X)
		end
	end)
	local ended = UserInputService.InputEnded:Connect(function(input)
		if dragging and (input == dragging or input.UserInputType == Enum.UserInputType.MouseButton1) then
			dragging = nil
			hold(false)
		end
	end)
	-- (The tab is drawn again after most changes: the old sliders let go of the mouse.)
	track.Destroying:Connect(function()
		moved:Disconnect()
		ended:Disconnect()
		if dragging then
			hold(false)
		end
	end)
end

-- The web's round on/off button at the end of a sound row (🎵 / 🔕).
local function toggle(row: Frame, on: boolean, glyph: string, onChange: (boolean) -> ())
	local b = Ui.new("TextButton", { Text = if on then glyph else "🔕", TextSize = 24, Font = Enum.Font.GothamBold, AutoButtonColor = true, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.fromOffset(52, 44), BackgroundColor3 = Ui.WHITE, Parent = row }, {
		Ui.corner(12),
		Ui.stroke(3, Ui.EDGE),
	})
	b.Activated:Connect(function()
		on = not on
		b.Text = if on then glyph else "🔕"
		onChange(on)
	end)
end

-- Music, Effects and Town sounds rows (the web's MusicControl, EffectsControl, AmbienceControl).
-- With the Sound switch off they all fade: nothing plays whatever they say.
local function soundRows(row: (number) -> Frame, redraw: () -> ())
	local set = Mixer.settings()
	local r = row(58)
	label(r, "Music")
	slider(r, set.music.volume, set.on and set.music.on, function(v)
		Mixer.set({ music = { volume = v } })
	end)
	toggle(r, set.music.on, "🎵", function(on)
		Mixer.set({ music = { on = on } })
		redraw()
	end)
	r = row(58)
	label(r, "Effects")
	-- (Slid down to 0 counts as off, so its button brings it back.)
	local fx = set.effectsOn and set.effects > 0
	slider(r, set.effects, set.on and fx, function(v)
		Mixer.set({ effects = v })
		Sfx.click()
	end)
	toggle(r, fx, "💥", function(on)
		Mixer.set({ effectsOn = on, effects = if on and Mixer.settings().effects <= 0 then 1 else nil })
		redraw()
	end)
	r = row(58)
	label(r, "Town sounds")
	slider(r, set.town.volume, set.on and set.town.on, function(v)
		Mixer.set({ town = { volume = v } })
	end)
	toggle(r, set.town.on, "🌳", function(on)
		Mixer.set({ town = { on = on } })
		redraw()
	end)
end

-- The web's segmented picker (.seg.set-seg): Ui.seg, set in the row.
local function seg(row: Frame, items: { { id: string, label: string } }, value: string, onPick: (string) -> ())
	Ui.seg(row, { Position = UDim2.fromOffset(14, 8), Size = UDim2.new(1, -28, 1, -14), TextSize = 18 }, items, value, onPick)
end

-- Graphics (lib/prefs.ts GRAPHICS), worded for what each does here (client/Prefs): Saver turns the
-- town's shadows and glow off, draws lighter rain and snow and fewer people, cars and props
-- (client/Detail); High always draws the full weather.
local GRAPHICS = {
	{ id = "auto", label = "Auto" },
	{ id = "high", label = "High" },
	{ id = "saver", label = "Saver" },
}

local TOUCH = UserInputService.TouchEnabled and not UserInputService.MouseEnabled

-- Head title (shared/HeadTitles): show your titles or not, and which one, like equipping a title
-- in other Roblox games. Everyone sees the pick (server/Prefs sets the HeadTitle attribute).
-- Each earned title is shown just as it looks over your head (its own words, colour and outline).
local HeadTitles = require(ReplicatedStorage.Shared:WaitForChild("HeadTitles")) :: any
local lastTitle = "all"

-- The titles on this player's head now, bottom to top: { name, label }.
local function myTitles(): { { name: string, label: TextLabel } }
	local out = {}
	local me = Players.LocalPlayer
	local head = me and me.Character and me.Character:FindFirstChild("Head")
	if not head then
		return out
	end
	for _, n in HeadTitles.ORDER do
		local g = head:FindFirstChild(n)
		local l = g and g:FindFirstChildWhichIsA("TextLabel", true)
		-- (The crew's tag goes with the crew, not a title to pick.)
		if l and l.Text ~= "" and n ~= "CrewTag" then
			table.insert(out, { name = n, label = l })
		end
	end
	return out
end

-- The round tick at a picker row's end: green with a ✔ when picked.
local function pickMark(row: Frame, on: boolean)
	local c = Ui.new("Frame", { Name = "Tick", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.fromOffset(36, 36), BackgroundColor3 = Ui.WHITE, Parent = row }, {
		Ui.round(),
		Ui.stroke(2.5, if on then Color3.fromHex("#1f7a2a") else Ui.EDGE),
		if on then Ui.gradient("#8ef05c", "#2fae35") else Ui.gradient("#ffffff", "#eef3fa"),
	})
	if on then
		-- (The game's own tick, centred: the title font has no ✔.)
		Icons.draw("check", c, 22, Ui.WHITE, nil, UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
	end
end

-- The Aura glow switch, then the titles.
local function youGroup(list: Instance, order: number, redraw: () -> ()): Frame
	local g, row = group(list, order, "😎", "Your look")
	-- Their aura's glow on or off for everyone; its name stays with the titles.
	local aura = row(58)
	label(aura, "Aura glow")
	switch(aura, Prefs.get().auraFx, function(on)
		Prefs.set({ auraFx = on })
	end)
	local pick = Prefs.get().title
	if pick ~= "none" then
		lastTitle = pick
	end
	local r = row(58)
	label(r, "Titles over your head")
	switch(r, pick ~= "none", function(on)
		Prefs.set({ title = if on then lastTitle else "none" })
		redraw()
	end)
	if pick == "none" then
		return g
	end
	local have = myTitles()
	if #have == 0 then
		local none = row(38)
		Ui.text({ Text = "Win events and find secrets to earn one", Body = true, Weight = "heavy", TextSize = 18, TextColor3 = Color3.fromHex("#37506a"), TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(14, -4), Size = UDim2.new(1, -28, 0, 36), Parent = none })
		return g
	end
	-- What shows now: the pick if they still have it, otherwise every title.
	local showing = "all"
	for _, t in have do
		if t.name == pick then
			showing = pick
		end
	end
	local function option(id: string, draw: (Frame) -> ())
		local o = row(58)
		local b = Ui.new("TextButton", { Name = id, Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = o })
		b:SetAttribute("NoMotion", true)
		if showing == id then
			Ui.new("Frame", { Name = "Picked", ZIndex = 1, Position = UDim2.fromOffset(8, 4), Size = UDim2.new(1, -16, 1, -8), BackgroundColor3 = Color3.fromHex("#e9f9e2"), Parent = o }, { Ui.corner(12) })
		end
		draw(o)
		for _, d in o:GetChildren() do
			if d:IsA("GuiObject") and d.Name ~= "Picked" and d ~= b then
				d.ZIndex = 2
			end
		end
		pickMark(o, showing == id)
		b.ZIndex = 3
		b.Activated:Connect(function()
			if showing ~= id then
				Prefs.set({ title = id })
				redraw()
			end
		end)
	end
	option("all", function(o)
		label(o, "All titles")
	end)
	for _, t in have do
		option(t.name, function(o)
			-- The title itself, as it looks over the head: its words, colour and outline, on a
			-- night-sky strip so pale titles read as they do in the world.
			local strip = Ui.new("Frame", { Name = "Title", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 14, 0.5, 0), Size = UDim2.new(1, -78, 0, 40), BackgroundColor3 = Ui.WHITE, Parent = o }, {
				Ui.corner(12),
				Ui.gradient("#3a5a8c", "#1d2f52"),
			})
			strip:SetAttribute("NoI18n", true)
			local copy = t.label:Clone()
			copy.AnchorPoint = Vector2.new(0, 0.5)
			copy.Position = UDim2.new(0, 12, 0.5, 0)
			copy.Size = UDim2.new(1, -24, 0, 30)
			copy.TextScaled = false
			copy.TextSize = 24
			copy.TextTruncate = Enum.TextTruncate.AtEnd
			copy.TextXAlignment = Enum.TextXAlignment.Left
			copy.ZIndex = 3
			copy.Parent = strip
		end)
	end
	return g
end

-- Brings the player's web town over (server/WebLink) with the code from the web game's Settings,
-- Play on Roblox. Only what was earned by playing comes over; packs paid for on the web stay there.
local function webTownGroup(ctx: any, list: Instance, order: number): Frame
	local g, row = group(list, order, "🌐", "Web town")
	local r = row(106)
	Ui.text({ Text = "Type the code from the web game", Body = true, Weight = "heavy", TextSize = 18, TextColor3 = Color3.fromHex("#37506a"), TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(14, 6), Size = UDim2.new(1, -28, 0, 30), Parent = r })
	local field = Ui.new("Frame", { Size = UDim2.new(1, -164, 0, 48), Position = UDim2.fromOffset(17, 42), BackgroundColor3 = Color3.fromHex("#eaf1fb"), Parent = r }, {
		Ui.corner(14),
		Ui.stroke(3, Ui.EDGE),
	})
	local box = Ui.new("TextBox", {
		Name = "WebCode",
		Text = "",
		PlaceholderText = "Code, like ABCD2345",
		ClearTextOnFocus = false,
		FontFace = Ui.BODY,
		TextSize = 18,
		TextColor3 = Ui.INK,
		TextXAlignment = Enum.TextXAlignment.Left,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(12, 0),
		Size = UDim2.new(1, -24, 1, 0),
		Parent = field,
	}) :: TextBox
	local busy = false
	Ui.buy({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 42), Size = UDim2.fromOffset(120, 48), Parent = r }, "Link", "green", function()
		local code = box.Text
		if busy or not code:match("%w") then
			return
		end
		Confirm.ask(ctx.gui, {
			pref = "askLink",
			-- (It replaces the whole town: always asked, never "Don't ask again".)
			always = true,
			icon = "🌐",
			title = "Swap in your web town?",
			ok = "Swap",
			z = 41,
			bodyHeight = 64,
			body = function(b)
				Ui.text({ Text = "Your web town replaces this one. Paid web packs stay on the web.", Body = true, Weight = "heavy", TextSize = 16, TextWrapped = true, TextColor3 = Ui.INK, ZIndex = 41, Size = UDim2.fromScale(1, 1), Parent = b })
			end,
			onOk = function()
				busy = true
				task.spawn(function()
					local ok, why = Remote.webLink(code)
					busy = false
					if ok then
						box.Text = ""
						ctx.toast("Your web town is here!")
					else
						ctx.toast(why or "That didn't work. Try again.")
					end
				end)
			end,
		})
	end, 22)
	return g
end

local function settingsTab(ctx: any, list: Instance, draw: () -> ()): number
	-- Drawn again after a pick, scrolled where it was.
	local function redraw()
		local scroller = list :: ScrollingFrame
		local at = scroller.CanvasPosition
		draw()
		scroller.CanvasPosition = at
		task.defer(function()
			scroller.CanvasPosition = at
		end)
	end
	local prefs = Prefs.get()
	local function toggleRow(row: (number) -> Frame, text: string, on: boolean, set: (boolean) -> ())
		local r = row(58)
		label(r, text)
		switch(r, on, set)
	end

	local g1, row1 = group(list, 1, "🔊", "Sound")
	toggleRow(row1, "All sound", not Mixer.muted(), function(on)
		Mixer.mute(not on)
		redraw()
	end)
	soundRows(row1, redraw)

	local g2, row2 = group(list, 2, "✨", "Graphics")
	seg(row2(60), GRAPHICS, prefs.graphics, function(id)
		Prefs.set({ graphics = id })
		redraw()
	end)
	-- (Their names over their heads stay.)
	toggleRow(row2, "Other players' auras", prefs.otherAuras, function(on)
		Prefs.set({ otherAuras = on })
	end)
	toggleRow(row2, "FPS counter", prefs.fps, function(on)
		Prefs.set({ fps = on })
	end)

	-- The language (Settings.tsx LangPicker): each named in itself, so it's never translated.
	local g3, row3 = group(list, 3, "🌐", "Language")
	local langRow = row3(60)
	langRow:SetAttribute("NoI18n", true)
	seg(langRow, Lang.LANGS, Lang.current(), function(id)
		Lang.set(id :: any)
		redraw()
	end)

	local g4 = youGroup(list, 4, redraw)

	local g5, row5 = group(list, 5, "♿", "Accessibility")
	toggleRow(row5, "Reduce motion", Prefs.reduceMotion(), function(on)
		Prefs.set({ reduceMotion = on })
	end)
	toggleRow(row5, "Reduce flashing", Prefs.calmFlash(), function(on)
		Prefs.set({ calmFlash = on })
	end)

	local g6, row6 = group(list, 6, "🎮", "Gameplay")
	-- Off, other players' live race challenges are turned down for you (server/Duels).
	toggleRow(row6, "Race requests", prefs.raceAsks, function(on)
		Prefs.set({ raceAsks = on })
	end)
	-- Police chases in Velora and Highvale (client/Police): off, the police never chase you.
	toggleRow(row6, "Police chases", prefs.chases, function(on)
		Prefs.set({ chases = on })
	end)
	-- The "Are you sure?" cards (client/Confirm).
	toggleRow(row6, "Ask before selling a car", prefs.askSell, function(on)
		Prefs.set({ askSell = on })
	end)
	toggleRow(row6, "Ask before leaving Rusty's", prefs.askLeave, function(on)
		Prefs.set({ askLeave = on })
	end)

	local g7 = webTownGroup(ctx, list, 7)
	local h = 0
	for _, g in { g1, g2, g3, g4, g5, g6, g7 } do
		h += g.Size.Y.Offset + GAP
	end

	-- Everything above back to how it started. (Settings only: nothing of the town.)
	local foot = Ui.new("Frame", { Name = "Reset", LayoutOrder = 8, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 56), Parent = list })
	Ui.buy({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(250, 48), Parent = foot }, "Reset settings", "broke", function()
		Confirm.ask(ctx.gui, {
			pref = "askReset",
			always = true,
			icon = "⚙️",
			title = "Reset your settings?",
			ok = "Reset",
			z = 41,
			bodyHeight = 64,
			body = function(b)
				Ui.text({ Text = "Every setting goes back to how it started. Your town and cars stay.", Body = true, Weight = "heavy", TextSize = 16, TextWrapped = true, TextColor3 = Ui.INK, ZIndex = 41, Size = UDim2.fromScale(1, 1), Parent = b })
			end,
			onOk = function()
				Mixer.reset()
				Prefs.reset()
				redraw()
				ctx.toast("Settings reset")
			end,
		})
	end, 20)
	return h + 56 + GAP
end

-- One number on the Account tab: its icon and count over the word for it.
local function stat(grid: Instance, order: number, icon: string, n: number, name: string)
	local tile = Ui.new("Frame", { Name = name, LayoutOrder = order, BackgroundColor3 = Ui.WHITE, Parent = grid }, {
		Ui.corner(14),
		Ui.stroke(2.5, Ui.TAB_EDGE),
	})
	Ui.text({ Name = "Count", Text = `{icon} {Ui.compact(n)}`, TextSize = 26, TextColor3 = Ui.INK, Position = UDim2.fromOffset(6, 10), Size = UDim2.new(1, -12, 0, 32), Parent = tile })
	Ui.text({ Name = "Word", Text = name, Body = true, Weight = "heavy", TextSize = 17, TextColor3 = Color3.fromHex("#37506a"), Position = UDim2.fromOffset(6, 44), Size = UDim2.new(1, -12, 0, 24), Parent = tile })
end

-- Who you are and how far you've come: the level and XP the speedometer shows, in full, then what
-- the town has done. Returns its height.
local PROFILE_H, STAT_H = 116, 78
local function accountTab(list: Instance, s: any): number
	local me = Players.LocalPlayer
	local card = Ui.new("Frame", { Name = "Profile", LayoutOrder = 1, Size = UDim2.new(1, 0, 0, PROFILE_H), BackgroundColor3 = Ui.WHITE, Parent = list }, {
		Ui.corner(16),
		Ui.stroke(2.5, Ui.TAB_EDGE),
	})
	local face = Ui.new("Frame", { Name = "Face", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 16, 0.5, 0), Size = UDim2.fromOffset(84, 84), BackgroundColor3 = Color3.fromHex("#cfe3fb"), Parent = card }, { Ui.round(), Ui.stroke(3) })
	if me then
		Ui.new("ImageLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Image = `rbxthumb://type=AvatarHeadShot&id={me.UserId}&w=150&h=150`, Parent = face }, { Ui.round() })
	end
	local need = data.xpToNext(s.level)
	local level = `Level {s.level}`
	local levelW = math.ceil(Ui.textWidth(level, 20)) + 24
	local who = Ui.text({ Name = "PlayerName", Text = if me then me.DisplayName else "You", TextSize = 26, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(116, 18), Size = UDim2.new(1, -116 - 16 - levelW - 10, 0, 32), Parent = card })
	who:SetAttribute("NoI18n", true)
	local badge = Ui.new("Frame", { Name = "Level", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 18), Size = UDim2.fromOffset(levelW, 32), BackgroundColor3 = Ui.WHITE, Parent = card }, { Ui.round(), Ui.stroke(2.5), Ui.gradient(Ui.COLORS.navy[1], Ui.COLORS.navy[2]) })
	Ui.text({ Text = level, TextSize = 20, Size = UDim2.fromScale(1, 1), Parent = badge })
	-- The dial's green, along a bar: how much of the way to the next level.
	local bar = Ui.new("Frame", { Name = "XpBar", Position = UDim2.fromOffset(116, 62), Size = UDim2.new(1, -116 - 16, 0, 34), BackgroundColor3 = Color3.fromHex("#37474f"), Parent = card }, { Ui.round(), Ui.stroke(2.5) })
	local pct = math.clamp(s.xp / need, 0, 1)
	if pct > 0 then
		-- (Never narrower than it is tall, or its round ends pinch.)
		Ui.new("Frame", { Name = "XpFill", Size = UDim2.fromScale(pct, 1), BackgroundColor3 = Ui.WHITE, Parent = bar }, { Ui.round(), Ui.gradient("#7be03a", "#3fa535"), Ui.new("UISizeConstraint", { MinSize = Vector2.new(34, 0) }) })
	end
	Ui.text({ Name = "XpWords", Text = `{Ui.commas(s.xp)} / {Ui.commas(need)} XP`, TextSize = 18, Stroke = 2, ZIndex = 2, Size = UDim2.fromScale(1, 1), Parent = bar })
	local st = s.stats or {}
	local gridH = STAT_H * 2 + GAP
	local grid = Ui.new("Frame", { Name = "Stats", LayoutOrder = 2, Size = UDim2.new(1, 0, 0, gridH), BackgroundTransparency = 1, Parent = list }, {
		Ui.new("UIGridLayout", { CellSize = UDim2.new(1 / 3, -7, 0, STAT_H), CellPadding = UDim2.fromOffset(10, GAP), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	stat(grid, 1, "🚗", #(s.cars or {}), "Cars")
	stat(grid, 2, "🏪", #(s.buildings or {}), "Buildings")
	stat(grid, 3, "🏆", s.trophies or 0, "Trophies")
	stat(grid, 4, "🏁", s.racesWon or 0, "Races won")
	stat(grid, 5, "📦", st.jobs or 0, "Jobs done")
	stat(grid, 6, "💰", st.coinsEarned or 0, "Coins earned")
	local g, row = group(list, 3, "☁️", "Cloud save")
	local r = row(56)
	Icons.draw("check", r, 24, Color3.fromHex("#2fae35"), nil, UDim2.new(0, 26, 0.5, 0), Vector2.new(0.5, 0.5))
	Ui.text({ Text = "Your town saves by itself", TextSize = 20, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(48, 0), Size = UDim2.new(1, -62, 1, 0), Parent = r })
	return PROFILE_H + GAP + gridH + GAP + g.Size.Y.Offset + GAP
end

local TIPS = {
	{ "⛽", "Tap a business to send a car on a job" },
	{ "💰", "Tap coin bubbles for coins and XP" },
	{ "🚗", "Every car you own drives your roads" },
	{ "🔧", "Rusty's Rescue finds and restores old cars" },
	{ "⚙️", "Upgrade your cars under CARS" },
	{ "➕", "Short on something? Tap its counter" },
	{ "🏁", "Race rivals. Shift in the green zone" },
	{ "⭐", "Level up to unlock businesses and cars" },
	{ "🛣️", "Hop in your car and drive round the world" },
	{ "🗺️", "MAP takes you to the Hub and beyond" },
	-- (Karts: client/KartRun, the ◀ ▶ buttons or the keys.)
	{ "🏎️", if TOUCH then "Karts: ◀ ▶ to steer, the gas is automatic" else "Karts: WASD to steer, Space to drift" },
}
-- A row that opens something (.set-link): its icon and words, and an arrow at the end.
local function link(row: Frame, icon: string, text: string, onClick: () -> ())
	local b = Ui.new("TextButton", { Name = "Link", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = row })
	Ui.text({ Name = "Icon", Text = icon, TextSize = 24, Position = UDim2.fromOffset(12, 0), Size = UDim2.new(0, 34, 1, 0), Parent = b })
	Ui.text({ Text = text, TextSize = 20, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(56, 0), Size = UDim2.new(1, -100, 1, 0), Parent = b })
	local arrow = Icons.draw("chevronDown", b, 18, Color3.fromHex("#5b7590"), nil, UDim2.new(1, -26, 0.5, 0), Vector2.new(0.5, 0.5))
	arrow.Rotation = -90
	b.Activated:Connect(onClick)
end

local function helpTab(ctx: any, list: Instance): number
	local g, row = group(list, 1, "🚗", "How to play")
	local r = row(#TIPS * 40 + 12)
	for i, t in TIPS do
		Ui.text({ Text = t[1], TextSize = 24, Position = UDim2.fromOffset(12, 6 + (i - 1) * 40), Size = UDim2.fromOffset(34, 40), Parent = r })
		Ui.text({ Text = t[2], Body = true, Weight = "heavy", TextSize = 18, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(56, 6 + (i - 1) * 40), Size = UDim2.new(1, -68, 0, 40), Parent = r })
	end
	-- Support (Settings.tsx HelpTab): the flashing warning again, the chat, inviting friends and the
	-- version. (Mail, Discord and the legal pages stay on the web: Roblox has its own.)
	local g2, row2 = group(list, 2, "💬", "Support")
	link(row2(56), "⚡", "Photosensitivity warning", function()
		FlashWarning.show(ctx.gui)
	end)
	if Players.LocalPlayer and Players.LocalPlayer:GetAttribute("CanChat") == true then
		link(row2(56), "🗨️", "Ask other players in chat", function()
			ctx.close()
			pcall(function()
				StarterGui:SetCore("ChatActive", true)
			end)
		end)
	end
	link(row2(56), "🔗", "Invite friends", function()
		local ok = pcall(function()
			local opts = Instance.new("ExperienceInviteOptions")
			opts.PromptMessage = "Build a town and race me in Cartopia 🏁"
			SocialService:PromptGameInvite(Players.LocalPlayer, opts)
		end)
		if not ok then
			ctx.toast("Invites aren't available here")
		end
	end)
	local v = row2(56)
	Ui.text({ Name = "Icon", Text = "🏷️", TextSize = 24, Position = UDim2.fromOffset(12, 0), Size = UDim2.new(0, 34, 1, 0), Parent = v })
	Ui.text({ Text = "Version", TextSize = 20, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(56, 0), Size = UDim2.new(1, -160, 1, 0), Parent = v })
	local okVer, placeVersion = pcall(function()
		return game.PlaceVersion
	end)
	local ver = if okVer and placeVersion then tostring(placeVersion) else "dev"
	local chip = Ui.new("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(Ui.textWidth(ver, 18) + 22, 32), BackgroundColor3 = Color3.fromHex("#dbe8fa"), Parent = v }, { Ui.round() })
	Ui.text({ Text = ver, TextSize = 18, TextColor3 = Ui.INK, Size = UDim2.fromScale(1, 1), Parent = chip })
	return g.Size.Y.Offset + g2.Size.Y.Offset + GAP * 2
end

local TABS = { { id = "town", label = "🏠 Town" }, { id = "settings", label = "⚙️ Settings" }, { id = "account", label = "👤 Account" }, { id = "help", label = "❓ Help" } }

function Menu.open(ctx: any): Instance
	local overlay, sheet, body, extras = Ui.panel(ctx.gui, "Menu", { width = W, keepWidth = true, onClose = ctx.close, bodyTop = 0 })
	-- The free camera over your town (its own HUD key till 2026-12-28).
	if ctx.freeCam and not TownCamera.isWalking() and not TownCamera.isFree() and (store.useGame.getState().tutorial or 99) >= 99 then
		Ui.buy({ Name = "FreeCam", Size = UDim2.fromOffset(150, 38), Parent = extras }, "Free camera", "garage", function()
			ctx.close()
			Placement.cancel()
			ctx.freeCam(true)
		end, 19)
	end
	local limit = (sheet.Parent :: Instance):FindFirstChildOfClass("UISizeConstraint") :: UISizeConstraint
	local list = column(body, 70)
	local tab = lastTab
	-- What the open tab says about the town, so it's only drawn again when that changes: the server
	-- sends the town every few seconds, and a redraw each time wiped a half-typed town name.
	local function says(): string
		local s = store.useGame.getState()
		if tab == "town" then
			local lights = s.lights or {}
			return `{s.townName}|{lights.tone}|{lights.post}|{s.cityTheme}`
		elseif tab == "account" then
			local st = s.stats or {}
			return `{s.level}|{s.xp}|{#(s.cars or {})}|{#(s.buildings or {})}|{s.trophies}|{s.racesWon}|{st.jobs}|{st.coinsEarned}`
		end
		return ""
	end
	local drawn, drawnName = "", ""
	local function show()
		drawn, drawnName = says(), store.useGame.getState().townName
		clear(list)
		local s = store.useGame.getState()
		local h = if tab == "town" then townTab(ctx, list, s) elseif tab == "settings" then settingsTab(ctx, list, show) elseif tab == "account" then accountTab(list, s) else helpTab(ctx, list)
		limit.MaxSize = Vector2.new(limit.MaxSize.X, 61 + 70 + h + 22)
	end
	Ui.tabs(body, TABS, tab, function(id)
		tab = id
		lastTab = id
		show()
		list.CanvasPosition = Vector2.zero
	end, { position = UDim2.fromOffset(-14, 0), size = UDim2.new(1, 28, 0, 60), textSize = 18 })
	show()
	-- Redrawn where it was scrolled to when something on it changes. A name still being typed (or
	-- typed and not saved yet) is carried over.
	local conn = Remote.changed:Connect(function()
		if (tab ~= "town" and tab ~= "account") or says() == drawn then
			return
		end
		local old = list:FindFirstChild("NameBox", true) :: TextBox?
		if old and old:IsFocused() then
			return
		end
		local words = if old and old.Text ~= drawnName then old.Text else nil
		local at = list.CanvasPosition
		show()
		list.CanvasPosition = at
		local box = list:FindFirstChild("NameBox", true) :: TextBox?
		if words and box and words ~= box.Text then
			box.Text = words
		end
	end)
	overlay.Destroying:Connect(function()
		conn:Disconnect()
	end)
	return overlay
end

-- ── How to get ... ──────────────────────────────────────────────────────────────────────────

local LABEL = { coins = "coins", parts = "parts", fuel = "fuel", bucks = "gems", level = "a higher level" }
local ICON = { coins = "$", parts = "⚙", fuel = "⛽", bucks = "💎", level = "⭐" }
local ICON_BG = { coins = { "#ffe082", "#f9a825" }, parts = { "#bcaaa4", "#6d4c41" }, fuel = { "#e53935", "#e53935" }, bucks = { "#81d4fa", "#0277bd" }, level = { "#c5e1a5", "#558b2f" } }

type Source = { icon: string, title: string, detail: string, action: { label: string, run: () -> (), disabled: boolean? }? }

-- The gem slice the daily wheel pays most from (Need.tsx WHEEL_TOP_GEMS).
local WHEEL_TOP_GEMS = 0
for _, w in wheel.WHEEL do
	if w.gems and w.gems > WHEEL_TOP_GEMS then
		WHEEL_TOP_GEMS = w.gems
	end
end

-- What the sheet says for this town now: the summary line and the ways to get more.
local function needSources(ctx: any, need: any): (string, { Source })
	local s = store.useGame.getState()
	local t = now()
	local function owned(id: string): number
		local n = 0
		for _, b in s.buildings do
			if b.def == id then
				n += 1
			end
		end
		return n
	end
	local function build(id: string): { label: string, run: () -> (), disabled: boolean? }
		local d = data.buildingDef(id)
		if store.gateLevel(s) < d.unlockLevel then
			return { label = `🔒 Level {d.unlockLevel}`, run = function() end, disabled = true }
		end
		if d.unique then
			for _, b in s.buildings do
				if b.def == id then
					return { label = "✔ Built", run = function() end, disabled = true }
				end
			end
			for _, b in (s.stored or {}) do
				if b.def == id then
					return { label = "✔ Built", run = function() end, disabled = true }
				end
			end
		end
		return { label = `Build · 🪙 {Ui.commas(d.price)}`, run = function() ctx.open("shop", id) end }
	end
	local function isJob(def: string): boolean
		local d = data.buildingDef(def)
		return d.jobSeconds ~= nil and d.kind ~= "obstacle"
	end
	local idle, ready = 0, 0
	local hasJob = false
	local jobDefs: { string } = {}
	for _, b in s.buildings do
		if isJob(b.def) then
			hasJob = true
			if not table.find(jobDefs, b.def) then
				table.insert(jobDefs, b.def)
			end
			if b.jobEndsAt == nil and data.isOpen(data.buildingDef(b.def), t) then
				idle += 1
			elseif b.jobEndsAt ~= nil and t >= b.jobEndsAt then
				ready += 1
			end
		end
	end
	-- The web store's showMe: back to the town, the bubbles of those businesses flash, and a toast.
	local function showMe(defs: { string }, text: string)
		ctx.close()
		Placement.cancel()
		Jobs.showMe(defs)
		ctx.toast(text)
	end
	local function showJobs()
		showMe(jobDefs, if ready > 0 then "Tap the flashing $ bubbles to collect." else "Tap a flashing ⛽ bubble to start a job.")
	end
	local function showParts(id: string): () -> ()
		return function()
			showMe({ id }, `Tap the flashing bubble on your {data.buildingDef(id).name} to start a parts job.`)
		end
	end
	local what = need.what
	local missing = need.missing or 0
	local summary = ""
	local sources: { Source } = {}
	if need.res == "coins" then
		summary = if missing > 0 then `You need {Ui.commas(missing)} more coins{if what then ` for {what}` else ""}.` else `You have {Ui.commas(s.coins)} coins. Here's how to earn more.`
		sources = {
			{ icon = "🏪", title = "Run jobs at your businesses", detail = `Tap the ⛽ bubble to start a job, then the $ bubble to collect. {ready} ready to collect, {idle} idle right now.`, action = { label = "Show me", run = showJobs } },
			{ icon = "🎁", title = "Open crates", detail = "Coin crates can pay big coin prizes.", action = { label = "Crates", run = function() ctx.open("crates") end } },
		}
		if hasJob and not (what and what:sub(1, 9) == "upgrading") then
			table.insert(sources, { icon = "⬆️", title = "Upgrade your businesses", detail = "Upgraded businesses pay more coins per job and finish sooner. Find them under Upgrades in the Shop.", action = { label = "Upgrades", run = function() ctx.open("shop", "upgrades") end } })
		end
		table.insert(sources, { icon = "🔍", title = "Search at Rusty's", detail = "Searches can turn up coin stashes along with cars.", action = if owned("rescue") > 0 then { label = "Rusty's", run = function() ctx.open("rescue") end } else build("rescue") })
		table.insert(sources, { icon = "🏆", title = "Win drag races", detail = `Each race costs {data.RACE_FUEL} fuel and pays a few hundred coins.`, action = { label = "Race", run = function() ctx.open("race") end } })
		table.insert(sources, { icon = "📋", title = "Finish goals", detail = "Goals pay coins, XP and sometimes gems.", action = { label = "Goals", run = function() ctx.open("goals") end } })
		table.insert(sources, { icon = "👫", title = "Help other towns", detail = "Visit a town and tap its shops to help.", action = { label = "Social", run = function() ctx.open("friends") end } })
		table.insert(sources, { icon = "🎁", title = "Daily Rewards", detail = "Come back every day: big coin gifts on Day 1 and Day 5, and streak prizes at 7, 14 and 30 days in a row.", action = { label = "Open", run = function() ctx.open("login") end } })
	elseif need.res == "parts" then
		summary = (if missing > 0 then `You need {missing} more parts{if what then ` for {what}` else ""}.` else `You have {s.parts} parts.`) .. " Parts (the ⚙ gears) come from these businesses:"
		local function partsRow(icon: string, title: string, id: string, detail: string): Source
			return { icon = icon, title = title, detail = detail, action = if owned(id) > 0 then { label = "Show me", run = showParts(id) } else build(id) }
		end
		sources = {
			{ icon = "🔧", title = "Rusty's Rescue searches", detail = if owned("rescue") > 0 then "Searches turn up parts, and you can scrap cars in storage for 3 to 12 parts." else "Build Rusty's to search for cars and parts.", action = if owned("rescue") > 0 then { label = "Rusty's", run = function() ctx.open("rescue") end } else build("rescue") },
			partsRow("🛞", "Tire Shop · 6 parts per job (level 2)", "tires", `You have {owned("tires")}. Build more for more parts.`),
			partsRow("🛢", "Lube & Go · 8 parts per job (level 4)", "lube", `You have {owned("lube")}.`),
			partsRow("📦", "Parts Depot · 15 parts per job (level 5)", "parts", `You have {owned("parts")}.`),
			partsRow("🏁", "Tuner Shop · 25 parts per job (level 7)", "tuner", `You have {owned("tuner")}.`),
			{ icon = "📅", title = "Daily bonus day 4", detail = "+5 parts on the fourth day of your streak." },
		}
	elseif need.res == "fuel" then
		local cap = store.fuelCap(s)
		local nextIn = if s.fuel >= cap then nil else math.max(0, TownFuel.regenSeconds(s) - math.floor((t - s.fuelUpdatedAt) / 1000))
		summary = if missing > 0 then `You need {missing} more fuel{if what then ` for {what}` else ""}. You have {s.fuel}/{cap}.` else `You have {s.fuel}/{cap} fuel.`
		local refill = data.refillBucks(cap - s.fuel)
		local step = data.nextFuelStep(s.level)
		sources = {
			{ icon = "⛽", title = `Fill up with gems · 💎 {refill}`, detail = if s.fuel >= cap then "Your tank is full." else `Fill your tank to {cap} right now. You have {Ui.commas(s.bucks)} gems.`, action = { label = `Fill up · 💎 {refill}`, disabled = s.fuel >= cap, run = function()
				Remote.act("refillFuel")
			end } },
			{ icon = "⏱️", title = `Wait for a refill, {TownFuel.rateText(TownFuel.perMin(s))}⛽/min`, detail = if nextIn == nil then "Your tank is full." else `Next one in {Ui.clock(nextIn)}.` },
			{ icon = "⛽", title = "Build a Gas Station", detail = `Each one adds +10 to your max fuel, and upgrading your best one refills fuel faster. You have {owned("gas")}.`, action = build("gas") },
		}
		local shops = TownFuel.shops(s)
		local toGo = TownFuel.shopsToGo(shops)
		local extra = TownFuel.rateText(TownFuel.shopBonus(shops))
		table.insert(sources, {
			icon = "🏪",
			title = `More shops, now +{extra}⛽/min`,
			detail = if toGo then `Build {toGo} more for +{TownFuel.SHOPS_STEP}. Up to {TownFuel.SHOPS_SAME} of the same shop count.` else "Your town is big enough for the most.",
			action = if toGo then { label = "Shop", run = function() ctx.open("shop") end } else nil,
		})
		if owned("house") > 0 then
			table.insert(sources, { icon = "🏡", title = "Upgrade your homes", detail = "Every home level adds +1 to your max fuel. Find them under Upgrades in the Shop.", action = { label = "Upgrades", run = function() ctx.open("shop", "upgrades") end } })
		end
		table.insert(sources, { icon = "⭐", title = "Level up", detail = "Refills your tank and raises the max." .. (if step then ` {TownFuel.rateText(TownFuel.perMin(s) - data.fuelPerMin(s.level) + step.perMin)}⛽/min at level {step.level}.` else "") })
		table.insert(sources, { icon = "📅", title = "Daily bonus day 3", detail = "+5 fuel on the third day of your streak." })
	elseif need.res == "bucks" then
		summary = if missing > 0 then `You need {missing} more gems{if what then ` for {what}` else ""}.` else `You have {Ui.commas(s.bucks)} gems.`
		sources = {}
		-- The Store's gem packs, first, for everyone past the tutorial (as the HUD's STORE button).
		if (s.tutorial or 0) >= 99 then
			table.insert(sources, { icon = "💎", title = "Buy gems", detail = "Gem packs in the Store. Bigger packs give bonus coins and parts.", action = { label = "Store", run = function() ctx.open("bank") end } })
		end
		table.insert(sources, { icon = "⭐", title = "Level up", detail = `Every new level gives +{data.LEVEL_GEMS} gems.` })
		table.insert(sources, { icon = "📋", title = "Finish goals", detail = "Bigger goals pay gems.", action = { label = "Goals", run = function() ctx.open("goals") end } })
		table.insert(sources, { icon = "🎡", title = "Spin the daily wheel", detail = `Gem slices pay up to {WHEEL_TOP_GEMS} gems.` })
	else
		local toGo = data.xpToNext(s.level) - s.xp
		summary = `{what or "This"} unlocks at level {missing}. You're level {s.level}, {Ui.commas(toGo)} XP from level {s.level + 1}.`
		sources = {
			{ icon = "🏪", title = "Collect from businesses", detail = "Every job you collect gives XP.", action = { label = "Show me", run = showJobs } },
			{ icon = "🏗", title = "Build and buy", detail = "New buildings, cars and upgrades all give XP.", action = { label = "Shop", run = function() ctx.open("shop") end } },
			{ icon = "🏆", title = "Race", detail = `Wins give {Ui.commas(data.xpGain(s.level, data.raceXp(true, s.level)))} XP.`, action = { label = "Race", run = function() ctx.open("race") end } },
			{ icon = "📋", title = "Goals", detail = "Goals give big XP rewards.", action = { label = "Goals", run = function() ctx.open("goals") end } },
		}
	end
	return summary, sources
end

-- The sheet's words as they stand, so it's only drawn again when something it says changed.
local function needKey(summary: string, sources: { Source }): string
	local parts = { summary }
	for _, src in sources do
		local a = src.action
		table.insert(parts, `{src.title}|{src.detail}|{if a then a.label .. tostring(a.disabled) else ""}`)
	end
	return table.concat(parts, "\n")
end

function Menu.need(ctx: any, need: any?): Instance?
	if not need or not LABEL[need.res] then
		return nil
	end
	local overlay, sheet, body = Ui.panel(ctx.gui, `How to get {LABEL[need.res]}`, { width = W, keepWidth = true, onClose = ctx.close })
	local limit = (sheet.Parent :: Instance):FindFirstChildOfClass("UISizeConstraint") :: UISizeConstraint
	local list = column(body, 0)
	local drawn = ""
	-- Drawn again as the town changes and the clock runs (the refill countdown, jobs coming ready),
	-- as the web's sheet follows the store and the clock.
	local function draw()
		local summary, sources = needSources(ctx, need)
		local key = needKey(summary, sources)
		if key == drawn then
			return
		end
		drawn = key
		clear(list)
		local h = 0
		-- The head: the resource's icon and what's short.
		local headH = 64
		h += headH + GAP
		local head = Ui.new("Frame", { Name = "NeedHead", LayoutOrder = 0, Size = UDim2.new(1, 0, 0, headH), BackgroundTransparency = 1, Parent = list })
		local bg = ICON_BG[need.res]
		local ico = Ui.new("Frame", { Position = UDim2.new(0, 0, 0.5, -30), Size = UDim2.fromOffset(60, 60), BackgroundColor3 = Ui.WHITE, Parent = head }, {
			if need.res == "fuel" then Ui.corner(10) else Ui.round(),
			Ui.gradient(bg[1], bg[2]),
		})
		if need.res == "coins" then
			Icons.draw("coin", ico, 60)
		else
			Ui.text({ Text = ICON[need.res], TextSize = 32, Size = UDim2.fromScale(1, 1), Parent = ico })
		end
		Ui.text({ Text = summary, TextSize = 21, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true, Position = UDim2.fromOffset(74, 0), Size = UDim2.new(1, -74, 1, 0), Parent = head })
		for i, src in sources do
			-- The button sized to its words, and the words beside it wrapped to what's left.
			local bw = if src.action then math.clamp(math.ceil(Ui.textWidth(src.action.label, 19)) + 30, 84, 180) else 0
			local textW = if src.action then -(66 + bw + 24) else -76
			local room = W - 28 + textW
			local lines = math.ceil(Ui.textWidth(src.detail, 17) / (room - 8))
			local rh = math.max(76, 36 + math.max(1, lines) * 22 + 12)
			h += rh + 8
			local r = Ui.new("Frame", { Name = "Source", LayoutOrder = i, Size = UDim2.new(1, 0, 0, rh), BackgroundColor3 = Ui.WHITE, Parent = list }, {
				Ui.corner(16),
				Ui.stroke(3, Ui.EDGE),
			})
			Ui.text({ Text = src.icon, TextSize = 34, Position = UDim2.new(0, 12, 0.5, -22), Size = UDim2.fromOffset(44, 44), Parent = r })
			Ui.text({ Text = src.title, TextSize = 20, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(66, 8), Size = UDim2.new(1, textW, 0, 26), Parent = r })
			Ui.text({ Text = src.detail, Body = true, Weight = "heavy", TextSize = 17, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, TextWrapped = true, Position = UDim2.fromOffset(66, 36), Size = UDim2.new(1, textW, 1, -40), Parent = r })
			local a = src.action
			if a then
				Ui.buy({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, -1), Size = UDim2.fromOffset(bw, 48), Parent = r }, a.label, if a.disabled then "grey" else "green", if a.disabled then nil else a.run, 19)
			end
		end
		(list:FindFirstChildOfClass("UIListLayout") :: UIListLayout).Padding = UDim.new(0, 8)
		limit.MaxSize = Vector2.new(W, 61 + 10 + h + 24)
	end
	draw()
	local conn = Remote.changed:Connect(draw)
	task.spawn(function()
		while overlay.Parent do
			task.wait(1)
			if overlay.Parent then
				draw()
			end
		end
		conn:Disconnect()
	end)
	return overlay
end

return Menu
