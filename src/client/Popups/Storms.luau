--!strict
-- Storm chasing's cards (rules and Kegan's approved pay in shared/Storms; the storm: client/
-- Storms; the buttons, pods and radar: client/StormChase; the server: server/Storms):
--   * the STORM WARNING card in the top-centre stack ("StormCard", client/RacewayHud.layout): the
--     rating's badge, what it's doing and GO (warps you onto the Farm Loop behind it in your car:
--     server "place:storm"). Once a storm, after the tutorial, while you're far away, never over a
--     menu, a race, a job or a story talk. Near it, StormChase's radar card takes the slot.
--   * arriving at the Storm Center: its arrival title, and the first time ever, Dr. Rae's hello on
--     the story's talk card (what happens, what to press, what it pays).
--   * talking to Dr. Rae (E): the Storm Kit, each upgrade drawn with its price; ❓ hears her again.
--   * a prize card (Popups/Jackpot) for every probe hit, better photo and core punch: exactly the
--     coins, XP and gems paid.
--   * the end of a chase (SWEPT AWAY by the funnel, or the storm's over): all you earned from it and
--     when the next tornado touches down.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rules = require(Shared:WaitForChild("Storms")) :: any
local Game = Shared:WaitForChild("Game")
local store = require(Game:WaitForChild("store")) :: any
local data = require(Game:WaitForChild("data")) :: any
local Ui = require(script.Parent.Parent.Ui) :: any
local Notices = require(script.Parent.Parent.Notices) :: any
local Motion = require(script.Parent.Parent.Motion) :: any
local Juice = require(script.Parent.Parent.Juice) :: any
local RaceLock = require(script.Parent.Parent.RaceLock) :: any
local RacewayHud = require(script.Parent.Parent.RacewayHud) :: any
local Picking = require(script.Parent.Parent.Picking) :: any
local Sfx = require(script.Parent.Parent.Sounds.Sfx) :: any
local RewardPic = require(script.Parent.Parent.RewardPic) :: any
local Kit = require(script.Parent.Kit) :: any
local Jackpot = require(script.Parent.Jackpot) :: any

local Popup = {}

Popup.CARD_W = 420
Popup.CARD_H = 92
Popup.SHOW_FOR = 15
Popup.FIRST_AFTER = 45 -- seconds into a session before the first card

local player = Players.LocalPlayer
local INK = Color3.fromHex("#1b1f24")
local ORANGE = Color3.fromHex("#ff7a1a")

local function chase(): any
	return require(script.Parent.Parent.StormChase) :: any
end

local function talk(): any
	return require(script.Parent.Parent.StoryTalk) :: any
end

local function rootPos(): Vector3?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return root and root.Position
end

local function level(): number
	local ok, s = pcall(function()
		return store.useGame.getState()
	end)
	return if ok and s and s.level then tonumber(s.level) or 1 else 1
end

-- The rating's badge: a rounded plate in its colour with EF3 on it.
function Popup.badge(parent: Instance, rating: any, size: Vector2, at: UDim2, z: number, anchor: Vector2?): Frame
	local b = Ui.new("Frame", { Name = "Rating", AnchorPoint = anchor or Vector2.new(0, 0), Position = at, Size = UDim2.fromOffset(size.X, size.Y), BackgroundColor3 = Ui.WHITE, ZIndex = z, Parent = parent }, {
		Ui.corner(math.floor(size.Y * 0.28)),
		Ui.stroke(2.5, INK),
	})
	local c = Color3.fromHex(rating.color)
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Color = ColorSequence.new(c:Lerp(Color3.new(1, 1, 1), 0.25), c:Lerp(Color3.new(0, 0, 0), 0.15))
	g.Parent = b
	Ui.text({ Text = rating.name, TextSize = math.floor(size.Y * 0.62), Size = UDim2.fromScale(1, 1), Stroke = 2.5, StrokeColor = INK, ZIndex = z + 1, Parent = b })
	return b
end

-- ---- The STORM WARNING card ----------------------------------------------------------------------

local card: Frame? = nil
local shown = 0

local function closeCard()
	local c = card
	if c then
		card = nil
		if c.Name == "StormCard" then
			c.Name = "StormCardOut"
			Motion.out(c)
		end
		RacewayHud.layout()
	end
end

function Popup.card(root: Instance, ctx: any, st: any): Frame
	if card then
		card:Destroy()
		card = nil
	end
	shown += 1
	local mine = shown
	local W, H = Popup.CARD_W, Popup.CARD_H
	local shadow, face = Ui.shadowed({ Name = "StormCard", ZIndex = 20, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 124), Size = UDim2.fromOffset(W, H), Parent = root }, { radius = 18, stroke = 2.5, drop = 4, colors = "navy" })
	-- The picture: a tornado over the rating's badge.
	Ui.text({ Text = "🌪️", TextSize = 36, Position = UDim2.fromOffset(12, 6), Size = UDim2.fromOffset(64, 42), ZIndex = 21, Parent = face })
	Popup.badge(face, st.storm.rating, Vector2.new(64, 28), UDim2.fromOffset(12, H - 40), 21)
	local x = 88
	Ui.text({ Text = "STORM WARNING", TextSize = 24, TextColor3 = ORANGE, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(x, 12), Size = UDim2.new(1, -x - 120, 0, 30), Stroke = 2, Shadow = 3, ZIndex = 21, Parent = face })
	local function wordsNow(): string
		local s = Rules.at(workspace:GetServerTimeNow())
		if s.phase == "form" then
			return `Touchdown in {Rules.clock(math.max(0, s.next - workspace:GetServerTimeNow()))}`
		end
		return "On the ground!"
	end
	-- (Its text set as it's made: the shadow's face copies it from there.)
	local words = Ui.text({ Text = wordsNow(), TextSize = 20, TextColor3 = Ui.WHITE, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(x, 48), Size = UDim2.new(1, -x - 120, 0, 28), Stroke = 2, Shadow = 2, ZIndex = 21, Parent = face })
	local function write()
		words.Text = wordsNow()
	end
	Ui.buy({ Name = "Go", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.fromOffset(96, 44), ZIndex = 22, Parent = face }, "GO", "green", function()
		closeCard()
		pcall(Sfx.click)
		local Warp = require(script.Parent.Warp) :: any
		Warp.go("place:storm", "the storm")
	end, 22)
	card = shadow
	RacewayHud.layout()
	Motion.pop(shadow)
	pcall(Sfx.notify)
	Juice.sparkles(face, { count = 8 })
	task.spawn(function()
		while card == shadow and shown == mine and shadow.Parent do
			pcall(write)
			task.wait(0.5)
		end
	end)
	task.delay(Popup.SHOW_FOR, function()
		if shown == mine and card == shadow then
			closeCard()
		end
	end)
	return shadow
