-- shared/Facades: the 3D windows built on city tower faces up close.
return function(test)
	local Facades = require("../src/shared/Facades")
	local CityTextures = require("../src/shared/CityTextures") :: any
	local Metro = require("../src/shared/Metro")

	test("facades: every face holds whole windows about a storey a side", function()
		for _, len in { 12, 13, 20, 55.5, 143, 300, 640 } do
			local n, size = Facades.fit(len)
			assert(n >= 1 and math.abs(n * size - len) < 1e-6, `fit {len}`)
			if len >= 14 then
				assert(size > 9.3 and size < 21.1, `cell {size} for {len}`)
			end
		end
	end)

	test("facades: a chunk stays within its rectangle and the face's reach out", function()
		local faces = {}
		for k, style in Facades.STYLES do
			table.insert(faces, Facades.face(167, 126, "#90a4ae", 11 + k, style))
			table.insert(faces, Facades.face(26, 40, "#bcaaa4", 5 + k, style))
			table.insert(faces, Facades.face(80, 14, "#cfd8dc", 9 + k, style))
		end
		for _, f in faces do
			local nci, ncj = Facades.chunks(f)
			for ci = 0, nci - 1 do
				for cj = 0, ncj - 1 do
					local x0, x1, y0, y1 = Facades.rect(f, ci, cj)
					local pieces = Facades.chunk(f, ci, cj)
					-- About nine parts a window at most (a 4 x 4 chunk, rooms included), never a flood.
					assert(#pieces <= 150, `{#pieces} parts in a chunk of {f.style.name}`)
					for _, p in pieces do
						-- (Sills and lintels run round the corner as far as they stand out; a band between
						-- two floors belongs whole to the chunk under it; balconies hang out.)
						local wrap = Facades.PROUD + 0.01 + (if p.n == "Sill" or p.n == "Lintel" then 0.7 else 0)
						assert(p.x - p.w / 2 >= x0 - wrap and p.x + p.w / 2 <= x1 + wrap, `{p.n} sticks out sideways`)
						local over = if p.n == "Spandrel" then f.cv * 0.5 else 0.01
						assert(p.y - p.h / 2 >= y0 - over and p.y + p.h / 2 <= y1 + over, `{p.n} sticks out up/down`)
						local out = if string.sub(p.n, 1, 7) == "Balcony" then Facades.BALCONY + 0.01 else 0.71
						assert(p.z - p.d / 2 >= 0 and p.z + p.d / 2 <= Facades.PROUD + out, `{p.n} goes into the tower or too far out`)
						if string.sub(p.n, 1, 4) == "Room" then
							assert(p.z + p.d / 2 <= Facades.ROOM + 0.01, `{p.n} pokes through the frames`)
						end
						assert(p.w > 0 and p.h > 0 and p.d > 0, `{p.n} has no size`)
					end
				end
			end
		end
	end)

	test("facades: every window opens on a room with depth: back wall, walls, floor, ceiling, lamp", function()
		local f = Facades.face(56, 56, "#90a4ae", 21)
		local n = {}
		for _, p in Facades.chunk(f, 0, 0) do
			n[p.n] = (n[p.n] or 0) + 1
		end
		assert(Facades.ROOM >= 2.5, "a room you can see into")
		assert(n.Room == 16 and n.RoomCeiling == 16 and n.RoomLamp == 16, "a back wall, ceiling and lamp per window")
		-- A lit room glows on its back wall, ceiling, floor and lamp.
		local glow = {}
		for _, p in Facades.chunk(f, 0, 0) do
			if p.lit and string.sub(p.n, 1, 4) == "Room" then
				glow[p.n] = true
			end
		end
		assert(glow.Room and glow.RoomCeiling and glow.RoomFloor and glow.RoomLamp, "lit rooms glow all round")
		-- Phones and low graphics: no lamps, a floor per row, about a quarter fewer parts.
		local full, low = #Facades.chunk(f, 0, 0), Facades.chunk(f, 0, 0, true)
		local lamps, floors = 0, 0
		for _, p in low do
			lamps += if p.n == "RoomLamp" then 1 else 0
			floors += if p.n == "RoomFloor" then 1 else 0
		end
		assert(lamps == 0 and floors == 4 and #low <= full * 0.8, `low chunk {#low} of {full}`)
		assert(#Facades.furnish(f, 0, 0, true) <= 32, "two contents a room on low")
		assert(n.RoomFloor == 16 and n.RoomWall == 5, "a floor per room and side walls down every pier")
	end)

	test("facades: flower boxes and coolers stand on the sills of some windows, inside their chunk", function()
		local seen = {}
		for k = 1, 40 do
			local style = Facades.STYLES[1 + k % #Facades.STYLES]
			local f = Facades.face(56 + k * 3, 56, "#90a4ae", k * 7, style)
			local nci, ncj = Facades.chunks(f)
			for ci = 0, nci - 1 do
				for cj = 0, ncj - 1 do
					local x0, x1, y0, y1 = Facades.rect(f, ci, cj)
					for _, p in Facades.sills(f, ci, cj, k % 2 == 0) do
						assert(style.sill and not style.balconies, `{style.name} has no sills`)
						seen[p.n] = true
						assert(p.x - p.w / 2 >= x0 and p.x + p.w / 2 <= x1 and p.y - p.h / 2 >= y0 and p.y + p.h / 2 <= y1, `{p.n} out of its chunk`)
						assert(p.z + p.d / 2 <= Facades.SILL_OUT + 0.15, `{p.n} sticks out {p.z + p.d / 2}`)
					end
				end
			end
		end
		assert(seen.SillBox and seen.SillBloom and seen.SillCooler, "nothing on the sills")
	end)

	test("facades: the rooms' contents stay inside their rooms, a few pieces each", function()
		for k = 1, 24 do
			local f = Facades.face(56 + k * 3, 56, "#90a4ae", k * 7, Facades.STYLES[1 + k % #Facades.STYLES])
			local nci, ncj = Facades.chunks(f)
			for ci = 0, nci - 1 do
				for cj = 0, ncj - 1 do
					local x0, x1, y0, y1 = Facades.rect(f, ci, cj)
					local pieces = Facades.furnish(f, ci, cj)
					local windows = (math.min((ci + 1) * 4, f.nU) - ci * 4) * (math.min((cj + 1) * 4, f.nV) - cj * 4)
					assert(#pieces >= windows and #pieces <= windows * 5, `{#pieces} contents for {windows} rooms`)
					for _, p in pieces do
						assert(p.x - p.w / 2 >= x0 - 0.01 and p.x + p.w / 2 <= x1 + 0.01, `{p.n} through a side wall`)
						assert(p.y - p.h / 2 >= y0 - 0.01 and p.y + p.h / 2 <= y1 + 0.01, `{p.n} through the floor or ceiling`)
						assert(p.z + p.d / 2 <= Facades.ROOM - 0.05, `{p.n} through the frames`)
						assert(p.z - p.d / 2 > -0.2, `{p.n} into the tower`)
						if p.lit then
							assert(type(p.on) == "number", `{p.n} glows with no dusk moment`)
						end
					end
				end
			end
		end
	end)

	test("facades: well over a third of the rooms lit at night, the same every time", function()
		local f = Facades.face(140, 280, "#90a4ae", 42)
		local lit, all = 0, 0
		for i = 0, f.nU - 1 do
			for j = 0, f.nV - 1 do
				all += 1
				if Facades.lit(f, i, j) then
					lit += 1
				end
				assert(Facades.lit(f, i, j) == Facades.lit(f, i, j), "steady")
			end
		end
		assert(lit / all > 0.25 and lit / all < 0.45, `{lit} of {all} lit`)
	end)

	test("facades: the rooms lit up close are the lit-window picture's, slid per face", function()
		-- Some lit on every floor and in every column of the tile: no dark bands up a tower.
		local columns = {}
		assert(#Facades.GLOW == Facades.GLOW_V, "floors in the tile")
		for y, row in Facades.GLOW do
			assert(#row == Facades.GLOW_U, `row {y}`)
			local lit = 0
			for x = 1, #row do
				if string.sub(row, x, x) ~= "." then
					lit += 1
					columns[x] = true
				end
			end
			assert(lit >= 3 and lit <= 7, `floor {y}: {lit} lit`)
		end
		for x = 1, Facades.GLOW_U do
			assert(columns[x], `column {x} never lit`)
		end
		-- A face's windows read the picture from its top-left corner, slid by its shift; faces differ.
		local shifts = {}
		for k = 1, 40 do
			local f = Facades.face(140, 14 * 11, "#90a4ae", k)
			local ox, oy = Facades.glowShift(f.seed)
			shifts[ox * 100 + oy] = true
			for i = 0, f.nU - 1 do
				for j = 0, f.nV - 1 do
					local c = string.sub(Facades.GLOW[(f.nV - 1 - j + oy) % Facades.GLOW_V + 1], (i + ox) % Facades.GLOW_U + 1, (i + ox) % Facades.GLOW_U + 1)
					local want = if c == "W" then Facades.WARM elseif c == "C" then Facades.COOL else nil
					assert(Facades.lit(f, i, j) == want, `face {k} window {i},{j}`)
				end
			end
		end
		local n = 0
		for _ in shifts do
			n += 1
		end
		assert(n >= 12, `only {n} different shifts`)
	end)

	test("facades: every style of building has its own far pictures, by day and night", function()
		local n = 0
		for _, style in Facades.STYLES do
			local own = CityTextures[style.name]
			assert(own, `no pictures for {style.name} (run tools/citytex/build.mjs)`)
			for kind, pic in { day = own.day, night = own.night } do
				assert(string.match(pic.name, `^{style.name}%-{kind}%-%x%x%x%x%x%x%x%x$`), pic.name)
				assert(type(pic.image) == "number" and pic.image >= 0, `{pic.name}'s image`)
			end
			n += 1
		end
		for _ in CityTextures do
			n -= 1
		end
		assert(n == 0, "pictures of a style that is gone")
	end)

	test("facades: lit rooms and blinds carry their moment in the dusk", function()
		local f = Facades.face(56, 56, "#90a4ae", 3)
		for _, p in Facades.chunk(f, 0, 0) do
			if p.lit then
				assert(type(p.on) == "number" and p.on >= 0 and p.on < 1, `{p.n} has no dusk moment`)
			end
		end
	end)

	test("facades: Velora's towers carry their lot's seed, and every style shows up", function()
		local seen = {}
		for _, r in Metro.towers(true) do
			assert(type(r[9]) == "number", "tower row has its lot's seed")
			local style = Facades.style(r[9], r[8]).name
			seen[style] = (seen[style] or 0) + 1
			-- (Its colour says what it's built of: one of its style's own, whoever draws it.)
			assert(Facades.style(r[9] + 1, r[8]).name == style, `{r[8]} belongs to no style`)
		end
		for _, b in Metro.blocks() do
			for _, l in b.lots do
				for _, m in l.row or {} do
					if m[8] then
						local style = Facades.style(m[9], m[8]).name
						seen[style] = (seen[style] or 0) + 1
					end
				end
			end
		end
		for _, s in Facades.STYLES do
			assert((seen[s.name] or 0) >= 10, `style {s.name} only {seen[s.name] or 0} times`)
		end
	end)

	local RUNS = { Pier = true, Spandrel = true, Sill = true, Lintel = true, Fin = true, Corner = true, Nook = true }
	-- Kegan's "z fighting" (2026-12-28): the windows over Velora's shops.
	test("facades: nothing set in the wall comes level with a chunk's edges", function()
		for s, style in Facades.STYLES do
			local f = Facades.face(120, 126, "#c9b8a0", s, style)
			local nci, ncj = Facades.chunks(f)
			for ci = 0, nci - 1 do
				for cj = 0, ncj - 1 do
					local x0, x1, y0, y1 = Facades.rect(f, ci, cj)
					for _, p in Facades.chunk(f, ci, cj) do
						-- (The wall's own long pieces run on into the next chunk's, end to end.)
						if not RUNS[p.n] then
							assert(p.y - p.h / 2 > y0 + 0.05 and p.y + p.h / 2 < y1 - 0.05, `{p.n} level with the wall's foot or top`)
							assert(p.x - p.w / 2 > x0 + 0.05 and p.x + p.w / 2 < x1 - 0.05, `{p.n} level with the wall's end`)
						end
					end
				end
			end
		end
	end)

	test("facades: buildings wall to wall don't wrap into each other, a taller one wraps over the roof", function()
		local P = Facades.PROUD
		-- A 30 wide, 5 floors; B beside it on its right (x), 2 floors; nothing on its left.
		local f = Facades.face(30, 70, "#c9b8a0", 4)
		local at = { x = 0, y = 16, z = 15, ax = 1, az = 0 }
		local b = { x = 30, z = 0, y0 = 16, y1 = 44, w = 30, d = 30, yaw = 0 }
		assert(Facades.ends(f, at, { b }), "changed")
		assert(not Facades.ends(f, at, { b }), "the same again")
		assert(f.capL == nil and f.capR == 28 and f.first == 0, `ends {f.capL} {f.capR} {f.first}`)
		local corner = false
		for cj = 0, 1 do
			for _, p in Facades.chunk(f, 0, cj) do
				local right = p.x + p.w / 2
				assert(p.y + p.h / 2 <= 28 or right <= 15 + P + 0.71, `{p.n} too far`)
				if p.y - p.h / 2 < 27 then
					assert(right <= 15.001, `{p.n} runs into the next building`)
				end
				corner = corner or (p.n == "Corner" and math.abs(p.y - p.h / 2 - 28) < 0.01)
			end
		end
		assert(corner, "no corner over the lower roof")
		-- Its own side against B: nothing below B's roof.
		local side = Facades.face(30, 70, "#c9b8a0", 5)
		Facades.ends(side, { x = 15, y = 16, z = 0, ax = 0, az = -1 }, { b })
		assert(side.first == 2, `first {side.first}`)
		for _, list in { Facades.chunk(side, 0, 0), Facades.furnish(side, 0, 0) } do
			assert(#list > 0, "its upper floors show")
			for _, p in list do
				assert(p.y - p.h / 2 >= 27.9, `{p.n} inside the next building`)
			end
		end
	end)

	-- Kegan's "Alignment pass" (2027-01-02): windows at an inside corner ran into the next wall.
	test("facades: windows beside another wall of the building stand clear of it, evenly", function()
		local P = Facades.PROUD
		for k, style in Facades.STYLES do
			-- A 112 wide front (seed 9's building), and a bay 3 windows wide standing 13 out of its middle, 3
			-- of its 6 floors tall.
			local f = Facades.face(112, 84, "#c9b8a0", 9 * 4 + 2, style)
			local bay = { x = 7, z = 20, y0 = 16, y1 = 16 + 42, w = 42, d = 26, yaw = 0, seed = 9 }
			Facades.ends(f, { x = 0, y = 16, z = 20, ax = 1, az = 0 }, { bay })
			assert(f.first == 0, "windows either side of a bay")
			for j = 0, 5 do
				for i = 0, 7 do
					local l, r = Facades.opening(f, i, j)
					local a = -56 + (i + style.l) * 14
					local b = -56 + (i + style.r) * 14
					if j > 2 then
						assert(l and r and math.abs(l - a) + math.abs(r - b) < 0.01, `{style.name}: a window over the bay's roof moved`)
					elseif l and r then
						assert(l >= a - 0.01 and r <= b + 0.01 and r - l >= 4, `{style.name}: too narrow`)
						-- (The bay's side, its own windows' skin and the same margin as any window's.)
						if i <= 2 then
							assert(r <= -14 - P - (1 - style.r) * 14 + 0.01, `{style.name}: window into the bay's left side`)
						else
							assert(l >= 28 + P + style.l * 14 - 0.01, `{style.name}: window into the bay's right side`)
						end
					else
						assert(i >= 2 and i <= 6, `{style.name}: window {i} lost`)
					end
				end
			end
			-- No bar down the front of a stone or metal band between floors.
			for _, p in Facades.chunk(f, 0, 0) do
				if p.n == "Mullion" and style.bandM ~= "Glass" then
					assert(p.z + p.d / 2 < P - style.bandBack, `{style.name}: a mullion across the band`)
				end
			end
		end
	end)

	test("facades: no two tall towers near each other are built alike, and their looks clear the windows", function()
		local Metro = require("../src/shared/Metro")
		local TowerLooks = require("../src/shared/TowerLooks")
		local middle, seen = {}, {}
		for _, b in Metro.blocks() do
			for _, l in b.lots do
				if l.district == "financial" and l.h > 400 then
					local name = Facades.style(l.seed, l.hex).name
					for _, o in middle do
						assert(o[3] ~= name or math.abs(o[1] - l.u) + math.abs(o[2] - l.v) > 400, `two {name} towers face each other`)
					end
					table.insert(middle, { l.u, l.v, name })
				end
			end
		end
		local parts, few = 0, 0
		for _, r in Metro.towers(true) do
			local dress = r[14]
			local style = Facades.style(r[9], r[8])
			local look = dress and TowerLooks.of(r[9], style.name)
			if look then
				local list = TowerLooks.pieces(look, r[4], r[6], r[5], style, r[8], dress.top, dress.homes)
				parts += #list
				few += #TowerLooks.pieces(look, r[4], r[6], r[5], style, r[8], dress.top, dress.homes, true)
				for _, p in list do
					seen[look] = true
					assert(p.w > 0 and p.h > 0 and p.d > 0 and p.h < 2048 and p.z - p.d / 2 < 0.5 + Facades.PROUD, "a piece off the wall")
					assert(p.over or p.y + p.h / 2 <= r[5] + 0.01 or p.rz or not dress.homes, "over the roof, and not said so")
					assert(not (dress.homes and p.face <= 4 and p.w > 14 and p.h > 20 and not p.rz), "a slab before a home's windows")
				end
			end
		end
		assert(seen.ribs and seen.shafts and seen.belts, "a look nobody wears")
		assert(parts < 3000, `{parts} parts`)
		assert(few < 1800, `{few} parts on phones`)
	end)

	test("facades: a face onto an alley keeps its flat picture, and no corner wraps into it", function()
		-- A 60 wide, 5 floors; across an 8-stud alley in front of it, B, 3 floors tall.
		local f = Facades.face(60, 70, "#c9b8a0", 4)
		local b = { x = 0, z = 15 + 8 + 20, y0 = 16, y1 = 16 + 42, w = 60, d = 40, yaw = 0 }
		Facades.ends(f, { x = 0, y = 16, z = 15, ax = 1, az = 0 }, { b })
		assert(f.first == 3, `first {f.first}`)
		-- Its front, round the corner from the alley: no wrap up to B's roof.
		local side = Facades.face(30, 70, "#c9b8a0", 5)
		Facades.ends(side, { x = 30, y = 16, z = 0, ax = 0, az = -1 }, { b })
		assert(side.capL == 42 and side.capR == nil, `caps {side.capL} {side.capR}`)
		-- Across a street nothing changes.
		b.z = 15 + 40 + 20
		Facades.ends(f, { x = 0, y = 16, z = 15, ax = 1, az = 0 }, { b })
		assert(f.first == 0, "windows onto a street")
	end)

	test("facades: Chinatown's tall signs hang clear of the windows over the shops", function()
		local Storefront = require("../src/shared/Storefront")
		local n = 0
		for seed = 1, 60 do
			local out = {}
			Storefront.front(out, { face = { 0, -1 }, theta = 0, front = { 0, 0 }, w = 40, seed = seed, kind = "dimsum", district = "chinatown", upper = true }, 0)
			for _, p in out do
				if p.n == "TallSignRim" or p.n == "TallSign" then
					n += 1
					-- (Out from the wall is -v here; the sign's width runs that way.)
					assert(-(p.v + p.w / 2) >= Facades.PROUD + 0.7, `{p.n} stands in the windows`)
				end
			end
		end
		assert(n > 0, "no tall signs")
	end)
end
