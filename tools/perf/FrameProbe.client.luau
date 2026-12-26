-- Test builds only: see tools/perf/frameprobe.py, which copies this into src/first.
local RunService = game:GetService("RunService")
local LONG = 0.05
local spent: { [string]: number } = {}
local running: { [thread]: number } = {}

local function add(name: string, from: number)
	spent[name] = (spent[name] or 0) + os.clock() - from
end
-- fn, timed up to its end, or to its first wait (which starts the count again when it resumes).
local function timed(name: string, fn: any)
	if type(fn) ~= "function" then
		return fn
	end
	return function(...)
		local co = coroutine.running()
		local outer = running[co]
		running[co] = os.clock()
		local r = table.pack(fn(...))
		if running[co] then
			add(name, running[co])
		end
		running[co] = outer
		return table.unpack(r, 1, r.n)
	end
end
local made: { [string]: any } = {}
_G.PT = setmetatable({}, {
	__index = function(_, name: string)
		local t = made[name]
		if not t then
			t = {
				wait = function(s: number?)
					local co = coroutine.running()
					if running[co] then
						add(name, running[co])
					end
					local dt = task.wait(s)
					running[co] = os.clock()
					return dt
				end,
				spawn = function(fn: any, ...)
					return task.spawn(timed(name, fn), ...)
				end,
				defer = function(fn: any, ...)
					return task.defer(timed(name, fn), ...)
				end,
				delay = function(s: number, fn: any, ...)
					return task.delay(s, timed(name, fn), ...)
				end,
				on = function(signal: RBXScriptSignal, fn: any)
					return signal:Connect(timed(name, fn))
				end,
				bind = function(id: string, priority: number, fn: any)
					RunService:BindToRenderStep(id, priority, timed(name, fn))
				end,
			}
			made[name] = t
		end
		return t
	end,
})
local start = os.clock()
local last = start
RunService.PreRender:Connect(function()
	local now = os.clock()
	if now - last > LONG and now - start < 60 then
		local rows = {}
		local sum = 0
		for name, s in spent do
			sum += s
			table.insert(rows, { name = name, s = s })
		end
		table.sort(rows, function(a, b)
			return a.s > b.s
		end)
		local words = {}
		for i = 1, math.min(14, #rows) do
			if rows[i].s >= 0.002 then
				table.insert(words, string.format("%s %.0f", rows[i].name, rows[i].s * 1000))
			end
		end
		print(string.format("[FrameProbe] t %.2f frame %.0f ms, scripts %.0f: %s", last - start, (now - last) * 1000, sum * 1000, table.concat(words, ", ")))
	end
	last = now
	table.clear(spent)
end)
