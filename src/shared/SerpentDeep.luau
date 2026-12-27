--!strict
-- The last three rooms of the Temple of the Stone Serpent, for shared/SerpentRooms (which hands over
-- its builders and lists these with its own):
--
--   watchers  a hall of stone heads that turn, and blocks on rails to hide behind
--   halls     four rows of corridors that slide with whoever's inside, a stone model on every table
--   heart     a floor of 25 turning stones between a serpent's mouth and the seal
--
-- What moves is a list of its own, round its own middle, as in shared/SerpentRooms.

type Piece = { [string]: any }
type Out = { Piece }

return function(Rooms: any, K: any): { [string]: () -> Out }
	local Serpent, Temple = K.Serpent, K.Temple
	local box, post, rod, hash, pick = K.box, K.post, K.rod, K.hash, K.pick
	local floor, wall, ceiling, torch, pots, rubble, endWall, brazier, hanging = K.floor, K.wall, K.ceiling, K.torch, K.pots, K.rubble, K.endWall, K.brazier, K.hanging
	local STONE, JADE, GOLD, MOSS = Temple.STONE, Temple.JADE, Temple.GOLD, Temple.MOSS
	local GROUT, BRONZE, BRONZE_D = "#57523f", "#8a6a34", "#6b5128"

	-- ---- 5. The Watchers ---------------------------------------------------------------------------

	local W = Serpent.WATCH
	Rooms.WATCH_H = 32
	-- Someone the watchers caught long ago: an explorer, all stone. (Round the middle of their feet, facing v+.)
	local function caught(out: Out, u: number, v: number, ry: number, seed: number)
		local c, s = math.cos(ry), math.sin(ry)
		local function put(shape: string, x: number, y: number, z: number, w: number, h: number, d: number, colour: string, extra: any?)
			local e = extra or {}
			e.lod = "near"
			e.ry = ry
			box(out, "CaughtExplorer", shape, u + x * c + z * s, y, v - x * s + z * c, w, h, d, colour, "Slate", e)
		end
		local A, B = "#8d8a7c", "#7c796c"
		put("Block", 0, 0.25, 0, 4, 0.5, 4, STONE[4])
		for _, q in { -1, 1 } do
			put("Block", q * 0.55, 1.5, 0, 0.95, 2.1, 1, B)
			put("Block", q * 0.55, 0.75, 0.24, 1, 0.5, 1.4, A)
		end
		put("Block", 0, 3.5, 0, 2.1, 2, 1.1, A)
		put("Block", 0, 2.6, 0, 2.2, 0.35, 1.2, B)
		put("Block", 0, 3.6, -0.85, 1.6, 1.7, 0.8, B) -- a pack
		put("Cylinder", 0, 4.7, -0.85, 1.9, 0.7, 0.7, A)
		put("Ball", 0, 5.2, 0, 1.45, 1.45, 1.45, A)
		post(out, "CaughtExplorer", u, 5.6, v, 0.2, 2.5, B, "Slate", { lod = "near" })
		post(out, "CaughtExplorer", u, 5.75, v, 0.65, 1.4, B, "Slate", { lod = "near" })
		-- (Arms up: too late.)
		for _, q in { -1, 1 } do
			put("Block", q * 1.45, 4.3 + 0.3 * hash(seed, q + 3), 0.7, 0.75, 0.75, 1.9, B, { rx = -0.7 })
		end
		put("Egg", 0.9, 0.7, 1, 1.6, 0.5, 1.2, pick(MOSS, seed, 1))
	end
	local function watchers(): Out
		local out: Out = {}
		local U, L, H = W.half, W.len, Rooms.WATCH_H
		floor(out, -U, U, 0, L, 0, 15, 8)
		ceiling(out, -U, U, 0, L, H, 25, 16)
		endWall(out, -U, U, 0, H, 1, 35)
		endWall(out, -U, U, L, H, -1, 45)
		for _, s in { -1, 1 } do
			wall(out, { s * U, 0 }, { s * U, L }, H, { 0, 30 }, 160 + s * 9)
			for _, v in { 14, 50, 92, 132 } do
				torch(out, s * U, 14, v, -s, 0, 1.4)
			end
			pots(out, s * 28, 6, s + 9)
			rubble(out, s * 29, 88, 3 + s)
		end
		caught(out, -26, 46, 2.6, 1)
		caught(out, 25, 40, -2.4, 2)
		caught(out, -9, 84, 0.4, 3)
		caught(out, 27, 104, 2.9, 4)
		caught(out, 9, 128, -0.5, 5)
		-- The safe stretches at either end: a jade line across the floor.
		for _, v in { 15, L - 7 } do
			for k = -7, 7 do
				box(out, "SafeLine", "Block", k * 4.4, 0.1, v, 3.6, 0.16, 0.9, JADE[k % 3 + 1], "Marble", { lod = "near" })
			end
		end
		return out
	end
	-- A watcher's plinth and coils (round the middle of its foot), and its head (round its neck's top, the
	-- eyes over it, looking toward +v). Its eyes are named WatcherEye.
	Rooms.WATCHER_Y = 10.4
	function Rooms.watcherBody(): Out
		local out: Out = {}
		box(out, "WatcherPlinth", "Block", 0, 1, 0, 8, 2, 8, STONE[4], "Limestone", { lod = "near", solid = true })
		box(out, "WatcherPlinth", "Block", 0, 2.4, 0, 6.8, 0.8, 6.8, STONE[1], "Limestone", { lod = "near", solid = true })
		box(out, "WatcherBand", "Block", 0, 1.1, 0, 8.15, 0.6, 8.15, GOLD, "Slate", { lod = "near" })
		for k = 0, 2 do
			local r = 2.5 - k * 0.55
			for j = 0, 9 do
				local a = j / 10 * math.pi * 2 + k * 0.35
				box(out, "WatcherCoil", "Egg", math.sin(a) * r, 3.7 + k * 1.6, math.cos(a) * r, 2.5, 1.9, 2.5, JADE[(j + k) % 3 + 1], "Marble", { lod = "near" })
			end
		end
		post(out, "WatcherNeck", 0, 6, 0, 4.4, 2.7, JADE[2], "Marble", { lod = "near", solid = true })
		for k = 0, 2 do
			post(out, "WatcherRing", 0, 6.9 + k * 1.2, 0, 0.35, 3, GOLD, "Slate", { lod = "near" })
		end
		return out
	end
	function Rooms.watcherHead(): Out
		local out: Out = {}
		local head: Out = {}
		Temple.head(head, 0, -0.6, -2.2, 0, 0.3, 0.12, "near")
		for _, p in head do
			if p.n == "SerpentMoss" then
				continue
			end
			if p.n == "SerpentEye" then
				p.n, p.c, p.m, p.t = "WatcherEye", "#ffb63d", "Neon", 0
			end
			table.insert(out, p)
		end
		return out
	end
	-- A rail for a block to run on, from its first place to its last (round the block's first middle).
	function Rooms.rail(notches: number): Out
		local out: Out = {}
		local len = notches * W.notch + W.deep + 1.6
		local mid = notches * W.notch / 2
		for _, s in { -1, 1 } do
			box(out, "RailGroove", "Block", s * 3.6, 0.09, mid, 1.3, 0.14, len, "#2b281e", "Slate", { lod = "near" })
			box(out, "RailBar", "Block", s * 3.6, 0.2, mid, 0.35, 0.2, len, BRONZE, "Metal", { lod = "near" })
			for _, e in { -1, 1 } do
				box(out, "RailStop", "Block", s * 3.6, 0.6, mid + e * (len / 2 + 0.5), 2, 1.2, 1, GOLD, "Metal", { lod = "near" })
			end
		end
		for k = 0, notches do
			for _, s in { -1, 1 } do
				box(out, "RailNotch", "Block", s * 5.9, 0.1, k * W.notch, 1.6, 0.16, 0.5, if k == notches then GOLD else JADE[1], "Marble", { lod = "near" })
			end
		end
		return out
	end
	-- A block to hide behind, round the middle of its foot; the side to push is -v.
	function Rooms.cover(): Out
		local out: Out = {}
		local w, d, h = W.wide, W.deep, 8.6
		for _, s in { -1, 1 } do
			for _, e in { -1, 1 } do
				box(out, "CoverWheel", "Cylinder", s * 3.6, 0.75, e * 1.5, 0.9, 1.3, 1.3, BRONZE_D, "Metal", { lod = "near" })
			end
		end
		box(out, "CoverSled", "Block", 0, 1.3, 0, w - 1, 0.8, d - 0.4, "#6d5232", "Wood", { lod = "near", solid = true })
		box(out, "CoverStone", "Block", 0, 1.7 + (h - 1.7) / 2, 0, w - 0.5, h - 1.7, d - 1, STONE[4], "Cobblestone", { lod = "near", solid = true })
		box(out, "CoverCap", "Block", 0, h, 0, w, 0.9, d, STONE[1], "Limestone", { lod = "near", solid = true })
		for _, e in { -1, 1 } do
			local f = e * (d / 2 - 0.45)
			box(out, "CoverBand", "Block", 0, h - 1, f, w - 0.7, 0.7, 0.4, GOLD, "Slate", { lod = "near" })
			box(out, "CoverBand", "Block", 0, 2.2, f, w - 0.7, 0.7, 0.4, GOLD, "Slate", { lod = "near" })
			for _, s in { -1, 1 } do
				box(out, "CoverEdge", "Block", s * (w / 2 - 0.7), 5, f, 0.9, 5, 0.4, STONE[3], "Limestone", { lod = "near" })
			end
			-- A closed eye: what's behind it isn't seen.
			for k = -4, 4 do
				box(out, "CoverEye", "Block", k * 0.68, 6 - (1 - (k / 4.6) ^ 2) * 0.9, f, 0.74, 0.5, 0.36, JADE[1], "Marble", { lod = "near", rz = k * 0.13 })
			end
			for k = -2, 2 do
				box(out, "CoverLash", "Block", k * 1.05, 4.55 + math.abs(k) * 0.25, f, 0.3, 0.9, 0.36, JADE[2], "Marble", { lod = "near", rz = k * 0.22 })
			end
		end
		for _, s in { -1, 1 } do
			rod(out, "PushArm", { s * 3.4, 3.4, -d / 2 + 0.4 }, { s * 3.4, 3.4, -d / 2 - 1 }, 0.4, BRONZE, "Metal", { lod = "near" })
		end
		rod(out, "PushBar", { -4, 3.4, -d / 2 - 1 }, { 4, 3.4, -d / 2 - 1 }, 0.5, BRONZE, "Metal", { lod = "near" })
		return out
	end

	-- ---- 6. The Shifting Halls -----------------------------------------------------------------------

	-- (cell: a hall's cell; gap: between rows; v0: the first row's near edge.)
	local HA = { cell = 22, gap = 1, high = 12, v0 = 26, room = 30, len = 26 + 4 * 23 + 20, half = 101, door = 9, doorH = 9.4 }
	Rooms.HALL = HA
	-- Each row's own colour: its trim, and the lever that slides it.
	Rooms.HALL_COLOURS = { "#45c98a", "#ffc13d", "#5aa9ff", "#ff7f5a" }
	function Rooms.hallRowV(r: number): number
		return HA.v0 + (r - 0.5) * (HA.cell + HA.gap)
	end
	-- The middle of cell i of a row at place o (o may be between two places as it slides).
	function Rooms.hallU(i: number, o: number): number
		return (i - (Serpent.HALL_SLOTS - 1) + o - (Serpent.HALL_WIDE + 1) / 2) * HA.cell
	end
	-- Which row and cell (u, v) is in, with the rows at `at`.
	function Rooms.hallAt(u: number, v: number, at: { number }): (number?, number?)
		local r = math.floor((v - HA.v0) / (HA.cell + HA.gap)) + 1
		if r < 1 or r > Serpent.HALL_ROWS then
			return nil, nil
		end
		local i = math.floor(u / HA.cell + 0.5) + (Serpent.HALL_WIDE + 1) / 2 - at[r] + Serpent.HALL_SLOTS - 1
		if i < 1 or i > Serpent.HALL_WIDE + Serpent.HALL_SLOTS - 1 then
			return nil, nil
		end
		return r, i
	end
	local function lamp(out: Out, u: number, v: number, top: number, y: number)
		rod(out, "LampChain", { u, top, v }, { u, y + 1.4, v }, 0.25, BRONZE_D, "Metal", { lod = "near" })
		for k = 0, 2 do
			local a = k / 3 * math.pi * 2
			rod(out, "LampChain", { u, y + 2.6, v }, { u + math.sin(a) * 1.9, y + 0.5, v + math.cos(a) * 1.9 }, 0.18, BRONZE_D, "Metal", { lod = "near" })
		end
		post(out, "LampBowl", u, y - 0.6, v, 1.1, 4.4, BRONZE, "Metal", { lod = "near" })
		post(out, "LampRim", u, y + 0.4, v, 0.35, 4.8, GOLD, "Metal", { lod = "near" })
		post(out, "LampEmbers", u, y + 0.6, v, 0.4, 3.6, "#ff9b3d", "Neon", { lod = "near", fire = true, light = { range = 46, brightness = 1.5, colour = "#ffc27a" } })
	end
	local function halls(): Out
		local out: Out = {}
		local U, L, H = HA.half, HA.len, HA.room
		local v1 = HA.v0 + 4 * (HA.cell + HA.gap)
		local E = 24 -- the lobbies' half width
		floor(out, -E, E, 0, HA.v0 - 1, 0, 16, 8)
		floor(out, -E, E, v1 + 1, L, 0, 17, 8)
		-- (The rows slide over a dark pit bed; the lobbies' ends are walls right up to the roof.)
		box(out, "SlideBed", "Block", 0, -3, (HA.v0 + v1) / 2, U * 2 - 0.4, 2, v1 - HA.v0 + 2, "#2f2b20", "Slate", { lod = "near", solid = true })
		for r = 1, Serpent.HALL_ROWS do
			for _, e in { -1, 1 } do
				box(out, "SlideRail", "Block", 0, -1.8, Rooms.hallRowV(r) + e * 6, U * 2, 0.5, 1, BRONZE_D, "Metal", { lod = "near" })
			end
		end
		box(out, "HallRoof", "Block", 0, H + 2, L / 2, U * 2 + 6, 4, L + 6, "#6f6a53", "Slate", { lod = "near", solid = true })
		for k = 0, 9 do
			box(out, "CeilingBeam", "Block", 0, H - 0.9, k * L / 9, U * 2, 2, 2.6, STONE[4], "Limestone", { lod = "near" })
		end
		endWall(out, -E, E, 0, H, 1, 36)
		endWall(out, -E, E, L, H, -1, 46)
		local D = HA.door / 2 + 1
		for _, s in { -1, 1 } do
			wall(out, { s * E, 0 }, { s * E, HA.v0 - 1 }, H, { 0, 10 }, 200 + s)
			wall(out, { s * E, v1 + 1 }, { s * E, L }, H, { 0, L - 8 }, 210 + s)
			torch(out, s * E, 13, 11, -s, 0, 1.5)
			torch(out, s * E, 13, L - 9, -s, 0, 1.5)
			wall(out, { s * U, HA.v0 - 1 }, { s * U, v1 + 1 }, H, { 0, 70 }, 220 + s, { foot = 0 })
			-- Either end of the rows: walls with one way through, seen from the lobbies and from inside.
			for q, v in { HA.v0 - 0.5, v1 + 0.5 } do
				local into = if q == 1 then 1 else -1
				wall(out, { s * D, v }, { s * (E - 1), v }, H, { 0, v - into * 10 }, 230 + q + s, { thick = 0.9 })
				box(out, "HallEnd", "Block", s * (U + D) / 2, H / 2 - 1.5, v, U - D, H + 3, 0.84, "#8b8468", "Cobblestone", { lod = "near", solid = true })
			end
			-- Outside the middle five, the rows are walled from each other.
			for r = 1, Serpent.HALL_ROWS - 1 do
				local v = HA.v0 + r * (HA.cell + HA.gap)
				local inner = Serpent.HALL_WIDE / 2 * HA.cell
				box(out, "HallFin", "Block", s * (inner + U) / 2, HA.high / 2 - 1, v, U - inner, HA.high + 1.8, 0.8, "#8b8468", "Cobblestone", { lod = "near", solid = true })
			end
			pots(out, s * 19, 5, s + 3)
			brazier(out, s * 12, L - 6)
		end
		for q, v in { HA.v0 - 0.5, v1 + 0.5 } do
			local into = if q == 1 then -1 else 1
			wall(out, { -D - 0.1, v }, { D + 0.1, v }, H, { 0, v + into * 10 }, 250 + q, { thick = 0.9, foot = HA.doorH })
			box(out, "HallLintelStone", "Block", 0, HA.doorH + 1.2, v + into * 0.9, D * 2 + 4, 2.4, 1.6, STONE[1], "Limestone", { lod = "near" })
			box(out, "HallLintelBand", "Block", 0, HA.doorH + 1.2, v + into * 1.8, D * 2 + 2, 0.9, 0.3, GOLD, "Slate", { lod = "near" })
			for _, s in { -1, 1 } do
				box(out, "HallJamb", "Block", s * (D + 0.4), HA.doorH / 2, v + into * 0.8, 1.6, HA.doorH, 1.4, STONE[3], "Limestone", { lod = "near", solid = true })
			end
			Temple.mask(out, 0, HA.doorH + 3, v - into * 1.2, if into > 0 then 0 else math.pi, 0.22, 0.3, "near")
		end
		for r = 1, Serpent.HALL_ROWS do
			for k = -1, 1 do
				lamp(out, (k * 2 + (if r % 2 == 0 then 0.5 else -0.5)) * HA.cell, Rooms.hallRowV(r), H, 18)
			end
		end
		return out
	end
	-- One row's strip, round the middle of its cell 1's floor: its cells side by side along +u.
	function Rooms.hallStrip(r: number, cells: { any }): Out
		local out: Out = {}
		local C, H, T = HA.cell, HA.high, 1.1
		local tint = Rooms.HALL_COLOURS[r]
		local D = HA.door / 2
		for i, q in cells do
			local u = (i - 1) * C
			local seed = r * 40 + i * 3
			box(out, "StripBed", "Block", u, -1, 0, C, 1.4, C, GROUT, "Slate", { lod = "near", solid = true })
			for a = 0, 1 do
				for b = 0, 1 do
					box(out, "StripFloor", "Block", u + (a - 0.5) * C / 2, -0.24, (b - 0.5) * C / 2, C / 2 - 0.3, 0.5, C / 2 - 0.3, pick(STONE, seed + a, b), "Limestone", { lod = "near", solid = true })
				end
			end
			-- The two long walls: whole, or with a doorway.
			for _, s in { -1, 1 } do
				local v = s * (C / 2 - T / 2)
				local open = if s > 0 then q.n else q.s
				local f = v - s * (T / 2 + 0.15)
				if open then
					for _, e in { -1, 1 } do
						local w = C / 2 - D
						box(out, "StripWall", "Block", u + e * (D + w / 2), H / 2 - 0.3, v, w, H + 0.6, T, STONE[4], "Cobblestone", { lod = "near", solid = true })
						box(out, "StripStone", "Block", u + e * (D + w / 2), 3.4, f, w - 0.6, 4.4, 0.4, pick(STONE, seed + e, 4), "Limestone", { lod = "near" })
						box(out, "StripStone", "Block", u + e * (D + w / 2), 7.9, f, w - 0.6, 4, 0.4, pick(STONE, seed + e, 9), "Limestone", { lod = "near" })
						box(out, "StripJamb", "Block", u + e * (D + 0.4), HA.doorH / 2, f - s * 0.1, 0.9, HA.doorH, 0.7, tint, "Slate", { lod = "near" })
					end
					box(out, "StripWall", "Block", u, (HA.doorH + H) / 2, v, D * 2, H - HA.doorH, T, STONE[4], "Cobblestone", { lod = "near", solid = true })
					box(out, "StripJamb", "Block", u, HA.doorH + 0.4, f - s * 0.1, D * 2 + 1.7, 0.9, 0.7, tint, "Slate", { lod = "near" })
				else
					box(out, "StripWall", "Block", u, H / 2 - 0.3, v, C, H + 0.6, T, STONE[4], "Cobblestone", { lod = "near", solid = true })
					for a = 0, 3 do
						local cut = C * (0.35 + 0.3 * hash(seed + a, s + 2))
						local w = if a % 2 == 0 then cut else C - cut
						box(out, "StripStone", "Block", u + (if a % 2 == 0 then -C / 2 + w / 2 else C / 2 - w / 2), if a < 2 then 3.4 else 7.9, f, w - 0.4, if a < 2 then 4.4 else 4, 0.3 + 0.35 * hash(seed, a), pick(STONE, seed + a, s + 5), "Limestone", { lod = "near" })
					end
				end
				box(out, "StripTrim", "Block", u, H - 1.2, f, C, 0.8, 0.5, tint, "Slate", { lod = "near" })
				box(out, "StripCap", "Block", u, H + 0.3, v, C, 0.7, T + 0.9, STONE[1], "Limestone", { lod = "near" })
				box(out, "StripPlinth", "Block", u + (if open then -(D + C / 2) / 2 else 0), 0.6, f, if open then C / 2 - D - 0.4 else C, 1.2, 0.8, STONE[3], "Limestone", { lod = "near" })
				if open then
					box(out, "StripPlinth", "Block", u + (D + C / 2) / 2, 0.6, f, C / 2 - D - 0.4, 1.2, 0.8, STONE[3], "Limestone", { lod = "near" })
				end
			end
			-- Its east side: open, or a wall between it and the next (its west, for the first of the strip).
			for _, s in { -1, 1 } do
				local open = if s > 0 then q.e else q.w
				local at = u + s * (C / 2 - T / 2)
				if not open then
					box(out, "StripWall", "Block", at, H / 2 - 0.3, 0, T, H + 0.6, C - T * 2, STONE[4], "Cobblestone", { lod = "near", solid = true })
					for a = 0, 1 do
						box(out, "StripStone", "Block", at - s * (T / 2 + 0.15), if a == 0 then 3.4 else 7.9, (hash(seed, a) - 0.5) * 2, 0.4, if a == 0 then 4.4 else 4, C - T * 2 - 2.6, pick(STONE, seed + a, 7), "Limestone", { lod = "near" })
					end
					box(out, "StripTrim", "Block", at - s * (T / 2 + 0.15), H - 1.2, 0, 0.5, 0.8, C - T * 2, tint, "Slate", { lod = "near" })
					box(out, "StripCap", "Block", at, H + 0.3, 0, T + 0.9, 0.7, C, STONE[1], "Limestone", { lod = "near" })
				end
			end
			if hash(seed, 6) < 0.5 then
				box(out, "StripMoss", "Egg", u + C * 0.4, 0.05, (hash(seed, 8) - 0.5) * C * 0.7, 3, 0.5, 2.4, pick(MOSS, seed, 3), "Grass", { lod = "near" })
			end
		end
		return out
	end
	-- The stone table in the middle of a hall (round the middle of its foot), and its lever (round its hinge).
	Rooms.TABLE_TOP = 3.3
	Rooms.LEVER = { u = -4.9, y = 3.2, v = 0 }
	function Rooms.hallTable(lever: number?): Out
		local out: Out = {}
		box(out, "TableFoot", "Block", 0, 0.4, 0, 5.4, 0.8, 2.6, STONE[4], "Limestone", { lod = "near", solid = true })
		box(out, "TableStem", "Block", 0, 1.7, 0, 4.2, 2, 1.7, STONE[2], "Cobblestone", { lod = "near", solid = true })
		box(out, "TableTop", "Block", 0, 2.95, 0, 7.8, 0.6, 4.4, "#4c4735", "Slate", { lod = "near", solid = true })
		for _, s in { -1, 1 } do
			box(out, "TableRim", "Block", 0, 3.1, s * 2.25, 8.2, 0.7, 0.4, STONE[1], "Limestone", { lod = "near" })
			box(out, "TableRim", "Block", s * 3.95, 3.1, 0, 0.4, 0.7, 4.2, STONE[1], "Limestone", { lod = "near" })
		end
		if lever then
			local c = Rooms.HALL_COLOURS[lever]
			local L = Rooms.LEVER
			box(out, "LeverBox", "Block", L.u, 1.5, 0, 1.6, 3, 2.2, STONE[3], "Limestone", { lod = "near", solid = true })
			box(out, "LeverSlot", "Block", L.u, 3.05, 0, 0.7, 0.2, 1.8, "#2b281e", "Slate", { lod = "near" })
			box(out, "LeverBand", "Block", L.u, 2, 0, 1.75, 0.7, 2.35, c, "Slate", { lod = "near" })
		end
		return out
	end
	function Rooms.hallLever(lever: number): Out
		local out: Out = {}
		post(out, "LeverRod", 0, -0.2, 0, 2.6, 0.36, BRONZE, "Metal", { lod = "near" })
		box(out, "LeverKnob", "Ball", 0, 2.7, 0, 1.15, 1.15, 1.15, Rooms.HALL_COLOURS[lever], "Neon", { lod = "near" })
		return out
	end
	-- The model of the halls on a table: one row's strip, round its cell 1 (MINI studs to a cell).
	Rooms.MINI = 0.76
	function Rooms.miniStrip(r: number, cells: { any }): Out
		local out: Out = {}
		local M = Rooms.MINI
		local tint = Rooms.HALL_COLOURS[r]
		local t, h = 0.09, 0.3
		for i, q in cells do
			local u = (i - 1) * M
			box(out, "MiniFloor", "Block", u, 0.05, 0, M, 0.1, M, STONE[2], "Limestone", { lod = "near" })
			for _, s in { -1, 1 } do
				local open = if s > 0 then q.n else q.s
				if open then
					for _, e in { -1, 1 } do
						box(out, "MiniWall", "Block", u + e * M * 0.36, h / 2 + 0.1, s * (M / 2 - t / 2), M * 0.28, h, t, tint, "SmoothPlastic", { lod = "near" })
					end
				else
					box(out, "MiniWall", "Block", u, h / 2 + 0.1, s * (M / 2 - t / 2), M, h, t, tint, "SmoothPlastic", { lod = "near" })
				end
				if not (if s > 0 then q.e else q.w) then
					box(out, "MiniWall", "Block", u + s * (M / 2 - t / 2), h / 2 + 0.1, 0, t, h, M, tint, "SmoothPlastic", { lod = "near" })
				end
			end
		end
		return out
	end

	-- ---- 7. The Serpent's Heart ----------------------------------------------------------------------

	local N = Serpent.HEART
	local HE = { half = 46, len = 128, high = 36, pitch = 14, plate = 10.6, v0 = 28, step = 3.7 }
	Rooms.HEART = HE
	function Rooms.heartAt(col: number, row: number): (number, number)
		return (col - (N + 1) / 2) * HE.pitch, HE.v0 + (row - 0.5) * HE.pitch
	end
	local SEAL_V = HE.v0 + N * HE.pitch + 12 -- the seal's middle, before the way out
	Rooms.HEART_SEAL = SEAL_V
	Rooms.HEART_GEMS = 9
	function Rooms.heartGem(k: number): (number, number, number)
		return (k - (Rooms.HEART_GEMS + 1) / 2) * 3.6, 24, HE.len - 1.6
	end
	local function heart(): Out
		local out: Out = {}
		local U, L, H = HE.half, HE.len, HE.high
		floor(out, -U, U, 0, HE.v0 - 3, 0, 18, 9)
		floor(out, -U, U, HE.v0 + N * HE.pitch + 3, L, 0, 19, 9)
		local half = N * HE.pitch / 2 + 3
		for _, s in { -1, 1 } do
			floor(out, if s < 0 then -U else half, if s < 0 then -half else U, HE.v0 - 3, HE.v0 + N * HE.pitch + 3, 0, 20 + s, 8)
			wall(out, { s * U, 0 }, { s * U, L }, H, { 0, 30 }, 240 + s * 9)
			for _, v in { 14, 48, 82, 114 } do
				torch(out, s * U, 14, v, -s, 0, 1.6)
			end
			for _, v in { 12, 112 } do
				K.column(out, s * 38, v, H, 0, 4.8)
			end
			brazier(out, s * 14, SEAL_V + 8)
			pots(out, s * 41, 22, s + 6)
		end
		-- The turning stones' bed: dark, with pale walks between them.
		local mid = HE.v0 + N * HE.pitch / 2
		box(out, "HeartBed", "Block", 0, -2.2, mid, half * 2, 4, half * 2, "#3b372a", "Slate", { lod = "near", solid = true })
		for k = 0, N do
			local at = (k - N / 2) * HE.pitch
			for j = 0, N do
				-- (Walks: strips broken where the channels cross them.)
				local w = HE.pitch - HE.plate - 0.3
				box(out, "HeartCross", "Block", at, -0.15, mid + (j - N / 2) * HE.pitch, w, 0.36, w, JADE[(k + j) % 3 + 1], "Marble", { lod = "near", solid = true })
				if j < N then
					local r = mid + (j + 0.5 - N / 2) * HE.pitch
					box(out, "HeartWalk", "Block", at, -0.2, r, w, 0.4, HE.plate + 0.1, STONE[(k + j) % 3 + 1], "Limestone", { lod = "near", solid = true })
					box(out, "HeartWalk", "Block", r - mid, -0.2, mid + at, HE.plate + 0.1, 0.4, w, STONE[(k + j + 1) % 3 + 1], "Limestone", { lod = "near", solid = true })
				end
			end
		end
		ceiling(out, -U, U, 0, L, H, 27, 16)
		endWall(out, -U, U, 0, H, 1, 37)
		endWall(out, -U, U, L, H, -1, 47)
		-- The seal: a round of coils let into the floor, a basin at its heart.
		for k, r in { 7, 5.2, 3.4 } do
			for j = 0, 19 do
				local a = j / 20 * math.pi * 2
				box(out, "SealCoil", "Block", math.sin(a) * r, 0.12, SEAL_V + math.cos(a) * r, r * 0.33, 0.2, 1.3, if (j + k) % 5 == 0 then GOLD else JADE[(j + k) % 3 + 1], "Marble", { lod = "near", ry = a })
			end
		end
		post(out, "SealBasin", 0, 0, SEAL_V, 0.24, 5, "#2b281e", "Slate", { lod = "near" })
		-- The slab the time studs sit on, over the door.
		box(out, "TimeSlab", "Block", 0, 24, L - 1.2, Rooms.HEART_GEMS * 3.6 + 3, 4.2, 1.6, STONE[3], "Limestone", { lod = "near" })
		box(out, "TimeField", "Block", 0, 24, L - 2.1, Rooms.HEART_GEMS * 3.6 + 1.6, 2.9, 0.4, "#4c4735", "Slate", { lod = "near" })
		for _, s in { -1, 1 } do
			hanging(out, s * 9, H - 1, SEAL_V - 6, 9, 60 + s, true)
		end
		return out
	end
	-- A turning stone, round the middle of its top: its channel's arms, each with its water over it
	-- (named HeartWater). An arm runs to +v for side 1, +u for 2, -v for 3, -u for 4.
	local ARM = { { 0, 1 }, { 1, 0 }, { 0, -1 }, { -1, 0 } }
	function Rooms.heartStone(kind: string, seed: number): Out
		local out: Out = {}
		local P = HE.plate
		box(out, "HeartStone", "Block", 0, -0.45, 0, P, 1, P, STONE[seed % 3 + 1], "Limestone", { lod = "near", solid = true })
		local sides = Serpent.sides({ kind = kind, turn = 0 })
		local GW = 2.3
		box(out, "HeartGroove", "Block", 0, 0.08, 0, GW, 0.1, GW, "#2b281e", "Slate", { lod = "near" })
		box(out, "HeartWater", "Block", 0, 0.14, 0, GW - 0.5, 0.08, GW - 0.5, Rooms.WATER, "Neon", { lod = "near" })
		for d = 1, 4 do
			local a = ARM[d]
			if sides[d] then
				local len = P / 2 - GW / 2
				local at = GW / 2 + len / 2
				box(out, "HeartGroove", "Block", a[1] * at, 0.08, a[2] * at, if a[1] == 0 then GW else len, 0.1, if a[1] == 0 then len else GW, "#2b281e", "Slate", { lod = "near" })
				box(out, "HeartWater", "Block", a[1] * (at - 0.12), 0.14, a[2] * (at - 0.12), if a[1] == 0 then GW - 0.5 else len + 0.25, 0.08, if a[1] == 0 then len + 0.25 else GW - 0.5, Rooms.WATER, "Neon", { lod = "near" })
			else
				box(out, "HeartEdge", "Block", a[1] * (GW / 2 + 0.2), 0.12, a[2] * (GW / 2 + 0.2), if a[1] == 0 then GW + 0.8 else 0.4, 0.2, if a[1] == 0 then 0.4 else GW + 0.8, GOLD, "Slate", { lod = "near" })
			end
		end
		for _, e in { -1, 1 } do
			for _, f in { -1, 1 } do
				box(out, "HeartStud", "Block", e * (P / 2 - 1.5), 0.1, f * (P / 2 - 1.5), 1.5, 0.16, 1.5, JADE[(seed + e + f) % 3 + 1], "Marble", { lod = "near", ry = math.pi / 4 })
			end
		end
		return out
	end
	-- The channel over a walk between two stones, along v (round its middle).
	function Rooms.heartLink(): Out
		local out: Out = {}
		local len = HE.pitch - HE.plate + 0.1
		box(out, "LinkGroove", "Block", 0, 0.07, 0, 2.3, 0.1, len, "#2b281e", "Slate", { lod = "near" })
		box(out, "HeartWater", "Block", 0, 0.13, 0, 1.8, 0.08, len + 0.3, Rooms.WATER, "Neon", { lod = "near" })
		return out
	end
	-- What the water comes from, before the first row at column `from`: a serpent's head on the floor (in
	-- the room's own frame), and the runnel from the last row at `to` round to the seal (its water: SealWater).
	function Rooms.heartMouth(from: number): Out
		local out: Out = {}
		local u = Rooms.heartAt(from, 1)
		local v = HE.v0 - 3
		Temple.head(out, u, 0.4, v - 6.4, 0, 0.36, 0.62, "near")
		box(out, "MouthStep", "Block", u, 0.5, v - 6, 8, 1, 7, STONE[4], "Limestone", { lod = "near", solid = true })
		box(out, "MouthGroove", "Block", u, 0.09, v + 0.8, 2.3, 0.12, 6.4, "#2b281e", "Slate", { lod = "near" })
		box(out, "MouthWater", "Block", u, 0.16, v + 0.8, 1.8, 0.1, 6.4, Rooms.WATER, "Neon", { lod = "near" })
		return out
	end
	function Rooms.sealRun(to: number): Out
		local out: Out = {}
		local u = Rooms.heartAt(to, N)
		local v = HE.v0 + N * HE.pitch
		local turn = v + 3.6
		local function run(u0: number, v0: number, u1: number, v1: number)
			local w, d = math.abs(u1 - u0), math.abs(v1 - v0)
			box(out, "SealGroove", "Block", (u0 + u1) / 2, 0.24, (v0 + v1) / 2, w + 2.3, 0.12, d + 2.3, "#2b281e", "Slate", { lod = "near" })
			box(out, "SealWater", "Block", (u0 + u1) / 2, 0.32, (v0 + v1) / 2, w + 1.7, 0.1, d + 1.7, Rooms.WATER, "Neon", { lod = "near" })
		end
		run(u, v - 0.6, u, turn)
		if math.abs(u) > 0.1 then
			run(u, turn, 0, turn)
		end
		run(0, turn, 0, SEAL_V)
		post(out, "SealWater", 0, 0.26, SEAL_V, 0.14, 4.4, Rooms.WATER, "Neon", { lod = "near" })
		return out
	end

	return { watchers = watchers, halls = halls, heart = heart }
end
