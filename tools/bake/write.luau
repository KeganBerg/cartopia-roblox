--!strict
-- Plain data as Luau source: a function that makes it again, the same numbers to the last bit, and
-- a table met twice made once (tools/bake/bake.luau, tests/baked.luau).
local Write = {}

local KEYWORDS: { [string]: boolean } = {}
for word in string.gmatch("and break do else elseif end false for function if in local nil not or repeat return then true until while", "%a+") do
	KEYWORDS[word] = true
end

local function number(n: number): string
	if n ~= n then
		return "(0/0)"
	elseif n == math.huge then
		return "math.huge"
	elseif n == -math.huge then
		return "-math.huge"
	end
	-- (The shortest text that reads back as the same number.)
	for _, f in { "%.14g", "%.15g", "%.16g" } do
		local s = string.format(f, n)
		if tonumber(s) == n then
			return s
		end
	end
	return string.format("%.17g", n)
end

local function text(s: string): string
	return '"' .. string.gsub(s, '[%c"\\]', function(c: string): string
		return string.format("\\%03d", string.byte(c))
	end) .. '"'
end

function Write.source(value: any): string
	-- Tables met more than once get a slot in S.
	local seen: { [any]: number } = {}
	local function count(v: any, path: { [any]: boolean })
		if type(v) ~= "table" then
			return
		end
		assert(not path[v], "a table inside itself can't be baked")
		assert(getmetatable(v) == nil, "a table with a metatable can't be baked")
		seen[v] = (seen[v] or 0) + 1
		if seen[v] > 1 then
			return
		end
		path[v] = true
		for k, x in v do
			assert(type(k) == "string" or type(k) == "number", `a {type(k)} key can't be baked`)
			count(x, path)
		end
		path[v] = nil
	end
	count(value, {})
	local slots: { [any]: number } = {}
	local made: { string } = {}
	local write: (v: any) -> string
	local function body(v: any): string
		local parts: { string } = {}
		-- (Up to the first gap: #v may count past one.)
		local n = 0
		while v[n + 1] ~= nil do
			n += 1
			table.insert(parts, write(v[n]))
		end
		local keys: { any } = {}
		for k in v do
			if not (type(k) == "number" and k >= 1 and k <= n and k % 1 == 0) then
				table.insert(keys, k)
			end
		end
		table.sort(keys, function(a, b)
			if type(a) == type(b) then
				return a < b
			end
			return type(a) == "number"
		end)
		for _, k in keys do
			local name = if type(k) == "string" and string.match(k, "^[%a_][%w_]*$") and not KEYWORDS[k] then k elseif type(k) == "string" then `[{text(k)}]` else `[{number(k)}]`
			table.insert(parts, name .. "=" .. write(v[k]))
		end
		return "{" .. table.concat(parts, ",") .. "}"
	end
	function write(v: any): string
		local t = type(v)
		if t == "number" then
			return number(v)
		elseif t == "string" then
			return text(v)
		elseif t == "boolean" then
			return tostring(v)
		elseif t ~= "table" then
			error(`a {t} can't be baked`)
		end
		if seen[v] > 1 then
			if not slots[v] then
				local b = body(v)
				table.insert(made, b)
				slots[v] = #made
				-- (Made in order: what a shared table holds comes before it.)
				made[#made] = `S[{#made}]={b}`
			end
			return `S[{slots[v]}]`
		end
		return body(v)
	end
	local main = write(value)
	if #made == 0 then
		return `function() return {main} end`
	end
	return `function()\nlocal S = \{}\n{table.concat(made, "\n")}\nreturn {main}\nend`
end

-- Where two values differ, or nil: the same data, and the same tables shared.
function Write.differs(a: any, b: any, at: string): string?
	local pair: { [any]: any } = {}
	local function cmp(x: any, y: any, p: string): string?
		if type(x) ~= type(y) then
			return `{p}: {type(x)} and {type(y)}`
		end
		if type(x) ~= "table" then
			return if x == y or (x ~= x and y ~= y) then nil else `{p}: {tostring(x)} and {tostring(y)}`
		end
		if pair[x] then
			return if pair[x] == y then nil else `{p}: not the shared table`
		end
		pair[x] = y
		for k, v in x do
			local why = cmp(v, y[k], `{p}.{tostring(k)}`)
			if why then
				return why
			end
		end
		for k in y do
			if x[k] == nil then
				return `{p}.{tostring(k)} is extra`
			end
		end
		return nil
	end
	return cmp(a, b, at)
end

return Write
