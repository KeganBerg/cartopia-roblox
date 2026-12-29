--!strict
-- The prize cards for the Catacombs' four levels (shared/SideQuests cata1..4, Kegan's prizes of
-- 2026-12-15): once a level's quest is paid, server/SideQuests sets "SideQuestNote"
-- "<n>|cata<k>|finish|...", and this card shows exactly what went in: the car itself (its real
-- model, turning), the trophy (its animated picture), the Inferno town theme, the coins, the gems
-- and the title as it shows over your head. Confetti and the win sound, like the sewer's card.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Game = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game")
local store = require(Game.store) :: any
local data = require(Game.data) :: any
local Quests = require(ReplicatedStorage.Shared:WaitForChild("SideQuests")) :: any
local Defs = require(ReplicatedStorage.Shared:WaitForChild("EventDefs")) :: any
local Cata = require(ReplicatedStorage.Shared:WaitForChild("Catacombs")) :: any
local Ui = require(script.Parent.Parent.Ui)
local Kit = require(script.Parent.Kit)
local Icons = require(script.Parent.Parent.Icons)
local Thumb = require(script.Parent.Parent.Thumb) :: any
local TrophyPic = require(script.Parent.Parent.TrophyPic) :: any
local Juice = require(script.Parent.Parent.Juice)
local Sfx = require(script.Parent.Parent.Sounds.Sfx)

local CataPrize = {}

local W = 380
local H2 = Color3.fromHex("#b3261e")
local HEADS = {
	cata1 = "Bone Halls cleared!",
	cata2 = "Drowned Crypts cleared!",
	cata3 = "Dungeons cleared!",
	cata4 = "Catacombs conquered!",
}

-- An amount with its item's picture, centred in a box of width w at x.
local function amount(card: Instance, kind: string, text: string, x: number, w: number, y: number)
	local tw = 40 + 8 + Ui.textWidth(text, 28)
	local holder = Ui.new("Frame", { Position = UDim2.fromOffset(x + (w - tw) / 2, y), Size = UDim2.fromOffset(tw, 44), BackgroundTransparency = 1, Parent = card })
	local pic = Icons.picture(kind, holder, 40)
	pic.Position = UDim2.fromOffset(0, 2)
	Ui.text({ Text = text, TextSize = 28, TextColor3 = Ui.INK, Position = UDim2.fromOffset(48, 0), Size = UDim2.new(1, -48, 1, 0), TextXAlignment = Enum.TextXAlignment.Left, Parent = holder })
end

-- The burning sky (bottom to top) over a strip of black ground `ground` of the picture tall. The
-- ground is part of the sky's own colours: a strip of its own stuck square corners out of the
-- picture's round ones.
function CataPrize.burning(ground: number): ColorSequence
	local black, fire = Color3.fromHex("#1c0806"), Color3.fromHex("#ff6a1a")
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, black),
		ColorSequenceKeypoint.new(ground, black),
		ColorSequenceKeypoint.new(ground + 0.01, fire),
		ColorSequenceKeypoint.new(1, Color3.fromHex("#3a0a06")),
	})
end

-- The Inferno theme's picture: scorched shops under a burning sky (as the Town colours card).
local function theme(parent: Instance, size: number, at: UDim2)
	local pic = Ui.new("Frame", { Name = "Theme", AnchorPoint = Vector2.new(0.5, 0.5), Position = at, Size = UDim2.fromOffset(size, size), BackgroundColor3 = Color3.fromHex("#2a0805"), ClipsDescendants = true, Parent = parent }, {
		Ui.corner(math.floor(size * 0.22)),
		Ui.stroke(2.5, Color3.fromHex("#14213d")),
	})
	Ui.new("UIGradient", { Color = CataPrize.burning(10 / size), Rotation = -90, Parent = pic })
	local hs = { 0.46, 0.62, 0.52 }
	for i = 1, 3 do
		local house = Ui.new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0.1 + (i - 1) * 0.28, 0, 1, -7), Size = UDim2.fromScale(0.24, hs[i]), BorderSizePixel = 0, BackgroundColor3 = Color3.fromHex(if i == 2 then "#3a1410" else "#4a1a12"), Parent = pic }, { Ui.corner(2) })
		Ui.new("Frame", { Size = UDim2.new(1, 0, 0, 3), BorderSizePixel = 0, BackgroundColor3 = Color3.fromHex("#ff7a2a"), Parent = house })
		Ui.new("Frame", { Position = UDim2.fromScale(0.2, 0.45), Size = UDim2.fromScale(0.6, 0.2), BorderSizePixel = 0, BackgroundColor3 = Color3.fromHex("#ffb04a"), Parent = house })
	end
	for k = 1, 6 do
		Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale((k * 0.157) % 1, 0.12 + (k * 0.23) % 0.4), Size = UDim2.fromOffset(4, 4), BackgroundColor3 = Color3.fromHex("#ffcf6a"), Parent = pic }, { Ui.round() })
	end
