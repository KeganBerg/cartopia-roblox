--!strict
-- The first minute's welcome: the moment a brand new town first appears (tutorial step 0, after
-- the plot picker's own confetti), a gold splash says "Welcome to <town>!" over turning light
-- rays, shows the starter coins every new town already has (store.ts's new town: no new reward,
-- only what's in the save), and on "Let's go!" the coins burst off the button into the HUD's coin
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
local Kit = require(script.Parent.Kit)

local FirstWelcome = {}

FirstWelcome.KEY = "first-welcome"

-- A brand new town: the tutorial's first step, nothing done yet, and the welcome not seen.
function FirstWelcome.due(s: any): boolean
	if s.level == nil or s.visiting or s.tutorial ~= 0 then
		return false
	end
	local stats = s.stats or {}
	if (stats.jobs or 0) > 0 or (stats.races or 0) > 0 then
		return false
	end
	return not Prefs.seen(FirstWelcome.KEY)
end

local function show(ctx: any, done: () -> ())
	local s = store.useGame.getState()
	Prefs.seeTip(FirstWelcome.KEY)
	local overlay: Instance
	local leaving = false
	local W, H = 520, 300
	local card: Frame
	local function close(from: GuiObject?)
		if leaving or overlay.Parent == nil then
			return
		end
		leaving = true
		-- The starter coins burst into the counter (they're already in it: this shows where they went).
		if from and (s.coins or 0) > 0 then
			Fly.from(ctx, from, { coins = s.coins })
			local target = ctx.flyTarget and ctx.flyTarget("coins")
			if target then
				task.delay(0.95, function()
					Juice.sparkles(target, { count = 8 })
				end)
			end
		end
		local at = if from then Juice.centerOf(from) else nil
		Juice.confetti(at, { count = 36, power = 0.9 })
		Sfx.reward()
		overlay:Destroy()
		done()
	end
	overlay = Kit.overlay(ctx, true)
	local shadow, face = Kit.card(overlay, W, H, 20)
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
	local y = 22
	Kit.line(card, "WELCOME TO", y, 18, Kit.SUB, true)
	y += 26
	local title = Kit.title(card, `{name}!`, y, 38)
	title.TextScaled = true
	Ui.new("UITextSizeConstraint", { MaxTextSize = 38, MinTextSize = 20, Parent = title })
	y += 52
	Kit.line(card, "Your town is ready. Build it up, collect cars and race!", y, 17, Color3.fromHex("#37474f"))
	y += 34
	-- The starter coins: a big coin and the amount on a navy chip.
	local coins = s.coins or 0
	if coins > 0 then
		local row = Ui.new("Frame", { Name = "Starter", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, y), Size = UDim2.fromOffset(300, 54), BackgroundTransparency = 1, Parent = card })
		local coin = Icons.picture("coin", row, 52)
		coin.AnchorPoint = Vector2.new(0, 0.5)
		coin.Position = UDim2.new(0, 14, 0.5, 0)
		Ui.text({ Text = `{Ui.commas(coins)} starter coins`, TextSize = 26, TextColor3 = Color3.fromHex("#e65100"), TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(74, 0), Size = UDim2.new(1, -74, 1, 0), Stroke = 0, Parent = row })
		task.delay(0.35, function()
			if row.Parent then
				Juice.sparkles(coin, { count = 6 })
			end
		end)
	end
	y += 70
	local button: Frame
	button = Kit.button(card, "Let's go!", 0, y, 220, 48, "green", function()
		close(button)
	end, 22)
	;(button :: any):SetAttribute("Tut", "welcome-go")
end

-- (The emulator's pictures open it straight away.)
FirstWelcome.show = show

function FirstWelcome.start(ctx: any)
	local function look()
		if not FirstWelcome.due(store.useGame.getState()) then
			return
		end
		Kit.push(ctx, "firstWelcome", 0, function(done)
			if not FirstWelcome.due(store.useGame.getState()) then
				done()
				return
			end
			show(ctx, done)
		end, function()
			-- Once the plot is picked and the town is in, never over a menu or edit mode.
			return Players.LocalPlayer:GetAttribute("NeedsPlot") ~= true and not Kit.menuOpen(ctx) and not Placement.active()
		end)
	end
	Remote.changed:Connect(look)
	look()
end

return FirstWelcome
