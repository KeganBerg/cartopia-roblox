--!nocheck
-- Works out the Daily Treasure Hunt's dig spots (shared/TreasureHunt) from the world itself and
-- writes them into src/shared/TreasureSpots.luau, so the game never works them out while it runs:
--
--   luau tools/treasure/spots.luau > src/shared/TreasureSpots.luau
--
-- Each spot is on open ground near something a player can find from the clue's words: a farm's
-- hen coop or wheelbarrow, the lake's shore, a cliff camp, the fields behind a farm, a fun spot in
-- the Hub's meadow, a Meridian park or Highvale Square. tests/treasurehunt checks every spot
-- against the same rules (open ground, no road, rock, water, building or secret).

local Landscape = require("../../src/shared/Landscape")
local FarmProps = require("../../src/shared/FarmProps")
local CampQuests = require("../../src/shared/CampQuests")
local SideQuests = require("../../src/shared/SideQuests")
local MeadowLand = require("../../src/shared/MeadowLand")
local Metro = require("../../src/shared/Metro")
local Downtown = require("../../src/shared/Downtown")
local Hunt = require("../../src/shared/TreasureHunt")

local out = {}

-- "purple barn, giant tractor at the gate" -> "purple barn and the giant tractor at the gate".
local function looks(f): string
	return (string.gsub(FarmProps.describe(f.kind, f.seed), ", ", " and the ", 1))
end

local function round(n: number): number
	return math.floor(n * 10 + 0.5) / 10
end

local function titled(s: string): string
	return (string.gsub(string.lower(s), "(%a)([%w']*)", function(a, b)
		return string.upper(a) .. b
	end))
end

local farmOut = {}
local function add(s)
	s.x, s.y, s.z = round(s.x), round(s.y), round(s.z)
	table.insert(if s.kind == "farm" then farmOut else out, s)
end
local TOTAL = 60

