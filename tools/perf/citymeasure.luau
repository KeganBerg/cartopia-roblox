--!nocheck
-- Meridian City / Highvale frame-cost census. Run on the CLIENT of a Studio play-test (paste the
-- whole file into the client's command bar, or run it through the Studio MCP as client code).
-- Read-only apart from moving your own character: it stands the character at a few city spots,
-- lets the client build what it builds there, then prints one "CITYMEASURE {json}" line per spot:
-- frames a second, frame times, memory, and parts / meshes / textures / 3D guis / lights / shadow
-- casters per top-level folder, plus the total.
--
-- _G.CITY_DETAIL = "phone" | "low" | "high" before running makes client/Detail (Studio only) act
-- as that device, so the phone caps can be measured on a PC.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local HttpService = game:GetService("HttpService")

local SPOTS = {
	{ name = "meridian-street", at = Vector3.new(-7406, 25, -7931), look = Vector3.new(-7471, 25, -8014) },
	{ name = "meridian-avenue", at = Vector3.new(-6802, 25, -6802), look = Vector3.new(-7651, 51, -7651) },
	{ name = "highway-in", at = Vector3.new(-6428, 25, -6470), look = Vector3.new(-6802, 21, -6802) },
	{ name = "highvale-street", at = Vector3.new(-5771, 15, -5875), look = Vector3.new(-5784, 15, -5770) },
}
local SETTLE = tonumber(_G.CITY_SETTLE) or 15

if _G.CITY_DETAIL then
	workspace:SetAttribute("DetailTest", _G.CITY_DETAIL)
end

local function stat(name: string): number?
	local ok, v = pcall(function()
		return (Stats :: any)[name]
	end)
	return if ok and type(v) == "number" then math.floor(v * 100) / 100 else nil
end

local function frames(seconds: number)
	local n, worst, last, t0 = 0, 0, os.clock(), os.clock()
	local c = RunService.RenderStepped:Connect(function()
		local t = os.clock()
		worst = math.max(worst, t - last)
		last = t
		n += 1
	end)
	task.wait(seconds)
	c:Disconnect()
	return math.floor(n / (os.clock() - t0) * 10) / 10, math.floor(worst * 1000)
end

local function census()
	local out, total = {}, { parts = 0, meshes = 0, textures = 0, guis = 0, lights = 0, shadow = 0, see = 0 }
	for _, top in workspace:GetChildren() do
		local row = { parts = 0, meshes = 0, textures = 0, guis = 0, lights = 0, shadow = 0, see = 0 }
		local function walk(root: Instance)
			for _, d in root:GetDescendants() do
				if d:IsA("BasePart") then
					row.parts += 1
					if d:IsA("MeshPart") then
						row.meshes += 1
					end
					if d.CastShadow and d.Transparency < 1 then
						row.shadow += 1
					end
					if d.Transparency > 0 and d.Transparency < 1 then
						row.see += 1
					end
				elseif d:IsA("Texture") or d:IsA("Decal") then
					row.textures += 1
				elseif d:IsA("SurfaceGui") or d:IsA("BillboardGui") then
					row.guis += 1
				elseif d:IsA("Light") then
					row.lights += 1
				end
			end
		end
		walk(top)
		if top.Name == "World" then
			-- The world's own folders one level down, as they're the big ones.
			for _, sub in top:GetChildren() do
				local s = { parts = 0, meshes = 0, textures = 0, guis = 0, lights = 0, shadow = 0, see = 0 }
				local r = row
				row = s
				walk(sub)
				row = r
				if s.parts > 200 then
					out["World/" .. sub.Name] = s
				end
			end
		end
		if row.parts > 0 or row.guis > 0 then
			out[top.Name] = (out[top.Name] and nil) or row
		end
		for k, v in row do
			total[k] += v
		end
	end
	return out, total
end

local player = Players.LocalPlayer
local char = player.Character or player.CharacterAdded:Wait()
local root = char:WaitForChild("HumanoidRootPart") :: BasePart
root.Anchored = true
for _, s in SPOTS do
	root.CFrame = CFrame.lookAt(s.at, Vector3.new(s.look.X, s.at.Y, s.look.Z))
	task.wait(SETTLE)
	local fps, worst = frames(5)
	local folders, total = census()
	print("CITYMEASURE " .. HttpService:JSONEncode({
		spot = s.name,
		detail = workspace:GetAttribute("DetailTest") or "device",
		fps = fps,
		worstMs = worst,
		heartbeatMs = stat("HeartbeatTimeMs"),
		renderCpuMs = stat("RenderCPUFrameTime"),
		renderGpuMs = stat("RenderGPUFrameTime"),
		memMb = math.floor(Stats:GetTotalMemoryUsageMb()),
		instances = Stats.InstanceCount,
		total = total,
		folders = folders,
	}))
end
root.Anchored = false
print("CITYMEASURE done")
