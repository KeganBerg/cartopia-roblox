--!strict
-- Crimes, as the city sees them happen (for client/Police's chases): the modules that act them out
-- report them here and Police listens. No requires, so client/Crashes and client/CityLife can use
-- it without a loop back through Police.
--   "ram"     the player's car hit a city car (client/Crashes)
--   "cop"     ...and that was a police car in the traffic
--   "walker"  the player's car knocked someone over (client/CityLife)
-- Each with how fast it hit them (studs a second): shared/Chase.crime says which ones count.

local Wanted = {}

export type Crime = "ram" | "cop" | "walker"

local listeners: { (kind: Crime, at: Vector3, speed: number) -> () } = {}

function Wanted.report(kind: Crime, at: Vector3, speed: number)
	for _, fn in listeners do
		local ok, err = pcall(fn, kind, at, speed)
		if not ok then
			warn(`[Cartopia] wanted: {err}`)
		end
	end
end

function Wanted.listen(fn: (kind: Crime, at: Vector3, speed: number) -> ())
	table.insert(listeners, fn)
end

return Wanted
