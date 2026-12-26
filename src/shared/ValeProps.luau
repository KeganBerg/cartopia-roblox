--!strict
-- The Comet Vault's loose things (shared/Vale), the ones that change as you go, for client/Vale to
-- draw and move: the five ski pins, Devil's Drop's gold flags, the mark under the lake's ice, the
-- ridge's wind flags, the cellar's door, the vault's ice, lever and curtain, the falling ice.
-- Piece lists in shared/IslandKit's shape, each round its own middle, so the preview and check
-- tools draw them as the game does.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Kit = shared("IslandKit")
local Vale = shared("Vale")

local Props = {}

type Piece = { [string]: any }
type Out = { Piece }

local HALF_PI = math.pi / 2
local box, post, rod = Kit.box, Kit.post, Kit.rod
local hash = Kit.hash
local GOLD, BRASS, IRON = "#ffc62e", "#c9a227", "#2a3036"
local ICE = { "#bfe6f7", "#a4d8f0", "#8fd0ec" }

-- A round plate facing -v (and v): `out` toward -v from the middle.
local function disc(o: Out, n: string, u: number, y: number, out: number, thick: number, dia: number, c: string, m: string?): Piece
	return box(o, n, "Cylinder", u, y, -out, thick, dia, dia, c, m or "Metal", { lod = "near", ry = HALF_PI })
end

