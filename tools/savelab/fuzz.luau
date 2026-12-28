--!nocheck
-- Random days: one player hopping between servers of today's code and the changed code, with random
-- outages (everyone's, or one server's), crashes and quick rejoins. OLD_SAVES=<main's Saves.luau> lune run tools/savelab/fuzz.luau 2000
-- Checks after every step: never a blank town, never fewer coins than a write that was confirmed.
local W = require("./world")
local process = require("@lune/process")
local runs = tonumber(process.args[1]) or 500
local NEW, OLD = "src/server/Saves.luau", process.env.OLD_SAVES
local bad, joins, confirmed, worstWait = 0, 0, 0, 0
for seed = 1, runs do
	math.randomseed(seed)
	local w = W.new({ latency = 0.1 + math.random() * 2 })
	w.store("Towns_v1").data.town_1 = { save = { coins = 1000 }, version = 1 }
	local safe = 1000 -- coins in the newest confirmed write
	local coins = 1000
	local n = 0
	local pool = {}
	local function server()
		n += 1
		local s = w.server("S" .. n)
		local file = if OLD and math.random() < 0.5 then OLD else NEW
		s.sv = s.load(file).new({ store = s.store("Towns_v1"), job = s.job, now = s.now, wait = s.task.wait })
		table.insert(pool, s)
		return s
	end
	local function fail(why)
		bad += 1
		print(`seed {seed}: {why}`)
	end
	for _ = 1, 8 do
		local s = if #pool > 0 and math.random() < 0.35 then pool[math.random(#pool)] else server()
		if s.dead then s = server() end
		s.down = false
		if math.random() < 0.3 then
			w.down = true
			w.after(math.random(1, 90), function() w.down = false end)
		end
		-- Another server cut off from the DataStore for a while, its last writes still waiting to go.
		for _, other in pool do
			if other ~= s and not other.dead and math.random() < 0.3 then
				other.down = true
				w.after(math.random(1, 110), function() other.down = false end)
			end
		end
		local save, done = nil, false
		s.task.spawn(function()
			local t0 = w.t
			while true do
				local ok, got = pcall(s.sv.load, s.sv, 1)
				if ok then save = got break end
				s.task.wait(5)
			end
			worstWait = math.max(worstWait, w.t - t0)
			done = true
		end)
		w.run(w.t + 6000, function() return done end)
		if not done then fail("never got in") break end
		joins += 1
		if type(save) ~= "table" then fail("blank town") break end
		if save.coins < safe then fail(`came back to {save.coins}, {safe} was confirmed`) break end
		coins = save.coins
		local function write(release)
			coins += 1
			local v = coins
			s.task.spawn(function()
				if s.sv:write(1, { coins = v }, release) then
					confirmed += 1
					safe = math.max(safe, v)
				end
			end)
		end
		for _ = 1, math.random(0, 3) do
			w.run(w.t + math.random() * 200)
			write(false)
			w.run(w.t + math.random() * 20)
		end
		local how = math.random()
		if how < 0.2 then
			s.crash()
		else
			if math.random() < 0.3 then
				s.down = true
				w.after(math.random(20, 110), function() s.down = false end)
			end
			write(true)
			w.run(w.t + math.random() * (if how < 0.6 then 1 else 60))
			if how > 0.85 then
				s.crash()
			end
		end
	end
	for _, e in w.errors do fail(e) break end
end
print(`{runs} random days, {joins} joins, {confirmed} confirmed writes, {bad} problems, longest wait to get in {math.floor(worstWait)}s`)
