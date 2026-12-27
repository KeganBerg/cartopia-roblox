--!nocheck
-- Tests for shared/LabProps: the cliff lab's stones, truck and best-times board.

local Props = require("../src/shared/LabProps")

return function(test)
	test("no fallen stone lies in the way in", function()
		for _, p in Props.stones() do
			if p.n == "FallenStone" then
				assert(math.abs(p.u) - math.max(p.w, p.d) / 2 > 14, `a stone at {p.u}`)
			end
		end
	end)

	test("the truck stands on its wheels, lit front and back, inside its length", function()
		local count = {}
		for _, p in Props.truck() do
			if p.tag then
				count[p.tag] = (count[p.tag] or 0) + 1
			end
			if p.n == "Tyre" then
				assert(math.abs(p.y - p.h / 2) < 0.01, "a tyre off the road")
			elseif p.tag == "beam" then
				assert(p.v < -10, "a headlamp not at the nose")
			elseif p.tag == "tail" then
				assert(p.v > 10, "a tail lamp not at the back")
			end
			assert(math.abs(p.v) <= Props.TRUCK_LONG / 2 + 0.3, `{p.n} at {p.v}`)
		end
		assert(count.beam == 2 and count.tail == 2 and count.wheel == 12)
	end)

	test("the best-times board has one face, and stands on the hall's floor", function()
		local faces, foot = 0, math.huge
		for _, p in Props.board() do
			if p.tag == "times" then
				faces += 1
				assert(p.w == Props.BOARD.w and p.h == Props.BOARD.h)
			elseif p.n == "BoardFoot" then
				foot = math.min(foot, p.y - p.h / 2)
			end
		end
		assert(faces == 1 and foot >= -0.05 and foot < 0.1, `{faces} faces, feet at {foot}`)
	end)
end
