--!strict
-- The Inferno town theme (Roblox only): Kegan's prize for conquering the Catacombs (shared/SideQuests
-- cata4, 2026-12-15). Added to the web game's colour themes (Game/cityLook.COLOR_THEMES), so the
-- town, the building pictures and the Town colours menu all know it like the others; only a player
-- who has finished the Catacombs may pick it (init.server refuses it otherwise, client/Menu and
-- client/Upgrade show it locked). In town its buildings turn scorched charcoal-red (CityTint) and
-- glow with embers (server/TownView).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local cityLook = require(Shared:WaitForChild("Game"):WaitForChild("cityLook")) :: any
local Quests = require(Shared:WaitForChild("SideQuests")) :: any

local Inferno = {}

Inferno.ID = "inferno"
Inferno.QUEST = "cata4"
Inferno.THEME = { id = Inferno.ID, name = "Inferno", c = "#4a120c", amount = 0.62, locked = true }
Inferno.EMBER = "#ff6a1a"

do
	local found = false
	for _, t in cityLook.COLOR_THEMES do
		if t.id == Inferno.ID then
			found = true
		end
	end
	if not found then
		table.insert(cityLook.COLOR_THEMES, Inferno.THEME)
	end
end

-- Whether a player (their "SideQuests" attribute, set by the server) has unlocked it.
function Inferno.unlocked(player: Player): boolean
	local p = Quests.decode(player:GetAttribute("SideQuests") :: string?)
	return (p[Inferno.QUEST] or 0) >= Quests.DONE
end

return Inferno
