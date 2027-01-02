--!strict
-- The sound of your own car while you drive it in the world (client/CarDrive): a real recorded
-- engine (shared/EngineSounds) pitched to the revs that shared/EngineNote's gearbox gives (the revs
-- climb towards the redline, ease down into the next gear and climb again), the tyres rolling on
-- the road (crunching on grass and dirt), the wind with speed, and the tyres squealing softly
-- through a drift. Each class of car has its own engine range and gearbox.
--
-- Kegan (2026-12-14): a vibey game, every sound soft, warm and in the background, and "pure": no
-- clicks. So nothing here loops. Every layer is a bed of two voices of a long recording that take
-- turns: before one runs out the other starts and they cross-fade (equal power) over a couple of
-- seconds, so no recording ever jumps from its end back to its start. Volumes and pitches ease,
-- the highs are rolled off (more so off the throttle, as a real engine muffles when you lift),
-- and there is no gear-change clunk.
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

local rng = Random.new()

---------------------------------------------------------------------------------------------------
-- A bed: two voices of one recording taking turns.

type Bed = {
	voices: { Sound },
	eqs: { EqualizerSoundEffect | false },
	active: number, -- the voice that's on
	handover: number, -- 0..1 through a hand-over to the active voice (1: none going on)
	gain: number,
	level: number, -- eased 0..1
	from: number, -- the stretch of the recording it plays (seconds)
	to: number?,
	playing: boolean,
}

local function bed(clip: any, target: number, name: string): Bed?
	if not clip or clip.id == 0 then
		return nil
	end
	local voices: { Sound } = {}
	local eqs: { EqualizerSoundEffect | false } = {}
	for k = 1, 2 do
		local s = Mixer.sound(clip.id, Mixer.effects, `Car {name} #{k}`)
		if not s then
			for _, v in voices do
				v:Destroy()
			end
			return nil
		end
		s.Looped = false
		s.Volume = 0
		voices[k] = s
		eqs[k] = false
		pcall(function()
			local e = Instance.new("EqualizerSoundEffect")
			e.LowGain, e.MidGain, e.HighGain = 0, 0, -8
			e.Parent = s
			eqs[k] = e
		end)
	end
	return {
		voices = voices,
		eqs = eqs,
		active = 1,
		handover = 1,
		gain = EngineSounds.gain(clip, target),
		level = 0,
		from = clip.from or 0,
		to = clip.to,
		playing = false,
	}
end

-- The stretch a bed plays: its from..to, or the whole recording once it has loaded.
local function span(b: Bed, s: Sound): (number, number)
	local len = s.TimeLength
	local to = b.to or len
	if len > 0 then
		to = math.min(to, len)
	end
	return b.from, to
end

-- Starts voice k somewhere in the stretch (well clear of its end), silent.
local function start(b: Bed, k: number, anywhere: boolean)
	local s = b.voices[k]
	local a, z = span(b, s)
	local seam = EngineSounds.seam(z - a)
	if s.IsLoaded and z - a > seam * 4 then
		-- (Clear of the first second too: a recording can open with a fade-in.)
		local lo = math.min(a + 1, z - seam * 3)
		local hi = if anywhere then z - seam * 3 else math.min(z - seam * 3, lo + 4)
		s.TimePosition = rng:NextNumber(lo, math.max(lo, hi))
	elseif s.IsLoaded then
		s.TimePosition = a
	end
	s.Volume = 0
	s:Play()
end

-- Whether every voice has faded right out (only then may it pause: pausing a sound that can still
-- be heard clicks).
local function silent(b: Bed): boolean
	for _, s in b.voices do
		if s.Volume > b.gain * 0.002 then
			return false
		end
	end
	return true
end

local function stop(b: Bed)
	if b.playing then
		for _, s in b.voices do
			if s.IsPlaying then
				s:Pause()
			end
			s.Volume = 0
		end
		b.playing = false
	end
end

local function drop(b: Bed?)
	if b then
		for _, s in b.voices do
			s:Destroy()
		end
	end
end

