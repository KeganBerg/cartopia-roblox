--!strict
-- What stands round a town's buildings: kerbs, door steps and mats, edged paths, flower beds, planters,
-- fence posts and rails, berries on the bushes and, behind, a back door with the bins, firewood or
-- delivery crates by it. In winter, snow on the top of whatever is out in the open.
--
-- Part of shared/TownDetail, which works out the building itself and passes its helpers in (c). All of
-- it keeps to the building's own lot and clear of everything the model has there.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local Nature = shared("Nature")
local Clusters = shared("PlantClusters")

local TownYard = {}

type Box = { [string]: any }
type Face = { [string]: any }

local SNOW = "f1f5f7"
local GREENS = { "2f6e37", "3c7f41", "27602f" }

-- The plain balls that stand for bushes and flowers on the buildings' models: real leaves and petals go
-- in their place (the client takes the balls off the screen: client/TownDetail stoodIn). By colour:
-- the smallest and biggest that's one (bowling balls and fruit share a colour or two).
local LEAFY: { [string]: { number } } = {
	["43a047"] = { 1.1, 3 }, ["2e7d32"] = { 0.45, 3 }, ["1e5921"] = { 0.8, 3 }, ["216025"] = { 0.6, 3 }, ["388e3c"] = { 1.5, 3 }, ["558b2f"] = { 0.5, 1 },
	["66bb6a"] = { 1, 4.6 }, ["7cb342"] = { 0.35, 0.8 }, ["2e5d3a"] = { 1.8, 3.2 }, ["356b43"] = { 1.8, 3.2 }, ["3c7a4c"] = { 1.2, 2.2 },
}
-- (A flower's heart, and its size: 0.45 to 1.3 but for these.)
local PETALS: { [string]: string } = {
	ff4081 = "#ffd23f", ffeb3b = "#e08a1e", ffffff = "#ffd23f", ec407a = "#ffd23f", ab47bc = "#ffd23f", ef5350 = "#ffd23f", ffca28 = "#e08a1e", f06292 = "#ffd23f",
	ff7043 = "#ffd23f", ce93d8 = "#ffd23f", fff176 = "#e08a1e", fdd835 = "#e08a1e",
}
local SIZES: { [string]: { number } } = { ffeb3b = { 0.75, 1.3 }, ff7043 = { 0.75, 1 }, f06292 = { 0.45, 0.56 } }
-- The balls of a bunch this colour and size (tenths of a stud, give or take a hair), if it is one.
local byColour: { [string]: { { size: { number }, balls: { { number } } } } } = {}
for key, balls in Clusters :: { [string]: { { number } } } do
	local c, w, h, d = string.match(key, "^(%x+)|(%d+)|(%d+)|(%d+)$")
	if c and w and h and d then
		local list = byColour[c] or {}
		byColour[c] = list
		table.insert(list, { size = { tonumber(w) :: number, tonumber(h) :: number, tonumber(d) :: number }, balls = balls })
	end
end
local function bunchOf(c: string, w: number, h: number, d: number): { { number } }?
	local list = byColour[c]
	if not list then
		return nil
	end
	for _, one in list do
		local q = one.size
		if math.abs(q[1] - w) < 0.6 and math.abs(q[2] - h) < 0.6 and math.abs(q[3] - d) < 0.6 then
			return one.balls
		end
	end
	return nil
end

-- (from: the whole bunch it is one ball of, shared/PlantClusters.)
export type Plant = { b: Box, petal: string?, from: Box? }
function TownYard.plants(boxes: { Box }, grown: number?): { Plant }
	local k = grown or 1
	local out: { Plant } = {}
	local buds: { Box } = {}
	for _, b in boxes do
		local w, h, d = (b.x1 - b.x0) / k, (b.y1 - b.y0) / k, (b.z1 - b.z0) / k
		-- (Many balls in one mesh: a flower bed's, a rose arch's.)
		local bunch = if b.block or b.pane or b.vehicle then nil else bunchOf(b.c, w * 10, h * 10, d * 10)
		if bunch then
			local cx, cy, cz = (b.x0 + b.x1) / 2, (b.y0 + b.y1) / 2, (b.z0 + b.z1) / 2
			for _, o in bunch do
				local x, y, z, r, t = cx + o[1] * k, cy + o[2] * k, cz + o[3] * k, o[4] * k / 2, o[5] * k / 2
				table.insert(out, { b = { x0 = x - r, x1 = x + r, y0 = y - t, y1 = y + t, z0 = z - r, z1 = z + r, c = b.c, m = b.m } :: any, petal = if LEAFY[b.c] then nil else PETALS[b.c] or "#ffd23f", from = b })
			end
			continue
		end
		if b.block or b.slope or b.pane or b.lamp or b.vehicle or b.m == "Neon" or math.abs(w - d) > 0.12 * w or h < w * 0.6 or h > w * 1.25 then
			continue
		end
		local leafy = LEAFY[b.c]
		if leafy and w >= leafy[1] and w <= leafy[2] then
			table.insert(out, { b = b })
		elseif PETALS[b.c] and w >= (SIZES[b.c] or { 0.45 })[1] and w <= (SIZES[b.c] or { 0, 1.3 })[2] then
			table.insert(buds, b)
		end
	end
	-- (A flower has another, or leaves, right by it.)
	for i, b in buds do
		local function by(o: Box): boolean
			local x, y, z = (b.x0 + b.x1 - o.x0 - o.x1) / 2, (b.y0 + b.y1 - o.y0 - o.y1) / 2, (b.z0 + b.z1 - o.z0 - o.z1) / 2
			return math.sqrt(x * x + y * y + z * z) < (b.x1 - b.x0 + o.x1 - o.x0) / 2 + 0.9 * k
		end
		local near = false
		for j, o in buds do
			near = near or (i ~= j and by(o))
		end
		for _, o in out do
			near = near or (o.petal == nil and by(o.b))
		end
		if near then
			table.insert(out, { b = b, petal = PETALS[b.c] })
		end
	end
	return out
end

-- Plants of shared/Nature's kit (far: their leaves and petals seen from far off too).
function TownYard.plant(c: any, grow: ({ any }) -> (), far: boolean)
	local list: { any } = {}
	grow(list)
	for _, q in list do
		local role = string.match(q.mesh, ":(%w+)$")
		c.add({ n = q.n, mesh = q.mesh, x = q.u, y = q.y, z = q.v, w = q.w, h = q.h, d = q.d, ry = q.ry, c = string.lower(string.sub(q.c, 2)), m = q.m, s = "Mesh", far = far and role ~= "shade" and role ~= "heart" and role ~= "stem" })
	end
end

-- The model's own bushes and flowers, grown for real. (First of all a building's detail, so that its
-- limit never leaves one out: their balls are gone.)
function TownYard.grow(c: any)
	c.planted = {}
	for i, one in TownYard.plants(c.boxes) do
		local b = one.b
		c.planted[one.from or b] = true
		local w, h = b.x1 - b.x0, b.y1 - b.y0
		local x, z = (b.x0 + b.x1) / 2, (b.z0 + b.z1) / 2
		local salt = c.seed % 997 + i * 7
		TownYard.plant(c, function(out)
			if one.petal then
				-- (A bud's a clump, its stems down where the ball sat.)
				-- (In a box or a tub they grow out of its soil, and keep inside it.)
				local y, wide = b.y0 - h * 0.08, w * 1.25
				for _, o in c.boxes do
					if o.block and not o.pane and o.x0 < x and o.x1 > x and o.z0 < z and o.z1 > z and o.y1 > b.y0 - 0.3 and o.y1 < b.y1 and o.y1 - o.y0 < 2.5 then
						y = math.max(y, o.y1 - 0.04)
						wide = math.min(wide, 2.1 * math.min(x - o.x0, o.x1 - x, z - o.z0, o.z1 - z))
					end
				end
				-- (At a bush's edge: in among its leaves, or they'd hang in the air beside it.)
				for _, o in c.boxes do
					if not o.block and LEAFY[o.c] and o.x0 - 0.2 < x and o.x1 + 0.2 > x and o.z0 - 0.2 < z and o.z1 + 0.2 > z and o.y1 > b.y0 - 0.3 and o.y0 < b.y0 and o.x1 - o.x0 > w * 1.5 then
						x, z = x + ((o.x0 + o.x1) / 2 - x) * 0.4, z + ((o.z0 + o.z1) / 2 - z) * 0.4
						y -= h * 0.3
						wide = w
						break
					end
				end
				Nature.flowers(out, "Yard", x, y, z, math.max(wide, w * 0.6), salt, "#" .. b.c, one.petal)
			else
				Nature.bush(out, "Yard", x, b.y0, z, w * 1.1, h * 1.06, salt, c.winter)
				-- (Snow sunk among the leaves: a whole cap of it made a white boulder of the bush. And a
				-- little ball among many needs no dark side.)
				for j = #out, 1, -1 do
					local q = out[j]
					if string.find(q.mesh, ":cap") then
						q.y -= h * 0.13
						q.w, q.d = q.w * 0.94, q.d * 0.94
					elseif one.from and string.find(q.mesh, ":shade") then
						table.remove(out, j)
					end
				end
			end
		end, true)
	end
end

-- How far from a wall its lot's edge is.
local function room(f: Face, lot: Box): number
	if f.axis == "z" then
		return if f.sign > 0 then lot.z1 - f.plane else f.plane - lot.z0
	end
	return if f.sign > 0 then lot.x1 - f.plane else f.plane - lot.x0
end

-- A box on a face, in the building's frame.
local function solid(f: Face, u0: number, u1: number, v0: number, v1: number, n0: number, n1: number, c: string, m: string): Box
	local a, b = f.plane + f.sign * n0, f.plane + f.sign * n1
	local lo, hi = math.min(a, b), math.max(a, b)
	if f.axis == "z" then
		return { x0 = u0, x1 = u1, y0 = v0, y1 = v1, z0 = lo, z1 = hi, c = c, m = m, block = true }
	end
	return { x0 = lo, x1 = hi, y0 = v0, y1 = v1, z0 = u0, z1 = u1, c = c, m = m, block = true }
end

-- The ground at a place: the lot, or the slab or lawn the model lays on it. nil where it isn't level
-- under the whole of the space.
local function ground(c: any, x0: number, x1: number, z0: number, z1: number): number?
	local lot = c.lot
	if x0 < lot.x0 or x1 > lot.x1 or z0 < lot.z0 or z1 > lot.z1 then
		return nil
	end
	local y = lot.y1
	for _, b in c.boxes do
		if b.y0 < 0.3 and b.y1 > lot.y1 and b.y1 <= 1.35 and b.x1 > x0 and b.x0 < x1 and b.z1 > z0 and b.z0 < z1 and not b.vehicle then
			if not b.block or b.x0 > x0 or b.x1 < x1 or b.z0 > z0 or b.z1 < z1 then
				return nil
			end
			y = math.max(y, b.y1)
		end
	end
	return y
end

-- Whether a space is empty, of the model's pieces and of the ones added so far.
local function empty(c: any, x0: number, x1: number, y0: number, y1: number, z0: number, z1: number): boolean
	if not c.free(x0, x1, y0, y1, z0, z1, nil, nil, c.boxes) then
		return false
	end
	for _, b in c.boxes do
		-- (Nor in the way of a parked car.)
		if b.vehicle and b.x0 < x1 + 0.3 and b.x1 > x0 - 0.3 and b.z0 < z1 + 0.3 and b.z1 > z0 - 0.3 and b.y0 < y1 then
			return false
		end
	end
	for _, p in c.out do
		if math.abs(p.x - (x0 + x1) / 2) < (p.w + x1 - x0) / 2 and math.abs(p.y - (y0 + y1) / 2) < (p.h + y1 - y0) / 2 and math.abs(p.z - (z0 + z1) / 2) < (p.d + z1 - z0) / 2 then
			return false
		end
	end
	return true
end

-- The doors on a face: { from, to } along it.
local function doors(c: any, f: Face): { { number } }
	local list = {}
	for _, b in c.near(f) do
		if b.block and not b.pane then
			local r = c.rectOn(f, b)
			local w = r.u1 - r.u0
			if w >= 2 and w <= 12 and r.v1 - r.v0 >= 4.2 and r.v0 < 2.5 and r.n1 < 0.9 and r.n1 > 0 and r.n1 - r.n0 < 0.9 then
				table.insert(list, { r.u0, r.u1 })
			end
		end
	end
	return list
end

-- ---- A back door, on a building's largest wall at the back that has none. Put in before the doors
-- get their panels and frames, and told to the rest as one of the model's own pieces.
function TownYard.backDoor(c: any)
	local best: Face? = nil
	for _, f in c.faces do
		if f.back and f.v0 < 1.6 and f.v1 - f.v0 >= 7.5 and f.u1 - f.u0 >= 8 and room(f, c.lot) > 0.9 and (not best or f.u1 - f.u0 > best.u1 - best.u0) then
			best = f
		end
	end
	local f = best
	if not f or #doors(c, f) > 0 then
		return
	end
	-- (The front door's colour, at home.)
	local colour = if c.home then "6b5140" else "56636b"
	for _, g in c.faces do
		if g.front and c.home then
			for _, b in c.near(g) do
				local r = c.rectOn(g, b)
				if b.block and not b.pane and (b.m == "Wood" or b.m == "WoodPlanks") and r.u1 - r.u0 > 2 and r.u1 - r.u0 < 5 and r.v1 - r.v0 > 4 and r.v0 < 2.5 and r.n1 < 0.9 then
					colour = b.c
				end
			end
		end
	end
	local L = f.u1 - f.u0
	local want = f.u0 + L * 0.3
	local at, far = nil :: number?, math.huge
	local u = f.u0 + 2
	while u <= f.u1 - 2 do
		-- (Rather where its roof stays clear of a window's frame.)
		local d = math.abs(u - want) + (if c.clear(f, u - 2.5, u + 2.5, 1.4, 8.2, 0.02, 1.2) then 0 else 100)
		if d < far then
			local b = solid(f, u - 1.8, u + 1.8, f.v0, f.v0 + 7.2, 0.35, 0.85)
			local g = ground(c, b.x0, b.x1, b.z0, b.z1)
			if c.clear(f, u - 1.8, u + 1.8, math.max(f.v0, 1.4), 7.4, 0.02, 1.2) and g and empty(c, b.x0, b.x1, 1.4, 7.4, b.z0, b.z1 - 0.02) then
				at, far = u, d
			end
		end
		u += 0.25
	end
	if not at then
		return
	end
	local b = solid(f, at - 1.4, at + 1.4, 0, 1, 0.35, 0.85)
	local g = (ground(c, b.x0, b.x1, b.z0, b.z1) or c.lot.y1) :: number
	local base = g + 0.4
	-- (Above the wall's own foot, where the model has one.)
	for _, o in c.near(f) do
		local q = c.rectOn(f, o)
		if o.block and not o.pane and q.v0 < 0.6 and q.v1 < 1.6 and q.n0 < 0.02 and q.n1 > 0.02 and q.n1 < 0.35 and q.u0 < at and q.u1 > at then
			base = math.max(base, q.v1)
		end
	end
	local top = base + 5.9
	if top > f.v1 - 0.8 then
		return
	end
	local function put(u0: number, u1: number, v0: number, v1: number, n0: number, n1: number, col: string, m: string)
		c.on(f, u0, u1, v0, v1, n0, n1, col, m)
		local s = solid(f, u0, u1, v0, v1, n0, n1, col, m)
		table.insert(c.boxes, s)
		table.insert(c.near(f), s)
	end
	put(at - 1.2, at + 1.2, base, top, -0.05, 0.14, colour, "SmoothPlastic")
	-- (Its step, and a little roof over it.)
	local deep = math.min(1.5, room(f, c.lot) - 0.15)
	if base - g > 0.7 then
		put(at - 1.75, at + 1.75, g - 0.05, g + (base - g) / 2, -0.05, deep, "a7aeb3", "Concrete")
		put(at - 1.75, at + 1.75, g + (base - g) / 2, base, -0.05, deep - 0.45, "a7aeb3", "Concrete")
	else
		put(at - 1.75, at + 1.75, g - 0.05, base, -0.05, deep, "a7aeb3", "Concrete")
	end
	if top + 1.1 < f.v1 - 0.9 and c.clear(f, at - 2.4, at + 2.4, top + 0.5, top + 1.1, 0.02, 1.4) then
		put(at - 1.8, at + 1.8, top + 0.72, top + 0.92, -0.05, 1.35, "59646b", "Metal")
		table.insert(c.ledges, c.out[#c.out])
	end
	c.back = { f = f, u = at }
end

function TownYard.dress(c: any)
	local lot = c.lot
	local add, mix = c.add, c.mix
	local dice = c.seed * 13 % 2147483647 + 5
	local function chance(): number
		dice = (dice * 48271 + 11) % 2147483647
		return dice / 2147483647
	end
	local function block(x0: number, x1: number, y0: number, y1: number, z0: number, z1: number, col: string, m: string, s: string?, hard: boolean?)
		add({ x = (x0 + x1) / 2, y = (y0 + y1) / 2, z = (z0 + z1) / 2, w = x1 - x0, h = y1 - y0, d = z1 - z0, c = col, m = m, s = s, solid = hard })
	end
	local function drop(x: number, y: number, z: number, w: number, h: number, d: number, col: string, m: string)
		add({ x = x, y = y, z = z, w = w, h = h, d = d, c = col, m = m, s = "Drop" })
	end

	local function plant(grow: ({ any }) -> ())
		TownYard.plant(c, grow, false)
	end
	local function cover(x: number, y: number, z: number, w: number, d: number, deep: number)
		add(Nature.cover(x, y, z, w, d, deep, math.floor(chance() * 9999)))
	end

	-- What's out in the open gets snow: gathered before our own things go in.
	local open: { Box } = {}
	if c.winter then
		for _, b in c.boxes do
			table.insert(open, b)
		end
	end

	-- ---- A kerb round the lot where the pavement shows, broken round whatever is there
	local KERB = mix("a9b0b5", "eadfc8", 0.25)
	local y0, y1 = lot.y1 - 0.2, lot.y1 + 0.07
	for _, side in { "n", "s", "e", "w" } do
		local along = side == "n" or side == "s"
		local lo, hi = if along then lot.x0 else lot.z0 + 0.55, if along then lot.x1 else lot.z1 - 0.55
		local at = if side == "n" then lot.z0 elseif side == "s" then lot.z1 - 0.55 elseif side == "w" then lot.x0 else lot.x1 - 0.55
		local taken: { { number } } = {}
		for _, b in c.boxes do
			if b.y0 < y1 + 0.2 and b.y1 > lot.y1 + 0.005 then
				local a0, a1, q0, q1 = b.z0, b.z1, b.x0, b.x1
				if not along then
					a0, a1, q0, q1 = b.x0, b.x1, b.z0, b.z1
				end
				if a0 < at + 0.55 and a1 > at then
					table.insert(taken, { q0 - 0.02, q1 + 0.02 })
				end
			end
		end
		for _, g in c.gaps(lo, hi, taken, 0.8) do
			if along then
				block(g[1], g[2], y0, y1, at - 0.02, at + 0.57, KERB, "Concrete")
			else
				block(at - 0.02, at + 0.57, y0, y1, g[1], g[2], KERB, "Concrete")
			end
		end
	end

	-- ---- Door steps: a worn edge, and a mat by the door
	for _, f in c.faces do
		if not f.front or f.v0 > 2 then
			continue
		end
		for _, door in doors(c, f) do
			local mid, wide = (door[1] + door[2]) / 2, door[2] - door[1]
			if wide > 7 then
				continue
			end
			-- (What's in front of it: a step, a path or the plain ground.)
			local top, from, deep, step = lot.y1, 0.2, 9, nil :: Box?
			for _, b in c.near(f) do
				local r = c.rectOn(f, b)
				if b.block and not b.pane and r.u0 < mid - 0.6 and r.u1 > mid + 0.6 and r.v0 < 0.9 and r.v1 < 1.6 and r.n1 > 0.9 and r.n0 < 0.8 and r.v1 > top then
					top, from, deep, step = r.v1, math.max(0.3, r.n0), r.n1, b
				end
			end
			if step and deep < 4 then
				local r = c.rectOn(f, step)
				if r.u1 - r.u0 > 2.5 and r.u1 - r.u0 < 9 and r.v1 > lot.y1 + 0.25 and c.clear(f, r.u0 - 0.1, r.u1 + 0.1, r.v1 - 0.16, r.v1 - 0.05, r.n1 + 0.01, r.n1 + 0.1) then
					c.on(f, r.u0 - 0.08, r.u1 + 0.08, r.v1 - 0.17, r.v1 + 0.03, r.n1 - 0.32, r.n1 + 0.1, mix(step.c, "ffffff", 0.35), "Concrete")
				end
			end
			local a, b = from + 0.35, math.min(deep - 0.4, from + 1.65)
			local half = math.min(1.25, wide * 0.4)
			local s = solid(f, mid - half, mid + half, top + 0.02, top + 0.5, a, b, "", "")
			if b - a > 0.6 and empty(c, s.x0, s.x1, s.y0 + 0.02, s.y1, s.z0, s.z1) then
				local col = if c.home then "7a5f45" else "3b444b"
				c.on(f, mid - half, mid + half, top - 0.03, top + 0.07, a, b, col, "Fabric")
				c.on(f, mid - half + 0.14, mid + half - 0.14, top, top + 0.09, a + 0.14, b - 0.14, mix(col, "ffffff", 0.14), "Fabric")
			end
		end
	end

	-- ---- Paths from the door: an edging either side
	for _, b in c.boxes do
		local w, h, d = b.x1 - b.x0, b.y1 - b.y0, b.z1 - b.z0
		if b.block and not b.pane and (b.m == "Limestone" or b.m == "Pebble" or b.m == "Concrete") and b.y1 < 1.4 and h < 0.95 and w >= 2 and w <= 5 and d >= 2.4 and b.z0 > 0 then
			for _, sx in { -1, 1 } do
				local x = if sx < 0 then b.x0 else b.x1
				if c.free(x - 0.16, x + 0.16, b.y1 + 0.02, b.y1 + 0.4, b.z0 + 0.3, b.z1 - 0.1, b, nil, c.boxes) then
					block(x - 0.15, x + 0.15, b.y1 - 0.25, b.y1 + 0.12, b.z0 + 0.1, b.z1 - 0.02, mix(b.c, "6f777d", 0.4), "Concrete")
				end
			end
		end
	end

	-- ---- Picket fences: a second rail low down, and a stouter capped post at each end
	for _, b in c.boxes do
		local w, h, d = b.x1 - b.x0, b.y1 - b.y0, b.z1 - b.z0
		if not (b.block and h < 0.5 and w >= 3 and d < 0.35 and b.y0 > 0.9 and b.y0 < 2.6) then
			continue
		end
		local pickets, another, highest = {}, false, 0
		for _, o in c.boxes do
			if o ~= b and o.c == b.c and o.x0 > b.x0 - 0.3 and o.x1 < b.x1 + 0.3 and o.z0 < b.z1 + 0.15 and o.z1 > b.z0 - 0.15 then
				if o.x1 - o.x0 < 0.7 and o.z1 - o.z0 < 0.5 and o.y0 < b.y0 and o.y1 > b.y1 and o.y1 < 4 then
					table.insert(pickets, o)
					highest = math.max(highest, o.y1)
				end
			end
			if o ~= b and o.block and math.abs(o.x0 - b.x0) < 0.2 and math.abs(o.x1 - b.x1) < 0.2 and math.abs(o.z0 - b.z0) < 0.1 and o.y1 - o.y0 < 0.5 and o.y0 < 3 then
				another = true
			end
		end
		if #pickets < 4 then
			continue
		end
		if not another and b.y0 > 1.3 then
			block(b.x0, b.x1, b.y0 - 1.1, b.y1 - 1.1, b.z0, b.z1, b.c, b.m)
		end
		table.sort(pickets, function(p, q)
			return p.x0 < q.x0
		end)
		for _, p in { pickets[1], pickets[#pickets] } do
			local x, z = (p.x0 + p.x1) / 2, (p.z0 + p.z1) / 2
			if c.free(x - 0.36, x + 0.36, highest + 0.05, highest + 0.9, z - 0.36, z + 0.36, p, nil, c.boxes) then
				block(x - 0.32, x + 0.32, p.y0, highest + 0.22, z - 0.32, z + 0.32, b.c, b.m)
				block(x - 0.42, x + 0.42, highest + 0.2, highest + 0.34, z - 0.42, z + 0.42, mix(b.c, "9aa5ad", 0.2), b.m)
				drop(x, highest + 0.52, z, 0.44, 0.44, 0.44, b.c, b.m)
			end
		end
	end

	-- ---- Bushes: berries in winter, blossom the rest of the year, on a bed of earth
	local planted: { [Box]: boolean } = c.planted
	for _, b in c.boxes do
		local w, h, d = b.x1 - b.x0, b.y1 - b.y0, b.z1 - b.z0
		local r, g, bl = tonumber(string.sub(b.c, 1, 2), 16) or 0, tonumber(string.sub(b.c, 3, 4), 16) or 0, tonumber(string.sub(b.c, 5, 6), 16) or 0
		if planted[b] or b.block or b.vehicle or b.y0 > 0.75 or math.max(w, d) > 3.2 or math.min(w, d, h) < 1.2 or math.abs(w - d) > 0.3 or math.abs(w - h) > 0.7 or not (g > r * 1.35 and g > bl * 1.25) then
			continue
		end
		local x, y, z = (b.x0 + b.x1) / 2, (b.y0 + b.y1) / 2, (b.z0 + b.z1) / 2
		local base = ground(c, x - 0.1, x + 0.1, z - 0.1, z + 0.1)
		if base and empty(c, x - w * 0.6, x + w * 0.6, base + 0.02, base + 0.1, z - d * 0.6, z + d * 0.6) == false then
			base = ground(c, b.x0 - w * 0.08, b.x1 + w * 0.08, b.z0 - d * 0.08, b.z1 + d * 0.08)
		end
		if base then
			add({ x = x, y = base + 0.02, z = z, w = w * 1.16, h = 0.12, d = d * 1.16, c = "5b4636", m = "Ground", s = "Cyl" })
		end
		local col = if c.winter then "c9302c" else ({ "f48fb1", "ffffff", "ffd54f" })[math.floor(chance() * 3) + 1]
		local turn = chance() * 6
		for i = 1, 7 do
			local a, up = turn + i * 2.4, 0.05 + (i % 3) * 0.22
			local flat = math.sqrt(1 - up * up)
			local s = if c.winter then 0.17 else 0.26
			drop(x + math.cos(a) * flat * w * 0.475, y + up * h * 0.475, z + math.sin(a) * flat * d * 0.475, s, s, s, col, "SmoothPlastic")
		end
	end

	-- ---- Along the front wall: flower beds at home, an evergreen in a tub at each end of a shop
	local function shrub(x: number, y: number, z: number, size: number)
		plant(function(out)
			Nature.bush(out, "Bed", x, y, z, size * 1.05, size * 0.95, math.floor(chance() * 9999), c.winter)
		end)
	end
	for _, f in c.faces do
		local L = f.u1 - f.u0
		if not f.front or f.v0 > 1.6 or L < 7 or f.axis ~= "z" then
			continue
		end
		local ways = doors(c, f)
		if c.home then
			local n0, n1 = 0.5, math.min(1.75, room(f, lot) - 0.3)
			if n1 < 1.3 then
				continue
			end
			-- (Found half a stud at a time.)
			local start: number? = nil
			local base = 0
			local u = f.u0 + 0.3
			while u <= f.u1 + 0.01 do
				local ok = false
				if u + 0.5 <= f.u1 - 0.2 then
					local s = solid(f, u, u + 0.5, 0, 1, n0, n1, "", "")
					local g = ground(c, s.x0, s.x1, s.z0 + 0.06, s.z1)
					if g and (not start or math.abs(g - base) < 0.01) and empty(c, s.x0, s.x1, g + 0.03, g + 1.3, s.z0 + 0.06, s.z1) then
						ok = true
						for _, w in ways do
							if u + 0.5 > w[1] - 0.6 and u < w[2] + 0.6 then
								ok = false
							end
						end
						if ok then
							base = g
						end
					end
				end
				if ok and not start then
					start = u
				elseif not ok and start then
					local a, b = start :: number, u
					start = nil
					if b - a >= 1.5 then
						local STONE = "a39f98"
						c.on(f, a, b, base - 0.05, base + 0.22, n0, n1 - 0.2, "4d3b2e", "Ground")
						c.on(f, a, b, base - 0.05, base + 0.34, n1 - 0.22, n1, STONE, "Limestone")
						c.on(f, a, a + 0.22, base - 0.05, base + 0.33, n0, n1 - 0.2, STONE, "Limestone")
						c.on(f, b - 0.22, b, base - 0.05, base + 0.33, n0, n1 - 0.2, STONE, "Limestone")
						local many = math.max(2, math.floor((b - a) / 0.85))
						for i = 1, many do
							local s = solid(f, 0, 0, 0, 0, (n0 + n1) / 2 - 0.08 + (chance() - 0.5) * 0.2, 0, "", "")
							local z = if f.sign > 0 then s.z1 else s.z0
							local x = a + 0.2 + (b - a - 0.4) * (i - 0.5) / many
							if i % 2 == 1 then
								shrub(x, base + 0.2, z, 0.85 + chance() * 0.15)
							else
								-- (Heather and hellebores now; brighter ones in the warm months.)
								local cols = if c.winter then { "b05c9c", "f2eef2", "8e4a86" } else { "ec407a", "ffd54f", "ffffff", "ff7043" }
								local col = cols[math.floor(chance() * #cols) + 1]
								plant(function(out)
									Nature.flowers(out, "Bed", x, base + 0.18, z, 0.85, math.floor(chance() * 9999), "#" .. col, if col == "ffd54f" then "#e08a1e" else "#ffd23f")
								end)
							end
						end
					end
				end
				u += 0.5
			end
		else
			for _, k in { -1, 1 } do
				-- (By each end of the wall, where there's no window behind it.)
				for _, off in { 1.3, 1.9 } do
					local u = if k < 0 then f.u0 + off else f.u1 - off
					local s = solid(f, u - 0.8, u + 0.8, 0, 1, 0.56, 2.16, "", "")
					local g = ground(c, s.x0, s.x1, s.z0, s.z1)
					local by = false
					for _, w in ways do
						by = by or (u + 1.1 > w[1] and u - 1.1 < w[2])
					end
					if g and not by and c.clear(f, u - 0.8, u + 0.8, g + 0.1, g + 3.9, 0.02, 2.2) and empty(c, s.x0, s.x1, g + 0.03, g + 4.1, s.z0, s.z1) then
						local x, z = (s.x0 + s.x1) / 2, (s.z0 + s.z1) / 2
						block(x - 0.62, x + 0.62, g - 0.05, g + 1.05, z - 0.62, z + 0.62, "4a545b", "Concrete", nil, true)
						block(x - 0.72, x + 0.72, g + 1.03, g + 1.22, z - 0.72, z + 0.72, "5d686f", "Concrete")
						block(x - 0.55, x + 0.55, g + 1.15, g + 1.26, z - 0.55, z + 0.55, "4d3b2e", "Ground")
						plant(function(out)
							-- (Clipped in two tiers.)
							Nature.bush(out, "Tub", x, g + 1.2, z, 1.5, 1.35, math.floor(chance() * 9999), c.winter, true)
							Nature.bush(out, "Tub", x, g + 2.25, z, 1.02, 1.2, math.floor(chance() * 9999), c.winter)
						end)
						break
					end
				end
			end
		end
	end

	-- ---- Behind: the bins, and firewood at home or the day's deliveries at a shop
	local back: Face? = if c.back then c.back.f else nil
	if not back then
		for _, f in c.faces do
			if f.back and f.v0 < 1.6 and (not back or f.u1 - f.u0 > back.u1 - back.u0) then
				back = f
			end
		end
	end
	if back then
		-- (Down a side, towards its back, where there's no room behind.)
		local sides: { Face } = { back }
		for _, f in c.faces do
			if f.axis == "x" and f.v0 < 1.6 and f.u1 - f.u0 >= 6 then
				table.insert(sides, f)
			end
		end
		local f = back
		local deep = 0
		local door = if c.back then c.back.u else (f.u0 + f.u1) / 2
		-- The nearest free stretch this far from the door, this wide and deep and tall: where it
		-- starts, and the ground. Sets the face it's on.
		local function look(wide: number, n1: number, tall: number, want: number): (number?, number)
			local best, far, on = nil :: number?, math.huge, 0
			local u = f.u0 + 0.5
			while u + wide <= f.u1 - 0.5 do
				local d = math.abs(u + wide / 2 - want)
				if d < far then
					local s = solid(f, u - 0.12, u + wide + 0.12, 0, 1, 0.56, n1, "", "")
					local g = ground(c, s.x0, s.x1, s.z0, s.z1)
					if g and c.clear(f, u, u + wide, math.max(g + 0.1, 1.3), g + tall, 0.02, n1) and empty(c, s.x0, s.x1, g + 0.08, g + tall, s.z0, s.z1) then
						local blocked = false
						for _, w in doors(c, f) do
							blocked = blocked or (u + wide > w[1] - 0.6 and u < w[2] + 0.6)
						end
						if not blocked then
							best, far, on = u, d, g
						end
					end
				end
				u += 0.3
			end
			return best, on
		end
		local function spot(wide: number, n1: number, tall: number, off: number): (number?, number)
			for i, side in sides do
				f = side
				deep = room(f, lot) - 0.1
				if deep >= n1 and (i == 1 or f.u0 < 0) then
					local u, g = look(wide, n1, tall, if i == 1 then door + off else f.u0 + 1.2 + wide / 2)
					if u and (i == 1 or u < (f.u0 + f.u1) / 2) then
						return u, g
					end
				end
			end
			return nil, 0
		end
		local function snow(u0: number, u1: number, v: number, n0: number, n1: number)
			if c.winter then
				local s = solid(f, u0, u1, v, v, n0, n1, "", "")
				cover((s.x0 + s.x1) / 2, v, (s.z0 + s.z1) / 2, s.x1 - s.x0, s.z1 - s.z0, 0.14)
			end
		end
		if c.home then
			-- Two wheelie bins: rubbish and recycling.
			do
				local u, g = spot(2.7, 1.85, 2.5, 4)
				if u then
					for i, col in { "3a4a42", "2f6ea3" } do
						local a = u + (i - 1) * 1.45
						c.on(f, a + 0.07, a + 1.13, g + 0.22, g + 1.95, 0.66, 1.66, col, "SmoothPlastic", nil, nil, true)
						c.on(f, a, a + 1.2, g + 1.93, g + 2.1, 0.58, 1.8, mix(col, "000000", 0.25), "SmoothPlastic")
						c.on(f, a + 0.3, a + 0.9, g + 1.72, g + 1.86, 1.64, 1.82, mix(col, "000000", 0.4), "SmoothPlastic")
						c.on(f, a + 0.3, a + 0.9, g + 0.95, g + 1.4, 1.64, 1.69, "e8ecee", "SmoothPlastic")
						for _, e in { a + 0.02, a + 0.98 } do
							c.on(f, e, e + 0.2, g, g + 0.5, 0.64, 1.14, "20262b", "SmoothPlastic", nil, if f.axis == "z" then "CylX" else "CylZ")
						end
						snow(a + 0.05, a + 1.15, g + 2.1, 0.62, 1.76)
					end
				end
			end
			-- Firewood, stacked between two posts.
			local smokes = false
			for _, b in c.boxes do
				smokes = smokes or (b.m == "Brick" and b.y1 > 7)
			end
			do
				local u, g = spot(3.2, 1.7, 2.1, -4.5)
				if u then
					for _, e in { u, u + 3.04 } do
						c.on(f, e, e + 0.16, g, g + 2, 0.66, 1.6, "5a4332", "Wood")
					end
					for row = 0, 3 do
						local many = if row % 2 == 0 then 6 else 5
						for i = 1, many do
							local r = 0.44 + chance() * 0.04
							local m = u + 1.6 + (i - (many + 1) / 2) * 0.475
							local v = g + 0.24 + row * 0.41
							local long = chance() * 0.1
							c.on(f, m - r / 2, m + r / 2, v - r / 2, v + r / 2, 0.66, 1.52 + long, "6d4f39", "Wood", nil, if f.axis == "z" then "CylZ" else "CylX")
							-- (The sawn end.)
							c.on(f, m - r * 0.4, m + r * 0.4, v - r * 0.4, v + r * 0.4, 1.5 + long, 1.535 + long, "d3ae7f", "Wood", nil, if f.axis == "z" then "CylZ" else "CylX")
						end
					end
					snow(u + 0.1, u + 3.1, g + 1.78, 0.62, 1.66)
				end
			end
		else
			-- A steel dumpster with two lids.
			local dumped = false
			do
				local n1 = 2.4
				local u, g = spot(3.7, n1, 2.9, 4.6)
				if not u then
					n1 = 1.95
					u, g = spot(3.7, n1, 2.9, 4.6)
				end
				if u then
					dumped = true
					local col = ({ "2f6b50", "3b5f80", "4f5a61" })[c.seed % 3 + 1]
					local dark = mix(col, "000000", 0.3)
					c.on(f, u, u + 3.6, g + 0.35, g + 2.2, 0.66, n1 - 0.1, col, "Metal", nil, nil, true)
					c.on(f, u - 0.08, u + 3.68, g + 2.05, g + 2.25, 0.6, n1 - 0.02, dark, "Metal")
					for i = 0, 3 do
						local a = u + 0.1 + i * 1.08
						c.on(f, a, a + 0.16, g + 0.4, g + 2.06, n1 - 0.12, n1 - 0.02, dark, "Metal")
					end
					for i = 0, 1 do
						local a = u + 0.03 + i * 1.8
						c.on(f, a, a + 1.74, g + 2.24, g + 2.38, 0.64, n1 - 0.04, "2a3238", "SmoothPlastic")
						c.on(f, a + 0.62, a + 1.12, g + 2.37, g + 2.45, n1 - 0.4, n1 - 0.2, "89949b", "Metal")
						snow(a + 0.08, a + 1.66, g + 2.38, 0.7, n1 - 0.45)
					end
					for _, a in { u + 0.15, u + 3.2 } do
						for _, n in { 0.72, n1 - 0.55 } do
							c.on(f, a, a + 0.25, g, g + 0.38, n, n + 0.38, "20262b", "SmoothPlastic", nil, if f.axis == "z" then "CylX" else "CylZ")
						end
					end
				end
			end
			-- Or, in a narrow yard, two round steel bins.
			if not dumped then
				local u, g = spot(1.9, 1.25, 2, 3.2)
				if u then
					for i = 0, 1 do
						local a = u + i * 0.98
						c.on(f, a, a + 0.72, g, g + 1.35, 0.53, 1.25, "8b969d", "Metal", nil, "Cyl", true)
						for _, h in { 0.42, 0.86 } do
							c.on(f, a - 0.03, a + 0.75, g + h, g + h + 0.07, 0.5, 1.28, "6d787f", "Metal", nil, "Cyl")
						end
						c.on(f, a - 0.05, a + 0.77, g + 1.33, g + 1.47, 0.48, 1.3, "a3adb3", "Metal", nil, "Cyl")
						c.on(f, a + 0.24, a + 0.48, g + 1.46, g + 1.58, 0.84, 0.94, "6d787f", "Metal")
						snow(a, a + 0.72, g + 1.5, 0.53, 1.25)
					end
				end
			end
			-- Wooden crates and a couple of boxes, just delivered.
			do
				-- (Less deep, and no second layer, where there's little room or a window above.)
				local n1, tall = 1.95, true
				local u, g = spot(3.5, n1, 2.9, -4.4)
				for _, try in { { 1.6, 2.9 }, { 1.95, 1.5 }, { 1.6, 1.5 } } do
					if not u then
						n1, tall = try[1], try[2] > 2
						u, g = spot(3.5, n1, try[2], -4.4)
					end
				end
				if u then
					local WOOD, SLAT = "a77c4f", "c49a69"
					local function crate(a: number, v: number)
						c.on(f, a + 0.05, a + 1.3, v + 0.05, v + 1.25, 0.68, n1 - 0.1, WOOD, "Wood", nil, nil, true)
						for _, h in { 0, 0.44, 0.88 } do
							c.on(f, a, a + 1.35, v + h + 0.02, v + h + 0.34, n1 - 0.12, n1 - 0.03, SLAT, "Wood")
						end
						for _, e in { a, a + 1.17 } do
							c.on(f, e, e + 0.18, v, v + 1.28, n1 - 0.05, n1 + 0.01, mix(SLAT, "000000", 0.15), "Wood")
						end
					end
					crate(u, g)
					crate(u + 1.45, g)
					if tall then
						crate(u + 0.55, g + 1.28)
					end
					-- (Cardboard, taped shut.)
					c.on(f, u + 2.9, u + 3.5, g, g + 0.55, 0.75, 1.45, "b98e62", "SmoothPlastic")
					c.on(f, u + 3.13, u + 3.27, g + 0.3, g + 0.59, 0.72, 1.48, "e5d3b0", "SmoothPlastic")
					if tall then
						snow(u + 0.6, u + 1.85, g + 2.53, 0.72, n1 - 0.12)
					else
						snow(u + 0.06, u + 1.29, g + 1.25, 0.72, n1 - 0.12)
						snow(u + 1.51, u + 2.74, g + 1.25, 0.72, n1 - 0.12)
					end
				end
			end
		end
	end

	-- ---- Snow on the small things out in the open: fence posts, letter boxes, benches, bushes
	-- (A roof that isn't a plain block, a hipped one say, reads wider than it is.)
	local function covered(b: Box, x: number, z: number): boolean
		for _, o in c.boxes do
			if o ~= b and not o.vehicle and o.y0 > b.y1 + 1.5 then
				local k = if o.block or o.slope then 0.5 else 0.36
				if math.abs(x - (o.x0 + o.x1) / 2) < (o.x1 - o.x0) * k and math.abs(z - (o.z0 + o.z1) / 2) < (o.z1 - o.z0) * k then
					return true
				end
			end
		end
		return false
	end
	local left = 44
	for _, b in open do
		local w, h, d = b.x1 - b.x0, b.y1 - b.y0, b.z1 - b.z0
		if left <= 0 then
			break
		end
		if planted[b] or b.vehicle or b.slope or b.pane or b.lamp or b.m == "Neon" or b.m == "Snow" or b.m == "Glass" or b.y1 < 1.3 or b.y1 > 6.5 or b.y0 > 5 then
			continue
		end
		if math.max(w, d) > 4.6 or math.min(w, d) < 0.24 or w * d < 0.1 then
			continue
		end
		if not b.block and math.max(w, d) < 1.25 then
			continue -- (Flower heads and knobs: a cap on each looks like a row of hats.)
		end
		local green = not b.block and h > 0.9
		if green then
			local r, g = tonumber(string.sub(b.c, 1, 2), 16) or 0, tonumber(string.sub(b.c, 3, 4), 16) or 0
			if g < r * 1.25 or h > 3.4 then
				continue
			end
		end
		local x, z = (b.x0 + b.x1) / 2, (b.z0 + b.z1) / 2
		-- (Under a roof, an awning or another thing: none.)
		-- (Well overhead, only what's over its middle counts.)
		if not c.free(b.x0 + 0.05, b.x1 - 0.05, b.y1 + 0.03, b.y1 + 2.5, b.z0 + 0.05, b.z1 - 0.05, b, nil, c.boxes) or not covered(b, x, z) then
			continue
		end
		local hidden = false
		for _, p in c.out do
			if p.y > b.y1 and math.abs(p.x - x) < (p.w + w) / 2 - 0.05 and math.abs(p.z - z) < (p.d + d) / 2 - 0.05 then
				hidden = true
				break
			end
		end
		if hidden then
			continue
		end
		left -= 1
		if green then
			drop(x, b.y1 - h * 0.1, z, w * 0.72, h * 0.3, d * 0.72, SNOW, "Snow")
		else
			local deep = math.clamp(math.min(w, d) * 0.34, 0.14, 0.42)
			cover(x, b.y1, z, w * 0.98, d * 0.98, deep * (0.5 + chance() * 0.2))
		end
	end
end

return TownYard
