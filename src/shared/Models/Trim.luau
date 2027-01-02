--!strict
-- A car's trim (the web's game/trim.ts, drawn by CarModel's tintGlass, lampOf and handleOf): the
-- window tint, the headlight colour and the door handles. Catalog.TRIM lists each car's glass,
-- headlight and handle parts. And a crew's emblem on its doors (shared/CrewPaint).

local Catalog = require(script.Parent.Catalog)
local trim = require(script.Parent.Parent.Game.trim) :: any
local CrewPaint = require(script.Parent.Parent.CrewPaint) :: any
local Pictures = require(script.Parent.Parent.Pictures) :: any
local CrewEmblems = require(script.Parent.Parent.CrewEmblems) :: any

local Trim = {}

-- Written by the model build (tools/models/build.mjs); empty in a build from before trim.
local TRIM: { [string]: { [string]: { number } } } = (Catalog :: any).TRIM or {}

-- A text key for a car's trim (for caches of built cars).
function Trim.key(t: any): string
	local tidy = trim.tidyTrim(t)
	local crew = CrewPaint.of({ trim = t })
	local badge = if crew then `/{crew.e}` else ""
	if not tidy then
		return badge
	end
	return `{tidy.tint or ""}/{tidy.lights or ""}/{tidy.handles or ""}{badge}`
end

-- The crew's emblem on both front doors, lying on the paint where Catalog.DOORS' badge says: a thin
-- clear plate with the picture on its outside (client/CarDoor takes the door's own with it).
Trim.BADGE = "CrewBadge"
local THICK = 0.05
function Trim.badge(model: Model, carId: string, emblem: string?)
	for _, p in model:GetChildren() do
		if p.Name == Trim.BADGE then
			p:Destroy()
		end
	end
	local doors = (Catalog :: any).DOORS
	local spot = doors and doors[carId] and doors[carId].badge
	local picture = emblem and CrewEmblems.picture(emblem)
	if not spot or not picture then
		return
	end
	local x, y, z, ny, nz, r = table.unpack(spot)
	local pivot = model:GetPivot()
	for _, side in { 1, -1 } do
		local out = Vector3.new(side, -ny, -nz).Unit
		local at = Vector3.new(side * x, y, z) - out * (THICK / 2)
		local p = Instance.new("Part")
		p.Name = Trim.BADGE
		p:SetAttribute("Side", side)
		p.Size = Vector3.new(r * 2, r * 2, THICK)
		p.Transparency = 1
		p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
		p.CastShadow = false
		p.Massless = true
		p.Anchored = true
		p.CFrame = pivot * CFrame.lookAt(at, at + out)
		local d = Instance.new("Decal")
		d.Name = "Emblem"
		d.Face = Enum.NormalId.Front
		-- (Over stripes and skins: those are Textures up to ZIndex 3.)
		d.ZIndex = 5
		Pictures.set(d, "Texture", picture.image)
		-- The previews (tools/emulate) find the image by name.
		d:SetAttribute("Pattern", picture.name)
		d.Parent = p
		p.Parent = model
	end
end

local function each(model: Model, list: { number }?, fn: (BasePart) -> ())
	local l: { number } = list or {}
	for _, i in l do
		local p = model:FindFirstChild(tostring(i))
		if p and p:IsA("BasePart") then
			fn(p)
		end
	end
end

-- Puts a car's trim on a freshly built car (after Paint.apply, before Mods.fit takes parts away).
-- color: the car's paint colour (body-coloured handles take it).
function Trim.apply(model: Model, carId: string, t: any, color: string?)
	local crew = CrewPaint.of({ trim = t })
	if crew then
		Trim.badge(model, carId, crew.e)
	end
	local tidy = trim.tidyTrim(t)
	local parts = TRIM[carId]
	if not tidy or not parts then
		return
	end
	if tidy.tint then
		local d = trim.tintDef(tidy.tint)
		local mirror = d.id == "blue" or d.id == "gold"
		local c = Color3.fromHex(d.color)
		each(model, parts.tint, function(p)
			p.Color = c
			p.Transparency = 1 - d.opacity
			p.Reflectance = if mirror then 0.4 else 0.1
		end)
	end
	if tidy.lights then
		local c = Color3.fromHex(trim.trimDef("lights", tidy.lights).color)
		each(model, parts.lights, function(p)
			p.Color = c
		end)
	end
	if tidy.handles then
		local c = if tidy.handles == "body" and color then Color3.fromHex(color) else Color3.fromHex(trim.trimDef("handles", tidy.handles).color)
		each(model, parts.handles, function(p)
			p.Color = c
			p.Material = Enum.Material.SmoothPlastic
		end)
	end
end

return Trim
