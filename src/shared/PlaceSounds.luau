--!strict
-- What the world's newer places sound like: Velora City and Downtown Highvale, the Cartopia
-- Raceway, the farmland, and places under or inside the world (the sewers under Velora, the ice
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
export type Bed = { target: number, clips: { Clip }, music: boolean? } -- music: in the Music group
export type Call = { target: number, gap: { min: number, max: number }, clips: { Clip }, spread: number? }

PlaceSounds.MAX_VOLUME = 10 -- Roblox's limit for Sound.Volume

-- The Sound.Volume that brings a clip to its target loudness (before the town's own level).
function PlaceSounds.gain(clip: Clip, target: number): number
	return math.min(PlaceSounds.MAX_VOLUME, 10 ^ ((target - clip.rms) / 20))
end

---------------------------------------------------------------------------------------------------
-- The recordings.

-- (rms here is from PlaybackLoudness measured in Studio, 2026-12-14, against the town's bird beds:
-- dBFS ~ 20 log10(mean loudness) - 59. Beds were picked for an even level, no sudden shouts or
-- honks in them, so they stay in the background.)
PlaceSounds.BEDS = {
	-- The city's streets by day: traffic going by a block or two off.
	cityDay = {
		target = -31,
		clips = {
			{ id = 9112759095, rms = -35.9, name = "City Day Ambience 3" },
			{ id = 9112887850, rms = -35.5, name = "Traffic Ca 1" },
			{ id = 9112891623, rms = -30.5, name = "Urban Traffic 2 (distant horns)" },
		},
	},
	-- ... and by night: fewer cars, the hum of the place.
	cityNight = {
		target = -34,
		clips = {
			{ id = 9112819963, rms = -37.6, name = "Las Vegas Night Traffic 1" },
			{ id = 9112819974, rms = -38.9, name = "Las Vegas Night Traffic 2" },
		},
	},
	-- People on the sidewalks talking as they pass (by day; a few at night).
	cityCrowd = {
		target = -35,
		clips = {
			{ id = 9112821092, rms = -32.1, name = "Las Vegas Shopping Mall 2" },
			{ id = 9112841064, rms = -32.9, name = "Outdoor Walla 2" },
			{ id = 9112879448, rms = -31.5, name = "Street Crowd 2 (footsteps, heels)" },
		},
	},
	-- The Raceway's stands: a crowd that swells while a race is on.
	raceCrowd = {
		target = -34,
		clips = {
			{ id = 9119562843, rms = -20.7, name = "Stadium Crowd 2" },
			{ id = 9119562234, rms = -19.0, name = "Stadium Crowd 1" },
		},
	},
	-- Race cars round the lap, from the stands (only while a race is on).
	raceEngines = {
		target = -38,
		clips = {
			{ id = 9112782186, rms = -19.8, name = "Formula One Race Car 2" },
		},
	},
	-- Round a farmstead: the yard's own life far off (a dog, a rooster, the breeze).
	farm = {
		target = -40,
		clips = {
			{ id = 9112777716, rms = -43.6, name = "Farmland Presence 1" },
			{ id = 9112777821, rms = -42.1, name = "Farmland Presence 2" },
			{ id = 9112778045, rms = -46.7, name = "Farmland Presence 3" },
		},
	},
	-- Under Velora: water running in the channels, the tunnels' hollow air.
	sewer = {
		target = -34,
		clips = {
			{ id = 9118187543, rms = -22.2, name = "River Water 1 (inside a tunnel)" },
			{ id = 9119643885, rms = -42.3, name = "Storm Drain Presence 2" },
		},
	},
	-- The Catacombs' bone halls and dungeons: only the hollow air of deep stone tunnels, softer
	-- than the sewers (no running water down there).
	catacombs = {
		target = -37,
		clips = {
			{ id = 9119643885, rms = -42.3, name = "Storm Drain Presence 2" },
		},
	},
	-- The ice cave: a thin wind whistling through it.
	iceCave = {
		target = -35,
		clips = {
			{ id = 9114057104, rms = -47.0, name = "Desert Wind Whistley Light Gusts 1" },
			{ id = 9114057128, rms = -49.2, name = "Desert Wind Whistley Light Gusts 2" },
		},
	},
	-- Their own music, in place of the game's (Kegan, 2026-12-14: the game's music stops in the
	-- sewers and their own plays; nothing else from above is heard). Kegan (2026-12-17): the warm
	-- lo-fi tracks sounded like the city's music carrying on down there; the sewers want their own,
	-- dark and creepy. Slow drones and low pulses, no stabs or screams, so it creeps rather than
	-- jumps. (APM library music, free in the Creator Store. rms measured in Studio, 2026-12-17, as
	-- above, over three 4 s stretches of each: Dark Sewer and Creepy Night are mastered far louder
	-- than the two drones, so each gets its own gain and all four sit at the same soft level.)
	sewerMusic = {
		target = -34,
		music = true,
		clips = {
			{ id = 1839456798, rms = -9.2, name = "Dark Sewer (APM, Atmospheric Bass Drama: low synth pulse)" },
			{ id = 1846999567, rms = -12.2, name = "Creepy Night (APM, Creative Drones & Clusters)" },
			{ id = 71555461626609, rms = -19.3, name = "The Lurking Dread (APM, Scary Drones & Textures)" },
			{ id = 135913400399552, rms = -18.1, name = "Dreadful Descent (APM, Horror Atmosphere)" },
		},
	},
	iceCaveMusic = {
		target = -34,
		music = true,
		clips = {
			{ id = 9038245632, rms = -20, name = "Dreams of Glass (Cezame, crystal bowls)" },
			{ id = 9038245085, rms = -20, name = "Pagoda in the Rain (Cezame, crystalline, serene)" },
		},
	},
	-- Station 13 (client/StationThirteen): aboard the last train, a subway train's steady roll; in the
	-- depot, Leroy's guitar.
	trainRide = {
		target = -33,
		clips = {
			{ id = 9118773471, rms = -48, name = "San Francisco Bart Train 2 (Pro Sound Effects, steady)" },
		},
	},
	depotGuitar = {
		target = -31,
		music = true,
		clips = {
			{ id = 1839919878, rms = -14.2, name = "Peaceful Journey 30 (APM, quiet guitar)" },
		},
	},
	-- Mango Key (client/IslandLife registers it): soft waves lapping the beaches, the steadiest of
	-- the long wave recordings (p95 about twice its mean), and the island's own slow, warm tune in
	-- place of the game's music. (Measured in Studio 2026-12-24 as above: PlaybackLoudness on the
	-- client through a silent group, 9 s from 20 s in.)
	islandWaves = {
		target = -33,
		clips = {
			{ id = 135728340630090, rms = -20.3, name = "Gentle Ocean Waves (Audiolof)" },
		},
	},
	-- The Sundown Badlands: the same light desert gusts as the ice cave's, but further off and
	-- softer, under everything (the game's music plays on over it).
	desertWind = {
		target = -39,
		clips = {
			{ id = 9114057104, rms = -47.0, name = "Desert Wind Whistley Light Gusts 1" },
			{ id = 9114057128, rms = -49.2, name = "Desert Wind Whistley Light Gusts 2" },
		},
	},
	-- A sandstorm over the Dune Sea (client/Sandglass): the same gusts, closer and fuller, still
	-- under everything else.
	sandstorm = {
		target = -31,
		clips = {
			{ id = 9114057104, rms = -47.0, name = "Desert Wind Whistley Light Gusts 1" },
			{ id = 9114057128, rms = -49.2, name = "Desert Wind Whistley Light Gusts 2" },
		},
	},
	-- Snowcrest Peaks: the same light gusts again, softer still, a hush of mountain air under the
	-- village's own life.
	snowWind = {
		target = -41,
		clips = {
			{ id = 9114057104, rms = -47.0, name = "Desert Wind Whistley Light Gusts 1" },
			{ id = 9114057128, rms = -49.2, name = "Desert Wind Whistley Light Gusts 2" },
		},
	},
	-- The Lost Valley (client/LostValley): warm-weather birds whatever the season outside (the
	-- summer towns' recordings, shared/BirdSongs), and its river, louder the nearer you are.
	valleyBirds = {
		target = -35,
		clips = {
			{ id = 9116969481, rms = -43.2, name = "Morning Birds 5" },
			{ id = 9119383249, rms = -47.6, name = "Sonoma Birds 1" },
		},
	},
	valleyRiver = {
		target = -35,
		clips = {
			{ id = 9118187543, rms = -22.2, name = "River Water 1" },
		},
	},
	-- Up Station VLRA's mast in 1955 (client/PastLife): the same gusts, closer the higher you climb.
	mastWind = {
		target = -36,
		clips = {
			{ id = 9114057104, rms = -47.0, name = "Desert Wind Whistley Light Gusts 1" },
			{ id = 9114057128, rms = -49.2, name = "Desert Wind Whistley Light Gusts 2" },
		},
	},
	-- Velora in 1955 (client/PastLife): crickets on a warm evening, far under everything, and a slow
	-- jazz quartet as if from a radio left on somewhere, in place of the game's music. (Measured in
	-- Studio 2026-12-27 as above, three stretches of each; the steadiest and softest of what the
	-- library has for the time.)
	pastEvening = {
		target = -42,
		clips = {
			{ id = 108750790460172, rms = -14.7, name = "Night Cricket Stillness A (Rajiv)" },
			{ id = 108819773799825, rms = -12.9, name = "Night Cricket Stillness B (Rajiv)" },
		},
	},
	pastMusic = {
		target = -34,
		music = true,
		clips = {
			{ id = 72917542405568, rms = -19.6, name = "The Fading Hour (Jazz Plus Coffee)" },
			{ id = 134009919907652, rms = -17.4, name = "Empty Chair by the Window (New York Jazz Cafe Band)" },
			{ id = 123044646292211, rms = -17.1, name = "The Last Song Before Closing Time (Morning Velvet Jazz)" },
			{ id = 134680858099744, rms = -16.2, name = "Late Night Saxophone (New York Jazz Cafe Band)" },
		},
	},
	islandMusic = {
		target = -34,
		music = true,
		clips = {
			{ id = 9043828544, rms = -18.5, name = "Maui Beach (APM)" },
		},
	},
	-- By a Symphony Hall's doors (client/LandmarkLife): a string quartet rehearsing inside.
	symphonyMusic = {
		target = -34,
		music = true,
		clips = {
			{ id = 1843536527, rms = -35, name = "Emperor Quartet, Poco Adagio Cantabile (APM, Haydn)" },
		},
	},
} :: { [string]: Bed }

PlaceSounds.CALLS = {
	-- Mango Key: a gull calling somewhere over the beach now and then (a short squawk between long
	-- quiet, so it sits low like the drips), and a steel drum drifting over from far off.
	gull = {
		target = -51,
		gap = { min = 14, max = 36 },
		spread = 70,
		clips = {
			{ id = 9118858265, rms = -46.1, name = "Seagull Squawks 2" },
			{ id = 9118858259, rms = -39.0, name = "Seagull Squawks 3" },
		},
	},
	steelDrum = {
		target = -44,
		gap = { min = 70, max = 160 },
		spread = 150,
		clips = {
			{ id = 1845934007, rms = -23.6, name = "Steel Drum Atmosphere A (APM, Keron Roberts)" },
		},
	},
	-- The Sundown Badlands: a hawk crying somewhere high over the desert, now and then, far off.
	-- (Measured in Studio 2026-12-26 as above: the shortest and softest of Pro Sound Effects' three.)
	hawk = {
		target = -53,
		gap = { min = 40, max = 100 },
		spread = 160,
		clips = {
			{ id = 9125598512, rms = -30.7, name = "Hawk Bird Screeching Calls Long Whining Squeaks 1" },
		},
	},
	-- From a city car near you, now and then.
	horn = {
		target = -37,
		gap = { min = 7, max = 20 },
		clips = {
			{ id = 9120382911, rms = -24.8, name = "Vehicle Horn 4" },
			{ id = 9120382947, rms = -25.2, name = "Vehicle Horn 5" },
			{ id = 9114402619, rms = -22.7, name = "Car Dual Horn 9" },
		},
	},
	-- Pigeons taking off somewhere along the street, by day.
	pigeons = {
		target = -43,
		gap = { min = 25, max = 60 },
		spread = 45,
		clips = {
			{ id = 9125739365, rms = -47.0, name = "Pigeon Wing Flaps Fly Away" },
		},
	},
	-- A cheer from the stands as a race starts and while it runs.
	cheer = {
		target = -35,
		gap = { min = 18, max = 40 },
		clips = {
			{ id = 9120974402, rms = -22.8, name = "Wrestling Crowd 4" },
			{ id = 9120974708, rms = -23.9, name = "Wrestling Crowd 8" },
		},
	},
	-- Under the city and in the cave: drips off the walls round you, a rat now and then. Kegan
	-- (2026-12-14): the drips were "WAY too loud". A drip is a sharp click between long quiet, so
	-- its measured mean (rms) says far less than it sounds: it sits 13 dB lower than the beds'
	-- rule would put it, less often, further off.
	drip = {
		target = -52,
		gap = { min = 6, max = 14 },
		spread = 50,
		clips = {
			{ id = 9126190364, rms = -45.6, name = "Cave Water Drop 1" },
			{ id = 9126190492, rms = -46.1, name = "Cave Water Drop 2" },
			{ id = 9126181980, rms = -45.4, name = "Water Drip Distant" },
		},
	},
	rat = {
		target = -43,
		gap = { min = 14, max = 34 },
		spread = 40,
		clips = {
			{ id = 9118058248, rms = -45.2, name = "Rat Squeaks 18" },
			{ id = 9118058682, rms = -45.4, name = "Rat Squeaks 22" },
		},
	},
	-- In the ice cave: the ice creaking and cracking somewhere off.
	ice = {
		target = -40,
		gap = { min = 9, max = 22 },
		spread = 50,
		clips = {
			{ id = 9114858767, rms = -49.8, name = "Ice Cracks 1" },
			{ id = 9114858761, rms = -36.7, name = "Ice Cracks 2" },
		},
	},
	-- The farm animals, from the nearest of their kind.
	cow = {
		target = -39,
		gap = { min = 12, max = 30 },
		clips = {
			{ id = 9113626094, rms = -27.8, name = "Bull Bellows 1" },
			{ id = 9113626093, rms = -27.5, name = "Bull Bellows 7" },
			{ id = 9113629087, rms = -27.5, name = "Bull Bellows 3" },
		},
	},
	sheep = {
		target = -40,
		gap = { min = 9, max = 24 },
		clips = {
			{ id = 9119066777, rms = -26.3, name = "Sheep Blats 18" },
			{ id = 9119065374, rms = -21.9, name = "Sheep Blats 1" },
		},
	},
	pig = {
		target = -41,
		gap = { min = 12, max = 30 },
		clips = {
			{ id = 9117358550, rms = -51.0, name = "Pig Grunts 2" },
			{ id = 9117344730, rms = -53.4, name = "Pig Grunts 2b" },
		},
	},
	-- The lift's doors opening at your floor.
	ding = { target = -36, gap = { min = 0, max = 0 }, clips = { { id = 9114305596, rms = -36.1, name = "Elevator Doors Open Close 13" } } },
	-- A shop's door bell as you walk in.
	door = { target = -37, gap = { min = 0, max = 0 }, clips = { { id = 9119081659, rms = -37.6, name = "Shop Door Bell Small Ceramic Teapot 1" } } },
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

-- Full by the lap (stands and all), gone well before Raceway.nearest stops answering. (x, z) in
-- the world; the lap is in the raceway's own track space (shared/Raceway, in downtown Velora).
PlaceSounds.RACE_FULL = 110
PlaceSounds.RACE_NONE = 250
function PlaceSounds.raceAt(x: number, z: number): number
	local d = Raceway.nearest(Raceway.toLocal(x, z))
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
-- A farmstead's yard is heard within FARM_FULL of its middle, gone past FARM_NONE.
PlaceSounds.FARM_FULL = 90
PlaceSounds.FARM_NONE = 260
function PlaceSounds.farmAt(d: number): number
	return 1 - math.clamp((d - PlaceSounds.FARM_FULL) / (PlaceSounds.FARM_NONE - PlaceSounds.FARM_FULL), 0, 1)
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