end

-- ---- Prize cards ---------------------------------------------------------------------------------

local function xpTile(value: number): any
	return {
		pic = "xp",
		value = value,
		colors = { "#b48bff", "#7a4cf0", "#4b2aa0" },
		draw = function(face: Frame, size: number, at: UDim2): RBXScriptConnection?
			Ui.text({ Text = "XP", TextSize = math.floor(size * 0.7), Stroke = 3, StrokeColor = INK, AnchorPoint = Vector2.new(0.5, 0.5), Position = at, Size = UDim2.fromOffset(size, size), ZIndex = 5, Parent = face })
			return nil
		end,
	}
end

-- Exactly what was paid: coins, XP (as it lands at your level), gems.
function Popup.tiles(pay: any): { any }
	local out: { any } = {}
	if (pay.coins or 0) > 0 then
		table.insert(out, { pic = "coin", value = pay.coins, weight = 1.2 })
	end
	if (pay.xp or 0) > 0 then
		table.insert(out, xpTile(data.xpGain(level(), pay.xp)))
	end
	if (pay.gems or 0) > 0 then
		table.insert(out, { pic = "bucks", value = pay.gems })
	end
	return out
end

-- The hero: the storm's rating plate, with what you did on it (a pod, a photo's stars, the core).
function Popup.hero(kind: string, ef: number, stars: number?): any
	local rating = Rules.RATINGS[ef + 1]
	local name = if kind == "direct" then "Direct Hit" elseif kind == "hit" then "Probe Hit" elseif kind == "core" then "Core Punch" else `{stars or 0}-Star Photo`
	return {
		name = `{rating.name} {name}`,
		draw = function(box: Frame, w: number, h: number): RBXScriptConnection?
			local cw, chh = math.min(w, 380), math.min(h - 12, 150)
			local plate = Ui.new("Frame", { Name = "StormPlate", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(cw, chh), BackgroundColor3 = Ui.WHITE, ZIndex = 5, ClipsDescendants = true, Parent = box }, {
				Ui.corner(22),
				Ui.gradient("#3a4a63", "#141b28"),
				Ui.stroke(4, Color3.fromHex(rating.color)),
			})
			local icon = if kind == "photo" then "📸" elseif kind == "core" then "🌀" else "📡"
			-- The tornado standing on its rating's badge, clear of it; what you did beside it.
			local mid = if kind == "photo" then 0.2 else 0.29
			Ui.text({ Text = "🌪️", TextSize = math.floor(chh * 0.48), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(mid, 0.35), Size = UDim2.fromOffset(math.floor(chh * 0.8), math.floor(chh * 0.6)), ZIndex = 6, Parent = plate })
			Popup.badge(plate, rating, Vector2.new(math.floor(chh * 0.56), math.floor(chh * 0.26)), UDim2.new(mid, 0, 1, -math.floor(chh * 0.08)), 7, Vector2.new(0.5, 1))
			local right = Ui.new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(if kind == "photo" then 0.66 else 0.71, 0.5), Size = UDim2.new(0.6, 0, 1, -20), ZIndex = 6, Parent = plate })
			if kind == "photo" then
				-- The stars it scored, gold, and the empty ones grey.
				local row = Ui.new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 6, Parent = right })
				Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 4), Parent = row })
				for i = 1, 3 do
					Ui.text({ Text = "★", TextSize = math.floor(chh * 0.44), Size = UDim2.fromOffset(math.floor(chh * 0.44), math.floor(chh * 0.6)), TextColor3 = if i <= (stars or 0) then Color3.fromHex("#ffd23f") else Color3.fromHex("#55606e"), Stroke = 3, StrokeColor = INK, LayoutOrder = i, ZIndex = 7, Parent = row })
				end
			else
				Ui.text({ Text = icon, TextSize = math.floor(chh * 0.55), Size = UDim2.fromScale(1, 1), ZIndex = 7, Parent = right })
			end
			return nil
		end,
	}
