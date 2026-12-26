-- In-memory saves for a measuring build (tools/perf/labbuild.py): nothing it does reaches Roblox.
local stores = {}
local function make(name)
	local d = stores[name]
	if d then
		return d
	end
	local vals = {}
	d = {}
	function d:GetAsync(k)
		return vals[k]
	end
	function d:SetAsync(k, v)
		vals[k] = v
	end
	function d:RemoveAsync(k)
		local v = vals[k]
		vals[k] = nil
		return v
	end
	function d:IncrementAsync(k, n)
		vals[k] = (vals[k] or 0) + (n or 1)
		return vals[k]
	end
	function d:UpdateAsync(k, f)
		local v = f(vals[k])
		if v ~= nil then
			vals[k] = v
		end
		return vals[k]
	end
	function d:GetSortedAsync(asc, n)
		local l = {}
		for k, v in vals do
			if type(v) == "number" then
				table.insert(l, { key = k, value = v })
			end
		end
		table.sort(l, function(a, b)
			if asc then
				return a.value < b.value
			end
			return a.value > b.value
		end)
		return {
			IsFinished = true,
			GetCurrentPage = function()
				return { table.unpack(l, 1, n) }
			end,
			AdvanceToNextPageAsync = function() end,
		}
	end
	stores[name] = d
	return d
end
print("FAKECHECK in-memory saves in use")
return {
	GetDataStore = function(_, n)
		return make(n)
	end,
	GetOrderedDataStore = function(_, n)
		return make("o:" .. n)
	end,
	GetRequestBudgetForRequestType = function()
		return 100
	end,
}
