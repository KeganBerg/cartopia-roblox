-- Server entry point. The server owns the economy: every town runs on the server (Towns), saves
-- go to a DataStore with session locking (Saves), and clients only ask for changes through the
-- Cartopia.Act remote, which the server checks before running.
--
-- Remotes (in ReplicatedStorage.Cartopia):
--   Act    RemoteFunction  client -> server: (action, ...args) -> ok, result or error text
--   Town   RemoteEvent     server -> client: { save, need, panel, toasts } after every change
--   Race   RemoteFunction  client -> server: ("rivals" | "campaign" | "start" | "finish", ...)
--                          -> ok, result or error text (see Races); "kartStart" { kind, which }
--                          and "kartFinish" { place, time } for kart races (see Karts); "partyList",
--                          "partyOpen", "partyJoin" id, "partyLeave", "partyGo", "partyFinish" time
--                          for kart parties with the others in this server (see KartParty)
--   Kart   RemoteEvent     both ways, for a kart party: the client sends "ready" and its race's
--                          "snap" and "notes"; the server sends "party", "parties", "setup", "go",
--                          the others' "snap" and "notes", and the "verdict"
--   Crate  RemoteFunction  client -> server: (crate id, free source?, count) -> ok, the opens or why;
--                          ("wheel") spins the Daily Spin -> ok, the spin { slice, open } or why
--   Arcade RemoteFunction  client -> server: ("state" | "start" | "submit" | "board" | "prizes" |
--                          "claim", ...) -> ok, result or why (see Arcade)
--   Bank   RemoteFunction  client -> server: ("shop") -> the gem and car packs on sale, or
--                          ("buy", pack id) -> ok, or why not; opens Roblox's purchase prompt
--   Meshes RemoteFunction  client -> server: (car id) -> loads that car's mod meshes into
--                          ReplicatedStorage.MeshLibrary, answering once they're in
--   Social RemoteFunction  client -> server: ("players" | "visit" | "home" | "help" | "join", arg)
--                          -> ok, result or error text: playing together (see Social)
--   GetIn  RemoteFunction  client -> server: ("enter", car) | ("exit"): getting in any car on
--                          foot and out again (see GetIn)
--   Visitor RemoteFunction client -> server: ("next") | ("claim", id) | ("leave", id): town
--                          visitors, their prizes rolled here (see Visitors)
--   WebLink RemoteFunction client -> server: (code) -> ok, or why not: brings the player's web
--                          town over, earned progress only (see WebLink)
--   Trial  RemoteEvent     the downtown street race (server/Trials), and the Hub Grand
--                          Prix's races (server/HubEvents)
--   HubEvent RemoteEvent   the hub's hourly events: toasts, thrown snowballs, hits (HubEvents)
--   AdminRemote            only in the owner's own PlayerGui.CartopiaAdmin: the admin panel's
--                          testing tools, checked by user id on every call (see Admin)
--
-- Each player's town is drawn in Workspace.Towns (TownView) on its own lot, from the web game's
-- own models (Shared.Models), and redrawn whenever it changes.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local UserService = game:GetService("UserService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")
local TextChatService = game:GetService("TextChatService")
local TextService = game:GetService("TextService")

local Game = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game")
local Js = require(Game.__js)
-- Roblox-only boosts to the web game's odds and gifts (shared/Generous), before anything rolls.
local Generous = require(ReplicatedStorage.Shared:WaitForChild("Generous"))
Generous.apply()
-- Roblox-only town fuel rebalance (shared/TownFuel, Kegan 2026-12-23), before any town loads.
require(ReplicatedStorage.Shared:WaitForChild("TownFuel")).apply(require(Game.data), require(Game.store))
-- Town Ranks (shared/TownRanks, Kegan 2027-01-02): the shops' pay boost, the free land and the claim.
;(require(ReplicatedStorage.Shared:WaitForChild("TownRanks")) :: any).apply(require(Game.data), require(Game.store))
-- The Catacombs' Inferno town theme (shared/Inferno), added to the colour themes before any town loads.
-- (And the Neon one, free for everyone: shared/NeonTown.)
do
	local Shared = ReplicatedStorage.Shared;
	(require(Shared:WaitForChild("NeonTown")) :: any).add(require(Shared.Game.cityLook))
end
require(ReplicatedStorage.Shared:WaitForChild("Inferno"))
-- Sparkplug Customs builds (shared/CustomCars): data.carDef knows each "cw:<n>" car before any town loads.
-- (Not a local: this chunk is at Luau's 200-local limit.)
;(require(ReplicatedStorage.Shared:WaitForChild("CustomCars")) :: any).install(require(Game.data), require(ReplicatedStorage.Shared:WaitForChild("Models"):WaitForChild("Catalog")))
-- Each build's base car's front and back meshes load for everyone, and the build joins the model
-- library (the garage's and menus' pictures of it), replacing its old self after a refit.
;(require(ReplicatedStorage.Shared.CustomCars) :: any).onChange(function(model: string)
	local CC = require(ReplicatedStorage.Shared.CustomCars) :: any
	local W = require(ReplicatedStorage.Shared:WaitForChild("Workshop")) :: any
	local B = require(ReplicatedStorage.Shared.Models.Builder) :: any
	local b = CC.build(model)
	if not b then
		return
	end
	pcall(B.loadFor, W.base(b), 30)
	local lib = ReplicatedStorage:WaitForChild("ModelLibrary", 600)
	if not lib then
		return
	end
	for _, pair in { { "Cars", model }, { "Stripes", `stripe:{model}` } } do
		local folder = lib:FindFirstChild(pair[1])
		local m = folder and B.build(pair[2], if pair[1] == "Cars" then Color3.fromHex(b.color or W.COLORS[1]) else nil)
		if folder and m then
			local old = folder:FindFirstChild(model)
			m.Name = model
			m.Parent = folder
			if old then
				old:Destroy()
			end
		end
	end
end)

-- Millisecond clock, so day keys, seasons and events match the web game to the second.
local function now(): number
	return DateTime.now().UnixTimestampMillis
end
Js.setClock(now)
-- One season for everything on this server: the build's (shared/SeasonAlign).
require(ReplicatedStorage.Shared:WaitForChild("SeasonAlign")).align()

-- When this server started (os.clock), for the load times the owner sees (LoadInfo).
local BOOT = os.clock()
local Saves = require(script.Saves)
local Towns = require(script.Towns)
local TownView = require(script.TownView)
local Races = require(script.Races)
local Karts = require(script.Karts)
local KartParty = require(script.KartParty)
local Boards = require(script.Boards)
local Ghosts = require(script.Ghosts)
local Crates = require(script.Crates)
local Arcade = require(script.Arcade)
local Policies = require(script.Policies)
local Purchases = require(script.Purchases)
local Guard = require(script.Guard)
local Policy = require(ReplicatedStorage.Shared.Policy)
local Splash = require(script.Splash)
-- The loading screen's pictures are looked up first thing, before the rest of the server's modules
-- load: every joining player sees them (a fresh server showed a bare sky for its first seconds).
Splash.start()
local Social = require(script.Social)
local Leaders = require(script.Leaders)
local TopCars = require(script.TopCars)
local Meet = require(script.Meet)
local Ratings = require(script.Ratings)
local Mail = require(script.Mail)
local Duels = require(script.Duels)
local Invites = require(script.Invites)
local Crews = require(script.Crews)
local CrewGoals = require(script.CrewGoals)
local CrewBattles = require(script.CrewBattles)
local CrewParts = require(script.CrewParts)
local CrewNews = require(script.CrewNews)
local CrewChat = require(script.CrewChat)
local World = require(script.World)
local Landscape = require(script.Landscape)
local Stunts = require(script.Stunts)
local Trials = require(script.Trials)
local HubEvents = require(script.HubEvents)
local GoldenKeys = require(script.GoldenKeys)
local SideQuests = require(script.SideQuests)
local Soccer = require(script.Soccer)
local AwayTowns = require(script.AwayTowns)
local TownSquare = require(ReplicatedStorage.Shared.TownSquare)
local Drive = require(script.Drive)
local Sky = require(script.Sky)
local Prefs = require(script.Prefs)
local WebLink = require(script.WebLink)
local Builder = require(ReplicatedStorage.Shared.Models.Builder)
local GetIn = require(script.GetIn)
local Visitors = require(script.Visitors)
local Admin = require(script.Admin)
local Rave = require(script.Rave)
local LiveEvents = require(script.LiveEvents)
local Codes = require(script.Codes)
local Advent = require(script.Advent)
local LoginRewards = require(script.LoginRewards)
local Rolls = require(script.Rolls)
local BossClaims = require(script.BossClaims)
local Bosses = require(ReplicatedStorage.Shared.Bosses)
local Trades = require(script.Trades)
local IceCave = require(script.IceCave)
local Boosts = require(script.Boosts)
local BoostShop = require(ReplicatedStorage.Shared.BoostShop)
local GemShop = require(ReplicatedStorage.Shared.GemShop)
local QuestHooks = require(script.QuestHooks)
local WorldQuests = require(ReplicatedStorage.Shared:WaitForChild("WorldQuests")) :: any

local AUTOSAVE = 5 * 60 -- seconds; well inside Saves.LOCK_TTL
local TICK = 1 -- seconds between town clock ticks, as on the web

local towns = Towns.new(require(Game.store), now, require(Game.lib_sound))
local saves = Saves.new({
	store = DataStoreService:GetDataStore("Towns_v1"),
	job = if RunService:IsStudio() then Saves.STUDIO_JOB else game.JobId,
	now = os.time,
	-- What a newer server saved that this one doesn't know is kept (Saves.carry).
	knows = { save = towns:knows(), boosts = Boosts.KNOWS },
})
-- Race licences (shared/Licence): a car above the player's level can't be picked to race.
Towns.GUARDS.setRaceCar = function(s: any, _search: any, args: { any }): (boolean, string?)
	local Licence = require(ReplicatedStorage.Shared:WaitForChild("Licence")) :: any
	for _, c in s.cars or {} do
		if c.uid == args[1] and not Licence.ok(require(Game.data), c.model, s.level) then
			return false, `races from level {Licence.need(require(Game.data), c.model)}`
		end
	end
	return true
end
-- Robux boosts (2x Coins / 2x XP, server/Boosts): wraps the earning actions before any town opens.
local boosts = Boosts.new()
boosts:install(towns, require(Game.store), require(Game.data))
-- Players' homes (server/Homes): saved inside the boosts table (key "home"), made once save() exists.
local homes: any = nil
-- Every level up drops a free Street Crate at the Crate Depot (shared/Generous).
towns.onLevelUp = function(store: any, from: number, to: number)
	local gifts = Generous.levelGifts(from, to)
	if #gifts == 0 then
		return
	end
	local have = table.clone(store.getState().freeCrates or {})
	for _, g in gifts do
		if not table.find(have, g) then
			table.insert(have, g)
		end
	end
	store.setState({ freeCrates = have })
end
-- Everyone's ghost (their best time, or their best car for a par) and the taunts left for them.
local ghosts = Ghosts.new({
	ghosts = DataStoreService:GetDataStore("Ghosts_v1"),
	taunts = DataStoreService:GetDataStore("GhostTaunts_v1"),
}, os.time)
-- Each player's Roblox friends (the first 200), kept for a while: whose ghosts they can race.
local friendsOf: { [number]: { at: number, list: { any } } } = {}
local function friends(userId: number): { any }
	local known = friendsOf[userId]
	if known and os.clock() - known.at < 300 then
		return known.list
	end
	local list = {}
	pcall(function()
		local pages = Players:GetFriendsAsync(userId)
		for _ = 1, 2 do
			for _, f in pages:GetCurrentPage() do
				table.insert(list, { userId = f.Id, name = f.DisplayName })
			end
			if pages.IsFinished then
				break
			end
			pages:AdvanceToNextPageAsync()
		end
	end)
	friendsOf[userId] = { at = os.clock(), list = list }
	return list
end
-- Surprise visitors in town: who comes and what they pay is rolled here (server/Visitors); each
-- player's last arrival and the day's count are kept in Visitors_v1, so a rejoin doesn't reset them.
local visitorRecords = DataStoreService:GetDataStore("Visitors_v1")
local visitors = Visitors.new(towns, {
	store = require(Game.store),
	data = require(Game.data),
	random = function(): number
		return math.random()
	end,
	now = now,
	records = {
		get = function(userId: number): any
			return visitorRecords:GetAsync(tostring(userId))
		end,
		set = function(userId: number, rec: any)
			visitorRecords:SetAsync(tostring(userId), rec)
		end,
	},
})
-- Live drag races between players here (server/Duels, the race mode "live"). Messages go out on
-- the Duel remote, made with the others below.
local duelEvent: RemoteEvent? = nil
-- What another racer sees of a player: their name, town, level and race car.
local function liveCard(userId: number): any?
	local player = Players:GetPlayerByUserId(userId)
	if not player or not towns:isOpen(userId) then
		return nil
	end
	local save = towns:save(userId)
	local data = require(Game.data) :: any
	-- The car they'd race (a licensed one, shared/Licence).
	local car = (require(ReplicatedStorage.Shared:WaitForChild("Licence")) :: any).raceCarOf(data, require(Game.raceCar), save.cars or {}, save.raceCar, save.level)
	local out: any = { name = player.DisplayName, town = save.townName, level = save.level or 1, userId = userId }
	if car then
		out.carName = data.carDef(car.model).name
		out.model, out.color = car.model, car.color
		out.mods, out.panels, out.trim, out.skin, out.modSkin = car.mods, car.panels, car.trim, car.skin, car.modSkin
		out.pi = data.performance(data.carDef(car.model), car.upgrades, car.mods)
	end
	return out
end
local duels = Duels.new({
	clock = os.clock,
	send = function(userId: number, event: string, payload: any)
		local player = Players:GetPlayerByUserId(userId)
		if player and duelEvent then
			duelEvent:FireClient(player, event, payload)
		end
	end,
	card = liveCard,
	here = function(userId: number): boolean
		return Players:GetPlayerByUserId(userId) ~= nil and towns:isOpen(userId)
	end,
	takes = function(userId: number): boolean
		local player = Players:GetPlayerByUserId(userId)
		return player == nil or player:GetAttribute("RaceAsks") ~= false
	end,
	wait = function(s: number)
		task.wait(s)
	end,
})
-- The weekly boss race's prize, once a week per player, and the Boss Slayer title (Modes/Boss).
local bossClaims = BossClaims.start(function(): string
	return (require(Game.trial) :: any).trialWeek()
end, Bosses.TITLE)
local races = Races.new(towns, {
	store = require(Game.store),
	data = require(Game.data),
	raceCar = require(Game.raceCar),
	fairRace = require(Game.fairRace),
	fairPi = require(Game.fairPi),
	grip = require(Game.grip),
	weather = require(Game.weather),
	venues = require(Game.scene_venues),
	paintRivals = require(Game.paintRivals),
	rivals = require(Game.rivals),
	distance = require(Game.distance),
	DragRace = require(ReplicatedStorage.Shared.DragRace),
	tourRivals = require(ReplicatedStorage.Shared.TourRivals),
	bosses = Bosses,
	bossClaims = bossClaims,
	-- Campaign, Quick Race and the rival in town race laps on the tracks (server/LapRaces).
	lap = true,
	random = Random.new(),
	clock = os.clock,
	-- The other race modes, by name (server/Modes: each module's `id`).
	modes = (function()
		local out = {}
		for _, m in script.Modes:GetChildren() do
			if m:IsA("ModuleScript") then
				local mode = (require :: any)(m)
				out[mode.id] = mode
			end
		end
		return out
	end)(),
	game = function(name: string): any
		return require(Game:FindFirstChild(name) :: ModuleScript)
	end,
	boards = {
		trial = Boards.new("Trial", {
			ordered = function(name: string): any
				return DataStoreService:GetOrderedDataStore(name)
			end,
			plain = function(name: string): any
				return DataStoreService:GetDataStore(name)
			end,
		}, os.clock),
		-- The weekly boss's fastest beats (Modes/Boss).
		boss = Boards.new("Boss", {
			ordered = function(name: string): any
				return DataStoreService:GetOrderedDataStore(name)
			end,
			plain = function(name: string): any
				return DataStoreService:GetDataStore(name)
			end,
		}, os.clock),
	},
	ghosts = ghosts,
	visitors = visitors,
	duels = duels,
	liveCard = liveCard,
	-- Whose ghosts a player can race: everyone else in this server, then their friends.
	people = function(userId: number): { any }
		local out, seen = {}, { [userId] = true }
		for _, p in Players:GetPlayers() do
			if not seen[p.UserId] then
				seen[p.UserId] = true
				table.insert(out, { userId = p.UserId, name = p.DisplayName, here = true })
			end
		end
		for _, f in friends(userId) do
			if not seen[f.userId] then
				seen[f.userId] = true
				table.insert(out, f)
			end
		end
		return out
	end,
})
-- Each player's Roblox rules (PolicyService), strict until known; crates check them before opening.
local policies = Policies.new(game:GetService("PolicyService"), Policy, task.wait)
local crates = Crates.new(towns, require(Game.store), require(Game.crates), function(userId, pay, free)
	return Policy.canOpenCrate(policies:get(userId), pay, free)
end)
-- Free crate sources are checked against the crate they open (game/cups.ts freeCrateOf).
crates.cups = require(Game.cups)
local social = Social.new({
	towns = towns,
	data = require(Game.data),
	today = (require(Game.store) :: any).today,
	helps = (function()
		local ok, store = pcall(function()
			return DataStoreService:GetDataStore("Helps_v1")
		end)
		return if ok then store else nil
	end)(),
})

-- The arcade: one weekly board per board game, and each player's bests, free plays and claimed
-- prizes in the Arcade_v1 DataStore.
local arcadeRecords = DataStoreService:GetDataStore("Arcade_v1")
local arcade = Arcade.new(towns, {
	store = require(Game.store),
	data = require(Game.data),
	arcade = require(Game.arcade),
	arcadeMore = require(Game.arcadeMore),
	trial = require(Game.trial),
	boards = (function()
		local out = {}
		for _, g in Arcade.BOARD_GAMES do
			out[g] = Boards.new(`Arcade_{g}`, {
				ordered = function(name: string): any
					return DataStoreService:GetOrderedDataStore(name)
				end,
				plain = function(name: string): any
					return DataStoreService:GetDataStore(name)
				end,
			}, os.clock)
		end
		return out
	end)(),
	records = {
		get = function(userId: number): any
			local ok, v = pcall(arcadeRecords.GetAsync, arcadeRecords, tostring(userId))
			-- A failed read mustn't start a fresh record over the saved one (Studio without API
			-- access plays on a fresh one).
			if not ok and not RunService:IsStudio() then
				error(`arcade record: {v}`)
			end
			return if ok then v else nil
		end,
		set = function(userId: number, record: any): boolean
			return (pcall(arcadeRecords.SetAsync, arcadeRecords, tostring(userId), record))
		end,
	},
	clock = os.clock,
	now = now,
	random = function(): number
		return math.random()
	end,
})
-- Kart races: the Grand Prix, Bumper Blast and custom races (server/Karts).
local karts = Karts.new(towns, {
	store = require(Game.store),
	data = require(Game.data),
	kart = require(Game.kart),
	gpBeat = require(Game.gpBeat),
	raceCar = require(Game.raceCar),
	fairRace = require(Game.fairRace),
	boosts = require(Game.boosts),
	random = Random.new(),
	clock = os.clock,
})

local remotes = Instance.new("Folder")
remotes.Name = "Cartopia"
local kartEvent = Instance.new("RemoteEvent")
kartEvent.Name = "Kart"
kartEvent.Parent = remotes
-- Kart parties with the other players in this server (server/KartParty).
local parties = KartParty.new(towns, {
	store = require(Game.store),
	data = require(Game.data),
	kart = require(Game.kart),
	raceCar = require(Game.raceCar),
	boosts = require(Game.boosts),
	random = Random.new(),
	clock = os.clock,
	delay = function(s: number, fn: () -> ())
		task.delay(s, fn)
	end,
	-- userId 0: everyone in the server.
	send = function(userId: number, event: string, payload: any)
		if userId == 0 then
			kartEvent:FireAllClients(event, payload)
			return
		end
		local player = Players:GetPlayerByUserId(userId)
		if player then
			kartEvent:FireClient(player, event, payload)
		end
	end,
	name = function(userId: number): string
		local player = Players:GetPlayerByUserId(userId)
		return if player then player.DisplayName else "A racer"
	end,
})
kartEvent.OnServerEvent:Connect(function(player: Player, event: any, payload: any)
	if event == "ready" then
		parties:ready(player.UserId)
	else
		parties:relay(player.UserId, event, payload)
	end
end)
duelEvent = Instance.new("RemoteEvent")
;(duelEvent :: RemoteEvent).Name = "Duel"
;(duelEvent :: RemoteEvent).Parent = remotes
;(duelEvent :: RemoteEvent).OnServerEvent:Connect(function(player: Player, event: any, payload: any)
	if event == "pos" then
		duels:relay(player.UserId, payload)
	end
end)
local act = Instance.new("RemoteFunction")
act.Name = "Act"
act.Parent = remotes
local townEvent = Instance.new("RemoteEvent")
townEvent.Name = "Town"
townEvent.Parent = remotes
local raceRemote = Instance.new("RemoteFunction")
raceRemote.Name = "Race"
raceRemote.Parent = remotes
local crateRemote = Instance.new("RemoteFunction")
crateRemote.Name = "Crate"
crateRemote.Parent = remotes
local arcadeRemote = Instance.new("RemoteFunction")
arcadeRemote.Name = "Arcade"
arcadeRemote.Parent = remotes
local bankRemote = Instance.new("RemoteFunction")
bankRemote.Name = "Bank"
bankRemote.Parent = remotes
local meshRemote = Instance.new("RemoteFunction")
meshRemote.Name = "Meshes"
meshRemote.Parent = remotes
local socialRemote = Instance.new("RemoteFunction")
socialRemote.Name = "Social"
socialRemote.Parent = remotes
local visitorRemote = Instance.new("RemoteFunction")
visitorRemote.Name = "Visitor"
visitorRemote.Parent = remotes
local webLinkRemote = Instance.new("RemoteFunction")
webLinkRemote.Name = "WebLink"
webLinkRemote.Parent = remotes
-- The Upgrade sheet's picture of a building at a given level (its next level's look): the
-- grown levels are server-only (server/Levels), so the first ask for one puts a copy in the
-- model library as "<id>@<level>", and the client's picture fills in once it arrives.
do
	local levelPicture = Instance.new("RemoteEvent")
	levelPicture.Name = "LevelPicture"
	levelPicture.Parent = remotes
	local levelAsked: { [string]: boolean } = {}
	levelPicture.OnServerEvent:Connect(function(_player: Player, id: any, level: any)
		if type(id) ~= "string" or type(level) ~= "number" or level ~= level then
			return
		end
		local data = require(Game.data) :: any
		local def = nil
		for _, d in data.BUILDINGS do
			if d.id == id then
				def = d
				break
			end
		end
		level = math.clamp(math.floor(level), 1, 10)
		local key = `{id}@{level}`
		if not def or levelAsked[key] then
			return
		end
		levelAsked[key] = true
		task.spawn(function()
			local lib = ReplicatedStorage:WaitForChild("ModelLibrary", 600)
			local folder = lib and lib:WaitForChild("Buildings", 60)
			if not folder or folder:FindFirstChild(key) then
				return
			end
			TownView.withLevels(id)
			local name = Builder.buildingName(id, level)
			local m = if name then Builder.build(name) else nil
			if m then
				m.Name = key
				m.Parent = folder
			end
		end)
	end)
end
-- Clients ask for a picture they're showing that isn't in yet (server/Pictures.hurry).
do
	local pictureRemote = Instance.new("RemoteEvent")
	pictureRemote.Name = "Picture"
	pictureRemote.Parent = remotes
	;(require(script.Pictures) :: any).start(pictureRemote)
end
local prefsRemote = Instance.new("RemoteEvent")
prefsRemote.Name = "Prefs"
prefsRemote.Parent = remotes
-- Rave Mode's button (the DJ only), shared with every server.
Rave.start(remotes)
-- Live events (night, day, rave, weather, banner) the owner starts from the admin panel, in every server.
local live = LiveEvents.roblox();
-- (Its extra tornadoes and Hub events join the server's own timetables: shared/HostEvents.)
(require(ReplicatedStorage.Shared:WaitForChild("HostEvents")) :: any).start()
-- (And its 2x Coins hour doubles what everyone earns: server/Boosts.)
boosts.hour = function(): boolean
	return (require(ReplicatedStorage.Shared.HostEvents) :: any).coinsUntil(workspace:GetServerTimeNow()) ~= nil
end
-- Frostfall Cavern's crystal puzzle (server/IceCave, shared/IceCave).
IceCave.start(remotes, function(player: Player, text: string)
	-- (Kept with their account: server/Prefs.)
	if Prefs.keepIce then
		Prefs.keepIce(player, text)
	end
end)
-- Hollow Pines Funland's Golden Tickets (server/ThemePark, shared/ThemePark), kept like the cave's.
require(script.ThemePark).start(remotes, function(player: Player, text: string)
	if Prefs.keepPark then
		Prefs.keepPark(player, text)
		end
	end)
-- Shipwreck Cove's key and doubloons (server/Cove, shared/Cove). (No new top-level local: this
-- script is at Luau's limit.)
require(script.Cove).start(remotes, function(player: Player, text: string)
	if Prefs.keepCove then
		Prefs.keepCove(player, text)
	end
end)
remotes.Parent = ReplicatedStorage
Prefs.start(DataStoreService:GetDataStore("Prefs_v1"), prefsRemote, Players)
-- The cities and secrets each player has found (their Warp rows wait until then: Prefs.watchFound).
Prefs.watchFound(Players, (require(ReplicatedStorage.Shared:WaitForChild("Places")) :: any).entered)
-- Where everyone is, for the world map's pings (server/MapPings).
do
	local MapPings = require(script.MapPings) :: any
	MapPings.start(Players)
end
GetIn.start(towns)

Sky.start()

-- The mesh packs load first, so towns are drawn with real meshes rather than stand-in boxes.
-- Workspace's ShapesLoaded / ShapesTotal / ShapesReady attributes tell the clients' loading screen
-- (ReplicatedFirst/Loading) how far along this is. Towns are drawn as soon as the meshes are in;
-- the model library for the shop pictures is built after that, while players are already in.
local meshesReady = false
task.spawn(function()
	Builder.loadMeshes(45, function(done, total)
		workspace:SetAttribute("ShapesLoaded", done)
		workspace:SetAttribute("ShapesTotal", total)
	end, function()
		-- (Players in, towns drawn: a few slow files don't hold them up.)
		meshesReady = true
		workspace:SetAttribute("ShapesPlayable", true)
		;(require(ReplicatedStorage.Shared.Models:WaitForChild("Insert")) :: any).picturesFirst()
	end, (function()
		-- (A new player's town first: nobody's save has been read yet.)
		local TownNeeds = require(ReplicatedStorage.Shared:WaitForChild("TownNeeds")) :: any
		return TownNeeds.names(TownNeeds.STARTER, function()
			return 1
		end)
	end)())
	workspace:SetAttribute("ShapesSeconds", math.floor((os.clock() - BOOT) * 10) / 10)
	workspace:SetAttribute("ShapesReady", true)
	-- The far land past the countryside (client/Horizon) starts loading now, ahead of the race
	-- venues' packs (only seen once a race starts): on a new server it's what players look out on
	-- from their first second. Then it's swapped for full detail (Builder.sharpenHorizon: the
	-- countryside's far copy first, which client/Horizon waits for), before the race venues are.
	Builder.loadLate("normal")
	task.spawn(Builder.sharpenHorizon, 300)
	-- Every car's tyres and rims at full detail (Roblox's own detail drew them as flat grey discs),
	-- once the countryside's far copy is (Builder.sharpenWheels waits for it).
	task.spawn(Builder.sharpenWheels)
	-- (Again for any whose pack came late: the townspeople's dogs load with the far land.)
	task.delay(120, Builder.sharpenWheels)
	-- The race venues' and rescue lot's own meshes come in next, then the race venues' at full
	-- detail (Builder.sharpenRaces, after the far land's), again for any that came late.
	task.spawn(function()
		Builder.loadVenues(60)
		Builder.sharpenRaces()
		task.delay(120, Builder.sharpenRaces)
	end)
	-- Models for the client's shop pictures and placement ghost. Each device builds the game's own
	-- cars and buildings into these folders itself (client/ModelShelf: sharing them all added to every
	-- join); the server adds only what it alone can make.
	local library = Instance.new("Folder")
	library.Name = "ModelLibrary"
	for _, kind in { "Cars", "Buildings", "Stripes" } do
		local f = Instance.new("Folder")
		f.Name = kind
		f.Parent = library
	end
	library.Parent = ReplicatedStorage
	-- A slice of the server's time each frame, no more: built in one go it held the server for
	-- seconds just as a new server's first players claim a plot (their claim took 4 to 8 s to
	-- answer, Studio check 2026-12-26).
	local slice = os.clock()
	local function breathe()
		if os.clock() - slice > 0.008 then
			task.wait()
			slice = os.clock()
		end
	end
	-- The suburbs' homes in their upgraded designs (shared/MetroEdge.DESIGNS): only the server has
	-- those levels' models (server/Levels), so client/CityProps copies them from here.
	do
		local suburbs = Instance.new("Folder")
		suburbs.Name = "Suburbs"
		suburbs.Parent = library
		local MetroEdge = require(ReplicatedStorage.Shared:WaitForChild("MetroEdge")) :: any
		for _, name in MetroEdge.served() do
			breathe()
			TownView.withLevels((string.match(name, "^(%a+)@") :: string))
			local m = Builder.build(name)
			if m then
				m.Name = name
				m.Parent = suburbs
			end
		end
	end
end)

local townsFolder = Instance.new("Folder")
townsFolder.Name = "Towns"
townsFolder.Parent = workspace

-- The shared world (server/World): a hub with plots round it. Players pick a free plot when they
-- join ("claim"), and their town is built there.
TownView.sharedGround = true
local world = World.build(workspace, TownView.MEADOW, function(p)
	TownView.groundTexture(p, "meadow", Vector3.new(80, 0, 80))
end, TownView.GRASS, function(p)
	TownView.groundTexture(p, "grass", Vector3.zero)
end)
-- The countryside past the last ring road (server/Landscape): hills, a mountain pass, a lake with
-- a bridge and a forest, built in the background; its trees once the meshes are in.
do
	local catalog = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Models"):FindFirstChild("Catalog")
	local season = if catalog then (require(catalog) :: any).SEASON else nil
	-- Scenery only: if it ever errors, warn and carry on, so joins and purchases below still start.
	local ok, err = pcall(Landscape.build, world, TownView.MEADOW, season, function()
		while workspace:GetAttribute("ShapesReady") ~= true do
			task.wait(1)
		end
	end)
	if not ok then
		warn(`Landscape: {err}`)
	end
	-- The open meadow inside the ring road: rolling snow (or grass), paths, patches, as Terrain
	-- over its flat parts, following them as plots are claimed and land bought (server/MeadowGround).
	local okMeadow, errMeadow = pcall(require(script.MeadowGround).start, season)
	if not okMeadow then
		warn(`MeadowGround: {errMeadow}`)
	end
	-- Fun spots on the meadow: a sled hill, a campfire and (in winter) a frozen pond round every
	-- town and the hub (server/FunSpots).
	local okFun, errFun = pcall(require(script.FunSpots).start, world, season)
	if not okFun then
		warn(`FunSpots: {errFun}`)
	end
end

-- The home world's ground streams out for players away in Velora City (server/Districts).
require(script.Districts).start()
-- Velora City's service buildings by its square (server/CityServices).
do
	require(script.CityServices).start()
end
-- What's ahead in each player's view streams in when they drive fast (server/Streaming).
require(script.Streaming).start()
-- Real frame rates from players, by device and place, into Roblox's analytics (server/FrameStats).
do
	local placeIds = {}
	for _, p in (require(ReplicatedStorage.Shared:WaitForChild("Places")) :: any).LIST do
		table.insert(placeIds, p.id)
	end
	require(script.FrameStats).start(remotes, placeIds)
	-- And how long their joins take, by device (server/JoinStats).
	require(script.JoinStats).start(remotes)
end

-- The stunt park's top runs this week (server/Stunts; the park is shared/StuntPark, scored on the
-- driver's client by client/StuntPark). Score only: no rewards.
do
	local StuntPark = require(ReplicatedStorage.Shared:WaitForChild("StuntPark")) :: any
	local StuntScore = require(ReplicatedStorage.Shared:WaitForChild("StuntScore")) :: any
	local stunts = Stunts.new({
		ordered = function(name: string): any
			return DataStoreService:GetOrderedDataStore(name)
		end,
		plain = function(name: string): any
			return DataStoreService:GetDataStore(name)
		end,
	}, os.clock, function(): string
		return (require(Game.data) :: any).weekKey(os.time() * 1000)
	end, StuntScore.MAX_RUN)
	stunts:attach(remotes, world:FindFirstChild("StuntPark"), function(player: Player): boolean
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		return root ~= nil and StuntPark.inside(root.Position.X, root.Position.Z, 150)
	end)
end
-- Puts a player at the wheel at a spot (set once driving is defined, below).
local placeInCar: (player: Player, cf: CFrame) -> boolean = function(): boolean
	return false
end
-- The Speed Trap on the desert's salt flats (server/DesertSpeed): the week's best speeds, their board
-- and the Salt Flat Legend title.
do
	local okS, errS = pcall((require(script.DesertSpeed) :: any).start, remotes, {
		ordered = function(name: string): any
			return DataStoreService:GetOrderedDataStore(name)
		end,
		plain = function(name: string): any
			return DataStoreService:GetDataStore(name)
		end,
	}, function(): string
		return (require(Game.data) :: any).weekKey(os.time() * 1000)
	end)
	if not okS then
		warn(`Speed Trap: {errS}`)
	end
	-- Snowcrest Peaks' Eagle Leap (server/SnowLeap): the week's longest jumps, their boards and the
	-- Ski Jump Legend title.
	local okL, errL = pcall((require(script.SnowLeap) :: any).start, remotes, {
		ordered = function(name: string): any
			return DataStoreService:GetOrderedDataStore(name)
		end,
		plain = function(name: string): any
			return DataStoreService:GetDataStore(name)
		end,
	}, function(): string
		return (require(Game.data) :: any).weekKey(os.time() * 1000)
	end, function(player: Player, cf: CFrame): boolean
		return placeInCar(player, cf)
	end, function(player: Player): boolean
		return GetIn.racing(player)
	end)
	if not okL then
		warn(`Eagle Leap: {errL}`)
	end
end
-- The time trial: the half-mile street race down Park Street in Velora (server/Trials): its
-- arches, start box, checkpoints and best-times board.
local trials = Trials.start(remotes, world, World.PITCH)
-- The Cartopia Dragway off the hub's +x, -z corner (shared/Dragway, server/DragLanes): stop in a
-- lane's box at the line for this week's Time Trial alone, or a live race with the car beside you.
local DragLanes = require(script.DragLanes) :: any
pcall(function()
	local trialWeek = (require(Game.trial) :: any).trialWeek
	DragLanes.start(remotes, world, duels, function(userId: number): boolean
		return duels:racing(userId) ~= nil
	end, function(): { any }
		local rows = {}
		for i, r in races.mods.boards.trial:board(trialWeek(), 0, 5).top do
			rows[i] = { name = r.town or "Racer", t = r.t }
		end
		return rows
	end)
end)
-- Road signs pointing the way out to the new places: Highvale, Velora City, the Raceway
-- (server/Signposts, shared/Signposts).
pcall(function()
	(require(script.Signposts) :: any).start(world)
end)
-- The Cartopia Raceway in its walled arena in downtown Velora (server/Raceway, shared/Raceway): its
-- start gantry, Best Lap board and podium, free lap times, and getting there (the Hub's gate, the
-- travel buttons, the Grand Prix's GO).
local grandPrix: any = nil
-- Racing licence tests on the raceway (server/Licences, shared/Licences): set below.
local licences: any = nil
-- Lap races against AI drivers on the tracks (server/LapRaces, shared/LapRace): set below.
local lapRaces: any = nil
local function inLapRace(userId: number): boolean
	return lapRaces ~= nil and lapRaces.running(userId)
end
local raceway = (require(script.Raceway) :: any).start(remotes, world, function(player: Player, cf: CFrame): boolean
	return placeInCar(player, cf)
end, function(userId: number): boolean
	return trials:running(userId) ~= nil or (grandPrix ~= nil and grandPrix.running(userId)) or (licences ~= nil and licences.running(userId)) or inLapRace(userId)
end)
-- The hub's hourly events (server/HubEvents, shared/HubEvents): the Car Meet, the Grand Prix at
-- the raceway and the Snowball Fight. Titles only, no rewards.
do
	local catalog = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Models"):FindFirstChild("Catalog")
	local season = if catalog then (require(catalog) :: any).SEASON else nil
	-- (The Grand Prix's second track, the Hub Circuit: getting there, server/HubCircuit.)
	local circuit = (require(script.HubCircuit) :: any).start(remotes, world, function(player: Player, cf: CFrame): boolean
		return placeInCar(player, cf)
	end, function(userId: number): boolean
		return trials:running(userId) ~= nil or (grandPrix ~= nil and grandPrix.running(userId)) or (licences ~= nil and licences.running(userId)) or inLapRace(userId)
	end)
	-- (Crew showdowns and squad races are on the raceway too, server/TeamUp: whoever's in one is in
	-- a race as if it were the Grand Prix, and never in both.)
	local function teamRace(userId: number): boolean
		local t = (QuestHooks :: any).teamUp
		return t ~= nil and t.running(userId)
	end
	local gp = HubEvents.start(remotes, world, World.PITCH, season, function(userId: number): boolean
		return trials:running(userId) ~= nil or inLapRace(userId) or teamRace(userId)
	end, raceway, circuit)
	grandPrix = {
		running = function(userId: number): boolean
			return gp.running(userId) or teamRace(userId)
		end,
	} :: any
	;(QuestHooks :: any).raceGrid = raceway.grid
end
-- The racing licence tests (Kegan's pick, 2026-12-15): each opens a campaign chapter.
licences = (require(script.Licences) :: any).start(remotes, {
	towns = towns,
	data = require(Game.data),
	store = require(Game.store),
	place = function(player: Player, cf: CFrame): boolean
		return placeInCar(player, cf)
	end,
	busy = function(userId: number): boolean
		return trials:running(userId) ~= nil or (grandPrix ~= nil and grandPrix.running(userId)) or inLapRace(userId)
	end,
})
-- No getting out of the car mid-race (server/GetIn): LEAVE RACE ends it first.
GetIn.racing = function(player: Player): boolean
	return trials:running(player.UserId) ~= nil or (grandPrix ~= nil and grandPrix.running(player.UserId)) or licences.running(player.UserId) or inLapRace(player.UserId)
end
-- In a race, cars go through each other (server/RaceGhost; Kegan, 2026-12-28): these, and each
-- race added where it starts below.
do
	local ghost = require(script.RaceGhost) :: any
	ghost.start()
	ghost.add(GetIn.racing)
end
-- Mango Key (server/Island, shared/Island): the island's ground, and the Sunbird ferry's rides from
-- the Seaport terminal and back from Port Sol. (No new top-level local: this script is at Luau's limit.)
do
	local ok, err = pcall((require(script.Island) :: any).start, remotes, {
		place = function(player: Player, cf: CFrame): boolean
			return placeInCar(player, cf)
		end,
		busy = function(player: Player): boolean
			return GetIn.racing(player)
		end,
		-- (Set further down, with Island Rentals: carFor comes later in this script.)
		unrent = function(player: Player)
			local f = (GetIn :: any).unrent
			if f and player:GetAttribute("Rental") ~= nil then
				f(player)
			end
		end,
	})
	if not ok then
		warn(`Mango Key: {err}`)
	end
end
-- Build-your-own race tracks (server/TrackLab, shared/TrackKit; Kegan's pick, 2026-12-24): the
-- Track Lab by the Hub Circuit's pits, each player's tracks in their own store, test drives on a
-- stage far off the map. No getting out of the car mid-test either (LEAVE RACE ends it).
do
	local ok, lab = pcall((require(script.TrackLab) :: any).start, {
		remotes = remotes,
		place = function(player: Player, cf: CFrame): boolean
			return placeInCar(player, cf)
		end,
		unseat = function(player: Player)
			Drive.set(player, false)
		end,
		busy = function(player: Player): boolean
			return GetIn.racing(player)
		end,
	})
	if ok and lab then
		local racing = GetIn.racing
		GetIn.racing = function(player: Player): boolean
			return racing(player) or lab:testing(player.UserId)
		end
		(require(script.RaceGhost) :: any).add(function(player: Player): boolean
			return lab:testing(player.UserId)
		end)
	else
		warn(`Track Lab: {lab}`)
	end
end
-- Golden Keys hidden round the world (server/GoldenKeys, shared/GoldenKeys): found by reaching
-- them, kept per player, a gold "Key Master" title for all of them. Cosmetic only.
GoldenKeys.start()
-- Car Soccer beside the hub (server/Soccer): the ball, the goals and the scoreboard. No rewards.
Soccer.start(world, remotes)
-- Hub props to use (server/HubProps): sit on benches, wish at the fountain, stall treats. No rewards.
require(script.HubProps).start(world)
-- Velora Arena (server/Arena): free treats at its stands, courtside seats, the league table.
require(script.Arena).start()
local views: { [Player]: any } = {}
local slots: { [number]: Player } = {}
-- Towns of friends and crewmates who aren't in this server, shown read-only on spare plots
-- (server/AwayTowns; built in visitAway below).
local away = AwayTowns.new(os.time)
local clearAway: (plot: number) -> ()

local function viewOf(userId: number): any
	for p, v in views do
		if p.UserId == userId then
			return v
		end
	end
	return nil
end

-- The plot a player owns, or nil before they've claimed one.
local function slotOf(player: Player): number?
	for i, p in slots do
		if p == player then
			return i
		end
	end
	return nil
end

-- Where a player stands: the cross street in the middle of their town, or the hub before they
-- have one. Always on foot: the town view is played from above, and driving starts from there.
local function spawnAt(player: Player)
	local view = views[player]
	local character = player.Character
	if not character then
		return
	end
	if view then
		character:PivotTo(CFrame.new(view:tileToWorld(11.5, 11) + Vector3.new(0, 5, 0)))
	else
		character:PivotTo(CFrame.new(0, 5, 160))
	end
end

-- Last save sent to each player, so ticks that change nothing send nothing.
local sent: { [Player]: string } = {}

-- The weekly events (server/Events, set up further down) see every change to a town here
-- (kept on QuestHooks: this chunk is at Luau's limit of 200 locals).

;(require(script.TownRank) :: any).start()
local function push(player: Player, force: boolean?)
	local snap = towns:snapshot(player.UserId)
	;(require(script.TownRank) :: any).seen(player, snap.save)
	if (QuestHooks :: any).seen then
		pcall((QuestHooks :: any).seen :: any, player, snap.save)
	end
	-- Rusty's search in progress isn't part of the save, but each tarp the truck uncovers
	-- (revealPin) changes only the search: without it here, the find waited for the next tick
	-- that changed the save, so searches felt slow and delayed.
	local key = HttpService:JSONEncode({ save = snap.save, search = snap.search or false })
	if force or #snap.toasts > 0 or #snap.sounds > 0 or snap.panel ~= nil or snap.need ~= nil or sent[player] ~= key then
		sent[player] = key
		townEvent:FireClient(player, snap)
		local view = views[player]
		if view then
			local ok, err = pcall(view.render, view, snap.save)
			if not ok then
				warn(`[Cartopia] drawing {player.Name}'s town: {err}`)
			end
		end
	end
end

-- Lap races against AI drivers on the Hub Circuit and the Raceway (server/LapRaces; Kegan's pick,
-- 2026-12-22): the Race remote's "start" puts the car on the grid, this times the laps and pays.
lapRaces = (require(script.LapRaces) :: any).start(remotes, {
	races = races,
	place = function(player: Player, cf: CFrame): boolean
		return placeInCar(player, cf)
	end,
	push = function(player: Player)
		push(player)
	end,
})

-- World quests (shared/WorldQuests): the stats the server modules count (server/QuestHooks) go
-- into the town's s.stats, where Daily and Weekly Goals read them.
QuestHooks.sink = function(userId: number, stat: string, n: number, set: boolean?): boolean
	if not towns:isOpen(userId) then
		return false
	end
	local useGame = (require(Game.store) :: any).useGame
	local changed = false
	local ok, err = pcall(towns._with, towns, userId, function(s: any)
		local stats = table.clone(s.stats or {})
		local v = if set then n else (tonumber(stats[stat]) or 0) + n
		if stats[stat] ~= v then
			stats[stat] = v
			changed = true
		end
		-- Every key already found but this week's goals ask for one (drawn before we knew): it
		-- counts as done, since there's none left to find.
		if set and stat == "goldenKeysAll" and v >= WorldQuests.KEYS_TOTAL then
			for _, slot in (type(s.quests) == "table" and s.quests.weekly) or {} do
				if slot.id == "w_key" then
					local base = s.quests.weekBase or {}
					if (tonumber(stats.goldenKeys) or 0) - (tonumber(base.goldenKeys) or 0) < slot.n then
						stats.goldenKeys = (tonumber(base.goldenKeys) or 0) + slot.n
						changed = true
					end
				end
			end
		end
		if changed then
			useGame.setState({ stats = stats })
		end
	end)
	if not ok then
		warn(`[Cartopia] quest stat {stat}: {err}`)
		return false
	end
	local player = Players:GetPlayerByUserId(userId)
	if changed and player then
		push(player)
	end
	return true
end

-- A kart party's prizes reach the town's snapshot at once.
parties.mods.paid = function(userId: number)
	local player = Players:GetPlayerByUserId(userId)
	if player then
		push(player)
	end
end

-- Players on their way to a friend's server (Social "join"): their save is already written.
local leaving: { [Player]: boolean } = {}

-- Lending a hand at a business in the town a player is visiting (server/Social).
-- Friends' mail (server/Mail): help notes, gifts and postcards, and the count waiting for each
-- player (their "Mail" attribute, for the HUD's gift bell).
local mail = Mail.new({
	plain = function(name: string): any
		return DataStoreService:GetDataStore(name)
	end,
}, os.time, function(): string
	return os.date("!%Y-%m-%d") :: string
end)
local function mailCount(userId: number)
	local player = Players:GetPlayerByUserId(userId)
	if player then
		player:SetAttribute("Mail", mail:count(userId))
	end
end
local function townOf(userId: number): string
	local town = if towns:isOpen(userId) then towns:save(userId).townName else nil
	return if type(town) == "string" then town else "My Town"
end

local function helpAt(player: Player, uid: string): (any?, string?)
	local host = player:GetAttribute("Visiting")
	if type(host) ~= "number" or not towns:isOpen(player.UserId) or leaving[player] then
		return nil, "not visiting"
	end
	local ok, result, why = pcall(social.help, social, player.UserId, host, uid)
	if not ok then
		warn(`[Cartopia] {player.Name} help: {result}`)
		return nil, "error"
	end
	if result then
		player:SetAttribute("Helped", table.concat(result.helped, ","))
		-- The first help in a town today leaves its owner a note worth a little fuel.
		if #result.helped == 1 then
			task.spawn(function()
				if pcall(mail.help, mail, player.UserId, player.DisplayName, townOf(player.UserId), host) then
					mailCount(host)
				end
			end)
		end
	end
	push(player)
	return result, why
end

-- Clicking a building in the world taps it, like a tap on the web.
local function tap(player: Player, uid: string)
	if not towns:isOpen(player.UserId) then
		return
	end
	local ran, err = pcall(towns.run, towns, player.UserId, "tapBuilding", uid)
	if not ran then
		warn(`[Cartopia] {player.Name} tapBuilding: {err}`)
	end
	push(player)
end

-- A player's best car and town name, so others can race their ghost (as a par for that car)
-- before they have a time of their own.
local function ghostCard(userId: number)
	local card = towns:_with(userId, function(s: any)
		local car, pi = races:_car(s)
		return if car then { car = (require(Game.data) :: any).carDef(car.model).name, model = car.model, color = car.color, pi = pi, town = s.townName } else nil
	end)
	if card then
		ghosts:card(userId, card)
	end
end

-- The player leaderboards (server/Leaders): Power, Wins, Trophies and Level, all time and weekly.
local leaders = Leaders.new({
	ordered = function(name: string): any
		return DataStoreService:GetOrderedDataStore(name)
	end,
	plain = function(name: string): any
		return DataStoreService:GetDataStore(name)
	end,
}, os.clock, function(): string
	return (require(Game.data) :: any).weekKey(os.time() * 1000)
end)
local function leaderStats(userId: number): any
	local s = towns:save(userId)
	return Leaders.stats(s, (require(Game.data) :: any).garagePower(s.cars or {}))
end

-- The hub's top-car stages (server/TopCars, client/HubShow): the best car in the game and here.
local topCars = TopCars.new({
	ordered = function(name: string): any
		return DataStoreService:GetOrderedDataStore(name)
	end,
	plain = function(name: string): any
		return DataStoreService:GetDataStore(name)
	end,
}, os.clock)
local function topCarOf(userId: number, name: string): any
	local data = require(Game.data) :: any
	return TopCars.entryOf(userId, name, towns:save(userId), (require(Game.raceCar) :: any).carPi, function(model: string): string
		return data.carDef(model).name
	end)
end

-- The Car Meet (server/Meet): everyone's display of three cars, and likes.
local meet = Meet.new({
	ordered = function(name: string): any
		return DataStoreService:GetOrderedDataStore(name)
	end,
	plain = function(name: string): any
		return DataStoreService:GetDataStore(name)
	end,
}, os.time, function(): string
	return os.date("!%Y-%m-%d") :: string
end)
local function showcase(userId: number): { any }
	local s = towns:save(userId)
	return (require(Game.meet) :: any).showcaseOf(s.cars or {}, s.showcase)
end
-- A player's card (Social's player cards): their public numbers and cars, on show first.
local function cardOf(userId: number): any
	local data = require(Game.data) :: any
	return Meet.cardOf(towns:save(userId), showcase(userId), function(c: any): number
		return data.performance(data.carDef(c.model), c.upgrades, c.mods)
	end)
end

-- Rate My Town (server/Ratings): stars for the towns players visit, ranked each week, and last
-- week's top three in the Hall of Fame on the hub (client/HallOfFame reads the Cartopia folder's
-- HallOfFame attribute).
local ratings = Ratings.new({
	ordered = function(name: string): any
		return DataStoreService:GetOrderedDataStore(name)
	end,
	plain = function(name: string): any
		return DataStoreService:GetDataStore(name)
	end,
}, os.time)
-- How long a visitor looks round a town before they can rate it, in seconds.
local RATE_AFTER = 15
local visitSince: { [Player]: number } = {}
local function lastWeek(): string
	return (require(Game.data) :: any).weekKey((os.time() - 7 * 86400) * 1000)
end
-- Seconds until this week's ratings close (Monday 00:00 UTC, as weekKey's weeks).
local function weekLeft(): number
	local t = os.date("!*t") :: any
	local since = ((t.wday + 5) % 7) * 86400 + t.hour * 3600 + t.min * 60 + t.sec
	return 7 * 86400 - since
end
local function rateInfo(userId: number, name: string): Ratings.Info
	local s = towns:save(userId)
	local car = showcase(userId)[1]
	return {
		name = name,
		town = if type(s.townName) == "string" then s.townName else "My Town",
		level = math.floor(tonumber(s.level) or 1),
		car = if car then Meet.carOf(car) else nil,
	}
end

-- Crews (server/Crews): kept in one DataStore every server shares.
local crews = Crews.new({
	plain = function(name: string): any
		return DataStoreService:GetDataStore(name)
	end,
	clock = os.time,
	newId = function(): string
		return HttpService:GenerateGUID(false)
	end,
	emblems = (require(ReplicatedStorage.Shared.CrewEmblems) :: any).ALL,
	colors = (require(Game.data) :: any).CLAN_COLORS,
	week = leaders.week,
})
-- What a crew keeps of a player: their name, town and numbers.
local function crewWho(userId: number): Crews.Who
	local player = Players:GetPlayerByUserId(userId)
	local st = leaderStats(userId)
	local town = towns:save(userId).townName
	return { name = if player then player.DisplayName else "Driver", town = if type(town) == "string" then town else nil, level = st.level, power = st.power, wins = st.race_wins, trophies = st.trophies }
end

-- Crew weekly goals (server/CrewGoals): each save credits the jobs and races made since the last
-- one to the player's crew, as the web game's crew_track_points trigger.
local crewGoals = CrewGoals.new({
	plain = function(name: string): any
		return DataStoreService:GetDataStore(name)
	end,
	clock = os.time,
})
-- Crew battles (server/CrewBattles): a rival crew each week, scored by races and live wins.
local crewBattles = CrewBattles.new({
	plain = function(name: string): any
		return DataStoreService:GetDataStore(name)
	end,
	clock = os.time,
	crews = function(): { any }
		return crews:browse()
	end,
	crew = function(id: string): any?
		return crews:crew(id)
	end,
	emblems = (require(Game.data) :: any).CLAN_EMBLEMS,
	colors = (require(Game.data) :: any).CLAN_COLORS,
	ghost = function(userId: number): any?
		local race = require(Game.race) :: any
		local ok, g = pcall(ghosts.of, ghosts, userId, function(pi: number): number
			return race.raceFloor(pi)
		end)
		return if ok then g else nil
	end,
})
-- The war map's races (server/Modes/War) reach the crew war through Races' mods.
races.mods.crewWar = {
	battles = crewBattles,
	crewOf = function(userId: number): string?
		return crews:mineId(userId)
	end,
	nameOf = function(userId: number): string
		local player = Players:GetPlayerByUserId(userId)
		return if player then player.DisplayName else "Driver"
	end,
}
-- Crew news (server/CrewNews): the crew's big moments, on the Crew tab's HOME view.
local crewNews = CrewNews.new({
	plain = function(name: string): any
		return DataStoreService:GetDataStore(name)
	end,
	clock = os.time,
})
local function nameOfPlayer(userId: number): string
	local player = Players:GetPlayerByUserId(userId)
	return if player then player.DisplayName else "Driver"
end
-- New jobs, races and race wins a player made, credited to their crew's weekly goal and war.
-- Yields (DataStores): never call it inside a town turn.
-- False when the store didn't answer, so the caller can count them again later.
local function crewCredit(userId: number, jobs: number, races: number, wins: number): boolean?
	local id, okId = crews:mineId(userId)
	if not id then
		return okId
	end
	local c, okCrew = crews:crew(id)
	if not c then
		return okCrew
	end
	if races > 0 then
		pcall(function()
			if crewBattles:races(userId, c.id, nameOfPlayer(userId), races, math.max(0, wins)) > 0 then
				crewBattles:scoredFor(userId, c.id)
			end
		end)
	end
	local _, reached = crewGoals:add(userId, c.id, Crews.active(c, os.time(), leaders.week()), math.max(0, jobs), math.max(0, races))
	if not reached then
		return true
	end
	pcall(crewNews.add, crewNews, c.id, userId, nameOfPlayer(userId), "🧰", "filled the crew goal")
	-- Everyone in the crew who's in this server hears it.
	for uid in c.members do
		local other = Players:GetPlayerByUserId(tonumber(uid) or 0)
		if other and towns:isOpen(other.UserId) then
			towns:_with(other.UserId, function(st: any)
				st.toast("🧰 Your crew hit its weekly goal! Open your crew chest.")
			end)
			push(other)
		end
	end
	return true
end
-- The newer activities (time trials, stunt runs, Car Soccer, side quests, the Grand Prix) count for
-- the player's crew as a race does (server/QuestHooks.crewAct), and big moments go in its news.
QuestHooks.crew = function(userId: number, _kind: string, won: boolean)
	crewCredit(userId, 0, 1, if won then 1 else 0)
end
QuestHooks.news = function(userId: number, icon: string, text: string)
	local id = crews:mineId(userId)
	if id then
		crewNews:add(id, userId, nameOfPlayer(userId), icon, text)
	end
end
-- The jobs, races and race wins each player's town had when last counted.
local crewSeen: { [number]: { jobs: number, races: number, wins: number } } = {}
-- now: counted before this returns (else in the background, as a save goes on).
local function crewPoints(userId: number, now: boolean?)
	local stats = towns:save(userId).stats or {}
	local jobs, races, wins = tonumber(stats.jobs) or 0, tonumber(stats.races) or 0, tonumber(stats.racesWon) or 0
	local seen = crewSeen[userId]
	crewSeen[userId] = { jobs = jobs, races = races, wins = wins }
	if not seen or (jobs <= seen.jobs and races <= seen.races) then
		return
	end
	local function count()
		if crewCredit(userId, jobs - seen.jobs, races - seen.races, wins - seen.wins) == false then
			-- The store didn't answer: these points are counted with the next save instead of lost.
			local at = crewSeen[userId]
			if at then
				at.jobs -= jobs - seen.jobs
				at.races -= races - seen.races
				at.wins -= wins - seen.wins
			end
		end
	end
	if now then
		pcall(count)
	else
		task.spawn(pcall, count)
	end
end
-- Crew part requests (server/CrewParts): ask the crew for 10 parts a day, give crewmates one at a time.
local crewParts = CrewParts.new({
	plain = function(name: string): any
		return DataStoreService:GetDataStore(name)
	end,
	clock = os.time,
})
-- Adds the parts crewmates have given to the player's asks.
local function collectCrewParts(player: Player)
	local n = crewParts:claim(player.UserId)
	if n <= 0 or not towns:isOpen(player.UserId) then
		return
	end
	towns:_with(player.UserId, function(st: any)
		(require(Game.store) :: any).useGame.setState({ parts = (st.parts or 0) + n })
		st.toast(`⚙ Collected {n} part{if n > 1 then "s" else ""} from your crew`)
	end)
	push(player)
end

-- Crew chat (server/CrewChat): a channel in Roblox's chat for each crew's members in this server.
local crewChat = CrewChat.new({
	parent = TextChatService,
	newChannel = function(name: string): any
		local ch = Instance.new("TextChannel")
		ch.Name = name
		return ch
	end,
})
pcall(function()
	-- A tab per channel in the chat window, so the crew's is one tap away.
	(TextChatService :: any).ChannelTabsConfiguration.Enabled = true
end)
-- The crew invites waiting for a player (Crews.invites), for their pop-up card and the SOCIAL
-- button's count (client/CrewInvites), and whether they're in a crew (client/Hud).
local function tellInvites(player: Player, inCrew: boolean)
	local list = if inCrew then {} else crews:invites(player.UserId)
	player:SetAttribute("CrewInvites", if #list > 0 then HttpService:JSONEncode(list) else nil)
	player:SetAttribute("InCrew", if inCrew then true else nil)
end
-- Puts a player in their crew's channel, or out of it (crews change on other servers too), and
-- brings their crew invites up to date (sent from other servers).
local function syncCrewChat(player: Player)
	local id, okId = crews:mineId(player.UserId)
	local c, okCrew = nil, true
	if id then
		c, okCrew = crews:crew(id)
	end
	-- (The store didn't answer: they stay in the channel they're in.)
	if player.Parent and okId and okCrew then
		crewChat:set(player.UserId, if c then c.id else nil, if c then c.tag else nil)
		;(QuestHooks :: any).crewTags:show(player, c, (QuestHooks :: any).hq:title(player.UserId))
		;(QuestHooks :: any).crewTags:sync(player.UserId, c)
		tellInvites(player, c ~= nil)
		-- (Crew Row: their headquarters takes a warehouse while one of them is here.)
		local row = (QuestHooks :: any).crewRow
		if row then
			local had = row.crewOf[player.UserId]
			row:seen(player.UserId, c)
			if (had and had.id) ~= (c and c.id) then
				task.spawn(row.update)
			end
		end
	end
end

-- Each player's crew badge for their leaderboard rows, kept a few minutes (crews change elsewhere too).
local crewBadges: { [number]: { at: number, badge: any? } } = {}
local function crewBadge(userId: number): any?
	local c = crewBadges[userId]
	if c and os.clock() - c.at < 300 then
		return c.badge
	end
	local ok, badge = pcall(crews.badge, crews, userId)
	if ok then
		crewBadges[userId] = { at = os.clock(), badge = badge }
	end
	return if ok then badge else nil
end

-- The crew chests a player has opened (CrewGoals' keys: "<week>", "battle:<week>", "mvp:<week>").
local function crewOpened(userId: number): { [string]: boolean }
	local k = crewGoals:_get(`k:{userId}`) or {}
	local out = {}
	for key in (if type(k.opened) == "table" then k.opened else {}) :: { [string]: any } do
		out[key] = true
	end
	return out
end

-- Pays the crew chests a player has opened that their town hasn't had yet (one per chest).
local function payCrewChests(player: Player)
	local userId = player.UserId
	local total = crewGoals:chests(userId)
	if not towns:isOpen(userId) or total <= (towns:save(userId).crewChests or 0) then
		return
	end
	towns:_with(userId, function(st: any)
		local useGame = (require(Game.store) :: any).useGame
		for _ = (st.crewChests or 0) + 1, total do
			useGame.getState().openCrewChest()
		end
	end)
	push(player)
end

-- Writes a player's town, with the Robux purchases it holds (Purchases). True when it wrote.
local purchases
-- Town writes still on their way to the DataStore: the server waits for them before it shuts
-- down (BindToClose), since a server closes as soon as its last player has left, and that
-- player's last write (the one that lets their lock go) is still going then.
local writing = 0
local function saveId(userId: number, release: boolean?): boolean
	if towns:isOpen(userId) and saves:holds(userId) then
		local receipts = purchases:toSave(userId)
		writing += 1
		local boostSave = boosts:toSave(userId)
		if boostSave and homes then
			boostSave.home = homes:toSave(userId)
			boostSave.hq = (QuestHooks :: any).hq:toSave(userId)
		end
		local okWrite, wroteOrErr = pcall(saves.write, saves, userId, towns:save(userId), release, receipts, boostSave)
		writing -= 1
		if not okWrite then
			warn(`[Cartopia] saving {userId}: {wroteOrErr}`)
		end
		local wrote = okWrite and wroteOrErr == true
		if wrote and receipts then
			purchases:saved(userId, receipts)
		end
		pcall(ghostCard, userId)
		local player = Players:GetPlayerByUserId(userId)
		if wrote and player then
			local town = towns:save(userId).townName
			task.spawn(pcall, function()
				leaders:record(userId, player.DisplayName, if type(town) == "string" then town else "My Town", leaderStats(userId), release, crewBadge(userId))
			end)
			task.spawn(pcall, meet.publish, meet, userId, player.DisplayName, if type(town) == "string" then town else "My Town", towns:save(userId).level or 1, showcase(userId))
			task.spawn(pcall, function()
				meet:saveCard(userId, player.DisplayName, cardOf(userId))
			end)
			task.spawn(pcall, crews.touch, crews, userId, crewWho(userId))
			-- Top Towns: the town's own points on this week's board (server/Ratings.progress).
			task.spawn(pcall, function()
				local points = Ratings.townPoints((require(script.TownScore) :: any).parts(towns:save(userId), player, require(Game.data)))
				ratings:progress(leaders.week(), userId, points, rateInfo(userId, player.DisplayName), release)
			end)
			task.spawn(pcall, function()
				topCars:record(topCarOf(userId, player.DisplayName))
			end)
		end
		if wrote then
			pcall(crewPoints, userId)
		end
		return wrote
	end
	return false
end
purchases = Purchases.new(towns, require(Game.store), require(ReplicatedStorage.Shared.PackNames).apply(require(Game.bucksPacks)), function(userId)
	return saveId(userId)
end)
purchases.boosts = boosts

-- The "Boosts" attribute the HUD and the Store read (shared/BoostShop.encode).
local function showBoosts(player: Player)
	player:SetAttribute("Boosts", boosts:attribute(player.UserId))
end
-- Timed boosts count down only while their player is here with their town open.
task.spawn(function()
	local STEP = 5
	while true do
		task.wait(STEP)
		for _, player in Players:GetPlayers() do
			if towns:isOpen(player.UserId) then
				boosts:tick(player.UserId, STEP)
				showBoosts(player)
			end
		end
	end
end)

-- Car packs' Game Passes: paid when bought in game, and when their owner joins after buying one on
-- the game page (checkPasses). A pass whose save didn't write yet is tried again a little later.
local GamePasses = require(ReplicatedStorage.Shared.GamePasses) :: { [string]: number }
local function payPass(player: Player, pass: number)
	for _ = 1, 10 do
		if not player.Parent then
			return
		end
		local ok, result = pcall(purchases.grantPass, purchases, player.UserId, pass)
		if not ok then
			warn(`[Cartopia] game pass {pass} for {player.Name}: {result}`)
		elseif result ~= "later" then
			if result == "granted" and towns:isOpen(player.UserId) then
				push(player)
			end
			return
		end
		task.wait(30)
	end
end
local function checkPasses(player: Player)
	for id, pass in GamePasses do
		local ok, has = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, pass)
		local boost = BoostShop.item(id)
		if boost and boost.forever then
			-- A forever boost: on while Roblox says they own it.
			if ok and has then
				boosts:setForever(player.UserId, boost.forever, true)
				showBoosts(player)
			end
		elseif ok and has then
			task.spawn(payPass, player, pass)
		end
	end
end

local function save(player: Player, release: boolean?)
	saveId(player.UserId, release)
end

homes = (require(script.Homes) :: any).new({
	towns = towns,
	store = require(Game.store),
	remotes = remotes,
	push = function(player: Player)
		push(player)
	end,
	save = function(player: Player)
		save(player)
	end,
	-- Out of their car, before the lift takes them home.
	unseat = function(player: Player)
		Drive.set(player, false)
	end,
})
Boosts.KNOWS.home = (require(script.Homes) :: any).KNOWS
homes:start()
-- Crew headquarters (server/CrewHQ keeps them, server/HQDesk takes what players ask for). On
-- QuestHooks: this script is at Luau's limit of 200 locals.
;(QuestHooks :: any).hq = (require(script.HQDesk) :: any).new({
	hq = (require(script.CrewHQ) :: any).new({
		plain = function(name: string): any
			return DataStoreService:GetDataStore(name)
		end,
		clock = os.time,
		wait = task.wait,
		grew = function(crewId: string, level: number)
			(QuestHooks :: any).crewHear(crewId, "⭐", `⭐ Your crew is level {level}! New looks are open in its settings.`, `took the crew to level {level}`)
		end,
	}),
	mine = function(userId: number): (any?, string?)
		return crews:mine(userId)
	end,
	towns = towns,
	store = require(Game.store),
	save = function(userId: number)
		local player = Players:GetPlayerByUserId(userId)
		if player then
			push(player)
		end
		task.spawn(saveId, userId)
	end,
	newId = function(): string
		return HttpService:GenerateGUID(false)
	end,
	weeks = function(): (string, string)
		return CrewGoals.weeks(os.time())
	end,
	earned = function(userId: number, crewId: string): any
		local out = { goal = {}, war = {} }
		for _, week in { CrewGoals.weeks(os.time()) } do
			if crewGoals:view(crewId, week, userId, 0, {}).reached then
				out.goal[week] = true
			end
		end
		for _, w in crewBattles:history(crewId) do
			if w.result == "win" then
				out.war[w.week] = true
			end
		end
		return out
	end,
	-- A new level: in the crew's news, and everyone in the crew who's here hears it.
	opened = function(userId: number, c: any, level: any)
		pcall(crewNews.add, crewNews, c.id, userId, nameOfPlayer(userId), "🏠", `opened the {level.name} at your HQ`)
		for uid in c.members do
			local other = Players:GetPlayerByUserId(tonumber(uid) or 0)
			if other and towns:isOpen(other.UserId) then
				towns:_with(other.UserId, function(st: any)
					st.toast(`🏠 Your crew opened the {level.name}!`)
				end)
				push(other)
				task.spawn(pcall, function()
					(QuestHooks :: any).hq:pay(other.UserId, c.id)
				end)
			end
		end
	end,
	gave = function(userId: number, c: any, item: any)
		pcall(crewNews.add, crewNews, c.id, userId, nameOfPlayer(userId), "🎁", `gave the HQ a {item.name}`)
	end,
	changed = function(_crewId: string)
		task.spawn((QuestHooks :: any).crewRow.update)
	end,
	look = function(userId: number, uid: string): any?
		for _, car in towns:save(userId).cars or {} do
			if car.uid == uid then
				return Meet.carOf(car)
			end
		end
		return nil
	end,
	-- The Rooftop's car, in their crew's colours, once the game has its model.
	car = function(userId: number, model: string, crewId: string): boolean
		local def = (require(Game.data) :: any).carDef(model)
		if not def or def.parked or not towns:isOpen(userId) then
			return false
		end
		local c = crews:crew(crewId)
		towns:_with(userId, function(st: any)
			local cars = table.clone(st.cars or {})
			local uid = "h" .. string.lower(string.sub(string.gsub(HttpService:GenerateGUID(false), "-", ""), 1, 14))
			local car: any = { uid = uid, model = model, color = (def.colors or { "#1a1a1a" })[1], upgrades = { engine = 0, turbo = 0, tires = 0, weight = 0 } }
			if c then
				car = (require(ReplicatedStorage.Shared.CrewPaint) :: any).put(car, c)
			end
			table.insert(cars, car)
			require(Game.store).useGame.setState({ cars = cars })
			st.toast(`🚗 New car: {def.name}!`)
		end)
		return true
	end,
})
Boosts.KNOWS.hq = (require(script.HQDesk) :: any).KNOWS
-- Something the whole crew did: everyone in it who's here hears it, and it goes in the crew's news.
;(QuestHooks :: any).crewHear = function(crewId: string, icon: string, text: string, news: string)
	local c = crews:crew(crewId)
	local by: Player? = nil
	for uid in if c then c.members else {} do
		local other = Players:GetPlayerByUserId(tonumber(uid) or 0)
		if other and towns:isOpen(other.UserId) then
			by = by or other
			towns:_with(other.UserId, function(st: any)
				st.toast(text)
			end)
			push(other)
		end
	end
	if by then
		pcall(crewNews.add, crewNews, crewId, by.UserId, nameOfPlayer(by.UserId), icon, news)
	end
end
-- The crews' three missions a week (server/CrewMissions).
;(QuestHooks :: any).missions = (require(script.CrewMissions) :: any).new({
	plain = function(name: string): any
		return DataStoreService:GetDataStore(name)
	end,
	clock = os.time,
	hq = (QuestHooks :: any).hq.deps.hq,
	weeks = function(): (string, string)
		return CrewGoals.weeks(os.time())
	end,
	crewOf = function(userId: number): (string?, boolean)
		return crews:mineId(userId)
	end,
	active = function(crewId: string): number?
		local c = crews:crew(crewId)
		return if c then Crews.active(c, os.time(), leaders.week()) else nil
	end,
	done = function(crewId: string, mission: any, all: boolean)
		(QuestHooks :: any).crewHear(crewId, mission.icon, if all then "🎯 All three crew missions done! 30,000 coins for the HQ fund" else `{mission.icon} Crew mission done! 10,000 coins for the HQ fund`, if all then "finished all three crew missions" else "finished a crew mission")
	end,
})
task.spawn(function()
	while true do
		task.wait(60)
		pcall((QuestHooks :: any).missions.flush, (QuestHooks :: any).missions)
	end
end)
-- A crew's tag over its members' heads, and its colours on their cars (server/CrewTags).
;(QuestHooks :: any).crewTags = (require(script.CrewTags) :: any).new({
	towns = towns,
	store = require(Game.store),
	save = function(userId: number)
		local player = Players:GetPlayerByUserId(userId)
		if player then
			push(player)
		end
		task.spawn(saveId, userId)
	end,
})
-- Crew Row in Velora (server/CrewRow): the crews' warehouses, and hanging out in them.
;(QuestHooks :: any).crewRow = (require(script.CrewRow) :: any).new({
	hq = (QuestHooks :: any).hq.deps.hq,
	clock = os.time,
	facts = function(c: any): any
		local out: any = { trophies = {} }
		local history = crewBattles:history(c.id)
		local record, league = CrewBattles.record(history)
		out.trophies.wins = record.wins
		-- (A league once they've raced a war.)
		out.trophies.league = if #history > 0 then league.name else nil
		local x = crewBattles:battleOf(c.id)
		if x then
			local v = crewBattles:view(x, c.id, 0)
			out.war = { us = v.us.score, them = v.them.score, emblem = v.them.emblem, color = v.them.color }
			local top = v.us.members[1]
			out.lift = top and top.points > 0 and top.id or nil
		end
		return out
	end,
})
-- Top HQs: likes, visits and the week's board (server/TopHQs).
;(QuestHooks :: any).topHQs = (require(script.TopHQs) :: any).new({
	plain = function(name: string): any
		return DataStoreService:GetDataStore(name)
	end,
	ordered = function(name: string): any
		return DataStoreService:GetOrderedDataStore(name)
	end,
	clock = os.time,
	hq = (QuestHooks :: any).hq.deps.hq,
	weeks = function(): (string, string)
		return CrewGoals.weeks(os.time())
	end,
	crew = function(id: string): any?
		return (crews:crew(id))
	end,
	won = function(id: string, place: number, coins: number)
		local nth = if place == 1 then "1st" elseif place == 2 then "2nd" else "3rd"
		;(QuestHooks :: any).crewHear(id, "👑", `👑 Your HQ came {nth} in last week's Top HQs! {coins // 1000},000 coins for the fund`, `came {nth} in Top HQs`)
	end,
})
;(QuestHooks :: any).crewRow:start({
	guest = function(userId: number, c: any?): string?
		return (QuestHooks :: any).topHQs:guest(userId, c)
	end,
	stand = function(player: Player, spot: any): (boolean, string?)
		local character = player.Character
		if not slotOf(player) or not character then
			return false, "claim first"
		end
		if GetIn.racing(player) or player:GetAttribute("InDerby") == true then
			return false, "finish race"
		end
		local t = os.clock()
		local last = player:GetAttribute("PlaceTravelAt") :: number?
		if last and t - last < 3 then
			return false, "too soon"
		end
		player:SetAttribute("PlaceTravelAt", t)
		-- (Velora is built on each screen: a little over the floor, to land on it.)
		local at = Vector3.new(spot.x, spot.y + 4, spot.z)
		pcall(function()
			player:RequestStreamAroundAsync(at, 10)
		end)
		if not player.Parent or player.Character ~= character then
			return false, "try again"
		end
		Drive.set(player, false)
		;(QuestHooks :: any).visiting(player)
		character:PivotTo(CFrame.new(at) * CFrame.Angles(0, spot.yaw, 0))
		return true, nil
	end,
	canHang = function(userId: number): boolean
		return (QuestHooks :: any).hq:canHang(userId, os.date("!%Y-%m-%d"))
	end,
	hung = function(userId: number)
		if (QuestHooks :: any).hq:hung(userId, os.date("!%Y-%m-%d")) then
			QuestHooks.news(userId, "🏠", "hung out at the HQ")
		end
	end,
	plan = function(player: Player)
		if (QuestHooks :: any).plan then
			(QuestHooks :: any).plan(player)
		end
	end,
	no = function(player: Player, why: string)
		local words = if why == "hq not yours" then "📸 Only this crew can take photos here" elseif why == "hq camera" then "📸 The camera needs a moment" elseif why == "hq nobody" then "📸 Nobody was on the emblem" else "📸 That didn't come out. Try again"
		if towns:isOpen(player.UserId) then
			towns:_with(player.UserId, function(st: any)
				st.toast(words)
			end)
			push(player)
		end
	end,
	snapped = function(by: number, c: any, photo: any)
		pcall(crewNews.add, crewNews, c.id, by, nameOfPlayer(by), "📸", "took a new crew photo")
		for _, w in photo.who do
			local other = Players:GetPlayerByUserId(w.id)
			if other and towns:isOpen(w.id) then
				towns:_with(w.id, function(st: any)
					st.toast("📸 You're on the wall! It's over the door")
				end)
				push(other)
			end
		end
	end,
})

-- Squads, and crew showdowns at the raceway (server/TeamUp).
;(QuestHooks :: any).teamUp = (require(script.TeamUp) :: any).start(remotes, {
	pitch = World.PITCH,
	crewOf = function(userId: number): any?
		local id = crews:mineId(userId)
		return if id then (crews:crew(id)) else nil
	end,
	crew = function(id: string): any?
		return (crews:crew(id))
	end,
	name = nameOfPlayer,
	racing = GetIn.racing,
	grid = function(player: Player): boolean
		return slotOf(player) ~= nil and (QuestHooks :: any).raceGrid(player)
	end,
	found = function(player: Player, id: string): boolean
		return Prefs.hasFound(player, id) == true
	end,
	toast = function(player: Player, text: string)
		if towns:isOpen(player.UserId) then
			towns:_with(player.UserId, function(st: any)
				st.toast(text)
			end)
			push(player)
		end
	end,
	pay = function(userId: number, won: boolean): number
		return (QuestHooks :: any).hq:dueled(userId, os.date("!%Y-%m-%d"), won)
	end,
	finished = function(userId: number, won: boolean)
		QuestHooks.crewAct(userId, "gp", won)
	end,
	over = function(won: any, lost: any, score: any)
		(QuestHooks :: any).crewHear(won.id, "🏁", `🏁 Showdown won! {math.max(score.a, score.b)} to {math.min(score.a, score.b)} against {lost.name}`, `won a showdown against {lost.name}`)
	end,
})

-- Invite rewards (server/Invites): a new player who joined from a friend's game invite counts as
-- theirs, and both get gems once the new player reaches level 10.
local invites = Invites.new({
	plain = function(name: string): any
		return DataStoreService:GetDataStore(name)
	end,
})
-- Players whose own reward has been looked at this session (at level 10 or more).
local inviteChecked: { [number]: boolean } = {}
local function payInvites(player: Player)
	local userId = player.UserId
	if not towns:isOpen(userId) then
		return
	end
	local level = towns:save(userId).level or 1
	local mine = 0
	if level >= Invites.INVITE_LEVEL and not inviteChecked[userId] then
		inviteChecked[userId] = true
		mine = invites:reached(userId, level)
	end
	local theirs = invites:claim(userId)
	if mine + theirs <= 0 or not towns:isOpen(userId) then
		return
	end
	towns:_with(userId, function(s: any)
		(require(Game.store) :: any).useGame.setState({ bucks = (s.bucks or 0) + mine + theirs })
		if mine > 0 then
			s.toast(`🎁 +{mine} Gems for reaching level {Invites.INVITE_LEVEL}`)
		end
		if theirs > 0 then
			s.toast(`🎁 +{theirs} Gems! A friend you invited reached level {Invites.INVITE_LEVEL}`)
		end
	end)
	push(player)
end

-- Top Towns prizes (server/Ratings.PRIZES): last week's top ten towns, paid when the owner is here
-- (on joining, or when the Hall of Fame refreshes), once a week. Last week's #1 also wears the
-- "Town of the Week" title over their head all this week.
-- (One table: the server script is at Luau's 200-local limit.)
local townPrize = { checked = {} :: { [number]: string }, hooked = {} :: { [Player]: boolean }, notes = 0 }
Players.PlayerRemoving:Connect(function(player)
	townPrize.hooked[player] = nil
end)
function townPrize.title(player: Player)
	local character = player.Character
	local head = character and (character:FindFirstChild("Head") or character:WaitForChild("Head", 10))
	if not head then
		return
	end
	local old = head:FindFirstChild("TownTitle")
	if not player:GetAttribute("TownOfWeek") then
		if old then
			old:Destroy()
		end
		return
	end
	if old then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "TownTitle"
	-- Size, height and distance come from HeadTitles.stack.
	gui.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.LuckiestGuy
	label.TextScaled = true
	label.Text = "👑 Town of the Week"
	label.TextColor3 = Color3.fromHex("#ffb300")
	label.TextStrokeColor3 = Color3.fromHex("#3e2300")
	label.TextStrokeTransparency = 0
	label.Parent = gui
	gui.Parent = head
	pcall(function()
		(require(ReplicatedStorage.Shared:WaitForChild("HeadTitles")) :: any).stack(head)
	end)
end
-- Pays a Top Towns prize into the town: gems, the car (or its gems if they have it), free crates.
function townPrize.pay(userId: number, week: string, place: number, prize: Ratings.Prize)
	towns:_with(userId, function(s: any)
		local data = require(Game.data) :: any
		local change: { [string]: any } = { updatedAt = now() }
		local gems = prize.bucks
		local got = {}
		if prize.car then
			local def = data.carDef(prize.car)
			local owned = false
			for _, c in s.cars or {} do
				if c.model == prize.car then
					owned = true
				end
			end
			if def and not owned then
				local cars = table.clone(s.cars or {})
				local uid = "t" .. string.lower(string.sub(string.gsub(HttpService:GenerateGUID(false), "-", ""), 1, 14))
				table.insert(cars, { uid = uid, model = prize.car, color = (def.colors or { "#eceff1" })[1], upgrades = { engine = 0, turbo = 0, tires = 0, weight = 0 } })
				change.cars = cars
				table.insert(got, def.name)
			else
				gems += prize.carBucks or 0
			end
		end
		change.bucks = (s.bucks or 0) + gems
		if prize.crates then
			local free = table.clone(s.freeCrates or {})
			for id, n in prize.crates do
				-- The prefix picks the crate (game/cups.ts freeCrateOf, shared/Generous).
				local prefix = if id == "diamond" then Generous.DIAMOND_PREFIX .. "towns" else "arcade:towns"
				for i = 1, n do
					table.insert(free, `{prefix}-{week}-{i}-{HttpService:GenerateGUID(false)}`)
				end
				table.insert(got, if n > 1 then `{n} {if id == "diamond" then "Diamond" else "Gold"} Crates` else `{if id == "diamond" then "Diamond" else "Gold"} Crate`)
			end
			change.freeCrates = free
		end
		(require(Game.store) :: any).useGame.setState(change)
		table.insert(got, 1, `{gems} Gems`)
		if prize.aura then
			table.insert(got, "the Town Crown aura")
		end
		if prize.trophy then
			table.insert(got, "the Top Town Trophy")
		end
		-- What went in, for the prize card (client/Popups/TownPrize): the car (if given), gems, crates.
		local player = Players:GetPlayerByUserId(userId)
		if player then
			townPrize.notes += 1
			player:SetAttribute("TownPrize", `{townPrize.notes}|{place}|` .. HttpService:JSONEncode({
				car = if change.cars then prize.car else nil,
				bucks = gems,
				crates = prize.crates,
				title = prize.title == true,
				aura = prize.aura,
				trophy = prize.trophy,
				keep = prize.keep,
			}))
		end
		s.toast(if place > 0 then `🏆 Your town was #{place} in last week's Top Towns! +{table.concat(got, ", ")}` else `🏘️ Thanks for playing Top Towns last week! +{table.concat(got, ", ")}`)
	end)
end
-- What 1st keeps for good (Kegan 2026-12-21): the Town Crown aura (worn at once), the Top Town
-- Trophy and the "Top Town Champion" title, each given once. Tried on every join while they're
-- last week's #1 (and waits up to a minute for their rolls and events to load), so nothing is lost
-- if those weren't loaded when the prize was paid.
function townPrize.keep(userId: number, prize: Ratings.Prize)
	if not (prize.aura or prize.trophy) then
		return
	end
	task.spawn(function()
		for _ = 1, 30 do
			local r = (QuestHooks :: any).rolls
			local ev = (QuestHooks :: any).events
			local rollsOk = not prize.aura or (r and r:has(userId))
			local eventsOk = not prize.trophy or (ev and ev.recs[userId])
			if rollsOk and eventsOk then
				if prize.aura and not r.records[userId].auras[prize.aura] then
					if r:grantAura(userId, prize.aura) then
						pcall(r.wear, r, userId, prize.aura)
					end
				end
				if prize.trophy then
					pcall(ev.award, ev, userId, prize.trophy, prize.keep)
				end
				return
			end
			if not Players:GetPlayerByUserId(userId) then
				return
			end
			task.wait(2)
		end
	end)
end
local function payTownPrize(player: Player)
	local userId = player.UserId
	if not towns:isOpen(userId) or not views[player] then
		return
	end
	local week = lastWeek()
	if townPrize.checked[userId] == week then
		return
	end
	local rows = ratings:top(week, Ratings.PAID)
	-- The title: last week's #1, all this week.
	local champ = rows[1] ~= nil and rows[1].id == userId
	player:SetAttribute("TownOfWeek", if champ then week else nil)
	if not townPrize.hooked[player] then
		townPrize.hooked[player] = true
		player.CharacterAdded:Connect(function()
			task.spawn(townPrize.title, player)
		end)
	end
	task.spawn(townPrize.title, player)
	-- (An empty board may just be one that couldn't be read: looked at again next time.)
	if #rows > 0 then
		townPrize.checked[userId] = week
	end
	for _, r in rows do
		if r.id == userId then
			local top = Ratings.prizeOf(r.place)
			if top then
				townPrize.keep(userId, top)
			end
			local prize = ratings:claimPrize(week, userId, r.place)
			if prize and towns:isOpen(userId) then
				townPrize.pay(userId, week, r.place, prize)
				saveId(userId)
				push(player)
			end
			return
		end
	end
	-- Not in the top ten: a prize for taking part, for JOIN_POINTS or more last week.
	if Ratings.JOIN and ratings:mine(week, userId).points >= Ratings.JOIN_POINTS then
		townPrize.checked[userId] = week
		local prize = ratings:claimPrize(week, userId, 0)
		if prize and towns:isOpen(userId) then
			townPrize.pay(userId, week, 0, prize)
			saveId(userId)
			push(player)
		end
	end
end

-- When each player joined (os.clock), for the town's own time in LoadInfo (claim).
local joinClock: { [Player]: number } = {}
Players.PlayerRemoving:Connect(function(player)
	joinClock[player] = nil
end)
local function joinPlayer(player: Player)
	-- How long each step of their join takes on the server (LoadInfo; the loading screen shows it
	-- to the owner): how old this server was, the save read and its tries, the town opening.
	local joinAt = os.clock()
	local function note(text: string)
		local was = player:GetAttribute("LoadInfo")
		player:SetAttribute("LoadInfo", (if type(was) == "string" then was .. " · " else "") .. text)
	end
	note(`server {math.floor(joinAt - BOOT)}s old`)
	-- Their town was up as an away town for visitors: it goes, before their real one opens.
	local awayTown = away:of(player.UserId)
	if awayTown then
		clearAway(awayTown.plot)
		towns:close(player.UserId)
	end
	task.spawn(policies.load, policies, player)
	-- What friends left in the mail, checked now and then (other servers can't tell this one).
	task.spawn(function()
		while player.Parent do
			pcall(mailCount, player.UserId)
			task.wait(120)
		end
	end)
	-- Whether Roblox lets this player chat: the HUD's CHAT button only shows when it does.
	task.spawn(function()
		local ok, can = pcall(TextChatService.CanUserChatAsync, TextChatService, player.UserId)
		player:SetAttribute("CanChat", ok and can == true)
	end)
	local ok, data, receipts = pcall(saves.load, saves, player.UserId)
	if not ok then
		local failure = if type(data) == "table" then data else { reason = "failed", message = tostring(data) }
		warn(`[Cartopia] {failure.message}`)
		if RunService:IsStudio() and failure.reason ~= "locked" then
			-- Testing in Studio without saves: play on a fresh town that is never written.
			warn("[Cartopia] Saves are off, so this town won't be saved. To test saving, publish the place and turn on Game Settings > Security > Enable Studio Access to API Services.")
			data = nil
		elseif failure.reason == "locked" then
			player:Kick("Your town is still open on another server. Please try again in a minute.")
			return
		else
			player:Kick("Couldn't load your town right now. Please try again in a minute.")
			return
		end
	end
	if not player.Parent then -- left while loading: just let the lock go
		saves:write(player.UserId, data, true)
		return
	end
	note(string.format("save %.1fs (%d tries)", os.clock() - joinAt, saves:triesOf(player.UserId) or 0))
	purchases:load(player.UserId, receipts)
	boosts:load(player.UserId, saves:boostsOf(player.UserId))
	if homes then
		local savedBoosts = saves:boostsOf(player.UserId)
		homes:load(player.UserId, if type(savedBoosts) == "table" then savedBoosts.home else nil)
		;(QuestHooks :: any).hq:load(player.UserId, if type(savedBoosts) == "table" then savedBoosts.hq else nil)
	end
	showBoosts(player)
	local newPlayer = data == nil
	-- (Their Sparkplug Customs builds first, so those cars draw as the town opens.)
	pcall((require(ReplicatedStorage.Shared.CustomCars) :: any).fromSave, data, true)
	local opened, openErr = pcall(towns.open, towns, player.UserId, data)
	if not opened then
		-- Their save couldn't be opened: let the lock go without writing anything (their save stays
		-- as it is) and say why, rather than leave them on the loading screen for good.
		warn(`[Cartopia] opening {player.Name}'s town: {openErr}`)
		pcall(saves.release, saves, player.UserId)
		player:Kick(`Couldn't open your town (your save is safe). Please tell the developer: {string.sub(tostring(openErr), 1, 160)}`)
		return
	end
	note(string.format("open %.1fs", os.clock() - joinAt))
	-- In a new server: their own town's 3D shapes before the rest of the game's (claim draws it once
	-- they're in).
	if not meshesReady then
		pcall(function()
			TownView.fetchFirst(towns:snapshot(player.UserId).save)
		end)
	end
	-- Their cars' mod and custom-panel meshes, loading from now: the town is drawn with them the
	-- first time, before the loading screen lifts. (In a server that hadn't loaded them yet, every
	-- modded car was drawn plain and then drawn again once its meshes came in: ~5,400 parts arriving
	-- in the 2 s after the lift for a 60-car save, Studio 2026-12-26.)
	local modLoads = { n = 0 }
	pcall(function()
		local Panels = require(ReplicatedStorage.Shared.Models.Panels) :: any
		local seen: { [string]: boolean } = {}
		for _, car in towns:snapshot(player.UserId).save.cars or {} do
			local model = type(car) == "table" and car.model
			if type(model) == "string" and not seen[model] and ((type(car.mods) == "table" and #car.mods > 0) or Panels.key(car.panels) ~= "") and not Builder.modsReady(model) then
				seen[model] = true
				modLoads.n += 1
				task.spawn(function()
					pcall(Builder.loadFor, model, 8)
					modLoads.n -= 1
				end)
			end
		end
	end)
	QuestHooks.flush(player.UserId)
	pcall(crewPoints, player.UserId)
	-- Joined from a friend's invite with no town yet: theirs (server/Invites). Then any invite
	-- gems waiting, now and every couple of minutes (other servers can't tell this one).
	task.spawn(function()
		local okJoin, join = pcall(player.GetJoinData, player)
		local ref = if okJoin and type(join) == "table" then tonumber(join.ReferredByPlayerId) else nil
		pcall(invites.arrive, invites, player.UserId, ref, newPlayer)
		pcall(payCrewChests, player)
		pcall(checkPasses, player)
		-- Their crew's chat channel, checked now and then (crews change on other servers too).
		task.spawn(function()
			while player.Parent do
				pcall(syncCrewChat, player)
				task.wait(60)
			end
		end)
		while player.Parent do
			pcall(payInvites, player)
			pcall(payTownPrize, player)
			task.wait(120)
		end
	end)
	-- How long they were away (since their save was last written): the welcome back shows it, and
	-- two days or more turns on double pay for the next few races, as the web's noteAway.
	local seen = saves:lastSeen(player.UserId)
	if seen then
		local away = math.max(0, (os.time() - seen) * 1000)
		player:SetAttribute("AwayMs", away)
		pcall(towns.run, towns, player.UserId, "noteAway", away)
	end
	-- Their own race car on their loading screen.
	pcall(function()
		local save = towns:snapshot(player.UserId).save
		local car = (require(Game.raceCar) :: any).raceCarOf(save.cars or {}, save.raceCar)
		Splash.forPlayer(player, car and car.model, car and car.color)
	end)
	if not player.Parent then
		return
	end
	push(player, true)
	if homes then
		pcall(homes.opened, homes, player)
		task.spawn(pcall, (QuestHooks :: any).hq.settle, (QuestHooks :: any).hq, player.UserId)
	end
	-- Everyone's plot is picked for them as they join (server/AutoPlot; Kegan 2026-12-26: press
	-- Play and land in your finished town, new players too), so the loading screen lifts straight
	-- into their town, built once. Only if no plot can be claimed at all do they get the picker
	-- (Popups/Claim), so nobody is ever left on the loading screen.
	joinClock[player] = joinAt
	-- (The mod meshes above: at most 8 s more, usually already in by now.)
	local modsFrom = os.clock()
	while modLoads.n > 0 and os.clock() - modsFrom < 8 and player.Parent do
		task.wait(0.1)
	end
	if os.clock() - modsFrom > 0.05 then
		note(string.format("car mods %.1fs", os.clock() - modsFrom))
	end
	if not (require(script.AutoPlot) :: any).place(player) then
		-- (Their plot is taken but their town can't be drawn: picking another wouldn't help. The
		-- handler below tells them why, their save as it was.)
		if slotOf(player) then
			error("the town couldn't be drawn")
		end
		note(string.format("plot picker %.1fs", os.clock() - joinAt))
		if not player.Parent then
			return
		end
		player:SetAttribute("NeedsPlot", true)
	end
	spawnAt(player)
	player.CharacterAdded:Connect(function(character)
		task.wait()
		spawnAt(player)
		character:WaitForChild("Head", 10)
		pcall((QuestHooks :: any).crewTags.again, (QuestHooks :: any).crewTags, player)
	end)
end
Players.PlayerAdded:Connect(function(player)
	-- Anything that goes wrong opening their town ends with them told why, never on the loading
	-- screen for good (it waits for the town with no time limit).
	local ok, err = pcall(joinPlayer, player)
	if not ok then
		warn(`[Cartopia] {player.Name} joining: {err}`)
		if player.Parent and player:GetAttribute("NeedsPlot") ~= true and player:GetAttribute("TownReady") ~= true then
			player:Kick(`Couldn't open your town (your save is safe). Please tell the developer: {string.sub(tostring(err), 1, 160)}`)
		end
	end
end)

-- Web codes tried per player this session, and when last: a code can't be guessed by trying.
local linkTries: { [Player]: { n: number, at: number } } = {}
-- When each player last asked for a visitor (Visitor "next"), and how often they may.
local visitorAsked: { [Player]: number } = {}
local VISITOR_ASK_GAP = 5
-- Rate limit: a burst of 20 actions, refilling 10 a second.
local budget: { [Player]: { n: number, at: number } } = {}
local function allow(player: Player): boolean
	local b = budget[player] or { n = 20, at = os.clock() }
	b.n = math.min(20, b.n + (os.clock() - b.at) * 10)
	b.at = os.clock()
	budget[player] = b
	if b.n < 1 then
		return false
	end
	b.n -= 1
	return true
end

Players.PlayerRemoving:Connect(function(player)
	-- Counted as a write from here, so a server closing behind its last player waits for it.
	writing += 1
	-- First, so a double-or-nothing rematch left half way is settled in the save.
	races:close(player.UserId)
	duels:leave(player.UserId)
	inviteChecked[player.UserId] = nil
	-- (After the last save, which counted their last crew points.)
	task.defer(function()
		crewSeen[player.UserId] = nil
		crewBadges[player.UserId] = nil
	end)
	crewChat:forget(player.UserId)
	karts:close(player.UserId)
	parties:forget(player.UserId)
	arcade:close(player.UserId)
	visitors:close(player.UserId)
	visitorAsked[player] = nil
	linkTries[player] = nil
	save(player, true)
	pcall((QuestHooks :: any).missions.flush, (QuestHooks :: any).missions, player.UserId)
	;(QuestHooks :: any).topHQs:forget(player.UserId)
	writing -= 1
	towns:close(player.UserId)
	purchases:forget(player.UserId)
	boosts:forget(player.UserId)
	if homes then
		homes:forget(player.UserId)
		;(QuestHooks :: any).hq:forget(player.UserId)
		;(QuestHooks :: any).crewTags:forget(player.UserId)
	end
	policies:forget(player.UserId)
	if views[player] then
		views[player]:destroy()
		views[player] = nil
	end
	for i, p in slots do
		if p == player then
			slots[i] = nil
			World.setOwner(world, i, nil)
		end
	end
	sent[player] = nil
	budget[player] = nil
	leaving[player] = nil
	visitSince[player] = nil
	social:forget(player.UserId)
	-- Anyone visiting their town is just on an empty plot now.
	for _, other in Players:GetPlayers() do
		if other:GetAttribute("Visiting") == player.UserId then
			other:SetAttribute("Visiting", nil)
			other:SetAttribute("Helped", nil)
		end
	end
end)

-- Names players type that others can see (a town's name, a restored car's plate), by action and
-- argument: Roblox's text filter runs on them before the town keeps them.
-- Each can change once a minute (Guard.typed; Kegan 2026-12-28).
-- (One table: this script is at Luau's limit of 200 locals.)
local TYPED = {
	arg = { renameTown = 1, collectRestored = 1 } :: { [string]: number },
	what = { renameTown = "town", collectRestored = "plate" } :: { [string]: string },
	wait = Guard.typed(),
	why = (require(ReplicatedStorage.Shared.NameWait) :: any).why,
}
-- Nil when this text may go to the filter now, else why not (the seconds left).
function TYPED.early(player: Player, what: string, text: string): string?
	if not text:match("%S") then
		return nil
	end
	local left = TYPED.wait.take(player.UserId, what, text, os.clock())
	return if left > 0 then TYPED.why(left) else nil
end
local function filtered(player: Player, text: string): string?
	if not text:match("%S") then
		return text
	end
	local ok, result = pcall(function()
		return TextService:FilterStringAsync(text, player.UserId):GetNonChatStringForBroadcastAsync()
	end)
	return if ok then result else nil
end

-- Players whose car trade is being written (server/Trades, the commit below): their town takes no
-- actions until it's done, so a car can't be sold or scrapped after the other side was given a copy.
local tradeLock: { [number]: boolean } = {}
act.OnServerInvoke = function(player: Player, name: any, ...: any)
	if not towns:isOpen(player.UserId) or leaving[player] then
		return false, "town not loaded"
	end
	if not allow(player) then
		return false, "slow down"
	end
	local args = table.pack(...)
	local ok, why = Towns.check(name, args, args.n)
	if not ok then
		return false, why
	end
	-- The Inferno theme is the Catacombs' prize (shared/Inferno): only theirs once it's conquered.
	if (name == "setCityTheme" and args[1] == "inferno") or (name == "setBuildingTint" and args[2] == "inferno") then
		if not (require(ReplicatedStorage.Shared.Inferno) :: any).unlocked(player) then
			return false, "locked"
		end
	end
	local typed = TYPED.arg[name]
	if typed and type(args[typed]) == "string" then
		local early = TYPED.early(player, TYPED.what[name], args[typed])
		if early then
			return false, early
		end
		local clean = filtered(player, args[typed])
		if not clean then
			return false, "filter"
		end
		-- (A town name Roblox hides comes back as ####: say so rather than call the town that.)
		if name == "renameTown" and clean ~= args[typed] then
			return false, "town name hidden"
		end
		args[typed] = clean
	end
	if tradeLock[player.UserId] then
		return false, "busy"
	end
	-- A paint job in one of the story's own colours (Cruz Orange): the web's paintCar doesn't know
	-- them (server/StoryPaint; open once its chapter's done).
	if name == "paintCar" and (require(script.StoryPaint) :: any).ours(args[2]) then
		local quests = require(ReplicatedStorage.Shared.SideQuests) :: any
		local rank = player:GetAttribute("AfterDarkRank")
		local done, why = (require(script.StoryPaint) :: any).paint(towns, player.UserId, args[1], args[2], quests.decode(player:GetAttribute("SideQuests") :: any), if type(rank) == "number" then rank else 0)
		if done then
			saveId(player.UserId)
			push(player)
		end
		return done == true, why
	end
	local collecting = name == "collectAll" or name == "tapBuilding"
	local coinsBefore = if collecting then (towns.states[player.UserId] or {}).coins else nil
	local carsBefore = (towns.states[player.UserId] or {}).cars
	local ran, result = pcall(towns.run, towns, player.UserId, name, table.unpack(args, 1, args.n))
	if not ran then
		warn(`[Cartopia] {player.Name} {name}: {result}`)
		return false, "error"
	end
	-- (A car in crew colours that's had work done: shared/CrewPaint.after.)
	if carsBefore and carsBefore ~= (towns.states[player.UserId] or {}).cars then
		pcall((QuestHooks :: any).crewTags.after, (QuestHooks :: any).crewTags, player.UserId, carsBefore)
	end
	-- Collecting from businesses counts for the events (shared/EventDefs).
	if collecting and (QuestHooks :: any).events and type(coinsBefore) == "number" and ((towns.states[player.UserId] or {}).coins or 0) > coinsBefore then
		pcall((QuestHooks :: any).events.count, (QuestHooks :: any).events, player.UserId, "collects", 1)
	end
	push(player)
	return true, result
end

raceRemote.OnServerInvoke = function(player: Player, op: any, arg: any)
	if not towns:isOpen(player.UserId) then
		return false, "town not loaded"
	end
	if not allow(player) then
		return false, "slow down"
	end
	-- A live race's finish: the server's replay of this run, then the other racer's (waited for
	-- here, outside the town), for the race mode "live" to call it.
	local live = races.pending[player.UserId]
	-- A race run on the Cartopia Dragway: its lane, for the time on the finish gantry.
	local dragLane = if op == "finish" and live and live.extra then live.extra.dragway else nil
	if op == "finish" and live and live.mode == "live" then
		local DragRace = require(ReplicatedStorage.Shared.DragRace) :: any
		local myTime = math.huge
		if DragRace.valid(arg) then
			myTime = DragRace.times(DragRace.replay(live.spec, arg))
		end
		local _, vs = duels:racing(player.UserId)
		live.extra.their = duels:finish(player.UserId, myTime)
		-- A live win counts for the winner's crew battle (more against the rival crew).
		if vs and myTime < live.extra.their then
			task.spawn(pcall, function()
				local id = crews:mineId(player.UserId)
				if id and crewBattles:live(player.UserId, id, player.DisplayName, vs, crews:mineId(vs)) > 0 then
					crewBattles:scoredFor(player.UserId, id)
				end
			end)
		end
	end
	local ran, result, why = pcall(function(): (any, any)
		if op == "rivals" then
			return races:quickRivals(player.UserId), nil
		elseif op == "campaign" then
			return races:campaign(player.UserId), nil
		elseif op == "rows" then
			return races:rows(player.UserId), nil
		elseif op == "list" and type(arg) == "table" then
			return races:list(player.UserId, arg.mode, arg.which), nil
		elseif op == "act" and type(arg) == "table" then
			return races:act(player.UserId, arg.mode, arg.which)
		elseif op == "start" and type(arg) == "table" then
			if inLapRace(player.UserId) then
				return nil, "Finish your race first"
			end
			local res, why = races:start(player.UserId, arg.mode, arg.which)
			-- A lap race: the car goes to the grid (server/LapRaces) before the answer.
			if res and res.lap and lapRaces then
				-- (Not in the middle of a time trial, a Grand Prix or a licence test.)
				if trials:running(player.UserId) ~= nil or (grandPrix ~= nil and grandPrix.running(player.UserId)) or (licences ~= nil and licences.running(player.UserId)) then
					races:dropLap(player.UserId, true)
					return nil, "Finish your race first"
				end
				local ok, err = lapRaces.begin(player, res)
				if not ok then
					return nil, err
				end
			end
			return res, why
		elseif op == "finish" then
			return races:finish(player.UserId, arg)
		elseif op == "duel" and type(arg) == "number" then
			-- Challenges another player here to a live drag race (server/Duels).
			local id, why = duels:challenge(player.UserId, arg)
			return if id then { id = id } else nil, why
		elseif op == "duelAnswer" and type(arg) == "table" and type(arg.id) == "string" then
			local id, why = duels:answer(player.UserId, arg.id, arg.yes == true)
			return if id then { id = id } else nil, why
		elseif op == "duelCancel" then
			duels:cancel(player.UserId)
			return true, nil
		elseif op == "duelList" then
			local ids = {}
			for _, other in Players:GetPlayers() do
				table.insert(ids, other.UserId)
			end
			return duels:others(player.UserId, ids), nil
		elseif op == "duelInvites" then
			return duels:invitesFor(player.UserId), nil
		elseif op == "duelLeave" then
			duels:leave(player.UserId)
			return true, nil
		elseif op == "kartStart" and type(arg) == "table" then
			return karts:start(player.UserId, arg.kind, arg.which)
		elseif op == "kartFinish" then
			return karts:finish(player.UserId, arg)
		elseif op == "partyList" then
			return parties:list(player.UserId), nil
		elseif op == "partyOpen" then
			return parties:open(player.UserId)
		elseif op == "partyJoin" then
			return parties:join(player.UserId, arg)
		elseif op == "partyLeave" then
			parties:leave(player.UserId)
			return true, nil
		elseif op == "partyGo" then
			return parties:go(player.UserId)
		elseif op == "partyFinish" then
			return parties:finish(player.UserId, arg)
		end
		return nil, "not a race"
	end)
	if not ran then
		warn(`[Cartopia] {player.Name} race {op}: {result}`)
		return false, "error"
	end
	if op == "start" or op == "finish" or op == "act" or op == "kartStart" or op == "kartFinish" or op == "partyFinish" then
		push(player)
	end
	if dragLane and type(result) == "table" and type(result.myTime) == "number" then
		local kmh = if type(result.top) == "number" then (require(Game.race) :: any).kmh(result.top) else nil
		pcall(DragLanes.showTime, world, dragLane, result.myTime, kmh)
	end
	if result == nil then
		return false, why
	end
	return true, result
end

arcadeRemote.OnServerInvoke = function(player: Player, op: any, a: any, b: any, c: any)
	if not towns:isOpen(player.UserId) then
		return false, "town not loaded"
	end
	if not allow(player) then
		return false, "slow down"
	end
	local ran, result, why = pcall(function(): (any, any)
		if op == "state" then
			return arcade:state(player.UserId), nil
		elseif op == "start" then
			return arcade:start(player.UserId, a, b)
		elseif op == "submit" then
			return arcade:submit(player.UserId, a, b, c)
		elseif op == "board" then
			return arcade:board(player.UserId, a)
		elseif op == "prizes" then
			return arcade:prizes(player.UserId), nil
		elseif op == "claim" then
			return arcade:claim(player.UserId, a, b)
		end
		return nil, "not an arcade call"
	end)
	if not ran then
		warn(`[Cartopia] {player.Name} arcade {op}: {result}`)
		return false, "error"
	end
	if op == "start" or op == "submit" or op == "claim" then
		push(player)
	end
	if result == nil then
		return false, why
	end
	return true, result
end

-- A car's mod meshes, for the garage pictures (each car's pack loads once for everyone).
meshRemote.OnServerInvoke = function(_player: Player, car: any)
	if type(car) ~= "string" or not Builder.has(car) then
		return false
	end
	Builder.loadFor(car)
	return true
end

crateRemote.OnServerInvoke = function(player: Player, id: any, free: any, count: any)
	if not towns:isOpen(player.UserId) then
		return false, "town not loaded"
	end
	if not allow(player) then
		return false, "slow down"
	end
	local ran, result, why = pcall(crates.open, crates, player.UserId, id, free, count)
	if not ran then
		warn(`[Cartopia] {player.Name} crate {id}: {result}`)
		return false, "error"
	end
	if id == "wheel" and result ~= nil and (QuestHooks :: any).events then
		pcall((QuestHooks :: any).events.count, (QuestHooks :: any).events, player.UserId, "dailySpins", 1)
	end
	push(player)
	if result == nil then
		return false, why
	end
	return true, result
end

-- Town visitors (server/Visitors): "next" asks for the next visitor (the one in town, a new one,
-- or { wait = seconds }), "claim" taps tourists or the mystery car for their prize, "leave" sends
-- the visitor on. Asking is held to once every few seconds on top of the usual budget.
webLinkRemote.OnServerInvoke = function(player: Player, raw: any)
	local userId = player.UserId
	if not towns:isOpen(userId) or not saves:holds(userId) then
		return false, "town not loaded"
	end
	local t = linkTries[player] or { n = 0, at = 0 }
	linkTries[player] = t
	if t.n >= 8 then
		return false, "tries"
	end
	if os.clock() - t.at < 3 then
		return false, "slow down"
	end
	local code = WebLink.clean(raw)
	if not code then
		return false, "code"
	end
	t.n += 1
	t.at = os.clock()
	if not HttpService.HttpEnabled then
		warn("[Cartopia] Web link needs Game Settings > Security > Allow HTTP Requests")
		return false, "offline"
	end
	local got, why = WebLink.claim(HttpService :: any, code, userId)
	if not got then
		return false, why
	end
	if not towns:isOpen(userId) or not player.Parent then
		return false, "town not loaded"
	end
	local here = towns:save(userId)
	local ok, err = pcall(function()
		local save = WebLink.strip(got.state, got.paid, here)
		-- Out of any race or kart party first, so nothing settles into the old town afterwards.
		races:close(userId)
		karts:close(userId)
		towns:close(userId)
		towns:open(userId, save)
	end)
	if not ok then
		warn(`[Cartopia] {player.Name} web link: {err}`)
		if not towns:isOpen(userId) then
			towns:open(userId, here)
		end
		return false, "failed"
	end
	save(player)
	push(player, true)
	return true, nil
end

visitorRemote.OnServerInvoke = function(player: Player, op: any, id: any)
	if not towns:isOpen(player.UserId) or leaving[player] then
		return false, "town not loaded"
	end
	if not allow(player) then
		return false, "slow down"
	end
	if op == "next" then
		local last = visitorAsked[player]
		if last and os.clock() - last < VISITOR_ASK_GAP then
			return false, "slow down"
		end
		visitorAsked[player] = os.clock()
		-- Not while visiting someone else's town (lib/visitors.ts ready()).
		if player:GetAttribute("Visiting") ~= nil then
			return true, { wait = 60 }
		end
	elseif op ~= "claim" and op ~= "leave" then
		return false, "not a visitor call"
	end
	if op ~= "next" and (type(id) ~= "string" or #id > 40) then
		return false, "no such visitor"
	end
	local ran, result, why = pcall(function(): (any, any)
		if op == "next" then
			return visitors:next(player.UserId)
		elseif op == "claim" then
			return visitors:claim(player.UserId, id)
		end
		return visitors:leave(player.UserId, id), nil
	end)
	if not ran then
		warn(`[Cartopia] {player.Name} visitor {op}: {result}`)
		return false, "error"
	end
	push(player)
	if result == nil then
		return false, why
	end
	return true, result
end

-- Playing together (server/Social): who's here, visiting their towns, helping, and joining a
-- friend's server.
-- (A yes is kept; a no is asked again after a minute, so two players who become friends while they
-- play can join, gift and warp to each other straight away.)
local friendsCache: { [string]: { yes: boolean, at: number } } = {}
local function areFriends(a: Player, b: number): boolean
	local key = `{math.min(a.UserId, b)}:{math.max(a.UserId, b)}`
	local c = friendsCache[key]
	if c and (c.yes or os.clock() - c.at < 60) then
		return c.yes
	end
	local ok, yes = pcall(a.IsFriendsWith, a, b)
	if not ok then
		return false
	end
	friendsCache[key] = { yes = yes == true, at = os.clock() }
	return yes == true
end

-- Who's in whose town: a player standing (or driving) on someone else's plot is visiting them,
-- which the visit banner and help bubbles follow (Popups/Visit).
local function setVisiting(player: Player, host: number?)
	-- A visit from above (visitAway) lasts only while they're in that town.
	if player:GetAttribute("AwayView") ~= nil and player:GetAttribute("AwayView") ~= host then
		player:SetAttribute("AwayView", nil)
	end
	if player:GetAttribute("Visiting") == host then
		return
	end
	player:SetAttribute("Visiting", host)
	visitSince[player] = if host then os.clock() else nil
	-- Top Towns: a different player who stays a while counts as a visitor for the town this week.
	if host and host ~= player.UserId then
		local since = visitSince[player]
		task.delay(RATE_AFTER, function()
			if player.Parent and player:GetAttribute("Visiting") == host and visitSince[player] == since then
				pcall(ratings.visit, ratings, leaders.week(), host, player.UserId)
			end
		end)
	end
	if host and host ~= player.UserId and (QuestHooks :: any).events then
		pcall((QuestHooks :: any).events.visit, (QuestHooks :: any).events, player.UserId, host)
	end
	-- The businesses they've already helped there today (the help bubbles show a tick).
	player:SetAttribute("Helped", if host then table.concat(social:helped(player.UserId, host), ",") else nil)
end
;(QuestHooks :: any).visiting = setVisiting

-- The player's car built for driving (server/Drive): the one they picked (uid: the car the
-- garage shows, client/GetIn.driveUid), if it's theirs, else their race car; nil for the stand-in.
local raceCar = require(Game.raceCar) :: any
local function carFor(player: Player, uid: string?): Model?
	local save = towns:save(player.UserId)
	local car = nil
	if type(uid) == "string" then
		for _, c in save.cars or {} do
			if c.uid == uid then
				car = c
			end
		end
	end
	car = car or raceCar.raceCarOf(save.cars or {}, save.raceCar)
	if not car then
		return nil
	end
	-- Built as getting in on foot builds it (paint, mods, skin, and the Model and PI attributes:
	-- client/CarDrive needs Model to turn the wheels, shared/CarFeel reads PI for the speed).
	local ok, model = pcall(GetIn.build, car, player)
	if ok and model then
		return model
	end
	ok, model = pcall(Builder.build, car.model, if car.color then Color3.fromHex(car.color) else nil)
	if ok and model then
		model:SetAttribute("Model", car.model)
		return model
	end
	return nil
end

-- Island Rentals (server/IslandRentals): a free buggy, jeep or tuk-tuk while on Mango Key, never in
-- the garage; handed back for their own car when they leave (the ferry home calls GetIn.unrent).
do
	local IslandRentals = require(script.IslandRentals) :: any
	local rentalOpts = {
		build = function(car: any): Model?
			return GetIn.build(car)
		end,
		ownCar = function(player: Player): Model?
			return carFor(player, nil)
		end,
		racing = function(player: Player): boolean
			return GetIn.racing(player)
		end,
		forget = function(player: Player)
			GetIn.forget(player)
		end,
		drive = function(player: Player, model: any)
			Drive.set(player, model)
		end,
	}
	local okR, errR = pcall(IslandRentals.start, remotes, rentalOpts)
	if not okR then
		warn(`Island Rentals: {errR}`)
	end
	local G = GetIn :: any
	G.unrent = function(player: Player)
		IslandRentals.giveBack(player, rentalOpts)
	end
	-- (The island races put Buggy Dunes Dash drivers in a rental buggy: server/IslandRaces.)
	G.rentals = IslandRentals
	G.rentalOpts = rentalOpts
end

-- Scrapyard Bowl, the demolition derby (server/Derby, shared/Derby, shared/DerbyRules: Kegan's plan
-- and prizes, 2026-12-25): matches on the glowing pad in the pits, in a loaner derby car; their own
-- car comes back at the end. Nobody gets out (or warps) mid-match but by LEAVE.
do
	local DerbyServer = require(script.Derby) :: any
	local racingBefore = GetIn.racing
	local okD, errD = pcall(DerbyServer.start, remotes, {
		ownCar = function(player: Player, uid: string?): Model?
			return carFor(player, uid)
		end,
		drive = function(player: Player, model: any)
			Drive.set(player, model)
		end,
		forget = function(player: Player)
			GetIn.forget(player)
		end,
		driven = function(player: Player): string?
			return GetIn.driven(player)
		end,
		busy = function(player: Player): boolean
			return racingBefore(player)
		end,
		colour = function(player: Player): string
			local save = towns:save(player.UserId)
			local uid = GetIn.driven(player)
			local pick = nil
			for _, c in save.cars or {} do
				if c.uid == uid then
					pick = c
				end
			end
			pick = pick or raceCar.raceCarOf(save.cars or {}, save.raceCar)
			local col = pick and pick.color
			return if type(col) == "string" and string.match(col, "^#%x%x%x%x%x%x$") then col else "#e53935"
		end,
		pay = function(userId: number, p: any): boolean
			if not towns:isOpen(userId) then
				return false
			end
			local okPay = pcall(towns._with, towns, userId, function(s: any)
				s.visitorPrize({ coins = p.coins, parts = 0, bucks = p.gems, xp = p.xp, seq = 0 })
			end)
			if not okPay then
				return false
			end
			saveId(userId)
			local player = Players:GetPlayerByUserId(userId)
			if player then
				push(player, true)
			end
			return true
		end,
		store = DataStoreService:GetDataStore("Derby_v1"),
		boost = function(userId: number, kind: string): number
			local ok, m = pcall(boosts.mult, boosts, userId, kind :: any)
			return if ok and type(m) == "number" then m else 1
		end,
		-- Career milestones (shared/DerbyRules.MILESTONES): titles into the events' list, the Scrap
		-- Sparks aura (Lucky Roll's auras record), the Ironjaw into their garage.
		title = function(userId: number, title: string)
			local ev = (QuestHooks :: any).events
			if ev and ev.recs[userId] and not table.find(ev.recs[userId].titles, title) then
				ev:giveTitle(userId, title)
			end
		end,
		hasTitle = function(userId: number, title: string): boolean
			local ev = (QuestHooks :: any).events
			local rec = ev and ev.recs[userId]
			-- (Not loaded: say yes, so nothing is given twice; the next visit tries again.)
			return rec == nil or table.find(rec.titles, title) ~= nil
		end,
		aura = function(userId: number, id: string): boolean
			local r = (QuestHooks :: any).rolls
			return r ~= nil and r:grantAura(userId, id)
		end,
		hasAura = function(userId: number, id: string): boolean?
			local r = (QuestHooks :: any).rolls
			local rec = r and r.records[userId]
			return if rec then (rec.auras[id] or 0) > 0 else nil
		end,
		-- (Owned already: true. No such car in the game data yet: false, and catch-up tries again
		-- next visit.)
		car = function(userId: number, id: string): boolean
			local data = require(Game.data) :: any
			local gameStore = require(Game.store).useGame
			-- (Only a car really in the game data: carDef stands in "Coming Soon" for any id.)
			local def: any = nil
			for _, c in data.CARS do
				if c.id == id then
					def = c
				end
			end
			if not towns:isOpen(userId) or not def then
				return false
			end
			local ok, got = pcall(towns._with, towns, userId, function(st: any): any
				for _, c in st.cars or {} do
					if c.model == id then
						return "owned"
					end
				end
				local cars = table.clone(st.cars or {})
				local uid = "s" .. string.lower(string.sub(string.gsub(HttpService:GenerateGUID(false), "-", ""), 1, 14))
				table.insert(cars, { uid = uid, model = id, color = (def.colors or { "#b71c1c" })[1], upgrades = { engine = 0, turbo = 0, tires = 0, weight = 0 } })
				gameStore.setState({ cars = cars, updatedAt = DateTime.now().UnixTimestampMillis })
				st.toast(`🚗 New car: {def.name}!`)
				return "new"
			end)
			if not ok then
				warn(`[Cartopia] derby car: {got}`)
				return false
			end
			if got == "new" then
				saveId(userId)
				local p = Players:GetPlayerByUserId(userId)
				if p then
					push(p, true)
				end
			end
			return true
		end,
		-- The weekly Most Wrecks board (shared/EventDefs weeks: Monday 00:00 UTC).
		week = function(): string
			local EventDefs = require(ReplicatedStorage.Shared:WaitForChild("EventDefs")) :: any
			return EventDefs.weekKey(os.time())
		end,
		boardStore = function(week: string): any
			return DataStoreService:GetOrderedDataStore(`DerbyWrecks_{week}`)
		end,
		names = DataStoreService:GetDataStore("DerbyWrecksInfo_v1"),
	})
	if okD then
		GetIn.racing = function(player: Player): boolean
			return racingBefore(player) or DerbyServer.inMatch(player)
		end
	else
		warn(`Derby: {errD}`)
	end
end

local function startDriving(player: Player, uid: string?)
	if not Drive.isDriving(player) then
		Drive.set(player, carFor(player, uid))
	end
end

-- To the raceway (server/Raceway): in their car at cf (the ground's level, facing the way to go),
-- with the land round it streamed in first so the car lands on it.
placeInCar = function(player: Player, cf: CFrame): boolean
	local character = player.Character
	if not character or not slotOf(player) then
		return false
	end
	-- (The ground there first, if the server is still building it: Landscape.prepare.)
	pcall(Landscape.prepare, cf.Position)
	pcall(function()
		player:RequestStreamAroundAsync(cf.Position, 10)
	end)
	if not player.Parent or player.Character ~= character then
		return false
	end
	setVisiting(player, nil)
	if Drive.isDriving(player) then
		-- The car comes along (it's welded to them).
		character:PivotTo(cf + Vector3.new(0, 4, 0))
	else
		character:PivotTo(cf + Vector3.new(0, 6, 0))
		startDriving(player)
	end
	return true
end

-- Where DRIVE starts in the player's own town: every town is laid out differently, so never one
-- fixed spot (the town's middle can be a building, and a car put there sank under the world).
-- The town's own road tiles, plain straight ones first, then nearest its middle; the first with
-- solid asphalt and room for a car (server/GetIn.clearSpot), nose along the road. nil: none clear.
local function townRoadSpot(player: Player): CFrame?
	local view = views[player]
	local character = player.Character
	if not (view and character) then
		return nil
	end
	local middle = view:tileToWorld(11.5, 11)
	local spots: { { cf: CFrame, top: number, rank: number } } = {}
	for key, m in view.roads do
		local asphalt = m:FindFirstChild("Asphalt")
		if not (asphalt and asphalt:IsA("BasePart")) then
			continue
		end
		-- The key holds the tile's arms (e, w, s, n) as "true"/"false" (TownView._renderRoads).
		local parts = string.split(key, "|")
		local arms = string.gsub(string.gsub(parts[5] or "", "true", "1"), "false", "0")
		local junction = parts[2] == "true"
		local alongX = string.sub(arms, 1, 1) == "1" or string.sub(arms, 2, 2) == "1"
		local alongZ = string.sub(arms, 3, 3) == "1" or string.sub(arms, 4, 4) == "1"
		local top = asphalt.Position.Y + asphalt.Size.Y / 2
		local at = Vector3.new(asphalt.Position.X, top, asphalt.Position.Z)
		-- Cars face +Z: along x means turned a quarter.
		local cf = CFrame.new(at) * (if alongX and not alongZ then CFrame.Angles(0, math.pi / 2, 0) else CFrame.identity)
		local straight = not junction and (alongX ~= alongZ)
		local d = Vector3.new(at.X - middle.X, 0, at.Z - middle.Z).Magnitude
		table.insert(spots, { cf = cf, top = top, rank = d + (if straight then 0 else 10000) })
	end
	table.sort(spots, function(a, b)
		return a.rank < b.rank
	end)
	for i = 1, math.min(#spots, 40) do
		local spot = GetIn.clearSpot(spots[i].cf, character, spots[i].top)
		if spot then
			return spot
		end
	end
	return nil
end

-- DRIVE from the town view: out onto a clear road in their own town, in their car.
local function driveFromTown(player: Player, uid: string?)
	if Drive.isDriving(player) then
		return
	end
	local character = player.Character
	local spot = townRoadSpot(player)
	if character and spot then
		GetIn.standAt(character, spot)
	elseif character then
		-- No clear road (a town with none yet): the road outside the town's gate.
		local i = slotOf(player)
		if i then
			character:PivotTo(World.gate(i) + Vector3.new(0, 6, 0))
		end
	end
	startDriving(player, uid)
end

-- Drives the player over to plot i, hostId's town: in their car, on the road outside the town.
local function driveToPlot(player: Player, i: number, hostId: number): any
	local character = player.Character
	if not character then
		return nil
	end
	character:PivotTo(World.gate(i) + Vector3.new(0, 6, 0))
	startDriving(player)
	setVisiting(player, hostId)
	return social:townInfo(player.UserId, hostId)
end

-- Drives the player over to the host's plot.
local function driveTo(player: Player, host: Player): any
	local i = slotOf(host)
	if not i then
		return nil
	end
	return driveToPlot(player, i, host.UserId)
end

-- Away towns (server/AwayTowns): a friend's or crewmate's town as they last saved it, when
-- they're offline or on another server. Read-only: opened without the save's lock, so it is never
-- written back, and anyone visiting can still lend a hand (that pays the helper, as any visit).

-- Clears the away town on plot i: its town, its drawing and its plot sign.
clearAway = function(i: number)
	local e = away:remove(i)
	if not e then
		return
	end
	if e.view then
		pcall(e.view.destroy, e.view)
	end
	-- Unless its owner has just joined and opened their own town in its place.
	if not Players:GetPlayerByUserId(e.userId) then
		towns:close(e.userId)
	end
	if not slots[i] then
		World.setOwner(world, i, nil)
	end
	for _, other in Players:GetPlayers() do
		if other:GetAttribute("Visiting") == e.userId then
			other:SetAttribute("Visiting", nil)
			other:SetAttribute("Helped", nil)
		end
		-- Looking round it from above (visitAway): back home, so nobody is left on a bare plot.
		if other:GetAttribute("AwayView") == e.userId then
			other:SetAttribute("AwayView", nil)
			if not Drive.isDriving(other) then
				spawnAt(other)
			end
		end
	end
end

-- Whether the player may see userId's town while they're away: anyone's (Kegan, 2026-12-14: every
-- Visit button, friends or not: Top Towns, Leaderboards, Meet, player cards). It is only ever read.
local function canVisitAway(player: Player, userId: number): boolean
	return userId ~= player.UserId and userId > 0 and userId == math.floor(userId)
end

-- A Roblox display name for a player who isn't here, for their plot's sign and the visit banner.
local awayNames: { [number]: string } = {}
local function nameOf(userId: number): string
	if awayNames[userId] then
		return awayNames[userId]
	end
	local ok, infos = pcall(UserService.GetUserInfosByUserIdsAsync, UserService, { userId })
	local name = if ok and type(infos) == "table" and infos[1] then infos[1].DisplayName else nil
	if type(name) ~= "string" or name == "" then
		local okName, user = pcall(Players.GetNameFromUserIdAsync, Players, userId)
		name = if okName and type(user) == "string" then user else "Driver"
	end
	awayNames[userId] = name :: string
	return name :: string
end

-- Away towns being loaded right now (one load per town at a time).
local awayLoading: { [number]: boolean } = {}

-- Drives the player to userId's away town, building it on a spare plot first if need be.
local function visitAway(player: Player, userId: number): (any?, string?)
	if not canVisitAway(player, userId) then
		return nil, "friends only"
	end
	local have = away:of(userId)
	if not have then
		if awayLoading[userId] then
			return nil, "loading"
		end
		awayLoading[userId] = true
		-- Their save, read on its own (Saves.peek: a plain GetAsync), waited on for AwayTowns.WAIT
		-- seconds at most: a slow read says try again instead of holding the visitor.
		local peeked: { any }? = nil
		task.spawn(function()
			peeked = table.pack(pcall(saves.peek, saves, userId))
			awayLoading[userId] = nil
		end)
		local start = os.clock()
		while not peeked and os.clock() - start < AwayTowns.WAIT do
			task.wait(0.2)
		end
		if not peeked then
			return nil, "loading"
		end
		while workspace:GetAttribute("ShapesReady") ~= true and os.clock() - start < 45 do
			task.wait(0.2)
		end
		local name = nameOf(userId)
		local got = peeked :: { any }
		local save, why = AwayTowns.usable(got[1], got[2])
		if not save then
			if not got[1] then
				warn(`[Cartopia] away town {userId}: {got[2]}`)
			end
			return nil, why
		end
		-- While it loaded: they may have joined this server, or its plot may have gone.
		local host = Players:GetPlayerByUserId(userId)
		if host then
			if views[host] then
				return driveTo(player, host), nil
			end
			return nil, "not here"
		end
		if not player.Parent then
			return nil, "left"
		end
		have = away:of(userId)
		if not have then
			local i, evict = away:pick(World.COUNT, function(n: number): boolean
				return slots[n] ~= nil
			end)
			if not i then
				return nil, if away:count() >= AwayTowns.MAX then "towns busy" else "no plots"
			end
			if evict then
				clearAway(i)
			end
			pcall((require(ReplicatedStorage.Shared.CustomCars) :: any).fromSave, save, true)
			local okOpen, err = pcall(towns.open, towns, userId, save)
			if not okOpen then
				warn(`[Cartopia] away town {userId}: {err}`)
				towns:close(userId)
				return nil, "couldn't load"
			end
			local view = TownView.new(townsFolder, `Away{userId}`, World.origin(i), userId, function() end, function(visitor, uid)
				if visitor:GetAttribute("Visiting") == userId then
					helpAt(visitor, uid)
				end
			end)
			view.folder:SetAttribute("Away", true)
			have = away:add(userId, i, view)
			local okDraw, drawErr = pcall(view.render, view, towns:save(userId))
			if not okDraw then
				warn(`[Cartopia] drawing away town {userId}: {drawErr}`)
			end
			World.setOwner(world, i, userId, name)
		end
	end
	local e = have :: AwayTowns.Entry
	away:touch(e.plot)
	-- Kegan (2026-12-14): no drive across the world to it. The visitor is set down on foot in the
	-- middle of the town, the town view of their own town but over this one (one plot: the client's
	-- TownCamera.setFocus keeps the view on it), until Home or the town is cleared.
	local character = player.Character
	local view = e.view
	if not character or not view then
		return nil, "couldn't load"
	end
	Drive.set(player, false)
	local middle = view:tileToWorld(11.5, 11)
	pcall(function()
		player:RequestStreamAroundAsync(middle, 10)
	end)
	if not player.Parent or player.Character ~= character or away:at(e.plot) ~= userId then
		return nil, "left"
	end
	character:PivotTo(CFrame.new(middle + Vector3.new(0, 5, 0)))
	player:SetAttribute("AwayView", userId)
	setVisiting(player, userId)
	local info = social:townInfo(player.UserId, userId)
	if info then
		info.away = true
		info.view = true
		info.hostName = nameOf(userId)
	end
	return info, nil
end

-- Back to the town view over their own town: out of the car, home, wherever they'd driven to.
local function goHome(player: Player)
	player:SetAttribute("AwayView", nil)
	Drive.set(player, false)
	setVisiting(player, nil)
	spawnAt(player)
end

-- Claims plot `want` (or the first free one) for the player and builds their town on it.
-- While a new player looks round the plot picker (client/Popups/Claim, "peek"), the world streams
-- in round the plot on screen, not round them at the hub: an invisible anchor there is their
-- ReplicationFocus (server/Landscape builds the countryside round it first too). Dropped once
-- they've claimed, or leave.
local peeks: { [Player]: BasePart } = {}
local function endPeek(player: Player)
	local p = peeks[player]
	if p then
		peeks[player] = nil
		if player.ReplicationFocus == p then
			player.ReplicationFocus = nil
		end
		p:Destroy()
	end
end
Players.PlayerRemoving:Connect(endPeek)
local function peekAt(player: Player, want: any): (boolean?, string?)
	if player:GetAttribute("NeedsPlot") ~= true then
		return nil, "claimed"
	end
	if type(want) ~= "number" or want ~= math.floor(want) or want < 0 or want >= World.COUNT then
		return nil, "not a plot"
	end
	local at = World.origin(want)
	local p = peeks[player]
	if not p then
		p = Instance.new("Part")
		p.Name = `PlotPeek{player.UserId}`
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Transparency = 1
		p.Size = Vector3.one
		p.Parent = workspace
		peeks[player] = p
	end
	p.Position = at + Vector3.new(0, 5, 0)
	player.ReplicationFocus = p
	pcall(function()
		player:RequestStreamAroundAsync(at, 5)
	end)
	return true, nil
end

local function claim(player: Player, want: any): (number?, string?)
	local have = slotOf(player)
	if have then
		if player:GetAttribute("TownReady") == true then
			return have, nil
		end
		if views[player] then
			-- Claimed, but a step below failed before the town was marked ready: finish it rather
			-- than leave them on the loading screen for good. (A push that fails again is an error:
			-- never "ready" on an empty town.)
			push(player, true)
			player:SetAttribute("NeedsPlot", nil)
			player:SetAttribute("TownReady", true)
			return have, nil
		end
		-- The plot was taken but its town never made: let it go and claim again below.
		slots[have] = nil
		have = nil
	end
	-- In a server that has only just started, its 3D shapes may still be coming in: the town is
	-- drawn once its own are, so it has no stand-in boxes, while the rest of the game's follow
	-- (the loading screen stays up for those). If one of its own fails, once the rest are in.
	local start = os.clock()
	if not meshesReady then
		local okNeeds, townIn = pcall(function()
			return TownView.fetchFirst(towns:snapshot(player.UserId).save)
		end)
		while not meshesReady and not (okNeeds and townIn()) and os.clock() - start < 45 do
			task.wait(0.05)
		end
	end
	if not player.Parent then
		return nil, "left"
	end
	have = slotOf(player)
	if have then
		return have, nil
	end
	local i: number
	if type(want) == "number" then
		if want ~= math.floor(want) or want < 0 or want >= World.COUNT then
			return nil, "not a plot"
		end
		if slots[want] then
			return nil, "plot taken"
		end
		i = want
	else
		-- The first plot with nothing on it; away towns give way to players when that's all left.
		i = 0
		while i < World.COUNT and (slots[i] or away:at(i)) do
			i += 1
		end
		if i >= World.COUNT then
			i = 0
			while slots[i] do
				i += 1
			end
		end
		if i >= World.COUNT then
			return nil, "no plots"
		end
	end
	clearAway(i)
	slots[i] = player
	views[player] = TownView.new(townsFolder, player.Name, World.origin(i), player.UserId, function(uid)
		tap(player, uid)
	end, function(visitor, uid)
		-- Someone visiting lends a hand at one of this town's businesses.
		if visitor:GetAttribute("Visiting") == player.UserId then
			helpAt(visitor, uid)
		end
	end)
	World.setOwner(world, i, player.UserId, player.DisplayName)
	player:SetAttribute("TownSlot", i)
	player:SetAttribute("NeedsPlot", nil)
	endPeek(player)
	push(player, true)
	Drive.set(player, false)
	spawnAt(player)
	local joined = joinClock[player]
	if joined then
		local was = player:GetAttribute("LoadInfo")
		player:SetAttribute("LoadInfo", (if type(was) == "string" then was .. " · " else "") .. string.format("town %.1fs (claim %.1fs)", os.clock() - joined, os.clock() - start))
	end
	player:SetAttribute("TownReady", true)
	return i, nil
end
-- Returning players' plots are claimed for them as they join (server/AutoPlot).
;(require(script.AutoPlot) :: any).claim = claim

-- Towns drawn before a new server's last few shapes were in: their stand-in boxes go once they are.
task.spawn(function()
	while workspace:GetAttribute("ShapesReady") ~= true do
		task.wait(0.2)
	end
	for _, view in views do
		local ok, err = pcall(view.redrawBoxed, view)
		if not ok then
			warn(`[Cartopia] redrawing a town: {err}`)
		end
	end
end)

-- Every half second: whose plot each player is on.
task.spawn(function()
	while true do
		task.wait(0.5)
		for _, player in Players:GetPlayers() do
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				local i = World.plotAt(root.Position)
				local owner = if i then slots[i] else nil
				local awayHost = if i and not owner then away:at(i) else nil
				if awayHost and i then
					away:touch(i)
					setVisiting(player, awayHost)
				else
					setVisiting(player, if owner and owner ~= player and towns:isOpen(owner.UserId) then owner.UserId else nil)
				end
			end
		end
		-- Away towns nobody has been to for a while go.
		for _, e in away:idle() do
			clearAway(e.plot)
		end
	end
end)

-- Writes the save and lets its lock go, then sends the player to the friend's server. If the
-- teleport fails the lock is taken back and they play on here.
local function join(player: Player, friend: number): (any?, string?)
	if not areFriends(player, friend) then
		return nil, "not friends"
	end
	local ok, _, _, placeId, jobId = pcall(TeleportService.GetPlayerPlaceInstanceAsync, TeleportService, friend)
	if not ok or not jobId or jobId == "" then
		return nil, "not playing"
	end
	if jobId == game.JobId then
		local here = Players:GetPlayerByUserId(friend)
		local town = here and towns:isOpen(friend) and driveTo(player, here)
		if town then
			return { here = true, town = town }, nil
		end
		return nil, "not playing"
	end
	if placeId ~= game.PlaceId then
		return nil, "not playing"
	end
	leaving[player] = true
	races:close(player.UserId)
	save(player, true)
	local options = Instance.new("TeleportOptions")
	options.ServerInstanceId = jobId
	local sent, err = pcall(TeleportService.TeleportAsync, TeleportService, placeId, { player }, options)
	if not sent then
		warn(`[Cartopia] {player.Name} join: {err}`)
		pcall(saves.load, saves, player.UserId)
		leaving[player] = nil
		return nil, "couldn't join"
	end
	return { here = false }, nil
end

TeleportService.TeleportInitFailed:Connect(function(player: Player)
	if leaving[player] and player.Parent then
		pcall(saves.load, saves, player.UserId)
		leaving[player] = nil
	end
end)

-- Codes and like goals (server/Codes): a reward per code once per player, and a gift for
-- everyone at each like goal. Rewards go straight into the town, saved at once.
local codes: any
-- The Codes button's badge: like-goal gifts waiting for this player (their "LikeGifts" attribute).
local function likeBadge(player: Player)
	local n = codes:waiting(player.UserId)
	if n and player.Parent then
		player:SetAttribute("LikeGifts", n)
	end
end
codes = Codes.roblox(game.GameId, function(userId: number, reward: any, why: string): boolean
	if not towns:isOpen(userId) then
		return false
	end
	local gameStore = require(Game.store).useGame
	towns:_with(userId, function(s: any)
		local change: { [string]: any } = { updatedAt = now() }
		for _, k in { "coins", "bucks", "parts", "fuel" } do
			if reward[k] then
				change[k] = (s[k] or 0) + reward[k]
			end
		end
		if reward.crates then
			local free = table.clone(s.freeCrates or {})
			for _ = 1, reward.crates do
				-- An "arcade:" source opens a Gold Crate (game/cups.ts freeCrateOf).
				table.insert(free, `arcade:code-{HttpService:GenerateGUID(false)}`)
			end
			change.freeCrates = free
		end
		gameStore.setState(change)
		s.toast(`🎁 {why}: {Codes.describe(reward)}!`)
	end)
	saveId(userId)
	local player = Players:GetPlayerByUserId(userId)
	if player then
		push(player, true)
	end
	return true
end, function()
	for _, p in Players:GetPlayers() do
		task.spawn(likeBadge, p)
	end
end)
Players.PlayerAdded:Connect(function(player)
	task.delay(10, likeBadge, player)
end)
Players.PlayerRemoving:Connect(function(player)
	codes:forget(player.UserId)
end)

-- Side Quests out in the farmland and Downtown Highvale (server/SideQuests, shared/SideQuests):
-- each pays once, Kegan's chest-sized reward (600 coins + 200 a level; a secret one 15 gems too;
-- Frostfall Cavern its own smaller one, shared/SideQuests).
do
	local list = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SideQuests")) :: any
	local sideQuests = SideQuests.start(function(userId: number, quest: any, bundleOnly: boolean?): boolean
		if not towns:isOpen(userId) then
			return false
		end
		local gameStore = require(Game.store).useGame
		local prize = quest.prize or {}
		-- A secret's prize bundle (Kegan's OP prizes): its aura first (server/Rolls, kept on
		-- QuestHooks: this chunk is at its locals limit), so nothing goes in twice if the player's
		-- rolls aren't loaded yet (then it's tried again later).
		if prize.aura then
			local r = (QuestHooks :: any).rolls
			if not r or not r:has(userId) then
				return false
			end
			local owned = r.records[userId].auras[prize.aura]
			if not owned then
				if not r:grantAura(userId, prize.aura) then
					return false
				end
				-- (Worn at once, so its luck is on straight away.)
				pcall(r.wear, r, userId, prize.aura)
			end
		end
		-- A story chapter's title needs the events' record loaded (else nothing's paid: tried again
		-- when the player's back at the spot).
		if prize.title and not bundleOnly then
			local ev = (QuestHooks :: any).events
			if not ev or not ev:loaded(userId) then
				return false
			end
		end
		local reward = if bundleOnly then { coins = 0 } else list.reward(quest, tonumber(towns:save(userId).level) or 1)
		towns:_with(userId, function(s: any)
			local change: { [string]: any } = { updatedAt = now(), coins = (s.coins or 0) + reward.coins + (prize.coins or 0) }
			if reward.bucks or prize.gems then
				change.bucks = (s.bucks or 0) + (reward.bucks or 0) + (prize.gems or 0)
			end
			-- The Catacombs' cars (shared/SideQuests prize.car): one each, never twice.
			local def = prize.car and (require(Game.data) :: any).carDef(prize.car)
			if def then
				local has = false
				for _, c in s.cars or {} do
					if c.model == prize.car then
						has = true
					end
				end
				if not has then
					local cars = table.clone(s.cars or {})
					local uid = "q" .. string.lower(string.sub(string.gsub(HttpService:GenerateGUID(false), "-", ""), 1, 14))
					table.insert(cars, { uid = uid, model = prize.car, color = (def.colors or { "#1a1a1a" })[1], upgrades = { engine = 0, turbo = 0, tires = 0, weight = 0 } })
					change.cars = cars
				end
			elseif prize.car then
				warn(`[Cartopia] side quest car {prize.car} isn't in the game's cars`)
			end
			-- A story chapter's paint (Cruz Orange): put on the car they're driving (else their
			-- race car) for free, as the prize card shows it; open at the paint shop after too.
			local paint = prize.paint and quest.story and not bundleOnly and (require(ReplicatedStorage.Shared.Story) :: any).paintById(prize.paint)
			if paint then
				local player = Players:GetPlayerByUserId(userId)
				local uid = player and GetIn.driven(player)
				local race = (require(Game.raceCar) :: any).raceCarOf(s.cars or {}, s.raceCar)
				uid = uid or (race and race.uid)
				local cars = table.clone(change.cars or s.cars or {})
				for k, c in cars do
					if c.uid == uid then
						local n = table.clone(c)
						n.color = paint.color
						cars[k] = n
						change.cars = cars
						if player then
							task.defer(GetIn.rebuild, player, n)
						end
					end
				end
			end
			gameStore.setState(change)
			-- (A story chapter's prize has its own card: client/Popups/Story.)
			if not prize.aura and not (quest.story and quest.prize) then
				s.toast(`📜 {quest.name}: {Codes.describe(reward)}!`)
			end
		end)
		-- The Catacombs' trophies (server/Events.award; EventDefs.SPECIAL).
		if prize.trophy and not bundleOnly then
			local ev = (QuestHooks :: any).events
			if ev then
				pcall(ev.award, ev, userId, prize.trophy)
			end
		end
		-- A story chapter's title (shared/Story: "Street Name", "King of Velora"), worn like the
		-- events' titles.
		if prize.title and not bundleOnly then
			local ev = (QuestHooks :: any).events
			if ev then
				pcall(ev.giveTitle, ev, userId, prize.title)
			end
		end
		saveId(userId)
		local player = Players:GetPlayerByUserId(userId)
		if player then
			push(player, true)
		end
		return true
	end)
	-- The Star Circle's radios and telescope (server/StarCircle) mark the quest's state.
	require(script.StarCircle).start(remotes, sideQuests)
	-- The Founder's Key's vault dials (server/CityKey).
	require(script.CityKey).start(remotes, sideQuests)
	-- The Lantern Trail's field lamps (server/Lantern).
	require(script.Lantern).start(remotes, sideQuests)
	-- The Midnight Museum's plates in the heist wing (server/Museum).
	require(script.Museum).start(remotes, sideQuests)
	-- The Phantom of the Highway's midnight races (server/Phantom).
	do
		local phantom = (require(script.Phantom) :: any).start(remotes, sideQuests);
		(require(script.RaceGhost) :: any).add(function(player: Player): boolean
			return phantom:racing(player.UserId)
		end)
	end
	-- What a race's prizes are paid with (server/IslandRaces, server/SkiRuns).
	local function racePay(userId: number, coins: number): boolean
		if not towns:isOpen(userId) then
			return false
		end
		local ok = pcall(towns._with, towns, userId, function(s: any)
			require(Game.store).useGame.setState({ coins = (s.coins or 0) + coins, updatedAt = now() })
		end)
		local p = Players:GetPlayerByUserId(userId)
		if ok and p then
			saveId(userId)
			push(p, true)
		end
		return ok
	end
	local function raceTitle(userId: number, title: string): boolean
		local ev = (QuestHooks :: any).events
		return ev ~= nil and ev:giveTitle(userId, title)
	end
	-- Mango Key's three races (server/IslandRaces, shared/IslandRaces): medals and best times kept
	-- with the side quests; Kegan's prizes (10,000 coins for each race's first Gold; Gold on all
	-- three: the Dune Runner, 50,000 coins and the Island Racer title).
	-- The Sundown Badlands' canyon rally (server/DesertRally, shared/DesertRally) runs on the same
	-- code with the same hooks; Kegan's prizes (10,000 coins for each stage's first Gold; Gold on all
	-- four: the Dust Devil, 50,000 coins and the Canyon Rally Champ title).
	do
		local raceOpts = {
			sideQuests = sideQuests,
			place = function(player: Player, cf: CFrame): boolean
				return placeInCar(player, cf)
			end,
			rentBuggy = function(player: Player, cf: CFrame): boolean
				local G = GetIn :: any
				local ride = G.rentals and G.rentals.ride and G.rentals.ride("buggy")
				return ride ~= nil and G.rentals.give(player, ride, cf, G.rentalOpts)
			end,
			pay = racePay,
			giveTitle = raceTitle,
			giveCar = function(userId: number, id: string, name: string): boolean
				local def = (require(Game.data) :: any).carDef(id)
				if not towns:isOpen(userId) or not def then
					return false
				end
				local ok = pcall(towns._with, towns, userId, function(s: any)
					local cars = table.clone(s.cars or {})
					for _, c in cars do
						if c.model == id then
							return
						end
					end
					local uid = "i" .. string.lower(string.sub(string.gsub(HttpService:GenerateGUID(false), "-", ""), 1, 14))
					table.insert(cars, { uid = uid, model = id, color = (def.colors or { "#ff7a1a" })[1], upgrades = { engine = 0, turbo = 0, tires = 0, weight = 0 } })
					require(Game.store).useGame.setState({ cars = cars, updatedAt = now() })
					s.toast(`🚗 New car: {name}!`)
				end)
				local p = Players:GetPlayerByUserId(userId)
				if ok and p then
					saveId(userId)
					push(p, true)
				end
				return ok
			end,
			busy = function(player: Player): boolean
				return GetIn.racing(player)
			end,
		}
		local okI, isl = pcall((require(script.IslandRaces) :: any).start, remotes, raceOpts)
		if okI and isl then
			local racing = GetIn.racing
			GetIn.racing = function(player: Player): boolean
				return racing(player) or isl:racing(player.UserId)
			end
			(require(script.RaceGhost) :: any).add(function(player: Player): boolean
				return isl:racing(player.UserId)
			end)
		else
			warn(`Island races: {isl}`)
		end
		local okD, rally = pcall((require(script.DesertRally) :: any).start, remotes, raceOpts)
		if okD and rally then
			local racing = GetIn.racing
			GetIn.racing = function(player: Player): boolean
				return racing(player) or rally:racing(player.UserId)
			end
			(require(script.RaceGhost) :: any).add(function(player: Player): boolean
				return rally:racing(player.UserId)
			end)
		else
			warn(`Desert rally: {rally}`)
		end
		-- Snowcrest Peaks' ice races (server/IceRaces, shared/IceRaces): the same code and hooks; Kegan's
		-- prizes (10,000 coins for each race's first Gold; Gold on all four: Spindrift, 50,000 coins and
		-- the Ice Racer title).
		local okI, ice = pcall((require(script.IceRaces) :: any).start, remotes, raceOpts)
		if okI and ice then
			local racing = GetIn.racing
			GetIn.racing = function(player: Player): boolean
				return racing(player) or ice:racing(player.UserId)
			end
			(require(script.RaceGhost) :: any).add(function(player: Player): boolean
				return ice:racing(player.UserId)
			end)
		else
			warn(`Ice races: {ice}`)
		end
		(GetIn :: any).giveRaceCar = raceOpts.giveCar -- (Coast to Coast's, below)
	end
	-- Snowcrest Peaks' skis and three timed runs (server/SkiRuns, shared/SkiRaces): medals and best
	-- times kept the same way; Kegan's prizes (5,000 coins for each run's first Gold; Gold on all
	-- three: 25,000 coins and the Powder Pro title).
	do
		local okS, ski = pcall((require(script.SkiRuns) :: any).start, remotes, {
			sideQuests = sideQuests,
			pay = racePay,
			giveTitle = raceTitle,
			busy = function(player: Player): boolean
				return GetIn.racing(player)
			end,
		})
		if okS and ski then
			local racing = GetIn.racing
			GetIn.racing = function(player: Player): boolean
				return racing(player) or ski:racing(player.UserId)
			end
		else
			warn(`Ski runs: {ski}`)
		end
	end
	-- Mango Key's 30 seashells (server/IslandShells, shared/IslandShells) and the Sundown Badlands' 25
	-- gold nuggets (server/DesertNuggets, shared/DesertNuggets) and Snowcrest Peaks' 25 snow globes
	-- (server/SnowGlobes, shared/SnowGlobes): found ones kept with the side quests; all of a set pay
	-- Kegan's prize (each 75,000 coins, 750 gems, and its title and paint: Beachcomber and Coral Reef,
	-- Prospector and Desert Copper, Globe Hunter and Glacier Pearl).
	do
		local findOpts = {
			sideQuests = sideQuests,
			pay = function(userId: number, coins: number, gems: number): boolean
				if not towns:isOpen(userId) then
					return false
				end
				-- (Straight into the save, as the island races' prizes: the card says exactly 75,000, so
				-- no 2x Coins boost on it.)
				local ok = pcall(towns._with, towns, userId, function(s: any)
					require(Game.store).useGame.setState({ coins = (s.coins or 0) + coins, bucks = (s.bucks or 0) + gems, updatedAt = now() })
				end)
				local p = Players:GetPlayerByUserId(userId)
				if ok and p then
					saveId(userId)
					push(p, true)
				end
				return ok
			end,
			giveTitle = function(userId: number, title: string): boolean
				local ev = (QuestHooks :: any).events
				return ev ~= nil and ev:giveTitle(userId, title)
			end,
			grantSkin = function(userId: number, skin: string): boolean
				local data = require(Game.data) :: any
				if not towns:isOpen(userId) or not data.skinDef(skin) then
					return false
				end
				local ok = pcall(towns._with, towns, userId, function(_s: any)
					local gameStore = require(Game.store).useGame
					local skins = table.clone(gameStore.getState().skins or {})
					if not table.find(skins, skin) then
						table.insert(skins, skin)
						gameStore.setState({ skins = skins, updatedAt = now() })
					end
				end)
				local p = Players:GetPlayerByUserId(userId)
				if ok and p then
					saveId(userId)
					push(p, true)
				end
				return ok
			end,
		}
		-- Coast to Coast, the race across the whole map (server/CoastRace, shared/CoastRace): medals and
		-- best times kept with the side quests; Kegan's prizes for each stage, place and medal, and for
		-- the week's best three.
		do
			local coastOpts: any = table.clone(findOpts) :: any
			coastOpts.place = function(player: Player, cf: CFrame): boolean
				return placeInCar(player, cf)
			end
			coastOpts.giveCar = (GetIn :: any).giveRaceCar
			coastOpts.busy = function(player: Player): boolean
				return GetIn.racing(player)
			end
			coastOpts.backend = {
				ordered = function(name: string): any
					return DataStoreService:GetOrderedDataStore(name)
				end,
				plain = function(name: string): any
					return DataStoreService:GetDataStore(name)
				end,
			}
			-- (The computer drivers' cars: the stock ones nearest the players' in speed.)
			coastOpts.pool = function(pi: number, seed: number): { any }
				local data = require(Game.data) :: any
				local list = {}
				for _, c in data.CARS do
					if not c.event then
						table.insert(list, { pi = data.performance(c, { engine = 0, turbo = 0, tires = 0, weight = 0 }), car = c })
					end
				end
				table.sort(list, function(a, b)
					local da, db = math.abs(a.pi - pi), math.abs(b.pi - pi)
					return if da == db then a.car.id < b.car.id else da < db
				end)
				local rng = Random.new(seed)
				local out = {}
				for _ = 1, 8 do
					local i = rng:NextInteger(1, math.min(#list, 14 - #out))
					local c = table.remove(list, i).car
					local colors = c.colors or { "#ff7a1a" }
					table.insert(out, { model = c.id, color = colors[rng:NextInteger(1, #colors)] })
				end
				return out
			end
			local okC, coast = pcall((require(script.CoastRace) :: any).start, remotes, coastOpts)
			if okC and coast then
				local racing = GetIn.racing
				GetIn.racing = function(player: Player): boolean
					return racing(player) or coast:racing(player.UserId)
				end
				(require(script.RaceGhost) :: any).add(function(player: Player): boolean
					return coast:racing(player.UserId)
				end)
			else
				warn(`Coast to Coast: {coast}`)
			end
		end
		(GetIn :: any).findPay = findOpts.pay -- (server/CliffLab pays its golds the same way)
		-- (A week's board: server/Stunts.)
		local weekly = {
			ordered = function(name: string): any
				return DataStoreService:GetOrderedDataStore(name)
			end,
			plain = function(name: string): any
				return DataStoreService:GetDataStore(name)
			end,
		}
		-- Mount Ember's weekend eruptions: the Lava Run (server/Eruption, shared/Eruption), its medals kept
		-- with the side quests.
		do
			local lavaOpts: any = table.clone(findOpts) :: any
			lavaOpts.backend = weekly
			lavaOpts.place = function(player: Player, cf: CFrame): boolean
				return placeInCar(player, cf)
			end
			lavaOpts.busy = function(player: Player): boolean
				return GetIn.racing(player)
			end
			local okL, lava = pcall((require(script.Eruption) :: any).start, remotes, lavaOpts)
			if okL and lava then
				local Eruption = require(script.Eruption) :: any
				Eruption.live = lava
				local racing = GetIn.racing
				GetIn.racing = function(player: Player): boolean
					return racing(player) or lava:racing(player.UserId)
				end
				(require(script.RaceGhost) :: any).add(function(player: Player): boolean
					return lava:racing(player.UserId)
				end)
			else
				warn(`Lava Run: {lava}`)
			end
		end
		-- Canary Deep, the abandoned mine behind the Old Granite Quarry (server/Mine, shared/Mine): its
		-- rides and gem veins, kept with the side quests.
		if (require(ReplicatedStorage.Shared.Mine) :: any).OPEN then
			local mineOpts: any = table.clone(findOpts) :: any
			-- (Gem Rush's board: server/GemRush.)
			mineOpts.backend = weekly
			local okM, errM = pcall((require(script.Mine) :: any).start, remotes, mineOpts)
			if not okM then
				warn(`Canary Deep: {errM}`)
			end
		end
		for name, module in { ["Island shells"] = script.IslandShells, ["Desert nuggets"] = script.DesertNuggets, ["Snow globes"] = script.SnowGlobes, ["Postcards"] = script.PastCards, ["Prison stashes"] = script.PrisonStashes } do
			-- (1955's wait with the rest of it: shared/Past.)
			if module == script.PastCards and not (require(ReplicatedStorage.Shared.Past) :: any).OPEN then
				continue
			end
			-- (Blackgull's with the rest of it: shared/Blackgull.)
			if module == script.PrisonStashes and not (require(ReplicatedStorage.Shared.Blackgull) :: any).OPEN then
				continue
			end
			local okS, errS = pcall((require(module) :: any).start, remotes, findOpts)
			if not okS then
				warn(`{name}: {errS}`)
			end
		end
	end
	-- The Sundown Badlands' Fossil Dig: bones dug up (server/DesertQuests), kept with the side quests.
	do
		local okQ, errQ = pcall((require(script.DesertQuests) :: any).start, remotes, { sideQuests = sideQuests })
		if not okQ then
			warn(`Desert quests: {errQ}`)
		end
	end
	-- Snowcrest Peaks' Plough the Pass: the depot's snowcat and the drifts it's cleared (server/
	-- SnowQuests), kept with the side quests.
	do
		local G = GetIn :: any
		local okQ, errQ = pcall((require(script.SnowQuests) :: any).start, remotes, { sideQuests = sideQuests, rentals = G.rentals, rentalOpts = G.rentalOpts })
		if not okQ then
			warn(`Snow quests: {errQ}`)
		end
	end
	-- Mango Key's Temple of the Sun (server/IslandTemple, shared/IslandTemple): the four masks and
	-- the Sun Altar, kept with the side quests (its quest "temple" pays the prize).
	do
		local okT, errT = pcall((require(script.IslandTemple) :: any).start, remotes, { sideQuests = sideQuests })
		if not okT then
			warn(`Island temple: {errT}`)
		end
	end
	-- Sandglass City under the Dune Sea (server/Sandglass, shared/Sandglass): its shards, dial, gate
	-- and rooms, kept with the side quests (its quest "sandglass" pays the prize).
	do
		local okS, errS = pcall((require(script.Sandglass) :: any).start, remotes, { sideQuests = sideQuests }, function(player: Player): number?
			local character = player.Character
			local car = character and character:FindFirstChild("Car")
			local pi = car and car:GetAttribute("PI")
			return if type(pi) == "number" then pi else nil
		end)
		if not okS then
			warn(`Sandglass City: {errS}`)
		end
	end
	-- Snowcrest Peaks' Comet Vault (server/Vale, shared/Vale): the five ski pins, the lodge's clock and
	-- piano, the drive out, kept with the side quests (its quest "cometvault" pays the prize).
	do
		local G = GetIn :: any
		local clock = require(Game.clock) :: any
		local okV, vale = pcall((require(script.Vale) :: any).start, remotes, {
			sideQuests = sideQuests,
			night = function(): boolean
				return clock.isNight(DateTime.now().UnixTimestampMillis) == true
			end,
			rentals = G.rentals,
			rentalOpts = G.rentalOpts,
			walk = function(player: Player)
				Drive.set(player, false)
			end,
		})
		if okV and vale then
			local racing = GetIn.racing
			GetIn.racing = function(player: Player): boolean
				return racing(player) or vale:racing(player.UserId)
			end
		else
			warn(`Comet Vault: {vale}`)
		end
	end
	-- Halloran's Lab in the south cliffs (server/CliffLab, shared/CliffLab): the truck's signal, five
	-- experiments, the gravity wheel and the last run, kept with the side quests (its quest "clifflab"
	-- pays the prize); Kegan's gold prizes (10,000 coins for each experiment's first gold time; all
	-- five: 75,000 coins, 750 gems and the Gravity Breaker title).
	do
		local G = GetIn :: any
		local okL, lab = pcall((require(script.CliffLab) :: any).start, remotes, {
			sideQuests = sideQuests,
			pay = G.findPay,
			giveTitle = raceTitle,
			rentals = G.rentals,
			rentalOpts = G.rentalOpts,
		})
		if okL and lab then
			local racing = GetIn.racing
			GetIn.racing = function(player: Player): boolean
				return racing(player) or lab:busy(player.UserId)
			end
		else
			warn(`Cliff lab: {lab}`)
		end
	end
	-- Night at the Velora Motor Museum (server/MotorNight, shared/MotorNight), kept with the side quests
	-- (its quest "nightmuseum" pays the prize); Kegan's rematch prizes (10,000 coins for each hall's
	-- first gold time; all four: 75,000 coins, 750 gems and the Friend of the Exhibits title). Shut
	-- until all of it's ready (shared/MotorMuseum.NIGHT_OPEN).
	if (require(ReplicatedStorage.Shared.MotorMuseum) :: any).NIGHT_OPEN then
		local G = GetIn :: any
		local okN, night = pcall((require(script.MotorNight) :: any).start, remotes, {
			sideQuests = sideQuests,
			pay = G.findPay,
			giveTitle = raceTitle,
			rentals = G.rentals,
			rentalOpts = G.rentalOpts,
			walk = function(player: Player)
				Drive.set(player, false)
			end,
			found = function(player: Player)
				local mark = Prefs.markFound
				if mark and not Prefs.hasFound(player, "nightmuseum") then
					mark(player, "nightmuseum")
				end
			end,
		})
		if okN and night then
			local racing = GetIn.racing
			GetIn.racing = function(player: Player): boolean
				return racing(player) or night:driving(player.UserId)
			end
		else
			warn(`Night at the museum: {night}`)
		end
	end
	-- The Breakaway, the car nobody can catch (server/Breakaway, shared/Breakaway): one for everyone here,
	-- its links and its catch kept with the side quests (its quest "breakaway" pays the prize).
	do
		local G = GetIn :: any
		local okB, wild = pcall((require(script.Breakaway) :: any).start, remotes, {
			sideQuests = sideQuests,
			pay = G.findPay,
			open = function(userId: number): boolean
				return towns:isOpen(userId)
			end,
			rentals = G.rentals,
			rentalOpts = G.rentalOpts,
			own = function(player: Player): Model?
				for _, c in towns:save(player.UserId).cars or {} do
					if c.model == "breakaway" then
						return carFor(player, c.uid)
					end
				end
				return nil
			end,
			drive = function(player: Player, model: Model)
				Drive.set(player, model)
			end,
		})
		if okB and wild then
			local racing = GetIn.racing
			GetIn.racing = function(player: Player): boolean
				return racing(player) or wild:holding(player.UserId)
			end
		else
			warn(`The Breakaway: {wild}`)
		end
	end
	-- Route 55 and Velora in 1955 (server/Past, shared/PastTrip): the trip there and back, a car of
	-- the time lent while they're there. Shut until the whole secret's ready (shared/Past.OPEN).
	do
		local G = GetIn :: any
		local function walk(player: Player)
			Drive.set(player, false)
		end
		-- (Its mystery, kept with the side quests: server/PastCase, shared/PastCase.)
		local okC, case = pcall((require(script.PastCase) :: any).start, remotes, { sideQuests = sideQuests, rentals = G.rentals, rentalOpts = G.rentalOpts, walk = walk })
		if not okC then
			warn(`1955 mystery: {case}`)
		end
		local okP, errP = pcall((require(script.Past) :: any).start, remotes, {
			rentals = G.rentals,
			rentalOpts = G.rentalOpts,
			walk = walk,
			arrived = function(player: Player)
				if okC then
					case:arrived(player.UserId)
				end
			end,
			ready = function(player: Player, at: Vector3)
				pcall(Landscape.prepare, at)
				pcall(player.RequestStreamAroundAsync, player, at, 10)
			end,
			home = function(player: Player): boolean
				return okC and case:home(player.UserId)
			end,
		})
		if not okP then
			warn(`Velora 1955: {errP}`)
		end
	end
	-- Fathom, the town on the sea floor (server/Fathom, shared/Fathom): the token, the toll and who's
	-- down there, kept with the side quests. Shut until all of it's ready (shared/Fathom.OPEN).
	do
		local G = GetIn :: any
		local okF, fathom = pcall((require(script.Fathom) :: any).start, remotes, {
			sideQuests = sideQuests,
			racing = function(player: Player): boolean
				return GetIn.racing(player)
			end,
			lend = function(player: Player, ride: any, at: CFrame): boolean
				return G.rentals ~= nil and G.rentals.give(player, ride, at, G.rentalOpts)
			end,
			giveBack = function(player: Player)
				if G.rentals then
					G.rentals.giveBack(player, G.rentalOpts)
				end
			end,
			ready = function(player: Player, at: Vector3)
				pcall(Landscape.prepare, at)
				pcall(player.RequestStreamAroundAsync, player, at, 10)
			end,
		})
		if okF then
			G.fathom = fathom
		else
			warn(`Fathom: {fathom}`)
		end
	end
	-- The Lost Valley's Temple of the Stone Serpent (server/Serpent, shared/Serpent): the rooms done
	-- and the drive out, kept with the side quests (its quest "stoneserpent" pays the prize).
	if (require(ReplicatedStorage.Shared.LostValley) :: any).OPEN then
		local G = GetIn :: any
		local okT, serpent = pcall((require(script.Serpent) :: any).start, remotes, {
			sideQuests = sideQuests,
			rentals = G.rentals,
			rentalOpts = G.rentalOpts,
			walk = function(player: Player)
				Drive.set(player, false)
			end,
		})
		if okT and serpent then
			local racing = GetIn.racing
			GetIn.racing = function(player: Player): boolean
				return racing(player) or serpent:racing(player.UserId)
			end
		else
			warn(`Stone Serpent: {serpent}`)
		end
	end
	-- The Ember Forge under Mount Ember (server/Forge, shared/Forge): the rooms done and the drive out,
	-- kept with the side quests (its quest "emberforge" pays the prize).
	if (require(ReplicatedStorage.Shared.Forge) :: any).OPEN then
		local G = GetIn :: any
		local okE, forge = pcall((require(script.Forge) :: any).start, remotes, {
			sideQuests = sideQuests,
			rentals = G.rentals,
			rentalOpts = G.rentalOpts,
			walk = function(player: Player)
				Drive.set(player, false)
			end,
		})
		if okE and forge then
			local racing = GetIn.racing
			GetIn.racing = function(player: Player): boolean
				return racing(player) or forge:racing(player.UserId)
			end
		else
			warn(`Ember Forge: {forge}`)
		end
	end
	-- Blackgull Prison out at sea (server/Prison, shared/Prison): its challenges, kept with the side
	-- quests.
	if (require(ReplicatedStorage.Shared.Blackgull) :: any).OPEN then
		local G = GetIn :: any
		local okG, prison = pcall((require(script.Prison) :: any).start, remotes, {
			sideQuests = sideQuests,
			rentals = G.rentals,
			rentalOpts = G.rentalOpts,
			walk = function(player: Player)
				Drive.set(player, false)
			end,
		})
		if okG and prison then
			local racing = GetIn.racing
			GetIn.racing = function(player: Player): boolean
				return racing(player) or prison:racing(player.UserId)
			end
		else
			warn(`Blackgull Prison: {prison}`)
		end
	end
	-- Station 13, the end of the Citywide Mystery (server/StationThirteen, shared/StationThirteen): its
	-- rooms, kept with the side quests (its quest "station13" pays the prize).
	do
		local okS, errS = pcall((require(script.StationThirteen) :: any).start, remotes, {
			sideQuests = sideQuests,
			open = function(): boolean
				local case = (require(script.LineZero) :: any).main
				return case ~= nil and case:opened()
			end,
			seed = function(userId: number): number?
				local case = (require(script.LineZero) :: any).main
				return if case then case:whole(userId) else nil
			end,
		})
		if not okS then
			warn(`Station 13: {errS}`)
		end
	end
	-- Grimsworth Manor's puzzles (server/Mansion, shared/MansionPuzzles), kept with the side quests
	-- (its quest "manor" pays the prize).
	do
		local okM, errM = pcall((require(script.Mansion) :: any).start, remotes, { sideQuests = sideQuests })
		if not okM then
			warn(`Mansion: {errM}`)
		end
	end
	-- The story's races against the Chrome Kings (server/StoryRace, shared/Story).
	do
		local story = (require(script.StoryRace) :: any).start(remotes, sideQuests);
		(require(script.RaceGhost) :: any).add(function(player: Player): boolean
			return story:racing(player.UserId)
		end)
	end
	-- Bunker 9's masts, hatch, generator, wiring, command door and launch keys (server/Bunker).
	require(script.Bunker).start(remotes, sideQuests)
	-- Gus's lost log pages round the sewer maze (server/SewerLog).
	require(script.SewerLog).start(remotes, sideQuests)
	-- The sewer maze's three valve wheels (server/SewerValves).
	require(script.SewerValves).start(remotes, sideQuests)
	-- The lost explorers' keepsakes round Frostfall Cavern (server/IceKeep).
	require(script.IceKeep).start(remotes, sideQuests)
	-- The Keeper's Pipes' pressure run (server/GusPipes).
	require(script.GusPipes).start(remotes, sideQuests)
	-- Sal's safe on the Skyframe's Floor 12 (server/Skyframe).
	require(script.Skyframe).start(remotes, sideQuests)
	-- Hollow Pines Funland's chest in the turning Big Wheel's gold car (server/ParkChest).
	require(script.ParkChest).start(remotes, sideQuests)
	-- The Endless Depths under the Catacombs' Hell Gate (server/Depths, shared/Depths): open to the
	-- Lord of the Catacombs (cata4 done); floor coins, chests, urns.
	do
		local RollOdds = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RollOdds")) :: any
		local skins = {}
		for _, t in RollOdds.SKIN_TIERS do
			skins[t.id] = t.cars
		end
		local cata4 = 0
		for _, q in list.LIST or {} do
			if q.id == "cata4" then
				cata4 = #q.steps
			end
		end
		;(QuestHooks :: any).depths = (require(script.Depths) :: any).start(remotes, {
			unlocked = function(userId: number): boolean
				local p = sideQuests.progress[userId]
				return p ~= nil and cata4 > 0 and (p.cata4 or 0) >= cata4
			end,
			pay = function(userId: number, coins: number, gems: number): boolean
				if not towns:isOpen(userId) then
					return false
				end
				towns:_with(userId, function(s: any)
					s.visitorPrize({ coins = coins, parts = 0, bucks = gems, xp = 0, seq = 0 })
				end)
				saveId(userId)
				local player = Players:GetPlayerByUserId(userId)
				if player then
					push(player, true)
				end
				return true
			end,
			give = function(userId: number, loot: any): boolean
				local r = (QuestHooks :: any).rolls
				if not r or not r:has(userId) then
					return false
				end
				if loot.potion then
					return r:give(userId, loot.potion, 1)
				elseif loot.aura then
					return r:grantAura(userId, loot.aura)
				elseif loot.skin then
					return r.mods.grantSkin(userId, loot.skin, loot.skinTier) ~= nil
				end
				return false
			end,
			skins = skins,
			week = leaders.week,
			-- A milestone or a week's prize (shared/Depths): the title and trophy into the events'
			-- record, the aura into Lucky Roll's (worn at once), then coins, gems and car into the
			-- town in one go. False (tried again later) if any of it isn't loaded yet.
			prize = function(userId: number, prize: any): boolean
				local r, ev = (QuestHooks :: any).rolls, (QuestHooks :: any).events
				if not r or not ev or not towns:isOpen(userId) or not ev:loaded(userId) or not r:has(userId) then
					return false
				end
				local gameStore = require(Game.store).useGame
				local def = prize.car and (require(Game.data) :: any).carDef(prize.car)
				if prize.car and not def then
					return false
				end
				if prize.aura and (r.records[userId].auras[prize.aura] or 0) <= 0 then
					if not r:grantAura(userId, prize.aura) then
						return false
					end
					pcall(r.wear, r, userId, prize.aura)
				end
				if prize.trophy and not ev:award(userId, prize.trophy) then
					return false
				end
				if prize.title and not ev:giveTitle(userId, prize.title) then
					return false
				end
				local okPay, err = pcall(towns._with, towns, userId, function(s: any)
					local change: { [string]: any } = { updatedAt = os.time() * 1000, coins = (s.coins or 0) + (prize.coins or 0), bucks = (s.bucks or 0) + (prize.gems or 0) }
					if def then
						local has = false
						for _, c in s.cars or {} do
							has = has or c.model == prize.car
						end
						if not has then
							local cars = table.clone(s.cars or {})
							local uid = "d" .. string.lower(string.sub(string.gsub(HttpService:GenerateGUID(false), "-", ""), 1, 14))
							table.insert(cars, { uid = uid, model = prize.car, color = (def.colors or { "#1a1a1a" })[1], upgrades = { engine = 0, turbo = 0, tires = 0, weight = 0 } })
							change.cars = cars
						end
					end
					gameStore.setState(change)
				end)
				if not okPay then
					warn(`[Cartopia] Depths prize: {err}`)
					return false
				end
				saveId(userId)
				local player = Players:GetPlayerByUserId(userId)
				if player then
					push(player, true)
				end
				return true
			end,
			-- The Deepest Floor board (server/Leaders).
			post = function(week: string?, userId: number, floor: number, at: number): boolean
				return leaders:postDepths(week, userId, floor, at)
			end,
			-- (Ten minutes into Monday: the last floors of the week are all on the board.)
			lastWeek = function(): string?
				local data = require(Game.data) :: any
				local t = os.time()
				if data.weekKey((t - 600) * 1000) ~= data.weekKey(t * 1000) then
					return nil
				end
				return data.weekKey((t - 7 * 86400) * 1000)
			end,
			top = function(week: string): { number }?
				return leaders:depthsTop(week, 3)
			end,
			board = function(): any
				local function top(period: string): any
					local out = {}
					for i, r in leaders:depths(period) do
						if i > 5 then
							break
						end
						table.insert(out, { id = r.id, name = r.name, value = r.value })
					end
					return out
				end
				return { ok = true, week = top("week"), all = top("all") }
			end,
			pin = function(player: Player)
				local Prefs = require(script.Prefs) :: any
				if Prefs.markFound and not Prefs.hasFound(player, "depths") then
					Prefs.markFound(player, "depths")
				end
			end,
		})
	end
end

-- Campaign bosses' cars for sale once beaten (server/RivalCars, shared/RaceUnlocks).
require(script.RivalCars).start(remotes, {
	towns = towns,
	data = require(Game.data),
	gameStore = require(Game.store).useGame,
	save = function(userId: number)
		saveId(userId)
	end,
	push = function(player: Player)
		push(player, true)
	end,
	now = now,
})

-- Track makers' earnings and the Track Lab's extra slots (server/TrackLab part 3): coins and gems
-- into a player's game, gems out of it (the store's own "not enough gems" when short).
do
	local lab = (require(script.TrackLab) :: any).live
	if lab then
		lab.mods.pay = function(userId: number, coins: number, gems: number): boolean
			if not towns:isOpen(userId) then
				return false
			end
			towns:_with(userId, function(s: any)
				s.visitorPrize({ coins = coins, parts = 0, bucks = gems, xp = 0, seq = 0 })
			end)
			saveId(userId)
			local player = Players:GetPlayerByUserId(userId)
			if player then
				push(player, true)
			end
			return true
		end
		-- The Blueprint wrap at 1,000 races on your tracks (Kegan approved its look 2026-12-24).
		lab.mods.grantSkin = function(userId: number, skin: string): boolean
			local data = require(Game.data) :: any
			if not towns:isOpen(userId) or not data.skinDef(skin) then
				return false
			end
			local gameStore = require(Game.store).useGame
			towns:_with(userId, function(_s: any)
				local skins = table.clone(gameStore.getState().skins or {})
				if not table.find(skins, skin) then
					table.insert(skins, skin)
					gameStore.setState({ skins = skins, updatedAt = DateTime.now().UnixTimestampMillis })
				end
			end)
			saveId(userId)
			local player = Players:GetPlayerByUserId(userId)
			if player then
				push(player, true)
			end
			return true
		end
		lab.mods.spend = function(userId: number, gems: number): boolean
			if not towns:isOpen(userId) then
				return false
			end
			local gameStore = require(Game.store).useGame
			local paid = towns:_with(userId, function(s: any): boolean
				if (s.bucks or 0) < gems then
					s.showNeed("bucks", gems - (s.bucks or 0), "3 more track slots")
					return false
				end
				gameStore.setState({ bucks = s.bucks - gems, updatedAt = DateTime.now().UnixTimestampMillis })
				return true
			end)
			if paid then
				saveId(userId)
			end
			local player = Players:GetPlayerByUserId(userId)
			if player then
				push(player, true)
			end
			return paid == true
		end
	end
end
-- Police chases in Velora and Highvale (server/Chase, shared/Chase; the police drive on each
-- player's own screen, client/Police): pays an escape's bounty, keeps chase records and titles,
-- and this week's MOST WANTED board in front of the police station.
local chaseState: any = nil
do
	local data = require(Game.data) :: any
	chaseState = require(script.Chase).start_(remotes, world, {
		towns = towns,
		data = data,
		clock = os.clock,
		week = function(): string
			return data.weekKey(os.time() * 1000)
		end,
		ordered = function(name: string): any
			return DataStoreService:GetOrderedDataStore(name)
		end,
		plain = function(name: string): any
			return DataStoreService:GetDataStore(name)
		end,
		pay = function(userId: number, p: any): boolean
			if not towns:isOpen(userId) then
				return false
			end
			local gameStore = require(Game.store).useGame
			towns:_with(userId, function(s: any)
				s.visitorPrize({ coins = p.coins, parts = 0, bucks = p.gems, xp = p.xp, seq = 0 })
				local def = p.car and data.carDef(p.car)
				if def then
					local cars = table.clone(gameStore.getState().cars or {})
					local uid = "c" .. string.lower(string.sub(string.gsub(HttpService:GenerateGUID(false), "-", ""), 1, 14))
					table.insert(cars, { uid = uid, model = p.car, color = (def.colors or { "#1a1a1a" })[1], upgrades = { engine = 0, turbo = 0, tires = 0, weight = 0 } })
					gameStore.setState({ cars = cars, updatedAt = now() })
				end
			end)
			saveId(userId)
			local player = Players:GetPlayerByUserId(userId)
			if player then
				push(player, true)
			end
			return true
		end,
		-- The best PI among the player's own cars (the duty car drives at least as well).
		bestPI = function(userId: number): number
			local best = 0
			pcall(function()
				for _, c in towns:save(userId).cars or {} do
					local def = data.carDef(c.model)
					if def then
						local up = if type(c.upgrades) == "table" then c.upgrades else {}
						local ups = {}
						for _, k in { "engine", "turbo", "tires", "weight" } do
							ups[k] = if type(up[k]) == "number" then up[k] else 0
						end
						best = math.max(best, data.performance(def, ups, c.mods))
					end
				end
			end)
			return best
		end,
	})
end

-- After Dark, the night street meet (server/AfterDark, shared/AfterDark): Nova's hello, the drift
-- battles, Street Rep and its ranks' prizes (Kegan's, 2026-12-24), tonight's best drifts.
do
	local data = require(Game.data) :: any
	-- Into the car they're driving (else their race car): a change to that car's save entry.
	local function onTheirCar(userId: number, s: any, change: { [string]: any }, edit: (any) -> boolean)
		local player = Players:GetPlayerByUserId(userId)
		local uid = player and GetIn.driven(player)
		local race = (require(Game.raceCar) :: any).raceCarOf(s.cars or {}, s.raceCar)
		uid = uid or (race and race.uid)
		local cars = table.clone(change.cars or s.cars or {})
		for k, c in cars do
			if c.uid == uid then
				local n = table.clone(c)
				if edit(n) then
					cars[k] = n
					change.cars = cars
					if player then
						task.defer(GetIn.rebuild, player, n)
					end
				end
			end
		end
	end
	-- (Coins, XP and gems into the town: After Dark's prizes and Car of the Night's share it.)
	local function nightPay(userId: number, p: any): boolean
		if not towns:isOpen(userId) then
			return false
		end
		local okPay = pcall(towns._with, towns, userId, function(s: any)
			s.visitorPrize({ coins = p.coins, parts = 0, bucks = p.gems, xp = p.xp, seq = 0 })
		end)
		if not okPay then
			return false
		end
		saveId(userId)
		local player = Players:GetPlayerByUserId(userId)
		if player then
			push(player, true)
		end
		return true
	end
	local function nightPlain(name: string): any
		return DataStoreService:GetDataStore(name)
	end
	(require(script.RaceGhost) :: any).add(function(player: Player): boolean
		return player:GetAttribute("AfterDarkRacing") == true
	end)
	require(script.AfterDark).start(remotes, {
		plain = nightPlain,
		pay = nightPay,
		-- A rank's prize (shared/AfterDark.RANKS): the title into the events' record, the aura into
		-- Lucky Roll's (worn at once), then the gems, and the glow or the paint on the car they're
		-- driving (else their race car), free, in one go. False (tried again) if any isn't loaded.
		-- Nova's (shared/AfterDarkRace.NOVA_PRIZE): the Nocturne into their garage too, once the
		-- game has its model (tools/rollcars), with the title and the gems.
		prize = function(userId: number, prize: any): boolean
			local r, ev = (QuestHooks :: any).rolls, (QuestHooks :: any).events
			if not r or not ev or not towns:isOpen(userId) or not ev:loaded(userId) or not r:has(userId) then
				return false
			end
			local carDef = prize.car and data.carDef(prize.car)
			if prize.car and not carDef then
				return false
			end
			if prize.aura and (r.records[userId].auras[prize.aura] or 0) <= 0 then
				if not r:grantAura(userId, prize.aura) then
					return false
				end
				pcall(r.wear, r, userId, prize.aura)
			end
			if prize.title and not ev:giveTitle(userId, prize.title) then
				return false
			end
			local player = Players:GetPlayerByUserId(userId)
			if prize.glow and player then
				-- (Seen at once: the car's built again with it below.)
				player:SetAttribute("AfterDarkGlow", true)
			end
			local gameStore = require(Game.store).useGame
			local paint = prize.paint and (require(ReplicatedStorage.Shared.Story) :: any).paintById(prize.paint)
			local okPay, err = pcall(towns._with, towns, userId, function(s: any)
				local change: { [string]: any } = { updatedAt = os.time() * 1000, bucks = (s.bucks or 0) + (prize.gems or 0) }
				if carDef then
					local cars = table.clone(s.cars or {})
					local uid = "c" .. string.lower(string.sub(string.gsub(HttpService:GenerateGUID(false), "-", ""), 1, 14))
					table.insert(cars, { uid = uid, model = prize.car, color = (carDef.colors or { "#141a3a" })[1], upgrades = { engine = 0, turbo = 0, tires = 0, weight = 0 } })
					change.cars = cars
				end
				if paint then
					onTheirCar(userId, s, change, function(n: any): boolean
						n.color = paint.color
						n.finish = paint.finish
						return true
					end)
				elseif prize.glow then
					-- The Neon Underglow fitted free (if the car takes it and has no other lights).
					local mod = data.modDef("underglow")
					onTheirCar(userId, s, change, function(n: any): boolean
						local def = data.carDef(n.model)
						local mods = if type(n.mods) == "table" then n.mods else {}
						for _, id in mods do
							local d = data.modDef(id)
							if d and d.slot == "lights" then
								return id == "underglow"
							end
						end
						if not mod or not def or not data.modFits(mod, def.body) then
							return false
						end
						local list = table.clone(mods)
						table.insert(list, "underglow")
						n.mods = list
						return true
					end)
				end
				gameStore.setState(change)
			end)
			if not okPay then
				warn(`[Cartopia] After Dark prize: {err}`)
				return false
			end
			saveId(userId)
			if player then
				push(player, true)
			end
			return true
		end,
	})
	-- Car of the Night at the meet (server/CarOfTheNight, Kegan's prizes 2026-12-25): the show pay
	-- and the win's coins, XP and gems as above, SHOWSTOPPER into the events' titles.
	require(script.CarOfTheNight).start(remotes, {
		plain = nightPlain,
		pay = nightPay,
		title = function(userId: number, name: string): boolean
			local ev = (QuestHooks :: any).events
			if not ev or not ev:loaded(userId) then
				return false
			end
			return ev:giveTitle(userId, name) == true
		end,
	}, function(player: Player): (string?, string?)
		-- The car they're driving: its model, and its paint from their save.
		local m = player.Character and player.Character:FindFirstChild("Car")
		local model = m and m:GetAttribute("Model")
		local uid = m and m:GetAttribute("CarUid")
		local color = nil
		local st = towns.states and towns.states[player.UserId]
		if st and uid then
			for _, c in st.cars or {} do
				if c.uid == uid then
					color = c.color
				end
			end
		end
		return if type(model) == "string" then model else nil, if type(color) == "string" then color else nil
	end)
end

-- Taxi shifts in Velora and Highvale (server/Jobs, shared/Jobs; client/Taxi draws them): hands
-- out the fares, watches each driver's car, pays, keeps ranks, titles and the weekly TOP CABBIE
-- board at the ranks.
do
	local data = require(Game.data) :: any
	local clock = require(Game.clock) :: any
	local rng = Random.new()
	require(script.Jobs).start_(remotes, world, {
		towns = towns,
		data = data,
		clock = function(): number
			return workspace:GetServerTimeNow()
		end,
		week = function(): string
			return data.weekKey(os.time() * 1000)
		end,
		day = function(): number
			return math.floor(os.time() / 86400)
		end,
		night = function(): boolean
			return clock.isNight(DateTime.now().UnixTimestampMillis) == true
		end,
		rand = function(n: number): number
			return rng:NextInteger(1, math.max(1, math.floor(n)))
		end,
		ordered = function(name: string): any
			return DataStoreService:GetOrderedDataStore(name)
		end,
		plain = function(name: string): any
			return DataStoreService:GetDataStore(name)
		end,
		has = function(kind: string, id: string): boolean
			if kind == "car" then
				return data.carDef(id) ~= nil
			end
			return data.skinDef(id) ~= nil
		end,
		pay = function(userId: number, p: any): boolean
			if not towns:isOpen(userId) then
				return false
			end
			local gameStore = require(Game.store).useGame
			towns:_with(userId, function(s: any)
				s.visitorPrize({ coins = p.coins, parts = 0, bucks = p.gems, xp = p.xp, seq = 0 })
				local def = p.car and data.carDef(p.car)
				if def then
					local cars = table.clone(gameStore.getState().cars or {})
					local uid = "c" .. string.lower(string.sub(string.gsub(HttpService:GenerateGUID(false), "-", ""), 1, 14))
					table.insert(cars, { uid = uid, model = p.car, color = (def.colors or { "#1a1a1a" })[1], upgrades = { engine = 0, turbo = 0, tires = 0, weight = 0 } })
					gameStore.setState({ cars = cars, updatedAt = now() })
				end
				if p.skin and data.skinDef(p.skin) then
					local skins = table.clone(gameStore.getState().skins or {})
					if not table.find(skins, p.skin) then
						table.insert(skins, p.skin)
						gameStore.setState({ skins = skins, updatedAt = now() })
					end
				end
			end)
			saveId(userId)
			local player = Players:GetPlayerByUserId(userId)
			if player then
				push(player, true)
			end
			return true
		end,
	})
end

-- Team heists (server/Heists, shared/Heists; client/Heist and Popups/Heist draw them): crews plan
-- at The Hideout's table behind the Velora Reserve, crack a bank, carry the bags to the van and
-- lose the police (server/Chase forced on at the heist's stars); every escaper gets the whole take.
do
	local data = require(Game.data) :: any
	local ChaseServer = require(script.Chase) :: any
	local function level(uid: number): number
		local lv = 1
		pcall(function()
			lv = tonumber(towns:save(uid).level) or 1
		end)
		return lv
	end
	require(script.Heists).start_(remotes, world, {
		clock = function(): number
			return workspace:GetServerTimeNow()
		end,
		now = os.time,
		xpGain = function(lv: number, xp: number): number
			return data.xpGain(lv, xp)
		end,
		plain = function(name: string): any
			return DataStoreService:GetDataStore(name)
		end,
		week = function(): string
			return data.weekKey(os.time() * 1000)
		end,
		ordered = function(name: string): any
			return DataStoreService:GetOrderedDataStore(name)
		end,
		carDef = function(id: string): boolean
			return data.carDef(id) ~= nil
		end,
		pay = function(userId: number, p: any): boolean
			if not towns:isOpen(userId) then
				return false
			end
			local gameStore = require(Game.store).useGame
			towns:_with(userId, function(s: any)
				s.visitorPrize({ coins = p.coins, parts = 0, bucks = p.gems, xp = p.xp, seq = 0 })
				-- (The Bullion, on the twentieth getaway.)
				local def = p.car and data.carDef(p.car)
				if def then
					local cars = table.clone(gameStore.getState().cars or {})
					local uid = "c" .. string.lower(string.sub(string.gsub(HttpService:GenerateGUID(false), "-", ""), 1, 14))
					table.insert(cars, { uid = uid, model = p.car, color = (def.colors or { "#1a1a1a" })[1], upgrades = { engine = 0, turbo = 0, tires = 0, weight = 0 } })
					gameStore.setState({ cars = cars, updatedAt = now() })
				end
			end)
			saveId(userId)
			local player = Players:GetPlayerByUserId(userId)
			if player then
				push(player, true)
			end
			return true
		end,
	}, {
		force = function(player: Player, stars: number)
			if chaseState then
				ChaseServer.force(chaseState, player.UserId, stars)
			end
		end,
		clear = function(player: Player)
			if chaseState then
				ChaseServer.unforce(chaseState, player.UserId)
			end
		end,
		hook = function(fn: (Player, string) -> ())
			if chaseState then
				chaseState.heist = function(userId: number, how: string)
					local player = Players:GetPlayerByUserId(userId)
					if player then
						fn(player, how)
					end
				end
			end
		end,
	}, {
		level = level,
		tables = function(plan: (Player) -> ())
			(QuestHooks :: any).plan = plan
		end,
		-- A getaway counts towards their crew's trophies (shared/CrewHQ done).
		counted = function(userId: number, _paid: any)
			task.spawn(pcall, function()
				local crew = (QuestHooks :: any).crewRow.crewOf[userId]
				if crew then
					(QuestHooks :: any).hq.deps.hq:change(crew.id, function(hq: any): boolean
						if hq.level < 1 then
							return false
						end
						hq.done.heist += 1
						return true
					end)
				end
			end)
		end,
		-- The best PI among the player's own cars (the getaway van drives at least as well).
		bestPI = function(userId: number): number
			local best = 0
			pcall(function()
				for _, c in towns:save(userId).cars or {} do
					local def = data.carDef(c.model)
					if def then
						local up = if type(c.upgrades) == "table" then c.upgrades else {}
						local ups = {}
						for _, k in { "engine", "turbo", "tires", "weight" } do
							ups[k] = if type(up[k]) == "number" then up[k] else 0
						end
						best = math.max(best, data.performance(def, ups, c.mods))
					end
				end
			end)
			return best
		end,
	})
end

local rollsInfo: (Player) -> any
-- Lucky Roll (server/Rolls, odds in shared/RollOdds): free car rolls earned by playing, luck
-- potions, a shout-out and server luck for big pulls, and this week's rarest pulls.
local rolls: any
do
	local RollOdds = require(ReplicatedStorage.Shared:WaitForChild("RollOdds")) :: any
	local data = require(Game.data) :: any
	local gameStore = require(Game.store).useGame
	local store: any = nil
	pcall(function()
		store = DataStoreService:GetDataStore("Rolls_v1")
	end)
	local mem: { [number]: any } = {}
	local shoutEvent = Instance.new("RemoteEvent")
	shoutEvent.Name = "RollShout"
	shoutEvent.Parent = remotes
	-- ("Rolls3": a log scale, so pulls from 1 in 2 up to 1 in septillions all sort and none round
	-- to 0, the Rolls2 scale's limit past 1 in a trillion.)
	local board = Boards.new("Rolls3", {
		ordered = function(name: string): any
			return DataStoreService:GetOrderedDataStore(name)
		end,
		plain = function(name: string): any
			return DataStoreService:GetDataStore(name)
		end,
	}, os.clock)
	local function week(): string
		return data.weekKey(os.time() * 1000)
	end
	-- The board keeps the lowest value: 40 - log10(X), in tens of thousands of a step (seconds;
	-- stored as ms), so the rarest pull is first; boardX turns one back into X.
	local function boardValue(x: number): number
		return (40 - math.log10(math.max(1, x))) * 10
	end
	local function boardX(t: number): number
		return 10 ^ (40 - t / 10)
	end
	local function carName(model: string): string
		local def = data.carDef(model)
		return if def then def.name else model
	end
	local rand = Random.new()
	-- Friends or crewmates in this server, per player (counted every 30 seconds below).
	local together: { [number]: number } = {}
	task.spawn(function()
		while true do
			local list = Players:GetPlayers()
			-- Each player's crew (crewBadge is cached for a few minutes, so this reads little).
			local crewOf: { [number]: any } = {}
			for _, p in list do
				local b = crewBadge(p.UserId)
				crewOf[p.UserId] = if type(b) == "table" then b.id else nil
			end
			for _, p in list do
				local n = 0
				local crew = crewOf[p.UserId]
				for _, o in list do
					if o ~= p then
						local mate = crew ~= nil and crewOf[o.UserId] == crew
						if mate or areFriends(p, o.UserId) then
							n += 1
						end
					end
				end
				together[p.UserId] = n
			end
			for id in together do
				if not Players:GetPlayerByUserId(id) then
					together[id] = nil
				end
			end
			task.wait(30)
		end
	end)
	-- What a pull is called: "Gold Raiden", a skin's name, or an aura's.
	local function rollName(model: string, look: string?): string
		if look == "skins" then
			local def = data.skinDef(model) or data.modSkinDef(model)
			return if def and def.name then def.name else model
		elseif look == "auras" then
			return RollOdds.AURA_NAMES[model] or model
		end
		local shiny = RollOdds.shiny(look)
		return (if shiny then shiny.name .. " " else "") .. carName(model)
	end
	rolls = Rolls.new({
		-- (QuestHooks.rolls, set below: the side quests' prize bundles give auras.)
		now = os.time,
		rand = function(): number
			return rand:NextNumber()
		end,
		load = function(userId: number): any
			if not store then
				return mem[userId]
			end
			local ok, v = pcall(function()
				return store:GetAsync(`u_{userId}`)
			end)
			if not ok then
				return false
			end
			return v
		end,
		save = function(userId: number, rec: any)
			if not store then
				mem[userId] = table.clone(rec)
				return
			end
			pcall(function()
				store:SetAsync(`u_{userId}`, rec)
			end)
		end,
		level = function(userId: number): number
			local ok, lv = pcall(function()
				return towns:save(userId).level
			end)
			return if ok and type(lv) == "number" then lv else 1
		end,
		-- Coins for a Lucky Dice or Roll Speed upgrade (short of coins, the push opens the game's
		-- "need more coins" panel).
		spend = function(userId: number, coins: number, what: string): boolean
			if not towns:isOpen(userId) then
				return false
			end
			local paid = false
			pcall(towns._with, towns, userId, function(s: any)
				if (s.coins or 0) < coins then
					s.showNeed("coins", coins - (s.coins or 0), what)
					return
				end
				gameStore.setState({ coins = s.coins - coins, updatedAt = now() })
				paid = true
			end)
			if paid then
				saveId(userId)
			end
			local player = Players:GetPlayerByUserId(userId)
			if player then
				push(player, paid)
			end
			return paid
		end,
		grant = function(userId: number, model: string, finish: string?): any
			if not towns:isOpen(userId) then
				return nil
			end
			local def = data.carDef(model)
			if not def then
				return nil
			end
			local shiny = {}
			for _, v in RollOdds.SHINY do
				shiny[v.id] = true
			end
			local ok, got = pcall(towns._with, towns, userId, function(s: any): any
				for _, c in s.cars or {} do
					-- The plain car is owned by any one not in a shiny finish; a shiny one by one
					-- in that finish.
					local same = if finish then c.finish == finish else not shiny[c.finish or "gloss"]
					if c.model == model and same then
						-- A duplicate pays back part of its price (gems for a car sold for gems).
						local coins = math.floor((def.price or 0) * RollOdds.DUPE_SHARE)
						local bucks = if coins == 0 then math.ceil((def.bucks or 0) * RollOdds.DUPE_SHARE) else 0
						local stats = table.clone(s.stats or {})
						stats.coinsEarned = (stats.coinsEarned or 0) + coins
						gameStore.setState({ coins = (s.coins or 0) + coins, bucks = (s.bucks or 0) + bucks, stats = stats, updatedAt = now() })
						return { dupe = true, coins = if coins > 0 then coins else nil, bucks = if bucks > 0 then bucks else nil, color = c.color }
					end
				end
				local cars = table.clone(s.cars or {})
				local colors = def.colors or { "#e53935" }
				local uid = "r" .. string.lower(string.sub(string.gsub(HttpService:GenerateGUID(false), "-", ""), 1, 14))
				local color = colors[rand:NextInteger(1, #colors)]
				table.insert(cars, { uid = uid, model = model, color = color, finish = finish, upgrades = { engine = 0, turbo = 0, tires = 0, weight = 0 } })
				local stats = table.clone(s.stats or {})
				stats.carsBought = (stats.carsBought or 0) + 1
				gameStore.setState({ cars = cars, stats = stats, updatedAt = now() })
				return { dupe = false, color = color }
			end)
			if not ok then
				warn(`[Cartopia] roll grant: {got}`)
				return nil
			end
			saveId(userId)
			local player = Players:GetPlayerByUserId(userId)
			if player then
				push(player, true)
			end
			return got
		end,
		-- A rolled skin joins the town's skins; one already owned (bought, crate or unlocked by
		-- level) pays coins by its tier instead (RollOdds.SKIN_DUPE).
		grantSkin = function(userId: number, skin: string, tier: string): any
			-- Body skins go in `skins`, part skins (for spoilers, hoods...) in `modSkins`, as from crates.
			local part = data.skinDef(skin) == nil
			if not towns:isOpen(userId) or (part and not data.modSkinDef(skin)) then
				return nil
			end
			local key = if part then "modSkins" else "skins"
			local ok, got = pcall(towns._with, towns, userId, function(s: any): any
				local owned = false
				for _, id in (if part then data.ownedModSkins(s) else data.ownedSkins(s)) do
					if id == skin then
						owned = true
						break
					end
				end
				if owned then
					local coins = RollOdds.SKIN_DUPE[tier] or 0
					local stats = table.clone(s.stats or {})
					stats.coinsEarned = (stats.coinsEarned or 0) + coins
					gameStore.setState({ coins = (s.coins or 0) + coins, stats = stats, updatedAt = now() })
					return { dupe = true, coins = if coins > 0 then coins else nil }
				end
				local skins = table.clone(s[key] or {})
				table.insert(skins, skin)
				gameStore.setState({ [key] = skins, updatedAt = now() })
				return { dupe = false }
			end)
			if not ok then
				warn(`[Cartopia] roll skin: {got}`)
				return nil
			end
			saveId(userId)
			local player = Players:GetPlayerByUserId(userId)
			if player then
				push(player, true)
			end
			return got
		end,
		-- The roll's cars and skins this player owns (Collector luck), read from their open town.
		owned = function(userId: number): { string }
			local s = towns.states[userId]
			local out = {}
			if type(s) ~= "table" then
				return out
			end
			local seen = {}
			for _, c in s.cars or {} do
				if type(c) == "table" and type(c.model) == "string" and not seen[c.model] and RollOdds.tierOf(c.model) then
					seen[c.model] = true
					table.insert(out, "cars:" .. c.model)
				end
			end
			local okA, skins = pcall(data.ownedSkins, s)
			local okB, modSkins = pcall(data.ownedModSkins, s)
			for _, list in { if okA then skins else {}, if okB then modSkins else {} } do
				for _, id in list or {} do
					if type(id) == "string" and not seen["s:" .. id] and RollOdds.tierOf(id, "skins") then
						seen["s:" .. id] = true
						table.insert(out, "skins:" .. id)
					end
				end
			end
			return out
		end,
		-- Golden Keys found (and the Key Master title), friends or crewmates here, a hub event on.
		extras = function(userId: number): any
			local player = Players:GetPlayerByUserId(userId)
			if not player then
				return {}
			end
			local found = player:GetAttribute("GoldenKeys")
			local keys = 0
			if type(found) == "string" and #found > 0 then
				keys = #string.split(found, ",")
			end
			local ev = workspace:GetAttribute("HubEvent")
			local live = false
			if type(ev) == "string" then
				local okEv, st = pcall(HttpService.JSONDecode, HttpService, ev)
				live = okEv and type(st) == "table" and st.phase == "live"
			end
			return { keys = keys, keyMaster = player:GetAttribute("KeyMaster") == true, friends = together[userId] or 0, event = live }
		end,
		shout = function(userId: number, model: string, x: number, variant: string?)
			local player = Players:GetPlayerByUserId(userId)
			local pool = if variant == "skins" or variant == "auras" then variant else "cars"
			local tier = RollOdds.tierOf(model, pool)
			workspace:SetAttribute("ServerLuckUntil", os.time() + RollOdds.SERVER_SECONDS)
			shoutEvent:FireAllClients({
				id = userId,
				name = if player then player.DisplayName else "Someone",
				model = model,
				kind = pool,
				car = rollName(model, variant),
				variant = variant,
				x = x,
				tier = if tier then tier.id else nil,
				seconds = RollOdds.SERVER_SECONDS,
			})
		end,
		board = function(userId: number, model: string, x: number, variant: string?)
			local player = Players:GetPlayerByUserId(userId)
			task.spawn(function()
				pcall(function()
					board:submit(week(), userId, boardValue(x), { town = if player then player.DisplayName else "", car = model, look = variant })
				end)
			end)
		end,
		changed = function(userId: number, rec: any)
			local player = Players:GetPlayerByUserId(userId)
			if player then
				player:SetAttribute("Rolls", rec.rolls)
				-- The aura worn, drawn around the player and behind their car by client/Auras.
				player:SetAttribute("Aura", rec.aura)
				local n = 0
				for _, v in rec.potions do
					n += v
				end
				player:SetAttribute("RollPotions", n)
			end
		end,
	})
	;(QuestHooks :: any).rolls = rolls
	-- Goal chests and level ups give potions.
	-- What players earn, by level (server/PayStats).
	local PayStats = require(script.PayStats) :: any
	local payStore: DataStore? = nil
	if not RunService:IsStudio() then
		local ok, ds = pcall(DataStoreService.GetDataStore, DataStoreService, PayStats.STORE)
		payStore = if ok then ds else nil
	end
	local pay = PayStats.new({
		sample = require(ReplicatedStorage.Shared:WaitForChild("PaySample")),
		store = payStore,
		skip = Admin.isAdmin,
		clock = os.clock,
		date = os.time,
		warn = warn,
	})
	task.spawn(function()
		while true do
			task.wait(PayStats.STEP)
			local levels: { [number]: number } = {}
			for userId, state in towns.states do
				levels[userId] = state.level
			end
			pay:count(levels)
		end
	end)
	game:BindToClose(function()
		pay:keep()
	end)
	towns.onChange = function(userId: number, before: any, after: any)
		-- (What it earned, for the pay by level: counting it must never stop the rest.)
		pcall(pay.changed, pay, userId, before, after)
		if not rolls:has(userId) then
			return
		end
		local bq, aq = before.quests, after.quests
		if type(aq) == "table" then
			if aq.dayChest and not (type(bq) == "table" and bq.dayChest) then
				rolls:chest(userId, "daily")
			end
			if aq.weekChest and not (type(bq) == "table" and bq.weekChest) then
				rolls:chest(userId, "weekly")
			end
		end
		local crewBefore, crewAfter = before.crewChests or 0, after.crewChests or 0
		if crewAfter > crewBefore and crewAfter - crewBefore <= 10 then
			for _ = 1, crewAfter - crewBefore do
				rolls:chest(userId, "crew")
			end
		end
		if type(before.level) == "number" and type(after.level) == "number" and after.level > before.level and after.level - before.level <= Generous.GIFT_MAX_JUMP then
			rolls:levelUp(userId, before.level, after.level)
		end
		-- A race won: a Lucky Potion (up to 3 a day).
		if type(before.racesWon) == "number" and type(after.racesWon) == "number" and after.racesWon == before.racesWon + 1 then
			rolls:raceWin(userId)
		end
	end
	-- Time played: a roll every 30 seconds (checked every 5), and a write every few minutes.
	task.spawn(function()
		local since = 0
		while true do
			task.wait(5)
			rolls:tick(5)
			since += 5
			if since >= 180 then
				since = 0
				for _, p in Players:GetPlayers() do
					task.spawn(rolls.flush, rolls, p.UserId)
				end
			end
		end
	end)
	Players.PlayerAdded:Connect(function(player)
		-- Once their town is open (so a roll can go in its garage).
		for _ = 1, 60 do
			if not player.Parent then
				return
			end
			if towns:isOpen(player.UserId) and rolls:join(player.UserId) then
				-- Luck-pack potions bought with Robux that this record hasn't had yet.
				pcall(rolls.claimPaid, rolls, player.UserId, boosts:state(player.UserId).potions)
				return
			end
			task.wait(5)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		writing += 1
		pcall(rolls.leave, rolls, player.UserId)
		writing -= 1
	end)
	-- The machine's menu: the stash, potions, luck and odds, and this week's rarest pulls.
	function rollsInfo(player: Player): any
		local info = rolls:info(player.UserId)
		if not info then
			return nil
		end
		local ok, b = pcall(board.board, board, week(), player.UserId, 10)
		local rows = {}
		if ok and type(b) == "table" then
			for _, r in b.top or {} do
				local x = math.floor(boardX(r.t) + 0.5)
				table.insert(rows, { name = r.town or "", car = rollName(r.car or "", r.look), model = r.car, kind = if r.look == "skins" or r.look == "auras" then r.look else "cars", x = x, me = r.owner == player.UserId })
			end
		end
		info.board = rows
		return info
	end
end

-- The December Advent Calendar (server/Advent, gifts in shared/Advent): one free gift a day, paid
-- straight into the town (rolls and potions into Lucky Roll's stash), saved at once.
local AdventGifts = require(ReplicatedStorage.Shared:WaitForChild("Advent")) :: any
-- Pays a gift in the Advent gift shape (coins "s"/"b", bucks, parts, fuel, crate(s), rolls,
-- potion(s)) into the town and Lucky Roll's stash. sources: crate kind -> free crate prefix; tag
-- makes each free crate id unique; toast: words shown (nil = none). quiet: the caller saves.
local function payGift(userId: number, gift: any, sources: { [string]: string }, tag: string, toast: ((text: string) -> string)?, quiet: boolean?): boolean
	if not towns:isOpen(userId) then
		return false
	end
	local gameStore = require(Game.store).useGame
	local level = towns:save(userId).level or 1
	local text = AdventGifts.describe(gift, level)
	towns:_with(userId, function(s: any)
		local change: { [string]: any } = { updatedAt = now() }
		local add = { coins = AdventGifts.coinsFor(gift.coins, level), bucks = gift.bucks, parts = gift.parts, fuel = gift.fuel }
		for k, v in add do
			if type(v) == "number" and v > 0 then
				change[k] = (s[k] or 0) + v
			end
		end
		if gift.crate then
			local free = table.clone(s.freeCrates or {})
			local prefix = sources[gift.crate] or "advent"
			for i = 1, gift.crates or 1 do
				-- The prefix picks the crate (game/cups.ts freeCrateOf, shared/Generous).
				table.insert(free, `{prefix}-{tag}-{i}-{HttpService:GenerateGUID(false)}`)
			end
			change.freeCrates = free
		end
		gameStore.setState(change)
		if not quiet and toast then
			s.toast(toast(text))
		end
	end)
	if gift.rolls then
		rolls:addRolls(userId, gift.rolls)
	end
	if gift.potion then
		rolls:give(userId, gift.potion, gift.potions or 1)
	end
	-- Open All saves and refreshes once, after every door is paid.
	if quiet then
		return true
	end
	saveId(userId)
	local player = Players:GetPlayerByUserId(userId)
	if player then
		push(player, true)
	end
	return true
end
local advent = Advent.roblox(function(userId: number, gift: any, day: number, year: number, quiet: boolean?): boolean
	return payGift(userId, gift, AdventGifts.CRATE_SOURCE, `{year}-{day}`, function(text: string): string
		return `🎄 Day {day} gift: {text}!`
	end, quiet)
end, function(userId: number): boolean
	return towns:isOpen(userId) and rolls:has(userId)
end, function(userId: number): number
	return towns:save(userId).level or 1
end)
-- Daily Rewards, the 7-day login streak (server/LoginRewards, gifts in shared/LoginRewards): its
-- own DataStore, moved on before paying; paid like an Advent gift and saved at once.
local LoginGifts = require(ReplicatedStorage.Shared:WaitForChild("LoginRewards")) :: any
local loginRewards = LoginRewards.roblox(function(userId: number, gift: any, step: number, day: number): boolean
	return payGift(userId, gift, LoginGifts.CRATE_SOURCE, `{day}-{step}`, function(text: string): string
		return `📅 Day {step} reward: {text}!`
	end)
end, function(userId: number): boolean
	return towns:isOpen(userId) and rolls:has(userId)
end, function(userId: number, i: number, m: any)
	-- Streak prizes (shared/LoginRewards.MILESTONES): the crate into the town, the aura into
	-- Lucky Roll's stash; titles show from the streak record itself.
	if m.crate then
		payGift(userId, { crate = m.crate }, LoginGifts.CRATE_SOURCE, `streak{m.at}`, function(): string
			return `🔥 {m.at} days in a row: a Diamond Crate!`
		end)
	end
	if m.aura then
		rolls:grantAura(userId, m.aura)
	end
	local _ = i
end)
-- The weekly events and monthly championship (server/Events, rules in shared/EventDefs). Counts
-- come from server/QuestHooks, the town's changes (push), the Daily Spin, visits and ratings, and
-- the drive and drift trackers below; milestones pay like Daily Rewards gifts.
do
	local EventDefs = require(ReplicatedStorage.Shared:WaitForChild("EventDefs")) :: any
	local Events = require(script.Events) :: any
	local events = Events.roblox({
		counted = function(userId: number, stat: string, n: number)
			(QuestHooks :: any).missions:count(userId, stat, n)
		end,
		pay = function(userId: number, gift: any, tag: string): boolean
			return payGift(userId, gift, EventDefs.CRATE_SOURCE, tag, function(text: string): string
				return `🏆 Event reward: {text}!`
			end)
		end,
		aura = function(userId: number, id: string): boolean
			return rolls:grantAura(userId, id)
		end,
		-- The month's event car (EventDefs.MONTH.car); champion: in its champion paint (their
		-- Void Monarch repainted, or a new one in that paint).
		car = function(userId: number, _month: string, champion: boolean): boolean
			local data = require(Game.data) :: any
			local gameStore = require(Game.store).useGame
			local car = EventDefs.MONTH.car
			if not car or not towns:isOpen(userId) or not data.carDef(car.id) then
				return false
			end
			local ok, got = pcall(towns._with, towns, userId, function(s: any): any
				local cars = table.clone(s.cars or {})
				for i, c in cars do
					if c.model == car.id then
						if not champion then
							return "owned"
						end
						local cc = table.clone(c)
						cc.color = car.champion
						cars[i] = cc
						gameStore.setState({ cars = cars, updatedAt = now() })
						return "painted"
					end
				end
				local uid = "e" .. string.lower(string.sub(string.gsub(HttpService:GenerateGUID(false), "-", ""), 1, 14))
				table.insert(cars, { uid = uid, model = car.id, color = if champion then car.champion else (data.carDef(car.id).colors or { "#2a0b4a" })[1], upgrades = { engine = 0, turbo = 0, tires = 0, weight = 0 } })
				gameStore.setState({ cars = cars, updatedAt = now() })
				return "new"
			end)
			if not ok then
				warn(`[Cartopia] event car: {got}`)
				return false
			end
			local p = Players:GetPlayerByUserId(userId)
			if p then
				towns:_with(userId, function(st: any)
					st.toast(if champion then `👑 Champion paint on your {car.name}!` else `🚗 New car: {car.name}!`)
				end)
				saveId(userId)
				push(p, true)
			end
			return true
		end,
		-- (After the caller's turn: a count can come from inside another town turn.)
		toast = function(userId: number, text: string)
			task.defer(function()
				local p = Players:GetPlayerByUserId(userId)
				if p and towns:isOpen(userId) then
					pcall(towns._with, towns, userId, function(st: any)
						st.toast(text)
					end)
					push(p)
				end
			end)
		end,
	})
	-- New Year's Eve: watching a fireworks show gives the Class of 2027 title + Fireworks 2027 aura.
	require(script.FireworksWatch).start({
		hasTitle = function(userId: number, title: string): boolean?
			local rec = events.recs[userId]
			return if rec then table.find(rec.titles, title) ~= nil else nil
		end,
		giveTitle = function(userId: number, title: string): boolean
			return events:giveTitle(userId, title)
		end,
		hasAura = function(userId: number, id: string): boolean?
			local rec = rolls.records[userId]
			return if rec then (rec.auras[id] or 0) > 0 else nil
		end,
		giveAura = function(userId: number, id: string): boolean
			return rolls:grantAura(userId, id)
		end,
		admin = function(userId: number): boolean
			return Admin.IDS[userId] == true
		end,
	})
	-- The Daily Treasure Hunt (server/TreasureHunt, rules in shared/TreasureHunt): a chest a day,
	-- paid like a Daily Reward; milestones give titles (Events.giveTitle), the Gold Dust aura and
	-- the Gold Rush car.
	do
		local HuntRules = require(ReplicatedStorage.Shared:WaitForChild("TreasureHunt")) :: any
		local function giveCar(userId: number, id: string, name: string): boolean
			local data = require(Game.data) :: any
			local gameStore = require(Game.store).useGame
			local def = data.carDef(id)
			if not towns:isOpen(userId) or not def then
				return false
			end
			local ok, got = pcall(towns._with, towns, userId, function(s: any): any
				local cars = table.clone(s.cars or {})
				for _, c in cars do
					if c.model == id then
						return "owned"
					end
				end
				local uid = "h" .. string.lower(string.sub(string.gsub(HttpService:GenerateGUID(false), "-", ""), 1, 14))
				table.insert(cars, { uid = uid, model = id, color = (def.colors or { "#ffc531" })[1], upgrades = { engine = 0, turbo = 0, tires = 0, weight = 0 } })
				gameStore.setState({ cars = cars, updatedAt = now() })
				s.toast(`🚗 New car: {name}!`)
				return "new"
			end)
			if not ok then
				warn(`[Cartopia] treasure car: {got}`)
				return false
			end
			saveId(userId)
			local p = Players:GetPlayerByUserId(userId)
			if p then
				push(p, true)
			end
			return true
		end
		require(script.TreasureHunt).roblox({
			ready = function(userId: number): boolean
				return towns:isOpen(userId) and rolls:has(userId)
			end,
			pay = function(userId: number, gift: any, tag: string, tier: any): boolean
				-- (No toast: the chest's own prize card shows exactly what was inside.)
				return payGift(userId, gift, HuntRules.CRATE_SOURCE, `{tier.id}{tag}`, nil)
			end,
			catchup = function(userId: number, rec: any)
				for _, m in HuntRules.MILESTONES do
					if rec.total < m.at then
						continue
					end
					local ev = events.recs[userId]
					if m.title and ev and not table.find(ev.titles, m.title) then
						events:giveTitle(userId, m.title)
					end
					local rr = rolls.records[userId]
					if m.aura and rr and (rr.auras[m.aura] or 0) == 0 then
						rolls:grantAura(userId, m.aura)
					end
					if m.car then
						-- (Owned already: nothing. Until the car's model is in the game data.carDef has
						-- no Gold Rush, so it waits for a later chest or visit.)
						giveCar(userId, m.car, HuntRules.CAR_NAME)
					end
				end
			end,
		})
	end
	-- Barn finds (server/BarnFinds, rules and Kegan's prizes in shared/BarnFinds): a found car is
	-- towed into the player's own town, then goes onto Rusty's lot (restored like any rescued car)
	-- with its coins, XP and gems (visitorPrize: the lot, the pay and the coins-earned stat in one
	-- change); the full week's Lucky Potion goes into Lucky Roll; milestones give titles
	-- (Events.giveTitle), the Rust Dust aura and the Hayloft Special car.
	do
		local BarnRules = require(ReplicatedStorage.Shared:WaitForChild("BarnFinds")) :: any
		local function barnCar(userId: number, id: string): boolean
			local def = (require(Game.data) :: any).carDef(id)
			if not towns:isOpen(userId) or not def then
				return false
			end
			local gameStore = require(Game.store).useGame
			local ok = pcall(towns._with, towns, userId, function(s: any)
				for _, c in s.cars or {} do
					if c.model == id then
						return
					end
				end
				local cars = table.clone(s.cars or {})
				local uid = "f" .. string.lower(string.sub(string.gsub(HttpService:GenerateGUID(false), "-", ""), 1, 14))
				table.insert(cars, { uid = uid, model = id, color = (def.colors or { "#c0392b" })[1], upgrades = { engine = 0, turbo = 0, tires = 0, weight = 0 } })
				gameStore.setState({ cars = cars, updatedAt = now() })
				s.toast(`🚗 New car: {BarnRules.CAR_NAME}!`)
			end)
			if ok then
				saveId(userId)
			end
			return ok
		end
		require(script.BarnFinds).roblox({
			ready = function(userId: number): boolean
				return towns:isOpen(userId) and rolls:has(userId)
			end,
			room = function(userId: number): boolean
				local data = require(Game.data) :: any
				return #(towns:save(userId).junkyard or {}) < data.STORAGE_MAX
			end,
			pay = function(userId: number, slot: any, pay: any, full: boolean): boolean
				if not towns:isOpen(userId) then
					return false
				end
				local gems = pay.gems + (if full then BarnRules.FULL_WEEK.gems else 0)
				local uid = "b" .. string.lower(string.sub(string.gsub(HttpService:GenerateGUID(false), "-", ""), 1, 14))
				local ok = pcall(towns._with, towns, userId, function(s: any)
					-- (No toast: the find's own card shows exactly what came with it.)
					s.visitorPrize({ coins = pay.coins, parts = 0, bucks = gems, xp = pay.xp, seq = 0, car = { uid = uid, model = slot.model, rarity = slot.rarity } })
				end)
				if full then
					rolls:give(userId, BarnRules.FULL_WEEK.potion, 1)
				end
				saveId(userId)
				local p = Players:GetPlayerByUserId(userId)
				if p then
					push(p, true)
				end
				return ok
			end,
			catchup = function(userId: number, rec: any)
				for _, m in BarnRules.MILESTONES do
					if rec.total < m.at then
						continue
					end
					local ev = events.recs[userId]
					if m.title and ev and not table.find(ev.titles, m.title) then
						events:giveTitle(userId, m.title)
					end
					local rr = rolls.records[userId]
					if m.aura and rr and (rr.auras[m.aura] or 0) == 0 then
						rolls:grantAura(userId, m.aura)
					end
					if m.car then
						-- (Owned already: nothing. Until its model is in the game, data.carDef has no
						-- Hayloft Special, so it waits for a later find or visit.)
						barnCar(userId, m.car)
					end
				end
			end,
			home = function(player: Player, at: Vector3): boolean
				local i = World.plotAt(at)
				return i ~= nil and slots[i] == player
			end,
		})
	end
	-- The Explorer's Book (server/ExplorerBook, pages and Kegan's prizes in shared/ExplorerBook):
	-- 2,500 coins a new page, each full chapter's coins, gems and title, and the whole book's
	-- Wayfinder car, aura and Master Explorer title. Titles go in the events' list (worn like the
	-- others), the aura in Lucky Roll's (worn at once), coins/gems/car into the town.
	require(script.ExplorerBook).start(remotes, {
		pay = function(userId: number, prize: any): boolean
			if not towns:isOpen(userId) or not events:loaded(userId) or not rolls:has(userId) then
				return false
			end
			if prize.aura and (rolls.records[userId].auras[prize.aura] or 0) <= 0 then
				if not rolls:grantAura(userId, prize.aura) then
					return false
				end
				pcall(rolls.wear, rolls, userId, prize.aura)
			end
			if prize.title and not events:giveTitle(userId, prize.title) then
				return false
			end
			local gameStore = require(Game.store).useGame
			local okPay = pcall(towns._with, towns, userId, function(s: any)
				local change: { [string]: any } = { updatedAt = now(), coins = (s.coins or 0) + (prize.coins or 0) }
				if (prize.gems or 0) > 0 then
					change.bucks = (s.bucks or 0) + prize.gems
				end
				local def = prize.car and (require(Game.data) :: any).carDef(prize.car)
				if def then
					local has = false
					for _, c in s.cars or {} do
						if c.model == prize.car then
							has = true
						end
					end
					if not has then
						local cars = table.clone(s.cars or {})
						local uid = "b" .. string.lower(string.sub(string.gsub(HttpService:GenerateGUID(false), "-", ""), 1, 14))
						table.insert(cars, { uid = uid, model = prize.car, color = (def.colors or { "#1a1a1a" })[1], upgrades = { engine = 0, turbo = 0, tires = 0, weight = 0 } })
						change.cars = cars
					end
				elseif prize.car then
					warn(`[Cartopia] Explorer's Book car {prize.car} isn't in the game's cars`)
				end
				gameStore.setState(change)
			end)
			if not okPay then
				return false
			end
			saveId(userId)
			local player = Players:GetPlayerByUserId(userId)
			if player then
				push(player, true)
			end
			return true
		end,
		ranks = function(userId: number): { [string]: boolean }?
			if not towns:isOpen(userId) then
				return nil
			end
			local RollOdds = require(ReplicatedStorage.Shared:WaitForChild("RollOdds")) :: any
			local out = {}
			for _, c in towns:save(userId).cars or {} do
				local t = type(c) == "table" and type(c.model) == "string" and RollOdds.tierOf(c.model)
				if t then
					out[string.lower(t.name)] = true
				end
			end
			return out
		end,
		sideQuests = function(text: any): { [string]: number }
			return (require(ReplicatedStorage.Shared:WaitForChild("SideQuests")) :: any).decode(text)
		end,
		keys = function(text: any): { [string]: boolean }
			return (require(ReplicatedStorage.Shared:WaitForChild("GoldenKeys")) :: any).decode(text)
		end,
	})
	-- The Citywide Mystery (server/LineZero, rules and Kegan's prizes in shared/LineZero): each clue
	-- pays its coins and gems into the town and finds its page in the Explorer's Book.
	require(script.LineZero).roblox({
		ready = function(userId: number): boolean
			return towns:isOpen(userId)
		end,
		pay = function(userId: number, coins: number, gems: number): boolean
			if not towns:isOpen(userId) then
				return false
			end
			local gameStore = require(Game.store).useGame
			local ok = pcall(towns._with, towns, userId, function(s: any)
				gameStore.setState({ coins = (s.coins or 0) + coins, bucks = (s.bucks or 0) + gems, updatedAt = now() })
			end)
			if not ok then
				return false
			end
			saveId(userId)
			local player = Players:GetPlayerByUserId(userId)
			if player then
				push(player, true)
			end
			return true
		end,
		page = function(userId: number, key: string)
			require(script.ExplorerBook).mark(userId, key)
		end,
		title = function(userId: number, title: string): boolean
			local ev = (QuestHooks :: any).events
			return ev ~= nil and ev:giveTitle(userId, title)
		end,
		potion = function(userId: number, id: string): boolean
			return rolls:give(userId, id, 1)
		end,
	})
	-- Storm chasing (server/Storms, rules and Kegan's approved pay in shared/Storms): probe hits,
	-- photos and core punches paid into the town (visitorPrize: coins, XP and gems with the
	-- coins-earned stat), the Storm Kit bought with coins.
	do
		require(script.Storms).roblox(remotes, {
			pay = function(userId: number, coins: number, xp: number, gems: number): boolean
				if not towns:isOpen(userId) then
					return false
				end
				local ok = pcall(towns._with, towns, userId, function(s: any)
					-- (No toast: the storm's cards show exactly what was paid.)
					s.visitorPrize({ coins = coins, parts = 0, bucks = gems, xp = xp, seq = 0 })
				end)
				saveId(userId)
				local player = Players:GetPlayerByUserId(userId)
				if player then
					push(player, true)
				end
				return ok
			end,
			spend = function(userId: number, coins: number, what: string): boolean
				if not towns:isOpen(userId) then
					return false
				end
				local paid = false
				pcall(towns._with, towns, userId, function(s: any)
					if (s.coins or 0) < coins then
						s.showNeed("coins", coins - (s.coins or 0), what)
						return
					end
					local gstore = require(Game:WaitForChild("store")) :: any
					gstore.useGame.setState({ coins = s.coins - coins, updatedAt = DateTime.now().UnixTimestampMillis })
					paid = true
				end)
				if paid then
					saveId(userId)
				end
				local player = Players:GetPlayerByUserId(userId)
				if player then
					push(player, paid)
				end
				return paid
			end,
			boost = function(userId: number, kind: string): number
				local ok, m = pcall(boosts.mult, boosts, userId, kind)
				return if ok and type(m) == "number" then m else 1
			end,
			-- A job shift or a heist under way: no probes and no core punch.
			busy = function(player: Player): boolean
				return player:GetAttribute("JobKind") ~= nil or player:GetAttribute("Heist") ~= nil
			end,
			-- Milestones (shared/Storms.MILESTONES): titles into the events' list, the Eye of the
			-- Storm aura (Lucky Roll's auras record), the Doppler into their garage.
			title = function(userId: number, title: string)
				local ev = events.recs[userId]
				if ev and not table.find(ev.titles, title) then
					events:giveTitle(userId, title)
				end
			end,
			hasTitle = function(userId: number, title: string): boolean
				local ev = events.recs[userId]
				-- (Not loaded: say yes, so nothing is given twice; the next visit tries again.)
				return ev == nil or table.find(ev.titles, title) ~= nil
			end,
			aura = function(userId: number, id: string): boolean
				return rolls:grantAura(userId, id)
			end,
			hasAura = function(userId: number, id: string): boolean?
				local rec = rolls.records[userId]
				return if rec then (rec.auras[id] or 0) > 0 else nil
			end,
			-- (Owned already: nothing. No such car in the game data yet: false, and catch-up tries
			-- again next visit.)
			car = function(userId: number, id: string): boolean
				local data = require(Game.data) :: any
				local gameStore = require(Game.store).useGame
				-- (Only a car really in the game data: carDef stands in "Coming Soon" for any id.)
				local def: any = nil
				for _, c in data.CARS do
					if c.id == id then
						def = c
					end
				end
				if not towns:isOpen(userId) or not def then
					return false
				end
				local ok, got = pcall(towns._with, towns, userId, function(s: any): any
					for _, c in s.cars or {} do
						if c.model == id then
							return "owned"
						end
					end
					local cars = table.clone(s.cars or {})
					local uid = "s" .. string.lower(string.sub(string.gsub(HttpService:GenerateGUID(false), "-", ""), 1, 14))
					table.insert(cars, { uid = uid, model = id, color = (def.colors or { "#5b6b3a" })[1], upgrades = { engine = 0, turbo = 0, tires = 0, weight = 0 } })
					gameStore.setState({ cars = cars, updatedAt = DateTime.now().UnixTimestampMillis })
					s.toast(`🚗 New car: {def.name}!`)
					return "new"
				end)
				if not ok then
					warn(`[Cartopia] storm car: {got}`)
					return false
				end
				if got == "new" then
					saveId(userId)
					local p = Players:GetPlayerByUserId(userId)
					if p then
						push(p, true)
					end
				end
				return true
			end,
		})
	end
	-- Fishing (server/Fishing, rules and Kegan's prizes in shared/Fishing): each catch's coins, XP
	-- and gems into the town (visitorPrize: one change with the coins-earned stat), milestone titles
	-- in the events' list, each new fish's Explorer's Book page (a free Fish Book chapter: no coins).
	do
		local clock = require(Game.clock) :: any
		local RollOdds = require(ReplicatedStorage.Shared:WaitForChild("RollOdds")) :: any
		local Book = require(script.ExplorerBook) :: any
		require(script.Fishing).roblox(remotes, {
			ready = function(userId: number): boolean
				return towns:isOpen(userId)
			end,
			night = function(): boolean
				return clock.isNight(DateTime.now().UnixTimestampMillis) == true
			end,
			potion = function(userId: number): number
				-- (Timed Lucky Potions only: the one-roll Miracle Potion stays for Lucky Roll.)
				local rr = rolls.records[userId]
				local best = 1
				if rr and type(rr.ends) == "table" then
					local t = os.time()
					for _, pot in RollOdds.POTIONS do
						if pot.seconds and (rr.ends[pot.id] or 0) > t then
							best = math.max(best, pot.luck)
						end
					end
				end
				return best
			end,
			spend = function(userId: number, coins: number, what: string): boolean
				if not towns:isOpen(userId) then
					return false
				end
				local paid = false
				pcall(towns._with, towns, userId, function(s: any)
					if (s.coins or 0) < coins then
						s.showNeed("coins", coins - (s.coins or 0), what)
						return
					end
					local gstore = require(Game:WaitForChild("store")) :: any
					gstore.useGame.setState({ coins = s.coins - coins, updatedAt = DateTime.now().UnixTimestampMillis })
					paid = true
				end)
				-- (Short of coins, the push opens the game's "need more coins" panel.)
				if paid then
					saveId(userId)
				end
				local player = Players:GetPlayerByUserId(userId)
				if player then
					push(player, paid)
				end
				return paid
			end,
			-- (The brass token for Fathom's toll machine: server/Fathom.)
			landed = function(userId: number, spot: string)
				local fathom = (GetIn :: any).fathom
				if fathom then
					fathom:landed(userId, spot)
				end
			end,
			boost = function(userId: number, kind: "coins" | "xp"): number
				local ok, m = pcall(boosts.mult, boosts, userId, kind)
				return if ok and type(m) == "number" then m else 1
			end,
			pay = function(userId: number, coins: number, xp: number, gems: number): boolean
				if not towns:isOpen(userId) then
					return false
				end
				local ok = pcall(towns._with, towns, userId, function(s: any)
					-- (No toast: the catch card shows exactly what was paid.)
					s.visitorPrize({ coins = coins, parts = 0, bucks = gems, xp = xp, seq = 0 })
				end)
				saveId(userId)
				local player = Players:GetPlayerByUserId(userId)
				if player then
					push(player, true)
				end
				return ok
			end,
			title = function(userId: number, title: string)
				local ev = events.recs[userId]
				if ev and not table.find(ev.titles, title) then
					events:giveTitle(userId, title)
				end
			end,
			hasTitle = function(userId: number, title: string): boolean
				local ev = events.recs[userId]
				-- (Not loaded: say yes, so nothing is given twice; the next visit tries again.)
				return ev == nil or table.find(ev.titles, title) ~= nil
			end,
			book = function(userId: number, key: string)
				Book.mark(userId, key)
			end,
			-- MASTER ANGLER's Undertow aura (Lucky Roll's auras record, as the secrets').
			aura = function(userId: number, id: string): boolean
				return rolls:grantAura(userId, id)
			end,
			hasAura = function(userId: number, id: string): boolean?
				local rec = rolls.records[userId]
				return if rec then (rec.auras[id] or 0) > 0 else nil
			end,
			-- MASTER ANGLER's Reel Rover into their garage (as the Treasure Hunt's Gold Rush). Owned
			-- already: nothing. No such car in the game data yet: false, and catch-up tries again.
			car = function(userId: number, id: string): boolean
				local data = require(Game.data) :: any
				local gameStore = require(Game.store).useGame
				local def = data.carDef(id)
				if not towns:isOpen(userId) or not def then
					return false
				end
				local ok, got = pcall(towns._with, towns, userId, function(s: any): any
					for _, c in s.cars or {} do
						if c.model == id then
							return "owned"
						end
					end
					local cars = table.clone(s.cars or {})
					local uid = "f" .. string.lower(string.sub(string.gsub(HttpService:GenerateGUID(false), "-", ""), 1, 14))
					table.insert(cars, { uid = uid, model = id, color = (def.colors or { "#1f6fa8" })[1], upgrades = { engine = 0, turbo = 0, tires = 0, weight = 0 } })
					gameStore.setState({ cars = cars, updatedAt = DateTime.now().UnixTimestampMillis })
					s.toast(`🚗 New car: {def.name}!`)
					return "new"
				end)
				if not ok then
					warn(`[Cartopia] fishing car: {got}`)
					return false
				end
				if got == "new" then
					saveId(userId)
					local p = Players:GetPlayerByUserId(userId)
					if p then
						push(p, true)
					end
				end
				return true
			end,
		})
	end
	-- Run your own business (server/Business, rules and Kegan's numbers in shared/Business): each
	-- order's coins and XP into the town (visitorPrize, as fishing's catches), purchases out of it.
	do
		local clock = require(Game.clock) :: any
		local bizSaved: { [number]: number } = {}
		Players.PlayerRemoving:Connect(function(p: Player)
			bizSaved[p.UserId] = nil
		end)
		local spendCoins = function(userId: number, coins: number, what: string): boolean
			if not towns:isOpen(userId) then
				return false
			end
			local paid = false
			pcall(towns._with, towns, userId, function(s: any)
				if (s.coins or 0) < coins then
					s.showNeed("coins", coins - (s.coins or 0), what)
					return
				end
				local gstore = require(Game:WaitForChild("store")) :: any
				gstore.useGame.setState({ coins = s.coins - coins, updatedAt = DateTime.now().UnixTimestampMillis })
				paid = true
			end)
			if paid then
				saveId(userId)
			end
			local player = Players:GetPlayerByUserId(userId)
			if player then
				push(player, paid)
			end
			return paid
		end
		require(script.Business).roblox(remotes, {
			ready = function(userId: number): boolean
				return towns:isOpen(userId)
			end,
			level = function(userId: number): number
				return tonumber(towns:save(userId).level) or 1
			end,
			hour = function(): number
				return tonumber(clock.townHour(DateTime.now().UnixTimestampMillis)) or 12
			end,
			spend = spendCoins,
			-- Daily and Weekly Goals' stats (shared/WorldQuests: bizCoins, supplyRuns, bizOwned).
			quest = function(userId: number, stat: string, n: number)
				QuestHooks.count(userId, stat, n)
			end,
			questSet = function(userId: number, stat: string, v: number)
				QuestHooks.set(userId, stat, v)
			end,
			-- Milestones (shared/Business.MILESTONES): titles, the Midas aura, the Magnate.
			title = function(userId: number, title: string)
				local ev = (QuestHooks :: any).events
				if ev and ev.recs[userId] and not table.find(ev.recs[userId].titles, title) then
					ev:giveTitle(userId, title)
				end
			end,
			hasTitle = function(userId: number, title: string): boolean
				local ev = (QuestHooks :: any).events
				local rec = ev and ev.recs[userId]
				-- (Not loaded: say yes, so nothing is given twice; the next visit tries again.)
				return rec == nil or table.find(rec.titles, title) ~= nil
			end,
			aura = function(userId: number, id: string): boolean
				return rolls ~= nil and rolls:grantAura(userId, id)
			end,
			hasAura = function(userId: number, id: string): boolean?
				local rec = rolls and rolls.records[userId]
				return if rec then (rec.auras[id] or 0) > 0 else nil
			end,
			-- (Owned already: true. Not in the game data yet: false, and catch-up tries again.)
			car = function(userId: number, id: string): boolean
				local data = require(Game.data) :: any
				local gameStore = require(Game.store).useGame
				local def: any = nil
				for _, c in data.CARS do
					if c.id == id then
						def = c
					end
				end
				if not towns:isOpen(userId) or not def then
					return false
				end
				local ok, got = pcall(towns._with, towns, userId, function(st: any): any
					for _, c in st.cars or {} do
						if c.model == id then
							return "owned"
						end
					end
					local cars = table.clone(st.cars or {})
					local uid = "s" .. string.lower(string.sub(string.gsub(HttpService:GenerateGUID(false), "-", ""), 1, 14))
					table.insert(cars, { uid = uid, model = id, color = (def.colors or { "#111215" })[1], upgrades = { engine = 0, turbo = 0, tires = 0, weight = 0 } })
					gameStore.setState({ cars = cars, updatedAt = DateTime.now().UnixTimestampMillis })
					st.toast(`🚗 New car: {def.name}!`)
					return "new"
				end)
				if not ok then
					warn(`[Cartopia] business car: {got}`)
					return false
				end
				if got == "new" then
					saveId(userId)
					local p = Players:GetPlayerByUserId(userId)
					if p then
						push(p, true)
					end
				end
				return true
			end,
			-- The dealership's other price: gems, or the Bank's "need more" card.
			spendGems = function(userId: number, gems: number, what: string): boolean
				if not towns:isOpen(userId) then
					return false
				end
				local gameStore = require(Game.store).useGame
				local ok, paid = pcall(towns._with, towns, userId, function(s: any): boolean
					if (s.bucks or 0) < gems then
						s.showNeed("bucks", gems - (s.bucks or 0), what)
						return false
					end
					gameStore.setState({ bucks = s.bucks - gems, updatedAt = DateTime.now().UnixTimestampMillis })
					return true
				end)
				paid = ok and paid == true
				if paid then
					saveId(userId)
				end
				local player = Players:GetPlayerByUserId(userId)
				if player then
					push(player, true)
				end
				return paid
			end,
			-- The dealership's test drive: a showroom car in its showroom paint, sat in at (x, z) facing
			-- yaw (built like an Island Rental, so it's never in their garage), and handed back after.
			testDrive = function(userId: number, car: string, paint: string, x: number, z: number, yaw: number): boolean
				local player = Players:GetPlayerByUserId(userId)
				if not player or GetIn.racing(player) then
					return false
				end
				local character = player.Character
				local humanoid = character and character:FindFirstChildOfClass("Humanoid")
				local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if not (character and humanoid and root) then
					return false
				end
				local m = GetIn.build({ model = car, color = paint })
				if not m then
					return false
				end
				m:SetAttribute("TestDrive", car)
				local ray = workspace:Raycast(Vector3.new(x, 400, z), Vector3.new(0, -800, 0))
				local y = if ray then ray.Position.Y else root.Position.Y
				local up = humanoid.HipHeight + root.Size.Y / 2
				root.AssemblyLinearVelocity = Vector3.zero
				local at = Vector3.new(x, y + up + 0.3, z)
				character:PivotTo(CFrame.lookAt(at, at + Vector3.new(math.sin(yaw), 0, math.cos(yaw))))
				GetIn.forget(player)
				Drive.set(player, m)
				player:SetAttribute("TestDrive", car)
				return true
			end,
			endDrive = function(userId: number)
				local player = Players:GetPlayerByUserId(userId)
				if not player then
					return
				end
				player:SetAttribute("TestDrive", nil)
				local character = player.Character
				local c = character and character:FindFirstChild("Car")
				if c and c:GetAttribute("TestDrive") then
					-- (Out of the showroom car and on foot by the forecourt.)
					Drive.set(player, false)
				end
			end,
			-- A Tyre Fix (the tuning garage's treat): mends one flat tyre in their town, free. True if
			-- it found one.
			fixFlat = function(userId: number): boolean
				if not towns:isOpen(userId) then
					return false
				end
				local data = require(Game.data) :: any
				local ok, fixed = pcall(towns._with, towns, userId, function(s: any): boolean
					for _, c in s.cars or {} do
						if c.flat then
							local cars = {}
							for _, o in s.cars do
								if o == c then
									local n = table.clone(o)
									n.flat = false
									table.insert(cars, n)
								else
									table.insert(cars, o)
								end
							end
							local gstore = require(Game:WaitForChild("store")) :: any
							gstore.useGame.setState({ cars = cars, updatedAt = DateTime.now().UnixTimestampMillis })
							s.toast(`🔧 Tire Fix used: your {data.carDef(c.model).name} is back on the road!`)
							return true
						end
					end
					return false
				end)
				if ok and fixed then
					saveId(userId)
					local player = Players:GetPlayerByUserId(userId)
					if player then
						push(player, true)
					end
					return true
				end
				return false
			end,
			-- (A visitor's treat: a Snack's sprint is read by client/GetIn; a Shine sparkles on their car.)
			treat = function(userId: number, effect: string, seconds: number)
				local player = Players:GetPlayerByUserId(userId)
				if player then
					player:SetAttribute(effect, os.time() + seconds)
				end
			end,
			boost = function(userId: number, kind: "coins" | "xp"): number
				local ok, m = pcall(boosts.mult, boosts, userId, kind)
				return if ok and type(m) == "number" then m else 1
			end,
			pay = function(userId: number, coins: number, xp: number, gems: number): boolean
				if not towns:isOpen(userId) then
					return false
				end
				local ok = pcall(towns._with, towns, userId, function(s: any)
					-- (No toast: the shift panel shows what each order paid.)
					s.visitorPrize({ coins = coins, parts = 0, bucks = gems, xp = xp, seq = 0 })
				end)
				-- (Orders come every few seconds: the town is written at most every 30 s for them;
				-- its own saves and leaving carry the rest.)
				local t = os.clock()
				if t - (bizSaved[userId] or 0) > 30 then
					bizSaved[userId] = t
					saveId(userId)
				end
				local player = Players:GetPlayerByUserId(userId)
				if player then
					push(player, true)
				end
				return ok
			end,
		})
	end
	-- Sparkplug Customs, build your own car (server/Workshop; rules and Kegan's prices in
	-- shared/Workshop): parts paid for out of the town, the built car into its garage like any car,
	-- carrying its build (CustomCars draws it from that the moment the town opens).
	do
		local Sparkplug = require(ReplicatedStorage.Shared:WaitForChild("Sparkplug")) :: any
		local gameStore = require(Game.store).useGame
		local function after(userId: number, changed: boolean)
			if changed then
				saveId(userId)
			end
			local player = Players:GetPlayerByUserId(userId)
			if player then
				push(player, true)
			end
		end
		-- Changes the town (fn calls setState itself and returns its answer, nil for no change).
		local function withTown(userId: number, fn: (s: any) -> any): any
			if not towns:isOpen(userId) then
				return nil
			end
			local ok, got = pcall(towns._with, towns, userId, fn)
			if not ok then
				warn(`[Cartopia] workshop: {got}`)
				return nil
			end
			after(userId, got ~= nil)
			return got
		end
		local function now(): number
			return DateTime.now().UnixTimestampMillis
		end
		require(script.Workshop).roblox(remotes, {
			ready = function(userId: number): boolean
				return towns:isOpen(userId)
			end,
			level = function(userId: number): number
				return tonumber(towns:save(userId).level) or 1
			end,
			spend = function(userId: number, coins: number, what: string): boolean
				if coins <= 0 then
					return true
				end
				return withTown(userId, function(s: any): any
					if (s.coins or 0) < coins then
						s.showNeed("coins", coins - (s.coins or 0), what)
						return nil
					end
					gameStore.setState({ coins = s.coins - coins, updatedAt = now() })
					return true
				end) == true
			end,
			spendGems = function(userId: number, gems: number, what: string): boolean
				return withTown(userId, function(s: any): any
					if (s.bucks or 0) < gems then
						s.showNeed("bucks", gems - (s.bucks or 0), what)
						return nil
					end
					gameStore.setState({ bucks = s.bucks - gems, updatedAt = now() })
					return true
				end) == true
			end,
			-- (Paid, then the store or the garage failed: it all goes back.)
			refund = function(userId: number, coins: number, gems: number)
				withTown(userId, function(s: any): any
					gameStore.setState({ coins = (s.coins or 0) + coins, bucks = (s.bucks or 0) + gems, updatedAt = now() })
					return true
				end)
			end,
			addCar = function(userId: number, model: string, color: string, build: any): string?
				local data = require(Game.data) :: any
				return withTown(userId, function(s: any): any
					local cars = table.clone(s.cars or {})
					local uid = "s" .. string.lower(string.sub(string.gsub(HttpService:GenerateGUID(false), "-", ""), 1, 14))
					table.insert(cars, { uid = uid, model = model, color = color, build = build, upgrades = { engine = 0, turbo = 0, tires = 0, weight = 0 } })
					gameStore.setState({ cars = cars, updatedAt = now() })
					s.toast(`🚗 New car: {data.carDef(model).name}!`)
					return uid
				end)
			end,
			setBuild = function(userId: number, uid: string, build: any): boolean
				return withTown(userId, function(s: any): any
					local cars = table.clone(s.cars or {})
					for i, c in cars do
						if c.uid == uid then
							local n = table.clone(c)
							n.build = build
							n.color = build.color or n.color
							cars[i] = n
							gameStore.setState({ cars = cars, updatedAt = now() })
							-- (The car they're sat in on the lift comes out refitted.)
							local player = Players:GetPlayerByUserId(userId)
							if player then
								task.delay(0.2, GetIn.rebuild, player, n)
							end
							return true
						end
					end
					return nil
				end) == true
			end,
			-- Scrapping: as the garage's SELL takes a car out (off its building, the showcase and the
			-- race slot), without the coins. Never their last car.
			dropCar = function(userId: number, uid: string): boolean
				return withTown(userId, function(s: any): any
					local cars = {}
					local found = false
					for _, c in s.cars or {} do
						if c.uid == uid then
							found = true
						else
							table.insert(cars, c)
						end
					end
					if not found or #cars < 1 then
						return nil
					end
					local buildings = {}
					for _, b in s.buildings or {} do
						if b.car == uid then
							local n = table.clone(b)
							n.car = nil
							table.insert(buildings, n)
						else
							table.insert(buildings, b)
						end
					end
					local showcase = {}
					for _, u in s.showcase or {} do
						if u ~= uid then
							table.insert(showcase, u)
						end
					end
					-- (__obj: so the cleared keys clear, as the web's spreads do.)
					local js = require(Game:WaitForChild("__js")) :: any
					local race = if s.raceCar == uid then nil else s.raceCar
					gameStore.setState(js.__obj(nil, "cars", cars, "buildings", buildings, "showcase", showcase, "selectedCar", nil, "raceCar", race, "updatedAt", now()))
					return true
				end) == true
			end,
			cars = function(userId: number): { any }
				if not towns:isOpen(userId) then
					return {}
				end
				return towns:save(userId).cars or {}
			end,
			near = function(userId: number): boolean
				local player = Players:GetPlayerByUserId(userId)
				local root = player and player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				return root ~= nil and Sparkplug.near(root.Position.X, root.Position.Z)
			end,
			changed = function(userId: number)
				local player = Players:GetPlayerByUserId(userId)
				if player then
					push(player, true)
				end
			end,
		})
		-- The Build Wall and Build of the Week (server/BuildVotes): votes for builds, drawn out front.
		require(script.BuildVotes).start()
	end
	-- World quest stats with other names here.
	local RENAME = { trialsDone = "trials" }
	table.insert(QuestHooks.listeners, function(userId: number, stat: string, n: number)
		events:count(userId, RENAME[stat] or stat, n)
	end)
	-- A town's counters, as last seen (racesWon, crates, upgrades, the week's event race, daily goals).
	local seen: { [number]: any } = {}
	local function counters(save: any): any
		local st = type(save.stats) == "table" and save.stats or {}
		local q = type(save.quests) == "table" and save.quests or {}
		local ev = type(save.event) == "table" and save.event or {}
		return {
			wins = tonumber(save.racesWon) or 0,
			crates = tonumber(st.cratesOpened) or 0,
			upgrades = tonumber(st.upgrades) or 0,
			eventWins = if ev.week == leaders.week() then tonumber(ev.won) or 0 else 0,
			dailyGoals = if type(q.dayDone) == "table" then #q.dayDone else 0,
			-- (Modes/Boss adds these to the town's stats straight, not through QuestHooks.)
			bossRaces = tonumber(st.bossRaces) or 0,
			bossWins = tonumber(st.bossWins) or 0,
		}
	end
	local hooks: any = QuestHooks
	hooks.events = events
	hooks.seen = function(player: Player, save: any)
		local id = player.UserId
		if not events:loaded(id) or type(save) ~= "table" then
			return
		end
		local now = counters(save)
		local was = seen[id]
		seen[id] = now
		if not was then
			return
		end
		for k, v in now do
			local d = v - (was[k] or 0)
			-- (A drop is a new day or week starting over, not a loss; a huge jump is a fresh load.)
			if d > 0 and d <= 50 then
				events:count(id, k, d)
				if k == "wins" and type(save.raceCar) == "string" then
					events:count(id, "winCar", 1, save.raceCar)
				end
			end
		end
	end
	local function join(player: Player)
		local id = player.UserId
		for _ = 1, 120 do
			if not player.Parent then
				return
			end
			if towns:isOpen(id) and rolls:has(id) then
				break
			end
			task.wait(1)
		end
		if not player.Parent or not events:load(id, player.DisplayName) then
			return
		end
		Events.show(events, player)
		pcall(events.claimPlaces, events, id)
		Events.show(events, player)
	end
	Players.PlayerAdded:Connect(function(player)
		task.spawn(join, player)
	end)
	for _, p in Players:GetPlayers() do
		task.spawn(join, p)
	end
	Players.PlayerRemoving:Connect(function(player)
		seen[player.UserId] = nil
		pcall(events.leave, events, player.UserId)
	end)
	game:BindToClose(function()
		for _, p in Players:GetPlayers() do
			pcall(events.save, events, p.UserId, true)
		end
	end)
	-- Driving: miles (any seat in a car), and drift seconds the client reports (held to real time).
	local STUDS_PER_MILE = 4000
	local MAX_SPEED = 260 -- studs a second; faster is a teleport, not driving
	local lastAt: { [Player]: Vector3 } = {}
	local studs: { [Player]: number } = {}
	local driftAt: { [Player]: Guard.DriftState } = {}
	local drift = Instance.new("RemoteEvent")
	drift.Name = "EventDrift"
	drift.Parent = remotes
	drift.OnServerEvent:Connect(function(player: Player, secs: any)
		if type(secs) ~= "number" or secs ~= secs or secs <= 0 then
			return
		end
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if not hum or not hum.SeatPart then
			return
		end
		-- Held to the real time since the last report, however often they report (Guard.drift).
		local ok, state = Guard.drift(driftAt[player], secs, os.clock())
		driftAt[player] = state
		if ok > 0 then
			events:count(player.UserId, "driftSec", ok)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastAt[player], studs[player], driftAt[player] = nil, nil, nil
	end)
	task.spawn(function()
		local since = 0
		while true do
			task.wait(2)
			since += 2
			for _, p in Players:GetPlayers() do
				local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
				local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if hum and root and hum.SeatPart and events:loaded(p.UserId) then
					local at = root.Position
					local was = lastAt[p]
					lastAt[p] = at
					if was then
						local d = (at - was).Magnitude
						if d <= MAX_SPEED * 2.5 then
							studs[p] = (studs[p] or 0) + d
							if studs[p] >= STUDS_PER_MILE then
								local miles = math.floor(studs[p] / STUDS_PER_MILE)
								studs[p] -= miles * STUDS_PER_MILE
								events:count(p.UserId, "miles", miles)
							end
						end
					end
				else
					lastAt[p] = nil
				end
			end
			-- Writes (at most once a minute each), the points on the players, and places once a week
			-- or month is over (checked every 10 minutes).
			if since % 30 == 0 then
				for _, p in Players:GetPlayers() do
					if events:loaded(p.UserId) then
						pcall(events.save, events, p.UserId)
						Events.show(events, p)
						if since % 600 == 0 then
							if pcall(events.claimPlaces, events, p.UserId) then
								Events.show(events, p)
							end
						end
					end
				end
			end
		end
	end)
end
-- Car trades between players here (server/Trades; the booth is shared/TradingPost, the menu
-- client/Panels/Trade). The swap writes a journal (DataStore Trades_v1, key p_<userId>: the trades
-- not yet known to be in that player's save) for both players BEFORE either town changes, then
-- changes both towns and saves both, each save carrying the trade's mark ("trade:<id>", with the
-- purchase receipts). If the server stops between the two saves, the journal is applied when that
-- player next joins, unless their save already has the mark. So a car is never copied or lost.
local trades: any
do
	local data = require(Game.data) :: any
	local carPi = (require(Game.raceCar) :: any).carPi
	local gameStore = require(Game.store).useGame
	local store: any = nil
	local function piOf(car: any): number?
		local ok, pi = pcall(carPi, car)
		return if ok and type(pi) == "number" then pi else nil
	end
	pcall(function()
		store = DataStoreService:GetDataStore("Trades_v1")
	end)
	local tradeEvent = Instance.new("RemoteEvent")
	tradeEvent.Name = "Trade"
	tradeEvent.Parent = remotes
	local JOURNAL_DAYS = 60
	-- Players whose journal has been checked since they joined (they can trade from then on).
	local checked: { [number]: boolean } = {}
	local function journalEdit(userId: number, fn: (list: { any }) -> { any }): boolean
		if not store then
			return true
		end
		for attempt = 1, 3 do
			local ok, err = pcall(function()
				store:UpdateAsync(`p_{userId}`, function(old: any): any
					local list = {}
					local cutoff = os.time() - JOURNAL_DAYS * 86400
					for _, e in (if type(old) == "table" then old else {}) do
						if type(e) == "table" and type(e.id) == "string" and (e.at or 0) > cutoff then
							table.insert(list, e)
						end
					end
					return fn(list)
				end)
			end)
			if ok then
				return true
			end
			warn(`[Cartopia] trade journal {userId}: {err}`)
			if attempt < 3 then
				task.wait(1)
			end
		end
		return false
	end
	local function journalDrop(userId: number, ids: { [string]: boolean })
		journalEdit(userId, function(list)
			local out = {}
			for _, e in list do
				if not ids[e.id] then
					table.insert(out, e)
				end
			end
			return out
		end)
	end
	-- Gives away `give` (uids) and takes `get` (cars) in the player's open town, and marks the trade.
	local function applyEntry(userId: number, e: any)
		towns:_with(userId, function(s: any)
			local nextState = Trades.apply(s, e.give or {}, e.get or {})
			nextState.updatedAt = now()
			-- The top PI of their own cars, kept so trading their best away doesn't lower what
			-- they may be given next (Trades.limit).
			local stats = table.clone(s.stats or {})
			stats.tradePi = Trades.topPi(s.cars, piOf, stats.tradePi)
			nextState.stats = stats
			gameStore.setState(nextState, true)
		end)
		purchases:mark(userId, `trade:{e.id}`)
	end
	-- On join: any trade in the journal that their save doesn't have yet goes in now.
	local function reconcile(userId: number)
		if not store then
			return
		end
		local ok, list = pcall(function()
			return store:GetAsync(`p_{userId}`)
		end)
		if not ok then
			error(list, 0)
		end
		if type(list) ~= "table" or #list == 0 then
			return
		end
		local ids: { [string]: boolean } = {}
		local changed = false
		for _, e in list do
			if type(e) == "table" and type(e.id) == "string" then
				ids[e.id] = true
				if not purchases:has(userId, `trade:{e.id}`) then
					applyEntry(userId, e)
					changed = true
				end
			end
		end
		if changed and not saveId(userId) then
			return -- tried again on their next join
		end
		journalDrop(userId, ids)
		local player = Players:GetPlayerByUserId(userId)
		if changed and player then
			push(player, true)
		end
	end
	local function carsOf(userId: number): { any }?
		if not towns:isOpen(userId) then
			return nil
		end
		return towns:save(userId).cars or {}
	end
	local commitTrade: (number, { string }, number, { string }) -> (boolean, string?)
	trades = Trades.new({
		clock = os.clock,
		send = function(userId: number, payload: any)
			local player = Players:GetPlayerByUserId(userId)
			if player then
				tradeEvent:FireClient(player, payload)
			end
		end,
		here = function(userId: number): boolean
			local player = Players:GetPlayerByUserId(userId)
			return player ~= nil and not leaving[player] and towns:isOpen(userId) and saves:holds(userId) and checked[userId] == true
		end,
		cars = carsOf,
		def = function(model: string): any
			return data.carDef(model)
		end,
		pi = piOf,
		best = function(userId: number): number?
			if not towns:isOpen(userId) then
				return nil
			end
			local stats = towns:save(userId).stats
			return if stats then tonumber(stats.tradePi) else nil
		end,
		name = function(userId: number): string
			local player = Players:GetPlayerByUserId(userId)
			return if player then player.DisplayName else "Someone"
		end,
		commit = function(a: number, aGive: { string }, b: number, bGive: { string }): (boolean, string?)
			-- Neither town takes actions while this runs (it waits on DataStores): the cars picked
			-- here are the ones given away below.
			tradeLock[a], tradeLock[b] = true, true
			local ok, done, why = pcall(commitTrade, a, aGive, b, bGive)
			tradeLock[a], tradeLock[b] = nil, nil
			if not ok then
				error(done, 0)
			end
			return done, why
		end,
	})
	function commitTrade(a: number, aGive: { string }, b: number, bGive: { string }): (boolean, string?)
		for _, u in { a, b } do
			if not (towns:isOpen(u) and saves:holds(u)) then
				return false, "not here"
			end
		end
		local function pick(userId: number, uids: { string }): { any }
			local out = {}
			local cars = carsOf(userId) or {}
			for _, uid in uids do
				for _, c in cars do
					if c.uid == uid then
						-- A fresh uid in the new garage, so it can't clash with one there.
						local copy = Trades.deepClone(c)
						copy.uid = "t" .. string.lower(string.sub(string.gsub(HttpService:GenerateGUID(false), "-", ""), 1, 14))
						copy.traded = true -- never raises the new owner's PI limit (Trades.limit)
						table.insert(out, copy)
					end
				end
			end
			return out
		end
		local toB, toA = pick(a, aGive), pick(b, bGive)
		if #toB ~= #aGive or #toA ~= #bGive then
			return false, "gone"
		end
		local id = string.lower(string.gsub(HttpService:GenerateGUID(false), "-", ""))
		local at = os.time()
		local entryA = { id = id, give = table.clone(aGive), get = toA, at = at, with = b }
		local entryB = { id = id, give = table.clone(bGive), get = toB, at = at, with = a }
		-- The journal first, for both. If the second can't be written, take the first back.
		if not journalEdit(a, function(list)
			table.insert(list, entryA)
			return list
		end) then
			return false, "busy"
		end
		if not journalEdit(b, function(list)
			table.insert(list, entryB)
			return list
		end) then
			journalDrop(a, { [id] = true })
			return false, "busy"
		end
		-- Each town still open here changes now, both before either save (a save waits), then
		-- saves. One whose player left while the journal was written gets it on their next join.
		local applied = {}
		for _, side in { { a, entryA }, { b, entryB } } do
			local u = side[1] :: number
			if towns:isOpen(u) then
				applyEntry(u, side[2])
				table.insert(applied, u)
			end
		end
		for _, u in applied do
			if saveId(u) then
				task.spawn(journalDrop, u, { [id] = true })
			end
			local player = Players:GetPlayerByUserId(u)
			if player then
				push(player, true)
			end
		end
		return true, nil
	end
	task.spawn(function()
		while true do
			task.wait(1)
			pcall(trades.tick, trades)
		end
	end)
	local checking: { [Player]: boolean } = {}
	local function join(player: Player)
		if checking[player] then
			return
		end
		checking[player] = true
		-- Once their town is open: the journal first, then they can trade. (Until then nobody can
		-- trade with them, so a journal that can't be read is tried again.)
		while player.Parent do
			if towns:isOpen(player.UserId) and saves:holds(player.UserId) then
				local ok, err = pcall(reconcile, player.UserId)
				if not player.Parent then
					break
				end
				if ok then
					checked[player.UserId] = true
					break
				end
				warn(`[Cartopia] trade journal for {player.Name}: {err}`)
				task.wait(25)
			end
			task.wait(5)
		end
		checking[player] = nil
	end
	Players.PlayerAdded:Connect(join)
	-- (Anyone already here when this ran, as a new server's first player can be.)
	for _, player in Players:GetPlayers() do
		task.spawn(join, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		checked[player.UserId] = nil
		pcall(trades.leave, trades, player.UserId)
	end)
end

socialRemote.OnServerInvoke = function(player: Player, op: any, arg: any)
	if not towns:isOpen(player.UserId) or leaving[player] then
		return false, "town not loaded"
	end
	if not allow(player) then
		return false, "slow down"
	end
	local ran, result, why = pcall(function(): (any, any)
		if op == "players" then
			-- Everyone else in this server with a town, friends first.
			local out = {}
			for _, other in Players:GetPlayers() do
				if other ~= player and towns:isOpen(other.UserId) and views[other] then
					local save = towns:save(other.UserId)
					table.insert(out, {
						id = other.UserId,
						name = other.DisplayName,
						user = other.Name,
						townName = save.townName,
						level = save.level,
						trophies = save.trophies or 0,
						cars = #(save.cars or {}),
						friend = areFriends(player, other.UserId),
						helped = #social:helped(player.UserId, other.UserId),
					})
				end
			end
			return out, nil
		elseif op == "visit" and type(arg) == "number" then
			local host = Players:GetPlayerByUserId(arg)
			if not host then
				-- Offline or on another server: their town as they last left it (visitAway).
				return visitAway(player, arg)
			end
			if host == player or not towns:isOpen(arg) or not views[host] then
				return nil, "not here"
			end
			return driveTo(player, host), nil
		elseif op == "town" and type(arg) == "number" then
			-- The visit banner's details, for a town they drove into.
			if player:GetAttribute("Visiting") ~= arg or not towns:isOpen(arg) then
				return nil, "not here"
			end
			local info = social:townInfo(player.UserId, arg)
			if away:of(arg) and not Players:GetPlayerByUserId(arg) then
				info.away = true
				info.hostName = nameOf(arg)
				-- Looking round it from above (visitAway), not driven in.
				info.view = player:GetAttribute("AwayView") == arg or nil
			end
			return info, nil
		elseif op == "home" then
			goHome(player)
			return true, nil
		elseif op == "walk" and (arg == "square" or arg == "hub" or arg == "crates") then
			-- On foot (Warp menu): out of any car, standing in their own town square, between the
			-- Crate Carousel and the warp pad, facing the town; or on the hub plaza, facing the
			-- fountain. The client hands them Roblox's own walking camera and controls.
			local i = slotOf(player)
			local character = player.Character
			if not i or not character then
				return nil, "claim first"
			end
			Drive.set(player, false)
			setVisiting(player, nil)
			local at: CFrame
			if arg == "square" then
				local f = TownSquare.frame(World.origin(i))
				at = CFrame.lookAt(f.Position + Vector3.new(0, 5, 0), f.Position + f.LookVector * 50 + Vector3.new(0, 5, 0))
			elseif arg == "crates" then
				-- In front of the hub's Crate Carousel, on the fountain's side, facing it.
				local c = TownSquare.hubCrates()
				local stand = c.Position + c.LookVector * 36 + Vector3.new(0, 5, 0)
				at = CFrame.lookAt(stand, c.Position + Vector3.new(0, 5, 0))
			else
				at = CFrame.lookAt(Vector3.new(0, 5, 110), Vector3.new(0, 5, 0))
			end
			character:PivotTo(at)
			return true, nil
		elseif op == "secret" and type(arg) == "string" and #arg <= 16 then
			-- Back to a secret's entrance (Warp menu), on foot: only once this player has been
			-- inside it (Prefs.watchFound).
			local character = player.Character
			if not slotOf(player) or not character then
				return nil, "claim first"
			end
			-- (Or the story's next race is there: shared/Story.opensSecret, the Old Road.)
			local storyWay = false
			pcall(function()
				local Quests = require(ReplicatedStorage.Shared.SideQuests) :: any
				storyWay = (require(ReplicatedStorage.Shared.Story) :: any).opensSecret(Quests.decode(player:GetAttribute("SideQuests")), arg)
			end)
			if not Prefs.hasFound(player, arg) and not storyWay then
				return nil, "not found yet"
			end
			local spot = (require(ReplicatedStorage.Shared:WaitForChild("Places")) :: any).secretSpot(arg)
			if not spot then
				return nil, "no such place"
			end
			if spot.deep and player:GetAttribute("DepthsRun") ~= nil then
				return nil, "already there"
			end
			local t = os.clock()
			local last = player:GetAttribute("PlaceTravelAt") :: number?
			if last and t - last < 3 then
				return nil, "too soon"
			end
			player:SetAttribute("PlaceTravelAt", t)
			if spot.deep then
				-- (The Depths' seal: its vault is built on the player's own screen, so their client
				-- builds it first and then puts them there.)
				Drive.set(player, false)
				setVisiting(player, nil)
				return "deep", nil
			end
			if spot.drive then
				-- (A secret road: back in your car on it, facing the way in.)
				local at = Vector3.new(spot.x, spot.y, spot.z)
				if not placeInCar(player, CFrame.lookAt(at, at + Vector3.new(spot.dx, 0, spot.dz))) then
					return nil, "can't drive here"
				end
				-- (The client keeps its driving camera: "drive", not the walking one.)
				return "drive", nil
			end
			local at = Vector3.new(spot.x, spot.y + 4, spot.z)
			pcall(Landscape.prepare, at)
			if not player.Parent or player.Character ~= character then
				return nil, "gone"
			end
			Drive.set(player, false)
			setVisiting(player, nil)
			character:PivotTo(CFrame.lookAt(at, Vector3.new(spot.lx, at.Y, spot.lz)))
			return true, nil
		elseif op == "subway" and type(arg) == "number" then
			-- Velora Metro (client/Popups/Subway): from a station's way in to another station,
			-- coming up on the path in front of it, on foot.
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local list = (require(ReplicatedStorage.Shared:WaitForChild("Metro")) :: any).stations()
			local to = list[math.floor(arg)]
			if not root or not to then
				return nil, "no such station"
			end
			local here = false
			for _, st in list do
				if Vector2.new(root.Position.X - st.x, root.Position.Z - st.z).Magnitude < 30 then
					here = true
				end
			end
			if not here then
				return nil, "not at a station"
			end
			local t = os.clock()
			local last = player:GetAttribute("SubwayAt") :: number?
			if last and t - last < 3 then
				return nil, "too soon"
			end
			player:SetAttribute("SubwayAt", t)
			Drive.set(player, false)
			local at = Vector3.new(to.exitX, to.exitY + 3, to.exitZ)
			local body = character :: Model
			body:PivotTo(CFrame.new(at) * CFrame.Angles(0, to.exitYaw, 0))
			return true, nil
		elseif op == "place" and type(arg) == "string" and #arg <= 32 then
			-- To one of the places out past the towns (Warp menu's Places, shared/Places): in their
			-- car on the road in, facing the way in.
			if not slotOf(player) then
				return nil, "claim first"
			end
			local spot = (require(ReplicatedStorage.Shared:WaitForChild("Places")) :: any).spot(arg)
			if arg == "afterdark" then
				-- Tonight's After Dark meet (the AFTER DARK card's GO, shared/AfterDark): at its way in,
				-- in your car facing it; only while it's on.
				local AD = require(ReplicatedStorage.Shared:WaitForChild("AfterDark")) :: any
				local clock = require(ReplicatedStorage.Shared.Game.clock) :: any
				local now = DateTime.now().UnixTimestampMillis
				local open, at = AD.now(now, clock.isNight(now) == true, clock.nextPhaseAt(0.7, now))
				spot = if open then at.warp else nil
				if not spot then
					return nil, "meet closed"
				end
			end
			if arg == "storm" then
				-- The tornado on now (the STORM WARNING card's GO, shared/Storms): on the Farm Loop
				-- behind it, in your car facing its way; only while one's on.
				local StormRules = require(ReplicatedStorage.Shared:WaitForChild("Storms")) :: any
				spot = StormRules.chaseSpot(workspace:GetServerTimeNow())
				if not spot then
					return nil, "no storm"
				end
			end
			if arg == "eruption" then
				-- Mount Ember (the MOUNT EMBER card's GO, client/Popups/EruptionCall): its car park at the
				-- top, in your car facing the start gate; only from the minute before it blows till the
				-- last wave's gone.
				local Ember = require(ReplicatedStorage.Shared:WaitForChild("Eruption")) :: any
				spot = if Ember.calls(workspace:GetServerTimeNow()) then (require(ReplicatedStorage.Shared:WaitForChild("Places")) :: any).spot("mountember") else nil
				if not spot then
					return nil, "no eruption"
				end
				-- (In a space of their own: the card comes up for everyone at once.)
				local lavaRun = (require(script.Eruption) :: any).live
				if lavaRun then
					local cf = lavaRun.safe(player)
					local p, way = cf.Position, cf.LookVector
					spot = { x = p.X, y = spot.y, z = p.Z, dx = way.X, dz = way.Z }
					lavaRun.tell(player, "go")
				end
			end
			if not spot then
				return nil, "no such place"
			end
			-- A city warps you only once you've found it by road (Prefs.watchFound).
			-- (Velora Arena opens with Velora. The After Dark meet's GO always takes you: its card
			-- is how a new player finds it, and nothing else on the card says where Velora is;
			-- play-test 2026-12-24.)
			local gate = if arg == "afterdark" or arg == "storm" or arg == "eruption" then "" elseif arg == "arena" or arg == "taxi" or arg == "parcel" or arg == "hideout" or arg == "crewrow" then "meridian" elseif arg == "seaportfish" then "seaport" else arg
			if Prefs.FINDABLE[gate] and not Prefs.hasFound(player, gate) then
				return nil, "not found yet"
			end
			local t = os.clock()
			local last = player:GetAttribute("PlaceTravelAt") :: number?
			if last and t - last < 3 then
				return nil, "too soon"
			end
			player:SetAttribute("PlaceTravelAt", t)
			local at = Vector3.new(spot.x, spot.y, spot.z)
			if not placeInCar(player, CFrame.lookAt(at, at + Vector3.new(spot.dx, 0, spot.dz))) then
				return nil, "can't drive here"
			end
			return true, nil
		elseif op == "business" and type(arg) == "table" then
			-- To your business, or a FOR LEASE one (client/Business.go: the Warp menu's MY
			-- BUSINESS and the BUSINESSES menu's FIND): on foot, just in front of it, facing it.
			local Biz = require(script.Business) :: any
			local live = Biz.live
			local character = player.Character
			if not live or type(arg.kind) ~= "string" then
				return nil, "try again"
			end
			if not slotOf(player) or not character then
				return nil, "claim first"
			end
			if GetIn.racing(player) then
				return nil, "finish race"
			end
			local i = live:spotOf(player.UserId, arg.kind)
			if not i and arg.i == nil then
				-- (No spot named: the first FOR LEASE one of that kind.)
				local BizSpots = require(ReplicatedStorage.Shared:WaitForChild("BizSpots")) :: any
				for k = 1, #BizSpots.list(arg.kind) do
					if live:spotInfo(arg.kind, k) == nil then
						i = k
						break
					end
				end
				if not i then
					return nil, "taken"
				end
			elseif not i then
				if type(arg.i) ~= "number" or live:spotInfo(arg.kind, arg.i) ~= nil then
					return nil, "taken"
				end
				i = arg.i
			end
			local x, z, fx, fz = Biz.arrive(arg.kind, i)
			if not x then
				return nil, "try again"
			end
			local t = os.clock()
			local last = player:GetAttribute("PlaceTravelAt") :: number?
			if last and t - last < 3 then
				return nil, "too soon"
			end
			player:SetAttribute("PlaceTravelAt", t)
			-- (Velora is built on each screen: a little over the street's top, to land on it.)
			local y = (require(ReplicatedStorage.Shared:WaitForChild("Metro")) :: any).Y + 4
			local stand = Vector3.new(x, y, z)
			pcall(function()
				player:RequestStreamAroundAsync(stand, 10)
			end)
			if not player.Parent or player.Character ~= character then
				return nil, "try again"
			end
			Drive.set(player, false)
			setVisiting(player, nil)
			character:PivotTo(CFrame.lookAt(stand, Vector3.new(fx, y, fz)))
			return "foot", nil
		elseif op == "friend" and type(arg) == "number" then
			-- To a friend in this server (the world map's friend pings, client/Popups/Warp; Kegan,
			-- 2026-12-18: "click friends on map and teleport to them"). Driving: in your own car
			-- just behind theirs, on the road they came along. On foot: on foot beside them, facing
			-- them. Never into a race, and never into a secret (the sewer, the catacombs, the ice
			-- cave): those stay for each player to find.
			local host = Players:GetPlayerByUserId(arg)
			local character = player.Character
			if not host or host == player or not slotOf(host) then
				return nil, "friend gone"
			end
			if not slotOf(player) or not character then
				return nil, "claim first"
			end
			-- (Or in their squad, server/Squads.)
			if not areFriends(player, arg) and not (QuestHooks :: any).teamUp.squads:together(player.UserId, arg) then
				return nil, "not friends"
			end
			local hostChar = host.Character
			local hostRoot = hostChar and hostChar:FindFirstChild("HumanoidRootPart") :: BasePart?
			local hostHum = hostChar and hostChar:FindFirstChildOfClass("Humanoid")
			if not (hostChar and hostRoot and hostHum) or hostHum.Health <= 0 then
				return nil, "friend gone"
			end
			if GetIn.racing(player) then
				return nil, "finish race"
			end
			if GetIn.racing(host) then
				return nil, "friend racing"
			end
			local hp = hostRoot.Position
			local Shared = ReplicatedStorage.Shared
			for _, name in { "Sewer", "IceCave", "Catacombs", "Cove", "Bunker" } do
				local m = Shared:FindFirstChild(name)
				local ok, inside = pcall(function()
					return m ~= nil and (require(m) :: any).inside(hp.X, hp.Y, hp.Z) == true
				end)
				if ok and inside then
					return nil, "friend secret"
				end
			end
			do
				-- (The newer secrets: anywhere underground but the Hollow Peak road, and inside any
				-- secret this player hasn't found for themselves. shared/Places knows them all.)
				local ok, hidden = pcall(function(): boolean
					local P = require(Shared:WaitForChild("Places")) :: any
					if P.underground(hp.X, hp.Y, hp.Z) and not P.inTunnel(hp.X, hp.Y, hp.Z) then
						return true
					end
					for _, sec in P.SECRETS do
						if not Prefs.hasFound(player, sec.id) and P.entered(sec.id, hp.X, hp.Y, hp.Z) then
							return true
						end
					end
					return false
				end)
				if ok and hidden then
					return nil, "friend secret"
				end
			end
			do
				-- (Up the Rooftop Run or the Sky Climb: no lifts to a friend part way up.)
				local ok, up = pcall(function()
					local Sky = require(Shared:WaitForChild("SkyRun")) :: any
					return (Sky.onRun(hp.X, hp.Y - 3, hp.Z) or 0) >= 3 or (hp.Y > 1700 and Sky.inside(hp.X, hp.Y, hp.Z))
				end)
				if ok and up then
					return nil, "friend secret"
				end
			end
			local t = os.clock()
			local last = player:GetAttribute("PlaceTravelAt") :: number?
			if last and t - last < 3 then
				return nil, "too soon"
			end
			player:SetAttribute("PlaceTravelAt", t)
			-- Up a tower (on a floor or its roof, in Velora or Downtown Highvale): those floors
			-- are built only on the screen of whoever rides the lift, so the client takes you up
			-- by lift to their floor (client/Lifts.joinAt) rather than leaving you on the tower's
			-- bare top or inside it.
			if not Drive.isDriving(host) then
				local okUp, up = pcall(function(): boolean
					local Metro = require(Shared:WaitForChild("Metro")) :: any
					local L = require(Shared:WaitForChild("Landscape")) :: any
					if Metro.inside(hp.X, hp.Z) then
						return hp.Y > Metro.Y + 12
					end
					return hp.X > L.CITY_LO and hp.X < L.CITY_HI and hp.Z > L.CITY_LO and hp.Z < L.CITY_HI and hp.Y > 12
				end)
				if okUp and up then
					pcall(function()
						player:RequestStreamAroundAsync(hp, 10)
					end)
					if not player.Parent or player.Character ~= character then
						return nil, "try again"
					end
					Drive.set(player, false)
					setVisiting(player, nil)
					return { up = true, x = hp.X, y = hp.Y, z = hp.Z }, nil
				end
			end
			local look = hostRoot.CFrame.LookVector * Vector3.new(1, 0, 1)
			local dir = if look.Magnitude > 0.01 then look.Unit else Vector3.new(0, 0, -1)
			local side = Vector3.new(-dir.Z, 0, dir.X)
			if Drive.isDriving(host) then
				-- Their car's length plus a gap behind, else a lane to either side of that.
				local feet = hp.Y - (hostHum.HipHeight + hostRoot.Size.Y / 2)
				local yaw = math.atan2(dir.X, dir.Z)
				local pick: Vector3? = nil
				for _, off in { -dir * 22, -dir * 22 + side * 10, -dir * 22 - side * 10, -dir * 36 } do
					local spot = GetIn.clearSpot(CFrame.new(hp + off) * CFrame.Angles(0, yaw, 0), character, feet)
					if spot then
						pick = spot.Position
						break
					end
				end
				-- (Velora City and the far land are built on each client: the server has no
				-- ground there, so straight behind them, where they've just driven.)
				local at = pick or Vector3.new(hp.X - dir.X * 22, feet, hp.Z - dir.Z * 22)
				if not placeInCar(player, CFrame.lookAt(at, at + dir)) then
					return nil, "try again"
				end
				return "car", nil
			end
			-- On foot: a step behind them, else to a side or in front, never through a wall.
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Exclude
			params.FilterDescendantsInstances = { character, hostChar }
			params.RespectCanCollide = true
			local stand = hp + Vector3.new(dir.X, 0, dir.Z) * 1.5
			for _, off in { -dir * 4, side * 4, -side * 4, dir * 4 } do
				local hit = workspace:Raycast(hp, off * 1.4, params)
				if not hit then
					stand = hp + off
					break
				end
			end
			pcall(function()
				player:RequestStreamAroundAsync(stand, 10)
			end)
			if not player.Parent or player.Character ~= character then
				return nil, "try again"
			end
			Drive.set(player, false)
			setVisiting(player, nil)
			character:PivotTo(CFrame.lookAt(stand + Vector3.new(0, 0.5, 0), Vector3.new(hp.X, stand.Y + 0.5, hp.Z)))
			return "foot", nil
		elseif op == "drive" then
			if not views[player] then
				return nil, "claim first"
			end
			-- arg: the uid of the car to drive (the one the garage shows), else the race car.
			driveFromTown(player, if type(arg) == "string" and #arg <= 64 then arg else nil)
			return true, nil
		elseif op == "claim" then
			return claim(player, arg)
		elseif op == "peek" then
			return peekAt(player, arg)
		elseif op == "help" and type(arg) == "string" and #arg <= 64 then
			return helpAt(player, arg)
		elseif op == "leaders" and type(arg) == "table" and arg.metric == "depths" and (arg.period == "all" or arg.period == "week") then
			-- The Endless Depths' Deepest Floor board.
			local out = {}
			for _, r in leaders:depths(arg.period) do
				local here = Players:GetPlayerByUserId(r.id)
				table.insert(out, { id = r.id, name = r.name, town = r.town, level = r.level, value = r.value, crew = r.crew, here = here ~= nil and here ~= player and views[here] ~= nil })
			end
			local d = (QuestHooks :: any).depths
			local mine = d and (require(script.Depths) :: any).info(d, player.UserId)
			return { rows = out, mine = if mine then (if arg.period == "week" then mine.weekBest else mine.best) else nil, crew = crewBadge(player.UserId) }, nil
		elseif op == "leaders" and type(arg) == "table" and table.find(Leaders.METRICS, arg.metric) and (arg.period == "all" or arg.period == "week") then
			-- A leaderboard (Social's Leaderboards tab), with who on it is in this server.
			if arg.scope == "crews" then
				-- The Crews board: crews ranked by their members combined.
				return { crews = Leaders.crews(crews:browse(), arg.metric, arg.period, leaders.week()), myCrew = crews:mineId(player.UserId) }, nil
			end
			local stats = leaderStats(player.UserId)
			local town = towns:save(player.UserId).townName
			pcall(function()
				leaders:record(player.UserId, player.DisplayName, if type(town) == "string" then town else "My Town", stats, nil, crewBadge(player.UserId))
			end)
			local rows, mine = leaders:board(arg.metric, arg.period, player.UserId, stats)
			local myCrew = crewBadge(player.UserId)
			local out = {}
			for _, r in rows do
				local here = Players:GetPlayerByUserId(r.id)
				table.insert(out, { id = r.id, name = r.name, town = r.town, level = r.level, value = r.value, crew = r.crew, here = here ~= nil and here ~= player and views[here] ~= nil })
			end
			return { rows = out, mine = mine, crew = myCrew }, nil
		elseif op == "meet" then
			-- The Car Meet (Social's Meet tab): drivers in this server first, then recent displays.
			local out, seen = {}, {}
			for _, other in Players:GetPlayers() do
				if other ~= player and towns:isOpen(other.UserId) and views[other] then
					local cars = {}
					for _, c in showcase(other.UserId) do
						table.insert(cars, Meet.carOf(c))
					end
					if #cars > 0 then
						local town = towns:save(other.UserId).townName
						table.insert(out, { id = other.UserId, name = other.DisplayName, town = town, level = towns:save(other.UserId).level, cars = cars, here = true })
						seen[other.UserId] = true
					end
				end
			end
			for _, d in meet:displays() do
				if d.id ~= player.UserId and not seen[d.id] then
					table.insert(out, d)
				end
			end
			local owners = { player.UserId }
			for _, d in out do
				table.insert(owners, d.id)
			end
			return { displays = out, likes = meet:likesFor(player.UserId, owners) }, nil
		elseif op == "like" and type(arg) == "number" then
			local r = meet:like(player.UserId, arg)
			if r ~= "liked" then
				return nil, if r == "limit" then "like limit" elseif r == "already" then "liked" else "no"
			end
			return { likes = meet:likes(arg) }, nil
		elseif op == "tradeAsk" and type(arg) == "number" then
			-- Car trades (server/Trades).
			return trades:request(player.UserId, arg)
		elseif op == "tradeAnswer" and type(arg) == "table" and type(arg.id) == "string" then
			return trades:answer(player.UserId, arg.id, arg.yes == true)
		elseif op == "tradeOffer" then
			return trades:offer(player.UserId, arg)
		elseif op == "tradeReady" then
			return trades:setReady(player.UserId, arg == true)
		elseif op == "tradeConfirm" then
			return trades:confirm(player.UserId)
		elseif op == "tradeCancel" then
			return trades:cancel(player.UserId), nil
		elseif op == "tradeState" then
			-- The menu opening: the trade they're in, or the requests waiting and who's here.
			local t = trades:tradeOf(player.UserId)
			if t then
				return trades:view(t, player.UserId), nil
			end
			local here = {}
			for _, other in Players:GetPlayers() do
				if other ~= player and towns:isOpen(other.UserId) then
					table.insert(here, { id = other.UserId, name = other.DisplayName, level = towns:save(other.UserId).level or 1, friend = areFriends(player, other.UserId), busy = trades:tradeOf(other.UserId) ~= nil, max = trades:limit(other.UserId) })
				end
			end
			return { kind = "lobby", invites = trades:invitesFor(player.UserId), players = here, max = trades:limit(player.UserId) }, nil
		elseif op == "rolls" then
			-- Lucky Roll's menu (server/Rolls).
			local info = rollsInfo(player)
			return info, if info then nil else "busy"
		elseif op == "roll" then
			local got, why = rolls:roll(player.UserId, if arg == "skins" or arg == "auras" or arg == "all" then arg else "cars")
			if got then
				QuestHooks.count(player.UserId, "luckyRolls", 1)
				-- A pull of 1 in 10,000 or rarer is news for the player's crew.
				if type(got.x) == "number" and got.x >= 10000 then
					local def = (require(Game.data) :: any).carDef(got.model)
					local what = if got.kind == "cars" and def then def.name else (if got.kind == "auras" then "an aura" else "a skin")
					QuestHooks.crewNews(player.UserId, "🎲", `rolled {what} (1 in {(require(ReplicatedStorage.Shared:WaitForChild("RollOdds")) :: any).short(got.x)})`)
				end
				got.info = rolls:info(player.UserId)
			end
			return got, why
		elseif op == "rollCraft" then
			-- Five Miracle Potions into a Heavenly Potion (arg: the potion to craft).
			local ok, why = rolls:craft(player.UserId, arg)
			return if ok then rolls:info(player.UserId) else nil, why
		elseif op == "rollUpgrade" then
			-- Lucky Dice / Roll Speed at the Lucky Roll (arg "dice" or "speed").
			local ok, why = rolls:upgrade(player.UserId, arg)
			return if ok then rolls:info(player.UserId) else nil, why
		elseif op == "drink" then
			local ok, why = rolls:drink(player.UserId, arg)
			return if ok then rolls:info(player.UserId) else nil, why
		elseif op == "wear" then
			-- Wear an aura they own (nil takes it off).
			local ok, why = rolls:wear(player.UserId, if type(arg) == "string" then arg else nil)
			return if ok then rolls:info(player.UserId) else nil, why
		elseif op == "events" then
			-- The Events menu (client/Panels/Events): the week, the month, trophies and titles.
			return (QuestHooks :: any).events and (QuestHooks :: any).events:state(player.UserId), nil
		elseif op == "eventBoard" and type(arg) == "table" and (arg.period == "week" or arg.period == "month") then
			-- The Events board (Social > Leaderboards > Events): top 100 by points.
			local EventDefs = require(ReplicatedStorage.Shared:WaitForChild("EventDefs")) :: any
			if not (QuestHooks :: any).events or not (QuestHooks :: any).events:loaded(player.UserId) then
				return nil, "not loaded"
			end
			(QuestHooks :: any).events:save(player.UserId, true)
			local t = os.time()
			local board = if arg.period == "week" then `EventPts_W_{EventDefs.weekKey(t)}` else `EventPts_M_{EventDefs.monthKey(t)}`
			local rows = (QuestHooks :: any).events:board(board) or {}
			local wp, mp = (QuestHooks :: any).events:points(player.UserId)
			local out = {}
			for _, r in rows do
				local here = Players:GetPlayerByUserId(r.id)
				table.insert(out, { id = r.id, name = r.name, value = r.value, trophy = r.trophy, title = r.title, here = here ~= nil and here ~= player and views[here] ~= nil })
			end
			return { rows = out, mine = if arg.period == "week" then wp else mp, me = (QuestHooks :: any).events:info(player.UserId), theme = EventDefs.themeAt(t).id, ends = if arg.period == "week" then EventDefs.weekStart(t) + EventDefs.WEEK else EventDefs.monthEnd(t), now = t }, nil
		elseif op == "eventEquip" and type(arg) == "table" and (QuestHooks :: any).events then
			local ok, why = (QuestHooks :: any).events:equip(player.UserId, arg.trophy, arg.title)
			return if ok then (QuestHooks :: any).events:state(player.UserId) else nil, why
		elseif op == "eventSeen" and (QuestHooks :: any).events then
			(QuestHooks :: any).events:seen(player.UserId)
			return true, nil
		elseif op == "login" then
			-- Claims today's Daily Reward (server/LoginRewards).
			local got, why = loginRewards:claim(player.UserId)
			if not got then
				return nil, why
			end
			local level = towns:save(player.UserId).level or 1
			-- The day's gift, then any streak prizes it won (the claim card shows them all).
			local items = LoginGifts.items(got.step, level)
			for _, i in got.milestones do
				for _, it in LoginGifts.milestoneItems(i) do
					table.insert(items, it)
				end
			end
			return { step = got.step, run = got.run, saved = got.saved, milestones = got.milestones, items = items, text = LoginGifts.describe(got.step, level) }, nil
		elseif op == "advent" then
			-- Opens one Advent Calendar door (server/Advent).
			local gift, why = advent:open(player.UserId, arg)
			if not gift then
				return nil, why
			end
			local level = towns:save(player.UserId).level or 1
			return { day = arg, items = AdventGifts.items(gift, level), text = AdventGifts.describe(gift, level) }, nil
		elseif op == "adventAll" then
			-- Open All: every Advent door that can be opened now, as one gift (server/Advent).
			local opened, why = advent:openAll(player.UserId)
			if not opened then
				return nil, why
			end
			saveId(player.UserId)
			push(player, true)
			local level = towns:save(player.UserId).level or 1
			local gifts, days = {}, {}
			for _, o in opened do
				table.insert(gifts, o.gift)
				table.insert(days, o.day)
			end
			local items = AdventGifts.itemsAll(gifts, level)
			return { days = days, items = items }, nil
		elseif op == "codes" then
			-- The Codes menu: the like count, the like goals and the codes they've used.
			local info = codes:info(player.UserId)
			return info, if info then nil else "busy"
		elseif op == "redeem" then
			-- Only once their town is open: a code is marked used before it pays, and paying needs
			-- the town (a code typed while it loads would be used up for nothing).
			if not towns:isOpen(player.UserId) then
				return nil, "busy"
			end
			local reward, why = codes:redeem(player.UserId, arg)
			return if reward then { reward = reward, text = Codes.describe(reward) } else nil, why
		elseif op == "likeGift" then
			if not towns:isOpen(player.UserId) then
				return nil, "busy"
			end
			local reward, why = codes:claim(player.UserId, arg)
			task.spawn(likeBadge, player)
			return if reward then { reward = reward, text = Codes.describe(reward) } else nil, why
		elseif op == "townStars" and type(arg) == "number" then
			-- The visit banner's stars: the town's this week, and the player's own.
			if player:GetAttribute("Visiting") ~= arg then
				return nil, "not here"
			end
			local st = ratings:stars(leaders.week(), player.UserId, arg)
			return { avg = st.avg, n = st.n, mine = st.mine, wait = math.max(0, RATE_AFTER - (os.clock() - (visitSince[player] or os.clock()))) }, nil
		elseif op == "rateTown" and type(arg) == "table" and type(arg.id) == "number" and type(arg.stars) == "number" then
			-- Stars for the town they're visiting (in this server, or an away town), once they've
			-- had a look round.
			local owner = Players:GetPlayerByUserId(arg.id)
			if player:GetAttribute("Visiting") ~= arg.id or not towns:isOpen(arg.id) then
				return nil, "not here"
			end
			if os.clock() - (visitSince[player] or os.clock()) < RATE_AFTER then
				return nil, "look first"
			end
			local week = leaders.week()
			local was = ratings:stars(week, player.UserId, arg.id).mine
			local r = ratings:rate(week, player.UserId, arg.id, arg.stars, rateInfo(arg.id, if owner then owner.DisplayName else nameOf(arg.id)))
			if r ~= "rated" then
				return nil, if r == "limit" then "rate limit" else "no"
			end
			-- (The rater's own town goes on the board with its name, for the towns they rated.)
			task.spawn(pcall, function()
				local points = Ratings.townPoints((require(script.TownScore) :: any).parts(towns:save(player.UserId), player, require(Game.data)))
				ratings:progress(week, player.UserId, points, rateInfo(player.UserId, player.DisplayName))
			end)
			if was == nil and (QuestHooks :: any).events then
				pcall((QuestHooks :: any).events.count, (QuestHooks :: any).events, player.UserId, "ratings", 1)
			end
			if was == nil and owner and views[owner] then
				towns:_with(arg.id, function(st: any)
					st.toast(`{string.rep("⭐", arg.stars)} {player.DisplayName} rated your town!`)
				end)
				push(owner :: Player)
			end
			local st = ratings:stars(week, player.UserId, arg.id)
			return { avg = st.avg, n = st.n, mine = st.mine }, nil
		elseif op == "topTowns" then
			-- Social's Top Towns tab: your town's points and place, this week's best towns, last
			-- week's Hall of Fame and the prizes.
			local week = leaders.week()
			local function rows(list: { any }): { any }
				local out = {}
				for _, r in list do
					local here = Players:GetPlayerByUserId(r.id)
					table.insert(out, { id = r.id, name = r.name, town = r.town, level = r.level, car = r.car, points = r.points, place = r.place, here = here ~= nil and here ~= player and views[here] ~= nil, mine = r.id == player.UserId })
				end
				return out
			end
			local save = towns:save(player.UserId)
			local parts = (require(script.TownScore) :: any).parts(save, player, require(Game.data))
			local total = Ratings.townPoints(parts)
			-- The town as it is now (at most once a minute; saving writes it too).
			pcall(ratings.progress, ratings, week, player.UserId, total, rateInfo(player.UserId, player.DisplayName))
			local own = ratings:stars(week, player.UserId, player.UserId)
			local wk = ratings:mine(week, player.UserId)
			return {
				week = rows(ratings:top(week)),
				hall = rows(ratings:hall(lastWeek())),
				mine = {
					town = if type(save.townName) == "string" then save.townName else "My Town",
					total = total,
					points = wk.points,
					place = ratings:place(week, player.UserId),
					depth = Ratings.DEPTH,
					parts = parts,
					keysTotal = (require(script.TownScore) :: any).KEYS,
					stars = own.avg,
					votes = own.n,
					visitors = wk.visitors,
				},
				left = weekLeft(),
				prizes = Ratings.PRIZES,
				join = if Ratings.JOIN then { points = Ratings.JOIN_POINTS, prize = Ratings.JOIN } else nil,
				points = Ratings.POINTS,
				carPoints = Ratings.CAR_POINTS,
			}, nil
		elseif op == "mail" then
			-- The gift bell's mail, and who they've sent a gift or postcard today.
			local box = mail:inbox(player.UserId)
			box.sent = mail:sentToday(player.UserId)
			player:SetAttribute("Mail", #box.notes)
			mail:see(player.UserId)
			return box, nil
		elseif op == "invites" then
			-- The Friends tab's invite line (server/Invites).
			return invites:stats(player.UserId), nil
		elseif op == "sent" then
			return mail:sentToday(player.UserId), nil
		elseif op == "claimMail" then
			local got = mail:claim(player.UserId)
			if got.count > 0 then
				towns:_with(player.UserId, function(s)
					s.receiveGifts(got.fuel, got.parts)
				end)
				saveId(player.UserId)
			end
			if got.left > 0 then
				towns:_with(player.UserId, function(s)
					s.toast(if got.count > 0 then `{got.left} more waiting. You can collect 10 a day.` else "You've collected 10 today. The rest wait for tomorrow.")
				end)
			end
			push(player)
			player:SetAttribute("Mail", got.left)
			return got, nil
		elseif (op == "gift" or op == "postcard") and type(arg) == "table" and type(arg.to) == "number" then
			-- A gift (15 fuel or 5 parts) or a postcard, for a friend or a driver in this server.
			local to = arg.to
			local other = Players:GetPlayerByUserId(to)
			if to == player.UserId or not (other or areFriends(player, to)) then
				return nil, "not a friend"
			end
			local r
			if op == "gift" then
				r = mail:gift(player.UserId, player.DisplayName, townOf(player.UserId), to, arg.item)
			else
				r = mail:postcard(player.UserId, player.DisplayName, townOf(player.UserId), to, arg.card, tonumber(arg.msg) or -1)
			end
			if r == "limit" then
				return nil, if op == "gift" then "gift limit" else "card limit"
			elseif r == "already" then
				return nil, "sent today"
			elseif r ~= "sent" then
				return nil, "no"
			end
			local name = if type(arg.name) == "string" and #arg.name <= 40 then arg.name else nil
			towns:_with(player.UserId, function(s)
				s.befriend(tostring(to), op, name)
				if op == "gift" then
					s.toast(`Sent {if arg.item == "parts" then "⚙" else "⛽"} {Mail.GIFTS[arg.item]} {arg.item}!`)
				else
					s.toast("💌 Postcard sent!")
				end
			end)
			push(player)
			task.spawn(pcall, mailCount, to)
			return { sent = true }, nil
		elseif op == "crew" then
			-- The Crew tab: the player's crew (and its requests, for officers), or the browser.
			local mine, noCrew = crews:mine(player.UserId)
			if noCrew then
				return nil, noCrew
			end
			local house = Purchases.hasCrewHouse(towns:save(player.UserId))
			-- Points made since the last save count straight away.
			pcall(crewPoints, player.UserId, true)
			pcall(payCrewChests, player)
			if mine then
				mine.house = house
				mine.goal = crewGoals:goal(player.UserId, mine.crew.id, Crews.active(mine.crew, os.time(), leaders.week()))
				-- What crewmates gave is collected on the way in, as the web game's crew home.
				pcall(collectCrewParts, player)
				mine.parts = crewParts:list(mine.crew.id, player.UserId)
				local okB, b = pcall(crewBattles.battle, crewBattles, player.UserId, mine.crew.id, crewOpened(player.UserId))
				mine.battle = if okB then b else nil
				-- The crew's news, and which crewmates are in this server (each adds Lucky Roll luck).
				local okN, news = pcall(crewNews.list, crewNews, mine.crew.id)
				mine.news = if okN then news else {}
				local here = {}
				for uid in mine.crew.members do
					local id = tonumber(uid) or 0
					if id ~= player.UserId and Players:GetPlayerByUserId(id) then
						table.insert(here, id)
					end
				end
				mine.here = here
				-- Their headquarters in short, for its card (the page asks for the rest: op "hq").
				pcall((QuestHooks :: any).missions.flush, (QuestHooks :: any).missions, player.UserId)
				mine.rivals = (QuestHooks :: any).teamUp.rivals(player.UserId)
				mine.missions = (QuestHooks :: any).missions:view(mine.crew.id, Crews.active(mine.crew, os.time(), leaders.week()))
				pcall((QuestHooks :: any).hq.share, (QuestHooks :: any).hq, player.UserId, mine.crew.id)
				pcall((QuestHooks :: any).topHQs.settle, (QuestHooks :: any).topHQs, mine.crew.id)
				mine.hq = (QuestHooks :: any).hq:short(mine.crew.id)
				if mine.hq then
					pcall((QuestHooks :: any).topHQs.sizedUp, (QuestHooks :: any).topHQs, mine.crew.id, mine.hq.level)
				end
				return mine, nil
			end
			local okB, b = pcall(crewBattles.battle, crewBattles, player.UserId, nil, crewOpened(player.UserId))
			return { house = house, browse = Crews.forPlayer(crews:browse(if type(arg) == "string" then arg:sub(1, 24) else nil), towns:save(player.UserId).level or 1, os.time()), asked = crews:asked(player.UserId), invites = crews:invites(player.UserId), level = towns:save(player.UserId).level or 1, goal = crewGoals:goal(player.UserId, nil, 0), battle = if okB then b else nil }, nil
		elseif op == "hq" or op == "hqChip" or op == "hqOpen" or op == "hqCar" or op == "hqDoor" or op == "hqGive" or op == "hqDecor" or op == "hqPlace" or op == "hqMove" or op == "hqPaint" or op == "hqStore" or op == "hqSell" then
			-- The crew's headquarters (server/HQDesk).
			local page, no = (QuestHooks :: any).hq:handle(player.UserId, op, arg)
			push(player)
			return page, no
		elseif op == "crewPaint" and type(arg) == "table" then
			-- Crew colours on one of their cars, or off it (the garage's Paint tab).
			local mine, no = crews:mine(player.UserId)
			if no or tradeLock[player.UserId] then
				return nil, no or "try again"
			end
			local done, why = (QuestHooks :: any).crewTags:dress(player.UserId, mine and mine.crew, arg.uid, arg.on == true)
			return if done then true else nil, why
		elseif string.sub(op, 1, 5) == "squad" or string.sub(op, 1, 8) == "showdown" then
			return (QuestHooks :: any).teamUp.ask(player, op, arg)
		elseif op == "hqTop" then
			return (QuestHooks :: any).topHQs:view()
		elseif op == "hqVisit" and type(arg) == "string" and #arg <= 64 then
			-- VISIT on the Top HQs board: into another crew's headquarters.
			local c = crews:crew(arg)
			if not c then
				return nil, "try again"
			end
			return (QuestHooks :: any).crewRow:go(player, c)
		elseif op == "hqLike" then
			-- A like, from inside it only.
			local row = (QuestHooks :: any).crewRow
			local c = row:hostOf(player.UserId, row.insideNow()[player.UserId])
			if not c then
				return nil, "hq not in"
			end
			return (QuestHooks :: any).topHQs:like(player.UserId, c.id)
		elseif op == "hqGo" then
			-- GO IN: to their own crew's headquarters on Crew Row (server/CrewRow).
			local mine, no = crews:mine(player.UserId)
			if not mine then
				return nil, no or "no crew"
			end
			(QuestHooks :: any).crewRow:seen(player.UserId, mine.crew)
			return (QuestHooks :: any).crewRow:go(player, mine.crew)
		elseif op == "crewLadder" then
			-- The crew ladder (web CrewLadder): every crewmate's ghost, fastest real run first,
			-- then pars, then no car yet. Racing one is a ghost race (Modes/Ghost).
			local id = crews:mineId(player.UserId)
			local c = id and crews:crew(id)
			if not c then
				return nil, "no crew"
			end
			pcall(ghostCard, player.UserId)
			local race = require(Game.race) :: any
			local rows = {}
			for uid, m in c.members do
				local userId = tonumber(uid) or 0
				local ok, g = pcall(ghosts.of, ghosts, userId, function(pi: number): number
					return race.raceFloor(pi)
				end)
				g = if ok then g else nil
				table.insert(rows, { id = userId, name = m.name, level = m.level, t = g and g.t, par = g == nil or g.par, car = g and g.car, model = g and g.model, color = g and g.color, pi = g and g.pi })
			end
			table.sort(rows, function(a, b)
				local function key(r: any): number
					return if r.t == nil then 2 elseif r.par then 1 else 0
				end
				if key(a) ~= key(b) then
					return key(a) < key(b)
				end
				return (a.t or 0) < (b.t or 0)
			end)
			return { rows = rows, fuel = (require(Game.data) :: any).RACE_FUEL }, nil
		elseif op == "crewPartsAsk" then
			local id = crews:mineId(player.UserId)
			if not id then
				return nil, "no crew"
			end
			local r = crewParts:ask(player.UserId, id, player.DisplayName)
			if r ~= "asked" then
				return nil, if r == "already" then "asked today" else r
			end
			towns:_with(player.UserId, function(st: any)
				st.toast(`⚙ Asked your crew for {CrewParts.ASK} parts`)
			end)
			push(player)
			return true, nil
		elseif op == "crewPartGive" and type(arg) == "number" then
			-- One of the player's own parts to a crewmate's request.
			if (towns:save(player.UserId).parts or 0) < 1 then
				return nil, "no parts"
			end
			local id = crews:mineId(player.UserId)
			if not id then
				return nil, "no crew"
			end
			-- The part is taken before it's given (and handed back if it can't be), so tapping fast
			-- can't give away one part twice.
			local took = false
			towns:_with(player.UserId, function(st: any)
				if (st.parts or 0) >= 1 then
					took = true
					;(require(Game.store) :: any).useGame.setState({ parts = st.parts - 1 })
				end
			end)
			if not took then
				return nil, "no parts"
			end
			local okGive, given = pcall(crewParts.give, crewParts, player.UserId, id, arg)
			local r = if okGive then given else "no"
			if r ~= "given" then
				if towns:isOpen(player.UserId) then
					towns:_with(player.UserId, function(st: any)
						(require(Game.store) :: any).useGame.setState({ parts = (st.parts or 0) + 1 })
					end)
					push(player)
				end
				return nil, if r == "full" then "part full" elseif r == "limit" then "part limit" else "try again"
			end
			towns:_with(player.UserId, function(st: any)
				st.toast("⚙ Part given. Thanks for helping!")
			end)
			push(player)
			-- The asker collects it straight away when they're in this server.
			local asker = Players:GetPlayerByUserId(arg)
			if asker then
				task.spawn(pcall, collectCrewParts, asker)
			end
			return true, nil
		elseif op == "crewPartsCollect" then
			collectCrewParts(player)
			return true, nil
		elseif op == "crewBattleChest" and type(arg) == "string" then
			-- A crew battle's victory or MVP chest (last week's), counted with the crew chests.
			local id = crews:mineId(player.UserId)
			local b = crewBattles:battle(player.UserId, id, crewOpened(player.UserId))
			local last = b.last
			if not last or not table.find(last.due, arg) then
				return nil, "battle locked"
			end
			if not table.find(last.claimable, arg) then
				return nil, "chest opened"
			end
			local total = crewGoals:addChest(player.UserId, `{arg}:{last.week}`, last.us.id or "")
			if not total then
				return nil, "chest opened"
			end
			payCrewChests(player)
			return { chests = total }, nil
		elseif op == "crewWarChest" and type(arg) == "table" and type(arg.week) == "string" and (arg.tier == 1 or arg.tier == 2) then
			-- A war chest (40% and 100% of the crew's par), this week's or last week's.
			local id = crews:mineId(player.UserId)
			local b = crewBattles:battle(player.UserId, id, crewOpened(player.UserId))
			local v = if b.current and b.current.week == arg.week then b.current elseif b.last and b.last.week == arg.week then b.last else nil
			local t = v and v.tiers[arg.tier]
			if not t or t.claimed then
				return nil, if t then "chest opened" else "chest expired"
			end
			if not t.claimable then
				return nil, if t.reached then "war points" else "war locked"
			end
			local total = crewGoals:addChest(player.UserId, `tier{arg.tier}:{arg.week}`, v.us.id or "")
			if not total then
				return nil, "chest opened"
			end
			payCrewChests(player)
			return { chests = total }, nil
		elseif op == "crewChest" and type(arg) == "string" then
			-- Opening a crew chest: recorded first, then paid (data.CREW_CHEST, store.openCrewChest).
			local total, no = crewGoals:open(player.UserId, arg)
			if not total then
				return nil, no
			end
			payCrewChests(player)
			return { chests = total }, nil
		elseif op == "crewCreate" and type(arg) == "table" then
			-- Starting a crew: a Crew House and $2,000 (data.CLAN_COST), charged once it's made.
			local data = require(Game.data) :: any
			local s = towns:save(player.UserId)
			if not Purchases.hasCrewHouse(s) then
				return nil, "crew house"
			end
			if (s.coins or 0) < data.CLAN_COST then
				return nil, "coins"
			end
			local spec = table.clone(arg)
			for _, k in { "name", "motto" } do
				if type(spec[k]) ~= "string" then
					return nil, k
				end
			end
			-- (What can be told without the filter is told first, so it doesn't cost the minute.)
			local unfit = if (require(ReplicatedStorage.Shared.CrewLevels) :: any).locked(spec, nil, 1, data.CLAN_EMBLEMS) then "emblem" else crews:unfit(spec)
			if unfit then
				return nil, unfit
			end
			local early = TYPED.early(player, "crew", `{spec.name}\n{spec.tag}\n{spec.motto}`)
			if early then
				return nil, early
			end
			for _, k in { "name", "motto" } do
				local clean = filtered(player, spec[k])
				if not clean or clean ~= spec[k] then
					return nil, if k == "name" then "name filtered" else "motto filtered"
				end
			end
			local tag = Crews.cleanTag(spec.tag)
			local cleanTag = tag and filtered(player, tag)
			if tag and cleanTag ~= tag then
				return nil, "tag filtered"
			end
			local id, no = crews:create(player.UserId, crewWho(player.UserId), spec)
			if not id then
				return nil, no
			end
			towns:_with(player.UserId, function(st: any)
				(require(Game.store) :: any).useGame.setState({ coins = math.max(0, (st.coins or 0) - data.CLAN_COST) })
			end)
			push(player)
			return { id = id }, nil
		elseif op == "crewAsk" and type(arg) == "string" then
			return crews:ask(player.UserId, crewWho(player.UserId), arg)
		elseif op == "crewPeople" then
			-- Who can be invited: everyone here without a crew (friends come from the player's own
			-- Roblox list), who's in one already, and who's been invited.
			local mine, no = crews:mine(player.UserId)
			if not mine then
				return nil, no or "no crew"
			end
			local people, taken = {}, {}
			for _, other in Players:GetPlayers() do
				if other ~= player and towns:isOpen(other.UserId) then
					if crewBadge(other.UserId) then
						table.insert(taken, other.UserId)
					else
						table.insert(people, { id = other.UserId, name = other.DisplayName, level = towns:save(other.UserId).level or 1 })
					end
				end
			end
			return { people = people, taken = taken, sent = crews:sent(player.UserId, mine.crew.id) }, nil
		elseif op == "crewInvite" and type(arg) == "number" then
			-- To a driver in this server or a Roblox friend anywhere.
			local other = Players:GetPlayerByUserId(arg)
			if arg == player.UserId or not (other or areFriends(player, arg)) then
				return nil, "invite who"
			end
			-- (If they're here, their pop-up comes from the sync after this, below.)
			return crews:invite(player.UserId, player.DisplayName, arg, if other and towns:isOpen(arg) then towns:save(arg).level or 1 else nil)
		elseif op == "crewInviteAnswer" and type(arg) == "table" and type(arg.id) == "string" then
			local r, no, by = crews:answerInvite(player.UserId, crewWho(player.UserId), arg.id, arg.yes == true)
			if r == "joined" then
				pcall(crewNews.add, crewNews, arg.id, player.UserId, player.DisplayName, "🤝", "joined the crew")
				-- The one who invited them hears it, if they're here.
				local from = if by then Players:GetPlayerByUserId(by) else nil
				if from and towns:isOpen(from.UserId) then
					towns:_with(from.UserId, function(st: any)
						st.toast(`🤝 {player.DisplayName} joined your crew!`)
					end)
					push(from)
				end
			end
			return r, no
		elseif op == "crewCancel" and type(arg) == "string" then
			crews:cancel(player.UserId, arg)
			return true, nil
		elseif op == "crewRespond" and type(arg) == "table" and type(arg.id) == "number" then
			return crews:respond(player.UserId, arg.id, arg.yes == true)
		elseif op == "crewLeave" then
			local id = crews:mineId(player.UserId)
			local ok, no = crews:leave(player.UserId)
			if ok and id then
				-- The last one out closes the crew, and its headquarters with it.
				local c, answered = crews:crew(id)
				if answered and not c then
					(QuestHooks :: any).hq.deps.hq:close(id)
				end
			end
			return if ok then true else nil, no
		elseif op == "crewKick" and type(arg) == "number" then
			local ok, no = crews:kick(player.UserId, arg)
			return if ok then true else nil, no
		elseif op == "crewRank" and type(arg) == "table" and type(arg.id) == "number" then
			local ok, no = crews:setRank(player.UserId, arg.id, arg.rank)
			return if ok then true else nil, no
		elseif op == "crewSettings" and type(arg) == "table" then
			local spec = table.clone(arg)
			if type(spec.motto) ~= "string" then
				return nil, "motto"
			end
			-- (Only a new motto is typed text: the colours and the rest save any time.)
			local mine = crews:mine(player.UserId)
			if not mine or mine.crew.motto ~= spec.motto then
				local early = TYPED.early(player, "crew", spec.motto)
				if early then
					return nil, early
				end
				if filtered(player, spec.motto) ~= spec.motto then
					return nil, "motto filtered"
				end
			end
			-- (Looks its level hasn't opened yet: shared/CrewLevels.)
			local levels = require(ReplicatedStorage.Shared.CrewLevels) :: any
			local short = mine and (QuestHooks :: any).hq:short(mine.crew.id)
			if levels.locked(spec, mine and mine.crew, if short then levels.of(short.xp) else 1, (require(Game.data) :: any).CLAN_EMBLEMS) then
				return nil, "crew level"
			end
			local ok, no = crews:settings(player.UserId, spec)
			return if ok then true else nil, no
		elseif op == "card" and type(arg) == "number" then
			-- Another player's card: from their town when they're in this server, else as last saved.
			local other = Players:GetPlayerByUserId(arg)
			local card: any
			if other and towns:isOpen(arg) then
				card = cardOf(arg)
				card.name = other.DisplayName
			else
				card = meet:card(arg)
			end
			if not card then
				return nil, "no card"
			end
			card.id = arg
			card.here = other ~= nil and other ~= player and views[other] ~= nil
			-- Not here: friends and crewmates can still see their town as last saved.
			card.away = other == nil and canVisitAway(player, arg)
			card.mine = arg == player.UserId
			card.likes = meet:likesFor(player.UserId, { arg })[tostring(arg)]
			card.crew = crews:badge(arg)
			return card, nil
		elseif op == "join" and type(arg) == "number" then
			return join(player, arg)
		end
		return nil, "not a social action"
	end)
	if not ran then
		warn(`[Cartopia] {player.Name} social {op}: {result}`)
		return false, "error"
	end
	if result == nil then
		return false, why
	end
	-- A crew joined, left or renamed: the crew chat channels follow (the other player's too).
	if op == "crewCreate" or op == "crewAsk" or op == "crewInvite" or op == "crewInviteAnswer" or op == "crewLeave" or op == "crewSettings" or op == "crewRespond" or op == "crewKick" then
		task.spawn(pcall, syncCrewChat, player)
		crewBadges[player.UserId] = nil
		local other = Players:GetPlayerByUserId(if type(arg) == "number" then arg elseif type(arg) == "table" and type(arg.id) == "number" then arg.id else 0)
		if other then
			task.spawn(pcall, syncCrewChat, other)
			crewBadges[other.UserId] = nil
		end
	end
	return true, result
end

-- The gem and car packs: what's on sale, and buying one (Roblox's own prompt; ProcessReceipt pays).
bankRemote.OnServerInvoke = function(player: Player, op: any, id: any)
	if not towns:isOpen(player.UserId) then
		return false, "town not loaded"
	end
	if not allow(player) then
		return false, "slow down"
	end
	if op == "shop" then
		return true, purchases:shop(player.UserId)
	elseif op == "buy" then
		local product, why, kind = purchases:canBuy(player.UserId, id)
		if not product then
			return false, why
		end
		-- The town is saved first, so whatever was just earned is safe before the prompt.
		task.spawn(save, player)
		if kind == "pass" then
			MarketplaceService:PromptGamePassPurchase(player, product)
		else
			MarketplaceService:PromptProductPurchase(player, product)
		end
		return true, nil
	elseif op == "gemBuy" then
		-- A Gem Shop pack (shared/GemShop), paid in gems: the gems go and the pack lands in one
		-- turn, and the boost time / potions go into the same save write as the town (Saves.write
		-- boosts), so a crash keeps both or neither.
		local it = GemShop.item(id)
		if not it then
			return false, "unknown"
		end
		local paid, why = towns:_with(player.UserId, function(s)
			local after, whyNot = GemShop.pay(it, s.bucks, s.coins, s.level)
			if not after then
				return false, whyNot
			end
			(require(Game.store) :: any).useGame.setState({ bucks = after.bucks, coins = after.coins })
			local got = if it.coinRate then `+{GemShop.commas(GemShop.coinsFor(it, s.level))} Coins` elseif it.potions then `{it.sub} Potion added` else `2x {it.sub} on for 30 min`
			s.toast(`💎 {got}`)
			return true, nil
		end)
		if not paid then
			return false, why
		end
		if it.coins or it.xp or it.potions then
			boosts:add(player.UserId, it)
			showBoosts(player)
		end
		push(player)
		task.spawn(function()
			save(player)
			-- Potions go to the Lucky Roll once the save holds them (as the Robux luck packs).
			if it.potions and rolls then
				pcall(rolls.claimPaid, rolls, player.UserId, boosts:state(player.UserId).potions)
			end
		end)
		return true, nil
	end
	return false, "unknown"
end

MarketplaceService.ProcessReceipt = function(info: any)
	local player = Players:GetPlayerByUserId(info.PlayerId)
	if not player then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local ok, result = pcall(purchases.process, purchases, info.PlayerId, info.ProductId, tostring(info.PurchaseId))
	if not ok then
		warn(`[Cartopia] receipt {info.PurchaseId} for {player.Name}: {result}`)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	if towns:isOpen(player.UserId) then
		showBoosts(player)
		push(player)
	end
	-- A luck pack, once it's saved with the town: its potions go to the Lucky Roll (once).
	if result == "granted" and rolls then
		task.spawn(pcall, rolls.claimPaid, rolls, player.UserId, boosts:state(player.UserId).potions)
	end
	return if result == "granted" then Enum.ProductPurchaseDecision.PurchaseGranted else Enum.ProductPurchaseDecision.NotProcessedYet
end

-- A car pack's Game Pass bought in game (payPass above). Exploiters can fire this event with
-- bought = true for a pass they never paid for, so nothing is given until Roblox itself says they
-- own it (Guard.ownsPass asks UserOwnsGamePassAsync, waiting a little for a fresh buy to show up).
MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, pass: number, bought: boolean)
	if not bought or type(pass) ~= "number" then
		return
	end
	local owns = Guard.ownsPass(function()
		return pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, pass)
	end, task.wait)
	if not owns or not player.Parent then
		if not owns then
			warn(`[Cartopia] game pass {pass} for {player.Name}: Roblox doesn't say they own it, nothing given`)
		end
		return
	end
	for id, p in GamePasses do
		local boost = BoostShop.item(id)
		if p == pass and boost and boost.forever then
			boosts:setForever(player.UserId, boost.forever, true)
			showBoosts(player)
			if towns:isOpen(player.UserId) then
				pcall(towns._with, towns, player.UserId, function(s)
					s.toast(`{boost.name} on`)
				end)
				push(player)
			end
			return
		end
	end
	payPass(player, pass)
end)
-- Their prices, looked up again every few minutes like the products below.
task.spawn(function()
	while true do
		local list = {}
		for id, pass in GamePasses do
			-- No price (off sale, or not looked up) keeps it out of the Bank; its owners are still paid.
			local ok, info = pcall(MarketplaceService.GetProductInfo, MarketplaceService, pass, Enum.InfoType.GamePass)
			local robux = if ok and type(info) == "table" and info.IsForSale ~= false then info.PriceInRobux else nil
			table.insert(list, { id = id, pass = pass, robux = robux })
		end
		purchases:setPasses(list)
		task.wait(600)
	end
end)

-- The experience's Developer Products, matched to packs by name; looked up again every few minutes
-- so a product made while servers run goes on sale in them too.
task.spawn(function()
	while true do
		local ok, err = pcall(function()
			local list = {}
			local pages = MarketplaceService:GetDeveloperProductsAsync()
			while true do
				for _, d in pages:GetCurrentPage() do
					table.insert(list, { name = d.Name, product = d.ProductId, robux = d.PriceInRobux })
				end
				if pages.IsFinished then
					break
				end
				pages:AdvanceToNextPageAsync()
			end
			purchases:setProducts(list)
		end)
		if not ok then
			warn(`[Cartopia] reading the gem packs' products: {err}`)
		end
		task.wait(if ok then 600 else 60)
	end
end)

-- The admin panel (server/Admin): testing tools for Kegan's account only, checked here by user id.
local admin = Admin.new({
	towns = towns,
	store = require(Game.store),
	data = require(Game.data),
	visitors = visitors,
	player = function(userId: number): any
		return Players:GetPlayerByUserId(userId)
	end,
	players = function(): { any }
		return Players:GetPlayers()
	end,
	push = function(player: any, force: boolean?)
		push(player, force)
	end,
	save = function(player: any)
		save(player)
	end,
	hub = function(): CFrame
		return CFrame.new(0, 5, 160)
	end,
	plot = function(i: number): CFrame?
		return World.gate(i)
	end,
	plots = World.COUNT,
	place = function(player: any, id: string): (string?, string?)
		-- As the Warp menu's own trips (socialRemote "place" and "secret"), without having to find
		-- the place first.
		if GetIn.racing(player) then
			return nil, "racing"
		end
		local character = player.Character
		if not character or not slotOf(player) then
			return nil, "town not loaded"
		end
		local P = require(ReplicatedStorage.Shared:WaitForChild("Places")) :: any
		local spot = nil
		if id == "storm" then
			spot = (require(ReplicatedStorage.Shared:WaitForChild("Storms")) :: any).chaseSpot(workspace:GetServerTimeNow())
			if not spot then
				return nil, "no storm"
			end
		elseif id == "raceway" then
			return if raceway.travel(player) then "drive" else nil, "nowhere"
		elseif string.sub(id, 1, 6) == "speed:" then
			spot = (require(script.Admin.SpeedCheck) :: any).spot(id, P.metro())
		else
			spot = P.spot(id)
		end
		local secret = if spot then nil else P.secretSpot(id)
		if secret and secret.drive then
			spot = secret
		end
		if spot then
			local at = Vector3.new(spot.x, spot.y, spot.z)
			if not placeInCar(player, CFrame.lookAt(at, at + Vector3.new(spot.dx, 0, spot.dz))) then
				return nil, "nowhere"
			end
			return "drive", nil
		end
		-- (The Depths' seal is built on the player's own screen, so it can't be a trip from here.)
		if not secret or secret.deep then
			return nil, "nowhere"
		end
		local at = Vector3.new(secret.x, secret.y + 4, secret.z)
		pcall(Landscape.prepare, at)
		pcall(function()
			player:RequestStreamAroundAsync(at, 10)
		end)
		if not player.Parent or player.Character ~= character then
			return nil, "not here"
		end
		Drive.set(player, false)
		setVisiting(player, nil)
		character:PivotTo(CFrame.lookAt(at, Vector3.new(secret.lx, at.Y, secret.lz)))
		return "foot", nil
	end,
	bring = function(player: any, to: any, n: number): (boolean, string?)
		-- On foot, in a ring round the admin (eight to a ring). Never out of a race or a derby, or
		-- before their town is up.
		if GetIn.racing(player) or player:GetAttribute("InDerby") == true then
			return false, "racing"
		end
		local character = player.Character
		if not character or not slotOf(player) or not towns:isOpen(player.UserId) then
			return false, "town not loaded"
		end
		local root = to.Character and to.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			return false, "nowhere"
		end
		local a = n % 8 * math.pi / 4
		local r = 9 + math.floor(n / 8) * 6
		local at = root.Position + Vector3.new(math.sin(a) * r, 3, math.cos(a) * r)
		task.spawn(function()
			pcall(function()
				player:RequestStreamAroundAsync(at, 6)
			end)
			if player.Parent and player.Character == character and root.Parent then
				Drive.set(player, false)
				setVisiting(player, nil)
				character:PivotTo(CFrame.lookAt(at, Vector3.new(root.Position.X, at.Y, root.Position.Z)))
				-- (client/Host: their screen leaves the view from above and says who brought them.)
				player:SetAttribute("HostMove", `foot:{to.DisplayName}:{os.clock()}`)
			end
		end)
		return true, nil
	end,
	unstick = function(player: any): (boolean, string?)
		if GetIn.racing(player) or player:GetAttribute("InDerby") == true then
			return false, "racing"
		end
		if not player.Character or not slotOf(player) then
			return false, "town not loaded"
		end
		goHome(player)
		player:SetAttribute("HostMove", `home:{player.DisplayName}:{os.clock()}`)
		return true, nil
	end,
	rave = function(player: any): (boolean, string?)
		return Rave.go(player)
	end,
	live = live,
	codes = codes,
	speed = (require(script.Admin.SpeedReports) :: any).new({
		store = if RunService:IsStudio() then nil else DataStoreService:GetDataStore("SpeedCheck_v1"),
		http = HttpService,
		uid = function(): string
			return HttpService:GenerateGUID(false)
		end,
		version = game.PlaceVersion,
	}),
	stats = function(): { [string]: any }
		local Stats = game:GetService("Stats")
		return {
			memoryMb = math.floor(Stats:GetTotalMemoryUsageMb()),
			physicsFps = math.floor(workspace:GetRealPhysicsFPS()),
			heartbeatMs = math.floor(Stats.HeartbeatTimeMs * 10) / 10,
			uptime = math.floor(time()),
			players = #Players:GetPlayers(),
			instances = Stats.InstanceCount,
			version = game.PlaceVersion,
			job = if game.JobId == "" then "studio" else string.sub(game.JobId, 1, 8),
		}
	end,
	now = now,
	uid = function(): string
		return HttpService:GenerateGUID(false)
	end,
})
admin:start(Players)

-- The town clock: jobs finish, fuel refills, tasks roll over.
task.spawn(function()
	while true do
		task.wait(TICK)
		for _, player in Players:GetPlayers() do
			if towns:isOpen(player.UserId) then
				local ok, err = pcall(towns.tick, towns, player.UserId)
				if ok then
					push(player)
				else
					warn(`[Cartopia] tick {player.Name}: {err}`)
				end
			end
		end
	end
end)

task.spawn(function()
	while true do
		task.wait(AUTOSAVE)
		for _, player in Players:GetPlayers() do
			task.spawn(save, player)
		end
	end
end)

-- The hub's top cars (client/HubShow reads the Cartopia folder's TopCars attribute): this
-- server's best car from the open towns every 15 seconds, the game's from its board.
task.spawn(function()
	local last = ""
	while true do
		local ok, shown = pcall(function()
			local online = {}
			for _, player in Players:GetPlayers() do
				if towns:isOpen(player.UserId) then
					table.insert(online, topCarOf(player.UserId, player.DisplayName))
				end
			end
			return topCars:show(online)
		end)
		if ok then
			local json = HttpService:JSONEncode(shown)
			if json ~= last then
				last = json
				remotes:SetAttribute("TopCars", json)
			end
		end
		task.wait(15)
	end
end)

-- The Hall of Fame on the hub (client/HallOfFame): last week's top three towns, refreshed every
-- ten minutes so a new week's winners go up soon after Monday begins (and their prizes paid).
task.spawn(function()
	while true do
		local ok, rows = pcall(function()
			return ratings:hall(lastWeek())
		end)
		if ok then
			local list = {}
			for _, r in rows do
				table.insert(list, { id = r.id, name = r.name, town = r.town, level = r.level, car = r.car, points = r.points, place = r.place })
			end
			remotes:SetAttribute("HallOfFame", HttpService:JSONEncode({ week = lastWeek(), towns = list }))
			for _, player in Players:GetPlayers() do
				task.spawn(pcall, payTownPrize, player)
			end
		end
		task.wait(600)
	end
end)

game:BindToClose(function()
	local left = 0
	for _, player in Players:GetPlayers() do
		left += 1
		task.spawn(function()
			save(player, true)
			left -= 1
		end)
	end
	-- Then any write already going, such as the last player's as they left (up to Roblox's 30s).
	local deadline = os.clock() + 25
	while (left > 0 or writing > 0) and os.clock() < deadline do
		task.wait()
	end
end)
