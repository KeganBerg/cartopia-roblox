--!nocheck
-- Pictures the New Year's Eve fireworks (shared/Fireworks, client/Fireworks) over the Hub:
--
--   lune run tools/emulate/fireworks.luau build/place.rbxl
--
-- Runs the client's show at the server clock a frame at a time, catching every particle the
-- emitters give off (Roblox's own particles don't run here) and moving each as Roblox would
-- (speed, drag halving the speed every 1/Drag s, acceleration), then writes the Hub's parts with
-- the sparks alive at each shot's moment for tools/emulate/render.mjs (S.sparks, S.night):
--   build/fireworks.json            the Hub and its tower (no sparks)
--   build/fireworks-<shot>.json     the Hub at night with the sparks at that moment
--   build/fireworks-<shot>-gui.json the screen then (countdown, HAPPY NEW YEAR, the pill)
-- SIZE=844x390 lays the screens out at a phone's size. AT=<s> adds a shot at that second.

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Gui = require("./gui")
local Instance, Vector3, CFrame = roblox.Instance, roblox.Vector3, roblox.CFrame

local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local TownView = emu.require(SSS.Server.TownView)
local World = emu.require(SSS.Server.World)
local Fw = emu.require(RS.Shared.Fireworks)
emu.require(RS.Shared.Models.Catalog).SEASON = "winter"

