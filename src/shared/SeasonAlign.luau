--!strict
-- One season for everything on a server. The world's models, props, terrain, sky and far land are
-- built for the season baked into this build (Catalog.SEASON, from the UTC month when it was
-- published); the weather, the falling leaves or snow, the frozen lake's life, the townspeople's
-- beanies and the greenery's colours read the real date's season (scene/season.ts SEASON). They
-- agree all season long, but for the hours between a new season starting (the 1st of March, June,
-- September or December, UTC) and the build that carries it going live, and on servers still
-- running an older build, they didn't: spring rain and green lawns round snowmen and a frozen lake
-- with the boats out on it. This turns the real date's season to the build's whenever the two
-- differ, so a server always shows one season, all of it, until a build for the new one replaces it
-- (publish-watchdog.yml republishes as soon as a season changes).
--
-- Call it once, early (before anything reads scene/season's SEASON at require).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SeasonAlign = {}

local done = false
function SeasonAlign.align(): string?
	local Shared = ReplicatedStorage:WaitForChild("Shared")
	local season = require(Shared:WaitForChild("Game"):WaitForChild("scene_season")) :: any
	if done then
		return season.SEASON
	end
	done = true
	local built = (require(Shared:WaitForChild("Models"):WaitForChild("Catalog")) :: any).SEASON
	if type(built) == "string" and season.PALETTES[built] and season.SEASON ~= built then
		season.SEASON = built
		season.SEASON_MIX = { other = built, mix = 0 }
		season.PAL = season.PALETTES[built]
	end
	return season.SEASON
end

return SeasonAlign
