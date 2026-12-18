--!strict
-- How loud the nightclub's track plays where you are (client/Sounds/Club), Kegan's rule
-- (2026-12-18): at night, the night's club song plays whenever you're over a town that has a club
-- in the town view, or on foot or driving inside the limits of any town (yours or someone else's)
-- that has one. Soft, in the background (it takes the town music's place), a little louder right
-- by the club's door, fading out over EDGE studs as you leave the town.
-- String requires, so tests can run it with plain Luau.

local ClubHear = {}

-- A town with a club: its middle, half its width (studs), a tile (studs), its clubs' middles.
export type Town = { x: number, z: number, half: number, tile: number, clubs: { { x: number, z: number } } }

ClubHear.INSIDE = 0.75 -- anywhere in the town (about the town music's loudness, a touch under)
ClubHear.DOOR = 1 -- right by the club
ClubHear.NEAR_TILES = 6 -- full DOOR loudness within this many tiles of the club...
ClubHear.FAR_TILES = 18 -- ...easing back to INSIDE by this many
ClubHear.EDGE = 80 -- studs past a town's edge over which it fades away
-- The club recordings play much quieter than the town's songs (Studio, 2026-12-18: PlaybackLoudness
-- ~43 at Volume 1 in the Town group vs ~167 for a town song at its Volume 0.38 in the Music group,
-- about 9 dB under). The Sound's Volume is the level above times GAIN: about 3 dB under the town
-- music anywhere in town, level with it by the door. Still soft, still the background.
ClubHear.GAIN = 2.6

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- How much of `town` you're in at (x, z): 1 inside its limits, easing to 0 EDGE studs out.
function ClubHear.inside(town: Town, x: number, z: number): number
	local out = math.max(math.abs(x - town.x), math.abs(z - town.z)) - town.half
	if out <= 0 then
		return 1
	end
	return 1 - smooth(out / ClubHear.EDGE)
end

-- The club's loudness for a listener at (x, z) in `town` (0..1, before fading by `inside`).
function ClubHear.near(town: Town, x: number, z: number): number
	local best = math.huge
	for _, c in town.clubs do
		best = math.min(best, math.sqrt((x - c.x) ^ 2 + (z - c.z) ^ 2) / town.tile)
	end
	local k = 1 - smooth((best - ClubHear.NEAR_TILES) / (ClubHear.FAR_TILES - ClubHear.NEAR_TILES))
	return ClubHear.INSIDE + (ClubHear.DOOR - ClubHear.INSIDE) * k
end

-- The club track's volume (0..1) and how much it takes the town music's place (0..1) for a
-- listener at (x, z). `view`: the town under the bird's-eye town view (nil on foot or driving):
-- over it, the club plays wherever the view is panned.
function ClubHear.level(towns: { Town }, x: number, z: number, view: Town?): (number, number)
	local volume, presence = 0, 0
	if view and #view.clubs > 0 then
		volume, presence = ClubHear.near(view, x, z), 1
	end
	for _, t in towns do
		if #t.clubs == 0 then
			continue
		end
		local inside = ClubHear.inside(t, x, z)
		if inside > 0 then
			volume = math.max(volume, ClubHear.near(t, x, z) * inside)
			presence = math.max(presence, inside)
		end
	end
	return volume, presence
end

-- Whether a playing club Sound needs moving back onto the town clock: only when it's well out
-- (a load or a real hitch) and never twice in a row (Setting TimePosition makes a gap, and for a
-- moment after it TimePosition still reads the old place: the 0.25 s leash checked every frame
-- kept re-seeking and the music cut in and out or never got going). Same rule as Rave's.
ClubHear.SEEK_OFF = 0.5
ClubHear.SEEK_REST = 3
function ClubHear.needsSeek(off: number, sinceSeek: number): boolean
	return math.abs(off) > ClubHear.SEEK_OFF and sinceSeek >= ClubHear.SEEK_REST
end

return ClubHear
