--!strict
-- The Lucky Roll's fifth place (1 in 100,000 and up): a black road over a lake of fire, breaking up
-- as you cross it, fountains of lava going up on either side, and the mountain it all comes from
-- blowing its top as the prize lands.

local Kit = require(script.Parent.Kit)
local hex, hash, seg, smooth = Kit.hex, Kit.hash, Kit.seg, Kit.smooth

local BASALT = { "#4a3a48", "#3e3240", "#564452", "#352a38" }
-- (Roblox's neon bends the green, seen in Studio 2026-12-29: 2a on screen is plain red, 3c red-orange,
-- 4a hot orange, 64 flat yellow. Cracked lava on its own is nearly black without lamps: it goes over neon, half clear.)
local LAVA = { "#f8420c", "#ff4a10", "#ff520f", "#ee3e0a" }
local SLAB = 20

local function v(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

local function new(b: Kit.Build, run: number): (Kit.Path, (Kit.Moment) -> (), (number) -> number)
	local part = b.part
	local stop = run - 20
	local path = Kit.path({
		{ long = 90 },
		{ long = 130, turn = 50, climb = 5 },
		{ long = 160, turn = -70, climb = -4 },
		{ long = 150, turn = 62, climb = 6 },
		{ long = stop - 610, turn = -34, climb = -3 },
		{ long = 80, turn = -8, climb = 7 },
		{ long = 160, climb = -2 },
	})
	local low = b.low
	local AWAY = CFrame.new(0, -900, 0)

	-- ── The road: slabs of it, that heave up as you come and drop into the fire once you're by ──
	type Slab = { s: number, g: Kit.Group, home: CFrame, k: number }
	local slabs: { Slab } = {}
	for i = -1, math.floor(stop / SLAB) do
		local s = i * SLAB + SLAB / 2
		local at = path.road(math.max(0, s)) * CFrame.new(0, 0, if s < 0 then -s else 0)
		table.insert(slabs, { s = s, home = at, k = i, g = b.group(at, function()
			part("Block", v(42, 2, SLAB - 0.8), at * CFrame.new(0, -1, 0), "#40364a", "plastic")
			part("Block", v(38, 5, SLAB - 3), at * CFrame.new(1, -4, 0) * CFrame.Angles(0, 0.05, 0.03), BASALT[i % 4 + 1], "slate")
			part("Block", v(26, 5, SLAB - 7), at * CFrame.new(-3, -8, 0) * CFrame.Angles(0.06, 0.3, 0.06), BASALT[(i + 1) % 4 + 1], "slate")
			for side = -1, 1, 2 do
				part("Block", v(0.5, 0.07, SLAB - 0.8), at * CFrame.new(side * 18.4, 0.03, 0), "#f4e6da", "plastic")
				b.glows(part("Block", v(0.8, 0.9, SLAB - 0.8), at * CFrame.new(side * 21, 0.1, 0), "#ffffff", "neon"))
			end
			if i % 2 == 0 then
				for x = -0.9, 0.9, 1.8 do
					part("Block", v(0.7, 0.07, 10), at * CFrame.new(x, 0.04, 0), "#ffcf4a", "plastic")
				end
			end
			-- (Cracks, with the fire showing through.)
			local from = v((if i % 2 == 0 then 1 else -1) * (7 + 9 * hash(i, 11)), 0.06, -SLAB / 2 + 1)
			for j = 1, if low then 2 else 4 do
				local to = from + v((hash(i, 11 + j) - 0.5) * 7, 0, (SLAB - 2) / (if low then 2 else 4))
				part("Block", v(0.2 + 0.25 * hash(i, 16 + j), 0.08, (to - from).Magnitude + 0.2), at * CFrame.lookAt((from + to) / 2, to), "#ff5220", "neon")
				from = to
			end
		end) })
	end

	-- ── The lake of fire, with a crust on it in rafts ──
	local LAKE = -34
	-- (Fire close under its own clear crust, and each stretch a step below the one before: two crusts,
	-- one over the other, would show as a darker stripe.)
	local function lake(size: Vector3, at: CFrame)
		part("Block", size, at * CFrame.new(0, -0.25, 0), "#ff5e10", "neon").Name = "LakeFire"
		part("Block", size, at, "#ff5a1a", "lava", 0.3).Name = "LakeCrust"
	end
	for i = -1, math.floor((run + 200) / 90) do
		lake(v(1500, 2, 150), path.flat(math.max(0, i * 90)) * CFrame.new(0, LAKE - path.flat(math.max(0, i * 90)).Position.Y - (i % 3) * 0.3, 0))
	end
	local rafts: { { p: BasePart, at: CFrame, k: number } } = {}
	for i = 1, if low then 90 else 230 do
		local s = -20 + (run + 160) * hash(i, 21)
		local side = if i % 2 == 0 then 1 else -1
		local far = 24 + 260 * hash(i, 22) ^ 1.6
		local size = 14 + 34 * hash(i, 23)
		local at = path.flat(s) * CFrame.new(side * far, 0, 0)
		at = CFrame.new(at.X, LAKE + 1 + 0.02 * (i % 20), at.Z) * CFrame.Angles(0, hash(i, 24) * 6, 0)
		table.insert(rafts, { at = at, k = i, p = part("Block", v(size, 1.4, size * (0.5 + 0.4 * hash(i, 25))), at, BASALT[i % 4 + 1], "slate") })
	end

	-- ── Columns of basalt standing in it, six-sided, in clumps, the fire running down some ──
	for i = 1, math.floor(run / 34) do
		local s = 20 + (i - 1) * 34
		for side = -1, 1, 2 do
			local foot = path.flat(s) * CFrame.new(side * (46 + 34 * hash(i, side + 31)), 0, 0)
			local ground = CFrame.new(foot.X, LAKE, foot.Z) * foot.Rotation
			for j = 1, if low then 3 else 6 do
				local a = j * 2.4
				local r = if j == 1 then 0 else 7 + 2 * j
				local h = (62 + 74 * hash(i, side + 33)) * (1.05 - 0.13 * j) * (0.8 + 0.4 * hash(i * 7 + j, side + 35))
				local w = 9 + 3 * hash(i * 7 + j, side + 37)
				for e = 0, 2 do
					part("Block", v(w, h, w * 0.577), ground * CFrame.new(math.cos(a) * r, h / 2, math.sin(a) * r) * CFrame.Angles(0, e * math.pi / 3, 0), Kit.shade(BASALT[(i + j) % 4 + 1], 0.04 * e), "slate")
				end
			end
			if (i + side) % 4 == 0 then
				-- (Off the top of the tallest and down its face, in strands.)
				local h = (62 + 74 * hash(i, side + 33)) * 0.92 * (0.8 + 0.4 * hash(i * 7 + 1, side + 35))
				local lip = ground * CFrame.new(-side * 6.6, 0, 0)
				for j = -2, 2 do
					local drop = h * (1 - 0.34 * hash(i * 5 + j, 40) * math.abs(j) / 2)
					-- (Molten down the middle, crusted over at both edges.)
					part("Block", v(3 + 0.5 * (2 - math.abs(j)), drop, 2.6), lip * CFrame.new(-side * 0.6 * (2 - math.abs(j)), h - drop / 2, j * 2.2), if j == 0 then "#ff4a10" else LAVA[(j + 2) % 3 + 1], if math.abs(j) < 2 then "neon" else "lava").Name = "Fall" .. j
				end
				b.pool("glow", lip * CFrame.new(0, 2.4, 0), 60, 60, hex("#ffe08a"), 0.2)
			end
		end
	end
	-- (Great ribs of some beast that went in long ago, over the road.)
	for i, s in { 250, 268, 286, 304, 322 } do
		local at = path.flat(s)
		for side = -1, 1, 2 do
			local was = v(side * 34, -26, 0)
			for j = 1, 7 do
				local a = j / 7 * 1.45
				local to = v(side * 34 * math.cos(a) * (1 - 0.04 * i), -26 + 72 * math.sin(a), 0)
				local w = 6 - 0.6 * j
				part("Block", v(w, w, (to - was).Magnitude + 1.6), at * CFrame.lookAt((was + to) / 2, to), Kit.shade("#d8b8a8", -0.05 * (j % 2)), "plastic")
				was = to
			end
		end
	end

	-- ── Fountains going up as you come by ──
	type Jet = { s: number, side: number, k: number, parts: { BasePart }, puff: Kit.Picture }
	local jets: { Jet } = {}
	for i = 1, if low then 6 else 12 do
		local list = {}
		for j = 1, if low then 12 else 28 do
			local size = 1.2 + 3 * hash(i * 20 + j, 41)
			list[j] = part("Block", v(size, size * 1.7, size), AWAY, LAVA[j % 4 + 1], "neon")
		end
		table.insert(jets, { k = i, s = 90 + (i - 1) * (stop - 120) / (if low then 6 else 12), side = if i % 2 == 0 then 1 else -1, parts = list, puff = b.puff("glow", AWAY, 64, 120, hex("#ff8a30"), 0.4) })
	end

	-- ── The mountain ──
	local edge = path.flat(stop)
	local far = CFrame.new(edge.X, LAKE, edge.Z) * edge.Rotation * CFrame.new(0, 0, -960)
	local HIGH = 370
	local WIDE = 980
	lake(v(2000, 2, 1900), far * CFrame.new(0, 0.3, 60))
	-- (Its crust, broken into plates that thin out towards the mountain.)
	for i = 1, if low then 40 else 140 do
		local z = 860 - 640 * hash(i, 61)
		local wide = 18 + 42 * hash(i, 62) ^ 1.5
		local at = far * CFrame.new((hash(i, 63) - 0.5) * 1000, 0.9, z) * CFrame.Angles(0, hash(i, 64) * 6.28, 0)
		for k = 0, 1 do
			part("Block", v(wide * (1 - 0.25 * k), 1.6 + 0.3 * k, wide * (0.5 + 0.3 * k)), at * CFrame.new(wide * 0.12 * k, 0, 0) * CFrame.Angles(0, 0.7 * k, 0), BASALT[i % 4 + 1], "slate")
		end
	end
	-- Built in rings of slabs, open at the top.
	local rings = 7
	for r = 0, rings - 1 do
		local y0, y1 = r / rings, (r + 1) / rings
		local r0, r1 = (WIDE / 2) * (1 - y0) ^ 1.35 + 44, (WIDE / 2) * (1 - y1) ^ 1.35 + 44
		local n = 14 - r
		for j = 0, n - 1 do
			local a = (j + 0.5 * (r % 2)) / n * 2 * math.pi
			local p0 = v(math.cos(a) * r0, y0 * HIGH, math.sin(a) * r0)
			local p1 = v(math.cos(a) * r1, y1 * HIGH, math.sin(a) * r1)
			local long = (p1 - p0).Magnitude + 26
			local wide = 2 * r0 * math.tan(math.pi / n) * 1.16
			part("Block", v(wide, 34, long), far * CFrame.lookAt((p0 + p1) / 2, p1) * CFrame.Angles(0, 0, 0.12 * (hash(r * 20 + j, 51) - 0.5)) * CFrame.new(0, -15 + 6 * hash(r * 20 + j, 52), 0), BASALT[(r + j * 3) % 4 + 1], "slate")
		end
	end
	-- Rivers of it down the near side.
	for i, a in { 0.7, 1.25, 1.62, 2.1, 2.6 } do
		local was: Vector3? = nil
		for r = 0, 9 do
			local y = 1 - r / 9
			local at = a + 0.13 * math.sin(r * 1.3 + i * 2)
			local out = (WIDE / 2) * (1 - y) ^ 1.35 + 50
			local to = v(math.cos(at) * out, y * HIGH + 8, math.sin(at) * out)
			if was then
				part("Block", v(13 + r * 1.2, 5, (to - was).Magnitude + 6), far * CFrame.lookAt((was + to) / 2, to), LAVA[(i + r) % 2 + 1], "lava")
				part("Block", v(5 + r * 0.5, 6, (to - was).Magnitude + 6), far * CFrame.lookAt((was + to) / 2, to), "#ff6420", "neon")
			end
			was = to
		end
	end
	part("Cylinder", v(6, 100, 100), far * CFrame.new(0, HIGH - 10, 0) * CFrame.Angles(0, 0, math.pi / 2), "#ff5c1c", "neon")
	for i = 1, 8 do
		local a = (i - 4.5) / 4
		local where = far * CFrame.new(a * 900 + (if a > 0 then 180 else -180), 0, -120 + 260 * math.abs(a))
		Kit.mountain(b, where, 330, 190 + 130 * hash(i, 53), BASALT, i)
	end
	-- What comes out of it.
	local mouth = far * CFrame.new(0, HIGH, 0)
	local column: { { q: Kit.Picture, k: number } } = {}
	for i = 1, if low then 16 else 34 do
		column[i] = { k = i, q = b.puff("stormpuff", mouth, 300, 250, hex("#241a28"), 0.1) }
	end
	local bombs: { { p: BasePart, tail: BasePart, k: number } } = {}
	for i = 1, if low then 46 else 120 do
		local size = 9 + 20 * hash(i, 61) ^ 2
		bombs[i] = { k = i, p = part("Block", v(size, size, size), AWAY, LAVA[i % 4 + 1], "neon"), tail = part("Block", v(size * 0.55, size * 0.55, size * 5), AWAY, "#ff6a2a", "neon", 0.5) }
	end
	-- (And some come down close by: great smoking boulders, past you on either side.)
	local close: { { g: Kit.Group, k: number, q: Kit.Picture } } = {}
	for i = 1, if low then 5 else 9 do
		local size = 13 + 9 * hash(i, 62)
		close[i] = { k = i, q = b.puff("stormpuff", AWAY, 60, 60, hex("#5a3c44"), 0.35), g = b.group(CFrame.identity, function()
			Kit.rock(b, CFrame.identity, v(size, size, size), BASALT[i % 4 + 1], i + 60)
			for j = 1, 4 do
				part("Block", v(size * 1.02, 1, size * 1.02), CFrame.Angles(j * 0.8, j * 1.7, 0.4), "#ff8a2a", "neon")
			end
		end) }
	end
	local blaze = b.puff("glow", mouth * CFrame.new(0, 30, -160), 1300, 1000, hex("#ff8a30"), 0.4)
	b.puff("glow", far * CFrame.new(0, 40, -260), 2300, 620, hex("#ff5a2a"), 0.3)
	local bolts: { { BasePart } } = {}
	for i = 1, if low then 2 else 4 do
		bolts[i] = {}
		for j = 1, 7 do
			bolts[i][j] = part("Block", v(3, 3, 1), AWAY, "#ffd8f0", "neon")
		end
	end

	-- ── Embers and ash in the air ──
	local embers: { BasePart } = {}
	for i = 1, if low then 60 else 140 do
		local size = 0.18 + 0.3 * hash(i, 71)
		embers[i] = part("Block", v(size, size, size), AWAY, LAVA[i % 4 + 1], "neon")
	end
	local haze: { { q: Kit.Picture, k: number } } = {}
	for i = 1, if low then 5 else 10 do
		haze[i] = { k = i, q = b.puff("stormpuff", AWAY, 80, 40, hex("#6a3c44"), 0.6) }
	end
	local cars: { { from: number, lane: number, speed: number, car: Kit.Group } } = {}
	for _, c in { { 86, 9.5, 52, "kitsune" }, { 210, -9.5, 70, "vette" }, { 380, 9.5, 92, "gullwing" } } do
		local g = b.car(c[4] :: string, path.road(c[1] :: number))
		if g then
			table.insert(cars, { from = c[1] :: number, lane = c[2] :: number, speed = c[3] :: number, car = g })
		end
	end

	-- Slab `q`'s place when the camera is `gap` studs short of it.
	local function heave(q: Slab, gap: number, t: number, speed: number): CFrame
		if gap < -6 then
			-- (Gone by: down it goes.)
			local k = (-6 - gap) / 60
			return q.home * CFrame.new(0, -34 * k * k, 0) * CFrame.Angles(0.5 * k * (hash(q.k, 81) - 0.3), 0, k * (hash(q.k, 82) - 0.5))
		end
		local near = 1 - seg(gap, 30, 60 + speed * 0.6)
		local far2 = seg(gap, 40, 90 + speed * 0.8)
		return q.home * CFrame.new(0, (1.5 * math.sin(t * 3.4 + q.k * 1.3) - 9 * hash(q.k, 83)) * far2 * (1 - near), 0) * CFrame.Angles(0.05 * math.sin(t * 2.7 + q.k) * far2, 0, 0.16 * (hash(q.k, 84) - 0.5) * far2)
	end

	local function pose(m: Kit.Moment)
		local t, d, since = m.t, m.d, m.since
		for _, q in slabs do
			local gap = q.s - d
			if gap > -110 and gap < 520 then
				m.carry(q.g, heave(q, gap, t, m.speed))
			elseif gap <= -110 then
				m.carry(q.g, AWAY)
			end
		end
		for _, c in cars do
			local s = c.from + c.speed * math.max(-1, t)
			m.carry(c.car, if since < 0 and s < stop - 20 and s > d - 5 then path.road(s) * CFrame.new(c.lane, 0, 0) else AWAY)
		end
		for _, q in rafts do
			if not (m.due(q.k)) then
				continue
			end
			m.move(q.p, q.at * CFrame.new(3 * math.sin(t * 0.5 + q.k), 0.5 * math.sin(t * 1.3 + q.k * 1.7), 0) * CFrame.Angles(0.03 * math.sin(t + q.k), 0, 0.03 * math.sin(t * 1.2 + q.k * 2)))
		end
		for _, q in jets do
			local soon = (q.s - d) / math.max(80, m.speed)
			local k = 0.95 - soon -- seconds since it went up
			local foot = path.flat(q.s) * CFrame.new(q.side * 33, 0, 0)
			local up = k > 0 and k < 2.4 and since < 0.4
			for j, p in q.parts do
				local on = k - 0.03 * j
				if not up or on < 0 then
					m.move(p, AWAY)
					continue
				end
				local loop = on % 1.15
				local rise = 88 + 46 * hash(q.k * 20 + j, 91)
				local y = LAKE + rise * loop * 1.9 - 78 * loop * loop
				m.move(p, CFrame.new(foot.X, y, foot.Z) * foot.Rotation * CFrame.new((hash(q.k * 20 + j, 92) - 0.4) * 30 * loop * q.side, 0, (hash(q.k * 20 + j, 93) - 0.5) * 34 * loop) * CFrame.Angles(t * 5 + j, j, t * 4))
			end
			m.move(q.puff.part, if up then CFrame.new((foot * CFrame.new(q.side * 23, 0, 0)).X, LAKE + 40, (foot * CFrame.new(q.side * 23, 0, 0)).Z) else AWAY)
			q.puff.img.ImageTransparency = 1 - 0.55 * seg(k, 0, 0.25) * (1 - seg(k, 1.4, 2.4))
		end
		-- The mountain: smoking all the way, shaking at the last, and then it goes.
		local a = math.max(0, since)
		local blown = 1 - math.exp(-a * 2.4)
		local swell = 0.55 + 0.2 * m.u + 0.75 * blown
		for _, q in column do
			if not (m.due(q.k)) then
				continue
			end
			local every = 5.5
			local k = (t / every * (1 + 0.6 * blown) + q.k / #column) % 1
			local high = 560 * k ^ 0.7 * swell
			local r = (40 + 260 * k) * swell
			local ang = q.k * 2.4 + t * 0.2
			m.move(q.q.part, mouth * CFrame.new(math.cos(ang) * r, high + 20, math.sin(ang) * r * 0.5))
			q.q.img.ImageColor3 = hex("#ff8a40"):Lerp(hex("#2a1e2c"), smooth(math.min(1, k * (3.4 - 1.6 * blown))))
			q.q.img.ImageTransparency = 0.04 + 0.96 * k ^ 4
		end
		for _, q in bombs do
			-- (A few at a time on the way; the lot together when it goes, and on after that.)
			local every = 2.6 + 1.4 * hash(q.k, 101)
			local first = 0.35 * hash(q.k, 102)
			local on, k
			if since > first then
				local went = since - first
				k = went % every
				on = true
			else
				k = (t + every * hash(q.k, 103)) % every
				on = since < 0 and q.k % 6 == 0
			end
			if not on then
				m.move(q.p, AWAY)
				m.move(q.tail, AWAY)
				continue
			end
			local ang = q.k * 2.39996
			local out = (60 + 250 * hash(q.k, 104)) * (if since > 0 then 1 else 0.6)
			local up = (290 + 220 * hash(q.k, 105)) * (if since > 0 then 1 else 0.62)
			local where = v(math.cos(ang) * out * k, up * k - 105 * k * k, math.sin(ang) * out * k)
			local way = v(math.cos(ang) * out, up - 210 * k, math.sin(ang) * out)
			local at = mouth * CFrame.lookAt(where, where + way)
			m.move(q.p, at * CFrame.Angles(t * 3 + q.k, 0, t * 2))
			m.move(q.tail, at * CFrame.new(0, 0, q.tail.Size.Z * 0.5))
		end
		for _, q in close do
			local k = (since - 0.15 - 0.16 * q.k) / 1.25
			if k <= 0 or k >= 1 then
				m.carry(q.g, AWAY)
				m.move(q.q.part, AWAY)
			else
				local side = if q.k % 2 == 0 then 1 else -1
				local from = mouth.Position
				local to = (m.cam * CFrame.new(side * (64 + 60 * hash(q.k, 106)), 16 - 60 * hash(q.k, 107), -30)).Position
				local at = from:Lerp(to, k) + v(0, 260 * 4 * k * (1 - k) * 0.6, 0)
				m.carry(q.g, CFrame.new(at) * CFrame.Angles(t * 3, q.k, t * 2))
				local back = from:Lerp(to, k - 0.06) + v(0, 260 * 4 * (k - 0.06) * (1.06 - k) * 0.6, 0)
				m.move(q.q.part, CFrame.new(back))
			end
		end
		blaze.img.ImageTransparency = 0.66 - 0.2 * m.u - 0.3 * math.exp(-a * 1.2) * math.min(1, a * 20) - 0.1 * blown
		local beat = if m.calm then 0.5 else 0.15
		for i, list in bolts do
			local seed = math.floor(t / beat + i * 0.37) * 17 + i * 29
			if hash(seed, 111) > 0.2 + 0.2 * blown or t < 0 then
				for _, p in list do
					m.move(p, AWAY)
				end
				continue
			end
			local x = (hash(seed, 112) - 0.5) * 320
			local a0 = (mouth * CFrame.new(x * 0.3, 60 + 60 * hash(seed, 113), 60)).Position
			local a1 = (mouth * CFrame.new(x * 1.4, 240 + 160 * hash(seed, 114), 90)).Position
			local was = a0
			for j, p in list do
				local to = a0:Lerp(a1, j / #list) + (if j < #list then v(hash(seed + j, 115) - 0.5, hash(seed + j, 116) - 0.5, 0) * 70 else Vector3.zero)
				p.Size = v(3.6 - j * 0.3, 3.6 - j * 0.3, (to - was).Magnitude + 1)
				m.move(p, CFrame.lookAt((was + to) / 2, to))
				was = to
			end
		end
		local eye = m.cam.Position
		for i, p in embers do
			if not (m.due(i)) then
				continue
			end
			m.move(p, CFrame.new(Kit.air(i, eye, t, v(9, 13, 5), v(84, 56, 110), 9)) * CFrame.Angles(t * 3 + i, i, 0))
		end
		for _, q in haze do
			if not (m.due(q.k)) then
				continue
			end
			m.move(q.q.part, CFrame.new(Kit.air(q.k + 400, eye, t, v(12, 6, 0), v(190, 36, 290), 40) + v(0, 30, 0)))
			q.q.img.ImageTransparency = 0.66 + 0.2 * seg(since, -0.2, 0.4)
		end
	end
	local function sway(d: number): number
		local x = 0
		for _, q in { { 138, -7 }, { 286, 7 }, { 500, -8 } } do
			x += q[2] * math.exp(-((d - q[1]) / 40) ^ 2)
		end
		return x * (1 - smooth(seg(d, stop - 80, stop - 10)))
	end
	return path, pose, sway
end

return {
	time = 4,
	speed = { 72, 375 },
	fov = { 66, 101 },
	height = 7.5,
	shake = 1.5,
	look = {
		ambient = hex("#c89a98"),
		brightness = 0.8,
		exposure = 0.05,
		bloom = 0.7,
		threshold = 1.35,
		saturation = 0.14,
		contrast = 0.17,
		fog = hex("#6c2836"),
		fogStart = 240,
		fogEnd = 1750,
	},
	new = new,
} :: Kit.Set
