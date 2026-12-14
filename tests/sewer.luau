--!nocheck
-- Tests for the secret sewer under Meridian (shared/Sewer, shared/RatJoe) and its Side Quest
-- "Down the Drain" (shared/SideQuests): the maze joins up, the valves and ladders sit at dead ends,
-- the manholes are on sidewalks, the quest's spots only count at the right height, and the boss
-- gets harder as Kegan picked.

local Sewer = require("../src/shared/Sewer")
local RatJoe = require("../src/shared/RatJoe")
local Metro = require("../src/shared/Metro")
local Quests = require("../src/shared/SideQuests")
local Server = require("../src/server/SideQuests")

local SHAPES = { Block = true, Cylinder = true, Ball = true, Egg = true, Wedge = true }

local function pieces(list, what)
	for k, p in list do
		assert(SHAPES[p.s or "Block"], `{what} {k}: shape {p.s}`)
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

	test("sewer quest: drain, three valves, vault, only at the right height", function()
		local q = Quests.byId.sewer
		assert(q and q.secret and q.title == "Sewer King" and #q.steps == 5, "sewer quest")
		local g = q.steps[1]
		local v1 = q.steps[2]
		-- On the street right over a valve: nothing.
		local p = { sewer = 2 }
		assert(#Quests.move(p, v1.x, v1.z, Metro.Y + 3) == 0, "a valve counted from the street")
		assert(#Quests.move(p, v1.x, v1.z, nil) == 0, "a valve counted without a height")
		local c = Quests.move(p, v1.x, v1.z, Sewer.FLOOR + 3)
		assert(#c == 1 and c[1].step == 3, "the valve didn't count down there")
		-- Paid once, with gems, and the title.
		local paid = 0
		local sq = Server.new(nil, function()
			paid += 1
			return true
		end)
		sq:load(1)
		for _, st in q.steps do
			sq:touch(1, st.x, st.z, (st.band[1] + st.band[2]) / 2)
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
		for _, st in q.steps do
			sq:touch(7, st.x, st.z, (st.band[1] + st.band[2]) / 2)
		end
		local kept = saved.u_7 and saved.u_7.p.sewer or 0
		assert(kept < Quests.DONE, `saved as done before paying: {kept}`)
		assert(sq.progress[7].sewer == #q.steps, `not one step short: {sq.progress[7].sewer}`)
		open = true
		local last = q.steps[#q.steps]
		sq:touch(7, last.x, last.z, (last.band[1] + last.band[2]) / 2)
		assert(sq.progress[7].sewer == Quests.DONE and saved.u_7.p.sewer == Quests.DONE, "not done once paid")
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
