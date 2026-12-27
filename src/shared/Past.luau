--!strict
-- Velora, 1955 (the time-travel secret): where the old town stands, when its evening is, and what
-- of it is open. shared/Route55 is the way in, shared/PastTown the town itself, shared/PastKit what
-- it's built from; client/Past and server/Past run the trip.
--
-- The town is far off from everything else in the world and its pieces are listed for
-- client/Farmland and client/Interiors like any other place's, so only a traveller standing in it
-- ever has any of it built.

local Past = {}

-- Shut until the whole mystery can be played through: until then nothing of it shows in today's
-- Velora, and nobody can get in.
Past.OPEN = false

-- The town's frame: a = +x (east), b = +z (south), y = 0 the road's top, from here.
Past.X, Past.Y, Past.Z = 30000, 20, 30000
Past.WALK = 0.7 -- the sidewalks' top over the road
-- As far as anyone can go (an unseen wall stands along it), and how far its ground reaches.
Past.WEST, Past.EAST, Past.NORTH, Past.SOUTH = -760, 760, -640, 470

function Past.toWorld(a: number, b: number): (number, number)
	return Past.X + a, Past.Z + b
end

function Past.toTown(x: number, z: number): (number, number)
	return x - Past.X, z - Past.Z
end

-- Whether (x, z) is in the old town, or within `out` studs of it.
function Past.near(x: number, z: number, out: number?): boolean
	local a, b = Past.toTown(x, z)
	local o = out or 0
	return a > Past.WEST - o and a < Past.EAST + o and b > Past.NORTH - o and b < Past.SOUTH + o
end

-- The evening: seven o'clock to midnight, over and over, a loop every LOOP seconds of the server's
-- clock, so everyone in the town is in the same evening.
Past.LOOP = 600
Past.FROM, Past.TO = 19, 24
Past.YEAR = 1955

-- How far through the evening it is (0 to 1) at server time t.
function Past.through(t: number): number
	return (t % Past.LOOP) / Past.LOOP
end

-- The hour it is in the town then (19 to 24).
function Past.hour(t: number): number
	return Past.FROM + (Past.TO - Past.FROM) * Past.through(t)
end

-- "7:05 PM"
function Past.clock(t: number): string
	local h = Past.hour(t)
	local m = math.floor(h * 60 + 1e-6)
	local hh = math.floor(m / 60)
	return string.format("%d:%02d PM", if hh > 12 then hh - 12 else hh, m % 60)
end

-- The town clock's phase (game/clock's: 0 = noon, 0.5 = midnight) to draw the sky at: a long summer
-- sunset for the first couple of hours, then the stars, deep night as the Motor Show starts.
function Past.phase(t: number): number
	return 0.232 + 0.268 * Past.through(t) ^ 1.3
end

return Past
