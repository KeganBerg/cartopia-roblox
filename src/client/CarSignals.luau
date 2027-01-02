--!strict
-- Brake lights and turn signals.
--
-- Brake lights: a car's own red lamps (tagged "CarLamp" by shared/Models/Builder) shine bright while it
-- slows down or is held on the brakes at a light: the traffic's (client/CarDetail feels it slowing), the
-- police's, yours (client/CarDrive) and other players' (client/OtherCars). client/CarLamps, which lights
-- the lamps after dark, does the lighting.
--
-- Turn signals: the traffic's blink amber on the side it's about to turn to, from the run up to the corner
-- till it's round, at the outer end of the tail lamp and headlight (Catalog.SIGNALS, measured on each car by
-- tools/models/signals.mjs). Two small pieces a car, made the first time it signals up close.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Models = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Models")
local Catalog = require(Models:WaitForChild("Catalog")) :: any
local CarLamps = require(script.Parent:WaitForChild("CarLamps"))

local CarSignals = {}

local AMBER = Color3.fromHex("#ff9414")
CarSignals.BLINK = 0.36 -- seconds lit, and dark again (about 85 blinks a minute)
local THICK = 0.07 -- studs the lit patch stands off its lamp
local LEAST = 0.13 -- studs: the thinnest it's drawn
local BIG = 0.45 -- a round headlight this wide isn't lit all over: its outer half is
local BIKE = 1.5 -- a lamp this near the middle is a motorbike's
local HARD, EASE = -9, -3 -- studs/s²: slowing harder than this puts the brake lights on, less than that off
local HELD = 25 -- seconds standing still before it counts as parked, brakes off

-- Each car's red lamps, found the first time it brakes.
local reds: { [Model]: { BasePart } } = setmetatable({}, { __mode = "k" }) :: any
local braking: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any

-- Puts a car's brake lights on or off.
function CarSignals.brake(model: Model, on: boolean)
	if (braking[model] or false) == on then
		return
	end
	braking[model] = if on then true else nil :: any
	local list = reds[model]
	if not list then
		list = {}
		for _, p in model:GetDescendants() do
			if p:IsA("BasePart") and p:HasTag("CarLamp") and CarLamps.isTail(p) then
				table.insert(list :: { BasePart }, p)
			end
		end
		reds[model] = list :: { BasePart }
	end
	for _, p in list :: { BasePart } do
		CarLamps.brake(p, on)
	end
end

local PRESS = 0.07 -- seconds of slowing that hard before they come on: a mere touch doesn't flash them
local LINGER = 0.35 -- seconds they stay on at least, unless it's pulling away again

export type Feel = { on: boolean, still: number, t: number }
-- Whether a car going `speed` studs a second and speeding up by `pull` (studs/s², below 0: slowing) has
-- its foot on the brake, from one frame to the next.
function CarSignals.feel(f: Feel, speed: number, pull: number, dt: number): boolean
	if math.abs(speed) < 0.6 then
		f.still += dt
		-- (One just come into sight: its speed isn't known for a frame.)
		f.on = f.still < HELD and (f.on or f.still > PRESS)
	else
		f.still = 0
		if f.on then
			f.t += dt
			if pull > -EASE or (pull > EASE and f.t > LINGER) then
				f.on, f.t = false, 0
			end
		else
			f.t = if pull < HARD then f.t + dt else 0
			if f.t > PRESS then
				f.on, f.t = true, 0
			end
		end
	end
	return f.on
end

-- A car's turn signals: which side (1 its right, -1 its left), for how long, and its lit patches.
type Patch = { part: BasePart, at: CFrame } -- (`at`: from the car's middle on the ground)
export type Blink = { side: number, on: number, lit: boolean, made: { [number]: { Patch } } }

local function patch(model: Model, k: number, at: { number }, side: number, way: number): Patch
	local w, h, round = at[4], at[5], at[6] == 1
	local x = at[1]
	if round and way > 0 and w > BIG then
		x += w / 4
		w, h = w / 2, h / 2
	end
	if x < BIKE then
		w, h = w * 1.7, h * 1.7 -- (a glow over its tiny bulb, which is amber unlit too)
	end
	local p = Instance.new("Part")
	p.Name = "TurnSignal"
	p.Shape = if round then Enum.PartType.Cylinder else Enum.PartType.Block
	p.Size = if round then Vector3.new(THICK, math.max(h, LEAST), math.max(w, LEAST)) * k else Vector3.new(math.max(w, LEAST), math.max(h, LEAST), THICK) * k
	p.Color = AMBER
	p.Material = Enum.Material.Neon
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Transparency = 1
	-- (Cars face +Z, so a car's right is -X.)
	p.Parent = model
	return { part = p, at = CFrame.new(Vector3.new(-side * x, at[2], at[3]) * k) * (if round then CFrame.Angles(0, math.pi / 2, 0) else CFrame.identity) }
end

-- Blinks (side 1 or -1) or stops (0) a car's turn signals. `near`: close enough to see them. `stand`:
-- where its body is drawn (a moving car's pieces drift a little off its pivot: client/CarDetail).
function CarSignals.turn(b: Blink, model: Model, side: number, near: boolean, dt: number, stand: CFrame?)
	if side ~= b.side then
		b.side, b.on = side, 0
	else
		b.on += dt
	end
	local lit = near and side ~= 0 and b.on % (2 * CarSignals.BLINK) < CarSignals.BLINK
	local have = b.made[side]
	if lit and (not have or have[1] ~= nil and have[1].part.Parent ~= model) then
		local id = model:GetAttribute("Build") or model:GetAttribute("Model")
		-- (A city motorbike is its bike drawn without the rider, "bike:<id>".)
		local at = type(id) == "string" and Catalog.SIGNALS[(string.gsub(id, "^bike:", ""))]
		local list = {}
		if at then
			local k = model:GetScale()
			for way, spot in { [-1] = at.back, [1] = at.front } :: { [number]: { number } } do
				table.insert(list, patch(model, k, spot, side, way))
			end
		end
		b.made[side] = list
	end
	if lit then
		local cf = stand or model:GetPivot()
		for _, p in b.made[side] do
			p.part.CFrame = cf * p.at
		end
	end
	if lit == b.lit then
		return
	end
	b.lit = lit
	for s, list in b.made do
		local t = if lit and s == side then 0 else 1
		for _, p in list do
			if p.part.Transparency ~= t then
				p.part.Transparency = t
			end
		end
	end
end

function CarSignals.blink(): Blink
	return { side = 0, on = 0, lit = false, made = {} }
end

-- Everything off, and the patches gone: the player's taken the car.
function CarSignals.off(b: Blink?, model: Model)
	CarSignals.brake(model, false)
	for _, p in model:GetChildren() do
		if p.Name == "TurnSignal" then
			p:Destroy()
		end
	end
	if b then
		b.made, b.side, b.lit = {}, 0, false
	end
end

return CarSignals
