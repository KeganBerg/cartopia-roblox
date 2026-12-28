--!strict
-- The Saltwind's wreck and her beach (shared/Cove has the layout, the courses and the rules): the
-- bow half aground on the sand, the stern half out in the shallows, her masts and torn rigging,
-- the captain's cabin, the beach's flotsam, the smugglers' stair up the cliff and the waterfall.
--
-- Pieces in shared/IceCave's shape. A hop (Cove.RIG / Cove.HOLD) is drawn with its top exactly at
-- the hop's top: its solid "Hit" piece is the hop's own box (or disc), so what the tests walk is what
-- the player stands on. Tags: "crumble:<course>:<i>" (a hop that gives way), "door" (the cabin's
-- door, while it's locked), "dooropen" (swung open, once they have the key), "item:<id>" (an item
-- to take: gone once taken), "falls" / "splash" / "mist" (client/Cove adds water particles).

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Cove = shared("Cove")
local Landscape = shared("Landscape")

local K = Cove.kit
-- (Studs per unit of the ship's plan: her frames draw her this much bigger. An offset in studs
-- from a spot given in her units goes in as studs / SIZE.)
local SIZE = Cove.SIZE
local put, beam, rope, hash = K.put, K.beam, K.rope, K.hash
local rotX, rotY, rotZ, mul, ypr = K.rotX, K.rotY, K.rotZ, K.mul, K.ypr
local ID = K.ID
local UP = rotZ(math.pi / 2) -- a Cylinder (axis X) stood up

local Wreck = {}

type Piece = { [string]: any }
type Frame = { x: number, y: number, z: number, r: { number } }

local WOOD = { "#5b4430", "#4e3a28", "#664c34", "#55402c", "#5f472f" }
local WOOD_DARK = "#2f241a"
local WOOD_PALE = "#8a7052"
local ALGAE = { "#3e4a33", "#46513a", "#3a4330" }
local BRASS = "#b8913f"
local IRON = "#2b2b2e"
local CANVAS = { "#d9cfb4", "#cfc4a6", "#e2d8bf" }
local ROPE = "#6b5a3e"

local function fine(on: boolean)
	K.FINE = on
end

-- ---------------------------------------------------------------------------------------------
-- The hull.

-- A plank of the skin between stations s0 and s1 and heights t0..t1 (strakes), on one side.
local N = 9 -- strakes from keel to deck
local STEP = 3 -- studs between stations

-- The bulwark's height over the deck at s (up round the forecastle and the quarterdeck).
local function bulwark(s: number): number
	if s >= Cove.FORECASTLE.s0 then
		return Cove.FORECASTLE.rise + 1.6
	elseif s <= Cove.QUARTER.s1 then
		return Cove.QUARTER.rise + 1.6
	end
	return Cove.BULWARK
end
Wreck.bulwark = bulwark

-- A point on the skin, t past 1 is up the bulwark (studs over the deck = (t - 1) * 10).
local function skin(half: string, s: number, t: number, side: number): (number, number, number)
	if t <= 1 then
		return Cove.skin(s, t, side, half)
	end
	local a, y, w = Cove.skin(s, 1, side, half)
	local e = (t - 1) * 10
	return a, y + e, w * (1 - 0.012 * e)
end

local function plank(list: { Piece }, f: Frame, half: string, s0: number, s1: number, t0: number, t1: number, side: number, c: string, thick: number, o: { [string]: any }?, row: number?)
	local a00, y00, w00 = skin(half, s0, t0, side)
	local a10, y10, w10 = skin(half, s1, t0, side)
	local a01, y01, w01 = skin(half, s0, t1, side)
	local a11, y11, w11 = skin(half, s1, t1, side)
	local xa, xy, xw = (a10 + a11 - a00 - a01) / 2, (y10 + y11 - y00 - y01) / 2, (w10 + w11 - w00 - w01) / 2
	local ua, uy, uw = (a01 + a11 - a00 - a10) / 2, (y01 + y11 - y00 - y10) / 2, (w01 + w11 - w00 - w10) / 2
	local lx = math.sqrt(xa * xa + xy * xy + xw * xw)
	local ly = math.sqrt(ua * ua + uy * uy + uw * uw)
	if lx < 0.05 or ly < 0.05 then
		return
	end
	local r = K.axisX(xa, xy, xw, ua, uy, uw)
	-- Pushed in by half its thickness, so its outer face is the skin.
	local nx, ny, nz = K.apply(r, 0, 0, 1)
	-- (Every other row stands 0.04 proud, so rows that overlap never share a face's plane.)
	local proud = if (row or 0) % 2 == 0 then 0 else 0.04
	local push = -(thick / 2 - proud) * (if nz * side > 0 then 1 else -1)
	local ca, cy, cw = (a00 + a10 + a01 + a11) / 4 + nx * push, (y00 + y10 + y01 + y11) / 4 + ny * push, (w00 + w10 + w01 + w11) / 4 + nz * push
	put(list, f, "Plank", "Block", ca, cy, cw, r, lx + 0.25, ly + 0.08, thick, c, "Wood", o or { solid = true })
end

-- A rib (frame) at station s, from t0 to t1, both sides, just inside the skin.
local function rib(list: { Piece }, f: Frame, half: string, s: number, t0: number, t1: number, sides: { number }?)
	for _, side in sides or { -1, 1 } do
		local n = 5
		for k = 0, n - 1 do
			local ta, tb = t0 + (t1 - t0) * k / n, t0 + (t1 - t0) * (k + 1) / n
			local a1, y1, w1 = skin(half, s, ta, side)
			local a2, y2, w2 = skin(half, s, tb, side)
			local inn = 0.9 * side
			beam(list, f, "Rib", "Block", a1, y1, w1 - inn, a2, y2, w2 - inn, 0.9, WOOD_DARK, "Wood", { solid = true })
		end
	end
end

-- Whether a strake's plank between s0 and s1 is there (the breaks are ragged; the bow half has a
-- hole stove in its port side).
local function present(half: string, s0: number, s1: number, k: number, side: number): boolean
	if half == "bow" then
		if s0 < Cove.BREAK_BOW + 6 then
			local reach = Cove.BREAK_BOW + 6 * hash(k, side, 3)
			if s0 < reach then
				return false
			end
		end
		if side == -1 and s0 >= 68 and s1 <= 81 and k >= 2 and k <= 5 then
			return false
		end
	else
		if s1 > Cove.BREAK_STERN - 6 then
			local reach = Cove.BREAK_STERN - 6 * hash(k, side, 4)
			if s1 > reach then
				return false
			end
		end
	end
	return true
end

