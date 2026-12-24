--!strict
-- Is the player exploring a secret place? The sewer, the ice cave and the Catacombs clients set
-- one player attribute each while you're inside (one per place, so stepping from the sewer down
-- into the Catacombs never flickers). Exploring, the screen stays clean: client/Hud steps the
-- town's buttons aside and client/Popups/Tips holds its tips (Kegan, 2026-12-21).

local Players = game:GetService("Players")

local Exploring = {}

Exploring.ATTRS = { "ExploringSewer", "ExploringIceCave", "ExploringCatacombs", "ExploringDepths" }

function Exploring.active(): boolean
	local player = Players.LocalPlayer
	if not player then
		return false
	end
	for _, a in Exploring.ATTRS do
		if player:GetAttribute(a) == true then
			return true
		end
	end
	return false
end

return Exploring
