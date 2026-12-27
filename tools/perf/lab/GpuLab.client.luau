-- What the picture costs the graphics chip, place by place and effect by effect. Only in a measuring
-- build (tools/perf/labbuild.py). Starts by itself once the world's in; every result is one line
-- starting GPULAB, the last one is "GPULAB DONE", and all of it ends up in workspace's GpuLabOut too.
--
-- In each place everything is measured, then one thing is taken out of the picture at a time, with
-- everything back on and measured again in between: a computer warms up and slows down over a test
-- like this, so each row's saving is against the "everything" rows on both sides of it.
-- (gpu and cpu in milliseconds a frame: frames a second stop at 60, those don't.)

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local Lighting = game:GetService("Lighting")
local HttpService = game:GetService("HttpService")
local player = Players.LocalPlayer
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")

local SETTLE, SECS = 0.6, 1.6
local WAIT = 20 -- seconds after the cover lifts before anything's measured: the world's still being built

local joined = os.clock()
local out: { any } = {}
local function say(row: any)
	table.insert(out, row)
	print("GPULAB " .. HttpService:JSONEncode(row))
end
local function stat(n: string): number
	local ok, v = pcall(function()
		return (Stats :: any)[n]
	end)
	return if ok and type(v) == "number" then v else 0
end
local function r2(x: number): number
	return math.floor(x * 100 + 0.5) / 100
end

-- Whether this window's the one in front: Studio slows one that isn't to 15 frames a second.
local front = true
local UserInputService = game:GetService("UserInputService")
UserInputService.WindowFocused:Connect(function()
	front = true
end)
UserInputService.WindowFocusReleased:Connect(function()
	front = false
end)

local function sample(secs: number): any
	local t0, last, worst, n = os.clock(), os.clock(), 0, 0
	local gpus, times, cpu, draws, tris, shadow, hb, long = {}, {}, 0, 0, 0, 0, 0, 0
	while os.clock() - t0 < secs do
		RunService.RenderStepped:Wait()
		local t = os.clock()
		if t - last > 0.05 then
			long += 1
		end
		table.insert(times, (t - last) * 1000)
		worst, last, n = math.max(worst, t - last), t, n + 1
		table.insert(gpus, stat("RenderGPUFrameTime") * 1000)
		cpu += stat("RenderCPUFrameTime")
		hb += stat("HeartbeatTime")
		draws += stat("SceneDrawcallCount")
		tris += stat("SceneTriangleCount")
		shadow += stat("ShadowsDrawcallCount")
	end
	table.sort(gpus)
	table.sort(times)
	return {
		fps = r2(n / (os.clock() - t0)),
		ms = r2(times[math.ceil(#times / 2)]),
		front = front,
		gpu = r2(gpus[math.ceil(#gpus / 2)]), -- the middle one, so a hitch doesn't count
		cpu = r2(cpu / n * 1000),
		worst = r2(worst * 1000),
		long = long, -- frames over 50 ms
		scripts = r2(hb / n * 1000),
		draws = math.floor(draws / n),
		tris = math.floor(tris / n),
		shadow = math.floor(shadow / n),
	}
end

-- What's kept off while it's being measured: the game sets some of these again every frame.
local hold: { [Instance]: { [string]: any } } = {}
RunService:BindToRenderStep("GpuLabHold", Enum.RenderPriority.Last.Value + 9, function()
	for i, props in hold do
		for k, v in props do
			(i :: any)[k] = v
		end
	end
end)
type Undo = () -> ()

-- Sets a property on many things, and gives back how to undo it.
local function set(list: { Instance }, prop: string, value: any): Undo
	local was = {}
	for i, d in list do
		was[i] = (d :: any)[prop]
		;(d :: any)[prop] = value
	end
	return function()
		for i, d in list do
			pcall(function()
				(d :: any)[prop] = was[i]
			end)
		end
	end
end
local function held(i: Instance, prop: string, value: any): Undo
	local was = (i :: any)[prop]
	hold[i] = { [prop] = value }
	return function()
		hold[i] = nil
		;(i :: any)[prop] = was
	end
end
local function all(test: (any) -> boolean, under: Instance?): { Instance }
	local l = {}
	for _, d in (under or workspace):GetDescendants() do
		if test(d) then
			table.insert(l, d)
		end
	end
	return l
end
local function shown(under: Instance?): Undo
	return set(
		all(function(d)
			return d:IsA("BasePart") or d:IsA("Decal")
		end, under),
		"LocalTransparencyModifier",
		1
	)
end

local function toggles(): { { any } }
	local list: { { any } } = {
		{ "shadows", function()
			return held(Lighting, "GlobalShadows", false)
		end },
	}
	for _, home in { Lighting, workspace.CurrentCamera } :: { Instance } do
		for _, e in home:GetDescendants() do
			if e:IsA("PostEffect") and e.Enabled then
				table.insert(list, { "effect " .. e.ClassName .. " " .. e.Name, function()
					return held(e, "Enabled", false)
				end })
			elseif e:IsA("Atmosphere") or e:IsA("Clouds") then
				table.insert(list, { e.ClassName, function()
					local p = e.Parent
					e.Parent = nil
					return function()
						e.Parent = p
					end
				end })
			end
		end
	end
	local rest: { { any } } = {
		{ "sky reflections and ambient", function()
			local d = Lighting.EnvironmentDiffuseScale
			local back = held(Lighting, "EnvironmentSpecularScale", 0)
			hold[Lighting].EnvironmentDiffuseScale = 0
			return function()
				back()
				Lighting.EnvironmentDiffuseScale = d
			end
		end },
		{ "particles and beams", function()
			return set(all(function(d)
				return (d:IsA("ParticleEmitter") or d:IsA("Beam") or d:IsA("Trail")) and d.Enabled
			end), "Enabled", false)
		end },
		{ "highlights", function()
			return set(all(function(d)
				return d:IsA("Highlight") and d.Enabled
			end), "Enabled", false)
		end },
		{ "lights", function()
			return set(all(function(d)
				return d:IsA("Light") and d.Enabled
			end), "Enabled", false)
		end },
		{ "glass (as plain see-through)", function()
			return set(all(function(d)
				return d:IsA("BasePart") and d.Material == Enum.Material.Glass and d.Transparency > 0
			end), "Material", Enum.Material.SmoothPlastic)
		end },
		{ "see-through parts", function()
			return set(all(function(d)
				return d:IsA("BasePart") and d.Transparency > 0 and d.Transparency < 1
			end), "LocalTransparencyModifier", 1)
		end },
		{ "textures and decals", function()
			return set(all(function(d)
				return d:IsA("Decal")
			end), "LocalTransparencyModifier", 1)
		end },
		{ "signs in the world", function()
			return set(all(function(d)
				return (d:IsA("SurfaceGui") or d:IsA("BillboardGui")) and d.Enabled
			end), "Enabled", false)
		end },
		{ "the screen's own menus and buttons", function()
			return set(all(function(d)
				return d:IsA("ScreenGui") and d.Enabled
			end, player:WaitForChild("PlayerGui")), "Enabled", false)
		end },
	}
	for _, r in rest do
		table.insert(list, r)
	end
	-- Every big folder of the world.
	local folders = {}
	local function count(f: Instance): number
		local n = 0
		for _, d in f:GetDescendants() do
			if d:IsA("BasePart") then
				n += 1
			end
		end
		return n
	end
	for _, home in { workspace, workspace:FindFirstChild("World") } :: { Instance } do
		for _, c in home:GetChildren() do
			if not c:IsA("Terrain") and not c:IsA("Camera") then
				local n = count(c)
				if n >= 60 then
					table.insert(folders, { c, n })
				end
			end
		end
	end
	table.sort(folders, function(a, b)
		return a[2] > b[2]
	end)
	for i = 1, math.min(#folders, 16) do
		local f = folders[i]
		table.insert(list, { `folder {f[1].Name} ({f[2]} parts)`, function()
			return shown(f[1])
		end })
	end
	-- The far land's own kinds, and what's too small or turned too far to make out.
	local horizon = workspace:FindFirstChild("Horizon")
	if horizon then
		for kind, test in {
			["far trees"] = function(d)
				return d:FindFirstAncestor("FarTrees") ~= nil
			end,
			["countryside copy"] = function(d)
				return d:GetAttribute("Landscape") == true
			end,
			["mountains and backing"] = function(d)
				return d:GetAttribute("Landscape") ~= true and d:FindFirstAncestor("FarTrees") == nil and d:IsA("MeshPart")
			end,
		} do
			table.insert(list, { "horizon: " .. kind, function()
				return set(all(function(d)
					return d:IsA("BasePart") and test(d)
				end, horizon), "LocalTransparencyModifier", 1)
			end })
		end
	end
	local cam = workspace.CurrentCamera
	local function pixels(d: any): number
		local far = math.max(1, (d.Position - cam.CFrame.Position).Magnitude)
		return math.max(d.Size.X, d.Size.Y, d.Size.Z) * cam.ViewportSize.Y / (2 * far * math.tan(math.rad(cam.FieldOfView) / 2))
	end
	for _, px in { 1.5, 4 } do
		table.insert(list, { `parts under {px} pixels`, function()
			local l = all(function(d)
				return d:IsA("BasePart") and d.Transparency < 1 and pixels(d) < px
			end)
			say({ name = "small parts", px = px, count = #l })
			return set(l, "LocalTransparencyModifier", 1)
		end })
	end
	local function face(d: any): any
		local on = d.Adornee or d.Parent
		return if on and on:IsA("BasePart") then on else nil
	end
	table.insert(list, { "signs facing away", function()
		return set(all(function(d)
			local on = d:IsA("SurfaceGui") and d.Enabled and face(d)
			if not on then
				return false
			end
			local n = Vector3.FromNormalId(d.Face)
			local out = on.CFrame:VectorToWorldSpace(n)
			return out:Dot(cam.CFrame.Position - (on.Position + out * (on.Size * n).Magnitude / 2)) < 0
		end), "Enabled", false)
	end })
	table.insert(list, { "signs under 6 pixels", function()
		return set(all(function(d)
			local on = d:IsA("SurfaceGui") and d.Enabled and face(d)
			return on ~= nil and on ~= false and pixels(on) < 6
		end), "Enabled", false)
	end })
	table.insert(list, { "every part (ground, sky and effects left)", function()
		return shown()
	end })
	return list
end

-- Holds the camera in a place (nil: the game's own).
local view: CFrame? = nil
RunService:BindToRenderStep("GpuLabView", Enum.RenderPriority.Last.Value + 8, function()
	if view then
		workspace.CurrentCamera.CFrame = view
	end
end)

local function census(): any
	local n = { parts = 0, seeThrough = 0, glass = 0, glassParts = 0, mesh = 0, textures = 0, lights = 0, emitters = 0, signs = 0, highlights = 0, casting = 0 }
	for _, d in workspace:GetDescendants() do
		if d:IsA("BasePart") then
			n.parts += 1
			if d:IsA("MeshPart") then
				n.mesh += 1
			end
			if d.CastShadow and d.Transparency < 1 then
				n.casting += 1
			end
			if d.Transparency > 0 and d.Transparency < 1 then
				n.seeThrough += 1
				if d.Material == Enum.Material.Glass then
					n.glass += 1
				end
			end
		elseif d:IsA("Decal") then
			n.textures += 1
		elseif d:IsA("Light") and d.Enabled then
			n.lights += 1
		elseif d:IsA("ParticleEmitter") and d.Enabled then
			n.emitters += 1
		elseif d:IsA("SurfaceGui") or d:IsA("BillboardGui") then
			n.signs += 1
		elseif d:IsA("Highlight") then
			n.highlights += 1
		end
	end
	return n
end

-- The graphics chip's time where it can be read (a Mac), else the whole frame's (Windows gives 0).
local function cost(a: any, b: any): number
	return if a.gpu > 0 then (a.gpu + b.gpu) / 2 else (a.ms + b.ms) / 2
end

-- Slower than this (frames a second) once a place has settled, it's taken apart effect by effect.
local SLOW = 52

local function measure(place: string)
	say({ place = place, name = "what's there", census = census(), clock = r2(Lighting.ClockTime) })
	local before = sample(SECS)
	say({ place = place, name = "everything", now = before })
	for _, t in toggles() do
		local ok, undo = pcall(t[2])
		if not ok then
			say({ place = place, name = t[1], err = string.sub(tostring(undo), 1, 120) })
			continue
		end
		task.wait(SETTLE)
		local off = sample(SECS)
		undo()
		task.wait(SETTLE)
		local after = sample(SECS)
		say({ place = place, name = "without " .. t[1], saves = r2(cost(before, after) - cost(off, off)), savesCpu = r2((before.cpu + after.cpu) / 2 - off.cpu), savesDraws = math.floor((before.draws + after.draws) / 2 - off.draws), off = off, on = after })
		before = after
	end
	if view then
		-- Straight up at the sky: what every picture costs before there's anything in it.
		local was = view
		view = CFrame.lookAt(was.Position, was.Position + Vector3.new(0.01, 1, 0))
		task.wait(1)
		say({ place = place, name = "looking at the sky", now = sample(SECS) })
		view = was
	end
end

local TownCamera, CarDrive, Remote, GetIn
-- Standing, then walking, then driving fast in a straight line from `from` towards `to`.
local function moving(place: string, from: Vector3, to: Vector3)
	view = nil
	local character = player.Character :: Model
	local root = character:WaitForChild("HumanoidRootPart") :: BasePart
	root.Anchored = false
	character:PivotTo(CFrame.lookAt(from + Vector3.new(0, 4, 0), Vector3.new(to.X, from.Y + 4, to.Z)))
	task.wait(4)
	say({ place = place, name = "on foot, standing", now = sample(3) })
	local hum = character:FindFirstChildOfClass("Humanoid") :: Humanoid
	local walk = RunService.PreSimulation:Connect(function()
		hum:Move((to - from) * Vector3.new(1, 0, 1), false)
	end)
	say({ place = place, name = "on foot, walking", now = sample(5) })
	walk:Disconnect()
	task.spawn(Remote.social, "drive", GetIn.driveUid(), true)
	local t0 = os.clock()
	while not CarDrive.isActive() and os.clock() - t0 < 12 do
		task.wait(0.2)
	end
	if not CarDrive.isActive() then
		say({ place = place, name = "driving", err = "no car" })
		return
	end
	for _, mode in { "", "particles and beams", "shadows" } do
		CarDrive.setSpeed(0)
		CarDrive.place(CFrame.lookAt(from + Vector3.new(0, 3, 0), Vector3.new(to.X, from.Y + 3, to.Z)))
		task.wait(8)
		local undo: Undo? = nil
		for _, t in toggles() do
			if t[1] == mode then
				undo = t[2]()
			end
		end
		say({ place = place, name = "in the car, standing, without " .. mode, now = sample(3) })
		local go = RunService.PreSimulation:Connect(function()
			CarDrive.setSpeed(95)
		end)
		for i = 1, 3 do
			local a = root.Position
			local s = sample(3)
			say({ place = place, name = "driving, without " .. mode, now = s, studs = math.floor((root.Position - a).Magnitude) })
		end
		go:Disconnect()
		if undo then
			undo()
		end
	end
	CarDrive.setSpeed(0)
	task.spawn(Remote.social, "home", nil, true)
	task.wait(3)
	TownCamera.setWalking(true, true)
end

local function run()
	repeat
		task.wait(1)
	until player:GetAttribute("CoverLifted") == true
	local screen = workspace.CurrentCamera.ViewportSize
	say({ name = "started", screen = { screen.X, screen.Y }, quality = tostring(UserSettings():GetService("UserGameSettings").SavedQualityLevel) })
	task.wait(WAIT)
	-- (The flashing lights warning is up on every visit, over a dimmed view, till it's answered.)
	for _, d in player.PlayerGui:GetDescendants() do
		if d.Name == "FlashWarning" and d:IsA("GuiObject") then
			d:Destroy()
		end
	end
	local Client = player:WaitForChild("PlayerScripts"):WaitForChild("Client")
	TownCamera = require(Client:WaitForChild("TownCamera")) :: any
	CarDrive = require(Client:WaitForChild("CarDrive")) :: any
	Remote = require(Client:WaitForChild("Remote")) :: any
	GetIn = require(Client:WaitForChild("GetIn")) :: any
	local Land = require(Shared:WaitForChild("Landscape")) :: any
	local Places = require(Shared:WaitForChild("Places")) :: any
	TownCamera.setWalking(true, true)
	task.wait(2)
	-- On the ground, as a player walking there sees it.
	local function stand(place: string, at: Vector3, look: Vector3, always: boolean?)
		local character = player.Character or player.CharacterAdded:Wait()
		local root = character:WaitForChild("HumanoidRootPart") :: BasePart
		-- (Held by its owner, not anchored: the server must see it there to send the place.)
		local spot = CFrame.new(at - Vector3.new(0, 6, 0))
		local keep = RunService.PreSimulation:Connect(function()
			character:PivotTo(spot)
			root.AssemblyLinearVelocity = Vector3.zero
		end)
		pcall(function()
			player:RequestStreamAroundAsync(at, 8)
		end)
		view = CFrame.lookAt(at, look)
		-- (Watched as it fills in: a place that's only slow just after a jump isn't a slow place.)
		local now
		for _, at in { 5, 15, 32 } do
			task.wait(at - (if at == 5 then 0 elseif at == 15 then 7 else 17))
			now = sample(2)
			say({ place = place, name = `{at} s after arriving`, now = now })
		end
		if always or now.fps < SLOW then
			measure(place)
		end
		keep:Disconnect()
	end
	local f = Places.FARMS[1].farm
	local ground = Land.sample(f.x, f.z).h
	local fx, fz = f.x + 130, f.z + 90
	-- (Studio's first five minutes read slow whatever's on screen.)
	task.wait(math.max(0, 320 - (os.clock() - joined)))
	stand("farm", Vector3.new(fx, math.max(ground, Land.sample(fx, fz).h) + 12, fz), Vector3.new(f.x, ground + 8, f.z), true)
	stand("Hub", Vector3.new(0, 12, 134), Vector3.new(0, 6, 0), true)
	stand("Hub outwards", Vector3.new(6, 12, 330), Vector3.new(6, 10, 2000), true)
	stand("resort depot", Vector3.new(7368, 108, -6633), Vector3.new(7430, 104, -6600))
	view = nil
	TownCamera.setWalking(false)
	task.wait(20)
	local town = sample(3)
	say({ place = "town view", name = "settled", now = town })
	if town.fps < SLOW then
		measure("town view")
	end
end

task.spawn(function()
	local ok, err = pcall(run)
	if not ok then
		say({ name = "ERROR", err = tostring(err) })
	end
	workspace:SetAttribute("GpuLabOut", HttpService:JSONEncode(out))
	print("GPULAB DONE")
end)
