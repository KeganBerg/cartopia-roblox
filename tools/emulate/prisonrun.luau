--!nocheck
-- Blackgull Prison played through on the client (client/Prison, PrisonYard, PrisonBlock, PrisonDeep,
-- PrisonDrive), with the real rules and server/Prison answering: every challenge done, the car built and
-- driven out. Frames are stepped by hand. Any error in them is printed; `shot` steps write the parts for
-- render.mjs:
--   lune run tools/emulate/prisonrun.luau build/place.rbxl [first step, 1 (the gate) to 9 (the drive)]
--   node tools/emulate/render.mjs <web> build/prisonrun-<name>.json out.png
local UID = 7
local NIGHT = 0.05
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
for _, n in { "PromptButtonHoldBegan", "PromptButtonHoldEnded" } do
	pcall(roblox.implementProperty, "ProximityPrompt", n, function()
		return { Connect = function() end }
	end)
end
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
			if self.Name == "Prison" then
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
pcall(roblox.implementMethod, "UserInputService", "GetLastInputType", function()
	return roblox.Enum.UserInputType.MouseMovement
end)
pcall(roblox.implementMethod, "UserInputService", "IsKeyDown", function()
	return false
end)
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
-- (A tweened number jumps to its end as the tween does.)
local changed = {}
pcall(roblox.implementProperty, "NumberValue", "Changed", function()
	return { Connect = function(_, fn)
		table.insert(changed, fn)
	end }
end)
local Emu = require("./roblox")
local Gui = require("./gui")
Emu.tweened = function()
	for _, f in changed do
		f(1)
	end
	changed = {}
end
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
ev.Name = "Prison"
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

emu.require(RS.Shared.Blackgull).OPEN = true
local Rules = emu.require(RS.Shared.Prison)
local Rooms = emu.require(RS.Shared.PrisonDeep)
local Places = emu.require(RS.Shared.PrisonPlaces)
local Inside = emu.require(RS.Shared.PrisonRooms)
local Insides = emu.require(RS.Shared.PrisonInsides)
local Run = emu.require(RS.Shared.PrisonRun)
local Gull = emu.require(RS.Shared.Blackgull)
local saved = {}
local server = emu.require(game:GetService("ServerScriptService").Server.Prison).new({
	sideQuests = {
		state = { [UID] = saved },
		loaded = { [UID] = true },
		mark = function(_, _, key, v)
			saved[key] = v
		end,
	},
})
local FROM = tonumber(process.args[2]) or 1
if FROM > 1 then
	saved[Rules.GATE_KEY] = 1
end
for i = 1, FROM - 2 do
	saved[Rules.key(Rules.STAGES[i].id)] = 1
