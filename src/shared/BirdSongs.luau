--!strict
-- The town's birds: real field recordings from Roblox's own licensed sound library (Pro Sound
-- Effects, free to use in any experience, played by asset id, so nothing to upload). They replace
-- the web game's synthesised chirps, which tools/audio/debird.py took out of the ambience beds.
--
-- By day a season plays one of its bird beds after another (client/Sounds/Birds cross-fades them),
-- busy in spring, a little calmer in summer, sparse and distant in fall, a few quiet calls in
-- winter. At night an owl hoots now and then. Rain, storms, wind and snow quiet them (the calm
-- share of Ambience's mix), and so does dusk.
--
-- rms is each recording's measured loudness (dBFS); a season's target is how loud its birds sit
-- under the town (the old synthesised chirps were about -28 dBFS against a -24.5 dBFS bed). Kegan
-- (2026-12-14): a little softer, so each season sits 3 dB under where it first was.

local BirdSongs = {}

export type Clip = { id: number, rms: number, name: string }

BirdSongs.DAY = {
	spring = {
		target = -32,
		clips = {
			{ id = 9112742473, rms = -48.2, name = "Asylum Birds 1" },
			{ id = 9116969480, rms = -43.9, name = "Morning Birds 1" },
			{ id = 9112742475, rms = -47.8, name = "Asylum Birds 3" },
		},
	},
	summer = {
		target = -33,
		clips = {
			{ id = 9112742474, rms = -49.2, name = "Asylum Birds 2" },
			{ id = 9116969481, rms = -43.2, name = "Morning Birds 5" },
			{ id = 9119383249, rms = -47.6, name = "Sonoma Birds 1" },
		},
	},
	fall = {
		target = -35,
		clips = {
			{ id = 9112832297, rms = -46.1, name = "Mountain Birds 2" },
			{ id = 9119383484, rms = -51.1, name = "Sonoma Birds 4" },
			{ id = 9112742475, rms = -47.8, name = "Asylum Birds 3" },
		},
	},
	winter = {
		target = -37,
		clips = {
			{ id = 9112832288, rms = -47.3, name = "Mountain Birds 1" },
			{ id = 9119383380, rms = -52.2, name = "Sonoma Birds 3" },
		},
	},
} :: { [string]: { target: number, clips: { Clip } } }

-- Owls by night, every season: one call every MIN..MAX seconds.
BirdSongs.OWLS = {
	target = -41,
	gap = { min = 30, max = 80 },
	clips = {
		{ id = 9117181540, rms = -31.8, name = "Owl Hooting 1" },
		{ id = 9117181886, rms = -36.9, name = "Owl Hooting 2" },
		{ id = 9117181875, rms = -31.6, name = "Owl Hooting 3" },
		{ id = 9117181035, rms = -34.4, name = "Owl Hooting Dry 1" },
	},
} :: { target: number, gap: { min: number, max: number }, clips: { Clip } }

BirdSongs.FADE = 4 -- seconds two day beds overlap when one hands over to the next
BirdSongs.MAX_VOLUME = 10 -- Roblox's limit for Sound.Volume

-- The Sound.Volume that brings a clip to the target loudness (before the town's own level).
function BirdSongs.gain(clip: Clip, target: number): number
	return math.min(BirdSongs.MAX_VOLUME, 10 ^ ((target - clip.rms) / 20))
end

function BirdSongs.day(season: string): { target: number, clips: { Clip } }
	return BirdSongs.DAY[season] or BirdSongs.DAY.spring
end

-- How much of the birds to hear, 0..1: by day, in calm weather. night is clock.nightAmount
-- (0 day, 1 night); calm is the calm bed's share of the weather mix.
function BirdSongs.dayShare(night: number, calm: number): number
	local day = math.clamp(1 - night, 0, 1)
	return day * day * math.clamp(calm, 0, 1)
end

-- Owls only once it's properly dark, and not in the rain.
function BirdSongs.owlShare(night: number, calm: number): number
	return math.clamp((night - 0.6) / 0.3, 0, 1) * math.clamp(calm, 0, 1)
end

-- The next clip to play: any but the one just played (rand: 0 <= r < 1).
function BirdSongs.pick(count: number, last: number?, r: number): number
	if count <= 1 then
		return 1
	end
	local i = 1 + math.floor(r * (count - 1))
	if last and i >= last then
		i += 1
	end
	return i
end

return BirdSongs
