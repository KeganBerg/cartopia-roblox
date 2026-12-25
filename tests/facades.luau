-- shared/Facades: the 3D windows built on city tower faces up close.
return function(test)
	local Facades = require("../src/shared/Facades")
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
		for _, f in { Facades.face(167, 300, "#90a4ae", 11), Facades.face(26, 40, "#bcaaa4", 5), Facades.face(80, 14, "#cfd8dc", 9) } do
			local nci, ncj = Facades.chunks(f)
			for ci = 0, nci - 1 do
				for cj = 0, ncj - 1 do
					local x0, x1, y0, y1 = Facades.rect(f, ci, cj)
					local pieces = Facades.chunk(f, ci, cj)
					-- About eight parts a window at most (a 4 x 4 chunk, rooms included), never a flood.
					assert(#pieces <= 140, `{#pieces} parts in a chunk`)
					for _, p in pieces do
						local wrap = Facades.PROUD + 0.01
						assert(p.x - p.w / 2 >= x0 - wrap and p.x + p.w / 2 <= x1 + wrap, `{p.n} sticks out sideways`)
						assert(p.y - p.h / 2 >= y0 - 0.5 - 0.01 and p.y + p.h / 2 <= y1 + 0.5 + 0.01, `{p.n} sticks out up/down`)
						assert(p.z - p.d / 2 >= 0 and p.z + p.d / 2 <= Facades.PROUD + 0.71, `{p.n} goes into the tower or too far out`)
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

	test("facades: about half the rooms lit at night, the same every time", function()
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
		assert(lit / all > 0.35 and lit / all < 0.65, `{lit} of {all} lit`)
	end)

	test("facades: the rooms lit up close are the lit-window picture's, slid per face", function()
		-- The picture's tile, as the web draws towerGlowTex (its own steady random numbers).
		local seed = 9 * 7919 + 64
		local function r(): number
			seed = (seed * 16807) % 2147483647
			return (seed - 1) / 2147483646
		end
		for y = 1, 8 do
			local row = ""
			for _ = 1, 4 do
				if r() < 0.5 then
					row ..= "."
				else
					row ..= if r() < 0.7 then "W" else "C"
				end
			end
			assert(Facades.GLOW[y] == row, `picture row {y}: {Facades.GLOW[y]} vs {row}`)
		end
		-- A face's windows read the picture from its top-left corner, slid by its shift; faces differ.
		local shifts = {}
		for k = 1, 40 do
			local f = Facades.face(140, 14 * 11, "#90a4ae", k)
			local ox, oy = Facades.glowShift(f.seed)
			shifts[ox * 8 + oy] = true
			for i = 0, f.nU - 1 do
				for j = 0, f.nV - 1 do
					local c = string.sub(Facades.GLOW[(f.nV - 1 - j + oy) % 8 + 1], (i + ox) % 4 + 1, (i + ox) % 4 + 1)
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

	test("facades: lit rooms and blinds carry their moment in the dusk", function()
		local f = Facades.face(56, 56, "#90a4ae", 3)
		for _, p in Facades.chunk(f, 0, 0) do
			if p.lit then
				assert(type(p.on) == "number" and p.on >= 0 and p.on < 1, `{p.n} has no dusk moment`)
			end
		end
	end)

	test("facades: Meridian's towers carry their lot's seed, and every style shows up", function()
		local seen = {}
		for _, r in Metro.towers(true) do
			assert(type(r[9]) == "number", "tower row has its lot's seed")
			seen[Facades.style(r[9]).name] = true
		end
		for _, s in Facades.STYLES do
			assert(seen[s.name], `style {s.name} never used`)
		end
	end)
end
