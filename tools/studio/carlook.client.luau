--!nocheck
-- The cars' Studio look (see carlookbuild.py). Set CarRun on the player:
--   "look"    every car in the game, twelve to a page, filmed from the front and then the back
--             (CarAt says which page is up), standing on a slab in the sky
--   "page 3 front"  that page alone, held until CarRun is set to something else
--   "street"  a busy Velora street with sixteen players' cars parked down it: frames a second,
--             memory, triangles and draws (20 s, three times)
--   "traffic"  the same street, but the sixteen are the road's traffic (client/WorldLife.trafficCar,
--             with client/CarDetail's far shapes in a build that has them)
--   "stop"    ends it
-- The game's menus are hidden while something runs.
-- Phone detail is set in the place itself. Everything it prints starts with CAR and says whether the
-- window was in front: one behind others is held to about 15 frames a second.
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
local put = RS:WaitForChild("MoPut", 60)
local UIS = game:GetService("UserInputService")
local front = "unknown"
UIS.WindowFocused:Connect(function()
	front = "yes"
end)
UIS.WindowFocusReleased:Connect(function()
	front = "no"
end)
do
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.DisplayOrder, gui.ResetOnSpawn, gui.IgnoreGuiInset = "CarLookLabel", 9999, false, true
	local l = Instance.new("TextLabel")
	l.AnchorPoint, l.Position, l.Size = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -8), UDim2.fromOffset(240, 28)
	l.BackgroundColor3, l.TextColor3 = Color3.fromHex("#111827"), Color3.new(1, 1, 1)
	l.Text, l.TextSize, l.FontFace = "TEST BUILD: cars", 20, Font.fromEnum(Enum.Font.BuilderSansBold)
	l.Parent = gui
	gui.Parent = player:WaitForChild("PlayerGui")
