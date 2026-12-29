--!strict
-- Players' homes (shared/Homes): renting, buying and furnishing a Shop Loft, City Apartment or Sky
-- Penthouse in Velora City's and Downtown Highvale's home towers (shared/HomeTowers).
--
-- Homes are per server: your home and its furniture go with you, and in each server you get a flat
-- of your tier, the one you had last time if it's free here, else the next free one. Who lives
-- where is shown to everyone through ReplicatedStorage.HomesLive (one StringValue per player at
-- home: attributes Flat, Tier, Door, Name; Value: the flat's layout as JSON) so every client can
-- draw their flat, furniture and all, and see them in it through the glass (client/HomeView).
--
-- The home state is saved inside the record's boosts table (server/Saves writes it whole with the
-- town), under "home": no change to how towns load or lock.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Homes = require(Shared:WaitForChild("Homes")) :: any
local HomeTowers = require(Shared:WaitForChild("HomeTowers")) :: any
local HomeStreet = require(Shared:WaitForChild("HomeStreet")) :: any
local HomeWalls = require(Shared:WaitForChild("HomeWalls")) :: any
local Mine = require(Shared:WaitForChild("Mine")) :: any
local Rush = require(Shared:WaitForChild("GemRush")) :: any
local Eruption = require(Shared:WaitForChild("Eruption")) :: any

local HomesServer = {}
HomesServer.__index = HomesServer

export type Deps = {
	towns: any,
	store: any,
	remotes: Instance,
	push: (Player) -> (),
	save: (Player) -> (),
	unseat: ((Player) -> ())?,
	now: (() -> number)?,
}

local function commas(n: number): string
	local s = tostring(math.floor(n))
	while true do
		local k
		s, k = string.gsub(s, "^(-?%d+)(%d%d%d)", "%1,%2")
		if k == 0 then
			break
		end
	end
	return s
end

function HomesServer.new(deps: Deps)
	local self = setmetatable({
		deps = deps,
		states = {} :: { [number]: any },
		raw = {} :: { [number]: any },
		flatOf = {} :: { [number]: string },
		taken = {} :: { [string]: number },
		soon = {} :: { [number]: boolean },
		-- Knocks at a neighbour's door, "<knocker>><owner>" -> when; let-in guests, owner -> who -> till.
		knocks = {} :: { [string]: number },
		guests = {} :: { [number]: { [number]: number } },
		towers = nil :: any,
		live = nil :: Folder?,
		now = deps.now or os.time,
	}, HomesServer)
	return self
end

function HomesServer.list(self: any): any
	if not self.towers then
		local Metro = require(Shared:WaitForChild("Metro")) :: any
		local Downtown = require(Shared:WaitForChild("Downtown")) :: any
		local Landscape = require(Shared:WaitForChild("Landscape")) :: any
		self.towers = HomeTowers.list(Metro, Downtown, Landscape)
	end
	return self.towers
end

-- ---- Saving -------------------------------------------------------------------------------------

