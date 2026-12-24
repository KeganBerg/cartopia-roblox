--!nocheck
-- The Track Lab's builder screen (client/TrackLab) over its stage, on a laptop and a phone on its
-- side: the tray, the slots, the name, ROTATE/UNDO/BIN, the chip and TEST.
--   lune run tools/emulate/tracklab-builder.luau build/place.rbxl [case]
-- writes build/tracklab-builder.json (the stage), build/tracklab-builder-<case>-<laptop|phone>-gui.json
-- and -cam.json. Cases: lap (the sample oval, a piece picked), open (an end left open), neon.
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
for _, n in { "Town", "Kart", "LevelPicture", "TrackLab" } do
	local r = Instance.new("RemoteEvent")
	r.Name = n
	r.Parent = remotes
end
remotes.Parent = game:GetService("ReplicatedStorage")
local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local player = Instance.new("Player")
Instance.new("PlayerGui").Parent = player
game:GetService("Players").LocalPlayer = player
player.Parent = game:GetService("Players")
local TrackKit = emu.require(game:GetService("ReplicatedStorage").Shared.TrackKit)
local Lab = emu.require(client.TrackLab)
local Gui2 = Gui

local case = process.args[2] or "lap"
local SIZES = { laptop = { 1280, 720 }, phone = { 844, 390 } }
local sample = TrackKit.encode(TrackKit.sample())
local pieces = TrackKit.sample()
if case == "open" then
	table.remove(pieces, 6)