-- One of Augustin Vale's ski pins, an enamel badge with its height on a brass plate, k times the
-- size of the ones out on the mountain (about 2.6 studs across).
function Props.pin(id: string, k: number?): Out
	local out: Out = {}
	local q = Vale.PINS[id]
	disc(out, "PinRim", 0, 0.35, 0, 0.3, 2.6, GOLD)
	for i = 0, 15 do
		local a = i / 16 * math.pi * 2
		box(out, "PinBead", "Ball", math.cos(a) * 1.18, 0.35 + math.sin(a) * 1.18, -0.16, 0.16, 0.16, 0.16, "#ffe28a", "Metal", { lod = "near" })
	end
	disc(out, "PinFace", 0, 0.35, 0.08, 0.3, 2.14, q.colour, "SmoothPlastic")
	-- What each one's for, in enamel.
	local z = -0.27
	local function art(n: string, s: string, u: number, y: number, w: number, h: number, c: string, rz: number?, m: string?)
		box(out, n, s, u, 0.35 + y, z, w, h, 0.1, c, m or "SmoothPlastic", { lod = "near", rz = rz })
	end
	if id == "lake" then
		for i = 0, 2 do
			art("PinFlake", "Block", 0, 0.05, 0.2, 1.5, "#17457a", i * math.pi / 3)
		end
		for i = 0, 5 do
			local a = i * math.pi / 3 + math.pi / 6
			art("PinFlakeTip", "Ball", math.sin(a) * 0.62, 0.05 + math.cos(a) * 0.62, 0.26, 0.26, "#17457a")
		end
	elseif id == "steam" then
		art("PinPool", "Ball", 0, -0.42, 1.5, 0.5, "#2aa7b8")
		for i = -1, 1 do
			art("PinSteam", "Ball", i * 0.42, 0.1 + 0.12 * (1 - math.abs(i)), 0.2, 0.66, "#ffffff", 0.25)
			art("PinSteam", "Ball", i * 0.42 + 0.06, 0.52 + 0.12 * (1 - math.abs(i)), 0.18, 0.4, "#ffffff", -0.35)
		end
	elseif id == "line" then
		art("PinCable", "Block", 0, 0.52, 1.7, 0.08, "#2a3036", 0.16)
		art("PinHanger", "Block", 0, 0.3, 0.1, 0.44, "#2a3036")
		art("PinCabin", "Block", 0, -0.22, 1.05, 0.72, "#fff4dc")
		for i = -1, 1 do
			art("PinWindow", "Block", i * 0.32, -0.12, 0.24, 0.3, "#24405e")
			out[#out].v = z - 0.03
		end
	elseif id == "drop" then
		art("PinPole", "Block", -0.32, -0.02, 0.12, 1.4, "#5a3a22")
		art("PinFlag", "Block", 0.14, 0.36, 0.8, 0.52, "#c8322b")
		art("PinSlope", "Block", 0.1, -0.68, 1.35, 0.16, "#ffffff", -0.28)
	else
		art("PinPeak", "Block", 0, -0.1, 0.98, 0.98, "#4a6076", math.pi / 4)
		art("PinPeakSnow", "Block", 0, 0.37, 0.38, 0.38, "#ffffff", math.pi / 4)
		out[#out].v = z - 0.03
		art("PinFoot", "Block", 0, -0.68, 1.3, 0.36, q.colour)
		out[#out].v = z - 0.03
	end
	box(out, "PinPlate", "Block", 0, -1.28, -0.1, 2.3, 0.72, 0.24, BRASS, "Metal", { lod = "near", text = `{q.height} M`, tc = "#2a1c10", ts = "none", font = "LuckiestGuy", dressed = true, noFrame = true })
	if k and k ~= 1 then
		for _, p in out do
			for _, f in { "u", "y", "v", "w", "h", "d" } do
				p[f] *= k
			end
		end
	end
	return out
end

-- A gold flag on the run, its pole's foot at (0, 0, 0): gold until it's been skied past, then green.
function Props.flag(done: boolean?): Out
	local out: Out = {}
	post(out, "GoldFlagPole", 0, -1, 0, 9, 0.3, "#5a3a22", "Wood", { lod = "near" })
	box(out, "GoldFlagKnob", "Ball", 0, 8.15, 0, 0.55, 0.55, 0.55, "#ffe28a", "Metal", { lod = "near" })
	local c, d = if done then "#41c463" else "#e0a010", if done then "#2f9a4b" else "#c98a0c"
	for i = 0, 3 do
		box(out, "GoldFlagCloth", "Block", 0.6 + i * 0.86, 6.7 - i * 0.05, 0.16 * math.sin(i * 1.5), 0.92, 2.1 - i * 0.16, 0.1, if i % 2 == 0 then c else d, if done then "Fabric" else "Neon", { lod = "near", ry = 0.3 * math.cos(i * 1.5), lamp = if done then nil else GOLD })
	end
	box(out, "GoldFlagSnow", "Ball", 0, 0.05, 0, 1.7, 0.6, 1.5, "#f4f7fa", "Snow", { lod = "near" })
	return out
end

-- The mark under the lake's ice: a ring and a snowflake of light, a dark hollow under it.
function Props.mark(): Out
	local out: Out = {}
	local c = "#7ff0ff"
	local n = 20
	for i = 0, n - 1 do
		local a = i / n * math.pi * 2
		box(out, "MarkRing", "Block", math.cos(a) * 4.2, 0.06, math.sin(a) * 4.2, 1.36, 0.06, 0.26, c, "Neon", { lod = "near", t = 0.25, ry = -a + HALF_PI })
	end
	for i = 0, 2 do
		box(out, "MarkFlake", "Block", 0, 0.06, 0, 6.4, 0.06, 0.26, c, "Neon", { lod = "near", t = 0.25, ry = i * math.pi / 3 })
	end
	for i = 0, 5 do
		local a = i * math.pi / 3
		for _, e in { -1, 1 } do
			local x, z = math.cos(a) * 2.35, -math.sin(a) * 2.35
			box(out, "MarkBarb", "Block", x + math.cos(a + e * 0.8) * 0.45, 0.06, z - math.sin(a + e * 0.8) * 0.45, 0.95, 0.06, 0.2, c, "Neon", { lod = "near", t = 0.25, ry = a + e * 0.8 })
		end
	end
	box(out, "MarkGlow", "Cylinder", 0, 0.03, 0, 0.05, 9.4, 9.4, "#1f7fa8", "Neon", { lod = "near", t = 0.8, rz = HALF_PI, light = { range = 24, brightness = 1.6, colour = c } })
	return out
end

-- A torn red wind flag on its pole's head (0, 0, 0), flying along +u.
function Props.streamer(): Out
	local out: Out = {}
	for i = 0, 3 do
		box(out, "WindFlag", "Block", 0.5 + i * 0.78, -0.06 * i, 0.12 * math.sin(i * 1.8), 0.84, 0.9 - 0.14 * i, 0.08, if i % 2 == 0 then "#d8412f" else "#b9321f", "Fabric", { lod = "near", ry = 0.26 * math.cos(i * 1.8) })
	end
	return out
end
-- (The ridge's own pole for one.)
function Props.pole(): Out
	local out: Out = {}
	post(out, "WindPole", 0, -0.6, 0, 6, 0.24, "#4d3221", "Wood", { lod = "near" })
	box(out, "WindPoleKnob", "Ball", 0, 5.45, 0, 0.4, 0.4, 0.4, BRASS, "Metal", { lod = "near" })
	return out
end

-- The wine cellar's door in the ballroom, round its hinge's foot (it opens about v's side): the leaf.
function Props.cellarDoor(): Out
	local out: Out = {}
	box(out, "CellarLeaf", "Block", 3.05, 4.7, 0, 6, 9.3, 0.36, "#5a3a24", "WoodPlanks", { lod = "near" })
	for _, y in { 1.6, 4.9, 8 } do
		box(out, "LeafBand", "Block", 3.05, y, -0.22, 6, 0.44, 0.12, IRON, "Metal", { lod = "near" })
		for i = 0, 3 do
			box(out, "LeafStud", "Ball", 0.8 + i * 1.5, y, -0.3, 0.26, 0.26, 0.26, "#5b636b", "Metal", { lod = "near" })
		end
	end
	disc(out, "LeafRing", 5.2, 4.4, 0.36, 0.14, 0.9, BRASS)
	disc(out, "LeafRingHole", 5.2, 4.4, 0.4, 0.14, 0.56, "#3d2616")
	return out
end

-- The lever's arm on its quadrant, round its pivot, standing straight up.
function Props.leverArm(): Out
	local out: Out = {}
	rod(out, "LeverArm", { 0.3, 0, 0 }, { 0.3, 3, 0 }, 0.26, "#aab4bd", "Metal", { lod = "near" })
	rod(out, "LeverGrip", { 0.3, 2.5, 0 }, { 0.3, 3.7, 0 }, 0.44, "#c8322b", "SmoothPlastic", { lod = "near" })
	box(out, "LeverHub", "Cylinder", 0.3, 0, 0, 0.5, 0.8, 0.8, "#5b636b", "Metal", { lod = "near" })
	return out
end

-- The ice the Comet stands in, its nose along +u, its wheels at y 0: a clear block, cracked and
-- jagged round its foot and top.
function Props.block(): Out
	local out: Out = {}
	box(out, "CometIce", "Block", 0, 3.7, 0, 29, 7.4, 13, "#a9dcf6", "Glass", { lod = "both", t = 0.5, solid = true })
	-- (Rough ice along its edges, or in the vault's light the clear block hardly shows.)
	local function edge(x: number, y: number, z: number, dx: number, dy: number, dz: number, seed: number)
		local len = 2 * (dx + dy + dz)
		local n = math.max(2, math.floor(len / 3))
		for i = 0, n - 1 do
			local t = (i + 0.5) / n * 2 - 1
			local function thick(k: number, along: number): number
				return if along > 0 then len / n + 0.5 else 0.5 + 0.9 * hash(seed * 31 + i, k)
			end
			box(out, "IceEdge", "Block", x + dx * t, y + dy * t, z + dz * t, thick(231, dx), thick(232, dy), thick(233, dz), if hash(seed * 31 + i, 234) < 0.5 then "#e4f5fd" else "#c4e8f8", "Ice", { lod = "near", t = 0.15, rx = 0.3 * (hash(seed + i, 235) - 0.5), ry = 0.24 * (hash(seed + i, 236) - 0.5), rz = 0.24 * (hash(seed + i, 237) - 0.5) })
		end
	end
	for a = -1, 1, 2 do
		for b = -1, 1, 2 do
			local seed = a * 2 + b + 5
			if a > 0 then
				edge(0, 7.2, b * 6.3, 14, 0, 0, seed)
				edge(b * 14.2, 7.2, 0, 0, 0, 6, seed + 11)
			end
			edge(a * 14.2, 3.6, b * 6.3, 0, 3.5, 0, seed + 23)
		end
	end
	box(out, "CometIceCrown", "Block", -1, 7.6, 0.4, 23, 1.3, 9.6, "#d9f3ff", "Glass", { lod = "near", t = 0.55, ry = 0.05, rz = 0.02 })
	for i = 0, 27 do
		local a = i / 28 * math.pi * 2
		local x, z = math.clamp(math.cos(a) * 20, -14.6, 14.6), math.clamp(math.sin(a) * 10, -6.6, 6.6)
		local h = 1.6 + 3.2 * hash(i, 201)
		box(out, "IceShard", "Block", x, h * 0.42, z, 1.7 + hash(i, 202), h, 1.5 + hash(i, 203), ICE[i % 3 + 1], "Ice", { lod = "near", t = 0.12, ry = a, rz = 0.35 * (hash(i, 204) - 0.5) - math.cos(a) * 0.3, rx = math.sin(a) * 0.3 })
	end
	for i = 0, 5 do
		box(out, "IceCrack", "Block", -11 + i * 4.4, 3.6, -6.55, 0.08, 5.4 - 2 * hash(i, 205), 0.06, "#ffffff", "SmoothPlastic", { lod = "near", t = 0.25, rz = 0.9 * (hash(i, 206) - 0.5) })
		box(out, "IceCrack", "Block", -11 + i * 4.4, 3.6, 6.55, 0.08, 5.4 - 2 * hash(i, 207), 0.06, "#ffffff", "SmoothPlastic", { lod = "near", t = 0.25, rz = 0.9 * (hash(i, 208) - 0.5) })
	end
	return out
end

-- The frozen curtain over the tunnel's mouth, facing -u, its foot at the middle: 28 across, 18 up.
function Props.curtain(): Out
	local out: Out = {}
	for i = 0, 13 do
		local z = -13 + i * 2
		local h = 18.6 - 1.6 * hash(i, 211)
		box(out, "CurtainFold", "Cylinder", 0.5 * math.sin(i * 1.7), h / 2, z, h, 2.5, 2.5, ICE[i % 3 + 1], "Ice", { lod = "both", rz = HALF_PI, t = 0.14, solid = true })
	end
	for i = 0, 6 do
		box(out, "CurtainRib", "Cylinder", -1.1 + 0.3 * math.sin(i), 9.2, -12 + i * 4, 18, 1.1, 1.1, "#dff5ff", "Ice", { lod = "near", rz = HALF_PI, t = 0.05 })
		box(out, "CurtainFoot", "Ball", -1.2, 0.3, -12.4 + i * 4.1, 3, 2, 3.4, "#f4f7fa", "Snow", { lod = "near" })
	end
	return out
end

-- A block of the tunnel's roof, `size` across, its foot at the middle.
function Props.fall(size: number, seed: number): Out
	local out: Out = {}
	local s = size
	box(out, "FallIce", "Block", 0, s * 0.36, 0, s, s * 0.8, s * 0.86, ICE[seed % 3 + 1], "Glacier", { lod = "both", solid = true, rz = 0.12 * (hash(seed, 221) - 0.5), ry = 0.5 * hash(seed, 222) })
	box(out, "FallIce", "Block", s * 0.16, s * 0.8, s * 0.05, s * 0.62, s * 0.5, s * 0.6, ICE[(seed + 1) % 3 + 1], "Glacier", { lod = "near", rz = 0.5 * (hash(seed, 223) - 0.5), ry = 1.2 * hash(seed, 224) })
	for i = 0, 6 do
		local a = i / 7 * math.pi * 2
		local r = 0.16 + 0.14 * hash(seed + i, 225)
		box(out, "FallShard", "Block", math.cos(a) * s * 0.62, s * r * 0.4, math.sin(a) * s * 0.58, s * r, s * r, s * r * 1.2, ICE[i % 3 + 1], "Ice", { lod = "near", ry = a * 2, rz = 0.6 * hash(seed + i, 226) })
	end
	return out
end

-- Each thing as a spot, for the preview and check tools.
function Props.spots(): { any }
	local out = {}
	local function add(kind: string, make: () -> Out)
		table.insert(out, { x = 0, y = 0.6, z = 0, yaw = 0, kind = kind, make = make })
	end
	for _, id in Vale.ORDER do
		add(`pin{id}`, function()
			return Props.pin(id)
		end)
		add(`socket{id}`, function()
			return Props.pin(id, 0.52)
		end)
	end
	return out
end

return Props
