--!strict
-- The way out of the Ember Forge, for shared/ForgeRooms (which hands over its builders and lists it with
-- its own): the hall where the Caldera stands glowing on its cradle, and the old lava tube Iggy Vance cut
-- a road up, winding out to the mountain's side. The lava comes up behind: keep ahead of it. (The leap over
-- the Coast Road after it is client/ForgeDrive's.)
--
-- The tube only ever goes one way in v, so how far along it you are is simply v.

type Piece = { [string]: any }
type Out = { Piece }

return function(Rooms: any, K: any): { [string]: () -> Out }
	local Kit = K.Kit
	local box, rod, span, hash, pick = Kit.box, Kit.rod, Kit.span, Kit.hash, K.pick
	local ROCK, FLAG, IRON, IRON_D, IRON_L, RUST, BRASS = K.ROCK, K.FLAG, K.IRON, K.IRON_D, K.IRON_L, K.RUST, K.BRASS

	local T = {
		HALF = 15, -- half the road's width
		HIGH = 26,
		HALL = 78, -- the hall's end, and the tube's start
		LONG = 1020, -- where the daylight is
		CAR = { u = 0, y = 0, v = 44, yaw = 0 },
		TIME = 34, -- seconds from the start till the lava's all the way up
		HEAD = 4.5, -- of them before it's let go
		RISE = 96,
	}
	Rooms.TUBE = T
	T.END = T.LONG - 14 -- this far is out

	local function ease(t: number): number
		t = math.clamp(t, 0, 1)
		return t * t * (3 - 2 * t)
	end
	-- The road's middle at v: u, y, and the way it's going (its heading, and its climb).
	function Rooms.tube(v: number): (number, number)
		local t = v - T.HALL
		local k = ease(t / 90) * ease((T.LONG - v) / 90)
		return math.sin(t / 53) * 50 * k, ease((v - T.HALL - 20) / (T.LONG - T.HALL - 60)) * T.RISE
	end
	function Rooms.tubeWay(v: number): (number, number)
		local u0, y0 = Rooms.tube(v - 1)
		local u1, y1 = Rooms.tube(v + 1)
		local du, dy = (u1 - u0) / 2, (y1 - y0) / 2
		return math.atan2(du, 1), math.atan2(dy, math.sqrt(1 + du * du))
	end
	-- How far the lava's come up, `t` seconds after the start (-1: not let go yet).
	function Rooms.flood(t: number): number
		if t < T.HEAD then
			return -1
		end
		return (t - T.HEAD) / (T.TIME - T.HEAD) * T.LONG
	end
	-- Rocks and cars of coal to steer round: v, and the side they're on.
	T.BLOCKS = { { 170, 1 }, { 262, -1 }, { 340, 1 }, { 428, -1 }, { 505, 1 }, { 590, -1 }, { 668, 1 }, { 752, -1 }, { 830, 1 }, { 905, -1 } }

	local STEP = 12
	-- A box in the tube at v, `off` out from the road's middle (+u's side) and `up` over it, square to it.
	local function lay(out: Out, n: string, s: string, v: number, off: number, up: number, w: number, h: number, d: number, c: string, m: string, extra: any?): Piece
		local u, y = Rooms.tube(v)
		local yaw, climb = Rooms.tubeWay(v)
		local cy, sy = math.cos(yaw), math.sin(yaw)
		local cc, sc = math.cos(climb), math.sin(climb)
		-- (up is square to the slope.)
		local e = extra or {}
		e.lod = e.lod or "near"
		local p = box(out, n, s, u + off * cy - up * sc * sy, y + up * cc, v - off * sy - up * sc * cy, w, h, d, c, m, e)
		p.ry = (p.ry or 0) + yaw
		p.rx = (p.rx or 0) - climb
		return p
	end
	Rooms.tubeLay = lay

	local function splash(): Out
		local out: Out = {}
		local H, U = 40, 42
		-- The hall.
		K.floor(out, -U, U, 0, T.HALL, 310)
		for _, e in { -1, 1 } do
			K.wall(out, { e * U, 0 }, { e * U, T.HALL }, H, { 0, 20 }, if e < 0 then 320 else 333)
			K.wall(out, { e * U, T.HALL }, { e * (T.HALF + 2), T.HALL }, H, { 0, 20 }, if e < 0 then 340 else 346)
		end
		K.wall(out, { -T.HALF - 2, T.HALL }, { T.HALF + 2, T.HALL }, H, { 0, 20 }, 350, T.HIGH)
		K.endWall(out, U, 0, H, 1, 360)
		K.roof(out, -U, U, 0, T.HALL, H, 370, 24)
		K.shell(out, U, 0, T.HALL, H, { T.HALF + 5, T.HIGH + 3 })
		-- (Hung down in its mouth on two rods: higher up, the lava's clock on the screen would cover it.)
		K.sign(out, "OUT TO SEA", 0, 17.2, T.HALL - 2.6, 18, 3.6)
		for _, e in { -1, 1 } do
			box(out, "SignRod", "Block", e * 7.4, 24.4, T.HALL - 2.5, 0.35, 10.8, 0.35, "#23262a", "Metal", { lod = "near" })
		end
		K.coal(out, -30, 16, 21)
		K.coal(out, 31, 60, 22)
		K.anvil(out, 30, 18, 0.7)
		K.anvil(out, -28, 62, 2)
		-- Rings of iron in the floor round the cradle, and four cranes that lifted the car.
		local C = T.CAR
		box(out, "CradlePlate", "Cylinder", C.u, 0.05, C.v, 0.24, 30, 30, IRON, "DiamondPlate", { lod = "near", rz = math.pi / 2 })
		for k = 0, 11 do
			local a = k / 12 * math.pi * 2
			box(out, "CradleBolt", "Ball", C.u + math.sin(a) * 13.8, 0.2, C.v + math.cos(a) * 13.8, 0.9, 0.5, 0.9, BRASS, "Metal", { lod = "near" })
		end
		-- A work lamp on a chain either side of the car, so it's seen in all its black glass.
		for _, e in { -1, 1 } do
			rod(out, "WorkChain", { C.u + e * 13, 34, C.v - 4 }, { C.u + e * 13, 18, C.v - 4 }, 0.3, IRON_L, "Metal", { lod = "near" })
			box(out, "WorkHood", "Cylinder", C.u + e * 13, 17.8, C.v - 4, 0.8, 4.4, 4.4, IRON_D, "Metal", { lod = "near", rz = math.pi / 2 })
			box(out, "WorkLamp", "Egg", C.u + e * 13, 16.9, C.v - 4, 1.8, 1.6, 1.8, "#ffc987", "Neon", { lod = "near", light = { range = 42, brightness = 1.7, colour = "#ffe2bd" } })
		end
		for _, e in { -1, 1 } do
			for _, q in { -1, 1 } do
				local u, v = C.u + e * 17, C.v + q * 12
				box(out, "CraneFoot", "Block", u, 1, v, 4, 2, 4, IRON_D, "Metal", { lod = "near", solid = true })
				box(out, "CranePost", "Block", u, 9, v, 1.8, 16, 1.8, IRON, "Metal", { lod = "near", solid = true })
				span(out, "CraneArm", "Block", { u, 16, v }, { C.u + e * 7, 19, C.v + q * 6 }, 1.2, 1.4, IRON, "Metal", { lod = "near" })
				rod(out, "CraneStay", { u, 9, v }, { C.u + e * 11, 17.6, C.v + q * 8.6 }, 0.6, IRON_L, "Metal", { lod = "near" })
				rod(out, "CraneChain", { C.u + e * 7, 19, C.v + q * 6 }, { C.u + e * 7, 12.4, C.v + q * 6 }, 0.4, IRON_L, "Metal", { lod = "near" })
				box(out, "CraneHook", "Ball", C.u + e * 7, 12, C.v + q * 6, 1.3, 1.3, 1.3, BRASS, "Metal", { lod = "near" })
			end
		end
		-- The tube, a stretch at a time.
		local n = math.floor((T.LONG - T.HALL) / STEP)
		for k = 0, n - 1 do
			local v = T.HALL + (k + 0.5) * STEP
			local yaw, climb = Rooms.tubeWay(v)
			-- (A stretch is as long as the road is over STEP of v, and laps the next a little.)
			local d = STEP / math.cos(yaw) / math.cos(climb)
			lay(out, "TubeRoad", "Block", v, 0, -1.5, T.HALF * 2 + 6, 3, d + 1.6, FLAG[2], "Slate", { solid = true })
			lay(out, "TubeTrack", "Block", v, 0, 0.02, 20.4, 0.12, d + 0.6, FLAG[k % 4 + 1], "Cobblestone", {})
			for _, e in { -1, 1 } do
				local z = hash(k, e + 400)
				lay(out, "TubeSide", "Block", v, e * (T.HALF + 3.2), 8, 5, 20, d + 3, ROCK[3], "Basalt", { solid = true })
				-- (Heaped rock along the foot of it: every piece turned its own way.)
				for w = 0, 2 do
					local q, r = hash(k * 3 + w, e + 430), hash(k * 3 + w, e + 440)
					local b = lay(out, "TubeRock", "Block", v + (w - 1) * 4 + q, e * (T.HALF + 0.9 - r * 0.6), 1.2 + q * 1.4, 3.6 + r * 1.6, 3.6 + q * 3, 4.6 + r * 1.6, pick(ROCK, k * 3 + w, e + 3), "Basalt", {})
					b.rz, b.ry, b.rx = e * (q - 0.3) * 0.8, b.ry + (r - 0.5) * 1.3, b.rx + (q - 0.5) * 0.7
				end
				for w = 0, 1 do
					local q, r = hash(k * 2 + w, e + 450), hash(k * 2 + w, e + 460)
					local b = lay(out, "TubeSlab", "Block", v + (w - 0.5) * 6, e * (T.HALF + 0.7), 9.6 + q * 4, 1.6 + r, 7 + q * 3, 6.6 + r * 2, pick(ROCK, k * 2 + w, e + 6), "Basalt", {})
					b.rz, b.rx = e * (0.1 + q * 0.18), b.rx + (r - 0.5) * 0.5
				end
				-- A gutter of lava either side of the road, crusted over in places.
				lay(out, "TubeLava", "Block", v, e * 12.1, -0.16, 2.6, 0.5, d + 1.4, Rooms.LAVA, "CrackedLava", { heat = k % 4 == 0, flow = { way = "v", speed = 2, from = -v - d / 2, long = d, back = true }, light = if (k + e) % 4 == 0 then { range = 18, brightness = 0.8, colour = "#ff9a58" } else nil })
				if z > 0.45 then
					lay(out, "TubeCrust", "Egg", v + z * 5 - 3, e * 12.1, 0.1, 2.4, 0.5, 2.6 + z * 2, ROCK[3], "Basalt", { lod = "fine" })
				end
				local g = lay(out, "TubeShoulder", "Block", v, e * (T.HALF - 2.6), 19.6, 13, 4, d + 3.4, pick(ROCK, k, e + 9), "Basalt", {})
				g.rz = -e * 0.8
				local h = lay(out, "TubeHang", "Block", v + z * 5 - 2.5, e * (T.HALF - 4.4), 18.2 + z, 7 + z * 3, 2.4, 5 + z * 3, pick(ROCK, k, e + 12), "Basalt", {})
				h.rz, h.ry = -e * (0.62 + z * 0.3), h.ry + (z - 0.5) * 0.8
				if (k + e) % 3 == 0 then
					-- A crack in the wall with the lava showing through: a jagged line, thick to thin, with a fork.
					local cv, cy = v - 5, 5.6 + z * 3
					for w = 0, 5 do
						local q = hash(k * 7 + w, e + 470)
						local nv, ny = cv + 1.5 + q, cy + (if w % 2 == 0 then 1.5 else -0.7) + q * 0.6
						local r = lay(out, "TubeSeam", "Block", (cv + nv) / 2, e * (T.HALF - 0.25), (cy + ny) / 2, 0.5, 0.4 - w * 0.05, math.sqrt((nv - cv) ^ 2 + (ny - cy) ^ 2) + 0.25, Rooms.LAVA, "Neon", {})
						r.rx -= math.atan2(ny - cy, nv - cv)
						if w == 2 then
							local t = lay(out, "TubeSeam", "Block", nv + 0.6, e * (T.HALF - 0.25), ny - 1, 0.5, 0.2, 2.4, Rooms.LAVA, "Neon", { lod = "fine" })
							t.rx += 1
						end
						cv, cy = nv, ny
					end
				end
				lay(out, "TubeKerb", "Block", v, e * 10.2, 0.2, 0.7, 0.5, d + 0.6, IRON_D, "Metal", { lod = "fine" })
			end
			if k % 2 == 0 then
				-- (Bare rock behind the stones: no daylight between them. Never out into the hall, over its sign,
				-- nor out of the tunnel's mouth.)
				local from = math.max(v - STEP / 2 - 4.5, T.HALL + 0.5)
				local till = math.min(v + STEP * 1.5 + 4.5, T.LONG + 2)
				local mid, long = (from + till) / 2, (till - from) / math.cos(yaw)
				for _, e in { -1, 1 } do
					lay(out, "RockShell", "Block", mid, e * (T.HALF + 7), 11, 3, 40, long, "#1a1514", "Basalt", {})
				end
				lay(out, "RockShell", "Block", mid, 0, T.HIGH + 3, T.HALF * 2 + 16, 3, long, "#1a1514", "Basalt", {})
			end
			lay(out, "TubeRoof", "Block", v, 0, T.HIGH - 1.6, T.HALF * 2 - 4, 5, d + 3.4, pick(ROCK, k, 5), "Basalt", {})
			if k % 3 == 1 then
				-- An iron rib round it, with a lamp.
				for _, e in { -1, 1 } do
					lay(out, "RibPost", "Block", v, e * (T.HALF - 0.3), 8, 1.4, 16.4, 1.6, IRON, "Metal", {})
					local a = lay(out, "RibKnee", "Block", v, e * (T.HALF - 4.4), 18.6, 11.4, 1.4, 1.5, IRON, "Metal", {})
					a.rz = -e * 0.72
					lay(out, "RibFoot", "Block", v, e * (T.HALF - 0.5), 0.7, 2.6, 1.6, 2.6, IRON_D, "Metal", {})
				end
				lay(out, "RibTop", "Block", v, 0, T.HIGH - 4, 15, 1.4, 1.5, IRON, "Metal", {})
				-- (Off the rib's shoulder, one side then the other: over the road they passed right by the camera.)
				local side = if k % 2 == 0 then 1 else -1
				lay(out, "TubeLampArm", "Block", v, side * 9.6, 17.6, 0.4, 3, 0.4, IRON_D, "Metal", {})
				lay(out, "TubeLampHood", "Cylinder", v, side * 9.6, 16, 0.6, 2.8, 2.8, IRON_D, "Metal", { rz = math.pi / 2 })
				lay(out, "TubeLamp", "Egg", v, side * 9.6, 15.2, 1.3, 1.5, 1.3, "#ffb85e", "Neon", { light = { range = 44, brightness = 1.2, colour = "#ffc890" } })
			end
		end
		for i, q in T.BLOCKS do
			local v, e = q[1], q[2]
			if i % 3 == 0 then
				-- A tipped coal tub.
				local function tub(n: string, dv: number, x: number, yy: number, w: number, h: number, dd: number, c: string, m: string, solid: boolean?)
					local c1, s1 = math.cos(0.42), math.sin(0.42)
					local a = lay(out, n, "Block", v + dv, e * (9.2 + x * c1 + yy * s1), 2.6 - x * s1 + yy * c1, w, h, dd, c, m, { solid = solid })
					a.rz = -e * 0.42
				end
				tub("CoalTub", 0, 0, -1.7, 5, 0.5, 7.4, RUST, "CorrodedMetal")
				for _, q in { -1, 1 } do
					tub("CoalTub", 0, q * 2.6, 0, 0.4, 3.8, 7.6, RUST, "CorrodedMetal", true)
					tub("CoalTub", q * 3.7, 0, 0, 5.2, 3.8, 0.4, RUST, "CorrodedMetal", true)
					tub("TubRim", 0, q * 2.7, 1.95, 0.8, 0.5, 8.4, IRON_L, "Metal")
					tub("TubRim", q * 3.8, 0, 1.95, 5.8, 0.5, 0.8, IRON_L, "Metal")
					for w = -1, 1 do
						tub("TubRib", w * 2.4, q * 2.85, 0, 0.3, 3.7, 0.6, IRON, "Metal")
					end
					local c = lay(out, "TubWheel", "Cylinder", v + q * 2.2, e * 6.5, 1.1, 0.6, 2.4, 2.4, IRON_L, "Metal", {})
					c.rz = -e * 0.42
					local c2 = lay(out, "TubHub", "Cylinder", v + q * 2.2, e * 6.3, 1.1, 0.7, 0.9, 0.9, BRASS, "Metal", { lod = "fine" })
					c2.rz = -e * 0.42
				end
				for w = 0, 9 do
					local z, r = hash(i, w), hash(i, w + 50)
					local in_ = w < 5
					lay(out, "CoalLump", "Egg", v + (w % 5 - 2) * 1.5 + r, e * (if in_ then 9.8 + z else 12.6 + z * 1.4), if in_ then 3.4 + z * 0.6 else 0.6, 1.5 + z, 1.4 + r * 0.6, 1.7, if w % 4 == 1 then Rooms.LAVA else "#35302f", if w % 4 == 1 then "CrackedLava" else "Slate", { ry = z * 3, rz = r })
				end
			else
				for w = 0, 8 do
					local z, r = hash(i * 7, w), hash(i * 7, w + 20)
					local big = w < 5
					local n = if big then 2.6 + z * 2 else 1.2 + z
					lay(out, "FallenRock", "Block", v + (w % 5 - 2) * 2.1 + r, e * (if big then 8.6 + (w % 3) * 2 else 6.4 + r * 3), n * 0.35, n * 1.2, n, n * 1.1, pick(ROCK, i, w), "Basalt", { solid = big, ry = z * 3, rz = (r - 0.5) * 1.1, rx = (z - 0.5) * 0.9, lod = if big then "near" else "fine" })
				end
			end
		end
		-- The end: thin rock with daylight in its cracks.
		local eu, ey = Rooms.tube(T.LONG)
		box(out, "TubeEnd", "Block", eu, ey + 10, T.LONG + 2, 56, 34, 4, ROCK[2], "Basalt", { lod = "near", solid = true })
		-- (One crooked split from the floor to the roof, widest in its middle, thinner ones forking off it:
		-- flat on the rock, each piece starting where the last one ended.)
		local function crack(x: number, y: number, way: number, n: number, wide: number, key: number, forks: boolean)
			for w = 0, n - 1 do
				local bent = way + (hash(key + w, 421) - 0.5) * 1.5
				local long = 1.7 + 1.7 * hash(key + w, 422)
				local nx, ny = x + math.cos(bent) * long, y + math.sin(bent) * long
				local thick = if forks then wide * (0.35 + 0.65 * math.sin((w + 0.5) / n * math.pi)) else wide * (1 - w / n * 0.7)
				box(out, "Daylight", "Block", (x + nx) / 2, (y + ny) / 2, T.LONG - 0.02 - (if forks then 0.03 else 0) - w % 2 * 0.01, long + thick * 0.5, thick, 0.1, "#d5ecf7", "Neon", { lod = "near", rz = bent, light = if forks and w == n // 2 then { range = 46, brightness = 1.6, colour = "#dff4ff" } else nil })
				x, y = nx, ny
				if forks and w < n - 1 and w > 0 then
					crack(x, y, way + (if w % 2 == 0 then 1 else -1) * (0.8 + 0.5 * hash(key + w, 423)), 2 + w % 2, 0.3, key + 20 + w * 7, false)
				end
			end
		end
		crack(eu - 4, ey + 1, 1.15, 8, 1.1, 430, true)
		return out
	end
	return { splash = splash }
end