elseif case == "loop" then
	-- A loop on the far (top of the screen) straight: its hoop must clear the name pill.
	local zTop = -math.huge
	for _, q in pieces do
		if q.k == "straight" then
			zTop = math.max(zTop, q.z)
		end
	end
	local row = {}
	for i, q in pieces do
		if q.k == "straight" and q.z == zTop then
			table.insert(row, i)
		end
	end
	table.sort(row, function(a, b)
		return pieces[a].x < pieces[b].x
	end)
	local a, b = pieces[row[1]], pieces[row[2]]
	local keep = {}
	for i, q in pieces do
		if i ~= row[1] and i ~= row[2] then
			table.insert(keep, q)
		end
	end
	for _, r in { 1, 3, 0, 2 } do
		local list = table.clone(keep)
		table.insert(list, { k = "loop", x = math.min(a.x, b.x), z = zTop, r = r })
		if TrackKit.walk(list).closed then
			pieces = list
			break
		end
	end
	assert(#pieces == #keep + 1, "loop fits the top straight")
end
for _, s in { { "stand", 7, 4, 2 }, { "stand", 8, 4, 2 }, { "trees", 7, 7, 0 }, { "trees", 8, 7, 0 }, { "lights", 9, 4, 0 } } do
	table.insert(pieces, { k = s[1], x = s[2], z = s[3], r = s[4] })
end
local enc = TrackKit.encode(pieces)
local rec = {
	extra = false,
	count = 3,
	slots = {
		["1"] = { p = enc, a = 1, b = 1, th = if case == "neon" then "neon" else "raceway", ok = case == "lap", best = if case == "lap" then 41230 else nil, t = 5 },
		["2"] = { p = sample, a = 5, b = 9, th = "snow", ok = true, best = 38000, t = 1 },
	},
}
local cam = game.Workspace.CurrentCamera or Instance.new("Camera")
-- A real perspective projection (vertical field of view), for the builder's framing steps.
roblox.implementMethod("Camera", "WorldToViewportPoint", function(c, p)
	local rel = c.CFrame:PointToObjectSpace(p)
	local vs = c.ViewportSize
	local f = (vs.Y / 2) / math.tan(math.rad(c.FieldOfView) / 2)
	local d = math.max(-rel.Z, 0.01)
	return roblox.Vector3.new(vs.X / 2 + rel.X / d * f, vs.Y / 2 - rel.Y / d * f, -rel.Z), rel.Z < 0
end)
-- (No top bar here: GUI and screen coordinates match.)
pcall(roblox.implementMethod, "GuiService", "GetGuiInset", function()
	return roblox.Vector2.new(0, 0), roblox.Vector2.new(0, 0)
end)
-- CARD: the lap card on the HUD while test driving, seen from behind the car on the grid.
if case == "card" then
	game.Workspace.CurrentCamera = cam
	Lab.open()
	Lab._message({ op = "rec", rec = rec, stage = 1 })
	Emu.resumeWaits()
	local line = TrackKit.line(pieces, TrackKit.walk(pieces))
	local x0, y0, z0 = TrackKit.stage(1)
	local gx, gy, gz, dx, dz = TrackKit.at(line, -50)
	for name, wh in SIZES do
		local W, H = wh[1], wh[2]
		cam.ViewportSize = Vector2.new(W, H)
		local hud = Instance.new("ScreenGui")
		hud.Name = "Cartopia"
		hud.Parent = player.PlayerGui
		local sc = math.clamp(math.min(W / 1280, H / 800), 0.66, 1.3)
		local Ui = emu.require(client.Ui)
		local root = Ui.new("Frame", { Name = "Root", BackgroundTransparency = 1, Size = UDim2.fromOffset(W / sc, H / sc), Parent = hud })
		Ui.new("UIScale", { Scale = sc, Parent = root })
		pcall(function()
			root.AbsoluteSize = Vector2.new(W, H)
		end)
		Lab._card("0:21.48")
		Emu.resumeWaits()
		fs.writeFile(`build/tracklab-builder-card-{name}-gui.json`, serde.encode("json", { nodes = Gui2.dump(hud, W, H), bubbles = {} }))
		hud:Destroy()
	end
	fs.writeFile("build/tracklab-builder-card-cam.json", serde.encode("json", { from = { x0 + gx - dx * 30, y0 + gy + 10, z0 + gz - dz * 30 }, at = { x0 + gx + dx * 40, y0 + gy + 4, z0 + gz + dz * 40 }, fov = 70, far = 9000 }))
	local parts = {}
	for _, d in game.Workspace:FindFirstChild("TrackLabStage"):GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 then
			table.insert(parts, Gui.partOf(d))
		end
	end
	fs.writeFile("build/tracklab-builder-card.json", serde.encode("json", { parts = parts }))
	print("ok card")
	return
end
game.Workspace.CurrentCamera = cam
for name, wh in SIZES do
	local W, H = wh[1], wh[2]
	cam.ViewportSize = Vector2.new(W, H)
	Lab.open()
	Lab._message({ op = "rec", rec = rec, stage = 1 })
	Emu.resumeWaits()
	if case ~= "open" then
		Lab._tap(10, 7)
	end
	Lab._camStep()
	Emu.resumeWaits()
	local gui = player.PlayerGui:FindFirstChild("TrackLab")
	gui.Enabled = true
	local root = gui:FindFirstChild("Root")
	local sc = math.clamp(math.min(W / 1280, H / 800), 0.66, 1.3)
	root.Size = UDim2.fromOffset(W / sc, H / sc)
	root:FindFirstChildOfClass("UIScale").Scale = sc
	pcall(function()
		root.AbsoluteSize = Vector2.new(W, H)
	end)
	Emu.resumeWaits()
	-- Lay the screen out once so its pieces know where they are, then let the camera's few
	-- framing steps fit the track into the open space (as camStep does over its first frames).
	local got = {}
	Gui.onNode = function(g, n)
		table.insert(got, { g, n })
	end
	Gui.dump(gui, W, H, true)
	Gui.onNode = nil
	for _, gn in got do
		local g, n = gn[1], gn[2]
		if g:IsA("GuiObject") then
			g.AbsolutePosition = roblox.Vector2.new(n.abs[1], n.abs[2])
			g.AbsoluteSize = roblox.Vector2.new(n.abs[3], n.abs[4])
		end
	end
	for _ = 1, 60 do
		Lab._camStep()
	end
	fs.writeFile(`build/tracklab-builder-{case}-{name}-gui.json`, serde.encode("json", { nodes = Gui2.dump(gui, W, H), bubbles = {} }))
	local cf = cam.CFrame
	local at = cf.Position + cf.LookVector * 900
	fs.writeFile(`build/tracklab-builder-{case}-{name}-cam.json`, serde.encode("json", { from = { cf.Position.X, cf.Position.Y, cf.Position.Z }, at = { at.X, at.Y, at.Z }, fov = cam.FieldOfView, far = 9000 }))
	-- Close it again for the next size (fresh screen).
	Lab._message({ op = "closed" })
end
local parts = {}
local folder = game.Workspace:FindFirstChild("TrackLabStage")
if folder then
	for _, d in folder:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 then
			table.insert(parts, Gui.partOf(d))
		end
	end
end
fs.writeFile(`build/tracklab-builder-{case}.json`, serde.encode("json", { parts = parts }))
print(`ok: {#parts} parts`)
