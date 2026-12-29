--!strict
-- The Lucky Roll's everyday place: out of the garage and down a wet neon street at night, under the
-- gantries and round the traffic, up the hill, and off its crest over the harbour with the whole
-- city lit up across the water.

local Kit = require(script.Parent.Kit)
local hex, hash, seg, smooth = Kit.hex, Kit.hash, Kit.seg, Kit.smooth

local FOG = "#1a1c44"
local FRONT = 41 -- from the middle of the road to the shop fronts
local WALLS = { "#6a5570", "#4f5b86", "#7a5a58", "#566a78", "#5c4d7c", "#73664f" }
local PAPER = { "#ffd58f", "#ffc36b", "#ffe6b8", "#a9d8ff", "#ffb0d8" }
local SHOPS = { "DINER", "ARCADE", "TYRES", "RECORDS", "NOODLES", "CINEMA", "PIZZA", "TUNING", "BOWL", "MOTORS" }
local BLADES = { "HOTEL", "BAR", "24H", "JAZZ", "CAFE", "PARK", "SUSHI", "LUCKY", "KARTS", "CLUB" }
local GOODS = { "#e4574f", "#4fa3e4", "#f2b13c", "#59b87a", "#b06fd8", "#f4ead6" }
local COATS = { "#d8514a", "#e8b23a", "#3f7fd0", "#4aa574", "#8c5cc4", "#e6e2f2" }
local NEON = { "#ff4fa3", "#39d0ff", "#ffd23f", "#8f6bff", "#ff7a3c", "#46f0a4" }

