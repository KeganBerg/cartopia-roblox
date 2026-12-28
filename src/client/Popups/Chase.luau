--!strict
-- Police chases on the HUD (client/Police runs the chase; shared/Chase has the rules):
--   - the WANTED bar at the top of the centre stack (client/RacewayHud.layout): five stars on a
--     navy pill with a soft red and blue glow behind, the bounty under it (the exact coins an
--     escape pays now), and a meter under that while it's filling: LOSING THEM (out of every police
--     car's sight), HIDING (in a car park with no police car close) or, an officer about to
--     arrest them, what to do about it: DRIVE! or RUN!;
--   - a toast when they're first WANTED saying how to get away;
--   - the ESCAPED! card (client/Popups/Jackpot) once server/Chase has paid ("ChasePrize"
--     attribute): the stars they got away with, the coins, XP, gems at five stars, a new title and
--     the Vandal when one's won;
--   - the BUSTED! card: the bounty they lost, crossed out (they keep all their own coins).

local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")

local Ui = require(script.Parent.Parent.Ui)
local Motion = require(script.Parent.Parent.Motion) :: any
local RacewayHud = require(script.Parent.Parent.RacewayHud) :: any
local Police = require(script.Parent.Parent.Police) :: any
local Sfx = require(script.Parent.Parent.Sounds.Sfx) :: any
local Kit = require(script.Parent.Kit)
local Behind = require(script.Parent.Behind)
local Jackpot = require(script.Parent.Jackpot) :: any
local RankUp = require(script.Parent.RankUp) :: any

local ChaseHud = {}

local STAR = 46 -- each star's box
local GAP = 6
local PILL_W = 5 * STAR + 4 * GAP + 28
local PILL_H = STAR + 18
local W = PILL_W + 40 -- the bar's frame: room for the glow either side
local BOUNTY_H = 36
local METER_H = 30
local INK = Color3.fromHex("#10131c")
local GOLD = Color3.fromHex("#ffcc33")
local GOLD_TOP = Color3.fromHex("#ffec8a")
local GOLD_BOTTOM = Color3.fromHex("#ffb070")
local OFF = Color3.fromHex("#4a5672")
local GLOW = "rbxasset://textures/particles/forcefield_glow_main.dds"

local METERS = {
	losing = { "LOSING THEM", "#5ad1ff", "#2f6bff" },
	hiding = { "HIDING", "#7dffb0", "#22b45a" },
	bust = { "DRIVE!", "#ff8a8a", "#ff2b3c" },
	foot = { "RUN!", "#ff8a8a", "#ff2b3c" },
}

local function commas(n: number): string
	local s = tostring(math.floor(n))
	repeat
		local k
		s, k = string.gsub(s, "^(%d+)(%d%d%d)", "%1,%2")
	until k == 0
	return s
end

-- A star: "★" in the display face, gold with a dark outline when lit, slate when not.
local function starLabel(parent: Instance, i: number): TextLabel
	local l = Ui.text({
		Name = `Star{i}`,
		Text = "★",
		TextSize = STAR + 6,
		Body = true,
		Weight = "heavy",
		Size = UDim2.fromOffset(STAR, STAR),
		Position = UDim2.fromOffset(14 + (i - 1) * (STAR + GAP), 7), -- (2 up: Roblox draws the star low in its box)
		TextColor3 = Color3.new(1, 1, 1),
		Stroke = 3,
		StrokeColor = INK,
		ZIndex = 23,
		Parent = parent,
	})
	local grad = Instance.new("UIGradient")
	grad.Name = "Gold"
	grad.Rotation = 90
	grad.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.new(1, 1, 1))
	grad.Parent = l
	return l
end

