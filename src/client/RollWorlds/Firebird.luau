--!strict
-- The Ignara Phoenix's own place: a road across a burnt-out desert at sunset, past the ruins of a city of
-- towers, with a bird of fire the size of a street keeping pace overhead. It folds its wings and dives
-- into the ground ahead; and as the ride arrives it comes up again out of its own ashes.

local Kit = require(script.Parent.Kit)
local hex, hash, seg, smooth = Kit.hex, Kit.hash, Kit.seg, Kit.smooth

local FIRE = { "#ffd34d", "#ffa02e", "#ff6a2a", "#ff3d2e", "#d81e3c" }
local ASH = { "#4a3240", "#3d2936", "#58404a" }
local RUIN = { "#7a4b4a", "#8d5a50", "#6a4044" }

local function v(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

local function new(b: Kit.Build, run: number): (Kit.Path, (Kit.Moment) -> (), nil)
	local part, low = b.part, b.low
	local AWAY = CFrame.new(0, -900, 0)
	local path = Kit.path({
		{ long = 120 },
		{ long = 190, turn = -48, climb = 5 },
		{ long = 210, turn = 64, climb = -6 },
		{ long = 210, turn = -44, climb = 6 },
		{ long = math.max(60, run - 830), turn = 20, climb = -3 },
		{ long = 120, climb = 0 },
		{ long = 300, climb = 0 },
	})
	Kit.road(b, path, -30, run + 60, 42, "#3f2c3a", "#ffb03a")
	for i = -1, math.floor((run + 60) / 20) do
		local at = path.road(math.max(0, i * 20 + 10))
		for side = -1, 1, 2 do
			b.glows(part("Block", v(0.5, 0.5, 20.6), at * CFrame.new(side * 20.8, 0.2, 0), "#ffffff", "neon"))
			part("Block", v(7, 3.4, 21), at * CFrame.new(side * 24.4, -1.4, 0) * CFrame.Angles(0, 0, -side * 0.24), ASH[i % 3 + 1], "slate")
			part("Block", v(110, 3, 22), at * CFrame.new(side * 80, -6.5 - 2 * hash(i, 1), 0) * CFrame.Angles(0, 0, side * (0.06 - 0.1 * hash(i, 2))), ASH[(i + 1) % 3 + 1], "slate")
			if i % 2 == 0 then
				-- (Cracks still alight.)
				part("Block", v(1.4, 0.4, 15 + 12 * hash(i, 3)), at * CFrame.new(side * (36 + 28 * hash(i, 4)), -3.6, 0) * CFrame.Angles(0, (hash(i, 5) - 0.5) * 2.4, side * 0.02), FIRE[i % 3 + 1], "neon")
			end
		end
	end

	-- ---- Dunes, and the towers that stood on them: broken columns, arches, a stair to nowhere ----
	for k = 1, math.floor(run / 46) do
		local s = 30 + (k - 1) * 46
		local side = if k % 2 == 0 then -1 else 1
		local at = path.flat(s) * CFrame.new(side * (62 + 50 * hash(k, 11)), -8, 0) * CFrame.Angles(0, hash(k, 12) * 6, 0)
		local kind = k % 4
		if kind == 0 then
			for j = 0, if low then 2 else 4 do
				local h = 20 + 42 * hash(k, 13 + j)
				local foot = at * CFrame.new(j * 13 - 26, 0, 0)
				part("Cylinder", v(h, 7, 7), foot * CFrame.new(0, h / 2, 0) * CFrame.Angles(0, 0, math.pi / 2 + (hash(k, 18 + j) - 0.5) * 0.16), RUIN[j % 3 + 1], "slate")
				part("Block", v(9, 3, 9), foot * CFrame.new(0, 1, 0), RUIN[(j + 1) % 3 + 1], "slate")
				part("Wedge", v(7, 5, 7), foot * CFrame.new(0, h + 1.6, 0) * CFrame.Angles(0, j, 0), RUIN[j % 3 + 1], "slate")
			end
			part("Block", v(30, 5, 8), at * CFrame.new(-14, 26, 0) * CFrame.Angles(0, 0, 0.34), RUIN[2], "slate")
		elseif kind == 1 then
			local w, h = 24, 90 + 50 * hash(k, 23)
			for e = 0, 1 do
				part("Block", v(w, h, w), at * CFrame.new(0, h / 2 - 6, 0) * CFrame.Angles(0.05, e * math.pi / 4, 0.1), RUIN[e + 1], "slate")
			end
			part("Wedge", v(w, 26, w), at * CFrame.Angles(0.05, 0, 0.1) * CFrame.new(0, h + 6, 0), RUIN[3], "slate")
			for j = 1, if low then 3 else 6 do
				part("Block", v(5, 9, 1), at * CFrame.Angles(0.05, (j % 2) * math.pi, 0.1) * CFrame.new((hash(k, 24 + j) - 0.5) * 12, j * h / 7.5, w / 2 + 0.2), FIRE[j % 2 + 2], "neon")
			end
		elseif kind == 2 then
			for j = 0, 8 do
				local a = math.pi * j / 8
				if j ~= 5 then
					part("Block", v(13, 7, 11), at * CFrame.new(math.cos(a) * 30, 18 + math.sin(a) * 30, 0) * CFrame.Angles(0, 0, a + math.pi / 2), RUIN[j % 3 + 1], "slate")
				end
			end
			for e = -1, 1, 2 do
				part("Block", v(10, 30, 12), at * CFrame.new(e * 30, 4, 0), RUIN[2], "slate")
			end
		else
			Kit.crag(b, at * CFrame.new(side * 10, -6, 0), 46, 50 + 40 * hash(k, 30), "#5a3a44", k, FIRE[3])
		end
	end
	-- Burning braziers by the road, and a rib cage or two to drive through.
	for k = 1, math.floor((run - 60) / 52) do
		local at = path.flat(40 + k * 52)
		for side = -1, 1, 2 do
			local foot = at * CFrame.new(side * 27, -2, 0)
			part("Block", v(3, 12, 3), foot * CFrame.new(0, 5, 0), "#2c1c26", "metal")
			part("Block", v(8, 2.4, 8), foot * CFrame.new(0, 11.6, 0) * CFrame.Angles(0, math.pi / 4, 0), "#c98a34", "metal")
			Kit.peak(b, foot * CFrame.new(0, 12.6, 0), 6, 10, { FIRE[2], FIRE[3], FIRE[1] }, "neon")
			Kit.peak(b, foot * CFrame.new(0, 12.6, 0) * CFrame.Angles(0, 0.7, 0), 4, 14, { FIRE[1], FIRE[2] }, "neon", 0.2)
		end
	end
	for _, s in { 250, 300, 350, 640, 690, 740 } do
		if s < run - 160 then
			local at = path.flat(s)
			for side = -1, 1, 2 do
				local was = v(side * 30, -6, 0)
				for j = 1, 6 do
					local a = j / 6 * 1.45
					local to = v(side * (30 + 12 * math.sin(a * 1.5) - 30 * (1 - math.cos(a))), -6 + 62 * math.sin(a), 0)
					local way = to - was
					part("Block", v(5.4 - 0.6 * j, way.Magnitude + 1.2, 5 - 0.5 * j), at * CFrame.new((was + to) / 2) * CFrame.Angles(0, 0, math.atan2(-way.X, way.Y)), if j % 2 == 0 then "#f2dcc2" else "#e4c9ac", "plastic")
					was = to
				end
			end
		end
	end

	-- ---- The sun going down, and dunes against it ----
	local last = path.flat(run)
	local sun = last * CFrame.new(0, 130, -1240)
	part("Ball", v(620, 620, 620), sun, "#ffca5a", "neon")
	b.puff("glow", sun * CFrame.new(0, 0, 330), 2100, 1900, hex("#ff9a4a"), 0.45)
	for i = 1, if low then 12 else 26 do
		b.puff("stormpuff", last * CFrame.new((i - 13) * 120, 130 + 320 * hash(i, 41), -900 - 200 * hash(i, 42)), 420, 90, hex(({ "#ff7a5a", "#c23a62", "#ffb070" })[i % 3 + 1]), 0.35)
	end
	for k = 1, if low then 12 else 24 do
		local w = 190 + 160 * hash(k, 43)
		Kit.peak(b, last * CFrame.new((k - 12.5) * 100, -70, -640 - 330 * hash(k, 44)) * CFrame.Angles(0, hash(k, 45) * 1.5, 0), w, 60 + 100 * hash(k, 46), { "#7c3446", "#93404a", "#692c40" }, "slate")
	end
	part("Block", v(2000, 6, 1000), last * CFrame.new(0, -16, -520), "#5a3644", "slate")

	-- ---- The bird ----
	-- Everything of it is built about its heart, facing -Z: its body, and each wing in three jointed rows.
	local G = 1 -- (its scale)
	local body = b.group(CFrame.identity, function()
		local o = CFrame.identity
		for j = 0, 5 do
			local w = ({ 7, 11, 13, 12, 9, 6 })[j + 1]
			part("Block", v(w, w * 0.9, 9), o * CFrame.new(0, 0, -20 + j * 8) * CFrame.Angles(0, 0, math.pi / 4 * (j % 2)), FIRE[j % 3 + 2], "neon")
		end
		-- (Its neck, its head, its beak, its crest.)
		part("Block", v(6, 6, 16), o * CFrame.new(0, 4, -31) * CFrame.Angles(0.45, 0, 0), FIRE[2], "neon")
		part("Block", v(8, 7, 10), o * CFrame.new(0, 9, -41), FIRE[1], "neon")
		part("Wedge", v(4, 5, 10), o * CFrame.new(0, 7.6, -50), "#fff0c0", "neon")
		for side = -1, 1, 2 do
			part("Block", v(1, 1.8, 2.4), o * CFrame.new(side * 4, 10.4, -43), "#3a0f1c", "plastic")
		end
		for j = 0, 2 do
			part("Wedge", v(1.4, 12 - 2 * j, 5), o * CFrame.new(0, 15 - j, -36 + j * 5) * CFrame.Angles(0.5, math.pi, 0), FIRE[j + 3], "neon")
		end
	end)
	local rows: { { g: Kit.Group, side: number, k: number, lay: number } } = {}
	local feathers = if low then 8 else 13
	for side = -1, 1, 2 do
		for i = 1, feathers do
			local k = (i - 1) / (feathers - 1)
			for lay = 1, 2 do
				table.insert(rows, { side = side, k = k, lay = lay, g = b.group(CFrame.identity, function()
					Kit.feather(b, CFrame.identity, (if lay == 1 then 46 else 27) * (0.75 + 0.55 * math.sin(k * 2.2)), 9, FIRE[if lay == 1 then 4 + i % 2 else 2 + i % 2], "#fff0b0", "neon")
				end) })
			end
		end
	end
	local arms: { { g: Kit.Group, side: number, j: number } } = {}
	for side = -1, 1, 2 do
		for j = 1, 2 do
			table.insert(arms, { side = side, j = j, g = b.group(CFrame.identity, function()
				part("Block", v(37, 7 - 2 * j, 8 - j), CFrame.new(side * 17, 0, 0), FIRE[2], "neon")
			end) })
		end
	end
	local tail: { { g: Kit.Group, k: number } } = {}
	for i = 1, if low then 15 else 27 do
		table.insert(tail, { k = i, g = b.group(CFrame.identity, function()
			Kit.feather(b, CFrame.Angles(math.pi / 2, 0, 0), 26, 7, FIRE[i % 4 + 1], "#fff0b0", "neon")
		end) })
	end
	local blaze = b.puff("glow", AWAY, 260, 200, hex("#ff8a30"), 0.5)

	-- Embers, and the ash it throws up.
	local embers: { BasePart } = {}
	for i = 1, if low then 50 else 130 do
		embers[i] = part("Block", v(0.5, 0.5, 1.9), AWAY, FIRE[i % 4 + 1], "neon")
	end
	local ashes: { { q: Kit.Picture, k: number } } = {}
	for i = 1, if low then 10 else 22 do
		ashes[i] = { k = i, q = b.puff("stormpuff", AWAY, 130, 100, hex(if i % 3 == 0 then "#ff9a5a" else "#7a4a52"), 1) }
	end
	local plumes: { Kit.Group } = {}
	for i = 1, if low then 16 else 36 do
		plumes[i] = b.group(CFrame.identity, function()
			Kit.feather(b, CFrame.identity, 9 + 9 * hash(i, 61), 4, FIRE[i % 4 + 1], "#fff0b0", "neon")
		end)
	end

	local nest = last * CFrame.new(0, -14, -410)
	-- Draws it at `at`: `open` 0 (folded) to 1 (spread), its wings at `beat` of their stroke.
	local function bird(m: Kit.Moment, at: CFrame, size: number, open: number, beat: number, rise: number)
		-- (Parts keep their size: bigger only by being nearer.)
		local _ = size
		m.carry(body, at)
		local hinge: { [number]: CFrame } = {}
		for _, q in arms do
			local lift = math.sin(beat - (q.j - 1) * 0.9) * (0.42 + 0.14 * q.j) * open * (1 - 0.6 * rise)
			if q.j == 1 then
				local j1 = at * CFrame.new(q.side * 5, 3, -12) * CFrame.Angles(0, q.side * ((1 - open) * 1.25 + rise * (0.72 + 0.12 * math.sin(beat))), q.side * lift)
				hinge[q.side] = j1
				m.carry(q.g, j1)
			end
		end
		for _, q in arms do
			if q.j == 2 then
				local lift = math.sin(beat - 0.9) * 0.6 * open * (1 - 0.6 * rise)
				local j2 = hinge[q.side] * CFrame.new(q.side * 34, 0, 0) * CFrame.Angles(0, q.side * (-0.35 - 1.3 * (1 - open) + rise * (0.1 + 0.16 * math.sin(beat - 0.9))), q.side * lift)
				hinge[q.side * 2] = j2
				m.carry(q.g, j2)
			end
		end
		for _, q in rows do
			local reach = q.k * 66
			local on = if reach < 34 then hinge[q.side] * CFrame.new(q.side * reach, 0, 2) else hinge[q.side * 2] * CFrame.new(q.side * (reach - 34), 0, 2)
			-- (Laid back along the wing, fanning out to its tip.)
			m.carry(q.g, on * CFrame.new(0, if q.lay == 1 then -0.6 else 0.8, 0) * CFrame.Angles(0, q.side * (-0.1 + (1.25 + 0.75 * rise) * q.k ^ (2.2 - 0.8 * rise)) + q.side * (1 - open) * -0.5, 0) * CFrame.Angles(math.pi / 2 + 0.06 * math.sin(m.t * 9 + q.k * 6), 0, 0))
		end
	end

	local function pose(m: Kit.Moment)
		local t, d, since, u = m.t, m.d, m.since, m.u
		local beat = t * 7
		if since < -0.02 then
			-- Overhead, up out from behind you, weaving on ahead; then down it goes.
			local gone = smooth(seg(u, 0.8, 0.97))
			local gap = 20 + 120 * smooth(seg(t, 0.15, 1.5)) + 26 * math.sin(t * 1.1)
			local s = d + gap
			local x = 30 * math.sin(t * 1.25 + 0.4)
			local at = path.flat(s) * CFrame.new(x, 52 + 9 * math.sin(t * 1.7), 0) * CFrame.Angles(0.06 * math.sin(t * 1.7 + 1), -0.3 * math.cos(t * 1.25 + 0.4), -0.42 * math.cos(t * 1.25 + 0.4))
			if gone > 0 then
				at = at:Lerp(nest * CFrame.new(0, 130 * (1 - gone) - 30, 40 * (1 - gone)) * CFrame.Angles(-1.35 * gone, 0, gone * 5), gone)
			end
			bird(m, at, 1, 1 - 0.85 * gone, beat, 0)
			for _, q in tail do
				-- (Each feather flies where it was a moment before.)
				local lane = q.k % 3 - 1
				local back = math.ceil(q.k / 3)
				local late = t - back * 0.07
				local off = CFrame.new(lane * (4 + back * 2.2), -back * 1.4 + 3 * math.sin(late * 6 + q.k), 22 + back * 14)
				m.carry(q.g, at * off * CFrame.Angles(0.1 * math.sin(late * 7 + q.k), lane * -0.13, 0))
			end
			m.move(blaze.part, at)
			blaze.img.ImageTransparency = 0.55
		else
			-- Up out of the ashes, wings wide, right behind the car.
			local a = math.max(0, since)
			local up = 1 - (1 - seg(a, 0, 1.2)) ^ 3
			local at = nest * CFrame.new(0, -80 + 112 * up + 4 * math.sin(a * 1.6), 46) * CFrame.Angles(0, math.pi, 0) * CFrame.Angles(1.3 - 0.2 * up, 0, 0)
			bird(m, at, 1, 0.3 + 0.7 * smooth(seg(a, 0.1, 0.8)), a * 3.4 + 1, smooth(seg(a, 0, 0.7)))
			for _, q in tail do
				local lane = (q.k % 9) - 4
				local back = math.ceil(q.k / 9)
				m.carry(q.g, at * CFrame.new(lane * (3 + back * 3.4), -back * 2, 16 + back * 17 - math.abs(lane) * 2) * CFrame.Angles(0.07 * math.sin(t * 4 + q.k), lane * 0.15, 0))
			end
			m.move(blaze.part, at * CFrame.new(0, -20, 0))
			blaze.img.ImageTransparency = 0.45 + 0.43 * up
		end
		for i, p in embers do
			if m.due(i) then
				m.move(p, CFrame.new(Kit.air(i, m.cam.Position, t, Vector3.new(5, 15, 0), Vector3.new(130, 90, 240), 9)) * m.cam.Rotation)
			end
		end
		local boom = since + 0.25
		for _, q in ashes do
			if boom < 0 then
				q.q.img.ImageTransparency = 1
			else
				local k = 1 - math.exp(-boom * (1 + hash(q.k, 71)))
				local a = q.k * 2.39996
				m.move(q.q.part, nest * CFrame.new(math.cos(a) * 230 * k, 20 + 90 * k * hash(q.k, 72), math.sin(a) * 90 * k - 30))
				q.q.img.ImageTransparency = 0.25 + 0.6 * seg(boom, 0.4, 3)
			end
		end
		for i, g in plumes do
			local age = since - 0.3 * hash(i, 73)
			if age < 0 then
				m.carry(g, AWAY)
			elseif m.due(i) or age < 1 then
				local a = i * 2.39996
				local out = 1 - math.exp(-age * 2)
				m.carry(g, nest * CFrame.new(math.cos(a) * (40 + 190 * hash(i, 74)) * out, 30 + 240 * out * hash(i, 75) - 9 * age, 60 + math.sin(a) * 100 * out) * CFrame.Angles(t * 1.3 + i, t + i * 2, math.sin(t * 1.2 + i)))
			end
		end
	end
	local _ = G
	return path, pose, nil
end

return {
	time = 5.4,
	speed = { 72, 420 },
	fov = { 66, 103 },
	height = 8,
	shake = 1.5,
	look = {
		ambient = hex("#dba895"),
		brightness = 1,
		exposure = 0.08,
		bloom = 0.6,
		threshold = 1.25,
		saturation = 0.14,
		contrast = 0.14,
		fog = hex("#9a3a62"),
		fogStart = 380,
		fogEnd = 1600,
	},
	new = new,
} :: Kit.Set
