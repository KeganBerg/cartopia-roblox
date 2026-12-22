--!strict
-- A reason to win races (Kegan's pick, 2026-12-22, thread "Give players a reason to win races").
-- The Campaign is the spine: each of its seven chapters ends with a boss (the chapter's last
-- rival, data.CAMPAIGN rivals/cars), and beating the boss gives three things you can see:
--   * the chapter's trophy: bronze once the chapter is cleared, silver at SILVER of its 15 stars,
--     gold at all 15 (animated pictures "chapter<n>:<grade>", tools/trophies, client/TrophyPic);
--   * the boss's own car in their paint, for sale in the Cars menu's Rivals tab at that model's
--     normal showroom price (server/RivalCars; the Hauler and Night Bandit are rescue-only
--     anywhere else);
--   * the next chapter's new track, once it is built (TRACK below; none yet).
-- Everything here follows from the town's campaign stars (s.campaign), so players who cleared
-- chapters before this existed have their trophies and cars straight away. No prize, star, fuel
-- or XP number changes.
--
-- Shared: the server sells the cars, the Race menu, Cars menu and prize cards draw from it.

local RaceUnlocks = {}

-- Stars (of the chapter's 15) for a silver trophy; gold is all of them.
RaceUnlocks.SILVER = 10

export type Boss = {
	-- data.CAMPAIGN's chapter id ("c1".."c7") and its trophy kind ("chapter1".."chapter7").
	chapter: string,
	kind: string,
	-- The car's short name for "<boss>'s <short>" (Big Mike's Hauler).
	short: string,
	-- The boss's paint on their car, and the chapter's colour (the trophy's gems, light / dark).
	paint: string,
	color: string,
	dark: string,
	-- The track this chapter's boss win opens, once built (shared/Places id and its name).
	track: string?,
	trackName: string?,
}

-- One per chapter, in data.CAMPAIGN's order. The boss and their car come from the campaign data
-- (the chapter's last rival and last car); here is only what the campaign doesn't have.
RaceUnlocks.BOSSES = {
	{ chapter = "c1", short = "Hauler", kind = "chapter1", paint = "#2e9e4f", color = "#ff7a1a", dark = "#7a2e00" },
	{ chapter = "c2", short = "Hot Shot", kind = "chapter2", paint = "#1d3f8f", color = "#2f9bff", dark = "#0b3570" },
	{ chapter = "c3", short = "Bandit", kind = "chapter3", paint = "#f2b705", color = "#ffb020", dark = "#7a4a00" },
	{ chapter = "c4", short = "Kreis", kind = "chapter4", paint = "#dfefff", color = "#9fe8ff", dark = "#1c5a78" },
	{ chapter = "c5", short = "Ronin GT", kind = "chapter5", paint = "#ff6a2b", color = "#ff4fa0", dark = "#7a0f44" },
	{ chapter = "c6", short = "Ronin GT", kind = "chapter6", paint = "#c58b2a", color = "#7ad13a", dark = "#2f5a10" },
	{ chapter = "c7", short = "Raiden", kind = "chapter7", paint = "#b0122b", color = "#b04dff", dark = "#40107a" },
} :: { Boss }

RaceUnlocks.GRADES = { "Bronze", "Silver", "Gold" }

-- The chapter (1-based) a trophy kind belongs to, or nil ("chapter3" -> 3).
function RaceUnlocks.chapterOf(kind: string): number?
	local n = tonumber(string.match(kind, "^chapter(%d)$"))
	if n and RaceUnlocks.BOSSES[n] then
		return n
	end
	return nil
end

-- Chapter ci's boss: their name, car model and the car's name, from the campaign data.
function RaceUnlocks.boss(data: any, ci: number): (string, string, string)
	local ch = data.CAMPAIGN[ci]
	local name = ch.rivals[#ch.rivals]
	local model = ch.cars[#ch.cars]
	local def = data.carDef(model)
	return name, model, if def then def.name else model
end

-- "Big Mike's Hauler": the boss's name and their car's short name.
function RaceUnlocks.carTitle(data: any, ci: number): string
	local name = RaceUnlocks.boss(data, ci)
	return `{name}'s {RaceUnlocks.BOSSES[ci].short}`
end

-- Stars won in chapter ci (0..15).
function RaceUnlocks.stars(data: any, campaign: any, ci: number): number
	local ch = data.CAMPAIGN[ci]
	local n = 0
	for i = 0, data.CAMPAIGN_RACES - 1 do
		n += math.min(3, (campaign or {})[data.campaignRaceId(ch, i)] or 0)
	end
	return n
end

-- Whether chapter ci's boss is beaten (every race in it won: data.campaignCleared).
function RaceUnlocks.beaten(data: any, campaign: any, ci: number): boolean
	return data.campaignCleared(campaign or {}, data.CAMPAIGN[ci])
end

-- Chapter ci's trophy: 0 none yet, 1 bronze, 2 silver, 3 gold.
function RaceUnlocks.grade(data: any, campaign: any, ci: number): number
	if not RaceUnlocks.beaten(data, campaign, ci) then
		return 0
	end
	local n = RaceUnlocks.stars(data, campaign, ci)
	return if n >= data.CAMPAIGN_RACES * 3 then 3 elseif n >= RaceUnlocks.SILVER then 2 else 1
end

-- The car bought from chapter ci's boss, if the town has it (cars carry rival = the chapter id).
function RaceUnlocks.owned(cars: { any }?, ci: number): any?
	local id = RaceUnlocks.BOSSES[ci].chapter
	for _, c in cars or {} do
		if c.rival == id then
			return c
		end
	end
	return nil
end

-- What chapter ci's boss car costs: its model's showroom price in coins.
function RaceUnlocks.price(data: any, ci: number): number
	local _, model = RaceUnlocks.boss(data, ci)
	local def = data.carDef(model)
	return math.floor(tonumber(def and def.price) or 0)
end

-- May this town buy chapter ci's boss car now? ok, or why not: "beat", "owned", "coins".
function RaceUnlocks.canBuy(data: any, s: any, ci: number): (boolean, string?)
	if not RaceUnlocks.BOSSES[ci] or not data.CAMPAIGN[ci] then
		return false, "beat"
	end
	if not RaceUnlocks.beaten(data, s.campaign, ci) then
		return false, "beat"
	end
	if RaceUnlocks.owned(s.cars, ci) then
		return false, "owned"
	end
	if (s.coins or 0) < RaceUnlocks.price(data, ci) then
		return false, "coins"
	end
	return true, nil
end

-- The chapter whose boss is next to beat: the first not beaten (nil once all are).
function RaceUnlocks.nextBoss(data: any, campaign: any): number?
	for ci = 1, #data.CAMPAIGN do
		if not RaceUnlocks.beaten(data, campaign, ci) then
			return ci
		end
	end
	return nil
end

-- Is chapter ci's boss known yet (beaten, or the next one to beat)? Bosses further on stay a
-- mystery: a dark shape, "Mystery Car" (the approved previews, 2026-12-22).
function RaceUnlocks.known(data: any, campaign: any, ci: number): boolean
	return RaceUnlocks.beaten(data, campaign, ci) or RaceUnlocks.nextBoss(data, campaign) == ci
end

-- What beating chapter ci's boss gives, for the cards: { trophy kind, car model, car paint,
-- car title, track name or nil }.
function RaceUnlocks.prizes(data: any, ci: number): { [string]: any }
	local b = RaceUnlocks.BOSSES[ci]
	local _, model = RaceUnlocks.boss(data, ci)
	return { kind = b.kind, model = model, paint = b.paint, car = RaceUnlocks.carTitle(data, ci), track = b.trackName }
end

return RaceUnlocks