end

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
local function look(me, only, face)
	local all = names()
	local pages = math.ceil(#all / PER)
	print(`CAR look: {#all} cars, {pages} pages`)
	local at = CFrame.new(0, 1500, 0)
	for page = only or 1, only or pages do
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
		for _, side in if face then { face } else { "front", "back" } do
			player:SetAttribute("CarAt", `page {page} of {pages} {side}`)
			print(`CAR {player:GetAttribute("CarAt")}: {table.concat(list, ", ")}`)
			local z = if side == "front" then 1 else -1
			view = CFrame.lookAt((at * CFrame.new(-22, 44, 74 * z)).Position, at.Position)
			task.wait(if side == "front" then 6 else 4)
			local t0 = os.clock()
			while only and running == me and os.clock() - t0 < 120 do
				task.wait(0.2)
			end
		end
		folder:Destroy()
	end
	if running == me then
		view = nil
		player:SetAttribute("CarAt", "done")
	end
	print("CAREND look")
end

local function stat(n)
	local ok, v = pcall(function()
		return Stats[n]
	end)
	return if ok and type(v) == "number" then v else 0
end
local function street(me, _, _, traffic)
	local d = CityStreets.MERIDIAN
	local x, z = CityStreets.toWorld(d, d.xs[6] + 20, (d.zs[5] + d.zs[6]) / 2)
	local x2, z2 = CityStreets.toWorld(d, d.xs[6], d.zs[1])
	task.spawn(function()
		put:InvokeServer(CFrame.new(x, d.y + 5, z), false)
	end)
	print("CAR street, settings:", workspace:GetAttribute("DetailTest"))
	task.wait(20)
	local folder = Instance.new("Folder")
	folder.Name = "CarLookStreet"
	folder.Parent = workspace
	local from, to = Vector3.new(x, d.y, z), Vector3.new(x2, d.y, z2)
	local along = CFrame.lookAt(from, to)
	local shown = 0
	local tracked = {}
	local WorldLife = if traffic then require(player.PlayerScripts:WaitForChild("Client", 10):WaitForChild("WorldLife", 10)) :: any else nil
	local CarDetail = if traffic then require(player.PlayerScripts.Client.CarDetail) :: any else nil
	local TRAFFIC = { "pip", "civic", "trail", "miata", "stallion", "rally", "camper", "hotshot", "ridgeback", "kitsune", "schoolbus", "bug", "woodie", "cruiser", "lemans", "svc:bus" }
	for i, name in if traffic then TRAFFIC else { "zenith", "lambo", "stretch", "gtr", "charger", "civic", "hyper", "wraith", "kitsune", "vette", "salon", "camper", "magnate", "stallion", "cruiser", "trail" } do
		pcall(Builder.loadCar, name, 5)
		local paint = PAINTS[(i - 1) % #PAINTS + 1]
		local at = along * CFrame.new(if i % 2 == 0 then 13 else -13, 0, -20 - (i // 2) * 20)
		local m, detail = nil, nil
		if WorldLife then
			m, detail = WorldLife.trafficCar(name, if string.sub(name, 1, 4) == "svc:" then nil else paint)
		else
			m = Builder.complete(name) and Builder.build(name, Color3.fromHex(paint))
		end
		if m and detail then
			m:PivotTo(at)
			m.Parent = folder
			table.insert(tracked, { detail, at })
			shown += 1
		elseif m then
			for _, p in m:GetDescendants() do
				if p:IsA("BasePart") then
					p.Anchored, p.CanCollide = true, false
				end
			end
			m:ScaleTo(0.8)
			m:PivotTo(at)
			m.Parent = folder
			shown += 1
		end
	end
	local placing = RunService.PreRender:Connect(function(dt)
		local cam = workspace.CurrentCamera
		for _, t in tracked do
			CarDetail.place(t[1], t[2], (t[2].Position - cam.CFrame.Position).Magnitude, dt)
		end
	end)
	print("CAR street cars parked:", shown, if traffic then "as traffic" else "as players' cars")
	view = CFrame.lookAt(from + Vector3.new(0, 14, 0), to)
	task.wait(5)
	for round = 1, 3 do
		if running ~= me then
			break
		end
		player:SetAttribute("CarAt", "street " .. round)
		local n, t0, last, worst, gpu, cpu, tris, draws = 0, os.clock(), os.clock(), 0, 0, 0, 0, 0
		while os.clock() - t0 < 20 do
			RunService.RenderStepped:Wait()
			local t = os.clock()
			n, worst, last = n + 1, math.max(worst, t - last), t
			gpu += stat("RenderGPUFrameTime") * 1000
			cpu += stat("RenderCPUFrameTime") * 1000
			tris += stat("SceneTriangleCount")
			draws += stat("SceneDrawcallCount")
		end
		print(string.format("CAR street %d, window in front: %s: %.1f fps, worst %.0f ms, graphics %.2f ms, cpu %.2f ms, %d triangles, %d draws, memory %.0f MB (meshes %.0f, instances %.0f, textures %.0f)", round, front, n / (os.clock() - t0), worst * 1000, gpu / n, cpu / n, tris / n, draws / n,
			Stats:GetTotalMemoryUsageMb(), Stats:GetMemoryUsageMbForTag(Enum.DeveloperMemoryTag.GraphicsMeshParts), Stats:GetMemoryUsageMbForTag(Enum.DeveloperMemoryTag.Instances), Stats:GetMemoryUsageMbForTag(Enum.DeveloperMemoryTag.GraphicsTexture)))
	end
	local far = 0
	for _, t in tracked do
		far += if t[1].shaped then 1 else 0
	end
	print("CAR street drawn as far shapes:", far, "of", #tracked)
	placing:Disconnect()
	folder:Destroy()
	player:SetAttribute("CarAt", "done")
	view = nil
	print("CAREND street")
end

player:GetAttributeChangedSignal("CarRun"):Connect(function()
	running += 1
	local me, what = running, player:GetAttribute("CarRun")
	local page, side = string.match(tostring(what), "^page (%d+) (%a+)$")
	local f = if what == "look" or page then look elseif what == "street" or what == "traffic" then street else nil
	if not page then
		view = nil
	end
	if f then
		-- (The game's menus and gifts out of the picture while it runs.)
		task.spawn(function()
			while running == me and player:GetAttribute("CarAt") ~= "done" do
				for _, g in player.PlayerGui:GetChildren() do
					if g:IsA("ScreenGui") and g.Name ~= "CarLookLabel" then
						g.Enabled = false
					end
				end
				task.wait(0.5)
			end
		end)
		player:SetAttribute("CarAt", "starting")
		local ok, err = pcall(f, me, tonumber(page), side, what == "traffic")
		if not ok then
			warn("CAR failed", err)
		end
	end
end)
print("CAR ready")
