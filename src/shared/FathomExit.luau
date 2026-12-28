--!strict
-- Where Fathom's tunnel comes up (shared/Fathom, FathomEscape): a road tunnel's mouth in a dune on
-- Mango Key's beach, just off the Coast Road between Turtle Beach and the Sea Stacks, its shutter
-- down till someone's come up it. From then on it's their way back down.
--
-- Its own frame: v = 0 at the mouth and + into the dune, u across, y = 0 its road. The mouth looks
-- along the beach. Plain arithmetic, so the tests and preview tools can use it.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local Fathom = shared("Fathom")
local Island = shared("Island")
local Kit = shared("IslandKit")
local F = shared("FathomKit")

local Exit = {}

type Piece = { [string]: any }
type Out = { Piece }
local PI, HALF_PI = math.pi, math.pi / 2
local box, rod, post, hash = Kit.box, Kit.rod, Kit.post, Kit.hash

Exit.F, Exit.OUTWARD = 0.197, 66 -- how far round the Coast Road, how far out from its middle
Exit.HALF, Exit.HIGH, Exit.LEN = 9, 13, 36
Exit.THROUGH = 14 -- this far in, they're on the way down
local X, Z, Y, YAW
do
	local R = Island.roadFrame(Exit.F)
	X, Z = Island.frameWorld(R, 0, Exit.OUTWARD)
	-- (Into the dune is along the road, the way the frame's own x goes.)
	YAW = math.atan2(R.nx, R.nz) + HALF_PI
	Y = 0
end
Exit.YAW = YAW
function Exit.toWorld(u: number, v: number): (number, number)
	local c, s = math.cos(YAW), math.sin(YAW)
	return X + u * c + v * s, Z - u * s + v * c
end
function Exit.toExit(x: number, z: number): (number, number)
	local c, s = math.cos(YAW), math.sin(YAW)
	local dx, dz = x - X, z - Z
	return dx * c - dz * s, dx * s + dz * c
end
do
	-- (Its road a little over the highest sand it crosses.)
	local top = -math.huge
	for _, v in { -8, 0, 8 } do
		for u = -9, 9, 3 do
			local x, z = Exit.toWorld(u, v)
			top = math.max(top, Island.sample(x, z).h)
		end
	end
	Y = top + 0.15
end
Exit.Y = Y
Exit.OUT = { u = 0, v = -30 } -- where they come out, nose along the beach
function Exit.inside(x: number, z: number, more: number?): boolean
	local u, v = Exit.toExit(x, z)
	local m = more or 0
	return math.abs(u) < Exit.HALF + m and v > Exit.THROUGH - m and v < Exit.LEN + m
end
-- Its road out over the sand, where nothing small grows either (shared/IslandCover).
function Exit.road(x: number, z: number, margin: number?): boolean
	local u, v = Exit.toExit(x, z)
	local m = margin or 0
	return math.abs(u) < Exit.HALF + 2.5 + m and v > -21 - m and v < Exit.LEN + m
end
-- What the island's own palms and bushes keep clear of.
function Exit.near(x: number, z: number, margin: number?): boolean
	local u, v = Exit.toExit(x, z)
	local m = margin or 0
	return math.abs(u) < 38 + m and v > -44 - m and v < Exit.LEN + 16 + m
end

local STONE, STONE_DARK, TILE = "#d9cfb4", "#b3a888", "#dfe6dc"
function Exit.pieces(): Out
	local out: Out = {}
	local H, T, L = Exit.HALF, Exit.HIGH, Exit.LEN
	-- The road out: down off its slab on to the sand.
	F.slab(out, "ExitRoad", -H, H, -9, L, 0, 6, "#5b666a", "Asphalt")
	local lip = box(out, "ExitRamp", "Block", 0, -0.86, -13.2, H * 2, 1, 9, "#5b666a", "Asphalt", { lod = "both", solid = true })
	lip.rx = -0.08
	for k = 0, 2 do
		F.slab(out, "ExitDash", -0.3, 0.3, -8 + k * 7, -4 + k * 7, 0.03, 0.1, "#eef2ee", "SmoothPlastic", { solid = false, lod = "near" })
	end
	for e = -1, 1, 2 do
		F.slab(out, "ExitKerb", e * H, e * (H + 0.9), -9, 0, 0.6, 5, STONE, "Limestone")
		box(out, "ExitWall", "Block", e * (H + 0.75), T / 2 - 1, L / 2, 1.5, T + 2, L, STONE_DARK, "Concrete", { lod = "both", solid = true })
		box(out, "ExitTiles", "Block", e * (H - 0.06), T / 2 + 1.6, L / 2 + 0.6, 0.12, T - 3.6, L - 1, TILE, "CeramicTiles", { lod = "near" })
		box(out, "ExitDado", "Block", e * (H - 0.1), 1.8, L / 2 + 0.6, 0.2, 3.4, L - 1, "#2f6a70", "CeramicTiles", { lod = "near" })
		box(out, "ExitBand", "Block", e * (H - 0.12), 3.6, L / 2 + 0.6, 0.24, 0.4, L - 1, F.BRASS, "Metal", { lod = "near" })
		-- A pier each side with a brass porthole lamp, and wing walls stepping down into the dune.
		box(out, "ExitPier", "Block", e * (H + 1.4), T / 2 - 0.6, -0.7, 3.2, T + 3.6, 2.6, STONE, "Limestone", { lod = "both", solid = true })
		box(out, "ExitPierFoot", "Block", e * (H + 1.4), 0.4, -0.8, 3.8, 2.6, 3.2, STONE_DARK, "Limestone", { lod = "both", solid = true })
		local rim = box(out, "ExitLampRim", "Cylinder", e * (H + 1.4), 9, -2.1, 0.5, 2.3, 2.3, F.BRASS, "Metal", { lod = "near" })
		rim.ry = HALF_PI
		local lamp = box(out, "ExitLamp", "Cylinder", e * (H + 1.4), 9, -2.25, 0.5, 1.6, 1.6, F.WARM, "Neon", { lod = "both", light = { range = 20, brightness = 1, colour = F.WARM } })
		lamp.ry = HALF_PI
		for k = 0, 2 do
			box(out, "ExitWing", "Block", e * (H + 5 + k * 3.8), 4.2 - k * 1.7, 0.4 + k * 0.5, 4, 11 - k * 3, 1.8, STONE, "Limestone", { lod = "both", solid = true })
			box(out, "ExitWingCap", "Block", e * (H + 5 + k * 3.8), 9.9 - k * 3.2, 0.4 + k * 0.5, 4.3, 0.5, 2.3, STONE_DARK, "Limestone", { lod = "near" })
		end
	end
	box(out, "ExitHead", "Block", 0, T + 2, -0.7, H * 2 + 6, 4.4, 2.6, STONE, "Limestone", { lod = "both", solid = true })
	box(out, "ExitCap", "Block", 0, T + 4.5, -0.8, H * 2 + 7.2, 0.7, 3.2, STONE_DARK, "Limestone", { lod = "both" })
	box(out, "ExitSignRim", "Block", 0, T + 2, -2.1, 19, 3.3, 0.2, F.BRASS, "Metal", { lod = "both" })
	box(out, "ExitSign", "Block", 0, T + 2, -2.28, 18.4, 2.7, 0.2, "#174a54", "Metal", { lod = "both", text = "VELORA TUNNEL", tc = "#ffe9a8", ts = "none", noFrame = true, dressed = true, glow = true })
	F.star(out, H + 8.8, 6.95, 0.9, 2101, 1)
	F.slab(out, "ExitRoof", -H - 1.5, H + 1.5, 0.3, L, T + 1.4, 1.4, STONE_DARK, "Concrete")
	box(out, "ExitBack", "Block", 0, T / 2, L - 0.45, H * 2, T, 0.8, "#05090b", "SmoothPlastic", { lod = "both", solid = true })
	box(out, "ExitDark", "Block", 0, T / 2, 24, H * 2 - 0.3, T - 0.2, 0.2, "#05090b", "SmoothPlastic", { lod = "near" })
	box(out, "ExitTubeLamp", "Block", 0, T - 0.2, 7, 1.2, 0.3, 5, F.WARM, "Neon", { lod = "near", light = { range = 20, brightness = 1, colour = F.WARM } })
	-- The dune over it, marram grass and a palm or two of its own.
	-- (All of it clear of the bore: beside its walls, and on top of its roof.)
	for k = 0, 11 do
		local e = if k % 2 == 0 then -1 else 1
		local q = math.floor(k / 2)
		local r = 21 + 6 * hash(k, 71)
		box(out, "ExitDune", "Egg", e * (H + 1.6 + r / 2), 1.4, 10.5 + q * 6.4, r, 25 - math.abs(q - 1) * 1.6, 18, if q % 2 == 0 then "#e8d7a4" else "#efe0b4", "Sand", { lod = "both" })
		-- (Filling in between the slope and the roof.)
		box(out, "ExitFill", "Block", e * (H + 4.4), 6.4, 4.2 + q * 6.2, 5.6, 15.6 - q * 0.02, 6.24, "#e8d7a4", "Sand", { lod = "both", solid = true })
	end
	-- (Sand on its roof, for the crest to sit in.)
	F.slab(out, "ExitFill", -H - 5.6, H + 5.6, 1.4, L - 0.3, T + 3.5, 2.05, "#e8d7a4", "Sand", { solid = false, lod = "both" })
	for k = 0, 9 do
		local e = if k % 2 == 0 then -1 else 1
		local q = math.floor(k / 2)
		box(out, "ExitDune", "Egg", e * (4.6 + 1.6 * hash(k, 74)), T + 3.6 + 1.2 * hash(k, 75), 9 + q * 7.2, 20, 5.2 + 2.4 * hash(k, 75), 16, if (k + q) % 2 == 0 then "#efe0b4" else "#e8d7a4", "Sand", { lod = "both" })
	end
	box(out, "ExitDune", "Egg", 0, 1, L + 10.6, 46, 29, 22, "#e8d7a4", "Sand", { lod = "both" })
	for k = 0, 21 do
		local u, v = (hash(k, 81) - 0.5) * 24, 7 + 28 * hash(k, 82)
		-- (Rooted in whichever dune's highest there.)
		local y = T + 2.8
		for _, d in out do
			if d.n == "ExitDune" then
				local k2 = 1 - ((u - d.u) / (d.w / 2)) ^ 2 - ((v - d.v) / (d.d / 2)) ^ 2
				y = if k2 > 0 then math.max(y, d.y + d.h / 2 * math.sqrt(k2)) else y
			end
		end
		for q = 0, 4 do
			local an = q * 1.26 + k
			rod(out, "DuneGrass", { u, y - 0.6, v }, { u + math.sin(an) * 1.3, y + 1.9 + hash(k, q), v + math.cos(an) * 1.3 }, 0.26, if q % 2 == 0 then "#8fae5a" else "#a9bf6a", "SmoothPlastic", { lod = "near" })
		end
	end
	return out
end
-- A sign by the Coast Road for it, in the same frame: u runs up to the road.
function Exit.board(): Out
	local out: Out = {}
	for s = -1, 1, 2 do
		post(out, "ExitBoardPost", 0, -2, s * 6, 12.4, 0.7, "#8a6b45", "Wood", { lod = "both", solid = true })
	end
	local b = box(out, "ExitBoard", "Block", -0.1, 8, 0, 14, 3, 0.5, "#174a54", "Wood", { lod = "both", text = "VELORA TUNNEL", tc = "#ffe9a8", ts = "none", noFrame = true, dressed = true, both = true })
	b.ry = HALF_PI
	return out
end

-- The shutter, down (client/FathomEscape rolls it up for whoever's come through).
Exit.LIFT = Exit.HIGH - 1
function Exit.shutter(): Out
	local out: Out = {}
	local n = 12
	local each = Exit.HIGH / n
	for i = 0, n - 1 do
		box(out, "ShutterSlat", "Block", 0, (i + 0.5) * each, 0.9, Exit.HALF * 2 - 0.1, each - 0.06, if i % 2 == 0 then 0.5 else 0.4, if hash(i, 5) < 0.3 then "#86806a" else "#93a29c", "Metal", { lod = "both", solid = true })
	end
	box(out, "ShutterBar", "Block", 0, 0.3, 0.7, Exit.HALF * 2 - 0.1, 0.6, 0.9, "#f2b233", "Metal", { lod = "both", solid = true })
	return out
end

function Exit.spots(): { Piece }
	return if Fathom.OPEN then Exit.all() else {}
end
function Exit.all(): { Piece }
	local x, z = Exit.toWorld(0, 0)
	local bx, bz = Exit.toWorld(Exit.OUTWARD - Island.ROAD_HALF - 5, -16)
	return {
		{ x = x, y = Y + 0.6, z = z, yaw = YAW, make = Exit.pieces, close = 260, kind = "exit", tag = "fathom:exit" },
		{ x = bx, y = Island.sample(bx, bz).h + 0.6, z = bz, yaw = YAW, make = Exit.board, kind = "exitboard" },
	}
end

return Exit
