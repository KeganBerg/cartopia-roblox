--!nocheck
-- The way into Fathom and back out played through on the client (client/Fathom), with the real rules
-- and server/Fathom answering: the machine with no token, a token caught, the toll, on foot at the
-- mouth, the drive in, out into the water, the bubbles, running out of air, the Glass Roads, Lantern
-- Street, the Trench and Rising Roads each to their brass gear, and home up the tunnel.
-- Frames are stepped by hand and the car is only its place:
--   lune run tools/emulate/fathomrun.luau build/place.rbxl
local UID = 7
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Instance, Vector3, CFrame = roblox.Instance, roblox.Vector3, roblox.CFrame

local prompts, asked, answers = {}, {}, {}
local whereAt = function() end -- where they are as they ask (a delay runs at once in here)
pcall(roblox.implementProperty, "ProximityPrompt", "Triggered", function(p)
	return {
		Connect = function(_, fn)
			table.insert(prompts, { p = p, fn = fn })
			return { Disconnect = function() end }
		end,
	}
end)
pcall(roblox.implementMethod, "RemoteEvent", "FireServer", function(_, action)
	table.insert(asked, { q = action, p = whereAt() })
end)
pcall(roblox.implementProperty, "RemoteEvent", "OnClientEvent", function(self)
	return {
		Connect = function(_, fn)
			if self.Name == "Fathom" then
				table.insert(answers, fn)
			end
			return { Disconnect = function() end }
		end,
	}
end)
pcall(roblox.implementMethod, "ParticleEmitter", "Emit", function() end)
pcall(roblox.implementProperty, "Tween", "Completed", function()
	return { Connect = function(_, fn) fn() end }
end)

local moved = {}
pcall(roblox.implementMethod, "Instance", "GetAttributeChangedSignal", function(_, name)
	return {
		Connect = function(_, fn)
			if name == "InFathom" then
				table.insert(moved, fn)
			end
			return { Disconnect = function() end }
		end,
	}
end)
local T, falling = 1000, Vector3.new(0, 0, 0)
roblox.implementMethod("Workspace", "GetServerTimeNow", function() return T end)
local Emu = require("./roblox")
local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local remotes = RS:FindFirstChild("Cartopia") or Instance.new("Folder")
remotes.Name = "Cartopia"
remotes.Parent = RS
for _, n in { "Fathom", "Town", "Kart", "LevelPicture" } do
	local r = Instance.new("RemoteEvent")
	r.Name = n
	r.Parent = remotes
end
for _, n in { "Act", "Race", "Crate", "Arcade", "Meshes", "Social", "WebLink" } do
	local r = Instance.new("RemoteFunction")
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
local root = Instance.new("Part")
root.Name = "HumanoidRootPart"
root.Parent = character
character.PrimaryPart = root
local hum = Instance.new("Humanoid")
hum.Parent = character
character.Parent = game.Workspace
player.Character = character
whereAt = function() return root.CFrame.Position end
Emu.players = { player }
local ui = Instance.new("ScreenGui")
ui.Name = "Cartopia"
local uroot = Instance.new("Frame")
uroot.Name = "Root"
uroot.AbsolutePosition, uroot.AbsoluteSize = roblox.Vector2.new(0, 0), roblox.Vector2.new(1280, 800)
uroot.Parent = ui
ui.Parent = pg

local Fathom = emu.require(RS.Shared.Fathom)
local Gate = emu.require(RS.Shared.FathomGate)
Fathom.OPEN = true
game.Workspace.Gravity = 196.2

local saved = {}
local server = emu.require(game:GetService("ServerScriptService").Server.Fathom).new({
	sideQuests = {
		state = { [UID] = saved },
		loaded = { [UID] = true },
		mark = function(_, _, key, v)
			if v <= (tonumber(saved[key]) or 0) then
				return false
			end
			saved[key] = v
			return true
		end,
	},
	random = function()
		return 0.99
	end,
	now = function() return T end,
})
local function tell()
	player:SetAttribute("FathomState", Fathom.encode(server:state(UID)))
end
tell()

