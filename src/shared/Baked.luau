--!strict
-- Things the game works out the same way every time (where every quest's spots are, the street
-- races' lines, the meadow's fun spots), worked out once when the game is published instead of on
-- every player's device as they join: that was about half of the client's start, and Roblox's
-- game.Loaded (the loading screen's first step) waits for the client's start (2026-12-26).
--
-- Baked.get(key, make) gives the baked value if this build has one (shared/BakedData, written by
-- tools/bake/bake.mjs just before publishing), or makes it. In the repo BakedData is empty, so
-- tests and local builds work everything out as ever and nothing baked can go stale.
--
-- What's baked must be plain data (tables, numbers, text, booleans), the same on every device.

local roblox: any = (getfenv(1) :: any).game
local data = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("BakedData"))
		else (require :: any)("./BakedData")
) :: { [string]: () -> any }

local Baked = {}

-- Set by tools/bake/bake.luau: told each value as it's made, before anything changes it.
Baked.onMake = nil :: ((key: string, value: any) -> ())?

function Baked.get<T>(key: string, make: () -> T): T
	local f = data[key]
	if f then
		return f()
	end
	local v = make()
	if Baked.onMake then
		Baked.onMake(key, v)
	end
	return v
end

return Baked
