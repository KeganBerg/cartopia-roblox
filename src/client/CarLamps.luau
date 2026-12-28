--!strict
-- Cars' lamps at night: the headlight glass and the red tail lamps (tagged "CarLamp" by
-- shared/Models/Builder) of every car that's driving glow after dark: yours, other players' and the
-- traffic. A car that has stood still a while is parked, and its lamps go dark again; one waiting at a
-- red light keeps them on. They keep their own colour, so a headlight colour picked in the garage's
-- Trim tab glows in that colour. Only the material changes, so it costs no extra parts or lights.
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

type Lamp = { at: Vector3, moved: number, day: Enum.Material? }
-- Every car lamp in the world, and its daytime material while it's lit.
local lamps: { [BasePart]: Lamp } = {}

local function set(p: BasePart, l: Lamp, on: boolean)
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
		set(p, l, dark and now - l.moved < CarLamps.PARKED)
	end
end

function CarLamps.add(p: Instance)
	-- (Only cars in the world: a menu's picture of a car isn't out driving.)
	if p:IsA("BasePart") and p:IsDescendantOf(workspace) and not lamps[p] then
		lamps[p] = { at = p.CFrame.Position, moved = -math.huge }
	end
end

local function remove(p: Instance)
	local l = lamps[p :: BasePart]
	if l then
		set(p :: BasePart, l, false)
		lamps[p :: BasePart] = nil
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
