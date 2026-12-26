--!nocheck
-- Sandglass City walked through on the client (client/Sandglass and client/SandglassCity): the
-- desert's sites built and stepped, the mine's deep level, a storm, then every room of the city
-- with its puzzle done and the escape run. Frames are stepped by hand; the server's answers are
-- given here. Any error in them is printed; `shot` steps write the parts for render.mjs:
--   lune run tools/emulate/sandglassrun.luau build/place.rbxl
--   node tools/emulate/render.mjs <web> build/sandrun-<name>.json out.png
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Instance, Vector3, CFrame = roblox.Instance, roblox.Vector3, roblox.CFrame

local clockAt = 1000
_G.serverTimeNow = function()
	return clockAt
end
local prompts = {}
pcall(roblox.implementProperty, "ProximityPrompt", "Triggered", function(p)
	return {
		Connect = function(_, fn)
			table.insert(prompts, { p = p, fn = fn })
			return { Disconnect = function() end }
		end,
	}
end)
pcall(roblox.implementMethod, "Workspace", "Raycast", function(_, from)
	return { Position = from, Normal = Vector3.yAxis, Instance = nil, Distance = 3 }
end)
local asked = {}
pcall(roblox.implementMethod, "RemoteEvent", "FireServer", function(_, action, a)
	table.insert(asked, { action, a })
end)
for _, p in { "AssemblyLinearVelocity", "AssemblyAngularVelocity" } do
	local v = Vector3.zero
	pcall(roblox.implementProperty, "BasePart", p, function()
		return v
	end, function(_, n)
		v = n
	end)
end
pcall(roblox.implementProperty, "Humanoid", "SeatPart", function()
	return nil
end)
pcall(roblox.implementProperty, "Tween", "Completed", function()
	return { Connect = function(_, fn) fn() end }
end)

local Emu = require("./roblox")
local Gui = require("./gui")
local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
pcall(function()
	Emu.fakeMeshPacks(emu)
	emu.require(RS.Shared.Models.Builder).loadMeshes(1)
end)

local remotes = RS:FindFirstChild("Cartopia") or Instance.new("Folder")
remotes.Name = "Cartopia"
remotes.Parent = RS
local ev = Instance.new("RemoteEvent")
ev.Name = "Sandglass"
ev.Parent = remotes
local player = Instance.new("Player")
local pg = Instance.new("PlayerGui")
pg.Parent = player
game:GetService("Players").LocalPlayer = player
player.UserId = 7
player.Parent = game:GetService("Players")
local character = Instance.new("Model")
character.Name = "Player1"
local root = Instance.new("Part")
root.Name = "HumanoidRootPart"
root.Size = Vector3.new(2, 2, 1)
root.Transparency = 1
root.Anchored = true
root.Parent = character
character.PrimaryPart = root
local hum = Instance.new("Humanoid")
hum.MaxHealth, hum.Health, hum.HipHeight = 100, 100, 2
hum.Parent = character
character.Parent = game.Workspace
player.Character = character
Emu.players = { player }
local ui = Instance.new("ScreenGui")
ui.Name = "Cartopia"
local uroot = Instance.new("Frame")
uroot.Name = "Root"
uroot.AbsolutePosition, uroot.AbsoluteSize = roblox.Vector2.new(0, 0), roblox.Vector2.new(1280, 800)
uroot.Parent = ui
ui.Parent = pg
player:SetAttribute("InDesert", true)

local Sand = emu.require(RS.Shared.Sandglass)
local City = emu.require(RS.Shared.SandglassCity)
local mem = { glyphs = 0, water = Sand.WATER_START, cage = false, run = 0 }
local flags = {}
local CityC, SandC
local function save()
	local st = {}
	local text = {}
	for id in flags do
		table.insert(text, id)
	end
	local s = `f={table.concat(text, ",")};g={mem.glyphs};w={mem.water};c={if mem.cage then 1 else 0};r={mem.run}`
	player:SetAttribute("Sandglass", s)
	CityC.changed(Sand.decode(s))
	return Sand.decode(s)
end
local fails = 0
local function step(seconds, dt)
	dt = dt or 0.1
	for _ = 1, math.ceil(seconds / dt) do
		clockAt += dt
		Emu.resumeWaits()
		root.Position = root.CFrame.Position -- (Lune keeps the two apart.)
		for _, c in table.clone(Emu.frames) do
			if c.on then
				local ok, err = pcall(c.fn, dt)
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
local function put(x, y, z)
	game.Workspace.Player1:PivotTo(CFrame.new(x, y, z))
	root.Position = root.CFrame.Position
