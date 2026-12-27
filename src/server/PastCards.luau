--!strict
-- 1955's vintage postcards on the server: server/Finds with shared/PastCards (the spots and Kegan's
-- prize for all 20: 75,000 coins, 750 gems, the Seafoam 1955 paint).

local roblox: any = (getfenv(1) :: any).game
local Cards = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("PastCards"))
		else (require :: any)("../shared/PastCards")
) :: any
local Finds = (if roblox then require(script.Parent.Finds) else (require :: any)("./Finds")) :: any

local Server = {}

function Server.new(opts: any): any
	return Finds.new(Cards, opts)
end

function Server.start(remotes: Instance, opts: any): any
	return Finds.start(remotes, Cards, opts)
end

return Server
