--!nocheck
-- The Crate Depot (client/CrateScene with client/Crates over it), played by hand frame by frame:
-- each case opens one crate with a chosen prize and is pictured at chosen seconds from the tap,
-- the real room, crate, prize and camera with the menu on top.
--
--   CASES=gold,diamond SIZES=laptop,phone TIMES=0.5,1.3,1.6,2.6 lune run tools/emulate/depot.luau build/place.rbxl
--   node tools/emulate/render.mjs <web> build/depot-<case>-<size>-<t>.json out.png build/depot-<case>-<size>-<t>-gui.json
--
-- TIMES may name "idle" (before the tap) and, for ten, "results". "done+N" is N seconds after Done, LEVEL the player's, CARS which cars are loaded. NOGUI=1 leaves the menu off, ODDS=car opens a kind's list.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Instance, Vector2, UDim2, Color3 = roblox.Instance, roblox.Vector2, roblox.UDim2, roblox.Color3
local Emu = require("./roblox")
local Gui = require("./gui")
local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")

pcall(roblox.implementMethod, "ParticleEmitter", "Emit", function() end)
pcall(roblox.implementMethod, "RemoteFunction", "InvokeServer", function()
	return true
end)
local step = nil
Emu.onBind = function(_, name, _, fn)
	if name == "CrateDepot" then
		step = fn
	end
end
Emu.onUnbind = function(_, name)
	if name == "CrateDepot" then
		step = nil
	end
end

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
remotes.Parent = RS
local player = Instance.new("Player")
Instance.new("PlayerGui").Parent = player
game:GetService("Players").LocalPlayer = player
player.Parent = game:GetService("Players")
local Policy = emu.require(RS.Shared.Policy)
for k, v in Policy.toAttributes(Policy.fromInfo({ ArePaidRandomItemsRestricted = false })) do
	player:SetAttribute(k, v)
end
for _, t in emu.require(RS.Shared.AuraTextures) do
	if t.id == 0 then
		t.id = 1
	end
end
local Builder = emu.require(RS.Shared.Models.Builder)
Builder.previewMeshes = true
emu.require(RS.Shared.IconImages).sheet = 1

-- The cars the prizes show, on the shelf as client/ModelShelf puts them.
local lib = Instance.new("Folder")
lib.Name = "ModelLibrary"
for _, kind in { "Buildings", "Cars", "Stripes" } do
	local f = Instance.new("Folder")
	f.Name = kind
	f.Parent = lib
end
lib.Parent = RS
local data = emu.require(RS.Shared.Game.data)
local wanted = string.split("civic,vette,lambo,fulmine,salon,scooter,sovereign," .. (process.env.CARS or "kreis,charger,stomper,gtr,rattler,tusker,monoposto,ringmeister,orafo,eclat,ridgeback,hotshot,shaggy,woodie,bug"), ",")
for _, id in wanted do
	local m = Builder.build(id, Color3.fromHex(data.carDef(id).colors[1]))
	if m then
		m.Name = id
		m.Parent = lib.Cars
	else
		print("no model for", id)
	end
end
emu.require(RS.Shared.Generous).apply()

local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local Ui = emu.require(client.Ui)
local Remote = emu.require(client.Remote)
local Crates = emu.require(client.Crates)
local CrateScene = emu.require(client.CrateScene)
local store = emu.require(RS.Shared.Game.store)
store.useGame.setState({ level = tonumber(process.env.LEVEL) or 30, coins = 1250000, bucks = 1840, cars = { { uid = "a", model = "civic", color = "#e53935", mods = {} } }, selectedCar = "a" })
-- OWN=1: every car the Diamond crate holds is won already.
if process.env.OWN then
	local all = { { uid = "a", model = "civic", color = "#e53935", mods = {} } }
	for _, it in emu.require(RS.Shared.GemCrates).items("diamond") do
		if it.kind == "car" then
			table.insert(all, { uid = it.id, model = it.id, color = "#e53935", mods = {} })
		end
	end
	store.useGame.setState({ cars = all })
end

