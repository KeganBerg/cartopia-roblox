--!strict
-- The Endless Depths' cards (client/Depths plays the floors; server/Depths keeps the runs):
--   - the seal's card in the Hell Gate's vault: the next prize, your best floor, DESCEND (or, once
--     a camp's been reached, from there or from floor 1);
--   - the run card in the top-centre stack while you're down there (client/RacewayHud.layout):
--     the floor, your lantern flames, a speedrun's clock, LEAVE;
--   - a chest's prize (the exact item, Popups/Jackpot) and the card when a run ends.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Depths = require(Shared:WaitForChild("Depths")) :: any
local RollOdds = require(Shared:WaitForChild("RollOdds")) :: any
local Ui = require(script.Parent.Parent.Ui) :: any
local Motion = require(script.Parent.Parent.Motion) :: any
local RacewayHud = require(script.Parent.Parent.RacewayHud) :: any
local Kit = require(script.Parent.Kit) :: any
local Jackpot = require(script.Parent.Jackpot) :: any
local RewardPic = require(script.Parent.Parent.RewardPic) :: any

local Cards = {}

local me = Players.LocalPlayer
local ctx: any = nil

local function fmt(n: number): string
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (out:gsub("^,", ""))
end
Cards.fmt = fmt

function Cards.toast(text: string)
	if ctx and ctx.toast then
		ctx.toast(text)
	end
end

-- ---------------------------------------------------------------------------------------------
-- The seal's card.

-- Big and simple (Kegan, 2026-12-24: no wall of text, no tags): the next one-time prize as pictures,
-- your best floor, and the button.
local W = 460
local GOLD = Color3.fromHex("#ffd23f")

-- A title as it's worn over your head.
local function titlePill(parent: Instance, title: string, size: number, at: UDim2): Frame
	local words = string.upper(title)
	local pill = Ui.new("Frame", { Name = "TitlePill", AnchorPoint = Vector2.new(0.5, 0.5), Position = at, Size = UDim2.fromOffset(Ui.textWidth(words, size) + size * 1.5, size * 1.9), BackgroundColor3 = Color3.fromHex("#0b3954"), Parent = parent }, {
		Ui.round(),
		Ui.stroke(3, Kit.GOLD),
	})
	Ui.text({ Text = words, TextSize = size, TextColor3 = Color3.fromHex("#9be7ff"), Size = UDim2.fromScale(1, 1), Parent = pill })
	return pill
end

-- A row of things side by side, centred on y: { w, draw(at: UDim2) }.
local function rowOf(list: { { w: number, draw: (UDim2) -> () } }, y: number, gap: number)
	local total = -gap
	for _, it in list do
		total += it.w + gap
	end
	local x = -total / 2
	for _, it in list do
		it.draw(UDim2.new(0.5, x + it.w / 2, 0, y))
		x += it.w + gap
	end
end

-- What a milestone holds, as pictures: the car big (or its title, where there's no car), then the
-- aura, the trophy and the title, then the coins and gems. Returns how tall it came out.
local function prize(parent: Instance, m: any, y0: number): number
	local y = y0
	local data = require(Shared:WaitForChild("Game"):WaitForChild("data")) :: any
	local def = m.car and data.carDef(m.car)
	if def then
		local vw, vh = W - 90, 138
		local ok, vp = pcall(function()
			local Thumb = (require :: any)(script.Parent.Parent.Thumb)
			return Thumb.car(m.car, UDim2.fromOffset(vw, vh), { color = (def.colors or { "#1a1a1a" })[1] }, nil, nil, nil, nil, nil, nil, function(model: Model)
				local v = model:FindFirstAncestorOfClass("ViewportFrame")
				if v then
					Thumb.pose(v, model, { yaw = 30, pitch = 14, aspect = vw / vh, fill = 0.98, middle = true })
				end
			end)
		end)
		if ok and vp then
			vp.AnchorPoint = Vector2.new(0.5, 0)
			vp.Position = UDim2.new(0.5, 0, 0, y)
			vp.Parent = parent
		end
		y += vh + 4
	end
	local row = {}
	if m.aura then
		table.insert(row, { w = 50, draw = function(at: UDim2)
			local SecretPrize = require(script.Parent.SecretPrize) :: any
			local o, conn = SecretPrize.orb(parent, m.aura, 42, at)
			o.Destroying:Connect(function()
				conn:Disconnect()
			end)
		end })
	end
	if m.trophy then
		table.insert(row, { w = 52, draw = function(at: UDim2)
			local TrophyPic = require(script.Parent.Parent.TrophyPic) :: any
			TrophyPic.draw(parent, m.trophy, 4, 52, at, { tile = true, z = 4 })
		end })
	end
	if m.title then
		-- (The one thing to show off on a floor with no car: big.)
		local size = if m.car then 19 else 34
		table.insert(row, { w = Ui.textWidth(string.upper(m.title), size) + size * 1.5, draw = function(at: UDim2)
			titlePill(parent, m.title, size, at)
		end })
	end
	if #row > 0 then
		local rh = if m.car then 56 else 84
		rowOf(row, y + rh / 2, 18)
		y += rh + 8
	end
	local Icons = require(script.Parent.Parent.Icons) :: any
	local money = {}
	for _, k in { "coins", "gems" } do
		if m[k] then
			local text = Ui.compact(m[k])
			local tw = Ui.textWidth(text, 30) + 6
			table.insert(money, { w = 40 + 8 + tw, draw = function(at: UDim2)
				local cell = Ui.new("Frame", { Name = `Prize_{k}`, AnchorPoint = Vector2.new(0.5, 0.5), Position = at, Size = UDim2.fromOffset(48 + tw, 40), BackgroundTransparency = 1, Parent = parent })
				local icon = Icons.picture(if k == "coins" then "coin" else "bucks", cell, 40)
				icon.AnchorPoint = Vector2.new(0, 0.5)
				icon.Position = UDim2.fromScale(0, 0.5)
				Ui.text({ Name = "Amount", Text = text, TextSize = 30, Position = UDim2.fromOffset(48, 0), Size = UDim2.new(1, -48, 1, 0), TextXAlignment = Enum.TextXAlignment.Left, Stroke = 2, Parent = cell })
			end })
		end
	end
	if #money > 0 then
		rowOf(money, y + 20, 34)
		y += 40
	end
	return y - y0
end

function Cards.descend(info: { [string]: any }, go: (fromCamp: boolean) -> ())
	if not ctx then
		return
	end
	local overlay: any = nil
	local function close()
		Kit.dismiss(overlay)
	end
	overlay = Kit.overlay(ctx, false, close)
	overlay.Name = "Popup"
	local camp, best = info.camp or 0, info.best or 0
	local nextUp = Depths.nextMilestone(best)
	local shadow, face = Kit.card(overlay, W, 400)
	Kit.title(face, "THE ENDLESS DEPTHS", 18, 34)
	local y = 70
	-- The next one-time prize, exactly what's in it.
	if nextUp then
		local box = Ui.new("Frame", { Name = "NextPrize", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, y), BackgroundColor3 = Ui.WHITE, Parent = face }, {
			Ui.corner(16),
			Ui.gradient(Ui.COLORS.navy[1], Ui.COLORS.navy[2]),
		})
		Ui.text({ Name = "Head", Text = `FLOOR {nextUp.floor} PRIZE`, TextSize = 24, Position = UDim2.fromOffset(0, 12), Size = UDim2.new(1, 0, 0, 28), TextColor3 = GOLD, Stroke = 2, Parent = box })
		local bh = 46 + prize(box, nextUp, 46) + 16
		box.Size = UDim2.fromOffset(W - 48, bh)
		y += bh + 14
	end
	if best > 0 then
		Ui.text({ Name = "Best", Text = `YOUR BEST: FLOOR {best}`, TextSize = 26, Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, 30), Stroke = 2, Parent = face })
		y += 30 + 14
	end
	-- One big way down; once there's a camp to start from, that, with floor 1 beside it.
	if camp > 0 then
		local w1 = 116
		local w2 = W - 48 - w1 - 12
		Kit.button(face, `START FLOOR {camp + 1}`, -(w1 + 12) / 2, y, w2, 58, "green", function()
			close()
			go(true)
		end, 28)
		Kit.button(face, "FLOOR 1", (w2 + 12) / 2, y, w1, 58, "garage", function()
			close()
			go(false)
		end, 20)
	else
		Kit.button(face, "DESCEND", 0, y, W - 48, 58, "green", function()
			close()
			go(false)
		end, 28)
	end
	shadow.Size = UDim2.fromOffset(W, y + 58 + 28)
	Ui.closeButton({ Name = "Close", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 12), Size = UDim2.fromOffset(36, 36), ZIndex = 5, Parent = face }, close)
