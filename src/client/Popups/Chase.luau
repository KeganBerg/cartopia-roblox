--!strict
-- Police chases on the HUD (client/Police runs the chase; shared/Chase has the rules):
--   - the WANTED bar at the top of the centre stack (client/RacewayHud.layout): five stars on a
--     navy pill with a soft red and blue glow behind, the bounty under it (the exact coins an
--     escape pays now), and a meter under that while it's filling: LOSING THEM (out of every police
--     car's sight), HIDING (in a car park with no police car close) or BUSTED (caught slow beside
--     one);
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
local Jackpot = require(script.Parent.Jackpot) :: any

local ChaseHud = {}

local STAR = 46 -- each star's box
local GAP = 6
local PILL_W = 5 * STAR + 4 * GAP + 28
local PILL_H = STAR + 18
local W = PILL_W + 40 -- the bar's frame: room for the glow either side
local BOUNTY_H = 36
local METER_H = 30
local INK = Color3.fromHex("#10131c")
local GOLD_TOP, GOLD_BOTTOM = Color3.fromHex("#fff27a"), Color3.fromHex("#ffb21e")
local OFF = Color3.fromHex("#4a5672")
local GLOW = "rbxasset://textures/particles/forcefield_glow_main.dds"

local METERS = {
	losing = { "LOSING THEM", "#5ad1ff", "#2f6bff" },
	hiding = { "HIDING", "#7dffb0", "#22b45a" },
	bust = { "BUSTED", "#ff8a8a", "#ff2b3c" },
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
		Position = UDim2.fromOffset(14 + (i - 1) * (STAR + GAP), 9),
		TextColor3 = Color3.new(1, 1, 1),
		Stroke = 3,
		StrokeColor = INK,
		ZIndex = 23,
		Parent = parent,
	})
	local grad = Instance.new("UIGradient")
	grad.Name = "Gold"
	grad.Rotation = 90
	grad.Color = ColorSequence.new(OFF, OFF)
	grad.Parent = l
	return l
end

local function lit(l: TextLabel, on: boolean)
	local g = l:FindFirstChild("Gold") :: UIGradient?
	if g then
		g.Color = if on then ColorSequence.new(GOLD_TOP, GOLD_BOTTOM) else ColorSequence.new(OFF, Color3.fromHex("#2e3a55"))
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
	local meter = Ui.new("Frame", { Name = "Meter", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 0), Size = UDim2.fromOffset(math.floor(PILL_W * 0.9), METER_H), BackgroundColor3 = Color3.fromHex("#0e1730"), BackgroundTransparency = 0.12, Visible = false, ClipsDescendants = true, ZIndex = 21, Parent = bar }, {
		Ui.round(),
		Ui.stroke(3, Color3.fromHex("#0e1730")),
	})
	local fill = Ui.new("Frame", { Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, ZIndex = 22, Parent = meter }, { Ui.round() })
	local fillGrad = Ui.new("UIGradient", { Parent = fill })
	local label = Ui.text({ Name = "Label", Text = "", TextSize = 17, Stroke = 2, StrokeColor = INK, Size = UDim2.fromScale(1, 1), ZIndex = 24, Parent = meter })
	return bar, { red = red, blue = blue, pill = pill, stars = stars, bounty = bounty, amount = amount, meter = meter, fill = fill, fillGrad = fillGrad, label = label }
end

---------------------------------------------------------------------------------------------------
-- The cards.

-- The stars they got away with, big, for the ESCAPED card's hero.
local function drawStars(n: number): (box: Frame, w: number, h: number) -> RBXScriptConnection?
	return function(box: Frame, w: number, h: number): RBXScriptConnection?
		local size = math.min(84, math.floor((w - 40) / 5))
		local row = Ui.new("Frame", { Name = "Stars", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(size * 5, size), BackgroundTransparency = 1, ZIndex = 5, Parent = box })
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

local function escaped(ctx: any, got: any, done: () -> ())
	local tiles = {
		{ pic = "coin", value = got.coins },
		{
			pic = "xp",
			value = got.xp,
			colors = { "#b48bff", "#7a4cf0", "#4b2aa0" },
			draw = function(face: Frame, size: number, at: UDim2): RBXScriptConnection?
				Ui.text({ Text = "XP", TextSize = math.floor(size * 0.7), Stroke = 3, StrokeColor = INK, AnchorPoint = Vector2.new(0.5, 0.5), Position = at, Size = UDim2.fromOffset(size, size), ZIndex = 5, Parent = face })
				return nil
			end,
		},
	}
	if (got.gems or 0) > 0 then
		table.insert(tiles, { pic = "bucks", value = got.gems })
	end
	if type(got.title) == "string" then
		table.insert(tiles, { pic = "title", emoji = "🚨", words = string.upper(got.title), weight = 1.8 })
	end
	local stars = tonumber(got.stars) or 1
	Jackpot.show(ctx, {
		head = "ESCAPED!",
		banner = Jackpot.BANNER.gold,
		cars = if type(got.car) == "string" then { got.car } else nil,
		hero = if type(got.car) == "string" then nil else { draw = drawStars(stars), name = if stars == 1 then "1 STAR ESCAPE" else `{stars} STAR ESCAPE` },
		tiles = tiles,
		button = "Awesome!",
		sound = Sfx.win,
	}, done)
end

