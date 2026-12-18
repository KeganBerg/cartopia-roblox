--!nocheck
-- Whole-world frame-cost census. Run on the CLIENT of a Studio play-test (paste into the client's
-- command bar, or run it through the Studio MCP as client code). Read-only apart from moving your
-- own character: it stands at the hub, out on the meadow, in your town, the countryside, the
-- secrets and Meridian, lets the client build what it builds there, then prints one
-- "WORLDMEASURE {json}" line per spot: frames a second, worst frame, render CPU/GPU and heartbeat
-- ms, memory by tag (Terrain, meshes, textures...), parts per top-level folder, and for each big
-- client folder how many ms of render it costs (measured by taking it out for a moment and putting
-- it back). A last "drive" pass moves the character in a straight line at car speed and reports the
-- worst frame and how many frames went over 33 ms (hitches while things build).
--
-- Studio's client is held to 60 fps, so on a fast PC read cpuMs/gpuMs (render frame times) and the
-- LuaHeap memory rather than fps. Measure phone detail in a fresh client (what PC detail built
-- stays built).
--
-- _G.WORLD_DETAIL = "phone" | "low" | "high" first makes client/Detail (Studio only) act as that
-- device. _G.WORLD_SPOTS = { "hub", "meadow", ... } picks spots; _G.WORLD_SETTLE seconds (15).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local HttpService = game:GetService("HttpService")
local RS = game:GetService("ReplicatedStorage")

local Places = require(RS.Shared.Places)
local SETTLE = tonumber(_G.WORLD_SETTLE) or 15
if _G.WORLD_DETAIL then
	workspace:SetAttribute("DetailTest", _G.WORLD_DETAIL)
end

local function ground(x: number, z: number): number
	local hit = workspace:Raycast(Vector3.new(x, 900, z), Vector3.new(0, -1800, 0))
	return if hit then hit.Position.Y else 0
end

local player = Players.LocalPlayer
local char = player.Character or player.CharacterAdded:Wait()
local root = char:WaitForChild("HumanoidRootPart") :: BasePart

local function placeSpot(id: string)
	local ok, s = pcall(Places.spot, id)
	s = if ok then s else nil
	if not s then
		return nil
	end
	local lx = s.lx or (s.x + (s.dx or 1) * 40)
	local lz = s.lz or (s.z + (s.dz or 0) * 40)
	return { at = Vector3.new(s.x, s.y + 4, s.z), look = Vector3.new(lx, s.y + 4, lz) }
end

local pitch = (workspace:FindFirstChild("World") and workspace.World:GetAttribute("Pitch")) or 1400
local home = root.Position
local SPOTS = {
	{ name = "town", fn = function()
		return { at = home, look = home + Vector3.new(0, 0, -60) }
	end },
	{ name = "hub", fn = function()
		return { at = Vector3.new(0, ground(0, 120) + 4, 120), look = Vector3.new(0, 4, 0) }
	end },
	{ name = "meadow", fn = function()
		-- Halfway between the hub and the first town to +x: open snowy ground.
		local x, z = pitch * 0.5, 60
		return { at = Vector3.new(x, ground(x, z) + 4, z), look = Vector3.new(x + 80, 4, z) }
	end },
	{ name = "oldroad", fn = function()
		return placeSpot("tunnel")
	end },
	{ name = "funland", fn = function()
		return placeSpot("funland")
	end },
	{ name = "skyclimb", fn = function()
		return placeSpot("rooftop")
	end },
	{ name = "meridian", fn = function()
		return { at = Vector3.new(-7406, 25, -7931), look = Vector3.new(-7471, 25, -8014) }
	end },
}
if type(_G.WORLD_SPOTS) == "table" then
	local keep = {}
	for _, s in SPOTS do
		if table.find(_G.WORLD_SPOTS, s.name) then
			table.insert(keep, s)
		end
	end
	SPOTS = keep
end

local function stat(name: string): number?
	local ok, v = pcall(function()
		return (Stats :: any)[name]
	end)
	return if ok and type(v) == "number" then math.floor(v * 100) / 100 else nil
end

-- Frames a second, worst frame, frames over 33 ms, and mean render CPU/GPU ms over the window.
local function frames(seconds: number)
	local n, worst, slow, last, t0 = 0, 0, 0, os.clock(), os.clock()
	local cpu, gpu, hb, samples = 0, 0, 0, 0
	local c = RunService.RenderStepped:Connect(function()
		local t = os.clock()
		local dt = t - last
		worst = math.max(worst, dt)
		if dt > 1 / 30 then
			slow += 1
		end
		last = t
		n += 1
		-- (These two are in seconds.)
		cpu += (Stats :: any).RenderCPUFrameTime * 1000
		gpu += (Stats :: any).RenderGPUFrameTime * 1000
		hb += stat("HeartbeatTimeMs") or 0
		samples += 1
	end)
	task.wait(seconds)
	c:Disconnect()
	local s = math.max(samples, 1)
	return {
		fps = math.floor(n / (os.clock() - t0) * 10) / 10,
		worstMs = math.floor(worst * 1000),
		slow = slow,
		cpuMs = math.floor(cpu / s * 100) / 100,
		gpuMs = math.floor(gpu / s * 100) / 100,
		heartbeatMs = math.floor(hb / s * 100) / 100,
	}
