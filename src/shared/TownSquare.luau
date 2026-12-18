--!strict
-- Each plot's town square: a paved plaza at the front of the town, on the side facing the hub,
-- between the town's furthest land (560 studs from its middle) and the road where visitors
-- arrive (server/World.gate). The middle of a town is the player's own building grid, so this is
-- the one spot that's always free and always on the way in.
--
-- The plaza is paved by server/World (its meadow Texture is cut away under it). The left half,
-- looking from the road at the town, held the Crate Carousel until 2026-12-10, when the crates
-- moved to the hub (HUB_CRATES below); its benches, lamps and planters stay (client/TownSquare).
-- The right half is kept for the teleport pad to other towns (server/World.warp).

local TownSquare = {}

TownSquare.PITCH = 1400 -- server/World.PITCH
-- Grid cells that aren't plots (no town, square or spur): the hub's four diagonal neighbours,
-- kept for the hub to grow into since servers hold 20 players (2026-12-18; server/World.SPARE).
TownSquare.SPARE = { { 1, 1 }, { -1, 1 }, { -1, -1 }, { 1, -1 } }
function TownSquare.spare(gx: number, gz: number): boolean
	for _, c in TownSquare.SPARE do
		if c[1] == gx and c[2] == gz then
			return true
		end
	end
	return false
end
TownSquare.WIDTH = 200 -- along the town's edge
TownSquare.NEAR = 562 -- from the town's middle: just past its furthest land (+-560)...
TownSquare.FAR = 675 -- ...to the road's kerb (PITCH / 2 - (ROAD_W / 2 + KERB))
TownSquare.TOP = -0.3 -- the paving's top (the hub square's)
TownSquare.CRATES = -40 -- the carousel's middle, studs right of the plaza's (so on the left)
TownSquare.PAD = 35 -- the teleport pad's (server/World.warp)
-- The hub's Crate Carousel (Kegan, 2026-12-10: "put the crates at the HUB"): on the -X road's +Z
-- side (world X, Z), the old Snack Shack stall's spot (shared/HubPlaza), across the corner from the Lucky Roll.
TownSquare.HUB_CRATES_X, TownSquare.HUB_CRATES_Z = -124, 54

-- The hub carousel's middle on the paving, facing the fountain.
function TownSquare.hubCrates(): CFrame
	local at = Vector3.new(TownSquare.HUB_CRATES_X, TownSquare.TOP, TownSquare.HUB_CRATES_Z)
	return CFrame.lookAt(at, Vector3.new(0, TownSquare.TOP, 0))
end

-- The way from a town's middle (ox, oz) to the hub, along the grid (as server/World.gate picks
-- its road): dx, dz, one of them 0 and the other +-1.
function TownSquare.toHubXZ(ox: number, oz: number): (number, number)
	if math.abs(ox) < 1 and math.abs(oz) < 1 then
		return 0, 1
	end
	if math.abs(ox) >= math.abs(oz) then
		return -math.sign(ox), 0
	end
	return 0, -math.sign(oz)
end

function TownSquare.toHub(origin: Vector3): Vector3
	local dx, dz = TownSquare.toHubXZ(origin.X, origin.Z)
	return Vector3.new(dx, 0, dz)
end

-- The plaza's middle, at the paving's top, facing the town (LookVector toward its middle; its
-- RightVector is on the right as you stand on the road looking at the town).
function TownSquare.frame(origin: Vector3): CFrame
	local dir = TownSquare.toHub(origin)
	local at = Vector3.new(origin.X, TownSquare.TOP, origin.Z) + dir * ((TownSquare.NEAR + TownSquare.FAR) / 2)
	return CFrame.lookAt(at, at - dir)
end

-- Where things stand on the plaza: the crates and the teleport pad (both on the paving's top).
function TownSquare.slots(origin: Vector3): { crates: CFrame, pad: CFrame }
	local f = TownSquare.frame(origin)
	return { crates = f * CFrame.new(TownSquare.CRATES, 0, 0), pad = f * CFrame.new(TownSquare.PAD, 0, 0) }
end

-- The plaza's footprint as x0, x1, z0, z1 in world studs, for the town whose middle is (ox, oz).
function TownSquare.rectXZ(ox: number, oz: number): (number, number, number, number)
	local dx, dz = TownSquare.toHubXZ(ox, oz)
	local half = TownSquare.WIDTH / 2
	local a, b = TownSquare.NEAR, TownSquare.FAR
	if dx ~= 0 then
		local x0, x1 = ox + dx * a, ox + dx * b
		return math.min(x0, x1), math.max(x0, x1), oz - half, oz + half
	end
	local z0, z1 = oz + dz * a, oz + dz * b
	return ox - half, ox + half, math.min(z0, z1), math.max(z0, z1)
end

function TownSquare.rect(origin: Vector3): (number, number, number, number)
	return TownSquare.rectXZ(origin.X, origin.Z)
end

-- Whether world point (x, z) is on a plaza (with `pad` studs to spare round it), for the roadside
-- trees and bushes to keep off. Plots sit on the PITCH grid; the hub's middle (0, 0) has none.
function TownSquare.covers(x: number, z: number, pad: number?): boolean
	local gx, gz = math.round(x / TownSquare.PITCH), math.round(z / TownSquare.PITCH)
	if (gx == 0 and gz == 0) or TownSquare.spare(gx, gz) then
		return false
	end
	local m = pad or 0
	local x0, x1, z0, z1 = TownSquare.rectXZ(gx * TownSquare.PITCH, gz * TownSquare.PITCH)
	return x >= x0 - m and x <= x1 + m and z >= z0 - m and z <= z1 + m
end

return TownSquare
