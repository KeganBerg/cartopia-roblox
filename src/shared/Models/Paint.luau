--!strict
-- A car's paint job (the web game's PaintMaterial and stripes): its colour, the finish that colour
-- is drawn in, and racing stripes laid over the body. Used for town cars, the drag strip and the
-- garage's turntable alike, so a paint job looks the same everywhere.

local Catalog = require(script.Parent.Catalog)
local hats = require(script.Parent.Parent.Game.hats) :: any

local Paint = {}

local LIFT = 0.3

-- Gloss paint's clear coat with metal flakes: the MaterialVariant "CarPaint" in MaterialService
-- (src/materials, pictures from tools/paintflake). Its low roughness gives the lacquer's shine and
-- its flakes sparkle in the sun and street lights, so the plain Reflectance drops to a trace (more,
-- on top of Lighting's sky reflections, would wash light colours white). Phones get the softer
-- "lite" flakes under the same name (client/PaintFlake). A variant still missing its pictures
-- (attribute Ready false) isn't used, and the paint stays the plain gloss.
Paint.VARIANT = "CarPaint"
local COAT_REFLECT = 0.03

-- Remembered once it's ready; until then asked again each time, since on a client MaterialService's
-- variants can replicate after the first cars are painted.
local coatReady = false
local function coat(): boolean
	if not coatReady then
		local ok, yes = pcall(function()
			local v = game:GetService("MaterialService"):FindFirstChild(Paint.VARIANT)
			return v ~= nil and v:IsA("MaterialVariant") and v:GetAttribute("Ready") == true
		end)
		coatReady = ok and yes == true
	end
	return coatReady
end

-- Whether gloss paint wears the flake clear coat on this server or client.
function Paint.coated(): boolean
	return coat()
end

-- Copies one painted part's whole finish onto another (panels, mods in the body colour).
function Paint.copyFinish(to: BasePart, from: BasePart)
	to.Material = from.Material
	to.MaterialVariant = from.MaterialVariant
	to.Reflectance = from.Reflectance
end

export type Job = { color: string, finish: string?, stripe: (string | boolean)? }

-- Each finish (data.ts FINISH_LOOK): the colour it leans toward and how far, and the Roblox
-- material closest to its shine.
-- coat: wears the flake clear coat (Paint.VARIANT) where it's ready. Matte, the metals and the
-- Lucky Roll finishes keep their own character.
local FINISH: { [string]: { material: Enum.Material, toward: string?, lift: number, reflect: number, coat: boolean? } } = {
	gloss = { material = Enum.Material.SmoothPlastic, lift = 0, reflect = 0.08, coat = true },
	matte = { material = Enum.Material.Plastic, lift = 0, reflect = 0 },
	chrome = { material = Enum.Material.Foil, toward = "#ffffff", lift = 0.15, reflect = 0.35 },
	gold = { material = Enum.Material.Foil, toward = "#ffc83d", lift = 0.62, reflect = 0.25 },
	diamond = { material = Enum.Material.Glass, toward = "#e6f7ff", lift = 0.6, reflect = 0.3 },
	galaxy = { material = Enum.Material.Glass, toward = "#3b1f8f", lift = 0.6, reflect = 0.2 },
	-- Lucky Roll's rarest finishes (Roblox only): Void near-black with a violet sheen, Cosmic
	-- glowing pink-violet.
	void = { material = Enum.Material.Glass, toward = "#12001f", lift = 0.82, reflect = 0.45 },
	cosmic = { material = Enum.Material.Neon, toward = "#ff4fd8", lift = 0.55, reflect = 0 },
}

-- The colour a paint job shows in its finish.
function Paint.color(color: string, finish: string?): Color3
	local f = FINISH[finish or "gloss"] or FINISH.gloss
	local c = Color3.fromHex(color)
	if f.toward then
		c = c:Lerp(Color3.fromHex(f.toward), f.lift)
	end
	return c
end

-- What a car wears, from its save: no finish is gloss, no stripe is false (data.ts STRIPES).
function Paint.jobOf(car: any): Job
	return { color = car.color, finish = car.finish or "gloss", stripe = car.stripe or false }
end

function Paint.same(a: Job, b: Job): boolean
	return a.color == b.color and (a.finish or "gloss") == (b.finish or "gloss") and (a.stripe or false) == (b.stripe or false)
end

-- A short key for a paint job, to tell when a drawn car needs painting again.
function Paint.key(job: Job): string
	return `{job.color}|{job.finish or "gloss"}|{job.stripe or ""}`
end

-- Paints a car's body. `stripes`: the car's stripe pieces (Builder's "stripe:<car>" model, or the
-- client's ModelLibrary copy, left as it is), copied on when the job has a stripe colour; any old ones go.
function Paint.apply(model: Model, job: Job, stripes: Model?)
	local f = FINISH[job.finish or "gloss"] or FINISH.gloss
	local c = Paint.color(job.color, job.finish)
	local coated = f.coat == true and coat()
	local variant = if coated then Paint.VARIANT else ""
	local reflect = if coated then COAT_REFLECT else f.reflect
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d:GetAttribute("Paint") then
			d.Color = c
			d.Material = f.material
			d.MaterialVariant = variant
			d.Reflectance = reflect
		end
	end
	local old = model:FindFirstChild("Stripes")
	if old then
		old:Destroy()
	end
	local stripe = job.stripe
	if stripes and type(stripe) == "string" then
		local s = stripes:Clone()
		s.Name = "Stripes"
		local at = model:GetPivot()
		for _, d in s:GetDescendants() do
			if d:IsA("BasePart") then
				d.Color = Color3.fromHex(stripe)
				d.Material = Enum.Material.SmoothPlastic
				-- Under the same clear coat as the paint (on a gloss job).
				d.MaterialVariant = variant
				d.Reflectance = if coated then COAT_REFLECT else 0
				-- A touch higher than the web lays them: Roblox's simpler body meshes can bulge
				-- through a stripe lying a hair off the paint.
				d.CFrame = at * CFrame.new(0, LIFT, 0) * d.CFrame
			end
		end
		s.Parent = model
	end
end

-- The model name of a hat in its colours ("hat:cap|#d32f2f,#fafafa", as build.mjs names them), or
-- nil for no hat.
function Paint.hatName(hat: any): string?
	local fit = hats.cleanHat(hat)
	if not fit then
		return nil
	end
	return `hat:{fit.id}|{table.concat(hats.hatPaint(fit), ",")}`
end

-- Puts a hat on a car (CarModel's hatSpot: on the roof, scaled to the car), taking off any it
-- had. `build` makes a model by name (Builder.build); nil `hat` just takes the old one off.
function Paint.wearHat(model: Model, carId: string, hat: any, build: (string) -> Model?)
	local old = model:FindFirstChild("Hat")
	if old then
		old:Destroy()
	end
	local name = Paint.hatName(hat)
	local spot = Catalog.HAT_SPOTS[carId]
	if not name or not spot then
		return
	end
	local h = build(name) or build(`hat:{hats.cleanHat(hat).id}|{table.concat(hats.hatPaint({ id = hats.cleanHat(hat).id }), ",")}`)
	if not h then
		return
	end
	h.Name = "Hat"
	local at = model:GetPivot() * CFrame.new(spot[1], spot[2], spot[3], spot[4], spot[5], spot[6], spot[7])
	local s = spot[8]
	for _, d in h:GetDescendants() do
		if d:IsA("BasePart") then
			local cf = d.CFrame
			d.Size *= s
			d.CFrame = at * (cf - cf.Position + cf.Position * s)
		end
	end
	h.Parent = model
end

return Paint
