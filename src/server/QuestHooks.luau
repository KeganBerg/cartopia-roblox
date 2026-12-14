--!strict
-- Counting the world quests' stats (shared/WorldQuests) from the server modules that see them
-- happen (Trials, Stunts, Soccer, GoldenKeys, HubEvents, Lucky Roll). Each calls
-- QuestHooks.count(userId, stat, n); server/init sets QuestHooks.sink to add it to the town's
-- s.stats. With no sink (tests, a town not open yet) a count is dropped, and a set is kept until
-- the town opens (QuestHooks.flush).

local QuestHooks = {}

-- (userId, stat, n, set) -> boolean: added (or set) in the player's town? init fills it in.
QuestHooks.sink = nil :: ((number, string, number, boolean?) -> boolean)?

local pending: { [number]: { [string]: number } } = {}

-- Others that want every count too (server/Events): fn(userId, stat, n).
QuestHooks.listeners = {} :: { (number, string, number) -> () }

function QuestHooks.count(userId: number, stat: string, n: number?)
	for _, fn in QuestHooks.listeners do
		pcall(fn, userId, stat, n or 1)
	end
	local sink = QuestHooks.sink
	if sink then
		pcall(sink, userId, stat, n or 1, false)
	end
end

-- Sets a stat to a value (kept for when the town opens if it isn't yet).
function QuestHooks.set(userId: number, stat: string, value: number)
	local sink = QuestHooks.sink
	local ok, done = false, false
	if sink then
		ok, done = pcall(sink, userId, stat, value, true)
	end
	if not (ok and done) then
		local p = pending[userId] or {}
		pending[userId] = p
		p[stat] = value
	end
end

-- The sets waiting for a town that has just opened.
function QuestHooks.flush(userId: number)
	local p = pending[userId]
	pending[userId] = nil
	if p then
		for stat, v in p do
			QuestHooks.set(userId, stat, v)
		end
	end
end

-- Crews (server/init fills these in): a newer activity that counts for the player's crew as a race
-- does (crew goal +3, crew war +1, a win +3), and a big moment for the crew's news. Each runs after
-- the caller's turn (task.defer), as both write DataStores. Nothing happens without a crew.
QuestHooks.crew = nil :: ((number, string, boolean) -> ())?
QuestHooks.news = nil :: ((number, string, string) -> ())?

-- kind: "trial", "stunt", "soccer", "side", "gp" (what it was, for the record); won: a win.
function QuestHooks.crewAct(userId: number, kind: string, won: boolean?)
	local fn = QuestHooks.crew
	if fn then
		task.defer(pcall, fn, userId, kind, won == true)
	end
end

-- icon and the words after the player's name: ("🔑", "found a Golden Key").
function QuestHooks.crewNews(userId: number, icon: string, text: string)
	local fn = QuestHooks.news
	if fn then
		task.defer(pcall, fn, userId, icon, text)
	end
end

function QuestHooks.forget(userId: number)
	pending[userId] = nil
end

return QuestHooks
