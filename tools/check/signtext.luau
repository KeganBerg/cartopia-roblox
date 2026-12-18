--!nocheck
-- Writes shared/SignText's font metrics and shifts as JSON for tools/check/signtext.mjs.
--
--   luau tools/check/signtext.luau

local SignText = require("../../src/shared/SignText")

local parts = {}
for name, m in SignText.METRICS do
	if type(m) == "table" then
		table.insert(parts, string.format('"%s":{"upm":%d,"asc":%d,"desc":%d,"gap":%d,"capTop":%d,"capFoot":%d,"shift":%.6f}', name, m.upm, m.asc, m.desc, m.gap, m.capTop, m.capFoot, SignText.shift(name)))
	else
		table.insert(parts, string.format('"%s":{"plain":true,"shift":%.6f}', name, SignText.shift(name)))
	end
end
print("{" .. table.concat(parts, ",") .. "}")
