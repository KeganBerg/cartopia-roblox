--!nocheck
-- Tests for the Old Water Works pipes behind the vent in the sewer maze's south corner, and Gus's
-- quarters at their end (shared/GusPipes, shared/Sewer's vent wall, the Side Quest "The Keeper's
-- Pipes" in shared/SideQuests): the vent sits far from the other secret ways in, every main joins
-- two rooms (bar the condemned stubs), the pieces are real and in budget, the quest's spots are
-- down there and the pipes stay clear of the maze, the cistern and the Catacombs.

local Sewer = require("../src/shared/Sewer")
local GusPipes = require("../src/shared/GusPipes")
local Catacombs = require("../src/shared/Catacombs")
local Metro = require("../src/shared/Metro")
local Quests = require("../src/shared/SideQuests")

local SHAPES = { Block = true, Cylinder = true, Ball = true, Egg = true, Wedge = true }

local function quest()
	for _, q in Quests.LIST do
		if q.id == "gus" then
			return q
		end
	end
	error("no gus quest")
end

return function(test)
	test("guspipes: the vent is in a corner cell far from the drain, the Catacombs gate and the ladders", function()
		local vi, vj = Sewer.VENT[1], Sewer.VENT[2]
		assert(vi == 0 or vi == Sewer.N - 1 or vj == 0 or vj == Sewer.N - 1, "the vent isn't on the maze's edge")
		assert(math.abs(vi - 0) + math.abs(vj - 0) >= 8, "the vent is near the drain")
		local s = Sewer.SEALED
		assert(math.abs(vi - s[1]) + math.abs(vj - s[2]) >= 8, "the vent is near the Catacombs gate")
		local maze = Sewer.maze()
		for _, list in { maze.valves, maze.ladders } do
			for _, c in list do
				assert(math.abs(c[1] - vi) + math.abs(c[2] - vj) >= 3, `the vent is by a valve or ladder at {c[1]},{c[2]}`)
			end
		end
		for k, p in Sewer.logPages() do
			assert(not (p.i == vi and p.j == vj), `log page {k} shares the vent's cell`)
		end
		-- The vent's side faces out of the maze (beyond it is only the pipes).
		local ni, nj = vi + Sewer.VENT[3], vj + Sewer.VENT[4]
		assert(ni < 0 or nj < 0 or ni >= Sewer.N or nj >= Sewer.N, "the vent faces another cell")
	end)

	test("guspipes: the vent cell's end wall has the opening, the duct runs on from it", function()
		local list = Sewer.cell(Sewer.VENT[1], Sewer.VENT[2])
		local o = GusPipes.world(0, 0, 0)
		local opening = GusPipes.world(0, 0, -1)
		for _, q in list do
			if q.solid ~= false and q.t ~= 1 then
				local inside = math.abs(q.x - opening.x) < (q.w + q.d) / 2 + 0.01 and math.abs(q.z - opening.z) < (q.w + q.d) / 2 + 0.01
				local midHeight = math.abs(q.y - (Sewer.FLOOR + 3)) < q.h / 2
				if inside and midHeight and q.w > 2 and q.d > 2 and (q.n == "EndWall" or q.n == "Wall") then
					error(`{q.n} still blocks the vent at {q.x},{q.z}`)
				end
			end
		end
		local found = false
		for _, seg in GusPipes.segments() do
			if seg.id == "duct" then
				found = true
				assert(math.abs(seg.y - Sewer.FLOOR) < 1, "the duct isn't on the maze's floor")
			end
		end
		assert(found, "no duct")
		assert(math.abs(o.y - Sewer.FLOOR) < 0.01, "the pipes' frame isn't at the maze's floor")
	end)

	test("guspipes: every main ends in a room's wall at both ends (bar the condemned ones)", function()
		local ends: { [string]: number } = {}
		for _, r in GusPipes.ROOMS do
			for _, o in GusPipes.opensOf(r) do
				if o.kind == "main" then
					ends[o.main.id] = (ends[o.main.id] or 0) + 1
					-- (The stair room's way in is up on its landing, 6 over the lower mains.)
					local want = if r.kind == "stair" and o.main.y == 0 then -GusPipes.LOW else 0
					assert(o.y == want, `{r.id}: {o.main.id} comes in {o.y} off its floor`)
				end
			end
		end
		for _, m in GusPipes.MAINS do
			local want = if m.kind == "fallen" or m.kind == "flooded" then 1 else 2
			assert(ends[m.id] == want, `{m.id} meets {ends[m.id] or 0} rooms`)
		end
		-- Every room reached, the home by the burst main, the pump room by the duct too.
		for _, r in GusPipes.ROOMS do
			assert(#GusPipes.opensOf(r) >= 1, `{r.id} has no way in`)
		end
	end)

	test("guspipes: pieces have real shapes, sizes and colours, and the build stays in budget", function()
		local total = 0
		local ids = {}
		for _, seg in GusPipes.segments() do
			assert(not ids[seg.id], `two segments called {seg.id}`)
			ids[seg.id] = true
			for k, p in seg.pieces do
				assert(SHAPES[p.s or "Block"], `{seg.id} {k}: shape {p.s}`)
				for _, f in { "x", "y", "z", "w", "h", "d" } do
					assert(type(p[f]) == "number" and p[f] == p[f], `{seg.id} {k} ({p.n}): {f} = {p[f]}`)
				end
				assert(p.w > 0 and p.h > 0 and p.d > 0, `{seg.id} {k} ({p.n}): size {p.w} {p.h} {p.d}`)
				assert(type(p.c) == "string" and string.match(p.c, "^#%x%x%x%x%x%x$"), `{seg.id} {k} ({p.n}): colour {p.c}`)
				if p.text then
					assert(not string.find(p.text, "·", 1, true), `{seg.id} {k}: a dot in "{p.text}"`)
				end
				-- Everything stays in the pipes' box (a little slack for the outer shells).
				assert(GusPipes.inside(p.x, p.y, p.z, 8) or seg.id == "duct", `{seg.id} {k} ({p.n}) is outside the pipes`)
			end
			total += #seg.pieces
		end
		assert(total < 3000, `{total} pieces in all`)
		-- What client/GusPipes builds (segments within REACH 70 of their reach) plus the maze cells
		-- client/Sewer builds (CELL_REACH 100) stays under the sewer's busiest-spot budget.
		local worst = 0
		for a = GusPipes.BOX.a0, GusPipes.BOX.a1, 4 do
			for l = -40, GusPipes.BOX.l1, 4 do
				local w = GusPipes.world(a, 0, l)
				local n = 0
				for _, seg in GusPipes.segments() do
					if math.sqrt((seg.x - w.x) ^ 2 + (seg.z - w.z) ^ 2) < seg.r + 70 then
						n += #seg.pieces
					end
				end
				for _, c in Sewer.cellsNear(w.x, w.z, 100) do
					n += #Sewer.cell(c[1], c[2])
				end
				worst = math.max(worst, n)
			end
		end
		assert(worst < 2900, `{worst} parts built at the pipes' busiest spot`)
	end)

	test("guspipes: under the ground, clear of the maze, the cistern and the Catacombs", function()
		local maze0x, maze0z = Sewer.cellWorld(0, 0)
		for _, r in GusPipes.ROOMS do
			for _, da in { -1, 1 } do
				for _, dl in { -1, 1 } do
					local w = GusPipes.world(r.a + da * r.w / 2, r.y, r.l + dl * r.d / 2)
					-- Not in any maze cell (beyond its edge).
					local fi, fj = Sewer.toCell(w.x, w.z)
					local inMaze = fi > -0.5 and fj > -0.5 and fi < Sewer.N - 0.5 and fj < Sewer.N - 0.5
					assert(not inMaze, `{r.id}'s corner is in maze cell {fi},{fj}`)
					assert(not Catacombs.inside(w.x, w.y + 3, w.z), `{r.id} runs into the Catacombs`)
					assert(not Sewer.inArena(w.x, w.y + 3, w.z), `{r.id} runs into the cistern`)
					-- Its roof under the countryside's terrain (it fills ~12 studs down).
					assert(w.y + r.h < Metro.Y - 14, `{r.id}'s roof is near the surface`)
				end
			end
		end
		assert(maze0x == maze0x and maze0z == maze0z)
		-- The sewer counts the pipes as down there (its look, sounds, fall net and banners).
		for _, s in GusPipes.spots() do
			assert(Sewer.inside(s.x, s.y + 3, s.z), "a quest spot isn't inside the sewer")
		end
	end)

	test("guspipes: the quest walks vent, three valves, chest; prize as Kegan picked", function()
		local q = quest()
		assert(q.secret and q.name == "The Keeper's Pipes", "name")
		assert(#q.steps == 5, `{#q.steps} steps`)
		local spots = GusPipes.spots()
		for k, st in q.steps do
			local s = spots[k]
			assert(math.abs(st.x - s.x) < 0.01 and math.abs(st.z - s.z) < 0.01, `step {k} isn't at its spot`)
			assert(GusPipes.inside(s.x, s.y + 3, s.z) or k == 1, `step {k}'s spot isn't in the pipes`)
			assert(not string.find(st.text, "·", 1, true), `step {k} has a dot`)
		end
		-- The valves in order, each in its own room; the chest in the home.
		for k, id in GusPipes.VALVES do
			local r = GusPipes.ROOM[id]
			local w = GusPipes.world(r.a, r.y, r.l)
			assert(math.abs(spots[k + 1].x - w.x) < 0.01, `valve {k}`)
		end
		local h = GusPipes.ROOM.home
		assert(math.abs(GusPipes.CHEST.a - h.a) < h.w / 2 and math.abs(GusPipes.CHEST.l - h.l) < h.d / 2, "the chest isn't in the home")
		local p = q.prize
		assert(p.car == "gusher" and p.aura == "lamplight" and p.coins == 175000 and p.gems == 1750, "prize")
		assert(q.title == "Keeper's Friend", "title")
	end)
end
