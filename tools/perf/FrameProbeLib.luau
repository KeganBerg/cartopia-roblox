-- Test builds only: see tools/perf/frameprobe.py. Times what the rewritten scripts run, by name.
local RunService = game:GetService("RunService")
local spent: { [string]: number } = {}
local running: { [thread]: number? } = {}
local began: { [thread]: number } = {} -- the frame it started in

_G.PTframe = 0
local function add(name: string, from: number, frame: number)
	if frame ~= _G.PTframe then
		return -- (It waited on something else in between: not work.)
	end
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
		running[co], began[co] = os.clock(), _G.PTframe
		local r = table.pack(fn(...))
		if running[co] then
			add(name, running[co] :: number, began[co])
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
						add(name, running[co] :: number, began[co])
					end
					local dt = task.wait(s)
					running[co], began[co] = os.clock(), _G.PTframe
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
				bind = function(id: string, priority: number, fn: any)
					RunService:BindToRenderStep(id, priority, timed(name, fn))
				end,
			}
			setmetatable(t, {
				__mod = function(_, fn: any)
					return timed(name, fn)
				end,
			})
			made[name] = t
		end
		return t
	end,
})
return spent
