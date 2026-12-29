--!strict
-- Is the player exploring a secret place? The sewer, the ice cave and the Catacombs clients set
-- one player attribute each while you're inside (one per place, so stepping from the sewer down
-- into the Catacombs never flickers). Exploring, the screen stays clean: client/Hud steps the
-- town's buttons aside and client/Popups/Tips holds its tips (Kegan, 2026-12-21).

local Players = game:GetService("Players")

local Exploring = {}

-- (FishingNow: client/Fishing, while the rod is out: its one big button takes the screen's foot.
-- TrackTesting: client/TrackLab, a test drive on your own track: only its lap card and LEAVE RACE.
-- InDerby: client/Derby, in a demolition derby match: only its card and LEAVE RACE.
-- BizShift: client/Business, on shift at your own business: its panel takes the screen's foot.
-- SkiRacing: client/SkiRuns, on a timed ski run: only its timer, map and LEAVE RACE.
-- ExploringManor: client/Mansion, inside Grimsworth Manor's fence.
-- ExploringSandglass: client/Sandglass, in Sandglass City or the mine's deep level.
-- ExploringVale: client/Vale, in the Comet Vault's rooms under Snowcrest Peaks; ExploringTemple:
-- client/Serpent, in the Temple of the Stone Serpent's;
-- ExploringLab: client/CliffLab, in Halloran's Lab in the south cliffs;
-- ExploringStation: client/StationThirteen, in Station 13's rooms;
-- InFathom: client/Fathom, in the town on the sea floor;
-- InPrison: client/Prison, inside any of Blackgull Prison's buildings; AimingLamp:
-- client/PrisonYard, holding its searchlight: LET GO takes the screen's foot;
-- InMine: client/Mine, in Canary Deep's rooms, riding or on foot; MineLeap: its car in the air on
-- the way out; InMotorNight: server/MotorNight, in the motor museum while it's night there for them.)
Exploring.ATTRS = { "ExploringSewer", "ExploringIceCave", "ExploringCatacombs", "ExploringDepths", "FishingNow", "TrackTesting", "InDerby", "BizShift", "ExploringManor", "ExploringSandglass", "SkiRacing", "ExploringVale", "ExploringTemple", "ExploringForge", "ExploringLab", "ExploringStation", "InFathom", "InPrison", "AimingLamp", "InMine", "MineLeap", "InMotorNight" }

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
