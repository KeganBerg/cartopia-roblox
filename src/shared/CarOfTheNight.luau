--!strict
-- Car of the Night (Kegan's approved plan and prizes, 2026-12-25: "Build it as shown"): at every
-- After Dark meet (shared/AfterDark) a neon turntable stands under two spotlights with a CAR OF THE
-- NIGHT sign (AfterDark.layout(spot).stand). Drive onto it and put your car on show: it turns there
-- for SPIN seconds while the crowd cheers and cameras flash. Anyone at the meet can give one 🔥 a
-- night to a car that's been on show tonight (not their own). At dawn the car with the most 🔥
-- (at least one from a real player) is the Car of the Night: its owner wins WIN and the CAR OF THE
-- NIGHT title over their car until the next dawn; their SHOWSTOPPER_AT'th win also gives them the
-- SHOWSTOPPER title for good. The first show each night pays SHOW.
--
-- Plain arithmetic: the server (server/CarOfTheNight), the client (client/CarOfTheNight), the
-- cards (client/Popups/CarOfTheNight) and the tests share it.

local env = (getfenv(1) :: any)
local AfterDark = (if env.game
	then require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("AfterDark"))
	else (require :: any)("./AfterDark")) :: any

local CarOfTheNight = {}

CarOfTheNight.NAME = "Car of the Night"
CarOfTheNight.TITLE = "CAR OF THE NIGHT" -- over the winner's car till the next dawn
CarOfTheNight.SHOWSTOPPER = "Showstopper" -- the events' title, kept for good
CarOfTheNight.SHOWSTOPPER_AT = 5 -- wins
CarOfTheNight.SHOW = { coins = 300, xp = 25 } -- the first show each night
CarOfTheNight.WIN = { coins = 1500, xp = 100, gems = 50 }
CarOfTheNight.SPIN = 20 -- seconds on show
CarOfTheNight.TURN = 1 -- turns of the turntable in a show
CarOfTheNight.AGAIN = 45 -- seconds before the same player can show again
CarOfTheNight.ON = 3 -- studs: how far in from the turntable's rim the car's middle must be
CarOfTheNight.STOPPED = 4 -- studs a second: slow enough to put on show

-- A player's record (the "CarOfNight_v1" DataStore), made safe.
--   wins: Car of the Night wins; shown: the last night they were paid for a show;
--   won: the last night they won (their title shows from that dawn till the next).
function CarOfTheNight.clean(raw: any): { wins: number, shown: number, won: number }
	local r = if type(raw) == "table" then raw else {}
	local function n(v: any): number
		return if type(v) == "number" and v == v and v >= 0 then math.floor(v) else 0
	end
	return { wins = n(r.wins), shown = n(r.shown), won = n(r.won) }
end

-- Tonight's show list and 🔥: shows[uid] = { name, model, color, at (when first shown) },
-- votes[voter] = uid voted for.
export type Night = { night: number, shows: { [number]: any }, votes: { [number]: number } }

function CarOfTheNight.night(n: number): Night
	return { night = n, shows = {}, votes = {} }
end

-- Whether voter can give target a 🔥 tonight: target's been on show, it's not their own car, and
-- they haven't voted yet. Returns ok, why ("own", "voted", "shown").
function CarOfTheNight.canVote(t: Night, voter: number, target: number): (boolean, string?)
	if voter == target then
		return false, "own"
	end
	if t.votes[voter] ~= nil then
		return false, "voted"
	end
	if not t.shows[target] then
		return false, "shown"
	end
	return true, nil
end

-- 🔥 for each car on show tonight: { [uid] = count }.
function CarOfTheNight.tally(t: Night): { [number]: number }
	local c: { [number]: number } = {}
	for uid in t.shows do
		c[uid] = 0
	end
	for _, target in t.votes do
		if c[target] then
			c[target] += 1
		end
	end
	return c
end

-- The night's winner: the most 🔥 (at least one); a tie goes to the car shown first. nil: none.
function CarOfTheNight.winner(t: Night): number?
	local c = CarOfTheNight.tally(t)
	local best, bestN, bestAt = nil, 0, math.huge
	for uid, n in c do
		local at = t.shows[uid].at or 0
		if n > bestN or (n == bestN and n > 0 and at < bestAt) then
			best, bestN, bestAt = uid, n, at
		end
	end
	return best
end

-- Tonight's cars on show for the clients (best first): { { uid, name, model, color, fire } }.
function CarOfTheNight.rows(t: Night): { { any } }
	local c = CarOfTheNight.tally(t)
	local rows = {}
	for uid, s in t.shows do
		table.insert(rows, { uid, s.name, s.model, s.color, c[uid] or 0, s.at or 0 })
	end
	table.sort(rows, function(a, b)
		if a[5] ~= b[5] then
			return a[5] > b[5]
		end
		return a[6] < b[6]
	end)
	for _, r in rows do
		table.remove(r, 6)
	end
	return rows
end

-- The turntable at a spot in the world: x, z (its middle), the y of its top and its radius.
-- layout: AfterDark.layout(spot).
function CarOfTheNight.standAt(spot: any, layout: any): (number, number, number, number)
	local st = layout.stand
	local x, z = AfterDark.toWorld(spot, st.u, st.v)
	return x, z, spot.y + (st.lift or 0) + 0.3, st.r or 9
end

-- Whether a car at (x, z) is on the turntable (its middle well in from the rim).
function CarOfTheNight.onStand(spot: any, layout: any, x: number, z: number): boolean
	local sx, sz, _, r = CarOfTheNight.standAt(spot, layout)
	return (x - sx) ^ 2 + (z - sz) ^ 2 <= (r - CarOfTheNight.ON) ^ 2
end

return CarOfTheNight
