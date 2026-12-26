--!strict
-- Snowcrest Peaks' snow globes on the server: server/Finds with shared/SnowGlobes (the
-- spots and Kegan's prize for all 25: 75,000 coins, 750 gems, the Globe Hunter title, the
-- Glacier Pearl paint).

local roblox: any = (getfenv(1) :: any).game
local Globes = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("SnowGlobes"))
		else (require :: any)("../shared/SnowGlobes")
) :: any
local Finds = (if roblox then require(script.Parent.Finds) else (require :: any)("./Finds")) :: any

local Server = {}

function Server.new(opts: any): any
	return Finds.new(Globes, opts)
end

function Server.start(remotes: Instance, opts: any): any
	return Finds.start(remotes, Globes, opts)
end

return Server
