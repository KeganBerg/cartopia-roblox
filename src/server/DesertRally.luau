--!strict
-- The Sundown Badlands' canyon rally on the server: Mango Key's race code (server/IslandRaces)
-- built for shared/DesertRally's stages, under its own names, so its medals, best times and boards
-- are kept apart from the island's.
--
--   DesertRally  RemoteEvent (as IslandRace; and { op = "no", why = "locked" } for the
--                Championship before Silver on every stage)
-- Boards: ReplicatedStorage.DesertRallyBoards.<id>; each player's medals as their DesertMedals
-- attribute.

local env = (getfenv(1) :: any)
local Races = (if env.game
	then require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("DesertRally"))
	else (require :: any)("../shared/DesertRally")) :: any
local IslandRaces = (if env.game then require(env.script.Parent.IslandRaces) else (require :: any)("./IslandRaces")) :: any

return IslandRaces.build(Races, {
	event = "DesertRally",
	boards = "DesertRallyBoards",
	attr = "DesertMedals",
	store = "DesertBest_v1_",
	label = "DesertRally",
})
