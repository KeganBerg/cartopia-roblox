--!strict
--!native
-- Ground blending in the Sundown Badlands (Kegan, 2026-12-25: "texture splatting"). Wraps
-- shared/Desert.material so the desert's ground types fray into each other over a few studs instead
-- of meeting in hard lines: sand drifting up over the foot of the red rock, scree flecks out on the
-- sand below the cliffs, ragged edges round the pale hardpan, sand blown over the road's gravel
-- verge. Terrain voxels are 4 studs and Roblox blends neighbouring voxels' textures, so a noisy edge
-- a couple of voxels wide reads as one ground wearing into the next.
-- (The countryside's own blending is in shared/Landscape.material.)
--
-- Callers that draw the desert's ground use GroundBlend.desert, not Desert.material: server/Landscape
-- (the Terrain) and tools/landfar/dump.luau (the far copy, which averages the same materials).

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Landscape = shared("Landscape")
local Desert = shared("Desert")

local GroundBlend = {}

local fbm = Landscape.fbm
local ROCK = { Sandstone = true, Limestone = true }

local function smooth(e0: number, e1: number, x: number): number
	local t = math.clamp((x - e0) / (e1 - e0), 0, 1)
	return t * t * (3 - 2 * t)
end

function GroundBlend.desert(x: number, z: number, s: { h: number, road: number }, slope: number, season: string?): string
	local m = Desert.material(x, z, s, slope, season)
	if m == "Asphalt" or m == "Salt" or s.h < Desert.FLOOR_Y - 4 then
		-- (The roads, the salt pan, and down in the gorge and Rattlesnake Canyon: as they are.)
		return m
	end
	local dune = 0
	if m == "Sand" then
		local u, v = Desert.frame(x, z)
		dune = Desert.dune(x, z, u, v)
		if dune > 1 then
			-- (The Dune Sea: sand all over, its high crests and steep lee faces too.)
			return m
		end
	end
	if m == "Limestone" and slope > 0.2 and s.road > Landscape.SHOULDER + 5 then
		-- The hardpan where it climbs to the cliffs: red rock. (On a slope it drew as bright yellow
		-- tongues up the foot of them, Studio 2026-12-26.)
		return "Sandstone"
	end
	local patch = fbm(x / 10, z / 10, 520, 2) -- patches about two voxels across
	if m == "Limestone" and s.road < Landscape.SHOULDER then
		-- The road's gravel verge: sand blown over it, thickest at its outer edge.
		local t = smooth(Landscape.ROAD_HALF, Landscape.SHOULDER, s.road)
		return if patch > 0.78 - 0.4 * t then "Sand" else m
	end
	if m == "Sand" and s.road < Landscape.SHOULDER + 5 then
		-- Just past it: the verge's gravel scattered out onto the sand.
		local t = smooth(Landscape.SHOULDER, Landscape.SHOULDER + 5, s.road)
		return if patch < 0.42 - 0.3 * t then "Limestone" else m
	end
	local lift = s.h - Desert.FLOOR_Y
	-- (Desert.material's red rock: where slope > 0.4 or it's 30 over the floor; not the hardpan.)
	local rock = ROCK[m] and (slope > 0.4 or lift > 30)
	-- The foot of the red rock: an apron of drifted sand up over it to a wavy line, its top frayed.
	local line = 5 + 12 * fbm(x / 45, z / 45, 522, 2)
	-- (Only where it lies back: sand up a steep face stood in tongues.)
	if rock and slope < 0.75 and lift < line + 3 then
		return if lift < line - 3 or patch < 0.5 + (line - lift) / 6 * 0.5 then "Sand" else m
	end
	if m == "Sand" and (slope > 0.4 or lift > 30) and lift > line + 6 and fbm(x / 60, z / 60, 523, 2) < 0.62 then
		-- Up on the cliffs and the high ground over them (Desert.material's red rock, whose gentler
		-- ground is part sand): red rock, sand only in a few broad drifts. Lone voxels of sand on the
		-- ledges and the crags' tops read as yellow blotches over the red walls (Studio 2026-12-25/26).
		return "Sandstone"
	end
	if m == "Sand" and slope > 0.2 and dune <= 0 then
		-- Below the cliffs: flecks of fallen scree out on the sand as the ground starts to rise.
		local t = smooth(0.2, 0.4, slope)
		return if fbm(x / 12, z / 12, 521, 2) > 0.8 - 0.18 * t then "Sandstone" else m
	end
	if m == "Limestone" and s.road < Landscape.SHOULDER + 14 + 34 * fbm(x / 40, z / 40, 524, 2) then
		-- (Beside a road the hardpan stops at a wandering line, not one ruled along the road.)
		return "Sand"
	end
	if m == "Limestone" or m == "Sand" then
		-- The hardpan's edge (Desert.material: a broad patch where fbm(x/180) > 0.6): ragged, with
		-- sand drifted over its rim and crusts out on the sand beside it.
		local field = fbm(x / 180, z / 180, 508, 3)
		if math.abs(field - 0.6) < 0.035 and s.road > Landscape.SHOULDER + 12 then
			local t = (field - 0.6) / 0.035 -- -1 (sand side) .. 1 (hardpan side)
			return if patch > 0.5 + 0.3 * t or s.road < Landscape.SHOULDER + 14 + 34 * fbm(x / 40, z / 40, 524, 2) then "Sand" else "Limestone"
		end
	end
	return m
end

return GroundBlend
