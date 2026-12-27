--!nocheck
-- The Social menu's screens (every tab but Crew) and the pop-ups opened from it, on a laptop, a
-- phone sideways and a phone upright, for a full server, one friend here, or nobody:
--   lune run tools/emulate/social.luau build/place.rbxl
--   node tools/emulate/render.mjs <web> build/meet.json out.png build/social-<shot>-<size>-gui.json
-- ONLY=friends,card limits the shots; SIZES_ONLY=laptop the sizes.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Instance, Vector2, UDim2, Color3 = roblox.Instance, roblox.Vector2, roblox.UDim2, roblox.Color3

local Emu = require("./roblox")
local Gui = require("./gui")
local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
game.PlaceId = 99
local RS = game:GetService("ReplicatedStorage")
local remotes = Instance.new("Folder")
remotes.Name = "Cartopia"
for _, n in { "Act", "Race", "Crate", "Arcade", "Meshes", "Social", "WebLink" } do
	local r = Instance.new("RemoteFunction")
	r.Name = n
	r.Parent = remotes
end
for _, n in { "Town", "Kart", "LevelPicture", "Duel", "Trade" } do
	local r = Instance.new("RemoteEvent")
	r.Name = n
	r.Parent = remotes
end
remotes.Parent = RS
local G = RS.Shared.Game
local data = emu.require(G.data)
local store = emu.require(G.store)
local models = {}
for _, def in data.CARS do
	table.insert(models, def.id)
	if #models >= 12 then
		break
	end
