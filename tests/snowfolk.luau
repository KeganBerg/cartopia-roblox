-- shared/SnowFolk: Snowcrest Peaks' people and chimney smoke.
return function(test)
	local Snow = require("../src/shared/Snowcrest")
	local SnowFolk = require("../src/shared/SnowFolk")
	local SnowPlaces = require("../src/shared/SnowPlaces")
	local SnowTown = require("../src/shared/SnowTown")
	local PlaceSounds = require("../src/shared/PlaceSounds")

	-- Every piece near someone, in the world: turned to stand on its own axes (lx, lz half sizes).
	local cached = nil
	local function pieces()
		if cached then
			return cached
		end
		local o = {}
		for _, list in { SnowTown.spots("winter"), SnowPlaces.spots(), require("../src/shared/SnowLake").spots(), require("../src/shared/SnowLeapSite").spots() } do
			for _, sp in list do
				local c, s = math.cos(sp.yaw), math.sin(sp.yaw)
				for _, p in sp.pieces or sp.make() do
					local x, z = sp.x + p.u * c + p.v * s, sp.z - p.u * s + p.v * c
					local up = p.rz and math.abs(math.abs(p.rz) - math.pi / 2) < 0.05
					local w, h = if up then p.h else p.w, if up then p.w else p.h
					local y = sp.y - 0.6 + p.y
					-- (A leaning one: as tall and wide as it could be.)
					local lean = (p.rz and not up and p.rz ~= 0) or (p.rx and p.rx ~= 0)
					table.insert(o, { n = p.n, kind = sp.kind, x = x, z = z, yaw = sp.yaw + (p.ry or 0), hw = w / 2, hd = p.d / 2, bottom = y - h / 2, top = y + h / 2, round = p.s == "Ball" or up, lean = lean })
				end
			end
		end
		cached = o
		return o
	end
	local function gap(p, x, z)
		local dx, dz = x - p.x, z - p.z
		if p.round then
			return math.sqrt(dx * dx + dz * dz) - math.max(p.hw, p.hd)
		end
		local c, s = math.cos(p.yaw), math.sin(p.yaw)
		local a, b = math.abs(dx * c - dz * s) - p.hw, math.abs(dx * s + dz * c) - p.hd
		return math.sqrt(math.max(a, 0) ^ 2 + math.max(b, 0) ^ 2) + math.min(math.max(a, b), 0)
	end
	-- The floor under (x, z) at about y: the highest thing no more than a step over it, or the snow.
	local function floorAt(x, z, y, near, leaning)
		local best = Snow.sample(x, z).h
		for _, p in near do
			if (leaning or not p.lean) and p.top <= y + 0.6 and p.top > best and gap(p, x, z) <= 0.05 then
				best = p.top
			end
		end
		return best
	end

	test("snowfolk: everyone stands or sits on something and nobody walks through anything", function()
		local all = pieces()
		local bad = {}
		for _, o in SnowFolk.people() do
			local loop = o.loop
			local n = if loop then math.ceil(loop.len / 3) else 1
			local cx, _, cz = SnowFolk.at(o, 0)
			local reach = if loop then loop.len / 2 + 20 else 20
			local near = {}
			for _, p in all do
				if math.sqrt((p.x - cx) ^ 2 + (p.z - cz) ^ 2) - math.max(p.hw, p.hd) < reach then
					table.insert(near, p)
				end
			end
			for k = 0, n - 1 do
				local x, y, z = SnowFolk.at(o, if loop then k * 3 / math.abs(o.speed) else 0)
				local f = floorAt(x, z, y, near, o.kind == "sit")
				local slack = if o.kind == "sit" or o.kind == "fish" then 0.35 elseif o.kind == "soak" then 1.4 else 0.12
				if math.abs(f - y) > slack then
					local u, v = Snow.frame(x, z)
					table.insert(bad, `{o.kind} {o.id} at {math.round(u)},{math.round(v)}: {string.format("%.2f", y)} over {string.format("%.2f", f)}`)
					break
				end
				if o.kind == "walk" or o.kind == "skate" or o.kind == "stand" then
					for _, p in near do
						if p.top > y + 0.5 and p.bottom < y + 5.4 and gap(p, x, z) < 0.9 then
							local u, v = Snow.frame(x, z)
							table.insert(bad, `{o.kind} {o.id} at {math.round(u)},{math.round(v)} is in {p.kind}'s {p.n}`)
							k = n
							break
						end
					end
				end
			end
		end
		assert(#bad == 0, `{#bad}: {table.concat(bad, "; ", 1, math.min(#bad, 12))}`)
	end)

	test("snowfolk: they move at a steady pace and turn smoothly", function()
		for _, o in SnowFolk.people() do
			if o.loop then
				local dt = 1 / 30
				local x0, _, z0, y0 = SnowFolk.at(o, 0)
				for k = 1, math.ceil(o.loop.len / math.abs(o.speed) / dt) + 2 do
					local x, _, z, yaw = SnowFolk.at(o, k * dt)
					local d = math.sqrt((x - x0) ^ 2 + (z - z0) ^ 2) / dt
					assert(d < math.abs(o.speed) * 1.6 and d > math.abs(o.speed) * 0.4, `{o.kind} {o.id} at {d} studs/s`)
					local turn = math.abs((yaw - y0 + math.pi) % (2 * math.pi) - math.pi)
					assert(turn < 0.25, `{o.kind} {o.id} turned {turn} in a frame`)
					x0, z0, y0 = x, z, yaw
				end
			end
		end
	end)

	test("snowfolk: skaters keep to the ice and never run into each other", function()
		local R = SnowTown.RINK
		local on = {}
		for _, o in SnowFolk.people() do
			if o.kind == "skate" then
				table.insert(on, o)
			end
		end
		assert(#on >= 6)
		for t = 0, 240, 0.5 do
			local at = {}
			for _, o in on do
				local x, _, z = SnowFolk.at(o, t)
				local u, v = Snow.frame(x, z)
				local a, b = u - Snow.VILLAGE.u - R.a, v - Snow.VILLAGE.v - R.b
				local over = math.max(math.abs(a) - (R.len - R.wid) / 2, 0)
				assert(math.sqrt(over * over + b * b) < R.wid / 2 - 2, "a skater in the boards")
				for _, q in at do
					assert(math.sqrt((q[1] - x) ^ 2 + (q[2] - z) ^ 2) > 3, "two skaters in one place")
				end
				table.insert(at, { x, z })
			end
		end
	end)

	test("snowfolk: every chimney's smoke comes out of its pot, and the steam off the water", function()
		local pots = {}
		for _, p in pieces() do
			if p.n == "ChimneyPot" or p.n == "HutPipeCap" then
				table.insert(pots, p)
			end
		end
		for i, c in SnowFolk.chimneys() do
			local best = math.huge
			for _, p in pots do
				best = math.min(best, math.sqrt((p.x - c[1]) ^ 2 + (p.z - c[3]) ^ 2 + (p.top - c[2]) ^ 2))
			end
			assert(best < 0.4, `chimney {i} smokes {best} studs off its pot`)
		end
		assert(#SnowPlaces.steam() == #SnowPlaces.POOLS + 1)
	end)

	test("snowfolk: the wind is softer than the desert's", function()
		assert(PlaceSounds.BEDS.snowWind.target < PlaceSounds.BEDS.desertWind.target)
	end)
end
