--!strict
-- Downtown Highvale's buildings and street furniture, on the blocks between shared/Landscape's
-- city streets (Landscape.CITY_LINES), in the farmland's -x/-z corner. Plain arithmetic, so the
-- tests and preview tools can use it; client/Farmland draws it by distance as it does the farms
-- (pieces in shared/FarmProps' shape, "near" / "mid" / "both").
--
-- Towers rise towards the world's corner, where the far land's skyline carries on past the edge,
-- and step down to low shops by the Farm Loop. The block by the avenues is Highvale Square: a park
-- with a fountain and the town's sign, the first thing seen driving in.
--
-- Each building is one spot: { x, y, z (its middle at street level), pieces (in its own frame, u = x,
-- v = z from its middle) }. Each block's street furniture (lamps, trees) is another spot.

local env = (getfenv(1) :: any)
local Storefront = if env.game
	then require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Storefront")) :: any
	else (require :: any)("./Storefront")
local StreetKit = if env.game
	then require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("StreetKit")) :: any
	else (require :: any)("./StreetKit")
local DistrictKit = if env.game
	then require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("DistrictKit")) :: any
	else (require :: any)("./DistrictKit")
local Seasonal = if env.game
	then require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Seasonal")) :: any
	else (require :: any)("./Seasonal")
local StreetClutter = if env.game
	then require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("StreetClutter")) :: any
	else (require :: any)("./StreetClutter")
local Vendors = if env.game
	then require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Vendors")) :: any
	else (require :: any)("./Vendors")
local Facades = if env.game
	then require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Facades")) :: any
	else (require :: any)("./Facades")
local Metro = if env.game
	then require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Metro")) :: any
	else (require :: any)("./Metro")
local Nature = if env.game
	then require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Nature")) :: any
	else (require :: any)("./Nature")
local KIT = Metro.kit

local Downtown = {}

type Piece = { [string]: any }
export type Spot = { x: number, y: number, z: number, pieces: { Piece }, tall: number }

local function hash(a: number, b: number): number
	local n = bit32.bxor(a * 73856093 % 4294967296, b * 19349663 % 4294967296)
	n = bit32.bxor(n, bit32.rshift(n, 13))
	n = (n * 1103515) % 4294967296
	n = bit32.bxor(n, bit32.rshift(n, 16))
	return n / 4294967296
end