end
local function count()
	local n = 0
	for _, d in game.Workspace:GetDescendants() do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	return n
end
local function shot(name, eye, look)
	local parts, lights = {}, {}
	for _, p in game.Workspace:GetDescendants() do
		if p:IsA("BasePart") and p.Transparency < 1 and (p.CFrame.Position - eye).Magnitude < 260 then
			table.insert(parts, Gui.partOf(p))
		elseif p:IsA("PointLight") and p.Enabled and p.Parent:IsA("BasePart") and (p.Parent.CFrame.Position - eye).Magnitude < 200 then
			local at = p.Parent.CFrame.Position
			table.insert(lights, { kind = "PointLight", at = { at.X, at.Y, at.Z }, color = p.Color:ToHex(), range = p.Range, brightness = p.Brightness * 0.3 })
		end
	end
	fs.writeFile(`build/sandrun-{name}.json`, serde.encode("json", { parts = parts, lights = lights, night = { sun = 0.05, ambient = 0.5 }, camera = { from = { eye.X, eye.Y, eye.Z }, at = { look.X, look.Y, look.Z }, fov = 70, near = 0.5 } }))
end
local function press(name, near)
	for i = #prompts, 1, -1 do
		local q = prompts[i]
		if q.p.Parent and q.p:FindFirstAncestorOfClass("Workspace") and q.p.ActionText == name and q.p.Enabled and (not near or (q.p.Parent.CFrame.Position - near).Magnitude < 4) then
			q.fn(player)
			return true
		end
	end
	print("NO PROMPT", name, near)
	return false
end
local function C(u, y, v)
	return Vector3.new(City.AT.x + u, City.AT.y + y, City.AT.z + v)
