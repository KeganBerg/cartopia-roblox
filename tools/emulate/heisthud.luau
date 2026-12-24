--!nocheck
-- Team heists on the HUD (client/Popups/Heist): the crew card in the lobby (the planner's START),
-- in the bank (hack, drilling, COOL, carrying a bag), after the alarm and LEAVE asking; the plan
-- card from the planning table (with a crew to join), the alarm panel's wires, and the end cards
-- (CLEAN GETAWAY!, BUSTED); on a laptop and a phone on its side.
--   lune run tools/emulate/heisthud.luau build/place.rbxl
--   node tools/emulate/render.mjs <web> build/heisthud.json out.png build/heisthud-<case>-<laptop|phone>-gui.json
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Instance, Vector2, UDim2 = roblox.Instance, roblox.Vector2, roblox.UDim2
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
for _, n in { "Town", "Kart", "LevelPicture", "Heist" } do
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

local Heists = emu.require(game:GetService("ReplicatedStorage").Shared.Heists)
local HeistHud = emu.require(client.Popups.Heist)
local now = game.Workspace:GetServerTimeNow()
local function view(extra)
	local v = {
		id = 1, heist = "corner", phase = "inside", leader = true, crew = 3, max = 4, names = { "Kegan", "Sam", "Jo" },
		lobbyUntil = now + 21, alarmAt = now + 128, alarm = false, alarmedAt = 0, bank = "Rainbow Piggy Bank", seed = 1,
		hacked = false, drill = false, progress = 0, heat = 0, vault = "closed", loaded = 0, left = 6, bags = 6, carrying = false, wanted = false,
	}
	for k, x in extra or {} do
		v[k] = x
	end
	return v
end
local STATES = {
	lobby = view({ phase = "lobby", crew = 2 }),
	lobbyjoin = view({ phase = "lobby", crew = 3, leader = false }),
	hack = view({}),
	drilling = view({ hacked = true, drill = true, progress = 0.45, heat = 0.4 }),
	cool = view({ hacked = true, drill = true, progress = 0.62, heat = 1 }),
	carry = view({ hacked = true, vault = "open", loaded = 2, left = 3, carrying = true }),
	alarm = view({ hacked = true, vault = "open", loaded = 4, left = 2, alarm = true, alarmedAt = now - 6 }),
	leave = "leave",
	plan = "plan",
	wires = "wires",
	escaped = "escaped",
	busted = "busted",
	-- The Meridian Reserve (part 2): the plan card's tabs, the loop step, the loop clock, seen.
	plan2 = "plan2",
	rhack = view({ heist = "reserve", site = "reserve", bank = "Meridian Reserve", bags = 10, left = 10, t0 = now - 20, loopUntil = 0, seen = 0 }),
	rloop = view({ heist = "reserve", site = "reserve", bank = "Meridian Reserve", bags = 10, left = 10, hacked = true, t0 = now - 40, loopUntil = 0, seen = 0 }),
	rlooped = view({ heist = "reserve", site = "reserve", bank = "Meridian Reserve", bags = 10, left = 10, hacked = true, drill = true, progress = 0.3, heat = 0.2, t0 = now - 60, loopUntil = now + 34, seen = 0 }),
	rseen = view({ heist = "reserve", site = "reserve", bank = "Meridian Reserve", bags = 10, left = 10, hacked = true, t0 = now - 50, loopUntil = 0, seen = 0.6 }),
	rescaped = "rescaped",
	-- The Diamond Exchange (part 3): three tabs (it locked, it open), the key steps, a laser.
	plan3 = "plan3",
	plan3open = "plan3open",
	ekeys = view({ heist = "diamond", site = "exchange", bank = "Diamond Exchange", crew = 2, names = { "Kegan", "Sam" }, bags = 14, left = 14, hacked = true, t0 = now - 50, keys = { false, false } }),
	ekey = view({ heist = "diamond", site = "exchange", bank = "Diamond Exchange", crew = 2, names = { "Kegan", "Sam" }, bags = 14, left = 14, hacked = true, t0 = now - 70, keys = { true, false } }),
	ecarry = view({ heist = "diamond", site = "exchange", bank = "Diamond Exchange", crew = 2, names = { "Kegan", "Sam" }, bags = 14, left = 9, loaded = 4, carrying = true, hacked = true, vault = "open", t0 = now - 90 }),
	escapedx = "escapedx",
	-- Part 4: a new title, the Gold Bag badge, the badge on the seats.
	titled = "titled",
	badged = "badged",
	goldseats = view({ phase = "lobby", crew = 3, gold = { true, false, true } }),
}
local SIZES = { laptop = { 1280, 720 }, phone = { 844, 390 } }
local only = process.args[2]
for case, st in STATES do
	if only and only ~= case then
		continue
	end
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
		pcall(function()
			root.AbsoluteSize = Vector2.new(W, H)
		end)
		local ctx = { gui = root, open = function() end, toast = function() end, close = function() end }
		if st == "plan" then
			HeistHud._planCard(ctx, {
				heists = { { id = "corner", bank = "Rainbow Piggy Bank", nextBank = 1260, coins = 1200, xp = 80, gems = 0, wait = 0, locked = false, busy = false } },
				lobbies = { { id = 7, heist = "corner", leader = "Sam", count = 2, max = 4, untilAt = now + 20 } },
			})
		elseif st == "plan2" then
			HeistHud._planCard(ctx, {
				heists = {
					{ id = "corner", bank = "Rainbow Piggy Bank", nextBank = 1260, coins = 1200, xp = 80, gems = 0, wait = 0, locked = false, busy = false },
					{ id = "reserve", bank = "Park Street", coins = 4000, xp = 160, gems = 5, wait = 0, locked = false, busy = false },
				},
				lobbies = {},
			}, 2)
		elseif st == "plan3" or st == "plan3open" then
			local open = st == "plan3open"
			HeistHud._planCard(ctx, {
				heists = {
					{ id = "corner", bank = "Rainbow Piggy Bank", nextBank = 1260, coins = 1200, xp = 80, gems = 0, wait = 0, locked = false, busy = false },
					{ id = "reserve", bank = "Park Street", coins = 4000, xp = 160, gems = 5, wait = 0, locked = false, busy = false },
					{ id = "diamond", bank = "Park Street", coins = 8400, xp = 280, gems = 15, wait = 0, locked = not open, need = if open then nil else { id = "reserve", have = 1, of = 3 }, busy = false },
				},
				lobbies = if open then { { id = 9, heist = "diamond", leader = "Sam", count = 1, max = 4, untilAt = now + 20 } } else {},
			}, 3)
		elseif st == "titled" then
			HeistHud._prizeCard(ctx, { heist = "diamond", bags = 14, total = 14, coins = 8400, xp = 280, gems = 15, crew = 2, escaped = true, title = "Diamond Hands" }, function() end)
		elseif st == "badged" then
			HeistHud._prizeCard(ctx, { heist = "reserve", bags = 10, total = 10, coins = 4000, xp = 160, gems = 5, crew = 3, escaped = true, badge = true }, function() end)
		elseif st == "escapedx" then
			HeistHud._prizeCard(ctx, { heist = "diamond", bags = 14, total = 14, coins = 8400, xp = 280, gems = 15, crew = 2, escaped = true }, function() end)
		elseif st == "rescaped" then
			HeistHud._prizeCard(ctx, { heist = "reserve", bags = 10, total = 10, coins = 4000, xp = 160, gems = 5, crew = 4, escaped = true }, function() end)
		elseif st == "wires" then
			HeistHud._wiresCard(ctx, 4711)
		elseif st == "escaped" then
			HeistHud._prizeCard(ctx, { heist = "corner", bags = 6, total = 6, coins = 1200, xp = 80, gems = 0, crew = 3, escaped = true }, function() end)
		elseif st == "busted" then
			HeistHud._prizeCard(ctx, { heist = "corner", busted = true, bags = 4, total = 6 }, function() end)
		else
			local card = HeistHud.make(root, ctx)
			if st == "leave" then
				card.update(STATES.hack)
				card._ask()
				card.update(STATES.hack)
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
		fs.writeFile(`build/heisthud-{case}-{name}-gui.json`, serde.encode("json", { nodes = Gui.dump(gui, W, H), bubbles = {} }))
		gui:Destroy()
		Emu.resumeWaits()
	end
end
fs.writeFile("build/heisthud.json", serde.encode("json", { parts = {} }))
print("ok")
