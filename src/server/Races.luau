--!strict
-- Drag races, run by the server so nobody can pay themselves a win.
--
-- The client asks to start a race (Quick Race against one of three rivals, a campaign race, a
-- paint rival, the rival in town, or a double-or-nothing rematch against them). A Quick Race won
-- brings a faster challenger straight away (game/challenger.ts), and a loss offers the rematch:
-- either is mode "next".
-- The server checks the race is open, spends the fuel, picks the rival exactly as the web game's
-- race screen does (ui/Race.tsx: makeRivals, campaignRival, eased by fairRace.fairNow so the race
-- car can always win), and hands back the race: both cars and a seed for the rival's driving.
-- The client drives it live (Shared.DragRace) and sends back its presses. The server races the
-- same race again from them and pays what that run earned, through the web store's own actions
-- (finishRace, campaignResult, masteryRace).

local Races = {}
Races.__index = Races
local Licence = (if (getfenv(1) :: any).game
	then require((game :: any):GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Licence"))
	else (require :: any)("../shared/Licence")) :: any
local Licences = (if (getfenv(1) :: any).game
	then require((game :: any):GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Licences"))
	else (require :: any)("../shared/Licences")) :: any
local LapRace = (if (getfenv(1) :: any).game
	then require((game :: any):GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("LapRace"))
	else (require :: any)("../shared/LapRace")) :: any

-- Races run as lap races on the real tracks against AI drivers (shared/LapRace, server/LapRaces;
-- Kegan's pick, 2026-12-22) when mods.lap is on: the rest stay drag races.
local LAP_MODES = { campaign = true, quick = true, next = true, rival = true, track = true }

-- Quick Race rival towns (Race.tsx TOWNS).
local TOWNS = { "Transamsylvania", "Gearville", "Piston Peak", "Nitro Bay", "Chrome City", "Rustbelt Row", "Turbo Falls", "Muffler Hills" }
local STOCK = { engine = 0, turbo = 0, tires = 0, weight = 0 }

-- What the client shows for a rival.
export type RivalCard = {
	id: string,
	name: string,
	carName: string,
	model: string,
	color: string,
	pi: number,
	shift: number,
	skill: string?,
	boss: boolean?,
	prize: number,
	-- The PI the race pays by when the rival was scaled up to the race car (TourRivals.scaled).
	payPi: number?,
	-- Paint rivals (game/paintRivals.ts): their colour (also `color`), tier, venue and distance.
	icon: string?,
	tier: number?,
	wins: number?,
	venue: string?,
	dist: string?,
	night: boolean?,
	line: string?,
	-- The rival in town (game/rivals.ts): who, and which visit.
	visit: number?,
}

type Pending = {
	mode: string,
	spec: any,
	rival: RivalCard,
	chapter: string?,
	race: number?,
	model: string,
	startedAt: number,
	-- The paint rival or town rival raced.
	who: string?,
	-- What a mode from server/Modes kept for its finish.
	extra: any,
	userId: number,
	-- A lap race (shared/LapRace): the AI drivers' finishing times, by slot.
	lap: { [number]: number }?,
}

export type Mods = {
	store: any,
	data: any,
	raceCar: any,
	fairRace: any,
	fairPi: any,
	grip: any,
	weather: any,
	venues: any,
	paintRivals: any,
	rivals: any,
	distance: any,
	-- shared/TourRivals: the Pro Tour's rivals and the rivals-match-your-car rule.
	tourRivals: any,
	DragRace: any,
	random: Random,
	clock: () -> number, -- seconds, for how long a race took
	-- The other race modes (server/Modes): each by its mode name.
	modes: { [string]: Mode }?,
	-- A converted game module by name (Shared.Game.<name>), for the modes.
	game: ((string) -> any)?,
	-- Weekly time boards by name (server/Boards), for the modes.
	boards: { [string]: any }?,
	-- Everyone's ghosts and taunts (server/Ghosts), and whose ghosts a player can race:
	-- { userId, name, here? } for everyone else in the server and their friends.
	ghosts: any?,
	people: ((userId: number) -> { any })?,
	-- The town visitors (server/Visitors), for street races against a visiting racer.
	visitors: any?,
	-- The crew war (server/CrewBattles), for war races (Modes/War): { battles, crewOf, nameOf }.
	crewWar: any?,
	-- The weekly boss (shared/Bosses) and who has beaten it (server/BossClaims), for Modes/Boss.
	bosses: any?,
	bossClaims: any?,
	-- Lap races on the real tracks for the LAP_MODES (server/LapRaces runs them).
	lap: boolean?,
}

-- A race mode beyond the ones built in here (server/Modes/*.luau). Each is a table of functions
-- given the Races object and the town's state (run inside towns:_with, so the web store's
-- actions are live):
--   list(self, s, arg, userId): what the race menu's page for the mode shows, or nil
--   act(self, s, arg, userId): something done outside a race (claim a prize), or nil and why
--   start(self, s, arg, car, myPi, userId): the race to run, or nil and why. Returns a table with
--     rival (a RivalCard), and optionally venue (id), dist, night, weatherSeed, sky, ghost (a
--     solo run against a ghost finishing in that many seconds), car (a loaner { model, color,
--     upgrades } raced instead of the player's car), fuel (false: free) and extra (anything the
--     client needs back, kept on the pending race too)
--   finish(self, s, p, won, myTime, theirTime, result): pays the race through the web store and
--     adds to `result` what the result card shows. Mastery counts the race by its rival's id, as
--     the web game does (mastery.ts masteryMode).
export type Mode = {
	id: string,
	list: ((self: any, s: any, arg: any, userId: number) -> any)?,
	act: ((self: any, s: any, arg: any, userId: number) -> (any?, string?))?,
	start: (self: any, s: any, arg: any, car: any, myPi: number, userId: number) -> (any?, string?),
	finish: (self: any, s: any, p: any, won: boolean, myTime: number, theirTime: number, result: any) -> (),
}

export type Races = typeof(setmetatable(
	{} :: {
		towns: any,
		mods: Mods,
		quick: { [number]: { pi: number, list: { RivalCard } } },
		pending: { [number]: Pending },
		-- After a Quick Race (or a challenger): the next challenger after a win, the rematch after a loss.
		nextUp: { [number]: RivalCard },
	},
	Races
))

-- What the modes (server/Modes) use that waits on DataStores or Roblox's web calls: boards, ghosts,
-- boss claims and the people list. Modes run inside the player's town turn (towns:_with), which
-- must never yield, so each call on these runs through towns:outside.
local WAITS = { "boards", "ghosts", "bossClaims", "people" }

local function outside(towns: any, v: any): any
	if type(v) == "function" then
		return function(...)
			return towns:outside(v, ...)
		end
	end
	if type(v) ~= "table" then
		return v
	end
	local proxy = {}
	return setmetatable(proxy, {
		__index = function(_, k)
			local f = v[k]
			if type(f) == "table" and getmetatable(f) ~= nil then
				-- A board in mods.boards.
				local inner = outside(towns, f)
				rawset(proxy, k, inner)
				return inner
			end
			if type(f) ~= "function" then
				return f
			end
			local wrapped = function(first, ...)
				-- Method calls (board:submit(...)) get the real object as self.
				if first == proxy then
					return towns:outside(f, v, ...)
				end
				return towns:outside(f, first, ...)
			end
			rawset(proxy, k, wrapped)
			return wrapped
		end,
	})
end

function Races.new(towns: any, mods: Mods): Races
	if type(towns) == "table" and towns.outside then
		local m = table.clone(mods :: any)
		for _, k in WAITS do
			if m[k] ~= nil then
				m[k] = outside(towns, m[k])
			end
		end
		mods = m
	end
	return setmetatable({ towns = towns, mods = mods, quick = {}, pending = {}, nextUp = {} }, Races)
end

local function round(x: number): number
	return math.floor(x + 0.5)
end

-- The player's race car (the one picked, else the best) and its PI, from the town's state. Only
-- a car their level may race (shared/Licence); the save's pick is pointed at it.
function Races._car(self: Races, s: any): (any, number)
	local car = Licence.pin(self.mods.data, self.mods.raceCar, self.mods.store, s)
	if not car then
		return nil, 0
	end
	return car, self.mods.raceCar.carPi(car)
end

-- Quick Race: three rivals at 0.8, 0.95 and 1.1 of the race car's PI (Race.tsx makeRivals),
-- each eased to what the car can beat. They stay the same until one is raced.
function Races.quickRivals(self: Races, userId: number): { RivalCard }
	local data, fairRace, rng = self.mods.data, self.mods.fairRace, self.mods.random
	-- From the town's best car they may race, as Race.tsx makeRivals(bestCar(cars)).
	local myPi = self.towns:_with(userId, function(s: any)
		local best = Licence.bestCar(self.mods.data, self.mods.raceCar, s.cars, s.level)
		return if best then self.mods.raceCar.carPi(best) else 10
	end)
	-- The same rivals until one is raced, or the race car changes.
	local known = self.quick[userId]
	if known and known.pi == myPi then
		return known.list
	end
	local list: { RivalCard } = {}
	self.towns:_with(userId, function(s: any)
		local towns = table.clone(TOWNS)
		for i = #towns, 2, -1 do
			local j = rng:NextInteger(1, i)
			towns[i], towns[j] = towns[j], towns[i]
		end
		for i, f in { 0.8, 0.95, 1.1 } do
			local target = math.max(10, round(myPi * f + (rng:NextNumber() * 6 - 3)))
			local best, bestGap = nil, math.huge
			for _, c in data.CARS do
				local gap = math.abs(data.performance(c, STOCK) - target)
				if gap < bestGap then
					best, bestGap = c, gap
				end
			end
			local car = best :: any
			local pi = fairRace.fairNow(target, 1, car.skill)
			list[i] = {
				id = `ai-{i - 1}`,
				name = towns[i],
				carName = car.name,
				model = car.id,
				color = car.colors[rng:NextInteger(1, #car.colors)],
				pi = pi,
				shift = 1,
				skill = car.skill,
				prize = round(150 + pi * 6),
			}
		end
	end)
	self.quick[userId] = { pi = myPi, list = list }
	return list
end

-- What a Quick Race rival or challenger pays (Race.tsx reward): challengers half as much again.
function Races._quickPrize(self: Races, id: string, pi: number): number
	local bonus = if id:sub(1, 5) == "chal-" then (self.mods.game :: any)("challenger").CHALLENGER_BONUS else 1
	return round((150 + pi * 6) * bonus)
end

-- The challenger after beating `beaten` (Race.tsx: makeChallenger(n, race.pi, car.model, pi(car))).
-- The card shows their own PI, as the web's does; the race eases it like every rival's.
function Races._challenger(self: Races, beaten: RivalCard, model: string, myPi: number): RivalCard
	local n = if beaten.id:sub(1, 5) == "chal-" then (tonumber(beaten.id:sub(6)) or 0) + 1 else 0
	local rng = self.mods.random
	local c = (self.mods.game :: any)("challenger").makeChallenger(n, beaten.pi, model, myPi, function()
		return rng:NextNumber()
	end)
	return {
		id = c.id,
		name = c.town,
		carName = c.carName,
		model = c.model,
		color = c.color,
		pi = c.pi,
		shift = 1,
		skill = c.skill,
		prize = self:_quickPrize(c.id, c.pi),
	}
end

-- A campaign race's rival (Race.tsx campaignRival), eased to the race car, and its prize.
function Races._campaignRival(self: Races, s: any, ci: number, i: number): RivalCard
	local data, fairRace = self.mods.data, self.mods.fairRace
	local ch = data.CAMPAIGN[ci + 1]
	local target = data.campaignRivalPi(ch, i)
	local car: any = nil
	if ch.cars and ch.cars[i + 1] then
		for _, c in data.CARS do
			if c.id == ch.cars[i + 1] then
				car = c
			end
		end
	end
	car = car or fairRace.carNear(target)
	local shift = if data.rookieRace(ci, i, s.racesWon) then data.ROOKIE_SHIFT else data.campaignShift(ci, i)
	local skills = data.campaignRivalSkills(ci, i)
	-- What the race pays by: the chapter's own rival, eased as always.
	local payPi = fairRace.fairNow(target, shift, if skills then car.skill else nil)
	-- Rivals match your car: past the chapter's ladder they bring a car near the raised PI.
	local _, myPi = self:_car(s)
	local scaled = if self.mods.tourRivals then self.mods.tourRivals.scaled(target, if myPi > 0 then myPi else nil) else target
	if scaled > target then
		car = fairRace.carNear(scaled)
	end
	local skill = if skills then car.skill else nil
	local pi = fairRace.fairNow(scaled, shift, skill)
	local first = (s.campaign[data.campaignRaceId(ch, i)] or 0) == 0
	return {
		id = `camp-{ch.id}-{i}`,
		name = ch.rivals[i + 1],
		carName = car.name,
		model = car.id,
		color = car.colors[(ci + i) % #car.colors + 1],
		pi = pi,
		shift = shift,
		skill = skill,
		boss = i == data.CAMPAIGN_RACES - 1,
		prize = data.campaignReward(ch, i, first, payPi),
		payPi = payPi,
	}
end

-- The racing licence a chapter needs (shared/Licences), for the Race menu's licence card. nil:
-- the first chapter, which needs none.
local function licenceCard(s: any, data: any, ci: number): any?
	local lic, n = Licences.forChapter(ci)
	if not lic then
		return nil
	end
	return {
		n = n,
		id = lic.id,
		name = lic.name,
		short = lic.short,
		color = lic.color,
		what = lic.what,
		steps = lic.steps,
		has = Licences.has(s, data, n),
		canTake = Licences.canTake(s, data, n),
		before = if n > 1 then Licences.LIST[n - 1].name else nil,
	}
end

-- Every campaign chapter for the race menu: open or not, its races' stars, rivals and prizes.
function Races.campaign(self: Races, userId: number): { any }
	local data, store = self.mods.data, self.mods.store
	local out = {}
	self.towns:_with(userId, function(s: any)
		local level = store.gateLevel(s)
		for ci, ch in data.CAMPAIGN do
			local races = {}
			for i = 0, data.CAMPAIGN_RACES - 1 do
				local stars = s.campaign[data.campaignRaceId(ch, i)] or 0
				local before = if i == 0 then 1 else s.campaign[data.campaignRaceId(ch, i - 1)] or 0
				races[i + 1] = { stars = stars, open = before > 0, rival = self:_campaignRival(s, ci - 1, i) }
			end
			out[ci] = {
				id = ch.id,
				name = ch.name,
				blurb = ch.blurb,
				venue = ch.venue,
				open = data.campaignOpen(s.campaign, ci - 1, level) and (level == math.huge or Licences.chapterOk(s, data, ci - 1)),
				-- The stars and the boss before it are done (the licence may still be missing).
				starsOpen = data.campaignOpen(s.campaign, ci - 1, level),
				licence = licenceCard(s, data, ci - 1),
				starsNeed = data.campaignStarsNeed(ci - 1),
				cleared = data.campaignCleared(s.campaign, ch),
				coins = ch.coins,
				bucks = ch.bucks,
				trophies = ch.trophies,
				starBucks = ch.starBucks,
				races = races,
			}
		end
	end)
	return out
end

-- A paint rival's card (Race.tsx rowRival): their own car in their colour, tuned up to a few PI
-- under a race car that outclasses it (rivals match your car), eased to what the race car can beat.
function Races._rowCard(self: Races, s: any, r: any): RivalCard
	local data, pr, fairRace = self.mods.data, self.mods.paintRivals, self.mods.fairRace
	local car = data.carDef(r.car)
	local shift = pr.rowShift(r)
	local skill = if pr.rowSkills(r) then car.skill else nil
	local wins = (s.rivalRow or {})[r.id] or 0
	local _, myPi = self:_car(s)
	local target = if self.mods.tourRivals and myPi > 0 then self.mods.tourRivals.scaled(r.pi, myPi) else r.pi
	return {
		id = `row-{r.id}`,
		name = `{r.icon} {r.name}`,
		carName = car.name,
		model = car.id,
		color = r.paint,
		pi = fairRace.fairNow(target, shift, skill),
		shift = shift,
		skill = skill,
		boss = r.tier == 5,
		prize = pr.rowPrize(r, wins == 0),
		icon = r.icon,
		tier = r.tier,
		wins = wins,
		venue = r.venue,
		dist = r.dist,
		night = r.night,
		line = r.line,
	}
end

-- Every paint rival for the race menu, in the roster's order.
function Races.rows(self: Races, userId: number): { RivalCard }
	local out = {}
	self.towns:_with(userId, function(s: any)
		for i, r in self.mods.paintRivals.PAINT_RIVALS do
			out[i] = self:_rowCard(s, r)
		end
	end)
	return out
end

-- The rival in town and the race against them on this visit (Rivals.tsx rivalMatch: a car near
-- the town's best one), or nil and why there's no race.
function Races._townCard(self: Races, s: any): (RivalCard?, string?)
	local data, rv, fairRace, store = self.mods.data, self.mods.rivals, self.mods.fairRace, self.mods.store
	local cur = rv.currentRival(store.gateLevel(s), s.rivals or {}, self.towns.now())
	if not cur then
		return nil, "Every rival is beaten"
	elseif cur.locked then
		return nil, `Rivals come to town at level {rv.RIVAL_LEVEL}`
	elseif (cur.away or 0) > 0 then
		return nil, `{cur.def.name} is tuning up`
	end
	local best = 10
	for _, c in s.cars do
		best = math.max(best, data.performance(data.carDef(c.model), c.upgrades, c.mods))
	end
	local function nearest(target: number): any
		local car, gap = nil, math.huge
		for _, c in data.CARS do
			local d = math.abs(data.performance(c, STOCK) - target)
			if d < gap then
				car, gap = c, d
			end
		end
		return car
	end
	local ladder = rv.rivalPi(cur.def, cur.visit, best)
	local car = nearest(ladder)
	local idx = (table.find(rv.RIVALS, cur.def) or 1) - 1
	local skills = idx >= 2 or cur.visit == rv.RIVAL_VISITS - 1
	local shift = rv.rivalShift(cur.def, cur.visit)
	-- The prize stays what the rival's own ladder pays.
	local payPi = fairRace.fairNow(ladder, shift, if skills then car.skill else nil)
	-- Rivals match your car: past the rival's ladder they bring a car a few PI under the race car.
	local _, myPi = self:_car(s)
	local scaled = if self.mods.tourRivals then self.mods.tourRivals.scaled(ladder, if myPi > 0 then myPi else nil) else ladder
	if scaled > ladder then
		car = nearest(scaled)
	end
	local skill = if skills then car.skill else nil
	local pi = fairRace.fairNow(scaled, shift, skill)
	return {
		id = `rival-{cur.def.id}`,
		name = `{cur.def.icon} {cur.def.name}`,
		carName = car.name,
		model = car.id,
		color = cur.def.color,
		pi = pi,
		shift = shift,
		skill = skill,
		boss = cur.visit == rv.RIVAL_VISITS - 1,
		prize = rv.rivalPrize(payPi),
		payPi = payPi,
		icon = cur.def.icon,
		visit = cur.visit,
	},
		cur.def.id
end

-- Starts a race. mode "quick" with the rival's number (1-3), "campaign" with { chapter, race }
-- (0-based, as the web game counts), "row" with a paint rival's id, "rival" for the rival in
-- town. Returns what the client needs to run
-- it, or nil and why.
function Races.start(self: Races, userId: number, mode: string, arg: any): (any?, string?)
	local data, store = self.mods.data, self.mods.store
	local rival: RivalCard? = nil
	local chapter: string?, raceNo: number? = nil, nil
	local chapterIndex: number? = nil
	local spec: any = nil
	local model = ""
	local why: string? = nil
	local where: any = nil
	local who: string? = nil
	local nextUp = self.nextUp[userId]
	self.nextUp[userId] = nil
	if mode == "quick" then
		if type(arg) ~= "number" or arg ~= math.floor(arg) or arg < 1 or arg > 3 then
			return nil, "pick a rival"
		end
		rival = self:quickRivals(userId)[arg]
	elseif mode == "next" then
		if not nextUp then
			return nil, "no race on offer"
		end
		rival = nextUp
	elseif mode == "row" then
		if type(arg) ~= "string" or not self.mods.paintRivals.paintRival(arg) then
			return nil, "pick a rival"
		end
		who = arg
	elseif mode ~= "campaign" and mode ~= "rival" and not (self.mods.modes and self.mods.modes[mode]) then
		return nil, "not a race"
	end
	local modeDef: Mode? = if self.mods.modes then self.mods.modes[mode] else nil
	local extra: any = nil
	local loaner: any = nil
	local ghost: number? = nil
	-- A mode's own lap track and laps (Modes/Track: a player's track on a Track Lab stage).
	local lapOver: any = nil
	local sky: string? = nil
	local night: boolean? = nil
	self.towns:_with(userId, function(s: any)
		s.tick(self.towns.now())
		local car, myPi = self:_car(s)
		if not car then
			why = "You need a car to race"
			return
		end
		model = car.model
		local fuelFree = false
		local venueId: string? = nil
		local dist: string? = nil
		local weatherSeed: string? = nil
		if mode == "campaign" then
			local ci, i = type(arg) == "table" and arg.chapter, type(arg) == "table" and arg.race
			if type(ci) ~= "number" or type(i) ~= "number" or ci ~= math.floor(ci) or i ~= math.floor(i) then
				why = "pick a race"
				return
			end
			local ch = data.CAMPAIGN[ci + 1]
			if not ch or i < 0 or i >= data.CAMPAIGN_RACES then
				why = "pick a race"
				return
			end
			local before = if i == 0 then 1 else s.campaign[data.campaignRaceId(ch, i - 1)] or 0
			if not data.campaignOpen(s.campaign, ci, store.gateLevel(s)) or before == 0 then
				why = "That race isn't open yet"
				return
			end
			-- Its racing licence (shared/Licences; the admin skips it as every lock).
			if store.gateLevel(s) ~= math.huge and not Licences.chapterOk(s, data, ci) then
				local lic = Licences.forChapter(ci)
				why = `Pass the {lic.name} at the Raceway first`
				return
			end
			rival = self:_campaignRival(s, ci, i)
			chapter, raceNo, chapterIndex = ch.id, i, ci
			venueId = ch.venue
		elseif mode == "row" then
			local def = self.mods.paintRivals.paintRival(who)
			rival = self:_rowCard(s, def)
			venueId, dist, weatherSeed = def.venue, def.dist, `row-{def.id}`
		elseif mode == "rival" then
			local card, id = self:_townCard(s)
			if not card then
				why = id
				return
			end
			rival, who = card, id
		elseif modeDef then
			local got, err = modeDef.start(self, s, arg, car, myPi, userId)
			if not got then
				why = err or "That race isn't open"
				return
			end
			rival = got.rival
			venueId, dist, weatherSeed = got.venue, got.dist, got.weatherSeed
			extra, ghost, sky, night = got.extra, got.ghost, got.sky, got.night
			lapOver = got.lap
			if got.car then
				-- A loaner (the Daily Run): raced instead of the player's own car.
				loaner = got.car
				car = got.car
				model = got.car.model
				myPi = data.performance(data.carDef(got.car.model), got.car.upgrades or STOCK, got.car.mods)
			end
			if got.fuel == false then
				fuelFree = true
			end
		end
		if not fuelFree and not store.spendFuel(data.RACE_FUEL) then
			s.showNeed("fuel", data.RACE_FUEL - s.fuel, "a race")
			why = "need fuel"
			return
		end
		local r = rival :: RivalCard
		local m = self.mods
		local def = data.carDef(car.model)
		-- Somewhere different each Quick Race and town rival race; campaign chapters and paint
		-- rivals race at their own venue. The sky and the strip's grip come with it (Race.tsx
		-- DragRace: raceWeather, conditions).
		local v = if venueId then m.venues.venue(venueId) else m.venues.pickVenue(nil, function()
			return m.random:NextNumber()
		end)
		local sky = m.weather.raceWeather(v.id, weatherSeed, sky)
		local mine = m.grip.conditions(sky.kind, v.id, m.grip.carGrip(def, car.upgrades, car.mods), car.mods)
		local theirs = m.grip.conditions(sky.kind, v.id, data.carDef(r.model).grip or 50)
		-- Over a half mile or a mile the car's build counts (distance.ts): it races with it, and the
		-- rival is eased to what a buildless car as quick as this one can beat.
		local track = data.TRACK or 400
		local build: number? = nil
		local fairOf = myPi
		if dist then
			track = m.distance.DIST[dist].m
			build = m.distance.raceCharacter(def)
			fairOf = m.fairPi.buildPi(myPi, build, track)
		end
		-- Every AI rival is one this car can beat with perfect driving (fairPi.ts), as the web's
		-- race screen makes sure of for every race.
		local racePi = if ghost then r.pi else m.fairPi.fairRivalPi(r.pi, fairOf, r.shift, r.skill)
		if mode == "quick" or mode == "next" then
			r = table.clone(r)
			r.prize = self:_quickPrize(r.id, racePi)
			rival = r
		end
		if self.mods.lap and LAP_MODES[mode] and not ghost and not loaner then
			spec = Races._lapSpec(self, mode, r, racePi, myPi, chapterIndex, raceNo, lapOver, mode == "campaign" and data.rookieRace(chapterIndex, raceNo, s.racesWon))
			where = { id = spec.track, name = LapRace.track(spec.track).name, lap = true }
			return
		end
		spec = {
			myPi = myPi,
			mySkill = def.skill,
			rival = { pi = racePi, shift = r.shift, skill = r.skill },
			seed = m.random:NextInteger(1, 2147483646),
			track = track,
			build = build,
			grip = { lo = mine.lo, hi = mine.hi, spin = mine.spin, dust = mine.dust },
			theirGrip = { lo = theirs.lo, hi = theirs.hi, spin = theirs.spin, dust = theirs.dust },
			ghost = ghost,
		}
		where = { id = v.id, name = v.name, icon = v.icon, sky = sky.kind, note = m.grip.conditionsNote(mine), dist = dist, night = if mode == "row" then r.night else night }
	end)
	if not spec then
		-- Still on offer after a race that didn't start (no fuel, say).
		self.nextUp[userId] = nextUp
		return nil, why
	end
	local r = rival :: RivalCard
	local lapTimes: { [number]: number }? = nil
	if spec.lap then
		lapTimes = {}
		for _, plan in LapRace.plans(spec) do
			(lapTimes :: any)[plan.slot] = plan.finish
		end
	end
	self.pending[userId] = { mode = mode, spec = spec, rival = r, chapter = chapter, race = raceNo, model = model, startedAt = self.mods.clock(), who = who, extra = extra, userId = userId, lap = lapTimes }
	return { spec = spec, rival = r, mode = mode, venue = where, extra = extra, car = loaner, lap = if spec.lap then spec else nil }
end

-- A lap race's field (shared/LapRace): the named rival on pole in their own car at the race's
-- PI, four more AI drivers behind in cars near it, the player at the back. Seeded, so the server
-- and the client work out the same race.
-- over: a mode's own track ({ track, laps, custom }: Modes/Track, a player's track).
-- first: a new player's very first race.
function Races._lapSpec(self: Races, mode: string, r: RivalCard, racePi: number, myPi: number, chapter: number?, race: number?, over: any?, first: boolean?): any
	local data, rng = self.mods.data, self.mods.random
	local seed = rng:NextInteger(1, 1000000)
	local track = if over then over.track else LapRace.trackFor(mode, chapter, seed)
	local laps = if over then over.laps else LapRace.lapsFor(mode, race, data.CAMPAIGN_RACES)
	local pace = LapRace.rivalPace(mode, { chapter = chapter, race = race, races = data.CAMPAIGN_RACES, first = first, id = r.id, visit = r.visit })
	-- Never more than the player's own car can do, driven well: a rival in a quicker car takes it easier.
	do
		local on = LapRace.track(track)
		local back = LapRace.back(on, LapRace.ME)
		pace = math.max(pace, LapRace.FAIR * LapRace.ideal(on, laps, back, myPi) / LapRace.ideal(on, laps, back, racePi))
	end
	local field = { { slot = 1, pi = racePi, pace = pace, name = r.name, model = r.model, color = r.color, rival = true } }
	-- The others: cars near the race's PI (not the rival's), invented drivers.
	local near = {}
	for _, c in data.CARS do
		if c.id ~= r.model and not c.secret and not c.pack and not c.season then
			local pi = data.performance(c, STOCK)
			if math.abs(pi - racePi) <= 12 then
				table.insert(near, c)
			end
		end
	end
	if #near < 4 then
		near = {}
		for _, c in data.CARS do
			if c.id ~= r.model then
				table.insert(near, c)
			end
		end
		table.sort(near, function(a: any, b: any): boolean
			return math.abs(data.performance(a, STOCK) - racePi) < math.abs(data.performance(b, STOCK) - racePi)
		end)
		near = { near[1], near[2], near[3], near[4] }
	end
	local names = table.clone(LapRace.DRIVERS)
	for i = #names, 2, -1 do
		local j = rng:NextInteger(1, i)
		names[i], names[j] = names[j], names[i]
	end
	-- (Not the rival's own name twice: a player's own track names its lead car from this list.)
	local twice = table.find(names, r.name)
	if twice then
		table.remove(names, twice)
	end
	-- (Not in grid order: a quick one behind a slow one has some overtaking to do.)
	local slowers = table.clone(LapRace.FIELD_SLOWER)
	for i = #slowers, 2, -1 do
		local j = rng:NextInteger(1, i)
		slowers[i], slowers[j] = slowers[j], slowers[i]
	end
	for i = 1, LapRace.FIELD - 2 do
		local c = table.remove(near, rng:NextInteger(1, #near)) or data.CARS[1]
		if #near == 0 then
			near = { c }
		end
		local slower = slowers[i] or 0.2
		table.insert(field, {
			slot = i + 1,
			pi = racePi,
			pace = pace + slower,
			name = names[i],
			model = c.id,
			color = c.colors[rng:NextInteger(1, #c.colors)],
		})
	end
	return { lap = true, track = track, laps = laps, seed = seed, field = field, me = LapRace.ME, myPi = myPi, prize = r.prize, custom = if over then over.custom else nil }
end

-- Finishes the race started last, from the client's presses: races it again and pays it.
-- Returns the result for the result card, or nil and why.
function Races.finish(self: Races, userId: number, events: any): (any?, string?)
	local DragRace = self.mods.DragRace
	local p = self.pending[userId]
	if not p then
		return nil, "no race"
	end
	if not DragRace.valid(events) then
		self.pending[userId] = nil
		return nil, "bad race"
	end
	local run = DragRace.replay(p.spec, events)
	local myTime, theirTime = DragRace.times(run)
	-- The race can't finish sooner than it takes to run (the countdown and the player's own time).
	local took = self.mods.clock() - p.startedAt
	local need = DragRace.GO_TICK * DragRace.DT + math.min(myTime, theirTime, DragRace.MAX_SECONDS)
	if took < need * 0.85 then
		self.pending[userId] = nil
		return nil, "too quick"
	end
	self.pending[userId] = nil
	-- A dead heat goes to the player, as on the web.
	local won = myTime < theirTime or (myTime == theirTime and myTime < math.huge)
	local result: any = { won = won, myTime = myTime, theirTime = theirTime, launch = run.launch, perfect = run.perfect, shifts = run.shifts, top = run.top }
	return self:_pay(userId, p, won, myTime, theirTime, result)
end

-- A lap race's finish (server/LapRaces timed the player round the track: myTime seconds from
-- GO). Places go by finishing time against the AI drivers' (worked out when the race started);
-- 1st is a win and pays the race's win, any other place what a loss pays, as the drag race did.
-- theirTime (for the campaign's stars) is the quickest AI driver's. Returns the result card.
-- bestLap: the quickest of the player's laps (server/LapRaces), for a track's Best Lap board.
function Races.finishLap(self: Races, userId: number, myTime: number, bestLap: number?): (any?, string?)
	local p = self.pending[userId]
	if not p or not p.lap then
		return nil, "no race"
	end
	self.pending[userId] = nil
	local best = math.huge
	local places = {}
	for _, car in p.spec.field do
		local t = p.lap[car.slot]
		best = math.min(best, t)
		table.insert(places, { name = car.name, model = car.model, color = car.color, time = t, rival = car.rival == true })
	end
	table.insert(places, { name = "YOU", time = myTime, me = true })
	table.sort(places, function(a: any, b: any): boolean
		if a.time == b.time then
			return a.me == true
		end
		return a.time < b.time
	end)
	local place = 1
	for i, row in places do
		if row.me then
			place = i
		end
	end
	local won = place == 1
	local result: any = { won = won, myTime = myTime, theirTime = best, place = place, places = places, lap = true, bestLap = bestLap }
	return self:_pay(userId, p, won, myTime, best, result)
end

-- Drops a lap race that ended without a finish (left, out of the car, out of time): nothing is
-- paid. refund: the race never got going (the car couldn't be put on the grid), so its fuel comes
-- back.
function Races.dropLap(self: Races, userId: number, refund: boolean?)
	local p = self.pending[userId]
	if not p or not p.lap then
		return
	end
	self.pending[userId] = nil
	if p.mode == "next" then
		-- Still on offer.
		self.nextUp[userId] = p.rival
	end
	if refund then
		self.towns:_with(userId, function(s: any)
			self.mods.store.useGame.setState({ fuel = s.fuel + self.mods.data.RACE_FUEL })
		end)
	end
end

-- Pays a finished race (drag or lap) through the web store and fills in the result card.
function Races._pay(self: Races, userId: number, p: Pending, won: boolean, myTime: number, theirTime: number, result: any): (any?, string?)
	self.towns:_with(userId, function(s: any)
		local before = { coins = s.coins, xp = s.xp, level = s.level, trophies = s.trophies, bucks = s.bucks }
		local modeDef: Mode? = if self.mods.modes then self.mods.modes[p.mode] else nil
		local store = self.mods.store.useGame.getState
		if p.mode == "campaign" then
			result.stars = store().campaignResult(p.chapter, p.race, myTime, theirTime, p.rival.payPi or p.rival.pi)
			-- The result card's next race in the chapter once this one has ever been won, else a
			-- retry (Race.tsx campNextOf); nothing after the boss.
			local data = self.mods.data
			for ci, ch in data.CAMPAIGN do
				if ch.id == p.chapter then
					local now = store()
					local beaten = (now.campaign[data.campaignRaceId(ch, p.race)] or 0) > 0
					local n = if beaten then (p.race :: number) + 1 else p.race :: number
					if n < data.CAMPAIGN_RACES then
						result.next = { chapter = ci - 1, race = n, prize = self:_campaignRival(now, ci - 1, n).prize, retry = not beaten }
					end
				end
			end
		elseif p.mode == "row" then
			local first = ((s.rivalRow or {})[p.who] or 0) == 0
			store().rowResult(p.who, won)
			if won and first then
				result.paint = p.rival.color
			end
		elseif p.mode == "rival" then
			-- Unlike the web, no double or nothing after a win: Roblox doesn't allow betting.
			result.bonus = store().rivalResult(p.who, won, p.rival.prize)
		elseif modeDef then
			modeDef.finish(self, s, p, won, myTime, theirTime, result)
			-- A mode can call the race itself (a ghost's kept time, a live rival's own run).
			won = result.won
		else
			store().finishRace(won, p.rival.prize)
		end
		-- The rival's id says which mode the race counts under for mastery (mastery.ts
		-- masteryMode); solo runs against a ghost don't count.
		local mode = if p.mode == "campaign" then "campaign" elseif p.mode == "quick" or p.mode == "next" then "drag" else "rival"
		if modeDef then
			mode = if p.spec.ghost then nil else self.mods.game("mastery").masteryMode(p.rival.id)
		end
		if mode then
			-- What the race unlocked in mastery (ClassCups.tsx MasteryPrizePopup), for the result card.
			store().closeMasteryPrize()
			store().masteryRace(p.model, won, mode, p.rival.pi > p.spec.myPi)
			local prize = store().masteryPrize
			if prize then
				result.mastery = prize
				store().closeMasteryPrize()
			end
		end
		local after = store()
		result.coins = after.coins - before.coins
		result.trophies = after.trophies - before.trophies
		result.bucks = after.bucks - before.bucks
		-- A race that paid no XP (a solo run) shows none.
		result.xp = if after.xp == before.xp and after.level == before.level then 0 else self.mods.store.lastRaceXpPaid()
		result.levelUp = after.level > before.level
	end)
	-- A Quick Race win or loss deals new rivals next time, and offers the next race: a faster
	-- challenger after a win, the rematch after a loss.
	if p.mode == "quick" or p.mode == "next" then
		self.quick[userId] = nil
		local up = if won then self:_challenger(p.rival, p.model, p.spec.myPi) else p.rival
		self.nextUp[userId] = up
		result.next = { name = up.name, prize = up.prize, challenger = won }
	end
	return result
end

-- What the race menu's page for a mode from server/Modes shows.
function Races.list(self: Races, userId: number, mode: any, arg: any): any?
	local def = if type(mode) == "string" and self.mods.modes then self.mods.modes[mode] else nil
	if not def or not def.list then
		return nil
	end
	local out = nil
	self.towns:_with(userId, function(s: any)
		s.tick(self.towns.now())
		out = (def.list :: any)(self, s, arg, userId)
	end)
	return out
end

-- Something a mode from server/Modes does outside a race (claiming last week's Time Trial prize).
-- Returns its answer, or nil and why.
function Races.act(self: Races, userId: number, mode: any, arg: any): (any?, string?)
	local def = if type(mode) == "string" and self.mods.modes then self.mods.modes[mode] else nil
	if not def or not def.act then
		return nil, "not a race"
	end
	local out, why = nil, nil
	self.towns:_with(userId, function(s: any)
		s.tick(self.towns.now())
		out, why = (def.act :: any)(self, s, arg, userId)
	end)
	return out, why
end

function Races.close(self: Races, userId: number)
	self.quick[userId] = nil
	self.nextUp[userId] = nil
	self.pending[userId] = nil
end

return Races
