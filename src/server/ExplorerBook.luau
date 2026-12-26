--!strict
-- The Explorer's Book on the server (the pages are shared/ExplorerBook; client/Panels/Book draws
-- the book): every second it works out which pages each player has found and pays what's owed,
-- once. The server decides, so no page can be claimed from the client.
--
-- What it reads (all the server's own): places driven or walked into (shared/Places.inside, kept
-- here, plus the cities and secrets server/Prefs has already marked found, its FoundPlaces
-- attribute), finished Side Quests (server/SideQuests' "SideQuests" attribute), Golden Keys
-- (server/GoldenKeys' "GoldenKeys" attribute), the cars in the player's garage (their Lucky Roll
-- ranks) and flags other systems set with ExplorerBook.mark (Endless Depths floors, the island...).
-- So everything found before the book existed counts the first time a player joins.
--
-- Kept in the "ExplorerBook_v1" DataStore under "u_<user id>":
--   { pages = { [page id] = os.time found }, paid = { [ledger key] = true },
--     places = { [place id] = true }, flags = { [flag] = true }, seen = os.time the book was last read }
-- merged with UpdateAsync (pages keep their first time, paid/places/flags are unions, seen the
-- latest), so two servers never lose a page or pay a prize twice once written. A prize is marked
-- paid only once it's in (the town must be open; the title and aura saves loaded).
--
-- Attributes for the client: "Book" (shared/ExplorerBook.encode; nil until loaded), "BookSeen"
-- (when the book was last read: pages found later have a NEW stamp) and "BookNote" (JSON
-- { n, pages = { new page ids }, coins, gems, prizes = { "chapter:<id>" / "book" } }, a fresh n
-- each time) for the NEW PAGE and prize cards. Without DataStores (tests, the emulator) it all
-- lives in memory.

local roblox: any = (getfenv(1) :: any).game
local function shared(name: string): any
	if roblox then
		return require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name))
	end
	return (require :: any)("../shared/" .. name)
end
local Book = shared("ExplorerBook")

local warn: (...any) -> () = (warn :: any) or print

local ExplorerBook = {}
ExplorerBook.__index = ExplorerBook

ExplorerBook.STORE = "ExplorerBook_v1"
ExplorerBook.EVERY = 1

export type Store = {
	GetAsync: (self: any, key: string) -> any,
	UpdateAsync: (self: any, key: string, fn: (old: any) -> any) -> any,
}

export type Record = {
	pages: { [string]: number },
	paid: { [string]: boolean },
	places: { [string]: boolean },
	flags: { [string]: boolean },
	seen: number,
}

-- pay(userId, prize): puts a prize in ({ coins, gems, title?, car?, aura? }); true once it's in.
export type Pay = (userId: number, prize: any) -> boolean

export type ExplorerBook = typeof(setmetatable(
	{} :: {
		store: Store?,
		pay: Pay,
		now: () -> number,
		recs: { [number]: Record },
		loaded: { [number]: boolean },
	},
	ExplorerBook
))

function ExplorerBook.new(store: Store?, pay: Pay, now: () -> number): ExplorerBook
	return setmetatable({ store = store, pay = pay, now = now, recs = {}, loaded = {} }, ExplorerBook)
end

local function keyOf(userId: number): string
	return `u_{userId}`
end

local function blank(): Record
	return { pages = {}, paid = {}, places = {}, flags = {}, seen = 0 }
end

-- A stored record made safe: only real pages, string keys, numbers where numbers go.
function ExplorerBook.clean(raw: any): Record
	local r = blank()
	if type(raw) ~= "table" then
		return r
	end
	if type(raw.pages) == "table" then
		for id, at in raw.pages do
			if type(id) == "string" and Book.get(id) then
				r.pages[id] = if type(at) == "number" then at else 0
			end
		end
	end
	for _, f in { "paid", "places", "flags" } do
		local src = raw[f]
		if type(src) == "table" then
			for k, v in src do
				if type(k) == "string" and #k <= 64 and v == true then
					(r :: any)[f][k] = true
				end
			end
		end
	end
	r.seen = if type(raw.seen) == "number" then raw.seen else 0
	return r