-- Runs a bed for one step: eases its level towards want (0..1) with time constant tau, plays it
-- at speed, hands over to the other voice before the playing one runs out.
local function run(b: Bed?, want: number, dt: number, tau: number, speed: number, bright: number?)
	if not b then
		return
	end
	b.level += (want - b.level) * (1 - math.exp(-dt / tau))
	if b.level < 0.002 and want < 0.002 and silent(b) then
		stop(b)
		b.level = 0
		return
	end
	local cur = b.voices[b.active]
	if not b.playing then
		b.playing = true
		local resumed = false
		for _, s in b.voices do
			if s.IsPaused then
				s:Resume()
				resumed = true
			end
		end
		if not resumed then
			b.handover = 1
			start(b, b.active, true)
		end
	end
	-- Hand over a few seconds before the active voice reaches the end of its stretch (or if it
	-- stopped by itself).
	local a, z = span(b, cur)
	local seam = EngineSounds.seam(z - a)
	if b.handover >= 1 and cur.IsLoaded and z > a and (cur.TimePosition >= z - seam * 1.2 or not cur.IsPlaying) then
		b.active = 3 - b.active
		b.handover = 0
		start(b, b.active, false)
	end
	if b.handover < 1 then
		-- (Through the recording's own time: a pitched-up voice gets there sooner.)
		b.handover = math.min(1, b.handover + dt * speed / seam)
	end
	local out, into = EngineSounds.crossfade(b.handover)
	local level = b.gain * b.level
	-- (No voice's volume moves more than a sliver a frame, whatever asks it to: a sudden step,
	-- above all from silence, is a click.)
	local most = b.gain * dt / EngineSounds.RAMP
	for k, s in b.voices do
		s.PlaybackSpeed = speed
		local share = if k == b.active then into else out
		s.Volume = math.clamp(level * share, s.Volume - most, s.Volume + most)
		local eq = b.eqs[k]
		if eq and bright then
			eq.HighGain = bright
		end
		if k ~= b.active and b.handover >= 1 and s.IsPlaying then
			s:Stop()
		end
	end
end

---------------------------------------------------------------------------------------------------
-- Your car.

type Car = {
	model: string?,
	profile: any,
	note: any,
	engine: any,
	low: Bed?,
	high: Bed?,
	pitch: number,
	mix: number, -- eased 0 cruising .. 1 pulling
}

local car: Car? = nil
local roll: Bed? = nil
local gravel: Bed? = nil
local wind: Bed? = nil
local skid: Bed? = nil
local level = 0

local function classOf(model: string?): (string?, string?)
	if not model then
		return nil, nil
	end
	local ok, class, body = pcall(function()
		-- (A Sparkplug Customs build sounds like the engine fitted to it: shared/Workshop.sound.)
		local custom = (require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CustomCars")) :: any).sound(model)
		if custom == "electric" then
			return "compact", "ev"
		elseif custom then
			return custom, nil
		end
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

local function carFor(model: string?): Car
	local class, body = classOf(model)
	local profile = EngineNote.profileOf(class, body)
	local engine = EngineSounds.engineFor(class, body)
	return {
		model = model,
		profile = profile,
		note = EngineNote.new(profile),
		engine = engine,
		low = bed(engine.low, engine.target, "engine"),
		high = if engine.high then bed(engine.high, engine.target, "engine load") else nil,
		pitch = EngineSounds.pitch(engine, 0),
		mix = 0,
	}
end

-- Ground the tyres crunch on rather than hum.
local SOFT_LANDS: { [EnumItem]: boolean } = {}
for _, name in { "Grass", "LeafyGrass", "Ground", "Sand", "Mud", "Snow", "Pebble" } do
	pcall(function()
		SOFT_LANDS[(Enum.Material :: any)[name]] = true
	end)
end

EngineSound.ENABLED = true

-- Your car starting up as the loading screen lifts: the engine catches, the revs rise softly, settle
-- to idle and fade away over a couple of seconds. The same recordings as when you drive it, a little
-- quieter.
function EngineSound.wake(model: string)
	local c = carFor(model)
	local secs, silentFor = 0, 0
	local conn: RBXScriptConnection
	conn = RunService.Heartbeat:Connect(function(dt)
		dt = math.min(dt, 0.1)
		-- (Waits for its recording, but not so long that it starts up well after the screen has gone.)
		local low = c.low
		if low and not low.voices[1].IsLoaded and secs == 0 and silentFor < 0.6 then
			silentFor += dt
			return
		end
		secs += dt
		local loud, rev = EngineNote.wake(secs)
		if silentFor >= 0.6 or Mixer.muted() or Mixer.held() or level > 0.05 then
			loud = 0 -- (muted, or already driving)
		end
		run(low, loud * 0.8, dt, 0.06, EngineSounds.pitch(c.engine, rev), -12)
		if secs > EngineNote.WAKE_S + 0.5 or not low then
			conn:Disconnect()
			drop(c.low)
			drop(c.high)
		end
	end)
end
-- Called each step you drive with the car's model, its engine note (shared/EngineNote), profile, throttle and
-- speed: client/Exhaust's crackles go by the same revs you hear.
EngineSound.heard = nil :: ((string?, any, any, number, number, number) -> ())?

function EngineSound.start()
	if not EngineSound.ENABLED then
		return
	end
	local CarDrive = require(script.Parent:WaitForChild("CarDrive")) :: any
	roll = bed(EngineSounds.ROLL, EngineSounds.ROLL.target, "tyres")
	gravel = bed(EngineSounds.GRAVEL, EngineSounds.GRAVEL.target, "gravel")
	wind = bed(EngineSounds.WIND, EngineSounds.WIND.target, "wind")
	skid = bed(EngineSounds.SKID, EngineSounds.SKID.target, "skid")
	local me = game:GetService("Players").LocalPlayer
	if me and me:GetAttribute("CoverLifted") ~= true then
		me:GetAttributeChangedSignal("SplashStart"):Once(function()
			local model = me:GetAttribute("SplashStart")
			if type(model) == "string" then
				EngineSound.wake(model)
			end
		end)
	end
	RunService.Heartbeat:Connect(function(dt)
		dt = math.min(dt, 0.1)
		local driving = CarDrive.isActive()
		local on = driving and not Mixer.muted() and not Mixer.held()
		level += ((if on then 1 else 0) - level) * (1 - math.exp(-dt / 0.35))
		if not driving and level < 0.003 then
			for _, b in { roll, gravel, wind, skid } do
				run(b, 0, dt, 0.2, 1)
			end
			if car then
				run(car.low, 0, dt, 0.2, car.pitch)
				run(car.high, 0, dt, 0.2, car.pitch)
			end
			return
		end
		local e = CarDrive.engine()
		if car == nil or car.model ~= e.model then
			if car then
				drop(car.low)
				drop(car.high)
			end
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
		if EngineSound.heard and driving and not Mixer.held() then
			EngineSound.heard(e.model, n, c.profile, throttle, speed, dt)
		end
		-- The engine: the cruising and pulling recordings, faded across by the load, pitched
		-- together with the revs (eased, so a shift is a smooth glide down, never a jump); a little
		-- louder up the revs and on the throttle, brighter on the throttle.
		local rev = EngineNote.rev(c.profile, n.rpm)
		c.pitch += (EngineSounds.pitch(c.engine, rev) - c.pitch) * (1 - math.exp(-dt / 0.05))
		local loud = 10 ^ ((c.engine.rise * rev - c.engine.rise) / 20) * (0.6 + 0.4 * n.load)
		-- (Which recording follows your foot, slowly: a shift dips the volume and the brightness, it
		-- doesn't swap recordings.)
		c.mix += (EngineSounds.blend(throttle) - c.mix) * (1 - math.exp(-dt / 0.3))
		local off, pull = EngineSounds.crossfade(if c.high then c.mix else 0)
		local bright = -14 + 7 * n.load
		run(c.low, level * loud * off, dt, 0.08, c.pitch, bright)
		run(c.high, level * loud * pull, dt, 0.08, c.pitch, bright)
		-- The tyres, the wind and the drift.
		local v = math.abs(speed)
		local roll01 = math.clamp(v / math.max(e.top, 1), 0, 1)
		local soft = e.floor ~= nil and SOFT_LANDS[e.floor] == true
		local onGround = not e.air
		local tyres = 0.85 + 0.3 * roll01
		run(roll, if onGround and not soft then level * math.sqrt(roll01) else 0, dt, 0.25, tyres)
		run(gravel, if onGround and soft then level * math.sqrt(roll01) else 0, dt, 0.25, tyres)
		run(wind, level * roll01 * roll01, dt, 0.4, 0.9 + 0.2 * roll01)
		local sliding = onGround and CarDrive.drifting() and v > 15
		local slip = math.abs(CarDrive.slip())
		-- (On ice there's no squeal: client/DriftFx's soft hiss instead.)
		run(skid, if sliding and CarDrive.grip() >= 0.9 then level * math.clamp(slip / 0.5, 0.3, 1) else 0, dt, 0.15, 0.92 + 0.12 * roll01)
	end)
end

return EngineSound
