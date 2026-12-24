local passed, failed = 0, 0
local function test(name, fn)
	local ok, err = pcall(fn)
	if ok then passed += 1 print("  ok   " .. name) else failed += 1 print("  FAIL " .. name .. "\n       " .. tostring(err)) end
end
require("./heists")(test)
print(passed, failed)
