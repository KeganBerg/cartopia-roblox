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
local WALLS = { "#90a4ae", "#d7ccc8", "#a3b8a8", "#b0bec5", "#bcaaa4", "#9fb3c8", "#c5b49a", "#8aa1b1", "#cfd8dc" }
-- The shops' floor, in a spot's frame (the street's top is FarmProps.SINK, 0.6, up it).
local FLOOR = 0.8
Downtown.FLOOR = FLOOR
-- Towers this tall get a lobby (lifts, desk, seats) in the middle unit of their first street side.
local LOBBY_FROM = 140
local SIDEWALK = 24 -- from a street's middle line to the edge of the lots
local DISTRICT = "old" -- its shops' lean (shared/Storefront.DISTRICTS)
local KERB = 14 -- from a street's middle line to its kerb (Landscape.ROAD_HALF)

local function darker(hex: string, k: number): string
	local r, g, b = tonumber(string.sub(hex, 2, 3), 16) :: number, tonumber(string.sub(hex, 4, 5), 16) :: number, tonumber(string.sub(hex, 6, 7), 16) :: number
	return string.format("#%02x%02x%02x", math.floor(r * k), math.floor(g * k), math.floor(b * k))
end

-- A tower's tiers over its street floor: { y0, height, w, d } each (in its spot's frame), one or
-- two, the second narrower.
local function tiers(w: number, d: number, h: number, seed: number): { { number } }
	local base = FLOOR + Storefront.HEIGHT
	local n = if h > 140 and hash(seed, 3) < 0.7 then 2 else 1
	local out = {}
	local y, tw, td = base, w, d
	for k = 1, n do
		local th = if n == 2 and k == 1 then (h - base) * 0.62 else h - y
		table.insert(out, { y, th, tw, td })
		y += th
		tw, td = tw * 0.72, td * 0.72
	end
	return out
end

