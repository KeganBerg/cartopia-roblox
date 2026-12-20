--!strict
-- Meridian City's ground, its highway in from Downtown Highvale and the invisible walls round
-- them (shared/Metro.fixed) and round its suburbs (shared/MetroEdge.fixed), built once on this player's client in the shared world. A couple of
-- hundred plain parts, kept for good: they're what you stand and drive on out there, where
-- the server's world ends. The towers are client/Horizon's, and the street detail is
-- client/Farmland's, built only near the player.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Metro = require(Shared:WaitForChild("Metro")) :: any
local MetroEdge = require(Shared:WaitForChild("MetroEdge")) :: any
local Catalog = require(Shared:WaitForChild("Models"):WaitForChild("Catalog")) :: any

local MetroClient = {}

local function material(name: string?): Enum.Material
	if name then
		local ok, m = pcall(function()
			return (Enum.Material :: any)[name]
		end)
		if ok and m then
			return m
		end
	end
	return Enum.Material.SmoothPlastic
end

function MetroClient.start()
	task.spawn(function()
		-- Only in the shared world (server/World sets its Reach).
		local world = workspace:WaitForChild("World", math.huge)
		while type(world:GetAttribute("Reach")) ~= "number" do
			task.wait(1)
		end
		local folder = Instance.new("Folder")
		folder.Name = "Metro"
		-- (And the suburbs' round it: their outer wall and the parks' name signs, shared/MetroEdge.)
		local pieces = Metro.fixed(Catalog.SEASON)
		for _, p in MetroEdge.fixed(Catalog.SEASON) do
			table.insert(pieces, p)
		end
		-- (And the solid ground beside the highway past its exits, where there's no Terrain:
		-- shared/MetroEdge.ground. Worked out a little at a time, so no frame stalls.)
		local t0 = os.clock()
		for _, p in MetroEdge.ground(Catalog.SEASON, Catalog.MEADOW, function()
			if os.clock() - t0 > 0.008 then
				task.wait()
				t0 = os.clock()
			end
		end) do
			table.insert(pieces, p)
		end
		for _, p in pieces do
			local part = Instance.new("Part")
			part.Name = p.n
			part.Anchored = true
			part.Size = Vector3.new(p.w, p.h, p.d)
			part.CFrame = CFrame.new(p.x, p.y, p.z) * CFrame.Angles(0, p.ry or 0, 0) * CFrame.Angles(p.rx or 0, 0, 0) * CFrame.Angles(0, 0, p.rz or 0)
			part.Color = Color3.fromHex(p.c)
			part.Material = material(p.m)
			part.TopSurface = Enum.SurfaceType.Smooth
			part.BottomSurface = Enum.SurfaceType.Smooth
			part.CanCollide = p.solid == true
			part.CanQuery = p.solid == true and not p.hidden
			part.CanTouch = false
			part.CastShadow = false
			if p.hidden then
				part.Transparency = 1
			end
			if p.road then
				-- (So the weather coats it as every other road: client/TownWeather.)
				part:SetAttribute("Road", true)
			end
			if p.text then
				local gui = Instance.new("SurfaceGui")
				gui.Face = Enum.NormalId.Front
				gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
				gui.PixelsPerStud = 20
				local label = Instance.new("TextLabel")
				label.BackgroundTransparency = 1
				label.Size = UDim2.fromScale(1, 1)
				label.Text = p.text
				label.TextScaled = true
				label.TextColor3 = Color3.new(1, 1, 1)
				label.FontFace = Font.fromEnum(Enum.Font.LuckiestGuy)
				local stroke = Instance.new("UIStroke")
				stroke.Thickness = 6
				stroke.Color = Color3.fromHex("#0d1b2a")
				stroke.Parent = label
				label.Parent = gui
				gui.Parent = part
			end
			part.Parent = folder
		end
		folder.Parent = workspace
	end)
end

return MetroClient