end

local function canShow(ctx: any): () -> boolean
	return function()
		return not talk().showing() and not Picking.active() and not Kit.menuOpen(ctx)
	end
end

-- The prize card itself (the previews draw it too).
function Popup.prizeCard(ctx: any, kind: string, ef: number, pay: any, stars: number?, done: () -> ()): Instance
	local head = if kind == "direct" then "Direct hit!" elseif kind == "hit" then "Probe hit!" elseif kind == "core" then "Core punch!" else "Storm photo!"
	return Jackpot.show(ctx, {
		head = head,
		banner = if kind == "direct" or kind == "core" then Jackpot.BANNER.gold else Jackpot.BANNER.blue,
		hero = Popup.hero(kind, ef, stars),
		tiles = Popup.tiles(pay),
		button = "Keep chasing!",
		sound = if kind == "hit" or kind == "photo" then Sfx.reward else Sfx.win,
	}, done)
end

local seq = 0
function Popup.prize(ctx: any, kind: string, ef: number, pay: any, stars: number?)
	seq += 1
	Kit.push(ctx, `storm:{kind}:{seq}`, 5, function(done)
		if kind == "direct" or kind == "core" then
			Juice.celebrate(1)
		end
		Popup.prizeCard(ctx, kind, ef, pay, stars, done)
	end, canShow(ctx))
end

-- ---- How your chase went --------------------------------------------------------------------------

-- What you've been paid by the storm you're chasing (coins, XP as it landed, gems).
local earned = { storm = -1, coins = 0, xp = 0, gems = 0 }
local function earn(pay: any)
	local i = Rules.index(workspace:GetServerTimeNow())
	if earned.storm ~= i then
		earned = { storm = i, coins = 0, xp = 0, gems = 0 }
	end
	earned.coins += pay.coins or 0
	earned.gems += pay.gems or 0
	if (pay.xp or 0) > 0 then
		earned.xp += data.xpGain(level(), pay.xp)
	end
end

