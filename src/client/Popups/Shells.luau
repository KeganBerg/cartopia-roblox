--!strict
-- Mango Key's prize for all 30 seashells (shared/IslandShells, client/HuntPrize).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HuntPrize = require(script.Parent.Parent.HuntPrize) :: any
local Shells = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("IslandShells")) :: any

local Popup = {}

-- (Previews: the card straight away.)
function Popup._card(ctx: any, done: () -> ())
	HuntPrize.card(Shells, ctx, done)
end

function Popup.start(ctx: any)
	HuntPrize.start(Shells, ctx)
end

return Popup
