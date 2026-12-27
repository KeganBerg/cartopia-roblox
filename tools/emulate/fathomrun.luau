--!nocheck
-- The way into Fathom and back out played through on the client (client/Fathom), with the real rules
-- and server/Fathom answering: the machine with no token, a token caught, the toll, on foot at the
-- mouth, the drive in, out into the water, the bubbles, running out of air, and home up the tunnel.
-- Frames are stepped by hand and the car is only its place:
--   lune run tools/emulate/fathomrun.luau build/place.rbxl
local UID = 7
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Instance, Vector3, CFrame = roblox.Instance, roblox.Vector3, roblox.CFrame

local prompts, asked, answers = {}, {}, {}
pcall(roblox.implementProperty, "ProximityPrompt", "Triggered", function(p)
	return {
		Connect = function(_, fn)
			table.insert(prompts, { p = p, fn = fn })
			return { Disconnect = function() end }
		end,
	}
end)
pcall(roblox.implementMethod, "RemoteEvent", "FireServer", function(_, action)
	table.insert(asked, action)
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
})
local function tell()
	player:SetAttribute("FathomState", Fathom.encode(server:state(UID)))
end
tell()

-- (The car is only where it is and how fast.)
local boost, speed = false, 0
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
local function step(seconds)
	for _ = 1, math.ceil(seconds / 0.1) do
		Emu.resumeWaits()
		while #asked > 0 do
			local q = table.remove(asked, 1)
			local p = root.CFrame.Position
			local got = server:act(UID, q, p.X, p.Z, player:GetAttribute("Driving") == true)
			tell()
			if got == "ok" then
				player:SetAttribute("InFathom", if q == "in" then true else nil)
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
		for _, c in table.clone(Emu.frames) do
			if c.on then
				local ok, err = pcall(c.fn, 0.1)
				if not ok then
					fails += 1
					print("ERROR", err)
					error("stopped")
				end
			end
		end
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
-- Home.
town(Fathom.WAY.start - 10, Fathom.WAY.high + 3.4, 0, -Fathom.HOME.yaw)
step(3)
check("back up the tunnel to the yard", player:GetAttribute("InFathom") ~= true and (root.CFrame.Position - Vector3.new(Gate.toWorld(0, 0), Gate.Y, select(2, Gate.toWorld(0, 0)))).Magnitude < 80)
check("gravity, light and driving as they were", math.abs(game.Workspace.Gravity - 196.2) < 0.01 and indoor == nil and CarDrive.medium == nil)
check("nothing left behind", game.Workspace:FindFirstChild("FathomBounds") == nil and pg:FindFirstChild("FathomAir", true) == nil)
step(3)
check("not taken straight back down", player:GetAttribute("InFathom") ~= true)
print(if fails == 0 then "all good" else `{fails} BAD`)
