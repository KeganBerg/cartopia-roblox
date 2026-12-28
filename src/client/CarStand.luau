--!strict
-- A car's picture standing on the ground (the race screens): the car seen low from its front
-- corner with its shadow under its wheels, and on the big cards a painted grid slot in a pool of
-- light, so no car ever hangs in mid air (Kegan, 2026-12-26: "I hate the floating car assets ...
-- they look so out of place").
--
--   local pic = Thumb.new("Cars", id, size, paint)
--   pic.Position = ...
--   CarStand.put(pic, parent, { aspect = 150 / 96 })
--
-- The ground is a picture drawn for exactly the view Thumb.pose gives a car (tools/auratex
-- carshade, gridslot; gridslotr is the slot for a car facing the other way), laid under the car's
-- own footprint.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AuraTextures = require(Shared:WaitForChild("AuraTextures")) :: any
local Pictures = require(Shared:WaitForChild("Pictures")) :: any
local Thumb = require(script.Parent:WaitForChild("Thumb"))

local CarStand = {}

-- The view the ground is drawn for (tools/auratex/build.mjs standView): degrees round and down.
CarStand.YAW = 34
CarStand.PITCH = 11
-- The ground picture's size over the car's footprint (STAND_W, STAND_H there).
local OVER_W, OVER_H = 2.4, 4
-- Where the slot's paint starts and ends across its picture, from the middle (the nose reaches
-- further; the other way round for a car facing left).
local SLOT_TAIL, SLOT_NOSE = 0.235, 0.32
-- And how far down it reaches from its picture's middle.
local SLOT_FOOT = 0.21

-- The views already worked out, by car and picture shape (a few hundred small entries at most).
local views: { [string]: { fov: number, cam: CFrame, fp: any } } = {}

export type Options = {
	-- The picture's width over its height (the emulator, and a page not laid out yet, can't tell).
	aspect: number?,
	-- How much of the picture the car fills.
	fill: number?,
	-- Nose to the left of the picture (the rival facing you), not the right.
	left: boolean?,
	-- The painted grid slot and its light (big cards), not only the shadow.
	slot: boolean?,
	-- Wheels on the picture's bottom edge (a car on a podium), not in the middle of it.
	foot: boolean?,
	-- How far the ground may reach left and right of the picture's middle, in the page's units (with
	-- slot): a car whose painted slot would run past its card's edge, or under a button, is drawn
	-- smaller, so the slot is never cut off (Kegan's Race menu, 2026-12-28). A third number: how far
	-- down, for words under the car.
	within: { number }?,
}

-- Puts `pic` (a Thumb picture, its Position, AnchorPoint and ZIndex already set) in `parent` on its
-- ground. Returns the frame that holds both: move that, not the picture.
function CarStand.put(pic: ViewportFrame, parent: Instance, opts: Options?): Frame
	local o: Options = opts or {}
	local stand = Instance.new("Frame")
	stand.Name = if pic.Name == "ViewportFrame" then "CarStand" else pic.Name
	stand.BackgroundTransparency = 1
	stand.Size = pic.Size
	stand.Position = pic.Position
	stand.AnchorPoint = pic.AnchorPoint
	stand.ZIndex = pic.ZIndex
	stand.LayoutOrder = pic.LayoutOrder
	stand:SetAttribute("Flat", true)
	local size = pic.Size
	pic.Size = UDim2.fromScale(1, 1)
	pic.Position = UDim2.new()
	pic.AnchorPoint = Vector2.zero
	pic.ZIndex += 1
	local key = if not o.slot then "carshade" elseif o.left then "gridslotr" else "gridslot"
	local ground = Instance.new("ImageLabel")
	ground.Name = "Ground"
	ground.BackgroundTransparency = 1
	ground.AnchorPoint = Vector2.new(0.5, 0.5)
	ground.ScaleType = Enum.ScaleType.Stretch
	ground.ZIndex = stand.ZIndex
	ground.Visible = false
	ground:SetAttribute("Key", `auratex:{key}`)
	local art = AuraTextures[key]
	if art and art.id ~= 0 then
		Pictures.set(ground, "Image", art.id)
	end
	ground.Parent = stand
	pic.Parent = stand

	local hint = o.aspect or 1.5
	local function pose()
		local m = pic:FindFirstChildOfClass("Model")
		if not m then
			return
		end
		local abs = pic.AbsoluteSize
		local aspect = if abs.X > 0 and abs.Y > 0 then abs.X / abs.Y else hint
		-- A car straight from the library stands the same way every time, so its view is worked out
		-- once (it reads every corner of every part, and Paint Rivals alone shows 18 cars).
		local plain = pic:GetAttribute("Plain")
		local key = if plain then `{plain}/{o.left}/{o.foot}/{o.fill}/{math.round(aspect * 50)}` else nil
		local known = if key then views[key] else nil
		local fp
		if known then
			local cam = pic:FindFirstChildOfClass("Camera") or Instance.new("Camera")
			cam.FieldOfView = known.fov
			cam.CFrame = m:GetPivot() * known.cam
			cam.Parent = pic
			pic.CurrentCamera = cam
			fp = known.fp
		else
			fp = Thumb.pose(pic, m, {
				yaw = if o.left then CarStand.YAW else -CarStand.YAW,
				pitch = CarStand.PITCH,
				aspect = aspect,
				fill = o.fill or 0.92,
				middle = not o.foot,
			})
			local cam = pic:FindFirstChildOfClass("Camera")
			if key and fp and cam then
				views[key] = { fov = cam.FieldOfView, cam = m:GetPivot():ToObjectSpace(cam.CFrame), fp = fp }
			end
		end
		if fp then
			ground.Position = UDim2.fromScale((fp.x0 + fp.x1) / 2, (fp.y0 + fp.y1) / 2)
			ground.Size = UDim2.fromScale((fp.x1 - fp.x0) * OVER_W, (fp.y1 - fp.y0) * OVER_H)
			ground.Visible = true
			if o.slot and o.within and size.X.Offset > 0 then
				local mid = (fp.x0 + fp.x1) / 2 - 0.5
				local w = (fp.x1 - fp.x0) * OVER_W
				local tail, nose = SLOT_TAIL, SLOT_NOSE
				if o.left then
					tail, nose = nose, tail
				end
				local l, r = (tail * w - mid) * size.X.Offset, (nose * w + mid) * size.X.Offset
				local k = math.min(1, o.within[1] / math.max(l, 1), o.within[2] / math.max(r, 1))
				if o.within[3] then
					local down = ((fp.y1 - fp.y0) * OVER_H * SLOT_FOOT + (fp.y0 + fp.y1) / 2 - 0.5) * size.Y.Offset
					k = math.min(k, o.within[3] / math.max(down, 1))
				end
				stand.Size = UDim2.fromOffset(size.X.Offset * k, size.Y.Offset * k)
			end
		end
	end
	pose()
	-- The model can reach a phone after the page does (Thumb fills it in, then dresses it).
	pic.ChildAdded:Connect(function(c: Instance)
		if c:IsA("Model") then
			task.defer(pose)
		end
	end)
	-- Posed again for its real shape once it's laid out.
	local shape = hint
	pic:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		local abs = pic.AbsoluteSize
		if abs.X > 0 and abs.Y > 0 and math.abs(abs.X / abs.Y - shape) > 0.02 then
			shape = abs.X / abs.Y
			pose()
		end
	end)
	stand.Parent = parent
	return stand
end

return CarStand
