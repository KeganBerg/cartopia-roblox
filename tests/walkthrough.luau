--!nocheck
-- Walks every side quest and secret from its start to its prize (Kegan 2026-12-18: "Make sure all
-- secrets are accessible and prerequirement quests are accessible"): every giver and spot is where the
-- server looks for players, every step's flag is one something can set, a quest offered only after
-- another is reachable through that one, and a player standing at each spot in turn finishes it.

local Quests = require("../src/shared/SideQuests")
local Server = require("../src/server/SideQuests")

return function(test)
	local FIXED = { IceVault = true, ParkPower = true, CoveKey = true, CoveVault = true, Cata1 = true, Cata2 = true, Cata3 = true, Rooftop = true, Night = true, Midnight = true }

	-- Where a player standing at a spot has their middle (inside its band).
	local function middle(s)
		if s.band then
			return (s.band[1] + s.band[2]) / 2
		end
		return s.y + 2.5
	end

	test("walkthrough: every giver and spot is somewhere the server checks", function()
		local bad = {}
		for _, q in Quests.LIST do
			if q.giver and not Server.watched(q.giver.x, q.giver.z) then
				table.insert(bad, `{q.id} giver`)
			end
			for i, s in q.steps do
				if not Server.watched(s.x, s.z) then
					table.insert(bad, `{q.id} {i} ({math.floor(s.x)}, {math.floor(s.z)})`)
				end
			end
		end
		assert(#bad == 0, "unwatched: " .. table.concat(bad, ", "))
	end)

	test("walkthrough: every step's flag is one the game can set", function()
		local bad = {}
		for _, q in Quests.LIST do
			for i, s in q.steps do
				local n = s.needs
				if n and not FIXED[n] then
					local id = string.match(n, "^NewNight:(.+)$")
					local leg = string.match(n, "^Leg:(.+)$")
					local ok = (id ~= nil and id == q.id and table.find(Quests.NIGHTLY, id) ~= nil)
						or (leg ~= nil and leg == q.id and s.timed ~= nil)
						-- (Any other: a quest state key the quest's own server marks, e.g. "bunker.keys".)
						or (id == nil and leg == nil and string.find(n, "^[%w%.:_]+$") ~= nil)
					if not ok then
						table.insert(bad, `{q.id} {i} needs {n}`)
					end
				end
			end
		end
		assert(#bad == 0, table.concat(bad, ", "))
	end)

	test("walkthrough: every quest offered after another can be reached through it", function()
		for _, q in Quests.LIST do
			local seen = { [q.id] = true }
			local a = q.after
			while a do
				local before = Quests.byId[a.id]
				assert(before, `{q.id} waits on unknown quest {a.id}`)
				assert(a.step >= 1 and (a.step <= #before.steps + 1 or a.step == Quests.DONE), `{q.id} waits on {a.id} step {a.step} of {#before.steps}`)
				assert(not seen[a.id], `{q.id}: quests wait on each other in a loop`)
				seen[a.id] = true
				a = before.after
			end
		end
	end)

	test("walkthrough: standing at each spot in turn finishes every quest and secret", function()
		local flags = setmetatable({}, { __index = function()
			return true
		end })
		local p = {}
		local done = {}
		local function walk(q)
			if done[q.id] then
				return
			end
			if q.after then
				walk(Quests.byId[q.after.id])
			end
			local function at(x, z, y)
				for _, c in Quests.move(p, x, z, y, flags) do
					if c.id == q.id then
						p[c.id] = c.step
					end
				end
			end
			if q.giver then
				assert(Quests.offered(q, p), `{q.id}: not offered after its earlier quest`)
				at(q.giver.x, q.giver.z, q.giver.y + 2.5)
				assert(p[q.id] == 1, `{q.id}: giver {q.giver.name} didn't start it`)
			end
			for i, s in q.steps do
				local before = p[q.id] or 0
				-- (Every flag held at once finishes a secret that can be done before its first clue.)
				if before >= Quests.DONE then
					break
				end
				at(s.x, s.z, middle(s))
				assert((p[q.id] or 0) > before, `{q.id}: stuck at step {i} of {#q.steps}`)
			end
			if (p[q.id] or 0) < Quests.DONE then
				assert(q.giver, `{q.id}: not finished after its last spot`)
				at(q.giver.x, q.giver.z, q.giver.y + 2.5)
			end
			assert(p[q.id] == Quests.DONE, `{q.id}: not finished (at {p[q.id]})`)
			done[q.id] = true
		end
		for _, q in Quests.LIST do
			walk(q)
		end
	end)

	test("walkthrough: a secret's map search circle shows only once it's under way, round its next spot", function()
		for _, q in Quests.LIST do
			if not q.secret then
				assert(Quests.searchArea(q, 1, {}) == nil, `{q.id}: an everyday quest has a circle`)
				continue
			end
			-- (The Breakaway roams: its circle's where it was last seen, shared/MapHints.wild.)
			if q.roams then
				continue
			end
			if not q.giver then
				assert(Quests.searchArea(q, 0, {}) == nil or q.steps[1].needs, `{q.id}: a circle before it's found`)
			else
				assert(Quests.searchArea(q, 0, {}) == nil, `{q.id}: a circle before its giver`)
			end
			assert(Quests.searchArea(q, Quests.DONE, {}) == nil, `{q.id}: a circle once done`)
			for step = 1, #q.steps do
				local cx, cz, r = Quests.searchArea(q, step, {})
				local x, _, z = Quests.target(q, step)
				assert(cx and r, `{q.id} {step}: no circle`)
				local d = math.sqrt((cx - x) ^ 2 + (cz - z) ^ 2)
				assert(d < r * 0.6 and d > r * 0.15, `{q.id} {step}: the spot's {d} from the circle's middle`)
			end
		end
		-- A secret that carries on from another: its circle once that one's done.
		assert(Quests.searchArea(Quests.byId.cata2, 0, {}) == nil, "cata2 before cata1")
		assert(Quests.searchArea(Quests.byId.cata2, 0, { cata1 = Quests.DONE }) ~= nil, "cata2 after cata1")
		assert(Quests.searchArea(Quests.byId.skyclimb, 0, { rooftop = Quests.DONE }) ~= nil, "skyclimb after rooftop")
	end)
end
