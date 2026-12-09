--!strict
-- Opens the Daily Spin when the game starts and today's spin hasn't been taken, as the web game
-- does a moment after launch (App.tsx, openDaily in ui/FlashWarning.tsx): only when nothing else
-- is open, so it never lands on top of a menu or a race.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Game = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game")
local store = require(Game.store) :: any
local Client = script.Parent.Parent
local Remote = require(Client.Remote)
local Placement = require(Client.Placement)

local DailySpin = {}

local function busy(ctx: any): boolean
	-- Still picking a plot (Popups/Claim): it opens once their town is built instead.
	if Players.LocalPlayer:GetAttribute("NeedsPlot") == true then
		return true
	end
	if ctx.gui:FindFirstChild("Panel") or Placement.active() then
		return true
	end
	local race = Players.LocalPlayer:FindFirstChild("PlayerGui") and (Players.LocalPlayer :: any).PlayerGui:FindFirstChild("Race")
	return race ~= nil and race:FindFirstChild("RaceScreen") ~= nil
end

-- Today's spin still to take, nothing in the way, and the tutorial over (a new player's first
-- spin is the tutorial's reward: it opens once the tutorial is done or skipped, App.tsx).
local function due(ctx: any): boolean
	local s = store.useGame.getState()
	-- Daily Rewards go first (Popups/LoginRewards opens the spin once that menu closes).
	if DailySpin.waitForLogin and DailySpin.waitForLogin() then
		return false
	end
	return s.level ~= nil and s.lastDaily ~= store.today() and (s.tutorial or 99) >= 99 and not busy(ctx)
end

-- Set by Popups/LoginRewards: true while today's Daily Reward is (or may be) about to open.
DailySpin.waitForLogin = nil :: (() -> boolean)?

-- Opens the spin if it's due now (after the Daily Rewards menu closes).
function DailySpin.tryOpen(ctx: any)
	if due(ctx) then
		ctx.open("daily")
	end
end

function DailySpin.start(ctx: any)
	if not Remote.last then
		Remote.changed:Wait()
	end
	task.wait(0.8)
	if due(ctx) then
		ctx.open("daily")
	end
	-- A plot picked: their town is up, so the spin they were due opens a moment later.
	Players.LocalPlayer:GetAttributeChangedSignal("NeedsPlot"):Connect(function()
		if Players.LocalPlayer:GetAttribute("NeedsPlot") ~= true then
			task.delay(1.5, function()
				if due(ctx) then
					ctx.open("daily")
				end
			end)
		end
	end)
	-- The tutorial ending (Let's go! or Skip): the first spin opens a moment later.
	local was = store.useGame.getState().tutorial or 99
	Remote.changed:Connect(function()
		local now = store.useGame.getState().tutorial or 99
		local ended = was < 99 and now >= 99
		was = now
		if ended then
			task.delay(1.2, function()
				if due(ctx) then
					ctx.open("daily")
				end
			end)
		end
	end)
end

return DailySpin
