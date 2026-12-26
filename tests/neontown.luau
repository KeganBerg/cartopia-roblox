-- shared/NeonTown: where the Neon town theme's glowing lines go, and its place among the themes.
return function(test)
	local NeonTown = require("../src/shared/NeonTown")
	local cityLook = require("../src/shared/Game/cityLook")

	local function count(lines, kind)
		local n = 0
		for _, l in lines do
			if l.kind == kind then
				n += 1
			end
		end
		return n
	end

	test("neon town: the theme joins the others once, free, and the town accepts it", function()
		local before = #cityLook.COLOR_THEMES
		NeonTown.add(cityLook)
		NeonTown.add(cityLook)
		assert(#cityLook.COLOR_THEMES == before + 1)
		local t = cityLook.colorTheme("neon")
		assert(t and t.name == "Neon" and not t.locked)
		assert(cityLook.themeFor(nil, "neon", false) == t, "the whole town")
		assert(cityLook.themeFor(nil, "neon", true) == nil, "decorations keep their own colours")
		assert(cityLook.themeFor("neon", nil, true) == t, "a decoration painted by itself")
		table.remove(cityLook.COLOR_THEMES, before + 1)
	end)

	test("neon town: a building keeps its own look, other themes pass through", function()
		local a = NeonTown.own(NeonTown.THEME, "b12")
		assert(a.seed == "b12" and a.id == "neon" and NeonTown.THEME.seed == nil)
		local sand = { id = "sand" }
		assert(NeonTown.own(sand, "b12") == sand and NeonTown.own(nil, "b12") == nil)
	end)

	test("neon town: a shop gets one line round its roof and four up its corners", function()
		local shop = { { x = 0, y = 6.5, z = 0, w = 16, h = 13, d = 14 }, { x = 0, y = 13.6, z = 0, w = 17.6, h = 1.4, d = 15.6 } }
		local lines = NeonTown.plan(shop)
		assert(count(lines, "ring") == 1 and count(lines, "post") == 4)
		local ring = lines[1]
		assert(ring.w > 17.6 and ring.d > 15.6, "the line stands out round the roof slab")
		assert(math.abs(ring.y - 13.6) < 0.7, "at the roof slab")
	end)

	test("neon town: corner lines run past a ledge in one piece and meet the roof line", function()
		local shop = { { x = 0, y = 6.5, z = 0, w = 16, h = 13, d = 14 }, { x = 0, y = 13.6, z = 0, w = 17.6, h = 1.4, d = 15.6 } }
		table.insert(shop, { x = 0, y = 9, z = 0, w = 16.6, h = 0.5, d = 14.6 })
		local lines = NeonTown.plan(shop)
		assert(count(lines, "post") == 4)
		local ring
		for _, l in lines do
			if l.kind == "ring" then
				ring = l
			end
		end
		for _, l in lines do
			if l.kind == "post" then
				assert(math.abs(l.x) > 8.25 and math.abs(l.z) > 7.25, "out past the ledge")
				assert(math.abs(l.y + l.h / 2 - ring.y) < 0.01 and math.abs(l.y - l.h / 2) < 0.01, "from the ground to the roof line")
			end
		end
	end)

	test("neon town: corners inside another wing stay dark, and a building never gets a flood of lines", function()
		local wings = { { x = 0, y = 10, z = 0, w = 20, h = 20, d = 20 }, { x = 14, y = 9, z = 0, w = 12, h = 18, d = 30 } }
		for _, l in NeonTown.plan(wings) do
			if l.kind == "post" then
				for _, b in wings do
					assert(not (math.abs(l.x - b.x) < b.w / 2 - 0.01 and math.abs(l.z - b.z) < b.d / 2 - 0.01), "a post inside a wing")
				end
			end
		end
		local pile = {}
		for i = 1, 60 do
			table.insert(pile, { x = i * 3, y = 10 + i, z = 0, w = 12, h = 6 + i % 9, d = 12 })
			table.insert(pile, { x = i * 3, y = 20 + i, z = 0, w = 12, h = 1, d = 12 })
		end
		assert(#NeonTown.plan(pile) + 4 <= NeonTown.MAX_TRIM)
		assert(#NeonTown.plan({}) == 0)
	end)

	test("neon town: lit windows wear the building's two colours and some stay warm", function()
		assert(NeonTown.window("#f02a98,#16b9e6", 0.1) == "#f02a98")
		assert(NeonTown.window("#f02a98,#16b9e6", 0.5) == "#16b9e6")
		assert(NeonTown.window("#f02a98,#16b9e6", 0.9) == "#ffc970")
	end)
end
