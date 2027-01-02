--!strict
-- The Corvane Cathedral's own place: flat out down the nave of a cathedral with no end to it, between
-- windows of burning colour, under ribs of stone and swinging lanterns, at a rose window as big as the
-- moon. The bells go, and the car goes through it.

local Kit = require(script.Parent.Kit)
local hex, hash, seg, smooth = Kit.hex, Kit.hash, Kit.seg, Kit.smooth

local STONE = { "#575273", "#4b4666", "#646085" }
local GLASS = { "#ff4d6d", "#3f8bff", "#ffc23d", "#8a4dff", "#2fd6a0", "#ff7a2f" }
local LEAD_ = "#17142a"
local BAY = 62

local function v(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

local function new(b: Kit.Build, run: number): (Kit.Path, (Kit.Moment) -> (), nil)
	local part, low = b.part, b.low
	local AWAY = CFrame.new(0, -900, 0)
	local stop = run - 20
	local path = Kit.path({
		{ long = 130 },
		{ long = 220, turn = 30, climb = 3 },
		{ long = 240, turn = -48, climb = -4 },
		{ long = 220, turn = 26, climb = 2 },
		{ long = math.max(60, stop - 810), turn = -8, climb = 0 },
		{ long = 300, climb = 0 },
	})
	local TAPER = 46 -- where the walls stand
	local WALL = 74 -- how high before the vault

	-- ---- The floor: chequered stone, a long carpet, light from the windows lying on it ----
	local STEP = 15.5
	for i = -2, math.floor(stop / STEP) do
		local s = i * STEP + STEP / 2
		local at = path.at(math.max(0, s)) * CFrame.new(0, 0, if s < 0 then -s else 0)
		part("Block", v(96, 2, STEP + 0.8), at * CFrame.new(0, -1, 0), STONE[2], "plastic")
		for j = 0, 3 do
			part("Block", v(10.6, 0.12, STEP - 0.9), at * CFrame.new((j - 1.5) * 21.8 + (if i % 2 == 0 then 5.5 else -5.5), 0.02, 0), "#6e6992", "plastic")
		end
		part("Block", v(20, 0.16, STEP + 0.8), at * CFrame.new(0, 0.06, 0), "#8c1f43", "plastic")
		for side = -1, 1, 2 do
			part("Block", v(1.1, 0.2, STEP + 0.8), at * CFrame.new(side * 9, 0.08, 0), "#f2b944", "metal")
			b.glows(part("Block", v(0.4, 0.24, STEP + 0.8), at * CFrame.new(side * 10.4, 0.08, 0), "#ffffff", "neon"))
			if not low or i % 2 == 0 then
				-- (A candle stand at the carpet's edge: three flames on an iron stem.)
				local foot = at * CFrame.new(side * 23, 0, 0)
				part("Block", v(0.7, 7, 0.7), foot * CFrame.new(0, 3.5, 0), "#2a2638", "metal")
				part("Block", v(5.4, 0.5, 0.9), foot * CFrame.new(0, 7, 0), "#d9a23a", "metal")
				for x = -2.2, 2.2, 2.2 do
					part("Cylinder", v(2.2, 0.8, 0.8), foot * CFrame.new(x, 8.3, 0) * CFrame.Angles(0, 0, math.pi / 2), "#efe6f2", "plastic")
					part("Wedge", v(0.5, 1.5, 0.6), foot * CFrame.new(x, 10, 0), "#ffcf6a", "neon")
				end
			end
		end
	end

	-- ---- The bays: clustered piers, pointed ribs over the road, a tall window each side ----
	local function window(at: CFrame, w: number, h: number, k: number)
		-- Panes in lead, pointed at the top, a picture of sorts in every one: a lozenge in a border.
		local cols, rows = 3, if low then 4 else 6
		local pw, ph = w / cols, h / rows
		part("Block", v(w + 2, h + 1, 0.8), at * CFrame.new(0, h / 2, -0.8), LEAD_, "metal")
		for c = 1, cols do
			for r = 1, rows do
				local color = GLASS[(k + c * 2 + r * (if c == 2 then 1 else 3)) % #GLASS + 1]
				local home = at * CFrame.new((c - 2) * pw, (r - 0.5) * ph, 0)
				part("Block", v(pw - 0.9, ph - 0.9, 0.5), home, Kit.shade(color, -0.25), "neon")
				if not low then
					part("Block", v(pw * 0.46, pw * 0.46, 0.6), home * CFrame.new(0, 0, 0.1) * CFrame.Angles(0, 0, math.pi / 4), Kit.shade(GLASS[(k + c + r * 2) % #GLASS + 1], 0.2), "neon")
				end
			end
		end
		for side = -1, 1, 2 do
			part("Wedge", v(0.6, w * 0.8, w / 2 - 0.4), at * CFrame.new(side * w / 4, h + w * 0.4, 0) * CFrame.Angles(0, -side * math.pi / 2, 0), Kit.shade(GLASS[k % #GLASS + 1], -0.15), "neon")
			part("Block", v(1.8, w * 0.97, 2), at * CFrame.new(side * w * 0.26, h + w * 0.42, 0.3) * CFrame.Angles(0, 0, side * 0.56), STONE[3], "plastic")
			part("Block", v(1.8, h, 2), at * CFrame.new(side * (w / 2 + 0.8), h / 2, 0.3), STONE[3], "plastic")
		end
	end
	local bays = math.floor((stop + 30) / BAY)
	for k = 0, bays do
		local at = path.flat(k * BAY)
		local between = path.flat(k * BAY + BAY / 2)
		for side = -1, 1, 2 do
			local pier = at * CFrame.new(side * (TAPER - 3), -2, 0)
			part("Block", v(11, 5, 11), pier * CFrame.new(0, 2.5, 0), STONE[3], "plastic")
			part("Block", v(7, WALL, 7), pier * CFrame.new(0, WALL / 2, 0) * CFrame.Angles(0, math.pi / 4, 0), STONE[1], "plastic")
			for e = 0, 3 do
				part("Cylinder", v(WALL, 3, 3), pier * CFrame.Angles(0, e * math.pi / 2, 0) * CFrame.new(4.6, WALL / 2, 0) * CFrame.Angles(0, 0, math.pi / 2), STONE[3], "plastic")
			end
			part("Block", v(12, 3, 12), pier * CFrame.new(0, WALL - 1, 0), "#d9a23a", "metal")
			-- The rib: up and in to a point over the road.
			local was = Vector3.new(side * (TAPER - 3), WALL, 0)
			for j = 1, 6 do
				local u = j / 6
				local to = Vector3.new(side * (TAPER - 3) * (1 - u) ^ 0.62 * (1 - 0 * u), WALL + 52 * math.sin(u * math.pi / 2) ^ 0.9, 0)
				local mid = (was + to) / 2
				local way = to - was
				part("Block", v(3.6, way.Magnitude + 1, 5), at * CFrame.new(mid) * CFrame.Angles(0, 0, math.atan2(-way.X, way.Y)), if j % 2 == 0 then STONE[3] else STONE[1], "plastic")
				was = to
			end
			-- The wall between: a window over a stone sill, and the clerestory's small one above.
			local wall = between * CFrame.new(side * (TAPER + 5), 0, 0) * CFrame.Angles(0, -side * math.pi / 2, 0)
			part("Block", v(BAY, 13, 4), wall * CFrame.new(0, 4.5, -2), STONE[2], "plastic")
			part("Block", v(BAY, 2, 6), wall * CFrame.new(0, 11.6, -1), STONE[3], "plastic")
			for e = -1, 1, 2 do
				part("Block", v(14, WALL + 30, 3), wall * CFrame.new(e * (BAY / 2 - 6), WALL / 2 + 15, -2.4), STONE[2], "plastic")
			end
			window(wall * CFrame.new(0, 13, 0), 32, 46, k * 2 + (side + 1) // 2)
			part("Block", v(BAY, 20, 3), wall * CFrame.new(0, WALL + 27, -2.6), STONE[2], "plastic")
			-- (Its colours, thrown across the floor.)
			local pool = b.pool("glow", between * CFrame.new(side * 25, 0.34, 0), 40, 46, hex(GLASS[(k * 2 + (side + 1) // 2) % #GLASS + 1]), 0.45)
			local _ = pool
			if k % 2 == 0 then
				-- (Banners from the piers.)
				part("Block", v(9, 30, 0.5), at * CFrame.new(side * (TAPER - 14), WALL - 22, 0), if k % 4 == 0 then "#6b1d52" else "#27306e", "plastic")
				part("Wedge", v(0.5, 7, 4.5), at * CFrame.new(side * (TAPER - 14) - 2.25, WALL - 40.5, 0) * CFrame.Angles(0, math.pi / 2, 0) * CFrame.Angles(math.pi, 0, 0), if k % 4 == 0 then "#6b1d52" else "#27306e", "plastic")
				part("Wedge", v(0.5, 7, 4.5), at * CFrame.new(side * (TAPER - 14) + 2.25, WALL - 40.5, 0) * CFrame.Angles(0, -math.pi / 2, 0) * CFrame.Angles(math.pi, 0, 0), if k % 4 == 0 then "#6b1d52" else "#27306e", "plastic")
				part("Block", v(3, 3, 0.8), at * CFrame.new(side * (TAPER - 14), WALL - 20, 0) * CFrame.Angles(0, 0, math.pi / 4), "#f2b944", "metal")
			end
		end
		part("Block", v(7, 7, 7), at * CFrame.new(0, WALL + 52, 0) * CFrame.Angles(0, 0, math.pi / 4), "#d9a23a", "metal")
		part("Block", v(3, 3, BAY), between * CFrame.new(0, WALL + 52, 0), STONE[3], "plastic")
		-- (The vault's own dark skin, over the ribs.)
		for side = -1, 1, 2 do
			part("Block", v(44, 2, BAY + 2), between * CFrame.new(side * 21, WALL + 40, 0) * CFrame.Angles(0, 0, -side * 0.9), "#2c2746", "plastic")
		end
	end

	-- ---- Lanterns on long chains, swinging ----
	local lanterns: { { g: Kit.Group, pin: CFrame, s: number, k: number } } = {}
	for k = 1, math.floor(stop / (BAY * 2)) do
		local pin = path.flat(k * BAY * 2 - BAY / 2) * CFrame.new(0, WALL + 46, 0)
		table.insert(lanterns, { s = k * BAY * 2 - BAY / 2, k = k, pin = pin, g = b.group(pin, function()
			part("Block", v(0.7, 62, 0.7), pin * CFrame.new(0, -31, 0), "#2a2638", "metal")
			local at = pin * CFrame.new(0, -70, 0)
			for e = 0, 1 do
				part("Block", v(10, 1.4, 10), at * CFrame.new(0, 7, 0) * CFrame.Angles(0, e * math.pi / 4, 0), "#d9a23a", "metal")
				part("Block", v(8, 1.2, 8), at * CFrame.new(0, -6, 0) * CFrame.Angles(0, e * math.pi / 4, 0), "#d9a23a", "metal")
			end
			b.glows(part("Block", v(5, 11, 5), at * CFrame.Angles(0, math.pi / 4, 0), "#ffffff", "neon"))
			for e = 0, 3 do
				part("Block", v(0.8, 13, 0.8), at * CFrame.Angles(0, e * math.pi / 2, 0) * CFrame.new(3.6, 0, 3.6), "#2a2638", "metal")
			end
			Kit.peak(b, at * CFrame.new(0, 7.6, 0), 9, 8, { "#d9a23a", "#b9822a" }, "metal")
		end) })
	end

	-- ---- The rose window: twelve petals of glass round a heart, in rings of stone ----
	local last = path.flat(run)
	local rose = last * CFrame.new(0, 48, -230)
	local R = 120
	type Shard = { g: Kit.Group, home: CFrame, way: Vector3, k: number }
	local shards: { Shard } = {}
	local function shard(k: number, home: CFrame, make: () -> ())
		table.insert(shards, { k = k, home = home, way = (rose:Inverse() * home).Position, g = b.group(home, make) })
	end
	local many = if low then 12 else 16
	for ring = 1, 4 do
		local r0, r1 = ({ 0.16, 0.38, 0.62, 0.84 })[ring] * R, ({ 0.37, 0.61, 0.83, 1 })[ring] * R
		for i = 1, many do
			local a = (i + (if ring % 2 == 0 then 0.5 else 0)) * 2 * math.pi / many
			local r = (r0 + r1) / 2
			local home = rose * CFrame.new(math.cos(a) * r, math.sin(a) * r, 0) * CFrame.Angles(0, 0, a - math.pi / 2)
			shard(ring * 20 + i, home, function()
				local w = 2 * r * math.tan(math.pi / many)
				local color = GLASS[(i * (if ring % 2 == 0 then 1 else 5) + ring * 2) % #GLASS + 1]
				part("Block", v(w * 0.84, (r1 - r0) * 0.9, 2), home, Kit.shade(color, -0.12), "neon")
				part("Block", v(w * 0.4, w * 0.4, 2.4), home * CFrame.new(0, (r1 - r0) * 0.08, 0.4) * CFrame.Angles(0, 0, math.pi / 4), Kit.shade(GLASS[(i + ring) % #GLASS + 1], 0.25), "neon")
				part("Block", v(w * 0.1, r1 - r0 + 1, 4), home * CFrame.new(w * 0.49, 0, 0) * CFrame.Angles(0, 0, -math.pi / many), STONE[3], "plastic")
				part("Block", v(w * 1.04, 3, 5), home * CFrame.new(0, (r1 - r0) / 2, 0), if ring == 4 then "#d9a23a" else STONE[3], if ring == 4 then "metal" else "plastic")
			end)
		end
	end
	shard(1, rose, function()
		for e = 0, 2 do
			part("Block", v(R * 0.27, R * 0.27, 3), rose * CFrame.Angles(0, 0, e * math.pi / 6), ({ "#ffd76a", "#ffc23d", "#ffe7a0" })[e + 1], "neon")
		end
	end)
	-- (The wall it's set in, which stays: two towers and the stone between.)
	for side = -1, 1, 2 do
		part("Block", v(190, 420, 16), rose * CFrame.new(side * (R + 97), -60, -6), STONE[2], "plastic")
		for e = 0, 1 do
			part("Block", v(44, 460, 44), rose * CFrame.new(side * (R + 40), -40, 10) * CFrame.Angles(0, e * math.pi / 4, 0), STONE[e + 1], "plastic")
		end
		Kit.peak(b, rose * CFrame.new(side * (R + 40), 190, 10), 66, 130, { "#37305c", "#2b2549" }, "slate")
		for y = -60, 150, 42 do
			part("Block", v(9, 26, 1), rose * CFrame.new(side * (R + 40), y, 33), "#ffc66a", "neon")
		end
	end
	for i = 0, 15 do
		local a = i * math.pi / 8 + math.pi / 16
		if math.sin(a) > -0.2 then
			part("Block", v(56, 30, 18), rose * CFrame.new(math.cos(a) * (R + 16), math.sin(a) * (R + 16), -4) * CFrame.Angles(0, 0, a - math.pi / 2), STONE[i % 3 + 1], "plastic")
		end
	end
	part("Block", v(330, 120, 14), rose * CFrame.new(0, -R - 62, -6), STONE[2], "plastic")
	-- What's outside: a night of stars and a huge low moon behind a town of spires.
	local moon = last * CFrame.new(0, 90, -1060)
	-- (Kept back until the rose stands in front of it, or it shows between the walls on the bends.)
	local face = b.group(moon, function()
		part("Ball", v(420, 420, 420), moon, "#f2e4ff", "neon")
	end)
	local haze = b.puff("glow", moon * CFrame.new(0, 0, 230), 1300, 1300, hex("#b58cff"), 0.35)
	for k = 1, if low then 16 else 34 do
		local w = 34 + 30 * hash(k, 41)
		local h = 150 + 260 * hash(k, 42)
		local at = last * CFrame.new((k - 17.5) * 44, -260 + h / 2, -640 - 180 * hash(k, 43))
		part("Block", v(w, h + 500, w), at * CFrame.new(0, -250, 0), ({ "#2b2450", "#34295c", "#251e46" })[k % 3 + 1], "plastic")
		Kit.peak(b, at * CFrame.new(0, h / 2, 0), w * 1.15, w * 2.3, { "#3c2f6c", "#2e2456" }, "slate")
		for j = 1, if low then 2 else 5 do
			part("Block", v(w * 0.13, w * 0.3, 1), at * CFrame.new((hash(k, 45 + j) - 0.5) * w * 0.7, (hash(k, 55 + j) - 0.5) * h * 0.8, w / 2 + 0.4), "#ffcf80", "neon")
		end
	end
	local stars: { BasePart } = {}
	for i = 1, if low then 30 else 70 do
		local size = 2 + 3 * hash(i, 65)
		stars[i] = part("Block", v(size, size, size), last * CFrame.new((hash(i, 66) - 0.5) * 2100, 150 + 620 * hash(i, 67), -1150 - 60 * hash(i, 68)) * CFrame.Angles(0, 0, math.pi / 4), "#ffffff", "neon")
	end

	-- ---- Bats out of the vault, and glass past you ----
	local bats: { { l: Kit.Group, r: Kit.Group } } = {}
	for i = 1, if low then 8 else 18 do
		local function wing(side: number): Kit.Group
			return b.group(CFrame.identity, function()
				part("Wedge", v(0.3, 2.6, 4.6), CFrame.new(side * 2.3, 0, 0) * CFrame.Angles(0, side * math.pi / 2, 0) * CFrame.Angles(0, 0, math.pi / 2), "#141024", "plastic")
				part("Block", v(0.8, 0.8, 1.8), CFrame.new(side * 0.3, 0, 0), "#1c1730", "plastic")
			end)
		end
		bats[i] = { l = wing(-1), r = wing(1) }
	end
	local bits: { BasePart } = {}
	for i = 1, if low then 30 else 80 do
		local size = 2 + 5 * hash(i, 71)
		bits[i] = part("Wedge", v(0.5, size, size * (0.5 + hash(i, 72))), AWAY, GLASS[i % #GLASS + 1], "neon")
	end
	local motes: { BasePart } = {}
	for i = 1, if low then 30 else 70 do
		motes[i] = part("Block", v(0.3, 0.3, 1.3), AWAY, "#ffdf9a", "neon")
	end

	local function pose(m: Kit.Moment)
		local t, d, since = m.t, m.d, m.since
		for i, q in lanterns do
			local gap = q.s - d
			if gap > -50 and gap < 520 and m.due(i) then
				m.carry(q.g, q.pin * CFrame.Angles(0.14 * math.sin(t * 1.9 + q.k), 0, 0.3 * math.sin(t * 2.3 + q.k * 1.7)))
			end
		end
		local a = math.max(0, since)
		local blown = 1 - math.exp(-a * 2)
		local up = m.u > 0.84
		m.carry(face, if up then moon else AWAY)
		m.move(haze.part, if up then moon * CFrame.new(0, 0, 230) else AWAY)
		for i, q in shards do
			if since < 0 then
				if t < 0.1 or m.u > 0.88 then
					m.carry(q.g, q.home * CFrame.new(0, 0, math.sin(t * 52 + q.k) * 0.7 * seg(m.u, 0.88, 1)))
				end
			elseif since < 1.6 or m.due(i) then
				local far = blown * (70 + 150 * hash(q.k, 81)) + a * 5
				local way = if q.way.Magnitude > 1 then q.way.Unit else Vector3.yAxis
				m.carry(q.g, rose * CFrame.new(q.way + way * far + Vector3.new(0, -3 * a * a, -far * 1.1 * hash(q.k, 82))) * (rose:Inverse() * q.home).Rotation * CFrame.Angles(blown * 3 * (hash(q.k, 83) - 0.5) + a * 0.15, blown * 3 * (hash(q.k, 84) - 0.5) + a * 0.1, blown * (hash(q.k, 85) - 0.5)))
			end
		end
		for i, p in bits do
			local k = (since - 0.1 * hash(i, 86)) / (0.7 + 0.7 * hash(i, 87))
			if k <= 0 or k >= 1 then
				m.move(p, AWAY)
			else
				local ang = i * 2.39996
				local wide = 45 + 120 * hash(i, 88)
				local to = (m.cam * CFrame.new(math.cos(ang) * wide, math.sin(ang) * wide * 0.7, 50)).Position
				local from = (rose * CFrame.new(math.cos(ang) * 60 * hash(i, 89), math.sin(ang) * 60 * hash(i, 89), 0)).Position
				m.move(p, CFrame.new(from:Lerp(to, k)) * CFrame.Angles(t * 6 + i, t * 4, i))
			end
		end
		for i, q in bats do
			local s = ((hash(i, 91) * (run + 200) + t * 30) % (run + 200))
			local gap = s - d
			if gap < -20 or gap > 420 or since > 0.4 then
				m.carry(q.l, AWAY)
				m.carry(q.r, AWAY)
			elseif m.due(i) then
				local flap = math.sin(t * 17 + i * 2) * 0.8
				local at = path.flat(s) * CFrame.new((hash(i, 92) - 0.5) * 60 + 6 * math.sin(t * 2 + i), 26 + 36 * hash(i, 93) + 4 * math.sin(t * 3 + i), 0) * CFrame.Angles(0, math.sin(t + i) * 0.5, 0)
				m.carry(q.l, at * CFrame.Angles(0, 0, -flap))
				m.carry(q.r, at * CFrame.Angles(0, 0, flap))
			end
		end
		for i, p in motes do
			if m.due(i) then
				m.move(p, CFrame.new(Kit.air(i, m.cam.Position, t, Vector3.new(2, 3, 0), Vector3.new(84, 60, 220), 9)) * m.cam.Rotation)
			end
		end
	end
	return path, pose, nil
end

return {
	time = 5.3,
	speed = { 72, 420 },
	fov = { 66, 103 },
	height = 8,
	shake = 1.4,
	look = {
		ambient = hex("#b3a6d6"),
		brightness = 0.9,
		exposure = 0.12,
		bloom = 0.6,
		threshold = 1.25,
		saturation = 0.14,
		contrast = 0.16,
		fog = hex("#1b1438"),
		fogStart = 320,
		fogEnd = 1500,
	},
	new = new,
} :: Kit.Set
