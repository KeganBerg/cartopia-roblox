--!strict
-- The Empyrean Seraph's own place (1 in a quintillion): a marble road climbing out of the storm into the
-- morning, under arches and past golden temples on the clouds, to gates as tall as towers. They swing
-- open as it arrives, and wings the size of the sky unfold behind the car.

local Kit = require(script.Parent.Kit)
local hex, hash, seg, smooth = Kit.hex, Kit.hash, Kit.seg, Kit.smooth

local GOLD = "#f5b83a"
local MARBLE = { "#fff6ea", "#f4e6dc", "#fffaf2" }
local SLAB = 22

local function v(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

local function new(b: Kit.Build, run: number): (Kit.Path, (Kit.Moment) -> (), nil)
	local part, low = b.part, b.low
	local AWAY = CFrame.new(0, -900, 0)
	local stop = run - 24
	local path = Kit.path({
		{ long = 120, climb = 6 },
		{ long = 200, turn = 46, climb = 22 },
		{ long = 220, turn = -66, climb = 24 },
		{ long = 240, turn = 36, climb = 10 },
		{ long = math.max(60, stop - 900), turn = -16, climb = 8 },
		{ long = 120, climb = 0 },
		{ long = 200, climb = 0 },
	})

	-- ---- The road: marble edged in gold, each piece settling down out of the light ----
	local slabs: { { s: number, g: Kit.Group, home: CFrame, k: number } } = {}
	for i = -1, math.floor(stop / SLAB) do
		local s = i * SLAB + SLAB / 2
		local at = path.at(math.max(0, s)) * CFrame.new(0, 0, if s < 0 then -s else 0)
		table.insert(slabs, { s = s, home = at, k = i, g = b.group(at, function()
			part("Block", v(44, 2, SLAB - 0.5), at * CFrame.new(0, -1, 0), "#e9d6cf", "plastic")
			for x = -14, 14, 14 do
				part("Block", v(12.8, 0.12, SLAB - 2), at * CFrame.new(x, 0.03, 0), MARBLE[(i + x // 14) % 3 + 1], "plastic")
			end
			part("Wedge", v(40, 8, SLAB / 2), at * CFrame.new(0, -6, -SLAB / 4) * CFrame.Angles(math.pi, 0, 0), "#dcc6c4", "plastic")
			part("Wedge", v(40, 8, SLAB / 2), at * CFrame.new(0, -6, SLAB / 4) * CFrame.Angles(math.pi, math.pi, 0), "#d2bab9", "plastic")
			for side = -1, 1, 2 do
				part("Block", v(1.8, 1.5, SLAB - 0.5), at * CFrame.new(side * 21.4, 0.4, 0), GOLD, "metal")
				b.glows(part("Block", v(0.5, 0.4, SLAB - 0.5), at * CFrame.new(side * 20, 0.2, 0), "#ffffff", "neon"))
				-- (A balustrade: short turned posts under a rail.)
				part("Block", v(1.6, 0.9, SLAB - 0.5), at * CFrame.new(side * 21.4, 5.4, 0), MARBLE[1], "plastic")
				for z = -8, 8, if low then 8 else 4 do
					part("Cylinder", v(4, 1, 1), at * CFrame.new(side * 21.4, 3.1, z) * CFrame.Angles(0, 0, math.pi / 2), MARBLE[2], "plastic")
				end
			end
			if i % 2 == 0 then
				-- (A gold feather laid in the stone, pointing on.)
				part("Block", v(1.1, 0.08, 9), at * CFrame.new(0, 0.1, 1), GOLD, "metal")
				for side = -1, 1, 2 do
					for z = -2, 4, 2 do
						part("Block", v(0.5, 0.08, 3.4), at * CFrame.new(side * 1.2, 0.1, z) * CFrame.Angles(0, side * 0.65, 0), GOLD, "metal")
					end
				end
			end
		end) })
	end

	-- ---- Arches over the road: marble columns, a round arch of wedges, a gold sunburst at its crown ----
	local function column(at: CFrame, h: number, w: number)
		part("Block", v(w * 1.7, w * 0.6, w * 1.7), at * CFrame.new(0, w * 0.3, 0), MARBLE[2], "plastic")
		part("Cylinder", v(h, w, w), at * CFrame.new(0, h / 2, 0) * CFrame.Angles(0, 0, math.pi / 2), MARBLE[1], "plastic")
		if not low then
			for i = 0, 3 do
				part("Block", v(w * 1.02, h * 0.9, w * 0.16), at * CFrame.new(0, h / 2, 0) * CFrame.Angles(0, i * math.pi / 4, 0), MARBLE[2], "plastic")
			end
		end
		part("Block", v(w * 1.3, w * 0.35, w * 1.3), at * CFrame.new(0, h - w * 0.4, 0), GOLD, "metal")
		part("Block", v(w * 1.8, w * 0.7, w * 1.8), at * CFrame.new(0, h + w * 0.1, 0), MARBLE[3], "plastic")
	end
	for i = 1, math.floor((stop - 120) / 118) do
		local at = path.at(70 + (i - 1) * 118)
		for side = -1, 1, 2 do
			column(at * CFrame.new(side * 29, -3, 0), 38, 5.4)
		end
		for j = 0, 10 do
			local a = math.pi * j / 10
			part("Block", v(10.4, 5, 6.4), at * CFrame.new(math.cos(a) * 29, 36 + math.sin(a) * 24, 0) * CFrame.Angles(0, 0, a + math.pi / 2), MARBLE[j % 2 + 1], "plastic")
			part("Block", v(9.4, 1, 7.4), at * CFrame.new(math.cos(a) * 31.8, 36 + math.sin(a) * 26.8, 0) * CFrame.Angles(0, 0, a + math.pi / 2), GOLD, "metal")
		end
		for j = -3, 3 do
			part("Wedge", v(1.4, 13 - math.abs(j) * 1.6, 3), at * CFrame.new(0, 64, 0) * CFrame.Angles(0, 0, j * 0.36) * CFrame.new(0, 7, 0), if j % 2 == 0 then GOLD else "#ffe08a", "metal")
		end
		-- (Long banners off the columns.)
		for side = -1, 1, 2 do
			part("Block", v(5, 19, 0.4), at * CFrame.new(side * 29, 20, 3.4), "#f2e2ff", "plastic")
			b.glows(part("Block", v(1, 19, 0.5), at * CFrame.new(side * 29, 20, 3.5), "#ffffff", "neon"))
		end
	end

	-- ---- Temples on the clouds ----
	local function temple(at: CFrame, w: number, k: number)
		for i = 0, 2 do
			part("Block", v(w * (1.3 - 0.1 * i), w * 0.05, w * (1.05 - 0.1 * i)), at * CFrame.new(0, w * 0.05 * i, 0), MARBLE[i + 1], "plastic")
		end
		local h = w * 0.55
		for side = -1, 1, 2 do
			for i = 0, if low then 2 else 4 do
				local x = (i / (if low then 2 else 4) - 0.5) * w
				part("Cylinder", v(h, w * 0.085, w * 0.085), at * CFrame.new(x, w * 0.1 + h / 2, side * w * 0.38) * CFrame.Angles(0, 0, math.pi / 2), MARBLE[1], "plastic")
			end
		end
		part("Block", v(w * 0.7, h, w * 0.5), at * CFrame.new(0, w * 0.1 + h / 2, 0), "#ffe7b0", "neon")
		part("Block", v(w * 1.14, w * 0.09, w * 0.92), at * CFrame.new(0, w * 0.13 + h, 0), MARBLE[3], "plastic")
		part("Block", v(w * 1.16, w * 0.025, w * 0.94), at * CFrame.new(0, w * 0.18 + h, 0), GOLD, "metal")
		if k % 2 == 0 then
			part("Ball", v(w * 0.72, w * 0.72, w * 0.72), at * CFrame.new(0, w * 0.2 + h, 0), GOLD, "metal")
			for i = 0, 3 do
				part("Block", v(w * 0.74, w * 0.5, w * 0.03), at * CFrame.new(0, w * 0.27 + h, 0) * CFrame.Angles(0, i * math.pi / 4, 0), "#ffdf8a", "metal")
			end
			part("Block", v(w * 0.03, w * 0.34, w * 0.03), at * CFrame.new(0, w * 0.7 + h, 0), "#fff3c8", "metal")
		else
			for side = -1, 1, 2 do
				part("Wedge", v(w * 1.14, w * 0.24, w * 0.46), at * CFrame.new(0, w * 0.31 + h, side * w * 0.23) * CFrame.Angles(0, if side > 0 then math.pi else 0, 0), MARBLE[2], "plastic")
			end
		end
	end
	for k = 1, math.floor(run / 112) do
		local s = 110 + (k - 1) * 112
		local side = if k % 2 == 0 then -1 else 1
		temple(path.flat(s) * CFrame.new(side * (105 + 60 * hash(k, 3)), -30 + 52 * hash(k, 4), 0) * CFrame.Angles(0, side * 0.5, 0), 50 + 22 * hash(k, 5), k)
	end

	-- ---- The end: the gates, and the wings behind them ----
	local last = path.flat(run)
	local gate = last * CFrame.new(0, -8, -190)
	local DOOR_W, DOOR_H = 92, 250
	for side = -1, 1, 2 do
		column(gate * CFrame.new(side * (DOOR_W + 22), -60, 0), DOOR_H + 84, 34)
		part("Ball", v(44, 44, 44), gate * CFrame.new(side * (DOOR_W + 22), DOOR_H + 58, 0), GOLD, "metal")
	end
	local doors: { { g: Kit.Group, hinge: CFrame, side: number } } = {}
	for side = -1, 1, 2 do
		local hinge = gate * CFrame.new(side * DOOR_W, 0, 0)
		table.insert(doors, { hinge = hinge, side = side, g = b.group(hinge, function()
			local mid = hinge * CFrame.new(-side * DOOR_W / 2, DOOR_H / 2 - 50, 0)
			part("Block", v(DOOR_W - 1, DOOR_H, 7), mid, "#e0a12c", "metal")
			for j = 0, 4 do
				part("Block", v(DOOR_W - 12, DOOR_H / 5 - 9, 3), mid * CFrame.new(0, (j - 2) * DOOR_H / 5, 3.6), if j % 2 == 0 then "#ffd46a" else "#f9c34a", "metal")
				part("Block", v(DOOR_W - 26, DOOR_H / 5 - 22, 3), mid * CFrame.new(0, (j - 2) * DOOR_H / 5, 5), "#c98620", "metal")
				-- (A wing worked in relief on each panel.)
				for f = 0, 5 do
					Kit.feather(b, mid * CFrame.new(side * 22, (j - 2) * DOOR_H / 5 - 8, 7) * CFrame.Angles(0, 0, side * (0.25 + f * 0.24)), 26 - f * 2, 6, "#ffe39a", "#fff3cf", "metal")
				end
			end
		end) })
	end
	local wings: { { g: Kit.Group, k: number, side: number } } = {}
	local heart = last * CFrame.new(0, -30, -520)
	local many = if low then 9 else 15
	for side = -1, 1, 2 do
		for tier = 1, 3 do
			for i = 1, many do
				local k = (i - 1) / (many - 1)
				table.insert(wings, { side = side, k = k + (tier - 1) * 10, g = b.group(CFrame.identity, function()
					Kit.feather(b, CFrame.identity, ({ 270, 150, 74 })[tier] * (1 - 0.34 * k), ({ 40, 34, 30 })[tier] - 8 * k, if tier == 2 then (if i % 2 == 0 then "#ffdf98" else "#ffd27c") elseif i % 2 == 0 then "#ffffff" else "#e9ecfb", if tier == 2 then "#eeb044" else "#cdd3f0", "plastic")
				end) })
			end
		end
	end

	-- ---- The sun, light through the cloud, the cloud itself ----
	local sun = last * CFrame.new(0, 60, -900)
	part("Ball", v(360, 360, 360), sun, "#fff2b8", "neon")
	b.puff("glow", sun * CFrame.new(0, 0, 200), 1700, 1700, hex("#ffd98a"), 0.1)
	b.puff("glow", sun * CFrame.new(0, -150, 190), 2500, 760, hex("#ffb98a"), 0.1)
	local shafts: { { p: BasePart, k: number } } = {}
	for i = 1, if low then 7 else 13 do
		table.insert(shafts, { k = i, p = part("Wedge", v(3, 1000, 50 + 40 * hash(i, 8)), AWAY, "#fff0b0", "neon", 0.86) })
	end
	local near: { { q: Kit.Picture, s: number, x: number, y: number, k: number } } = {}
	for i = 1, if low then 34 else 84 do
		-- (Thick and dark at the foot of the climb, thinning into gold above it.)
		local u = hash(i, 11)
		local color = hex("#6f6a9c"):Lerp(hex(({ "#ffffff", "#ffe2c0", "#ffd0c4" })[i % 3 + 1]), math.clamp(u * 2.6, 0, 1))
		table.insert(near, { k = i, s = u * (run + 300), x = (if i % 2 == 0 then 1 else -1) * (80 + 330 * hash(i, 12)), y = -70 - 60 * hash(i, 13) + (if u < 0.34 then 90 * hash(i, 14) else 0), q = b.puff("stormpuff", AWAY, 230 + 190 * hash(i, 15), 120 + 90 * hash(i, 16), color, 0.06) })
	end
	for i = 1, if low then 12 else 26 do
		b.puff("stormpuff", last * CFrame.new((i - 13) * 110, -110 + 46 * hash(i, 17), -260 - 560 * hash(i, 18)), 460, 220, hex(({ "#ffffff", "#ffe6c8", "#ffd2c0" })[i % 3 + 1]), 0.05)
	end

	-- ---- Feathers on the air ----
	local falling: { Kit.Group } = {}
	for i = 1, if low then 16 else 38 do
		falling[i] = b.group(CFrame.identity, function()
			Kit.feather(b, CFrame.identity, 5 + 4 * hash(i, 21), 2, if i % 4 == 0 then "#ffe39a" else "#ffffff", "#ffeec2", "plastic")
		end)
	end
	local sparks: { BasePart } = {}
	for i = 1, if low then 30 else 80 do
		sparks[i] = part("Block", v(0.5, 0.5, 1.6), AWAY, if i % 3 == 0 then "#ffffff" else "#ffd76a", "neon")
	end

	local function pose(m: Kit.Moment)
		local t, d, since = m.t, m.d, m.since
		local lead = 130 + m.speed * 0.4
		for _, q in slabs do
			local gap = q.s - d
			if gap > lead + 360 then
				m.carry(q.g, AWAY)
			elseif gap > -80 then
				local k = seg(gap, lead * 0.5, lead + 350) ^ 1.6
				m.carry(q.g, q.home * CFrame.new((hash(q.k, 31) - 0.5) * 160 * k, 260 * k, 0) * CFrame.Angles(k * 1.3 * (hash(q.k, 32) - 0.5), k * 2 * (hash(q.k, 33) - 0.5), k * 1.6 * (hash(q.k, 34) - 0.5)))
			end
		end
		-- The gates: they shudder, then swing wide.
		local open = smooth(seg(since, -0.5, 1.1))
		for _, q in doors do
			m.carry(q.g, q.hinge * CFrame.Angles(0, q.side * (1.95 * open), 0) * CFrame.new(0, 0, math.sin(t * 50) * 0.5 * seg(m.u, 0.7, 1) * (1 - open)))
		end
		-- The wings unfold, feather after feather, and beat slowly.
		local beat = math.sin(math.max(0, since) * 1.5) * 0.07
		for i, q in wings do
			if since < -0.9 then
				m.carry(q.g, AWAY)
			elseif since < 2.6 or m.due(i) then
				-- (The tip's feathers reach up and out; each one in from it hangs lower, from an arm that arches
				-- off the shoulder. Two shorter rows lie over the quills.)
				local row = q.k // 10
				local k = q.k % 10
				local out = 1 - (1 - seg(since, -0.25 + 0.05 * k, 0.95 + 0.5 * k)) ^ 3
				local j = (1 - k) * out
				local root = Vector3.new(q.side * (34 + 196 * j), (128 * math.sin(j * 1.9) + beat * 260 * j) * out, row * 7)
				local fan = (0.78 + 1.75 * k) * out + 0.12 * k + beat * (1 - k)
				m.carry(q.g, heart * CFrame.new(root) * CFrame.Angles(0, 0, -q.side * fan) * CFrame.new(0, 0, -k * 6))
			end
		end
		for _, q in shafts do
			local a = (q.k - (#shafts + 1) / 2) * 0.23 + math.sin(t * 0.2 + q.k) * 0.05
			m.move(q.p, sun * CFrame.Angles(0, 0, a) * CFrame.new(0, 640, 40) * CFrame.Angles(0, math.pi / 2, 0))
		end
		for _, q in near do
			local gap = (q.s - d) % (run + 300)
			if m.due(q.k) then
				m.move(q.q.part, path.flat(math.min(d + gap - 60, run + 240)) * CFrame.new(q.x, q.y, 0))
			end
		end
		for i, g in falling do
			if m.due(i) then
				local at = Kit.air(i, m.cam.Position, t, Vector3.new(4, -9, 2), Vector3.new(170, 110, 220), 14)
				m.carry(g, CFrame.new(at) * CFrame.Angles(t * 0.8 + i, t * 0.6 + i * 2, math.sin(t + i) * 1.2))
			end
		end
		for i, p in sparks do
			if m.due(i) then
				m.move(p, CFrame.new(Kit.air(i + 200, m.cam.Position, t, Vector3.new(0, 12, 0), Vector3.new(130, 90, 240), 10)) * m.cam.Rotation)
			end
		end
	end
	return path, pose, nil
end

return {
	time = 5.8,
	speed = { 70, 430 },
	fov = { 66, 104 },
	height = 8,
	shake = 1.5,
	look = {
		ambient = hex("#dcd6e6"),
		brightness = 1.15,
		exposure = 0.05,
		bloom = 0.65,
		threshold = 1.3,
		saturation = 0.1,
		contrast = 0.12,
		fog = hex("#7f9be6"),
		fogStart = 380,
		fogEnd = 1700,
	},
	new = new,
} :: Kit.Set