end

-- ---------------------------------------------------------------------------------------------
-- The run card (top centre).

local card: Frame? = nil
local parts: { [string]: any } = {}
local CW, CH = 330, 96
local leaveArmed = 0
local closeOver: (() -> ())? = nil
local lastRun = 0 -- when the last run's card came up

function Cards.run(floor: number, flames: number, world: string, onLeave: () -> ())
	if not ctx then
		return
	end
	local root = ctx.gui
	if not card or not card.Parent then
		lastRun = os.clock()
		if closeOver then
			-- (The last run's card, left open: this run's own card is up now.)
			closeOver()
		end
		local shadow, face = Ui.shadowed({ Name = "DepthsCard", ZIndex = 20, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 124), Size = UDim2.fromOffset(CW, CH), Parent = root }, { radius = 18, stroke = 2.5, drop = 4, colors = "navy" })
		card = shadow
		parts.floor = Ui.text({ Name = "Floor", Text = "", TextSize = 30, Position = UDim2.fromOffset(16, 6), Size = UDim2.new(1, -130, 0, 36), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromHex("#ffd23f"), Stroke = 2, Shadow = 3, ZIndex = 21, Parent = face })
		parts.world = Ui.text({ Name = "World", Text = "", TextSize = 17, Body = true, Position = UDim2.fromOffset(16, 42), Size = UDim2.new(1, -130, 0, 22), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 21, Parent = face })
		parts.clock = Ui.text({ Name = "Clock", Text = "", TextSize = 17, Body = true, Position = UDim2.fromOffset(16, 66), Size = UDim2.new(1, -130, 0, 22), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromHex("#7cf29c"), ZIndex = 21, Parent = face })
		local flamesRow = Ui.new("Frame", { Name = "Flames", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 8), Size = UDim2.fromOffset(108, 36), BackgroundTransparency = 1, ZIndex = 21, Parent = face })
		parts.flames = {}
		for k = 1, Depths.FLAMES do
			parts.flames[k] = Ui.text({ Name = `Flame{k}`, Text = "🔥", TextSize = 28, Position = UDim2.fromOffset((k - 1) * 36, 0), Size = UDim2.fromOffset(36, 36), ZIndex = 22, Parent = flamesRow })
		end
		local _, btn = Ui.buy({ Name = "Leave", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -12, 1, -10), Size = UDim2.fromOffset(108, 34), ZIndex = 22, Parent = face }, "LEAVE", "red", function()
			-- (Twice: a stray tap doesn't end a run.)
			if os.clock() - leaveArmed < 3 then
				leaveArmed = 0
				onLeave()
			else
				leaveArmed = os.clock()
				Cards.toast("Tap LEAVE again to climb back up (you keep everything you found)")
			end
		end, 17)
		parts.leave = btn
		RacewayHud.layout()
		pcall(Motion.pop, shadow)
	end
	Ui.setText(parts.floor, `FLOOR {floor}`)
	parts.world.Text = world
	for k, l in parts.flames do
		l.TextTransparency = if k <= flames then 0 else 0.75
	end
