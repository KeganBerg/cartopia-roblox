--!strict
-- Plays the town's birds (Shared.BirdSongs): real recordings from Roblox's licensed sound library,
-- by asset id. Ambience drives it each frame with the town's level, how dark it is and how calm
-- the weather is, so the birds follow the Town sounds switch and slider, races (Mixer.hold), Rave
-- Mode, night and the weather exactly as the beds under them do.
--
-- By day one of the season's bird beds plays at a time; a few seconds before it ends the next one
-- (never the same twice running) fades in over it. At night an owl calls now and then.
-- At most three Sounds play at once: cheap.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BirdSongs = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("BirdSongs")) :: any
local Mixer = require(script.Parent.Mixer)

local Birds = {}

type Bed = { sound: Sound, gain: number, mix: number, want: number }
local beds: { Bed } = {}
local current: number? = nil
local owls: { { sound: Sound, gain: number } } = {}
local owlIn = 0
local rng = Random.new()
local playing = false

function Birds.start(season: string)
	local day = BirdSongs.day(season)
	for _, clip in day.clips do
		local s = Mixer.sound(clip.id, Mixer.town, `Birds {clip.name}`)
		if s then
			table.insert(beds, { sound = s, gain = BirdSongs.gain(clip, day.target), mix = 0, want = 0 })
		end
	end
	for _, clip in BirdSongs.OWLS.clips do
		local s = Mixer.sound(clip.id, Mixer.town, `Birds {clip.name}`)
		if s then
			table.insert(owls, { sound = s, gain = BirdSongs.gain(clip, BirdSongs.OWLS.target) })
		end
	end
	owlIn = rng:NextNumber(5, BirdSongs.OWLS.gap.max)
end

local function nextBed()
	if #beds == 0 then
		return
	end
	local i = BirdSongs.pick(#beds, current, rng:NextNumber())
	if current then
		beds[current].want = 0
	end
	current = i
	local b = beds[i]
	b.want = 1
	b.sound.TimePosition = 0
	b.sound:Play()
end

-- level: the town's own level (0 when held, muted or switched off); night: clock.nightAmount;
-- calm: the calm bed's share of the weather.
function Birds.update(dt: number, level: number, night: number, calm: number)
	if level < 0.001 then
		if playing then
			playing = false
			for _, b in beds do
				b.sound:Pause()
			end
		end
		return
	end
	if not playing then
		playing = true
		for _, b in beds do
			if b.mix > 0.001 or b.want > 0 then
				b.sound:Resume()
			end
		end
	end

	-- Day: keep a bed going, handing over to the next one as it nears its end.
	local share = BirdSongs.dayShare(night, calm)
	if current == nil then
		nextBed()
	else
		local s = beds[current].sound
		if s.TimeLength > BirdSongs.FADE * 2 and s.TimePosition >= s.TimeLength - BirdSongs.FADE then
			nextBed()
		elseif not s.IsPlaying and s.IsLoaded then
			nextBed()
		end
	end
	local a = 1 - math.exp(-dt / (BirdSongs.FADE / 3))
	for _, b in beds do
		b.mix += (b.want - b.mix) * a
		b.sound.Volume = level * b.gain * share * b.mix
		if b.want == 0 and b.mix < 0.002 and b.sound.IsPlaying then
			b.sound:Stop()
			b.mix = 0
		end
	end

	-- Night: an owl now and then.
	local owl = BirdSongs.owlShare(night, calm)
	if owl > 0 and #owls > 0 then
		owlIn -= dt
		if owlIn <= 0 then
			owlIn = rng:NextNumber(BirdSongs.OWLS.gap.min, BirdSongs.OWLS.gap.max)
			local o = owls[rng:NextInteger(1, #owls)]
			o.sound.PlaybackSpeed = rng:NextNumber(0.96, 1.04)
			o.sound.Volume = level * o.gain * owl * rng:NextNumber(0.6, 1)
			o.sound:Play()
		end
	end
end

return Birds