end

-- Two records as one: the first time for each page, everything either has paid, been to or set.
function ExplorerBook.merge(a: Record, b: Record): Record
	local out = blank()
	for _, r in { a, b } do
		for id, at in r.pages do
			local was = out.pages[id]
			out.pages[id] = if was then math.min(was, at) else at
		end
		for _, f in { "paid", "places", "flags" } do
			for k in (r :: any)[f] do
				(out :: any)[f][k] = true
			end
		end
		out.seen = math.max(out.seen, r.seen)
	end
	return out
end

-- Reads a player's book (once, when they join). A failed read still lets them play, but nothing
-- is paid until a read works (so a prize already paid on another server isn't paid again).
function ExplorerBook.load(self: ExplorerBook, userId: number): boolean
	local rec = self.recs[userId] or blank()
	if self.store then
		local ok, got = pcall(function()
			return (self.store :: Store):GetAsync(keyOf(userId))
		end)
		if not ok then
			warn("ExplorerBook: couldn't load", userId, got)
			self.recs[userId] = rec
			return false
		end
		rec = ExplorerBook.merge(rec, ExplorerBook.clean(got))
	end
	self.recs[userId] = rec
	self.loaded[userId] = true
	return true
end

-- Writes a player's book, merged with what's stored (another server may have added to it).
function ExplorerBook.write(self: ExplorerBook, userId: number): boolean
	local rec = self.recs[userId]
	if not self.store or not rec or not self.loaded[userId] then
		return true
	end
	local ok, err = pcall(function()
		(self.store :: Store):UpdateAsync(keyOf(userId), function(old: any): any
			return ExplorerBook.merge(ExplorerBook.clean(old), rec)
		end)
	end)
	if not ok then
		warn("ExplorerBook: couldn't save", userId, err)
	end
	return ok
end

-- Notes a place a player has been in (from the server's own position check).
function ExplorerBook.visit(self: ExplorerBook, userId: number, placeId: string): boolean
	local rec = self.recs[userId]
	if not rec or rec.places[placeId] then
		return false
	end
	rec.places[placeId] = true
	return true
end

-- Sets a flag for "flag" pages (another system's: an Endless Depths floor, an island secret...).
function ExplorerBook.flag(self: ExplorerBook, userId: number, key: string): boolean
	local rec = self.recs[userId]
	if not rec or rec.flags[key] or #key > 64 then
		return false
	end
	rec.flags[key] = true
	return true
end

-- The player read their book: pages found up to now lose their NEW stamp.
function ExplorerBook.read(self: ExplorerBook, userId: number)
	local rec = self.recs[userId]
	if rec then
		rec.seen = self.now()
	end
end

-- One check of a player: facts = shared/ExplorerBook Facts from the outside (quests, keys,
-- ranks, cities already found); this adds the places and flags it keeps itself. Stamps new pages
-- and pays what's owed. Returns what's new: { pages = { ids }, coins, gems, prizes = { keys } }
-- or nil if nothing changed.
function ExplorerBook.check(self: ExplorerBook, userId: number, facts: any): any
	local rec = self.recs[userId]
	if not rec or not self.loaded[userId] then
		return nil
	end
	local places = table.clone(rec.places)
	for id in facts.places or {} do
		places[id] = true
	end
	local all = { places = places, quests = facts.quests, keys = facts.keys, ranks = facts.ranks, flags = rec.flags }
	local now = self.now()
	local newPages = {}
	local quiet = false
	for id in Book.found(all) do
		if not rec.pages[id] then
			rec.pages[id] = now
			quiet = true
			-- (A free chapter's page, a Fish Book fish, is kept but gets no NEW PAGE card: the catch
			-- card already showed it.)
			local p = Book.get(id)
			local ch = p and Book.chapter(p.chapter)
			if not (ch and ch.free) then
				table.insert(newPages, id)
			end
		end
	end
	table.sort(newPages)
	local owed = Book.owed(rec.pages, rec.paid)
	local coins, gems, prizes = 0, 0, {}
	-- Every page's coins (and a bonus page's gems) in one payment.
	local pageKeys, pageCoins, pageGems = {}, 0, 0
	for _, o in owed do
		if o.page then
			table.insert(pageKeys, o.key)
			pageCoins += o.coins
			pageGems += o.gems
		end
	end
	if #pageKeys > 0 and self.pay(userId, { coins = pageCoins, gems = pageGems }) then
		for _, k in pageKeys do
			rec.paid[k] = true
		end
		coins += pageCoins
		gems += pageGems
	end
	-- Then each chapter and the book on their own (a title, a car and an aura each). Never before
	-- the pages are paid, so a prize card can't come before the pages that won it.
	if #pageKeys == 0 or rec.paid[pageKeys[1]] then
		for _, o in owed do
			if not o.page and self.pay(userId, o) then
				rec.paid[o.key] = true
				coins += o.coins
				gems += o.gems
				table.insert(prizes, o.key)
			end
		end
	end
	if #newPages == 0 and coins == 0 and gems == 0 and #prizes == 0 then
		-- Only free-chapter pages (Fish Book fish): still saved and shown in the book, with no
		-- card (Studio play-test 2026-12-24: returning nil here left them unsaved and unshown).
		if quiet then
			return { pages = {}, coins = 0, gems = 0, prizes = {}, quiet = true }
		end
		return nil
	end
	return { pages = newPages, coins = coins, gems = gems, prizes = prizes }
end

function ExplorerBook.text(self: ExplorerBook, userId: number): string
	local rec = self.recs[userId]
	return Book.encode(if rec then rec.pages else {})
end

function ExplorerBook.leave(self: ExplorerBook, userId: number)
	self.recs[userId] = nil
	self.loaded[userId] = nil
end

-- ---------------------------------------------------------------------------------------------
-- Roblox

-- The running book (set by start), for ExplorerBook.mark.
local live: ExplorerBook? = nil
local liveDirty: ((userId: number) -> ())? = nil

-- Another system's "flag" page found (e.g. server code for Endless Depths: mark(uid, "depths.10")).
-- Safe to call before the book starts or before the player's book loads (then it does nothing,
-- so call it again when the condition still holds, or set it from a condition checked each join).
function ExplorerBook.mark(userId: number, key: string): boolean
	local self = live
	if not self or not self:flag(userId, key) then
		return false
	end
	if liveDirty then
		liveDirty(userId)
	end
	return true
end

-- mods: pay (see Pay); ranks(userId) -> { [rank] = true } of the cars in their garage, or nil if
-- the town isn't open; sideQuests(text) -> { [quest id] = step } (shared/SideQuests.decode);
-- keys(text) -> { [key id] = true } (shared/GoldenKeys.decode).
export type Mods = {
	pay: Pay,
	ranks: (userId: number) -> { [string]: boolean }?,
	sideQuests: (text: any) -> { [string]: number },
	keys: (text: any) -> { [string]: boolean },
}

function ExplorerBook.start(remotes: Instance, mods: Mods): ExplorerBook
	local Players = game:GetService("Players")
	local DataStoreService = (require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("FakeDataStore")) :: any)
	local HttpService = game:GetService("HttpService")
	local Places = shared("Places")

	local store: Store? = nil
	local ok, ds = pcall(function()
		return DataStoreService:GetDataStore(ExplorerBook.STORE)
	end)
	if ok then
		store = ds :: any
	end
	local self = ExplorerBook.new(store, mods.pay, os.time)
	live = self

	-- Changes since the last write: written a few seconds later (several close together make one
	-- write) and when the player leaves.
	local dirty: { [number]: boolean } = {}
	local function soon(userId: number)
		if dirty[userId] then
			return
		end
		dirty[userId] = true
		task.delay(4, function()
			if dirty[userId] then
				dirty[userId] = nil
				self:write(userId)
			end
		end)
	end
	liveDirty = soon

	local notes = 0
	local function show(player: Player)
		local rec = self.recs[player.UserId]
		player:SetAttribute("Book", self:text(player.UserId))
		player:SetAttribute("BookSeen", if rec then rec.seen else 0)
	end

	-- The book's remote: "read" when the player opens it.
	local remote = Instance.new("RemoteEvent")
	remote.Name = "ExplorerBook"
	remote.Parent = remotes
	remote.OnServerEvent:Connect(function(player: Player, op: any)
		if op == "read" and self.loaded[player.UserId] then
			self:read(player.UserId)
			player:SetAttribute("BookSeen", self.recs[player.UserId].seen)
			soon(player.UserId)
		end
	end)

	local function join(player: Player)
		task.spawn(function()
			-- (A failed read is tried again: nothing is paid until one works.)
			for _ = 1, 5 do
				if self:load(player.UserId) then
					break
				end
				task.wait(10)
				if not player.Parent then
					return
				end
			end
			if player.Parent and self.loaded[player.UserId] then
				show(player)
			end
		end)
	end
	Players.PlayerAdded:Connect(join)
	for _, p in Players:GetPlayers() do
		join(p)
	end
	local writing = 0
	Players.PlayerRemoving:Connect(function(player: Player)
		local id = player.UserId
		if dirty[id] then
			dirty[id] = nil
			writing += 1
			pcall(self.write, self, id)
			writing -= 1
		end
		self:leave(id)
	end)
	game:BindToClose(function()
		for id in dirty do
			dirty[id] = nil
			writing += 1
			task.spawn(function()
				pcall(self.write, self, id)
				writing -= 1
			end)
		end
		local waited = 0
		while writing > 0 and waited < 25 do
			waited += task.wait(0.2)
		end
	end)

	-- The places the book has pages for, by Places id.
	local placeIds = {}
	for _, p in Book.PAGES do
		if p.how.kind == "place" then
			table.insert(placeIds, p.how.key)
		end
	end

	local function factsOf(player: Player): any
		local found = {}
		local raw = player:GetAttribute("FoundPlaces")
		if type(raw) == "string" then
			local okJ, list = pcall(HttpService.JSONDecode, HttpService, raw)
			if okJ and type(list) == "table" then
				for _, id in list do
					if type(id) == "string" then
						found[id] = true
					end
				end
			end
		end
		return {
			places = found,
			quests = mods.sideQuests(player:GetAttribute("SideQuests")),
			keys = mods.keys(player:GetAttribute("GoldenKeys")),
			ranks = mods.ranks(player.UserId) or {},
		}
	end

	task.spawn(function()
		while true do
			task.wait(ExplorerBook.EVERY)
			for _, player in Players:GetPlayers() do
				local uid = player.UserId
				if self.loaded[uid] then
					-- (One player's failure mustn't stop the others, or this loop, for good.)
					local okTick, err = pcall(function()
						local char = player.Character
						local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
						if root then
							local at = root.Position
							for _, id in placeIds do
								if not self.recs[uid].places[id] and Places.inside(id, at.X, at.Z) then
									self:visit(uid, id)
								end
							end
						end
						local got = self:check(uid, factsOf(player))
						if got and got.quiet then
							soon(uid)
							show(player)
						elseif got then
							soon(uid)
							show(player)
							notes += 1
							player:SetAttribute("BookNote", HttpService:JSONEncode({ n = notes, pages = got.pages, coins = got.coins, gems = got.gems, prizes = got.prizes }))
						end
					end)
					if not okTick then
						warn("[Cartopia] ExplorerBook check:", err)
					end
				end
			end
		end
	end)
	return self
end

return ExplorerBook
