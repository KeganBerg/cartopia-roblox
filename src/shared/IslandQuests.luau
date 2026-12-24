--!strict
-- Mango Key's three everyday Side Quests (step 4 of the island plan, Kegan's approved list): where
-- their givers stand in Port Sol and where each step is. shared/SideQuests makes the quests from
-- these, shared/QuestProps draws their people and things, client/IslandQuests the hatchlings that
-- follow you down Turtle Beach.
--
-- - Coconut Run: Mama Mango at Mango Tango Smoothies. Pick up a crate at the Coconut Plantation,
--   then race it back to her bar before the coconuts get warm (a timed run).
-- - Lost Board: Kai at Big Kahuna Surf Co. His board washed away at Surf Point; Lani the lifeguard,
--   old Bo on the Snapper Bay jetty and Iris the lighthouse keeper each point you on round the
--   coast, to the beach by the Sea Stacks where it washed up.
-- - Turtle Night: Tali outside the Shell Shack. After dark, on foot (car lights on the sand send the
--   babies the wrong way), walk three nests' hatchlings at Turtle Beach down to the sea.
--
-- Plain arithmetic, so the tests can check every spot.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Island = shared("Island")
local Town = shared("IslandTown")
local Spots = shared("IslandSpots")

local IslandQuests = {}

export type Stand = { x: number, y: number, z: number }
-- A giver: where they stand and their frame (a: along the sidewalk, o: from the road in to their
-- shop, so they face the road: shared/QuestProps turns givers to -o).
export type Giver = Stand & { ax: number, az: number, ox: number, oz: number }

local WATER = Island.WATER
local HALF = Island.ROAD_HALF
local WALK = 10 -- Port Sol's sidewalks' width (shared/IslandTown)

local function shop(kind: string): any
	for _, s in Town.SHOPS do
		if s.kind == kind then
			return s
		end
	end
	error(`no Port Sol shop {kind}`)
end

-- A giver on the sidewalk in front of a shop, `along` studs from its middle and `out` from the
-- road's middle (beside its door, clear of the lamps, planters and benches: tests/island checks).
local function giverAt(kind: string, along: number, out: number): Giver
	local s = shop(kind)
	local x, z, tx, tz, nx, nz = Town.at(s.s + along, s.side * out)
	return { x = x, y = Town.FLOOR, z = z, ax = tx, az = tz, ox = nx * s.side, oz = nz * s.side }
end

-- A point in a coast spot's frame (u along the road, v out to sea), on the ground there.
local function onSpot(id: string, u: number, v: number, y: number?): Stand
	local F = Spots.frame(id)
	local x, z = Spots.toWorld(F, u, v)
	return { x = x, y = y or Island.sample(x, z).h, z = z }
end

-- Where the sand meets the sea going out from (u, v) in a spot's frame: the wet sand `back` studs
-- short of the water (negative: out in the shallows), or where it's `deep` under the water's top.
local function shoreFrom(id: string, u: number, v: number, back: number, deep: number?): Stand
	local F = Spots.frame(id)
	local w = v
	for _ = 1, 400 do
		local x, z = Spots.toWorld(F, u, w)
		if Island.sample(x, z).h < WATER + 0.4 - (deep or 0) then
			break
		end
		w += 1
	end
	return onSpot(id, u, w - back)
end
IslandQuests.shoreFrom = shoreFrom

-- ---- Coconut Run --------------------------------------------------------------------------------

function IslandQuests.coconut(): { giver: Giver, pick: Stand, bar: Stand, time: number }
	local giver = giverAt("juice", 8, HALF + 4)
	-- The pick-up: in the plantation's yard, in front of its coconut piles by the drying shed
	-- (shared/IslandSites yardPieces: the piles at yard (22..28, 10 in from its middle)).
	local P = Island.PLANTATION
	local px, pz = Island.frameWorld(Island.PLANTATION_FRAME, P.yard.u + 25, P.yard.v + 17)
	local pick = { x = px, y = P.y, z = pz }
	-- The drop: Mama Mango's bar's front, a little along from her.
	local s = shop("juice")
	local bx, bz = Town.at(s.s - 3, s.side * (HALF + WALK - 3))
	local bar = { x = bx, y = Town.FLOOR, z = bz }
	-- The run's time: the road's way round from the yard to the bar at a brisk drive, rounded up
	-- to 5 s (the lane out of the yard and the town's corner included).
	local d = math.sqrt((px - bx) ^ 2 + (pz - bz) ^ 2) * 1.55
	local time = math.ceil((14 + d / 32) / 5) * 5
	return { giver = giver, pick = pick, bar = bar, time = time }
end

-- ---- Lost Board ---------------------------------------------------------------------------------

function IslandQuests.board(): { giver: Giver, lani: Stand, bo: Stand, iris: Stand, board: Stand, boardYaw: number }
	local giver = giverAt("surf", -6, HALF + 4)
	-- Lani at the foot of Surf Point's lifeguard tower (its legs round (30, 136)), on the sand.
	local lani = onSpot("surfpoint", 19, 128)
	-- Old Bo fishing off the side of the Snapper Bay jetty (its walk's floor 2.4 over the sea, u -3..3),
-- on the boards clear of the mooring posts (u 3.6 at v 158 and 165, -3.6 at v 168).
	local bo = onSpot("snapperbay", -1.2, 160, WATER + 2.4 + 0.9)
	-- Iris at the foot of Lighthouse Point, beside the boardwalk where its steps go up.
	local iris = onSpot("lighthousepoint", 5, 118)
	-- The board: washed up on the sand west of the Sea Stacks' lookout, near the water's edge.
	local board = shoreFrom("seastacks", -38, 120, 9)
	return { giver = giver, lani = lani, bo = bo, iris = iris, board = board, boardYaw = Spots.frame("seastacks").yaw + 0.5 }
end

-- ---- Turtle Night -------------------------------------------------------------------------------

-- The three nests that hatch (shared/IslandSpots NESTS: Turtle Beach's roped-off mounds) and,
-- for each, the shallows below it (ankle deep) where the babies swim off.
IslandQuests.HATCH = { 2, 3, 6 }
function IslandQuests.turtles(): { giver: Giver, nests: { Stand }, seas: { Stand } }
	local giver = giverAt("souvenir", 7, HALF + 4)
	local nests, seas = {}, {}
	for _, i in IslandQuests.HATCH do
		local n = Spots.NESTS[i]
		-- (Stood on the sand by the nest's rope, seaward: not on the mound.)
		table.insert(nests, onSpot("turtlebeach", n[1], n[2] + 5))
		table.insert(seas, shoreFrom("turtlebeach", n[1], n[2] + 5, 0, 1.2))
	end
	return { giver = giver, nests = nests, seas = seas }
end

return IslandQuests
