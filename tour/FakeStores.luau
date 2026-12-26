--!nocheck
-- TEST BUILD ONLY: DataStores and messaging kept in memory, so a local Studio play-test starts as a
-- brand new player and never touches a real save.
local stores = {}
local HttpService = game:GetService("HttpService")
local function copy(v)
	if type(v) ~= "table" then
		return v
	end
	return HttpService:JSONDecode(HttpService:JSONEncode(v))
end
local function store(name)
	local s = stores[name]
	if s then
		return s
	end
	local data = {}
	s = {}
	function s:GetAsync(k)
		return copy(data[k])
	end
	function s:SetAsync(k, v)
		data[k] = copy(v)
		return "1"
	end
	function s:UpdateAsync(k, fn)
		local v = fn(copy(data[k]), nil)
		if v ~= nil then
			data[k] = copy(v)
		end
		return copy(data[k])
	end
	function s:IncrementAsync(k, n)
		data[k] = (data[k] or 0) + (n or 1)
		return data[k]
	end
	function s:RemoveAsync(k)
		local old = data[k]
		data[k] = nil
		return old
	end
	local function pages(list)
		return {
			IsFinished = true,
			GetCurrentPage = function()
				return list
			end,
			AdvanceToNextPageAsync = function() end,
		}
	end
	function s:GetSortedAsync(up, n)
		local list = {}
		for k, v in data do
			table.insert(list, { key = k, value = v })
		end
		table.sort(list, function(a, b)
			if up then
				return a.value < b.value
			end
			return a.value > b.value
		end)
		while #list > n do
			table.remove(list)
		end
		return pages(list)
	end
	function s:ListVersionsAsync()
		return pages({})
	end
	function s:GetVersionAsync()
		return nil
	end
	stores[name] = s
	return s
end
local real = game:GetService("DataStoreService")
return {
	GetDataStore = function(_, name, scope)
		return store(`{name}/{scope or ""}`)
	end,
	GetOrderedDataStore = function(_, name, scope)
		return store(`o:{name}/{scope or ""}`)
	end,
	GetRequestBudgetForRequestType = function()
		return 1000
	end,
	Real = real,
}