local HALF_PI = math.pi / 2
-- The shops' floor, in a spot's frame (the street's top is FarmProps.SINK, 0.6, up it).
local FLOOR = 0.8
Downtown.FLOOR = FLOOR
-- Towers this tall get a lobby (lifts, desk, seats) in the middle unit of their first street side.
local LOBBY_FROM = 140
local SIDEWALK = 24 -- from a street's middle line to the edge of the lots
local DISTRICT = "old" -- its shops' lean (shared/Storefront.DISTRICTS)
local KERB = 14 -- from a street's middle line to its kerb (Landscape.ROAD_HALF)
-- Lots under this tall (and with no lobby) are main street shops, each with its own building over it
-- (shared/Metro's row buildings); the taller ones are one building.
local ROW_UNDER = 120
-- shared/Metro's buildings stand on a street floor this much higher in their frame than Highvale's.
local DOWN = 0.2
-- The sidewalks' top in a block's frame: a low step up from the street (its top is 0.6), just under the
-- shops' floor.
local WALK = 0.74
Downtown.WALK = WALK

-- Where the sidewalk's lamps, trees, bins and benches stand, from the street's middle: down the middle
-- of its brick strip (they stood on the seam between the bricks and the slabs: Kegan, 2027-01-02,
-- "Alignment pass").
local KERB_W, STRIP_W = 1.2, 7
local FURNITURE = KERB + KERB_W + STRIP_W / 2
Downtown.FURNITURE = FURNITURE
-- The zebras' and the plates' middle from the crossing's: the line people walk over on (client/CityLife),
-- clear of the light poles' feet and short of where the cars stop.
local ZEBRA = KERB + 5.5
local STOP = ZEBRA + 2.3 + 0.8 -- where the stop lines begin, from the crossing's middle

local function darker(hex: string, k: number): string
	local r, g, b = tonumber(string.sub(hex, 2, 3), 16) :: number, tonumber(string.sub(hex, 4, 5), 16) :: number, tonumber(string.sub(hex, 6, 7), 16) :: number
	return string.format("#%02x%02x%02x", math.floor(r * k), math.floor(g * k), math.floor(b * k))
end

-- A tower's masses, in shared/Metro's shape ({ y0 (over the street), height, width, depth, its middle }):
-- one or two tiers, the second narrower, then what stands out of its street fronts (Metro's relief: a
-- terrace over the shops with bays and a corner tower out to the sidewalk, or shallow bays hung out of
-- a wall that carries homes).
local function masses(l: any): { { any } }
	local base = Metro.BASE
	local tall = l.h - FLOOR - Storefront.HEIGHT
	local n = if l.h > 140 and hash(l.seed, 3) < 0.7 then 2 else 1
	local list: { { any } } = { { 0, base + (if n == 2 then tall * 0.62 else tall), l.w, l.d, 0, 0 } }
	if n == 2 then
		table.insert(list, { base + tall * 0.62, tall * 0.38, l.w * 0.72, l.d * 0.72, 0, 0 })
	end
	l.hang = 3.4 -- (bays out no further than this: the lanterns stand 7 from the walls)
	KIT.relief(l, list)
	return list
end

local ROOFS = { "#5c5f61", "#716d66", "#4d5154", "#7b7670" }

-- Sides of a building's masses that its others stand right against, as high or higher, all the way
-- across (a row's party walls, a bay's back in its tower): nobody ever sees them, so they get no windows (each side's are a picture by day and another lit
-- one after dark).
local SIDES = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
local function hide(out: { Piece })
	local list = {}
	for _, p in out do
		if p.win then
			table.insert(list, p)
		end
	end
	for _, p in list do
		local blind: { { number } } = table.clone(p.blind or {})
		for _, f in SIDES do
			local wide = if f[1] ~= 0 then p.d else p.w
			local covered = true
			for k = 0, 12 do
				local a = (k / 12 - 0.5) * (wide - 0.6)
				local u = p.u + f[1] * (p.w / 2 + 0.3) + (if f[1] ~= 0 then 0 else a)
				local v = p.v + f[2] * (p.d / 2 + 0.3) + (if f[1] ~= 0 then a else 0)
				local behind = false
				for _, o in list do
					if o ~= p and o.y + o.h / 2 >= p.y + p.h / 2 - 0.1 and math.abs(u - o.u) <= o.w / 2 and math.abs(v - o.v) <= o.d / 2 then
						behind = true
						break
					end
				end
				if not behind then
					covered = false
					break
				end
			end
			local there = false
			for _, b in blind do
				there = there or (b[1] == f[1] and b[2] == f[2])
			end
			if covered and not there then
				table.insert(blind, f)
			end
		end
		p.blind = if #blind > 0 then blind else nil
	end
end

-- One building, in its own frame (street level y = 0.6): its walk-in shops, then what's over them.
local function building(l: any, winter: boolean): { Piece }
	local out: { Piece } = {}
	-- (Metro's own: shops, terraces, row buildings with their cornices and side walls, plant on the roof.)
	local made = KIT.building(l, winter)
	local list: { { any } } = l.row or l.list
	-- The widest flat roof at the very top gets a whole roofscape in place of two or three boxes.
	local top: { any } = list[1]
	for _, m in list do
		if m[1] + m[2] > top[1] + top[2] then
			top = m
		end
	end
	local wide = l.list and math.min(top[3], top[4]) >= 65
	for _, p in made do
		if not (wide and string.sub(p.n, 1, 5) == "Plant") then
			p.y -= DOWN
			if p.n == "Core" or p.n == "Base" then
				-- (The street floor's walls into the alleys: brick or stone as above, not flat paint.)
				p.m = Facades.style(l.seed, l.hex).wall :: string
			end
			table.insert(out, p)
		end
	end
	local function add(n: string, m: { any }, y0: number, y1: number, over: number, c: string, mat: string, lod: string, extra: { [string]: any }?)
		local p: Piece = { n = n, s = "Block", u = m[5], y = 0.6 - DOWN + (y0 + y1) / 2, v = m[6], w = m[3] + over * 2, h = y1 - y0, d = m[4] + over * 2, c = c, m = mat, lod = lod }
		-- (Over an alley a roof's edge keeps to its own half: the next tower's comes as far.)
		if over > 0 then
			local keep = if n == "TowerCorniceLip" then 3.85 else 3.7
			for _, f in { { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 } } do
				local street = false
				for _, g in l.faces do
					street = street or (g[1] == f[1] and g[2] == f[2])
				end
				if not street then
					local u = f[1] ~= 0
					local past = if u then p.u * f[1] + p.w / 2 - (l.w / 2 + keep) else p.v * f[2] + p.d / 2 - (l.d / 2 + keep)
					if past > 0 then
						if u then
							p.u -= f[1] * past / 2
							p.w -= past
						else
							p.v -= f[2] * past / 2
							p.d -= past
						end
					end
				end
			end
		end
		for k, x in extra or {} do
			p[k] = x
		end
		table.insert(out, p)
	end
	if l.row then
		-- Felt roofs inside their coping (snow in winter), not the walls' own colour over the top.
		for _, p in made do
			if p.n == "Upper" and p.w > 6 and p.d > 6 then
				local top_ = p.y + p.h / 2
				table.insert(out, { n = "RowRoof", s = "Block", u = p.u, y = top_ + 0.16, v = p.v, w = p.w - 1.8, h = 0.92, d = p.d - 1.8, c = if winter then "#e8eef2" else ROOFS[1 + math.floor(hash(l.seed + math.floor(p.u), 77) * #ROOFS)], m = if winter then "Snow" else "Concrete", lod = "both" })
			end
		end
		-- The back of the block, behind the shops' own buildings.
		local m = list[1]
		if not m[7] then
			add("Tower", m, Metro.BASE, m[2], 0, l.hex, "SmoothPlastic", "both", { solid = true, win = true, shadow = true, seed = l.seed })
			add("RoofDeck", m, m[2], m[2] + 0.3, -0.05, if winter then "#e8eef2" else "#6a6d6e", if winter then "Snow" else "Concrete", "both")
		end
		hide(out)
		return out
	end
	local style = Facades.style(l.seed, l.hex)
	local stone = style.crown == "cornice"
	local trim = if stone then style.sill or darker(l.hex, 0.88) else darker(l.hex, 0.55)
	local cm = if stone then "Limestone" else "Metal"
	for _, m in list do
		local y0, y1 = math.max(m[1], Metro.BASE), m[1] + m[2]
		add("Tower", m, y0, y1, 0, l.hex, "SmoothPlastic", "both", { solid = true, win = true, shadow = true, seed = l.seed })
		-- Its roof's edge, as Velora's towers wear (client/Horizon): out past the real windows' skin, its
		-- foot in the band over the top floor's windows; stone mouldings or a slim metal parapet.
		local _, storey = Facades.fit(y1 - y0)
		local foot = y1 - (1 - style.t) * storey * 0.7
		local cap = y1 + Metro.CAP - 0.3
		local reach = Facades.PROUD + (if stone then 0.9 else 1)
		add("TowerCornice", m, foot, cap, reach, trim, cm, "both", { shadow = true })
		if stone then
			add("TowerCorniceLip", m, cap - 2, cap - 0.9, reach + 0.9, trim, cm, "near")
			add("TowerCorniceLip", m, foot + 0.4, foot + 0.9, reach + 0.35, darker(trim, 0.9), cm, "near")
		end
		add("RoofDeck", m, cap, cap + 0.3, reach - 1.2, if winter then "#e8eef2" else "#6a6d6e", if winter then "Snow" else "Concrete", "both")
	end
	if wide then
		local from = #out
		KIT.coreRoof(out, l, { top[1], top[2] + Metro.CAP - 0.3, top[3], top[4], top[5], top[6] }, winter)
		for k = from + 1, #out do
			out[k].y -= DOWN
		end
	end
	if l.h > 180 then
		-- A mast on a braced steel foot, its red light on top.
		local y = 0.6 - DOWN + top[1] + top[2] + Metro.CAP
		table.insert(out, { n = "MastFoot", s = "Block", u = top[5], y = y + 1, v = top[6], w = 4, h = 2, d = 4, c = "#4b5358", m = "Metal", lod = "near" })
		table.insert(out, { n = "Mast", s = "Cylinder", u = top[5], y = y + 20, v = top[6], w = 38, h = 1.2, d = 1.2, rz = HALF_PI, c = "#cfd8dc", m = "Metal", lod = "both" })
		for k = 1, 3 do
			table.insert(out, { n = "MastRing", s = "Cylinder", u = top[5], y = y + k * 9, v = top[6], w = 0.5, h = 2, d = 2, rz = HALF_PI, c = "#8d979d", m = "Metal", lod = "near" })
		end
		table.insert(out, { n = "Light", s = "Ball", u = top[5], y = y + 39.6, v = top[6], w = 1.8, h = 1.8, d = 1.8, c = "#ff3030", m = "Neon", lod = "both" })
	end
	hide(out)
	return out
end

-- A block's sidewalk, from its kerb in: a concrete kerb, a red brick strip the lamps and trees stand
-- in, stone slabs to the shop doors and old cobbles in the alleys behind, with drains in the kerb
-- (Velora's own paving, shared/Metro.PAVING). It was one flat grey sheet from the street to the walls.
local PAVING = Metro.PAVING.mixed
local function sidewalk(out: { Piece }, half: number, park: boolean, winter: boolean)
	local edge = half - KERB
	local low = 0.3 -- (its foot, a little into the ground)
	local function look(t: { string }): (string, string)
		return if winter then t[2] else t[1], t[3]
	end
	local function ring(n: string, r0: number, r1: number, top: number, t: { string })
		local c, m = look(t)
		local mid, w = (r0 + r1) / 2, r1 - r0
		for _, e in { -1, 1 } do
			table.insert(out, { n = n, s = "Block", u = 0, y = (low + top) / 2, v = e * mid, w = r1 * 2, h = top - low, d = w, c = c, m = m, lod = "both", solid = true })
			table.insert(out, { n = n, s = "Block", u = e * mid, y = (low + top) / 2, v = 0, w = w, h = top - low, d = r0 * 2, c = c, m = m, lod = "both", solid = true })
		end
	end
	local lot = half - SIDEWALK - (if park then 0 else 3) -- (the square's lawn starts there)
	ring("Kerb", edge - KERB_W, edge, WALK + 0.05, PAVING.kerb)
	ring("Bricks", edge - KERB_W - STRIP_W, edge - KERB_W, WALK, PAVING.strip)
	ring("Paving", lot, edge - KERB_W - STRIP_W, WALK, PAVING.paving)
	if not park then
		local c, m = look(PAVING.inner)
		table.insert(out, { n = "Cobbles", s = "Block", u = 0, y = (low + WALK) / 2, v = 0, w = lot * 2, h = WALK - low, d = lot * 2, c = c, m = m, lod = "both", solid = true })
	end
	for _, e in { -1, 1 } do
		for a = -66, 66, 44 do
			table.insert(out, { n = "Drain", s = "Block", u = a, y = 0.66, v = e * (edge + 0.03), w = 3, h = 0.16, d = 0.14, c = "#1d1f21", m = "Metal", lod = "fine" })
			table.insert(out, { n = "Drain", s = "Block", u = e * (edge + 0.03), y = 0.66, v = a, w = 0.14, h = 0.16, d = 3, c = "#1d1f21", m = "Metal", lod = "fine" })
		end
	end
end

-- A low clump of leaves with its flowers standing in it, its foot at (u, y, v): shared/Nature's own
-- meshes (the beds had balls on balls).
local function flowerClump(out: { Piece }, u: number, y: number, v: number, salt: number, bloom: string)
	local spin = hash(salt + 90, 31) * math.pi * 2
	local bush = ({ "shrubA", "shrubB", "shrubC" })[1 + math.floor(hash(salt + 90, 32) * 3)]
	table.insert(out, Nature.piece("BedLeaf", bush, "core", u, y, v, 2, 1.1, spin, "#38652a", "SmoothPlastic", "fine"))
	table.insert(out, Nature.piece("BedLeaf", bush, "leaf", u, y, v, 2, 1.1, spin, "#5d953d", "SmoothPlastic", "fine"))
	table.insert(out, Nature.piece("BedBloom", if salt % 2 == 0 then "flowerA" else "flowerB", "petal", u, y, v, 2, 1.45, spin, bloom, "SmoothPlastic", "fine"))
end

-- One bush of a hedge, its foot at (u, y, v): leafy, with snow on top in winter.
local function hedgeBush(out: { Piece }, u: number, y: number, v: number, salt: number, winter: boolean)
	local spin = hash(salt + 40, 33) * math.pi * 2
	local bush = ({ "shrubA", "shrubB", "shrubC" })[1 + math.floor(hash(salt + 40, 34) * 3)]
	local tall = 2.5 + 0.35 * hash(salt + 40, 35)
	table.insert(out, Nature.piece("BedHedge", bush, "core", u, y, v, 3.2, tall, spin, if winter then "#466340" else "#38652a", "SmoothPlastic", "near"))
	table.insert(out, Nature.piece("BedHedge", bush, "leaf", u, y, v, 3.2, tall, spin, if winter then "#5d7d52" else "#4f8431", "SmoothPlastic", "fine"))
	table.insert(out, Nature.piece("BedHedge", bush, "shade", u, y, v, 3.2, tall, spin, if winter then "#3f5c3c" else "#3a6a2c", "SmoothPlastic", "fine"))
	if winter then
		table.insert(out, Nature.piece("BedSnow", bush, "cap", u, y, v, 3.2, tall, spin, Nature.SNOW, "Snow", "fine"))
	end
end

-- The town's sign on Highvale Square: a navy board in a gilt frame between two brick piers with
-- stone caps and lanterns, on a stone plinth, a planted bed along its front and lamps on it at night.
-- (sc, sc): its middle in the square's frame; turn: its front faces the avenues' corner.
local function townSign(out: { Piece }, sc: number, turn: number, winter: boolean)
	local function add(n: string, s: string, a: number, y: number, q: number, w: number, h: number, d: number, c: string, m: string, lod: string, extra: { [string]: any }?)
		-- (a along the sign, q out in front of it: the front is the sign's own -Z.)
		local p: Piece = { n = n, s = s, u = sc + a * math.cos(turn) - q * math.sin(turn), y = y, v = sc - a * math.sin(turn) - q * math.cos(turn), w = w, h = h, d = d, ry = turn, c = c, m = m, lod = lod }
		for k, x in extra or {} do
			p[k] = x
		end
		table.insert(out, p)
	end
	local stone, gilt, brick = "#cfc6b6", "#d4a53a", "#93503d"
	local snow = "#eef2f5"
	add("SignPlinth", "Block", 0, 1.5, 0, 45.8, 2, 5, stone, "Limestone", "both", { solid = true })
	add("SignPlinthCap", "Block", 0, 2.65, 0, 46.4, 0.5, 5.6, if winter then snow else "#e0d9cb", "Limestone", "near")
	-- (2 thick: the scratched plate of shared/QuestProps sits on its back.)
	add("Sign", "Block", 0, 8.6, 0, 36.4, 10.4, 2, "#1e3a5f", "SmoothPlastic", "both", { solid = true, text = "HIGHVALE", ts = "#0b1a2e" })
	-- The gilt frame, a thin second line inside it on the face.
	for _, e in { -1, 1 } do
		add("SignFrame", "Block", 0, 8.6 + e * 5.4, 0, 37.8, 0.6, 2.6, gilt, "Metal", "near")
		add("SignFrame", "Block", e * 18.55, 8.6, 0, 0.7, 10.3, 2.6, gilt, "Metal", "near")
		add("SignLine", "Block", 0, 8.6 + e * 4.55, 1.04, 35, 0.16, 0.12, gilt, "Metal", "fine")
		add("SignLine", "Block", e * 17.42, 8.6, 1.04, 0.16, 9, 0.12, gilt, "Metal", "fine")
	end
	add("SignCap", "Block", 0, 14.65, 0, 37.9, 0.5, 3.2, if winter then snow else "#16283f", if winter then "Snow" else "Metal", "near")
	for _, e in { -1, 1 } do
		add("SignPier", "Block", e * 20.8, 8.9, 0, 3.8, 12, 3.8, brick, "Brick", "both", { solid = true })
		add("SignPierFoot", "Block", e * 20.8, 3.35, 0, 4.3, 0.9, 4.3, stone, "Limestone", "near")
		add("SignPierBand", "Block", e * 20.8, 13.2, 0, 4.1, 0.4, 4.1, stone, "Limestone", "fine")
		add("SignPierCap", "Block", e * 20.8, 15.2, 0, 4.7, 0.7, 4.7, stone, "Limestone", "near")
		add("SignPierCap", "Block", e * 20.8, 15.8, 0, 3.3, 0.5, 3.3, if winter then snow else stone, "Limestone", "near")
		-- Its lantern: a foot, four glass sides under a cap with a finial.
		add("SignLanternFoot", "Block", e * 20.8, 16.3, 0, 1.6, 0.5, 1.6, "#1c1f22", "Metal", "fine")
		add("SignLantern", "Block", e * 20.8, 17.55, 0, 1.5, 2, 1.5, "#fff1cf", "Glass", "near", { lamp = "#ffd08a" })
		for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
			add("SignLanternBar", "Block", e * 20.8 + c[1] * 0.78, 17.55, c[2] * 0.78, 0.18, 2.1, 0.18, "#1c1f22", "Metal", "fine")
		end
		add("SignLanternCap", "Block", e * 20.8, 18.7, 0, 2.2, 0.3, 2.2, "#1c1f22", "Metal", "near")
		add("SignLanternCap", "Block", e * 20.8, 19, 0, 1.3, 0.4, 1.3, "#1c1f22", "Metal", "fine")
		add("SignFinial", "Ball", e * 20.8, 19.45, 0, 0.6, 0.6, 0.6, gilt, "Metal", "fine")
	end
	-- The bed along its front: a brick edge, earth, a low hedge and a row of flowers.
	add("BedEdge", "Block", 0, 1.3, 7.2, 34, 1.4, 0.7, brick, "Brick", "near")
	for _, e in { -1, 1 } do
		add("BedEdge", "Block", e * 16.65, 1.3, 4.7, 0.7, 1.4, 4.2, brick, "Brick", "near")
	end
	add("BedEarth", "Block", 0, 1.15, 4.7, 32.6, 1.1, 4.4, if winter then "#e8eef2" else "#4b3a2c", if winter then "Snow" else "Ground", "near")
	local function at(a: number, q: number): (number, number)
		return sc + a * math.cos(turn) - q * math.sin(turn), sc - a * math.sin(turn) - q * math.cos(turn)
	end
	for k = -6, 6 do
		local u, v = at(k * 2.5, 3.9)
		hedgeBush(out, u, 1.45, v, k, winter)
	end
	-- Its back, seen from the square: the gilt line again, the square's name filling the board over the old brass plate
	-- (shared/QuestProps), and a low planted bed along the foot.
	for _, e in { -1, 1 } do
		add("SignLine", "Block", 0, 8.6 + e * 4.55, -1.04, 35, 0.16, 0.12, gilt, "Metal", "fine")
		add("SignLine", "Block", e * 17.42, 8.6, -1.04, 0.16, 9, 0.12, gilt, "Metal", "fine")
	end
	add("SignBack", "Block", 0, 9.85, -1.06, 33.8, 6, 0.12, "#1e3a5f", "SmoothPlastic", "near", { ry = turn + math.pi, text = "HIGHVALE SQUARE", tc = "#f3e6c8", ts = "#0b1a2e", pad = 0.04 })
	add("BedEdge", "Block", 0, 1.1, -5.4, 34, 1, 0.5, brick, "Brick", "near")
	for _, e in { -1, 1 } do
		add("BedEdge", "Block", e * 16.75, 1.1, -3.85, 0.5, 1, 2.6, brick, "Brick", "near")
	end
	add("BedEarth", "Block", 0, 1, -3.85, 33, 0.9, 2.6, if winter then "#e8eef2" else "#4b3a2c", if winter then "Snow" else "Ground", "near")
	for k = -7, 7 do
		local u, v = at(k * 2.15, -3.9)
		if winter then
			if k % 2 == 0 then
				hedgeBush(out, u, 1.3, v, k + 20, true)
			end
		else
			flowerClump(out, u, 1.35, v, k + 30, ({ "#e0455e", "#f2b632", "#f4f1ea" })[1 + k % 3])
		end
	end
	if not winter then
		-- (Clumps of leaves and flowers, shared/Nature's.)
		local blooms = { "#e0455e", "#f2b632", "#f4f1ea" }
		for k = -7, 7 do
			local a, q = k * 2.15, if k % 2 == 0 then 5.3 else 6
			flowerClump(out, sc + a * math.cos(turn) - q * math.sin(turn), 1.6, sc - a * math.sin(turn) - q * math.cos(turn), k, blooms[1 + k % 3])
		end
	end
	-- Spotlights in both beds, tipped up at the letters: a stake, a drum with a brass rim, its glass.
	for _, side in { { 1, 5.1, 1.7 }, { -1, 4.75, 1.45 } } do
		for _, a in { -11, 0, 11 } do
			local head, tilt = turn - side[1] * HALF_PI, 0.85
			-- (k along the beam from the drum's middle.)
			local function part(n: string, k: number, w: number, dia: number, c: string, m: string, extra: { [string]: any }?)
				local x: { [string]: any } = { ry = head, rz = tilt }
				for key, value in extra or {} do
					x[key] = value
				end
				add(n, "Cylinder", a, side[3] + 0.95 + k * math.sin(tilt), side[1] * (side[2] - k * math.cos(tilt)), w, dia, dia, c, m, "fine", x)
			end
			add("SignSpotStake", "Cylinder", a, side[3] + 0.35, side[1] * side[2], 1.1, 0.22, 0.22, "#25282c", "Metal", "fine", { rz = HALF_PI })
			part("SignSpot", 0, 1.1, 0.95, "#25282c", "Metal")
			part("SignSpotRim", 0.56, 0.16, 1.1, gilt, "Metal")
			part("SignSpotGlass", 0.62, 0.1, 0.9, "#fff1cf", "Glass", { lamp = "#ffe2b0", light = { range = 20, brightness = 1.2, colour = "#ffe2b0" } })
		end
	end
end

-- The square's other three corners: a brick-edged bed along each side, a clipped hedge behind rows of
-- flowers in the season's colours.
local BLOOMS = {
	spring = { "#e85d8f", "#f6d04a", "#f4f1ea" },
	summer = { "#e0455e", "#f2b632", "#8b5fc7" },
	fall = { "#d9762b", "#b5432f", "#e3b341" },
}
local function cornerBeds(out: { Piece }, inner: number, winter: boolean, season: string?)
	local LONG, DEEP = 20, 3.8
	local blooms = BLOOMS[season or "summer"] or BLOOMS.summer
	for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 } } do
		for _, alongU in { true, false } do
			-- (a: along the side from the corner inward, q: in from the lawn's edge.)
			local function add(n: string, s: string, a: number, y: number, q: number, w: number, h: number, d: number, col: string, m: string, lod: string)
				local i, j = inner - 2 - a, inner - 2 - q
				table.insert(out, { n = n, s = s, u = c[1] * (if alongU then i else j), y = y, v = c[2] * (if alongU then j else i), w = if alongU then w else d, h = h, d = if alongU then d else w, c = col, m = m, lod = lod })
			end
			-- (The second arm starts where the first one's depth ends.)
			local from = if alongU then 0 else DEEP
			local mid, long = (from + LONG) / 2, LONG - from
			local brick = "#93503d"
			add("BedEdge", "Block", mid, 1.1, DEEP - 0.25, long, 1, 0.5, brick, "Brick", "near")
			add("BedEdge", "Block", LONG - 0.25, 1.1, (DEEP - 0.5) / 2, 0.5, 1, DEEP - 0.5, brick, "Brick", "near")
			-- (And along the sidewalk, one arm's bricks running past the other's to close the corner.)
			local first = if alongU then 0 else -0.5
			add("BedEdge", "Block", (first + LONG) / 2, 1.1, -0.25, LONG - first, 1, 0.5, brick, "Brick", "near")
			add("BedEarth", "Block", mid - 0.25, 1, (DEEP - 0.5) / 2, long - 0.5, 0.9, DEEP - 0.5, if winter then "#e8eef2" else "#4b3a2c", if winter then "Snow" else "Ground", "near")
			for a = from + 1.4, LONG - 1.6, 2.7 do
				local i, j = inner - 2 - a, inner - 2 - 1.15
				hedgeBush(out, c[1] * (if alongU then i else j), 1.3, c[2] * (if alongU then j else i), math.floor(a * 3) + c[1] * 7 + c[2] * 11 + (if alongU then 50 else 0), winter)
			end
			if not winter then
				local n = 0
				for a = from + 1.5, LONG - 1.5, 2.15 do
					n += 1
					local i, j = inner - 2 - a, inner - 2 - (2.35 + 0.35 * (n % 2))
					flowerClump(out, c[1] * (if alongU then i else j), 1.35, c[2] * (if alongU then j else i), n + c[1] * 20 + c[2] * 50, blooms[1 + n % 3])
				end
			end
		end
	end
end

-- A picnic on the lawn, its middle at (u, v): a gingham blanket and what somebody's brought. kind 1: a
-- wicker basket, plates of sandwiches and melon, a jug. 2: cushions, books and a flask. 3: a basket,
-- a football and a cake.
local CLOTHS = { { "#c8323a", "#e58a8e" }, { "#2f5f9e", "#8fb0d6" }, { "#d99a24", "#edc98a" } }
local GRASS = 0.8 -- the lawn's top
local function picnic(out: { Piece }, u: number, v: number, turn: number, kind: number)
	local cos, sin = math.cos(turn), math.sin(turn)
	local function add(n: string, s: string, a: number, y: number, b: number, w: number, h: number, d: number, c: string, m: string, extra: { [string]: any }?)
		local p: Piece = { n = n, s = s, u = u + a * cos + b * sin, y = GRASS + y, v = v - a * sin + b * cos, w = w, h = h, d = d, ry = turn, c = c, m = m, lod = "fine" }
		for k, x in extra or {} do
			p[k] = if k == "ry" then turn + x else x
		end
		table.insert(out, p)
	end
	local deep, pale = CLOTHS[kind][1], CLOTHS[kind][2]
	-- The cloth: white, bands one way and the other, darkest where they cross, a hem round it.
	add("PicnicCloth", "Block", 0, 0.05, 0, 8, 0.1, 8, "#f4f4f2", "Fabric", { lod = "near" })
	for i = -1.5, 1.5 do
		add("PicnicBand", "Block", i * 2, 0.07, 0, 1, 0.1, 8, pale, "Fabric")
		add("PicnicBand", "Block", 0, 0.085, i * 2, 8, 0.1, 1, pale, "Fabric")
		for j = -1.5, 1.5 do
			add("PicnicCheck", "Block", i * 2, 0.1, j * 2, 1, 0.1, 1, deep, "Fabric")
		end
	end
	for _, e in { -1, 1 } do
		add("PicnicHem", "Block", 0, 0.08, e * 4.08, 8.32, 0.13, 0.16, deep, "Fabric")
		add("PicnicHem", "Block", e * 4.08, 0.08, 0, 0.16, 0.13, 8, deep, "Fabric")
	end
	local top = 0.15
	local function disc(n: string, a: number, y: number, b: number, h: number, dia: number, c: string, m: string)
		add(n, "Cylinder", a, top + y + h / 2, b, h, dia, dia, c, m, { rz = HALF_PI })
	end
	local function basket(a: number, b: number)
		local wicker, dark = "#b98345", "#8a5a2b"
		add("Basket", "Block", a, top + 0.6, b, 2.4, 1.2, 1.5, wicker, "WoodPlanks")
		for k = 0, 2 do
			add("BasketWeave", "Block", a, top + 0.2 + k * 0.4, b, 2.48, 0.1, 1.58, dark, "Wood")
		end
		for _, e in { -1, 1 } do
			-- (Two flaps, one ajar over a folded cloth.)
			add("BasketLid", "Block", a + e * (if e > 0 then 0.68 else 0.62), top + (if e > 0 then 1.5 else 1.27), b, 1.24, 0.12, 1.64, dark, "WoodPlanks", { rz = if e > 0 then 0.4 else 0 })
			add("BasketHandle", "Block", a, top + 1.55, b + e * 0.66, 0.2, 0.9, 0.12, dark, "Wood")
		end
		add("BasketCloth", "Block", a + 0.5, top + 1.24, b, 1, 0.14, 1.2, "#f4f4f2", "Fabric")
		add("BasketHandle", "Block", a, top + 2.02, b, 0.2, 0.14, 1.44, dark, "Wood")
	end
	local function plate(a: number, b: number)
		disc("Plate", a, 0, b, 0.08, 1.3, "#f4f4f2", "SmoothPlastic")
		disc("PlateRim", a, 0, b, 0.11, 0.95, "#dfe5ea", "SmoothPlastic")
	end
	local function sandwich(a: number, b: number, ry: number)
		for _, l in { { 0.18, "#d9a866" }, { 0.3, "#6fae3f" }, { 0.38, "#d8432f" }, { 0.5, "#d9a866" } } do
			add("Sandwich", "Wedge", a, top + l[1], b, if l[2] == "#d9a866" then 0.16 else 0.1, 0.62, 0.62, l[2], "SmoothPlastic", { ry = ry, rz = HALF_PI })
		end
	end
	local function cushion(a: number, b: number, ry: number, c: string)
		-- (Plump in the middle, piped round its seam.)
		for _, l in { { 2.1, 0.1, "#f4f4f2" }, { 2, 0.34, c }, { 1.78, 0.46, c }, { 1.45, 0.55, c } } do
			add("Cushion", "Cylinder", a, top + 0.28, b, l[2], l[1], l[1], l[3], "Fabric", { ry = ry, rz = HALF_PI })
		end
		add("CushionButton", "Ball", a, top + 0.56, b, 0.22, 0.14, 0.22, "#f4f4f2", "SmoothPlastic")
	end
	local function flask(a: number, b: number, c: string)
		disc("Flask", a, 0, b, 1.1, 0.5, c, "SmoothPlastic")
		disc("FlaskBand", a, 0.95, b, 0.12, 0.54, "#c9ced3", "Metal")
		disc("FlaskCup", a, 1.1, b, 0.35, 0.42, "#c9ced3", "Metal")
	end
	if kind == 1 then
		basket(-2, -2.1)
		plate(1.4, -1)
		sandwich(1.2, -1, 0.4)
		sandwich(1.65, -0.9, 2.2)
		plate(0.2, 1.8)
		for k, ry in { 0.3, 1.5 } do
			-- (Slices of melon: a wedge of red flesh, a pale line, the rind.)
			local b, r = 1.55 + k * 0.17, ry
			local function slab(off: number, w: number, c: string, shape: string, long: number)
				add("Melon", shape, 0.2 + off * math.cos(r), top + 0.14 + k * 0.1, b - off * math.sin(r), 0.14, w, long, c, "SmoothPlastic", { ry = r, rz = HALF_PI })
			end
			slab(0, 0.6, "#e23e4b", "Wedge", 0.8)
			slab(0.33, 0.07, "#eaf3d8", "Block", 0.84)
			slab(0.41, 0.1, "#3c8a3a", "Block", 0.88)
		end
		disc("Jug", 2.8, 0, 1.6, 1.1, 0.8, "#f3c93f", "Glass")
		disc("JugRim", 2.8, 1.1, 1.6, 0.1, 0.86, "#f4f4f2", "SmoothPlastic")
		for _, q in { { 2.9, 0.4 }, { 1.9, 2.5 } } do
			disc("Cup", q[1], 0, q[2], 0.5, 0.4, "#c8323a", "SmoothPlastic")
		end
	elseif kind == 2 then
		cushion(-2, -1.8, 0.3, "#e0a63a")
		cushion(1.9, -2, -0.4, "#d2604f")
		for k, c in { "#7b3f5f", "#2f6f63", "#c98a2e" } do
			add("Book", "Block", -1.6, top - 0.12 + k * 0.25, 1.8, 1.3, 0.22, 0.95, c, "SmoothPlastic", { ry = k * 0.35 })
			add("BookPages", "Block", -1.6, top - 0.12 + k * 0.25, 1.8, 1.2, 0.15, 0.99, "#f4f4f2", "SmoothPlastic", { ry = k * 0.35 })
		end
		-- One left open, face up.
		add("OpenBook", "Block", 1.2, top + 0.02, 0.6, 1.8, 0.05, 1.25, "#7b3f5f", "SmoothPlastic")
		for _, e in { -1, 1 } do
			add("OpenBook", "Block", 1.2 + e * 0.42, top + 0.1, 0.6, 0.84, 0.09, 1.15, "#f7f7f5", "SmoothPlastic", { rz = e * 0.14 })
		end
		flask(2.9, 1.9, "#2f6f63")
		disc("Cup", 2.2, 0, 2.5, 0.4, 0.42, "#c9ced3", "Metal")
	else
		basket(2, -2)
		plate(-1.5, 0.9)
		disc("Cake", -1.5, 0.1, 0.9, 0.55, 0.95, "#8a4f2e", "SmoothPlastic")
		disc("CakeIcing", -1.5, 0.6, 0.9, 0.16, 1.02, "#f6b7c6", "SmoothPlastic")
		for k = 0, 4 do
			local a = k / 5 * math.pi * 2
			add("CakeBerry", "Ball", -1.5 + math.cos(a) * 0.33, top + 0.84, 0.9 + math.sin(a) * 0.33, 0.18, 0.18, 0.18, "#d3232f", "SmoothPlastic")
		end
		for _, q in { { 0.6, 1.9 }, { 1.7, 1.3 } } do
			plate(q[1], q[2])
		end
		flask(-2.9, -1.2, "#b5432f")
		cushion(-1.9, -2.7, 0.2, "#3f7fb0")
	end
end

-- Wildflowers in drifts over the square's lawn, clear of the paths, the trees and what stands on it; in
-- winter low drifts of snow lie there instead.
local PATCHES = { { 66, 14 }, { 14, 66 }, { 48, 30 }, { -66, -14 }, { -14, -66 }, { -54, -46 }, { 66, -14 }, { 14, -66 }, { -66, 14 }, { -14, 66 }, { -56, 54 } }
local PICNICS = { { 37, 41, 0.35 }, { -38, -38, -0.5 }, { 59, -52, 0.9 } }
Downtown.PICNICS, Downtown.PATCHES = PICNICS, PATCHES
local function lawnLife(out: { Piece }, winter: boolean, season: string?)
	local blooms = BLOOMS[season or "summer"] or BLOOMS.summer
	for i, q in PATCHES do
		if winter then
			Nature.drift(out, "LawnDrift", q[1], GRASS, q[2], 9 + 3 * hash(i, 401), 1.1, hash(i, 402) * math.pi, i)
			continue
		end
		-- (Loosely round the patch's middle, one colour with a little of the next.)
		for k = 0, 7 do
			local a, r = k * 2.39996 + i, 2.9 * math.sqrt((k + 0.3) / 8)
			local c = blooms[1 + (i + (if k % 3 == 2 then 1 else 0)) % 3]
			local u, v = q[1] + math.cos(a) * r, q[2] + math.sin(a) * r
			if k % 2 == 0 then
				flowerClump(out, u, GRASS - 0.15, v, i * 10 + k, c)
			else
				Nature.flowers(out, "LawnFlower", u, GRASS, v, 2 + 0.6 * hash(i * 10 + k, 403), i * 10 + k, c, "#ffd54f")
			end
		end
	end
	if not winter then
		for i, q in PICNICS do
			picnic(out, q[1], q[2], q[3], i)
		end
	end
end

-- A bench: wooden slats on two iron legs, a slatted back. turn 0: seat along u, back to -v.
local function bench(out: { Piece }, u: number, v: number, y: number, turn: number)
	local function at(du: number, dv: number): (number, number)
		return u + du * math.cos(turn) + dv * math.sin(turn), v - du * math.sin(turn) + dv * math.cos(turn)
	end
	for i = 0, 2 do
		local su, sv = at(0, -0.6 + i * 0.6)
		table.insert(out, { n = "Bench", s = "Block", u = su, y = y + 1.65, v = sv, w = 6.4, h = 0.18, d = 0.5, ry = turn, c = "#8d6e63", m = "WoodPlanks", lod = "near", solid = i == 1 })
	end
	for i = 0, 1 do
		local bu, bv = at(0, -1.05)
		table.insert(out, { n = "BenchBack", s = "Block", u = bu, y = y + 2.3 + i * 0.7, v = bv, w = 6.4, h = 0.45, d = 0.15, ry = turn, c = "#8d6e63", m = "WoodPlanks", lod = "near" })
	end
	for _, a in { -2.7, 2.7 } do
		local lu, lv = at(a, -0.3)
		table.insert(out, { n = "BenchLeg", s = "Block", u = lu, y = y + 0.8, v = lv, w = 0.3, h = 1.6, d = 1.6, ry = turn, c = "#263238", m = "Metal", lod = "near" })
		local ku, kv = at(a, -1.05)
		table.insert(out, { n = "BenchLeg", s = "Block", u = ku, y = y + 2.2, v = kv, w = 0.3, h = 1.6, d = 0.2, ry = turn, c = "#263238", m = "Metal", lod = "near" })
	end
end

-- One of the game's own models on Highvale's streets (client/CityProps): name (a Catalog model,
-- or "car" for a traffic car picked by seed), at (u, v) from its block's middle, turned turn.
export type Prop = { name: string, u: number, v: number, y: number, turn: number, seed: number, scale: number, reach: number, slim: boolean? }

-- Where each side of a block's shops have their doors, and where one shop ends and the next begins,
-- along that side from the block's middle (sides as furniture's: -v, +v, -u, +u).
type Fronts = { { doors: { number }, seams: { number } } }
local function fronts(b: any): Fronts
	local out: Fronts = {}
	for side = 1, 4 do
		out[side] = { doors = {}, seams = {} }
	end
	for _, l in b.lots do
		local function shop(u: any)
			local side = if u.face[2] < 0 then 1 elseif u.face[2] > 0 then 2 elseif u.face[1] < 0 then 3 else 4
			local at = if side <= 2 then l.x - b.x + u.front[1] else l.z - b.z + u.front[2]
			if not u.side then
				table.insert(out[side].doors, at)
			end
			table.insert(out[side].seams, at - u.w / 2)
			table.insert(out[side].seams, at + u.w / 2)
		end
		for _, u in Storefront.units(l) do
			shop(u)
		end
		for _, u in Storefront.corners(l) do
			shop(u)
			shop(u.other)
		end
	end
	return out
end

-- The best place near s for a thing `wide` across: out of the shops' doorways, and for a tree (`seam`)
-- where two shops meet, so its crown hangs between their signs. At most `most` from where it was.
local DOORWAY = 3.5 -- half a shop's doorway (shared/Storefront)
local function clearOf(f: { doors: { number }, seams: { number } }?, s: number, wide: number, most: number, seam: boolean): number
	if not f then
		return s
	end
	local best, least = s, math.huge
	for k = 0, most * 2 do
		for _, e in { 1, -1 } do
			local a = s + e * k / 2
			if math.abs(a) <= 76 then
				local cost = k / 2 * (if seam then 0.3 else 1)
				for _, d in f.doors do
					cost += 12 * math.max(0, DOORWAY + wide / 2 + 0.5 - math.abs(a - d))
				end
				if seam then
					local near = math.huge
					for _, q in f.seams do
						near = math.min(near, math.abs(a - q))
					end
					cost += math.min(near, 12)
				end
				if cost < least - 1e-6 then
					best, least = a, cost
				end
			end
		end
	end
	return best
end

-- A block's street furniture: lamps and trees along its sidewalks (block middle cx, cz; half its
-- span half). In its own frame (u = x - cx).
local function furniture(half: number, seed: number, winter: boolean, park: boolean, props: { Prop }?, season: string?, shops: Fronts?): { Piece }
	local out: { Piece } = {}
	sidewalk(out, half, park, winter)
	local edge = half - FURNITURE
	local ends = half - SIDEWALK + 4
	local cart, mapped = false, false
	local function prop(name: string, u: number, v: number, turn: number, extra: { [string]: any }?)
		if props then
			local q: Prop = { name = name, u = u, v = v, y = WALK - 0.6, turn = turn, seed = 0, scale = 1, reach = 320 }
			if extra then
				for k, x in extra do
					(q :: any)[k] = x
				end
			end
			table.insert(props, q)
		end
	end
	for side = 1, 4 do
		local k = 0
		local s = -ends + 12
		while s < ends - 8 do
			k += 1
			local front = shops and shops[side]
			local function spot(a: number): (number, number)
				if side == 1 then
					return a, -edge
				elseif side == 2 then
					return a, edge
				elseif side == 3 then
					return -edge, a
				end
				return edge, a
			end
			local u, v = spot(s)
			-- (Which way the street is from here: a lamp's arm and a parked car face it.)
			local toStreet = if side == 1 then 0 elseif side == 2 then math.pi elseif side == 3 then HALF_PI else -HALF_PI
			if k % 2 == 1 then
				-- Cast-iron lanterns with the town's banner (shared/StreetKit), on the sidewalk's top,
				-- on every other lamp slot (the slots between stay clear: cars park only between them).
				if k % 4 == 1 then
					-- (Stepped aside from a doorway if it would stand in one.)
					u, v = spot(clearOf(front, s, 2.5, 5, false))
					StreetKit.lamp(out, StreetKit.LOOKS.highvale, u, v, WALK, toStreet, winter, seed * 16 + side * 4 + k, true)
					if season == "winter" then
						Seasonal.wreath(out, u, v, WALK, toStreet, 0.375, 5.6)
					end
				end
				if not park and hash(seed * 4 + side, k + 20) < 0.4 then
					-- Highvale's cast-iron bin (shared/DistrictKit).
					local lamp = if side <= 2 then u else v
					local right, left = lamp + 3.2, lamp - 3.2
					-- (On whichever side of the lamp is further from a door.)
					local bu, bv = spot(if math.abs(clearOf(front, left, 2, 5, false) - left) < math.abs(clearOf(front, right, 2, 5, false) - right) then left else right)
					DistrictKit.bin(out, DistrictKit.KITS.highvale, bu, bv, WALK, toStreet, winter)
				end
			elseif not park and hash(seed * 4 + side, k) < 0.3 then
				-- A car parked at the kerb, facing the way the traffic on its side goes, and a meter.
				local out_ = FURNITURE - KERB + 3
				local cu = u + (if side >= 3 then (if side == 3 then -out_ else out_) else 0)
				local cv = v + (if side <= 2 then (if side == 1 then -out_ else out_) else 0)
				prop("car", cu, cv, if side == 1 then HALF_PI elseif side == 2 then -HALF_PI elseif side == 3 then math.pi else 0, { y = 0, seed = seed * 100 + side * 30 + k })
				prop("prop:meter", u, v, toStreet)
			elseif not park and hash(seed * 4 + side, k + 90) < 0.65 then
				-- (Between two shops, so its crown hides neither's sign.)
				u, v = spot(clearOf(front, s, 2.6, 8, true))
				-- A steel grate round its foot (a white snow square in winter looked stuck on).
				table.insert(out, { n = "TreeGrate", s = "Block", u = u, y = WALK + 0.02, v = v, w = 4.4, h = 0.12, d = 4.4, c = if winter then "#8d9399" else "#3d4044", m = "DiamondPlate", lod = "near" })
				-- (Its iron rim and the open earth in the middle.)
				for _, e in { -1, 1 } do
					table.insert(out, { n = "TreeGrateRim", s = "Block", u = u, y = WALK + 0.04, v = v + e * 2.3, w = 4.8, h = 0.16, d = 0.2, c = "#24272a", m = "Metal", lod = "fine" })
					table.insert(out, { n = "TreeGrateRim", s = "Block", u = u + e * 2.3, y = WALK + 0.04, v = v, w = 0.2, h = 0.16, d = 4.4, c = "#24272a", m = "Metal", lod = "fine" })
				end
				table.insert(out, { n = "TreeEarth", s = "Cylinder", u = u, y = WALK + 0.06, v = v, w = 0.12, h = 2.6, d = 2.6, rz = HALF_PI, c = if winter then "#dfe6ea" else "#4b3a2c", m = if winter then "Snow" else "Ground", lod = "fine" })
				prop(if hash(seed, k * 7 + side) < 0.25 then "pine@1" else "tree@1", u, v, hash(seed + side, k) * math.pi * 2, { scale = 0.9 + 0.2 * hash(seed + k, side), reach = 700, slim = true })
			elseif not park then
				local r = hash(seed * 4 + side, k + 130)
				u, v = spot(clearOf(front, s, if r < 0.3 then 7.2 elseif r < 0.48 then 7 else 4, 7, false))
				if r < 0.3 then
					DistrictKit.bench(out, DistrictKit.KITS.highvale, u, v, WALK, toStreet, winter)
				elseif r < 0.48 and not cart then
					-- A street vendor's cart (shared/Vendors), at most one a block.
					cart = true
					Vendors.cart(out, Vendors.kindFor("highvale", seed + side * 3 + k), u, v, WALK, toStreet, winter)
				elseif r < 0.62 then
					-- Everyday sidewalk clutter (shared/StreetClutter), Old Town's kind (no hire bikes).
					local kind = StreetClutter.pick("old", hash(seed * 4 + side, k + 210), mapped)
					mapped = mapped or kind == "mapboard"
					StreetClutter.put(out, kind, u, v, WALK, toStreet, winter, seed + side * 7 + k)
				elseif r > 0.93 then
					-- Now and then Highvale's street clock.
					DistrictKit.clock(out, DistrictKit.KITS.highvale, u, v, WALK, toStreet, winter)
				else
					prop(if r < 0.68 then "prop:hydrant" elseif r < 0.77 then "prop:bikes" elseif r < 0.9 then "prop:news" else "prop:planter", u, v, toStreet)
				end
			end
			s += 22
		end
	end
	if park then
		-- Highvale Square: lawn, paths, a fountain, trees round it, benches and the town's sign.
		local inner = half - SIDEWALK
		table.insert(out, { n = "Lawn", s = "Block", u = 0, y = 0.4, v = 0, w = inner * 2, h = 0.8, d = inner * 2, c = if winter then "#e8eef2" else "#7cb342", m = if winter then "Snow" else "Grass", lod = "both" })
		-- Brick-edged paths in from each street to a round paved plaza about the fountain, and a low stone
		-- edging round the lawn, open at the paths.
		local slab, slabM = if winter then PAVING.paving[2] else PAVING.paving[1], PAVING.paving[3]
		local brick = if winter then PAVING.strip[2] else PAVING.strip[1]
		local RING = 25
		for _, e in { -1, 1 } do
			local mid, long = e * (RING - 0.7 + inner) / 2, inner - RING + 1.3 -- (out past the lawn's own edge)
			for _, q in { { 0, 8.4, "Path", slab, slabM }, { -4.8, 1.2, "PathEdge", brick, "Brick" }, { 4.8, 1.2, "PathEdge", brick, "Brick" } } :: { { any } } do
				table.insert(out, { n = q[3], s = "Block", u = mid, y = 0.48, v = q[1], w = long, h = 0.8, d = q[2], c = q[4], m = q[5], lod = "near" })
				table.insert(out, { n = q[3], s = "Block", u = q[1], y = 0.48, v = mid, w = q[2], h = 0.8, d = long, c = q[4], m = q[5], lod = "near" })
			end
			for _, g in { -1, 1 } do
				local a0, a1 = 5.4, inner + 0.4
				table.insert(out, { n = "Edging", s = "Block", u = g * (a0 + a1) / 2, y = 0.75, v = e * inner, w = a1 - a0, h = 0.7, d = 0.8, c = "#b9b3a8", m = "Concrete", lod = "near" })
				table.insert(out, { n = "Edging", s = "Block", u = e * inner, y = 0.75, v = g * (a0 + a1 - 0.8) / 2, w = 0.8, h = 0.7, d = a1 - a0 - 0.8, c = "#b9b3a8", m = "Concrete", lod = "near" })
			end
		end
		table.insert(out, { n = "PlazaEdge", s = "Cylinder", u = 0, y = 0.54, v = 0, w = 0.8, h = RING * 2, d = RING * 2, rz = HALF_PI, c = brick, m = "Brick", lod = "near" })
		table.insert(out, { n = "Plaza", s = "Cylinder", u = 0, y = 0.6, v = 0, w = 0.8, h = RING * 2 - 2.6, d = RING * 2 - 2.6, rz = HALF_PI, c = slab, m = slabM, lod = "near" })
		StreetKit.fountain(out, 0, 0, 0.8, 13, winter, true)
		-- The season's dressing either side of the fountain (shared/Seasonal), facing it.
		for q, c in { { 16, 16 }, { -16, -16 } } do
			local face = math.atan2(c[1], c[2])
			if season == "winter" then
				Seasonal.snowman(out, c[1], c[2], 1, face, seed + q)
			elseif season == "spring" then
				Seasonal.tulips(out, c[1], c[2], 1, face + HALF_PI, 3, 8, seed + q)
			elseif season == "fall" then
				Seasonal.harvest(out, c[1], c[2], 1, face, seed + q)
			end
		end
		-- (Between the paths and clear of the weather vane and the pigeon, out on two diagonals.)
		for k = 0, 7 do
			local a = (k + 0.5) / 8 * math.pi * 2
			local r = inner * 0.72
			prop(if k % 3 == 0 then "pine@1" else "tree@1", math.cos(a) * r, math.sin(a) * r, a, { scale = 1.3 + 0.4 * hash(seed, 240 + k), reach = 900 })
		end
		for _, b in { { 22, 0, HALF_PI }, { -22, 0, HALF_PI }, { 0, 22, 0 }, { 0, -22, 0 } } do
			bench(out, b[1], b[2], 1, b[3])
		end
		for _, a in { -1, 1 } do
			for _, r in { -1, 1 } do
				-- The streets' own cast-iron lanterns, either side of each path.
				StreetKit.lamp(out, StreetKit.LOOKS.highvale, a * 8, r * 28, 0.8, if r > 0 then math.pi else 0, winter, seed * 16 + a + r * 2, false)
				StreetKit.lamp(out, StreetKit.LOOKS.highvale, r * 28, a * 8, 0.8, if r > 0 then -HALF_PI else HALF_PI, winter, seed * 16 + 8 + a + r * 2, false)
			end
		end
		cornerBeds(out, inner, winter, season)
		lawnLife(out, winter, season)
		-- The sign faces the avenues' corner (+x, +z), at the square's corner by them.
		local sc = inner - 16
		-- (A part's front is its -Z side: turned -135 degrees, that looks along +x, +z.)
		local turn = -3 * math.pi / 4
		townSign(out, sc, turn, winter)
	end
	return out
end

-- The streets' names, by line from the square out: the ones along z, then the ones along x. (Only the
-- inner three of each meet at lights, where the names hang.)
Downtown.AVENUES = { "SQUARE AVE", "ORCHARD AVE", "CHAPEL AVE", "GRANARY AVE", "HIGHWAY AVE" }
Downtown.STREETS = { "FOUNTAIN ST", "MEADOW ST", "BRIDGE ST", "HARVEST ST", "QUARRY ST" }

-- A crossing of two streets (lines[i], lines[j]): zebra crossings over each street that leaves it,
-- traffic lights on two corners, and the centre lines of the streets running on (+x, +z) to the
-- next crossing. In its own frame (u = x - lines[i]).
local function crossing(lines: { number }, i: number, j: number, winter: boolean): { Piece }
	local out: { Piece } = {}
	local paint = if winter then "#dfe6ea" else "#f5f5f5"
	local lift = 0.75 -- just over the street's top (spots stand SINK into it)
	-- lines run from the inner edge (index 1, the largest coordinate) out to the world's corner,
	-- so +x / +z is towards index 1. The two avenues leave the inner corner (1, 1) in +x and +z.
	for _, dir in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
		local next = if dir[1] ~= 0 then i - dir[1] else j - dir[2]
		local beyond = next >= 1 and next <= #lines or (i == 1 and j == 1)
		if not beyond then
			continue
		end
		-- (Six even bars from gutter to gutter.)
		for k = -2.5, 2.5 do
			local across = k * 4.6
			if dir[1] ~= 0 then
				table.insert(out, { n = "Zebra", s = "Block", u = dir[1] * ZEBRA, y = lift, v = across, w = 4.6, h = 0.2, d = 2.6, c = paint, lod = "near", proud = 0.25 })
			else
				table.insert(out, { n = "Zebra", s = "Block", u = across, y = lift, v = dir[2] * ZEBRA, w = 2.6, h = 0.2, d = 4.6, c = paint, lod = "near", proud = 0.25 })
			end
		end
	end
	-- A stop line before each zebra, from the yellow lines to the gutter on the side traffic comes in on,
	-- and a studded plate in the walk at each end of the zebra, square on to it.
	for _, dir in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
		local next = if dir[1] ~= 0 then i - dir[1] else j - dir[2]
		if next >= 1 and next <= #lines then
			local from, to = 0.7, 2.5 * 4.6 + 1.3
			local a, q, long = STOP + 0.4, (from + to) / 2, to - from
			if dir[1] ~= 0 then
				table.insert(out, { n = "StopLine", s = "Block", u = dir[1] * a, y = lift, v = -dir[1] * q, w = 0.8, h = 0.2, d = long, c = paint, lod = "near", proud = 0.25 })
			else
				table.insert(out, { n = "StopLine", s = "Block", u = dir[2] * q, y = lift, v = dir[2] * a, w = long, h = 0.2, d = 0.8, c = paint, lod = "near", proud = 0.25 })
			end
		end
	end
	for _, c in { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
		-- (Only where there's a block at that corner.)
		if (if c[1] > 0 then i > 1 else i < #lines) and (if c[2] > 0 then j > 1 else j < #lines) then
			for _, alongU in { true, false } do
				local a, q = ZEBRA, KERB + KERB_W + 0.8
				table.insert(out, { n = "KerbPlate", s = "Block", u = c[1] * (if alongU then a else q), y = WALK + 0.01, v = c[2] * (if alongU then q else a), w = if alongU then 3 else 1.6, h = 0.12, d = if alongU then 1.6 else 3, c = "#5a5e62", m = "DiamondPlate", lod = "fine" })
			end
		end
	end
	-- Double yellow lines on to the next crossing in +x and +z (lines are spaced evenly).
	local gap = math.abs(lines[2] - lines[1])
	local run = gap - 2 * STOP -- (ending flush with the stop lines)
	if i > 1 then
		for _, off in { -0.5, 0.5 } do
			table.insert(out, { n = "Centre", s = "Block", u = gap / 2, y = lift, v = off, w = run, h = 0.2, d = 0.4, c = if winter then "#e8d48a" else "#fbc02d", lod = "near", proud = 0.25 })
		end
	end
	if j > 1 then
		for _, off in { -0.5, 0.5 } do
			table.insert(out, { n = "Centre", s = "Block", u = off, y = lift, v = gap / 2, w = 0.4, h = 0.2, d = run, c = if winter then "#e8d48a" else "#fbc02d", lod = "near", proud = 0.25 })
		end
	end
	-- A manhole cover in each street's lane on to the next crossing.
	for k = 1, 2 do
		local r = hash(i * 31 + j, 404 + k)
		if (if k == 1 then i else j) > 1 then
			local a, q = 50 + 100 * r, if r < 0.5 then -6.5 else 6.5
			local mu, mv = if k == 1 then a else q, if k == 1 then q else a
			table.insert(out, { n = "Manhole", s = "Cylinder", u = mu, y = 0.67, v = mv, w = 0.14, h = 3.4, d = 3.4, rz = HALF_PI, c = "#3b3d40", m = "DiamondPlate", lod = "near", proud = 0.14 })
			table.insert(out, { n = "ManholeRim", s = "Cylinder", u = mu, y = 0.64, v = mv, w = 0.1, h = 3.9, d = 3.9, rz = HALF_PI, c = "#2a2c2e", m = "Metal", lod = "fine", proud = 0.09 })
		end
	end
	-- Traffic lights on two opposite corners, inside the grid, and both streets' names on each pole.
	if i > 1 and j > 1 and i < #lines and j < #lines then
		for _, c in { { -1, -1, 0 }, { 1, 1, math.pi } } do
			local cu, cv = c[1] * (KERB + 3), c[2] * (KERB + 3)
			table.insert(out, { n = "LightPole", s = "Cylinder", u = cu, y = 7, v = cv, w = 14, h = 0.8, d = 0.8, rz = HALF_PI, c = "#1c1f22", m = "Metal", lod = "near", solid = true })
			-- (Old cast iron, as the street's lanterns: a stepped foot, two collars, a cap.)
			for _, q in { { 1.1, 1.0, 2.0 }, { 1.9, 0.6, 1.5 }, { 9.6, 0.35, 1.15 }, { 13.2, 0.4, 1.3 } } do
				table.insert(out, { n = "LightCollar", s = "Cylinder", u = cu, y = q[1], v = cv, w = q[2], h = q[3], d = q[3], rz = HALF_PI, c = if q[2] < 0.5 then "#b8923a" else "#1c1f22", m = "Metal", lod = "fine" })
			end
			table.insert(out, { n = "LightBox", s = "Block", u = cu, y = 15.5, v = cv, w = 1.6, h = 4.2, d = 1.6, ry = c[3], c = "#1c1f22", lod = "near" })
			table.insert(out, { n = "LightCap", s = "Block", u = cu, y = 17.75, v = cv, w = 2, h = 0.3, d = 2, c = "#1c1f22", m = "Metal", lod = "fine" })
			table.insert(out, { n = "LightFinial", s = "Ball", u = cu, y = 18.15, v = cv, w = 0.6, h = 0.6, d = 0.6, c = "#b8923a", m = "Metal", lod = "fine" })
			-- Unlit lenses: client/CityLife lights the one each way's traffic is shown.
			for _, l in { { 16.9, "#4a2a2a" }, { 15.5, "#4a422a" }, { 14.1, "#2a4a36" } } :: { { any } } do
				-- A round lens just showing on each side of the box.
				for _, turn in { 0, HALF_PI } do
					table.insert(out, { n = "Signal", s = "Cylinder", u = cu, y = l[1], v = cv, w = 1.8, h = 1.1, d = 1.1, ry = turn, c = l[2], m = "Glass", lod = "near" })
				end
			end
			-- The street names, in Highvale's blue, reaching in over the crossing (Velora's are green).
			for k = 1, 2 do
				local alongU = k == 1
				local LEN, H = 8.4, 1.25
				local reach = 0.75 + LEN / 2
				local sy = 11 + (k - 1) * 1.5
				local du, dv = if alongU then -c[1] else 0, if alongU then 0 else -c[2]
				local ry = if alongU then 0 else HALF_PI
				table.insert(out, { n = "StreetSign", s = "Block", u = cu + du * reach, y = sy, v = cv + dv * reach, w = LEN, h = H, d = 0.12, ry = ry, c = "#1e4d7a", m = "SmoothPlastic", lod = "near", text = if alongU then Downtown.STREETS[j] else Downtown.AVENUES[i], both = true, font = "LuckiestGuy", tc = "#ffffff", ts = "#0d2540", pad = 0.08 })
				for _, e in { 1, -1 } do
					table.insert(out, { n = "SignFrame", s = "Block", u = cu + du * reach, y = sy + e * (H / 2 + 0.045), v = cv + dv * reach, w = LEN + 0.1, h = 0.09, d = 0.16, ry = ry, c = "#d4a53a", m = "Metal", lod = "fine" })
				end
				table.insert(out, { n = "SignBracket", s = "Block", u = cu + du * 0.6, y = sy, v = cv + dv * 0.6, w = 0.5, h = H + 0.2, d = 0.22, ry = ry, c = "#1c1f22", m = "Metal", lod = "near" })
				table.insert(out, { n = "SignClamp", s = "Cylinder", u = cu, y = sy, v = cv, w = H + 0.25, h = 1, d = 1, rz = HALF_PI, c = "#1c1f22", m = "Metal", lod = "fine" })
			end
		end
	end
	return out
end

-- Every spot downtown. Landscape: shared/Landscape; season: Catalog.SEASON.
type DLot = { x: number, z: number, u: number, v: number, w: number, d: number, h: number, hex: string, seed: number, faces: { { number } }, lobby: boolean?, district: string?, nth: { number }?, row: { { any } }?, list: { { any } }? }
type DBlock = { x: number, z: number, u: number, v: number, half: number, seed: number, park: boolean, lots: { DLot } }

-- The blocks between the streets and the lots on each (in world x, z).
local LAID: { DBlock }? = nil
local function layout(Landscape: any): { DBlock }
	if LAID then
		return LAID
	end
	local out: { DBlock } = {}
	local lines = Landscape.CITY_LINES
	local corner = lines[#lines]
	for i = 1, #lines - 1 do
		for j = 1, #lines - 1 do
			local cx, cz = (lines[i] + lines[i + 1]) / 2, (lines[j] + lines[j + 1]) / 2
			local half = math.abs(lines[i + 1] - lines[i]) / 2
			local seed = i * 31 + j * 7
			local park = i == 1 and j == 1
			local block: DBlock = { x = cx, z = cz, u = cx, v = cz, half = half, seed = seed, park = park, lots = {} }
			table.insert(out, block)
			if park then
				continue
			end
			-- How tall here: rising towards the world's corner.
			local toCorner = math.sqrt((cx - corner) ^ 2 + (cz - corner) ^ 2)
			local peak = 70 + 260 * (1 - math.clamp(toCorner / 900, 0, 1))
			local lot = half - SIDEWALK - 3
			local split = hash(seed, 5)
			local lots: { { number } } = {}
			if split < 0.3 then
				lots = { { 0, 0, lot * 2, lot * 2 } }
			elseif split < 0.6 then
				local q = lot - 6
				lots = { { -lot / 2 - 1, 0, q, lot * 2 }, { lot / 2 + 1, 0, q, lot * 2 } }
			else
				local q = lot - 6
				for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
					table.insert(lots, { c[1] * (lot / 2 + 1), c[2] * (lot / 2 + 1), q, q })
				end
			end
			local last: string? = nil
			for k, l in lots do
				local s = seed * 10 + k
				local h = math.max(30, peak * (0.55 + 0.6 * hash(s, 6)))
				-- Its sides on a street: all four for a whole-block lot, else the ones facing out.
				local faces = {}
				for _, f in { { 0, -1 }, { 0, 1 }, { -1, 0 }, { 1, 0 } } do
					local off = if f[1] ~= 0 then l[1] * f[1] else l[2] * f[2]
					if off >= 0 then
						table.insert(faces, f)
					end
				end
				-- (What it's built of goes by its colour, shared/Facades.PAINT: brick, stone and lofts on the
				-- low streets, glass and steel among them on the towers at the back.)
				last = Facades.paint(s, h, if h < 150 then DISTRICT else nil, last)
				local x, z = cx + l[1], cz + l[2]
				local lot_: DLot = { x = x, z = z, u = x, v = z, w = l[3], d = l[4], h = h, hex = last :: string, seed = s, faces = faces, lobby = h > LOBBY_FROM, district = DISTRICT }
				if not lot_.lobby and h < ROW_UNDER then
					KIT.rows(lot_)
					-- (Velora's "greetings from" postcard isn't Highvale's to paint: the coast instead.)
					for _, m in lot_.row or {} do
						for _, side in (m :: any).sides or {} do
							if side.art == "mural-greetings" then
								side.art = "mural-coast"
							end
						end
					end
				else
					lot_.list = masses(lot_)
				end
				table.insert(block.lots, lot_)
			end
		end
	end
	-- Every shop its own name (shared/ShopNames), counted down from the top of each kind's names so
	-- none is ever one of Velora's (counted up).
	local shops = {}
	for _, b in out do
		for _, l in b.lots do
			table.insert(shops, l)
		end
	end
	Storefront.number(shops, true)
	LAID = out
	return out
end

function Downtown.spots(Landscape: any, season: string?): { Spot }
	local out: { Spot } = {}
	local winter = season == "winter"
	local lines = Landscape.CITY_LINES
	local y = Landscape.CITY_Y
	for i = 1, #lines do
		for j = 1, #lines do
			table.insert(out, { x = lines[i], y = y, z = lines[j], pieces = crossing(lines, i, j, winter), tall = 0 })
		end
	end
	for _, b in layout(Landscape) do
		local street = furniture(b.half, b.seed, winter, b.park, nil, season, fronts(b))
		-- The alleys between its buildings: bins, crates and fire escapes at each mouth (shared/Metro's).
		for k, a in KIT.alleys(b) do
			for _, e in { -1, 1 } do
				local from, lots = #street, b.half - SIDEWALK - 3
				if (e < 0 and a.lo <= -lots + 10) or (e > 0 and a.hi >= lots - 10) then
					KIT.alleyMouth(street, a, e, b.seed * 8 + k * 2 + e, winter, lots)
				end
				for n = from + 1, #street do
					street[n].y -= 1 - WALK
					street[n].lod = "fine" -- (only seen from the alley's mouth)
				end
			end
		end
		table.insert(out, { x = b.x, y = y, z = b.z, pieces = street, tall = 0 })
		for _, l in b.lots do
			table.insert(out, { x = l.x, y = y, z = l.z, pieces = building(l, winter), tall = l.h })
		end
	end
	return out
end

-- Every shop on Highvale's streets, for client/Interiors: { x, y (its floor), z, yaw, w, kind, seed }.
function Downtown.units(Landscape: any): { { [string]: any } }
	local out = {}
	-- (A spot's frame sits FarmProps.SINK, 0.6, under the street's top.)
	local floor = Landscape.CITY_Y - 0.6 + FLOOR
	for _, b in layout(Landscape) do
		for _, l in b.lots do
			for _, u in Storefront.world(l, l.x, l.z, 0, floor) do
				table.insert(out, u)
			end
		end
	end
	return out
end

-- The shops on its blocks' corners, the same way (see Metro.corners).
function Downtown.corners(Landscape: any): { { [string]: any } }
	local out = {}
	for _, b in layout(Landscape) do
		for _, l in b.lots do
			for _, u in Storefront.world(l, l.x, l.z, 0, Landscape.CITY_Y - 0.6 + FLOOR, Storefront.corners(l)) do
				table.insert(out, u)
			end
		end
	end
	return out
end

-- The game's own models along Highvale's streets and in its square (client/CityProps), in world
-- space: { name, x, y (its foot), z, yaw, seed, scale, reach }.
function Downtown.props(Landscape: any): { { [string]: any } }
	local out = {}
	for _, b in layout(Landscape) do
		local list: { Prop } = {}
		furniture(b.half, b.seed, false, b.park, list, nil, fronts(b))
		for _, q in list do
			table.insert(out, { name = q.name, x = b.x + q.u, y = Landscape.CITY_Y + q.y, z = b.z + q.v, yaw = q.turn, seed = q.seed, scale = q.scale, reach = q.reach, slim = q.slim })
		end
	end
	return out
end

-- Whether (x, z) is in Highvale's streets, give or take margin.
function Downtown.inside(Landscape: any, x: number, z: number, margin: number?): boolean
	local lines = Landscape.CITY_LINES
	local lo, hi = math.min(lines[1], lines[#lines]), math.max(lines[1], lines[#lines])
	local m = (margin or 0) + SIDEWALK
	return x >= lo - m and x <= hi + m and z >= lo - m and z <= hi + m
end

-- The towers over Highvale's lobbies, for the lifts (client/Lifts): { unit (as Downtown.units
-- gives it), yaw, base (world y of its first storey), top (its roof's), segs { y0, y1, x, z, w,
-- d } (world, its tiers) }.
function Downtown.lobbies(Landscape: any): { { [string]: any } }
	local out = {}
	local frame = Landscape.CITY_Y - 0.6
	for _, b in layout(Landscape) do
		for _, l in b.lots do
			if not l.lobby then
				continue
			end
			-- (The first is the tower's foot, the second what stands on it; its bays aren't lifted to.)
			local segs = {}
			for k, m in l.list :: { { any } } do
				if k == 1 or m[1] >= (l.list :: any)[1][2] - 1 and m[1] > Metro.BASE and not m.bay then
					table.insert(segs, { frame + 0.6 - DOWN + math.max(m[1], Metro.BASE), frame + 0.6 - DOWN + m[1] + m[2], l.x + m[5], l.z + m[6], m[3], m[4] })
				end
			end
			for _, u in Storefront.world(l, l.x, l.z, 0, frame + FLOOR) do
				if u.kind == "lobby" then
					table.insert(out, { unit = u, yaw = 0, base = segs[1][1], top = segs[#segs][2], segs = segs })
				end
			end
		end
	end
	return out
end

return Downtown
