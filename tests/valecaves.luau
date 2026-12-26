-- The Comet Vault's rooms under the mountain (shared/ValeCaves, shared/ValeWing).
return function(test)
	local Caves = require("../src/shared/ValeCaves")
	local Wing = require("../src/shared/ValeWing")
	local Snow = require("../src/shared/Snowcrest")
	local CarFeel = require("../src/shared/CarFeel")
	local Ice = require("../src/shared/Ice")

	test("vale caves: every room is hollow ground's own: under the mountain's crust, clear of the others", function()
		local ids = {}
		for id, r in Caves.ROOMS do
			table.insert(ids, id)
			assert(r.y + r.low > -400, `{id} is where Roblox destroys things`)
			for i = -4, 4 do
				for j = 0, 8 do
					local x, z = r.x + r.half * i / 4, r.z + r.z0 + (r.z1 - r.z0) * j / 8
					local top = if id == "tunnel" then r.y + 106 else r.y + r.high
					assert(Snow.sample(x, z).h - 12 > top, `{id} comes up through the ground at {x}, {z}: {Snow.sample(x, z).h}`)
				end
			end
		end
		for _, a in ids do
			for _, b in ids do
				local p, q = Caves.ROOMS[a], Caves.ROOMS[b]
				-- (The tunnel's box holds the vault's: it runs out of its side.)
				if a < b and not (a == "tunnel" and b == "vault") and not (a == "crev" and b == "tunnel") then
					local clear = math.abs(p.x - q.x) > p.half + q.half or p.z + p.z0 > q.z + q.z1 or q.z + q.z0 > p.z + p.z1 or p.y + p.low > q.y + q.high or q.y + q.low > p.y + p.high
					assert(clear, `{a} and {b} overlap`)
				end
			end
		end
	end)

	test("vale caves: where you arrive in each room is in that room, on its floor", function()
		for id, at in { steam = Caves.STEAM_IN, ball = Wing.BALL_IN, cellar = Wing.CELLAR_IN, crev = Caves.CREV_IN, vault = Caves.VAULT_IN } do
			assert(Caves.where(at.x, at.y, at.z) == id, `{id}: {Caves.where(at.x, at.y, at.z)}`)
			local u, y, v = Caves.into(id, at.x, at.y, at.z)
			local found = false
			for _, p in Caves.pieces(id) do
				-- (Something solid right under their feet, nothing solid through them.)
				if p.solid and math.abs(p.rx or 0) < 0.05 then
					local w, h, d = p.w, p.h, p.d
					if p.s == "Cylinder" and math.abs(p.rz or 0) > 1.5 then
						w, h = h, w
					end
					if math.abs(u - p.u) < w / 2 and math.abs(v - p.v) < d / 2 then
						local top = p.y + h / 2
						if top <= y - 1.5 and top > y - 4.5 then
							found = true
						end
						assert(top <= y - 1.5 or p.y - h / 2 > y + 2.5, `{id}: {p.n} stands where you arrive`)
					end
				end
			end
			assert(found, `{id}: no floor where you arrive`)
		end
	end)

	test("vale caves: a walker can time the steam and reach the pin unscalded; running straight through can't", function()
		local r = Caves.ROOMS.steam
		local function go(patient, t0)
			local v, t = 12, t0
			while v < 108 do
				local safe = true
				if patient then
					-- (Waits short of a row until it's just stopped blowing.)
					for k, q in Caves.VENTS do
						if v < q.z - Caves.VENT_HALF and v > q.z - Caves.VENT_HALF - 1.5 then
							for s = 0, 8 do
								if (Caves.vent(k, t + s * 0.1)) > 0 then
									safe = false
								end
							end
						end
					end
				end
				t += 1 / 30
				if safe then
					v += 16 / 30
				end
				if Caves.scalded(r.x, r.y + 3, r.z + v, t) then
					return false, t - t0
				end
				if t - t0 > 60 then
					return false, t - t0
				end
			end
			return true, t - t0
		end
		local lucky = 0
		for k = 0, 24 do
			local ok, took = go(true, k * 0.2)
			assert(ok and took < 30, `start {k}: {ok} after {took}`)
			lucky += if go(false, k * 0.2) then 1 else 0
		end
		assert(lucky <= 5, `{lucky} of 25 blind runs get through`)
		assert(Caves.scalded(r.x + 12, r.y - 1, r.z + 50, 0), "the pools don't scald")
		local p = Caves.STEAM_PIN
		for k = 0, 20 do
			assert(not Caves.scalded(p.x, p.y, p.z, k * 0.25))
		end
	end)

	test("vale caves: the crevasses are 14 jumps, 3 checkpoints, 2 cracking slabs, 1 bridge in the wind, all clearable", function()
		local JUMP_V, GRAV, WALK = 50, 196.2, 16
		local jumps, kinds = 0, {}
		for i, h in Caves.COURSE do
			kinds[h.kind] = (kinds[h.kind] or 0) + 1
			if i > 1 then
				local a = Caves.COURSE[i - 1]
				local gz = (h.z - h.d / 2) - (a.z + a.d / 2)
				if gz > 0.5 then
					jumps += 1
					-- (The nearest edges, sideways too.)
					local gx = math.max(0, math.abs(h.x - a.x) - (h.w + a.w) / 2)
					local gap, up = math.sqrt(gz * gz + gx * gx), h.y - a.y
					local t = (JUMP_V + math.sqrt(JUMP_V * JUMP_V - 2 * GRAV * up)) / GRAV
					assert(gap < WALK * t - 1, `jump {jumps}: {gap} studs, {up} up, a walk clears {WALK * t}`)
				else
					assert(math.abs(h.y - a.y) < 1, "the wind's bridge isn't level with the checkpoint")
				end
			end
			assert(Caves.standing(h.x, h.y + 3, h.z) == i)
			assert(not Caves.fell(h.x, h.y + 3, h.z) and Caves.fell(h.x, h.y - 20, h.z), `hop {i}`)
		end
		assert(jumps == 14 and kinds.check == 3 and kinds.crack == 2 and kinds.wind == 1, `{jumps} jumps`)
		for n = 0, 3 do
			local b = Caves.backTo(n)
			assert(Caves.standing(b.x, b.y, b.z), `checkpoint {n} isn't on the way`)
		end
		local e = Caves.COURSE[#Caves.COURSE]
		assert(math.abs(Caves.CREV_OUT.z - e.z) < e.d / 2 + 2)
	end)

	test("vale caves: the tunnel climbs without crossing itself, wide enough past every fall, and the Comet makes it with seconds to spare", function()
		local P = Caves.PATH
		for i = 1, #P do
			for j = i + 8, #P do
				local d = math.sqrt((P[i].x - P[j].x) ^ 2 + (P[i].z - P[j].z) ^ 2)
				assert(d > Caves.TUNNEL_HALF * 2 + 12, `steps {i} and {j} are {d} apart`)
			end
			assert(Caves.where(P[i].x, P[i].y + 3, P[i].z) ~= nil, `step {i} is outside its room`)
			assert(Caves.stepAt(P[i].x, P[i].y + 2, P[i].z) == i)
			if i > 1 then
				assert(P[i].y - P[i - 1].y < 1.2, "too steep")
			end
		end
		for k, f in Caves.FALLS do
			local clear = Caves.TUNNEL_HALF + math.abs(f.side) - f.size / 2
			assert(clear > 14, `fall {k} leaves {clear}`)
		end
		-- A driver of the Comet (PI 141) steering for the clear line, on ice, braking for the bends.
		local tune = CarFeel.tune(141)
		local s, v, t = 0, 0, 0
		while s < Caves.TUNNEL_LENGTH do
			local p = P[math.min(#P, math.floor(s / 10) + 1)]
			local ahead = P[math.min(#P, math.floor((s + v * 0.7) / 10) + 1)]
			local bend = math.max(math.abs(p.bend), math.abs(ahead.bend))
			-- (The turn it can hold: its steering's rate, cut by the ice, a careful driver's half.)
			local top = tune.top
			if bend > 0.002 then
				local hold = 8
				for q = 8, tune.top do
					if CarFeel.turnRate(q) * Ice.turn(Ice.ICE) * 0.5 >= q * bend then
						hold = q
					end
				end
				top = hold
			end
			local dt = 1 / 30
			v = if v < top then math.min(top, v + tune.accel * Ice.pull(Ice.ICE) * dt) else math.max(top, v - 40 * dt)
			s += v * dt
			t += dt
			assert(t < 200)
		end
		print(string.format("  the tunnel: %d studs, a careful driver takes %.1f s", Caves.TUNNEL_LENGTH, t))
		assert(t < Caves.ESCAPE_TIME - 6 and t > 25, `a careful run takes {t}`)
	end)

	test("vale caves: the pages say what Vale wrote, no dot separators anywhere", function()
		for _, id in { "steam", "ball", "cellar", "crev", "vault" } do
			for _, p in Caves.pieces(id) do
				assert(not p.text or not string.find(p.text, "·"), p.text)
				assert(p.w > 0 and p.h > 0 and p.d > 0, `{id}: {p.n}`)
			end
		end
	end)

	-- (Studio, 2026-12-26: on the bends the outside walls were too short and the void showed.)
	test("vale caves: the tunnel's walls close up all along, bends too", function()
		local walls = { [-1] = {}, [1] = {} } :: any
		for _, p in Caves.pieces("tunnel") do
			if p.n == "TunnelWall" then
				table.insert(walls[if p.rz > 0 then 1 else -1], p)
			end
		end
		for e, list in walls do
			assert(#list == #Caves.PATH, `{#list} walls`)
			for i = 2, #list do
				local a, b = list[i - 1], list[i]
				local d = math.sqrt((a.u - b.u) ^ 2 + (a.v - b.v) ^ 2)
				assert((a.d + b.d) / 2 > d + 0.5, `a gap in wall {e} at step {i}: {(a.d + b.d) / 2} over {d}`)
			end
		end
	end)
	test("vale caves: the Comet comes out of the snout facing away from it", function()
		local P = require("../src/shared/ValePlaces")
		local dx, dz = P.SNOUT_OUT.x - P.SNOUT.x, P.SNOUT_OUT.z - P.SNOUT.z
		-- (A character turned yaw faces (-sin, -cos).)
		assert(-math.sin(P.SNOUT_YAW) * dx - math.cos(P.SNOUT_YAW) * dz > 15, "faces the arch")
	end)
end
