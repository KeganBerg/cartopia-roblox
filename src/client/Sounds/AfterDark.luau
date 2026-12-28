--!strict
-- The After Dark meet's beat (shared/AfterDark): while the meet is on, the DJ plays one of Kegan's
-- club recordings all night (a different one from the nightclub's, a different one each night),
-- heard as you come near the meet: soft and muffled from down the street, fuller once you're in
-- it, never loud (Kegan's sound rule, 2026-12-14: soft, background, satisfying, never the focus).
-- It takes the town music's place while you're there (Music.duck), follows the Town sounds switch
-- and slider, and goes quiet in races and once the meet packs up at dawn.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Assets = require(Shared:WaitForChild("AudioAssets")) :: any
local AD = require(Shared:WaitForChild("AfterDark")) :: any
local ClubSet = require(Shared:WaitForChild("ClubSet")) :: any
local ClubHear = require(Shared:WaitForChild("ClubHear")) :: any
local Game = Shared:WaitForChild("Game")
local clock = require(Game:WaitForChild("clock")) :: any
local Mixer = require(script.Parent.Mixer)
local Music = require(script.Parent.Music)

local AfterDarkSound = {}

AfterDarkSound.FULL = 40 -- studs past the meet's reach: full (soft) volume inside this
AfterDarkSound.HEAR = 260 -- and heard out to this past it, fading and muffling
AfterDarkSound.GAIN = 0.55 -- of the club's own level (ClubHear.GAIN): background, not the focus

local player = Players.LocalPlayer

type Track = { key: string, id: number, start: number, length: number }
local TRACKS: { Track } = {}
for key, e in Assets.club do
	if e.loop then
		table.insert(TRACKS, { key = key, id = e.id, start = e.loop.start, length = e.loop.length })
	end
end
table.sort(TRACKS, function(a, b)
	return a.key < b.key
end)

-- How loud (0..1) and how full (0 muffled .. 1 full) the beat is d studs from the meet's middle.
function AfterDarkSound.level(d: number, reach: number): (number, number)
	local past = d - reach - AfterDarkSound.FULL
	if past <= 0 then
		return 1, 1
	end
	local k = 1 - math.clamp(past / AfterDarkSound.HEAR, 0, 1)
	-- (Eased: it fades in gently as you come down the street.)
	k = k * k * (3 - 2 * k)
	return k, k * k
end

-- Tonight's track (night n: a few tracks on from the club's, so the two never play the same one).
function AfterDarkSound.trackOf(night: number): number
	return (ClubSet.trackOf(night, #TRACKS) + 5) % math.max(1, #TRACKS)
end

function AfterDarkSound.start()
	if #TRACKS == 0 then
		return
	end
	local sound: Sound? = nil
	local current: Track? = nil
	local eq: EqualizerSoundEffect? = nil
	local acc = 0
	local n, full = 0, 0
	local function stop()
		if sound then
			sound:Destroy()
		end
		sound, current, eq = nil, nil, nil
	end
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc >= 0.1 then
			acc = 0
			n, full = 0, 0
			local id = workspace:GetAttribute("AfterDark")
			local spot = type(id) == "string" and AD.byId[id]
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local racing = player:GetAttribute("Racing") == true
			if spot and root and not racing then
				local p = root.Position
				local d = (Vector3.new(spot.x, spot.y, spot.z) - p).Magnitude
				local k, f = AfterDarkSound.level(d, spot.reach)
				local gate = if Mixer.racing() or Mixer.held() or Mixer.muted() or not Mixer.settings().town.on then 0 else 1 - Mixer.under()
				n, full = k * gate, f
			end
			Music.duck(n, "afterdark")
		end
		if n <= 0.001 then
			if sound then
				Mixer.ease(sound, 0, 0.6, dt)
				if sound.Volume < 0.005 then
					stop()
				end
			end
			return
		end
		local wall = DateTime.now().UnixTimestampMillis
		local night = math.floor(wall / clock.DAY_MS)
		local track = TRACKS[AfterDarkSound.trackOf(night) + 1]
		if track ~= current or not sound then
			stop()
			if not track or track.id == 0 then
				return
			end
			current = track
			sound = Mixer.sound(track.id, Mixer.town, `AfterDark {track.key}`)
			if not sound then
				return
			end
			local s0 = sound :: Sound
			Mixer.region(s0, track.start, track.length, true)
			s0.Volume = 0
			s0.TimePosition = track.start + ((wall - night * clock.DAY_MS) / 1000) % track.length
			-- (Muffled from afar: the highs rolled off, as if heard round the corner.)
			local e = Instance.new("EqualizerSoundEffect")
			e.Name = "Distance"
			e.Priority = 2
			e.Parent = s0
			eq = e
			s0:Play()
		end
		local s = sound :: Sound
		if eq then
			local e = eq :: EqualizerSoundEffect
			e.HighGain = -24 + 20 * full
			e.MidGain = -10 + 9 * full
			e.LowGain = 0
		end
		Mixer.ease(s, n * ClubHear.GAIN * AfterDarkSound.GAIN, 0.6, dt)
	end)
end

return AfterDarkSound
