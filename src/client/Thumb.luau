--!strict
-- A little 3D picture of a building or car for shop cards: a ViewportFrame showing the server's
-- copy of the model (ReplicatedStorage.ModelLibrary), seen from the front corner like the web
-- game's thumbnails.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Models = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Models")
local Paint = require(Models:WaitForChild("Paint"))
local Builder = require(Models:WaitForChild("Builder"))
local Mods = require(Models:WaitForChild("Mods"))
local Panels = require(Models:WaitForChild("Panels"))
local Trim = require(Models:WaitForChild("Trim"))
local Skins = require(Models:WaitForChild("Skins"))
local CityTint = require(ReplicatedStorage.Shared:WaitForChild("CityTint"))
local CarShape = require(ReplicatedStorage.Shared:WaitForChild("CarShape")) :: any

local ModelShelf = require(script.Parent.ModelShelf)

local Thumb = {}

-- Whether there's a picture of that model (the landmarks only once the model build has them).
function Thumb.has(kind: "Cars" | "Buildings", id: string): boolean
	return ModelShelf.find(kind, id) ~= nil
end

local stand: (Model, Model, CFrame) -> CFrame

-- The Crew House's round roof is a whole barrel, sunk halfway into the ground. A picture has no
-- ground, so the buried half hung out under the lot: here the roof is just its top half.
local STAVES = 20
local function raiseBarrel(m: Model)
	local barrel: BasePart?, low, lots = nil, math.huge, math.huge
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 0.95 then
			local c, s = d.CFrame, d.Size
			local bottom = c.Y - (math.abs(c.RightVector.Y) * s.X + math.abs(c.UpVector.Y) * s.Y + math.abs(c.LookVector.Y) * s.Z) / 2
			if bottom < low then
				barrel, low, lots = d, bottom, low
			else
				lots = math.min(lots, bottom)
			end
		end
	end
	if not barrel or lots - low < 3 then
		return -- (nothing buried: the model has been redrawn)
	end
	local axis, up = barrel.CFrame.UpVector, Vector3.yAxis
	local side = up:Cross(axis).Unit
	local r = math.max(barrel.Size.X, barrel.Size.Z) / 2
	for i = 1, STAVES do
		local a = (i - 0.5) * math.pi / STAVES
		local out = side * math.cos(a) + up * math.sin(a)
		local along = out:Cross(axis)
		local stave = Instance.new("Part")
		stave.Anchored = true
		stave.Color, stave.Material = barrel.Color, barrel.Material
		stave.Size = Vector3.new(2 * r * math.tan(math.pi / STAVES / 2) + 0.02, 0.3, barrel.Size.Y)
		stave.CFrame = CFrame.fromMatrix(barrel.CFrame.Position + out * (r - 0.15), along, out, axis)
		stave.Parent = m
	end
	barrel:Destroy()
end

-- Puts a copy of the library's model in the picture and points its camera at it.
-- building: its picture stands in the middle of the frame (stand).
local function fill(vp: ViewportFrame, src: Instance, paint: Color3?, theme: any?, building: boolean?): Model
	local m = src:Clone() :: Model
	if paint then
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") and d:GetAttribute("Paint") then
				d.Color = paint
			end
		end
		Paint.coatStock(m)
	end
	CityTint.apply(m, theme)
	if building and src.Name == "crew" then
		raiseBarrel(m)
	end
	m.Parent = vp
	local cf, ext = m:GetBoundingBox()
	local cam = Instance.new("Camera")
	cam.FieldOfView = 30
	local r = ext.Magnitude / 2
	local dir = Vector3.new(1, 0.75, 1.15).Unit
	cam.CFrame = CFrame.lookAt(cf.Position + dir * r * 3.6, cf.Position)
	if building then
		cam.CFrame = stand(src :: Model, m, cam.CFrame)
	end
	cam.Parent = vp
	vp.CurrentCamera = cam
	return m
end

-- The server builds the library after the town's meshes, while players are already in, and it
-- takes a while to reach a phone: a picture asked for before then fills itself in once its model
-- arrives (it stopped after a few minutes, or once the picture is gone).
local function fillLater(vp: ViewportFrame, kind: string, id: string, paint: Color3?, theme: any?, ready: ((Model) -> ())?)
	task.spawn(function()
		local lib = ReplicatedStorage:WaitForChild("ModelLibrary", 600)
		local folder = lib and lib:WaitForChild(kind, 60)
		ModelShelf.want(kind, id)
		local src = folder and folder:WaitForChild(id, 600)
		if not src or not vp.Parent or vp:FindFirstChildOfClass("Model") then
			return
		end
		local m = fill(vp, src, paint, theme, kind == "Buildings")
		if ready then
			ready(m)
		end
	end)
