--!nocheck
-- Tests for the secret sewer under Velora (shared/Sewer, shared/RatJoe) and its Side Quest
-- "Down the Drain" (shared/SideQuests): the maze joins up, the valves and ladders sit at dead ends,
-- the manholes are on sidewalks, the quest's spots only count at the right height, and the boss
-- gets harder as Kegan picked.

local Sewer = require("../src/shared/Sewer")
local RatJoe = require("../src/shared/RatJoe")
local Metro = require("../src/shared/Metro")
local Quests = require("../src/shared/SideQuests")
local Server = require("../src/server/SideQuests")

local BoneShapes = require("../src/shared/BoneShapes")
local CaveShapes = require("../src/shared/CaveShapes")

local SHAPES = { Block = true, Cylinder = true, Ball = true, Egg = true, Wedge = true, Mesh = true }

local function pieces(list, what)
	for k, p in list do
		assert(SHAPES[p.s or "Block"], `{what} {k}: shape {p.s}`)
		-- (A modelled bone names one of shared/BoneShapes' models, client/BoneMeshes.)
		assert(p.s ~= "Mesh" or BoneShapes.SHAPES[p.mesh or ""] or CaveShapes.SHAPES[p.mesh or ""], `{what} {k}: no model {p.mesh}`)
		for _, f in { "x", "y", "z", "w", "h", "d" } do
			assert(type(p[f]) == "number" and p[f] == p[f], `{what} {k} ({p.n}): {f} = {p[f]}`)
		end
		assert(p.w > 0 and p.h > 0 and p.d > 0, `{what} {k} ({p.n}): size {p.w} {p.h} {p.d}`)
		assert(type(p.c) == "string" and string.match(p.c, "^#%x%x%x%x%x%x$"), `{what} {k} ({p.n}): colour {p.c}`)
	end
end

return function(test)
	test("sewer: every cell joins up, the heart has one door", function()
		local m = Sewer.maze()
		local n = 0
		for i = 0, Sewer.N - 1 do
			for j = 0, Sewer.N - 1 do
				local heart = i >= Sewer.HEART[1] and i <= Sewer.HEART[2] and j >= Sewer.HEART[1] and j <= Sewer.HEART[2]
				if not heart then
					n += 1
					assert(m.dist[`{i},{j}`], `cell {i},{j} can't be reached`)
				end
			end
		end
		assert(n == Sewer.N * Sewer.N - 9, `{n} cells`)
		assert(Sewer.isOpen(5, 3, 0, 1), "no door into the heart from 5,3")
	end)

	test("sewer: three valves and three ladders, each at its own dead end", function()
		local m = Sewer.maze()
		assert(#m.valves == 3 and #m.ladders == 3, `{#m.valves} valves, {#m.ladders} ladders`)
		local used = {}
		local function deadEnd(c, what)
			local k = `{c[1]},{c[2]}`
			assert(not used[k], `{what} {k} shares a cell`)
			used[k] = true
			local ways = 0
			for _, d in Sewer.DIRS do
				if Sewer.isOpen(c[1], c[2], d[1], d[2]) then
					ways += 1
				end
			end
			assert(ways == 1, `{what} {k}: {ways} ways out`)
		end
		for _, c in m.valves do
			deadEnd(c, "valve")
		end
		for _, c in m.ladders do
			deadEnd(c, "ladder")
		end
	end)

	test("sewer: manholes on the street's sidewalk, not in a building, inside the city", function()
		local towers = Metro.towers()
		for _, e in Sewer.exits() do
			local t = e.top
			assert(Metro.inside(t.x, t.z), `manhole {e.i},{e.j} outside the city`)
			-- On a block's sidewalk, not out past an edge street.
			local tu, tv = Metro.toCity(t.x, t.z)
			assert(tu > Metro.U0 and tu < Metro.U1 and tv > Metro.V0 and tv < Metro.V1, `manhole {e.i},{e.j} off the blocks at {tu},{tv}`)
			for _, p in Metro.props() do
				assert((p.x - t.x) ^ 2 + (p.z - t.z) ^ 2 > 5 ^ 2, `manhole {e.i},{e.j} under a {p.name}`)
			end
			for _, r in towers do
				local u, v = Metro.toCity(t.x, t.z)
				local ru, rv = Metro.toCity(r[1], r[3])
				assert(not (math.abs(u - ru) < r[4] / 2 + 2 and math.abs(v - rv) < r[6] / 2 + 2), `manhole {e.i},{e.j} inside a building`)
			end
			-- Its ladder foot sits under it, give or take a cell (it climbs up a shaft).
			assert(math.abs(e.y - Sewer.FLOOR) < 1, `ladder foot at {e.y}`)
		end
	end)

	test("sewer: inside() covers the tunnels, arena and vault, not the street above", function()
		local a = Sewer.ARRIVE
		assert(Sewer.inside(a.x, a.y, a.z), "the way in isn't inside")
		assert(Sewer.inside(Sewer.ARENA.x, Sewer.ARENA_Y + 3, Sewer.ARENA.z), "the arena isn't inside")
		assert(Sewer.inside(Sewer.VAULT.x, Sewer.VAULT.y + 3, Sewer.VAULT.z), "the vault isn't inside")
		assert(Sewer.inArena(Sewer.ARENA.x, Sewer.ARENA_Y + 3, Sewer.ARENA.z), "the arena isn't the arena")
		assert(not Sewer.inside(a.x, Metro.Y + 3, a.z), "the street counts as inside")
		assert(not Sewer.inside(a.x + 2000, a.y, a.z), "far away counts as inside")
		-- The grate is on the square's lawn, in the city.
		assert(Metro.inside(Sewer.GRATE.x, Sewer.GRATE.z), "grate outside the city")
		-- The arena and vault fit under the maze's rock.
		local r = Sewer.N * Sewer.CELL / 2
		local mi, mj = Sewer.toCell(Sewer.VAULT.x, Sewer.VAULT.z)
		assert(mi > -1 and mj > -1 and mi < Sewer.N and mj < Sewer.N, `vault at cell {mi},{mj}`)
		assert(Sewer.ARENA_R < r, "arena wider than the maze")
		-- The King's Crown room, behind the vault.
		local c = Sewer.CROWN_ROOM
		assert(Sewer.inside(c.x, c.y + 3, c.z) and Sewer.inArena(c.x, c.y + 3, c.z), "the Crown room isn't inside")
		local ci, cj = Sewer.toCell(c.x, c.z)
		assert(ci > -1 and cj > -1 and ci < Sewer.N and cj < Sewer.N, `Crown room at cell {ci},{cj}`)
	end)

	test("sewer: the King's Crown room clears the Catacombs and the maze above", function()
		local Catacombs = require("../src/shared/Catacombs")
		local c = Sewer.CROWN_ROOM
		for _, dx in { -16, 0, 16 } do
			for _, dz in { -16, 0, 16 } do
				for _, dy in { -2, 10, 22 } do
					assert(not Catacombs.inside(c.x + dx, c.y + dy, c.z + dz), "the Crown room runs into the Catacombs")
				end
			end
		end
		-- (Its ceiling, 20 over its floor, stays well under the maze's floor.)
		assert(c.y + 24 < Sewer.FLOOR - 10, "the Crown room reaches the maze")
	end)

	test("sewer: Gus's eight lost pages, spread round the maze on flat walls, nothing else there", function()
		local pages = Sewer.logPages()
		assert(#pages == #Sewer.LOST and #pages == 8, `{#pages} pages`)
		local maze = Sewer.maze()
		for k, p in ipairs(pages) do
			assert(not Sewer.inHeart(p.i, p.j), `page {k} in the heart`)
			assert(not (p.i == 0 and p.j == 0), `page {k} at the way in`)
			for _, list in { maze.valves, maze.ladders } do
				for _, c in list do
					assert(math.abs(c[1] - p.i) + math.abs(c[2] - p.j) > 1, `page {k} by a valve or ladder`)
				end
			end
			assert(Sewer.inside(p.x, p.y + 3, p.z), `page {k}'s spot isn't down there`)
			assert(p.page.text == Sewer.LOST[k] and p.page.textFace == "Back", `page {k}'s words`)
			-- On the wall: an end wall right behind it, nothing else of the cell's in the way.
			local wall = false
			for _, q in Sewer.cell(p.i, p.j) do
				local d = math.sqrt((q.x - p.page.x) ^ 2 + (q.z - p.page.z) ^ 2)
				if q.n == "EndWall" and d < 1.4 then
					wall = true
				elseif q.n ~= "EndWall" and q.n ~= "Damp" and math.abs(q.y - p.page.y) < (q.h + p.page.h) / 2 and d < 1.6 then
					error(`page {k} runs into the cell's {q.n}`)
				end
			end
			assert(wall, `page {k} isn't on an end wall`)
			-- (Reachable: its cell's middle, where you take it, is near enough.)
			local d = math.sqrt((p.page.x - p.x) ^ 2 + (p.page.z - p.z) ^ 2)
			assert(d < Sewer.LOG_NEAR, `page {k} is {d} from where you take it`)
			for j = 1, k - 1 do
				local o = pages[j]
				assert(math.abs(o.i - p.i) + math.abs(o.j - p.j) >= 3, `pages {j} and {k} are next to each other`)
			end
		end
		for k, text in Sewer.LOST do
			assert(not string.find(text, "·", 1, true), `page {k} has a dot`)
		end
	end)

	test("sewer: pieces have real shapes, sizes and colours", function()
		local total = 0
		for i = 0, Sewer.N - 1 do
			for j = 0, Sewer.N - 1 do
				local list = Sewer.cell(i, j)
				pieces(list, `cell {i},{j}`)
				total += #list
			end
		end
		pieces(Sewer.shell(), "shell")
		pieces(RatJoe.model(), "joe")
		pieces(RatJoe.heap(Sewer.HEAP), "heap")
		assert(#RatJoe.model() >= 80, `Joe is only {#RatJoe.model()} pieces`)
		-- What's built near a player stays modest.
		local near = Sewer.cellsNear(Sewer.ARRIVE.x, Sewer.ARRIVE.z, 100)
		local count = 0
		for _, c in near do
			count += #Sewer.cell(c[1], c[2])
		end
		assert(count < 2500, `{count} parts near the way in`)
		-- Anywhere down there (client/Sewer's CELL_REACH is 100): the dressing stays in budget.
		local worst = 0
		for i = 0, Sewer.N - 1 do
			for j = 0, Sewer.N - 1 do
				local x, z = Sewer.cellWorld(i, j)
				local n = 0
				for _, c in Sewer.cellsNear(x, z, 100) do
					n += #Sewer.cell(c[1], c[2])
				end
				worst = math.max(worst, n)
			end
		end
		assert(worst < 2900, `{worst} parts built at the busiest spot`)
	end)

	test("sewer quest: drain, three valves, vault, Gus's pages, the Crown room, only at the right height", function()
		local q = Quests.byId.sewer
		assert(q and q.secret and q.title == "Sewer King" and #q.steps == 7, "sewer quest")
		assert(q.steps[6].needs == Sewer.LOG_KEY, "the lift doesn't need Gus's pages")
		local g = q.steps[1]
		local v1 = q.steps[2]
		-- On the street right over a valve: nothing.
		local p = { sewer = 2 }
		assert(#Quests.move(p, v1.x, v1.z, Metro.Y + 3) == 0, "a valve counted from the street")
		assert(#Quests.move(p, v1.x, v1.z, nil) == 0, "a valve counted without a height")
		-- (Standing by it isn't enough: the wheel has to be turned.)
		assert(#Quests.move(p, v1.x, v1.z, Sewer.FLOOR + 3) == 0, "a valve counted without turning its wheel")
		assert(v1.needs == Sewer.valveKey(1) and v1.valve == "I", "valve I's step")
		for k, v in Sewer.valves() do
			assert(Sewer.atValve(k, v.x, Sewer.FLOOR + 3, v.z), `valve {k}: out of reach from its cell's middle`)
			assert(not Sewer.atValve(k, v.x, Metro.Y + 3, v.z), `valve {k} turns from the street`)
			assert(not Sewer.atValve(k % 3 + 1, v.x, Sewer.FLOOR + 3, v.z), `another valve turns from valve {k}`)
		end
		local c = Quests.move(p, v1.x, v1.z, Sewer.FLOOR + 3, { [Sewer.valveKey(1)] = true })
		assert(#c == 1 and c[1].step == 3, "the valve didn't count down there")
		-- Paid once, with gems, and the title.
		local paid = 0
		local sq = Server.new(nil, function()
			paid += 1
			return true
		end)
		sq:load(1)
		for k, st in q.steps do
			if st.valve then
				sq:touch(1, st.x, st.z, (st.band[1] + st.band[2]) / 2, Server.flags(sq.progress[1], false, false, false, false, sq.state[1]))
				assert(sq.progress[1].sewer == k, `valve {st.valve} counted before its wheel was turned`)
				sq:mark(1, st.needs, 1)
			end
			if k == 6 then
				-- (Not without all eight pages.)
				sq:touch(1, st.x, st.z, (st.band[1] + st.band[2]) / 2, Server.flags(sq.progress[1], false, false, false, false, sq.state[1]))
				assert(sq.progress[1].sewer == 6, "the lift counted without Gus's pages")
				sq:mark(1, Sewer.LOG_KEY, 1)
			end
			sq:touch(1, st.x, st.z, (st.band[1] + st.band[2]) / 2, Server.flags(sq.progress[1], false, false, false, false, sq.state[1]))
		end
		assert(sq.progress[1].sewer == Quests.DONE and paid == 1, `sewer at {sq.progress[1].sewer}, paid {paid}`)
		assert(sq:title(1) == "Sewer King", `title {sq:title(1)}`)
		local r = Quests.reward(q, 10)
		assert(r.coins == 600 + 200 * 10 and r.bucks == 15, "sewer reward")
		assert(g.y > Metro.Y, "the drain isn't on the lawn")
	end)

	test("sewer quest: a pay that can't go in never saves the quest as done", function()
		local q = Quests.byId.sewer
		local saved = {}
		local store = {
			GetAsync = function(_, k) return saved[k] end,
			UpdateAsync = function(_, k, fn) saved[k] = fn(saved[k]) end,
		}
		local open = false
		local sq = Server.new(store, function() return open end)
		sq:load(7)
		sq:mark(7, Sewer.LOG_KEY, 1)
		for k = 1, 3 do
			sq:mark(7, Sewer.valveKey(k), 1)
		end
		for _, st in q.steps do
			sq:touch(7, st.x, st.z, (st.band[1] + st.band[2]) / 2, Server.flags(sq.progress[7], false, false, false, false, sq.state[7]))
		end
		local kept = saved.u_7 and saved.u_7.p.sewer or 0
		assert(kept < Quests.DONE, `saved as done before paying: {kept}`)
		assert(sq.progress[7].sewer == #q.steps, `not one step short: {sq.progress[7].sewer}`)
		open = true
		local last = q.steps[#q.steps]
		sq:touch(7, last.x, last.z, (last.band[1] + last.band[2]) / 2, Server.flags(sq.progress[7], false, false, false, false, sq.state[7]))
		assert(sq.progress[7].sewer == Quests.DONE and saved.u_7.p.sewer == Quests.DONE, "not done once paid")
	end)

	test("rat joe: the rematch takes more hits, throws more and faster, and floods", function()
		local R = RatJoe.REMATCH
		assert(R.hits > RatJoe.HITS, "no more hits")
		for k = 0, R.hits - 1 do
			local a, b = RatJoe.phase(k), RatJoe.rematchPhase(k)
			assert(b.bags > a.bags or (b.bags == a.bags and b.every < a.every), `rematch at {k} hits isn't harder`)
			assert(b.every <= a.every and b.flight <= a.flight, `rematch at {k} hits is slower`)
		end
		assert(RatJoe.rematchPhase(0).every > RatJoe.rematchPhase(6).every, "doesn't speed up")
		-- (Time enough: every hit needs a pad's bomb, back in PAD_BACK, six pads round the ring.)
		assert(R.flood > R.hits * (RatJoe.PAD_BACK + RatJoe.BOMB_FLIGHT + 8), "too little time before it floods")
		assert(R.floodH > 1 and R.floodH < 6, "the flood's depth")
	end)

	test("rat joe: six hits, faster every two, bags hit near where they land", function()
		assert(RatJoe.HITS == 6)
		local a, b, c = RatJoe.phase(0), RatJoe.phase(2), RatJoe.phase(4)
		assert(a.every > b.every and b.every > c.every, "doesn't speed up")
		assert(RatJoe.phase(1).every == a.every and RatJoe.phase(3).every == b.every, "speeds up off the two-hit marks")
		assert(RatJoe.caught(0, 0, 3, 3) and not RatJoe.caught(0, 0, 20, 0), "bag reach")
		assert(math.abs(RatJoe.lob(0, 1)) < 1e-6 and RatJoe.lob(0.5, 1) > 0, "lob arc")
		assert(#Sewer.pads() == 6, "six bomb pads")
	end)
	test("cistern sits well under the maze: its roof clears the channel beds, maze level isn't the arena", function()
		local roof = Sewer.ARENA_Y + Sewer.ARENA_H + 2
		assert(roof < Sewer.FLOOR - 6, `arena roof {roof} too close to the maze floor {Sewer.FLOOR}`)
		local a = Sewer.ARENA
		for _, dy in { 0, -2.4, -3, -5 } do
			assert(not Sewer.inArena(a.x, Sewer.FLOOR + dy, a.z), `maze level {dy} counts as the arena`)
		end
		assert(Sewer.inArena(a.x, Sewer.ARENA_Y + 3, a.z), "arena floor not in the arena")
		assert(Sewer.inside(a.x, Sewer.ARENA_Y + 3, a.z), "arena floor not inside the sewer")
	end)
end
