--!strict
-- Crew colours on a car: its crew's colour all over and the crew's emblem on both front doors
-- (shared/Models/Trim draws the badge). Free, on any car, for as long as its owner's in the crew.
--
-- It's kept in the car's trim, which already goes wherever the car is drawn:
--   trim.crew = { id, e, c, was }: the crew, its emblem and colour, and what the car wore before
--   ({ color, skin, panels }), which comes back when the crew colours come off.

local CrewPaint = {}

type Car = { [string]: any }
type Crew = { id: string, emblem: string, color: string }

local WORN = { "skin", "panels" }

local function withCrew(car: Car, crew: any?): Car
	local out = table.clone(car)
	local trim = if type(car.trim) == "table" then table.clone(car.trim) else {}
	trim.crew = crew
	out.trim = if next(trim) ~= nil then trim else nil
	return out
end

-- What a car wears of its crew's, or nil.
function CrewPaint.of(car: any): any?
	local t = car and car.trim
	local c = type(t) == "table" and t.crew
	return if type(c) == "table" and type(c.e) == "string" and type(c.c) == "string" then c else nil
end

-- The car in its crew's colours.
function CrewPaint.put(car: Car, crew: Crew): Car
	local had = CrewPaint.of(car)
	local was = had and had.was
	if not was then
		was = { color = car.color }
		for _, k in WORN do
			was[k] = car[k]
		end
	end
	local out = withCrew(car, { id = crew.id, e = crew.emblem, c = crew.color, was = was })
	out.color = crew.color
	for _, k in WORN do
		out[k] = nil
	end
	return out
end

-- The car as it was before. (Whatever's been put on since stays: a new colour, a skin.)
function CrewPaint.off(car: Car): Car
	local c = CrewPaint.of(car)
	if not c then
		return car
	end
	local was = if type(c.was) == "table" then c.was else {}
	local out = withCrew(car, nil)
	if out.color == c.c and type(was.color) == "string" then
		out.color = was.color
	end
	for _, k in WORN do
		if out[k] == nil then
			out[k] = was[k]
		end
	end
	return out
end

-- Every car of a player's, brought up to date with their crew (nil: they're in none): off once they
-- leave, and repainted when the crew changes its colour or emblem. Nil when nothing changes.
function CrewPaint.sync(cars: { Car }, crew: Crew?): { Car }?
	local out: { Car }? = nil
	for i, car in cars do
		local c = CrewPaint.of(car)
		if c and not (crew and c.id == crew.id and c.e == crew.emblem and c.c == crew.color) then
			out = out or table.clone(cars)
			;(out :: { Car })[i] = if crew and c.id == crew.id then CrewPaint.put(car, crew) else CrewPaint.off(car)
		end
	end
	return out
end

-- After a garage job: new trim (the store writes the trim afresh) leaves the crew colours on, and a
-- new colour, skin or custom paint takes them off. Nil when nothing changes.
function CrewPaint.after(before: { Car }, after: { Car }): { Car }?
	if before == after then
		return nil
	end
	local worn: { [string]: any } = {}
	for _, car in before do
		local c = CrewPaint.of(car)
		if c then
			worn[car.uid] = c
		end
	end
	if next(worn) == nil then
		return nil
	end
	local out: { Car }? = nil
	for i, car in after do
		local c = worn[car.uid]
		if c then
			local own = car.color ~= c.c
			for _, k in WORN do
				own = own or car[k] ~= nil
			end
			local now = if CrewPaint.of(car) then car else withCrew(car, c)
			if own then
				now = CrewPaint.off(now)
			end
			if now ~= car then
				out = out or table.clone(after)
				;(out :: { Car })[i] = now
			end
		end
	end
	return out
end

return CrewPaint
