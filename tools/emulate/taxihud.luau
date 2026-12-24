--!nocheck
-- Taxi shifts on the HUD (client/Popups/Taxi): the shift card between fares, at a pickup, on a
-- ride, a group's second stop, a paid fare and END SHIFT asking; the rank cards (rank 3's title,
-- rank 5's gold light); on a laptop and a phone on its side.
--   lune run tools/emulate/taxihud.luau build/place.rbxl
--   node tools/emulate/render.mjs <web> build/taxihud.json out.png build/taxihud-<case>-<laptop|phone>-gui.json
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
local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local Ui = emu.require(client.Ui)
local player = Instance.new("Player")
Instance.new("PlayerGui").Parent = player
game:GetService("Players").LocalPlayer = player
player.Parent = game:GetService("Players")

-- The shift's attributes and a fare the way server/Jobs publishes one.
local Jobs = emu.require(game:GetService("ReplicatedStorage").Shared.Jobs)
local TaxiHud = emu.require(client.Popups.Taxi)
local Taxi = emu.require(client.Taxi)
local r = Jobs.ranks()[1]
local d = Jobs.districtOf("meridian")
local CS = emu.require(game:GetService("ReplicatedStorage").Shared.CityStreets)
local lx, lz = CS.toLocal(d, r.cx, r.cz)
local function fare(twist)
	for seed = 1, 3000 do
		math.randomseed(seed)
		local j = Jobs.make(function(n) return math.random(n) end, 4, "meridian", lx, lz, false, nil, nil)
		if j.twist == twist then
			return j
		end
	end
end
local now = game.Workspace:GetServerTimeNow()
local function view(j, phase, k, extra)
	local v = { id = j.id, twist = j.twist, rider = j.rider, from = j.from, to = j.to, dist = j.dist, limit = j.limit, landmark = j.landmark, daily = j.daily, phase = phase, k = k or 1, rideAt = now - (extra and extra.took or 20), streak = 3, bumps = extra and extra.bumps or 0, saw = false }
	return v
end
local reg = fare("regular")
local grp = fare("group")
local hurry = fare("hurry")
-- Deliveries (shared/Courier): the same card in post-office red.
local Courier = emu.require(game:GetService("ReplicatedStorage").Shared.Courier)
local dep = Courier.depots()[1]
local function delivery(kind, city)
	local dd = if city == "highvale" then Courier.depots()[2] else dep
	for seed = 1, 3000 do
		math.randomseed(seed)
		local j = Courier.make(function(n) return math.random(n) end, 7, dd.city, dd.lx, dd.lz, nil, nil)
		if j.twist == kind then
			return j
		end
	end
end
local function cview(j, phase, extra)
	local v = view(j, phase, extra and extra.k or 1, extra)
	v.kind, v.item, v.any, v.done = "courier", j.item, j.any, extra and extra.done
	return v
