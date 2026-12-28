--!strict
-- The Lucky Roll's fourth place (1 in 10,000 and up): down a red canyon at dusk with the wind
-- getting up, its arches coming down behind you, and out on to the plain where a tornado is throwing
-- a whole town about.

local Kit = require(script.Parent.Kit)
local hex, hash, seg, smooth = Kit.hex, Kit.hash, Kit.seg, Kit.smooth

-- The canyon's beds of rock, from the bottom up.
local BEDS = { "#b0644e", "#cb7c54", "#e09c66", "#bc6c50", "#d68c5e", "#e8b47c" }
local DUST = "#e8a070"

local function v(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

local function new(b: Kit.Build, run: number): (Kit.Path, (Kit.Moment) -> (), (number) -> number)
	local part = b.part
	local out = run - 60 -- where the walls end
	local path = Kit.path({
		{ long = 80 },
		{ long = 130, turn = -48, climb = -3 },
		{ long = 150, turn = 66, climb = 3 },
		{ long = 130, turn = -46, climb = -4 },
		{ long = out - 490, turn = 22, climb = 2 },
		{ long = 300, climb = 0 },
	})
	Kit.road(b, path, -30, run + 230, 42, "#6a4a52", "#ffcf4a")

	-- ── The walls, a bed at a time, stepping back as they go up ──
	local STEP = 26
	for i = -2, math.floor(out / STEP) - 1 do
		local s = i * STEP + STEP / 2
		local at = path.flat(math.max(0, s)) * CFrame.new(0, 0, if s < 0 then -s else 0)
		part("Block", v(130, 6, STEP + 8), at * CFrame.new(0, -4.4, 0), "#c8764e", "plastic")
		for side = -1, 1, 2 do
			local y = -4
			local x = 33 + 9 * hash(i, side + 11)
			for j = 1, #BEDS do
				local tall = 15 + 13 * hash(i, j + side * 7 + 20)
				local deep = 46
				local turn = CFrame.Angles(0, 0.34 * (hash(i, j + side * 7 + 40) - 0.5), 0)
				part("Block", v(deep, tall + 1, STEP + 9), at * CFrame.new(side * (x + deep / 2), y + tall / 2, 0) * turn, BEDS[j], "slate")
				if j % 2 == 0 then
					-- (A hard bed standing out, with a shadow under it.)
					part("Block", v(deep, 2.6, STEP + 10), at * CFrame.new(side * (x + deep / 2 - 3), y + tall - 0.6, 0) * turn, Kit.shade(BEDS[j], 0.16), "slate")
				end
				y += tall
				x += 2 + 7 * hash(i, j + side * 7 + 60)
			end
			-- Fallen rock and scrub at its foot.
			Kit.rock(b, at * CFrame.new(side * (28 + 3 * hash(i, side + 71)), 1.4, 9 * (hash(i, side + 72) - 0.5)), v(6 + 4 * hash(i, side + 73), 6, 7), BEDS[(i + side) % 3 + 1], i * 3 + side)
			if (i + side) % 3 == 0 then
				-- A cactus, its arms up.
				local c = at * CFrame.new(side * 25.4, 0, -8)
				local green = "#4f8a5a"
				part("Cylinder", v(15, 2.6, 2.6), c * CFrame.new(0, 7, 0) * CFrame.Angles(0, 0, math.pi / 2), green, "plastic")
				part("Ball", v(2.6, 2.6, 2.6), c * CFrame.new(0, 14.5, 0), green, "plastic")
				for e = -1, 1, 2 do
					local h = 6 + 2 * e
					part("Cylinder", v(3.6, 1.7, 1.7), c * CFrame.new(e * 2, h, 0), green, "plastic")
					part("Ball", v(1.7, 1.7, 1.7), c * CFrame.new(e * 3.8, h, 0), green, "plastic")
					part("Cylinder", v(4.6, 1.7, 1.7), c * CFrame.new(e * 3.8, h + 2.3, 0) * CFrame.Angles(0, 0, math.pi / 2), green, "plastic")
					part("Ball", v(1.7, 1.7, 1.7), c * CFrame.new(e * 3.8, h + 4.6, 0), "#ff7aa8", "plastic")
				end
			else
				for e = 0, 2 do
					part("Wedge", v(0.5, 3.4, 2.6), at * CFrame.new(side * 24.6, 1.4, 7) * CFrame.Angles(0, e * 2.1, 0.2), "#b9a04e", "plastic")
				end
			end
		end
	end

	-- ── Arches over the road, that let go as you get to them ──
	type Fall = { p: BasePart, at: CFrame, s: number, k: number }
	local falling: { Fall } = {}
	for i, s in { 150, 262, 372, 480 } do
		if s < out - 30 then
			local at = path.flat(s)
			for j = -4, 4 do
				local x = j * 9.4
				local y = 52 - 0.34 * j * j * 1.7
				local where = at * CFrame.new(x, y, 4 * (hash(i * 9 + j, 81) - 0.5)) * CFrame.Angles(0, 0, -j * 0.1)
				for e = 0, 1 do
					local size = v(12, 13 - 3 * e, 17 - 5 * e) * (0.9 + 0.25 * hash(i * 9 + j, 82 + e))
					table.insert(falling, { at = where * CFrame.new(0, e * 7, 0) * CFrame.Angles(0.2 * e, 0.5 * e, 0), s = s, k = i * 20 + j * 2 + e, p = part("Block", size, where, BEDS[(j + e) % #BEDS + 1], "slate") })
				end
			end
		end
	end

	-- ── An old railway bridge across it, high up, with a lantern on every post ──
	local rail = path.flat(210)
	part("Block", v(150, 2.4, 12), rail * CFrame.new(0, 71, 0), "#6b4436", "plastic")
	for x = -44, 44, 11 do
		part("Block", v(1.8, 15, 1.8), rail * CFrame.new(x, 77, 6), "#5a3a30", "plastic")
		part("Block", v(1.4, 1.8, 1.4), rail * CFrame.new(x, 85, 6), "#ffd27a", "neon")
		part("Block", v(1.6, 24, 1.6), rail * CFrame.new(x, 60, 0) * CFrame.Angles(0, 0, if (x // 11) % 2 == 0 then 0.5 else -0.5), "#6b4436", "plastic")
	end
	part("Block", v(110, 1.6, 1.6), rail * CFrame.new(0, 81, 6), "#6b4436", "plastic")
	part("Block", v(110, 1.8, 2), rail * CFrame.new(0, 50, 0), "#5a3a30", "plastic")

	-- (Boards by the road, hammered together.)
	for i, q in { { 64, "LAST FUEL" }, { 236, "HIGH WIND" }, { 420, "TURN BACK" } } do
		local at = path.flat(q[1] :: number) * CFrame.new(if i == 2 then 25 else -25, 0, 0) * CFrame.Angles(0, if i == 2 then 0.3 else -0.3, 0.04)
		for _, x in { -5, 5 } do
			part("Block", v(1.2, 16, 1.2), at * CFrame.new(x, 6, 0), "#5a3a30", "plastic")
		end
		local board = part("Block", v(17, 6.4, 0.9), at * CFrame.new(0, 12, 0.9), "#f0c070", "plastic")
		b.words(board, q[2] :: string, "#7a2a24", Enum.NormalId.Back)
	end

	local moving: { { from: number, lane: number, speed: number, car: Kit.Group } } = {}
	for _, c in { { 92, -9.5, 50, "rattler" }, { 190, 9.5, 66, "lowrider" }, { 300, -9.5, 82, "scatto" } } do
		local g = b.car(c[4] :: string, path.road(c[1] :: number))
		if g then
			table.insert(moving, { from = c[1] :: number, lane = c[2] :: number, speed = c[3] :: number, car = g })
		end
	end

	-- ── The plain ──
	local edge = path.flat(out)
	part("Block", v(2040, 4, 2000), edge * CFrame.new(0, -7.5, -960), "#c8764e", "plastic")
	for i = 1, 12 do
		-- Table mountains, in their beds like the canyon.
		local a = (i - 6.5) / 6
		local far = 560 + 330 * hash(i, 91) - 160 * math.abs(a)
		local foot = edge * CFrame.new(a * 760, -8, -far)
		local w = 100 + 110 * hash(i, 92)
		local y = 0
		for j = 1, 5 do
			local tall = 18 + 22 * hash(i, 93 + j)
			for e = 0, 1 do
				part("Block", v(w * (1.3 - 0.13 * j), tall + 1, w * (1 - 0.1 * j)), foot * CFrame.new(0, y + tall / 2, 0) * CFrame.Angles(0, hash(i, 94) * 3 + e * 0.8, 0), Kit.shade(BEDS[j], 0.05 * e), "slate")
			end
			y += tall
		end
		Kit.crag(b, foot * CFrame.new(w * 0.95, 0, 40), 38, 70 + 60 * hash(i, 99), BEDS[i % 3 + 1], i + 120)
	end
	for i = 1, if b.low then 10 else 26 do
		Kit.rock(b, edge * CFrame.new((hash(i, 101) - 0.5) * 520, -2, -40 - 420 * hash(i, 102)), v(8, 9, 9) * (0.7 + 1.2 * hash(i, 103)), BEDS[i % 4 + 1], i + 300)
	end

	-- ── The tornado: its funnel in soft cloud, going round, and all it has picked up ──
	local foot = edge * CFrame.new(0, -6, -450)
	local HIGH = 460
	-- Where its middle is at height y (0..1), and how wide it is there.
	local function lean(y: number, t: number): (number, number)
		return 46 * math.sin(t * 0.8 + y * 2.6) * y + 14 * math.sin(t * 1.7 + y * 6), 20 * math.sin(t * 0.63 + y * 3) * y
	end
	local function girth(y: number): number
		return 34 + 74 * y + 210 * y ^ 3
	end
	local funnel: { { q: Kit.Picture, y: number, k: number } } = {}
	local rows = if b.low then 11 else 18
	for r = 0, rows - 1 do
		local y = (r + 0.5) / rows
		for j = 0, if b.low then 2 else 4 do
			local wide = girth(y) * 2.1 + 40
			table.insert(funnel, { y = y, k = r * 5 + j, q = b.puff("stormpuff", foot, wide, HIGH / rows * 3.4, hex("#5e3a44"):Lerp(hex("#b67c68"), hash(r, j + 111)), 0.05) })
		end
	end
	for i = 1, if b.low then 8 else 14 do
		-- The cloud it hangs from, turning with it, and the dust it stands in.
		table.insert(funnel, { y = 1.02, k = 500 + i, q = b.puff("stormpuff", foot, 520, 190, hex("#5c3c50"):Lerp(hex("#a06a62"), hash(i, 112)), 0.1) })
		table.insert(funnel, { y = 0, k = 600 + i, q = b.puff("stormpuff", foot, 210, 110, hex("#f0b484"), 0.3) })
	end
	type Flung = { g: Kit.Group, y: number, k: number, wide: number }
	local flung: { Flung } = {}
	local function fling(k: number, g: Kit.Group?, y: number, wide: number)
		if g then
			table.insert(flung, { g = g, y = y, k = k, wide = wide })
		end
	end
	for i, id in { "vette", "gullwing", "kitsune", "scatto", "lowrider", "rattler" } do
		if not b.low or i % 2 == 1 then
			fling(i, b.car(id, foot), 0.05 + 0.09 * i, 40 + 26 * hash(i, 121))
		end
	end
	local O = CFrame.identity
	for i = 1, if b.low then 5 else 10 do
		-- Houses, roof and all; water towers; and carriages off the railway.
		fling(20 + i, b.group(O, function()
			if i % 3 == 0 then
				part("Cylinder", v(13, 14, 14), CFrame.Angles(0, 0, math.pi / 2), "#b07a5a", "plastic")
				Kit.peak(b, CFrame.new(0, 6.5, 0), 17, 7, { "#8a3a34", "#a84a40" }, "plastic")
				for e = 0, 3 do
					part("Block", v(1, 15, 1), CFrame.Angles(0, e * math.pi / 2, 0) * CFrame.new(5, -13, 0) * CFrame.Angles(0, 0, 0.1), "#5a3a30", "plastic")
				end
			elseif i % 3 == 1 then
				part("Block", v(18, 12, 15), O, ({ "#e8d0a8", "#8fb8c8", "#e0a088" })[i % 3 + 1], "plastic")
				for e = -1, 1, 2 do
					part("Wedge", v(20, 8, 8.6), CFrame.new(0, 10, e * 4.3) * CFrame.Angles(0, if e > 0 then math.pi else 0, 0), "#8a3a34", "plastic")
					part("Block", v(4, 5, 0.6), CFrame.new(e * 5, 1, 7.5), "#ffe2a0", "neon")
				end
				part("Block", v(3.6, 8, 0.6), CFrame.new(0, -2, 7.6), "#6b4436", "plastic")
				part("Block", v(2.6, 8, 2.6), CFrame.new(5, 14, -2), "#a86a58", "brick")
			else
				part("Block", v(34, 10, 9), O, "#a83a38", "metal")
				part("Block", v(34.6, 1.4, 10), CFrame.new(0, 5.4, 0), "#5a3a44", "metal")
				for x = -12, 12, 6 do
					part("Block", v(3.6, 3.4, 9.4), CFrame.new(x, 1.2, 0), "#ffe2a0", "neon")
				end
				for x = -11, 11, 22 do
					for z = -3.6, 3.6, 7.2 do
						part("Cylinder", v(1, 4.4, 4.4), CFrame.new(x, -5.4, z) * CFrame.Angles(0, math.pi / 2, 0), "#33262e", "metal")
					end
				end
			end
		end), 0.04 + 0.08 * i, 46 + 40 * hash(i, 122))
	end
	local bits: { { p: BasePart, y: number, k: number } } = {}
	for i = 1, if b.low then 70 else 190 do
		local size = 2 + 9 * hash(i, 123) ^ 2
		table.insert(bits, { k = i, y = hash(i, 124) ^ 1.7, p = part(if i % 4 == 0 then "Wedge" else "Block", if i % 3 == 0 then v(size * 2.6, 0.7, size * 0.6) else v(size, size, size * 1.3), foot, if i % 3 == 0 then "#7a5040" else BEDS[i % #BEDS + 1], "plastic") })
	end
	local bolts: { { BasePart } } = {}
	for i = 1, if b.low then 2 else 4 do
		bolts[i] = {}
		for j = 1, 8 do
			bolts[i][j] = part("Block", v(1.4, 1.4, 1), CFrame.new(0, -900, 0), "#fff2d8", "neon")
		end
	end
	b.puff("glow", edge * CFrame.new(0, 60, -940), 2300, 560, hex("#ffd07a"), 0.25)
	for i = 1, if b.low then 7 else 14 do
		b.puff("stormpuff", edge * CFrame.new((i - 7.5) * 150, 420 + 90 * hash(i, 131), -700 - 200 * hash(i, 132)), 560, 220, hex("#6a4058"):Lerp(hex("#b0685c"), hash(i, 133)), 0.15)
	end

	-- ── The wind: sand streaming past, tumbleweed, banks of dust ──
	local sand: { BasePart } = {}
	for i = 1, if b.low then 60 else 130 do
		sand[i] = part("Block", v(0.09, 0.09, 3 + 3 * hash(i, 134)), CFrame.new(0, -900, 0), "#ffdca8", "neon", 0.45)
	end
	local gusts: { { q: Kit.Picture, k: number } } = {}
	for i = 1, if b.low then 5 else 10 do
		gusts[i] = { k = i, q = b.puff("stormpuff", CFrame.new(0, -900, 0), 66, 30, hex(DUST), 0.6) }
	end
	local weeds: { { g: Kit.Group, s: number, k: number } } = {}
	for i = 1, if b.low then 3 else 7 do
		table.insert(weeds, { k = i, s = 70 + i * (out - 90) / (if b.low then 3 else 7), g = b.group(O, function()
			for j = 1, 9 do
				part("Block", v(4.6, 0.3, 0.3), CFrame.Angles(j * 0.7, j * 1.9, j * 1.1) * CFrame.new(0, 1.3, 0), if j % 2 == 0 then "#a8824a" else "#8a683c", "plastic")
			end
		end) })
	end

	local AWAY = CFrame.new(0, -900, 0)
	local function pose(m: Kit.Moment)
		local t = m.t
		local gone = m.since > 0.1
		for _, c in moving do
			local s = c.from + c.speed * math.max(-1, t)
			m.carry(c.car, if not gone then path.road(s) * CFrame.new(c.lane, 0, 0) else AWAY)
		end
		for _, q in falling do
			-- (Each lets go just before you're under it, and lands behind you.)
			local soon = (q.s - m.d) / math.max(80, m.speed)
			local late = 0.05 + 0.3 * hash(q.k, 141)
			local k = math.max(0, 0.42 - late - soon)
			if gone or k > 2.2 then
				m.move(q.p, AWAY)
			else
				local shake = if soon < 0.8 and k == 0 then 0.35 * math.sin(t * 50 + q.k) else 0
				local x = q.at.Position
				m.move(q.p, CFrame.new(x.X + shake, math.max(x.Y - 62 * k * k, path.flat(q.s).Position.Y + 3), x.Z) * q.at.Rotation * CFrame.Angles(k * 2 * (hash(q.k, 142) - 0.5), k, k * 3 * (hash(q.k, 143) - 0.5)))
			end
		end
		for _, q in weeds do
			local x = 40 - ((t * 34 + q.k * 31) % 90)
			m.carry(q.g, if gone then AWAY else path.flat(q.s) * CFrame.new(x, 2.6 + 3 * math.abs(math.sin(t * 5 + q.k)), 0) * CFrame.Angles(0, 0, t * 9))
		end
		-- The tornado.
		for _, q in funnel do
			if not (m.due(q.k)) then
				continue
			end
			local lx, lz = lean(math.min(1, q.y), t)
			local a = q.k * 2.4 + t * (5 - 3.4 * math.min(1, q.y))
			local r = if q.k > 600 then 70 + 50 * hash(q.k, 144) elseif q.k > 500 then 130 + 210 * hash(q.k, 144) else girth(q.y) * 0.42
			if q.k > 500 then
				a = q.k * 2.4 + t * (if q.k > 600 then 2.4 else 0.7)
			end
			m.move(q.q.part, foot * CFrame.new(lx + math.cos(a) * r, q.y * HIGH + (if q.k > 600 then 26 else 0), lz + math.sin(a) * r))
		end
		for _, q in flung do
			local y = (q.y + t * 0.035) % 0.94 + 0.04
			local lx, lz = lean(y, t)
			local a = q.k * 1.7 + t * (2.6 - 1.2 * y)
			local r = girth(y) + q.wide
			m.carry(q.g, foot * CFrame.new(lx + math.cos(a) * r, y * HIGH, lz + math.sin(a) * r) * CFrame.Angles(t * 1.3 + q.k, -a, t * 0.9 + q.k * 2))
		end
		for _, q in bits do
			if not (m.due(q.k)) then
				continue
			end
			local y = (q.y + t * 0.09) % 1
			local lx, lz = lean(y, t)
			local a = q.k * 2.4 + t * (4 - 2 * y) * (0.8 + 0.4 * hash(q.k, 145))
			local r = girth(y) * (1 + 0.7 * hash(q.k, 146)) + 8
			m.move(q.p, foot * CFrame.new(lx + math.cos(a) * r, y * HIGH, lz + math.sin(a) * r) * CFrame.Angles(t * 4 + q.k, q.k, t * 3))
		end
		-- Lightning down out of its cloud.
		local beat = if m.calm then 0.5 else 0.16
		for i, list in bolts do
			local no = math.floor(t / beat + i * 0.37)
			local seed = no * 17 + i * 29
			if hash(seed, 147) > 0.26 or t < 0 then
				for _, p in list do
					m.move(p, AWAY)
				end
				continue
			end
			local a = hash(seed, 148) * 6.28
			local x, z = math.cos(a) * (190 + 130 * hash(seed, 149)), math.sin(a) * 120 - 40
			local was = (foot * CFrame.new(x * 0.7, HIGH, z)).Position
			local a0, a1 = was, (foot * CFrame.new(x, 0, z)).Position
			for j, p in list do
				local to = a0:Lerp(a1, j / #list) + (if j < #list then v(hash(seed + j, 150) - 0.5, 0, hash(seed + j, 151) - 0.5) * 54 else Vector3.zero)
				p.Size = v(3.4 - j * 0.25, 3.4 - j * 0.25, (to - was).Magnitude + 1)
				m.move(p, CFrame.lookAt((was + to) / 2, to))
				was = to
			end
		end
		-- The wind, across the road; the faster you go, the more it comes at you.
		local eye = m.cam.Position
		local blow = m.cam.RightVector * -70 + v(0, 4, 0)
		local along = blow - m.cam.LookVector * m.speed
		local turn = CFrame.lookAt(Vector3.zero, along)
		for i, p in sand do
			if not (m.due(i)) then
				continue
			end
			m.move(p, CFrame.new(Kit.air(i, eye, t, v(-70, 4, 20), v(90, 50, 120), 10)) * turn)
		end
		for _, q in gusts do
			if not (m.due(q.k)) then
				continue
			end
			m.move(q.q.part, CFrame.new(Kit.air(q.k + 400, eye, t, v(-60, 0, 20), v(170, 30, 280), 36) + v(0, 22, 0)))
			q.q.img.ImageTransparency = 0.62 + 0.24 * seg(m.since, -0.2, 0.5)
		end
	end
	local function sway(d: number): number
		local x = 0
		for _, q in { { 128, 7 }, { 262, -8 }, { 440, 8 } } do
			x += q[2] * math.exp(-((d - q[1]) / 38) ^ 2)
		end
		return x * (1 - smooth(seg(d, out - 60, out)))
	end
	return path, pose, sway
end

return {
	time = 3.5,
	speed = { 72, 350 },
	fov = { 66, 100 },
	height = 7,
	shake = 1.35,
	look = {
		ambient = hex("#d0a8a0"),
		brightness = 0.9,
		exposure = 0.1,
		bloom = 0.6,
		threshold = 1.4,
		saturation = 0.14,
		contrast = 0.15,
		fog = hex("#d8805c"),
		fogStart = 260,
		fogEnd = 1700,
	},
	new = new,
} :: Kit.Set
