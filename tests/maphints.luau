--!nocheck
-- What the maps say about quests and clues (shared/MapHints), and the lands' own maps
-- (shared/MapRegions).
return function(test)
	local Hints = require("../src/shared/MapHints")
	local Regions = require("../src/shared/MapRegions")
	local Quests = require("../src/shared/SideQuests")
	local Places = require("../src/shared/Places")

	local function none(_name)
		return nil
	end
	-- Where a point is on its own region's map.
	local function on(h)
		return Regions.point(Regions.byId[h.region], h.x, h.z)
	end

	test("maphints: a secret under way always shows where its next clue is, on a map", function()
		for _, q in Quests.LIST do
			-- (The Breakaway roams: its circle's its last sighting, below.)
			if not q.secret or q.roams then
				continue
			end
			for step = 1, #q.steps do
				local mine = {}
				for _, h in Hints.clues({ [q.id] = step }, none) do
					if h.quest == q.id then
						table.insert(mine, h)
					end
				end
				assert(#mine > 0, `{q.id} step {step} has no circle`)
				for _, h in mine do
					local px, py = on(h)
					assert(px > 0.01 and px < 0.99 and py > -0.015 and py < 0.99, `{q.id} step {step}: {h.id} is off the {h.region} map ({px}, {py})`)
					assert(#h.name > 0 and #h.text > 0, `{h.id} says nothing`)
					assert(not string.find(h.text, "nil", 1, true), h.text)
					-- The real spot is in the circle, but never its middle.
					local d = math.sqrt((h.at.x - h.x) ^ 2 + (h.at.z - h.z) ^ 2)
					assert(d < h.r and d > h.r * 0.15, `{h.id}: the spot is {d} from the middle of a {h.r} circle`)
				end
			end
		end
	end)

	test("maphints: secrets nobody's started, or that are done, stay off the map", function()
		local fresh = Hints.clues({}, none)
		for _, h in fresh do
			assert(not Quests.byId[h.quest].secret, `{h.quest} shows before it's started`)
		end
		for _, q in Quests.LIST do
			if q.secret then
				for _, h in Hints.clues({ [q.id] = Quests.DONE }, none) do
					assert(h.quest ~= q.id, `{q.id} shows once done`)
				end
			end
		end
	end)

	test("maphints: the Bone Key's step circles the shack in the pines", function()
		local h = Hints.clues({ cata1 = 1 }, none)[1]
		local s = Quests.byId.cata1.steps[1]
		assert(h.quest == "cata1" and h.at.x == s.x and h.at.z == s.z and h.region == "main")
	end)

	test("maphints: a step with several things to find circles each one still missing", function()
		local Temple = require("../src/shared/IslandTemple")
		local Sand = require("../src/shared/Sandglass")
		local Vale = require("../src/shared/Vale")
		local function stepOf(id, needs)
			for k, s in Quests.byId[id].steps do
				if s.needs == needs then
					return k
				end
			end
			error(`{id} has no step that needs {needs}`)
		end
		local cases = {
			{ "temple", "temple.masks", "Temple", Temple.IDS },
			{ "sandglass", "sand.shards", "Sandglass", Sand.SHARDS },
			{ "cometvault", "vale.pins", "Vale", Vale.ORDER },
		}
		for _, c in cases do
			local id, needs, attr, ids = table.unpack(c)
			local progress = { [id] = stepOf(id, needs) }
			local all = Hints.clues(progress, none)
			assert(#all == #ids, `{id}: {#all} circles for {#ids} things`)
			-- With the first two found, those two go and the rest stay.
			local text = nil
			if id == "sandglass" then
				text = `f={ids[1]},{ids[2]};g=0;w=1;c=0;r=0`
			else
				local module = if id == "temple" then Temple else Vale
				local s = module.fresh()
				s.have[ids[1]], s.have[ids[2]] = true, true
				text = module.encode(s)
			end
			local left = Hints.clues(progress, function(name)
				return if name == attr then text else nil
			end)
			assert(#left == #ids - 2, `{id}: {#left} left of {#ids} with two found`)
			for _, h in left do
				assert(h.id ~= `{id}_{ids[1]}` and h.id ~= `{id}_{ids[2]}`, `{h.id} is found already`)
			end
		end
	end)

	test("maphints: pages and keepsakes say how many are found", function()
		local function textOf(id, needs, attr, value)
			for k, s in Quests.byId[id].steps do
				if s.needs == needs then
					return Hints.clues({ [id] = k }, function(name)
						return if name == attr then value else nil
					end)[1].text
				end
			end
			return ""
		end
		assert(string.find(textOf("sewer", "sewer.logs", "SewerLogs", "10100000"), "2 of 8 pages found", 1, true))
		assert(string.find(textOf("icecave", "ice.keeps", "IceKeeps", "111000"), "3 of 6 keepsakes found", 1, true))
	end)

	test("maphints: everyday quests show at their giver, then their next step, each on its own land's map", function()
		for _, q in Quests.LIST do
			if q.secret or not q.giver then
				continue
			end
			for step = 1, #q.steps + 1 do
				local seen = nil
				for _, h in Hints.quests({ [q.id] = step }) do
					if h.id == q.id then
						seen = h
					end
				end
				assert(seen, `{q.id} step {step} isn't on the map`)
				local px, py = on(seen)
				assert(px > 0 and px < 1 and py > 0 and py < 1, `{q.id} step {step} is off the {seen.region} map`)
				assert(#seen.text > 0)
			end
		end
	end)

	test("maphints: every place and secret is on its land's map, and every warp has a spot", function()
		for _, p in Places.LIST do
			local r = Regions.at(p.x, p.z)
			local px, py = Regions.point(r, p.x, p.z)
			assert(px > 0 and px < 1 and py > 0 and py < 1, `{p.id} is off the {r.id} map`)
		end
		for _, r in Regions.LIST do
			if r.place then
				local s = Places.spot(r.place)
				assert(s and Regions.at(s.x, s.z).id == r.id, `{r.id}'s own pin isn't on it`)
			end
		end
		local stops = Hints.stops(Places, function()
			return true
		end)
		local warps = 0
		for _, p in Places.LIST do
			warps += if p.warp then 1 else 0
			if p.warp then
				assert(Places.spot(p.id), `{p.id} can be warped to, but has no spot`)
			end
		end
		for _, sec in Places.SECRETS do
			assert(Places.secretSpot(sec.id), `{sec.id} has no way in to warp to`)
		end
		assert(#stops >= warps, "every warp is a stop")
	end)

	test("maphints: the warp offered is the nearest one they've found, and none when they're about there", function()
		local shack = Quests.byId.cata1.steps[1]
		local function only(ids)
			return function(id)
				return not Places.FINDABLE[id] or table.find(ids, id) ~= nil
			end
		end
		local stop = Hints.nearest(Hints.stops(Places, only({})), shack.x, shack.z, 0, 0)
		assert(stop, "a warp toward the shack")
		for _, s in Hints.stops(Places, only({})) do
			assert((s.x - shack.x) ^ 2 + (s.z - shack.z) ^ 2 >= (stop.x - shack.x) ^ 2 + (stop.z - shack.z) ^ 2 - 1)
			assert(s.to ~= "place:meridian" and s.to ~= "secret:sewer", `{s.to} isn't found yet`)
		end
		assert(Hints.nearest(Hints.stops(Places, only({})), shack.x, shack.z, shack.x + 100, shack.z) == nil)
	end)

	test("maphints: the Breakaway's last sighting is on the map for everyone, near where it is", function()
		local B = require("../src/shared/Breakaway")
		local day = 20000
		for k, p in B.PLACES do
			local w = B.way(k)
			for _, mode in { "roam", "bolt", "travel", "gone" } do
				for _, s in { 0, w.len * 0.4, -w.len * 0.3 } do
					local info = { Place = k, S = math.floor(s), Mode = mode }
					local h = Hints.wild(function(n)
						return (info :: any)[n]
					end, function()
						return nil
					end, 1000, day)
					assert(h and h.r and h.region, p.name)
					local to = if mode == "travel" then k % 5 + 1 else k
					local x, _, z = B.at(B.way(to), if mode == "travel" then 0 else s)
					assert(math.sqrt((h.x - x) ^ 2 + (h.z - z) ^ 2) < h.r + 1500, `{p.name} {mode} circle is far off`)
					assert(string.find(h.text, B.PLACES[to].name, 1, true), h.text)
				end
			end
		end
		local h = Hints.wild(function(n)
			return ({ Place = 2, S = 0, Mode = "roam" } :: any)[n]
		end, function()
			return B.encode({ [B.DAY_KEY] = day, [B.linkKey(1)] = 1 })
		end, 1000, day)
		assert(string.find(h.text, "tomorrow", 1, true), h.text)
	end)

	test("maphints: the Citywide Mystery shows once its board's been read, till it's solved", function()
		local Zero = require("../src/shared/LineZero")
		assert(Hints.mystery(nil, 0) == nil)
		assert(Hints.mystery({ live = 1, solved = {}, seen = 0 }, Zero.START) == nil, "not before they've seen the board")
		local h = Hints.mystery({ live = 1, solved = {}, seen = 1 }, Zero.START)
		assert(h and h.name == Zero.CLUES[1].name and h.r)
		assert(Hints.mystery({ live = 1, solved = { true }, seen = 1 }, Zero.START) == nil)
	end)
end