-- The end of a chase: SWEPT AWAY, or the storm's over. The storm's rating, everything you earned
-- from it, and when you're back in (out: server time) or the next one touches down.
function Popup.endCard(ctx: any, kind: string, storm: any, got: any, done: () -> (), out: number?): Instance
	local overlay: Instance
	local function close()
		if Kit.closing(overlay) then
			return
		end
		Kit.dismiss(overlay)
		done()
	end
	overlay = Kit.overlay(ctx, false, close)
	local tiles = {}
	if got.coins > 0 then
		table.insert(tiles, { pic = "coin", text = Ui.commas(got.coins) })
	end
	if got.xp > 0 then
		table.insert(tiles, { text = Ui.commas(got.xp) })
	end
	if got.gems > 0 then
		table.insert(tiles, { pic = "bucks", text = Ui.commas(got.gems) })
	end
	local some = #tiles > 0
	local W, H = 460, if some then 400 else 276
	local shadow, face = Ui.shadowed({ Name = "StormEnd", ZIndex = 45, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(W, H), Parent = overlay }, { radius = 24, stroke = 3, drop = 6, dark = 0.35, color = Ui.WHITE })
	Ui.gradient("#2f5d8a", "#132a44").Parent = face
	Ui.text({ Text = if kind == "swept" then "SWEPT AWAY!" else "STORM OVER", TextSize = 42, TextColor3 = ORANGE, Position = UDim2.fromOffset(20, 18), Size = UDim2.new(1, -40, 0, 48), Stroke = 3, Shadow = 3, ZIndex = 46, Parent = face })
	-- The storm: the tornado with its rating beside it.
	Ui.text({ Text = "🌪️", TextSize = 62, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(0.5, -6, 0, 78), Size = UDim2.fromOffset(84, 72), ZIndex = 46, Parent = face })
	Popup.badge(face, storm.rating, Vector2.new(92, 44), UDim2.new(0.5, 8, 0, 92), 46)
	if some then
		Ui.text({ Text = if kind == "swept" then "You keep" else "You earned", TextSize = 22, Position = UDim2.fromOffset(20, 156), Size = UDim2.new(1, -40, 0, 28), Stroke = 2, ZIndex = 46, Parent = face })
		local TW, TH, GAP = 122, 86, 12
		local x = (W - (#tiles * TW + (#tiles - 1) * GAP)) / 2
		for i, t in tiles do
			local tile = Ui.new("Frame", { Name = "Earned", Position = UDim2.fromOffset(x + (i - 1) * (TW + GAP), 192), Size = UDim2.fromOffset(TW, TH), BackgroundColor3 = Color3.fromHex("#0d1b2c"), BackgroundTransparency = 0.25, ZIndex = 46, Parent = face }, { Ui.corner(16), Ui.stroke(1.5, Color3.fromHex("#8fb3d9"), 0.5) })
			if t.pic then
				RewardPic.draw(t.pic, "🎁", tile, 42, UDim2.new(0.5, 0, 0, 28), 47)
			else
				Ui.text({ Text = "XP", TextSize = 32, TextColor3 = Color3.fromHex("#c9a9ff"), Position = UDim2.fromOffset(0, 8), Size = UDim2.new(1, 0, 0, 40), Stroke = 2.5, ZIndex = 47, Parent = tile })
			end
			local size = 26
			while size > 16 and Ui.textWidth(t.text, size) > TW - 16 do
				size -= 1
			end
			Ui.text({ Text = t.text, TextSize = size, Position = UDim2.fromOffset(6, 50), Size = UDim2.new(1, -12, 0, 30), Stroke = 2.5, ZIndex = 47, Parent = tile })
		end
	end
	local function nextText(): string
		local t = workspace:GetServerTimeNow()
		if out then
			local again, same = Rules.chaseAgain(storm, out, t)
			if same and t >= again then
				return "You're back in!"
			end
			return `{if same then "Back in" else "Chase again in"} {Rules.clock(math.max(0, again - t))}`
		end
		return `Next tornado in {Rules.clock(math.max(0, Rules.at(t).next - t))}`
	end
	local nextLine = Ui.text({ Text = nextText(), TextSize = 22, Position = UDim2.new(0, 20, 1, -108), Size = UDim2.new(1, -40, 0, 30), Stroke = 2, ZIndex = 46, Parent = face })
	Ui.buy({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16), Size = UDim2.fromOffset(150, 48), ZIndex = 47, Parent = face }, "OK", "green", close, 24)
	task.spawn(function()
		while not Kit.closing(overlay) do
			nextLine.Text = nextText()
			task.wait(0.5)
		end
	end)
	local room = ctx.gui and ctx.gui:IsA("GuiObject") and (ctx.gui :: GuiObject).Size or nil
	if room and room.Y.Offset > 0 then
		local sc = math.min(1, (room.Y.Offset - 24) / H, (room.X.Offset - 24) / W)
		if sc < 1 then
			Ui.new("UIScale", { Scale = sc, Parent = shadow })
		end
	end
	Motion.pop(shadow)
	pcall(Sfx.notify)
	return overlay
end

function Popup.ended(ctx: any, kind: string, i: number, out: number?)
	local got = if earned.storm == i then earned else { coins = 0, xp = 0, gems = 0 }
	Kit.push(ctx, `storm:end:{i}`, 6, function(done)
		Popup.endCard(ctx, kind, Rules.storm(i), got, done, out)
	end, canShow(ctx))
end

-- ---- Milestones (shared/Storms.MILESTONES) ---------------------------------------------------------

-- A car really in the game data (data.carDef stands in a "Coming Soon" car for any other id): the
-- Doppler, once a publish has drawn it in.
local function realCar(id: string?): any
	if not id then
		return nil
	end
	for _, c in data.CARS do
		if c.id == id then
			return c
		end
	end
	return nil
end

local MILESTONE_HEAD = { chaser = "10 probe hits!", witness = "All six ratings!", eye = "25 core punches!", legend = "100 probe hits!" }

local function auraHero(id: string): any
	local RollOdds = require(Shared:WaitForChild("RollOdds")) :: any
	local t = RollOdds.tierOf(id, "auras")
	return {
		name = `{RollOdds.AURA_NAMES[id] or id} Aura{if t and t.luck then ` (x{t.luck} luck)` else ""}`,
		draw = function(box: Frame, w: number, h: number): RBXScriptConnection?
			local SecretPrize = require(script.Parent.SecretPrize) :: any
			local _, conn = SecretPrize.orb(box, id, math.min(w, h) - 30, UDim2.fromScale(0.5, 0.5))
			return conn
		end,
	}
end

-- A milestone's card: exactly what it gives. The title as a tile (as it shows over your head), the
-- gems as the hero, or the aura's orb, or the Doppler itself springing up.
function Popup.milestoneCard(ctx: any, key: string, done: () -> ()): Instance?
	local m: any = nil
	for _, x in Rules.MILESTONES do
		if x.key == key then
			m = x
		end
	end
	if not m then
		done()
		return nil
	end
	local tiles: { any } = {}
	if m.title then
		table.insert(tiles, { pic = "title", words = m.title, weight = 1.8 })
	end
	local car = if realCar(m.car) then m.car else nil
	local hero = if m.aura then auraHero(m.aura) else nil
	if car or hero then
		table.insert(tiles, { pic = "bucks", value = m.gems })
	end
	return Jackpot.show(ctx, {
		head = MILESTONE_HEAD[m.key] or "Milestone!",
		banner = Jackpot.BANNER.gold,
		hero = hero,
		cars = if car then { car } else nil,
		gems = if hero == nil and car == nil then m.gems else nil,
		tiles = tiles,
		button = "Awesome!",
		sound = Sfx.win,
	}, done)
end

function Popup.milestone(ctx: any, key: string)
	seq += 1
	Kit.push(ctx, `storm:ms:{key}:{seq}`, 4, function(done)
		Juice.celebrate(2)
		Popup.milestoneCard(ctx, key, done)
	end, canShow(ctx))
end

-- Dr. Rae's goals: each milestone, how far you are, and exactly what it gives.
local goals: Instance? = nil
function Popup.goals(ctx: any)
	if goals and goals.Parent then
		return
	end
	local rec = chase().record()
	local overlay: Instance
	local function close()
		if Kit.closing(overlay) then
			return
		end
		Kit.dismiss(overlay)
		goals = nil
	end
	overlay = Kit.overlay(ctx, false, close)
	goals = overlay
	local ROW = 84
	local W, H = 520, 104 + #Rules.MILESTONES * (ROW + 8) + 66
	local shadow, face = Ui.shadowed({ Name = "StormGoals", ZIndex = 45, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(W, H), Parent = overlay }, { radius = 22, stroke = 3, drop = 6, dark = 0.35, color = Ui.WHITE })
	Ui.gradient("#2f5d8a", "#132a44").Parent = face
	talk().portrait("rae", face, 76, UDim2.fromOffset(20, 14), 46)
	Ui.text({ Text = "STORM GOALS", TextSize = 36, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(112, 30), Size = UDim2.new(1, -130, 0, 40), TextColor3 = ORANGE, Stroke = 3, Shadow = 3, ZIndex = 46, Parent = face })
	local RollOdds = require(Shared:WaitForChild("RollOdds")) :: any
	for i, m in Rules.MILESTONES do
		local y = 100 + (i - 1) * (ROW + 8)
		local have, need = Rules.goal(rec, m)
		local got = bit32.band(rec.ms, m.bit) ~= 0
		local row = Ui.new("Frame", { Name = m.key, Position = UDim2.fromOffset(18, y), Size = UDim2.new(1, -36, 0, ROW), BackgroundColor3 = Color3.fromHex("#0d1b2c"), BackgroundTransparency = 0.25, ZIndex = 46, Parent = face }, { Ui.corner(16), Ui.stroke(1.5, Color3.fromHex(if got then "#ffd23f" else "#8fb3d9"), if got then 0.1 else 0.6) })
		local tile = Ui.new("Frame", { Position = UDim2.fromOffset(9, 9), Size = UDim2.fromOffset(ROW - 18, ROW - 18), BackgroundColor3 = Color3.fromHex("#ffd23f"), ZIndex = 47, Parent = row }, { Ui.corner(12), Ui.stroke(2, INK) })
		Ui.text({ Text = m.icon, TextSize = 32, Size = UDim2.fromScale(1, 1), ZIndex = 48, Parent = tile })
		local wl = Ui.text({ Text = string.upper(m.words), TextSize = 20, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(ROW + 2, 8), Size = UDim2.new(1, -ROW - 170, 0, 26), Stroke = 2, TextScaled = true, ZIndex = 47, Parent = row })
		Ui.new("UITextSizeConstraint", { MaxTextSize = 20, MinTextSize = 12, Parent = wl })
		-- How far: a bar with "7/10" on it, or DONE.
		local bar = Ui.new("Frame", { Name = "Bar", Position = UDim2.fromOffset(ROW + 2, 44), Size = UDim2.new(1, -ROW - 170, 0, 26), BackgroundColor3 = Color3.fromHex("#06101c"), ZIndex = 47, Parent = row }, { Ui.corner(13), Ui.stroke(1.5, INK) })
		Ui.barFill(Ui.new("Frame", { Name = "Fill", Size = UDim2.fromScale(math.clamp(have / need, 0, 1), 1), BackgroundColor3 = Color3.fromHex(if got then "#ffd23f" else "#4fd08a"), ZIndex = 48, Parent = bar }, { Ui.corner(13) }), 26)
		Ui.text({ Text = if got then "DONE" else `{have}/{need}`, TextSize = 18, Size = UDim2.fromScale(1, 1), Stroke = 2, ZIndex = 49, Parent = bar })
		-- The prize, exactly: the Doppler itself, the aura's orb, or the title; the gems under it.
		local prize = Ui.new("Frame", { Name = "Prize", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(152, ROW - 12), BackgroundColor3 = Color3.fromHex("#1d3654"), ZIndex = 47, Parent = row }, { Ui.corner(12) })
		local top = Ui.new("Frame", { Name = "What", Size = UDim2.new(1, 0, 0, ROW - 40), BackgroundTransparency = 1, ZIndex = 48, Parent = prize })
		-- (A picture on the left when there is one, its name beside it.)
		local def = realCar(m.car)
		local picW = 0
		if def then
			local Thumb = require(script.Parent.Parent.Thumb) :: any
			local pic = Thumb.car(m.car, UDim2.fromOffset(70, ROW - 40), { color = (def.colors or { "#5b6b3a" })[1], finish = "gloss", stripe = false })
			pic.ZIndex = 49
			pic.Parent = top
			picW = 70
		elseif m.aura then
			local SecretPrize = require(script.Parent.SecretPrize) :: any
			SecretPrize.orb(top, m.aura, ROW - 50, UDim2.fromOffset(24, (ROW - 40) / 2 + 2))
			picW = 46
		end
		local name = if m.car then "Doppler truck" elseif m.aura then (RollOdds.AURA_NAMES[m.aura] or m.aura) else m.title
		local tl = Ui.text({ Text = string.upper(name), TextSize = 17, Position = UDim2.fromOffset(picW + 4, 2), Size = UDim2.new(1, -picW - 10, 1, -2), TextColor3 = Color3.fromHex("#ffd27a"), Stroke = 2, TextScaled = true, TextWrapped = true, ZIndex = 49, Parent = top })
		Ui.new("UITextSizeConstraint", { MaxTextSize = 17, MinTextSize = 10, Parent = tl })
		Ui.text({ Text = `💎 {m.gems}`, TextSize = 18, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -4), Size = UDim2.new(1, 0, 0, 24), Stroke = 2, ZIndex = 49, Parent = prize })
	end
	Ui.buy({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -14), Size = UDim2.fromOffset(150, 44), ZIndex = 47, Parent = face }, "OK", "green", close, 22)
	local room = ctx.gui and ctx.gui:IsA("GuiObject") and (ctx.gui :: GuiObject).Size or nil
	if room and room.Y.Offset > 0 then
		local sc = math.min(1, (room.Y.Offset - 24) / H, (room.X.Offset - 24) / W)
		if sc < 1 then
			Ui.new("UIScale", { Scale = sc, Parent = shadow })
		end
	end
	Motion.pop(shadow)
	pcall(Sfx.notify)
