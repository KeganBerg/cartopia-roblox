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
local Prefs = require(Client.Prefs)
local Picking = require(Client.Picking)
local RaceLock = require(Client.RaceLock)
local Kit = require(script.Parent.Kit)

local DailySpin = {}

-- How long to wait for the saved settings before deciding (they say whether today's pop-ups
-- already showed); past it they pop up as before.
local PREFS_WAIT = 8
local startedAt = os.clock()
-- How long the spin keeps waiting for the cards in front of it to be closed.
local CARDS_WAIT = 120
-- Whether this visit may pop up Daily Rewards and the Daily Spin by themselves (nil: not decided
-- yet). Kegan, 2026-12-18: they opened on every rejoin; now once a day. Decided once per visit, so
-- Daily Rewards then the spin (one after the other) both still open on the day's first visit.
local autoOk: boolean? = nil

-- May the day's pop-ups open by themselves this visit? False while the saved settings are still
-- on their way (for up to PREFS_WAIT seconds).
function DailySpin.autoAllowed(): boolean
	if autoOk == nil then
		if not Prefs.loaded and os.clock() - startedAt < PREFS_WAIT then
			return false
		end
		autoOk = Prefs.get().autoDay ~= store.today()
	end
	return autoOk == true
end

-- A pop-up opened by itself: remember the day with the player's settings (kept on the server).
function DailySpin.markAuto()
	local today = store.today()
	if Prefs.get().autoDay ~= today then
		Prefs.set({ autoDay = today })
	end
end

-- Mid-drive, or in something the player can't look away from: a race, a chase, a job, a heist, the
-- derby, a mine ride. Daily Rewards and the spin never open themselves over that (one came up during
-- a drive through the city, 2026-12-28).
local STOPPED = 3 -- studs a second: a car this slow has stopped
local RUNNING = 40 -- faster than anyone goes on foot (skis, a cart, a fall)
local HANDS_FULL = { "InDerby", "TaxiJob", "JobKind", "Heist", "HeistStars", "Wanted", "MineRide" }
function DailySpin.occupied(): boolean
	local me = Players.LocalPlayer :: Player
	if RaceLock.active() or me:GetAttribute("Racing") == true then
		return true
	end
	for _, name in HANDS_FULL do
		if me:GetAttribute(name) ~= nil then
			return true
		end
	end
	local root = me.Character and me.Character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		local v = root.AssemblyLinearVelocity
		return Vector3.new(v.X, 0, v.Z).Magnitude > (if me:GetAttribute("Driving") == true then STOPPED else RUNNING)
	end
	return false
end

-- Runs `fn` now, or once the player has been free (DailySpin.occupied) for a moment: a car has to
-- have really stopped, not just slowed for a corner. One wait per key at a time.
local FREE_FOR = 2
local waitingFree: { [string]: boolean } = {}
function DailySpin.whenFree(key: string, fn: () -> ())
	if waitingFree[key] then
		return
	end
	if not DailySpin.occupied() and (Players.LocalPlayer :: Player):GetAttribute("Driving") ~= true then
		fn()
		return
	end
	waitingFree[key] = true
	task.spawn(function()
		local free = 0
		while free < FREE_FOR do
			task.wait(0.25)
			free = if DailySpin.occupied() then 0 else free + 0.25
		end
		waitingFree[key] = nil
		fn()
	end)
end

-- Opens the spin by itself.
local function autoOpen(ctx: any)
	DailySpin.markAuto()
	ctx.open("daily")
end

local function busy(ctx: any): boolean
	-- Still picking a plot (Popups/Claim): it opens once their town is built instead.
	if Picking.active() then
		return true
	end
	if ctx.gui:FindFirstChild("Panel") or Placement.active() then
		return true
	end
	-- (A level-up, prize or season recap card up: the spin waits its turn instead of landing on it.)
	if Kit.showing() ~= nil then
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
	return s.level ~= nil and s.lastDaily ~= store.today() and (s.tutorial or 99) >= 99 and not busy(ctx) and DailySpin.autoAllowed()
end

-- Set by Popups/LoginRewards: true while today's Daily Reward is (or may be) about to open.
DailySpin.waitForLogin = nil :: (() -> boolean)?

-- Opens the spin if it's due now (after the Daily Rewards menu closes). With a card up, it looks
-- again until the cards are closed.
local waiting = false
local function openIfDue(ctx: any)
	if due(ctx) then
		autoOpen(ctx)
	elseif Kit.showing() ~= nil and not waiting then
		waiting = true
		task.spawn(function()
			local deadline = os.clock() + CARDS_WAIT
			while Kit.showing() ~= nil and os.clock() < deadline do
				task.wait(0.5)
			end
			waiting = false
			-- (A moment for the last card to leave, or the next one in the queue to come up.)
			task.wait(0.6)
			if os.clock() < deadline then
				DailySpin.tryOpen(ctx)
			end
		end)
	end
end

function DailySpin.tryOpen(ctx: any)
	if true then
		return
	end
	DailySpin.whenFree("spin", function()
		openIfDue(ctx)
	end)
end

function DailySpin.start(ctx: any)
	if not Remote.last then
		Remote.changed:Wait()
	end
	task.wait(0.8)
	-- (The saved settings say whether today's pop-ups already showed: wait for them.)
	while not Prefs.loaded and os.clock() - startedAt < PREFS_WAIT do
		task.wait(0.25)
	end
	DailySpin.tryOpen(ctx)
	-- A plot picked: their town is up, so the spin they were due opens a moment later.
	Picking.changed(function()
		if not Picking.active() then
			task.delay(1.5, function()
				DailySpin.tryOpen(ctx)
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
				DailySpin.tryOpen(ctx)
			end)
		end
	end)
end

return DailySpin
