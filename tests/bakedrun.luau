--!nocheck
-- The tests of what shared/Baked holds, run on the baked values (after tools/bake/bake.mjs):
-- `luau tests/bakedrun.luau`. The full run (tests/run.luau) works everything out as it goes.
local Data = require("../src/shared/BakedData")
assert(next(Data), "nothing's baked: run tools/bake/bake.mjs first")
local failed = 0
local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if not ok then
		failed += 1
		print("  FAIL " .. name .. "\n       " .. tostring(err))
	end
end
for _, f in { "./sidequests", "./story", "./catacombs", "./meadowland", "./bunker", "./walkthrough" } do
	print(f)
	require(f)(test)
end
assert(failed == 0, `{failed} failed on the baked values`)
print("the baked values pass")
