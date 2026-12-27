--!nocheck
-- 1955's 20 vintage postcards (shared/PastCards, server/PastCards): every one stands on something, clear
-- of everything round it; they're only there for whoever's solved the mystery; the prize is paid once.
return function(test)
	local Cards = require("../src/shared/PastCards")
	local Server = require("../src/server/PastCards")
	local Past = require("../src/shared/Past")
	local Town = require("../src/shared/PastTown")
	local Interiors = require("../src/shared/Interiors")

	test("postcards: 20, four to an area, each with a hint and a view of its own", function()
		assert(Cards.TOTAL == 20 and #Cards.AREAS == 5)
		-- Kegan's prize (2026-12-27).
		local P = Cards.PRIZE
		assert(P.coins == 75000 and P.gems == 750 and P.title == nil and P.skin == "seafoam55" and P.skinName == "Seafoam 1955")
		local def = require("../src/shared/Game/data").skinDef(P.skin)
		assert(def and def.unlock and def.unlock.event == "postcards" and def.name == P.skinName, "the Seafoam 1955 paint isn't in the game's paints")
		for _, k in { Cards.key("hats"), Cards.PRIZE_KEY, Cards.PAINT_KEY, Cards.NEEDS } do
			assert(string.match(k, "^[%w_]+%.[%w_]+$"), `{k}: not a side-quest state key`)
		end
		local ids, kinds, n = {}, {}, {}
		for _, c in Cards.LIST do
			assert(not ids[c.id] and not kinds[c.kind], `{c.id}: twice`)
			ids[c.id], kinds[c.kind] = true, true
			assert(table.find(Cards.AREAS, c.area) and Cards.ICONS[c.area], c.area)
			n[c.area] = (n[c.area] or 0) + 1
			assert(#c.hint >= 12 and #c.hint <= 44 and not string.find(c.hint, "·"), `{c.id}: "{c.hint}"`)
			assert(Past.near(c.x, c.z), `{c.id}: not in 1955`)
			for _, o in Cards.LIST do
				assert(o == c or (o.x - c.x) ^ 2 + (o.z - c.z) ^ 2 > 20 ^ 2, `{c.id}: right by {o.id}`)
			end
		end
		for _, a in Cards.AREAS do
			assert(n[a] == 4, `{a}: {n[a]}`)
		end
	end)

	test("postcards: each stands on something, with nothing in its way", function()
		local over, bad = {}, nil
		local function take(kind, sx, sy, sz, yaw, pieces)
			local c, s = math.cos(yaw), math.sin(yaw)
			for _, p in pieces do
				if p.u and p.w and p.h and p.d then
					local x, z = sx + p.u * c + p.v * s, sz - p.u * s + p.v * c
					local w, h, d = p.w, p.h, p.d
					if p.s == "Cylinder" and p.rz then
						w, h = h, w
					elseif p.rx or p.rz then
						local rx, rz = p.rx or 0, p.rz or 0
						h = math.abs(math.cos(rx) * math.cos(rz)) * h + math.abs(math.sin(rx)) * d + math.abs(math.sin(rz)) * w
					end
					local yw = yaw + (p.ry or 0)
					local cy, sy2 = math.cos(yw), math.sin(yw)
					for _, n in Cards.LIST do
						local dx, dz = n.x - x, n.z - z
						local u, v = math.abs(dx * cy - dz * sy2), math.abs(dx * sy2 + dz * cy)
						local lo, hi = sy + p.y - h / 2, sy + p.y + h / 2
						if u < w / 2 and v < d / 2 and hi <= n.y and hi > (over[n.id] or -math.huge) then
							over[n.id] = hi
						end
						-- (A card turns on the spot, 3.3 wide.)
						if u < w / 2 + 1.7 and v < d / 2 + 1.7 and hi > n.y - 1.1 and lo < n.y + 1.4 then
							bad = `{n.id}: in {p.n} ({kind})`
						end
					end
				end
			end
		end
		for _, s in Town.spots() do
			take(s.kind, s.x, s.y - 0.6, s.z, s.yaw, s.make())
		end
		for _, u in Town.units() do
			take(u.kind, u.x, u.y, u.z, u.yaw, Interiors.unit(u.kind, u.w, u.seed))
		end
		assert(not bad, bad)
		for _, n in Cards.LIST do
			local gap = n.y - (over[n.id] or -math.huge)
			assert(gap > 1.3 and gap < 2.3, `{n.id}: {gap} over what's under it`)
		end
	end)

	test("postcards: only once the mystery's solved; the prize once, the paint when it can be given", function()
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
				assert(skin == "seafoam55")
				paints += if ready then 1 else 0
				return ready
			end,
		})
		local first = Cards.LIST[1]
		assert(#server:touch(1, first.x, first.y, first.z) == 0, "not before it's solved")
		sq.state[1][Cards.NEEDS] = 1
		assert(#server:touch(1, first.x + 12, first.y, first.z) == 0, "not from over there")
		local last
		for i, c in Cards.LIST do
			last = server:touch(1, c.x, c.y + 1, c.z)
			assert(last[1].op == "got" and last[1].id == c.id and last[1].n == i)
		end
		assert(#last == 2 and last[2].op == "prize" and paid == 1 and paints == 0)
		ready = true
		server:settle(1)
		server:settle(1)
		assert(paid == 1 and paints == 1)
	end)
end
