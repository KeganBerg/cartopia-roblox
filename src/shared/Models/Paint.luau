--!strict
-- A car's paint job (the web game's PaintMaterial and stripes): its colour, the finish that colour
-- is drawn in, and racing stripes laid over the body. Used for town cars, the drag strip and the
-- garage's turntable alike, so a paint job looks the same everywhere.

local Catalog = require(script.Parent.Catalog)
local PaintCoat = require(script.Parent.PaintCoat)
local hats = require(script.Parent.Parent.Game.hats) :: any

local Paint = {}

local LIFT = 0.3

-- Gloss paint's clear coat with metal flakes: MaterialVariants in MaterialService (src/materials,
-- pictures and PaintCoat from tools/paintflake), one for each depth of colour. Their pictures draw the
-- lacquer darker than the flakes, so a part's colour is lifted by the same step (`gain`): the car
-- looks its own colour and its flakes are the bright part. Off (PaintCoat.on false, baked by the same
-- tool) the paint stays the plain gloss.
local GLOSS_REFLECT = 0.08

type Coat = { variant: string, upto: number, gain: number }

-- Whether gloss paint wears the flake clear coat on this server or client.
function Paint.coated(): boolean
	return PaintCoat.on
end

-- The variant a colour wears and the colour its part takes with it.
function Paint.coat(c: Color3): (string, Color3)
	local top = math.max(c.R, c.G, c.B)
	local sets: { Coat } = PaintCoat.sets
	local set = sets[#sets]
	for _, s in sets do
		if top <= s.upto then
			set = s
			break
		end
	end
	-- (All three channels by the same step, or a bright yellow would turn lemon.)
	local g = if top > 0 then math.min(set.gain, 1 / top) else 1
	return set.variant, Color3.new(c.R * g, c.G * g, c.B * g)
end

-- The colour a painted part looks (its Color is lifted under the clear coat).
function Paint.look(part: BasePart): Color3
	if part.MaterialVariant ~= "" then
		for _, s: Coat in PaintCoat.sets do
			if s.variant == part.MaterialVariant then
				local c = part.Color
				return Color3.new(c.R / s.gain, c.G / s.gain, c.B / s.gain)
			end
		end
	end
	return part.Color
end

-- Draws a part in gloss paint of this colour, under the clear coat where it's on.
local function gloss(part: BasePart, c: Color3, reflect: number)
	part.Material = Enum.Material.SmoothPlastic
	part.Reflectance = reflect
	if PaintCoat.on then
		part.MaterialVariant, part.Color = Paint.coat(c)
	else
		part.MaterialVariant, part.Color = "", c
	end
end

-- Gives a model just recoloured by hand (stock gloss cars that skip Paint.apply) the clear coat.
function Paint.coatStock(model: Model)
	if not PaintCoat.on then
		return
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d:GetAttribute("Paint") and d.Material == Enum.Material.SmoothPlastic then
			gloss(d, d.Color, GLOSS_REFLECT)
		elseif d:IsA("BasePart") and type(d:GetAttribute("Tone")) == "string" then
			gloss(d, Color3.fromHex(d:GetAttribute("Tone") :: string), GLOSS_REFLECT)
		end
	end
end

-- Copies one painted part's whole finish onto another (panels in the body colour), or the same
-- finish in a colour of its own.
function Paint.copyFinish(to: BasePart, from: BasePart, colour: Color3?)
	to.Material = from.Material
	to.Reflectance = from.Reflectance
	if colour and from.MaterialVariant ~= "" then
		to.MaterialVariant, to.Color = Paint.coat(colour)
	else
		to.MaterialVariant = from.MaterialVariant
		to.Color = colour or from.Color
	end
end

export type Job = { color: string, finish: string?, stripe: (string | boolean)? }

-- Each finish (data.ts FINISH_LOOK): the colour it leans toward and how far, and the Roblox
-- material closest to its shine.
-- coat: wears the flake clear coat where it's on. Matte, the metals and the
-- Lucky Roll finishes keep their own character.
local FINISH: { [string]: { material: Enum.Material, toward: string?, lift: number, reflect: number, coat: boolean? } } = {
	gloss = { material = Enum.Material.SmoothPlastic, lift = 0, reflect = GLOSS_REFLECT, coat = true },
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
	local coated = f.coat == true and PaintCoat.on
	for _, d in model:GetDescendants() do
		-- (Tone: a Sparkplug Customs build's second colour, in the same finish.)
		local tone = d:IsA("BasePart") and d:GetAttribute("Tone")
		if d:IsA("BasePart") and (tone or d:GetAttribute("Paint")) then
			local own = if type(tone) == "string" then Paint.color(tone, job.finish) else c
			if coated then
				gloss(d, own, f.reflect)
			else
				d.Color = own
				d.Material = f.material
				d.MaterialVariant = ""
				d.Reflectance = f.reflect
			end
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
				if coated then
					-- Under the same clear coat as the paint.
					gloss(d, Color3.fromHex(stripe), f.reflect)
				else
					d.Color = Color3.fromHex(stripe)
					d.Material = Enum.Material.SmoothPlastic
					d.MaterialVariant = ""
					d.Reflectance = 0
				end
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
