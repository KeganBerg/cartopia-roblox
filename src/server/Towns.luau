--!strict
-- Every player's town, run by the web game's own store (Shared.Game.store) on the server.
--
-- The store is one zustand-style singleton, and its actions only ever read and write that one state.
-- So each player keeps their own state table, and running an action swaps it in, calls the action,
-- and takes the new state back out. Actions never yield, so two players' turns can't interleave.
--
-- Clients only ask for actions on the ALLOWED list, with their arguments checked against a shape.
-- Results that come from somewhere the server doesn't run yet (races, crates, gem purchases)
-- stay off the list until the server works them out itself.

local Towns = {}
Towns.__index = Towns

-- The tutorial's rules, shared with the client (src/shared/Tutorial.luau): from ReplicatedStorage
-- in Roblox and the emulator, by path in the tests.
-- (Roblox's `game`, looked up so plain Luau's checker, which has no such global, passes it.)
local roblox: any = (getfenv(1) :: any).game
-- Roblox's warn, or print in plain Luau (the tests).
local warnOf: (...any) -> () = (getfenv(1) :: any).warn or print
local Tutorial = if roblox
	then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Tutorial")) :: any
	else (require :: any)("../shared/Tutorial")

-- The season recap (web game/recap.ts) and the season clock, the same two ways.
local function shared(name: string): any
	if roblox then
		return require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Game"):WaitForChild(name)) :: any
	end
	return (require :: any)(`../shared/Game/{name}`)
end
local recapRules: any = nil
local seasonData: any = nil
-- The store's JS shims (timers.later: the short delayed toasts an action asks for, run as it ends).
local js: any = shared("__js")
-- Delays up to this long (ms) run at the end of the action; longer ones (a toast fading after 3.5 s,
-- a highlight clearing after 6 s) never fire, as before.
Towns.LATER_MS = 1000

-- Argument shapes per client-callable action: "string", "number", "boolean", "string?" (string or
-- nil), "table", "table?", or a list of allowed strings.
local S, N, B = "string", "number", "boolean"
local ALLOWED: { [string]: { any } } = {
	-- Town building
	placeBuilding = { S, N, N, "number?" },
	moveBuilding = { S, N, N, "number?" },
	paintRoad = { N, N },
	bulldoze = { N, N },
	pickStored = { S },
	placeStored = { S, N, N, "number?" },
	mergeBlock = { S, N },
	splitBlock = { S },
	rotateBlock = { S },
	buyPlot = { N, N },
	renameTown = { S },
	setLights = { "table" },
	setCityTheme = { "string?" },
	setBuildingTint = { S, "string?" },
	-- Jobs and businesses
	tapBuilding = { S },
	collectAll = { "boolean?" },
	upgradeBuilding = { S },
	assignCar = { S, "string?" },
	autoAssign = {},
	refillFuel = {},
	-- Cars
	buyCar = { S, S },
	upgradeCar = { S, { "engine", "turbo", "tires", "weight" } },
	sellCar = { S },
	fixFlat = { S, B },
	serviceCar = { S, { "tires", "gas", "can" } },
	paintCar = { S, "table" },
	paintPanels = { S, "table" },
	setTrim = { S, "table" },
	modCar = { S, S, "boolean?" },
	skinCar = { S, "string?" },
	skinMod = { S, S, "string?" },
	skinTracks = { S, "string?" },
	hatCar = { S, "table?" },
	savePreset = { N, S },
	clearPreset = { N },
	applyPreset = { N, S },
	tutorialStyle = { S, S, S },
	setRaceCar = { S },
	toggleShowcase = { S },
	equipCallCard = { "string?" },
	pickFlair = { { "trail", "cheer" }, S },
	seeFlair = {},
	-- Rewards and shop
	claimGoal = { S },
	claimTask = { { "daily", "weekly" }, S },
	claimEndless = { N },
	claimChest = { { "daily", "weekly" } },
	claimTier = { N },
	claimSet = { S },
	claimRoad = {},
	buyDeal = { S },
	-- Rescue yard
	startSearch = { S },
	revealPin = { N },
	fixTruck = {},
	abandonSearch = {},
	towHome = {},
	restoreCar = { S },
	rushRestore = { "number?" },
	collectRestored = { S, "number?" },
	upgradeTruck = {},
	scrapCar = { S },
	-- Tutorial
	setTutorial = { N },
	skipTutorial = { N },
	-- The season recap card's button (Popups/Recap)
	closeRecap = {},
}
Towns.ALLOWED = ALLOWED

