-- Crew colours on cars (shared/CrewPaint).
local P = require("../src/shared/CrewPaint")
local FIRE = { id = "f", emblem = "🔥", color = "#e53935" }

return function(test)
	local function car(more)
		local c = { uid = "a", model = "m", color = "#112233", finish = "chrome", trim = { tint = "limo" } }
		for k, v in more or {} do
			c[k] = v
		end
		return c
	end

	test("crew colours go on and come off without a trace", function()
		local own = car({ skin = "magma", panels = { hood = "x" } })
		local on = P.put(own, FIRE)
		assert(on.color == FIRE.color and on.skin == nil and on.panels == nil and on.finish == "chrome", "crew colours")
		assert(on.trim.tint == "limo" and P.of(on).e == "🔥" and own.trim.crew == nil, "its own trim stays")
		local off = P.off(P.put(on, FIRE))
		assert(off.color == "#112233" and off.skin == "magma" and off.panels.hood == "x", "back as it was")
		assert(off.trim.tint == "limo" and off.trim.crew == nil, "no badge")
		assert(P.off(P.put(car({ trim = false }), FIRE)).trim == nil, "no trim left behind")
	end)

	test("they follow the crew", function()
		local cars = { car(), P.put(car({ uid = "b" }), FIRE) }
		assert(P.sync(cars, FIRE) == nil, "nothing to do")
		local blue = P.sync(cars, { id = "f", emblem = "⚡", color = "#1e88e5" })
		assert(blue[1] == cars[1] and blue[2].color == "#1e88e5" and P.of(blue[2]).e == "⚡", "the crew's new look")
		assert(P.off(blue[2]).color == "#112233", "still knows its own colour")
		for _, crew in { false, { id = "g", emblem = "🔥", color = "#e53935" } } do
			local left = P.sync(cars, crew or nil)
			assert(left[2].color == "#112233" and not P.of(left[2]), "left the crew")
		end
	end)

	test("a garage job keeps them, a new colour takes them off", function()
		local before = { P.put(car({ skin = "magma" }), FIRE), car({ uid = "b" }) }
		assert(P.after(before, before) == nil and P.after({ before[2] }, { car({ uid = "b" }) }) == nil, "nothing to do")
		local function with(t)
			local c = table.clone(before[1])
			for k, v in t do
				c[k] = v
			end
			return { c, before[2] }
		end
		local tinted = P.after(before, with({ trim = { tint = "smoke" } }))
		assert(P.of(tinted[1]) and tinted[1].trim.tint == "smoke" and tinted[1].color == FIRE.color, "new tint, same crew")
		local green = P.after(before, with({ color = "#43a047" }))[1]
		assert(green.color == "#43a047" and not P.of(green) and green.skin == "magma", "repainted")
		local ice = P.after(before, with({ skin = "ice" }))[1]
		assert(ice.skin == "ice" and ice.color == "#112233" and not P.of(ice), "a new skin")
		assert(P.after(before, { before[2] }) == nil, "sold")
	end)
end
