--!nocheck
-- The Sparkplug Customs builder (client/Panels/Workshop) on a laptop and a phone on its side, at
-- each step, for a new build and a refit:
--   lune run tools/emulate/workshophud.luau build/place.rbxl
--   node tools/emulate/render.mjs <web> build/blank-cam.json out.png build/workshophud-<case>-<laptop|phone>-gui.json
-- (The workshop's cars draw only where Catalog has them: after a publish's model build, or in a
-- copy where tools/models/build.mjs --json converted their export.)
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
for _, n in { "Act", "Race", "Crate", "Arcade", "Meshes", "Social", "WebLink", "Workshop" } do
	local r = Instance.new("RemoteFunction")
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
local RS = game:GetService("ReplicatedStorage")
local CustomCars = emu.require(RS.Shared.CustomCars)
CustomCars.install(emu.require(RS.Shared.Game.data), emu.require(RS.Shared.Models.Catalog))
emu.require(RS.Shared.Models.Builder).previewMeshes = true
local Panel = emu.require(client.Panels.Workshop)

local built = { body = "coupe", roof = "f", front = "quad", back = "wing", engine = "v6", tyres = "sport", panels = "steel", name = "Blue Thunder", serial = 42, color = "#00b8d4" }
local toned = { body = "muscle", roof = "n", front = "stock", back = "clean", engine = "v8", tyres = "sport", panels = "steel", name = "Two Tone", serial = 43, color = "#7b2ff7", hood = "engine", tone = "split", color2 = "#212121" }
local rod = { body = "hotrod", roof = "n", front = "stock", back = "clean", engine = "v8", tyres = "sport", panels = "steel", name = "Hot Stuff", serial = 44, color = "#e53935", hood = "engine", tone = "none" }
local CASES = {
	new = { step = 1, view = { shelf = {}, slots = 1, built = {}, cars = {}, level = 12 } },
	front = { step = 2, view = { shelf = { ["body:coupe"] = true }, slots = 2, built = {}, cars = { { uid = "a", model = "cw:42", build = built } }, level = 12 }, uid = "a" },
	hood = { step = 3, view = { shelf = { ["body:coupe"] = true, ["hood:scoop"] = true }, slots = 2, built = {}, cars = { { uid = "a", model = "cw:42", build = built } }, level = 12 }, uid = "a" },
	hoodmod = { step = 3, view = { shelf = {}, slots = 1, built = {}, cars = { { uid = "a", model = "cw:42", build = built, mods = { "cowl" } } }, level = 12 }, uid = "a" },
	tone = { step = 9, view = { shelf = { ["body:muscle"] = true }, slots = 2, built = {}, cars = { { uid = "a", model = "cw:43", build = toned } }, level = 12 }, uid = "a" },
	newtone = { step = 9, view = { shelf = {}, slots = 1, built = {}, cars = {}, level = 5 } },
	newbodies = { step = 1, view = { shelf = {}, slots = 3, built = {}, cars = { { uid = "a", model = "cw:44", build = rod } }, level = 20 }, uid = "a" },
	back = { step = 4, view = { shelf = { ["body:coupe"] = true, ["back:wing"] = true }, slots = 2, built = {}, cars = { { uid = "a", model = "cw:42", build = built } }, level = 12 }, uid = "a" },
	roof = { step = 5, view = { shelf = {}, slots = 1, built = {}, cars = { { uid = "a", model = "cw:42", build = built } }, level = 12 }, uid = "a" },
	engine = { step = 6, view = { shelf = { ["engine:turbo4"] = true }, slots = 1, built = {}, cars = {}, level = 12 } },
	tyres = { step = 7, view = { shelf = {}, slots = 1, built = {}, cars = {}, level = 30 } },
	panels = { step = 8, view = { shelf = {}, slots = 1, built = {}, cars = {}, level = 30 } },
	name = { step = 10, view = { shelf = {}, slots = 3, built = {}, cars = { { uid = "a", model = "cw:42", build = built } }, level = 30 } },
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
		pcall(function()
			root.AbsoluteSize = Vector2.new(W, H)
		end)
		local ctx = { gui = root, open = function() end, toast = function() end, close = function() end, panel = function() return nil end }
		Panel._view = c.view
		Panel._step = c.step
		Panel.open(ctx, { uid = c.uid })
		Emu.resumeWaits()
		Emu.resumeWaits()
		fs.writeFile(`build/workshophud-{case}-{name}-gui.json`, serde.encode("json", { nodes = Gui.dump(gui, W, H), bubbles = {} }))
		gui:Destroy()
		Emu.resumeWaits()
	end
end
print("ok")
