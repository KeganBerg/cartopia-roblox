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
local Instance, Vector3, CFrame = roblox.Instance, roblox.Vector3, roblox.CFrame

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

-- Roblox's default R15 body (blocky), with hair, at a share `s` of its size.
local BODY = {
	LowerTorso = { size = { 2, 0.4, 1 }, att = { WaistRigAttachment = { 0, 0.2, 0 }, LeftHipRigAttachment = { -0.5, -0.2, 0 }, RightHipRigAttachment = { 0.5, -0.2, 0 } } },
	UpperTorso = { size = { 2, 1.6, 1 }, att = { WaistRigAttachment = { 0, -0.8, 0 }, NeckRigAttachment = { 0, 0.8, 0 }, LeftShoulderRigAttachment = { -1, 0.56, 0 }, RightShoulderRigAttachment = { 1, 0.56, 0 } } },
	Head = { size = { 1.2, 1.2, 1.2 }, att = { NeckRigAttachment = { 0, -0.6, 0 }, HairAttachment = { 0, 0.6, 0 } } },
	LeftUpperArm = { size = { 1, 1.17, 1 }, att = { LeftShoulderRigAttachment = { 0.5, 0.4, 0 }, LeftElbowRigAttachment = { 0, -0.39, 0 } } },
	LeftLowerArm = { size = { 1, 1.05, 1 }, att = { LeftElbowRigAttachment = { 0, 0.18, 0 }, LeftWristRigAttachment = { 0, -0.53, 0 } } },
	LeftHand = { size = { 1, 0.3, 1 }, att = { LeftWristRigAttachment = { 0, 0.13, 0 }, LeftGripAttachment = { 0, -0.15, 0 } } },
	LeftUpperLeg = { size = { 1, 1.22, 1 }, att = { LeftHipRigAttachment = { 0, 0.42, 0 }, LeftKneeRigAttachment = { 0, -0.41, 0 } } },
	LeftLowerLeg = { size = { 1, 1.19, 1 }, att = { LeftKneeRigAttachment = { 0, 0.2, 0 }, LeftAnkleRigAttachment = { 0, -0.55, 0 } } },
	LeftFoot = { size = { 1, 0.3, 1 }, att = { LeftAnkleRigAttachment = { 0, 0.1, 0 } } },
}
for name, p in table.clone(BODY) do
	if name:sub(1, 4) == "Left" then
		local att = {}
		for a, at in p.att do
			att[a:gsub("^Left", "Right")] = { (a:find("Shoulder") and -at[1] or at[1]), at[2], at[3] }
		end
		BODY[name:gsub("^Left", "Right")] = { size = p.size, att = att }
	end
end

local function rig(s)
	local m = Instance.new("Model")
	for name, p in BODY do
		local part = Instance.new("Part")
		part.Name = name
		part.Size = Vector3.new(p.size[1] * s, p.size[2] * s, p.size[3] * s)
		for a, at in p.att do
			local x = Instance.new("Attachment")
			x.Name = a
			-- (Lune keeps an attachment's Position and CFrame apart: set both.)
			x.Position = Vector3.new(at[1] * s, at[2] * s, at[3] * s)
			x.CFrame = CFrame.new(x.Position)
			x.Parent = part
		end
		part.Parent = m
	end
	local hair = Instance.new("Accessory")
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(1.3 * s, 0.5 * s, 1.3 * s)
	local ha = Instance.new("Attachment")
	ha.Name = "HairAttachment"
	ha.Position = Vector3.new(0, -0.1 * s, 0)
	ha.CFrame = CFrame.new(ha.Position)
	ha.Parent = handle
	handle.Parent = hair
	hair.Parent = m
	return m
end

local out = {}
local worst = { head = -math.huge, hand = 0, foot = 0 }
local bad = 0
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
if process.args[3] then
	fs.writeFile(process.args[3], serde.encode("json", out))
end
if bad > 0 then
	process.exit(1)
end
