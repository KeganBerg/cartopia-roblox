--!strict
-- The game's animals (farm, wild, sea and city: everything but the desert's own, shared/DesertFolk,
-- and the townspeople's dogs, client/Dogs), each sculpted by tools/models/props/animals.mjs and laid
-- out here as FarmProps-style pieces: s = "Mesh", mesh = "<kind>:<part>:<role>" (the Catalog model
-- "animals:<mesh>", one plain mesh this gives its colour). client/AnimalMeshes draws them, and moves
-- the bone each piece hangs on.
--
-- An animal stands with its feet on y = 0 (a flying bird, a fish and a dolphin have their middle
-- there, a duck its waterline), facing -v.

local AnimalShapes = require("./AnimalShapes")

local Animals = {}

Animals.SHAPES = AnimalShapes

export type Piece = {
	n: string,
	s: string,
	mesh: string,
	bone: string, -- the bone it hangs on; a leg's ends in its side, "-" or "+"
	mk: number, -- its size, 1 as sculpted
	mx: number, -- its middle from the animal's own, at that size
	my: number,
	mz: number,
	idle: boolean?, -- it lives where it stands: looks about, grazes, pecks (client/AnimalMeshes)
	u: number,
	y: number,
	v: number,
	w: number,
	h: number,
	d: number,
	ry: number?,
	c: string,
	m: string?,
	lod: string,
	shadow: boolean?,
}

-- The colours every animal shares, unless its own say otherwise.
local SHARED: { [string]: string } = {
	eye = "#17110f", glint = "#ffffff", pink = "#eeb3a3", hoof = "#3a2e28", horn = "#e6dbc4",
	red = "#d32f2f", beak = "#eda52b", nose = "#2a211d", leg = "#eda52b", whisker = "#f4f1ea",
}

-- Each kind's own colours.
local LOOKS: { [string]: { [string]: string } } = {
	cow = { coat = "#fafafa", mark = "#1f1f1f" },
	horse = { coat = "#6d4c41", mane = "#2b1d17", light = "#f3ece2", nose = "#3a2c26", hoof = "#2a2420" },
	stag = { coat = "#a5764f", light = "#f3e9da", horn = "#d9c7a6" },
	-- (A funfair's: its middle on y = 0. The rest of its colours are the ride's own.)
	carousel = { coat = "#e6ddc8", mane = "#3a2a22", nose = "#b98f7c", hoof = "#c9a44a", cloth = "#4a8c86", saddle = "#7a3a2a", bridle = "#7a3a2a", trim = "#c9a44a" },
	doe = { coat = "#b08058", light = "#f3e9da" },
	sheep = { coat = "#3e3a36", wool = "#f5f1e8", nose = "#1f1b19", eye = "#e8c76a" },
	pig = { coat = "#f2a7a0", dark = "#e58f88", nose = "#7f443f", hoof = "#8a5a50" },
	hen = { coat = "#a1683a", mark = "#7d4d28" },
	rooster = { coat = "#a8432a", mark = "#7e2f1f", tail = "#1f3b2c", hackle = "#e0a63a", beak = "#f2b632" },
	crow = { coat = "#2b3034", mark = "#363d43", beak = "#1c1c1e", glint = "#dfe6ea" },
	gullfly = { coat = "#f4f4f2", mark = "#aab3b9", tip = "#33373b" },
	pelican = { coat = "#efeae0", mark = "#a9a59c", tip = "#4a4744", beak = "#e8a23a", pouch = "#e8b35a" },
	parrot = { coat = "#e53935", mark = "#fdc62f", tip = "#1e6fd0", tail = "#1e6fd0", light = "#f6efe6", beak = "#2b2b2b" },
	toucan = { coat = "#1e1e20", mark = "#29292c", light = "#fff2a0", beak = "#ff9800" },
	gull = { coat = "#f4f4f2", mark = "#aab3b9" },
	eagle = { head = "#f3efe6", coat = "#4e342e", mark = "#3b2722" },
	heron = { head = "#e6ebee", coat = "#9fb0ba", mark = "#74889a", tip = "#2b3a47", leg = "#6b5a45", beak = "#f0a52c" },
	kingfisher = { coat = "#0288d1", mark = "#0269a8", belly = "#ff8f2a", light = "#fbf7ee", beak = "#232326", leg = "#e65100" },
	owl = { coat = "#f7f5f0", mark = "#e6e1d8", fleck = "#6a7680", iris = "#ffc928", beak = "#3a3a3d", leg = "#cfc8bc" },
	drake = { head = "#1f6b3a", collar = "#ffffff", breast = "#7a3b22", tail = "#26262a", coat = "#d9d6cf", back = "#8a8170", beak = "#f2c230" },
	duckhen = { head = "#8a6646", breast = "#a57f58", tail = "#7a5a3e", coat = "#9b7451", back = "#6e4f35", beak = "#d9862b" },
	duckling = { coat = "#f7d64a", mark = "#a8863a", back = "#d9b23c", beak = "#e08a2a" },
	cat = { coat = "#e8923c", mark = "#c06f22", light = "#fbf3e6", iris = "#8bc34a", pink = "#e98f9c" },
	catnap = { coat = "#e8923c", mark = "#c06f22", iris = "#8bc34a", pink = "#e98f9c" },
	rat = { coat = "#5b4a42", light = "#8a776c", pink = "#d99a9a", whisker = "#c9c1b8" },
	crab = { coat = "#e8572e", light = "#f8b088", spot = "#f8b088", mark = "#d9481f" },
	turtle = { coat = "#5b6e34", mark = "#7d8f45", rim = "#8c9a52", belly = "#d8c28a", skin = "#8a8f5a", beak = "#5e5a3a" },
	dolphin = { coat = "#7288a0", light = "#e2e9ef" },
	whale = { coat = "#3b4a58", light = "#d7dde2", barnacle = "#b4b8ae" },
	fish = { coat = "#ffd23f", stripe = "#ffd23f", fin = "#e0b02a" },
}

