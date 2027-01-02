--!strict
-- A crew's level: it grows with what the crew does together (XP below) and opens new looks for it:
-- emblems (shared/CrewEmblems.MORE), banners for its page and its line in the crew list, and colours
-- for its tag over everyone's heads. Looks only: nothing here pays anything.

local CrewLevels = {}

-- For each weekly goal reached, war won, mission done, and all three missions in a week.
CrewLevels.XP = { goal = 300, war = 300, mission = 100, all = 200 }

export type Level = { xp: number, emblems: { string }?, banner: string?, glow: string? }
CrewLevels.LEVELS = {
	{ xp = 0 },
	{ xp = 300, emblems = { "🦁", "🦈" } },
	{ xp = 900, banner = "stripes" },
	{ xp = 1800, glow = "gold" },
	{ xp = 3000, emblems = { "🐍", "🦂" } },
	{ xp = 4500, banner = "checks" },
	{ xp = 6500, glow = "ice" },
	{ xp = 9000, emblems = { "💎", "🌪️" } },
	{ xp = 12000, banner = "arrows", glow = "fire" },
	{ xp = 16000, emblems = { "🔱", "🦍" }, glow = "rainbow" },
} :: { Level }

CrewLevels.BANNERS = { { id = "plain", name = "Plain" }, { id = "stripes", name = "Stripes" }, { id = "checks", name = "Checks" }, { id = "arrows", name = "Arrows" } }
-- A tag's colours, left to right (crew: the crew's own colour).
CrewLevels.GLOWS = {
	{ id = "crew", name = "Crew" },
	{ id = "gold", name = "Gold", colors = { "#fff3b0", "#ffc21a", "#ff9d00" }, edge = "#5a2f00" },
	{ id = "ice", name = "Ice", colors = { "#ffffff", "#9be8ff", "#4aa8ff" }, edge = "#0b2f5c" },
	{ id = "fire", name = "Fire", colors = { "#fff06a", "#ff8a1f", "#ff3d2e" }, edge = "#4d0a00" },
	{ id = "rainbow", name = "Rainbow", colors = { "#ff6b6b", "#ffd93d", "#6bff8f", "#4dc4ff", "#d58bff" }, edge = "#1b1633" },
}

-- The level at this much XP.
function CrewLevels.of(xp: any): number
	local have = if type(xp) == "number" and xp == xp then xp else 0
	local level = 1
	for n, l in CrewLevels.LEVELS do
		if have >= l.xp then
			level = n
		end
	end
	return level
end

-- What one of the bonuses in the headquarters' book is worth (shared/CrewHQ.addBonus: "goal", "war",
-- "m1" to "m3", "all").
function CrewLevels.worth(kind: string): number
	if string.match(kind, "^m%d$") then
		return CrewLevels.XP.mission
	end
	return (CrewLevels.XP :: any)[kind] or 0
end

-- The level that opens a look (1: open from the start; nil: there's no such look).
function CrewLevels.opens(kind: "emblem" | "banner" | "glow", id: string, first: { string }?): number?
	if (kind == "banner" and id == "plain") or (kind == "glow" and id == "crew") or (first and table.find(first, id)) then
		return 1
	end
	for n, l in CrewLevels.LEVELS do
		if (kind == "emblem" and l.emblems and table.find(l.emblems, id)) or (kind == "banner" and l.banner == id) or (kind == "glow" and l.glow == id) then
			return n
		end
	end
	return nil
end

-- Whether a crew at this level may wear this look: nil, or the level what it's asking for needs.
-- was: how it looks now (always allowed).
function CrewLevels.locked(spec: any, was: any?, level: number, first: { string }): number?
	for _, kind in { "emblem", "banner", "glow" } do
		local id = spec[kind]
		if id ~= nil and not (was and was[kind] == id) then
			local need = if type(id) == "string" then CrewLevels.opens(kind :: any, id, first) else nil
			if not need or need > level then
				return need or math.huge
			end
		end
	end
	return nil
end

-- A glow by its id, or nil for the crew's own colour.
function CrewLevels.glow(id: string?): any?
	for _, g in CrewLevels.GLOWS do
		if g.id == id and g.colors then
			return g
		end
	end
	return nil
end

return CrewLevels