-- (The car is only where it is and how fast.)
local boost, speed = false, 0
pcall(function()
	local uis = game:GetService("UserInputService")
	uis.GamepadEnabled, uis.TouchEnabled, uis.KeyboardEnabled = false, false, true
end)
local CarDrive = emu.require(Client.CarDrive)
CarDrive.speed = function() return speed end
CarDrive.setSpeed = function(v) speed = v end
CarDrive.place = function() end
CarDrive.engine = function() return { boost = boost } end
local setDown = {}
emu.require(Client.CheckpointWarp).place = function(_, cf, ensure)
	if ensure then
		ensure()
	end
	root.CFrame = cf
	table.insert(setDown, cf)
end
local says, banners, indoor = {}, {}, nil
local SandKit = emu.require(Client.SandKit)
SandKit.toast = function(t) table.insert(says, t) end
SandKit.sfx = function() end
SandKit.play = function() end
emu.require(Client.PlaceBanner).show = function(t) table.insert(banners, t) end
emu.require(Client.DayNight).setIndoor = function(l) indoor = l end

local F = emu.require(Client.Fathom)
local fails = 0
local function step(seconds, tick)
	local dt = tick or 0.1
	for _ = 1, math.ceil(seconds / dt - 1e-6) do
		T += dt
		Emu.resumeWaits()
		while #asked > 0 do
			local one = table.remove(asked, 1)
			local q, p = one.q, one.p
			local got = server:act(UID, q, p.X, p.Z, player:GetAttribute("Driving") == true)
			tell()
			if got == "ok" and (q == "in" or q == "out" or q == "back" or q == "escaped" or q == "across") then
				player:SetAttribute("InFathom", if q == "in" or q == "back" then true else nil)
				for _, f in moved do
					f()
				end
			end
			if got then
				for _, f in answers do
					f(q, got)
				end
			end
		end
		root.Position = root.CFrame.Position -- (Lune keeps the two apart.)
		root.AssemblyLinearVelocity = falling
		for _, c in table.clone(Emu.frames) do
			if c.on then
				local ok, err = pcall(c.fn, dt)
				if not ok then
					fails += 1
					print("ERROR", err)
					error("stopped")
				end
			end
		end
		falling = root.AssemblyLinearVelocity
	end
end
local function check(what, ok, more)
	if not ok then
		fails += 1
	end
	print(if ok then "  ok  " else "  BAD ", what, more or "")
end
local function gate(u, v)
	local x, z = Gate.toWorld(u, v)
	root.CFrame = CFrame.new(x, Gate.Y + 3.4, z)
end
local function town(a, y, b, yaw)
	local x, z = Fathom.toWorld(a, b)
	root.CFrame = CFrame.new(x, Fathom.Y + y, z) * CFrame.Angles(0, yaw or Fathom.HOME.yaw, 0)
end
local function press()
	for i = #prompts, 1, -1 do
		local q = prompts[i]
		if q.p.Enabled and q.p.ObjectText == "Toll machine" then
			q.fn(player)
			return true
		end
	end
	return false
end
local function mouth()
	return game.Workspace:FindFirstChild("FathomMouth")
end

