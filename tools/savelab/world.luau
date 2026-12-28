--!nocheck
-- A made-up Roblox for testing saves: a clock that jumps, servers that can crash, and DataStores and
-- messages in memory with delays and outages. Nothing here can reach a real DataStore.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local W = {}

local function copy(v)
	if type(v) ~= "table" then
		return v
	end
	local out = {}
	for k, x in v do
		out[k] = copy(x)
	end
	return out
end
W.copy = copy

function W.new(o)
	o = o or {}
	local w = { t = 1000, stores = {}, topics = {}, errors = {}, latency = o.latency or 0.3, down = false, messages = true, calls = 0 }
	local queue, seq = {}, 0
	local EPOCH = 1798483200
	local FRAME = 0.05
	local function at(when, server, fn)
		seq += 1
		local e = { when, seq, server, fn }
		local i = #queue
		while i > 0 and (queue[i][1] > when) do
			i -= 1
		end
		table.insert(queue, i + 1, e)
	end
	local function resume(co, ...)
		local ok, err = coroutine.resume(co, ...)
		if not ok then
			table.insert(w.errors, tostring(err))
		end
	end
	function w.run(untilT, stop)
		while queue[1] and queue[1][1] <= untilT do
			local e = table.remove(queue, 1)
			w.t = math.max(w.t, e[1])
			if not (e[3] and e[3].dead) then
				e[4]()
			end
			if stop and stop() then
				return true
			end
		end
		w.t = math.max(w.t, untilT)
		return stop ~= nil and stop()
	end
	function w.after(s, fn)
		at(w.t + s, nil, function()
			resume(coroutine.create(fn))
		end)
	end
	function w.store(name)
		local st = w.stores[name]
		if not st then
			st = { data = {} }
			w.stores[name] = st
		end
		return st
	end

	function w.server(job)
		local s = { job = job, dead = false, closers = {}, closed = false }
		local task = {}
		function task.wait(n)
			local co = coroutine.running()
			local t0 = w.t
			at(w.t + math.max(n or 0, FRAME), s, function()
				resume(co, w.t - t0)
			end)
			return coroutine.yield()
		end
		function task.spawn(f, ...)
			local co = if type(f) == "thread" then f else coroutine.create(f)
			resume(co, ...)
			return co
		end
		function task.delay(n, f, ...)
			local a = table.pack(...)
			at(w.t + n, s, function()
				resume(coroutine.create(f), table.unpack(a, 1, a.n))
			end)
		end
		function task.defer(f, ...)
			task.delay(0, f, ...)
		end
		s.task = task
		local function handle(name)
			local st = w.store(name)
			local h = {}
			local function call(fn)
				w.calls += 1
				local down = w.down or s.down
				task.wait(w.latency / 2)
				if down or w.down or s.down then
					error("502: API Services rejected request with error (fake outage)", 0)
				end
				local r = table.pack(fn())
				task.wait(w.latency / 2)
				return table.unpack(r, 1, r.n)
			end
			local info = { GetUserIds = function() return {} end, GetMetadata = function() return {} end }
			function h:UpdateAsync(key, fn)
				return call(function()
					local new = fn(copy(st.data[key]), info)
					if new == nil then
						return nil
					end
					st.data[key] = copy(new)
					return copy(new), info
				end)
			end
			function h:GetAsync(key)
				return call(function()
					return copy(st.data[key]), if st.data[key] then info else nil
				end)
			end
			return h
		end
		s.store = handle
		local services = {
			DataStoreService = { GetDataStore = function(_, name) return handle(name) end },
			HttpService = { GenerateGUID = function() seq += 1 return `guid{seq}` end },
			RunService = {
				IsStudio = function() return false end,
				Heartbeat = { Connect = function(_, fn)
					local function beat()
						at(w.t + 1, s, function() -- once a second is enough for its autosave clock
							resume(coroutine.create(fn))
							beat()
						end)
					end
					beat()
				end },
			},
			MessagingService = {
				SubscribeAsync = function(_, topic, fn)
					task.wait(w.latency)
					local sub = { s = s, fn = fn, on = true }
					w.topics[topic] = w.topics[topic] or {}
					table.insert(w.topics[topic], sub)
					return { Disconnect = function() sub.on = false end }
				end,
				PublishAsync = function(_, topic, data)
					task.wait(w.latency)
					if not w.messages then
						return
					end
					for _, sub in w.topics[topic] or {} do
						if sub.on and not sub.s.dead then
							sub.s.task.spawn(sub.fn, { Data = copy(data) })
						end
					end
				end,
			},
		}
		local game = { PlaceId = 1, JobId = job }
		function game:GetService(n) return services[n] end
		function game:BindToClose(fn) table.insert(s.closers, fn) end
		s.now = function() return math.floor(EPOCH + w.t) end
		s.clock = function() return w.t end
		local env = {
			game = game, task = task, script = { Name = "ProfileStore" },
			os = { time = s.now, clock = s.clock },
			Instance = { new = function() return { SetExperimentalFeatures = function() end } end },
			typeof = type, warn = function(m) w.lastWarn = m end, print = function() end,
			debug = { traceback = function() return "" end },
		}
		s.env = env
		function s.load(path)
			return luau.load(fs.readFile(path), { debugName = path, environment = env })()
		end
		-- Roblox gives a closing server 30 seconds, then it is gone.
		function s.close()
			local left = #s.closers
			for _, fn in s.closers do
				task.spawn(function() fn() left -= 1 end)
			end
			local t0 = w.t
			while left > 0 and w.t - t0 < 30 do
				task.wait()
			end
			s.dead = true
		end
		s.crash = function() s.dead = true end
		return s
	end
	return w
end
return W
