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

local W, H = 440, 350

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
	local h = if camp > 0 then H + 56 else H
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
	-- What you win and the rules, in chips.
	local first = Depths.floorPay(1, info.runs or 0)
	Kit.chips(face, 166, { { text = `{fmt(first)}+ a floor`, coin = true }, { text = "Chests and urns" } }, 16)
	Kit.chips(face, 200, { { text = "🔥🔥🔥 3 flames" }, { text = "Camp every 5 floors" } }, 16)
	Kit.chips(face, 234, { { text = "👥 Friends on the seal come too" } }, 16)
	local y = 276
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
