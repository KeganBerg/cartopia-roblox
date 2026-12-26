--!nocheck
-- What the client's scripts cost every frame, module by module: starts everything client/init.client
-- starts (its first list and its LATE one) in the emulator with a real town, stands the player in
-- a few places, runs frames, and ranks each module's per-frame callbacks (ms and KB of garbage a
-- frame, and the longest single frame). Read it as a ranking: Lune isn't Roblox, and touching
-- instances is far dearer here. What it's for: finding modules that work on things nobody can see
-- (a module for one place that costs the same everywhere is one).
--
--   rojo build -o build/place.rbxl && lune run tools/perf/framecost.luau build/place.rbxl [frames] [spot,spot] [how many to list]
--
-- Spots: town, townwalk, hub, meadow, city, farms. PHONE=1 for a phone's screen. SETTLE=<frames> run first, uncounted (600).
-- TOWN=<file.json>: a town save (tools/emulate/showcase-town.json), else a level-40 test town.
local process = require("@lune/process")
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Emu = require("../emulate/roblox")
local roblox = require("@lune/roblox")
local Instance, Vector3, Vector2, CFrame = roblox.Instance, roblox.Vector3, roblox.Vector2, roblox.CFrame

local place = process.args[1] or "build/place.rbxl"
local FRAMES = tonumber(process.args[2] or "120")
local ONLY = process.args[3] ~= "all" and process.args[3] or nil
local MOST = tonumber(process.args[4] or "25")
local SETTLE = tonumber(process.env.SETTLE or "600") -- frames before counting
local PHONE = process.env.PHONE == "1"

local conns = Emu.frames
Emu.onBind = function(_, name, _prio, fn)
	table.insert(conns, { fn = fn, on = true, bound = name })
end
Emu.onUnbind = function(_, name)
	for _, c in conns do
		if c.bound == name then
			c.on = false
		end
	end
end
-- (A script waiting for a signal waits for good: none fires.)
Emu.onSignalWait = function()
	if coroutine.isyieldable() then
		coroutine.yield()
	end
end
local clock = 1765000000
_G.serverTimeNow = function()
	return clock
end
pcall(roblox.implementMethod, "Workspace", "Raycast", function() end)
pcall(roblox.implementMethod, "RunService", "IsStudio", function()
	return false
end)

