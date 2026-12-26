-- Snowcrest Peaks' snow globes (shared/SnowGlobes, server/SnowGlobes): every one stands on
-- something, clear of everything, where a player can walk up to it; Kegan's prize is paid once.
return function(test)
	local Snow = require("../src/shared/Snowcrest")
	local QServer = require("../src/server/SideQuests")
	local Globes = require("../src/shared/SnowGlobes")

	local Grid = require("./snowgrid")
	local around, inside = Grid.around, Grid.inside

	test("snowglobes: 25 on surfaces you can stand on, five to a part of the resort, with hints", function()
		assert(Globes.TOTAL == 25, `{Globes.TOTAL} globes`)
		local seen, perArea = {}, {}
		for _, n in Globes.LIST do
			assert(not seen[n.id], `{n.id}: twice`)
			seen[n.id] = true
			assert(table.find(Globes.AREAS, n.area) and Globes.ICONS[n.area], `{n.id}: no area {n.area}`)
			perArea[n.area] = (perArea[n.area] or 0) + 1
			assert(n.kind == "pine" or n.kind == "cabin" or n.kind == "snowman", `{n.id}: kind {n.kind}`)
			assert(QServer.watched(n.x, n.z), `{n.id}: outside the side quests' watched land`)
			assert(not string.find(n.hint, "·") and #n.hint <= 44 and #n.hint >= 12, `{n.id}: hint "{n.hint}"`)
			-- Standing on something: the highest surface under it sits 1.2-2 under its middle (its foot is
			-- 1.37 under it, and it bobs).
			local ground = Snow.sample(n.x, n.z).h
			local top, who = ground, "the snow"
			assert(top < n.y, `{n.id}: under the ground`)
			for _, b in around(n.x, n.z) do
				if inside(b, n.x, n.z, 0) and b.hi <= n.y and b.hi > top then
					top, who = b.hi, b.n
				end
			end
			local gap = n.y - top
			assert(gap >= 1.2 and gap <= 2.3, `{n.id}: {gap} over {who}`)
			for _, b in around(n.x, n.z) do
				assert(not (b.hi > n.y - 0.9 and b.lo < n.y + 1.2 and inside(b, n.x, n.z, 0.8)), `{n.id}: inside {b.n}`)
			end
			-- Within reach of someone on the ground beside it, or up on something with steps to it.
			assert(top - ground < 5 or n.id == "stand", `{n.id}: {top - ground} up on {who}, no way up`)
			for _, o in Globes.LIST do
				if o ~= n then
					assert(math.sqrt((o.x - n.x) ^ 2 + (o.z - n.z) ^ 2) > 25, `{n.id}: right by {o.id}`)
				end
			end
		end
		for _, a in Globes.AREAS do
			assert(perArea[a] == 5, `{a}: {perArea[a]} globes`)
		end
	end)

	test("snowglobes: Kegan's prize for all 25, paid once, counted from where you walk", function()
		local Server = require("../src/server/SnowGlobes")
		-- Kegan's prize (2026-12-26).
		local P = Globes.PRIZE
		assert(P.coins == 75000 and P.gems == 750 and P.title == "Globe Hunter" and P.skin == "glacierpearl", "the prize changed")
		local def = require("../src/shared/Game/data").skinDef(P.skin)
		assert(def and def.unlock and def.unlock.event == "globes" and def.name == P.skinName, "the Glacier Pearl paint isn't in the game's paints")
		for _, k in { Globes.key("rink"), Globes.PRIZE_KEY, Globes.PAINT_KEY } do
			assert(string.match(k, "^[%w_]+%.[%w_]+$"), `{k}: not a side-quest state key`)
		end
		local sq = QServer.new(nil, function()
			return true
		end)
		local paid, titles, skins = 0, 0, 0
		local server = Server.new({
			sideQuests = sq,
			pay = function(_uid, coins, gems)
				assert(coins == 75000 and gems == 750)
				paid += 1
				return true
			end,
			giveTitle = function(_uid, t)
				assert(t == "Globe Hunter")
				titles += 1
				return true
			end,
			grantSkin = function(_uid, skin)
				assert(skin == "glacierpearl")
				skins += 1
				return true
			end,
		})
		sq:load(7)
		local prizes = 0
		for i, n in Globes.LIST do
			local ev = server:touch(7, n.x, n.y + 1.4, n.z)
			assert(ev[1] and ev[1].op == "got" and ev[1].id == n.id and ev[1].n == i, `{n.id}: not found`)
			for _, e in ev do
				if e.op == "prize" then
					prizes += 1
				end
			end
			assert(#server:touch(7, n.x, n.y, n.z) == 0, `{n.id}: found twice`)
		end
		assert(prizes == 1 and paid == 1 and titles == 1 and skins == 1, `{prizes} cards, {paid} paid, {titles} titles, {skins} paints`)
	end)
end
