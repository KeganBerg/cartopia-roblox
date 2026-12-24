--!nocheck
local passed, failed = 0, 0
local function test(name, fn)
	local ok, err = pcall(fn)
	if ok then passed += 1 else failed += 1 print("  FAIL " .. name .. "\n       " .. tostring(err)) end
end
for _, f in { "./fishing", "./explorerbook", "./places", "./citymap" } do require(f)(test) end
print(`{passed} passed, {failed} failed`)
