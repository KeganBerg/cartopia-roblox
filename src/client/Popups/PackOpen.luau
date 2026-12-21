--!strict
-- The "Pack opening" purchase card (Kegan 2026-12-21: "I change my mind this is awesome", mockup C;
-- "make sure it's perfect, loud, exciting", loud as in cool and poppy): the pack itself drops in,
-- shakes harder and harder as its glow builds, then tears open across the middle in a white flash
-- with golden rays bursting out behind; the prizes fly out of it as face-down cards (red, a gold
-- "?"), flip one by one to show exactly what was bought (the car itself, the gems counting up, the
-- coins, the parts), the title slams down and one big button pops in.
--
-- The whole thing is one timeline, set(t): every piece is placed from t alone (no stacked tweens),
-- so it plays the same every time and any moment can be drawn and checked (tools/emulate/packopen
-- draws its frames through PackOpen.debugSet). Sounds, confetti and sparkles fire once as t
-- passes their moment. Reduced Motion (or no RenderStepped) shows the opened, settled card.
--
--   PackOpen.show(ctx, { head = "Purchase successful!", pack = "car-scatto", cars = { "scatto" },
--       gems = 400, coins = 0, parts = 0 }, onClose)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Game = Shared:WaitForChild("Game")
local data = require(Game.data) :: any
local packs = require(Shared:WaitForChild("PackNames")).apply(require(Game.bucksPacks)) :: any
local Ui = require(script.Parent.Parent.Ui)
local Motion = require(script.Parent.Parent.Motion)
local Icons = require(script.Parent.Parent.Icons)
local Thumb = require(script.Parent.Parent.Thumb) :: any
local Juice = require(script.Parent.Parent.Juice)
local RarityBg = require(script.Parent.Parent.RarityBg) :: any
local Sfx = require(script.Parent.Parent.Sounds.Sfx)
local Pictures = require(Shared:WaitForChild("Pictures")) :: any
local Tex = require(Shared:WaitForChild("AuraTextures")) :: any
local Kit = require(script.Parent.Kit)

local PackOpen = {}

export type Opts = {
	head: string,
	pack: string?, -- the pack's id (its name and picture on the pack); nil: a plain gift pack
	cars: { string }?,
	gems: number?,
	coins: number?,
	parts: number?,
	button: string?,
}