end

local function show(ctx: any, id: string, level: number, done: () -> ())
	local q = Quests.byId[id]
	local pay = Quests.reward(q, level)
	local prize = q.prize or {}
	local def = prize.car and data.carDef(prize.car)
	-- The things below the car: the trophy and the theme, side by side.
	local extras = {}
	if prize.trophy then
		table.insert(extras, "trophy")
	end
	if prize.theme then
		table.insert(extras, "theme")
	end
	local h = 18 + 40 + (if def then 128 + 34 else 0) + (if #extras > 0 then 112 else 0) + (if not def and #extras == 0 then 100 else 0) + 52 + (if q.title then 54 else 0) + 16 + 44 + 18
	local overlay = Kit.overlay(ctx, true)
	local card, face = Ui.shadowed({ Name = "Prize", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(W, h), ZIndex = 2, Parent = overlay }, {
		radius = 22,
		stroke = 4,
		drop = 0,
		dark = 0.25,
		color = Kit.PANEL,
		strokeColor = Kit.GOLD,
		class = "TextButton",
	})
	face.Selectable = false
	Kit.popIn(card)
	local y = 18
	-- (Sized to fit the card: "Drowned Crypts cleared!" at 28 ran past both edges.)
	local head = `💀 {HEADS[id] or q.name}`
	Ui.text({ Name = "Title", Text = head, TextSize = Ui.fitSize(head, 28, W - 40, 16), TextColor3 = H2, Position = UDim2.fromOffset(16, y), Size = UDim2.new(1, -32, 0, 32), Parent = face })
	y += 40
	local burstAt: GuiObject = face
	if def then
		-- The car itself, its real model turning.
		local stage = Ui.new("Frame", { Name = "Car", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, y), Size = UDim2.fromOffset(W - 48, 124), BackgroundColor3 = Color3.fromHex("#2a1210"), Parent = face }, {
			Ui.corner(16),
			Ui.stroke(2.5, Kit.GOLD),
			Ui.gradient("#4a1c14", "#1c0a08"),
		})
		local ok, vp = pcall(function()
			return Thumb.car(prize.car, UDim2.fromOffset(W - 60, 116), { color = (def.colors or { "#1a1a1a" })[1] }, nil, nil, nil, nil, nil, nil, Thumb.centre)
		end)
		if ok and vp then
			vp.AnchorPoint = Vector2.new(0.5, 0.5)
			vp.Position = UDim2.fromScale(0.5, 0.5)
			vp.Parent = stage
		end
		burstAt = stage
		y += 128
		Ui.text({ Name = "CarName", Text = `🚗 {def.name}`, TextSize = 26, TextColor3 = Ui.INK, Position = UDim2.fromOffset(16, y), Size = UDim2.new(1, -32, 0, 30), TextTruncate = Enum.TextTruncate.AtEnd, Parent = face })
		y += 34
	end
	if #extras > 0 then
		local slot = (W - 32) / #extras
		for i, kind in extras do
			local cx = 16 + slot * (i - 0.5)
			local pic: GuiObject
			local name: string
			if kind == "trophy" then
				pic = TrophyPic.draw(face, prize.trophy, 4, 80, UDim2.fromOffset(cx, y + 40), { tile = true, z = 3 })
				name = Defs.trophyName(prize.trophy, 4)
			else
				theme(face, 80, UDim2.fromOffset(cx, y + 40))
				pic = face
				name = "Inferno town theme"
			end
			if burstAt == face then
				burstAt = pic
			end
			-- (Both names in the title face, at a size the longest of them fits.)
			local label = Ui.text({ Text = name, TextSize = 18, TextColor3 = Ui.INK, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(cx, y + 84), Size = UDim2.fromOffset(slot - 8, 24), TextTruncate = Enum.TextTruncate.AtEnd, Parent = face })
			label:SetAttribute("TitleFace", true)
			Ui.setTextSize(label, Ui.fitSize("Inferno town theme", 18, slot - 12, 11, Ui.TITLE_ENUM))
		end
		y += 112
	elseif not def then
		-- (The first level: a skull from the Bone Halls.)
		local skull = Ui.text({ Name = "Skull", Text = "💀", TextSize = 76, Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, 92), Parent = face })
		burstAt = skull
		y += 100
	end
	-- Coins and gems on one row.
	local half = (W - 32) / 2
	amount(face, "coin", `+{Ui.commas(pay.coins)}`, 16, half, y)
	amount(face, "bucks", `+{pay.bucks or 0}`, 16 + half, half, y)
	y += 52
	if q.title then
		local words = `🔍 {q.title}`
		local tw = Ui.textWidth(words, 22) + 36
		local pill = Ui.new("Frame", { Name = "TitlePill", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, y), Size = UDim2.fromOffset(tw, 42), BackgroundColor3 = Color3.fromHex("#5a1410"), Parent = face }, { Ui.corner(21), Ui.stroke(3, Kit.GOLD) })
		Ui.text({ Text = words, TextSize = 22, Size = UDim2.fromScale(1, 1), Parent = pill })
		y += 54
	end
	y += 16
	local function close()
		Kit.dismiss(overlay)
		done()
	end
	Kit.buttons(face, y, { { text = "Awesome!", go = close } })
	Sfx.win()
	task.delay(0.25, function()
		local at = Juice.centerOf(burstAt)
		if at then
			Juice.confetti(at, { count = 50, power = 1 })
			Juice.sparkles(at, { count = 10, spread = 2.5 })
		end
		if id == "cata4" then
			Juice.celebrate(2)
		end
	end)
