--!nocheck
-- Every bubble the town view draws over buildings and cars, in one picture: the business ones
-- (client/Jobs: fuel, night, clearing, timer, coin, tick), Rusty's three (client/RescueBadge), the
-- four visitors' (client/VisitorCar), the arcade's (client/Popups/ArcadeBadge), the broken-down cars' (client/Popups/FlatBadge) and the helping
-- hand over a business in a friend's town (client/Popups/Visit). Fails if
-- any isn't plain white (Kegan, 2026-12-29: "make them all white backgrounds").
--
--   lune run tools/emulate/townbubbles.luau build/place.rbxl
--   node tools/emulate/render.mjs <web> build/townbubbles.json out.png build/townbubbles-gui.json
--   (SIZE=844x390 on both for a phone on its side)
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Instance, Vector3, Vector2, CFrame, Color3 = roblox.Instance, roblox.Vector3, roblox.Vector2, roblox.CFrame, roblox.Color3
local Emu = require("./roblox")
local Gui = require("./gui")
pcall(roblox.implementMethod, "Players", "GetPlayerByUserId", function()
	return nil
end)
local W, H = 1280, 800
if process.env.SIZE then
	W, H = tonumber(string.match(process.env.SIZE, "^(%d+)")), tonumber(string.match(process.env.SIZE, "x(%d+)$"))
end
local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local NOW = math.floor(game:GetService("Workspace"):GetServerTimeNow() * 1000)
local RS = game:GetService("ReplicatedStorage")
local remotes = Instance.new("Folder")
remotes.Name = "Cartopia"
for _, n in { "Act", "Race", "Crate", "Arcade", "Meshes", "Social", "WebLink", "Visitor" } do
	local r = Instance.new("RemoteFunction")
	r.Name = n
	r.Parent = remotes
end
for _, n in { "Town", "Kart", "LevelPicture" } do
	local r = Instance.new("RemoteEvent")
	r.Name = n
	r.Parent = remotes
end
remotes.Parent = RS
local player = Instance.new("Player")
local playerGui = Instance.new("PlayerGui")
playerGui.Parent = player
game:GetService("Players").LocalPlayer = player
player.Parent = game:GetService("Players")
local cam = game.Workspace.CurrentCamera or Instance.new("Camera")
game.Workspace.CurrentCamera = cam
cam.ViewportSize = Vector2.new(W, H)
cam.FieldOfView = 40
do
	local from = Vector3.new(0, 230, 290)
	local look = (-from).Unit
	local right = look:Cross(Vector3.new(0, 1, 0)).Unit
	cam.CFrame = CFrame.fromMatrix(from, right, right:Cross(look), -look)
end

local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local Ui = emu.require(client.Ui)
local store = emu.require(RS.Shared.Game.store)
local data = emu.require(RS.Shared.Game.data)
local Town = emu.require(client.Town)
local Jobs = emu.require(client.Jobs)
local RescueBadge = emu.require(client.RescueBadge)
local VisitorCar = emu.require(client.VisitorCar)
local Visitors = emu.require(client.Visitors)
local FlatBadge = emu.require(client.Popups.FlatBadge)

local screen = Instance.new("ScreenGui")
screen.Name = "Cartopia"
screen.Parent = playerGui
local root = Ui.new("Frame", { Name = "Root", BackgroundTransparency = 1, Size = roblox.UDim2.fromScale(1, 1), Parent = screen })
local ctx = { gui = root, open = function() end, toast = function() end, close = function() end }

-- A stand for each bubble: a plain block, six to a row.
local town = Instance.new("Folder")
town.Name = "Player1"
town:SetAttribute("Owner", 77)
town:SetAttribute("Origin", Vector3.zero)
local towns = Instance.new("Folder")
towns.Name = "Towns"
towns.Parent = game.Workspace
town.Parent = towns
local list = Instance.new("Folder")
list.Name = "Buildings"
list.Parent = town
Town.folder = function()
	return town
