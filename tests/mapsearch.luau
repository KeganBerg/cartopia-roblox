--!nocheck
-- The search on the maps (shared/MapSearch): everything's in it, found by its name, and the secrets
-- aren't until they've been found.
return function(test)
	local Search = require("../src/shared/MapSearch")
	local Places = require("../src/shared/Places")
	local Regions = require("../src/shared/MapRegions")
	local Interiors = require("../src/shared/Interiors")

	local function open(e)
		return e.secret == nil
	end
	local all = Search.build()
	local hub = { x = 0, z = 0 }

	local function first(q, me)
		local r = Search.search(q, me or { x = -5000, z = -9000 }, open)
		return r[1], r
	end

	test("mapsearch: the whole list is made, every entry sound", function()
		assert(Search.failed == nil, Search.failed)
		assert(#all > 3100, `only {#all}`)
		local ids = {}
		for _, e in all do
			assert(not ids[e.id], `two are {e.id}`)
			ids[e.id] = true
			assert(#e.name > 1 and #e.what > 1 and #e.icon > 0, e.id)
			assert(e.x == e.x and e.z == e.z, `{e.id} is nowhere`)
			local px, py = Regions.point(Regions.byId[e.region], e.x, e.z)
			assert(px > 0 and px < 1 and py > -0.015 and py < 1, `{e.name} is off the {e.region} map ({px}, {py})`)
			assert(not string.find(e.name .. e.what, "·", 1, true), e.name)
		end
	end)

	test("mapsearch: every shop and every place is found by its own name", function()
		for i, e in all do
			-- (A fifth of Velora's shops, and all the rest: each search reads the whole list.)
			if e.shop and string.sub(e.id, 1, 5) == "shop:" and i % 5 ~= 0 then
				continue
			end
			local r = Search.search(e.name, { x = e.x, z = e.z }, function()
				return true
			end)
			assert(r[1] and r[1].title == e.title, `{e.name} finds {r[1] and r[1].name}`)
		end
	end)

	test("mapsearch: the shops in Kegan's picture", function()
		assert(first("ivy's flowers").name == "Ivy's Flowers")
		assert(first("ivys").name == "Ivy's Flowers")
		assert(first("zigzag").name == "Zigzag Spire")
		assert(first("ZIGZAG SPIRE").what == "Tower")
		assert(first("china town").name == "Chinatown")
		assert(first("zigzga").name == "Zigzag Spire", "a slip of the finger")
	end)

	test("mapsearch: what a shop sells finds the nearest one", function()
		local e, r = first("flowers", { x = -5189, z = -9248 })
		assert(e and #r >= 10)
		for _, q in { "gas", "bank", "pizza", "hotel", "sushi", "car wash", "subway", "hospital", "farm" } do
			assert(first(q), `nothing for {q}`)
		end
	end)

	test("mapsearch: every place on the maps is in it, and every kind of shop has a name", function()
		local byId = {}
		for _, e in all do
			byId[e.id] = e
		end
		for _, p in Places.LIST do
			assert(byId[`place:{p.id}`], `{p.name} can't be found`)
		end
		for kind in Interiors.KINDS do
			assert(Search.KINDS[kind] or string.sub(kind, 1, 2) == "55", `{kind} has no name`)
		end
	end)

	test("mapsearch: secrets stay out until they're found", function()
		for _, sec in Places.SECRETS do
			for _, e in Search.search(sec.name, hub, open) do
				assert(e.secret == nil and e.name ~= sec.name, `{sec.name} is given away`)
			end
		end
		for _, e in Search.search("secret", hub, open) do
			error(`{e.name} says it's a secret`)
		end
		local e = Search.search("under velora", hub, function(e)
			return e.secret == nil or e.secret == "sewer"
		end)[1]
		assert(e and e.secret == "sewer")
	end)

	test("mapsearch: what each shop is, in Spanish and Portuguese too", function()
		local find = require("../src/shared/I18nExtra").find
		for _, e in all do
			if e.shop then
				assert(find.es[e.what] and find.pt[e.what], `{e.what} isn't translated`)
			end
		end
		Search.forget()
		Search.build(nil, function(en)
			return find.es[en] or en
		end)
		assert(first("floreria").what == "Flower shop")
		Search.forget()
		all = Search.build()
	end)

	test("mapsearch: each quick button finds its nearest", function()
		local I = require("../src/shared/I18nExtra").find
		local me = { x = -5189, z = -9248 }
		for _, g in Search.GROUPS do
			local got = Search.near(g.id, me, function()
				return true
			end)
			assert(#got >= 3, `{g.name}: {#got}`)
			assert(I.es[g.name] and I.pt[g.name], g.name)
			local last = 0
			for _, e in got do
				assert(e.group == g.id)
				local d = (e.x - me.x) ^ 2 + (e.z - me.z) ^ 2
				assert(d >= last, `{g.name}: {e.name} is out of order`)
				last = d
			end
		end
	end)

	test("mapsearch: odd typing is harmless", function()
		for _, q in { "", "   ", "%", "((", "[a", "é", "🌵", "'", string.rep("a", 200) } do
			Search.search(q, hub, open)
		end
		assert(#Search.search("zzzzqqq", hub, open) == 0)
		assert(Search.words("Café Ñandú’s  No. 5!") == "cafe nandus no 5", Search.words("Café Ñandú’s  No. 5!"))
		assert(Search.titled("PETE'S HOUSE OF THE RISING BUN") == "Pete's House of the Rising Bun")
		assert(Search.titled("the cherry bomb oven") == "The Cherry Bomb Oven")
		assert(Search.titled("Sugar Hill Paper & Ink") == "Sugar Hill Paper & Ink")
	end)
end
