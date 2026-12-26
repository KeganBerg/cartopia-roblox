-- Scratch (Studio test build only): saves in memory, never the real DataStores.
local stores = {}
local function copy(v)
	if type(v) ~= "table" then return v end
	local o = {}
	for k, x in v do o[k] = copy(x) end
	return o
end
local function info() return { Version = "1", CreatedTime = 0, UpdatedTime = 0, GetUserIds = function() return {} end, GetMetadata = function() return {} end } end
local function make(name)
	if stores[name] then return stores[name] end
	local d, s = {}, {}
	function s:GetAsync(k) return copy(d[k]), info() end
	function s:SetAsync(k, v) d[k] = copy(v) return "1" end
	function s:UpdateAsync(k, fn)
		local v = fn(copy(d[k]), info())
		if v ~= nil then d[k] = copy(v) end
		return copy(v), info()
	end
	function s:RemoveAsync(k) local v = d[k] d[k] = nil return v end
	function s:IncrementAsync(k, n) d[k] = (d[k] or 0) + (n or 1) return d[k] end
	function s:GetVersionAsync() return nil end
	local empty = { IsFinished = true, GetCurrentPage = function() return {} end, AdvanceToNextPageAsync = function() end }
	function s:ListVersionsAsync() return empty end
	function s:ListKeysAsync() return empty end
	function s:GetSortedAsync(asc, n)
		local rows = {}
		for k, v in d do if type(v) == "number" then table.insert(rows, { key = k, value = v }) end end
		table.sort(rows, function(a, b) return if asc then a.value < b.value else a.value > b.value end)
		while #rows > (n or 50) do table.remove(rows) end
		return { IsFinished = true, GetCurrentPage = function() return rows end, AdvanceToNextPageAsync = function() end }
	end
	stores[name] = s
	return s
end
print("CHECK fake save store in use")
return {
	GetDataStore = function(_, n, scope) return make(n .. "/" .. tostring(scope or "")) end,
	GetOrderedDataStore = function(_, n, scope) return make("o:" .. n .. "/" .. tostring(scope or "")) end,
	GetGlobalDataStore = function() return make("global") end,
	GetRequestBudgetForRequestType = function() return 1000 end,
	SetRateLimitForRequestType = function() end,
}
