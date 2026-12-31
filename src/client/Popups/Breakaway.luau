--!strict
-- What the Breakaway's chase shows on the screen (client/Breakaway runs it; shared/Breakaway has the
-- rules), top centre in the HUD's stack (client/RacewayHud.layout):
--   BreakawayBar   the fuel left in its tank and your five chain links; in its seat, how long you've held it
--   BreakawayWord  one big word under it: KEEP UP!
--   BreakawayLink  the card for a link won: the link, what it paid, how many to go
-- and the LEAP IN button beside the car.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local B = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Breakaway")) :: any
local Ui = require(script.Parent.Parent.Ui) :: any
local Icons = require(script.Parent.Parent.Icons) :: any
local Motion = require(script.Parent.Parent.Motion) :: any
local RacewayHud = require(script.Parent.Parent.RacewayHud) :: any

local Hud = {}

Hud.W, Hud.H = 400, 98
local INK = Color3.fromHex("#0e1730")
local GOLD = Color3.fromHex("#ffc928")
local EMPTY = Color3.fromHex("#4d5f84")
local WELL = Color3.fromHex("#0b1226")
local RED = Color3.fromHex("#ff5a4a")

local function root(): Instance?
	local pg = Players.LocalPlayer:FindFirstChild("PlayerGui")
	local hud = pg and pg:FindFirstChild("Cartopia")
	return hud and hud:FindFirstChild("Root")
end

-- One link of its chain, h high, gold when it's theirs: a rounded ring with a dark edge either side.
function Hud.link(parent: Instance, h: number, on: boolean, z: number): Frame
	local w = math.floor(h * 1.75 + 0.5)
	local t = math.max(2, h * 0.2) -- the ring's own thickness
	local box = Ui.new("Frame", { Name = "Link", Size = UDim2.fromOffset(w, h), BackgroundTransparency = 1, ZIndex = z, Parent = parent })
	local function ring(name: string, thick: number, color: Color3, at: number): Frame
		-- (A UIStroke lies outside its frame: drawn in from the edge by its thickness.)
		return Ui.new("Frame", { Name = name, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(w - 2 * (t + 2), h - 2 * (t + 2)), BackgroundTransparency = 1, ZIndex = at, Parent = box }, { Ui.round(), Ui.stroke(thick, color) })
	end
	ring("Edge", t + 2, INK, z)
	ring("Ring", t, if on then GOLD else EMPTY, z + 1)
	Ui.new("Frame", { Name = "Hole", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(w - 2 * (t + 2), h - 2 * (t + 2)), BackgroundTransparency = 1, ZIndex = z + 2, Parent = box }, { Ui.round(), Ui.stroke(1, INK, 0.35) })
	return box
end

function Hud.paintLink(box: Frame, on: boolean)
	local ring = box:FindFirstChild("Ring")
	local s = ring and ring:FindFirstChildOfClass("UIStroke")
	if s then
		s.Color = if on then GOLD else EMPTY
	end
end

-- Five of them in a row, each whole with room beside it, middle at (0.5, y). (Kegan, 2026-12-29: hooked
-- through each other they read as a card overlapping itself.)
function Hud.links(parent: Instance, h: number, y: number, have: { boolean }, z: number): { Frame }
	local w = math.floor(h * 1.75 + 0.5)
	local gap = math.floor(h * 0.3 + 0.5)
	local row = Ui.new("Frame", { Name = "Links", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, y), Size = UDim2.fromOffset(w * 5 + gap * 4, h), BackgroundTransparency = 1, ZIndex = z, Parent = parent })
	local out = {}
	for k = 1, #B.PLACES do
		local l = Hud.link(row, h, have[k] == true, z)
		l.Position = UDim2.fromOffset((k - 1) * (w + gap), 0)
		out[k] = l
	end
	return out
end