-- The timeline (seconds). Kept short: about two and a half seconds from tap to button.
local T = {
	drop = 0.0, -- the pack falls in
	shake = 0.42, -- and starts shaking, harder and harder
	burst = 1.2, -- it tears open: flash, rays, confetti
	cards = 1.32, -- the cards fly out (each STAGGER later)
	flip = 1.72, -- and flip (each STAGGER later)
	title = 1.95, -- at the earliest (after the last card's flip)
	-- (the button 0.4 after the title; settled 0.85 after that: Reduced Motion shows that moment)
}
local STAGGER = 0.2
PackOpen.T = T

-- The pack's colours and the cards' backs (the mockup's red and gold).
local RED = { Color3.fromHex("#ff6b4a"), Color3.fromHex("#d3262f"), Color3.fromHex("#8e1230") }
local GOLD = Color3.fromHex("#ffd84a")
local GOLD_DARK = Color3.fromHex("#b8680a")
-- Each card's face: top, bottom, the edge under it, and its rays' colour and rank.
local FACES = {
	car = { "#ff8a6a", "#c81e34", "#7a0f25", "#ffe27a", "legendary" },
	bucks = { "#9fe6ff", "#2a8fe0", "#123f8a", "#bdf3ff", "epic" },
	coin = { "#ffe27a", "#f0a21a", "#9a5a06", "#fff3b0", "epic" },
	parts = { "#d7e0e6", "#7d8f9c", "#3e4b55", "#ffffff", "rare" },
}

local function clamp01(x: number): number
	return math.clamp(x, 0, 1)
end
-- How far t is through [a, b], 0..1.
local function seg(t: number, a: number, b: number): number
	return clamp01((t - a) / (b - a))
end
local function quintOut(x: number): number
	return 1 - (1 - x) ^ 5
end
local function quadIn(x: number): number
	return x * x
end
local function backOut(x: number, s: number?): number
	local k = s or 1.70158
	local y = x - 1
	return 1 + (k + 1) * y * y * y + k * y * y
end
local function lerp(a: number, b: number, x: number): number
	return a + (b - a) * x
end

-- Big white words with a thick dark outline (the game's Roblox-style labels; never TextScaled).
local function outlined(parent: Instance, text: string, size: number, props: { [string]: any }?): TextLabel
	local p: { [string]: any } = { Text = text, TextSize = size, TextColor3 = Ui.WHITE, Stroke = math.max(2, math.floor(size / 10)), StrokeColor = Ui.LINE, ZIndex = 6, Parent = parent }
	for k, v in props or {} do
		p[k] = v
	end
	return Ui.text(p)
end

local function fitSize(text: string, size: number, min: number, width: number): number
	while size > min and Ui.textWidth(text, size) > width do
		size -= 2
	end
	return size
end

-- The car itself (its real model, turned three-quarters), filling box.
local function carPicture(id: string, box: Frame, w: number, h: number)
	local def = data.carDef(id)
	local ok, vp = pcall(function()
		return Thumb.car(id, UDim2.fromScale(1, 1), { color = (def.colors or { "#1a1a1a" })[1] }, nil, nil, nil, nil, nil, nil, function(m: Model)
			local vpNow = m:FindFirstAncestorOfClass("ViewportFrame")
			if vpNow then
				Thumb.pose(vpNow, m, { yaw = 30, pitch = 14, aspect = w / h, fill = 0.98, middle = true })
			end
		end)
	end)
	if ok and vp then
		vp.ZIndex = box.ZIndex
		vp.Parent = box
	else
		Ui.text({ Text = "🚗", TextSize = math.floor(h * 0.55), Size = UDim2.fromScale(1, 1), ZIndex = box.ZIndex, Parent = box })
	end
end

-- A rounded block in the pack's red, a gold rim inside its edge and a soft gloss.
-- Room round each card inside its flip window for the rims (the back's gold stroke is 6 wide).
local RIM = 7

local function redCard(parent: Instance, name: string, size: UDim2, z: number): Frame
	local f = Ui.new("Frame", { Name = name, Size = size, BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, ZIndex = z, Parent = parent }, {
		Ui.corner(26),
		Ui.new("UIGradient", {
			Rotation = 45,
			Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, RED[1]), ColorSequenceKeypoint.new(0.55, RED[2]), ColorSequenceKeypoint.new(1, RED[3]) }),
		}),
		Ui.new("UIStroke", { Thickness = 6, Color = GOLD, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
	})
	return f
end

type Card = { kind: string, w: number, label: string, value: number?, car: string? }

-- Builds the card into overlay; returns set(t, live) and when everything has settled.
local function build(overlay: GuiObject, ctx: any, o: Opts, close: () -> ()): ((number, boolean) -> (), number)
	local cars = o.cars or {}
	local cards: { Card } = {}
	for _, id in cars do
		local def = data.carDef(id)
		table.insert(cards, { kind = "car", w = 300, label = if def then def.name else id, car = id })
	end
	if (o.gems or 0) > 0 then
		table.insert(cards, { kind = "bucks", w = 220, label = Ui.commas(o.gems or 0), value = o.gems })
	end
	if (o.coins or 0) > 0 then
		table.insert(cards, { kind = "coin", w = 220, label = Ui.commas(o.coins or 0), value = o.coins })
	end
	if (o.parts or 0) > 0 then
		table.insert(cards, { kind = "parts", w = 220, label = Ui.commas(o.parts or 0), value = o.parts })
	end
	-- The title slams down once the last card has turned (its fanfare clear of the flips' sounds).
	local titleAt = math.max(T.title, T.flip + (#cards - 1) * STAGGER + 0.35)
	local buttonAt = titleAt + 0.4
	local GAP = 26
	local rowW = (#cards - 1) * GAP
	for _, c in cards do
		rowW += c.w
	end
	local W = math.max(760, rowW + 80)
	local H = 620
	local MID = 300 -- the pack's and the cards' centre line
	local CARD_H = 330

	-- Shrunk to fit the screen (a phone), never grown.
	local hud = (ctx.gui :: Instance):FindFirstChildOfClass("UIScale") :: UIScale?
	local view = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
	local hs = if hud then hud.Scale else 1
	local fit = math.min(1, (view.X / hs - 20) / W, (view.Y / hs - 16) / H)
	local holder = Ui.new("Frame", { Name = "PackFit", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(W, H), BackgroundTransparency = 1, ZIndex = 2, Parent = overlay })
	Ui.new("UIScale", { Scale = fit, Parent = holder })

	-- The burst behind everything: golden rays, glow and sparkles (client/RarityBg) on a big
	-- see-through square centred on the pack, growing out as it tears open.
	local burstSize = math.max(W, H) * 1.7
	local burst = Ui.new("Frame", { Name = "Burst", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(W / 2, MID), Size = UDim2.fromOffset(burstSize, burstSize), BackgroundTransparency = 1, ZIndex = 1, Parent = holder })
	local burstScale = Ui.new("UIScale", { Scale = 0.3, Parent = burst })
	local bg = RarityBg.new(burst, { corner = 0, focus = Vector2.new(0.5, 0.5), ownBase = true, round = true })
	local bgShown = false

	-- The glow building up behind the shaking pack: the soft round glow picture (no hard edges).
	local glow = Ui.new("ImageLabel", { Name = "Glow", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(W / 2, MID), Size = UDim2.fromOffset(620, 620), BackgroundTransparency = 1, ImageColor3 = Color3.fromHex("#ffd95a"), ImageTransparency = 1, ZIndex = 2, Parent = holder }) :: ImageLabel
	local glowScale = Ui.new("UIScale", { Scale = 0.6, Parent = glow })
	local glowTex = Tex.glow
	if glowTex and glowTex.id ~= 0 then
		Pictures.set(glow, "Image", glowTex.id)
	end

	-- ── The pack ─────────────────────────────────────────────────────────────────────────────────
	local PW, PH = 260, 340
	local CUT = math.floor(PH * 0.44)
	local def = nil
	for _, p in packs.ALL_PACKS or {} do
		if p.id == o.pack then
			def = p
		end
	end
	if not def then
		for _, p in packs.RETIRED_PACKS or {} do
			if p.id == o.pack then
				def = p
			end
		end
	end
	local packName = if def then def.name else "Gift"
	local isCarPack = def ~= nil and def.car ~= nil
	local topWords = string.upper(if isCarPack then (string.gsub(packName, " Pack$", "")) else packName)
	local pack = Ui.new("Frame", { Name = "Pack", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(W / 2, MID), Size = UDim2.fromOffset(PW, PH), BackgroundTransparency = 1, ZIndex = 8, Parent = holder })
	local packScale = Ui.new("UIScale", { Scale = 1, Parent = pack })
	-- The pack is drawn twice, each copy in a window showing one half; tearing moves the windows.
	local function half(name: string, y: number, h: number): (Frame, Frame)
		local piece = Ui.new("Frame", { Name = name, Position = UDim2.fromOffset(0, y), Size = UDim2.fromOffset(PW, h), BackgroundTransparency = 1, ZIndex = 8, Parent = pack })
		local window = Ui.new("Frame", { Name = "Window", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 8, Parent = piece })
		local art = redCard(window, "Art", UDim2.fromOffset(PW - 8, PH - 8), 8)
		art.Position = UDim2.fromOffset(4, 4 - y)
		local nameSize = fitSize(topWords, 44, 24, PW - 40)
		outlined(art, topWords, nameSize, { Name = "Name", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 22), Size = UDim2.new(1, -20, 0, 50), ZIndex = 9 })
		if isCarPack then
			outlined(art, "PACK", 36, { Name = "Pack", TextColor3 = GOLD, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -18), Size = UDim2.new(1, -20, 0, 44), ZIndex = 9 })
		end
		-- The torn edge: a row of little points along the cut (shown once it tears).
		local teeth = Ui.new("Frame", { Name = "Teeth", Position = UDim2.fromOffset(4, if y == 0 then h else 0), Size = UDim2.fromOffset(PW - 8, 0), BackgroundTransparency = 1, Visible = false, ZIndex = 8, Parent = piece })
		local n = 11
		for i = 0, n - 1 do
			local x = (i + 0.5) / n
			local shade = RED[1]:Lerp(RED[3], 0.15 + 0.7 * x)
			Ui.new("Frame", {
				Name = "Point",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(x, 0, 0, if (i % 2 == 0) == (y == 0) then 3 else -3),
				Size = UDim2.fromOffset(17, 17),
				Rotation = 45,
				BackgroundColor3 = shade,
				BorderSizePixel = 0,
				ZIndex = 8,
				Parent = teeth,
			})
		end
		return piece, teeth
	end
	local topPiece, topTeeth = half("Top", 0, CUT)
	local botPiece, botTeeth = half("Bottom", CUT, PH - CUT)
	-- The prize's picture on the pack, over both halves (gone as it tears: the card shows it).
	local packPic = Ui.new("Frame", { Name = "Picture", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(PW / 2, PH * 0.52), Size = UDim2.fromOffset(PW - 30, 170), BackgroundTransparency = 1, ZIndex = 10, Parent = pack })
	if isCarPack and def.car and data.carDef(def.car) then
		carPicture(def.car, packPic, PW - 30, 170)
	else
		local icon = Icons.picture("bucks", packPic, 150)
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.fromScale(0.5, 0.5)
		icon.ZIndex = 10
	end
	local packShine = Ui.new("Frame", { Name = "Sheen", Position = UDim2.fromOffset(4, 4), Size = UDim2.fromOffset(PW - 8, PH - 8), BackgroundColor3 = Ui.WHITE, BackgroundTransparency = 0.35, BorderSizePixel = 0, ZIndex = 11, Parent = pack }, {
		Ui.corner(26),
	})
	local sheenGrad = Ui.new("UIGradient", { Rotation = 25, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.42, 1), NumberSequenceKeypoint.new(0.5, 0.3), NumberSequenceKeypoint.new(0.58, 1), NumberSequenceKeypoint.new(1, 1) }), Offset = Vector2.new(-1, 0), Parent = packShine })

	-- ── The cards ────────────────────────────────────────────────────────────────────────────────
	type Built = { slot: Frame, scale: UIScale, flipper: Frame, back: Frame, front: Frame, x: number, count: TextLabel?, c: Card, bg: any, shown: boolean }
	local built: { Built } = {}
	local x = (W - rowW) / 2
	for _, c in cards do
		local cx = x + c.w / 2
		x += c.w + GAP
		local slot = Ui.new("Frame", { Name = "Card_" .. c.kind, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(cx, MID), Size = UDim2.fromOffset(c.w, CARD_H), BackgroundTransparency = 1, ZIndex = 5, Parent = holder })
		local scale = Ui.new("UIScale", { Scale = 1, Parent = slot })
		-- The flip: this window narrows to nothing and opens again on the other side. The card's
		-- body is sized by scale (it squeezes, keeping its round corners); what's on it is sized in
		-- offsets round the middle, so the narrowing window cuts it rather than squashing it.
		local flipper = Ui.new("Frame", { Name = "Flip", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, RIM * 2, 1, RIM * 2), BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 5, Parent = slot })
		-- (The cards sit RIM inside the window, so the clipping never trims their rims.)
		local back = redCard(flipper, "Back", UDim2.new(1, -RIM * 2, 1, -RIM * 2), 5)
		back.AnchorPoint = Vector2.new(0.5, 0.5)
		back.Position = UDim2.fromScale(0.5, 0.5)
		outlined(back, "?", 96, { Name = "Mark", TextColor3 = GOLD, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(c.w, 120), ZIndex = 6 })
		local look = FACES[c.kind]
		-- The face: its colour on a darker edge, rays turning behind the prize.
		local front = Ui.new("Frame", { Name = "Front", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -RIM * 2, 1, -RIM * 2), BackgroundColor3 = Color3.fromHex(look[3]), BorderSizePixel = 0, Visible = false, ZIndex = 5, Parent = flipper }, { Ui.corner(26) })
		local face = Ui.new("Frame", { Name = "Face", Size = UDim2.new(1, 0, 1, -8), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, ZIndex = 5, Parent = front }, {
			Ui.corner(26),
			Ui.gradient(look[1], look[2]),
			Ui.new("UIStroke", { Thickness = 4, Color = Ui.WHITE, Transparency = 0.55, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
		})
		local cardBg = RarityBg.new(face, { corner = 26, focus = Vector2.new(0.5, 0.4), ownBase = true })
		local count: TextLabel? = nil
		if c.kind == "car" and c.car then
			local box = Ui.new("Frame", { Name = "Car", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 132), Size = UDim2.fromOffset(c.w - 20, 200), BackgroundTransparency = 1, ZIndex = 6, Parent = face })
			carPicture(c.car, box, c.w - 20, 200)
			-- The name, on up to two lines, as big as fits.
			local name = c.label
			local size = fitSize(name, 38, 30, c.w - 28)
			local two = Ui.textWidth(name, size) > c.w - 28
			outlined(face, name, size, { Name = "Name", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16), Size = UDim2.fromOffset(c.w - 24, if two then 70 else 44), TextWrapped = two })
		else
			local icon = Icons.picture(c.kind, face, 128)
			icon.AnchorPoint = Vector2.new(0.5, 0.5)
			icon.Position = UDim2.new(0.5, 0, 0, 128)
			icon.ZIndex = 6
			local size = fitSize(c.label, 50, 30, c.w - 28)
			count = outlined(face, c.label, size, { Name = "Count", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -18), Size = UDim2.fromOffset(c.w - 16, 60) })
		end
		table.insert(built, { slot = slot, scale = scale, flipper = flipper, back = back, front = front, x = cx, count = count, c = c, bg = cardBg, shown = false })
	end

	-- ── The title and the button ─────────────────────────────────────────────────────────────────
	local headSize = fitSize(o.head, 56, 34, W - 40)
	local title = outlined(holder, o.head, headSize, { Name = "Title", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(W / 2, 44), Size = UDim2.fromOffset(W - 20, 70), ZIndex = 12 })
	local titleScale = Ui.new("UIScale", { Scale = 1, Parent = title })
	local label = o.button or "Continue"
	local btn = Ui.buy({ Name = "Done", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(W / 2, H - 46), Size = UDim2.fromOffset(math.max(260, Ui.textWidth(label, 36) + 80), 72), ZIndex = 12, Parent = holder }, label, "green", close, 36)
	local btnFace = btn:FindFirstChild("Face") :: GuiObject?
	if btnFace then
		Ui.shine(btnFace, 2.2)
	end
	local btnScale = Ui.new("UIScale", { Scale = 1, Parent = btn })

	-- The white flash as it tears (over everything, the whole screen).
	local flash = Ui.new("Frame", { Name = "Flash", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromHex("#fffbe8"), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 30, Parent = overlay })

	-- ── The timeline ─────────────────────────────────────────────────────────────────────────────
	local fired: { [string]: boolean } = {}
	local lastOpened = -1
	local function once(key: string, at: number, t: number, live: boolean, fn: () -> ())
		if t >= at and not fired[key] then
			fired[key] = true
			if live then
				pcall(fn)
			end
		end
	end
	local function set(t: number, live: boolean)
		-- The pack: drops in with a bounce, then shakes, faster and harder, jumping a little, and
		-- swells; the glow behind it builds.
		local d = seg(t, T.drop, T.shake)
		local sh = seg(t, T.shake, T.burst)
		local opened = seg(t, T.burst, T.burst + 0.5)
		local jx = math.sin(t * (38 + sh * 34)) * sh * sh * 10
		local jy = if sh > 0 and sh < 1 then -math.abs(math.sin(t * 11)) * sh * 12 else 0
		pack.Visible = d > 0 and opened < 1
		pack.Position = UDim2.fromOffset(W / 2 + jx, MID + lerp(-420, 0, backOut(d, 1.6)) + jy)
		packScale.Scale = lerp(0.6, 1, quintOut(d)) * (1 + sh * 0.1)
		-- The sheen sliding across the pack while it shakes.
		sheenGrad.Offset = Vector2.new(-1 + 2 * ((t * 0.9) % 1.4) / 1.4 * 1.4, 0)
		packShine.Visible = opened <= 0
		-- Tearing: the halves fly apart (top up and left, bottom down and right) and fade.
		local fly = quintOut(opened)
		topPiece.Position = UDim2.fromOffset(-fly * 150, -fly * 230)
		botPiece.Position = UDim2.fromOffset(fly * 150, CUT + fly * 260)
		topTeeth.Visible = opened > 0
		botTeeth.Visible = opened > 0
		packPic.Visible = opened <= 0
		for _, piece in (if opened ~= lastOpened then { topPiece, botPiece } else {}) :: { Frame } do
			for _, g in piece:GetDescendants() do
				if g:IsA("Frame") and g.Name ~= "Window" and g.Name ~= "Teeth" then
					local base = g:GetAttribute("BaseT")
					if base == nil then
						base = g.BackgroundTransparency
						g:SetAttribute("BaseT", base)
					end
					g.BackgroundTransparency = lerp(base :: number, 1, opened)
				elseif g:IsA("TextLabel") then
					g.TextTransparency = opened
					local s = g:FindFirstChildOfClass("UIStroke")
					if s then
						s.Transparency = opened
					end
				elseif g:IsA("UIStroke") then
					g.Transparency = opened
				end
			end
		end
		lastOpened = opened
		-- The glow: builds while it shakes, flares as it tears, settles to a soft halo.
		local flare = math.sin(seg(t, T.burst, T.burst + 0.8) * math.pi)
		local glowA = clamp01(sh * 0.7 + flare * 0.6)
		glowScale.Scale = 0.6 + sh * 0.5 + quintOut(opened) * 0.9
		glow.ImageTransparency = 1 - glowA * 0.85
		glow.Visible = glowA > 0.01
		-- The rays burst out behind and keep turning (RarityBg turns them).
		burst.Visible = t >= T.burst
		burstScale.Scale = lerp(0.3, 1, quintOut(seg(t, T.burst, T.burst + 0.5)))
		if t >= T.burst and not bgShown then
			bgShown = true
			bg:show({ rank = "legendary", color = Color3.fromHex("#ffe27a") }, not live)
		end
		local f = seg(t, T.burst + 0.02, T.burst + 0.45)
		flash.BackgroundTransparency = if f > 0 and f < 1 then lerp(0.15, 1, quintOut(f)) else 1
		-- The cards: fly out of the pack's middle to their places, face down, growing; then flip.
		for i, b in built do
			local q = seg(t, T.cards + (i - 1) * STAGGER * 0.9, T.cards + 0.55 + (i - 1) * STAGGER * 0.9)
			b.slot.Visible = q > 0
			local qe = quintOut(q)
			b.slot.Position = UDim2.fromOffset(lerp(W / 2, b.x, qe), MID + lerp(10, 0, qe))
			b.scale.Scale = lerp(0.2, 1, backOut(q, 1.7))
			-- The flip: the back narrows away (speeding up), the face opens out (slowing, a little
			-- past, then back).
			local at = T.flip + (i - 1) * STAGGER
			local a = seg(t, at, at + 0.14)
			local z = seg(t, at + 0.14, at + 0.42)
			local showFront = t >= at + 0.14
			b.back.Visible = not showFront
			b.front.Visible = showFront
			local wide = if showFront then backOut(z, 1.4) else 1 - quadIn(a)
			local open = math.max(0, wide)
			b.flipper.Size = UDim2.new(open, math.round(RIM * 2 * open), 1, RIM * 2)
			b.flipper.Visible = open > 0.06 -- (edge on: nothing to see, and no sliver of rim)
			if showFront and not b.shown then
				b.shown = true
				b.bg:show({ rank = FACES[b.c.kind][5], color = Color3.fromHex(FACES[b.c.kind][4]) }, not live)
			end
			once("flip" .. i, at + 0.14, t, live, function()
				-- (The rarest-sounding reveal for a car, a bright one for the rest.)
				Sfx.crate.reveal(if b.c.kind == "car" then 3 else 1, b.c.kind == "coin")
				local c = Juice.centerOf(b.slot)
				if c then
					Juice.sparkles(c, { count = 10, spread = 2, quiet = true })
				end
			end)
			-- Counting up once face up, with a pop as it lands.
			if b.count and b.c.value then
				local k = seg(t, at + 0.3, at + 1.0)
				b.count.Text = Ui.commas(math.floor(b.c.value * quintOut(k) + 0.5))
				local land = seg(t, at + 1.0, at + 1.3)
				local cs = Motion.scaleOf(b.count)
				cs.Scale = if land > 0 and land < 1 then 1 + 0.25 * math.sin(land * math.pi) else 1
				once("count" .. i, at + 0.3, t, live, function()
					Sfx.coins(b.c.value)
				end)
			end
		end
		-- The title slams down from big; the button pops in.
		local ti = seg(t, titleAt, titleAt + 0.35)
		title.Visible = ti > 0
		titleScale.Scale = lerp(2.2, 1, backOut(ti, 2.2))
		local bt = seg(t, buttonAt, buttonAt + 0.3)
		btn.Visible = bt > 0
		btnScale.Scale = lerp(0.3, 1, backOut(bt, 2.2)) * (1 + (if t > buttonAt + 0.6 then math.sin((t - buttonAt - 0.6) * 4) * 0.025 else 0))

		-- Sounds and confetti, once each.
		once("drop", T.drop + 0.05, t, live, function()
			Sfx.menuOpen()
		end)
		once("charge", T.shake, t, live, function()
			Sfx.crate.charge(T.burst - T.shake + 0.1)
		end)
		once("burst", T.burst, t, live, function()
			Sfx.crate.open("diamond")
			local c = Juice.centerOf(burst)
			if c then
				Juice.confetti(c, { count = 90, power = 1.25, spread = 3.2 })
				Juice.sparkles(c, { count = 16, spread = 3 })
			end
		end)
		once("title", titleAt + 0.12, t, live, function()
			Sfx.rescue.fanfare(true)
			Juice.celebrate(2)
		end)
	end
	return set, buttonAt + 0.85
end

-- The last card's set(t, live), for tools/emulate/packopen (draws any moment of it).
PackOpen.debugSet = nil :: ((number, boolean) -> ())?

function PackOpen.show(ctx: any, o: Opts, onClose: () -> ()): Instance
	local overlay: Instance
	local function close()
		if Kit.closing(overlay) then
			return
		end
		Kit.dismiss(overlay)
		onClose()
	end
	-- (Tapping the dim doesn't close it mid-burst: only the button, once it's there.)
	overlay = Kit.overlay(ctx, false)
	local set, settled = build(overlay :: GuiObject, ctx, o, close)
	PackOpen.debugSet = set
	if Motion.live() then
		set(0, true)
		local t0 = os.clock()
		local done = false
		Motion.loop(overlay, function()
			if done then
				return
			end
			local t = os.clock() - t0
			set(t, true)
			-- (After the end only the button breathes: RarityBg and the shine keep their own loops.)
			if t > settled + 4 then
				done = true
			end
		end)
	else
		set(settled, false)
		pcall(Sfx.rescue.fanfare, true)
	end
	return overlay
end

return PackOpen