-- Actions that also need the town to be in the right state, checked on the server's own copy
-- before they run (state, Rusty's search in progress, the arguments) -> ok, why.
local GUARDS: { [string]: (any, any, { any }) -> (boolean, string?) } = {
	-- The tutorial moves one step on, and only once that step is done (ui/Tutorial.tsx).
	setTutorial = function(s, search, args)
		return Tutorial.canSet(s, search, args[1])
	end,
	skipTutorial = function(s, _, args)
		return Tutorial.canSkip(s, args[1])
	end,
	tutorialStyle = function(s)
		return Tutorial.canStyle(s)
	end,
	-- A Sparkplug Customs build ("cw:<n>") is never sold for coins: it's scrapped at the workshop,
	-- where its parts go back on the shelf (server/Workshop).
	sellCar = function(s, _, args)
		for _, c in s.cars or {} do
			if c.uid == args[1] and type(c.model) == "string" and string.sub(c.model, 1, 3) == "cw:" then
				return false, "a custom build"
			end
		end
		return true
	end,
}
Towns.GUARDS = GUARDS

local function argOk(want: any, v: any): boolean
	if type(want) == "table" then
		return table.find(want, v) ~= nil
	end
	local optional = string.sub(want, -1) == "?"
	if v == nil then
		return optional
	end
	local kind = if optional then string.sub(want, 1, -2) else want
	if kind == "number" then
		return type(v) == "number" and v == v and math.abs(v) ~= math.huge
	end
	if kind == "string" then
		return type(v) == "string" and #v <= 200
	end
	return type(v) == kind
end

-- Checks a client's request: a listed action, the right number of arguments, each the right kind.
function Towns.check(name: any, args: { any }, n: number): (boolean, string?)
	local shape = if type(name) == "string" then ALLOWED[name] else nil
	if not shape then
		return false, `not an action: {tostring(name)}`
	end
	if n > #shape then
		return false, `{name}: too many arguments`
	end
	for i, want in shape do
		if not argOk(want, args[i]) then
			return false, `{name}: bad argument {i}`
		end
	end
	return true
end

export type Towns = typeof(setmetatable(
	{} :: { store: any, saveOf: (any) -> any, base: any, now: () -> number, states: { [number]: any }, turns: { [number]: any }, sound: any, sounds: { [number]: { any } }, onLevelUp: ((any, number, number, number) -> ())?, onChange: ((number, any, any) -> ())?, opening: boolean?, turn: any, turnUser: number? },
	Towns
))

-- store: the required Shared.Game.store module. now: milliseconds since the epoch. sound: the
-- store's Shared.Game.lib_sound, to hear the sfx.* calls its actions make (optional).
function Towns.new(store: any, now: () -> number, sound: any?): Towns
	return setmetatable({
		sound = sound,
		-- The sounds each town's actions made since its last snapshot, as { name, args... }.
		sounds = {},
		store = store,
		saveOf = store.saveOf,
		-- The state as the store starts it, actions included: every town starts from a copy.
		base = store.useGame.getState(),
		now = now,
		states = {},
		turns = {},
	}, Towns)
end

-- The store's notes about the one town it thinks it runs (when the tank was last full, whether the
-- driver tip was shown), kept per player: shared, a neighbour's full tank reset everyone else's
-- refill clock every second, and only the first player on a server ever saw the tip.
function Towns._ownTurn(self: Towns, userId: number)
	local own = self.turns[userId]
	if own == nil then
		own = { fullAt = 0, driverTipShown = false }
		self.turns[userId] = own
	end
	self.store.turn = own
end