-- (The gradient tints the star's own colour: gold lit, from pale to deep; slate not.)
local function lit(l: TextLabel, on: boolean)
	l.TextColor3 = if on then GOLD else OFF
	local g = l:FindFirstChild("Gold") :: UIGradient?
	if g then
		g.Color = if on then ColorSequence.new(GOLD_TOP, GOLD_BOTTOM) else ColorSequence.new(Color3.new(1, 1, 1), Color3.fromHex("#9aa6bf"))
	end
end

-- The WANTED bar (built once, shown while wanted).
local function buildBar(root: Instance): (Frame, { [string]: any })
	local bar = Ui.new("Frame", { Name = "WantedBar", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 124), Size = UDim2.fromOffset(W, PILL_H), BackgroundTransparency = 1, Visible = false, ZIndex = 20, Parent = root })
	-- The glow behind the stars: red on the left, blue on the right, taking turns.
	local red = Ui.new("ImageLabel", { Name = "Red", Image = GLOW, ImageColor3 = Color3.fromHex("#ff2b3c"), ImageTransparency = 0.35, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.3, 0, 0, PILL_H / 2), Size = UDim2.fromOffset(W * 0.62, PILL_H + 40), ZIndex = 20, Parent = bar })
	local blue = Ui.new("ImageLabel", { Name = "Blue", Image = GLOW, ImageColor3 = Color3.fromHex("#2f6bff"), ImageTransparency = 0.35, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.7, 0, 0, PILL_H / 2), Size = UDim2.fromOffset(W * 0.62, PILL_H + 40), ZIndex = 20, Parent = bar })
	local pill, face = Ui.shadowed({ Name = "Stars", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 0), Size = UDim2.fromOffset(PILL_W, PILL_H), ZIndex = 21, Parent = bar }, { radius = 22, stroke = 3, drop = 4, colors = "navy" })
	local stars = {}
	for i = 1, 5 do
		stars[i] = starLabel(face, i)
	end
	local bounty, bface = Ui.shadowed({ Name = "Bounty", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, PILL_H + 10), Size = UDim2.fromOffset(150, BOUNTY_H), ZIndex = 21, Parent = bar }, { radius = 18, stroke = 3, drop = 4, color = Color3.fromHex("#2fae58") })
	Ui.gradient("#3fc46a", "#23924a").Parent = bface
	local amount = Ui.text({ Name = "Amount", Text = "", TextSize = 20, Stroke = 2, StrokeColor = INK, Size = UDim2.fromScale(1, 1), ZIndex = 23, Parent = bface })
	local meter = Ui.new("Frame", { Name = "Meter", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 0), Size = UDim2.fromOffset(PILL_W, METER_H), BackgroundColor3 = Color3.fromHex("#0e1730"), BackgroundTransparency = 0.12, Visible = false, ClipsDescendants = true, ZIndex = 21, Parent = bar }, {
		Ui.round(),
		Ui.stroke(3, Color3.fromHex("#0e1730")),
	})
	local fill = Ui.barFill(Ui.new("Frame", { Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, ZIndex = 22, Parent = meter }, { Ui.round() }), METER_H)
	local fillGrad = Ui.new("UIGradient", { Parent = fill })
	local label = Ui.text({ Name = "Label", Text = "", TextSize = 17, Stroke = 2, StrokeColor = INK, Size = UDim2.fromScale(1, 1), ZIndex = 24, Parent = meter })
	return bar, { red = red, blue = blue, pill = pill, stars = stars, bounty = bounty, amount = amount, meter = meter, fill = fill, fillGrad = fillGrad, label = label }
end

---------------------------------------------------------------------------------------------------
-- The cards.

