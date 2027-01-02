--!strict
-- Repaving a worn stretch of road (client/RoadCare opens it with the stretch's "x,z"): the road as it
-- is, as it'll be, and REPAVE or REPAVE ALL. It's free, so there's no price and nothing to confirm.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AuraTextures = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("AuraTextures")) :: any
local Pictures = require(ReplicatedStorage.Shared:WaitForChild("Pictures")) :: any
local RoadCare = require(script.Parent.Parent.RoadCare) :: any
local Ui = require(script.Parent.Parent.Ui) :: any

local Repave = {}
Repave.id = "repave"

local ROAD, FRESH = Color3.fromHex("#8a9197"), Color3.fromHex("#2b2e32")
local TALL = 128

local function picture(parent: Instance, key: string, at: UDim2, size: UDim2, turn: number?, dark: number?)
	local t = AuraTextures[key]
	local image = Ui.new("ImageLabel", {
		Name = key,
		BackgroundTransparency = 1,
		-- (The pictures are drawn with the road's own grey as 0.7: tools/auratex/road.mjs.)
		-- (`dark`: a crack drawn bolder than it lies on the road, to read at this size.)
		ImageColor3 = Color3.new(math.min(ROAD.R / 0.7, 1), math.min(ROAD.G / 0.7, 1), math.min(ROAD.B / 0.7, 1)):Lerp(Color3.new(), dark or 0),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = at,
		Size = size,
		Rotation = turn or 0,
		ZIndex = if dark then 3 else 2,
		Parent = parent,
	})
	if size.X.Scale == 1 then
		-- (The whole card: rounded with it, as its clip is square.)
		Ui.corner(14).Parent = image
	end
	if t and t.id ~= 0 then
		Pictures.set(image, "Image", t.id)
	end
end

-- A piece of road from above: sidewalk top and bottom, the line down the middle.
local function road(parent: Instance, name: string, x: number, fresh: boolean)
	local card = Ui.new("Frame", { Name = name, Position = UDim2.new(x, if x == 0 then 4 else 8, 0, 2), Size = UDim2.new(0.5, -12, 0, TALL), BackgroundColor3 = if fresh then FRESH else ROAD, ClipsDescendants = true, Parent = parent }, {
		Ui.corner(14),
		Ui.stroke(3),
	})
	if not fresh then
		picture(card, "roadtone", UDim2.fromScale(0.5, 0.5), UDim2.new(1, 0, 1, 0))
		picture(card, "roadcrack", UDim2.fromScale(0.45, 0.28), UDim2.fromOffset(190, 95), 0, 0.5)
		picture(card, "roadcraze", UDim2.fromScale(0.74, 0.76), UDim2.fromOffset(74, 74), 0, 0.5)
	end
	for i = 0, 2 do
		Ui.new("Frame", { Name = "Dash", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale((i + 0.5) / 3, 0.5), Size = UDim2.fromOffset(36, 7), BackgroundColor3 = if fresh then Ui.WHITE else Color3.fromHex("#c3c8cc"), BorderSizePixel = 0, ZIndex = 4, Parent = card }, { Ui.corner(2) })
	end
end

function Repave.open(ctx: any, key: any): Instance
	local overlay, _sheet, body = Ui.panel(ctx.gui, "Free Repaving", { width = 460, height = 300, onClose = ctx.close })
	local all = #RoadCare.worn()
	local row = Ui.new("Frame", { Name = "Roads", Size = UDim2.new(1, 0, 0, TALL + 4), BackgroundTransparency = 1, Parent = body })
	road(row, "Worn", 0, false)
	road(row, "Fresh", 0.5, true)
	local function go(which: string?)
		return function()
			ctx.close()
			RoadCare.repave(which)
		end
	end
	local y = UDim.new(1, -56)
	local one = if type(key) == "string" then key else nil
	if one and all > 1 then
		Ui.buy({ Name = "Repave", Position = UDim2.new(UDim.new(0, 4), y), Size = UDim2.new(0.5, -12, 0, 50), Parent = body }, "REPAVE", "garage", go(one), 20)
		Ui.buy({ Name = "RepaveAll", Position = UDim2.new(UDim.new(0.5, 8), y), Size = UDim2.new(0.5, -12, 0, 50), Parent = body }, "REPAVE ALL", "green", go(nil), 20)
	else
		Ui.buy({ Name = "Repave", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(UDim.new(0.5, 0), y), Size = UDim2.new(0.6, 0, 0, 50), Parent = body }, "REPAVE", "green", go(one), 20)
	end
	return overlay
end

return Repave