-- Swaps a player's state in, runs fn on it, and keeps whatever state the store ends up with.
--
-- fn must not yield (a DataStore call, task.wait): while it waits, another player's turn would
-- swap their own town into the one store, and this turn would carry on with, and keep, theirs (or
-- the blank starting town). Anything that waits goes through Towns.outside. A turn that yields
-- anyway and gets interrupted keeps the town as it was when the other turn came in, and fails
-- instead of keeping the wrong town.
function Towns._with(self: Towns, userId: number, fn: (any) -> ...any): ...any
	local game = self.store.useGame
	local state = assert(self.states[userId], "town not open")
	-- A turn already in progress here yielded without Towns.outside: keep its town as it is now.
	local stuck = self.turnUser
	if self.turn ~= nil and stuck ~= nil and self.states[stuck] ~= nil then
		self.states[stuck] = game.getState()
		state = self.states[userId]
		warnOf(`[Cartopia] a town turn for {stuck} yielded; {userId}'s turn came in during it`)
	end
	local token = {}
	self.turn, self.turnUser = token, userId
	game.setState(state, true)
	self:_ownTurn(userId)
	local sound = self.sound
	if sound then
		sound.heard = function(name: string, ...: any)
			local heard = self.sounds[userId] or {}
			self.sounds[userId] = heard
			-- A burst (Collect All over many lots) is still only a few sounds.
			if #heard < 8 then
				table.insert(heard, { name, ... })
			end
		end
	end
	local before = self.states[userId]
	local levelBefore = before.level
	-- Short timers the action starts (the flat-tire toast, "Rusty's is open!") run once it's done,
	-- still inside this turn, so their toasts reach this player's town and no one else's.
	local later = {}
	local timers = js.timers
	local hookBefore = timers.later
	timers.later = function(cb: any, ms: number)
		if type(cb) == "function" and ms <= Towns.LATER_MS and #later < 16 then
			table.insert(later, cb)
		end
	end
	local result = table.pack(pcall(fn, game.getState()))
	timers.later = hookBefore
	if result[1] and self.turn == token then
		for _, cb in later do
			local ok, err = pcall(cb)
			if not ok then
				warnOf(`[Cartopia] a delayed town step for {userId} failed: {err}`)
			end
		end
	end
	if self.turn ~= token then
		-- Another turn came in while this one waited: the store holds some other town now.
		if self.turn == nil then
			game.setState(self.base, true)
		end
		if sound then
			sound.heard = nil
		end
		error(if result[1] then `town turn for {userId} interrupted (it yielded)` else result[2], 0)
	end
	-- A level gained by this action (not by loading a save): onLevelUp may add gifts (Generous).
	local onLevelUp = self.onLevelUp
	if onLevelUp and result[1] and not self.opening then
		local levelNow = game.getState().level
		if type(levelBefore) == "number" and type(levelNow) == "number" and levelNow > levelBefore then
			onLevelUp(game, levelBefore, levelNow, userId)
		end
	end
	if sound then
		sound.heard = nil
	end
	-- A town closed while this turn waited in Towns.outside stays closed.
	if self.states[userId] ~= nil then
		self.states[userId] = game.getState()
	end
	game.setState(self.base, true)
	self.turn, self.turnUser = nil, nil
	-- What changed (Lucky Roll gives potions for goal chests): after the town is put away, so it
	-- may open the town again itself. Not while a save is loading.
	local onChange = self.onChange
	if onChange and result[1] and not self.opening and self.states[userId] ~= nil and before ~= self.states[userId] then
		onChange(userId, before, self.states[userId])
	end
	if not result[1] then
		error(result[2], 0)
	end
	return table.unpack(result, 2, result.n)
end

