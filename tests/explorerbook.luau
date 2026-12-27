--!nocheck
-- Tests for the Explorer's Book (Kegan's pick, 2026-12-23): shared/ExplorerBook (the pages, how
-- each is found, the prizes) and server/ExplorerBook (stamping, paying once, saving, merging with
-- another server's book), in memory. Every page must have a chapter, a hint, an icon and a way to
-- be found that really exists in the game, and the prizes must be Kegan's approved numbers.

local Book = require("../src/shared/ExplorerBook")
local Server = require("../src/server/ExplorerBook")
local Places = require("../src/shared/Places")
local Quests = require("../src/shared/SideQuests")
local Keys = require("../src/shared/GoldenKeys")
local RollOdds = require("../src/shared/RollOdds")

-- A DataStore kept in a table.
local function memStore()
	local data = {}
	return {
		data = data,
		GetAsync = function(_, key)
			return data[key]
		end,
		UpdateAsync = function(_, key, fn)
			data[key] = fn(data[key])
			return data[key]
		end,
	}
end

-- Facts that find every page (the bonus ones too, unless noBonus).
local function everything(noBonus)
	local f = { places = {}, quests = {}, keys = {}, ranks = {}, flags = {} }
	for _, p in Book.PAGES do
		local k = p.how.key
		if p.how.kind == "place" then
			f.places[k] = true
		elseif p.how.kind == "quest" then
			f.quests[k] = Book.DONE
		elseif p.how.kind == "key" then
			f.keys[k] = true
		elseif p.how.kind == "rank" and not (noBonus and p.bonus) then
			f.ranks[k] = true
		elseif p.how.kind == "flag" then
			f.flags[k] = true
		end
	end
	return f
end

-- Sets every flag page's flag (Endless Depths...) on server book s for user id.
local function flagAll(s, id)
	for _, p in Book.PAGES do
		if p.how.kind == "flag" then
			s:flag(id, p.how.key)
		end
	end
end

-- A payer that records every payment.
local function payer()
	local paid = {}
	return paid, function(_, prize)
		table.insert(paid, prize)
		return true
	end
end

-- How many Fish Book pages there are, and with the Case Files' (free chapters: no coins, no NEW
-- PAGE card, not in the whole book's count).
local function fishPages()
	local n = 0
	for _, p in Book.PAGES do
		if p.chapter == "fish" then
			n += 1
		end
	end
	return n
end
local function freePages()
	local n = 0
	for _, p in Book.PAGES do
		if p.chapter == "fish" or p.chapter == "cases" then
			n += 1
		end
	end
	return n
end

local function sum(list, field)
	local n = 0
	for _, p in list do
		n += p[field] or 0
	end
	return n
end

return function(test)
	test("explorer's book: every page has a chapter, a name, a hint, an icon and a real way to be found", function()
		local ids, chapters = {}, {}
		for _, c in Book.CHAPTERS do
			chapters[c.id] = 0
			assert(c.name ~= "" and c.icon ~= "" and string.match(c.color, "^#%x%x%x%x%x%x$"), `chapter {c.id}`)
		end
		local quests = {}
		for _, q in Quests.LIST do
			quests[q.id] = q
		end
		local ranks = {}
		for _, t in RollOdds.TIERS do
			ranks[string.lower(t.name)] = true
		end
		for _, p in Book.PAGES do
			assert(not ids[p.id], `duplicate page {p.id}`)
			assert(not string.find(p.id, "[,=]"), `page id {p.id} can't be saved`)
			ids[p.id] = true
			assert(chapters[p.chapter], `{p.id}: unknown chapter {p.chapter}`)
			chapters[p.chapter] += 1
			assert(type(p.name) == "string" and #p.name >= 3, `{p.id}: name`)
			assert(type(p.hint) == "string" and #p.hint > 10, `{p.id}: hint`)
			assert(type(p.icon) == "string" and #p.icon > 0, `{p.id}: icon`)
			assert(not string.find(p.name .. p.hint, "·"), `{p.id}: no middle dots`)
			local k = p.how.key
			if p.how.kind == "place" then
				assert(Places.get(k), `{p.id}: no place {k}`)
			elseif p.how.kind == "quest" then
				assert(quests[k], `{p.id}: no side quest {k}`)
				-- Secrets chapter = secret quests, Side Quests chapter = the rest. (The mystery's cases have
				-- a chapter of their own.)
				assert(p.chapter == "cases" or (p.chapter == "secrets") == (quests[k].secret == true), `{p.id}: wrong chapter for its quest`)
			elseif p.how.kind == "key" then
				assert(Keys.byId[k], `{p.id}: no golden key {k}`)
			elseif p.how.kind == "rank" then
				assert(ranks[k], `{p.id}: no Lucky Roll tier {k}`)
			else
				assert(p.how.kind == "flag" and #k > 0 and #k <= 64, `{p.id}: unknown kind {p.how.kind}`)
			end
			if p.bonus then
				assert(p.gems and p.gems > 0, `{p.id}: a bonus page pays gems`)
			end
		end
		for id, n in chapters do
			assert(n > 0, `chapter {id} has no pages`)
		end
	end)

	test("explorer's book: every place, side quest, secret and golden key has its page", function()
		local has = {}
		for _, p in Book.PAGES do
			has[p.how.kind .. ":" .. p.how.key] = true
		end
		-- (The ~75 farms are one big countryside, not pages of their own.)
		for _, pl in Places.LIST do
			assert(string.sub(pl.id, 1, 5) == "farm_" or has["place:" .. pl.id], `no page for place {pl.id}`)
		end
		for _, q in Quests.LIST do
			-- (The story's missions get a chapter of their own with the story's last part.)
			if q.story then
				continue
			end
			assert(has["quest:" .. q.id], `no page for quest {q.id}`)
		end
		for _, k in Keys.LIST do
			assert(has["key:" .. k.id], `no page for key {k.id}`)
		end
		local got, total = Book.total({})
		assert(got == 0 and total == #Book.PAGES - 4 - freePages(), `{total} pages to find (4 bonus, the Fish Book and the Case Files left out)`)
	end)

	test("explorer's book: Kegan's approved prizes", function()
		assert(Book.PAGE_COINS == 2500, "2,500 coins a page")
		local want = {
			places = { 50000, 500, "Globetrotter" },
			secrets = { 500000, 5000, "Secret Keeper" },
			quests = { 150000, 1500, "Good Neighbour" },
			keys = { 100000, 1000, nil },
			rare = { 75000, 750, "Lucky Hand" },
		}
		for _, c in Book.CHAPTERS do
			if c.free then
				assert((c.id == "fish" or c.id == "cases") and c.prize == nil, "only the Fish Book and the Case Files are free, with no prize")
				continue
			end
			local w = want[c.id]
			-- (The Story's chapter has no prize of its own: shared/Story's chapters pay theirs.)
			if c.id == "story" then
				assert(c.prize == nil, "the Story chapter pays nothing of its own")
				continue
			end
			assert(w and c.prize.coins == w[1] and c.prize.gems == w[2] and c.prize.title == w[3], `chapter {c.id} prize`)
		end
		local b = Book.BOOK
		assert(b.coins == 1000000 and b.gems == 10000 and b.title == "Master Explorer" and b.car == "wayfinder" and b.aura == "wayfinder", "the book prize")
		local bonus = {}
		for _, p in Book.PAGES do
			if p.bonus then
				bonus[p.how.key] = p.gems
			end
		end
		assert(bonus.mythic == 1000 and bonus.celestial == 2500 and bonus.divine == 5000 and bonus.ethereal == 10000, "bonus page gems")
	end)

	test("explorer's book: the Wayfinder aura is a secret x2 aura that's never rolled", function()
		local aura
		for _, a in RollOdds.SECRET_AURAS do
			if a.id == "wayfinder" then
				aura = a
			end
		end
		assert(aura and aura.luck == 2 and aura.x == 0 and aura.name == "Wayfinder", "the Wayfinder aura")
		for _, tier in RollOdds.AURA_TIERS do
			assert(not table.find(tier.cars, "wayfinder"), "rollable")
		end
		assert(RollOdds.AURA_NAMES.wayfinder == "Wayfinder", "the aura's name")
	end)

	test("explorer's book: found pages, counts, encode/decode", function()
		local found = Book.found(everything())
		local n = 0
		for _ in found do
			n += 1
		end
		assert(n == #Book.PAGES, `{n} of {#Book.PAGES} found`)
		assert(Book.done(found), "everything found = done")
		local noBonus = Book.found(everything(true))
		assert(Book.done(noBonus), "the bonus pages aren't needed")
		-- An unfinished quest doesn't count; a finished one does.
		local q = Book.PAGES[1]
		for _, p in Book.PAGES do
			if p.how.kind == "quest" then
				q = p
				break
			end
		end
		assert(not Book.has(q, { quests = { [q.how.key] = 3 } }), "half done")
		assert(Book.has(q, { quests = { [q.how.key] = Book.DONE } }), "done")
		local pages = { [Book.PAGES[1].id] = 1700000000, [Book.PAGES[2].id] = 1700000100 }
		local back = Book.decode(Book.encode(pages))
		assert(back[Book.PAGES[1].id] == 1700000000 and back[Book.PAGES[2].id] == 1700000100, "round trip")
		assert(next(Book.decode(nil)) == nil and next(Book.decode("junk,,=")) == nil, "bad text")
	end)

	test("explorer's book: each page, chapter and the book is paid exactly once", function()
		local paid, pay = payer()
		local s = Server.new(memStore(), pay, function()
			return 1000
		end)
		s:load(1)
		-- A first place: one page.
		local got = s:check(1, { places = { motorrow = true } })
		assert(got and #got.pages == 1 and got.coins == 2500 and #got.prizes == 0, "first page")
		assert(s:check(1, { places = { motorrow = true } }) == nil, "nothing new = nothing paid")
		-- Everything at once (but the bonus pages): every page, then 5 chapters and the book.
		flagAll(s, 1)
		got = s:check(1, everything(true))
		local total = #Book.PAGES - 4 - freePages()
		assert(#got.pages == total - 1, `{#got.pages} new pages`)
		assert(#got.prizes == 6 and got.prizes[6] == "book", "5 chapters, then the book")
		local coins = 2500 * total + 50000 + 500000 + 150000 + 100000 + 75000 + 1000000
		assert(sum(paid, "coins") == coins, `paid {sum(paid, "coins")} coins`)
		assert(sum(paid, "gems") == 500 + 5000 + 1500 + 1000 + 750 + 10000, "gems")
		local cars = 0
		for _, p in paid do
			if p.car then
				cars += 1
				assert(p.car == "wayfinder" and p.aura == "wayfinder" and p.title == "Master Explorer", "the book prize")
			end
		end
		assert(cars == 1, "one Wayfinder")
		assert(s:check(1, everything(true)) == nil, "again = nothing")
		-- A bonus page later: its gems and its coins, no chapter again.
		got = s:check(1, { ranks = { mythic = true } })
		assert(got.gems == 1000 and got.coins == 2500 and #got.prizes == 0, "bonus page")
	end)

	test("explorer's book: a failed payment is tried again, and no prize comes before its pages", function()
		local ok = false
		local paid = {}
		local s = Server.new(nil, function(_, prize)
			if ok then
				table.insert(paid, prize)
			end
			return ok
		end, os.time)
		s:load(7)
		flagAll(s, 7)
		local got = s:check(7, everything(true))
		assert(got and got.coins == 0 and #got.prizes == 0, "nothing paid yet")
		ok = true
		got = s:check(7, everything(true))
		assert(#got.pages == 0 and got.coins > 0 and #got.prizes == 6, "paid on the next check")
		assert(paid[1].coins == 2500 * (#Book.PAGES - 4 - freePages()) and not paid[1].title, "the pages come first")
	end)

	test("explorer's book: old finds count (backfill) and places come from the server's own visits", function()
		local paid, pay = payer()
		local s = Server.new(nil, pay, os.time)
		s:load(3)
		assert(s:visit(3, "dragway") and not s:visit(3, "dragway"), "visit once")
		local got = s:check(3, { quests = { cows = Book.DONE }, keys = { [Keys.LIST[1].id] = true } })
		assert(#got.pages == 3 and got.coins == 7500, "a quest done before the book, a key, a visit")
		assert(#paid == 1, "one payment for all the pages")
		-- Flag pages (other systems).
		assert(s:flag(3, "depths.10") and not s:flag(3, "depths.10"), "flag once")
	end)

	test("explorer's book: saving merges with another server and never pays twice", function()
		local store = memStore()
		local paidA, payA = payer()
		local a = Server.new(store, payA, function()
			return 500
		end)
		a:load(9)
		a:check(9, { places = { motorrow = true, dragway = true } })
		a:read(9)
		assert(a:write(9), "write")
		-- Another server with its own find, written after.
		local paidB, payB = payer()
		local b = Server.new(store, payB, function()
			return 900
		end)
		b:load(9)
		local got = b:check(9, { places = { motorrow = true, dragway = true, raceway = true } })
		assert(#got.pages == 1 and got.coins == 2500, "only the new page is paid on the second server")
		assert(#paidA == 1 and #paidB == 1, "one payment each")
		b:write(9)
		local rec = Server.clean(store.data.u_9)
		assert(rec.pages["place:motorrow"] == 500 and rec.pages["place:raceway"] == 900, "first stamp kept")
		assert(rec.paid["page:place:raceway"] and rec.seen == 500, "ledger and NEW stamp saved")
		-- clean() throws out junk and pages that don't exist.
		local c = Server.clean({ pages = { ["place:nowhere"] = 1, ["place:dragway"] = "x" }, paid = { [1] = true, ok = "yes" }, seen = "z" })
		assert(c.pages["place:nowhere"] == nil and c.pages["place:dragway"] == 0 and next(c.paid) == nil and c.seen == 0, "clean")
	end)

	test("explorer's book: a failed read pays nothing until a read works", function()
		local paid, pay = payer()
		local broken = {
			GetAsync = function()
				error("DataStore down")
			end,
			UpdateAsync = function()
				error("DataStore down")
			end,
		}
		local s = Server.new(broken, pay, os.time)
		assert(not s:load(4), "load fails")
		assert(s:check(4, everything()) == nil and #paid == 0, "nothing paid")
		assert(s:write(4), "nothing written over the stored book")
	end)

	test("explorer's book: new pages can be added (for new places)", function()
		local before = #Book.PAGES
		Book.add({ id = "test:island", chapter = "places", name = "Test Island", icon = "🏝️", hint = "Somewhere warm out at sea", how = { kind = "flag", key = "island.found" } })
		assert(#Book.PAGES == before + 1 and Book.get("test:island"), "added")
		assert(Book.has(Book.get("test:island"), { flags = { ["island.found"] = true } }), "found by its flag")
		assert(not pcall(Book.add, { id = "test:island", chapter = "places", name = "x", icon = "x", hint = "x", how = { kind = "flag", key = "x" } }), "no duplicate ids")
		table.remove(Book.PAGES)
	end)
	test("explorer's book: the Fish Book's pages pay nothing and show no NEW PAGE card", function()
		local Fishing = require("../src/shared/Fishing")
		local open = 0
		for _, spot in Fishing.SPOTS do
			if spot.open then
				open += #Fishing.fishAt(spot.id)
			end
		end
		assert(fishPages() == open and open > 0, `{fishPages()} fish pages for {open} fish at open spots`)
		for _, p in Book.PAGES do
			if p.chapter == "fish" then
				assert(p.fish and Fishing.fish(p.fish) and p.how.kind == "flag" and p.how.key == Fishing.flag(p.fish), `page {p.id}`)
			end
		end
		local paid, pay = payer()
		local s = Server.new(nil, pay, os.time)
		s:load(9)
		local first = Fishing.fishAt("lake")[1]
		s:flag(9, Fishing.flag(first.id))
		local got = s:check(9, {})
		-- Something changed (so the book's saved and shown), but quietly: no card, no coins.
		assert(got and got.quiet and #got.pages == 0 and got.coins == 0, "a quiet change: no card, no coins")
		assert(s:check(9, {}) == nil, "and nothing the second time")
		assert(#paid == 0, "nothing paid")
		local rec = s.recs[9]
		assert(rec.pages["fish:" .. first.id], "the page is kept")
		local g, t = Book.count("fish", rec.pages)
		assert(g == 1 and t == open, "the chapter counts it")
		local bg = Book.total(rec.pages)
		assert(bg == 0, "the whole book doesn't")
	end)
end
