--!strict
-- The parts Blackgull Prison is put together from (shared/PrisonPlaces): brick walls with barred
-- windows, slate roofs, guard towers, razor wire, lamps, painted boards. Pieces in shared/FarmProps'
-- shape, in whatever frame they're asked for. Plain arithmetic, so the tests can use it.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Props = shared("IslandKit")

local Kit = {}

type Piece = { [string]: any }
type Out = { Piece }
type Extra = { [string]: any }

local WindowRooms = shared("WindowRooms")
local box, post, rod, span, hash = Props.box, Props.post, Props.rod, Props.span, Props.hash
local HALF_PI = math.pi / 2

Kit.BRICK = "#8b7468" -- the cell block's
Kit.STONE = "#878e95" -- the wall's and the towers'
Kit.GREYBRICK = "#7c868c"
Kit.TAN = "#94887a"
Kit.CAP = "#949ca3"
Kit.SLATE = "#3b4753"
Kit.IRON = "#2a323b"
Kit.STEEL = "#8f9aa6"
Kit.RUST = "#7a4b35"
Kit.GLASS = "#101a24"
Kit.LIT = "#ffcb6e"
Kit.CREAM = "#f4ead0"

-- A wall's own frame on a building hw by hd (half widths) about (u, v): a along the wall seen from
-- outside (right is +), y up, o out from its face. side: "s" (+v), "n", "e" (+u), "w".
export type Put = (n: string, shape: string, a: number, y: number, o: number, w: number, h: number, d: number, c: string, m: string?, e: Extra?) -> Piece
local TURN = { s = 0, n = math.pi, e = HALF_PI, w = -HALF_PI }
function Kit.face(out: Out, u: number, v: number, hw: number, hd: number, side: string): (Put, number, number)
	local turn = (TURN :: any)[side]
	local c, s = math.cos(turn), math.sin(turn)
	local deep = if side == "s" or side == "n" then hd else hw
	local wide = if side == "s" or side == "n" then hw * 2 else hd * 2
	return function(n: string, shape: string, a: number, y: number, o: number, w: number, h: number, d: number, col: string, m: string?, e: Extra?): Piece
		local r = deep + o
		local p = box(out, n, shape, u + a * c + r * s, y, v - a * s + r * c, w, h, d, col, m, e)
		p.ry = turn + (p.ry or 0)
		return p
	end, wide, turn
end

-- Lettering lying on a wall's face, facing out.
function Kit.words(put: Put, text: string, a: number, y: number, o: number, w: number, h: number, c: string?, e: Extra?): Piece
	local x: Extra = { lod = "both", t = 1, text = text, tc = c or Kit.CREAM, ts = "#1b222a", ry = math.pi }
	for k, q in e or {} do
		x[k] = q
	end
	return put("Lettering", "Block", a, y, o, w, h, 0.1, "#1b222a", "SmoothPlastic", x)
end

-- A painted board with a frame, its words on it, facing out of a wall (or standing on posts).
function Kit.board(put: Put, text: string, a: number, y: number, o: number, w: number, h: number, c: string, tc: string)
	put("BoardFrame", "Block", a, y, o - 0.12, w + 0.7, h + 0.7, 0.3, Kit.IRON, "Metal", { lod = "both" })
	put("Board", "Block", a, y, o + 0.06, w, h, 0.24, c, "Metal", { lod = "both", text = text, tc = tc, ts = "none", ry = math.pi, pad = 0.12 })
	-- (A small board has no room for bolts beside its words.)
	for _, s in if h < 2.6 then {} else { -1, 1 } do
		for _, q in { -1, 1 } do
			put("BoardBolt", "Ball", a + s * (w / 2 - 0.45), y + q * (h / 2 - 0.45), o + 0.2, 0.32, 0.32, 0.32, Kit.STEEL, "Metal", { lod = "fine" })
		end
	end
end

-- What's behind a window. From afar it's a flat pane, lit or dark, on a solid wall; close by the wall's
-- cut through (Kit.pierced) and it's clear glass you see the room beyond through, or a blind that's down.
-- (Not "Glass": Roblox draws nothing see-through behind that.)
function Kit.pane(put: Put, a: number, y: number, w: number, h: number, lit: boolean, look: string, seed: number)
	put("WindowReveal", "Block", a, y, 0.02, w + 0.9, h + 0.9, 0.3, "#5c564f", "Concrete", { lod = "mid" })
	put("WindowPane", "Block", a, y, 0.1, w, h, 0.3, if lit then Kit.LIT else Kit.GLASS, if lit then "Neon" else "SmoothPlastic", { lod = "mid" })
	if look == "blind" then
		local c = if lit then "#d9b36a" else "#a39c88"
		put("WindowBlind", "Block", a, y, -1.2, w, h, 0.2, c, "Fabric", { lod = "near", solid = true })
		for k = 1, math.floor(h / 0.9) - 1 do
			put("BlindSlat", "Block", a, y - h / 2 + k * 0.9, -1.06, w, 0.12, 0.14, if lit then "#b98f4c" else "#857f6e", "Fabric", { lod = "near" })
		end
		put("BlindCord", "Block", a + w * 0.36, y + h * 0.1, -0.98, 0.1, h * 0.8, 0.1, Kit.CREAM, "Fabric", { lod = "near" })
	else
		put("WindowPane", "Block", a, y, -1, w, h, 0.16, if hash(seed, 8) < 0.5 then "#a9c0cc" else "#9db4bd", "SmoothPlastic", { lod = "near", t = 0.78, solid = true })
		if hash(seed, 9) < 0.3 then
			-- (A streak of old weather across it.)
			put("PaneStreak", "Block", a - w * 0.14, y, -0.9, 0.5, h * 0.8, 0.04, "#d6e2e6", "SmoothPlastic", { lod = "near", t = 0.86 }).rz = 0.35
		end
	end
end

