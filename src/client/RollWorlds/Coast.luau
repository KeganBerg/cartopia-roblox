--!strict
-- The Lucky Roll's second place (1 in 100 and up): flat out through a long road tunnel under the
-- mountain, the daylight at its end coming up fast, and out over the edge of the cliff into a sunset
-- on the sea.

local Kit = require(script.Parent.Kit)
local hex, hash, seg, smooth = Kit.hex, Kit.hash, Kit.seg, Kit.smooth

local ROUND = 31 -- the tunnel's radius
local ROCK = { "#8a5a66", "#9c6a68", "#7a5068" }
local LINES = { "#ffcf7a", "#ff9f7a", "#ff7a9c" }

local function v(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

local function new(b: Kit.Build, run: number): (Kit.Path, (Kit.Moment) -> (), (number) -> number)
	local part = b.part
	local mouth = run - 34 -- where the tunnel ends
	local path = Kit.path({
		{ long = 60 },
		{ long = 130, turn = -26, climb = -3 },
		{ long = 140, turn = 34, climb = 2 },
		{ long = mouth - 330, turn = -8, climb = 0 },
		{ long = 160, climb = 0 },
	})
	Kit.road(b, path, -30, mouth + 24, 46, "#4b4658", "#ffcf4a")

	-- ── The tunnel: tiled below, bare concrete over that, lamps in two lines all the way ──
	local STEP = 16
	for i = -2, math.floor(mouth / STEP) - 1 do
		local s = i * STEP + STEP / 2
		local at = path.road(math.max(0, s)) * CFrame.new(0, 4, if s < 0 then -s else 0)
		for j = 0, 8 do
			local a = math.rad(-14 + j * 26)
			local tiled = j == 0 or j == 8 or j == 1 or j == 7
			local wall = at * CFrame.Angles(0, 0, a) * CFrame.new(ROUND, 0, 0)
			part("Block", v(3, 15, STEP + 1), wall, if tiled then (if i % 2 == 0 then "#e2c9c4" else "#d9beba") else (if (i + j) % 2 == 0 then "#6f6079" else "#695b73"), if tiled then "plastic" else "concrete")
			if j == 1 or j == 7 then
				-- (A stripe along the top of the tiles, in the colour the roll has got to.)
				b.glows(part("Block", v(0.4, 0.9, STEP + 1), wall * CFrame.new(-1.7, if j == 1 then 5.6 else -5.6, 0), "#ffffff", "neon"))
			end
		end
		for side = -1, 1, 2 do
			part("Block", v(7, 2.4, STEP + 1), at * CFrame.new(side * 27, -4, 0), "#8a7a8c", "concrete")
			part("Block", v(0.6, 0.8, STEP + 1), at * CFrame.new(side * 23.6, -2.6, 0), "#ffcf4a", "plastic")
			-- (Lamps, long enough to run into one another as they go by.)
			part("Block", v(2.4, 0.6, STEP - 3), at * CFrame.new(side * 11, ROUND - 5.2, 0) * CFrame.Angles(0, 0, -side * 0.38), "#ffe6b0", "neon")
			part("Block", v(3.4, 1, STEP + 1), at * CFrame.new(side * 11.2, ROUND - 4.5, 0) * CFrame.Angles(0, 0, -side * 0.38), "#3d3548", "metal")
			-- Pipes and cable along the wall.
			for y = 0, 1 do
				part("Block", v(0.8, 0.8, STEP + 1), at * CFrame.new(side * (ROUND - 4 - y), 15.5 + y * 2.2, 0), if y == 0 then "#c05a4c" else "#4d4860", "metal")
			end
			b.pool("glow", at * CFrame.new(side * 11, -3.7, 0), 20, STEP * 1.5, hex("#ffd59a"), 0.62)
		end
	end
	for i = 1, math.floor((mouth - 30) / 58) do
		-- The great fans, two by two under the roof.
		local at = path.road(i * 58) * CFrame.new(0, 26, 0)
		for side = -1, 1, 2 do
			local fan = at * CFrame.new(side * 4.6, 0, 0) * CFrame.Angles(0, math.pi / 2, 0)
			part("Cylinder", v(15, 6.4, 6.4), fan, "#b9b0c4", "metal")
			part("Cylinder", v(15.4, 5, 5), fan, "#2c2638", "plastic")
			part("Cylinder", v(1.2, 7, 7), fan * CFrame.new(-6, 0, 0), "#ffcf4a", "plastic")
			part("Cylinder", v(1.2, 7, 7), fan * CFrame.new(6, 0, 0), "#ffcf4a", "plastic")
			part("Block", v(0.6, 6, 0.6), at * CFrame.new(side * 4.6, 5, 4), "#3d3548", "metal")
			part("Block", v(0.6, 6, 0.6), at * CFrame.new(side * 4.6, 5, -4), "#3d3548", "metal")
		end
		-- And a way out on foot, its sign lit.
		local side = if i % 2 == 0 then 1 else -1
		local door = path.road(i * 58 + 26) * CFrame.new(side * 29.4, 0, 0)
		part("Block", v(2, 12, 8), door * CFrame.new(0, 7, 0), "#3b8f6a", "metal")
		part("Block", v(2.4, 10, 0.5), door * CFrame.new(-side * 0.1, 6.4, 0), "#2a6b50", "metal")
		part("Block", v(1.2, 0.8, 2), door * CFrame.new(-side * 1, 6, 2), "#e2e6f4", "metal")
		local sign = part("Block", v(0.8, 4.4, 9), door * CFrame.new(-side * 2, 16, 0) * CFrame.Angles(0, 0, side * 0.12), "#1f7a55", "neon")
		b.words(sign, "EXIT", "#ffffff", if side > 0 then Enum.NormalId.Left else Enum.NormalId.Right)
	end
	for i, s in { 96, 232 } do
		local at = path.road(s)
		local board = part("Block", v(15, 4.6, 0.8), at * CFrame.new(if i == 1 then -16 else 16, 17.6, 0), "#12386b", "plastic")
		b.words(board, ({ "SEA VIEW", "SLOW DOWN" })[i], if i == 1 then "#ffffff" else "#ffcf4a", Enum.NormalId.Back)
		b.glows(part("Block", v(15.4, 0.5, 1), at * CFrame.new(if i == 1 then -16 else 16, 15.1, 0), "#ffffff", "neon"))
	end

	-- ── Traffic in it ──
	local moving: { { from: number, lane: number, speed: number, car: Kit.Group } } = {}
	local function lorry(s: number): Kit.Group
		local at = path.road(s)
		return b.group(at, function()
			part("Block", v(10, 12, 30), at * CFrame.new(0, 9, 3), "#e4574f", "metal")
			part("Block", v(10.3, 3, 30.2), at * CFrame.new(0, 8, 3), "#ffe2c4", "plastic")
			for x = -4, 4, 8 do
				part("Block", v(0.7, 12, 0.5), at * CFrame.new(x, 9, 18.2), "#b8433e", "metal")
				part("Block", v(1.8, 1, 0.5), at * CFrame.new(x, 2.6, 18.4), "#ff4040", "neon")
			end
			part("Block", v(0.4, 11, 0.6), at * CFrame.new(0, 9, 18.2), "#8a2f30", "metal")
			part("Block", v(9.4, 9, 8), at * CFrame.new(0, 7, -17), "#3f7fd0", "metal")
			part("Block", v(8.6, 3.2, 8.3), at * CFrame.new(0, 9, -17), "#bfe3ff", "neon")
			part("Block", v(9, 1.6, 42), at * CFrame.new(0, 2.4, -2), "#2c2638", "metal")
			for _, z in { 14, 9, -4, -17 } do
				for x = -4.4, 4.4, 8.8 do
					part("Cylinder", v(1.6, 3.8, 3.8), at * CFrame.new(x, 1.9, z), "#23202c", "plastic")
					part("Cylinder", v(1.7, 1.8, 1.8), at * CFrame.new(x, 1.9, z), "#b9b0c4", "metal")
				end
			end
		end)
	end
	table.insert(moving, { from = 120, lane = 11.5, speed = 46, car = lorry(120) })
	for _, c in { { 84, -10, 52, "gullwing" }, { 190, -11, 66, "vette" }, { 236, 10, 60, "kitsune" } } do
		local g = b.car(c[4] :: string, path.road(c[1] :: number))
		if g then
			table.insert(moving, { from = c[1] :: number, lane = c[2] :: number, speed = c[3] :: number, car = g })
		end
	end

	-- ── Out: the mouth in its cliff, and the road off along it (you go straight on) ──
	local edge = path.flat(mouth)
	for j = 0, 10 do
		local a = math.rad(-10 + j * 20)
		part("Block", v(7, 12.6, 6), edge * CFrame.new(0, 4, 0) * CFrame.Angles(0, 0, a) * CFrame.new(ROUND + 3, 0, 0), if j % 2 == 0 then "#d9b3a4" else "#c79c92", "concrete")
	end
	for i = 1, 7 do
		local at = edge * CFrame.new(-20 - i * 15, 0, -26 - i * 3 - i * i * 0.8) * CFrame.Angles(0, math.rad(74 - i * 3), 0)
		part("Block", v(30, 2, 17), at * CFrame.new(0, -1, 0), "#4b4658", "plastic")
		part("Block", v(1, 3, 17), at * CFrame.new(-14, 1.4, 0), "#efe3f0", "metal")
	end
	-- (Rail, broken through where the road used to go on.)
	for i = -4, 4 do
		if math.abs(i) > 1 then
			part("Block", v(7, 1.4, 0.7), edge * CFrame.new(i * 7, 3, -23.4), "#efe3f0", "metal")
			part("Block", v(1, 4, 1), edge * CFrame.new(i * 7, 1.4, -23), "#8a7a8c", "metal")
		end
	end
	for e = -1, 1, 2 do
		part("Block", v(8, 1.4, 0.7), edge * CFrame.new(e * 11, 3.4, -27) * CFrame.Angles(0.1, e * 1.1, e * 0.3), "#efe3f0", "metal")
	end
	part("Block", v(110, 90, 40), edge * CFrame.new(0, -47, -4), ROCK[1], "slate")

	local SEA = -96
	local sea = edge * CFrame.new(0, SEA, -900)
	part("Block", v(2040, 2, 2000), sea, "#6b4d92", "plastic").Reflectance = 0.12
	-- Headlands down both sides, further and paler, with surf at their feet.
	for i = 1, 14 do
		local side = if i % 2 == 0 then 1 else -1
		local far = 70 + 74 * ((i + 1) // 2)
		local x = side * (210 + 46 * ((i + 1) // 2) + 60 * hash(i, 11))
		local tall = 210 - 10 * ((i + 1) // 2) + 70 * hash(i, 12)
		local color = "#" .. hex(ROCK[i % 3 + 1]):Lerp(hex("#ff9a7a"), 0.05 * ((i + 1) // 2)):ToHex()
		local foot = edge * CFrame.new(x, SEA, -far)
		Kit.crag(b, foot * CFrame.new(0, -8, 0), 150, tall, color, i, "#5f8a5c")
		Kit.crag(b, foot * CFrame.new(-side * 74, -8, 20), 84, tall * 0.56, Kit.shade(color, -0.08), i + 40, "#6d9a62")
		for j = 1, if b.low then 2 else 5 do
			Kit.fir(b, foot * CFrame.new((hash(i, 14 + j) - 0.5) * 60, tall * 0.96 - 8, (hash(i, 20 + j) - 0.5) * 50), 22 + 14 * hash(i, 26 + j), "#4a7a5c", j)
		end
		for j = 1, 4 do
			part("Block", v(46 + 20 * hash(i, j), 1, 5), foot * CFrame.new(-side * (30 + j * 14), 1.4, 30 + 16 * j) * CFrame.Angles(0, side * (0.5 + 0.25 * j), 0), "#ffe6ee", "plastic")
		end
	end
	-- Rocks standing in the sea, one of them with a hole right through it.
	for i, q in { { -120, -330, 92 }, { -78, -430, 60 }, { 150, -390, 110 }, { 196, -300, 58 }, { -210, -520, 130 } } do
		local foot = edge * CFrame.new(q[1], SEA, q[2])
		Kit.crag(b, foot * CFrame.new(0, -6, 0), q[3] * 0.52, q[3], ROCK[i % 3 + 1], i + 70, "#5f8a5c")
		for j = 0, 4 do
			local a = j * 1.26 + i
			part("Block", v(q[3] * 0.4, 1, 5), foot * CFrame.new(math.cos(a) * q[3] * 0.33, 1.4, math.sin(a) * q[3] * 0.33) * CFrame.Angles(0, -a + math.pi / 2, 0), "#ffe6ee", "plastic")
		end
	end
	local arch = edge * CFrame.new(58, SEA, -560)
	for e = -1, 1, 2 do
		Kit.crag(b, arch * CFrame.new(e * 50, -6, 0), 50, 104, ROCK[2], e + 90)
	end
	Kit.rock(b, arch * CFrame.new(0, 100, 0), v(124, 36, 42), ROCK[2], 93)
	part("Block", v(110, 5, 38), arch * CFrame.new(0, 121, 0), "#5f8a5c", "plastic")
	-- The lighthouse, its lamp going round.
	local light = edge * CFrame.new(-150, SEA, -250)
	Kit.crag(b, light * CFrame.new(0, -8, 0), 84, 56, ROCK[3], 95, "#6d9a62")
	for j = 0, 5 do
		local w = 23 - j * 1.7
		for e = 0, 1 do
			part("Block", v(w, 13, w * 0.42), light * CFrame.new(0, 54 + j * 13, 0) * CFrame.Angles(0, e * math.pi / 2, 0), if j % 2 == 0 then "#fff2f4" else "#e0484f", "plastic")
			part("Block", v(w, 13, w * 0.42), light * CFrame.new(0, 54 + j * 13, 0) * CFrame.Angles(0, math.pi / 4 + e * math.pi / 2, 0), if j % 2 == 0 then "#fff2f4" else "#e0484f", "plastic")
		end
	end
	part("Cylinder", v(1.6, 22, 22), light * CFrame.new(0, 127, 0) * CFrame.Angles(0, 0, math.pi / 2), "#4b4658", "metal")
	part("Block", v(9, 10, 9), light * CFrame.new(0, 133, 0), "#ffe9a8", "neon")
	Kit.peak(b, light * CFrame.new(0, 138, 0), 15, 10, { "#e0484f", "#b83a42" }, "plastic")
	local ray = b.group(light * CFrame.new(0, 133, 0), function()
		for e = 0, 1 do
			local out = light * CFrame.new(0, 133, 0) * CFrame.Angles(0, e * math.pi, 0)
			for j = 0, 3 do
				part("Block", v(5 + j * 7, 4 + j * 5, 60), out * CFrame.new(0, 0, -34 - j * 60), "#fff0b8", "neon", 0.72 + j * 0.07)
			end
		end
	end)

	-- The sun going down into it, and its road across the water.
	local sun = edge * CFrame.new(0, 60, -1180)
	part("Ball", v(430, 430, 430), sun, "#fff0a8", "neon")
	b.puff("glow", sun * CFrame.new(0, 0, 240), 1500, 1500, hex("#ffd06a"), 0.2)
	b.puff("glow", sun * CFrame.new(0, 580, 200), 2200, 760, hex("#8a50c8"), 0.3)
	b.puff("glow", sun * CFrame.new(0, 60, 160), 2300, 380, hex("#ff5f8c"), 0.3)
	b.pool("glow", edge * CFrame.new(0, SEA + 1.4, -560), 190, 900, hex("#ffd98a"), 0.1)
	b.pool("glow", edge * CFrame.new(0, SEA + 1.6, -640), 620, 900, hex("#ff8f7a"), 0.4)
	local clouds: { { p: Kit.Picture, at: CFrame } } = {}
	for i = 1, if b.low then 8 else 14 do
		local at = edge * CFrame.new((i - 7.5) * 130, 70 + 210 * hash(i, 31), -960 + 50 * hash(i, 32))
		table.insert(clouds, { at = at, p = b.puff("stormpuff", at, 330 + 200 * hash(i, 33), 60 + 60 * hash(i, 34), hex(({ "#ffb08a", "#ff8fa8", "#c987d8" })[i % 3 + 1]), 0.25) })
	end
	local glints: { { p: BasePart, at: CFrame, k: number } } = {}
	for i = 1, if b.low then 60 else 150 do
		local z = 170 + 640 * hash(i, 41) ^ 1.3
		local wide = if i % 3 == 0 then 1.5 else 0.22
		local at = edge * CFrame.new((hash(i, 42) - 0.5) * (120 + z) * wide, SEA + 1, -z)
		table.insert(glints, { at = at, k = i, p = part("Block", v(6 + 14 * hash(i, 43), 0.6, 0.5 + z * 0.003), at, LINES[i % 3 + 1], "neon", 0.2) })
	end
	-- Boats out on it.
	local boats: { { at: CFrame, g: Kit.Group, way: number, k: number } } = {}
	for i, q in { { -52, -300, 1, "#ff5f7a" }, { 96, -250, -1, "#ffd23f" }, { 24, -420, -1, "#46c8f0" }, { -170, -400, 1, "#ffffff" } } do
		local at = edge * CFrame.new(q[1] :: number, SEA + 1, q[2] :: number)
		local way = q[3] :: number
		table.insert(boats, { at = at, way = way, k = i, g = b.group(at, function()
			part("Block", v(22, 4, 7), at * CFrame.new(0, 1.6, 0), "#fff2f4", "plastic")
			part("Wedge", v(7, 4, 8), at * CFrame.new(way * 15, 1.6, 0) * CFrame.Angles(0, -way * math.pi / 2, 0) * CFrame.Angles(0, 0, math.pi), "#fff2f4", "plastic")
			part("Block", v(22.2, 0.9, 7.2), at * CFrame.new(0, 3, 0), "#e0484f", "plastic")
			part("Block", v(0.7, 38, 0.7), at * CFrame.new(way * 3, 21, 0), "#8a6a5c", "plastic")
			part("Wedge", v(0.4, 31, 15), at * CFrame.new(-way * 5.4, 21, 0) * CFrame.Angles(0, way * math.pi / 2, 0), q[4] :: string, "plastic")
			part("Wedge", v(0.4, 25, 9), at * CFrame.new(way * 8.4, 18, 0) * CFrame.Angles(0, -way * math.pi / 2, 0), "#fff2f4", "plastic")
		end) })
	end
	-- Gulls: a body and two wings that beat.
	local gulls: { { body: BasePart, wings: { BasePart }, k: number } } = {}
	for i = 1, if b.low then 6 else 13 do
		local nowhere = CFrame.new(0, -900, 0)
		gulls[i] = { k = i, body = part("Block", v(1, 0.9, 3.6), nowhere, "#fff2f4", "plastic"), wings = {
			part("Block", v(4.6, 0.25, 1.5), nowhere, "#ffffff", "plastic"),
			part("Block", v(4.6, 0.25, 1.5), nowhere, "#ffffff", "plastic"),
		} }
	end

	local AWAY = CFrame.new(0, -900, 0)
	local function pose(m: Kit.Moment)
		for _, c in moving do
			local s = c.from + c.speed * math.max(-1, m.t)
			m.carry(c.car, if s < mouth - 10 and m.since < 0 then path.road(s) * CFrame.new(c.lane, 0, 0) else AWAY)
		end
		m.carry(ray, light * CFrame.new(0, 133, 0) * CFrame.Angles(0, m.t * 0.9, 0))
		for _, q in glints do
			if not (m.due(q.k)) then
				continue
			end
			m.move(q.p, q.at * CFrame.new(3 * math.sin(m.t * 0.7 + q.k), 0.7 * math.sin(m.t * (1.1 + 0.9 * hash(q.k, 44)) + q.k * 2.4), 0))
		end
		for _, q in boats do
			m.carry(q.g, q.at * CFrame.new(q.way * 5 * m.t, math.sin(m.t * 1.1 + q.k), 0) * CFrame.Angles(0.03 * math.sin(m.t + q.k), 0, 0.05 * math.sin(m.t * 0.8 + q.k)))
		end
		for i, q in clouds do
			if not (m.due(i)) then
				continue
			end
			m.move(q.p.part, q.at * CFrame.new(m.t * (2 + 2 * hash(i, 35)), 0, 0))
		end
		-- (They go up off the cliff as you come out.)
		local a = math.max(0, m.since + 0.3)
		for _, q in gulls do
			local k = q.k
			local side = if k % 2 == 0 then 1 else -1
			local at = edge * CFrame.new(side * (26 + 12 * hash(k, 51) + a * (9 + 8 * hash(k, 52))), -14 + 30 * hash(k, 53) + a * 7 * hash(k, 54), -90 - 90 * hash(k, 55) - a * 22) * CFrame.Angles(0.15, -side * (0.5 + 0.2 * math.sin(m.t * 0.6 + k)), side * -0.2)
			m.move(q.body, at)
			local beat = 0.6 * math.sin(m.t * (7 + 2 * hash(k, 56)) + k)
			for e, w in q.wings do
				local e2 = if e == 1 then -1 else 1
				m.move(w, at * CFrame.Angles(0, 0, e2 * beat) * CFrame.new(e2 * 2.5, 0.2, 0))
			end
		end
	end
	local function sway(d: number): number
		local x = 0
		for _, q in { { 118, 7 }, { 200, -9 }, { 290, 7 } } do
			x += q[2] * math.exp(-((d - q[1]) / 34) ^ 2)
		end
		return x * (1 - smooth(seg(d, mouth - 70, mouth - 10)))
	end
	return path, pose, sway
end

return {
	time = 2.7,
	speed = { 70, 310 },
	fov = { 66, 98 },
	height = 7,
	shake = 1.1,
	look = {
		ambient = hex("#c8aeb8"),
		brightness = 0.8,
		exposure = 0.1,
		bloom = 0.7,
		threshold = 1.35,
		saturation = 0.14,
		contrast = 0.14,
		fog = hex("#ff9a78"),
		fogStart = 200,
		fogEnd = 1900,
	},
	new = new,
} :: Kit.Set
