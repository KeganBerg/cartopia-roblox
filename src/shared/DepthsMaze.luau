--!strict
-- The Endless Depths' floor plans: wave function collapse over a floor's grid (shared/Depths asks
-- for one, then fills its rooms). Plain Luau, the same plan on the server and every client.
--
-- A set of pieces (rooms, winding halls, halls that part, dead ends), each with a doorway or solid
-- stone on each of its four sides. Every cell starts out able to be any of them. The way through is
-- laid first, so there always is one: a walk over the grid from the stair in to the stair down whose
-- cells must open onto each other. Then, over and over, the cell with the fewest pieces left takes
-- one of them, and the cells round it lose every piece that no longer fits.
--
-- What holds for a whole plan, not just between neighbours, is held as it grows:
--   it never loops (two parts of it already joined can't open onto each other again), so a puzzle's
--   gate can't be walked round;
--   the way through has exactly as many rooms as the floor needs;
--   as many ways off it end as there are treasures to put there: no dead end is ever empty.

local Maze = {}

-- A cell's sides, and the way each steps.
Maze.SIDES = { "x0", "x1", "z0", "z1" }
Maze.STEP = { x0 = { -1, 0 }, x1 = { 1, 0 }, z0 = { 0, -1 }, z1 = { 0, 1 } } :: { [string]: { number } }
Maze.OPP = { x0 = "x1", x1 = "x0", z0 = "z1", z1 = "z0" } :: { [string]: string }
local SIDES, STEP, OPP = Maze.SIDES, Maze.STEP, Maze.OPP

-- ---------------------------------------------------------------------------------------------
-- The pieces. A hall's cell is 3 x 3 squares (i, j), some open floor, the rest solid stone; a
-- doorway opens in the middle square of a side.

export type Tile = { [string]: any }

local SHAPES = {
	-- (long: how much longer than straight across the way through it is, in squares.)
	{ id = "straight", kind = "hall", doors = { "z0", "z1" }, open = { { 1, 0 }, { 1, 1 }, { 1, 2 } }, weight = 2 },
	{ id = "detour", kind = "hall", doors = { "z0", "z1" }, open = { { 1, 0 }, { 0, 0 }, { 0, 1 }, { 0, 2 }, { 1, 2 } }, weight = 5, long = 2, once = true },
	{ id = "elbow", kind = "hall", doors = { "z0", "x1" }, open = { { 1, 0 }, { 1, 1 }, { 2, 1 } }, weight = 3 },
	{ id = "corner", kind = "hall", doors = { "z0", "x1" }, open = { { 1, 0 }, { 2, 0 }, { 2, 1 } }, weight = 3 },
	{ id = "fork", kind = "hall", doors = { "z0", "z1", "x1" }, open = { { 1, 0 }, { 1, 1 }, { 1, 2 }, { 2, 1 } }, weight = 4 },
	-- (Round a great pillar: left or right, as you like.)
	{ id = "ring", kind = "hall", doors = { "z0", "z1" }, open = { { 0, 0 }, { 1, 0 }, { 2, 0 }, { 0, 1 }, { 2, 1 }, { 0, 2 }, { 1, 2 }, { 2, 2 } }, weight = 2, long = 2, once = true },
	{ id = "ring", kind = "hall", doors = { "z0", "z1", "x1" }, open = { { 0, 0 }, { 1, 0 }, { 2, 0 }, { 0, 1 }, { 2, 1 }, { 0, 2 }, { 1, 2 }, { 2, 2 } }, weight = 2, long = 2, once = true },
	-- Dead ends, always round a corner from their doorway (the last square is the end).
	{ id = "hook", kind = "nook", doors = { "z0" }, open = { { 1, 0 }, { 1, 1 }, { 1, 2 }, { 2, 2 } }, weight = 3 },
	{ id = "crook", kind = "nook", doors = { "z0" }, open = { { 1, 0 }, { 2, 0 }, { 2, 1 }, { 2, 2 } }, weight = 3 },
	{ id = "bent", kind = "nook", doors = { "z0" }, open = { { 1, 0 }, { 1, 1 }, { 2, 1 } }, weight = 2 },
}

local TILES: { Tile } = {}
Maze.TILES = TILES
do
	-- Each shape every way round it can go (four turns, and mirrored).
	local TURN: { [string]: string } = { z0 = "x1", x1 = "z1", z1 = "x0", x0 = "z0" }
	local seen: { [string]: boolean } = {}
	for _, sh in SHAPES :: { any } do
		for flip = 0, 1 do
			for turn = 0, 3 do
				local doors, open = {}, {}
				for _, sd in sh.doors do
					if flip == 1 and (sd == "x0" or sd == "x1") then
						sd = OPP[sd]
					end
					for _ = 1, turn do
						sd = TURN[sd]
					end
					doors[sd] = true
				end
				local keys = {}
				for _, sq in sh.open do
					local i, j = sq[1], sq[2]
					if flip == 1 then
						i = 2 - i
					end
					for _ = 1, turn do
						i, j = 2 - j, i
					end
					table.insert(open, { i, j })
					table.insert(keys, `{i}{j}`)
				end
				table.sort(keys)
				local key = sh.kind .. table.concat(keys, " ")
				for _, sd in SIDES do
					key ..= if doors[sd] then sd else ""
				end
				if not seen[key] then
					seen[key] = true
					table.insert(TILES, { id = sh.id, kind = sh.kind, doors = doors, ways = #sh.doors, open = open, weight = sh.weight, long = sh.long or 0, once = sh.once })
				end
			end
		end
	end
	-- Rooms: one to three doors, any sides.
	for m = 1, 15 do
		local doors, ways = {}, 0
		for q, sd in SIDES do
			if math.floor(m / 2 ^ (q - 1)) % 2 == 1 then
				doors[sd] = true
				ways += 1
			end
		end
		if ways <= 3 then
			table.insert(TILES, { id = "room", kind = "room", doors = doors, ways = ways, weight = if ways == 3 then 2 else 6, long = 0 })
			if ways == 1 then
				table.insert(TILES, { id = "room", kind = "loot", doors = doors, ways = 1, weight = 6, long = 0 })
			end
		end
	end
	-- (Even chances between shapes, however many ways round each can go.)
	local count: { [string]: number } = {}
	for _, t in TILES do
		local k = `{t.kind}{t.id}{t.ways}`
		count[k] = (count[k] or 0) + 1
	end
	for _, t in TILES do
		t.weight /= count[`{t.kind}{t.id}{t.ways}`]
	end
end

-- ---------------------------------------------------------------------------------------------
-- The plan.

-- What a floor asks for: the way through's cells ({ i, j }, stair in to stair down), which of them
-- must be rooms, how many of them must be in all, how many ways off it (ends), how many of the ends
-- may be treasure rooms, and how many cells of hall those ways may take.
export type Ask = { path: { { number } }, fixed: { [number]: boolean }, closed: { [number]: boolean }, rooms: number, ends: number, loot: number, side: number }

-- One go at a plan: { [cell key] = tile } and each cell's way in, or nil (it came to nothing).
local function try(rng: () -> number, G: number, ask: Ask): { [number]: Tile }?
	local function keyOf(i: number, j: number): number
		return i * 100 + j
	end
	local options: { [number]: { Tile } } = {}
	local taken: { [number]: Tile } = {}
	local joined: { [number]: boolean } = {} -- (part of the plan: on the way through or opened onto)
	local step: { [number]: number } = {} -- (where on the way through)
	local from: { [number]: string } = {} -- (the side a way off it is opened from)
	local dead = false

	local function keep(key: number, fits: (Tile) -> boolean)
		if taken[key] or dead then
			return
		end
		local left = {}
		for _, t in options[key] do
			if fits(t) then
				table.insert(left, t)
			end
		end
		options[key] = left
		if #left == 0 then
			dead = true
		end
	end

	-- The way through: each cell opens onto the ones before and after it, and no other.
	for q, c in ask.path do
		local key = keyOf(c[1], c[2])
		joined[key], step[key] = true, q
	end
	for q, c in ask.path do
		local key = keyOf(c[1], c[2])
		local must: { [string]: boolean }, ways = {}, 0
		for _, sd in SIDES do
			local s = STEP[sd]
			local at = step[keyOf(c[1] + s[1], c[2] + s[2])]
			if at and math.abs(at - q) == 1 then
				must[sd] = true
				ways += 1
			end
		end
		options[key] = {}
		for _, t in TILES do
			if (t.kind ~= "room" and t.kind ~= "hall") or (ask.fixed[q] and t.kind == "hall") or t.ways > ways + (if ask.closed[q] then 0 else 1) then
				continue
			end
			local ok = true
			for _, sd in SIDES do
				local s = STEP[sd]
				local i, j = c[1] + s[1], c[2] + s[2]
				if must[sd] then
					ok = ok and t.doors[sd]
				elseif t.doors[sd] then
					ok = ok and i >= 0 and j >= 0 and i < G and j < G and not joined[keyOf(i, j)]
				end
			end
			if ok then
				table.insert(options[key], t)
			end
		end
		if #options[key] == 0 then
			return nil
		end
	end

	local rooms, ends, loot, side = 0, 0, 0, 0
	local onWay = #ask.path -- (cells of the way through still open to choice)
	local offers = 0 -- (ways off it opened, not yet ended)

	-- Cell key takes tile t: the cells round it keep only what fits.
	local function take(key: number, t: Tile)
		taken[key] = t
		local i, j = math.floor(key / 100), key % 100
		if step[key] then
			onWay -= 1
			rooms += if t.kind == "room" then 1 else 0
		else
			offers -= 1
			if t.ways == 1 then
				ends += 1
				loot += if t.kind == "loot" then 1 else 0
			else
				side += 1
			end
		end
		for _, sd in SIDES do
			local s = STEP[sd]
			local ni, nj = i + s[1], j + s[2]
			local nk = keyOf(ni, nj)
			if not t.doors[sd] then
				if joined[nk] then
					keep(nk, function(o)
						return not o.doors[OPP[sd]]
					end)
				end
				continue
			end
			if not joined[nk] then
				-- A way off, into a cell nothing has reached: it can be anything that opens back here
				-- and onto nothing that's already joined.
				joined[nk] = true
				from[nk] = OPP[sd]
				offers += 1
				options[nk] = {}
				for _, o in TILES do
					if o.kind == "room" or not o.doors[OPP[sd]] then
						continue
					end
					local ok = true
					for _, so in SIDES do
						if so ~= OPP[sd] and o.doors[so] then
							local ss = STEP[so]
							local oi, oj = ni + ss[1], nj + ss[2]
							ok = ok and oi >= 0 and oj >= 0 and oi < G and oj < G and not joined[keyOf(oi, oj)]
						end
					end
					if ok then
						table.insert(options[nk], o)
					end
				end
				if #options[nk] == 0 then
					dead = true
				end
				-- (And its neighbours can't open onto it any more.)
				for _, so in SIDES do
					if so ~= OPP[sd] then
						local ss = STEP[so]
						local ok = keyOf(ni + ss[1], nj + ss[2])
						if joined[ok] then
							keep(ok, function(o)
								return not o.doors[OPP[so]]
							end)
						end
					end
				end
			end
			-- (No two of the long halls or pillared rings in a row.)
			if t.once then
				keep(nk, function(o)
					return not o.once
				end)
			end
		end
		-- (Nor three halls in a row on the way through.)
		local q = step[key]
		if q and t.kind == "hall" then
			local function hallAt(at: number): boolean
				local c = ask.path[at]
				local o = c and taken[keyOf(c[1], c[2])]
				return o ~= nil and o.kind == "hall"
			end
			for _, d in { -1, 1 } do
				local near: { number } = if hallAt(q + d) then { q + 2 * d, q - d } elseif hallAt(q + 2 * d) then { q + d } else {}
				for _, at in near do
					local c = ask.path[at]
					if c then
						keep(keyOf(c[1], c[2]), function(o)
							return o.kind ~= "hall"
						end)
					end
				end
			end
		end
	end

	while not dead do
		-- The counts, held over every cell still open to choice.
		local spare = ask.ends - ends - offers -- (ways off still to open)
		local roomsLeft = ask.rooms - rooms
		if spare < 0 or roomsLeft < 0 or roomsLeft > onWay then
			return nil
		end
		local best: { number }, least = {}, math.huge
		local cells = {}
		for key in options do
			if not taken[key] then
				table.insert(cells, key)
			end
		end
		if #cells == 0 then
			break
		end
		table.sort(cells) -- (the same order everywhere)
		for _, key in cells do
			if step[key] then
				local q = step[key]
				local base = if q == 1 or q == #ask.path then 1 else 2
				keep(key, function(o)
					return not (roomsLeft == 0 and o.kind == "room") and not (roomsLeft == onWay and o.kind == "hall") and o.ways - base <= spare
				end)
			else
				local lastEnd = offers + spare == 1
				keep(key, function(o)
					if o.ways == 1 then
						return if o.kind == "loot" then loot < ask.loot else not (lastEnd and loot == 0)
					end
					return side < ask.side and o.ways - 2 <= spare
				end)
			end
			if dead then
				return nil
			end
			local count = #options[key]
			if count < least then
				best, least = { key }, count
			elseif count == least then
				table.insert(best, key)
			end
		end
		local key = best[math.floor(rng() * #best) + 1]
		local list = options[key]
		local total = 0
		for _, t in list do
			total += t.weight
		end
		local r = rng() * total
		local pick = list[#list]
		for _, t in list do
			r -= t.weight
			if r < 0 then
				pick = t
				break
			end
		end
		take(key, pick)
	end
	if dead or ends ~= ask.ends or rooms ~= ask.rooms or loot < 1 then
		return nil
	end
	return taken
end

-- A walk over the grid that never crosses itself, `long` cells of it, turning more often than not
-- (its last `straight` cells in a line).
function Maze.walk(rng: () -> number, G: number, long: number, straight: number): { { number } }?
	local used: { [number]: boolean } = {}
	local i, j = math.floor(rng() * G), math.floor(rng() * G)
	local path = { { i, j } }
	used[i * 100 + j] = true
	local last: string? = nil
	while #path < long do
		local opts: { { side: string, weight: number } }, total = {}, 0
		local line = straight > 0 and #path + 1 > long - straight + 1
		for _, sd in SIDES do
			local s = STEP[sd]
			local ni, nj = i + s[1], j + s[2]
			if ni >= 0 and nj >= 0 and ni < G and nj < G and not used[ni * 100 + nj] and not (line and last and sd ~= last) then
				local w = if sd == last then 1 else 1.5
				table.insert(opts, { side = sd, weight = w })
				total += w
			end
		end
		if #opts == 0 then
			return nil
		end
		local r = rng() * total
		local sd = opts[#opts].side
		for _, o in opts do
			r -= o.weight
			if r < 0 then
				sd = o.side
				break
			end
		end
		local s = STEP[sd]
		i, j = i + s[1], j + s[2]
		used[i * 100 + j] = true
		table.insert(path, { i, j })
		last = sd
	end
	return path
end

-- A plan: { path, tiles = { [i * 100 + j] = tile } }. make(): the way through and what's asked of it
-- (a fresh walk for each go). Nearly always there within a few goes.
Maze.GOES = 1000
function Maze.plan(rng: () -> number, G: number, make: () -> Ask?): ({ path: { { number } }, tiles: { [number]: Tile } }?, number)
	for go = 1, Maze.GOES do
		local ask = make()
		local tiles = ask and try(rng, G, ask)
		if ask and tiles then
			return { path = ask.path, tiles = tiles }, go
		end
	end
	return nil, Maze.GOES
end

return Maze
