-- The Comet Vault, Snowcrest Peaks' secret (shared/Vale's rules).
return function(test)
	local Vale = require("../src/shared/Vale")

	test("vale: five pins, each its own height, set lowest to highest; a wrong one spits them all out", function()
		local heights = { lake = 1640, steam = 1780, line = 2150, drop = 2410, ridge = 2960 }
		local last = 0
		for _, id in Vale.ORDER do
			assert(Vale.PINS[id].height == heights[id] and heights[id] > last, id)
			last = heights[id]
		end
		local s = Vale.fresh()
		assert(Vale.place(s, "lake") == "no", "set a pin they don't have")
		s.have.lake = true
		assert(Vale.place(s, "lake") == "few", "took one before all five")
		for _, id in Vale.ORDER do
			s.have[id] = true
		end
		assert(Vale.place(s, "lake") == "set" and Vale.place(s, "lake") == "no")
		assert(Vale.place(s, "ridge") == "wrong" and #s.set == 0)
		for i, id in Vale.ORDER do
			assert(Vale.place(s, id) == (if i == 5 then "open" else "set"))
		end
		assert(s.clock and Vale.place(s, "lake") == "no")
	end)

	test("vale: the posters' notes in date order play the song; a wrong note starts it again", function()
		local year = 0
		for _, p in Vale.POSTERS do
			assert(p.year > year)
			year = p.year
		end
		assert(table.concat(Vale.SONG) == "EGACAG")
		local s = Vale.fresh()
		assert(Vale.press(s, "E") == "no", "played before the wing opened")
		s.clock = true
		assert(Vale.press(s, "E") == "note" and Vale.press(s, "F") == "wrong" and s.notes == 0)
		assert(Vale.press(s, "E") == "note" and Vale.press(s, "E") == "wrong" and s.notes == 1, "a wrong E starts it")
		for i, n in { "G", "A", "C2", "A", "G" } do
			assert(Vale.press(s, n) == (if i == 5 then "open" else "note"))
		end
		assert(s.song and Vale.press(s, "E") == "no" and Vale.press(s, "X") == "no")
	end)

	test("vale: a player's state goes to their attribute and back", function()
		local s = Vale.fromState({ ["vale.lake"] = 1, ["vale.drop"] = 1 })
		s.notes = 2
		local b = Vale.decode(Vale.encode(s))
		assert(b.have.lake and b.have.drop and not b.have.ridge and Vale.count(b) == 2 and b.notes == 2 and not b.clock)
		local done = Vale.decode(Vale.encode(Vale.fromState({ ["vale.clock"] = 1, ["vale.song"] = 1, ["vale.out"] = 1 })))
		assert(done.clock and done.song and done.out and #done.set == 5)
		assert(Vale.count(Vale.decode("junk")) == 0 and Vale.count(Vale.decode(nil)) == 0)
	end)
end
