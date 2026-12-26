--!nocheck
-- The Speed Trap on the salt flats (desert step 3): its lane lies on the pan clear of everything,
-- a run is timed between the gates however unevenly the car is seen, a made-up speed doesn't
-- count, and the week's top three have the title.
return function(test)
	local Desert = require("../src/shared/Desert")
	local Landscape = require("../src/shared/Landscape")
	local CarFeel = require("../src/shared/CarFeel")
	local HeadTitles = require("../src/shared/HeadTitles")
	local Trap = require("../src/shared/DesertSpeed")
	local Server = require("../src/server/DesertSpeed")

	test("desertspeed: the lane lies flat on the salt, off the roads, with room to stop", function()
		for s = -20, Trap.LENGTH, 10 do
			for _, o in { -Trap.HALF - 8, 0, Trap.HALF + 8 } do
				local x, z = Trap.world(s, o)
				local g = Desert.sample(x, z)
				assert(math.abs(g.h - Desert.SALT.y) < 0.05, `the ground is {g.h} at {s}, {o}`)
				assert(g.road > Landscape.SHOULDER, `the road runs over the lane at {s}, {o}`)
				local bs, bo = Trap.lane(x, z)
				assert(math.abs(bs - s) < 1e-6 and math.abs(bo - o) < 1e-6, "the lane's frame comes back")
			end
		end
		-- Level ground to brake on past the lines.
		for s = Trap.LENGTH, Trap.LENGTH + 120, 20 do
			local x, z = Trap.world(s, 0)
			assert(Desert.sample(x, z).h < Desert.SALT.y + 3, `a step at {s}`)
		end
	end)

	test("desertspeed: nothing but the lines stands where the cars go", function()
		local n = 0
		for _, sp in Trap.spots() do
			local s0, o0 = Trap.lane(sp.x, sp.z)
			local pieces = sp.make()
			n += #pieces
			local turn = sp.yaw - Trap.YAW
			for _, p in pieces do
				assert(not p.text or p.font == "LuckiestGuy", `{p.n} in the default font`)
				if p.solid then
					local o = o0 + p.u * math.cos(turn) + p.v * math.sin(turn)
					assert(math.abs(o) > Trap.HALF or p.y - p.h / 2 > 9, `{sp.kind}'s {p.n} stands in the lane at {o}`)
				end
			end
		end
		assert(n > 400 and n < 1500, `{n} pieces`)
	end)

	-- Drives the lane at `speed`, seen at uneven moments; returns the time's speed.
	local function drive(speed, o, from, to, feed)
		local m = Trap.timer()
		local got = nil
		local t, s = 0, from or 0
		local k = 0
		while s < (to or Trap.LENGTH) do
			k += 1
			local dt = 0.012 + 0.03 * ((k * 7919) % 13) / 13
			t += dt
			s += speed * dt
			if feed then
				feed(s, o, t)
			end
			local v = Trap.step(m, s, o, t)
			if v then
				assert(not got, "one pass, one time")
				got = v
			end
		end
		return got, t
	end

	test("desertspeed: a run is timed between the gates to a hair, whatever the frame rate", function()
		for _, speed in { 40, 90, 136.5, 172 } do
			local got = drive(speed, 3)
			assert(got and math.abs(got - speed) < 0.01, `{speed} read as {tostring(got)}`)
		end
		assert(not drive(100, Trap.HALF + 3), "round the outside of the gates doesn't count")
		assert(not drive(100, 0, Trap.GATES[1] + 20), "neither does joining between them")
		-- Backwards through both.
		local m = Trap.timer()
		for k = 0, 80 do
			assert(not Trap.step(m, 700 - k * 5, 0, k * 0.05), "the wrong way counted")
		end
		-- A warp between the gates.
		m = Trap.timer()
		Trap.step(m, 440, 0, 0)
		Trap.step(m, 452, 0, 0.1)
		assert(not Trap.step(m, 580, 0, 0.2), "a warp counted")
	end)

	test("desertspeed: only a speed the server saw, that the car can do, counts", function()
		assert(Trap.judge(150, 148, 120) == 150)
		assert(Trap.judge(150, 140, 120) == 150, "the server's own view is a little rough")
		assert(not Trap.judge(170, 120, 120), "made up")
		assert(not Trap.judge(150, nil, 120), "never seen on the lane")
		assert(not Trap.judge(0 / 0, 100, 120) and not Trap.judge("150", 150, 120))
		local slow = Trap.judge(100, 95, 30)
		assert(slow <= CarFeel.tune(30).top * CarFeel.BOOST * 1.011, "faster than the car goes")
		assert(Trap.words(Trap.score(100)) == "150.0")
	end)

	test("desertspeed: the week's top three have the title, until they're beaten or the week ends", function()
		local now, week = 0, "w1"
		local self = Server.new(nil, function()
			return now
		end, function()
			return week
		end)
		local function run(uid, speed)
			now += 40
			drive(speed, 0, 300, nil, function(s, o, t)
				local x, z = Trap.world(s, o)
				self:look(uid, x, z, now + t)
			end)
			return self:run(uid, `P{uid}`, speed, 152, now + (Trap.LENGTH - 300) / speed)
		end
		local e = run(1, 100)
		assert(e and e.beat and e.place == 1 and e.score == 1500, "the first run tops the board")
		assert(not self:run(1, "P1", 100, 152, now + 5), "one pass, one run")
		assert(not run(1, 90).beat, "slower: the best stands")
		run(2, 110)
		run(3, 120)
		assert(self:legend(1) and self:legend(2) and self:legend(3))
		run(4, 130)
		assert(not self:legend(1) and self:legend(4), "beaten, it passes on")
		assert(self.stunts:top()[1].name == "P4")
		week = "w2"
		now += 60
		assert(not self:legend(4) and self.stunts:best(4) == 0, "a new week starts over")
	end)

	test("desertspeed: the title is one of the head titles", function()
		assert(table.find(HeadTitles.ORDER, "SpeedTitle"))
		assert(HeadTitles.clean("SpeedTitle") == "SpeedTitle")
	end)
end
