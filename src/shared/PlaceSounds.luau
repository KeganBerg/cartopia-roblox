--!strict
-- What the world's newer places sound like: Meridian City and Downtown Highvale, the Cartopia
-- Raceway, the farmland, and places under or inside the world (the sewers under Meridian, the ice
-- cave). Real recordings from Roblox's own licensed sound library (Pro Sound Effects, free to use
-- in any experience, played by asset id, so nothing to upload), as the town's birds are
-- (shared/BirdSongs). client/PlaceSounds plays them.
--
-- A place has beds (loops that play while you're there, cross-faded with how close you are) and
-- calls (one-shots now and then, from something near you: a horn from a city car, a moo from a
-- cow in its field, a drip off a sewer wall). Everything is in the Town group, so the Menu's Town
-- sounds switch and slider rule it, as they do the town's own beds and birds.
--
-- rms is each recording's measured loudness (dBFS, the same scale as BirdSongs); a bed's or call's
-- target is how loud it sits. Kegan (2026-12-14): soft, in the background, never the main focus,
-- so every one sits well under the town's own bed (about -24.5 dBFS) and the music.
--
-- Plain arithmetic, so the tests can use it.

local env = (getfenv(1) :: any)
local function shared(name: string): any
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local CityStreets = shared("CityStreets")
local Raceway = shared("Raceway")

local PlaceSounds = {}

export type Clip = { id: number, rms: number, name: string }
export type Bed = { target: number, clips: { Clip } }
export type Call = { target: number, gap: { min: number, max: number }, clips: { Clip }, spread: number? }

PlaceSounds.MAX_VOLUME = 10 -- Roblox's limit for Sound.Volume

-- The Sound.Volume that brings a clip to its target loudness (before the town's own level).
function PlaceSounds.gain(clip: Clip, target: number): number
	return math.min(PlaceSounds.MAX_VOLUME, 10 ^ ((target - clip.rms) / 20))
end

---------------------------------------------------------------------------------------------------
-- The recordings.

PlaceSounds.BEDS = {
	-- The city's streets by day: traffic going by, a block or two of it.
	cityDay = {
		target = -34,
		clips = {
			{ id = 0, rms = -30, name = "City traffic" },
		},
	},
	-- ... and by night: fewer cars, the hum of the place.
	cityNight = {
		target = -37,
		clips = {
			{ id = 0, rms = -30, name = "City night" },
		},
	},
	-- People on the sidewalks talking as they pass (by day; a few at night).
	cityCrowd = {
		target = -37,
		clips = {
			{ id = 0, rms = -30, name = "Street crowd" },
		},
	},
	-- The Raceway's stands: a crowd that swells while a race is on.
	raceCrowd = {
		target = -34,
		clips = {
			{ id = 0, rms = -30, name = "Stadium crowd" },
		},
	},
	-- Race cars screaming round the lap, from the stands (only while a race is on).
	raceEngines = {
		target = -37,
		clips = {
			{ id = 0, rms = -30, name = "Race cars" },
		},
	},
	-- Under Meridian: water running in the channels, the brick tunnels' hollow air.
	sewer = {
		target = -33,
		clips = {
			{ id = 0, rms = -30, name = "Sewer water" },
		},
	},
	-- The ice cave: wind moaning through it.
	iceCave = {
		target = -34,
		clips = {
			{ id = 0, rms = -30, name = "Cave wind" },
		},
	},
} :: { [string]: Bed }

PlaceSounds.CALLS = {
	-- From a city car near you.
	horn = {
		target = -39,
		gap = { min = 7, max = 22 },
		clips = {
			{ id = 0, rms = -20, name = "Car horn" },
		},
	},
	-- Far off, somewhere in the city.
	siren = {
		target = -47,
		gap = { min = 70, max = 160 },
		clips = {
			{ id = 0, rms = -20, name = "Siren" },
		},
	},
	-- A cheer from the stands when a race starts and as cars cross the line.
	cheer = {
		target = -34,
		gap = { min = 9, max = 20 },
		clips = {
			{ id = 0, rms = -20, name = "Crowd cheer" },
		},
	},
	-- Under the city: drips off the walls round you, and a rat now and then.
	drip = {
		target = -38,
		gap = { min = 1.2, max = 4 },
		spread = 30,
		clips = {
			{ id = 0, rms = -20, name = "Water drip" },
		},
	},
	rat = {
		target = -42,
		gap = { min = 12, max = 30 },
		spread = 40,
		clips = {
			{ id = 0, rms = -20, name = "Rat squeak" },
		},
	},
	-- In the ice cave: the ice creaking and cracking, water dripping off it.
	ice = {
		target = -39,
		gap = { min = 8, max = 20 },
		spread = 50,
		clips = {
			{ id = 0, rms = -20, name = "Ice crack" },
		},
	},
	-- The farm animals, from the nearest of their kind.
	cow = { target = -38, gap = { min = 10, max = 26 }, clips = { { id = 0, rms = -20, name = "Cow" } } },
	sheep = { target = -39, gap = { min = 8, max = 22 }, clips = { { id = 0, rms = -20, name = "Sheep" } } },
	horse = { target = -40, gap = { min = 20, max = 45 }, clips = { { id = 0, rms = -20, name = "Horse" } } },
	hen = { target = -40, gap = { min = 6, max = 16 }, clips = { { id = 0, rms = -20, name = "Hens" } } },
	pig = { target = -40, gap = { min = 12, max = 30 }, clips = { { id = 0, rms = -20, name = "Pig" } } },
	rooster = { target = -39, gap = { min = 40, max = 90 }, clips = { { id = 0, rms = -20, name = "Rooster" } } },
	-- A lift arriving at its floor.
	ding = { target = -33, gap = { min = 0, max = 0 }, clips = { { id = 0, rms = -20, name = "Lift ding" } } },
	-- A shop's door as you walk in.
	door = { target = -35, gap = { min = 0, max = 0 }, clips = { { id = 0, rms = -20, name = "Shop door" } } },
} :: { [string]: Call }

---------------------------------------------------------------------------------------------------
-- Where.

-- Full in a city's streets, fading out over CITY_FADE past its outer ones.
PlaceSounds.CITY_FADE = 260
function PlaceSounds.cityAt(x: number, z: number): number
	local best = 0
	for _, d in CityStreets.ALL do
		local dist = CityStreets.distance(d, x, z)
		best = math.max(best, 1 - math.clamp(dist / PlaceSounds.CITY_FADE, 0, 1))
	end
	return best * best
end

-- Full by the lap (stands and all), gone well before Raceway.nearest stops answering.
PlaceSounds.RACE_FULL = 110
PlaceSounds.RACE_NONE = 250
function PlaceSounds.raceAt(x: number, z: number): number
	local d = Raceway.nearest(x, z)
	if d >= PlaceSounds.RACE_NONE then
		return 0
	end
	return 1 - math.clamp((d - PlaceSounds.RACE_FULL) / (PlaceSounds.RACE_NONE - PlaceSounds.RACE_FULL), 0, 1)
end

-- How the city's beds share out by the time of day (night: clock.nightAmount, 0 day .. 1 night).
function PlaceSounds.cityMix(night: number): { day: number, night: number, crowd: number }
	local n = math.clamp(night, 0, 1)
	return { day = 1 - n, night = n, crowd = 1 - 0.7 * n }
end

-- A farm animal calls from within CALL_REACH of you (louder the nearer, by the Sound's roll-off).
PlaceSounds.CALL_REACH = 170
-- Roosters crow round dawn (the web's clock: hour = 12 + phase * 24, so dawn is phase ~0.75)
-- and only now and then through the morning after.
function PlaceSounds.roosterAt(phase: number): number
	local p = phase % 1
	if p > 0.72 and p < 0.85 then
		return 1
	end
	return if p >= 0.85 then 0.15 else 0
end

-- The next pause before a call (rand: 0 <= r < 1).
function PlaceSounds.gap(call: Call, r: number): number
	return call.gap.min + (call.gap.max - call.gap.min) * r
end

-- The next clip to play: any but the one just played (rand: 0 <= r < 1).
function PlaceSounds.pick(count: number, last: number?, r: number): number
	if count <= 1 then
		return 1
	end
	local i = 1 + math.floor(r * (count - 1))
	if last and i >= last then
		i += 1
	end
	return i
end

-- Places under the world (registered by their own modules: client/PlaceSounds.place) take the
-- outdoor sounds away: the town's beds, its birds, the city's traffic. cover 0..1.
function PlaceSounds.outdoor(cover: number): number
	return 1 - math.clamp(cover, 0, 1)
end

return PlaceSounds
