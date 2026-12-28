--!strict
-- Players on duty as police (server/Chase; Kegan's build 2, 2026-12-23):
--   - the ON DUTY bar at the top of the centre stack (client/RacewayHud.layout), under where the
--     WANTED bar would be: a navy pill with how many wanted drivers there are in the server (they
--     show as gold stars on the minimap, client/Popups/CityMap), an OFF DUTY button, and a red
--     BUSTING meter with the driver's name while a bust is filling;
--   - the ON DUTY card the first time they go on duty: what to do and what they can win (later
--     times, a toast);
--   - the BUSTED card once server/Chase has paid a bust ("CopPrize" attribute): the driver's stars,
--     the coins and XP, TOP COP at the tenth bust and the Velora PD Cruiser at the 25th;
--   - every on-duty driver's light bar flashing red and blue (server/Chase adds the two lamps to the
--     duty car), with a soft siren now and then near the camera.

local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ui = require(script.Parent.Parent.Ui)
local Motion = require(script.Parent.Parent.Motion) :: any
local RacewayHud = require(script.Parent.Parent.RacewayHud) :: any
local Police = require(script.Parent.Parent.Police) :: any
local Sfx = require(script.Parent.Parent.Sounds.Sfx) :: any
local Kit = require(script.Parent.Kit)
local Jackpot = require(script.Parent.Jackpot) :: any
local RankUp = require(script.Parent.RankUp) :: any
local ChaseHud = require(script.Parent.Chase) :: any
local Chase = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Chase")) :: any

local CopHud = {}

local INK = Color3.fromHex("#10131c")
local W = 300
local PILL_H = 56
local BTN_H = 36
local METER_H = 30
local GLOW = "rbxasset://textures/particles/forcefield_glow_main.dds"
local SIREN_EVERY = 7
local SIREN_RANGE = 260

local me = Players.LocalPlayer

local function remote(): RemoteEvent?
	local f = ReplicatedStorage:FindFirstChild("Cartopia")
	local r = f and f:FindFirstChild("Chase")
	return if r and r:IsA("RemoteEvent") then r else nil
end

local function wantedCount(): number
	local n = 0
	for _, p in Players:GetPlayers() do
		local w = p:GetAttribute("Wanted")
		if p ~= me and type(w) == "number" and w > 0 then
			n += 1
		end
	end
	return n
end

