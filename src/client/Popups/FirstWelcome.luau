--!strict
-- The first minute's welcome: the moment a brand new town first appears (tutorial step 0, after
-- the plot picker's own confetti), a gold splash says "Welcome to <town>!" over turning light
-- rays, shows the starter coins every new town already has (store.ts's starterTown: no new reward,
-- only what's in the save; the fixed starter amount, never the player's whole balance) as a gold prize tile that counts the coins up, and on "Collect!" the coins burst off the button into the HUD's coin
-- counter and paper flies. Then the tutorial's first card. Shown once per account (client/Prefs).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Game = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game")
local store = require(Game.store) :: any
local Client = script.Parent.Parent
local Ui = require(Client.Ui)
local Icons = require(Client.Icons)
local Remote = require(Client.Remote)
local Placement = require(Client.Placement)
local Prefs = require(Client.Prefs)
local Juice = require(Client.Juice)
local Fly = require(Client.Fly)
local Sfx = require(Client.Sounds.Sfx)
local Motion = require(Client.Motion)
local UIMotion = require(Client.UIMotion)
local Kit = require(script.Parent.Kit)
local Picking = require(Client.Picking)

local FirstWelcome = {}

FirstWelcome.KEY = "first-welcome"

-- A brand new town: the tutorial's first step, nothing done yet, and the welcome not seen.
-- Only once the real town and the saved settings are both in: before the first snapshot the store
-- holds a blank new game (tutorial 0, no stats), and before UiPrefs arrives no tip reads as seen,
-- so deciding earlier showed the welcome on every join.
function FirstWelcome.due(s: any): boolean
	if Remote.last == nil or not Prefs.loaded then
		return false
	end
	if s.level == nil or s.visiting or s.tutorial ~= 0 then
		return false
	end
	local stats = s.stats or {}
	if (stats.jobs or 0) > 0 or (stats.races or 0) > 0 then
		return false
	end
	return not Prefs.seen(FirstWelcome.KEY)
end

-- The coin counter held without the starter gift until COLLECT: from the moment a brand new town
-- shows, not just once the card is up (the counter read 2,500 under the first tutorial step,
-- then dropped to 0 for the card, Studio check 2026-12-25). Once only; released by the card.
local giftHeld = false
local shownOnce = false -- the card has opened (it releases the counter itself)
function FirstWelcome.holdGift(s: any)
	if giftHeld then
		return
	end
	local coins = (store.starterTown() :: any).coins or 0
	if coins > 0 then
		giftHeld = true
		Juice.holdMoneyLess(s, "coins", coins)
	end
end
local function letGo()
	if giftHeld then
		Juice.releaseMoney()
	end
end

