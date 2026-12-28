--!strict
-- The racing soundtrack: while you race, one of the six racing songs (tools/audio/racemusic.py) plays
-- in place of everything else musical: the town's songs, the nightclub's and the After Dark meet's
-- beat, Rave Mode's, a place's own (Mango Key's, 1955's). They all come back when the race is over,
-- however it ended: out in the world client/RaceLock says when one's on, from the countdown to the
-- finish, LEAVE RACE or a cancelled start; the drag strip's and the karts' own screens say so
-- themselves (Race.set), result card included.
-- What counts as a race, how loud and which song next: shared/RaceMusic. It follows the Menu's Music
-- switch and slider and the Sound switch (the Music group).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Assets = require(Shared:WaitForChild("AudioAssets")) :: any
local Rules = require(Shared:WaitForChild("RaceMusic")) :: any
local RaceLock = require(script.Parent.Parent.RaceLock) :: any
local Mixer = require(script.Parent.Mixer)
local Music = require(script.Parent.Music)

local Race = {}

local SONGS: { { key: string, id: number } } = {}
for key, e in (Assets.race or {}) :: any do
	table.insert(SONGS, { key = key, id = e.id })
end
table.sort(SONGS, function(a, b)
	return a.key < b.key
end)

-- The race screens that are up ("drag", "kart").
local screens: { [string]: boolean } = {}
function Race.set(key: string, on: boolean)
	screens[key] = if on then true else nil
end

function Race.racing(): boolean
	return next(screens) ~= nil or RaceLock.any(Rules.isRace)
end

local recent: { string } = {}
local since = 0 -- when the song now playing started (os.clock)
local sound: Sound? = nil
local playing: string? = nil
function Race.nowPlaying(): string?
	return playing
end

local function drop()
	if sound then
		sound:Destroy()
	end
	sound, playing = nil, nil
end

local function start()
	local choices = Rules.choices(SONGS, recent)
	if #choices == 0 then
		return
	end
	local song = choices[math.random(1, #choices)]
	local s = Mixer.sound(song.id, Mixer.music, `Race {song.key}`)
	if not s then
		return
	end
	table.insert(recent, song.key)
	if #recent > 3 then
		table.remove(recent, 1)
	end
	sound, playing, since = s, song.key, os.clock()
	s:Play()
	-- (A long race: the next song follows on.)
	s.Ended:Connect(function()
		if sound == s then
			drop()
		end
	end)
end

function Race.start()
	local over = math.huge -- seconds since the last race ended
	local paused = false
	RunService.Heartbeat:Connect(function(dt: number)
		if Race.racing() then
			over = 0
		else
			over += dt
		end
		-- (None uploaded, or none that load: the town's music carries on as before.)
		local on = over < Rules.LINGER and #Rules.choices(SONGS, {}) > 0
		-- (Everything else musical gives way: Music here, the rest by Mixer.racing.)
		Mixer.setRacing(on)
		Music.duck(if on then 1 else 0, "race")
		local m = Mixer.settings().music
		if on and m.on and not Mixer.muted() then
			if not sound then
				start()
			end
			local s = sound
			if s and not s.IsLoaded and not paused and os.clock() - since > Rules.LOAD then
				-- It won't load: never again this visit, on to another.
				for _, song in SONGS do
					if song.key == playing then
						song.id = 0
					end
				end
				drop()
				return
			end
			if s then
				if paused then
					s:Resume()
				end
				Mixer.ease(s, Rules.TRIM, 0.35, dt)
			end
			paused = false
			return
		end
		local s = sound
		if not s then
			paused = false
			return
		end
		if not paused then
			Mixer.ease(s, 0, 0.5, dt)
			if s.Volume < 0.002 then
				s.Volume = 0
				s:Pause()
				paused = true
			end
		elseif over > Rules.WAIT then
			drop()
			paused = false
		end
	end)
end

return Race