-- The ON DUTY bar (built once, shown while on duty).
local function buildBar(root: Instance): (Frame, { [string]: any })
	local bar = Ui.new("Frame", { Name = "CopBar", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 124), Size = UDim2.fromOffset(W, PILL_H), BackgroundTransparency = 1, Visible = false, ZIndex = 20, Parent = root })
	local red = Ui.new("ImageLabel", { Name = "Red", Image = GLOW, ImageColor3 = Color3.fromHex("#ff2b3c"), ImageTransparency = 0.45, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.25, 0, 0, PILL_H / 2), Size = UDim2.fromOffset(W * 0.6, PILL_H + 36), ZIndex = 20, Parent = bar })
	local blue = Ui.new("ImageLabel", { Name = "Blue", Image = GLOW, ImageColor3 = Color3.fromHex("#2f6bff"), ImageTransparency = 0.45, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.75, 0, 0, PILL_H / 2), Size = UDim2.fromOffset(W * 0.6, PILL_H + 36), ZIndex = 20, Parent = bar })
	local duty, face = Ui.shadowed({ Name = "Duty", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 0), Size = UDim2.fromOffset(W - 20, PILL_H), ZIndex = 21, Parent = bar }, { radius = 22, stroke = 3, drop = 4, colors = "navy" })
	local title = Ui.text({ Name = "Title", Text = "🚓 ON DUTY", TextSize = 24, Stroke = 3, StrokeColor = INK, Position = UDim2.fromOffset(0, 4), Size = UDim2.new(1, 0, 0, 28), ZIndex = 23, Parent = face })
	local count = Ui.text({ Name = "Count", Text = "", TextSize = 17, Body = true, TextColor3 = Color3.fromHex("#ffe17a"), Position = UDim2.fromOffset(0, 30), Size = UDim2.new(1, 0, 0, 20), ZIndex = 23, Parent = face })
	local meter = Ui.new("Frame", { Name = "Meter", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, PILL_H + 10), Size = UDim2.fromOffset(W - 20, METER_H), BackgroundColor3 = Color3.fromHex("#0e1730"), BackgroundTransparency = 0.12, Visible = false, ClipsDescendants = true, ZIndex = 21, Parent = bar }, {
		Ui.round(),
		Ui.stroke(3, Color3.fromHex("#0e1730")),
	})
	local fill = Ui.barFill(Ui.new("Frame", { Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, ZIndex = 22, Parent = meter }, { Ui.round() }), METER_H)
	Ui.new("UIGradient", { Color = ColorSequence.new(Color3.fromHex("#ff8a8a"), Color3.fromHex("#ff2b3c")), Parent = fill })
	local label = Ui.text({ Name = "Label", Text = "", TextSize = 17, Stroke = 2, StrokeColor = INK, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -20, 1, 0), ZIndex = 24, Parent = meter })
	local off = Ui.button({ Name = "OffDuty", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, PILL_H + 10), Size = UDim2.fromOffset(132, BTN_H), ZIndex = 22, Parent = bar }, "red", function()
		local r = remote()
		if r then
			r:FireServer("offduty")
		end
	end, { radius = 14, stroke = 3, drop = 3, dark = 0.35, text = "OFF DUTY", textSize = 17, textStroke = 2, textStrokeColor = INK })
	return bar, { duty = duty, red = red, blue = blue, title = title, count = count, meter = meter, fill = fill, label = label, off = off }
end