local function show(ctx: any, done: () -> ())
	local s = store.useGame.getState()
	Prefs.seeTip(FirstWelcome.KEY)
	local overlay: Instance
	local leaving = false
	local W, H = 540, 452
	local card: Frame
	-- The starter gift is the new town's starting coins (store.starterTown, 2,500), not the
	-- balance: a town that already had coins added (an admin "set", a Studio test) showed millions.
	local coins = (store.starterTown() :: any).coins or 0
	local function close(from: GuiObject?)
		if leaving or overlay.Parent == nil then
			return
		end
		leaving = true
		-- The starter coins burst into the counter, which counts them in as they land (it was held
		-- without them while the card was up).
		if from and coins > 0 then
			Fly.from(ctx, from, { coins = coins })
			local target = ctx.flyTarget and ctx.flyTarget("coins")
			if target then
				task.delay(0.95, function()
					Juice.releaseMoney()
					Juice.sparkles(target, { count = 10 })
					UIMotion.bump(target)
					Sfx.coins(coins)
				end)
			else
				Juice.releaseMoney()
			end
		else
			Juice.releaseMoney()
		end
		local at = if from then Juice.centerOf(from) else nil
		Juice.confetti(at, { count = 44, power = 1 })
		Sfx.reward()
		Kit.dismiss(overlay)
		done()
	end
	overlay = Kit.overlay(ctx, true)
	if coins > 0 then
		FirstWelcome.holdGift(s)
		-- (However the card goes, the counter never stays held.)
		overlay.Destroying:Connect(function()
			task.delay(1.2, Juice.releaseMoney)
		end)
	end
	local shadow, face = Kit.card(overlay, W, H, 10)
	card = face :: any
	local _ = shadow
	-- The splash's sound and the first paper as the card lands.
	task.delay(0.2, function()
		if overlay.Parent ~= nil then
			Sfx.levelUp()
			Juice.celebrate(1)
		end
	end)
	local name = if s.townName and s.townName ~= "" and s.townName ~= "My Town" then s.townName else "Cartopia"
	local y = 20
	Kit.line(card, "WELCOME TO", y, 18, Kit.SUB, true)
	y += 26
	-- A long town name gets a smaller size that fits (not TextScaled: that resizes the shadow copy
	-- but not the letters over it, and the two drift apart).
	local text = `{name}!`
	local size = math.clamp(math.floor(38 * (W - 48) / math.max(1, Ui.textWidth(text, 38))), 22, 38)
	Kit.title(card, text, y + math.floor((38 - size) / 2), size)
	y += 50
	Kit.line(card, "Your town is ready! Build, collect cars and race.", y, 17, Color3.fromHex("#37474f"))
	y += 76

	-- ── The prize: a glowing gold tile on a turning sunburst, the coins counting up ────────────
	local PW, PH = 340, 150
	local BROWN = Color3.fromHex("#6d3b00")
	-- A deep blue stage behind it (a CanvasGroup, so the turning rays stay inside its corners).
	local stage = Ui.new("CanvasGroup", { Name = "Stage", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, y - 36), Size = UDim2.fromOffset(W - 44, PH + 58), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, ZIndex = 2, Parent = card }, {
		Ui.corner(20),
		Ui.gradient("#3b5fa0", "#1c2e52"),
	})
	-- A warm glow in the middle of the stage.
	Ui.new("Frame", { Name = "Halo", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, -2), Size = UDim2.fromOffset(PW + 60, PH + 60), BackgroundColor3 = Color3.fromHex("#ffca28"), BackgroundTransparency = 0.55, BorderSizePixel = 0, ZIndex = 2, Parent = stage }, {
		Ui.round(),
		Ui.new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) }) }),
	})
	local burst = Ui.new("Frame", { Name = "Burst", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(10, 10), BackgroundTransparency = 1, ZIndex = 2, Parent = stage })
	for i = 0, 11 do
		Ui.new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(640, 46),
			Rotation = i * 15,
			BackgroundColor3 = Color3.fromHex("#ffe082"),
			BorderSizePixel = 0,
			ZIndex = 2,
			Parent = burst,
		}, {
			Ui.new("UIGradient", {
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1),
					NumberSequenceKeypoint.new(0.22, 0.55),
					NumberSequenceKeypoint.new(0.5, 0.2),
					NumberSequenceKeypoint.new(0.78, 0.55),
					NumberSequenceKeypoint.new(1, 1),
				}),
			}),
		})
	end
	local tile, tileFace = Ui.shadowed({ Name = "Prize", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, y), Size = UDim2.fromOffset(PW, PH), ZIndex = 3, Parent = card }, { radius = 22, stroke = 3.5, drop = 6, colors = "gold" })
	local _t = tile
	local tf = tileFace :: GuiObject
	-- A shine across its top half, and a gold ring breathing round it.
	Ui.new("Frame", { Name = "Gloss", Position = UDim2.fromOffset(8, 6), Size = UDim2.new(1, -16, 0.34, 0), BackgroundColor3 = Ui.WHITE, BackgroundTransparency = 0.72, BorderSizePixel = 0, ZIndex = 4, Parent = tf }, {
		Ui.corner(18),
		Ui.new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0.1, 1) }),
	})
	local glow = Fly.glow(tf, 22, Color3.fromHex("#fff59d"))
	glow.ZIndex = 4
	-- The coin and the amount side by side, centred in the tile below the ribbon. No "COINS"
	-- label: the coin says it. The number's box is sized for the final total, so nothing shifts
	-- as it counts up.
	local finalText = Ui.commas(coins)
	-- Coin + number are one group, centred in the tile. The group is laid out from the number's
	-- real drawn width (TextBounds of the final total in the real font, plus its outline), not
	-- TextService's old-enum estimate, which reads Luckiest Guy narrower than it draws: the coin
	-- ended up hard against the left edge and the number leaning right. If the pair is too wide
	-- for the tile, the number and coin shrink together. Re-laid out when the font loads.
	local STROKE = 3.5
	local NUM0, COIN0, GAP0 = 64, 84, 12
	local NUM, COIN, GAP = NUM0, COIN0, GAP0
	local room = PW - 48
	local top, bottom = 20, PH - 8 -- clear of the ribbon, and of the tile's bottom lip
	local mid = math.floor((top + bottom) / 2)
	local gx = 0
	local numW = Ui.textWidth(finalText, NUM) + STROKE * 2
	local coinHolder = Ui.new("Frame", { Name = "CoinHolder", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromOffset(0, mid), Size = UDim2.fromOffset(COIN, COIN), BackgroundTransparency = 1, ZIndex = 5, Parent = tf })
	local coin = Icons.picture("coin", coinHolder, COIN)
	coin.ZIndex = 5
	-- (The outlined number's shadow hangs 5 below: lift it by half that so the pair looks centred.)
	local amount = Ui.text({ Name = "Amount", Text = if Juice.reduced() then finalText else "0", TextSize = NUM, TextXAlignment = Enum.TextXAlignment.Left, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromOffset(0, mid + 2), Size = UDim2.fromOffset(numW, NUM + 6), Stroke = STROKE, StrokeColor = BROWN, Shadow = 5, ShadowColor = BROWN, ZIndex = 6, Parent = tf })
	-- An invisible copy of the final total, to read its real width (the shown one counts up).
	local measure = Ui.text({ Name = "Measure", Text = finalText, TextSize = NUM0, TextTransparency = 1, Size = UDim2.fromOffset(10000, NUM0 + 6), Position = UDim2.fromOffset(0, 0), ZIndex = 1, Parent = tf })
	local function layout()
		-- (pcall: the preview emulator has no TextBounds.)
		-- TextBounds is in screen pixels, so it shrinks with the screen's UIScale (a laptop's HUD
		-- runs below 1): read as UI units it made the number ~30% narrower than it draws, and the
		-- pair sat ~25 units right of centre (Kegan's Mac, 2026-12-26). It's turned back into UI
		-- units by how much the label's own known height was scaled.
		local ok, bounds = pcall(function()
			return measure.TextBounds
		end)
		local drawnH = if ok then measure.AbsoluteSize.Y else 0
		local scale = if drawnH > 0 then drawnH / (NUM0 + 6) else 1
		local w0 = if ok and bounds then bounds.X / scale else 0
		if w0 <= 0 then
			w0 = Ui.textWidth(finalText, NUM0)
		end
		local full = COIN0 + GAP0 + w0 + STROKE * 2
		local k = math.min(1, room / full)
		NUM, COIN, GAP = math.floor(NUM0 * k), math.floor(COIN0 * k), math.floor(GAP0 * k)
		numW = math.ceil(w0 * k + STROKE * 2)
		gx = math.floor((PW - (COIN + GAP + numW)) / 2)
		coinHolder.Size = UDim2.fromOffset(COIN, COIN)
		coin.Size = UDim2.fromOffset(COIN, COIN)
		amount.TextSize = NUM
		local face = amount:FindFirstChild("Face") :: TextLabel?
		if face then
			face.TextSize = NUM -- (Roblox copies it too; the preview emulator fires no change signals)
		end
		amount.Size = UDim2.fromOffset(numW, NUM + 6)
		amount.Position = UDim2.fromOffset(gx + COIN + GAP + STROKE, mid + 2)
		coinHolder.Position = UDim2.fromOffset(gx, mid)
	end
	layout()
	measure:GetPropertyChangedSignal("TextBounds"):Connect(layout)
	measure:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	-- The red ribbon over its top edge.
	local ribbon, ribbonFace = Ui.shadowed({ Name = "Ribbon", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, y), Size = UDim2.fromOffset(200, 36), ZIndex = 8, Parent = card }, { radius = 18, stroke = 3, drop = 3, colors = "red" })
	local _r = ribbon
	-- The gift and the words as one centred row with a real gap: in one label the emoji's glyph
	-- ran into the S (a Luckiest Guy space is under 4 units).
	local ribbonRow = Ui.new("Frame", { Name = "Row", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 9, Parent = ribbonFace }, {
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 7) }),
	})
	Ui.text({ Name = "Gift", Text = "🎁", TextSize = 19, Size = UDim2.fromOffset(22, 36), LayoutOrder = 1, ZIndex = 9, Parent = ribbonRow })
	Ui.text({ Name = "Words", Text = "STARTER GIFT", TextSize = 19, Size = UDim2.fromOffset(0, 36), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = 2, Stroke = 2, StrokeColor = Color3.fromHex("#7f0000"), ZIndex = 9, Parent = ribbonRow })
	-- Turning rays, the bobbing coin, and the count-up with coin ticks, then a burst on the total.
	local counted = Juice.reduced()
	local lastTick = -1
	Motion.loop(tf, function(t: number)
		burst.Rotation = t * 18
		coinHolder.Position = UDim2.fromOffset(gx, mid + math.round(math.sin(t * 3) * 3))
		if counted then
			return
		end
		local k = math.clamp((t - 0.45) / 1.1, 0, 1)
		local eased = 1 - (1 - k) ^ 3
		Ui.setText(amount, Ui.commas(math.floor(coins * eased + 0.5)))
		local tick = math.floor(k * 10)
		if k > 0 and tick ~= lastTick and k < 1 then
			lastTick = tick
			Sfx.coin()
		end
		if k >= 1 then
			counted = true
			UIMotion.bump(amount)
			Sfx.reward()
			Juice.sparkles(tf, { count = 12, spread = 1.05 })
			local c = Juice.centerOf(coinHolder)
			if c then
				Juice.coins(c, "coins", 12)
			end
		end
	end)
	y += PH + 46
	local button: Frame
	button = Kit.button(card, "Collect!", 0, y, 250, 54, "green", function()
		close(button)
	end, 26)
	;(button :: any):SetAttribute("Tut", "welcome-go")
