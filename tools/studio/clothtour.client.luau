--!nocheck
-- The cloth's Studio check, on the player's screen (tools/studio/surfacebuild.py <copy> cloth): our
-- cloth in place of Roblox's everywhere at once (MaterialService.FabricName, default.project.json).
-- It runs by itself once the town is in: shops of every place that hold the most cloth, then every
-- piece of home furniture with cloth on it, each view with Roblox's cloth and with ours, holding
-- still for a few seconds after it prints SURFSHOT <name>; last the speed in one shop. Setting
-- SfStop stops it.
if not game:GetService("RunService"):IsStudio() then
	return
end
local RunService = game:GetService("RunService")
local MaterialService = game:GetService("MaterialService")
local player = game:GetService("Players").LocalPlayer
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local FABRIC = Enum.Material.Fabric

-- (Kegan may see the window: it says what it is.)
local tag = Instance.new("ScreenGui")
tag.Name, tag.DisplayOrder, tag.IgnoreGuiInset, tag.ResetOnSpawn = "TestBuild", 9999, true, false
local words = Instance.new("TextLabel")
words.Text, words.TextSize, words.Font = "TEST BUILD", 14, Enum.Font.GothamBold
words.TextColor3, words.BackgroundColor3 = Color3.new(1, 1, 1), Color3.fromRGB(200, 30, 40)
words.AnchorPoint, words.Position, words.Size = Vector2.new(0, 0.5), UDim2.new(0, 0, 0.6, 0), UDim2.fromOffset(110, 18)
words.Parent = tag
local gui = player:WaitForChild("PlayerGui")
tag.Parent = gui

-- What the built place says, before anything here touches it: this is what players would get.
local built = MaterialService:GetBaseMaterialOverride(FABRIC)
print("CLOTH built with:", built)
local function wear(on)
	local ok, err = pcall(function()
		MaterialService:SetBaseMaterialOverride(FABRIC, if on then "SurfFabric" else "")
	end)
	local now = MaterialService:GetBaseMaterialOverride(FABRIC)
	if not ok or now ~= (if on then "SurfFabric" else "") then
		print("CLOTH could not switch:", err, now)
	end
end

local seeing: CFrame? = nil
RunService:BindToRenderStep("SfSee", 5001, function()
	local cam = workspace.CurrentCamera
	if seeing and cam then
		cam.CFrame = seeing
		cam.Focus = seeing * CFrame.new(0, 0, -20)
	end
end)

local function stopped()
	return player:GetAttribute("SfStop") == true
end
local function clear()
	for _, g in gui:GetChildren() do
		if g:IsA("ScreenGui") and g ~= tag then
			g.Enabled = false
		end
	end
end
local function pair(name)
	for _, on in { false, true } do
		if stopped() then
			return
		end
		wear(on)
		task.wait(2)
		clear()
		print("SURFSHOT", name .. if on then "-on" else "-off")
		task.wait(5)
	end
end
local function rate(name)
	local n, from = 0, os.clock()
	while os.clock() - from < 8 do
		RunService.RenderStepped:Wait()
		n += 1
	end
	print(string.format("SURFRATE %s: %.1f fps", name, n / (os.clock() - from)))
end

-- The biggest shop of a kind, wherever in the world it stands.
local function find(kind)
	local best = nil
	for _, name in { "Metro", "IslandTown", "DesertTown", "SnowTown", "SnowPlaces" } do
		for _, u in require(Shared[name]).units() do
			if u.kind == kind and (not best or u.w > best.w) then
				best = u
			end
		end
		if best then
			return best
		end
	end
	return nil
end

-- Every piece of furniture with cloth on it, in rows in the open air.
local function showroom(at: CFrame)
	local Homes, HomeRooms, HomeFurniture = require(Shared.Homes), require(Shared.HomeRooms), require(Shared.HomeFurniture)
	local client = player:WaitForChild("PlayerScripts")
	local make = require(client:FindFirstChild("Interiors", true)).make
	local model = Instance.new("Model")
	model.Name = "ClothShowroom"
	local n = 0
	for _, it in Homes.ITEMS do
		local list = {}
		HomeFurniture.draw(HomeRooms.kit(list, (n % 8) * 11 - 38.5, math.floor(n / 8) * 11, 0, 1), it, if it.tint then Homes.PAINT[n % #Homes.PAINT + 1] else nil)
		local cloth = false
		for _, p in list do
			cloth = cloth or p.m == "Fabric"
		end
		if cloth then
			n += 1
			for _, p in list do
				make(p, at).Parent = model
			end
		end
	end
	local floor = Instance.new("Part")
	floor.Anchored, floor.Size, floor.Material, floor.Color = true, Vector3.new(120, 1, 90), Enum.Material.WoodPlanks, Color3.fromRGB(150, 115, 80)
	floor.CFrame = at * CFrame.new(0, -0.5, 25)
	floor.Parent = model
	model.Parent = workspace
	print("CLOTH showroom pieces:", n)
end

task.spawn(function()
	local ask = game:GetService("ReplicatedStorage"):WaitForChild("SfAsk", 30)
	local start = os.clock()
	while not (player.Character and player.Character.PrimaryPart) and os.clock() - start < 90 do
		task.wait(1)
	end
	task.wait(25)
	for i, kind in { "boutique", "vinyl", "tea", "inn", "lodgelobby", "surf" } do
		if stopped() then
			return
		end
		local u = find(kind)
		if not u then
			print("CLOTH no shop:", kind)
			continue
		end
		local frame = CFrame.new(u.x, u.y, u.z) * CFrame.Angles(0, u.yaw, 0)
		-- (Inside, the player off to one side by the glass, out of the picture.)
		ask:FireServer("SfPut", frame * CFrame.new(u.w / 2 - 3, 4, 2.5))
		seeing = CFrame.lookAt(frame * Vector3.new(-(u.w / 2 - 4), 9, 3), frame * Vector3.new(4, 3, 22))
		task.wait(14)
		pair("shop-" .. kind)
		if i == 1 then
			seeing = CFrame.lookAt(frame * Vector3.new(0, 7, -22), frame * Vector3.new(0, 7, 0))
			task.wait(2)
			pair("front-" .. kind)
		end
	end
	local home = find("boutique")
	local at = CFrame.new(home.x, home.y + 900, home.z)
	showroom(at)
	ask:FireServer("SfPut", at * CFrame.new(0, 4, -12))
	seeing = CFrame.lookAt(at * Vector3.new(0, 26, -20), at * Vector3.new(0, 0, 18))
	task.wait(8)
	pair("furniture")
	seeing = CFrame.lookAt(at * Vector3.new(-20, 9, -9), at * Vector3.new(-14, 1, 12))
	pair("furniture-near")
	for _, on in { false, true, false, true } do
		wear(on)
		task.wait(2)
		rate(if on then "on" else "off")
	end
	print("SURFRUN done")
end)