-- (Signals and calls the emulator doesn't stand in for: nothing fires them here.)
local function dead()
	return { Connect = function() return { Disconnect = function() end } end, Once = function() end, Wait = function() end }
end
for _, pair in { { "Instance", "ChildRemoved" }, { "Instance", "DescendantRemoving" }, { "Instance", "AttributeChanged" }, { "Instance", "Changed" }, { "Instance", "AncestryChanged" }, { "UnreliableRemoteEvent", "OnClientEvent" }, { "ProximityPromptService", "PromptTriggered" }, { "ProximityPromptService", "PromptShown" }, { "ProximityPromptService", "PromptHidden" }, { "Player", "CharacterRemoving" }, { "Humanoid", "Seated" }, { "Humanoid", "Died" }, { "Humanoid", "StateChanged" } } do
	pcall(roblox.implementProperty, pair[1], pair[2], dead)
end
pcall(roblox.implementMethod, "ContentProvider", "PreloadAsync", function() end)
for _, m in { "GetTagged" } do
	pcall(roblox.implementMethod, "CollectionService", m, function()
		return {}
	end)
end
for _, m in { "GetInstanceAddedSignal", "GetInstanceRemovedSignal" } do
	pcall(roblox.implementMethod, "CollectionService", m, dead)
end

local emu = Emu.load(place)
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local ws = game.Workspace

local remotes = Instance.new("Folder")
remotes.Name = "Cartopia"
remotes.Parent = RS
-- Every remote the server scripts make, by name, so modules that wait for theirs go on.
for _, dir in { "src/server", "src/client" } do
	local function scan(d)
		for _, f in fs.readDir(d) do
			local p = d .. "/" .. f
			if fs.isDir(p) then
				scan(p)
			else
				local text = fs.readFile(p)
				for class, name in string.gmatch(text, 'Instance%.new%("(%a*Remote%a+)"%)[^"]-Name = "(%w+)"') do
					if not remotes:FindFirstChild(name) then
						local r = Instance.new(class)
						r.Name = name
						r.Parent = remotes
					end
				end
				for name in string.gmatch(text, 'emotes:WaitForChild%("(%w+)"') do
					if not remotes:FindFirstChild(name) then
						local r = Instance.new(if string.find(text, name .. '"[^\n]*RemoteFunction') then "RemoteFunction" else "RemoteEvent")
						r.Name = name
						r.Parent = remotes
					end
				end
			end
		end
	end
	scan(dir)
end
pcall(roblox.implementMethod, "RemoteFunction", "InvokeServer", function() end)
pcall(roblox.implementMethod, "RemoteEvent", "FireServer", function() end)

local player = Instance.new("Player")
player.Name = "Player1"
player.UserId = 1
local players = game:GetService("Players")
players.LocalPlayer = player
player.Parent = players
local pg = Instance.new("PlayerGui")
pg.Parent = player
local character = Instance.new("Model")
character.Name = "Player1"
local hrp = Instance.new("Part")
hrp.Name = "HumanoidRootPart"
hrp.Size = Vector3.new(2, 2, 1)
hrp.AssemblyLinearVelocity = Vector3.zero
hrp.AssemblyAngularVelocity = Vector3.zero
hrp.Anchored = false
hrp.Parent = character
character.PrimaryPart = hrp
local hum = Instance.new("Humanoid")
hum.Health, hum.MaxHealth, hum.HipHeight, hum.WalkSpeed, hum.Sit = 100, 100, 2, 16, false
pcall(roblox.implementProperty, "Humanoid", "FloorMaterial", function()
	return roblox.Enum.Material.Grass
end)
pcall(roblox.implementProperty, "Humanoid", "MoveDirection", function()
	return Vector3.zero
end)
hum.Parent = character
character.Parent = ws
player.Character = character
local cam = ws.CurrentCamera
cam.FieldOfView = 60
cam.ViewportSize = if PHONE then Vector2.new(844, 390) else Vector2.new(1280, 800)
if PHONE then
	local uis = game:GetService("UserInputService")
	uis.TouchEnabled, uis.KeyboardEnabled = true, false
end

-- The world and the player's town, as the server builds them.
local NOW = clock * 1000
emu.require(RS.Shared.Game.__js).setClock(function()
	return NOW
end)
local Builder = emu.require(RS.Shared.Models.Builder)
Emu.fakeMeshPacks(emu)
Builder.loadMeshes(1)
local store = emu.require(RS.Shared.Game.store)
local Towns = emu.require(SSS.Server.Towns)
local TownView = emu.require(SSS.Server.TownView)
local World = emu.require(SSS.Server.World)
TownView.sharedGround = true
local world = World.build(ws, TownView.MEADOW, function(p)
	TownView.groundTexture(p, "meadow", Vector3.new(80, 0, 80))
end, TownView.GRASS)
world:SetAttribute("Reach", 4700)
local towns = Towns.new(store, function()
	return NOW
end)
towns:open(1, nil)
towns:_with(1, function(s)
	local save = towns:save(1)
	local file = process.env.TOWN or "tools/emulate/showcase-town.json"
	local made = serde.decode("json", fs.readFile(file))
	for k, v in made.save or made do
		save[k] = v
	end
	s.loadSave(save)
end)
local folder = Instance.new("Folder")
folder.Name = "Towns"
folder.Parent = ws
local view = TownView.new(folder, "Player1", World.origin(0), 1, function() end)
view:render(towns:save(1))
World.setOwner(world, 0, 1, "P1")
pcall(Builder.useLibrary, 1)

-- (Lune parts made from a CFrame have no Position to read until it's set.)
for _, d in ws:GetDescendants() do
	if d:IsA("BasePart") then
		d.Position = d.CFrame.Position
	end
end
local made0 = os.clock()

local origin = World.origin(0)
local SPOTS = {
	{ name = "town", eye = origin + Vector3.new(0, 420, -540), look = origin, at = origin },
	{ name = "townwalk", at = origin + Vector3.new(0, 4, 0), look = origin + Vector3.new(60, 4, 0) },
	{ name = "hub", at = Vector3.new(0, 6, 120), look = Vector3.new(0, 6, 0) },
	{ name = "meadow", at = Vector3.new(700, 6, 300), look = Vector3.new(760, 6, 300) },
	{ name = "city", at = Vector3.new(-7406, 25, -7931), look = Vector3.new(-7471, 25, -8014) },
	{ name = "farms", at = Vector3.new(5600, 10, 0), look = Vector3.new(5700, 10, 0) },
}
local function stand(s)
	hrp.CFrame = CFrame.new(s.at.X, s.at.Y, s.at.Z)
	hrp.Position = s.at
	local eye = s.eye or (s.at - (s.look - s.at).Unit * 14 + Vector3.new(0, 6, 0))
	cam.CFrame = CFrame.lookAt(eye, s.look)
	cam.Focus = CFrame.new(s.at.X, s.at.Y, s.at.Z)
end
stand(SPOTS[1])

local Remote = emu.require(Client.Remote)
local save = towns:save(1)
Remote.last = { save = save, now = NOW }

-- Everything init.client starts, in its order.
local source = fs.readFile("src/client/init.client.luau")
local names = {}
for line in string.gmatch(source, "[^\n]+") do
	local name, call = string.match(line, "^%s*require%(script%.(%w+)%)%.?(%w*)")
	if name and call ~= "" then
		table.insert(names, { name, call })
	end
end
local late = string.match(source, "local LATE = {(.-)\n}")
for name in string.gmatch(late, '\n%s*"(%w+)"') do
	table.insert(names, { name, "start" })
end
local failed = {}
for _, n in names do
	local t0 = os.clock()
	if process.env.VERBOSE == "1" then
		print("starting " .. n[1])
	end
	local ok, err = pcall(function()
		emu.require(Client:FindFirstChild(n[1]))[n[2]]()
	end)
	if os.clock() - t0 > 1 then
		print(string.format("slow to start: %s %.1f s", n[1], os.clock() - t0))
	end
	if not ok then
		table.insert(failed, n[1] .. ": " .. string.sub(tostring(err), 1, 160))
	end
end
print(string.format("started %d of %d modules in %.0f s", #names - #failed, #names, os.clock() - made0))
for _, f in failed do
	print("  not started: " .. f)
end

local function owner(c)
	local src = debug.info(c.fn, "s") or "?"
	local line = debug.info(c.fn, "l") or 0
	return (string.match(src, "Client%.([%w%.]+)") or src) .. ":" .. line
end

local dt = 1 / 60
for _, s in SPOTS do
	if ONLY and not table.find(string.split(ONLY, ","), s.name) then
		continue
	end
	stand(s)
	-- (Everywhere but the town view the player's on foot: else the town camera takes the view back.)
	pcall(function()
		emu.require(Client.TownCamera).setWalking(s.eye == nil, true)
	end)
	stand(s)
	for k = 1, SETTLE + FRAMES do
		-- (The first frames let things settle: what the place builds isn't its standing cost.)
		if k == SETTLE + 1 then
			for _, c in conns do
				c.t, c.kb, c.worst = 0, 0, 0
			end
		end
		clock += dt
		NOW = clock * 1000
		for i = 1, #conns do
			local c = conns[i]
			if c.on then
				local m0, t0 = gcinfo(), os.clock()
				local ok, err = pcall(c.fn, dt)
				local t = os.clock() - t0
				c.t = (c.t or 0) + t
				c.kb = (c.kb or 0) + math.max(0, gcinfo() - m0)
				c.worst = math.max(c.worst or 0, t)
				if not ok and not c.err then
					c.err = string.sub(tostring(err), 1, 140)
				end
			end
		end
		Emu.resumeWaits()
		if hrp.Parent then
			stand(s)
		end
	end
	local rows, all, on, kb = {}, 0, 0, 0
	for _, c in conns do
		if c.on and c.t then
			on += 1
			all += c.t
			kb += c.kb
			table.insert(rows, c)
		end
	end
	table.sort(rows, function(a, b)
		return a.t > b.t
	end)
	if process.env.VERBOSE == "1" then
		print("camera at", ws.CurrentCamera.CFrame.Position)
	end
	print(string.format("== %s%s: %.2f ms a frame (Lune), %.0f KB a frame, %d callbacks", s.name, if PHONE then " (phone)" else "", all * 1000 / FRAMES, kb / FRAMES, on))
	for i = 1, math.min(MOST, #rows) do
		local c = rows[i]
		print(string.format("  %7.3f ms  %6.1f KB  worst %6.2f  %s%s", c.t * 1000 / FRAMES, c.kb / FRAMES, c.worst * 1000, owner(c), if c.err then "   ERROR " .. string.match(c.err, "[^\n]*") else ""))
	end
end
process.exit(0)
