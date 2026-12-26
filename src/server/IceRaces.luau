--!strict
-- Snowcrest Peaks' ice races on the server: Mango Key's race code (server/IslandRaces) built for
-- shared/IceRaces' courses, under its own names, so its medals, best times and boards are its own.
--
--   IceRace  RemoteEvent (as IslandRace; with ("score", points) from the Ice Drift's drivers, and the
--            Championship's { op = "leg" })
-- Boards: ReplicatedStorage.IceRaceBoards.<id>; each player's medals as their IceMedals attribute.

local env = (getfenv(1) :: any)
local Races = (if env.game
	then require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("IceRaces"))
	else (require :: any)("../shared/IceRaces")) :: any
local IslandRaces = (if env.game then require(env.script.Parent.IslandRaces) else (require :: any)("./IslandRaces")) :: any

return IslandRaces.build(Races, {
	event = "IceRace",
	boards = "IceRaceBoards",
	attr = "IceMedals",
	store = "IceBest_v1_",
	label = "IceRaces",
})
