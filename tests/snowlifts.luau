-- shared/SnowLifts and shared/SnowSlopes: the resort's chairlift and gondola, their stations, and
-- what stands along the ski runs.
return function(test)
	local Snow = require("../src/shared/Snowcrest")
	local Runs = require("../src/shared/SnowRuns")
	local Lifts = require("../src/shared/SnowLifts")
	local Slopes = require("../src/shared/SnowSlopes")
	local SINK = 0.6
	-- What's meant to be on a run: skied through, over or between.
	local ON_RUN = { slalomgate = true, startgate = true, startline = true, finish = true, kicker = true, carpet = true }

	local function world(sp, p)
		local c, s = math.cos(sp.yaw), math.sin(sp.yaw)
		return sp.x + p.u * c + p.v * s, sp.y - SINK + p.y, sp.z - p.u * s + p.v * c
	end

	test("snowlifts: the cable hangs clear of the snow under every chair and cabin", function()
		for _, l in Lifts.LIST do
			local g = Lifts.shape(l.key)
			local need = if l.key == "chair" then 24 else 27
			for s = 100, g.len - 60, 6 do
				for _, w in { -l.gauge, l.gauge } do
					local x, z = Lifts.toWorld(l.key, s, w)
					local clear = Lifts.cable(l.key, s) - Snow.sample(x, z).h
					assert(clear > need - 3, `{l.key}'s cable is only {clear} over the snow at {s}`)
				end
			end
		end
	end)

	test("snowlifts: chairs come round evenly, face the way they go and never jump", function()
		for _, l in Lifts.LIST do
			local g = Lifts.shape(l.key)
			assert(g.cars > 10 and g.cars < 60, `{l.key} has {g.cars} cars`)
			for _, k in { 1, 7 } do
				local lx, ly, lz
				for i = 0, math.ceil(g.round * 4) do
					local x, y, z, yaw = Lifts.car(l.key, k, 1000 + i / 4)
					if lx then
						local d = math.sqrt((x - lx) ^ 2 + (y - ly) ^ 2 + (z - lz) ^ 2)
						assert(d < l.speed / 4 * 1.95 + 0.5, `{l.key} car {k} jumps {d}`)
						local flat = math.sqrt((x - lx) ^ 2 + (z - lz) ^ 2)
						if flat > 0.4 then
							assert(((x - lx) * math.sin(yaw) + (z - lz) * math.cos(yaw)) / flat > 0.9, `{l.key} car {k} slides sideways at {i / 4}`)
						end
					end
					lx, ly, lz = x, y, z
				end
			end
		end
	end)

	test("snowlifts: there's always a chair along soon, it's where you stand to board, and rides take their time", function()
		for _, l in Lifts.LIST do
			local g = Lifts.shape(l.key)
			for _, at in { "bottom", "top" } do
				for now = 5000, 5040, 7 do
					local k, wait = Lifts.nextCar(l.key, at, now)
					assert(wait >= 0 and wait <= g.gap + 0.01, `{wait} s for a {l.key} at the {at}`)
					local x, y, z = Lifts.car(l.key, k, now + wait)
					local s, w = Lifts.stand(l.key, at)
					local sx, sz = Lifts.toWorld(l.key, s, w)
					local d = math.sqrt((x - sx) ^ 2 + (z - sz) ^ 2)
					assert(d < 9, `the {l.key} at the {at} comes {d} from where you stand`)
					local seat = y - l.hang - Lifts.floor(l.key, at)
					assert(seat > -0.6 and seat < 4, `the {l.key}'s seat is {seat} over the {at} platform`)
				end
				local ride = Lifts.ride(l.key, at)
				print(string.format("    %s from the %s: %.0f s, %d cars", l.key, at, ride, g.cars))
				assert(ride > 25 and ride < 90, `the {l.key} from the {at} takes {ride} s`)
			end
		end
	end)

	test("snowlifts: nothing solid stands on a ski run, and everything's inside the resort", function()
		for _, list in { Lifts.spots(), Slopes.spots() } do
			for _, sp in list do
				local pieces = sp.make()
				assert(#pieces > 0, sp.kind)
				if not ON_RUN[sp.kind] then
					for _, p in pieces do
						if p.solid then
							local x, y, z = world(sp, p)
							local u, v = Snow.frame(x, z)
							local d, _, key, s = Runs.near(u, v)
							local over = y - math.max(p.h, p.w) / 2 - Snow.sample(x, z).h
							if d and d < 2 and over < 12 and s > 16 and s < Runs.line(key).len - 30 then
								error(`{sp.kind}'s {p.n} is on {key} {math.round(s)} down, at {math.round(u)},{math.round(v)}`)
							end
						end
					end
				end
				assert(Snow.reachable(sp.x, sp.z), `{sp.kind} is outside the resort`)
			end
		end
	end)

	test("snowlifts: no lift station, tower or slope piece runs into another place", function()
		local boxes = {}
		for _, list in { Lifts.spots(), Slopes.spots(), require("../src/shared/SnowPlaces").spots(), require("../src/shared/SnowTown").spots("winter") } do
			for i, sp in list do
				for _, p in sp.pieces or sp.make() do
					if p.solid and p.h > 2 and not ON_RUN[sp.kind] then
						local x, y, z = world(sp, p)
						table.insert(boxes, { key = `{sp.kind}{sp.x}`, kind = sp.kind, n = p.n, x = x, y = y, z = z, h = p.h, r = math.min(math.max(p.w, p.d), 3) / 2 })
					end
				end
			end
		end
		local cells = {}
		for _, b in boxes do
			local k = `{b.x // 8},{b.z // 8}`
			for _, o in cells[k] or {} do
				if o.key ~= b.key and (o.x - b.x) ^ 2 + (o.z - b.z) ^ 2 < (o.r + b.r) ^ 2 * 0.6 and math.abs(o.y - b.y) < (o.h + b.h) / 2 - 0.5 then
					error(`{b.kind}'s {b.n} is in {o.kind}'s {o.n} at {math.round(b.x)},{math.round(b.z)}`)
				end
			end
			cells[k] = cells[k] or {}
			table.insert(cells[k], b)
		end
	end)

	test("snowlifts: skis are lent out by every lift and at the top of every run", function()
		local have = {}
		for _, r in Slopes.racks do
			have[r[1]] = true
			assert(math.abs(r[2].y - Snow.sample(r[2].x, r[2].z).h) < 1.5, `the {r[1]} rack floats`)
		end
		for _, k in { "chair", "gondola", "carpet", "bunny", "edelweiss", "devil" } do
			assert(have[k], `no rack at {k}`)
		end
	end)
end