end
local route, food, fragile, farm = delivery("parcel"), delivery("food"), delivery("fragile"), delivery("farm", "highvale")
local STATES = {
	waiting = { shift = "meridian", job = nil, rank = 3, done = 22 },
	pickup = { shift = "meridian", job = view(hurry, "pickup"), rank = 3, done = 22 },
	ride = { shift = "meridian", job = view(reg, "ride", 1, { took = 22 }), rank = 3, done = 22 },
	group = { shift = "meridian", job = view(grp, "ride", 2, { took = 60, bumps = 1 }), rank = 3, done = 22 },
	paid = "paid",
	ask = "ask",
	rankup = "card",
	rankup5 = "card",
	cwaiting = { shift = "meridian", kind = "courier", job = nil, rank = 1, done = 0, crank = 2, cdone = 9 },
	cpickup = { shift = "highvale", kind = "courier", job = cview(farm, "pickup"), crank = 2, cdone = 9 },
	croute = { shift = "meridian", kind = "courier", job = cview(route, "ride", { took = 30, k = 3, done = { 1, 2 } }), crank = 2, cdone = 9 },
	cfood = { shift = "meridian", kind = "courier", job = cview(food, "ride", { took = 25 }), crank = 2, cdone = 9 },
	cfragile = { shift = "meridian", kind = "courier", job = cview(fragile, "ride", { took = 20, bumps = 2 }), crank = 2, cdone = 9 },
	cpaid = "cpaid",
	crankup = "card",
	crankup5 = "card",
	rankup2 = "card",
	rankup7 = "card",
	crankup10 = "card",
}
local SIZES = { laptop = { 1280, 720 }, phone = { 844, 390 } }
for case, st in STATES do
	for name, wh in SIZES do
		local W, H = wh[1], wh[2]
		if not game.Workspace.CurrentCamera then
			game.Workspace.CurrentCamera = Instance.new("Camera")
		end
		game.Workspace.CurrentCamera.ViewportSize = Vector2.new(W, H)
		local gui = Instance.new("ScreenGui")
		gui.Name = "Cartopia"
		gui.Parent = player.PlayerGui
		local sc = math.clamp(math.min(W / 1280, H / 800), 0.66, 1)
		local root = Ui.new("Frame", { Name = "Root", BackgroundTransparency = 1, Size = UDim2.fromOffset(W / sc, H / sc), Parent = gui })
		Ui.new("UIScale", { Scale = sc, Parent = root })
		pcall(function() root.AbsoluteSize = Vector2.new(W, H) end)
		local ctx = { gui = root, open = function() end, toast = function() end, close = function() end }
		if st == "card" then
			if case == "rankup" then
				TaxiHud._rankCard(ctx, { ranked = 3, rank = 3, title = "City Cabbie" }, function() end)
			elseif case == "crankup" then
				TaxiHud._rankCard(ctx, { ranked = 3, rank = 3, title = "Parcel Pro", kind = "courier" }, function() end)
			elseif case == "rankup2" then
				TaxiHud._rankCard(ctx, { ranked = 2, rank = 2, rankGems = 25 }, function() end)
			elseif case == "rankup7" then
				TaxiHud._rankCard(ctx, { ranked = 7, rank = 7, skin = "checkeredcab" }, function() end)
			elseif case == "crankup10" then
				TaxiHud._rankCard(ctx, { ranked = 10, rank = 10, car = "parcelrocket", title = "Courier King", kind = "courier" }, function() end)
			elseif case == "crankup5" then
				TaxiHud._rankCard(ctx, { ranked = 5, rank = 5, light = true, kind = "courier" }, function() end)
			else
				TaxiHud._rankCard(ctx, { ranked = 5, rank = 5, light = true }, function() end)
			end
		else
			local card = TaxiHud.make(root, ctx)
			if st == "paid" then
				card.update(STATES.ride)
				card.paid({ coins = 624, xp = 25, gems = 0, tip = 200, stars = 5, rider = reg.rider, story = Jobs.storyLine(Jobs.BY_RIDER[reg.rider], 1), done = 23 })
				card.update({ shift = "meridian", job = nil, rank = 3, done = 23 })
			elseif st == "cpaid" then
				card.update(STATES.cfood)
				card.paid({ kind = "courier", twist = "parcel", item = route.item, coins = 1350, xp = 50, gems = 0, tip = 450, stars = 5, drops = #route.to, of = #route.to, done = 10 })
				card.update({ shift = "meridian", kind = "courier", job = nil, crank = 2, cdone = 10 })
			elseif st == "ask" then
				card.update(STATES.ride)
				card._ask("end")
				card.update(STATES.ride)
			else
				card.update(st)
			end
		end
		Emu.resumeWaits()
		for _, dd in gui:GetDescendants() do
			if dd:IsA("UIScale") and dd.Parent ~= root and dd.Parent.Name ~= "JackpotFit" then
				dd.Scale = 1
			end
		end
		fs.writeFile(`build/taxihud-{case}-{name}-gui.json`, serde.encode("json", { nodes = Gui.dump(gui, W, H), bubbles = {} }))
		gui:Destroy()
		Emu.resumeWaits()
	end
end
fs.writeFile("build/taxihud.json", serde.encode("json", { parts = {} }))
print("ok")
