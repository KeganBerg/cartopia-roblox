--!strict
-- Rave Mode's music, as the web game's lib/technoMusic.ts plays its techno track: a ten-second
-- build-up that fades in from silence through the warning so nobody is startled, then the drop,
-- looping (Kegan's recordings: build-up and drop-loop). Everyone hears the same moment: where it
-- is comes from the wall clock and the drop, not from when this player's sound started.
--
--   Rave.start(dropAt)   dropAt: when the drop lands, in ms since the epoch (Unix time), as the
--                        web's technoDrop(); the build-up plays through the ten seconds before.
--                        Leave it out for a drop ten seconds from now.
--   Rave.stop()          the event's over: a short fade, then the town's music comes back.
--   Rave.isOn()
--   Rave.beatNow(now)    the moment (ms) to hand techno.technoBeat / technoToDrop so the lights
--                        land on the beats you hear (client/Rave draws with it).
--
-- It runs on the Music switch and slider, louder than the town's music (it's a party), falls
-- silent while muted and during races and arcade games, and the town's music and the club give
-- way to it while it's on (the town's sounds turn down by half).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Assets = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("AudioAssets")) :: any
local RaveTime = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RaveTime"))
local Mixer = require(script.Parent.Mixer)
local Music = require(script.Parent.Music)
local Ambience = require(script.Parent.Ambience)
local Club = require(script.Parent.Club)

local Rave = {}

-- techno.ts BUILD_MS: the warning before the drop.
local BUILD = 10
-- How loud it runs at full music slider (technoMusic.ts TRIM for our own track).
local TRIM = 0.85

-- Where the recording's first kick lands after the drop (shared/RaveTime.FIRST_BEAT_MS).
local FIRST_BEAT = RaveTime.FIRST_BEAT_MS / 1000

local BUILDUP = Assets.rave["build-up"]
local DROP = Assets.rave["drop-loop"]

local dropAt: number? = nil
local changed = Instance.new("BindableEvent")
Rave.changed = changed.Event

local buildSound: Sound? = nil
local dropSound: Sound? = nil
local quietSince = 0
-- When each sound was last moved (os.clock), so it's never moved again before it has settled.
local movedAt: { [Sound]: number } = {}
-- How far the music you hear is ahead of the wall clock (s), smoothed, so the lights follow the
-- sound itself (a slow load, a hitch, a loop) rather than a timer next to it.
local heard = 0
local heardWant = 0

local function tell(on: boolean)
	Music.rave(on)
	Club.rave(on)
	Ambience.rave(on)
end

function Rave.isOn(): boolean
	return dropAt ~= nil
end

function Rave.start(at: number?)
	dropAt = at or DateTime.now().UnixTimestampMillis + BUILD * 1000
	tell(true)
	changed:Fire(true)
end

-- The moment to draw at: wall-clock `now` (ms), moved to the music's own beat grid, and on by
-- however far the playing sound is from where the clock says it should be. With the music off or
-- muted it's the wall clock alone, which every player shares.
function Rave.beatNow(now: number): number
	return now + (heard - FIRST_BEAT) * 1000
end

function Rave.stop()
	if not dropAt then
		return
	end
	dropAt = nil
	tell(false)
	changed:Fire(false)
end

-- How far faded in, s seconds after the warning started: from silence to full over the warning,
-- gently at first (technoMusic.ts fadeAt).
function Rave.fadeAt(s: number): number
	local x = math.clamp(s / BUILD, 0, 1)
	return x * x
end

local function free()
	if buildSound then
		buildSound:Destroy()
	end
	if dropSound then
		dropSound:Destroy()
	end
	buildSound, dropSound = nil, nil
	table.clear(movedAt)
end

-- The drop's sound, made (and so loading) as soon as it's wanted: during the build-up, so it's
-- ready on the drop instead of going quiet while it loads.
local function makeDrop()
	if not dropSound and DROP and DROP.id ~= 0 then
		dropSound = Mixer.sound(DROP.id, Mixer.music, "Rave drop")
		if dropSound then
			Mixer.region(dropSound, DROP.loop.start, DROP.loop.length, true)
			dropSound.TimePosition = DROP.loop.start
		end
	end
end

-- Keeps a sound where it should be, moving it only when it's well out (a load, a real hitch):
-- see RaveTime.needsSeek for why small drift is left alone.
local function keep(s: Sound, want: number, loop: number?)
	local off = math.abs(s.TimePosition - want)
	if loop then
		off = math.min(off, loop - off)
	end
	local t = os.clock()
	if s.IsLoaded and RaveTime.needsSeek(off, t - (movedAt[s] or -math.huge)) then
		s.TimePosition = want
		movedAt[s] = t
	end
end

-- Runs the music while an event is on (Sounds.start calls it once).
function Rave.listen()
	RunService.Heartbeat:Connect(function(dt)
		-- Ease the lights' clock onto the sound (a quarter second), jump if it's well out.
		if math.abs(heardWant - heard) > 0.25 then
			heard = heardWant
		else
			heard += (heardWant - heard) * (1 - math.exp(-dt / 0.25))
		end
		heardWant = 0
		local m = Mixer.settings().music
		local on = dropAt ~= nil and m.on and not Mixer.muted() and not Mixer.racing() and not Mixer.held() and Mixer.under() < 0.5
		if not on then
			local tau = if dropAt then 0.2 else 0.8
			for _, s in { buildSound, dropSound } do
				if s then
					Mixer.ease(s :: Sound, 0, tau, dt)
				end
			end
			-- While the rave is still on (a race, a menu with its own camera, the Sound switch)
			-- the music keeps running at nothing, so it's back the moment it's wanted, without a
			-- reload; it's let go only once the rave is over.
			if (buildSound or dropSound) and not dropAt then
				if quietSince == 0 then
					quietSince = os.clock()
				elseif os.clock() - quietSince > 4 then
					free()
				end
			end
			return
		end
		quietSince = 0
		local s = (DateTime.now().UnixTimestampMillis - ((dropAt :: number) - BUILD * 1000)) / 1000
		local level = TRIM * Rave.fadeAt(s)
		if s < BUILD then
			if not buildSound and BUILDUP and BUILDUP.id ~= 0 then
				buildSound = Mixer.sound(BUILDUP.id, Mixer.music, "Rave build-up")
				if buildSound then
					buildSound:Play()
				end
			end
			if buildSound then
				keep(buildSound, math.max(0, s))
				Mixer.ease(buildSound, level, 0.15, dt)
				if buildSound.IsLoaded and buildSound.IsPlaying and s > 0 then
					heardWant = RaveTime.drift(buildSound.TimePosition, s)
				end
			end
			makeDrop()
		else
			if buildSound then
				Mixer.ease(buildSound, 0, 0.1, dt)
				if s > BUILD + 1 then
					buildSound:Destroy()
					buildSound = nil
				end
			end
			makeDrop()
			if dropSound and not dropSound.IsPlaying then
				dropSound:Play()
			end
			if dropSound then
				local want = DROP.loop.start + (s - BUILD) % DROP.loop.length
				keep(dropSound, want, DROP.loop.length)
				Mixer.ease(dropSound, level, 0.15, dt)
				if dropSound.IsLoaded and dropSound.IsPlaying then
					heardWant = RaveTime.drift(dropSound.TimePosition, want, DROP.loop.length)
				end
			end
		end
	end)
end

return Rave
