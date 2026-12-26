--!strict
-- The ice races' prize on Lake Glassmere (shared/SnowLake): the real Spindrift on its plinth beside
-- the grandstand, turning slowly, on Rally HQ's code (client/DesertHQ).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DesertHQ = require(script.Parent.DesertHQ) :: any
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Lake = require(Shared:WaitForChild("SnowLake")) :: any
local Races = require(Shared:WaitForChild("IceRaces")) :: any

local Client = {}

function Client.start()
	local f = Lake.PRIZE_AT
	-- (Nose toward the track, a little to one side.)
	DesertHQ.show(Races.ALL_GOLD.car, Vector3.new(f.x, f.y + Lake.PLINTH.top, f.z), f.yaw + math.pi + 0.6, function()
		return Players.LocalPlayer:GetAttribute("InSnowcrest") == true
	end)
end

return Client