local CASES = {
	street = { "street", { kind = "coins", coins = 420 } },
	jackpot = { "street", { kind = "coins", coins = 9500, jackpot = true } },
	garage = { "garage", { kind = "car", model = "vette", color = "#1e88e5", uid = "n" } },
	gold = { "gold", { kind = "car", model = "sovereign", color = "#8e24aa", uid = "n" } },
	paint = { "gold", { kind = "skin", skin = "goldleaf", part = true } },
	hat = { "gold", { kind = "hat", hat = "tophat" } },
	diamond = { "diamond", { kind = "car", model = "lambo", color = "#ffb300", uid = "n" } },
	white = { "diamond", { kind = "car", model = "fulmine", color = "#ffffff", uid = "n" } },
	card = { "diamond", { kind = "callcard", card = "goldrush" } },
	ten = { "garage", { kind = "car", model = "vette", color = "#1e88e5", uid = "n" }, ten = true },
}
local SIZES = { laptop = { 1280, 720 }, phone = { 844, 390 }, upright = { 390, 844 } }
local function list(name, default)
	return string.split(process.env[name] or default, ",")
end

local function snap(name, gui, W, H)
	local parts, lights, beams = {}, {}, {}
	local depot = game.Workspace:FindFirstChild("CrateDepot")
	for _, d in depot:GetDescendants() do
		if d:IsA("BasePart") and d.CFrame.Position.Y > 2580 and (d.Transparency < 1 or d:FindFirstChildOfClass("SurfaceGui")) then
			table.insert(parts, Gui.partOf(d))
		elseif d:IsA("Beam") and d.Enabled then
			local base = d.Attachment0.Parent.CFrame
			-- (An attachment left at its part's middle has no Position of its own in Lune.)
			local set, foot = pcall(function()
				return d.Attachment1.Position
			end)
			local a, b = base * (if set then foot else roblox.Vector3.zero), base * d.Attachment0.Position
			table.insert(beams, { from = { a.X, a.Y, a.Z }, to = { b.X, b.Y, b.Z }, width = { d.Width1, d.Width0 }, color = d.Color.Keypoints[1].Value:ToHex(), fade = { d.Transparency.Keypoints[3].Value, 1 }, glow = 1, soft = true, keys = (function()
				-- (How see-through it is along its length, from the foot up.)
				local list = {}
				for _, k in d.Transparency.Keypoints do
					table.insert(list, 1, { 1 - k.Time, k.Value })
				end
				return list
			end)() })
		elseif d:IsA("PointLight") and d.Brightness > 0.01 then
			local p = d.Parent.CFrame.Position
			-- (Roblox's lamps are far softer than three.js's at the same number.)
			table.insert(lights, { kind = "PointLight", at = { p.X, p.Y, p.Z }, color = d.Color:ToHex(), brightness = d.Brightness * 0.25, range = d.Range })
		end
	end
	local cam = game.Workspace.CurrentCamera
	local cf = cam.CFrame
	local at = cf.Position + cf.LookVector * 50
	local L = game:GetService("Lighting")
	fs.writeFile(`build/depot-{name}.json`, serde.encode("json", {
		parts = parts, lights = lights, beams = if #beams > 0 then beams else nil,
		room = { ambient = L.OutdoorAmbient:ToHex(), strength = 2.2 },
		fog = { color = "120c1c", start = 48, ["end"] = 120 },
		camera = { from = { cf.Position.X, cf.Position.Y, cf.Position.Z }, at = { at.X, at.Y, at.Z }, fov = cam.FieldOfView, near = 0.5 },
	}))
	if gui then
		fs.writeFile(`build/depot-{name}-gui.json`, serde.encode("json", { nodes = Gui.dump(gui, W, H), bubbles = {} }))
	end
	return #parts
end

for _, case in list("CASES", "street,garage,gold,diamond") do
	for _, size in list("SIZES", "laptop") do
		local W, H = SIZES[size][1], SIZES[size][2]
		local cam = Instance.new("Camera")
		cam.ViewportSize = Vector2.new(W, H)
		game.Workspace.CurrentCamera = cam
		local gui = Instance.new("ScreenGui")
		gui.Parent = player.PlayerGui
		local sc = math.clamp(math.min(W / 1280, H / 800), 0.66, 1)
		local root = Ui.new("Frame", { Name = "Root", BackgroundTransparency = 1, Size = UDim2.fromOffset(W / sc, H / sc), Parent = gui })
		Ui.new("UIScale", { Scale = sc, Parent = root })
		local panel = Ui.new("Frame", { Name = "Panel", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = root })
		Ui.new("Frame", { Name = "Header", BackgroundColor3 = Color3.fromHex("#1b1430"), Size = UDim2.new(1, 0, 0, 113), Parent = panel })
		local page = Ui.new("Frame", { Name = "Page", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 113), Size = UDim2.new(1, 0, 1, -113), Parent = panel })
		local c = CASES[case]
		local id = c[1]
		local got = { { crate = id, drop = c[2] } }
		if c.ten then
			got = {}
			for i = 1, 9 do
				got[i] = { crate = id, drop = if i % 3 == 0 then { kind = "mod", mod = "skydeck", car = "a" } elseif i % 3 == 1 then { kind = "coins", coins = 300 + i * 70 } else { kind = "dupe", model = "civic", coins = 900 } }
			end
			got[10] = { crate = id, drop = c[2] }
		end
		Remote.crate = function()
			return got
		end
		local ctx = { gui = root, close = function() end, open = function() end, toast = function() end }
		Crates.debugPick(id)
		Crates.draw(page, ctx)
		local t = 0
		local function run(to, dt)
			while t < to - 1e-6 do
				local d = math.min(dt, to - t)
				t += d
				if step then
					step(d)
				end
			end
		end
		if process.env.ODDS then
			Crates.debugOdds(process.env.ODDS)
		end
		run(2, 1 / 60)
		local tapped, t0 = false, nil
		for _, when in list("TIMES", "idle,0.4,1.0,1.4,1.8,2.6,3.6") do
			if when == "idle" then
				if process.env.SHOWN then print(CrateScene.debugShown()) end
				print(case, size, "idle", snap(`{case}-{size}-idle`, not process.env.NOGUI and gui, W, H))
			else
				if not tapped then
					tapped, t = true, 0
					Crates.debugOpen(if c.ten then 10 else 1)
				end
				-- (away+0.2: after Done on the ×10 results.)
				local off = string.match(when, "^away%+(.*)$")
				local late = if off then "4.5" else string.match(when, "^results%+?(.*)$")
				local cards = string.match(when, "^cards%+?(.*)$")
				if (late or cards) and not t0 then
					-- (×10: on to the results, all ten prizes at once.)
					for _ = 1, 10 do
						run(t + 0.1, 1 / 60)
						Crates.tenNext()
					end
					-- (results+0.4: that long after the prize cards are put away.)
					-- (cards+1: that long into the prize cards themselves.)
					if late then
						Crates.debugResults()
					end
					t0 = t
					if off then
						run(t + 4.5, 1 / 60)
						Crates.debugDone()
						t0 = t
					end
				end
				if off then late = off end
				-- (done+0.8: that long after Done is pressed, five seconds into the opening.)
				-- (again+0.8: the same after Again.)
				local again = string.match(when, "^again%+(.*)$")
				-- (next+0.2: into the second crate of a ×10 run, two seconds into the first.)
				local nxt = string.match(when, "^next%+(.*)$")
				local done = again or nxt or string.match(when, "^done%+(.*)$")
				if done and not t0 then
					run(if nxt then 2 else 5, 1 / 60)
					if nxt then Crates.tenNext() elseif again then Crates.debugAgain() else Crates.debugDone() end
					t0 = t
				end
				run(if done then t0 + tonumber(done) elseif late or cards then t0 + (tonumber(late or cards) or 4.5) else tonumber(when), 1 / 60)
				print(case, size, when, snap(`{case}-{size}-{when}`, not process.env.NOGUI and gui, W, H))
			end
		end
		Crates.reset()
		CrateScene.leave()
		gui:Destroy()
	end
end
