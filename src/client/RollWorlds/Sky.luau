--!strict
-- The Lucky Roll's seventh place (1 in ten million and up): a road of stone through the sky at dawn,
-- under red gates and past islands hung in the air, with a dragon winding round it all the way, that
-- coils about the prize at the end and breathes fire over your head.

local Kit = require(script.Parent.Kit)
local hex, hash, seg, smooth = Kit.hex, Kit.hash, Kit.seg, Kit.smooth

local JADE = { "#1fa67a", "#17906c", "#2bb98a" }
local GOLD = "#ffc83c"
local BLOSSOM = { "#ff9ecb", "#ffb8da", "#ff86bd" }
local ROCK = { "#8a6f9c", "#7a628e", "#9a7fa8" }
local SLAB = 20

local function v(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

local function new(b: Kit.Build, run: number): (Kit.Path, (Kit.Moment) -> (), (number) -> number)
	local part = b.part
	local low = b.low
	local AWAY = CFrame.new(0, -900, 0)
	local stop = run - 30
	local path = Kit.path({
		{ long = 110 },
		{ long = 180, turn = 50, climb = 9 },
		{ long = 200, turn = -72, climb = -9 },
		{ long = 210, turn = 40, climb = 4, roll = 360 },
		{ long = stop - 780, turn = -34, climb = 10 },
		{ long = 80, turn = 0, climb = 6, roll = 360 },
		{ long = 180, climb = 0, roll = 360 },
	})

	-- ── The road: great flagstones edged in gold, each drifting up into its place ──
	type Slab = { s: number, g: Kit.Group, home: CFrame, k: number }
	local slabs: { Slab } = {}
	for i = -1, math.floor(stop / SLAB) do
		local s = i * SLAB + SLAB / 2
		local at = path.at(math.max(0, s)) * CFrame.new(0, 0, if s < 0 then -s else 0)
		table.insert(slabs, { s = s, home = at, k = i, g = b.group(at, function()
			part("Block", v(42, 2, SLAB - 0.6), at * CFrame.new(0, -1, 0), "#6a5a86", "plastic")
			for x = -14, 14, 14 do
				part("Block", v(12.6, 0.12, SLAB - 2.2), at * CFrame.new(x, 0.03, 0), if (i + x // 14) % 2 == 0 then "#7c6a99" else "#746292", "plastic")
			end
			part("Block", v(34, 5, SLAB - 5), at * CFrame.new(0, -4, 0) * CFrame.Angles(0, 0.05, 0.03), ROCK[i % 3 + 1], "slate")
			part("Block", v(20, 6, SLAB - 10), at * CFrame.new(2, -8.6, 0) * CFrame.Angles(0.06, 0.4, 0.05), ROCK[(i + 1) % 3 + 1], "slate")
			for side = -1, 1, 2 do
				part("Block", v(1.6, 1.6, SLAB - 0.6), at * CFrame.new(side * 20.6, 0.4, 0), GOLD, "metal")
				b.glows(part("Block", v(0.5, 0.5, SLAB - 0.6), at * CFrame.new(side * 19.3, 0.2, 0), "#ffffff", "neon"))
				if i % 2 == 0 then
					-- (A stone lantern, lit.)
					local post = at * CFrame.new(side * 20.6, 0, 0)
					part("Block", v(1.8, 5, 1.8), post * CFrame.new(0, 3, 0), "#9a8ab4", "slate")
					part("Block", v(3, 3, 3), post * CFrame.new(0, 7, 0), "#ffdf9a", "neon")
					Kit.peak(b, post * CFrame.new(0, 8.5, 0), 5, 2.6, { "#c23a4a", "#a82f40" }, "plastic")
				end
			end
			if i % 2 == 0 then
				for x = -0.9, 0.9, 1.8 do
					part("Block", v(0.7, 0.16, 10), at * CFrame.new(x, 0.05, 0), "#ffd76a", "plastic")
				end
			end
		end) })
	end

	-- ── Red gates to go under ──
	for i = 1, math.floor((stop - 60) / 105) do
		local at = path.at(40 + i * 100)
		for side = -1, 1, 2 do
			for e = 0, 1 do
				part("Block", v(4, 50, 4), at * CFrame.new(side * 27, 18, 0) * CFrame.Angles(0, e * math.pi / 4, side * 0.04), if e == 0 then "#e0424e" else "#c93844", "plastic")
			end
			part("Block", v(7, 5, 7), at * CFrame.new(side * 27.6, -5, 0), "#4a3a5c", "slate")
			part("Block", v(18, 3.4, 6), at * CFrame.new(side * 32, 46.6, 0) * CFrame.Angles(0, 0, side * 0.2), "#3a2c4c", "plastic")
			part("Block", v(17, 2.6, 4.6), at * CFrame.new(side * 31.6, 43.6, 0) * CFrame.Angles(0, 0, side * 0.2), "#e0424e", "plastic")
		end
		part("Block", v(50, 3.4, 6), at * CFrame.new(0, 45, 0), "#3a2c4c", "plastic")
		part("Block", v(50, 2.6, 4.6), at * CFrame.new(0, 42, 0), "#e0424e", "plastic")
		part("Block", v(62, 3, 3.4), at * CFrame.new(0, 34, 0), "#e0424e", "plastic")
		part("Block", v(7, 8, 2), at * CFrame.new(0, 38, 1), GOLD, "metal")
		b.glows(part("Block", v(4.6, 5.6, 2.2), at * CFrame.new(0, 38, 1.1), "#ffffff", "neon"))
		for x = -20, 20, 8 do
			part("Block", v(1.6, 4, 0.4), at * CFrame.new(x, 30.6, 0.4) * CFrame.Angles(0, 0, 0.1), "#fff4fa", "plastic")
		end
	end

	-- ── Islands in the air: rock below, grass on top, a pagoda or blossom trees, a fall off the edge ──
	local function tree(at: CFrame, h: number, k: number)
		part("Block", v(h * 0.1, h * 0.6, h * 0.1), at * CFrame.new(0, h * 0.28, 0) * CFrame.Angles(0, 0, 0.12), "#6b4a58", "plastic")
		for j = 1, if low then 3 else 6 do
			local a = j * 1.05 + k
			local r = if j == 6 then 0 else h * 0.26
			local size = h * (0.34 + 0.14 * hash(k, j))
			part("Block", v(size, size * 0.7, size), at * CFrame.new(math.cos(a) * r, h * (0.62 + 0.1 * (j % 2) + (if j == 6 then 0.22 else 0)), math.sin(a) * r) * CFrame.Angles(0.2 * j, a, 0.2), BLOSSOM[(j + k) % 3 + 1], "plastic")
		end
	end
	local function pagoda(at: CFrame, w: number, floors: number)
		part("Block", v(w * 1.3, 3, w * 1.3), at * CFrame.new(0, 1.5, 0), "#b8a8c8", "slate")
		local y = 3
		for f = 1, floors do
			local wide = w * (1 - 0.12 * (f - 1))
			local tall = w * 0.42
			part("Block", v(wide * 0.72, tall, wide * 0.72), at * CFrame.new(0, y + tall / 2, 0), "#fff0e2", "plastic")
			for e = 0, 3 do
				local face = at * CFrame.new(0, y + tall / 2, 0) * CFrame.Angles(0, e * math.pi / 2, 0)
				part("Block", v(wide * 0.26, tall * 0.6, 0.6), face * CFrame.new(0, 0, wide * 0.36 + 0.1), "#ffd27a", "neon")
				part("Block", v(wide * 0.06, tall, wide * 0.06), face * CFrame.new(wide * 0.36, 0, wide * 0.36), "#d83c4a", "plastic")
				-- (Roofs that turn up at the corners.)
				part("Wedge", v(wide * 1.06, wide * 0.24, wide * 0.36), at * CFrame.new(0, y + tall + wide * 0.1, 0) * CFrame.Angles(0, e * math.pi / 2 + math.pi, 0) * CFrame.new(0, 0, -wide * 0.4), if e % 2 == 0 then "#c23a4a" else "#b03342", "plastic")
				part("Block", v(wide * 0.09, wide * 0.09, wide * 0.3), face * CFrame.new(wide * 0.54, tall / 2 + wide * 0.03, wide * 0.54) * CFrame.Angles(0, math.pi / 4, 0) * CFrame.Angles(0.5, 0, 0), GOLD, "metal")
			end
			part("Block", v(wide * 0.8, 1, wide * 0.8), at * CFrame.new(0, y + tall + wide * 0.21, 0), "#c23a4a", "plastic")
			y += tall + wide * 0.2
		end
		Kit.peak(b, at * CFrame.new(0, y, 0), w * 0.5, w * 0.4, { "#c23a4a", "#b03342" }, "plastic")
		part("Block", v(1.4, w * 0.4, 1.4), at * CFrame.new(0, y + w * 0.5, 0), GOLD, "metal")
	end
	type Isle = { g: Kit.Group, home: CFrame, s: number, k: number }
	local isles: { Isle } = {}
	local function isle(k: number, s: number, home: CFrame, w: number, kind: number)
		table.insert(isles, { s = s, home = home, k = k, g = b.group(home, function()
			for e = 0, 1 do
				part("Block", v(w, 5, w * 0.8), home * CFrame.new(0, -2.5 - 0.1 * e, 0) * CFrame.Angles(0, e * 0.8 + k, 0), if e == 0 then "#6fc07a" else "#64b274", "plastic")
				part("Block", v(w * 0.92, 12, w * 0.74), home * CFrame.new(0, -10, 0) * CFrame.Angles(0, e * 0.8 + k, 0), ROCK[(k + e) % 3 + 1], "slate")
			end
			Kit.peak(b, home * CFrame.new(0, -15, 0) * CFrame.Angles(math.pi, k, 0), w * 0.94, w * 0.95, ROCK, "slate")
			Kit.peak(b, home * CFrame.new(w * 0.22, -14, w * 0.1) * CFrame.Angles(math.pi, k + 0.6, 0), w * 0.5, w * 0.72, ROCK, "slate")
			Kit.peak(b, home * CFrame.new(-w * 0.24, -14, w * 0.14) * CFrame.Angles(math.pi, k + 1.1, 0), w * 0.44, w * 0.5, ROCK, "slate")
			if kind == 0 then
				pagoda(home * CFrame.new(-w * 0.06, 0, -w * 0.06), w * 0.42, if low then 2 else 3)
				tree(home * CFrame.new(w * 0.32, 0, w * 0.2), w * 0.34, k)
			else
				for j = 1, 3 do
					tree(home * CFrame.new((hash(k, j + 11) - 0.5) * w * 0.7, 0, (hash(k, j + 14) - 0.5) * w * 0.5), w * (0.34 + 0.16 * hash(k, j + 17)), k + j)
				end
				Kit.rock(b, home * CFrame.new(-w * 0.26, 2, w * 0.2), v(w * 0.2, w * 0.18, w * 0.2), "#b0a0c0", k)
			end
			-- The fall: strands of water off the front, thinning out into the air.
			for j = -1, 1 do
				local long = w * (1.3 + 0.5 * hash(k, j + 21))
				part("Block", v(w * 0.07, long, 1.6), home * CFrame.new(w * 0.1 + j * w * 0.066, -long / 2, w * 0.46 + 0.4 * j), if j == 0 then "#f2fbff" else "#bfe8ff", "neon", 0.12)
				part("Block", v(w * 0.05, long * 0.6, 1.2), home * CFrame.new(w * 0.1 + j * w * 0.066, -long * 1.25, w * 0.46), "#e8f8ff", "neon", 0.6)
			end
		end) })
	end
	local count = math.floor(run / 78)
	for k = 1, count do
		local s = 60 + (k - 1) * 78
		local side = if k % 2 == 0 then -1 else 1
		isle(k, s, path.flat(s) * CFrame.new(side * (84 + 46 * hash(k, 31)), -26 + 60 * hash(k, 32), 0) * CFrame.Angles(0, hash(k, 33) * 0.8 - 0.4, 0), 50 + 28 * hash(k, 34), k % 2)
	end
	local edge = path.flat(stop)
	for k = 1, 8 do
		local side = if k % 2 == 0 then -1 else 1
		local rank = (k - 1) // 2
		isle(50 + k, run, edge * CFrame.new(side * (190 + 78 * rank), -40 + 66 * hash(k, 35), -330 - 120 * rank) * CFrame.Angles(0, -side * 0.3, 0), 84 + 34 * hash(k, 36), k // 2 % 2)
	end
	-- The palace at the end, over it all.
	local hall = edge * CFrame.new(0, -70, -800)
	Kit.peak(b, hall * CFrame.Angles(math.pi, 0.4, 0), 420, 300, ROCK, "slate")
	for e = 0, 1 do
		part("Block", v(400, 20, 300), hall * CFrame.Angles(0, e * 0.7, 0), "#6fc07a", "plastic")
	end
	pagoda(hall * CFrame.new(0, 8, 0), 170, 4)
	for e = -1, 1, 2 do
		pagoda(hall * CFrame.new(e * 145, 8, 30), 70, 3)
		for j = 1, 3 do
			tree(hall * CFrame.new(e * (80 + 34 * j), 10, 104), 40 + 10 * j, j)
		end
	end

	-- ── The sea of cloud below, the sun behind, petals in the wind ──
	local banks: { { q: Kit.Picture, s: number, x: number, y: number, k: number } } = {}
	for i = 1, if low then 26 else 64 do
		table.insert(banks, { k = i, s = (run + 260) * hash(i, 41), x = (hash(i, 42) - 0.5) * 760, y = -120 - 50 * hash(i, 43), q = b.puff("stormpuff", AWAY, 260 + 170 * hash(i, 44), 130 + 70 * hash(i, 45), hex(({ "#ffffff", "#ffe0ee", "#ffd0b8", "#f0c8ff" })[i % 4 + 1]), 0.05) })
	end
	for i = 1, if low then 10 else 22 do
		b.puff("stormpuff", edge * CFrame.new((i - 11.5) * 120, -120 + 50 * hash(i, 46), -480 - 560 * hash(i, 47)), 460, 210, hex(({ "#ffffff", "#ffdbe8", "#ffc8b0" })[i % 3 + 1]), 0.05)
	end
	local sun = edge * CFrame.new(0, 130, -1350)
	part("Ball", v(520, 520, 520), sun, "#ffe27a", "neon")
	b.puff("glow", sun * CFrame.new(0, 0, 280), 2100, 2100, hex("#ffe08a"), 0.25)
	b.puff("glow", sun * CFrame.new(0, 560, 330), 2200, 760, hex("#8f7cf0"), 0.2)
	b.puff("glow", sun * CFrame.new(0, -160, 300), 2300, 560, hex("#ffd9a0"), 0.15)
	local petals: { BasePart } = {}
	for i = 1, if low then 50 else 120 do
		petals[i] = part("Block", v(0.7, 0.08, 0.45), AWAY, BLOSSOM[i % 3 + 1], "neon")
	end
	local wisps: { { q: Kit.Picture, k: number } } = {}
	for i = 1, if low then 5 else 10 do
		wisps[i] = { k = i, q = b.puff("stormpuff", AWAY, 90, 40, hex("#fff0f6"), 0.5) }
	end

	-- ── The dragon ──
	local LONG = if low then 36 else 58 -- pieces of its back
	local GAP = 12 -- studs from one to the next
	local function girth(i: number): number
		local u = i / LONG
		return 25 * math.min(1, 0.72 + u * 3) * (1 - smooth(seg(u, 0.45, 1)) * 0.86)
	end
	local spine: { Kit.Group } = {}
	for i = 1, LONG do
		local w = girth(i)
		spine[i] = b.group(CFrame.identity, function()
			part("Block", v(w, w * 0.8, GAP * 1.35), CFrame.identity, JADE[i % 3 + 1], "plastic")
			part("Block", v(w * 0.78, w, GAP * 1.3), CFrame.identity, JADE[(i + 1) % 3 + 1], "plastic")
			part("Block", v(w * 0.6, w * 0.2, GAP * 1.32), CFrame.new(0, -w * 0.5, 0), "#ffe6a8", "plastic")
			part("Wedge", v(w * 0.16, w * 0.56, GAP * 0.95), CFrame.new(0, w * 0.74, 0), GOLD, "plastic")
			if i % 2 == 0 and not low then
				for e = -1, 1, 2 do
					part("Block", v(w * 0.1, w * 0.4, GAP * 0.7), CFrame.new(e * w * 0.5, w * 0.1, 0) * CFrame.Angles(0.785, 0, 0), "#7ff0c0", "plastic")
				end
			end
			if i == 11 or i == 34 then
				-- Its legs, claws out.
				for e = -1, 1, 2 do
					part("Block", v(6, 17, 7), CFrame.new(e * w * 0.66, -w * 0.4, 0) * CFrame.Angles(0.5, 0, e * 0.6), JADE[2], "plastic")
					part("Block", v(4.6, 14, 4.6), CFrame.new(e * w * 1.06, -w * 0.9, -5) * CFrame.Angles(-0.7, 0, e * 0.2), JADE[1], "plastic")
					for c = -1, 1 do
						Kit.peak(b, CFrame.new(e * w * 1.1 + c * 2.6, -w * 1.2, -9) * CFrame.Angles(-1.9, 0, 0), 2.6, 7, { GOLD, "#ffe08a" }, "plastic")
					end
					part("Wedge", v(1, 10, 12), CFrame.new(e * w * 0.8, 0, 8), GOLD, "plastic")
				end
			end
			if i == LONG then
				for e = -1, 1 do
					part("Wedge", v(1.2, 11, 24), CFrame.new(e * 3, 2 - math.abs(e) * 2, 12) * CFrame.Angles(0.1, e * 0.4 + math.pi, 0), if e == 0 then "#ff7a4c" else GOLD, "plastic")
				end
			end
		end)
	end
	local jaw: Kit.Group
	local face = b.group(CFrame.identity, function()
		-- (Looking along -Z.)
		part("Block", v(23, 17, 22), CFrame.new(0, 1, 0), JADE[1], "plastic")
		part("Block", v(19, 20, 18), CFrame.new(0, 2, 2), JADE[3], "plastic")
		part("Block", v(16, 8, 22), CFrame.new(0, 1, -19), JADE[2], "plastic")
		part("Block", v(18, 5, 9), CFrame.new(0, 4.6, -27), JADE[3], "plastic")
		part("Block", v(12, 3, 24), CFrame.new(0, 6, -16) * CFrame.Angles(-0.12, 0, 0), GOLD, "plastic")
		for e = -1, 1, 2 do
			part("Ball", v(4.4, 4.4, 4.4), CFrame.new(e * 5.4, 7.4, -28), JADE[1], "plastic")
			part("Block", v(1.6, 1.6, 1), CFrame.new(e * 5.4, 7.6, -30.2), "#0c3a30", "plastic")
			-- Eyes, brows, horns, ears, whiskers and teeth.
			part("Ball", v(8, 8, 8), CFrame.new(e * 8.6, 7, -8), "#ffe14a", "neon")
			part("Block", v(1.6, 6.4, 2), CFrame.new(e * 9.4, 7, -11.6) * CFrame.Angles(0, -e * 0.4, 0), "#2a0f18", "plastic")
			part("Block", v(10, 4, 12), CFrame.new(e * 8.6, 11.4, -8) * CFrame.Angles(0.24, 0, e * 0.42), GOLD, "plastic")
			local was = v(e * 6, 11, 4)
			for j = 1, 5 do
				local to = v(e * (6 + j * 2.6 + 0.5 * j * j), 11 + j * 5 - 0.3 * j * j, 4 + j * 6.4)
				local w = 5 - 0.8 * j
				part("Block", v(w, w, (to - was).Magnitude + 1.4), CFrame.lookAt((was + to) / 2, to), Kit.shade("#ffe6b0", -0.06 * j), "plastic")
				if j == 2 then
					Kit.peak(b, CFrame.new(to) * CFrame.Angles(0.5, 0, -e * 0.7), 3.4, 11, { "#ffe6b0", "#e8c88a" }, "plastic")
				end
				was = to
			end
			part("Wedge", v(1.4, 9, 13), CFrame.new(e * 14, 4, 9) * CFrame.Angles(0, math.pi - e * 0.5, 0), "#ff7a4c", "plastic")
			for j = 0, 3 do
				Kit.peak(b, CFrame.new(e * 7, -2.6, -29 + j * 5) * CFrame.Angles(math.pi, 0, 0), 2.4, if j == 0 then 7 else 4, { "#ffffff", "#f0e8ff" }, "plastic")
			end
		end
		for j = 1, if low then 8 else 16 do
			-- (The mane, back off its head like flame.)
			local a = j / (if low then 8 else 16) * math.pi * 1.5 - math.pi * 0.25
			part("Wedge", v(3, 9, 22 + 8 * hash(j, 61)), CFrame.new(math.cos(a) * 12, 2 + math.sin(a) * 11, 16) * CFrame.Angles(0, math.pi, a) * CFrame.Angles(-0.2, 0, 0), if j % 2 == 0 then "#ff7a4c" else "#ffa23c", "plastic")
		end
	end)
	jaw = b.group(CFrame.identity, function()
		part("Block", v(14, 4, 26), CFrame.new(0, -2, -15), JADE[2], "plastic")
		part("Block", v(10, 1.4, 22), CFrame.new(0, 0.6, -14), "#ff5a6e", "plastic")
		part("Wedge", v(5, 10, 9), CFrame.new(0, -7, -20), "#ffa23c", "plastic")
		for e = -1, 1, 2 do
			for j = 0, 2 do
				Kit.peak(b, CFrame.new(e * 6, 0, -26 + j * 6), 2.2, 4.4, { "#ffffff", "#f0e8ff" }, "plastic")
			end
		end
	end)
	local whiskers: { { BasePart } } = { {}, {} }
	for e = 1, 2 do
		for j = 1, 9 do
			whiskers[e][j] = part("Block", v(1.5 - 0.13 * j, 1.5 - 0.13 * j, 1), AWAY, GOLD, "plastic")
		end
	end
	-- The pearl it has come for is the prize; its breath goes over you.
	local fire: { { p: BasePart, k: number } } = {}
	for i = 1, if low then 36 else 70 do
		local size = 3 + 7 * hash(i, 71)
		fire[i] = { k = i, p = part("Block", v(size, size, size * 1.5), AWAY, ({ "#ff6a1c", "#ff9a2a", "#ffc04a", "#ff4a2c" })[i % 4 + 1], "neon", 0.2) }
	end
	local flare = b.puff("glow", AWAY, 74, 74, hex("#ffb04a"), 0.4)

	-- Round the prize: a great loop and a half, the head coming over the top of it to look at you.
	local middle = edge * CFrame.new(0, 26, -385)
	local function coil(far: number, t: number): Vector3 -- `far`: studs back from its head
		local r = 104 + 0.05 * far + 5 * math.sin(far * 0.03 - t * 1.6)
		local a = 0.5 + far / 112 + 0.05 * math.sin(t * 0.7)
		local z = -0.13 * far + 13 * math.sin(far * 0.035 - t * 1.4)
		if far < 90 then
			-- (Neck: up off the ring and out over it.)
			local k = smooth(1 - far / 90)
			z += 44 * k
			r += 8 * math.sin(k * math.pi)
			a += 0.12 * k
		end
		return (middle * CFrame.new(math.cos(a) * r * 1.22, math.sin(a) * r * 0.86, z)).Position
	end

	local function pose(m: Kit.Moment)
		local t, d, since = m.t, m.d, m.since
		local lead = 130 + m.speed * 0.4
		for _, q in slabs do
			local gap = q.s - d
			if gap > lead + 300 then
				m.carry(q.g, AWAY)
			elseif gap > -80 then
				local off = seg(gap, lead * 0.45, lead + 290) ^ 1.7
				m.carry(q.g, q.home * CFrame.new((hash(q.k, 81) - 0.5) * 150 * off, -170 * off, 0) * CFrame.Angles(off * (hash(q.k, 82) - 0.5) * 4, off * 2, off * (hash(q.k, 83) - 0.5) * 4))
			end
		end
		for _, q in isles do
			local gap = q.s - d
			if q.k > 50 and gap < 240 then
				m.carry(q.g, q.home * CFrame.new(0, 3 * math.sin(t * 0.8 + q.k * 1.7), 0))
			end
		end
		for _, q in banks do
			if not (m.due(q.k)) then
				continue
			end
			m.move(q.q.part, path.flat(q.s) * CFrame.new(q.x + 6 * t, q.y + 4 * math.sin(t * 0.4 + q.k), 0))
		end

		-- The dragon: winding round the road ahead of you, and at the end, round the prize.
		local a = math.max(0, since)
		local out = smooth(seg(t, 0.2, 1.4)) -- (it comes down out of the sky at the start)
		local ahead = d + 150 + 150 * m.u + 40 * math.sin(t * 0.8)
		local function wind(far: number): Vector3
			local s = math.max(0, ahead - far * 0.9)
			local turn = s * 0.021 + t * 0.5
			local r = 46 + 9 * math.sin(s * 0.013)
			local p = (path.flat(s) * CFrame.new(math.cos(turn) * r * 1.25, 14 + math.sin(turn) * r, 0)).Position
			return p + v(0, 260 * (1 - out) * (1 + far / 300), 0)
		end
		local k = smooth(seg(since, -0.75, 0.95))
		local function back(far: number): Vector3
			if k <= 0 then
				return wind(far)
			end
			-- (Its head gets there first and the rest comes round after it.)
			local mine = smooth(math.clamp(k * 1.4 - far / (LONG * GAP) * 0.4, 0, 1))
			if mine >= 1 then
				return coil(far, t)
			end
			return wind(far):Lerp(coil(far, t), mine)
		end
		local was = back(14)
		local up = Vector3.yAxis
		for i, g in spine do
			local to = back(14 + i * GAP)
			local way = was - to
			if way.Magnitude > 0.01 then
				-- (Its up carried along from piece to piece, so it never flips over.)
				local side = way.Unit:Cross(up)
				up = (if side.Magnitude > 0.05 then side.Unit else m.cam.RightVector):Cross(way.Unit)
				local at = CFrame.lookAt((was + to) / 2, was, up)
				m.carry(g, at)
			end
			was = to
		end
		local neck, tip = back(16), back(0)
		local ahead2 = CFrame.lookAt(tip, tip + (tip - neck), Vector3.yAxis)
		-- (It roars out past you, up and to the side, then turns to look you in the eye.)
		local roar = smooth(seg(since, 0.75, 1.05)) * (1 - smooth(seg(since, 2.3, 2.8)))
		local past = smooth(seg(since, 0.45, 0.95)) * (1 - smooth(seg(since, 2.3, 3)))
		local you = CFrame.lookAt(tip, (m.cam * CFrame.new(150 * past, 14 + 62 * past, -30 * past)).Position, Vector3.yAxis)
		local gaze = smooth(seg(since, -0.1, 0.9))
		local headAt = ahead2:Lerp(you, gaze) * CFrame.Angles(0.05 * math.sin(t * 1.7), 0.07 * math.sin(t * 1.1), 0.06 * math.sin(t * 1.3))
		m.carry(face, headAt)
		m.carry(jaw, headAt * CFrame.new(0, -3.4, 0) * CFrame.Angles(-0.12 - 0.5 * roar - 0.1 * math.sin(t * 2) * (1 - roar), 0, 0))
		for e, list in whiskers do
			local side = if e == 1 then -1 else 1
			local from = (headAt * CFrame.new(side * 8, 2, -28)).Position
			for j, p in list do
				local u = j / #list
				local to = (headAt * CFrame.new(side * (8 + 26 * u ^ 0.7), 2 + 7 * math.sin(t * 2.4 - u * 4 + e) * u + 5 * u, -28 + 44 * u ^ 1.4)).Position
				local w = p.Size.X
				local need = (to - from).Magnitude + 0.5
				if math.abs(p.Size.Z - need) > 0.5 then
					p.Size = v(w, w, need + 0.25)
				end
				m.move(p, CFrame.lookAt((from + to) / 2, to))
				from = to
			end
		end
		local mouth = headAt * CFrame.new(0, -3, -32)
		for _, q in fire do
			local on = (t * 1.25 + hash(q.k, 72)) % 1
			if roar < 0.25 or on > roar then
				m.move(q.p, AWAY)
			else
				local wide = 3 + 46 * on ^ 1.2
				local ang = q.k * 2.4 + t * 3
				m.move(q.p, mouth * CFrame.new(math.cos(ang) * wide * hash(q.k, 73), 30 * on + math.sin(ang) * wide * hash(q.k, 73) * 0.6, -125 * on) * CFrame.Angles(t * 5 + q.k, q.k, t * 4))
			end
		end
		m.move(flare.part, if roar > 0.02 then mouth * CFrame.new(0, 0, -16) else AWAY)
		flare.img.ImageTransparency = 1 - 0.5 * roar

		local eye = m.cam.Position
		for i, p in petals do
			if not (m.due(i)) then
				continue
			end
			m.move(p, CFrame.new(Kit.air(i, eye, t, v(-20, -9, 12), v(90, 60, 120), 9)) * CFrame.Angles(t * 3 + i, t * 2 + i * 2, i))
		end
		for _, q in wisps do
			if not (m.due(q.k)) then
				continue
			end
			m.move(q.q.part, CFrame.new(Kit.air(q.k + 400, eye, t, v(-14, 0, 6), v(220, 90, 320), 42)))
			q.q.img.ImageTransparency = 0.55 + 0.25 * seg(since, -0.2, 0.4)
		end
	end
	local function sway(d: number): number
		return 5 * math.sin(d * 0.016) * smooth(seg(d, 60, 160)) * (1 - smooth(seg(d, stop - 120, stop - 10)))
	end
	return path, pose, sway
end

return {
	time = 5,
	speed = { 72, 415 },
	fov = { 66, 103 },
	height = 7.5,
	shake = 1.6,
	look = {
		ambient = hex("#ccb8d0"),
		brightness = 0.9,
		exposure = 0.05,
		bloom = 0.6,
		threshold = 1.45,
		saturation = 0.14,
		contrast = 0.14,
		fog = hex("#f59ac0"),
		fogStart = 300,
		fogEnd = 1900,
	},
	new = new,
} :: Kit.Set
