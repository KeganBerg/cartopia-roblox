--!strict
-- The sound of your own car while you drive it in the world (client/CarDrive): a real recorded
-- engine (shared/EngineSounds) pitched to the revs that shared/EngineNote's gearbox gives (the revs
-- climb towards the redline, the throttle lifts for a shift and they drop into the next gear), the
-- tyres rolling on the road (crunching on grass and dirt), the wind with speed, and the tyres
-- squealing softly through a drift. Each class of car has its own engine and gearbox.
--
-- Kegan (2026-12-14): a vibey game, every sound soft, warm and in the background. The engine sits
-- under the music, its highs rolled off (more so off the throttle, as a real engine muffles when
-- you lift), and every layer fades in and out: no clicks, no jumps.
--
-- All in the Effects group (the Menu's Effects slider), quiet while another screen has the camera.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EngineNote = require(Shared:WaitForChild("EngineNote")) :: any
local EngineSounds = require(Shared:WaitForChild("EngineSounds")) :: any
local Game = Shared:WaitForChild("Game")
local Mixer = require(script.Parent:WaitForChild("Sounds"):WaitForChild("Mixer")) :: any

local EngineSound = {}

type Layer = { sound: Sound, gain: number, rec: number, eq: EqualizerSoundEffect?, level: number }

local function layer(clip: any, target: number, name: string, looped: boolean): Layer?
	if not clip or clip.id == 0 then
		return nil
	end
	local s = Mixer.sound(clip.id, Mixer.effects, `Car {name}`)
	if not s then
		return nil
	end
	s.Looped = looped
	if clip.from and clip.to then
		Mixer.region(s, clip.from, clip.to - clip.from, looped)
	end
	local eq: EqualizerSoundEffect? = nil
	pcall(function()
		local e = Instance.new("EqualizerSoundEffect")
		e.LowGain, e.MidGain, e.HighGain = 0, 0, -8
		e.Parent = s
		eq = e
	end)
	return { sound = s, gain = EngineSounds.gain(clip, target), rec = clip.rpm or 1, eq = eq, level = 0 }
end

-- Fades a layer towards want (0..1) and keeps it playing only while it's heard.
local function set(l: Layer?, want: number, dt: number, tau: number)
	if not l then
		return
	end
	l.level += (want - l.level) * (1 - math.exp(-dt / tau))
	if l.level < 0.003 and want < 0.003 then
		if l.sound.IsPlaying then
			l.sound:Pause()
		end
		l.sound.Volume = 0
		return
	end
	if not l.sound.IsPlaying then
		if l.sound.IsPaused then
			l.sound:Resume()
		else
			l.sound:Play()
		end
	end
	l.sound.Volume = l.gain * l.level
end

type Car = {
	model: string?,
	profile: any,
	note: any,
	engine: any,
	rungs: { Layer | false },
}

local car: Car? = nil
local roll: Layer? = nil
local gravel: Layer? = nil
local wind: Layer? = nil
local skid: Layer? = nil
local level = 0

local function classOf(model: string?): (string?, string?)
	if not model then
		return nil, nil
	end
	local ok, class, body = pcall(function()
		local classes = require(Game:WaitForChild("classes")) :: any
		local data = require(Game:WaitForChild("data")) :: any
		local def = data.carDef(model)
		return classes.classOf(model).id, def and def.body
	end)
	if ok then
		return class, body
	end
	return nil, nil
end

local function drop(c: Car?)
	if not c then
		return
	end
	for _, l in c.rungs do
		if l then
			l.sound:Destroy()
		end
	end
end

local function carFor(model: string?): Car
	local class, body = classOf(model)
	local profile = EngineNote.profileOf(class, body)
	local engine = EngineSounds.engineFor(class, body)
	local rungs: { Layer | false } = {}
	for i, clip in engine.ladder do
		rungs[i] = layer(clip, engine.target, `engine {clip.rpm}`, true) or false
	end
	return { model = model, profile = profile, note = EngineNote.new(profile), engine = engine, rungs = rungs }
end

-- Ground the tyres crunch on rather than hum.
local SOFT_LANDS: { [EnumItem]: boolean } = {}
for _, name in { "Grass", "LeafyGrass", "Ground", "Sand", "Mud", "Snow", "Pebble" } do
	pcall(function()
		SOFT_LANDS[(Enum.Material :: any)[name]] = true
	end)
end

-- Off (2026-12-14 hotfix): Kegan heard the engine click and the shifts sound bad live. The short
-- engine loops click at their seams; off until it's rebuilt from long, seamless loops.
EngineSound.ENABLED = false

function EngineSound.start()
	if not EngineSound.ENABLED then
		return
	end
	local CarDrive = require(script.Parent:WaitForChild("CarDrive")) :: any
	roll = layer(EngineSounds.ROLL, EngineSounds.ROLL.target, "tyres", true)
	gravel = layer(EngineSounds.GRAVEL, EngineSounds.GRAVEL.target, "gravel", true)
	wind = layer(EngineSounds.WIND, EngineSounds.WIND.target, "wind", true)
	skid = layer(EngineSounds.SKID, EngineSounds.SKID.target, "skid", true)
	RunService.Heartbeat:Connect(function(dt)
		dt = math.min(dt, 0.1)
		local driving = CarDrive.isActive()
		local on = driving and not Mixer.muted() and not Mixer.held()
		level += ((if on then 1 else 0) - level) * (1 - math.exp(-dt / 0.35))
		if not driving and level < 0.003 then
			for _, l in { roll, gravel, wind, skid } do
				set(l, 0, dt, 0.2)
			end
			if car then
				for _, l in car.rungs do
					set(l or nil, 0, dt, 0.2)
				end
			end
			return
		end
		local e = CarDrive.engine()
		if car == nil or car.model ~= e.model then
			drop(car)
			car = carFor(e.model)
		end
		local c = car :: Car
		local speed = CarDrive.speed()
		local throttle = math.max(0, if speed < -0.5 then -e.throttle else e.throttle)
		if e.air then
			-- Off a ramp: the wheels spin free, the revs flare a little.
			throttle *= 0.6
		end
		c.note = EngineNote.step(c.note, c.profile, dt, speed, e.top, throttle)
		local n = c.note
		if n.shifted then
			-- The lever: a soft clunk into the next gear.
			pcall(function()
				local clip = EngineSounds.SHIFT
				if clip and clip.id ~= 0 then
					local s = Mixer.sound(clip.id, Mixer.effects, "Car shift")
					if s then
						s.Volume = EngineSounds.gain(clip, clip.target) * level
						s.PlaybackSpeed = 0.95 + math.random() * 0.1
						s:Play()
						task.delay(2, function()
							s:Destroy()
						end)
					end
				end
			end)
		end
		-- The engine: the two loops either side of the revs, cross-faded, each pitched from the
		-- revs it was recorded at; a little louder up the revs and on the throttle, and brighter on
		-- the throttle (lifting off muffles it, as a real engine does).
		local rev = EngineNote.rev(c.profile, n.rpm)
		local a, b, t = EngineSounds.rungs(c.engine.ladder, n.rpm)
		local loud = 10 ^ ((c.engine.rise * rev - c.engine.rise) / 20) * (0.55 + 0.45 * n.load)
		for i, l in c.rungs do
			if l then
				local share = if i == a and i == b then 1
					elseif i == a then math.cos(t * math.pi / 2)
					elseif i == b then math.sin(t * math.pi / 2)
					else 0
				l.sound.PlaybackSpeed = EngineSounds.pitch(n.rpm, l.rec)
				set(l, level * share * loud, dt, 0.06)
				if l.eq then
					l.eq.HighGain = -14 + 7 * n.load
				end
			end
		end
		-- The tyres, the wind and the drift.
		local v = math.abs(speed)
		local roll01 = math.clamp(v / math.max(e.top, 1), 0, 1)
		local soft = e.floor ~= nil and SOFT_LANDS[e.floor] == true
		local onGround = not e.air
		for _, pair in { { roll, not soft }, { gravel, soft } } do
			local l = pair[1] :: Layer?
			if l then
				l.sound.PlaybackSpeed = 0.8 + 0.4 * roll01
				set(l, if onGround and pair[2] then level * math.sqrt(roll01) else 0, dt, 0.25)
			end
		end
		if wind then
			wind.sound.PlaybackSpeed = 0.85 + 0.3 * roll01
			set(wind, level * roll01 * roll01, dt, 0.4)
		end
		if skid then
			local slip = math.abs(CarDrive.slip())
			local sliding = onGround and CarDrive.drifting() and v > 15
			skid.sound.PlaybackSpeed = 0.9 + 0.2 * roll01
			set(skid, if sliding then level * math.clamp(slip / 0.5, 0.3, 1) else 0, dt, 0.15)
		end
	end)
end

return EngineSound
