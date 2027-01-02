--!nocheck
-- Tests for the sewer's lore (shared/Sewer: spray paint, Gus's log by the valves, the MISSING
-- poster, Water Works plates): every piece of writing faces into the open tunnel or chamber (not
-- into a wall), sits on a wall rather than floating, and Gus's log reads in the order the valves
-- are found.

local Sewer = require("../src/shared/Sewer")

local NORMALS = { Front = { 0, 0, -1 }, Back = { 0, 0, 1 }, Left = { -1, 0, 0 }, Right = { 1, 0, 0 }, Top = { 0, 1, 0 } }

-- A piece's local axis turned into the world (client/Sewer: Angles(0, ry, 0) * Angles(0, 0, rz)).
local function axis(p, v)
	local cz, sz = math.cos(p.rz or 0), math.sin(p.rz or 0)
	local x, y, z = v[1] * cz - v[2] * sz, v[1] * sz + v[2] * cz, v[3]
	local cy, sy = math.cos(p.ry or 0), math.sin(p.ry or 0)
	return x * cy + z * sy, y, -x * sy + z * cy
end

local function inside(q, x, y, z)
	local dx, dy, dz = x - q.x, y - q.y, z - q.z
	local ax, ay, az = axis(q, { 1, 0, 0 })
	local bx, by, bz = axis(q, { 0, 1, 0 })
	local cx, cy, cz = axis(q, { 0, 0, 1 })
	return math.abs(dx * ax + dy * ay + dz * az) < q.w / 2 and math.abs(dx * bx + dy * by + dz * bz) < q.h / 2 and math.abs(dx * cx + dy * cy + dz * cz) < q.d / 2
end

return function(test)
	test("sewer lore: every sign faces the room and leans on a wall", function()
		local texts, graffiti, plates = 0, 0, 0
		for i = 0, Sewer.N - 1 do
			for j = 0, Sewer.N - 1 do
				local list = Sewer.cell(i, j)
				for _, p in list do
					if p.text then
						texts += 1
						graffiti += if p.n == "Graffiti" then 1 else 0
						plates += if p.n == "Plate" then 1 else 0
						local nx, ny, nz = axis(p, NORMALS[p.textFace or "Front"])
						local out = { p.x + nx * 2.5, p.y + ny * 2.5, p.z + nz * 2.5 }
						-- (An area's sign hangs from the roof: its own board is right behind it.)
						local hung = p.n == "AreaSign"
						local deep = if hung then 0.12 else 0.6
						local back = { p.x - nx * deep, p.y - ny * deep, p.z - nz * deep }
						local walled, blocked = false, nil
						for _, q in list do
							if q ~= p and (q.solid or q.wall or (hung and q.n == "AreaBoard")) then
								if inside(q, back[1], back[2], back[3]) then
									walled = true
								end
								if inside(q, out[1], out[2], out[3]) then
									blocked = q.n
								end
							end
						end
						assert(walled, `{p.n} "{p.text}" in cell {i},{j} has no wall behind it`)
						assert(not blocked, `{p.n} "{p.text}" in cell {i},{j} faces into {blocked}`)
					end
				end
			end
		end
		assert(graffiti >= 8, `only {graffiti} spray paints`)
		assert(plates >= 2, `only {plates} plates`)
		assert(texts >= graffiti + plates + 4, "Gus's pages and the poster")
	end)

	test("sewer lore: a sign names the area ahead wherever two areas meet", function()
		local borders = 0
		for i = 0, Sewer.N - 1 do
			for j = 0, Sewer.N - 1 do
				local signs, rods = {}, 0
				for _, p in Sewer.cell(i, j) do
					if p.n == "AreaSign" then
						table.insert(signs, p)
					elseif p.n == "AreaRod" then
						rods += 1
						-- (Its top is in the roof's bricks, its foot on the board.)
						assert(p.y + p.h / 2 > Sewer.FLOOR + 9.6 and p.y - p.h / 2 < Sewer.FLOOR + 9.2, `a sign's rod in {i},{j} hangs loose`)
					end
				end
				local want = 0
				for _, d in { { 1, 0 }, { 0, 1 } } do
					local a, b = i + d[1], j + d[2]
					if not Sewer.inHeart(i, j) and a < Sewer.N and b < Sewer.N and not Sewer.inHeart(a, b) and Sewer.isOpen(i, j, d[1], d[2]) and Sewer.zone(a, b) ~= Sewer.zone(i, j) then
						want += 2
						-- Walking from either side, the face toward you names the other side's area.
						for _, way in { { i, j, a, b }, { a, b, i, j } } do
							local fx, fz = Sewer.cellWorld(way[1], way[2])
							local found = false
							for _, p in signs do
								local nx, _, nz = axis(p, NORMALS[p.textFace])
								if nx * (fx - p.x) + nz * (fz - p.z) > 10 and p.text == Sewer.LOOKS[Sewer.zone(way[3], way[4])].name then
									found = true
								end
							end
							assert(found, `no sign from {way[1]},{way[2]} into {way[3]},{way[4]}`)
						end
					end
				end
				assert(#signs == want and rods == want, `{#signs} signs and {rods} rods in {i},{j}, not {want}`)
				borders += want / 2
			end
		end
		assert(borders >= 6, `only {borders} borders`)
	end)

	test("sewer lore: Gus's log reads in the order the valves are found", function()
		local m = Sewer.maze()
		for k, c in m.valves do
			local found = false
			for _, p in Sewer.cell(c[1], c[2]) do
				if p.n == "Page" and p.text == Sewer.LOG[k] then
					found = true
				end
			end
			assert(found, `valve {k} has no log page {k}`)
		end
		local poster = false
		for _, p in Sewer.cell(0, 0) do
			poster = poster or (p.n == "Page" and string.find(p.text, "MISSING") ~= nil)
		end
		assert(poster, "no MISSING poster where you climb down")
	end)
end
