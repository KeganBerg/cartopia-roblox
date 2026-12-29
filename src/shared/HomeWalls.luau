--!strict
-- Where a picture can hang in a home (shared/Homes items with `wall`): the bare stretches of the
-- walls that are really drawn there (shared/HomeRooms), clear of doors, windows, curtains, built-in
-- cupboards, the flat's own pictures and any furniture tall enough to be behind it.
--
-- A hung item is saved like any other piece (x, z, r on the half-stud grid, its back to the wall);
-- how far it then has to slide to lie flat on the wall is worked out here, the same on the server
-- (which checks it) and on every screen (which draws it). Plain arithmetic in the flat's own frame.

local env = (getfenv(1) :: any)
local function shared(name: string): any
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local Homes = shared("Homes")
local HomeTowers = shared("HomeTowers")
local HomeRooms = shared("HomeRooms")
local HomeFurniture = shared("HomeFurniture")

local HomeWalls = {}

HomeWalls.LOW, HomeWalls.HIGH = 4.2, 8 -- the band of wall a picture hangs in (its frame inside it)
HomeWalls.PROUD = 0.45 -- how far the thickest frame stands off the wall
HomeWalls.REACH = 1.25 -- the wall is within this of the piece's back
local HALF_PI = math.pi / 2

export type Box = { x0: number, x1: number, y0: number, y1: number, z0: number, z1: number, wall: boolean }

-- Pieces drawn in some frame, as boxes in the flat's (into: that frame to the flat's).
local function boxes(list: { any }, into: (number, number) -> (number, number), turned: number): { Box }
	local out: { Box } = {}
	for _, p in list do
		local w, h, d = p.w, p.h, p.d
		if p.rz and math.abs(math.sin(p.rz)) > 0.9 then
			w, h = h, w
		end
		local y0, y1 = p.y - h / 2, p.y + h / 2
		if y1 <= HomeWalls.LOW or y0 >= HomeWalls.HIGH then
			continue
		end
		local x, z = into(p.u, p.v)
		local a = (p.ry or 0) + turned
		local c, s = math.abs(math.cos(a)), math.abs(math.sin(a))
		local hx, hz = (w * c + d * s) / 2, (w * s + d * c) / 2
		local n = p.n :: string
		-- (The walls themselves, and the paint on them.)
		local wall = h >= 8 and string.match(n, "^Wardrobe") == nil and (string.find(n, "Wall") ~= nil or n == "RowEnd") and (p.t or 0) < 0.1 and p.m ~= "Glass"
		table.insert(out, { x0 = x - hx, x1 = x + hx, y0 = y0, y1 = y1, z0 = z - hz, z1 = z + hz, wall = wall })
	end
	return out
end

-- Everything built into a flat at picture height. st: its storey (over a shop: { f = its f }).
function HomeWalls.room(flat: any, st: any): { Box }
	local list = HomeRooms.flat(st, flat, true)
	if not flat.street then
		for _, p in HomeRooms.inside(st) do
			table.insert(list, p)
		end
	end
	return boxes(list, function(a, b)
		return HomeTowers.toFlat(flat, a, b)
	end, -flat.yaw)
end

-- The furniture standing there at picture height (hung things aside).
local function furniture(layout: { any }): { Box }
	local list = {}
	for _, p in layout do
		local it = Homes.item(p.i)
		if it and not it.wall and not it.rug then
			HomeFurniture.draw(HomeRooms.kit(list, p.x, p.z, p.r * HALF_PI, 1), it, nil)
		end
	end
	return boxes(list, function(a, b)
		return a, b
	end, 0)
end

-- The way a piece turned r faces, in the flat's frame.
function HomeWalls.facing(r: number): (number, number)
	local x, z = HomeTowers.turn(0, -1, r * HALF_PI)
	return math.floor(x + 0.5), math.floor(z + 0.5)
end

local function hits(b: Box, x0: number, x1: number, z0: number, z1: number): boolean
	return b.x0 < x1 and b.x1 > x0 and b.z0 < z1 and b.z1 > z0
end