end

local TAGS = { "Terrain", "GraphicsMeshParts", "GraphicsParts", "GraphicsTexture", "GraphicsTerrain", "PhysicsCollision", "PhysicsParts", "Instances", "LuaHeap", "Script", "Gui", "Animation", "Sounds", "Navigation", "StreamingSounds", "HttpCache" }
local function memory()
	local out = { total = math.floor(Stats:GetTotalMemoryUsageMb()) }
	for _, name in TAGS do
		local ok, tag = pcall(function()
			return (Enum.DeveloperMemoryTag :: any)[name]
		end)
		if ok and tag then
			out[name] = math.floor(Stats:GetMemoryUsageMbForTag(tag))
		end
	end
	return out
end

local function count(root: Instance)
	local row = { parts = 0, meshes = 0, shadow = 0, guis = 0, lights = 0, textures = 0 }
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			row.parts += 1
			if d:IsA("MeshPart") then
				row.meshes += 1
			end
			if d.CastShadow and d.Transparency < 1 then
				row.shadow += 1
			end
		elseif d:IsA("Texture") or d:IsA("Decal") then
			row.textures += 1
		elseif d:IsA("SurfaceGui") or d:IsA("BillboardGui") then
			row.guis += 1
		elseif d:IsA("Light") then
			row.lights += 1
		end
	end
	return row
end

local function census()
	local out, total = {}, 0
	for _, top in workspace:GetChildren() do
		if top:IsA("Terrain") or top:IsA("Camera") then
			continue
		end
		local row = count(top)
		total += row.parts
		if row.parts >= 150 then
			out[top.Name] = row
		end
		if top.Name == "World" or top.Name == "Towns" then
			for _, sub in top:GetChildren() do
				local s = count(sub)
				if s.parts >= 300 then
					out[top.Name .. "/" .. sub.Name] = s
				end
			end
		end
	end
	return out, total
end

-- Render cost of each big client-built folder: out for 2 s, back for 2 s.
local function costs(folders)
	local out = {}
	for name, row in folders do
		if string.find(name, "/") or row.parts < 400 then
			continue
		end
		local f = workspace:FindFirstChild(name)
		if not f or f == char or f.Name == "World" or f.Name == "Towns" then
			continue
		end
		local with = frames(2)
		f.Parent = nil
		task.wait(0.5)
		local without = frames(2)
		f.Parent = workspace
		task.wait(0.5)
		out[name] = { cpuMs = math.floor((with.cpuMs - without.cpuMs) * 100) / 100, gpuMs = math.floor((with.gpuMs - without.gpuMs) * 100) / 100 }
	end
	return out
end

root.Anchored = true
for _, s in SPOTS do
	local spot = s.fn()
	if not spot then
		print("WORLDMEASURE " .. HttpService:JSONEncode({ spot = s.name, skipped = true }))
		continue
	end
	root.CFrame = CFrame.lookAt(spot.at, Vector3.new(spot.look.X, spot.at.Y, spot.look.Z))
	task.wait(SETTLE)
	local f = frames(5)
	local folders, total = census()
	print("WORLDMEASURE " .. HttpService:JSONEncode({
		spot = s.name,
		detail = workspace:GetAttribute("DetailTest") or "device",
		frames = f,
		memory = memory(),
		instances = Stats.InstanceCount,
		parts = total,
		folders = folders,
		costs = if _G.WORLD_COSTS == false then nil else costs(folders),
	}))
end

-- Drive: 90 studs/s for 20 s from the hub out across the meadow to the first town and past it.
do
	local from = Vector3.new(0, 0, 60)
	local n, worst, slow, last = 0, 0, 0, os.clock()
	local c = RunService.RenderStepped:Connect(function()
		local t = os.clock()
		worst = math.max(worst, t - last)
		if t - last > 1 / 30 then
			slow += 1
		end
		last = t
		n += 1
	end)
	local t0 = os.clock()
	while os.clock() - t0 < 20 do
		local x = from.X + (os.clock() - t0) * 90
		root.CFrame = CFrame.lookAt(Vector3.new(x, ground(x, from.Z) + 4, from.Z), Vector3.new(x + 50, ground(x, from.Z) + 4, from.Z))
		RunService.RenderStepped:Wait()
	end
	c:Disconnect()
	print("WORLDMEASURE " .. HttpService:JSONEncode({
		spot = "drive",
		detail = workspace:GetAttribute("DetailTest") or "device",
		fps = math.floor(n / (os.clock() - t0) * 10) / 10,
		worstMs = math.floor(worst * 1000),
		slow = slow,
		memory = memory(),
	}))
end
root.Anchored = false
print("WORLDMEASURE done")
