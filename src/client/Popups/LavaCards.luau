--!strict
-- The Lava Run's cards (shared/Eruption): what it takes and what it pays, with the time to the next
-- wave; and a run's result, then exactly what it won. client/Eruption opens them.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Eruption = require(Shared:WaitForChild("Eruption")) :: any
local Ui = require(script.Parent.Parent.Ui)
local Kit = require(script.Parent.Kit)
local Puzzle = require(script.Parent.StarCircle) :: any

local LavaCards = {}

local INK, GOOD = Color3.fromHex("#14213f"), Color3.fromHex("#2f9e44")
local saved: any = nil
local up: (() -> ())? = nil

function LavaCards.showing(): boolean
	return up ~= nil
end
function LavaCards.close()
	if up then
		up()
	end
end

-- "0:42", "12:05", "3 h 20 min", "2 days 4 h".
function LavaCards.clock(secs: number): string
	local s = math.max(0, math.ceil(secs))
	if s < 3600 then
		return string.format("%d:%02d", s // 60, s % 60)
	elseif s < 86400 then
		return `{s // 3600} h {s % 3600 // 60} min`
	end
	return `{s // 86400} day{if s // 86400 == 1 then "" else "s"} {s % 86400 // 3600} h`
end
-- A time of day where the player is: "Saturday 12:00 PM".
function LavaCards.when(unix: number): string
	local ok, text = pcall(function()
		return DateTime.fromUnixTimestamp(math.floor(unix)):FormatLocalTime("dddd h:mm A", "en-us")
	end)
	return if ok then text else ""
end
function LavaCards.lead(hundredths: number): string
	return string.format("%.1f s", hundredths / 100)
end
local function goalWords(i: number): string
	return if i == 1 then "Escape" else `{Eruption.GOALS[i]} s ahead`
end

-- The first wave with a place for you, how many it has, and how many are left this eruption
-- (shared/Eruption.free). tried: the eruption you last had a go in (client/Eruption).
LavaCards.tried = nil :: number?
function LavaCards.free(unix: number): (number?, number, number)
	local board = game:GetService("ReplicatedStorage"):FindFirstChild("LavaRunBoard")
	local places = board and board:GetAttribute("Places")
	return Eruption.free(if type(places) == "string" then places else "", unix, LavaCards.tried ~= Eruption.next(unix))
end

-- The start's card. now(): the server's clock. go: puts their name down.
function LavaCards.runCard(ctx: any, kept: any, now: () -> number, go: () -> (), after: (() -> ())?)
	local W, H = 640, 452
	local overlay, face = Puzzle.card(ctx, W, H)
	-- (White to light blue in a navy line, as the Town Rank menu.)
	Ui.gradient("#ffffff", "#cfe0f8").Parent = face
	local line = face:FindFirstChildOfClass("UIStroke")
	if line then
		line.Color = INK
	end
	Kit.title(face, Eruption.NAME, 12, 36)
	local chip = Ui.new("Frame", { Name = "When", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 60), Size = UDim2.fromOffset(300, 38), BackgroundColor3 = Color3.fromHex("#d9431a"), Parent = face }, { Ui.round(), Ui.stroke(2.5, INK) })
	local clock = Ui.text({ Name = "Clock", Text = "", TextSize = 23, Size = UDim2.fromScale(1, 1), Parent = chip })
	local medal = (require(script.Parent.IslandRace) :: any).medal
	local RewardPic = require(script.Parent.Parent.RewardPic) :: any
	local cw = 188
	for i = 1, 3 do
		local won = kept.medal >= i
		local c = Ui.new("Frame", { Name = Eruption.MEDALS[i], Position = UDim2.fromOffset(24 + (i - 1) * (cw + 14), 112), Size = UDim2.fromOffset(cw, 216), BackgroundColor3 = if won then Color3.fromHex("#c9f2bd") else Ui.WHITE, Parent = face }, { Ui.corner(16), Ui.stroke(3, INK) })
		medal(c, string.lower(Eruption.MEDALS[i]), 58, UDim2.new(0.5, 0, 0, 52))
		Ui.text({ Name = "Goal", Text = goalWords(i), TextSize = 27, TextColor3 = INK, Stroke = 0, Position = UDim2.fromOffset(0, 84), Size = UDim2.new(1, 0, 0, 34), Parent = c })
		if won then
			Ui.text({ Name = "Won", Text = "WON", TextSize = 32, TextColor3 = GOOD, Stroke = 0, Position = UDim2.fromOffset(0, 144), Size = UDim2.new(1, 0, 0, 40), Parent = c })
		else
			local P = Eruption.PAY[i]
			local function pay(pic: string, emoji: string, n: number, x: number, y: number)
				local text = Ui.commas(n)
				local w = Ui.textWidth(text, 24)
				RewardPic.draw(pic, emoji, c, 30, UDim2.new(0.5, x - w / 2 - 4, 0, y + 17), 5)
				Ui.text({ Name = "Pay", Text = text, TextSize = 24, TextColor3 = INK, Stroke = 0, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.new(0.5, x - w / 2 + 16, 0, y), Size = UDim2.fromOffset(w + 10, 34), Parent = c })
			end
			if i == 3 and not kept.gold then
				-- (And the first Gold's lamp.)
				pay("coin", "💰", P.coins, 0, 120)
				pay("bucks", "💎", P.gems, -42, 166)
				local at = Ui.new("Frame", { Name = "Lamp", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 50, 0, 180), Size = UDim2.fromOffset(66, 66), Parent = c })
				;(require(script.Parent.Parent.HomePics) :: any).item(at, "bottled-ember")
			else
				pay("coin", "💰", P.coins, 0, if P.gems > 0 then 128 else 146)
				if P.gems > 0 then
					pay("bucks", "💎", P.gems, 0, 166)
				end
			end
		end
	end
	Ui.text({ Name = "How", Text = "Beat the lava to the Coast Road!", TextSize = 24, TextColor3 = INK, Stroke = 0, Position = UDim2.fromOffset(30, 340), Size = UDim2.new(1, -60, 0, 32), Parent = face })
	local closed = false
	local function close()
		if not closed then
			closed = true
			up = nil
			Kit.dismiss(overlay)
			if after then
				after()
			end
		end
	end
	up = close
	overlay.Destroying:Connect(close)
	local soon = Eruption.nextWave(now()) - now() < 1500
	local full = soon and LavaCards.free(now()) == nil
	Kit.buttons(face, H - 66, if soon and not full then { { text = "Close", kind = "grey", go = close }, { text = "I'm in!", kind = "green", go = function()
		close()
		go()
	end } } else { { text = "Close", kind = "green", go = close } }, 48)
	local function count()
		local wave = Eruption.nextWave(now())
		local words = `Erupts {LavaCards.when(wave)}`
		if soon then
			local go, left = LavaCards.free(now())
			words = if go then `{left} place{if left == 1 then "" else "s"} left   {LavaCards.clock(go - now())}` else `Full! Next {LavaCards.clock(Eruption.after(now()) - now())}`
		end
		clock.Text = words
		chip.Size = UDim2.fromOffset(Ui.textWidth(words, 23) + 48, 38)
	end
	count()
	task.spawn(function()
		while not closed and face.Parent do
			count()
			task.wait(0.25)
		end
	end)
