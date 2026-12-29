--!strict
-- Opens Daily Rewards (client/Panels/Login) by itself on the first login of the day, when today's
-- reward hasn't been claimed, the tutorial is over and nothing else is open. It goes before the
-- Daily Spin (Popups/DailySpin), which opens once this menu closes.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Game = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game")
local store = require(Game.store) :: any
local Client = script.Parent.Parent
local Remote = require(Client.Remote)
local Placement = require(Client.Placement)
local Login = require(Client.Panels.Login) :: any
local DailySpin = require(script.Parent.DailySpin) :: any
local Picking = require(script.Parent.Parent.Picking)
local Kit = require(script.Parent.Kit)

local LoginRewards = {}

-- How long to wait for the streak to load before giving up on opening it (the spin goes ahead).
local LOAD_WAIT = 15
-- How long after the tutorial to keep waiting for a clear screen to open them on.
local AFTER_TUTORIAL = 120

local me = Players.LocalPlayer
local started = os.clock()
-- Opened by itself once this visit (never again after that).
local shown = false

local function busy(ctx: any): boolean
	if Picking.active() then
		return true
	end
	if ctx.gui:FindFirstChild("Panel") or Placement.active() then
		return true
	end
	-- (A level-up or goal card up: Daily Rewards waits its turn instead of landing on it.)
	if Kit.showing() ~= nil then
		return true
	end
	local race = me:FindFirstChild("PlayerGui") and (me :: any).PlayerGui:FindFirstChild("Race")
	return race ~= nil and race:FindFirstChild("RaceScreen") ~= nil
end

local function ready(): boolean
	local s = store.useGame.getState()
	return s.level ~= nil and (s.tutorial or 99) >= 99
end

-- The spin waits while today's reward is due (and not yet shown this visit), or while the streak
-- is still loading (for a little while).
DailySpin.waitForLogin = function(): boolean
	if shown then
		return false
	end
	if me:GetAttribute("Login") == nil then
		return os.clock() - started < LOAD_WAIT
	end
	return Login.due()
end

local function tryNow(ctx: any)
	if true then
		return
	end
	-- (Once a day, not on every rejoin: DailySpin.autoAllowed.)
	if shown or not ready() or busy(ctx) or not DailySpin.autoAllowed() then
		return
	end
	if me:GetAttribute("Login") == nil then
		if os.clock() - started >= LOAD_WAIT then
			DailySpin.tryOpen(ctx)
		end
		return
	end
	if Login.due() then
		shown = true
		DailySpin.markAuto()
		ctx.open("login", "auto")
	else
		DailySpin.tryOpen(ctx)
	end
end

-- (Never over a drive, a race or a chase: it waits until they've stopped, DailySpin.whenFree.)
local function try(ctx: any)
	DailySpin.whenFree("login", function()
		tryNow(ctx)
	end)
end

function LoginRewards.start(ctx: any)
	Login.after = function()
		task.delay(0.6, function()
			DailySpin.tryOpen(ctx)
		end)
	end
	if not Remote.last then
		Remote.changed:Wait()
	end
	task.wait(0.6)
	try(ctx)
	-- The streak arriving after the town.
	me:GetAttributeChangedSignal("Login"):Connect(function()
		task.delay(0.5, function()
			try(ctx)
		end)
	end)
	-- A plot picked: their town is up.
	Picking.changed(function()
		if not Picking.active() then
			task.delay(1.4, function()
				try(ctx)
			end)
		end
	end)
	-- The tutorial ending.
	local was = store.useGame.getState().tutorial or 99
	Remote.changed:Connect(function()
		local now = store.useGame.getState().tutorial or 99
		local ended = was < 99 and now >= 99
		was = now
		if ended then
			-- The tutorial ends on Edit's Done or under its own last cards (a level-up, the goal
			-- splash), so the first look a second later often found the screen busy and Daily
			-- Rewards and the spin never came (laptop new-player run, 2026-12-21). Keep looking for
			-- a clear screen for a while.
			task.spawn(function()
				task.wait(1.1)
				local deadline = os.clock() + AFTER_TUTORIAL
				while not shown and os.clock() < deadline do
					if ready() and not busy(ctx) then
						try(ctx)
						if ctx.gui:FindFirstChild("Panel") then
							return
						end
					end
					task.wait(1)
				end
			end)
		end
	end)
	-- The streak never loaded: let the spin go ahead.
	task.delay(LOAD_WAIT + 0.5, function()
		try(ctx)
	end)
end

return LoginRewards