-- The ON DUTY card: what to do and what they can win.
local function dutyCard(ctx: any, done: () -> ())
	local cw, ch = 440, 392
	local overlay = Kit.overlay(ctx, false)
	local card, face = Ui.shadowed({ Name = "OnDuty", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(cw, ch), ZIndex = 2, Parent = overlay }, {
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
	for _, e in { { x = 0.12, c = "#ff2b3c" }, { x = 0.88, c = "#2f6bff" } } do
		Ui.new("ImageLabel", { Name = "Wash", Image = GLOW, ImageColor3 = Color3.fromHex(e.c), ImageTransparency = 0.45, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(e.x, 0.05), Size = UDim2.fromOffset(300, 260), ZIndex = 2, Parent = face })
	end
	Kit.popIn(card)
	Ui.text({ Name = "Title", Text = "ON DUTY!", TextSize = 44, Stroke = 4, StrokeColor = INK, Position = UDim2.fromOffset(0, 16), Size = UDim2.new(1, 0, 0, 50), ZIndex = 3, Parent = face })
	local rows = {
		{ "★", "Wanted drivers are stars on your map" },
		{ "🚓", "Box them in until they stop: BUSTED!" },
		{ "💰", "Win half their bounty every bust" },
		{ "🏅", `{Chase.COP_TITLE_AT} busts: the TOP COP title` },
		{ "🚔", `{Chase.CRUISER_AT} busts: the Velora PD Cruiser` },
	}
	for i, r in rows do
		local y = 76 + (i - 1) * 46
		local row = Ui.new("Frame", { Name = `Row{i}`, Position = UDim2.fromOffset(20, y), Size = UDim2.new(1, -40, 0, 40), BackgroundColor3 = Color3.fromHex("#0e1730"), BackgroundTransparency = 0.35, BorderSizePixel = 0, ZIndex = 3, Parent = face }, { Ui.new("UICorner", { CornerRadius = UDim.new(0, 12) }) })
		local icon = Ui.text({ Name = "Icon", Text = r[1], TextSize = 24, Position = UDim2.fromOffset(6, 0), Size = UDim2.fromOffset(36, 40), ZIndex = 4, Parent = row })
		if r[1] == "★" then
			icon.TextColor3 = Color3.fromHex("#ffcc33")
			icon.FontFace = Ui.HEAVY
		end
		Ui.text({ Name = "Words", Text = r[2], TextSize = 19, Body = true, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(46, 0), Size = UDim2.new(1, -54, 1, 0), ZIndex = 4, Parent = row })
	end
	local function close()
		Kit.dismiss(overlay)
		done()
	end
	Kit.buttons(face, ch - 70, { { text = "Let's go!", go = close } })
	pcall(Sfx.play, "arcade-siren", { volume = 0.18 })
end

-- The police star over a cop badge's number.
local function copStar(box: Frame, size: number)
	Ui.text({ Name = "Star", Text = "★", Body = true, Weight = "heavy", TextSize = size + 12, TextColor3 = Color3.fromHex("#ffc531"), Stroke = 3, StrokeColor = INK, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(size + 8, size + 8), ZIndex = 8, Parent = box })
end

-- The BUSTED card for the cop (Popups/RankUp): the driver's stars on the blue shield, what the
-- game paid counting up, any title on its nameplate. A car prize keeps the big car card.
local function bustCard(ctx: any, got: any, done: () -> ())
	local stars = tonumber(got.stars) or 1
	if type(got.car) == "string" then
		local tiles = { { pic = "coin", value = got.coins } }
		if type(got.title) == "string" then
			table.insert(tiles, { pic = "title", emoji = "🚓", words = string.upper(got.title), weight = 1.8 })
		end
		Jackpot.show(ctx, { head = "BUSTED!", banner = Jackpot.BANNER.gold, cars = { got.car }, tiles = tiles, button = "Awesome!", sound = Sfx.win }, done)
		return
	end
	local rows = { { pic = "coin", value = tonumber(got.coins) or 0 }, { pic = "xp", value = tonumber(got.xp) or 0 } }
	if (tonumber(got.gems) or 0) > 0 then
		table.insert(rows, { pic = "bucks", value = got.gems })
	end
	RankUp.show(ctx, {
		head = "BUSTED!",
		theme = "cop",
		big = tostring(stars),
		ribbon = "STAR DRIVER",
		emblem = copStar,
		title = if type(got.title) == "string" then got.title else nil,
		rows = rows,
		track = { count = 5, at = stars, stars = true },
		button = "Awesome!",
	}, done)
end

-- Every on-duty driver's light bar: the two lamps take turns, with a soft siren near the camera.
local nextSiren = 0
local function lightBars()
	local now = os.clock()
	local phase = math.floor(now * 6) % 2 == 0
	local cam = workspace.CurrentCamera
	local eye = if cam then cam.CFrame.Position else Vector3.zero
	local sirenAt: BasePart? = nil
	for _, p in Players:GetPlayers() do
		local c = p.Character
		local car = c and c:FindFirstChild("Car")
		if not car then
			continue
		end
		local on = p:GetAttribute("OnDuty") == true and car:GetAttribute("Police") == true
		local k = 0
		for _, lamp in car:GetChildren() do
			if lamp:IsA("BasePart") and lamp.Name == "Flash" then
				k += 1
				local lit = on and (if k % 2 == 0 then phase else not phase)
				local t = if lit then 0 else 1
				if lamp.Transparency ~= t then
					lamp.Transparency = t
				end
				local glow = lamp:FindFirstChildOfClass("PointLight")
				if glow and glow.Enabled ~= lit then
					glow.Enabled = lit
				end
				if on and not sirenAt and (lamp.Position - eye).Magnitude < SIREN_RANGE then
					local root = c:FindFirstChild("HumanoidRootPart") :: BasePart?
					local v = if root then root.AssemblyLinearVelocity else Vector3.zero
					if Vector3.new(v.X, 0, v.Z).Magnitude > 30 then
						sirenAt = lamp
					end
				end
			end
		end
	end
	if sirenAt and now >= nextSiren then
		nextSiren = now + SIREN_EVERY
		pcall(Sfx.play, "arcade-siren", { at = sirenAt, volume = 0.28 })
	end
end

-- The bar on `root` and what keeps it up to date, once a frame.
function CopHud.make(root: Instance, ctx: any): () -> ()
	local bar, ui = buildBar(root)
	local was = false
	local shownCount = -1
	local shownBusting = false
	local function relayout()
		local h = RacewayHud.column({ ui.duty, if shownBusting then ui.meter else ui.off })
		for _, glow in { ui.red, ui.blue } do
			glow.Position = UDim2.new(glow.Position.X.Scale, 0, 0, ui.duty.Position.Y.Offset + PILL_H / 2)
		end
		bar.Size = UDim2.fromOffset(W, h)
		RacewayHud.layout()
	end
	return function()
		local on = me:GetAttribute("OnDuty") == true
		if on ~= was then
			was = on
			bar.Visible = on
			shownCount = -1
			relayout()
			if on then
				pcall(Motion.pop, bar)
			end
		end
		if not on then
			return
		end
		local n = wantedCount()
		if n ~= shownCount then
			shownCount = n
			ui.count.Text = if n == 0 then "No wanted drivers right now" elseif n == 1 then "★ 1 wanted driver" else `★ {n} wanted drivers`
		end
		local t = os.clock()
		local k = (math.sin(t * 9) + 1) / 2
		ui.red.ImageTransparency = 0.35 + 0.45 * k
		ui.blue.ImageTransparency = 0.35 + 0.45 * (1 - k)
		local f = me:GetAttribute("Busting")
		local busting = type(f) == "number" and f > 0.02
		if busting ~= shownBusting then
			shownBusting = busting
			ui.meter.Visible = busting
			ui.off.Visible = not busting
			relayout()
		end
		if busting then
			local name = me:GetAttribute("BustingName")
			ui.label.Text = if type(name) == "string" then `BUSTING {string.upper(name)}` else "BUSTING"
			ui.fill.Size = UDim2.fromScale(math.clamp(f :: number, 0, 1), 1)
		end
	end
end

-- (Previews: the cards on their own.)
CopHud._duty = dutyCard
CopHud._bust = bustCard

function CopHud.start(ctx: any)
	local update = CopHud.make(ctx.gui, ctx)
	local Prefs = require(script.Parent.Parent.Prefs) :: any
	RunService.RenderStepped:Connect(function()
		update()
		lightBars()
	end)
	-- Going on duty: the card the first time, a toast after.
	local noteAt = -math.huge
	me:GetAttributeChangedSignal("OnDuty"):Connect(function()
		if me:GetAttribute("OnDuty") ~= true then
			-- (Unless the server's saying why in a moment: out of the city.)
			task.delay(0.5, function()
				if os.clock() - noteAt > 1 and me:GetAttribute("OnDuty") ~= true then
					ctx.toast("🚓 Off duty")
				end
			end)
			return
		end
		if Prefs.loaded and not Prefs.seen("onduty") then
			Prefs.seeTip("onduty")
			Kit.push(ctx, "copDuty", 0, function(done)
				dutyCard(ctx, done)
			end)
		else
			ctx.toast("🚓 On duty! Wanted drivers show as ★ on your map")
		end
	end)
	Police.onNote = function(what: string)
		noteAt = os.clock()
		if what == "wanted" then
			ctx.toast("🚨 You can't go on duty while you're wanted")
		elseif what == "left" then
			ctx.toast("🚓 Off duty: you left the city")
		end
	end
	-- The BUSTED card once server/Chase has paid a bust.
	local seen = me:GetAttribute("CopPrize")
	me:GetAttributeChangedSignal("CopPrize"):Connect(function()
		local raw = me:GetAttribute("CopPrize")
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
		if got.paid ~= true then
			ctx.toast(`🚓 Busted {tostring(got.name)}! No pay for the same driver again so soon`)
			return
		end
		Kit.push(ctx, "copPrize", 0, function(done)
			bustCard(ctx, got, done)
		end)
	end)
end

return CopHud
