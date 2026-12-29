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
local UIMotion = require(script.Parent.Parent.UIMotion)
local Glide = require(script.Parent.Parent.Glide)
local Icons = require(script.Parent.Parent.Icons)
local Thumb = require(script.Parent.Parent.Thumb) :: any
local Juice = require(script.Parent.Parent.Juice)
local RarityBg = require(script.Parent.Parent.RarityBg) :: any
local Sfx = require(script.Parent.Parent.Sounds.Sfx)
local Pictures = require(Shared:WaitForChild("Pictures")) :: any
local Tex = require(Shared:WaitForChild("AuraTextures")) :: any
local Kit = require(script.Parent.Kit)
local Arrive = require(script.Parent.Parent.Arrive)

local PackOpen = {}

export type Opts = {
	head: string,
	pack: string?, -- the pack's id (its name and picture on the pack); nil: a plain gift pack
	cars: { string }?,
	gems: number?,
	coins: number?,
	parts: number?,
	button: string?,
	-- Prizes of any kind (Lucky Roll pulls, crate prizes): each its own card in its rarity's
	-- colour with its exact picture. Up to 5 in a row; 6 to 10 in two rows.
	items: { Item }?,
	-- What opens: "pack" (the red gift pack, the default), "orb" (a glowing orb in the burst's
	-- colour that cracks in two: the Lucky Roll), "none" (it opened already, the crate in the
	-- Crate Depot: the cards burst straight out).
	opener: string?,
	-- The rays' rarity and colour (default the gold Legendary burst).
	burst: { rank: string, color: Color3, rainbow: boolean? }?,
	-- Seconds from the opener landing to its burst (default T.burst - T.shake).
	charge: number?,
	-- A show of its own on the same timeline (Popups/RollShow): given the stage, returns what draws
	-- the moment t. It is the opener and the burst: the pack, its glow and the rays aren't drawn, and
	-- it brings its own burst and title sounds and confetti.
	scene: ((stage: any) -> (number, boolean) -> ())?,
	-- A second button beside the main one (e.g. "Open again").
	again: { label: string, onClick: () -> () }?,
}

