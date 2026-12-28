--!strict
-- What Blackgull's inmates hid, on the server: server/Finds with shared/PrisonStashes (the spots and
-- Kegan's prize for all 15: 75,000 coins, 750 gems, the Jailbird Stripes paint).

local roblox: any = (getfenv(1) :: any).game
local Stashes = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("PrisonStashes"))
		else (require :: any)("../shared/PrisonStashes")
) :: any
local Finds = (if roblox then require(script.Parent.Finds) else (require :: any)("./Finds")) :: any

local Server = {}

function Server.new(opts: any): any
	return Finds.new(Stashes, opts)
end

function Server.start(remotes: Instance, opts: any): any
	return Finds.start(remotes, Stashes, opts)
end

return Server