-- The stars they got away with, big, for the ESCAPED card's hero.
local function drawStars(n: number): (box: Frame, w: number, h: number) -> RBXScriptConnection?
	return function(box: Frame, w: number, h: number): RBXScriptConnection?
		local size = math.min(96, math.floor((w - 40) / 5))
		local row = Ui.new("Frame", { Name = "Stars", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.62), Size = UDim2.fromOffset(size * 5, size), BackgroundTransparency = 1, ZIndex = 5, Parent = box })
		for i = 1, 5 do
			local l = Ui.text({ Text = "★", TextSize = size + 8, Body = true, Weight = "heavy", Size = UDim2.fromOffset(size, size), Position = UDim2.fromOffset((i - 1) * size, 0), TextColor3 = Color3.new(1, 1, 1), Stroke = 4, StrokeColor = INK, ZIndex = 6, Parent = row })
			local g = Instance.new("UIGradient")
			g.Name = "Gold"
			g.Rotation = 90
			g.Parent = l
			lit(l, i <= n)
		end
		return nil
	end
end

-- The siren over a chase badge's number: a red and a blue lamp on a dark bar.
local function siren(box: Frame, size: number)
	local w = math.floor(size * 1.7)
	local bar = Ui.new("Frame", { Name = "Siren", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(w, math.floor(size * 0.62)), BackgroundColor3 = Color3.fromHex("#1a1c26"), ZIndex = 8, Parent = box }, {
		Ui.corner(math.floor(size * 0.3)),
		Ui.stroke(3, INK),
	})
	for i, c in { { "#ff8a8a", "#e01b2c" }, { "#8ac4ff", "#1b5fe0" } } do
		local lamp = Ui.new("Frame", { Name = "Lamp", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(if i == 1 then 0.28 else 0.72, 0.5), Size = UDim2.new(0.38, 0, 1, -8), BackgroundColor3 = Ui.WHITE, ZIndex = 9, Parent = bar }, {
			Ui.corner(math.floor(size * 0.2)),
			Ui.gradient(c[1], c[2]),
		})
		lamp.Name = if i == 1 then "Red" else "Blue"
	end
end
ChaseHud.siren = siren

-- The ESCAPED! card (Popups/RankUp): the stars on the gold shield, the bounty counting up, any
-- title on its nameplate, the five stars along the bottom. A car prize keeps the big car card.
local function escaped(ctx: any, got: any, done: () -> ())
	local stars = tonumber(got.stars) or 1
	if type(got.car) == "string" then
		local tiles = { { pic = "coin", value = got.coins } }
		if (got.gems or 0) > 0 then
			table.insert(tiles, { pic = "bucks", value = got.gems })
		end
		if type(got.title) == "string" then
			table.insert(tiles, { pic = "title", emoji = "🚨", words = string.upper(got.title), weight = 1.8 })
		end
		Jackpot.show(ctx, { head = "ESCAPED!", banner = Jackpot.BANNER.gold, cars = { got.car }, tiles = tiles, button = "Awesome!", sound = Sfx.win }, done)
		return
	end
	local rows = { { pic = "coin", value = tonumber(got.coins) or 0 }, { pic = "xp", value = tonumber(got.xp) or 0 } }
	if (tonumber(got.gems) or 0) > 0 then
		table.insert(rows, { pic = "bucks", value = got.gems })
	end
	RankUp.show(ctx, {
		head = "ESCAPED!",
		theme = "chase",
		big = tostring(stars),
		ribbon = "STAR ESCAPE",
		emblem = siren,
		title = if type(got.title) == "string" then got.title else nil,
		rows = rows,
		track = { count = 5, at = stars, stars = true },
		button = "Awesome!",
	}, done)
end

