-- Snowcrest Peaks' Eagle Leap (step 4): its hill is smooth and clear all the way down, a faster car
-- flies further, the server counts only jumps it saw, the week's best three wear the title, and
-- everything beside it stands on the snow.
return function(test)
	local Snow = require("../src/shared/Snowcrest")
	local Leap = require("../src/shared/SnowLeap")
	local Site = require("../src/shared/SnowLeapSite")
	local SnowPlaces = require("../src/shared/SnowPlaces")
	local SnowWoods = require("../src/shared/SnowWoods")
	local Places = require("../src/shared/Places")
	local Book = require("../src/shared/ExplorerBook")
	local Server = require("../src/server/SnowLeap")

	-- Every piece of the leap (and the places round it) in the hill's lane.
	local function lanePieces(spots)
		local out = {}
		for _, sp in spots do
			local c, s = math.cos(sp.yaw), math.sin(sp.yaw)
			local s0 = Leap.lane(sp.x, sp.z)
			if s0 > -200 and s0 < Leap.END + 500 then
				for _, p in sp.pieces or sp.make() do
					local x, z = sp.x + p.u * c + p.v * s, sp.z - p.u * s + p.v * c
					local a, o = Leap.lane(x, z)
					table.insert(out, { kind = sp.kind, p = p, x = x, z = z, s = a, o = o, y = sp.y - 0.6 + p.y })
				end
			end
		end
		return out
	end

	test("snowleap: the snow follows the hill's line, with no steps for a car to catch on", function()
		local last = nil
		for s = -40, Leap.END, 4 do
			local x, z = Leap.world(s, 0)
			local h = Snow.sample(x, z).h
			assert(math.abs(h - Leap.bed(s)) < 0.6, `the snow is {h - Leap.bed(s)} off the hill at {s}`)
			assert(not last or math.abs(h - last) < 4 * 0.75, `a step at {s}`)
			last = h
		end
		assert(math.abs(Leap.floor(Leap.LIP) - Leap.bed(Leap.LIP) - Leap.RISE) < 0.1, "the take-off isn't its height")
	end)

	test("snowleap: the deck the cars see is where the cars roll, up to the lip", function()
		local n = 0
		for _, q in lanePieces(Site.spots()) do
			if q.p.n == "LeapDeck" then
				n += 1
				local top = q.y + q.p.h / 2 / math.cos(q.p.rx or 0)
				assert(math.abs(top - Leap.floor(q.s)) < 0.5, `the deck is at {top}, the car at {Leap.floor(q.s)} ({q.s})`)
			end
		end
		assert(n == 6, `{n} pieces of deck`)
	end)

	test("snowleap: faster is further, and every flight comes down on the landing hill", function()
		local last = 0
		for speed = Leap.SLOWEST, 240, 10 do
			local d = Leap.flight(speed)
			assert(d > last, `{speed} flies {d}, no further than {last}`)
			last = d
		end
		assert(Leap.LIP + Leap.limit(200) < Leap.END - 60, "the best car flies past the run-out")
		assert(Leap.limit(20) * Leap.METRES > 40, "a starter car can't reach the first line")
	end)

	test("snowleap: nothing stands in the way of a car, on the snow or in the air", function()
		local spots = Site.spots()
		for _, list in { SnowPlaces.spots(), require("../src/shared/SnowTown").spots("winter"), require("../src/shared/SnowLifts").spots() } do
			for _, sp in list do
				table.insert(spots, sp)
			end
		end
		for _, q in lanePieces(spots) do
			local flat = string.find(q.p.n, "Line$") or q.kind == "leaptakeoff"
			-- (Between the start gate's towers there's the in-run's width.)
			local half = if math.abs(q.s) < 12 then Leap.HALF + 1 else Leap.half(q.s) - 1
			if q.s > -60 and q.s < Leap.END and math.abs(q.o) < half and not flat then
				local under = q.y - math.max(q.p.h, 0) / 2 - Leap.bed(q.s)
				-- (Over the start's line: the gate's own signs and bridge, high enough to drive under.)
				assert(under > 9 and q.kind == "leapgate" and math.abs(q.s) < 12, `a {q.p.n} ({q.kind}) stands in the way at {q.s}, {q.o}, {under} up`)
			end
		end
		-- And no trees near it, or on the way up from the road.
		for u = -1450, -850, 14 do
			for v = 9780, 10980, 14 do
				local past = Leap.near(u, v)
				if past and past < Leap.CLEAR - 10 then
					local x, z = Snow.toWorld(u, v)
					assert(not SnowWoods.clear(x, z, u, v), `trees may grow at {u}, {v}`)
				end
			end
		end
	end)

	test("snowleap: posts reach the snow, and the signs say what to do", function()
		local words = {}
		for _, q in lanePieces(Site.spots()) do
			if q.p.text then
				words[q.p.text] = true
			end
			if q.p.n == "JudgeFoot" or q.p.n == "GateFoot" or q.p.n == "BoardFoot" or q.p.n == "MarkPost" or q.p.n == "WingFoot" or q.p.n == "RoadsideFoot" then
				local g = Snow.sample(q.x, q.z).h
				local low = q.y - (if q.p.rz then q.p.w else q.p.h) / 2
				assert(low < g + 0.2 and low > g - 5, `a {q.p.n} is {low - g} off the snow at {q.s}, {q.o}`)
			end
		end
		for _, w in { "EAGLE LEAP", "BOOST OFF THE EDGE!", "100 M", "JUDGES", "CAR LIFT", "BACK TO THE TOP", "FOLLOW THE BLUE FLAGS", "LONGEST JUMPS THIS WEEK" } do
			assert(words[w], `no "{w}" sign`)
		end
	end)

	test("snowleap: it has its banner and its Explorer's Book page", function()
		for _, q in { { -26, 0 }, { 400, 10 }, { Leap.LIFT_PAD.s, Leap.LIFT_PAD.o } } do
			local x, z = Leap.world(q[1], q[2])
			local at = Places.at(x, z)
			assert(at and at.id == "eagleleap", `its banner at {q[1]} is {at and at.id or "nothing"}`)
		end
		local found = false
		for _, pg in Book.PAGES do
			found = found or pg.id == "place:eagleleap"
		end
		assert(found, "no Explorer's Book page")
	end)

	local function backend()
		local stores = {}
		local function store(name: string)
			stores[name] = stores[name] or {}
			local rows = stores[name]
			return {
				GetAsync = function(_, k)
					return rows[k]
				end,
				SetAsync = function(_, k, v)
					rows[k] = v
				end,
				UpdateAsync = function(_, k, f)
					rows[k] = f(rows[k])
					return rows[k]
				end,
				GetSortedAsync = function(_, _, n)
					local list = {}
					for k, v in rows do
						table.insert(list, { key = k, value = v })
					end
					table.sort(list, function(a, b)
						return a.value > b.value
					end)
					return {
						GetCurrentPage = function()
							return table.move(list, 1, math.min(n, #list), 1, {})
						end,
					}
				end,
			}
		end
		return { ordered = store, plain = store }
	end

	test("snowleap: the server counts a jump it saw, once, and nobody can claim more", function()
		local now = 0
		local srv = Server.new(backend(), function()
			return now
		end, function()
			return "w1"
		end)
		-- A car down the hill at 100 studs/s, seen 20 times a second.
		local function run(uid: number, speed: number)
			local d = Leap.flight(speed)
			for i = 0, 200 do
				local s = 100 + i * speed / 20
				if s > Leap.END then
					break
				end
				local x, z = Leap.world(s, 0)
				local over = if s <= Leap.LIP then Leap.floor(s) + 2 else if s < Leap.LIP + d then Leap.bed(s) + 15 else Leap.bed(s) + 2
				now += 0.05
				srv:look(uid, x, over, z, now)
				if s > Leap.LIP + d + 10 then
					break
				end
			end
			return d
		end
		assert(srv:jump(1, "Ada", 200, 100, now) == nil, "a jump nobody saw counts")
		local d = run(1, 100)
		assert(srv:jump(1, "Ada", d * 2, 100, now) == nil, "twice as far as it flew counts")
		local e = assert(srv:jump(1, "Ada", d, 100, now), "an honest jump doesn't count")
		assert(e.beat and e.score == Leap.score(d), `it scored {e.score}`)
		assert(srv:jump(1, "Ada", d, 100, now) == nil, "one jump counts twice")
		now += 30
		local short = run(1, 60)
		local again = assert(srv:jump(1, "Ada", short, 100, now))
		assert(not again.beat and again.best == e.score, "a shorter jump took the best's place")
		assert(Leap.words(1234) == "123.4", Leap.words(1234))
	end)

	test("snowleap: the car lift is by the run-out, off the hill, and only works there", function()
		local x, z = Leap.world(Leap.LIFT_PAD.s, Leap.LIFT_PAD.o)
		assert(Server.atLift(x, z), "it isn't at the lift")
		assert(not Server.atLift(Leap.world(0, 0)), "it works from the top")
		assert(math.abs(Leap.LIFT_PAD.o) - 11 > Leap.half(Leap.LIFT_PAD.s), "it's on the hill")
	end)
end