end
CataPrize.show = show

-- ---------------------------------------------------------------------------------------------
-- The items the Catacombs' chain hands you (Kegan, 2026-12-18: "you never receive any sort of
-- 'Rusty Key' item"): Old Silas's rusty key when he starts it, the Bone Key and the sewer map out
-- of the shack's chest. A card each showing the thing itself, what it's for and where to go.

-- A key drawn in frames: its ring, shaft and teeth, in metal (rust) or bone.
local function key(parent: Instance, size: number, at: UDim2, bone: boolean)
	local top, bottom, edge = if bone then "#fbf3dc" else "#d98a4e", if bone then "#c9b88f" else "#7a3c18", Color3.fromHex(if bone then "#6b5a3a" else "#3b1a08")
	local pic = Ui.new("Frame", { Name = if bone then "BoneKey" else "RustyKey", AnchorPoint = Vector2.new(0.5, 0.5), Position = at, Size = UDim2.fromOffset(size, size * 0.5), BackgroundTransparency = 1, Rotation = -18, Parent = parent })
	-- (In pixels of a size by size/2 box: a ring stays round whatever the card's scale.)
	local function bit(name: string, x: number, y: number, w: number, h: number, round: boolean)
		return Ui.new("Frame", { Name = name, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x * size, y * size), Size = UDim2.fromOffset(w * size, h * size), BackgroundColor3 = Color3.new(1, 1, 1), Parent = pic }, {
			if round then Ui.round() else Ui.corner(math.max(2, math.floor(size * 0.02))),
			Ui.stroke(2.5, edge),
			Ui.gradient(top, bottom),
		})
	end
	bit("Shaft", 0.6, 0.25, 0.6, 0.065, false)
	bit("Tooth", 0.78, 0.32, 0.06, 0.13, false)
	bit("Tooth", 0.88, 0.34, 0.06, 0.17, false)
	local ring = bit("Ring", 0.2, 0.25, 0.36, 0.36, true)
	Ui.new("Frame", { Name = "Hole", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.42, 0.42), BackgroundColor3 = Color3.fromHex("#2a1210"), Parent = ring }, { Ui.round(), Ui.stroke(2.5, edge) })
	return pic
end

-- The sewer map: old paper, the maze's lines, the way marked to a red X.
local function sewerMap(parent: Instance, size: number, at: UDim2)
	local pic = Ui.new("Frame", { Name = "SewerMap", AnchorPoint = Vector2.new(0.5, 0.5), Position = at, Size = UDim2.fromOffset(size, size * 0.8), BackgroundColor3 = Color3.new(1, 1, 1), Rotation = 6, Parent = parent }, {
		Ui.corner(6),
		Ui.stroke(2.5, Color3.fromHex("#6b4f2a")),
		Ui.gradient("#f3e2b8", "#d9bf86"),
	})
	local ink = Color3.fromHex("#7a5a34")
	for _, r in { { 0.12, 0.25, 0.6, 0.04 }, { 0.12, 0.25, 0.04, 0.55 }, { 0.12, 0.76, 0.45, 0.04 }, { 0.55, 0.25, 0.04, 0.32 }, { 0.38, 0.5, 0.5, 0.04 }, { 0.84, 0.5, 0.04, 0.32 } } do
		Ui.new("Frame", { Position = UDim2.fromScale(r[1], r[2]), Size = UDim2.fromScale(r[3], r[4]), BorderSizePixel = 0, BackgroundColor3 = ink, Parent = pic })
	end
	local x = Ui.text({ Name = "X", Text = "X", TextSize = math.floor(size * 0.26), TextColor3 = Color3.fromHex("#c62828"), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.84, 0.82), Size = UDim2.fromScale(0.3, 0.3), Parent = pic })
	return pic, x
