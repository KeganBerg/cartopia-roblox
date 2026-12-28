-- Seated drivers and town buildings side by side, for a look at the real models in Studio (EDIT mode
-- or a Play's SERVER context; run with execute_luau). Everything lands in workspace.DriverShow at
-- y 3000. Never save the place afterwards.
--   _G is not shared between runs: run the whole file each time, with WHAT set first:
--   WHAT = "drivers" | "town"
local WHAT = WHAT or "drivers"
local RS, SSS, Players = game:GetService("ReplicatedStorage"), game:GetService("ServerScriptService"), game:GetService("Players")
local Builder = require(RS.Shared.Models.Builder)
local Y = 3000
local old = workspace:FindFirstChild("DriverShow")
if old then old:Destroy() end
local show = Instance.new("Folder")
show.Name = "DriverShow"
show.Parent = workspace
local floor = Instance.new("Part")
floor.Name = "Floor"
floor.Anchored = true
floor.Size = Vector3.new(900, 1, 900)
floor.Position = Vector3.new(0, Y - 0.5, 0)
floor.Color = Color3.fromRGB(110, 150, 90)
floor.Material = Enum.Material.SmoothPlastic
floor.Parent = show
local report = {}
Builder.loadMeshes(60)
if WHAT == "drivers" then
	local Driver = require(SSS.Server.Driver)
	local CARS = { "wraith", "trail", "miata", "civic", "kingsway", "starseeker", "parcelrocket", "tomorrow", "schoolbus", "buggy" }
	local function desc(h: number, w: number, head: number, body: number, prop: number): HumanoidDescription
		local d = Instance.new("HumanoidDescription")
		d.HeightScale, d.WidthScale, d.DepthScale, d.HeadScale, d.BodyTypeScale, d.ProportionScale = h, w, w, head, body, prop
		local skin = Color3.fromRGB(234, 184, 146)
		d.HeadColor, d.LeftArmColor, d.RightArmColor = skin, skin, skin
		d.TorsoColor = Color3.fromRGB(200, 40, 40)
		d.LeftLegColor, d.RightLegColor = Color3.fromRGB(30, 70, 180), Color3.fromRGB(30, 70, 180)
		return d
	end
	local LOOKS: { { any } } = {
		{ "blocky", desc(1, 1, 1, 0, 0) },
		{ "tall", desc(1.05, 0.8, 0.95, 1, 0) },
		{ "small", desc(0.9, 0.7, 1, 0, 1) },
	}
	-- A real player's look (hair, hat, clothes): Roblox's own account.
	local ok, d = pcall(function() return Players:GetHumanoidDescriptionFromUserId(1) end)
	if ok then table.insert(LOOKS, { "real", d }) else table.insert(report, "no real look: " .. tostring(d)) end
	for j, look in LOOKS do
		for i, id in CARS do
			pcall(Builder.loadCar, id, 20)
			local car = Builder.build(id)
			if not car then table.insert(report, "no car " .. id) continue end
			car:SetAttribute("Model", id)
			car.Name = "Car"
			car:ScaleTo(0.8)
			local at = CFrame.new((i - 5.5) * 30, Y, (j - 2.5) * 44)
			car:PivotTo(at)
			for _, p in car:GetDescendants() do if p:IsA("BasePart") then p.Anchored = true end end
			local who = Players:CreateHumanoidModelFromDescription(look[2], Enum.HumanoidRigType.R15)
			who.Name = look[1] .. ":" .. id
			who:PivotTo(at * CFrame.new(0, 3, 0))
			for _, p in who:GetDescendants() do
				if p:IsA("BasePart") then p.Anchored = true p.Transparency = 1 elseif p:IsA("Decal") then p.Transparency = 1 end
			end
			who.Parent = show
			car.Parent = who
			local good, rig = pcall(Driver.seat, who, car, 0.8)
			if good and rig then
				for _, p in rig:GetDescendants() do if p:IsA("BasePart") then p.Anchored = true end end
				table.insert(report, `{who.Name}: seated at {string.format("%.2f", rig:GetScale())}, {#rig:GetDescendants()} things`)
			else
				table.insert(report, `{who.Name}: NO DRIVER {good} {rig}`)
			end
		end
	end
else
	local TownView = require(SSS.Server.TownView)
	local data = require(RS.Shared.Game.data)
	local lib = require(RS.Shared.Game.lualib_bundle)
	local LIST = { "busdepot@7", "busdepot@10", "postoffice@7", "vet@7", "bowling@7", "motel@7", "police@10", "tuner@7", "bodyshop@7", "carwash@7", "parts@7", "diner@7", "firehouse@7", "tacos@7", "hospital@7", "hq@10", "pizza@7", "townhouse@7", "library@7", "cinema@7", "dynolab@7", "helipad@7", "bungalow@7", "gas@7", "highschool@7", "glasstower@10" }
	for n, a in LIST do
		local id, level = string.match(a, "^(%w+)@(%d+)$")
		local def = data.buildingDef(id)
		local x, z = ((n - 1) % 7 - 3) * 110, ((n - 1) // 7 - 1.5) * 130
		local ok, err = pcall(function()
			local v = TownView.new(show, "T" .. n, Vector3.new(x, Y, z), 1, function() end)
			v:_renderBuildings({ { uid = "b", def = id, x = 8, z = 8, rot = 0, level = tonumber(level) } }, lib.__TS__New(lib.Set, {}), nil)
			for _, c in v.folder:GetChildren() do if c.Name ~= "Buildings" then c:Destroy() end end
			-- (The town draws a plot from its corner: bring the building to the grid's spot.)
			local box, _ = v.folder.Buildings:FindFirstChildWhichIsA("Model") and v.folder.Buildings:FindFirstChildWhichIsA("Model"):GetBoundingBox()
			table.insert(report, `{a}: at {box and box.Position} for {def and def.w}x{def and def.h}`)
		end)
		if not ok then table.insert(report, `{a}: FAILED {err}`) end
	end
end
return table.concat(report, "\n")
