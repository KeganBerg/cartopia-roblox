-- shared/Nature: the land's modelled rocks, shrubs, grass, flowers and drifts, laid out as pieces.
return function(test)
	local Nature = require("../src/shared/Nature")
	local Shapes = require("../src/shared/NatureShapes")

	-- One of everything, planted at (10, 5, -20).
	local function everything(salt: number, winter: boolean): { any }
		local out = {}
		Nature.rock(out, 10, 5, -20, 6, salt, { n = "Rock", stone = "#8a8580", cap = Nature.MOSS, solid = true, lod = "both" })
		Nature.shrub(out, "Bush", 10, 5, -20, 5, salt, winter, "near")
		Nature.tuft(out, "Grass", 10, 5, -20, 2.5, salt, "#8dbf4e", "#6f9a3c")
		Nature.sprig(out, "Blade", 10, 5, -20, 1.5, salt, "#8dbf4e")
		Nature.weed(out, "Weed", 10, 5, -20, 4, salt, "#8dbf4e", "#d8d0b0")
		Nature.fern(out, "Fern", 10, 5, -20, 2.4, salt)
		Nature.flowers(out, "Flower", 10, 5, -20, 2.5, salt, "#f06292", "#ffd54f")
		Nature.drift(out, "Drift", 10, 5, -20, 10, 1.2, salt, salt)
		Nature.print(out, "SnowPrint", 10, 5.2, -20, 1.25, salt, salt % 2 == 0)
		return out
	end

	test("nature: every piece has a mesh of the kit, stands on the ground and stays where it's planted", function()
		local used = {}
		for salt = 1, 60 do
			for _, p in everything(salt, salt % 2 == 0) do
				assert(p.w > 0 and p.h > 0 and p.d > 0, `{p.n} has no size`)
				assert(p.y - p.h / 2 < 5.35 or string.find(p.n, "Cap") or string.find(p.n, "Snow") or p.n == "Flower" or p.n == "FlowerHearts" or p.n == "WeedSeeds" or p.n == "Bush", `{p.n} floats: its foot is at {p.y - p.h / 2} over 5`)
				assert(p.y + p.h / 2 > 5.2, `{p.n} is under the ground`)
				assert(math.abs(p.u - 10) < 4 and math.abs(p.v + 20) < 4, `{p.n} strays to {p.u},{p.v}`)
				if p.s == "Mesh" then
					local name, role = string.match(p.mesh, "^nature:(%w+):(%w+)$")
					assert(name and Shapes[name] and Shapes[name][role], `no mesh {p.mesh}`)
					used[name] = true
				else
					assert(p.solid and p.t == 1 and p.n == "RockBump", `{p.n} is no mesh`)
				end
			end
		end
		-- Every shape there is gets planted somewhere, so nothing uploaded goes unused.
		for salt = 1, 60 do
			used[string.gsub(Nature.tree(salt), "nature:", "")] = true
			used[string.gsub(Nature.tree(salt, true), "nature:", "")] = true
		end
		for _, kind in { "pine", "oak", "street" } do
			for salt = 1, 60 do
				for _, far in { false, true } do
					used[string.gsub(Nature.planted(kind, salt, "summer", far), "nature:", "")] = true
				end
			end
		end
		local hung = {}
		require("../src/shared/Seasonal").wreath(hung, 0, 0, 0, 0, 0.4, 6)
		for _, p in hung do
			if p.mesh then
				used[string.match(p.mesh, "^nature:(%w+)")] = true
			end
		end
		for name in Shapes do
			assert(used[name], `{name} is never planted`)
		end
	end)

	test("nature: a mesh keeps its foot in place however it's turned, and its box fits inside a boulder", function()
		-- (Turned half round, a shape off to one side of its foot is off to the other.)
		local a = Nature.piece("Rock", "rockA", "stone", 0, 0, 0, 4, 4, 0, "#ffffff", "Slate", "near")
		local b = Nature.piece("Rock", "rockA", "stone", 0, 0, 0, 4, 4, math.pi, "#ffffff", "Slate", "near")
		assert(math.abs(a.u + b.u) < 1e-6 and math.abs(a.v + b.v) < 1e-6 and a.y == b.y)
		local c = Nature.piece("Rock", "rockA", "stone", 0, 0, 0, 4, 4, math.pi / 2, "#ffffff", "Slate", "near")
		assert(math.abs(c.u - a.v) < 1e-6 and math.abs(c.v + a.u) < 1e-6, "turned the wrong way (client/Farmland turns by ry)")
		for salt = 1, 20 do
			local out = {}
			Nature.rock(out, 0, 0, 0, 6, salt, { n = "Rock", stone = "#8a8580", solid = true })
			local stone, bump = out[1], out[2]
			assert(#out == 2 and bump.w < stone.w and bump.d < stone.d and bump.y + bump.h / 2 < stone.y + stone.h / 2)
		end
	end)

	test("nature: snow lies on winter's shrubs only, and a far tree is the near one without its twigs", function()
		local summer, winter = {}, {}
		Nature.shrub(summer, "Bush", 0, 0, 0, 5, 3, false, "near")
		Nature.shrub(winter, "Bush", 0, 0, 0, 5, 3, true, "near")
		assert(#summer == 3 and #winter == 4 and winter[4].m == "Snow")
		assert(summer[1].lod == "near" and summer[2].lod == "fine", "its leaves only up close")
		for salt = 1, 30 do
			local near, far = Nature.tree(salt), Nature.tree(salt, true)
			assert(string.gsub(near, "tree", "far") == far, `{near} turns into {far}`)
		end
	end)

	test("nature: every planted tree is as tall as the towns', within its reach, and repaints only its own colours", function()
		local Fruit = require("../src/shared/NatureFruit")
		for _, season in { "spring", "summer", "fall", "winter" } do
			for _, kind in { "pine", "oak", "street" } do
				for salt = 1, 40 do
					for _, far in { false, true } do
						local name, paint, drop = Nature.planted(kind, salt, season, far)
						local roles = Shapes[string.sub(name, 8)]
						assert(roles and roles.bark, `{name} isn't in the kit`)
						local known = {}
						for role, hex in Nature.TREE_BASE do
							known[hex] = role
						end
						for from, to in paint do
							assert(roles[known[from]], `{name} has no {known[from]} to paint`)
							assert(string.match(to, "^#%x%x%x%x%x%x$"), to)
						end
						assert(drop == nil or drop == Nature.TREE_BASE.snow)
						if kind ~= "pine" and season == "winter" then
							continue
						end
						local top, wide = 0, 0
						for role, b in roles do
							top = math.max(top, b[2] + b[5] / 2)
							wide = math.max(wide, b[4] / 2, b[6] / 2)
						end
						assert(top > 17 and top < 18, `{name} is {top} tall`)
						-- (client/TownTrees.REACH, which shared/RoadClear keeps off the roads.)
						assert(wide <= 6.7, `{name} reaches {wide}`)
						assert(roles.bark[2] - roles.bark[5] / 2 < -0.2, `{name} doesn't stand in the ground`)
						if kind == "street" then
							assert(wide <= 4.5 and roles.leaf[2] - roles.leaf[5] / 2 > 9, `{name} reaches into the awnings`)
						end
						if kind ~= "pine" then
							assert(#Fruit[string.sub(name, 8)] == 4)
							assert(roles.core and roles.leaf and roles.shade)
							assert(roles.leaf[2] - roles.leaf[5] / 2 > 5, `{name}'s leaves hang in people's faces`)
						end
					end
				end
			end
		end
	end)
end
