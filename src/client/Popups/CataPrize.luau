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

-- The Inferno theme's picture: scorched shops under a burning sky (as the Town colours card).
local function theme(parent: Instance, size: number, at: UDim2)
	local pic = Ui.new("Frame", { Name = "Theme", AnchorPoint = Vector2.new(0.5, 0.5), Position = at, Size = UDim2.fromOffset(size, size), BackgroundColor3 = Color3.fromHex("#2a0805"), ClipsDescendants = true, Parent = parent }, {
		Ui.corner(math.floor(size * 0.22)),
		Ui.stroke(2.5, Color3.fromHex("#14213d")),
	})
	Ui.new("UIGradient", { Color = ColorSequence.new(Color3.fromHex("#ff6a1a"), Color3.fromHex("#3a0a06")), Rotation = -90, Parent = pic })
	Ui.new("Frame", { Position = UDim2.new(0, 0, 1, -10), Size = UDim2.new(1, 0, 0, 10), BorderSizePixel = 0, BackgroundColor3 = Color3.fromHex("#1c0806"), Parent = pic })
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
	Ui.text({ Name = "Title", Text = `💀 {HEADS[id] or q.name}`, TextSize = 28, TextColor3 = H2, Position = UDim2.fromOffset(16, y), Size = UDim2.new(1, -32, 0, 32), Parent = face })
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
			return Thumb.car(prize.car, UDim2.fromOffset(W - 60, 116), { color = (def.colors or { "#1a1a1a" })[1] })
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
			Ui.text({ Text = name, TextSize = 18, TextColor3 = Ui.INK, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(cx, y + 84), Size = UDim2.fromOffset(slot - 8, 24), TextTruncate = Enum.TextTruncate.AtEnd, Parent = face })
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
CataPrize.theme = theme

function CataPrize.start(ctx: any)
	local player = Players.LocalPlayer
	local seen = player:GetAttribute("SideQuestNote")
	player:GetAttributeChangedSignal("SideQuestNote"):Connect(function()
		local raw = player:GetAttribute("SideQuestNote")
		if raw == seen or type(raw) ~= "string" then
			return
		end
		seen = raw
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
