--!nocheck
-- Rally HQ (desert step 3): level ground, clear of the roads and the rally's track, both bays open
-- to drive into, the plinth big enough for the prize car, everything in the game's own lettering.
return function(test)
	local Desert = require("../src/shared/Desert")
	local Landscape = require("../src/shared/Landscape")
	local Rally = require("../src/shared/DesertRally")
	local HQ = require("../src/shared/DesertHQ")

	test("deserthq: it stands on level ground off the roads and the track", function()
		for a = -36, 36, 6 do
			for b = -HQ.D / 2 - 20, HQ.D / 2 + 4, 5 do
				local x, y, z = HQ.world(a, 0, b)
				local g = Desert.sample(x, z)
				assert(g.h < y - 0.02 and g.h > y - 1.45, `the ground is {g.h} under a floor at {y} ({a}, {b})`)
				assert(g.road > Landscape.SHOULDER, "on the road")
				local u, v = Desert.frame(x, z)
				assert(Desert.track(u, v) > Desert.TRACK_HALF + 2, `on the rally track at {a}, {b}`)
			end
		end
		for _, sp in Rally.spots() do
			local u, v = Desert.frame(sp.x, sp.z)
			assert(math.abs(u - HQ.U) > HQ.W / 2 + 4 or v < HQ.V - HQ.D / 2 - 22 or v > HQ.V + HQ.D / 2 + 4, `{sp.kind} stands on it`)
		end
	end)

	test("deserthq: both bays are open, the prize's plinth is clear, no default lettering", function()
		local pieces = HQ.spots()[1].make()
		assert(#pieces > 350 and #pieces < 900, `{#pieces} pieces`)
		local P = HQ.PLINTH
		for _, p in pieces do
			assert(not p.text or p.font == "LuckiestGuy", `{p.n} in the default font`)
			local bottom = p.y - p.h / 2
			if p.solid and p.v < -8 and p.v > -HQ.D / 2 - 6 and bottom < 11 and p.y + p.h / 2 > 0.3 then
				for _, a in { -15, 15 } do
					assert(math.abs(p.u - a) + 0.01 > p.w / 2 + 9.5 or p.h < 0.5, `{p.n} stands in a bay's door`)
				end
			end
			if p.solid and p.n ~= "Plinth" and p.n ~= "HqSlab" and bottom < 8 then
				local du = math.max(math.abs(p.u - P.a) - p.w / 2, 0)
				local dv = math.max(math.abs(p.v - P.b) - p.d / 2, 0)
				assert(math.sqrt(du * du + dv * dv) > 9.4, `{p.n} is in the prize car's way`)
			end
		end
	end)

	test("deserthq: the prize board names the car the rally gives", function()
		local named = false
		for _, p in HQ.spots()[1].make() do
			if p.text and string.find(p.text, string.upper(Rally.ALL_GOLD.carName), 1, true) then
				named = true
			end
		end
		assert(named)
	end)
end
