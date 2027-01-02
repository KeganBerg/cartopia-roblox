-- Who's shown as which crew's, and crew colours put on a player's own cars (server/CrewTags).
local CrewTags = require("../src/server/CrewTags")
local CrewPaint = require("../src/shared/CrewPaint")
local FIRE = { id = "f", tag = "FIRE", emblem = "🔥", color = "#e53935" }

return function(test)
	local function world()
		local w = { open = true, saved = 0, st = { cars = { { uid = "a", model = "m", color = "#112233" }, { uid = "b", model = "m", color = "#445566" } } } }
		w.tags = CrewTags.new({
			towns = {
				isOpen = function()
					return w.open
				end,
				_with = function(_, _, fn)
					return fn(w.st)
				end,
			},
			store = {
				useGame = {
					setState = function(change)
						for k, v in change do
							w.st[k] = v
						end
					end,
				},
			},
			save = function()
				w.saved += 1
			end,
		})
		return w
	end
	test("crew tags: one car wears the crew's colours, and saves", function()
		local w = world()
		assert(w.tags:dress(1, FIRE, "b", true) and w.saved == 1, "on")
		assert(w.st.cars[2].color == FIRE.color and CrewPaint.of(w.st.cars[2]) and w.st.cars[1].color == "#112233", "only that car")
		assert(w.tags:dress(1, FIRE, "b", false) and w.st.cars[2].color == "#445566", "and its own back")
		assert(select(2, w.tags:dress(1, FIRE, "z", true)) == "no car" and select(2, w.tags:dress(1, nil, "a", true)) == "no crew", "refused")
		w.open = false
		assert(select(2, w.tags:dress(1, FIRE, "a", true)) == "try again" and w.saved == 2, "town not open: nothing saved")
	end)
	test("crew tags: the cars follow the crew, and a repaint wins", function()
		local w = world()
		w.tags:sync(1, FIRE)
		assert(w.saved == 0, "nothing wears it")
		w.tags:dress(1, FIRE, "a", true)
		w.tags:sync(1, { id = "f", tag = "FIRE", emblem = "⚡", color = "#1e88e5" })
		assert(w.st.cars[1].color == "#1e88e5" and w.saved == 2, "the crew's new colour")
		local before = w.st.cars
		assert(not w.tags:after(1, before), "no change")
		w.st.cars = table.clone(before)
		w.st.cars[1] = table.clone(before[1])
		w.st.cars[1].color = "#43a047"
		assert(w.tags:after(1, before) and not CrewPaint.of(w.st.cars[1]) and w.st.cars[1].color == "#43a047", "repainted")
		w.open = false
		w.tags:sync(1, nil)
		assert(w.saved == 2, "not while the town's shut")
	end)
	test("crew tags: the garage knows the crew, before there's a character too", function()
		local w = world()
		local p = { UserId = 1, at = {} }
		function p:SetAttribute(k, v)
			self.at[k] = v
		end
		w.tags:show(p, FIRE, "House Crew")
		assert(p.at.CrewLook == "🔥|#e53935|FIRE", "its look")
		p.at = {}
		w.tags:again(p)
		assert(p.at.CrewLook == "🔥|#e53935|FIRE", "the same again")
		w.tags:show(p, nil, nil)
		assert(p.at.CrewLook == nil, "left the crew")
		w.tags:forget(1)
		w.tags:again(p)
		assert(w.tags.last[1] == nil, "forgotten")
	end)
end