F.start()
gate(Gate.MACHINE.u, Gate.MACHINE.v - 5)
step(0.5)
check("the mouth's there", mouth() ~= nil)
check("the machine can be pressed", press())
step(0.5)
check("it asks for a token", saved[Fathom.SEEN] == 1 and #says == 1, says[1])
for _ = 1, 3 do
	server:caught(UID, "seaport")
end
tell()
check("the third catch has the token", server:state(UID).token)
step(0.3)
press()
step(0.5)
check("the toll's paid", server:state(UID).paid, says[#says])
step(4)
gate(0, Gate.THROUGH + 1)
step(1)
check("on foot it sends you for a car", player:GetAttribute("InFathom") ~= true, says[#says])
player:SetAttribute("Driving", true)
speed = 30
step(3)
check("driving in takes you down", player:GetAttribute("InFathom") == true and Fathom.near(root.CFrame.X, root.CFrame.Z, 0))
check("still rolling, and on the tunnel's road", speed == 30 and root.CFrame.Y > Fathom.Y, root.CFrame.Y - Fathom.Y)
check("facing the town", root.CFrame.LookVector.X > 0.99)
check("the tunnel's light, no gauge yet", indoor ~= nil and pg:FindFirstChild("FathomAir", true) == nil)
check("dry: the tunnel's speed", CarDrive.medium and CarDrive.medium.top == 58)
-- Out through the end of it and along the square.
local wetAt
for a = Fathom.WAY.start, 0, 10 do
	town(a, 3.4, 0)
	step(0.1)
	local d = Fathom.dry(a, 3.4, 0)
	if not d and not wetAt then
		wetAt = a
		check("in the water at", CarDrive.medium.top == Fathom.SPEED and game.Workspace.Gravity == Fathom.GRAVITY, a)
	end
end
check("the town's name comes up once", #banners == 1, banners[1])
-- Somewhere wet with no bubbles, boosting.
local spot
for a = -300, 300, 20 do
	for b = -200, 200, 20 do
		if not spot and not Fathom.dry(a, 3.4, b) and not Fathom.vent(a, b) then
			spot = { a, b }
		end
	end
end
town(spot[1], 3.4, spot[2])
step(0.1)
local before = F.air()
step(2)
local slow = before - F.air()
boost = true
before = F.air()
step(2)
check("boost uses it twice as fast", math.abs((before - F.air()) / slow - 2) < 0.06, `{slow} then {before - F.air()}`)
boost = false
local v = Fathom.VENTS[1]
town(v.a, 3.4, v.b)
step(8)
check("bubbles fill it", F.air() > Fathom.TANK - 1, F.air())
town(spot[1], 3.4, spot[2])
step(Fathom.TANK + 3)
local r = Fathom.rest(v.id)
local a, b = Fathom.toTown(root.CFrame.X, root.CFrame.Z)
check("out of air: back at those bubbles", math.abs(a - r.a) < 1 and math.abs(b - r.b) < 1, says[#says])
check("with a full tank", F.air() > Fathom.TANK - 4, F.air())
-- ---- The three places, driven ----
local Glass, Street, Trench = emu.require(RS.Shared.FathomGlass), emu.require(RS.Shared.FathomStreet), emu.require(RS.Shared.FathomTrench)
CarDrive.nudge = function(dx, dz) root.CFrame += Vector3.new(dx, 0, dz) end
local Pumps = emu.require(RS.Shared.FathomPumps)
local risen = (Pumps.start(UID)) -- how their Rising Roads stand
local Sleeper, Escape, Exit = emu.require(RS.Shared.FathomSleeper), emu.require(RS.Shared.FathomEscape), emu.require(RS.Shared.FathomExit)
CarDrive.shake = function() end
local horn = false
CarDrive.action = function() return horn end
for _, n in { "FathomGlass", "FathomStreet", "FathomTrench", "FathomPumps", "FathomSleeper", "FathomEscape" } do
	emu.require(Client[n]).start()
end
local function where()
	local p = root.CFrame.Position
	local pa, pb = Fathom.toTown(p.X, p.Z)
	return pa, p.Y - Fathom.Y, pb
end
-- The road under the car, if there is one.
local function floorAt(fa, fb)
	if F.room then
		if game.Workspace:FindFirstChild("FathomSleeper") then
			return Sleeper.FLOOR
		elseif game.Workspace:FindFirstChild("FathomEscape") then
			local s = Escape.where(fa, fb)
			local _, y = Escape.at(s)
			return y
		end
		return Trench.floor(UID)
	end
	local k = Glass.over(fa, fb)
	if k then
		return Glass.roadY(k, fa)
	end
	-- (Up on the high road, if that's where they are; under it the ground.)
	local y = Pumps.roadY(fa, fb, risen)
	local _, now = where()
	return if y and now - 3.4 > y - 2 then y else 0
end
-- Towards (ta, tb) at `speed`: true there, false if they were lifted off somewhere on the way.
local function drive(ta, tb, sp)
	for _ = 1, 6000 do
		local pa, py, pb = where()
		local da, db = ta - pa, tb - pb
		local d = math.sqrt(da * da + db * db)
		if d < 1.5 then
			falling = Vector3.new(0, 0, 0)
			return true
		end
		local DT = 1 / 30
		local go = math.min(d, sp * DT)
		local road = floorAt(pa, pb)
		local vy = falling.Y
		local ny
		if road and py - 3.4 <= road + 0.3 and py - 3.4 > road - 2 then
			ny = road + 3.4
			local ahead = floorAt(pa + da / d, pb + db / d)
			vy = if ahead then (ahead - road) * sp else vy
		else
			vy -= game.Workspace.Gravity * DT
			ny = py + vy * DT
		end
		falling = Vector3.new(da / d * sp, vy, db / d * sp)
		local x, z = Fathom.toWorld(pa + da / d * go, pb + db / d * go)
		root.CFrame = CFrame.lookAt(Vector3.new(x, Fathom.Y + ny, z), Vector3.new(x + da, Fathom.Y + ny, z + db))
		step(DT, DT)
		local na, _, nb = where()
		if (na - pa) ^ 2 + (nb - pb) ^ 2 > 20 ^ 2 or F.busy() then
			falling = Vector3.new(0, 0, 0)
			step(1.2)
			return false
		end
	end
	error("never got there")
end
player:SetAttribute("Driving", true)
speed = 0

-- Glass Roads: against the current first, then with it, all five.
town(Glass.LANE.a, 3.4, -30, 0)
step(0.3)
drive(Glass.LANE.a, -80, 40)
local q1 = Glass.CROSS[1]
while Glass.flow(T) > -0.9 do step(0.2) end
check("glass: against the current, down and lifted back", drive(Glass.MID + Glass.EDGE + 12, q1.b, 40) == false, says[#says])
local bx, _, bz = where()
check("glass: to where that road starts", Glass.court(bx, bz) == 1, `{bx} {bz}`)
for k, q in Glass.CROSS do
	local s0 = Glass.MID - q.s * (Glass.EDGE + 18)
	-- (By way of the court's bubbles, as anyone waiting would.)
	for _, w in Fathom.VENTS do
		if Glass.court(w.a, w.b) == k then
			drive(w.a, w.b, 30)
			step(2)
		end
	end
	drive(s0, q.b, 30)
	while not (Glass.flow(T) * q.s > 0.95 and Glass.flow(T + 8) * q.s > 0.95) do step(0.2) end
	check(`glass: road {k} with the current`, drive(Glass.MID + q.s * (Glass.EDGE + 18), q.b, 40))
end
drive(Glass.GEAR.a - 6, Glass.GEAR.b, 30)
step(1)
check("glass: the gear's theirs", server:state(UID).gears.glass, asked[1])
step(5)
local ha, _, hb = where()
check("glass: lifted home to the lane", math.abs(ha - Glass.HOME.a) < 2 and math.abs(hb - Glass.HOME.b) < 2)

-- Lantern Street: each shoal from its alley to its lamp, behind the eel.
local holes = Street.holes(UID)
local shadow = Street.run(UID, {})
for k, h in holes do
	local hole = Street.HOLES[h]
	local side = if hole.a > 0 then 1 else -1
	local lamp = Street.KINDS[k]
	local tries = 0
	repeat
		tries += 1
		town(0, 3.4, -194, 0)
		step(2)
		town(0, 3.4, hole.b, 0)
		falling = Vector3.new(0, 0, 0)
		step(0.2)
		drive(side * 24, hole.b, 16)
		-- (In the alley till the eel's gone by, as its bright eyes say.)
		local eye = game.Workspace.FathomStreet:FindFirstChild("EelEye")
		for _ = 1, 300 do
			local p = eye.CFrame.Position
			local _, eb = Fathom.toTown(p.X, p.Z)
			if p.Y - Fathom.Y < 14 and eb > hole.b + 28 and eb < hole.b + 60 then
				break
			end
			step(0.1)
		end
		-- (Nose to the street, then up it at their speed.)
		drive(side * 20, hole.b, 10)
		drive(0, hole.b, 20)
		drive(0, -346, 21)
		drive(lamp.a * 0.55, -384 + (lamp.b + 384) * 0.55, 20)
		falling = Vector3.new(0, 0, 0)
		step(3)
	until server:state(UID).lamps[k] or tries > 4
	check(`street: lamp {k} lit`, server:state(UID).lamps[k], `{tries} tries; {says[#says]}`)
	check("street: back to full speed after", CarDrive.medium.top == Fathom.SPEED)
	step(9)
end
drive(Street.GEAR.a, Street.GEAR.b + 4, 20)
step(1)
check("street: the gear's theirs", server:state(UID).gears.street)
step(3)

-- The Trench: down, the horn, their own way through it, and home with the gear.
town(-215, 3.4, 131, -math.pi / 4)
step(0.3)
check("trench: down the cave", drive(Fathom.TRENCH.a, Fathom.TRENCH.b, 30) == false and F.room ~= nil, banners[#banners])
local maze = Trench.maze(UID)
local ma, my, mb = where()
check("trench: at its start, on its floor", Trench.cell(ma, mb) == maze.start and math.abs(my - Trench.floor(UID) - 3.4) < 1, my)
local sa, sb = Trench.at(maze.start)
step(1)
town(sa, my, sb)
local full = F.air()
horn = true
step(0.1)
horn = false
check("trench: the horn costs air", full - F.air() > 3.5 or full == Fathom.TANK and Fathom.TANK - F.air() < 0.5, `{full} {F.air()}`)
step(0.6)
local seen = 0
for _, l in game.Workspace.FathomTrench:GetDescendants() do
	if l.Name == "TrenchLine" and l.Transparency < 0.6 then seen += 1 end
end
check("trench: and lights the walls near by", seen > 6, seen)
step(4)
seen = 0
for _, l in game.Workspace.FathomTrench:GetDescendants() do
	if l.Name == "TrenchLine" and l.Transparency < 1 then seen += 1 end
end
check("trench: then they're dark again", seen == 0, seen)
local low, fine = Fathom.TANK, true
for i = 2, #maze.way do
	local ta, tb = Trench.at(maze.way[i])
	fine = fine and (drive(ta, tb, 34) or i == #maze.way)
	low = math.min(low, F.air())
end
check("trench: through to the gear", fine and server:state(UID).gears.trench, `least air {math.floor(low)}`)
step(5)
local ta2, ty2 = where()
check("trench: home by the cave, the maze gone", F.room == nil and game.Workspace:FindFirstChild("FathomTrench") == nil and math.abs(ty2) < 5 and CarDrive.medium.steady == nil, `{ta2} {ty2}`)
check("three gears", Fathom.gears(server:state(UID)) == 3, Fathom.nextLine(server:state(UID)))

-- Rising Roads: up it as it stands and off the end; the pressure run out; then levelled, and up.
local function pump(k)
	local words = `Lifts {table.concat(Pumps.LIFTS[k], ", ")}`
	for _, q in prompts do
		if q.p.Parent and q.p.Enabled and (q.p.ObjectText == words or q.p.ActionText == words) then
			q.fn(player)
			return true
		end
	end
	return false
end
local function high(i)
	for _, d in game.Workspace.FathomPumps:GetDescendants() do
		if d.Name == "HighRoad" and math.abs(d.CFrame.X - (Fathom.toWorld(Pumps.pieceAt(i), 0))) < 2 then
			return d.CFrame.Y - Fathom.Y
		end
	end
	return nil
end
local function stand(at)
	for i, h in at do
		if math.abs((high(i) or 99) - (Pumps.Y[h] - 0.5)) > 0.05 then
			return false
		end
	end
	return true
end
town(Pumps.A0 - 20, 3.4, Pumps.B)
step(0.5)
check("pumps: six pieces, standing as the rules say", stand(risen), table.concat(risen))
drive(Pumps.DECK.a0 + 10, Pumps.B, 38)
local _, py = where()
check("pumps: not up there with the road broken", py < 6, py)
local first = risen
local worked = 0
for i = 1, Pumps.PRESSURE do
	if pump(1) then worked += 1 end
	step(0.3)
end
check("pumps: eight and it's out of pressure", worked == 8 and not pump(1), says[#says])
step(6)
check("pumps: settled back as they were", stand(first) and pump(1))
pump(1)
pump(1)
step(4)
check("pumps: three of one pump is none at all", stand(first))
for i = 1, 5 do pump(3) end
step(8)
local _, need = Pumps.start(UID)
for k, n in need do
	for _ = 1, n do
		check(`pumps: pump {k}`, pump(k))
		step(0.4)
	end
end
step(4)
risen = table.create(Pumps.PIECES, Pumps.RIGHT)
check("pumps: the road's level", stand(risen) and not pump(1), says[#says])
town(Pumps.A0 - 20, 3.4, Pumps.B)
falling = Vector3.new(0, 0, 0)
step(0.2)
drive(Pumps.GEAR.a, Pumps.B, 38)
_, py = where()
check("pumps: up by the wheel", math.abs(py - Pumps.HIGH - 3.4) < 1, py)
drive(Pumps.GEAR.a, Pumps.GEAR.b + 11, 30)
step(1)
check("pumps: the gear's theirs", server:state(UID).gears.rising)
step(4)
local ha3, hy3, hb3 = where()
check("pumps: set down in the yard", math.abs(ha3 - Pumps.HOME.a) < 2 and math.abs(hb3 - Pumps.HOME.b) < 2 and hy3 < 6)
check("four gears", Fathom.gears(server:state(UID)) == 4, Fathom.nextLine(server:state(UID)))

-- The Sleeper: too loud, the lure, then quietly from boulder to boulder.
local function sleeperEyes()
	local n = 0
	for _, p in game.Workspace.FathomSleeper:GetDescendants() do
		if p.Name == "SleeperEye" and p.Material == roblox.Enum.Material.Neon then n += 1 end
	end
	return n
end
check("sleeper: no bars left on its cave", game.Workspace:FindFirstChild("FathomBars") == nil)
town(180, 3.4, Fathom.LAIR.b - 54)
step(0.3)
speed = 30
check("sleeper: down the cave", drive(Fathom.LAIR.a + 14, Fathom.LAIR.b - 54, 30) == false and F.room ~= nil, banners[#banners])
speed = 0
step(4)
check("sleeper: asleep", sleeperEyes() == 0)
speed = 40
check("sleeper: full speed wakes it", drive(200, -240, 40) == false, says[#says])
speed = 0
for _ = 1, 400 do -- (behind the first boulder till it's had a look and gone back to sleep)
	local open = sleeperEyes() > 0
	step(0.1)
	if open and sleeperEyes() == 0 then break end
end
speed = 16
drive(198, -273, 16)
speed = 0
for _ = 1, 400 do -- (and behind the next boulder till it's had a look and gone back to sleep)
	local open = sleeperEyes() > 0
	step(0.1)
	if open and sleeperEyes() == 0 then break end
end
speed = 16
check("sleeper: its lure's no refill", drive(Sleeper.LURE.a, Sleeper.LURE.b + 4, 16) == false and string.find(says[#says], "lure") ~= nil, says[#says])
-- (Creeping from rock to rock, waiting behind each till it's had its look.)
local hides = {}
for _, q in Sleeper.ROCKS do
	local da, db = q[1] - Sleeper.AT.a, q[2] - Sleeper.AT.b
	local d = math.sqrt(da * da + db * db)
	table.insert(hides, { q[1] + da / d * (q[3] + 9), q[2] + db / d * (q[3] + 9) })
end
local tSleep, woke = 0, 0
local low2 = 60
speed = 0
step(0.5)
for i, h in hides do
	-- (Off just after it's shut its eyes.)
	local seenOpen = false
	for _ = 1, 400 do
		local open = sleeperEyes() > 0
		if seenOpen and not open then break end
		seenOpen = seenOpen or open
		step(0.1)
	end
	low2 = math.min(low2, F.air())
	speed = 17
	if not drive(h[1], h[2], 17) then
		woke += 1
	end
	speed = 0
	check(`sleeper: behind rock {i}`, not Sleeper.seen(h[1], h[2]), `air {math.floor(F.air())}`)
	local bubbles2 = if i == 3 then Sleeper.VENTS[2] elseif i == 5 then Sleeper.VENTS[3] else nil
	if bubbles2 then
		speed = 17
		drive(bubbles2.a, bubbles2.b, 17)
		speed = 0
		step(2)
	end
end
check("sleeper: never woken going quietly", woke == 0, `least air {math.floor(low2)}`)
speed = 16
drive(Sleeper.SWITCH.a - 12, Sleeper.SWITCH.b, 16)
speed = 0
local function use(action, object)
	for i = #prompts, 1, -1 do
		local q = prompts[i]
		if q.p.Parent and q.p.Enabled and q.p.ActionText == action and q.p.ObjectText == object then
			q.fn(player)
			return true
		end
	end
	return false
end
check("sleeper: the switch", use("Pull", "Sea Gate"))
step(0.2)
check("sleeper: the gate's open", server:state(UID).open, says[#says])
step(5)
local qa, _, qb = where()
check("sleeper: up in the square", F.room == nil and math.abs(qa + 44) < 2 and math.abs(qb) < 2, says[#says])

-- The Maelstrom's stand, the gate, and up the tunnel with the sea behind.
check("escape: the Maelstrom's there to be taken", use("Drive", "The Maelstrom"))
step(0.3)
town(Fathom.GATE.a - 100, 3.4, 0)
step(5)
speed = 40
check("escape: through the gate", drive(Fathom.GATE.a + 14, 0, 30) == false and F.room ~= nil, banners[#banners])
step(0.5)
check("escape: dry in there", CarDrive.medium.top == Escape.TOP and math.abs(game.Workspace.Gravity - 196.2) < 0.01)
-- (Standing about: caught.)
speed = 0
local n0 = #setDown
step(8)
check("escape: the sea catches anyone who waits", #setDown > n0, says[#says])
local function along(from, to, sp)
	local s = from
	while s < to do
		s = math.min(to, s + 12)
		local a2, _, b2 = Escape.at(s)
		if not drive(a2, b2, sp) then
			return false, s
		end
	end
	return true, s
end
local t0 = T
local okRun, gotTo = along(Escape.START, Escape.OUT + 14, 58)
check("escape: outrun, all the way up", not okRun and gotTo > Escape.OUT - 14, `{math.floor(gotTo)} of {math.floor(Escape.OUT)} in {math.floor(T - t0)} s; {says[#says]}`)
step(2)
local ex, ev = Exit.toExit(root.CFrame.X, root.CFrame.Z)
check("escape: out on Mango Key", player:GetAttribute("InFathom") ~= true and server:state(UID).won and math.abs(ev - Exit.OUT.v) < 2, `{ex} {ev}`)
check("escape: everything as it was", CarDrive.medium == nil and indoor == nil and game.Workspace:FindFirstChild("FathomEscape") == nil and pg:FindFirstChild("FathomAir", true) == nil)
-- And back in the way they came, through the gate, and over to the Key by the dry road.
step(4)
do
	local x, z = Exit.toWorld(0, Exit.THROUGH + 4)
	root.CFrame = CFrame.new(x, Exit.Y + 3.4, z)
end
step(2)
local ba = where()
check("back in from the dunes", player:GetAttribute("InFathom") == true and math.abs(ba - Fathom.GATE.a + 44) < 2)
check("and through to Mango Key again", drive(Fathom.GATE.a + 14, 0, 30) == false and F.room ~= nil)
step(1)
along(Escape.CALM, Escape.OUT + 14, 58)
step(2)
check("the dry road", player:GetAttribute("InFathom") ~= true)
step(4)
do
	local x, z = Exit.toWorld(0, Exit.THROUGH + 4)
	root.CFrame = CFrame.new(x, Exit.Y + 3.4, z)
end
step(2)
speed = 0

-- Home.
town(Fathom.WAY.start - 10, Fathom.WAY.high + 3.4, 0, -Fathom.HOME.yaw)
step(3)
check("back up the tunnel to the yard", player:GetAttribute("InFathom") ~= true and (root.CFrame.Position - Vector3.new(Gate.toWorld(0, 0), Gate.Y, select(2, Gate.toWorld(0, 0)))).Magnitude < 80)
check("gravity, light and driving as they were", math.abs(game.Workspace.Gravity - 196.2) < 0.01 and indoor == nil and CarDrive.medium == nil)
check("nothing left behind", game.Workspace:FindFirstChild("FathomBounds") == nil and pg:FindFirstChild("FathomAir", true) == nil)
step(3)
check("not taken straight back down", player:GetAttribute("InFathom") ~= true)
print(if fails == 0 then "all good" else `{fails} BAD`)
