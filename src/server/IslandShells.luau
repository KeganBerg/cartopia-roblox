--!strict
-- Mango Key's seashells on the server: shared/IslandShells' spots and prize (75,000 coins, 750 gems,
-- the Beachcomber title and the Coral Reef paint) in a hunt (server/Hunt).

local roblox: any = (getfenv(1) :: any).game
local Shells = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("IslandShells"))
		else (require :: any)("../shared/IslandShells")
) :: any
local Hunt = (if roblox then require((getfenv(1) :: any).script.Parent.Hunt) else (require :: any)("./Hunt")) :: any

local Server = {}

function Server.new(opts: any): any
	return Hunt.new(Shells, opts)
end

function Server.start(remotes: Instance, opts: any): any
	return Hunt.start(Shells, remotes, opts)
end

return Server
