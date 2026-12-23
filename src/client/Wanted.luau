--!strict
-- Crimes, as the city sees them happen (for client/Police's chases): the modules that act them out
-- report them here and Police listens. No requires, so client/Crashes and client/CityLife can use
-- it without a loop back through Police.
--   "ram"     the player's car rammed a city car hard (client/Crashes)
--   "walker"  the player's car knocked someone over (client/CityLife)

local Wanted = {}

export type Crime = "ram" | "walker"

local listeners: { (kind: Crime, at: Vector3) -> () } = {}

function Wanted.report(kind: Crime, at: Vector3)
	for _, fn in listeners do
		local ok, err = pcall(fn, kind, at)
		if not ok then
			warn(`[Cartopia] wanted: {err}`)
		end
	end
end

function Wanted.listen(fn: (kind: Crime, at: Vector3) -> ())
	table.insert(listeners, fn)
end

return Wanted
