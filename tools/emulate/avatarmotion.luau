--!nocheck
-- Films a player running about with and without client/AvatarMotion, side by side, for film.mjs to draw.
--
--   lune run tools/emulate/avatarmotion.luau build/place.rbxl build/avatar.json [size 1] [stub|tall]
--
-- The walk under it is a stand-in for Roblox's own (which can't be read here). What's laid over it is the
-- real module's, run each frame on a jointed body. They set off, sprint, bend left and right, jump, and stop.

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Instance, Vector3, CFrame = roblox.Instance, roblox.Vector3, roblox.CFrame
local Emu = require("./roblox")
local Gui = require("./gui")
local Body = require("./r15run")

local place, out = process.args[1], process.args[2]
local s = tonumber(process.args[3] or "") or 1
local emu = Emu.load(place)
local game = emu.game
local Feel = emu.require(game:GetService("ReplicatedStorage").Shared.AvatarFeel)
local FPS = 60
local A = CFrame.Angles

-- What it does to a body, before the film: feet stay put as the knees bend, a left turn leans left and looks
-- left, nothing's put on twice, and a joint comes back to its own.
do
	local near = function(a, b) return (a - b).Magnitude < 1e-3 end
	local body, st = { hip = 2.1, thigh = 0.83, shin = 0.75 }, Feel.new()
	for _, dip in { 0.1, 0.4, 0.8 } do
		st.dip = dip
		local t = Feel.adds(st, body)
		local foot = t.Root * t.LeftHip * CFrame.new(0, -body.thigh, 0) * t.LeftKnee * CFrame.new(0, -body.shin, 0) * t.LeftAnkle
		assert(near(foot.Position, Vector3.new(0, -body.thigh - body.shin, 0)) and foot.UpVector.Y > 0.9999, `foot moved at {dip}`)
	end
	st = Feel.new()
	st.roll, st.turn = 0.15, 2
	local t = Feel.adds(st, body)
	assert(t.Root.UpVector.X < -0.05 and t.Neck.LookVector.X < 0, "left is left")
	local Motion = emu.require(game:GetService("StarterPlayer").StarterPlayerScripts.Client.AvatarMotion)
	local own = A(0.3, 0, 0)
	local joint = { name = "Waist", it = { Transform = own, Parent = true }, base = CFrame.new(), put = nil }
	local add = { Waist = A(0, 0, 0.2) }
	for _ = 1, 100 do
		Motion._lay({ joint }, add)
	end
	assert(near(joint.it.Transform.UpVector, (add.Waist * own).UpVector), "put on twice")
	joint.it.Transform = A(0.5, 0, 0) -- (its animation moves on)
	Motion._lay({ joint }, add)
	assert(near(joint.it.Transform.UpVector, (add.Waist * A(0.5, 0, 0)).UpVector), "follows its animation")
	Motion._off({ joint })
	assert(near(joint.it.Transform.UpVector, A(0.5, 0, 0).UpVector), "comes back")
	print("checks ok")
end

local folder = Instance.new("Folder")
folder.Parent = game.Workspace

-- How they go: speed, turning and height at a time.
local function course(t)
	local speed = if t < 0.5 then 0 elseif t < 6.7 then math.min(26, (t - 0.5) * 80) else math.max(0, 26 - (t - 6.7) * 110)
	local turn = if t > 1.6 and t < 2.9 then 1.9 elseif t > 3.1 and t < 4.4 then -1.9 else 0
	local function hop(from)
		local u = t - from
		local y = 50 * u - 98.1 * u * u
		return if u > 0 and y > 0 then y else 0, if u > 0 and y > 0 then 50 - 196.2 * u else 0
	end
	local y1, v1 = hop(5)
	local y2, v2 = hop(7.5)
	return speed, turn, y1 + y2, v1 + v2
end

local people = {}
for i, x in { -3.2, 3.2 } do
	local p = Body.new(s, folder)
	p.x, p.with, p.state = x, i == 2, Feel.new()
	people[i] = p
end
local order, parts, frames, cams = {}, {}, {}, {}
for _, d in folder:GetDescendants() do
	if d:IsA("BasePart") then
		table.insert(order, d)
		table.insert(parts, Gui.partOf(d))
	end
end
-- (Posts to run past, so the bends and the speed can be seen.)
for i = 0, 50 do
	for _, e in { -1, 1 } do
		local d = Instance.new("Part")
		d.Size, d.Color = Vector3.new(0.5, 0.06, 2.4), roblox.Color3.fromHex("#8f897c")
		d.CFrame = CFrame.new(e * 9, 0.03, -i * 6)
		table.insert(order, d)
		table.insert(parts, Gui.partOf(d))
	end
end
local heading, pos, seen, high = 0, Vector3.zero, nil, 0
for f = 0, math.floor(8.8 * FPS) - 1 do
	local t = f / FPS
	local speed, turn, y, vy = course(t)
	heading += turn / FPS
	local face = A(0, heading, 0)
	local v = face:VectorToWorldSpace(Vector3.new(0, vy, -speed))
	pos += Vector3.new(v.X, 0, v.Z) / FPS
	for _, p in people do
		-- (Both run the same line, side by side.)
		Body.step(p, CFrame.new(pos.X + p.x, p.stand + y, pos.Z) * face, speed, y > 0, 1 / FPS, p.with and function(pose)
			Feel.step(p.state, v, 1 / FPS, true)
			for n, c in Feel.adds(p.state, p.body) do
				pose[n] = c * (pose[n] or CFrame.new())
			end
		end)
	end
	seen = if seen then seen:Lerp(pos, 0.3) else pos
	local up = math.max(0, y - 2) * 0.8
	high = high + (up - high) * 0.2
	local eye = seen + Vector3.new(6.5, 6, 18)
	cams[f + 1] = { from = { eye.X, eye.Y, eye.Z }, at = { seen.X, 3 + high, seen.Z } }
	local row = {}
	for i, d in order do
		local c = { d.CFrame:GetComponents() }
		for j = 1, 12 do
			row[(i - 1) * 12 + j] = math.round(c[j] * 10000) / 10000
		end
	end
	frames[f + 1] = row
end
fs.writeFile(out, serde.encode("json", { fps = FPS, parts = parts, frames = frames, cams = cams, width = 24 }))
print(`filmed {#frames} frames`)
