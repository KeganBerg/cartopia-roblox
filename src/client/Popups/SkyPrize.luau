--!strict
-- The Rooftop Run's prize card (shared/SideQuests rooftop; Kegan's prize of 2026-12-18): once the
-- quest is paid, server/SideQuests sets "SideQuestNote" "<n>|rooftop|finish|...", and this card
-- shows exactly what went in: the coins, the gems and the title as it shows over your head (a car
-- or an aura too, if a prize here ever has one). The Sky Climb's bundle has an aura, so
-- Popups/SecretPrize shows it. Confetti and the win sound, like the Catacombs' card.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Game = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game")
local store = require(Game.store) :: any
local data = require(Game.data) :: any
local Quests = require(ReplicatedStorage.Shared:WaitForChild("SideQuests")) :: any
local RollOdds = require(ReplicatedStorage.Shared:WaitForChild("RollOdds")) :: any
local Pictures = require(ReplicatedStorage.Shared:WaitForChild("Pictures")) :: any
local Ui = require(script.Parent.Parent.Ui)
local Kit = require(script.Parent.Kit)
local Icons = require(script.Parent.Parent.Icons)
local Thumb = require(script.Parent.Parent.Thumb) :: any
local Auras = require(script.Parent.Parent.Auras) :: any
local Juice = require(script.Parent.Parent.Juice)
local Sfx = require(script.Parent.Parent.Sounds.Sfx)

local SkyPrize = {}

local W = 380
local H2 = Color3.fromHex("#1565c0")
local SKY_TOP, SKY_BOTTOM = "#5fb4ff", "#e3f2ff"
-- (The Sky Climb's bundle has an aura: Popups/SecretPrize shows it.)
local HEADS = {
	rooftop = "Rooftop Run cleared!",
}
local ICONS = { rooftop = "🏙", skyclimb = "☁️" }

-- An amount with its item's picture, centred in a box of width w at x.
local function amount(card: Instance, kind: string, text: string, x: number, w: number, y: number)
	local tw = 40 + 8 + Ui.textWidth(text, 28)
	local holder = Ui.new("Frame", { Position = UDim2.fromOffset(x + (w - tw) / 2, y), Size = UDim2.fromOffset(tw, 44), BackgroundTransparency = 1, Parent = card })
	local pic = Icons.picture(kind, holder, 40)
	pic.Position = UDim2.fromOffset(0, 2)
	Ui.text({ Text = text, TextSize = 28, TextColor3 = Ui.INK, Position = UDim2.fromOffset(48, 0), Size = UDim2.new(1, -48, 1, 0), TextXAlignment = Enum.TextXAlignment.Left, Parent = holder })
end

-- The aura's orb, as the Lucky Roll menu draws one: a glowing ball in its colours, its own picture
-- in the middle, a halo that breathes and its light turning.
local function orb(parent: Instance, id: string, size: number, at: UDim2): Frame
	local look = Auras.LOOKS[id]
	local colors = if look then look.colors else { "#ffffff" }
	local root = Ui.new("Frame", { Name = "Aura", AnchorPoint = Vector2.new(0.5, 0.5), Position = at, Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1, Parent = parent })
	local halo = Ui.new("Frame", { Name = "Halo", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1.22, 1.22), BackgroundColor3 = Color3.fromHex(colors[2] or colors[1]), BackgroundTransparency = 0.7, Parent = root }, { Ui.round() })
	local haloScale = Ui.new("UIScale", { Parent = halo })
	local core = Ui.new("Frame", { Name = "Core", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundColor3 = Ui.WHITE, Parent = root }, {
		Ui.round(),
		Ui.stroke(3, Kit.GOLD),
	})
	local grad = Ui.new("UIGradient", { Color = Auras.seq(colors), Rotation = 45, Parent = core })
	local icon = look and look.icon
	local pic = icon and Auras.TEXTURES[icon]
	if pic and pic.id ~= 0 then
		local img = Ui.new("ImageLabel", { Name = "Pic", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.74, 0.74), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, ImageColor3 = Color3.fromHex("#b8860b"), Parent = core }) :: ImageLabel
		if pic.grid then
			img.ImageRectSize = Vector2.new(1024 / pic.grid, 1024 / pic.grid)
		end
		Pictures.set(img, "Image", pic.id)
	else
		Ui.text({ Text = "☁️", TextSize = math.floor(size * 0.45), Size = UDim2.fromScale(1, 1), Parent = core })
	end
	local t0 = os.clock()
	local conn: RBXScriptConnection? = nil
	conn = RunService.RenderStepped:Connect(function()
		if not root.Parent then
			if conn then
				conn:Disconnect()
			end
			return
		end
		local t = os.clock() - t0
		grad.Rotation = (45 + t * 40) % 360
		haloScale.Scale = 1 + 0.05 * math.sin(t * 2.2)
	end)
	return root
