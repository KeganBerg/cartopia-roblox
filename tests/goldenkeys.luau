--!nocheck
-- Tests for Golden Keys: shared/GoldenKeys (the spots, the attribute text) and server/GoldenKeys
-- (reaching a key, saving, merging with another server's finds), in memory.

local Keys = require("../src/shared/GoldenKeys")
local Server = require("../src/server/GoldenKeys")
local Landscape = require("../src/shared/Landscape")
local StuntPark = require("../src/shared/StuntPark")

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

return function(test)
	test("golden keys: 20 keys, unique ids, every area known", function()
		assert(Keys.TOTAL == 20, `{Keys.TOTAL} keys`)
		local ids, areas = {}, {}
		for _, a in Keys.AREAS do
			areas[a] = 0
		end
		for _, k in Keys.LIST do
			assert(not ids[k.id], `duplicate id {k.id}`)
			assert(not string.find(k.id, ","), `id {k.id} has a comma`)
			ids[k.id] = true
			assert(areas[k.area], `unknown area {k.area}`)
			areas[k.area] += 1
			assert(#k.hint > 8, `hint for {k.id}`)
		end
		for a, n in areas do
			assert(n > 0, `no keys in {a}`)
		end
	end)

	test("golden keys: countryside keys sit just over the ground, inside the world", function()
		for _, k in Keys.LIST do
			local x, y, z = Keys.at(k)
			if not k.y then
				assert(Landscape.inside(x, z), `{k.id} is outside the countryside band`)
				assert(math.max(math.abs(x), math.abs(z)) < Landscape.REACH - 60, `{k.id} is too near the world's edge`)
				local h = Landscape.sample(x, z).h
				assert(y > h + 2 and y < h + 6, `{k.id} floats at {y - h}`)
				if k.id ~= "lakebed" then
					assert(h > Landscape.WATER + 1, `{k.id} is under water`)
				end
			end
		end
		local _, y = Keys.at(Keys.byId.lakebed)
		assert(y < Landscape.WATER - 6, `the lake bed key is at {y}`)
		local _, peak = Keys.at(Keys.byId.summit)
		assert(peak > 350, `the summit key is only {peak} up`)
	end)

	test("golden keys: stunt park keys float in the air, clear of the pad", function()
		for _, k in Keys.LIST do
			local x, y, z = Keys.at(k)
			if StuntPark.inside(x, z) then
				assert(k.air, `{k.id} sits on the stunt park's pad`)
				assert(y > StuntPark.TOP + 30, `{k.id} is only {y} up`)
			end
		end
	end)

	test("golden keys: the attribute text round trip", function()
		local text = Keys.encode({ summit = 1, pass = 2, nope = 3 })
		assert(text == "pass,summit", text)
		local back = Keys.decode(text .. ",nope")
		assert(back.pass and back.summit and not back.nope, "decode")
		assert(Keys.count(back) == 2, "count")
		assert(next(Keys.decode(nil)) == nil and next(Keys.decode("")) == nil, "empty")
	end)

	test("golden keys: reached only up close, once, after loading", function()
		local s = Server.new(nil, function()
			return 100
		end)
		local x, y, z = Keys.at(Keys.byId.pass)
		assert(#s:touch(1, x, y, z) == 0, "not loaded yet")
		s:load(1)
		assert(#s:touch(1, x + 30, y, z) == 0, "too far")
		local got = s:touch(1, x + 3, y - 2, z)
		assert(#got == 1 and got[1].id == "pass", "found")
		assert(#s:touch(1, x, y, z) == 0, "only once")
		assert(s:text(1) == "pass", s:text(1))
		local mx, my, mz = Keys.at(Keys.byId.mega)
		assert(#s:touch(1, mx + 12, my, mz) == 1, "air keys are easier to catch")
		assert(not s:complete(1), "not all")
		for _, k in Keys.LIST do
			s:touch(1, Keys.at(k))
		end
		assert(s:complete(1), "all found")
	end)

	test("golden keys: saved, and merged with another server's finds", function()
		local store = memStore()
		local a = Server.new(store, function()
			return 5
		end)
		a:load(7)
		a:touch(7, Keys.at(Keys.byId.summit))
		a:write(7)
		-- Another server finds a different key meanwhile, from a load before that write.
		local b = Server.new(store, function()
			return 6
		end)
		b.found[7] = { lakebed = 6 }
		b.loaded[7] = true
		b:write(7)
		local saved = store.data.u_7.found
		assert(saved.summit == 5 and saved.lakebed == 6, "both kept")
		local c = Server.new(store, os.time)
		c:load(7)
		assert(c:text(7) == "summit,lakebed", c:text(7))
		-- A failing store still lets them play.
		local broken = Server.new({ GetAsync = function()
			error("down")
		end, UpdateAsync = function()
			error("down")
		end }, os.time)
		broken:load(8)
		assert(#broken:touch(8, Keys.at(Keys.byId.pass)) == 1, "found without the store")
		assert(broken:write(8) == false, "write fails quietly")
	end)
end
