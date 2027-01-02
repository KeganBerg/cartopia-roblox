--!nocheck
-- Films a player's footsteps and dust (client/Footsteps) over each ground, and lists every sound they make.
--
--   lune run tools/emulate/footsteps.luau build/place.rbxl build/steps.json
--   node tools/emulate/film.mjs <web> build/steps.json build/steps.mp4
--   python3 -I tools/audio/stepmix.py <recordings folder> build/steps.json build/steps.mp4 out.mp4
--
-- The real modules run on a jointed stand-in body, whose run is a stand-in for Roblox's own. They walk, then
-- sprint over road, grass, earth, boards and snow, jump, and pull up. Says how the steps fell, too.

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Instance, Vector3, CFrame, Color3 = roblox.Instance, roblox.Vector3, roblox.CFrame, roblox.Color3
local Emu = require("./roblox")
local Gui = require("./gui")
local Body = require("./r15run")

local place, out = process.args[1], process.args[2]
local FPS = tonumber(process.env.FPS or "") or 60
local emu = Emu.load(place)
local game = emu.game
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local Feel = emu.require(game:GetService("ReplicatedStorage").Shared.AvatarFeel)
local M = roblox.Enum.Material

-- The grounds, each this long.
local LONG = 24
local GROUNDS = { { M.Asphalt, "#5b5e63" }, { M.Grass, "#6f9a4b" }, { M.Ground, "#8d6f4f" }, { M.WoodPlanks, "#a77b4f" }, { M.Snow, "#eef3f8" }, { M.Asphalt, "#5b5e63" } }
local function groundAt(z)
	return GROUNDS[math.clamp(math.floor(-z / LONG) + 1, 1, #GROUNDS)]
end

-- Stand-ins: the ray down, the sounds, and the dust in the air.
roblox.implementMethod("Workspace", "Raycast", function(_, origin, dir)
	return if origin.Y + dir.Y < 0 then { Position = Vector3.new(origin.X, 0, origin.Z), Material = groundAt(origin.Z)[1] } else nil
end)
local now, sounds, air = 0, {}, {}
local rng = 7
local function rnd(a, b)
	rng = rng * 16807 % 2147483647
	return a + (b - a) * rng / 2147483647
end
local Mixer = emu.require(Client.Sounds.Mixer)
local playing
Mixer.sound = function()
	local s = {}
	s.Play = function()
		table.insert(sounds, { t = now, start = s.from, volume = s.Volume, speed = s.PlaybackSpeed })
	end
	s.Destroy = function() end
	playing = s
	return s
end
Mixer.region = function(s, from)
	s.from = from
end
local function along(seq, u)
	local k = seq.Keypoints
	for i = 1, #k - 1 do
		if u <= k[i + 1].Time then
			return k[i].Value + (k[i + 1].Value - k[i].Value) * (u - k[i].Time) / (k[i + 1].Time - k[i].Time)
		end
	end
	return k[#k].Value
end
local emitted = 0
roblox.implementMethod("ParticleEmitter", "Emit", function(e, n)
	emitted += n
	for _ = 1, n do
		local cf, sz = e.Parent.CFrame, e.Parent.Size
		local a, b = math.rad(rnd(-e.SpreadAngle.X, e.SpreadAngle.X)), math.rad(rnd(-e.SpreadAngle.Y, e.SpreadAngle.Y))
		table.insert(air, {
			at = (cf * CFrame.new(rnd(-sz.X, sz.X) / 2, rnd(-sz.Y, sz.Y) / 2, rnd(-sz.Z, sz.Z) / 2)).Position,
			v = (cf * CFrame.Angles(0, a, 0) * CFrame.Angles(b, 0, 0)).LookVector * rnd(e.Speed.Min, e.Speed.Max),
			born = now, life = rnd(e.Lifetime.Min, e.Lifetime.Max), turn = rnd(0, 6.28), size = e.Size, clear = e.Transparency, drag = e.Drag, up = e.Acceleration,
			colour = "#" .. e.Color.Keypoints[1].Value:ToHex(),
		})
	end
end)
local Footsteps = emu.require(Client.Footsteps)

local folder = Instance.new("Folder")
folder.Parent = game.Workspace
local p = Body.new(1, folder)
local root = Instance.new("Part")
root.Name = "HumanoidRootPart"
root.Size = Vector3.new(2, 2, 1)
root.Transparency = 1
root.Parent = p.m
local order, parts, frames, cams, puffs = {}, {}, {}, {}, {}
for _, d in folder:GetDescendants() do
	if d:IsA("BasePart") and d ~= root then
		table.insert(order, d)
		table.insert(parts, Gui.partOf(d))
	end
end
for i, g in GROUNDS do
	local d = Instance.new("Part")
	d.Size, d.Color = Vector3.new(60, 0.02, LONG), Color3.fromHex(g[2])
	d.CFrame = CFrame.new(0, 0.01, -(i - 0.5) * LONG)
	table.insert(order, d)
	table.insert(parts, Gui.partOf(d))
end

-- Walks, then sprints, jumps (on the snow), lands and pulls up on the road.
local function speedAt(t)
	return if t < 0.4 then 0 elseif t < 1.9 then math.min(16, (t - 0.4) * 80) elseif t < 6.15 then math.min(26, 16 + (t - 1.9) * 60) else math.max(0, 26 - (t - 6.15) * 110)
end
local function hop(t, from)
	local u = t - from
	local y = 50 * u - 98.1 * u * u
	return if u > 0 and y > 0 then y else 0, if u > 0 and y > 0 then 50 - 196.2 * u else 0
end
-- Each ground has its own step.
for i, want in { "hard", "grass", "earth", "wood", "snow" } do
	assert(Footsteps.ground(GROUNDS[i][1]).sound == want, want)
end
local state, feet = Feel.new(), Footsteps.new(p.m)
local z, seen, high = -4, nil, 0
for f = 0, math.floor(8.4 * FPS) - 1 do
	local t = f / FPS
	now = t
	local speed = speedAt(t)
	local y1, v1 = hop(t, 4.7)
	local y2, v2 = hop(t, 7)
	local y, vy = y1 + y2, v1 + v2
	z -= speed / FPS
	local cf = CFrame.new(0, p.stand + y, z)
	Body.step(p, cf, speed, y > 0, 1 / FPS, function(pose)
		Feel.step(state, Vector3.new(0, vy, -speed), 1 / FPS, true)
		for n, c in Feel.adds(state, p.body) do
			pose[n] = c * (pose[n] or CFrame.new())
		end
	end)
	-- (Lune's parts don't move by themselves: the root stands in for its speed too.)
	root.CFrame = cf
	local still = { Position = cf.Position, CFrame = cf, AssemblyLinearVelocity = Vector3.new(0, vy, -speed), FindFirstChild = function() return nil end }
	if y == 0 or state.landed > 0 then
		feet.left, feet.right = { Position = p.m.LeftFoot.CFrame.Position, Size = p.m.LeftFoot.Size }, { Position = p.m.RightFoot.CFrame.Position, Size = p.m.RightFoot.Size }
		Footsteps.step(feet, p.m, still, state.speed, state.sprint, state.landed, state.push, 16, false, 1 / FPS)
	end
	local list = {}
	for i = #air, 1, -1 do
		local a = air[i]
		local u = (t - a.born) / a.life
		if u >= 1 then
			table.remove(air, i)
		else
			a.v = a.v * (0.5 ^ (a.drag / FPS)) + a.up / FPS
			a.at += a.v / FPS
			table.insert(list, { at = { a.at.X, a.at.Y, a.at.Z }, size = along(a.size, u), alpha = 1 - along(a.clear, u), turn = a.turn, colour = a.colour })
		end
	end
	puffs[f + 1] = list
	local pos = Vector3.new(0, 0, z)
	seen = if seen then seen:Lerp(pos, 1 - 0.7 ^ (60 / FPS)) else pos
	high += (math.max(0, y - 2) * 0.7 - high) * 0.2
	cams[f + 1] = { from = { 11, 5 + high, seen.Z + 11 }, at = { 0, 2.3 + high, seen.Z - 1 } }
	local row = {}
	for i, d in order do
		local c = { d.CFrame:GetComponents() }
		for j = 1, 12 do
			row[(i - 1) * 12 + j] = math.round(c[j] * 10000) / 10000
		end
	end
	frames[f + 1] = row
end
local gaps = {}
for i = 2, #sounds do
	table.insert(gaps, string.format("%.2f", sounds[i].t - sounds[i - 1].t))
end
print(`{#sounds} sounds, gaps {table.concat(gaps, " ")}`)
print(`{emitted} puffs of dust in all`)
fs.writeFile(out, serde.encode("json", { fps = FPS, parts = parts, frames = frames, cams = cams, puffs = puffs, sounds = sounds, width = 24 }))
