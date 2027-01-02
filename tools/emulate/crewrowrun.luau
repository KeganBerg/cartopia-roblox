--!nocheck
-- Crew Row as the game builds it (client/CrewRow) from what the server says: fronts, doors, rooms, show
-- cars, changes, the HANGING OUT pill. Frames are stepped by hand; any error in them is printed:
--
--   lune run tools/emulate/crewrowrun.luau build/place.rbxl

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Instance, Vector3, CFrame = roblox.Instance, roblox.Vector3, roblox.CFrame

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
			changed[v.Name] = fn
			return { Disconnect = function() end }
		end,
	}
end)
pcall(roblox.implementProperty, "Humanoid", "SeatPart", function()
	return nil
end)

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
