--!strict
-- Each player's settings, kept with their account as the web keeps them in the browser:
-- - sound (client/Sounds/Mixer: the Sound switch, and Music, Effects and Town sounds on/off with a
--   volume each);
-- - the rest of Menu > Settings and the one-time bits (client/Prefs, the web's lib/prefs.ts and
--   game/flashing.ts): graphics, the FPS counter, reduce motion and flashing, whether the flashing
--   warning has been answered (flashHide), the "Are you sure?" questions, and the tips seen.
-- Loaded on join into the player's SoundPrefs and UiPrefs attributes (JSON) for their client;
-- the client sends changes on the Prefs remote (the sound settings, or { ui = ... }), and they're
-- written when the player leaves.
-- - the places they've found (Velora City, Downtown Highvale, and the secrets once they've been
--   inside: the sewer and the ice cave; shared/Places.FINDABLE): kept by
--   the server only (Prefs.markFound, from Prefs.watchFound), never changed by the client, and
--   shown to their client in the FoundPlaces attribute (a JSON list). The Warp menu offers a city
--   only once it's found (Kegan, 2026-12-14).
-- - how far they've got with Frostfall Cavern's crystal puzzle (shared/IceCave encode: the crystals
--   they hold, the pedestals lit, the vault open): the server's too (Prefs.keepIce, from server/
--   IceCave), so leaving before the chest doesn't lose the crystals. Put back in their IceCave
--   attribute on join.

