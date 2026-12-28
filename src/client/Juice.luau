--!strict
-- Reward feel: the little celebrations when something is earned. Screen effects drawn in their own
-- ScreenGui over everything (confetti, coin and gem bursts, twinkling sparkles, "+120" numbers),
-- and a 3D sparkle burst in the world (a building that just paid, the player's own car or avatar).
--
--   Juice.confetti(at?, { count?, power?, colors? })  -- paper bursting up from a point and fluttering down
--   Juice.coins(at, "coins" | "bucks" | "parts", n)   -- coins (gems, parts) bursting out and falling
--   Juice.sparkles(gui, { count?, color?, spread? })  -- star twinkles round a button or counter
--   Juice.floatText(gui, "+120", color?)              -- a number rising from a counter
--   Juice.gain(pill, label, res, amount)              -- all of the above, sized to what was earned
--   Juice.world(position, { color?, big? })           -- a 3D sparkle burst and ring at a spot
--   Juice.celebrate(strength)                         -- a full-screen shower (level up, rare win)
--
-- Cheap by design: every flying piece is one GuiObject moved by a single shared RenderStepped
-- loop (no tween per piece), and the loop stops once nothing is flying. How much is drawn follows
-- the device: fewer pieces on phones, the Saver graphics setting or a slow frame rate, and none
-- with Reduce Motion on (the counters still update, the sounds still play).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")

local Ui = require(script.Parent.Ui)
local Icons = require(script.Parent.Icons)
local UIMotion = require(script.Parent.UIMotion)
local Glide = require(script.Parent.Glide)
-- The popper's crack and the twinkle (quiet: true leaves them out, as when a sound already plays).
local Sfx = require(script.Parent:WaitForChild("Sounds"):WaitForChild("Sfx")) :: any

local Juice = {}

-- Cartopia's paper colours: the HUD's gold, red, blue and green, with pink, purple and white.
Juice.COLORS = { "#ffca28", "#ff5252", "#42a5f5", "#66bb6a", "#ec407a", "#ab47bc", "#ffffff", "#ff9800" }
Juice.GOLD = Color3.fromHex("#ffd54f")
-- The most pieces flying at once, before the device's share (budget) is taken.
Juice.MAX_LIVE = 160
local GRAVITY = 1150 -- pixels a second, a second

local player = Players.LocalPlayer

-- ── How much to draw ───────────────────────────────────────────────────────────────────────────

-- A slow device's frame time, smoothed (measured while things fly, and by a light probe).
local frameDt = 1 / 60

local function reduced(): boolean
	local pick = player and player:GetAttribute("ReduceMotion")
	if type(pick) == "boolean" then
		return pick
	end
	local ok, on = pcall(function()
		return GuiService.ReducedMotionEnabled
	end)
	return ok and on == true
end
Juice.reduced = reduced

local function viewport(): Vector2
	local cam = workspace.CurrentCamera
	local v = if cam then cam.ViewportSize else Vector2.new(1280, 800)
	return if v.X > 2 and v.Y > 2 then v else Vector2.new(1280, 800)
end

-- 0..1: the share of a full effect this device draws.
function Juice.budget(): number
	if reduced() then
		return 0
	end
	local m = 1
	if player and player:GetAttribute("Graphics") == "saver" then
		m *= 0.45
	end
	local v = viewport()
	if math.min(v.X, v.Y) < 500 then
		m *= 0.65
	end
	-- Under ~40 FPS, half as much; under ~25, a quarter.
	if frameDt > 1 / 25 then
		m *= 0.25
	elseif frameDt > 1 / 40 then
		m *= 0.5
	end
	return m
end

local function scaled(n: number): number
	return math.floor(n * Juice.budget() + 0.5)
end

-- ── The layer ──────────────────────────────────────────────────────────────────────────────────

local layer: ScreenGui? = nil
local function gui(): ScreenGui?
	if layer and layer.Parent then
		return layer
	end
	local pg = player and player:FindFirstChild("PlayerGui")
	if not pg then
		return nil
	end
	-- Over the HUD, menus and pop-ups (they sit at 0-60), under the screenshot mode and FPS counter.
	layer = Ui.new("ScreenGui", { Name = "Juice", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 70, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = pg })
	return layer
end

-- The middle of a GuiObject in this layer's pixels (it ignores the top bar; most screens don't).
function Juice.centerOf(g: GuiObject): Vector2?
	local ok, at = pcall(function()
		return g.AbsolutePosition + g.AbsoluteSize / 2
	end)
	if not ok or (at :: Vector2).Magnitude < 1 then
		return nil
	end
	local sg = g:FindFirstAncestorOfClass("ScreenGui")
	if sg and not sg.IgnoreGuiInset then
		at += GuiService:GetGuiInset()
	end
	return at
