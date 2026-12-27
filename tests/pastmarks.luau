--!nocheck
-- What a player leaves behind in 1955 (shared/PastMarks, server/PastCase) and what it changes in
-- today's Old Town (shared/OldTown).
return function(test)
	local Marks = require("../src/shared/PastMarks")
	local Case = require("../src/shared/PastCase")
	local Server = require("../src/server/PastCase")
	local Past = require("../src/shared/Past")
	local Park = require("../src/shared/OldTown")
	local Metro = require("../src/shared/Metro")

	local function game(where)
		local sq = { loaded = { [1] = true }, state = { [1] = {} } }
		function sq:mark(uid, key, value)
			if (self.state[uid][key] or -math.huge) >= value then
				return false
			end
			self.state[uid][key] = value
			return true
		end
		return Server.new({ sideQuests = sq, at = function(what)
			return where[what] == true
		end }), sq
	end

	test("pastmarks: there and back as text, nothing made up", function()
		for _, text in { "", "neon3", "home,neon6,oak,name", "oak" } do
			local m = Marks.decode(text)
			local st = {}
			if m.home then
				st["past55.home"] = 1
			end
			if m.neon then
				st[Marks.KEYS.neon] = Marks.nextNeon(nil, m.neon)
			end
			for _, id in { "oak", "name" } do
				if m[id] then
					st[Marks.KEYS[id]] = 1
				end
			end
			assert(Marks.encode(st) == text, text)
		end
		assert(Marks.decode("neon9").neon == nil and Marks.decode("neon0").neon == nil)
	end)

	test("pastmarks: the neon changes as often as they like, to any color, though saves only count up", function()
		local s = game({ neon = true })
		local st = s:state(1)
		assert(s:act(1, "neon", 2, 0, 0, 0, 0) == nil, "before they've met Dottie")
		st[Case.key("met")] = 1
		local last = 0
		for _, k in { 5, 2, 2, 6, 1 } do
			assert(s:act(1, "neon", k, 0, 0, 0, 0) == "ok")
			assert(Marks.neonOf(st[Marks.KEYS.neon]) == k and st[Marks.KEYS.neon] > last)
			last = st[Marks.KEYS.neon]
		end
		for _, bad in { 0, 7, 1.5, "2" } do
			assert(s:act(1, "neon", bad, 0, 0, 0, 0) == nil, tostring(bad))
		end
	end)

	test("pastmarks: the tree and the name once each, and only from where they are", function()
		local at = {}
		local s = game(at)
		s:state(1)[Case.key("met")] = 1
		assert(s:act(1, "plant", nil, 0, 0, 0, 0) == nil and s:act(1, "sign", nil, 0, 0, 0, 0) == nil)
		at.sapling, at.cement = true, true
		assert(s:act(1, "plant", nil, 0, 0, 0, 0) == "ok" and s:act(1, "plant", nil, 0, 0, 0, 0) == nil)
		assert(s:act(1, "sign", nil, 0, 0, 0, 0) == "ok" and s:act(1, "sign", nil, 0, 0, 0, 0) == nil)
		assert(Marks.encode(s:state(1)) == "oak,name")
	end)

	test("pastmarks: driven home counts as having heard of it from June", function()
		local s = game({})
		local st = s:state(1)
		for _, id in Case.KEYS do
			if id ~= "home" then
				st[Case.key(id)] = 1
			end
		end
		assert(s:home(1) and st["past55.june"] == 1 and st["past55.home"] == 1)
		assert(not s:home(1), "the once")
	end)

	test("past55: the secret's three steps, each done by its flag, in any order they come", function()
		local Quests = require("../src/shared/SideQuests")
		local q = Quests.byId.past55
		if not Past.OPEN then
			assert(not q, "not before it's open")
			return
		end
		local Places = require("../src/shared/Places")
		local Book = require("../src/shared/ExplorerBook")
		assert(q.secret and q.title == "Time Traveler" and #q.steps == 3)
		assert(Places.FINDABLE.past55 and Places.secretSpot("past55").drive == 1)
		assert(Places.entered("past55", Past.X, Past.Y + 3, Past.Z) and not Places.entered("past55", 0, 3, 0))
		local page = 0
		for _, p in Book.PAGES do
			page += if p.id == "secret:past55" then 1 else 0
		end
		assert(page == 1)
		local function step(progress, flags)
			for _, c in Quests.move(progress, 0, 0, 0, flags) do
				if c.id == "past55" then
					return c.step, c.event
				end
			end
			return nil
		end
		assert(step({}, {}) == nil)
		assert(step({}, { ["past55.june"] = true }) == 2)
		assert(step({}, { ["past55.in"] = true }) == 3, "found the road without ever meeting June")
		assert(step({ past55 = 2 }, { ["past55.june"] = true, ["past55.in"] = true }) == 3)
		local s, e = step({ past55 = 3 }, { ["past55.june"] = true, ["past55.in"] = true, ["past55.home"] = true })
		assert(s == Quests.DONE and e == "finish")
	end)

	test("oldtown: nothing of it till the secret's open", function()
		if Past.OPEN then
			return
		end
		assert(#Park.spots() == 0 and #Park.units() == 0 and Park.clear(18, 2, 50, 50))
	end)

	test("oldtown: before and after, each player's own", function()
		local was = Past.OPEN
		Past.OPEN = true
		local ok, err = pcall(function()
			local list = Park.spots()
			assert(#list == 3)
			local function words(text)
				Marks.set(text, "SOMEONE")
				local all = {}
				for _, s in list do
					for _, p in s.make() do
						if p.text then
							table.insert(all, p.text)
						end
					end
				end
				return table.concat(all, "|")
			end
			local before = words("neon2,oak,name")
			assert(string.find(before, "CLOSED") and not string.find(before, "SOMEONE") and not string.find(before, "DOTTIE"))
			assert(not Park.units()[1].shown())
			local v = list[1].version()
			local after = words("home,neon2,oak,name")
			assert(list[1].version() ~= v, "drawn again when it changes")
			assert(string.find(after, "DOTTIE QUILL") and string.find(after, "OPEN LATE") and not string.find(after, "CLOSED"))
			assert(select(2, string.gsub(after, "SOMEONE", "")) == 2, "their name on the oak and in the cement")
			assert(Park.units()[1].shown())
			local neon = 0
			for _, p in Park.diner() do
				neon += if p.n == "EaveNeon" and p.c == Marks.NEON[2].c then 1 else 0
			end
			assert(neon > 0, "in the color they picked")
			assert(not string.find(words("home"), "SOMEONE"), "a tree nobody planted, a name nobody wrote")
			-- (June and where they're set down: in the park, near the base.)
			local jx, _, jz = Park.june()
			local hx, _, hz = Park.home()
			assert((jx - hx) ^ 2 + (jz - hz) ^ 2 < 60 ^ 2)
			assert(Server.at("june", nil, jx + 4, Metro.Y + 4, jz) and not Server.at("june", nil, jx + 40, Metro.Y + 4, jz))
			-- (It really is a park there, in Old Town.)
			assert(Metro.district(Park.U, Park.V) == "old")
		end)
		Past.OPEN = was
		Marks.set(nil, "")
		assert(ok, err)
	end)
end