local function busted(ctx: any, r: any, done: () -> ())
	local cw, ch = 380, 340
	local overlay = Kit.overlay(ctx, false)
	local card, face = Ui.shadowed({ Name = "Busted", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(cw, ch), ZIndex = 2, Parent = overlay }, {
		radius = 26,
		stroke = 5,
		drop = 6,
		dark = 0.3,
		color = Ui.WHITE,
		strokeColor = Color3.fromHex("#9fb6ff"),
		class = "TextButton",
	})
	face.Selectable = false
	face.ClipsDescendants = true
	Ui.gradient("#3a4f86", "#1b2a4a").Parent = face
	-- Red and blue light washing in from the corners.
	for _, e in { { x = 0.12, c = "#ff2b3c" }, { x = 0.88, c = "#2f6bff" } } do
		Ui.new("ImageLabel", { Name = "Wash", Image = GLOW, ImageColor3 = Color3.fromHex(e.c), ImageTransparency = 0.45, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(e.x, 0.05), Size = UDim2.fromOffset(300, 260), ZIndex = 2, Parent = face })
	end
	Kit.popIn(card)
	Ui.text({ Name = "Title", Text = "BUSTED!", TextSize = 46, Stroke = 4, StrokeColor = INK, Position = UDim2.fromOffset(0, 16), Size = UDim2.new(1, 0, 0, 52), ZIndex = 3, Parent = face })
	-- The police car that caught them.
	Ui.text({ Name = "Car", Text = "🚓", TextSize = 84, Position = UDim2.fromOffset(0, 72), Size = UDim2.new(1, 0, 0, 96), ZIndex = 3, Parent = face })
	-- The bounty they'd have won, struck through.
	local text = `💰 {commas(r.bounty)}`
	local tw = Ui.textWidth(text, 32)
	local lost = Ui.text({ Name = "Lost", Text = text, TextSize = 32, Stroke = 3, StrokeColor = INK, TextTransparency = 0.35, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 178), Size = UDim2.fromOffset(tw + 12, 40), ZIndex = 3, Parent = face })
	Ui.new("Frame", { Name = "Strike", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.55), Size = UDim2.new(1, 8, 0, 5), BackgroundColor3 = Color3.fromHex("#ff3b5c"), BorderSizePixel = 0, ZIndex = 4, Parent = lost }, { Ui.round() })
	-- Who caught them (a player on duty), or that they keep their own coins.
	local keep = if type(r.by) == "string" then `Caught by {r.by}` else "You keep all your own coins"
	Ui.text({ Name = "Keep", Text = keep, TextSize = 22, Body = true, TextColor3 = Ui.WHITE, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(16, 226), Size = UDim2.new(1, -32, 0, 24), ZIndex = 3, Parent = face })
	local function close()
		Kit.dismiss(overlay)
		done()
	end
	Kit.buttons(face, ch - 76, { { text = "OK", go = close } })
	pcall(Sfx.play, "arcade-bump", { volume = 0.25, speed = 0.6 })
end

---------------------------------------------------------------------------------------------------