end

-- ---- The Storm Kit (talk to Dr. Rae) -------------------------------------------------------------

local KIT_ICON = { probe4 = "📡", probe5 = "📡", radar = "🎯", plating = "🛡️" }

local shop: Instance? = nil
function Popup.kit(ctx: any)
	if shop and shop.Parent then
		return
	end
	local rec = chase().record()
	local overlay: Instance
	local function close()
		if Kit.closing(overlay) then
			return
		end
		Kit.dismiss(overlay)
		shop = nil
	end
	overlay = Kit.overlay(ctx, false, close)
	shop = overlay
	local rows = #Rules.KIT
	local ROW = 70
	local W, H = 480, 118 + rows * (ROW + 8) + 66
	local shadow, face = Ui.shadowed({ Name = "StormKit", ZIndex = 45, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(W, H), Parent = overlay }, { radius = 22, stroke = 3, drop = 6, dark = 0.35, color = Ui.WHITE })
	Ui.gradient("#2f5d8a", "#132a44").Parent = face
	Ui.new("UISizeConstraint", { MaxSize = Vector2.new(W, H), Parent = shadow })
	talk().portrait("rae", face, 76, UDim2.fromOffset(20, 18), 46)
	Ui.text({ Text = "STORM KIT", TextSize = 36, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(112, 22), Size = UDim2.new(1, -244, 0, 40), TextColor3 = ORANGE, Stroke = 3, Shadow = 3, ZIndex = 46, Parent = face })
	-- Your probes a storm, from the kit.
	Ui.text({ Text = `📡 {Rules.probesFor(rec.kit)} probes a storm`, TextSize = 18, Body = true, Weight = "heavy", TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(112, 64), Size = UDim2.new(1, -244, 0, 24), TextColor3 = Color3.fromHex("#cfe0f0"), ZIndex = 46, Parent = face })
	-- ❓: Dr. Rae's hello again.
	Ui.button({ Name = "Help", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -18, 0, 22), Size = UDim2.fromOffset(48, 48), ZIndex = 47, Parent = face }, "white", function()
		close()
		task.delay(0.25, function()
			talk().play(Rules.HELLO)
		end)
	end, { text = "❓", textSize = 24, radius = 14, stroke = 2.5 })
	-- 🏆: the storm goals (milestones) and how far you are.
	Ui.button({ Name = "Goals", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -74, 0, 22), Size = UDim2.fromOffset(48, 48), ZIndex = 47, Parent = face }, "white", function()
		close()
		task.delay(0.25, function()
			Popup.goals(ctx)
		end)
	end, { text = "🏆", textSize = 24, radius = 14, stroke = 2.5 })
	local coins = 0
	pcall(function()
		coins = store.useGame.getState().coins or 0
	end)
	for i, k in Rules.KIT do
		local y = 110 + (i - 1) * (ROW + 8)
		local row = Ui.new("Frame", { Name = k.id, Position = UDim2.fromOffset(18, y), Size = UDim2.new(1, -36, 0, ROW), BackgroundColor3 = Color3.fromHex("#0d1b2c"), BackgroundTransparency = 0.25, ZIndex = 46, Parent = face }, { Ui.corner(16), Ui.stroke(1.5, Color3.fromHex("#8fb3d9"), 0.6) })
		local tile = Ui.new("Frame", { Position = UDim2.fromOffset(8, 8), Size = UDim2.fromOffset(ROW - 16, ROW - 16), BackgroundColor3 = Color3.fromHex("#ffd23f"), ZIndex = 47, Parent = row }, { Ui.corner(12), Ui.stroke(2, INK) })
		Ui.text({ Text = KIT_ICON[k.id] or "🧰", TextSize = 30, Size = UDim2.fromScale(1, 1), ZIndex = 48, Parent = tile })
		Ui.text({ Text = string.upper(k.name), TextSize = 22, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(ROW + 4, 8), Size = UDim2.new(1, -ROW - 150, 0, 28), Stroke = 2, ZIndex = 47, Parent = row })
		local wl = Ui.text({ Text = k.words, TextSize = 16, Body = true, Weight = "heavy", TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(ROW + 4, 38), Size = UDim2.new(1, -ROW - 150, 0, 22), TextColor3 = Color3.fromHex("#cfe0f0"), ZIndex = 47, Parent = row })
		Ui.new("UITextSizeConstraint", { MaxTextSize = 16, MinTextSize = 11, Parent = wl })
		local owned = Rules.hasKit(rec.kit, k.id)
		local locked = k.needs ~= nil and not Rules.hasKit(rec.kit, k.needs)
		local btnProps = { Name = "Buy", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(124, 46), ZIndex = 48, Parent = row }
		if owned then
			Ui.buy(btnProps, "OWNED", "grey", nil, 18)
		elseif locked then
			Ui.buy(btnProps, "🔒 4TH FIRST", "grey", nil, 15)
		else
			local id = k.id
			Ui.buy(btnProps, `💰 {Ui.compact(k.price)}`, if coins >= k.price then "green" else "broke", function()
				local rem = ReplicatedStorage:FindFirstChild("Cartopia")
				local r = rem and rem:FindFirstChild("Storm") :: RemoteFunction?
				if not r then
					return
				end
				task.spawn(function()
					local ok, res = pcall(function()
						return (r :: RemoteFunction):InvokeServer("buy", id)
					end)
					if ok and type(res) == "table" and res.ok then
						close()
						pcall(Sfx.buy)
						Juice.celebrate(1)
						if ctx.toast then
							ctx.toast(`{KIT_ICON[id] or "🧰"} {k.name} is yours!`)
						end
					end
				end)
			end, 18)
		end
	end
	Ui.buy({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -14), Size = UDim2.fromOffset(150, 44), ZIndex = 47, Parent = face }, "OK", "green", close, 22)
	-- (Shrunk only if it doesn't fit the HUD's own (already scaled) space.)
	local room = ctx.gui and ctx.gui:IsA("GuiObject") and (ctx.gui :: GuiObject).Size or nil
	if room and room.Y.Offset > 0 then
		local sc = math.min(1, (room.Y.Offset - 24) / H, (room.X.Offset - 24) / W)
		if sc < 1 then
			Ui.new("UIScale", { Scale = sc, Parent = shadow })
		end
	end
	Motion.pop(shadow)
	pcall(Sfx.notify)
