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
						local back = { p.x - nx * 0.6, p.y - ny * 0.6, p.z - nz * 0.6 }
						local walled, blocked = false, nil
						for _, q in list do
							if q ~= p and (q.solid or q.wall) then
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
