-- shared/DesertFolk: the desert's wildlife is where it should be, on open ground clear of the
-- roads and places (roadrunners just off a road's edge), birds well up, every pose sound.
return function(test)
	local Desert = require("../src/shared/Desert")
	local Landscape = require("../src/shared/Landscape")
	local Folk = require("../src/shared/DesertFolk")

	local function byKind()
		local out = {}
		for _, a in Folk.animals() do
			out[a.kind] = out[a.kind] or {}
			table.insert(out[a.kind], a)
		end
		return out
	end

	test("desertfolk: every kind is out there, in the desert", function()
		local k = byKind()
		assert(#(k.soar or {}) >= 10, "vultures and hawks overhead")
		assert(#(k.dash or {}) >= 4, `roadrunners: {#(k.dash or {})}`)
		assert(#(k.hop or {}) >= 6, `jackrabbits: {#(k.hop or {})}`)
		assert(#(k.bask or {}) >= 5, `lizards: {#(k.bask or {})}`)
		assert(#(k.roll or {}) >= 4, `tumbleweeds: {#(k.roll or {})}`)
		for _, a in Folk.animals() do
			assert(Desert.inside(a.x, a.z), `{a.look} {a.id} outside the desert`)
		end
	end)

	test("desertfolk: the ones on the ground stand on open floor through their whole run", function()
		for _, a in Folk.animals() do
			if a.kind == "soar" then
				continue
			end
			for t = 0, 120, 0.7 do
				local x, y, z, fx, fz, pitch, beat, _roll, show = Folk.pose(a, t)
				assert(x == x and y == y and z == z and fx == fx and pitch == pitch and beat == beat, `{a.look} {a.id} pose NaN at {t}`)
				if show <= 0 then
					continue
				end
				local g = Desert.sample(x, z).h
				local lift = if a.kind == "roll" then (a.size or 1.5) else 0
				assert(y - lift > g - 0.6 and y - lift < g + 1.6, `{a.look} {a.id} at {y - lift} over ground {g} at {t}`)
				local d = Landscape.road(x, z)
				if a.street then
					local u, v = Desert.frame(x, z)
					local G = Desert.PADS.gulch
					assert(math.sqrt((u - G.u) ^ 2 + (v - G.v) ^ 2) < G.r + 10, "the street's tumbleweed stays in town")
					continue
				end
				local min = if a.kind == "dash" then Landscape.SHOULDER + 4 else Landscape.SHOULDER + 2
				assert(d > min, `{a.look} {a.id} on the road ({d}) at {t}`)
				assert(math.abs(fx * fx + fz * fz - 1) < 0.01, `{a.look} facing not a unit`)
			end
		end
	end)

	test("desertfolk: birds wheel well above the ground and clear of the mesas", function()
		for _, a in Folk.animals() do
			if a.kind ~= "soar" then
				continue
			end
			for t = 0, 120, 1.3 do
				local x, y, z = Folk.pose(a, t)
				local g = Desert.sample(x, z).h
				assert(y - g > 30, `{a.look} {a.id} only {y - g} over the ground at {t}`)
			end
		end
	end)

	test("desertfolk: tumbleweeds fade in and out at their runs' ends", function()
		for _, a in Folk.animals() do
			if a.kind == "roll" then
				local _, _, _, _, _, _, _, _, s0 = Folk.pose(a, -a.phase)
				assert(s0 < 0.05, `starts faded ({s0})`)
				local _, _, _, _, _, _, _, _, s1 = Folk.pose(a, -a.phase + a.len / 2 / a.speed)
				assert(s1 == 1, "whole in the middle of its run")
			end
		end
	end)

	test("desertfolk: each animal is properly detailed but light", function()
		for _, look in { "vulture", "hawk", "roadrunner", "jackrabbit", "lizard", "tumbleweed" } do
			local n = #Folk.pieces(look, 1.5)
			assert(n >= 12 and n <= 40, `{look}: {n} pieces`)
		end
	end)
end