-- One building w by d, h tall, in its own frame (street level y = 0).
-- faces: which of its sides look onto a street ({ su, sv } each): those get shops.
local function building(w: number, d: number, h: number, seed: number, winter: boolean, faces: { { number } }, nth: { number }?): { Piece }
	local out: { Piece } = {}
	local wall = WALLS[1 + math.floor(hash(seed, 1) * #WALLS)]
	-- The street floor: walk-in shops on its street sides (shared/Storefront), the shops' floor a
	-- little over the street (its top is SINK up this frame).
	-- (Highvale's a country town's main street: its shops lean to Old Town's fronts and trades.)
	local lot = { w = w, d = d, seed = seed, faces = faces, lobby = h > LOBBY_FROM, district = DISTRICT, nth = nth, walk = 0.6 - FLOOR }
	Storefront.floor(out, lot, FLOOR, darker(wall, 0.86), darker(wall, 0.7))
	local base = FLOOR + Storefront.HEIGHT
	-- The tower: windows all over (client/Farmland puts the window picture on "win" pieces), in one
	-- or two tiers, a cornice on each, plant on the roof.
	local list = tiers(w, d, h, seed)
	local y = base
	local tw, td = w, d
	for k, tier in list do
		local th = tier[2]
		table.insert(out, { n = "Tower", s = "Block", u = 0, y = y + th / 2, v = 0, w = tw, h = th, d = td, c = wall, lod = "both", solid = true, win = true, shadow = true, seed = seed })
		-- (On top of the wall, over the real windows' skin up close, shared/Facades.PROUD: round it, it
		-- ran through the top floor's rooms.)
		table.insert(out, { n = "Cornice", s = "Block", u = 0, y = y + th + 1.35, v = 0, w = tw + 7.8, h = 2.8, d = td + 7.8, c = if winter then "#eef2f5" else darker(wall, 0.78), lod = "both" })
		-- Corner piers and a ledge every few floors, so the walls read as stone and steel.
		local trim = darker(wall, 0.84)
		if k == 1 and h > 180 then
			for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
				table.insert(out, { n = "Pier", s = "Block", u = c[1] * (tw / 2 - 1), y = y + th / 2, v = c[2] * (td / 2 - 1), w = 3, h = th, d = 3, c = trim, lod = "near" })
			end
		end
		-- (Every third floor, on the floor line between the windows: shared/Facades' rows.)
		local _, storey = Facades.fit(th)
		local ledge = storey * 3
		local ly = y + ledge
		while ly < y + th - 12 do
			table.insert(out, { n = "Ledge", s = "Block", u = 0, y = ly, v = 0, w = tw + 1.2, h = 1.2, d = td + 1.2, c = trim, lod = "near" })
			ly += ledge
		end
		y += th
		tw, td = tw * 0.72, td * 0.72
	end
	-- Roof plant.
	for k = 1, 2 + math.floor(hash(seed, 4) * 2) do
		local ru, rv = (hash(seed, 10 + k) - 0.5) * tw * 0.8, (hash(seed, 20 + k) - 0.5) * td * 0.8
		table.insert(out, { n = "Plant", s = "Block", u = ru, y = y + 3, v = rv, w = 8, h = 6, d = 6, c = "#9e9e9e", m = "Metal", lod = "near" })
	end
	if h <= 180 and h > 50 and hash(seed, 9) < 0.35 then
		-- A wooden water tank on legs.
		local wu, wv = (hash(seed, 31) - 0.5) * tw * 0.4, (hash(seed, 32) - 0.5) * td * 0.4
		for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
			table.insert(out, { n = "Leg", s = "Block", u = wu + c[1] * 3.5, y = y + 4, v = wv + c[2] * 3.5, w = 0.8, h = 8, d = 0.8, c = "#455a64", m = "Metal", lod = "near" })
		end
		table.insert(out, { n = "Tank", s = "Cylinder", u = wu, y = y + 13, v = wv, w = 10, h = 11, d = 11, rz = HALF_PI, c = "#8d6e63", m = "WoodPlanks", lod = "both" })
		table.insert(out, { n = "TankLid", s = "Cylinder", u = wu, y = y + 18.5, v = wv, w = 1, h = 12, d = 12, rz = HALF_PI, c = if winter then "#eef2f5" else "#5d4037", lod = "near" })
	end
	if h > 180 then
		table.insert(out, { n = "Mast", s = "Cylinder", u = 0, y = y + 20, v = 0, w = 40, h = 1.6, d = 1.6, rz = HALF_PI, c = "#cfd8dc", m = "Metal", lod = "both" })
		table.insert(out, { n = "Light", s = "Ball", u = 0, y = y + 41, v = 0, w = 3, h = 3, d = 3, c = "#ff3030", m = "Neon", lod = "both" })
	end
	return out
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
export type Prop = { name: string, u: number, v: number, y: number, turn: number, seed: number, scale: number, reach: number }

-- A block's street furniture: lamps and trees along its sidewalks (block middle cx, cz; half its
-- span half). In its own frame (u = x - cx).
local function furniture(half: number, seed: number, winter: boolean, park: boolean, props: { Prop }?, season: string?): { Piece }
	local out: { Piece } = {}
	local edge = half - SIDEWALK + 4
	local cart, mapped = false, false
	local function prop(name: string, u: number, v: number, turn: number, extra: { [string]: any }?)
		if props then
			local q: Prop = { name = name, u = u, v = v, y = 0, turn = turn, seed = 0, scale = 1, reach = 320 }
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
		local s = -edge + 12
		while s < edge - 8 do
			k += 1
			local u, v
			if side == 1 then
				u, v = s, -edge
			elseif side == 2 then
				u, v = s, edge
			elseif side == 3 then
				u, v = -edge, s
			else
				u, v = edge, s
			end
			-- (Which way the street is from here: a lamp's arm and a parked car face it.)
			local toStreet = if side == 1 then 0 elseif side == 2 then math.pi elseif side == 3 then HALF_PI else -HALF_PI
			if k % 2 == 1 then
				-- Cast-iron lanterns with the town's banner (shared/StreetKit), on the sidewalk's top,
				-- on every other lamp slot (the slots between stay clear: cars park only between them).
				if k % 4 == 1 then
					StreetKit.lamp(out, StreetKit.LOOKS.highvale, u, v, 0.6, toStreet, winter, seed * 16 + side * 4 + k, true)
					if season == "winter" then
						Seasonal.wreath(out, u, v, 0.6, toStreet, 0.375, 5.6)
					end
				end
				if not park and hash(seed * 4 + side, k + 20) < 0.4 then
					-- Highvale's cast-iron bin (shared/DistrictKit).
					DistrictKit.bin(out, DistrictKit.KITS.highvale, u + (if side >= 3 then 0 else 3.2), v + (if side <= 2 then 0 else 3.2), 0.6, toStreet, winter)
				end
			elseif not park and hash(seed * 4 + side, k) < 0.3 then
				-- A car parked at the kerb, facing the way the traffic on its side goes, and a meter.
				local out_ = SIDEWALK - 4 - KERB + 3
				local cu = u + (if side >= 3 then (if side == 3 then -out_ else out_) else 0)
				local cv = v + (if side <= 2 then (if side == 1 then -out_ else out_) else 0)
				prop("car", cu, cv, if side == 1 then HALF_PI elseif side == 2 then -HALF_PI elseif side == 3 then math.pi else 0, { seed = seed * 100 + side * 30 + k })
				prop("prop:meter", u, v, toStreet)
			elseif not park and hash(seed * 4 + side, k + 90) < 0.65 then
				-- A steel grate round its foot (a white snow square in winter looked stuck on).
				table.insert(out, { n = "TreeGrate", s = "Block", u = u, y = 0.62, v = v, w = 4.4, h = 0.12, d = 4.4, c = if winter then "#8d9399" else "#3d4044", m = "DiamondPlate", lod = "near" })
				prop(if hash(seed, k * 7 + side) < 0.25 then "pine@1" else "tree@1", u, v, hash(seed + side, k) * math.pi * 2, { scale = 0.9 + 0.35 * hash(seed + k, side), reach = 700 })
			elseif not park then
				local r = hash(seed * 4 + side, k + 130)
				if r < 0.3 then
					DistrictKit.bench(out, DistrictKit.KITS.highvale, u, v, 0.6, toStreet, winter)
				elseif r < 0.48 and not cart then
					-- A street vendor's cart (shared/Vendors), at most one a block, stood out toward
					-- the kerb (Highvale's furniture line is close to the shops).
					cart = true
					Vendors.cart(out, Vendors.kindFor("highvale", seed + side * 3 + k), u, v, 0.6, toStreet, winter, 1.2)
				elseif r < 0.62 then
					-- Everyday sidewalk clutter (shared/StreetClutter), Old Town's kind (no hire bikes).
					local kind = StreetClutter.pick("old", hash(seed * 4 + side, k + 210), mapped)
					mapped = mapped or kind == "mapboard"
					StreetClutter.put(out, kind, u, v, 0.6, toStreet, winter, seed + side * 7 + k)
				elseif r < 0.36 and k % 4 == 2 then
					-- Now and then Highvale's street clock.
					DistrictKit.clock(out, DistrictKit.KITS.highvale, u, v, 0.6, toStreet, winter)
				elseif r < 0.48 and not cart then
					-- A street vendor's cart (shared/Vendors), at most one a block, stood out toward
					-- the kerb (Highvale's furniture line is close to the shops).
					cart = true
					Vendors.cart(out, Vendors.kindFor("highvale", seed + side * 3 + k), u, v, 0.6, toStreet, winter, 1.2)
				elseif r < 0.62 then
					-- Everyday sidewalk clutter (shared/StreetClutter), Old Town's kind (no hire bikes).
					local kind = StreetClutter.pick("old", hash(seed * 4 + side, k + 210), mapped)
					mapped = mapped or kind == "mapboard"
					StreetClutter.put(out, kind, u, v, 0.6, toStreet, winter, seed + side * 7 + k)
				else
					prop(if r < 0.6 then "prop:hydrant" elseif r < 0.75 then "prop:bikes" elseif r < 0.9 then "prop:news" else "prop:planter", u, v, toStreet)
				end
			end
			s += 22
		end
	end
	if park then
		-- Highvale Square: lawn, paths, a fountain, trees round it, benches and the town's sign.
		local inner = half - SIDEWALK
		table.insert(out, { n = "Lawn", s = "Block", u = 0, y = 0.4, v = 0, w = inner * 2, h = 0.8, d = inner * 2, c = if winter then "#e8eef2" else "#7cb342", m = if winter then "Snow" else "Grass", lod = "both" })
		table.insert(out, { n = "Path", s = "Block", u = 0, y = 0.5, v = 0, w = inner * 2, h = 0.8, d = 10, c = "#d7ccc8", lod = "near" })
		table.insert(out, { n = "Path", s = "Block", u = 0, y = 0.5, v = 0, w = 10, h = 0.8, d = inner * 2, c = "#d7ccc8", lod = "near" })
		StreetKit.fountain(out, 0, 0, 0.8, 13, winter, true)
		-- The season's dressing either side of the fountain (shared/Seasonal), facing it.
		for q, c in { { 16, 16 }, { -16, -16 } } do
			local face = math.atan2(c[1], c[2])
			if season == "winter" then
				Seasonal.snowman(out, c[1], c[2], 0.8, face, seed + q)
			elseif season == "spring" then
				Seasonal.tulips(out, c[1], c[2], 0.8, face + HALF_PI, 3, 8, seed + q)
			elseif season == "fall" then
				Seasonal.harvest(out, c[1], c[2], 0.8, face, seed + q)
			end
		end
		for k = 0, 9 do
			local a = k / 10 * math.pi * 2
			local r = inner * 0.72
			prop(if k % 3 == 0 then "pine@1" else "tree@1", math.cos(a) * r, math.sin(a) * r, a, { scale = 1.3 + 0.4 * hash(seed, 240 + k), reach = 900 })
		end
		for _, b in { { 22, 0, HALF_PI }, { -22, 0, HALF_PI }, { 0, 22, 0 }, { 0, -22, 0 } } do
			bench(out, b[1], b[2], 0.8, b[3])
		end
		for _, a in { -1, 1 } do
			for _, r in { -1, 1 } do
				prop("prop:lamp", a * 8, r * 28, a * HALF_PI)
				prop("prop:lamp", r * 28, a * 8, if a > 0 then 0 else math.pi)
			end
		end
		-- The sign faces the avenues' corner (+x, +z), at the square's corner by them.
		local sc = inner - 16
		-- (A part's front is its -Z side: turned -135 degrees, that looks along +x, +z.)
		local turn = -3 * math.pi / 4
		table.insert(out, { n = "Sign", s = "Block", u = sc, y = 9, v = sc, w = 46, h = 12, d = 2, ry = turn, c = "#1e3a5f", lod = "both", solid = true, text = "HIGHVALE" })
		for _, du in { -18, 18 } do
			-- Along the sign's own x: (cos turn, -sin turn).
			table.insert(out, { n = "SignPost", s = "Block", u = sc + du * math.cos(turn), y = 2, v = sc - du * math.sin(turn), w = 2, h = 4, d = 2, c = "#37474f", lod = "near", solid = true })
		end
	end
	return out
end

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
		local along = KERB + 4
		for k = -1.5, 1.5 do
			local across = k * 6.4
			if dir[1] ~= 0 then
				table.insert(out, { n = "Zebra", s = "Block", u = dir[1] * along, y = lift, v = across, w = 6, h = 0.2, d = 3.4, c = paint, lod = "near", proud = 0.25 })
			else
				table.insert(out, { n = "Zebra", s = "Block", u = across, y = lift, v = dir[2] * along, w = 3.4, h = 0.2, d = 6, c = paint, lod = "near", proud = 0.25 })
			end
		end
	end
	-- Double yellow lines on to the next crossing in +x and +z (lines are spaced evenly).
	local gap = math.abs(lines[2] - lines[1])
	local run = gap - 2 * (KERB + 8)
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
	-- Traffic lights on two opposite corners, inside the grid.
	if i > 1 and j > 1 and i < #lines and j < #lines then
		for _, c in { { -1, -1, 0 }, { 1, 1, math.pi } } do
			local cu, cv = c[1] * (KERB + 3), c[2] * (KERB + 3)
			table.insert(out, { n = "LightPole", s = "Cylinder", u = cu, y = 7, v = cv, w = 14, h = 0.8, d = 0.8, rz = HALF_PI, c = "#263238", m = "Metal", lod = "near", solid = true })
			table.insert(out, { n = "LightBox", s = "Block", u = cu, y = 15.5, v = cv, w = 1.6, h = 4.2, d = 1.6, ry = c[3], c = "#212121", lod = "near" })
			-- Unlit lenses: client/CityLife lights the one each way's traffic is shown.
			local lamps: { { any } } = { { 16.9, "#4a2a2a" }, { 15.5, "#4a422a" }, { 14.1, "#2a4a36" } }
			for _, l in lamps do
				-- A round lens just showing on each side of the box.
				for _, turn in { 0, HALF_PI } do
					table.insert(out, { n = "Signal", s = "Cylinder", u = cu, y = l[1], v = cv, w = 1.8, h = 1.1, d = 1.1, ry = turn, c = l[2], m = "Glass", lod = "near" })
				end
			end
		end
	end
	return out
end

-- Every spot downtown. Landscape: shared/Landscape; season: Catalog.SEASON.
type DLot = { x: number, z: number, w: number, d: number, h: number, seed: number, faces: { { number } }, lobby: boolean?, district: string?, nth: { number }? }
type DBlock = { x: number, z: number, half: number, seed: number, park: boolean, lots: { DLot } }

-- The blocks between the streets and the lots on each (in world x, z).
local function layout(Landscape: any): { DBlock }
	local out: { DBlock } = {}
	local lines = Landscape.CITY_LINES
	local corner = lines[#lines]
	for i = 1, #lines - 1 do
		for j = 1, #lines - 1 do
			local cx, cz = (lines[i] + lines[i + 1]) / 2, (lines[j] + lines[j + 1]) / 2
			local half = math.abs(lines[i + 1] - lines[i]) / 2
			local seed = i * 31 + j * 7
			local park = i == 1 and j == 1
			local block: DBlock = { x = cx, z = cz, half = half, seed = seed, park = park, lots = {} }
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
				table.insert(block.lots, { x = cx + l[1], z = cz + l[2], w = l[3], d = l[4], h = h, seed = s, faces = faces, lobby = h > LOBBY_FROM, district = DISTRICT })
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
		table.insert(out, { x = b.x, y = y, z = b.z, pieces = furniture(b.half, b.seed, winter, b.park, nil, season), tall = 0 })
		for _, l in b.lots do
			table.insert(out, { x = l.x, y = y, z = l.z, pieces = building(l.w, l.d, l.h, l.seed, winter, l.faces, l.nth), tall = l.h })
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
		furniture(b.half, b.seed, false, b.park, list)
		for _, q in list do
			table.insert(out, { name = q.name, x = b.x + q.u, y = Landscape.CITY_Y + q.y, z = b.z + q.v, yaw = q.turn, seed = q.seed, scale = q.scale, reach = q.reach })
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
			local segs = {}
			for _, t in tiers(l.w, l.d, l.h, l.seed) do
				table.insert(segs, { frame + t[1], frame + t[1] + t[2], l.x, l.z, t[3], t[4] })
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
