--!strict
-- Player tracks (build-your-own tracks, part 2; Kegan's pick, 2026-12-24): race a track another
-- player built in the Track Lab and shared, two laps against five AI drivers on a stage far off
-- the map (a lap race: shared/LapRace registers it as "u:<code>", server/LapRaces times it). The
-- tracks, codes, lists, stars and Best Lap boards are kept by server/TrackLab.
--
-- The page (client/RacePages/Track): HOT, TOP, NEW, FRIENDS, MINE, or a track's 5-letter code.
-- A win on someone else's track pays what a Quick Race against the same car pays, the first
-- Server.WINS_A_DAY wins a day; your own track pays nothing (Kegan's OK on the plan).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LapRace = require(Shared:WaitForChild("LapRace")) :: any
local TrackKit = require(Shared:WaitForChild("TrackKit")) :: any
local Lab = require(script.Parent.Parent:WaitForChild("TrackLab")) :: any

local Track = {}
Track.id = "track"
Track.LAPS = 2

local TABS = { hot = true, top = true, new = true, friends = true, mine = true }

local function lab(): any
	return Lab.live
end

local function nameOf(userId: number): string
	local p = Players:GetPlayerByUserId(userId)
	return if p then p.DisplayName else "Driver"
end

-- The rival a race on a player's track deals for a car of myPi: a car as quick, as a Quick Race
-- deals one; it pays what that Quick Race would.
local function rivalFor(self: any, myPi: number): (any, number)
	local data = self.mods.data
	local best, bestGap = nil, math.huge
	for _, c in data.CARS do
		if not c.secret and not c.pack and not c.season then
			local gap = math.abs(data.performance(c, { engine = 0, turbo = 0, tires = 0, weight = 0 }) - myPi)
			if gap < bestGap then
				best, bestGap = c, gap
			end
		end
	end
	local car = best or data.CARS[1]
	local pi = self.mods.fairRace.fairNow(myPi, 1, car.skill)
	return car, pi
end

-- arg: { tab } for a list, or { code } to find one track. Every answer says what a win pays with
-- the car you race now, and how many paid wins are left today.
function Track.list(self: any, s: any, arg: any, userId: number): any
	local L = lab()
	if not L then
		return { tracks = {}, why = "store" }
	end
	local _, myPi = self:_car(s)
	local _, pi = rivalFor(self, myPi or 10)
	local out = Track._list(self, L, arg, userId)
	out.prize = math.round(150 + pi * 6)
	local rec = L:record(userId)
	local today = math.floor(os.time() / 86400)
	out.left = if rec and rec.day == today then math.max(0, Lab.WINS_A_DAY - rec.wins) else Lab.WINS_A_DAY
	return out
end

function Track._list(self: any, L: any, arg: any, userId: number): any
	return self.towns:outside(function(): any
		L:load(userId)
		if type(arg) == "table" and type(arg.code) == "string" then
			local code = string.upper(arg.code)
			local pub = L:pub(code)
			if type(pub) ~= "table" then
				return { code = code, tracks = {}, why = if pub == false then "store" else "none" }
			end
			return { code = code, tracks = { Lab.card(code, pub, userId) } }
		end
		local tab = if type(arg) == "table" and TABS[arg.tab] then arg.tab else "hot"
		local list, why = L:list(userId, tab)
		local out: any = { tab = tab, tracks = list or {}, why = why }
		if tab == "mine" then
			-- How your tracks are doing: races by others towards BUILDER, coins today.
			out.made = L:progress(userId)
		elseif tab == "hot" and L.champ then
			-- Last week's Track of the Week, first in HOT.
			local c = L.champ
			local pub = L:pub(c.code)
			if type(pub) == "table" then
				local card = Lab.card(c.code, pub, userId)
				card.champ = true
				out.champ = card
			end
		end
		return out
	end)
end

-- { rate = { code, stars } }: stars after racing a track (its new average).
function Track.act(self: any, _s: any, arg: any, userId: number): (any?, string?)
	local L = lab()
	if not L or type(arg) ~= "table" or type(arg.rate) ~= "table" then
		return nil, "no"
	end
	return self.towns:outside(function(): (any?, string?)
		return L:rate(userId, arg.rate.code, arg.rate.stars)
	end)
end

-- arg: { code } (the page found the track first, so it's at hand without waiting on the store).
function Track.start(self: any, _s: any, arg: any, _car: any, myPi: number, userId: number): (any?, string?)
	local L = lab()
	if not L then
		return nil, "Player tracks are closed right now"
	end
	local code = if type(arg) == "table" then arg.code else nil
	local kept = if Lab.isCode(code) then L.pubs[code] else nil
	local pub = kept and kept.pub
	if type(pub) ~= "table" then
		return nil, "Pick a track"
	end
	local stage = L:raceStage(code)
	if not stage then
		return nil, "Every track is busy. Try again soon"
	end
	local id = LapRace.CUSTOM .. code
	local trackName = TrackKit.name(pub.a or 1, pub.b or 1)
	LapRace.custom(id, { p = pub.p, stage = stage, name = trackName })
	if not pcall(LapRace.track, id) then
		return nil, "That track can't be raced"
	end
	local mine = pub.u == userId
	local rng = self.mods.random
	local car, pi = rivalFor(self, myPi)
	return {
		rival = {
			id = `track-{code}`,
			-- (On your own track the lead car isn't named after you, nor after a car that may be
			-- your own: one of the lap races' drivers, the same one each time for a track.)
			name = if mine then LapRace.DRIVERS[1 + (string.byte(code, 1) + string.byte(code, 3) * 7) % #LapRace.DRIVERS] else (pub.n or "Track maker"),
			carName = car.name,
			model = car.id,
			color = car.colors[rng:NextInteger(1, #car.colors)],
			pi = pi,
			shift = 1,
			skill = car.skill,
			prize = if mine then 0 else math.round(150 + pi * 6),
		},
		weatherSeed = `track-{code}`,
		lap = { track = id, laps = Track.LAPS, custom = { p = pub.p, stage = stage, name = trackName, a = pub.a, b = pub.b, th = pub.th, g = pub.g, code = code } },
		extra = { code = code, mine = mine, name = nameOf(userId), trackName = trackName },
	},
		nil
end

function Track.finish(self: any, _s: any, p: any, won: boolean, myTime: number, _theirTime: number, result: any)
	local e = p.extra
	local L = lab()
	local res: any = nil
	if L and myTime < math.huge then
		res = self.towns:outside(function(): any
			return L:raced(p.userId, e.name, e.code, won, result.bestLap)
		end)
	end
	if res and res.pay and (p.rival.prize or 0) > 0 then
		self.mods.store.useGame.getState().finishRace(true, p.rival.prize)
	end
	result.track = { code = e.code, mine = e.mine, paid = res ~= nil and res.pay == true, name = e.trackName, bestLap = result.bestLap }
end

return Track