-- Runs fn, which may yield (DataStores), from inside a turn: the town is put away while it waits,
-- so other players' turns (and this player's own) can run meanwhile, and taken back out, with
-- anything they changed, after. Outside a turn it just runs fn. Code after it must read the town
-- again (useGame.getState()), not keep using a state it read before.
function Towns.outside(self: Towns, fn: (...any) -> ...any, ...: any): ...any
	local token, userId = self.turn, self.turnUser
	if token == nil or userId == nil then
		return fn(...)
	end
	local game = self.store.useGame
	local sound = self.sound
	local heard = if sound then sound.heard else nil
	-- Other turns may run while this one waits: they set their own timers hook, and this one's comes back after.
	local hook = js.timers.later
	js.timers.later = nil
	self.states[userId] = game.getState()
	game.setState(self.base, true)
	self.turn, self.turnUser = nil, nil
	local result = table.pack(pcall(fn, ...))
	if self.turn ~= nil then
		-- Some other turn is in the store, waiting on something itself: this one can't go on.
		error(`town turn for {userId} interrupted (another turn yielded)`, 0)
	end
	local state = self.states[userId]
	if state == nil then
		error("town closed", 0)
	end
	game.setState(state, true)
	self:_ownTurn(userId)
	self.turn, self.turnUser = token, userId
	js.timers.later = hook
	if sound then
		sound.heard = heard
	end
	if not result[1] then
		error(result[2], 0)
	end
	return table.unpack(result, 2, result.n)
end

-- Opens a player's town from their save, or a new starter town when save is nil.
function Towns.open(self: Towns, userId: number, save: any?)
	self.states[userId] = self.base
	self.turns[userId] = nil
	self.opening = true
	local ok, err = pcall(self._with, self, userId, function(s)
		if save then
			s.loadSave(save)
			-- Towns played before the tutorial came to Roblox skip it, as old web saves do.
			if Tutorial.playedBefore(save) then
				self.store.useGame.setState({ tutorial = Tutorial.DONE })
			end
		end
		self.store.useGame.setState({ tutorial = Tutorial.DONE, level = 12 })
		for _, b in self.store.useGame.getState().buildings do
			if b.def == "pizza" then
				b.def = "arcade"
				break
			end
		end
		self.store.useGame.getState().tick(self.now())
	end)
	self.opening = false
	if not ok then
		-- Never leave the blank starting town open in its place: it would be shown and saved over
		-- the real one.
		self.states[userId] = nil
		error(err, 0)
	end
	self:recapCheck(userId)
end

-- The web's startRecapWatch, run by the server: keeps the snapshot from the start of the season
-- (seasonBase) current, and when a new season has begun, leaves the recap of the one that ended
-- on the town (recap) until the player closes its card. A town that never had a snapshot just
-- takes one: there's nothing to look back on yet.
function Towns.recapCheck(self: Towns, userId: number)
	recapRules = recapRules or shared("recap")
	seasonData = seasonData or shared("data")
	self:_with(userId, function(s)
		local n = seasonData.seasonNumber(self.now())
		local base = s.seasonBase
		if base and base.n >= n then
			return
		end
		local recap = if base then recapRules.buildRecap(base, s) else nil
		local patch: any = { seasonBase = recapRules.seasonSnapshot(s, n) }
		if recap then
			patch.recap = recap
		end
		self.store.useGame.setState(patch)
	end)
end

function Towns.close(self: Towns, userId: number)
	self.states[userId] = nil
	self.sounds[userId] = nil
	self.turns[userId] = nil
end

function Towns.isOpen(self: Towns, userId: number): boolean
	return self.states[userId] ~= nil
end

-- Moves the town's clock on: jobs finish, fuel refills, daily tasks roll over.
function Towns.tick(self: Towns, userId: number)
	self:_with(userId, function(s)
		s.tick(self.now())
	end)
	-- Seasons roll over at a set time, so a long session checks as it goes.
	self:recapCheck(userId)
end

-- Runs an action for a player (already checked with Towns.check). Brings the clock up to date
-- first, so a job that just finished can be collected. Returns the action's result.
function Towns.run(self: Towns, userId: number, name: string, ...: any): any
	local args = table.pack(...)
	return self:_with(userId, function(s)
		s.tick(self.now())
		local get = self.store.useGame.getState
		local guard = GUARDS[name]
		if guard then
			local st = get()
			local ok, why = guard(st, st.search, args)
			if not ok then
				error(`{name} refused: {why}`, 0)
			end
		end
		if name == "collectAll" then
			return self:_collectAll(get, args[1])
		end
		return get()[name](table.unpack(args, 1, args.n))
	end)