end

-- ── The shared mover ───────────────────────────────────────────────────────────────────────────

type Piece = {
	g: GuiObject,
	p: Vector2,
	v: Vector2,
	rot: number,
	spin: number,
	age: number,
	life: number,
	drag: number,
	grav: number,
	flutter: number,
	phase: number,
	fade: number, -- when (share of life) it starts to fade
}

local live: { Piece } = {}
local conn: RBXScriptConnection? = nil

local function step(dt: number)
	frameDt += (math.min(dt, 0.25) - frameDt) * 0.08
	-- (A slow frame carries on from where it was, never a leap.)
	dt = math.min(dt, 1 / 20)
	local ok, size = pcall(function()
		return (layer :: ScreenGui).AbsoluteSize
	end)
	if not ok or size.X < 2 or size.Y < 2 then
		size = viewport()
	end
	local i = 1
	while i <= #live do
		local q = live[i]
		q.age += dt
		if q.age >= q.life or not q.g.Parent then
			q.g:Destroy()
			live[i] = live[#live]
			live[#live] = nil
			continue
		end
		q.v = Vector2.new(q.v.X * (1 - q.drag * dt), q.v.Y * (1 - q.drag * dt) + q.grav * dt)
		q.p += q.v * dt
		q.rot += q.spin * dt
		local sway = if q.flutter > 0 then math.sin(q.age * 9 + q.phase) * q.flutter else 0
		q.g.Rotation = q.rot
		Glide.put(q.g, q.p.X + sway, q.p.Y, size)
		local k = q.age / q.life
		if k > q.fade then
			local a = (k - q.fade) / (1 - q.fade)
			if q.g:IsA("ImageLabel") then
				(q.g :: ImageLabel).ImageTransparency = a
			elseif q.g:IsA("TextLabel") then
				(q.g :: TextLabel).TextTransparency = a
			elseif q.g.Name == "Confetti" then
				q.g.BackgroundTransparency = a
			end
		end
		i += 1
	end
	if #live == 0 and conn then
		conn:Disconnect()
		conn = nil
	end
end

-- Moves everything flying on by dt seconds (the emulator's pictures, which have no frames).
function Juice.advance(dt: number)
	step(dt)
end

local function add(q: Piece)
	if #live >= Juice.MAX_LIVE then
		q.g:Destroy()
		return
	end
	table.insert(live, q)
	if not conn then
		conn = RunService.RenderStepped:Connect(step)
	end
end

local rng = Random.new()

-- ── Confetti ───────────────────────────────────────────────────────────────────────────────────

export type ConfettiOpts = { count: number?, power: number?, colors: { string }?, spread: number?, angle: number?, quiet: boolean? }

-- Paper bursting up from `at` (screen pixels; default: the bottom middle) and fluttering down.
function Juice.confetti(at: Vector2?, opts: ConfettiOpts?)
	local o = opts or {}
	local n = scaled(o.count or 40)
	local root = gui()
	if not o.quiet then
		pcall(Sfx.confetti)
	end
	if n <= 0 or not root then
		return
	end
	local v = viewport()
	local from = at or Vector2.new(v.X / 2, v.Y * 0.62)
	local power = (o.power or 1) * math.clamp(v.Y / 800, 0.6, 1.4)
	local colors = o.colors or Juice.COLORS
	local spread = o.spread or 1
	for _ = 1, n do
		local w = rng:NextInteger(7, 13)
		local round = rng:NextNumber() < 0.25
		local bit = Ui.new("Frame", {
			Name = "Confetti",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(w, if round then w else math.floor(w * rng:NextNumber(0.45, 0.7))),
			BackgroundColor3 = Color3.fromHex(colors[rng:NextInteger(1, #colors)]),
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(from.X, from.Y),
			Parent = root,
		})
		if round then
			Ui.round().Parent = bit
		end
		-- Up and out in a fan, most of it straight up.
		local a = (o.angle or -math.pi / 2) + rng:NextNumber(-0.75, 0.75) * spread
		local speed = rng:NextNumber(520, 980) * power
		add({
			g = bit,
			p = from + Vector2.new(rng:NextNumber(-14, 14), rng:NextNumber(-8, 8)),
			v = Vector2.new(math.cos(a) * speed, math.sin(a) * speed),
			rot = rng:NextNumber(0, 360),
			spin = rng:NextNumber(-540, 540),
			age = 0,
			life = rng:NextNumber(1.6, 2.4),
			drag = 1.7,
			grav = GRAVITY * 0.55,
			flutter = rng:NextNumber(4, 12),
			phase = rng:NextNumber(0, 6.28),
			fade = 0.7,
		})
	end
end

-- A big shower across the whole screen: two side cannons and paper falling from the top.
-- strength 1 = a level up, 2 = a rare win, 3 = the rarest.
function Juice.celebrate(strength: number?)
	local k = math.clamp(strength or 1, 1, 3)
	local v = viewport()
	-- (The cannons fire up and in, towards the middle of the screen.)
	Juice.confetti(Vector2.new(v.X * 0.06, v.Y * 0.98), { count = 30 * k, power = 1.45, spread = 0.4, angle = -math.pi / 2 + 0.5 })
	Juice.confetti(Vector2.new(v.X * 0.94, v.Y * 0.98), { count = 30 * k, power = 1.45, spread = 0.4, angle = -math.pi / 2 - 0.5 })
	local root = gui()
	local n = scaled(24 * k)
	if not root then
		return
	end
	for _ = 1, n do
		local w = rng:NextInteger(7, 12)
		local bit = Ui.new("Frame", {
			Name = "Confetti",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(w, math.floor(w * 0.55)),
			BackgroundColor3 = Color3.fromHex(Juice.COLORS[rng:NextInteger(1, #Juice.COLORS)]),
			BorderSizePixel = 0,
			Parent = root,
		})
		add({
			g = bit,
			p = Vector2.new(rng:NextNumber(0, v.X), rng:NextNumber(-80, -10)),
			v = Vector2.new(rng:NextNumber(-40, 40), rng:NextNumber(80, 220)),
			rot = rng:NextNumber(0, 360),
			spin = rng:NextNumber(-360, 360),
			age = 0,
			life = rng:NextNumber(2.2, 3.2),
			drag = 0.6,
			grav = 160,
			flutter = rng:NextNumber(8, 18),
			phase = rng:NextNumber(0, 6.28),
			fade = 0.75,
		})
	end
end

-- ── Coin bursts ────────────────────────────────────────────────────────────────────────────────

-- n coins (gems, parts) popping out of `at` and tumbling down past it, fading as they fall.
-- scale: how big against the HUD at full size (the counters pass theirs; phones draw it smaller).
function Juice.coins(at: Vector2, res: string, n: number, scale: number?)
	local count = scaled(n)
	local root = gui()
	if count <= 0 or not root then
		return
	end
	local kind = if res == "bucks" then "bucks" elseif res == "parts" then "parts" else "coin"
	for i = 1, count do
		local size = math.floor(rng:NextInteger(18, 26) * (scale or 1) + 0.5)
		-- One picture from the baked icon sheet (the mover fades it).
		local pic = Icons.picture(kind, root, size)
		pic.Name = "Coin"
		pic.AnchorPoint = Vector2.new(0.5, 0.5)
		pic.Position = UDim2.fromOffset(at.X, at.Y)
		local a = -math.pi / 2 + rng:NextNumber(-1.1, 1.1)
		local speed = rng:NextNumber(260, 520)
		task.delay((i - 1) * 0.02, function()
			if not pic.Parent then
				return
			end
			add({
				g = pic,
				p = at,
				v = Vector2.new(math.cos(a) * speed, math.sin(a) * speed),
				rot = rng:NextNumber(-20, 20),
				spin = rng:NextNumber(-200, 200),
				age = 0,
				life = rng:NextNumber(0.8, 1.15),
				drag = 1.2,
				grav = GRAVITY,
				flutter = 0,
				phase = 0,
				fade = 0.55,
			})
		end)
	end
end

-- ── Sparkles ───────────────────────────────────────────────────────────────────────────────────

-- One four-point twinkle: two crossed bars fading at their ends, popping in and out.
local BAR_FADE = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.5, 0),
	NumberSequenceKeypoint.new(1, 1),
})

local function twinkle(root: Instance, at: Vector2, size: number, color: Color3, delay: number)
	local star = Ui.new("Frame", { Name = "Sparkle", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(at.X, at.Y), Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1, Parent = root })
	local scale = Ui.new("UIScale", { Scale = 0, Parent = star })
	for r = 0, 1 do
		Ui.new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = if r == 0 then UDim2.new(1, 0, 0, math.max(2, size // 7)) else UDim2.new(0, math.max(2, size // 7), 1, 0),
			BackgroundColor3 = color,
			BorderSizePixel = 0,
			Parent = star,
		}, {
			Ui.new("UIGradient", { Transparency = BAR_FADE, Rotation = r * 90 }),
		})
	end
	-- A soft round glow in the middle.
	Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.32, 0.32), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, Parent = star }, { Ui.round() })
	task.delay(delay, function()
		if not star.Parent then
			return
		end
		TweenService:Create(scale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		TweenService:Create(star, TweenInfo.new(0.5, Enum.EasingStyle.Linear), { Rotation = 90 }):Play()
		task.wait(0.26)
		if star.Parent then
			TweenService:Create(scale, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0 }):Play()
		end
	end)
	task.delay(delay + 0.6, function()
		star:Destroy()
	end)
end

export type SparkleOpts = { count: number?, color: Color3?, spread: number?, size: number?, quiet: boolean? }

-- Star twinkles round a button or counter (or a screen point).
function Juice.sparkles(target: GuiObject | Vector2, opts: SparkleOpts?)
	local o = opts or {}
	local root = gui()
	if not root then
		return
	end
	if not o.quiet then
		pcall(Sfx.sparkle)
	end
	-- Reduce Motion still gets a couple, standing still and fading (no flying, no flashing).
	local n = if reduced() then 0 else math.max(2, scaled(o.count or 6))
	if n <= 0 then
		return
	end
	local at: Vector2?
	local half = Vector2.new(30, 16)
	if typeof(target) == "Vector2" then
		at = target
	else
		at = Juice.centerOf(target :: GuiObject)
		local ok, size = pcall(function()
			return (target :: GuiObject).AbsoluteSize / 2
		end)
		if ok then
			half = size
		end
	end
	if not at then
		return
	end
	local spread = o.spread or 1
	for i = 1, n do
		-- Round the edge of the box, a little outside it.
		local a = rng:NextNumber(0, math.pi * 2)
		local p = at + Vector2.new(math.cos(a) * (half.X + rng:NextNumber(2, 12)) * spread, math.sin(a) * (half.Y + rng:NextNumber(2, 10)) * spread)
		twinkle(root, p, (o.size or 18) * rng:NextNumber(0.7, 1.25), o.color or Juice.GOLD, (i - 1) * 0.06)
	end
end

-- ── Numbers ────────────────────────────────────────────────────────────────────────────────────

-- "+120" rising from a counter and fading.
-- size: the text size in screen pixels (22 by default; the HUD's counters pass theirs, scaled).
function Juice.floatText(target: GuiObject | Vector2, text: string, color: Color3?, textSize: number?)
	local root = gui()
	if not root then
		return
	end
	local at: Vector2?
	if typeof(target) == "Vector2" then
		at = target
	else
		local c = Juice.centerOf(target :: GuiObject)
		local ok, size = pcall(function()
			return (target :: GuiObject).AbsoluteSize
		end)
		-- Just past the right end of the counter.
		at = if c and ok then c + Vector2.new((size :: Vector2).X / 2 + 6, 4) else c
	end
	if not at then
		return
	end
	local p = at :: Vector2
	local ts = math.floor((textSize or 22) + 0.5)
	local l = Ui.text({ Name = "Gain", Text = text, TextSize = ts, TextColor3 = color or Juice.GOLD, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromOffset(p.X, p.Y), Size = UDim2.fromOffset(Ui.textWidth(text, ts) + 12, ts + 6), Stroke = 2, Shadow = 2, Parent = root })
	-- (Its size never changes and it settles briskly: words are drawn at whole sizes and pixels only,
	-- so growing and drifting slowly both showed as jumps.)
	if not reduced() then
		TweenService:Create(l, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.fromOffset(p.X + 6, p.Y + 26) }):Play()
	end
	task.delay(0.8, function()
		if l.Parent then
			TweenService:Create(l, TweenInfo.new(0.4), { TextTransparency = 1 }):Play()
			for _, d in l:GetChildren() do
				if d:IsA("UIStroke") then
					TweenService:Create(d, TweenInfo.new(0.4), { Transparency = 1 }):Play()
				elseif d:IsA("TextLabel") then
					TweenService:Create(d, TweenInfo.new(0.4), { TextTransparency = 1 }):Play()
				end
			end
		end
	end)
	task.delay(1.25, function()
		l:Destroy()
	end)
end

-- ── A counter going up ─────────────────────────────────────────────────────────────────────────

local GAIN_COLOR = { coins = Color3.fromHex("#ffe082"), bucks = Color3.fromHex("#b388ff"), parts = Color3.fromHex("#b0bec5") }
local SPARK_COLOR = { coins = Color3.fromHex("#ffd54f"), bucks = Color3.fromHex("#e1bee7"), parts = Color3.fromHex("#eceff1") }
-- What counts as a big win for each: more coins burst out, and paper.
local BIG = { coins = 5000, bucks = 50, parts = 100 }

-- The HUD's counter `pill` (its number `label`) just went up by `amount` of `res`.
local gainAt: { [string]: number } = {}
function Juice.gain(pill: GuiObject, label: GuiObject?, res: string, amount: number)
	if amount <= 0 then
		return
	end
	if label then
		UIMotion.bump(label)
	end
	-- The counter's visible face (its row sits a little above the pill's shadow) and icon, and how
	-- much the HUD is scaled (phones draw it smaller), so every effect lines up with the counter.
	local face = (label and label.Parent :: GuiObject?) or pill
	local icon = face and face:FindFirstChild("Icon") :: GuiObject?
	local k = 1
	if icon then
		local ok, h = pcall(function()
			return (icon :: GuiObject).AbsoluteSize.Y / 24
		end)
		if ok and h > 0 then
			k = h
		end
	end
	local text = if res == "coins" then `+{Ui.compact(amount)}` elseif res == "bucks" then `+{Ui.commas(amount)} 💎` else `+{Ui.commas(amount)} ⚙`
	Juice.floatText(face, text, GAIN_COLOR[res], 22 * k)
	-- Gains close together (Auto rolls, Collect all) get the number only, not a pile of bursts.
	local t = os.clock()
	if t - (gainAt[res] or -math.huge) < 0.35 then
		return
	end
	gainAt[res] = t
	local big = amount >= (BIG[res] or math.huge)
	Juice.sparkles(face, { count = if big then 9 else 5, color = SPARK_COLOR[res], quiet = true, size = 18 * k })
	local at = Juice.centerOf(face)
	if at then
		-- A few coins for any win, more (up to 12) for a big one.
		local n = math.clamp(math.ceil(math.log10(amount + 1) * 1.6), 2, if big then 12 else 6)
		-- Out of the counter's own icon (its middle, whatever the HUD's scale).
		local from = icon and Juice.centerOf(icon) or at - Vector2.new(((face :: any).AbsoluteSize.X :: number) / 2 - 16 * k, 0)
		Juice.coins(from, res, n, k)
		if big then
			Juice.confetti(at + Vector2.new(0, 10), { count = 18, power = 0.55, spread = 1.6 })
		end
	end
end

-- Watches the HUD's counters: call with the town's state on every refresh. The first call (the
-- town loading) and a visit only remember the numbers.
local last: { [string]: number }? = nil
-- Lucky Roll holds the money counters still while its reel spins (Kegan, 2026-12-11: the coins
-- going up gave away a duplicate before the reveal). While held, the HUD shows the numbers from
-- when the hold began; releasing lets the HUD catch up (its "+N" and coin burst then play).
local held: { [string]: number }? = nil
local released = Instance.new("BindableEvent")
Juice.released = released.Event
function Juice.holdMoney()
	if not held then
		held = if last then table.clone(last) else nil
	end
end
-- Holds the HUD's numbers with `amount` of `res` taken off, for a gift that's already in the
-- store but not collected yet (the starter gift: the counter read 2,500 before COLLECT and
-- didn't move after it, Studio check 2026-12-25). s: the store's state, for the first numbers.
function Juice.holdMoneyLess(s: any, res: string, amount: number)
	Juice.holdMoney()
	if not held then
		held = { coins = s.coins or 0, bucks = s.bucks or 0, parts = s.parts or 0 }
	end
	local h = held :: any
	h[res] = math.max(0, (h[res] or 0) - amount)
	-- (The HUD redraws from the held numbers now.)
	released:Fire()
end
function Juice.releaseMoney()
	if held then
		held = nil
		released:Fire()
	end
end
-- The money the HUD should show now: the held numbers, or the store's.
function Juice.money(s: any): any
	if held then
		return { coins = held.coins, bucks = held.bucks, parts = held.parts }
	end
	return { coins = s.coins or 0, bucks = s.bucks or 0, parts = s.parts or 0 }
end

function Juice.watch(s: any, pills: { [string]: { pill: GuiObject, label: GuiObject } }, quiet: boolean?)
	if quiet then
		-- (Coming home from a visit, the next numbers are only remembered too.)
		last = nil
		return
	end
	local prev = last
	last = { coins = s.coins or 0, bucks = s.bucks or 0, parts = s.parts or 0 }
	if not prev then
		return
	end
	for res, w in pills do
		local d = ((last :: any)[res] or 0) - (prev[res] or 0)
		if d > 0 and w.pill.Visible and (w.pill.Parent :: any).Visible ~= false then
			Juice.gain(w.pill, w.label, res, d)
		end
	end
end

-- ── In the world ───────────────────────────────────────────────────────────────────────────────

local SPARKLE_TEX = "rbxasset://textures/particles/sparkles_main.dds"
local RING_TEX = "rbxasset://textures/particles/explosion01_shockwave_main.dds"

export type WorldOpts = { color: Color3?, big: boolean?, size: number? }

-- A burst of gold sparkles and a flat shockwave ring at a spot in the world (a building that just
-- paid, the player's car). size: how wide, in studs (default 14, the town's buildings).
function Juice.world(at: Vector3, opts: WorldOpts?)
	local o = opts or {}
	local k = Juice.budget()
	if k <= 0 then
		return
	end
	local size = o.size or 14
	local color = o.color or Juice.GOLD
	local part = Instance.new("Part")
	part.Name = "JuiceBurst"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.new(1, 1, 1)
	part.CFrame = CFrame.new(at)
	local spark = Instance.new("ParticleEmitter")
	spark.Texture = SPARKLE_TEX
	spark.Color = ColorSequence.new(Color3.new(1, 1, 1), color)
	spark.LightEmission = 1
	spark.LightInfluence = 0
	spark.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.16), NumberSequenceKeypoint.new(0.4, size * 0.24), NumberSequenceKeypoint.new(1, 0) })
	spark.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.7, 0.1), NumberSequenceKeypoint.new(1, 1) })
	spark.Lifetime = NumberRange.new(0.6, 1.1)
	spark.Speed = NumberRange.new(size * 1.4, size * 2.6)
	spark.SpreadAngle = Vector2.new(70, 70)
	spark.EmissionDirection = Enum.NormalId.Top
	spark.Acceleration = Vector3.new(0, -size * 2.2, 0)
	spark.Drag = 2
	spark.Rotation = NumberRange.new(0, 360)
	spark.RotSpeed = NumberRange.new(-180, 180)
	spark.Rate = 0
	spark.Parent = part
	local ring = Instance.new("ParticleEmitter")
	ring.Texture = RING_TEX
	ring.Color = ColorSequence.new(color)
	ring.LightEmission = 1
	ring.LightInfluence = 0
	ring.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	ring.EmissionDirection = Enum.NormalId.Top
	ring.Speed = NumberRange.new(0.01)
	ring.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.3), NumberSequenceKeypoint.new(1, size * 1.6) })
	ring.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	ring.Lifetime = NumberRange.new(0.45)
	ring.Rate = 0
	ring.Parent = part
	part.Parent = workspace
	-- (An effect never stops the game: anything wrong here is only a missing sparkle.)
	pcall(function()
		spark:Emit(math.max(4, math.floor((if o.big then 34 else 18) * k)))
		ring:Emit(1)
	end)
	if o.big then
		task.delay(0.12, function()
			if spark.Parent then
				pcall(function()
					spark:Emit(math.max(3, math.floor(14 * k)))
				end)
			end
		end)
	end
	task.delay(1.6, function()
		part:Destroy()
	end)
end

-- Where the player is: their car when driving, else their avatar (nil in the town view).
function Juice.playerSpot(): Vector3?
	local char = player and player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	return if root then root.Position else nil
end

return Juice
