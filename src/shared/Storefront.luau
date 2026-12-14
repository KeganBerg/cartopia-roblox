--!strict
-- A city lot's street floor as a row of walk-in shops, shared by Meridian City (shared/Metro) and
-- Downtown Highvale (shared/Downtown). Each street side of a lot is cut into shop units about UNIT
-- wide and DEPTH deep; each gets a glass front with an open door, walls between it and the next,
-- a fascia with its business's sign and an awning. Behind the shops and at corners where two runs
-- meet, the floor is solid. Inside each shop is client/Interiors' (shared/Interiors), built only
-- right by its door.
--
-- Pieces are in the lot's own frame (u, v from its middle), in shared/FarmProps' shape; floor is
-- the y of the shops' floor in that frame and HEIGHT the storey's height above it.

local env = (getfenv(1) :: any)
local function shared(name: string): any
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local Interiors = shared("Interiors")

local Storefront = {}

local function hash(a: number, b: number): number
	local n = bit32.bxor(a * 73856093 % 4294967296, b * 19349663 % 4294967296)
	n = bit32.bxor(n, bit32.rshift(n, 13))
	n = (n * 1103515) % 4294967296
	n = bit32.bxor(n, bit32.rshift(n, 16))
	return n / 4294967296
end

type Piece = { [string]: any }
-- lobby: the tower over it is tall enough for a lobby (its first shop on its first street side).
export type Lot = { w: number, d: number, seed: number, faces: { { number } }, lobby: boolean? }
-- One shop: face { fu, fv } (its outward side), theta (its frame's turn: a along its front, b
-- inward), front { u, v } (its front's middle in the lot's frame), w (its width), seed, kind.
export type Unit = { face: { number }, theta: number, front: { number }, w: number, seed: number, kind: string }

Storefront.UNIT = 46 -- about this wide
Storefront.DEPTH = Interiors.DEPTH
Storefront.HEIGHT = 15.6 -- the street floor's storey, floor to the tower's first storey
Storefront.MIN = 22 -- narrower runs are left solid
local GLASS = "#9fc6dc"
local DOOR, TOP = 7, 11.5

local function onStreet(l: Lot, fu: number, fv: number): boolean
	for _, f in l.faces do
		if f[1] == fu and f[2] == fv then
			return true
		end
	end
	return false
end

