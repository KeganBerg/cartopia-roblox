--!strict
-- The Sundown Badlands' canyon rally on this player's screen: Mango Key's race code
-- (client/IslandRaces) built for shared/DesertRally's stages: the start arches' prompts and menus,
-- the countdown, rings and timer (client/Trials), the three ghost rivals, the result and prize cards,
-- and the best-time boards.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local IslandRaces = require(script.Parent.IslandRaces) :: any
local Races = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("DesertRally")) :: any

return IslandRaces.build(Races, {
	remote = "DesertRally",
	boards = "DesertRallyBoards",
	attr = "DesertMedals",
	folder = "DesertRally",
	route = "desert",
	label = "DesertRally",
})
