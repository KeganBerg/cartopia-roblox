--!nocheck
-- The Social menu's Crew tab (client/Social/Crew) on a laptop and a phone sideways, from the real
-- crew modules (server/Crews, CrewGoals, CrewBattles, CrewParts, CrewNews) kept in memory: no Crew
-- House, looking for a crew, a crew of one, and a busy crew of 20 at war with another:
--   lune run tools/emulate/crew.luau build/place.rbxl
--   node tools/emulate/render.mjs <web> build/crew.json build/crew-<shot>-<size>.png build/crew-<shot>-<size>-gui.json
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Instance, Vector2, UDim2, Color3 = roblox.Instance, roblox.Vector2, roblox.UDim2, roblox.Color3

local Emu = require("./roblox")
local Gui = require("./gui")
local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local remotes = Instance.new("Folder")
remotes.Name = "Cartopia"
for _, n in { "Act", "Race", "Crate", "Arcade", "Meshes", "Social", "WebLink" } do
	local r = Instance.new("RemoteFunction")
	r.Name = n
	r.Parent = remotes
end
for _, n in { "Town", "Kart", "LevelPicture" } do
	local r = Instance.new("RemoteEvent")
	r.Name = n
	r.Parent = remotes
end
remotes.Parent = game:GetService("ReplicatedStorage")
local G = game:GetService("ReplicatedStorage").Shared.Game
local data = emu.require(G.data)
local store = emu.require(G.store)

local server = game:GetService("ServerScriptService"):FindFirstChild("Crews", true).Parent
local Crews, Goals, Battles, Parts, News = emu.require(server.Crews), emu.require(server.CrewGoals), emu.require(server.CrewBattles), emu.require(server.CrewParts), emu.require(server.CrewNews)
local now = os.time()
local function clock()
	return now
end
local NAMES = { "Kegan", "Rosa", "Mina", "Ivo", "Maximilian the Great", "Gabe", "Tess", "Otto", "Priya", "Jun", "Lena", "Sam", "Noor", "Finn", "Ada", "Cole", "Yara", "Beck", "Dot", "Hugo" }
local function who(i, k)
	return { name = NAMES[i] .. (k or ""), town = "Town", level = 4 + i, power = 300 + i * 37, wins = i, trophies = i }
end
local function world()
	local n = 0
	local w = {}
	w.crews = Crews.new({ clock = clock, newId = function()
		n += 1
		return `crew{n}`
	end, emblems = data.CLAN_EMBLEMS, colors = data.CLAN_COLORS, week = function()
		return "w"
	end })
	w.goals = Goals.new({ clock = clock })
	w.parts = Parts.new({ clock = clock })
	w.news = News.new({ clock = clock })
	w.battles = Battles.new({ clock = clock, crews = function()
		return w.crews:browse()
	end, crew = function(id)
		return w.crews:crew(id)
	end, emblems = data.CLAN_EMBLEMS, colors = data.CLAN_COLORS, ghost = function(id)
		local c = data.CARS[2 + id % 9]
		return { t = 30 + id % 7, car = c.name, model = c.id, color = "#3a6ea5", pi = 300 + id }
	end })
	return w
