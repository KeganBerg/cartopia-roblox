--!strict
-- Snowcrest Peaks' ice races on this player's screen: Mango Key's race code (client/IslandRaces)
-- built for shared/IceRaces' courses: the start gates' prompts and menus, the countdown, rings and
-- timer (client/Trials), the oval's five drivers and the rally's three ghosts, the result and prize
-- cards, and the boards. Here too: the Ice Drift's score, counted from how the car slides.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local IslandRaces = require(script.Parent.IslandRaces) :: any
local CarDrive = require(script.Parent.CarDrive) :: any
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Races = require(Shared:WaitForChild("IceRaces")) :: any
local Snow = require(Shared:WaitForChild("Snowcrest")) :: any

local player = Players.LocalPlayer

local function score(_race: any)
	local total = 0
	local self = {}
	function self.step(dt: number): number
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			local p = root.CFrame.Position
			local u, v = Snow.frame(p.X, p.Z)
			total += Races.driftPoints(dt, u, v, math.abs(CarDrive.speed()), CarDrive.slip())
		end
		return total
	end
	function self.stop() end
	return self
end

return IslandRaces.build(Races, {
	remote = "IceRace",
	boards = "IceRaceBoards",
	attr = "IceMedals",
	folder = "IceRaces",
	route = "ice",
	label = "IceRaces",
	score = score,
	-- (The oval and the drift end at their own start lines, near enough.)
	again = function(id: string): boolean
		return id == "oval" or id == "drift"
	end,
})
