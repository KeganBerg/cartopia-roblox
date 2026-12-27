--!strict
-- The Endless Depths' looks: the pieces of one floor (shared/Depths lays it out), built on each
-- client (client/Depths) and walked by tests/depths. Plain Luau, like shared/Catacombs, whose
-- detailed kit (bone walls, torches, skulls, braziers, chains, banners...) it reuses so the Depths
-- look like the Catacombs above them.
--
-- A floor's pieces: every room's walls (doorways framed in stone), floor, ceiling and its world's
-- dressing; the halls between; the start's stair down into it and the exit's stair on down; the
-- traps (pits under walkways, spike plates, swinging blades, fire grates, falling rocks, crumbling
-- stones, the flood room, the guard and his pillars); the puzzles (levers, memory tiles, braziers,
-- statues, the block) behind their portcullis; the chests and urns; the camp; the guardian's hall
-- and the thing that comes after you.
--
-- Moving parts carry a tag (client/Depths moves them by it on the server's clock):
--   dspike:<id> dblade:<id> djet:<id> drock:<id> dshadow:<id> crumble:<id> dflood:<id>
--   dguard:<id> dgate:<id> dlever:<pz>:<q> dtile:<pz>:<k> dplate:<pz> dbraz:<pz>:<q>
--   dstatue:<pz>:<q> dblock:<pz> dchest:<id> durn:<id> dchase dcamp dseal

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Cata = shared("Catacombs")
local Depths = shared("Depths")
local Worlds = shared("DepthsWorlds")
local put, frame, hash, shade = Cata.put, Cata.frame, Cata.hash, Cata.shade

local Look = {}

type Piece = { [string]: any }
type Frame = { x: number, y: number, z: number, yaw: number }

local HALF_PI = math.pi / 2
local Y, H = Depths.Y, Depths.H
local DOOR_W, DOOR_H = Depths.DOOR_W, Depths.DOOR_H
local WALK_W = Depths.WALK_W
local PIT = -7 -- a pit's floor, under the floor's height
local IRON = "#2c2a28"
local BONE, BONE_OLD = Cata.LOOK.bone, "#b8ab88"
local GOLD = "#d9a93a"
Look.PIT = PIT

-- The world frame at the floor's height (pieces in it are at world x, z; y over the floor).
local F0 = frame(0, Y, 0, 0)

-- Tag every piece from index `from` on.
local function tagFrom(out: { Piece }, from: number, tag: string)
	for i = from, #out do
		out[i].tag = tag
	end
end

-- Every piece from index `from` on is part of the wall `key`: client/Depths fades a hall's wall, and
-- all that hangs on it, while it stands between the camera and you.
local function cutFrom(out: { Piece }, from: number, key: string)
	for i = from, #out do
		out[i].cut = key
	end
end

-- A wall's frame: on the room's inside face, +l into the room, a along the wall; its length, and
-- a door's `at` (world z on an x side, world x on a z side) in its a.
local function wallFrame(rm: any, sd: string): (Frame, number, (number) -> number)
	if sd == "x0" then
		return frame(rm.x0, Y, rm.cz, HALF_PI), rm.z1 - rm.z0, function(at: number): number
			return -(at - rm.cz)
		end
	elseif sd == "x1" then
		return frame(rm.x1, Y, rm.cz, -HALF_PI), rm.z1 - rm.z0, function(at: number): number
			return at - rm.cz
		end
	elseif sd == "z0" then
		return frame(rm.cx, Y, rm.z0, 0), rm.x1 - rm.x0, function(at: number): number
			return at - rm.cx
		end
	end
	return frame(rm.cx, Y, rm.z1, math.pi), rm.x1 - rm.x0, function(at: number): number
		return -(at - rm.cx)
	end
end
Look.wallFrame = wallFrame

-- A frame at world (x, z) on the floor, facing so its +l runs along (dx, dz).
local function along(x: number, z: number, dx: number, dz: number, y: number?): Frame
	return frame(x, Y + (y or 0), z, math.atan2(dx, dz))
end

-- Whether a room has a pit (its floor only landings and a walkway or stones).
local function pitRoom(rm: any): boolean
	return rm.kind == "trap" and rm.sub ~= "guard"
end

-- The gaps in a wall (doors and the stair arch), in the wall's a: { a, half }.
local function gapsOf(rm: any, sd: string, toA: (number) -> number, dressing: boolean?): { { number } }
	local gaps = {}
	if dressing then
		-- (Things standing against the wall: levers, the clue tablet. The dressing keeps off them.)
		for _, rv in rm.reserve or {} do
			if rv.side == sd then
				table.insert(gaps, { toA(rv.at), rv.half })
			end
		end
	end
	local d = rm.doors[sd]
	if d then
		table.insert(gaps, { toA(d.at), DOOR_W / 2 })
	end
	if rm.stairSide == sd then
		local x, z = Depths.doorAt(rm, sd)
		table.insert(gaps, { toA(if sd == "x0" or sd == "x1" then z else x), DOOR_W / 2 })
	end
	return gaps
end

-- ---------------------------------------------------------------------------------------------
-- The shell: walls, floor, ceiling, doorframes.

-- A stone frame round a doorway in a wall, on its inside face: jambs, a lintel, its keystone.
local function doorframe(out: { Piece }, th: any, f: Frame, a: number, hall: boolean?)
	local trim = shade(th.trim, 1.08)
	for _, e in { -1, 1 } do
		put(out, f, "DoorJamb", "Block", a + e * (DOOR_W / 2 + 0.55), DOOR_H / 2, 0.3, 1.1, DOOR_H, 0.6, trim, th.wallM, { solid = true })
		put(out, f, "JambBase", "Block", a + e * (DOOR_W / 2 + 0.55), 0.5, 0.4, 1.5, 1, 0.8, shade(trim, 0.9), th.wallM, { fine = hall })
	end
	put(out, f, "Lintel", "Block", a, DOOR_H + 0.5, 0.3, DOOR_W + 2.6, 1, 0.6, trim, th.wallM, {})
	put(out, f, "Keystone", "Block", a, DOOR_H + 0.7, 0.48, 1.3, 1.5, 0.86, shade(trim, 1.12), th.wallM, {})
end

local function shell(out: { Piece }, fl: any, rm: any)
	local th = fl.theme
	local pit = pitRoom(rm) or rm.kind == "guardian"
	local yb = if pit then PIT - 1 else -2
	local w, d = rm.x1 - rm.x0, rm.z1 - rm.z0
	if not pit then
		put(out, F0, "Floor", "Block", rm.cx, -1, rm.cz, w + 2, 2, d + 2, th.floor, th.floorM, { solid = true })
	else
		put(out, F0, "PitFloor", "Block", rm.cx, PIT - 1, rm.cz, w + 2, 2, d + 2, shade(th.floor, 0.7), th.floorM, { solid = true })
	end
	put(out, F0, "Ceiling", "Block", rm.cx, H + 1, rm.cz, w + 2, 2, d + 2, th.ceil, th.wallM, { solid = true })
	for _, sd in { "x0", "x1", "z0", "z1" } do
		local f, len, toA = wallFrame(rm, sd)
		local gaps = gapsOf(rm, sd, toA)
		local from = #out + 1
		table.sort(gaps, function(a, b)
			return a[1] < b[1]
		end)
		local function seg(a0: number, a1: number, y0: number, y1: number)
			if a1 - a0 < 0.05 then
				return
			end
			put(out, f, "Wall", "Block", (a0 + a1) / 2, (y0 + y1) / 2, -1, a1 - a0, y1 - y0, 2, th.wall, th.wallM, { solid = true })
		end
		local at = -len / 2 - 2
		for _, g in gaps do
			seg(at, g[1] - g[2], yb, H + 2)
			seg(g[1] - g[2], g[1] + g[2], DOOR_H, H + 2)
			at = g[1] + g[2]
		end
		seg(at, len / 2 + 2, yb, H + 2)
		for _, g in gaps do
			doorframe(out, th, f, g[1])
		end
		if Worlds[th.key] and Worlds[th.key].open then
			cutFrom(out, from, `{rm.id}:{sd}`)
		end
	end
end

-- A hall's walls: one for each run of its open squares along a side, as { box, sd, a0, a1 }. The box
-- stands in for a room of that run (wallFrame, dressWall and the rest take it as one); a0..a1 how
-- far the stone goes along it, past a corner that turns away behind it and short of one that turns
-- toward it (the other wall's end is there).
local function wallsOf(hl: any): { any }
	local SQ = Depths.SQ
	local open = {}
	for _, sq in hl.open do
		open[sq[1] * 10 + sq[2]] = true
	end
	local out = {}
	for si, sd in { "x0", "x1", "z0", "z1" } do
		local s = Depths.STEP[sd]
		local alongX = s[1] == 0
		for line = 0, 2 do
			local from: number? = nil
			for k = 0, 3 do
				local i, j = if alongX then k else line, if alongX then line else k
				local wall = k < 3 and open[i * 10 + j] and not open[(i + s[1]) * 10 + j + s[2]]
				if wall and not from then
					from = k
				elseif not wall and from then
					local i0, j0 = if alongX then from else line, if alongX then line else from
					local i1, j1 = if alongX then k - 1 else line, if alongX then line else k - 1
					local box: any = { hall = true, id = hl.id * 10 + si, kind = hl.kind, doors = {} }
					box.x0, box.x1 = hl.x0 + i0 * SQ, hl.x0 + (i1 + 1) * SQ
					box.z0, box.z1 = hl.z0 + j0 * SQ, hl.z0 + (j1 + 1) * SQ
					box.cx, box.cz = (box.x0 + box.x1) / 2, (box.z0 + box.z1) / 2
					-- (A doorway of the hall's is in the middle square of its outer side.)
					if hl.doors[sd] and line == (if s[1] + s[2] > 0 then 2 else 0) and from <= 1 and k > 1 then
						box.doors[sd] = hl.doors[sd]
					end
					-- (Open past its end: the corner there stands out into the hall.)
					local function past(at: number): number
						local oi, oj = if alongX then at else line, if alongX then line else at
						local stands = at >= 0 and at < 3 and open[oi * 10 + oj]
						return if alongX then 0 elseif stands then -2 else 2
					end
					local half = (k - from) * SQ / 2
					-- (a runs along +x or -x, +z or -z, by the side: DepthsLook's wallFrame.)
					local flip = sd == "x0" or sd == "z1"
					box.a0 = -half - past(if flip then k else from - 1)
					box.a1 = half + past(if flip then from - 1 else k)
					table.insert(out, { box = box, sd = sd, si = si, long = k - from })
					from = nil
				end
			end
		end
	end
	return out
end

-- The hall's open squares in as few strips as they go: { x0, x1, z0, z1 }.
local function stripsOf(hl: any): { any }
	local SQ = Depths.SQ
	local left = {}
	for _, sq in hl.open do
		left[sq[1] * 10 + sq[2]] = true
	end
	local out = {}
	while next(left) ~= nil do
		local best, size: any = nil, 0
		for i = 0, 2 do
			for j = 0, 2 do
				for _, alongX in { true, false } do
					local n = 0
					while n < 3 and left[(if alongX then i + n else i) * 10 + (if alongX then j else j + n)] do
						n += 1
					end
					if n > size then
						best, size = { i, j, if alongX then i + n else i + 1, if alongX then j + 1 else j + n }, n
					end
				end
			end
		end
		for i = best[1], best[3] - 1 do
			for j = best[2], best[4] - 1 do
				left[i * 10 + j] = nil
			end
		end
		table.insert(out, { x0 = hl.x0 + best[1] * SQ, x1 = hl.x0 + best[3] * SQ, z0 = hl.z0 + best[2] * SQ, z1 = hl.z0 + best[4] * SQ })
	end
	return out
end

-- A winding hall or a dead end (shared/DepthsMaze): 12 studs wide, as tall as the rooms.
local function passage(out: { Piece }, fl: any, hl: any)
	local th = fl.theme
	for _, st in stripsOf(hl) do
		local w, d = st.x1 - st.x0, st.z1 - st.z0
		local cx, cz = (st.x0 + st.x1) / 2, (st.z0 + st.z1) / 2
		put(out, F0, "Floor", "Block", cx, -1, cz, w, 2, d, th.floor, th.floorM, { solid = true })
		put(out, F0, "Ceiling", "Block", cx, H + 1, cz, w, 2, d, th.ceil, th.wallM, { solid = true })
	end
	for q, wl in wallsOf(hl) do
		local first = #out + 1
		local box, sd = wl.box, wl.sd
		local f, _, toA = wallFrame(box, sd)
		local at = box.a0
		local door = box.doors[sd]
		local function seg(a0: number, a1: number, y0: number)
			if a1 - a0 > 0.05 then
				put(out, f, "Wall", "Block", (a0 + a1) / 2, (y0 + H + 0.6) / 2, -1, a1 - a0, H + 0.6 - y0, 2, th.wall, th.wallM, { solid = true })
			end
		end
		if door then
			local a = toA(door.at)
			seg(at, a - DOOR_W / 2, -2)
			seg(a - DOOR_W / 2, a + DOOR_W / 2, DOOR_H)
			at = a + DOOR_W / 2
			doorframe(out, th, f, a, true)
		end
		seg(at, box.a1, -2)
		cutFrom(out, first, `{hl.id}:{q}`)
	end
end

-- The doorways between neighbouring rooms and halls (a short passage through the 12 studs between walls).
local function halls(out: { Piece }, fl: any)
	local th = fl.theme
	local done: { [string]: boolean } = {}
	local all = table.clone(fl.rooms)
	table.move(fl.passages, 1, #fl.passages, #all + 1, all)
	for _, rm in all do
		for _, sd in { "x0", "x1", "z0", "z1" } do
			local d = rm.doors[sd]
			if not d then
				continue
			end
			local key = if rm.id < d.to then `{rm.id}:{d.to}` else `{d.to}:{rm.id}`
			if done[key] then
				continue
			end
			done[key] = true
			local x, z = Depths.doorAt(rm, sd)
			local s = Depths.STEP[sd]
			local mx, mz = x + s[1] * 6, z + s[2] * 6
			local f = along(mx, mz, s[1], s[2])
			-- (In f: l along the hall, a across it.)
			put(out, f, "HallFloor", "Block", 0, -1, 0, DOOR_W + 0.2, 2, 12.4, th.floor, th.floorM, { solid = true })
			put(out, f, "HallCeil", "Block", 0, DOOR_H + 0.45, 0, DOOR_W, 0.9, 8, th.ceil, th.wallM, { solid = true })
			for _, e in { -1, 1 } do
				local from = #out + 1
				put(out, f, "HallWall", "Block", e * (DOOR_W / 2 + 1), DOOR_H / 2, 0, 2, DOOR_H + 2, 8.2, th.wall, th.wallM, { solid = true })
				put(out, f, "HallPlinth", "Block", e * (DOOR_W / 2 - 0.22), 0.4, 0, 0.36, 0.8, 8, shade(th.trim, 0.9), th.wallM, { fine = true })
				cutFrom(out, from, `{key}:{e}`)
			end
			-- A rib arching over its middle and a lamp hung from it.
			put(out, f, "HallRib", "Block", 0, DOOR_H - 0.4, 0, DOOR_W, 0.8, 1, shade(th.trim, 1.05), th.wallM, {})
			for _, e in { -1, 1 } do
				put(out, f, "HallRibFoot", "Block", e * (DOOR_W / 2 - 0.4), DOOR_H / 2, 0, 0.8, DOOR_H, 1, shade(th.trim, 1.05), th.wallM, {})
				cutFrom(out, #out, `{key}:{e}`)
			end
			-- (Under the rib, by its post: in the middle it hung right in front of the camera as you
			-- walked through.)
			local lamp = #out + 1
			Cata.lantern(out, f, DOOR_W / 2 - 1.35, 0, DOOR_H - 0.75, DOOR_H - 2.35, th.torch, 14)
			cutFrom(out, lamp, `{key}:1`)
		end
	end
end

-- ---------------------------------------------------------------------------------------------
-- The dressing of each world: the walls, the ceiling, the corners.

local function torchAt(out: { Piece }, fl: any, f: Frame, a: number, y: number)
	local world = Worlds[fl.theme.key]
	if world then
		world.sconce(out, f, a, y)
		return
	end
	Cata.torch(out, f, a, y, nil, 18)
	-- (Each world's own fire colour on the flame's light.)
	local p = out[#out]
	if p.light then
		p.light.colour = fl.theme.torch
	end
end

-- How much of a world's own dressing a floor gets: all of it up to 7 rooms, thinning after.
local function fullness(fl: any): number
	return math.clamp((13.5 - #fl.rooms - #fl.passages * 0.33) / 6, 0.25, 1)
end

local BANDS: { [string]: boolean } = { Frieze = true, FriezeLine = true, FriezeWave = true, WallPlate = true, WallBand = true, Rivet = true }
local function dressWall(out: { Piece }, fl: any, rm: any, sd: string, si: number)
	local th = fl.theme
	local f, len, toA = wallFrame(rm, sd)
	local gaps = gapsOf(rm, sd, toA, true)
	-- (A winding hall is narrow: what's on its walls hangs clear of the floor, as over a pit.)
	local hall = rm.hall == true
	local pit = pitRoom(rm)
	local seed = fl.seed % 100000 + rm.id * 13 + si
	local function clear(a: number, half: number): boolean
		if math.abs(a) > len / 2 - half - 0.5 then
			return false
		end
		for _, g in gaps do
			if math.abs(a - g[1]) < g[2] + 1.4 + half then
				return false
			end
		end
		return true
	end
	-- The runs of wall between the gaps.
	local runs = {}
	do
		local sorted = table.clone(gaps)
		table.sort(sorted, function(a, b)
			return a[1] < b[1]
		end)
		local at = -len / 2
		for _, g in sorted do
			if g[1] - g[2] - 1.3 - at > 2 then
				table.insert(runs, { at, g[1] - g[2] - 1.3 })
			end
			at = g[1] + g[2] + 1.3
		end
		if len / 2 - at > 2 then
			table.insert(runs, { at, len / 2 })
		end
	end
	local key = th.key
	local world = Worlds[key]
	-- (Where the wall's torch goes, below.)
	local ta = if si % 2 == 0 then -len / 4 else len / 4
	if not clear(ta, 1) then
		ta = -ta
	end
	if key == "bone" then
		-- The ossuary's walls: banks of bone ends, a ledge of skulls, long bones along the top.
		for k, r in runs do
			local rl = r[2] - r[1]
			if rl < 3 then
				continue
			end
			local g = frame(0, 0, 0, f.yaw)
			local cy, sy = math.cos(f.yaw), math.sin(f.yaw)
			local am = (r[1] + r[2]) / 2
			g.x, g.y, g.z = f.x + am * cy, f.y + (if pit then -0.2 else 0), f.z - am * sy
			Cata.boneWall(out, g, rl, 9.4, seed * 7 + k, rl > 9 and (seed + k) % 2 == 0)
		end
	else
		if not pit and (hall or not world) then
			-- A plinth along the foot, in runs between the doors.
			for _, r in runs do
				if r[2] - r[1] < 0.5 then
					continue
				end
				put(out, f, "Plinth", "Block", (r[1] + r[2]) / 2, 0.45, 0.2, r[2] - r[1], 0.9, 0.4, shade(th.trim, 0.9), th.wallM, { fine = r[2] - r[1] < 8 })
			end
		end
		-- Pilasters with a capital and a base.
		local n = if hall then math.round(len / 12) else math.max(2, math.floor(len / 11))
		for k = 1, n - 1 do
			local pa = -len / 2 + k * len / n
			if not clear(pa, 1.3) then
				continue
			end
			local foot = if pit then PIT else 0
			if world then
				world.pilaster(out, th, f, pa, foot, H, hash(seed, k, 3))
				continue
			end
			put(out, f, "Pilaster", "Block", pa, (foot + H) / 2, 0.35, 1.8, H - foot, 0.7, th.trim, th.wallM, { solid = true })
			put(out, f, "PilasterCap", "Block", pa, H - 0.5, 0.55, 2.4, 0.6, 1.1, shade(th.trim, 1.12), th.wallM, { fine = true })
			put(out, f, "PilasterBase", "Block", pa, foot + 0.6, 0.55, 2.4, 1.2, 1.1, shade(th.trim, 0.9), th.wallM, { fine = true })
		end
		-- Between them: the world's own things on the wall.
		for k = 0, n - 1 do
			local ma = -len / 2 + (k + 0.5) * len / n
			if not clear(ma, 2.4) then
				continue
			end
			local r = hash(seed, k, 1)
			if hall and hash(seed, k, 15) > 0.2 + 0.45 * fullness(fl) then
				continue -- (Bare stone between: a hall is seen in passing, and there are many.)
			end
			if world then
				local from = #out + 1
				world.wall(out, th, f, ma, if hall then 0.38 + 0.62 * r else r, pit or hall, seed * 5 + k, hash(seed, k, 9) > fullness(fl), ta - ma)
				if hall then
					-- (The bands that run on from bay to bay round a room would stop short here.)
					for q = #out, from, -1 do
						if BANDS[out[q].n] then
							table.remove(out, q)
						end
					end
				end
			elseif key == "crypt" then
				if r < 0.5 then
					-- Burial niches: dark recesses, a skull and bones on each sill.
					for q = 0, 1 do
						local y = 5.2 + q * 3.4
						put(out, f, "Niche", "Block", ma, y + 1, 0.04, 2.8, 2, 0.06, "#0f0d0a", "SmoothPlastic", {})
						put(out, f, "NicheSill", "Block", ma, y - 0.1, 0.3, 3.2, 0.25, 0.6, shade(th.trim, 1.15), th.wallM, {})
						put(out, f, "NicheArch", "Block", ma, y + 2.15, 0.3, 3.2, 0.3, 0.6, shade(th.trim, 1.15), th.wallM, {})
						Cata.skull(out, f, ma + (r - 0.25), y + 0.45, 0.4, 0.75, BONE_OLD, (r - 0.3) * 0.6, q == 1)
						Cata.bone(out, f, ma - 0.6, y + 0.12, 0.35, 1.6, 0.1, BONE_OLD, true)
					end
				elseif r < 0.8 then
					-- A sealed tomb slot: a carved stone front, its name worn away.
					put(out, f, "TombFront", "Block", ma, 4.6, 0.2, 4.4, 2.2, 0.4, shade(th.wall, 1.25), "Limestone", {})
					put(out, f, "TombRim", "Block", ma, 4.6, 0.1, 4.9, 2.7, 0.2, shade(th.trim, 1.1), th.wallM, { fine = true })
					put(out, f, "TombCross", "Block", ma, 4.6, 0.42, 0.25, 1.4, 0.06, shade(th.wall, 0.8), "Limestone", { fine = true })
					put(out, f, "TombCross", "Block", ma, 4.85, 0.42, 0.9, 0.25, 0.06, shade(th.wall, 0.8), "Limestone", { fine = true })
					put(out, f, "Moss", "Block", ma + 1.2, 3.6, 0.42, 1.6, 0.6, 0.05, "#2c3f28", "Grass", { t = 0.15, fine = true })
				else
					put(out, f, "Moss", "Block", ma, 1.6 + r * 2, 0.05, 2 + r * 3, 1.2 + r, 0.08, "#2c3f28", "Grass", { t = 0.15, fine = true })
					put(out, f, "Drip", "Block", ma + 0.6, 7.5, 0.05, 0.25, 5, 0.04, "#1c2a26", "SmoothPlastic", { t = 0.4, fine = true })
				end
			elseif key == "dungeon" then
				if r < 0.3 then
					for _, e in { -0.8, 0.8 } do
						put(out, f, "Staple", "Block", ma + e, 6.6, 0.15, 0.4, 0.4, 0.3, IRON, "Metal", { fine = true })
						Cata.chain(out, f, ma + e, 0.3, 6.4, 4.6, true)
						put(out, f, "Cuff", "Cylinder", ma + e, 4.4, 0.35, 0.3, 0.6, 0.6, IRON, "Metal", { fine = true })
					end
				elseif r < 0.55 then
					put(out, f, "Slot", "Block", ma, 8.4, 0.03, 2.4, 1.4, 0.06, "#120e0b", "SmoothPlastic", {})
					put(out, f, "SlotSill", "Block", ma, 7.55, 0.25, 3, 0.3, 0.5, shade(th.trim, 1.1), th.wallM, {})
					put(out, f, "SlotLintel", "Block", ma, 9.25, 0.2, 3, 0.3, 0.4, shade(th.trim, 1.1), th.wallM, {})
					for _, e in { -1, 1 } do
						put(out, f, "SlotJamb", "Block", ma + e * 1.3, 8.4, 0.18, 0.4, 1.4, 0.36, th.trim, th.wallM, {})
					end
					for b = -1, 1 do
						put(out, f, "SlotBar", "Cylinder", ma + b * 0.55, 8.4, 0.12, 1.4, 0.16, 0.16, IRON, "Metal", { rz = HALF_PI })
					end
				elseif r < 0.75 then
					Cata.banner(out, f, ma, 11.5, 2.6, 5.2, if r < 0.65 then "#5a1a1a" else "#2a2f4a", seed + k)
				elseif not pit and not hall then
					Cata.weaponRack(out, f, ma, 0.5)
				end
			else
				-- The Inferno: skull sconces with a flame, chains hanging down the rock.
				if r < 0.45 then
					put(out, f, "SconceShelf", "Block", ma, 6.3, 0.4, 1.4, 0.3, 0.8, shade(th.trim, 1.2), th.wallM, {})
					Cata.skull(out, f, ma, 6.85, 0.45, 1, "#bfb294", 0, false)
					put(out, f, "SconceFlame", "Egg", ma, 7.95, 0.55, 0.5, 0.9, 0.5, "#ff7a2a", "Neon", { fx = "flame", fine = true })
				elseif r < 0.75 then
					for _, e in { -0.7, 0.7 } do
						put(out, f, "Staple", "Block", ma + e, H - 1.2, 0.15, 0.4, 0.4, 0.3, IRON, "Metal", { fine = true })
						Cata.chain(out, f, ma + e, 0.3, H - 1.4, 7 + e * 2, true)
					end
				end
			end
		end
	end
	-- One torch on each wall (the other end on the facing wall), over whatever is below it.
	-- (In a hall only on its longer walls: every doorway has a lantern.)
	if (fl.twist ~= "darkness" or rm.kind == "start") and (not hall or len > 13) then
		if clear(ta, 1) then
			torchAt(out, fl, f, ta, 10.6)
		end
	end
	-- Cobwebs in the upper corner (not in the Inferno's heat).
	if key ~= "inferno" and not world and hash(seed, si, 7) < 0.6 then
		put(out, f, "Cobweb", "Block", -len / 2 + 1.1, H - 1.1, 1.1, 3, 2.2, 0.04, "#d8d2c6", "SmoothPlastic", { ry = -math.pi / 4, t = 0.7, fine = true })
	end
end

-- Ceiling beams, fill lights, the floor's seams and the corners' clutter.
local function dressRoom(out: { Piece }, fl: any, rm: any)
	local th = fl.theme
	local key = th.key
	local world = Worlds[key]
	local w, d = rm.x1 - rm.x0, rm.z1 - rm.z0
	local seed = fl.seed % 100000 + rm.id * 31
	if world and rm.kind ~= "guardian" then
		world.ceiling(out, th, rm, seed, H, Y, fullness(fl))
	end
	local alongX = w < d
	local span = if alongX then w else d
	local run = if alongX then d else w
	local nb = math.floor(run / 9)
	for k = 1, nb - 1 do
		local t = (if alongX then rm.z0 else rm.x0) + k * run / nb
		local bc = if key == "dungeon" then "#3b2a1c" elseif world then world.beam else shade(th.trim, 1.05)
		local bm = if key == "dungeon" then "WoodPlanks" elseif world then world.beamM else th.wallM
		if alongX then
			put(out, F0, "Beam", "Block", rm.cx, H - 0.6, t, span, 1.2, 1.2, bc, bm, {})
		else
			put(out, F0, "Beam", "Block", t, H - 0.6, rm.cz, 1.2, 1.2, span, bc, bm, {})
		end
	end
	-- Soft fill lights about every 28 studs, low enough to reach the floor.
	if fl.twist ~= "darkness" or rm.kind == "start" then
		local nx, nz = math.max(1, math.round(w / 28)), math.max(1, math.round(d / 28))
		for i = 1, nx do
			for j = 1, nz do
				put(out, F0, "RoomFill", "Block", rm.x0 + (i - 0.5) * w / nx, 9, rm.z0 + (j - 0.5) * d / nz, 0.2, 0.2, 0.2, "#000000", "SmoothPlastic", { t = 1, light = { colour = th.fill, range = if world then world.fillRange or 24 else 24, brightness = if world then world.fill elseif key == "bone" then 0.6 else 0.8 } })
			end
		end
	end
	if pitRoom(rm) or rm.kind == "guardian" then
		return
	end
	-- Flagstone seams.
	for k = 1, math.floor(w / 4) - 1 do
		put(out, F0, "Seam", "Block", rm.x0 + k * w / math.floor(w / 4), 0.01, rm.cz, 0.12, 0.02, d, "#24211d", "SmoothPlastic", { fine = true })
	end
	for k = 1, math.floor(d / 4) - 1 do
		put(out, F0, "Seam", "Block", rm.cx, 0.01, rm.z0 + k * d / math.floor(d / 4), w, 0.02, 0.12, "#24211d", "SmoothPlastic", { fine = true })
	end
	-- The corners: rubble, bones, a skull; in the Dungeons barrels and crates; the Crypts a coffin
	-- or a puddle; the Inferno a brazier.
	local corners = { { rm.x0 + 2.6, rm.z0 + 2.6 }, { rm.x1 - 2.6, rm.z0 + 2.6 }, { rm.x0 + 2.6, rm.z1 - 2.6 }, { rm.x1 - 2.6, rm.z1 - 2.6 } }
	for c, cn in corners do
		local blocked = false
		for _, sd in { "x0", "x1", "z0", "z1" } do
			local dr = rm.doors[sd]
			local at = if dr then dr.at elseif rm.stairSide == sd then (if sd == "x0" or sd == "x1" then rm.cz else rm.cx) else nil
			if at then
				local ax = if sd == "x0" or sd == "x1" then cn[2] else cn[1]
				local wx, wz = Depths.doorAt(rm, sd)
				local near = if sd == "x0" or sd == "x1" then math.abs(cn[1] - wx) else math.abs(cn[2] - wz)
				if math.abs(ax - at) < DOOR_W / 2 + 4 and near < 6 then
					blocked = true
				end
			end
		end
		if blocked then
			continue
		end
		local r = hash(seed, c, 31)
		local cf = frame(cn[1], Y, cn[2], 0)
		if world then
			local tight = false
			for _, list in { fl.urns, fl.chests } do
				for _, u in list do
					tight = tight or (u.x - cn[1]) ^ 2 + (u.z - cn[2]) ^ 2 < 25
				end
			end
			world.corner(out, th, cn[1], Y, cn[2], if cn[1] < rm.cx then 0.707 else -0.707, if cn[2] < rm.cz then 0.707 else -0.707, r, seed * 7 + c, tight)
		elseif key == "dungeon" and r < 0.55 then
			Cata.barrel(out, cf, 0, 0, 2.6, seed + c)
			Cata.barrel(out, cf, 1.9 * (if cn[1] < rm.cx then 1 else -1), 0, 2.2, seed + c + 7)
			Cata.crate(out, cf, 0.2, 0, 2.2 * (if cn[2] < rm.cz then 1 else -1), 1.8, r * 2)
		elseif key == "inferno" and r < 0.5 then
			Cata.brazier(out, cf, 0, 0, "#ff7a2a", 22)
		elseif key == "crypt" and r < 0.4 then
			put(out, F0, "Puddle", "Cylinder", cn[1] + (if cn[1] < rm.cx then 2 else -2), 0.03, cn[2], 0.04, 4, 2.8, "#14181a", "SmoothPlastic", { rz = HALF_PI, ry = r * 3, t = 0.25, fine = true })
			Cata.rubble(out, cf, 0, 0, seed * 7 + c, 3, shade(th.wall, 1.1))
		else
			Cata.rubble(out, cf, 0, 0, seed * 7 + c, 4, shade(th.wall, 1.1))
			Cata.bone(out, cf, (r - 0.5) * 2, 0.15, 0.6, 2.2, r * 3, BONE_OLD, true)
			if r > 0.6 then
				Cata.skull(out, cf, -0.6, 0.45, -0.5, 0.8, BONE_OLD, r * 5, true)
			end
		end
	end
end

-- A hall's dressing: its walls as the rooms' are, beams over it, the floor's seams, something small
-- in the corners it turns round, and one soft light.
local function dressPassage(out: { Piece }, fl: any, hl: any)
	local th = fl.theme
	local key = th.key
	local world = Worlds[key]
	local SQ = Depths.SQ
	local seed = fl.seed % 100000 + hl.id * 31
	local first = #out + 1
	for q, wl in wallsOf(hl) do
		local from = #out + 1
		dressWall(out, fl, wl.box, wl.sd, wl.si)
		cutFrom(out, from, `{hl.id}:{q}`)
	end
	local strips = stripsOf(hl)
	if world and hash(seed, 1, 5) < fullness(fl) * 0.9 - 0.2 then
		world.ceiling(out, th, { x0 = strips[1].x0, x1 = strips[1].x1, z0 = strips[1].z0, z1 = strips[1].z1, kind = hl.kind }, seed, H, Y, 0.3)
	end
	local open = {}
	for _, sq in hl.open do
		open[sq[1] * 10 + sq[2]] = true
	end
	local bc = if key == "dungeon" then "#3b2a1c" elseif world then world.beam else shade(th.trim, 1.05)
	local bm = if key == "dungeon" then "WoodPlanks" elseif world then world.beamM else th.wallM
	for _, st in strips do
		local w, d = st.x1 - st.x0, st.z1 - st.z0
		local cx, cz = (st.x0 + st.x1) / 2, (st.z0 + st.z1) / 2
		local alongX = w > d
		local run = math.max(w, d)
		-- (One across the middle of each square.)
		for k = 0, math.round(run / SQ) - 1 do
			local t = (if alongX then st.x0 else st.z0) + (k + 0.5) * SQ
			if alongX then
				put(out, F0, "Beam", "Block", t, H - 0.6, cz, 1.2, 1.2, d, bc, bm, {})
			else
				put(out, F0, "Beam", "Block", cx, H - 0.6, t, w, 1.2, 1.2, bc, bm, {})
			end
		end
		for k = 1, math.round(w / 4) - 1 do
			put(out, F0, "Seam", "Block", st.x0 + k * 4, 0.01, cz, 0.12, 0.02, d, "#24211d", "SmoothPlastic", { fine = true })
		end
		for k = 1, math.round(d / 4) - 1 do
			put(out, F0, "Seam", "Block", cx, 0.01, st.z0 + k * 4, w, 0.02, 0.12, "#24211d", "SmoothPlastic", { fine = true })
		end
	end
	if fl.twist ~= "darkness" then
		-- (Over the hall's middle, or a ring's side: its first strip.)
		local sq = hl.open[math.ceil(#hl.open / 2)]
		local x, z = Depths.square(hl, sq[1], sq[2])
		put(out, F0, "RoomFill", "Block", x, 9, z, 0.2, 0.2, 0.2, "#000000", "SmoothPlastic", { t = 1, light = { colour = th.fill, range = if world then world.fillRange or 24 else 24, brightness = if world then world.fill elseif key == "bone" then 0.6 else 0.8 } })
	end
	-- The outside corners.
	local made = 0
	for q, sq in hl.open do
		for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
			local i, j = sq[1], sq[2]
			if open[(i + c[1]) * 10 + j] or open[i * 10 + j + c[2]] or made >= 2 then
				continue
			end
			local x, z = Depths.square(hl, i, j)
			x, z = x + c[1] * (SQ / 2 - 2.6), z + c[2] * (SQ / 2 - 2.6)
			local taken = false
			for _, u in fl.urns do
				taken = taken or (u.x - x) ^ 2 + (u.z - z) ^ 2 < 16
			end
			for _, u in fl.chests do
				taken = taken or (u.x - x) ^ 2 + (u.z - z) ^ 2 < 36
			end
			-- (Nor in a doorway: only its own square's sides matter, and they're walls.)
			local r = hash(seed, q * 4 + c[1] + 2 * c[2], 31)
			if taken or r > 0.25 + 0.5 * fullness(fl) then
				continue
			end
			made += 1
			if world then
				world.corner(out, th, x, Y, z, -0.707 * c[1], -0.707 * c[2], r / (0.25 + 0.5 * fullness(fl)), seed * 7 + q, true)
			else
				local cf = frame(x, Y, z, 0)
				Cata.rubble(out, cf, 0, 0, seed * 7 + q, 3, shade(th.wall, 1.1))
				Cata.bone(out, cf, (r - 0.5) * 2, 0.15, 0.6, 2.2, r * 3, BONE_OLD, true)
				if r > 0.5 then
					Cata.skull(out, cf, -0.6, 0.45, -0.5, 0.8, BONE_OLD, r * 5, true)
				end
			end
		end
	end
	-- (Lit by its doorways' lanterns, its torches and the one soft light: crystals and gems on the
	-- walls only glow, or a deep floor would hold more lamps than a phone should light.)
	local lamps = 0
	for q = first, #out do
		local p = out[q]
		if p.light and p.n ~= "RoomFill" then
			lamps += 1
			if lamps > (if #fl.rooms < 9 then 3 else 1) then
				p.light = nil
			end
		end
	end
end

-- ---------------------------------------------------------------------------------------------
-- Pits, landings, walkways.

-- keep(x, z, r): whether r studs round (x, z) is clear of a pit room's landings, and with `walks` of
-- its walkways and stones too (so nothing is built sunk inside them).
local function keepOf(fl: any, rm: any): (number, number, number, boolean?) -> boolean
	return function(x: number, z: number, r: number, walks: boolean?): boolean
		for _, sd in { "x0", "x1", "z0", "z1" } do
			if rm.doors[sd] then
				local dx, dz = Depths.doorAt(rm, sd)
				local s = Depths.STEP[sd]
				local l = -(x - dx) * s[1] - (z - dz) * s[2]
				local a = (x - dx) * s[2] + (z - dz) * s[1]
				if l < 9 + r and math.abs(a) < DOOR_W / 2 + 3 + r then
					return false
				end
			end
		end
		if walks then
			local lines = table.clone(rm.branches or {})
			if rm.sub ~= "crumble" and rm.walk then
				table.insert(lines, rm.walk)
			end
			for _, line in lines do
				for q = 1, #line - 1 do
					local a, b = line[q], line[q + 1]
					local dx, dz = b[1] - a[1], b[2] - a[2]
					local t = math.clamp(((x - a[1]) * dx + (z - a[2]) * dz) / math.max(0.01, dx * dx + dz * dz), 0, 1)
					if (a[1] + dx * t - x) ^ 2 + (a[2] + dz * t - z) ^ 2 < (1.6 + r) ^ 2 then
						return false
					end
				end
			end
			for _, h in fl.hops do
				if (h.x - x) ^ 2 + (h.z - z) ^ 2 < (h.w * 0.7 + r) ^ 2 then
					return false
				end
			end
		end
		return true
	end
end

local function pitBed(out: { Piece }, fl: any, rm: any, x0: number, x1: number, z0: number, z1: number)
	local keep = keepOf(fl, rm)
	local th = fl.theme
	local seed = fl.seed % 100000 + rm.id * 17
	local w, d = x1 - x0, z1 - z0
	local cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
	local area = w * d
	if Worlds[th.key] then
		Worlds[th.key].pit(out, th, x0, x1, z0, z1, seed, Y + PIT, keep)
	elseif th.pit == "bones" then
		-- Heaps of the dead: mounds of old bone, skulls and long bones on them.
		local n = math.clamp(math.floor(area / 160), 3, 9)
		for k = 1, n do
			local px, pz = x0 + 3 + hash(seed, k, 1) * (w - 6), z0 + 3 + hash(seed, k, 2) * (d - 6)
			local s = 2.4 + hash(seed, k, 3) * 1.6
			-- (A low dark mound of dust, all but buried under the bones on it.)
			put(out, F0, "BoneHeap", "Ball", px, PIT + 0.1, pz, s * 1.5, s * 0.45, s * 1.3, shade(BONE_OLD, 0.42), "Ground", { ry = hash(seed, k, 4) * 3 })
			for q = 1, 6 do
				local a = q * 1.05 + hash(seed, k * 10 + q, 5) * 0.7
				local r = s * (0.22 + 0.4 * hash(seed, k * 10 + q, 7))
				Cata.bone(out, F0, px - math.cos(a) * r, PIT + 0.1 + (s * 0.65 - r) * 0.32, pz - math.sin(a) * r, 1.6 + hash(seed, k * 10 + q, 8), a * 2.3, shade(BONE_OLD, 0.8 + 0.2 * hash(seed, k * 10 + q, 9)), q > 3)
				if q % 2 == 1 then
					Cata.skull(out, F0, px + math.cos(a) * r, PIT + 0.35 + (s * 0.65 - r) * 0.3, pz + math.sin(a) * r, 0.8, BONE_OLD, a, q > 1)
				end
			end
		end
		put(out, F0, "PitMurk", "Block", cx, PIT + 0.05, cz, w, 0.1, d, "#3a3022", "Ground", { t = 0.15, fine = true })
	elseif th.pit == "water" then
		put(out, F0, "Water", "Block", cx, -1.25, cz, w, 0.5, d, "#24443d", "SmoothPlastic", { t = 0.15 })
		-- Old tombs sunk in it, a corner of each above the water.
		for k = 1, math.clamp(math.floor(area / 400), 1, 3) do
			local px, pz = x0 + 4 + hash(seed, k, 1) * (w - 8), z0 + 4 + hash(seed, k, 2) * (d - 8)
			Cata.sunkTomb(out, frame(px, Y - 1.5, pz, 0), 0, 0, hash(seed, k, 3) * 3, 0.25)
		end
	elseif th.pit == "spikes" then
		-- A bed of iron stakes.
		local nx, nz = math.floor(w / 2.4), math.floor(d / 2.4)
		for i = 0, nx - 1 do
			for j = 0, nz - 1 do
				local px, pz = x0 + (i + 0.5) * w / nx, z0 + (j + 0.5) * d / nz
				local r = hash(seed, i * 50 + j, 6)
				if not keep(px, pz, 0.2) then
					continue
				end
				put(out, F0, "Stake", "Wedge", px, PIT + 1.2, pz, 0.45, 2.4, 0.5, if r < 0.3 then "#5a3a2a" else "#6c6a68", "CorrodedMetal", { ry = r * 6, fine = (i + j) % 2 == 1 })
			end
		end
	else
		-- Lava, glowing up the walls.
		put(out, F0, "Lava", "Block", cx, -2.45, cz, w, 0.5, d, "#ff5a1a", "CrackedLava", { light = { colour = "#ff6a2a", range = 18, brightness = 1.4, surface = true } })
		for k = 1, math.clamp(math.floor(area / 200), 2, 6) do
			local px, pz = x0 + 3 + hash(seed, k, 1) * (w - 6), z0 + 3 + hash(seed, k, 2) * (d - 6)
			local s = 1.4 + hash(seed, k, 3) * 2
			put(out, F0, "Crust", "Block", px, -2.15, pz, s * 1.4, 0.35, s, "#2a1a14", "Rock", { ry = hash(seed, k, 4) * 3, rz = 0.06 })
		end
	end
end

-- A landing in front of a doorway (a stone ledge down to the pit's floor).
local function landing(out: { Piece }, fl: any, rm: any, sd: string)
	local th = fl.theme
	local x, z = Depths.doorAt(rm, sd)
	local s = Depths.STEP[sd]
	local ix, iz = -s[1], -s[2]
	local depth = 9
	local f = along(x + ix * depth / 2, z + iz * depth / 2, ix, iz)
	put(out, f, "Landing", "Block", 0, PIT / 2 - 0.02, -0.05, DOOR_W + 6, -PIT, depth + 0.1, th.floor, th.floorM, { solid = true })
	put(out, f, "LandingLip", "Block", 0, -0.2, depth / 2 - 0.25, DOOR_W + 6.2, 0.5, 0.6, shade(th.trim, 1.1), th.wallM, {})
end

-- A walkway along a polyline: slabs (each run long enough to meet at the turns), a kerb along
-- each edge and piers under it to the pit's floor.
local function walkway(out: { Piece }, fl: any, line: { { number } }, plain: boolean?)
	local th = fl.theme
	local world = Worlds[th.key]
	for q = 1, #line - 1 do
		local a, b = line[q], line[q + 1]
		local dx, dz = b[1] - a[1], b[2] - a[2]
		local len = math.sqrt(dx * dx + dz * dz)
		if len < 0.01 then
			continue
		end
		dx, dz = dx / len, dz / len
		local f = along((a[1] + b[1]) / 2, (a[2] + b[2]) / 2, dx, dz)
		put(out, f, "Walk", "Block", 0, -0.6, 0, WALK_W, 1.2, len + WALK_W, if world then world.deck else th.floor, if world then world.deckM else th.floorM, { solid = true })
		if world then
			world.walk(out, th, f, len, WALK_W, PIT, len + WALK_W, q > 1)
			continue
		end
		put(out, f, "WalkUnder", "Block", 0, -1.5, 0, WALK_W - 1, 0.6, len + WALK_W - 1, shade(th.floor, 0.75), th.floorM, {})
		for _, e in { -1, 1 } do
			put(out, f, "Kerb", "Block", e * (WALK_W / 2 - 0.2), 0.08, 0, 0.4, 0.16, len + WALK_W - 0.4, shade(th.trim, 1.1), th.wallM, { fine = true })
		end
		-- Piers, each a column with a capital under the slab.
		local np = math.max(1, math.floor(len / 9))
		for k = 0, np do
			local l = -len / 2 + k * len / np
			put(out, f, "Pier", "Block", 0, (PIT - 1.8) / 2, l, 2.2, -PIT - 1.8, 2.2, shade(th.wall, 0.85), th.wallM, {})
			put(out, f, "PierCap", "Block", 0, -2.05, l, 3, 0.5, 3, shade(th.trim, 1.0), th.wallM, {})
		end
		if not plain then
			-- Worn grooves where feet have gone before.
			put(out, f, "WalkWear", "Block", 0, 0.01, 0, 1.6, 0.02, len, shade(th.floor, 0.85), "SmoothPlastic", { t = 0.4, fine = true })
		end
	end
end

-- ---------------------------------------------------------------------------------------------
-- The traps.

local function spikePlate(out: { Piece }, sp: any)
	local f = along(sp.x, sp.z, sp.dx, sp.dz)
	put(out, f, "SpikePlate", "Block", 0, 0.03, 0, sp.w - 0.4, 0.08, sp.len - 0.2, "#2c2a28", "Metal", {})
	put(out, f, "SpikeRim", "Block", 0, 0.04, sp.len / 2 - 0.1, sp.w - 0.2, 0.1, 0.2, "#4a4440", "Metal", { fine = true })
	put(out, f, "SpikeRim", "Block", 0, 0.04, -sp.len / 2 + 0.1, sp.w - 0.2, 0.1, 0.2, "#4a4440", "Metal", { fine = true })
	local from = #out + 1
	for i = 0, 3 do
		for j = 0, 1 do
			local a, l = -2.1 + i * 1.4, -0.9 + j * 1.8
			put(out, f, "Holes", "Block", a, 0.075, l, 0.5, 0.02, 0.5, "#0c0a08", "SmoothPlastic", { fine = true })
			-- A spike: a square iron shaft sharpened to a point (two wedges back to back).
			put(out, f, "Spike", "Wedge", a, -1.1, l + 0.13, 0.42, 2.2, 0.26, "#8a8a8e", "Metal", { tag = `dspike:{sp.id}` })
			put(out, f, "Spike", "Wedge", a, -1.1, l - 0.13, 0.42, 2.2, 0.26, "#7a7a7e", "Metal", { ry = math.pi, tag = `dspike:{sp.id}`, fine = true })
		end
	end
	local _ = from
	-- (Old blood on the plate.)
	put(out, f, "Stain", "Cylinder", 0.6, 0.075, 0.3, 0.02, 1.6, 1.1, "#3a1410", "SmoothPlastic", { rz = HALF_PI, t = 0.4, fine = true })
end

local function blade(out: { Piece }, b: any)
	-- In a frame at the pivot whose +l is the way it swings.
	local f = frame(b.x, b.y, b.z, if b.axis == "x" then HALF_PI else 0)
	local tag = `dblade:{b.id}`
	-- The mount: a rod from the ceiling to an iron bracket, an axle, the arm's ring on it.
	put(out, f, "BladeRod", "Block", 0, (H - (b.y - Y) + 0.8) / 2 + 0.2, 0, 0.5, H - (b.y - Y) - 0.4, 0.5, IRON, "Metal", {})
	put(out, f, "Pivot", "Block", 0, 0.45, 0, 1.6, 0.3, 1.6, IRON, "Metal", {})
	for _, e in { -1, 1 } do
		put(out, f, "PivotCheek", "Block", e * 0.45, -0.05, 0, 0.16, 0.9, 1.1, IRON, "Metal", {})
	end
	put(out, f, "Axle", "Cylinder", 0, 0, 0, 1.3, 0.24, 0.24, "#6a645c", "Metal", {})
	local from = #out + 1
	put(out, f, "ArmRing", "Cylinder", 0, 0, 0, 0.5, 0.7, 0.7, IRON, "Metal", {})
	put(out, f, "BladeArm", "Block", 0, -3.4, 0, 0.28, 6.4, 0.36, IRON, "Metal", {})
	for _, by in { -1.4, -4.6 } do
		put(out, f, "ArmBand", "Block", 0, by, 0, 0.38, 0.22, 0.46, "#4a4440", "Metal", { fine = true })
	end
	put(out, f, "Socket", "Block", 0, -6.75, 0, 0.4, 0.9, 0.9, "#3a3632", "Metal", {})
	-- The crescent, upright slices from a straight back down to the honed edge.
	local R0, SEG = b.len, 14
	for i = 0, SEG - 1 do
		local th = -0.36 + (i + 0.5) / SEG * 0.72
		local dth = 0.72 / SEG
		local top = -7.1
		local chord = 2 * R0 * math.sin(dth / 2) + 0.03
		local yb, lb = -(R0 + 0.08) * math.cos(th), (R0 + 0.08) * math.sin(th)
		put(out, f, "Blade", "Block", 0, (top + yb) / 2, lb, 0.12, top - yb, chord, "#8e9096", "Metal", {})
		local y2, l2 = -(R0 + 0.1) * math.cos(th), (R0 + 0.1) * math.sin(th)
		put(out, f, "BladeEdge", "Block", 0, y2, l2, 0.15, 0.24, chord, "#e2e4ea", "Metal", { rx = -th })
	end
	put(out, f, "Tang", "Block", 0, -7.4, 0, 0.2, 0.9, 1.6, "#3e3a36", "Metal", {})
	put(out, f, "BladeBack", "Block", 0, -7.15, 0, 0.2, 0.16, 2 * R0 * math.sin(0.36) + 0.1, "#3e3a36", "Metal", {})
	tagFrom(out, from, tag)
end

local function jet(out: { Piece }, fl: any, j: any)
	local f = along(j.x, j.z, j.dx, j.dz)
	-- The grate: an iron frame over a fire pit glowing between its bars, across the walkway.
	put(out, f, "GrateGlow", "Block", 0, 0.02, 0, WALK_W - 0.6, 0.06, 2.6, "#c2410f", "Neon", { t = 0.25 })
	for _, e in { -1, 1 } do
		put(out, f, "Grate", "Block", 0, 0.08, e * 1.4, WALK_W - 0.84, 0.14, 0.3, "#1f1d1b", "Metal", {})
		put(out, f, "Grate", "Block", e * (WALK_W / 2 - 0.57), 0.08, 0, 0.3, 0.14, 3, "#1f1d1b", "Metal", {})
	end
	for k = -3, 3 do
		put(out, f, "GrateBar", "Block", k * 0.75, 0.12, 0, 0.22, 0.12, 2.6, "#3a3632", "Metal", { fine = true })
	end
	-- The fire: real flame roaring up out of the grate (particles through its box), its light.
	put(out, f, "Fire", "Block", 0, 4, 0, WALK_W - 0.6, 8, 2.6, "#ff7a1f", "SmoothPlastic", { t = 1, tag = `djet:{j.id}`, fx = "jet", light = { colour = "#ff7a2a", range = 16, brightness = 1 } })
	put(out, f, "Soot", "Block", 0, H - 0.05, 0, WALK_W + 2, 0.1, 4, "#2b2620", "SmoothPlastic", { fine = true })
end

local function rock(out: { Piece }, fl: any, d: any)
	local seed = hash(math.floor(d.x * 3), math.floor(d.z * 3), 5)
	-- The hole in the ceiling it falls from, cracks round it.
	put(out, F0, "CeilHole", "Cylinder", d.x, H - 0.02, d.z, 0.06, 3.4, 3.4, "#0a0806", "SmoothPlastic", { rz = HALF_PI })
	for q = 0, 3 do
		local a = q * HALF_PI + seed
		put(out, F0, "CeilCrack", "Block", d.x + math.cos(a) * 2.4, H - 0.03, d.z + math.sin(a) * 2.4, 1.8, 0.04, 0.14, "#14110d", "SmoothPlastic", { ry = -a, fine = true })
	end
	-- Its shadow growing on the floor before it lands (client/Depths), and the rock.
	put(out, F0, "RockShadow", "Cylinder", d.x, 0.06, d.z, 0.04, Depths.DROP_R * 2, Depths.DROP_R * 2, "#000000", "SmoothPlastic", { rz = HALF_PI, t = 1, tag = `dshadow:{d.id}` })
	local from = #out + 1
	put(out, F0, "Rock", "Block", d.x, 1.3, d.z, 3.2, 2.4, 2.8, shade(fl.theme.wall, 0.9), "Rock", { ry = seed * 6, rx = 0.2 })
	put(out, F0, "Rock", "Block", d.x + 0.3, 1.5, d.z - 0.2, 2.6, 2.4, 3, shade(fl.theme.wall, 0.8), "Rock", { ry = seed * 6 + 0.8, rz = 0.3 })
	put(out, F0, "Rock", "Block", d.x - 0.2, 2.2, d.z + 0.2, 2, 1.6, 2, shade(fl.theme.wall, 1.0), "Rock", { ry = seed * 6 + 1.6, rx = -0.4, fine = true })
	for i = from, #out do
		out[i].t = 1
	end
	tagFrom(out, from, `drock:{d.id}`)
	-- Bits of the last rocks beside the way.
	Cata.rubble(out, frame(d.x, Y, d.z, 0), 0, 0, math.floor(seed * 1000), 2, shade(fl.theme.wall, 1.1))
end

-- A stone across a pit on its column (a crumbling one cracked, and tagged to fall).
local function hop(out: { Piece }, fl: any, h: any)
	local th = fl.theme
	local f = frame(h.x, Y, h.z, hash(math.floor(h.x), math.floor(h.z), 3) * 0.3 - 0.15)
	local from = #out + 1
	put(out, f, "Stone", "Block", 0, -0.51, 0, h.w, 1, h.w, if h.crumble then shade(th.floor, 1.45) else shade(th.floor, 1.25), th.floorM, { solid = true })
	-- (A worn pale edge round its top and a faint light on it: every stone reads against the dark.)
	for q = 0, 3 do
		local a = q * HALF_PI
		put(out, f, "StoneEdge", "Block", math.cos(a) * (h.w / 2 - 0.1), 0.01, math.sin(a) * (h.w / 2 - 0.1), 0.2, 0.04, h.w, shade(th.floor, 1.9), th.floorM, { ry = -a, light = if q == 0 then { colour = "#ffd9a0", range = 8, brightness = 0.45 } else nil })
	end
	put(out, f, "StoneUnder", "Block", 0, (PIT - 1) / 2, 0, h.w - 0.8, -PIT - 1, h.w - 0.8, shade(th.wall, 0.85), th.wallM, {})
	if h.crumble then
		for q = 0, 2 do
			local a = q * 2.1 + 0.4
			put(out, f, "Crack", "Block", math.cos(a) * 0.6, 0.01, math.sin(a) * 0.6, 1.4, 0.03, 0.1, "#1a1612", "SmoothPlastic", { ry = -a })
		end
		tagFrom(out, from, `crumble:{h.id}`)
	elseif Worlds[th.key] then
		Worlds[th.key].stone(out, th, f, h.w, PIT, math.floor(h.x * 7 + h.z))
	else
		put(out, f, "Moss", "Block", 0.6, 0.01, -0.5, 1.4, 0.03, 1, "#2c3f28", "Grass", { t = 0.2, fine = true })
	end
end

local function flood(out: { Piece }, fl: any, fd: any)
	local w, d = fd.x1 - fd.x0, fd.z1 - fd.z0
	-- The water (client/Depths raises it), black and still until you step in.
	put(out, F0, "FloodWater", "Block", (fd.x0 + fd.x1) / 2, (fd.y0 - Y) - 3, (fd.z0 + fd.z1) / 2, w, 6, d, "#1e3d38", "SmoothPlastic", { t = 0.2, tag = `dflood:{fd.id}` })
	-- Spouts in the walls where it pours in: skull mouths with water streaming out.
	local rm = { x0 = fd.x0, x1 = fd.x1, z0 = fd.z0, z1 = fd.z1, cx = (fd.x0 + fd.x1) / 2, cz = (fd.z0 + fd.z1) / 2 }
	for _, sd in { "x0", "x1", "z0", "z1" } do
		if sd == fd.landIn then
			continue
		end
		local f, len = wallFrame(rm, sd)
		for _, a in { -len / 4, len / 4 } do
			Cata.skull(out, f, a, 7.6, 0.45, 1.5, BONE_OLD, 0, false)
			put(out, f, "Spout", "Block", a, 7.2, 1, 0.9, 0.2, 0.4, "#5a8a84", "SmoothPlastic", { t = 1, fx = "fall", drop = 7, tag = `dspout:{fd.id}` })
		end
	end
end

local function guard(out: { Piece }, fl: any, g: any)
	-- Built at the first corner of his round, facing +l (client/Depths walks him round it, turned
	-- the way he goes): a skeleton guard in a helm, a spear, a lantern held out before him that
	-- throws his light ahead.
	local x, z = g.path[1][1], g.path[1][2]
	local f = frame(x, Y, z, 0)
	local from = #out + 1
	local ghost = g.ghost
	Cata.skeleton(out, f, 0, 0, false, nil, false)
	put(out, f, "GuardHelm", "Ball", 0, 5.05, -0.05, 1.25, 0.8, 1.35, if ghost then "#9fd8e0" else "#4a4640", if ghost then "Neon" else "Metal", {})
	put(out, f, "GuardLanternArm", "Block", 0.7, 3.4, 0.9, 0.12, 0.12, 1.2, IRON, "Metal", {})
	put(out, f, "GuardLantern", "Block", 0.7, 3.1, 1.5, 0.6, 0.8, 0.6, if ghost then "#9fe6ff" else "#ffc46b", "Neon", { t = 0.15, light = { colour = if ghost then "#9fe6ff" else "#ffb357", range = g.see + 2, brightness = 1.2 } })
	put(out, f, "GuardLanternCap", "Wedge", 0.7, 3.6, 1.5, 0.7, 0.25, 0.7, IRON, "Metal", {})
	put(out, f, "GuardSpear", "Cylinder", -0.75, 3.2, 0.2, 6.2, 0.16, 0.16, "#4a3220", "Wood", { rz = HALF_PI })
	put(out, f, "GuardSpearTip", "Egg", -0.75, 6.55, 0.2, 0.2, 0.8, 0.3, "#8a8a8e", "Metal", {})
	-- Rusted armour: pauldrons, a belt and buckle, a torn tabard, the helm's crest and nose guard,
	-- the lantern's cage, the spear's binding.
	local metal = if ghost then "#9fd8e0" else "#4a4640"
	for _, e in { -1, 1 } do
		put(out, f, "GuardPauldron", "Ball", e * 0.72, 4.3, 0, 0.7, 0.45, 0.8, metal, "Metal", {})
	end
	put(out, f, "GuardBelt", "Block", 0, 2.75, 0, 1.0, 0.22, 0.6, "#3a2a1c", "Fabric", {})
	put(out, f, "GuardBuckle", "Block", 0, 2.75, 0.31, 0.24, 0.2, 0.05, "#8a7a4a", "Metal", { fine = true })
	put(out, f, "GuardTabard", "Block", 0, 2.0, 0.34, 0.62, 1.3, 0.06, if ghost then "#7fb8c0" else "#5a1e1a", "Fabric", { rx = 0.06 })
	put(out, f, "GuardCrest", "Block", 0, 5.55, -0.05, 0.12, 0.35, 1.1, if ghost then "#bfe8ee" else "#7a2420", "Fabric", { fine = true })
	put(out, f, "GuardNoseGuard", "Block", 0, 4.85, 0.66, 0.12, 0.45, 0.06, metal, "Metal", { fine = true })
	put(out, f, "GuardLanternBase", "Block", 0.7, 2.67, 1.5, 0.7, 0.08, 0.7, IRON, "Metal", {})
	for k = 0, 3 do
		local a = k * HALF_PI + math.pi / 4
		put(out, f, "GuardLanternBar", "Block", 0.7 + math.cos(a) * 0.33, 3.1, 1.5 + math.sin(a) * 0.33, 0.06, 0.8, 0.06, IRON, "Metal", { fine = true })
	end
	put(out, f, "GuardSpearBind", "Cylinder", -0.75, 5.9, 0.2, 0.4, 0.22, 0.22, "#6a5a3a", "Fabric", { rz = HALF_PI, fine = true })
	if ghost then
		for i = from, #out do
			local p = out[i]
			if p.n ~= "GuardLantern" then
				p.t = math.max(p.t or 0, 0.55)
			end
			if p.n == "Skeleton" then
				p.c = "#bfe8ee"
			end
		end
	end
	tagFrom(out, from, `dguard:{g.id}`)
end

local function pillars(out: { Piece }, fl: any, rm: any)
	local th = fl.theme
	for _, pl in rm.pillars or {} do
		local f = frame(pl[1], Y, pl[2], 0)
		put(out, f, "Pillar", "Block", 0, H / 2 - 0.05, 0, 3.6, H - 0.1, 3.6, th.trim, th.wallM, { solid = true })
		put(out, f, "PillarBase", "Block", 0, 0.6, 0, 4.6, 1.2, 4.6, shade(th.trim, 0.9), th.wallM, {})
		put(out, f, "Capital", "Block", 0, H - 0.7, 0, 4.6, 1.4, 4.6, shade(th.trim, 1.1), th.wallM, {})
		for q = 0, 3 do
			local a = q * HALF_PI
			put(out, f, "Flute", "Block", math.cos(a) * 1.81, H / 2, math.sin(a) * 1.81, 0.06, H - 3, 0.5, shade(th.trim, 0.8), th.wallM, { ry = -a, fine = true })
		end
	end
end

-- ---------------------------------------------------------------------------------------------
-- The puzzles.

local function tablet(out: { Piece }, fl: any, pz: any, text: string)
	local tb = pz.tablet
	local f = frame(tb.x, Y, tb.z, tb.yaw)
	if tb.wall then
		-- Carved in the wall (+l out of it), framed, at eye height.
		put(out, f, "TabletFrame", "Block", 0, 4.4, 0.15, 4.2, 3.2, 0.3, shade(fl.theme.trim, 1.1), fl.theme.wallM, {})
		put(out, f, "Clue", "Block", 0, 4.4, 0.32, 3.6, 2.6, 0.06, "#d9cfb6", "Limestone", { text = text, textFace = "Back", tc = "#1e1a15", font = "serif" })
		return
	end
	-- (A standing stone, its words on its +l face, toward the way in.)
	put(out, f, "TabletBase", "Block", 0, 0.4, 0, 3.2, 0.8, 1.6, shade(fl.theme.trim, 0.9), fl.theme.wallM, { solid = true })
	put(out, f, "Tablet", "Block", 0, 2.7, -0.1, 3, 3.8, 0.6, "#a69c86", "Limestone", { solid = true })
	put(out, f, "TabletCap", "Block", 0, 4.75, -0.1, 3.4, 0.35, 0.9, shade(fl.theme.trim, 1.1), fl.theme.wallM, {})
	put(out, f, "Clue", "Block", 0, 3.35, 0.22, 2.7, 2.1, 0.06, "#d9cfb6", "Limestone", { text = text, textFace = "Back", tc = "#1e1a15", font = "serif" })
end

local function gemColour(q: number): string
	return Depths.GEMS[(q - 1) % #Depths.GEMS + 1][2]
end

local function gate(out: { Piece }, fl: any, gt: any)
	local s = Depths.STEP[gt.side]
	-- In the doorway, in the middle of the wall's thickness.
	local f = along(gt.x + s[1] * 1, gt.z + s[2] * 1, s[1], s[2])
	local from = #out + 1
	put(out, f, "Portcullis", "Block", 0, DOOR_H / 2, 0, DOOR_W, DOOR_H, 0.6, "#2a2826", "Metal", { solid = true, t = 1 })
	for b = 0, 6 do
		local a = -DOOR_W / 2 + 0.5 + b * (DOOR_W - 1) / 6
		put(out, f, "PortBar", "Block", a, DOOR_H / 2 + 0.2, 0, 0.3, DOOR_H - 0.4, 0.3, "#2a2826", "Metal", {})
		put(out, f, "PortTip", "Wedge", a, 0.2, 0, 0.3, 0.4, 0.3, "#3a3632", "Metal", { rx = math.pi, fine = true })
	end
	for b = 0, 3 do
		put(out, f, "PortCross", "Block", 0, 1.5 + b * 2.6, 0, DOOR_W, 0.3, 0.3, "#2a2826", "Metal", {})
	end
	tagFrom(out, from, `dgate:{gt.id}`)
end

local function levers(out: { Piece }, fl: any, pz: any)
	for _, lv in pz.levers do
		local f = frame(lv.x, Y, lv.z, lv.yaw)
		local col = gemColour(lv.gem)
		-- (+l out of the wall.) An iron box on the wall, a gem set in its plate, the lever arm.
		put(out, f, "LeverBase", "Block", 0, 1.6, -0.6, 1.6, 3.2, 1.2, "#3a3632", "Metal", { solid = true })
		put(out, f, "LeverPlate", "Block", 0, 2.6, 0.02, 1.2, 1.6, 0.1, "#6b5a2c", "Metal", {})
		put(out, f, "LeverGem", "Ball", 0, 1.5, 0.05, 0.6, 0.6, 0.3, col, "Neon", { t = 0.1, light = { colour = col, range = 10, brightness = 0.8 } })
		put(out, f, "LeverGemRim", "Cylinder", 0, 1.5, 0.02, 0.1, 0.8, 0.8, GOLD, "Metal", { ry = HALF_PI, fine = true })
		put(out, f, "LeverSlot", "Block", 0, 3.4, 0.08, 0.3, 1.6, 0.04, "#0c0a08", "SmoothPlastic", {})
		local from = #out + 1
		put(out, f, "LeverArm", "Block", 0, 3.6, 0.3, 0.3, 2.6, 0.3, "#24211e", "Metal", { rx = 0.6 })
		put(out, f, "LeverGrip", "Ball", 0, 4.7, 1.0, 0.7, 0.7, 0.7, col, "SmoothPlastic", {})
		tagFrom(out, from, `dlever:{pz.id}:{lv.id}`)
	end
	local names = {}
	for _, q in pz.order do
		table.insert(names, string.upper(Depths.GEMS[(q - 1) % #Depths.GEMS + 1][1]))
	end
	tablet(out, fl, pz, `PULL THE LEVERS IN THIS ORDER: {table.concat(names, ", ")}`)
	-- And the gems themselves set in the tablet, in that order, over the words.
	local tb = pz.tablet
	local f = frame(tb.x, Y, tb.z, tb.yaw)
	local n = #pz.order
	for k, q in pz.order do
		put(out, f, "ClueGem", "Ball", -((n - 1) * 0.55) / 2 + (k - 1) * 0.55, 4.25, 0.25, 0.42, 0.42, 0.2, gemColour(q), "Neon", { t = 0.1 })
	end
end

local function tiles(out: { Piece }, fl: any, pz: any)
	local th = fl.theme
	local span = pz.grid * 4.8
	local rmx, rmz = 0, 0
	for _, t in pz.tiles do
		rmx += t.x
		rmz += t.z
	end
	rmx, rmz = rmx / #pz.tiles, rmz / #pz.tiles
	put(out, F0, "TileBed", "Block", rmx, 0.03, rmz, span + 1, 0.06, span + 1, shade(th.floor, 0.6), th.floorM, {})
	for k, t in pz.tiles do
		local f = frame(t.x, Y, t.z, 0)
		local from = #out + 1
		put(out, f, "Tile", "Block", 0, 0.1, 0, pz.tile, 0.2, pz.tile, shade(th.floor, 1.2), "Limestone", {})
		put(out, f, "TileRune", "Block", 0, 0.21, 0, pz.tile * 0.5, 0.02, pz.tile * 0.5, "#3a3428", "SmoothPlastic", { ry = math.pi / 4 })
		tagFrom(out, from, `dtile:{pz.id}:{k}`)
	end
	local f = frame(pz.plate.x, Y, pz.plate.z, 0)
	local from = #out + 1
	put(out, f, "Plate", "Cylinder", 0, 0.1, 0, 0.2, 3.2, 3.2, "#6b5a2c", "Metal", { rz = HALF_PI })
	put(out, f, "PlateEye", "Cylinder", 0, 0.21, 0, 0.02, 1.4, 1.4, "#9fe6ff", "Neon", { rz = HALF_PI, t = 0.2 })
	tagFrom(out, from, `dplate:{pz.id}`)
	tablet(out, fl, pz, "STAND ON THE PLATE AND WATCH. THEN STEP ON THE TILES IN THE SAME ORDER.")
end

local function braziers(out: { Piece }, fl: any, pz: any)
	for q, bz in pz.braziers do
		local f = frame(bz.x, Y, bz.z, 0)
		put(out, f, "BrazierStep", "Cylinder", 0, 0.25, 0, 0.5, 3.4, 3.4, shade(fl.theme.trim, 1.0), fl.theme.wallM, { rz = HALF_PI, solid = true })
		local from = #out + 1
		Cata.brazier(out, f, 0, 0, "#ff8a2a", 18)
		-- (Brazier() stands on the floor; up on its step.)
		for i = from, #out do
			out[i].y += 0.5
		end
		tagFrom(out, from, `dbraz:{pz.id}:{q}`)
	end
	-- The tablet: which to light, as flames over the words (lit) or dark bowls (not).
	tablet(out, fl, pz, if pz.linked then "LIGHT THE BRAZIERS AS SHOWN. EACH ONE FLIPS ITS NEIGHBOURS TOO." else "LIGHT THE BRAZIERS AS SHOWN ABOVE.")
	local tb = pz.tablet
	local f = frame(tb.x, Y, tb.z, tb.yaw)
	for q = 1, #pz.target do
		local a = -0.9 + (q - 1) * 0.6
		put(out, f, "ClueBowl", "Cylinder", a, 4.1, 0.25, 0.18, 0.4, 0.4, "#2a2622", "Metal", { rz = HALF_PI })
		if pz.target[q] then
			put(out, f, "ClueFlame", "Egg", a, 4.35, 0.27, 0.24, 0.38, 0.12, "#ff8a2a", "Neon", { t = 0.05 })
		end
	end
end

-- A statue: a hooded stone warden on a plinth, sword held out pointing the way it faces (-l of
-- its frame at rest, which client/Depths turns).
local function statue(out: { Piece }, fl: any, pz: any, q: number, st: any)
	local th = fl.theme
	local stone = "#9a9384"
	local face = pz.start[q]
	local plinth = frame(st.x, Y, st.z, 0)
	put(out, plinth, "StatuePlinth", "Block", 0, 0.7, 0, 2.8, 1.4, 2.8, shade(th.trim, 1.05), th.wallM, { solid = true })
	put(out, plinth, "PlinthCap", "Block", 0, 1.5, 0, 3.1, 0.2, 3.1, shade(th.trim, 1.2), th.wallM, { fine = true })
	put(out, plinth, "Arrows", "Cylinder", 0, 1.61, 0, 0.02, 2.6, 2.6, "#3a3428", "SmoothPlastic", { rz = HALF_PI, t = 0.5 })
	local f = frame(st.x, Y + 1.6, st.z, -face * HALF_PI)
	local from = #out + 1
	put(out, f, "Robe", "Block", 0, 1.6, 0, 1.6, 3.2, 1.2, stone, "Limestone", { solid = true })
	put(out, f, "RobeHem", "Wedge", 0, 0.4, 0.75, 1.7, 0.8, 0.4, shade(stone, 0.92), "Limestone", { fine = true })
	put(out, f, "Shoulders", "Block", 0, 3.3, 0, 2.2, 0.6, 1.2, stone, "Limestone", {})
	put(out, f, "Hood", "Ball", 0, 4.1, 0.1, 1.3, 1.5, 1.3, shade(stone, 0.95), "Limestone", {})
	put(out, f, "HoodDark", "Ball", 0, 4.0, -0.42, 0.85, 1, 0.4, "#141210", "SmoothPlastic", {})
	put(out, f, "StatueEye", "Ball", -0.18, 4.1, -0.62, 0.14, 0.1, 0.06, "#9fe6ff", "Neon", {})
	put(out, f, "StatueEye", "Ball", 0.18, 4.1, -0.62, 0.14, 0.1, 0.06, "#9fe6ff", "Neon", {})
	-- Both arms out in front, the sword's point the way it looks.
	for _, e in { -1, 1 } do
		put(out, f, "Arm", "Block", e * 0.45, 3.0, -0.75, 0.45, 0.45, 1.5, stone, "Limestone", {})
	end
	put(out, f, "Hilt", "Block", 0, 3.0, -1.55, 0.3, 0.3, 0.7, "#5a4a30", "Metal", {})
	put(out, f, "Crossguard", "Block", 0, 3.0, -1.95, 1.2, 0.18, 0.18, "#8a7a4a", "Metal", {})
	put(out, f, "Sword", "Block", 0, 3.0, -3.3, 0.1, 0.32, 2.6, "#a8aab0", "Metal", {})
	put(out, f, "SwordTip", "Wedge", 0, 3.0, -4.85, 0.1, 0.32, 0.5, "#a8aab0", "Metal", { ry = math.pi })
	tagFrom(out, from, `dstatue:{pz.id}:{q}`)
end

local function statues(out: { Piece }, fl: any, pz: any, rm: any)
	for q, st in pz.statues do
		statue(out, fl, pz, q, st)
	end
	-- The marked door: a carved eye over the way out, glowing the statues' colour.
	local f, _, toA = wallFrame(rm, rm.outSide)
	local a = toA(rm.doors[rm.outSide].at)
	put(out, f, "MarkStone", "Cylinder", a, DOOR_H + 2.6, 0.2, 0.4, 2.6, 2.6, "#a69c86", "Limestone", { ry = HALF_PI })
	put(out, f, "MarkEye", "Ball", a, DOOR_H + 2.6, 0.42, 1.6, 0.9, 0.12, "#9fe6ff", "Neon", { t = 0.1 })
	put(out, f, "MarkPupil", "Ball", a, DOOR_H + 2.6, 0.5, 0.5, 0.5, 0.08, "#10202a", "SmoothPlastic", {})
	tablet(out, fl, pz, if pz.linked then "TURN EVERY STATUE TO LOOK AT THE MARKED DOOR. EACH TURNS THE NEXT ONE TOO." else "TURN EVERY STATUE TO LOOK AT THE MARKED DOOR.")
end

local function block(out: { Piece }, fl: any, pz: any)
	local th = fl.theme
	for i = 1, pz.size do
		for j = 1, pz.size do
			local x, z = Depths.blockTile(pz, i, j)
			put(out, F0, "BlockTile", "Block", x, 0.03, z, pz.tile - 0.2, 0.06, pz.tile - 0.2, if (i + j) % 2 == 0 then shade(th.floor, 1.15) else shade(th.floor, 0.9), th.floorM, { fine = true })
		end
	end
	for _, c in pz.pillars do
		local x, z = Depths.blockTile(pz, c[1], c[2])
		put(out, F0, "BlockPillar", "Block", x, 3, z, pz.tile - 0.6, 6, pz.tile - 0.6, th.trim, th.wallM, { solid = true })
		put(out, F0, "BlockPillarCap", "Block", x, 6.2, z, pz.tile - 0.2, 0.4, pz.tile - 0.2, shade(th.trim, 1.15), th.wallM, { fine = true })
	end
	local px, pzz = Depths.blockTile(pz, pz.plate[1], pz.plate[2])
	put(out, F0, "BlockPlate", "Block", px, 0.08, pzz, pz.tile - 0.6, 0.12, pz.tile - 0.6, "#6b5a2c", "Metal", {})
	put(out, F0, "BlockPlateRune", "Block", px, 0.15, pzz, pz.tile * 0.45, 0.02, pz.tile * 0.45, "#9fe6ff", "Neon", { ry = math.pi / 4, t = 0.2, tag = `dplate:{pz.id}` })
	local bx, bz = Depths.blockTile(pz, pz.block[1], pz.block[2])
	local f = frame(bx, Y, bz, 0)
	local from = #out + 1
	put(out, f, "Block", "Block", 0, 2.25, 0, 4.4, 4.4, 4.4, "#8f8571", "Limestone", { solid = true })
	for _, e in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
		put(out, f, "BlockRune", "Block", e[1] * 2.21, 2.25, e[2] * 2.21, if e[1] ~= 0 then 0.04 else 2, 2, if e[2] ~= 0 then 0.04 else 2, "#3a3428", "SmoothPlastic", { fine = true })
	end
	put(out, f, "BlockBand", "Block", 0, 4.26, 0, 4.5, 0.3, 4.5, shade(th.trim, 1.1), th.wallM, {})
	tagFrom(out, from, `dblock:{pz.id}`)
	tablet(out, fl, pz, "PUSH THE BLOCK ONTO THE GLOWING PLATE. WALK INTO IT TO PUSH.")
end

-- ---------------------------------------------------------------------------------------------
-- Treasure.

-- A chest of tier `tier` (its look from Depths.TIERS), standing at (x, z) facing yaw (+l of
-- its frame toward the player).
function Look.chest(out: { Piece }, x: number, y: number, z: number, yaw: number, tier: string, id: string)
	local t = Depths.TIER[tier]
	local f = frame(x, y, z, yaw)
	local wood = if tier == "crystal" then "#2e4a66" elseif tier == "abyss" then "#1c1028" else "#5a2e1c"
	local band = t.colour
	local k = 1 + (t.rank - 1) * 0.08
	put(out, f, "ChestDais", "Block", 0, 0.2, 0, 4.2 * k, 0.4, 3 * k, shade(t.trim, 1.0), "Limestone", { solid = true })
	put(out, f, "ChestBase", "Block", 0, 1.2 * k, 0, 3 * k, 1.6 * k, 1.8 * k, wood, "WoodPlanks", { solid = true })
	put(out, f, "ChestTrim", "Block", 0, 0.48, 0, 3.15 * k, 0.16, 1.95 * k, t.trim, "Metal", { fine = true })
	local from = #out + 1
	put(out, f, "ChestLid", "Block", 0, 0.4 + 1.85 * k, 0, 3.05 * k, 0.5 * k, 1.85 * k, wood, "WoodPlanks", {})
	put(out, f, "LidRound", "Cylinder", 0, 0.4 + 2.1 * k, 0, 3.05 * k, 0.9 * k, 1.85 * k, wood, "WoodPlanks", {})
	for _, e in { -1.05, 1.05 } do
		put(out, f, "LidBand", "Cylinder", e * k, 0.4 + 2.1 * k, 0, 0.26, 0.96 * k, 1.9 * k, band, "Metal", { fine = true })
	end
	if t.rank >= 4 then
		-- Crystals grown through the lid of the deepest chests.
		for q = 0, 2 do
			put(out, f, "ChestCrystal", "Block", (q - 1) * 0.7, 0.4 + 2.75 * k, (q % 2) * 0.3 - 0.15, 0.4, 0.9 + q % 2 * 0.4, 0.4, t.glow, "Neon", { t = 0.25, rz = (q - 1) * 0.35 })
		end
	end
	tagFrom(out, from, `dchest:{id}`)
	for _, e in { -1.05, 1.05 } do
		put(out, f, "ChestBand", "Block", e * k, 1.2 * k, 0, 0.26, 1.64 * k, 1.86 * k, band, "Metal", { fine = true })
	end
	put(out, f, "Lock", "Block", 0, 0.4 + 1.45 * k, 0.93 * k, 0.6, 0.7, 0.1, band, "Metal", {})
	put(out, f, "Keyhole", "Block", 0, 0.4 + 1.4 * k, 0.93 * k + 0.06, 0.1, 0.26, 0.04, "#1a1208", "SmoothPlastic", { fine = true })
	for q = 0, 5 do
		local ang = hash(q, t.rank, 61) * math.pi - HALF_PI
		local r = 0.3 + hash(q, t.rank, 62) * 1.1
		put(out, f, "Coin", "Cylinder", math.sin(ang) * r * 1.4, 0.45 + (q % 3) * 0.06, 1.35 * k + math.cos(ang) * r * 0.4, 0.08, 0.5, 0.5, GOLD, "Metal", { rz = HALF_PI + (hash(q, t.rank, 63) - 0.5) * 0.3, fine = true })
	end
	put(out, f, "ChestGlow", "Block", 0, 3.4, 0.6, 0.2, 0.2, 0.2, "#000000", "SmoothPlastic", { t = 1, light = { colour = t.glow, range = 12, brightness = 1.1 } })
end

local function urn(out: { Piece }, u: any)
	local r = hash(math.floor(u.x * 3), math.floor(u.z * 3), 9)
	local f = frame(u.x, Y, u.z, r * 6)
	local clay = if r < 0.4 then "#8a5a3a" elseif r < 0.7 then "#7a6a52" else "#6a4a3a"
	local from = #out + 1
	put(out, f, "UrnFoot", "Cylinder", 0, 0.15, 0, 0.3, 1.1, 1.1, shade(clay, 0.85), "Slate", { rz = HALF_PI })
	put(out, f, "Urn", "Ball", 0, 1.2, 0, 1.8, 2, 1.8, clay, "Slate", { solid = true })
	put(out, f, "UrnBand", "Cylinder", 0, 1.35, 0, 0.2, 1.84, 1.84, shade(clay, 0.6), "Slate", { rz = HALF_PI, fine = true })
	put(out, f, "UrnNeck", "Cylinder", 0, 2.3, 0, 0.6, 0.8, 0.8, clay, "Slate", { rz = HALF_PI })
	put(out, f, "UrnLip", "Cylinder", 0, 2.65, 0, 0.16, 1.1, 1.1, shade(clay, 0.9), "Slate", { rz = HALF_PI })
	put(out, f, "UrnLid", "Ball", 0, 2.75, 0, 0.8, 0.3, 0.8, shade(clay, 0.75), "Slate", { fine = true })
	tagFrom(out, from, `durn:{u.id}`)
end

local function lootRoom(out: { Piece }, fl: any, rm: any)
	-- Candles and gold round the chest, a banner over it.
	for _, c in fl.chests do
		if c.room == rm.id and not c.bonus then
			local f = frame(c.x, Y, c.z, c.yaw)
			for _, e in { -1, 1 } do
				put(out, f, "CandleStand", "Block", e * 3.6, 0.5, -0.4, 1, 1, 1, shade(fl.theme.trim, 1.1), fl.theme.wallM, {})
				for q = 0, 2 do
					Cata.candle(out, f, e * 3.6 + (q - 1) * 0.3, 1, -0.4 + (q % 2) * 0.3, 0.6 + q * 0.2, true, q > 0)
				end
			end
			for q = 0, 8 do
				-- (Spilt in front of the dais, not under it.)
				local a, l = (q - 4) * 0.72 + hash(q, rm.id, 71) * 0.4, 2.4 + hash(q, rm.id, 72) * 1.2
				put(out, f, "Coin", "Cylinder", a, 0.05, l, 0.08, 0.5, 0.5, GOLD, "Metal", { rz = HALF_PI, fine = true })
			end
		end
	end
end

-- ---------------------------------------------------------------------------------------------
-- The stairs: the one you come down (start) and the one on down (exit, camp).

local function stair(out: { Piece }, fl: any, rm: any, down: boolean)
	local th = fl.theme
	local sd = rm.stairSide
	if not sd then
		return
	end
	local f, _, toA = wallFrame(rm, sd)
	local x, z = Depths.doorAt(rm, sd)
	local a = toA(if sd == "x0" or sd == "x1" then z else x)
	-- The alcove behind the arch: its sides, back and roof, steps going up (start) or down.
	for _, e in { -1, 1 } do
		put(out, f, "AlcoveWall", "Block", a + e * (DOOR_W / 2 + 1), DOOR_H / 2 - 2, -4.05, 2, DOOR_H + 8, 7.9, th.wall, th.wallM, { solid = true })
	end
	put(out, f, "AlcoveBack", "Block", a, DOOR_H / 2 - 2, -8.5, DOOR_W + 4, DOOR_H + 8, 1, th.wall, th.wallM, { solid = true })
	put(out, f, "AlcoveRoof", "Block", a, DOOR_H + 0.5, -5, DOOR_W, 1, 6, th.ceil, th.wallM, { solid = true })
	local steps = 6
	for k = 1, steps do
		local l = -0.4 - (k - 0.5) * 1.2
		if down then
			local top = -k * 0.6
			put(out, f, "Step", "Block", a, top - 2, l, DOOR_W, 4, 1.2, th.floor, th.floorM, { solid = true })
			put(out, f, "StepNose", "Block", a, top - 0.065, l + 0.55, DOOR_W, 0.16, 0.12, shade(th.trim, 1.15), th.wallM, { fine = true })
		else
			local top = k * 0.75
			put(out, f, "Step", "Block", a, top / 2 - 1, l, DOOR_W, top + 2, 1.2, th.floor, th.floorM, { solid = true })
			put(out, f, "StepNose", "Block", a, top - 0.065, l + 0.55, DOOR_W, 0.16, 0.12, shade(th.trim, 1.15), th.wallM, { fine = true })
		end
	end
	-- (The far end lost in the dark.)
	put(out, f, "Dark", "Block", a, DOOR_H / 2 - 1, -7.88, DOOR_W, DOOR_H + 3.8, 0.2, "#050403", "SmoothPlastic", {})
	if down then
		-- A glow coming up from below, and the floor's number carved over the arch.
		put(out, f, "StairGlow", "Block", a, -2, -6, 0.2, 0.2, 0.2, "#000000", "SmoothPlastic", { t = 1, light = { colour = th.torch, range = 12, brightness = 1 } })
		Cata.plaque(out, frame(f.x + a * math.cos(f.yaw), Y, f.z - a * math.sin(f.yaw), f.yaw), 0, DOOR_H + 2.7, `DOWN TO FLOOR {fl.n + 1}`, 7, 1.8)
	else
		Cata.plaque(out, frame(f.x + a * math.cos(f.yaw), Y, f.z - a * math.sin(f.yaw), f.yaw), 0, DOOR_H + 2.7, `FLOOR {fl.n}`, 5, 1.8)
	end
	-- Torches either side of the arch.
	for _, e in { -1, 1 } do
		torchAt(out, fl, f, a + e * (DOOR_W / 2 + 2.4), 7.5)
	end
end

local function camp(out: { Piece }, fl: any, rm: any)
	local c = fl.campSpot
	local f = frame(c.x, Y, c.z, 0)
	local from = #out + 1
	-- The fire: a ring of stones, crossed logs, embers and a real flame.
	for q = 0, 9 do
		local a = q * math.pi / 5
		put(out, f, "FireStone", "Block", math.cos(a) * 1.7, 0.3, math.sin(a) * 1.7, 0.9, 0.6, 0.7, shade("#7a7266", 0.85 + hash(q, 2, 3) * 0.3), "Slate", { ry = -a })
	end
	for q = 0, 2 do
		local a = q * math.pi / 3
		put(out, f, "Log", "Cylinder", 0, 0.35, 0, 2.6, 0.4, 0.4, "#4a3220", "Wood", { ry = a, rx = 0.1 })
	end
	put(out, f, "Embers", "Cylinder", 0, 0.2, 0, 0.1, 2, 2, "#ff6a1f", "Neon", { rz = HALF_PI, t = 0.2 })
	put(out, f, "CampFire", "Egg", 0, 1.4, 0, 1.4, 2.2, 1.4, "#ff9a3a", "Neon", { t = 0.5, fx = "flame", light = { colour = "#ffb45a", range = 16, brightness = 1.1, flicker = true } })
	tagFrom(out, from, "dcamp")
	-- Bedrolls round it, packs and supplies.
	for q, e in { { -4.2, 1.5, 0.3 }, { 3.8, 2.2, -0.4 }, { 0.5, -4.4, 1.6 } } do
		local g = frame(c.x + e[1], Y, c.z + e[2], e[3])
		put(out, g, "Bedroll", "Block", 0, 0.15, 0, 2, 0.3, 5, if q % 2 == 0 then "#5a3a2a" else "#3a4a5a", "Fabric", {})
		put(out, g, "BedrollRoll", "Cylinder", 0, 0.45, 2.2, 2, 0.8, 0.8, shade(if q % 2 == 0 then "#5a3a2a" else "#3a4a5a", 0.85), "Fabric", {})
		put(out, g, "Pack", "Block", 1.6, 0.6, 2, 1, 1.2, 0.7, "#6a5236", "Fabric", { fine = true })
	end
	Cata.crate(out, f, -5, 0, -3, 2, 0.3)
	Cata.barrel(out, f, -6.6, -1.2, 2.4, 77)
	put(out, f, "RopeCoil", "Cylinder", -5, 2.08, -3, 0.3, 1.2, 1.2, "#8a7450", "Fabric", { rz = HALF_PI, fine = true })
	-- A signboard on a post: what the camp does.
	local sx, sz = c.x + 3.2, c.z - 3.2
	local s = frame(sx, Y, sz, math.atan2(c.x - sx, c.z - sz))
	put(out, s, "SignPost", "Block", 0, 2.4, 0, 0.4, 4.8, 0.4, "#4a3220", "Wood", { solid = true })
	put(out, s, "Sign", "Block", 0, 4, 0.25, 6, 3, 0.2, "#7a5a36", "WoodPlanks", { text = "CAMP\nREST: 1 FLAME BACK\nNEXT RUN STARTS HERE", textFace = "Back", tc = "#fff0cf", font = "hand" })
	-- The way back up: a chain hanging down a shaft in the ceiling.
	local lv = fl.leaveSpot
	local g = frame(lv.x, Y, lv.z, 0)
	put(out, g, "ShaftRing", "Cylinder", 0, H - 0.05, 0, 0.12, 4.6, 4.6, shade(fl.theme.trim, 1.1), fl.theme.wallM, { rz = HALF_PI })
	put(out, g, "Shaft", "Cylinder", 0, H - 0.07, 0, 0.1, 3.6, 3.6, "#050403", "SmoothPlastic", { rz = HALF_PI })
	Cata.chain(out, g, 0, 0, H, 1.2, false)
	put(out, g, "ChainRing", "Cylinder", 0, 0.9, 0, 0.2, 0.9, 0.9, IRON, "Metal", { rz = HALF_PI })
	put(out, g, "ShaftLight", "Block", 0, H - 2, 0, 0.2, 0.2, 0.2, "#000000", "SmoothPlastic", { t = 1, light = { colour = "#cfd8e0", range = 12, brightness = 0.8 } })
	local px, pz = lv.x + (c.x - lv.x) * 0.25, lv.z + (c.z - lv.z) * 0.25
	local p = frame(px, Y, pz, math.atan2(lv.x - px, lv.z - pz) + math.pi)
	put(out, p, "SignPost", "Block", 1.6, 1.4, 0, 0.3, 2.8, 0.3, "#4a3220", "Wood", { solid = true })
	put(out, p, "Sign", "Block", 1.6, 2.9, 0.2, 2.6, 1, 0.16, "#7a5a36", "WoodPlanks", { text = "WAY UP", textFace = "Back", tc = "#fff0cf", font = "hand" })
end

-- ---------------------------------------------------------------------------------------------
-- The guardian's hall.

local function guardianHall(out: { Piece }, fl: any, rm: any)
	local th = fl.theme
	local ch = fl.chase
	local alongX = rm.alongX
	local lo, hi = if alongX then rm.x0 else rm.z0, if alongX then rm.x1 else rm.z1
	local w = if alongX then rm.z1 - rm.z0 else rm.x1 - rm.x0
	local mid = if alongX then rm.cz else rm.cx
	-- (Pieces along the hall: s along it, c across it.)
	local function at(s: number, c: number): (number, number)
		if alongX then
			return s, c
		end
		return c, s
	end
	-- The floor in solid runs between the gaps (down to the pit's floor, so the gaps are trenches).
	local cuts = {}
	for _, ob in rm.obstacles do
		if ob.kind == "gap" then
			table.insert(cuts, { ob.at - ob.w / 2, ob.at + ob.w / 2 })
		end
	end
	table.sort(cuts, function(a, b)
		return a[1] < b[1]
	end)
	local s0 = lo - 1
	local function run(a: number, b: number)
		if b - a < 0.05 then
			return
		end
		local x, z = at((a + b) / 2, mid)
		local L = b - a
		put(out, F0, "Floor", "Block", x, PIT / 2, z, if alongX then L else w + 2, -PIT, if alongX then w + 2 else L, th.floor, th.floorM, { solid = true })
	end
	for _, c in cuts do
		run(s0, c[1])
		s0 = c[2]
		-- Spikes waiting at the trench's bottom.
		for k = 0, math.floor(w / 2.2) - 1 do
			local x, z = at((c[1] + c[2]) / 2, mid - w / 2 + (k + 0.5) * w / math.floor(w / 2.2))
			put(out, F0, "Stake", "Wedge", x, PIT + 1.2, z, 0.45, 2.4, 0.5, "#6c6a68", "CorrodedMetal", { ry = k * 0.7, fine = k % 2 == 1 })
		end
		-- Cracked edges either side.
		for _, e in { c[1], c[2] } do
			local x, z = at(e, mid)
			put(out, F0, "GapEdge", "Block", x, 0.02, z, if alongX then 0.3 else w, 0.04, if alongX then w else 0.3, "#1a1612", "SmoothPlastic", { fine = true })
		end
	end
	run(s0, hi + 1)
	-- The low walls to jump.
	for _, ob in rm.obstacles do
		if ob.kind == "wall" then
			local x, z = at(ob.at, mid)
			put(out, F0, "LowWall", "Block", x, 1.2, z, if alongX then ob.w else w, 2.4, if alongX then w else ob.w, shade(th.wall, 1.1), th.wallM, { solid = true })
			put(out, F0, "LowWallCap", "Block", x, 2.5, z, if alongX then ob.w + 0.3 else w, 0.2, if alongX then w else ob.w + 0.3, shade(th.trim, 1.2), th.wallM, { fine = true })
			for k = 1, 3 do
				local x2, z2 = at(ob.at + (if k % 2 == 0 then 1.4 else -1.4), mid - w / 2 + k * w / 4)
				Cata.rubble(out, frame(x2, Y, z2, 0), 0, 0, k * 13 + math.floor(ob.at), 2, shade(th.wall, 1.1))
			end
		end
	end
	-- Half pillars down both long walls, banners and torches between.
	local n = math.floor((hi - lo) / 12)
	for k = 1, n - 1 do
		local s = lo + k * (hi - lo) / n
		for _, e in { -1, 1 } do
			local x, z = at(s, mid + e * (w / 2 - 0.7))
			put(out, F0, "HallPillar", "Block", x, (PIT + H) / 2, z, if alongX then 2 else 1.4, H - PIT, if alongX then 1.4 else 2, th.trim, th.wallM, { solid = true })
		end
	end
	-- The thing that comes after you, waiting at the far end you came in by.
	local from = #out + 1
	local sx, sz = at(ch.from - ch.dir * 2, mid)
	local yaw = if alongX then (if ch.dir > 0 then -HALF_PI else HALF_PI) else (if ch.dir > 0 then math.pi else 0)
	local f = frame(sx, Y, sz, yaw + math.pi)
	if ch.who == "colossus" then
		-- A bone colossus: the skeleton grown huge, its eyes burning.
		Cata.boneMesh(out, f, "standing", "Colossus", 0, 0, 0, 2.6, 2.6, 2.6, BONE_OLD, {})
		for _, e in { -0.45, 0.45 } do
			put(out, f, "ColossusEye", "Ball", e, 12.4, 1.0, 0.6, 0.4, 0.3, "#ff3b1f", "Neon", { light = if e > 0 then { colour = "#ff5a2a", range = 14, brightness = 1.2 } else nil })
		end
		-- A broken iron collar at its neck, chains trailing from it to the floor, and a great bone
		-- club dragged at its side.
		put(out, f, "ColossusCollar", "Cylinder", 0, 10.9, 0, 0.9, 3.2, 3.2, "#3d3a36", "CorrodedMetal", { rz = HALF_PI })
		put(out, f, "ColossusCollarRim", "Cylinder", 0, 11.4, 0, 0.25, 3.5, 3.5, "#5a544c", "CorrodedMetal", { rz = HALF_PI, fine = true })
		for _, e in { -1, 1 } do
			for k = 0, 5 do
				local y = 10.2 - k * 1.65
				put(out, f, "ColossusChain", "Block", e * (1.7 + k * 0.12), y, -0.4 - k * 0.15, 0.3, 1.3, 0.75, "#4a4640", "CorrodedMetal", { ry = if k % 2 == 0 then 0 else HALF_PI, rz = e * 0.12, fine = k % 2 == 1 })
			end
			put(out, f, "ColossusShackle", "Cylinder", e * 1.75, 6.6, 0, 0.8, 1.5, 1.5, "#3d3a36", "CorrodedMetal", { rz = HALF_PI })
		end
		put(out, f, "ClubShaft", "Cylinder", 3.1, 3.6, 0.6, 7.2, 0.9, 0.9, BONE_OLD, "Limestone", { rz = HALF_PI - 0.18 })
		put(out, f, "ClubHead", "Ball", 3.6, 0.9, 0.8, 2.2, 2.0, 2.2, shade(BONE_OLD, 0.9), "Limestone", {})
		for k = 0, 3 do
			local a = k * HALF_PI
			put(out, f, "ClubSpike", "Wedge", 3.6 + math.cos(a) * 1.0, 1.1, 0.8 + math.sin(a) * 1.0, 0.35, 1.0, 0.45, "#5a544c", "CorrodedMetal", { ry = a, rx = 0.9, fine = true })
		end
		put(out, f, "ColossusGlow", "Ball", 0, 8.5, 0.6, 1.2, 1.2, 1.2, "#ff3b1f", "Neon", { t = 0.35, light = { colour = "#ff4a1a", range = 12, brightness = 0.9 } })
	else
		local lava = ch.who == "lava"
		local col = if lava then "#ff5a1a" else "#2e6a66"
		put(out, f, "Surge", "Block", 0, H / 2, 0, w, H, 4, col, if lava then "CrackedLava" else "SmoothPlastic", { t = if lava then 0 else 0.25, light = { colour = if lava then "#ff6a2a" else "#7fd0c8", range = 24, brightness = 1.3 } })
		put(out, f, "SurgeFoam", "Block", 0, H - 0.6, 1.8, w, 1.2, 1.2, if lava then "#ffcf6a" else "#cfe8e4", if lava then "Neon" else "SmoothPlastic", { t = 0.2 })
		for k = 0, 5 do
			put(out, f, "SurgeRoll", "Ball", -w / 2 + (k + 0.5) * w / 6, 2 + (k % 3) * 4, 2, 3, 3, 2, if lava then "#ff8a2a" else "#4a8a84", if lava then "Neon" else "SmoothPlastic", { t = if lava then 0.1 else 0.3, fine = k % 2 == 1 })
		end
		-- What it carries: broken coffin planks and skulls in the water, burning rocks in the lava.
		for k = 0, 5 do
			local a = -w / 2 + (k + 0.5) * w / 6
			if lava then
				put(out, f, "SurgeRock", "Ball", a + 0.6, 1.2 + (k % 2) * 6, 2.6, 1.6, 1.3, 1.5, "#3a2620", "Slate", { fine = k % 2 == 1 })
			elseif k % 2 == 0 then
				put(out, f, "SurgePlank", "Block", a, 3 + k, 2.6, 3.2, 0.3, 0.9, "#5a4632", "Wood", { rz = 0.4 * (k - 2), ry = 0.3 })
			else
				Cata.skull(out, f, a, 2 + k, 2.4, 0.9, BONE_OLD)
			end
		end
	end
	tagFrom(out, from, "dchase")
end

-- ---------------------------------------------------------------------------------------------
-- A whole floor.

-- A world open to the sky: its ceilings, halls and the walls' tops still stop you but aren't seen
-- (clear and solid), the walls left standing as ruins; nothing hangs from a ceiling that isn't there.
local UNSEEN = { Ceiling = true, HallCeil = true, HallWall = true, PitFloor = true, Wall = true }
local GONE: { [string]: boolean } = { Beam = true, CeilHole = true, CeilCrack = true, Soot = true }
-- The rocks adrift in front of a stair's sign, lifted over it: hanging lower, they hid its words
-- from anyone walking up to it. (A rock is three blocks on one middle, sharing one spin.)
local SIGN_REACH = 20
local function clearSigns(kept: { Piece })
	local signs: { Piece } = {}
	for _, p in kept do
		if p.n == "Plaque" and p.y > Y + DOOR_H then
			table.insert(signs, p)
		end
	end
	local rise: { [any]: number } = {}
	for _, p in kept do
		if p.n ~= "DriftRock" then
			continue
		end
		local up = rise[p.spin]
		if not up then
			up = 0
			-- (The first block is the biggest: the rock turns inside this ball.)
			local r = math.sqrt(p.w * p.w + p.h * p.h + p.d * p.d) / 2
			for _, q in signs do
				local ry = q.ry or 0
				local dx, dz = p.x - q.x, p.z - q.z
				local along, off = dx * math.cos(ry) - dz * math.sin(ry), dx * math.sin(ry) + dz * math.cos(ry)
				if math.abs(along) < q.w / 2 + r + 0.5 and off > -r and off < SIGN_REACH then
					up = math.max(up, q.y + q.h / 2 + 0.6 + r - p.y)
				end
			end
			rise[p.spin] = up
			p.spin.y += up
		end
		p.y += up
	end
end

local function openUp(out: { Piece }, fl: any, world: any): { Piece }
	local th = fl.theme
	local kept: { Piece } = {}
	for _, p in out do
		if GONE[p.n] then
			continue
		end
		if p.n == "BladeRod" then
			-- (A rock adrift over the pit holds each blade's rod.)
			put(kept, frame(p.x, Y, p.z, 0), "BladeRock", "Block", 0, H - 0.2, 0, 4.4, 2, 3.8, shade(th.wall, 1.05), "Slate", { ry = p.x, hover = true })
			put(kept, frame(p.x, Y, p.z, 0), "BladeRock", "Block", 0, H + 0.5, 0, 3.6, 2.2, 4.2, shade(th.wall, 0.9), "Slate", { ry = p.x + 0.8, rx = 0.2, hover = true })
		elseif UNSEEN[p.n] then
			p.t = 1
		end
		table.insert(kept, p)
	end
	for _, rm in fl.rooms do
		local y0 = if pitRoom(rm) or rm.kind == "guardian" then -2.2 else -2
		for si, sd in { "x0", "x1", "z0", "z1" } do
			local f, len, toA = wallFrame(rm, sd)
			local gaps = gapsOf(rm, sd, toA)
			table.sort(gaps, function(a, b)
				return a[1] < b[1]
			end)
			-- (On past the corner, so two walls meet there.)
			local over = if si > 2 then 1.7 else 0.1
			local at = -len / 2 - over
			local from = #kept + 1
			local seed = fl.seed % 100000 + rm.id * 31 + si
			for q, g in gaps do
				if g[1] - g[2] - at > 0.5 then
					world.ruin(kept, th, f, at, g[1] - g[2], y0, seed + q * 7)
				end
				at = g[1] + g[2]
			end
			if len / 2 + over - at > 0.5 then
				world.ruin(kept, th, f, at, len / 2 + over, y0, seed)
			end
			cutFrom(kept, from, `{rm.id}:{sd}`)
			if rm.stairSide == sd then
				-- (The stone the stair's sign is carved on stands over its arch.)
				local x, z = Depths.doorAt(rm, sd)
				put(kept, f, "StairGable", "Block", toA(if sd == "x0" or sd == "x1" then z else x), (DOOR_H + 14.4) / 2, -1, DOOR_W + 1.4, 14.4 - DOOR_H, 1.8, th.wall, th.wallM, {})
			end
		end
	end
	for _, hl in fl.passages do
		for q, wl in wallsOf(hl) do
			local f, _, toA = wallFrame(wl.box, wl.sd)
			local at, seed = wl.box.a0, fl.seed % 100000 + hl.id * 31 + q
			local door = wl.box.doors[wl.sd]
			local from = #kept + 1
			if door then
				local a = toA(door.at)
				if a - DOOR_W / 2 - at > 0.5 then
					world.ruin(kept, th, f, at, a - DOOR_W / 2, -2, seed + 7, 9)
				end
				at = a + DOOR_W / 2
			end
			if wl.box.a1 - at > 0.5 then
				world.ruin(kept, th, f, at, wl.box.a1, -2, seed, 9)
			end
			cutFrom(kept, from, `{hl.id}:{q}`)
		end
	end
	clearSigns(kept)
	return kept
end

function Look.pieces(fl: any): { Piece }
	local out: { Piece } = {}
	-- What stands against each room's walls (the dressing leaves room for it).
	for _, rm in fl.rooms do
		rm.reserve = {}
		local function reserve(x: number, z: number, half: number)
			local best, side = math.huge, "x0"
			for _, sd in { "x0", "x1", "z0", "z1" } do
				local wx, wz = Depths.doorAt(rm, sd)
				local dd = if sd == "x0" or sd == "x1" then math.abs(x - wx) else math.abs(z - wz)
				if dd < best then
					best, side = dd, sd
				end
			end
			if best < 4.5 then
				table.insert(rm.reserve, { side = side, at = if side == "x0" or side == "x1" then z else x, half = half })
			end
		end
		local pz = rm.puzzle
		if pz then
			reserve(pz.tablet.x, pz.tablet.z, 2.2)
			for _, lv in pz.levers or {} do
				reserve(lv.x, lv.z, 1.4)
			end
		end
	end
	for _, rm in fl.rooms do
		shell(out, fl, rm)
		for si, sd in { "x0", "x1", "z0", "z1" } do
			local from = #out + 1
			dressWall(out, fl, rm, sd, si)
			if Worlds[fl.theme.key] and Worlds[fl.theme.key].open then
				cutFrom(out, from, `{rm.id}:{sd}`)
			end
		end
		dressRoom(out, fl, rm)
		if pitRoom(rm) then
			if rm.sub ~= "flood" then
				pitBed(out, fl, rm, rm.x0, rm.x1, rm.z0, rm.z1)
			end
			for _, sd in { "x0", "x1", "z0", "z1" } do
				if rm.doors[sd] then
					landing(out, fl, rm, sd)
				end
			end
			local under = {}
			if rm.sub ~= "crumble" and rm.sub ~= "flood" then
				walkway(under, fl, rm.walk)
			end
			for _, br in rm.branches or {} do
				walkway(under, fl, br, true)
			end
			-- (The piers that would stand inside a landing left out.)
			local keep = keepOf(fl, rm)
			for _, p in under do
				if p.solid or p.y > Y - 0.7 or keep(p.x, p.z, -0.6) then
					table.insert(out, p)
				end
			end
		end
		if rm.kind == "trap" and rm.sub == "guard" then
			pillars(out, fl, rm)
		elseif rm.kind == "start" then
			stair(out, fl, rm, false)
		elseif rm.kind == "exit" then
			stair(out, fl, rm, true)
		elseif rm.kind == "camp" then
			stair(out, fl, rm, true)
			camp(out, fl, rm)
		elseif rm.kind == "loot" then
			lootRoom(out, fl, rm)
		elseif rm.kind == "guardian" then
			guardianHall(out, fl, rm)
		elseif rm.kind == "puzzle" then
			local pz = rm.puzzle
			if pz.kind == "levers" then
				levers(out, fl, pz)
			elseif pz.kind == "tiles" then
				tiles(out, fl, pz)
			elseif pz.kind == "braziers" then
				braziers(out, fl, pz)
			elseif pz.kind == "statues" then
				statues(out, fl, pz, rm)
			elseif pz.kind == "block" then
				block(out, fl, pz)
			end
		end
	end
	halls(out, fl)
	for _, hl in fl.passages do
		passage(out, fl, hl)
		dressPassage(out, fl, hl)
		if hl.chest then
			lootRoom(out, fl, hl)
		end
	end
	for _, sp in fl.spikes do
		spikePlate(out, sp)
	end
	for _, b in fl.blades do
		blade(out, b)
	end
	for _, j in fl.jets do
		jet(out, fl, j)
	end
	for _, d in fl.drops do
		rock(out, fl, d)
	end
	for _, h in fl.hops do
		hop(out, fl, h)
	end
	for _, fd in fl.floods do
		flood(out, fl, fd)
	end
	for _, g in fl.guards do
		guard(out, fl, g)
	end
	for _, gt in fl.gates do
		gate(out, fl, gt)
	end
	for _, c in fl.chests do
		Look.chest(out, c.x, Y, c.z, c.yaw, c.tier, c.id)
	end
	for _, u in fl.urns do
		urn(out, u)
	end
	local world = Worlds[fl.theme.key]
	if world and world.open then
		out = openUp(out, fl, world)
	end
	Cata.finishPieces(out)
	Cata.boostLights(if world then world.level else fl.theme.id, out)
	if world and world.sky then
		-- (After the lift boostLights gives dark stone: the sky stays black.)
		local lx, lz = Depths.lane(fl.lane or 1)
		local size = Depths.G * Depths.P
		world.sky(out, lx - 28, lx + size + 28, Y - 52, Y + 44, lz - 28, lz + size + 28, fl.seed % 100000 + fl.n)
	else
		-- Solid dark all round the rooms and halls. (Where a hall's wall fades to let the camera see
		-- you, the open sky showed past it as pale slabs. Further off than the camera can zoom out.)
		local lx, lz = Depths.lane(fl.lane or 1)
		local size = Depths.G * Depths.P
		local mx, mz, my, wide, tall = lx + size / 2, lz + size / 2, Y - 4, size + 88, 96
		for _, e in { -1, 1 } do
			put(out, F0, "DarkRock", "Block", mx, my - Y + e * (tall / 2 + 1), mz, wide, 2, wide, "#070605", "SmoothPlastic", {})
			put(out, F0, "DarkRock", "Block", mx + e * (wide / 2 + 1), my - Y, mz, 2, tall, wide, "#070605", "SmoothPlastic", {})
			put(out, F0, "DarkRock", "Block", mx, my - Y, mz + e * (wide / 2 + 1), wide, tall, 2, "#070605", "SmoothPlastic", {})
		end
	end
	return out
end

-- ---------------------------------------------------------------------------------------------
-- The seal in the Hell Gate's vault: a round stone set in the floor, bound with iron, a skull on
-- it looking up, cracks across it (glowing once you may go down: client/Depths).

-- The Deepest Floor board on the wall behind the seal: a slab of dark stone in an iron-bound frame
-- under a skull, a candle bracket either side (its words: client/Depths on the "BoardFace" piece).
Look.BOARD_W, Look.BOARD_H = 9.6, 6.9
function Look.board(out: { Piece })
	local b = Depths.BOARD
	local f = frame(b.x, b.y, b.z, b.yaw)
	local w, h, cy = Look.BOARD_W, Look.BOARD_H, 6.4
	put(out, f, "BoardStone", "Block", 0, cy, 0.25, w + 0.5, h + 0.5, 0.5, "#2a2320", "Slate", {})
	put(out, f, "BoardFace", "Block", 0, cy, 0.54, w, h, 0.08, "#1c1715", "Slate", {})
	for _, e in { -1, 1 } do
		put(out, f, "BoardPost", "Block", e * (w / 2 + 0.35), cy, 0.35, 0.7, h + 1.5, 0.7, "#4a4038", "Slate", {})
		put(out, f, "BoardRail", "Block", 0, cy + e * (h / 2 + 0.35), 0.35, w + 0.1, 0.7, 0.6, "#4a4038", "Slate", {})
		for _, v in { -1, 1 } do
			put(out, f, "BoardClamp", "Block", e * (w / 2 + 0.35), cy + v * (h / 2 + 0.35), 0.4, 0.95, 0.95, 0.8, "#2c2a28", "Metal", {})
			put(out, f, "BoardRivet", "Ball", e * (w / 2 + 0.35), cy + v * (h / 2 + 0.35), 0.82, 0.3, 0.3, 0.2, "#7a736a", "Metal", { fine = true })
		end
		put(out, f, "BoardBand", "Block", e * (w / 2 + 0.35), cy, 0.38, 0.8, 0.45, 0.76, "#2c2a28", "Metal", { fine = true })
		-- The candles, under its corners so they never stand in front of the words: an iron arm, a drip dish, three candles burning.
		local cx = e * (w / 2 + 0.35)
		put(out, f, "CandleArm", "Block", cx, cy - 4.35, 1.15, 0.18, 0.18, 1.1, "#24211e", "Metal", {})
		put(out, f, "CandleDish", "Cylinder", cx, cy - 4.2, 1.6, 0.14, 1.1, 1.1, "#2c2a28", "Metal", { rz = HALF_PI })
		for k, c in { { 0, 0, 0.9 }, { -0.3, 0.15, 0.6 }, { 0.28, 0.18, 0.45 } } do
			put(out, f, "Candle", "Cylinder", cx + c[1], cy - 4.13 + c[3] / 2, 1.6 + c[2], c[3], 0.24, 0.24, "#d8cba8", "SmoothPlastic", { rz = HALF_PI, fine = k > 1 })
			put(out, f, "CandleFlame", "Ball", cx + c[1], cy - 4.05 + c[3] + 0.12, 1.6 + c[2], 0.14, 0.28, 0.14, "#ffc46b", "Neon", { fine = k > 1, light = if k == 1 then { colour = "#ffb060", range = 9, brightness = 0.7 } else nil })
		end
	end
	Cata.skull(out, f, 0, cy + h / 2 + 0.95, 0.75, 1.3, BONE_OLD, 0, false)
end

function Look.seal(): { Piece }
	local out: { Piece } = {}
	local s = Depths.SEAL
	local f = frame(s.x, s.y, s.z, 0.3)
	local R = Depths.SEAL_R
	put(out, f, "SealRing", "Cylinder", 0, 0.1, 0, 0.2, R * 2 + 1, R * 2 + 1, "#3e3830", "Slate", { rz = HALF_PI })
	put(out, f, "SealStone", "Cylinder", 0, 0.24, 0, 0.3, R * 2, R * 2, "#6e665a", "Slate", { rz = HALF_PI, solid = true })
	-- Runes cut round its rim.
	for q = 0, 11 do
		local a = q * math.pi / 6
		put(out, f, "SealRune", "Block", math.cos(a) * (R - 0.45), 0.4, math.sin(a) * (R - 0.45), 0.5, 0.03, 0.14, "#2a2620", "SmoothPlastic", { ry = -a + HALF_PI, fine = q % 2 == 1 })
	end
	-- Iron bands across it, riveted, and rings where chains once held it.
	for _, a in { 0, HALF_PI } do
		put(out, f, "SealBand", "Block", 0, 0.42, 0, R * 2 + 0.6, 0.12, 0.5, "#2c2a28", "Metal", { ry = a })
		for _, e in { -1, 1 } do
			put(out, f, "SealRivet", "Ball", math.cos(a) * e * (R - 0.6), 0.5, -math.sin(a) * e * (R - 0.6), 0.22, 0.14, 0.22, "#6a645c", "Metal", { fine = true })
			put(out, f, "SealStaple", "Cylinder", math.cos(a) * e * (R + 0.4), 0.3, -math.sin(a) * e * (R + 0.4), 0.14, 0.6, 0.6, "#2c2a28", "Metal", { rz = HALF_PI })
		end
	end
	-- The cracks, dark now (they glow for those allowed down).
	local from = #out + 1
	for q = 0, 5 do
		local a = q * 1.05 + 0.3
		local len = 1.6 + hash(q, 4, 1) * 1.2
		put(out, f, "SealCrack", "Block", math.cos(a) * (1 + len / 2), 0.41, math.sin(a) * (1 + len / 2), len, 0.02, 0.14, "#1a1410", "SmoothPlastic", { ry = -a })
	end
	tagFrom(out, from, "dseal")
	Look.board(out)
	Cata.skull(out, f, 0, 0.75, 0, 1.4, BONE_OLD, 0, false)
	local sk = out[#out]
	-- (Lying face up: the skull turned back onto the stone.)
	local cy, sy = math.cos(f.yaw), math.sin(f.yaw)
	sk.r = { cy, sy, 0, 0, 0, -1, -sy, cy, 0 }
	sk.r = { cy, 0, sy, 0, 1, 0, -sy, 0, cy }
	put(out, f, "SealGlow", "Block", 0, 1, 0, 0.2, 0.2, 0.2, "#000000", "SmoothPlastic", { t = 1, light = { colour = "#ff5a2a", range = 7, brightness = 0.5 } })
	Cata.finishPieces(out)
	return out
end

return Look
