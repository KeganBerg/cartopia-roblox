--!strict
-- A photograph of one of the game's own cars on a board out in the world (a piece with `photo`:
-- client/Farmland.make; the Breakaway's posters, shared/BreakawayProps): the real model, nose to the
-- left, on a road at dusk. The board shows its plain colour until the car's shapes have arrived.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RealCar = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RealCar")) :: any

local SignPhoto = {}

export type Photo = { car: string, color: string }

-- The picture itself, filling `parent` (w by h across).
function SignPhoto.draw(parent: Instance, photo: Photo): boolean
	local car = RealCar.build({ model = photo.car, color = Color3.fromHex(photo.color), cf = CFrame.new(), scale = 1 })
	if not car then
		return false
	end
	local sky = Instance.new("Frame")
	sky.Name = "Dusk"
	sky.Size = UDim2.fromScale(1, 1)
	sky.BorderSizePixel = 0
	sky.BackgroundColor3 = Color3.new(1, 1, 1)
	local shade = Instance.new("UIGradient")
	shade.Rotation = 90
	shade.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromHex("#26345c")),
		ColorSequenceKeypoint.new(0.42, Color3.fromHex("#b9604a")),
		ColorSequenceKeypoint.new(0.56, Color3.fromHex("#f0a35a")),
		ColorSequenceKeypoint.new(0.64, Color3.fromHex("#5a5560")),
		ColorSequenceKeypoint.new(1, Color3.fromHex("#33343c")),
	})
	shade.Parent = sky
	sky.Parent = parent
	local view = Instance.new("ViewportFrame")
	view.Name = "Photo"
	view.Size = UDim2.fromScale(1, 1)
	view.ZIndex = 2
	view.BackgroundTransparency = 1
	view.Ambient = Color3.fromRGB(150, 140, 150)
	view.LightColor = Color3.fromRGB(255, 236, 214)
	view.LightDirection = Vector3.new(-0.7, -1, -0.5)
	-- (Its shadow on the road, out to its wheels.)
	for n, look in { { 9.6, 18.4, 0.72 }, { 9.1, 17.9, 0.5 }, { 8.6, 17.4, 0 } } do
		local dark = Instance.new("Part")
		dark.Size = Vector3.new(look[1], 0.02, look[2])
		dark.Color = Color3.fromHex("#24242b")
		dark.Material = Enum.Material.SmoothPlastic
		dark.Transparency = look[3]
		dark.Position = Vector3.new(0, (n - 3) * 0.03, 0)
		dark.Parent = view
	end
	car.Parent = view
	local cam = Instance.new("Camera")
	cam.FieldOfView = 19
	-- (From its left, a little ahead of it and a little above: the whole car, chain and all.)
	local mid = Vector3.new(0, 1.6, -0.2)
	cam.CFrame = CFrame.lookAt(mid + Vector3.new(1, 0.2, 0.42).Unit * 25, mid)
	cam.Parent = view
	view.CurrentCamera = cam
	view.Parent = parent
	return true
end

-- On a part's front, as soon as the car's shapes are in. (Kept in PlayerGui and shown on the board: a
-- ViewportFrame draws nothing on a SurfaceGui that's in the world itself. Seen in Studio.)
function SignPhoto.put(part: BasePart, photo: Photo)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Photo"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.MaxDistance = 400
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ResetOnSpawn = false
	gui.Active = false
	gui.Adornee = part
	part.Destroying:Once(function()
		gui:Destroy()
	end)
	task.spawn(function()
		-- (The board's put in the world a moment after its picture's asked for.)
		local t = 0
		while not part:IsDescendantOf(workspace) and t < 20 do
			t += task.wait(0.2)
		end
		for _ = 1, 60 do
			if not part:IsDescendantOf(workspace) then
				gui:Destroy()
				return
			end
			if RealCar.ready({ [photo.car] = true }) then
				local ok, err = pcall(SignPhoto.draw, gui, photo)
				if not ok then
					warn("SignPhoto:", err)
				end
				gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
				return
			end
			task.wait(1)
		end
	end)
end

return SignPhoto