-- How many they have, as a row filled from the left (which place each came from is the map's to say).
function Hud.filled(n: number): { boolean }
	local out = {}
	for k = 1, #B.PLACES do
		out[k] = k <= n
	end
	return out
end

type Bar = { card: Frame, fill: Frame, grad: UIGradient, icon: Frame, links: { Frame }, word: TextLabel, mode: string, n: number }
local bar: Bar? = nil

local function icon(holder: Frame, kind: string)
	holder:ClearAllChildren()
	local pic = Icons.picture(kind, holder, 40)
	pic.ZIndex = 23
end

local FUEL = ColorSequence.new(Color3.fromHex("#ffd34a"), Color3.fromHex("#ff8a1e"))
local HELD = ColorSequence.new(Color3.fromHex("#8dff6a"), Color3.fromHex("#35c24a"))

-- The bar and its word. share: how full (0 to 1). mode: "fuel" | "hold". alarm: the word in red.
function Hud.show(mode: string, share: number, n: number, word: string, alarm: boolean?)
	local r = root()
	if not r then
		return
	end
	local b = bar
	if not b or b.card.Parent ~= r then
		Hud.hide()
		local shadow, face = Ui.shadowed({ Name = "BreakawayBar", ZIndex = 20, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 124), Size = UDim2.fromOffset(Hud.W, Hud.H), Parent = r }, { radius = 22, stroke = 2.5, drop = 4, colors = "navy" })
		local holder = Ui.new("Frame", { Name = "Can", Position = UDim2.fromOffset(16, 11), Size = UDim2.fromOffset(40, 40), BackgroundTransparency = 1, ZIndex = 22, Parent = face })
		local well = Ui.new("Frame", { Name = "Tank", Position = UDim2.fromOffset(68, 17), Size = UDim2.new(1, -68 - 18, 0, 28), BackgroundColor3 = WELL, ZIndex = 21, Parent = face }, { Ui.round(), Ui.stroke(2, INK) })
		local fill = Ui.barFill(Ui.new("Frame", { Name = "Fill", Size = UDim2.new(share, 0, 1, 0), BackgroundColor3 = Ui.WHITE, ZIndex = 22, Parent = well }, { Ui.round() }), 28)
		local grad = Instance.new("UIGradient")
		grad.Rotation = 90
		grad.Parent = fill
		local links = Hud.links(face, 24, 61, Hud.filled(n), 21)
		local text = Ui.text({ Name = "BreakawayWord", Text = "", TextSize = 34, Stroke = 3, ZIndex = 20, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 230), Size = UDim2.fromOffset(460, 40), Parent = r })
		b = { card = shadow, fill = fill, grad = grad, icon = holder, links = links, word = text, mode = "", n = n }
		bar = b
		RacewayHud.layout()
		Motion.pop(shadow)
	end
	local c = b :: Bar
	if c.mode ~= mode then
		c.mode = mode
		icon(c.icon, if mode == "hold" then "car" else "fuel")
		c.grad.Color = if mode == "hold" then HELD else FUEL
	end
	if c.n ~= n then
		c.n = n
		for k, l in c.links do
			Hud.paintLink(l, k <= n)
		end
	end
	TweenService:Create(c.fill, TweenInfo.new(0.22, Enum.EasingStyle.Linear), { Size = UDim2.new(math.clamp(share, 0, 1), 0, 1, 0) }):Play()
	if c.word.Text ~= word then
		c.word.Text = word
		c.word.TextSize = Ui.fitSize(Ui.translate(word), 34, 440, 20)
	end
	c.word.TextColor3 = if alarm then RED else Ui.WHITE
end

-- A card going: what's under it only moves up once it's gone, never over it as it shrinks.
local function leave(card: GuiObject)
	card.Destroying:Once(function()
		task.defer(RacewayHud.layout)
	end)
	Motion.out(card)
end

-- (now: something else takes its place at once.)
function Hud.hide(now: boolean?)
	local b = bar
	if b then
		bar = nil
		b.word:Destroy()
		if now then
			b.card:Destroy()
			RacewayHud.layout()
		else
			leave(b.card)
		end
	end
end

-- ---- A link won ------------------------------------------------------------------------------------