end

-- Collect All, saying what it couldn't do. On the web the Collect All button shows how many shops
-- were left waiting for fuel (collectAllSkips); here the server runs it, so it says so in a toast,
-- and when nothing at all could be done for lack of fuel it opens the fuel sheet (it was silent).
function Towns._collectAll(self: Towns, get: () -> any, force: any): any
	local store = self.store
	local skips = if store.collectAllSkips then store.collectAllSkips() else nil
	local before = get()
	local result = before.collectAll(force)
	local after = if store.collectAllSkips then store.collectAllSkips() else nil
	if after == nil or after == skips then
		return result
	end
	local s = get()
	local fuel, coins = after.fuel or 0, after.coins or 0
	if fuel > 0 then
		if s == before then
			s.showNeed("fuel", 0, nil)
			s = get()
		end
		s.toast(if fuel == 1 then "⛽ 1 shop is waiting for fuel" else `⛽ {fuel} shops are waiting for fuel`)
	end
	if coins > 0 then
		get().toast(if coins == 1 then "🛞 1 car needs coins to fix" else `🛞 {coins} cars need coins to fix`)
	end
	return result
end

-- What the player's client needs after a change: the save, the popup the action opened (panel,
-- with the building being upgraded) or the "you need more" note (need), and the toasts it showed.
-- Popups, notes and toasts are taken off the town once sent: the server never runs the timers or
-- close buttons that clear them on the web, and each should show once. search: Rusty's search in
-- progress, which isn't part of the save (leaving mid-search forfeits it, as on the web).
-- The web store's one-off news the game shows as pop-ups (level-up splash, prize cards). Each goes
-- out once, with the snapshot after it happened.
Towns.POPUPS = { "levelUp", "gpPrize", "campaignPrize", "tourPrize", "eventPrize", "paintPrize", "tunerPrize", "masteryPrize", "cupPrize", "bought" }

function Towns.snapshot(self: Towns, userId: number): { save: any, need: any, panel: any, upgrading: any, toasts: { string }, search: any, popups: { [string]: any }, sounds: { any } }
	local state = assert(self.states[userId], "town not open")
	-- The sounds the actions made (sfx.coin, sfx.buy...), for the client to play once.
	local sounds = self.sounds[userId] or {}
	self.sounds[userId] = nil
	local toasts = {}
	for _, t in state.toasts or {} do
		table.insert(toasts, t.text)
	end
	local need, panel, upgrading = state.need, state.panel, state.upgrading
	local popups = {}
	local news = false
	for _, k in Towns.POPUPS do
		if state[k] ~= nil then
			popups[k] = state[k]
			news = true
		end
	end
	if #toasts > 0 or need ~= nil or panel ~= nil or news then
		-- A copy without them (setState can't clear a field: nil keys don't exist in Luau tables).
		local next = table.clone(state)
		next.toasts = {}
		next.need = nil
		next.panel = nil
		next.panelBack = {}
		for k in popups do
			next[k] = nil
		end
		self.states[userId] = next
	end
	return { save = self.saveOf(self.states[userId]), need = need, panel = panel, upgrading = upgrading, toasts = toasts, search = state.search, popups = popups, sounds = sounds }
end

-- Every key this version's saves can hold (Saves.carry): each one saveOf reads from the town, whether
-- or not it ends up writing it, so a part that's empty right now still counts as known.
function Towns.knows(self: Towns): { [string]: any }
	local known: { [string]: any } = {}
	local base = self.base
	local out = self.saveOf(setmetatable({}, {
		__index = function(_, key)
			known[key] = true
			return base[key]
		end,
	}))
	for key in out do
		known[key] = true
	end
	return known
end

-- The save to write to the DataStore.
function Towns.save(self: Towns, userId: number): any
	local state = assert(self.states[userId], "town not open")
	return self.saveOf(state)
end

return Towns