end
local function start(w, id, name, tag, over)
	local s = { name = name, tag = tag, emblem = data.CLAN_EMBLEMS[1 + id % #data.CLAN_EMBLEMS], color = data.CLAN_COLORS[1 + id % #data.CLAN_COLORS], motto = "", minLevel = 1, joinMode = "open" }
	for k, v in over or {} do
		s[k] = v
	end
	return (w.crews:create(id, who(1 + (id - 1) % 20, ""), s))
end
-- What the "crew" op answers (server/init), from these modules.
local w, house, level, mates
local hqShort = { level = 0, fund = 12000, xp = tonumber(process.env.XP) or 620 }
local Missions = emu.require(game:GetService("ReplicatedStorage").Shared.CrewMissions)
-- The HEADQUARTERS page as server/HQDesk answers it, at a level.
local function hqAt(n, fund, o)
	local v = { level = n, fund = fund, mine = 6000, gave = 9000, top = {}, cars = {}, spaces = ({ [0] = 0, 6, 10, 15, 20 })[n], door = "open", items = 12 * n, done = { goal = n, war = 2 * n, heist = 3 * n }, got = if n > 0 then { ["1"] = true } else {}, role = "leader", paid = {} }
	for i = 1, 6 do
		v.top[i] = { id = i, name = NAMES[i], coins = 250000 // i }
	end
	for i = 1, math.min(5, v.spaces) do
		v.cars[i] = { id = i, name = NAMES[i], uid = `c{i}`, car = { model = data.CARS[2].id, color = "#3a6ea5" } }
	end
	for k, x in o or {} do
		v[k] = x
	end
	return v
end
local function answer(q)
	local mine = w.crews:mine(1)
	if mine then
		mine.house = house
		mine.goal = w.goals:goal(1, mine.crew.id, Crews.active(mine.crew, now, "w"))
		mine.parts = w.parts:list(mine.crew.id, 1)
		mine.battle = w.battles:battle(1, mine.crew.id, {})
		mine.news = w.news:list(mine.crew.id)
		mine.here = mates
		mine.hq = hqShort
		mine.crew.banner, mine.crew.glow = process.env.BANNER, process.env.GLOW
		mine.rivals = {}
		for i = 1, tonumber(process.env.RIVALS) or 0 do
			mine.rivals[i] = { id = `x{i}`, name = ({ "Night Riders", "Maximum Overdrive Racing" })[i], tag = ({ "NITE", "MAXO" })[i], emblem = ({ "💀", "🦈" })[i], color = ({ "#43a047", "#1e88e5" })[i], n = 5 - i }
		end
		mine.missions = {}
		for i, m in Missions.of("2027-01-04") do
			local t = Missions.target(m, 9)
			mine.missions[i] = { id = m.id, n = if i == 1 then t else t * i // 5, t = t }
		end
		return mine
	end
	return { house = house, browse = Crews.forPlayer(w.crews:browse(q), level, now), asked = w.crews:asked(1), invites = w.crews:invites(1), level = level, goal = w.goals:goal(1, nil, 0), battle = w.battles:battle(1, nil, {}) }
end
local function reset(h)
	w, house, level, mates = world(), h, 5, {}
end
local function others()
	start(w, 101, "Night Riders", "NITE", { motto = "We race until the sun comes up" })
	start(w, 102, "Harbor Kings", "HK", { joinMode = "request" })
	start(w, 103, "Maximum Overdrive Racing", "MAXO", { minLevel = 20 })
	start(w, 104, "Quiet Ones", "SHH", { joinMode = "closed" })
	for i = 2, 6 do
		w.crews:ask(100 + 10 * i, who(i), "crew1")
	end
end
local SCENES = {
	nohouse = { function()
		reset(false)
		others()
	end },
	browse = { function()
		reset(true)
		others()
	end },
	-- Two crews have invited them, no Crew House owned.
	invited = { function()
		reset(false)
		others()
		w.crews:invite(101, "Rosa", 1)
		w.crews:invite(103, "Maximilian the Great", 1)
	end },
	needhouse = { function()
		reset(false)
		others()
	end, { creating = true } },
	create = { function()
		reset(true)
		others()
	end, { creating = true } },
	solo = { function()
		reset(true)
		start(w, 1, "Sunset Drifters", "SDX9")
		w.goals:add(1, "crew1", 1, 12, 4)
		w.battles:races(1, "crew1", "Kegan", 4, 1)
	end },
	busy = { function()
		reset(true)
		local id = start(w, 1, "Sunset Drifters", "SDX9")
		local rival = start(w, 101, "Night Riders", "NITE")
		for i = 2, 20 do
			w.crews:ask(i, who(i), id)
			w.crews:ask(100 + i, who(i, "2"), rival)
		end
		w.crews:setRank(1, 2, "co_leader")
		for i = 1, 9 do
			w.goals:add(i, id, 20, 40 + i * 9, 20)
			w.battles:races(i, id, NAMES[i], 20 + i, 9)
			w.battles:races(100 + i, rival, NAMES[i], 14 + i, 9)
			w.battles:scoredFor(i, id)
		end
		w.battles:battle(1, id, {})
		w.parts:ask(2, id, "Rosa")
		w.parts:ask(5, id, NAMES[5])
		w.news:add(id, 2, "Rosa", "👹", "beat the weekly boss")
		w.news:add(id, 5, NAMES[5], "🎲", "rolled Golden Phantom (1 in 25K)")
		mates = { 2, 5 }
	end },
	-- A Leader with drivers asking to join, parts asked for and one part given.
	asked = { function()
		reset(true)
		local id = start(w, 1, "Sunset Drifters", "SDX9", { joinMode = "request" })
		w.crews:ask(4, who(4), id)
		w.crews:ask(5, who(5), id)
		w.parts:ask(1, id, "Kegan")
	end },
}
local SHOTS = {
	{ "nohouse", "nohouse" }, { "browse", "browse" }, { "create", "create" },
	{ "solo", "solo", "home" }, { "solowar", "solo", "war" }, { "solochests", "solo", "chests" }, { "solodrivers", "solo", "drivers" },
	{ "home", "busy", "home" }, { "war", "busy", "war" }, { "chests", "busy", "chests" }, { "drivers", "busy", "drivers" },
	{ "manage", "busy", "drivers", nil, { manage = 2 } }, { "ladder", "busy", "drivers", "ladder" }, { "parts", "busy", "drivers", "parts" }, { "settings", "busy", "settings" },
	{ "invited", "invited" }, { "needhouse", "needhouse" }, { "invite", "solo", "drivers", "invite" }, { "invitefull", "busy", "drivers", "invite" },
	{ "tophqs", "busy", "tophqs" }, { "tophqsout", "browse", "tophqs" },
	{ "requests", "asked", "drivers" }, { "myask", "asked", "drivers", "parts" },
	-- The HEADQUARTERS page: not open yet, each level, a full fund, its two cards, as a member.
	{ "hq0", "busy", "hq", nil, { hq = hqAt(0, 12000) } }, { "hq1", "busy", "hq", nil, { hq = hqAt(1, 64000) } }, { "hq2full", "busy", "hq", nil, { hq = hqAt(2, 1000000) } }, { "hq4", "busy", "hq", nil, { hq = hqAt(4, 84000) } },
	{ "hqchip", "busy", "hq", nil, { hq = hqAt(1, 64000), hqPick = "chip" }, 420 }, { "hqcar", "busy", "hq", nil, { hq = hqAt(1, 64000), hqPick = "car" }, 420 }, { "hqgive", "busy", "hq", nil, { hq = hqAt(1, 64000), hqPick = "give" }, 330 }, { "hqlow", "busy", "hq", nil, { hq = hqAt(1, 64000) }, 700 },
	-- The lower halves (the last number: how far the list is scrolled).
	{ "homelow", "busy", "home", nil, nil, 260 }, { "warlow", "busy", "war", nil, nil, 400 }, { "chestslow", "busy", "chests", nil, nil, 400 }, { "settingslow", "busy", "settings", nil, nil, 480 }, { "browselow", "browse", nil, nil, nil, 330 },
}
roblox.implementMethod("RemoteFunction", "InvokeServer", function(remote, op, arg)
	if remote.Name == "Social" and op == "crew" then
		return true, answer(arg)
	elseif remote.Name == "Social" and op == "hqTop" then
		local rows = {}
		for i, t in { { "Night Riders", "NITE", "💀", "#43a047", "arrows" }, { "Sunset Drifters", "SDX9", "🔥", "#e53935", "stripes" }, { "Maximum Overdrive Racing", "MAXO", "🦈", "#1e88e5", "checks" }, { "Harbor Kings", "HK", "👑", "#8e24aa" } } do
			local mine = w.crews:mine(1)
			rows[i] = { id = if i == 2 and mine then mine.crew.id else `x{i}`, name = t[1], tag = t[2], emblem = t[3], color = t[4], banner = t[5], level = 5 - i, likes = 1240 // i ^ 3, visits = 3100 // i ^ 2, shut = i == 4 or nil }
		end
		return true, { rows = rows, champ = "x1" }
	elseif remote.Name == "Social" and op == "sent" then
		return true, { gifts = {}, cards = {} }
	elseif remote.Name == "Social" and op == "invites" then
		return true, { joined = 0, reached = 0, gems = 0 }
	elseif remote.Name == "Social" and op == "players" then
		local out = {}
		for i = 2, 7 do
			out[i - 1] = { id = i, name = NAMES[i], townName = NAMES[i] .. "'s Town", level = i * 3, trophies = i * 10, helped = 0, friend = i == 4 }
		end
		return true, out
	elseif remote.Name == "Social" and op == "crewPeople" then
		return true, { people = { { id = 2, name = "Rosa", level = 6 }, { id = 5, name = NAMES[5], level = 14 } }, taken = {}, sent = { 5 } }
	elseif remote.Name == "Social" and op == "crewLadder" then
		local rows = {}
		for i = 1, 20 do
			local c = data.CARS[2 + i % 9]
			table.insert(rows, { id = i, name = NAMES[i], level = i, t = if i < 18 then 28 + i * 0.731 else nil, par = i > 9, car = if i < 18 then c.name else nil, model = c.id, pi = 300 + i })
		end
		return true, { rows = rows, fuel = data.RACE_FUEL }
	end
	return true, nil
end)
local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local Ui = emu.require(client.Ui)
local Friends = emu.require(client.Panels.Friends)
local Crew = emu.require(client.Social.Crew)
local player = Instance.new("Player")
player.UserId = 1
player:SetAttribute("CanChat", true)
Instance.new("PlayerGui").Parent = player
game:GetService("Players").LocalPlayer = player
player.Parent = game:GetService("Players")
store.useGame.setState({ coins = 50000, level = 5, cars = { { uid = "c1", model = data.CARS[2].id, upgrades = { engine = 1, turbo = 0, tires = 0, weight = 0 }, mods = {}, color = "#3a6ea5" } } })
-- (The tab opens on the shot's view: the state the menu would hold after the taps.)
local draw = Crew.draw
local want = {}
Crew.draw = function(list, kit, state)
	kit.friends = function()
		return { { id = 6, name = "Gabe", online = true, cartopia = true }, { id = 7, name = "Tess", online = true }, { id = 8, name = "Otto", online = false } }
	end
	if not state.shot then
		state.shot = true
		for k, v in want do
			state[k] = v
		end
	end
	return draw(list, kit, state)
end
local only = process.env.ONLY
local SIZES = { laptop = { 1280, 720 }, phone = { 844, 390 }, notch = { 749, 369 } }
for _, shot in SHOTS do
	if only and not table.find(only:split(","), shot[1]) then
		continue
	end
	for name, wh in SIZES do
		local W, H = wh[1], wh[2]
		SCENES[shot[2]][1]()
		want = shot[5] or SCENES[shot[2]][2] or {}
		want = table.clone(want)
		want.view, want.sub = shot[3], shot[4]
		local cam = Instance.new("Camera")
		cam.ViewportSize = Vector2.new(W, H)
		game.Workspace.CurrentCamera = cam
		local gui = Instance.new("ScreenGui")
		gui.Name = "Hud"
		gui.Parent = player.PlayerGui
		-- As the HUD lays it out (client/Hud fit).
		local sc = math.clamp(math.min(W / 1280, H / 800), 0.55, 1)
		Ui.new("Frame", { Name = "Town", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromHex("#5b6b52"), BorderSizePixel = 0, Parent = gui })
		local root = Ui.new("Frame", { Name = "Root", BackgroundTransparency = 1, Size = UDim2.fromOffset(W / sc, H / sc), Parent = gui })
		Ui.new("UIScale", { Scale = sc, Parent = root })
		local ctx = { gui = root, close = function() end, toast = function() end, setVisit = function() end, open = function() end }
		Friends.open(ctx, "clan")
		Emu.resumeWaits()
		Emu.resumeWaits()
		local scroll = tonumber(process.env.SCROLL) or shot[6]
		local list = root:FindFirstChild("List", true)
		if scroll and list then
			list.CanvasPosition = Vector2.new(0, scroll)
		end
		fs.writeFile(`build/crew-{shot[1]}-{name}-gui.json`, serde.encode("json", { nodes = Gui.dump(gui, W, H), bubbles = {} }))
		gui:Destroy()
		Emu.resumeWaits()
	end
end
-- The invite's pop-up over the town (client/CrewInvites).
if not only or table.find(only:split(","), "popup") then
	local Invites = emu.require(client.CrewInvites)
	for name, wh in SIZES do
		for shot, inv in { popup = { name = "Sunset Drifters", byName = "Rosa", emblem = "🔥", color = "#e53935" }, popuplong = { name = "Maximum Overdrive Racing", byName = "Maximilian the Great", emblem = "🏁", color = data.CLAN_COLORS[5] } } do
			local W, H = wh[1], wh[2]
			local gui = Instance.new("ScreenGui")
			gui.Name = "Hud"
			gui.Parent = player.PlayerGui
			local sc = math.clamp(math.min(W / 1280, H / 800), 0.55, 1)
			Ui.new("Frame", { Name = "Town", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromHex("#5b6b52"), BorderSizePixel = 0, Parent = gui })
			local root = Ui.new("Frame", { Name = "Root", BackgroundTransparency = 1, Size = UDim2.fromOffset(W / sc, H / sc), Parent = gui })
			Ui.new("UIScale", { Scale = sc, Parent = root })
			local c = Invites.card(root, inv, function() end)
			c.AnchorPoint, c.Position = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 70)
			fs.writeFile(`build/crew-{shot}-{name}-gui.json`, serde.encode("json", { nodes = Gui.dump(gui, W, H), bubbles = {} }))
			gui:Destroy()
		end
	end
end
-- What draws over the town, one shot each: the card a guest sees in another crew's headquarters
-- (client/CrewRow.guestPill), squads' and showdowns' cards and pill. And the squad's page.
if only and table.find(only:split(","), "over") then
	local Showdown, Squads, TeamCard = emu.require(client.Showdown), emu.require(client.Squads), emu.require(client.TeamCard)
	emu.require(client.RacewayHud).layout = function() end
	local Row = emu.require(client.CrewRow)
	local us = { name = "Sunset Drifters", tag = "SDX9", emblem = "🔥", color = "#e53935", n = 3 }
	local them = { name = "Maximum Overdrive Racing", tag = "MAXO", emblem = "🦈", color = "#1e88e5", n = 2 }
	local function scored(a, b)
		local x, y = table.clone(us), table.clone(them)
		x.pts, y.pts = a, b
		return x, y
	end
	local u2, t2 = scored(18, 14)
	local function card(o)
		return function(root)
			local c = TeamCard.draw(root, o, function() end)
			c.AnchorPoint, c.Position = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 70)
		end
	end
	local function pill(v, left)
		return function(root)
			Showdown.pill(root, v, left)
		end
	end
	local function guest(text)
		return function()
			player:SetAttribute("HQGuest", text)
			Row.guestPill()
		end
	end
	local shots = {
		guest = guest("1240|0|Sunset Drifters"),
		guestlong = guest("3|1|Maximum Overdrive Racing"),
		call = card(Squads.callCard({ kind = "race", name = "Maximilian the Great" })),
		calldepths = card(Squads.callCard({ kind = "depths", name = "Rosa" })),
		asked = card(Showdown.card({ phase = "ask", asked = true, us = us, them = them })),
		grid = card(Showdown.card({ phase = "grid", us = us, them = them })),
		pillask = pill({ phase = "ask", mine = true, us = us, them = them }, 21),
		pillgrid = pill({ phase = "grid", us = us, them = them }, 32),
		pillrace = pill({ phase = "race", on = true, us = u2, them = t2 }, 0),
		pilldone = pill({ phase = "done", won = true, coins = 5000, us = u2, them = t2 }, 0),
	}
	for name, wh in SIZES do
		for shot, draw in shots do
			local W, H = wh[1], wh[2]
			local gui = Instance.new("ScreenGui")
			gui.Name = "Cartopia"
			gui.Parent = player.PlayerGui
			local sc = math.clamp(math.min(W / 1280, H / 800), 0.55, 1)
			Ui.new("Frame", { Name = "Town", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromHex("#5b6b52"), BorderSizePixel = 0, Parent = gui })
			local root = Ui.new("Frame", { Name = "Root", BackgroundTransparency = 1, Size = UDim2.fromOffset(W / sc, H / sc), Parent = gui })
			Ui.new("UIScale", { Scale = sc, Parent = root })
			draw(root)
			Emu.resumeWaits()
			fs.writeFile(`build/crew-over{shot}-{name}-gui.json`, serde.encode("json", { nodes = Gui.dump(gui, W, H), bubbles = {} }))
			gui:Destroy()
		end
	end
end
if only and table.find(only:split(","), "squad") then
	roblox.implementMethod("Player", "GetFriendsOnline", function()
		return { { VisitorId = 90, UserName = "MiloMoves", DisplayName = "Milo", PlaceId = game.PlaceId, GameId = "other", LocationType = 4 } }
	end)
	roblox.implementMethod("Players", "GetFriendsAsync", function()
		error("offline")
	end)
	local HttpService = game:GetService("HttpService")
	local function squad(n)
		local list = {}
		for i = 1, n do
			list[i] = { id = if i == 1 then 1 else 8 + i, name = NAMES[if i == 1 then 1 else 8 + i] }
		end
		return serde.encode("json", { list = if n > 0 then list else nil, asks = {}, sent = { 3 } })
	end
	player:SetAttribute("CrewLook", "🔥|#e53935|SDX9")
	reset(true)
	for name, wh in SIZES do
		for shot, n in { squadnone = 0, squadfour = 4, squadtab = 3 } do
			local W, H = wh[1], wh[2]
			player:SetAttribute("Squad", squad(n))
			local gui = Instance.new("ScreenGui")
			gui.Name = "Hud"
			gui.Parent = player.PlayerGui
			local sc = math.clamp(math.min(W / 1280, H / 800), 0.55, 1)
			Ui.new("Frame", { Name = "Town", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromHex("#5b6b52"), BorderSizePixel = 0, Parent = gui })
			local root = Ui.new("Frame", { Name = "Root", BackgroundTransparency = 1, Size = UDim2.fromOffset(W / sc, H / sc), Parent = gui })
			Ui.new("UIScale", { Scale = sc, Parent = root })
			Friends.open({ gui = root, close = function() end, toast = function() end, setVisit = function() end, open = function() end }, if shot == "squadtab" then nil else "squad")
			Emu.resumeWaits()
			Emu.resumeWaits()
			fs.writeFile(`build/crew-{shot}-{name}-gui.json`, serde.encode("json", { nodes = Gui.dump(gui, W, H), bubbles = {} }))
			gui:Destroy()
		end
	end
end
fs.writeFile("build/crew.json", serde.encode("json", { parts = {} }))
print("ok")
