--!strict
-- Mango Key's sea and sky touches (client/IslandLife draws them):
--   - foam at the water's edge on every sandy beach: each wave runs up the sand as a lacy white
--     line and slides back, fading, a softer line of foam further out riding in with it;
--   - the breaking wave each surfer rides in on at Surf Point (its lip and foam, IslandSea.lip);
--   - the lighthouses' turning beams after dark (Port Sol's on its pier and Lighthouse Point's);
--   - Mount Ember's soft plume of smoke out of the crater.
--
-- Plain arithmetic, so the tests can check the foam lies on the water's edge and the beams sit in
-- their lanterns.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Island = shared("Island")
local Kit = shared("IslandKit")
local Town = shared("IslandTown")
local Spots = shared("IslandSpots")
local Folk = shared("IslandFolk")

local IslandSea = {}

type Piece = { [string]: any }
local WATER = Island.WATER
local hash = Kit.hash

IslandSea.PERIOD = 7 -- seconds from one wave to the next
IslandSea.STEP = 6 -- studs between foam patches along a beach
IslandSea.RUN = 5.5 -- how far up the sand a wave runs (studs, from its start in the water)

-- One patch of foam: where the water meets the sand at (x, z) (y: the sea's top), `sx, sz` the way
-- out to sea, `tx, tz` along the beach; `phase` (0..1) staggers the waves along it.
-- `rise`: how steeply the sand climbs from the edge (studs up per stud), so the swash lies on it.
export type Patch = { x: number, y: number, z: number, sx: number, sz: number, tx: number, tz: number, phase: number, beach: string, rise: number }

local patches: { Patch }? = nil

-- Every sandy beach's water's edge, a patch every STEP studs.
function IslandSea.patches(): { Patch }
	if patches then
		return patches
	end
	local out: { Patch } = {}
	for _, d in Spots.LIST do
		local F = Spots.frame(d.id)
		local half = d.half + 30
		local u = -half
		while u <= half do
			local v = Folk.shoreV(F, u)
			local x, z = Spots.toWorld(F, u, v)
			local x1, z1 = Spots.toWorld(F, u, v + 1)
			local x2, z2 = Spots.toWorld(F, u + 1, v)
			-- (Sand on the land side, a gentle slope: a beach, not a rock or a seawall.)
			local lx, lz = Spots.toWorld(F, u, v - 5)
			local land = Island.sample(lx, lz)
			local rise = land.h - Spots.ground(F, u, v + 5)
			if land.mat == "Sand" and land.h < WATER + 3 and rise < 4 and v < 600 then
				local ux, uz = Spots.toWorld(F, u, v - IslandSea.RUN)
				local slope = math.max(0, (Island.sample(ux, uz).h - WATER) / IslandSea.RUN)
				table.insert(out, {
					x = x,
					y = WATER,
					z = z,
					sx = x1 - x,
					sz = z1 - z,
					tx = x2 - x,
					tz = z2 - z,
					phase = (u / 37 + hash(math.floor(u), #d.id) * 0.12) % 1,
					beach = d.id,
					rise = slope,
				})
			end
			u += IslandSea.STEP
		end
	end
	patches = out
	return out
end

-- How high the foam floats over the water's top (over the sand as the swash climbs it).
IslandSea.LIFT = 0.16
function IslandSea.foamY(p: Patch, up: number): number
	return p.y + math.max(0, up) * p.rise + IslandSea.LIFT
end

-- A patch's two lines of foam at time t: the swash (how far up from the edge, studs, + is up the
-- sand; how see-through, 0..1) and the line further out (how far out to sea; how see-through).
function IslandSea.foam(p: Patch, t: number): (number, number, number, number)
	local k = (t / IslandSea.PERIOD + p.phase) % 1
	local up, clear
	if k < 0.45 then
		-- Running up the sand, slowing as it goes.
		local f = k / 0.45
		up = -2.5 + IslandSea.RUN * (1 - (1 - f) ^ 2)
		clear = 0.25 + 0.15 * f
	else
		-- Sliding back down, thinning out.
		local f = (k - 0.45) / 0.55
		up = -2.5 + IslandSea.RUN * (1 - f * f * 0.8)
		clear = 0.4 + 0.6 * f
	end
	-- The next wave coming in behind it, foaming as it nears the beach.
	local out = 10 - 9 * k
	local outClear = 1 - 0.55 * math.sin(math.pi * k)
	return up, clear, out, outClear
end

-- The pieces of one foam patch (a soft oval, lying flat on the water, long along the beach).
function IslandSea.patchPieces(seed: number): { Piece }
	local out: { Piece } = {}
	local w = IslandSea.STEP + 2.2
	Kit.box(out, "Foam", "Ball", 0, 0, 0, w, 0.12, 1.6 + hash(seed, 3) * 0.8, "#f6fcff", "SmoothPlastic")
	Kit.box(out, "FoamLace", "Ball", (hash(seed, 5) - 0.5) * 2, 0.03, -0.9, w * 0.55, 0.1, 0.9, "#ffffff", "SmoothPlastic")
	for _, p in out do
		p.lod = "both"
	end
	return out
end

-- The breaking wave under a surfer riding in (its middle under the board's tail, facing the way
-- they ride, +z): the glassy face, the curling lip and foam spilling down it, spray behind.
function IslandSea.lip(): { Piece }
	local out: { Piece } = {}
	-- (All rounded: a swell, not a box.)
	Kit.box(out, "WaveFace", "Ball", 0, 0.45, -2.4, 16, 2.4, 5.2, "#46bccd", "Glass", { t = 0.3 })
	Kit.box(out, "WaveBack", "Ball", 0, 0.3, -5.6, 19, 1.6, 5, "#2fa6ba", "Glass", { t = 0.4 })
	for i = -3, 3 do
		Kit.box(out, "WaveFoam", "Ball", i * 2.3, 1.55, -3.1, 2.8, 0.55, 1.4, "#f6fcff", "SmoothPlastic", { t = 0.1 })
	end
	for i = -2, 2 do
		Kit.box(out, "WaveSpill", "Ball", i * 3.1 + 0.8, 0.35, -0.3, 2.6, 0.2, 1.4, "#ffffff", "SmoothPlastic", { t = 0.3 })
	end
	for _, p in out do
		p.lod = "both"
	end
	return out
end

-- The lighthouses' lanterns (world x, y, z), where their beams turn from.
local lanterns: { { number } }? = nil
function IslandSea.lanterns(): { { number } }
	if lanterns then
		return lanterns
	end
	local out: { { number } } = {}
	for _, list in { Town.spots("summer"), Spots.spots() } do
		for _, sp in list do
			local pieces = sp.pieces or (sp.make and sp.make()) or {}
			local c, s = math.cos(sp.yaw or 0), math.sin(sp.yaw or 0)
			for _, p in pieces do
				if p.n == "Lantern" or p.n == "LightLantern" then
					table.insert(out, { sp.x + p.u * c + p.v * s, sp.y - 0.6 + p.y, sp.z - p.u * s + p.v * c })
				end
			end
		end
	end
	lanterns = out
	return out
end
IslandSea.BEAM_LONG = 420 -- studs a beam reaches
IslandSea.BEAM_TURN = 2 * math.pi / 12 -- once round every 12 s

-- Mount Ember's smoke: where it rises from (the crater's floor, a little up) .
function IslandSea.plume(): (number, number, number)
	local V = Island.VOLCANO
	return V.x, Island.sample(V.x, V.z).h + 6, V.z
end

return IslandSea
