--!nocheck
-- Tests for the Lantern Trail's long chain (shared/Lantern, shared/SideQuests, server/SideQuests'
-- Night and Midnight flags): the ghost light's farms, the diary's pages, the miller's lamps out in
-- his field, the midnight window, the lamps' order, and the chain played through on the server's
-- rules (the light only at night, the miller only from midnight, the end only once all five burn).

local Quests = require("../src/shared/SideQuests")
local Lantern = require("../src/shared/Lantern")
local Landscape = require("../src/shared/Landscape")
local RoadClear = require("../src/shared/RoadClear")
local Server = require("../src/server/SideQuests")

local q = Quests.byId.lantern

local function memoryStore()
	local saved = {}
	return {
		GetAsync = function(_, key)
			return saved[key]
		end,
		UpdateAsync = function(_, key, fn)
			saved[key] = fn(saved[key])
			return saved[key]
		end,
	}
end

return function(test)
	local lay = Lantern.current()

	test("lantern: nine steps, the light's five by night, the miller at midnight, the lamps last", function()
		assert(lay, "no layout")
		assert(#lay.lights == 5 and #lay.farms == 5, `{#lay.lights} lights`)
		assert(#q.steps == 9, `{#q.steps} steps`)
		assert(q.steps[1].needs == nil and q.steps[2].needs == nil, "the start needs nothing")
		for k = 3, 7 do
			assert(q.steps[k].needs == "Night", `step {k} isn't by night`)
		end
		assert(q.steps[8].needs == "Midnight", "the miller isn't at midnight")
		assert(q.steps[9].needs == Lantern.LIT_KEY, "the end isn't locked by the lamps")
		assert(string.match(Lantern.LIT_KEY, "^[%w_]+%.[%w_]+$") and string.match(Lantern.OUT_KEY, "^[%w_]+%.[%w_]+$"), "state keys won't save")
		-- (The last step is at the last lamp.)
		local last = lay.lamps[#lay.lamps]
		assert(q.steps[9].x == last.x and q.steps[9].z == last.z, "the end isn't at the last lamp")
	end)

	test("lantern: the light's farms are five apart down the road, off the Star Circle's fields", function()
		local circle = Quests.byId.circle
		for k, lt in lay.lights do
			assert(not Landscape.inRock(lt.x, lt.z, 4), `light {k} is in rock`)
			assert(not RoadClear.blocked(lt.x, lt.z, 6), `light {k} is on a road`)
			assert(math.abs(Landscape.sample(lt.x, lt.z).h - lt.y) < 1, `light {k} isn't on the ground`)
			for j = 1, k - 1 do
				local o = lay.lights[j]
				assert((lt.x - o.x) ^ 2 + (lt.z - o.z) ^ 2 > 300 ^ 2, `lights {j} and {k} are too close`)
				assert(lay.farms[j] ~= lay.farms[k], "a farm twice")
			end
			for i, s in circle.steps do
				assert((lt.x - s.x) ^ 2 + (lt.z - s.z) ^ 2 > 250 ^ 2, `light {k} is by the Star Circle's step {i}`)
			end
			-- (Never on another quest's spot.)
			for _, other in Quests.LIST do
				if other.id ~= "lantern" then
					for i, s in other.steps do
						assert((lt.x - s.x) ^ 2 + (lt.z - s.z) ^ 2 > 60 ^ 2, `light {k} is on {other.id}'s step {i}`)
					end
				end
			end
		end
	end)

	test("lantern: the diary's pages come out of order, each naming its lamp, all in the steps", function()
		local seen = {}
		local inOrder = true
		for k, page in Lantern.FOUND do
			assert(page >= 1 and page <= #Lantern.PAGES and not seen[page], `found page {page}`)
			seen[page] = true
			if page ~= k then
				inOrder = false
			end
			local text = q.steps[2 + k].text
			assert(string.find(text, `Page {page}:`, 1, true), `step {2 + k} doesn't give page {page}`)
			assert(string.find(text, Lantern.PAGES[page], 1, true), `step {2 + k} doesn't quote page {page}`)
		end
		assert(not inOrder, "the pages come in order")
		assert(#Lantern.PAGES == #Lantern.LAMPS, "a page a lamp")
		for n, lamp in Lantern.LAMPS do
			local word = string.match(lamp.name, "(%w+)$")
			assert(string.find(Lantern.PAGES[n], word, 1, true), `page {n} doesn't name {lamp.name}`)
			for m, other in Lantern.LAMPS do
				local w2 = string.match(other.name, "(%w+)$")
				assert(m == n or not string.find(Lantern.PAGES[n], w2, 1, true), `page {n} also names {other.name}`)
			end
		end
		for k, s in q.steps do
			assert(not string.find(s.text, "·", 1, true), `step {k} has a dot`)
		end
	end)

	test("lantern: the lamps stand apart in the mill's field, off its buildings, roads and rock", function()
		local w = Quests.byId.lantern.steps[8]
		for i, sp in lay.lamps do
			local lamp = Lantern.LAMPS[i]
			assert(not Landscape.inRock(sp.x, sp.z, 12), `{lamp.id} is in rock`)
			assert(not RoadClear.blocked(sp.x, sp.z, 12), `{lamp.id} is on a road`)
			-- (Clear of the farm's own house, barn, fences and trees, the landmark behind it too.)
			local u, v = Quests.clearInFarm(lay.mill, lamp.u, lamp.v, 9)
			assert(u == lamp.u and v == lamp.v, `{lamp.id} stands in the farm's things`)
			for j = 1, i - 1 do
				local o = lay.lamps[j]
				assert((sp.x - o.x) ^ 2 + (sp.z - o.z) ^ 2 > 30 ^ 2, `{lamp.id} and {Lantern.LAMPS[j].id} are too close`)
			end
			-- (A walk from the miller, not a drive.)
			assert((sp.x - w.x) ^ 2 + (sp.z - w.z) ^ 2 < 320 ^ 2, `{lamp.id} is far from the mill`)
		end
	end)

	test("lantern: the miller walks from midnight till dawn, inside the night", function()
		assert(not Lantern.midnight(0.44) and Lantern.midnight(0.45) and Lantern.midnight(0.69) and not Lantern.midnight(0.7), "the window")
		assert(not Lantern.midnight(0.1) and not Lantern.midnight(0.9), "by day")
		assert(Lantern.MID_FROM > 0.3 and Lantern.MID_TO <= 0.7, "past the night's ends")
	end)

	test("lantern: lamps light only in the diary's order; a wrong one puts them out", function()
		for n, lamp in Lantern.LAMPS do
			assert(Lantern.decide(n - 1, lamp.id) == "lit", `{lamp.id} doesn't light after {n - 1}`)
			for m, other in Lantern.LAMPS do
				if m ~= n then
					assert(Lantern.decide(n - 1, other.id) == "out", `{other.id} lights after {n - 1}`)
				end
			end
		end
		assert(Lantern.decide(#Lantern.LAMPS, "well") == nil, "lights past five")
		assert(Lantern.decide(-1, "well") == nil, "lights once put out")
		assert(Lantern.decide(0, "moon") == nil, "a lamp that isn't")
	end)

	test("lantern: played through on the server's rules", function()
		local store = memoryStore()
		local sq = Server.new(store, function()
			return true
		end)
		sq:load(1)
		local p = sq.progress[1]
		local night = { on = false, id = 99, mid = false }
		local function go(k, who)
			who = who or sq
			local s = q.steps[k]
			return who:touch(1, s.x, s.z, s.y + 3, Server.flags(who.progress[1], false, false, false, false, who.state[1], night))
		end
		go(1)
		go(2)
		assert(p.lantern == 3, `the start: on {p.lantern}`)
		-- By day the light isn't there.
		go(3)
		assert(p.lantern == 3, "the light by day")
		night.on, night.id = true, 100
		for k = 3, 7 do
			go(k)
			assert(p.lantern == k + 1, `the light's farm {k - 2}: on {p.lantern}`)
		end
		-- Night, but not yet midnight: no miller.
		go(8)
		assert(p.lantern == 8, "the miller before midnight")
		night.mid = true
		go(8)
		assert(p.lantern == 9, "the miller at midnight")
		-- The last lamp: only once all five burn.
		go(9)
		assert(p.lantern == 9, "done with the lamps out")
		sq:mark(1, Lantern.OUT_KEY, 100)
		go(9)
		assert(p.lantern == 9, "done after a miss")
		sq:write(1)
		local again = Server.new(store, function()
			return true
		end)
		again:load(1)
		assert(again.progress[1].lantern == 9 and again.state[1][Lantern.OUT_KEY] == 100, "lost over a save")
		assert(again:mark(1, Lantern.LIT_KEY, 1), "the lamps' mark")
		go(9, again)
		assert(again.progress[1].lantern == Quests.DONE, `finished on {again.progress[1].lantern}`)
	end)
end
