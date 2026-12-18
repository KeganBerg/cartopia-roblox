--!strict
-- Crates, opened on the server: the web game rolls a guest's crate in the browser with the store's
-- own openCrate (game/store.ts, game/crates.ts), so the server runs that same function inside the
-- player's town. The level, price and free-crate checks, the roll, the pity counter and the prize
-- all come from the web game's code; the client only gets back what was opened, for the reveal.
--
-- Crates bought with gems are paid random items, so a player whose Roblox rules restrict those
-- (PolicyService ArePaidRandomItemsRestricted, see shared/Policy and server/Policies) can't buy
-- them; coin crates and free crates still open. That check is here, before the store runs,
-- whatever the client's menu showed.

-- Gold and Diamond hold only prizes the Lucky Roll never gives, and never a duplicate
-- (shared/GemCrates, plugged into the web's crate code by shared/Generous).
local GemCrates = (if (getfenv(1) :: any).game
	then require((game :: any):GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("GemCrates"))
	else (require :: any)("../shared/GemCrates")) :: any
-- The Daily Spin's day's exact part and paint (shared/WheelPicks).
local WheelPicks = (if (getfenv(1) :: any).game
	then require((game :: any):GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("WheelPicks"))
	else (require :: any)("../shared/WheelPicks")) :: any

local Crates = {}
Crates.__index = Crates

-- Roblox's warn, or print where there is none (the plain-Luau tests).
Crates.log = (warn :: any) or print

-- The free source that asks for every free crate of a kind at once, and how many one ask opens
-- (ten, as many as the ×10 reveal shows; "Open all" again opens the next ten).
Crates.ALL = "*"
Crates.MAX_ALL = 10

export type Crates = typeof(setmetatable({} :: { towns: any, store: any, crates: any, canOpen: (number, string, boolean) -> boolean, cups: any? }, Crates))

-- `canOpen(userId, pay, free)` says whether the player's Roblox rules let them open a crate paid
-- for in `pay` ("coins" or "bucks"), or a free one; without it every open is allowed (as in the
-- tests of the opening itself).
function Crates.new(towns: any, store: any, crates: any, canOpen: ((number, string, boolean) -> boolean)?): Crates
	return setmetatable({
		towns = towns,
		store = store,
		crates = crates,
		canOpen = canOpen or function()
			return true
		end,
	}, Crates)
end

-- Opens `count` (1 or 10) of crate `id`, or the free crate `free` (a source in the town's
-- freeCrates). Returns the opens, or nil and why (the town's "you need" note says what's short).
function Crates.open(self: Crates, userId: number, id: any, free: any, count: any): (any, string?)
	-- The Daily Spin comes through the same remote: the spin itself is a crate open ("wheel").
	if id == "wheel" then
		return self:spin(userId)
	end
	if type(id) ~= "string" or not self.crates.crateDef(id) then
		return nil, "no such crate"
	end
	if free ~= nil and type(free) ~= "string" then
		return nil, "bad free crate"
	end
	-- Every free crate of this kind at once ("Open all"), or the next one.
	if free == Crates.ALL then
		return self:openFree(userId, id, Crates.MAX_ALL)
	end
	-- A free crate opens only the crate its source gives (game/cups.ts freeCrateOf): a cup or
	-- level-up gift can't be spent on a Diamond Crate.
	if free ~= nil and free ~= "" and self.cups and self.cups.freeCrateOf(free) ~= id then
		return nil, "bad free crate"
	end
	-- A free crate the menu still showed but that's gone (opened on another device, or the menu
	-- was behind): the player's next free crate of this kind opens instead, so a tap on "Free"
	-- never does nothing while one is waiting.
	if free ~= nil and free ~= "" and not self.towns:_with(userId, function(s: any): boolean
		return table.find(s.freeCrates or {}, free) ~= nil
	end) then
		return self:openFree(userId, id, 1)
	end
	-- The store only treats a non-empty source as free (and then charges nothing).
	if not self.canOpen(userId, self.crates.crateDef(id).pay, free ~= nil and free ~= "") then
		return nil, "paid crates restricted"
	end
	local n = if count == 10 and free == nil then 10 else 1
	return self.towns:_with(userId, function(s: any): (any, string?)
		s.tick(self.towns.now())
		-- A gem crate with every prize already won isn't sold; an x10 with fewer than ten prizes
		-- left opens (and charges for) only those.
		if GemCrates.is(id) and (free == nil or free == "") then
			local left = GemCrates.left(id, GemCrates.ownedOf(s))
			if left <= 0 then
				return nil, "crate complete"
			end
			n = math.min(n, left)
		end
		local opened: any = nil
		local needBefore = self.store.useGame.getState().need
		-- No await happens on this path (no server opener is plugged in), so the promise has
		-- settled by the time openCrate returns.
		local promise = self.store.openCrate(id, free, n)
		promise["then"](promise, function(_, value)
			opened = value
		end)
		if opened == nil then
			-- Short on coins, gems or level: the store's "you need" pop-up says so. Anything else
			-- must not fail silently (a player tapped Open and saw the crate only flicker): say
			-- why in the server log and let the client tell the player.
			if self.store.useGame.getState().need ~= needBefore then
				return nil, "not opened"
			end
			local st = self.store.useGame.getState()
			Crates.log(`[Cartopia] crate {id} x{n} for {userId} didn't open (free {tostring(free)}, level {st.level}, gems {st.bucks}, coins {st.coins})`)
			return nil, "crate failed"
		end
		return opened, nil
	end)