-- The bar on `root` and what keeps it up to date from a chase's state (client/Police.state()),
-- once a frame.
function ChaseHud.make(root: Instance, ctx: any): (s: any) -> ()
	local bar, ui = buildBar(root)
	local shownStars = -1
	local shownMeter: string? = nil
	local wasWanted = false
	local function relayout()
		local h = RacewayHud.column(if shownMeter then { ui.pill, ui.bounty, ui.meter } else { ui.pill, ui.bounty })
		-- (The glow stays level with the stars.)
		for _, glow in { ui.red, ui.blue } do
			glow.Position = UDim2.new(glow.Position.X.Scale, 0, 0, ui.pill.Position.Y.Offset + PILL_H / 2)
		end
		bar.Size = UDim2.fromOffset(W, h)
		RacewayHud.layout()
	end
	return function(s: any)
		local wanted = s.stars > 0
		if wanted ~= wasWanted then
			wasWanted = wanted
			Kit.chasing = wanted
			Behind.chase(root, wanted)
			bar.Visible = wanted
			if wanted then
				shownMeter = nil
				ui.meter.Visible = false
				relayout()
				pcall(Motion.pop, bar)
				ctx.toast("🚨 WANTED! Lose the police or hide in a car park 🅿️")
			else
				shownStars = -1
				RacewayHud.layout()
			end
		end
		if s.result then
			local r = s.result
			Police.seen()
			Kit.push(ctx, "chaseBusted", 0, function(done)
				busted(ctx, r, done)
			end)
		end
		if not wanted then
			return
		end
		if s.stars ~= shownStars then
			local grew = s.stars > shownStars and shownStars > 0
			shownStars = s.stars
			for i, l in ui.stars do
				lit(l, i <= s.stars)
			end
			local text = `💰 {commas(s.bounty)}`
			ui.amount.Text = text
			ui.bounty.Size = UDim2.fromOffset(math.max(120, Ui.textWidth(text, 20) + 36), BOUNTY_H)
			if grew then
				local l = ui.stars[s.stars]
				if l then
					pcall(Motion.pop, l, 0.3, 1.5)
				end
				pcall(Motion.pop, ui.bounty, 0.25, 1.2)
			end
		end
		-- The glow takes turns, softly, like the police cars' light bars.
		local t = os.clock()
		local k = (math.sin(t * 9) + 1) / 2
		ui.red.ImageTransparency = 0.3 + 0.45 * k
		ui.blue.ImageTransparency = 0.3 + 0.45 * (1 - k)
		-- The meter: busted first, then hiding, then losing them.
		local which: string? = nil
		local f = 0
		local bust = math.max(s.bust, s.copBust or 0)
		if bust > 0.02 then
			which, f = if s.foot then "foot" else "bust", bust
		elseif s.hiding > 0.02 then
			which, f = "hiding", s.hiding
		elseif s.losing > 0.02 then
			which, f = "losing", s.losing
		end
		if which ~= shownMeter then
			shownMeter = which
			ui.meter.Visible = which ~= nil
			if which then
				local m = METERS[which]
				ui.label.Text = m[1]
				ui.fillGrad.Color = ColorSequence.new(Color3.fromHex(m[2]), Color3.fromHex(m[3]))
			end
			relayout()
		end
		if which then
			ui.fill.Size = UDim2.fromScale(math.clamp(f, 0, 1), 1)
		end
		-- Losing them or hiding: the lit stars blink.
		local blink = which == "losing" or which == "hiding"
		for i, l in ui.stars do
			l.TextTransparency = if blink and i <= s.stars and math.floor(t * 3) % 2 == 0 then 0.35 else 0
		end
	end
end

-- (client/Popups/CopHud's bust card draws the busted driver's stars the same way.)
ChaseHud.drawStars = drawStars

-- (Previews: the cards on their own.)
ChaseHud._escaped = function(ctx: any, got: any, done: () -> ())
	escaped(ctx, got, done)
end
ChaseHud._busted = function(ctx: any, r: any, done: () -> ())
	busted(ctx, r, done)
end

function ChaseHud.start(ctx: any)
	local player = Players.LocalPlayer
	local update = ChaseHud.make(ctx.gui, ctx)
	Police.start()
	local Prefs = require(script.Parent.Parent.Prefs) :: any
	local nextLook = 0
	RunService.RenderStepped:Connect(function()
		update(Police.state())
		-- The first time they drive a city with police about: what chases are, once.
		local now = os.clock()
		if now >= nextLook then
			nextLook = now + 2
			if Prefs.loaded and Police.patrolled() and not Prefs.seen("chases") then
				Prefs.seeTip("chases")
				ctx.toast("🚨 Police patrol the city. Break the law near them and they chase you: escape to win 💰")
			end
		end
	end)
	-- The ESCAPED card once server/Chase has paid.
	local seen = player:GetAttribute("ChasePrize")
	player:GetAttributeChangedSignal("ChasePrize"):Connect(function()
		local raw = player:GetAttribute("ChasePrize")
		if raw == seen or type(raw) ~= "string" then
			return
		end
		seen = raw
		local json = string.match(raw, "^%d+|(.*)$")
		if not json then
			return
		end
		local ok, got = pcall(HttpService.JSONDecode, HttpService, json)
		if not ok or type(got) ~= "table" then
			return
		end
		Kit.push(ctx, "chasePrize", 0, function(done)
			escaped(ctx, got, done)
		end)
	end)
end

return ChaseHud
