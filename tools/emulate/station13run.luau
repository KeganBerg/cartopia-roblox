--!nocheck
-- Station 13 played through on the client (client/StationThirteen, client/StationTraps), with the real
-- rules and server/StationThirteen answering: a wrong code and the right one, a spark, a beam, a slammed
-- door, a fall, a brake pulled too soon and one pulled right, then Leroy. Frames are stepped by hand;
-- pictures are written for render.mjs:
--   lune run tools/emulate/station13run.luau build/place.rbxl
--   node tools/emulate/render.mjs <web> build/station13run-<name>.json out.png - "$(cat build/station13run-<name>.cam)"
local UID = 7
local SEED = 7717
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
local asked, answers, jumps = {}, {}, {}
pcall(roblox.implementMethod, "RemoteEvent", "FireServer", function(_, action, a)
	table.insert(asked, { action, a })
end)
pcall(roblox.implementProperty, "RemoteEvent", "OnClientEvent", function(self)
	return {
		Connect = function(_, fn)
			if self.Name == "Station13" then
				table.insert(answers, fn)
			end
			return { Disconnect = function() end }
		end,
	}
end)
pcall(roblox.implementProperty, "UserInputService", "JumpRequest", function()
	return {
		Connect = function(_, fn)
			table.insert(jumps, fn)
			return { Disconnect = function() end }
		end,
	}
end)
pcall(roblox.implementMethod, "ParticleEmitter", "Emit", function() end)
local swimming = false
pcall(roblox.implementMethod, "Humanoid", "GetState", function()
	return if swimming then roblox.Enum.HumanoidStateType.Swimming else roblox.Enum.HumanoidStateType.Running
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

-- (The empty shelf the server makes: client/ModelShelf builds the prize car onto it.)
local shelf = Instance.new("Folder")
shelf.Name = "ModelLibrary"
for _, kind in { "Cars", "Buildings", "Stripes" } do
	local f = Instance.new("Folder")
	f.Name = kind
	f.Parent = shelf
end
shelf.Parent = RS

local remotes = RS:FindFirstChild("Cartopia") or Instance.new("Folder")
remotes.Name = "Cartopia"
remotes.Parent = RS
local ev = Instance.new("RemoteEvent")
ev.Name = "Station13"
ev.Parent = remotes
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
local player = Instance.new("Player")
local pg = Instance.new("PlayerGui")
pg.Parent = player
game:GetService("Players").LocalPlayer = player
player.UserId = UID
player.Parent = game:GetService("Players")
local character = Instance.new("Model")
character.Name = "Player1"
local root = Instance.new("Part")
root.Name = "HumanoidRootPart"
root.Size = Vector3.new(2, 2, 1)
root.Transparency = 1
root.Anchored = false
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
game.Workspace:SetAttribute("LineZeroShift", 0)
local LineZero = emu.require(RS.Shared.LineZero)
clockAt = LineZero.OPENING + 1000
local Rules = emu.require(RS.Shared.StationThirteen)
local Rooms = emu.require(RS.Shared.StationRooms)
player:SetAttribute("LineZero", serde.encode("json", LineZero.view(LineZero.clean({ seed = SEED, solved = { 1, 1, 1, 1 } }), clockAt)))
local saved = {}
local server = emu.require(game:GetService("ServerScriptService").Server.StationThirteen).new({
	sideQuests = {
		state = { [UID] = saved },
		loaded = { [UID] = true },
		mark = function(_, _, key, v)
			saved[key] = v
		end,
	},
	open = function()
		return true
	end,
	seed = function()
		return SEED
	end,
})
player:SetAttribute("Station13", 0)
local log = {}
local fails = 0
-- (The emulator keeps a model's pivot apart from its root part's place: brought together again.)
local function sync(want)
	want = want or root.CFrame
	character:PivotTo(want)
	root.CFrame = want
	root.Position = want.Position
end
local function step(seconds, dt)
	dt = dt or 0.1
	for _ = 1, math.ceil(seconds / dt) do
		clockAt += dt
		Emu.resumeWaits()
		root.Position = root.CFrame.Position -- (Lune keeps the two apart.)
		do
			local p = root.CFrame.Position
			server:seen(UID, p.X, p.Y, p.Z, clockAt)
		end
		while #asked > 0 do
			local q = table.remove(asked, 1)
			local p = root.Position
			clockAt += 0.15 -- (the way there)
			local got = server:act(UID, q[1], q[2], p.X, p.Y, p.Z, clockAt)
			log[#log + 1] = `{q[1]} {q[2]} = {got}`
			player:SetAttribute("Station13", server:done(UID))
			if got ~= nil then
				for _, f in answers do
					f(q[1], q[2], got)
				end
			end
		end
		for _, c in table.clone(Emu.frames) do
			if c.on then
				local ok, err = pcall(c.fn, dt)
				sync()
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
	sync(CFrame.new(x, y, z))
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
	fs.writeFile(`build/station13run-{name}.json`, serde.encode("json", { parts = parts, lights = lights, night = { sun = 0.05, ambient = 0.5 } }))
	fs.writeFile(`build/station13run-empty.json`, serde.encode("json", { parts = {} }))
	fs.writeFile(`build/station13run-{name}.cam`, serde.encode("json", { from = { eye.X, eye.Y, eye.Z }, at = { look.X, look.Y, look.Z }, fov = 74, near = 0.3 }))
end
-- A board or a bubble of the room's, flat.
local function flat(name, child, w, h)
	local g = game.Workspace:FindFirstChild(name, true)
	local f = g:FindFirstChild(child, true):Clone()
	local s = Instance.new("ScreenGui")
	local back = Instance.new("Frame")
	back.Size = roblox.UDim2.fromScale(1, 1)
	back.BackgroundColor3 = roblox.Color3.fromHex("#59605c")
	back.Parent = s
	f.Parent = s
	s.Parent = pg
	fs.writeFile(`build/station13run-{name}-gui.json`, serde.encode("json", { nodes = Gui.dump(s, w, h), bubbles = {} }))
	s:Destroy()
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
local function at(id, u, y, v)
	local p = Rooms.at(id, u, y, v)
	return Vector3.new(p.x, p.y, p.z)
end
local function walk(id, u, y, v)
	local p = at(id, u, y + 3, v)
	put(p.X, p.Y, p.Z)
end
local function here()
	local p = root.CFrame.Position
	return Rooms.where(p.X, p.Y, p.Z)
end
local function v()
	local p = root.CFrame.Position
	return p.Z - Rooms.ROOMS[here() or "hall"].z
end
local bad = 0
local function check(ok, what)
	if not ok then
		bad += 1
	end
	print(if ok then "ok  " else "FAIL", what, if ok then "" else `at {root.CFrame.Position} in {here()}, last {log[#log]}`)
end
local Cases = emu.require(Client.Popups.LineZero)
local try, said = nil, nil
Cases.gate = function(fn)
	try = fn
end
Cases.gateSays = function(r)
	said = r
end

local S = emu.require(Client.StationThirteen)
put(0, 10, 0)
S.start()
step(0.5)
S.ride(nil)
step(4)
check(here() == "hall", "the subway rides to the ticket hall")
print("parts", count())
press("Turn the wheels")
walk("hall", 0, 0, 90)
step(0.5)
try("0000")
step(0.5)
check(said == "wrong", "a wrong code is wrong")
step(5)
try(Rules.code(Rules.hall(SEED)))
step(3)
check(said == "open" and saved["station13.hall"] == 1, "the right one opens the gate")
shot("gate", at("hall", 0, 9, 60), at("hall", 0, 8, 96))
shot("hallL", at("hall", 0, 8, 40), at("hall", -40, 8, 40))
shot("hallR", at("hall", 0, 8, 40), at("hall", 40, 8, 40))
shot("hallB", at("hall", 0, 9, 60), at("hall", 0, 9, 0))
shot("keys", at("hall", 16, 7, 78), at("hall", 16, 7, 100))
shot("lockers", at("hall", -16, 7, 78), at("hall", -16, 7, 100))
walk("hall", 0, 0, 100)
step(4)
check(here() == "tunnel", "through it to the tunnel")
print("parts", count())
local v0, v1 = Rooms.stretch(2)
walk("tunnel", 0, 0, (v0 + v1) / 2)
local got = false
for _ = 1, 200 do
	step(0.05, 0.05)
	if not got and Rules.arcAt(2, 0, clockAt) == "live" then
		got = true
		shot("spark", at("tunnel", 3, 8, 26), at("tunnel", 0, 4, 60))
	end
end
check(math.abs(v() - (v0 - 5)) < 2, "a spark knocks you back to before it")
walk("tunnel", 0, 0, 204)
step(1)
press("Climb aboard")
step(5)
check(here() == "train" and saved["station13.tunnel"] == 1, "up onto the last train")
print("parts", count())
walk("train", 0, Rooms.TRAIN.roof, 30)
local snap = false
for _ = 1, 160 do
	step(0.05, 0.05)
	for _, b in Rules.beams(clockAt) do
		if not snap and b > 50 and b < 62 then
			snap = true
			shot("beam", at("train", 0, 25, 4), at("train", 0, 17, 40))
		end
	end
end
check(math.abs(v() - 3.4) < 2, "a beam sends you back to the start of the roof")
walk("train", 0, Rooms.TRAIN.roof - Rooms.WELL.deep, 22)
step(8, 0.05)
check(math.abs(v() - 22) < 2, "but not down in the hatch")
walk("train", 0, Rooms.TRAIN.deck, 54)
step(0.5)
walk("train", 0, Rooms.TRAIN.deck, 50 + (Rooms.doorAt(1)))
step(6, 0.05)
check(math.abs(v() - 50 - (Rooms.doorAt(1))) > 3, "a door knocks you back")
walk("train", 0, Rooms.TRAIN.deck, 52)
shot("aisle", at("train", 0, 12, 52), at("train", 0, 8, 80))
walk("train", 9, 0, 70)
step(3)
check(math.abs(v() - 53.4) < 2, "fallen off: back to the start of that carriage")
walk("train", 0, Rooms.TRAIN.roof, Rooms.HATCH.v)
step(0.05)
press("Climb down")
step(5)
check(here() == "cab" and saved["station13.train"] == 1, "down into the driver's cab")
shot("cabidle", at("cab", 0.4, 11.6, -5.2), at("cab", 0, 10.2, 9))
local function run(when)
	press("Drive")
	step(0.3, 0.05)
	local r = string.split(log[#log], "= ")[2]
	local n = string.split(r, ",")
	local q = { speed = tonumber(n[1]), slow = tonumber(n[2]), mark = tonumber(n[3]) }
	local t = (q.mark - Rules.brakingLength(q)) / q.speed + when
	step(t - 0.35, 0.05)
	shot(if when == 0 then "brake" else "early", at("cab", 0.4, 11.6, -5.2), at("cab", 0, 10.2, 9))
	if when == 0 then
		flat("Gauge", "Face", 684, 150)
	end
	step(0.05, 0.05)
	press("Brake!")
	step(12, 0.05)
end
run(-1.5)
check(here() == "cab" and not saved["station13.cab"], "braked too soon: try again")
run(0)
check(here() == "depot" and saved["station13.cab"] == 1, "braked right: into the depot")
print("parts", count())
walk("depot", Rooms.LEROY.u, 0, Rooms.LEROY.v - 7)
step(0.5)
press("Talk")
step(0.5)
shot("leroy", at("depot", Rooms.LEROY.u + 2, 7, Rooms.LEROY.v - 9), at("depot", Rooms.LEROY.u, 4, Rooms.LEROY.v))
for k = 1, 3 do
	if k == 3 then
		flat("LeroySays", "Bubble", 330, 118)
	end
	press("Go on")
	step(0.5)
end
check(saved["station13.depot"] == 1, "Leroy's told his story")
shot("wagon", at("depot", 4, 9, 40), at("depot", 24, 7, 66))
shot("sign", at("depot", 0, 9, 70), at("depot", 0, 14, 116))
shot("depotin", at("depot", -4, 9, 6), at("depot", 0, 8, 60))
S.ride({ name = "Velora Square", exitX = 100, exitY = 5, exitZ = 100, exitYaw = 0 })
step(4)
check(here() == nil and count() < 5, "and the subway back up to the city")
print(if bad + fails == 0 then "ALL GOOD" else `{bad} wrong, {fails} errors`)