-- What only shows from close by.
local SMALL: { [string]: boolean } = {
	eye = true, glint = true, nose = true, iris = true, whisker = true, pink = true, hoof = true,
	red = true, beak = true, barnacle = true, spot = true, fleck = true, collar = true, horn = true,
}
-- Whether an animal's tail is one of those too (a horse's is a good part of it).
local BIG_TAIL: { [string]: boolean } = { horse = true, rooster = true, dolphin = true }
-- Small ones: a hen is only drawn from close by, and so are a pig's short legs.
local LOW: { [string]: string } = { hen = "", pig = "^%a+er$" }
-- What only some of a kind wear: drawn if it's given a colour.
local WORN: { [string]: boolean } = { strap = true, bell = true }

type Options = {
	k: number?, -- its size, 1 as sculpted
	turn: boolean?, -- facing +v instead
	lod: string?, -- every piece's ("fine" up close, the rest "near", if nil)
	idle: boolean?,
	shadow: boolean?,
}

local function title(s: string): string
	return string.upper(string.sub(s, 1, 1)) .. string.sub(s, 2)
end

-- An animal's pieces, in its own colours (by role) or the ones given.
function Animals.pieces(kind: string, colours: { [string]: string }?, options: Options?): { Piece }
	local o: Options = options or {}
	local k = o.k or 1
	local look = LOOKS[kind]
	local out: { Piece } = {}
	for _, m in AnimalShapes[kind].meshes do
		local part, role, bone, both = m[1], m[2], m[3], m[10]
		local colour = colours and colours[role] or look[role] or SHARED[role]
		if not colour then
			if WORN[role] then
				continue
			end
			colour = look.coat
		end
		for side = -1, if both then 1 else -1, 2 do
			local x, y, z = m[4] * k * -side, m[5] * k, m[6] * k
			table.insert(out, {
				n = title(kind) .. title(part),
				s = "Mesh",
				mesh = `{kind}:{part}:{role}`,
				bone = if both then bone .. (if side < 0 then "-" else "+") else bone,
				mk = k,
				mx = x,
				my = y,
				mz = z,
				idle = o.idle,
				u = if o.turn then -x else x,
				y = y,
				v = if o.turn then -z else z,
				w = m[7] * k,
				h = m[8] * k,
				d = m[9] * k,
				ry = if o.turn then math.pi else nil,
				c = colour,
				m = if role == "bell" or role == "trim" then "Metal" else nil,
				lod = o.lod or (if (SMALL[role] and kind ~= "stag") or (part == "tail" and not BIG_TAIL[kind]) or (LOW[kind] and string.find(part, LOW[kind])) then "fine" else "near"),
				shadow = o.shadow,
			})
		end
	end
	return out
end

return Animals
