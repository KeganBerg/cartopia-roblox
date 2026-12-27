--!strict
-- The way out of the Temple of the Stone Serpent, for shared/SerpentRooms (which hands over its
-- builders and lists it with its own): a round shaft under the pyramid. The Basilisk comes up through
-- its floor; a great jade serpent winds up the wall, and the road out runs along its back, four turns
-- to a doorway full of daylight. Walls shut across the road behind you, one after another, at a steady
-- pace: keep ahead of them. (The leap off the pyramid after it is client/Serpent's.)
--
-- The road is Rooms.COIL.PATH, a step every ten studs or so; s is how far along it.

type Piece = { [string]: any }
type Out = { Piece }

return function(Rooms: any, K: any): { [string]: () -> Out }
	local Temple = K.Temple
	local box, post, rod, hash, pick = K.box, K.post, K.rod, K.hash, K.pick
	local wall, torch, brazier, hanging, doorway, pots = K.wall, K.torch, K.brazier, K.hanging, K.doorway, K.pots
	local STONE, DARK, JADE, GOLD, MOSS = Temple.STONE, Temple.DARK, Temple.JADE, Temple.GOLD, Temple.MOSS
	local GROUT = "#57523f"
	local TAU = math.pi * 2

	local SIDES = 36 -- of the shaft, and stretches of road to a turn
	local C = {
		R = 58, -- the road's middle, from the shaft's
		HALF = 15, -- half its width
		OUTER = 73, -- the shaft's wall
		V = 73, -- the shaft's middle, from the way in
		RISE = 36, -- a turn
		TURNS = 4,
		A0 = math.pi + 2 * TAU / SIDES + 0.09, -- where the road starts, just past the way in
		HIGH = 182,
		TIME = 45, -- seconds from the start till the last wall shuts
		HEAD = 6, -- of them before the first does
		GATES = 16,
		SHUT = 1.1, -- seconds a wall takes to slide across
	}
	Rooms.COIL = C
	local STRETCH = SIDES * C.TURNS
	local DA = TAU / SIDES

	-- The road's middle at stretch k (0 its foot, STRETCH its head): u, y, v, and the way it's going.
	local function road(k: number, r: number?): (number, number, number, number)
		local a = C.A0 + k * DA
		local R = r or C.R
		return math.sin(a) * R, math.max(0, k) / SIDES * C.RISE, C.V + math.cos(a) * R, a + math.pi / 2
	end
	Rooms.coilRoad = road
	C.LENGTH = C.TURNS * math.sqrt((TAU * C.R) ^ 2 + C.RISE ^ 2)
	C.STEP = C.LENGTH / STRETCH
	-- Where the car comes up, facing the way that swings round onto the road's foot.
	do
		local _, _, _, yaw = road(0)
		C.CAR = { u = 0, y = 0, v = C.V, yaw = yaw + math.pi }
	end
	-- The way from the lift round onto the road's foot: half a circle, t from 0 to 1 (u, v, heading).
	function Rooms.coilLead(t: number): (number, number, number)
		local fu, _, fv = road(0)
		local r = C.R / 2
		local a = C.A0 - math.pi * (1 - t)
		return fu / 2 + math.sin(a) * r, C.V + (fv - C.V) / 2 + math.cos(a) * r, a + math.pi / 2
	end
	-- How far along (0 to STRETCH) somewhere on the road is; 0 on the floor of the shaft.
	function Rooms.coilAlong(u: number, y: number, v: number): number
		local du, dv = u, v - C.V
		if du * du + dv * dv < (C.R - C.HALF - 3) ^ 2 then
			return 0
		end
		local turn = ((math.atan2(du, dv) - C.A0) % TAU) / DA -- 0 to SIDES
		local best, bestD = 0, 13 -- (a road-width of height to be on it at all)
		for n = 0, C.TURNS - 1 do
			local k = turn + n * SIDES
			local d = math.abs(y - k / SIDES * C.RISE)
			if d < bestD then
				best, bestD = k, d
			end
		end
		-- (Just short of its foot, on the floor, isn't the end of the first turn.)
		return best
	end
	-- The walls: which stretch each shuts across, and when (seconds after the start).
	function Rooms.coilGate(k: number): (number, number)
		local t = (k - 1) / (C.GATES - 1)
		return 5 + t * (STRETCH - 13), C.HEAD + t * (C.TIME - C.HEAD)
	end
	-- How far along the shut walls have got `t` seconds in (nothing: -1).
	function Rooms.coilShut(t: number): number
		local at = -1
		for k = 1, C.GATES do
			local s, when = Rooms.coilGate(k)
			if t >= when then
				at = s
			end
		end
		return at
	end
	C.END = STRETCH - 2 -- this far along is out
	-- Fallen columns and heaps to steer round: stretch, and the side they lie on (-1 the inside).
	C.FALLEN = { { 19, 1 }, { 33, -1 }, { 48, 1 }, { 61, -1 }, { 73, 1 }, { 87, -1 }, { 99, 1 }, { 112, -1 }, { 124, 1 } }

	-- A box on the road at stretch k, `off` out from its middle, its long way along it.
	local function lay(out: Out, n: string, s: string, k: number, off: number, up: number, w: number, h: number, d: number, c: string, m: string, extra: any?): Piece
		local u, y, v, yaw = road(k, C.R + off)
		local e = extra or {}
		e.lod = e.lod or "near"
		local p = box(out, n, s, u, y + up, v, w, h, d, c, m, e)
		p.ry = (p.ry or 0) + yaw
		if k > 0.6 then
			p.rx = (p.rx or 0) - math.atan2(C.RISE, TAU * (C.R + off))
		end
		return p
	end

	local function coil(): Out
		local out: Out = {}
		-- ---- The floor of the shaft: rings of worn stone round the lift.
		post(out, "ShaftBed", 0, -4.1, C.V, 4, C.OUTER * 2 + 4, GROUT, "Slate", { lod = "near", solid = true })
		for q = 1, 7 do
			local r = 9 + q * 8.6
			local n = math.floor(TAU * r / 9.5)
			for j = 0, n - 1 do
				local a = (j + (q % 2) / 2) / n * TAU
				local jade = q == 1 or q == 4
				box(out, "ShaftStone", "Block", math.sin(a) * r, -0.22 + 0.05 * hash(q, j), C.V + math.cos(a) * r, TAU * r / n - 0.35, 0.5, 8.2, if jade then pick(JADE, q, j) else pick(STONE, q * 9, j), if jade then "Marble" else "Limestone", { lod = "near", solid = true, ry = a })
			end
		end
		box(out, "ShaftGlow", "Block", 0, 22, C.V, 0.5, 0.5, 0.5, "#fff2cc", "SmoothPlastic", { lod = "near", t = 1, light = { range = 60, brightness = 1.6, colour = "#ffe3a6" } })
		-- Arrows from the lift round to the road.
		for q = 1, 6 do
			local u, v, yaw = Rooms.coilLead(0.26 + q * 0.115)
			for _, e in { -1, 1 } do
				box(out, "LeadArrow", "Block", u + math.cos(yaw) * e * 1.9, 0.12, v - math.sin(yaw) * e * 1.9, 1.1, 0.16, 5.4, "#ffd25a", "Neon", { lod = "near", ry = yaw - e * 0.72 })
			end
		end
		-- ---- The wall, a side at a time from the floor to the roof, the way in let into one.
		local W = 2 * C.OUTER * math.tan(math.pi / SIDES)
		for i = 0, SIDES - 1 do
			local a = math.pi + i * DA
			local s, c = math.sin(a), math.cos(a)
			local foot = if i == 0 then 17 else -2
			local function side(n: string, sh: string, y: number, off: number, w: number, h: number, d: number, col: string, m: string, extra: any?): Piece
				local e = extra or {}
				e.lod = e.lod or "near"
				local r = C.OUTER - off
				local p = box(out, n, sh, s * r, y, C.V + c * r, w, h, d, col, m, e)
				p.ry = (p.ry or 0) + a + math.pi
				return p
			end
			side("ShaftWall", "Block", (foot + C.HIGH) / 2, -2, W + 0.9, C.HIGH - foot, 4, "#8b8468", "Cobblestone", { solid = true })
			for q = 0, 12 do
				-- (Bands of big stones, one in three of them left out.)
				local y = 7 + q * 14 + 5 * hash(i, 3)
				if y > foot + 3 and y < C.HIGH - 6 and hash(i * 5, q) > 0.3 then
					side("ShaftBlock", "Block", y, 0.1, W * (0.5 + 0.45 * hash(i, q)), 6 + 3 * hash(q, i), 0.7 + 0.6 * hash(i + 3, q), pick(STONE, i * 3, q), "Limestone")
				end
			end
			if i % 3 == 1 then
				local at = 34 + 120 * hash(i, 9)
				hanging(out, s * (C.OUTER - 1.6), at, C.V + c * (C.OUTER - 1.6), 9 + 6 * hash(i, 8), i + 70, i % 2 == 0)
			end
		end
		doorway(out, 0, 0, 0, 1)
		for _, e in { -1, 1 } do
			brazier(out, e * 16, 12)
			pots(out, e * 24, 13, e + 9)
		end
		-- ---- The road: a paved ledge along the wall, the serpent's back its kerb.
		for k = 0, STRETCH - 1 do
			local m = k + 0.5
			local len = TAU * (C.R + C.HALF) / SIDES + 0.7
			lay(out, "RoadBed", "Block", m, 0, -1.7, C.HALF * 2 + 1, 3, len, "#7c755c", "Cobblestone", { solid = true })
			for q = -1, 1 do
				lay(out, "RoadStone", "Block", m, q * 9.9, -0.18, 9.5, 0.3, TAU * (C.R + q * 9.9) / SIDES - 0.3, if q == 0 and k % 6 == 3 then JADE[k % 3 + 1] else pick(STONE, k, q + 4), "Limestone", { solid = false })
			end
			-- An arrowhead every so often, pointing on.
			if k % 6 == 0 and k > 0 then
				for _, e in { -1, 1 } do
					lay(out, "RoadArrow", "Block", m, e * 1.9, 0.03, 1.1, 0.16, 5.4, "#ffd25a", "Neon", { ry = e * 0.72 })
				end
			end
			-- A painted band along the wall, climbing with it.
			if k > 1 then
				lay(out, "ShaftBand", "Block", m, C.HALF - 0.3, 19, 1.2, 2.6, TAU * C.OUTER / SIDES, if k % 2 == 0 then JADE[k // 2 % 3 + 1] else GOLD, "Slate")
			end
			-- Corbels under it, seen from the road below.
			if k % 2 == 0 and k > SIDES / 2 then
				lay(out, "RoadRib", "Block", m, 0, -3.7, C.HALF * 2, 1.4, 2.6, STONE[4], "Limestone")
			end
			-- The serpent: its body, scales and gold belts, and a ridge of blades down its back.
			local u0, y0, v0 = road(k, C.R - C.HALF - 1)
			local u1, y1, v1 = road(k + 1, C.R - C.HALF - 1)
			local dia = 5.6 - 1.6 * (1 - k / STRETCH)
			rod(out, "CoilBody", { u0, y0 + 0.8, v0 }, { u1, y1 + 0.8, v1 }, dia, JADE[k % 3 + 1], "Marble", { lod = "near", solid = true })
			box(out, "CoilJoint", "Ball", u1, y1 + 0.8, v1, dia, dia, dia, JADE[(k + 1) % 3 + 1], "Marble", { lod = "near" })
			if k % 2 == 0 then
				local um, ym, vm = road(m, C.R - C.HALF - 1)
				rod(out, "CoilBelt", { um + (u0 - um) * 0.2, ym + 0.8 + (y0 - ym) * 0.2, vm + (v0 - vm) * 0.2 }, { um + (u1 - um) * 0.2, ym + 0.8 + (y1 - ym) * 0.2, vm + (v1 - vm) * 0.2 }, dia + 0.5, GOLD, "Slate", { lod = "near" })
				lay(out, "CoilBlade", "Wedge", m, -C.HALF - 1, 0.8 + dia / 2 + 0.7, 0.7, 1.9, 3, GOLD, "Slate")
			end
			-- (Nobody drops back down the middle.)
			local guard = lay(out, "RoadGuard", "Block", m, -C.HALF - 0.6, 12, 1, 26, TAU * (C.R - C.HALF) / SIDES + 0.8, "#ffffff", "SmoothPlastic", { solid = true, t = 1 })
			guard.rx = nil
			if k % 5 == 2 then
				local a = C.A0 + m * DA
				local ut, yt, vt = road(m, C.OUTER - 0.3)
				torch(out, ut, yt + 11, vt, -math.sin(a), -math.cos(a), 1.6)
			end
			if k % 7 == 5 then
				lay(out, "RoadMoss", "Egg", m, C.HALF - 2.4, 0, 4, 0.5, 6.5, pick(MOSS, k, 1), "Grass", { lod = "fine" })
			end
		end
		-- The kerb's foot: the serpent's tail tapering away over the floor.
		do
			local pu, py, pv = road(0, C.R - C.HALF - 1)
			for q = 1, 4 do
				local u, _, v = road(-q, C.R - C.HALF - 1 - q * q * 0.35)
				rod(out, "CoilTail", { pu, py + (if q == 1 then 0.8 else 0.4), pv }, { u, 0.4, v }, 4 - q * 0.75, JADE[q % 3 + 1], "Marble", { lod = "near" })
				pu, py, pv = u, 0, v
			end
		end
		-- ---- What's come down on the road.
		for i, f in C.FALLEN do
			local k, e = f[1], f[2]
			local off = e * 8.4
			for q = 0, 2 do
				-- (Three drums of a column lying across it, a cap, and stones round them.)
				local p = lay(out, "FallenDrum", "Cylinder", k + 0.1 * (q - 1), off + (q - 1) * 4, 2.2, 3.8, 4.8, 4.8, pick(STONE, i, q), "Cobblestone", { solid = true, ry = (hash(i, q) - 0.5) * 0.3 })
				p.rz = 0
			end
			lay(out, "FallenBand", "Cylinder", k, off - e * 6.4, 2.2, 1, 5.5, 5.5, GOLD, "Slate", { solid = true })
			for q = 0, 3 do
				local s = 1.2 + 1.4 * hash(i * 7, q)
				lay(out, "FallenStone", "Block", k + (hash(i, q + 20) - 0.5) * 1.2, off + (hash(q, i) - 0.5) * 10, s * 0.35, s * 1.4, s, s, pick(STONE, i, q + 5), "Limestone", { ry = hash(q + 3, i) * 3 })
			end
			for _, z in { -1, 1 } do
				lay(out, "FallenGlow", "Block", k - 0.75, off - e * 2 + z * 3.4, 0.06, 1.1, 0.16, 1.1, "#ff8a3a", "Neon", { ry = math.pi / 4 })
			end
		end
		-- ---- The way out: a wall across the road, a serpent's open jaws, and daylight in them.
		do
			local k = STRETCH - 0.2
			for _, e in { -1, 1 } do
				lay(out, "JawPost", "Block", k, e * 13, 13, 5, 30, 5, STONE[2], "Limestone", { solid = true }).rx = nil
				for q = 0, 4 do
					lay(out, "JawInlay", "Block", k - 0.26, e * 13, 3 + q * 5.4, 2.6, 3.4, 0.4, if q % 2 == 0 then JADE[1] else GOLD, "Slate").rx = nil
				end
				local fang = lay(out, "JawFang", "Wedge", k - 0.12, e * 7.6, 19.4, 1.8, 7, 2.6, "#efe6cc", "Marble")
				fang.rx = math.pi
			end
			lay(out, "JawLintel", "Block", k, 0, 26, 32, 6, 5.5, STONE[1], "Limestone", { solid = true }).rx = nil
			lay(out, "JawBand", "Block", k - 0.28, 0, 24, 28, 1.6, 0.6, GOLD, "Slate").rx = nil
			lay(out, "Daylight", "Block", k + 0.1, 0, 11, 21.4, 24, 0.6, "#fff6d8", "Neon", { t = 0.08, light = { range = 60, brightness = 2.4, colour = "#fff0c4" } }).rx = nil
			local u, y, v, yaw = road(k)
			Temple.head(out, u, y + 28, v, yaw + math.pi - 0.5, 0.62, 0.4, "near")
		end
		-- ---- The roof: a round of slabs, a serpent's eye of sky in the middle.
		for i = 0, SIDES - 1 do
			local a = i * DA
			local r = (C.OUTER + 30) / 2
			box(out, "RoofSlab", "Block", math.sin(a) * r, C.HIGH + 1.5, C.V + math.cos(a) * r, W + 0.6, 3, C.OUTER - 30, if i % 2 == 0 then "#6f6a53" else "#77715a", "Slate", { lod = "near", solid = true, ry = a })
			box(out, "RoofRim", "Block", math.sin(a) * 30.5, C.HIGH - 0.4, C.V + math.cos(a) * 30.5, 5.6, 1.6, 2, if i % 3 == 0 then GOLD else JADE[i % 3 + 1], "Marble", { lod = "near", ry = a })
		end
		post(out, "RoofSky", 0, C.HIGH + 3.4, C.V, 0.6, 64, "#cfeeff", "Neon", { lod = "near", light = { range = 60, brightness = 2, colour = "#dff4ff" } })
		return out
	end

	-- The lift the car stands on, round the middle of its top.
	function Rooms.coilLift(): Out
		local out: Out = {}
		post(out, "LiftDisc", 0, -1.6, 0, 1.6, 26, DARK, "Slate", { lod = "near", solid = true })
		for j = 0, 23 do
			local a = j / 24 * TAU
			box(out, "LiftRing", "Block", math.sin(a) * 11.6, 0.02, math.cos(a) * 11.6, 2.9, 0.12, 1.6, if j % 4 == 0 then GOLD else JADE[j % 3 + 1], "Marble", { lod = "near", ry = a })
			box(out, "LiftGlow", "Block", math.sin(a) * 9.9, 0.02, math.cos(a) * 9.9, 2.4, 0.1, 0.4, "#54f0a4", "Neon", { lod = "near", ry = a })
		end
		return out
	end
	-- A wall that shuts across the road, round the middle of its foot, its length along u, its carved
	-- face toward -v (whoever's coming).
	function Rooms.coilWall(seed: number): Out
		local out: Out = {}
		local w, h = C.HALF * 2 - 0.6, 25
		box(out, "GateWall", "Block", 0, h / 2, 0, w, h, 3.4, STONE[seed % 4 + 1], "Cobblestone", { lod = "near", solid = true })
		for _, y in { 1.4, h - 1.4 } do
			box(out, "GateBand", "Block", 0, y, 0, w + 0.1, 1.6, 4, GOLD, "Slate", { lod = "near" })
		end
		for _, f in { -1, 1 } do
			for e = -1, 1, 2 do
				box(out, "GateEye", "Egg", e * 6.4, 14.5, f * 1.75, 6, 3.4, 0.7, "#ff9b3d", "Neon", { lod = "near", rz = e * 0.28 })
				box(out, "GatePupil", "Block", e * 6.4, 14.5, f * 2.05, 0.8, 3, 0.4, "#20180c", "SmoothPlastic", { lod = "near" })
			end
			-- (A brow over each eye, a dark mouth behind the teeth, rows of scales.)
			for e = -1, 1, 2 do
				box(out, "GateBrow", "Block", e * 6.6, 17.6, f * 2, 8.4, 1.5, 1.4, JADE[2], "Marble", { lod = "near", rz = e * 0.28 })
			end
			box(out, "GateMouth", "Block", 0, 6.2, f * 1.6, 24.6, 6.6, 0.5, "#2a201d", "Slate", { lod = "near" })
			for _, y in { 2.8, 9.8 } do
				box(out, "GateLip", "Block", 0, y, f * 1.9, 26, 0.9, 0.8, JADE[1], "Marble", { lod = "near" })
			end
			for q = -3, 3 do
				box(out, "GateScale", "Block", q * 3.9, 21, f * 1.75, 2.5, 2.5, 0.6, JADE[(q + 3) % 3 + 1], "Marble", { lod = "near", rz = math.pi / 4 })
			end
			for q = -2, 2 do
				box(out, "GateTooth", "Wedge", q * 4.6, 6.6, f * 1.9, 0.9, 4, 2.4, "#efe6cc", "Marble", { lod = "near", rx = math.pi, ry = math.pi / 2 })
			end
		end
		return out
	end

	return { coil = coil }
end
