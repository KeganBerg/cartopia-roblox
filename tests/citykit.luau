--!nocheck
-- Tests for the city's smaller shared rules: the basketball arena's seats and doors
-- (shared/Arena), the service vehicles in the traffic by season (shared/ServiceFleet), hanging
-- wires' sag (shared/Wires) and words sitting in the middle of signs with a clear margin
-- (shared/SignText).

local Arena = require("../src/shared/Arena")
local Fleet = require("../src/shared/ServiceFleet")
local Wires = require("../src/shared/Wires")
local SignText = require("../src/shared/SignText")

return function(test)
	test("arena: its frame turns the world and back, and the Warp drive-in is out on the avenue", function()
		for _, p in { { 0, 0 }, { 40, -25 }, { -70, 90 }, { 120, 3 } } do
			local wx, wz = Arena.toWorld(p[1], p[2])
			local x, z = Arena.toLocal(wx, wz)
			assert(math.abs(x - p[1]) < 1e-6 and math.abs(z - p[2]) < 1e-6, "round trip")
		end
		local cx, cz = Arena.toWorld(0, 0)
		assert(Arena.inside(cx, Arena.FLOOR + 5, cz), "the court is inside")
		assert(Arena.onBlock(cx, cz), "on its block")
		local s = Arena.spot()
		assert(not Arena.inside(s.x, s.y + 3, s.z), "the drive-in is outside the building")
		assert(math.abs(math.sqrt(s.dx * s.dx + s.dz * s.dz) - 1) < 1e-6, "heading is a unit")
	end)

	test("arena: every seat is inside the walls, raised off the floor, faces the court, and no two share a spot", function()
		local seats = Arena.seats()
		assert(#seats > 400, `{#seats} seats`)
		local open, upper = 0, 0
		local cells = {}
		for _, st in seats do
			assert(Arena.insideLocal(st.x, st.y, st.z), `seat at {st.x},{st.y},{st.z} outside the walls`)
			assert(st.y > 0, "seats rise off the event floor")
			-- (n is the bowl's outward normal there; a seat faces the other way, in toward the court.)
			assert(st.nx * st.x + st.nz * st.z > 0, `seat at {st.x},{st.z} faces away from the court`)
			local key = `{math.floor(st.x)},{math.floor(st.y)},{math.floor(st.z)}`
			assert(not cells[key], `two seats at {key}`)
			cells[key] = true
			if st.open then
				open += 1
				assert(Arena.isOpen(st.x, st.z, st.row, st.upper), "open seats are in the open section")
			end
			if st.upper then
				upper += 1
			end
		end
		assert(open > 0, "some seats are open to players")
		assert(upper > 0 and upper < #seats, "a lower and an upper bowl")
	end)

	test("service vehicles: snowplows in winter, the garbage truck otherwise, fewer on a phone", function()
		local function models(season, phone)
			local m, n = {}, 0
			for _, e in Fleet.kinds(season, phone) do
				m[e.kind.model] = e.n
				n += e.n
				assert(e.n >= 1, `{e.kind.model} count`)
				assert(e.kind.cruise[1] < e.kind.cruise[2], `{e.kind.model} cruise range`)
			end
			return m, n
		end
		local winter, nw = models("winter", false)
		local summer, ns = models("summer", false)
		assert(winter["svc:snowplow"] and not winter["svc:garbage"], "winter: snowplows out")
		assert(summer["svc:garbage"] and not summer["svc:snowplow"], "summer: garbage truck")
		local _, np = models("summer", true)
		assert(np < ns and np > 0, "fewer on a phone")
		assert(nw > 0)
		for _, k in Fleet.KINDS do
			if k.siren then
				assert(k.bar, `{k.model} has a light bar to flash`)
			end
		end
	end)

	test("wires: a hanging wire starts and ends at its posts and sags by the middle", function()
		local a, b = { 0, 20, 0 }, { 40, 24, 10 }
		local x0, y0, z0 = Wires.at(a, b, 3, 0)
		local x1, y1, z1 = Wires.at(a, b, 3, 1)
		assert(x0 == 0 and y0 == 20 and z0 == 0 and x1 == 40 and y1 == 24 and z1 == 10, "ends at the posts")
		local _, ym = Wires.at(a, b, 3, 0.5)
		assert(math.abs(ym - (22 - 3)) < 1e-6, `sags 3 studs at the middle: {ym}`)
		local _, yt = Wires.at(a, b, 0, 0.5)
		assert(math.abs(yt - 22) < 1e-6, "no sag: straight")
	end)

	test("sign text: capitals sit mid-sign, words keep a clear margin, outlines fit small signs", function()
		for font, m in SignText.METRICS do
			local s = SignText.shift(font)
			if type(m) ~= "table" then
				assert(s == 0, `{font} is a plain face: not moved`)
				continue
			end
			assert(math.abs(s) < 0.3, `{font} shifts {s}`)
			assert(m.asc > 0 and m.capTop > m.capFoot, `{font} metrics`)
		end
		assert(SignText.shift("NoSuchFont") == 0, "an unknown font isn't moved")
		local x, y = SignText.inset(400, 100)
		assert(y == 12 and x >= y and x >= 16, `margin {x},{y}`)
		local x2, y2 = SignText.inset(400, 100, nil, 3)
		assert(x2 == x + 3 and y2 == y + 3, "the outline's thickness on top")
		assert(SignText.outline(12, 6) == 1 and SignText.outline(200, 6) == 6, "outline on small and big signs")
		assert(select(1, SignText.face(4, 2, 1, "Left")) == 1 and select(2, SignText.face(4, 2, 1, "Top")) == 1, "faces")
		-- A tall board (a letter): margin from its width, not its height.
		local _, ty = SignText.boardInset(100, 400)
		assert(ty < 400 * SignText.MARGIN, "tall boards keep their writing room")
	end)

	test("sign text: a lone emoji isn't shifted for the sign font, words are", function()
		assert(not SignText.lettered("🏎️") and not SignText.lettered("⭐"), "an emoji sits in the middle already")
		assert(SignText.lettered("7") and SignText.lettered("💧 CAR WASH") and SignText.lettered("GOAL!"), "words and numbers do shift")
	end)
end
