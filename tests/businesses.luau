-- Every business in Meridian City and Downtown Highvale is its own (shared/ShopNames, Storefront).
return function(test)
	local Metro = require("../src/shared/Metro")
	local Downtown = require("../src/shared/Downtown")
	local Landscape = require("../src/shared/Landscape")
	local ShopNames = require("../src/shared/ShopNames")

	local function all(): { { [string]: any } }
		local list = Metro.units()
		for _, u in Downtown.units(Landscape) do
			table.insert(list, u)
		end
		return list
	end

	test("businesses: no two shops anywhere share a name", function()
		local seen: { [string]: boolean } = {}
		local n = 0
		for _, u in all() do
			assert(type(u.name) == "string" and #u.name > 2, `{u.kind} has no name`)
			assert(not seen[u.name], `two shops are called {u.name}`)
			assert(not string.find(u.name, "%%"), `unfilled name {u.name}`)
			seen[u.name] = true
			n += 1
		end
		assert(n > 3000, `only {n} shops`)
	end)

	test("businesses: every kind has more names than shops", function()
		local count: { [string]: number } = {}
		for _, u in all() do
			count[u.kind] = (count[u.kind] or 0) + 1
		end
		for kind, c in count do
			assert(ShopNames.size(kind) > c, `{kind}: {c} shops, {ShopNames.size(kind)} names`)
		end
	end)

	test("businesses: a kind's names are all different", function()
		for kind in ShopNames.PATTERNS do
			local seen = {}
			for i = 0, ShopNames.size(kind) - 1 do
				local name = ShopNames.of(kind, i) :: string
				assert(not seen[name], `{kind}: {name} twice`)
				seen[name] = true
			end
		end
	end)

	test("businesses: every shop has its own key; flats over about one in six low-street shops", function()
		local Businesses = require("../src/shared/Businesses")
		local seen = {}
		local rows, flats = 0, 0
		for _, b in Businesses.all() do
			assert(not seen[b.key], `two businesses keyed {b.key}`)
			seen[b.key] = true
			if b.storeys then
				rows += 1
				assert(b.storeys >= 1 and b.storeys <= 5, `{b.name}: {b.storeys} storeys`)
			end
			if b.flat then
				flats += 1
				assert(b.flat.key == b.key, "flat on the wrong shop")
			end
		end
		assert(rows > 1200, `only {rows} shops with their own building`)
		assert(flats > 80 and flats < rows / 4, `{flats} flats over {rows} shops`)
		local ids, tiers = {}, {}
		for _, f in Businesses.flats() do
			assert(not ids[f.id], `flat {f.id} twice`)
			ids[f.id] = true
			tiers[f.tier] = true
			assert(f.ring.y > f.door.y + 15, "ring sits over the shop")
			-- The pad is on the sidewalk, out in front of the shop and off its door.
			local u, v = Metro.toCity(f.door.x, f.door.z)
			local ru, rv = Metro.toCity(f.ring.x, f.ring.z)
			assert(math.sqrt((u - ru) ^ 2 + (v - rv) ^ 2) > 5, "pad in front of the door")
			assert(Metro.district(u, v) ~= nil, "pad in the city")
			assert(f.room.w >= 18 and f.room.d >= 26, "room too small")
		end
		for _, t in { "loft", "cafe", "market", "neon", "duplex", "townhouse" } do
			assert(tiers[t], `no {t} flats`)
		end
	end)

	test("businesses: a low street's shops each have their own building, never the same height side by side", function()
		local Storefront = require("../src/shared/Storefront")
		local n = 0
		for _, b in Metro.blocks() do
			for _, l in b.lots do
				if l.row then
					local units = Storefront.units(l)
					for k = 2, #units do
						if units[k].face == units[k - 1].face then
							assert(l.storeys[k] ~= l.storeys[k - 1], "two shops side by side the same height")
						end
					end
					-- Its own buildings stand round its core, never one inside another.
					local own = {}
					for _, m in l.row do
						if m[7] then
							table.insert(own, m)
						end
					end
					for i = 1, #own do
						for j = i + 1, #own do
							local a, c = own[i], own[j]
							local ox = (a[3] + c[3]) / 2 - math.abs(a[5] - c[5])
							local oz = (a[4] + c[4]) / 2 - math.abs(a[6] - c[6])
							assert(ox < 0.01 or oz < 0.01, "two shop buildings overlap")
						end
					end
					n += 1
				end
			end
		end
		assert(n > 200, `only {n} low lots`)
	end)
end
