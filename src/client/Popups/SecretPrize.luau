--!strict
-- The prize card for a secret's prize bundle (Kegan's OP secret prizes, 2026-12-18): a quest in
-- shared/SideQuests whose prize has an aura. Once it's paid, server/SideQuests sets
-- "SideQuestNote" "<n>|<quest id>|finish|..." (finished now) or "<n>|<quest id>|bundle|" (finished
-- before the bundle was added: it's paid on their next visit). The card shows exactly what went in:
-- the car itself (its real model, turning), the aura (its orb and its luck), the coins, the gems,
-- the title as it shows over your head and, for the Catacombs' Hell Gate, the trophy and the
-- Inferno town theme. Two columns, so it fits a phone held sideways.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Game = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game")
local store = require(Game.store) :: any
local data = require(Game.data) :: any
local Quests = require(ReplicatedStorage.Shared:WaitForChild("SideQuests")) :: any
local RollOdds = require(ReplicatedStorage.Shared:WaitForChild("RollOdds")) :: any
local Defs = require(ReplicatedStorage.Shared:WaitForChild("EventDefs")) :: any
local Pictures = require(ReplicatedStorage.Shared:WaitForChild("Pictures")) :: any
local Ui = require(script.Parent.Parent.Ui)
local Kit = require(script.Parent.Kit)
local Icons = require(script.Parent.Parent.Icons)
local Thumb = require(script.Parent.Parent.Thumb) :: any
local TrophyPic = require(script.Parent.Parent.TrophyPic) :: any
local Auras = require(script.Parent.Parent.Auras) :: any
local Juice = require(script.Parent.Parent.Juice)
local Sfx = require(script.Parent.Parent.Sounds.Sfx)
local CataPrize = require(script.Parent.CataPrize) :: any

local SecretPrize = {}

local W = 640
local LEFT = 300 -- the car's column
local GREEN = Color3.fromHex("#2e9e44")
-- The middle of each aura's orb until its picture is uploaded.
SecretPrize.EMOJI = {
	hellfire = "🔥",
	toxic = "☣️",
	permafrost = "🧊",
	shootingstar = "🌠",
	brass = "🗝️",
	wisp = "🕯️",
} :: { [string]: string }

-- An amount with its item's picture, centred in a box of width w at x.
local function amount(card: Instance, kind: string, text: string, x: number, w: number, y: number)
	local tw = 40 + 8 + Ui.textWidth(text, 28)
	local holder = Ui.new("Frame", { Position = UDim2.fromOffset(x + (w - tw) / 2, y), Size = UDim2.fromOffset(tw, 44), BackgroundTransparency = 1, Parent = card })
	local pic = Icons.picture(kind, holder, 40)
	pic.Position = UDim2.fromOffset(0, 2)
	Ui.text({ Text = text, TextSize = 28, TextColor3 = Ui.INK, Position = UDim2.fromOffset(48, 0), Size = UDim2.new(1, -48, 1, 0), TextXAlignment = Enum.TextXAlignment.Left, Parent = holder })
end

-- The aura's orb: a disc in its colours whose light turns, its picture (or emoji) in the middle.
local function orb(parent: Instance, id: string, size: number, at: UDim2): (Frame, RBXScriptConnection?)
	local look = Auras.LOOKS[id]
	local colors = if look then look.colors else { "#ffffff" }
	local tier = RollOdds.tierOf(id, "auras")
	local ring = Color3.fromHex(if tier then tier.color else colors[1])
	local root = Ui.new("Frame", { Name = "Aura", AnchorPoint = Vector2.new(0.5, 0.5), Position = at, Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1, Parent = parent })
	Ui.new("Frame", { Name = "Halo", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1.3, 1.3), BackgroundColor3 = Color3.fromHex(colors[1]), BackgroundTransparency = 0.72, Parent = root }, { Ui.round() })
	local core = Ui.new("Frame", { Name = "Core", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundColor3 = Ui.WHITE, Parent = root }, {
		Ui.round(),
		Ui.stroke(3, ring),
	})
	local grad = Ui.new("UIGradient", { Color = Auras.seq(colors), Rotation = 45, Parent = core })
	local pic = look and look.icon and Auras.TEXTURES[look.icon]
	if pic and pic.id ~= 0 then
		local img = Ui.new("ImageLabel", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.72, 0.72), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, Parent = core }) :: ImageLabel
		if pic.grid then
			img.ImageRectSize = Vector2.new(1024 / pic.grid, 1024 / pic.grid)
		end
		Pictures.set(img, "Image", pic.id)
	else
		Ui.text({ Text = SecretPrize.EMOJI[id] or "✨", TextSize = math.floor(size * 0.46), Size = UDim2.fromScale(1, 1), Parent = core })
	end
	local born = os.clock()
	local conn = RunService.RenderStepped:Connect(function()
		grad.Rotation = ((os.clock() - born) * 90) % 360
	end)
	return root, conn
