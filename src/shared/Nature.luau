--!strict
-- The land's modelled rocks, snow drifts, shrubs, grass, ferns, flowers and bare winter trees
-- (tools/models/props/nature.mjs makes the meshes, shared/NatureShapes their boxes), as pieces in
-- shared/FarmProps' shape for whoever plants them (shared/GroundCover, shared/FarmProps,
-- client/MeadowProps). A handful of meshes, each one turned, sized and coloured by its own seed:
-- Roblox draws copies of one mesh together, so many copies of a few meshes cost less than the
-- loose blocks, balls and wedges these replaced.
--
-- Plain arithmetic (no Roblox calls), so the tests and preview tools can use it. A piece is
-- { n, s = "Mesh", mesh, u, y, v, w, h, d, ry, c, m, lod }: client/AnimalMeshes draws it.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Shapes = shared("NatureShapes")

local Nature = {}

type Piece = { [string]: any }

Nature.SNOW = "#f4f7fa"
Nature.MOSS = "#5f7f35"

local function hash(a: number, b: number): number
	local n = bit32.bxor(math.floor(a) * 73856093 % 4294967296, b * 19349663 % 4294967296)
	n = bit32.bxor(n, bit32.rshift(n, 13))
	n = (n * 1103515) % 4294967296
	n = bit32.bxor(n, bit32.rshift(n, 16))
	return n / 4294967296
end

