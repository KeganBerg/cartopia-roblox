--!nocheck
-- Tests for shared/Landing: when a building lands or grows, and how.

local Landing = require("../src/shared/Landing")
local function look(t)
	local l = { x = 0, z = 0, turn = 0, level = 1, merged = 1, tall = 20 }
	for k, v in t or {} do
		l[k] = v
	end
	return l
end

return function(test)
	test("landing: what you did decides it, and nothing else moves one", function()
		assert(Landing.kind(nil, look()) == "drop", "new")
		assert(Landing.kind(look(), look({ x = 24 })) == "drop", "moved")
		assert(Landing.kind(look(), look({ merged = 4 })) == "drop", "merged")
		assert(Landing.kind(look({ merged = 4 }), look()) == "drop", "split")
		assert(Landing.kind(look(), look({ turn = 1 })) == "set", "turned")
		assert(Landing.kind(look(), look({ level = 2 })) == "set", "upgraded, no taller")
		local k, far = Landing.kind(look(), look({ level = 2, tall = 26 }))
		assert(k == "grow" and far == 6, "its roof starts where it was")
		assert(Landing.kind(look(), look()) == nil, "a colour, or streamed back in")
	end)
	test("landing: one cleared away sinks out of sight, and is back if it's never taken", function()
		for _, far in { 4, 40, 90 } do
			local long = Landing.sinking(far)
			assert(long > 0.4 and long < 0.75 and Landing.touch("sink", far) == 0 and Landing.at("sink", far, 0) == 0)
			assert(Landing.at("sink", far, long) == -far and Landing.at("sink", far, long + 1) == -far)
			assert(Landing.at("sink", far, long + 3) == nil)
			assert(Landing.paving(far, long / 2) == 0 and Landing.paving(far, long) == 1, "its paving goes with it")
			-- (Up a little, then down; smooth all the way: no more than a little faster or slower from one
			-- frame to the next.)
			local last, pace, high = 0, 0, 0
			for f = 1, math.ceil(long * 60) + 1 do
				local y = Landing.at("sink", far, f / 60)
				high = math.max(high, y)
				assert(math.abs((last - y) - pace) < far * 0.02, `{far} jerks at frame {f}`)
				last, pace = y, last - y
			end
			assert(high > 0.1 and high < 1.2)
			assert(Landing.under(far) > long / 2 and Landing.under(far) < long)
		end
	end)
	test("landing: smooth, quick, and ends in its place", function()
		for _, c in { { "drop", 2.5 }, { "drop", 9 }, { "set", 1.2 }, { "grow", 1.6 }, { "grow", 40 } } do
			local kind, far = c[1], c[2]
			local last, t = Landing.at(kind, far, 0), 0
			assert(math.abs(math.abs(last) - far) < 1e-6)
			local most = if kind == "grow" then 3 * far / 0.6 / 1000 else 2 * far / 0.13 / 1000
			while true do
				t += 0.001
				local y = Landing.at(kind, far, t)
				if not y then
					break
				end
				assert(math.abs(y - last) <= most + 1e-6, `{kind} {far} jumps at {t}`)
				assert(if kind == "grow" then y <= 0 else y >= -1e-9, "never the wrong side of the ground")
				last = y
			end
			assert(math.abs(last) < 0.06 and t < 0.75, `{kind} {far} ends {last} off at {t}`)
		end
	end)
end
