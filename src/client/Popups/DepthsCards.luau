--!strict
-- The Endless Depths' cards (client/Depths plays the floors; server/Depths keeps the runs):
--   - the seal's card in the Hell Gate's vault: best floor, this week's best, what a floor pays,
--     DESCEND (and START AT FLOOR n once a camp's been reached);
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

local W, H = 520, 350
local PRIZE_H = 118 -- the next prize's box

-- What a milestone holds, each as its own picture with its name or amount under it: the car, the
-- aura, the title as it's worn, the trophy, the coins, the gems.
local function prizeRow(parent: Instance, m: any, w: number)
	local list = {}
	for _, k in { "car", "aura", "title", "trophy", "coins", "gems" } do
		if m[k] then
			table.insert(list, k)
		end
	end
	local data = require(Shared:WaitForChild("Game"):WaitForChild("data")) :: any
	local units = 0
	for _, k in list do
		units += if k == "car" or k == "title" then 1.4 else 1
	end
	local unit = math.min(110, w / units)
	local x = (w - unit * units) / 2
	for _, k in list do
		local cw = unit * (if k == "car" or k == "title" then 1.4 else 1)
		local cell = Ui.new("Frame", { Name = `Prize_{k}`, Position = UDim2.fromOffset(x, 32), Size = UDim2.fromOffset(cw, 80), BackgroundTransparency = 1, Parent = parent })
		x += cw
		local mid = UDim2.new(0.5, 0, 0, 27)
		local label = ""
		if k == "car" then
			local def = data.carDef(m.car)
			label = if def then def.name else "New car"
			local ok, vp = pcall(function()
				local Thumb = (require :: any)(script.Parent.Parent.Thumb)
				return Thumb.car(m.car, UDim2.fromOffset(cw - 6, 56), { color = (def.colors or { "#1a1a1a" })[1] }, nil, nil, nil, nil, nil, nil, function(model: Model)
					local v = model:FindFirstAncestorOfClass("ViewportFrame")
					if v then
						Thumb.pose(v, model, { yaw = 30, pitch = 14, aspect = (cw - 6) / 56, fill = 0.98, middle = true })
					end
				end)
			end)
			if ok and vp then
				vp.AnchorPoint = Vector2.new(0.5, 0.5)
				vp.Position = mid
				vp.Parent = cell
			end
		elseif k == "aura" then
			local t = RollOdds.tierOf(m.aura, "auras")
			label = `x{if t then t.luck else 1} luck`
			local SecretPrize = require(script.Parent.SecretPrize) :: any
			local o, conn = SecretPrize.orb(cell, m.aura, 40, mid)
			o.Destroying:Connect(function()
				conn:Disconnect()
			end)
		elseif k == "title" then
			label = "Title"
			local words = string.upper(m.title)
			local two = Ui.textWidth(words, 15) > cw - 24
			local pill = Ui.new("Frame", { Name = "TitlePill", AnchorPoint = Vector2.new(0.5, 0.5), Position = mid, Size = UDim2.fromOffset(if two then cw - 8 else Ui.textWidth(words, 15) + 26, if two then 44 else 32), BackgroundColor3 = Color3.fromHex("#0b3954"), Parent = cell }, {
				Ui.round(),
				Ui.stroke(2.5, Kit.GOLD),
			})
			Ui.text({ Text = words, TextSize = if two then 13 else 15, TextWrapped = two, TextColor3 = Color3.fromHex("#9be7ff"), Position = UDim2.fromOffset(6, 0), Size = UDim2.new(1, -12, 1, 0), Parent = pill })
		elseif k == "trophy" then
			label = "Trophy"
			local TrophyPic = require(script.Parent.Parent.TrophyPic) :: any
			TrophyPic.draw(cell, m.trophy, 4, 52, mid, { tile = true, z = 4 })
		else
			label = fmt(m[k])
			local Icons = require(script.Parent.Parent.Icons) :: any
			local icon = Icons.picture(if k == "coins" then "coin" else "bucks", cell, 42)
			icon.AnchorPoint = Vector2.new(0.5, 0.5)
			icon.Position = mid
		end
		Ui.text({ Name = "Label", Text = label, TextSize = 16, Position = UDim2.fromOffset(0, 57), Size = UDim2.new(1, 0, 0, 20), Stroke = 1.5, Parent = cell })
	end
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
	local camp = info.camp or 0
	local nextUp = Depths.nextMilestone(info.best or 0)
	local extra = if nextUp then PRIZE_H + 10 else 0
	local h = H + extra + (if camp > 0 then 56 else 0)
	local _, face = Kit.card(overlay, W, h)
	Kit.title(face, "THE ENDLESS DEPTHS", 18, 34)
	-- Your bests, as big numbers.
	local row = Ui.new("Frame", { Name = "Bests", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 68), Size = UDim2.fromOffset(W - 60, 84), BackgroundTransparency = 1, Parent = face })
	for i, b in { { "BEST FLOOR", info.best or 0 }, { "THIS WEEK", info.weekBest or 0 } } do
		local box = Ui.new("Frame", { Name = "Best", Position = UDim2.new((i - 1) * 0.5, if i == 1 then 0 else 6, 0, 0), Size = UDim2.new(0.5, -6, 1, 0), BackgroundColor3 = Ui.WHITE, Parent = row }, {
			Ui.corner(14),
			Ui.gradient(Ui.COLORS.navy[1], Ui.COLORS.navy[2]),
		})
		Ui.text({ Name = "Label", Text = b[1], TextSize = 15, Position = UDim2.fromOffset(0, 8), Size = UDim2.new(1, 0, 0, 18), Stroke = 1.5, Parent = box })
		Ui.text({ Name = "Value", Text = tostring(b[2]), TextSize = 38, Position = UDim2.fromOffset(0, 30), Size = UDim2.new(1, 0, 0, 44), TextColor3 = Color3.fromHex("#ffd23f"), Stroke = 2, Shadow = 3, Parent = box })
	end
	-- The next one-time prize, exactly what's in it.
	if nextUp then
		local box = Ui.new("Frame", { Name = "NextPrize", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 162), Size = UDim2.fromOffset(W - 60, PRIZE_H), BackgroundColor3 = Ui.WHITE, Parent = face }, {
			Ui.corner(14),
			Ui.gradient(Ui.COLORS.navy[1], Ui.COLORS.navy[2]),
		})
		Ui.text({ Name = "Head", Text = `CLEAR FLOOR {nextUp.floor} TO WIN`, TextSize = 18, Position = UDim2.fromOffset(0, 8), Size = UDim2.new(1, 0, 0, 22), TextColor3 = Color3.fromHex("#ffd23f"), Stroke = 1.5, Parent = box })
		prizeRow(box, nextUp, W - 72)
	end
	-- What you win and the rules, in chips.
	local first = Depths.floorPay(1, info.runs or 0)
	Kit.chips(face, 166 + extra, { { text = `{fmt(first)}+ a floor`, coin = true }, { text = "Chests and urns" } }, 16)
	Kit.chips(face, 200 + extra, { { text = "🔥🔥🔥 3 flames" }, { text = "Camp every 5 floors" } }, 16)
	Kit.chips(face, 234 + extra, { { text = "👥 Friends on the seal come too" } }, 16)
	local y = 276 + extra
	if camp > 0 then
		Kit.button(face, `START AT FLOOR {camp + 1}`, 0, y, W - 80, 46, "garage", function()
			close()
			go(true)
		end, 20)
		y += 56
	end
	Kit.button(face, if camp > 0 then "DESCEND FROM FLOOR 1" else "DESCEND", 0, y, W - 80, 50, "green", function()
		close()
		go(false)
	end, 22)
	Ui.closeButton({ Name = "Close", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 12), Size = UDim2.fromOffset(36, 36), ZIndex = 5, Parent = face }, close)
