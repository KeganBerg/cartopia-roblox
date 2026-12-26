--!strict
-- The Sundown Badlands' gold nuggets on the server: server/Finds with shared/DesertNuggets (the
-- spots and Kegan's prize for all 25: 75,000 coins, 750 gems, the Prospector title, the Desert
-- Copper paint).

local roblox: any = (getfenv(1) :: any).game
local Nuggets = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("DesertNuggets"))
		else (require :: any)("../shared/DesertNuggets")
) :: any
local Finds = (if roblox then require(script.Parent.Finds) else (require :: any)("./Finds")) :: any

local Server = {}

function Server.new(opts: any): any
	return Finds.new(Nuggets, opts)
end

function Server.start(remotes: Instance, opts: any): any
	return Finds.start(remotes, Nuggets, opts)
end

return Server
