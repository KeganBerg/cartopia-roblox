--!nocheck
-- Tests for the New Year's Eve fireworks (shared/Fireworks): the hourly Dec 31 shows by time zone,
-- the board and its countdown, and the show's program (the same in every server, fewer shells on a
-- phone, nothing bursting inside the ground or the tower).

local Fw = require("../src/shared/Fireworks")

return function(test)
	test("a show every hour from UTC+14's midnight to UTC-12's", function()
		local shows = Fw.shows()
		assert(Fw.MIDNIGHT == 1798761600, "2027-01-01 00:00 UTC")
		assert(shows[1] == Fw.MIDNIGHT - 14 * 3600 and shows[#shows] == Fw.MIDNIGHT + 12 * 3600, "first and last")
		assert(#shows == 27, `27 shows, got {#shows}`)
		for i = 2, #shows do
			assert(shows[i] - shows[i - 1] == 3600, "hourly")
		end
		assert(Fw.zoneAt(Fw.midnightOf(-5)) == -5, "New York's show")
		assert(Fw.zoneAt(Fw.MIDNIGHT + 1800) == nil, "no show on the half hour")
		local who = Fw.who(-5)
		assert(type(who) == "string" and string.find(who, "New York"), `named: {who}`)
	end)

	test("the state: tease, eve, show, over; an admin test show comes first", function()
		assert(Fw.state(Fw.MIDNIGHT - 3 * 86400).phase == "tease")
		local ny = Fw.midnightOf(-5)
		local s = Fw.state(ny - 60)
		assert(s.phase == "eve" and s.at == ny, "eve before New York")
		s = Fw.state(ny + 10)
		assert(s.phase == "show" and s.at == ny and s.zone == -5, "New York's show on")
		s = Fw.state(ny + Fw.SHOW + 1)
		assert(s.phase == "eve" and s.at == ny + 3600, "then the next zone's")
		assert(Fw.state(Fw.LAST + Fw.SHOW + 5).phase == "over", "over after UTC-12")
		local test0 = Fw.MIDNIGHT - 10 * 86400
		s = Fw.state(test0 + 5, test0)
		assert(s.phase == "show" and s.test, "a test show")
	end)

	test("the board counts down and shows the year at midnight", function()
		local ny = Fw.midnightOf(-5)
		local big = Fw.board(ny - 5)
		assert(big == "5", `last seconds: {big}`)
		big = Fw.board(ny + 2)
		assert(big == tostring(Fw.YEAR), `midnight: {big}`)
		assert(Fw.clock(3725) == "1:02:05" and Fw.clock(65) == "1:05", "clock")
	end)

	test("the program is the same for one seed, lighter on a phone, and in the sky", function()
		local a, b = Fw.program(Fw.MIDNIGHT, 1), Fw.program(Fw.MIDNIGHT, 1)
		assert(#a == #b and #a > 60, `shells: {#a}`)
		for i = 1, #a do
			assert(a[i].t == b[i].t and a[i].x == b[i].x and a[i].kind == b[i].kind, "same shells")
		end
		local phone = Fw.program(Fw.MIDNIGHT, 0.35)
		assert(#phone < #a, `phone {#phone} < {#a}`)
		local last = 0
		for _, sh in a do
			assert(sh.t >= 0 and sh.t <= Fw.SHOW, `in the show: {sh.t}`)
			assert(sh.y >= 120, `high enough: {sh.y}`)
			assert(Fw.RACKS[sh.rack], "from a rack")
			last = math.max(last, sh.t)
		end
		assert(last > 150, "a finale")
	end)

	test("the year's dots spell four digits", function()
		local pts = Fw.yearPoints(tostring(Fw.YEAR))
		assert(#pts > 30, `dots: {#pts}`)
	end)

	test("the launch pad stands clear of its rack", function()
		local r = Fw.RACKS[Fw.PAD.rack]
		local x, z = Fw.padAt()
		assert(math.abs(x - 257.7) < 0.2 and math.abs(z - 99.3) < 0.2, `where the emulator drew it: {x}, {z}`)
		local d = math.sqrt((x - r.x) ^ 2 + (z - r.z) ^ 2)
		assert(d > 11 + 5 + 2, `clear of the rope ring: {d}`)
	end)
end