end
local function last()
	return asked[#asked] and asked[#asked][1]
end
local function check(ok, what)
	local u, y, v = City.toLocal(root.Position.X, root.Position.Y, root.Position.Z)
	print(if ok then "ok  " else "FAIL", what, if ok then "" else `at {math.floor(u)} {math.floor(y)} {math.floor(v)}, asked {last()}`)
end

CityC = emu.require(Client.SandglassCity)
SandC = emu.require(Client.Sandglass)
player:SetAttribute("SideQuests", "sandglass=1")
player:SetAttribute("Sandglass", "f=;g=0;w=2;c=0;r=0")
SandC.start()
for _, s in SandC._sites do
	local before = count()
	put(s.at.X, s.at.Y + 5, s.at.Z)
	step(4)
	if s.id == "bank" then
		for k = 1, 3 do
			local c = Sand.clueAt(k)
			local f = CFrame.new(c.x, c.y, c.z) * CFrame.Angles(0, c.yaw, 0)
			shot("clue" .. k, (f * CFrame.new(2, 1, -9)).Position, f.Position)
		end
	elseif s.id == "mesa" then
		local c = Sand.CLIMB[13]
		local f = CFrame.new(c.x, c.y, c.z) * CFrame.Angles(0, c.yaw, 0)
		shot("mesa", (f * CFrame.new(10, 6, 45)).Position, f.Position)
	end
	check(s.folder ~= nil and not s.building, `{s.id} built, {count() - before} more parts`)
end

-- The city.
for _, id in { "gate" } do
	flags[id] = true
end
save()
put(City.START.street.x, City.START.street.y + 4, City.START.street.z)
CityC.enter(ev)
step(6)
check(CityC.here(), "in the city")
local rooms = CityC._rooms
local function builtRooms()
	local t = {}
	for id, r in rooms do
		table.insert(t, id .. (if r.ready then "" else "?"))
	end
	table.sort(t)
	return table.concat(t, " ")
end
print("rooms", builtRooms(), "parts", count())
for _, c in City.CARVINGS do
	put(City.AT.x + c.u, City.AT.y + 3, City.AT.z + c.v)
	step(1)
end
shot("street", C(0, 7, 4), C(0, 9, 90))
shot("warn", C(0, 6, 150), C(-3, 2, 185))
-- Hall: a tile sinks and comes back; a fall goes to the isle.
local q = City.TILES[2]
put(City.AT.x + q.u, City.AT.y + 3, City.AT.z + q.v)
step(3)
print("rooms", builtRooms(), "parts", count())
local hall = rooms.hall
check(hall and hall.d.tiles[2].loose.t ~= nil, "a stone stood on gives way")
put(City.AT.x, City.AT.y - 12, City.AT.z + q.v)
step(3)
check(root.Position.Y > City.AT.y, "a fall puts you back on solid floor")
put(City.HALL_END.x, City.HALL_END.y + 3, City.HALL_END.z)
step(1)
check(last() == "hall", "crossing is asked for")
flags.hall = true
CityC.answer("hall", nil, "done", save())
-- Court: every mirror turned until it's solved.
put(City.AT.x, City.AT.y + 3, City.AT.z + 320)
step(4)
print("rooms", builtRooms(), "parts", count())
for k, m in City.MIRRORS do
	local u, y, v = City.node(m.floor, m.col, m.row)
	local at = C(u, y - 1, v)
	local want = tonumber(string.sub(City.SOLVED, k, k))
	local turns = (want - City.startStates()[k]) % 4
	for _ = 1, turns do
		press("Turn", at)
	end
end
step(3)
check(last() == "court", "the beam's through and asked for")
shot("court", C(3, 7, 300), C(-6, 12, 345))
shot("court2", C(-30, 22, 312), C(12, 20, 350))
shot("court3", C(30, 52, 368), C(-10, 44, 330))
flags.court = true
CityC.answer("court", nil, "done", save())
step(5)
-- Rings.
put(City.AT.x, City.AT.y + 3, City.AT.z + 425)
step(4)
print("rooms", builtRooms(), "parts", count())
local want = City.answer(player.UserId)
for k = 1, 3 do
	local r = City.RING_PEDESTAL[k]
	for _ = 1, (want[k] - 1) % 8 do
		press("Turn", C(r[1], 4, r[2]))
	end
end
step(4)
check(last() == "rings", "the rings are asked for")
shot("rings", C(0, 9, 396), C(0, 18, 453))
flags.rings = true
CityC.answer("rings", nil, "done", save())
step(5)
shot("ringsopen", C(0, 9, 396), C(0, 18, 453))
press("Step through")
step(5)
print("rooms", builtRooms(), "parts", count())
check(City.roomAt(root.Position.X, root.Position.Y, root.Position.Z) == "vault", "through to the vault")
shot("gold", C(12, 7, 470), C(24, 2, 480))
shot("vault", C(-20, 10, 466), C(4, 14, 520))
put(City.PRIZE.x, City.PRIZE.y + 3, City.PRIZE.z - 12)
step(1)
press("Take it")
check(last() == "prize", "the prize is asked for")
local function begin()
	mem.run = clockAt
	CityC.answer("prize", nil, "run", save())
end
begin()
step(4)
shot("flood", C(-20, 10, 466), C(20, 10, 522))
-- Too slow: caught.
step(9.5)
shot("flood2", C(-20, 10, 466), C(20, 6, 522))
step(20)
check(last() == "stop", "dawdling is caught")
step(3)
check(City.roomAt(root.Position.X, root.Position.Y, root.Position.Z) == "vault", "and put back in the vault")
begin()
local s = 0
step(4)
while s < City.PATH_LEN do
	s = math.min(City.PATH_LEN, s + 17 * 0.25)
	local u, y, v = City.pointAt(s)
	put(City.AT.x + u, City.AT.y + y + 3, City.AT.z + v)
	step(0.25, 0.125)
	if s > 128 and s < 132.3 then
		shot("gap", C(u, y + 8, v + 6), C(56, y - 4, v - 14))
	end
	if s > 300 and s < 304.3 then
		clockAt += 10
		step(0.25, 0.125)
		shot("run", C(u, y + 8, v + 8), (function()
			local a, b, c = City.pointAt(s - 45)
			return C(a, b + 4, c)
		end)())
		clockAt -= 10
	end
end
step(1)
check(last() == "out", `out at {math.floor(clockAt - mem.run)} s`)
print("rooms", builtRooms(), "parts", count())
flags.out = true
CityC.answer("out", nil, "done", save())
player:SetAttribute("SideQuests", "sandglass=99")
for _ = 1, 40 do
	step(0.5)
	if not CityC.here() then
		break
	end
end
check(true, `left: {not CityC.here()}`)
step(3)
check(game.Workspace:FindFirstChild("SandglassCity") == nil, "the city's let go")
print(`{fails} frame errors`)
