--!strict
-- Rain on the cars' glass: drops and thin trickles that run over the windshield and the rear window while
-- it rains. Going fast the wind drives them up the windshield; slow or standing they trickle down it. Down
-- the rear window (the one you see, driving) they always run down. Melting snow and the spray off wet roads
-- leave a few, slower. On your own car, and on other players' close by (client/OtherCars calls
-- RainGlass.car). Nothing is ever drawn on the screen itself.
--
-- Each window is three Beams side by side, lying on the glass (shared/WetLook.lanes, from Catalog.PANES,
-- which the model build measures), each with the drawn picture of running drops (tools/auratex/wet.mjs)
-- moving along it at its own pace. Their ends are fixed to the glass itself, so they move with it for
-- nothing: a car's worth is six beams, and no work each frame but the wind.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AuraTextures = require(Shared:WaitForChild("AuraTextures")) :: { [string]: { id: number, grid: number? } }
local Catalog = require(Shared:WaitForChild("Models"):WaitForChild("Catalog")) :: any
local Pictures = require(Shared:WaitForChild("Pictures")) :: any
local WetLook = require(Shared:WaitForChild("WetLook"))
local CarDrive = require(script.Parent:WaitForChild("CarDrive")) :: any
local Detail = require(script.Parent:WaitForChild("Detail")) :: any
local TownWeather = require(script.Parent:WaitForChild("TownWeather")) :: any

local RainGlass = {}

-- (Written by the model build; not in a build from before it.)
local PANES: { [string]: { [string]: { number } } } = Catalog.PANES or {}
local TRIM: { [string]: any } = Catalog.TRIM or {}
local PICTURE = "rainglass"
local TURN = CFrame.Angles(0, math.pi, 0) -- a mesh stands turned half round (shared/Models/Builder)

local OUT = 0.05 -- studs off the glass
local NEAR, NEAR_GAP = 65, 15 -- another player's car this close has them, and this much further keeps them
local MOST, MOST_LOW = 3, 0 -- other cars at once
local UP, DOWN = 34, 22 -- studs a second: from here the wind drives them up the windshield, till here
local TINT = Color3.fromHex("#eef4fa")
-- Each strip's own pace and how many pictures long it is, so no two run alike.
local PACE = { 1, 0.82, 1.17 }
local LONG = { 1, 1.15, 0.9 }

type Strip = { beam: Beam, front: boolean, a: Attachment, b: Attachment, lane: any, n: number, flipped: boolean, speed: number }
type Car = { glass: BasePart, model: Instance, strips: { Strip }, shown: number, amount: number, up: boolean, wind: number, last: number }
local cars: { [string]: Car } = {}

local function vec(v: { number }): Vector3
	return Vector3.new(v[1], v[2], v[3])
end

-- An attachment `at` a spot with its X along `x` and its Y along `y`: a Beam that doesn't face the camera
-- runs along the first and is wide along the second (seen in Studio, 2026-12-29).
local function end_(at: Vector3, x: Vector3, y: Vector3): CFrame
	local right = x.Unit
	return CFrame.fromMatrix(at, right, (y - right * y:Dot(right)).Unit)
end

local function lay(s: Strip)
	local l = s.lane
	local reach0, reach1 = (vec(l.c0) - vec(l.from)).Magnitude, (vec(l.to) - vec(l.c1)).Magnitude
	local b = s.beam
	if s.flipped then
		b.Attachment0, b.Attachment1 = s.b, s.a
		b.CurveSize0, b.CurveSize1 = -reach1, -reach0
		b.Width0, b.Width1 = l.w1, l.w0
	else
		b.Attachment0, b.Attachment1 = s.a, s.b
		b.CurveSize0, b.CurveSize1 = reach0, reach1
		b.Width0, b.Width1 = l.w0, l.w1
	end
end

local function strips(glass: BasePart, id: string, index: number, scale: number): { Strip }
	-- Where the car's own frame is from its glass: the glass stands where the catalog has it.
	local p = Catalog.MODELS[id][index]
	local own = CFrame.new(p[2] * scale, p[3] * scale, p[4] * scale, p[5], p[6], p[7], p[8])
	if glass:IsA("MeshPart") then
		own = own * TURN
	end
	local into = own:Inverse()
	local list: { Strip } = {}
	for _, which in { "front", "back" } do
		local pane = PANES[id][which]
		if pane then
			for n, lane in WetLook.lanes(pane, which, scale, OUT) do
				local across = vec(lane.across)
				local a, b = Instance.new("Attachment"), Instance.new("Attachment")
				a.Name, b.Name = "RainFrom", "RainTo"
				a.CFrame = into * end_(vec(lane.from), vec(lane.c0) - vec(lane.from), across)
				b.CFrame = into * end_(vec(lane.to), vec(lane.to) - vec(lane.c1), across)
				a.Parent, b.Parent = glass, glass
				local beam = Instance.new("Beam")
				beam.Name = "Rain"
				beam.FaceCamera = false
				beam.Segments = 6
				beam.TextureMode = Enum.TextureMode.Stretch
				beam.TextureLength = LONG[n]
				beam.Color = ColorSequence.new(TINT)
				beam.LightInfluence = 1
				beam.LightEmission = 0
				beam.Transparency = NumberSequence.new(1)
				beam.Enabled = false
				Pictures.set(beam, "Texture", AuraTextures[PICTURE].id)
				local s: Strip = { beam = beam, front = which == "front", a = a, b = b, lane = lane, n = n, flipped = false, speed = -1 }
				lay(s)
				beam.Parent = glass
				beam:SetTextureOffset(n * 0.37 + (if s.front then 0 else 0.19))
				table.insert(list, s)
			end
		end
	end
	return list