end

-- Where a car's outermost points really are (shared/CarShape), in its own frame: a part's box says
-- nothing of the rounded nose inside it. nil for a car it doesn't know, or one that isn't that
-- shape any more (redrawn since, or wearing parts from the garage).
local function outline(m: Model, cf: CFrame, corners: { Vector3 }): { Vector3 }?
	local shape = CarShape[m.Name]
	if not shape then
		return nil
	end
	local lo: Vector3 = cf:PointToObjectSpace(corners[1])
	local hi: Vector3 = lo
	for _, c in corners do
		local p: Vector3 = cf:PointToObjectSpace(c)
		lo, hi = lo:Min(p), hi:Max(p)
	end
	local size, mid = hi - lo, (lo + hi) / 2
	local k = size.Z / shape[3]
	if math.abs(size.X / shape[1] / k - 1) > 0.03 or math.abs(size.Y / shape[2] / k - 1) > 0.03 then
		return nil
	end
	local out = {}
	for i = 4, #shape, 3 do
		table.insert(out, cf:PointToWorldSpace(mid + Vector3.new(shape[i], shape[i + 1], shape[i + 2]) * k))
	end
	return out
end

-- The corners of every part of a car you can see (its box can hold invisible helpers).
local function seen(m: Model): { Vector3 }
	local corners = {}
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 0.95 then
			local s = d.Size
			for _, sx in { -0.5, 0.5 } do
				for _, sy in { -0.5, 0.5 } do
					for _, sz in { -0.5, 0.5 } do
						table.insert(corners, d.CFrame:PointToWorldSpace(Vector3.new(s.X * sx, s.Y * sy, s.Z * sz)))
					end
				end
			end
		end
	end
	return corners
end

-- Which way to look from there to have those points in the middle of the picture, starting from look.
-- (Aimed from the last look each time: turning the camera moves the picture's edges a little.)
local function aimed(from: Vector3, look: Vector3, points: { Vector3 }): Vector3
	for _ = 1, 3 do
		local at: Vector3 = look
		local r = at:Cross(Vector3.yAxis).Unit
		local u = r:Cross(at).Unit
		local x0, x1, b0, b1 = math.huge, -math.huge, math.huge, -math.huge
		for _, c in points do
			local v = c - from
			local z = v:Dot(at)
			x0, x1 = math.min(x0, v:Dot(r) / z), math.max(x1, v:Dot(r) / z)
			b0, b1 = math.min(b0, v:Dot(u) / z), math.max(b1, v:Dot(u) / z)
		end
		look = (at + r * ((x0 + x1) / 2) + u * ((b0 + b1) / 2)).Unit
	end
	return look
end

-- A building's camera, turned so what you see of it is in the middle of its picture. (Aimed at the
-- middle of its box, a low building with one tall or deep corner stood at the foot of its Shop card:
-- City Hall touched the edge; Kegan, 2026-12-28.) The same side and size as before, stepping back only
-- if it would run off the edge. Worked out once a building: a full Shop draws dozens.
local EDGE = 0.92 -- the most of a square picture it may take
local stood: { [Model]: CFrame } = setmetatable({}, { __mode = "k" }) :: any
function stand(src: Model, m: Model, cam: CFrame): CFrame
	local known = stood[src]
	if known then
		return known
	end
	local points = seen(m)
	if #points == 0 then
		return cam
	end
	local from, look = cam.Position, aimed(cam.Position, cam.LookVector, points)
	local at = CFrame.lookAt(from, from + look, Vector3.yAxis)
	local most = 0
	for _, c in points do
		local v = at:PointToObjectSpace(c)
		most = math.max(most, math.abs(v.X / v.Z), math.abs(v.Y / v.Z))
	end
	local over = most / (math.tan(math.rad(15)) * EDGE)
	if over > 1 then
		local mid = (points[1] - from).Magnitude
		from -= look * mid * (over - 1)
		look = aimed(from, look, points)
		at = CFrame.lookAt(from, from + look, Vector3.yAxis)
	end
	stood[src] = at
	return at
end

-- Turns a car picture's own camera so the car stands in its middle, the same size and from the same
-- side as before: the ready of Thumb.new and Thumb.car, for a car that's the prize on a card.
function Thumb.centre(m: Model)
	local vp = m:FindFirstAncestorOfClass("ViewportFrame")
	local cam = vp and vp:FindFirstChildOfClass("Camera")
	local corners = seen(m)
	if not cam or #corners == 0 then
		return
	end
	local cf = m:GetBoundingBox()
	local from = cam.CFrame.Position
	cam.CFrame = CFrame.lookAt(from, from + aimed(from, cam.CFrame.LookVector, outline(m, cf, corners) or corners), Vector3.yAxis)