-- Their saved home (the "home" key of the record's boosts table), at join.
function HomesServer.load(self: any, userId: number, saved: any)
	self.raw[userId] = saved
	local s = Homes.load(saved)
	-- (Layouts just stretched to a bigger room: off its new walls and doorways.)
	for tid in s.stretched or {} do
		local t = Homes.TIERS[tid]
		if t and not Homes.TOP[tid] and s.layouts[tid] then
			s.layouts[tid] = Homes.settle(HomeTowers.plan({ tier = tid, w = t.w, d = t.d } :: any, nil), s.layouts[tid])
		end
	end
	s.stretched = nil
	self.states[userId] = s
end

-- The parts of the saved homes this version knows (Saves.carry). A home or a piece of furniture from
-- a newer version isn't in the loaded state, so by its id it's kept as it was saved. Whatever
-- toSave starts writing goes in here too.
local function isTier(id: any): boolean
	return Homes.TIERS[id] ~= nil
end
HomesServer.KNOWS = {
	tier = true,
	rent = true,
	door = true,
	owned = isTier,
	pref = isTier,
	layouts = isTier,
	starter = isTier,
	looks = isTier,
	sized = isTier,
	items = function(id: any): boolean
		return Homes.item(id) ~= nil
	end,
}

local function newerRent(raw: any): any
	local rent = type(raw) == "table" and raw.rent
	return if type(rent) == "table" and not isTier(rent.tier) then rent else nil
end

-- What to write with the save (the loaded state, or what was loaded if nothing's open).
function HomesServer.toSave(self: any, userId: number): any
	local s = self.states[userId]
	if not s then
		return self.raw[userId]
	end
	return {
		tier = s.tier,
		owned = s.owned,
		-- (Paid rent on a home only a newer version has is kept.)
		rent = s.rent or newerRent(self.raw[userId]),
		pref = s.pref,
		items = s.items,
		layouts = s.layouts,
		starter = s.starter,
		door = s.door,
		looks = s.looks,
		-- (Which room size each layout is laid out for: shared/Homes.OLD_SIZES.)
		sized = (function()
			local out = {}
			for tid in s.layouts do
				local t = Homes.TIERS[tid]
				if t then
					out[tid] = t.w
				end
			end
			return out
		end)(),
	}
end

function HomesServer.forget(self: any, userId: number)
	self:vacate(userId)
	self.states[userId] = nil
	self.raw[userId] = nil
	self.guests[userId] = nil
end

-- ---- Which flat ---------------------------------------------------------------------------------

function HomesServer.vacate(self: any, userId: number)
	local id = self.flatOf[userId]
	if id then
		self.taken[id] = nil
		self.flatOf[userId] = nil
	end
	local live = self.live
	local v = live and live:FindFirstChild(tostring(userId))
	if v then
		v:Destroy()
	end
end

-- A free flat of their tier: their last one, else one in the same tower, else the first free.
-- Which flat of a tier they'd get in this server, without taking it: the one they're in, their
-- last flat of the tier if free, another free one in that tower, else the first free one.
-- Every flat of a tier, as { id, key (its tower's, nil over a shop) }: the towers' first, then the
-- flats over shops (shared/HomeStreet).
function HomesServer.candidates(self: any, tier: string): { { id: string, key: number? } }
	local out = {}
	for _, e in HomeTowers.flats(self:list(), tier) do
		table.insert(out, { id = e.flat.id, key = e.tower.key })
	end
	for _, e in HomeStreet.flats(tier) do
		table.insert(out, { id = e.id })
	end
	return out
end

-- A flat id's tier (tower or street), or nil.
local function tierOf(self: any, id: string): string?
	local e = HomeStreet.find(id)
	if e then
		return e.tier
	end
	local _, f = HomeTowers.find(self:list(), id)
	return f and f.homes or nil
end

-- Which flat of a tier they'd get in this server, without taking it: the one they're in, their
-- last flat of the tier if free, the nearest free one in that tower (same floor first), else the
-- first free one.
function HomesServer.choose(self: any, userId: number, tier: string): string?
	local s = self.states[userId]
	local cur = self.flatOf[userId]
	if cur and tierOf(self, cur) == tier then
		return cur
	end
	local list = self:candidates(tier)
	local pref = s and s.pref[tier]
	if pref and not self.taken[pref] then
		for _, e in list do
			if e.id == pref then
				return pref
			end
		end
	end
	if pref then
		-- Taken (someone with the same home got here first): the nearest free flat with the same
		-- plan, on that floor if one's free, else the nearest floor of that tower.
		local key, label = string.match(pref, "^(%-?%d+):([^:]+):")
		local tower = tonumber(key or "")
		if tower then
			local at = nil
			for i, e in list do
				if e.id == pref then
					at = i
				end
			end
			local best, bestCost = nil, math.huge
			for i, e in list do
				if e.key == tower and not self.taken[e.id] then
					local sameFloor = string.match(e.id, "^%-?%d+:([^:]+):") == label
					local cost = (if sameFloor then 0 else 1e6) + (if at then math.abs(i - at) else i)
					if cost < bestCost then
						best, bestCost = e.id, cost
					end
				end
			end
			if best then
				return best
			end
		end
	end
	for _, e in list do
		if not self.taken[e.id] then
			return e.id
		end
	end
	return nil
end

-- What area a flat id is in (shared/Homes.AREAS), for its price.
function HomesServer.areaOf(self: any, id: string?): string?
	if not id then
		return nil
	end
	local e = HomeStreet.find(id)
	if e then
		return e.area
	end
	local t = HomeTowers.find(self:list(), id)
	return t and t.area or nil
end

function HomesServer.assign(self: any, userId: number, tier: string): string?
	local s = self.states[userId]
	local cur = self.flatOf[userId]
	local pick = self:choose(userId, tier)
	if pick and pick == cur then
		return cur
	end
	self:vacate(userId)
	if pick then
		self.taken[pick] = userId
		self.flatOf[userId] = pick
		if s then
			s.pref[tier] = pick
		end
	end
	return pick
end

-- Puts what everyone needs to draw their flat in HomesLive (or takes it away when they've no home).
function HomesServer.show(self: any, player: Player)
	local userId = player.UserId
	local s = self.states[userId]
	local now = self.now()
	local tier = s and Homes.live(s, now)
	if not tier then
		self:vacate(userId)
		player:SetAttribute("HomeFlat", nil)
		self:title(player)
		return
	end
	s.tier = tier
	local id = self:assign(userId, tier)
	if not id then
		player:SetAttribute("HomeFlat", nil)
		return
	end
	local live = self.live :: Folder
	local v = live:FindFirstChild(tostring(userId)) :: StringValue?
	if not v then
		local nv = Instance.new("StringValue")
		nv.Name = tostring(userId)
		nv.Parent = live
		v = nv
	end
	local value = v :: StringValue
	value:SetAttribute("Flat", id)
	value:SetAttribute("Tier", tier)
	value:SetAttribute("Door", s.door)
	local look = s.looks[tier]
	value:SetAttribute("Look", if look then `{look.w},{look.f}` else nil)
	value:SetAttribute("Name", player.DisplayName)
	value:SetAttribute("Guests", self:guestList(userId))
	value.Value = HttpService:JSONEncode(s.layouts[tier] or {})
	player:SetAttribute("HomeFlat", id)
	self:title(player)
end

-- Who they've let in at their door (by knocking) and may still walk in: "id,id" or nil.
HomesServer.KNOCK_GAP = 15 -- seconds between one player's knocks at the same door
HomesServer.KNOCK_OPEN = 120 -- seconds a knock can still be answered with LET IN
HomesServer.GUEST_TIME = 600 -- seconds a let-in guest may come and go
function HomesServer.guestList(self: any, owner: number): string?
	local now = self.now()
	local ids = {}
	for id, till in self.guests[owner] or {} do
		if till > now then
			table.insert(ids, tostring(id))
		end
	end
	table.sort(ids)
	return if #ids > 0 then table.concat(ids, ",") else nil
end

-- The title over their head ("Homeowner", or "Penthouse Club").
function HomesServer.title(self: any, player: Player)
	local s = self.states[player.UserId]
	local text = s and Homes.title(s)
	player:SetAttribute("HomeTitle", text)
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	if not head then
		return
	end
	local gui = head:FindFirstChild("HomeTitle") :: BillboardGui?
	if not text then
		if gui then
			gui:Destroy()
		end
		return
	end
	if not gui then
		local g = Instance.new("BillboardGui")
		g.Name = "HomeTitle"
		g.LightInfluence = 0
		g.AlwaysOnTop = false
		local label = Instance.new("TextLabel")
		label.Name = "Label"
		label.Text = ""
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.Font = Enum.Font.LuckiestGuy
		label.TextScaled = true
		label.TextStrokeTransparency = 0
		label.Parent = g
		g.Parent = head
		gui = g
	end
	local label = (gui :: BillboardGui):FindFirstChild("Label") :: TextLabel
	local pent = text == Homes.TIERS.penthouse.title
	label.Text = (if pent then "🏙️ " else "🏠 ") .. text
	label.TextColor3 = Color3.fromHex(if pent then "#b388ff" else "#80deea")
	label.TextStrokeColor3 = Color3.fromHex(if pent then "#311b92" else "#004d40")
	pcall(function()
		local HeadTitles = require(Shared:WaitForChild("HeadTitles")) :: any
		HeadTitles.stack(head)
	end)
end

-- ---- What the menu shows ------------------------------------------------------------------------

-- What they've earned to hang at home (never sold): the ride photo, once they're out of Canary Deep,
-- the gold canary, once they've had a Gold in its Gem Rush, and the Bottled Ember, for one in the Lava Run.
function HomesServer.earn(self: any, player: Player)
	local s = self.states[player.UserId]
	if s and not s.items["ride-photo"] and Mine.decode(player:GetAttribute("CanaryDeep") :: string?).out then
		s.items["ride-photo"] = 1
	end
	if s and not s.items["gold-canary"] and Rush.decode(player:GetAttribute(Rush.ATTR), 0).gold then
		s.items["gold-canary"] = 1
	end
	if s and not s.items["bottled-ember"] and Eruption.decode(player:GetAttribute(Eruption.ATTR), 0).gold then
		s.items["bottled-ember"] = 1
	end
end

function HomesServer.view(self: any, userId: number): any
	local s = self.states[userId]
	if not s then
		return nil
	end
	local now = self.now()
	local tier = Homes.live(s, now)
	local spare = {}
	for id in s.items do
		spare[id] = Homes.spare(s, id, tier)
	end
	-- Where each tier's flat would be for them here, and its prices.
	local offers = {}
	for _, id in Homes.ORDER do
		local area = self:areaOf(self:choose(userId, id))
		local rent, buy = Homes.priceOf(id, area)
		offers[id] = { area = area, rent = rent, buy = buy }
	end
	return {
		tier = tier,
		offers = offers,
		owned = s.owned,
		rent = if s.rent then { tier = s.rent.tier, left = math.max(0, s.rent.untilT - now) } else nil,
		items = s.items,
		spare = spare,
		layout = if tier then s.layouts[tier] or {} else {},
		flat = self.flatOf[userId],
		door = s.door,
		look = if tier then s.looks[tier] else nil,
	}
end

-- ---- Ops ----------------------------------------------------------------------------------------

local function purse(s: any): any
	return { coins = s.coins or 0, gems = s.bucks or 0, level = s.level or 1 }
end

-- Pays `paid` out of their town in one turn (with a toast); false and why when they can't.
function HomesServer.pay(self: any, player: Player, check: (any) -> (any, string?), toast: string?): (boolean, string?)
	local store = self.deps.store
	local ok, why = self.deps.towns:_with(player.UserId, function(s)
		local paid, whyNot = check(purse(s))
		if not paid then
			return false, whyNot
		end
		store.useGame.setState({ coins = (s.coins or 0) - paid.coins, bucks = (s.bucks or 0) - paid.gems })
		if toast then
			s.toast(toast)
		end
		return true, nil
	end)
	return ok == true, why
end

-- The flat they're in now and its plan (for placing furniture).
function HomesServer.plan(self: any, userId: number): any
	local id = self.flatOf[userId]
	if not id then
		return nil
	end
	local e = HomeStreet.find(id)
	if e then
		return HomeWalls.on(HomeTowers.plan(e.flat, nil), e.flat, { f = e.f })
	end
	local _, f, flat = HomeTowers.find(self:list(), id)
	if not flat then
		return nil
	end
	local st = HomeTowers.storey(f)
	return HomeWalls.on(HomeTowers.plan(flat, st), flat, st)
end

function HomesServer.handle(self: any, player: Player, op: any, a: any, b: any): (any, string?)
	local userId = player.UserId
	local s = self.states[userId]
	if not s or not self.deps.towns:isOpen(userId) then
		return nil, "Still loading"
	end
	self:earn(player)
	local now = self.now()
	local changed = false
	local result: any = true
	if op == "state" then
		return self:view(userId), nil
	elseif op == "leaveCar" then
		if self.deps.unseat then
			self.deps.unseat(player)
		end
		return true, nil
	elseif op == "rent" and type(a) == "string" and Homes.TIERS[a] then
		local t = Homes.TIERS[a]
		local area = self:areaOf(self:choose(userId, a))
		local rent = Homes.priceOf(a, area)
		local ok, why = self:pay(player, function(p)
			return Homes.rentCost(s, a, p, now, area)
		end, `🏠 {t.name} rented for {Homes.RENT_DAYS} days: -💰 {commas(rent)}`)
		if not ok then
			return nil, why
		end
		Homes.rent(s, a, now)
		changed = true
	elseif op == "buy" and type(a) == "string" and Homes.TIERS[a] and (b == "coins" or b == "gems") then
		local t = Homes.TIERS[a]
		local area = self:areaOf(self:choose(userId, a))
		local _, buy = Homes.priceOf(a, area)
		local cost = if b == "gems" then `💎 {commas(t.gems or 0)}` else `💰 {commas(buy)}`
		local ok, why = self:pay(player, function(p)
			return Homes.buyCost(s, a, b, p, area)
		end, `🔑 {t.name} is yours for good: -{cost}`)
		if not ok then
			return nil, why
		end
		Homes.buy(s, a)
		changed = true
	elseif op == "here" and type(a) == "string" and Homes.TIERS[a] and (type(b) == "number" or type(b) == "string") then
		-- From a buy ring (client/HomeRings): at a home tower's door their flat of this tier goes in
		-- that tower if one's free; over a shop (b: that flat's id) it's that very flat. Either way
		-- they move there now if they live in this tier somewhere else.
		local cur = self.flatOf[userId]
		local pick: string? = nil
		if type(b) == "string" then
			-- (A flat id: over a shop, or a tower flat's FOR RENT door, client/HomeView.)
			local e = HomeStreet.find(b)
			local tierOfB = if e then e.tier else tierOf(self, b)
			if tierOfB ~= a then
				return nil, "unknown"
			end
			if b == cur then
				return self:view(userId), nil
			end
			if self.taken[b] then
				return nil, "Someone in this server lives here: try another"
			end
			pick = b
		else
			for _, e in HomeTowers.flats(self:list(), a) do
				if e.tower.key == b then
					if e.flat.id == cur then
						return self:view(userId), nil
					end
					if not self.taken[e.flat.id] then
						pick = e.flat.id
						break
					end
				end
			end
		end
		if not pick then
			return nil, "Every flat of that kind here is taken: try another tower"
		end
		s.pref[a] = pick
		if s.tier == a and Homes.live(s, now) == a then
			self:vacate(userId)
			self:show(player)
		end
		changed = true
	elseif op == "moveIn" and type(a) == "string" and Homes.TIERS[a] then
		local ok, why = Homes.moveTo(s, a, now)
		if not ok then
			return nil, why
		end
		changed = true
	elseif op == "buyItem" and type(a) == "string" then
		local it = Homes.item(a)
		if not it then
			return nil, "unknown"
		end
		local needs = Homes.itemNeeds(a, Homes.live(s, now))
		if needs then
			return nil, needs
		end
		local cost = if it.gems then `💎 {it.gems}` else `💰 {commas(it.coins or 0)}`
		local ok, why = self:pay(player, function(p)
			return Homes.buyItemCost(a, p)
		end, `🛋️ {it.name} bought: -{cost}`)
		if not ok then
			return nil, why
		end
		s.items[a] = math.min((s.items[a] or 0) + 1, 999)
		changed = true
	elseif op == "sell" and type(a) == "string" then
		local it = Homes.item(a)
		if not it or (s.items[a] or 0) < 1 then
			return nil, "You don't have one"
		end
		if it.earn then
			return nil, "That one's a keepsake: it can't be sold"
		end
		local tier = Homes.live(s, now)
		if Homes.spare(s, a, tier) < 1 then
			return nil, "Put it away first"
		end
		local back = Homes.sellValue(a)
		-- Paid first; the item only goes once the coins are theirs.
		local paid = self.deps.towns:_with(userId, function(st)
			self.deps.store.useGame.setState({ coins = (st.coins or 0) + back.coins, bucks = (st.bucks or 0) + back.gems })
			st.toast(`🛋️ {it.name} sold: +{if back.gems > 0 then `💎 {back.gems}` else `💰 {commas(back.coins)}`}`)
			return true
		end)
		if paid ~= true then
			return nil, "Try again"
		end
		s.items[a] -= 1
		if s.items[a] <= 0 then
			s.items[a] = nil
		end
		Homes.trim(s)
		changed = true
	elseif op == "place" or op == "move" or op == "paint" or op == "store" then
		-- Furniture in the home they live in now.
		local tier = Homes.live(s, now)
		if not tier then
			return nil, "No home"
		end
		local plan = self:plan(userId)
		if not plan then
			return nil, "No home"
		end
		s.layouts[tier] = s.layouts[tier] or {}
		local list = s.layouts[tier]
		if op == "place" then
			if type(b) ~= "table" or type(a) ~= "string" then
				return nil, "bad"
			end
			local it = Homes.item(a)
			local x, z, r = tonumber(b.x), tonumber(b.z), tonumber(b.r)
			if not it or not x or not z or not r then
				return nil, "bad"
			end
			local needs = Homes.itemNeeds(a, tier)
			if needs then
				return nil, needs
			end
			if Homes.spare(s, a, tier) < 1 then
				return nil, "Buy one first"
			end
			if #list >= Homes.TIERS[tier].items then
				return nil, `Room for {Homes.TIERS[tier].items} things here`
			end
			r = math.floor(r) % 4
			local fits, why = Homes.fits(plan, list, it, x, z, r)
			if not fits then
				return nil, why
			end
			local c = math.clamp(math.floor(tonumber(b.c) or 1), 1, #Homes.PAINT)
			table.insert(list, { i = a, x = x, z = z, r = r, c = c })
			result = #list
		else
			local k = tonumber(a)
			local p = k and list[math.floor(k)]
			if not p then
				return nil, "Not there"
			end
			k = math.floor(k :: number)
			if op == "move" then
				if type(b) ~= "table" then
					return nil, "bad"
				end
				local x, z, r = tonumber(b.x), tonumber(b.z), tonumber(b.r)
				local it = Homes.item(p.i)
				if not it or not x or not z or not r then
					return nil, "bad"
				end
				r = math.floor(r) % 4
				local fits, why = Homes.fits(plan, list, it, x, z, r, k)
				if not fits then
					return nil, why
				end
				p.x, p.z, p.r = x, z, r
			elseif op == "paint" then
				local c = tonumber(b)
				if not c then
					return nil, "bad"
				end
				p.c = math.clamp(math.floor(c), 1, #Homes.PAINT)
			else
				table.remove(list, k)
			end
		end
		changed = true
	elseif op == "look" and (a == "w" or a == "f") and type(b) == "number" then
		-- The room's walls or floor (free; finer looks open with dearer homes).
		local tier = Homes.live(s, now)
		if not tier then
			return nil, "No home"
		end
		local n = math.floor(b)
		local list = if a == "w" then Homes.WALLS else Homes.FLOORS
		local needs = Homes.lookNeeds(list[n], tier)
		if needs then
			return nil, needs
		end
		local l = s.looks[tier] or { w = 1, f = 1 }
		l[a] = n
		s.looks[tier] = l
		changed = true
	elseif op == "knock" and type(a) == "string" and #a < 64 then
		-- At a neighbour's shut door (client/HomeView): they hear it wherever they are and can let
		-- you in (client/Knocks).
		local owner = self.taken[a]
		local them = owner and owner ~= userId and Players:GetPlayerByUserId(owner)
		if not them then
			return nil, "Nobody's home"
		end
		local key = `{userId}>{owner}`
		if (self.knocks[key] or -math.huge) > now - HomesServer.KNOCK_GAP then
			return nil, "You just knocked: give them a moment"
		end
		self.knocks[key] = now
		them:SetAttribute("Knock", `{userId}|{now}|{player.DisplayName}`)
		return self:view(userId), nil
	elseif op == "letIn" and type(a) == "number" then
		-- The owner answering a knock: that player may walk in for a while.
		local at = self.knocks[`{a}>{userId}`]
		if not at or at < now - HomesServer.KNOCK_OPEN then
			return nil, "That knock was a while ago"
		end
		self.knocks[`{a}>{userId}`] = nil
		local g = self.guests[userId] or {}
		g[a] = now + HomesServer.GUEST_TIME
		self.guests[userId] = g
		local guest = Players:GetPlayerByUserId(a)
		if guest then
			guest:SetAttribute("LetIn", `{userId}|{now}|{player.DisplayName}`)
		end
		task.delay(HomesServer.GUEST_TIME + 1, function()
			if player.Parent and self.flatOf[userId] then
				self:show(player)
			end
		end)
		changed = true
	elseif op == "door" and (a == "open" or a == "friends" or a == "locked") then
		s.door = a
		changed = true
	else
		return nil, "unknown"
	end
	if changed then
		self:show(player)
		self.deps.push(player)
		if op == "rent" or op == "buy" or op == "buyItem" or op == "sell" or op == "moveIn" then
			-- Coins or gems changed hands: written now.
			task.spawn(self.deps.save, player)
		else
			self:saveSoon(player)
		end
	end
	if result == true then
		return self:view(userId), nil
	end
	return { index = result, view = self:view(userId) }, nil
end

-- Furnishing is many small moves: one write a little later for all of them (the DataStore takes
-- only so many writes a minute), not one per move. Leaving or the autosave writes it too.
HomesServer.SAVE_AFTER = 20
function HomesServer.saveSoon(self: any, player: Player)
	local userId = player.UserId
	if self.soon[userId] then
		return
	end
	self.soon[userId] = true
	task.delay(HomesServer.SAVE_AFTER, function()
		self.soon[userId] = nil
		if player.Parent and self.states[userId] then
			self.deps.save(player)
		end
	end)
end

-- ---- Start --------------------------------------------------------------------------------------

function HomesServer.start(self: any)
	local live = Instance.new("Folder")
	live.Name = "HomesLive"
	live.Parent = ReplicatedStorage
	self.live = live
	local remote = Instance.new("RemoteFunction")
	remote.Name = "Homes"
	remote.Parent = self.deps.remotes
	-- At most a few asks a second each (a held key or a script can't flood it).
	local calls: { [Player]: { at: number, n: number } } = {}
	Players.PlayerRemoving:Connect(function(p)
		calls[p] = nil
	end)
	remote.OnServerInvoke = function(player: Player, op: any, a: any, b: any)
		local t = os.clock()
		local c = calls[player]
		if not c or t - c.at > 1 then
			c = { at = t, n = 0 }
			calls[player] = c
		end
		c.n += 1
		if c.n > 8 then
			return nil, "Slow down"
		end
		local ok, res, why = pcall(self.handle, self, player, op, a, b)
		if not ok then
			warn(`[Cartopia] homes {op}: {res}`)
			return nil, "Try again"
		end
		return res, why
	end
	-- Titles back on after a respawn; rent running out while they're here.
	local function hook(player: Player)
		player.CharacterAdded:Connect(function()
			task.wait(1)
			self:title(player)
		end)
	end
	for _, p in Players:GetPlayers() do
		hook(p)
	end
	Players.PlayerAdded:Connect(hook)
	task.spawn(function()
		while true do
			task.wait(60)
			local now = self.now()
			for _, p in Players:GetPlayers() do
				local s = self.states[p.UserId]
				if s and self.flatOf[p.UserId] and not Homes.live(s, now) then
					self:show(p)
				end
			end
		end
	end)
end

-- Once their town is open: their home shown (if they have one).
function HomesServer.opened(self: any, player: Player)
	if self.states[player.UserId] then
		self:show(player)
	end
end

return HomesServer