-- The shop units along a lot's street sides.
function Storefront.units(l: Lot): { Unit }
	local out: { Unit } = {}
	local D = Storefront.DEPTH
	for fi, f in l.faces do
		local fu, fv = f[1], f[2]
		local theta = math.atan2(-fu, -fv)
		local au, av = math.cos(theta), -math.sin(theta) -- along
		local L = if fv ~= 0 then l.w else l.d
		local half = if fv ~= 0 then l.d / 2 else l.w / 2
		-- Where the run starts and ends: short of the corners shared with another street side.
		local function endOf(sign: number): number
			local eu, ev = math.floor(au * sign + 0.5), math.floor(av * sign + 0.5)
			return if onStreet(l, eu, ev) then D else 1
		end
		local from, to = -L / 2 + endOf(-1), L / 2 - endOf(1)
		local len = to - from
		if len < Storefront.MIN then
			continue
		end
		-- Shops of different widths along the run, as real streets have: narrow ones and wide ones,
		-- none under MIN.
		local rs = l.seed * 100 + fi * 13
		local n = math.max(1, math.floor(len / (28 + 26 * hash(rs, 1)) + 0.5))
		local widths: { number }
		repeat
			local weights, sum = {}, 0
			for k = 1, n do
				weights[k] = 0.55 + hash(rs, 10 + k)
				sum += weights[k]
			end
			widths = {}
			local narrow = false
			for k = 1, n do
				widths[k] = len * weights[k] / sum
				narrow = narrow or widths[k] < Storefront.MIN
			end
			if narrow then
				n -= 1
			end
		until not narrow or n <= 1
		if n <= 1 then
			widths = { len }
		end
		local mid = math.floor((#widths - 1) / 2)
		local at, last = from, ""
		for k = 0, #widths - 1 do
			local uw = widths[k + 1]
			local c = at + uw / 2
			at += uw
			local seed = l.seed * 100 + fi * 13 + k
			local kind = if l.lobby and fi == 1 and k == mid then "lobby" else Interiors.pick(seed)
			-- Never the same business twice side by side.
			local tries = 0
			while kind == last and kind ~= "lobby" and tries < 5 do
				tries += 1
				kind = Interiors.pick(seed + 977 * tries)
			end
			last = kind
			table.insert(out, {
				face = f,
				theta = theta,
				front = { fu * half + au * c, fv * half + av * c },
				w = uw,
				seed = seed,
				kind = kind,
			})
		end
	end
	return out
end

-- The street floor's pieces, added to out:
--   mid:  one solid block (drawn from far off)
--   near: the solid core behind the shops and corners, and each shop's front: glass either side
--         of an open door, pillars, the walls between shops, a fascia, sign, awning and mat
-- wall: the walls' colour; base: the far block's colour.
function Storefront.floor(out: { Piece }, l: Lot, floor: number, wall: string, base: string)
	local w, d = l.w, l.d
	local H = Storefront.HEIGHT
	local D = Storefront.DEPTH
	local mid = floor + H / 2
	table.insert(out, { n = "Base", s = "Block", u = 0, y = mid, v = 0, w = w, h = H, d = d, c = base, lod = "mid", solid = true })
	local u0 = -w / 2 + (if onStreet(l, -1, 0) then D else 0)
	local u1 = w / 2 - (if onStreet(l, 1, 0) then D else 0)
	local v0 = -d / 2 + (if onStreet(l, 0, -1) then D else 0)
	local v1 = d / 2 - (if onStreet(l, 0, 1) then D else 0)
	if u1 - u0 > 1 and v1 - v0 > 1 then
		table.insert(out, { n = "Core", s = "Block", u = (u0 + u1) / 2, y = mid, v = (v0 + v1) / 2, w = u1 - u0, h = H, d = v1 - v0, c = wall, lod = "near", solid = true })
	end
	-- Where two shop runs meet, a corner block dressed as a lit display window on both streets:
	-- glass over a warm-lit display, a pillar at the corner, the fascia carried round it.
	for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		if onStreet(l, c[1], 0) and onStreet(l, 0, c[2]) then
			local cu, cv = c[1] * (w / 2 - D / 2), c[2] * (d / 2 - D / 2)
			table.insert(out, { n = "Corner", s = "Block", u = cu - c[1] * 0.6, y = mid, v = cv - c[2] * 0.6, w = D - 1.2, h = H, d = D - 1.2, c = wall, lod = "near", solid = true })
			local pane = D - 3
			-- (The face on the u side, then the one on the v side.)
			for _, side in { { c[1], 0 }, { 0, c[2] } } do
				local alongU = side[2] ~= 0
				local fu = if alongU then cu - c[1] * 0.9 else c[1] * (w / 2 - 0.15)
				local fv = if alongU then c[2] * (d / 2 - 0.15) else cv - c[2] * 0.9
				local iu = if alongU then fu else fu - side[1] * 0.5
				local iv = if alongU then fv - side[2] * 0.5 else fv
				table.insert(out, { n = "Display", s = "Block", u = iu, y = floor + TOP / 2, v = iv, w = if alongU then pane else 0.3, h = TOP - 0.6, d = if alongU then 0.3 else pane, c = "#ffe2b0", m = "Neon", t = 0.35, lod = "near" })
				table.insert(out, { n = "Glass", s = "Block", u = fu, y = floor + TOP / 2, v = fv, w = if alongU then pane else 0.3, h = TOP, d = if alongU then 0.3 else pane, c = GLASS, m = "Glass", t = 0.55, lod = "near", solid = true })
				table.insert(out, { n = "Fascia", s = "Block", u = fu, y = floor + TOP + (H - TOP) / 2, v = fv, w = if alongU then D else 0.8, h = H - TOP, d = if alongU then 0.8 else D, c = wall, lod = "near", solid = true })
				table.insert(out, { n = "Sill", s = "Block", u = fu, y = floor + 0.4, v = fv, w = if alongU then pane else 0.9, h = 0.8, d = if alongU then 0.9 else pane, c = wall, lod = "near", solid = true })
			end
			table.insert(out, { n = "Pillar", s = "Block", u = c[1] * (w / 2 - 0.8), y = mid, v = c[2] * (d / 2 - 0.8), w = 1.6, h = H, d = 1.6, c = wall, lod = "near", solid = true })
		end
	end
	-- A run too short for shops is solid wall too (Storefront.units skips it).
	local made: { [string]: boolean } = {}
	local list = Storefront.units(l)
	for _, u in list do
		made[`{u.face[1]},{u.face[2]}`] = true
	end
	for _, f in l.faces do
		if not made[`{f[1]},{f[2]}`] then
			local alongU = f[2] ~= 0
			local du, dv = f[1] * (w / 2 - D / 2), f[2] * (d / 2 - D / 2)
			table.insert(out, { n = "Shut", s = "Block", u = du, y = mid, v = dv, w = if alongU then w else D, h = H, d = if alongU then D else d, c = wall, lod = "near", solid = true })
		end
	end
	for _, u in list do
		Storefront.front(out, u, floor)
	end
end

-- ---- Shopfronts -------------------------------------------------------------------------------
-- Every shop gets its own front, in one of these styles, so a street reads as many businesses
-- side by side rather than one smooth wall:
--   brick     brick piers with stone caps, a painted timber front: low panel, glazing bars, a
--             moulded fascia with a cornice, often a striped canvas awning
--   timber    a painted wooden shopfront: carved pilasters with capitals, panelled riser, deep
--             moulded fascia, a plain canvas awning
--   modern    flush stone or concrete frame, full-height glass on slim black bars, a steel canopy
--   market    an open-fronted grocer's look: roller-shutter box, a deep striped awning, crates of
--             produce on stands out front
--   diner     tiled riser, chrome bands, enamel panels, a round-cornered look
--   stone     stone columns either side, a heavy entablature, bronze frames (banks, hotels)
--   cafe      a dark painted front, a black awning with a valance, a table and chairs out front
--   boutique  pale plaster, tall slender glazing with gold trim, a scalloped awning
--   neon      dark tiles, tinted glass, neon strips round the fascia (games, records)
-- Which style: by the business (a bank looks like a bank), else by the shop's seed.
Storefront.STYLES = { "brick", "timber", "modern", "market", "diner", "stone", "cafe", "boutique", "neon" }
local LIKES: { [string]: { string } } = {
	deli = { "market", "brick" },
	ramen = { "cafe", "timber" },
	boutique = { "boutique", "timber" },
	gallery = { "modern", "boutique" },
	bagels = { "market", "brick", "timber" },
	sushi = { "modern", "cafe" },
	juice = { "market", "modern", "cafe" },
	vinyl = { "neon", "brick" },
	shoes = { "boutique", "modern" },
	optics = { "modern", "boutique" },
	bistro = { "cafe", "timber", "brick" },
	games = { "neon" },
	florist = { "market", "timber" },
	tea = { "cafe", "timber" },
	burgers = { "diner", "neon" },
	books = { "timber", "brick" },
	hotel = { "stone", "modern" },
	bank = { "stone" },
	pharmacy = { "modern" },
	gym = { "modern", "brick" },
	lobby = { "stone", "modern" },
}
function Storefront.style(kind: string, seed: number): string
	local likes = LIKES[kind]
	if likes and hash(seed, 31) < 0.8 then
		return likes[1 + math.floor(hash(seed, 32) * #likes)]
	end
	local any = { "brick", "timber", "modern", "cafe", "boutique", "brick" }
	return any[1 + math.floor(hash(seed, 33) * #any)]
end

local function pick(list: { string }, seed: number, k: number): string
	return list[1 + math.floor(hash(seed, k) * #list)]
end
local BRICKS = { "#8e4330", "#a8573c", "#7a3b2a", "#9a4a32", "#b06a4a", "#6e3426" }
local PAINT = { "#1f4d3a", "#7b1f1f", "#0d2a4a", "#2b2b2b", "#3e2a5a", "#5a3a22", "#1d5b5e", "#6b2d3e" }
local PASTEL = { "#e7c9c3", "#e9dcc0", "#cfe0d6", "#d9e3ec", "#f1e4ef", "#efe3c8", "#e0d4e8" }
local STONE = { "#e6dfd2", "#d9c7a5", "#cfc6b6", "#e8e2d4" }
local CONCRETE = { "#d8d6d0", "#bfc2c4", "#2d3033", "#e4e1da", "#9ea3a8" }
local CANVAS = { { "#2e7d32", "#f5f1e6" }, { "#c62828", "#fdf6e3" }, { "#1565c0", "#f5f5f5" }, { "#f9a825", "#fffdf5" }, { "#6a1b9a", "#ffffff" }, { "#00695c", "#f5f1e6" }, { "#d84315", "#fff8e1" }, { "#263238", "#eceff1" } }
local CREAM = "#e8e0d2"

-- One shop's front, in its own frame (a along the front, b in from the glass), added to out.
function Storefront.front(out: { Piece }, u: Unit, floor: number)
	local info = Interiors.KINDS[u.kind]
	local H = Storefront.HEIGHT
	local D = Storefront.DEPTH
	local th = u.theta
	local au, av = math.cos(th), -math.sin(th)
	local bu, bv = -u.face[1], -u.face[2]
	local W = u.w
	local seed = u.seed
	local style = Storefront.style(u.kind, seed)
	local function put(p: Piece, a: number, b: number)
		p.u, p.v = u.front[1] + au * a + bu * b, u.front[2] + av * a + bv * b
		p.ry = th + (p.ry or 0)
		p.lod = p.lod or "near"
		table.insert(out, p)
	end
	local function box(n: string, a: number, y0: number, b: number, w: number, h: number, d: number, c: string, m: string?, extra: Piece?)
		local p: Piece = { n = n, s = "Block", y = floor + y0 + h / 2, w = w, h = h, d = d, c = c, m = m }
		if extra then
			for k, x in extra do
				p[k] = x
			end
		end
		put(p, a, b)
		return p
	end

	-- The style's parts: wall (piers, partitions), frame (the timber or metal round the glass),
	-- riser (under the glass), pier width and how far they stand out, the fascia's look.
	local wall, wallM, frame, frameM = "#888888", "Concrete", "#37474f", "Metal"
	local riser, riserM = 2.4, "WoodPlanks"
	local pierW, pierOut, pierM = 1.6, 0.8, "Concrete"
	local bars = 7 -- glazing bar spacing (0: none)
	local transom = false
	if style == "brick" then
		wall, wallM = pick(BRICKS, seed, 1), "Brick"
		frame, frameM = pick(PAINT, seed, 2), "WoodPlanks"
		riser, pierW, pierOut, pierM, bars, transom = 2.4, 2.6, 1.4, "Brick", 7, true
	elseif style == "timber" then
		wall, wallM = pick(PASTEL, seed, 1), "Plaster"
		frame, frameM = pick(PAINT, seed, 2), "WoodPlanks"
		riser, pierW, pierOut, pierM, bars, transom = 2.8, 2, 1, "WoodPlanks", 5.5, true
	elseif style == "modern" then
		wall, wallM = pick(CONCRETE, seed, 1), (if hash(seed, 3) < 0.5 then "Limestone" else "Concrete")
		frame, frameM = "#1d2125", "Metal"
		riser, pierW, pierOut, pierM, bars = 0.6, 1.4, 0.5, wallM, 8
	elseif style == "market" then
		wall, wallM = pick(PASTEL, seed, 1), "Plaster"
		frame, frameM = "#5d4a3a", "WoodPlanks"
		riser, pierW, pierOut, pierM, bars = 1.6, 1.8, 0.9, "Plaster", 0
	elseif style == "diner" then
		wall, wallM = "#eef3f2", "SmoothPlastic"
		frame, frameM = "#cfd8dc", "Metal"
		riser, pierW, pierOut, pierM, bars = 3.2, 1.4, 0.6, "SmoothPlastic", 9
	elseif style == "stone" then
		wall, wallM = pick(STONE, seed, 1), "Limestone"
		frame, frameM = "#7a5a2a", "Metal"
		riser, pierW, pierOut, pierM, bars, transom = 1.4, 2.6, 2.2, "Limestone", 0, true
	elseif style == "cafe" then
		wall, wallM = pick({ "#111417", "#1f2a24", "#2a1f1a", "#1a2230" }, seed, 1), "WoodPlanks"
		frame, frameM = wall, "WoodPlanks"
		riser, pierW, pierOut, pierM, bars = 1.6, 1.6, 0.7, "WoodPlanks", 6
	elseif style == "boutique" then
		wall, wallM = pick(PASTEL, seed, 1), "Plaster"
		frame, frameM = "#c9a24a", "Metal"
		riser, pierW, pierOut, pierM, bars, transom = 1.2, 1.8, 0.8, "Plaster", 4.5, true
	elseif style == "neon" then
		wall, wallM = pick({ "#14121c", "#1a1426", "#101a22" }, seed, 1), "Slate"
		frame, frameM = "#2b2b33", "Metal"
		riser, pierW, pierOut, pierM, bars = 1, 1.6, 0.6, "Slate", 0
	end

	-- Partitions between this shop and the next (inside, behind the glass line).
	for _, sd in { -1, 1 } do
		box("Partition", sd * (W / 2 - 0.3), 0, D / 2, 0.6, H, D - 0.4, wall, wallM, { solid = true })
	end
	-- Piers at the ends, standing out from the glass by pierOut; stone gets round columns.
	for _, sd in { -1, 1 } do
		local a = sd * (W / 2 - pierW / 2)
		if style == "stone" then
			box("Pier", a, 0, 0.2, pierW, H, 1.6, wall, wallM, { solid = true })
			put({ n = "Column", s = "Cylinder", y = floor + (H - 2.6) / 2 + 0.8, w = H - 2.6 - 0.8, h = pierW - 0.4, d = pierW - 0.4, rz = math.pi / 2, c = wall, m = "Marble", solid = true }, a, -pierOut + (pierW - 0.4) / 2)
			box("Plinth", a, 0, -pierOut + (pierW - 0.4) / 2, pierW + 0.2, 0.8, pierW + 0.2, wall, "Limestone", { lod = "fine" })
		else
			box("Pier", a, 0, (0.2 - pierOut) / 2 + 0.1, pierW, H, pierOut + 0.2, wall, pierM, { solid = true })
			if style == "brick" or style == "timber" then
				-- A stone or carved cap where the fascia meets the pier, and a plinth.
				box("PierCap", a, TOP - 0.4, -pierOut / 2, pierW + 0.4, 1, pierOut + 0.6, if style == "brick" then CREAM else frame, if style == "brick" then "Limestone" else "WoodPlanks", { lod = "fine" })
				box("Plinth", a, 0, -pierOut / 2, pierW + 0.3, 0.9, pierOut + 0.5, if style == "brick" then CREAM else frame, if style == "brick" then "Limestone" else "WoodPlanks", { lod = "fine" })
			end
		end
	end
	local inner = W - 2 * pierW -- between the piers
	-- Under the glass, a riser; the glass either side of the door; the door's frame.
	local pane = (inner - DOOR) / 2
	if pane > 0.5 then
		for _, sd in { -1, 1 } do
			local a = sd * (DOOR / 2 + pane / 2)
			if riser > 0.7 then
				if style == "diner" then
					-- Tiles in two colours, a chrome rail on top.
					local tiles = math.max(2, math.floor(pane / 2.2))
					local tw = pane / tiles
					local ta, tb = pick({ "#c62828", "#1565c0", "#2e7d32", "#212121" }, seed, 4), "#f5f5f5"
					for t = 0, tiles - 1 do
						box("Tile", a - pane / 2 + (t + 0.5) * tw, 0, 0.05, tw, riser, 0.6, if t % 2 == 0 then ta else tb, "CeramicTiles", { lod = "fine" })
					end
					box("Riser", a, 0, 0.3, pane, riser, 0.5, "#eeeeee", "CeramicTiles", { solid = true })
					box("Chrome", a, riser, -0.1, pane, 0.3, 0.8, "#dfe6ea", "Metal", { lod = "fine" })
				else
					box("Riser", a, 0, 0, pane, riser, 0.8, frame, frameM, { solid = true })
					if style == "timber" or style == "brick" then
						-- A raised panel on the riser.
						box("Panel", a, 0.5, -0.45, pane - 1.2, riser - 1, 0.15, frame, frameM, { lod = "fine" })
					end
				end
			end
			local y0 = math.max(riser, 0.3)
			box("Glass", a, y0, 0, pane, TOP - y0, 0.3, if style == "neon" then "#4a4366" else GLASS, "Glass", { t = 0.55, solid = true })
			box("Sill", a, y0 - 0.2, -0.35, pane, 0.25, 0.7, frame, frameM, { lod = "fine" })
			-- Glazing bars.
			if bars > 0 then
				local nb = math.max(1, math.floor(pane / bars + 0.5))
				for k = 1, nb - 1 do
					box("Bar", a - pane / 2 + k * pane / nb, y0, -0.05, 0.3, TOP - y0, 0.45, frame, frameM, { lod = "fine" })
				end
			end
			if transom then
				box("Transom", a, TOP - 2.6, -0.05, pane, 0.35, 0.45, frame, frameM, { lod = "fine" })
			end
		end
	end
	for _, sd in { -1, 1 } do
		box("Frame", sd * DOOR / 2, 0, 0, 0.5, TOP, 0.5, frame, frameM, { lod = "fine" })
	end
	box("DoorHead", 0, TOP - 0.5, 0, DOOR + 0.5, 0.5, 0.5, frame, frameM, { lod = "fine" })

	-- Over the glass: the fascia, carrying the business's sign.
	local fasciaOut = 0.8
	local fasciaC, fasciaM = frame, frameM
	if style == "modern" or style == "stone" then
		fasciaC, fasciaM = wall, wallM
	elseif style == "diner" then
		fasciaC, fasciaM = "#f6f1e3", "SmoothPlastic"
	elseif style == "neon" then
		fasciaC, fasciaM = "#1b1b22", "Metal"
	end
	box("Fascia", 0, TOP, -fasciaOut / 2 + 0.4, inner, H - TOP, fasciaOut, fasciaC, fasciaM, { solid = true })
	if style == "brick" or style == "timber" or style == "boutique" then
		-- Mouldings: a cornice over the fascia, a bead under it.
		box("Cornice", 0, H - 0.9, -fasciaOut - 0.2, W + 0.6, 0.9, 1.4, if style == "brick" then CREAM else frame, if style == "brick" then "Limestone" else "WoodPlanks")
		box("Bead", 0, TOP, -fasciaOut - 0.05, inner, 0.35, 0.4, if style == "boutique" then "#c9a24a" else CREAM, if style == "boutique" then "Metal" else "Limestone", { lod = "fine" })
	elseif style == "stone" then
		box("Entablature", 0, TOP - 0.2, -2, W + 1, H - TOP + 0.2, 1.6, wall, "Limestone")
		box("Cornice", 0, H - 0.8, -2.6, W + 1.8, 0.8, 2.4, wall, "Limestone")
	elseif style == "diner" then
		box("Chrome", 0, TOP, -fasciaOut - 0.1, inner, 0.3, 0.3, "#dfe6ea", "Metal", { lod = "fine" })
		box("Chrome", 0, H - 0.3, -fasciaOut - 0.1, inner, 0.3, 0.3, "#dfe6ea", "Metal", { lod = "fine" })
	elseif style == "neon" then
		-- Neon tubes round the fascia (they glow by night and day).
		local tube = pick({ "#4ff0ff", "#ff4fd8", "#7dff6a", "#ffd34f" }, seed, 5)
		box("Neon", 0, TOP + 0.2, -fasciaOut - 0.1, inner - 0.6, 0.22, 0.22, tube, "Neon")
		box("Neon", 0, H - 0.5, -fasciaOut - 0.1, inner - 0.6, 0.22, 0.22, tube, "Neon")
	end
	put({ n = "ShopSign", s = "Block", y = floor + TOP + 2.2, w = math.min(inner - 3, 26), h = 2.8, d = 0.4, c = info.awning, text = info.label }, 0, -fasciaOut - 0.2)

	-- Awnings and canopies.
	local canvas = CANVAS[1 + math.floor(hash(seed, 6) * #CANVAS)]
	local function slope(n: string, w: number, deep: number, c1: string, c2: string?, drop: number)
		-- A sloped canvas: strips across (alternating when striped), a valance hanging at its edge,
		-- steel arms at the ends.
		local strips = if c2 then math.max(3, math.floor(w / 3.2)) else 1
		local sw = w / strips
		local tilt = 0.42
		for k = 0, strips - 1 do
			put({ n = n, s = "Block", y = floor + TOP - 0.3 - math.sin(tilt) * deep / 2, w = sw, h = 0.2, d = deep, rx = -tilt, c = if c2 and k % 2 == 1 then c2 else c1, m = "Fabric" }, -w / 2 + (k + 0.5) * sw, -fasciaOut - math.cos(tilt) * deep / 2)
		end
		put({ n = "Valance", s = "Block", y = floor + TOP - 0.3 - math.sin(tilt) * deep - drop / 2, w = w, h = drop, d = 0.15, c = c1, m = "Fabric" }, 0, -fasciaOut - math.cos(tilt) * deep)
		for _, sd in { -1, 1 } do
			put({ n = "AwningArm", s = "Block", lod = "fine", y = floor + TOP - 0.3 - math.sin(tilt) * deep / 2, w = 0.2, h = 0.2, d = deep, rx = -tilt, c = "#333333", m = "Metal" }, sd * w / 2, -fasciaOut - math.cos(tilt) * deep / 2)
		end
	end
	if style == "brick" then
		if hash(seed, 7) < 0.6 then
			slope("Awning", inner - 0.6, 5, canvas[1], canvas[2], 0.9)
		end
	elseif style == "timber" then
		slope("Awning", inner - 0.6, 4.6, canvas[1], nil, 0.8)
	elseif style == "market" then
		slope("Awning", W - 0.4, 6.4, canvas[1], canvas[2], 1.1)
		box("ShutterBox", 0, TOP - 0.2, -0.7, inner, 1.4, 1.4, "#9e9e9e", "Metal")
		-- Produce on stands either side of the door.
		for _, sd in { -1, 1 } do
			local a = sd * (DOOR / 2 + math.max(pane, 4) / 2)
			local sw2 = math.min(pane - 1, 8)
			if sw2 > 3 then
				box("Stand", a, 0, -1.6, sw2, 2.2, 2.4, "#6d4c41", "WoodPlanks", { solid = true, lod = "near" })
				local fruit = { "#d32f2f", "#fbc02d", "#689f38", "#ff7043", "#8e24aa", "#ffeb3b" }
				for k = 0, math.floor(sw2 / 2.6) - 1 do
					local fa = a - sw2 / 2 + 1.3 + k * 2.6
					box("Crate", fa, 2.2, -1.6, 2.3, 0.9, 2, "#a1774f", "WoodPlanks", { lod = "fine" })
					put({ n = "Produce", s = "Ball", y = floor + 3.25, w = 1.9, h = 0.9, d = 1.6, c = pick(fruit, seed + k, 8 + sd), m = "SmoothPlastic", lod = "fine" }, fa, -1.6)
				end
			end
		end
	elseif style == "modern" then
		box("Canopy", 0, TOP + 0.1, -2.2, inner, 0.35, 4, "#1d2125", "Metal")
	elseif style == "cafe" then
		slope("Awning", inner - 0.6, 5.4, "#1d1d1d", nil, 1)
		-- A table and two chairs out front, by the door.
		local sd = if hash(seed, 9) < 0.5 then -1 else 1
		local a = sd * (DOOR / 2 + 3.4)
		if pane > 5 then
			put({ n = "Table", s = "Cylinder", y = floor + 2.9, w = 0.15, h = 2.4, d = 2.4, rz = math.pi / 2, c = "#eceff1", m = "Metal", lod = "fine" }, a, -2.4)
			put({ n = "TableLeg", s = "Cylinder", y = floor + 1.45, w = 2.9, h = 0.2, d = 0.2, rz = math.pi / 2, c = "#263238", m = "Metal", lod = "fine" }, a, -2.4)
			for _, c2 in { -1, 1 } do
				box("Chair", a + c2 * 2, 0, -2.4, 1.1, 1.6, 1.1, "#263238", "Metal", { lod = "fine" })
				box("ChairBack", a + c2 * 2.5, 1.6, -2.4, 0.15, 1.4, 1.1, "#263238", "Metal", { lod = "fine" })
			end
		end
	elseif style == "boutique" then
		slope("Awning", math.min(inner - 0.6, 14), 3.6, pick({ "#f8bbd0", "#d1c4e9", "#b2dfdb", "#fff9c4" }, seed, 10), "#ffffff", 0.7)
	end
	box("Mat", 0, 0, 1.4, DOOR - 1, 0.1, 2.4, "#4e342e", "Fabric", { lod = "fine" })
end

-- A lot's shops in world space, for client/Interiors: the lot's middle (x, z), its frame's turn
-- yaw (u = its frame's x), the shops' floor y. Each: { x, y, z, yaw, w, kind, seed }.
function Storefront.world(l: Lot, x: number, z: number, yaw: number, y: number): { { [string]: any } }
	local out = {}
	local c, s = math.cos(yaw), math.sin(yaw)
	for _, u in Storefront.units(l) do
		local fu, fv = u.front[1], u.front[2]
		table.insert(out, { x = x + fu * c + fv * s, y = y, z = z - fu * s + fv * c, yaw = yaw + u.theta, w = u.w, kind = u.kind, seed = u.seed })
	end
	return out
end

return Storefront