end

-- kind: "rusty" (from Old Silas) or "bone" (the shack's chest: the Bone Key and the sewer map).
local ITEMS = {
	rusty = {
		title = "🗝️ Rusty Key",
		text = `From Old Silas. It opens an old chest in a shack in the south-east woods, {Cata.SHACK_WAY}. Skull lanterns lead there from the road.`,
	},
	bone = {
		title = "💀 Bone Key and map",
		text = "The map's X marks a gate in the sewer maze's far corner, a long way from Rat Joe. The Bone Key opens it.",
	},
}
local function item(ctx: any, kind: string, done: () -> ())
	local it = ITEMS[kind]
	local textH = 100
	local h = 18 + 40 + 136 + textH + 16 + 44 + 18
	local overlay = Kit.overlay(ctx, true)
	local card, face = Ui.shadowed({ Name = "Item", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(W, h), ZIndex = 2, Parent = overlay }, {
		radius = 22,
		stroke = 4,
		drop = 0,
		dark = 0.25,
		color = Kit.PANEL,
		strokeColor = Kit.GOLD,
		class = "TextButton",
	})
	face.Selectable = false
	Kit.popIn(card)
	local y = 18
	Ui.text({ Name = "Title", Text = it.title, TextSize = 28, TextColor3 = H2, Position = UDim2.fromOffset(16, y), Size = UDim2.new(1, -32, 0, 32), Parent = face })
	y += 40
	local stage = Ui.new("Frame", { Name = "Stage", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, y), Size = UDim2.fromOffset(W - 48, 124), BackgroundColor3 = Color3.new(1, 1, 1), Parent = face }, {
		Ui.corner(16),
		Ui.stroke(2.5, Kit.GOLD),
		Ui.gradient("#4a1c14", "#1c0a08"),
	})
	local burstAt: GuiObject
	if kind == "rusty" then
		burstAt = key(stage, 170, UDim2.fromScale(0.5, 0.5), false)
	else
		burstAt = key(stage, 130, UDim2.fromScale(0.3, 0.5), true)
		sewerMap(stage, 100, UDim2.fromScale(0.72, 0.5))
	end
	y += 136
	Ui.text({ Name = "What", Text = it.text, Body = true, TextSize = 20, TextColor3 = Ui.INK, TextWrapped = true, Position = UDim2.fromOffset(20, y), Size = UDim2.new(1, -40, 0, textH), Parent = face })
	y += textH + 16
	local function close()
		Kit.dismiss(overlay)
		done()
	end
	Kit.buttons(face, y, { { text = "Got it!", go = close } })
	Sfx.win()
	task.delay(0.25, function()
		local at = Juice.centerOf(burstAt)
		if at then
			Juice.sparkles(at, { count = 10, spread = 2 })
		end
	end)
end
CataPrize.item = item

-- Show an item's card again (Old Silas, asked while you hold his key: client/Catacombs).
local itemCtx: any = nil
function CataPrize.give(kind: string)
	if itemCtx and ITEMS[kind] then
		Kit.push(itemCtx, "cataItem", 0, function(done)
			item(itemCtx, kind, done)
		end)
	end
end
CataPrize.theme = theme

function CataPrize.start(ctx: any)
	itemCtx = ctx
	local player = Players.LocalPlayer
	local seen = player:GetAttribute("SideQuestNote")
	player:GetAttributeChangedSignal("SideQuestNote"):Connect(function()
		local raw = player:GetAttribute("SideQuestNote")
		if raw == seen or type(raw) ~= "string" then
			return
		end
		seen = raw
		-- (The chain's items: Silas's key as it starts, the chest's once it's opened.)
		local event = string.match(raw, "^%d+|cata1|(%a+)|")
		if event == "start" then
			Kit.push(ctx, "cataItem", 0, function(done)
				item(ctx, "rusty", done)
			end)
			return
		elseif event == "step" then
			task.delay(0.3, function()
				local s = Quests.decode(player:GetAttribute("SideQuests") :: string?).cata1 or 0
				if s == 2 then
					Kit.push(ctx, "cataItem", 0, function(done)
						item(ctx, "bone", done)
					end)
				end
			end)
			return
		end
		local id = string.match(raw, "^%d+|(cata%d)|finish|")
		-- (A level with a prize bundle, the Hell Gate's, has Popups/SecretPrize's card.)
		local q = id and Quests.byId[id]
		if not q or (q.prize and q.prize.aura) then
			return
		end
		-- The level they were paid at (the pay went in just before this note).
		local level = tonumber(store.useGame.getState().level) or 1
		Kit.push(ctx, "cataPrize", 0, function(done)
			show(ctx, id, level, done)
		end)
	end)
end

return CataPrize
