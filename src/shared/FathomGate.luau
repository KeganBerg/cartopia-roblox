--!strict
-- The way into Fathom (shared/Fathom): the old Mango Key road tunnel's mouth, in the corner of the
-- Seaport's container yard (shared/Harbour) with containers stacked on its roof, its shutter down
-- since before anyone can remember, and a toll machine beside it that's still switched on. Then the
-- bubbles in the harbour that lead there. Plain arithmetic, so the tests and preview tools can use it.
--
-- Its own frame: v = 0 at the mouth and + into the tunnel, u across, y = 0 the yard's top.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local Fathom = shared("Fathom")
local Harbour = shared("Harbour")
local Kit = shared("IslandKit")
local Metro = shared("Metro")
local F = shared("FathomKit")

local Gate = {}

type Piece = { [string]: any }
type Out = { Piece }

local PI, HALF_PI = math.pi, math.pi / 2
local box, rod, hash = Kit.box, Kit.rod, Kit.hash
local slab = F.slab
local BRASS, BRASS_DARK, VERDIGRIS, GLOW, WARM = F.BRASS, F.BRASS_DARK, F.VERDIGRIS, F.GLOW, F.WARM

-- Where it stands, in the harbour block's frame: the mouth looks west, to the street.
Gate.U, Gate.V = -112, -116
Gate.HALF, Gate.HIGH, Gate.LEN = 7, 12.6, 40 -- the opening's half width and height, how far back it goes
Gate.YAW = Metro.YAW + HALF_PI
Gate.Y = Metro.Y - 0.6 + Harbour.G

function Gate.toWorld(u: number, v: number): (number, number)
	local hu, hv = Metro.harbourBlock()
	return Metro.toWorld(hu + Gate.U + v, hv + Gate.V - u)
end
function Gate.toGate(x: number, z: number): (number, number)
	local hu, hv = Metro.harbourBlock()
	local a, b = Metro.toCity(x, z)
	return hv + Gate.V - b, a - hu - Gate.U
end

Gate.MACHINE = { u = -11, v = -3.4 } -- the toll machine
Gate.REACH = 11 -- how near it has to be to work it
Gate.THROUGH = 13 -- this far in, they're away
Gate.OUT = { u = 0, v = -40 } -- where they're set down coming back, nose to the street

function Gate.atMachine(x: number, z: number, more: number?): boolean
	local u, v = Gate.toGate(x, z)
	return (u - Gate.MACHINE.u) ^ 2 + (v - Gate.MACHINE.v) ^ 2 < (Gate.REACH + (more or 0)) ^ 2
end
-- Whether (x, z) is in at the mouth, far enough to go.
function Gate.inside(x: number, z: number, more: number?): boolean
	local u, v = Gate.toGate(x, z)
	local m = more or 0
	return math.abs(u) < Gate.HALF + m and v > Gate.THROUGH - m and v < Gate.LEN + m
end

-- The bubbles in the harbour, from off the fishing quay to the yard's corner of it (the block's
-- frame), the last one lit from below.
Gate.BUBBLES = { { u = -34, v = 30 }, { u = -30, v = 12 }, { u = -36, v = -6 }, { u = -40, v = -22 }, { u = -48, v = -38 } }

-- ---- Pieces -------------------------------------------------------------------------------------

local WALL, WALL_DARK, TILE = "#8d9692", "#6d7774", "#c9d2c8"

