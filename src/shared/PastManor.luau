--!strict
-- Steele Mansion after dark, 1955 (shared/PastCase's safe; the house's outside is shared/PastPlaces'):
-- its rooms (a dining room, the great hall and its stairs, a library; upstairs a gallery and the
-- study with the safe) and the four guards who walk it with flashlights. All in the mansion's own
-- frame: u across the front, v in from the drive, y up from the town's road.
--
-- The way in is round the back: past the man in the garden, in by the kitchen door, over the hall
-- behind the second man's back, up the stairs while the one in the gallery is looking the other way.
-- The guards go by the server's clock, so friends dodge the same men; client/PastGuards draws them
-- and does the looking.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Kit = shared("PastKit")
local Props = shared("IslandKit")

local Manor = {}

type Piece = { [string]: any }
type Out = { Piece }
type Extra = { [string]: any }

local HALF_PI = math.pi / 2
local box, post, rod, shade = Props.box, Props.post, Props.rod, Props.shade
local IRON = Kit.IRON

-- The house: the lawn's height round it, its size, and its two floors and their ceilings.
Manor.Y = 3.4
Manor.W, Manor.D = 74, 34
local Y = Manor.Y
local F1, C1, F2, C2 = Y + 2.4, Y + 15.2, Y + 16.4, Y + 29.6
Manor.F1, Manor.F2 = F1, F2
-- The kitchen door in the back wall, the doorways across the hall, and the hole the stairs come up.
Manor.BACK = { u = -20.4, half = 2.6, h = 9.4 }
local BACK = Manor.BACK
local WAY = { v0 = 4.5, v1 = 11.5, h = 10 }
local HOLE = { u0 = -7.6, u1 = 9.2, v0 = 26 }

-- ---- The guards ------------------------------------------------------------------------------------

-- Each walks from one end of his beat to the other and back, stopping at both; there he turns to
-- look `look` (radians, 0 = in along +v, HALF_PI = along +u) for a while, then goes back.
export type Guard = { name: string, seed: number, y: number, a: { number }, b: { number }, lookA: number, lookB: number, pace: number, wait: number, from: number }
Manor.GUARDS = {
	{ name = "front", seed = 11, y = Y, a = { -40, -17.4 }, b = { 40, -17.4 }, lookA = math.pi, lookB = math.pi, pace = 7, wait = 2.6, from = 0 },
	{ name = "garden", seed = 12, y = Y, a = { -42, 43 }, b = { 40, 43 }, lookA = 0, lookB = 0, pace = 7.5, wait = 2.4, from = 6 },
	{ name = "hall", seed = 13, y = F1, a = { -28, 8 }, b = { 28, 8 }, lookA = 0, lookB = 0, pace = 6.5, wait = 2.8, from = 3 },
	{ name = "gallery", seed = 14, y = F2, a = { -28, 12 }, b = { 5, 13 }, lookA = 0, lookB = 0, pace = 6, wait = 3, from = 9 },
} :: { Guard }
Manor.SIGHT = 24 -- studs a flashlight reaches
Manor.SPREAD = math.rad(25) -- to either side of where it points
Manor.NOTICE = 0.55 -- seconds in the light before he's sure
Manor.TURN = 0.45 -- seconds to turn round

local function angle(from: number, to: number, x: number): number
	local d = (to - from + math.pi) % (2 * math.pi) - math.pi
	return from + d * x
end
local function smooth(x: number): number
	local c = math.clamp(x, 0, 1)
	return c * c * (3 - 2 * c)
end
-- Seconds of guard g's whole round.
function Manor.round(g: Guard): number
	local len = math.sqrt((g.b[1] - g.a[1]) ^ 2 + (g.b[2] - g.a[2]) ^ 2)
	return 2 * (len / g.pace + g.wait)
end
-- Where he is at server time t: u, v, which way he's looking, and whether he's walking.
function Manor.guardAt(g: Guard, t: number): (number, number, number, boolean)
	local du, dv = g.b[1] - g.a[1], g.b[2] - g.a[2]
	local len = math.sqrt(du * du + dv * dv)
	local walk = len / g.pace
	local x = (t + g.from) % (2 * (walk + g.wait))
	local out = math.atan2(du, dv)
	local home = out + math.pi
	local T = Manor.TURN
	local function stood(s: number, came: number, look: number, goes: number): number
		if s < T then
			return angle(came, look, smooth(s / T))
		end
		return angle(look, goes, smooth((s - (g.wait - T)) / T))
	end
	if x < walk then
		return g.a[1] + du * x / walk, g.a[2] + dv * x / walk, out, true
	elseif x < walk + g.wait then
		return g.b[1], g.b[2], stood(x - walk, out, g.lookB, home), false
	elseif x < 2 * walk + g.wait then
		local q = (x - walk - g.wait) / walk
		return g.b[1] - du * q, g.b[2] - dv * q, home, true
	end
	return g.a[1], g.a[2], stood(x - 2 * walk - g.wait, home, g.lookA, out), false
end
-- Whether someone at (u, y, v), y at their feet, is in guard g's light at time t, walls aside.
function Manor.lit(g: Guard, t: number, u: number, y: number, v: number): boolean
	if math.abs(y - g.y) > 5 then
		return false
	end
	local gu, gv, look = Manor.guardAt(g, t)
	local du, dv = u - gu, v - gv
	local d = math.sqrt(du * du + dv * dv)
	if d > Manor.SIGHT then
		return false
	elseif d < 3 then
		return true -- (Walked right into him.)
	end
	return math.abs((math.atan2(du, dv) - look + math.pi) % (2 * math.pi) - math.pi) < Manor.SPREAD
end
-- Where anyone they catch is put: out on the road, by the gate.
Manor.OUTSIDE = { 0, 0, -112 }
-- Inside the grounds, as far as the guards care.
function Manor.within(u: number, v: number): boolean
	return math.abs(u) < 75 and v > -45 and v < 75
end

-- ---- The rooms -------------------------------------------------------------------------------------

local function maker(out: Out): (string, number, number, number, number, number, number, string, string?, Extra?) -> Piece
	return function(n, u, y, v, w, h, d, c, m, e)
		return box(out, n, "Block", u, y, v, w, h, d, c, m, e)
	end
end
local function lod(name: string, e: Extra?): Extra
	local x: Extra = e or {}
	x.lod = name
	return x
end
local function NEAR(e: Extra?): Extra
	return lod("near", e)
end
local function FINE(e: Extra?): Extra
	return lod("fine", e)
end
local function SOLID(e: Extra?): Extra
	local x = lod("near", e)
	x.solid = true
	return x
end
local function words(e: Extra): Extra
	e.noFrame, e.dressed = true, true
	e.ts = "none"
	e.font = e.font or "LuckiestGuy"
	e.lod = "near"
	return e
end

local OAK, DARK, GILT, RED, CREAM = "#7a4a2c", "#4a2a1c", "#c9a24a", "#7d2430", "#efe6d4"
local BOOKS = { "#7d2430", "#2f4f3f", "#26344a", "#8a5a34", "#5a4a6a", "#c9a24a", "#3b3f46" }

-- The outside walls (hollow, the kitchen door open): in place of one solid block.
function Manor.shell(out: Out, wall: string, trim: string)
	local put = maker(out)
	local W, D = Manor.W, Manor.D
	local top = Y + 30
	local BOTH = function(): Extra
		return { lod = "both", solid = true }
	end
	put("SteeleWall", 0, (Y + top) / 2, 0.5, W, top - Y, 1, wall, "Brick", BOTH())
	for _, s in { -1, 1 } do
		put("SteeleWall", s * (W / 2 - 0.5), (Y + top) / 2, D / 2, 1, top - Y, D - 2, wall, "Brick", BOTH())
		put("SteeleBelt", s * (W / 2 + 0.05), Y + 15.4, D / 2, 0.8, 0.9, D + 0.8, trim, "Limestone", { lod = "both" })
		put("SteeleBelt", 0, Y + 15.4, D / 2 + s * (D / 2 + 0.05), W, 0.9, 0.8, trim, "Limestone", { lod = "both" })
	end
	local l, r = BACK.u - BACK.half, BACK.u + BACK.half
	put("SteeleWall", (-W / 2 + l) / 2, (Y + top) / 2, D - 0.5, l + W / 2, top - Y, 1, wall, "Brick", BOTH())
	put("SteeleWall", (r + W / 2) / 2, (Y + top) / 2, D - 0.5, W / 2 - r, top - Y, 1, wall, "Brick", BOTH())
	put("SteeleWall", BACK.u, (F1 + BACK.h + top) / 2, D - 0.5, BACK.half * 2, top - F1 - BACK.h, 1, wall, "Brick", BOTH())
	-- The kitchen door, standing open, three steps down to the garden and a lamp over it.
	put("KitchenDoor", l - 0.1, F1 + BACK.h / 2, D + 2.42, 0.3, BACK.h - 0.2, 4.1, "#2f4f3f", "Wood", NEAR())
	put("KitchenDoorPane", l + 0.08, F1 + 6.4, D + 2.4, 0.1, 3.6, 3, "#ffe3b0", "Glass", NEAR({ lamp = "#ffd890", t = 0.1 }))
	box(out, "KitchenKnob", "Ball", l + 0.3, F1 + 4, D + 4.3, 0.45, 0.45, 0.45, GILT, "Metal", FINE())
	for _, s in { -1, 1 } do
		put("KitchenJamb", BACK.u + s * (BACK.half + 0.35), F1 + BACK.h / 2, D + 0.1, 0.8, BACK.h, 0.5, trim, "Wood", NEAR())
	end
	put("KitchenLintel", BACK.u, F1 + BACK.h + 0.34, D + 0.1, BACK.half * 2 + 1.5, 0.8, 0.5, trim, "Wood", NEAR())
	for k = 0, 2 do
		local h = 2.4 - k * 0.8
		put("KitchenStep", BACK.u, Y + h / 2 - 0.05, D + 1.6 + k * 1.3, 7, h, 1.4 + (if k == 0 then 1 else 0), trim, "Limestone", SOLID())
	end
	rod(out, "KitchenLampArm", { r + 1.8, F1 + 8.6, D }, { r + 1.8, F1 + 8.9, D + 1.2 }, 0.2, IRON, "Metal", FINE())
	box(out, "KitchenLamp", "Ball", r + 1.8, F1 + 8.4, D + 1.3, 1, 1, 1, "#fff1cf", "Neon", NEAR({ lamp = "#ffdf9e", light = { range = 20, brightness = 0.8, colour = "#ffdca0" } }))
end

-- A window from inside: night glass, white bars, long curtains. Its wall faces along v by dir.
local function window(out: Out, u: number, y: number, v: number, dir: number, h: number, c: string)
	local put = maker(out)
	put("WindowNight", u, y + h / 2, v + dir * 0.06, 4.6, h, 0.1, "#1c2740", "Glass", NEAR())
	put("WindowBar", u, y + h / 2, v + dir * 0.14, 0.22, h, 0.12, CREAM, "Wood", FINE())
	put("WindowBar", u, y + h / 2, v + dir * 0.14, 4.6, 0.22, 0.12, CREAM, "Wood", FINE())
	for _, s in { -1, 1 } do
		put("Curtain", u + s * 2.7, y + h / 2 - 0.4, v + dir * 0.4, 1.7, h + 1.4, 0.5, c, "Fabric", NEAR())
		for i = -1, 1 do
			put("CurtainFold", u + s * 2.7 + i * 0.5, y + h / 2 - 0.4, v + dir * 0.7, 0.24, h + 1.4, 0.16, shade(c, 0.82), "Fabric", FINE())
		end
	end
	put("CurtainTop", u, y + h + 0.6, v + dir * 0.55, 7.6, 1.2, 0.9, shade(c, 0.9), "Fabric", NEAR())
end

-- A picture in a gilt frame on a wall facing along v by dir (or along u, side).
local function painting(out: Out, u: number, y: number, v: number, w: number, h: number, along: string, dir: number, kind: number)
	local function slab(n: string, x: number, yy: number, ww: number, hh: number, deep: number, thick: number, c: string, m: string, e: Extra)
		if along == "v" then
			box(out, n, "Block", u + x, y + yy, v + dir * deep, ww, hh, thick, c, m, e)
		else
			box(out, n, "Block", u + dir * deep, y + yy, v + x, thick, hh, ww, c, m, e)
		end
	end
	slab("PictureFrame", 0, 0, w + 0.8, h + 0.8, 0.12, 0.24, GILT, "Metal", NEAR())
	if kind == 1 then -- (A Steele of old: dark coat, white collar, a stern brow.)
		slab("PictureBack", 0, 0, w, h, 0.26, 0.06, "#7a6a4a", "SmoothPlastic", NEAR())
		slab("PictureCoat", 0, -h * 0.3, w * 0.66, h * 0.4, 0.3, 0.06, "#2c3850", "SmoothPlastic", NEAR())
		slab("PictureShirt", 0, -h * 0.18, w * 0.16, h * 0.2, 0.34, 0.06, "#f4efe4", "SmoothPlastic", FINE())
		slab("PictureFace", 0, h * 0.1, w * 0.32, h * 0.32, 0.34, 0.06, "#e0b894", "SmoothPlastic", NEAR())
		slab("PictureHair", 0, h * 0.27, w * 0.36, h * 0.1, 0.38, 0.06, "#c9c4ba", "SmoothPlastic", FINE())
		slab("PictureBrow", 0, h * 0.16, w * 0.24, h * 0.025, 0.39, 0.04, "#6a5a4a", "SmoothPlastic", FINE())
		slab("PictureMoustache", 0, h * 0.03, w * 0.2, h * 0.045, 0.39, 0.04, "#c9c4ba", "SmoothPlastic", FINE())
	else -- (Hills under an evening sky, or a ship out at sea.)
		slab("PictureBack", 0, 0, w, h, 0.26, 0.06, if kind == 2 then "#e8b27a" else "#a9c3cf", "SmoothPlastic", NEAR())
		slab("PictureLand", 0, -h * 0.3, w, h * 0.39, 0.3, 0.06, if kind == 2 then "#5f6f42" else "#3f6474", "SmoothPlastic", NEAR())
		if kind == 2 then
			slab("PictureHill", -w * 0.2, -h * 0.05, w * 0.5, h * 0.16, 0.29, 0.06, "#7d8a5a", "SmoothPlastic", FINE())
			slab("PictureSun", w * 0.24, h * 0.18, h * 0.16, h * 0.16, 0.3, 0.04, "#fbe3a8", "SmoothPlastic", FINE())
		else
			slab("PictureHull", 0, -h * 0.1, w * 0.36, h * 0.08, 0.35, 0.05, "#4a2a1c", "SmoothPlastic", FINE())
			slab("PictureSail", 0, h * 0.1, w * 0.22, h * 0.28, 0.35, 0.05, "#f4efe4", "SmoothPlastic", FINE())
		end
	end
end

-- A wall of books against a wall: its back at v (or u) facing by dir, floor y, `long` wide, h high.
local function shelves(out: Out, u: number, y: number, v: number, long: number, h: number, along: string, dir: number, seed: number)
	local function slab(n: string, x: number, yy: number, ww: number, hh: number, deep: number, thick: number, c: string, m: string, e: Extra)
		if along == "v" then
			box(out, n, "Block", u + x, y + yy, v + dir * deep, ww, hh, thick, c, m, e)
		else
			box(out, n, "Block", u + dir * deep, y + yy, v + x, thick, hh, ww, c, m, e)
		end
	end
	slab("BookCase", 0, h / 2, long, h, 0.8, 1.6, DARK, "Wood", SOLID())
	slab("BookCrown", 0, h + 0.15, long + 0.5, 0.5, 0.9, 2, OAK, "Wood", NEAR())
	local rows = math.floor((h - 0.8) / 2)
	for r = 0, rows - 1 do
		local yy = 0.6 + r * (h - 0.6) / rows
		slab("BookShelf", 0, yy - 0.12, long - 0.3, 0.2, 1.7, 0.3, OAK, "Wood", NEAR())
		local x = -long / 2 + 0.5
		local i = 0
		while x < long / 2 - 0.9 do
			local w = 0.9 + ((i * 7 + r * 5 + seed) % 5) * 0.26
			w = math.min(w, long / 2 - 0.4 - x)
			local hh = 1.15 + ((i * 3 + r * 7 + seed) % 4) * 0.12
			-- (A run of a set, its gilt bands across it.)
			slab("Books", x + w / 2, yy + hh / 2, w - 0.06, hh, 1.64, 0.2, BOOKS[(i * 2 + r * 3 + seed) % #BOOKS + 1], "SmoothPlastic", NEAR())
			if i % 2 == 0 then
				slab("BookBand", x + w / 2, yy + hh * 0.7, w - 0.06, 0.08, 1.76, 0.02, GILT, "Metal", FINE())
			end
			x += w
			i += 1
		end
	end
end

-- A deep armchair facing `yaw` (0 = along +v).
local function armchair(out: Out, u: number, y: number, v: number, yaw: number, c: string)
	local s, k = math.sin(yaw), math.cos(yaw)
	local function part(n: string, x: number, yy: number, z: number, w: number, h: number, d: number, cc: string, e: Extra)
		local p = box(out, n, "Block", u + x * k + z * s, y + yy, v - x * s + z * k, w, h, d, cc, "Fabric", e)
		p.ry = yaw
	end
	part("ChairSeat", 0, 1.1, 0, 3, 1.3, 3, c, SOLID())
	for _, e in { -1, 1 } do
		for _, f in { -1.2, 1.2 } do
			part("ChairFoot", e * 1.2, 0.24, f, 0.34, 0.5, 0.34, "#3a2418", NEAR())
		end
	end
	part("ChairBack", 0, 2.9, -1.4, 3.4, 3.8, 0.9, c, SOLID())
	for _, e in { -1, 1 } do
		part("ChairArm", e * 1.7, 1.7, 0.1, 0.7, 2.2, 3, shade(c, 0.88), NEAR())
	end
	part("ChairCushion", 0, 1.9, 0.2, 2.5, 0.4, 2.4, shade(c, 1.15), FINE())
end

local function chandelier(out: Out, u: number, y: number, v: number, top: number, r: number, light: Extra)
	post(out, "ChandelierRod", u, y, v, top - y, 0.18, GILT, "Metal", NEAR())
	post(out, "ChandelierHub", u, y - 0.6, v, 1.2, 0.9, GILT, "Metal", NEAR())
	local n = 6
	for i = 0, n - 1 do
		local an = i * 2 * math.pi / n
		local x, z = math.sin(an) * r, math.cos(an) * r
		rod(out, "ChandelierArm", { u, y - 0.2, v }, { u + x, y - 0.3, v + z }, 0.16, GILT, "Metal", NEAR())
		post(out, "ChandelierCandle", u + x, y - 0.3, v + z, 0.8, 0.24, "#f7f1e4", "SmoothPlastic", FINE())
		box(out, "ChandelierFlame", "Ball", u + x, y + 0.7, v + z, 0.4, 0.4, 0.4, "#fff1cf", "Neon", NEAR({ lamp = "#ffdf9e", light = if i == 0 then light else nil }))
	end
end

-- Everything indoors, and the back garden.
function Manor.rooms(out: Out)
	local put = maker(out)
	local WARM = "#ffd9a0"
	-- The floors, ceilings and the slab between, its hole left for the stairs.
	local function slab(u0: number, u1: number, v0: number, v1: number)
		put("UpperFloor", (u0 + u1) / 2, (C1 + F2) / 2, (v0 + v1) / 2, u1 - u0, F2 - C1, v1 - v0, OAK, "WoodPlanks", SOLID())
	end
	slab(-36, 36, 1, HOLE.v0)
	slab(-36, HOLE.u0, HOLE.v0, 33)
	slab(HOLE.u1, 36, HOLE.v0, 33)
	local function ceiling(u0: number, u1: number, v0: number, v1: number, y: number)
		put("Ceiling", (u0 + u1) / 2, y - 0.05, (v0 + v1) / 2, u1 - u0, 0.1, v1 - v0, "#f4ecda", "SmoothPlastic", NEAR())
	end
	ceiling(-36, 36, 1, HOLE.v0, C1)
	ceiling(-36, HOLE.u0, HOLE.v0, 33, C1)
	ceiling(HOLE.u1, 36, HOLE.v0, 33, C1)
	ceiling(-36, 36, 1, 33, C2)
	for _, r in { { u = -24, c = "#8a5a34" }, { u = 24, c = "#6a4028" } } do
		put("RoomFloor", r.u, F1 + 0.02, 17, 23.4, 0.08, 32, r.c, "WoodPlanks", NEAR())
	end
	for i = 0, 5 do
		for j = 0, 7 do
			put("HallTile", -10 + i * 4, F1 + 0.02, 3 + j * 4, 4, 0.08, 4, if (i + j) % 2 == 0 then "#efe9dc" else "#2f3338", "Marble", NEAR())
		end
	end
	-- The walls between the rooms, papered both sides.
	local PAPER = { dining = "#5a2a30", hall = "#d9c9a4", library = "#2f4438", gallery = "#c9b48a", study = "#33475c" }
	local function partition(u: number, y0: number, y1: number, gap0: number, gap1: number, gapTop: number, left: string, right: string)
		local function run(v0: number, v1: number, b: number, t: number)
			if v1 - v0 < 0.05 then
				return
			end
			put("InnerWall", u, (b + t) / 2, (v0 + v1) / 2, 0.8, t - b, v1 - v0, CREAM, "SmoothPlastic", SOLID())
			for _, s in { -1, 1 } do
				local c = if s < 0 then left else right
				put("InnerPaper", u + s * 0.44, (b + t) / 2, (v0 + v1) / 2, 0.08, t - b, v1 - v0, c, "SmoothPlastic", NEAR())
				if b == y0 then
					put("InnerDado", u + s * 0.52, b + 1.7, (v0 + v1) / 2, 0.14, 3.4, v1 - v0, OAK, "Wood", NEAR())
					put("InnerRail", u + s * 0.6, b + 3.5, (v0 + v1) / 2, 0.24, 0.26, v1 - v0, DARK, "Wood", FINE())
				end
			end
		end
		run(1, gap0, y0, y1)
		run(gap1, 33, y0, y1)
		run(gap0, gap1, y0 + gapTop, y1)
		for _, v in { gap0, gap1 } do
			put("DoorwayPost", u, y0 + gapTop / 2, v, 1.3, gapTop, 0.5, DARK, "Wood", NEAR())
		end
		put("DoorwayHead", u, y0 + gapTop + 0.2, (gap0 + gap1) / 2, 1.3, 0.6, gap1 - gap0 + 1, DARK, "Wood", NEAR())
	end
	partition(-12, F1, C1, WAY.v0, WAY.v1, WAY.h, PAPER.dining, PAPER.hall)
	partition(12, F1, C1, WAY.v0, WAY.v1, WAY.h, PAPER.hall, PAPER.library)
	partition(-12, F2, C2, 5, 21, 11, PAPER.gallery, PAPER.gallery)
	partition(12, F2, C2, 17, 22.4, 9.6, PAPER.gallery, PAPER.study)
	-- The outside walls' own paper, dado and windows.
	local function lined(u0: number, u1: number, y0: number, y1: number, c: string, curtain: string, back: { number }, front: { number }, h: number, gap: boolean?)
		local mid, w = (u0 + u1) / 2, u1 - u0
		put("RoomPaper", mid, (y0 + y1) / 2, 1.05, w, y1 - y0, 0.1, c, "SmoothPlastic", NEAR())
		put("RoomDado", mid, y0 + 1.7, 1.16, w, 3.4, 0.14, OAK, "Wood", NEAR())
		put("RoomRail", mid, y0 + 3.5, 1.24, w, 0.26, 0.24, DARK, "Wood", FINE())
		local runs = { { u0, u1 } }
		if gap then
			runs = { { u0, BACK.u - BACK.half }, { BACK.u + BACK.half, u1 } }
			put("RoomPaper", BACK.u, (y0 + BACK.h + y1) / 2, 32.95, BACK.half * 2, y1 - y0 - BACK.h, 0.1, c, "SmoothPlastic", NEAR())
		end
		for _, r in runs do
			local m, ww = (r[1] + r[2]) / 2, r[2] - r[1]
			put("RoomPaper", m, (y0 + y1) / 2, 32.95, ww, y1 - y0, 0.1, c, "SmoothPlastic", NEAR())
			put("RoomDado", m, y0 + 1.72, 32.84, ww, 3.4, 0.14, OAK, "Wood", NEAR())
			put("RoomRail", m, y0 + 3.5, 32.76, ww, 0.26, 0.24, DARK, "Wood", FINE())
		end
		for _, s in { -1, 1 } do
			local u = if s < 0 then u0 else u1
			if math.abs(u) == 36 then
				put("RoomPaper", u - s * 0.05, (y0 + y1) / 2, 17, 0.1, y1 - y0, 31.8, c, "SmoothPlastic", NEAR())
				put("RoomDado", u - s * 0.16, y0 + 1.7, 17, 0.14, 3.4, 31.8, OAK, "Wood", NEAR())
				put("RoomRail", u - s * 0.24, y0 + 3.5, 17, 0.24, 0.26, 31.8, DARK, "Wood", FINE())
			end
		end
		put("RoomCornice", mid, y1 - 0.4, 1.3, w, 0.7, 0.5, "#f4ecda", "SmoothPlastic", NEAR())
		put("RoomCornice", mid, y1 - 0.4, 32.7, w, 0.7, 0.5, "#f4ecda", "SmoothPlastic", NEAR())
		for _, u in front do
			window(out, u, y0 + 4, 1.1, 1, h, curtain)
		end
		for _, u in back do
			window(out, u, y0 + 4, 32.9, -1, h, curtain)
		end
	end
	lined(-36, -12.4, F1, C1, PAPER.dining, "#a8434e", { -30.6 }, { -30.6, -20.4 }, 6.8, true)
	lined(-11.6, 11.6, F1, C1, PAPER.hall, RED, {}, {}, 6.8)
	lined(12.4, 36, F1, C1, PAPER.library, "#6a7f4a", {}, { 20.4, 30.6 }, 6.8)
	lined(-36, -12.4, F2, C2, PAPER.gallery, RED, { -30.6, -20.4 }, { -20.4 }, 6.8)
	lined(-11.6, 11.6, F2, C2, PAPER.gallery, RED, { 0 }, { -6, 6 }, 6.8)
	lined(12.4, 36, F2, C2, PAPER.study, "#8a5a34", { 20.4, 30.6 }, { 30.6 }, 6.8)

	-- ---- Downstairs -----------------------------------------------------------------------------
	-- The dining room: a table laid for eight, the sideboard, a folding screen by the kitchen door.
	put("DiningRug", -28, F1 + 0.08, 19.6, 11.4, 0.08, 15, "#a8434e", "Fabric", NEAR())
	put("DiningRug", -28, F1 + 0.1, 19.6, 10.4, 0.08, 14, "#e2cfa0", "Fabric", NEAR())
	put("DiningRug", -28, F1 + 0.12, 19.6, 9.8, 0.08, 13.4, "#7d2430", "Fabric", NEAR())
	put("DiningTable", -28, F1 + 3, 19.6, 4.6, 0.4, 11.6, DARK, "Wood", SOLID())
	put("TableCloth", -28, F1 + 3.23, 19.6, 1.8, 0.08, 12, "#f7f1e4", "Fabric", NEAR())
	for _, z in { -4, 4 } do
		post(out, "TableLeg", -28, F1 + 0.1, 19.6 + z, 2.8, 1, DARK, "Wood", NEAR())
		put("TableFoot", -28, F1 + 0.25, 19.6 + z, 3.4, 0.4, 0.8, DARK, "Wood", FINE())
	end
	for i = 0, 3 do
		local v = 19.6 - 4.2 + i * 2.8
		for _, s in { -1, 1 } do
			put("DiningSeat", -28 + s * 3.4, F1 + 1.7, v, 1.8, 0.4, 1.8, "#a8434e", "Fabric", NEAR())
			put("DiningBack", -28 + s * 4.2, F1 + 3.1, v, 0.25, 2.6, 1.8, DARK, "Wood", NEAR())
			for _, e in { -0.75, 0.75 } do
				post(out, "DiningLeg", -28 + s * 2.7, F1 + 0.1, v + e, 1.5, 0.2, DARK, "Wood", FINE())
				post(out, "DiningLeg", -28 + s * 4.2, F1 + 0.1, v + e, 1.8, 0.2, DARK, "Wood", FINE())
			end
			post(out, "Plate", -28 + s * 1.6, F1 + 3.24, v, 0.08, 1.1, "#f7f7f2", "SmoothPlastic", FINE())
			post(out, "Glass", -28 + s * 1.1, F1 + 3.24, v + 0.8, 0.7, 0.3, "#dfeef2", "Glass", FINE())
		end
	end
	for _, z in { -2.4, 2.4 } do
		post(out, "Candlestick", -28, F1 + 3.26, 19.6 + z, 1.1, 0.3, GILT, "Metal", NEAR())
		post(out, "Candle", -28, F1 + 4.3, 19.6 + z, 0.9, 0.2, "#f7f1e4", "SmoothPlastic", NEAR())
		box(out, "CandleFlame", "Ball", -28, F1 + 5.35, 19.6 + z, 0.3, 0.4, 0.3, "#ffd890", "Neon", NEAR({ lamp = "#ffcf7a", light = if z < 0 then { range = 22, brightness = 0.8, colour = WARM } else nil }))
	end
	put("Sideboard", -34.7, F1 + 1.9, 28, 2.2, 3.6, 7, OAK, "Wood", SOLID())
	put("SideboardTop", -34.6, F1 + 3.8, 28, 2.6, 0.3, 7.4, DARK, "Wood", NEAR())
	for i = 0, 2 do
		put("SideboardDoor", -33.55, F1 + 1.8, 25.8 + i * 2.2, 0.1, 2.8, 1.9, shade(OAK, 1.15), "Wood", FINE())
		box(out, "Tureen", "Ball", -34.6, F1 + 4.5, 25.8 + i * 2.2, 1.2, 1.1, 1.2, "#cfd6da", "Metal", NEAR())
	end
	painting(out, -35.9, F1 + 7.6, 28, 5, 3.6, "u", 1, 3)
	-- (The fireplace, and the first Steele over it.)
	put("FireBreast", -35.2, (F1 + C1) / 2, 17, 1.6, C1 - F1, 8, "#8f6a55", "Brick", SOLID())
	put("FireMouth", -34.38, F1 + 1.9, 17, 0.1, 3.6, 4, "#17120f", "SmoothPlastic", NEAR())
	for i = -1, 1 do
		box(out, "FireLog", "Cylinder", -34.1, F1 + 0.5 + math.abs(i) * -0.1, 17 + i * 0.7, 0.5, 0.6, 0.6, "#4a2f1c", "Wood", FINE())
		box(out, "FireFlame", "Ball", -34.2, F1 + 1.2 + (1 - math.abs(i)) * 0.4, 17 + i * 0.8, 0.5, 1.3 + (1 - math.abs(i)) * 0.7, 0.8, if i == 0 then "#ffcf5a" else "#ff8a3a", "Neon", NEAR({ lamp = "#ff9a4a", light = if i == 0 then { range = 18, brightness = 0.9, colour = "#ff9a5a" } else nil }))
	end
	put("FireShelf", -34.2, F1 + 4.6, 17, 1.4, 0.5, 8.6, "#efe6d4", "Marble", NEAR())
	for _, s in { -1, 1 } do
		put("FirePillar", -34.2, F1 + 2.2, 17 + s * 3, 0.8, 4.4, 1.4, "#efe6d4", "Marble", NEAR())
	end
	painting(out, -34.4, F1 + 8.2, 17, 3.8, 5, "u", 1, 1)
	for k = 0, 3 do
		-- (Four painted leaves, zigzag, tall enough to stand behind.)
		local p = put("FoldingScreen", BACK.u - 3.6 + k * 2.4, F1 + 3.7, 26.4 + (if k % 2 == 0 then 0.4 else -0.4), 2.62, 7.4, 0.2, "#d9b98a", "Fabric", SOLID())
		p.ry = if k % 2 == 0 then 0.35 else -0.35
		for _, z in { 0.14, -0.14 } do
			local q = put("ScreenPanel", BACK.u - 3.6 + k * 2.4, F1 + 3.7, 26.4 + (if k % 2 == 0 then 0.4 else -0.4) + z, 2, 6.2, 0.06, if k % 2 == 0 then "#2f7d6c" else "#a8434e", "Fabric", NEAR())
			q.ry = p.ry
		end
	end
	chandelier(out, -24, C1 - 3.4, 12, C1, 2.4, { range = 24, brightness = 0.7, colour = WARM })
	-- The great hall: the stairs up the back wall in red, a tall clock, busts on plinths.
	put("HallRunner", 0, F1 + 0.08, 12, 7, 0.08, 20, RED, "Fabric", NEAR())
	for _, s in { -1, 1 } do
		put("HallRunnerEdge", s * 3.2, F1 + 0.11, 12, 0.3, 0.08, 20, GILT, "Fabric", FINE())
	end
	local n = 14
	local rise, run = (F2 - F1) / n, 1.3
	local U0 = HOLE.u1 - n * run
	for k = 0, n - 1 do
		local h = (k + 1) * rise
		local u = U0 + (k + 0.5) * run
		put("Stair", u, F1 + h / 2, 29.6, run, h, 6.4, CREAM, "Marble", SOLID())
		put("StairTread", u - 0.08, F1 + h + 0.03, 29.6, run + 0.16, 0.1, 4, RED, "Fabric", NEAR())
		post(out, "Baluster", u, F1 + h, 26.6, 2.9, 0.26, "#f7f1e4", "Wood", NEAR())
	end
	rod(out, "HandRail", { U0 + 0.4, F1 + rise + 3, 26.6 }, { HOLE.u1, F2 + 3, 26.6 }, 0.42, DARK, "Wood", NEAR())
	post(out, "Newel", U0 - 0.2, F1, 26.6, 4.6, 0.8, DARK, "Wood", NEAR())
	box(out, "NewelBall", "Ball", U0 - 0.2, F1 + 5, 26.6, 1.1, 1.1, 1.1, GILT, "Metal", NEAR())
	put("StairSide", (U0 + HOLE.u1) / 2 + 5, F1 + 3.6, 26.36, 8, 7.2, 0.08, OAK, "Wood", NEAR())
	-- (The front door from inside: locked, two bolts across.)
	put("FrontDoor", 0, F1 + 5.6, 1.2, 7, 11.2, 0.4, "#4a2320", "Wood", NEAR())
	put("FrontDoorLine", 0, F1 + 5.6, 1.42, 0.12, 11.2, 0.04, "#2a1412", "Wood", FINE())
	for _, y in { 3.4, 7.4 } do
		put("FrontBolt", 0, F1 + y, 1.55, 3.4, 0.4, 0.3, GILT, "Metal", NEAR())
	end
	for _, s in { -1, 1 } do
		put("FrontDoorPost", s * 3.9, F1 + 5.8, 1.3, 0.8, 11.8, 0.7, CREAM, "Wood", NEAR())
		put("Plinth", s * 8.4, F1 + 1.9, 3, 1.9, 3.8, 1.9, "#efe6d4", "Marble", SOLID())
		put("PlinthCap", s * 8.4, F1 + 3.9, 3, 2.3, 0.3, 2.3, "#efe6d4", "Marble", FINE())
		post(out, "BustFoot", s * 8.4, F1 + 4, 3, 0.6, 1, "#f7f7f2", "Marble", NEAR())
		put("BustChest", s * 8.4, F1 + 5, 3, 1.7, 1, 0.9, "#f7f7f2", "Marble", NEAR())
		box(out, "BustHead", "Egg", s * 8.4, F1 + 6.2, 3.05, 1, 1.4, 1.1, "#f7f7f2", "Marble", NEAR())
	end
	put("FrontDoorHead", 0, F1 + 11.8, 1.3, 8.8, 0.8, 0.8, CREAM, "Wood", NEAR())
	put("TallClock", 10.8, F1 + 4.4, 17, 1.4, 8.8, 2, DARK, "Wood", SOLID())
	put("TallClockCrown", 10.7, F1 + 9, 17, 1.8, 0.5, 2.5, OAK, "Wood", NEAR())
	box(out, "TallClockFace", "Cylinder", 10.05, F1 + 7.4, 17, 0.12, 1.5, 1.5, "#f7f1e4", "SmoothPlastic", NEAR())
	put("TallClockHand", 9.96, F1 + 7.65, 17, 0.05, 0.6, 0.1, "#1d1d1f", "SmoothPlastic", FINE())
	put("TallClockHand", 9.96, F1 + 7.4, 17.2, 0.05, 0.1, 0.45, "#1d1d1f", "SmoothPlastic", FINE())
	put("TallClockDoor", 10.06, F1 + 3.8, 17, 0.08, 4, 1.2, "#8fa3ad", "Glass", NEAR({ t = 0.4 }))
	box(out, "TallClockWeight", "Cylinder", 10.02, F1 + 2.8, 17, 0.1, 0.8, 0.8, GILT, "Metal", FINE())
	painting(out, -11.4, F1 + 7.6, 18.6, 4.4, 5.6, "u", 1, 1)
	chandelier(out, 0, C1 - 3.6, 12, C1, 3, { range = 30, brightness = 0.8, colour = WARM })
	-- The library: books to the ceiling, two chairs by a lamp, a globe.
	shelves(out, 35.9, F1, 17, 28, 11, "u", -1, 1)
	shelves(out, 24, F1, 32.8, 19, 11, "v", -1, 4)
	put("LibraryRug", 24, F1 + 0.08, 17.4, 14, 0.08, 10, "#2f5a4a", "Fabric", NEAR())
	put("LibraryRug", 24, F1 + 0.1, 17.4, 12.8, 0.08, 8.8, "#c9b48a", "Fabric", NEAR())
	put("LibraryRug", 24, F1 + 0.12, 17.4, 12, 0.08, 8, "#2f5a4a", "Fabric", NEAR())
	armchair(out, 20, F1 + 0.1, 20, HALF_PI + 0.5, "#6a3a28")
	armchair(out, 28, F1 + 0.1, 20, -HALF_PI - 0.5, "#6a3a28")
	post(out, "LampTable", 24, F1 + 0.1, 22.4, 2.2, 0.4, DARK, "Wood", NEAR())
	post(out, "LampTableTop", 24, F1 + 2.3, 22.4, 0.25, 2.4, DARK, "Wood", NEAR())
	post(out, "TableLampStem", 24, F1 + 2.5, 22.4, 1.4, 0.3, GILT, "Metal", NEAR())
	post(out, "TableLampShade", 24, F1 + 3.8, 22.4, 1.2, 1.7, "#e8c98a", "Neon", NEAR({ lamp = "#ffdf9e", light = { range = 26, brightness = 0.8, colour = WARM } }))
	post(out, "GlobeStand", 15.6, F1, 28, 1.8, 0.4, DARK, "Wood", NEAR())
	post(out, "GlobeRing", 15.6, F1 + 2.6, 28, 0.2, 3, GILT, "Metal", NEAR())
	box(out, "Globe", "Ball", 15.6, F1 + 2.8, 28, 2.5, 2.5, 2.5, "#5f8fa0", "SmoothPlastic", SOLID())
	for i = 0, 3 do
		box(out, "GlobeLand", "Ball", 15.6 + math.sin(i * 1.9) * 0.62, F1 + 3 + math.cos(i * 2.7) * 0.5, 28 + math.cos(i * 1.9) * 0.62, 1.4, 1.1, 1.4, "#c9b06a", "SmoothPlastic", FINE())
	end

	-- ---- Upstairs -------------------------------------------------------------------------------
	-- The rail round the stairs' hole.
	local function railing(u0: number, v0: number, u1: number, v1: number)
		local du, dv = u1 - u0, v1 - v0
		local len = math.sqrt(du * du + dv * dv)
		rod(out, "LandingRail", { u0, F2 + 3, v0 }, { u1, F2 + 3, v1 }, 0.4, DARK, "Wood", NEAR())
		local c = math.max(1, math.floor(len / 1.3))
		for i = 0, c do
			post(out, "LandingPost", u0 + du * i / c, F2, v0 + dv * i / c, 2.9, 0.26, "#f7f1e4", "Wood", NEAR())
		end
		put("LandingGuard", (u0 + u1) / 2, F2 + 1.6, (v0 + v1) / 2, math.abs(du) + 0.2, 3.2, math.abs(dv) + 0.2, CREAM, "SmoothPlastic", SOLID({ t = 1 }))
	end
	railing(HOLE.u0, HOLE.v0 - 0.2, HOLE.u1, HOLE.v0 - 0.2)
	railing(HOLE.u0 - 0.2, HOLE.v0, HOLE.u0 - 0.2, 32.6)
	put("GalleryRunner", -12, F2 + 0.06, 12.6, 44, 0.08, 6, RED, "Fabric", NEAR())
	for _, s in { -1, 1 } do
		put("GalleryRunnerEdge", -12, F2 + 0.09, 12.6 + s * 2.7, 44, 0.08, 0.3, GILT, "Fabric", FINE())
	end
	-- The gallery: Steele's cups in glass cases, one stand with nothing on it yet.
	for i, e in { { u = -31, v = 27.6 }, { u = -24, v = 27.6 }, { u = -17, v = 27.6 }, { u = -31, v = 5.4 } } do
		local u, v = e.u, e.v
		put("CupPlinth", u, F2 + 1.7, v, 2.8, 3.4, 2.8, DARK, "Wood", SOLID())
		put("CupTop", u, F2 + 3.5, v, 3.2, 0.3, 3.2, OAK, "Wood", NEAR())
		put("CupCase", u, F2 + 5.4, v, 2.7, 3.5, 2.7, "#dfeef2", "Glass", NEAR({ t = 0.75 }))
		local s = if v > 16 then -1 else 1
		local plate = put("CupYear", u, F2 + 2.4, v + s * 1.46, 1.8, 0.8, 0.1, GILT, "Metal", words({ text = tostring(1951 + i), tc = "#2a2f38", pad = 0.04 }))
		if s > 0 then
			plate.ry = math.pi
		end
		if i < 4 then
			post(out, "CupFoot", u, F2 + 3.65, v, 0.3, 1.2, GILT, "Metal", FINE())
			post(out, "CupStem", u, F2 + 3.9, v, 0.8, 0.35, GILT, "Metal", FINE())
			post(out, "CupBowl", u, F2 + 4.7, v, 1.3, 1.3, GILT, "Metal", NEAR())
			for _, h in { -1, 1 } do
				put("CupHandle", u + h * 0.85, F2 + 5.4, v, 0.4, 0.8, 0.16, GILT, "Metal", FINE())
			end
		end
	end
	painting(out, -35.9, F2 + 7, 12.6, 8, 5, "u", 1, 2)
	painting(out, -30.6, F2 + 7.2, 1.1, 6, 4.2, "v", 1, 3)
	painting(out, 0, F2 + 7.2, 1.1, 4.4, 5.6, "v", 1, 1)
	painting(out, 11.5, F2 + 7.2, 9, 5, 3.8, "u", -1, 2)
	for _, u in { -8.8, 8.8 } do
		-- (Ferns on stands either side of the landing.)
		post(out, "FernStand", u, F2, 3.4, 2.6, 1.2, DARK, "Wood", NEAR())
		post(out, "FernPot", u, F2 + 2.6, 3.4, 1.2, 1.7, "#b0603a", "SmoothPlastic", NEAR())
		for i = 0, 6 do
			local an = i * math.pi * 2 / 7
			local leaf = box(out, "FernLeaf", "Block", u + math.sin(an) * 1, F2 + 4.5, 3.4 + math.cos(an) * 1, 0.5, 0.1, 2.4, if i % 2 == 0 then "#4f7f3f" else "#5f8f4a", "Grass", NEAR())
			leaf.ry, leaf.rx = an, -0.5
		end
	end
	chandelier(out, 0, C2 - 3.4, 13, C2, 2.6, { range = 26, brightness = 0.7, colour = WARM })
	chandelier(out, -24, C2 - 3.4, 13, C2, 2.6, { range = 24, brightness = 0.7, colour = WARM })
	-- The study: his desk, his books, somebody else's drawings on the board, and the safe.
	put("StudyRug", 24, F2 + 0.06, 15, 15, 0.08, 12, "#7d2430", "Fabric", NEAR())
	put("StudyRug", 24, F2 + 0.08, 15, 13.8, 0.08, 10.8, "#d9c08a", "Fabric", NEAR())
	put("StudyRug", 24, F2 + 0.1, 15, 13, 0.08, 10, "#26344a", "Fabric", NEAR())
	put("StudyDesk", 24, F2 + 3, 9.6, 9, 0.45, 4.4, DARK, "Wood", SOLID())
	put("StudyLeather", 24, F2 + 3.25, 9.6, 6.6, 0.06, 3, "#2f4f3f", "Fabric", NEAR())
	for _, s in { -1, 1 } do
		put("DeskDrawers", 24 + s * 3.3, F2 + 1.4, 9.6, 2.2, 2.8, 4, OAK, "Wood", SOLID())
		for r = 0, 2 do
			put("DeskDrawer", 24 + s * 3.3, F2 + 0.6 + r * 0.85, 7.56, 1.9, 0.7, 0.08, shade(OAK, 1.15), "Wood", FINE())
			box(out, "DrawerKnob", "Ball", 24 + s * 3.3, F2 + 0.6 + r * 0.85, 7.46, 0.22, 0.22, 0.22, GILT, "Metal", FINE())
		end
	end
	put("DeskFront", 24, F2 + 1.5, 11.6, 8.8, 2.8, 0.2, OAK, "Wood", NEAR())
	armchair(out, 24, F2 + 0.1, 5.4, 0, "#4a2a1c")
	post(out, "DeskLampFoot", 27, F2 + 3.25, 10, 0.2, 1.1, GILT, "Metal", FINE())
	post(out, "DeskLampStem", 27, F2 + 3.4, 10, 1.5, 0.2, GILT, "Metal", NEAR())
	box(out, "DeskLampShade", "Cylinder", 27, F2 + 5, 10, 2.2, 0.9, 0.9, "#3fae6a", "Neon", NEAR({ lamp = "#5fd08a", light = { range = 24, brightness = 1, colour = WARM } }))
	put("DeskPhone", 21, F2 + 3.55, 9.4, 1.1, 0.6, 1.1, "#1d1d1f", "SmoothPlastic", NEAR())
	put("DeskReceiver", 21, F2 + 4.05, 9.4, 1.7, 0.35, 0.4, "#1d1d1f", "SmoothPlastic", FINE())
	for i = 0, 2 do
		put("DeskPaper", 23.4 + i * 0.7, F2 + 3.3 + i * 0.02, 9.2 + i * 0.5, 1.3, 0.03, 1.7, "#f7f1e4", "SmoothPlastic", FINE()).ry = i * 0.3 - 0.2
	end
	shelves(out, 20, F2, 1.2, 12, 10.6, "v", 1, 2)
	shelves(out, 25.5, F2, 32.8, 2.5, 9.4, "v", -1, 6)
	-- (A drawing board with a long low car on it, in white on blue.)
	local bu, bv = 16.2, 27.6
	local b0 = put("DrawingBoard", bu, F2 + 4.4, bv, 5.4, 3.8, 0.2, OAK, "Wood", SOLID())
	b0.ry, b0.rx = math.pi + 0.35, -0.3
	-- (A point of the board's own face: x across, y up, z off it.)
	local function on(x: number, y: number, z: number): (number, number, number)
		local ry, rx = math.pi + 0.35, -0.3
		local up, off = y * math.cos(rx) - z * math.sin(rx), y * math.sin(rx) + z * math.cos(rx)
		return bu + x * math.cos(ry) + off * math.sin(ry), F2 + 4.4 + up, bv - x * math.sin(ry) + off * math.cos(ry)
	end
	local su, sy, sv = on(0, 0, 0.12)
	local b1 = put("DrawingSheet", su, sy, sv, 4.9, 3.3, 0.06, "#2f5f8f", "SmoothPlastic", NEAR())
	b1.ry, b1.rx = b0.ry, b0.rx
	for i, q in { { 0, -0.4, 3.8, 0.1 }, { -0.5, 0.35, 1.7, 0.1 }, { -1.85, -0.02, 0.1, 0.75 }, { 1.85, -0.1, 0.1, 0.6 }, { 1.1, 0.12, 1.5, 0.1 } } do
		local lu, ly, lv = on(q[1], q[2], 0.17)
		local l = put("DrawingLine", lu, ly, lv, q[3], q[4], 0.05, "#f4f8ff", "SmoothPlastic", FINE())
		l.ry, l.rx = b0.ry, b0.rx
		l.tag = `sheet{i}`
	end
	for _, s in { -1, 1 } do
		rod(out, "BoardLeg", { bu + s * 1.9, F2, bv + 1.6 - s * 0.6 }, { bu + s * 1.6, F2 + 4.6, bv + 0.3 - s * 0.5 }, 0.24, DARK, "Wood", NEAR())
		rod(out, "BoardLeg", { bu + s * 1.9, F2, bv - 1.2 - s * 0.6 }, { bu + s * 1.6, F2 + 4.6, bv + 0.3 - s * 0.5 }, 0.24, DARK, "Wood", NEAR())
	end
	-- The safe in the end wall, its picture swung out of the way.
	local S = Manor.SAFE
	put("SafeFrame", 35.7, S.y, S.v, 0.5, 5.4, 5.4, DARK, "Wood", NEAR())
	put("SafeBody", 35.5, S.y, S.v, 0.6, 4.6, 4.6, "#4a5258", "Metal", SOLID())
	put("SafeDoor", 35.1, S.y, S.v, 0.3, 3.9, 3.9, "#5f6a72", "Metal", NEAR())
	box(out, "SafeDial", "Cylinder", 34.85, S.y + 0.5, S.v, 0.3, 1.6, 1.6, "#1d1f22", "Metal", NEAR())
	box(out, "SafeDialRim", "Cylinder", 34.9, S.y + 0.5, S.v, 0.2, 1.9, 1.9, "#d9dee2", "Metal", NEAR())
	box(out, "SafeKnob", "Cylinder", 34.6, S.y + 0.5, S.v, 0.4, 0.7, 0.7, "#d9dee2", "Metal", FINE())
	for i = 0, 11 do
		local an = i * math.pi / 6
		local t = put("SafeTick", 34.68, S.y + 0.5 + math.cos(an) * 0.64, S.v + math.sin(an) * 0.64, 0.04, 0.2, 0.06, "#f7f7f2", "SmoothPlastic", FINE())
		t.rx = an
	end
	for i = 0, 2 do
		local an = i * math.pi * 2 / 3
		rod(out, "SafeWheel", { 34.6, S.y - 1.1, S.v }, { 34.6, S.y - 1.1 + math.cos(an) * 0.8, S.v + math.sin(an) * 0.8 }, 0.2, GILT, "Metal", FINE())
	end
	local swung = put("SafePicture", 33.6, S.y, S.v - 3.4, 4.8, 5, 0.3, GILT, "Metal", NEAR())
	swung.ry = 0.35
	local art = put("SafePictureArt", 33.65, S.y, S.v - 3.22, 4.2, 4.4, 0.1, "#a9c3cf", "SmoothPlastic", NEAR())
	art.ry = 0.35
	painting(out, 35.9, F2 + 7.4, 6.4, 5, 3.8, "u", -1, 2)
	painting(out, 35.9, F2 + 7.4, 27, 5.6, 4.2, "u", -1, 3)
	-- (A long leather settee under the picture, and a stand of rolled drawings.)
	put("Settee", 33.4, F2 + 1.2, 27, 3, 1.4, 7.4, "#4a2a1c", "Fabric", SOLID())
	for _, s in { -1, 1 } do
		for _, e in { 32.2, 34.6 } do
			post(out, "SetteeFoot", e, F2, 27 + s * 3.3, 0.55, 0.4, "#3a2418", "Wood", NEAR())
		end
	end
	put("SetteeBack", 34.9, F2 + 2.8, 27, 0.8, 3.2, 7.4, "#4a2a1c", "Fabric", NEAR())
	for _, s in { -1, 1 } do
		put("SetteeArm", 33.5, F2 + 1.7, 27 + s * 3.8, 3, 2.4, 0.7, shade("#4a2a1c", 0.88), "Fabric", NEAR())
		put("SetteeCushion", 33.28, F2 + 2, 27 + s * 1.75, 2.6, 0.35, 3.3, shade("#4a2a1c", 1.25), "Fabric", FINE())
	end
	post(out, "PlanStand", 20.4, F2, 30.4, 2, 1.5, OAK, "Wood", NEAR())
	for i = 0, 4 do
		local an = i * math.pi * 2 / 5
		rod(out, "PlanRoll", { 20.4 + math.sin(an) * 0.35, F2 + 0.4, 30.4 + math.cos(an) * 0.35 }, { 20.4 + math.sin(an) * 0.6, F2 + 3.2 + i % 3 * 0.3, 30.4 + math.cos(an) * 0.6 }, 0.34, if i % 2 == 0 then "#f7f1e4" else "#9fc0dc", "SmoothPlastic", FINE())
	end
	chandelier(out, 24, C2 - 3, 18, C2, 2.2, { range = 26, brightness = 0.6, colour = WARM })

	-- ---- The back garden -------------------------------------------------------------------------
	-- A terrace, clipped hedges to duck behind, a fountain, and lanterns along the path.
	put("Terrace", 0, Y - 0.12, 38.6, 78, 0.5, 9, "#c9bfa8", "Limestone", SOLID())
	for _, u in { -34, -8, 12, 32 } do
		put("GardenHedge", u, Y + 2.6, 50, 10, 6, 3, "#3f6b35", "Grass", { lod = "both", solid = true })
		put("GardenHedgeTop", u, Y + 5.7, 50, 9.6, 0.5, 2.6, "#4f7f42", "Grass", NEAR())
	end
	put("GardenHedge", -21, Y + 2.6, 60, 12, 6, 3, "#3f6b35", "Grass", { lod = "both", solid = true })
	put("GardenHedgeTop", -21, Y + 5.7, 60, 11.6, 0.5, 2.6, "#4f7f42", "Grass", NEAR())
	post(out, "FountainPool", 12, Y - 0.2, 60, 1.6, 12, "#d9cfb8", "Marble", { lod = "both", solid = true })
	post(out, "FountainWater", 12, Y + 1.1, 60, 0.4, 10.8, "#6fb0c0", "Glass", NEAR({ t = 0.2 }))
	post(out, "FountainStem", 12, Y + 1, 60, 4, 1.4, "#d9cfb8", "Marble", NEAR())
	post(out, "FountainBowl", 12, Y + 4.6, 60, 0.7, 5, "#d9cfb8", "Marble", NEAR())
	post(out, "FountainTop", 12, Y + 5.2, 60, 1.6, 0.8, "#d9cfb8", "Marble", NEAR())
	box(out, "FountainBall", "Ball", 12, Y + 7.2, 60, 1.2, 1.2, 1.2, GILT, "Metal", NEAR())
	for _, u in { -44, 0, 44 } do
		post(out, "GardenLampPost", u, Y - 0.2, 37, 6, 0.4, IRON, "Metal", NEAR())
		box(out, "GardenLamp", "Ball", u, Y + 6.3, 37, 1.3, 1.3, 1.3, "#fff1cf", "Neon", NEAR({ lamp = "#ffdf9e", light = { range = 26, brightness = 0.7, colour = "#ffdca0" } }))
	end
	-- (Which way in, on the gate's pier.)
	put("TradeSign", -10, 5.2, -102.2, 3.6, 2, 0.3, "#efe6d4", "Metal", words({ text = "DELIVERIES AT THE BACK DOOR", tc = "#2a2f38", pad = 0.08 }))
end

-- The safe's middle on the study's end wall.
Manor.SAFE = { y = F2 + 5.2, v = 17 }
-- Where the case's places are here ({ u, y, v }, y the floor's: shared/PastClues.SPOTS adds them).
Manor.SPOTS = {
	safe = { 31.8, F2, 17 },
}

return Manor