end

-- ---- In the game ---------------------------------------------------------------------------------

local function sayHello(done: (() -> ())?)
	talk().play(Rules.HELLO, function()
		local rem = ReplicatedStorage:FindFirstChild("Cartopia")
		local r = rem and rem:FindFirstChild("Storm") :: RemoteFunction?
		if r then
			task.spawn(function()
				pcall(function()
					(r :: RemoteFunction):InvokeServer("hello")
				end)
			end)
		end
		if done then
			done()
		end
	end)
end

function Popup.start(ctx: any)
	local root = ctx.gui and ctx.gui:FindFirstChild("Root") or ctx.gui
	local began = os.clock()
	local carded: { [number]: boolean } = {}
	local arrived = false
	local toast = function(text: string)
		if ctx.toast then
			ctx.toast(text)
		end
	end

	local Storms = require(script.Parent.Parent.Storms) :: any
	Storms.onRae = function()
		if Kit.menuOpen(ctx) or RaceLock.active() or talk().showing() then
			return
		end
		if not chase().record().hello then
			sayHello()
		else
			Popup.kit(ctx)
		end
	end
	local Chase = chase()
	Chase.onWhy = toast
	Chase.onNews = function(n: any)
		if n.kind == "probe" then
			if n.result == "miss" then
				toast("📡 Your probe missed. Get right in its path!")
			elseif n.pay then
				earn(n.pay)
				Popup.prize(ctx, n.result, n.ef or 0, n.pay)
			end
		elseif n.kind == "core" and n.pay then
			earn(n.pay)
			Popup.prize(ctx, "core", n.ef or 0, n.pay)
		elseif n.kind == "milestone" and type(n.key) == "string" then
			Popup.milestone(ctx, n.key)
		end
	end
	Chase.onSwept = function(st: any, out: number)
		Popup.ended(ctx, "swept", st.i, out)
	end
	Chase.onOver = function(i: number)
		-- (Only if you took part and are still out there; swept away at the end, you've had your card.)
		local rec = Chase.record()
		if rec.storm ~= i or rec.out >= Rules.storm(i).ends or Chase.busy() then
			return
		end
		if rec.used > 0 or rec.photo > 0 or rec.core then
			Popup.ended(ctx, "over", i)
		end
	end
	Chase.onPhoto = function(r: any)
		local stars = r.stars or 0
		if stars == 0 then
			toast("📸 Too far or off target. Aim right at the funnel!")
		elseif r.pay and (r.pay.coins or 0) > 0 then
			earn(r.pay)
			Popup.prize(ctx, "photo", r.ef or 0, r.pay, stars)
		else
			toast(`📸 {stars} stars. Your best this storm: {r.best or stars}`)
		end
	end

	task.spawn(function()
		while true do
			task.wait(1)
			local ok, err = pcall(function()
				local s = store.useGame.getState()
				if s.level == nil or (s.tutorial or 99) < 99 or s.visiting then
					return
				end
				local t = workspace:GetServerTimeNow()
				local st = Rules.at(t)
				local at = rootPos()
				-- Arriving at the Storm Center: the title, and Dr. Rae's hello the first time ever.
				if at and Rules.atCenter(at.X, at.Z) then
					if not arrived then
						arrived = true
						local PlaceBanner = require(script.Parent.Parent.PlaceBanner) :: any
						PlaceBanner.show("Storm Center", "Chase tornadoes with Dr. Rae", "🌪️")
						if not chase().record().hello then
							task.delay(3.5, function()
								if not talk().showing() and not Kit.menuOpen(ctx) then
									sayHello()
								end
							end)
						end
					end
				elseif at and not Rules.atCenter(at.X, at.Z, 120) then
					arrived = false
				end
				if st.phase == "calm" or st.phase == "rope" then
					if card then
						closeCard()
					end
					return
				end
				if card and card.Parent == nil then
					card = nil
				end
				local d = if at then Vector2.new(at.X - st.x, at.Z - st.z).Magnitude else math.huge
				-- The warning: once a storm, far from it (near it, the radar card has the slot).
				if carded[st.i] or card or os.clock() - began < Popup.FIRST_AFTER then
					return
				end
				if d <= Chase.RADAR_NEAR + 200 or Chase.busy() then
					return
				end
				if player:GetAttribute("NeedsPlot") == true or Picking.active() or Kit.menuOpen(ctx) or talk().showing() then
					return
				end
				carded[st.i] = true
				-- (Its turn in the main screen's one spot: client/Notices.)
				Notices.card("storm", function()
					return Popup.card(root, ctx, st)
				end, { rank = 2 })
			end)
			if not ok then
				warn("Storm card:", err)
			end
		end
	end)
end

return Popup
