--!strict
-- Crew showdown: two crews who are on the same server race each other at the Cartopia Raceway, live.
-- Places score points (POINTS), each crew counts as many of its best as the smaller side brought, and
-- the higher score wins. server/Showdown runs it, client/Showdown shows it.
-- Never change a prize without asking Kegan.

local Showdown = {}

Showdown.ASK = 25 -- seconds the other crew has to say yes
Showdown.GRID = 35 -- seconds from yes to GO, to get on the grid
Showdown.SIDE = 6 -- the most cars a crew can bring (the grid has twelve places)
Showdown.LATE = 60 -- seconds the rest have to finish after the first car home
Showdown.AGAIN = 90 -- seconds before a crew that said no can be asked again
Showdown.SHOWN = 12 -- seconds the result stays up
Showdown.POINTS = { 10, 8, 6, 5, 4, 3, 2, 1 }
-- Coins for everyone who finished, on the winning side and the other, for their first `daily` a day.
Showdown.PAY = { won = 5000, lost = 1000, daily = 3 }

function Showdown.points(place: number): number
	return Showdown.POINTS[place] or 1
end

-- Both scores: places = each finisher in order, "a" or "b"; sizes = how many cars each side started with.
function Showdown.score(places: { string }, sizes: { a: number, b: number }): { a: number, b: number }
	local most = math.max(1, math.min(sizes.a, sizes.b))
	local out = { a = 0, b = 0 }
	local used = { a = 0, b = 0 }
	for place, side in places do
		if (used :: any)[side] < most then
			(used :: any)[side] += 1;
			(out :: any)[side] += Showdown.points(place)
		end
	end
	return out
end

-- Who won: "a" or "b" (level on points: whoever's car was first home), nil when nobody finished.
function Showdown.winner(places: { string }, sizes: { a: number, b: number }): string?
	if #places == 0 then
		return nil
	end
	local s = Showdown.score(places, sizes)
	return if s.a > s.b then "a" elseif s.b > s.a then "b" else places[1]
end

return Showdown