end

-- A speedrun's clock under the world's name (nil: none).
function Cards.clock(text: string?, good: boolean?)
	if parts.clock then
		parts.clock.Text = text or ""
		parts.clock.TextColor3 = Color3.fromHex(if good == false then "#ff8a7a" else "#7cf29c")
	end
end

function Cards.hideRun()
	if card then
		card:Destroy()
		card = nil
		parts = {}
		RacewayHud.layout()
	end
end

-- ---------------------------------------------------------------------------------------------
-- Prizes.

local function skinName(id: string): string
	local ok, name = pcall(function()
		local data = require(Shared:WaitForChild("Game"):WaitForChild("data")) :: any
		local def = data.skinDef(id) or data.modSkinDef(id)
		return def and def.name
	end)
	return if ok and name then name else id
end

-- A chest's prize: the exact item as the Jackpot card's hero (the coins, the gems, the paint's
-- swatch, the potion, the aura's orb), its name under it.
function Cards.lootCard(loot: { [string]: any }, done: () -> ())
	local tier = Depths.TIER[loot.tier or "bronze"]
	local head = `{tier and tier.name or "Chest"}!`
	if loot.gems then
		Jackpot.show(ctx, { head = head, gems = loot.gems, button = "NICE!" }, done)
		return
	end
	local name, draw
	if loot.coins then
		name = `💰 {fmt(loot.coins)}`
		draw = function(box: Frame, w: number, h: number): RBXScriptConnection?
			RewardPic.draw("bigcoin", "💰", box, math.min(w, h) - 30, UDim2.fromScale(0.5, 0.5), 5)
			return nil
		end
	elseif loot.potion then
		local p = RollOdds.potion(loot.potion)
		name = if p then p.name else "Lucky Potion"
		draw = function(box: Frame, w: number, h: number): RBXScriptConnection?
			RewardPic.draw(`potion:{loot.potion}`, if p then p.icon else "🧪", box, math.min(w, h) - 40, UDim2.fromScale(0.5, 0.5), 5)
			return nil
		end
	elseif loot.aura then
		local t = RollOdds.tierOf(loot.aura, "auras")
		name = `{RollOdds.AURA_NAMES[loot.aura] or loot.aura} Aura{if t and t.luck then ` (x{t.luck} luck)` else ""}`
		draw = function(box: Frame, w: number, h: number): RBXScriptConnection?
			local SecretPrize = require(script.Parent.SecretPrize) :: any
			local o, conn = SecretPrize.orb(box, loot.aura, math.min(w, h) - 40, UDim2.fromScale(0.5, 0.5))
			o.ZIndex = 5
			return conn
		end
	else
		local t = loot.skinTier or ""
		name = `{skinName(loot.skin)} Paint ({string.upper(string.sub(t, 1, 1))}{string.sub(t, 2)})`
		draw = function(box: Frame, w: number, h: number): RBXScriptConnection?
			RewardPic.draw(`skin:{loot.skin}`, "🎨", box, math.min(w, h) - 40, UDim2.fromScale(0.5, 0.5), 5)
			return nil
		end
	end
	Jackpot.show(ctx, { head = head, hero = { name = name, draw = draw }, button = "NICE!" }, done)
end
function Cards.loot(loot: { [string]: any })
	if not ctx then
		return
	end
	Kit.push(ctx, `depthsLoot{os.clock()}`, 5, function(done)
		Cards.lootCard(loot, done)
	end)
end

-- A milestone's prize (Depths.MILESTONES), once it's gone in: the secrets' prize card.
function Cards.milestoneCard(floor: number, done: () -> ())
	for _, m in Depths.MILESTONES do
		if m.floor == floor then
			local SecretPrize = require(script.Parent.SecretPrize) :: any
			SecretPrize.card(ctx, {
				head = `FLOOR {floor} CLEARED!`,
				name = Depths.NAME,
				car = m.car,
				aura = m.aura,
				coins = m.coins,
				gems = m.gems,
				title = m.title,
				trophy = m.trophy,
				accent = if m.aura then nil elseif m.trophy then "#a878ff" else "#ffb457",
				hero = if m.car then nil else "title",
				heroName = "NEW TITLE",
				plain = true,
			}, done)
			return
		end
	end
	done()
end
function Cards.milestone(floor: number)
	if ctx then
		Kit.push(ctx, `depthsPrize{floor}`, 4, function(done)
			Cards.milestoneCard(floor, done)
		end)
	end
end

-- Last week's prize for the Deepest Floor board's top three.
function Cards.weekCard(place: number, gems: number, floor: number, done: () -> ())
	local SecretPrize = require(script.Parent.SecretPrize) :: any
	SecretPrize.card(ctx, {
		head = "DEEPEST DIVERS!",
		name = `Last week: floor {floor}`,
		coins = 0,
		gems = gems,
		title = Depths.WEEK_TITLE,
		accent = "#ffb457",
		hero = ({ "🥇", "🥈", "🥉" })[place] or "🏅",
		heroName = `FLOOR {floor}`,
		plain = true,
	}, done)
end
function Cards.week(place: number, gems: number, floor: number)
	if ctx then
		Kit.push(ctx, "depthsWeek", 4, function(done)
			Cards.weekCard(place, gems, floor, done)
		end)
	end
end

-- ---------------------------------------------------------------------------------------------
-- The Deepest Floor board on the vault's wall (its stone and frame: shared/DepthsLook.board), drawn
-- into `root`: this week's and the all-time top five, and what Monday pays.
Cards.BOARD_W, Cards.BOARD_H = 640, 460
function Cards.board(root: Instance, got: { [string]: any })
	for _, c in root:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	local gold, bone = Color3.fromHex("#ffd23f"), Color3.fromHex("#efe3c6")
	Ui.text({ Name = "Title", Text = "DEEPEST FLOOR", TextSize = 50, TextColor3 = gold, Position = UDim2.fromOffset(0, 10), Size = UDim2.new(1, 0, 0, 56), Stroke = 2, Parent = root })
	local cw = (Cards.BOARD_W - 60) / 2
	for i, col in { { "THIS WEEK", got.week }, { "ALL TIME", got.all } } do
		local f = Ui.new("Frame", { Name = `Col{i}`, Position = UDim2.fromOffset(20 + (i - 1) * (cw + 20), 74), Size = UDim2.fromOffset(cw, 292), BackgroundColor3 = Color3.fromHex("#0d0a09"), BackgroundTransparency = 0.35, BorderSizePixel = 0, Parent = root }, { Ui.corner(14) })
		Ui.text({ Name = "Head", Text = col[1], TextSize = 26, Position = UDim2.fromOffset(0, 6), Size = UDim2.new(1, 0, 0, 32), Parent = f })
		local rows = if type(col[2]) == "table" then col[2] else {}
		for k = 1, 5 do
			local r = rows[k]
			local y = 44 + (k - 1) * 48
			local c = if k == 1 then gold else bone
			Ui.text({ Name = "Place", Text = tostring(k), TextSize = 28, TextColor3 = c, Position = UDim2.fromOffset(10, y), Size = UDim2.fromOffset(26, 44), Parent = f })
			Ui.text({ Name = "Name", Text = if r then r.name else "Nobody yet", TextSize = 24, Body = true, TextColor3 = c, TextTransparency = if r then 0 else 0.5, TextTruncate = Enum.TextTruncate.AtEnd, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(44, y), Size = UDim2.new(1, -112, 0, 44), Parent = f })
			if r then
				Ui.text({ Name = "Floor", Text = tostring(r.value), TextSize = 32, TextColor3 = c, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.new(1, -66, 0, y), Size = UDim2.fromOffset(54, 44), Parent = f })
			end
		end
	end
	-- Monday's prizes for the top three: the title, then the gems by place.
	Ui.text({ Name = "Prizes", Text = "TOP 3 EVERY MONDAY", TextSize = 24, TextColor3 = gold, Position = UDim2.fromOffset(20, 370), Size = UDim2.new(1, -40, 0, 30), Parent = root })
	local Icons = require(script.Parent.Parent.Icons) :: any
	local row = {}
	table.insert(row, { w = Ui.textWidth(string.upper(Depths.WEEK_TITLE), 19) + 29, draw = function(at: UDim2)
		titlePill(root, Depths.WEEK_TITLE, 19, at)
	end })
	for k, gems in Depths.WEEK_GEMS do
		local text = fmt(gems)
		local tw = Ui.textWidth(text, 27) + 6
		table.insert(row, { w = 38 + tw, draw = function(at: UDim2)
			local cell = Ui.new("Frame", { Name = `Gems{k}`, AnchorPoint = Vector2.new(0.5, 0.5), Position = at, Size = UDim2.fromOffset(38 + tw, 40), BackgroundTransparency = 1, Parent = root })
			local icon = Icons.picture("bucks", cell, 32)
			icon.AnchorPoint = Vector2.new(0, 0.5)
			icon.Position = UDim2.fromScale(0, 0.5)
			Ui.text({ Name = "Amount", Text = text, TextSize = 27, TextColor3 = Ui.WHITE, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(38, 0), Size = UDim2.new(1, -38, 1, 0), Parent = cell })
		end })
	end
	rowOf(row, 426, 24)
end

-- The run's end: how deep you got.
function Cards.over(floor: number, why: string, best: number?)
	if not ctx then
		return
	end
	local at = os.clock()
	Kit.push(ctx, `depthsOver{at}`, 5, function(done)
		-- (Another run's begun while this card waited its turn: that run's own card is up.)
		if lastRun > at or me:GetAttribute("DepthsRun") ~= nil then
			done()
			return
		end
		Cards.overCard(floor, why, best, done)
	end)
end
function Cards.overCard(floor: number, why: string, best: number?, done: () -> ())
	local overlay: any = nil
	local closed = false
	local function close()
		if closed then
			return
		end
		closed = true
		closeOver = nil
		Kit.dismiss(overlay)
		done()
	end
	closeOver = close
	overlay = Kit.overlay(ctx, false, close)
	local w = 400
	local _, face = Kit.card(overlay, w, 250)
	Kit.title(face, if why == "flames" then "OUT OF FLAMES" else "BACK UP TOP", 20, 34)
	-- How deep you got and your best, as big numbers (the seal card's boxes).
	local row = Ui.new("Frame", { Name = "Floors", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 70), Size = UDim2.fromOffset(w - 60, 84), BackgroundTransparency = 1, Parent = face })
	for i, b in { { "CLEARED", math.max(0, floor - 1) }, { "BEST FLOOR", math.max(best or 0, floor - 1) } } do
		local box = Ui.new("Frame", { Name = "Box", Position = UDim2.new((i - 1) * 0.5, if i == 1 then 0 else 6, 0, 0), Size = UDim2.new(0.5, -6, 1, 0), BackgroundColor3 = Ui.WHITE, Parent = row }, {
			Ui.corner(14),
			Ui.gradient(Ui.COLORS.navy[1], Ui.COLORS.navy[2]),
		})
		Ui.text({ Name = "Label", Text = b[1], TextSize = 15, Position = UDim2.fromOffset(0, 8), Size = UDim2.new(1, 0, 0, 18), Stroke = 1.5, Parent = box })
		Ui.text({ Name = "Value", Text = tostring(b[2]), TextSize = 38, Position = UDim2.fromOffset(0, 30), Size = UDim2.new(1, 0, 0, 44), TextColor3 = Color3.fromHex("#ffd23f"), Stroke = 2, Shadow = 3, Parent = box })
	end
	Kit.button(face, "OK", 0, 172, w - 80, 50, "green", close, 22)
end

function Cards.start(c: any)
	ctx = c
end

return Cards
