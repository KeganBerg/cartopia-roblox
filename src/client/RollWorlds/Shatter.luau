--!strict
-- The Lucky Roll's rarest place: a road through the wreck of a city, adrift in space. It puts
-- itself together out of the dark just ahead of you, rolls right over, and runs straight at a
-- cracking moon that blows open as the prize lands, with everything it threw hanging in the air.

local Kit = require(script.Parent.Kit)
local hex, hash, seg, smooth = Kit.hex, Kit.hash, Kit.seg, Kit.smooth

local FOG = "#120a34"
local SLAB = 22 -- how long each piece of the road is
local PAPER = { "#ffd58f", "#ffc36b", "#ffe6b8", "#a9d8ff", "#ffb0f0" }
local WALLS = { "#5b4f86", "#46558c", "#6a4a78", "#3f5f80" }
local MOON = 250 -- its radius

local function v(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end
-- A direction, all round.
local function dir(i: number, k: number): Vector3
	local y = hash(i, k) * 2 - 1
	local a = hash(i, k + 1) * math.pi * 2
	local r = math.sqrt(1 - y * y)
	return Vector3.new(math.cos(a) * r, y, math.sin(a) * r)
end
local function tumble(i: number, by: number): CFrame
	return CFrame.fromAxisAngle(dir(i, 71), by)
end

local function new(b: Kit.Build, run: number): (Kit.Path, (Kit.Moment) -> ())
	local part = b.part
	local stop = run - 40 -- where the road ends
	local path = Kit.path({
		{ long = 130 },
		{ long = 190, turn = 42, climb = 9 },
		{ long = 210, turn = -58, climb = -7 },
		{ long = 270, turn = 12, climb = 4, roll = 360 },
		{ long = 170, turn = 34, climb = 12, roll = 360 },
		{ long = math.max(60, run - 970), climb = 0, roll = 360 },
		{ long = 80, climb = 0, roll = 360 },
	})

	-- ── The road, in pieces ──
	type Slab = { s: number, g: Kit.Group, home: CFrame }
	local slabs: { Slab } = {}
	local n = math.floor(stop / SLAB)
	for i = -1, n do
		local s = i * SLAB + SLAB / 2
		local at = path.at(math.max(0, s)) * CFrame.new(0, 0, if s < 0 then -s else 0)
		local ragged = 3 * hash(i, 1)
		table.insert(slabs, { s = s, home = at, g = b.group(at, function()
			part("Block", v(46, 2, SLAB - 0.7), at * CFrame.new(0, -1, 0), "#454357", "plastic")
			-- (Patched, cracked, and its iron sticking out where it broke.)
			part("Block", v(9 + 8 * hash(i, 121), 0.06, 6 + 7 * hash(i, 122)), at * CFrame.new((hash(i, 123) - 0.5) * 26, 0.02, (hash(i, 124) - 0.5) * 7), "#3a3849", "plastic")
			local from = v((hash(i, 125) - 0.5) * 30, 0.05, -8)
			for j = 1, if b.low then 0 else 3 do
				local to = from + v((hash(i, 125 + j) - 0.5) * 12, 0, 4.6)
				part("Block", v(0.45, 0.06, (to - from).Magnitude + 0.3), at * CFrame.lookAt((from + to) / 2, to), "#1d1a2c", "plastic")
				from = to
			end
			for j = 1, if b.low then 2 else 5 do
				part("Block", v(0.35, 0.35, 5), at * CFrame.new(-18 + j * 6 + 3 * hash(i, 130 + j), -1.2, -SLAB / 2 - 0.6) * CFrame.Angles((hash(i, 136 + j) - 0.5) * 0.7, (hash(i, 142 + j) - 0.5) * 0.7, 0), "#8a6a5c", "metal")
			end
			if i % 5 == 2 then
				-- (An arrow, straight on.)
				for _, side in { -11, 11 } do
					part("Block", v(1, 0.08, 7), at * CFrame.new(side, 0.04, 2), "#dfe2f4", "plastic")
					for e = -1, 1, 2 do
						part("Block", v(1, 0.08, 4.4), at * CFrame.new(side + e * 1.3, 0.05, -1.9) * CFrame.Angles(0, e * 0.7, 0), "#dfe2f4", "plastic")
					end
				end
			end
			-- (The ground it was torn out of.)
			part("Block", v(40 - ragged, 6, SLAB - 4), at * CFrame.new(ragged / 2, -4.6, 0) * CFrame.Angles(0, 0.06, 0.03), "#4b3f63", "slate")
			part("Block", v(24, 7, SLAB - 9), at * CFrame.new(-5 + 10 * hash(i, 2), -10, 1) * CFrame.Angles(0.1, 0.4, 0.12), "#3e3355", "slate")
			for side = -1, 1, 2 do
				b.glows(part("Block", v(0.7, 0.9, SLAB - 0.7), at * CFrame.new(side * 23, 0.1, 0), "#ffffff", "neon"))
				part("Block", v(0.5, 0.08, SLAB - 0.7), at * CFrame.new(side * 20, 0.04, 0), "#f2ead2", "plastic")
			end
			if i % 2 == 0 then
				for x = -0.9, 0.9, 1.8 do
					part("Block", v(0.7, 0.08, 10), at * CFrame.new(x, 0.04, 0), "#ffcf4a", "plastic")
				end
			end
			if i % 3 == 0 then
				-- A street lamp still standing on it, still lit.
				local side = if i % 2 == 0 then 1 else -1
				part("Block", v(0.8, 20, 0.8), at * CFrame.new(side * 22, 10, 0), "#2b2f45", "metal")
				part("Block", v(8, 0.6, 0.7), at * CFrame.new(side * 18, 20, 0), "#2b2f45", "metal")
				part("Block", v(4.5, 0.5, 1.6), at * CFrame.new(side * 15.6, 19.5, 0), "#fff0cf", "neon")
			end
		end) })
	end

	-- ── The city it ran through, in lumps, any way up ──
	type Lump = { s: number, home: CFrame, g: Kit.Group, k: number }
	local lumps: { Lump } = {}
	local function lump(k: number, s: number, home: CFrame, towers: number, big: number)
		table.insert(lumps, { s = s, home = home, k = k, g = b.group(home, function()
			local wide = 46 * big
			part("Block", v(wide, 7, wide * 0.9), home * CFrame.new(0, -3.5, 0), "#5b4d78", "slate")
			part("Block", v(wide * 0.76, 13 * big, wide * 0.66), home * CFrame.new(2, -10 * big, 1) * CFrame.Angles(0.1, 0.5, 0.08), "#4b3f63", "slate")
			part("Block", v(wide * 0.42, 15 * big, wide * 0.38), home * CFrame.new(-2, -20 * big, 0) * CFrame.Angles(0.2, 0.9, 0.3), "#3e3355", "slate")
			for j = 1, towers do
				local w = (15 + 8 * hash(k, j)) * big
				local h = (34 + 62 * hash(k, j + 5)) * big
				local x = ((j - (towers + 1) / 2) * 20 + 4 * hash(k, j + 9)) * big
				local z = (hash(k, j + 12) - 0.5) * 16 * big
				local at = home * CFrame.new(x, 0, z) * CFrame.Angles((hash(k, j + 14) - 0.5) * 0.14, 0, (hash(k, j + 15) - 0.5) * 0.2)
				local wall = WALLS[(k + j) % #WALLS + 1]
				part("Block", v(w, h, w), at * CFrame.new(0, h / 2 - 1, 0), wall, "concrete")
				b.glows(part("Block", v(w + 0.7, 1, w + 0.7), at * CFrame.new(0, h - 2.5, 0), "#ffffff", "neon"))
				-- Broken off at the top.
				part("Wedge", v(w * 0.96, 11 * big, w * 0.9), at * CFrame.new(0, h + 4 * big, 0) * CFrame.Angles(0, hash(k, j + 17) * 6, 0), wall, "concrete")
				local floors = math.floor(h / 9)
				for r = 1, floors - 1 do
					for face = 0, 3 do
						if hash(k * 5 + r, j * 4 + face) > (if b.low then 0.74 else 0.5) then
							local shade = PAPER[math.floor(hash(k + r, j + face) * #PAPER) + 1]
							local two = hash(k * 3 + r, j * 4 + face) -- (one side of the floor, the other, or both)
							for e = -1, 1, 2 do
								if two * e < 0.62 * e or two < 0.3 then
									part("Block", v(w * 0.3, 4.2, 0.5), at * CFrame.Angles(0, face * math.pi / 2, 0) * CFrame.new(e * w * 0.2, r * 9, w / 2 + 0.1), shade, "neon")
								end
							end
						end
					end
				end
			end
		end) })
	end
	local count = math.floor(run / 62)
	for k = 1, count do
		local s = 70 + (k - 1) * 62
		local side = if k % 2 == 0 then -1 else 1
		local far = 66 + 70 * hash(k, 21)
		local up = (hash(k, 22) - 0.45) * 90
		local over = hash(k, 23) > 0.55 -- (this one hangs upside down)
		lump(k, s, path.at(s) * CFrame.new(side * far, up + (if over then 60 else -14), 0) * CFrame.Angles((hash(k, 24) - 0.5) * 0.7, hash(k, 25) * 6, if over then math.pi + 0.3 else (hash(k, 26) - 0.5) * 0.7), if k % 3 == 0 then 3 else 2, 0.8 + 0.5 * hash(k, 27))
	end
	-- (And round where it ends, so there's plenty to look at while the prize is up.)
	local last = path.flat(run)
	for k = 1, 6 do
		local side = if k % 2 == 0 then -1 else 1
		lump(100 + k, run, last * CFrame.new(side * (86 + 34 * ((k - 1) // 2)), -46 + 48 * ((k + 1) // 2 - 1) + 20 * hash(k, 31), -130 - 60 * ((k - 1) // 2)) * CFrame.Angles((hash(k, 32) - 0.5) * 0.9, hash(k, 33) * 6, (hash(k, 34) - 0.5) * 1.3), 2 + k % 2, 0.9)
	end

	-- Rubble hanging along the way: it's what goes by close that tells you how fast this is.
	for i = 1, if b.low then 60 else 170 do
		local s = 40 + (run - 90) * (i / (if b.low then 60 else 170))
		local a = hash(i, 151) * math.pi * 2
		local far = 34 + 60 * hash(i, 152) ^ 1.5
		local size = 2 + 7 * hash(i, 153) ^ 2
		part(if i % 3 == 0 then "Wedge" else "Block", v(size, size * (0.6 + 0.6 * hash(i, 154)), size * (0.8 + 0.6 * hash(i, 155))), path.at(s) * CFrame.new(math.cos(a) * far, math.sin(a) * far, 0) * tumble(i, i), if i % 6 == 0 then "#6a5f94" else "#54466f", "slate")
	end

	-- ── Cars, weightless ──
	local cars: { { home: CFrame, g: Kit.Group, s: number, k: number } } = {}
	for k, c in { { 175, -30, 20, "scatto" }, { 330, 34, 14, "vette" }, { 520, -32, 24, "kitsune" }, { 730, 30, 20, "gullwing" }, { run + 30, -46, 26, "rattler" }, { run + 46, 50, 6, "lowrider" } } do
		if not (b.low and k % 2 == 0) then
			local s = c[1] :: number
			local home = path.at(s) * CFrame.new(c[2] :: number, c[3] :: number, 0)
			local g = b.car(c[4] :: string, home)
			if g then
				table.insert(cars, { home = home, g = g, s = s, k = k })
			end
		end
	end

	-- ── The moon: a shell of rock round a heart of crystal ──
	local moon = last * CFrame.new(0, 26, -560)
	type Rock = { p: BasePart, over: BasePart?, way: Vector3, turn: CFrame, k: number }
	local rocks: { Rock } = {}
	local many = if b.low then 84 else 130
	for i = 1, many do
		-- (Evenly over a ball.)
		local y = 1 - 2 * (i - 0.5) / many
		local a = i * 2.39996
		local flat = math.sqrt(1 - y * y)
		local way = Vector3.new(math.cos(a) * flat, y, math.sin(a) * flat)
		local size = MOON * 3.35 / math.sqrt(many)
		local turn = CFrame.lookAt(Vector3.zero, way, if math.abs(y) > 0.95 then Vector3.xAxis else Vector3.yAxis) * CFrame.Angles(0, 0, hash(i, 41) * 6)
		local shade = hex("#d8d0e4"):Lerp(hex("#7c7298"), hash(i, 42))
		local p = part(if i % 5 == 0 then "Wedge" else "Block", v(size * (0.75 + 0.6 * hash(i, 43)), size * (0.75 + 0.55 * hash(i, 44)), 40 + 50 * hash(i, 45)), moon * CFrame.new(way * MOON), "#" .. shade:ToHex(), "slate")
		-- (Another across it, corner over face: a boulder, not a box.)
		local over = if b.low then nil else part("Block", p.Size * v(0.8, 0.8, 1.12), moon * CFrame.new(way * MOON), "#" .. shade:Lerp(hex("#5d5478"), 0.22):ToHex(), "slate")
		table.insert(rocks, { p = p, over = over, way = way, turn = turn, k = i })
	end
	-- (What's inside it, till it's out.)
	local core = b.glows(part("Ball", v(MOON * 1.7, MOON * 1.7, MOON * 1.7), moon, "#ffffff", "neon"))
	local crystals: { { g: Kit.Group, way: Vector3, turn: CFrame, k: number } } = {}
	for i = 1, if b.low then 16 else 26 do
		local way = dir(i, 46)
		local long = MOON * (0.34 + 0.5 * hash(i, 48))
		local wide = 18 + 22 * hash(i, 49)
		local pair = ({ { "#7a4dff", "#9a78ff" }, { "#b04dff", "#cc80ff" }, { "#ff5cb8", "#ff8ad0" }, { "#4d7dff", "#7fa4ff" } })[i % 4 + 1]
		local glows = i % 3 == 0
		-- (Eight-sided stones that come to a long point.)
		local g = b.group(moon, function()
			for e = 0, 1 do
				local turn = moon * CFrame.Angles(0, 0, e * math.pi / 4)
				local w = wide * (1 - 0.04 * e)
				local point = w * 1.9
				part("Block", v(w, w, long), turn * CFrame.new(0, 0, -long / 2), pair[e + 1], if glows then "neon" else "glass", if glows then 0 else 0.08)
				for k = 0, 3 do
					part("Corner", v(w / 2, point, w / 2), turn * CFrame.new(0, 0, -long) * CFrame.Angles(-math.pi / 2, 0, 0) * CFrame.Angles(0, k * math.pi / 2, 0) * CFrame.new(-w / 4, point / 2, w / 4), pair[(e + k) % 2 + 1], if glows then "neon" else "glass", if glows then 0 else 0.08)
				end
			end
		end)
		table.insert(crystals, { g = g, way = way, turn = CFrame.lookAt(Vector3.zero, way, if math.abs(way.Y) > 0.95 then Vector3.xAxis else Vector3.yAxis) * CFrame.Angles(0, 0, i), k = i })
	end
	local shine = b.puff("glow", moon, 1200, 1200, Color3.new(1, 1, 1), 0.4)

	-- ── The sky, going along with you: stars, and great banks of coloured cloud ──
	local stars: { { p: BasePart, off: Vector3 } } = {}
	for i = 1, if b.low then 70 else 130 do
		local size = 1.6 + 3.4 * hash(i, 53) ^ 3
		table.insert(stars, { off = dir(i, 51) * (820 + 120 * hash(i, 54)), p = part("Block", v(size, size, size), CFrame.identity, if i % 4 == 0 then "#bfe3ff" elseif i % 7 == 0 then "#ffd9f4" else "#ffffff", "neon") })
	end
	local banks: { { q: Kit.Picture, off: Vector3, hue: number } } = {}
	for i = 1, if b.low then 9 else 15 do
		local a = i * 2.4
		local q = b.puff(if i % 3 == 0 then "nebula" else "stormpuff", CFrame.identity, 640 + 330 * hash(i, 55), 420 + 260 * hash(i, 56), Color3.new(1, 1, 1), 0.5)
		table.insert(banks, { q = q, off = Vector3.new(math.cos(a) * 600, (hash(i, 57) - 0.5) * 620, math.sin(a) * 600), hue = hash(i, 58) })
	end

	-- ── Shooting stars, and lightning between the wreckage ──
	local meteors: { { parts: { BasePart }, k: number } } = {}
	for i = 1, if b.low then 5 else 9 do
		meteors[i] = { k = i, parts = {
			part("Block", v(7, 7, 7), CFrame.identity, "#fff4d8", "neon"),
			part("Block", v(4.4, 4.4, 46), CFrame.identity, "#ffb45a", "neon", 0.25),
			part("Block", v(2.4, 2.4, 110), CFrame.identity, "#ff6a5a", "neon", 0.55),
		} }
	end
	-- What the moon throws at you as it goes: splinters of the crystal, past on every side.
	local shards: { BasePart } = {}
	for i = 1, if b.low then 26 else 64 do
		local long = 9 + 20 * hash(i, 161)
		shards[i] = part("Wedge", v(1.6 + 2.4 * hash(i, 162), 1.4 + 2 * hash(i, 163), long), CFrame.new(0, -900, 0), ({ "#9a78ff", "#ff8ad0", "#7fa4ff", "#ffe2a0" })[i % 4 + 1], if i % 2 == 0 then "neon" else "glass")
	end
	local bolts: { { BasePart } } = {}
	for i = 1, if b.low then 3 else 5 do
		bolts[i] = {}
		for j = 1, 8 do
			bolts[i][j] = part("Block", v(1.1, 1.1, 1), CFrame.new(0, -900, 0), "#ffffff", "neon")
		end
	end
	local AWAY = CFrame.new(0, -950, 0)

	local function pose(m: Kit.Moment)
		local t, d, since = m.t, m.d, m.since
		-- Each piece flies in out of the dark, turning over, and drops into place just ahead.
		local lead = 120 + m.speed * 0.42
		for i, q in slabs do
			local gap = q.s - d
			if gap > lead + 340 then
				m.carry(q.g, AWAY)
			elseif gap > -80 then
				local k = seg(gap, lead * 0.42, lead + 330) -- 1 far off, 0 home
				local off = k ^ 1.7
				local from = dir(i, 11) * Vector3.new(230, 190, 60) * off
				m.carry(q.g, q.home * CFrame.new(from) * tumble(i, off * (3 + 3 * hash(i, 13))))
			end
		end
		-- The lumps round where it ends turn slowly (those on the way go by too fast to tell).
		for _, q in lumps do
			local gap = q.s - d
			if q.k > 100 and gap < 240 then
				m.carry(q.g, q.home * CFrame.new(0, math.sin(t * 0.7 + q.k) * 3, 0) * tumble(q.k, t * 0.07 * (if q.k % 2 == 0 then 1 else -1)))
			end
		end
		for _, q in cars do
			local gap = q.s - d
			if gap > -90 and gap < 460 then
				m.carry(q.g, q.home * CFrame.new(0, math.sin(t * 0.9 + q.k) * 2, 0) * tumble(q.k + 5, t * 0.55 + q.k))
			end
		end
		-- The moon strains, its light getting out between the rocks, and then it goes.
		local strain = smooth(m.u) * 0.1 + 0.05 * m.u ^ 6 * math.sin(t * 34)
		local a = math.max(0, since)
		local blown = 1 - math.exp(-a * 2.1)
		local spin = CFrame.Angles(0.2, t * 0.05, 0)
		for _, q in rocks do
			if not (since > -0.05 and since < 1.6 or m.due(q.k)) then
				continue
			end
			local wide = 0.75 + 1.5 * hash(q.k, 61)
			local r = MOON * (1 + strain * (0.5 + hash(q.k, 62)) + blown * wide * 1.35) + a * 5
			local way = spin * q.way
			-- (Those thrown your way go by on either side, clear of the prize.)
			local push = if way.Z > 0.2 then Vector3.new(way.X * 1.1 + (if way.X >= 0 then 0.34 else -0.34), way.Y * 1.1, 0) * blown * MOON else Vector3.zero
			local at = moon * CFrame.new(way * r + push) * spin * q.turn * tumble(q.k, blown * 3 * hash(q.k, 63) + a * 0.12 * hash(q.k, 64))
			m.move(q.p, at)
			if q.over then
				m.move(q.over, at * CFrame.Angles(0.35, 0.3, 0.785))
			end
		end
		for _, q in crystals do
			local beat = 1 + 0.05 * math.sin(t * 3 + q.k)
			local r = MOON * (0.1 + 0.12 * blown) * beat
			m.carry(q.g, moon * CFrame.Angles(0, t * 0.12, 0) * CFrame.new(q.way * r) * q.turn)
		end
		for i, p in shards do
			local late = 0.12 * hash(i, 164)
			local k = (since - late) / (0.7 + 0.5 * hash(i, 165))
			if k <= 0 or k >= 1 then
				m.move(p, AWAY)
			else
				local ang = i * 2.39996
				local wide = 60 + 210 * hash(i, 166)
				local from = moon.Position
				local to = m.cam * CFrame.new(math.cos(ang) * wide, math.sin(ang) * wide * 0.7, 60).Position
				local at = from:Lerp(to, 0.25 + 0.75 * k)
				m.move(p, CFrame.lookAt(at, to) * CFrame.Angles(0, 0, t * 7 + i))
			end
		end
		m.move(core, if since > 0.12 then AWAY else moon)
		shine.img.ImageColor3 = m.tint
		shine.img.ImageTransparency = 0.8 - 0.4 * m.u ^ 2 * (1 - blown) - 0.1 * blown
		-- The sky.
		local eye = m.cam.Position
		for _, q in stars do
			m.move(q.p, CFrame.new(eye + q.off))
		end
		for i, q in banks do
			m.move(q.q.part, CFrame.new(eye + q.off))
			q.q.img.ImageColor3 = Color3.fromHSV((q.hue + t * 0.03) % 1, 0.62, 0.95)
			q.q.img.ImageTransparency = 0.66 - 0.16 * m.u + 0.06 * math.sin(t * 0.6 + i)
		end
		-- Shooting stars cross ahead, more of them the further you get.
		for i, q in meteors do
			local every = 1.1 + 0.9 * hash(i, 65)
			local at = t / every + hash(i, 66)
			local k, turnNo = at % 1, math.floor(at)
			local on = i <= 2 + m.u * #meteors
			local seed = i * 7 + turnNo
			local side = if hash(seed, 67) > 0.5 then 1 else -1
			local from = m.cam * CFrame.new(side * (420 + 200 * hash(seed, 68)), 230 + 160 * hash(seed, 69), -430 - 240 * hash(seed, 70))
			local way = (m.cam.RightVector * -side * 1 - m.cam.UpVector * (0.35 + 0.3 * hash(seed, 71)) + m.cam.LookVector * -0.12).Unit
			local head = CFrame.lookAt(from.Position, from.Position + way) * CFrame.new(0, 0, -k * 1150)
			for j, p in q.parts do
				m.move(p, if on then head * CFrame.new(0, 0, ({ 0, 26, 78 })[j]) else AWAY)
			end
		end
		-- Lightning from the road's edge out to the wreckage.
		local beat = if m.calm then 0.4 else 0.11
		for i, list in bolts do
			local no = math.floor(t / beat + i * 0.43)
			local seed = no * 13 + i * 31
			local struck = t > 0 and hash(seed, 72) < 0.2 + 0.4 * m.u and since < 2.5
			if not struck then
				for _, p in list do
					m.move(p, AWAY)
				end
				continue
			end
			local side = if hash(seed, 73) > 0.5 then 1 else -1
			local base = path.at(math.min(d + 60 + 170 * hash(seed, 74), run + 40))
			local a0 = (base * CFrame.new(side * 23, 0, 0)).Position
			local a1 = (base * CFrame.new(side * (90 + 60 * hash(seed, 75)), 90 * (hash(seed, 76) - 0.3), -60 * hash(seed, 77))).Position
			local was = a0
			for j, p in list do
				local to = a0:Lerp(a1, j / #list) + (if j < #list then dir(seed + j, 78) * 9 else Vector3.zero)
				p.Size = Vector3.new(1.3 - j * 0.1, 1.3 - j * 0.1, (to - was).Magnitude + 0.6)
				m.move(p, CFrame.lookAt((was + to) / 2, to))
				was = to
			end
		end
	end
	return path, pose
end

return {
	time = 5.4,
	speed = { 70, 430 },
	fov = { 66, 104 },
	height = 8,
	shake = 1.7,
	look = {
		ambient = hex("#b9b2d6"),
		brightness = 0.9,
		exposure = 0.1,
		bloom = 0.7,
		threshold = 1.25,
		saturation = 0.15,
		contrast = 0.18,
		fog = hex(FOG),
		fogStart = 420,
		fogEnd = 1640,
	},
	new = new,
} :: Kit.Set