end
function LavaCards.run(kept: any, now: () -> number, go: () -> ())
	if saved and not up then
		LavaCards.runCard(saved, kept, now, go)
	end
end

-- ---- A run's end ------------------------------------------------------------------------------------------

local RACE = { id = "lava", name = Eruption.NAME, color = "#c0441c" }
local RANK: { [string]: number } = { bronze = 1, silver = 2, gold = 3 }
local RACES: any = {
	MEDAL_COLOR = { bronze = Eruption.HUES[1], silver = Eruption.HUES[2], gold = Eruption.HUES[3] },
	MEDAL_NAME = { bronze = "ESCAPED!", silver = "SILVER", gold = "GOLD" },
	RANK = RANK,
	get = function(): any
		return RACE
	end,
	words = function(_: any, v: number): string
		return `{LavaCards.lead(v)} ahead`
	end,
	goal = function(_: any, m: string): string
		return if m == "bronze" then "Escape" else `{Eruption.GOALS[RANK[m]]} s`
	end,
}
-- (e: server/Eruption's Result.)
function LavaCards.resultOf(e: any): any
	return { id = "lava", races = RACES, medal = ({ "bronze", "silver", "gold" })[e.medal], ms = e.lead, best = e.best, pb = e.beat }
end
function LavaCards.prizeCard(ctx: any, e: any, done: () -> ())
	local Jackpot = require(script.Parent.Jackpot) :: any
	local tiles: { any } = {}
	if e.gems > 0 then
		table.insert(tiles, { pic = "bucks", value = e.gems })
	end
	-- (The first gold ever: the lamp itself, large, and the coins with the gems under it.)
	local hero: any = nil
	if e.first then
		table.insert(tiles, 1, { pic = "coin", value = e.coins })
		hero = {
			name = "Bottled Ember lamp",
			draw = function(box: Frame, _: number, h: number): RBXScriptConnection?
				local at = Ui.new("Frame", { Name = "Lamp", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(h * 1.3, h * 1.3), ZIndex = 5, Parent = box })
				;(require(script.Parent.Parent.HomePics) :: any).item(at, "bottled-ember")
				return nil
			end,
		}
	end
	Jackpot.show(ctx, {
		head = `{Eruption.MEDALS[e.medal]} medal!`,
		banner = Jackpot.BANNER and Jackpot.BANNER.gold,
		coins = if hero or e.coins == 0 then nil else e.coins,
		hero = hero,
		tiles = if #tiles > 0 then tiles else nil,
		button = "Awesome!",
		sound = (require(script.Parent.Parent.Sounds.Sfx) :: any).win,
	}, done)
end
function LavaCards.home(e: any, again: (() -> ())?)
	local ctx = saved
	if not ctx then
		return
	end
	local n = math.floor(os.clock() * 1000)
	local function when(): boolean
		return not Kit.menuOpen(ctx) and not Kit.racing() and Players.LocalPlayer:GetAttribute("FullScreenUi") ~= true
	end
	if e.coins > 0 or e.first then
		Kit.push(ctx, `lavaPrize{n}`, 6, function(done)
			LavaCards.prizeCard(ctx, e, done)
		end, when)
	end
	Kit.push(ctx, `lavaResult{n}`, 6, function(done)
		(require(script.Parent.IslandRace) :: any)._result(ctx, LavaCards.resultOf(e), again, done)
	end, when)
end

function LavaCards.start(ctx: any)
	saved = ctx
end

return LavaCards
