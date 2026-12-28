--!nocheck
-- Blackgull's 15 stashes (shared/PrisonStashes, server/PrisonStashes): one in each place, every one
-- standing on something and clear of everything round it, and the prize paid once.
return function(test)
	local S = require("../src/shared/PrisonStashes")
	local Server = require("../src/server/PrisonStashes")
	local Places = require("../src/shared/PrisonPlaces")
	local Deep = require("../src/shared/PrisonDeep")
	local Gull = require("../src/shared/Blackgull")

	test("stashes: 15, each with a hint, a model and a place of its own, and Kegan's prize", function()
		assert(#S.LIST == 15 and S.TOTAL == 15)
		local P = S.PRIZE
		assert(P.coins == 75000 and P.gems == 750 and P.title == nil and P.skin == "jailbird" and P.skinName == "Jailbird Stripes")
		local def = require("../src/shared/Game/data").skinDef(P.skin)
		assert(def and def.unlock and def.unlock.event == "stashes" and def.name == P.skinName, "the Jailbird Stripes paint isn't in the game's paints")
		local ids = {}
		for _, s in S.LIST do
			assert(not ids[s.id], `{s.id}: twice`)
			ids[s.id] = true
			assert(table.find(S.AREAS, s.area) and S.ICONS[s.area], s.area)
			assert(#s.hint >= 12 and #s.hint <= 52 and not string.find(s.hint, "·"), `{s.id}: "{s.hint}"`)
			assert(#S.pieces(s.kind) > 2, `{s.id}: no model`)
			for _, o in S.LIST do
				assert(o == s or (o.x - s.x) ^ 2 + (o.z - s.z) ^ 2 > 20 ^ 2 or math.abs(o.y - s.y) > 40, `{s.id}: right by {o.id}`)
			end
		end
	end)

	test("stashes: each stands on something, with nothing in its way", function()
		local all = {}
		for _, s in Places.spots() do
			for _, p in s.make() do
				table.insert(all, { s.x + p.u, p.y, s.z + p.v, p })
			end
		end
		for id, make in Deep.PIECES do
			local r = Deep.ROOMS[id]
			for _, p in make() do
				table.insert(all, { r.x + p.u, r.y + p.y, r.z + p.v, p })
			end
		end
		-- Whether a point's inside a turned box, grown by m.
		local function hit(q, x, y, z, m)
			local p = q[4]
			local ry, rz, rx = p.ry or 0, p.rz or 0, p.rx or 0
			local c1, s1, c2, s2, c3, s3 = math.cos(ry), math.sin(ry), math.cos(rz), math.sin(rz), math.cos(rx), math.sin(rx)
			local dx, dy, dz = x - q[1], y - q[2], z - q[3]
			local function out(a, b, c, half)
				return math.abs(a * dx + b * dy + c * dz) < half + m
			end
			return out(c1 * c2, s2, -s1 * c2, p.w / 2) and out(-c1 * s2 * c3 + s1 * s3, c2 * c3, s1 * s2 * c3 + c1 * s3, p.h / 2) and out(c1 * s2 * s3 + s1 * c3, -c2 * s3, -s1 * s2 * s3 + c1 * c3, p.d / 2)
		end
		for _, s in S.LIST do
			local over = s.y - 2.9 <= Gull.sample(s.x, s.z).h + 0.1 and s.y > Gull.sample(s.x, s.z).h
			for _, q in all do
				if math.abs(q[1] - s.x) < 130 and math.abs(q[3] - s.z) < 130 then
					assert(q[4].solid ~= true or not hit(q, s.x, s.y, s.z, 1.3), `{s.id}: in {q[4].n}`)
					over = over or (q[4].solid and hit(q, s.x, s.y - 2.9, s.z, 0.1))
				end
			end
			assert(over, `{s.id}: over nothing`)
		end
	end)

	test("stashes: found where they are, the prize once, the paint when it can be given", function()
		local sq = { loaded = { [1] = true }, state = { [1] = {} } }
		function sq:mark(uid, key, value)
			if (self.state[uid][key] or -math.huge) >= value then
				return false
			end
			self.state[uid][key] = value
			return true
		end
		local paid, paints, ready = 0, 0, false
		local server = Server.new({
			sideQuests = sq,
			pay = function(_, coins, gems)
				assert(coins == 75000 and gems == 750)
				paid += 1
				return true
			end,
			giveTitle = function()
				error("no title with these")
			end,
			grantSkin = function(_, skin)
				assert(skin == "jailbird")
				paints += if ready then 1 else 0
				return ready
			end,
		})
		local first = S.LIST[1]
		assert(#server:touch(1, first.x + 14, first.y, first.z) == 0, "not from over there")
		local last
		for i, c in S.LIST do
			last = server:touch(1, c.x, c.y + 1, c.z)
			assert(last[1] and last[1].op == "got" and last[1].id == c.id and last[1].n == i, c.id)
		end
		assert(#last == 2 and last[2].op == "prize" and paid == 1 and paints == 0)
		ready = true
		server:settle(1)
		server:settle(1)
		assert(paid == 1 and paints == 1)
	end)
end