-- Whether an item hangs flat at (x, z) turned r in a plan: how far it slides along the way it faces to lie on
-- the wall behind it (less than nothing: back towards the wall), or nil.
function HomeWalls.flat(plan: any, room: { Box }, more: { Box }?, it: any, x: number, z: number, r: number): number?
	local nx, nz = HomeWalls.facing(r)
	local tx, tz = math.abs(nz), math.abs(nx)
	local half = it.w / 2
	-- Its back, at the middle; how far a box's face is in front of it.
	local bx, bz = x - nx * it.d / 2, z - nz * it.d / 2
	local function front(b: Box): number
		return if nx > 0 then b.x1 - bx elseif nx < 0 then bx - b.x0 elseif nz > 0 then b.z1 - bz else bz - b.z0
	end
	-- The wall's face behind five places across it: all there, all level.
	local face: number? = nil
	for k = -2, 2 do
		local px, pz = bx + tx * k * (half - 0.05) / 2, bz + tz * k * (half - 0.05) / 2
		local at: number? = nil
		for _, b in room do
			if b.wall and b.y0 <= HomeWalls.LOW + 0.2 and b.y1 >= HomeWalls.HIGH - 0.2 then
				local across = if nx ~= 0 then pz > b.z0 and pz < b.z1 else px > b.x0 and px < b.x1
				local f = front(b)
				if across and math.abs(f) <= HomeWalls.REACH and (not at or f > at) then
					at = f
				end
			end
		end
		if not at or (face and math.abs(at - face) > 0.01) then
			return nil
		end
		face = at
	end
	local off = face :: number
	-- Seen from inside: whoever looks at it, two studs off, stands in the flat, out of the lifts.
	local ex, ez = bx + nx * (off + 2), bz + nz * (off + 2)
	if math.abs(ex) > plan.w / 2 - 0.5 or ez < 0.5 or ez > plan.d - 0.5 then
		return nil
	end
	local core = if Homes.TOP[plan.tier or ""] then plan.blocked[1] else nil
	if core and ex > core.x0 and ex < core.x1 and ez > core.z0 and ez < core.z1 then
		return nil
	end
	-- And nothing in the way of the frame on it.
	local a, b = off + 0.02, off + HomeWalls.PROUD
	local x0, x1 = math.min(bx + nx * a, bx + nx * b) - tx * half, math.max(bx + nx * a, bx + nx * b) + tx * half
	local z0, z1 = math.min(bz + nz * a, bz + nz * b) - tz * half, math.max(bz + nz * a, bz + nz * b) + tz * half
	for _, list in { room, more or {} } do
		for _, q in list do
			if hits(q, x0, x1, z0, z1) then
				return nil
			end
		end
	end
	return off
end

-- Puts `hang` on a flat's plan (shared/HomeTowers.plan), which Homes.fits asks for wall items.
function HomeWalls.on(plan: any, flat: any, st: any): any
	plan.tier = flat.tier
	local room: { Box }? = nil
	local function built(): { Box }
		room = room or HomeWalls.room(flat, st)
		return room :: { Box }
	end
	plan.hang = function(list: { any }, it: any, x: number, z: number, r: number): number?
		return HomeWalls.flat(plan, built(), furniture(list), it, x, z, r)
	end
	-- The nearest place to (x, z) it hangs, within reach of a pointer.
	plan.nearest = function(list: { any }, it: any, x: number, z: number): (number?, number?, number?)
		local all, more = built(), furniture(list)
		local best, bx, bz, br = 30 * 30, nil, nil, nil
		for r = 0, 3 do
			local nx, nz = HomeWalls.facing(r)
			local tx, tz = math.abs(nz), math.abs(nx)
			for _, b in all do
				if not b.wall then
					continue
				end
				-- Its face on this side, and the grid place whose back is nearest to it.
				local f = if nx > 0 then b.x1 elseif nx < 0 then b.x0 elseif nz > 0 then b.z1 else b.z0
				local mid = math.floor((f + (nx + nz) * it.d / 2) * 2 + 0.5) / 2
				local lo, hi = (if tx > 0 then b.x0 else b.z0) + it.w / 2, (if tx > 0 then b.x1 else b.z1) - it.w / 2
				local want = if tx > 0 then x else z
				local from = math.clamp(want, lo, math.max(lo, hi))
				for k = 0, 24 do
					local along = math.floor((from + (if k % 2 == 0 then 1 else -1) * math.ceil(k / 2) * 0.5) * 2 + 0.5) / 2
					local qx, qz = if tx > 0 then along else mid, if tx > 0 then mid else along
					local far = (qx - x) ^ 2 + (qz - z) ^ 2
					if far < best and Homes.fits(plan, list, it, qx, qz, r, nil, true) and HomeWalls.flat(plan, all, more, it, qx, qz, r) then
						best, bx, bz, br = far, qx, qz, r
						break
					end
				end
			end
		end
		return bx, bz, br
	end
	return plan
end

return HomeWalls
