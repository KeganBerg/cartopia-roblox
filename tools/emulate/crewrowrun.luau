--!nocheck
-- Crew Row as the game builds it (client/CrewRow) from what the server says: fronts, doors, rooms, show
-- cars, changes, the HANGING OUT pill. Frames are stepped by hand; any error in them is printed:
--
--   lune run tools/emulate/crewrowrun.luau build/place.rbxl
--
-- DECOR=1|2|3 [LEVEL=4] [SIZE=1280x720] [CAT=crew] instead draws DECORATE (client/CrewDecor) on that floor:
--   node tools/emulate/render.mjs <web> build/crewdecor.json out.png build/crewdecor-gui.json "$(cat build/crewdecor-cam.json)"

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Instance, Vector3, CFrame = roblox.Instance, roblox.Vector3, roblox.CFrame

local pressed
local prompts = {}
pcall(roblox.implementProperty, "ProximityPrompt", "Triggered", function(p)
	return {
		Connect = function(_, fn)
			table.insert(prompts, { p = p, fn = fn })
			return { Disconnect = function() end }
		end,
	}
end)
local me = 1
pcall(roblox.implementProperty, "Player", "UserId", function()
	return me
end)
local changed = {}
pcall(roblox.implementProperty, "StringValue", "Changed", function(v)
	return {
		Connect = function(_, fn)
			changed[if v.Name == "Decor" then `{v.Parent.Name}d` elseif v.Name == "Photo" then `{v.Parent.Name}p` else v.Name] = fn
			return { Disconnect = function() end }
		end,
	}
end)
pcall(roblox.implementProperty, "Humanoid", "SeatPart", function()
	return nil
end)
if process.env.DECOR then
	local function quiet()
		return { Connect = function()
			return { Connected = true, Disconnect = function() end }
		end }
	end
	for _, e in { { "Player", "CharacterRemoving" }, { "UserInputService", "TouchPinch" }, { "Player", "AncestryChanged" } } do
		pcall(roblox.implementProperty, e[1], e[2], quiet)
	end
	-- (Buttons keep what a press does, so one can be pressed.)
	pressed = {}
	pcall(roblox.implementProperty, "GuiButton", "Activated", function(b)
		return { Connect = function(_, fn)
			local id = `{#pressed + 1}`
			pressed[#pressed + 1] = fn
			b:SetAttribute("Press", id)
			return { Connected = true, Disconnect = function() end }
		end }
	end)
	pcall(roblox.implementMethod, "Workspace", "GetPartBoundsInBox", function(ws)
		local out = {}
		for _, d in ws:GetDescendants() do
			if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then
				d.Position = d.CFrame.Position
				if not pcall(function()
					return d.LocalTransparencyModifier
				end) then
					d.LocalTransparencyModifier = 0
				end
				table.insert(out, d)
			end
		end
		return out
	end)
end

local Emu = require("./roblox")
local Gui = require("./gui")
local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
Emu.fakeMeshPacks(emu)

local player = Instance.new("Player")
player.UserId = 1
Instance.new("PlayerGui").Parent = player
game:GetService("Players").LocalPlayer = player
local character = Instance.new("Model")
local root = Instance.new("Part")
root.Name = "HumanoidRootPart"
root.Transparency = 1
root.Parent = character
character.PrimaryPart = root
Instance.new("Humanoid").Parent = character
character.Parent = game.Workspace
player.Character = character
local world = game.Workspace:FindFirstChild("World") or Instance.new("Folder")
world.Name = "World"
world:SetAttribute("Reach", 4700)
world.Parent = game.Workspace

emu.require(RS.Shared.Game.clock).isNight = function()
	return process.env.NIGHT ~= nil
end
local M = emu.require(RS.Shared.CrewRow)
local function at(a, y, l)
	local x, z = M.toWorld(a, l)
	return Vector3.new(x, M.STREET_Y + y, z)
end
local function look(from, to)
	game.Workspace.CurrentCamera.CFrame = CFrame.lookAt(from, to)
	root.CFrame, root.Position = CFrame.new(from), from
end
local fails = 0
local function step(seconds, dt)
	for _ = 1, math.ceil(seconds / (dt or 0.1)) do
		Emu.resumeWaits()
		for _, c in table.clone(Emu.frames) do
			if c.on then
				local ok, err = pcall(c.fn, dt or 0.1)
				if not ok then
					fails += 1
					if fails < 4 then
						print("ERROR", err)
					end
				end
			end
		end
	end
end
local function shot(name, from, to, fov)
	local parts, lights = {}, {}
	look(from, to)
	step(1)
	emu.require(Client.InsidePeople).once(from)
	for _, p in game.Workspace:GetDescendants() do
		if p:IsA("BasePart") and (p.Transparency < 1 or p:FindFirstChildOfClass("SurfaceGui")) then
			table.insert(parts, Gui.partOf(p))
		elseif p:IsA("PointLight") and p.Parent:IsA("BasePart") and (p.Parent.CFrame.Position - to).Magnitude < 90 then
			local q = p.Parent.CFrame.Position
			table.insert(lights, { kind = "PointLight", at = { q.X, q.Y, q.Z }, color = p.Color:ToHex(), range = p.Range, brightness = p.Brightness * 0.5 })
		end
	end
	-- (Moved to the origin: the renderer's shadows and its depth are for a scene there.)
	local o = at(0, 0, 0)
	for _, p in parts do
		p.cf[1] -= o.X
		p.cf[2] -= o.Y
		p.cf[3] -= o.Z
	end
	for _, l in lights do
		l.at = { l.at[1] - o.X, l.at[2] - o.Y, l.at[3] - o.Z }
	end
	from -= o
	to -= o
	fs.writeFile(`build/crewrun-{name}.json`, serde.encode("json", { parts = parts, lights = table.move(lights, 1, math.min(#lights, 6), 1, {}), room = { ambient = "e8dccf", strength = 1.9 }, camera = { from = { from.X, from.Y, from.Z }, at = { to.X, to.Y, to.Z }, fov = fov or 65, near = 0.5 } }))
	print(name, #parts, "parts")
end

-- The library's cars: a stand-in the size of one.
emu.require(Client.ModelShelf).find = function(kind)
	if kind ~= "Cars" then
		return nil
	end
	local m, p = Instance.new("Model"), Instance.new("Part")
	p.Size = Vector3.new(9, 6, 20)
	p.CFrame = CFrame.new(0, 3, 0)
	p.Parent = m
	m.PrimaryPart = p
	return m
end
local Http = { enc = function(t)
	return serde.encode("json", t)
end }
local folder = Instance.new("Folder")
folder.Name = "CrewRow"
local values = {}
for n = 1, 6 do
	local v = Instance.new("StringValue")
	v.Name = tostring(n)
	v.Value = ""
	v.Parent = folder
	local d = Instance.new("StringValue")
	d.Name = "Decor"
	d.Value = ""
	d.Parent = v
	local ph = Instance.new("StringValue")
	ph.Name = "Photo"
	ph.Value = ""
	ph.Parent = v
	values[n] = v
end
folder.Parent = RS
local function lookOf(o)
	local look = { crew = "a", name = "Night Shift", tag = "NSH", emblem = "🦊", color = "#ff6d00", level = 4, door = "open", drivers = { { id = 1, name = "Mika", role = "leader" }, { id = 2, name = "Rowan", role = "co_leader" }, { id = 3, name = "Jules", role = "member" } }, cars = {}, war = { us = 1240, them = 980, emblem = "🐍", color = "#00c853" }, trophies = { wins = 3, goals = 5, heists = 9 } }
	for i = 1, 6 do
		look.cars[i] = { id = i, name = `Driver {i}`, car = { model = "starter", color = "#1565c0", finish = "gloss" } }
	end
	look.lift = look.cars[1].car
	for k, v in o or {} do
		look[k] = v
	end
	return look
end
local function set(n, look)
	values[n].Value = if look then Http.enc(look) else ""
	if changed[tostring(n)] then
		changed[tostring(n)](values[n].Value)
	end
end
set(1, lookOf())
set(2, lookOf({ crew = "b", name = "Harbour Kings", door = "crew", level = 2, drivers = { { id = 77, name = "Someone", role = "leader" } } }))

emu.require(Client.CrewRow).start()
local U = M.UNITS
local function spot(n, x, y, z)
	local a, l = M.toBlock(U[n], x, z)
	return at(a, y, l)
end
local function count(name)
	local top = game.Workspace:FindFirstChild("CrewRowHQs")
	local h = top and top:FindFirstChild(name)
	local out = { all = 0, cars = 0, seats = 0, slats = 0, faces = 0, notices = {}, up = 0 }
	for _, d in h and h:GetDescendants() or {} do
		if d:IsA("BasePart") then
			out.all += 1
		end
		if d.Name == "ShowCar" then
			out.cars += 1
		elseif d.Name == "ChairSeat" then
			out.seats += 1
		elseif d.Name == "Slat" then
			out.slats += 1
			out.up += if d.Transparency == 1 then 1 else 0
		elseif d.Name == "Driver" then
			out.faces += 1
		elseif d.Name == "Notice" then
			table.insert(out.notices, d:FindFirstChildWhichIsA("TextLabel", true).Text)
		end
	end
	return out
end
local function say(what)
	for n = 1, 6 do
		local c = count(`HQ{n}`)
		print(what, n, `parts {c.all}, cars {c.cars}, seats {c.seats}, slats {c.slats} ({c.up} rolled up), faces {c.faces}, {table.concat(c.notices, "/")}`)
	end
end
-- PHOTO=<people>: the crew photo over the door by itself (build/crewphoto.json), and the wall and camera.
if process.env.PHOTO then
	local n = tonumber(process.env.PHOTO)
	local P = emu.require(Client.CrewPhoto)
	-- (Roblox's avatars can't be had here: a plain figure their size.)
	P.avatar = function(id)
		local m = Instance.new("Model")
		local shirt, legs = ({ "#e53935", "#1e88e5", "#43a047", "#fdd835", "#8e24aa" })[1 + id % 5], ({ "#263238", "#3e4a5c", "#4e342e" })[1 + id % 3]
		local function b(name, x, y, w, h, d, c)
			local p = Instance.new("Part")
			p.Name, p.Size, p.CFrame, p.Color = name, Vector3.new(w, h, d), CFrame.new(x, y, 0), roblox.Color3.fromHex(c)
			p.Parent = m
			return p
		end
		local r = b("HumanoidRootPart", 0, 3, 2, 2, 1, "#ffffff")
		r.Transparency = 1
		m.PrimaryPart = r
		b("Torso", 0, 3, 2, 2, 1, shirt)
		b("Head", 0, 4.6, 1.2, 1.2, 1.2, "#e0ac69")
		b("Hair", 0, 5.2, 1.3, 0.4, 1.3, "#3b2417")
		for _, e in { -1, 1 } do
			b("Arm", e * 1.5, 3, 0.95, 2, 1, shirt)
			b("Leg", e * 0.5, 1, 0.95, 2, 1, legs)
		end
		return m
	end
	local who = {}
	for i = 1, n do
		who[i] = { id = i, name = `Driver {i}` }
	end
	local car = { model = "starter", color = "#1565c0", finish = "gloss" }
	local gui = Instance.new("SurfaceGui")
	P.draw(gui, { at = 1, who = who, cars = { car, if n > 1 then { model = "starter", color = "#e53935", finish = "gloss" } else nil } }, { color = "#ff6d00" }, emu.require(Client.CrewRow).model, function()
		return true
	end)
	step(1)
	local view = gui.Photo
	local parts = {}
	for _, d in view:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 then
			table.insert(parts, Gui.partOf(d))
		end
	end
	local pc = view:FindFirstChildOfClass("Camera")
	local cf = pc.CFrame
	local to = cf.Position + cf.LookVector * 30
	fs.writeFile("build/crewphoto.json", serde.encode("json", { parts = parts }))
	fs.writeFile("build/crewphoto-cam.json", serde.encode("json", { from = { cf.X, cf.Y, cf.Z }, at = { to.X, to.Y, to.Z }, fov = pc.FieldOfView }))
	look(spot(1, 0, 9, 40), spot(1, 0, 14, 0))
	step(8)
	shot("photowall", spot(1, -6, 9, 44), spot(1, 2, 14, 0), 70)
	shot("camera", spot(1, 9, 8, 28), spot(1, 14.5, 4.5, 19), 50)
	print(#parts, "photo parts,", fails, "errors")
	process.exit(fails)
end
if process.env.DECOR then
	local remotes = Instance.new("Folder")
	remotes.Name = "Cartopia"
	for class, names in { RemoteFunction = { "Act", "Crate", "Homes", "Meshes", "Race", "Social", "WebLink" }, RemoteEvent = { "Kart", "LevelPicture", "Town" } } do
		for _, n in names do
			local e = Instance.new(class)
			e.Name = n
			e.Parent = remotes
		end
	end
	remotes.Parent = RS
	local floor, level = tonumber(process.env.DECOR), tonumber(process.env.LEVEL) or 4
	local Rules, Decor = emu.require(RS.Shared.CrewHQ), emu.require(RS.Shared.CrewDecor)
	local hq = Rules.load({ level = level, fund = 250000 })
	local function put(i, f, x, z, r, c)
		local ok, why = Decor.change(hq, "place", { i = i, f = f, x = x, z = z, r = r, c = c }, 250)
		if not ok then
			print("doesn't go there:", i, f, x, z, why)
		end
	end
	local fund = hq.fund
	hq.fund = 1e9
	hq.items["neon-sign"] = 1
	put("rug", 1, 0, 56, 0, 6)
	put("foosball", 1, 0, 56, 0)
	put("crew-banner", 1, -15, 24, 0)
	put("crew-banner", 1, 15, 24, 0)
	put("slot-cars", 1, 0, 43, 0)
	put("punching-bag", 1, 18, 54, 0, 6)
	put("tire-stack", 1, 18, 60, 0)
	put("jukebox", 1, -20, 60, 0)
	put("crew-neon", 1, 0, 33, 0)
	put("tool-wall", 1, 0, 24, 0)
	if level >= 3 then
		put("crew-neon", 2, 8, 128, 0)
		put("plant", 2, 19, 126, 0)
	end
	if level >= 4 then
		put("jukebox", 3, 4, 30, 0)
		put("slot-cars", 3, 0, 52, 0)
		put("crew-banner", 3, 10, 12, 0)
	end
	hq.fund = fund
	local function publish()
		local short = {}
		for i, p in hq.decor do
			short[i] = { p.i, p.f, p.x, p.z, p.r, p.c }
		end
		values[1].Decor.Value = Http.enc(short)
		if changed["1d"] then
			changed["1d"]()
		end
	end
	set(1, lookOf({ level = level }))
	look(spot(1, 0, 4, 30), spot(1, 0, 4, 60))
	step(8)
	publish()
	step(4)
	emu.require(Client.Remote).social = function(op, arg)
		if op ~= "hqDecor" then
			local ok, why = Decor.change(hq, ({ hqPlace = "place", hqMove = "move", hqPaint = "paint", hqStore = "store", hqSell = "sell" })[op], arg, Rules.room(hq))
			if not ok then
				return false, why
			end
			publish()
		end
		return true, { decor = hq.decor, items = hq.items, fund = hq.fund, level = hq.level, cap = Rules.room(hq) }
	end
	emu.require(RS.Shared.Game.store).useGame.setState({ coins = 48250, bucks = 145, level = 12 })
	local W, H = string.match(process.env.SIZE or "1280x720", "(%d+)x(%d+)")
	W, H = tonumber(W), tonumber(H)
	game.Workspace.CurrentCamera.ViewportSize = roblox.Vector2.new(W, H)
	local D = emu.require(Client.CrewDecor)
	print("opened", D.go())
	local fg = player.PlayerGui:FindFirstChild("Furnish")
	assert(fg, "DECORATE didn't open")
	if floor > 1 then
		local b = fg:FindFirstChild("Floors", true):FindFirstChild(Decor.FLOORS[floor].name)
		b = if b:IsA("GuiButton") then b else b:FindFirstChildWhichIsA("GuiButton", true)
		pressed[tonumber(b:GetAttribute("Press"))]()
	end
	step(3)
	local parts = {}
	for _, d in game.Workspace:GetDescendants() do
		local _, t = pcall(function()
			return d.LocalTransparencyModifier
		end)
		if d:IsA("BasePart") and d.Transparency < 1 and t ~= 1 and d.Name ~= "HumanoidRootPart" then
			table.insert(parts, Gui.partOf(d))
		end
	end
	local cf = game.Workspace.CurrentCamera.CFrame
	local o = at(0, 0, 0)
	for _, p in parts do
		p.cf[1] -= o.X
		p.cf[2] -= o.Y
		p.cf[3] -= o.Z
	end
	local from = cf.Position - o
	local to = from + cf.LookVector * 50
	-- (CLOSE="x,y,z,tx,ty,tz;...": more cameras, from and at in the warehouse's own studs.)
	for n, v in string.split(process.env.CLOSE or "", ";") do
		local c = string.split(v, ",")
		if #c == 6 then
			local a, b = spot(1, tonumber(c[1]), tonumber(c[2]), tonumber(c[3])) - o, spot(1, tonumber(c[4]), tonumber(c[5]), tonumber(c[6])) - o
			fs.writeFile(`build/crewdecor-close{n}.json`, serde.encode("json", { from = { a.X, a.Y, a.Z }, at = { b.X, b.Y, b.Z }, fov = 45 }))
		end
	end
	fs.writeFile("build/crewdecor.json", serde.encode("json", { parts = parts }))
	fs.writeFile("build/crewdecor-gui.json", serde.encode("json", { nodes = Gui.dump(fg, W, H), bubbles = {} }))
	fs.writeFile("build/crewdecor-cam.json", serde.encode("json", { from = { from.X, from.Y, from.Z }, at = { to.X, to.Y, to.Z }, fov = game.Workspace.CurrentCamera.FieldOfView }))
	print(#parts, "parts,", fails, "errors")
	process.exit(fails)
end
look(at(0, 60, 1400), at(0, 20, 0))
step(3)
say("far off")
look(spot(1, 0, 8, -40), spot(1, 0, 6, 40))
step(8)
say("at door 1")
local one = count("HQ1")
assert(one.cars == 7 and one.up == one.slats and one.faces == 3 and one.seats > 20, "No. 1 is open and full")
assert(count("HQ2").up == 0 and count("HQ2").notices[1] == "CREW ONLY", "No. 2 stays shut")
shot("door", spot(1, 0, 9, -34), spot(1, 0, 8, 40), 75)
assert(count("HQ3").notices[1] == "YOUR CREW HERE", "No. 3 is free")
-- A war point: only the screen's parts change.
for _, d in game.Workspace.CrewRowHQs.HQ1:GetDescendants() do
	d:SetAttribute("Old", true)
end
local newLook = lookOf()
newLook.war.us = 1300
newLook.cars[2] = nil
set(1, lookOf({ war = newLook.war }))
step(3)
local fresh = 0
for _, d in game.Workspace.CrewRowHQs.HQ1:GetDescendants() do
	if d:IsA("BasePart") and not d:GetAttribute("Old") then
		fresh += 1
	end
end
print("new parts for a war point:", fresh)
assert(fresh > 0 and fresh < 12, "a war point changes its own parts only")
look(at(0, 60, 1400), at(0, 20, 0))
step(3)
say("gone again")
assert(count("HQ1").all == 0, "nothing kept from far off")
print(if fails == 0 then "no errors" else `{fails} errors`)
