--!nocheck
-- This week's barn finds in 3D (client/BarnFinds over client/Farmland): a barn (or the shed) with
-- its doors shut, then opened with the car under its tarp, the car revealed, the crumpled tarp
-- once found; for render.mjs:
--   lune run tools/emulate/barn3d.luau build/place.rbxl <slot 1-6> <shut|tarp|car|pile> [out.json]
-- writes the parts and a camera (out.json's "camera") looking in through the doors.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Gui = require("./gui")
local Instance, Vector3, CFrame = roblox.Instance, roblox.Vector3, roblox.CFrame

local frames = {}
for _, ev in { "RenderStepped", "Heartbeat" } do
	roblox.implementProperty("RunService", ev, function()
		return {
			Connect = function(_, fn)
				table.insert(frames, fn)
				return { Disconnect = function() end, Connected = true }
			end,
		}
	end)
end
roblox.implementProperty("ProximityPromptService", "PromptTriggered", function()
	return { Connect = function() return { Disconnect = function() end } end }
end)
roblox.implementProperty("Humanoid", "Sit", function()
	return false
end)
roblox.implementProperty("Humanoid", "SeatPart", function()
	return nil
end)
pcall(roblox.implementMethod, "Workspace", "Raycast", function()
	return nil
end)
_G.serverTimeNow = function()
	return os.time()
end
local Emu = require("./roblox")
local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local Barn = emu.require(RS.Shared.BarnFinds)
local Builder = emu.require(RS.Shared.Models.Builder)
Emu.fakeMeshPacks(emu)
pcall(Builder.loadMeshes, 1)

local i = tonumber(process.args[2] or "1")
local mode = process.args[3] or "shut"
local out = process.args[4] or "build/barn3d.json"
local w = Barn.weekOf(game.Workspace:GetServerTimeNow())
local slot = Barn.slot(w, i)

local world = Instance.new("Folder")
world.Name = "World"
world:SetAttribute("Reach", 4700)
world.Parent = game.Workspace
local remote = Instance.new("RemoteEvent")
remote.Name = "BarnFinds"
remote.Parent = RS
local player = Instance.new("Player")
Instance.new("PlayerGui").Parent = player
game:GetService("Players").LocalPlayer = player
player.Parent = game:GetService("Players")
local character = Instance.new("Model")
character.Name = "Player1"
local hrp = Instance.new("Part")
hrp.Name = "HumanoidRootPart"
hrp.Parent = character
character.Parent = game.Workspace
player.Character = character
Emu.players = { player }
local door = Vector3.new(slot.door[1], slot.door[2], slot.door[3])
local inside = Vector3.new(slot.x, slot.y, slot.z)
local out1 = (door - inside) * Vector3.new(1, 0, 1)
out1 = out1.Unit
hrp.CFrame = CFrame.new(door + out1 * 6 + Vector3.new(0, 3, 0))
if mode == "tow" then
	player:SetAttribute("BarnTow", Barn.towTag(w, i, slot.model))
	player:SetAttribute("Driving", true)
end
local rec = Barn.clean(nil)
if mode == "pile" then
	rec = Barn.deliver(rec, w, i)
end
player:SetAttribute("Barn", Barn.encode(rec))

local cam = game.Workspace.CurrentCamera
local eye = door + out1 * 34 + Vector3.new(0, 9, 0) + out1:Cross(Vector3.yAxis) * 8
cam.CFrame = CFrame.lookAt(eye, inside + Vector3.new(0, 2, 0))

local Farmland = emu.require(Client.Farmland)
Farmland.start()
local BarnFinds = emu.require(Client.BarnFinds)
local co = coroutine.wrap(BarnFinds.start)
co({ toast = print }, { found = function() end, home = function() end })
local seenErr = {}
local function run(n)
	for _ = 1, n do
		Emu.resumeWaits()
		for _, fn in frames do
			local ok, err = pcall(fn, 0.6)
			if not ok and not seenErr[tostring(err)] then
				seenErr[tostring(err)] = true
				print("frame error:", err)
			end
		end
	end
end
run(tonumber(process.env.FRAMES or "900"))
if mode == "tow" then
	-- The player's own car (a Bumble Bubble) driving a curve out of the yard, the find behind it.
	local car = BarnFinds.rustyCar("woodie")
	car.Name = "Car"
	car.Parent = character
	local c0 = door + out1 * 30
	for k = 0, 40 do
		local a = k / 40 * 1.2
		local side = out1:Cross(Vector3.yAxis)
		local p = c0 + out1 * (math.sin(a) * 25) + side * ((1 - math.cos(a)) * 25)
		local dir = out1 * math.cos(a) + side * math.sin(a)
		-- As in the game: the car is welded round the avatar and has no PrimaryPart, so its own
		-- pivot stays where it was spawned while its parts move with the avatar's root.
		pcall(function() car.PrimaryPart = nil end)
		car:PivotTo(CFrame.lookAt(p, p - dir))
		car.WorldPivot = CFrame.new(c0)
		hrp.CFrame = CFrame.lookAt(p, p + dir) + Vector3.new(0, hrp.Size.Y / 2 + 2, 0)
		run(1)
	end
	if process.env.REVERSE then
		-- Then backing up 30 studs, turning a little: the find must stay behind, never in the car.
		local here = hrp.CFrame
		local worst = math.huge
		for k = 1, 30 do
			here = here * CFrame.Angles(0, 0.02, 0) * CFrame.new(0, 0, 1)
			hrp.CFrame = here
			car:PivotTo(here * CFrame.new(0, -(hrp.Size.Y / 2 + 2), 0) * CFrame.Angles(0, math.pi, 0))
			car.WorldPivot = CFrame.new(c0)
			run(1)
			local tw = game.Workspace.BarnFindsView:FindFirstChild("BarnTow")
			if tw then
				worst = math.min(worst, ((tw:GetPivot().Position - here.Position) * Vector3.new(1, 0, 1)).Magnitude)
			end
		end
		print("reversing: nearest tow centre to car centre", worst)
	end
	car.WorldPivot = hrp.CFrame * CFrame.new(0, -(hrp.Size.Y / 2 + 2), 0) * CFrame.Angles(0, math.pi, 0)
	local cp = car:GetPivot().Position
	local tow = game.Workspace.BarnFindsView:FindFirstChild("BarnTow")
	print("car", car:GetPivot().Position, "front", -car:GetPivot().LookVector, "ext", car:GetExtentsSize())
	if tow then
		print("tow", tow:GetPivot().Position, "front", -tow:GetPivot().LookVector, "ext", tow:GetExtentsSize())
	end
	for _, b in game.Workspace.BarnFindsView:GetChildren() do
		if b.Name == "TowBar" then
			print("bar", b.CFrame.Position, b.Size)
		end
	end
	local fwd = -car:GetPivot().LookVector
	local right = fwd:Cross(Vector3.yAxis)
	inside = cp - fwd * 7
	eye = inside + right * 24 + fwd * 4 + Vector3.new(0, 10, 0)
	cam.CFrame = CFrame.lookAt(eye, inside)
	for _, d in car:GetDescendants() do
		if d:IsA("BasePart") then
			d.Parent = game.Workspace.BarnFindsView
		end
	end
end
if mode ~= "shut" then
	BarnFinds.open(i)
	run(20)
end
local parts = {}
for _, root in { game.Workspace:FindFirstChild("Farmland"), game.Workspace:FindFirstChild("BarnFindsView") } do
	for _, p in root:GetDescendants() do
		local ok, ltm = pcall(function()
			return p.LocalTransparencyModifier
		end)
		if p:IsA("BasePart") and p.Transparency < 1 and (not ok or ltm < 1) and (p.CFrame.Position - inside).Magnitude < 160 then
			table.insert(parts, Gui.partOf(p))
		end
	end
end
-- NIGHT=1: the scene by night, lit by its own lamps (the barn's lantern).
local lights = {}
for _, l in game.Workspace.BarnFindsView:GetDescendants() do
	if l:IsA("PointLight") and l.Enabled and l.Parent:IsA("BasePart") then
		local at = l.Parent.CFrame.Position
		table.insert(lights, { kind = "PointLight", at = { at.X, at.Y, at.Z }, color = l.Color:ToHex(), range = l.Range, brightness = l.Brightness * tonumber(process.env.GLOW or "0.3") })
	end
end
local night = if process.env.NIGHT then { sun = 0.05, ambient = 0.25 } else nil
fs.writeFile(out, serde.encode("json", { parts = parts, lights = lights, night = night, camera = { from = { eye.X, eye.Y, eye.Z }, at = { inside.X, inside.Y + 2, inside.Z }, fov = 50, near = 0.5 } }))
print(`slot {i} ({slot.id}) {mode}: {#parts} parts`)
