--!nocheck
-- STUDIO TEST BUILD ONLY (never merged): an in-memory DataStoreService so a local place file loads
-- a fresh town in Play Solo.
local stores = {}
local function pages(list)
	local p = {}
	function p:GetCurrentPage() return list end
	p.IsFinished = true
	function p:AdvanceToNextPageAsync() end
	return p
end
local function store(name)
	if stores[name] then return stores[name] end
	local data = {}
	local s = {}
	function s:GetAsync(k) return data[k], nil end
	function s:SetAsync(k, v) data[k] = v return "v1" end
	function s:UpdateAsync(k, fn) local v = fn(data[k], nil) if v ~= nil then data[k] = v end return v end
	function s:RemoveAsync(k) local v = data[k] data[k] = nil return v end
	function s:IncrementAsync(k, d) data[k] = (data[k] or 0) + (d or 1) return data[k] end
	function s:GetSortedAsync(asc, n)
		local l = {}
		for k, v in data do if type(v) == "number" then table.insert(l, { key = k, value = v }) end end
		table.sort(l, function(a, b) if asc then return a.value < b.value end return a.value > b.value end)
		return pages(l)
	end
	function s:ListVersionsAsync() return pages({}) end
	function s:GetVersionAsync() return nil, nil end
	stores[name] = s
	return s
end
local DS = {}
function DS:GetDataStore(name, scope) return store(name .. "/" .. tostring(scope)) end
function DS:GetOrderedDataStore(name, scope) return store("o:" .. name .. "/" .. tostring(scope)) end
function DS:GetGlobalDataStore() return store("global") end
function DS:GetRequestBudgetForRequestType() return 1000 end
return DS