-- Handcuffs: two steel rings joined by a short chain.
local function cuffs(parent: Instance, y: number)
	local holder = Ui.new("Frame", { Name = "Cuffs", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, y), Size = UDim2.fromOffset(150, 96), BackgroundTransparency = 1, ZIndex = 3, Parent = parent })
	for _, x in { 8, 86 } do
		Ui.new("Frame", { Name = "Ring", Position = UDim2.fromOffset(x, 32), Size = UDim2.fromOffset(56, 56), BackgroundTransparency = 1, ZIndex = 4, Parent = holder }, {
			Ui.round(),
			Ui.new("UIStroke", { Thickness = 9, Color = Color3.fromHex("#dfe6f5") }),
		})
		Ui.new("Frame", { Name = "Edge", Position = UDim2.fromOffset(x - 6, 26), Size = UDim2.fromOffset(68, 68), BackgroundTransparency = 1, ZIndex = 3, Parent = holder }, {
			Ui.round(),
			Ui.new("UIStroke", { Thickness = 4, Color = INK }),
		})
	end
	for i = 0, 2 do
		Ui.new("Frame", { Name = "Link", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(56 + 10 + i * 14, 26 - (if i == 1 then 8 else 0)), Size = UDim2.fromOffset(14, 10), BackgroundTransparency = 1, ZIndex = 4, Parent = holder }, {
			Ui.round(),
			Ui.new("UIStroke", { Thickness = 4, Color = Color3.fromHex("#b9c3d6") }),
		})
	end
end

local function busted(ctx: any, r: any, done: () -> ())
	local cw, ch = 380, 340
	local overlay = Kit.overlay(ctx, false)
	local card, face = Ui.shadowed({ Name = "Busted", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(cw, ch), ZIndex = 2, Parent = overlay }, {
		radius = 26,
		stroke = 5,
		drop = 6,
		dark = 0.3,
		color = Color3.fromHex("#2b3d6b"),
		strokeColor = Color3.fromHex("#9fb6ff"),
		class = "TextButton",
	})
	face.Selectable = false
	face.ClipsDescendants = true
	Ui.gradient("#3a4f86", "#1b2a4a").Parent = face
	-- Red and blue light washing in from the corners.
	for _, e in { { 0.12, "#ff2b3c" }, { 0.88, "#2f6bff" } } do
		Ui.new("ImageLabel", { Name = "Wash", Image = GLOW, ImageColor3 = Color3.fromHex(e[2]), ImageTransparency = 0.45, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(e[1], 0.05), Size = UDim2.fromOffset(300, 260), ZIndex = 2, Parent = face })
	end
	Kit.popIn(card)
	Ui.text({ Name = "Title", Text = "BUSTED!", TextSize = 46, Stroke = 4, StrokeColor = INK, Position = UDim2.fromOffset(0, 16), Size = UDim2.new(1, 0, 0, 52), ZIndex = 3, Parent = face })
	cuffs(face, 70)
	-- The bounty they'd have won, struck through.
	local text = `💰 {commas(r.bounty)}`
	local tw = Ui.textWidth(text, 32)
	local lost = Ui.text({ Name = "Lost", Text = text, TextSize = 32, Stroke = 3, StrokeColor = INK, TextTransparency = 0.35, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 178), Size = UDim2.fromOffset(tw + 12, 40), ZIndex = 3, Parent = face })
	Ui.new("Frame", { Name = "Strike", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.55), Size = UDim2.new(1, 8, 0, 5), BackgroundColor3 = Color3.fromHex("#ff3b5c"), BorderSizePixel = 0, ZIndex = 4, Parent = lost }, { Ui.round() })
	Ui.text({ Name = "Keep", Text = "You keep all your own coins", TextSize = 19, Body = true, TextColor3 = Color3.fromHex("#dfe6f5"), Position = UDim2.fromOffset(0, 226), Size = UDim2.new(1, 0, 0, 24), ZIndex = 3, Parent = face })
	local function close()
		Kit.dismiss(overlay)
		done()
	end
	Kit.buttons(face, ch - 76, { { text = "OK", go = close } })
	pcall(Sfx.play, "arcade-bump", { volume = 0.25, speed = 0.6 })
end

---------------------------------------------------------------------------------------------------

function ChaseHud.start(ctx: any)
	local player = Players.LocalPlayer
	local root: Instance = ctx.gui
	local bar, ui = buildBar(root)
	Police.start()
	local shownStars = -1
	local shownMeter: string? = nil
	local wasWanted = false
	local function relayout()
		local h = PILL_H + 10 + BOUNTY_H
		if shownMeter then
			ui.meter.Position = UDim2.new(0.5, 0, 0, h + 10)
			h += 10 + METER_H
		end
		bar.Size = UDim2.fromOffset(W, h)
		RacewayHud.layout()
	end
	RunService.RenderStepped:Connect(function()
		local s = Police.state()
		local wanted = s.stars > 0
		if wanted ~= wasWanted then
			wasWanted = wanted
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
					pcall(Motion.pop, l, 0.3, 1.6)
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
		if s.bust > 0.02 then
			which, f = "bust", s.bust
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
		-- Losing them: the lit stars blink.
		local blink = which == "losing" or which == "hiding"
		for i, l in ui.stars do
			l.TextTransparency = if blink and i <= s.stars and math.floor(t * 3) % 2 == 0 then 0.5 else 0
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
