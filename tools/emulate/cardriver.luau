--!nocheck
-- Films a driver at the wheel through a left and a right corner and a hard stop (shared/DriverPose), for
-- tools/emulate/film.mjs to draw. The meshes need the model build.
--
--   lune run tools/emulate/cardriver.luau build/place.rbxl build/driver.json <car>
--
-- FPS=60, TURN=<degrees> turns the car.

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Instance, CFrame, Color3 = roblox.Instance, roblox.CFrame, roblox.Color3
local person = require("./r15")

local place, out, id = process.args[1], process.args[2], process.args[3] or "miata"
local FPS = tonumber(process.env.FPS or "") or 60
local emu = Emu.load(place)
local game = emu.game
local Shared = game:GetService("ReplicatedStorage").Shared
Emu.fakeMeshPacks(emu)
local Builder = emu.require(Shared.Models.Builder)
Builder.loadMeshes(1)
local Gui = require("./gui")
local Driver = emu.require(game:GetService("ServerScriptService").Server.Driver)
local Pose = emu.require(Shared.DriverPose)

local car = Builder.build(id, Color3.fromHex("#1e88e5"))
car:ScaleTo(0.8)
car:PivotTo(CFrame.Angles(0, math.rad(tonumber(process.env.TURN or "") or 0), 0))
car.Parent = game.Workspace
local cab = assert(Driver.cabin(id), "no cabin")
local s, lean = Driver.scaleFor(person(1), cab, 0.8)
local rig = person(s)
Driver.place(rig, cab, 0.8, car:GetPivot(), lean)
local LOOK = { Head = "#e8b98f", UpperTorso = "#d6483b", LowerTorso = "#2f3b52", Handle = "#4a2f1d", Hand = "#e8b98f", UpperArm = "#d6483b", LowerArm = "#e8b98f", Leg = "#2f3b52", Foot = "#1c1c1c" }
local order, parts = {}, {}
for _, d in car:GetDescendants() do
	if d:IsA("BasePart") and d.Transparency < 1 then
		table.insert(order, d)
	end
end
for _, d in rig:GetDescendants() do
	if d:IsA("BasePart") then
		for n, c in LOOK do
			if d.Name:find(n) and (n == "Handle" or d.Name ~= "Handle") then
				d.Color = Color3.fromHex(c)
			end
		end
		table.insert(order, d)
	end
end
for i, d in order do
	parts[i] = Gui.partOf(d)
end
local at = car:GetPivot()
local m = Pose.measure(rig)
local hair = rig:FindFirstChild("Handle", true)
local hangs = rig.Head.CFrame:ToObjectSpace(hair.CFrame)
local frames = {}
local steer, side, ahead = 0, 0, 0
for f = 0, FPS * 4 - 1 do
	local t = f / FPS
	local want = if t < 0.4 then 0 elseif t < 1.4 then -1 elseif t < 2.6 then 1 else 0
	local dt = 1 / FPS
	steer += math.clamp(want - steer, -5 * dt, 5 * dt)
	side += (steer * 90 - side) * (1 - math.exp(-9 * dt))
	ahead += ((if t > 2.9 and t < 3.5 then -110 else 0) - ahead) * (1 - math.exp(-7 * dt))
	for name, cf in Pose.pose(m, cab, 0.8, lean, Pose.move(steer, side, ahead)) do
		rig[name].CFrame = at * cf
	end
	hair.CFrame = rig.Head.CFrame * hangs
	local here = {}
	for i, d in order do
		here[i] = { d.CFrame:GetComponents() }
	end
	table.insert(frames, here)
end
local rows = {}
for f, here in frames do
	local row = {}
	for i = 1, #order do
		local c = here[i] 
		for j = 1, 12 do
			row[(i - 1) * 12 + j] = math.round(c[j] * 10000) / 10000
		end
	end
	rows[f] = row
end
fs.writeFile(out, serde.encode("json", { fps = FPS, parts = parts, frames = rows, width = 60 }))
print(`filmed {#rows} frames, {#order} parts`)