function Gate.pieces(): Out
	local out: Out = {}
	local H, T, L = Gate.HALF, Gate.HIGH, Gate.LEN
	-- The tunnel's own road, let into the yard, its lines worn off, and inside it.
	slab(out, "MouthRoad", -H, H, -9, L, 0.06, 0.5, "#4a5255", "Asphalt")
	for k = 0, 1 do
		slab(out, "MouthDash", -0.25, 0.25, -7 + k * 6, -4 + k * 6, 0.09, 0.1, "#b9bdb6", "SmoothPlastic", { solid = false, lod = "near" })
	end
	for e = -1, 1, 2 do
		slab(out, "MouthKerb", e * H, e * (H + 0.8), -9, 0, 0.5, 1, "#a9aea8", "Concrete", { lod = "near" })
		box(out, "MouthWall", "Block", e * (H + 0.75), T / 2, L / 2, 1.5, T, L, WALL, "Concrete", { lod = "both", solid = true })
		box(out, "MouthTiles", "Block", e * (H - 0.06), T / 2 + 1.6, L / 2 + 0.6, 0.12, T - 3.6, L - 1, TILE, "CeramicTiles", { lod = "near" })
		box(out, "MouthDado", "Block", e * (H - 0.1), 1.8, L / 2 + 0.6, 0.2, 3.4, L - 1, "#2f6a70", "CeramicTiles", { lod = "near" })
		rod(out, "MouthPipe", { e * (H - 0.6), 9.8, 1.4 }, { e * (H - 0.6), 9.8, L - 1 }, 0.5, VERDIGRIS, "Metal", { lod = "near" })
		-- The portal's front: a stone pier each side, a brass porthole lamp on it.
		box(out, "PortalPier", "Block", e * (H + 1.1), T / 2 + 0.6, -0.6, 2.4, T + 1.2, 1.8, "#a9aea8", "Limestone", { lod = "both", solid = true })
		box(out, "PortalFoot", "Block", e * (H + 1.1), 0.8, -0.7, 2.8, 1.6, 2.2, WALL_DARK, "Limestone", { lod = "near", solid = true })
		local rim = box(out, "PortLampRim", "Cylinder", e * (H + 1.1), 8.6, -1.6, 0.4, 1.9, 1.9, BRASS, "Metal", { lod = "near" })
		rim.ry = HALF_PI
		local lamp = box(out, "PortLamp", "Cylinder", e * (H + 1.1), 8.6, -1.7, 0.4, 1.3, 1.3, if e < 0 then GLOW else "#48575a", if e < 0 then "Neon" else "SmoothPlastic", { lod = "near", light = if e < 0 then { range = 16, brightness = 0.9, colour = GLOW } else nil })
		lamp.ry = HALF_PI
		-- (Moss up the piers' feet.)
		box(out, "PortalMoss", "Egg", e * (H + 1.2), 0.5, -1.7, 2.6, 1.6, 1, "#5f7a4a", "Grass", { lod = "near" })
	end
	-- Its head, the tunnel's old name across it, and the year it opened.
	box(out, "PortalHead", "Block", 0, T + 1.7, -0.6, H * 2 + 5, 3.4, 1.8, "#a9aea8", "Limestone", { lod = "both", solid = true })
	box(out, "PortalCap", "Block", 0, T + 3.6, -0.7, H * 2 + 6, 0.5, 2.4, WALL_DARK, "Limestone", { lod = "both" })
	box(out, "FadedSignRim", "Block", 0, T + 1.7, -1.56, 15.4, 2.7, 0.2, BRASS_DARK, "Metal", { lod = "near" })
	box(out, "FadedSign", "Block", 0, T + 1.7, -1.72, 14.8, 2.2, 0.2, "#4f7a78", "Metal", { lod = "both", text = "MANGO KEY TUNNEL", tc = "#b9cdbf", ts = "none", noFrame = true, dressed = true })
	for k = 0, 4 do
		-- (Paint gone in patches along the sign's edges.)
		box(out, "SignRust", "Block", -6.6 + k * 3.1 + hash(k, 2), T + 1.7 + (if k % 2 == 0 then 0.98 else -0.98), -1.83, 0.8 + hash(k, 5), 0.22, 0.03, "#7a5238", "SmoothPlastic", { lod = "fine" })
	end
	slab(out, "MouthRoof", -H - 1.5, H + 1.5, 0.3, L, T + 1.4, 1.4, WALL, "Concrete")
	box(out, "MouthBack", "Block", 0, T / 2, L - 0.45, H * 2, T, 0.8, "#05090b", "SmoothPlastic", { lod = "both", solid = true })
	box(out, "MouthDark", "Block", 0, T / 2, 22, H * 2 - 0.3, T - 0.2, 0.2, "#05090b", "SmoothPlastic", { lod = "near" })
	box(out, "MouthLamp", "Block", 0, T - 0.2, 6, 1.2, 0.3, 4, WARM, "Neon", { lod = "near", light = { range = 18, brightness = 0.9, colour = WARM } })
	-- The containers stacked on it, which is why nobody's noticed.
	local top = T + 1.4
	Harbour.container(out, -4.2, top, 20.5, 0, 3, false)
	Harbour.container(out, 4.2, top, 20.5, 0, 8, false)
	Harbour.container(out, -4.2, top + Harbour.BOX.H, 20.5, 0, 14, false)
	-- The toll machine: a round-topped brass and teal booth, lit, humming away to itself.
	local M = Gate.MACHINE
	local u, v = M.u, M.v
	box(out, "TollStep", "Block", u, 0.25, v, 4.4, 0.5, 3.6, WALL_DARK, "Concrete", { lod = "near", solid = true })
	box(out, "TollBody", "Block", u, 3.4, v + 0.2, 3.2, 5.8, 2.2, "#2f7a7a", "Metal", { lod = "both", solid = true })
	local crown = box(out, "TollCrown", "Cylinder", u, 6.3, v + 0.2, 2.2, 3.2, 3.2, "#2f7a7a", "Metal", { lod = "both" })
	crown.ry = HALF_PI
	for e = -1, 1, 2 do
		box(out, "TollEdge", "Block", u + e * 1.56, 3.4, v - 0.9, 0.24, 5.8, 0.24, BRASS, "Metal", { lod = "near" })
	end
	box(out, "TollBand", "Block", u, 0.8, v + 0.2, 3.4, 0.4, 2.4, BRASS, "Metal", { lod = "near" })
	box(out, "TollBand", "Block", u, 5.1, v + 0.2, 3.4, 0.2, 2.4, BRASS, "Metal", { lod = "near" })
	box(out, "TollSign", "Block", u, 6.2, v - 0.98, 2.5, 1.2, 0.16, "#123c44", "Metal", { lod = "near", text = "TOLL", tc = "#ffe9a8", ts = "none", noFrame = true, dressed = true, glow = true })
	-- (The slot in its brass plate, a token's shape round it, a tray under and a lamp that's still on.)
	box(out, "TollPlate", "Block", u, 3.7, v - 0.96, 1.9, 1.9, 0.14, BRASS, "Metal", { lod = "near" })
	local ring = box(out, "TollRing", "Cylinder", u, 3.8, v - 1.06, 0.1, 1.3, 1.3, BRASS_DARK, "Metal", { lod = "near" })
	ring.ry = HALF_PI
	box(out, "TollSlot", "Block", u, 3.8, v - 1.13, 0.16, 0.86, 0.06, "#0a0c0d", "SmoothPlastic", { lod = "near" })
	box(out, "TollPrice", "Block", u, 2.2, v - 0.98, 2.2, 0.8, 0.12, "#ece4cc", "SmoothPlastic", { lod = "near", text = "1 TOKEN", tc = "#174a54", ts = "none", noFrame = true, dressed = true })
	box(out, "TollTray", "Block", u, 1.3, v - 1.1, 1.4, 0.3, 0.5, BRASS_DARK, "Metal", { lod = "near" })
	box(out, "TollLamp", "Ball", u, 8.2, v + 0.2, 0.9, 0.9, 0.9, GLOW, "Neon", { lod = "both", light = { range = 20, brightness = 1.3, colour = GLOW } })
	box(out, "TollLampCup", "Cylinder", u, 7.86, v + 0.2, 0.3, 1.1, 1.1, BRASS, "Metal", { lod = "near" }).rz = HALF_PI
	-- (Wet round the machine: something's been coming up through the drain.)
	F.disc(out, "Puddle", u - 1.4, v - 4.2, 1.8, 0.1, 0.1, "#2b434b", "SmoothPlastic", { solid = false, lod = "near", t = 0.35 })
	return out
end

-- The shutter across the mouth, shut: client/Fathom lifts it (LIFT) for whoever's paid.
Gate.LIFT = Gate.HIGH - 1
function Gate.shutter(): Out
	local out: Out = {}
	local n = 12
	local each = Gate.HIGH / n
	for i = 0, n - 1 do
		box(out, "ShutterSlat", "Block", 0, (i + 0.5) * each, 0.7, Gate.HALF * 2 - 0.1, each - 0.06, if i % 2 == 0 then 0.5 else 0.4, if hash(i, 3) < 0.3 then "#6f6a58" else "#7b8a86", "Metal", { lod = "both", solid = true })
	end
	box(out, "ShutterBar", "Block", 0, 0.3, 0.5, Gate.HALF * 2 - 0.1, 0.6, 0.9, "#c9a227", "Metal", { lod = "both", solid = true })
	return out
end

-- The brass token, flat on its face toward -v: a seahorse-green ring, and what it's for.
function Gate.token(): Out
	local out: Out = {}
	local function round(n: string, v: number, r: number, thick: number, c: string, m: string)
		box(out, n, "Cylinder", 0, 0, v, thick, r * 2, r * 2, c, m, { lod = "both" }).ry = HALF_PI
	end
	round("TokenEdge", 0, 1, 0.24, BRASS, "Metal")
	round("TokenRing", 0, 0.84, 0.28, VERDIGRIS, "Metal")
	round("TokenFace", 0, 0.74, 0.32, "#d9a84e", "Metal")
	for e = -1, 1, 2 do
		box(out, "TokenWord", "Block", 0, 0, e * 0.17, 1.3, 0.5, 0.04, "#000000", "SmoothPlastic", { lod = "both", t = 1, text = "FATHOM", tc = "#6b4a1c", ts = "none", noFrame = true, dressed = true }).ry = if e < 0 then 0 else PI
	end
	return out
end

-- What client/Farmland builds: nothing at all until the secret's open.
function Gate.spots(): { Piece }
	if not Fathom.OPEN then
		return {}
	end
	return Gate.all()
end
function Gate.all(): { Piece }
	local x, z = Gate.toWorld(0, 0)
	return { { x = x, y = Gate.Y + 0.6, z = z, yaw = Gate.YAW, make = Gate.pieces, close = 230, kind = "mouth", tag = "fathom:mouth" } }
end

return Gate
