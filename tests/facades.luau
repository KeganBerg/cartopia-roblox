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
					-- About four parts a window at most (a 4 x 4 chunk), never a flood.
					assert(#pieces <= 80, `{#pieces} parts in a chunk`)
					for _, p in pieces do
						local wrap = Facades.DEPTH + 0.01
						assert(p.x - p.w / 2 >= x0 - wrap and p.x + p.w / 2 <= x1 + wrap, `{p.n} sticks out sideways`)
						assert(p.y - p.h / 2 >= y0 - 0.5 - 0.01 and p.y + p.h / 2 <= y1 + 0.5 + 0.01, `{p.n} sticks out up/down`)
						assert(p.z - p.d / 2 >= 0 and p.z + p.d / 2 <= Facades.DEPTH + 0.71, `{p.n} goes into the tower or too far out`)
						assert(p.w > 0 and p.h > 0 and p.d > 0, `{p.n} has no size`)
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
