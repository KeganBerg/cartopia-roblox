--!nocheck
-- Drives client/EngineSound with a stand-in car (CarFeel at full throttle, a lift, a drift, a stop)
-- for each class and prints, a few times a second, the gear, the revs and every layer's volume
-- and pitch: check the revs climb and drop through the gears, one or two engine loops play at a
-- time, nothing jumps, and it all goes quiet when you get out.
--
--   rojo build -o build/place.rbxl && lune run tools/emulate/enginesound.luau build/place.rbxl [class]

local process = require("@lune/process")
local roblox = require("@lune/roblox")

local beats = {}
roblox.implementProperty("RunService", "Heartbeat", function()
	return {
		Connect = function(_, fn)
			table.insert(beats, fn)
			return { Disconnect = function() end, Connected = true }
		end,
	}
end)
local Emu = require("./roblox")
local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local CarFeel = emu.require(RS.Shared.CarFeel)
local Mixer = emu.require(Client.Sounds.Mixer)

local made = {}
-- Recording lengths (seconds), as Studio measured them; a voice that runs off the end stops.
local LENGTHS = { [9112734424] = 92, [9112734734] = 56, [9112735376] = 112, [9112886237] = 27, [9120399191] = 8 }
Mixer.sound = function(id, _group, name)
	local s = { Name = name, Volume = 0, PlaybackSpeed = 1, IsPlaying = false, IsPaused = false, Looped = false, TimeLength = LENGTHS[id] or 30, TimePosition = 0, IsLoaded = true }
	function s:Play()
		self.IsPlaying, self.IsPaused = true, false
	end
	function s:Stop()
		self.IsPlaying, self.IsPaused, self.TimePosition = false, false, 0
	end
	function s:Pause()
		self.IsPlaying, self.IsPaused = false, true
	end
	function s:Resume()
		self.IsPlaying, self.IsPaused = true, false
	end
	function s:Destroy()
		self.dead = true
	end
	made[#made + 1] = s
	return s
end
Mixer.region = function() end

-- The stand-in car.
local MODELS = { compact = "sedan_basic", super = "hypercar" }
local car = { on = true, throttle = 1, speed = 0, drift = false, model = process.args[2] or "?" }
local CarDrive = emu.require(Client.CarDrive)
local tune = CarFeel.tune(80)
local state = CarFeel.new()
CarDrive.isActive = function()
	return car.on
end
CarDrive.speed = function()
	return state.speed
end
CarDrive.slip = function()
	return if car.drift then 0.4 else 0
end
CarDrive.drifting = function()
	return car.drift
end
CarDrive.engine = function()
	return { throttle = car.throttle, top = tune.top, air = false, model = car.model, boost = false, floor = roblox.Enum.Material.Asphalt }
end

local EngineSound = emu.require(Client.EngineSound)
EngineSound.start()
local EngineNote = emu.require(RS.Shared.EngineNote)

local t = 0
jumps, loudest, starts = {}, {}, {}
local function run(label, seconds)
	print(`-- {label}`)
	for i = 1, math.floor(seconds * 60) do
		state = CarFeel.step(state, 1 / 60, if car.on then car.throttle else 0, 0, false, tune)
		for _, s in made do
			if s.IsPlaying and not s.dead then
				s.TimePosition += s.PlaybackSpeed / 60
				if s.TimePosition >= s.TimeLength then
					s.IsPlaying, s.TimePosition = false, 0
				end
			end
		end
		local before = {}
		for k, s in made do
			before[k] = s.Volume
		end
		for _, fn in beats do
			fn(1 / 60)
		end
		-- The biggest one-frame volume step any voice took (a step is what clicks), as a share of
		-- the voice's own loudest.
		for k, s in made do
			jumps[s.Name] = math.max(jumps[s.Name] or 0, math.abs(s.Volume - (before[k] or 0)))
			loudest[s.Name] = math.max(loudest[s.Name] or 0, s.Volume)
			if s.IsPlaying and before[k] == 0 and s.Volume > 0 then
				starts[s.Name] = math.max(starts[s.Name] or 0, s.Volume)
			end
		end
		t += 1 / 60
		if i % (if QUIET then 600 else 12) == 0 then
			local parts = {}
			for _, s in made do
				if not s.dead and s.IsPlaying and s.Volume > 0.0005 then
					table.insert(parts, `{s.Name}={string.format("%.3f@%.2f", s.Volume, s.PlaybackSpeed)}`)
				end
			end
			print(string.format("%5.2fs %5.1f studs/s  %s", t, state.speed, table.concat(parts, "  ")))
		end
	end
end
run("full throttle", 6)
car.throttle = 0
run("lift off", 2)
car.throttle = 1
car.drift = true
run("drift", 1.5)
car.drift = false
car.throttle = -1
run("brake to a stop", 3)
car.throttle = 0
car.on = false
run("out of the car", 2)
car.on = true
car.throttle = 0.35
QUIET = true
run("cruising for three minutes (hand-overs)", 180)
car.throttle = 0
car.on = false
run("out again", 2)
print("-- biggest one-frame volume step / loudest, and the first volume a voice starts at:")
local names = {}
for n in loudest do
	table.insert(names, n)
end
table.sort(names)
for _, n in names do
	print(string.format("  %-22s step %.4f of %.4f (%.1f%%)  starts at %.4f", n, jumps[n], loudest[n], 100 * jumps[n] / math.max(loudest[n], 1e-9), starts[n] or 0))
end