local function pick(list: { string }, salt: number, k: number): string
	return list[1 + math.floor(hash(salt, k) * #list)]
end

-- One mesh of the kit with its foot at (x, y, z): `across` times its own width and depth, `tall`
-- times its height, turned `turn` about up.
function Nature.piece(n: string, name: string, role: string, x: number, y: number, z: number, across: number, tall: number, turn: number, c: string, m: string, lod: string): Piece
	local b = Shapes[name][role]
	local cx, cz = b[1] * across, b[3] * across
	local cos, sin = math.cos(turn), math.sin(turn)
	return {
		n = n,
		s = "Mesh",
		mesh = `nature:{name}:{role}`,
		u = x + cx * cos + cz * sin,
		y = y + b[2] * tall,
		v = z - cx * sin + cz * cos,
		w = b[4] * across,
		h = b[5] * tall,
		d = b[6] * across,
		ry = turn,
		c = c,
		m = m,
		lod = lod,
	}
end

local ROCKS = { "rockA", "rockB", "rockD", "rockC" }

export type Rock = {
	n: string, -- its stone's name; its snow or moss is "<n>Cap"
	stone: string,
	cap: string?, -- the colour of what lies on it (none: bare)
	capM: string?,
	capN: string?,
	lod: string?,
	solid: boolean?, -- an unseen box stops cars and players ("<n>Bump")
	flat: boolean?, -- the low one
}

-- A boulder `size` studs across, its foot at (x, y, z), sunk a little into the ground.
function Nature.rock(out: { Piece }, x: number, y: number, z: number, size: number, salt: number, o: Rock)
	local name = if o.flat then "rockC" else pick(ROCKS, salt, 11)
	local turn = hash(salt, 12) * math.pi * 2
	local tall = size * (0.85 + 0.3 * hash(salt, 13))
	local lod = o.lod or "near"
	y -= tall * 0.06
	-- (Seen near and far: a mesh of a few dozen triangles stands for each from far off.)
	local function lay(far: string, at: string)
		table.insert(out, Nature.piece(o.n, name, far .. "stone", x, y, z, size, tall, turn, o.stone, "Slate", at))
		local cap = o.cap
		if cap then
			table.insert(out, Nature.piece(o.capN or (o.n .. "Cap"), name, far .. "cap", x, y, z, size, tall, turn, cap, o.capM or "Grass", at))
		end
	end
	lay("", if lod == "both" then "near" else lod)
	if lod == "both" then
		lay("far", "mid")
	end
	if o.solid then
		-- (Inside its skin, so nobody's stopped by thin air beside it.)
		local b = Shapes[name].stone
		local at = Nature.piece(o.n .. "Bump", name, "stone", x, y, z, size, tall, turn, o.stone, "Slate", "near")
		at.s, at.mesh = "Block", nil
		at.w, at.d, at.h = at.w * 0.78, at.d * 0.78, at.h * 0.9
		at.y = y + b[2] * tall - b[5] * tall * 0.05
		at.t, at.solid = 1, true
		table.insert(out, at)
	end
end

-- Lets the pieces of one plant from out[first] on lean together about its foot (client/PlantSway):
-- `give` how far, against grass (1), `r` how wide it stands on the ground (studs from its middle).
local function sways(out: { Piece }, first: number, x: number, y: number, z: number, give: number, r: number)
	local sway = { x = x, y = y, z = z, give = give, r = r }
	for i = first, #out do
		out[i].sway = sway
	end
end

local GREENS = { "#5b8f37", "#4f8431", "#669a3f", "#5f8f45" }
local SHADES = { "#3f7228", "#3a6a2c", "#467a2e", "#42702f" }
local CORES = { "#4a7f2f", "#42752e", "#548a34", "#4e7e39" }
local WINTER_CORES = { "#4b6a45", "#466340", "#52704c", "#4e6741" }
local WINTER_GREENS = { "#5d7d52", "#55744d", "#66855a", "#5f7a4c" }
local WINTER_SHADES = { "#3f5c3c", "#3b5638", "#466442", "#435a36" }
local SHRUBS = { "shrubA", "shrubB", "shrubC" }
-- How deep each sits, of its height: past the top of the arch its round lobes leave between them
-- (measured on the meshes from every side: 0.085, 0.13 and 0.075).
local BED: { [string]: number } = { shrubA = 0.1, shrubB = 0.15, shrubC = 0.09 }

-- What leaves and blades are made of: plain. (Roblox's Grass is the picture of a whole lawn, and on
-- something this small it comes out as dark blotches: Studio, 2026-12-28.)
local PLANT = "SmoothPlastic"

-- A leafy shrub `size` studs across (an evergreen with snow on its crown in winter). One that's seen
-- from afar ("near") has its leaves only up close ("fine", client/Farmland); past that its green mass
-- and its snow keep its shape.
function Nature.shrub(out: { Piece }, n: string, x: number, y: number, z: number, size: number, salt: number, winter: boolean, lod: string)
	local first = #out + 1
	local name = pick(SHRUBS, salt, 21)
	local turn = hash(salt, 22) * math.pi * 2
	local tall = size * (0.85 + 0.3 * hash(salt, 23))
	local tint = 1 + math.floor(hash(salt, 24) * #GREENS)
	local leaves = if lod == "near" then "fine" else lod
	local ground = y
	y -= tall * BED[name]
	table.insert(out, Nature.piece(n, name, "core", x, y, z, size, tall, turn, (if winter then WINTER_CORES else CORES)[tint], PLANT, lod))
	table.insert(out, Nature.piece(n, name, "leaf", x, y, z, size, tall, turn, (if winter then WINTER_GREENS else GREENS)[tint], PLANT, leaves))
	table.insert(out, Nature.piece(n, name, "shade", x, y, z, size, tall, turn, (if winter then WINTER_SHADES else SHADES)[tint], PLANT, leaves))
	if winter then
		table.insert(out, Nature.piece(n .. "Snow", name, "cap", x, y, z, size, tall, turn, Nature.SNOW, "Snow", lod))
	end
	sways(out, first, x, ground, z, 0.28, size * 0.4)
end

local TUFTS = { "tuftA", "tuftB", "tuftC" }

-- A clump of grass `tall` studs high, its blades in two colours.
function Nature.tuft(out: { Piece }, n: string, x: number, y: number, z: number, tall: number, salt: number, blade: string, deep: string, wide: number?)
	local first = #out + 1
	local name = pick(TUFTS, salt, 31)
	local turn = hash(salt, 32) * math.pi * 2
	local across = tall * (wide or (0.85 + 0.35 * hash(salt, 33)))
	table.insert(out, Nature.piece(n, name, "blade", x, y, z, across, tall, turn, blade, PLANT, "near"))
	table.insert(out, Nature.piece(n, name, "deep", x, y, z, across, tall, turn, deep, PLANT, "near"))
	sways(out, first, x, y, z, 1, 0)
end

-- One light sprig of grass `tall` studs high, a single mesh: for grass as thick as Mango Key's.
function Nature.sprig(out: { Piece }, n: string, x: number, y: number, z: number, tall: number, salt: number, blade: string)
	local first = #out + 1
	local name = if hash(salt, 35) < 0.5 then "sprigA" else "sprigB"
	table.insert(out, Nature.piece(n, name, "blade", x, y, z, tall * (0.9 + 0.4 * hash(salt, 36)), tall, hash(salt, 37) * math.pi * 2, blade, PLANT, "near"))
	sways(out, first, x, y, z, 1, 0)
end

-- Wild grass gone to seed, `tall` studs high.
function Nature.weed(out: { Piece }, n: string, x: number, y: number, z: number, tall: number, salt: number, stem: string, seeds: string)
	local first = #out + 1
	local name = if hash(salt, 45) < 0.5 then "weedA" else "weedB"
	local turn = hash(salt, 46) * math.pi * 2
	table.insert(out, Nature.piece(n, name, "stem", x, y, z, tall, tall, turn, stem, PLANT, "near"))
	table.insert(out, Nature.piece(n .. "Seeds", name, "seed", x, y, z, tall, tall, turn, seeds, PLANT, "near"))
	sways(out, first, x, y, z, 0.9, 0)
end

-- A fern whose fronds reach `size` studs out from its middle.
function Nature.fern(out: { Piece }, n: string, x: number, y: number, z: number, size: number, salt: number)
	local first = #out + 1
	local name = if hash(salt, 41) < 0.5 then "fernA" else "fernB"
	local turn = hash(salt, 42) * math.pi * 2
	local tall = size * (0.9 + 0.3 * hash(salt, 43))
	table.insert(out, Nature.piece(n, name, "blade", x, y, z, size, tall, turn, "#5c9a3f", PLANT, "near"))
	table.insert(out, Nature.piece(n, name, "deep", x, y, z, size, tall, turn, "#3f7a32", PLANT, "near"))
	sways(out, first, x, y, z, 0.4, size * 0.15)
end

-- A patch of wildflowers `size` studs across.
function Nature.flowers(out: { Piece }, n: string, x: number, y: number, z: number, size: number, salt: number, petal: string, heart: string)
	local first = #out + 1
	local name = if hash(salt, 51) < 0.5 then "flowerA" else "flowerB"
	local turn = hash(salt, 52) * math.pi * 2
	local tall = size * (0.85 + 0.3 * hash(salt, 53))
	table.insert(out, Nature.piece(n .. "Stems", name, "stem", x, y, z, size, tall, turn, "#5f9438", PLANT, "near"))
	table.insert(out, Nature.piece(n, name, "petal", x, y, z, size, tall, turn, petal, "SmoothPlastic", "near"))
	table.insert(out, Nature.piece(n .. "Hearts", name, "heart", x, y, z, size, tall, turn, heart, "SmoothPlastic", "near"))
	sways(out, first, x, y, z, 0.3, size * 0.35)
end

local DRIFTS = { "driftA", "driftB", "driftC" }

-- A mound of wind-blown snow `long` studs from end to end and `tall` high, lying along `turn`.
function Nature.drift(out: { Piece }, n: string, x: number, y: number, z: number, long: number, tall: number, turn: number, salt: number)
	table.insert(out, Nature.piece(n, pick(DRIFTS, salt, 61), "snow", x, y, z, long, tall / 0.105, turn, Nature.SNOW, "Snow", "near"))
end

-- A boot's print in the snow, `long` studs from heel to toe, the toe along +z turned by `turn`: the
-- pressed sole, and the snow pushed up round it and left between its treads.
function Nature.print(out: { Piece }, n: string, x: number, y: number, z: number, long: number, turn: number, left: boolean)
	local name = if left then "printL" else "printR"
	table.insert(out, Nature.piece(n, name, "sole", x, y, z, long, long, turn, "#b9c9da", "SmoothPlastic", "near"))
	table.insert(out, Nature.piece(n .. "Rim", name, "rim", x, y, z, long, long, turn, Nature.SNOW, "Snow", "near"))
end

local TREES = { "A", "B", "C" }

-- Which bare winter tree stands for an oak planted from `salt`: the model's name (Builder.build),
-- as tall as the towns' oak at size 1. `far`: the same tree without its twigs.
function Nature.tree(salt: number, far: boolean?): string
	return `nature:{if far then "far" else "tree"}{pick(TREES, salt, 71)}`
end

-- The same kit's trees in leaf and its pines (the bare ones above stand for the leafy ones in winter).
-- Each model's pieces come in these colours; Nature.planted says what to repaint each for its season.
Nature.TREE_BASE = { bark = "#6b4a38", core = "#35622a", leaf = "#5f9a3e", shade = "#467a31", snow = "#f4f8fb" }
-- { leaf, shade, core }, lit side first.
local LEAVES: { [string]: { { string } } } = {
	summer = { { "#6a9f41", "#4b7f33", "#38652a" }, { "#5d953d", "#427530", "#315b27" }, { "#78a648", "#578737", "#406b2c" } },
	spring = { { "#86b84e", "#659a3e", "#4a7a30" }, { "#f0b3c6", "#dd8ca9", "#b86a88" }, { "#77ad49", "#568d39", "#40702e" }, { "#f6d3dd", "#e6a9bd", "#c08299" } },
	fall = { { "#df8a2e", "#c06a24", "#96501f" }, { "#c9502f", "#a53c28", "#7f2f22" }, { "#e5b23a", "#c98f2b", "#9c6d22" }, { "#a9a03f", "#8a8233", "#6a6428" } },
}
local NEEDLES = { { "#4d8150", "#34633f" }, { "#477a53", "#2f5d42" }, { "#578a4c", "#3c6b3b" } }

-- A tree's salt from where it stands, so it's the same tree for everyone.
function Nature.saltAt(x: number, z: number): number
	return math.floor(math.abs(x * 3 + z * 7))
end

-- And from its size, where that's all its planter knows of it (client/TownTrees).
function Nature.sizeSalt(scale: number): number
	return math.floor(scale * 9973)
end

-- Which of the kit's trees stands for a "pine" or an "oak" planted from `salt` this season: the model's
-- name (Builder.build), each of its colours to repaint ("#from" -> "#to"), and the colour to leave out.
-- A "street" tree is an oak with a slim crown high over the sidewalk. As tall as the towns' own at size 1. `far`: a lighter one of the same shape.
function Nature.planted(kind: string, salt: number, season: string?, far: boolean?): (string, { [string]: string }, string?)
	local base = Nature.TREE_BASE
	if kind == "pine" then
		local c = NEEDLES[1 + math.floor(hash(salt, 82) * #NEEDLES)]
		local name = `nature:pine{if far then "Far" else ""}{if hash(salt, 81) < 0.5 then "A" else "B"}`
		return name, { [base.leaf] = c[1], [base.shade] = c[2], [base.bark] = "#5f4636" }, if season == "winter" then nil else base.snow
	elseif season == "winter" then
		return Nature.tree(salt, far), {}, nil
	end
	local list = LEAVES[season or "summer"] or LEAVES.summer
	local c = list[1 + math.floor(hash(salt, 83) * #list)]
	local shape = if kind == "street" then (if hash(salt, 72) < 0.5 then "A" else "B") else pick(TREES, salt, 71)
	return `nature:{if kind == "street" then "street" else "leafy"}{if far then "Far" else ""}{shape}`, { [base.leaf] = c[1], [base.shade] = c[2], [base.core] = c[3] }, nil
end

return Nature
