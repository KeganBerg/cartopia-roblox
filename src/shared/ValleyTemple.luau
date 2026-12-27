--!strict
-- The Temple of the Stone Serpent, outside (shared/LostValley): a stepped pyramid on a paved plaza,
-- its grand stair flanked by two stone serpents, the car it hides carved in its wall, and a great
-- serpent coiled on its roof. Pieces in shared/FarmProps' shape in the temple's own frame: v out of
-- its front (toward Pilar's Camp), u across, real heights. Plain arithmetic, for the tests and the
-- preview tools.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Valley = shared("LostValley")
local Kit = shared("IslandKit")

local Temple = {}

type Piece = { [string]: any }
type Out = { Piece }

local box, post, span, rod, hash = Kit.box, Kit.post, Kit.span, Kit.rod, Kit.hash
local HALF_PI = math.pi / 2
local SINK = 0.6

-- Old pale limestone gone green in the damp; jade and worn gold for what was painted.
local STONE = { "#b1a985", "#a69e7b", "#bbb391", "#989170" }
local DARK = "#716c54"
local JADE = { "#5fae87", "#4f9a76", "#74c29a" }
local GOLD = "#d2a742"
local MOSS = { "#5b8a3e", "#4c7a35", "#6a9a48" }
local VINE = "#4a7d31"
Temple.STONE, Temple.DARK, Temple.JADE, Temple.GOLD, Temple.MOSS = STONE, DARK, JADE, GOLD, MOSS

local Y = Valley.FLOOR_Y
Temple.PAVE = Y + 0.7 -- the plaza's top
-- Its tiers, from the ground: half their foot's width, and their height.
Temple.TIERS = { { 160, 38 }, { 130, 36 }, { 100, 34 }, { 72, 30 } }
local COURSES = 5 -- stone courses in each tier's leaning face, under its upright band
local LEAN = 2.6 -- how far each course steps in
local BAND = 9 -- the upright band's height
Temple.STAIR_W = 44
Temple.TOP = Temple.PAVE
for _, t in Temple.TIERS do
	Temple.TOP += t[2]
end
-- The grand stair: from its foot (v0, on the plaza) to its head (v1, the top terrace).
Temple.STAIR = { v0 = 194, v1 = 62, y0 = Temple.PAVE, y1 = Temple.TOP }

-- A box on side q of the pyramid (0 the front, then round): a along the face, o out from the middle.
local function face(out: Out, q: number, n: string, s: string, a: number, y: number, o: number, w: number, h: number, d: number, c: string, m: string?, extra: { [string]: any }?): Piece
	local t = q * HALF_PI
	local p = box(out, n, s, a * math.cos(t) + o * math.sin(t), y, -a * math.sin(t) + o * math.cos(t), w, h, d, c, m, extra)
	p.ry = (p.ry or 0) + t
	return p
end

-- ---- The pyramid ------------------------------------------------------------------------------------

local function tiers(out: Out)
	local y = Temple.PAVE
	for i, t in Temple.TIERS do
		local hw, high = t[1], t[2]
		local ch = (high - BAND) / COURSES
		for c = 0, COURSES - 1 do
			local w = (hw - c * LEAN) * 2
			-- (Each a hair lower than the next starts, so none shares a face with its neighbour.)
			box(out, "TempleCourse", "Block", 0, y + c * ch + ch / 2 - (if c == 0 then 1 else 0.05), 0, w, ch + (if c == 0 then 2 else 0.1), w, STONE[(i + c) % 4 + 1], "Cobblestone", { lod = "both", solid = true, shadow = true })
		end
		local by = y + high - BAND
		local bw = hw - COURSES * LEAN + 2.4
		box(out, "TempleBand", "Block", 0, by + BAND / 2, 0, bw * 2, BAND, bw * 2, STONE[(i + 2) % 4 + 1], "Limestone", { lod = "both", solid = true, shadow = true })
		for q = 0, 3 do
			-- The band's frame, and glyph stones set in it.
			for _, e in { 0.8, BAND - 0.8 } do
				face(out, q, "TempleMould", "Block", 0, by + e, bw + 0.35, bw * 2 + 1.4, 1.5, 0.8, STONE[i % 4 + 1], "Limestone", { lod = "near" })
			end
			local n = math.floor(bw * 2 / 15)
			for k = 0, n - 1 do
				local a = (k - (n - 1) / 2) * (bw * 2 / n)
				if q == 0 and math.abs(a) < Temple.STAIR_W / 2 + 9 then
					continue
				end
				local r = hash(i * 40 + q, k)
				if r < 0.12 then
					-- (Fallen out: a dark socket, moss in it.)
					face(out, q, "GlyphSocket", "Block", a, by + BAND / 2, bw + 0.1, 5, 4.6, 0.3, DARK, "Slate", { lod = "near" })
					face(out, q, "GlyphMoss", "Egg", a, by + 2.6, bw + 0.5, 4.4, 1.4, 1.6, MOSS[k % 3 + 1], "Grass", { lod = "near" })
				else
					face(out, q, "GlyphStone", "Block", a, by + BAND / 2, bw + 0.3, 6, 5.2, 0.9, STONE[k % 4 + 1], "Limestone", { lod = "near" })
					local jade = k % 3 == 1
					if jade then
						-- A serpent's eye.
						face(out, q, "GlyphEye", "Cylinder", a, by + BAND / 2, bw + 0.85, 0.5, 3.6, 3.6, JADE[1], "Marble", { lod = "near", ry = HALF_PI })
						face(out, q, "GlyphPupil", "Block", a, by + BAND / 2, bw + 1.15, 0.7, 2.6, 0.3, DARK, "Slate", { lod = "fine" })
					else
						-- A stepped fret.
						for f = 0, 2 do
							face(out, q, "GlyphFret", "Block", a - 1.5 + f * 1.5, by + BAND / 2 - 1.2 + f * 1.1, bw + 0.9, 1.4, 1.1, 0.4, DARK, "Slate", { lod = "fine" })
						end
					end
				end
			end
			-- Single stones standing proud of the courses, paler or darker, so the faces aren't flat.
			for k = 0, math.floor(hw / 9) do
				local c = math.floor(hash(i * 70 + q, k + 100) * COURSES)
				local o = hw - c * LEAN
				local a = (hash(i * 71 + q, k + 200) - 0.5) * 2 * (o - 6)
				if q == 0 and math.abs(a) < Temple.STAIR_W / 2 + 10 then
					continue
				end
				face(out, q, "ProudStone", "Block", a, y + c * ch + ch / 2, o + 0.1, 4 + 5 * hash(i, k + 300), ch * 0.8, 1.2, STONE[(k + c) % 4 + 1], "Cobblestone", { lod = "near" })
			end
			-- Moss along the terraces' edges, and vines spilling down from them.
			for k = 0, math.floor(hw / 13) do
				local a = (hash(i * 90 + q, k + 400) - 0.5) * 2 * (bw - 5)
				if q == 0 and math.abs(a) < Temple.STAIR_W / 2 + 10 then
					continue
				end
				local top = y + high
				face(out, q, "TempleMoss", "Egg", a, top + 0.1, bw - 0.8, 8 + 7 * hash(i, k + 500), 1.8, 4.5, MOSS[k % 3 + 1], "Grass", { lod = if k % 3 == 0 then "both" else "near" })
				local drop = 7 + 17 * hash(i * 91 + q, k + 600)
				for v = 0, 2 do
					local va = a + (v - 1) * 1.7
					local vd = drop * (0.6 + 0.4 * hash(k, v + 700))
					face(out, q, "TempleVine", "Block", va, top - vd / 2 + 0.6, bw + 1, 0.55, vd, 0.4, VINE, "Grass", { lod = "near" })
					for l = 1, math.floor(vd / 3.4) do
						face(out, q, "VineLeaf", "Egg", va + (if l % 2 == 0 then 0.8 else -0.8), top - l * 3.2 + hash(k, l) * 1.4, bw + 1.3, 2.3, 1.2, 0.35, MOSS[(l + v) % 3 + 1], "Grass", { lod = "fine", rz = (if l % 2 == 0 then -0.7 else 0.7) + hash(l, k) * 0.4 })
					end
				end
			end
		end
		y += high
	end
end

-- The grand stair up the front, its cheeks two stone serpents, their heads on the plaza.
local function stair(out: Out)
	local S = Temple.STAIR
	local rise, run = S.y1 - S.y0, S.v0 - S.v1
	local n = 46
	local W = Temple.STAIR_W
	for i = 1, n do
		local top = S.y0 + rise * i / n
		local v = S.v0 - run * (i - 0.5) / n
		-- (Deep enough to run into the pyramid behind it.)
		box(out, "TempleStep", "Block", 0, top - rise / n * 0.5 - 1.4, v - run / n * 0.75, W, rise / n + 2.8, run / n * 2.5, STONE[i % 4 + 1], "Cobblestone", { lod = "near" })
	end
	-- (What's walked on, and its shape from afar: one slope under the steps' edges.)
	local slope = box(out, "TempleSlope", "Wedge", 0, (S.y0 + S.y1) / 2, (S.v0 + S.v1) / 2, W, rise, run, STONE[2], "Cobblestone", { lod = "mid" })
	slope.ry = math.pi
	local walk = box(out, "TempleWalk", "Wedge", 0, (S.y0 + S.y1) / 2 + 0.9, (S.v0 + S.v1) / 2 + 0.9, W, rise, run, STONE[2], "Cobblestone", { lod = "near", solid = true, t = 1 })
	walk.ry = math.pi
	for _, sd in { -1, 1 } do
		local u = sd * (W / 2 + 4)
		-- The serpent's body, scale by scale down the slope.
		local segs = 22
		local function at(t: number, up: number): { number }
			return { u, S.y1 - rise * t + 2 + up * 0.62, S.v1 + run * t + up * 0.78 }
		end
		rod(out, "SerpentBody", at(-0.02, 0), at(1, 0), 9, JADE[2], "Marble", { lod = "both", solid = true, shadow = true })
		for i = 0, segs - 1 do
			-- (Overlapping belts of scales, each flaring a little over the next.)
			rod(out, "SerpentScale", at((i + 0.08) / segs, 0), at((i + 0.72) / segs, 0), if i % 2 == 0 then 10.4 else 9.8, JADE[i % 3 + 1], "Marble", { lod = "near" })
			rod(out, "SerpentBelt", at((i + 0.72) / segs, 0), at((i + 0.86) / segs, 0), 10.9, if i % 4 == 0 then GOLD else JADE[(i + 1) % 3 + 1], "Marble", { lod = "near" })
			span(out, "SerpentRidge", "Wedge", at((i + 0.05) / segs, 5.6), at((i + 0.7) / segs, 5.6), 1.5, 2.6, GOLD, "Slate", { lod = "near" })
		end
		Temple.head(out, u, S.y0, S.v0 + 6, 0, 1)
	end
end

-- A stone serpent's head resting its chin at (u, y, v), looking along +v turned `turn`, k times the
-- stair's size (about 13 wide, 24 long at 1). open: how far its jaw hangs (0 to 1).
function Temple.head(out: Out, u: number, y: number, v: number, turn: number, k: number, open: number?, lod: string?)
	local list: Out = {}
	local L = lod or "both"
	local jaw = (open or 0.35) * 7
	local function b(n: string, s: string, du: number, dy: number, dv: number, w: number, h: number, d: number, c: string, m: string, l: string, extra: { [string]: any }?): Piece
		local e: { [string]: any } = extra or {}
		e.lod = if l == "both" then L else l
		return box(list, n, s, du * k, dy * k, dv * k, w * k, h * k, d * k, c, m, e)
	end
	-- Lower jaw, tongue, upper jaw, brow and the crest behind it.
	b("SerpentJaw", "Block", 0, 1.6, 8, 10, 3.2, 17, JADE[2], "Marble", "both", { solid = true })
	b("SerpentJaw", "Cylinder", 0, 1.6, 16.5, 3.2, 10, 10, JADE[2], "Marble", "both", { rz = HALF_PI, solid = true })
	b("SerpentGum", "Block", 0, 3.4, 8.4, 7.6, 0.6, 16, "#8c3b3b", "Slate", "near")
	b("SerpentTongue", "Block", 0, 4, 14, 2.4, 0.5, 15, "#b5443f", "Slate", "near", { rx = -0.08 })
	for _, s in { -1, 1 } do
		b("SerpentTongue", "Block", s * 1.4, 4.4, 22.6, 1, 0.45, 5, "#b5443f", "Slate", "near", { ry = s * 0.45, rx = -0.1 })
	end
	local uy = 4 + jaw
	b("SerpentSkull", "Egg", 0, uy + 3.6, 1.5, 14.5, 12, 18, JADE[1], "Marble", "both", { solid = true })
	b("SerpentSnout", "Block", 0, uy + 2.6, 10, 10.4, 4.6, 14, JADE[1], "Marble", "both", { solid = true })
	b("SerpentSnout", "Cylinder", 0, uy + 2.4, 17, 4.2, 10.4, 10.4, JADE[1], "Marble", "both", { rz = HALF_PI, solid = true })
	b("SerpentLip", "Block", 0, uy + 0.5, 10.5, 11.2, 0.9, 15, GOLD, "Slate", "near")
	b("SerpentThroat", "Block", 0, 4 + jaw / 2, 0.5, 8, jaw + 2, 3, "#2a201d", "Slate", "near")
	for _, s in { -1, 1 } do
		b("SerpentBrow", "Block", s * 4.4, uy + 8.1, 5.6, 4.6, 1.7, 8.4, JADE[3], "Marble", "near", { rz = s * -0.3, rx = 0.12 })
		b("SerpentEye", "Ball", s * 5.4, uy + 5.9, 6.4, 3.6, 3.6, 3.6, "#ffcf4a", "Neon", "both", { t = 0.05 })
		b("SerpentPupil", "Block", s * 6.7, uy + 5.9, 7, 1.1, 3, 0.7, "#20180c", "SmoothPlastic", "near", { ry = s * 0.2 })
		b("SerpentNostril", "Egg", s * 2.4, uy + 4.8, 20, 1.6, 1.1, 1.8, DARK, "Slate", "near")
		-- Fangs and small teeth.
		b("SerpentFang", "Wedge", s * 3.9, uy - 2.2, 19, 1.2, 4.8, 1.8, "#efe6cc", "Marble", "near", { rx = math.pi })
		b("SerpentTooth", "Wedge", s * 3.9, 4.4, 18, 1, 2.2, 1.4, "#efe6cc", "Marble", "near")
		for t = 0, 3 do
			b("SerpentTooth", "Block", s * 4.6, uy - 0.5, 6 + t * 3, 0.7, 1.5, 1.2, "#e6dcc0", "Marble", "fine")
		end
		-- Feathers fanned out behind the jaw.
		for f = 0, 4 do
			b("SerpentPlume", "Block", s * (7.4 + f * 0.7), uy + 7 - f * 2.6, -4 - f * 0.4, 7.5, 1.7, 1.1, if f % 2 == 0 then GOLD else JADE[3], "Slate", if f % 2 == 0 then "both" else "near", { rz = s * (0.75 - f * 0.36), ry = s * 0.35 })
		end
	end
	for f = 0, 3 do
		b("SerpentCrest", "Block", 0, uy + 10.4 - f * 0.5, 3 - f * 3, 1.6, 4 - f * 0.4, 2.2, GOLD, "Slate", "near", { rx = -0.35 })
	end
	b("SerpentMoss", "Egg", -3, uy + 9, -3, 6, 1.4, 5, MOSS[1], "Grass", "near")
	local c, s = math.cos(turn), math.sin(turn)
	for _, p in list do
		local pu, pv = p.u, p.v
		p.u, p.v, p.y = u + pu * c + pv * s, v - pu * s + pv * c, y + p.y
		p.ry = (p.ry or 0) + turn
		table.insert(out, p)
	end
end

-- A head set in a wall: only what comes out of it (its feathers, crest, moss and throat would be
-- buried in the stone).
local BURIED = { SerpentPlume = true, SerpentCrest = true, SerpentMoss = true, SerpentThroat = true }
function Temple.mask(out: Out, u: number, y: number, v: number, turn: number, k: number, open: number?, lod: string?)
	local list: Out = {}
	Temple.head(list, u, y, v, turn, k, open, lod)
	for _, p in list do
		if not BURIED[p.n] then
			table.insert(out, p)
		end
	end
end

-- The house on the top terrace with its great sealed door, and the serpent coiled over it.
local function crown(out: Out)
	local y = Temple.TOP
	local HW, HH = 40, 28
	box(out, "HouseFoot", "Block", 0, y + 1.5, 0, HW * 2 + 8, 3, HW * 2 + 8, STONE[1], "Limestone", { lod = "both", solid = true })
	y += 3
	box(out, "House", "Block", 0, y + HH / 2, 0, HW * 2, HH, HW * 2, STONE[3], "Cobblestone", { lod = "both", solid = true, shadow = true })
	box(out, "HouseCornice", "Block", 0, y + HH + 1.5, 0, HW * 2 + 7, 3, HW * 2 + 7, STONE[2], "Limestone", { lod = "both", solid = true })
	box(out, "HouseRoof", "Block", 0, y + HH + 5, 0, HW * 2 + 1, 4, HW * 2 + 1, STONE[4], "Cobblestone", { lod = "both", solid = true })
	for q = 0, 3 do
		for _, a in { -34, -22, 22, 34 } do
			face(out, q, "HousePillar", "Block", a, y + HH / 2, HW + 1, 5, HH, 2.6, STONE[1], "Limestone", { lod = "near" })
			for g = 0, 2 do
				face(out, q, "PillarGlyph", "Block", a, y + 6 + g * 8, HW + 2.45, 3.2, 3.6, 0.5, if g == 1 then JADE[1] else DARK, if g == 1 then "Marble" else "Slate", { lod = "near" })
			end
		end
		face(out, q, "HouseFrieze", "Block", 0, y + HH - 3, HW + 1.7, HW * 2 + 2, 2, 1.6, JADE[2], "Marble", { lod = "near" })
		if q ~= 0 then
			-- (Blind doorways on the other three sides.)
			face(out, q, "HouseNiche", "Block", 0, y + 9.5, HW + 0.2, 17, 19, 0.6, DARK, "Slate", { lod = "both" })
			face(out, q, "HouseNicheEye", "Cylinder", 0, y + 11, HW + 0.8, 0.8, 8, 8, JADE[1], "Marble", { lod = "near", ry = HALF_PI })
		end
	end
	-- The great door: two slabs of jade in a gold frame, a serpent's eye across the middle.
	local d = HW + 0.7
	for _, s in { -1, 1 } do
		box(out, "DoorSlab", "Block", s * 5.55, y + 10, d, 10.9, 20, 1.6, JADE[2], "Marble", { lod = "both", solid = true })
		box(out, "DoorJamb", "Block", s * 13.2, y + 11.5, d + 0.9, 4.2, 23, 3.4, STONE[1], "Limestone", { lod = "both" })
		for g = 0, 3 do
			box(out, "DoorScale", "Block", s * 5.55, y + 2.8 + g * 4.9, d + 0.95, 8.6, 0.8, 0.5, GOLD, "Slate", { lod = "near", rz = s * 0.12 })
		end
	end
	box(out, "DoorLintel", "Block", 0, y + 22.8, d + 0.9, 32, 4.4, 3.8, STONE[1], "Limestone", { lod = "both" })
	box(out, "DoorEye", "Cylinder", 0, y + 11.6, d + 1.2, 1.2, 8.6, 8.6, GOLD, "Slate", { lod = "both", ry = HALF_PI })
	box(out, "DoorEye", "Cylinder", 0, y + 11.6, d + 1.6, 1.2, 6.6, 6.6, "#ffcf4a", "Neon", { lod = "both", ry = HALF_PI, t = 0.1 })
	box(out, "DoorPupil", "Egg", 0, y + 11.6, d + 2.3, 1.5, 5.6, 0.8, "#20180c", "SmoothPlastic", { lod = "near" })
	-- The serpent: three coils drawing in as they rise, then its neck and head, watching the camp.
	local base = y + HH + 7
	local prev: { number }? = nil
	local STEPS = 54
	for i = 0, STEPS do
		local t = i / STEPS
		local a = t * math.pi * 6.5 + math.pi
		local r = 31 - 22 * t
		local yy = base + 4.5 + 30 * t
		local cur = { math.sin(a) * r, yy, math.cos(a) * r }
		local dia = 11 - 3 * t
		if prev then
			rod(out, "RoofSerpent", prev, cur, dia, JADE[i % 3 + 1], "Marble", { lod = "both", shadow = i % 2 == 0 })
			-- (A ball in each bend, so the joints close.)
			box(out, "RoofSerpent", "Ball", cur[1], cur[2], cur[3], dia, dia, dia, JADE[(i + 1) % 3 + 1], "Marble", { lod = "near" })
			if i % 2 == 0 then
				box(out, "RoofRidge", "Block", cur[1], cur[2] + dia / 2, cur[3], 1.6, 2.2, 3, GOLD, "Slate", { lod = "near", ry = a + HALF_PI })
			end
		end
		prev = cur
	end
	local e = prev :: { number }
	local n1 = { e[1] * 0.4, e[2] + 10, e[3] * 0.4 + 1 }
	local n2 = { 0, e[2] + 18, 5 }
	rod(out, "RoofNeck", e, n1, 8.2, JADE[1], "Marble", { lod = "both" })
	box(out, "RoofNeck", "Ball", n1[1], n1[2], n1[3], 8.2, 8.2, 8.2, JADE[2], "Marble", { lod = "near" })
	rod(out, "RoofNeck", n1, n2, 8, JADE[3], "Marble", { lod = "both" })
	Temple.head(out, 0, n2[2] - 2, n2[3] + 1, 0, 1.15, 0.5)
end

-- The prize, carved in the second tier's front: a low car, a serpent coiled round it, sun over it.
local function carving(out: Out)
	local t1, t2 = Temple.TIERS[1], Temple.TIERS[2]
	local y = Temple.PAVE + t1[2]
	local u, o = 74, t2[1] + 0.8
	-- (A slab standing upright against the leaning courses, so it's read square on from the plaza.)
	box(out, "CarvingSlab", "Block", u, y + 13, o - 4, 58, 26, 11, STONE[3], "Limestone", { lod = "both", solid = true })
	local f = o + 1.5
	local function b(n: string, s: string, du: number, dy: number, w: number, h: number, d: number, c: string, m: string?, extra: { [string]: any }?)
		local e: { [string]: any } = extra or {}
		e.lod = e.lod or "near"
		box(out, n, s, u + du, y + dy, f + d / 2, w, h, d, c, m or "Marble", e)
	end
	for _, e in { { 0, 25, 58, 2 }, { 0, 1, 58, 2 }, { -28, 13, 2, 22 }, { 28, 13, 2, 22 } } do
		b("CarvingFrame", "Block", e[1], e[2], e[3], e[4], 1.4, GOLD, "Slate")
	end
	-- The car, side on: a long low wedge, cabin, wing, two wheels, the slit eye of its lamp.
	b("CarvedCar", "Block", 0, 8.4, 34, 3.6, 1.6, JADE[1], nil, { lod = "both" })
	b("CarvedNose", "Wedge", -15.5, 11.2, 1.55, 2, 9, JADE[1], nil, { ry = HALF_PI })
	out[#out].v = f + 0.77
	b("CarvedCabin", "Block", 2.5, 12, 11, 3.6, 1.5, JADE[2], nil, { lod = "both" })
	b("CarvedScreen", "Block", -5.5, 11.6, 9, 1.2, 1.45, JADE[2], nil, { rz = 0.42 })
	b("CarvedTail", "Block", 11, 11.8, 9.5, 1.2, 1.45, JADE[2], nil, { rz = -0.3 })
	b("CarvedWindow", "Block", 1.8, 12.2, 8, 2, 1.75, DARK, "Slate")
	b("CarvedWing", "Block", 16, 13.6, 6, 0.9, 1.9, GOLD, "Slate")
	b("CarvedStrut", "Block", 15, 12, 0.8, 3, 1.6, GOLD, "Slate")
	b("CarvedLamp", "Block", -15.4, 9.9, 3.4, 0.8, 1.9, "#ffcf4a", "Neon", { rz = 0.15 })
	for _, w in { -10.5, 11 } do
		b("CarvedWheel", "Cylinder", w, 6.6, 1.9, 7.2, 7.2, DARK, "Slate", { ry = HALF_PI, lod = "both" })
		out[#out].v = f + 0.95
		b("CarvedHub", "Cylinder", w, 6.6, 2.3, 3.8, 3.8, GOLD, "Slate", { ry = HALF_PI })
		out[#out].v = f + 1.15
	end
	for s = 0, 6 do
		b("CarvedScale", "Block", -10.5 + s * 3.5, 8.4 + (s % 2) * 0.9, 1.8, 0.5, 1.8, JADE[3], nil, { rz = 0.5, lod = "fine" })
	end
	-- The serpent arched over it from one side to the other, and the sun in its coil.
	local prev: { number }? = nil
	for i = 0, 14 do
		local a = math.pi * i / 14
		local cur = { u - math.cos(a) * 24, y + 6 + math.sin(a) * 15.5, f + 0.7 }
		if prev then
			rod(out, "CarvedSerpent", prev, cur, 2.5 - i * 0.06, JADE[i % 2 + 1], "Marble", { lod = if i % 2 == 0 then "both" else "near" })
		end
		prev = cur
	end
	b("CarvedSerpentHead", "Egg", -24, 4.8, 4.6, 3.6, 2.2, JADE[3])
	b("CarvedSerpentEye", "Ball", -24.8, 5.4, 0.9, 0.9, 0.9, "#ffcf4a", "Neon", { lod = "fine" })
	b("CarvedSun", "Cylinder", 0, 18.6, 1.2, 4.6, 4.6, GOLD, "Slate", { ry = HALF_PI })
	out[#out].v = f + 0.6
	for r = 0, 7 do
		local a = r * math.pi / 4
		b("CarvedRay", "Block", math.cos(a) * 3.5, 18.6 + math.sin(a) * 3.5, 1.6, 0.5, 1, GOLD, "Slate", { rz = a, lod = "fine" })
	end
	b("CarvingMoss", "Egg", 21, 25.8, 12, 1.8, 3, MOSS[2], "Grass")
end

-- ---- The plaza -------------------------------------------------------------------------------------

-- A stone post with a fire bowl.
local function brazier(out: Out, u: number, y: number, v: number)
	box(out, "BrazierFoot", "Block", u, y + 0.6, v, 5, 1.2, 5, STONE[4], "Limestone", { lod = "both", solid = true })
	box(out, "BrazierPost", "Block", u, y + 4.2, v, 3, 6.4, 3, STONE[1], "Cobblestone", { lod = "both", solid = true })
	box(out, "BrazierCap", "Block", u, y + 7.7, v, 4.4, 0.8, 4.4, STONE[3], "Limestone", { lod = "near" })
	box(out, "BrazierBowl", "Cylinder", u, y + 8.8, v, 1.6, 5.2, 5.2, "#7a5a2e", "Metal", { lod = "near", rz = HALF_PI })
	box(out, "BrazierEmbers", "Cylinder", u, y + 9.7, v, 0.4, 4.2, 4.2, "#ff9b3d", "Neon", { lod = "near", rz = HALF_PI, fire = true, light = { range = 26, brightness = 1.1, colour = "#ffb560" } })
end
Temple.brazier = brazier

local function plaza(out: Out)
	local P = Valley.TEMPLE.plaza
	box(out, "PlazaBed", "Block", 0, Temple.PAVE - 2.1, 0, P * 2, 4, P * 2, STONE[4], "Cobblestone", { lod = "both", solid = true })
	-- Its flagstones: big slabs, some sunk, some gone to grass.
	local N = 12
	local S = P * 2 / N
	for i = 0, N - 1 do
		for j = 0, N - 1 do
			local u, v = (i + 0.5) * S - P, (j + 0.5) * S - P
			if math.max(math.abs(u), math.abs(v)) < Temple.TIERS[1][1] - S / 2 then
				continue -- (under the pyramid)
			end
			local r = hash(i * 31 + 5, j * 17 + 3)
			if r < 0.07 then
				box(out, "PlazaGrass", "Egg", u, Temple.PAVE - 0.1, v, S * 0.8, 1.2, S * 0.7, MOSS[(i + j) % 3 + 1], "Grass", { lod = "near" })
				continue
			end
			box(out, "PlazaSlab", "Block", u, Temple.PAVE - 0.05 - r * 0.12, v, S - 1.1, 0.5, S - 1.1, STONE[(i * 3 + j * 5 + math.floor(r * 9)) % 4 + 1], "Cobblestone", { lod = "near", solid = false })
			if r > 0.55 then
				box(out, "PlazaMoss", "Egg", u + S * (r - 0.8), Temple.PAVE + 0.1, v + S / 2 - 0.5, 7 + 8 * r, 0.7, 2, MOSS[(i + j) % 3 + 1], "Grass", { lod = "fine" })
			end
		end
	end
	-- A low broken wall round it, open at the front.
	for q = 0, 3 do
		local a = -P + 6
		local k = 0
		while a < P - 6 do
			local len = 11 + 9 * hash(q * 13 + 1, k)
			local r = hash(q * 13 + 2, k)
			if r > 0.24 and not (q == 0 and math.abs(a + len / 2) < 46) then
				local h = 3.5 + 4 * r
				face(out, q, "PlazaWall", "Block", a + len / 2, Temple.PAVE + h / 2 - 0.5, P - 2, len - 0.6, h + 1, 3.4, STONE[k % 4 + 1], "Cobblestone", { lod = if k % 2 == 0 then "both" else "near", solid = true })
				if k % 2 == 0 then
					face(out, q, "WallMoss", "Egg", a + len / 2, Temple.PAVE + h, P - 2, len * 0.7, 1.2, 3.6, MOSS[k % 3 + 1], "Grass", { lod = "near" })
				end
			end
			a += len
			k += 1
		end
	end
	-- The avenue up from the river: serpent pillars in pairs, every other one with a fire bowl.
	for i = 0, 3 do
		for _, s in { -1, 1 } do
			local v = 212 + i * 22
			local g = if v < P then Temple.PAVE else Temple.groundAt(s * 38, v)
			if i % 2 == 0 then
				brazier(out, s * 38, g, v)
			else
				local broken = i == 1 and s == 1
				local h = if broken then 8 else 19
				box(out, "PillarFoot", "Block", s * 38, g + 0.8, v, 6.6, 2.6, 6.6, STONE[2], "Limestone", { lod = "both", solid = true })
				post(out, "PillarShaft", s * 38, g + 2, v, h, 4.4, STONE[1], "Cobblestone", { lod = "both", solid = true })
				for t = 0, math.floor(h / 2.2) do
					local a = t * 1.05
					box(out, "PillarSnake", "Egg", s * 38 + math.sin(a) * 2.3, g + 3 + t * 2.1, v + math.cos(a) * 2.3, 2.6, 1.7, 2.6, JADE[t % 3 + 1], "Marble", { lod = "near" })
				end
				if broken then
					box(out, "PillarDrum", "Cylinder", s * 38 + 7, g + 2, v + 6, 7, 4.2, 4.2, STONE[1], "Cobblestone", { lod = "near", solid = true, ry = 0.7 })
				else
					Temple.head(out, s * 38, g + h + 1.6, v - 2, 0, 0.42, 0.3)
				end
			end
		end
	end
	for v = P + 6, 288, 9.4 do
		for k = -2, 2 do
			local r = hash(math.floor(v), k + 50)
			local g = Temple.groundAt(k * 9.6, v)
			if r > 0.15 and math.abs(g - Valley.FLOOR_Y) < 3 then
				box(out, "AvenueSlab", "Block", k * 9.6, g - 0.05, v, 8.8, 1.2, 8.6, STONE[math.floor(r * 16) % 4 + 1], "Cobblestone", { lod = "near", solid = true, ry = (r - 0.5) * 0.08 })
			end
		end
	end
	-- Carved standing stones about the plaza, a few leaning.
	for i, c in { { -188, 188 }, { 188, 188 }, { -190, 40 }, { 190, 40 }, { -190, -110 }, { 190, -110 }, { -60, -192 }, { 60, -192 } } do
		local lean = (hash(i, 811) - 0.5) * 0.24
		box(out, "SteleFoot", "Block", c[1], Temple.PAVE + 0.6, c[2], 9, 1.6, 6.5, STONE[4], "Limestone", { lod = "near", solid = true })
		box(out, "Stele", "Block", c[1], Temple.PAVE + 8.5, c[2], 6.4, 15.5, 2.8, STONE[i % 4 + 1], "Cobblestone", { lod = "both", solid = true, rz = lean })
		for g = 0, 3 do
			local gy = 3.4 + g * 3.2
			box(out, "SteleGlyph", "Block", c[1] - math.sin(lean) * (gy - 8), Temple.PAVE + 0.5 + gy, c[2] + 1.55, 4.2, 2.1, 0.4, if g == 2 then JADE[1] else DARK, "Slate", { lod = "near", rz = lean })
		end
		box(out, "SteleMoss", "Egg", c[1] - math.sin(lean) * 7.5, Temple.PAVE + 16.2, c[2], 5.6, 1.2, 3.2, MOSS[i % 3 + 1], "Grass", { lod = "near" })
	end
end

-- The ground's height at (u, v) in the temple's frame.
function Temple.groundAt(u: number, v: number): number
	local x, z = Valley.fromTemple(u, v)
	return Valley.sample(x, z).h
end

function Temple.pyramid(): Out
	local out: Out = {}
	tiers(out)
	stair(out)
	crown(out)
	carving(out)
	return out
end
function Temple.plazaPieces(): Out
	local out: Out = {}
	plaza(out)
	return out
end

-- (Both seen from anywhere in the valley: far.)
function Temple.spots(): { { [string]: any } }
	local T = Valley.TEMPLE
	return {
		{ x = T.x, y = SINK, z = T.z, yaw = T.yaw, kind = "stonetemple", far = true, wide = true, valley = true, make = Temple.pyramid },
		{ x = T.x, y = SINK, z = T.z, yaw = T.yaw, kind = "templeplaza", far = true, wide = true, valley = true, make = Temple.plazaPieces },
	}
end

return Temple
