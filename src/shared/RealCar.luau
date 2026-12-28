--!strict
-- A real car (one of the game's own models, shared/Models/Builder) stood somewhere as scenery: the
-- derby's wrecks, a truck by the road. Its shapes may not have arrived when the place is built, so
-- whatever was drawn there in blocks stays until they have, then goes.
--
-- Nose along +Z, standing on cf (the ground under its middle).

local RealCar = {}

export type Spec = {
	model: string, -- Catalog.MODELS name
	color: Color3, -- its paint
	cf: CFrame,
	scale: number?, -- the size the game's cars are driven at when left out
	rust: Color3?, -- a wreck: its paint rusted toward this, its glass and lamps gone dull
	wheels: boolean?, -- false: stripped of them
	flat: number?, -- pressed down to this much of its height
	name: string?,
}

RealCar.SCALE = 0.8 -- server/Drive.SCALE
local DULL = Color3.fromHex("#2b3238")

local function dress(m: Model, s: Spec)
	local wheels: { [string]: boolean } = {}
	if s.wheels == false then
		local Catalog = require(script.Parent.Models.Catalog) :: any
		for _, list in { (Catalog.WHEELS or {})[s.model] or {}, (Catalog.RIMS or {})[s.model] or {} } do
			for _, i in list do
				wheels[tostring(i)] = true
			end
		end
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			if wheels[d.Name] then
				d:Destroy()
				continue
			end
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			if s.rust then
				if d:GetAttribute("Paint") then
					d.Material = Enum.Material.CorrodedMetal
				elseif d.Material == Enum.Material.Glass or d.Material == Enum.Material.Neon then
					d.Material = Enum.Material.SmoothPlastic
					d.Color = DULL
					d.Transparency = 0
				elseif d.Material == Enum.Material.Metal then
					d.Color = d.Color:Lerp(s.rust, 0.45)
					d.Material = Enum.Material.CorrodedMetal
				else
					d.Color = d.Color:Lerp(DULL, 0.35)
				end
			end
		elseif d:IsA("Light") or d:IsA("ParticleEmitter") or d:IsA("Decal") and s.rust then
			d:Destroy()
		end
	end
end

-- Pressed down: every piece squashed toward the ground along the car's own up.
local function press(m: Model, k: number)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			local r = d.CFrame.Rotation
			local size = d.Size
			local function by(axis: Vector3): number
				local up = math.abs(axis.Y)
				return 1 - (1 - k) * up
			end
			d.Size = Vector3.new(size.X * by(r.XVector), size.Y * by(r.YVector), size.Z * by(r.ZVector))
			local p = d.CFrame.Position
			d.CFrame = CFrame.new(p.X, p.Y * k, p.Z) * r
		end
	end
end

-- The car itself, or nil when the game has no such model.
function RealCar.build(s: Spec): Model?
	local Builder = require(script.Parent.Models.Builder) :: any
	local m = Builder.build(s.model, if s.rust then s.color:Lerp(s.rust, 0.35) else s.color) :: Model?
	if not m then
		return nil
	end
	m:PivotTo(CFrame.identity)
	dress(m, s)
	if s.flat then
		press(m, s.flat)
	end
	m:ScaleTo(s.scale or RealCar.SCALE)
	m:PivotTo(s.cf)
	m.Name = s.name or "Car"
	return m
end

-- Stands it in parent once its shapes are in, taking away the blocks drawn in its place.
-- keep: blocks that stay unseen, as what it's solid with.
function RealCar.stand(parent: Instance, s: Spec, blocks: { Instance }, keep: { BasePart }?)
	task.spawn(function()
		local ok, err = pcall(function()
			local Builder = require(script.Parent.Models.Builder) :: any
			if not Builder.has(s.model) then
				return
			end
			while not Builder.complete(s.model) do
				task.wait(2)
				if not parent:IsDescendantOf(game) and #parent:GetChildren() == 0 then
					return
				end
			end
			local m = RealCar.build(s)
			if not m then
				return
			end
			m.Parent = parent
			for _, b in blocks do
				b:Destroy()
			end
			for _, b in keep or {} do
				b.Transparency = 1
			end
		end)
		if not ok then
			warn("[RealCar] " .. s.model .. ": " .. tostring(err))
		end
	end)
end

return RealCar
