--!strict
-- Crew news: a crew's latest big moments (a weekly boss beaten, a Golden Key found, a rare Lucky Roll
-- pull, a Grand Prix or Car Soccer win, the crew goal reached), shown on the Crew tab's HOME view
-- (client/Social/Crew). Roblox only, no web original.
--
-- One DataStore, "CrewNews_v1", key "<crewId>": { list = { { at, icon, name, text } } }, newest
-- first, the last KEEP kept. A player's moments are spaced out (GAP seconds) so a run of keys or
-- rolls doesn't fill the list. Without DataStores (tests, the emulator) it lives in memory.

local CrewNews = {}
CrewNews.__index = CrewNews

CrewNews.STORE = "CrewNews_v1"
CrewNews.KEEP = 6
CrewNews.GAP = 60
CrewNews.SHOW = 4

export type Mods = {
	plain: ((name: string) -> any)?,
	clock: () -> number,
}

export type CrewNews = typeof(setmetatable(
	{} :: {
		mods: Mods,
		mem: { [string]: any },
		last: { [string]: number },
	},
	CrewNews
))

function CrewNews.new(mods: Mods): CrewNews
	return setmetatable({ mods = mods, mem = {}, last = {} }, CrewNews)
end

-- Adds a moment to a crew's news. userId: whose (for the spacing). Returns true when it went in.
function CrewNews.add(self: CrewNews, crewId: string, userId: number, name: string, icon: string, text: string): boolean
	local now = self.mods.clock()
	local key = `{crewId}:{userId}:{icon}`
	if self.last[key] and now - self.last[key] < CrewNews.GAP then
		return false
	end
	self.last[key] = now
	local item = { at = now, icon = string.sub(icon, 1, 16), name = string.sub(name, 1, 30), text = string.sub(text, 1, 80) }
	local function update(old: any): any
		local list = if type(old) == "table" and type(old.list) == "table" then old.list else {}
		table.insert(list, 1, item)
		while #list > CrewNews.KEEP do
			table.remove(list)
		end
		return { list = list }
	end
	local plain = self.mods.plain
	if not plain then
		self.mem[crewId] = update(self.mem[crewId])
		return true
	end
	return (pcall(function()
		plain(CrewNews.STORE):UpdateAsync(crewId, update)
	end))
end

-- A crew's newest moments (up to SHOW), newest first.
function CrewNews.list(self: CrewNews, crewId: string): { any }
	local v: any = nil
	local plain = self.mods.plain
	if plain then
		local ok, got = pcall(function()
			return plain(CrewNews.STORE):GetAsync(crewId)
		end)
		v = if ok then got else nil
	else
		v = self.mem[crewId]
	end
	local out = {}
	for i, it in (type(v) == "table" and type(v.list) == "table" and v.list) or {} do
		if i > CrewNews.SHOW then
			break
		end
		if type(it) == "table" then
			table.insert(out, { at = it.at, icon = it.icon, name = it.name, text = it.text })
		end
	end
	return out
end

return CrewNews
