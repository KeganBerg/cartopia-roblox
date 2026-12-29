--!nocheck
-- The late game's landmarks' timetable (shared/LandmarkShow).
return function(test)
	local Show = require("../src/shared/LandmarkShow")
	local BASE = Show.EVERY * 1000 -- a liftoff

	test("landmarks: the rocket leaves its pad, goes out of sight and is back on it", function()
		assert(Show.height(BASE - 5) == 0 and Show.height(BASE) == 0)
		assert(Show.height(BASE + 5) > 50 and Show.height(BASE + 20) == nil)
		assert(Show.height(BASE + Show.DOWN) == 0 and Show.height(BASE + 300) == 0)
		-- (No jumps while it's in sight: never quicker than 300 studs a second.)
		local last
		for t = -20, Show.DOWN + 20, 0.05 do
			local h = Show.height(BASE + t)
			assert(h == nil or (h >= 0 and h <= Show.TOP), `at {t}: {h}`)
			if h and last then
				assert(math.abs(h - last) <= 300 * 0.05, `jumps at {t}: {last} to {h}`)
			end
			last = h
		end
	end)

	test("landmarks: the arms are clear whenever the rocket moves", function()
		for t = -1, Show.DOWN + 1, 0.1 do
			assert(Show.arms(BASE + t) > 0.99, `arms at {t}: {Show.arms(BASE + t)}`)
		end
		assert(Show.arms(BASE - 60) == 0 and Show.arms(BASE + 120) == 0)
	end)

	test("landmarks: flame only near and during flight, none on the pad", function()
		assert(Show.flame(BASE + 3) == 1 and Show.flame(BASE - 30) == 0)
		assert(Show.flame(BASE + 30) == 0 and Show.flame(BASE + Show.DOWN + 1) == 0)
		assert(Show.smoke(BASE - 8) > 0 and Show.smoke(BASE + 1) > 0.5 and Show.smoke(BASE + 200) == 0)
	end)

	test("landmarks: the board counts down to the launch", function()
		assert(Show.board(BASE - 10) == "T-00:00:10", Show.board(BASE - 10))
		assert(Show.board(BASE - 75) == "T-00:01:15")
		assert(Show.board(BASE + 2) == "LIFTOFF!" and Show.board(BASE + Show.RETURN + 1) == "LANDING")
		assert(Show.board(BASE + Show.DOWN + 1) == "TOUCHDOWN")
		assert(Show.board(BASE + 200) == "T-00:06:40")
	end)

	test("landmarks: two dolphins never leap at once, and each goes under between", function()
		local seen = {}
		for t = 0, 60, 0.05 do
			local a, b = Show.leap(t, 0), Show.leap(t, 1)
			assert(not (a and b), `both up at {t}`)
			for i, v in { a or false, b or false } do
				if v then
					seen[i] = true
					assert(math.abs(v) <= math.pi + 1e-6)
				end
			end
		end
		assert(seen[1] and seen[2])
	end)

	test("landmarks: penguins sway gently and the quartet fades with distance", function()
		for t = 0, 60, 0.1 do
			local lean, turn, hop = Show.penguin(t, 2)
			assert(math.abs(lean) < 0.2 and math.abs(turn) < 0.8 and hop >= 0 and hop <= 1)
		end
		assert(Show.hear(10) == 1 and Show.hear(500) == 0 and Show.hear(math.huge) == 0)
		assert(Show.hear(60) > Show.hear(90))
	end)

	test("landmarks: a piece's Live tag reads back", function()
		local l = Show.read("orbit2:1,-0.5,2.25,1.5708,1")
		assert(l and l.kind == "orbit2" and l.x == 1 and l.y == -0.5 and l.z == 2.25 and l.turn == 1.5708 and l.size == 1)
		assert(Show.read("rocket:1,2") == nil and Show.read("junk") == nil)
		assert(Show.read("fish:1e-7,0,0,0,1").x == 1e-7)
	end)
end