local function v(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

local function new(b: Kit.Build, run: number): (Kit.Path, (Kit.Moment) -> (), (number) -> number)
	local crest = run - 14
	local path = Kit.path({
		{ long = 90 },
		{ long = 110, turn = 34 },
		{ long = crest - 200 - 70, turn = -26, climb = 5 },
		{ long = 70, climb = 13 },
		{ long = 110, climb = -5 },
	})
	local part = b.part

	-- ── The road ──
	for i = -3, math.floor(crest / 10) - 1 do
		local s = i * 10 + 5
		local at = path.road(math.max(0, s)) * CFrame.new(0, 0, if s < 0 then -s else 0)
		part("Block", v(52, 2, 11), at * CFrame.new(0, -1, 0), "#3d3e4e", "plastic").Reflectance = 0.06
		for side = -1, 1, 2 do
			part("Block", v(16, 2, 11), at * CFrame.new(side * 34, -0.4, 0), "#5a5d78", "concrete")
			part("Block", v(1, 1.9, 11), at * CFrame.new(side * 26, -0.4, 0), "#8d90ab", "concrete")
			part("Block", v(0.5, 0.06, 11), at * CFrame.new(side * 23.4, 0.02, 0), "#f2ead2", "plastic")
		end
		if i % 2 == 0 then
			for x = -0.9, 0.9, 1.8 do
				part("Block", v(0.7, 0.06, 9), at * CFrame.new(x, 0.03, 0), "#ffcf4a", "plastic")
			end
			for x = -12.5, 12.5, 25 do
				part("Block", v(0.4, 0.06, 6), at * CFrame.new(x, 0.03, 0), "#dfe2f4", "plastic")
			end
		end
	end

	-- ── The street's fronts ──
	-- (Each worked out standing in front of it: x along the street, y up, z out over the pavement.)
	local shop = 0
	local function building(s: number, side: number, w: number)
		shop += 1
		local k = shop
		local h = 58 + 95 * hash(k, 1)
		local d = 44
		local A = path.flat(s) * CFrame.new(side * FRONT, 0, 0) * CFrame.Angles(0, -side * math.pi / 2, 0)
		local wall = WALLS[k % #WALLS + 1]
		local dark = "#" .. hex(wall):Lerp(Color3.new(0, 0, 0), 0.45):ToHex()
		local pale = "#" .. hex(wall):Lerp(Color3.new(1, 1, 1), 0.22):ToHex()
		local neon = NEON[(k * 5) % #NEON + 1]
		part("Block", v(w, h + 30, d), A * CFrame.new(0, h / 2 - 15, -d / 2), wall, if k % 3 == 0 then "brick" else "concrete")
		part("Block", v(w + 1.6, 2.6, 2.4), A * CFrame.new(0, h - 0.6, -0.4), pale, "concrete")
		part("Block", v(w + 0.8, 1.4, 1.6), A * CFrame.new(0, h - 5, -0.1), dark, "concrete")
		part("Block", v(w + 0.6, 1.6, 1.8), A * CFrame.new(0, 20.6, 0), pale, "concrete")
		-- The shop: a lit window behind its frame, a door, an awning and its name.
		local lit = PAPER[k % #PAPER + 1]
		part("Block", v(w - 5, 11, 0.6), A * CFrame.new(0, 6.3, 0.1), "#" .. hex(lit):Lerp(hex("#54305a"), 0.32):ToHex(), "neon")
		part("Block", v(w - 3, 2, 1.4), A * CFrame.new(0, 1, 0.3), dark, "concrete")
		part("Block", v(w - 3, 1, 1.4), A * CFrame.new(0, 12, 0.3), dark, "metal")
		-- (Its lamps along the top, its counter along the bottom.)
		part("Block", v(w - 6, 1, 0.5), A * CFrame.new(0, 10.6, 0.25), "#ffffff", "neon")
		part("Block", v(w - 5, 2.6, 0.5), A * CFrame.new(0, 3.1, 0.25), "#" .. hex(neon):Lerp(hex("#2a2040"), 0.55):ToHex(), "plastic")
		local bays = math.floor((w - 5) / 8.5)
		for i = 0, bays do
			part("Block", v(0.7, 11, 1.2), A * CFrame.new(-(w - 5) / 2 + (w - 5) * i / bays, 6.3, 0.3), dark, "metal")
			if i < bays and hash(k, i + 20) > 0.35 then
				local x = -(w - 5) / 2 + (w - 5) * (i + 0.5) / bays
				if hash(k, i + 25) > 0.4 and not b.low then
					-- (A shelf of things for sale.)
					part("Block", v(6.6, 0.35, 0.7), A * CFrame.new(x, 6.2, 0.35), dark, "plastic")
					for j = -1, 1 do
						local tall = 1.2 + 1.7 * hash(k * 3 + i, j + 44)
						part(if (i + j) % 3 == 0 then "Cylinder" else "Block", if (i + j) % 3 == 0 then v(tall, 1.3, 1.3) else v(1.5, tall, 0.8), A * CFrame.new(x + j * 2, 6.4 + tall / 2, 0.4) * (if (i + j) % 3 == 0 then CFrame.Angles(0, 0, math.pi / 2) else CFrame.identity), GOODS[(i * 3 + j + k) % #GOODS + 1], "plastic")
					end
				else
					-- (Someone in there, dark against the light.)
					local tall = 4.4 + 0.8 * hash(k, i + 30)
					part("Block", v(2.1, tall - 1.5, 0.5), A * CFrame.new(x, 1.8 + (tall - 1.5) / 2, 0.35), "#3a2a4c", "plastic")
					part("Block", v(1.3, 1.3, 0.5), A * CFrame.new(x + 0.1, 1.8 + tall - 0.7, 0.35), "#3a2a4c", "plastic")
				end
			end
		end
		local stripes = math.floor((w - 4) / 5)
		for i = 0, stripes - 1 do
			part("Block", v((w - 4) / stripes, 0.5, 7), A * CFrame.new(-(w - 4) / 2 + (w - 4) * (i + 0.5) / stripes, 13.2, 3.4) * CFrame.Angles(math.rad(20), 0, 0), if i % 2 == 0 then neon else "#f3ecff", "plastic")
		end
		local board = part("Block", v(w * 0.62, 5.4, 0.9), A * CFrame.new(0, 17, 1.3), "#17142c", "plastic")
		b.words(board, SHOPS[k % #SHOPS + 1], neon, Enum.NormalId.Back)
		for _, y in { 14.1, 19.9 } do
			part("Block", v(w * 0.62, 0.35, 0.5), A * CFrame.new(0, y, 1.8), neon, "neon")
		end
		-- Its rooms: a sill to every floor, about half of them lit.
		local cols = math.max(3, math.floor(w / 9))
		local rows = math.floor((math.min(h, if b.low then 74 else 108) - 28) / 11)
		for r = 0, rows - 1 do
			local y = 28 + r * 11
			part("Block", v(w * 0.94, 0.7, 1.2), A * CFrame.new(0, y - 4, 0.1), pale, "concrete")
			for c = 0, cols - 1 do
				local on = hash(k * 7 + r, c + 3) > 0.45
				local x = (c + 0.5) / cols * w * 0.94 - w * 0.47
				part("Block", v(w * 0.94 / cols * 0.62, 6.4, 0.5), A * CFrame.new(x, y, 0.05), if on then PAPER[math.floor(hash(k + r, c) * #PAPER) + 1] else "#262b4d", if on then "neon" else "plastic")
				if on then
					part("Block", v(0.35, 6.4, 0.7), A * CFrame.new(x, y, 0.1), dark, "plastic")
				end
			end
		end
		-- A sign hung out over the pavement, read as you come.
		if k % 2 == 1 or w > 58 then
			local name = BLADES[k % #BLADES + 1]
			local n = #name
			local tall = n * 4.4 + 2
			local x = side * (w / 2 - 5)
			local y = 24 + tall / 2
			local blade = part("Block", v(1, tall, 6), A * CFrame.new(x, y, 5), "#17142c", "plastic")
			local words = table.concat(string.split(name, ""), "\n")
			b.words(blade, words, neon, if side > 0 then Enum.NormalId.Right else Enum.NormalId.Left)
			for _, z in { 1.8, 8.2 } do
				b.glows(part("Block", v(1.3, tall + 0.8, 0.45), A * CFrame.new(x, y, z), "#ffffff", "neon"))
			end
			for _, e in { -1, 1 } do
				b.glows(part("Block", v(1.3, 0.45, 6.8), A * CFrame.new(x, y + e * (tall / 2 + 0.2), 5), "#ffffff", "neon"))
			end
			part("Block", v(0.5, 0.5, 3), A * CFrame.new(x, y + tall / 2 - 2, 1), "#2b2f45", "metal")
		end
		-- On the roof.
		part("Block", v(9, 6, 8), A * CFrame.new(-w * 0.2, h + 3, -14), dark, "metal")
		if k % 3 == 1 then
			part("Cylinder", v(11, 9, 9), A * CFrame.new(w * 0.22, h + 9, -12) * CFrame.Angles(0, 0, math.pi / 2), "#7a5a46", "plastic")
			part("Block", v(7, 5, 7), A * CFrame.new(w * 0.22, h + 2, -12), dark, "metal")
		end
		-- Its light on the wet road.
		for _, z in { -w * 0.24, w * 0.24 } do
			b.pool("glow", path.road(math.max(0, s + z)) * CFrame.new(side * 17, 0.25, 0), 34, w * 0.62, hex(neon), 0.5)
		end
	end
	for side = -1, 1, 2 do
		local s = -34
		local n = 0
		while s < crest - 26 do
			n += 1
			local w = 44 + 20 * hash(n + side * 9, 6)
			building(s + w / 2, side, w)
			s += w + 3
		end
	end

	-- ── Lamps, and gantries to go under ──
	for s = 14, crest - 6, 46 do
		for side = -1, 1, 2 do
			local at = path.flat(s + side * 11)
			part("Block", v(0.8, 24, 0.8), at * CFrame.new(side * 27.5, 11, 0), "#2b2f45", "metal")
			part("Block", v(9, 0.6, 0.7), at * CFrame.new(side * 23.4, 23, 0), "#2b2f45", "metal")
			part("Block", v(5, 0.5, 1.6), at * CFrame.new(side * 20.5, 22.5, 0), "#fff0cf", "neon")
			b.pool("glow", path.road(s + side * 11) * CFrame.new(side * 16, 0.3, 0), 22, 26, hex("#ffdf9f"), 0.55)
		end
	end
	for i, s in { 62, 128, 196, 262 } do
		if s < crest - 20 then
			local at = path.road(s)
			for side = -1, 1, 2 do
				part("Block", v(2, 34, 2), at * CFrame.new(side * 29, 15, 0), "#30354f", "metal")
				b.glows(part("Block", v(0.5, 26, 0.5), at * CFrame.new(side * 27.8, 14, 0.9), "#ffffff", "neon"))
			end
			for _, y in { 27.5, 32 } do
				part("Block", v(60, 1, 1.4), at * CFrame.new(0, y, 0), "#30354f", "metal")
			end
			for x = -26, 26, 6.5 do
				part("Block", v(0.6, 6.2, 0.8), at * CFrame.new(x, 29.8, 0) * CFrame.Angles(0, 0, if (x // 6.5) % 2 == 0 then 0.7 else -0.7), "#30354f", "metal")
			end
			b.glows(part("Block", v(55, 0.6, 0.6), at * CFrame.new(0, 26.8, 0.8), "#ffffff", "neon"))
			local board = part("Block", v(22, 7, 0.8), at * CFrame.new(if i % 2 == 0 then -16.5 else 16.5, 29.8, 1.6), "#12386b", "plastic")
			b.words(board, ({ "HARBOUR", "DOWNTOWN", "HILL ST", "LOOKOUT" })[i], "#ffffff", Enum.NormalId.Back)
			b.pool("glow", at * CFrame.new(0, 0.35, 3), 50, 16, Color3.new(1, 1, 1), 0.8)
		end
	end

	-- ── The pavement: people out in the rain, trees with lights in them, and what stands about ──
	for i = 1, if b.low then 10 else 24 do
		local side = if i % 2 == 0 then 1 else -1
		local s = 8 + (i - 1) * (crest - 40) / (if b.low then 10 else 24) + 5 * hash(i, 101)
		local at = path.flat(s) * CFrame.new(side * (29.6 + 5 * hash(i, 102)), 0.6, 0) * CFrame.Angles(0, (if hash(i, 103) > 0.5 then math.pi else 0) + 0.5 * (hash(i, 104) - 0.5), 0)
		local coat = COATS[i % #COATS + 1]
		if i % 4 == 0 then
			-- (A tree in its box, wound with little lamps.)
			part("Block", v(5, 2.2, 5), at * CFrame.new(0, 1, 0), "#4a4d68", "concrete")
			part("Cylinder", v(9, 1, 1), at * CFrame.new(0, 6, 0) * CFrame.Angles(0, 0, math.pi / 2), "#5a4034", "plastic")
			for j, q in { { 0, 12.4, 0, 6 }, { 2, 10.4, 1, 4.8 }, { -2, 10.8, -0.9, 4.8 }, { 0.6, 10, -2.1, 4.4 }, { -0.6, 10.2, 2.1, 4.4 }, { 0.4, 15, 0.3, 3.8 } } do
				part("Block", v(q[4], q[4] * 0.8, q[4]), at * CFrame.new(q[1], q[2], q[3]) * CFrame.Angles(0.2 * j, j * 0.7, 0.15), ({ "#2f7a58", "#2a6b50", "#38885f" })[(j - 1) % 3 + 1], "plastic")
			end
			for j = 1, 12 do
				local a = j * 2.4
				local wide = 4.9 - 0.2 * j
				part("Block", v(0.45, 0.45, 0.45), at * CFrame.new(math.cos(a) * wide, 8 + j * 0.75, math.sin(a) * wide), if j % 2 == 0 then "#ffe2a0" else "#ffb8dc", "neon")
			end
		else
			part("Block", v(0.8, 2.2, 0.9), at * CFrame.new(-0.5, 1.1, 0.35), "#262b4d", "plastic")
			part("Block", v(0.8, 2.2, 0.9), at * CFrame.new(0.5, 1.1, -0.35), "#262b4d", "plastic")
			part("Block", v(2.1, 2.3, 1.2), at * CFrame.new(0, 3.3, 0), coat, "plastic")
			part("Block", v(1.25, 1.25, 1.25), at * CFrame.new(0, 5.1, 0), ({ "#e8b48c", "#8f5a3c", "#c98a62" })[i % 3 + 1], "plastic")
			part("Block", v(1.4, 0.5, 1.4), at * CFrame.new(0, 5.8, 0), "#2b2f45", "plastic")
			-- (Under an umbrella, eight-sided, coming to a point.)
			part("Block", v(0.18, 4, 0.18), at * CFrame.new(1.3, 5.6, 0), "#c9d3ef", "metal")
			local shade = COATS[(i * 5 + 2) % #COATS + 1]
			for e = 0, 1 do
				for q = 0, 3 do
					part("Corner", v(2.7, 1.9, 2.7), at * CFrame.new(0.9, 8, 0) * CFrame.Angles(0, e * math.pi / 4 + q * math.pi / 2, 0) * CFrame.new(-1.35, 0, 1.35), if e == 0 then shade else "#" .. hex(shade):Lerp(Color3.new(1, 1, 1), 0.16):ToHex(), "plastic")
				end
			end
			for e = -1, 1, 2 do
				part("Block", v(0.6, 1.9, 0.7), at * CFrame.new(e * 1.3, 3.7, 0.25) * CFrame.Angles(if e > 0 then -0.9 else 0.15, 0, 0), coat, "plastic")
			end
		end
	end
	for i = 1, if b.low then 4 else 10 do
		local side = if i % 2 == 0 then -1 else 1
		local at = path.flat(i * (crest - 30) / (if b.low then 4 else 10)) * CFrame.new(side * 28.2, 0.6, 0)
		if i % 3 == 0 then
			part("Block", v(2.6, 3.6, 2.2), at * CFrame.new(0, 1.8, 0), "#3f7fd0", "plastic")
			part("Block", v(2, 1.3, 0.3), at * CFrame.new(0, 2.5, 1.1), "#e6e2f2", "plastic")
		elseif i % 3 == 1 then
			part("Cylinder", v(2.8, 1.4, 1.4), at * CFrame.new(0, 1.4, 0) * CFrame.Angles(0, 0, math.pi / 2), "#d8514a", "plastic")
			part("Cylinder", v(2.2, 0.7, 0.7), at * CFrame.new(0, 1.8, 0), "#e8b23a", "plastic")
			part("Block", v(1, 0.7, 1), at * CFrame.new(0, 3, 0), "#a83a38", "plastic")
		else
			part("Cylinder", v(3, 2.2, 2.2), at * CFrame.new(0, 1.5, 0) * CFrame.Angles(0, 0, math.pi / 2), "#3b4160", "metal")
			part("Cylinder", v(0.5, 2.5, 2.5), at * CFrame.new(0, 3.1, 0) * CFrame.Angles(0, 0, math.pi / 2), "#59618a", "metal")
		end
		-- (A drain in the road, its lid barred.)
		local lid = path.road(i * 26) * CFrame.new(side * 6, 0.04, 0)
		part("Cylinder", v(0.08, 3.8, 3.8), lid * CFrame.Angles(0, 0, math.pi / 2), "#57596c", "metal")
		for j = -1, 1 do
			part("Block", v(2.4 - 0.7 * math.abs(j), 0.1, 0.35), lid * CFrame.new(0, 0.01, j * 0.9), "#2a2b38", "metal")
		end
	end
	-- (A crossing, and little lamps strung over the street from side to side.)
	for x = -21, 21, 6 do
		part("Block", v(3, 0.06, 9), path.road(94) * CFrame.new(x, 0.035, 0), "#dfe2f4", "plastic")
	end
	for i, s in { 34, 92, 226 } do
		if s < crest - 30 then
			local at = path.flat(s)
			local was: Vector3? = nil
			for j = 0, 12 do
				local x = -FRONT + 1 + (FRONT * 2 - 2) * j / 12
				local to = at * CFrame.new(x, 39 + 9 * (x / FRONT) ^ 2, 0)
				if was then
					local mid = (was + to.Position) / 2
					part("Block", v(0.16, 0.16, (to.Position - was).Magnitude), CFrame.lookAt(mid, to.Position), "#20233a", "plastic")
				end
				was = to.Position
				if j > 0 and j < 12 then
					part("Block", v(1, 1.3, 1), to * CFrame.new(0, -0.9, 0), ({ "#ffe2a0", "#ff9fce", "#9fdcff" })[(i + j) % 3 + 1], "neon")
				end
			end
		end
	end

	-- ── The railway over the street, and a train going across just as you get there ──
	local RAIL = math.min(162, crest - 60)
	local rail = path.flat(RAIL)
	part("Block", v(FRONT * 2 + 4, 4, 15), rail * CFrame.new(0, 42, 0), "#3a4060", "metal")
	for _, z in { -7.6, 7.6 } do
		part("Block", v(FRONT * 2 + 4, 6.4, 0.8), rail * CFrame.new(0, 42.6, z), "#59618a", "metal")
		for x = -36, 36, 8 do
			part("Block", v(0.7, 6.4, 0.5), rail * CFrame.new(x, 42.6, z + 0.5 * math.sign(z)), "#30354f", "metal")
		end
		b.glows(part("Block", v(FRONT * 2, 0.5, 0.4), rail * CFrame.new(0, 39.7, z + 0.4 * math.sign(z)), "#ffffff", "neon"))
	end
	for _, x in { -28.5, 28.5 } do
		for _, z in { -5.5, 5.5 } do
			part("Block", v(2.2, 41, 2.2), rail * CFrame.new(x, 20, z), "#3a4060", "metal")
		end
		part("Block", v(2, 2, 11), rail * CFrame.new(x, 30, 0) * CFrame.Angles(0.5, 0, 0), "#30354f", "metal")
	end
	local train = b.group(rail, function()
		for c = 0, 3 do
			local at = rail * CFrame.new(c * 43, 51, 0)
			part("Block", v(41, 11, 10), at, "#d9dcf0", "metal")
			part("Block", v(41.2, 2, 10.3), at * CFrame.new(0, -3.6, 0), "#d8514a", "plastic")
			part("Block", v(39, 1.6, 7), at * CFrame.new(0, 6, 0), "#59618a", "metal")
			for x = -16, 16, 6.4 do
				part("Block", v(4.8, 4.2, 10.4), at * CFrame.new(x, 1.3, 0), "#ffe7b0", "neon")
			end
		end
	end)

	-- ── Traffic: parked along the kerb, and going your way (you're going a lot faster) ──
	local PARKED = { { 40, 1, "scatto" }, { 84, -1, "lowrider" }, { 152, 1, "vette" }, { 178, -1, "salon" }, { 236, 1, "kitsune" }, { 284, -1, "civic" } }
	for i, c in PARKED do
		if c[1] < crest - 14 and not (b.low and i % 2 == 0) then
			b.car(c[3] :: string, path.road(c[1] :: number) * CFrame.new((c[2] :: number) * 20, 0, 0))
		end
	end
	local moving: { { from: number, lane: number, speed: number, car: Kit.Group, tail: Kit.Picture } } = {}
	for _, c in { { 74, -8.5, 42, "gullwing" }, { 118, 8.5, 48, "rattler" }, { 150, -8.5, 60, "hover" } } do
		local g = b.car(c[4] :: string, path.road(c[1] :: number))
		if g then
			table.insert(moving, { from = c[1] :: number, lane = c[2] :: number, speed = c[3] :: number, car = g, tail = b.pool("glow", path.road(c[1] :: number), 13, 26, hex("#ff3b3b"), 0.35) })
		end
	end

	-- ── Over the crest: the harbour, and the city across it ──
	local edge = path.flat(crest)
	local water = edge * CFrame.new(0, -58, -700)
	part("Block", v(150, 70, 12), edge * CFrame.new(0, -38.4, 4), "#4a4d68", "concrete")
	part("Block", v(1900, 2, 1500), water, "#26375f", "plastic").Reflectance = 0.1
	for k = 1, 34 do
		local a = (k - 17.5) / 17
		local far = 600 + 150 * hash(k, 41) + 60 * math.abs(a)
		local x = a * 760
		local w = 34 + 26 * hash(k, 42)
		-- (Tallest in the middle, but for a gap where the card is.)
		local h = 70 + (250 * math.exp(-(a * 1.9) ^ 2) + 40) * (0.45 + 0.75 * hash(k, 43)) * (if math.abs(a) < 0.2 then 0.5 else 1)
		local at = edge * CFrame.new(x, -57, -far) * CFrame.Angles(0, -a * 0.3, 0)
		local wall = ({ "#39406e", "#443c6c", "#314a70", "#4a4270" })[k % 4 + 1]
		part("Block", v(w, h, w), at * CFrame.new(0, h / 2, 0), wall, "plastic")
		if hash(k, 44) > 0.5 then
			part("Block", v(w * 0.62, h * 0.16, w * 0.62), at * CFrame.new(0, h * 1.08, 0), wall, "plastic")
			b.glows(part("Block", v(1.4, h * 0.16, 1.4), at * CFrame.new(0, h * 1.24, 0), "#ffffff", "neon"))
		else
			b.glows(part("Block", v(w + 0.8, 1.4, w + 0.8), at * CFrame.new(0, h - 2, 0), "#ffffff", "neon"))
		end
		local floors = math.floor(h / 13)
		for r = 1, floors - 1 do
			for c = 0, 2 do
				if hash(k * 3 + r, c + 45) > (if b.low then 0.66 else 0.42) then
					part("Block", v(w * 0.23, 5.5, 0.6), at * CFrame.new((c - 1) * w * 0.3, r * 13, w / 2 + 0.2), PAPER[math.floor(hash(k + r, c + 46) * #PAPER) + 1], "neon")
				end
			end
		end
		if k % 2 == 0 then
			b.pool("glow", at * CFrame.new(0, 2.6, w / 2 + 140), w * 1.1, 300, hex(PAPER[k % #PAPER + 1]), 0.35)
		end
	end
	-- The bridge off to the right, strung with lamps.
	for _, z in { -190, -390 } do
		for _, x in { -9, 9 } do
			part("Block", v(5, 190, 5), edge * CFrame.new(230 + x, 30, z), "#8a4652", "metal")
		end
		part("Block", v(22, 5, 5), edge * CFrame.new(230, 100, z), "#8a4652", "metal")
		-- (Its feet, standing on the water.)
		part("Block", v(38, 8, 20), edge * CFrame.new(230, -56, z), "#3a3d56", "concrete")
		part("Block", v(32, 5, 14), edge * CFrame.new(230, -50, z), "#4a4d68", "concrete")
	end
	part("Block", v(26, 3, 620), edge * CFrame.new(230, 0, -290), "#4a4d68", "concrete")
	for i = -14, 14 do
		local z = -290 + i * 20
		local k = math.abs(i) / 5
		local sag = if k <= 1 then 22 + 98 * k * k else 120 - 118 * math.min(1, (k - 1) / 1.8)
		for _, x in { -11, 11 } do
			part("Block", v(0.6, sag, 0.6), edge * CFrame.new(230 + x, sag / 2, z), "#8a4652", "metal")
			part("Ball", v(3, 3, 3), edge * CFrame.new(230 + x, sag + 1, z), "#ffe3a6", "neon")
		end
	end
	for i = 1, 14 do
		b.pool("glow", edge * CFrame.new((hash(i, 81) - 0.5) * 620, -56.6, -90 - 420 * hash(i, 82)), 60 + 60 * hash(i, 83), 16 + 14 * hash(i, 84), hex(({ "#ff7ac0", "#7fb4ff", "#ffd58f" })[i % 3 + 1]), 0.72)
	end
	-- The city's lights lying on the water, long towards you, and glints that come and go as it moves.
	for i = 1, if b.low then 10 else 20 do
		local x = (i - 0.5) / (if b.low then 10 else 20) * 1100 - 550 + 30 * hash(i, 86)
		local near = 150 + 120 * hash(i, 87)
		b.pool("glow", edge * CFrame.new(x, -56.5 + i * 0.01, -near - 170), 30 + 26 * hash(i, 88), 340, hex(({ "#ff7ac0", "#ffd58f", "#8fb8ff", "#c89aff" })[i % 4 + 1]), 0.5)
	end
	local glints: { { p: BasePart, at: CFrame, k: number } } = {}
	for i = 1, if b.low then 50 else 130 do
		local z = 130 + 430 * hash(i, 91) ^ 1.3
		local at = edge * CFrame.new((hash(i, 90) - 0.5) * (240 + z * 1.7), -57, -z)
		table.insert(glints, { at = at, k = i, p = part("Block", v(4 + 9 * hash(i, 92), 0.5, 0.25 + z * 0.002), at, ({ "#ffd9ec", "#bcd4ff", "#ffe9c4", "#7f9ae0", "#7f9ae0" })[i % 5 + 1], "neon", 0.35) })
	end
	-- Ferries crossing, lit from end to end.
	local ferries: { { at: CFrame, g: Kit.Group, way: number } } = {}
	for i, q in { { -150, -300, 1 }, { 96, -420, -1 }, { -330, -470, 1 } } do
		local at = edge * CFrame.new(q[1], -54, q[2])
		table.insert(ferries, { at = at, way = q[3], g = b.group(at, function()
			part("Block", v(62, 7, 17), at * CFrame.new(0, 1, 0), "#b9b6cc", "plastic")
			part("Block", v(62.4, 2, 17.4), at * CFrame.new(0, 0, 0), "#c43d4e", "plastic")
			part("Block", v(46, 6, 13), at * CFrame.new(0, 7.5, 0), "#b9b6cc", "plastic")
			part("Block", v(43, 2.6, 13.4), at * CFrame.new(0, 7.6, 0), "#dda650", "neon")
			part("Block", v(56, 2.2, 17.3), at * CFrame.new(0, 2.8, 0), "#dda650", "neon")
			part("Block", v(12, 5, 9), at * CFrame.new(q[3] * 12, 13, 0), "#b9b6cc", "plastic")
			part("Block", v(12.3, 1.6, 9.3), at * CFrame.new(q[3] * 12, 13.6, 0), "#86aed0", "neon")
			part("Block", v(5, 9, 5), at * CFrame.new(-q[3] * 8, 14, 0), "#c43d4e", "plastic")
			b.pool("glow", at * CFrame.new(0, -2.2, 26), 76, 60, hex("#ffd58f"), 0.3)
		end) })
	end
	-- The moon, low over it, in thin cloud.
	local moonAt = edge * CFrame.new(-470, 400, -860)
	b.puff("glow", moonAt, 420, 420, hex("#ffe9c4"), 0.55)
	part("Ball", v(100, 100, 100), moonAt * CFrame.new(0, 0, 8), "#fff2cf", "neon")
	local clouds: { { p: Kit.Picture, at: CFrame } } = {}
	for i = 1, if b.low then 6 else 10 do
		local at = edge * CFrame.new(-560 + 124 * i, 150 + 70 * hash(i, 51), -760 + 40 * hash(i, 52))
		table.insert(clouds, { at = at, p = b.puff("stormpuff", at, 330 + 120 * hash(i, 53), 110 + 40 * hash(i, 54), hex("#7d79c8"), 0.55) })
	end
	b.puff("glow", edge * CFrame.new(0, 10, -640), 1500, 420, hex("#ff7ac0"), 0.55)

	-- ── Rain, and steam off the drains ──
	local rain: { BasePart } = {}
	for i = 1, if b.low then 46 else 90 do
		rain[i] = part("Block", v(0.06, 0.06, 4), CFrame.new(0, -80, 0), "#cfe0ff", "neon", 0.8)
	end
	local steam: { { p: Kit.Picture, at: CFrame } } = {}
	for i, s in { 52, 104, 170, 226, 292 } do
		if s < crest - 20 then
			local at = path.road(s) * CFrame.new(if i % 2 == 0 then 13 else -13, 4, 0)
			table.insert(steam, { at = at, p = b.puff("stormpuff", at, 16, 18, hex("#b9b6e6"), 0.6) })
		end
	end

	local function pose(m: Kit.Moment)
		for _, c in moving do
			-- (Off over the hill and gone, or it would drive off the edge.)
			local s = c.from + c.speed * math.max(-1, m.t)
			m.carry(c.car, if s < crest - 16 and m.since < 0.2 then path.road(s) * CFrame.new(c.lane, 0, 0) else CFrame.new(0, -400, 0))
			-- (Its tail lamps, on the wet road behind it.)
			m.move(c.tail.part, if s < crest - 16 and s > 24 and m.since < 0.2 then path.road(s - 18) * CFrame.new(c.lane, 0.34, 0) else CFrame.new(0, -400, 0))
		end
		if m.t < 2 then
			m.carry(train, rail * CFrame.new(-150 + 118 * m.t, 0, 0))
		end
		-- Rain falls straight; the faster you go, the more it comes at you.
		local way = m.cam.LookVector
		local fall = Vector3.new(6, -95, 0) - way * m.speed
		local along = fall.Unit
		local turn = CFrame.lookAt(Vector3.zero, along, if math.abs(along.Y) > 0.98 then Vector3.xAxis else Vector3.yAxis)
		local eye = m.cam.Position
		for i, p in rain do
			if not (m.due(i)) then
				continue
			end
			local x = (hash(i, 61) * 90 + 6 * m.t - eye.X) % 90 - 45
			local y = (hash(i, 62) * 60 - 95 * m.t - eye.Y) % 60 - 24
			local z = (hash(i, 63) * 110 - eye.Z) % 110 - 55
			-- (None right against the lens, where a drop would be a bar across the screen.)
			local near = Vector3.new(x, y, z)
			if near.Magnitude < 13 then
				near = near.Unit * 13
			end
			m.move(p, CFrame.new(eye + near) * turn)
		end
		-- (Sunk and risen, not faded: they slip under the water and out again.)
		for _, q in glints do
			if not (m.due(q.k)) then
				continue
			end
			m.move(q.p, q.at * CFrame.new(3 * math.sin(m.t * 0.7 + q.k), 0.55 * math.sin(m.t * (1.1 + 0.9 * hash(q.k, 93)) + q.k * 2.4), 0))
		end
		for i, q in steam do
			local k = (m.t * 0.5 + hash(i, 64)) % 1
			m.move(q.p.part, q.at * CFrame.new(math.sin(m.t + i) * 1.2, 9 * k, 0))
			q.p.img.ImageTransparency = 1 - 0.45 * math.sin(k * math.pi)
		end
		for _, q in ferries do
			m.carry(q.g, q.at * CFrame.new(q.way * 7 * m.t, math.sin(m.t * 0.8) * 0.5, 0))
		end
		for i, q in clouds do
			if not (m.due(i)) then
				continue
			end
			m.move(q.p.part, q.at * CFrame.new(math.sin(m.t * 0.09 + i) * 30 + m.t * 2, 0, 0))
		end
	end
	-- Round the traffic: left of one, right of the next.
	local function sway(d: number): number
		local x = 0
		for _, q in { { 104, 7 }, { 178, -8 }, { 250, 6 } } do
			x += q[2] * math.exp(-((d - q[1]) / 34) ^ 2)
		end
		return x * (1 - smooth(seg(d, run - 60, run)))
	end
	return path, pose, sway
end

return {
	time = 2.3,
	speed = { 60, 290 },
	fov = { 66, 96 },
	height = 7,
	shake = 1,
	look = {
		ambient = hex("#b0aed0"),
		brightness = 0.5,
		exposure = 0.15,
		bloom = 0.8,
		threshold = 1.3,
		saturation = 0.14,
		contrast = 0.16,
		fog = hex(FOG),
		fogStart = 220,
		fogEnd = 1640,
	},
	new = new,
} :: Kit.Set