end

-- (The emulator's pictures open it straight away.)
FirstWelcome.show = show

function FirstWelcome.start(ctx: any)
	local function look()
		local s = store.useGame.getState()
		-- A brand new town whose welcome may still come (settings not in yet, or not seen).
		local stats = s.stats or {}
		local fresh = s.level ~= nil and not s.visiting and s.tutorial == 0 and (stats.jobs or 0) == 0 and (stats.races or 0) == 0
		if fresh and Remote.last ~= nil and (not Prefs.loaded or not Prefs.seen(FirstWelcome.KEY)) then
			FirstWelcome.holdGift(s)
		elseif giftHeld and (not fresh or (Prefs.loaded and Prefs.seen(FirstWelcome.KEY))) and not shownOnce then
			-- (Not a first welcome after all.)
			giftHeld = false
			Juice.releaseMoney()
		end
		if not FirstWelcome.due(s) then
			return
		end
		Kit.push(ctx, "firstWelcome", 0, function(done)
			if not FirstWelcome.due(store.useGame.getState()) then
				letGo()
				done()
				return
			end
			shownOnce = true
			show(ctx, done)
		end, function()
			-- Once the plot is picked and the town is in, never over a menu or edit mode.
			return not Picking.active() and not Kit.menuOpen(ctx) and not Placement.active()
		end)
	end
	Remote.changed:Connect(look)
	Prefs.changed:Connect(look)
	look()
end

return FirstWelcome
