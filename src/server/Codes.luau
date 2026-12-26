--!strict
-- Codes and like goals (Roblox only; the web game has neither).
--
--   * Codes: a player types a code in the Codes menu (client/Panels/Codes) and gets its reward,
--     once per player, ever. Codes are made, changed and removed from the admin panel (owner only)
--     without a code change, and may run out on a date.
--   * Like goals: "at 1,000 likes everyone gets a gift". The game's like count (thumbs up on its
--     Roblox page) is read every few minutes; once it reaches a goal, every player can collect
--     that goal's gift once. Nobody is ever asked to like the game in return for anything: the
--     gift is for everyone, liked or not (Roblox can't even tell who liked it).
--
-- The codes and goals live in one DataStore key (CONFIG), re-read by every server once a minute
-- and straight away by the server that changed them. What each player has used lives under their
-- own key ("u_<id>"), changed with UpdateAsync, so two servers can never pay the same code twice.
-- Without DataStores (tests, the emulator) everything lives in memory.

local Codes = {}
Codes.__index = Codes

-- What a reward may hold, and the most of each one code or goal can give.
Codes.LIMITS = { coins = 1000000, bucks = 1000, parts = 500, fuel = 200, crates = 10 }
Codes.ORDER = { "coins", "bucks", "parts", "fuel", "crates" }
Codes.MAX_CODE = 20
Codes.MAX_CODES = 100
Codes.MAX_GOALS = 20
Codes.MAX_DAYS = 365
-- Tries a player gets: a burst of 5, one more every 6 seconds (stops guessing, not typing).
Codes.TRIES = 5
Codes.TRY_EVERY = 6

-- What a brand new game starts with (Kegan chose these, 2026-12-08), until the owner changes them
-- from the admin panel.
Codes.START_CODES = {
	CARTOPIA = { reward = { coins = 1000, bucks = 25, fuel = 10 } },
} :: { [string]: any }
Codes.START_GOALS = {
	{ likes = 100, reward = { coins = 1000 } },
	{ likes = 250, reward = { bucks = 25 } },
	{ likes = 500, reward = { crates = 1 } },
	{ likes = 1000, reward = { bucks = 50, crates = 2 } },
} :: { any }

export type Reward = { coins: number?, bucks: number?, parts: number?, fuel: number?, crates: number? }
export type Code = { reward: Reward, ends: number?, made: number? }
export type Goal = { likes: number, reward: Reward }
export type Config = { codes: { [string]: Code }, goals: { Goal }, likesFloor: number? }
export type Used = { codes: { [string]: number }, goals: { [string]: number } }

export type Mods = {
	now: () -> number, -- ms since the epoch
	-- Reads a key; nil if the store can't be reached (a missing key reads as false).
	read: (key: string) -> any,
	-- Changes a key in one step (UpdateAsync); fn returns the new value, or nil to leave it.
	-- Returns true when the store took it (or nothing needed writing).
	update: (key: string, fn: (old: any) -> any) -> boolean,
	-- The game's like count from Roblox, or nil if it couldn't be read.
	fetchLikes: () -> number?,
	-- Pays a reward into a player's town; false if their town isn't open here.
	pay: (userId: number, reward: Reward, why: string) -> boolean,
	-- Tells this server's players the like count and goals changed.
	show: (likes: number, goals: { Goal }) -> (),
	-- Called when the number of goals reached changes (a new gift for everyone), if given.
	reached: (() -> ())?,
}

export type Codes = typeof(setmetatable(
	{} :: { mods: Mods, config: Config, likes: number, fetched: number?, tries: { [number]: { n: number, at: number } }, lastReached: number },
	Codes
))

-- A whole number from lo to hi, or nil.
local function whole(v: any, lo: number, hi: number): number?
	if type(v) ~= "number" or v ~= v or v ~= math.floor(v) or v < lo or v > hi then
		return nil
	end
	return v
end

-- What a player typed, as a code: letters and digits only, in capitals ("cartopia 2!" -> CARTOPIA2).
function Codes.normalize(text: any): string?
	if type(text) ~= "string" or #text > 60 then
		return nil
	end
	local code = string.upper((string.gsub(text, "[^%w]", "")))
	if #code == 0 or #code > Codes.MAX_CODE then
		return nil
	end
	return code
end

-- Only the known parts of a reward, each a whole number within its limit; nil if it gives nothing.
function Codes.reward(r: any): Reward?
	if type(r) ~= "table" then
		return nil
	end
	local out: { [string]: number } = {}
	local any = false
	for _, k in Codes.ORDER do
		local v = whole(r[k], 0, Codes.LIMITS[k])
		if v and v > 0 then
			out[k] = v
			any = true
		end
	end
	return if any then out :: any else nil
end

-- The reward in words for toasts: "1,000 coins, 25 gems and 1 Gold Crate".
local function commas(n: number): string
	local s = tostring(n)
	while true do
		local next, k = string.gsub(s, "^(%d+)(%d%d%d)", "%1,%2")
		s = next
		if k == 0 then
			return s
		end
	end
end
function Codes.describe(r: Reward): string
	local names = { coins = "coins", bucks = "gems", parts = "parts", fuel = "fuel", crates = "Gold Crate" }
	local bits = {}
	for _, k in Codes.ORDER do
		local v = (r :: any)[k]
		if v then
			local name = names[k]
			if k == "crates" and v > 1 then
				name ..= "s"
			end
			table.insert(bits, `{commas(v)} {name}`)
		end
	end
	if #bits <= 1 then
		return bits[1] or "nothing"
	end
	return table.concat(bits, ", ", 1, #bits - 1) .. " and " .. bits[#bits]
end

-- A stored config, cleaned (anything odd is dropped rather than trusted).
function Codes.clean(raw: any): Config
	local out: Config = { codes = {}, goals = {} }
	if type(raw) ~= "table" then
		return out
	end
	if type(raw.codes) == "table" then
		local n = 0
		for code, c in raw.codes do
			local name = Codes.normalize(code)
			local reward = if type(c) == "table" then Codes.reward(c.reward) else nil
			if name and name == code and reward and n < Codes.MAX_CODES then
				out.codes[name] = { reward = reward, ends = whole(c.ends, 0, 2 ^ 53), made = whole(c.made, 0, 2 ^ 53) }
				n += 1
			end
		end
	end
	if type(raw.goals) == "table" then
		local seen = {}
		for _, g in raw.goals do
			local likes = if type(g) == "table" then whole(g.likes, 1, 1e9) else nil
			local reward = if type(g) == "table" then Codes.reward(g.reward) else nil
			if likes and reward and not seen[likes] and #out.goals < Codes.MAX_GOALS then
				seen[likes] = true
				table.insert(out.goals, { likes = likes, reward = reward })
			end
		end
		table.sort(out.goals, function(a, b)
			return a.likes < b.likes
		end)
	end
	out.likesFloor = whole(raw.likesFloor, 1, 1e9)
	return out
end

local function used(raw: any): Used
	local out: Used = { codes = {}, goals = {} }
	if type(raw) == "table" then
		for _, k in { "codes", "goals" } do
			if type(raw[k]) == "table" then
				for name, at in raw[k] do
					if type(name) == "string" and type(at) == "number" then
						(out :: any)[k][name] = at
					end
				end
			end
		end
	end
	return out
end

Codes.CONFIG = "config"
local function userKey(userId: number): string
	return `u_{userId}`
end

function Codes.new(mods: Mods): Codes
	local self = setmetatable({ mods = mods, config = Codes.clean({ codes = Codes.START_CODES, goals = Codes.START_GOALS }), likes = 0, fetched = nil, tries = {}, lastReached = 0 }, Codes)
	return self
end

-- Re-reads the codes and goals. A store that has never been written gets the starting set.
function Codes.refresh(self: Codes)
	local raw = self.mods.read(Codes.CONFIG)
	if raw == nil then
		return -- can't reach it: keep what we have
	end
	if raw == false or type(raw) ~= "table" then
		self.mods.update(Codes.CONFIG, function(old: any): any
			if type(old) == "table" then
				return nil
			end
			return { codes = Codes.START_CODES, goals = Codes.START_GOALS }
		end)
		raw = self.mods.read(Codes.CONFIG)
		if type(raw) ~= "table" then
			return
		end
	end
	self.config = Codes.clean(raw)
	self:_show()
end

-- The like count everyone sees: Roblox's, or the owner's floor if that's higher (for testing, or
-- while Roblox's count can't be read).
function Codes.count(self: Codes): number
	return math.max(self.likes, self.config.likesFloor or 0)
end

function Codes._show(self: Codes)
	local count = self:count()
	self.mods.show(count, self.config.goals)
	local n = 0
	for _, g in self.config.goals do
		if count >= g.likes then
			n += 1
		end
	end
	if n ~= self.lastReached then
		self.lastReached = n
		local reached = self.mods.reached
		if reached then
			reached()
		end
	end
end

-- How many reached goals' gifts a player hasn't collected yet (for the button's badge), or nil.
function Codes.waiting(self: Codes, userId: number): number?
	local info = self:info(userId)
	if not info then
		return nil
	end
	local n = 0
	for _, g in info.goals do
		if g.reached and not g.claimed then
			n += 1
		end
	end
	return n
end

-- Reads Roblox's like count (every few minutes).
function Codes.poll(self: Codes)
	local n = self.mods.fetchLikes()
	if type(n) == "number" and n >= 0 then
		self.likes = math.floor(n)
		self.fetched = self.mods.now()
	end
	self:_show()
end

function Codes._allow(self: Codes, userId: number): boolean
	local at = self.mods.now() / 1000
	local b: { n: number, at: number } = self.tries[userId] or { n = Codes.TRIES, at = at }
	b.n = math.min(Codes.TRIES, b.n + (at - b.at) / Codes.TRY_EVERY)
	b.at = at
	self.tries[userId] = b
	if b.n < 1 then
		return false
	end
	b.n -= 1
	return true
end

function Codes.forget(self: Codes, userId: number)
	self.tries[userId] = nil
end

-- Marks one thing used in a player's record, in one step. Returns "ok", "used" or "busy".
function Codes._mark(self: Codes, userId: number, kind: string, name: string): string
	local result = "busy"
	local ok = self.mods.update(userKey(userId), function(old: any): any
		local u = used(old)
		if (u :: any)[kind][name] then
			result = "used"
			return nil
		end
		(u :: any)[kind][name] = self.mods.now()
		result = "ok"
		return u
	end)
	return if ok then result else "busy"
end

-- A player types a code. Returns the reward, or nil and why: "bad" (not a code at all), "slow",
-- "unknown", "expired", "used", "busy" (the store couldn't be reached; try again).
function Codes.redeem(self: Codes, userId: number, text: any): (Reward?, string?)
	if not self:_allow(userId) then
		return nil, "slow"
	end
	local name = Codes.normalize(text)
	if not name then
		return nil, "bad"
	end
	local code = self.config.codes[name]
	if not code then
		-- Maybe it was made in another server a moment ago.
		self:refresh()
		code = self.config.codes[name]
	end
	if not code then
		return nil, "unknown"
	end
	if code.ends and self.mods.now() >= code.ends then
		return nil, "expired"
	end
	local r = self:_mark(userId, "codes", name)
	if r ~= "ok" then
		return nil, r
	end
	self.mods.pay(userId, code.reward, `Code {name}`)
	return code.reward, nil
end

-- What the Codes menu shows a player: the like count, each goal (reached, collected) and the
-- codes they've used. nil if their record can't be read.
function Codes.info(self: Codes, userId: number): { [string]: any }?
	local raw = self.mods.read(userKey(userId))
	if raw == nil then
		return nil
	end
	local u = used(raw)
	local likes = self:count()
	local goals = {}
	for _, g in self.config.goals do
		table.insert(goals, { likes = g.likes, reward = g.reward, reached = likes >= g.likes, claimed = u.goals[tostring(g.likes)] ~= nil })
	end
	local mine = {}
	for name in u.codes do
		table.insert(mine, name)
	end
	table.sort(mine)
	return { likes = likes, goals = goals, used = mine }
end

-- A player collects a reached goal's gift. Returns the reward, or nil and why: "unknown",
-- "locked" (not reached yet), "used", "busy".
function Codes.claim(self: Codes, userId: number, likes: any): (Reward?, string?)
	local goal: Goal? = nil
	for _, g in self.config.goals do
		if g.likes == likes then
			goal = g
		end
	end
	if not goal then
		return nil, "unknown"
	end
	if self:count() < goal.likes then
		return nil, "locked"
	end
	local r = self:_mark(userId, "goals", tostring(goal.likes))
	if r ~= "ok" then
		return nil, r
	end
	self.mods.pay(userId, goal.reward, `{commas(goal.likes)} likes gift`)
	return goal.reward, nil
end

-- ── The admin panel (server/Admin; the owner only, checked there) ─────────────────────────────

-- Changes the stored config in one step with fn (on a clean copy), then re-reads it.
function Codes._edit(self: Codes, fn: (c: Config) -> string?): (boolean, string?)
	local why: string? = nil
	local ok = self.mods.update(Codes.CONFIG, function(old: any): any
		local c = Codes.clean(if type(old) == "table" then old else { codes = Codes.START_CODES, goals = Codes.START_GOALS })
		why = fn(c)
		return if why then nil else c
	end)
	if not ok then
		return false, "store down"
	end
	if why then
		return false, why
	end
	self:refresh()
	return true, nil
end

-- What the admin panel lists: every code (with when it ends), the goals, the count.
function Codes.adminInfo(self: Codes): { [string]: any }
	local codes = {}
	for name, c in self.config.codes do
		table.insert(codes, { code = name, reward = c.reward, ends = c.ends, made = c.made, text = Codes.describe(c.reward) })
	end
	table.sort(codes, function(a, b)
		return a.code < b.code
	end)
	local goals = {}
	for _, g in self.config.goals do
		table.insert(goals, { likes = g.likes, reward = g.reward, text = Codes.describe(g.reward) })
	end
	return { codes = codes, goals = goals, likes = self.likes, likesFloor = self.config.likesFloor, count = self:count(), fetched = self.fetched, now = self.mods.now(), limits = Codes.LIMITS }
end

-- Makes (or replaces) a code. days: how long it runs, or 0 / nil for no end.
function Codes.setCode(self: Codes, text: any, reward: any, days: any): (boolean, string?)
	local name = Codes.normalize(text)
	if not name then
		return false, "bad code"
	end
	local r = Codes.reward(reward)
	if not r then
		return false, "bad reward"
	end
	local d = if days == nil or days == 0 then 0 else whole(days, 1, Codes.MAX_DAYS)
	if not d then
		return false, "bad days"
	end
	local now = self.mods.now()
	return self:_edit(function(c)
		if not c.codes[name] then
			local n = 0
			for _ in c.codes do
				n += 1
			end
			if n >= Codes.MAX_CODES then
				return "too many"
			end
		end
		c.codes[name] = { reward = r, ends = if d > 0 then now + d * 86400000 else nil, made = now }
		return nil
	end)
end

-- Removes a code (players who used it keep what they got).
function Codes.removeCode(self: Codes, text: any): (boolean, string?)
	local name = Codes.normalize(text)
	if not name then
		return false, "bad code"
	end
	return self:_edit(function(c)
		if not c.codes[name] then
			return "no such code"
		end
		c.codes[name] = nil
		return nil
	end)
end

-- Adds a goal at `likes` (or changes that goal's gift).
function Codes.setGoal(self: Codes, likes: any, reward: any): (boolean, string?)
	local n = whole(likes, 1, 1e9)
	if not n then
		return false, "bad likes"
	end
	local r = Codes.reward(reward)
	if not r then
		return false, "bad reward"
	end
	return self:_edit(function(c)
		for _, g in c.goals do
			if g.likes == n then
				g.reward = r
				return nil
			end
		end
		if #c.goals >= Codes.MAX_GOALS then
			return "too many"
		end
		table.insert(c.goals, { likes = n, reward = r })
		return nil
	end)
end

function Codes.removeGoal(self: Codes, likes: any): (boolean, string?)
	return self:_edit(function(c)
		for i, g in c.goals do
			if g.likes == likes then
				table.remove(c.goals, i)
				return nil
			end
		end
		return "no such goal"
	end)
end

-- The owner's floor under the like count (0 clears it).
function Codes.setFloor(self: Codes, likes: any): (boolean, string?)
	local n = whole(likes, 0, 1e9)
	if not n then
		return false, "bad likes"
	end
	return self:_edit(function(c)
		c.likesFloor = if n > 0 then n else nil
		return nil
	end)
end

-- One admin call, as Admin passes it on: "list"; "set" code, { reward, days }; "remove" code;
-- "goal" likes, reward; "removeGoal" likes; "floor" likes; "poll".
function Codes.admin(self: Codes, op: any, a: any, b: any): (boolean, any)
	if op == "list" then
		return true, self:adminInfo()
	elseif op == "set" then
		if type(b) ~= "table" then
			return false, "bad reward"
		end
		return self:setCode(a, b.reward, b.days)
	elseif op == "remove" then
		return self:removeCode(a)
	elseif op == "goal" then
		return self:setGoal(a, b)
	elseif op == "removeGoal" then
		return self:removeGoal(a)
	elseif op == "floor" then
		return self:setFloor(a)
	elseif op == "poll" then
		self:poll()
		return true, self:adminInfo()
	end
	return false, "unknown"
end

-- Wires it up in Roblox: the DataStore, Roblox's like count, Workspace's attributes.
-- pay: the server's way to put a reward in a player's town.
-- reached: called when a new goal is reached (or one goes), to refresh everyone's badges.
function Codes.roblox(universeId: number, pay: (userId: number, reward: Reward, why: string) -> boolean, reached: () -> ()): Codes
	local HttpService = game:GetService("HttpService")
	local store: any = nil
	pcall(function()
		store = (require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("FakeDataStore")) :: any):GetDataStore("Codes_v1")
	end)
	local mem: { [string]: any } = {}
	local codes = Codes.new({
		now = function(): number
			return DateTime.now().UnixTimestampMillis
		end,
		read = function(key: string): any
			if not store then
				return if mem[key] == nil then false else mem[key]
			end
			local ok, v = pcall(function()
				return store:GetAsync(key)
			end)
			if not ok then
				return nil
			end
			return if v == nil then false else v
		end,
		update = function(key: string, fn: (any) -> any): boolean
			if not store then
				local v = fn(mem[key])
				if v ~= nil then
					mem[key] = v
				end
				return true
			end
			return (pcall(function()
				store:UpdateAsync(key, fn)
			end))
		end,
		fetchLikes = function(): number?
			-- Game servers can't call roblox.com themselves, so this goes through RoProxy, the
			-- usual public mirror of Roblox's games API. If it's down the count just stays put.
			local ok, body = pcall(function()
				return HttpService:GetAsync(`https://games.roproxy.com/v1/games/votes?universeIds={universeId}`)
			end)
			if not ok then
				return nil
			end
			local ok2, data = pcall(HttpService.JSONDecode, HttpService, body)
			local row = ok2 and type(data) == "table" and type(data.data) == "table" and data.data[1]
			return if type(row) == "table" and type(row.upVotes) == "number" then row.upVotes else nil
		end,
		pay = pay,
		reached = reached,
		show = function(likes: number, goals: { Goal })
			workspace:SetAttribute("Likes", likes)
			local list = {}
			for _, g in goals do
				table.insert(list, g.likes)
			end
			workspace:SetAttribute("LikeGoals", table.concat(list, ","))
		end,
	})
	task.spawn(function()
		while true do
			codes:refresh()
			task.wait(60)
		end
	end)
	task.spawn(function()
		while true do
			codes:poll()
			task.wait(300)
		end
	end)
	return codes
end

return Codes