end

local function show(ctx: any, id: string, bundleOnly: boolean, level: number, done: () -> ())
	local q = Quests.byId[id]
	local prize = q.prize or {}
	local pay = if bundleOnly then { coins = 0, bucks = 0 } else Quests.reward(q, level)
	local coins = (pay.coins or 0) + (prize.coins or 0)
	local gems = (pay.bucks or 0) + (prize.gems or 0)
	local def = prize.car and data.carDef(prize.car)
	local tier = prize.aura and RollOdds.tierOf(prize.aura, "auras")
	-- The Hell Gate's trophy and town theme (only when it's just been finished).
	local extras = {}
	if not bundleOnly and prize.trophy then
		table.insert(extras, "trophy")
	end
	if not bundleOnly and prize.theme then
		table.insert(extras, "theme")
	end

	-- Right column: the aura, the coins and gems, the extras, the title.
	local rightH = 92 + 52 + (if #extras > 0 then 104 else 0) + (if q.title then 54 else 0)
	local leftH = 196 + 34
	local bodyH = math.max(leftH, rightH)
	local h = 18 + 44 + bodyH + 16 + 44 + 18
	local overlay = Kit.overlay(ctx, true)
	-- Shrunk to fit a phone held upright (the card is wide), never grown.
	local hud = (ctx.gui :: Instance):FindFirstChildOfClass("UIScale") :: UIScale?
	local view = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
	local hs = if hud then hud.Scale else 1
	local fit = math.min(1, (view.X / hs - 24) / W, (view.Y / hs - 24) / h)
	local holder = Ui.new("Frame", { Name = "PrizeFit", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(W, h), BackgroundTransparency = 1, ZIndex = 2, Parent = overlay })
	Ui.new("UIScale", { Scale = fit, Parent = holder })
	local card, face = Ui.shadowed({ Name = "Prize", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(W, h), ZIndex = 2, Parent = holder }, {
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
	local head = if bundleOnly then `🎁 {q.name}: prize upgrade!` else `🏆 {q.name} solved!`
	Ui.text({ Name = "Title", Text = head, TextSize = 30, TextColor3 = Kit.GOLD:Lerp(Ui.INK, 0.35), Position = UDim2.fromOffset(16, y), Size = UDim2.new(1, -32, 0, 34), TextTruncate = Enum.TextTruncate.AtEnd, Parent = face })
	y += 44
	local top = y
	local burstAt: GuiObject = face

	-- Left: the car itself, its real model turning, and its name with its PI.
	local stage = Ui.new("Frame", { Name = "Car", Position = UDim2.fromOffset(16, top), Size = UDim2.fromOffset(LEFT - 16, 188), BackgroundColor3 = Color3.fromHex("#1c2440"), Parent = face }, {
		Ui.corner(16),
		Ui.stroke(2.5, Kit.GOLD),
		Ui.gradient("#33406a", "#141a30"),
	})
	burstAt = stage
	if def then
		local ok, vp = pcall(function()
			return Thumb.car(prize.car, UDim2.fromOffset(LEFT - 28, 180), { color = (def.colors or { "#1a1a1a" })[1] })
		end)
		if ok and vp then
			vp.AnchorPoint = Vector2.new(0.5, 0.5)
			vp.Position = UDim2.fromScale(0.5, 0.5)
			vp.Parent = stage
		end
		local pi = data.performance(def, { engine = 0, turbo = 0, tires = 0, weight = 0 })
		Ui.text({ Name = "CarName", Text = def.name, TextSize = 24, TextColor3 = Ui.INK, Position = UDim2.fromOffset(16, top + 196), Size = UDim2.fromOffset(LEFT - 16 - 76, 30), TextTruncate = Enum.TextTruncate.AtEnd, TextXAlignment = Enum.TextXAlignment.Left, Parent = face })
		local piPill = Ui.new("Frame", { Name = "Pi", Position = UDim2.fromOffset(LEFT - 70, top + 197), Size = UDim2.fromOffset(70, 28), BackgroundColor3 = Color3.fromHex("#ff5a1f"), Parent = face }, { Ui.corner(14), Ui.stroke(2, Ui.INK) })
		Ui.text({ Text = `PI {pi}`, TextSize = 18, Size = UDim2.fromScale(1, 1), Parent = piPill })
	else
		-- (Its model isn't in this build yet.)
		Ui.text({ Text = "🚗", TextSize = 80, Size = UDim2.fromScale(1, 1), Parent = stage })
	end

	-- Right column.
	local rx = LEFT + 16
	local rw = W - rx - 16
	local ry = top
	local conn: RBXScriptConnection? = nil
	if tier then
		local _, c = orb(face, prize.aura, 64, UDim2.fromOffset(rx + 40, ry + 40))
		conn = c
		local name = RollOdds.AURA_NAMES[prize.aura] or tier.name
		-- (Shrinks a little for the longer names so it never runs off the card.)
		local words = `{name} aura`
		local size = 24
		while size > 16 and Ui.textWidth(words, size) > rw - 92 do
			size -= 1
		end
		Ui.text({ Name = "AuraName", Text = words, TextSize = size, TextColor3 = Ui.INK, Position = UDim2.fromOffset(rx + 86, ry + 8), Size = UDim2.fromOffset(rw - 86, 30), TextTruncate = Enum.TextTruncate.AtEnd, TextXAlignment = Enum.TextXAlignment.Left, Parent = face })
		local luck = `x{tier.luck} luck`
		local lw = Ui.textWidth(luck, 20) + 28
		local pill = Ui.new("Frame", { Name = "Luck", Position = UDim2.fromOffset(rx + 86, ry + 44), Size = UDim2.fromOffset(lw, 32), BackgroundColor3 = GREEN, Parent = face }, { Ui.corner(16), Ui.stroke(2, Color3.fromHex("#1b5e20")) })
		Ui.text({ Text = `🍀 {luck}`, TextSize = 20, Size = UDim2.fromScale(1, 1), Parent = pill })
	end
	ry += 92
	amount(face, "coin", `+{Ui.commas(coins)}`, rx, rw / 2, ry)
	amount(face, "bucks", `+{Ui.commas(gems)}`, rx + rw / 2, rw / 2, ry)
	ry += 52
	if #extras > 0 then
		local slot = rw / #extras
		for i, kind in extras do
			local cx = rx + slot * (i - 0.5)
			local name: string
			if kind == "trophy" then
				TrophyPic.draw(face, prize.trophy, 4, 64, UDim2.fromOffset(cx, ry + 32), { tile = true, z = 3 })
				name = Defs.trophyName(prize.trophy, 4)
			else
				CataPrize.theme(face, 64, UDim2.fromOffset(cx, ry + 32))
				name = "Inferno theme"
			end
			Ui.text({ Text = name, TextSize = 17, TextColor3 = Ui.INK, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(cx, ry + 68), Size = UDim2.fromOffset(slot - 8, 24), TextTruncate = Enum.TextTruncate.AtEnd, Parent = face })
		end
		ry += 104
	end
	if q.title then
		local words = `🔍 {q.title}`
		local tw = math.min(rw, Ui.textWidth(words, 22) + 36)
		local pill = Ui.new("Frame", { Name = "TitlePill", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(rx + rw / 2, ry), Size = UDim2.fromOffset(tw, 42), BackgroundColor3 = Color3.fromHex("#0b3954"), Parent = face }, { Ui.corner(21), Ui.stroke(3, Kit.GOLD) })
		Ui.text({ Text = words, TextSize = 22, TextColor3 = Color3.fromHex("#9be7ff"), Size = UDim2.fromScale(1, 1), TextTruncate = Enum.TextTruncate.AtEnd, Parent = pill })
	end

	y = top + bodyH + 16
	local function close()
		if conn then
			conn:Disconnect()
		end
		Kit.dismiss(overlay)
		done()
	end
	Kit.buttons(face, y, { { text = "Awesome!", go = close } })
	Sfx.win()
	task.delay(0.25, function()
		local at = Juice.centerOf(burstAt)
		if at then
			Juice.confetti(at, { count = 60, power = 1 })
			Juice.sparkles(at, { count = 12, spread = 2.5 })
		end
		Juice.celebrate(2)
	end)
end
SecretPrize.show = show

-- A quest this card shows (its prize has an aura).
function SecretPrize.handles(id: string?): boolean
	local q = id and Quests.byId[id]
	return q ~= nil and q.prize ~= nil and q.prize.aura ~= nil
end

function SecretPrize.start(ctx: any)
	local player = Players.LocalPlayer
	local seen = player:GetAttribute("SideQuestNote")
	player:GetAttributeChangedSignal("SideQuestNote"):Connect(function()
		local raw = player:GetAttribute("SideQuestNote")
		if raw == seen or type(raw) ~= "string" then
			return
		end
		seen = raw
		local id, event = string.match(raw, "^%d+|([^|]*)|([^|]*)|")
		if not id or (event ~= "finish" and event ~= "bundle") or not SecretPrize.handles(id) then
			return
		end
		-- The level they were paid at (the pay went in just before this note).
		local level = tonumber(store.useGame.getState().level) or 1
		Kit.push(ctx, `secretPrize:{id}`, 0, function(done)
			show(ctx, id, event == "bundle", level, done)
		end)
	end)
end

return SecretPrize
