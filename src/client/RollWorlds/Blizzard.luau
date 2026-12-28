--!strict
-- The Lucky Roll's third place (1 in 1,000 and up): over a mountain pass in a snowstorm, an
-- avalanche coming down across the road all the way, and off the last bend over a frozen valley
-- with a palace of ice in it, under the northern lights.

local Kit = require(script.Parent.Kit)
local hex, hash, seg, smooth = Kit.hex, Kit.hash, Kit.seg, Kit.smooth

local FOG = "#16305c"
local STONE = { "#5b6e96", "#4c5d86", "#6a7da4", "#43527a" }
local SNOW = { "#eef5ff", "#cddcf2", "#dfeafb", "#b9cbe8" }
local FIR = { "#2c6660", "#2a5a62", "#347468" }

local function v(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

local function new(b: Kit.Build, run: number): (Kit.Path, (Kit.Moment) -> (), (number) -> number)
	local part = b.part
	local brink = run - 20
	local path = Kit.path({
		{ long = 80, climb = 2 },
		{ long = 120, turn = 44, climb = 5 },
		{ long = 130, turn = -62, climb = 6 },
		{ long = brink - 410, turn = 40, climb = 9 },
		{ long = 80, turn = -16, climb = 13 },
		{ long = 150, climb = -5 },
	})
	Kit.road(b, path, -30, brink, 42, "#58658c", "#ffcf4a")

	-- ── The mountain up on the right, the drop on the left ──
	for i = -2, math.floor(brink / 20) - 1 do
		local s = math.max(0, i * 20 + 10)
		local at = path.flat(s) * CFrame.new(0, 0, if i < 0 then -(i * 20 + 10) else 0)
		-- Banks the plough has thrown up, and what blows across from them.
		for side = -1, 1, 2 do
			local h = 4 + 3 * hash(i, side + 3)
			part("Block", v(9, h, 22), at * CFrame.new(side * 24.5, h * 0.3 - 0.6, 0) * CFrame.Angles(0, 0.08 * (hash(i, side + 5) - 0.5), side * 0.5), SNOW[(i + side) % 4 + 1], "plastic")
			part("Block", v(6, 0.12, 20), at * CFrame.new(side * (18.5 + 2 * hash(i, side + 7)), 0.06, 0) * CFrame.Angles(0, 0.16 * (hash(i, side + 9) - 0.5), 0), "#dfeafb", "plastic")
			if i % 2 == 0 then
				-- (Poles that show where the road is, striped.)
				part("Block", v(0.7, 9, 0.7), at * CFrame.new(side * 21.4, 4.4, 0), "#ff7a3c", "plastic")
				part("Block", v(0.8, 1.6, 0.8), at * CFrame.new(side * 21.4, 6.2, 0), "#eef5ff", "plastic")
				b.glows(part("Block", v(0.9, 0.9, 0.9), at * CFrame.new(side * 21.4, 9.3, 0), "#ffffff", "neon"))
			end
		end
		part("Block", v(60, 40, 24), at * CFrame.new(8, -26, 0), STONE[i % 4 + 1], "slate")
		local wall = at * CFrame.new(44 + 6 * hash(i, 11), 16 + 10 * hash(i, 12), 0)
		Kit.rock(b, wall, v(30, 64 + 26 * hash(i, 13), 27), STONE[(i * 3) % 4 + 1], i + 50)
		part("Block", v(20, 5, 22), wall * CFrame.new(-7, 34 + 12 * hash(i, 13), 0) * CFrame.Angles(0, 0.2, 0.3), SNOW[i % 4 + 1], "plastic")
		part("Block", v(13, 3, 14), wall * CFrame.new(-15, 10 * hash(i, 14), 3) * CFrame.Angles(0, 0.4, 0.34), SNOW[(i + 1) % 4 + 1], "plastic")
		Kit.rock(b, at * CFrame.new(84, 44 + 16 * hash(i, 15), 0), v(56, 130, 32), STONE[(i + 2) % 4 + 1], i + 90)
		-- Ice hanging off it.
		for j = 1, if b.low then 1 else 2 do
			local long = 5 + 9 * hash(i, j + 20)
			Kit.peak(b, wall * CFrame.new(-16.5 - hash(i, j + 25), 27, (j - 1.5) * 8) * CFrame.Angles(math.pi, 0, 0), 2, long, { "#bfe6ff", "#8fc8f4" }, "plastic")
		end
		-- Firs below the edge and up on the ledges.
		for j = 1, if b.low or i % 2 == 0 then 1 else 2 do
			Kit.fir(b, at * CFrame.new(-33 - 26 * hash(i, j + 31), -16 - 16 * hash(i, j + 33), (hash(i, j + 35) - 0.5) * 18), 34 + 22 * hash(i, j + 37), FIR[(i + j) % 3 + 1], i + j, true)
		end
		if i % 2 == 1 then
			Kit.fir(b, wall * CFrame.new(-13, 31, 6), 24 + 12 * hash(i, 41), FIR[i % 3 + 1], i, true)
		end
	end
	-- (Signs, half under it.)
	for i, q in { { 70, "ICE" }, { 176, "ROAD CLOSED" }, { 320, "AVALANCHE" } } do
		local at = path.flat(q[1] :: number) * CFrame.new(-25.6, 0, 0) * CFrame.Angles(0, -0.24, 0)
		part("Block", v(1, 15, 1), at * CFrame.new(-3, 6, 0), "#43527a", "metal")
		part("Block", v(1, 15, 1), at * CFrame.new(3, 6, 0), "#43527a", "metal")
		local board = part("Block", v(15, 7, 0.8), at * CFrame.new(0, 13, 0.6), if i == 2 then "#d8414a" else "#ffc83c", "plastic")
		b.words(board, q[2] :: string, if i == 2 then "#ffffff" else "#23263c", Enum.NormalId.Back)
		part("Block", v(15.6, 1.4, 1.8), at * CFrame.new(0, 17, 0.5) * CFrame.Angles(0, 0, 0.04), SNOW[1], "plastic")
	end
	-- Mountains across the valley, all the way along.
	for i = 1, if b.low then 4 else 7 do
		Kit.mountain(b, path.flat(i * run / 7) * CFrame.new(-330 - 150 * hash(i, 51), -190, -60), 300 + 120 * hash(i, 52), 330 + 170 * hash(i, 53), STONE, i, SNOW)
	end

	-- ── A snow plough at work, its lamps going, and a car or two that got through ──
	local plough = path.flat(150)
	local ploughs = b.group(plough, function()
		part("Block", v(10, 7, 22), plough * CFrame.new(0, 7, 2), "#ff8a2c", "metal")
		part("Block", v(9.4, 7, 7), plough * CFrame.new(0, 12, -7), "#ff8a2c", "metal")
		part("Block", v(8.6, 3.4, 7.4), plough * CFrame.new(0, 13, -7), "#bfe6ff", "neon")
		part("Block", v(9, 2, 26), plough * CFrame.new(0, 3, 0), "#2b3556", "metal")
		part("Block", v(15, 6, 1.4), plough * CFrame.new(0, 3.4, -15) * CFrame.Angles(-0.25, 0.3, 0), "#ffc83c", "metal")
		for x = -4, 4, 2 do
			part("Block", v(1, 4.6, 0.4), plough * CFrame.new(x, 7.4, 13.1) * CFrame.Angles(0, 0, 0.6), if x % 4 == 0 then "#23263c" else "#ffc83c", "plastic")
		end
		for x = -4.2, 4.2, 8.4 do
			part("Block", v(1.6, 1, 0.5), plough * CFrame.new(x, 4, 13.3), "#ff4040", "neon")
			for _, z in { -8, 4, 10 } do
				part("Cylinder", v(1.8, 5, 5), plough * CFrame.new(x, 2.5, z), "#1f2338", "plastic")
				part("Cylinder", v(1.9, 2.4, 2.4), plough * CFrame.new(x, 2.5, z), "#ff8a2c", "metal")
			end
		end
	end)
	local lamps = { part("Block", v(2.4, 1.6, 1.6), plough, "#ffb02c", "neon"), part("Block", v(2.4, 1.6, 1.6), plough, "#ffb02c", "neon") }
	local spray: { Kit.Picture } = {}
	for i = 1, 5 do
		spray[i] = b.puff("stormpuff", plough, 16, 13, hex("#eef5ff"), 0.4)
	end
	local moving: { { from: number, lane: number, speed: number, car: Kit.Group } } = {}
	for _, c in { { 78, 9.5, 44, "scatto" }, { 236, -9.5, 60, "rattler" } } do
		local g = b.car(c[4] :: string, path.road(c[1] :: number))
		if g then
			table.insert(moving, { from = c[1] :: number, lane = c[2] :: number, speed = c[3] :: number, car = g })
		end
	end

	-- ── The avalanche: great lumps of it bounding down over the road, just behind and just ahead ──
	type Lump = { g: Kit.Group, s: number, at: number, k: number, size: number, dust: Kit.Picture }
	local lumps: { Lump } = {}
	for i = 1, if b.low then 12 else 26 do
		local size = 5 + 11 * hash(i, 61) ^ 1.4
		local s = 90 + (brink - 110) * (i / (if b.low then 12 else 26))
		local g = b.group(CFrame.identity, function()
			part("Block", v(size, size, size), CFrame.identity, SNOW[i % 4 + 1], "plastic")
			part("Block", v(size, size, size), CFrame.Angles(0.785, 0.4, 0.785), SNOW[(i + 1) % 4 + 1], "plastic")
			part("Block", v(size * 0.6, size * 0.6, size * 1.3), CFrame.Angles(0.4, 0.9, 0.2), STONE[i % 4 + 1], "slate")
		end)
		-- (Timed to the camera: over the road a moment before it gets there, or as it's gone by.)
		table.insert(lumps, { g = g, s = s, at = 0.16 + 0.34 * hash(i, 62), k = i, size = size, dust = b.puff("stormpuff", CFrame.new(0, -900, 0), size * 3.2, size * 2.2, hex("#eef5ff"), 0.4) })
	end

	-- ── Over the edge: the valley, the frozen lake and the palace ──
	local edge = path.flat(brink)
	local DOWN = -120
	part("Block", v(70, 120, 30), edge * CFrame.new(8, -70, 10), STONE[2], "slate")
	part("Block", v(1900, 4, 1700), edge * CFrame.new(0, DOWN - 3, -800), "#a9c2e6", "plastic")
	local lake = edge * CFrame.new(0, DOWN, -430)
	for i = 0, 5 do
		-- (Ice: broad plates round one middle, so its shore isn't straight.)
		part("Block", v(520 + 50 * hash(i, 71), 1 + i * 0.03, 270 + 40 * hash(i, 72)), lake * CFrame.Angles(0, i * math.pi / 6, 0), "#5f9fe0", "plastic").Reflectance = 0.16
	end
	for i = 1, if b.low then 14 else 34 do
		-- Cracks and drifts on it.
		local a, r = hash(i, 73) * 6.28, 30 + 210 * hash(i, 74)
		part("Block", v(20 + 60 * hash(i, 75), 0.5, 0.8), lake * CFrame.new(math.cos(a) * r, 0.7, math.sin(a) * r) * CFrame.Angles(0, hash(i, 76) * 6, 0), "#d5ecff", "plastic")
	end
	for i = 1, 14 do
		local a = (i - 7.5) / 7
		Kit.mountain(b, edge * CFrame.new(a * 980, DOWN - 20, -900 - 200 * (1 - a * a) + 90 * hash(i, 77)), 470 + 190 * hash(i, 78), (300 + 260 * hash(i, 79)) * (0.75 + 0.5 * math.abs(a)), STONE, i + 30, SNOW)
	end
	for i = 1, if b.low then 18 else 34 do
		local side = if i % 2 == 0 then 1 else -1
		Kit.fir(b, edge * CFrame.new(side * (190 + 280 * hash(i, 81)), DOWN - 2, -140 - 460 * hash(i, 82)), 34 + 34 * hash(i, 83), FIR[i % 3 + 1], i, true)
	end
	-- The palace: towers of ice, tallest in the middle, lit from inside.
	local hall = edge * CFrame.new(0, DOWN, -520)
	for i = 0, 2 do
		part("Block", v(452 - 14 * i, 9, 214 - 14 * i), hall * CFrame.new(0, 4 + 7 * i, 0), if i % 2 == 0 then "#8fb4e4" else "#a9c8ee", "plastic")
	end
	for i = 0, 5 do
		-- (Steps up to its gate, off the ice.)
		part("Block", v(76 - 4 * i, 4, 10), hall * CFrame.new(0, 1 + 3.6 * i, 150 - 9 * i), if i % 2 == 0 then "#dff2ff" else "#c4def6", "plastic")
	end
	local BIG = 1.75
	local ICE = { "#8fc8f8", "#6fb0f0", "#a9dcff" }
	for i, q in { { 0, 0, 40, 200 }, { -44, 12, 28, 138 }, { 44, 12, 28, 146 }, { -82, 26, 22, 96 }, { 82, 26, 22, 90 }, { -24, 38, 17, 104 }, { 24, 38, 17, 100 }, { -112, 14, 15, 64 }, { 112, 14, 15, 70 } } do
		local at = hall * CFrame.new(q[1] * BIG, 18, q[2] * BIG)
		local w, h = q[3] * BIG, q[4] * BIG
		for e = 0, 1 do
			local turned = at * CFrame.Angles(0, e * math.pi / 4, 0)
			part("Block", v(w, h, w), turned * CFrame.new(0, h / 2, 0), ICE[(i + e) % 3 + 1], "plastic")
			part("Block", v(w * 1.16, 3, w * 1.16), turned * CFrame.new(0, h, 0), "#dff2ff", "plastic")
			part("Block", v(w * 1.08, 2, w * 1.08), turned * CFrame.new(0, h * 0.55, 0), "#dff2ff", "plastic")
			Kit.peak(b, turned * CFrame.new(0, h, 0), w * 1.1, w * 2.1, { ICE[(i + e) % 3 + 1], "#4f8fe0", "#c9ecff" }, "plastic")
		end
		part("Block", v(1, w * 0.9, 1), at * CFrame.new(0, h + w * 2.4, 0), "#dff2ff", "metal")
		b.glows(part("Block", v(0.6, w * 0.3, w * 0.5), at * CFrame.new(0, h + w * 2.6, w * 0.27), "#ffffff", "neon"))
		-- (Tall windows, pointed.)
		for y = 1, math.floor(h / 26) do
			for x = -1, 1 do
				local win = at * CFrame.new(x * w * 0.17, y * 24 - 6, w * 0.707 + 0.3)
				part("Block", v(w * 0.07, 11, 1), win, "#ffe3a0", "neon")
				part("Block", v(w * 0.05, w * 0.05, 1), win * CFrame.new(0, 5.5, 0) * CFrame.Angles(0, 0, math.pi / 4), "#ffe3a0", "neon")
			end
		end
	end
	for x = -180, 180, 20 do
		part("Block", v(18, 26, 6), hall * CFrame.new(x, 28, 92), ICE[(x // 20) % 3 + 1], "plastic")
		part("Block", v(9, 6, 7), hall * CFrame.new(x, 44, 92), "#dff2ff", "plastic")
	end
	part("Block", v(17, 24, 7), hall * CFrame.new(0, 26, 93), "#ffe3a0", "neon")
	b.puff("glow", hall * CFrame.new(0, 140, 110), 900, 620, hex("#8fd0ff"), 0.45)
	b.pool("glow", lake * CFrame.new(0, 1.6, 60), 200, 260, hex("#ffdf9a"), 0.35)
	-- The northern lights: curtains of soft light, folding.
	local folds: { { q: Kit.Picture, k: number, i: number } } = {}
	local HUES = { "#3cf0a0", "#46d8f0", "#a06bff" }
	local each = if b.low then 14 else 26
	for k = 1, 3 do
		for i = 1, each do
			table.insert(folds, { k = k, i = i, q = b.puff("glow", CFrame.identity, 4400 / each, 300 + 130 * hash(i, k + 90), hex(HUES[k]), 0.5) })
		end
	end
	for i = 1, if b.low then 30 else 80 do
		local size = 1.5 + 2.5 * hash(i, 91) ^ 2
		part("Block", v(size, size, size), edge * CFrame.new((hash(i, 92) - 0.5) * 1700, 240 + 480 * hash(i, 93), -1080 + 60 * hash(i, 94)), "#ffffff", "neon")
	end

	-- ── The snow ──
	local flakes: { BasePart } = {}
	for i = 1, if b.low then 80 else 170 do
		local size = 0.2 + 0.34 * hash(i, 95) ^ 2
		flakes[i] = part("Block", v(size, size, size), CFrame.new(0, -900, 0), "#f4f9ff", "neon", 0.1)
	end
	local gusts: { { p: Kit.Picture, k: number } } = {}
	for i = 1, if b.low then 6 else 12 do
		gusts[i] = { k = i, p = b.puff("stormpuff", CFrame.new(0, -900, 0), 60, 34, hex("#dbe9ff"), 0.6) }
	end

	local AWAY = CFrame.new(0, -900, 0)
	local function pose(m: Kit.Moment)
		local t = m.t
		local gone = m.since > 0.2
		local s = 150 + 30 * math.max(-1, t)
		local at = if gone then AWAY else path.road(s) * CFrame.new(13, 0, 0)
		m.carry(ploughs, at)
		for i, p in lamps do
			m.move(p, at * CFrame.new(if i == 1 then -3 else 3, 16.6, -7) * CFrame.Angles(0, t * 9, 0))
		end
		for i, q in spray do
			local k = (t * 1.7 + i / 5) % 1
			m.move(q.part, at * CFrame.new(8 + 15 * k, 3 + 13 * k - 10 * k * k, -14 + 12 * k))
			q.img.ImageTransparency = 0.35 + 0.65 * k
		end
		for _, c in moving do
			local on = c.from + c.speed * math.max(-1, t)
			m.carry(c.car, if on < brink - 14 and not gone then path.road(on) * CFrame.new(c.lane, 0, 0) else AWAY)
		end
		for _, q in lumps do
			-- (Counted in how far off the camera is, so each crosses in front of you whatever the speed.)
			local gap = (q.s - m.d) / math.max(80, m.speed) -- seconds till you're there
			local k = seg(q.at + 0.75 - gap, 0, 1.5)
			if k <= 0 or k >= 1 or gone then
				m.carry(q.g, AWAY)
				m.move(q.dust.part, AWAY)
			else
				local x = 62 - 130 * k
				-- (Down the wall, a bounce on the road, and over the side.)
				local y = if x > 24 then (x - 24) * 1.35 else (if x > -26 then 11 * math.abs(math.sin((x - 24) / 50 * math.pi)) else -(((-26 - x) / 8) ^ 2))
				local here = path.flat(q.s) * CFrame.new(x, y + q.size * 0.55, 0)
				m.carry(q.g, here * CFrame.Angles(0.3 * q.k, 0, k * 13))
				m.move(q.dust.part, path.flat(q.s) * CFrame.new(x + 7, y + 2 + q.size * 1.05, 1))
				q.dust.img.ImageTransparency = 0.35 + 0.4 * k
			end
		end
		for _, q in folds do
			if not (m.due(q.i)) then
				continue
			end
			local along = (q.i - 0.5) / each
			local x = (along - 0.5) * 2100
			local z = -1040 + q.k * 24 + 60 * math.sin(x * 0.006 + t * 0.35 + q.k * 2)
			local y = 250 + q.k * 92 + 60 * math.sin(x * 0.0046 + t * 0.3 + q.k) + 20 * math.sin(x * 0.015 - t * 0.9)
			m.move(q.q.part, edge * CFrame.new(x, y, z))
			-- (Brighter here and there along it, and gone to nothing at its ends.)
			q.q.img.ImageTransparency = 1 - (0.42 + 0.24 * math.sin(x * 0.011 + t * 0.8 + q.k * 3)) * math.sin(math.pi * along)
		end
		local eye = m.cam.Position
		-- (Thick on the pass, and only a little of it still coming down over the valley.)
		local drift = v(-34, -16, 22)
		for i, p in flakes do
			if not (m.due(i)) then
				continue
			end
			m.move(p, if m.since > 0 and i % 3 ~= 0 and i > #flakes * (1 - m.since) then AWAY else CFrame.new(Kit.air(i, eye, t, drift, v(76, 50, 110), 9)) * CFrame.Angles(t * 3 + i, i, 0))
		end
		for _, q in gusts do
			if not (m.due(q.k)) then
				continue
			end
			m.move(q.p.part, CFrame.new(Kit.air(q.k + 400, eye, t, v(-60, -4, 30), v(150, 30, 260), 34) + v(0, 24, 0)))
			q.p.img.ImageTransparency = 0.6 + 0.4 * seg(m.since, -0.35, 0.3)
		end
	end
	local function sway(d: number): number
		local x = 0
		for _, q in { { 96, -7 }, { 196, -8 }, { 300, 8 }, { 410, -7 } } do
			x += q[2] * math.exp(-((d - q[1]) / 36) ^ 2)
		end
		return x * (1 - smooth(seg(d, brink - 60, brink)))
	end
	return path, pose, sway
end

return {
	time = 3.1,
	speed = { 70, 330 },
	fov = { 66, 99 },
	height = 7,
	shake = 1.2,
	look = {
		ambient = hex("#a9b6d8"),
		brightness = 0.7,
		exposure = 0.1,
		bloom = 0.7,
		threshold = 1.35,
		saturation = 0.12,
		contrast = 0.14,
		fog = hex(FOG),
		fogStart = 160,
		fogEnd = 1500,
	},
	new = new,
} :: Kit.Set
