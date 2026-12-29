--!nocheck
-- Another player driving past (client/OtherCars): their car's wheels roll and the front pair steer,
-- and a drift lays skid marks. The car is welded to the avatar by server/Drive, as in the game;
-- the emulator has no physics, so this harness moves the welded pieces with the root itself.
--
--   rojo build -o build/place.rbxl && lune run tools/emulate/othercars.luau build/place.rbxl

local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Instance, Vector3, CFrame = roblox.Instance, roblox.Vector3, roblox.CFrame

local clock, burst = 1000, 0
Emu.clock = function()
	return clock
end
roblox.implementMethod("ParticleEmitter", "Emit", function(self, n)
	if self.Name == "Sparks" then
		burst += n
	end
end)
local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
Emu.fakeMeshPacks(emu)
emu.require(RS.Shared.Models.Builder).loadMeshes(1)

local Js = emu.require(RS.Shared.Game.__js)
local NOW = 1760000000000
Js.setClock(function()
	return NOW
end)
local store = emu.require(RS.Shared.Game.store)
local Towns = emu.require(SSS.Server.Towns)
local towns = Towns.new(store, function()
	return NOW
end)
towns:open(1, nil)

local remotes = Instance.new("Folder")
remotes.Name = "Cartopia"
remotes.Parent = RS
-- (Lune can't take a model's PrimaryPart away, nor touch what's destroyed.)
SSS.Server.LeftCars.Source = string.gsub(string.gsub(SSS.Server.LeftCars.Source, "car%.PrimaryPart = nil", ""), ":Destroy%(%)", ".Parent = nil")
local GetIn = emu.require(SSS.Server.GetIn)
local Catalog = emu.require(RS.Shared.Models.Catalog)

-- The other player, on the road ahead of the camera.
local player = Instance.new("Player")
player.Name = "Other"
player.UserId = 7
player.Parent = game:GetService("Players")
local character = Instance.new("Model")
local root = Instance.new("Part")
root.Name = "HumanoidRootPart"
root.Size = Vector3.new(2, 2, 1)
root.CFrame = CFrame.new(10, 3, 0)
root.Parent = character
local humanoid = Instance.new("Humanoid")
humanoid.Health = 100
humanoid.HipHeight = 2
humanoid.Sit = false
humanoid.Parent = character
character.Parent = game.Workspace
character.PrimaryPart = root
player.Character = character
table.insert(Emu.players, player)
-- (This player, on foot: client/DriftFx asks whether they're up in the resort.)
local me = Instance.new("Player")
me.Name = "Me"
me.UserId = 1
me.Parent = game:GetService("Players")
game:GetService("Players").LocalPlayer = me
-- Flat road at y = 0.
roblox.implementMethod("Workspace", "Raycast", function(_, origin, dir)
	if dir.Y < 0 then
		return { Position = Vector3.new(origin.X, 0, origin.Z), Normal = Vector3.new(0, 1, 0), Instance = game.Workspace }
	end
	return nil
end)

local function check(cond, msg)
	if not cond then
		error(msg, 2)
	end
	print(`  ok   {msg}`)
end

local carCf = CFrame.new(14, 0, 0) * CFrame.Angles(0, math.pi / 2, 0)
local ok, why = GetIn.enter(player, towns, { uid = "visitor:local:1", model = "civic", color = "#1e88e5", cf = carCf })
check(ok == true, `the other player gets in a car ({why})`)
local car = character:FindFirstChild("Car")
local model = car:GetAttribute("Model")
check(type(model) == "string" and Catalog.WHEELS[model] ~= nil, `the car knows its model ({model})`)

-- Welds, as physics would hold them: each piece's place relative to the root. (Keyed by an
-- attribute: Lune's instances aren't the same table key from one lookup to the next.)
local welded = setmetatable({}, {
	__index = function(t, part)
		return rawget(t, part:GetAttribute("EmuI"))
	end,
	__newindex = function(t, part, v)
		rawset(t, part:GetAttribute("EmuI"), v)
	end,
})
local list = {}
for i, d in car:GetDescendants() do
	if d:IsA("BasePart") then
		d:SetAttribute("EmuI", i)
		table.insert(list, d)
		local w = d:FindFirstChildOfClass("WeldConstraint")
		if w then
			w.Enabled = true -- (Lune's WeldConstraint has no default to read)
		end
		welded[d] = { weld = w, rel = root.CFrame:ToObjectSpace(d.CFrame) }
	end
end
local function moveRoot(cf)
	root.CFrame = cf
	for _, part in list do
		local h = welded[part]
		if h.weld and h.weld.Enabled and not part.Anchored then
			part.CFrame = cf * h.rel
		end
	end
end

local OtherCars = emu.require(game:GetService("StarterPlayer").StarterPlayerScripts.Client.OtherCars)
local cam = game.Workspace.CurrentCamera
cam.CFrame = CFrame.lookAt(root.CFrame.Position + Vector3.new(0, 20, 60), root.CFrame.Position)

local wheelIds = {}
for _, n in Catalog.WHEELS[model] do
	wheelIds[tostring(n)] = true
end
local function wheelParts()
	local list = {}
	for _, d in car:GetChildren() do
		if wheelIds[d.Name] and d:IsA("BasePart") then
			table.insert(list, d)
		end
	end
	return list
end
local wheels = wheelParts()
check(#wheels >= 4, `the car has its wheels ({#wheels} pieces)`)

-- Drive straight on along the avatar's look (-Z) at 60 studs/s for a second.
local DT = 1 / 60
local function drive(frames, speed, yawRate, slide)
	for _ = 1, frames do
		clock += DT
		local cf = root.CFrame
		local heading = cf.LookVector
		local going = if slide then (CFrame.Angles(0, slide, 0) * heading) else heading
		local pos = cf.Position + going * speed * DT
		moveRoot(CFrame.new(pos) * (cf - cf.Position) * CFrame.Angles(0, yawRate * DT, 0))
		OtherCars.step(DT)
	end
end
drive(60, 60, 0, nil)
local loose = 0
for _, w in wheels do
	if w.Anchored then
		loose += 1
	end
end
check(loose == #wheels, "near the camera, the wheels are let go of the avatar to turn")
-- Each wheel still sits at its corner (same place relative to the root), but turned round its axle.
local worst, rolled = 0, 0
for _, w in wheels do
	local want = root.CFrame * welded[w].rel
	worst = math.max(worst, (w.CFrame.Position - want.Position).Magnitude)
	local a = want.RightVector:Dot(w.CFrame.RightVector)
	local b = want.UpVector:Dot(w.CFrame.UpVector)
	rolled = math.max(rolled, 1 - math.min(math.abs(a), math.abs(b)))
end
check(worst < 0.6, `the wheels stay on the car (worst {string.format("%.2f", worst)} studs off)`)
check(rolled > 0.01, "the wheels have rolled")

-- Turning: the front wheels swing, never past the 12 degree lock.
drive(40, 50, 1.2, nil)
local maxSteer = 0
for _, w in wheels do
	local want = root.CFrame * welded[w].rel
	local fwdWant = want:VectorToWorldSpace(Vector3.new(1, 0, 0))
	local fwdNow = w.CFrame:VectorToWorldSpace(Vector3.new(1, 0, 0))
	local flatW = Vector3.new(fwdWant.X, 0, fwdWant.Z).Unit
	local flatN = Vector3.new(fwdNow.X, 0, fwdNow.Z)
	if flatN.Magnitude > 0.3 then
		maxSteer = math.max(maxSteer, math.deg(math.acos(math.clamp(flatW:Dot(flatN.Unit), -1, 1))))
	end
end
check(maxSteer > 3 and maxSteer < 12.6, `the front wheels steer into the turn ({string.format("%.1f", maxSteer)} deg)`)

-- A drift: the nose points one way, the car slides 25 degrees off it.
drive(60, 60, 0.6, math.rad(25))
local marks = game.Workspace:FindFirstChild("DriftMarks")
local n = 0
for _, d in (marks and marks:GetChildren() or {}) do
	if d.Name == "SkidMark" then
		n += 1
	end
end
check(n > 20, `a drift leaves skid marks ({n})`)
local smoke = marks and marks:FindFirstChild("DriftSmoke")
check(smoke ~= nil and smoke:FindFirstChildOfClass("ParticleEmitter").Rate > 0, "and tyre smoke")
-- Sparks off both back tyres, behind the car's middle and inside its width, thrown back along the slide
-- and out to the outside of the bend (it's going left of its nose, so the outside is the left).
local sparks = {}
for _, d in marks:GetChildren() do
	if d.Name == "DriftSparks" then
		table.insert(sparks, d)
	end
end
check(#sparks == 2 and sparks[1].Sparks.Rate > 0 and sparks[2].Sparks.Rate > 0, "and sparks")
for _, d in sparks do
	local at = root.CFrame:PointToObjectSpace(d.CFrame.Position)
	check(at.Z > 2 and at.Z < 5.5 and math.abs(at.X) > 1.5 and math.abs(at.X) < 3.5, `from a back tyre ({string.format("%.1f, %.1f", at.X, at.Z)})`)
	local dir = root.CFrame:VectorToObjectSpace(d.CFrame.LookVector)
	check(dir.Z > 0.5 and dir.Y > 0, `flung back and up ({string.format("%.2f, %.2f, %.2f", dir.X, dir.Y, dir.Z)})`)
end
local left = if root.CFrame:PointToObjectSpace(sparks[1].CFrame.Position).X < 0 then 1 else 2
check(sparks[left].Sparks.Rate > sparks[3 - left].Sparks.Rate, "most off the tyre on the outside of the bend")
local function hue()
	return sparks[1].Sparks.Color.Keypoints[2].Value
end
check(hue().B < hue().R, "gold or orange at first")
drive(90, 60, 0.6, math.rad(25))
check(hue().B > hue().R, "blue once the drift is a long one")
check(burst == 0, "no burst while it goes on")
-- Straight again: the smoke stops, no new marks.
drive(30, 60, 0, nil)
local still = 0
for _, d in marks:GetChildren() do
	if d.Name == "DriftSmoke" and d:FindFirstChildOfClass("ParticleEmitter").Rate > 0 then
		still += 1
	end
end
check(still == 0, "driving straight, the smoke stops")
check(sparks[1].Sparks.Rate == 0 and sparks[2].Sparks.Rate == 0, "and the sparks")
check(burst > 0, `with a last burst ({burst})`)

-- Far off: the wheels go back on the car, straight, welded again.
cam.CFrame = CFrame.lookAt(root.CFrame.Position + Vector3.new(0, 20, 900), root.CFrame.Position)
OtherCars.step(DT)
local welds = 0
for _, w in wheels do
	if not w.Anchored and w:FindFirstChildOfClass("WeldConstraint").Enabled then
		welds += 1
	end
	local want = root.CFrame * welded[w].rel
	assert((w.CFrame.Position - want.Position).Magnitude < 0.01 and want.RightVector:Dot(w.CFrame.RightVector) > 0.999, "put back straight")
end
check(welds == #wheels, "far away, the wheels are welded back, straight")

-- Getting out: the car goes, nothing is left behind.
cam.CFrame = CFrame.lookAt(root.CFrame.Position + Vector3.new(0, 20, 60), root.CFrame.Position)
OtherCars.step(DT)
GetIn.exit(player)
OtherCars.step(DT)
check(character:FindFirstChild("Car") == nil, "out of the car, it's forgotten")
print("othercars: all ok")
