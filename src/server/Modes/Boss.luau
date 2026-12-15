--!strict
-- The weekly boss race (shared/Bosses): a best-of-three series against this week's boss, every
-- race at the boss's own venue, sky and distance, the boss driving perfect shifts with its car's
-- skill at the edge of what the player's race car can beat. The first series won each week pays
-- the boss prize (Bosses.prize, claimed once in server/BossClaims) and the Boss Slayer title; every
-- race won goes on the week's board of fastest boss beats (server/Boards "boss").
--
-- The series is kept in this server's memory: leaving mid-series starts a fresh one.

local Boss = {}
Boss.id = "boss"
local Licence = (if (getfenv(1) :: any).game
	then require((game :: any):GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Licence"))
	else (require :: any)("../../shared/Licence")) :: any


-- Crew news for a series won (server/QuestHooks; missing in tests).
local hooksOk, QuestHooks = pcall(function(): any
	return require((script :: any).Parent.Parent.QuestHooks)
end)

-- Each player's series: the week, wins and losses so far.
local series: { [number]: { week: string, wins: number, losses: number } } = {}

local function seriesOf(userId: number, week: string): { week: string, wins: number, losses: number }
	local cur = series[userId]
	if cur and cur.week == week then
		return cur
	end
	local fresh = { week = week, wins = 0, losses = 0 }
	series[userId] = fresh
	return fresh
end

function Boss.reset(userId: number?)
	if userId then
		series[userId] = nil
	else
		table.clear(series)
	end
end

local function bosses(self: any): any
	return self.mods.bosses
end

local function week(self: any): string
	return self.mods.game("trial").trialWeek()
end

-- The player's best car's PI (one their level may race, shared/Licence): what the prize is sized by.
local function base(self: any, s: any): number
	local best = Licence.bestCar(self.mods.data, self.mods.raceCar, s.cars, s.level)
	return if best then self.mods.raceCar.carPi(best) else 10
end

local function claims(self: any): any
	return self.mods.bossClaims
end

-- The page: who the boss is, the series so far, the prize, whether it's been won this week, and
-- the board of fastest beats.
function Boss.list(self: any, s: any, _arg: any, userId: number): any
	local w = week(self)
	local b = bosses(self).forWeek(w)
	local cur = seriesOf(userId, w)
	local board = self.mods.boards and self.mods.boards.boss
	local c = claims(self)
	return {
		week = w,
		boss = b.id,
		wins = cur.wins,
		losses = cur.losses,
		slain = if c then c:has(userId, w) else false,
		prize = bosses(self).prize(self.mods.game, base(self, s)),
		leftMs = self.mods.data.msToNextWeek(),
		board = if board then board:board(w, userId, 5) else nil,
	}
end

function Boss.start(self: any, _s: any, _arg: any, car: any, myPi: number, userId: number): (any?, string?)
	local m = self.mods
	local w = week(self)
	local b = bosses(self).forWeek(w)
	local cur = seriesOf(userId, w)
	local race = cur.wins + cur.losses
	local rival = bosses(self).rival(m.game, b, race)
	-- The boss sits at the perfect-run edge for this car, worked out as Races.start eases it, so
	-- the card's PI is the PI raced (and a boss win never counts as an upset).
	local dist = if b.dist ~= "quarter" then b.dist else nil
	local fairOf = myPi
	if dist then
		local def = m.data.carDef(car.model)
		fairOf = m.fairPi.buildPi(myPi, m.distance.raceCharacter(def), m.distance.DIST[dist].m)
	end
	rival.pi = m.fairPi.fairRivalPi(rival.pi, fairOf, rival.shift, rival.skill)
	return {
		rival = rival,
		venue = b.venue,
		dist = dist,
		night = b.night,
		sky = b.sky,
		weatherSeed = `boss-{w}-{race}`,
		extra = { week = w, boss = b.id, race = race, wins = cur.wins, losses = cur.losses },
	},
		nil
end

-- The car a row on the board shows.
local function look(car: any): any
	local out = { model = car.model, color = car.color }
	for _, k in { "finish", "skin", "modSkin", "panels", "trim", "mods", "hat", "stripe" } do
		if car[k] ~= nil then
			out[k] = car[k]
		end
	end
	return out
end

function Boss.finish(self: any, s: any, p: any, won: boolean, myTime: number, _theirTime: number, result: any)
	local m = self.mods
	local e = p.extra
	local useGame = m.store.useGame
	-- An ordinary race's XP and trophy; the boss pays nothing per race.
	useGame.getState().finishRace(won, 0)
	local cur = seriesOf(p.userId, e.week)
	if won then
		cur.wins += 1
	else
		cur.losses += 1
	end
	local state = bosses(self).after(cur.wins, cur.losses)
	-- The world quests (shared/WorldQuests): every boss race, and every series won.
	do
		local st = useGame.getState()
		local stats = table.clone(st.stats or {})
		stats.bossRaces = (stats.bossRaces or 0) + 1
		if state == "won" then
			stats.bossWins = (stats.bossWins or 0) + 1
			if hooksOk and QuestHooks then
				QuestHooks.crewNews(p.userId, "👹", "beat the weekly boss")
			end
		end
		useGame.setState({ stats = stats })
	end
	local out: any = { boss = e.boss, week = e.week, wins = cur.wins, losses = cur.losses, state = state }
	if won and m.boards and m.boards.boss then
		local car = m.raceCar.raceCarOf(s.cars, s.raceCar)
		local kept = m.boards.boss:submit(e.week, p.userId, myTime, {
			town = s.townName,
			pi = p.spec.myPi,
			car = m.data.carDef(p.model).name,
			look = if car then look(car) else { model = p.model },
		})
		out.best = kept
		out.place = (m.boards.boss:place(e.week, kept))
	end
	if state ~= "on" then
		-- The series is over: the next race starts a new one.
		series[p.userId] = nil
	end
	if state == "won" then
		local c = claims(self)
		if c and c:claim(p.userId, e.week) then
			local prize = bosses(self).prize(m.game, base(self, s))
			local now = useGame.getState()
			local free = table.clone(now.freeCrates or {})
			for i = 1, prize.crates do
				-- An "arcade:" source opens a Gold Crate (game/cups.ts freeCrateOf).
				table.insert(free, `arcade:boss-{e.week}-{i}`)
			end
			if prize.coins > 0 or prize.bucks > 0 or prize.crates > 0 then
				useGame.setState({ coins = now.coins + prize.coins, bucks = now.bucks + prize.bucks, freeCrates = free, updatedAt = self.towns.now() })
			end
			out.prize = prize
		end
	end
	result.boss = out
end

return Boss
