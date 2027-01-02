--!strict
-- The fine detail on a town's buildings: window frames with bars, sills and lintels, corner stones
-- and boards, a stone foot, bands and brackets under the roof's edge, striped awnings, shutter slats,
-- panelled doors, downpipes, meters and vents on the bare sides and the plant on flat roofs. The web
-- game's models are made to be seen from its high camera, so their walls are bare blocks with flat
-- panes on them; here players walk right up to them.
--
-- All of it is worked out from the building's own pieces, so every building, level, merged block and
-- colour theme gets it and nothing of the model itself moves. Arithmetic only: client/TownDetail
-- builds what this returns, near the camera.
--
-- A box in the building's own frame (front +z, ground y = 0, studs).
export type Box = {
	x0: number, x1: number, y0: number, y1: number, z0: number, z1: number,
	c: string, -- colour, six hex letters
	m: string, -- material
	pane: boolean?, -- window glass
	grid: { number }?, -- an office tower's glass wall: how wide and tall one of its picture's windows is
	tint: string?, -- (and its glass's own colour, lit up or not)
	block: boolean?, -- a plain upright block: fills its box (not a mesh, ball or turned piece)
	vehicle: boolean?,
	lamp: string?, -- a lamp's glass: "block" or "ball"
	slope: Slope?, -- a slab tilted towards the front, back or a side
}
-- A tilted slab: its middle, width along the wall, run down the slope, thickness, which way is down
-- ("x" or "z", and its sign) and how steep (radians).
export type Slope = { x: number, y: number, z: number, wide: number, run: number, thick: number, axis: string, sign: number, tilt: number }
-- A piece to build: middle, size, colour and material. s: "Cyl" standing up, "CylX" / "CylZ" lying
-- along that axis, "Drop" a rounded mound or icicle, "Smoke" curling up from there. tilt: turned about the wall (awning stripes), as its slope. far: big enough to draw
-- from the town view too.
export type Piece = {
	x: number, y: number, z: number, w: number, h: number, d: number,
	c: string, m: string, s: string?, slope: Slope?, far: boolean?,
	solid: boolean?, -- something to bump into
}
-- What the building stands on: its paved lot, and whether it's a home.
export type Yard = { lot: Box, home: boolean }

local TownYard = require("./TownYard") :: any

local TownDetail = {}

TownDetail.MAX = 800 -- pieces a building

local WALL = { Brick = true, WoodPlanks = true, Concrete = true, Limestone = true, SmoothPlastic = true, Cobblestone = true }
local MASONRY = { Brick = true, Limestone = true, Concrete = true, Cobblestone = true }

local function rgb(hex: string): (number, number, number)
	return tonumber(string.sub(hex, 1, 2), 16) or 0, tonumber(string.sub(hex, 3, 4), 16) or 0, tonumber(string.sub(hex, 5, 6), 16) or 0
end
local function mix(a: string, b: string, k: number): string
	local r, g, bl = rgb(a)
	local r2, g2, b2 = rgb(b)
	return string.format("%02x%02x%02x", math.floor(r + (r2 - r) * k + 0.5), math.floor(g + (g2 - g) * k + 0.5), math.floor(bl + (b2 - bl) * k + 0.5))
end
local function bright(hex: string): number
	local r, g, b = rgb(hex)
	return (r * 0.3 + g * 0.59 + b * 0.11) / 255
end
TownDetail.mix = mix
TownDetail.bright = bright

-- One upright side of a wall. u runs along it, v is up, n is out from it.
type Face = { axis: string, sign: number, plane: number, u0: number, u1: number, v0: number, v1: number, wall: Box, front: boolean, back: boolean }
type Rect = { u0: number, u1: number, v0: number, v1: number, n0: number, n1: number, b: Box }

local function rectOn(f: Face, b: Box): Rect
	local lo, hi, u0, u1
	if f.axis == "z" then
		lo, hi, u0, u1 = b.z0, b.z1, b.x0, b.x1
	else
		lo, hi, u0, u1 = b.x0, b.x1, b.z0, b.z1
	end
	local a, c = (lo - f.plane) * f.sign, (hi - f.plane) * f.sign
	return { u0 = u0, u1 = u1, v0 = b.y0, v1 = b.y1, n0 = math.min(a, c), n1 = math.max(a, c), b = b }
end

local function facesOf(w: Box): { Face }
	return {
		{ axis = "z", sign = 1, plane = w.z1, u0 = w.x0, u1 = w.x1, v0 = w.y0, v1 = w.y1, wall = w, front = true, back = false },
		{ axis = "z", sign = -1, plane = w.z0, u0 = w.x0, u1 = w.x1, v0 = w.y0, v1 = w.y1, wall = w, front = false, back = true },
		{ axis = "x", sign = 1, plane = w.x1, u0 = w.z0, u1 = w.z1, v0 = w.y0, v1 = w.y1, wall = w, front = false, back = false },
		{ axis = "x", sign = -1, plane = w.x0, u0 = w.z0, u1 = w.z1, v0 = w.y0, v1 = w.y1, wall = w, front = false, back = false },
	}
end

-- [lo, hi] less the spans taken.
local function gaps(lo: number, hi: number, taken: { { number } }, least: number): { { number } }
	table.sort(taken, function(a, b)
		return a[1] < b[1]
	end)
	local out, at = {}, lo
	for _, t in taken do
		if t[1] - at >= least then
			table.insert(out, { at, math.min(t[1], hi) })
		end
		at = math.max(at, t[2])
		if at >= hi then
			break
		end
	end
	if hi - at >= least then
		table.insert(out, { at, hi })
	end
	return out
end
TownDetail.gaps = gaps

-- neon: the Neon town theme, where pale trim would outshine the glow.
-- grown: how many times its usual size it stands (a merged block drawn as one big building): its detail
-- is worked out at the usual size and grown with it. rest: called now and then along the way, so a
-- caller can spread the work over frames.
function TownDetail.pieces(boxes: { Box }, seed: number?, neon: boolean?, grown: number?, rest: (() -> ())?, season: string?, yard: Yard?): { Piece }
	local k = grown or 1
	if k ~= 1 then
		local small = {}
		for _, b in boxes do
			local c: any = table.clone(b)
			for _, key in { "x0", "x1", "y0", "y1", "z0", "z1" } do
				c[key] /= k
			end
			if b.grid then
				c.grid = { b.grid[1] / k, b.grid[2] / k }
			end
			if b.slope then
				c.slope = table.clone(b.slope)
				for _, key in { "x", "y", "z", "wide", "run", "thick" } do
					c.slope[key] /= k
				end
			end
			table.insert(small, c)
		end
		local plot: Yard? = nil
		if yard then
			local lot: any = table.clone(yard.lot)
			for _, key in { "x0", "x1", "y0", "y1", "z0", "z1" } do
				lot[key] /= k
			end
			plot = { lot = lot, home = yard.home }
		end
		local list = TownDetail.pieces(small, seed, neon, nil, rest, season, plot)
		for _, p in list :: { any } do
			for _, key in { "x", "y", "z", "w", "h", "d" } do
				p[key] *= k
			end
		end
		return list
	end
	local out: { Piece } = {}
	local roll = (seed or 1) % 2147483647
	local function random(): number
		roll = (roll * 48271 + 11) % 2147483647
		return roll / 2147483647
	end
	local function shade(c: string): string
		return if neon then mix(c, "1d1836", 0.8) else c
	end
	local function add(p: Piece)
		if #out < TownDetail.MAX then
			p.c = shade(p.c)
			table.insert(out, p)
		end
	end

	-- In winter: the ledges snow lies on, and the edges icicles hang from.
	local winter = season == "winter"
	local ledges: { Piece } = {}
	local eaves: { { p: Piece, f: Face } } = {}
	local drifts: { { s: Slope, up: number } } = {}

	-- Whether anything of the building's but `skip` is in this space.
	local function free(x0: number, x1: number, y0: number, y1: number, z0: number, z1: number, skip: Box?, panes: boolean?, among: { Box }): boolean
		for _, b in among do
			if b ~= skip and not b.vehicle and b.x0 < x1 and b.x1 > x0 and b.y0 < y1 and b.y1 > y0 and b.z0 < z1 and b.z1 > z0 and not (panes and b.pane) then
				local s = b.slope
				if s then
					-- (Under an awning there's room, up to the slab itself.)
					local a0, a1
					if s.axis == "z" then
						a0, a1 = if s.sign > 0 then z0 - b.z0 else b.z1 - z1, if s.sign > 0 then z1 - b.z0 else b.z1 - z0
					else
						a0, a1 = if s.sign > 0 then x0 - b.x0 else b.x1 - x1, if s.sign > 0 then x1 - b.x0 else b.x1 - x0
					end
					local t = math.tan(s.tilt)
					if y1 < b.y1 - a1 * t - s.thick * 1.6 or y0 > b.y1 - a0 * t then
						continue
					end
				end
				return false
			end
		end
		return true
	end
	-- The pieces at or just outside a face: all that can be in the way of anything put on it.
	local nearby = {} :: { [Face]: { Box }? }
	local function near(f: Face): { Box }
		local list: { Box } = nearby[f] or {}
		if not nearby[f] then
			for _, b in boxes do
				if b.vehicle then
					continue -- (A parked car hides nothing of the wall.)
				end
				local q = rectOn(f, b)
				if q.n1 > -0.2 and q.n0 < 2.5 and q.u1 > f.u0 - 2 and q.u0 < f.u1 + 2 and q.v1 > f.v0 - 2 and q.v0 < f.v1 + 2 then
					table.insert(list, b)
				end
			end
			nearby[f] = list
		end
		return list
	end
	-- A box on a face: middle (u, v), how far out it starts and ends.
	local function on(f: Face, u0: number, u1: number, v0: number, v1: number, n0: number, n1: number, c: string, m: string, far: boolean?, s: string?, hard: boolean?)
		local n = f.plane + f.sign * (n0 + n1) / 2
		local across, deep = u1 - u0, n1 - n0
		if f.axis == "z" then
			add({ x = (u0 + u1) / 2, y = (v0 + v1) / 2, z = n, w = across, h = v1 - v0, d = deep, c = c, m = m, far = far, s = s, solid = hard })
		else
			add({ x = n, y = (v0 + v1) / 2, z = (u0 + u1) / 2, w = deep, h = v1 - v0, d = across, c = c, m = m, far = far, s = s, solid = hard })
		end
	end
	-- (slopes: awnings don't count as in the way.)
	local function clear(f: Face, u0: number, u1: number, v0: number, v1: number, n0: number, n1: number, panes: boolean?, slopes: boolean?): boolean
		local among = near(f)
		if slopes then
			local flat = {}
			for _, b in among do
				if not b.slope then
					table.insert(flat, b)
				end
			end
			among = flat
		end
		local a, b = f.plane + f.sign * n0, f.plane + f.sign * n1
		local lo, hi = math.min(a, b), math.max(a, b)
		local e = 0.03
		if f.axis == "z" then
			return free(u0 + e, u1 - e, v0 + e, v1 - e, lo + e, hi - e, f.wall, panes, among)
		end
		return free(lo + e, hi - e, v0 + e, v1 - e, u0 + e, u1 - e, f.wall, panes, among)
	end

	-- The stretches of a line along a face with nothing in front of them.
	local function runs(f: Face, u0: number, u1: number, v0: number, v1: number, n0: number, n1: number, least: number): { { number } }
		local taken: { { number } } = {}
		for _, b in near(f) do
			if b ~= f.wall and not b.vehicle and not b.slope then
				local q = rectOn(f, b)
				if q.v0 < v1 - 0.02 and q.v1 > v0 + 0.02 and q.n0 < n1 - 0.01 and q.n1 > n0 + 0.01 then
					table.insert(taken, { q.u0, q.u1 })
				end
			end
		end
		return gaps(u0, u1, taken, least)
	end

	-- ---- The walls and their faces
	local faces: { Face } = {}
	local walls: { Box } = {}
	for _, b in boxes do
		if b.block and not b.pane and not b.vehicle and WALL[b.m] then
			local x, y, z = b.x1 - b.x0, b.y1 - b.y0, b.z1 - b.z0
			if y >= 4.8 and math.min(x, z) >= 4.5 and math.max(x, z) >= 7 and x * z >= 40 then
				table.insert(walls, b)
			end
		end
	end
	for _, w in walls do
		for _, f in facesOf(w) do
			-- (Nothing on a side that stands inside another block.)
			local hidden = false
			for _, b in boxes do
				if b ~= w and b.block and not b.pane then
					local r = rectOn(f, b)
					if r.n0 <= 0.02 and r.n1 > 0.1 and r.u0 <= f.u0 + 0.6 and r.u1 >= f.u1 - 0.6 and r.v0 <= f.v0 + 1.5 and r.v1 >= f.v1 - 1.5 then
						hidden = true
						break
					end
				end
			end
			if not hidden then
				table.insert(faces, f)
			end
		end
	end

	local trimOf = {} :: { [Box]: string }
	local stoneOf = {} :: { [Box]: string }
	for _, w in walls do
		local l = bright(w.c)
		trimOf[w] = if l < 0.2 then "9aa5ad" else "f2f4f5"
		-- (The stone dressings take a little of the wall's own colour; on a pale wall they're darker.)
		stoneOf[w] = if l > 0.72 then mix("aab1b6", w.c, 0.25) elseif l < 0.2 then mix("7d868d", w.c, 0.15) else mix("e3e6e8", w.c, 0.12)
	end

	-- The sides of the smaller blocks a window may sit on (a bay, a dormer, a tower's top): for their
	-- windows' frames only.
	local minor: { Face } = {}
	for _, b in boxes do
		if b.block and not b.pane and not b.vehicle and not b.lamp and not trimOf[b] and b.m ~= "Glass" and b.m ~= "Neon" then
			local x, y, z = b.x1 - b.x0, b.y1 - b.y0, b.z1 - b.z0
			if y >= 2.2 and math.min(x, z) >= 0.7 and math.max(x, z) >= 1.8 then
				local l = bright(b.c)
				trimOf[b] = if l < 0.2 then "9aa5ad" elseif l > 0.8 then "d3d9dd" else "f2f4f5"
				stoneOf[b] = if l > 0.72 then mix("aab1b6", b.c, 0.25) elseif l < 0.2 then mix("7d868d", b.c, 0.15) else mix("e3e6e8", b.c, 0.12)
				for _, f in facesOf(b) do
					table.insert(minor, f)
				end
			end
		end
	end

	-- ---- Windows
	local panes: { Box } = {}
	for _, p in boxes do
		if p.pane and p.block then
			table.insert(panes, p)
		end
	end
	-- A building with many windows gets less on each, the same on all of them: a frame and its
	-- bars, or only its sides. (A glass tower's own grid of windows is its look: left alone.)
	local plain = #panes > 26
	local plainest = #panes > 80
	local done: { [Box]: boolean } = {}
	local tower = false -- it has a glass wall a few floors tall
	local cradle: { f: Face, metal: string }? = nil -- the wall a window cleaner's cradle hangs on
	-- (A merged block's picture keeps its size, so it has far more windows: every other line, then.)
	local lines = 0
	for _, p in panes do
		if p.grid and p.y1 - p.y0 >= 5.9 then
			lines += math.max(p.x1 - p.x0, p.z1 - p.z0) / p.grid[1] + (p.y1 - p.y0) / p.grid[2]
		end
	end
	local every = math.max(1, math.ceil(lines / 300))

	-- Glass walls: metal uprights between the windows and a panel over each floor's edge, lying right
	-- over the ones in the glass's picture (shared/Models/Builder's curtain: windows start from the
	-- middle across and from the bottom up; the lowest quarter of each is the floor's edge).
	for _, p in panes do
		local grid = p.grid
		local x, y, z = p.x1 - p.x0, p.y1 - p.y0, p.z1 - p.z0
		if not grid or y < 5.9 or math.max(x, z) < 3 or math.min(x, z) > 0.5 then
			continue
		end
		if rest then
			rest()
		end
		-- Which side is outside: the one with the most room in front of it.
		local axis = if z < x then "z" else "x"
		local cx, cy, cz = (p.x0 + p.x1) / 2, (p.y0 + p.y1) / 2, (p.z0 + p.z1) / 2
		local ahead, behind = math.huge, math.huge
		for _, b in boxes do
			if b ~= p and b.block and not b.vehicle and b.y0 < cy and b.y1 > cy then
				local a0, a1, at
				if axis == "z" then
					if b.x0 > cx or b.x1 < cx then
						continue
					end
					a0, a1, at = b.z0, b.z1, cz
				else
					if b.z0 > cz or b.z1 < cz then
						continue
					end
					a0, a1, at = b.x0, b.x1, cx
				end
				-- (Signs and bars in front of the glass are thin: only a building's body counts.)
				if a1 - a0 > 1 or b.pane then
					if (a0 + a1) / 2 > at then
						ahead = math.min(ahead, math.max(0, a0 - at))
					else
						behind = math.min(behind, math.max(0, at - a1))
					end
				end
			end
		end
		local sign = if ahead >= behind then 1 else -1
		local f: Face = {
			axis = axis, sign = sign, plane = if axis == "z" then (if sign > 0 then p.z1 else p.z0) else (if sign > 0 then p.x1 else p.x0),
			u0 = if axis == "z" then p.x0 else p.z0, u1 = if axis == "z" then p.x1 else p.z1, v0 = p.y0, v1 = p.y1, wall = p, front = false, back = false,
		}
		done[p] = true
		if (if sign > 0 then ahead else behind) < 1.5 then
			continue -- (Glass against another wall: nobody sees it.)
		end
		local tint = p.tint or p.c
		local metal = mix(tint, if bright(tint) < 0.2 then "8d9aa3" else "e6ecef", 0.55)
		local rects: { Rect } = {}
		for _, b in near(f) do
			if b ~= p and not b.vehicle then
				local q = rectOn(f, b)
				if q.n1 > 0.005 and q.n0 < 0.34 and q.u1 > f.u0 and q.u0 < f.u1 and q.v1 > f.v0 and q.v0 < f.v1 then
					table.insert(rects, q)
					-- (A sign lying flat on the glass gets a frame, which the uprights end at.)
					local w, h = q.u1 - q.u0, q.v1 - q.v0
					if b.block and not b.pane and q.n1 < 0.16 and w > 3 and h > 1.2 and q.u0 > f.u0 + 0.3 and q.u1 < f.u1 - 0.3 and q.v0 > f.v0 + 0.3 and q.v1 < f.v1 - 0.3 then
						on(f, q.u0 - 0.24, q.u1 + 0.24, q.v1 - 0.02, q.v1 + 0.24, -0.03, 0.36, metal, "Metal")
						on(f, q.u0 - 0.24, q.u1 + 0.24, q.v0 - 0.24, q.v0 + 0.02, -0.03, 0.36, metal, "Metal")
						on(f, q.u0 - 0.24, q.u0 + 0.02, q.v0 + 0.02, q.v1 - 0.02, -0.03, 0.35, metal, "Metal")
						on(f, q.u1 - 0.02, q.u1 + 0.24, q.v0 + 0.02, q.v1 - 0.02, -0.03, 0.35, metal, "Metal")
					end
				end
			end
		end
		local panel = mix(tint, "20303a", 0.3)
		if y >= 12 then
			tower = true
		end
		if y >= 20 and f.axis == "x" and f.u1 - f.u0 >= 6 and not (cradle and cradle.f.v1 >= f.v1) then
			cradle = { f = f, metal = metal }
		end
		-- The way in, a plain dark opening on the glass: glazed doors in a metal frame.
		for _, q in rects do
			local w, h = q.u1 - q.u0, q.v1 - q.v0
			if q.b.block and not q.b.pane and bright(q.b.c) < 0.3 and q.n1 < 0.3 and q.v0 - f.v0 < 1.5 and f.v0 < 2 and w >= 3.4 and w <= 7 and h >= 4.5 and h <= 7.5 then
				local n = q.n1
				local mid = (q.u0 + q.u1) / 2
				local trim = mix(metal, "ffffff", 0.25)
				on(f, q.u0 - 0.24, q.u0 + 0.04, q.v0, q.v1, -0.03, n + 0.36, trim, "Metal")
				on(f, q.u1 - 0.04, q.u1 + 0.24, q.v0, q.v1, -0.03, n + 0.36, trim, "Metal")
				on(f, q.u0 - 0.24, q.u1 + 0.24, q.v1 - 0.04, q.v1 + 0.24, -0.03, n + 0.38, trim, "Metal")
				-- (Some models have doors on theirs already, or the bar between them.)
				local base, doors, split = q.v0, false, false
				for _, r in rects do
					if r.b.block and r ~= q and r.u0 < mid and r.u1 > mid and r.v0 < q.v0 + 0.2 and r.v1 > base and r.v1 < q.v0 + 1 then
						base = r.v1 -- (the pavement)
					end
				end
				for _, r in rects do
					if r ~= q and r.b.block and r.n1 > n + 0.01 and r.n0 < n + 0.3 and r.u0 < q.u1 - 0.3 and r.u1 > q.u0 + 0.3 and r.v0 < q.v1 - 0.3 and r.v1 > base + 0.3 then
						if r.u1 - r.u0 < 0.3 and math.abs((r.u0 + r.u1) / 2 - mid) < 0.1 then
							split = true
						else
							doors = true
						end
					end
				end
				if not doors then
					local head = if h >= 5.4 then q.v1 - 1.15 else q.v1 - 0.04
					local leaf = mix(q.b.c, "86aabd", 0.42)
					if not split then
						on(f, mid - 0.11, mid + 0.11, base, head, n - 0.02, n + 0.16, trim, "Metal")
					end
					if h >= 5.4 then
						on(f, q.u0 + 0.04, q.u1 - 0.04, head, head + 0.2, n - 0.02, n + 0.2, trim, "Metal")
						on(f, q.u0 + 0.04, q.u1 - 0.04, head + 0.2, q.v1 - 0.04, n - 0.02, n + 0.05, leaf, "SmoothPlastic")
					end
					for _, k in { -1, 1 } do
						local a, b = mid + k * 0.11, if k < 0 then q.u0 + 0.04 else q.u1 - 0.04
						local lo, hi = math.min(a, b), math.max(a, b)
						on(f, lo, hi, base + 0.5, head, n - 0.02, n + 0.05, leaf, "SmoothPlastic")
						on(f, lo, hi, base, base + 0.5, n - 0.02, n + 0.12, trim, "Metal")
						-- (Its long handle.)
						local u = mid + k * 0.42
						on(f, u - 0.07, u + 0.07, base + 1.5, base + 3.4, n + 0.18, n + 0.32, "eef2f4", "Metal")
						on(f, u - 0.05, u + 0.05, base + 1.7, base + 1.82, n, n + 0.2, "eef2f4", "Metal")
						on(f, u - 0.05, u + 0.05, base + 3.08, base + 3.2, n, n + 0.2, "eef2f4", "Metal")
					end
				end
			end
		end
		local W, H = grid[1], grid[2]
		local L = f.u1 - f.u0
		-- (A floor's panel runs on behind whatever stands out further than it does.)
		local v = f.v0
		while v < f.v1 - 0.2 do
			local top = math.min(v + H * 0.25, f.v1)
			local taken, own = {} :: { { number } }, 0
			for _, q in rects do
				if q.v1 > v - 0.1 and q.v0 < top + 0.1 then
					if q.n1 < 0.16 or q.n0 > 0.1 then
						table.insert(taken, { q.u0, q.u1 })
					end
					if q.v1 - q.v0 < H * 0.5 and q.u1 - q.u0 > L * 0.6 then
						own += 1
					end
				end
			end
			if own == 0 then
				for _, g in gaps(f.u0, f.u1, taken, 0.6) do
					on(f, g[1], g[2], v, top, -0.03, 0.14, panel, "SmoothPlastic")
				end
			end
			v += H * every
		end
		-- (The picture's own start, Builder's OffsetStudsU.)
		local u = f.u0 + (L % (W * 4)) / 2 % W
		while u < f.u1 - 0.3 do
			if u > f.u0 + 0.3 then
				local taken: { { number } } = {}
				for _, q in rects do
					-- (It runs on behind a floor's ledge.)
					if q.u1 > u - 0.35 and q.u0 < u + 0.35 and (q.n1 < 0.34 or q.n0 > 0.28 or q.v1 - q.v0 > 1.2) then
						table.insert(taken, { q.v0, q.v1 })
					end
				end
				for _, g in gaps(f.v0, f.v1, taken, 1.5) do
					on(f, u - 0.11, u + 0.11, g[1], g[2], -0.03, 0.3, metal, "Metal")
				end
			end
			u += W * every
		end
	end
	for _, p in panes do
		if rest then
			rest()
		end
		-- The face it's on: the nearest behind it.
		local best: Face? = nil
		local br: Rect? = nil
		for _, set in { faces, minor } do
			if best then
				break
			end
			for _, f in set do
				local r = rectOn(f, p)
				if r.n1 - r.n0 <= 0.8 and r.n1 > 0 and r.n0 < (if set == minor then 0.3 else 1.2) and r.u0 > f.u0 - 0.2 and r.u1 < f.u1 + 0.2 and r.v0 > f.v0 - 0.2 and r.v1 < f.v1 + 0.2 then
					if not br or r.n1 < br.n1 then
						best, br = f, r
					end
				end
			end
		end
		if not best or not br or done[p] then
			continue
		end
		done[p] = true
		local f, r = best :: Face, br :: Rect
		-- (Less what a band or a box right across it hides, top or bottom.)
		for _, b in near(f) do
			if b ~= p and b ~= f.wall and not b.slope then
				local q = rectOn(f, b)
				if q.n1 > r.n1 + 0.005 and q.n0 < r.n1 + 0.3 and q.u0 <= r.u0 + 0.05 and q.u1 >= r.u1 - 0.05 then
					if q.v0 <= r.v0 and q.v1 > r.v0 and q.v1 < r.v1 - 1 then
						r.v0 = q.v1
					elseif q.v1 >= r.v1 and q.v0 < r.v1 and q.v0 > r.v0 + 1 then
						r.v1 = q.v0
					end
				end
			end
		end
		local w, h = r.u1 - r.u0, r.v1 - r.v0
		if w < 1.1 or h < 1.1 or (plain and f.wall.m == "SmoothPlastic") then
			continue
		end
		-- (Mostly behind something bigger standing out from the wall, a porch's gable say: what shows of
		-- it is only a corner, and a frame round that looks loose.)
		local behind = 0
		for _, b in near(f) do
			if b ~= p and b ~= f.wall and not b.pane and not b.slope then
				local q = rectOn(f, b)
				if q.n1 > r.n1 + 0.5 and q.u1 - q.u0 > w and q.v1 - q.v0 > 1.5 then
					local over = math.max(0, math.min(q.u1, r.u1) - math.max(q.u0, r.u0)) * math.max(0, math.min(q.v1, r.v1) - math.max(q.v0, r.v0))
					behind = math.max(behind, over / (w * h))
				end
			end
		end
		if behind > 0.5 then
			continue
		end
		local trim, stone = trimOf[f.wall], stoneOf[f.wall]
		local front = r.n1
		-- What the model already has round and across it. (A lamp on the wall, over part of a side,
		-- doesn't stop it: it runs on behind.)
		local function bare(u0: number, u1: number, v0: number, v1: number, slopes: boolean?): boolean
			if clear(f, u0, u1, v0, v1, 0.02, front + 0.2, nil, slopes) then
				return true
			end
			for _, b in near(f) do
				if b ~= f.wall and not (slopes and b.slope) then
					local q = rectOn(f, b)
					if q.u0 < u1 - 0.03 and q.u1 > u0 + 0.03 and q.v0 < v1 - 0.03 and q.v1 > v0 + 0.03 and q.n0 < front + 0.17 and q.n1 > 0.05 then
						local across, tall = math.min(q.u1, u1) - math.max(q.u0, u0), math.min(q.v1, v1) - math.max(q.v0, v0)
						local share = if u1 - u0 > v1 - v0 then across / (u1 - u0) else tall / (v1 - v0)
						if not b.block or b.pane or b.slope or q.n1 < front + 0.2 or share > 0.45 or q.u1 - q.u0 > 2.6 or q.v1 - q.v0 > 2.6 then
							return false
						end
					end
				end
			end
			return true
		end
		local T = if math.min(w, h) < 4 then 0.24 else 0.32
		local out1 = front + 0.14
		local top = bare(r.u0 + 0.1, r.u1 - 0.1, r.v1 + 0.03, r.v1 + T)
		local low = bare(r.u0 + 0.1, r.u1 - 0.1, r.v0 - T, r.v0 - 0.03)
		-- (An awning may hide a side's lower end.)
		local left = bare(r.u0 - T, r.u0 - 0.03, r.v0 + 0.1, r.v1 - 0.1, true)
		local right = bare(r.u1 + 0.03, r.u1 + T, r.v0 + 0.1, r.v1 - 0.1, true)
		-- (Each strip on its own, never a plate behind: client/WindowRooms may open a room there. Each lies a little over the glass's edge; the uprights between the cross pieces.)
		if plainest then
			top, low = false, false
		end
		if (if top then 1 else 0) + (if low then 1 else 0) + (if left then 1 else 0) + (if right then 1 else 0) == 1 then
			continue -- (Mostly behind something: one strip by itself looks like a mistake.)
		end
		if top then
			on(f, r.u0 - (if left then T else 0), r.u1 + (if right then T else 0), r.v1 - 0.08, r.v1 + T, 0, out1, trim, "SmoothPlastic")
		end
		if low then
			on(f, r.u0 - (if left then T else 0), r.u1 + (if right then T else 0), r.v0 - T, r.v0 + 0.08, 0, out1, trim, "SmoothPlastic")
		end
		if left then
			on(f, r.u0 - T, r.u0 + 0.08, r.v0 + 0.08, r.v1 - 0.08, 0, out1 - 0.02, trim, "SmoothPlastic")
		end
		if right then
			on(f, r.u1 - 0.08, r.u1 + T, r.v0 + 0.08, r.v1 - 0.08, 0, out1 - 0.02, trim, "SmoothPlastic")
		end
		-- Bars: a sash window's in a small one, a shop window's in a wide one; broken round anything
		-- standing in front of the glass (a door set in a shop window).
		local B = 0.16
		local shop = w > 5 or (r.v0 - f.v0 < 2 and w > 3.4)
		local cols = if shop then math.max(1, math.floor(w / 3.6 + 0.5)) elseif w >= 2.1 then 2 else 1
		local before: { Rect } = {}
		local split = false -- (the model's own bars)
		for _, b in near(f) do
			if b ~= p and b ~= f.wall and not b.slope and b.block then
				local q = rectOn(f, b)
				if q.n1 > front + 0.003 and q.n0 < front + 0.12 and q.u1 > r.u0 + 0.3 and q.u0 < r.u1 - 0.3 and q.v1 > r.v0 + 0.3 and q.v0 < r.v1 - 0.3 then
					table.insert(before, q)
					if math.min(q.u1 - q.u0, q.v1 - q.v0) < 0.5 and b.block then
						split = true
					end
				end
			end
		end
		if not split and not plainest then
			local function bar(along: boolean, at: number, lo: number, hi: number, n1: number)
				local taken: { { number } } = {}
				for _, q in before do
					local a0, a1, c0, c1 = q.u0, q.u1, q.v0, q.v1
					if along then
						if c1 > at - B and c0 < at + B then
							table.insert(taken, { a0, a1 })
						end
					elseif a1 > at - B and a0 < at + B then
						table.insert(taken, { c0, c1 })
					end
				end
				for _, g in gaps(lo, hi, taken, 0.5) do
					if along then
						on(f, g[1], g[2], at - B / 2, at + B / 2, front - 0.015, n1, trim, "SmoothPlastic")
					else
						on(f, at - B / 2, at + B / 2, g[1], g[2], front - 0.015, n1, trim, "SmoothPlastic")
					end
				end
			end
			for i = 1, cols - 1 do
				bar(false, r.u0 + w * i / cols, r.v0 + 0.08, r.v1 - 0.08, front + 0.08)
			end
			if h >= 2.2 then
				bar(true, if shop then r.v1 - math.min(1.5, h * 0.28) else r.v0 + h * 0.52, r.u0 + 0.08, r.u1 - 0.08, front + 0.1)
			end
		end
		-- A sill under it and a lintel over it: clear of the next window's, and of the corner stones.
		local masonry = MASONRY[f.wall.m]
		local earL, earR = r.u0 - f.u0 - (if masonry then 1.4 else 0.3), f.u1 - r.u1 - (if masonry then 1.4 else 0.3)
		for _, b in near(f) do
			if b.pane and b ~= p then
				local q = rectOn(f, b)
				if q.v0 < r.v1 + 1 and q.v1 > r.v0 - 1 then
					if q.u1 <= r.u0 then
						earL = math.min(earL, (r.u0 - q.u1) / 2 - 0.3)
					elseif q.u0 >= r.u1 then
						earR = math.min(earR, (q.u0 - r.u1) / 2 - 0.3)
					end
				end
			end
		end
		-- (The same either side, and never less than the frame.)
		local ear = math.max(T, math.min(earL, earR))
		if low and not plain and r.v0 - f.v0 > 2 then
			local e = math.min(ear, if masonry then 0.75 else 0.6)
			if clear(f, r.u0 - e, r.u1 + e, r.v0 - T - 0.5, r.v0 - T, 0.02, 0.9) then
				on(f, r.u0 - e, r.u1 + e, r.v0 - T - 0.45, r.v0 - T + 0.05, 0, math.max(0.75, out1 + 0.3), if masonry then stone else trim, if masonry then "Limestone" else "SmoothPlastic")
				table.insert(ledges, out[#out])
			end
		end
		if top and not plain then
			local e = math.min(ear, if masonry then 0.8 else 0.55)
			local H = if masonry then 0.7 else 0.45
			if clear(f, r.u0 - e, r.u1 + e, r.v1 + T, r.v1 + T + H + 0.1, 0.02, 0.6) and r.v1 + T + H < f.v1 - 1.1 then
				on(f, r.u0 - e, r.u1 + e, r.v1 + T - 0.05, r.v1 + T + H, 0, math.max(0.3, out1 - 0.06), if masonry then stone else trim, if masonry then "Limestone" else "SmoothPlastic")
				if masonry and w <= 5 then
					-- Its keystone.
					local u = (r.u0 + r.u1) / 2
					on(f, u - 0.4, u + 0.4, r.v1 + T - 0.15, r.v1 + T + H + 0.2, 0, math.max(0.45, out1 + 0.1), stone, "Limestone")
				elseif not masonry then
					local o = math.min(0.2, math.max(0, ear - e))
					on(f, r.u0 - e - o, r.u1 + e + o, r.v1 + T + H - 0.02, r.v1 + T + H + 0.16, 0, 0.62, trim, "SmoothPlastic")
				end
			end
		end
	end

	local windowPieces = table.clone(out)

	-- ---- Round the building (shared/TownYard): a back door now, so that it's dressed with the rest
	local round: any = nil
	if yard then
		round = {
			boxes = boxes, out = out, faces = faces, lot = yard.lot, home = yard.home, winter = winter, seed = seed or 1, ledges = ledges,
			near = near, clear = clear, on = on, add = add, free = free, rectOn = rectOn, gaps = gaps, mix = mix,
		}
		TownYard.grow(round)
		TownYard.backDoor(round)
	end

	-- ---- Shutters and doors
	-- Whether an opening is a garage's open bay: as high as the roller shutter beside it.
	local function bay(f: Face, d: Box, r: Rect): boolean
		for _, b in near(f) do
			if b ~= d and b.block and not b.pane and b.m == "Metal" then
				local q = rectOn(f, b)
				if q.u1 - q.u0 >= 3 and q.n1 - q.n0 <= 0.8 and q.v1 - q.v0 >= 5 and math.abs(q.v1 - r.v1) < 0.5 and math.abs(q.v0 - r.v0) < 0.8 then
					return true
				end
			end
		end
		return false
	end
	for _, d in boxes do
		if d.pane or not d.block or d.vehicle then
			continue
		end
		for _, f in faces do
			local r = rectOn(f, d)
			local w, h = r.u1 - r.u0, r.v1 - r.v0
			if r.n1 - r.n0 > 0.8 or r.n1 <= 0.01 or r.n0 > 0.8 or r.u0 < f.u0 or r.u1 > f.u1 or r.v0 > 3.5 or r.v0 - f.v0 > 2.5 or r.v1 > f.v1 or h < 5 then
				continue
			end
			local bareIn = clear(f, r.u0 + 0.3, r.u1 - 0.3, r.v0 + 1.25, r.v1 - 0.3, r.n1 + 0.01, r.n1 + 0.2)
			if d.m == "Metal" and w >= 5 then
				-- A roller shutter: its slats, bottom rail and handle.
				local n = math.max(3, math.floor(h / 1.15))
				local dark, pale = mix(d.c, "20262b", 0.35), mix(d.c, "ffffff", 0.18)
				for i = 1, n - 1 do
					local v = r.v0 + h * i / n
					for _, g in runs(f, r.u0 + 0.05, r.u1 - 0.05, v - 0.07, v + 0.07, r.n1, r.n1 + 0.1, 0.4) do
						on(f, g[1], g[2], v - 0.07, v + 0.07, r.n1 - 0.02, r.n1 + 0.06, dark, "Metal")
					end
				end
				for _, g in runs(f, r.u0 + 0.05, r.u1 - 0.05, r.v0, r.v0 + 0.4, r.n1, r.n1 + 0.16, 0.4) do
					on(f, g[1], g[2], r.v0, r.v0 + 0.4, r.n1 - 0.02, r.n1 + 0.16, pale, "Metal")
				end
				local mid = (r.u0 + r.u1) / 2
				if clear(f, mid - 0.9, mid + 0.9, r.v0 + 0.45, r.v0 + 1.3, r.n1, r.n1 + 0.3) then
					on(f, mid - 0.5, mid + 0.5, r.v0 + 0.55, r.v0 + 0.72, r.n1 - 0.02, r.n1 + 0.2, "2b3136", "Metal")
				end
			elseif (d.m == "Wood" or d.m == "WoodPlanks" or d.m == "SmoothPlastic") and w >= 2.2 and w <= 5 and h <= 9.5 and h > w * 1.25 and not bay(f, d, r) then
				local trim = trimOf[f.wall]
				local function side(u0: number, u1: number, v0: number, v1: number): boolean
					return clear(f, u0, u1, v0, v1, 0.02, r.n1 + 0.2)
				end
				if side(r.u0 - 0.45, r.u0 - 0.03, r.v0 + 0.2, r.v1) and side(r.u1 + 0.03, r.u1 + 0.45, r.v0 + 0.2, r.v1) then
					on(f, r.u0 - 0.45, r.u0 + 0.05, r.v0, r.v1, 0, r.n1 + 0.14, trim, "SmoothPlastic")
					on(f, r.u1 - 0.05, r.u1 + 0.45, r.v0, r.v1, 0, r.n1 + 0.14, trim, "SmoothPlastic")
					if side(r.u0 - 0.6, r.u1 + 0.6, r.v1 + 0.03, r.v1 + 0.6) then
						on(f, r.u0 - 0.6, r.u1 + 0.6, r.v1 - 0.03, r.v1 + 0.6, 0, r.n1 + 0.24, trim, "SmoothPlastic")
					end
				end
				if bareIn then
					local panel = mix(d.c, if bright(d.c) < 0.5 then "ffffff" else "000000", 0.12)
					local a, b = r.u0 + 0.45, r.u1 - 0.45
					local mid = (a + b) / 2
					for _, v in { { r.v0 + 0.5, r.v0 + h * 0.4 }, { r.v0 + h * 0.48, r.v1 - 0.45 } } do
						on(f, a, mid - 0.16, v[1], v[2], r.n1 - 0.02, r.n1 + 0.07, panel, d.m)
						on(f, mid + 0.16, b, v[1], v[2], r.n1 - 0.02, r.n1 + 0.07, panel, d.m)
					end
					on(f, r.u1 - 0.42, r.u1 - 0.16, r.v0 + h * 0.42, r.v0 + h * 0.42 + 0.26, r.n1 - 0.02, r.n1 + 0.28, "d9b45a", "Metal")
				end
			else
				continue
			end
			break
		end
	end

	-- ---- The walls' own dressings
	local pipes: { { number } } = {}
	local bracketed: { [any]: boolean } = {}
	for _, f in faces do
		if rest then
			rest()
		end
		local w = f.wall
		local L, H = f.u1 - f.u0, f.v1 - f.v0
		if L < 6 then
			continue
		end
		local trim, stone = trimOf[w], stoneOf[w]
		local masonry = MASONRY[w.m]
		-- Everything standing on or against it.
		local rs: { Rect } = {}
		for _, b in near(f) do
			if b ~= w then
				local r = rectOn(f, b)
				if r.n1 > 0.03 and r.n0 < 0.7 and r.u1 > f.u0 and r.u0 < f.u1 and r.v1 > f.v0 and r.v0 < f.v1 then
					table.insert(rs, r)
				end
			end
		end
		-- A strip along it between two heights, broken round what's there.
		-- (room: a band, which keeps clear of the windows' sills and lintels too.)
		local mine: { Rect } = {}
		for _, q in windowPieces do
			local r = rectOn(f, { x0 = q.x - q.w / 2, x1 = q.x + q.w / 2, y0 = q.y - q.h / 2, y1 = q.y + q.h / 2, z0 = q.z - q.d / 2, z1 = q.z + q.d / 2, c = q.c, m = q.m })
			if r.n1 > 0.03 and r.n0 < 0.3 and r.u1 > f.u0 and r.u0 < f.u1 and r.v1 > f.v0 and r.v0 < f.v1 then
				table.insert(mine, r)
			end
		end
		local function strip(v0: number, v1: number, n: number, c: string, m: string, over: number, least: number, far: boolean?, room: number?, eave: boolean?): number
			local taken: { { number } } = {}
			local k = room or 0.06
			if room then
				for _, r in mine do
					if r.v1 > v0 - 0.1 and r.v0 < v1 + 0.1 then
						table.insert(taken, { r.u0 - 0.3, r.u1 + 0.3 })
					end
				end
			end
			for _, r in rs do
				if r.v1 > v0 - k and r.v0 < v1 + k then
					table.insert(taken, { r.u0 - k, r.u1 + k })
				end
			end
			local total = 0
			for _, g in gaps(f.u0, f.u1, taken, least) do
				local a = if g[1] <= f.u0 + 0.01 then g[1] - over else g[1]
				local b = if g[2] >= f.u1 - 0.01 then g[2] + over else g[2]
				on(f, a, b, v0, v1, -0.05, n, c, m, far)
				if eave then
					table.insert(eaves, { p = out[#out], f = f })
				end
				total += b - a
			end
			return total
		end
		-- How much of a strip's length would be bare.
		local function bareShare(v0: number, v1: number): number
			local taken: { { number } } = {}
			for _, set in { rs, mine } do
				for _, r in set do
					if r.v1 > v0 and r.v0 < v1 then
						table.insert(taken, { r.u0, r.u1 })
					end
				end
			end
			local s = 0
			for _, g in gaps(f.u0, f.u1, taken, 0.01) do
				s += g[2] - g[1]
			end
			return s / L
		end
		local side = f.axis == "x"
		-- (The side faces' strips stop at the corner; the front and back ones run past it and close it.)
		-- The foot, on walls that stand on the ground.
		local foot = 0
		if f.v0 < 2.5 then
			foot = if masonry then 1.35 else 0.95
			strip(f.v0, f.v0 + foot, 0.5, if masonry then mix(stone, "6f777d", 0.3) else mix("9aa1a6", w.c, 0.15), "Concrete", if side then 0 else 0.5, 0.5)
		end
		-- Under the roof's edge: a moulding, with brackets below it on masonry.
		if strip(f.v1 - 0.75, f.v1 - 0.05, 0.42, if masonry then stone else trim, if masonry then "Limestone" else "SmoothPlastic", if side then 0 else 0.42, 1, true, nil, true) > L * 0.5 and masonry and not f.back and H >= 9 and (not side or bracketed[f.wall]) then
			local n = math.max(3, math.floor(L / 2.6))
			for _, q in mine do
				if q.v1 > f.v1 - 1.65 then
					n = -1 -- (Its top windows reach up among them: one here and there looks like a mistake.)
				end
			end
			for i = 0, n do
				local u = f.u0 + 0.5 + (L - 1) * i / n
				if clear(f, u - 0.3, u + 0.3, f.v1 - 1.6, f.v1 - 0.75, 0.02, 0.7) then
					bracketed[f.wall] = true -- (A side has them only where the front does.)
					on(f, u - 0.28, u + 0.28, f.v1 - 1.5, f.v1 - 0.7, -0.05, 0.36, stone, "Limestone")
				end
			end
		end
		-- A band across the wall where it's bare: over the awning or between two rows of windows.
		if H >= 11 then
			local best, at = 0.86, nil :: number?
			local v = f.v0 + H * 0.34
			while v < f.v1 - 3 do
				local s = bareShare(v - 0.5, v + 1.1)
				if s > best + 0.02 then
					best, at = s, v
				end
				v += 0.5
			end
			if at then
				strip(at, at + 0.5, 0.26, if masonry then stone else trim, if masonry then "Limestone" else "SmoothPlastic", 0, 1.5, true, 0.5)
				if masonry then
					strip(at - 0.3, at, 0.15, mix(w.c, "000000", 0.18), w.m, 0, 1.5, false, 0.5)
				end
			end
		end
		-- A downpipe near a side's back corner, or the back's, with its brackets and shoe.
		if not f.front and H >= 7 and f.v0 < 2.5 then
			local spots = if f.sign > 0 and side then { f.u0 + 1.9, f.u0 + 2.9, f.u1 - 1.9 } else { f.u1 - 1.9, f.u1 - 2.9, f.u0 + 1.9 }
			for _, u in spots :: { number } do
				-- (One to a corner: the back's keeps away from the side's.)
				local at = if side then { f.plane, u } else { u, f.plane }
				local taken = false
				for _, q in pipes do
					taken = taken or math.abs(q[1] - at[1]) + math.abs(q[2] - at[2]) < 7
				end
				if taken then
					break
				end
				if clear(f, u - 0.45, u + 0.45, f.v0 + 0.2, f.v1 - 0.8, 0.02, 0.95) then
					local pipe = if bright(w.c) > 0.45 then mix("8d979e", w.c, 0.15) else "5b656c"
					table.insert(pipes, at)
					-- (On up the next storeys' wall, where that stands right over this one.)
					local top = f.v1
					for _ = 1, 3 do
						for _, g in faces do
							if g.axis == f.axis and g.sign == f.sign and g.wall ~= w and math.abs(g.plane - f.plane) < 0.35 and math.abs(g.v0 - top) < 1.2 and g.v1 > top + 2 and u > g.u0 + 0.5 and u < g.u1 - 0.5 and clear(g, u - 0.45, u + 0.45, g.v0 + 1, g.v1 - 0.8, 0.02, 1.3) then
								top = g.v1
								on(f, u - 0.36, u + 0.36, (g.v0 + g.v1) / 2, (g.v0 + g.v1) / 2 + 0.22, -0.4, 1.06, mix(pipe, "20262b", 0.3), "Metal")
								break
							end
						end
					end
					on(f, u - 0.25, u + 0.25, f.v0 + 0.5, top - 0.8, 0.5, 1, pipe, "Metal", nil, "Cyl")
					on(f, u - 0.36, u + 0.36, top - 1.35, top - 0.76, 0.38, 1.1, pipe, "Metal")
					on(f, u - 0.27, u + 0.27, f.v0 + 0.1, f.v0 + 0.62, 0.48, 1.5, pipe, "Metal")
					for _, k in { 0.3, 0.68 } do
						on(f, u - 0.36, u + 0.36, f.v0 + H * k, f.v0 + H * k + 0.22, -0.05, 1.06, mix(pipe, "20262b", 0.3), "Metal")
					end
					break
				end
			end
		end
		-- What hangs on the bare sides and back: a meter with its pipe, a vent, an air unit.
		if not f.front and H >= 7 and f.v0 < 2.5 and L >= 9 then
			local things = if f.back then { "air", "vent", "meter" } elseif f.sign > 0 then { "meter", "vent" } else { "vent" }
			local u = f.u0 + 3.6
			for _, kind in things :: { string } do
				local wide = if kind == "air" then 3.4 elseif kind == "vent" then 1.8 else 1.5
				local v0 = f.v0 + (if kind == "air" then math.min(H * 0.3, 6) elseif kind == "vent" then math.min(H - 4, 7.5) else 3)
				local tall = if kind == "air" then 2.6 elseif kind == "vent" then 1.3 else 2
				while u + wide < f.u1 - 3 do
					if clear(f, u - 0.9, u + wide + 0.9, (if kind == "meter" then f.v0 + 0.2 else v0 - 0.9), v0 + tall + 0.3, 0.02, 1.9) then
						if kind == "air" then
							on(f, u, u + wide, v0, v0 + tall, 0.35, 1.75, "d5dade", "Metal")
							on(f, u + 0.2, u + 2.2, v0 + 0.3, v0 + tall - 0.3, 1.7, 1.82, "3a4248", "Metal")
							for i = 1, 4 do
								on(f, u + 0.2, u + 2.2, v0 + 0.3 + 2 * i / 5 - 0.05, v0 + 0.3 + 2 * i / 5 + 0.05, 1.78, 1.88, "aeb7bd", "Metal")
							end
							for _, k in { 0.4, wide - 0.6 } do
								on(f, u + k, u + k + 0.2, v0 - 0.2, v0, -0.05, 1.7, "59636a", "Metal")
							end
						elseif kind == "vent" then
							on(f, u, u + wide, v0, v0 + tall, -0.05, 0.22, "c3cace", "Metal")
							for i = 1, 4 do
								on(f, u + 0.15, u + wide - 0.15, v0 + tall * i / 5 - 0.07, v0 + tall * i / 5 + 0.07, 0.18, 0.34, "6c767c", "Metal")
							end
						else
							on(f, u, u + wide, v0, v0 + tall, -0.05, 0.6, "a9b2b8", "Metal")
							on(f, u + 0.35, u + wide - 0.35, v0 + 1, v0 + 1.6, 0.56, 0.68, "26333c", "SmoothPlastic")
							on(f, u + 0.6, u + 0.85, f.v0 + 0.5, v0, 0.5, 0.75, "7b858b", "Metal", nil, "Cyl")
						end
						u += wide + 2 + random() * 2
						break
					end
					u += 0.8
				end
			end
		end
	end

	-- Corner stones on masonry, boards on siding: one block over each corner, seen from both sides.
	for _, w in walls do
		if rest then
			rest()
		end
		local masonry = MASONRY[w.m]
		if not masonry and w.m ~= "WoodPlanks" then
			continue
		end
		local base = if w.y0 < 2.5 then w.y0 + (if masonry then 1.35 else 0.95) else w.y0
		local top = w.y1 - 0.75
		if top - base < 4 then
			continue
		end
		local fronts = 0 -- (front corners that got theirs)
		for _, sz in { 1, -1 } do
			if sz < 0 and fronts == 0 then
				break -- (None at the front: none at the back either, where they'd just stick out.)
			end
			for _, sx in { -1, 1 } do
				local cx, cz = if sx > 0 then w.x1 else w.x0, if sz > 0 then w.z1 else w.z0
				-- (What stands at this corner at all.)
				local by = {}
				for _, b in boxes do
					if b ~= w and b.x0 < cx + 2 and b.x1 > cx - 2 and b.z0 < cz + 2 and b.z1 > cz - 2 then
						table.insert(by, b)
					end
				end
				local function corner(y0: number, y1: number, rx: number, rz: number, out2: number, c: string, m: string, far: boolean?)
					local x0, x1 = if sx > 0 then cx - rx else cx - out2, if sx > 0 then cx + out2 else cx + rx
					local z0, z1 = if sz > 0 then cz - rz else cz - out2, if sz > 0 then cz + out2 else cz + rz
					-- (A window's lintel or sill that reaches the corner takes its place.)
					for _, q in windowPieces do
						if math.abs(q.x - (x0 + x1) / 2) < (q.w + x1 - x0) / 2 + 0.05 and math.abs(q.y - (y0 + y1) / 2) < (q.h + y1 - y0) / 2 + 0.05 and math.abs(q.z - (z0 + z1) / 2) < (q.d + z1 - z0) / 2 + 0.05 then
							return false
						end
					end
					-- (Clear if nothing but the wall is there, just outside it.)
					for _, b in by do
						if b ~= w and b.x0 < x1 - 0.03 and b.x1 > x0 + 0.03 and b.y0 < y1 - 0.03 and b.y1 > y0 + 0.03 and b.z0 < z1 - 0.03 and b.z1 > z0 + 0.03 then
							-- (Pieces wholly inside the wall don't count.)
							if b.x0 < w.x0 - 0.02 or b.x1 > w.x1 + 0.02 or b.z0 < w.z0 - 0.02 or b.z1 > w.z1 + 0.02 then
								return false
							end
						end
					end
					add({ x = (x0 + x1) / 2, y = (y0 + y1) / 2, z = (z0 + z1) / 2, w = x1 - x0, h = y1 - y0, d = z1 - z0, c = c, m = m, far = far })
					return true
				end
				if masonry then
					local n = math.max(2, math.floor((top - base) / 1.5))
					local step = (top - base) / n
					local before, tried = #out, 0
					for i = 0, n - 1 do
						-- (Long and short ones in turn; the short ones left to the wall itself on tall walls.)
						local long = i % 2 == 0
						if long or n <= 16 then
							tried += 1
							corner(base + i * step + 0.05, base + (i + 1) * step - 0.05, if long then 1.35 else 0.8, if long then 0.8 else 1.35, 0.22, stoneOf[w], "Limestone")
						end
					end
					-- (A stone or two left between windows looks like a mistake: none, then.)
					if #out - before < tried * 0.7 then
						while #out > before do
							table.remove(out)
						end
					elseif sz > 0 then
						fronts += 1
					end
				else
					fronts = 1
					corner(base, top, 0.75, 0.75, 0.24, trimOf[w], "SmoothPlastic", true)
				end
			end
		end
	end

	-- ---- Awnings: stripes, a hanging edge and its arms
	for _, a in boxes do
		local s = a.slope
		if not s or a.pane or a.vehicle or a.m == "RoofShingles" or a.m == "Glass" or a.m == "Snow" or s.thick > 0.9 or s.wide < 4 or s.run < 2 or s.run > 9 or s.tilt < 0.3 or s.tilt > 1.1 then
			continue
		end
		-- (Over a wall's face, below its top.)
		local wall: Box? = nil
		for _, f in faces do
			if f.axis == s.axis and f.sign == s.sign then
				local r = rectOn(f, a)
				if r.n0 < 1.2 and r.n1 > 1.5 and r.u0 < f.u1 and r.u1 > f.u0 and a.y1 < f.v1 + 0.5 and a.y0 > f.v0 + 3 then
					wall = f.wall
					break
				end
			end
		end
		if not wall then
			continue
		end
		-- (White stripes on a coloured one; on a white one, the wall's colour.)
		local cr, cg, cb = rgb(a.c)
		local pale = math.min(cr, cg, cb) > 200
		local stripe = if pale then (if bright(wall.c) < 0.6 then mix(wall.c, "ffffff", 0.1) else "7f8b93") else "f4f6f7"
		local n = math.max(3, math.floor(s.wide / 1.7 + 0.5))
		if n % 2 == 0 then
			n += 1
		end
		local step = s.wide / n
		local ca, sa = math.cos(s.tilt), math.sin(s.tilt)
		-- A box on the slab: across it, down it (from its middle) and up off its top.
		local function slab(u: number, run: number, up: number, wide: number, long: number, thick: number, c: string)
			local o = run * ca + up * sa
			local y = s.y - run * sa + up * ca
			local x, z = if s.axis == "x" then s.x + s.sign * o else s.x + u, if s.axis == "x" then s.z + u else s.z + s.sign * o
			add({ x = x, y = y, z = z, w = wide, h = thick, d = long, c = c, m = "Fabric", far = true, slope = s })
		end
		local lip = s.run / 2
		local lowY = s.y - lip * sa
		local lowO = lip * ca
		-- The model's own plain hanging edge, if it has one: this one goes over it.
		local hang, drops = lowO + 0.02, 0
		for _, b in boxes do
			if b ~= a and b.block and not b.pane and b.y1 - b.y0 < 2.5 and b.y1 > lowY - 1 and b.y1 < lowY + 1 then
				local o0, o1, wide
				if s.axis == "x" then
					o0, o1, wide = (b.x0 - s.x) * s.sign, (b.x1 - s.x) * s.sign, b.z1 - b.z0
				else
					o0, o1, wide = (b.z0 - s.z) * s.sign, (b.z1 - s.z) * s.sign, b.x1 - b.x0
				end
				local near, out1 = math.min(o0, o1), math.max(o0, o1)
				if wide > s.wide * 0.8 and wide < s.wide * 1.1 and out1 - near < 0.8 and math.abs(out1 - lowO) < 0.8 then
					hang = math.max(hang, out1 + 0.06)
					drops = math.max(drops, lowY - b.y0 + 0.05)
				end
			end
		end
		-- (Lamps hang under some: a shorter edge leaves them in sight.)
		local deep = 0.95
		for _, b in boxes do
			if (b.m == "Neon" or b.lamp) and drops == 0 and b.y1 > lowY - 1.1 and b.y0 < lowY and b.x0 < a.x1 and b.x1 > a.x0 and b.z0 < a.z1 and b.z1 > a.z0 then
				deep = math.clamp(lowY - 0.45 - b.y0, 0.35, deep)
			end
		end
		table.insert(drifts, { s = s, up = s.thick / 2 + 0.08 })
		for i = 0, n - 1 do
			local u = -s.wide / 2 + step * (i + 0.5)
			local odd = i % 2 == 1
			if odd then
				slab(u, 0, s.thick / 2 + 0.03, step, s.run - 0.06, 0.1, stripe)
			end
			-- The hanging edge.
			local o = hang
			local x, z = if s.axis == "x" then s.x + s.sign * o else s.x + u, if s.axis == "x" then s.z + u else s.z + s.sign * o
			local drop = math.max(deep, drops + 0.15) + (if odd then 0 else 0.15)
			add({ x = x, y = lowY - drop / 2 + 0.15, z = z, w = if s.axis == "x" then 0.14 else step - 0.03, h = drop, d = if s.axis == "x" then step - 0.03 else 0.14, c = if odd then stripe else a.c, m = "Fabric", far = true })
		end
	end

	-- ---- The backs of rooftop signs: a steel frame on the board, and struts down to the roof
	for _, b in boxes do
		local w, h, d = b.x1 - b.x0, b.y1 - b.y0, b.z1 - b.z0
		if not b.block or b.pane or b.vehicle or b.lamp or b.slope or b.m == "Glass" or b.m == "Neon" or d > 1 or d < 0.25 or w < 6 or h < 2 or w < h * 1.3 or b.y0 < 7 then
			continue
		end
		-- (Its front is the side with the lettering's panel on it; nothing on the back.)
		local front = false
		for _, o in boxes do
			if o ~= b and o.z1 > b.z1 and o.z0 < b.z1 + 0.2 and o.z1 - o.z0 < 0.5 and o.x0 > b.x0 - 0.1 and o.x1 < b.x1 + 0.1 and o.y0 > b.y0 - 0.1 and o.y1 < b.y1 + 0.1 and o.x1 - o.x0 > w * 0.7 then
				front = true
				break
			end
		end
		-- (Lettering on the back too, or hard against a wall: its back isn't seen, or is a front.)
		local hidden = false
		for _, o in boxes do
			if o ~= b and o.z0 < b.z0 and o.z1 > b.z0 - 0.2 and o.x1 - o.x0 > w * 0.6 and o.y1 - o.y0 > h * 0.6 and o.x0 < b.x1 and o.x1 > b.x0 and o.y0 < b.y1 - 0.5 and o.y1 > b.y0 + 0.5 then
				hidden = true
				break
			end
		end
		if not front or hidden then
			continue
		end
		local steel = if bright(b.c) < 0.3 then "8b959b" else "4a555c"
		local f: Face = { axis = "z", sign = -1, plane = b.z0, u0 = b.x0, u1 = b.x1, v0 = b.y0, v1 = b.y1, wall = b, front = false, back = true }
		for _, v in { b.y0 + 0.3, (b.y0 + b.y1) / 2, b.y1 - 0.3 } do
			for _, g in runs(f, b.x0 + 0.1, b.x1 - 0.1, v - 0.11, v + 0.11, 0.02, 0.2, 0.4) do
				on(f, g[1], g[2], v - 0.11, v + 0.11, -0.03, 0.2, steel, "Metal", true)
			end
		end
		local n = math.max(2, math.floor(w / 3.4 + 0.5))
		-- The flat roof behind it, if it stands on one.
		local ground: number? = nil
		for _, o in boxes do
			if o ~= b and o.block and not o.pane and o.y1 <= b.y0 + 0.8 and o.y1 > b.y0 - 2.5 and o.x0 < b.x0 + 1 and o.x1 > b.x1 - 1 and o.z0 < b.z0 - 1.5 and o.z1 > b.z0 - 0.5 and (not ground or o.y1 > ground) then
				ground = o.y1
			end
		end
		-- (From the roof up, if the board's foot is sunk into it.)
		local foot = math.max(b.y0, ground or b.y0) + 0.05
		for i = 0, n do
			local u = b.x0 + 0.35 + (w - 0.7) * i / n
			if not clear(f, u - 0.15, u + 0.15, foot, b.y1 - 0.05, 0.14, 0.4) then
				continue
			end
			on(f, u - 0.11, u + 0.11, foot, b.y1 - 0.05, 0.14, 0.34, steel, "Metal", true)
			if ground and (i == 0 or i == n or (n >= 4 and i == n // 2)) then
				local y0, y1 = ground :: number, b.y0 + h * 0.62
				local out1 = math.clamp((y1 - y0) * 0.6, 0.8, 2.6)
				if free(u - 0.35, u + 0.35, y0 + 0.1, y1, b.z0 - out1 - 0.5, b.z0 - 0.4, b, nil, boxes) and free(u - 0.3, u + 0.3, y0 - 0.2, y0 - 0.1, b.z0 - out1 - 0.4, b.z0 - out1 + 0.4, b, nil, boxes) == false then
					local tilt = math.atan2(y1 - y0, out1)
					local long = math.sqrt((y1 - y0) ^ 2 + out1 ^ 2)
					local zm = b.z0 - 0.24 - out1 / 2
					local s: Slope = { x = u, y = (y0 + y1) / 2, z = zm, wide = 0.2, run = long, thick = 0.2, axis = "z", sign = -1, tilt = tilt }
					add({ x = u, y = (y0 + y1) / 2, z = zm, w = 0.2, h = 0.2, d = long, c = steel, m = "Metal", slope = s })
					-- (Its foot, bolted down.)
					add({ x = u, y = y0 + 0.07, z = b.z0 - 0.24 - out1, w = 0.6, h = 0.14, d = 0.6, c = steel, m = "Metal" })
				end
			end
		end
	end

	-- ---- Lanterns: a dark metal frame round each lamp's plain glass
	for _, b in boxes do
		local w, h, d = b.x1 - b.x0, b.y1 - b.y0, b.z1 - b.z0
		if not b.lamp or b.vehicle or math.min(w, h, d) < 0.35 or math.max(w, h, d) > 1.9 then
			continue
		end
		local x, z = (b.x0 + b.x1) / 2, (b.z0 + b.z1) / 2
		local IRON = "2b323b"
		local function piece(x0: number, x1: number, y0: number, y1: number, z0: number, z1: number, s: string?)
			add({ x = (x0 + x1) / 2, y = (y0 + y1) / 2, z = (z0 + z1) / 2, w = x1 - x0, h = y1 - y0, d = z1 - z0, c = IRON, m = "Metal", s = s })
		end
		-- What stands close by, but for the wall or post it's fixed into.
		local by = {}
		for _, o in boxes do
			if o ~= b and o.x0 < b.x1 + 1 and o.x1 > b.x0 - 1 and o.y0 < b.y1 + 1 and o.y1 > b.y0 - 1 and o.z0 < b.z1 + 1 and o.z1 > b.z0 - 1 then
				local into = o.x0 < b.x1 and o.x1 > b.x0 and o.z0 < b.z1 and o.z1 > b.z0 and math.min(o.y1, b.y1) - math.max(o.y0, b.y0) > h * 0.6
				if not into then
					table.insert(by, o)
				end
			end
		end
		-- Whether there's room over it (the cabin's has a roof already), and under it.
		local function room(y0: number, y1: number, k: number): boolean
			return free(x - w * k, x + w * k, y0, y1, z - d * k, z + d * k, b, nil, by)
		end
		-- (Under it, an awning its top is tucked behind doesn't count.)
		local below = {}
		for _, o in by do
			if not o.slope and o.y1 < b.y0 + 0.1 then
				table.insert(below, o)
			end
		end
		local function under(y0: number, y1: number, k: number): boolean
			return free(x - w * k, x + w * k, y0, y1, z - d * k, z + d * k, b, nil, below)
		end
		if b.lamp == "ball" then
			-- A globe: the cup it sits in and a small crown.
			if w >= 0.75 and free(x - 0.2, x + 0.2, b.y0 - 0.3, b.y0 - 0.05, z - 0.2, z + 0.2, b, nil, by) then
				-- (Hung from above, not on a post.)
				piece(x - w * 0.33, x + w * 0.33, b.y1 - h * 0.15, b.y1 + 0.05, z - w * 0.33, z + w * 0.33, "Cyl")
			elseif w >= 0.75 then
				piece(x - w * 0.33, x + w * 0.33, b.y0 - 0.06, b.y0 + h * 0.15, z - w * 0.33, z + w * 0.33, "Cyl")
				if room(b.y1 + 0.02, b.y1 + 0.3, 0.2) then
					piece(x - w * 0.2, x + w * 0.2, b.y1 - h * 0.06, b.y1 + 0.08, z - w * 0.2, z + w * 0.2, "Cyl")
					piece(x - 0.07, x + 0.07, b.y1 + 0.08, b.y1 + 0.28, z - 0.07, z + 0.07)
				end
			end
			continue
		end
		local t = math.clamp(math.min(w, d) * 0.16, 0.08, 0.14)
		if h < math.max(w, d) * 0.72 then
			-- A wide, low one (over a garage door): a hood and two ends.
			local over = room(b.y1 + 0.02, b.y1 + 0.1, 0.45)
			if over then
				piece(b.x0 - 0.12, b.x1 + 0.12, b.y1 - 0.02, b.y1 + 0.1, b.z0 - 0.02, b.z1 + 0.16)
				table.insert(ledges, out[#out])
			end
			local top = if over then b.y1 - 0.02 else b.y1 + 0.02
			if under(b.y0 - 0.12, b.y0 - 0.02, 0.45) then
				piece(b.x0 - 0.09, b.x1 + 0.09, b.y0 - 0.11, b.y0 - 0.01, b.z0 - 0.02, b.z1 + 0.1)
			end
			if w >= d then
				piece(b.x0 - 0.06, b.x0 + 0.06, b.y0 - 0.05, top, b.z0 - 0.04, b.z1 + 0.06)
				piece(b.x1 - 0.06, b.x1 + 0.06, b.y0 - 0.05, top, b.z0 - 0.04, b.z1 + 0.06)
			else
				piece(b.x0 - 0.03, b.x1 + 0.03, b.y0 - 0.05, top, b.z0 - 0.06, b.z0 + 0.06)
				piece(b.x0 - 0.03, b.x1 + 0.03, b.y0 - 0.05, top, b.z1 - 0.06, b.z1 + 0.06)
			end
			continue
		end
		-- Four corner bars, a foot, a stepped roof and its finial.
		for _, i in { -1, 1 } do
			for _, j in { -1, 1 } do
				local cx, cz = x + i * (w / 2 - t / 2 + 0.03), z + j * (d / 2 - t / 2 + 0.03)
				piece(cx - t / 2, cx + t / 2, b.y0 + 0.02, b.y1 - 0.02, cz - t / 2, cz + t / 2)
			end
		end
		if under(b.y0 - 0.12, b.y0 - 0.02, 0.45) then
			piece(b.x0 - 0.1, b.x1 + 0.1, b.y0 - 0.1, b.y0 + 0.04, b.z0 - 0.1, b.z1 + 0.1)
			if under(b.y0 - 0.3, b.y0 - 0.12, 0.2) then
				piece(x - w * 0.18, x + w * 0.18, b.y0 - 0.24, b.y0 - 0.1, z - d * 0.18, z + d * 0.18)
			end
		end
		if room(b.y1 + 0.02, b.y1 + 0.12, 0.45) then
			piece(b.x0 - 0.15, b.x1 + 0.15, b.y1 - 0.04, b.y1 + 0.1, b.z0 - 0.15, b.z1 + 0.15)
			table.insert(ledges, out[#out])
			if room(b.y1 + 0.12, b.y1 + 0.5, 0.3) then
				piece(x - w * 0.34, x + w * 0.34, b.y1 + 0.1, b.y1 + 0.28, z - d * 0.34, z + d * 0.34)
				piece(x - 0.07, x + 0.07, b.y1 + 0.28, b.y1 + 0.44, z - 0.07, z + 0.07)
			end
		end
	end

	-- ---- The roof: a coping round the flat top's edge and the plant standing on it
	local roof: Box? = nil
	for _, b in boxes do
		if b.block and not b.pane and not b.vehicle and b.x1 - b.x0 >= 10 and b.z1 - b.z0 >= 8 and b.y1 > 8 then
			-- (A roof covers a wall, and nothing big covers it.)
			if not roof or b.y1 > roof.y1 + 0.02 then
				local over = false
				for _, w in walls do
					if b == w or (b.x0 < w.x0 + 2.5 and b.x1 > w.x1 - 2.5 and b.z0 < w.z0 + 2.5 and b.z1 > w.z1 - 2.5 and b.y1 >= w.y1 - 0.1) then
						over = true
						break
					end
				end
				if over then
					roof = b
				end
			end
		end
	end
	if roof then
		local y = roof.y1
		-- Free places on a grid, from the back.
		local function spot(w: number, d: number, h: number): (number?, number?)
			local z = roof.z0 + 2 + d / 2
			while z < roof.z1 - 2 - d / 2 do
				local x = roof.x0 + 2 + w / 2 + random() * 1.5
				while x < roof.x1 - 2 - w / 2 do
					if free(x - w / 2 - 0.5, x + w / 2 + 0.5, y + 0.3, y + h + 0.4, z - d / 2 - 0.5, z + d / 2 + 0.5, nil, nil, boxes) then
						local ok = true
						for _, p in out do
							if p.y + p.h / 2 > y + 0.1 and math.abs(p.x - x) < (p.w + w) / 2 + 0.5 and math.abs(p.z - z) < (p.d + d) / 2 + 0.5 then
								ok = false
								break
							end
						end
						if ok then
							return x, z
						end
					end
					x += 1.5
				end
				z += 1.5
			end
			return nil, nil
		end
		local flat = free(roof.x0 + 3, roof.x1 - 3, y + 6, y + 7, roof.z0 + 2, roof.z0 + 4, nil, nil, boxes)
		if flat then
			local x, z = spot(3.4, 2.8, 2.6)
			if x and z then
				add({ x = x, y = y + 0.2, z = z, w = 3.8, h = 0.5, d = 3, c = "5f696f", m = "Metal", far = true })
				add({ x = x, y = y + 1.4, z = z, w = 3.4, h = 2, d = 2.6, c = "ccd3d7", m = "Metal", far = true })
				add({ x = x, y = y + 2.45, z = z, w = 2, h = 0.2, d = 2, c = "343c42", m = "Metal", s = "Cyl", far = true })
				add({ x = x, y = y + 2.58, z = z, w = 2, h = 0.08, d = 0.14, c = "aeb7bd", m = "Metal" })
				add({ x = x, y = y + 2.58, z = z, w = 0.14, h = 0.1, d = 2, c = "aeb7bd", m = "Metal" })
				for i = 1, 4 do
					add({ x = x, y = y + 0.6 + i * 0.35, z = z, w = 3.0, h = 0.1, d = 2.68, c = "8b959b", m = "Metal" })
				end
			end
			for i = 1, 2 do
				local vx, vz = spot(1, 1, 2)
				if vx and vz then
					local tall = 1.4 + random() * 0.8
					add({ x = vx, y = y + tall / 2, z = vz, w = 0.7, h = tall, d = 0.7, c = "9aa4aa", m = "Metal", s = "Cyl", far = true })
					add({ x = vx, y = y + tall + 0.15, z = vz, w = 1.15, h = 0.3, d = 1.15, c = "7b858b", m = "Metal", s = "Cyl", far = true })
				end
			end
			if tower and roof.y1 > 20 and not (x and z) then
				-- (A tower's narrow top: a smaller unit.)
				x, z = spot(2, 1.6, 1.6)
				if x and z then
					add({ x = x, y = y + 0.15, z = z, w = 2.2, h = 0.4, d = 1.8, c = "5f696f", m = "Metal", far = true })
					add({ x = x, y = y + 0.95, z = z, w = 2, h = 1.3, d = 1.6, c = "ccd3d7", m = "Metal", far = true })
					add({ x = x, y = y + 1.65, z = z, w = 1.3, h = 0.16, d = 1.3, c = "343c42", m = "Metal", s = "Cyl", far = true })
					for i = 1, 3 do
						add({ x = x, y = y + 0.45 + i * 0.27, z = z, w = 1.7, h = 0.09, d = 1.68, c = "8b959b", m = "Metal" })
					end
				end
			end
			local hx, hz = spot(2.6, 2.6, 1)
			if hx and hz then
				add({ x = hx, y = y + 0.3, z = hz, w = 2.6, h = 0.7, d = 2.6, c = "8b959b", m = "Metal", far = true })
				add({ x = hx, y = y + 0.72, z = hz, w = 2.8, h = 0.16, d = 2.8, c = "b9c1c6", m = "Metal", far = true })
				add({ x = hx, y = y + 0.86, z = hz + 1, w = 0.7, h = 0.14, d = 0.16, c = "3a4248", m = "Metal" })
			end
		end
	end

	-- A glass tower's top: a safety rail round its edge.
	-- (Not with much on it already: a helicopter pad's lights, a garden.)
	local busy, first = 0, #out
	if roof and tower then
		for _, b in boxes do
			if b.y0 > roof.y1 - 0.6 and b.y1 > roof.y1 + 0.1 and b.x1 > roof.x0 and b.x0 < roof.x1 and b.z1 > roof.z0 and b.z0 < roof.z1 then
				busy += 1
			end
		end
	end
	if roof and tower and roof.y1 > 20 and busy <= 7 then
		local y, e = roof.y1, 0.35
		local whole = true
		local c = "c9d1d6"
		for _, side in { "n", "s", "e", "w" } do
			local along = side == "n" or side == "s"
			local lo, hi = if along then roof.x0 + e else roof.z0 + e, if along then roof.x1 - e else roof.z1 - e
			local at = if side == "n" then roof.z0 + e elseif side == "s" then roof.z1 - e elseif side == "e" then roof.x1 - e else roof.x0 + e
			local function bar(a: number, b: number, y0: number, y1: number, t: number): boolean
				local x0, x1 = if along then a else at - t, if along then b else at + t
				local z0, z1 = if along then at - t else a, if along then at + t else b
				if not free(x0, x1, y0 + 0.05, y1, z0, z1, roof, nil, boxes) then
					return false
				end
				add({ x = (x0 + x1) / 2, y = (y0 + y1) / 2, z = (z0 + z1) / 2, w = x1 - x0, h = y1 - y0, d = z1 - z0, c = c, m = "Metal" })
				return true
			end
			if bar(lo - 0.07, hi + 0.07, y + 1.25, y + 1.39, 0.07) then
				bar(lo + 0.07, hi - 0.07, y + 0.68, y + 0.78, 0.05)
				local n = math.max(2, math.floor((hi - lo) / 3 + 0.5))
				-- (Each corner's post belongs to the front and back ones.)
				for i = if along then 0 else 1, if along then n else n - 1 do
					local u = lo + (hi - lo) * i / n
					bar(u - 0.07, u + 0.07, y - 0.05, y + 1.25, 0.07)
				end
			else
				whole = false
			end
		end
		-- (All the way round, or none.)
		while not whole and #out > first do
			table.remove(out)
		end
	end
	-- A window cleaner's cradle on one side, two thirds of the way up, on its cables.
	if cradle then
		local f, metal = cradle.f, cradle.metal
		local wide = math.min(5.2, (f.u1 - f.u0) * 0.6)
		local u = (f.u0 + f.u1) / 2
		local v = f.v0 + (f.v1 - f.v0) * 0.62
		if clear(f, u - wide / 2 - 0.3, u + wide / 2 + 0.3, v - 0.3, f.v1, 0.6, 2.1) then
			local a, b = u - wide / 2, u + wide / 2
			on(f, a, b, v, v + 0.18, 0.6, 1.9, "6b757b", "Metal", true)
			on(f, a, b, v + 0.18, v + 0.6, 1.8, 1.9, "f2b632", "Metal", true)
			on(f, a, b, v + 1.25, v + 1.37, 1.78, 1.9, "f2b632", "Metal")
			on(f, a, b, v + 1.25, v + 1.37, 0.6, 0.72, "f2b632", "Metal")
			for _, k in { a + 0.06, b - 0.06 } do
				on(f, k - 0.06, k + 0.06, v + 0.18, v + 1.25, 1.78, 1.9, "f2b632", "Metal")
				on(f, k - 0.06, k + 0.06, v + 0.18, v + 1.25, 0.6, 0.72, "f2b632", "Metal")
				on(f, k - 0.05, k + 0.05, v + 1.3, v + 1.42, 0.72, 1.78, "f2b632", "Metal")
				-- (Its cable, up to an arm over the edge.)
				on(f, k - 0.04, k + 0.04, v + 1.42, f.v1 - 0.3, 1.21, 1.29, "3a4248", "Metal")
				on(f, k - 0.1, k + 0.1, f.v1 - 0.3, f.v1 - 0.08, -0.03, 1.4, metal, "Metal")
			end
			-- (A bucket.)
			on(f, a + 0.7, a + 1.25, v + 0.18, v + 0.78, 1, 1.55, "2f7fc1", "SmoothPlastic", nil, "Cyl")
		end
	end
	if round then
		if rest then
			rest()
		end
		TownYard.dress(round)
	end
	-- ---- Winter: snow lying on the sills, awnings and lanterns, and icicles under the roof's edge
	if winter then
		local SNOW, ICE = "f1f5f7", "d3e6f2"
		-- (Its own dice: the rest of the building is the same all year.)
		local dice = (seed or 1) * 7 % 2147483647 + 1
		local function chance(): number
			dice = (dice * 48271 + 11) % 2147483647
			return dice / 2147483647
		end
		for _, q in ledges do
			-- (A flat layer, a little short of the ledge's ends, never the same twice: mounds read as eggs.)
			local along = q.w > q.d
			local k = 0.84 + chance() * 0.12
			local long = math.max(q.w, q.d)
			local slip = (chance() - 0.5) * long * (1 - k) * 0.8
			local high = math.min(0.24, 0.12 + math.min(q.w, q.d) * 0.1) * (0.85 + chance() * 0.3)
			add({
				x = q.x + (if along then slip else 0), y = q.y + q.h / 2 + high / 2 - 0.02, z = q.z + (if along then 0 else slip),
				w = q.w * (if along then k else 0.96), h = high, d = q.d * (if along then 0.96 else k), c = SNOW, m = "Snow",
			})
		end
		for _, a in drifts do
			-- (A blanket along the wall, its lower edge uneven.)
			local t = a.s
			local ca, sa = math.cos(t.tilt), math.sin(t.tilt)
			local function lay(u: number, from: number, long: number, wide: number, high: number, up: number, shape: string?)
				local run = -t.run / 2 + from + long / 2
				local o = run * ca + (a.up + up) * sa
				local y = t.y - run * sa + (a.up + up) * ca
				local x, z = if t.axis == "x" then t.x + t.sign * o else t.x + u, if t.axis == "x" then t.z + u else t.z + t.sign * o
				add({ x = x, y = y, z = z, w = wide, h = high, d = long, c = SNOW, m = "Snow", far = true, slope = t, s = shape })
			end
			local band = math.min(t.run * 0.3, 1.5)
			lay(0, 0.02, band, t.wide - 0.1, 0.14, 0.04)
			local n = math.max(4, math.floor(t.wide / 1.3 + 0.5))
			local step = (t.wide - 0.1) / n
			local was = 0.5
			for i = 1, n do
				-- (Each tongue not far from the last one's length.)
				was = math.clamp(was + (chance() - 0.5) * 0.9, 0, 1)
				local long = 0.7 + was * math.min(1.5, t.run * 0.35)
				local wide = step * (if i == 1 or i == n then 1 else 1.5)
				lay(-t.wide / 2 + 0.05 + step * (i - 0.5), band - long / 2, long, wide, 0.24, 0, "Drop")
			end
		end
		-- A fire's lit indoors: smoke from each brick chimney.
		for _, b in boxes do
			local w, h, d = b.x1 - b.x0, b.y1 - b.y0, b.z1 - b.z0
			if b.block and not b.pane and not b.vehicle and b.m == "Brick" and math.min(w, d) > 0.9 and math.max(w, d) < 2.8 and h >= 2.4 and b.y1 > 7 and b.y0 > 2 then
				local x, z, top, open = (b.x0 + b.x1) / 2, (b.z0 + b.z1) / 2, b.y1, true
				for _, o in boxes do
					if o ~= b and not o.vehicle and o.x0 < b.x1 + 0.2 and o.x1 > b.x0 - 0.2 and o.z0 < b.z1 + 0.2 and o.z1 > b.z0 - 0.2 then
						if o.pane and o.y0 < b.y1 and o.y1 > b.y0 then
							open = false -- (A window on it: a bay, not a chimney.)
						elseif not o.slope and o.x0 < x and o.x1 > x and o.z0 < z and o.z1 > z and o.y1 > b.y1 and o.y0 > b.y1 - 1 then
							-- (Its cap and pot; anything bigger over it, and it's not one.)
							if o.x1 - o.x0 > w + 1.2 or o.y1 > b.y1 + 3 then
								open = false
							else
								top = math.max(top, o.y1)
							end
						end
					end
				end
				if open then
					add({ x = x, y = top, z = z, w = 0.7, h = 0.2, d = 0.7, c = "e9edf0", m = "Air", s = "Smoke", far = true })
				end
			end
		end
		-- Icicles: a few along some edges, no two lots alike, longest where the drip is and dying away to
		-- one side. Plenty of edges have none.
		local function icicles(x: number, y: number, z: number, axis: string, long: number, thick: number)
			if chance() < 0.3 then
				return
			end
			local n = math.clamp(math.floor(long / 11 + chance() * 1.2), 1, 3)
			for k = 1, n do
				-- (Each lot in its own stretch, so no two run together.)
				local at = ((k - 0.5 + (chance() - 0.5) * 0.7) / n - 0.5) * math.max(0, long - 2.4)
				local many = ({ 1, 2, 2, 4, 5, 6 })[math.floor(chance() * 6) + 1]
				local way = if chance() < 0.5 then -1 else 1
				local tall = 0.7 + chance() * 1.1
				local u = at - way * many * 0.14
				for i = 1, many do
					-- (y: the edge's underside. A quarter of each is up inside it, never out of its top.)
					local h = math.min(math.max(0.22, tall * (0.55 + chance() * 0.5)), thick * 3)
					local w = 0.08 + h * 0.07
					add({ x = if axis == "x" then x + u else x, y = y - h * 0.25, z = if axis == "x" then z else z + u, w = w, h = h, d = w, c = ICE, m = "Ice", s = "Drop" })
					u += way * (0.16 + chance() * 0.34)
					tall *= 0.72 + chance() * 0.3
				end
			end
		end
		-- (Along the lower edges of tiled roofs.)
		for _, b in boxes do
			local t = b.slope
			if t and b.m == "RoofShingles" and not b.vehicle and t.wide > 4 and t.run > 2.5 then
				local lip = t.run / 2 - 0.12
				local o = lip * math.cos(t.tilt)
				local x, z = if t.axis == "x" then t.x + t.sign * o else t.x, if t.axis == "x" then t.z else t.z + t.sign * o
				local y = t.y - lip * math.sin(t.tilt) - t.thick / 2 / math.cos(t.tilt)
				-- (Not where it comes down onto a wall or another roof.)
				if free(x - 0.3, x + 0.3, y - 1.2, y - 0.15, z - 0.3, z + 0.3, b, nil, boxes) then
					icicles(x, y, z, if t.axis == "x" then "z" else "x", t.wide, t.thick / math.cos(t.tilt))
				end
			end
		end
		-- (The models' own ledges round the top of a wall too, where ours isn't.)
		for _, f in faces do
			local L = f.u1 - f.u0
			local ours = false
			for _, e in eaves do
				ours = ours or e.f == f
			end
			local low: Rect? = nil
			for _, b in near(f) do
				local q = rectOn(f, b)
				if not ours and L >= 6 and b.block and not b.pane and not b.slope and q.n1 > 0.25 and q.n1 < 3 and q.n0 < 0.1 and q.v1 - q.v0 < 2.5 and q.v0 > f.v1 - 2.6 and q.v0 < f.v1 + 0.6 and q.u0 < f.u0 + 1 and q.u1 > f.u1 - 1 then
					if not low or q.v0 < low.v0 then
						low = q
					end
				end
			end
			if low then
				local out2 = f.plane + f.sign * (low.n1 - 0.14)
				local mid, long = (f.u0 + f.u1) / 2, L
				if f.axis == "z" then
					icicles(mid, low.v0, out2, "x", long, low.v1 - low.v0)
				else
					icicles(out2, low.v0, mid, "z", long, low.v1 - low.v0)
				end
			end
		end
		for _, e in eaves do
			-- (Under the moulding's outer edge.)
			local q, out2 = e.p, e.f.plane + e.f.sign * 0.3
			if e.f.axis == "z" then
				icicles(q.x, q.y - q.h / 2, out2, "x", q.w, q.h)
			else
				icicles(out2, q.y - q.h / 2, q.z, "z", q.d, q.h)
			end
		end
	end
	return out
end

return TownDetail