-- CollectionService tags (the tower's board labels), kept here.
local tagged = {}
pcall(roblox.implementMethod, "CollectionService", "AddTag", function(_, inst, tag)
	tagged[tag] = tagged[tag] or {}
	table.insert(tagged[tag], inst)
end)
pcall(roblox.implementMethod, "CollectionService", "GetTagged", function(_, tag)
	return tagged[tag] or {}
end)

-- The tower is up until DRESS_TO: World builds it when os.time() is before then.
TownView.sharedGround = true
local world = World.build(game.Workspace, TownView.MEADOW, function(p)
	TownView.groundTexture(p, "meadow", Vector3.new(80, 0, 80))
end, TownView.GRASS)

-- ---------- Particles ----------
local simT = 0
local sparks = {}
local function seqAt(s, f)
	local kps = s.Keypoints
	for i = 2, #kps do
		if f <= kps[i].Time then
			local a, b = kps[i - 1], kps[i]
			local k = (f - a.Time) / math.max(b.Time - a.Time, 1e-6)
			return a.Value + (b.Value - a.Value) * k
		end
	end
	return kps[#kps].Value
end
local function colAt(s, f)
	local kps = s.Keypoints
	for i = 2, #kps do
		if f <= kps[i].Time then
			local a, b = kps[i - 1], kps[i]
			local k = (f - a.Time) / math.max(b.Time - a.Time, 1e-6)
			return a.Value:Lerp(b.Value, k)
		end
	end
	return kps[#kps].Value
end
local function worldCF(att)
	local part = att.Parent
	return part.CFrame * att.CFrame
end
local function emit(e, n)
	local att = e.Parent
	if not att or not att:IsA("Attachment") then
		return
	end
	local cf = worldCF(att)
	for _ = 1, n do
		local sx, sy = e.SpreadAngle.X, e.SpreadAngle.Y
		local dir
		if sx >= 179 and sy >= 179 then
			local z = math.random() * 2 - 1
			local a = math.random() * math.pi * 2
			local r = math.sqrt(1 - z * z)
			dir = Vector3.new(r * math.cos(a), z, r * math.sin(a))
		else
			local ax = math.rad((math.random() * 2 - 1) * sx)
			local ay = math.rad((math.random() * 2 - 1) * sy)
			dir = (cf.Rotation * CFrame.Angles(ay, 0, ax)).UpVector
		end
		local sp = e.Speed.Min + (e.Speed.Max - e.Speed.Min) * math.random()
		local life = e.Lifetime.Min + (e.Lifetime.Max - e.Lifetime.Min) * math.random()
		table.insert(sparks, {
			p0 = cf.Position, v0 = dir * sp, t0 = simT, life = life, drag = e.Drag, acc = e.Acceleration,
			size = e.Size, color = e.Color, trans = e.Transparency,
			rot = math.rad(e.Rotation.Min),
			squash = if e.Orientation == roblox.Enum.ParticleOrientation.VelocityParallel then e.Squash else nil,
		})
	end
end
roblox.implementMethod("ParticleEmitter", "Emit", function(self, n)
	emit(self, n or 1)
end)

local EYE = Vector3.new(0, 6, 140) -- where the pictures are taken from
local streaks = {}
local function snapshot(T)
	local out = {}
	streaks = {}
	for _, s in sparks do
		local t = T - s.t0
		if t >= 0 and t <= s.life then
			local k = s.drag * math.log(2)
			local p
			if k > 1e-4 then
				local e = (1 - math.exp(-k * t)) / k
				p = s.p0 + s.v0 * e + s.acc * ((t - e) / k)
			else
				p = s.p0 + s.v0 * t + s.acc * (0.5 * t * t)
			end
			local f = t / s.life
			local c = colAt(s.color, f)
			local op = 1 - seqAt(s.trans, f)
			local size = seqAt(s.size, f)
			if s.squash then
				-- Squash stretches the picture up its own height to (1 + squash) its size. As Roblox does it
				-- (seen in Studio), that height lies along the flight only at Rotation -90 or 90: at 0 it
				-- lies across it.
				local v = if k > 1e-4 then s.v0 * math.exp(-k * t) + s.acc * ((1 - math.exp(-k * t)) / k) else s.v0 + s.acc * t
				local len = size * (1 + seqAt(s.squash, f))
				local fly = if v.Magnitude > 1e-3 then v.Unit else Vector3.new(0, -1, 0)
				local across = fly:Cross(EYE - p)
				across = if across.Magnitude > 1e-3 then across.Unit else Vector3.new(1, 0, 0)
				local d = across * math.cos(s.rot) - fly * math.sin(s.rot)
				local a, b = p + d * (len / 2), p - d * (len / 2)
				table.insert(streaks, { a.X, a.Y, a.Z, b.X, b.Y, b.Z, c:ToHex(), op, size })
			else
				table.insert(out, { p.X, p.Y, p.Z, c:ToHex(), size, op })
			end
		end
	end
	return out
end

-- ---------- The client ----------
local player = Instance.new("Player")
player.Name = "Player1"
player.UserId = 1
local players = game:GetService("Players")
players.LocalPlayer = player
player.Parent = players
local pg = Instance.new("PlayerGui")
pg.Parent = player
local W, H = 1280, 800
if process.env.SIZE then
	local w, h = string.match(process.env.SIZE, "(%d+)x(%d+)")
	W, H = tonumber(w), tonumber(h)
end
local cam = Instance.new("Camera")
cam.Parent = game.Workspace
game.Workspace.CurrentCamera = cam
pcall(function()
	cam.ViewportSize = roblox.Vector2.new(W, H)
end)
local LOOK = Vector3.new(0, 150, -60)
cam.CFrame = CFrame.lookAt(EYE, LOOK)

local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local CFw = emu.require(Client.Fireworks)
local SHOW = Fw.midnightOf(-5) -- New York's
_G.serverTimeNow = function()
	return SHOW + simT
end

local base = {}
for _, d in game.Workspace:GetDescendants() do
	if d:IsA("BasePart") and d.Transparency < 1 then
		local p = d.CFrame.Position
		if math.abs(p.X) < 1400 and math.abs(p.Z) < 1400 then
			table.insert(base, Gui.partOf(d))
		end
	end
end
fs.writeFile("build/fireworks.json", serde.encode("json", { parts = base }))

local shots = { { "count", -4 }, { "midnight", 1.0 }, { "year", Fw.CHEER + 1.8 }, { "willow", Fw.CHEER + 5.6 }, { "rings", 61.4 }, { "middle", 100 }, { "finale", 160 }, { "wall", 166.5 } }
if process.env.AT then
	table.insert(shots, { "at", tonumber(process.env.AT) })
end
-- OWN=1: a player's rocket from the launch pad (blue car), seen at its burst.
local ownAt: number? = nil
if process.env.OWN then
	ownAt = -11
	table.insert(shots, { "own", -9.1 })
end
table.sort(shots, function(a, b)
	return a[2] < b[2]
end)
local DT = 1 / 30
simT = -12
local nextShot = 1
local function rateEmit()
	local folder = game.Workspace:FindFirstChild("FireworksShow")
	if not folder then
		return
	end
	for _, e in folder:GetDescendants() do
		if e:IsA("ParticleEmitter") and e.Enabled and e.Rate > 0 then
			local want = e.Rate * DT + (e:GetAttribute("Carry") or 0)
			local n = math.floor(want)
			e:SetAttribute("Carry", want - n)
			if n > 0 then
				emit(e, n)
			end
		end
	end
end
local last = shots[#shots][2]
while simT <= last + 0.01 do
	if ownAt and simT >= ownAt then
		ownAt = nil
		local pad = game.Workspace:FindFirstChild(Fw.LAUNCH_PROMPT, true)
		local at = pad and pad:GetAttribute("LaunchAt")
		print("own rocket from", at)
		if at then
			CFw.launchOwn(at, "#2a6cff", 7)
		end
	end
	CFw._step()
	rateEmit()
	while nextShot <= #shots and simT >= shots[nextShot][2] - 1e-6 do
		local name = shots[nextShot][1]
		local list = snapshot(simT)
		fs.writeFile(`build/fireworks-{name}.json`, serde.encode("json", { parts = base, sparks = list, streaks = streaks, night = { sky = "0a1230" } }))
		local fwGui = pg:FindFirstChild("Fireworks")
		local guiFile = `build/fireworks-{name}-gui.json`
		if fwGui and #fwGui:GetChildren() > 0 then
			fs.writeFile(guiFile, serde.encode("json", { nodes = Gui.dump(fwGui, W, H), bubbles = {} }))
		elseif fs.isFile(guiFile) then
			fs.removeFile(guiFile)
		end
		print(`fireworks: {name} at {simT}: {#list} sparks`)
		nextShot += 1
	end
	simT += DT
end
fs.writeFile("build/fireworks-cam.json", serde.encode("json", { from = { EYE.X, EYE.Y, EYE.Z }, at = { LOOK.X, LOOK.Y, LOOK.Z }, fov = 70, far = 12000 }))
print("fireworks: done")