-- ---- Farms: by something in the yard ------------------------------------------------------------
-- (piece name, how far out from it to look, the clue's words)
local MARKS = {
	{ "Coop", "Where the hens scratch, beside the chicken coop." },
	{ "Barrow", "Next to the old wheelbarrow in the yard." },
	{ "Bench", "By the bench where the farmer rests." },
	{ "Pig", "Beside the pig pen. Mind the mud!" },
	{ "MilkCan", "Where the milk cans stand by the barn." },
	{ "House", "Round the back of the farmhouse." },
	{ "Barn", "Behind the big barn." },
	{ "Mailbox", "A few steps from the farm's mailbox." },
}

local farms = Landscape.FARMS
local farmUsed = {}
local wantFarms = 32
local k = 0
for i = 1, #farms, 2 do
	if k >= wantFarms then
		break
	end
	local f = farms[i]
	local pieces = FarmProps.pieces(f.kind, f.seed, nil)
	-- The first mark (going round from this farm's turn) the yard has.
	local done = false
	for t = 0, #MARKS - 1 do
		local mark = MARKS[(k + t) % #MARKS + 1]
		local piece
		for _, p in pieces do
			if p.n == mark[1] and p.lod ~= "mid" then
				piece = p
				break
			end
		end
		if not piece and (mark[1] == "House" or mark[1] == "Barn") then
			for _, p in pieces do
				if p.n == mark[1] then
					piece = p
					break
				end
			end
		end
		if piece then
			-- Out from the piece on the side away from the yard's middle (or behind the building).
			local half = math.max(piece.w, piece.d) / 2
			local du, dv = 0, half + 5
			if mark[1] == "House" or mark[1] == "Barn" then
				dv = piece.d / 2 + 6
			elseif mark[1] == "Mailbox" then
				dv = -(half + 4)
				du = half + 4
			end
			local u, v = SideQuests.clearInFarm(f, piece.u + du, piece.v + dv, Hunt.CLEAR)
			local x, z = f.x + f.ax * u + f.ox * v, f.z + f.az * u + f.oz * v
			if Hunt.farmClear(f, u, v) and Hunt.openGround(x, z, true) then
				k += 1
				farmUsed[f.seed] = true
				add({
					id = `farm{f.seed}`,
					kind = "farm",
					x = x,
					y = f.y,
					z = z,
					farm = f.seed,
					clue1 = `Somewhere on {FarmProps.title(f.kind, f.seed)}, the farm with the {looks(f)}.`,
					clue2 = mark[2],
				})
				done = true
				break
			end
		end
	end
	local _ = done
end

-- ---- The lake's shore ---------------------------------------------------------------------------
local L = Landscape.LAKE
local B = Landscape.BRIDGE
local lakeN = 0
local lakeAt = {}
for a = 0, 359, 9 do
	if lakeN >= 10 then
		break
	end
	local r = math.rad(a)
	local dx, dz = math.cos(r), math.sin(r)
	for grow = 1.02, 1.3, 0.01 do
		local x, z = L.x + dx * L.a * grow, L.z + dz * L.b * grow
		local far = true
		for _, p in lakeAt do
			if (p[1] - x) ^ 2 + (p[2] - z) ^ 2 < 260 ^ 2 then
				far = false
			end
		end
		if far and Landscape.sample(x, z).h < 10 and Hunt.openGround(x, z) then
			table.insert(lakeAt, { x, z })
			local s = Landscape.sample(x, z)
			local side = Hunt.compass(x - L.x, z - L.z)
			local near = if math.abs(x - B.x) < 260 then "Look for the spot with the bridge in view."
				elseif (x - Landscape.ISLAND.x) ^ 2 + (z - Landscape.ISLAND.z) ^ 2 < 520 ^ 2 then "Look out across the water toward the little island."
				else "Where the snow meets the water, with the hills behind you."
			lakeN += 1
			add({ id = `lake{a}`, kind = "lake", x = x, y = s.h, z = z, clue1 = `On the {side} shore of the big lake.`, clue2 = near })
			break
		end
	end
end

-- ---- The cliff camps ----------------------------------------------------------------------------
for _, c in Landscape.CAMPS do
	local name = titled(c.name)
	for n, off in { { -70, -90 }, { 80, -110 } } do
		-- Out from the camp toward the farmland (-v), off to one side along the cliff.
		local x, z = CampQuests.point(c, off[1], off[2])
		local ok, spot = pcall(CampQuests.wild, x, z, Hunt.CLEAR, 0)
		if ok and Hunt.openGround(spot.x, spot.z) then
			local words = if n == 1 then "Down below the camp, off to the left as you face the cliffs." else "Down below the camp, off to the right as you face the cliffs."
			add({ id = `camp{c.kind}{n}`, kind = "camp", x = spot.x, y = spot.y, z = spot.z, clue1 = `Out by {name}, at the foot of the cliffs.`, clue2 = words })
		end
	end
end

-- ---- The fields behind farms --------------------------------------------------------------------
local fields = 0
for i = 2, #farms, 3 do
	if fields >= 10 then
		break
	end
	local f = farms[i]
	if not farmUsed[f.seed] then
		local x, z = f.x + f.ox * 200, f.z + f.oz * 200
		local ok, spot = pcall(CampQuests.wild, x, z, Hunt.CLEAR, 0)
		if ok and Hunt.openGround(spot.x, spot.z) and math.sqrt((spot.x - x) ^ 2 + (spot.z - z) ^ 2) < 80 then
			fields += 1
			add({
				id = `field{f.seed}`,
				kind = "field",
				x = spot.x,
				y = spot.y,
				z = spot.z,
				farm = f.seed,
				clue1 = `In the fields out behind {FarmProps.title(f.kind, f.seed)}, the farm with the {looks(f)}.`,
				clue2 = "Go out past the back of the farm, about a minute's walk into the open field.",
			})
		end
	end
end

-- ---- The Hub's meadow ---------------------------------------------------------------------------
local FUN = { fire = "Beside the campfire with the log seats.", pond = "At the edge of the frozen pond.", hill = "At the foot of the sledding hill." }
local meadowN = 0
local nearHub = {}
for _, s in MeadowLand.SPOTS do
	local d = math.sqrt(s.x * s.x + s.z * s.z)
	if d < 900 then
		table.insert(nearHub, { s = s, d = d })
	end
end
table.sort(nearHub, function(a, b)
	return a.d < b.d
end)
for _, e in nearHub do
	if meadowN >= 4 then
		break
	end
	local s = e.s
	-- Just off the fun spot itself (the pond's ice, the fire's trodden ring, the hill's run).
	local away = if s.kind == "pond" then MeadowLand.POND_R + 5 elseif s.kind == "fire" then MeadowLand.FIRE_R + 6 else 0
	local x, z
	local found = false
	for t = 0, 7 do
		if s.kind == "hill" then
			-- Off to the side of the run's far end, past where the sleds stop.
			local side = if t % 2 == 0 then 1 else -1
			x, z = s.x + s.fx * (140 + t * 4) + s.fz * side * (36 + t * 3), s.z + s.fz * (140 + t * 4) - s.fx * side * (36 + t * 3)
		else
			local a = t / 8 * math.pi * 2
			x, z = s.x + math.cos(a) * away, s.z + math.sin(a) * away
		end
		if Hunt.meadowClear(x, z) and Hunt.secretClear(x, z) then
			found = true
			break
		end
	end
	if found then
		meadowN += 1
		add({ id = `meadow{s.i}`, kind = "meadow", x = x, y = MeadowLand.MEADOW_TOP + MeadowLand.rise(x, z), z = z, clue1 = `In the meadow round the Hub, {Hunt.compass(x, z)} of the square.`, clue2 = FUN[s.kind] })
	end
end

-- ---- Meridian's parks ---------------------------------------------------------------------------
local props = Metro.props()
local parkN = 0
for _, b in Metro.mapBlocks() do
	if parkN >= 3 then
		break
	end
	if b.park and not b.arena and b.i % 3 == 1 then
		for _, off in { { 60, 60 }, { -60, 60 }, { 60, -60 }, { -60, -60 }, { 90, 0 }, { 0, 90 } } do
			local u, v = b.u + off[1], b.v + off[2]
			local x, z = Metro.toWorld(u, v)
			local clear = Hunt.secretClear(x, z)
			for _, q in props do
				if (q.x - x) ^ 2 + (q.z - z) ^ 2 < (Hunt.CLEAR + 8 * (q.scale or 1)) ^ 2 then
					clear = false
					break
				end
			end
			if clear then
				parkN += 1
				local street = titled(Metro.STREETS[b.j] or "")
				local a1, a2 = titled(Metro.AVENUES[b.i] or ""), titled(Metro.AVENUES[b.i + 1] or "")
				add({ id = `park{b.i}_{b.j}`, kind = "park", x = x, y = Metro.Y + 1.1, z = z, city = true, clue1 = `In a park in Meridian City, on {street} between {a1} and {a2}.`, clue2 = "On the lawn, away from the trees and benches." })
				break
			end
		end
	end
end

-- ---- Highvale Square ----------------------------------------------------------------------------
local hv
for _, s in Downtown.spots(Landscape) do
	if s.park then
		hv = s
	end
end
local cityProps = Downtown.props(Landscape)
local hvN = 0
local lines = Landscape.CITY_LINES
local cx, cz = (lines[1] + lines[2]) / 2, (lines[1] + lines[2]) / 2
for _, off in { { 21.2, 29.1 }, { -21.2, -29.1 }, { 29.1, -21.2 }, { -29.1, 21.2 } } do
	if hvN >= 2 then
		break
	end
	local x, z = cx + off[1], cz + off[2]
	local clear = Hunt.secretClear(x, z)
	for _, q in cityProps do
		if (q.x - x) ^ 2 + (q.z - z) ^ 2 < (Hunt.CLEAR + 6 * (q.scale or 1)) ^ 2 then
			clear = false
		end
	end
	if clear then
		hvN += 1
		add({ id = `highvale{hvN}`, kind = "highvale", x = x, y = Landscape.CITY_Y + 0.8, z = z, city = true, clue1 = "In Highvale Square, the park with the fountain in downtown Highvale.", clue2 = `On the lawn, on the fountain's {Hunt.compass(off[1], off[2])} side.` })
	end
end
local _ = hv

-- The farms fill the rest, to TOTAL.
for i = 1, TOTAL - #out do
	local f = farmOut[i]
	assert(f, "not enough farm spots")
	table.insert(out, f)
end

-- ---- Write it -----------------------------------------------------------------------------------
local lines2 = {
	"--!strict",
	"-- The Daily Treasure Hunt's dig spots (shared/TreasureHunt), worked out from the world by",
	"-- tools/treasure/spots.luau: don't edit by hand, run `luau tools/treasure/spots.luau >",
	"-- src/shared/TreasureSpots.luau` again. Ids are kept in each day's order: never rename one.",
	"-- { id, kind, x, y (the ground's top), z, clue1 (where), clue2 (just where), city?, farm? }",
	"",
	"return {",
}
for _, s in out do
	local extra = ""
	if s.city then
		extra ..= ", city = true"
	end
	if s.farm then
		extra ..= `, farm = {s.farm}`
	end
	table.insert(lines2, `\t\{ id = "{s.id}", kind = "{s.kind}", x = {s.x}, y = {s.y}, z = {s.z}{extra}, clue1 = {string.format("%q", s.clue1)}, clue2 = {string.format("%q", s.clue2)} \},`)
end
table.insert(lines2, "}")
print(table.concat(lines2, "\n"))
