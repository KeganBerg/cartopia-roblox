--!strict
-- Little 3D pictures for the homes menus, in ViewportFrames: a tier's flat furnished and cut open
-- like a doll's house (Panels/Homes' cards), and one piece of furniture (client/HomeFurnish's
-- cards), drawn from the same pieces as the real thing (shared/HomeRooms, shared/HomeFurniture).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Homes = require(Shared:WaitForChild("Homes")) :: any
local HomeRooms = require(Shared:WaitForChild("HomeRooms")) :: any
local HomeTowers = require(Shared:WaitForChild("HomeTowers")) :: any
local HomeFurniture = require(Shared:WaitForChild("HomeFurniture")) :: any
local HomeShowCar = require(script.Parent:WaitForChild("HomeShowCar")) :: any

local HomePics = {}

local function makePart(): any
	return (require(script.Parent:WaitForChild("Interiors")) :: any).make
end

local function viewport(parent: GuiObject, back: string): ViewportFrame
	local vp = Instance.new("ViewportFrame")
	vp.Name = "Picture"
	vp.BackgroundColor3 = Color3.fromHex(back)
	vp.BackgroundTransparency = 0
	vp.BorderSizePixel = 0
	vp.Size = UDim2.fromScale(1, 1)
	vp.Ambient = Color3.fromHex("#b8b8c8")
	vp.LightColor = Color3.fromHex("#fff2dc")
	vp.LightDirection = Vector3.new(-0.6, -1, -0.4)
	vp.Parent = parent
	return vp
end

local function put(vp: ViewportFrame, list: { any }, eye: Vector3, look: Vector3, fov: number?)
	local make = makePart()
	local m = Instance.new("Model")
	for _, piece in list do
		if piece.n == "FlatCeiling" or piece.n == "Ceiling" then
			continue
		end
		make(piece, CFrame.identity).Parent = m
	end
	HomeShowCar.dress(m)
	m.Parent = vp
	local cam = Instance.new("Camera")
	cam.FieldOfView = fov or 40
	cam.CFrame = CFrame.lookAt(eye, look)
	cam.Parent = vp
	vp.CurrentCamera = cam
end

-- A tier's flat, furnished, seen from outside its glass and above (no glass, no ceiling).
function HomePics.flat(parent: GuiObject, tier: string): ViewportFrame
	local vp = viewport(parent, "#9cc8ef")
	local list = {}
	local layout = table.clone(Homes.starterFor(tier))
	local w, d
	if tier == "penthouse" then
		w, d = 46, 30
		local k = HomeRooms.kit(list, 0, 0, 0, 3)
		k:box("Floor", 0, -0.6, d / 2, w, 0.6, d, "#d7ccc8", "Marble")
		k:box("Wall", 0, 0, d + 0.5, w, 12, 1, "#f3eee6")
		k:box("Wall", -w / 2 - 0.5, 0, d / 2, 1, 12, d + 2, "#f3eee6")
		k:box("Terrace", 0, -0.6, -4, w, 0.6, 8, "#a1887f", "WoodPlanks")
		layout = {
			{ i = "corner-sofa", x = -14, z = 10, r = 0, c = 3 },
			{ i = "round-rug", x = -12, z = 8, r = 0, c = 13 },
			{ i = "piano", x = 12, z = 20, r = 0, c = 1 },
			{ i = "king-bed", x = 2, z = 22, r = 0, c = 12 },
			{ i = "palm", x = -20, z = 26, r = 0, c = 1 },
			{ i = "arc-lamp", x = -4, z = 12, r = 0, c = 1 },
			{ i = "hot-tub", x = 14, z = -3.5, r = 0, c = 1 },
			{ i = "tv-unit", x = -14, z = 2.5, r = 2, c = 1 },
		}
	else
		local shape = HomeTowers.SHAPES[tier]
		w, d = shape.w, shape.d
		-- (A flat over a shop shows its own look; only its furnished storey, from above.)
		local flat = { oa = 0, ob = 0, yaw = 0, w = w, d = d, tier = tier, u = 0, street = shape.style ~= nil }
		for _, p in HomeRooms.flat({ f = { seed = 5 } }, flat, true) do
			if p.y < 11.5 and p.n ~= "StreetDoor" and p.n ~= "StreetDoorFrame" and p.n ~= "StreetDoorKnob" and not string.match(p.n, "^Beam") and not string.match(p.n, "^Duct") then
				table.insert(list, p)
			end
		end
		local k = HomeRooms.kit(list, 0, 0, 0, 3)
		k:box("Floor", 0, -0.6, d / 2, w, 0.6, d, "#9e9e9e", "Concrete")
		k:box("Wall", 0, 0, d + 0.5, w, 12, 1, "#f3eee6")
		k:box("Wall", -w / 2 - 0.5, 0, d / 2, 1, 12, d + 2, "#f3eee6")
		local b = shape.balcony
		k:box("Balcony", (b[1] + b[2]) / 2, -0.6, -b[3] / 2, b[2] - b[1], 0.6, b[3], "#a1887f", "WoodPlanks")
		if tier == "apartment" then
			table.insert(layout, { i = "dining-table", x = -12, z = 9, r = 1, c = 1 })
			table.insert(layout, { i = "counter", x = -2, z = 20.5, r = 2, c = 1 })
			table.insert(layout, { i = "tv-unit", x = -6, z = 1.5, r = 2, c = 1 })
			table.insert(layout, { i = "plant", x = 18, z = 2, r = 0, c = 1 })
		else
			table.insert(layout, { i = "tv-unit", x = -6, z = 1.5, r = 2, c = 1 })
			table.insert(layout, { i = "plant", x = w / 2 - 2, z = 3, r = 0, c = 1 })
		end
	end
	local holder = { oa = 0, ob = 0, yaw = 0, w = w, d = d }
	for _, p in layout do
		local it = Homes.item(p.i)
		if it then
			local oa, ob = HomeTowers.toFloor(holder, p.x, p.z)
			local k = HomeRooms.kit(list, oa, ob, p.r * math.pi / 2, 1)
			HomeFurniture.draw(k, it, if it.tint then Homes.PAINT[p.c] else nil)
		end
	end
	local span = math.max(w, d)
	put(vp, list, Vector3.new(w * 0.35, span * 0.95, -span * 0.75), Vector3.new(0, 0, d * 0.45), 40)
	return vp
end

-- One piece of furniture, turned a little towards you. colour: its paint (nil: its own).
function HomePics.item(parent: GuiObject, id: string, colour: string?): ViewportFrame?
	local it = Homes.item(id)
	if not it then
		return nil
	end
	local vp = viewport(parent, "#e3ecf7")
	vp.BackgroundTransparency = 1
	local list = {}
	local k = HomeRooms.kit(list, 0, 0, 0, 1)
	HomeFurniture.draw(k, it, colour or (if it.tint then Homes.PAINT[11] else nil))
	local top = 1
	for _, p in list do
		top = math.max(top, p.y + p.h / 2)
	end
	local size = math.max(it.w, it.d, top)
	put(vp, list, Vector3.new(size * 0.9, top * 0.6 + size * 0.75, -size * 1.35), Vector3.new(0, top * 0.4, 0), 40)
	return vp
end

return HomePics