local Prefs = {}
Prefs.markFound = nil :: ((Player, string) -> boolean)?
Prefs.keepIce = nil :: ((Player, string) -> ())?
-- (Hollow Pines Funland's Golden Tickets and power the same way: shared/ThemePark encode.)
Prefs.keepPark = nil :: ((Player, string) -> ())?
Prefs.keepCove = nil :: ((Player, string) -> ())?
Prefs.hasFound = function(_player: Player, _id: string): boolean
	return false
end

-- The places that can be found (their Warp rows wait until then; shared/Places.FINDABLE).
Prefs.FINDABLE = { meridian = true, chinatown = true, financial = true, seaport = true, highvale = true, sewer = true, icecave = true, rooftop = true, skyframe = true, funland = true, tunnel = true, cove = true, museum = true, bunker = true, mangokey = true, depths = true, temple = true, sundown = true, mountember = true, manor = true, sandglass = true, cometvault = true, stoneserpent = true, clifflab = true, snowcrest = true }
-- (Velora in 1955, once it's open: shared/Past.)
do
	local roblox: any = (getfenv(1) :: any).game
	local Past = (if roblox then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Past")) else (require :: any)("../shared/Past")) :: any
	if Past.OPEN then
		Prefs.FINDABLE.past55 = true
	end
	-- (And Fathom, on the sea floor: shared/Fathom.)
	local Fathom = (if roblox then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Fathom")) else (require :: any)("../shared/Fathom")) :: any
	if Fathom.OPEN then
		Prefs.FINDABLE.fathom = true
	end
	-- (And the Ember Forge: shared/Forge.)
	local Forge = (if roblox then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Forge")) else (require :: any)("../shared/Forge")) :: any
	if Forge.OPEN then
		Prefs.FINDABLE.emberforge = true
	end
	-- (And Blackgull Prison: shared/Blackgull.)
	local Gull = (if roblox then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Blackgull")) else (require :: any)("../shared/Blackgull")) :: any
	if Gull.OPEN then
		Prefs.FINDABLE.blackgull = true
	end
	-- (And Canary Deep: shared/Mine.)
	local Mine = (if roblox then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Mine")) else (require :: any)("../shared/Mine")) :: any
	if Mine.OPEN then
		Prefs.FINDABLE.canarydeep = true
	end
	-- (And the night at the Velora Motor Museum: shared/MotorNight.)
	local Motor = (if roblox then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("MotorMuseum")) else (require :: any)("../shared/MotorMuseum")) :: any
	if Motor.NIGHT_OPEN then
		Prefs.FINDABLE.nightmuseum = true
	end
end
local function cleanFound(raw: any): { string }
	local out = {}
	if type(raw) == "table" then
		for _, id in raw do
			if type(id) == "string" and Prefs.FINDABLE[id] and not table.find(out, id) then
				table.insert(out, id)
			end
		end
	end
	return out
end

-- Hollow Pines Funland's tickets and power as shared/ThemePark encodes them, or nil.
local function cleanPark(raw: any): string?
	if type(raw) ~= "string" or #raw > 24 or not string.match(raw, "^t=[cfr,]*;p=[01]$") then
		return nil
	end
	return raw
end

-- The ice cave's puzzle as shared/IceCave encodes it, or nil if it isn't that.
function Prefs.cleanIce(raw: any): string?
	if type(raw) ~= "string" or #raw > 48 then
		return nil
	end
	if not string.match(raw, "^have=[cvpg,]*;lit=[cvpg,]*;open=[01]$") then
		return nil
	end
	return raw
end

-- The shipwreck cove's items as shared/Cove encodes them, or nil if it isn't that.
function Prefs.cleanCove(raw: any): string?
	if type(raw) ~= "string" or #raw > 40 then
		return nil
	end
	-- (";set=..." the doubloons set in the vault's door so far, since 2026-12-21.)
	if not string.match(raw, "^have=[%w,]*;open=[01]$") and not string.match(raw, "^have=[%w,]*;open=[01];set=[%w,]*$") then
		return nil
	end
	return raw
end

local function vol(v: any, fallback: number): number
	return if type(v) == "number" and v == v then math.clamp(v, 0, 1) else fallback
end
local function bool(v: any): boolean
	return v ~= false
end
-- true, false, or nil for "follow the device".
local function maybe(v: any): boolean?
	return if type(v) == "boolean" then v else nil
end

local GRAPHICS = { auto = true, high = true, saver = true }
-- Head title choices (shared/HeadTitles.clean, kept in step): "all", "none" or a title's name.
local TITLES = { all = true, none = true, CrewTitle = true, AuraName = true, KeyMasterTitle = true, HubTitle = true, AdventTitle = true, BossTitle = true, SideQuestTitle = true, TownTitle = true, EventTitle = true, HomeTitle = true, StreakTitle = true, ChaseTitle = true, JobTitle = true, HeistTitle = true, TrackTitle = true, NightTitle = true, SpeedTitle = true, LeapTitle = true, RushTitle = true, KingTitle = true, LavaTitle = true, MayorTitle = true }
function Prefs.cleanTitle(v: any): string
	return if type(v) == "string" and TITLES[v] then v else "all"
end
Prefs.MAX_TIPS = 32

-- The settings part: only the known keys, each the right kind, with defaults for the rest.
function Prefs.cleanUi(raw: any): any
	local t = if type(raw) == "table" then raw else {}
	local tips = {}
	if type(t.tips) == "table" then
		for _, id in t.tips do
			if type(id) == "string" and #id > 0 and #id <= 24 and not table.find(tips, id) and #tips < Prefs.MAX_TIPS then
				table.insert(tips, id)
			end
		end
	end
	return {
		graphics = if type(t.graphics) == "string" and GRAPHICS[t.graphics] then t.graphics else "auto",
		fps = t.fps == true,
		reduceMotion = maybe(t.reduceMotion),
		calmFlash = maybe(t.calmFlash),
		flashHide = t.flashHide == true,
		askLeave = bool(t.askLeave),
		askSell = bool(t.askSell),
		tips = tips,
		lang = if t.lang == "en" or t.lang == "es" or t.lang == "pt" then t.lang else nil,
		title = Prefs.cleanTitle(t.title),
		auraFx = bool(t.auraFx),
		-- Police chases in the cities (client/Police).
		chases = bool(t.chases),
		-- Race requests from other players (Prefs.showTitle), and their aura effects (client/Auras).
		raceAsks = bool(t.raceAsks),
		otherAuras = bool(t.otherAuras),
		-- The day Daily Rewards or the Daily Spin last popped up by itself (client/Popups/DailySpin).
		autoDay = if type(t.autoDay) == "string" and string.match(t.autoDay, "^%d%d%d%d%-%d%d%-%d%d$") then t.autoDay else nil,
	}
end

-- Their aura effect on or off, and the titles over this player's head follow their pick (Menu > Settings > Head title): their
-- HeadTitle attribute, which every client's shared/HeadTitles reads, restacked here too so the
-- server's own copy matches.
function Prefs.showTitle(player: Player, ui: any)
	-- Their aura's effect off keeps just its name (client/Auras reads AuraFx).
	local fx = if ui and ui.auraFx == false then false else nil
	if player:GetAttribute("AuraFx") ~= fx then
		player:SetAttribute("AuraFx", fx)
	end
	-- Race requests off: server/Duels turns them down (init.server reads RaceAsks).
	local asks = if ui and ui.raceAsks == false then false else nil
	if player:GetAttribute("RaceAsks") ~= asks then
		player:SetAttribute("RaceAsks", asks)
	end
	local pick = Prefs.cleanTitle(ui and ui.title)
	if player:GetAttribute("HeadTitle") == pick then
		return
	end
	player:SetAttribute("HeadTitle", pick)
	local char = player.Character
	local head = char and char:FindFirstChild("Head")
	if head then
		pcall(function()
			local shared = game:GetService("ReplicatedStorage"):FindFirstChild("Shared")
			local mod = shared and shared:FindFirstChild("HeadTitles")
			if mod and mod:IsA("ModuleScript") then
				(require(mod) :: any).stack(head)
			end
		end)
	end
end

-- Only the shape the client uses, with numbers clamped: anything else is dropped.
function Prefs.clean(raw: any): any
	local t = if type(raw) == "table" then raw else {}
	local m = if type(t.music) == "table" then t.music else {}
	local w = if type(t.town) == "table" then t.town else {}
	return {
		on = bool(t.on),
		effectsOn = bool(t.effectsOn),
		music = { on = bool(m.on), volume = vol(m.volume, 0.5) },
		town = { on = bool(w.on), volume = vol(w.volume, 0.7) },
		effects = vol(t.effects, 1),
		ui = Prefs.cleanUi(t.ui),
		found = cleanFound(t.found),
		ice = Prefs.cleanIce(t.ice),
		park = cleanPark(t.park),
		cove = Prefs.cleanCove(t.cove),
	}
end

-- A change from the client on top of what's kept: { ui = ... } changes the settings only,
-- anything else is the sound settings (and keeps the settings as they were).
function Prefs.merge(current: any, raw: any): any
	local base = Prefs.clean(current)
	if type(raw) ~= "table" then
		return base
	end
	if type(raw.ui) == "table" and raw.music == nil and raw.town == nil and raw.effects == nil then
		base.ui = Prefs.cleanUi(raw.ui)
		return base
	end
	local next = Prefs.clean(raw)
	next.ui = base.ui
	-- (What they've found, and the ice cave's puzzle, are the server's to say, not the client's.)
	next.found = base.found
	next.ice = base.ice
	next.park = base.park
	next.cove = base.cove
	return next
end

-- store: a DataStore (GetAsync / SetAsync); remote: the Prefs RemoteEvent.
function Prefs.start(store: any, remote: RemoteEvent, players: Players)
	local HttpService = game:GetService("HttpService")
	-- What each player has now, and whether it changed since it was loaded.
	local current: { [Player]: any } = {}
	local changed: { [Player]: boolean } = {}
	-- Changes that came in before the saved settings did: put on top once they arrive.
	local early: { [Player]: { any } } = {}
	-- Settings writes still going.
	local writing = 0
	-- Players whose saved settings were read (or who have none yet). A read that failed every try
	-- leaves them out: their defaults are never written over what's saved.
	local readOk: { [Player]: boolean } = {}
	-- A player's settings written a few seconds after they change (a burst of changes is one write).
	local WRITE_GAP = 6 -- (within the DataStore write budget of 10 a minute per player)
	local pending: { [Player]: boolean } = {}
	local function writeSoon(player: Player)
		if pending[player] or not readOk[player] then
			return
		end
		pending[player] = true
		task.delay(WRITE_GAP, function()
			pending[player] = nil
			local p = current[player]
			if not p or not changed[player] then
				return
			end
			changed[player] = false
			writing += 1
			local ok = pcall(store.SetAsync, store, tostring(player.UserId), p)
			writing -= 1
			if not ok and current[player] then
				-- Tried again on the next change, or on leaving.
				changed[player] = true
			end
		end)
	end
	players.PlayerAdded:Connect(function(player)
		local ok, saved = false, nil
		for try = 1, 3 do
			ok, saved = pcall(store.GetAsync, store, tostring(player.UserId))
			if ok or not player.Parent then
				break
			end
			task.wait(try)
		end
		if not player.Parent then
			return
		end
		readOk[player] = ok
		local p = Prefs.clean(if ok then saved else nil)
		local hadEarly = early[player] ~= nil
		for _, raw in early[player] or {} do
			p = Prefs.merge(p, raw)
		end
		early[player] = nil
		current[player] = p
		if hadEarly then
			writeSoon(player)
		end
		-- Always set, so the client knows its settings are in (the flashing warning waits on them, and
		-- it sends no change back before then).
		player:SetAttribute("SoundPrefs", HttpService:JSONEncode(p))
		player:SetAttribute("UiPrefs", HttpService:JSONEncode(p.ui))
		Prefs.showTitle(player, p.ui)
		player:SetAttribute("FoundPlaces", HttpService:JSONEncode(p.found))
		-- (Where they'd got to in the ice cave, unless they've been in it already this visit.)
		-- (And in the shipwreck cove: the key and doubloons they hold, the vault open.)
		if p.cove and player:GetAttribute("Cove") == nil then
			player:SetAttribute("Cove", p.cove)
			if string.find(p.cove, "open=1", 1, true) then
				player:SetAttribute("CoveVault", true)
			end
		end
		if p.ice and player:GetAttribute("IceCave") == nil then
			player:SetAttribute("IceCave", p.ice)
			if string.find(p.ice, "open=1", 1, true) then
				player:SetAttribute("IceVault", true)
			end
		end
		if p.park and player:GetAttribute("ThemePark") == nil then
			player:SetAttribute("ThemePark", p.park)
			if string.find(p.park, "p=1", 1, true) then
				player:SetAttribute("ParkPower", true)
			end
		end
	end)
	-- A place this player has found (Prefs.FINDABLE): kept with their settings from now on.
	Prefs.markFound = function(player: Player, id: string): boolean
		local p = current[player]
		if not p or not Prefs.FINDABLE[id] or table.find(p.found, id) then
			return false
		end
		table.insert(p.found, id)
		changed[player] = true
		player:SetAttribute("FoundPlaces", HttpService:JSONEncode(p.found))
		return true
	end
	-- The shipwreck cove's items as they stand now (server/Cove, after every change).
	Prefs.keepCove = function(player: Player, text: string)
		local p = current[player]
		local cove = Prefs.cleanCove(text)
		if not p or not cove or p.cove == cove then
			return
		end
		p.cove = cove
		changed[player] = true
	end
	-- The ice cave's puzzle as it stands now (server/IceCave, after every change).
	Prefs.keepIce = function(player: Player, text: string)
		local p = current[player]
		local ice = Prefs.cleanIce(text)
		if not p or not ice or p.ice == ice then
			return
		end
		p.ice = ice
		changed[player] = true
	end
	Prefs.keepPark = function(player: Player, text: string)
		local p = current[player]
		local park = cleanPark(text)
		if not p or not park or p.park == park then
			return
		end
		p.park = park
		changed[player] = true
	end
	Prefs.hasFound = function(player: Player, id: string): boolean
		local p = current[player]
		return p ~= nil and table.find(p.found, id) ~= nil
	end
	remote.OnServerEvent:Connect(function(player, raw)
		changed[player] = true
		local p = current[player]
		if p == nil then
			local list = early[player] or {}
			early[player] = list
			if #list < 20 then
				table.insert(list, raw)
			end
			return
		end
		current[player] = Prefs.merge(p, raw)
		Prefs.showTitle(player, current[player].ui)
		-- Written within seconds, not only on leaving: the flashing warning's Got it, tips seen, the
		-- day's pop-ups (Daily Rewards, Daily Spin) and the rest then hold on a rejoin straight away,
		-- on any server.
		writeSoon(player)
	end)
	players.PlayerRemoving:Connect(function(player)
		local p = current[player]
		local dirty = changed[player] and readOk[player]
		current[player], changed[player], early[player], readOk[player] = nil, nil, nil, nil
		if p and dirty then
			writing += 1
			pcall(store.SetAsync, store, tostring(player.UserId), p)
			writing -= 1
		end
	end)
	-- A server closes as soon as its last player has left: wait for their settings to be written.
	game:BindToClose(function()
		local deadline = os.clock() + 25
		while writing > 0 and os.clock() < deadline do
			task.wait()
		end
	end)
end

-- A place is found once the player has been inside it (as its arrival title shows, client/
-- PlaceBanner): checked every second for everyone with a character. inside(id, x, y, z) is
-- shared/Places.entered.
function Prefs.watchFound(players: Players, inside: (string, number, number, number) -> boolean)
	task.spawn(function()
		while true do
			task.wait(1)
			for _, player in players:GetPlayers() do
				local char = player.Character
				local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
				if root and Prefs.markFound then
					local at = root.Position
					for id in Prefs.FINDABLE do
						-- (One place's check failing mustn't stop the others, or this loop, for good.)
						if not Prefs.hasFound(player, id) then
							local ok, isIn = pcall(inside, id, at.X, at.Y, at.Z)
							if ok and isIn then
								Prefs.markFound(player, id)
							elseif not ok then
								warn(`[Cartopia] found check {id}: {isIn}`)
							end
						end
					end
				end
			end
		end
	end)
end

return Prefs