end

-- ---------------------------------------------------------------------------------------------
-- The run card (top centre).

local card: Frame? = nil
local parts: { [string]: any } = {}
local CW, CH = 330, 96
local leaveArmed = 0
local lastRun = 0 -- when the last run's card came up

function Cards.run(floor: number, flames: number, world: string, onLeave: () -> ())
	if not ctx then
		return
	end
	local root = ctx.gui
	if not card or not card.Parent then
		lastRun = os.clock()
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
		heroName = ({ "1ST PLACE", "2ND PLACE", "3RD PLACE" })[place] or "",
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
	-- Monday's prizes: the title, then the gems by place.
	Ui.text({ Name = "Prizes", Text = `Every Monday the top 3 win the {Depths.WEEK_TITLE} title and`, TextSize = 21, Body = true, TextColor3 = bone, Position = UDim2.fromOffset(20, 374), Size = UDim2.new(1, -40, 0, 28), Parent = root })
	local Icons = require(script.Parent.Parent.Icons) :: any
	for k, gems in Depths.WEEK_GEMS do
		local cell = Ui.new("Frame", { Name = `Gems{k}`, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, (k - 2) * 170, 0, 406), Size = UDim2.fromOffset(150, 42), BackgroundTransparency = 1, Parent = root })
		local icon = Icons.picture("bucks", cell, 34)
		icon.AnchorPoint = Vector2.new(0, 0.5)
		icon.Position = UDim2.new(0, 14, 0.5, 0)
		Ui.text({ Name = "Amount", Text = fmt(gems), TextSize = 30, TextColor3 = Ui.WHITE, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(56, 0), Size = UDim2.new(1, -56, 1, 0), Parent = cell })
	end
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
	local function close()
		Kit.dismiss(overlay)
		done()
	end
	overlay = Kit.overlay(ctx, false, close)
	local w = 400
	local _, face = Kit.card(overlay, w, 290)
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
	Kit.chips(face, 168, { { text = "🎒 You keep everything you found" } }, 17)
	Kit.button(face, "OK", 0, 214, w - 80, 50, "green", close, 22)
end

function Cards.start(c: any)
	ctx = c
end

return Cards
