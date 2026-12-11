--!strict
-- The Pro Tour's and the weekly event's rivals (ui/Race.tsx tourRival, eventRival), shared by the
-- server's race modes (server/Modes/Tour, Event) and their pages in the race menu, so the rows on
-- the page are the races the server starts. Each rival brings the car nearest its PI and is eased
-- to what the player's race car can beat (Race.tsx fair, fairRace.fairNow).
--
-- `game(name)` gives a converted rules module (Shared.Game), so the tests can run it in plain Luau.

local TourRivals = {}

export type Rival = {
	id: string,
	name: string,
	carName: string,
	model: string,
	color: string,
	pi: number,
	shift: number,
	skill: string?,
	boss: boolean,
	prize: number,
	-- The PI the prize is sized by: the race's own ladder, eased as before, so scaling a rival up
	-- to a lucky car never changes what the race pays.
	payPi: number?,
}

-- Rivals match your car (Kegan's pick, 2026-12-11; Roblox only). A race's PI ladder is the floor;
-- once the race car outclasses it, the rival brings a car a few PI below the race car instead, so
-- a lucky Lucky Roll car doesn't breeze through. The gap is 10 PI on easy ladders (PI 30 and
-- below) closing to 4 PI on the hardest (PI 90 and up). Cars at or under the ladder see no change,
-- and every rival is still eased to what the race car can beat (fairRace.fairNow).
function TourRivals.gap(ladder: number): number
	local t = math.clamp((ladder - 30) / 60, 0, 1)
	return math.floor(10 - 6 * t + 0.5)
end

-- The PI a rival races at before easing: the ladder, or a few PI under the race car if higher.
function TourRivals.scaled(ladder: number, myPi: number?): number
	if not myPi then
		return ladder
	end
	return math.max(ladder, math.floor(myPi - TourRivals.gap(ladder) + 0.5))
end

-- The Pro Tour's race number `race` (the races won so far), over its distance.
function TourRivals.tour(game: (string) -> any, race: number): Rival
	local tour, fairRace, distance = game("tour"), game("fairRace"), game("distance")
	local ladder = tour.tourRivalPi(race)
	local track = distance.DIST[distance.tourDist(race)].m
	local shift = tour.tourShift(race)
	local base = fairRace.carNear(ladder)
	local payPi = fairRace.fairNow(ladder, shift, if tour.tourSkills(race) then base.skill else nil, track)
	local target = TourRivals.scaled(ladder, fairRace.raceCarPi())
	local car = if target > ladder then fairRace.carNear(target) else base
	local skill = if tour.tourSkills(race) then car.skill else nil
	local pi = fairRace.fairNow(target, shift, skill, track)
	return {
		id = `tour-{race}`,
		name = tour.tourRivalName(race),
		carName = car.name,
		model = car.id,
		color = car.colors[race % #car.colors + 1],
		pi = pi,
		shift = shift,
		skill = skill,
		boss = tour.tourIsBoss(race),
		-- What the web's race button shows and tourResult pays (fairRace.tourPayNow).
		prize = tour.tourPrize(race, payPi),
		payPi = payPi,
	}
end

-- This week's event's race `race` (0-4), around `base`: the PI the player entered with.
function TourRivals.event(game: (string) -> any, base: number, race: number, week: string?): Rival
	local events, fairRace = game("events"), game("fairRace")
	local e = events.eventFor(week)
	local target = events.eventRivalPi(base, race)
	local car = fairRace.carNear(target)
	local shift = events.eventShift(race)
	local skill = if race >= 2 then car.skill else nil
	return {
		id = `event-{e.id}-{race}`,
		name = e.rivals[race + 1],
		carName = car.name,
		model = car.id,
		color = car.colors[race % #car.colors + 1],
		pi = fairRace.fairNow(target, shift, skill),
		shift = shift,
		skill = skill,
		boss = events.eventIsBoss(race),
		prize = events.eventPrize(base, race),
	}
end

return TourRivals
