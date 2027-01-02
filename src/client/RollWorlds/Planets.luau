--!strict
-- The Astraea Orrery's own place: a road of star-glass through a machine that turns the planets. They
-- come round on brass arms, over the road and under it, each a world of its own, to the sun at the middle
-- of it all. As the ride arrives they fall into line, and the sun opens.

local Kit = require(script.Parent.Kit)
local hex, hash, seg, smooth = Kit.hex, Kit.hash, Kit.seg, Kit.smooth

local BRASS = { "#dca246", "#c58a33", "#efbf6c" }

local function v(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end
local function dir(i: number, k: number): Vector3
	local y = hash(i, k) * 2 - 1
	local a = hash(i, k + 1) * math.pi * 2
	local r = math.sqrt(1 - y * y)
	return Vector3.new(math.cos(a) * r, y, math.sin(a) * r)
end

-- The worlds: their colours, and what each one has.
local WORLDS = {
	{ "#4fa3ff", "#63d07a", "sea" },
	{ "#ff7a4a", "#c9462e", "rock" },
	{ "#f2c98a", "#c98f5a", "bands" },
	{ "#7a5cff", "#b79bff", "ice" },
	{ "#ffe08a", "#e0a84a", "belt" },
	{ "#35d6c8", "#1f8fa0", "bands" },
	{ "#ff8ac4", "#d9559a", "ice" },
}

local function new(b: Kit.Build, run: number): (Kit.Path, (Kit.Moment) -> (), nil)
	local part, low = b.part, b.low
	local AWAY = CFrame.new(0, -950, 0)
	local stop = run - 30
	local path = Kit.path({
		{ long = 120 },
		{ long = 200, turn = 52, climb = 12 },
		{ long = 220, turn = -70, climb = -10, roll = -40 },
		{ long = 240, turn = 46, climb = 8, roll = -180 },
		{ long = math.max(60, stop - 840), turn = -18, climb = -2, roll = -360 },
		{ long = 90, climb = 0, roll = -360 },
		{ long = 220, climb = 0, roll = -360 },
	})

	-- ---- The road: dark glass with the stars in it, on a brass rail cut in degrees ----
	local STEP = 18
	for i = -2, math.floor(stop / STEP) do
		local s = i * STEP + STEP / 2
		local at = path.at(math.max(0, s)) * CFrame.new(0, 0, if s < 0 then -s else 0)
		part("Block", v(42, 1.4, STEP + 0.6), at * CFrame.new(0, -0.7, 0), if i % 2 == 0 then "#1c2a5e" else "#213268", "plastic")
		for j = 1, if low then 2 else 5 do
			local size = 0.35 + 0.5 * hash(i, j + 20)
			part("Block", v(size, 0.08, size), at * CFrame.new((hash(i, j) - 0.5) * 34, 0.03, (hash(i, j + 9) - 0.5) * STEP) * CFrame.Angles(0, math.pi / 4, 0), if j % 3 == 0 then "#ffe2a0" else "#cfe0ff", "neon")
		end
		for side = -1, 1, 2 do
			part("Block", v(2.2, 2, STEP + 0.6), at * CFrame.new(side * 21.2, 0, 0), BRASS[1], "metal")
			b.glows(part("Block", v(0.5, 0.4, STEP + 0.6), at * CFrame.new(side * 19.6, 0.1, 0), "#ffffff", "neon"))
			for z = -6, 6, if low then 12 else 3 do
				part("Block", v(if z == 0 then 3.4 else 1.8, 0.3, 0.5), at * CFrame.new(side * 23.2, 0.7, z), BRASS[3], "metal")
			end
		end
		if i % 4 == 0 then
			-- (A brace of brass ribs under it.)
			for side = -1, 1, 2 do
				part("Block", v(27, 1.6, 2), at * CFrame.new(side * 11, -6, 0) * CFrame.Angles(0, 0, side * 0.44), BRASS[2], "metal")
			end
			part("Cylinder", v(5, 5, 5), at * CFrame.new(0, -12, 0) * CFrame.Angles(0, math.pi / 2, 0), BRASS[3], "metal")
		end
	end

	-- ---- The planets ----
	type Planet = { g: Kit.Group, k: number }
	local function planet(at: CFrame, r: number, k: number)
		local w = WORLDS[(k - 1) % #WORLDS + 1]
		part("Ball", v(2 * r, 2 * r, 2 * r), at, w[1], "plastic")
		if w[3] == "sea" then
			for i = 1, if low then 7 else 15 do
				local way = dir(i + k * 9, 31)
				local size = r * (0.3 + 0.4 * hash(i + k, 33))
				part("Block", v(size, size * 0.8, r * 0.16), at * CFrame.lookAt(way * r * 0.95, way * r * 2) * CFrame.Angles(0, 0, i), w[2], "plastic")
			end
			for i = 1, 6 do
				local way = dir(i + k * 5, 35)
				part("Block", v(r * 0.7, r * 0.12, r * 0.05), at * CFrame.lookAt(way * r * 1.06, way * r * 2), "#ffffff", "plastic", 0.1)
			end
		elseif w[3] == "bands" then
			for i = -3, 3 do
				local y = i * r * 0.26
				local wide = 2 * math.sqrt(math.max(0, r * r - y * y)) * 1.008
				part("Cylinder", v(r * 0.12, wide, wide), at * CFrame.new(0, y, 0) * CFrame.Angles(0, 0, math.pi / 2), if i % 2 == 0 then w[2] else Kit.shade(w[1], 0.35), "plastic")
			end
			part("Ball", v(r * 0.5, r * 0.34, r * 0.5), at * CFrame.new(r * 0.5, -r * 0.3, r * 0.68), "#e0563a", "plastic")
		elseif w[3] == "belt" then
			-- A belt of rocks and ice round it, every piece its own.
			for i = 1, if low then 22 else 54 do
				local a = i * 2 * math.pi / (if low then 22 else 54)
				local far = r * (1.5 + 0.55 * hash(i, 37))
				local size = r * (0.08 + 0.13 * hash(i, 38))
				part(if i % 3 == 0 then "Wedge" else "Block", v(size, size * 0.7, size * 1.2), at * CFrame.Angles(0.3, 0, 0.25) * CFrame.new(math.cos(a) * far, (hash(i, 39) - 0.5) * r * 0.08, math.sin(a) * far) * CFrame.Angles(i, i * 2, 0), if i % 4 == 0 then "#fff3cf" else w[2], "slate")
			end
			for i = -2, 2, 2 do
				local y = i * r * 0.28
				local wide = 2 * math.sqrt(r * r - y * y) * 1.008
				part("Cylinder", v(r * 0.14, wide, wide), at * CFrame.new(0, y, 0) * CFrame.Angles(0, 0, math.pi / 2), w[2], "plastic")
			end
		elseif w[3] == "ice" then
			for i = 1, if low then 9 else 20 do
				local way = dir(i + k * 3, 41)
				Kit.peak(b, at * CFrame.lookAt(way * r * 0.9, way * r * 2) * CFrame.Angles(-math.pi / 2, 0, 0), r * 0.34, r * (0.3 + 0.35 * hash(i, 43)), { w[2], Kit.shade(w[1], 0.25) }, "plastic")
			end
		else
			for i = 1, if low then 8 else 18 do
				local way = dir(i + k * 7, 45)
				local size = r * (0.2 + 0.3 * hash(i, 47))
				local spot = at * CFrame.lookAt(way * r * 0.97, way * r * 2)
				part("Cylinder", v(r * 0.1, size, size), spot * CFrame.Angles(0, math.pi / 2, 0), w[2], "slate")
				part("Cylinder", v(r * 0.12, size * 0.6, size * 0.6), spot * CFrame.Angles(0, math.pi / 2, 0), Kit.shade(w[2], -0.35), "slate")
			end
		end
	end
	-- Along the way: each on its arm from a hub beside the road, coming round as you pass.
	local arms: { { g: Kit.Group, hub: CFrame, s: number, k: number, from: number } } = {}
	local count = math.floor((run - 120) / 116)
	for k = 1, count do
		local s = 110 + (k - 1) * 116
		local side = if k % 2 == 0 then -1 else 1
		local hub = path.flat(s) * CFrame.new(side * 96, -24 + 30 * hash(k, 51), 0)
		part("Cylinder", v(150, 9, 9), hub * CFrame.new(0, -70, 0) * CFrame.Angles(0, 0, math.pi / 2), BRASS[2], "metal")
		Kit.cog(b, hub * CFrame.new(0, -5, 0) * CFrame.Angles(math.pi / 2, 0, 0), 24, 16, 5, BRASS[1], BRASS[2])
		part("Ball", v(17, 17, 17), hub, BRASS[3], "metal")
		local r = 17 + 13 * hash(k, 52)
		local long = 54 + 8 * hash(k, 53)
		table.insert(arms, { hub = hub, s = s, k = k, from = if side > 0 then math.pi else 0, g = b.group(hub, function()
			part("Cylinder", v(long, 3, 3), hub * CFrame.new(long / 2, 0, 0), BRASS[1], "metal")
			part("Block", v(3, 24, 3), hub * CFrame.new(long, 12, 0), BRASS[2], "metal")
			part("Cylinder", v(3, 9, 9), hub * CFrame.new(long, 24, 0) * CFrame.Angles(0, 0, math.pi / 2), BRASS[3], "metal")
			planet(hub * CFrame.new(long, 25 + r, 0), r, k)
			-- (The other end: a counterweight and a small moon.)
			part("Cylinder", v(34, 2.4, 2.4), hub * CFrame.new(-17, 0, 0), BRASS[1], "metal")
			part("Ball", v(12, 12, 12), hub * CFrame.new(-36, 0, 0), "#d9dcf0", "slate")
		end) })
	end

	-- ---- The sun at the middle: a cage of brass leaves, and what's in it ----
	local last = path.flat(run)
	local sun = last * CFrame.new(0, 34, -430)
	local R = 120
	local leaves: { { g: Kit.Group, k: number, ring: number, n: number } } = {}
	for ring = 1, 3 do
		local n = if ring == 2 then 12 else 8
		for i = 1, n do
			table.insert(leaves, { k = i, ring = ring, n = n, g = b.group(CFrame.identity, function()
				local wide = 2 * R * math.cos((ring - 2) * 0.85) * math.tan(math.pi / n) * 1.02
				part("Block", v(wide, R * 0.86, 5), CFrame.identity, BRASS[(i + ring) % 2 + 1], "metal")
				part("Block", v(wide * 0.72, R * 0.66, 6), CFrame.identity, BRASS[3], "metal")
				part("Block", v(wide * 0.5, R * 0.46, 6.6), CFrame.identity, "#203066", "plastic")
				part("Block", v(wide * 0.2, wide * 0.2, 7.4), CFrame.Angles(0, 0, math.pi / 4), "#ffe2a0", "neon")
			end) })
		end
	end
	local core = part("Ball", v(R * 1.7, R * 1.7, R * 1.7), sun, "#ffcf5a", "neon")
	local _ = core
	local flares: { { g: Kit.Group, k: number, way: Vector3 } } = {}
	for i = 1, if low then 14 else 30 do
		table.insert(flares, { k = i, way = dir(i, 61), g = b.group(CFrame.identity, function()
			local w = 26 + 20 * hash(i, 63)
			Kit.peak(b, CFrame.identity, w, 70 + 90 * hash(i, 64), { "#ffb23a", "#ff8a2a", "#ffd76a" }, "neon")
		end) })
	end
	local shine = b.puff("glow", sun * CFrame.new(0, 0, 130), 900, 900, hex("#ffbf5a"), 0.5)
	-- The great planets that fall into line with it.
	local line: { { g: Kit.Group, k: number, x: number, y: number, z: number } } = {}
	for k = 1, 6 do
		local side = if k % 2 == 0 then -1 else 1
		local rank = (k + 1) // 2
		local r = ({ 44, 50, 36, 32, 58, 62 })[k]
		table.insert(line, { k = k, x = side * (110 + 118 * rank), y = 34 + 16 * (rank - 1), z = -400 - 70 * rank, g = b.group(CFrame.identity, function()
			planet(CFrame.identity, r, k)
			part("Cylinder", v(300, 5, 5), CFrame.new(0, -150 - r * 0.9, 0) * CFrame.Angles(0, 0, math.pi / 2), BRASS[2], "metal")
			part("Cylinder", v(4, r * 0.9, r * 0.9), CFrame.new(0, -r * 0.94, 0) * CFrame.Angles(0, 0, math.pi / 2), BRASS[3], "metal")
		end) })
	end
	-- (Two great wheels of the machine behind it all.)
	local wheels: { { g: Kit.Group, home: CFrame, rate: number } } = {}
	for e = -1, 1, 2 do
		local home = last * CFrame.new(e * 300, -20, -760) * CFrame.Angles(0, -e * 0.3, 0)
		table.insert(wheels, { home = home, rate = e, g = b.group(home, function()
			Kit.cog(b, home, 250, if low then 24 else 36, 26, BRASS[2], "#8a5f2c")
		end) })
	end

	-- ---- The sky: stars, star-cloud, the constellations drawn in gold ----
	local stars: { { p: BasePart, off: Vector3 } } = {}
	for i = 1, if low then 70 else 140 do
		local size = 1.6 + 3.6 * hash(i, 71) ^ 3
		table.insert(stars, { off = dir(i, 72) * (860 + 120 * hash(i, 74)), p = part("Block", v(size, size, size), AWAY, if i % 5 == 0 then "#ffe2a0" else "#dfe8ff", "neon") })
	end
	local clouds: { { q: Kit.Picture, off: Vector3 } } = {}
	for i = 1, if low then 8 else 14 do
		local a = i * 2.4
		table.insert(clouds, { off = Vector3.new(math.cos(a) * 640, (hash(i, 75) - 0.5) * 640, math.sin(a) * 640), q = b.puff(if i % 2 == 0 then "nebula" else "stormpuff", AWAY, 700, 480, hex(({ "#2f6bff", "#14b8b0", "#7a4dff", "#2450c0" })[i % 4 + 1]), 0.62) })
	end
	local signs: { { g: Kit.Group, off: CFrame } } = {}
	for k = 1, if low then 4 else 8 do
		local a = k * 0.8 - 0.3
		table.insert(signs, { off = CFrame.Angles(0, a, 0) * CFrame.new(0, 190 + 170 * hash(k, 76), -760), g = b.group(CFrame.identity, function()
			local was: Vector3? = nil
			for j = 1, 6 do
				local p = Vector3.new((j - 3.5) * 42 + 20 * (hash(k, 80 + j) - 0.5), (hash(k, 90 + j) - 0.5) * 130, 0)
				part("Block", v(8, 8, 8), CFrame.new(p) * CFrame.Angles(0.6, 0.6, math.pi / 4), "#fff0c0", "neon")
				if was then
					part("Block", v(1.3, 1.3, (p - was).Magnitude - 12), CFrame.lookAt((p + was) / 2, p), "#e0b45a", "neon", 0.3)
				end
				was = p
			end
		end) })
	end
	local dust: { BasePart } = {}
	for i = 1, if low then 50 else 120 do
		dust[i] = part("Block", v(0.4, 0.4, 2.2), AWAY, if i % 3 == 0 then "#ffe2a0" else "#bcd0ff", "neon")
	end

	local function pose(m: Kit.Moment)
		local t, d, since, u = m.t, m.d, m.since, m.u
		for _, q in arms do
			local gap = q.s - d
			if gap > -120 and (gap < 330 or gap < 640 and m.due(q.k)) then
				-- (Swinging round to hang over the road as you go by it.)
				local a = q.from + (gap / 150) * (if q.k % 2 == 0 then 1 else -1)
				m.carry(q.g, q.hub * CFrame.Angles(0, a, 0))
			end
		end
		-- The cage: its leaves turn against one another, then open like a flower.
		local a = math.max(0, since)
		local open = 1 - math.exp(-a * 1.9)
		for i, q in leaves do
			if since < 1.8 and (u > 0.45 or t < 0.1) or m.due(i) and u > 0.45 then
				local lat = (q.ring - 2) * 0.85
				local round = (q.k + (if q.ring == 2 then 0.5 else 0)) * 2 * math.pi / q.n + t * (if q.ring == 2 then 0.5 else -0.4) * (1 - open)
				local out = R * (1 + open * (0.75 + 0.2 * q.ring)) + math.sin(t * 44 + i) * 1.2 * seg(u, 0.85, 1) * (1 - open)
				local on = CFrame.Angles(0, round, 0) * CFrame.Angles(-lat, 0, 0) * CFrame.new(0, 0, out)
				-- (Open, it lies back and out like a flower, clear of the car in front.)
				local p = on.Position
				local flat = Vector3.new(p.X, p.Y, 0)
				local away = if flat.Magnitude > 4 then flat.Unit else Vector3.yAxis
				m.carry(q.g, sun * CFrame.new(p:Lerp(away * R * (1.55 + 0.5 * (q.k % 2)) - Vector3.zAxis * 30, open)) * on.Rotation * CFrame.Angles(open * 1.25 * (if q.ring == 1 then -1 else 1), 0, open * 0.5))
			end
		end
		for i, q in flares do
			if since < 1.5 or m.due(i) then
				local reach = R * (0.3 + 0.48 * open) * (1 + 0.06 * math.sin(t * 5 + q.k))
				m.carry(q.g, sun * CFrame.Angles(0, t * 0.15, 0) * CFrame.lookAt(q.way * reach, q.way * 400) * CFrame.Angles(-math.pi / 2, 0, 0))
			end
		end
		shine.img.ImageTransparency = 0.7 - 0.2 * u + 0.34 * open
		for i, q in line do
			if u > 0.35 and (since < 1.6 or m.due(i)) then
				-- (Round and round, and into place as you get there.)
				local k = 1 - smooth(seg(u, 0.4, 1.0))
				m.carry(q.g, last * CFrame.new(0, 0, q.z) * CFrame.Angles(0, k * (2.4 + q.k * 0.5), 0) * CFrame.new(q.x, q.y + 60 * k * math.sin(q.k), 0) * CFrame.Angles(0.2, t * 0.25 * (if i % 2 == 0 then 1 else -1), 0))
			elseif u <= 0.35 then
				m.carry(q.g, AWAY)
			end
		end
		for i, q in wheels do
			if m.due(i) then
				m.carry(q.g, q.home * CFrame.Angles(0, 0, q.rate * t * 0.12))
			end
		end
		local eye = m.cam.Position
		for i, q in stars do
			if m.due(i) then
				m.move(q.p, CFrame.new(eye + q.off))
			end
		end
		for _, q in clouds do
			m.move(q.q.part, CFrame.new(eye + q.off))
		end
		for _, q in signs do
			m.carry(q.g, CFrame.new(eye) * last.Rotation * q.off)
		end
		for i, p in dust do
			if m.due(i) then
				m.move(p, CFrame.new(Kit.air(i, eye, t, Vector3.zero, Vector3.new(130, 100, 240), 10)) * m.cam.Rotation)
			end
		end
	end
	return path, pose, nil
end

return {
	time = 5.5,
	speed = { 72, 425 },
	fov = { 66, 104 },
	height = 8,
	shake = 1.5,
	look = {
		ambient = hex("#b9bfe0"),
		brightness = 1,
		exposure = 0.1,
		bloom = 0.65,
		threshold = 1.25,
		saturation = 0.15,
		contrast = 0.16,
		fog = hex("#0b1440"),
		fogStart = 460,
		fogEnd = 1700,
	},
	new = new,
} :: Kit.Set
