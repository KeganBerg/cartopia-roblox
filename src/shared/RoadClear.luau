--!strict
-- Where nothing may grow: every road, lane, car park and path in the shared world, as one test.
-- Everything that scatters trees, bushes, rocks or grass over the world (client/WorldLife's
-- verges, client/TrialScenery, shared/Landscape's countryside trees) asks blocked() before it
-- plants, so nothing ever stands on a road. (Kegan kept finding trees on the world roads'
-- yellow middle line: a verge tree's spot was picked off one road but could land on the road
-- crossing it, a hub spoke or a countryside road.)
--
-- What it covers (each with its kerbs), plus `margin` studs round it:
--   - the road grid between the plots (server/World: lines at (k - 0.5) * PITCH), its crossroads,
--     and the four spokes from the hub's square to the ring road round it;
--   - the hub's square;
--   - the countryside roads (shared/Landscape: the Country Loop, its joins and the bridge);
--   - each town's spur road and its town square (shared/TownLink, shared/TownSquare);
--   - the hub's attractions: the stunt park, Car Soccer's stadium and car park, Motor Row, the
--     Car Meet lot with its road in, and the Raceway gate over the hub's -z road (shared/*);
--   - the clearings in the woods (shared/Landscape.CLEARINGS: the Catacombs' shack);
--   - Captain Ivy's Treasure Hunt stand on the meadow (shared/TreasureHunt.STAND).
-- A town's own lane in (TownLink.tiles) is town tiles, kept clear by the town itself.
--
-- Plain Luau (no Roblox types), so the tests and tools/emulate/treeroads can use it.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local TownSquare = shared("TownSquare")
local TownLink = shared("TownLink")
local StuntPark = shared("StuntPark")
local SoccerField = shared("SoccerField")
local MotorRow = shared("MotorRow")
local HubEvents = shared("HubEvents")
local Dragway = shared("Dragway")
local HubCircuit = shared("HubCircuit")
local Derby = shared("Derby")
local Sparkplug = shared("Sparkplug")
local Landscape = shared("Landscape")
local TreasureHunt = shared("TreasureHunt")

local RoadClear = {}

-- Kept in step with server/World (tests/roadclear checks).
RoadClear.PITCH = 1400
RoadClear.RINGS = 2
RoadClear.ROAD_W = 44
RoadClear.KERB = 3
RoadClear.HUB = 320

local HALF = RoadClear.ROAD_W / 2 + RoadClear.KERB -- a world road, kerbs and all, from its middle
local LAST = (RoadClear.RINGS + 0.5) * RoadClear.PITCH -- the last ring road's middle line
local INNER = RoadClear.PITCH / 2 -- the ring road round the hub
local LINES: { number } = {}
for k = -RoadClear.RINGS, RoadClear.RINGS + 1 do
	table.insert(LINES, (k - 0.5) * RoadClear.PITCH)
end
RoadClear.LINES = LINES

-- Whether (x, z) is on the world's road grid (roads between the plots, crossroads, the hub's
-- spokes and its square), or within margin studs of it.
function RoadClear.onGrid(x: number, z: number, margin: number?): boolean
	local r = HALF + (margin or 0)
	local ax, az = math.abs(x), math.abs(z)
	for _, l in LINES do
		if math.abs(z - l) < r and ax < LAST + r then
			return true
		end
		if math.abs(x - l) < r and az < LAST + r then
			return true
		end
	end
	-- The spokes, from the hub's square out to the ring road round it.
	if (ax < r and az < INNER + r) or (az < r and ax < INNER + r) then
		return true
	end
	local h = RoadClear.HUB / 2 + (margin or 0)
	return ax < h and az < h
end

-- Whether (x, z) is on a countryside road (shoulders and all), or within margin studs of one.
function RoadClear.onCountry(x: number, z: number, margin: number?): boolean
	if math.max(math.abs(x), math.abs(z)) < Landscape.INNER - 40 - (margin or 0) then
		return false
	end
	local d = Landscape.road(x, z)
	return d < Landscape.SHOULDER + (margin or 0)
end

-- How far one of the web game's plants (Shared.Models) reaches round its pivot at `scale`, in
-- studs: the towns' oak and pine crowns, rocks, bushes, grass tufts.
local SPREAD = { ["tree@1"] = 6.6, ["pine@1"] = 6.6, rock = 4.6, bush = 4, tuft = 1.3 }
function RoadClear.spread(name: string, scale: number?): number
	local kind = string.match(name, "^[^:]+") or name
	return (SPREAD[kind] or 5) * (scale or 1)
end

-- Whether (x, z) is round one of the world's plots (not the hub, not past the last ring), where
-- a town's spur and square can be. (TownLink/TownSquare.covers would find make-believe ones out
-- in the countryside.)
function RoadClear.nearPlot(x: number, z: number): boolean
	local gx, gz = math.round(x / RoadClear.PITCH), math.round(z / RoadClear.PITCH)
	return math.max(math.abs(gx), math.abs(gz)) <= RoadClear.RINGS
end

-- Whether (x, z) is within `margin` of one of the Coast to Coast race's pit stops (shared/CoastRace.PITS):
-- its concrete, the aprons round it and its canopy's reach.
local pits: { { number } }? = nil
function RoadClear.onPit(x: number, z: number, margin: number?): boolean
	local list = pits
	if not list then
		local C = shared("CoastRace")
		local made: { { number } } = {}
		for _, p in C.PITS do
			local px, _, pz, dx, dz = C.at(p.s, p.side)
			table.insert(made, { px, pz, dx, dz })
		end
		pits, list = made, made
	end
	local m = margin or 0
	for _, p in list :: { { number } } do
		local ex, ez = x - p[1], z - p[2]
		if math.abs(ex) < 80 + m and math.abs(ez) < 80 + m then
			local along, across = ex * p[3] + ez * p[4], ez * p[3] - ex * p[4]
			if math.abs(along) < 54 + m and math.abs(across) < 20 + m then
				return true
			end
		end
	end
	return false
end

-- Whether something reaching `margin` studs round (x, z) would touch a road, lane, car park or
-- path anywhere in the shared world.
function RoadClear.blocked(x: number, z: number, margin: number?): boolean
	local m = margin or 0
	return RoadClear.onGrid(x, z, m)
		or RoadClear.onPit(x, z, m)
		or RoadClear.onCountry(x, z, m)
		or (RoadClear.nearPlot(x, z) and (TownLink.covers(x, z, m) or TownSquare.covers(x, z, m)))
		or StuntPark.inside(x, z, m)
		or SoccerField.covers(x, z, m)
		or Dragway.covers(x, z, m)
		or HubCircuit.covers(x, z, m)
		or Derby.covers(x, z, m)
		or Sparkplug.covers(x, z, m)
		or MotorRow.inside(x, z, m)
		or HubEvents.onLot(x, z, m)
		or HubEvents.nearArch(x, z)
		or Landscape.clearing(x, z, m)
		or TreasureHunt.standCovers(x, z, m)
end

return RoadClear
