--!strict
-- The Valmere Clockwork's own place: the inside of a clock as big as a city. The road runs along the
-- teeth of its wheels, between pendulums and under hammers, to the back of its great lit dial. The hands
-- come round to twelve as it arrives, it strikes, and the whole face comes apart.

local Kit = require(script.Parent.Kit)
local hex, hash, seg, smooth = Kit.hex, Kit.hash, Kit.seg, Kit.smooth

local BRASS = { "#d99a3a", "#c47f2c", "#e8b45a" }
local COPPER = { "#b8613a", "#a4512f" }
local IRON = { "#6a5f6e", "#564d5e", "#7c7080" }

local function v(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

local function new(b: Kit.Build, run: number): (Kit.Path, (Kit.Moment) -> (), nil)
	local part, low = b.part, b.low
	local AWAY = CFrame.new(0, -900, 0)
	local stop = run - 30
	local path = Kit.path({
		{ long = 110 },
		{ long = 170, turn = -44, climb = -6 },
		{ long = 190, turn = 62, climb = 8 },
		{ long = 200, turn = -40, climb = -4 },
		{ long = math.max(60, stop - 770), turn = 24, climb = 3 },
		{ long = 100, climb = 0 },
		{ long = 200, climb = 0 },
	})

	-- ---- The road: riveted plates on a rack of teeth ----
	local STEP = 16
	for i = -2, math.floor(stop / STEP) do
		local s = i * STEP + STEP / 2
		local at = path.at(math.max(0, s)) * CFrame.new(0, 0, if s < 0 then -s else 0)
		part("Block", v(42, 2, STEP + 0.8), at * CFrame.new(0, -1, 0), IRON[i % 3 + 1], "metal")
		part("Block", v(13, 0.14, STEP - 1), at * CFrame.new(0, 0.03, 0), "#9a7a62", "metal")
		for side = -1, 1, 2 do
			part("Block", v(2.4, 2.6, STEP + 0.8), at * CFrame.new(side * 21, 0.3, 0), BRASS[2], "metal")
			b.glows(part("Block", v(0.5, 0.3, STEP + 0.8), at * CFrame.new(side * 18.6, 0.1, 0), "#ffffff", "neon"))
			for z = -4, 4, 8 do
				part("Block", v(3.4, 3.4, 4.6), at * CFrame.new(side * 23.4, -0.6, z), BRASS[3], "metal")
				if not low then
					part("Ball", v(1, 1, 1), at * CFrame.new(side * 9, 0.1, z), BRASS[1], "metal")
				end
			end
		end
		if i % 2 == 0 then
			part("Block", v(1, 0.1, 9), at * CFrame.new(0, 0.12, 0), "#ffd27a", "neon")
		end
		part("Block", v(30, 5, 3), at * CFrame.new(0, -4.4, 0), IRON[2], "metal")
	end

	-- ---- The wheels: stood up either side, laid flat below and above, every pair turning together ----
	type Cog = { g: Kit.Group, home: CFrame, s: number, rate: number, k: number }
	local cogs: { Cog } = {}
	local function cog(k: number, s: number, home: CFrame, r: number, teeth: number, thick: number, rate: number)
		local color = if k % 3 == 0 then COPPER[1] else BRASS[k % 3 + 1]
		table.insert(cogs, { s = s, home = home, rate = rate, k = k, g = b.group(home, function()
			Kit.cog(b, home, r, teeth, thick, color, if k % 2 == 0 then IRON[1] else COPPER[2])
		end) })
	end
	local pairsOf = math.floor((run - 120) / 86)
	for k = 1, pairsOf do
		local s = 50 + (k - 1) * 86
		local side = if k % 2 == 0 then -1 else 1
		local r = 34 + 24 * hash(k, 3)
		local home = path.flat(s) * CFrame.new(side * (34 + r * 0.72), 4 + 20 * hash(k, 4), 0) * CFrame.Angles(0, side * (0.62 + 0.3 * hash(k, 5)), 0)
		cog(k * 2, s, home, r, if low then 14 else 20, 7, side * 20 / r)
		-- (Its partner, meshed with it, going the other way.)
		local r2 = r * 0.5
		cog(k * 2 + 1, s, home * CFrame.new(-side * (r + r2) * 0.34, (r + r2) * 0.86, 2), r2, if low then 8 else 10, 6, -side * 20 / r2)
		if k % 3 == 1 then
			-- One lies right over the road, as wide as a street.
			cog(200 + k, s + 40, path.flat(s + 40) * CFrame.new(-side * 20, 74, 0) * CFrame.Angles(math.pi / 2, 0, 0), 66, if low then 18 else 28, 9, 0.35)
		end
	end

	-- ---- Columns, girders and pipes that hold it all up ----
	for k = 1, math.floor(run / 58) do
		local s = 20 + k * 58
		local at = path.flat(s)
		for side = -1, 1, 2 do
			local x = side * (100 + 50 * hash(k, 8 + side))
			part("Cylinder", v(360, 13, 13), at * CFrame.new(x, 0, 0) * CFrame.Angles(0, 0, math.pi / 2), IRON[k % 3 + 1], "metal")
			for y = -90, 130, 44 do
				part("Cylinder", v(7, 18, 18), at * CFrame.new(x, y, 0) * CFrame.Angles(0, 0, math.pi / 2), BRASS[2], "metal")
			end
		end
		if k % 2 == 0 then
			part("Block", v(260, 8, 8), at * CFrame.new(0, 118, 0), IRON[2], "metal")
			part("Cylinder", v(230, 4, 4), at * CFrame.new(0, 108, 6), COPPER[1], "metal")
			-- (Lamps hung from it.)
			for x = -1, 1, 2 do
				part("Block", v(0.6, 44, 0.6), at * CFrame.new(x * 40, 92, 0), IRON[1], "metal")
				part("Block", v(7, 2, 7), at * CFrame.new(x * 40, 70, 0), BRASS[1], "metal")
				part("Ball", v(6, 6, 6), at * CFrame.new(x * 40, 66, 0), "#ffdc96", "neon")
			end
		end
	end

	-- ---- Pendulums across the road, hammers over it, springs beside it ----
	type Swing = { g: Kit.Group, pin: CFrame, s: number, k: number }
	local swings: { Swing } = {}
	for k = 1, math.floor((run - 200) / 190) do
		local s = 150 + (k - 1) * 190
		local pin = path.flat(s) * CFrame.new(0, 104, 0)
		table.insert(swings, { s = s, k = k, pin = pin, g = b.group(pin, function()
			part("Block", v(2.6, 84, 2.6), pin * CFrame.new(0, -42, 0), BRASS[3], "metal")
			part("Block", v(7, 5, 5), pin, IRON[1], "metal")
			part("Cylinder", v(5, 27, 27), pin * CFrame.new(0, -88, 0) * CFrame.Angles(0, math.pi / 2, 0), BRASS[1], "metal")
			part("Cylinder", v(6, 20, 20), pin * CFrame.new(0, -88, 0) * CFrame.Angles(0, math.pi / 2, 0), COPPER[1], "metal")
			b.glows(part("Cylinder", v(7, 9, 9), pin * CFrame.new(0, -88, 0) * CFrame.Angles(0, math.pi / 2, 0), "#ffffff", "neon"))
		end) })
	end
	type Press = { g: Kit.Group, home: CFrame, s: number, k: number }
	local presses: { Press } = {}
	for k = 1, math.floor((run - 120) / 74) do
		local s = 90 + (k - 1) * 74
		for side = -1, 1, 2 do
			local home = path.flat(s) * CFrame.new(side * 33, 16, 0)
			part("Block", v(12, 20, 12), home * CFrame.new(0, -24, 0), IRON[2], "metal")
			part("Block", v(13, 1.6, 13), home * CFrame.new(0, -14, 0), BRASS[2], "metal")
			table.insert(presses, { s = s, home = home, k = k * 2 + side, g = b.group(home, function()
				part("Cylinder", v(26, 5, 5), home * CFrame.Angles(0, 0, math.pi / 2), "#c9c4cc", "metal")
				part("Block", v(10, 5, 10), home * CFrame.new(0, 14, 0), COPPER[k % 2 + 1], "metal")
				part("Block", v(11, 1.2, 11), home * CFrame.new(0, 11.4, 0), BRASS[3], "metal")
			end) })
		end
	end

	-- ---- The dial: twelve segments of lit glass in a brass frame, its numerals, its hands ----
	local last = path.flat(run)
	local dial = last * CFrame.new(0, 40, -330)
	local R = 190
	type Piece = { g: Kit.Group, home: CFrame, way: Vector3, k: number }
	local pieces: { Piece } = {}
	local NUMERALS = { "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI", "XII" }
	local function piece(k: number, home: CFrame, make: () -> ())
		table.insert(pieces, { k = k, home = home, way = dial:VectorToObjectSpace(home.Position - dial.Position), g = b.group(home, make) })
	end
	for i = 1, 12 do
		-- (As you see it from the road: one o'clock to the right.)
		local a = math.pi / 2 - i * math.pi / 6
		for ring = 1, 3 do
			local r0 = ({ 0.1, 0.42, 0.7 })[ring] * R
			local r1 = ({ 0.41, 0.69, 0.9 })[ring] * R
			local mid = (r0 + r1) / 2
			local home = dial * CFrame.new(math.cos(a) * mid, math.sin(a) * mid, 0) * CFrame.Angles(0, 0, a - math.pi / 2)
			piece(i * 3 + ring, home, function()
				local w0, w1 = 2 * r0 * math.tan(math.pi / 12), 2 * r1 * math.tan(math.pi / 12)
				part("Block", v(w0 + 1, r1 - r0 - 1.6, 3), home, if (i + ring) % 2 == 0 then "#e9b766" else "#dca24e", "neon")
				for side = -1, 1, 2 do
					part("Wedge", v(3, r1 - r0 - 1.6, (w1 - w0) / 2), home * CFrame.new(side * (w0 / 2 + (w1 - w0) / 4), 0, 0) * CFrame.Angles(0, side * math.pi / 2, 0) * CFrame.Angles(math.pi, 0, 0), if (i + ring) % 2 == 0 then "#e9b766" else "#dca24e", "neon")
				end
				if ring == 3 then
					local plate = part("Block", v(40, 34, 1), home * CFrame.new(0, 0, 3), "#4a2f1c", "metal")
					b.words(plate, NUMERALS[i], "#ffd27a", Enum.NormalId.Back, 6)
				end
			end)
		end
		for e = 0, 1 do
			local a2 = a + (e - 0.5) * math.pi / 12
			local home = dial * CFrame.new(math.cos(a2) * R * 0.97, math.sin(a2) * R * 0.97, 0) * CFrame.Angles(0, 0, a2 - math.pi / 2)
			piece(60 + i * 2 + e, home, function()
				part("Block", v(2 * R * 0.99 * math.tan(math.pi / 24) + 1, 24, 12), home, BRASS[e + 1], "metal")
				part("Block", v(12, 15, 15), home * CFrame.new(0, 16, 0), BRASS[3], "metal")
				b.glows(part("Block", v(2 * R * 0.92 * math.tan(math.pi / 24), 2, 13), home * CFrame.new(0, -11, 0), "#ffffff", "neon"))
			end)
		end
	end
	local function hand(long: number, wide: number): Kit.Group
		return b.group(dial, function()
			part("Block", v(wide, long * 0.8, 3), dial * CFrame.new(0, long * 0.36, 0), "#2c1b12", "metal")
			for side = -1, 1, 2 do
				part("Wedge", v(3, long * 0.3, wide * 0.9), dial * CFrame.new(side * wide * 0.45, long * 0.88, 0) * CFrame.Angles(0, -side * math.pi / 2, 0), "#2c1b12", "metal")
			end
			part("Block", v(wide * 0.5, long * 0.66, 4), dial * CFrame.new(0, long * 0.36, 0), BRASS[1], "metal")
			part("Cylinder", v(6, wide * 3, wide * 3), dial * CFrame.Angles(0, math.pi / 2, 0), BRASS[2], "metal")
		end)
	end
	local hour, minute = hand(R * 0.5, 13), hand(R * 0.78, 9)
	local shine = b.puff("glow", dial * CFrame.new(0, 0, 30), 900, 900, hex("#ffc670"), 0.55)
	-- (The night over the city outside, once it's gone.)
	local moon = last * CFrame.new(190, 250, -1050)
	part("Ball", v(150, 150, 150), moon, "#fff3d6", "neon")
	b.puff("glow", moon * CFrame.new(0, 0, 90), 620, 620, hex("#ffdca0"), 0.35)
	for k = 1, if low then 14 else 30 do
		local w = 40 + 40 * hash(k, 41)
		local h = 120 + 260 * hash(k, 42)
		local at = last * CFrame.new((k - 15.5) * 46 + 20 * hash(k, 43), -230 + h / 2, -640 - 220 * hash(k, 44))
		part("Block", v(w, h + 500, w), at * CFrame.new(0, -250, 0), ({ "#3b2c44", "#463350", "#33283f" })[k % 3 + 1], "plastic")
		Kit.peak(b, at * CFrame.new(0, h / 2, 0), w * 1.1, w * 0.9, { "#5a3540", "#4c2c38" }, "slate")
		for j = 1, if low then 3 else 7 do
			part("Block", v(w * 0.16, w * 0.2, 1), at * CFrame.new((hash(k, 45 + j) - 0.5) * w * 0.7, (hash(k, 55 + j) - 0.5) * h * 0.8, w / 2 + 0.4), "#ffcf80", "neon")
		end
	end

	-- ---- Sparks and steam ----
	local sparks: { BasePart } = {}
	for i = 1, if low then 40 else 100 do
		sparks[i] = part("Block", v(0.35, 0.35, 1.6), AWAY, if i % 3 == 0 then "#fff0c0" else "#ffae4a", "neon")
	end
	for i = 1, if low then 12 else 30 do
		b.puff("stormpuff", path.flat(run * hash(i, 61)) * CFrame.new((if i % 2 == 0 then 1 else -1) * (60 + 60 * hash(i, 62)), -46 + 40 * hash(i, 63), 0), 90, 60, hex("#c99a72"), 0.6)
	end
	-- What flies out of it as it strikes: small wheels, straight at you and past.
	local flying: { Kit.Group } = {}
	for i = 1, if low then 7 else 16 do
		flying[i] = b.group(CFrame.identity, function()
			Kit.cog(b, CFrame.identity, 5 + 9 * hash(i, 71), 10, 2.4, BRASS[i % 3 + 1], COPPER[i % 2 + 1])
		end)
	end

	local function pose(m: Kit.Moment)
		local t, d, since = m.t, m.d, m.since
		-- (It ticks: every wheel jumps on and rests, faster and faster.)
		local beats = t * (2 + 3.2 * m.u)
		local turn = math.floor(beats) + smooth(seg(beats % 1, 0, 0.45))
		for _, q in cogs do
			local gap = q.s - d
			if gap > -110 and gap < 520 then
				m.carry(q.g, q.home * CFrame.Angles(0, 0, q.rate * turn * 0.55))
			end
		end
		for _, q in swings do
			local gap = q.s - d
			if gap > -60 and gap < 620 then
				-- (Each is over at the side as you go through.)
				m.carry(q.g, q.pin * CFrame.Angles(0, 0, 0.72 * math.cos(gap / math.max(60, m.speed) * 2.6) * (if q.k % 2 == 0 then 1 else -1)))
			end
		end
		for i, q in presses do
			local gap = q.s - d
			if gap > -40 and gap < 420 and m.due(i) then
				m.carry(q.g, q.home * CFrame.new(0, 9 * math.abs(math.sin(t * 5 + q.k)) - 6, 0))
			end
		end
		-- The hands race round to twelve, and it strikes.
		local left = (1 - smooth(m.u)) * 2 * math.pi * 2.2
		local a = math.max(0, since)
		local blown = 1 - math.exp(-a * 1.9)
		local jump = if since < 0 then CFrame.identity else CFrame.new(0, 0, -240 * blown) * CFrame.Angles(a * 1.1, a * 0.7, 0)
		m.carry(minute, dial * jump * CFrame.new(0, 0, 9) * CFrame.Angles(0, 0, left * 4))
		m.carry(hour, dial * jump * CFrame.new(0, 0, 6) * CFrame.Angles(0, 0, left / 3 * 1))
		for i, q in pieces do
			if since < -0.1 then
				if t < 0.1 or m.u > 0.9 then
					m.carry(q.g, q.home * CFrame.new(0, 0, math.sin(t * 46 + q.k) * 0.8 * seg(m.u, 0.85, 1)))
				end
			elseif since < 1.5 or m.due(i) then
				local far = blown * (90 + 150 * hash(q.k, 81)) + a * 5
				local way = q.way.Unit
				m.carry(q.g, q.home * CFrame.new(0, far * 0.9, (hash(q.k, 82) - 0.6) * far * 1.5) * CFrame.Angles(a * (hash(q.k, 83) - 0.5) * 2 + blown, blown * 2 * (hash(q.k, 84) - 0.5), blown * 1.4 * (hash(q.k, 85) - 0.5)))
			end
		end
		shine.img.ImageTransparency = 0.78 - 0.3 * m.u + 0.52 * blown
		for i, g in flying do
			local k = (since - 0.05 * hash(i, 91)) / (1 + 0.8 * hash(i, 92))
			if k <= 0 or k >= 1 then
				m.carry(g, AWAY)
			else
				local ang = i * 2.39996
				local wide = 60 + 90 * hash(i, 93)
				local to = (m.cam * CFrame.new(math.cos(ang) * wide, math.sin(ang) * wide * 0.7, 50)).Position
				m.carry(g, CFrame.new(dial.Position:Lerp(to, k)) * CFrame.Angles(t * 3 + i, t * 2, t * 5))
			end
		end
		for i, p in sparks do
			if m.due(i) then
				m.move(p, CFrame.new(Kit.air(i, m.cam.Position, t, Vector3.new(0, -26, 0), Vector3.new(110, 80, 220), 9)) * m.cam.Rotation)
			end
		end
	end
	return path, pose, nil
end

return {
	time = 5.2,
	speed = { 70, 410 },
	fov = { 66, 103 },
	height = 8,
	shake = 1.5,
	look = {
		ambient = hex("#cdb09a"),
		brightness = 1,
		exposure = 0.12,
		bloom = 0.7,
		threshold = 1.2,
		saturation = 0.12,
		contrast = 0.16,
		fog = hex("#3a2030"),
		fogStart = 240,
		fogEnd = 1400,
	},
	new = new,
} :: Kit.Set