end

function RainGlass.drop(key: string)
	local c = cars[key]
	if not c then
		return
	end
	cars[key] = nil
	for _, s in c.strips do
		s.beam:Destroy()
		s.a:Destroy()
		s.b:Destroy()
	end
end

local function make(key: string, model: Model, id: string): Car?
	local index = TRIM[id] and TRIM[id].tint and TRIM[id].tint[1]
	local glass = index and model:FindFirstChild(tostring(index))
	if not glass or not glass:IsA("BasePart") or not Catalog.MODELS[id] then
		return nil
	end
	local c: Car = { glass = glass, model = model, strips = strips(glass, id, index, model:GetScale()), shown = 0, amount = 0, up = false, wind = 0, last = os.clock() }
	cars[key] = c
	return c
end

-- Faint where they come on and run off, so no strip shows an end.
local function seen(k: number): NumberSequence
	local t = 1 - 0.85 * k
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.14, t),
		NumberSequenceKeypoint.new(0.86, t),
		NumberSequenceKeypoint.new(1, 1),
	})
end

-- One car this frame: its drawn model, how fast it's going (studs a second) and how far off it is.
function RainGlass.car(key: string, model: Model?, speed: number, dist: number, id: string?)
	local c = cars[key]
	local name = id or (model and model:GetAttribute("Model"))
	local road = TownWeather.road() :: WetLook.Road
	if not model or type(name) ~= "string" or not PANES[name] or dist > NEAR + (if c then NEAR_GAP else 0) then
		RainGlass.drop(key)
		return
	end
	if c and (c.model ~= model or c.glass.Parent ~= model) then
		RainGlass.drop(key)
		c = nil
	end
	if not c then
		local pic = AuraTextures[PICTURE]
		if road.drops <= 0.02 or not pic or pic.id == 0 then
			return
		end
		if key ~= "me" then
			local n = 0
			for other in cars do
				if other ~= "me" then
					n += 1
				end
			end
			if n >= (if Detail.low() then MOST_LOW else MOST) then
				return
			end
		end
		c = make(key, model, name)
		if not c then
			return
		end
	end
	local car = c :: Car
	local now = os.clock()
	local dt = math.min(now - car.last, 0.1)
	car.last = now
	local fast = math.abs(speed)
	car.wind += (fast - car.wind) * math.min(1, dt * 1.5)
	local up = if car.up then car.wind > DOWN else car.wind > UP
	-- (Turning round they fade out and come back running the other way.)
	local turning = up ~= car.up
	local ease = math.min(1, dt * 4)
	car.amount += (road.drops - car.amount) * math.min(1, dt)
	car.shown += ((if turning then 0 else 1) - car.shown) * ease
	if turning and car.shown < 0.06 then
		car.up = up
	end
	for _, s in car.strips do
		if s.front and s.flipped == car.up then
			-- (Laid running up; turned round while the wind's too light for that.)
			s.flipped = not car.up
			lay(s)
		end
		local k = car.amount * (if s.front then car.shown else 1)
		-- In steps nobody can see, so a beam is only written to when it changes.
		k = math.round(k * 25) / 25
		if s.beam:GetAttribute("K") ~= k then
			s.beam:SetAttribute("K", k)
			s.beam.Enabled = k > 0
			s.beam.Transparency = seen(k)
		end
		local pace = if s.front and car.up then 0.25 + 0.011 * car.wind else 0.13 + 0.0012 * car.wind
		pace = math.round(pace * PACE[s.n] * (1 - 0.55 * road.snow) * 20) / 20
		if s.speed ~= pace then
			s.speed = pace
			s.beam.TextureSpeed = pace
		end
	end
	if road.drops <= 0 and car.amount < 0.02 then
		RainGlass.drop(key)
	end
end

function RainGlass.start()
	RunService.Heartbeat:Connect(function()
		if CarDrive.isActive() then
			RainGlass.car("me", CarDrive.drawn(), CarDrive.speed(), 0, CarDrive.engine().model)
		else
			RainGlass.drop("me")
		end
	end)
end

return RainGlass