end

-- Points a car picture's camera for a scene on a road (the Race menu's cards): low, from the front
-- corner, the car's wheels on the picture's bottom edge and its middle in the middle, as big as
-- fits (fill: share of the picture). yaw: degrees round from straight ahead (+ shows its right
-- side, - its left); aspect: the picture's width over its height.
-- middle: centre the car in the picture both ways (an icon), rather than stand it on the bottom edge.
function Thumb.pose(vp: ViewportFrame, m: Model, o: { yaw: number?, pitch: number?, aspect: number?, fill: number?, middle: boolean? }): { x0: number, x1: number, y0: number, y1: number }?
	local cam = vp:FindFirstChildOfClass("Camera") or Instance.new("Camera")
	cam.FieldOfView = 26
	local cf, ext = m:GetBoundingBox()
	-- (What you can see of it: the model's box can hold invisible helpers that would leave the car
	-- floating above the edge.)
	local corners = seen(m)
	if #corners == 0 then
		return nil
	end
	local yaw = math.rad(o.yaw or 32)
	local pitch = math.rad(o.pitch or 8)
	local dir = cf:VectorToWorldSpace(Vector3.new(math.sin(yaw) * math.cos(pitch), math.sin(pitch), math.cos(yaw) * math.cos(pitch)))
	local aspect = math.max(0.3, o.aspect or 2)
	local fill = o.fill or 0.92
	local tv = math.tan(math.rad(cam.FieldOfView / 2))
	local centre = cf.Position
	if o.middle then
		-- The middle of what you can see (the model's box can hold invisible helpers off to one side).
		local lo, hi = corners[1], corners[1]
		for _, c in corners do
			lo, hi = lo:Min(c), hi:Max(c)
		end
		centre = (lo + hi) / 2
	end
	local f = -dir
	local right = f:Cross(Vector3.yAxis).Unit
	local up = right:Cross(f).Unit
	-- Where the box's corners land (as parts of the half-width and half-height) from that far away.
	local function measure(dist: number): (number, number, number, number)
		local from = centre + dir * dist
		local x0, x1, y0, y1 = math.huge, -math.huge, math.huge, -math.huge
		for _, c in corners do
			local v = c - from
			local z = v:Dot(f)
			x0, x1 = math.min(x0, v:Dot(right) / (z * tv * aspect)), math.max(x1, v:Dot(right) / (z * tv * aspect))
			y0, y1 = math.min(y0, v:Dot(up) / (z * tv)), math.max(y1, v:Dot(up) / (z * tv))
		end
		return x0, x1, y0, y1
	end
	-- Pull back (or in) until the car fills the picture's width, or its height at most.
	local dist = ext.Magnitude * 2.5
	for _ = 1, 5 do
		local x0, x1, y0, y1 = measure(dist)
		dist *= math.max((x1 - x0) / (2 * fill), (y1 - y0) / (2 * fill))
	end
	-- Then, from that spot, tip the camera up until the wheels touch the bottom edge: the car is
	-- still seen from the same low angle, it just stands at the foot of the picture.
	local mx0, mx1, y0, my1 = measure(dist)
	local from = centre + dir * dist
	local look: Vector3
	if o.middle then
		-- Turn the camera so the car's picture sits in the middle both ways.
		local yawBy = math.atan((mx0 + mx1) / 2 * tv * aspect)
		local tiltBy = math.atan((y0 + my1) / 2 * tv)
		look = (f + right * math.tan(yawBy) + up * math.tan(tiltBy)).Unit
		-- Then onto the middle of the car itself, where its real shape's known.
		local real = outline(m, cf, corners)
		if real then
			look = aimed(from, look, real)
		end
	else
		local below = math.atan(-y0 * tv)
		local tilt = math.atan(tv * 0.985) - below
		look = (f * math.cos(tilt) + up * math.sin(tilt)).Unit
	end
	cam.CFrame = CFrame.lookAt(from, from + look, Vector3.yAxis)
	cam.Parent = vp
	vp.CurrentCamera = cam
	-- Where the car meets the ground in the picture (0-1 across and down): the corners of its
	-- lowest parts, for a shadow drawn right under its wheels.
	local lowY, highY = math.huge, -math.huge
	for _, c in corners do
		lowY, highY = math.min(lowY, c.Y), math.max(highY, c.Y)
	end
	local cx, cy, cz = cam.CFrame.RightVector, cam.CFrame.UpVector, cam.CFrame.LookVector
	local fx0, fx1, fy0, fy1 = math.huge, -math.huge, math.huge, -math.huge
	for _, c in corners do
		if c.Y <= lowY + (highY - lowY) * 0.12 then
			local v = c - from
			local z = v:Dot(cz)
			local px = (1 + v:Dot(cx) / (z * tv * aspect)) / 2
			local py = (1 - v:Dot(cy) / (z * tv)) / 2
			fx0, fx1, fy0, fy1 = math.min(fx0, px), math.max(fx1, px), math.min(fy0, py), math.max(fy1, py)
		end
	end
	return { x0 = fx0, x1 = fx1, y0 = fy0, y1 = math.min(fy1, 1) }
end

-- theme: a building's colour theme (cityLook.themeFor), to show it in the colours it wears in town.
-- ready: runs with the model once it's in the picture (at once, or when the library brings it).
function Thumb.new(kind: "Cars" | "Buildings", id: string, size: UDim2, paint: Color3?, theme: any?, ready: ((Model) -> ())?): ViewportFrame
	local vp = Instance.new("ViewportFrame")
	vp.Size = size
	vp.BackgroundTransparency = 1
	vp.Ambient = Color3.fromRGB(170, 175, 185)
	vp.LightColor = Color3.new(1, 1, 1)
	vp.LightDirection = Vector3.new(-1, -2, -1.2)
	-- (Nothing added to the library's model, so it's the same shape in every picture: CarStand.)
	if kind == "Cars" and not ready then
		vp:SetAttribute("Plain", id)
	end
	local src = ModelShelf.find(kind, id)
	if not src then
		fillLater(vp, kind, id, paint, theme, ready)
		return vp
	end
	local m = fill(vp, src, paint, theme, kind == "Buildings")
	if ready then
		ready(m)
	end
	return vp
end

-- A car in a whole paint job (its colour in its finish, and its stripes), its custom paint, the
-- hat it wears, its mods, its trim and its skins.
-- ready: runs with the dressed model once it's in the picture (to pose it, say).
function Thumb.car(id: string, size: UDim2, job: Paint.Job, hat: any?, mods: { string }?, panels: any?, trim: any?, skin: string?, modSkin: any?, ready: ((Model) -> ())?): ViewportFrame
	return Thumb.new("Cars", id, size, nil, nil, function(m)
		Thumb.dress(m, id, job, hat, mods, panels, trim, skin, modSkin)
		if ready then
			ready(m)
		end
	end)
end

-- Puts a whole look on a car model from the library: paint job, custom paint, trim, hat, mods and skins.
function Thumb.dress(m: Model, id: string, job: Paint.Job, hat: any?, mods: { string }?, panels: any?, trim: any?, skin: string?, modSkin: any?)
	local stripes = ModelShelf.find("Stripes", id)
	Paint.apply(m, job, stripes)
	Panels.apply(m, id, panels, job.finish, Builder.build)
	Trim.apply(m, id, trim, job.color)
	Paint.wearHat(m, id, hat, Builder.build)
	Mods.fit(m, id, mods, Builder.build)
	Skins.apply(m, skin, modSkin)
end

-- A copy of a car from the library in a whole look (Thumb.dress), for a 3D scene; nil when the
-- library doesn't have that car.
function Thumb.carModel(id: string, job: Paint.Job, hat: any?, mods: { string }?, skin: string?, modSkin: any?): Model?
	local src = ModelShelf.find("Cars", id)
	if not src then
		return nil
	end
	local m = src:Clone()
	Thumb.dress(m, id, job, hat, mods, nil, nil, skin, modSkin)
	return m
end

-- A hat on its own (Paint.hatName), seen a little from above: empty until its meshes have reached
-- this player (Builder.useLibrary), when `fallback` (its emoji) shows instead.
function Thumb.hat(name: string, size: UDim2, fallback: string): GuiObject
	local m = Builder.build(name)
	if not m or #m:GetChildren() == 0 then
		local t = Instance.new("TextLabel")
		t.Size = size
		t.BackgroundTransparency = 1
		t.Text = fallback
		t.TextScaled = true
		return t
	end
	local vp = Instance.new("ViewportFrame")
	vp.Size = size
	vp.BackgroundTransparency = 1
	vp.Ambient = Color3.fromRGB(170, 175, 185)
	vp.LightColor = Color3.new(1, 1, 1)
	vp.LightDirection = Vector3.new(-1, -2, -1.2)
	m.Parent = vp
	local cf, ext = m:GetBoundingBox()
	local cam = Instance.new("Camera")
	cam.FieldOfView = 30
	cam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(0.6, 0.55, 1).Unit * ext.Magnitude * 2, cf.Position)
	cam.Parent = vp
	vp.CurrentCamera = cam
	return vp
end

return Thumb
