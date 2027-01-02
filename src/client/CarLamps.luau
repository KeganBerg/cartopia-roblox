--!strict
-- Cars' lamps at night: the headlight glass and the red tail lamps (tagged "CarLamp" by
-- shared/Models/Builder) of every car that's driving glow after dark: yours, other players' and the
-- traffic. A car that has stood still a while is parked, and its lamps go dark again; one waiting at a
-- red light keeps them on. They keep their own colour, so a headlight colour picked in the garage's
-- Trim tab glows in that colour. Only the material changes, so it costs no extra parts or lights.
-- The tail lamps glow a deeper red, so they can be seen to brighten when the car brakes, day or night
-- (CarLamps.brake, from client/CarSignals).
-- (The light your own car throws on the road is client/Reflections'.)

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local clock = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game"):WaitForChild("clock")) :: any
local ClockShift = require(script.Parent.ClockShift)
local DayNight = require(script.Parent.DayNight)

local CarLamps = {}

CarLamps.EVERY = 0.5 -- seconds between looks
CarLamps.FROM = 0.3 -- how dark it is when drivers switch them on (the street lamps come on about then)
CarLamps.PARKED = 25 -- seconds without moving before a car counts as parked (longer than a red light)
local MOVED = 0.5 -- studs between two looks

local TAIL = Color3.fromHex("#ff1744") -- shared/Models/Builder's TAIL
local DEEP, BRAKE = Color3.fromHex("#a30d22"), Color3.fromHex("#ff2430") -- lit after dark, and braking

-- `plain`: its own colour (a tail lamp); `on`: lit for the dark; `brake`: for the brakes.
type Lamp = { at: Vector3, moved: number, day: Enum.Material?, plain: Color3?, on: boolean, brake: boolean }
-- Every car lamp in the world, and its daytime material while it's lit.
local lamps: { [BasePart]: Lamp } = {}

function CarLamps.isTail(p: BasePart): boolean
	local c = p.Color
	return math.abs(c.R - TAIL.R) + math.abs(c.G - TAIL.G) + math.abs(c.B - TAIL.B) < 0.05 or (lamps[p] ~= nil and lamps[p].plain ~= nil)
end

local function set(p: BasePart, l: Lamp, dark: boolean, brake: boolean)
	if dark == l.on and brake == l.brake then
		return
	end
	l.on, l.brake = dark, brake
	local on = dark or brake
	if l.plain then
		p.Color = if brake then BRAKE elseif dark then DEEP else l.plain
	end
	if on == (l.day ~= nil) then
		return
	end
	if on then
		l.day = p.Material
		p.Material = Enum.Material.Neon
	else
		p.Material = l.day :: Enum.Material
		l.day = nil
	end
end

local wasDark = false
-- One look at every car: `night` 0..1 and the time in seconds.
function CarLamps.step(night: number, now: number)
	local dark = night >= CarLamps.FROM and DayNight.indoor == nil
	if not dark and not wasDark then
		return -- (nothing is lit, so there's nothing to put out)
	end
	wasDark = dark
	for p, l in lamps do
		local at = p.CFrame.Position
		if (at - l.at).Magnitude > MOVED then
			l.at, l.moved = at, now
		end
		set(p, l, dark and now - l.moved < CarLamps.PARKED, l.brake)
	end
end

function CarLamps.add(p: Instance)
	-- (Only cars in the world: a menu's picture of a car isn't out driving.)
	if p:IsA("BasePart") and p:IsDescendantOf(workspace) and not lamps[p] then
		lamps[p] = { at = p.CFrame.Position, moved = -math.huge, plain = if CarLamps.isTail(p) then p.Color else nil, on = false, brake = false }
	end
end

local function remove(p: Instance)
	local l = lamps[p :: BasePart]
	if l then
		set(p :: BasePart, l, false, false)
		lamps[p :: BasePart] = nil
	end
end

-- A tail lamp's brake light, on or off.
function CarLamps.brake(p: BasePart, on: boolean)
	CarLamps.add(p)
	local l = lamps[p]
	if l and l.plain then
		set(p, l, l.on, on)
	end
end

function CarLamps.start()
	CollectionService:GetInstanceAddedSignal("CarLamp"):Connect(CarLamps.add)
	CollectionService:GetInstanceRemovedSignal("CarLamp"):Connect(remove)
	for _, p in CollectionService:GetTagged("CarLamp") do
		CarLamps.add(p)
	end
	task.spawn(function()
		while true do
			CarLamps.step(clock.nightAmount(clock.dayPhase(ClockShift.now())), os.clock())
			task.wait(CarLamps.EVERY)
		end
	end)
end

return CarLamps
