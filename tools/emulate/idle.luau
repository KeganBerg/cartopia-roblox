--!nocheck
-- Films players standing still (shared/AvatarIdle), on a pavement and in the snow, for film.mjs to draw, and
-- checks their feet stay put, on small, normal and tall bodies.
--
--   lune run tools/emulate/idle.luau build/place.rbxl [build/idle.json]
--
-- Roblox's own idle animation (which this goes over) can't be read here: a slow breath stands in for it.

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Instance, Vector3, CFrame = roblox.Instance, roblox.Vector3, roblox.CFrame
local Emu = require("./roblox")
local Gui = require("./gui")
local Body = require("./r15run")

local place, out = process.args[1], process.args[2]
local emu = Emu.load(place)
local game = emu.game
local Idle = emu.require(game:GetService("ReplicatedStorage").Shared.AvatarIdle)
local Motion = emu.require(game:GetService("StarterPlayer").StarterPlayerScripts.Client.AvatarMotion)
local DT = 1 / 60
local A = CFrame.Angles
local folder = Instance.new("Folder")
folder.Parent = game.Workspace

local function make(s, seed, slim)
	local p = Body.new(s, folder, slim)
	p.idle = Idle.new(seed)
	local hip = p.m.LowerTorso.RightHipRigAttachment.Position
	p.legs = { wide = hip.X, rise = hip.Y, thigh = p.body.thigh, shin = p.body.shin }
	return p
end
local clock = 0
local function step(p, root, speed, still, cold)
	Idle.step(p.idle, DT, still, cold)
	Body.step(p, root, speed, false, DT, function(pose)
		if speed == 0 then
			pose.Waist = (pose.Waist or CFrame.new()) * A(math.sin(clock * 1.7) * 0.012, 0, 0)
		end
		if p.idle.on > 0 then
			for n, c in Idle.adds(p.idle, p.legs) do
				pose[n] = c * (pose[n] or CFrame.new())
			end
			local hug = Idle.arms(p.idle)
			if hug > 0 then
				for n, c in Motion.warm(p.m, Idle.warm(p.idle)) do
					pose[n] = (pose[n] or CFrame.new()):Lerp(c, hug)
				end
			end
		end
	end)
end

for _, size in { 0.7, 1, 1.35, -1 } do -- (-1: a slim body)
	local s = math.abs(size)
	local apart, mid = 0, 0
	local slid, tilt, most, fast, hugged, sides = 0, 0, 0, 0, 0, {}
	for seed = 1, 4 do
		local p = make(s, seed * 77, size < 0)
		local root = CFrame.new(0, p.stand, 0)
		step(p, root, 0, false, false)
		local was, head = {}, nil
		for _, n in { "LeftFoot", "RightFoot" } do
			was[n] = p.m[n].CFrame
		end
		for _ = 1, 40 * 60 do
			step(p, root, 0, true, seed % 2 == 0)
			for n, c in was do
				slid = math.max(slid, (p.m[n].CFrame.Position - c.Position).Magnitude)
				tilt = math.max(tilt, 1 - p.m[n].CFrame.UpVector:Dot(c.UpVector))
			end
			local h = p.m.Head.CFrame.Position
			if head then
				fast = math.max(fast, (h - head).Magnitude / DT)
			end
			head = h
			most = math.max(most, math.abs(p.m.LowerTorso.CFrame.Position.X))
			hugged = math.max(hugged, Idle.arms(p.idle))
			sides[math.sign(p.idle.leanTo)] = true
			if Idle.arms(p.idle) == 1 then
				-- (Palms together, in front of them, whatever their shape.)
				local chest = p.m.UpperTorso
				local l, r = chest.CFrame:PointToObjectSpace(p.m.LeftHand.CFrame.Position), chest.CFrame:PointToObjectSpace(p.m.RightHand.CFrame.Position)
				local wide = math.min(p.m.LeftHand.Size.X, p.m.LeftHand.Size.Z)
				apart, mid = math.max(apart, math.abs((r.X - l.X) / wide - 1)), math.max(mid, math.abs(l.X + r.X))
				assert(l.Z < -chest.Size.Z / 2 and r.Z < -chest.Size.Z / 2, `size {size}: a hand in their chest`)
			end
		end
		assert(seed % 2 == 0 or Idle.arms(p.idle) == 0, "no shivering on a pavement")
		-- Off they go: gone in a moment.
		for _ = 1, 12 do
			step(p, root, 0, false, false)
		end
		assert(p.idle.on == 0, "lets go as they set off")
		p.m:Destroy()
	end
	assert(slid < 0.01 * s and tilt < 1e-4, `size {s}: a foot slid {slid}, tipped {tilt}`)
	assert(most > 0.15 * s and sides[1] and sides[-1] and hugged == 1, "moves at all")
	assert(fast < 1.5 * s, `size {s}: the head went at {fast} studs a second`)
	assert(apart < 0.35 and mid < 0.2 * s, `size {size}: their hands aren't together ({apart}, {mid})`)
	print(`size {size}: feet within {math.round(slid * 10000) / 10000} studs, hips {math.round(most * 100) / 100} over, head at most {math.round(fast * 100) / 100} studs a second`)
end
print("checks ok")
if not out then
	return
end

local function part(size, cf, hex)
	local d = Instance.new("Part")
	d.Size, d.CFrame, d.Color = size, cf, roblox.Color3.fromHex(hex)
	d.Parent = folder
end
-- Left on paving, right in the snow.
part(Vector3.new(7, 0.1, 9), CFrame.new(-3.6, -0.04, 0), "#9a958c")
part(Vector3.new(7, 0.1, 9), CFrame.new(3.6, -0.04, 0), "#f4f8ff")
local people = { { p = make(1, 405, process.env.SLIM ~= nil), x = -3, cold = process.env.SLIM ~= nil }, { p = make(1, 1311), x = 3, cold = true } }
local order, parts, frames = {}, {}, {}
for _, d in folder:GetDescendants() do
	if d:IsA("BasePart") then
		table.insert(order, d)
		table.insert(parts, Gui.partOf(d))
	end
end
for f = 1, 14 * 60 do
	clock = f * DT
	-- (They walk up, and stand.)
	local far = 7 * (1 - math.clamp(clock / 0.9, 0, 1))
	for _, q in people do
		local walking = clock < 0.9
		step(q.p, CFrame.new(q.x, q.p.stand, -far) * A(0, math.pi, 0), if walking then 8 else 0, not walking, q.cold)
	end
	local row = {}
	for i, d in order do
		local c = { d.CFrame:GetComponents() }
		for j = 1, 12 do
			row[(i - 1) * 12 + j] = math.round(c[j] * 10000) / 10000
		end
	end
	frames[f] = row
end
fs.writeFile(out, serde.encode("json", { fps = 60, parts = parts, frames = frames, width = 24 }))
print(`filmed {#frames} frames`)
