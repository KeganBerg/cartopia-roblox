--!nocheck
-- Seats a stand-in R15 avatar (default proportions, with hair) in every car's driver's seat with
-- server/Driver and checks it fits: head and hair under the roof, hands on the wheel's rim, feet
-- on the pedals. Cabins come from a model build's JSON (tools/models/build.mjs, web units).
-- Writes every posed part (car-model frame, studs at the car's scale 1) for a preview.
--
--   rojo build -o build/place.rbxl && lune run tools/emulate/driver.luau build/place.rbxl build/models.json [out.json]

local process = require("@lune/process")
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Vector3, CFrame = roblox.Vector3, roblox.CFrame

local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

local data = serde.decode("json", fs.readFile(process.args[2] or "build/models.json"))
local Catalog = emu.require(RS.Shared.Models.Catalog)
local SCALE = 10
local function v3(t)
	return Vector3.new(t[1] * SCALE, t[2] * SCALE, t[3] * SCALE)
end
Catalog.CABINS = {}
for id, c in data.cabins do
	Catalog.CABINS[id] = { hip = v3(c.hip), back = c.back, wheel = v3(c.wheel), tilt = c.tilt, rim = c.rim * SCALE, pedals = v3(c.pedals), roof = c.roof * SCALE }
end
local Driver = emu.require(SSS.Server.Driver)
local Pose = emu.require(RS.Shared.DriverPose)

local rig = require("./r15")

local out = {}
local worst = { head = -math.huge, hand = 0, foot = 0 }
local bad = 0
local turned, rise = 0, 0
local ids = {}
for id in Catalog.CABINS do
	table.insert(ids, id)
end
table.sort(ids)
for _, id in ids do
	local cab = Catalog.CABINS[id]
	for _, k in { 0.8, 1 } do
		local s, lean = Driver.scaleFor(rig(1), cab, k)
		local r = rig(s)
		Driver.place(r, cab, k, CFrame.new(), lean)
		-- Head and hair top against the roof over the hips.
		local top = -math.huge
		for _, d in r:GetDescendants() do
			if d:IsA("BasePart") and (d.Name == "Head" or d.Name == "Handle") then
				top = math.max(top, d.CFrame.Position.Y + d.Size.Y / 2)
			end
		end
		local room = top - (cab.hip.Y + math.min(cab.roof, Driver.MAX_ROOF)) * k
		local grip = r.LeftHand.CFrame * r.LeftHand.LeftGripAttachment.Position
		local rim = cab.rim * k
		local want = cab.wheel * k + Vector3.new(rim * 0.82, math.cos(cab.tilt) * rim * 0.57, math.sin(cab.tilt) * rim * 0.57)
		local hand = (grip - want).Magnitude / k
		local ankle = r.RightFoot.CFrame * r.RightFoot.RightAnkleRigAttachment.Position
		local foot = (Vector3.new(ankle.X, 0, ankle.Z) - Vector3.new(cab.pedals.X * k - rim * 0.45 * k, 0, cab.pedals.Z * k - r.RightFoot.Size.Z * 0.25)).Magnitude / k
		worst.head = math.max(worst.head, room / k)
		worst.hand = math.max(worst.hand, hand)
		worst.foot = math.max(worst.foot, foot)
		-- Driving hard either way: the hands stay on the rim, and the head goes no higher.
		local m = Pose.measure(r)
		for _, dir in { -1, 1 } do
			local moved = Pose.pose(m, cab, k, lean, Pose.move(dir, dir * 120, -120))
			for i, side in { "Left", "Right" } do
				local h = moved[side .. "Hand"] * r[side .. "Hand"][side .. "GripAttachment"].Position
				local off = math.abs((h - cab.wheel * k).Magnitude - rim) / k
				turned = math.max(turned, off)
				if off > 0.25 then
					print("     ", id, k, side, "hand is", off, "off the turned wheel")
				end
			end
			rise = math.max(rise, (moved.Head.Position.Y - r.Head.CFrame.Position.Y) / k)
		end
		local flag = room > 0 or hand > 0.4
		if flag then
			bad += 1
		end
		if k == 1 then
			local parts = {}
			for _, d in r:GetDescendants() do
				if d:IsA("BasePart") then
					local cf = d.CFrame
					local p = cf.Position
					local rx, ry, rz = cf:ToOrientation()
					table.insert(parts, { name = d.Name, p = { p.X, p.Y, p.Z }, r = { rx, ry, rz }, s = { d.Size.X, d.Size.Y, d.Size.Z } })
				end
			end
			out[id] = { scale = s, parts = parts }
		end
		print(string.format("%s %-14s k=%.1f lean %.2f scale %.2f head %+.2f hand %.2f foot %.2f", flag and "BAD " or "  ok", id, k, lean, s, room / k, hand, foot))
	end
end
print(string.format("worst: head %+.2f studs over the roof, hand %.2f off the rim, foot %.2f off the pedal; %d bad", worst.head, worst.hand, worst.foot, bad))
print(string.format("driving hard: hand %.2f off the rim, head %+.2f studs", turned, rise))
if process.args[3] then
	fs.writeFile(process.args[3], serde.encode("json", out))
end
if bad > 0 then
	process.exit(1)
end