end
player:SetAttribute("Blackgull", Rules.encode(server:state(UID)))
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
			local over = server:drive(UID, p.X, p.Y, p.Z, player:GetAttribute("Driving") == true, clockAt)
			if over then
				log[#log + 1] = `drive = {over}`
				player:SetAttribute("Blackgull", Rules.encode(server:state(UID)))
				for _, f in answers do
					f("drive", "", over)
				end
			end
		end
		while #asked > 0 do
			local q = table.remove(asked, 1)
			local p = root.Position
			local got = server:act(UID, q[1], q[2] or "", p.X, p.Y, p.Z, clockAt)
			if got == "go" and q[1] == "drive" then
				server:begin(UID, clockAt)
			end
			log[#log + 1] = `{q[1]} {q[2]} = {got}`
			player:SetAttribute("Blackgull", Rules.encode(server:state(UID)))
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
	fs.writeFile(`build/prisonrun-{name}.json`, serde.encode("json", { parts = parts, lights = lights, night = { sun = NIGHT, ambient = 0.55 }, camera = { from = { eye.X, eye.Y, eye.Z }, at = { look.X, look.Y, look.Z }, fov = 70, near = 0.5 } }))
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
local bad = 0
local function check(ok, what)
	if not ok then
		bad += 1
	end
	print(if ok then "ok  " else "FAIL", what, if ok then "" else `at {root.CFrame.Position} in {here()}, last {log[#log]}`)
end
-- (u, v) of the island's own frame, y the world's.
local function isle(u, y, v)
	local x, z = Gull.fromIsland(u, v)
	return Vector3.new(x, y, z)
end
local function stand(u, y, v)
	local p = isle(u, y + 3, v)
	put(p.X, p.Y, p.Z)
end
local function done(k)
	return (saved[k] or 0) > 0
end
local function settle(seconds)
	step(seconds or 1.5)
end

emu.require(Client.Blackgull).start()
emu.require(Client.Prison).start()
stand(0, Gull.TOP, 236)
settle(2)
print("parts on the island", count())

if FROM <= 1 then
	local G = Places.GATE
	put(G.x, G.y + 3, G.z)
	settle()
	table.insert(asked, { "gate", "" })
	settle()
	check(done(Rules.GATE_KEY), "the chain's off the gate")
end
if FROM <= 2 then
	local L = Places.LAMP
	stand(L.u, L.y - 3, L.v)
	settle()
	check(press("Take hold of the lamp"), "the lamp can be held")
	settle()
	table.insert(asked, { "yard", "" })
	settle()
	check(done("gull.yard"), "the yard's done")
	shot("yard", isle(L.u - 30, L.y + 16, L.v + 30), isle(0, Gull.TOP, 60))
end
local b = Rules.block(UID)
local C = Inside.cell(b.cell)
local D = Inside.door(b.cell)
if FROM <= 3 then
	stand(D.u, D.y, D.v)
	settle(3)
	local bits
	for i = 0, 15 do
		if Rules.reaches(Rules.gates(b, Rules.combo(i)), b.cell) then
			bits = ""
			for _, on in Rules.combo(i) do
				bits ..= if on then "1" else "0"
			end
		end
	end
	table.insert(asked, { "cell", `{b.cell}|{bits}` })
	settle()
	check(done("gull.block"), "Vane's cell opens")
end
if FROM <= 4 then
	stand(C.u, C.y, C.v)
	settle(2)
	check(press("Spell the word"), "the letters can be spelled")
	settle()
	table.insert(asked, { "word", Rules.word(UID) })
	settle(4)
	check(done("gull.cell"), "the knocks are answered")
	shot("cell", isle(C.u + (if C.out > 0 then 0 else 0), C.y + 7, C.v + C.out * 7), isle(C.u, C.y + 3, C.v - C.out * 8))
end
if FROM <= 5 then
	stand(C.u, C.y, C.v)
	settle(2)
	check(press("Climb in"), "the hole can be climbed into")
	settle(4)
	check(here() == "walls", "into the gap")
	local function quiet(on)
		-- (On to just after the horn starts, or stops.)
		local n = 0
		while n < 400 and (Rules.horn(clockAt)) ~= on do
			step(0.1)
			n += 1
		end
	end
	quiet(false)
	step(1)
	local function dig(k)
		for i = #prompts, 1, -1 do
			local q = prompts[i]
			if q.p.Parent and q.p.ActionText == "Dig" and q.p:FindFirstAncestorOfClass("Workspace") and math.abs(q.p.Parent.CFrame.Position.Y - at("walls", 0, k * Rooms.LIFT - 5, 0).Y) < 3 then
				return q
			end
		end
	end
	for k, H in Rooms.CLIMBS do
		walk("walls", H.hole, k * Rooms.LIFT - 12, 6)
		local n = 0
		while dig(k) and n < 20 do
			n += 1
			quiet(true)
			dig(k).fn(player)
			step(Rules.DIG.each)
		end
		check(not dig(k), `plug {k} dug out in {n}`)
		if k == 2 then
			shot("walls", at("walls", -10, k * Rooms.LIFT + 6, 22), at("walls", 4, k * Rooms.LIFT + 14, 0))
		end
	end
	local W = Rooms.WALLS_OUT
	walk("walls", W.u, W.y, W.v)
	step(4)
	check(press("Climb out"), "the grating")
	settle(4)
	check(done("gull.walls") and here() == nil, "out in the Plate Shop")
end
if FROM <= 6 then
	local L = Insides.LINE
	stand(L.u, L.y, L.v)
	settle(2)
	shot("plates", isle(L.u - 26, L.y + 12, L.v + 24), isle(L.u, L.y + 4, L.v))
	check(press("Use the press line"), "the press line")
	settle()
	for i = 1, #Rules.PANELS do
		table.insert(asked, { "plate", `{i}|{table.concat(Rules.order(UID, i))}` })
		settle(1)
	end
	check(done("gull.plates"), "three panels pressed")
end
local corridor = Rooms.corridor(UID)
if FROM <= 7 then
	local Q = Insides.LOCK_DOOR
	stand(Q.u, Q.y, Q.v + 4)
	settle(2)
	check(press("Go in", isle(Q.u, Q.y + 4, Q.v + 2)), "the control room's door")
	settle(4)
	check(here() == "lockdown", "into the corridor")
	shot("lockdown", at("lockdown", 0, 9, -24), at("lockdown", 0, 6, 40))
	local function race()
		for v = 0, corridor.finish + 4, 2.4 do
			walk("lockdown", 0, 0, v)
			step(0.1)
		end
	end
	local V = Rooms.LEVER
	walk("lockdown", V.u, V.y, V.v)
	step(0.5)
	check(press("Practice run"), "a practice run")
	step(0.3)
	race()
	settle(4)
	check(here() == "lockdown", "back at the dials with the times")
	-- The dials the way the card would set them: a step after each time.
	local cards = emu.require(Client.Popups.PrisonCards)
	check(cards ~= nil, "the dials' card")
	local Dial = emu.require(Client.PrisonDeep)
	local set = Dial.dialsNow and Dial.dialsNow()
	check(set ~= nil and #set.times == 4, "each gate's time is on its dial")
	for i, t in set and set.times or {} do
		set.dials[i] = Rules.dial(t)
	end
	walk("lockdown", V.u, V.y, V.v)
	step(0.5)
	check(press("Start the lockdown"), "the real run")
	step(0.3)
	race()
	settle(2)
	check(done("gull.lockdown"), "through all four gates")
end
if FROM <= 8 then
	walk("garage", 0, 0, 20)
	if here() == "garage" and not game.Workspace:FindFirstChild("PrisonDeep") then
		local K = Places.COAL
		stand(K.u, Gull.TOP, K.v + 24)
		settle(2)
		check(press("Climb down"), "the coal store's hatch")
		settle(4)
	else
		walk("lockdown", 0, 0, corridor.finish + 12)
		step(1)
		check(press("Go in", at("lockdown", 0, 4, corridor.finish + 14)), "the garage door")
		settle(4)
	end
	check(here() == "garage", "into the garage")
	shot("garage", at("garage", -30, 16, 22), at("garage", 0, 4, 58))
	for i, s in Rules.STAGES do
		local q = Rooms.STANDS[i]
		walk("garage", q[1] * 0.9, 0, q[2])
		step(0.5)
		check(press("Bolt it on", at("garage", q[1] * 0.9, 4.6, q[2])), `{s.partName} on`)
		step(1.5)
		if i == 5 then
			shot("chassis", at("garage", -16, 9, 74), at("garage", 0, 3, 58))
		end
	end
	settle(4)
	check(done(Rules.CAR_KEY), "the car's built")
end
if FROM <= 9 then
	print("parts in the garage", count())
	table.insert(asked, { "drive", "" })
	walk("garage", 0, 0, 50)
	step(1)
	check(server:racing(UID), "the Dark Drive's on")
	player:SetAttribute("Driving", true)
	local lit = 0
	local s = 2
	local real = os.clock()
	while os.clock() - real < 1.7 do end -- (the client counts its first moments by the real clock)
	while s < Run.LEN and clockAt < 9000 do
		-- (Waiting in the dark till the next light has swung off, as anyone would.)
		local u, v = Run.at(math.min(s + 1.6, Run.LEN))
		local clear = true
		for k = 0, 8 do
			local a, c = Run.at(math.min(s + k * 5, Run.LEN))
			clear = clear and not Run.lit(a, c, clockAt + k * 0.1)
		end
		if clear or Run.lit(select(1, Run.at(s)), select(2, Run.at(s)), clockAt) then
			s += 5
		end
		stand(u, Gull.TOP, v)
		step(0.1)
		lit += if Run.lit(u, v, clockAt) then 1 else 0
		if s > 560 and s < 566 then
			local a, c = Run.at(s)
			shot("drive", isle(a - 26, Gull.TOP + 16, c + 10), isle(a + 40, Gull.TOP, c))
		end
	end
	step(0.5)
	check(done(Rules.OUT_KEY), `out through the gate, {lit} frames in a light`)
	shot("gate", isle(0, Gull.TOP + 7, 206), isle(12, Gull.TOP + 5, 240))
	player:SetAttribute("Driving", false)
end
do
	-- And up the foghorn, for the last stash.
	local F = Places.FOGDOOR
	stand(F.u, F.y, F.v)
	settle(2)
	check(press("Go in", isle(F.u, F.y + 3, F.v - 2)), "the foghorn's door")
	settle(4)
	check(here() == "horn", "up the foghorn")
	shot("horn", at("horn", 9, 12, 9), at("horn", -4, 22, -4))
	shot("horntop", at("horn", 8, Rooms.HORN_TOP + 9, 8), at("horn", -8, Rooms.HORN_TOP + 1, -2))
end
do
	-- The toolbox on Mango Key: it opens, and the old tunnel's marked. (Last, as the lamps in the yard go by
	-- the clock: anything before them moves their light.)
	emu.require(Client.PrisonClue).start()
	local C = emu.require(RS.Shared.PrisonClue)
	local b = C.where()
	put(b.x - math.sin(b.yaw) * 5, b.y + 3, b.z - math.cos(b.yaw) * 5)
	settle()
	check(game.Workspace:FindFirstChild("OldToolbox") ~= nil, "the toolbox stands in the hangar")
	local lid = game.Workspace:FindFirstChild("ToolboxLid", true)
	local shut = lid and lid.CFrame.Position.Y
	check(press("Open", Vector3.new(b.x, b.y + C.MIDDLE, b.z)), "the toolbox opens")
	settle(3)
	check(done(Rules.TIP_KEY), "the old tunnel's marked")
	check(lid and lid.CFrame.Position.Y > shut + 0.5, "its lid is up")
	put(0, 50, 0)
	local real = os.clock()
	while os.clock() - real < 0.6 do end -- (it looks by the real clock)
	settle()
	check(game.Workspace:FindFirstChild("OldToolbox") == nil, "it's put away from afar")
end
print(bad, "failed,", fails, "errors")