-- The card: CHAIN LINK!, the five with the new one dropping in, what it paid, what's next.
function Hud.won(n: number): Frame?
	local r = root()
	if not r then
		return nil
	end
	Hud.hide(true)
	local old = r:FindFirstChild("BreakawayLink")
	if old then
		old:Destroy()
	end
	local W, H = 400, 190
	local shadow, face = Ui.shadowed({ Name = "BreakawayLink", ZIndex = 24, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 124), Size = UDim2.fromOffset(W, H), Parent = r }, { radius = 22, stroke = 2.5, drop = 4, colors = "navy" })
	Ui.text({ Name = "Title", Text = "CHAIN LINK!", TextSize = 34, Stroke = 3, TextColor3 = GOLD, Position = UDim2.fromOffset(0, 12), Size = UDim2.new(1, 0, 0, 38), ZIndex = 26, Parent = face })
	local links = Hud.links(face, 34, 58, Hud.filled(n - 1), 26)
	local new = links[math.clamp(n, 1, #links)]
	-- What it paid: the coin and the gem with their numbers, the pair centred.
	local coins, gems = "15,000", "150"
	local size, pic, near, apart = 28, 30, 8, 26
	local cw, gw = Ui.textWidth(coins, size), Ui.textWidth(gems, size)
	local whole = pic + near + cw + apart + pic + near + gw
	local row = Ui.new("Frame", { Name = "Paid", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 104), Size = UDim2.fromOffset(whole, 34), BackgroundTransparency = 1, ZIndex = 26, Parent = face })
	local function paid(x: number, kind: string, text: string, w: number)
		local p = Icons.picture(kind, row, pic)
		p.ZIndex = 27
		p.Position = UDim2.fromOffset(x, 2)
		Ui.text({ Text = text, TextSize = size, Stroke = 2.5, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(x + pic + near, 0), Size = UDim2.fromOffset(w + 4, 34), ZIndex = 27, Parent = row })
	end
	paid(0, "coin", coins, cw)
	paid(pic + near + cw + apart, "bucks", gems, gw)
	Ui.text({ Name = "Next", Text = if n >= #B.PLACES then "Next chase, leap into its seat!" else `{#B.PLACES - n} to go, one a day`, TextSize = 20, Body = true, Weight = "heavy", Position = UDim2.fromOffset(12, 148), Size = UDim2.new(1, -24, 0, 26), ZIndex = 26, Parent = face })
	RacewayHud.layout()
	Motion.pop(shadow)
	task.delay(0.55, function()
		if new and new.Parent then
			Hud.paintLink(new, true)
			Motion.pop(new)
		end
	end)
	task.delay(6, function()
		if shadow.Parent and shadow.Name == "BreakawayLink" then
			leave(shadow)
		end
	end)
	return shadow
end

-- Taken down (the next chase is on: its bar goes there).
function Hud.dropWon()
	local r = root()
	local card = r and r:FindFirstChild("BreakawayLink")
	if card then
		card:Destroy()
		RacewayHud.layout()
	end
end

-- ---- The leap --------------------------------------------------------------------------------------

local button: Frame? = nil

-- LEAP IN, at (x, y) of the screen (0 to 1), kept off its edges and the driving buttons; nil: gone.
function Hud.leap(x: number?, y: number?, onLeap: () -> ())
	local r = root()
	if not x or not y or not r then
		if button then
			button:Destroy()
			button = nil
		end
		return
	end
	if not button or button.Parent ~= r then
		if button then
			button:Destroy()
		end
		local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
		local pad = UserInputService.GamepadEnabled and not UserInputService.KeyboardEnabled
		local size = 30
		local wide = Ui.textWidth("LEAP IN", size)
		-- (12 in, the key's 44, 12, the words, 20 out.)
		local W, H = 12 + 44 + 12 + wide + 20, 64
		local shadow, face = Ui.button({ Name = "BreakawayLeap", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, y), Size = UDim2.fromOffset(W, H), ZIndex = 30, Parent = r }, "green", onLeap, { radius = 18, stroke = 2.5, drop = 5 })
		local key = Ui.new("Frame", { Name = "Key", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 12, 0.5, 0), Size = UDim2.fromOffset(44, 44), BackgroundColor3 = Ui.WHITE, ZIndex = 32, Parent = face }, { Ui.corner(11), Ui.stroke(2, Ui.LINE) })
		if touch then
			Ui.glyph(key, "👆", 28, 33)
		else
			Ui.text({ Text = if pad then "X" else "E", TextSize = 28, TextColor3 = Ui.LINE, StrokeTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 33, Parent = key })
		end
		Ui.text({ Name = "Word", Text = "LEAP IN", TextSize = size, Stroke = 2.5, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.new(0, 68, 0, 0), Size = UDim2.new(0, wide + 4, 1, 0), ZIndex = 32, Parent = face })
		button = shadow
		Motion.pop(shadow)
	end
	-- (Never up over the word: under its foot, with half the button's own height and a gap.)
	local top = 0.4
	local tall = (r :: any).Size.Y.Offset
	if bar and tall > 0 then
		local w = bar.word
		top = math.max(top, (w.Position.Y.Offset + (1 - w.AnchorPoint.Y) * w.Size.Y.Offset + 32 + 12) / tall)
	end
	-- (Nor over a message under that.)
	local toasts, whole = r:FindFirstChild("Toasts"), (r :: any).AbsoluteSize.Y
	if toasts and whole > 0 and tall > 0 then
		for _, t in toasts:GetChildren() do
			if t:IsA("GuiObject") and t.Visible then
				top = math.max(top, (t.AbsolutePosition.Y + t.AbsoluteSize.Y - (r :: any).AbsolutePosition.Y) / whole + (32 + 20) / tall)
			end
		end
	end
	(button :: Frame).Position = UDim2.fromScale(math.clamp(x, 0.3, 0.7), math.clamp(y, top, math.max(top, 0.56)))
end

return Hud
