--!nocheck
-- In-memory saves for the saves check (tools/studio/savesbuild.py): perf/lab/FakeStore for everything
-- else, and a Towns_v1 that behaves like the real one: it waits, copies values through JSON, can be
-- taken down, and gives every test client the same town (clients started one after another have
-- different ids, and here they stand for one player coming back).
local Http = game:GetService("HttpService")
local base = require(script.Parent:WaitForChild("LabFakeStoreBase"))
local lab = { data = {}, down = false, writes = 0, latency = 0.3 }
local function copy(v)
	return if v == nil then nil else Http:JSONDecode(Http:JSONEncode(v))
end
lab.copy = copy
local towns = {}
local function call(fn)
	task.wait(lab.latency / 2)
	if lab.down then
		error("502: made-up outage", 0)
	end
	local r = fn()
	task.wait(lab.latency / 2)
	return r
end
function towns:UpdateAsync(_, fn)
	return call(function()
		local new = fn(copy(lab.data.town))
		if new == nil then
			return nil
		end
		lab.data.town = copy(new)
		lab.writes += 1
		return copy(new)
	end)
end
function towns:GetAsync()
	return call(function()
		return copy(lab.data.town)
	end)
end
_G.SaveLabStore = lab
return setmetatable({
	GetDataStore = function(self, name)
		return if name == "Towns_v1" then towns else base.GetDataStore(self, name)
	end,
}, { __index = base })
