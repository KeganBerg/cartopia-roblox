--!strict
-- Lucky Roll's AUTO with the menu closed (Kegan, 2027-01-02: "make sure auto works outside of the
-- menu and only interrupts user outside of boss fights and races, etc then plays"). Turned on in the
-- menu (client/Panels/Roll), it keeps rolling while the player gets on with the game. Nothing comes up
-- for an ordinary roll: the 🎲 button rocks and says AUTO. A new best roll is kept (AutoRoll.best) until
-- the player has nothing on (AutoRoll.free): no race, boss fight, chase, heist, job or secret place, no
-- menu open, and their car stopped. Then its celebration plays, one pop-up at a time with the rest
-- (Popups/Kit). Opening the menu plays it at once.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remote = require(script.Parent.Remote)
local RaceLock = require(script.Parent.RaceLock)
local Exploring = require(script.Parent.Exploring)
local Picking = require(script.Parent.Picking)
local RollOdds = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RollOdds")) :: any

local AutoRoll = {}

-- Whether AUTO is on, and whether the menu is open (it does the rolling itself then).
AutoRoll.on = false
AutoRoll.menu = false
-- Its celebration is on screen: no rolling meanwhile, as in the menu.
AutoRoll.hold = false
-- The new best roll still to be celebrated (the rarest, if several came while the player was busy).
AutoRoll.best = nil :: any
-- Set by Panels/Roll: a roll came in with the menu closed.
AutoRoll.rolled = nil :: ((got: any) -> ())?

local listeners: { () -> () } = {}
local function changed()
	for _, fn in listeners do
		task.spawn(fn)
	end
end
function AutoRoll.onChange(fn: () -> ())
	table.insert(listeners, fn)
end

-- What the player can have on that a celebration would spoil: their attributes (set to anything but
-- false while it's on). Exploring.active covers the secret places, the derby, a ski run and fishing.
AutoRoll.HANDS_FULL = {
	"Racing", -- a street race
	"AfterDarkRacing", -- the night races
	"AfterDarkBattle", -- a drift battle
	"Leaping", -- a jump between places
	"MineRide",
	"Wanted", -- the police are after them
	"HeistStars",
	"Heist",
	"HeistBag",
	"OnDuty", -- a shift as the police
	"JobKind",
	"TaxiJob",
	"WildChase", -- after a breakaway car
	"BarnTow",
	"InPast",
	"SerpentRun",
	"ValeRun",
	"ForgeRun",
	"LabRun",
	"TestDrive",
	"LeroyTalking",
	"FullScreenUi",
	"SpeedTour",
	"NeedsPlot",
}

-- Which of them is on, or nil (get: reads one attribute).
function AutoRoll.handsFull(get: (string) -> any): string?
	for _, name in AutoRoll.HANDS_FULL do
		local v = get(name)
		if v ~= nil and v ~= false and v ~= 0 then
			return name
		end
	end
	return nil
end

-- Studs a second: a car this slow has stopped; faster than RUNNING on foot is skis, a cart, a fall.
local STOPPED, RUNNING = 3, 40
-- How long they must have had nothing on (a car slowing for a corner, the gap between two rounds).
local FREE_FOR = 2

local function occupied(): boolean
	local me = Players.LocalPlayer :: Player
	if Picking.active() or RaceLock.active() or Exploring.active() then
		return true
	end
	if AutoRoll.handsFull(function(name)
		return me:GetAttribute(name)
	end) then
		return true
	end
	local character = me.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		local v = root.AssemblyLinearVelocity
		if Vector3.new(v.X, 0, v.Z).Magnitude > (if me:GetAttribute("Driving") == true then STOPPED else RUNNING) or v.Y < -RUNNING then
			return true
		end
	end
	return false
end

local freeSince: number? = nil
-- Whether the player has had nothing on for a moment. Looked at twice a second while a best waits.
function AutoRoll.free(): boolean
	if occupied() then
		freeSince = nil
		return false
	end
	local now = os.clock()
	local since = freeSince or now
	freeSince = since
	return now - since >= FREE_FOR
end

-- Keeps a new best roll for its celebration.
function AutoRoll.keep(got: any)
	if not AutoRoll.best or got.x >= AutoRoll.best.x then
		AutoRoll.best = got
	end
	freeSince = nil
	changed()
end

-- Takes it, to celebrate it now.
function AutoRoll.take(): any
	local got = AutoRoll.best
	AutoRoll.best = nil
	if got then
		changed()
	end
	return got
end

-- Seconds to wait after the n-th try in a row that failed (the town is saving, a slow connection).
function AutoRoll.backoff(n: number): number
	return math.min(20, 1.5 ^ n)
end

-- Rolls left, or nil before the server has said.
function AutoRoll.left(): number?
	local n = (Players.LocalPlayer :: Player):GetAttribute("Rolls")
	return if type(n) == "number" then n else nil
end

local running = false
local function run()
	if running then
		return
	end
	running = true
	local fails = 0
	while AutoRoll.on do
		if AutoRoll.menu or AutoRoll.hold or AutoRoll.left() == 0 then
			-- (Out of rolls: the next free one comes by itself.)
			task.wait(0.5)
			continue
		end
		local came = os.clock()
		local ok, got = Remote.social("roll", "all", true)
		if ok and type(got) == "table" then
			fails = 0
			if got.best == true then
				AutoRoll.keep(got)
			end
			if AutoRoll.rolled then
				pcall(AutoRoll.rolled :: any, got)
			end
			task.wait(math.max(0.1, RollOdds.ROLL_GAP + 0.15 - (os.clock() - came)))
		else
			fails += 1
			task.wait(AutoRoll.backoff(fails))
		end
	end
	running = false
end

function AutoRoll.set(on: boolean)
	if AutoRoll.on == on then
		return
	end
	AutoRoll.on = on
	changed()
	if on then
		task.spawn(run)
	end
end

return AutoRoll
