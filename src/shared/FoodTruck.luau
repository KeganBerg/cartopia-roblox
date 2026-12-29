--!strict
-- The food truck of the race places: the raceway's plaza (client/Raceway), the drag strip's fan zone
-- (shared/Dragway), the derby (shared/Derby) and the Car Meet (shared/MeetLot), each in its own
-- colours with its own signs hung on. One model for all (tools/servicecars, svc:foodtruck); a plain
-- shape stands in until it has arrived, and stays, unseen, as what the truck is solid with.
--
-- In its own frame: nose +Z, the hatch, counter and awning on +X, standing on cf. At scale 1 it's 20
-- long: the kitchen z -10 to 3.8, x ±3.8, its roof at 10.9; the hatch z -8.2 to 1.4, y 5.8 to 9; the
-- counter's top at 5.8, out to x 5; the awning's edge at x 6.7, y 8.3. FoodTruck.MENU is the bare
-- wall beside the hatch.

local FoodTruck = {}

FoodTruck.MODEL = "svc:foodtruck"
FoodTruck.MENU = { at = Vector3.new(3.9, 7.5, 2.6), w = 2.1, h = 3.4 }
FoodTruck.ROOF = 10.9
FoodTruck.MID = -3.1 -- the kitchen's middle along z

function FoodTruck.stand(parent: Instance, cf: CFrame, scale: number, paint: Color3, trim: Color3)
	local RealCar = require(script.Parent.RealCar) :: any
	local function block(name: string, size: Vector3, at: Vector3, colour: Color3, solid: boolean): BasePart
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.Size = size * scale
		p.CFrame = cf * CFrame.new(at * scale)
		p.Color = colour
		p.Material = Enum.Material.SmoothPlastic
		p.CanCollide, p.CanTouch, p.CanQuery = solid, false, solid
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.Parent = parent
		return p
	end
	local keep = {
		block("TruckBody", Vector3.new(7.5, 10.4, 13.6), Vector3.new(0, 5.5, -3.1), paint, true),
		block("TruckCab", Vector3.new(6.9, 8.6, 3), Vector3.new(0, 4.7, 5.2), paint, true),
		block("TruckBonnet", Vector3.new(6.9, 4.4, 3.2), Vector3.new(0, 2.6, 8.3), paint, true),
	}
	local blocks = {
		block("TruckStripe", Vector3.new(7.6, 0.6, 13.7), Vector3.new(0, 4.2, -3.1), trim, false),
		block("TruckAwning", Vector3.new(3, 0.2, 10), Vector3.new(5.2, 9.2, -3.4), trim, false),
	}
	RealCar.stand(parent, { model = FoodTruck.MODEL, color = paint, stripe = trim, cf = cf, scale = scale, name = "FoodTruck" }, blocks, keep)
end

return FoodTruck
