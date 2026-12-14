--!nocheck
-- Tests for the Daily Spin's day's exact part and paint (shared/WheelPicks): the pick is the same
-- all day for a player, shown and given alike, and drawn with the web's own weights.

local Generous = require("../src/shared/Generous")
local WheelPicks = require("../src/shared/WheelPicks")

local G = "../src/shared/Game/"
local function need(n)
	return require(G .. n)
end

return function(test)
	Generous.apply(need)
	local wheel = need("wheel")
	local crates = need("crates")
	local data = need("data")
	local owned = { skins = {}, modSkins = {} }
	local cars = { { uid = "c1", model = data.CARS[1].id, mods = {} } }

	test("wheel picks: same player and day, same part and paint; another day can differ", function()
		local a = WheelPicks.picks(7, "2026-12-14", 10, cars, owned)
		local b = WheelPicks.picks(7, "2026-12-14", 10, cars, owned)
		assert(a.skin and b.skin and a.skin.skin == b.skin.skin, "same paint")
		if a.part then
			assert(a.part.mod == b.part.mod and a.part.car == b.part.car, "same part")
		end
		local seen = {}
		for d = 1, 28 do
			local p = WheelPicks.picks(7, string.format("2026-12-%02d", d), 10, cars, owned)
			seen[p.skin.skin] = true
		end
		local n = 0
		for _ in seen do
			n += 1
		end
		assert(n > 3, `paints vary by day ({n})`)
	end)

	test("wheel picks: a spin landing on Paint or Part gives the day's pick", function()
		local p = WheelPicks.picks(42, need("store").today(), 10, cars, owned)
		WheelPicks.user = 42
		local gotSkin, gotPart = false, false
		for i = 1, 400 do
			local r = (i - 0.5) / 400
			local spin = wheel.rollWheel(10, cars, owned, function()
				return r
			end)
			if spin.slice == "skin" then
				gotSkin = true
				assert(spin.open.drop.skin == p.skin.skin and spin.open.drop.part == p.skin.part, "paint is the shown one")
			elseif spin.slice == "part" and spin.open.drop.kind == "mod" then
				gotPart = true
				assert(spin.open.drop.mod == p.part.mod and spin.open.drop.car == p.part.car, "part is the shown one")
			end
		end
		WheelPicks.user = nil
		assert(gotSkin, "landed on Paint")
		assert(gotPart or p.part == nil, "landed on Part")
	end)

	test("wheel picks: paints drawn by the web's tier weights", function()
		local pool = crates.crateSkins(crates.crateDef("garage"))
		local want, total = {}, 0
		for _, x in pool do
			want[x.def.tier] = (want[x.def.tier] or 0) + crates.SKIN_WEIGHT[x.def.tier]
			total += crates.SKIN_WEIGHT[x.def.tier]
		end
		local got, N = {}, 4000
		local tierOf = {}
		for _, x in pool do
			tierOf[x.id .. tostring(x.part)] = x.def.tier
		end
		for u = 1, N do
			local s = WheelPicks.picks(u, "2026-12-14", 10, cars, owned).skin
			local t = tierOf[s.skin .. tostring(s.part)]
			got[t] = (got[t] or 0) + 1
		end
		for t, w in want do
			local e = w / total
			local o = (got[t] or 0) / N
			assert(math.abs(o - e) < 0.04, `{t}: {o} vs {e}`)
		end
	end)
end
