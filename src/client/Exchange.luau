--!strict
-- The Diamond Exchange on this player's screen (shared/Exchange lays it out; server/Heists runs its
-- heist). Built on this client only, in tiers by distance, like the Meridian Reserve (client/Reserve).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Ex = require(Shared:WaitForChild("Exchange")) :: any

local Exchange = {}

function Exchange.start()
	local Reserve = require(script.Parent.Reserve) :: any
	Reserve.landmark(Ex, "DiamondExchange")
end

return Exchange
