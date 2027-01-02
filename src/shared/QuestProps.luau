--!strict
-- The things that stand at the Side Quests' spots (shared/SideQuests), so every step is something
-- you can see when you get there, not just a glowing column: the runaway cows out in the fields
-- (and back by Farmer Mabel once found), the scarecrows' hats on the Farm Loop's verge, the
-- people waiting for Dex's parcels, empty hay pallets at the neighbours' gates (stacked once you've
-- been), the photo viewpoints, the mayor at Highvale's fountain, and the secrets' clues: a crop
-- circle, a crackling radio, a scratched sign, a chalk arrow, a brass key under a bench, a lantern
-- in a hedgerow and boot prints. Plain arithmetic, so the tests share it; client/SideQuests turns
-- each group's pieces into parts (client/Farmland.make) near the player.
--
-- A group is pieces in its own frame (u across, y up, v ahead: as shared/FarmProps), standing at
-- (x, y, z) turned yaw about up, shown while the quest's step is from lo to hi (SideQuests: 0 not
-- begun, 1..n heading for step n, n + 1 back to the giver, DONE finished).
--   folk: a person stands here (client/QuestFolk draws them), with this look.
--   tag: a name shown over it up close (a cow's).

local roblox: any = (getfenv(1) :: any).game
local function shared(name: string): any
	return if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name))
		else (require :: any)("./" .. name)
end
local Landscape = shared("Landscape")
local SideQuests = shared("SideQuests")
local FarmProps = shared("FarmProps")
local Animals = shared("Animals")
local Island = shared("Island")
local IslandSpots = shared("IslandSpots")
local IslandQuests = shared("IslandQuests")
local Desert = shared("Desert")
local DesertQuests = shared("DesertQuests")
local SnowQuests = shared("SnowQuests")
local Kit = shared("IslandKit")
local StarCircle = shared("StarCircle")
local CityKey = shared("CityKey")
local Lantern = shared("Lantern")
local CityQuests = shared("CityQuests")
local CampQuests = shared("CampQuests")
local Museum = shared("Museum")
local Phantom = shared("Phantom")
local MidnightRun = shared("MidnightRun")

local QuestProps = {}

