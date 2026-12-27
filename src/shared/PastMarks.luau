--!strict
-- What a player leaves behind them in 1955 (shared/Past): the colour of the Starlight Diner's neon,
-- a sapling planted in the square's garden, and their name in the wet cement of the statue's footing.
-- Once the mystery's solved, today's Velora is changed by them (shared/OldTown): the diner's open
-- again in that colour, the sapling's a giant oak, and the name is still there.
--
-- Kept with their side quests (server/PastCase marks them) and shown to their client as the
-- "PastMarks" attribute. Marks.mine is what the player at this screen has left, for the pieces drawn
-- from it: client/Farmland builds those again when Marks.version() changes.

local Marks = {}

-- The tubes Sal has in his van, the diner's own colour first (saved by number: only add to the end).
Marks.NEON = {
	{ name = "Mint", c = "#6dffe0" },
	{ name = "Rose", c = "#ff86b4" },
	{ name = "Gold", c = "#ffc95c" },
	{ name = "Sky", c = "#74b8ff" },
	{ name = "Lime", c = "#a4ee7c" },
	{ name = "Violet", c = "#c08cff" },
}

-- The saved keys ("past55.<id>": never rename).
Marks.KEYS = { neon = "past55.neon", oak = "past55.oak", name = "past55.name" }
-- (server/SideQuests only ever raises a number, so a change of neon counts up in eights.)
function Marks.nextNeon(saved: number?, k: number): number
	return (math.floor((saved or 0) / 8) + 1) * 8 + k
end
function Marks.neonOf(saved: number?): number?
	local k = (saved or 0) % 8
	return if Marks.NEON[k] then k else nil
end

export type Mine = { home: boolean, neon: number?, oak: boolean, name: boolean }

-- Their "PastMarks" attribute from the saved state, and back: "home,neon3,oak,name".
function Marks.encode(st: { [string]: number }?): string
	local out = {}
	local s = st or {}
	if (s["past55.home"] or 0) > 0 then
		table.insert(out, "home")
	end
	local k = Marks.neonOf(s[Marks.KEYS.neon])
	if k then
		table.insert(out, `neon{k}`)
	end
	for _, id in { "oak", "name" } do
		if (s[(Marks.KEYS :: any)[id]] or 0) > 0 then
			table.insert(out, id)
		end
	end
	return table.concat(out, ",")
end
function Marks.decode(text: string?): Mine
	local mine: Mine = { home = false, neon = nil, oak = false, name = false }
	for id in string.gmatch(text or "", "%w+") do
		local k = tonumber(string.match(id :: string, "^neon(%d)$") or "")
		if k and Marks.NEON[k] then
			mine.neon = k
		elseif id == "home" or id == "oak" or id == "name" then
			(mine :: any)[id] = true
		end
	end
	return mine
end

Marks.mine = Marks.decode(nil)
Marks.player = "" -- the name they wrote
local version = ""
function Marks.set(text: string?, name: string?)
	Marks.mine = Marks.decode(text)
	Marks.player = name or Marks.player
	version = `{text or ""}|{Marks.player}`
end
function Marks.version(): string
	return version
end

-- The neon's colour as they left it.
function Marks.neon(): string
	return Marks.NEON[Marks.mine.neon or 1].c
end

return Marks
