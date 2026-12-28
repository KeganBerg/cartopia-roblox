--!strict
-- The Lucky Roll's sixth place (1 in a million and up): a glass road tunnel across the bottom of the
-- sea, through a drowned city, with something enormous taking hold of it from outside; it cracks,
-- it bursts, and you're out in the deep, face to face with a kraken.

local Kit = require(script.Parent.Kit)
local hex, hash, seg, smooth = Kit.hex, Kit.hash, Kit.seg, Kit.smooth

local ROUND = 28 -- the tunnel's radius
local STONE = { "#5f9aa0", "#4f8792", "#6fa8a6", "#437684" }
local CORAL = { "#ff6f91", "#ff9a5c", "#c77dff", "#ffd166", "#4be0c0" }
local SKIN = { "#b8386a", "#a02e64", "#cc4a72" }
local TURNED = CFrame.Angles(0, 0, math.pi / 4)
local LIMB = 16 -- pieces to a tentacle

local function v(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

local function new(b: Kit.Build, run: number): (Kit.Path, (Kit.Moment) -> (), (number) -> number)
	local part = b.part
	local low = b.low
	local AWAY = CFrame.new(0, -900, 0)
	local stop = run - 26 -- where the tunnel is torn open
	local path = Kit.path({
		{ long = 90 },
		{ long = 160, turn = -46, climb = -5 },
		{ long = 170, turn = 64, climb = 3 },
		{ long = 170, turn = -60, climb = -4 },
		{ long = stop - 670, turn = 38, climb = 3 },
		{ long = 80, turn = 4, climb = 0 },
		{ long = 160, climb = 0 },
	})
	Kit.road(b, path, -30, stop, 42, "#34506a", "#ffd166")

	-- ── The tunnel: hoops of steel with glass between, lamps along the kerbs ──
	local STEP = 24
	for i = -1, math.floor(stop / STEP) - 1 do
		local s = i * STEP + STEP / 2
		local at = path.road(math.max(0, s)) * CFrame.new(0, 3, if s < 0 then -s else 0)
		for j = 0, 8 do
			local a = math.rad(-14 + j * 26)
			local side = at * CFrame.Angles(0, 0, a) * CFrame.new(ROUND, 0, 0)
			part("Block", v(2, 13.6, 2), side * CFrame.new(0, 0, -STEP / 2), "#5a7c96", "metal")
			if j >= 1 and j <= 7 and not low then
				part("Block", v(0.4, 13.2, STEP - 1), side, "#a8f0ff", "glass", 0.88)
			end
			if j == 1 or j == 7 or j == 4 then
				part("Block", v(1, 1, STEP + 1), side * CFrame.new(0, if j == 7 then -6.4 else 6.4, 0), "#5a7c96", "metal")
			end
		end
		for e = -1, 1, 2 do
			part("Block", v(7, 3, STEP + 1), at * CFrame.new(e * 24.4, -3.4, 0), "#3f6078", "metal")
			b.glows(part("Block", v(0.7, 0.7, STEP + 1), at * CFrame.new(e * 21.2, -1.8, 0), "#ffffff", "neon"))
			b.pool("glow", at * CFrame.new(e * 13, -2.68, 0), 20, STEP * 1.6, hex("#7ff0ff"), 0.7)
		end
	end
	-- Cracks running over the glass, brighter the further you get.
	local cracks: { { p: BasePart, at: CFrame, s: number, long: number } } = {}
	for i = 1, if low then 14 else 34 do
		local s = 240 + (stop - 270) * i / (if low then 14 else 34)
		local a = math.rad(24 + 130 * hash(i, 11))
		local at = path.road(s) * CFrame.new(0, 3, 0) * CFrame.Angles(0, 0, a) * CFrame.new(ROUND - 0.5, 0, 0)
		local from = Vector3.zero
		for j = 1, 5 do
			local to = from + v(0, (hash(i, 12 + j) - 0.5) * 8, (hash(i, 18 + j) - 0.3) * 7)
			table.insert(cracks, { s = s, long = (to - from).Magnitude, at = at * CFrame.lookAt((from + to) / 2, to), p = part("Block", v(0.3, 0.3, (to - from).Magnitude + 0.2), AWAY, "#e8fdff", "neon") })
			from = to
		end
	end
	-- And the sea coming in through some of them.
	local jets: { { parts: { BasePart }, s: number, side: number, k: number, q: Kit.Picture } } = {}
	for i = 1, if low then 4 else 9 do
		local list = {}
		for j = 1, 9 do
			list[j] = part("Block", v(0.16 + 0.05 * j, 0.16 + 0.05 * j, 4), AWAY, "#dffaff", "neon", 0.4)
		end
		jets[i] = { k = i, parts = list, s = 330 + (stop - 370) * i / (if low then 4 else 9), side = if i % 2 == 0 then 1 else -1, q = b.puff("stormpuff", AWAY, 20, 13, hex("#dffaff"), 0.4) }
	end

	-- ── The sea floor, and what's on it ──
	for i = -1, math.floor((run + 100) / 70) do
		part("Block", v(620, 4, 90), path.flat(math.max(0, i * 70)) * CFrame.new(0, -14 - 0.05 * (i % 2), if i < 0 then 70 else 0), "#3a7686", "plastic")
	end
	for i = 1, if low then 24 else 60 do
		-- Weed, in long ribbons that sway (posed below), rocks, and coral in fans and fingers.
		local s = (run - 20) * i / (if low then 24 else 60)
		local side = if i % 2 == 0 then 1 else -1
		local at = path.flat(s) * CFrame.new(side * (39 + 34 * hash(i, 31)), -12, 0)
		if i % 3 == 0 then
			Kit.crag(b, at * CFrame.new(side * 14, -2, 0), 26 + 18 * hash(i, 32), 24 + 44 * hash(i, 33), STONE[i % 4 + 1], i, if i % 2 == 0 then "#4fa08a" else nil)
		end
		local color = CORAL[i % #CORAL + 1]
		for j = 1, if low then 4 else 7 do
			local a = j * 0.9 + i
			local h = 7 + 8 * hash(i * 9 + j, 34)
			if i % 2 == 0 then
				part("Block", v(1.8, h, 1.8), at * CFrame.new(math.cos(a) * 3, h / 2, math.sin(a) * 3) * CFrame.Angles(math.sin(a) * 0.5, 0, -math.cos(a) * 0.5), color, "plastic")
				part("Ball", v(2.8, 2.8, 2.8), at * CFrame.new(math.cos(a) * (3 + h * 0.24), h, math.sin(a) * (3 + h * 0.24)), Kit.shade(color, 0.3), "neon")
			else
				part("Block", v(h * 0.8, 0.8, 4), at * CFrame.new(0, 3 + h / 2, 0) * CFrame.Angles(0, i, -1 + j * 0.3) * CFrame.new(h * 0.5, 0, 0), color, "plastic")
			end
		end
	end
	type Weed = { parts: { BasePart }, at: CFrame, k: number, s: number }
	local weeds: { Weed } = {}
	for i = 1, if low then 16 else 44 do
		local s = 30 + (run - 40) * hash(i, 35)
		local side = if i % 2 == 0 then 1 else -1
		local list = {}
		for j = 1, 6 do
			list[j] = part("Block", v(0.6, 13, 4.4 - 0.5 * j), AWAY, if (i + j) % 2 == 0 then "#3fae7c" else "#349a74", "plastic")
		end
		table.insert(weeds, { k = i, s = s, parts = list, at = path.flat(s) * CFrame.new(side * (36 + 30 * hash(i, 36)), -12, 0) })
	end
	-- The drowned city: temples on their steps, columns whole and broken, towers with a light still in them.
	for i = 1, math.floor(run / 92) do
		local s = 50 + (i - 1) * 92
		local side = if i % 2 == 0 then 1 else -1
		local at = path.flat(s) * CFrame.new(side * (92 + 16 * hash(i, 41)), -12, 0) * CFrame.Angles(0, -side * math.pi / 2 + 0.3 * (hash(i, 42) - 0.5), 0.05 * (hash(i, 43) - 0.5))
		local color = STONE[i % 4 + 1]
		for j = 0, 2 do
			part("Block", v(74 - 6 * j, 3, 50 - 6 * j), at * CFrame.new(0, 1.5 + 3 * j, 0), Kit.shade(color, 0.05 * j), "slate")
		end
		for x = -26, 26, 10.4 do
			local broken = hash(i, 44 + x) > 0.72
			local h = if broken then 12 + 10 * hash(i, 45 + x) else 38
			for e = 0, 1 do
				part("Block", v(5, h, 5), at * CFrame.new(x, 9 + h / 2, 16) * CFrame.Angles(0, e * math.pi / 4, 0), Kit.shade(color, 0.12 - 0.05 * e), "slate")
			end
			if not broken then
				part("Block", v(8, 2.4, 8), at * CFrame.new(x, 9 + h, 16), Kit.shade(color, 0.16), "slate")
			end
		end
		part("Block", v(66, 7, 38), at * CFrame.new(0, 51, 2), Kit.shade(color, 0.08), "slate")
		for e = -1, 1, 2 do
			part("Wedge", v(36, 16, 33), at * CFrame.new(e * 16.5, 62, 2) * CFrame.Angles(0, -e * math.pi / 2, 0), Kit.shade(color, 0.02), "slate")
		end
		part("Block", v(46, 32, 4), at * CFrame.new(0, 26, -4), "#28566a", "slate")
		part("Block", v(12, 24, 3), at * CFrame.new(0, 21, -2), "#8dfce0", "neon")
		b.puff("glow", at * CFrame.new(0, 24, 14), 70, 60, hex("#5ff0d8"), 0.45)
		-- (And behind it, a tower.)
		local back = at * CFrame.new(38 * (hash(i, 46) - 0.5), 0, -70)
		local tall = 120 + 90 * hash(i, 47)
		for e = 0, 1 do
			part("Block", v(30, tall, 30), back * CFrame.new(0, tall / 2, 0) * CFrame.Angles(0, e * math.pi / 4, 0), "#2f6478", "slate")
		end
		Kit.peak(b, back * CFrame.new(0, tall, 0), 40, 46, { "#3b7a8c", "#2f6478" }, "slate")
		for y = 26, tall - 14, 26 do
			part("Block", v(4, 11, 1), back * CFrame.new(0, y, 21.4), "#8dfce0", "neon")
		end
	end
	-- A ship that didn't make it over, on her side.
	local wreck = path.flat(300) * CFrame.new(76, 6, -10) * CFrame.Angles(0.1, 0.7, 0.42)
	for j = -4, 4 do
		local w = 26 * math.cos(j / 4.6 * 1.25)
		part("Block", v(w, 20, 14), wreck * CFrame.new(0, 0, j * 13), if j % 2 == 0 then "#7a5a50" else "#6b4d46", "plastic")
		part("Block", v(w + 1.6, 2, 14), wreck * CFrame.new(0, 10, j * 13), "#94705e", "plastic")
		part("Block", v(w + 0.8, 2, 14), wreck * CFrame.new(0, 2, j * 13), "#533a38", "plastic")
	end
	for _, z in { -30, 4, 36 } do
		part("Block", v(2.4, 66, 2.4), wreck * CFrame.new(0, 40, z), "#6b4d46", "plastic")
		part("Block", v(36, 1.8, 1.8), wreck * CFrame.new(0, 56, z), "#6b4d46", "plastic")
		part("Block", v(30, 24, 0.5), wreck * CFrame.new(3, 43, z + 0.6) * CFrame.Angles(0.1, 0, 0.06), "#b8d8d0", "plastic")
	end

	-- ── What swims: shoals, a whale, and light coming down from far above ──
	local fish: { { body: BasePart, tail: BasePart, k: number } } = {}
	for i = 1, if low then 40 else 84 do
		local color = ({ "#ffd166", "#ff8fa8", "#7ff0ff", "#ffa552" })[(i // 14) % 4 + 1]
		fish[i] = { k = i, body = part("Block", v(0.9, 2.2, 4), AWAY, color, "plastic"), tail = part("Wedge", v(0.5, 2.2, 1.8), AWAY, Kit.shade(color, -0.15), "plastic") }
	end
	local whale = b.group(CFrame.identity, function()
		local hull = { { 0, 20, 20 }, { 14, 24, 23 }, { 30, 25, 24 }, { 46, 22, 21 }, { 62, 16, 16 }, { 77, 10, 11 }, { 90, 6, 7 } }
		for _, q in hull do
			for e = 0, 1 do
				part("Block", v(q[2] * (if e == 0 then 1 else 0.8), q[3] * (if e == 0 then 0.8 else 1), 18), CFrame.new(0, 0, q[1]), if e == 0 then "#3f6fa8" else "#355f96", "plastic")
			end
			part("Block", v(q[2] * 0.72, 2, 18.2), CFrame.new(0, -q[3] / 2, q[1]), "#cfe6f4", "plastic")
		end
		part("Block", v(16, 14, 8), CFrame.new(0, 0, -12), "#3f6fa8", "plastic")
		for e = -1, 1, 2 do
			part("Block", v(24, 1.8, 9), CFrame.new(e * 21, -6, 18) * CFrame.Angles(0, e * 0.5, e * -0.35), "#355f96", "plastic")
			part("Block", v(17, 1.8, 9), CFrame.new(e * 8, 1, 102) * CFrame.Angles(0, e * -0.5, 0), "#355f96", "plastic")
			part("Block", v(0.6, 1.8, 1.8), CFrame.new(e * 10.4, 0, -4), "#0f1d30", "plastic")
		end
	end)
	for i = 1, if low then 5 else 12 do
		local at = path.flat(run * i / 12) * CFrame.new((if i % 2 == 0 then 1 else -1) * (84 + 60 * hash(i, 51)), 90, -30) * CFrame.Angles(0.1, 0, 0.3 * (hash(i, 52) - 0.5))
		b.puff("towerbeam", at, 46 + 30 * hash(i, 53), 240, hex("#a8fff4"), 0.66)
	end
	local bubbles: { BasePart } = {}
	for i = 1, if low then 40 else 110 do
		local size = 0.25 + 0.7 * hash(i, 54) ^ 2
		bubbles[i] = part("Ball", v(size, size, size), AWAY, "#d8fbff", "neon", 0.35)
	end
	local cars: { { from: number, lane: number, speed: number, car: Kit.Group } } = {}
	for _, c in { { 90, -9.5, 54, "gullwing" }, { 240, 9.5, 78, "rattler" }, { 420, -9.5, 96, "kitsune" } } do
		local g = b.car(c[4] :: string, path.road(c[1] :: number))
		if g then
			table.insert(cars, { from = c[1] :: number, lane = c[2] :: number, speed = c[3] :: number, car = g })
		end
	end

	-- ── Its arms ──
	type Limb = { skin: { BasePart }, cups: { BasePart }, out: boolean }
	local function limb(k: number, wide: number, n: number): Limb
		local out: Limb = { skin = {}, cups = {}, out = false }
		for i = 1, n do
			local w = wide * (1.06 - 0.92 * (i / n) ^ 1.2)
			out.skin[i] = part("Block", v(w, w, 1), AWAY, SKIN[(i + k) % 3 + 1], "plastic")
			out.cups[i] = part("Block", v(w * 0.46, w * 0.3, w * 0.42), AWAY, "#ffb3c1", "plastic")
		end
		return out
	end
	-- Lays one along the points at(u); its cups on the side facing `face`.
	local function lay(m: Kit.Moment, l: Limb, at: (u: number) -> Vector3, face: Vector3)
		local n = #l.skin
		l.out = true
		local from = at(0)
		for i, p in l.skin do
			local to = at(i / n)
			local mid, w = (from + to) / 2, p.Size.X
			-- (Sized again only when it's clearly out: that's what costs.)
			local need = (to - from).Magnitude + w * 0.36
			if math.abs(p.Size.Z - need) > 1.2 then
				p.Size = v(w, w, need + 0.6)
			end
			local aim = CFrame.lookAt(mid, to, face - mid)
			m.move(p, aim * TURNED)
			m.move(l.cups[i], aim * CFrame.new(0, w * 0.62, 0))
			from = to
		end
	end
	local function hide(m: Kit.Moment, l: Limb)
		if not l.out then
			return
		end
		l.out = false
		for i, p in l.skin do
			m.move(p, AWAY)
			m.move(l.cups[i], AWAY)
		end
	end
	-- Those that take hold of the tunnel as you come.
	local grips: { { l: Limb, s: number, side: number, k: number } } = {}
	local many = if low then 3 else 6
	for i = 1, many do
		table.insert(grips, { l = limb(i, 10 + 1.4 * i, LIMB), s = 250 + (stop - 300) * (i - 1) / (many - 1), side = if i % 2 == 0 then 1 else -1, k = i })
	end

	-- ── The kraken ──
	local edge = path.flat(stop)
	for j = 0, 8 do
		-- (The torn end of the tunnel.)
		local a = math.rad(-14 + j * 26)
		part("Wedge", v(1.2, 5, 6 + 7 * hash(j, 61)), edge * CFrame.new(0, 3, 0) * CFrame.Angles(0, 0, a) * CFrame.new(ROUND + 1, 0, -6) * CFrame.Angles(0.2 * (hash(j, 62) - 0.5), 0.3, 0), "#5a7c96", "metal")
	end
	part("Block", v(1900, 6, 1500), edge * CFrame.new(0, -150, -800), "#28596e", "plastic")
	for i = 1, 16 do
		local a = (i - 8.5) / 8
		Kit.crag(b, edge * CFrame.new(a * 720 + (if a > 0 then 190 else -190), -152, -470 - 380 * hash(i, 63)), 110 + 70 * hash(i, 64), 150 + 230 * hash(i, 65), ({ "#35708a", "#2c6078", "#3f8096" })[i % 3 + 1], i + 200, "#3f8f86")
	end
	local KRAKEN = edge * CFrame.new(0, 4, -640)
	local G = CFrame.identity
	local BIG = 2.35
	local function big(shape: string, size: Vector3, cf: CFrame, color: string, material: string?)
		part(shape, size * BIG, CFrame.new(cf.Position * BIG) * cf.Rotation, color, material)
	end
	local head = b.group(G, function()
		-- The dome of it: eight-sided courses, widest over the eyes, leaning back.
		local rows = { { -34, 100 }, { -14, 124 }, { 8, 138 }, { 32, 146 }, { 58, 146 }, { 84, 136 }, { 108, 118 }, { 130, 92 }, { 149, 60 }, { 163, 28 } }
		for i, q in rows do
			local w = q[2]
			for e = 0, 1 do
				big("Block", v(w * 0.93, 27, w * 0.4), CFrame.new(0, q[1], -0.2 * math.max(0, q[1])) * CFrame.Angles(0, e * math.pi / 2, 0), SKIN[(i + e) % 3 + 1], "plastic")
				big("Block", v(w * 0.93, 27, w * 0.4), CFrame.new(0, q[1], -0.2 * math.max(0, q[1])) * CFrame.Angles(0, math.pi / 4 + e * math.pi / 2, 0), SKIN[(i + e + 1) % 3 + 1], "plastic")
			end
		end
		for i = 1, if low then 10 else 24 do
			-- (Spots on it, and ridges down its brow.)
			local a = -1.3 + 2.6 * hash(i, 66)
			local y = 40 + 96 * hash(i, 67)
			local r = 66 * math.cos((y - 45) / 150)
			local size = 6 + 10 * hash(i, 68)
			big("Block", v(size, size, 4), CFrame.new(0, y, -0.2 * y) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, r) * CFrame.Angles(0, 0, i), if i % 3 == 0 then "#ff9ab8" else "#7a2458", "plastic")
		end
		for e = -1, 1, 2 do
			-- Eyes: gold, slit, under a heavy lid.
			local eye = CFrame.new(e * 52, 12, 46) * CFrame.Angles(0, e * 0.42, 0)
			big("Ball", v(44, 44, 44), eye, "#5c1a48", "plastic")
			big("Ball", v(37, 37, 37), eye * CFrame.new(0, -1, 6), "#ffd23f", "neon")
			big("Block", v(6, 27, 6), eye * CFrame.new(-e * 2, -1, 22.4), "#1a0c20", "plastic")
			big("Block", v(3, 4, 3), eye * CFrame.new(-e * 2 + 5, 7, 23.6), "#ffffff", "neon")
			big("Block", v(50, 17, 28), eye * CFrame.new(0, 18, 9) * CFrame.Angles(0.35, 0, e * -0.34), "#8a2658", "plastic")
			big("Block", v(42, 9, 22), eye * CFrame.new(0, -20, 8) * CFrame.Angles(-0.3, 0, e * 0.1), "#8a2658", "plastic")
			-- Fins at the crown.
			big("Wedge", v(6, 56, 48), CFrame.new(e * 62, 122, -30) * CFrame.Angles(0, -e * math.pi / 2, 0) * CFrame.Angles(0.5, 0, 0), "#cc4a72", "plastic")
		end
		-- The beak.
		Kit.peak(b, CFrame.new(0, -30 * BIG, 58 * BIG) * CFrame.Angles(1.9, 0, 0), 32 * BIG, 30 * BIG, { "#2a1a30", "#3a2540" }, "plastic")
		Kit.peak(b, CFrame.new(0, -46 * BIG, 54 * BIG) * CFrame.Angles(1.3, 0, 0), 26 * BIG, 24 * BIG, { "#3a2540", "#2a1a30" }, "plastic")
	end)
	local arms: { Limb } = {}
	for i = 1, 8 do
		arms[i] = limb(i, 46, if low then 13 else 18)
	end
	local glow = b.puff("glow", KRAKEN * CFrame.new(0, 120, -260), 1900, 1400, hex("#4bf0e0"), 0.4)
	-- What's thrown up as you burst out: glass, and a storm of bubbles.
	local glass: { BasePart } = {}
	for i = 1, if low then 30 else 80 do
		glass[i] = part("Wedge", v(0.5, 3 + 6 * hash(i, 71), 2 + 5 * hash(i, 72)), AWAY, "#c8fbff", if i % 3 == 0 then "neon" else "glass", 0.25)
	end

	local function pose(m: Kit.Moment)
		local t, d, since = m.t, m.d, m.since
		local gone = since > 0.05
		for _, c in cars do
			local s = c.from + c.speed * math.max(-1, t)
			m.carry(c.car, if not gone and s < stop - 20 then path.road(s) * CFrame.new(c.lane, 0, 0) else AWAY)
		end
		for _, q in weeds do
			if not (m.due(q.k)) then
				continue
			end
			if q.s > d - 10 and q.s < d + 240 then
				local at = q.at
				for j, p in q.parts do
					at *= CFrame.Angles(0, 0, 0.17 * math.sin(t * 1.5 + q.k + j * 0.7)) * CFrame.new(0, 5.8, 0)
					m.move(p, at)
					at *= CFrame.new(0, 5.8, 0)
				end
			end
		end
		for _, q in cracks do
			local gap = q.s - d
			if gap < 200 then
				m.move(q.p, if gap < 190 and gap > -30 then q.at else AWAY)
			end
		end
		for _, q in jets do
			local soon = (q.s - d) / math.max(80, m.speed)
			if soon > 0.9 or q.s - d < 34 then
				for _, p in q.parts do
					m.move(p, AWAY)
				end
				m.move(q.q.part, AWAY)
			else
				local from = path.road(q.s) * CFrame.new(q.side * 23, 17, 0)
				for j, p in q.parts do
					local k = ((t * 2.6 + j / #q.parts) % 1)
					local x = -q.side * 34 * k
					local y = 2 * k - 21 * k * k
					local cf = from * CFrame.new(x, y, 0)
					m.move(p, CFrame.lookAt(cf.Position, cf.Position + from.RightVector * -q.side * 34 + Vector3.yAxis * (2 - 42 * k)))
				end
				m.move(q.q.part, from * CFrame.new(-q.side * 32, -18, 0))
			end
		end
		-- Shoals keep pace alongside, turning together.
		for _, q in fish do
			if not (m.due(q.k)) then
				continue
			end
			local shoal = q.k // 14
			local side = if shoal % 2 == 0 then 1 else -1
			local s = (hash(shoal, 81) * 260 + d * 0.72 + t * 14) % (run + 60)
			local at = path.flat(s) * CFrame.new(side * (46 + 9 * hash(q.k, 82) + 5 * math.sin(t * 1.3 + shoal)), 8 + 26 * hash(q.k, 83) + 4 * math.sin(t * 1.7 + shoal), 26 * (hash(q.k, 84) - 0.5)) * CFrame.Angles(0, 0.3 * math.sin(t * 1.3 + shoal), 0)
			m.move(q.body, at)
			m.move(q.tail, at * CFrame.new(0, 0, 2.6) * CFrame.Angles(0, 0.5 * math.sin(t * 16 + q.k), 0) * CFrame.new(0, 0, 0.3))
		end
		m.carry(whale, if since < 0.2 then path.flat(150 + 58 * t) * CFrame.new(-78 + 12 * t, 38 + 3 * math.sin(t), 0) * CFrame.Angles(0.06 * math.sin(t * 1.4), 0.12, 0.08) else AWAY)
		-- The arms round the tunnel: up over it from one side, and squeezing.
		for _, q in grips do
			local soon = (q.s - d) / math.max(80, m.speed)
			if soon > 1.6 or soon < -0.2 or gone then
				hide(m, q.l)
				continue
			end
			local k = smooth(seg(1.25 - soon, 0, 0.8))
			local base = path.road(q.s) * CFrame.new(0, 3, 0)
			local squeeze = 1 - 0.05 * k * math.sin(t * 7 + q.k)
			lay(m, q.l, function(u: number): Vector3
				-- (Round it in a coil; before it takes hold it stands off, waving.)
				local a = -0.7 + 4.3 * u
				local r = (ROUND + 5 + 4 * u) * squeeze + (1 - k) * (70 * u + 14 * math.sin(t * 3 + u * 5))
				return (base * CFrame.new(q.side * math.cos(a) * r, math.sin(a) * r, (u - 0.5) * 38)).Position
			end, base.Position)
		end
		-- The kraken itself: it rises to meet you, and its arms open round the prize.
		local a = math.max(0, since)
		local rise = 1 - math.exp(-a * 2.2)
		local here = KRAKEN * CFrame.new(5 * math.sin(t * 0.6), -230 + 206 * rise + 4 * math.sin(t * 0.9), -60 * (1 - rise)) * CFrame.Angles(0.05 * math.sin(t * 0.8) + 0.1 * (1 - rise), 0.05 * math.sin(t * 0.5), 0.03 * math.sin(t * 0.7))
		if since > -0.4 then
			m.carry(head, here)
			local face = here.Position + here.LookVector * -400 + v(0, 40, 0)
			for i, l in arms do
				local side = if i % 2 == 0 then 1 else -1
				local rank = (i - 1) // 2 -- 0..3, from the top ones down
				local open = rise * (0.9 + 0.1 * math.sin(t * 1.1 + i))
				lay(m, l, function(u: number): Vector3
					-- Out from under the head, sweeping wide, and curling in at the tip.
					local reach = 118 + 300 * u ^ 0.8 * (0.55 + 0.45 * open)
					local up = -70 - 34 * rank + (330 - 130 * rank) * u ^ 1.4 * open
					local curl = seg(u, 0.55, 1)
					local wave = math.sin(t * 1.6 + i * 1.3 - u * 5) * 24 * u
					local x = reach + wave - 150 * curl ^ 1.6
					local y = up + 12 * math.sin(t * 1.2 + i - u * 4) * u + 56 * math.sin(curl * math.pi) * (if rank < 2 then 1 else -0.6)
					return (here * CFrame.new(side * x, y, 110 + 150 * u * open - 60 * curl)).Position
				end, face)
			end
		else
			m.carry(head, AWAY)
			for _, l in arms do
				hide(m, l)
			end
		end
		glow.img.ImageTransparency = 0.62 - 0.25 * rise
		for i, p in glass do
			local k = since + 0.12
			if k <= 0 or k > 2.6 then
				m.move(p, AWAY)
			else
				local ang = i * 2.39996
				local go = 1 - math.exp(-k * 1.6)
				local r = 20 + (70 + 90 * hash(i, 85)) * go
				m.move(p, edge * CFrame.new(math.cos(ang) * r, 6 + math.sin(ang) * r + 8 * k, -20 - (190 + 170 * hash(i, 86)) * go) * CFrame.Angles(k * 4 + i, i, k * 3))
			end
		end
		local eye = m.cam.Position
		local burst = if since > -0.1 then 1 else 0
		for i, p in bubbles do
			if not (m.due(i)) then
				continue
			end
			-- (Kept outside the tunnel till it's broken.)
			local at = Kit.air(i, eye, t, v(3, 16, 2), v(150, 80, 170), 10)
			if burst == 0 then
				local rel = (at - eye)
				local flat = m.cam.RightVector * rel:Dot(m.cam.RightVector) + m.cam.UpVector * rel:Dot(m.cam.UpVector)
				if flat.Magnitude < 33 then
					at += flat.Unit * (33 - flat.Magnitude)
				end
			end
			m.move(p, CFrame.new(at))
		end
	end
	local function sway(d: number): number
		local x = 0
		for _, q in { { 150, 7 }, { 330, -7 }, { 580, 7 } } do
			x += q[2] * math.exp(-((d - q[1]) / 42) ^ 2)
		end
		return x * (1 - smooth(seg(d, stop - 90, stop - 10)))
	end
	return path, pose, sway
end

return {
	time = 4.5,
	speed = { 72, 395 },
	fov = { 66, 102 },
	height = 7,
	shake = 1.55,
	look = {
		ambient = hex("#a8c8d0"),
		brightness = 0.7,
		exposure = 0.05,
		bloom = 0.7,
		threshold = 1.35,
		saturation = 0.14,
		contrast = 0.15,
		fog = hex("#0f4a66"),
		fogStart = 130,
		fogEnd = 1250,
	},
	new = new,
} :: Kit.Set