end
local function car(i)
	return { uid = `c{i}`, model = models[(i - 1) % #models + 1], upgrades = {}, mods = {}, color = "#3a6ea5", pi = 40 + i * 7 }
end

-- Who's about in each case.
local case = "full"
local function person(id, name, town, level, friend)
	return { id = id, name = name, user = name, townName = town, level = level, trophies = level * 3, cars = 4, friend = friend, helped = if id == 12 then 5 else 0 }
end
local HERE = {
	full = { person(2, "Rosa", "Rosaville", 14, true), person(11, "TurboTimothy2015", "The Very Long Town Name", 31, false), person(12, "Kai", "Kai Harbour", 23, false), person(13, "Mina", "Mina Falls", 9, false) },
	friend = { person(2, "Rosa", "Rosaville", 14, true) },
	alone = {},
}
local players = game:GetService("Players")
local rosa = Instance.new("Player")
rosa.Name = "RosaRacer"
rosa.UserId = 2
pcall(function()
	rosa.DisplayName = "Rosa"
end)
rosa.Parent = players
roblox.implementMethod("Players", "GetPlayerByUserId", function(_, id)
	return if id == 2 and case ~= "alone" then rosa else nil
end)
roblox.implementMethod("Player", "IsFriendsWith", function(_, id)
	return id == 2 or id == 3 or id == 4 or id == 5
end)
roblox.implementMethod("Player", "GetFriendsOnline", function()
	if case == "alone" then
		return {}
	end
	return {
		{ VisitorId = 2, UserName = "RosaRacer", DisplayName = "Rosa", PlaceId = 99, GameId = "here" },
		{ VisitorId = 3, UserName = "MiloMoves", DisplayName = "Milo", PlaceId = 99, GameId = "other-server" },
		{ VisitorId = 4, UserName = "AdaDrives", DisplayName = "Ada", PlaceId = 1234, GameId = "elsewhere" },
	}
end)
roblox.implementMethod("Players", "GetFriendsAsync", function()
	return {
		IsFinished = true,
		GetCurrentPage = function()
			return { { Id = 3, Username = "MiloMoves", DisplayName = "Milo" }, { Id = 4, Username = "AdaDrives", DisplayName = "Ada" }, { Id = 5, Username = "SamSpeed", DisplayName = "Sam" }, { Id = 6, Username = "Account Deleted", DisplayName = "Account Deleted" } }
		end,
	}
end)
roblox.implementMethod("SocialService", "CanSendGameInviteAsync", function()
	return true
end)

local notes = {
	{ id = 3, kind = "help", from = 2, name = "Rosa", town = "Rosaville", amount = 10 },
	{ id = 2, kind = "parts", from = 3, name = "Milo", town = "Milo Bay", amount = 5 },
	{ id = 1, kind = "fuel", from = 12, name = "Kai", town = "Kai Harbour", amount = 15 },
}
local cards = { { id = 5, card = "neon", msg = 1, name = "Rosa" }, { id = 4, card = "beach", msg = 0, name = "Milo" } }
local display = {
	{ id = 2, name = "Rosa", town = "Rosaville", level = 14, here = true, cars = { car(4), car(5), car(6) } },
	{ id = 7, name = "Maximilian the Great", town = "Maxtown", level = 23, cars = { car(7), car(8) } },
}
local function board()
	local rows = {}
	for i, d in { { 7, "Kai", "Kai Harbour", 23 }, { 2, "Rosa", "Rosaville", 14 }, { 11, "TurboTimothy2015", "The Very Long Town Name", 31 }, { 8, "Mina", "Mina Falls", 9 } } do
		table.insert(rows, { id = d[1], name = d[2], town = d[3], level = d[4], value = 1000 - i * 137, points = 90000 - i * 13370, place = i, here = d[1] == 2, crew = if i == 1 then { tag = "HK", emblem = "👑", color = "#1e88e5" } else nil })
	end
	return if case == "alone" then {} else rows
end
roblox.implementMethod("RemoteFunction", "InvokeServer", function(remote, op, arg)
	if remote.Name ~= "Social" then
		return true, nil
	end
	if op == "players" then
		return true, HERE[case]
	elseif op == "sent" then
		return true, { gifts = { ["3"] = true }, cards = {} }
	elseif op == "invites" then
		return true, if case == "full" then { joined = 3, reached = 1, gems = 100, waiting = 0 } else { joined = 0, reached = 0, gems = 0, waiting = 0 }
	elseif op == "meet" then
		return true, { displays = if case == "alone" then {} else display, likes = { ["1"] = { likes = 3 }, ["2"] = { likes = 12, liked = true }, ["7"] = { likes = 0 } } }
	elseif op == "leaders" then
		return true, { rows = board(), mine = 214 }
	elseif op == "topTowns" then
		local R = emu.require(game:GetService("ServerScriptService").Server.Ratings)
		return true, { week = board(), hall = {}, mine = { town = "Kegan City", total = 42150, points = 1200, place = 5, depth = 100, parts = { level = 12, buildings = 88, cars = 14, keys = 3, quests = 2 }, keysTotal = 20, stars = 4.5, votes = 2, visitors = 4 }, left = 200000, prizes = R.PRIZES, points = R.POINTS, carPoints = R.CAR_POINTS }
	elseif op == "mail" then
		return true, if case == "alone" then { notes = {}, cards = cards } else { notes = notes, cards = cards }
	elseif op == "card" then
		return true, { id = arg, name = "Rosa", town = "Rosaville", level = 14, trophies = 52, raceWins = 31, bestPi = 96, cars = { car(1), car(2), car(3), car(4), car(5), car(6), car(7), car(8) }, showcase = { "c1", "c2", "c3" }, here = arg == 2, away = arg ~= 2, likes = { likes = 12 }, crew = { tag = "HK", emblem = "👑", color = "#1e88e5" } }
	elseif op == "tradeState" and case == "trading" then
		-- A trade on: one of the player's cars is over what Rosa can be given.
		return true, {
			kind = "trade",
			id = "t1",
			stage = "pick",
			me = { max = 98, ready = false, confirm = false, offer = { car(1), car(2) } },
			them = { id = 2, name = "TurboTimothy2015", max = 56, ready = true, confirm = false, offer = { car(4), car(5), car(6), car(7) } },
		}
	elseif op == "tradeState" then
		return true, { kind = "lobby", invites = if case == "alone" then {} else { { id = "q1", from = 2, name = "Rosa", left = 25 } }, players = if case == "alone" then {} else { { id = 2, name = "Rosa", level = 14, friend = true, max = 52 }, { id = 12, name = "Kai", level = 23, busy = true, max = 88 } }, max = 68 }
	end
	return false, "no"
end)
local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local Ui = emu.require(client.Ui)
local player = Instance.new("Player")
player.UserId = 1
pcall(function()
	player.DisplayName = "Kegan"
end)
Instance.new("PlayerGui").Parent = player
players.LocalPlayer = player
player.Parent = players
player:SetAttribute("PolicySharing", true)
player:SetAttribute("PolicyReady", true)
-- (The trade screen's garage reads the server's last push.)
local function owned(uid, model, tune)
	return { uid = uid, model = model, color = "#3a6ea5", upgrades = { engine = tune, turbo = tune, tires = tune, weight = tune }, mods = {} }
end
emu.require(client.Remote).last = { save = { cars = { owned("c1", "pip", 3), owned("c2", "civic", 4), owned("x1", "vette", 0), owned("x2", "gtr", 2), owned("x3", "miata", 1), owned("x4", "lambo", 0), owned("x5", "camper", 0) } } }
store.useGame.setState({ townName = "Kegan City", level = 12, cars = { car(1), car(2), car(3), car(9) }, showcase = { "c1", "c2" }, friendship = { ["2"] = 22, ["3"] = 6 } })
local Friends = emu.require(client.Panels.Friends)
local Gifts = emu.require(client.Panels.Gifts)
local Trade = emu.require(client.Panels.Trade)
local Invites = emu.require(client.Panels.Invites)
local LiveDuels = emu.require(client.LiveDuels)
local Card = emu.require(client.Social.Card)
local Postcards = emu.require(client.Social.Postcards)

local SHOTS = {
	{ "friends", "full", function(ctx) Friends.open(ctx) end },
	{ "friends-one", "friend", function(ctx) Friends.open(ctx) end },
	{ "friends-alone", "alone", function(ctx) Friends.open(ctx) end },
	{ "meet", "full", function(ctx) Friends.open(ctx, "meet") end },
	{ "meet-alone", "alone", function(ctx) Friends.open(ctx, "meet") end },
	{ "towns", "full", function(ctx) Friends.open(ctx, "towns") end },
	{ "leaders", "full", function(ctx) Friends.open(ctx, "leaders") end },
	{ "leaders-alone", "alone", function(ctx) Friends.open(ctx, "leaders") end },
	{ "card", "full", function(ctx) Card.open(ctx.gui, 2, { name = "Rosa" }, { visit = function() end, ctx = ctx }) end },
	{ "card-away", "full", function(ctx) Card.open(ctx.gui, 7, { name = "Kai" }, { visit = function() end, ctx = ctx }) end },
	{ "gifts", "full", function(ctx) Gifts.open(ctx) end },
	{ "gifts-cards", "alone", function(ctx) Gifts.open(ctx) end },
	{ "postcard", "full", function(ctx) Postcards.pick(ctx.gui, 2, "Rosa", function() end) end },
	{ "gift", "full", function(ctx) Postcards.gift(ctx.gui, 2, "Rosa", function() end) end },
	{ "trade", "full", function(ctx) Trade.open(ctx) end },
	{ "trade-on", "trading", function(ctx) Trade.open(ctx) end },
	{ "trade-alone", "alone", function(ctx) Trade.open(ctx) end },
	{ "duels", "full", function(ctx)
		LiveDuels.invites = { { id = "d1", name = "Rosa", carName = "Pocket Rocket", pi = 84, left = 40, model = models[3], color = "#e53935" } }
		LiveDuels.heardAt = os.clock()
		Invites.open(ctx)
	end },
}
local AskCard = emu.require(client.AskCard)
table.insert(SHOTS, { "ask", "full", function(ctx)
	AskCard.draw(ctx.gui, { key = "x", text = "🏁 TurboTimothy2015 wants to race you!", yes = "Race!", left = 40, stroke = Color3.fromHex("#ffc531"), sound = function() end, answer = function() end }, 40)
end })
local only = process.env.ONLY and `,{process.env.ONLY},`
local onlySize = process.env.SIZES_ONLY and `,{process.env.SIZES_ONLY},`
local SIZES = { laptop = { 1280, 720 }, sideways = { 844, 390 }, upright = { 390, 844 } }
for _, shot in SHOTS do
	if only and not only:find(`,{shot[1]},`, 1, true) then
		continue
	end
	case = shot[2]
	for name, wh in SIZES do
		if onlySize and not onlySize:find(`,{name},`, 1, true) then
			continue
		end
		local W, H = wh[1], wh[2]
		local cam = Instance.new("Camera")
		cam.ViewportSize = Vector2.new(W, H)
		game.Workspace.CurrentCamera = cam
		local gui = Instance.new("ScreenGui")
		gui.Name = "Hud"
		gui.Parent = player.PlayerGui
		-- As the HUD lays it out (client/Hud fit): one root at the web's 1280x800, scaled to the screen.
		local sc = math.clamp(math.min(W / 1280, H / 800), 0.55, 1)
		Ui.new("Frame", { Name = "Town", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromHex("#5b6b52"), BorderSizePixel = 0, Parent = gui })
		local root = Ui.new("Frame", { Name = "Root", BackgroundTransparency = 1, Size = UDim2.fromOffset(W / sc, H / sc), Parent = gui })
		Ui.new("UIScale", { Scale = sc, Parent = root })
		local ctx = { gui = root, close = function() end, toast = function() end, setVisit = function() end, open = function() end }
		local ok, err = pcall(shot[3], ctx)
		if not ok then
			print("FAILED", shot[1], err)
		end
		-- (The ask card goes by itself once time runs, so it's pictured as it comes up.)
		for _ = 1, if shot[1] == "ask" then 0 else 3 do
			Emu.resumeWaits()
		end
		fs.writeFile(`build/social-{shot[1]}-{name}-gui.json`, serde.encode("json", { nodes = Gui.dump(gui, W, H), bubbles = {} }))
		gui:Destroy()
		Emu.resumeWaits()
	end
end
fs.writeFile("build/meet.json", serde.encode("json", { parts = {} }))
print("ok")
