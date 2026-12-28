--!nocheck
-- Tests for road paint that lies flush with the road up close and stands proud from far off
-- (shared/FlatPaint).
local FlatPaint = require("../src/shared/FlatPaint")

return function(test, _check)
	local function part()
		local p = { attributes = {}, tags = {} }
		function p:SetAttribute(k, v)
			p.attributes[k] = v
		end
		function p:AddTag(t)
			p.tags[t] = true
		end
		return p
	end

	test("flatpaint: flush near the camera, as built far off, and never deeper as it goes away", function()
		assert(FlatPaint.share(0) == 1 and FlatPaint.share(FlatPaint.NEAR) == 1)
		assert(FlatPaint.share(FlatPaint.FAR) == 0 and FlatPaint.share(5000) == 0)
		local last = 1
		for d = 0, FlatPaint.FAR, 5 do
			local s = FlatPaint.share(d)
			assert(s <= last and last - s <= 1 / FlatPaint.STEPS + 1e-9, `{s} at {d}, after {last}`)
			last = s
		end
	end)

	test("flatpaint: a mark says how far to sink, and one already low is left alone", function()
		local town = part()
		FlatPaint.mark(town, 0.5)
		assert(town.tags[FlatPaint.TAG] and math.abs(town.attributes.Sink - (0.5 - FlatPaint.LOW)) < 1e-9)
		local over = part()
		FlatPaint.mark(over, 0.3, 0.06)
		assert(math.abs(over.attributes.Sink - 0.24) < 1e-9)
		local low = part()
		FlatPaint.mark(low, 0.04)
		assert(not low.tags[FlatPaint.TAG] and low.attributes.Sink == nil)
	end)
end