-- The solid rectangles of [a0, a1] x [y0, y1] round the holes in it ({ a0, a1, y0, y1 }; those outside
-- it don't count).
function Kit.cut(a0: number, a1: number, y0: number, y1: number, holes: { { number } }): { { number } }
	local inside = {}
	for _, h in holes do
		-- (Turned on its side: in rows, not columns, so the brickwork's joins fall behind sills and lintels.)
		local q = { math.max(h[3], y0), math.min(h[4], y1), math.max(h[1], a0), math.min(h[2], a1) }
		if q[2] - q[1] > 0.01 and q[4] - q[3] > 0.01 then
			table.insert(inside, q)
		end
	end
	local out = {}
	for _, r in if a1 > a0 then WindowRooms.around(y0, y1, a0, a1, inside) else {} do
		table.insert(out, { r[3], r[4], r[1], r[2] })
	end
	return out
end

-- A wall's face with holes through it ({ a0, a1, y0, y1 }), T thick: whole from afar (`shut` holes only,
-- its doorways), cut close by.
function Kit.pierced(put: Put, a0: number, a1: number, y0: number, y1: number, T: number, c: string, m: string, shut: { { number } }, open: { { number } })
	local all = table.clone(shut)
	table.move(open, 1, #open, #all + 1, all)
	for lod, holes in { mid = shut, near = all } do
		for _, r in Kit.cut(a0, a1, y0, y1, holes) do
			put("Wall", "Block", (r[1] + r[2]) / 2, (r[3] + r[4]) / 2, -T / 2, r[2] - r[1], r[4] - r[3], T, c, m, { lod = lod, solid = true })
		end
	end
end

-- A barred window's outside: bars, a stone sill and lintel. (Its pane is Kit.pane's.)
function Kit.window(put: Put, a: number, y: number, w: number, h: number, seed: number)
	local n = math.max(2, math.floor(w / 1.3))
	for i = 1, n do
		put("WindowBar", "Block", a - w / 2 + w * i / (n + 1), y, 0.5, 0.34, h, 0.3, Kit.IRON, "Metal", { lod = "fine" })
	end
	put("WindowRail", "Block", a, y + h * 0.18, 0.46, w, 0.3, 0.26, Kit.IRON, "Metal", { lod = "fine" })
	put("WindowSill", "Block", a, y - h / 2 - 0.4, 0.4, w + 1.7, 0.7, 1.3, Kit.CAP, "Concrete", { lod = "near" })
	put("WindowLintel", "Block", a, y + h / 2 + 0.55, 0.2, w + 1.9, 1, 0.8, Kit.CAP, "Concrete", { lod = "near" })
	if hash(seed, 3) < 0.35 then
		-- (Rust run down from the bars.)
		put("RustRun", "Block", a + (hash(seed, 4) - 0.5) * w * 0.7, y - h / 2 - 2.6, 0.06, 0.36, 2.8, 0.06, "#6d5344", "SmoothPlastic", { lod = "fine", t = 0.5 })
	end
end

-- A drainpipe down a wall, its brackets and shoe.
function Kit.pipe(put: Put, a: number, y0: number, y1: number)
	put("DrainPipe", "Block", a, (y0 + y1) / 2, 0.5, 0.9, y1 - y0, 0.9, Kit.IRON, "Metal", { lod = "near" })
	for y = y0 + 4, y1 - 2, 9 do
		put("PipeBracket", "Block", a, y, 0.35, 1.7, 0.5, 0.9, Kit.STEEL, "Metal", { lod = "fine" })
	end
	put("PipeHopper", "Block", a, y1, 0.9, 2, 1.6, 1.8, Kit.IRON, "Metal", { lod = "near" })
	put("PipeShoe", "Block", a, y0 + 0.5, 1.1, 0.9, 0.8, 1.8, Kit.IRON, "Metal", { lod = "near" })
end

export type Spot = { a: number, y: number, floor: number, k: number, w: number, h: number }
export type Shell = {
	u: number, v: number, w: number, d: number, y: number, h: number,
	c: string, m: string?, floors: number, first: number?, step: number, win: { number }, lit: number, seed: number, bay: number?,
	doors: { { side: string, a: number, w: number, h: number } }?, plain: boolean?,
	at: { [string]: { Spot } }?, -- its windows on a side, where they aren't in even bays
	look: ((side: string, u: number, v: number, floor: number) -> string)?, -- what's behind each: "open" or "blind"
	glow: string?, -- only windows with this behind them are ever lit
	band: { y: number, h: number, inset: number }?, -- one long window round it
}

-- Where a shell's windows are on one of its sides, floor by floor (none over its doorways).
function Kit.windowSpots(b: Shell, side: string): { Spot }
	if b.at and b.at[side] then
		return b.at[side]
	end
	local out = {}
	local wide = if side == "s" or side == "n" then b.w else b.d
	local n = math.max(1, math.floor((wide - 8) / (b.bay or 13)))
	for f = 0, b.floors - 1 do
		for k = 1, n do
			local a = (k - (n + 1) / 2) * (wide - 8) / n
			local y = b.y + (b.first or 8) + f * b.step
			local clear = true
			for _, d in b.doors or {} do
				if d.side == side and math.abs(a - d.a) < d.w / 2 + b.win[1] / 2 + 2.4 and y - b.win[2] / 2 < b.y + d.h + 6 then
					clear = false
				end
			end
			if clear then
				table.insert(out, { a = a, y = y, floor = f, k = k, w = b.win[1], h = b.win[2] })
			end
		end
	end
	return out
end

-- A place `a` along a side's wall, in the island's frame.
local function spotAt(b: Shell, side: string, a: number): (number, number)
	if side == "s" then
		return b.u + a, b.v + b.d / 2
	elseif side == "n" then
		return b.u - a, b.v - b.d / 2
	elseif side == "e" then
		return b.u + b.w / 2, b.v - a
	end
	return b.u - b.w / 2, b.v + a
end
local function lookOf(b: Shell, side: string, q: Spot): string
	local u, v = spotAt(b, side, q.a)
	return if b.look then b.look(side, u, v, q.floor) else "open"
end
-- The holes its open windows make in the lining of a room inside, along the island's own u or v:
-- { from, to, y0, y1 } for each side.
function Kit.holes(b: Shell): { [string]: { { number } } }
	local out = {}
	for _, side in { "s", "n", "e", "w" } do
		local list = {}
		for _, q in Kit.windowSpots(b, side) do
			if lookOf(b, side, q) == "open" then
				local u, v = spotAt(b, side, q.a)
				local at = if side == "s" or side == "n" then u else v
				table.insert(list, { at - q.w / 2, at + q.w / 2, q.y - q.h / 2, q.y + q.h / 2 })
			end
		end
		out[side] = list
	end
	return out
end
Kit.lookOf = lookOf

-- A shell's four walls and what's in their windows: a spot of its own, so that they're cut through only
-- while the rooms inside are there to be seen.
function Kit.walls(out: Out, b: Shell)
	local T = 2
	for i, side in { "s", "n", "e", "w" } do
		local put, wide = Kit.face(out, b.u, b.v, b.w / 2, b.d / 2, side)
		local shut, open = {}, {}
		for _, d in b.doors or {} do
			if d.side == side then
				table.insert(shut, { d.a - d.w / 2, d.a + d.w / 2, b.y - 3, b.y + d.h })
			end
		end
		for _, q in Kit.windowSpots(b, side) do
			local seed = b.seed * 97 + i * 31 + q.floor * 13 + q.k
			table.insert(open, { q.a - q.w / 2, q.a + q.w / 2, q.y - q.h / 2, q.y + q.h / 2 })
			local look = lookOf(b, side, q)
			-- (glow = "blind": only its drawn blinds glow, so no window goes dark as you come up to it.)
			local lit = hash(seed, 1) < b.lit and (b.glow == nil or b.glow == look)
			Kit.pane(put, q.a, q.y, q.w, q.h, lit, look, seed)
		end
		local band = b.band
		if band then
			local w = wide - band.inset
			table.insert(open, { -w / 2, w / 2, band.y - band.h / 2, band.y + band.h / 2 })
			put("BandPane", "Block", 0, band.y, 0.3, w, band.h, 0.6, "#a8e6d8", "Neon", { lod = "mid", t = 0.12 })
			put("BandPane", "Block", 0, band.y, -0.6, w, band.h, 0.2, "#a8d6cc", "SmoothPlastic", { lod = "near", t = 0.8, solid = true })
		end
		local half = wide / 2 - (if side == "e" or side == "w" then T else 0)
		Kit.pierced(put, -half, half, b.y - 3, b.y + b.h, T, b.c, b.m or "Brick", shut, open)
	end
end

-- What's on a building's shell (its walls are Kit.walls'; its doorways are left open for what's hung in
-- them): plinth, string courses, corner stones, windows, a cornice. Its roof is added apart.
function Kit.shell(out: Out, b: Shell)
	local hw, hd = b.w / 2, b.d / 2
	for i, side in { "s", "n", "e", "w" } do
		local put, wide = Kit.face(out, b.u, b.v, hw, hd, side)
		local cuts = {}
		for _, d in b.doors or {} do
			if d.side == side then
				table.insert(cuts, d)
			end
		end
		table.sort(cuts, function(p, q)
			return p.a < q.a
		end)
		-- Its plinth (left out at the doorways), courses and cornice.
		local pf = -wide / 2 - 0.5
		for k = 1, #cuts + 1 do
			local d = cuts[k]
			local to = if d then d.a - d.w / 2 - 1.4 else wide / 2 + 0.5
			if to > pf then
				put("Plinth", "Block", (pf + to) / 2, b.y + 0.6, 0.25, to - pf, 4.2, 0.5, "#6f777e", "Concrete", { lod = "near" })
				put("PlinthCap", "Block", (pf + to) / 2, b.y + 2.85, 0.35, to - pf, 0.4, 0.8, Kit.CAP, "Concrete", { lod = "near" })
			end
			if d then
				pf = d.a + d.w / 2 + 1.4
			end
		end
		put("Cornice", "Block", 0, b.y + b.h - 0.5, 0.5, wide + 1.8, 1.5, 1.2, Kit.CAP, "Concrete", { lod = "both" })
		put("CorniceStep", "Block", 0, b.y + b.h - 1.7, 0.25, wide + 0.9, 0.9, 0.7, Kit.CAP, "Concrete", { lod = "near" })
		for f = 1, b.floors - 1 do
			put("Course", "Block", 0, b.y + (b.first or 8) + f * b.step - b.win[2] / 2 - 2.6, 0.12, wide + 0.3, 0.7, 0.5, Kit.CAP, "Concrete", { lod = "near" })
		end
		for _, e in { -1, 1 } do
			for k = 0, math.floor((b.h - 6) / 4.4) do
				put("CornerStone", "Block", e * (wide / 2 - (if k % 2 == 0 then 1.5 else 1.05) + 0.15), b.y + 5.4 + k * 4.4, 0.1, if k % 2 == 0 then 3.2 else 2.3, 2.2, 0.36, Kit.CAP, "Concrete", { lod = "near" })
			end
		end
		for _, q in Kit.windowSpots(b, side) do
			local seed = b.seed * 97 + i * 31 + q.floor * 13 + q.k
			Kit.window(put, q.a, q.y, q.w, q.h, seed)
		end
		if not b.plain then
			Kit.pipe(put, wide / 2 - 4.6, b.y, b.y + b.h - 2.6)
		end
	end
end

-- A solid block w by d about (u, v), y0 to y1, with rooms in it: { y0, y1, wins = { side -> spots } }, lowest
-- first. Whole from afar; close by, walls round each room, cut through at its windows.
function Kit.hollow(out: Out, u: number, v: number, w: number, d: number, y0: number, y1: number, c: string, rooms: { { y0: number, y1: number, wins: { [string]: { Spot } } } }, seed: number, lit: boolean, m: string?)
	local T = 2
	box(out, "Wall", "Block", u, (y0 + y1) / 2, v, w, y1 - y0, d, c, m or "Brick", { lod = "mid", solid = true })
	local from = y0
	for i = 1, #rooms + 1 do
		local r = rooms[i]
		local to = if r then r.y0 else y1
		box(out, "Wall", "Block", u, (from + to) / 2, v, w, to - from, d, c, m or "Brick", { lod = "near", solid = true })
		if not r then
			break
		end
		from = r.y1
		for k, side in { "s", "n", "e", "w" } do
			local put, wide = Kit.face(out, u, v, w / 2, d / 2, side)
			local open = {}
			for _, q in r.wins[side] or {} do
				table.insert(open, { q.a - q.w / 2, q.a + q.w / 2, q.y - q.h / 2, q.y + q.h / 2 })
				Kit.pane(put, q.a, q.y, q.w, q.h, lit, "open", seed + k * 7 + q.k)
			end
			local half = wide / 2 - (if side == "e" or side == "w" then T else 0)
			for _, h in Kit.cut(-half, half, r.y0, r.y1, open) do
				put("Wall", "Block", (h[1] + h[2]) / 2, (h[3] + h[4]) / 2, -T / 2, h[2] - h[1], h[4] - h[3], T, c, m or "Brick", { lod = "near", solid = true })
			end
		end
	end
end

-- A flat roof with a parapet, and the things that stand on roofs.
function Kit.flatRoof(out: Out, u: number, v: number, w: number, d: number, y: number, seed: number)
	box(out, "Roof", "Block", u, y - 0.64, v, w - 1, 1.2, d - 1, "#4c555e", "Slate", { lod = "both", solid = true })
	for _, side in { "s", "n", "e", "w" } do
		local put, wide = Kit.face(out, u, v, w / 2, d / 2, side)
		put("Parapet", "Block", 0, y + 1.2, -0.7, if side == "s" or side == "n" then wide else wide - 2.8, 2.6, 1.4, Kit.STONE, "Brick", { lod = "both" })
		put("ParapetCap", "Block", 0, y + 2.7, -0.7, if side == "s" or side == "n" then wide + 0.8 else wide - 3.6, 0.5, 2.2, Kit.CAP, "Concrete", { lod = "near" })
	end
	for i = 0, 2 do
		local a, b = u + (hash(seed, i) - 0.5) * w * 0.6, v + (hash(seed, i + 9) - 0.5) * d * 0.5
		if i == 0 then
			box(out, "RoofTank", "Block", a, y + 3, b, 9, 5, 7, "#6e7a83", "Metal", { lod = "both" })
			box(out, "TankLid", "Block", a, y + 5.7, b, 9.6, 0.5, 7.6, Kit.IRON, "Metal", { lod = "near" })
			for _, s in { -1, 1 } do
				box(out, "TankBand", "Block", a + s * 2.6, y + 3, b, 0.5, 5.1, 7.3, Kit.IRON, "Metal", { lod = "near" })
			end
			rod(out, "TankPipe", { a + 4.6, y + 1.2, b }, { a + 8, y + 1.2, b }, 0.7, Kit.STEEL, "Metal", { lod = "near" })
			rod(out, "TankPipe", { a + 8, y + 1.5, b }, { a + 8, y - 0.2, b }, 0.7, Kit.STEEL, "Metal", { lod = "near" })
		else
			post(out, "VentPipe", a, y, b, 4.4, 1.7, Kit.STEEL, "Metal", { lod = "near" })
			post(out, "VentCowl", a, y + 4.2, b, 1.2, 2.9, Kit.IRON, "Metal", { lod = "near" })
			box(out, "VentCap", "Egg", a, y + 5.5, b, 2.9, 1.2, 2.9, Kit.IRON, "Metal", { lod = "fine" })
		end
	end
	for i = 0, 1 do
		-- (Pools of rainwater and moss in its corners.)
		box(out, "RoofMoss", "Cylinder", u + (i - 0.5) * w * 0.7, y + 0.04, v - (i - 0.5) * d * 0.6, 0.12, 9, 7, "#4f5e48", "Grass", { lod = "near", rz = HALF_PI })
	end
end

-- A pitched slate roof, its ridge along u: slopes with lines of slates, ridge tiles, gable ends,
-- skylights on the +v side, chimneys.
function Kit.gable(out: Out, u: number, v: number, w: number, d: number, y: number, rise: number, wall: string, lights: number, chimneys: { number })
	local over = 2.4
	local half = d / 2 + over
	local len = math.sqrt(half * half + rise * rise)
	local tilt = math.atan2(rise, half)
	for _, s in { -1, 1 } do
		local p = box(out, "SlateRoof", "Block", u, y + rise / 2, v + s * half / 2, w + 3.4, 1, len, Kit.SLATE, "Slate", { lod = "both", solid = true })
		p.rx = s * tilt
		local rows = math.floor(len / 5)
		for k = 1, rows - 1 do
			local t = k / rows
			local q = box(out, "SlateRow", "Block", u, y + rise * (1 - t) + 0.62, v + s * half * t, w + 3.5, 0.3, 0.55, "#2f3a45", "Slate", { lod = "near" })
			q.rx = s * tilt
		end
		box(out, "Gutter", "Block", u, y - 0.15, v + s * (half + 0.4), w + 3.5, 0.9, 1, Kit.IRON, "Metal", { lod = "near" })
	end
	box(out, "RidgeTile", "Block", u, y + rise + 0.55, v, w + 3.8, 0.9, 1.9, Kit.IRON, "Slate", { lod = "both" })
	-- The gables, in courses that step in with the slope.
	local steps = 8
	for _, e in { -1, 1 } do
		for k = 0, steps - 1 do
			local wide = d * (1 - (k + 0.5) / steps)
			box(out, "Gable", "Block", u + e * (w / 2 - 1), y + rise * (k + 0.5) / steps + 0.03, v, 2, rise / steps + 0.05, wide, wall, "Brick", { lod = "both" })
		end
		for _, s in { -1, 1 } do
			local g = box(out, "Barge", "Block", u + e * (w / 2 + 1.5), y + rise / 2 - 0.1, v + s * half / 2, 0.6, 1.5, len, Kit.CAP, "Concrete", { lod = "near" })
			g.rx = s * tilt
		end
		box(out, "GableVent", "Cylinder", u + e * (w / 2 + 0.05), y + rise * 0.42, v, 0.5, 5, 5, Kit.IRON, "Metal", { lod = "near" })
		box(out, "GableVentRing", "Cylinder", u + e * (w / 2 + 0.02), y + rise * 0.42, v, 0.4, 6.2, 6.2, Kit.CAP, "Concrete", { lod = "near" })
	end
	for k = 1, lights do
		local a = (k - (lights + 1) / 2) * w / lights
		for _, q in { { "SkylightFrame", 8.4, 0.5, 6.6, Kit.IRON, "Metal", 0.6 }, { "Skylight", 7.4, 0.5, 5.6, "#ffd68c", "Neon", 0.75 } } do
			local p = box(out, q[1] :: string, "Block", u + a, y + rise * 0.55 + (q[7] :: number) / math.cos(tilt), v + half * 0.45, q[2] :: number, q[3] :: number, q[4] :: number, q[5] :: string, q[6] :: string, { lod = "both" })
			p.rx = tilt
		end
		local bar = box(out, "SkylightBar", "Block", u + a, y + rise * 0.55 + 1.05 / math.cos(tilt), v + half * 0.45, 0.4, 0.3, 5.8, Kit.IRON, "Metal", { lod = "near" })
		bar.rx = tilt
	end
	for i, a in chimneys do
		box(out, "Chimney", "Block", u + a, y + rise + 2, v - 4, 5, 12, 4, wall, "Brick", { lod = "both" })
		box(out, "ChimneyCap", "Block", u + a, y + rise + 8.2, v - 4, 6.2, 0.9, 5.2, Kit.CAP, "Concrete", { lod = "both" })
		for _, s in { -1.2, 1.2 } do
			post(out, "ChimneyPot", u + a + s, y + rise + 8.6, v - 4, 2.6, 1.4, "#9a5a42", "Concrete", { lod = "near" })
		end
		if i == 1 then
			box(out, "Weathervane", "Block", u + a, y + rise + 12.65, v - 4, 0.25, 8.1, 0.25, Kit.IRON, "Metal", { lod = "near" })
			box(out, "VaneArrow", "Block", u + a, y + rise + 15.6, v - 4, 5, 0.3, 0.3, Kit.IRON, "Metal", { lod = "mid", ry = 0.5 })
			box(out, "VaneGull", "Egg", u + a, y + rise + 17.3, v - 4, 3, 1.1, 0.8, Kit.IRON, "Metal", { lod = "mid", ry = 0.5 })
		end
	end
end

-- A pair of heavy doors in a doorway on a wall: frame, leaves with iron straps and studs, a lamp over.
-- (open: its leaves stand back against the walls inside.)
function Kit.doors(put: Put, a: number, y: number, w: number, h: number, c: string, n: string?, open: boolean?)
	for _, s in { -1, 1 } do
		put("DoorPost", "Block", a + s * (w / 2 + 0.7), y + h / 2, 0.1, 1.6, h, 2.6, Kit.CAP, "Concrete", { lod = "both" })
		local leaf = w / 2 - 0.15
		if open then
			put(n or "DoorLeaf", "Block", a + s * (w / 2 - 0.35), y + h / 2, -2.05 - leaf / 2, 0.7, h, leaf, c, "WoodPlanks", { lod = "both" })
			for k = 0, 2 do
				put("DoorStrap", "Block", a + s * (w / 2 - 0.78), y + 1.8 + k * (h - 3.6) / 2, -2 - leaf / 2, 0.2, 0.8, leaf - 0.4, Kit.IRON, "Metal", { lod = "near" })
			end
			put("DoorRing", "Cylinder", a + s * (w / 2 - 0.9), y + h * 0.42, -1.2 - leaf, 0.3, 1.5, 1.5, Kit.STEEL, "Metal", { lod = "near" })
			continue
		end
		put(n or "DoorLeaf", "Block", a + s * (leaf / 2 + 0.08), y + h / 2, -0.7, leaf, h, 0.9, c, "WoodPlanks", { lod = "both", solid = true })
		for k = 0, 2 do
			put("DoorStrap", "Block", a + s * (leaf / 2 + 0.3), y + 1.8 + k * (h - 3.6) / 2, -0.18, leaf - 0.6, 0.8, 0.25, Kit.IRON, "Metal", { lod = "near" })
			for q = 0, 3 do
				put("DoorStud", "Ball", a + s * (1 + q * (leaf - 1.6) / 3), y + 1.8 + k * (h - 3.6) / 2, -0.02, 0.36, 0.36, 0.36, Kit.STEEL, "Metal", { lod = "fine" })
			end
		end
		put("DoorRing", "Cylinder", a + s * 1.1, y + h * 0.42, 0, 0.3, 1.5, 1.5, Kit.STEEL, "Metal", { lod = "near", ry = HALF_PI })
	end
	put("DoorHead", "Block", a, y + h + 0.86, 0.2, w + 4.4, 1.8, 2.8, Kit.CAP, "Concrete", { lod = "both" })
	put("DoorStep", "Block", a, y + 0.2, 1.4, w + 3, 0.5, 3, Kit.CAP, "Concrete", { lod = "near", solid = true })
end

-- A lamp on a bracket over a door.
function Kit.wallLamp(put: Put, a: number, y: number)
	put("LampArm", "Block", a, y + 0.9, 1.3, 0.3, 0.3, 2.8, Kit.IRON, "Metal", { lod = "near" })
	put("LampShade", "Cylinder", a, y + 0.4, 2.6, 0.7, 2.6, 2.6, "#2f5f50", "Metal", { lod = "near", rz = HALF_PI })
	put("LampBulb", "Ball", a, y - 0.1, 2.6, 1, 1, 1, "#fff1cf", "Neon", { lod = "both", light = { range = 26, brightness = 1.1, colour = "#ffcf8a" } })
end

-- A yard lamp on its post.
function Kit.lamp(out: Out, u: number, y: number, v: number, turn: number)
	post(out, "LampPost", u, y, v, 19, 0.8, Kit.IRON, "Metal", { lod = "both", solid = true })
	post(out, "LampFoot", u, y, v, 1.6, 2, Kit.IRON, "Metal", { lod = "near" })
	local a, b = math.sin(turn), math.cos(turn)
	rod(out, "LampArm", { u, y + 18.4, v }, { u + a * 4, y + 19.4, v + b * 4 }, 0.4, Kit.IRON, "Metal", { lod = "near" })
	post(out, "LampShade", u + a * 4, y + 18.5, v + b * 4, 0.8, 3.2, "#2f5f50", "Metal", { lod = "near" })
	box(out, "LampBulb", "Ball", u + a * 4, y + 18.2, v + b * 4, 1.3, 1.3, 1.3, "#fff1cf", "Neon", { lod = "both", light = { range = 44, brightness = 1.2, colour = "#ffcf8a" } })
end

-- Coils of razor wire along the top of a wall from a to b (u, y, v).
function Kit.wire(out: Out, a: { number }, b: { number })
	local du, dv = b[1] - a[1], b[3] - a[3]
	local len = math.sqrt(du * du + dv * dv)
	local n = math.max(1, math.floor(len / 5.5))
	local turn = math.atan2(du, dv)
	local ca, sa = math.cos(turn), math.sin(turn)
	-- (Two strands the whole way; the coil between them, three rods a turn, up close.)
	for _, q in { { -1, 0.5 }, { 1, 0.5 }, { 0, 2.6 } } do
		rod(out, "WireStrand", { a[1] + ca * q[1], a[2] + q[2], a[3] - sa * q[1] }, { b[1] + ca * q[1], b[2] + q[2], b[3] - sa * q[1] }, 0.16, Kit.STEEL, "Metal", { lod = "near" })
	end
	local step = len / n
	for i = 0, n - 1 do
		local u, y, v = a[1] + du * i / n, a[2] + 1.4, a[3] + dv * i / n
		for k = 0, 2 do
			local q0, q1 = k / 3 * math.pi * 2, (k + 1) / 3 * math.pi * 2
			local s0, s1 = math.cos(q0) * 1.5, math.cos(q1) * 1.5
			local o0, o1 = step * k / 3, step * (k + 1) / 3
			rod(out, "RazorWire", { u + ca * s0 + sa * o0, y + math.sin(q0) * 1.5, v - sa * s0 + ca * o0 }, { u + ca * s1 + sa * o1, y + math.sin(q1) * 1.5, v - sa * s1 + ca * o1 }, 0.18, Kit.STEEL, "Metal", { lod = "fine" })
		end
		if i % 4 == 0 then
			post(out, "WirePost", u, y - 1.8, v, 3.4, 0.3, Kit.IRON, "Metal", { lod = "near" })
		end
	end
end

-- A guard tower standing at (u, y, v): stone shaft, balcony, lamp room, pyramid roof, ladder on its
-- `face` side. Its searchlight is client/Blackgull's (it turns).
Kit.TOWER_H = 66
-- What's in a guard tower's lamp room: a stove, a stool, a desk with the log, the telephone and a
-- lamp left burning, a coat on its hook, field glasses.
function Kit.lookout(out: Out, u: number, y: number, v: number, seed: number)
	local e = { lod = "near" }
	box(out, "LookoutFloor", "Block", u, y + 0.1, v, 12, 0.2, 12, "#6f5136", "WoodPlanks", e)
	box(out, "LookoutCeiling", "Block", u, y + 9.6, v, 12.4, 0.3, 12.4, "#54483a", "WoodPlanks", e)
	local s = if seed % 2 == 0 then 1 else -1
	box(out, "LookoutDesk", "Block", u + s * 3.6, y + 3.4, v, 2.8, 0.3, 7, "#8a6440", "Wood", e)
	for _, q in { -3, 3 } do
		box(out, "LookoutLeg", "Block", u + s * 3.6, y + 1.7, v + q, 2.4, 3.2, 0.3, "#5f452e", "Wood", e)
	end
	box(out, "LookoutLog", "Block", u + s * 3.4, y + 3.62, v + 1.6, 1.5, 0.14, 2.1, "#c4b793", "SmoothPlastic", { lod = "near", ry = 0.2 })
	box(out, "LookoutPhone", "Block", u + s * 3.8, y + 3.9, v - 1, 1, 0.7, 0.9, "#1d2530", "SmoothPlastic", e)
	box(out, "LookoutHandset", "Block", u + s * 3.8, y + 4.4, v - 1, 0.36, 0.3, 1.7, "#1d2530", "SmoothPlastic", e)
	rod(out, "LookoutCord", { u, y + 9.5, v }, { u, y + 7.9, v }, 0.14, Kit.IRON, "Metal", e)
	post(out, "LookoutShade", u, y + 7.2, v, 0.7, 2.6, "#2f5f50", "Metal", e)
	box(out, "LookoutBulb", "Ball", u, y + 7.1, v, 1, 1, 1, "#ffe2a8", "Neon", { lod = "near", light = { colour = "#ffd79a", range = 16, brightness = 0.8 } })
	post(out, "LookoutStove", u - s * 3.8, y + 0.2, v - 3.4, 3.4, 2.1, Kit.IRON, "Metal", e)
	post(out, "LookoutFlue", u - s * 3.8, y + 3.6, v - 3.4, 6, 0.6, Kit.IRON, "Metal", e)
	post(out, "LookoutStool", u + s * 0.9, y + 1.9, v + 0.6, 0.3, 1.7, "#8a6440", "Wood", e)
	post(out, "LookoutStoolLeg", u + s * 0.9, y + 0.2, v + 0.6, 1.7, 0.5, Kit.IRON, "Metal", e)
	post(out, "LookoutStand", u - s * 5.3, y + 0.2, v + 2.6, 7.9, 0.3, "#5f452e", "Wood", e)
	post(out, "LookoutStandFoot", u - s * 5.3, y + 0.2, v + 2.6, 0.25, 1.7, "#5f452e", "Wood", e)
	box(out, "LookoutStandArm", "Block", u - s * 5.3, y + 7.4, v + 2.6, 0.24, 0.24, 2.2, "#5f452e", "Wood", e)
	box(out, "LookoutCoat", "Block", u - s * 5.3, y + 5, v + 2.6, 0.8, 4.4, 2, "#2c4257", "Fabric", e)
end

function Kit.tower(out: Out, u: number, y: number, v: number, face: string, seed: number)
	local H = Kit.TOWER_H
	box(out, "TowerShaft", "Block", u, y + H / 2 - 2, v, 17, H + 4, 17, Kit.STONE, "Brick", { lod = "both", solid = true })
	for k = 0, 3 do
		box(out, "TowerBand", "Block", u, y + 1.4 + k * 18, v, 18 - k * 0.1, if k == 0 then 5 else 1, 18 - k * 0.1, Kit.CAP, "Concrete", { lod = if k == 0 then "both" else "near" })
	end
	for _, side in { "s", "n", "e", "w" } do
		local put = Kit.face(out, u, v, 8.5, 8.5, side)
		for k = 0, 2 do
			put("ArrowSlit", "Block", 0, y + 14 + k * 17, 0.06, 1.3, 6, 0.3, Kit.GLASS, "SmoothPlastic", { lod = "near" })
			put("SlitSill", "Block", 0, y + 10.7 + k * 17, 0.25, 2.8, 0.6, 0.8, Kit.CAP, "Concrete", { lod = "near" })
		end
		for _, a in { -6, 0, 6 } do
			put("Corbel", "Block", a, y + H - 2.4, 1.5, 1.6, 2.8, 3, Kit.CAP, "Concrete", { lod = "near" })
		end
		-- The balcony's rail.
		local rail = Kit.face(out, u, v, 12, 12, side)
		rail("RailTop", "Block", 0, y + H + 4.6, -0.4, 24, 0.5, 0.5, Kit.STEEL, "Metal", { lod = "both" })
		rail("RailMid", "Block", 0, y + H + 2.8, -0.4, 24, 0.3, 0.3, Kit.STEEL, "Metal", { lod = "near" })
		for k = 0, 6 do
			rail("RailPost", "Block", -11.6 + k * 3.8, y + H + 2.8, -0.4, 0.4, 3.6, 0.4, Kit.STEEL, "Metal", { lod = "near" })
		end
		-- The lamp room's windows.
		local room = Kit.face(out, u, v, 6.4, 6.4, side)
		room("LampRoomPane", "Block", 0, y + H + 6.6, 0, 11.6, 6.2, 0.3, "#ffd890", "Neon", { lod = "mid", t = 0.12 })
		room("LampRoomPane", "Block", 0, y + H + 6.6, 0, 11.6, 6.2, 0.16, "#ffe2a8", "SmoothPlastic", { lod = "near", t = 0.76 })
		room("LampRoomSill", "Block", 0, y + H + 2.4, 0, 12.8, 2.6, 0.7, "#4b5863", "Metal", { lod = "both", solid = true })
		for k = -1, 1 do
			room("LampRoomBar", "Block", k * 3.4, y + H + 6.6, 0.25, 0.4, 6.2, 0.4, Kit.IRON, "Metal", { lod = "near" })
		end
	end
	Kit.lookout(out, u, y + H + 1, v, seed)
	box(out, "Balcony", "Block", u, y + H, v, 24, 2, 24, Kit.CAP, "Concrete", { lod = "both", solid = true })
	for _, a in { -1, 1 } do
		for _, b in { -1, 1 } do
			box(out, "RoofPost", "Block", u + a * 6.3, y + H + 6, v + b * 6.3, 1, 10, 1, Kit.IRON, "Metal", { lod = "both" })
		end
	end
	-- Its roof, in square tiers up to a point.
	for k = 0, 6 do
		local w = 19 * (1 - k / 7) + 0.9
		box(out, "TowerRoof", "Block", u, y + H + 11.4 + k * 1.25, v, w, 1.3, w, if k % 2 == 0 then Kit.SLATE else "#434f5b", "Slate", { lod = "both" })
	end
	post(out, "TowerSpike", u, y + H + 19.6, v, 5, 0.5, Kit.IRON, "Metal", { lod = "near" })
	box(out, "TowerFinial", "Ball", u, y + H + 24.4, v, 1.2, 1.2, 1.2, "#b58a3c", "Metal", { lod = "near" })
	local put = Kit.face(out, u, v, 8.5, 8.5, face)
	for _, s in { -1, 1 } do
		put("LadderRail", "Block", 5.4 + s * 1.3, y + H / 2, 1.2, 0.35, H, 0.35, Kit.STEEL, "Metal", { lod = "near" })
	end
	for k = 0, math.floor(H / 2.2) - 1 do
		put("LadderRung", "Block", 5.4, y + 1.5 + k * 2.2, 1.2, 2.6, 0.25, 0.25, Kit.STEEL, "Metal", { lod = if k % 2 == 0 then "near" else "fine" })
	end
	put("TowerDoor", "Block", -5.2, y + 4.4, 0.35, 4.4, 8.4, 0.5, "#4b2f22", "WoodPlanks", { lod = "near" })
	put("TowerDoorHead", "Block", -5.2, y + 9.1, 0.4, 5.8, 1, 1, Kit.CAP, "Concrete", { lod = "near" })
	put("TowerNumber", "Block", -5.2, y + 11.8, 0.2, 4, 3.4, 0.2, "#d9b23a", "Metal", { lod = "near", text = tostring(seed), tc = "#1d2530", ts = "none", ry = math.pi, pad = 0.1 })
end

-- A crate: boards, corner battens, a diagonal, stencilled.
-- A crate turned `turn`, or a quarter turn or two more, so its lettered side (its south) looks at (tu, tv).
function Kit.towards(u: number, v: number, turn: number, tu: number, tv: number): number
	local best, most = turn, -math.huge
	for k = 0, 3 do
		local a = turn + k * math.pi / 2
		local d = math.sin(a) * (tu - u) + math.cos(a) * (tv - v)
		if d > most then
			best, most = a, d
		end
	end
	return best
end
function Kit.crate(out: Out, u: number, y: number, v: number, k: number, turn: number, word: string?)
	local list: Out = {}
	box(list, "Crate", "Block", 0, y + k / 2, 0, k, k, k, "#8a6440", "WoodPlanks", { lod = "both", solid = true })
	for _, side in { "s", "n", "e", "w" } do
		local put = Kit.face(list, 0, 0, k / 2, k / 2, side)
		for _, s in { -1, 1 } do
			put("CrateBatten", "Block", s * (k / 2 - k * 0.06), y + k / 2, 0.1, k * 0.13, k, 0.3, "#6d4c2e", "Wood", { lod = "near" })
			put("CrateBatten", "Block", 0, y + k / 2 + s * (k / 2 - k * 0.07), 0.1, k * 0.76, k * 0.13, 0.28, "#6d4c2e", "Wood", { lod = "near" })
		end
		if word and side == "s" then
			put("CrateStencil", "Block", 0, y + k / 2, 0.06, k * 0.7, k * 0.32, 0.1, "#1d2530", "SmoothPlastic", { lod = "near", t = 1, text = word, tc = "#efe0bd", ts = "none", ry = math.pi })
		else
			put("CrateBrace", "Block", 0, y + k / 2, 0.08, k * 1.02, k * 0.1, 0.2, "#6d4c2e", "Wood", { lod = "near", rz = 0.76 })
		end
	end
	Kit.place(out, list, u, v, turn)
end

-- Pieces built about (0, 0), turned and moved to (u, v).
function Kit.place(out: Out, list: Out, u: number, v: number, turn: number)
	local c, s = math.cos(turn), math.sin(turn)
	for _, p in list do
		local a, b = p.u, p.v
		p.u, p.v = u + a * c + b * s, v - a * s + b * c
		p.ry = (p.ry or 0) + turn
		table.insert(out, p)
	end
end

-- Pieces built level about (0, y, 0), tipped by `pitch` about v (their +u end up) and `roll` about u
-- (their +v side down), each keeping its own turn under that.
function Kit.tip(list: Out, y: number, pitch: number, roll: number)
	local cp, sp, cr, sr = math.cos(pitch), math.sin(pitch), math.cos(roll), math.sin(roll)
	local function turn(a: number, b: number, c: number): { number }
		-- (Roll about u first, then pitch about v.)
		local b1, c1 = b * cr - c * sr, b * sr + c * cr
		return { a * cp - b1 * sp, a * sp + b1 * cp, c1 }
	end
	for _, p in list do
		local ry, rz, rx = p.ry or 0, p.rz or 0, p.rx or 0
		local c1, s1, c2, s2, c3, s3 = math.cos(ry), math.sin(ry), math.cos(rz), math.sin(rz), math.cos(rx), math.sin(rx)
		-- (Its own axes: Y(ry) Z(rz) X(rx), as client/Farmland turns it.)
		local X = turn(c1 * c2, s2, -s1 * c2)
		local Y = turn(-c1 * s2 * c3 + s1 * s3, c2 * c3, s1 * s2 * c3 + c1 * s3)
		local Z = turn(c1 * s2 * s3 + s1 * c3, -c2 * s3, -s1 * s2 * s3 + c1 * c3)
		local at = turn(p.u, p.y - y, p.v)
		p.u, p.y, p.v = at[1], at[2] + y, at[3]
		Props.orient(p, X, Y, Z)
	end
end

-- A lump of sea rock, a smaller one against it, weed or barnacles low down.
local ROCKS = { "#4d565f", "#5b646d", "#434c55", "#667079" }
-- (Slabs of it grown through one another at odd angles, broken faces and all: a ball reads as a pebble.)
function Kit.rock(out: Out, u: number, y: number, v: number, r: number, seed: number, solid: boolean?, weed: boolean?)
	local a = seed * 1.7
	local c = seed % 4
	box(out, "SeaRock", "Block", u, y + r * 0.12, v, r * 1.75, r * 1.35, r * 1.45, ROCKS[c + 1], "Rock", { lod = "both", ry = a, rz = 0.22 + hash(seed, 3) * 0.3, rx = (hash(seed, 4) - 0.5) * 0.5, solid = solid })
	box(out, "SeaRock", "Block", u + math.sin(a) * r * 0.2, y + r * 0.22, v + math.cos(a) * r * 0.2, r * 1.3, r * 1.25, r * 1.5, ROCKS[(c + 3) % 4 + 1], "Rock", { lod = "both", ry = a + 0.8, rz = -0.35, rx = 0.3 })
	box(out, "SeaRock", "Block", u - math.sin(a) * r * 0.85, y - r * 0.1, v - math.cos(a) * r * 0.75, r * 1.05, r * 0.95, r * 0.9, ROCKS[(c + 2) % 4 + 1], "Rock", { lod = "near", ry = a * 2, rz = 0.5, rx = 0.3 })
	if weed then
		box(out, "Seaweed", "Egg", u + math.sin(a + 2) * r * 0.8, y - r * 0.1, v + math.cos(a + 2) * r * 0.8, r * 1.1, r * 0.5, r * 0.9, "#3f6f55", "Grass", { lod = "near", ry = a })
	end
end

Kit.box, Kit.post, Kit.rod, Kit.span, Kit.hash = box, post, rod, span, hash
return Kit
