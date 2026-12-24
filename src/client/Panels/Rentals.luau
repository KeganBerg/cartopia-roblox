--!strict
-- Island Rentals' menu (client/IslandRentals opens it at the stand or the desk with
-- Hud.open("rentals", arg)): the three rides side by side as big 3D pictures, each with its name
-- and a green RIDE FREE button. The one you're riding says so instead. Few words (Kegan: island
-- menus are pictures, big text and few words).
-- arg: { riding = id?, rent = (id) -> () }

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ui = require(script.Parent.Parent.Ui)
local Thumb = require(script.Parent.Parent.Thumb) :: any

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rentals = require(Shared:WaitForChild("IslandRentals")) :: any
local Paint = require(Shared:WaitForChild("Models"):WaitForChild("Paint")) :: any

local Panel = {}
Panel.id = "rentals"

-- Each ride's tile colour (Ui.COLORS).
local TILE = { buggy = "edit", jeep = "green", tuktuk = "friends" }

-- The tuk-tuk's picture: its own pieces in the frame (it isn't one of the game's cars).
local function tukPicture(color: string, size: UDim2): ViewportFrame
	local vp = Instance.new("ViewportFrame")
	vp.Size = size
	vp.BackgroundTransparency = 1
	vp.Ambient = Color3.fromRGB(170, 175, 185)
	vp.LightColor = Color3.new(1, 1, 1)
	vp.LightDirection = Vector3.new(-1, -2, -1.2)
	local Farmland = require(script.Parent.Parent.Farmland) :: any
	local m = Instance.new("Model")
	for _, p in Rentals.tuktukPieces(color) do
		local ok, part = pcall(Farmland.make, p, CFrame.identity)
		if ok and part then
			part.Parent = m
		end
	end
	m.Parent = vp
	-- (Degrees: from the front corner, as the game's car pictures.)
	pcall(Thumb.pose, vp, m, { yaw = 32, pitch = 12, aspect = 1.5, fill = 0.86, middle = true })
	return vp
end

function Panel.open(ctx: any, arg: any): Instance
	local overlay, _, body = Ui.panel(ctx.gui, "ISLAND RENTALS", { width = 700, height = 380, onClose = ctx.close })
	local row = Ui.new("Frame", {
		Name = "Rides",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Parent = body,
	}, {
		Ui.new("UIGridLayout", {
			CellSize = UDim2.new(1 / 3, -12, 1, -12),
			CellPadding = UDim2.fromOffset(12, 0),
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
		}),
	})
	for i, r in Rentals.RIDES do
		local riding = arg and arg.riding == r.id
		local holder = Ui.new("Frame", { Name = `Ride{r.id}`, BackgroundTransparency = 1, LayoutOrder = i, Parent = row })
		local _, face = Ui.button({ Name = "Tile", Size = UDim2.new(1, 0, 1, -4), Parent = holder }, TILE[r.id] or "garage", nil, { radius = 18, flat = true })
		-- The picture, big, over a soft light patch.
		local glow = Ui.new("Frame", {
			Name = "Glow",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 10),
			Size = UDim2.new(1, -20, 0, 136),
			BackgroundColor3 = Ui.WHITE,
			BackgroundTransparency = 0.82,
			Parent = face,
		}, { Ui.corner(14) })
		local size = UDim2.fromScale(1, 1)
		if r.model == "tuktuk" then
			tukPicture(r.color, size).Parent = glow
		else
			local ok, vp = pcall(Thumb.car, r.model, size, Paint.jobOf({ color = r.color }))
			if ok and vp then
				vp.Parent = glow
			end
		end
		Ui.text({
			Name = "Name",
			Text = r.name,
			TextSize = 24,
			Position = UDim2.fromOffset(6, 152),
			Size = UDim2.new(1, -12, 0, 32),
			Stroke = 2.5,
			Parent = face,
		})
		if riding then
			Ui.text({
				Name = "Riding",
				Text = "RIDING",
				TextSize = 24,
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, -18),
				Size = UDim2.new(1, -24, 0, 44),
				TextColor3 = Color3.fromHex("#ffe27a"),
				Stroke = 2.5,
				Parent = face,
			})
		else
			Ui.buy({
				Name = "Ride",
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, -14),
				Size = UDim2.new(1, -28, 0, 48),
				Parent = face,
			}, "RIDE FREE", "green", function()
				ctx.close()
				if arg and arg.rent then
					arg.rent(r.id)
				end
			end, 22)
		end
	end
	return overlay
end

return Panel
