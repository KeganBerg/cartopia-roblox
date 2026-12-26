--!strict
-- Mango Key's seashells on the server: server/Finds with shared/IslandShells (the spots and Kegan's
-- prize for all 30: 75,000 coins, 750 gems, the Beachcomber title, the Coral Reef paint).

local roblox: any = (getfenv(1) :: any).game
local Shells = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("IslandShells"))
		else (require :: any)("../shared/IslandShells")
) :: any
local Finds = (if roblox then require(script.Parent.Finds) else (require :: any)("./Finds")) :: any

local Server = {}

function Server.new(opts: any): any
	return Finds.new(Shells, opts)
end

function Server.start(remotes: Instance, opts: any): any
	return Finds.start(remotes, Shells, opts)
end

return Server