export type Item = {
	name: string,
	rank: string, -- common .. divine (client/RarityBg's looks)
	color: Color3, -- the rarity's colour
	tag: string?, -- the words over the card (its rarity)
	chips: { string }?, -- short lines under the name ("1 in 25M", "NEW CAR!")
	art: (box: Frame, w: number, h: number) -> (), -- draws the exact prize into box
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
local BASE = T

-- The pack's colours and the cards' backs (the mockup's red and gold).
local RED = { Color3.fromHex("#ff6b4a"), Color3.fromHex("#d3262f"), Color3.fromHex("#8e1230") }
local GOLD = Color3.fromHex("#ffd84a")
local NIGHT = Color3.fromHex("#0b0f1f") -- the dark a show's card back falls away to
local GOLD_DARK = Color3.fromHex("#b8680a")
-- Each card's face: top, bottom, the edge under it, and its rays' colour and rank.
local FACES = {
	car = { "#ff8a6a", "#c81e34", "#7a0f25", "#ffe27a", "legendary" },
	bucks = { "#9fe6ff", "#2a8fe0", "#123f8a", "#bdf3ff", "epic" },
	coin = { "#ffe27a", "#f0a21a", "#9a5a06", "#ffec8a", "epic" },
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

local function redCard(parent: Instance, name: string, size: UDim2, z: number, orb: Color3?, own: { Color3 }?): Frame
	-- (orb: a round glowing ball in that colour instead, the Lucky Roll's.)
	local cols = if orb then { orb:Lerp(Color3.new(1, 1, 1), 0.55), orb, orb:Lerp(Color3.new(0, 0, 0), 0.45) } else own or RED
	local f = Ui.new("Frame", { Name = name, Size = size, BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, ZIndex = z, Parent = parent }, {
		Ui.new("UICorner", { CornerRadius = if orb then UDim.new(0.5, 0) else UDim.new(0, 26) }),
		Ui.new("UIGradient", {
			Rotation = 45,
			Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, cols[1]), ColorSequenceKeypoint.new(0.55, cols[2]), ColorSequenceKeypoint.new(1, cols[3]) }),
		}),
		Ui.new("UIStroke", { Thickness = 6, Color = if orb then Ui.WHITE else GOLD, Transparency = if orb then 0.3 else 0, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
	})
	return f
end

type Card = { kind: string, w: number, label: string, value: number?, car: string?, item: Item?, look: { string }? }

-- Builds the card into overlay; returns set(t, live) and when everything has settled.
local function build(overlay: GuiObject, ctx: any, o: Opts, close: () -> ()): ((number, boolean) -> (), number)
	-- (A longer charge moves everything after it.)
	local T = BASE
	if o.charge then
		local later = o.charge - (BASE.burst - BASE.shake)
		T = table.clone(BASE)
		for _, k in { "burst", "cards", "flip", "title" } do
			(T :: any)[k] += later
		end
	end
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
	local items = o.items or {}
	for _, it in items do
		table.insert(cards, { kind = "item", w = if #items == 1 then 320 elseif #items > 5 then 196 else 230, label = it.name, item = it })
	end
	-- Small item cards (two rows) all name their prizes at one size: the largest every name fits
	-- at on one line, or 22 on up to two lines.
	local smallName = 24
	if #items > 5 then
		for _, it in items do
			if Ui.textWidth(it.name, 24) > 196 - 24 then
				smallName = 22
			end
		end
	end
	local opener = o.opener or "pack"
	-- (Up to 5 cards in a row; more go in two rows.)
	local perRow = if #cards > 5 then math.ceil(#cards / 2) else #cards
	local rows = math.ceil(#cards / math.max(1, perRow))
	-- The title slams down once the last card has turned (its fanfare clear of the flips' sounds).
	local titleAt = math.max(T.title, T.flip + (#cards - 1) * STAGGER + 0.35)
	local buttonAt = titleAt + 0.4
	local GAP = 26
	local function widthOf(from: number, to: number): number
		local w = (to - from) * GAP
		for i = from, to do
			w += cards[i].w
		end
		return w
	end
	local rowW = widthOf(1, math.min(#cards, perRow))
	local W = math.max(760, rowW + 80)
	local CARD_H = if rows > 1 then 262 else 330
	local H = 620 + (rows - 1) * (CARD_H + GAP) - (if rows > 1 then 2 * (330 - CARD_H) else 0)
	local MID = 300 -- the pack's and the cards' centre line
	if rows > 1 then
		MID = 110 + (rows * CARD_H + (rows - 1) * GAP) / 2
	end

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
	local orbColor = if opener == "orb" then (if o.burst then o.burst.color else GOLD) else nil
	local PW, PH = if orbColor then 230 else 260, if orbColor then 230 else 340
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
	local topWords = if orbColor then "" else string.upper(if isCarPack then (string.gsub(packName, " Pack$", "")) else packName)
	local pack = Ui.new("Frame", { Name = "Pack", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(W / 2, MID), Size = UDim2.fromOffset(PW, PH), BackgroundTransparency = 1, ZIndex = 8, Parent = holder })
	local packScale = Ui.new("UIScale", { Scale = 1, Parent = pack })
	-- The pack is drawn twice, each copy in a window showing one half; tearing moves the windows.
	local function half(name: string, y: number, h: number): (Frame, Frame)
		local piece = Ui.new("Frame", { Name = name, Position = UDim2.fromOffset(0, y), Size = UDim2.fromOffset(PW, h), BackgroundTransparency = 1, ZIndex = 8, Parent = pack })
		local window = Ui.new("Frame", { Name = "Window", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 8, Parent = piece })
		local art = redCard(window, "Art", UDim2.fromOffset(PW - 8, PH - 8), 8, orbColor)
		art.Position = UDim2.fromOffset(4, 4 - y)
		local nameSize = fitSize(topWords, 44, 24, PW - 40)
		outlined(art, topWords, nameSize, { Visible = topWords ~= "", Name = "Name", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 22), Size = UDim2.new(1, -20, 0, 50), ZIndex = 9 })
		if isCarPack then
			outlined(art, "PACK", 36, { Name = "Pack", TextColor3 = GOLD, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -18), Size = UDim2.new(1, -20, 0, 44), ZIndex = 9 })
		end
		-- The torn edge: a row of little points along the cut (shown once it tears).
		local teeth = Ui.new("Frame", { Name = "Teeth", Position = UDim2.fromOffset(4, if y == 0 then h else 0), Size = UDim2.fromOffset(PW - 8, 0), BackgroundTransparency = 1, Visible = false, ZIndex = 8, Parent = piece })
		local n = if orbColor then 0 else 11 -- (an orb cracks clean: no torn paper)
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
	if orbColor then
		-- A big gold question mark in the orb: what's in it?
		outlined(packPic, "?", 120, { Name = "Mark", TextColor3 = GOLD, Size = UDim2.fromScale(1, 1), ZIndex = 10 })
	elseif isCarPack and def.car and data.carDef(def.car) then
		carPicture(def.car, packPic, PW - 30, 170)
	else
		local icon = Icons.picture("bucks", packPic, 150)
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.fromScale(0.5, 0.5)
		icon.ZIndex = 10
	end
	local packShine = Ui.new("Frame", { Name = "Sheen", Position = UDim2.fromOffset(4, 4), Size = UDim2.fromOffset(PW - 8, PH - 8), BackgroundColor3 = Ui.WHITE, BackgroundTransparency = 0.35, BorderSizePixel = 0, ZIndex = 11, Parent = pack }, {
		Ui.new("UICorner", { CornerRadius = if orbColor then UDim.new(0.5, 0) else UDim.new(0, 26) }),
	})
	local sheenGrad = Ui.new("UIGradient", { Rotation = 25, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.42, 1), NumberSequenceKeypoint.new(0.5, 0.3), NumberSequenceKeypoint.new(0.58, 1), NumberSequenceKeypoint.new(1, 1) }), Offset = Vector2.new(-1, 0), Parent = packShine })

	-- ── The cards ────────────────────────────────────────────────────────────────────────────────
	type Built = { slot: Frame, scale: UIScale, flipper: Frame, back: Frame, front: Frame, x: number, y: number, count: TextLabel?, c: Card, bg: any, shown: boolean }
	local built: { Built } = {}
	for i, c in cards do
		-- Its row (the second row centred under the first) and its place along it.
		local row = math.floor((i - 1) / math.max(1, perRow))
		local first = row * perRow + 1
		local last = math.min(#cards, first + perRow - 1)
		local cx = (W - widthOf(first, last)) / 2 + widthOf(first, i) - c.w / 2
		local cy = MID + (row - (rows - 1) / 2) * (CARD_H + GAP)
		local slot = Ui.new("Frame", { Name = "Card_" .. c.kind, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(cx, cy), Size = UDim2.fromOffset(c.w, CARD_H), BackgroundTransparency = 1, ZIndex = 5, Parent = holder })
		local scale = Ui.new("UIScale", { Scale = 1, Parent = slot })
		-- The flip: this window narrows to nothing and opens again on the other side. The card's
		-- body is sized by scale (it squeezes, keeping its round corners); what's on it is sized in
		-- offsets round the middle, so the narrowing window cuts it rather than squashing it.
		local flipper = Ui.new("Frame", { Name = "Flip", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, RIM * 2, 1, RIM * 2), BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 5, Parent = slot })
		-- (The cards sit RIM inside the window, so the clipping never trims their rims.)
		-- (A show's card is its prize's colour on the back too: the light it came out of.)
		local own = if o.scene and c.item then { c.item.color:Lerp(Color3.new(1, 1, 1), 0.25), c.item.color:Lerp(NIGHT, 0.25), c.item.color:Lerp(NIGHT, 0.62) } else nil
		local back = redCard(flipper, "Back", UDim2.new(1, -RIM * 2, 1, -RIM * 2), 5, nil, own)
		back.AnchorPoint = Vector2.new(0.5, 0.5)
		back.Position = UDim2.fromScale(0.5, 0.5)
		if o.scene then
			-- (Its mark is a picture: the card grows as it comes, and letters would jump in steps.)
			local mark = Ui.new("ImageLabel", { Name = "Show_garagemark", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(150, 150), BackgroundTransparency = 1, ZIndex = 6, Parent = back }) :: ImageLabel
			if Tex.garagemark and Tex.garagemark.id ~= 0 then
				Pictures.set(mark, "Image", Tex.garagemark.id)
			end
		end
		outlined(back, "?", 96, { Visible = o.scene == nil, Name = "Mark", TextColor3 = GOLD, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(c.w, 120), ZIndex = 6 })
		local it = c.item
		local look = FACES[c.kind]
		if it then
			look = { it.color:Lerp(Color3.new(1, 1, 1), 0.38):ToHex(), it.color:ToHex(), it.color:Lerp(Color3.new(0, 0, 0), 0.5):ToHex(), it.color:Lerp(Color3.new(1, 1, 1), 0.5):ToHex(), it.rank }
			c.look = look
		end
		-- The face: its colour on a darker edge, rays turning behind the prize.
		local front = Ui.new("Frame", { Name = "Front", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -RIM * 2, 1, -RIM * 2), BackgroundColor3 = Color3.fromHex(look[3]), BorderSizePixel = 0, Visible = false, ZIndex = 5, Parent = flipper }, { Ui.corner(26) })
		local face = Ui.new("Frame", { Name = "Face", Size = UDim2.new(1, 0, 1, -8), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, ZIndex = 5, Parent = front }, {
			Ui.corner(26),
			Ui.gradient(look[1], look[2]),
			Ui.new("UIStroke", { Thickness = 4, Color = Ui.WHITE, Transparency = 0.55, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
		})
		local cardBg = RarityBg.new(face, { corner = 26, focus = Vector2.new(0.5, 0.4), ownBase = true })
		local count: TextLabel? = nil
		if it then
			-- Its rarity over the top, the exact prize, its name (up to two lines) and its chips.
			local small = c.w < 240
			outlined(face, it.tag or string.upper(it.rank), if small then 22 else 28, { Name = "Tag", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 10), Size = UDim2.fromOffset(c.w - 16, 32) })
			-- (One card on its own: the prize big, Studio check 2026-12-21.)
			local artH = if small then CARD_H * 0.42 elseif #items == 1 then CARD_H * 0.56 else CARD_H * 0.48
			local box = Ui.new("Frame", { Name = "Prize", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, c.w / 2, 0, 44 + artH / 2), Size = UDim2.fromOffset(c.w - 20, artH), BackgroundTransparency = 1, ZIndex = 6, Parent = face })
			pcall(it.art, box, c.w - 20, artH)
			local chips = it.chips or {}
			local chipH = if small then 26 else 32
			local bottom = if #chips > 0 then chipH + 18 else 14
			local name = c.label
			-- (Too long at a readable size: two lines, the same size on every card of the row.)
			-- (The Lucky Roll's one card keeps a wider margin: GOLD LIBERTY BRAWLER ran edge to edge.)
			local room = c.w - (if #items == 1 then 48 else 24)
			local size = fitSize(name, if small then 26 else 36, if small then 24 elseif #items == 1 then 24 else 28, room)
			local two = Ui.textWidth(name, size) > room
			if two then
				size = if small then 22 else 28
			end
			-- Small cards share one size, and their names sit on one bottom line, whether they
			-- take one line or two.
			if small then
				size = smallName
			end
			outlined(face, name, size, { Name = "Name", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0, c.w / 2, 1, -bottom), Size = UDim2.fromOffset(if two and #items == 1 then room + 4 else c.w - 20, if two or small then size * 2 + 6 else size + 8), TextWrapped = two or small, TextYAlignment = if small then Enum.TextYAlignment.Bottom else nil })
			if #chips > 0 then
				local chipRow = Ui.new("Frame", { Name = "Chips", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0, c.w / 2, 1, -10), Size = UDim2.fromOffset(c.w - 12, chipH), BackgroundTransparency = 1, ZIndex = 6, Parent = face }, {
					Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 6) }),
				})
				local ts = if small then 17 else 22
				for k, words in chips do
					local w = Ui.textWidth(words, ts) + 22
					local chip = Ui.new("Frame", { Name = "Chip" .. k, LayoutOrder = k, Size = UDim2.fromOffset(w, chipH), BackgroundColor3 = if k == 1 then Color3.fromHex("#1a1030") else Ui.WHITE, BorderSizePixel = 0, ZIndex = 6, Parent = chipRow }, { Ui.round() })
					Ui.text({ Text = words, TextSize = ts, TextColor3 = if k == 1 then Color3.fromHex("#ffe27a") else it.color:Lerp(Color3.new(0, 0, 0), if it.color.G > 0.85 and it.color.B > 0.85 then 0.6 else 0.35), Size = UDim2.fromScale(1, 1), ZIndex = 7, Parent = chip })
				end
			end
		elseif c.kind == "car" and c.car then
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
		table.insert(built, { slot = slot, scale = scale, flipper = flipper, back = back, front = front, x = cx, y = cy, count = count, c = c, bg = cardBg, shown = false })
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
	local againBtn: Frame? = nil
	local againScale: UIScale? = nil
	if o.again then
		-- Two buttons side by side: the second (blue) on the left, the main one on the right.
		local again = o.again
		local aw = math.max(240, Ui.textWidth(again.label, 32) + 70)
		local bw = btn.Size.X.Offset
		local both = aw + 20 + bw
		local second = Ui.buy({ Name = "Again", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(W / 2 - both / 2 + aw / 2, H - 46), Size = UDim2.fromOffset(aw, 72), ZIndex = 12, Parent = btn.Parent }, again.label, "garage", function()
			close()
			again.onClick()
		end, 32)
		btn.Position = UDim2.fromOffset(W / 2 + both / 2 - bw / 2, H - 46)
		againScale = Ui.new("UIScale", { Scale = 1, Parent = second })
		againBtn = second
	end

	-- (After a crate opening the title and button glide up and fade in at full size, as the depot's
	-- own words do: growing, the letters stepped from size to size. Kegan 2026-12-28.)
	local soft: { Arrive.Item }? = nil
	if opener == "none" and not o.scene then
		soft = { Arrive.new(title, { delay = titleAt, len = 0.65, dy = 30, span = H }), Arrive.new(btn, { delay = if againBtn then buttonAt + 0.08 else buttonAt, len = 0.55, dy = 24, span = H }) }
		if againBtn then
			table.insert(soft :: { Arrive.Item }, Arrive.new(againBtn, { delay = buttonAt, len = 0.55, dy = 24, span = H }))
		end
	end

	-- The white flash as it tears (over everything, the whole screen); a faint one with Settings >
	-- Reduce flashing on.
	-- (A scene has its own light as it arrives, and a view worth seeing: only a glint of it there.)
	local flashFrom = if Motion.calmFlash() then (if o.scene then 0.92 else 0.85) elseif o.scene then 0.72 else 0.15
	local flash = Ui.new("Frame", { Name = "Flash", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Ui.WHITE, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 30, Parent = overlay })

	-- The show, if it has one, behind and round all this.
	local scene: ((number, boolean) -> ())? = nil
	if o.scene then
		local back = Ui.new("Frame", { Name = "Back", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 1, Parent = overlay })
		scene = o.scene({
			back = back,
			holder = holder,
			W = W,
			H = H,
			mid = MID,
			reach = (view / (hs * fit)).Magnitude / 2,
			burst = T.burst,
			title = titleAt,
		})
	end

	-- A show's words arrive by gliding up into place as they fade in, always at their full size:
	-- letters that grow are redrawn at whole sizes, and that reads as choppy.
	local glides: { { at: number, dy: number, inst: GuiObject, home: UDim2, parts: { { any } } } } = {}
	local function glide(inst: GuiObject, at: number, dy: number)
		local parts: { { any } } = {}
		local all = inst:GetDescendants()
		table.insert(all, inst)
		for _, d in all do
			if d:IsA("TextLabel") then
				table.insert(parts, { d, "TextTransparency", d.TextTransparency })
			end
			if d:IsA("UIStroke") then
				table.insert(parts, { d, "Transparency", d.Transparency })
			elseif d:IsA("GuiObject") and d.BackgroundTransparency < 1 then
				table.insert(parts, { d, "BackgroundTransparency", d.BackgroundTransparency })
			end
		end
		table.insert(glides, { at = at, dy = dy, inst = inst, home = inst.Position, parts = parts })
	end
	if o.scene then
		glide(title, titleAt, 18)
		for _, b in built do
			local face = b.front:FindFirstChild("Face")
			for i, name in { "Tag", "Name", "Chips" } do
				local words = face and face:FindFirstChild(name)
				if words then
					glide(words :: GuiObject, T.flip + 0.2 + i * 0.09, 14)
				end
			end
		end
	end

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
		if scene then
			scene(t, live)
		end
		pack.Visible = d > 0 and opened < 1 and opener ~= "none" and not scene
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
		glow.Visible = glowA > 0.01 and not scene
		-- The rays burst out behind and keep turning (RarityBg turns them).
		burst.Visible = t >= T.burst and not scene
		burstScale.Scale = lerp(0.3, 1, quintOut(seg(t, T.burst, T.burst + 0.5)))
		if t >= T.burst and not bgShown and not scene then
			bgShown = true
			bg:show(o.burst or { rank = "legendary", color = Color3.fromHex("#ffe27a") }, not live)
		end
		local f = seg(t, T.burst + 0.02, T.burst + 0.45)
		-- (Nothing tears open after a crate opening: a flash there came from nowhere.)
		flash.BackgroundTransparency = if f > 0 and f < 1 and not soft then lerp(flashFrom, 1, quintOut(f)) else 1
		-- The cards: fly out of the pack's middle to their places, face down, growing; then flip.
		for i, b in built do
			local q = seg(t, T.cards + (i - 1) * STAGGER * 0.9, T.cards + 0.55 + (i - 1) * STAGGER * 0.9)
			b.slot.Visible = q > 0
			local qe = quintOut(q)
			b.slot.Position = UDim2.fromOffset(lerp(W / 2, b.x, qe), lerp(MID + 10, b.y, qe))
			if scene then
				-- Out of the garage: from the back of the room, up to you, slowing as it comes. (Full
				-- size before it turns over, so nothing on its face is ever resized.)
				local near = quintOut(seg(t, T.cards - 0.06, T.flip - 0.02))
				b.slot.Visible = t > T.cards - 0.06
				b.slot.Position = UDim2.fromOffset(b.x, b.y + 74 * (1 - near))
				b.scale.Scale = lerp(0.3, 1, near)
			elseif soft then
				-- (Dealt up from under the screen, at full size.)
				b.slot.Position = UDim2.fromOffset(lerp(W / 2, b.x, qe), lerp(H + CARD_H, b.y, qe))
			else
				b.scale.Scale = lerp(0.2, 1, backOut(q, 1.7))
			end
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
				local lk = b.c.look or FACES[b.c.kind]
				b.bg:show({ rank = lk[5], color = Color3.fromHex(lk[4]) }, not live)
			end
			once("flip" .. i, at + 0.14, t, live, function()
				-- (The rarest-sounding reveal for a car, a bright one for the rest.)
				local rk = if b.c.item then b.c.item.rank else nil
				local lvl = if rk == "common" or rk == "uncommon" or rk == "rare" then 1 elseif rk == "epic" then 2 elseif rk then 3 elseif b.c.kind == "car" then 3 else 1
				Sfx.crate.reveal(lvl, b.c.kind == "coin")
				local c = Juice.centerOf(b.slot)
				if c then
					Juice.sparkles(c, { count = 10, spread = 2, quiet = true })
				end
			end)
			-- Counting up once face up, lit as it lands.
			if b.count and b.c.value then
				local k = seg(t, at + 0.3, at + 1.0)
				b.count.Text = Ui.commas(math.floor(b.c.value * quintOut(k) + 0.5))
				once("land" .. i, at + 1.0, t, live, function()
					if not soft then
						UIMotion.bump(b.count)
					end
				end)
				once("count" .. i, at + 0.3, t, live, function()
					Glide.hold(b.count, Ui.commas(b.c.value))
					Sfx.coins(b.c.value)
				end)
			end
		end
		-- The title slams down from big and the button pops in (after a crate opening they glide in).
		local ti = seg(t, titleAt, titleAt + 0.35)
		if soft then
			for _, item in soft do
				item:pose(t)
			end
		else
			title.Visible = ti > 0
			titleScale.Scale = if scene then 1 else lerp(2.2, 1, backOut(ti, 2.2))
			for _, g in glides do
				local k = seg(t, g.at, g.at + 0.45)
				local e = quintOut(k)
				g.inst.Position = g.home + UDim2.fromOffset(0, g.dy * (1 - e))
				for _, p in g.parts do
					p[1][p[2]] = lerp(1, p[3], k * k * (3 - 2 * k))
				end
			end
			local bt = seg(t, buttonAt, buttonAt + 0.3)
			btn.Visible = bt > 0
			-- (Then it holds still, its light sweeping: a small pulse made the words jump, see Ui.shine.)
			-- (A show's button slides up from under the screen instead, never resized.)
			btnScale.Scale = if scene then 1 else lerp(0.3, 1, backOut(bt, 2.2))
			if scene then
				local rise = quintOut(seg(t, buttonAt, buttonAt + 0.6))
				btn.Position = UDim2.fromOffset(W / 2, H - 46 + (1 - rise) * (view.Y / (hs * fit) - H + 160) / 2)
			end
			if againBtn and againScale then
				againBtn.Visible = btn.Visible
				againScale.Scale = lerp(0.3, 1, backOut(bt, 2.2))
			end
		end

		-- Sounds and confetti, once each.
		-- (Opened already: no drop or charge, and the crate made its own bang.)
		if opener ~= "none" then
			once("drop", T.drop + 0.05, t, live, function()
				Sfx.menuOpen()
			end)
			once("charge", T.shake, t, live, function()
				Sfx.crate.charge(if scene then 1 else T.burst - T.shake + 0.1)
			end)
		end
		once("burst", T.burst, t, live, function()
			if opener ~= "none" and not scene then
				Sfx.crate.open("diamond")
			end
			local c = if scene then nil else Juice.centerOf(burst)
			if c then
				Juice.confetti(c, { count = 90, power = 1.25, spread = 3.2 })
				Juice.sparkles(c, { count = 16, spread = 3 })
			end
		end)
		once("title", titleAt + 0.12, t, live, function()
			if scene then
				return
			end
			Sfx.rescue.fanfare(true)
			Juice.celebrate(2)
		end)
	end
	-- Opened already: start just before the burst.
	local skip = if opener == "none" then T.burst - 0.15 else 0
	return function(t: number, live: boolean)
		set(t + skip, live)
	end, buttonAt + 0.85 - skip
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
			if t > settled + 4 and not o.scene then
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
