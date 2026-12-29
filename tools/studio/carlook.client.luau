--!nocheck
-- The cars' Studio look (see carlookbuild.py). Set CarRun on the player:
--   "look"    every car in the game, twelve to a page, filmed from the front and then the back
--             (4 s each; CarAt says which page is up), standing on a slab in the sky
--   "street"  a busy Velora street: frames a second, memory, triangles and draws (30 s, three times)
--   "stop"    ends it
-- CarWait = true on the player holds the page that's up. Everything it prints starts with CAR.
if not game:GetService("RunService"):IsStudio() then
	return
end
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local RS = game:GetService("ReplicatedStorage")
local player = game:GetService("Players").LocalPlayer
local Shared = RS:WaitForChild("Shared")
local Builder = require(Shared:WaitForChild("Models"):WaitForChild("Builder"))
local Catalog = require(Shared.Models:WaitForChild("Catalog"))
local CityStreets = require(Shared:WaitForChild("CityStreets"))
local put = RS:WaitForChild("MoPut")

local view = nil
RunService:BindToRenderStep("CarLookCam", 5000, function()
	if view then
		workspace.CurrentCamera.CFrame = view
		workspace.CurrentCamera.Focus = view * CFrame.new(0, 0, -30)
	end
end)

local PAINTS = { "#c62828", "#1565c0", "#f2f2f2", "#f9a825", "#2e7d32", "#212121" }
local PER, ACROSS = 12, 4
local function names()
	local all = {}
	for name in Catalog.MODELS do
		-- (A car is a model with wheels: the shops' and towns' pieces have none.)
		if Catalog.WHEELS[name] and not string.find(name, "^mod:") and not string.find(name, "^bike:") then
			table.insert(all, name)
		end
	end
	table.sort(all)
	return all
end
local running = 0
local function look(me)
	local all = names()
	local pages = math.ceil(#all / PER)
	print(`CAR look: {#all} cars, {pages} pages`)
	local at = CFrame.new(0, 1500, 0)
	for page = 1, pages do
		if running ~= me then
			break
		end
		local folder = Instance.new("Folder")
		folder.Name = "CarLook"
		folder.Parent = workspace
		local slab = Instance.new("Part")
		slab.Anchored, slab.Size, slab.CFrame = true, Vector3.new(130, 1, 110), at * CFrame.new(0, -0.5, 0)
		slab.Color, slab.Material = Color3.fromHex("#8d939b"), Enum.Material.SmoothPlastic
		slab.Parent = folder
		local list = {}
		for i = 1, PER do
			local name = all[(page - 1) * PER + i]
			if not name then
				break
			end
			table.insert(list, name)
			task.spawn(function()
				pcall(Builder.loadCar, name, 20)
				local m = Builder.build(name, Color3.fromHex(PAINTS[(i - 1) % #PAINTS + 1]))
				if not m or not folder.Parent then
					warn("CAR none", name)
					return
				end
				if not Builder.complete(name) then
					warn("CAR shapes missing", name)
				end
				for _, d in m:GetDescendants() do
					if d:IsA("BasePart") then
						d.Anchored = true
					end
				end
				local c, r = (i - 1) % ACROSS, (i - 1) // ACROSS
				m:PivotTo(at * CFrame.new((c - (ACROSS - 1) / 2) * 26, 0, (r - 1) * 28))
				m.Parent = folder
			end)
		end
		for _, side in { "front", "back" } do
			player:SetAttribute("CarAt", `page {page} of {pages} {side}`)
			print(`CAR {player:GetAttribute("CarAt")}: {table.concat(list, ", ")}`)
			local z = if side == "front" then 1 else -1
			view = CFrame.lookAt((at * CFrame.new(-22, 44, 74 * z)).Position, at.Position)
			task.wait(if side == "front" then 6 else 4)
			while player:GetAttribute("CarWait") and running == me do
				task.wait(0.2)
			end
		end
		folder:Destroy()
	end
	view = nil
	player:SetAttribute("CarAt", "done")
	print("CAREND look")
end

local function stat(n)
	local ok, v = pcall(function()
		return Stats[n]
	end)
	return if ok and type(v) == "number" then v else 0
end
local function street(me)
	local d = CityStreets.MERIDIAN
	local x, z = CityStreets.toWorld(d, d.xs[6] + 20, (d.zs[5] + d.zs[6]) / 2)
	local x2, z2 = CityStreets.toWorld(d, d.xs[6], d.zs[1])
	put:InvokeServer(CFrame.new(x, d.y + 5, z), false)
	print("CAR street, settings:", workspace:GetAttribute("DetailTest"))
	task.wait(25)
	view = CFrame.lookAt(Vector3.new(x, d.y + 14, z), Vector3.new(x2, d.y, z2))
	for round = 1, 3 do
		if running ~= me then
			break
		end
		player:SetAttribute("CarAt", "street " .. round)
		local n, t0, last, worst, gpu, cpu, tris, draws = 0, os.clock(), os.clock(), 0, 0, 0, 0, 0
		while os.clock() - t0 < 30 do
			RunService.RenderStepped:Wait()
			local t = os.clock()
			n, worst, last = n + 1, math.max(worst, t - last), t
			gpu += stat("RenderGPUFrameTime") * 1000
			cpu += stat("RenderCPUFrameTime") * 1000
			tris += stat("SceneTriangleCount")
			draws += stat("SceneDrawcallCount")
		end
		print(string.format("CAR street %d: %.1f fps, worst %.0f ms, graphics %.2f ms, cpu %.2f ms, %d triangles, %d draws, memory %.0f MB (meshes %.0f, instances %.0f, textures %.0f)", round, n / (os.clock() - t0), worst * 1000, gpu / n, cpu / n, tris / n, draws / n,
			Stats:GetTotalMemoryUsageMb(), Stats:GetMemoryUsageMbForTag(Enum.DeveloperMemoryTag.GraphicsMeshParts), Stats:GetMemoryUsageMbForTag(Enum.DeveloperMemoryTag.Instances), Stats:GetMemoryUsageMbForTag(Enum.DeveloperMemoryTag.GraphicsTexture)))
	end
	player:SetAttribute("CarAt", "done")
	view = nil
	print("CAREND street")
end

player:GetAttributeChangedSignal("CarRun"):Connect(function()
	running += 1
	local me, what = running, player:GetAttribute("CarRun")
	view = nil
	local f = if what == "look" then look elseif what == "street" then street else nil
	if f then
		local ok, err = pcall(f, me)
		if not ok then
			warn("CAR failed", err)
		end
	end
end)
print("CAR ready")
