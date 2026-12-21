--!strict
-- Race licences (Roblox only; Kegan's pick, 2026-12-15). Lucky Roll, trades and crate pieces can
-- hand a new player a car far above their level, so a car races only from the level it unlocks at
-- in the Showroom (its unlockLevel). Free driving, showing off and calling a car are never
-- locked: you can roll a Mythic at level 3 and cruise in it, and race it at level 30.
--
-- Cars bought with Robux (car packs) or gems race at any level: they were paid for. The Lucky
-- Roll's own cars are packs too in the data (pack + roll), but they're rolled, so they're licensed.
--
-- Shared: the server picks the race car with it, the garage and Race menu show the padlock.

local Licence = {}

-- The level a car races from, or nil when it races at any level.
function Licence.need(data: any, model: string?): number?
	if type(model) ~= "string" then
		return nil
	end
	local d = data.carDef(model)
	if not d then
		return nil
	end
	if (tonumber(d.bucks) or 0) > 0 then
		return nil
	end
	if d.pack and not d.roll then
		return nil
	end
	-- data.carLevel: a rescue-only car's level is the first Rusty spot that holds it (its
	-- unlockLevel is 1 in the data), else a hard-to-find Lucky Roll Epic like the Silver Wing
	-- (PI 74) raced from level 1.
	local lv = math.floor(tonumber(if data.carLevel then data.carLevel(d) else d.unlockLevel) or 1)
	if lv <= 1 then
		return nil
	end
	return lv
end

-- May a player at `level` race this car?
function Licence.ok(data: any, model: string?, level: number?): boolean
	local need = Licence.need(data, model)
	return need == nil or (tonumber(level) or 1) >= need
end

-- The highest-PI car the player may race (raceCar.bestCar, licensed cars only).
function Licence.bestCar(data: any, raceCar: any, cars: { any }?, level: number?): any?
	local best, bestPi = nil, -math.huge
	for _, c in (cars or {}) :: { any } do
		if Licence.ok(data, c.model, level) then
			local pi = raceCar.carPi(c)
			if pi > bestPi then
				best, bestPi = c, pi
			end
		end
	end
	return best
end

-- The car the player races (raceCar.raceCarOf): the picked one if it's licensed, else the best
-- licensed one. nil: no car they may race.
function Licence.raceCarOf(data: any, raceCar: any, cars: { any }?, uid: string?, level: number?): any?
	if type(uid) == "string" then
		for _, c in (cars or {}) :: { any } do
			if c.uid == uid and Licence.ok(data, c.model, level) then
				return c
			end
		end
	end
	return Licence.bestCar(data, raceCar, cars, level)
end

-- Inside a town turn (server): the licensed race car, and the save's raceCar pointed at it when
-- it named (or fell back to) a locked car, so everything the web store does after the race
-- (hat quests, mastery, win counts) credits the car that really raced.
function Licence.pin(data: any, raceCar: any, store: any, s: any): any?
	local car = Licence.raceCarOf(data, raceCar, s.cars, s.raceCar, s.level)
	local plain = raceCar.raceCarOf(s.cars, s.raceCar)
	if car and plain ~= car then
		store.useGame.setState({ raceCar = car.uid })
	end
	return car
end

-- The garage's and Race menu's words for a locked car (nil when it may race).
function Licence.label(data: any, model: string?, level: number?): string?
	if Licence.ok(data, model, level) then
		return nil
	end
	return `RACE AT LV {Licence.need(data, model)}`
end

return Licence