end
local slot = 0
local function stand(uid)
	local m = Instance.new("Model")
	m.Name = uid
	m:SetAttribute("Uid", uid)
	local p = Instance.new("Part")
	p.Name = "Hit"
	p.Size = Vector3.new(12, 8, 12)
	p.Color = Color3.fromHex("#a05a4a")
	p.CFrame = CFrame.new((slot % 6 - 2.5) * 54, 4, (slot // 6 - 1.75) * 84)
	p.Position = p.CFrame.Position -- (Lune keeps the two apart)
	p.Parent = m
	m.PrimaryPart = p
	m.Parent = list
	slot += 1
	return m
end

local obstacle, night
for _, d in data.BUILDINGS do
	if d.jobSeconds and not data.isOpen(d, NOW) then
		night = night or d.id
	end
end
for _, d in data.OBSTACLES or data.BUILDINGS do
	if d.kind == "obstacle" and d.jobSeconds then
		obstacle = obstacle or d.id
	end
end
local buildings = {}
local function business(uid, def, jobEndsAt)
	stand(uid)
	table.insert(buildings, { uid = uid, def = def, x = slot * 8, z = 0, rot = 0, level = 1, jobEndsAt = jobEndsAt })
end
business("fuel", "pizza", nil)
business("timer", "pizza", NOW + 5000)
business("long", "pizza", NOW + 750000)
business("coin", "pizza", NOW - 1)
if night then
	business("night", night, nil)
end
if obstacle then
	business("clear", obstacle, nil)
	business("cleared", obstacle, NOW - 1)
end
-- The arcade's joystick, standing on each of its job bubbles.
business("arcade", "arcade", nil)
business("arcade-busy", "arcade", NOW + 90000)
business("arcade-ready", "arcade", NOW - 1)
print("night", night, "obstacle", obstacle)
store.useGame.setState({ tutorial = 99, buildings = buildings, cars = {} })
Jobs.start(screen)
Jobs.refresh()
local ArcadeBadge = emu.require(client.Popups.ArcadeBadge)
coroutine.resume(coroutine.create(function()
	ArcadeBadge.start(ctx)
end))

-- The one-at-a-time bubbles: each made by the game, then kept as a copy on its own stand.
local kept = Instance.new("Folder")
kept.Name = "Kept"
kept.Parent = playerGui
local function keep(gui)
	assert(gui, "the game made no bubble")
	local c = gui:Clone()
	c.Parent = kept
	c.Adornee = gui.Adornee
end
RescueBadge.start(playerGui)
for _, r in { { "find", nil }, { "working", NOW + 200000 }, { "ready", NOW - 1 } } do
	local m = stand(`rescue-{r[1]}`)
	store.useGame.setState({ buildings = { { uid = m.Name, def = "rescue", x = 0, z = 0, rot = 0 } }, restoring = if r[2] then { uid = "r", model = "bug", endsAt = r[2] } else nil })
	RescueBadge.refresh()
	for _, g in playerGui:GetDescendants() do
		if g:IsA("BillboardGui") and g.Name == "Rescue" and g.Adornee == m.PrimaryPart and not g:IsDescendantOf(kept) then
			keep(g)
		end
	end
end
store.useGame.setState({ buildings = {} })
RescueBadge.refresh()
VisitorCar.start(ctx)
for _, kind in { "racer", "tourist", "mystery", "barn" } do
	local m = stand(`visitor-{kind}`)
	if kind == "barn" then
		store.useGame.setState({ buildings = { { uid = m.Name, def = "rescue", x = 0, z = 0, rot = 0 } } })
	else
		VisitorCar._models[`visitor:{kind}`] = m
	end
	Visitors.visitor = { id = kind, kind = kind, expiresAt = NOW + 23000 }
	VisitorCar._updateBadge(NOW)
	keep(playerGui.VisitorBadges:FindFirstChildWhichIsA("BillboardGui"))
end
Visitors.visitor = nil
VisitorCar._updateBadge(NOW)
local flat, dry = stand("flat"), stand("dry")
FlatBadge.onRoad = function()
	return { flat = flat, dry = dry }
end
store.useGame.setState({ buildings = buildings, cars = { { uid = "flat", model = "bug", flat = true }, { uid = "dry", model = "bug", lowFuel = true } } })
coroutine.resume(coroutine.create(function()
	FlatBadge.start(ctx)
end))
FlatBadge.refresh()

-- A friend's town, asking for a hand.
stand("help"):SetAttribute("Def", "gas")
emu.require(client.Popups.Visit).start(ctx)
ctx.setVisit({ host = 77, townName = "Oak Bend", level = 5, trophies = 1, cars = 2, asking = { "help" } })
for _, g in root:GetChildren() do
	g:Destroy() -- (the visit's own banner and stars: only bubbles in this picture)
end

-- Every bubble's face and tail: plain white, no gradient.
local count, bad = 0, 0
for _, g in playerGui:GetDescendants() do
	if g:IsA("BillboardGui") then
		count += 1
		for _, d in g:GetDescendants() do
			-- Without ZIndexBehavior = Sibling, Roblox draws what's in a bubble behind its white when its
			-- ZIndex is lower (the joystick went missing in Studio, 2026-12-29; previews can't show it).
			if d:IsA("GuiObject") and d.Parent:IsA("GuiObject") and not string.find(tostring(g.ZIndexBehavior), "Sibling") and d.Name ~= "Tail" and (d.ZIndex or 1) < (d.Parent.ZIndex or 1) then
				bad += 1
				print(`PROBLEM: {g.Name} {d.Parent.Name}.{d.Name} is drawn behind the bubble`)
			end
			if d:IsA("GuiObject") and ((d.Name == "Face" or d.Name == "Joystick") and not d:IsA("TextLabel") or d.Name == "Tail") then
				local grad = d:FindFirstChildOfClass("UIGradient")
				local plain = grad == nil
				if grad then
					plain = true
					for _, k in grad.Color.Keypoints do
						plain = plain and k.Value:ToHex():lower() == "ffffff"
					end
				end
				if d.BackgroundColor3:ToHex():lower() ~= "ffffff" or not plain then
					bad += 1
					print(`PROBLEM: {g.Name} {d.Parent.Name}.{d.Name} is #{d.BackgroundColor3:ToHex()}{if not plain then " with a gradient" else ""}`)
				end
			end
		end
	end
end
-- (On snow, where a white bubble has only its outline to stand out by.)
local snow = Instance.new("Part")
snow.Size = Vector3.new(900, 1, 900)
snow.CFrame = CFrame.new(0, -0.5, 0)
snow.Color = Color3.fromHex("#f3f6fa")
local parts = { Gui.partOf(snow) }
for _, d in list:GetDescendants() do
	if d:IsA("BasePart") then
		table.insert(parts, Gui.partOf(d))
	end
end
fs.writeFile("build/townbubbles.json", serde.encode("json", { parts = parts, camera = { from = { 0, 230, 290 }, at = { 0, 0, 0 }, fov = 40 } }))
fs.writeFile("build/townbubbles-gui.json", serde.encode("json", { nodes = Gui.dump(screen, W, H), bubbles = {} }))
print(`{count} bubbles, {bad} problems`)
if bad > 0 or count < 23 then
	process.exit(1)
end