local function hull(list: { Piece }, half: string)
	local f = Cove.frameOf(half)
	local sA, sB = if half == "bow" then Cove.BREAK_BOW else 0, if half == "bow" then Cove.SHIP_LEN else Cove.BREAK_STERN
	local s = sA
	while s < sB - 0.01 do
		local s1 = math.min(sB, s + STEP)
		for _, side in { -1, 1 } do
			-- The skin, keel to deck.
			for k = 0, N - 1 do
				if present(half, s, s1, k, side) then
					local c = if k <= 2 then ALGAE[1 + math.floor(hash(s, k, side) * #ALGAE)] else WOOD[1 + math.floor(hash(s, k + 9, side) * #WOOD)]
					local thick = if k == 6 or k == 8 then 1.0 else 0.6 + (k % 2) * 0.08 -- (alternate: no shared faces)
					if k == 6 or k == 8 then
						c = WOOD_DARK -- the wales: heavy dark strakes along her sides
					end
					plank(list, f, half, s, s1, k / N, (k + 1) / N, side, c, thick, nil, k)
				end
			end
			-- The bulwark over the deck: planks up to its height, a cap rail along the top.
			-- (Where the forecastle or quarterdeck steps up mid-length, the taller side: no gap at the step.)
			local bul = math.max(bulwark(s), bulwark(s1))
			local rows = math.max(2, math.ceil(bul / 1.6))
			local ragged = (half == "bow" and s < Cove.BREAK_BOW + 4) or (half == "stern" and s1 > Cove.BREAK_STERN - 4)
			-- (The boarding gap: no bulwark there, the net comes up to it.)
			local gap = half == "bow" and side == -1 and math.abs(s - Cove.BOARD_GAP) < 0.01
			for k = 0, rows - 1 do
				if (not ragged or hash(s, k, side + 7) > 0.5) and not gap then
					plank(list, f, half, s, s1, 1 + k * bul / rows / 10, 1 + (k + 1) * bul / rows / 10, side, WOOD[1 + (k + math.floor(s)) % #WOOD], 0.5, nil, k + 1)
				end
			end
			if not ragged and not gap then
				local a1, y1, w1 = skin(half, s, 1 + bul / 10, side)
				local a2, y2, w2 = skin(half, s1, 1 + bul / 10, side)
				beam(list, f, "Rail", "Block", a1, y1 + 0.25, w1 - 0.35 * side, a2, y2 + 0.25, w2 - 0.35 * side, 0.5, WOOD_PALE, "Wood", { solid = true }, 1.2)
			end
			-- Gunports along the main strake, lids hanging open.
			if not ragged and math.floor(s) % 9 == 0 and s > 6 and s < 110 then
				local a, y, w = skin(half, s + 1.5, 0.78, side)
				fine(false)
				put(list, f, "Gunport", "Block", a, y, w + 0.05 * side, ypr(0, 0, 0), 2.4, 2.2, 0.3, "#151210", "SmoothPlastic")
				fine(true)
				put(list, f, "Lid", "Block", a, y - 1.8, w + 0.5 * side, ypr(0, side * 0.35, 0), 2.6, 2.4, 0.35, WOOD_DARK, "Wood")
				fine(false)
			end
		end
		s = s1
	end
	-- The keel and the stem post (the bow), the sternpost (the stern).
	local k0, k1 = sA, sB
	local x1, y1, w1 = skin(half, k0, 0, 1)
	local x2, y2, w2 = skin(half, k1, 0, 1)
	beam(list, f, "Keel", "Block", x1, y1 - 0.5, 0, x2, y2 - 0.5, 0, 1.4, WOOD_DARK, "Wood", { solid = true }, 1.2)
	if half == "bow" then
		-- The stem: up the bow's curve, standing proud of the planks.
		local prev = nil
		for k = 0, 8 do
			local t = k / 8
			local s1 = 117 + 8 * t ^ 0.6
			local a, y = Cove.skin(math.min(124.9, s1), t, 1, "bow")
			if prev then
				beam(list, f, "Stem", "Block", prev[1] + 0.5, prev[2], 0, a + 0.5, y, 0, 1.2, WOOD_DARK, "Wood", { solid = true }, 1.4)
			end
			prev = { a, y }
		end
	else
		-- The transom: the stern's flat face, planked across, the gallery windows in it.
		local s0 = Cove.QUARTER.s0
		local top = Cove.depth(s0) + bulwark(s0)
		local rows = 14
		for k = 0, rows - 1 do
			local t0, t1 = 0.25 + (k / rows) * (top / Cove.depth(s0) - 0.25), 0.25 + ((k + 1) / rows) * (top / Cove.depth(s0) - 0.25)
			local tm = (t0 + t1) / 2
			local a, y, w = skin("stern", s0, math.min(tm, 1), 1)
			if tm > 1 then
				-- (Over the deck line skin() counts tenths of a unit, the rows count fractions of her depth.)
				_, y, w = skin("stern", s0, 1 + (tm - 1) * Cove.depth(s0) / 10, 1)
			end
			local h = (t1 - t0) * Cove.depth(s0)
			-- (The windows' row is left to the gallery below.)
			local yy = Cove.depth(s0)
			-- (Rows alternately a hair thicker: their overlapping faces never share a plane.)
			local tt = 0.6 + (k % 2) * 0.08
			if y > yy + 1 and y < yy + 6.6 then
				-- (The windows' band: piers between the panes, sills and heads over and under them, so
				-- nothing but glass is open.)
				local wood = WOOD[1 + k % #WOOD]
				local hh = h + 0.08
				for _, part in { -1, 1 } do
					local u0, u1 = 4.8, w + 0.1
					put(list, f, "Transom", "Block", a - 0.3, y, part * (u0 + u1) / 2, ID, tt, hh, u1 - u0, wood, "Wood", { solid = true })
					put(list, f, "Transom", "Block", a - 0.3, y, part * 1.8, ID, tt + 0.04, hh, 1.2, WOOD_DARK, "Wood", { solid = true })
				end
				local r0, r1 = y - hh / 2, y + hh / 2
				for _, cu in { -3.6, 0, 3.6 } do
					for _, span in { { r0, math.min(r1, yy + 1.6) }, { math.max(r0, yy + 6.0), r1 } } do
						if span[2] - span[1] > 0.05 then
							put(list, f, "Transom", "Block", a - 0.3, (span[1] + span[2]) / 2, cu, ID, tt, span[2] - span[1], 2.8, wood, "Wood", { solid = true })
						end
					end
				end
			else
				put(list, f, "Transom", "Block", a - 0.3, y, 0, ID, tt, h + 0.08, w * 2 + 0.2, WOOD[1 + k % #WOOD], "Wood", { solid = true })
			end
		end
		-- Gallery windows: three lit panes (the light seen from the bridge at night), frames, a
		-- carved name board under them.
		local a, _, _ = skin("stern", s0, 1, 1)
		local yy = Cove.depth(s0)
		for i, u in { -5.4, -1.8, 1.8, 5.4 } do
			if i ~= 4 then
				local cu = u + 1.8
				put(list, f, "Window", "Block", a - 0.45, yy + 3.8, cu, ID, 0.2, 4.6, 2.6, "#ffb347", "Neon", { t = 0.35, light = if i == 2 then { colour = "#ffb347", range = 18, brightness = 1.2 } else nil })
				for _, dy in { -1.2, 0.6 } do
					put(list, f, "Muntin", "Block", a - 0.6, yy + 3.8 + dy, cu, ID, 0.3, 0.2, 2.6, WOOD_DARK, "Wood")
				end
				put(list, f, "Muntin", "Block", a - 0.6, yy + 3.8, cu, ID, 0.3, 4.6, 0.2, WOOD_DARK, "Wood")
				put(list, f, "Arch", "Cylinder", a - 0.55, yy + 6.1, cu, ID, 0.3, 2.9, 2.9, BRASS, "Metal")
			end
		end
		put(list, f, "NameBoard", "Block", a - 0.6, yy + 0.4, 0, ID, 0.3, 1.5, 10, "#3b2a1a", "Wood", { text = "SALTWIND", textFace = "Left", tc = "#e0b84f" })
		put(list, f, "Carving", "Block", a - 0.55, yy + 7.4, 0, ID, 0.3, 0.6, 13, BRASS, "Metal")
	end
	-- Ribs where the skin's broken away.
	if half == "bow" then
		for _, s1 in { 59.6, 61.2, 62.8, 64.4 } do
			rib(list, f, "bow", s1, 0.05, 1.25)
		end
		for _, s1 in { 69, 71.5, 74, 76.5, 79 } do
			rib(list, f, "bow", s1, 0.12, 0.7, { -1 })
		end
	else
		for s1 = 17.5, 40, 2.5 do
			rib(list, f, "stern", s1, 0.08, 1.25)
		end
	end
end

-- ---------------------------------------------------------------------------------------------
-- Decks.

-- Deck planks between stations s0 and s1 at height over the deck line rise, across the beam less
-- inset. ragged: their ends at s0 broken off unevenly (the break).
local function deck(list: { Piece }, half: string, s0: number, s1: number, rise: number, ragged: string?, inset: number?)
	local f = Cove.frameOf(half)
	local base = if half == "bow" then Cove.BREAK_BOW else Cove.BREAK_STERN
	local b = math.min(Cove.beam(s0), Cove.beam(s1)) * Cove.section(1) - (inset or 0.4)
	if b < 1 then
		return
	end
	local n = math.max(2, math.floor(b * 2 / 1.3))
	local width = b * 2 / n
	for i = 0, n - 1 do
		local w = -b + (i + 0.5) * width
		local a0, a1 = s0, s1
		if ragged == "start" then
			a0 = s0 + 4 * hash(i, s0, 5)
		elseif ragged == "end" then
			a1 = s1 - 4 * hash(i, s1, 6)
		end
		-- (Neighbours overlap a hair, every other one a hair higher: no seam to see the sky through,
		-- and no two top faces in one plane.)
		local lift = if i % 2 == 1 then 0.02 / SIZE else 0
		local y0, y1 = Cove.depth(a0) + rise - 0.3 + lift, Cove.depth(a1) + rise - 0.3 + lift
		local c = if i % 5 == 0 then "#7a6248" elseif i % 2 == 0 then "#6e573f" else "#765e44"
		beam(list, f, "Deck", "Block", a0 - base, y0, w, a1 - base, y1, w, 0.6, c, "Wood", { solid = true }, width + 0.04 / SIZE)
	end
end

local function decks(list: { Piece })
	-- The bow: main deck from the break to the forecastle, the forecastle over it.
	deck(list, "bow", Cove.BREAK_BOW, 64, 0, "start")
	deck(list, "bow", 64, 76, 0)
	deck(list, "bow", 76, 88, 0)
	deck(list, "bow", 88, 98, 0)
	-- (Narrowing toward the bow: in short lengths, so each reaches out to her sides.)
	deck(list, "bow", 98, 103, 0)
	deck(list, "bow", 103, Cove.FORECASTLE.s0 + 0.3, 0)
	deck(list, "bow", Cove.FORECASTLE.s0, 116, Cove.FORECASTLE.rise)
	deck(list, "bow", 116, 122.5, Cove.FORECASTLE.rise)
	-- The forecastle's front wall: a door and two little windows.
	do
		local f = Cove.BOW
		local s = Cove.FORECASTLE.s0
		local a = s - Cove.BREAK_BOW
		local b = Cove.beam(s) * Cove.section(1) - 0.4
		local y = Cove.depth(s)
		local rise = Cove.FORECASTLE.rise
		for _, part in { { -b, -1.8 }, { 1.8, b } } do
			local w0, w1 = part[1], part[2]
			put(list, f, "Bulkhead", "Block", a, y + rise / 2, (w0 + w1) / 2, ID, 0.6, rise, w1 - w0, "#5a4430", "Wood", { solid = true })
		end
		put(list, f, "Lintel", "Block", a, y + rise - 0.6, 0, ID, 0.6, 1.2, 3.6, "#5a4430", "Wood", { solid = true })
		put(list, f, "Door", "Block", a - 0.1, y + 1.9, 0, ID, 0.4, 3.8, 3.4, WOOD_DARK, "Wood", { solid = true })
		put(list, f, "Handle", "Ball", a - 0.4, y + 1.9, 1.1, ID, 0.35, 0.35, 0.35, BRASS, "Metal")
		for _, u in { -5, 5 } do
			put(list, f, "Porthole", "Cylinder", a - 0.32, y + 3, u, ID, 0.2, 1.6, 1.6, "#ffd27a", "Neon", { t = 0.4 })
			put(list, f, "PortRim", "Cylinder", a - 0.36, y + 3, u, ID, 0.2, 2, 2, BRASS, "Metal")
		end
		-- Steps up to the forecastle at each side (rising toward it, along their stringer).
		-- (Eight treads, each about a stud up at her size: a walk, not a jump.)
		local n = 8
		for _, side in { -1, 1 } do
			for k = 0, n - 1 do
				-- (Each tread up from the deck under it: the deck rises toward the bow.)
				local ak = a - 0.55 - (n - 1 - k) * 1.0
				local under = Cove.depth(ak + Cove.BREAK_BOW)
				local top = under + (y + rise - under) * (k + 1) / (n + 1)
				put(list, f, "Step", "Block", ak, top - 0.175, side * (b - 2), ID, 1.06, 0.35, 2.6, "#6e573f", "Wood", { solid = true })
			end
			beam(list, f, "Stringer", "Block", a - n - 0.4, y, side * (b - 0.6), a, y + rise, side * (b - 0.6), 0.4, WOOD_DARK, "Wood", nil, 0.3)
		end
		-- A rail along the forecastle's front edge, gaps over the steps.
		for _, part in { { -b + 3.5, -1 }, { 1, b - 3.5 } } do
			put(list, f, "Rail", "Block", a + 0.3, y + rise + 1.4, (part[1] + part[2]) / 2, ID, 0.4, 0.35, part[2] - part[1], WOOD_PALE, "Wood", { solid = true })
			for u = part[1], part[2], 1.6 do
				put(list, f, "Baluster", "Block", a + 0.3, y + rise + 0.7, u, ID, 0.3, 1.4, 0.3, WOOD_PALE, "Wood")
			end
		end
	end
	-- The stern: the cabin's floor and the landing (the rest fell into the hold), the quarterdeck.
	deck(list, "stern", Cove.QUARTER.s0, Cove.QUARTER.s1, 0, nil, 0.4)
	deck(list, "stern", Cove.QUARTER.s1, 16, 0, nil, 0.4)
	deck(list, "stern", Cove.QUARTER.s0, Cove.QUARTER.s1 + 0.3, Cove.QUARTER.rise)
	-- Broken deck beams stubs along the hold's sides, their ends splintered.
	local f = Cove.STERN
	for s = 18, 39, 3.5 do
		for _, side in { -1, 1 } do
			local len = 1.5 + 2.5 * hash(s, side, 8)
			local b = Cove.beam(s) * Cove.section(1)
			beam(list, f, "BeamStub", "Block", s - Cove.BREAK_STERN, Cove.depth(s) - 0.8, side * (b - 0.4), s - Cove.BREAK_STERN, Cove.depth(s) - 0.8 - 0.3 * hash(s, side, 9), side * (b - 0.4 - len), 1, WOOD_DARK, "Wood", { solid = true })
		end
	end
end

-- ---------------------------------------------------------------------------------------------
-- The captain's cabin (under the quarterdeck): its front wall and door onto the landing, and inside.

local function cabin(list: { Piece })
	-- (The decks are laid straight from end to end: their top at s, between the ends' heights.)
	local function laid(s0: number, s2: number, at: number): number
		return Cove.depth(s0) + (Cove.depth(s2) - Cove.depth(s0)) * (at - s0) / (s2 - s0)
	end
	local f = Cove.STERN
	local base = Cove.BREAK_STERN
	local q = Cove.QUARTER
	local s1 = q.s1
	local a = s1 - base
	local y = Cove.depth(s1)
	local b = Cove.beam(s1) * Cove.section(1) - 0.4
	-- The front wall: panelled, a door in its middle, a window each side.
	for _, part in { { -b, -1.9 }, { 1.9, b } } do
		local w0, w1 = part[1], part[2]
		local mid = (w0 + w1) / 2
		put(list, f, "CabinWall", "Block", a, y + q.rise / 2, mid, ID, 0.6, q.rise, w1 - w0, "#4a3626", "Wood", { solid = true })
		put(list, f, "Window", "Block", a + 0.32, y + 4.6, mid, ID, 0.1, 2.2, 2.4, "#ffc46b", "Neon", { t = 0.45 })
		put(list, f, "WindowFrame", "Block", a + 0.36, y + 4.6, mid, ID, 0.12, 2.7, 2.9, "#2a1d12", "Wood")
		put(list, f, "Panel", "Block", a + 0.33, y + 1.6, mid, ID, 0.1, 2.2, math.abs(w1 - w0) - 1.2, "#5c4532", "Wood")
	end
	put(list, f, "Lintel", "Block", a, y + q.rise - 0.8, 0, ID, 0.6, 1.6, 3.8, "#4a3626", "Wood", { solid = true })
	-- The door: shut and locked (a brass lock plate) until they have the key, then swung in.
	put(list, f, "CabinDoor", "Block", a, y + 3.3, 0, ID, 0.5, 6.4, 3.6, "#3a2618", "Wood", { solid = true, tag = "door" })
	put(list, f, "LockPlate", "Block", a + 0.32, y + 3.2, 1.1, ID, 0.12, 1, 0.7, BRASS, "Metal", { tag = "door" })
	put(list, f, "Keyhole", "Block", a + 0.4, y + 3.1, 1.1, ID, 0.05, 0.4, 0.15, "#0d0a08", "SmoothPlastic", { tag = "door" })
	put(list, f, "CabinDoor", "Block", a - 1.7, y + 3.3, -1.8 + 0.25, rotY(math.pi / 2), 0.5, 6.4, 3.6, "#3a2618", "Wood", { tag = "dooropen" })
	put(list, f, "Sign", "Block", a + 0.35, y + 7.1, 0, ID, 0.1, 0.9, 3.6, "#2a1d12", "Wood", { text = "CAPTAIN", textFace = "Right", tc = "#e0b84f" })
	-- Inside: panelled side walls over the hull, a beamed ceiling, the stern's windows at the back.
	local s0 = q.s0 + 0.6
	local mid = (s0 + s1) / 2 - base
	local depth = s1 - s0
	for _, side in { -1, 1 } do
		local bw = Cove.beam(s0 + 2) * Cove.section(1) - 0.7
		put(list, f, "CabinSide", "Block", mid, y + q.rise / 2, side * bw, ID, depth - 0.8, q.rise - 0.2, 0.3, "#5c4532", "Wood")
		put(list, f, "Wainscot", "Block", mid, y + 1.2, side * (bw - 0.2), ID, depth - 0.8, 2.4, 0.15, "#3e2c1d", "Wood")
	end
	for k = 1, 3 do
		local aa = s0 - base + depth * k / 4
		put(list, f, "CeilingBeam", "Block", aa, y + q.rise - 0.7, 0, ID, 0.8, 0.8, b * 2 - 0.6, "#3a2a1c", "Wood")
	end
	-- The captain's desk, her chair, chart, log, the inkwell and candle; a cot, a sea chest, a
	-- bookshelf, a globe, a hanging lamp, her coat on a peg.
	local da = (q.s0 + q.s1) / 2 - base
	local dw = 2.5
	local desk = K.sub(f, da, y, dw, nil, 1)
	put(list, desk, "Desk", "Block", 0, 2.6, 0, ID, 2.8, 0.3, 4.4, "#4a2f1c", "Wood", { solid = true })
	for _, c in { { -1.2, -2 }, { 1.2, -2 }, { -1.2, 2 }, { 1.2, 2 } } do
		put(list, desk, "DeskLeg", "Block", c[1], 1.25, c[2], ID, 0.35, 2.5, 0.35, "#3a2416", "Wood")
	end
	put(list, desk, "Drawers", "Block", 0, 1.6, 1.4, ID, 2.4, 1.6, 1.2, "#3a2416", "Wood")
	put(list, desk, "Chart", "Block", -0.3, 2.78, -0.9, rotY(0.12), 2.1, 0.05, 2.4, "#e8dcb6", "Fabric", { text = "X behind the white water", textFace = "Top", tc = "#7a1f12", font = "hand" })
	put(list, desk, "Log", "Block", 0.3, 2.82, 1.1, rotY(-0.2), 1.3, 0.12, 1.6, "#efe3c2", "Fabric", { text = Cove.LOG, textFace = "Top", tc = "#3a2a14", font = "hand" })
	fine(true)
	put(list, desk, "Inkwell", "Cylinder", 0.9, 2.95, -1.6, UP, 0.4, 0.5, 0.5, "#1a1a2a", "Glass")
	put(list, desk, "Quill", "Block", 1.0, 3.3, -1.5, ypr(0.4, 0, 0.6), 0.08, 0.9, 0.18, "#f2efe6", "Fabric")
	put(list, desk, "Candle", "Cylinder", -0.9, 3.05, 1.9, UP, 0.6, 0.3, 0.3, "#f3e7c7", "SmoothPlastic")
	put(list, desk, "Flame", "Ball", -0.9, 3.5, 1.9, ID, 0.18, 0.3, 0.18, "#ffcc55", "Neon", { light = { colour = "#ffb347", range = 12, brightness = 1 } })
	put(list, desk, "Compass", "Cylinder", 0.8, 2.82, 0.0, UP, 0.12, 0.7, 0.7, BRASS, "Metal")
	fine(false)
	local chair = K.sub(f, da - 2.6 / SIZE, y, dw, rotY(math.pi / 2), 1)
	put(list, chair, "Seat", "Block", 0, 1.7, 0, ID, 1.8, 0.3, 1.8, "#6b1f1f", "Fabric")
	put(list, chair, "Back", "Block", 0, 2.9, 0.8, ID, 1.8, 2.2, 0.25, "#3a2416", "Wood")
	for _, c in { { -0.75, -0.75 }, { 0.75, -0.75 }, { -0.75, 0.75 }, { 0.75, 0.75 } } do
		put(list, chair, "ChairLeg", "Block", c[1], 0.8, c[2], ID, 0.25, 1.6, 0.25, "#3a2416", "Wood")
	end
	-- (Across the cabin.)
	local cot = K.sub(f, da + 0.5, y, -4.6, nil, 1)
	put(list, cot, "Cot", "Block", 0, 1.4, 0, ID, 5, 0.6, 2.4, "#4a2f1c", "Wood", { solid = true })
	put(list, cot, "Blanket", "Block", 0.4, 1.8, 0, ID, 3.8, 0.25, 2.3, "#2b3f63", "Fabric")
	put(list, cot, "Pillow", "Ball", -1.9, 1.95, 0, ID, 0.9, 0.5, 1.6, "#e9e2cf", "Fabric")
	local chest = K.sub(f, s1 - base - 1.6, y, -4.4, nil, 1)
	put(list, chest, "SeaChest", "Block", 0, 0.8, 0, ID, 1.6, 1.6, 2.6, "#5a3a20", "Wood", { solid = true })
	put(list, chest, "ChestBand", "Block", 0, 0.8, -0.8, ID, 1.7, 1.7, 0.2, IRON, "Metal")
	put(list, chest, "ChestBand", "Block", 0, 0.8, 0.8, ID, 1.7, 1.7, 0.2, IRON, "Metal")
	local shelf = K.sub(f, s0 - base + 1.2, y, -4.2, nil, 1)
	put(list, shelf, "Shelf", "Block", 0, 2.4, 0, ID, 0.8, 4.8, 3.2, "#3a2416", "Wood")
	fine(true)
	for k = 0, 2 do
		for j = 0, 5 do
			put(list, shelf, "Book", "Block", 0.35, 0.9 + k * 1.5, -1.25 + j * 0.5, rotX((hash(k, j, 1) - 0.5) * 0.15), 0.6, 1 + 0.3 * hash(k, j, 2), 0.35, ({ "#7a1f1f", "#1f3f7a", "#2f5a2f", "#6b4a1f" })[1 + (k + j) % 4], "Fabric")
		end
	end
	local globe = K.sub(f, s0 - base + 1.4, y, 4.4, nil, 1)
	put(list, globe, "GlobeStand", "Cylinder", 0, 1, 0, UP, 2, 0.3, 0.3, "#3a2416", "Wood")
	put(list, globe, "Globe", "Ball", 0, 2.6, 0, ID, 1.6, 1.6, 1.6, "#3f7fa8", "SmoothPlastic")
	put(list, globe, "GlobeLand", "Ball", 0.15, 2.75, 0.1, ID, 1.62, 0.9, 1.0, "#c8b27a", "SmoothPlastic")
	put(list, globe, "GlobeRing", "Cylinder", 0, 2.6, 0, rotY(math.pi / 2), 0.1, 2, 2, BRASS, "Metal")
	fine(false)
	-- The hanging lamp.
	local lamp = K.sub(f, da, y + q.rise - 1.1, 0)
	rope(list, lamp, 0, 0.6, 0, 0, -0.6, 0, 0.08, true)
	put(list, lamp, "Lamp", "Cylinder", 0, -1.2, 0, UP, 1, 0.8, 0.8, "#ffcf6e", "Neon", { t = 0.3, light = { colour = "#ffb347", range = 20, brightness = 1.3 } })
	put(list, lamp, "LampCap", "Cylinder", 0, -0.6, 0, UP, 0.25, 1, 1, BRASS, "Metal")
	-- Her coat on a peg by the door.
	local peg = K.sub(f, a - 0.5 / SIZE, y, -b + 1.4, nil, 1)
	put(list, peg, "Coat", "Block", 0, 4.8, 0, rotY(0.1), 0.4, 3.2, 1.5, "#4a1414", "Fabric")
	put(list, peg, "Hat", "Ball", -0.1, 6.6, 0, ID, 1.6, 0.6, 1.2, "#1a1a1a", "Fabric")
	-- The doubloon on the desk (tag item:d2: gone once taken).
	local dx, dy, dz = K.at(desk, 0.2, 2.9, -0.2)
	Wreck.coin(list, dx, dy, dz, "d2")
	-- The landing's rails each side.
	local la = (q.s1 + 16) / 2 - base
	for _, side in { -1, 1 } do
		local bb = Cove.beam(13.5) * Cove.section(1) - 0.6
		local ly = laid(q.s1, 16, la + base)
		put(list, f, "LandingRail", "Block", la, ly + 1.4, side * (bb - 0.1), ID, 5, 0.35, 0.3, WOOD_PALE, "Wood", { solid = true })
		for _, da2 in { -2.2, 0, 2.2 } do
			put(list, f, "Baluster", "Block", la + da2, laid(q.s1, 16, la + da2 + base) + 0.65, side * (bb - 0.1), ID, 0.3, 1.5, 0.3, WOOD_PALE, "Wood")
		end
	end
	-- The landing's forward edge: a rail with a gap at the ladder (port side).
	local fy = laid(q.s1, 16, 15.8)
	put(list, f, "LandingRail", "Block", 16 - base - 0.2, fy + 1.4, 2.6, ID, 0.3, 0.35, 11, WOOD_PALE, "Wood", { solid = true })
	for w = -2.5, 8, 2.1 do
		put(list, f, "Baluster", "Block", 16 - base - 0.2, fy + 0.7, w, ID, 0.3, 1.4, 0.3, WOOD_PALE, "Wood", { solid = true })
	end
	-- The quarterdeck's wheel and binnacle, its rail.
	local sq = (q.s0 + q.s1) / 2 + 1.5
	local qd = K.sub(f, sq - base, laid(q.s0, q.s1 + 0.3, sq) + q.rise, 0)
	put(list, qd, "WheelPost", "Block", 0, 1.1, 0, ID, 0.6, 3.6, 0.8, "#4a2f1c", "Wood")
	put(list, qd, "WheelHub", "Cylinder", 0.45, 2.8, 0, ID, 0.7, 0.75, 0.75, "#4a2f1c", "Wood")
	put(list, qd, "WheelCap", "Cylinder", 0.83, 2.8, 0, ID, 0.08, 0.4, 0.4, BRASS, "Metal")
	-- (Turned about its axle: a piece's length lies along the spoke, or along the rim.)
	for k = 0, 7 do
		local ang = k / 8 * math.pi * 2
		local s, c = math.sin(ang), math.cos(ang)
		put(list, qd, "Spoke", "Block", 0.5, 2.8 + s * 0.8, c * 0.8, rotX(-ang), 0.16, 0.18, 1.2, "#6e4a28", "Wood")
		put(list, qd, "WheelHandle", "Block", 0.5, 2.8 + s * 1.85, c * 1.85, rotX(-ang), 0.2, 0.22, 0.75, "#5a3a20", "Wood")
	end
	for k = 0, 15 do
		local ang = (k + 0.5) / 16 * math.pi * 2
		put(list, qd, "WheelRim", "Block", 0.5, 2.8 + math.sin(ang) * 1.4, math.cos(ang) * 1.4, rotX(-ang - math.pi / 2), 0.26, 0.24, 0.62, "#5a3a20", "Wood")
	end
	put(list, qd, "Binnacle", "Cylinder", 2.4, 0.85 + laid(q.s0, q.s1 + 0.3, sq + 2.4) - laid(q.s0, q.s1 + 0.3, sq), 0, UP, 3.1, 1, 1, BRASS, "Metal")
end

-- A doubloon (or the key) lying where it's taken from, with a glint (tag item:<id>).
function Wreck.coin(list: { Piece }, x: number, y: number, z: number, id: string)
	local f = K.frame(x, y, z)
	put(list, f, "Doubloon", "Cylinder", 0, 0.08, 0, UP, 0.16, 1.1, 1.1, "#ffcf3a", "Metal", { tag = `item:{id}` })
	put(list, f, "DoubloonFace", "Cylinder", 0, 0.17, 0, UP, 0.04, 0.8, 0.8, "#e0a91a", "Metal", { tag = `item:{id}` })
	-- Its mark (the anchor, the compass, the lantern: the vault wants them in the log's order).
	local face = Cove.ITEMS[id] and Cove.ITEMS[id].face
	if face then
		put(list, f, "DoubloonMark", "Block", 0, 0.2, 0, ID, 0.62, 0.02, 0.62, "#e0a91a", "Metal", { t = 1, text = face, textFace = "Top", tc = "#7a5410", tag = `item:{id}` })
	end
	put(list, f, "Glint", "Ball", 0, 0.5, 0, ID, 0.3, 0.3, 0.3, "#fff2b0", "Neon", { t = 0.2, tag = `item:{id}`, light = { colour = "#ffd34a", range = 8, brightness = 1.2 }, emit = "glint" })
end

function Wreck.key(list: { Piece }, x: number, y: number, z: number)
	local f = K.frame(x, y, z, rotY(0.6))
	put(list, f, "KeyBow", "Cylinder", 0, 0.1, -0.7, UP, 0.15, 0.9, 0.9, "#c9a24a", "Metal", { tag = "item:key" })
	put(list, f, "KeyShaft", "Block", 0, 0.1, 0.3, ID, 0.22, 0.15, 1.6, "#c9a24a", "Metal", { tag = "item:key" })
	put(list, f, "KeyBit", "Block", 0.25, 0.1, 0.95, ID, 0.4, 0.15, 0.3, "#c9a24a", "Metal", { tag = "item:key" })
	put(list, f, "Glint", "Ball", 0, 0.6, 0, ID, 0.3, 0.3, 0.3, "#fff2b0", "Neon", { t = 0.2, tag = "item:key", light = { colour = "#ffd34a", range = 8, brightness = 1.2 }, emit = "glint" })
end

-- ---------------------------------------------------------------------------------------------
-- The hops' looks. Each hop's "Hit" is its own box or disc, solid; the rest dresses it.

local function hit(list: { Piece }, h: any, course: string, i: number, c: string, m: string, thick: number?, o: { [string]: any }?): Piece
	local t = thick or 1
	local opts: { [string]: any } = { solid = true }
	if h.kind == "crumble" then
		opts.tag = `crumble:{course}:{i}`
	end
	if o then
		for k, v in o do
			opts[k] = v
		end
	end
	if h.round then
		return put(list, nil, "Hit", "Cylinder", h.x, h.y - t / 2, h.z, UP, t, h.w, h.w, c, m, opts)
	end
	return put(list, nil, "Hit", "Block", h.x, h.y - t / 2, h.z, rotY(h.yaw), h.w, t, h.d, c, m, opts)
end

-- A crate: planked sides, corner battens.
local function crate(list: { Piece }, f: Frame, size: number, h: number, seed: number, tag: string?, solid: boolean?)
	local o = { tag = tag, solid = solid }
	put(list, f, "Crate", "Block", 0, -h / 2, 0, ID, size, h, size, if hash(seed, 1) < 0.5 then "#8a6a45" else "#7a5c3b", "WoodPlanks", o)
	local was = K.FINE
	fine(true)
	for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		put(list, f, "Batten", "Block", c[1] * (size / 2 - 0.1), -h / 2, c[2] * (size / 2 - 0.1), ID, 0.35, h + 0.12, 0.35, "#5a4026", "Wood", { tag = tag })
	end
	put(list, f, "Stencil", "Block", 0, -h / 2, -size / 2 - 0.02, ID, size * 0.6, h * 0.35, 0.05, "#3a2a14", "SmoothPlastic", { tag = tag, t = 0.3 })
	fine(was)
end

-- A barrel standing (round hop): staves (a Cylinder), iron hoops.
local function barrel(list: { Piece }, x: number, top: number, z: number, dia: number, h: number, tag: string?, solid: boolean?)
	local f = K.frame(x, top - h / 2, z)
	put(list, f, "Barrel", "Cylinder", 0, 0, 0, UP, h, dia, dia, "#6e4d2c", "Wood", { tag = tag, solid = solid })
	put(list, f, "Bulge", "Cylinder", 0, 0, 0, UP, h * 0.6, dia + 0.25, dia + 0.25, "#76532f", "Wood", { tag = tag })
	for _, dy in { -h * 0.38, h * 0.38 } do
		put(list, f, "Hoop", "Cylinder", 0, dy, 0, UP, 0.3, dia + 0.12, dia + 0.12, IRON, "Metal", { tag = tag })
	end
	put(list, f, "Lid", "Cylinder", 0, h / 2 - 0.02, 0, UP, 0.06, dia - 0.3, dia - 0.3, "#5a3e22", "Wood", { tag = tag })
end

-- Where to hang things from: the line overhead.
local function hangFrom(list: { Piece }, x: number, y: number, z: number, overY: number, spread: number, yaw: number, tag: string?, overX: number?, overZ: number?)
	local c, s = math.cos(yaw), math.sin(yaw)
	for _, k in { -1, 1 } do
		local ox, oz = c * spread * k, -s * spread * k
		-- (Both to the one point (overX, overZ) on the line overhead, where it's given.)
		local p = rope(list, nil, x + ox, y, z + oz, overX or x + ox * 0.4, overY, overZ or z + oz * 0.4, 0.2, true)
		p.tag = tag
	end
end

Wreck.hit, Wreck.crate, Wreck.barrel, Wreck.hangFrom = hit, crate, barrel, hangFrom

local function hops(list: { Piece }, course: string, hl: { any }, overAt: (any) -> (number, number?, number?))
	local function hang(h: any, spread: number, yaw: number, tag: string?)
		local oy, ox, oz = overAt(h)
		hangFrom(list, h.x, h.y, h.z, oy, spread, yaw, tag, ox, oz)
	end
	for i, h in hl do
		local tag = if h.kind == "crumble" then `crumble:{course}:{i}` else nil
		local look = h.look or h.kind
		if h.kind == "ladder" then
			-- A rope ladder: two side ropes, wooden rungs, the truss to climb (invisible).
			local height = h.y - (h.bottom or 0)
			local f = K.frame(h.x, (h.y + (h.bottom or 0)) / 2, h.z, rotY(h.yaw))
			put(list, f, "Truss", "Truss", 0, 0, 0, ID, 2, height + 0.4, 2, "#6b5a3e", "SmoothPlastic", { t = 1, solid = true })
			if look == "net" then
				-- A cargo net: a lattice of ropes.
				for u = -1.6, 1.6, 0.8 do
					rope(list, f, u, -height / 2, -1.1, u * 0.7, height / 2, -1.1, 0.16, true)
				end
				for v = -height / 2, height / 2, 0.9 do
					rope(list, f, -1.7, v, -1.1, 1.7, v, -1.1, 0.14)
				end
			else
				for _, u in { -0.8, 0.8 } do
					rope(list, f, u, -height / 2, -1.1, u, height / 2, -1.1, 0.2, true)
				end
				for v = -height / 2 + 0.6, height / 2 - 0.3, 1.2 do
					put(list, f, "Rung", "Block", 0, v, -1.1, ID, 1.9, 0.22, 0.3, "#7a5c3b", "Wood")
				end
			end
		elseif look == "deck" then
			-- A start: a few timbers laid on the deck's broken end.
			local p = hit(list, h, course, i, "#7a6248", "Wood", 0.6)
			p.n = "Timbers"
		elseif look == "crates" or look == "crate" or look == "stack" then
			-- (In the hold, on down into the water.)
			local hold = course == "hold"
			-- (In the hold, a crate or a stack stands on her bottom under the water.)
			local floor = if hold then Cove.holdFloor(h.x, h.z) - 0.3 else nil
			local hgt = if floor and look == "crate" then h.y - floor elseif look == "stack" or look == "crates" then 3.6 else 3.6
			local p = hit(list, h, course, i, "#8a6a45", "WoodPlanks", 0.5)
			p.t = 1
			local f = K.frame(h.x, h.y, h.z, rotY(h.yaw))
			crate(list, f, math.min(h.w, h.d), hgt, i, tag)
			if look == "crates" or look == "stack" then
				-- A second crate under it, turned (the stack reaches down into the water).
				crate(list, K.sub(f, 0.3, -3.6, 0.2, rotY(0.35)), math.min(h.w, h.d) + 0.6, if floor then math.max(4, h.y - 3.6 - floor) else 4, i + 50, tag)
			end
			if look == "stack" then
				-- The checkpoint: the Saltwind's flag nailed to a pole on it.
				Wreck.flag(list, h)
			end
			if h.kind == "hang" or course == "rig" then
				hang(h, 1.4, h.yaw, tag)
			end
		elseif look == "barrel" or look == "barrels" then
			local p = hit(list, h, course, i, "#6e4d2c", "Wood", 0.3)
			p.t = 1
			barrel(list, h.x, h.y, h.z, h.w, if course == "hold" then h.y - Cove.holdFloor(h.x, h.z) + 0.3 else 3, tag)
			if look == "barrels" then
				for k = 1, 3 do
					local a = k * 2.1 + i
					local top = h.y - 0.9 - 0.4 * k
					local bx, bz = h.x + math.cos(a) * (h.w * 0.9), h.z + math.sin(a) * (h.w * 0.9)
					barrel(list, bx, top, bz, h.w * 0.8, if course == "hold" then top - Cove.holdFloor(bx, bz) + 0.3 else 3, nil, true)
				end
			end
		elseif look == "keel" or look == "plank" or look == "grating" or look == "cannon" or look == "shelf" or look == "mast" or look == "beam" then
			local col = if look == "grating" then "#5a4430" elseif look == "shelf" then "#6e573f" else "#4e3a28"
			local p = hit(list, h, course, i, col, "Wood", if look == "mast" or look == "beam" then h.w else 0.7)
			if look == "mast" or look == "beam" then
				-- The fallen mizzen topmast: a round spar (its hit a box inside it).
				p.t = 1
				local f = K.frame(h.x, h.y - h.w / 2, h.z, rotY(h.yaw))
				put(list, f, "Spar", "Cylinder", 0, 0, 0, rotY(math.pi / 2), h.d + 1, h.w + 0.2, h.w + 0.2, "#5a4026", "Wood", { tag = tag })
				put(list, f, "SparBand", "Cylinder", 0, 0, -h.d * 0.3, rotY(math.pi / 2), 0.4, h.w + 0.4, h.w + 0.4, IRON, "Metal", { tag = tag })
				put(list, f, "SparEnd", "Block", 0, 0, h.d / 2 + 0.6, ypr(0, 0, 0.6), h.w * 0.7, h.w * 0.7, 0.6, WOOD_PALE, "Wood")
				if course == "hold" then
					-- (Fallen across two wrecked crates standing on her bottom.)
					for _, e in { -1, 1 } do
						local cx, _, cz = K.at(f, 0, 0, e * (h.d / 2 - 1.2))
						local floor = Cove.holdFloor(cx, cz) - 0.3
						local top = h.y - h.w + 0.1
						crate(list, K.frame(cx, top, cz, rotY(h.yaw + e * 0.2)), 2.6, top - floor, i + 70 + e, tag)
					end
				end
			elseif look == "grating" then
				local f = K.frame(h.x, h.y, h.z, rotY(h.yaw))
				fine(true)
				for u = -h.w / 2 + 0.5, h.w / 2 - 0.4, 0.9 do
					put(list, f, "Bar", "Block", u, 0.05, 0, ID, 0.25, 0.12, h.d, "#3a2a1c", "Wood", { tag = tag })
				end
				fine(false)
				hang(h, 1.8, h.yaw, tag)
			elseif look == "cannon" then
				-- A gun on a slab of fallen deck, its carriage and barrel on top.
				local f = K.frame(h.x, h.y, h.z, rotY(h.yaw))
				put(list, f, "Carriage", "Block", 0, 0.5, 0, ID, 1.6, 1, 2.6, "#4a2f1c", "Wood")
				put(list, f, "Cannon", "Cylinder", 0, 1.3, 0.2, rotY(math.pi / 2), 3.4, 0.9, 0.9, IRON, "Metal")
				put(list, f, "Muzzle", "Cylinder", 0, 1.3, 1.95, rotY(math.pi / 2), 0.35, 1.15, 1.15, IRON, "Metal")
				for _, c in { { -0.9, -0.9 }, { 0.9, -0.9 }, { -0.9, 0.9 }, { 0.9, 0.9 } } do
					put(list, f, "Truck", "Cylinder", c[1], 0.2, c[2], ID, 0.25, 0.7, 0.7, "#3a2416", "Wood")
				end
				put(list, f, "Slab", "Block", 0, -2.2, 0, ID, h.w + 0.4, 3.6, h.d + 0.4, "#4e3a28", "Wood")
			elseif look == "shelf" then
				-- The shelf against the aft bulkhead: the doubloon's chest on it.
				local f = K.frame(h.x, h.y, h.z, rotY(h.yaw))
				put(list, f, "Bracket", "Block", 0, -1.2, -h.d / 2 + 1, ypr(0, -0.6, 0), 0.5, 2.6, 0.5, WOOD_DARK, "Wood")
				put(list, f, "Bracket", "Block", 0, -1.2, h.d / 2 - 1, ypr(0, 0.6, 0), 0.5, 2.6, 0.5, WOOD_DARK, "Wood")
				local chest = K.sub(f, -0.4, 0, -3.5, rotY(math.pi / 2))
				put(list, chest, "ChestBox", "Block", 0, 0.75, 0, ID, 2.6, 1.5, 1.6, "#5a3a20", "Wood", { solid = true })
				put(list, chest, "ChestLid", "Block", 0, 1.75, -0.7, ypr(0, -1.1, 0), 2.6, 0.3, 1.6, "#6b4526", "Wood")
				put(list, chest, "ChestBand", "Block", -0.9, 0.75, 0, ID, 0.2, 1.55, 1.65, IRON, "Metal")
				put(list, chest, "ChestBand", "Block", 0.9, 0.75, 0, ID, 0.2, 1.55, 1.65, IRON, "Metal")
				local cx, cy, cz = K.at(chest, 0, 1.55, 0)
				Wreck.coin(list, cx, cy, cz, "d1")
				put(list, f, "Tag", "Block", 0.6, 0.02, 1.5, rotY(0.3), 1.4, 0.05, 1, "#efe3c2", "Fabric", { text = "PROPERTY OF THE SALTWIND", textFace = "Top", tc = "#3a2a14", font = "hand" })
			end
			if look == "keel" then
				-- The keel's splintered end sticking up out of the water.
				local f = K.frame(h.x, h.y, h.z, rotY(h.yaw))
				put(list, f, "Splinter", "Wedge", 0, 0.6, h.d / 2 + 0.6, ID, h.w * 0.8, 1.2, 1.2, WOOD_PALE, "Wood")
				local deep = h.y - Cove.holdFloor(h.x, h.z) + 0.3
				put(list, f, "Under", "Block", 0, -0.4 - (deep - 0.4) / 2, 0, ID, h.w - 0.2, deep - 0.4, h.d - 0.4, "#3a2a1c", "Wood")
			end
		elseif look == "net" or look == "hang" or look == "cask" or look == "block" then
			local f = K.frame(h.x, h.y, h.z, rotY(h.yaw))
			if look == "cask" then
				local p = hit(list, h, course, i, "#6e4d2c", "Wood", 0.3)
				p.t = 1
				put(list, f, "Cask", "Cylinder", 0, -1.4, 0, UP, 2.8, h.w, h.w, "#6e4d2c", "Wood", { tag = tag })
				put(list, f, "Hoop", "Cylinder", 0, -0.4, 0, UP, 0.25, h.w + 0.1, h.w + 0.1, IRON, "Metal", { tag = tag })
				put(list, f, "Hoop", "Cylinder", 0, -2.4, 0, UP, 0.25, h.w + 0.1, h.w + 0.1, IRON, "Metal", { tag = tag })
			elseif look == "block" then
				-- A big tackle block, its wooden shell and sheave.
				local p = hit(list, h, course, i, "#5a4026", "Wood", 0.6)
				p.t = 0
				put(list, f, "Shell", "Block", 0, -1.4, 0, ID, h.w - 0.4, 2.2, h.d - 0.8, "#6e4d2c", "Wood")
				put(list, f, "Sheave", "Cylinder", 0, -1.4, 0, ID, h.w - 0.2, 1.6, 1.6, IRON, "Metal")
			else
				local p = hit(list, h, course, i, "#8a6a45", "WoodPlanks", 0.5)
				p.t = 1
				crate(list, f, math.min(h.w, h.d), 3, i, tag)
				-- The net round it.
				fine(true)
				for _, u in { -1, 1 } do
					rope(list, f, u * h.w / 2, 0.2, -h.d / 2, u * h.w / 2, -3.1, -h.d / 2)
					rope(list, f, u * h.w / 2, 0.2, h.d / 2, u * h.w / 2, -3.1, h.d / 2)
				end
				rope(list, f, -h.w / 2, -1.5, -h.d / 2 - 0.05, h.w / 2, -1.5, -h.d / 2 - 0.05)
				rope(list, f, -h.w / 2, -1.5, h.d / 2 + 0.05, h.w / 2, -1.5, h.d / 2 + 0.05)
				fine(false)
			end
			hang(h, if look == "block" then 0.4 else 1.2, h.yaw, tag)
		elseif look == "spar" or look == "crumble" or look == "cover" or look == "yard" then
			-- A broken yard (spar) hanging level on its ropes; a "crumble" (or the hold's "cover") is
			-- a rotten hatch cover.
			if look == "crumble" or look == "cover" then
				hit(list, h, course, i, "#5c4a36", "Wood", 0.5)
				local f = K.frame(h.x, h.y, h.z, rotY(h.yaw))
				fine(true)
				for u = -h.w / 2 + 0.6, h.w / 2 - 0.5, 1.1 do
					put(list, f, "Slat", "Block", u, 0.04, 0, ID, 0.9, 0.1, h.d - 0.2, "#4a3a2a", "Wood", { tag = tag })
				end
				fine(false)
				hang(h, 1.4, h.yaw, tag)
			else
				local p = hit(list, h, course, i, "#5a4026", "Wood", math.min(h.w, h.d))
				p.t = 1
				local f = K.frame(h.x, h.y - math.min(h.w, h.d) / 2, h.z, rotY(h.yaw))
				local long = math.max(h.w, h.d)
				local r = if h.w > h.d then ID else rotY(math.pi / 2)
				put(list, f, "Spar", "Cylinder", 0, 0, 0, r, long + 0.6, math.min(h.w, h.d) + 0.25, math.min(h.w, h.d) + 0.25, "#5a4026", "Wood", { tag = tag })
				if look ~= "yard" then
					hang(h, long * 0.35, h.yaw + (if h.w > h.d then 0 else math.pi / 2), tag)
				end
			end
		elseif look == "stump" then
			-- The mizzen's snapped stump: down to the keel, its top jagged.
			local p = hit(list, h, course, i, "#5a4026", "Wood", 0.4)
			p.t = 0
			local _, fy = Cove.world("stern", Cove.MIZZEN.s, 0, 0)
			put(list, nil, "Mast", "Cylinder", h.x, (h.y + fy) / 2, h.z, UP, h.y - fy, h.w, h.w, "#5a4026", "Wood", { solid = true })
			for k = 0, 4 do
				local a = k / 5 * math.pi * 2
				put(list, nil, "Jag", "Wedge", h.x + math.cos(a) * h.w * 0.3, h.y + 0.45, h.z + math.sin(a) * h.w * 0.3, rotY(-a + math.pi / 2), 0.5, 0.9 + 0.6 * hash(k, 3), 0.6, WOOD_PALE, "Wood")
			end
			put(list, nil, "MastBand", "Cylinder", h.x, h.y - 1.4, h.z, UP, 0.4, h.w + 0.25, h.w + 0.25, IRON, "Metal")
		elseif look == "foretop" or look == "maintop" or look == "cross" or look == "nest" or look == "top" then
			-- Mast platforms: drawn with the masts.
		end
	end
end

-- The checkpoint's flag: the Saltwind's colours on a pole.
function Wreck.flag(list: { Piece }, h: any)
	local f = K.frame(h.x, h.y, h.z, rotY(h.yaw))
	local u = h.w / 2 - 0.4
	put(list, f, "FlagPole", "Cylinder", u, 3, -h.d / 2 + 0.4, UP, 6, 0.25, 0.25, "#3a2a1c", "Wood")
	put(list, f, "Flag", "Block", u, 5.1, -h.d / 2 + 0.4 + 1.4, ypr(0, 0, 0.05), 0.08, 1.8, 2.6, "#1a2a44", "Fabric", { text = "✓", textFace = "Right", tc = "#e0b84f" })
	put(list, f, "Flag", "Block", u, 5.1, -h.d / 2 + 0.4 + 1.4, ypr(0, 0, 0.05), 0.1, 1.8, 2.6, "#1a2a44", "Fabric", { t = 1, text = "✓", textFace = "Left", tc = "#e0b84f" })
end

-- ---------------------------------------------------------------------------------------------
-- The masts and rigging.

-- The line overhead the rig's hanging spars ride on: from the foremast's head to the mainmast's
-- crosstrees.
local function stayAt(x: number, z: number): (number, number, number)
	local fm, mm = Cove.FOREMAST, Cove.MAINMAST
	local ax, ay, az = Cove.mastAt(fm, fm.h)
	local bx, by, bz = Cove.mastAt(mm, mm.cross + 1)
	local dx, dz = bx - ax, bz - az
	local t = math.clamp(((x - ax) * dx + (z - az) * dz) / (dx * dx + dz * dz), 0, 1)
	return ay + (by - ay) * t, ax + dx * t, az + dz * t
end
Wreck.stayAt = stayAt

-- The topgallant yard, torn loose and swung out ahead of the mainmast over the last hops (the cask,
-- the spar and the block hang from it): BOOM_A ahead of the mast, BOOM_UP over its crosstrees, from
-- w = BOOM_W0 to BOOM_W1 across.
local BOOM_A, BOOM_UP, BOOM_W0, BOOM_W1 = -6.4, 16.6, -16.5, 2
local function boomFrame(): Frame
	local mm = Cove.MAINMAST
	local x, y, z = Cove.mastAt(mm, mm.cross)
	return K.frame(x, y, z, rotY(Cove.DECK_DIR - math.pi / 2))
end

-- A round platform (top, crosstrees, crow's nest), level, its top at the hop's.
local function platform(list: { Piece }, h: any, rim: string)
	local f = K.frame(h.x, h.y, h.z, rotY(h.yaw))
	local r = h.w / 2
	if h.round then
		put(list, nil, "Hit", "Cylinder", h.x, h.y - 0.35, h.z, UP, 0.7, h.w, h.w, "#5c4632", "Wood", { solid = true })
		put(list, f, "Rim", "Cylinder", 0, -0.75, 0, UP, 0.5, h.w + 0.4, h.w + 0.4, WOOD_DARK, "Wood")
		-- Planks across its top, and the trestle under it.
		fine(true)
		for u = -r + 0.7, r - 0.6, 1.2 do
			local len = 2 * math.sqrt(math.max(0, r * r - u * u)) - 0.3
			put(list, f, "TopPlank", "Block", u, 0.02, 0, ID, 1.1, 0.06, len, "#6e573f", "Wood")
		end
		fine(false)
		for _, a in { 0, math.pi / 2 } do
			put(list, f, "Trestle", "Block", 0, -1.3, 0, rotY(a), 0.9, 1, h.w - 0.3, WOOD_DARK, "Wood")
		end
	elseif h.hatch then
		-- A lubber's hole where the ladder comes up (climbing up into a solid floor is a dead
		-- end: your head meets its underside): the floor in up to four pieces round the hole.
		local q = h.hatch :: { number } -- a0, a1, o0, o1 in the platform's frame
		local W, D = h.w / 2, h.d / 2
		local rects = { { -W, W, -D, q[3] }, { -W, W, q[4], D }, { -W, q[1], q[3], q[4] }, { q[2], W, q[3], q[4] } }
		for _, rc in rects do
			if rc[2] - rc[1] > 0.05 and rc[4] - rc[3] > 0.05 then
				put(list, f, "Hit", "Block", (rc[1] + rc[2]) / 2, -0.35, (rc[3] + rc[4]) / 2, ID, rc[2] - rc[1], 0.7, rc[4] - rc[3], "#5c4632", "Wood", { solid = true })
			end
		end
	else
		put(list, nil, "Hit", "Block", h.x, h.y - 0.35, h.z, rotY(h.yaw), h.w, 0.7, h.d, "#5c4632", "Wood", { solid = true })
	end
	if rim == "rail" then
		-- A rope rail on posts round the rim, open toward the way on (gap).
		local n = 10
		for k = 0, n - 1 do
			local a = k / n * math.pi * 2
			local px, pz = math.cos(a) * (r - 0.3), math.sin(a) * (r - 0.3)
			put(list, f, "RailPost", "Block", px, 1.1, pz, ID, 0.3, 2.2, 0.3, WOOD_DARK, "Wood")
		end
	elseif rim == "nest" then
		-- The crow's nest: a barrel of staves round its rim, a gap to climb in by.
		local n = 16
		for k = 0, n - 1 do
			local a = k / n * math.pi * 2
			if math.abs(((a - math.pi) + math.pi) % (2 * math.pi) - math.pi) > 0.55 then
				local px, pz = math.cos(a) * (r - 0.2), math.sin(a) * (r - 0.2)
				put(list, f, "Stave", "Block", px, 1.3, pz, rotY(-a), 0.35, 2.6, r * 2 * math.pi / n + 0.1, "#6e4d2c", "Wood", { solid = true })
			end
		end
		-- (Its hoops in lengths round the staves: each one whole cylinder was a lid over the nest.)
		for k = 0, n - 1 do
			local a = k / n * math.pi * 2
			if math.abs(((a - math.pi) + math.pi) % (2 * math.pi) - math.pi) > 0.55 then
				for _, y in { 2.3, 0.4 } do
					put(list, f, "NestHoop", "Block", math.cos(a) * r, y, math.sin(a) * r, rotY(-a), 0.14, 0.25, (r + 0.07) * 2 * math.tan(math.pi / n) + 0.02, IRON, "Metal")
				end
			end
		end
	end
end

local function masts(list: { Piece })
	local f = Cove.BOW
	local fm, mm = Cove.FOREMAST, Cove.MAINMAST
	for _, m in { fm, mm } do
		local a = m.s - Cove.BREAK_BOW
		local foot = Cove.depth(m.s) + (if m.s >= Cove.FORECASTLE.s0 then Cove.FORECASTLE.rise else 0)
		-- The mast in three lengths, each thinner: lower mast, topmast, its snapped topgallant.
		local splits = { { 0, m.top + 2, 2.4 }, { m.top - 3, m.cross + 3, 1.8 }, { m.cross - 2, m.h, 1.3 } }
		for _, p in splits do
			local y0, y1, d = foot + p[1], foot + p[2], p[3]
			put(list, f, "Mast", "Cylinder", a, (y0 + y1) / 2, 0, UP, y1 - y0, d, d, "#5a4026", "Wood", { solid = true })
			put(list, f, "MastBand", "Cylinder", a, y1 - 1.2, 0, UP, 0.35, d + 0.2, d + 0.2, IRON, "Metal")
		end
		-- The snapped top: a jagged end.
		for k = 0, 3 do
			local ang = k / 4 * math.pi * 2
			put(list, f, "Jag", "Wedge", a + math.cos(ang) * 0.35, foot + m.h + 0.5, math.sin(ang) * 0.35, rotY(-ang), 0.45, 1 + 0.7 * hash(k, m.s), 0.5, WOOD_PALE, "Wood")
		end
		-- Shrouds: from the chain plates at the hull's side up to the top's rim, ratlines across.
		for _, side in { -1, 1 } do
			-- (Up to the platforms' rims: those are a player's size, not the ship's.)
			local tops = { { m.top, 4.2 / SIZE }, { m.cross, 2.6 / SIZE } }
			for j, tp in tops do
				local topY = foot + tp[1]
				local lowY = if j == 1 then Cove.depth(m.s) + bulwark(m.s) else foot + m.top
				local lowW = if j == 1 then side * (Cove.beam(m.s) * Cove.section(1) + 0.4) else side * 4.2 / SIZE
				local lines = {}
				for k = -1.5, 1.5, 1 do
					local x1, y1, z1 = a + k * 1.6, lowY, lowW
					local x2, y2, z2 = a + k * 0.4, topY, side * tp[2]
					rope(list, f, x1, y1, z1, x2, y2, z2, 0.25, true)
					table.insert(lines, { x1, y1, z1, x2, y2, z2 })
				end
				-- Ratlines (fine): horizontal steps across the shrouds.
				local rows = math.floor((topY - lowY) / 1.5)
				for r = 1, rows - 1 do
					local t = r / rows
					local p1, p2 = lines[1], lines[#lines]
					rope(list, f, p1[1] + (p1[4] - p1[1]) * t, p1[2] + (p1[5] - p1[2]) * t, p1[3] + (p1[6] - p1[3]) * t, p2[1] + (p2[4] - p2[1]) * t, p2[2] + (p2[5] - p2[2]) * t, p2[3] + (p2[6] - p2[3]) * t, 0.12)
				end
				if j == 1 then
					-- (Reaching in as far as her side is here: she's narrower toward the bow.)
					local inW = if m == fm then 2.6 else 1.9
					-- The chain plate and deadeyes on the hull's side.
					put(list, f, "Channel", "Block", a, lowY - 0.6, lowW - side * (inW - 1) / 2, ID, 6, 0.5, inW, WOOD_DARK, "Wood")
				end
			end
		end
		-- Yards: the lower yard with its sail furled (torn loose in places).
		local yardY = foot + m.top - 4
		local span = if m == mm then 15 else 12
		put(list, f, "Yard", "Cylinder", a - 1.6, yardY, 0, rotY(math.pi / 2), span * 2, 1, 1, "#5a4026", "Wood")
		put(list, f, "Furled", "Cylinder", a - 1.4, yardY - 0.7, 0, rotY(math.pi / 2), span * 1.7, 1.4, 1.4, CANVAS[1], "Fabric")
		-- A torn length hanging down from it, ragged at the bottom.
		for k = 1, 4 do
			local u = (k - 2.5) * span * 0.32
			local len = 4 + 8 * hash(k, m.s, 2)
			put(list, f, "Sail", "Block", a - 1.9, yardY - 1 - len / 2, u, ypr(0, (hash(k, m.s, 3) - 0.5) * 0.25, (hash(k, m.s, 4) - 0.5) * 0.1), 0.12, len, span * 0.28, CANVAS[1 + k % #CANVAS], "Fabric", { t = 0.05 })
		end
	end
	-- The main topsail yard (a hop: Cove.RIG "yard") with its torn topsail hanging under it, the
	-- full yard across.
	do
		local yard = nil
		for _, h in Cove.RIG do
			if h.look == "yard" then
				yard = h
			end
		end
		if yard then
			local mx, _, mz = Cove.mastAt(mm, mm.cross)
			local f2 = K.frame(mx, yard.y - 0.95, mz, rotY(yard.yaw))
			-- (The port half is the hop; the starboard half the rest of the yard.)
			put(list, f2, "Yard", "Cylinder", 0, 0, 0, ID, 30 * SIZE, 1.9, 1.9, "#5a4026", "Wood", { solid = true })
			for k = 1, 6 do
				local u = (k - 3.5) * 4.3 * SIZE
				local len = (5 + 7 * hash(k, 9, 2)) * SIZE
				-- (Hung from its top edge, just under the yard.)
				local pitch = 0.08 + (hash(k, 9, 3) - 0.5) * 0.2
				put(list, f2, "Topsail", "Block", u, -0.4 - math.cos(pitch) * len / 2, 0.85 - math.sin(pitch) * len / 2, ypr(0, pitch, 0), 4.1 * SIZE, len, 0.12, CANVAS[1 + k % #CANVAS], "Fabric", { t = 0.05 })
			end
		end
	end
	-- The platforms (hops of their own).
	for _, h in Cove.RIG do
		if h.look == "foretop" or h.look == "maintop" then
			platform(list, h, "rail")
		elseif h.look == "cross" then
			-- (The mainmast's ladder tops out at it: a lubber's hole over where you hang on it.)
			for _, l in Cove.RIG do
				if l.kind == "ladder" and math.abs(l.y - h.y) < 0.5 and (l.x - h.x) ^ 2 + (l.z - h.z) ^ 2 < 25 then
					local r = rotY(h.yaw)
					local ax, _, az = K.apply(r, 1, 0, 0)
					local ox, _, oz = K.apply(r, 0, 0, 1)
					local la, lo = (l.x - h.x) * ax + (l.z - h.z) * az, (l.x - h.x) * ox + (l.z - h.z) * oz
					-- (You hang on its face away from the mast, 1 to 3.2 off its middle.)
					local face = l.face or { l.x - h.x, l.z - h.z }
					local cl = math.sqrt(face[1] ^ 2 + face[2] ^ 2)
					local cx, cz = face[1] / cl, face[2] / cl
					local da, dO = cx * ax + cz * az, cx * ox + cz * oz
					local a0, a1 = la + math.min(da * 0.95, da * 3.2) - 1.4, la + math.max(da * 0.95, da * 3.2) + 1.4
					local o0, o1 = lo + math.min(dO * 0.95, dO * 3.2) - 1.4, lo + math.max(dO * 0.95, dO * 3.2) + 1.4
					-- (Only the lengthwise side grows by the climber's width: trim the other back.)
					if math.abs(da) > math.abs(dO) then
						a0, a1 = la + math.min(da * 0.95, da * 3.2), la + math.max(da * 0.95, da * 3.2)
					else
						o0, o1 = lo + math.min(dO * 0.95, dO * 3.2), lo + math.max(dO * 0.95, dO * 3.2)
					end
					h = table.clone(h)
					h.hatch = { math.max(a0, -h.w / 2), math.min(a1, h.w / 2), math.max(o0, -h.d / 2), math.min(o1, h.d / 2) }
				end
			end
			platform(list, h, "none")
			-- Crosstrees: two timbers each way under it.
			local f2 = K.frame(h.x, h.y - 0.9, h.z, rotY(h.yaw))
			put(list, f2, "Crosstree", "Block", 0, 0, 0, ID, 8, 0.6, 0.8, WOOD_DARK, "Wood")
			put(list, f2, "Crosstree", "Block", 0, 0, 0, ID, 0.8, 0.6, 8, WOOD_DARK, "Wood")
		elseif h.look == "nest" then
			platform(list, h, "nest")
			Wreck.key(list, h.x + 1.2, h.y, h.z - 0.8)
			-- Tam's carving inside the staves.
			put(list, nil, "Carving", "Block", h.x, h.y + 1.6, h.z + h.w / 2 - 0.5, rotY(math.pi), 2.4, 0.9, 0.05, "#6e4d2c", "Wood", { text = "KEPT IT SAFE, CAP'N - TAM", textFace = "Back", tc = "#ecd6a4", font = "hand" })
		end
	end
	-- The swung-out yard over the cask, the spar and the block: lashed to a strut off the masthead,
	-- lifts from the mast's top out to its ends.
	do
		local g = boomFrame()
		put(list, g, "Boom", "Cylinder", BOOM_A, BOOM_UP, (BOOM_W0 + BOOM_W1) / 2, rotY(math.pi / 2), BOOM_W1 - BOOM_W0, 0.9, 0.9, "#5a4026", "Wood")
		put(list, g, "BoomStrut", "Cylinder", BOOM_A / 2, BOOM_UP - 0.1, 0, ID, -BOOM_A + 1.4, 0.7, 0.7, "#5a4026", "Wood")
		put(list, g, "Lashing", "Cylinder", BOOM_A, BOOM_UP, 0, rotY(math.pi / 2), 0.9, 1.1, 1.1, "#6b5a3e", "Fabric")
		for _, w in { BOOM_W0 + 0.5, BOOM_W1 - 0.4 } do
			put(list, g, "MastBand", "Cylinder", BOOM_A, BOOM_UP, w, rotY(math.pi / 2), 0.35, 1.1, 1.1, IRON, "Metal")
			rope(list, g, 0, (mm.h - mm.cross) * SIZE - 0.3, 0, BOOM_A, BOOM_UP + 0.3, w, 0.2, true)
		end
	end
	-- The stay the hanging spars ride on, and the forestay down to the bowsprit.
	do
		local ax, ay, az = Cove.mastAt(fm, fm.h)
		local bx, by, bz = Cove.mastAt(mm, mm.cross + 1)
		rope(list, nil, ax, ay, az, bx, by, bz, 0.35, true)
	end
	-- The bowsprit, the jib boom, the figurehead, the anchors at the cat-heads.
	do
		local s = 123
		local a = s - Cove.BREAK_BOW
		local y = Cove.depth(s) + Cove.FORECASTLE.rise
		local tip = K.sub(f, a, y, 0, K.rotZ(0.3))
		-- (Snapped off short, its jib boom gone: whole, at her size, it ran into the cliff.)
		put(list, tip, "Bowsprit", "Cylinder", 6, 0, 0, ID, 14, 1.6, 1.6, "#5a4026", "Wood", { solid = true })
		put(list, tip, "SpritBand", "Cylinder", 10.5, 0, 0, ID, 0.4, 1.9, 1.9, IRON, "Metal")
		for k = 0, 3 do
			local ang = k / 4 * math.pi * 2 + 0.4
			put(list, tip, "Jag", "Wedge", 13.3, math.cos(ang) * 0.4, math.sin(ang) * 0.4, ypr(0, 0, -math.pi / 2), 0.5, 0.9 + 0.6 * hash(k, 7), 0.5, WOOD_PALE, "Wood")
		end
		local fx, fy, fz = K.at(tip, 12.6, 0.4, 0)
		local hx, hy, hz = Cove.mastAt(fm, fm.h - 1)
		rope(list, nil, hx, hy, hz, fx, fy, fz, 0.3, true)
		-- The figurehead: a sea-maiden in gilt under the bowsprit, arms back, hair streaming.
		local fh = K.sub(f, 125.6 - Cove.BREAK_BOW, Cove.depth(125) - 1.2, 0, K.rotZ(-0.5))
		put(list, fh, "Figure", "Ball", 0, 0, 0, ID, 2.2, 4.4, 1.8, "#e8e0d0", "SmoothPlastic")
		put(list, fh, "Head", "Ball", 0.3, 2.9, 0, ID, 1.4, 1.6, 1.3, "#e8e0d0", "SmoothPlastic")
		put(list, fh, "Hair", "Ball", -0.3, 2.9, 0, ID, 1.6, 1.8, 1.4, "#c9a24a", "Metal")
		put(list, fh, "Hair", "Block", -1, 1.6, 0, ypr(0, 0, 0.5), 0.6, 2.6, 1.1, "#c9a24a", "Metal")
		put(list, fh, "Gown", "Wedge", 0, -2.8, 0, rotZ(math.pi), 1.8, 2.4, 1.6, "#c9a24a", "Metal")
		for _, side in { -1, 1 } do
			put(list, fh, "Arm", "Block", -0.6, 0.9, side * 1.05, ypr(0, 0, 0.7), 0.5, 2.4, 0.5, "#e8e0d0", "SmoothPlastic")
		end
		put(list, fh, "Scroll", "Block", -1.2, -1.2, 0, ypr(0, 0, 0.3), 0.5, 3.6, 1.6, "#c9a24a", "Metal")
		-- Anchors at each bow.
		for _, side in { -1, 1 } do
			local s2 = 116
			local aa = s2 - Cove.BREAK_BOW
			local bw = Cove.beam(s2) * Cove.section(1)
			local an = K.sub(f, aa, Cove.depth(s2) - 4, side * (bw + 0.8))
			put(list, an, "Cathead", "Block", 0, 4.6, -side * 0.4, ID, 1, 0.8, 2.2, WOOD_DARK, "Wood")
			put(list, an, "Shank", "Block", 0, 0.6, 0, ypr(0, 0, 0.1), 0.6, 6, 0.6, IRON, "Metal")
			put(list, an, "Stock", "Block", 0, 3.2, 0, ID, 0.5, 0.5, 4.4, WOOD_DARK, "Wood")
			for _, k in { -1, 1 } do
				put(list, an, "Fluke", "Block", k * 1.1, -2.1, 0, ypr(0, 0, -k * 0.8), 0.55, 2.8, 0.55, IRON, "Metal")
				put(list, an, "Palm", "Wedge", k * 2.0, -1.2, 0, ypr(0, 0, -k * 0.8), 0.9, 1.1, 0.4, IRON, "Metal")
			end
		end
	end
end

-- ---------------------------------------------------------------------------------------------
-- Deck clutter and the bow's interior.

local function props(list: { Piece })
	local f = Cove.BOW
	local function onDeck(s: number, w: number, rise: number?): Frame
		return K.sub(f, s - Cove.BREAK_BOW, Cove.depth(s) + (rise or 0), w)
	end
	-- Cannons along the bow's bulwarks, run out through the ports.
	for _, s in { 70, 79, 88 } do
		for _, side in { -1, 1 } do
			local b = Cove.beam(s) * Cove.section(1)
			local g = K.sub(onDeck(s, side * (b - 2.2)), 0, 0, 0, rotY(if side > 0 then 0 else math.pi))
			put(list, g, "Carriage", "Block", 0, 0.6, 0, ID, 1.8, 1.2, 2.6, "#4a2f1c", "Wood", { solid = true })
			put(list, g, "Cannon", "Cylinder", 0, 1.5, 0.6, rotY(math.pi / 2), 3.6, 1, 1, IRON, "Metal")
			fine(true)
			for _, c in { { -0.95, -1 }, { 0.95, -1 }, { -0.95, 1 }, { 0.95, 1 } } do
				put(list, g, "Truck", "Cylinder", c[1], 0.35, c[2], ID, 0.3, 0.8, 0.8, "#3a2416", "Wood")
			end
			put(list, g, "Shot", "Ball", 0.9, 0.35, -2.2, ID, 0.7, 0.7, 0.7, IRON, "Metal")
			put(list, g, "Shot", "Ball", 0.2, 0.35, -2.4, ID, 0.7, 0.7, 0.7, IRON, "Metal")
			fine(false)
		end
	end
	-- The capstan, the ship's bell on its belfry, hatch gratings, coiled ropes, barrels and crates.
	local cap = onDeck(90, 0)
	put(list, cap, "Capstan", "Cylinder", 0, 1.2, 0, UP, 2.4, 2.6, 2.6, "#5a3a20", "Wood", { solid = true })
	put(list, cap, "CapstanHead", "Cylinder", 0, 2.6, 0, UP, 0.6, 3.2, 3.2, "#4a2f1c", "Wood")
	fine(true)
	for k = 0, 3 do
		put(list, cap, "Bar", "Block", 0, 2.7, 0, rotY(k * math.pi / 4), 7, 0.35, 0.35, "#6e573f", "Wood")
	end
	fine(false)
	local bell = onDeck(Cove.FORECASTLE.s0 + 1.5, 0, Cove.FORECASTLE.rise)
	for _, k in { -1, 1 } do
		put(list, bell, "Belfry", "Block", 0, 2.2, k * 1.3, ID, 0.5, 4.4, 0.5, "#4a2f1c", "Wood")
	end
	put(list, bell, "BelfryTop", "Block", 0, 4.6, 0, ID, 0.8, 0.5, 3.4, "#4a2f1c", "Wood")
	put(list, bell, "Bell", "Cylinder", 0, 3.6, 0, UP, 1.4, 1.3, 1.3, BRASS, "Metal")
	put(list, bell, "BellLip", "Cylinder", 0, 2.95, 0, UP, 0.25, 1.6, 1.6, BRASS, "Metal")
	for _, s in { 66, 84 } do
		local hatch = onDeck(s, 0)
		put(list, hatch, "Coaming", "Block", 0, 0.4, 0, ID, 4.2, 0.8, 5.2, "#4a2f1c", "Wood", { solid = true })
		fine(true)
		for u = -1.6, 1.7, 0.8 do
			put(list, hatch, "Grate", "Block", u, 0.85, 0, ID, 0.25, 0.12, 4.6, "#3a2a1c", "Wood")
		end
		fine(false)
	end
	for k, spot in { { 74, 4.5 }, { 95, -5.5 }, { 63, -6 }, { 100, 4 } } do
		local c = onDeck(spot[1], spot[2])
		fine(k > 2)
		put(list, c, "Coil", "Cylinder", 0, 0.35, 0, UP, 0.7, 2.6, 2.6, ROPE, "Fabric")
		put(list, c, "CoilHole", "Cylinder", 0, 0.4, 0, UP, 0.72, 1, 1, "#4a3e2b", "Fabric")
		fine(false)
	end
	do
		local x, y, z = Cove.world("bow", 86, Cove.depth(86) + 3.1 / SIZE, 7)
		barrel(list, x, y, z, 2.4, 3.1, nil, true)
		local x2, y2, z2 = Cove.world("bow", 87.5, Cove.depth(87.5) + 3.1 / SIZE, 4.8)
		barrel(list, x2, y2, z2, 2.4, 3.1, nil, true)
		local cr = onDeck(103, 4.5)
		crate(list, K.sub(cr, 0, 3, 0, rotY(0.3)), 3, 3, 7, nil, true)
		crate(list, K.sub(cr, 1, 5.4, 0.4, rotY(0.7)), 2.4, 2.4, 8, nil, true)
	end
	-- The Bosun's note nailed to the mainmast.
	do
		local mm = Cove.MAINMAST
		local a = mm.s - Cove.BREAK_BOW
		local note = K.sub(f, a + 1.3, Cove.depth(mm.s) + 4.6, 0, rotY(-math.pi / 2))
		put(list, note, "Note", "Block", 0, 0, 0, rotZ(0.04), 2.6, 1.9, 0.05, "#efe3c2", "Fabric", { text = "Storm took us. Cap'n sent young Tam up to the crow's nest with her cabin key. He never came down. - Bosun Pike", textFace = "Front", tc = "#3a2a14", font = "hand" })
		put(list, note, "Nail", "Ball", 0, 0.8, -0.05, ID, 0.15, 0.15, 0.15, IRON, "Metal")
	end
	-- A lantern on the forecastle rail (lit), and one on the stern's quarterdeck.
	for _, spot in { { "bow", 119, -3.5, Cove.FORECASTLE.rise + 1.6 / SIZE }, { "stern", 2, 5, Cove.QUARTER.rise + 1.6 / SIZE } } do
		local x, y, z = Cove.world(spot[1], spot[2], Cove.depth(spot[2]) + spot[4], spot[3])
		Wreck.lantern(list, x, y, z)
		if spot[1] == "stern" then
			-- (On a bitt: a short capped post up from the deck.)
			put(list, nil, "Bitt", "Block", x, y - 1.15, z, ID, 0.7, 1.6, 0.7, WOOD_DARK, "Wood")
			put(list, nil, "BittCap", "Block", x, y - 0.36, z, ID, 1.05, 0.2, 1.05, WOOD_PALE, "Wood")
		end
	end
	-- The bow's inside (seen through the hole in her side and her broken end): a floor over the
	-- water, the bulkheads closing it in, a few crates and hammocks.
	do
		local y = 4.2
		for s = 64, 98, 6 do
			local b = Cove.beam(s + 3) * Cove.section(y / Cove.depth(s + 3)) - 0.9
			put(list, f, "Orlop", "Block", s + 3 - Cove.BREAK_BOW, y - 0.3, 0, ID, 6, 0.6, b * 2, "#3e2f22", "Wood", { solid = true })
		end
		for _, s in { 64, 100 } do
			local b = Cove.beam(s) * Cove.section(0.8)
			put(list, f, "Bulkhead", "Block", s - Cove.BREAK_BOW, y + 4.5, 0, ID, 0.6, 9, b * 2 - 1, "#2e231a", "Wood", { solid = true })
		end
		crate(list, K.sub(f, 72 - Cove.BREAK_BOW, y + 3, -3.5, rotY(0.2)), 3, 3, 3, nil, true)
		crate(list, K.sub(f, 75 - Cove.BREAK_BOW, y + 2.6, -1, rotY(-0.3)), 2.6, 2.6, 4, nil, true)
		local bx, by, bz = Cove.world("bow", 78, y + 3 / SIZE, 3)
		barrel(list, bx, by, bz, 2.4, 3, nil, true)
		fine(true)
		for _, s in { 82, 88, 94 } do
			local hm = K.sub(f, s - Cove.BREAK_BOW, Cove.depth(s) - 2.5, 0)
			put(list, hm, "Hammock", "Ball", 0, 0, 0, ID, 1.4, 0.6, 6, "#bfb39a", "Fabric")
			rope(list, hm, 0, 0.1, -3, 0, 1.7, -4.5)
			rope(list, hm, 0, 0.1, 3, 0, 1.7, 4.5)
		end
		fine(false)
		put(list, f, "Dark", "Block", 82 - Cove.BREAK_BOW, Cove.depth(82) - 1, 0, ID, 34, 0.4, 16, "#120e0a", "SmoothPlastic")
	end
end

function Wreck.lantern(list: { Piece }, x: number, y: number, z: number, lit: boolean?)
	local f = K.frame(x, y, z)
	put(list, f, "LanternCap", "Cylinder", 0, 1.15, 0, UP, 0.3, 0.9, 0.9, IRON, "Metal")
	-- Warm glass with the flame burning inside it, iron bars round it. (The whole glass was
	-- neon and read as a plain yellow block across the grotto; Studio walk, 2026-12-21.)
	put(list, f, "LanternGlass", "Cylinder", 0, 0.5, 0, UP, 1.1, 0.75, 0.75, "#ffe2a6", "Glass", { t = 0.45 })
	if lit ~= false then
		put(list, f, "LanternFlame", "Ball", 0, 0.45, 0, ID, 0.32, 0.32, 0.32, "#ffb347", "Neon", { light = { colour = "#ffb347", range = 18, brightness = 1.3 } })
	end
	for k = 0, 3 do
		local ang = k * math.pi / 2 + math.pi / 4
		put(list, f, "LanternBar", "Block", math.cos(ang) * 0.38, 0.5, math.sin(ang) * 0.38, ID, 0.07, 1.1, 0.07, IRON, "Metal")
	end
	put(list, f, "LanternBase", "Cylinder", 0, -0.15, 0, UP, 0.25, 0.9, 0.9, IRON, "Metal")
	put(list, f, "LanternRing", "Cylinder", 0, 1.55, 0, ID, 0.08, 0.5, 0.5, IRON, "Metal")
end

-- ---------------------------------------------------------------------------------------------
-- The hold's water.

local function water(list: { Piece })
	local f = Cove.STERN
	local y = Cove.HOLD_WATER
	-- Inside the stern half's hull, from the aft bulkhead to the break (its top: the hold's water).
	for s = 16, 41, 5 do
		local s1 = math.min(41, s + 5)
		local b = Cove.beam(s) * Cove.section(0.45) - 0.6
		local x, _, z = K.at(f, (s + s1) / 2 - Cove.BREAK_STERN, 0, 0)
		local hx, _, hz = K.apply(f.r, 1, 0, 0)
		put(list, nil, "HoldWater", "Block", x, y - 0.5, z, rotY(math.atan2(hx, hz) - math.pi / 2), (s1 - s) * SIZE + 0.2, 1, b * 2 * SIZE, "#1f3a40", "Glass", { t = 0.25, tag = "tide:hold" })
	end
	-- The bulkhead at the break, stove in: what's left of it stands just over high tide (Cove.TIDE),
	-- so the hold's water rises behind it and never stands as a wall at her broken end. Jagged
	-- planks across her, their tops a hop over the water at low tide.
	do
		local top = Cove.HOLD_WATER + Cove.TIDE.hold + 0.5
		local foot = Cove.WATER - 7
		local hx, _, hz = K.apply(f.r, 1, 0, 0)
		local yaw = math.atan2(hx, hz) - math.pi / 2
		local half = Cove.beam(Cove.BREAK_STERN - 0.5) * Cove.section(0.45) * SIZE
		local n = 7
		for k = 1, n do
			local w = -half + (k - 0.5) * (2 * half / n)
			local x, _, z = K.at(f, 0.35, 0, w / SIZE)
			local t = top + (hash(k, 9, 41) - 0.3) * 0.9
			put(list, nil, "BrokenBulkhead", "Block", x, (foot + t) / 2, z, rotY(yaw + (hash(k, 8, 41) - 0.5) * 0.06), 0.8, t - foot, 2 * half / n + 0.05, "#3a2c1f", "WoodPlanks", { solid = true })
		end
	end
	-- The aft bulkhead: down from the landing into the water.
	local s = 16
	local b = Cove.beam(s) * Cove.section(0.6)
	put(list, f, "Bulkhead", "Block", s - Cove.BREAK_STERN - 0.3, Cove.depth(s) / 2 + 2, 0, ID, 0.6, Cove.depth(s) - 2.5, b * 2 - 1, "#3a2c1f", "Wood", { solid = true })
	-- Floating flotsam (fine): planks, a hat, bottles.
	fine(true)
	for k = 1, 9 do
		local a = -24 + 22 * hash(k, 1, 31)
		local w = (hash(k, 2, 31) - 0.5) * 12
		local x, _, z = K.at(f, a, 0, w)
		put(list, nil, "Flotsam", "Block", x, y + 0.05, z, rotY(hash(k, 3, 31) * 6), 0.4 + 1.4 * hash(k, 4, 31), 0.15, 0.4, "#5b4430", "Wood", { tag = "tide:hold" })
	end
	fine(false)
end

-- ---------------------------------------------------------------------------------------------
-- The beach: flotsam, the old camp, the warning sign, boulders at the cliff's foot, the smugglers'
-- stair up the cliff, the waterfall and its pool.

local function ground(x: number, z: number): number
	return Landscape.sample(x, z).h
end

-- The smugglers' stair: flights zig-zagging up the cliff's face at the beach's north end, on
-- timber legs, a landing at each turn, rope rails; the top a gangway onto the cliff.
Wreck.STAIR_V = -62
local function stair(list: { Piece })
	local C = Landscape.COVE
	local v0 = Wreck.STAIR_V
	local foot = Landscape.coveFoot(v0)
	local u = foot - 3.4 -- the stair's line, clear of the face
	local top = Landscape.sample(C.x + foot + 12, C.z + v0).h
	local base = ground(C.x + u, C.z + v0)
	local flights = 4
	local rise = (top - base) / flights
	local run = rise / 0.62 -- about 32 degrees
	local z0 = C.z + v0 - run / 2
	for k = 0, flights - 1 do
		local dir = if k % 2 == 0 then 1 else -1
		local y0, y1 = base + k * rise, base + (k + 1) * rise
		local za = if dir > 0 then z0 else z0 + run
		local zb = za + dir * run
		local x = C.x + u - (k % 2) * 3.4
		-- The ramp (solid, under the treads) and the treads.
		beam(list, nil, "StairRamp", "Block", x, y0 - 0.3, za, x, y1 - 0.3, zb, 0.4, "#5a4430", "Wood", { solid = true, t = 1 }, 3)
		-- Two stringers under the treads' ends, so the treads sit on something you can see.
		for _, sx in { -1.45, 1.45 } do
			beam(list, nil, "Stringer", "Block", x + sx, y0 - 0.55, za, x + sx, y1 - 0.55, zb, 0.6, WOOD_DARK, "Wood", nil, 0.3)
		end
		local steps = math.floor(run / 1.4)
		for j = 0, steps - 1 do
			local t = (j + 0.5) / steps
			put(list, nil, "Tread", "Block", x, y0 + (y1 - y0) * t - 0.2, za + (zb - za) * t, ID, 3, 0.3, 1.3, if j % 2 == 0 then "#7a6248" else "#6e573f", "Wood")
		end
		-- Legs down to the ground (or the flight below).
		for _, t in { 0.25, 0.75 } do
			local ly, lz = y0 + (y1 - y0) * t, za + (zb - za) * t
			local g = ground(x, lz)
			put(list, nil, "Leg", "Block", x - 1.3, (ly + g) / 2 - 0.4, lz, ID, 0.5, ly - g, 0.5, WOOD_DARK, "Wood")
		end
		-- The rope rail on the outer side.
		rope(list, nil, x - 1.6, y0 + 2.4, za, x - 1.6, y1 + 2.4, zb, 0.2, true)
		put(list, nil, "Post", "Block", x - 1.6, y1 + 1.1, zb, ID, 0.3, 2.6, 0.3, WOOD_DARK, "Wood")
		-- The landing at its top.
		local lx = if k < flights - 1 then x - (if k % 2 == 0 then 1.7 else -1.7) else x + 5
		local lw = if k < flights - 1 then 6.8 else 14
		put(list, nil, "Landing", "Block", (if k < flights - 1 then x - (if k % 2 == 0 then 1.7 else -1.7) else x + 5.2), y1 - 0.3, zb + dir * 1.6, ID, lw, 0.6, 3.4, "#6e573f", "Wood", { solid = true })
		local g = ground(lx, zb)
		put(list, nil, "Leg", "Block", lx, (y1 + g) / 2 - 0.4, zb + dir * 2.8, ID, 0.6, y1 - g, 0.6, WOOD_DARK, "Wood")
		if k == flights - 1 then
			Wreck.lantern(list, x + 9.5, y1 + 0.6, zb + dir * 2.6)
		end
	end
	-- A lantern post at the stair's foot.
	put(list, nil, "LampPost", "Block", C.x + u - 2.4, base + 2.2, z0 - 1.8, ID, 0.5, 4.4, 0.5, WOOD_DARK, "Wood")
	Wreck.lantern(list, C.x + u - 2.4, base + 4.6, z0 - 1.8)
	Wreck.STAIR = { x = C.x + u, y = base, z = z0 - 1, topY = top }
end

local function beach(list: { Piece })
	local C = Landscape.COVE
	local function at(u: number, v: number): (number, number, number)
		local x, z = C.x + u, C.z + v
		return x, ground(x, z), z
	end
	-- The warning sign on its post.
	do
		local x, y, z = at(0, -40)
		local f = K.frame(x, y, z, rotY(-math.pi / 2 + 0.2))
		put(list, f, "SignPost", "Block", 0, 2.6, 0, ID, 0.5, 5.4, 0.5, WOOD_DARK, "Wood", { solid = true })
		put(list, f, "SignBoard", "Block", 0, 4.4, -0.35, rotZ(-0.05), 5.4, 2.2, 0.25, "#8a6a45", "WoodPlanks", { text = "SALTWIND, LOST 1887. KEEP OFF", textFace = "Front", tc = "#2a1708", font = "hand" })
		put(list, f, "SignBoard", "Block", 0.4, 2.8, -0.35, rotZ(0.12), 3.6, 1, 0.22, "#7a5c3b", "WoodPlanks", { text = "WRECKERS!", textFace = "Front", tc = "#7a1f12", font = "hand" })
	end
	-- The old camp: a ring of stones, charred logs, a cooking pot, a bedroll, a tilted lean-to.
	do
		local x, y, z = at(10, 38)
		local f = K.frame(x, y, z)
		for k = 0, 8 do
			local a = k / 9 * math.pi * 2
			put(list, f, "Stone", "Ball", math.cos(a) * 2.2, 0.25, math.sin(a) * 2.2, ID, 1.1, 0.7, 0.9, "#6b6660", "Slate")
		end
		for k = 0, 2 do
			put(list, f, "Log", "Cylinder", 0, 0.3, 0, ypr(k * 1.1, 0, 0.15), 3, 0.5, 0.5, "#2a1f16", "Wood")
		end
		put(list, f, "Embers", "Cylinder", 0, 0.1, 0, UP, 0.2, 1.8, 1.8, "#a83a14", "Neon", { t = 0.4, light = { colour = "#ff7a2a", range = 10, brightness = 0.8 }, heat = true })
		put(list, f, "Pot", "Ball", 2.8, 0.6, -2.4, ID, 1.3, 1, 1.3, IRON, "Metal")
		put(list, f, "Bedroll", "Cylinder", -3.6, 0.4, 1.2, rotY(0.4), 3.6, 0.8, 0.8, "#7a2f2f", "Fabric")
		beam(list, f, "LeanTo", "Block", -4, 3, -2.5, -6.5, 0.2, -2.5, 0.2, "#7a6248", "Wood", nil, 5)
		put(list, f, "Pole", "Block", -4, 1.2, -4.8, ID, 0.3, 4.2, 0.3, WOOD_DARK, "Wood")
		put(list, f, "Pole", "Block", -4, 1.2, -0.2, ID, 0.3, 4.2, 0.3, WOOD_DARK, "Wood")
	end
	-- A lifeboat wrecked on the sand, its oars beside it.
	do
		local x, y, z = at(-6, 60)
		local f = K.frame(x, y + 0.4, z, ypr(0.7, 0, 0.35))
		for _, side in { -1, 1 } do
			put(list, f, "BoatSide", "Block", 0, 0.6, side * 1.5, rotX(side * 0.35), 9, 1.4, 0.3, "#8a6040", "Wood", { solid = true })
		end
		put(list, f, "BoatFloor", "Block", 0, 0, 0, ID, 8.6, 0.3, 2.6, "#6e4d2c", "Wood", { solid = true })
		put(list, f, "BoatBow", "Wedge", 5, 0.6, 0, rotY(math.pi / 2), 3, 1.4, 1.6, "#8a6040", "Wood")
		put(list, f, "Thwart", "Block", 0.5, 0.8, 0, ID, 0.8, 0.2, 3.2, "#5a4026", "Wood")
		put(list, f, "Thwart", "Block", -2.5, 0.8, 0, ID, 0.8, 0.2, 3.2, "#5a4026", "Wood")
		for k = 1, 2 do
			put(list, nil, "Oar", "Block", x + 3 + k, y + 0.15, z - 4 - k * 0.8, rotY(0.3 + k * 0.4), 0.3, 0.3, 7, "#a07a4a", "Wood")
		end
	end
	-- Flotsam up the beach: crates, barrels, a broken spar, rope, chains, a half-buried anchor.
	for k, spot in { { -14, 22, "crate" }, { 4, 70, "barrel" }, { -20, -70, "crate" }, { 12, -80, "barrel" }, { -10, 92, "crate" }, { 22, 10, "barrel" } } do
		local x, y, z = at(spot[1], spot[2])
		if spot[3] == "crate" then
			crate(list, K.frame(x, y + 2.6, z, ypr(hash(k, 1) * 3, 0.1, 0.08)), 3, 3, k, nil, true)
		else
			local f = K.frame(x, y + 0.9, z, ypr(hash(k, 2) * 3, 0, math.pi / 2 - 0.1))
			put(list, f, "Barrel", "Cylinder", 0, 0, 0, ID, 3, 2.4, 2.4, "#6e4d2c", "Wood", { solid = true })
			put(list, f, "Hoop", "Cylinder", 1, 0, 0, ID, 0.25, 2.5, 2.5, IRON, "Metal")
			put(list, f, "Hoop", "Cylinder", -1, 0, 0, ID, 0.25, 2.5, 2.5, IRON, "Metal")
		end
	end
	do
		local x, y, z = at(-4, -96)
		local f = K.frame(x, y - 0.8, z, ypr(0.6, 0.5, 0.3))
		put(list, f, "Shank", "Block", 0, 2, 0, ID, 0.8, 7, 0.8, "#4a3f36", "Metal")
		put(list, f, "Fluke", "Block", 1.4, -1, 0, rotZ(-0.8), 0.8, 3.6, 0.8, "#4a3f36", "Metal")
		put(list, f, "Fluke", "Block", -1.4, -1, 0, rotZ(0.8), 0.8, 3.6, 0.8, "#4a3f36", "Metal")
		put(list, f, "Ring", "Cylinder", 0, 5.8, 0, ID, 0.3, 1.6, 1.6, "#4a3f36", "Metal")
		fine(true)
		for k = 0, 7 do
			put(list, nil, "Link", "Cylinder", x + 1 + k * 0.9, y + 0.15, z + 2 + math.sin(k * 0.7) * 1.2, ypr(k * 0.8, 0, 0), 0.25, 0.9, 0.6, "#3a332d", "Metal")
		end
		fine(false)
	end
	-- Driftwood and boulders, kelp and shells (fine), a crab or two.
	for k = 1, 10 do
		local u, v = -24 + 50 * hash(k, 5, 40), -100 + 200 * hash(k, 6, 40)
		local foot = Landscape.coveFoot(v)
		if u < foot - 4 and math.abs(v - (-5)) > 18 then
			local x, y, z = at(u, v)
			put(list, nil, "Driftwood", "Cylinder", x, y + 0.25, z, ypr(hash(k, 7, 40) * 6, 0, 0.05), 3 + 4 * hash(k, 8, 40), 0.6, 0.6, "#b9a68a", "Wood")
		end
	end
	for k = 1, 16 do
		local v = -110 + 220 * hash(k, 9, 41)
		local foot = Landscape.coveFoot(v)
		local u = foot - 1 - 3 * hash(k, 10, 41)
		if math.abs(v - Landscape.COVE.fallsV) > 9 and math.abs(v - Wreck.STAIR_V) > 18 then
			local x, y, z = at(u, v)
			local s = 2 + 3 * hash(k, 11, 41)
			put(list, nil, "Boulder", "Ball", x, y + s * 0.25, z, ypr(hash(k, 12, 41) * 3, 0, 0), s * 1.3, s * 0.8, s, if k % 2 == 0 then "#6b6660" else "#5f5a55", "Slate", { solid = true })
		end
	end
	fine(true)
	for k = 1, 30 do
		local u, v = -30 + 55 * hash(k, 13, 42), -110 + 220 * hash(k, 14, 42)
		local x, y, z = at(u, v)
		if u < Landscape.coveFoot(v) - 2 and not Cove.overShip(x, z, 1) then
			local kind = k % 3
			if kind == 0 then
				put(list, nil, "Kelp", "Block", x, y + 0.05, z, rotY(hash(k, 15, 42) * 6), 0.4, 0.1, 2.5, "#3f5a2a", "Grass")
			elseif kind == 1 then
				put(list, nil, "Shell", "Ball", x, y + 0.1, z, ID, 0.6, 0.3, 0.6, "#f1e6d6", "SmoothPlastic")
			else
				put(list, nil, "Starfish", "Cylinder", x, y + 0.05, z, UP, 0.1, 0.8, 0.8, "#e0763a", "SmoothPlastic")
			end
		end
	end
	for k = 1, 3 do
		local x, y, z = at(-18 + 12 * k, -50 + 35 * k)
		if Cove.overShip(x, z, 1) then
			-- (Out from under her hull: along the sand toward the sign.)
			x, y, z = at(-18 + 12 * k, -36)
		end
		local f = K.frame(x, y + 0.3, z, rotY(k))
		put(list, f, "Crab", "Ball", 0, 0, 0, ID, 1.1, 0.5, 0.8, "#c0452a", "SmoothPlastic")
		put(list, f, "Claw", "Ball", 0.7, 0, 0.4, ID, 0.5, 0.3, 0.35, "#c0452a", "SmoothPlastic")
		put(list, f, "Claw", "Ball", 0.7, 0, -0.4, ID, 0.5, 0.3, 0.35, "#c0452a", "SmoothPlastic")
	end
	fine(false)
end

-- The waterfall: sheets of white water over the notch in the cliff, falling into the pool, foam and
-- spray where it lands; behind it, the dark mouth of the sea cave (E to step through).
local function falls(list: { Piece })
	local F = Cove.FALLS
	local C = Landscape.COVE
	local top = C.notch + 0.5
	local bottom = F.y - 1.4
	local x = F.x + 1.2
	-- The cave's mouth behind the water: a dark arch in the rock.
	put(list, nil, "CaveMouth", "Block", x + 2.4, bottom + 5, F.z, ID, 1, 10, 8, "#07090b", "SmoothPlastic")
	for k = 0, 6 do
		local a = k / 6 * math.pi
		put(list, nil, "ArchRock", "Ball", x + 1.6, bottom + 5 + math.sin(a) * 6, F.z + math.cos(a) * 5, ID, 2.4, 2.6, 2.6, if k % 2 == 0 then "#5f5a55" else "#6b6660", "Slate")
	end
	-- The water: sheets falling over the lip, slightly apart, pale and see-through.
	for k = -3, 3 do
		local z = F.z + k * 1.9
		local len = top - bottom
		put(list, nil, "Falls", "Block", x - 0.6 - math.abs(k) * 0.15 - (k % 2) * 0.12, bottom + len / 2, z, rotZ(0.02), 0.6, len, 2.1, if k % 2 == 0 then "#d8f1ff" else "#bfe6f7", "Glass", { t = 0.35, tag = if k == 0 then "falls" else nil })
	end
	-- The lip it spills over and the stream back up the notch.
	put(list, nil, "Lip", "Cylinder", x - 0.4, top, F.z, ID, 1.6, 1.8, 14, "#e6f6ff", "Glass", { t = 0.3 })
	put(list, nil, "Stream", "Block", x + 30, top - 0.3, F.z, rotZ(-0.04), 60, 0.4, 10, "#5fa8c8", "Glass", { t = 0.3 })
	-- The pool and the foam where the water lands.
	local pu = Landscape.coveFoot(C.fallsV) - 7
	put(list, nil, "Pool", "Cylinder", C.x + pu, F.y - 0.6, F.z, UP, 0.3, C.poolR * 2 + 2, C.poolR * 2 + 2, "#3d7f9a", "Glass", { t = 0.3 })
	for k = 0, 9 do
		local a = k / 10 * math.pi * 2
		put(list, nil, "Foam", "Ball", x - 2.2 + math.cos(a) * 2.6, F.y - 0.4, F.z + math.sin(a) * 3.6, ID, 3, 1, 3, "#f4fbff", "SmoothPlastic", { t = 0.25 })
	end
	put(list, nil, "Splash", "Ball", x - 2, F.y - 0.2, F.z, ID, 1, 1, 1, "#ffffff", "SmoothPlastic", { t = 1, tag = "splash" })
	put(list, nil, "Mist", "Ball", x - 4, F.y + 2, F.z, ID, 1, 1, 1, "#ffffff", "SmoothPlastic", { t = 1, tag = "mist" })
	-- Mossy rocks round the pool.
	for k = 0, 7 do
		local a = math.pi * 0.35 + k / 7 * math.pi * 1.3
		local rx, rz = C.x + pu + math.cos(a) * (C.poolR + 1), F.z + math.sin(a) * (C.poolR + 1)
		put(list, nil, "PoolRock", "Ball", rx, ground(rx, rz) + 0.4, rz, ypr(k, 0, 0), 2.6 + hash(k, 50), 1.4, 2.2, if k % 3 == 0 then "#4f6a3a" else "#6b6660", "Slate", { solid = true })
	end
end

-- ---------------------------------------------------------------------------------------------

function Wreck.pieces(): { Piece }
	local list: { Piece } = {}
	K.FINE = false
	hull(list, "bow")
	hull(list, "stern")
	decks(list)
	cabin(list)
	masts(list)
	props(list)
	water(list)
	local boom = boomFrame()
	local ax, _, az = K.apply(boom.r, 1, 0, 0)
	local ox, _, oz = K.apply(boom.r, 0, 0, 1)
	local over = function(h: any): (number, number?, number?)
		local a, w = (h.x - boom.x) * ax + (h.z - boom.z) * az, (h.x - boom.x) * ox + (h.z - boom.z) * oz
		if h.y > boom.y + 1 and a < 0 then
			-- (Past the crosstrees: from the swung-out yard over it.)
			w = math.clamp(w, BOOM_W0, BOOM_W1)
			return boom.y + BOOM_UP, boom.x + ax * BOOM_A + ox * w, boom.z + az * BOOM_A + oz * w
		end
		return stayAt(h.x, h.z)
	end
	hops(list, "rig", Cove.RIG, over)
	-- The hold's hangers ride on the cargo boom out from the quarterdeck.
	local boomY = Cove.LAND_Y + Cove.QUARTER.rise * SIZE + 8
	-- (The cargo boom's two ends: what hangs in the hold hangs from the nearest point along it.)
	-- (Its post stands on the landing against the cabin's front wall, just to starboard of the door.)
	local ax, ay, az = K.at(Cove.STERN, Cove.QUARTER.s1 - Cove.BREAK_STERN + 1, Cove.depth(Cove.QUARTER.s1), 3)
	ay += (Cove.QUARTER.rise + 2) * SIZE
	local bx, _, bz = K.at(Cove.STERN, 3, 0, 0)
	hops(list, "hold", Cove.HOLD, function(h: any): (number, number?, number?)
		local dx, dz = bx - ax, bz - az
		local t = math.clamp(((h.x - ax) * dx + (h.z - az) * dz) / (dx * dx + dz * dz), 0.05, 0.97)
		return ay + (boomY + 0.6 - ay) * t - 0.4, ax + dx * t, az + dz * t
	end)
	do
		-- The cargo boom: from the quarterdeck's front out over the hold, held by its topping lift.
		beam(list, nil, "Boom", "Cylinder", ax, ay, az, bx, boomY + 0.6, bz, 1.4, "#5a4026", "Wood", { solid = true })
		put(list, nil, "BoomPost", "Cylinder", ax, (ay + Cove.LAND_Y) / 2, az, UP, ay - Cove.LAND_Y + Cove.QUARTER.rise * SIZE, 2.2, 2.2, "#5a4026", "Wood", { solid = true })
		rope(list, nil, bx, boomY + 0.6, bz, ax, ay + 9, az, 0.25, true)
		put(list, nil, "BoomMast", "Cylinder", ax, ay + 4.5, az, UP, 9, 1.2, 1.2, "#5a4026", "Wood")
	end
	-- The way aboard: the boarding net, and a plank from it through the gap to the deck.
	hops(list, "board", { Cove.BOARD }, function(_h: any): number
		return 0
	end)
	do
		local b, d = Cove.BOARD, Cove.BOARD_DECK
		beam(list, nil, "BoardPlank", "Block", b.x, b.y - 0.7, b.z, d.x + (b.x - d.x) * 0.35, d.y + 0.05, d.z + (b.z - d.z) * 0.35, 0.3, "#7a5c3b", "WoodPlanks", { solid = true }, 2.6)
		-- Gap posts either side.
		for _, ds in { -1.6, 1.6 } do
			local px, py, pz = Cove.world("bow", Cove.BOARD_GAP + 1.5 + ds, Cove.depth(Cove.BOARD_GAP + 1.5 + ds) + 1.6 / SIZE, -(Cove.beam(Cove.BOARD_GAP + 1.5 + ds) * 0.94 - 0.3))
			put(list, nil, "GapPost", "Block", px, py, pz, ID, 0.6, 3.4, 0.6, WOOD_DARK, "Wood", { solid = true })
		end
	end
	stair(list)
	beach(list)
	falls(list)
	K.FINE = false
	return list
end

return Wreck