export type Piece = { [string]: any }
export type Look = {
	skin: string?,
	shirt: string?,
	pants: string?,
	top: string?, -- TownLife's tops: "tee" | "stripe" | "jacket" | "hoodie" | "polo"
	coat: string?,
	hair: string?, -- TownLife's hair: "short" | "long" | "ponytail" | "bun" | "cap" | "curly" | "buzz"
	hairColour: string?,
	hat: string?, -- worn over it (client/QuestFolk): "straw" | "flat" | "beret" | "top" | "cap" | "beanie" | "sun"
	hatColour: string?,
	apron: string?, -- an apron's colour
	sash: string?, -- a mayor's sash
	bag: string?, -- a courier's shoulder bag
	beard: string?,
	glasses: boolean?,
	hold: string?, -- in their hands: "pail" | "pie" | "hat" | "parcel" | "pitchfork" | "camera" | "clipboard"
	pose: string?, -- "wave" (when you're near: a giver with work for you) | "hold" | "point"
}
export type Group = {
	id: string,
	quest: string,
	x: number,
	y: number,
	z: number,
	yaw: number,
	lo: number,
	hi: number,
	pieces: { Piece },
	folk: Look?,
	-- A dog (client/Dogs), u across and v ahead in the group's frame, turned `turn`: sitting ("sit") or begging.
	dog: { breed: string, coat: number, collar: string, k: number, u: number, v: number, turn: number, doing: string }?,
	name: string?, -- a folk's name (over their head) or an object's tag
	hold: { lo: number, hi: number, what: string }?, -- what a folk holds, and while when
	blink: boolean?, -- its pieces named "Blink" blink (the radio's light)
	wave: boolean?, -- a folk who waves all the while they're shown (a fare waving down a cab)
	waveTill: number?, -- a folk who waves while the quest's step is under this (a deckhand, till their crate's come)
	night: boolean?, -- shown only at night (the comets over Stargazer Point)
}

local DONE = SideQuests.DONE
local HALF_PI = math.pi / 2
local SINK = FarmProps.SINK

local function hash(a: number, b: number): number
	local n = bit32.bxor(a * 73856093 % 4294967296, b * 19349663 % 4294967296)
	n = bit32.bxor(n, bit32.rshift(n, 13))
	n = (n * 1103515) % 4294967296
	n = bit32.bxor(n, bit32.rshift(n, 16))
	return n / 4294967296
end

local function add(out: { Piece }, n: string, s: string, u: number, y: number, v: number, w: number, h: number, d: number, c: string, o: { [string]: any }?): Piece
	local p: Piece = { n = n, s = s, u = u, y = y, v = v, w = w, h = h, d = d, c = c, lod = "near" }
	if o then
		for k, x in o do
			p[k] = x
		end
	end
	table.insert(out, p)
	return p
end

-- Copies a list of pieces into out, moved to (u, y, v) and turned yaw (as FarmProps' own put).
local function put(out: { Piece }, list: { Piece }, u: number, y: number, v: number, yaw: number)
	local c, s = math.cos(yaw), math.sin(yaw)
	for _, p in list do
		local q = table.clone(p)
		-- (CFrame.Angles(0, yaw, 0) takes (a, b) to (a c + b s, -a s + b c).)
		q.u = u + p.u * c + p.v * s
		q.v = v - p.u * s + p.v * c
		q.y = y + p.y
		q.ry = (p.ry or 0) + yaw
		table.insert(out, q)
	end
end

-- The yaw that turns a frame's +v (ahead) to point from (x, z) toward (tx, tz).
local function facing(x: number, z: number, tx: number, tz: number): number
	-- (CFrame.Angles(0, a, 0)'s +Z is (sin a, cos a).)
	return math.atan2(tx - x, tz - z)
end

local function ground(x: number, z: number): number
	return Landscape.sample(x, z).h
end

local function group(id: string, quest: string, x: number, y: number, z: number, yaw: number, lo: number, hi: number): Group
	return { id = id, quest = quest, x = x, y = y, z = z, yaw = yaw, lo = lo, hi = hi, pieces = {} }
end

-- A point u across and v ahead of a group's frame, in the world.
local function world(g: Group, u: number, v: number): (number, number)
	local c, s = math.cos(g.yaw), math.sin(g.yaw)
	return g.x + u * c + v * s, g.z - u * s + v * c
end

-- The height of the ground under (u, v) of a group, in its frame.
local function under(g: Group, u: number, v: number): number
	local x, z = world(g, u, v)
	return ground(x, z) - g.y
end

-- ---------------------------------------------------------------------------------------------
-- The things.

-- A straw hat, brim down, tipped `tilt` (a scarecrow's: FarmProps' scarecrow wears the same).
local STRAW, STRAW_DARK = "#d9b45f", "#b8913d"
local function strawHat(out: { Piece }, u: number, y: number, v: number, tilt: number, band: string)
	local o: { Piece } = {}
	add(o, "Brim", "Cylinder", 0, 0.1, 0, 0.2, 3.4, 3.4, STRAW, { rz = HALF_PI, m = "Fabric" })
	add(o, "BrimEdge", "Cylinder", 0, 0.14, 0, 0.16, 3.55, 3.55, STRAW_DARK, { rz = HALF_PI, m = "Fabric" })
	add(o, "Crown", "Cylinder", 0, 0.75, 0, 1.1, 1.7, 1.7, STRAW, { rz = HALF_PI, m = "Fabric" })
	add(o, "Top", "Cylinder", 0, 1.32, 0, 0.1, 1.5, 1.5, STRAW_DARK, { rz = HALF_PI, m = "Fabric" })
	add(o, "Band", "Cylinder", 0, 0.42, 0, 0.32, 1.76, 1.76, band, { rz = HALF_PI, m = "Fabric" })
	add(o, "Feather", "Block", 0.7, 0.9, 0.55, 0.12, 1.1, 0.35, "#f5f0e1", { rz = -0.5, m = "Fabric", lod = "fine" })
	for _, p in o do
		-- Tipped over: rx about u, lifting the brim's -v edge, so it leans on the ground.
		p.rx = tilt
		local yy, vv = p.y, p.v
		p.y = yy * math.cos(tilt) + vv * math.sin(tilt)
		p.v = vv * math.cos(tilt) - yy * math.sin(tilt)
	end
	put(out, o, u, y, v, 0)
end

-- A small heap of snow or a grass tuft at a lost thing, so it reads as having landed there.
local function tuft(out: { Piece }, u: number, y: number, v: number, winter: boolean, seed: number)
	for k = 1, 4 do
		local a = hash(seed, k) * math.pi * 2
		local r = 1.4 + hash(seed, k + 9) * 1.4
		if winter then
			add(out, "Drift", "Ball", u + math.cos(a) * r, y - 0.3, v + math.sin(a) * r, 1.6, 1.0, 1.6, "#eef3f6", { s = "Egg", m = "Snow" })
		else
			add(out, "Grass", "Block", u + math.cos(a) * r, y + 0.35, v + math.sin(a) * r, 0.25, 1.1, 0.25, "#7aa64a", { m = "Grass", rz = (hash(seed, k + 3) - 0.5) * 0.6, lod = "fine" })
		end
	end
end

-- A cow with a collar and bell (FarmProps' cow), its hooves on y.
local COW_LOOKS = { { "#fafafa", "#1f1f1f" }, { "#8a5a3c", "#f3ece2" }, { "#f3ece2", "#7a4b2e" } }
local function cow(out: { Piece }, u: number, y: number, v: number, yaw: number, look: number)
	local hide = COW_LOOKS[look]
	local o = Animals.pieces("cow", { coat = hide[1], mark = hide[2], strap = "#b23a2e", bell = "#d4a72c" }, { idle = true })
	add(o, "CowBump", "Block", 0, 3.4, 0, 2.4, 2.8, 5.8, "#ffffff", { solid = true, t = 1 })
	put(out, o, u, y + SINK - 0.5, v, yaw)
end

-- A cardboard parcel, taped, a label on top.
local function parcel(out: { Piece }, u: number, y: number, v: number, w: number, h: number, d: number, yaw: number)
	local o: { Piece } = {}
	add(o, "Parcel", "Block", 0, h / 2, 0, w, h, d, "#c49a6c", { m = "Cardboard" })
	add(o, "Tape", "Block", 0, h + 0.01, 0, w + 0.04, 0.05, 0.45, "#d9c7a0", { m = "SmoothPlastic", lod = "fine" })
	add(o, "Tape", "Block", 0, h / 2, d / 2 + 0.02, 0.45, h + 0.04, 0.05, "#d9c7a0", { m = "SmoothPlastic", lod = "fine" })
	add(o, "Label", "Block", w * 0.22, h + 0.03, -d * 0.2, w * 0.35, 0.04, d * 0.3, "#fafafa", { lod = "fine" })
	put(out, o, u, y, v, yaw)
end

-- A square bale of hay, twine round it (FarmProps' look).
local HAY, HAY_DARK = "#d8b65a", "#b8963f"
local function squareBale(out: { Piece }, u: number, y: number, v: number, yaw: number)
	local o: { Piece } = {}
	add(o, "Bale", "Block", 0, 1, 0, 4.2, 2, 2.4, HAY, { m = "Fabric" })
	add(o, "BaleEnd", "Block", 2.12, 1, 0, 0.06, 1.8, 2.2, HAY_DARK, { m = "Fabric", lod = "fine" })
	add(o, "BaleEnd", "Block", -2.12, 1, 0, 0.06, 1.8, 2.2, HAY_DARK, { m = "Fabric", lod = "fine" })
	for _, a in { -1.1, 1.1 } do
		add(o, "Twine", "Block", a, 1, 0, 0.14, 2.06, 2.46, "#8a6a2e", { m = "Fabric", lod = "fine" })
	end
	put(out, o, u, y, v, yaw)
end

-- A wooden pallet on the ground.
local function pallet(out: { Piece }, u: number, y: number, v: number, w: number, d: number)
	for k = 0, 4 do
		add(out, "Slat", "Block", u - w / 2 + 0.5 + k * (w - 1) / 4, y + 0.85, v, 0.9, 0.2, d, "#b08a5a", { m = "WoodPlanks" })
	end
	for _, e in { -1, 0, 1 } do
		add(out, "Runner", "Block", u, y + 0.4, v + e * (d / 2 - 0.5), w, 0.7, 0.8, "#8d6b44", { m = "Wood" })
	end
end

-- A sign on two posts with words on its face (toward -v, the way it's read from), at height y.
local function postSign(out: { Piece }, u: number, y: number, v: number, w: number, text: string, colour: string, ink: string)
	add(out, "Board", "Block", u, y + 3.4, v, w, 1.8, 0.25, colour, { m = "WoodPlanks", text = text, tc = ink, ts = "none", both = true, font = "PermanentMarker", pad = 0.08 })
	for _, e in { -1, 1 } do
		add(out, "Post", "Block", u + e * (w / 2 - 0.4), y + 1.7, v + 0.2, 0.35, 3.4 + 1.1, 0.35, "#6d4c33", { m = "Wood" })
	end
end

-- A camera on a tripod, looking along +v.
local function tripod(out: { Piece }, u: number, y: number, v: number, yaw: number)
	local o: { Piece } = {}
	for k = 0, 2 do
		local a = k / 3 * math.pi * 2 + 0.4
		add(o, "Leg", "Block", math.cos(a) * 0.75, 2.25, math.sin(a) * 0.75, 0.16, 4.6, 0.16, "#2b2b2b", { m = "Metal", rz = math.cos(a) * 0.18, rx = -math.sin(a) * 0.18 })
		add(o, "Foot", "Block", math.cos(a) * 1.45, 0.08, math.sin(a) * 1.45, 0.3, 0.16, 0.3, "#151515", { m = "Rubber", lod = "fine" })
	end
	add(o, "Head", "Block", 0, 4.6, 0, 0.6, 0.35, 0.6, "#2b2b2b", { m = "Metal" })
	add(o, "Camera", "Block", 0, 5.2, 0, 1.5, 0.95, 0.75, "#1d1d1f", { m = "SmoothPlastic" })
	add(o, "Lens", "Cylinder", 0, 5.15, 0.6, 0.75, 0.62, 0.62, "#121212", { rz = HALF_PI, ry = HALF_PI, m = "SmoothPlastic" })
	add(o, "Glass", "Cylinder", 0, 5.15, 0.98, 0.06, 0.48, 0.48, "#3a6a8a", { rz = HALF_PI, ry = HALF_PI, m = "Glass", lod = "fine" })
	add(o, "Grip", "Block", 0.62, 5.2, 0.05, 0.3, 0.9, 0.7, "#3a2a1f", { m = "Leather", lod = "fine" })
	add(o, "Shutter", "Cylinder", 0.45, 5.72, -0.05, 0.12, 0.22, 0.22, "#b0b0b0", { rz = HALF_PI, m = "Metal", lod = "fine" })
	add(o, "Flash", "Block", -0.35, 5.83, 0, 0.5, 0.3, 0.45, "#2b2b2b", { m = "SmoothPlastic", lod = "fine" })
	put(out, o, u, y, v, yaw)
end

-- An old valve radio on a crate, its aerial up, a red light that blinks (named "Blink").
local function radio(out: { Piece }, u: number, y: number, v: number, yaw: number)
	local o: { Piece } = {}
	add(o, "Crate", "Block", 0, 1.4, 0, 3, 2.8, 2.4, "#8d6b44", { m = "WoodPlanks", solid = true })
	for _, h in { 0.5, 2.3 } do
		add(o, "Band", "Block", 0, h, 0, 3.04, 0.25, 2.44, "#6d5233", { m = "Wood", lod = "fine" })
	end
	add(o, "Radio", "Block", 0, 3.65, 0, 2.4, 1.7, 1.3, "#5a3a24", { m = "Wood" })
	add(o, "Grille", "Block", -0.45, 3.65, -0.66, 1.2, 1.2, 0.05, "#c9b48a", { m = "Fabric" })
	for k = 0, 3 do
		add(o, "Slit", "Block", -0.45, 3.2 + k * 0.3, -0.69, 1.1, 0.06, 0.03, "#5a3a24", { lod = "fine" })
	end
	add(o, "Dial", "Cylinder", 0.65, 3.85, -0.68, 0.06, 0.7, 0.7, "#f1e3b5", { rz = HALF_PI, ry = HALF_PI, m = "SmoothPlastic" })
	add(o, "Needle", "Block", 0.65, 3.85, -0.72, 0.05, 0.5, 0.03, "#b23a2e", { rz = 0.5, lod = "fine" })
	add(o, "Knob", "Cylinder", 0.45, 3.15, -0.72, 0.2, 0.28, 0.28, "#2b2b2b", { rz = HALF_PI, ry = HALF_PI, lod = "fine" })
	add(o, "Knob", "Cylinder", 0.85, 3.15, -0.72, 0.2, 0.28, 0.28, "#2b2b2b", { rz = HALF_PI, ry = HALF_PI, lod = "fine" })
	add(o, "Aerial", "Block", 0.9, 5.6, 0.3, 0.1, 3.2, 0.1, "#9e9e9e", { m = "Metal", rz = -0.25 })
	add(o, "AerialTip", "Ball", 1.3, 7.15, 0.3, 0.25, 0.25, 0.25, "#9e9e9e", { m = "Metal", lod = "fine" })
	add(o, "Blink", "Ball", -0.95, 4.55, -0.5, 0.3, 0.3, 0.3, "#ff3b30", { m = "Neon" })
	add(o, "Cable", "Block", 1.35, 2.2, 0, 0.12, 2.6, 0.12, "#222222", { rz = 0.05, lod = "fine" })
	add(o, "Battery", "Block", -0.9, 0.5, -1.6, 0.9, 1, 0.7, "#2e5e3e", { m = "SmoothPlastic" })
	put(out, o, u, y, v, yaw)
end

-- A boot print pressed in the snow or mud (a heel and a sole), along +v.
local function boot(out: { Piece }, u: number, y: number, v: number, yaw: number, winter: boolean)
	local c = if winter then "#b9c6cf" else "#5a4636"
	local o: { Piece } = {}
	add(o, "Print", "Ball", 0, 0, 0.35, 0.95, 0.12, 1.3, c, { s = "Egg", m = if winter then "Snow" else "Ground" })
	add(o, "Print", "Ball", 0, 0, -0.75, 0.8, 0.12, 0.8, c, { s = "Egg", m = if winter then "Snow" else "Ground" })
	put(out, o, u, y, v, yaw)
end

-- A lantern, lit: its frame, warm glass, a ring to hang it by (named "Lamp": lit at night).
local function lantern(out: { Piece }, u: number, y: number, v: number, lit: boolean)
	add(out, "LanternBase", "Block", u, y + 0.15, v, 0.9, 0.3, 0.9, "#2a2622", { m = "Metal" })
	add(out, "LanternGlass", "Block", u, y + 0.85, v, 0.72, 1.1, 0.72, "#ffcf7a", { m = if lit then "Neon" else "Glass", t = 0.15, light = if lit then { colour = "#ffcf7a", range = 12, brightness = 0.7 } else nil })
	for _, c in { { -1, -1 }, { -1, 1 }, { 1, -1 }, { 1, 1 } } do
		add(out, "LanternPost", "Block", u + c[1] * 0.38, y + 0.85, v + c[2] * 0.38, 0.1, 1.1, 0.1, "#2a2622", { m = "Metal", lod = "fine" })
	end
	add(out, "LanternTop", "Wedge", u, y + 1.55, v, 0.9, 0.3, 0.9, "#2a2622", { m = "Metal" })
	add(out, "LanternRing", "Cylinder", u, y + 1.95, v, 0.08, 0.5, 0.5, "#2a2622", { m = "Metal", lod = "fine" })
end

-- A note pinned to a board on a post, the words on it in pencil.
local function note(out: { Piece }, u: number, y: number, v: number, text: string)
	add(out, "NotePost", "Block", u, y + 1.9, v + 0.2, 0.4, 3.8 + 1, 0.4, "#6d4c33", { m = "Wood" })
	add(out, "NoteBoard", "Block", u, y + 3.6, v, 2.6, 2, 0.2, "#7a5a3a", { m = "WoodPlanks" })
	add(out, "Note", "Block", u, y + 3.6, v - 0.12, 2.1, 1.6, 0.04, "#f3ead2", { m = "SmoothPlastic", text = text, tc = "#3a3a46", ts = "none", font = "PermanentMarker", pad = 0.06 })
	add(out, "Pin", "Ball", u, y + 4.3, v - 0.16, 0.18, 0.18, 0.18, "#b23a2e", { lod = "fine" })
end

-- A little table with a cloth on it.
local function table_(out: { Piece }, u: number, y: number, v: number, cloth: string)
	add(out, "Table", "Block", u, y + 2.6, v, 3, 0.2, 2.2, "#8d6b44", { m = "WoodPlanks", solid = true })
	add(out, "Cloth", "Block", u, y + 2.72, v, 3.1, 0.06, 2.3, cloth, { m = "Fabric" })
	for _, c in { { -1, -1 }, { -1, 1 }, { 1, -1 }, { 1, 1 } } do
		add(out, "TableLeg", "Block", u + c[1] * 1.3, y + 1.25, v + c[2] * 0.9, 0.2, 2.5, 0.2, "#6d5233", { m = "Wood" })
	end
end

-- A pie in its dish, lattice on top.
local function pie(out: { Piece }, u: number, y: number, v: number)
	add(out, "PieDish", "Cylinder", u, y + 0.15, v, 0.3, 1.9, 1.9, "#e8e2d6", { rz = HALF_PI, m = "SmoothPlastic" })
	add(out, "Pie", "Cylinder", u, y + 0.42, v, 0.34, 1.7, 1.7, "#d39a4a", { rz = HALF_PI, m = "SmoothPlastic" })
	for k = -1, 1 do
		add(out, "Lattice", "Block", u + k * 0.42, y + 0.62, v, 0.18, 0.08, 1.4, "#e7b765", { lod = "fine" })
		add(out, "Lattice", "Block", u, y + 0.63, v + k * 0.42, 1.4, 0.08, 0.18, "#e7b765", { lod = "fine" })
	end
end

-- Chalk on the ground: a thin pale part with the words on its top (its Top face).
-- (Turned so its front faces up, the words' top toward +v; an arrow drawn in chalk strokes past
-- them, pointing on along +v.)
local function chalk(out: { Piece }, u: number, y: number, v: number, w: number, d: number, text: string, ink: string)
	add(out, "Chalk", "Block", u, y + 0.04, v, w, d, 0.06, "#cfd3d6", { t = 1, rx = HALF_PI, text = text, tc = ink, ts = "none", font = "PermanentMarker", pad = 0.04 })
	local tip = v + d / 2 + 4
	add(out, "Stroke", "Block", u, y + 0.04, v + d / 2 + 1.8, 0.4, 0.06, 4.2, ink, { m = "SmoothPlastic" })
	for _, e in { -1, 1 } do
		add(out, "Stroke", "Block", u + e * 0.8, y + 0.045, tip - 0.8, 0.4, 0.06, 2.4, ink, { ry = -e * 0.75 })
	end
end

-- ---------------------------------------------------------------------------------------------
-- Each quest's things.

-- The giver's own frame (their farm's: u along the road, v into the yard), from shared/SideQuests.
local function giverFrame(q: any): (number, number, number, number, number, number)
	local g = q.giver
	return g.x, g.z, g.ax or 1, g.az or 0, g.ox or 0, g.oz or 1
end

-- A group in a giver's farm frame at (u, v) from where they stand (yard's level).
local function atGiver(id: string, q: any, u: number, v: number, lo: number, hi: number, r: number?): Group
	local gx, gz, ax, az, ox, oz = giverFrame(q)
	-- (Nudged to clear ground in their yard: shared/SideQuests.clearNear.)
	if r then
		u, v = SideQuests.clearNear(q.giver, u, v, r)
	end
	local x, z = gx + ax * u + ox * v, gz + az * u + oz * v
	-- (Turned so its +v runs along the farm's o, into the yard.)
	return group(id, q.id, x, q.giver.y, z, math.atan2(ox, oz), lo, hi)
end

-- A surfboard (Kai's: yellow with a red stripe), lying flat (or stood on its tail) at (u, y, v)
-- turned by `ry`, its nose along +v. flat: lying on the sand, fin up.
function QuestProps.surfboard(out: { Piece }, u: number, y: number, v: number, ry: number, flat: boolean)
	local function put(n: string, s: string, a: number, b: number, c: number, w: number, h: number, d: number, col: string, o: { [string]: any }?)
		local cr, sr = math.cos(ry), math.sin(ry)
		local pu, pv = u + a * cr + c * sr, v - a * sr + c * cr
		local p = add(out, n, s, pu, y + b, pv, w, h, d, col, o)
		p.ry = (p.ry or 0) + ry
		return p
	end
	if flat then
		put("BoardBody", "Ball", 0, 0.14, 0, 1.9, 0.28, 6.6, "#ffd54f", { s = "Egg", m = "SmoothPlastic" })
		put("BoardStripe", "Ball", 0, 0.2, 0.3, 0.5, 0.2, 5.4, "#e53935", { s = "Egg", m = "SmoothPlastic" })
		put("BoardWax", "Block", 0, 0.26, -0.8, 1.0, 0.04, 1.6, "#fff8e1", { m = "Fabric", lod = "fine" })
	end
end

-- A sea turtle hatchling (about a hand long) at (u, y, v) heading `face` (y: its belly).
function QuestProps.hatchling(out: { Piece }, u: number, y: number, v: number, face: number)
	-- (The grown turtles', dark as the young are.)
	local o = Animals.pieces("turtle", { coat = "#3f4d26", mark = "#5d6f38", rim = "#6f7d44", belly = "#c9b581", skin = "#575c39", beak = "#3c3a27" }, { turn = true, k = 0.26 })
	put(out, o, u, y, v, face)
end

local function build(season: string?): { Group }
	local winter = season == "winter"
	local out: { Group } = {}
	local byId = SideQuests.byId

	-- The quest givers themselves (and the mayor and Dex's customers: people with no quest).
	local LOOKS: { [string]: Look } = SideQuests.LOOKS
	for _, q in SideQuests.LIST do
		-- (Old Silas is drawn by client/Catacombs.)
		if q.giver and not q.secret and not (q.giver :: any).drawn then
			local g = q.giver
			local _, _, _, _, ox, oz = giverFrame(q)
			-- Facing out of the yard, toward the road you drive up.
			local gr = group(`giver:{q.id}`, q.id, g.x, g.y, g.z, math.atan2(-ox, -oz), 0, DONE)
			gr.folk = LOOKS[q.id]
			gr.name = g.name
			table.insert(out, gr)
		end
	end

	-- 1. Runaway Cows: Daisy, Clover and Biscuit out in the fields (until found), then back in
	-- the yard beside Farmer Mabel; a broken bit of fence where they got out, until all are home.
	do
		local q = byId.cows
		local names = { "Daisy", "Clover", "Biscuit" }
		for k, s in q.steps do
			local yaw = hash(k, 31) * math.pi * 2
			local gr = group(`cow:{k}`, q.id, s.x, ground(s.x, s.z), s.z, yaw, 0, k)
			cow(gr.pieces, 0, 0, 0, 0, k)
			gr.name = names[k]
			table.insert(out, gr)
			-- Back home: in the dairy's pen with the others (FarmProps' dairy: a fence from u 4 to 30
			-- on the barn's side, v -54 to -26), along its back rail.
			local f = q.giver.farm
			local flip = FarmProps.flip(f.seed)
			local home = atGiver(`cowHome:{k}`, q, flip * (10 + (k - 1) * 7) - q.giver.u, -30 - q.giver.v, k + 1, DONE, 2.6)
			cow(home.pieces, 0, 0, 0, math.pi + (k - 2) * 0.15, k)
			home.name = names[k]
			table.insert(out, home)
		end
		local fence = atGiver("cowFence", q, 12, -2, 0, #q.steps, 4.5)
		local F = fence.pieces
		-- A post snapped off, one rail down and one hanging, hoof prints going out.
		add(F, "Post", "Block", -3, 1.6, 0, 0.6, 3.2, 0.6, "#7a5236", { m = "Wood", solid = true })
		add(F, "PostStump", "Block", 3, 0.6, 0, 0.6, 1.2, 0.6, "#7a5236", { m = "Wood" })
		add(F, "PostTop", "Block", 3.6, 0.35, 1.2, 0.6, 0.6, 2.2, "#7a5236", { m = "Wood", ry = 0.4 })
		add(F, "Rail", "Block", 0.2, 0.25, -0.8, 6.2, 0.45, 0.35, "#8d6b44", { m = "Wood", ry = 0.12 })
		add(F, "Rail", "Block", 0.1, 1.8, 0, 6.4, 0.45, 0.35, "#8d6b44", { m = "Wood", rz = -0.35 })
		for k = 1, 5 do
			add(F, "Hoof", "Ball", -1 + k * 0.6, -0.02, -1.5 - k * 1.6, 0.7, 0.1, 0.8, if winter then "#b9c6cf" else "#5a4636", { s = "Egg", m = if winter then "Snow" else "Ground" })
		end
		table.insert(out, fence)
	end

	-- 2. Still Warm: Gran Otto holds the pie until it's delivered; the mayor waits by Highvale's
	-- fountain, and has it on a table once it's there.
	do
		local q = byId.pie
		local s = q.steps[1]
		-- The fountain's middle is the square's: the spot is 18 out each way. The mayor stands on
		-- the path facing the fountain, beside the spot; the table at his side.
		local mid = (Landscape.CITY_LINES[1] + Landscape.CITY_LINES[2]) / 2
		local yaw = facing(s.x, s.z, mid, mid)
		local mayor = group("mayor", q.id, s.x, s.y + 0.3, s.z, yaw + math.pi, 0, DONE)
		mayor.folk = SideQuests.LOOKS.mayor
		mayor.name = "Mayor Bellweather"
		mayor.hold = { lo = 2, hi = DONE, what = "pie" }
		table.insert(out, mayor)
		local tbl = group("mayorTable", q.id, s.x, s.y + 0.3, s.z, yaw + math.pi, 0, DONE)
		table_(tbl.pieces, 3.6, 0, 0.4, "#c62828")
		add(tbl.pieces, "Plate", "Cylinder", 3.6, 2.82, 0.4, 0.08, 1.4, 1.4, "#fafafa", { rz = HALF_PI })
		add(tbl.pieces, "Card", "Block", 3.6, 3.2, 1.1, 1.5, 0.8, 0.06, "#fff8e1", { text = "FOR THE MAYOR", tc = "#8a1c1c", ts = "none", font = "Fondamento", rx = 0.3, pad = 0.05 })
		table.insert(out, tbl)
		-- (The giver holds the pie while it's still to go: client/QuestFolk reads hold.)
	end

	-- 3. Hats Off: the scarecrows' straw hats on the verge of the Farm Loop, each where it landed.
	do
		local q = byId.hats
		local bands = { "#b23a2e", "#2e5e8e", "#3a7a3a", "#7a3a7a" }
		for k, s in q.steps do
			local gr = group(`hat:{k}`, q.id, s.x, ground(s.x, s.z), s.z, hash(k, 51) * math.pi * 2, 0, k)
			strawHat(gr.pieces, 0, 0.05, 0, 0.32 + hash(k, 52) * 0.3, bands[k])
			tuft(gr.pieces, 0, 0, 0, winter, 300 + k)
			table.insert(out, gr)
		end
	end

	-- 4. Rush Hour: Dex's trolley of parcels (one fewer for each delivered) and the three people
	-- waiting at their doors, holding their parcel once it's come.
	do
		local q = byId.courier
		local trolley = atGiver("trolley", q, 3.2, 1.2, 0, DONE)
		local T = trolley.pieces
		add(T, "Deck", "Block", 0, 0.45, 0, 2.6, 0.2, 2, "#455a64", { m = "Metal" })
		add(T, "Back", "Block", 0, 2.2, 0.95, 2.4, 3.4, 0.12, "#455a64", { m = "Metal" })
		add(T, "Handle", "Block", 0, 4.0, 1.15, 2.2, 0.2, 0.2, "#212121", { m = "Rubber" })
		for _, e in { -1, 1 } do
			add(T, "Wheel", "Cylinder", e * 1.35, 0.5, 0.75, 0.35, 1, 1, "#212121", { m = "Rubber" })
			add(T, "Hub", "Cylinder", e * 1.55, 0.5, 0.75, 0.1, 0.4, 0.4, "#9e9e9e", { m = "Metal", lod = "fine" })
			add(T, "Rail", "Block", e * 1.2, 2.25, 1.0, 0.14, 3.6, 0.16, "#37474f", { m = "Metal" })
		end
		table.insert(out, trolley)
		-- The parcels on it: three, then two, then one.
		for k = 1, 3 do
			local p = atGiver(`trolleyParcel:{k}`, q, 3.2, 1.2, 0, k)
			-- (Parcel k is gone once step k + 1 has begun: the top one first.)
			p.hi = 3 - k + 1
			parcel(p.pieces, 0, 0.55 + (k - 1) * 1.05, -0.05, 2.1 - k * 0.2, 1.05, 1.5, (k - 2) * 0.12)
			table.insert(out, p)
		end
		local who = { "courierA", "courierB", "courierC" }
		local names = { "Rosa", "Mr. Finch", "Kip" }
		local mid = (Landscape.CITY_LINES[1] + Landscape.CITY_LINES[2]) / 2
		for k, s in q.steps do
			-- Standing on the spot, facing the street's middle line they're nearest (the way a
			-- driver comes up), the parcel in their arms once it's come.
			local yaw = facing(s.x, s.z, mid, s.z)
			local lines = Landscape.CITY_LINES
			local bestD, bx, bz = math.huge, s.x, s.z
			for _, l in lines do
				if math.abs(s.x - l) < bestD then
					bestD, bx, bz = math.abs(s.x - l), l, s.z
				end
				if math.abs(s.z - l) < bestD then
					bestD, bx, bz = math.abs(s.z - l), s.x, l
				end
			end
			yaw = facing(s.x, s.z, bx, bz)
			local gr = group(`recipient:{k}`, q.id, s.x, s.y + 0.3, s.z, yaw, 0, DONE)
			gr.folk = SideQuests.LOOKS[who[k]]
			gr.name = names[k]
			gr.hold = { lo = k + 1, hi = DONE, what = "parcel" }
			table.insert(out, gr)
		end
	end

	-- 5. Hay Day: (Juno's own farm has its loaded wagon: FarmProps' hay farm.) An empty pallet with
	-- a sign at each neighbour's gate, stacked with bales once you've been.
	do
		local q = byId.hay
		for k, s in q.steps do
			-- At the neighbour's yard front beside the drive (the spot), on clear ground in their
			-- yard, square to it, the sign facing the road.
			local f = (s :: any).farm
			local u, v = SideQuests.clearInFarm(f, 9, -46, 4.5)
			local x, z = f.x + f.ax * u + f.ox * v, f.z + f.az * u + f.oz * v
			-- (+v toward the road: -o.)
			local yaw = math.atan2(-f.ox, -f.oz)
			local gr = group(`hayDrop:{k}`, q.id, x, f.y, z, yaw, 0, DONE)
			pallet(gr.pieces, 0, 0, 0, 5, 4)
			postSign(gr.pieces, 0, 0, -2.8, 4.4, "HAY PLEASE!", "#e9dcc0", "#5a3a24")
			table.insert(out, gr)
			local full = group(`hayStack:{k}`, q.id, x, f.y, z, yaw, k + 1, DONE)
			squareBale(full.pieces, 0, 1.05, -0.6, 0)
			squareBale(full.pieces, 0, 1.05, 0.7, 0)
			squareBale(full.pieces, 0, 3.05, 0, HALF_PI)
			table.insert(out, full)
		end
	end

	-- 6. Picture Perfect: a tripod and a VIEWPOINT sign at each gorge's view.
	do
		local q = byId.photos
		for k, s in q.steps do
			-- Looking back down the gorge (the road comes up it toward the farmland).
			local road = Landscape.ROADS[Landscape.FARM_ROAD + k]
			local p0 = road[math.floor(#road * 0.6)]
			local yaw = facing(s.x, s.z, p0[1], p0[2])
			-- Off the road onto its verge, the sign beside it.
			local side = Landscape.SHOULDER + 2
			local c, sn = math.cos(yaw), math.sin(yaw)
			local x, z = s.x + c * side, s.z - sn * side
			local gr = group(`viewpoint:{k}`, q.id, x, ground(x, z), z, yaw, 0, DONE)
			tripod(gr.pieces, 0, -0.2, 0, 0)
			postSign(gr.pieces, 3.6, -0.4, -1.5, 4.6, "VIEWPOINT", "#3e5c76", "#ffffff")
			table.insert(out, gr)
		end
	end

	-- Secret: Strange Signals (shared/StarCircle). Four crop circles, each with its star sign burned
	-- in (the first from the start, each next from the step heading to it), the radio by the silo,
	-- the old field radios at three cliff camps, and the falling star's crater in the south woods.
	do
		local q = byId.circle
		local flat = if winter then "Snow" else "Grass"
		local c = if winter then "#a9b9c4" else "#d8c07a"
		local edge = if winter then "#93a5b2" else "#b89a52"
		local burnt = if winter then "#6f7d88" else "#6b5233"
		local function cropCircle(id: string, s: any, lo: number, sign: any, turn: number)
			local gr = group(id, q.id, s.x, 0, s.z, 0, lo, DONE)
			-- Rings of flattened crop: segments round each, each on the ground under it.
			local function ring(r: number, w: number, cx: number, cz: number)
				local n = math.max(8, math.floor(r * math.pi * 2 / 2.6))
				for k = 0, n - 1 do
					local a = (k + 0.5) / n * math.pi * 2
					local u, v = cx + math.cos(a) * r, cz + math.sin(a) * r
					local seg = r * math.pi * 2 / n + 0.35
					add(gr.pieces, "Flat", "Block", u, ground(s.x + u, s.z + v) + 0.02, v, w, 0.5, seg, if k % 2 == 0 then c else edge, { ry = -a, m = flat })
				end
			end
			ring(17, 2.4, 0, 0)
			ring(10, 1.6, 0, 0)
			-- Three small circles round the outside, a spoke to each.
			for k = 0, 2 do
				local a = k / 3 * math.pi * 2 + 0.3 + turn
				local cx, cz = math.cos(a) * 25, math.sin(a) * 25
				ring(3.4, 1.4, cx, cz)
				for t = 0, 2 do
					local r = 18.6 + t * 1.7
					local u, v = math.cos(a) * r, math.sin(a) * r
					add(gr.pieces, "Flat", "Block", u, ground(s.x + u, s.z + v) + 0.02, v, 1.2, 0.5, 1.9, edge, { ry = -a, m = flat })
				end
			end
			-- The star sign burned into the middle: its stars scorched discs, its lines scorched
			-- strips between them (8 across, inside the inner ring).
			local R = 7.2
			local function pt(i: number): (number, number)
				local st = sign.stars[i]
				return st[1] * R, -st[2] * R
			end
			for _, l in sign.lines do
				local u0, v0 = pt(l[1])
				local u1, v1 = pt(l[2])
				local du, dv = u1 - u0, v1 - v0
				local len = math.sqrt(du * du + dv * dv)
				local mu, mv = (u0 + u1) / 2, (v0 + v1) / 2
				add(gr.pieces, "Burn", "Block", mu, ground(s.x + mu, s.z + mv) + 0.04, mv, 0.45, 0.5, len, burnt, { ry = math.atan2(du, dv), m = flat })
			end
			for i = 1, #sign.stars do
				local u, v = pt(i)
				add(gr.pieces, "Burn", "Cylinder", u, ground(s.x + u, s.z + v) + 0.05, v, 0.5, 1.6, 1.6, burnt, { rz = HALF_PI, m = flat })
			end
			table.insert(out, gr)
		end
		-- Circle 1 (the chain's start) and circles 2 to 4 (steps 3 to 5).
		cropCircle("cropCircle", q.steps[1], 0, StarCircle.SIGNS[1], 0)
		for k = 2, 4 do
			cropCircle(`cropCircle{k}`, q.steps[k + 1], k + 1, StarCircle.SIGNS[k], k * 0.7)
		end
		local r = q.steps[2]
		local rg = group("radio", q.id, r.x, ground(r.x, r.z), r.z, facing(r.x, r.z, 0, 0), 0, DONE)
		radio(rg.pieces, 0, SINK - 0.6, 0, 0)
		rg.blink = true
		table.insert(out, rg)
		-- The camps' old field radios: a trestle table with the set on it, a folding chair, a
		-- tall guyed aerial mast and a battery box, facing out from the cliff.
		for _, rd in StarCircle.RADIOS do
			local st: any = nil
			for _, x in q.steps do
				if x.needs == StarCircle.tuneKey(rd.kind) then
					st = x
				end
			end
			local camp: any = nil
			for _, cp in Landscape.CAMPS do
				if cp.kind == rd.kind then
					camp = cp
				end
			end
			-- (Ahead: away from the cliff, toward the camp's track.)
			local yaw = math.atan2(-camp.ox, -camp.oz)
			local g = group(`campRadio_{rd.kind}`, q.id, st.x, st.y, st.z, yaw, 0, DONE)
			local P = g.pieces
			local wood, dark = "#8d6b44", "#5a3a24"
			add(P, "Top", "Block", 0, 2.7, 0, 5, 0.25, 2.6, wood, { m = "WoodPlanks", solid = true })
			for _, su in { -2.1, 2.1 } do
				for _, sv in { -1, 1 } do
					add(P, "Leg", "Block", su, 1.3, sv, 0.25, 2.6, 0.25, dark, { m = "Wood", rx = sv * 0.12 })
				end
				add(P, "Rail", "Block", su, 0.7, 0, 0.18, 0.18, 2.1, dark, { m = "Wood", lod = "fine" })
			end
			-- The set: a big valve radio with a glowing dial, headphones beside it.
			add(P, "Set", "Block", 0.4, 3.85, 0.3, 2.6, 2.05, 1.5, "#4a3a2a", { m = "Wood" })
					for _, side in { -1, 1 } do
						add(P, "Eye", "Wedge", side * 0.28, 4.75, -4.62, 0.3, 0.25, 0.05, "#2a1a10", { m = "SmoothPlastic", rx = HALF_PI, lod = "fine" })
					end
					add(P, "Grin", "Block", 0, 4.35, -4.62, 0.7, 0.14, 0.05, "#2a1a10", { m = "SmoothPlastic", lod = "fine" })
			add(P, "DialGlow", "Block", 0.85, 4.25, -0.51, 1.1, 0.5, 0.04, "#ffcf6b", { m = "Neon" })
			add(P, "Needle", "Block", 0.7, 4.25, -0.54, 0.05, 0.45, 0.02, "#b23a2e", { lod = "fine" })
			add(P, "Grille", "Block", -0.35, 3.6, -0.51, 0.9, 1, 0.04, "#c9b48a", { m = "Fabric" })
			for k = 0, 2 do
				add(P, "Knob", "Cylinder", 0.45 + k * 0.4, 3.35, -0.58, 0.18, 0.3, 0.3, "#1a1a1a", { rz = HALF_PI, ry = HALF_PI, lod = "fine" })
			end
			add(P, "Blink", "Ball", -0.75, 4.55, -0.5, 0.26, 0.26, 0.26, "#ff3b30", { m = "Neon" })
			add(P, "Phones", "Cylinder", -1.7, 2.95, -0.2, 0.25, 0.9, 0.9, "#222222", { rz = HALF_PI, lod = "fine" })
			add(P, "Phones", "Cylinder", -1.7, 2.95, 0.5, 0.25, 0.9, 0.9, "#222222", { rz = HALF_PI, lod = "fine" })
			add(P, "Band", "Block", -1.7, 3.25, 0.15, 0.18, 0.1, 0.8, "#444444", { lod = "fine" })
			add(P, "Notebook", "Block", 1.7, 2.86, -0.6, 0.9, 0.06, 1.2, "#e8dcc0", { ry = 0.2, m = "SmoothPlastic", lod = "fine" })
			-- The chair, pulled out in front.
			add(P, "Seat", "Block", 0, 1.6, -2.1, 1.6, 0.18, 1.5, "#3f5b3a", { m = "Fabric" })
			add(P, "Back", "Block", 0, 2.6, -2.85, 1.6, 1.4, 0.15, "#3f5b3a", { m = "Fabric", rx = -0.12 })
			for _, cu in { -0.7, 0.7 } do
				add(P, "ChairLeg", "Block", cu, 0.8, -2.1, 0.12, 1.75, 0.12, "#7a7a7a", { m = "Metal", rx = 0.35 })
				add(P, "ChairLeg", "Block", cu, 0.8, -2.1, 0.12, 1.75, 0.12, "#7a7a7a", { m = "Metal", rx = -0.35 })
			end
			-- The battery box and the cable up to the set.
			add(P, "Battery", "Block", 2.4, 0.55, 1.4, 1.4, 1.1, 1, "#2e5e3e", { m = "SmoothPlastic", solid = true })
			add(P, "Cable", "Block", 2.4, 1.9, 1.1, 0.12, 2.2, 0.12, "#222222", { lod = "fine" })
			-- The mast behind, with its cross arms and three guy wires.
			local mu, mv = -1.5, 3.6
			add(P, "Mast", "Cylinder", mu, 7, mv, 14, 0.35, 0.35, "#9e9e9e", { rz = HALF_PI, m = "Metal", solid = true })
			for k, h in { 10.5, 12.6 } do
				add(P, "Arm", "Block", mu, h, mv, 3.2 - k * 0.8, 0.12, 0.12, "#9e9e9e", { m = "Metal" })
			end
			add(P, "MastTip", "Ball", mu, 14.1, mv, 0.4, 0.4, 0.4, "#ff3b30", { m = "Neon" })
			for k = 0, 2 do
				local a = k / 3 * math.pi * 2 + 0.4
				local gu, gv = mu + math.cos(a) * 6, mv + math.sin(a) * 6
				local du, dv, dy = gu - mu, gv - mv, -11
				local len = math.sqrt(du * du + dv * dv + dy * dy)
				local horiz = math.sqrt(du * du + dv * dv)
				add(P, "Guy", "Block", (mu + gu) / 2, 6.5, (mv + gv) / 2, 0.06, 0.06, len, "#cfcfcf", {
					ry = math.atan2(du, dv),
					rx = math.atan2(11, horiz),
					lod = "fine",
				})
				add(P, "Peg", "Block", gu, 0.2, gv, 0.25, 0.6, 0.25, dark, { m = "Wood", lod = "fine" })
			end
			g.blink = true
			table.insert(out, g)
		end
		-- The crater: a ring of thrown-up earth, scorched ground, steaming rocks and the fallen star
		-- glowing at its heart (shown once the star's fallen; the smoke and light: client/StarCircle).
		local cr = q.steps[#q.steps]
		local cg = group("starCrater", q.id, cr.x, cr.y, cr.z, 0, #q.steps, DONE)
		local C = cg.pieces
		local soil = if winter then "#7c7a78" else "#6b5139"
		local scorch = if winter then "#55575e" else "#2f2620"
		-- (Scorched ground in tiles that follow the slope, darker toward the middle.)
		for iu = -3, 3 do
			for iv = -3, 3 do
				local u, v = iu * 3.2, iv * 3.2
				local d = math.sqrt(u * u + v * v)
				if d < 10.5 then
					add(C, "Scorch", "Block", u, under(cg, u, v) + 0.03, v, 3.3, 0.4, 3.3, if d < 5 then scorch else soil, { m = "Ground" })
				end
			end
		end
		-- The thrown-up rim, low and lumpy, and clods flung out past it.
		for k = 0, 35 do
			local a = k / 36 * math.pi * 2
			local rr = 11.6 + (k % 3) * 0.35
			local u, v = math.cos(a) * rr, math.sin(a) * rr
			add(C, "Rim", "Ball", u, under(cg, u, v), v, 3.6, 0.9 + (k % 4) * 0.18, 3.2, soil, { s = "Egg", ry = -a, m = "Ground" })
		end
		for k = 0, 9 do
			local a = k / 10 * math.pi * 2 + 0.31
			local rr = 15 + (k % 3) * 2.2
			local u, v = math.cos(a) * rr, math.sin(a) * rr
			add(C, "Clod", "Ball", u, under(cg, u, v) + 0.1, v, 1.2, 0.6, 0.9, soil, { s = "Egg", ry = a, m = "Ground", lod = "fine" })
		end
		for k = 0, 6 do
			local a = k / 7 * math.pi * 2 + 0.5
			local d = 6 + (k % 3)
			local u, v = math.cos(a) * d, math.sin(a) * d
			add(C, "Rock", "Ball", u, under(cg, u, v) + 0.4, v, 1.6 + (k % 2) * 0.8, 1.2, 1.4, "#4a4a52", { s = "Egg", ry = a, m = "Basalt" })
		end
		add(C, "Star", "Ball", 0, under(cg, 0, 0) + 0.5, 0, 3, 3, 3, "#fff3c4", { m = "Neon" })
		for k = 0, 3 do
			local a = k / 4 * math.pi * 2 + 0.2
			local u, v = math.cos(a) * 2.2, math.sin(a) * 2.2
			add(C, "Shard", "Block", u, under(cg, u, v) + 1, v, 0.5, 1.8, 0.5, "#c9b8ff", { m = "Neon", ry = a, rz = 0.4, lod = "fine" })
		end
		table.insert(out, cg)
	end

	-- Secret: The Founder's Key. Scratches on the back of the HIGHVALE sign, a chalk arrow at the
	-- city's last street, and the key under the square's bench (until it's found).
	do
		local q = byId.cityKey
		local s1, s2 = q.steps[1], q.steps[2]
		local lay = Lantern.current()
		local mill = q.steps[#q.steps - 1] -- (the windmill's gate, where the miller walks)
		local s3 = mill
		local mid = (Landscape.CITY_LINES[1] + Landscape.CITY_LINES[2]) / 2
		-- The sign's back faces the square's middle: a small brass plate scratched with the words.
		-- (The sign itself: shared/Downtown, at (sc, sc) from the square's middle, 2 thick, its
		-- foot 3 up; the clue's spot is 8 behind it each way.)
		local sx, sz = s1.x + 8, s1.z + 8
		local yaw = facing(sx, sz, mid, mid)
		local sg = group("signScratch", q.id, sx, s1.y, sz, yaw, 0, DONE)
		add(sg.pieces, "Scratch", "Block", 0, 5.45, 1.08, 7, 2.4, 0.12, "#56677a", { m = "Metal", text = "the key sleeps where the city ends", tc = "#d9e2ec", ts = "none", font = "PermanentMarker", pad = 0.06, both = true })
		table.insert(out, sg)
		-- The chalk arrow, on the last street's sidewalk, pointing along it back toward the square.
		local yaw2 = facing(s2.x, s2.z, s2.x, mid)
		local ch = group("chalkArrow", q.id, s2.x, s2.y + 0.3, s2.z, yaw2, 0, DONE)
		chalk(ch.pieces, 0, 0, -2, 7, 4.5, "rest where it all began", "#f2f2f2")
		table.insert(out, ch)
		-- The brass key under the bench (on the path), with a glint (client/SideQuests' clue).
		local kg = group("brassKey", q.id, s3.x, s3.y + 0.35, s3.z, 0.6, 0, DONE - 1)
		local K = kg.pieces
		add(K, "KeyBow", "Cylinder", -0.55, 0.08, 0, 0.14, 0.75, 0.75, "#d4a72c", { rz = HALF_PI, m = "Metal" })
		add(K, "KeyHole", "Cylinder", -0.55, 0.1, 0, 0.16, 0.32, 0.32, "#5a4a2a", { rz = HALF_PI, m = "Metal", lod = "fine" })
		add(K, "KeyShaft", "Block", 0.35, 0.08, 0, 1.2, 0.14, 0.18, "#d4a72c", { m = "Metal" })
		add(K, "KeyBit", "Block", 0.8, 0.08, 0.22, 0.3, 0.14, 0.3, "#d4a72c", { m = "Metal" })
		add(K, "KeyBit", "Block", 0.55, 0.08, 0.2, 0.15, 0.14, 0.25, "#d4a72c", { m = "Metal" })
		table.insert(out, kg)

		-- The long chain's clues (shared/CityKey): they stand there from the start, for anyone to
		-- wonder at; only the chain makes sense of them.
		local k = CityKey.spots()
		local LAWN = 0.65 -- the square's lawn over its paving
		local stone, dkStone, brass, iron = "#b9b2a6", "#8e877b", "#c9a227", "#2f3338"
		-- The weather vane on its iron post in the lawn: a cockerel-free arrow, N E S W letters,
		-- its tail cut into a 9; turned to point toward the bookshop.
		do
			local yaw = facing(k.vane.x, k.vane.z, k.books.x, k.books.z)
			local g = group("cityVane", q.id, k.vane.x, k.vane.y + LAWN, k.vane.z, yaw, 0, DONE)
			local P = g.pieces
			add(P, "VaneBase", "Cylinder", 0, 0.3, 0, 0.6, 2.4, 2.4, dkStone, { rz = HALF_PI, m = "Slate", solid = true })
			add(P, "VaneFoot", "Cylinder", 0, 0.9, 0, 0.7, 1.2, 1.2, iron, { rz = HALF_PI, m = "Metal" })
			add(P, "VanePost", "Cylinder", 0, 6, 0, 10.4, 0.4, 0.4, iron, { rz = HALF_PI, m = "Metal", solid = true })
			for _, h in { 2.4, 9.2 } do
				add(P, "VaneCollar", "Cylinder", 0, h, 0, 0.35, 0.65, 0.65, iron, { rz = HALF_PI, m = "Metal", lod = "fine" })
			end
			-- The compass arms and their letters (N toward -z of the world: the vane turns, they don't).
			local letters = { { "N", 0, -1 }, { "E", 1, 0 }, { "S", 0, 1 }, { "W", -1, 0 } }
			for _, l in letters do
				-- (World directions into the group's frame.)
				local c, sn = math.cos(-yaw), math.sin(-yaw)
				local du, dv = l[2] * c + l[3] * sn, -l[2] * sn + l[3] * c
				add(P, "VaneArm", "Block", du * 0.9, 9.9, dv * 0.9, 0.1, 0.1, 1.8, iron, { ry = math.atan2(du, dv), m = "Metal" })
				add(P, "VaneLetter", "Block", du * 2, 9.9, dv * 2, 0.9, 0.9, 0.06, brass, { ry = math.atan2(du, dv) + HALF_PI, m = "Metal", text = l[1], tc = "#2f3338", ts = "none", font = "Oswald", pad = 0.02, both = true })
			end
			-- The arrow on top, pointing ahead (+v), its tail a flat 9.
			add(P, "VaneShaft", "Block", 0, 11.2, 0, 0.12, 0.12, 4.6, iron, { m = "Metal" })
			add(P, "VaneHead", "Wedge", 0, 11.2, 2.7, 0.1, 0.9, 1, iron, { m = "Metal", rx = HALF_PI })
			add(P, "VaneTail", "Block", 0, 11.25, -2.5, 1.2, 1.5, 0.08, brass, { m = "Metal", text = "9", tc = "#2f3338", ts = "none", font = "Oswald", pad = 0.02, both = true, ry = HALF_PI })
			add(P, "VaneCap", "Ball", 0, 11.2, 0, 0.35, 0.35, 0.35, brass, { m = "Metal" })
			table.insert(out, g)
		end
		-- The bookshop's book return: a blue drop box by its door, a yellowed slip poking out.
		do
			local b = k.books
			local g = group("bookReturn", q.id, b.x, b.y, b.z, b.yaw + math.pi, 0, DONE)
			local P = g.pieces
			add(P, "ReturnBox", "Block", 0, 1.9, 0, 2.2, 3, 1.8, "#2b5ea8", { m = "Metal", solid = true })
			add(P, "ReturnTop", "Cylinder", 0, 3.4, 0, 1.8, 2.2, 2.2, "#2b5ea8", { rz = HALF_PI, ry = HALF_PI, m = "Metal" })
			add(P, "ReturnSlot", "Block", 0, 2.85, -0.92, 1.4, 0.28, 0.06, "#14284a", { m = "Metal" })
			add(P, "ReturnSign", "Block", 0, 1.9, -0.93, 1.8, 0.9, 0.04, "#f2efe6", { m = "SmoothPlastic", text = "BOOK RETURN", tc = "#14284a", ts = "none", font = "Oswald", pad = 0.08 })
			add(P, "ReturnFoot", "Block", 0, 0.2, 0, 2.4, 0.4, 2, "#1d3f73", { m = "Metal" })
			add(P, "Slip", "Block", 0.25, 2.95, -1.02, 0.7, 0.5, 0.03, "#efe2b8", { m = "SmoothPlastic", rz = 0.15, text = "OVERDUE", tc = "#8a2a1e", ts = "none", font = "PermanentMarker", pad = 0.05 })
			table.insert(out, g)
		end
		-- The bus stop's map: a route board on a post beside the shelter, a pin hole marked 3.
		do
			local bs = k.bus
			local g = group("busMap", q.id, bs.x, bs.y, bs.z, bs.yaw, 0, DONE)
			local P = g.pieces
			-- (Beside the shelter, toward the street's end: its own spot on the furniture line.)
			local u = -9
			add(P, "MapPost", "Block", u - 1.4, 2.6, 0, 0.25, 5.2, 0.25, "#8c969e", { m = "Metal", solid = true })
			add(P, "MapPost", "Block", u + 1.4, 2.6, 0, 0.25, 5.2, 0.25, "#8c969e", { m = "Metal", solid = true })
			add(P, "MapFrame", "Block", u, 3.6, 0, 3.4, 2.6, 0.25, "#163a63", { m = "Metal" })
			add(P, "Map", "Block", u, 3.6, 0, 3.1, 2.3, 0.32, "#f2efe6", { m = "SmoothPlastic", text = "ROUTE MAP\n\u{25CF} 3", tc = "#163a63", ts = "none", font = "Oswald", pad = 0.1, both = true })
			add(P, "Pin", "Ball", u + 0.9, 3.2, 0.2, 0.18, 0.18, 0.18, "#e53935", { m = "SmoothPlastic", lod = "fine" })
			table.insert(out, g)
		end
		-- The drain cover at the corner: a big cast-iron disc, flush, the rhyme round its rim.
		do
			local mh = k.manhole
			local g = group("drainCover", q.id, mh.x, mh.y, mh.z, 0, 0, DONE)
			local P = g.pieces
			add(P, "Cover", "Cylinder", 0, 0.02, 0, 0.12, 4.4, 4.4, "#3a3d42", { rz = HALF_PI, m = "DiamondPlate" })
			add(P, "CoverRim", "Cylinder", 0, 0.01, 0, 0.1, 4.9, 4.9, "#2a2c30", { rz = HALF_PI, m = "Metal" })
			add(P, "CoverText", "Block", 0, 0.09, 0, 3, 3, 0.04, "#3a3d42", { m = "Metal", rx = HALF_PI, text = "WHERE RINGS IN WINDOWS SHINE AND GLOW, ASK THE JEWELLER WHAT THEY KNOW", tc = "#c9c2b0", ts = "none", font = "Oswald", pad = 0.08, both = true })
			table.insert(out, g)
		end
		-- The jeweller's sandwich board on the sidewalk.
		do
			local j = k.jeweller
			local g = group("jewellerBoard", q.id, j.x, j.y, j.z, j.yaw, 0, DONE)
			local P = g.pieces
			for _, side in { -1, 1 } do
				add(P, "Board", "Block", 0, 1.9, side * 0.45, 2.4, 3.4, 0.12, "#1e1e22", { m = "Wood", rx = side * 0.14, text = "WE BUY\nOLD KEYS\nask for lot 5", tc = "#f5e6b8", ts = "none", font = "PermanentMarker", pad = 0.12, both = true })
				add(P, "BoardFrame", "Block", 0, 3.65, side * 0.2, 2.6, 0.18, 0.18, "#b08d3a", { m = "Wood" })
			end
			table.insert(out, g)
		end
		-- The stone pigeon on its plinth in the lawn, its beak toward the plaque's bench.
		do
			local pg = k.pigeon
			local yaw = facing(pg.x, pg.z, k.plaque.x, k.plaque.z)
			local g = group("pigeonStatue", q.id, pg.x, pg.y + LAWN, pg.z, yaw, 0, DONE)
			local P = g.pieces
			add(P, "Plinth", "Block", 0, 0.25, 0, 3.6, 0.5, 3.6, dkStone, { m = "Slate", solid = true })
			add(P, "Plinth", "Block", 0, 1.9, 0, 2.8, 2.8, 2.8, stone, { m = "Slate", solid = true })
			add(P, "PlinthCap", "Block", 0, 3.45, 0, 3.2, 0.3, 3.2, dkStone, { m = "Slate" })
			add(P, "Carving", "Block", 0, 1.9, 0, 1.4, 1.6, 2.9, stone, { m = "Slate", text = "7", tc = "#5d574d", ts = "none", font = "Oswald", pad = 0.02, both = true })
			-- The pigeon: body, breast, head, beak, tail, wings, feet.
			local bird = "#a39d93"
			add(P, "Body", "Ball", 0, 4.6, -0.1, 1.5, 1.3, 2.2, bird, { s = "Egg", m = "Slate" })
			add(P, "Breast", "Ball", 0, 4.8, 0.6, 1.3, 1.3, 1.2, bird, { m = "Slate" })
			add(P, "Head", "Ball", 0, 5.75, 0.95, 0.85, 0.85, 0.85, bird, { m = "Slate" })
			add(P, "Beak", "Block", 0, 5.65, 1.5, 0.22, 0.2, 0.45, "#7e776c", { m = "Slate" })
			add(P, "Tail", "Block", 0, 4.75, -1.4, 0.9, 0.2, 1, bird, { m = "Slate", rx = -0.35 })
			for _, side in { -1, 1 } do
				add(P, "Wing", "Ball", side * 0.7, 4.75, -0.2, 0.35, 1, 1.9, "#968f84", { s = "Egg", m = "Slate", rz = side * 0.2 })
				add(P, "Eye", "Ball", side * 0.36, 5.85, 1.2, 0.14, 0.14, 0.14, "#3a3631", { m = "Slate", lod = "fine" })
				add(P, "Foot", "Block", side * 0.3, 3.75, 0.1, 0.18, 0.3, 0.6, "#7e776c", { m = "Slate", lod = "fine" })
			end
			table.insert(out, g)
		end
		-- The plaque on the bench's back (the bench across the fountain from the key's).
		do
			local pl = k.plaque
			local g = group("benchPlaque", q.id, pl.x, pl.y, pl.z, HALF_PI, 0, DONE)
			-- (Downtown's bench: its back 1.05 behind the seat's middle, boards at 3.05 and 3.75 up.)
			add(g.pieces, "Plaque", "Block", 0, 3.4, -0.95, 1.8, 0.5, 0.06, brass, { m = "Metal", text = "FOR THE FOUNDER", tc = "#3a2a10", ts = "none", font = "Oswald", pad = 0.04, both = true })
			table.insert(out, g)
		end
		-- The hatch by the fountain: an iron plate in the lawn with four brass dials, each marked
		-- with its clue's picture; open (a ladder down into the glow) once the vault's done.
		do
			local h = k.hatch
			local yaw = facing(h.x, h.z, mid, mid)
			local closed = group("vaultHatch", q.id, h.x, h.y + LAWN, h.z, yaw, 0, #q.steps)
			local P = closed.pieces
			add(P, "HatchFrame", "Block", 0, 0.05, 0, 4.6, 0.3, 4.6, dkStone, { m = "Slate" })
			add(P, "Hatch", "Block", 0, 0.22, 0, 3.8, 0.12, 3.8, iron, { m = "DiamondPlate" })
			add(P, "HatchHandle", "Block", 0, 0.34, -1.4, 1.2, 0.12, 0.2, brass, { m = "Metal", lod = "fine" })
			for i = 1, #CityKey.DIALS do
				local u = -1.35 + (i - 1) * 0.9
				add(P, "Dial", "Cylinder", u, 0.3, 0.9, 0.12, 0.7, 0.7, brass, { rz = HALF_PI, m = "Metal" })
				add(P, "DialMark", "Block", u, 0.37, 1.1, 0.08, 0.02, 0.24, "#3a2a10", { m = "Metal", lod = "fine" })
			end
			table.insert(out, closed)
			local open = group("vaultOpen", q.id, h.x, h.y + LAWN, h.z, yaw, DONE, DONE)
			local O = open.pieces
			-- (The frame as a ring of four stones round the hole, so the dark shaft and the gold glow
			-- from below show inside it.)
			for _, side in { -1, 1 } do
				add(O, "HatchFrame", "Block", 0, 0.05, side * 2.05, 4.6, 0.3, 0.5, dkStone, { m = "Slate" })
				add(O, "HatchFrame", "Block", side * 2.05, 0.05, 0, 0.5, 0.3, 3.6, dkStone, { m = "Slate" })
			end
			add(O, "Shaft", "Block", 0, 0.04, 0, 3.6, 0.1, 3.6, "#140f08", { m = "SmoothPlastic" })
			add(O, "Glow", "Block", 0, 0.1, 0.3, 2.4, 0.04, 2.2, "#ffcf6b", { m = "Neon" })
			add(O, "Hatch", "Block", 0, 1.9, -2.2, 3.8, 3.8, 0.12, iron, { m = "DiamondPlate", rx = -0.1 })
			add(O, "HatchHandle", "Block", 0, 3.3, -2.05, 1.2, 0.2, 0.12, brass, { m = "Metal", lod = "fine" })
			-- The ladder's top, poking up out of the hole at the near side.
			for _, u in { -1, 1 } do
				add(O, "LadderRail", "Block", u * 0.75, 0.6, 1.35, 0.15, 1.2, 0.15, "#8a6a3a", { m = "Wood" })
			end
			for k = 1, 2 do
				add(O, "LadderRung", "Block", 0, 0.25 + k * 0.4, 1.35, 1.5, 0.1, 0.1, "#8a6a3a", { m = "Wood" })
			end
			table.insert(out, open)
		end
	end

	-- Secret: The Lantern Trail. A lantern in the hedgerow (until the trail's done) with boot
	-- prints going off, and a note pinned behind the far barn.
	do
		local q = byId.lantern
		local s1, s2 = q.steps[1], q.steps[2]
		local lay = Lantern.current()
		local mill = q.steps[#q.steps - 1] -- (the windmill's gate, where the miller walks)
		local s3 = mill
		local yaw = facing(s1.x, s1.z, s2.x, s2.z)
		local lg = group("lantern", q.id, s1.x, ground(s1.x, s1.z), s1.z, yaw, 0, DONE - 1)
		lantern(lg.pieces, 0, -0.1, 0, true)
		tuft(lg.pieces, 0, 0, 0, winter, 777)
		table.insert(out, lg)
		local bg = group("bootPrints", q.id, s1.x, 0, s1.z, yaw, 0, DONE)
		for k = 1, 10 do
			local u, v = (if k % 2 == 0 then 0.7 else -0.7), 2 + k * 2.1
			local x, z = world(bg, u, v)
			boot(bg.pieces, u, ground(x, z) + 0.02, v, 0, winter)
		end
		table.insert(out, bg)
		local ng = group("lanternNote", q.id, s2.x, s2.y, s2.z, facing(s2.x, s2.z, s1.x, s1.z) + math.pi, 0, DONE)
		note(ng.pieces, 0, 0, 0, "follow the pale light\nit comes at night")
		for k = 1, 6 do
			local u, v = (if k % 2 == 0 then 0.7 else -0.7), -2 - k * 2.1
			boot(ng.pieces, u + 1.5, 0.02, v, 0, winter)
		end
		table.insert(out, ng)
		-- At the windmill, the lantern's hook by its door: the lantern hangs there once it's yours.
		local wg = group("lanternHome", q.id, s3.x, s3.y, s3.z, 0, DONE, DONE)
		-- A post with an arm, the lantern hung from it (a hook and chain).
		add(wg.pieces, "LampPost", "Block", 0, 3.4, 0, 0.5, 6.8, 0.5, "#4a3626", { m = "Wood", solid = true })
		add(wg.pieces, "LampArm", "Block", 0.9, 6.4, 0, 2.2, 0.35, 0.35, "#4a3626", { m = "Wood" })
		add(wg.pieces, "Chain", "Block", 1.7, 5.75, 0, 0.08, 1, 0.08, "#2a2622", { m = "Metal" })
		lantern(wg.pieces, 1.7, 3.3, 0, true)
		table.insert(out, wg)
		-- By the windmill's gate till then: the miller's old millstone against a post, and a
		-- weathered board pointing into his field.
		do
			local mg = group("millGate", q.id, s3.x, s3.y, s3.z, 0, 0, DONE - 1)
			local P = mg.pieces
			add(P, "GatePost", "Block", 0, 2.2, 0, 0.6, 4.4, 0.6, "#5a4330", { m = "Wood", solid = true })
			add(P, "Millstone", "Cylinder", 0.9, 1.5, 0.2, 0.7, 3, 3, "#8f8a80", { m = "Slate", ry = 0.15 })
			add(P, "MillstoneEye", "Cylinder", 1.28, 1.5, 0.25, 0.1, 0.7, 0.7, "#5d574d", { m = "Slate", ry = 0.15, lod = "fine" })
			add(P, "FieldBoard", "Block", -1.3, 3.5, 0, 2.6, 0.8, 0.14, "#6d5233", { m = "WoodPlanks", text = "MILL FIELD", tc = "#f1e4c4", ts = "none", font = "PermanentMarker", pad = 0.08, both = true })
			add(P, "FieldBoardTip", "Wedge", -2.85, 3.5, 0, 0.14, 0.8, 0.5, "#6d5233", { m = "WoodPlanks", rz = HALF_PI })
			tuft(P, 0.6, 0, -0.6, winter, 4242)
			table.insert(out, mg)
		end
		-- Where the pale light hangs at each farm: a ring of toadstools, a stake in the middle with
		-- the miller's torn page pinned to it (gone once you've read it).
		if lay then
			for k, lt in lay.lights do
				local stepAt = 2 + k
				local pg = group(`diaryPage{k}`, q.id, lt.x, lt.y, lt.z, k * 1.3, 0, stepAt)
				local P = pg.pieces
				for i = 1, 9 do
					local a = i / 9 * 2 * math.pi + k
					local r = 3.4 + (i % 3) * 0.25
					local u, v = math.cos(a) * r, math.sin(a) * r
					local h = 0.45 + (i % 4) * 0.12
					add(P, "Stalk", "Cylinder", u, h / 2, v, h, 0.22, 0.22, "#efe6d2", { rz = HALF_PI, m = "SmoothPlastic", lod = "fine" })
					add(P, "Cap", "Ball", u, h + 0.05, v, 0.75, 0.38, 0.75, if i % 2 == 0 then "#b3402e" else "#c9794a", { s = "Egg" })
				end
				add(P, "Stake", "Block", 0, 1.3, 0, 0.3, 2.6, 0.3, "#5a4330", { m = "Wood", solid = true })
				add(P, "Page", "Block", 0, 1.9, -0.18, 1.3, 1.6, 0.04, "#e9dcb8", { m = "SmoothPlastic", rz = 0.06, text = `page {Lantern.FOUND[k]}`, tc = "#4a3a2a", ts = "none", font = "PermanentMarker", pad = 0.18 })
				add(P, "PageTear", "Wedge", 0.45, 1.05, -0.18, 0.4, 0.16, 0.04, "#e9dcb8", { m = "SmoothPlastic", rz = math.pi })
				add(P, "Pin", "Ball", 0, 2.55, -0.22, 0.16, 0.16, 0.16, "#2a2622", { lod = "fine" })
				tuft(P, 1.2, 0, 1.4, winter, 900 + k)
				table.insert(out, pg)
			end
			-- The miller's five field lamps, each by its landmark: unlit till the trail's done
			-- (client/Popups/Lantern lights them as you go), then burning for good.
			for i, lamp in Lantern.LAMPS do
				local sp = lay.lamps[i]
				local yaw = facing(sp.x, sp.z, s3.x, s3.z)
				local mark = group(`lampSite:{lamp.id}`, q.id, sp.x, sp.y, sp.z, yaw, 0, DONE)
				local P = mark.pieces
				if lamp.id == "well" then
					for j = 0, 7 do
						local a = j / 8 * 2 * math.pi
						add(P, "WellStone", "Block", math.cos(a) * 1.75, 0.6, -4 + math.sin(a) * 1.75, 1.5, 1.2, 0.7, if j % 2 == 0 then "#8f8a80" else "#7d776c", { m = "Slate", ry = -a + HALF_PI, solid = true })
					end
					add(P, "WellWater", "Cylinder", 0, 0.5, -4, 0.1, 3, 3, "#1c2a33", { rz = HALF_PI, m = "SmoothPlastic" })
					for _, side in { -1, 1 } do
						add(P, "WellPost", "Block", side * 1.9, 2.1, -4, 0.3, 3, 0.3, "#5a4330", { m = "Wood" })
						add(P, "WellRoof", "Wedge", side * 0.6, 3.85, -4, 1.3, 0.6, 2.8, "#6d4c33", { m = "WoodPlanks", ry = side * HALF_PI })
					end
					add(P, "WellCrank", "Cylinder", 0, 3.1, -4, 3.6, 0.22, 0.22, "#4a3626", { m = "Wood" })
					add(P, "WellRope", "Block", 0, 2.4, -4, 0.06, 1.4, 0.06, "#c8b48a", { m = "Fabric", lod = "fine" })
					add(P, "Bucket", "Cylinder", 0, 1.55, -4, 0.6, 0.6, 0.6, "#6d5233", { rz = HALF_PI, m = "WoodPlanks" })
				elseif lamp.id == "scarecrow" then
					add(P, "Pole", "Block", 0, 2.6, -4, 0.3, 5.2, 0.3, "#5a4330", { m = "Wood", solid = true })
					add(P, "Arms", "Block", 0, 3.6, -4, 4, 0.25, 0.25, "#5a4330", { m = "Wood" })
					add(P, "Shirt", "Block", 0, 3.1, -4, 1.5, 1.8, 0.7, "#7a3b2e", { m = "Fabric" })
					add(P, "Sleeves", "Block", 0, 3.6, -4, 3.2, 0.55, 0.55, "#7a3b2e", { m = "Fabric" })
					add(P, "Patch", "Block", 0.3, 3.3, -4.37, 0.45, 0.45, 0.04, "#c9a227", { m = "Fabric", lod = "fine" })
					for _, side in { -1, 1 } do
						add(P, "Straw", "Block", side * 1.75, 3.55, -4, 0.4, 0.5, 0.3, "#d8b45a", { m = "Grass", lod = "fine" })
					end
					add(P, "Head", "Ball", 0, 4.6, -4, 1.3, 1.1, 1.3, "#d9782a", { m = "SmoothPlastic" })
					add(P, "Face", "Block", 0, 4.6, -4.62, 0.8, 0.5, 0.04, "#2a1a10", { m = "SmoothPlastic", text = "▲ ▲\n◡", tc = "#2a1a10", ts = "none", lod = "fine", t = 1 })
					add(P, "HatBrim", "Cylinder", 0, 5.2, -4, 0.1, 2, 2, "#4a3a2a", { rz = HALF_PI, m = "Fabric" })
					add(P, "HatTop", "Cylinder", 0, 5.55, -4, 0.7, 1.1, 1.1, "#4a3a2a", { rz = HALF_PI, m = "Fabric" })
				elseif lamp.id == "gate" then
					for _, side in { -1, 1 } do
						add(P, "GatePost", "Block", side * 2.4, 1.5, -4, 0.45, 3, 0.45, "#5a4330", { m = "Wood", solid = true })
						add(P, "FenceRail", "Block", side * 5, 1.9, -4, 4.6, 0.25, 0.15, "#6d5233", { m = "Wood" })
						add(P, "FenceRail", "Block", side * 5, 1.1, -4, 4.6, 0.25, 0.15, "#6d5233", { m = "Wood" })
						add(P, "FencePost", "Block", side * 7.3, 1.2, -4, 0.3, 2.4, 0.3, "#5a4330", { m = "Wood" })
					end
					for j = 0, 4 do
						add(P, "GateBar", "Block", 0, 0.6 + j * 0.42, -4, 4.4, 0.18, 0.12, "#8a6a44", { m = "Wood" })
					end
					add(P, "GateBrace", "Block", 0, 1.45, -4, 4.6, 0.18, 0.12, "#8a6a44", { m = "Wood", rz = 0.36 })
				elseif lamp.id == "pond" then
					local ice = winter
					add(P, "Pond", "Cylinder", 0, 0.08, -6, 0.16, 9, 7, if ice then "#cfe3ec" else "#3f6f83", { rz = HALF_PI, m = if ice then "Ice" else "Glass", t = if ice then 0 else 0.1 })
					for j = 0, 9 do
						local a = j / 10 * 2 * math.pi
						add(P, "PondStone", "Ball", math.cos(a) * 4.6, 0.15, -6 + math.sin(a) * 3.6, 1.1, 0.5, 0.9, "#8f8a80", { m = "Slate" })
					end
					for j = 1, 5 do
						add(P, "Reed", "Block", -3 + j * 0.3, 1.1, -3.2 - (j % 2) * 0.3, 0.1, 2.2, 0.1, "#6b7d3a", { m = "Grass", lod = "fine", rz = (j - 3) * 0.06 })
					end
					if not ice then
						add(P, "LilyPad", "Cylinder", 1.5, 0.18, -6.5, 0.04, 1.1, 1.1, "#4f7a3a", { rz = HALF_PI, lod = "fine" })
						add(P, "LilyPad", "Cylinder", -1.2, 0.18, -7.4, 0.04, 0.9, 0.9, "#4f7a3a", { rz = HALF_PI, lod = "fine" })
					end
					add(P, "Frog", "Ball", 3.6, 0.55, -4.2, 0.6, 0.4, 0.7, "#5c8a3a", { s = "Egg", lod = "fine" })
				elseif lamp.id == "oak" then
					add(P, "Trunk", "Cylinder", 0, 3.5, -6, 7, 2, 2, "#4e3b2a", { rz = HALF_PI, m = "Wood", solid = true })
					add(P, "Root", "Block", 0.9, 0.3, -5.2, 1.4, 0.6, 0.8, "#4e3b2a", { m = "Wood", ry = 0.6 })
					add(P, "Root", "Block", -0.9, 0.3, -6.7, 1.4, 0.6, 0.8, "#4e3b2a", { m = "Wood", ry = -0.8 })
					add(P, "Bough", "Cylinder", 1.6, 6.6, -6, 4, 0.8, 0.8, "#4e3b2a", { rz = HALF_PI - 0.9, m = "Wood" })
					add(P, "Bough", "Cylinder", -1.6, 6.9, -6.3, 4, 0.8, 0.8, "#4e3b2a", { rz = HALF_PI + 0.8, m = "Wood" })
					local leaf = if winter then "#dfe8ec" else "#3f6a2e"
					for j, c in { { 0, 9.2, -6, 7 }, { 3.2, 8, -5.4, 5 }, { -3.2, 8.3, -6.6, 5.2 }, { 0.6, 8.2, -8.6, 4.6 }, { -0.4, 8.4, -3.6, 4.4 } } do
						add(P, "Canopy", "Ball", c[1], c[2], c[3], c[4], c[4] * 0.75, c[4], leaf, { m = if winter then "Snow" else "Grass", lod = if j == 1 then "near" else "near" })
					end
				end
				-- The lamp's own post beside it, its lantern hung from an arm.
				add(P, "LampPost", "Block", 2.4, 2.6, 0, 0.4, 5.2, 0.4, "#3a2e24", { m = "Wood", solid = true })
				add(P, "LampArm", "Block", 1.65, 4.95, 0, 1.9, 0.28, 0.28, "#3a2e24", { m = "Wood" })
				add(P, "LampHook", "Block", 1, 4.55, 0, 0.08, 0.6, 0.08, "#2a2622", { m = "Metal", lod = "fine" })
				lantern(P, 1, 2.2, 0, false)
				table.insert(out, mark)
				local lit = group(`lampLit:{lamp.id}`, q.id, sp.x, sp.y, sp.z, yaw, DONE, DONE)
				add(lit.pieces, "LampFlame", "Block", 1, 3.05, 0, 0.5, 0.75, 0.5, "#ffcf7a", { m = "Neon", t = 0.1, light = { colour = "#ffcf7a", range = 14, brightness = 0.9 } })
				table.insert(out, lit)
			end
		end
		local _ = s3
	end

	-- ---- Velora City's everyday quests (shared/CityQuests). A group at a stand faces out of
	-- the shop toward the street (+v); its people stand on the sidewalk.
	local function at(id: string, quest: string, st: any, lo: number, hi: number, turn: number?): Group
		return group(id, quest, st.x, st.y, st.z, st.yaw + (turn or 0), lo, hi)
	end
	local function person(id: string, quest: string, st: any, lo: number, hi: number, look: string, name: string, turn: number?): Group
		local g = at(id, quest, st, lo, hi, turn)
		g.folk = SideQuests.LOOKS[look]
		g.name = name
		table.insert(out, g)
		return g
	end

	-- 7. Rush Hour Fares: Sal at the taxi rank (its sign and a luggage trolley), each fare waiting
	-- at the kerb where the last got out (waving you down), then at their stop with their things.
	do
		local q = byId.fares
		local f = CityQuests.fares()
		local rank = at("taxiRank", q.id, f.sal, 0, DONE)
		local R = rank.pieces
		-- (Out at the kerb in front of Sal: the rank's post and its sign, read along the street.)
		-- (Off to Sal's side, so the sign never hides him or his ❗ from the street; the post holds the
		-- sign up from under it, the sign's faces read by traffic both ways.)
		local ku, kv = -3, 6.5
		add(R, "RankPost", "Cylinder", ku, 2.5, kv, 5, 0.36, 0.36, "#263238", { rz = HALF_PI, m = "Metal", solid = true })
		add(R, "RankBase", "Cylinder", ku, 0.12, kv, 0.24, 1.2, 1.2, "#37474f", { rz = HALF_PI, m = "Metal" })
		add(R, "RankSign", "Block", ku, 6.2, kv, 3.4, 1.5, 0.2, "#fdd835", { m = "SmoothPlastic", ry = HALF_PI, text = "TAXI", tc = "#1b1b1b", ts = "none", both = true, font = "LuckiestGuy", pad = 0.1 })
		for k = 0, 7 do
			add(R, "Check", "Block", ku, 5.23, kv - 1.5 + k * 0.43, 0.24, 0.43, 0.43, if k % 2 == 0 then "#1b1b1b" else "#fafafa", { lod = "fine" })
		end
		add(R, "RankRoof", "Block", ku, 7.05, kv, 0.5, 0.2, 3.6, "#263238", { m = "Metal" })
		-- (A bench for the fares against the hotel's front, facing the street.)
		local bu, bv = -5, -1.6
		add(R, "BenchSeat", "Block", bu, 1.5, bv, 4.2, 0.3, 1.3, "#6d4c33", { m = "WoodPlanks", solid = true })
		add(R, "BenchBack", "Block", bu, 2.5, bv - 0.6, 4.2, 1.4, 0.2, "#6d4c33", { m = "WoodPlanks" })
		for _, e in { -1, 1 } do
			add(R, "BenchLeg", "Block", bu + e * 1.8, 0.75, bv, 0.25, 1.5, 1.2, "#263238", { m = "Metal" })
		end
		-- (Luggage by the bench.)
		add(R, "Suitcase", "Block", bu - 3, 1.2, bv, 1.6, 2.4, 0.8, "#8e2b2b", { m = "Leather" })
		add(R, "SuitcaseHandle", "Block", bu - 3, 2.55, bv, 0.7, 0.3, 0.2, "#1b1b1b", { m = "Rubber", lod = "fine" })
		add(R, "Suitcase", "Block", bu - 3.2, 0.7, bv + 1.2, 1.4, 1.4, 0.9, "#2e5e8e", { m = "Leather" })
		table.insert(out, rank)
		for k, fare in f.fares do
			-- Waiting to be picked up: the first at the rank, each next where the last got out.
			local wait = if k == 1 then CityQuests.atShop({ x = f.sal.x, y = f.sal.y, z = f.sal.z, yaw = f.sal.yaw + math.pi }, 4.5, 7) else f.fares[k - 1].wait
			local w = person(`fareWait:{k}`, q.id, wait, 0, k - 1, fare.look, fare.who)
			w.wave = true
			-- There, with their things, at the shop's door.
			person(`fareThere:{k}`, q.id, fare.wait, k + 1, DONE, fare.look, fare.who, math.pi * 0.85)
		end
	end

	-- 8. Dumpling Dash: Auntie Mei's steamer cart outside her shop; each shop's keeper out front,
	-- waving for their order till it's come, then holding the takeaway box.
	do
		local q = byId.dumplings
		local d = CityQuests.dumplings()
		local cart = at("meiCart", q.id, d.mei, 0, DONE)
		local C = cart.pieces
		local cu, cv = -3.8, 0.4
		add(C, "CartBody", "Block", cu, 2.1, cv, 3.6, 1.6, 2.2, "#b71c1c", { m = "WoodPlanks", solid = true })
		add(C, "CartTop", "Block", cu, 2.95, cv, 3.8, 0.12, 2.4, "#5d4037", { m = "Wood" })
		add(C, "CartTrim", "Block", cu, 1.25, cv, 3.7, 0.12, 2.3, "#d4a72c", { m = "Metal", lod = "fine" })
		add(C, "CartSign", "Block", cu, 2.1, cv - 1.12, 3.2, 1.1, 0.05, "#b71c1c", { text = "HOT DIM SUM", tc = "#ffd23f", ts = "none", font = "LuckiestGuy", pad = 0.1 })
		for _, e in { -1, 1 } do
			add(C, "CartWheel", "Cylinder", cu + e * 1.95, 0.75, cv + 0.5, 0.22, 1.5, 1.5, "#212121", { m = "Rubber" })
			add(C, "CartLeg", "Block", cu + e * 1.5, 0.65, cv - 0.6, 0.2, 1.3, 0.2, "#5d4037", { m = "Wood" })
		end
		add(C, "CartHandle", "Block", cu, 2.7, cv + 1.55, 3.4, 0.14, 0.14, "#5d4037", { m = "Wood", lod = "fine" })
		-- Bamboo steamers in stacks, a wisp of steam over each.
		for j, sp in { { -1, 0.1, 3 }, { 0.15, -0.3, 2 }, { 1.2, 0.3, 4 } } do
			for k = 0, sp[3] - 1 do
				add(C, "Steamer", "Cylinder", cu + sp[1], 3.25 + k * 0.42, cv + sp[2], 0.4, 1.05, 1.05, "#d9b77a", { rz = HALF_PI, m = "WoodPlanks" })
				add(C, "SteamerBand", "Cylinder", cu + sp[1], 3.25 + k * 0.42, cv + sp[2], 0.1, 1.09, 1.09, "#a8844a", { rz = HALF_PI, m = "Wood", lod = "fine" })
			end
			add(C, "SteamerLid", "Cylinder", cu + sp[1], 3.1 + sp[3] * 0.42, cv + sp[2], 0.12, 0.9, 0.9, "#c9a46a", { rz = HALF_PI, m = "WoodPlanks" })
			add(C, "Steam", "Ball", cu + sp[1], 3.7 + sp[3] * 0.42, cv + sp[2], 0.7, 0.9, 0.7, "#ffffff", { t = 0.55, m = "SmoothPlastic", lod = "fine" })
			local _ = j
		end
		-- A red paper lantern over it on a pole.
		add(C, "LanternPole", "Cylinder", cu - 1.8, 4.6, cv + 1, 6.6, 0.16, 0.16, "#5d4037", { rz = HALF_PI, m = "Wood" })
		add(C, "LanternArm", "Block", cu - 1.1, 7.8, cv + 1, 1.6, 0.12, 0.12, "#5d4037", { m = "Wood" })
		add(C, "PaperLantern", "Ball", cu - 0.45, 6.9, cv + 1, 1.2, 1.4, 1.2, "#d32f2f", { s = "Egg", m = "SmoothPlastic", light = { colour = "#ff8a65", range = 10, brightness = 0.6 } })
		add(C, "LanternCap", "Cylinder", cu - 0.45, 7.65, cv + 1, 0.16, 0.5, 0.5, "#d4a72c", { rz = HALF_PI, m = "Metal", lod = "fine" })
		add(C, "LanternTassel", "Block", cu - 0.45, 5.95, cv + 1, 0.12, 0.6, 0.12, "#ffd23f", { m = "Fabric", lod = "fine" })
		table.insert(out, cart)
		for k, o in d.orders do
			local g = person(`dumplingOrder:{k}`, q.id, o.who, 0, DONE, o.look, o.name)
			g.name = nil
			g.hold = { lo = k + 1, hi = DONE, what = "takeaway" }
		end
	end

	-- 9. Dockside Crates: Hank's pallet of five crates (one fewer for each you've taken), each
	-- stencilled with its boat, and a deckhand at each boat, waving for theirs, the crate down
	-- beside them once it's come.
	do
		local q = byId.crates
		local c = CityQuests.crates()
		local INK = { "#c62828", "#1565c0", "#2e7d32", "#6a1b9a", "#ef6c00" }
		local function crate(P: { Piece }, u: number, y: number, v: number, name: string, ink: string, turn: number)
			local o: { Piece } = {}
			add(o, "Crate", "Block", 0, 1.3, 0, 3, 2.6, 2.6, "#b08a5a", { m = "WoodPlanks", solid = true })
			for _, h in { 0.12, 2.48 } do
				add(o, "CrateRim", "Block", 0, h, 0, 3.06, 0.24, 2.66, "#8d6b44", { m = "Wood", lod = "fine" })
			end
			for _, e in { -1, 1 } do
				add(o, "CrateSlat", "Block", e * 1.42, 1.3, 0, 0.24, 2.5, 2.66, "#8d6b44", { m = "Wood", lod = "fine" })
			end
			-- (The boat's name stencilled on its front, read from -v, and its back.)
			add(o, "Stencil", "Block", 0, 1.3, -1.32, 2.6, 1.2, 0.04, "#b08a5a", { t = 1, text = name, tc = ink, ts = "none", both = true, font = "LuckiestGuy", pad = 0.04, lod = "fine" })
			put(P, o, u, y, v, turn)
		end
		local pal = at("cratePallet", q.id, c.pallet, 0, DONE)
		pallet(pal.pieces, 0, 0, 0, 8, 6)
		table.insert(out, pal)
		for k, b in c.boats do
			-- On the pallet: two rows of two and one on top, the top one taken first... the order
			-- they go in: 5 on top, then 4..1.
			local slot = ({ { -2, -1.5, 0 }, { 2, -1.5, 0 }, { -2, 1.5, 0 }, { 2, 1.5, 0 }, { 0, 0, 2.6 } })[6 - k]
			local on = at(`palletCrate:{k}`, q.id, c.pallet, 0, 2 * k - 1)
			crate(on.pieces, slot[1], 1.05 + slot[3], slot[2], b.name, INK[k], (k % 2) * 0.08)
			table.insert(out, on)
			-- At its boat: the deckhand, and the crate once it's there.
			local hand = person(`deckhand:{k}`, q.id, b.stop, 0, DONE, `deckhand{(k - 1) % 3 + 1}`, b.name, math.pi)
			hand.name = nil
			hand.waveTill = 2 * k + 1
			local down = at(`crateDown:{k}`, q.id, b.stop, 2 * k + 1, DONE)
			crate(down.pieces, 3.2, 0, 0.5, b.name, INK[k], 0.2)
			table.insert(out, down)
		end
	end
	-- A giver's group, to set what they hold when (Leroy's guitar once it's back).
	local function giverGroup(id: string): Group?
		for _, g in out do
			if g.id == `giver:{id}` then
				return g
			end
		end
		return nil
	end

	-- 10. Where's Biscuit?: his trail (paw prints and half a bagel, a tipped bin, a dug-up
	-- planter), Biscuit himself (a golden retriever, client/Dogs) begging at the last shop, then
	-- sitting by Tess.
	do
		local q = byId.biscuit
		local b = CityQuests.biscuit()
		local t = b.trail
		-- 1: paw prints out of the shop's door and half a bagel.
		local g1 = at("biscuitTrail:1", q.id, t[1].thing, 0, 1)
		for k = 0, 5 do
			local e = if k % 2 == 0 then -0.35 else 0.35
			add(g1.pieces, "Paw", "Ball", e, 0.03, -1.5 + k * 1.1, 0.42, 0.06, 0.5, "#6b4a2e", { s = "Egg" })
		end
		add(g1.pieces, "Bagel", "Cylinder", 1.2, 0.2, 0.6, 0.4, 1.1, 1.1, "#c98a3e", { rz = HALF_PI })
		add(g1.pieces, "BagelHole", "Cylinder", 1.2, 0.22, 0.6, 0.42, 0.4, 0.4, "#8a6a4a", { rz = HALF_PI, lod = "fine" })
		table.insert(out, g1)
		-- 2: a bin knocked over, a string of sausages gone from it.
		local g2 = at("biscuitTrail:2", q.id, t[2].thing, 0, 2)
		add(g2.pieces, "Bin", "Cylinder", 0, 0.95, 0, 3, 1.9, 1.9, "#455a64", { m = "Metal", ry = 0.4 })
		add(g2.pieces, "BinLid", "Cylinder", 2.1, 0.1, 1.4, 0.18, 2.1, 2.1, "#37474f", { rz = HALF_PI, m = "Metal" })
		add(g2.pieces, "Wrapper", "Block", 1.6, 0.06, -0.8, 1, 0.08, 0.7, "#fafafa", { ry = 0.6 })
		add(g2.pieces, "Wrapper", "Block", -1.2, 0.06, 1.1, 0.8, 0.08, 0.6, "#ffcc80", { ry = -0.3 })
		add(g2.pieces, "Can", "Cylinder", 2.5, 0.25, -1.2, 0.9, 0.5, 0.5, "#c62828", { ry = 1.1 })
		table.insert(out, g2)
		-- 3: a planter dug up, soil and petals everywhere.
		local g3 = at("biscuitTrail:3", q.id, t[3].thing, 0, 3)
		add(g3.pieces, "Planter", "Block", 0, 0.9, 0, 2.6, 1.8, 2.6, "#8d6e63", { m = "Brick" })
		add(g3.pieces, "Soil", "Block", 0, 1.82, 0, 2.3, 0.1, 2.3, "#4e342e", { m = "Ground" })
		for k = 0, 6 do
			local a = k * 0.9
			add(g3.pieces, "Dirt", "Ball", math.cos(a) * (2 + k * 0.2), 0.08, math.sin(a) * (2 + k * 0.2), 0.8, 0.16, 0.7, "#4e342e", { s = "Egg", m = "Ground" })
			add(g3.pieces, "Petal", "Block", math.cos(a + 0.4) * 2.4, 0.06, math.sin(a + 0.4) * 2.4, 0.3, 0.05, 0.25, if k % 2 == 0 then "#ec407a" else "#ffd23f", { ry = a, lod = "fine" })
		end
		add(g3.pieces, "Flower", "Ball", 1.8, 0.2, 1.6, 0.5, 0.4, 0.5, "#ec407a", { s = "Egg" })
		add(g3.pieces, "Stem", "Block", 1.3, 0.1, 1.4, 1, 0.1, 0.1, "#43a047", { ry = 0.3 })
		table.insert(out, g3)
		-- 4: Biscuit begging at the burger bar, till you reach him.
		local g4 = at("biscuitFound", q.id, t[4].thing, 0, 4, math.pi)
		g4.dog = { breed = "retriever", coat = 1, collar = "#c62828", k = 1.08, u = 0, v = 0, turn = math.pi, doing = "beg" }
		g4.name = "Biscuit"
		table.insert(out, g4)
		-- Then home, sitting by Tess.
		local home = at("biscuitHome", q.id, b.tess, 5, DONE)
		home.dog = { breed = "retriever", coat = 1, collar = "#c62828", k = 1.08, u = 2.4, v = 0.6, turn = 0.2, doing = "sit" }
		home.name = "Biscuit"
		table.insert(out, home)
	end

	-- 11. Busker's Blues: Leroy's pitch (a stool, a sign, a cup for coins; his open case full of
	-- coins and the guitar in his hands once it's all back) and the three things where they turned up.
	do
		local q = byId.busker
		local b = CityQuests.busker()
		local pitch = at("buskerPitch", q.id, b.leroy, 0, DONE)
		local P = pitch.pieces
		add(P, "Stool", "Cylinder", -2.6, 2.3, -0.6, 0.25, 1.4, 1.4, "#6d4c33", { rz = HALF_PI, m = "Wood" })
		for k = 0, 2 do
			local a = k / 3 * math.pi * 2
			add(P, "StoolLeg", "Block", -2.6 + math.cos(a) * 0.45, 1.1, -0.6 + math.sin(a) * 0.45, 0.14, 2.3, 0.14, "#4e342e", { m = "Wood" })
		end
		add(P, "Sign", "Block", 2.6, 0.9, -0.3, 2.6, 1.6, 0.15, "#f3ead2", { m = "Cardboard", ry = math.pi, rx = 0.25, text = "LEROY'S BLUES", tc = "#1f2a44", ts = "none", font = "PermanentMarker", pad = 0.08 })
		add(P, "SignProp", "Block", 2.6, 0.7, 0.1, 2.4, 1.4, 0.1, "#c8a97e", { m = "Cardboard", rx = 0.35 })
		table.insert(out, pitch)
		local cup = at("buskerCup", q.id, b.leroy, 0, 3)
		add(cup.pieces, "Cup", "Cylinder", 0.6, 0.35, 1.8, 0.7, 0.6, 0.6, "#fafafa", { rz = HALF_PI })
		table.insert(out, cup)
		local case = at("buskerCase", q.id, b.leroy, 4, DONE)
		local C = case.pieces
		add(C, "Case", "Block", 0.4, 0.25, 2.2, 1.5, 0.5, 4, "#1b1b1b", { m = "Leather", ry = 0.3 })
		add(C, "CaseLining", "Block", 0.4, 0.52, 2.2, 1.3, 0.05, 3.7, "#7b1fa2", { m = "Fabric", ry = 0.3 })
		add(C, "CaseLid", "Block", 1.35, 0.9, 1.95, 0.2, 1.5, 4, "#1b1b1b", { m = "Leather", ry = 0.3, rz = -0.5 })
		for k = 0, 5 do
			add(C, "Coin", "Cylinder", 0.2 + (k % 2) * 0.5, 0.58, 1.3 + k * 0.35, 0.06, 0.4, 0.4, "#ffd23f", { rz = HALF_PI, m = "Metal", lod = "fine" })
		end
		table.insert(out, case)
		local giver = giverGroup("busker")
		if giver then
			giver.hold = { lo = 4, hi = DONE, what = "guitar" }
		end
		local l = b.lost
		-- The guitar leaning by the record bar's door.
		local g1 = at("buskerGuitar", q.id, l[1].thing, 0, 1)
		local G = g1.pieces
		add(G, "GuitarBody", "Ball", 0, 1.2, 0, 1.6, 1.9, 0.45, "#a85a24", { s = "Egg", m = "Wood", rx = -0.15 })
		add(G, "GuitarWaist", "Ball", 0, 2.2, -0.13, 1.25, 1.3, 0.42, "#a85a24", { s = "Egg", m = "Wood", rx = -0.15 })
		add(G, "GuitarHole", "Cylinder", 0, 1.75, 0.2, 0.05, 0.5, 0.5, "#3e2723", { ry = HALF_PI, rz = HALF_PI, lod = "fine", rx = -0.15 })
		add(G, "GuitarNeck", "Block", 0, 3.7, -0.4, 0.3, 2.6, 0.18, "#5d4037", { m = "Wood", rx = -0.15 })
		add(G, "GuitarHead", "Block", 0, 5.1, -0.62, 0.45, 0.6, 0.16, "#3e2723", { m = "Wood", rx = -0.15 })
		table.insert(out, g1)
		-- Its case under a café table.
		local g2 = at("buskerCaseLost", q.id, l[2].thing, 0, 2)
		table_(g2.pieces, 0, 0, 0, "#fafafa")
		add(g2.pieces, "Case", "Block", 0.2, 0.3, 0, 3.8, 0.6, 1.4, "#1b1b1b", { m = "Leather", ry = 0.2 })
		add(g2.pieces, "CaseHandle", "Block", 0.2, 0.68, 0.7, 0.8, 0.16, 0.16, "#424242", { m = "Rubber", ry = 0.2, lod = "fine" })
		table.insert(out, g2)
		-- The strings in their packet on a little easel by the gallery's door.
		local g3 = at("buskerStrings", q.id, l[3].thing, 0, 3)
		add(g3.pieces, "Easel", "Block", 0, 1.8, 0, 0.15, 3.6, 0.15, "#8d6b44", { m = "Wood", rx = -0.2 })
		add(g3.pieces, "EaselLeg", "Block", -0.7, 1.7, 0.2, 0.15, 3.5, 0.15, "#8d6b44", { m = "Wood", rz = 0.2, rx = 0.1 })
		add(g3.pieces, "EaselLeg", "Block", 0.7, 1.7, 0.2, 0.15, 3.5, 0.15, "#8d6b44", { m = "Wood", rz = -0.2, rx = 0.1 })
		add(g3.pieces, "Packet", "Block", 0, 2.6, -0.25, 1.4, 1.6, 0.12, "#1565c0", { ry = math.pi, rx = 0.2, text = "STRINGS", tc = "#ffd23f", ts = "none", font = "LuckiestGuy", pad = 0.12 })
		add(g3.pieces, "Shelf", "Block", 0, 1.75, -0.18, 1.6, 0.12, 0.5, "#8d6b44", { m = "Wood" })
		table.insert(out, g3)
	end

	-- 12. Paint the Town: Zia's wall (blank, then her mural once it's done), her paint pots, and a
	-- pot of each colour waiting outside its shop.
	do
		local q = byId.paint
		local p = CityQuests.paint()
		local wall = at("paintWall", q.id, p.wall, 0, DONE)
		local W = wall.pieces
		local WW, WH = 30, 13
		add(W, "Wall", "Block", 0, WH / 2, 0, WW, WH, 1.6, "#c9b8a6", { m = "Brick", solid = true })
		add(W, "WallCap", "Block", 0, WH + 0.25, 0, WW + 0.6, 0.5, 2.0, "#9e9e9e", { m = "Concrete" })
		add(W, "WallFoot", "Block", 0, 0.4, 0, WW + 0.4, 0.8, 2.0, "#9e9e9e", { m = "Concrete" })
		for _, e in { -1, 1 } do
			add(W, "Pier", "Block", e * (WW / 2 + 0.3), WH / 2, 0, 1.2, WH + 0.4, 2.2, "#a1887f", { m = "Brick" })
		end
		table.insert(out, wall)
		-- (The mural, on the wall's street face (+v), once it's done.)
		local mural = at("paintMural", q.id, p.wall, DONE, DONE)
		local M = mural.pieces
		local f = 0.85
		local cols = { "#e53935", "#fdd835", "#43a047", "#1e88e5" }
		for k, c in cols do
			add(M, "Stripe", "Block", 0, 1.6 + (k - 1) * 2.6, f, WW - 1, 2.2, 0.1, c, { rz = (k - 2.5) * 0.04 })
		end
		add(M, "Sun", "Cylinder", -9, 9, f + 0.06, 0.1, 6, 6, "#ffb300", { ry = HALF_PI, rz = HALF_PI })
		for k = 0, 7 do
			local a = k / 8 * math.pi * 2
			add(M, "Ray", "Block", -9 + math.cos(a) * 4.2, 9 + math.sin(a) * 4.2, f + 0.08, 0.6, 2, 0.08, "#ffb300", { rz = a - HALF_PI, lod = "fine" })
		end
		add(M, "Words", "Block", 4, 9.5, f + 0.12, 18, 4, 0.08, "#ffffff", { t = 1, ry = math.pi, text = "VELORA", tc = "#1b1b1b", ts = "#ffffff", font = "PermanentMarker", pad = 0.04 })
		for k = 0, 5 do
			add(M, "Splat", "Ball", -12 + k * 5, 0.9 + (k % 3) * 0.4, f + 0.1, 1.2, 1.1, 0.1, cols[k % 4 + 1], { s = "Egg", lod = "fine" })
		end
		table.insert(out, mural)
		-- Zia's pots and a drop cloth by her, filling up as she gets each colour.
		local cloth = at("paintCloth", q.id, p.zia, 0, DONE)
		add(cloth.pieces, "DropCloth", "Block", -3.4, 0.04, 0.2, 4, 0.06, 3, "#efebe0", { m = "Fabric" })
		add(cloth.pieces, "Ladder", "Block", 4.2, 3, -1.2, 1.6, 6, 0.2, "#90a4ae", { m = "Metal", rx = 0.18 })
		table.insert(out, cloth)
		for k, sh in p.shops do
			local col = CityQuests.COLOURS[k].colour
			local function pot(P: { Piece }, u: number, v: number)
				add(P, "Pot", "Cylinder", u, 0.6, v, 1.2, 1.1, 1.1, "#b0bec5", { rz = HALF_PI, m = "Metal" })
				add(P, "PotPaint", "Cylinder", u, 1.22, v, 0.06, 0.95, 0.95, col, { rz = HALF_PI })
				add(P, "PotLabel", "Cylinder", u, 0.6, v, 0.6, 1.14, 1.14, col, { rz = HALF_PI, lod = "fine" })
				add(P, "Drip", "Block", u + 0.5, 0.9, v, 0.12, 0.6, 0.12, col, { lod = "fine" })
			end
			local g = at(`paintPot:{k}`, q.id, sh.thing, 0, k)
			pot(g.pieces, 0, 0)
			add(g.pieces, "Splash", "Ball", 0.8, 0.03, 0.9, 1.2, 0.06, 0.9, col, { s = "Egg" })
			table.insert(out, g)
			local got = at(`paintGot:{k}`, q.id, p.zia, k + 1, DONE)
			pot(got.pieces, -4.8 + (k - 1) * 1.3, 0.6)
			table.insert(out, got)
		end
	end

	-- 14. Cat Up a Tree: at each tree, a bough out of its canopy with the cat on it (till rescued),
	-- and the way up: a ladder (an unseen climbable truss with the ladder drawn over it), a stair of
	-- crates, or a ladder with a firefighter footing it. The cats curl up in a basket by Captain
	-- Reyes once they're down.
	local function cat(P: { Piece }, u: number, y: number, v: number, turn: number, fur: { [string]: string }, asleep: boolean?)
		put(P, Animals.pieces(if asleep then "catnap" else "cat", fur, { turn = true, k = if asleep then 0.72 else 0.9 }), u, y, v, turn)
	end
	do
		local q = byId.cats
		local c = CityQuests.cats()
		local FURS = {
			{ coat = "#ee9440", mark = "#c96f22", light = "#fbf1e2" }, -- ginger
			{ coat = "#55585e", mark = "#36383d", light = "#eceae6", iris = "#f2c230" }, -- grey tabby
			{ coat = "#f4f1ea", mark = "#e0a566", light = "#ffffff", iris = "#6db4e0" }, -- cream and white
		}
		local BY = CityQuests.BOUGH_Y
		local WOOD, WOOD_D = "#6d4c33", "#4e3b2a"
		for k, t in c.trees do
			local reach = t.out
			local g = group(`catTree:{k}`, q.id, t.x, t.y, t.z, t.yaw, 0, DONE)
			local P = g.pieces
			-- The bough: a thick branch out from the trunk, a plank deck along it to stand on.
			add(P, "Bough", "Cylinder", 0, BY - 0.5, reach / 2, reach + 2, 1.1, 1.1, WOOD_D, { m = "Wood", ry = HALF_PI, rz = HALF_PI + 0.08 })
			add(P, "BoughDeck", "Block", 0, BY - 0.2, reach, 4, 0.4, 4.4, WOOD, { m = "WoodPlanks", solid = true })
			add(P, "Twig", "Cylinder", 1.4, BY + 0.6, reach + 1.2, 2.2, 0.3, 0.3, WOOD_D, { m = "Wood", rz = 0.8 })
			add(P, "Leaves", "Ball", 1.9, BY + 1.5, reach + 1.6, 1.8, 1.4, 1.8, if winter then "#dfe8ec" else "#4f7a3a", { s = "Egg", m = if winter then "Snow" else "Grass", lod = "fine" })
			local edge = reach + 2.2
			if t.how == "crates" then
				-- Four stacks, 1 to 4 crates high, stepping up out to the bough's end.
				for s_ = 1, 4 do
					local cv = edge + 1.5 + (4 - s_) * 3
					for h = 1, s_ do
						local cy = (h - 0.5) * CityQuests.CRATE_H
						add(P, "Crate", "Block", 0, cy, cv, 3, CityQuests.CRATE_H, 3, "#b08a5a", { m = "WoodPlanks", solid = true, ry = (h + s_) % 2 * 0.05 })
						add(P, "CrateBand", "Block", 0, cy, cv, 3.06, 0.3, 3.06, "#8d6b44", { m = "Wood", lod = "fine" })
					end
				end
			else
				-- The ladder: its truss (whole studs, its foot on the ground), rails and rungs on it.
				local lv = edge + 1
				local H = CityQuests.LADDER_H
				add(P, "LadderTruss", "Truss", 0, H / 2, lv, 2, H, 2, "#000000", { t = 1, solid = true })
				for _, e in { -1, 1 } do
					add(P, "LadderRail", "Block", e * 0.9, H / 2, lv + 0.95, 0.22, H, 0.3, "#c0c6ca", { m = "Metal" })
				end
				for r = 1, H - 1 do
					add(P, "LadderRung", "Cylinder", 0, r, lv + 0.95, 1.8, 0.18, 0.18, "#9ea7ad", { m = "Metal", lod = if r % 2 == 0 then "near" else "fine" })
				end
				add(P, "LadderFoot", "Block", 0, 0.1, lv + 0.95, 2.2, 0.2, 0.6, "#212121", { m = "Rubber" })
			end
			table.insert(out, g)
			-- The cat, on the bough till it's down.
			local cg = group(`catUp:{k}`, q.id, t.x, t.y, t.z, t.yaw, 0, k)
			cat(cg.pieces, -0.6, BY, reach + 0.4, math.pi + 0.5, FURS[k])
			table.insert(out, cg)
			if t.how == "crew" then
				-- Firefighter Jo, footing the ladder, facing the tree.
				local jx, jz = t.x + math.sin(t.yaw) * (edge + 3.6), t.z + math.cos(t.yaw) * (edge + 3.6)
				local jo = group(`catCrew:{k}`, q.id, jx, t.y, jz, t.yaw + math.pi, 0, DONE)
				jo.folk = SideQuests.LOOKS.firefighter
				jo.name = "Firefighter Jo"
				table.insert(out, jo)
			end
		end
		-- The basket by Captain Reyes, a cat more in it for each one down.
		local basket = at("catBasket", q.id, c.reyes, 0, DONE)
		add(basket.pieces, "Basket", "Cylinder", 3.4, 0.55, 0.6, 1.1, 3.2, 3.2, "#c49a6c", { rz = HALF_PI, m = "Fabric" })
		add(basket.pieces, "Blanket", "Cylinder", 3.4, 1.05, 0.6, 0.12, 2.8, 2.8, "#5c6bc0", { rz = HALF_PI, m = "Fabric" })
		table.insert(out, basket)
		for k = 1, 3 do
			local home = at(`catHome:{k}`, q.id, c.reyes, k + 1, DONE)
			-- (Curled up, three to the basket.)
			local a = k / 3 * math.pi * 2
			cat(home.pieces, 3.4 + math.sin(a) * 0.78, 1.1, 0.6 + math.cos(a) * 0.78, a + 1.9, FURS[k], true)
			table.insert(out, home)
		end
	end

	-- 13. Mascot Mix-Up: the four parts of Comet's costume, each outside its shop till found.
	do
		local q = byId.mascot
		local m = CityQuests.mascot()
		local BLUE, GOLD = "#1565c0", "#ffd23f"
		for k, pt in m.parts do
			local g = at(`mascotPart:{k}`, q.id, pt.thing, 0, k)
			local P = g.pieces
			if k == 1 then
				-- His big foam head: a gold star-ball with goggle eyes and a grin.
				add(P, "Head", "Ball", 0, 2, 0, 3.6, 3.4, 3.4, GOLD, { s = "Egg", m = "Fabric" })
				for _, e in { -1, 1 } do
					add(P, "Eye", "Ball", e * 0.75, 2.5, 1.55, 1, 1.15, 0.5, "#ffffff", { s = "Egg" })
					add(P, "Pupil", "Ball", e * 0.7, 2.45, 1.8, 0.42, 0.5, 0.2, "#1b1b1b", { s = "Egg", lod = "fine" })
				end
				add(P, "Grin", "Block", 0, 1.35, 1.62, 1.6, 0.35, 0.3, "#c62828", { rx = 0.3 })
				for j = 0, 4 do
					local a = j / 5 * math.pi * 2
					add(P, "Spike", "Wedge", math.cos(a) * 1.6, 3.4 + math.sin(a) * 0.3, math.sin(a) * 1.4 - 0.3, 0.8, 1.2, 0.8, GOLD, { m = "Fabric", ry = a })
				end
				add(P, "Band", "Block", 0, 3.2, 0, 3.5, 0.4, 3.3, BLUE, { m = "Fabric" })
			elseif k == 2 then
				for _, e in { -1, 1 } do
					add(P, "Glove", "Ball", e * 1.1, 0.75, 0, 1.6, 1.4, 1.9, "#fafafa", { s = "Egg", m = "Fabric", ry = e * 0.3 })
					add(P, "Thumb", "Ball", e * 1.1 + e * 0.6, 0.95, 0.5, 0.6, 0.6, 0.8, "#fafafa", { s = "Egg", m = "Fabric", lod = "fine" })
					add(P, "Cuff", "Cylinder", e * 1.1, 0.75, -1, 0.5, 1.3, 1.3, BLUE, { ry = HALF_PI + e * 0.3, m = "Fabric" })
				end
			elseif k == 3 then
				-- His comet's tail out of a bin: gold flames striped blue.
				add(P, "Bin", "Cylinder", 0, 1.6, 0, 3.2, 2, 2, "#455a64", { rz = HALF_PI, m = "Metal" })
				for j = 0, 3 do
					add(P, "Tail", "Ball", 0.3 + j * 0.5, 3.4 + j * 0.9, 0.1, 1.4 - j * 0.25, 1.3, 1.4 - j * 0.25, if j % 2 == 0 then GOLD else BLUE, { s = "Egg", m = "Fabric" })
				end
			else
				for _, e in { -1, 1 } do
					add(P, "Shoe", "Ball", e * 1.2, 0.7, 0.3, 1.5, 1.3, 2.8, "#c62828", { s = "Egg", m = "Fabric" })
					add(P, "Sole", "Block", e * 1.2, 0.12, 0.3, 1.5, 0.24, 2.7, "#fafafa", { m = "Rubber" })
					add(P, "Lace", "Block", e * 1.2, 1.3, 0.6, 0.9, 0.12, 0.25, "#fafafa", { lod = "fine" })
				end
			end
			table.insert(out, g)
		end
		-- By Comet: a METEORS banner on a stand, and a foam finger.
		local stand = at("mascotStand", q.id, m.comet, 0, DONE)
		add(stand.pieces, "BannerPole", "Cylinder", -3.4, 3.6, -0.4, 7.2, 0.25, 0.25, "#cfd8dc", { rz = HALF_PI, m = "Metal" })
		add(stand.pieces, "BannerFoot", "Cylinder", -3.4, 0.1, -0.4, 0.2, 1.4, 1.4, "#90a4ae", { rz = HALF_PI, m = "Metal" })
		add(stand.pieces, "Banner", "Block", -3.4, 5.4, -0.25, 3.4, 2.4, 0.08, BLUE, { m = "Fabric", text = "GO METEORS", tc = GOLD, ts = "none", both = true, font = "LuckiestGuy", pad = 0.1 })
		table.insert(out, stand)
	end
	-- ---- The Midnight Museum (shared/Museum, CityQuests.torn): the painting's five torn pieces
	-- round the city, each in its own spot till picked up, and Old Mo, the night guard, at the
	-- museum's steps after dark. (The museum itself, the frame and the heist wing: client/Museum.)
	do
		local q = byId.museum
		local NIGHT, GILT = "#1d2d5a", "#d4af37"
		-- A torn scrap of The Midnight Garden: dark blue night, a gold moon or star painted on it,
		-- ragged edges (small chips turned off its sides), lying at a tilt.
		local function scrap(P: { Piece }, u: number, y: number, v: number, ry: number, rx: number, k: number)
			add(P, "Scrap", "Block", u, y, v, 2.4, 0.06, 1.8, NIGHT, { m = "Fabric", ry = ry, rx = rx })
			local c, s_ = math.cos(ry), math.sin(ry)
			local function on(du: number, dv: number): (number, number)
				return u + du * c + dv * s_, v - du * s_ + dv * c
			end
			local a1, b1 = on(1.1, 0.7)
			add(P, "ScrapTear", "Block", a1, y + 0.01, b1, 0.7, 0.07, 0.6, NIGHT, { m = "Fabric", ry = ry + 0.6, rx = rx })
			local a2, b2 = on(-1.0, -0.75)
			add(P, "ScrapTear", "Block", a2, y + 0.01, b2, 0.6, 0.07, 0.5, NIGHT, { m = "Fabric", ry = ry - 0.5, rx = rx })
			local a3, b3 = on(0.4, -0.1)
			add(P, "ScrapPaint", "Cylinder", a3, y + 0.05, b3, 0.04, 0.7, 0.7, GILT, { rz = HALF_PI, ry = ry, lod = "fine" })
			local a4, b4 = on(-0.5, 0.35)
			add(P, "ScrapPaint", "Block", a4, y + 0.05, b4, 0.9, 0.04, 0.3, "#3d6b4a", { ry = ry + 0.2, lod = "fine" })
			local a5, b5 = on(-0.15, 0.95)
			add(P, "ScrapFrame", "Block", a5, y + 0.04, b5, 1.6, 0.08, 0.14, GILT, { m = "Metal", ry = ry, rx = rx, lod = "fine" })
			local _ = k
		end
		for k, t in CityQuests.torn() do
			local g = at(`tornPiece:{k}`, q.id, t.thing, 0, k)
			local P = g.pieces
			if t.where == "steamer" then
				-- A noodle bar's street stall: a little table, a stack of bamboo steamers, the scrap
				-- poking out from under the top one's lid.
				add(P, "StallTable", "Block", 0, 1.5, 0, 3.6, 0.24, 2.2, "#7a2a22", { m = "Wood", solid = true })
				for _, e in { { -1.6, -0.9 }, { 1.6, -0.9 }, { -1.6, 0.9 }, { 1.6, 0.9 } } do
					add(P, "StallLeg", "Block", e[1], 0.7, e[2], 0.2, 1.4, 0.2, "#5a1f19", { m = "Wood" })
				end
				for j = 0, 2 do
					add(P, "Steamer", "Cylinder", -0.4, 1.86 + j * 0.5, 0, 0.48, 1.7, 1.7, "#c9a46a", { rz = HALF_PI, m = "Wood" })
					add(P, "SteamerBand", "Cylinder", -0.4, 1.86 + j * 0.5, 0, 0.12, 1.78, 1.78, "#a07d48", { rz = HALF_PI, m = "Wood", lod = "fine" })
				end
				add(P, "SteamerLid", "Cylinder", -0.4, 3.36, 0, 0.3, 1.8, 1.8, "#b8925a", { rz = HALF_PI, m = "Wood" })
				add(P, "LidKnob", "Ball", -0.4, 3.6, 0, 0.4, 0.3, 0.4, "#8a6a3e", { s = "Egg", m = "Wood", lod = "fine" })
				scrap(P, 0.6, 3.3, 0.5, 0.5, -0.25, k)
				add(P, "Bowl", "Ball", 1.1, 1.85, -0.3, 1, 0.5, 1, "#f5f0e6", { s = "Egg" })
				add(P, "Chopsticks", "Block", 1.1, 2.15, -0.3, 0.08, 0.08, 1.4, "#6d4c33", { ry = 0.4, lod = "fine" })
			elseif t.where == "crates" then
				-- A fishmonger's crates stacked by the door, the scrap wedged between the top two.
				for j, c in { { -0.8, 0.7, 0, 0 }, { 0.9, 0.7, 0.1, 0.1 }, { 0, 2.1, 0, -0.1 } } do
					add(P, "FishCrate", "Block", c[1], c[2], c[3], 1.8, 1.4, 1.6, "#9c7a4e", { m = "WoodPlanks", ry = c[4], solid = true })
					add(P, "CrateSlat", "Block", c[1], c[2] + 0.2, c[3] + 0.81, 1.7, 0.22, 0.06, "#7d5f3a", { m = "WoodPlanks", ry = c[4], lod = "fine" })
					local _ = j
				end
				add(P, "Ice", "Block", 0, 2.86, 0, 1.6, 0.12, 1.4, "#e8f4f8", { m = "Ice" })
				for j = 0, 2 do
					add(P, "Fish", "Ball", -0.5 + j * 0.5, 2.98, -0.2 + j * 0.15, 0.4, 0.3, 1.2, "#9fb3c2", { s = "Egg", m = "Metal", ry = 0.3 * j })
				end
				scrap(P, 0.95, 1.5, 0.85, -0.3, -1.3, k)
			elseif t.where == "door" then
				-- A brass rope stand by the bank's doors, the scrap caught on its rope.
				for _, e in { -1.6, 1.6 } do
					add(P, "RopePost", "Cylinder", e, 1.5, 0, 3, 0.3, 0.3, GILT, { rz = HALF_PI, m = "Metal", solid = true })
					add(P, "RopeFoot", "Cylinder", e, 0.08, 0, 0.16, 1.1, 1.1, GILT, { rz = HALF_PI, m = "Metal" })
					add(P, "RopeTop", "Ball", e, 3.05, 0, 0.45, 0.45, 0.45, GILT, { m = "Metal" })
				end
				for j = 0, 4 do
					local x = -1.4 + j * 0.7
					add(P, "Rope", "Block", x, 2.55 - math.sin(j / 4 * math.pi) * 0.45, 0, 0.75, 0.2, 0.2, "#8e1b1b", { m = "Fabric", rz = (j - 2) * -0.25 })
				end
				scrap(P, 0.2, 1.75, 0.1, 0.2, -1.35, k)
			elseif t.where == "lostfound" then
				-- The arena's lost-and-found box: a cap, a foam finger, an umbrella, the scrap on top.
				add(P, "LostBox", "Block", 0, 1.1, 0, 3, 2.2, 2, "#1565c0", { m = "Wood", solid = true })
				add(P, "LostSign", "Block", 0, 1.3, 1.02, 2.8, 0.9, 0.06, "#1565c0", { text = "LOST & FOUND", tc = "#ffd23f", ts = "none", font = "LuckiestGuy", pad = 0.1, ry = math.pi })
				add(P, "Cap", "Ball", -0.8, 2.35, -0.2, 0.9, 0.5, 0.9, "#c62828", { s = "Egg", m = "Fabric" })
				add(P, "CapPeak", "Block", -0.8, 2.25, 0.35, 0.7, 0.06, 0.5, "#c62828", { m = "Fabric", lod = "fine" })
				add(P, "FoamFinger", "Block", 0.9, 2.9, -0.4, 0.7, 1.6, 0.3, "#ffd23f", { m = "Fabric", rz = -0.2 })
				add(P, "Umbrella", "Cylinder", 1.3, 1.9, 0.5, 3.4, 0.14, 0.14, "#263238", { rz = HALF_PI - 0.35 })
				scrap(P, 0, 2.24, 0.2, -0.2, 0, k)
			else
				-- A crate of old records out on the step, the scrap tucked in among them.
				add(P, "RecordCrate", "Block", 0, 0.8, 0, 2.6, 1.6, 1.8, "#b07a3c", { m = "WoodPlanks", solid = true })
				for j = 0, 7 do
					add(P, "Record", "Block", -1.05 + j * 0.3, 1.55, 0, 0.06, 1.5, 1.5, if j % 3 == 0 then "#1b1b1b" elseif j % 3 == 1 then "#c62828" else "#f9a825", { rz = 0.15 })
				end
				add(P, "RecordSign", "Block", 0, 0.9, 0.92, 2.2, 0.7, 0.06, "#fafafa", { text = "50c", tc = "#1b1b1b", ts = "none", font = "PermanentMarker", pad = 0.1, ry = math.pi })
				scrap(P, 0.3, 2.2, 0, 0.1, -1.35, k)
			end
			table.insert(out, g)
		end
		-- Old Mo, the night guard, at the foot of the museum's steps after dark (his riddle is a
		-- step: he waves when you've all five pieces).
		local sp = Museum.spots()
		local mo = person("museumGuard", q.id, sp.guard, 0, DONE, "nightguard", "Old Mo")
		mo.night = true
		mo.wave, mo.waveTill = 6, 6
		add(mo.pieces, "GuardLantern", "Cylinder", 1.6, 0.6, 0.6, 1.2, 0.8, 0.8, "#2b2b33", { rz = HALF_PI, m = "Metal" })
		add(mo.pieces, "GuardLanternGlow", "Block", 1.6, 0.65, 0.6, 0.55, 0.7, 0.55, "#ffd27a", { m = "Neon", t = 0.1, light = { colour = "#ffcf7a", range = 12, brightness = 0.8 } })
		-- The sleeping guard in the heist wing's gallery, in his chair (shared/Museum.GUARD).
		local gd = Museum.spot(Museum.GUARD.a, Museum.GUARD.l + 1.4, Museum.P, 0, 1)
		person("museumSleeper", q.id, gd, 0, DONE, "sleeper", "")
	end
	-- ---- The Phantom of the Highway (shared/Phantom): the four roadside memorials, always there
	-- (the story is the town's). (The pale car itself, its races and its prize: client/Phantom.)
	do
		local sp = Phantom.spots()
		for _, m in Phantom.MEMORIALS do
			local at = sp[m.id]
			local g = group(`memorial:{m.id}`, "phantom", at.x, at.y, at.z, at.yaw, 0, DONE)
			for _, piece in Phantom.memorial(m, m.id == "danny") do
				table.insert(g.pieces, piece)
			end
			table.insert(out, g)
		end
	end

	-- ---- The Breakaway (shared/Breakaway): the ditches and the broken bridge it leaps, and its posters.
	for _, b in shared("BreakawayProps").groups(add, winter) do
		local g = group(b.id, "breakaway", b.x, b.y, b.z, b.yaw, 0, DONE)
		g.pieces = b.pieces
		table.insert(out, g)
	end

	-- ---- The cliff camps' everyday quests (shared/CampQuests) -----------------------------------
	-- A pine (the camps' own: one of the towns' pine trees, client/TownTrees).
	local function pine(P: { Piece }, u: number, y: number, v: number, h: number)
		FarmProps.pine(P, u, y, v, h / 1.2, winter)
	end
	-- A boulder: three lumps of grey granite.
	local function boulder(P: { Piece }, u: number, y: number, v: number, s_: number, solid: boolean)
		add(P, "Rock", "Ball", u, y + s_ * 0.35, v, s_ * 1.3, s_ * 0.9, s_, "#8a8d8f", { s = "Egg", m = "Slate", solid = solid })
		add(P, "Rock", "Ball", u + s_ * 0.45, y + s_ * 0.2, v - s_ * 0.3, s_ * 0.8, s_ * 0.55, s_ * 0.7, "#7b7e80", { s = "Egg", m = "Slate", solid = solid })
		add(P, "Rock", "Ball", u - s_ * 0.4, y + s_ * 0.15, v + s_ * 0.35, s_ * 0.6, s_ * 0.4, s_ * 0.55, "#9a9c9e", { s = "Egg", m = "Slate" })
		if winter then
			add(P, "RockSnow", "Ball", u, y + s_ * 0.72, v, s_ * 1.05, s_ * 0.22, s_ * 0.8, "#eef3f6", { s = "Egg", m = "Snow" })
		end
	end
	-- A fire ring of stones, logs in it (lit: flames and a glow).
	local function fireRing(P: { Piece }, u: number, y: number, v: number, lit: boolean)
		for k = 0, 7 do
			local a = k / 8 * math.pi * 2
			add(P, "FireStone", "Ball", u + math.cos(a) * 1.5, y + 0.25, v + math.sin(a) * 1.5, 0.8, 0.55, 0.7, "#6f6f6f", { s = "Egg", m = "Slate" })
		end
		for k = 0, 2 do
			add(P, "FireLog", "Cylinder", u, y + 0.35, v, 2, 0.35, 0.35, "#4e342e", { m = "Wood", ry = k * 1.05 })
		end
		if lit then
			add(P, "Flame", "Ball", u, y + 1.0, v, 0.9, 1.5, 0.9, "#ff9f43", { s = "Egg", m = "Neon", t = 0.2, light = { colour = "#ffb366", range = 16, brightness = 1 } })
			add(P, "Flame", "Ball", u + 0.2, y + 0.8, v - 0.1, 0.6, 1, 0.6, "#ffd166", { s = "Egg", m = "Neon", t = 0.1 })
		else
			add(P, "Ash", "Cylinder", u, y + 0.08, v, 0.1, 2.2, 2.2, "#4a4a4a", { rz = HALF_PI })
			add(P, "Smoke", "Ball", u + 0.3, y + 3, v, 1.4, 2.4, 1.4, "#cfd8dc", { s = "Egg", t = 0.55 })
			add(P, "Smoke", "Ball", u + 0.8, y + 5.5, v + 0.3, 2, 2.6, 2, "#cfd8dc", { s = "Egg", t = 0.7 })
		end
	end
	-- A hiker's rucksack, set down.
	local function rucksack(P: { Piece }, u: number, y: number, v: number, turn: number, c: string)
		local o: { Piece } = {}
		add(o, "Pack", "Block", 0, 1.1, 0, 1.5, 2.2, 1, c, { m = "Fabric" })
		add(o, "PackTop", "Ball", 0, 2.25, 0, 1.5, 0.6, 1, c, { s = "Egg", m = "Fabric" })
		add(o, "PackPocket", "Block", 0, 0.8, -0.55, 1.1, 0.9, 0.25, "#37474f", { m = "Fabric" })
		add(o, "BedRoll", "Cylinder", 0, 2.65, 0.1, 1.8, 0.6, 0.6, "#8d6e63", { m = "Fabric" })
		put(P, o, u, y, v, turn)
	end
	-- A bird on its feet: an eagle, heron, kingfisher or snowy owl.
	local function bird(P: { Piece }, u: number, y: number, v: number, turn: number, kind: string)
		put(P, Animals.pieces(kind, nil, { turn = true, idle = true }), u, y, v, turn)
	end
	-- A small camera tripod with a "bird spot" card, where each bird's photo is taken from.
	local function hide(P: { Piece }, u: number, y: number, v: number, turn: number, name: string)
		local o: { Piece } = {}
		tripod(o, 0, 0, 0, 0)
		add(o, "SpotPost", "Block", 1.8, 1.4, 0, 0.25, 2.8, 0.25, "#6d4c33", { m = "Wood" })
		add(o, "SpotCard", "Block", 1.8, 2.9, -0.15, 2.6, 1.1, 0.12, "#fff8e1", { text = name, tc = "#3e2723", font = "LuckiestGuy", pad = 0.08 })
		put(P, o, u, y, v, turn)
	end

	-- 15. Lost Hikers: each hiker in a little copse of pines (Bea at her tent holding her map, Marco
	-- up on a boulder waving, Juniper by a cold fire with its smoke rising), till found; then by
	-- the ranger station's stove; Dale's sign-in board on the porch.
	do
		local q = byId.hikers
		local h = CampQuests.hikers()
		local looks = { "hiker1", "hiker2", "hiker3" }
		for k, st in h.lost do
			local scene = CampQuests.HIKERS[k].scene
			local g = at(`hikerLost:{k}`, q.id, st, 0, 2 * k - 1)
			local P = g.pieces
			-- (The copse: pines round, none in the way of the way in from the station, at -v... the
			-- group faces the station: +v toward it.)
			-- (Behind them and off to the sides, the way in from the station kept open.)
			for j, pa in { { -15, -10 }, { 13, -13 }, { -18, 3 }, { 17, -1 }, { -2, -19 } } do
				pine(P, pa[1], under(g, pa[1], pa[2]) - 0.3, pa[2], 22 + 8 * hash(k * 10 + j, 5))
			end
			for j = 1, 6 do
				local tu, tv = (hash(k, j * 3) - 0.5) * 14, (hash(k, j * 3 + 1) - 0.5) * 14
				tuft(P, tu, under(g, tu, tv), tv, winter, k * 7 + j)
			end
			if scene == "tent" then
				-- A dome tent, its door flap open, pegs and lines.
				add(P, "Tent", "Ball", -4, under(g, -4, -2), -2, 5, 3.4, 4.4, "#ff7043", { s = "Egg", m = "Fabric", solid = true })
				add(P, "TentFly", "Ball", -4, under(g, -4, -2) + 0.2, -2, 4.6, 3.6, 3.6, "#ffab91", { s = "Egg", m = "Fabric" })
				add(P, "TentDoor", "Block", -4, under(g, -4, -2) + 0.8, 0.15, 1.6, 1.6, 0.1, "#4e342e", { m = "Fabric" })
				for _, e in { -1, 1 } do
					add(P, "TentLine", "Block", -4 + e * 3.4, under(g, -4, -2) + 0.6, -2, 0.05, 1.6, 0.05, "#eeeeee", { rz = e * 0.9, lod = "fine" })
				end
				rucksack(P, 2.5, under(g, 2.5, -1), -1, 0.4, "#43a047")
			elseif scene == "rock" then
				boulder(P, 0, under(g, 0, -1) - 0.4, -1, 5, true)
				rucksack(P, 3.5, under(g, 3.5, 1.5), 1.5, -0.6, "#1e88e5")
			else
				fireRing(P, 0, under(g, 0, 2.5), 2.5, false)
				rucksack(P, -3, under(g, -3, 1), 1, 0.9, "#8e24aa")
				add(P, "Log", "Cylinder", 3, under(g, 3, 2.5) + 0.5, 2.5, 3.4, 1, 1, "#6d4c41", { m = "Wood", ry = HALF_PI, solid = true })
			end
			table.insert(out, g)
			-- The hiker (on the rock for Marco).
			local hy = if scene == "rock" then st.y + 3.6 else st.y
			local folk = group(`hiker:{k}`, q.id, st.x, hy, st.z, st.yaw, 0, 2 * k - 1)
			folk.folk = SideQuests.LOOKS[looks[k]]
			folk.name = CampQuests.HIKERS[k].name
			if scene == "rock" then
				folk.wave = true
			end
			table.insert(out, folk)
			-- Back at the station, once brought in (Juniper with you at the end).
			local home = person(`hikerHome:{k}`, q.id, h.home[k], if k < 3 then 2 * k else DONE, DONE, looks[k], CampQuests.HIKERS[k].name, math.pi * 0.15 * (k - 2))
			_ = home
		end
		-- Dale's sign-in board, by the porch: the hikers' names, crossed off as they're found.
		local board = at("hikerBoard", q.id, h.home[2], 0, DONE)
		add(board.pieces, "BoardPost", "Block", 3.2, 1.6, 2.6, 0.3, 3.2, 0.3, "#5d4037", { m = "Wood" })
		add(board.pieces, "BoardPost", "Block", 6.2, 1.6, 2.6, 0.3, 3.2, 0.3, "#5d4037", { m = "Wood" })
		add(board.pieces, "Board", "Block", 4.7, 3.4, 2.6, 3.6, 2.2, 0.2, "#795548", { m = "WoodPlanks" })
		add(board.pieces, "SignIn", "Block", 4.7, 3.4, 2.45, 3.2, 1.8, 0.05, "#f3ead2", { text = "OUT ON THE TRAILS: BEA  MARCO  JUNIPER", tc = "#3a3a46", font = "PermanentMarker", pad = 0.08, ry = math.pi })
		table.insert(out, board)
	end

	-- 16. Birdwatch: the dead pine by the cliff with the eagle on top (seen from the tower's back
	-- catwalk); each shore bird at the water's edge by its photo spot; Wren's photo board at DONE.
	do
		local q = byId.birds
		local b = CampQuests.birds()
		local sn = b.snag
		local g = at("eagleSnag", q.id, sn, 0, DONE)
		local P = g.pieces
		local H = CampQuests.SNAG.h
		add(P, "Snag", "Cylinder", 0, H / 2, 0, H, 1.6, 1.6, "#8d8173", { m = "Wood", rz = HALF_PI, solid = true })
		add(P, "SnagTop", "Cylinder", 0, H + 0.6, 0, 1.2, 1.1, 1.1, "#7a6f62", { m = "Wood", rz = HALF_PI })
		for k, br in { { 0.9, 0.55 * H, 0.7 }, { -0.8, 0.7 * H, -0.6 }, { 0.6, 0.82 * H, 2.2 }, { -0.5, 0.4 * H, 2.6 } } do
			add(P, "SnagBranch", "Cylinder", math.cos(br[3]) * 2, br[2], math.sin(br[3]) * 2, 4.5, 0.4, 0.4, "#8d8173", { m = "Wood", ry = -br[3], rz = br[1] * 0.5 })
		end
		boulder(P, 2, under(g, 2, 2), 2, 3, false)
		table.insert(out, g)
		local eagle = group("eagle", q.id, sn.x, sn.y + H + 1.1, sn.z, sn.yaw, 0, 1)
		bird(eagle.pieces, 0, 0, 0, 0, "eagle")
		table.insert(out, eagle)
		-- (On the catwalk: the photo spot's card on the rail.)
		local cw = b.catwalk
		local walk = group("eagleSpot", q.id, cw.x, cw.y, cw.z, math.atan2(sn.x - cw.x, sn.z - cw.z), 0, 1)
		add(walk.pieces, "SpotCard", "Block", 0, 3.4, 0.8, 2.6, 1.1, 0.12, "#fff8e1", { text = "EAGLE WATCH", tc = "#3e2723", font = "LuckiestGuy", pad = 0.08 })
		table.insert(out, walk)
		local KIND = { "heron", "kingfisher", "owl" }
		for k, st in b.shore do
			local kind = KIND[k]
			local bg = at(`shoreBird:{k}`, q.id, st, 0, DONE)
			local BP = bg.pieces
			-- (The group faces the lake: +v out over the water; the bird at the edge ahead.)
			hide(BP, -3, under(bg, -3, -4), -4, 0, CampQuests.BIRDS[k + 1].name)
			if kind == "heron" then
				for j = 1, 9 do
					local ru, rv = (hash(j, 21) - 0.5) * 6, 5 + hash(j, 22) * 4
					add(BP, "Reed", "Block", ru, under(bg, ru, rv) + 1.4, rv, 0.15, 2.8 + hash(j, 23) * 1.4, 0.15, if winter then "#bcaaa4" else "#7cb342", { rz = (hash(j, 24) - 0.5) * 0.3 })
				end
			elseif kind == "kingfisher" then
				add(BP, "OldPost", "Cylinder", 1, under(bg, 1, 6) + 1.6, 6, 3.2, 0.7, 0.7, "#6d5d4b", { m = "Wood", rz = HALF_PI, solid = true })
			else
				add(BP, "Stump", "Cylinder", 1, under(bg, 1, 5) + 0.9, 5, 1.8, 2.2, 2.2, "#6d4c41", { m = "Wood", rz = HALF_PI, solid = true })
				add(BP, "StumpTop", "Cylinder", 1, under(bg, 1, 5) + 1.82, 5, 0.06, 1.9, 1.9, "#d7b98e", { m = "Wood", rz = HALF_PI })
			end
			table.insert(out, bg)
			local perch = if kind == "kingfisher" then 3.2 elseif kind == "owl" then 1.85 else 0
			local bu, bv = if kind == "heron" then 0 else 1, if kind == "heron" then 5 else (if kind == "owl" then 5 else 6)
			local wx, wz = world(bg, bu, bv)
			local bird_ = group(`bird:{k}`, q.id, wx, st.y + under(bg, bu, bv) + perch, wz, st.yaw + (if kind == "owl" then math.pi else 0.6), 0, k + 1)
			bird(bird_.pieces, 0, 0, 0, 0, kind)
			table.insert(out, bird_)
		end
	end

	-- 17. Silas's Errands: the hotel clerk out front with his letters, the oil can by a farm's gate,
	-- Gran Otto's pie cooling on a table by her porch.
	do
		local q = byId.errands
		local e = CampQuests.errands()
		local clerk = person("errandsClerk", q.id, e.clerk, 0, DONE, "clerk", "Hotel Clerk")
		clerk.hold = { lo = 0, hi = 1, what = "parcel" }
		local oilStep = q.steps[2]
		local can = group("oilCan", q.id, oilStep.x, oilStep.y, oilStep.z, 0, 0, 2)
		local C = can.pieces
		pallet(C, 0, 0, 0, 3, 3)
		-- (The can at the front, toward the road; the farm's oil drum behind it.)
		add(C, "OilCan", "Block", -0.4, 1.6, -0.6, 1.2, 1.9, 0.6, "#c62828", { m = "Metal" })
		add(C, "OilCap", "Cylinder", -0.7, 2.7, -0.6, 0.3, 0.3, 0.3, "#212121", { rz = HALF_PI })
		add(C, "OilHandle", "Block", -0.2, 2.7, -0.6, 0.5, 0.15, 0.25, "#212121")
		add(C, "OilTag", "Block", -0.4, 1.6, -0.92, 0.9, 0.6, 0.04, "#fff8e1", { text = "FOR SILAS", tc = "#3e2723", font = "PermanentMarker", pad = 0.06, ry = math.pi })
		add(C, "Drum", "Cylinder", 0.6, 1.9, 0.8, 2.8, 1.7, 1.7, "#1565c0", { m = "Metal", rz = HALF_PI })
		add(C, "DrumRim", "Cylinder", 0.6, 3.3, 0.8, 0.12, 1.8, 1.8, "#0d47a1", { m = "Metal", rz = HALF_PI })
		table.insert(out, can)
		local pieStep = q.steps[3]
		local tbl = group("errandsPie", q.id, pieStep.x, pieStep.y, pieStep.z, 0, 0, 3)
		table_(tbl.pieces, 0, 0, 0, "#c8e6c9")
		pie(tbl.pieces, 0, 2.75, 0)
		add(tbl.pieces, "PieNote", "Block", 1, 2.78, 0.6, 0.8, 0.5, 0.04, "#fff8e1", { text = "SILAS", tc = "#3e2723", font = "PermanentMarker", pad = 0.06, rx = HALF_PI })
		table.insert(out, tbl)
	end

	-- 18. Night Sky Survey: Orla's logbook on a stand by the telescope; each comet in the night sky
	-- the way the telescope points, from its night till it's logged.
	do
		local q = byId.survey
		local sv = CampQuests.survey()
		local c = sv.camp
		local log = at("surveyLog", q.id, sv.scope, 0, DONE)
		add(log.pieces, "LogStand", "Block", -2.6, 1.6, -1.5, 0.3, 3.2, 0.3, "#5d4037", { m = "Wood" })
		add(log.pieces, "LogBook", "Block", -2.6, 3.3, -1.5, 1.6, 0.25, 1.2, "#283593", { rx = -0.4 })
		add(log.pieces, "LogPage", "Block", -2.6, 3.43, -1.5, 1.4, 1.05, 0.04, "#fff8e1", { rx = HALF_PI - 0.4, text = "COMET LOG", tc = "#283593", font = "PermanentMarker", pad = 0.08 })
		lantern(log.pieces, -1.6, 0, -2.4, true)
		table.insert(out, log)
		for k, cm in CampQuests.COMETS do
			-- (In the camp's frame: u along, v in toward the cliff, up over the pad.)
			local x, z = CampQuests.point(c, cm.u, cm.v)
			local g = group(`comet:{k}`, q.id, sv.scope.x, c.y, sv.scope.z, math.atan2(x - sv.scope.x, z - sv.scope.z), k, k)
			g.night = true
			local d = math.sqrt((x - sv.scope.x) ^ 2 + (z - sv.scope.z) ^ 2)
			local P = g.pieces
			add(P, "CometHead", "Ball", 0, cm.up, d, 10, 10, 10, "#ffffff", { m = "Neon", lod = "both" })
			add(P, "CometGlow", "Ball", 0, cm.up, d, 18, 18, 18, cm.tail, { m = "Neon", t = 0.6, lod = "both" })
			for j = 1, 6 do
				local w = 16 - j * 1.8
				add(P, "CometTail", "Ball", j * 9, cm.up + j * 5, d + j * 4, w, w * 0.7, 14, cm.tail, { s = "Egg", m = "Neon", t = 0.35 + j * 0.09, lod = "both", ry = -0.4, rz = 0.5 })
			end
			table.insert(out, g)
		end
	end

	-- 19. The Midnight Run (shared/MidnightRun): the timing board, dark till its three fuses are
	-- back (each where its note says), then lit; the start gantry, the tunnel gate and the finish
	-- arch over the Old Velora Road, their lamps red at the start once the board's lit and green
	-- along the run.
	do
		local q = byId.midnight
		local t = MidnightRun.things()
		local function place(id: string, sp: any, lo: number, hi: number, pieces: { Piece })
			local g = group(id, q.id, sp.x, sp.y, sp.z, sp.yaw, lo, hi)
			g.pieces = pieces
			table.insert(out, g)
		end
		-- (Each thing once, its changing bits as small groups of their own: a fuse, the board's
		-- bulbs and letters, an arch's lamps.)
		local function split(list: { Piece }, keep: { [string]: boolean }): ({ Piece }, { Piece })
			local base, bits = {}, {}
			for _, p in list do
				table.insert(if keep[p.n] then bits else base, p)
			end
			return base, bits
		end
		local FUSE = { FuseGlass = true, FuseWire = true, FuseCap = true }
		local BOARD = { Bulb = true, Title = true, Leg = true, Time = true, Beat = true, Glow = true, FuseGlass = true, FuseWire = true, FuseCap = true }
		local boardBase, boardDark = split(MidnightRun.board(false), BOARD)
		local _, boardLit = split(MidnightRun.board(true), BOARD)
		place("runBoard", t.board, 0, DONE, boardBase)
		place("runBoardDark", t.board, 0, 5, boardDark)
		place("runBoardLit", t.board, 6, DONE, boardLit)
		for _, f in { { "FuseBox", t.fuseBox, MidnightRun.fuseBox(true), 2 }, { "Truck", t.truck, MidnightRun.truck(true), 3 }, { "Lamp", t.lamp, MidnightRun.lamp(true), 4 } } do
			local base, fuse = split(f[3], FUSE)
			place(`run{f[1]}`, f[2], 0, DONE, base)
			place(`run{f[1]}Fuse`, f[2], 0, f[4], fuse)
		end
		-- (Each arch's lamps: off, red at the start while it's next, green while it's that leg.)
		local LAMPS = { Lamp = true }
		for _, a in { { "Start", t.start, "START", 6, "red", false }, { "Gate", t.gate, "TUNNEL GATE", 7, "go", false }, { "Finish", t.finish, "FINISH", 8, "go", true } } do
			local sp = a[2]
			local gl, gr = MidnightRun.towerGround(sp)
			local low = a[1] == "Gate"
			local base, off = split(MidnightRun.gantry(a[3], "off", gl, gr, a[6], low), LAMPS)
			local _, on = split(MidnightRun.gantry(a[3], a[5], gl, gr, a[6], low), LAMPS)
			place(`run{a[1]}`, sp, 0, DONE, base)
			place(`run{a[1]}Off`, sp, 0, a[4] - 1, off)
			place(`run{a[1]}On`, sp, a[4], a[4], on)
			place(`run{a[1]}Off2`, sp, a[4] + 1, DONE, table.clone(off))
		end
	end


	-- Mango Key's everyday quests (shared/IslandQuests).
	do
		-- Coconut Run: the crate waiting in the plantation's yard (until it's picked up), packed
		-- with coconuts in ice.
		local q = byId.coconuts
		local pick = q.steps[1]
		local gc = group("coconutCrate", q.id, pick.x, pick.y, pick.z, 0.4, 0, 1)
		local C = gc.pieces
		add(C, "CrateBase", "Block", 0, 0.15, 0, 3.6, 0.3, 2.6, "#8d6b44", { m = "WoodPlanks" })
		for _, e in { -1, 1 } do
			add(C, "CrateSide", "Block", e * 1.7, 1.1, 0, 0.2, 1.9, 2.6, "#a77b4f", { m = "WoodPlanks" })
			add(C, "CrateEnd", "Block", 0, 1.1, e * 1.2, 3.2, 1.9, 0.2, "#a77b4f", { m = "WoodPlanks" })
			add(C, "CrateSlat", "Block", 0, 1.1, e * 1.32, 3.4, 0.35, 0.06, "#7a5236", { m = "Wood" })
		end
		add(C, "CrateIce", "Block", 0, 1.85, 0, 3.2, 0.4, 2.2, "#cfefff", { m = "Glass", t = 0.35 })
		for k = 0, 5 do
			local cu, cv = -1.05 + (k % 3) * 1.05, -0.5 + math.floor(k / 3) * 1.0
			add(C, "CrateCoconut", "Ball", cu, 2.25, cv, 1.0, 1.0, 1.0, if k % 2 == 0 then "#6b4a28" else "#7a5a34", { m = "SmoothPlastic" })
		end
		add(C, "CrateFrost", "Block", 0, 2.05, 0, 3.0, 0.1, 2.0, "#ffffff", { m = "Ice", t = 0.5, lod = "fine" })
		table.insert(out, gc)
	end
	do
		-- Lost Board: Lani, old Bo and Iris along the coast, and the board on the sand by the Sea
		-- Stacks (till it's found: Kai holds it after).
		local q = byId.surfboard
		local B = IslandQuests.board()
		local names = { { "lani", "Lani", B.lani, math.pi }, { "bo", "Old Bo", B.bo, -HALF_PI }, { "iris", "Iris", B.iris, math.pi } }
		local spotOf = { lani = "surfpoint", bo = "snapperbay", iris = "lighthousepoint" }
		for _, n in names do
			local F = IslandSpots.frame(spotOf[n[1]])
			local st = n[3]
			local gr = group(`islandFolk:{n[1]}`, q.id, st.x, st.y, st.z, F.yaw + n[4], 0, DONE)
			gr.folk = SideQuests.LOOKS[n[1]]
			gr.name = n[2]
			table.insert(out, gr)
		end
		local bd = q.steps[4]
		local gb = group("lostBoard", q.id, bd.x, bd.y, bd.z, B.boardYaw, 0, 4)
		QuestProps.surfboard(gb.pieces, 0, 0.1, 0, 0, true)
		-- Seaweed caught on it, and its leash trailing on the sand.
		for k, w in { { -0.4, 0.2, 0.5, 2.6 }, { 0.1, 0.9, -0.3, 2.2 }, { 0.5, -0.2, 0.9, 1.8 } } do
			add(gb.pieces, "Seaweed", "Ball", w[1], 0.36 + k * 0.02, w[2], 0.45, 0.16, w[4], if k == 2 then "#6f8f34" else "#4f7a2c", { s = "Egg", m = "SmoothPlastic", ry = w[3], lod = "fine" })
		end
		add(gb.pieces, "Leash", "Block", -0.2, 0.12, -3.6, 0.12, 0.08, 2.4, "#212121", { m = "Fabric", ry = 0.3, lod = "fine" })
		table.insert(out, gb)
		local kai = giverGroup("surfboard")
		if kai then
			kai.hold = { lo = DONE, hi = DONE, what = "surfboard" }
		end
	end
	do
		-- Turtle Night: at night, babies wriggling out of the nest you're heading for (client/
		-- IslandQuests walks them down to the sea once you're there).
		local q = byId.turtles
		for k = 1, 3 do
			local st = q.steps[2 * k - 1]
			local n = IslandSpots.NESTS[IslandQuests.HATCH[k]]
			local F = IslandSpots.frame("turtlebeach")
			local nx, nz = IslandSpots.toWorld(F, n[1], n[2])
			local gy = Island.sample(nx, nz).h
			local gn = group(`hatching:{k}`, q.id, nx, gy, nz, F.yaw, 2 * k - 1, 2 * k - 1)
			gn.night = true
			for e = 0, 2 do
				local a = e / 3 * math.pi * 2 + k
				-- (On the mound: its top's 0.8 over the sand, sloping off.)
				local r = 1.1 + (e % 2) * 0.5
				QuestProps.hatchling(gn.pieces, math.cos(a) * r, 0.75 - r * 0.25, math.sin(a) * r, a + math.pi * 0.5)
			end
			for e = 0, 2 do
				add(gn.pieces, "EggShell", "Ball", (e - 1) * 0.7, 0.85, 0.3, 0.5, 0.3, 0.5, "#f7f1e1", { m = "SmoothPlastic", s = "Egg", lod = "fine" })
			end
			local _ = st
			table.insert(out, gn)
		end
	end

	-- The Sundown Badlands' everyday quests (shared/DesertQuests).
	do
		-- Fossil Dig. In the desert: where each bone's buried, a low crust of cracked earth with its
		-- tip just showing (while the finder's leading you there), then the hole you dug.
		local BONE, BONE_DARK = "#e8dcc2", "#c9b994"
		local q = byId.fossils
		local n = #q.steps
		for k, st in q.steps do
			local bury = group(`boneSpot:{k}`, q.id, st.x, st.y, st.z, k * 1.7, k, k)
			local B = bury.pieces
			add(B, "Crust", "Ball", 0, 0, 0, 4.6, 0.7, 4.0, "#b97f50", { s = "Egg", m = "Sand" })
			add(B, "Crust", "Ball", 0.9, 0.02, 0.7, 2.6, 0.8, 2.2, "#c48d5c", { s = "Egg", m = "Sand" })
			for j = 0, 5 do
				local a = j / 6 * math.pi * 2 + 0.3
				add(B, "Crack", "Block", math.cos(a) * 1.1, 0.33 - 0.04 * (j % 2), math.sin(a) * 0.95, 1.5, 0.05, 0.1, "#6e4527", { ry = -a, rz = -0.16, lod = "fine" })
			end
			add(B, "BoneTip", "Block", -0.3, 0.5, -0.2, 0.42, 1.0, 0.42, BONE, { rz = 0.5, ry = 0.4 })
			add(B, "BoneTip", "Ball", -0.62, 0.95, -0.35, 0.62, 0.5, 0.55, BONE_DARK, { s = "Egg" })
			table.insert(out, bury)
			local hole = group(`boneHole:{k}`, q.id, st.x, st.y, st.z, k * 1.7, k + 1, DONE)
			local H = hole.pieces
			add(H, "Hole", "Cylinder", 0, 0.05, 0, 0.12, 3.2, 3.2, "#5a3a24", { rz = HALF_PI, m = "Sand" })
			for j = 0, 7 do
				local a = j / 8 * math.pi * 2
				local r = 1.85 + 0.12 * (j % 2)
				add(H, "HoleRim", "Ball", math.cos(a) * r, 0.05, math.sin(a) * r, 1.7, 0.7 + 0.15 * (j % 3), 1.0, if j % 2 == 0 then "#c48d5c" else "#b97f50", { s = "Egg", m = "Sand", ry = HALF_PI - a })
			end
			add(H, "Spoil", "Ball", 3.6, 0.1, 0.6, 2.8, 1.8, 2.4, "#b97f50", { s = "Egg", m = "Sand" })
			add(H, "Spoil", "Ball", 4.3, 0.05, -0.7, 1.7, 1.0, 1.6, "#c48d5c", { s = "Egg", m = "Sand" })
			table.insert(out, hole)
		end
		-- At the dig: a little numbered flag where each lost bone goes, then the bones themselves.
		local dx, dy, dz, dyaw = DesertQuests.digFrame()
		local flags = group("fossilGaps", q.id, dx, dy, dz, dyaw, 0, n + 1)
		for k, g in { { 10.6, 0.9 }, { 0.2, 5.6 }, { -12, 1.8 }, { -13.6, 0.6 } } do
			add(flags.pieces, "GapPin", "Block", g[1], 1.0, g[2], 0.12, 2.4, 0.12, "#fafafa", { m = "Metal" })
			add(flags.pieces, "GapFlag", "Block", g[1] + 0.62, 1.85, g[2], 1.15, 0.75, 0.08, "#e05a3a", { m = "Fabric", text = tostring(k), tc = "#ffffff", font = "LuckiestGuy", noFrame = true })
			add(flags.pieces, "GapFlagBack", "Block", g[1] + 0.62, 1.85, g[2] - 0.06, 1.15, 0.75, 0.04, "#c94a2c", { m = "Fabric" })
		end
		table.insert(out, flags)
		local whole = group("fossilWhole", q.id, dx, dy, dz, dyaw, DONE, DONE)
		local W = whole.pieces
		-- The tail's last bones, tapering off to its tip.
		for k = 0, 3 do
			local s = 1.0 - k * 0.2
			add(W, "TailBone", "Ball", 9.9 + k * 0.72, 0.35 - k * 0.04, 0.15 * k, s, s * 0.9, s * 0.9, if k % 2 == 0 then BONE else BONE_DARK, { s = "Egg" })
		end
		-- The front foot's claw: three curved talons.
		for k = -1, 1 do
			Kit.span(W, "Talon", "Block", { -0.5 + k * 0.45, 0.35, 4.8 }, { -0.5 + k * 0.7, 0.55, 5.6 }, 0.34, 0.34, BONE, "SmoothPlastic", { lod = "near" })
			Kit.span(W, "TalonTip", "Block", { -0.5 + k * 0.7, 0.55, 5.6 }, { -0.5 + k * 0.8, 0.1, 6.2 }, 0.22, 0.22, "#fff8e6", "SmoothPlastic", { lod = "near" })
		end
		-- The horn on its brow and the giant tooth at its jaw's front.
		Kit.span(W, "Horn", "Block", { -11.6, 1.5, 0 }, { -12.3, 2.7, 0 }, 0.75, 0.7, BONE_DARK, "SmoothPlastic", { lod = "near" })
		Kit.span(W, "Horn", "Block", { -12.25, 2.6, 0 }, { -13.3, 3.5, 0 }, 0.5, 0.46, BONE, "SmoothPlastic", { lod = "near" })
		Kit.span(W, "HornTip", "Block", { -13.2, 3.42, 0 }, { -14.2, 3.75, 0 }, 0.26, 0.24, "#fff8e6", "SmoothPlastic", { lod = "near" })
		for _, s in { -1, 1 } do
			Kit.span(W, "GiantTooth", "Block", { -13.0, 0.95, s * 0.6 }, { -13.35, 0.15, s * 0.62 }, 0.36, 0.34, "#fff8e6", "SmoothPlastic", { lod = "near" })
		end
		table.insert(out, whole)
	end
	do
		-- Water for the Spur: two empty barrels waiting at the well, their lids off (till you've
		-- filled them), then full ones on the Rusty Spur's boardwalk.
		local q = byId.water
		local well = q.steps[1]
		local W = DesertQuests.water()
		local function barrel(o: { Piece }, u: number, v: number, full: boolean)
			add(o, "WaterBarrel", "Cylinder", u, 1.7, v, 3.2, 2.5, 2.5, "#8a6544", { rz = HALF_PI, m = "WoodPlanks" })
			for _, y in { 0.55, 1.7, 2.85 } do
				add(o, "BarrelHoop", "Cylinder", u, y, v, 0.2, 2.62, 2.62, "#4a4542", { rz = HALF_PI, m = "Metal" })
			end
			add(o, "BarrelRim", "Cylinder", u, 3.32, v, 0.12, 2.5, 2.5, "#6e5036", { rz = HALF_PI, m = "Wood" })
			if full then
				add(o, "BarrelWater", "Cylinder", u, 3.36, v, 0.1, 2.15, 2.15, "#4fa3bd", { rz = HALF_PI, m = "Glass", t = 0.1 })
			else
				add(o, "BarrelInside", "Cylinder", u, 3.36, v, 0.08, 2.15, 2.15, "#3a2a1e", { rz = HALF_PI })
			end
		end
		local empty = group("wellBarrels", q.id, W.wellSide.x, well.y, W.wellSide.z, W.wellYaw, 0, 1)
		barrel(empty.pieces, 0, 0, false)
		barrel(empty.pieces, 2.9, 0.4, false)
		add(empty.pieces, "BarrelLid", "Cylinder", -2.0, 1.2, 0.3, 0.25, 2.4, 2.4, "#7a5a3a", { rz = 0.35, m = "WoodPlanks" })
		add(empty.pieces, "Bucket", "Cylinder", 1.4, 0.6, -1.9, 1.2, 1.1, 1.1, "#8fa0a5", { rz = HALF_PI, m = "Metal" })
		table.insert(out, empty)
		local full = group("spurBarrels", q.id, W.side.x, W.side.y, W.side.z, W.sideYaw, DONE, DONE)
		barrel(full.pieces, 0, 0, true)
		barrel(full.pieces, 2.8, 0, true)
		add(full.pieces, "Ladle", "Block", 0.7, 3.6, 0.2, 1.6, 0.12, 0.16, "#b0b8bc", { ry = 0.5, rz = 0.2, m = "Metal", lod = "fine" })
		table.insert(out, full)
		local bea = giverGroup("water")
		if bea then
			bea.hold = { lo = 0, hi = DONE - 1, what = "pail" }
		end
	end
	do
		-- Lost Hiker: down on the canyon's floor after dark, a dead little campfire and their pack
		-- beside them; then safe outside a room at the motel.
		local q = byId.losthiker
		local H = DesertQuests.hiker()
		local at0 = H.hiker
		local lost = group("desertHiker", q.id, at0.x, at0.y, at0.z, H.yaw, 0, 1)
		lost.night = true
		lost.folk = SideQuests.LOOKS.deserthiker
		lost.name = "Robin"
		lost.wave = true
		local L = lost.pieces
		for k = 0, 6 do
			local a = k / 7 * math.pi * 2
			add(L, "FireStone", "Ball", 4 + math.cos(a) * 1.3, 0.2, 1 + math.sin(a) * 1.3, 0.8, 0.6, 0.7, if k % 2 == 0 then "#8a6a58" else "#75594a", { s = "Egg", m = "Slate" })
		end
		add(L, "FireAsh", "Cylinder", 4, 0.06, 1, 0.1, 2, 2, "#3b3533", { rz = HALF_PI, m = "Slate" })
		add(L, "FireLog", "Cylinder", 3.9, 0.3, 1, 1.9, 0.4, 0.4, "#2e2622", { ry = 0.5, m = "Wood" })
		add(L, "FireLog", "Cylinder", 4.1, 0.45, 1, 1.8, 0.36, 0.36, "#3a2e27", { ry = -0.8, m = "Wood" })
		add(L, "Pack", "Block", -2.6, 1.05, 0.4, 1.6, 2.1, 1.1, "#c62828", { m = "Fabric", rz = 0.12 })
		add(L, "PackFlap", "Block", -2.72, 2.1, 0.45, 1.7, 0.35, 1.25, "#8e1b1b", { m = "Fabric", rz = 0.12 })
		add(L, "PackPocket", "Block", -2.55, 0.8, 1.02, 1.1, 0.9, 0.3, "#a82323", { m = "Fabric", rz = 0.12 })
		add(L, "PackRoll", "Cylinder", -2.8, 2.55, 0.4, 2.1, 0.75, 0.75, "#3d6b57", { m = "Fabric", rz = 0.12 })
		table.insert(out, lost)
		local h = H.home
		local safe = group("desertHikerSafe", q.id, h.x, h.y, h.z, math.atan2(-h.ox, -h.oz), DONE, DONE)
		local look = table.clone(SideQuests.LOOKS.deserthiker)
		look.hold = nil
		safe.folk = look
		safe.name = "Robin"
		table.insert(out, safe)
	end

	-- Snowcrest Peaks' everyday quests (shared/SnowQuests).
	do
		-- Lost Skier: what they dropped down the slope, then the skier themself in a hollow in the snow
		-- after dark, their flare lit; then warm outside the hut.
		local S = SnowQuests.skier()
		local q = "lostskier"
		local SNOW, SHADE = "#f4f7fa", "#dfe8f0"
		-- The furrow a fall left: a groove with low banks, running downhill toward (tx, tz).
		local function furrow(o: { Piece }, n: number)
			for k = 0, n - 1 do
				for _, s in { -1, 1 } do
					add(o, "Furrow", "Ball", s * (1.1 + 0.15 * (k % 2)), 0, 1.6 + k * 2.3, 1.1, 0.7 - 0.05 * (k % 3), 2.9, if (k + s) % 3 == 0 then SHADE else SNOW, { s = "Egg", m = "Snow", ry = s * 0.08 })
				end
			end
		end
		local pole = group("skierPole", q, S.pole.x, S.pole.y, S.pole.z, facing(S.pole.x, S.pole.z, S.glove.x, S.glove.z), 0, 2)
		furrow(pole.pieces, 5)
		-- (Stuck in the snow at a slant: shaft, grip and strap, basket.)
		local P = pole.pieces
		Kit.span(P, "PoleShaft", "Block", { 0.1, -0.3, 0 }, { 1.3, 4.1, -0.5 }, 0.16, 0.16, "#00acc1", "Metal", { lod = "near" })
		Kit.span(P, "PoleGrip", "Block", { 1.24, 3.85, -0.475 }, { 1.5, 4.8, -0.58 }, 0.3, 0.3, "#23262e", "Rubber", { lod = "near" })
		Kit.span(P, "PoleBand", "Block", { 0.78, 2.2, -0.28 }, { 0.92, 2.7, -0.34 }, 0.19, 0.19, "#ffca28", "SmoothPlastic", { lod = "near" })
		add(P, "PoleBasket", "Cylinder", 0.3, 0.42, -0.08, 0.08, 0.8, 0.8, "#23262e", { rz = HALF_PI - 0.27 })
		Kit.span(P, "PoleStrap", "Block", { 1.45, 4.6, -0.56 }, { 2.0, 4.0, -0.5 }, 0.06, 0.16, "#23262e", "Fabric", { lod = "fine" })
		add(P, "PoleHeap", "Ball", 0.1, 0, 0, 1.7, 0.8, 1.5, SNOW, { s = "Egg", m = "Snow" })
		table.insert(out, pole)
		local glove = group("skierGlove", q, S.glove.x, S.glove.y, S.glove.z, facing(S.glove.x, S.glove.z, S.skier.x, S.skier.z), 0, 3)
		furrow(glove.pieces, 4)
		-- A big padded mitt, palm down on a heap, its cuff to the slope.
		local G = glove.pieces
		add(G, "GloveHeap", "Ball", 0, 0.1, 0, 3.0, 1.2, 2.6, SNOW, { s = "Egg", m = "Snow" })
		add(G, "GlovePalm", "Ball", 0, 0.95, 0.1, 1.15, 0.62, 1.4, "#ff7043", { s = "Egg", m = "Fabric" })
		for k = -1, 2 do
			add(G, "GloveFinger", "Ball", -0.13 + k * 0.27, 0.92, 0.98, 0.31, 0.36, 0.85, "#ff7043", { s = "Egg", m = "Fabric", ry = (k - 0.5) * 0.1 })
		end
		add(G, "GloveThumb", "Ball", -0.66, 0.92, 0.32, 0.34, 0.36, 0.8, "#ff7043", { s = "Egg", m = "Fabric", ry = -0.75 })
		add(G, "GloveCuff", "Cylinder", 0, 0.92, -0.75, 0.75, 0.95, 0.95, "#23262e", { ry = HALF_PI, m = "Fabric" })
		add(G, "GloveTrim", "Cylinder", 0, 0.92, -1.1, 0.16, 1.02, 1.02, "#ffca28", { ry = HALF_PI, m = "Fabric" })
		table.insert(out, glove)
		local k = S.skier
		local lost = group("snowSkier", q, k.x, k.y, k.z, S.yaw, 0, 3)
		lost.night = true
		lost.folk = SideQuests.LOOKS.snowskier
		lost.name = "Remy"
		lost.wave = true
		local L = lost.pieces
		-- The wall of snow they dug for shelter, their skis crossed upright in it, the lost pole's twin.
		for j = 0, 8 do
			local a = 0.35 + j / 8 * (math.pi - 0.7)
			add(L, "SnowWall", "Ball", math.cos(a) * 4.2, 0.5, -math.sin(a) * 3.6 + 0.4, 2.3, 2.6 + 0.35 * (j % 3), 1.9, if j % 3 == 1 then SHADE else SNOW, { s = "Egg", m = "Snow", ry = -a })
		end
		for _, s in { -1, 1 } do
			Kit.span(L, "LostSki", "Block", { 3.2 + s * 0.9, 0.2, -2.6 }, { 3.2 - s * 0.7, 6.4, -2.9 - s * 0.08 }, 0.45, 0.12, "#ffca28", "SmoothPlastic", { lod = "near" })
			Kit.span(L, "LostSkiTip", "Block", { 3.2 - s * 0.7, 6.4, -2.9 - s * 0.08 }, { 3.2 - s * 0.85, 6.95, -2.7 - s * 0.08 }, 0.4, 0.1, "#ff7043", "SmoothPlastic", { lod = "near" })
		end
		Kit.span(L, "LostPole", "Block", { -3.0, 0.2, -2.2 }, { -2.4, 4.7, -2.7 }, 0.16, 0.16, "#00acc1", "Metal", { lod = "near" })
		Kit.span(L, "LostPoleGrip", "Block", { -2.42, 4.55, -2.68 }, { -2.3, 5.4, -2.78 }, 0.3, 0.3, "#23262e", "Rubber", { lod = "near" })
		add(L, "Pack", "Block", -2.3, 1.0, 0.2, 1.5, 1.9, 1.0, "#5e35b1", { m = "Fabric", rz = 0.14 })
		add(L, "PackFlap", "Block", -2.42, 1.95, 0.24, 1.6, 0.35, 1.15, "#4527a0", { m = "Fabric", rz = 0.14 })
		add(L, "PackPocket", "Block", -2.24, 0.75, 0.75, 1.0, 0.8, 0.3, "#6d43c4", { m = "Fabric", rz = 0.14 })
		table.insert(out, lost)
		local h = S.home
		local safe = group("snowSkierSafe", q, h.x, h.y, h.z, math.atan2(-h.ox, -h.oz), DONE, DONE)
		local look = table.clone(SideQuests.LOOKS.snowskier)
		look.hold = nil
		safe.folk = look
		safe.name = "Remy"
		table.insert(out, safe)
	end
	do
		-- Cocoa Run: Greta's tray goes with you; Ivo at Halfway waves you in, then has his cocoa.
		local c = SnowQuests.cocoa()
		local greta = giverGroup("cocoarun")
		if greta then
			greta.hold = { lo = 0, hi = 0, what = "cocoa" }
		end
		local v = c.patrol
		local ivo = group("cocoaPatrol", "cocoarun", v.x, v.y, v.z, math.atan2(-v.ox, -v.oz), 0, DONE)
		ivo.folk = SideQuests.LOOKS.ivo
		ivo.name = "Ivo"
		ivo.waveTill = DONE
		ivo.hold = { lo = DONE, hi = DONE, what = "cocoa" }
		table.insert(out, ivo)
	end
	return out
end

QuestProps.build = build

-- Whether a group shows at step (0 not begun .. DONE).
function QuestProps.shows(g: Group, step: number): boolean
	return step >= g.lo and step <= g.hi
end

return QuestProps
