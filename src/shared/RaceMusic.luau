--!strict
-- The racing soundtrack's rules (Kegan, 2026-12-28: "Racing should have its own sound track instead
-- of the normal sound track"): what counts as a race, and which song plays next. The songs are
-- tools/audio/racemusic.py's (Shared.AudioAssets.race); client/Sounds/Race plays them.
-- No requires, so tests can run it.

local RaceMusic = {}

-- What counts as a race, by the name it goes by: client/RaceLock's key for one out in the world,
-- the screen's own for the drag strip and the karts. RaceLock also holds quest drives (the serpent's
-- escape, the prison's dark drive, the fire engine chase...): those keep their own places' sounds.
RaceMusic.RACES = {
	trial = "Races through rings: street races, time trials, the Grands Prix, the rally, ice and ski runs, story and After Dark rivals, the Phantom",
	lap = "Lap races against five drivers on the Hub Circuit and the Raceway",
	laps = "Free laps against the clock",
	licence = "Racing licence tests",
	derby = "The demolition derby",
	tracktest = "A drive on a track you built",
	drag = "Drag races, live ones too",
	coast = "Coast to Coast, the long race across the map",
	kart = "Kart races and parties",
	lavarun = "The Lava Run down Mount Ember, ahead of the eruption",
} :: { [string]: string }

function RaceMusic.isRace(key: string): boolean
	return RaceMusic.RACES[key] ~= nil
end

-- How loud the songs run at full music slider: a little under the town's (Music.luau), so the
-- engine and the tyres sit on top.
RaceMusic.TRIM = 0.3
-- Seconds the music carries on after the finish (the confetti, the result), before it fades.
RaceMusic.LINGER = 3
-- Seconds a song waits, paused, for the next race to pick it up where it left off (so short drag
-- races don't hear one song's opening over and over); after that the next race gets a fresh one.
RaceMusic.WAIT = 120

-- Seconds a song may take to load before it's given up on (Roblox can hold one back).
RaceMusic.LOAD = 12

export type Song = { key: string, id: number }

-- The songs to pick from next: the uploaded ones, never one of the last few played if there are
-- others (recent: oldest first).
function RaceMusic.choices(songs: { Song }, recent: { string }): { Song }
	local up = {}
	for _, s in songs do
		if s.id ~= 0 then
			table.insert(up, s)
		end
	end
	for k = 1, #recent do
		local fresh = {}
		for _, s in up do
			if not table.find(recent, s.key, k) then
				table.insert(fresh, s)
			end
		end
		if #fresh > 0 then
			return fresh
		end
	end
	return up
end

return RaceMusic
