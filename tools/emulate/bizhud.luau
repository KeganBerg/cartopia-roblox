--!nocheck
-- Run your own business on the HUD (client/Business's shift panel, client/Panels/Business's menu)
-- on a laptop and a phone on its side: a cart's order half filled, a cafe's three-item order,
-- waiting for customers, walked off; the BUSINESSES menu (one owned, one locked, both to buy),
-- MANAGE and the sign card.
--   lune run tools/emulate/bizhud.luau build/place.rbxl
--   node tools/emulate/render.mjs <web> build/blank-cam.json out.png build/bizhud-<case>-<laptop|phone>-gui.json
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
for _, n in { "Act", "Race", "Crate", "Arcade", "Meshes", "Social", "WebLink", "Biz" } do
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
local Business = emu.require(client.Business)
local Panel = emu.require(client.Panels.Business)
local store = emu.require(game:GetService("ReplicatedStorage").Shared.Game.store)

-- (LETTERS=1, without the model build: the shop signs' letters as parts render.mjs finds in build/meshes.json.)
if process.env.LETTERS then
	local AM = emu.require(client.AnimalMeshes)
	local old = AM.make
	AM.make = function(p, at)
		if string.sub(p.mesh, 1, 8) ~= "letters:" then
			return old(p, at)
		end
		local q = Instance.new("MeshPart")
		q.Name, q.Anchored, q.Size, q.CFrame = p.n, true, roblox.Vector3.new(p.w, p.h, p.d), at
		q.Color, q.Material = Color3.fromHex(p.c), roblox.Enum.Material[p.m or "SmoothPlastic"]
		q:SetAttribute("Mesh", p.mesh)
		return q
	end
end

local function shop(over)
	local s = { name = "KBERGY'S DOGS", color = 1, named = true, kitchen = 2, menu = 1, decor = 3, manager = false, till = 0, stars = 4, served = 120, taken = 9000, spot = 1, stock = 24, fresh = 0 }
	for k, v in over or {} do
		s[k] = v
	end
	return s
end

local CASES = {
	cart = { view = { owned = { cart = shop() }, shift = { kind = "cart", waiting = 3, order = { "hotdog", "soda" }, served = 7, earned = 560 } }, picks = { "hotdog" } },
	cafe = { view = { owned = { cafe = shop({ name = "Bean There", color = 6 }) }, shift = { kind = "cafe", waiting = 4, order = { "boba", "coffee", "croissant" }, served = 2, earned = 250 } }, picks = { "coffee", "boba", "cookie" } },
	wait = { view = { owned = { cart = shop() }, shift = { kind = "cart", waiting = 0, served = 0, earned = 0 } } },
	away = { view = { owned = { cart = shop() }, shift = { kind = "cart", waiting = 4, order = { "fries" }, served = 3, earned = 210, away = true } } },
	diner = { view = { owned = { diner = shop({ name = "GRILL AND CHILL", color = 4 }) }, shift = { kind = "diner", waiting = 2, order = { "burger", "chips", "shake" }, served = 5, earned = 1250 } }, picks = { "chips", "shake" } },
	grill = { view = { owned = { diner = shop({ name = "GRILL AND CHILL", color = 4 }) }, shift = { kind = "diner", waiting = 2, order = { "burger", "salad" }, served = 5, earned = 1250 } }, picks = { "burger" } },
	low = { view = { owned = { cart = shop({ stock = 4 }) }, shift = { kind = "cart", waiting = 0, served = 12, earned = 900 } } },
	out = { view = { owned = { cafe = shop({ name = "Bean There", color = 6, stock = 0 }) }, shift = { kind = "cafe", waiting = 0, served = 40, earned = 5200 } } },
	dinerlow = { view = { owned = { diner = shop({ name = "GRILL AND CHILL", color = 4, stock = 3 }) }, shift = { kind = "diner", waiting = 0, served = 37, earned = 7400 } } },
	due = { view = { owned = { cafe = shop({ name = "Bean There", color = 6, stock = 0, due = 60 }) }, shift = { kind = "cafe", waiting = 0, served = 40, earned = 5200 } } },
	runcard = { run = "Drive back to KBERGY'S DOGS", view = { owned = { cart = shop() } } },
	washwait = { view = { owned = { wash = shop({ name = "SUDS AND DUDS", color = 3 }) }, shift = { kind = "wash", waiting = 0, served = 2, earned = 1300 } } },
	wash = { view = { owned = { wash = shop({ name = "SUDS AND DUDS", color = 3 }) }, shift = { kind = "wash", waiting = 1, order = { "wash" }, served = 2, earned = 1300 } } },
	washrub = { wash = { 2 }, view = { owned = { wash = shop({ name = "SUDS AND DUDS", color = 3 }) }, shift = { kind = "wash", waiting = 1, order = { "wash" }, served = 2, earned = 1300 } } },
	washdry = { wash = { 5, "dry" }, view = { owned = { wash = shop({ name = "SUDS AND DUDS", color = 3 }) }, shift = { kind = "wash", waiting = 2, order = { "wash" }, served = 6, earned = 4200 } } },
	crew = { view = { owned = { cafe = shop({ name = "Bean There", color = 6 }) }, shift = { kind = "cafe", waiting = 4, order = { "boba", "coffee" }, served = 9, earned = 1450, crew = 2 } }, picks = { "coffee" } },
	help = { view = { owned = {}, shift = { kind = "diner", waiting = 3, order = { "burger", "shake" }, served = 11, earned = 600, helping = 5, owner = "THE BIGGEST GRILLS", spot = 1, stock = 3, kitchen = 1 } }, picks = { "shake" } },
	helpwash = { view = { owned = {}, shift = { kind = "wash", waiting = 1, order = { "wash" }, served = 4, earned = 1500, helping = 5, owner = "SUDS AND DUDS", spot = 1, stock = 2, kitchen = 0 } } },
	helpwait = { view = { owned = {}, shift = { kind = "cafe", waiting = 0, served = 11, earned = 600, helping = 5, owner = "Bean There", spot = 1, stock = 2, kitchen = 0 } } },
	washlow = { view = { owned = { wash = shop({ name = "SUDS AND DUDS", color = 3, stock = 2 }) }, shift = { kind = "wash", waiting = 0, served = 18, earned = 11800 } } },
	garage = { view = { owned = { garage = shop({ name = "TORQUE TOWN", color = 7 }) }, shift = { kind = "garage", waiting = 1, order = { "rims" }, served = 3, earned = 4900 } } },
	garagewait = { view = { owned = { garage = shop({ name = "TORQUE TOWN", color = 7 }) }, shift = { kind = "garage", waiting = 0, served = 3, earned = 4900 } } },
	garagebolt = { bolt = "rims", view = { owned = { garage = shop({ name = "TORQUE TOWN", color = 7 }) }, shift = { kind = "garage", waiting = 1, order = { "rims" }, served = 3, earned = 4900 } } },
	garagefit = { bolt4 = true, view = { owned = { garage = shop({ name = "TORQUE TOWN", color = 7 }) }, shift = { kind = "garage", waiting = 1, order = { "rims" }, served = 3, earned = 4900 } } },
	dealer = { view = { owned = { dealer = shop({ name = "PRESTIGE MOTORS", color = 2 }) }, shift = { kind = "dealer", waiting = 2, order = { "hyper" }, served = 3, earned = 14800 } } },
	dealerdrive = { view = { owned = { dealer = shop({ name = "PRESTIGE MOTORS", color = 2 }) }, drive = { car = "hyper", leg = 1, done = false }, shift = { kind = "dealer", waiting = 2, order = { "hyper" }, served = 3, earned = 14800 } } },
	dealerback = { view = { owned = { dealer = shop({ name = "PRESTIGE MOTORS", color = 2 }) }, drive = { car = "hellcat", leg = 2, done = false }, shift = { kind = "dealer", waiting = 1, order = { "hellcat" }, served = 3, earned = 14800 } } },
	list6 = { menu = true, level = 35, scroll = true, view = { owned = { cart = shop(), wash = shop({ name = "SUDS AND DUDS", color = 3 }) } } },
	leasegarage = { menu = true, level = 25, arg = { kind = "garage" }, view = { owned = { cart = shop() } } },
	managegarage = { menu = true, level = 25, arg = { kind = "garage" }, view = { owned = { garage = shop({ name = "TORQUE TOWN", color = 7 }) } } },
	goals = { menu = true, level = 35, arg = { view = "goals" }, view = { owned = { cart = shop(), cafe = shop({ name = "Bean There", color = 6, stars = 5 }), wash = shop({ name = "SUDS AND DUDS", color = 3 }) }, served = 840, taken = 612000, ms = 1 + 2 + 4 } },
	goals0 = { menu = true, level = 2, arg = { view = "goals" }, view = { owned = {}, served = 0, taken = 0, ms = 0 } },
	msfirst = { ms = "first", view = { owned = {} } },
	ms250 = { ms = "taken250", view = { owned = {} } },
	msfive = { ms = "fivestar", view = { owned = {} } },
	mstycoon = { ms = "tycoon", view = { owned = {} } },
	msmagnate = { ms = "magnate", view = { owned = {} } },
	topboard = { board = true, view = { owned = {} } },
	topboard0 = { board = true, empty = true, view = { owned = {} } },
	list5 = { menu = true, level = 25, view = { owned = { cart = shop(), wash = shop({ name = "SUDS AND DUDS", color = 3 }) } } },
	list = { menu = true, level = 3, view = { owned = { cart = shop() } } },
	buy = { menu = true, level = 9, view = { owned = {} } },
	manage = { menu = true, level = 9, arg = { kind = "cart" }, view = { owned = { cart = shop() } } },
	manager = { menu = true, level = 9, arg = { kind = "cafe" }, view = { owned = { cafe = shop({ name = "Bean There", color = 6, manager = true, till = 4320, kitchen = 5, menu = 5, decor = 0 }) } } },
	sign = { menu = true, level = 9, arg = { kind = "cafe", view = "name" }, view = { owned = { cafe = shop({ name = "Bean There", color = 6 }) } } },
	signcolor = { menu = true, level = 9, arg = { kind = "cafe", view = "name", tab = "color" }, view = { owned = { cafe = shop({ name = "Night Owl Coffee", color = 2, design = "neon", symbol = "star", spot = 3 }) } } },
	signsymbol = { menu = true, level = 9, arg = { kind = "diner", view = "name", tab = "symbol" }, view = { owned = { diner = shop({ name = "GRILL AND CHILL", color = 1, design = "marquee", named = false }) } } },
	name = { menu = true, level = 9, arg = { kind = "cart", view = "name" }, view = { owned = { cart = shop({ named = false }) } } },
}
local only = process.env.CASES
local SIZES = { laptop = { 1280, 720 }, phone = { 844, 390 } }
for case, c in CASES do
	if only and not string.find(only, case, 1, true) then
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
		pcall(function() root.AbsoluteSize = Vector2.new(W, H) end)
		local ctx = { gui = root, open = function() end, toast = function() end, close = function() end }
		pcall(function()
			store.useGame.setState({ level = c.level or 9 })
		end)
		if c.ms then
			Business._view = c.view
			local Pop = emu.require(client.Popups.Business)
			Pop.milestoneCard(ctx, c.ms, function() end)
		elseif c.board then
			-- The TOP BUSINESS board's face, flat on the screen at its canvas size.
			local rem = game:GetService("ReplicatedStorage"):FindFirstChild("Cartopia") or Instance.new("Folder")
			rem.Name = "Cartopia"
			rem.Parent = game:GetService("ReplicatedStorage")
			local rows = { { n = "TurboTessa", c = 412800 }, { n = "kbergy", c = 288150 }, { n = "NoodleKing_77", c = 201400 }, { n = "Mo", c = 96300 }, { n = "SpeedyShopkeeperXL", c = 41250 }, { n = "bean", c = 9800 } }
			rem:SetAttribute("BizBoard", if c.empty then "[]" else serde.encode("json", rows))
			local holder = Instance.new("Folder")
			local m = Business._depot(holder, nil)
			Business._writeTopBoard()
			local face = m:FindFirstChild("TopBoard") :: any
			local sg = face and face:FindFirstChild("TopRows")
			local board = Ui.new("Frame", { Name = "Board", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(560, 540), BackgroundColor3 = Color3.fromHex("#14284a"), Parent = root })
			if sg then
				for _, ch in sg:GetChildren() do
					ch.Parent = board
				end
			end
		elseif c.run then
			Business._view = c.view
			Business._runCard(c.run)
		elseif c.menu then
			Business._view = c.view
			Panel.open(ctx, c.arg)
			if c.scroll then
				-- (Scrolled to its far end: the last cards.)
				local row = root:FindFirstChild("Row", true) :: ScrollingFrame?
				if row then
					row.CanvasPosition = Vector2.new(row.CanvasSize.X.Offset - 820, 0)
				end
			end
		else
			Business._view = nil
			Business._preview(ctx, c.view, c.picks)
			if c.bolt then
				-- (Two bolts in, one in the green.)
				Business._bolt(c.bolt, { true, false })
			elseif c.bolt4 then
				Business._bolt("rims", { true, true, true, true })
			end
			if c.wash then
				local BizWash = emu.require(client.BizWash)
				BizWash._advance(c.wash[1], c.wash[2])
			end
		end
		Emu.resumeWaits()
		fs.writeFile(`build/bizhud-{case}-{name}-gui.json`, serde.encode("json", { nodes = Gui.dump(gui, W, H), bubbles = {} }))
		gui:Destroy()
		Emu.resumeWaits()
	end
end
print("ok")