end

-- The free crates of crate `id` waiting in the town (their sources, oldest first).
function Crates.freeOf(self: Crates, s: any, id: string): { string }
	local out = {}
	for _, f in s.freeCrates or {} do
		if type(f) == "string" and f ~= "" and (self.cups == nil or self.cups.freeCrateOf(f) == id) then
			table.insert(out, f)
		end
	end
	return out
end

-- Opens up to `most` of the player's free crates of crate `id`, one by one with the web's own
-- openCrate (each its own roll, pity and prize, as if opened by hand). Returns the opens, or nil
-- and "no free crate" when none is waiting.
function Crates.openFree(self: Crates, userId: number, id: string, most: number): (any, string?)
	if not self.canOpen(userId, self.crates.crateDef(id).pay, true) then
		return nil, "paid crates restricted"
	end
	return self.towns:_with(userId, function(s: any): (any, string?)
		s.tick(self.towns.now())
		local sources = self:freeOf(s, id)
		if #sources == 0 then
			return nil, "no free crate"
		end
		local all = {}
		for i = 1, math.min(most, #sources) do
			local opened: any = nil
			local promise = self.store.openCrate(id, sources[i], 1)
			promise["then"](promise, function(_, value)
				opened = value
			end)
			if opened == nil then
				break
			end
			for _, o in opened do
				table.insert(all, o)
			end
		end
		if #all == 0 then
			return nil, "not opened"
		end
		return all, nil
	end)
end

-- Today's free spin of the Daily Spin wheel (ui/Wheel.tsx). The web rolls a signed-in player's
-- spin on its server (wheel_spin()) and a guest's in the browser with the store's own spinWheel and
-- rollWheel (game/wheel.ts, the same odds as the server's table); here the server runs that
-- spinWheel inside the player's town, with no online spinner plugged in, so the roll, the prize
-- and the once-a-day mark all come from the web game's code. Returns the spin { slice, open } for
-- the wheel to land on, or nil and why ("spun today").
function Crates.spin(self: Crates, userId: number): (any, string?)
	return self.towns:_with(userId, function(s: any): (any, string?)
		s.tick(self.towns.now())
		if s.lastDaily == self.store.today() then
			return nil, "spun today"
		end
		local got: any = nil
		-- The Part and Paint slices give the day's exact part and paint the wheel showed
		-- (shared/WheelPicks).
		WheelPicks.user = userId
		local ok, err = pcall(function()
			local promise = self.store.spinWheel()
			promise["then"](promise, function(_, value)
				got = value
			end)
		end)
		WheelPicks.user = nil
		if not ok then
			error(err, 0)
		end
		if got == nil then
			return nil, "not spun"
		end
		return got, nil
	end)
end

return Crates