end

local function show(ctx: any, id: string, level: number, done: () -> ())
	local q = Quests.byId[id]
	local pay = Quests.reward(q, level)
	local prize = q.prize or {}
	local def = prize.car and data.carDef(prize.car)
	local aura = prize.aura and RollOdds.tierOf(prize.aura, "auras")
	local h = 18 + 40 + (if def then 128 + 34 else 100) + (if aura then 104 else 0) + 52 + (if q.title then 54 else 0) + 16 + 44 + 18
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
	Ui.text({ Name = "Title", Text = `{ICONS[id] or "⭐"} {HEADS[id] or q.name}`, TextSize = 28, TextColor3 = H2, Position = UDim2.fromOffset(16, y), Size = UDim2.new(1, -32, 0, 32), Parent = face })
	y += 40
	local burstAt: GuiObject = face
	if def then
		-- The car itself, its real model turning, in the sky.
		local stage = Ui.new("Frame", { Name = "Car", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, y), Size = UDim2.fromOffset(W - 48, 124), BackgroundColor3 = Color3.fromHex(SKY_TOP), Parent = face }, {
			Ui.corner(16),
			Ui.stroke(2.5, Kit.GOLD),
			Ui.gradient(SKY_TOP, SKY_BOTTOM),
		})
		local ok, vp = pcall(function()
			return Thumb.car(prize.car, UDim2.fromOffset(W - 60, 116), { color = (def.colors or { "#ffffff" })[1] }, nil, nil, nil, nil, nil, nil, Thumb.centre)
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
	else
		-- (The Rooftop Run: the city's tallest spire, from the top.)
		local pic = Ui.text({ Name = "Spire", Text = ICONS[id] or "⭐", TextSize = 76, Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, 92), Parent = face })
		burstAt = pic
		y += 100
	end
	if aura then
		-- The aura: its orb, its name and its luck, centred as one row.
		local name = `{aura.name} aura`
		local words = `🍀 x{aura.luck or 1} LUCK`
		local cw = Ui.textWidth(words, 20) + 28
		local tw = math.max(Ui.textWidth(name, 24), cw)
		local x0 = math.floor((W - (84 + 16 + tw)) / 2)
		local o = orb(face, prize.aura, 76, UDim2.fromOffset(x0 + 42, y + 46))
		if burstAt == face then
			burstAt = o
		end
		Ui.text({ Name = "AuraName", Text = name, TextSize = 24, TextColor3 = Ui.INK, Position = UDim2.fromOffset(x0 + 100, y + 14), Size = UDim2.fromOffset(tw, 30), TextXAlignment = Enum.TextXAlignment.Left, Parent = face })
		local chip = Ui.new("Frame", { Name = "Luck", Position = UDim2.fromOffset(x0 + 100, y + 50), Size = UDim2.fromOffset(cw, 32), BackgroundColor3 = Color3.fromHex("#2e7d32"), Parent = face }, { Ui.corner(16), Ui.stroke(2, Kit.GOLD) })
		Ui.text({ Text = words, TextSize = 20, Size = UDim2.fromScale(1, 1), Parent = chip })
		y += 104
	end
	-- Coins and gems on one row.
	local half = (W - 32) / 2
	amount(face, "coin", `+{Ui.commas(pay.coins)}`, 16, half, y)
	amount(face, "bucks", `+{Ui.commas(pay.bucks or 0)}`, 16 + half, half, y)
	y += 52
	if q.title then
		local words = `🔍 {q.title}`
		local tw = Ui.textWidth(words, 22) + 36
		local pill = Ui.new("Frame", { Name = "TitlePill", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, y), Size = UDim2.fromOffset(tw, 42), BackgroundColor3 = Color3.fromHex("#0d3c78"), Parent = face }, { Ui.corner(21), Ui.stroke(3, Kit.GOLD) })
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
		if id == "skyclimb" then
			Juice.celebrate(2)
		end
	end)
end
SkyPrize.show = show

function SkyPrize.start(ctx: any)
	local player = Players.LocalPlayer
	local seen = player:GetAttribute("SideQuestNote")
	player:GetAttributeChangedSignal("SideQuestNote"):Connect(function()
		local raw = player:GetAttribute("SideQuestNote")
		if raw == seen or type(raw) ~= "string" then
			return
		end
		seen = raw
		local id = string.match(raw, "^%d+|(%a+)|finish|")
		if not id or not HEADS[id] or not Quests.byId[id] then
			return
		end
		-- The level they were paid at (the pay went in just before this note).
		local level = tonumber(store.useGame.getState().level) or 1
		Kit.push(ctx, "skyPrize", 0, function(done)
			show(ctx, id, level, done)
		end)
	end)
end

return SkyPrize
