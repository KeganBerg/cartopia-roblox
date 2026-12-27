--!nocheck
-- Blackgull (shared/Blackgull, PrisonPlaces): the way there can be driven, the tide keeps its times, and
-- everything on it stands on something.
local G = require("../src/shared/Blackgull")
local P = require("../src/shared/PrisonPlaces")
local Prison = require("../src/shared/Prison")

return function(test)
	test("blackgull: the tide is up and down for as long as its clock says", function()
		local T = G.TIDE
		local up = 0
		for t = 0, T.cycle - 1 do
			local level, open, left = G.tide(t)
			assert(level >= T.low and level <= T.high)
			if open then
				up += 1
				assert(level < G.ROAD_Y, `road under water at {t} but called open`)
				assert(math.abs(left - (T.up - t)) < 1.01, `{t}: {left}`)
			end
		end
		assert(math.abs(up - T.up) <= 1, up)
		assert(select(1, G.tide(T.up + T.turn + 20)) > G.ROAD_Y + G.CAUGHT, "never comes over the road")
		assert(G.LAND_Y > T.high and G.TOP > T.high)
	end)

	test("blackgull: the road out can be crossed on foot-to-car speeds inside one low tide", function()
		-- (The slowest starter car does about 60 studs a second.)
		local long = G.ASHORE - G.AFLOAT
		assert(long / 60 < G.TIDE.up * 0.6, long)
		-- The whole way is smooth enough to drive.
		local last
		for s = 0, G.TUNNEL.len, 5 do
			local x, z = G.at(G.TUNNEL, s)
			local floor, roof = G.bore(x, z)
			if not floor then
				-- (Out on the landing.)
				assert(s > G.TUNNEL.len - 60, `no floor at {s}`)
				break
			end
			assert(not last or math.abs(floor - last) < 5 * 0.46, `step at {s}`)
			assert(not roof or roof - floor > 14)
			last = floor
		end
		last = nil
		for s = 0, G.ROAD.len, 5 do
			local y = G.roadY(s)
			assert(not last or math.abs(y - last) < 5 * 0.32, `road steps at {s}`)
			last = y
		end
	end)

	test("blackgull: its pieces are all there, sized, and nothing's called by a default name", function()
		local total = 0
		for _, s in P.spots() do
			local list = s.make()
			assert(#list > 0, s.kind)
			total += #list
			for _, p in list do
				for _, k in { "u", "y", "v", "w", "h", "d" } do
					assert(type(p[k]) == "number" and p[k] == p[k], `{s.kind} {p.n} {k}`)
				end
				assert(p.w > 0 and p.h > 0 and p.d > 0, `{s.kind} {p.n}`)
				assert(not p.text or not string.find(p.text, "·", 1, true), p.text)
			end
		end
		assert(total < 20000, total)
		for _, f in { P.gateLeaf(1), P.gateLeaf(-1), P.gateChain(), P.gateKey(), P.clockHand(), P.birds(), P.mist() } do
			assert(#f > 0)
		end
	end)

	test("blackgull: the two gate leaves meet in the middle and fill the arch", function()
		for _, side in { -1, 1 } do
			local far = 0
			for _, p in P.gateLeaf(side) do
				far = math.max(far, math.abs(p.u) + p.w / 2)
				assert(p.u * -side >= -0.5, "leaf hangs the wrong way")
			end
			assert(math.abs(far - P.GATE.w / 2) < 0.8, far)
		end
	end)

	test("blackgull: nobody drives in by mistake, and the island's out of the world's way", function()
		assert(G.near(G.X, G.Z) and G.onIsland(G.X, G.Z) and G.reachable(G.X, G.Z))
		assert(not G.near(0, 0) and not G.near(0, -4000))
		-- Back on dry land is dry land.
		local L = P.LANDING
		assert(G.reachable(L.x, L.z) and L.y > G.TIDE.high)
		assert(Prison.fromState({}).gate == false)
	end)
end
