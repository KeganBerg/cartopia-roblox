--!strict
-- Driving feel out in the world. The car is still the hidden avatar in disguise (server/Drive), so
-- it bumps into things, stays on the ground and shows to every other player for free, but while
-- the player drives this takes the wheel from Roblox's walking controls:
--   - speed builds, coasts and brakes like a car (shared/CarFeel) instead of jumping to full
--     speed and stopping dead; S brakes, then backs up;
--   - W/S or the stick's up/down is throttle and brake, A/D or left/right steers, and the car
--     turns round its back wheels (no spinning on the spot);
--   - a chase camera sits behind the car and swings round after it smoothly, widening a little
--     with speed; it falls back as the car pulls away, dips under braking and leans into drifts
--     (shared/SpeedFeel; still with Reduce motion on); right-drag (or a drag on the right of a phone screen) looks round, the wheel
--     zooms;
--   - the body rides on its springs (shared/Suspension): it lies along the hills, rolls on corners,
--     squats pulling away, dips under braking and sinks when it lands, while the wheels stay on the
--     ground, roll with the speed and steer (shared/Models/Wheels) (this player's view only).
-- Shift / BOOST (client/GetIn) raises the top speed; Space / DRIFT, held going fast, drifts
-- (shared/Drift: the tail steps out and the car slides through the corner; client/DriftFx draws the
-- smoke and skid marks).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local CarFeel = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CarFeel")) :: any
local Drift = require(ReplicatedStorage.Shared:WaitForChild("Drift")) :: any
local Ice = require(ReplicatedStorage.Shared:WaitForChild("Ice")) :: any
local Snowcrest = require(ReplicatedStorage.Shared:WaitForChild("Snowcrest")) :: any
local SpeedFeel = require(ReplicatedStorage.Shared:WaitForChild("SpeedFeel"))
local CarSignals = require(script.Parent:WaitForChild("CarSignals"))
local Suspension = require(ReplicatedStorage.Shared:WaitForChild("Suspension"))
local Climb = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Climb"))
local DriverPose = require(ReplicatedStorage.Shared:WaitForChild("DriverPose"))
local Catalog = require(ReplicatedStorage.Shared:WaitForChild("Models"):WaitForChild("Catalog")) :: any
local Wheels = require(ReplicatedStorage.Shared:WaitForChild("Models"):WaitForChild("Wheels"))
local TownCamera = require(script.Parent.TownCamera) :: any
local Motion = require(script.Parent.Motion)
local CarDoor = require(script.Parent.CarDoor) :: any
local HeadTitles = require(ReplicatedStorage.Shared:WaitForChild("HeadTitles")) :: any

local CarDrive = {}

-- Stunt hooks (client/StuntPark sets them while the car is in the hub's stunt park, nil elsewhere):
--   ride(dt, root, humanoid, throttle, steer): true while it's carrying the car itself (round the
--     loop, or through the cliff lab's experiments), and this step's driving is skipped;
--   air(dt, throttle, steer): while airborne, the stick turns the car in the air instead of
--     steering; returns how far to turn it round (radians, this step). The speed is held;
--   ground(dt, throttle, steer, speed): on the ground, any extra turn (drifting), radians;
--   pose(): an extra turn of the drawn body round its middle (flips, the drift's slide);
--   view(dt) (only client/LabRide): the camera's frame while it carries the car (its up and look,
--     under the wheels), so the view turns with a car on a wall or a ceiling. nil: the usual one;
--   at(root) (only client/LabRide): exactly where the root should be drawn. (The physics carries the
--     root a further step on, so a car drawn there would shake against the camera.)
export type Hooks = {
	ride: (dt: number, root: BasePart, humanoid: Humanoid, throttle: number, steer: number) -> boolean,
	air: (dt: number, throttle: number, steer: number) -> number,
	ground: (dt: number, throttle: number, steer: number, speed: number) -> number,
	pose: () -> CFrame?,
	view: ((dt: number) -> CFrame?)?,
	at: ((root: BasePart) -> CFrame?)?,
}
CarDrive.hooks = nil :: Hooks?
-- Held on a race's grid until GO (client/LapRun): no throttle, the car stays put.
CarDrive.held = false
-- Car of the Night's show (client/CarOfTheNight): while held, the car's turned to spinYaw (the
-- turntable turning it), and the camera blends (showBlend 0 to 1) to showCam.
CarDrive.spinYaw = nil :: number?
CarDrive.showCam = nil :: CFrame?
-- Something that carries the car for a while (the leap off the Stone Serpent's temple, client/
-- SerpentDrive): called each physics step with the avatar's root, which it places; false when done.
CarDrive.carry = nil :: ((number, BasePart) -> boolean)?
CarDrive.showBlend = 0
-- The top speed's share while towing (client/BarnFinds sets shared/BarnFinds.TOW_SPEED; 1 otherwise).
CarDrive.speedScale = 1
-- In a demolition derby (client/Derby): the top speed's share as the car's front is hurt (and in
-- the mud wallow), and a pull on the steering from a crumpled front (radians a second, + right).
CarDrive.derbyScale = 1
-- (Coast to Coast, client/CoastRace: an empty tank, and how well the tyres fitted hold the road there; nil: a road's own grip.)
CarDrive.noBoost = false
CarDrive.raceGrip = nil :: number?
CarDrive.pull = 0
-- What the car's driving through, when it isn't air (client/Fathom, under the sea): every car the
-- same top speed and pull while it's set, boost still on top.
CarDrive.medium = nil :: { top: number, accel: number, steady: boolean? }? -- (steady: no drifting)

local player = Players.LocalPlayer

local CAM_DIST = 30 -- studs behind the car
local CAM_HIGH = 10 -- and above its middle
local CAM_SWING = 4 -- how fast the camera swings round behind the car
local pulled: number? = nil -- how far back the camera is while something behind the car holds it in (see renderStep)
local LOOK_AHEAD = 10
local FOV = 70
local MAX_BODY_PARTS = 600
local FLIP = CFrame.Angles(0, math.pi, 0) -- car models face +Z, avatars -Z

local boosting: () -> boolean = function()
	return false
end
local driftHeld: () -> boolean = function()
	return false
end

local active = false
local state = CarFeel.new()
local tune = CarFeel.tune(nil) -- this car's top speed and pull, from its PI (server/GetIn sets it)
local throttleNow = 0 -- the stick or keys' throttle this step, -1..1 (for client/EngineSound)
local drift = Drift.new()
local grip = 1 -- what's under the tyres (shared/Ice)
local yaw = 0 -- the car's heading (radians round Y; 0 faces -Z)

-- Camera.
local camYaw = 0
local camY: number? = nil
local fov = FOV
local feelCam = SpeedFeel.new()
local zoom = 1
local orbit = 0 -- extra look-round angle from a drag
local orbitHeld = false
local orbitLetGo = 0
local orbitTouch: InputObject? = nil

-- What this player's head titles hang on while driving (shared/HeadTitles), moved to the root's
-- pose in the same render step as the drawn car and the camera, so the titles can't shake.
local titleMount: BasePart? = nil
local mountChar: Model? = nil

local function dropMount()
	local m, character = titleMount, mountChar
	titleMount, mountChar = nil, nil
	if m then
		if character then
			HeadTitles.setMount(character, nil)
		end
		m:Destroy()
	end
end

local function makeMount(character: Model, root: BasePart)
	dropMount()
	local m = Instance.new("Part")
	m.Name = "TitleMount"
	m.Size = Vector3.new(0.2, 0.2, 0.2)
	m.Transparency = 1
	m.Anchored = true
	m.CanCollide, m.CanQuery, m.CanTouch, m.CastShadow = false, false, false, false
	m.CFrame = root.CFrame
	m.Parent = workspace
	titleMount, mountChar = m, character
	HeadTitles.setMount(character, m)
end

-- The driver at the wheel (server/Driver seats them; shared/DriverPose): what they're moved from as they
-- drive, the car's middle from the root, and each of their drawn parts: the body part it is or hangs
-- from, and where it hangs.
type Seated = { rig: DriverPose.Rig, cab: DriverPose.Cabin, scale: number, lean: number, from: CFrame, model: Model, tall: number, parts: { [number]: { on: string, off: CFrame? } } }

-- The leaning body: a local copy of the car moved each frame, the real one hidden.
type Body = { car: Model, copy: Model, parts: { BasePart }, rel: { CFrame }, hidden: { Instance }, switched: { Instance }, pivot: Vector3, added: RBXScriptConnection, wheels: Wheels.Rig?, sway: Suspension.State, seat: { [number]: boolean }?, driver: Seated? }
local body: Body? = nil
-- The next copy, put up unseen over the one that's showing (or the car itself) till it's drawn: Roblox takes up
-- to a third of a second over new parts, and the car would blink out for that long (filmed in Studio 2026-12-29).
local coming: { body: Body, since: number }? = nil
local DRAWN = 0.4
CarDrive.DRAWN = DRAWN
local UNSEEN = 0.985
-- The car just got in, still standing where it was (client/GetIn): the only one to be seen till the driver's own
-- copy is drawn, when it goes (`over`) in the same frame.
local over: (() -> ())? = nil
local instead: Model? = nil -- and the car itself
local begun = 0 -- when this drive began
local boarded = false -- the car has rocked as they sat down in it
-- When the driver's pieces last came, if they came after the car's own (server/Driver seats them once their look
-- has loaded), and since when they've been waiting unseen in the copy.
local late: number? = nil
local seating: number? = nil
-- Set when more of the car arrives after the copy was made (streaming): the copy is made again.
local stale = false
-- How hard the car is being pulled round its bend, studs a second squared, positive to the right (the
-- way it's going, not its nose: a slide pulls too).
local side = 0
local travelled = 0 -- the way it was going last step (radians)
-- What the wheels' ground rays skip: this player and the drawn car.
local groundRay = RaycastParams.new()
-- Getting in: how far into the seat the driver is (0 to 1; nil once sat, or with no door to come in by).
local sitting: number? = nil
local SIT = 0.36 -- seconds
local climbing: Climb.Side? = nil -- they get in and out over its side (shared/Climb)
local leavingFor: number? = nil -- since when they've been climbing out (seconds)
groundRay.FilterType = Enum.RaycastFilterType.Exclude
groundRay.RespectCanCollide = true
-- Stunts (hooks set): carried round the loop, or flying off a ramp. The camera then follows the
-- way the car flies, not its spinning nose, and doesn't pull in on the loop's own legs and beam.
local carried, flying = false, false
-- Crashes (client/Crashes): a hit's change of speed waiting for the next physics step, the sideways
-- part of past hits still pushing the car aside (dying away), a step out of whatever it ran into,
-- and the camera's shake.
local hitX, hitZ = 0, 0
local kickX, kickZ = 0, 0
local stepX, stepZ = 0, 0
local shaking = 0

local quietControls: (any) -> ()

local function parts(): (Model?, Humanoid?, BasePart?, Model?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local car = character and character:FindFirstChild("Car") :: Model?
	return character, humanoid, root, car
end

local function shouldDrive(): boolean
	if player:GetAttribute("Driving") ~= true or not TownCamera.isWalking() or TownCamera.isPaused() then
		return false
	end
	local _, humanoid, root, car = parts()
	return humanoid ~= nil and root ~= nil and car ~= nil and humanoid.Health > 0
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function headingOf(cf: CFrame): number
	local look = flat(cf.LookVector)
	if look.Magnitude < 1e-3 then
		return 0
	end
	look = look.Unit
	return math.atan2(-look.X, -look.Z)
end

local function forwardOf(a: number): Vector3
	return Vector3.new(-math.sin(a), 0, -math.cos(a))
end

local function wrap(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end

-- Everything of the real car that draws, hidden while the copy is shown. A part's own
-- LocalTransparencyModifier doesn't hide the Textures/Decals on it (skins, paint patterns), and
-- its GUIs and effects draw on regardless: left showing, they drew a second, unturned car inside
-- the copy as soon as it flipped or tilted (Kegan, 2026-12-11).
local function seen(d: Instance): boolean
	return d:IsA("BasePart") or d:IsA("Decal")
end
local function switchable(d: Instance): boolean
	return d:IsA("LayerCollector") or d:IsA("ParticleEmitter") or d:IsA("Beam") or d:IsA("Trail") or d:IsA("Highlight")
		or d:IsA("Fire") or d:IsA("Smoke") or d:IsA("Sparkles")
end

-- Roblox's own camera scripts set every character part's LocalTransparencyModifier back to 0
-- whenever anything is added to the character, so the real car is hidden again every frame.
local function keepHidden()
	if not body then
		return
	end
	for _, d in body.hidden do
		if (d :: any).LocalTransparencyModifier ~= 1 then
			(d :: any).LocalTransparencyModifier = 1
		end
	end
end

-- Getting out of `going`: it's put away unseen whatever gets here first, the server's word, their move or the car's.
-- (It was seen for a moment round the player standing beside it: Studio, 2027-01-02.)
local going: Model? = nil
local lastHere: CFrame? = nil
local cars: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any

local function dropBody()
	if not body then
		return
	end
	local stays = body.car ~= going and body.car.Parent == player.Character
	for _, d in if stays then body.hidden else {} do
		(d :: any).LocalTransparencyModifier = 0
	end
	for _, d in body.switched do
		if d.Parent then
			(d :: any).Enabled = true
		end
	end
	body.added:Disconnect()
	body.copy:Destroy()
	body = nil
end

-- Shows a copy, or puts it out of sight but still drawn. (Its windows go down inside the doors for that:
-- exactly on the ones showing, the two flicker.)
function CarDrive.show(copy: Model, on: boolean)
	for _, d in copy:GetDescendants() do
		if seen(d) then
			(d :: any).LocalTransparencyModifier = if on then 0 else UNSEEN
		elseif switchable(d) then
			if not on and (d :: any).Enabled then
				d:SetAttribute("Coming", true);
				(d :: any).Enabled = false
			elseif on and d:GetAttribute("Coming") then
				(d :: any).Enabled = true
			end
		end
	end
end

-- (`model`: the car that stands there till then.)
function CarDrive.over(gone: () -> (), model: Model?): () -> ()
	instead = model
	local function go()
		if over ~= go then
			return
		end
		over, instead = nil, nil
		gone()
		-- (No copy of the real one was to be had: it's shown itself.)
		local character = player.Character
		local real = character and character:FindFirstChild("Car")
		for _, d in if real and not body then real:GetDescendants() else {} do
			if seen(d) then
				(d :: any).LocalTransparencyModifier = 0
			end
		end
	end
	over = go
	return go
end

-- Their screen's asked the server to let them out.
function CarDrive.going()
	local character = player.Character
	local real = character and character:FindFirstChild("Car")
	going = if real and real:IsA("Model") then real else nil
end

-- Whether `car` is, or was, the one welded round this player.
function CarDrive.mine(car: Instance): boolean
	return cars[car] == true
end

-- The one they've just got in is still to be drawn (what stood there is what's to be seen), or they're still
-- on their way into its seat.
function CarDrive.waiting(): boolean
	return sitting ~= nil or (body == nil and (over ~= nil or coming ~= nil))
end

-- (It isn't got in after all.)
function CarDrive.stay()
	over = nil
end

local function dropComing()
	if coming then
		coming.body.added:Disconnect()
		coming.body.copy:Destroy()
		coming = nil
	end
end

local sat = false -- this time in the car, the driver has come in through its door
local bodyTried = -math.huge -- when the copy was last built, or tried

-- The copy's driver, ready to move (nil: nobody drawn at the wheel).
local function seated(copy: Model, car: Model, copies: { BasePart }, rel: { CFrame }, pivot: Vector3): Seated?
	local driver = copy:FindFirstChild("Driver")
	local cab = (Catalog.CABINS or {})[car:GetAttribute("Model")]
	local lean = driver and driver:GetAttribute("Lean")
	if not (driver and driver:IsA("Model") and cab and type(lean) == "number" and DriverPose.isRig(driver)) then
		return nil
	end
	local parts = {}
	local at: { [Instance]: number } = {}
	for i, p in copies do
		at[p] = i
	end
	for i, p in copies do
		if p.Parent == driver then
			parts[i] = { on = p.Name }
		elseif p:IsDescendantOf(driver) then
			-- A hat, hair, a bag: carried by what it's on (or left where it is).
			local on = DriverPose.mount(driver, p)
			local n = on and at[on]
			if on and n then
				parts[i] = { on = on.Name, off = rel[n]:ToObjectSpace(rel[i]) }
			end
		end
	end
	-- (Where the car stands is worked out from the root: its own pivot stays where it was made as it's
	-- driven off, and they'd be drawn up through the roof.)
	return { rig = DriverPose.measure(driver), cab = cab, scale = car:GetScale(), lean = lean, from = CFrame.new(pivot) * FLIP, model = driver, tall = Climb.tall(driver, player.Character), parts = parts }
end

-- The ground under each wheel (below), and a car's springs come to rest on it before it's first seen: they start out
-- on the flat, and it stood too high over its wheels for a moment.
local feel: (at: CFrame, wheels: { Suspension.Wheel }) -> { number? }
-- (`shown`: the car it's taking over from, as it stands: it starts out lying just as that does.)
local function settle(sway: Suspension.State, at: CFrame, shown: CFrame?)
	local ground: { number? }? = nil
	if shown and shown.UpVector.Y > 0.7 then
		local own = {}
		for i, w in sway.wheels do
			local p, up = at * Vector3.new(w.x, 0, w.z), shown.UpVector
			own[i] = shown.Y - ((p.X - shown.X) * up.X + (p.Z - shown.Z) * up.Z) / up.Y - at.Y
		end
		ground = own
	elseif at.UpVector.Y > 0.99 then
		ground = feel(at, sway.wheels)
	end
	-- (On it already, or a wheel over a dip would hang there.)
	for i in sway.wheels do
		sway.high[i] = (ground and ground[i]) or 0
	end
	Suspension.rest(sway)
	for _ = 1, 90 do
		Suspension.step(sway, 1 / 60, { ahead = 0, side = 0, y = at.Y, speed = 0 }, ground)
	end
end

-- How a car left standing at `cf` (upright, its nose along +Z) lies on the ground there, as it would with
-- somebody at the wheel. (Parked bolt upright on a hillside, it tipped over as they got in: Studio, 2026-12-29.)
function CarDrive.lie(model: Model, cf: CFrame): CFrame
	local rig = Wheels.rig(model, model:GetAttribute("Model") :: string?)
	if not rig or cf.UpVector.Y < 0.99 then
		return cf
	end
	local sway = Suspension.new(Wheels.spots(rig))
	local was = groundRay.FilterDescendantsInstances
	groundRay.FilterDescendantsInstances = { player.Character :: any, model, if body then body.copy else model }
	settle(sway, cf * FLIP)
	groundRay.FilterDescendantsInstances = was
	return cf * FLIP * Suspension.ground(sway) * FLIP
end

-- Got in by the door: the driver comes in through it once they're here, and it's shut after them.
local function takeSeat(made: Body)
	-- (Or over its side, a car without one: only just got in where it stood, not called for or won.)
	local climb = Climb.of(made.car:GetAttribute("Model"))
	if climb and not CarDoor.isOpen() and CarDoor.has(made.car:GetAttribute("Model")) then
		climb = nil -- (A glass dome that isn't open: not through the glass.)
	end
	if not CarDoor.isOpen() and not (climb and over) then
		return
	end
	local driver = made.copy:FindFirstChild("Driver")
	if not driver then
		-- (Their driver's not here yet: driven off already, it doesn't hang open down the road.)
		sat = true
		CarDoor.shut(if math.abs(state.speed) > 2 then 0 else 1.2)
		return
	end
	local seat: { [number]: boolean } = {}
	for i, p in made.parts do
		if p:IsDescendantOf(driver) then
			seat[i] = true
		end
	end
	made.seat = seat
	if sitting == nil and not sat then
		sitting, sat = 0, true
		climbing = if made.driver then climb else nil
		CarDoor.shut(if climbing then Climb.IN * 0.95 else SIT * 0.8)
	end
end

-- Shows a copy in place of the one before it, or of the car itself.
local function install(made: Body)
	local copy = made.copy
	CarDrive.show(copy, true)
	local first = body == nil
	dropBody()
	for _, d in made.car:GetDescendants() do
		if seen(d) then
			(d :: any).LocalTransparencyModifier = 1
			table.insert(made.hidden, d)
		elseif switchable(d) and (d :: any).Enabled then
			(d :: any).Enabled = false
			table.insert(made.switched, d)
		end
	end
	body = made
	seating = nil
	CarDoor.ride(copy, made.car:GetAttribute("Model"))
	takeSeat(made)
	local root = select(3, parts())
	if first and root and not carried then
		settle(made.sway, root.CFrame * CFrame.new(made.pivot), if over and instead and instead.Parent then instead:GetPivot() else nil)
	end
	-- (Climbing in, it's when they drop into the seat: below.)
	if not boarded and math.abs(state.speed) < 3 and not (sitting and climbing) then
		boarded = true
		Suspension.board(made.sway)
	end
	groundRay.FilterDescendantsInstances = { player.Character :: any, copy }
	if over then
		over()
	end
end

-- Puts just the driver in the copy that's showing, unseen till they're drawn. (The whole car made again for them,
-- its wheels broke up for a moment: Studio, 2026-12-29.)
local function addDriver(root: BasePart, made: Body)
	local real = made.car:FindFirstChild("Driver")
	if not real then
		return
	end
	local originals: { BasePart } = {}
	for _, d in real:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(originals, d)
			d:SetAttribute("CarDriveI", #originals)
		end
	end
	local copy = real:Clone()
	for _, d in copy:GetDescendants() do
		if d:IsA("WeldConstraint") or d:IsA("JointInstance") or d:IsA("Sound") or d:IsA("Light") or d:IsA("LuaSourceContainer") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			local i = d:GetAttribute("CarDriveI")
			local orig = if type(i) == "number" then originals[i] else nil
			if orig then
				d.Anchored = true
				d.CanCollide, d.CanQuery, d.CanTouch = false, false, false
				table.insert(made.parts, d)
				table.insert(made.rel, root.CFrame:ToObjectSpace(orig.CFrame))
			end
		end
	end
	-- (The real one's there to be seen till this one's drawn.)
	CarDrive.show(copy :: Model, false)
	copy.Parent = made.copy
	made.driver = seated(made.copy, made.car, made.parts, made.rel, made.pivot)
	seating = os.clock()
end

local function makeBody(root: BasePart, humanoid: Humanoid, car: Model)
	bodyTried = os.clock()
	-- (The same car drawn again as more of it arrives: it goes on rocking.)
	local was = if body and body.car == car then body.sway else nil
	if body and body.car ~= car then
		dropBody()
	end
	dropComing()
	local originals: { BasePart } = {}
	for _, d in car:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(originals, d)
		end
	end
	if #originals == 0 or #originals > MAX_BODY_PARTS then
		return
	end
	-- Each original is tagged with its number so its copy can be found in the clone.
	for i, p in originals do
		p:SetAttribute("CarDriveI", i)
	end
	-- (Its smoke and lights are off while a copy stands in for it: the next copy is made with them on.)
	local off = if body then body.switched else {}
	for _, d in off do
		(d :: any).Enabled = true
	end
	local ok, copy = pcall(function()
		return car:Clone()
	end)
	for _, d in off do
		(d :: any).Enabled = false
	end
	if not ok or not copy then
		return
	end
	local copies: { BasePart } = {}
	local rel: { CFrame } = {}
	for _, d in copy:GetDescendants() do
		if d:IsA("WeldConstraint") or d:IsA("JointInstance") or d:IsA("Sound") or d:IsA("Light") or d:IsA("Script") or d:IsA("LocalScript") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			local i = d:GetAttribute("CarDriveI")
			local orig = if type(i) == "number" then originals[i] else nil
			if orig then
				d.Anchored = true
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
				table.insert(copies, d)
				table.insert(rel, root.CFrame:ToObjectSpace(orig.CFrame))
			end
		end
	end
	if #copies ~= #originals then
		copy:Destroy()
		return
	end
	copy.Name = "DrivenCar"
	copy.Parent = workspace
	-- The copy's wheels, measured from the root turned round (the car faces the avatar's -Z).
	local rig = Wheels.rig(copy, car:GetAttribute("Model") :: string?, root.CFrame * FLIP, copies)
	if rig then
		-- Its body stays crisp (client/MotionBlur): only its spinning wheels blur.
		rig.own = true
	end
	local pivot = Vector3.new(0, -(root.Size.Y / 2 + humanoid.HipHeight), 0)
	local made: Body = {
		car = car,
		copy = copy,
		parts = copies,
		rel = rel,
		hidden = {},
		switched = {},
		pivot = pivot,
		added = car.DescendantAdded:Connect(function(d: Instance)
			local driver = car:FindFirstChild("Driver")
			if driver and (d == driver or d:IsDescendantOf(driver)) then
				late = os.clock()
			elseif seen(d) or switchable(d) then
				stale = true
			end
		end),
		wheels = rig,
		sway = if was then was else Suspension.new(if rig then Wheels.spots(rig) else nil),
		driver = seated(copy, car, copies, rel, pivot),
	}
	stale, late = false, nil
	if CarDoor.isOpen() and not over and not body then
		-- (Nothing else is there of it but its door's pieces, open, and the real one would show it shut.)
		install(made)
	else
		CarDrive.show(copy, false)
		coming = { body = made, since = os.clock() }
	end
end

-- Roblox's controls still read the keys and the phone stick (CarDrive reads them back with
-- GetMoveVector), but while driving they don't walk the avatar themselves: their camera-relative
-- move (forward + right = off to the side) would pull the car sideways in a turn.
local quieted: any = nil
local quietedMove: any = nil
quietControls = function(controls: any)
	if controls == quieted then
		return
	end
	if quieted then
		quieted.moveFunction = quietedMove
	end
	quieted, quietedMove = nil, nil
	if controls and controls.moveFunction then
		quieted, quietedMove = controls, controls.moveFunction
		controls.moveFunction = function() end
	end
end

local function begin()
	local _, humanoid, root, car = parts()
	if not (humanoid and root and car) then
		return
	end
	active = true
	going, lastHere = nil, nil
	cars[car] = true
	humanoid.AutoRotate = false
	yaw = headingOf(root.CFrame)
	state = CarFeel.new()
	tune = CarFeel.tune(car:GetAttribute("PI") :: number?)
	drift = Drift.new()
	side, travelled = 0, yaw
	-- (Got in standing, it stands: how fast you'd walked up to it isn't the car's.)
	state.speed = if over then 0 else flat(root.AssemblyLinearVelocity):Dot(forwardOf(yaw))
	camYaw = yaw
	camY = nil
	orbit = 0
	zoom = 1
	feelCam = SpeedFeel.new()
	fov = workspace.CurrentCamera.FieldOfView
	sat, sitting, boarded, begun = false, nil, false, os.clock()
	climbing, leavingFor = nil, nil
	pcall(makeBody, root, humanoid, car)
	local character = player.Character
	if character then
		pcall(makeMount, character, root)
	end
end

-- The car as it's drawn for its driver, if it is (client/GetIn opens its door before getting out).
-- Has them climb out over its side, if that's how one gets out of this car: how long that takes (0: it has a door).
function CarDrive.climbOut(): number
	local climb = body and body.driver and Climb.of(body.car:GetAttribute("Model"))
	if not climb or (CarDoor.has((body :: Body).car:GetAttribute("Model")) and not CarDoor.isOpen()) then
		return 0
	end
	climbing, sitting, leavingFor = climb, nil, 0
	return Climb.OUT
end

-- (They stay in it after all.)
function CarDrive.stayIn()
	climbing, leavingFor = nil, nil
	local real = going
	going = nil
	for _, d in if real and real.Parent and not body then real:GetDescendants() else {} do
		if seen(d) then
			(d :: any).LocalTransparencyModifier = 0
		end
	end
end

function CarDrive.drawn(): Model?
	return if body then body.copy else nil
end

local function finish()
	active = false
	hitX, hitZ, kickX, kickZ, stepX, stepZ, shaking = 0, 0, 0, 0, 0, 0, 0
	carried, flying = false, false
	quietControls(nil)
	dropComing()
	dropBody()
	if over then
		over()
	end
	dropMount()
	orbitTouch = nil
	orbitHeld = false
	if UserInputService.MouseBehavior == Enum.MouseBehavior.LockCurrentPosition then
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	end
	local _, humanoid = parts()
	if humanoid then
		humanoid.AutoRotate = true
		humanoid:Move(Vector3.zero)
	end
	-- Back on foot (or the town view, or another screen has the camera): hand the camera back.
	TownCamera.follow()
end

-- Before each physics step: the car's speed and heading, handed to the avatar. Runs after
-- Roblox's controls have moved the avatar this frame, so this move is the one that counts.
local function physicsStep(dt: number)
	local on = shouldDrive()
	if on ~= active then
		if on then
			begin()
		else
			finish()
		end
	end
	if not active then
		return
	end
	local _, humanoid, root, car = parts()
	if not (humanoid and root) then
		return
	end
	-- (Its driver comes a moment after the car itself, server/Driver: the copy still waiting is made again with them in
	-- it. Made again once it's shown, the seat was empty for that long and the wheels broke up: Studio, 2026-12-29.)
	if coming and (stale or late) and car and coming.body.car == car and os.clock() - begun < 1 then
		pcall(makeBody, root, humanoid, car)
	end
	local wait = if over then math.abs(state.speed) < 2 else body ~= nil or not CarDoor.isOpen()
	local drawn = coming ~= nil and os.clock() - coming.since > DRAWN
	if over and coming and drawn and not coming.body.copy:FindFirstChild("Driver") and (Catalog.CABINS or {})[coming.body.car:GetAttribute("Model")] then
		-- (Their driver's still to come: you're still standing by the car till then.)
		drawn = os.clock() - begun > 1
	end
	if coming and (coming.body.car ~= car or drawn or not wait) then
		local next = coming.body
		if next.car ~= car then
			dropComing()
		else
			coming = nil
			install(next)
		end
	end
	if body and body.car == car and not coming and not stale then
		if late and os.clock() - late > 0.05 then
			late = nil
			if body.copy:FindFirstChild("Driver") then
				stale = true -- (Someone new at the wheel.)
			else
				pcall(addDriver, root, body)
			end
		elseif seating and os.clock() - seating > DRAWN then
			seating = nil
			local driver = body.copy:FindFirstChild("Driver")
			if driver then
				local real = body.car:FindFirstChild("Driver")
				for _, d in if real then real:GetDescendants() else {} do
					if seen(d) then
						(d :: any).LocalTransparencyModifier = 1
						table.insert(body.hidden, d)
					end
				end
				CarDrive.show(driver :: Model, true)
			end
		end
	end
	-- (No copy yet: the car's pieces hadn't reached this player when they got in, so it's tried
	-- again until they have. Without it the car drives with no lean and its wheels don't turn.)
	-- (At once to begin with: its door hangs open waiting for it, and gives up after 1.5 s.)
	local retry = body == nil and (os.clock() - begun < 3 or os.clock() - bodyTried > 2)
	if car and not coming and ((body and body.car ~= car) or stale or retry) then
		stale = false
		tune = CarFeel.tune(car:GetAttribute("PI") :: number?)
		pcall(makeBody, root, humanoid, car)
	end
	local controls = TownCamera.controls()
	quietControls(controls)
	local move: Vector3 = if controls then controls:GetMoveVector() else Vector3.zero
	if UserInputService:GetFocusedTextBox() then
		move = Vector3.zero
	end
	if CarDrive.held then
		move = Vector3.zero
		state.speed = 0
	end
	local hooks = CarDrive.hooks
	carried, flying = false, false
	local carry = CarDrive.carry
	if carry then
		if carry(dt, root) then
			carried = true
			state.speed = 0
			humanoid:Move(Vector3.zero, false)
			return
		end
		CarDrive.carry = nil
	end
	if hooks and hooks.ride(dt, root, humanoid, -move.Z, move.X) then
		carried = true
		throttleNow = -move.Z
		humanoid:Move(Vector3.zero, false)
		return
	end
	if hooks and humanoid.FloorMaterial == Enum.Material.Air then
		flying = true
		-- In the air: the speed and the way the car flies are held (the physics' own), and the
		-- stick spins it round.
		drift = Drift.new()
		yaw = wrap(yaw + hooks.air(dt, -move.Z, move.X))
		root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, yaw, 0)
		root.AssemblyAngularVelocity = Vector3.zero
		local f = flat(root.AssemblyLinearVelocity)
		humanoid.WalkSpeed = f.Magnitude
		humanoid:Move(if f.Magnitude > 0.5 then f.Unit else Vector3.zero, false)
		return
	end
	local actual = flat(root.AssemblyLinearVelocity):Dot(forwardOf(Drift.travel(drift, yaw)))
	CarFeel.blocked(state, actual)
	throttleNow = -move.Z
	-- (Towing a barn find, client/BarnFinds: a lower top speed and no boost.)
	local scale = CarDrive.speedScale * CarDrive.derbyScale
	local slow = scale < 1
	-- (On Snowcrest Peaks' ice, and all the way out of the glacier, server/Vale: less pull, brakes and bite, longer slides, shared/Ice.)
	local out = player:GetAttribute("ValeRun") ~= nil
	local want = if (out or player:GetAttribute("InSnowcrest") == true) and humanoid.FloorMaterial ~= Enum.Material.Air then (if out then Ice.ICE else Snowcrest.grip(root.Position.X, root.Position.Z)) else CarDrive.raceGrip or 1
	grip += (want - grip) * (1 - math.exp(-Ice.EASE * dt))
	if want == 1 and grip > 0.985 then
		grip = 1
	end
	local now: any = CarDrive.medium or (if slow then { top = tune.top * scale, accel = tune.accel } else tune)
	if grip < 1 then
		now = { top = now.top, accel = now.accel * Ice.pull(grip), brake = Ice.brake(grip), turn = Ice.turn(grip) }
	end
	state = CarFeel.step(state, dt, -move.Z, move.X, boosting() and not slow, now)
	if CarDrive.held then
		state.speed = 0
	end
	local before = yaw
	yaw = wrap(yaw - state.turn * dt)
	if CarDrive.pull ~= 0 then
		yaw = wrap(yaw - CarDrive.pull * dt * math.clamp(math.abs(state.speed) / 30, 0, 1))
	end
	if hooks then
		yaw = wrap(yaw + hooks.ground(dt, -move.Z, move.X, state.speed))
	end
	-- Drifting: the nose swings round harder and the car slides along behind it.
	yaw, state.speed = Drift.step(drift, dt, before, yaw, state.speed, move.X, driftHeld() and not (CarDrive.medium and CarDrive.medium.steady) and humanoid.FloorMaterial ~= Enum.Material.Air, grip)
	local pull = -state.speed * wrap(Drift.travel(drift, yaw) - travelled) / dt
	travelled = Drift.travel(drift, yaw)
	side += (math.clamp(pull, -120, 120) - side) * (1 - math.exp(-12 * dt))
	local out = Vector3.new(stepX, 0, stepZ)
	if out.Magnitude > 3 then
		out = out.Unit * 3
	end
	if CarDrive.held and CarDrive.spinYaw then
		yaw = CarDrive.spinYaw :: number
		camYaw = yaw
	end
	root.CFrame = CFrame.new(root.Position + out) * CFrame.Angles(0, yaw, 0)
	stepX, stepZ = 0, 0
	root.AssemblyAngularVelocity = Vector3.zero
	local going = forwardOf(Drift.travel(drift, yaw))
	-- A crash: the part of the hit along the way it's going speeds it up or slows it (or backs it
	-- off); the rest shoves it aside, dying away over a moment.
	if hitX ~= 0 or hitZ ~= 0 then
		local along = hitX * going.X + hitZ * going.Z
		state.speed += along
		kickX += hitX - going.X * along
		kickZ += hitZ - going.Z * along
		if body then
			Suspension.jolt(body.sway, along, hitZ * going.X - hitX * going.Z)
		end
		hitX, hitZ = 0, 0
	end
	local fade = math.exp(-4 * dt)
	kickX *= fade
	kickZ *= fade
	humanoid.WalkSpeed = math.abs(state.speed)
	if math.abs(state.speed) > 0.05 then
		humanoid:Move(going * math.sign(state.speed), false)
	else
		humanoid:Move(Vector3.zero, false)
	end
	-- The car goes exactly where its nose points (or, drifting, along the slide): no sideways
	-- slide while the avatar's own walking catches up with a turn (the fall and bumps stay the
	-- physics').
	local v = root.AssemblyLinearVelocity
	root.AssemblyLinearVelocity = going * state.speed + Vector3.new(kickX, v.Y, kickZ)
end

-- The ground under each of the car's wheels, over the spot under its middle (nil: none in reach, or
-- too steep to stand on).
local under: { number? } = {}
function feel(at: CFrame, wheels: { Suspension.Wheel }): { number? }
	local reach = Suspension.REACH
	for i, w in wheels do
		local from = at * Vector3.new(w.x, reach, w.z)
		local hit = workspace:Raycast(from, Vector3.new(0, -2 * reach, 0), groundRay)
		under[i] = if hit and hit.Normal.Y > 0.6 then hit.Position.Y - at.Y else nil
	end
	return under
end

-- The pedals' pull on the driver, smoothed (letting go of the throttle isn't a jerk of the neck).
local tugged = 0
local function eased(dt: number): number
	tugged += (state.accel - tugged) * (1 - math.exp(-7 * dt))
	return tugged
end

-- Each frame before drawing: the leaning body and the chase camera.
local function renderStep(dt: number)
	if going and not body then
		if going.Parent then
			CarDrive.show(going, false)
		else
			going = nil
		end
	end
	if not active then
		return
	end
	local character, _, root = parts()
	-- (Another screen has just taken the camera: this car only lets go at the next physics step, and
	-- a last frame here left its fast, wide view on the Daily Spin, half the size it should be.)
	if not (character and root) or TownCamera.isPaused() then
		return
	end
	dt = math.min(dt, 0.1)
	local here = root.CFrame
	if carried and CarDrive.hooks and CarDrive.hooks.at then
		here = CarDrive.hooks.at(root) or here
	end
	-- (Stood beside it by the server before word that they're out of it is here: it stays where it is.)
	if going and lastHere and (here.Position - lastHere.Position).Magnitude > math.max(3, (math.abs(state.speed) + 30) * dt * 1.5) then
		here = lastHere
	end
	lastHere = here
	if titleMount then
		titleMount.CFrame = here
	end

	-- (Two of the car at once would show: the one standing is it for now.)
	local _, _, _, real = parts()
	if over and real and not body then
		for _, d in real:GetDescendants() do
			if seen(d) then
				(d :: any).LocalTransparencyModifier = 1
			end
		end
	end
	if coming then
		local cfs = {}
		for i, r in coming.body.rel do
			cfs[i] = here * (if coming.body.parts[i].Transparency > 0.05 then CFrame.new(0, -1.5, 0) else CFrame.identity) * r
		end
		workspace:BulkMoveTo(coming.body.parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
	if body then
		keepHidden()
		-- Carried round a loop or thrown through the air by something else, there's no ground to feel.
		local p = body.pivot
		local at = here * CFrame.new(p)
		local sway = body.sway
		-- (Your brake lights: your foot on the brake, still rolling.)
		CarSignals.brake(body.copy, throttleNow < -0.1 and state.speed > 1)
		local upright = not carried and at.UpVector.Y > 0.99
		Suspension.step(sway, dt, { ahead = state.accel, side = side, y = at.Y, speed = state.speed }, if upright then feel(at, sway.wheels) else nil)
		local plane = at * Suspension.ground(sway)
		local base = plane * Suspension.body(sway) * CFrame.new(-p)
		local ground = plane * CFrame.new(-p)
		local extra = if CarDrive.hooks then CarDrive.hooks.pose() else nil
		if extra then
			-- Flips and slides turn the body round its middle, about 3 studs over the wheels.
			local c = CFrame.new(p + Vector3.new(0, 3, 0))
			base = base * c * extra * c:Inverse()
			ground = ground * c * extra * c:Inverse()
		end
		local cfs = table.create(#body.parts)
		for i, r in body.rel do
			cfs[i] = base * r
		end
		-- Their hands go round with the wheel, they look into the corner, and the car throws them about.
		local driver = body.driver
		if driver then
			local pose
			local growth = 1
			if leavingFor and climbing then
				leavingFor += dt
				local u = 1 - leavingFor / Climb.OUT
				growth = Climb.growth(u, driver.tall)
				pose = Climb.pose(driver.rig, driver.cab, driver.scale, driver.lean, climbing, u, Climb.OFF, driver.tall)
			elseif sitting and climbing then
				growth = Climb.growth(sitting, driver.tall)
				pose = Climb.pose(driver.rig, driver.cab, driver.scale, driver.lean, climbing, sitting, nil, driver.tall)
				if not boarded and sitting > 0.85 then
					boarded = true
					Suspension.board(sway)
				end
			else
				pose = DriverPose.pose(driver.rig, driver.cab, driver.scale, driver.lean, DriverPose.move(state.steer, side, eased(dt)))
			end
			Climb.size(driver.model, growth)
			local seat = base * driver.from
			for i, d in driver.parts do
				local on = pose[d.on]
				cfs[i] = if d.off then seat * on * Climb.worn(d.off, growth) else seat * on
			end
		end
		if sitting then
			-- In from outside the door, a little high over the sill, down onto the seat. (Driven off
			-- already: they're in.)
			sitting = if math.abs(state.speed) > 12 then 1 else math.min(1, sitting + dt / (if climbing then Climb.IN else SIT))
			local left = (1 - sitting) ^ 2
			if body.seat and left > 0 and not climbing then
				local way = CarDoor.way(left, sitting, body.car:GetAttribute("Model"), CarDoor.side())
				local from = CFrame.new(-way.X, way.Y, -way.Z)
				for i in body.seat do
					cfs[i] = base * from * base:ToObjectSpace(cfs[i])
				end
			end
			if sitting >= 1 then
				sitting = nil
			end
		end
		if body.wheels then
			local t = math.clamp(math.abs(state.speed) / CarFeel.TOP, 0, 1)
			local lock = CarFeel.STEER_SLOW + (CarFeel.STEER_FAST - CarFeel.STEER_SLOW) * t
			Wheels.turn(body.wheels, dt, state.speed, Wheels.counter(state.steer * lock, drift.slip))
			Wheels.into(body.wheels, ground * FLIP, cfs, sway.lift)
		end
		workspace:BulkMoveTo(body.parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end

	-- The camera swings round behind the car (behind its nose even when backing up).
	if not orbitHeld and orbitTouch == nil and os.clock() - orbitLetGo > 1.2 then
		orbit *= math.exp(-3 * dt)
	end
	local swing = CAM_SWING * (0.35 + 0.65 * math.clamp(math.abs(state.speed) / 30, 0, 1))
	-- Drifting, it looks half way between the nose and the way the car is going.
	local aim = yaw + drift.slip * 0.5
	if flying then
		local v = flat(root.AssemblyLinearVelocity)
		if v.Magnitude > 5 then
			aim = math.atan2(-v.X, -v.Z)
		end
	end
	local frame = if carried and CarDrive.hooks and CarDrive.hooks.view then CarDrive.hooks.view(dt) else nil
	camYaw = wrap(camYaw + wrap(aim + orbit - camYaw) * (1 - math.exp(-swing * dt)))
	local target = here.Position
	-- Smooth only the height, so bumps and kerbs don't shake the view.
	camY = if camY then camY + (target.Y - camY) * (1 - math.exp(-8 * dt)) else target.Y
	local centre = Vector3.new(target.X, camY :: number, target.Z)
	local ahead = forwardOf(camYaw)
	local speedish = math.clamp(math.abs(state.speed) / CarFeel.TOP, 0, 1.5)
	-- (Reduce motion: it keeps one distance and one width. Stunts that carry the car keep a plain view too.)
	local calm = Motion.reduced()
	SpeedFeel.step(feelCam, dt, state.speed, if CarDrive.held then 0 else state.accel, side, drift.slip, calm or carried or flying or frame ~= nil)
	local dist = (CAM_DIST + feelCam.back) * zoom
	local high = CAM_HIGH * zoom + 2 - feelCam.dip * SpeedFeel.DIP
	local look = centre + ahead * LOOK_AHEAD + Vector3.new(0, 3, 0)
	local want = centre - ahead * dist + Vector3.new(0, high, 0)
	-- Don't look through walls: pull in in front of whatever is between the car and the camera.
	local over = Vector3.yAxis
	if frame then
		over = frame.UpVector
		local turnedFrame = frame * CFrame.Angles(0, orbit, 0)
		centre = turnedFrame.Position
		look = turnedFrame:PointToWorldSpace(Vector3.new(0, 6, -LOOK_AHEAD))
		if CarDrive.hooks.seat then
			-- (A room with a place of its own for the camera: over the Phase Maze's walls.)
			dist, high = CarDrive.hooks.seat(dist, high)
		end
		want = turnedFrame:PointToWorldSpace(Vector3.new(0, high, dist))
		camY = nil
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	params.FilterDescendantsInstances = if body then { character, body.copy } else { character }
	local from = centre + over * 4
	local hit = if carried and not frame then nil else workspace:Raycast(from, want - from, params)
	-- (Never pulled in by the lab's coloured walls, which are see-through.)
	for _ = 1, 4 do
		if not (frame and hit and (hit.Instance:GetAttribute("Phase") or CarDrive.hooks.through and CarDrive.hooks.through(hit.Instance))) then
			break
		end
		params:AddToFilter(hit.Instance)
		hit = workspace:Raycast(from, want - from, params)
	end
	if hit then
		want = hit.Position + (from - want).Unit * 1.5
	end
	if frame then
		-- Indoors, among ledges and gates: in at once, but out again gently, so what flits past
		-- behind the car doesn't throw the view back and forth.
		local far = (want - from).Magnitude
		if pulled and pulled < far then
			far = pulled + (far - pulled) * (1 - math.exp(-1.6 * dt))
			want = from + (want - from).Unit * far
		end
		pulled = far
	elseif hit or pulled then
		-- Out on the road the same, only quicker: a sign passed close by nudges the view, once.
		local whole = (want - from).Magnitude
		local far = whole
		if pulled and pulled < whole then
			far = pulled + (whole - pulled) * (1 - math.exp(-4 * dt))
			want = from + (want - from).Unit * far
		end
		pulled = if hit or whole - far > 0.2 then far else nil
	end
	local cam = workspace.CurrentCamera
	cam.CameraType = Enum.CameraType.Scriptable
	local wantFov = FOV + (if calm then 0 else 9 * math.min(speedish, 1) + (if boosting() and state.speed > tune.top then 6 else 0))
	fov += (wantFov - fov) * (1 - math.exp(-4 * dt))
	cam.FieldOfView = fov
	cam.CFrame = CFrame.lookAt(want, look, over) * CFrame.Angles(-feelCam.dip * SpeedFeel.NOD, 0, 0) * CFrame.Angles(0, 0, -feelCam.lean)
	local show = CarDrive.showCam
	if show and CarDrive.showBlend > 0 then
		cam.CFrame = cam.CFrame:Lerp(show, math.clamp(CarDrive.showBlend, 0, 1))
	end
	if shaking > 0.01 then
		-- A crash's jolt, settling fast.
		local t = os.clock() * 38
		local a = shaking * 0.022
		cam.CFrame *= CFrame.Angles(math.sin(t) * a, math.sin(t * 1.3 + 1) * a, math.sin(t * 0.7 + 2) * a * 0.6)
		shaking *= math.exp(-7 * dt)
	end
	cam.Focus = CFrame.new(centre)
end

-- The car's speed along its nose (studs a second; 0 when not driving), and setting it (a crash).
function CarDrive.speed(): number
	return if active then state.speed else 0
end

function CarDrive.setSpeed(v: number)
	state.speed = v
end

-- What a hook carrying the car itself drives it at (client/LabRide): the wheels, the lean, the engine
-- and the camera go by it, and the car drives on from there, facing `look`, once it's let go.
function CarDrive.carriedAt(feel: any, look: Vector3)
	state = feel
	drift = Drift.new()
	if math.abs(look.X) + math.abs(look.Z) > 0.05 then
		yaw = math.atan2(-look.X, -look.Z)
		camYaw = yaw
	end
end

-- The drift button, held (Space, R1 or DRIFT on a phone): the action button in the cliff lab.
function CarDrive.action(): boolean
	return driftHeld()
end

-- Puts the car at cf, stopped and facing its look (a story race's start box: client/StoryRace),
-- with the camera swung round behind it.
function CarDrive.place(cf: CFrame)
	local character, _, root = parts()
	if not (active and character and root) then
		return
	end
	character:PivotTo(cf)
	root.AssemblyLinearVelocity = Vector3.zero
	yaw = headingOf(cf)
	camYaw = yaw
	feelCam = SpeedFeel.new()
	pulled = nil
	state.speed = 0
	hitX, hitZ, stepX, stepZ = 0, 0, 0, 0
end

-- A crash (client/Crashes): changes the car's speed by (dvx, dvz) studs a second, on the ground.
function CarDrive.knock(dvx: number, dvz: number)
	if active then
		hitX += dvx
		hitZ += dvz
	end
end

-- Moves the car (dx, dz) studs at the next physics step: out of whatever it ran into.
function CarDrive.nudge(dx: number, dz: number)
	if active then
		stepX += dx
		stepZ += dz
	end
end

-- Shakes the chase camera (0 to 1: how hard).
function CarDrive.shake(amount: number)
	-- (Never with Settings > Reduce motion on.)
	if active and not Motion.reduced() then
		shaking = math.max(shaking, amount)
	end
end

-- What the engine is doing, for its sound (client/EngineSound): the throttle (-1..1), the car's
-- top speed right now (boost included), whether it's off the ground, and which car it is.
function CarDrive.engine(): { throttle: number, top: number, air: boolean, model: string?, boost: boolean }
	local _, humanoid, _, car = parts()
	local boost = active and boosting()
	return {
		throttle = if active then throttleNow else 0,
		top = (if CarDrive.medium then CarDrive.medium.top else tune.top) * (if boost then CarFeel.BOOST else 1),
		air = flying or (humanoid ~= nil and humanoid.FloorMaterial == Enum.Material.Air),
		model = car and car:GetAttribute("Model") :: string?,
		boost = boost,
		floor = humanoid and humanoid.FloorMaterial,
	} :: any
end

function CarDrive.isActive(): boolean
	return active
end

-- The driven car's wheels (nil when not driving, or till they're known): client/SnowTracks.
function CarDrive.wheels(): Wheels.Rig?
	return if active and body then body.wheels else nil
end

-- Drifting: whether the drift is held going fast, and how far the car is sliding (radians, +:
-- going left of the nose; 0 when not driving).
function CarDrive.drifting(): boolean
	return active and drift.on
end

-- How much grip is under the tyres (1 a road, less on ice, shared/Ice).
function CarDrive.grip(): number
	return if active then grip else 1
end

function CarDrive.slip(): number
	return if active then drift.slip else 0
end

function CarDrive.start(isBoosting: () -> boolean, isDrifting: (() -> boolean)?)
	boosting = function(): boolean
		return not CarDrive.noBoost and isBoosting()
	end
	if isDrifting then
		driftHeld = isDrifting
	end
	RunService.PreSimulation:Connect(physicsStep)
	CarDoor.onShut = function(from: number)
		-- (The slam rocks the car a little, away from it.)
		if body then
			Suspension.jolt(body.sway, 0, from * 5)
		end
	end
	CarDoor.start()
	RunService:BindToRenderStep("CarDrive", Enum.RenderPriority.Camera.Value + 1, renderStep)

	-- Looking round: right-drag with a mouse, a drag on the right of a phone screen; the wheel zooms.
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if not active or processed then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton2 then
			orbitHeld = true
			UserInputService.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition
		elseif input.UserInputType == Enum.UserInputType.Touch and orbitTouch == nil then
			local width = workspace.CurrentCamera.ViewportSize.X
			if input.Position.X > width * 0.45 then
				orbitTouch = input
			end
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton2 and orbitHeld then
			orbitHeld = false
			orbitLetGo = os.clock()
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		elseif input == orbitTouch then
			orbitTouch = nil
			orbitLetGo = os.clock()
		end
	end)
	UserInputService.InputChanged:Connect(function(input: InputObject, processed: boolean)
		if not active then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseMovement and orbitHeld then
			orbit = wrap(orbit - input.Delta.X * 0.008)
		elseif input == orbitTouch then
			orbit = wrap(orbit - input.Delta.X * 0.01)
		elseif input.UserInputType == Enum.UserInputType.MouseWheel and not processed then
			zoom = math.clamp(zoom * (1 - input.Position.Z * 0.1), 0.6, 1.8)
		end
	end)
	player.CharacterAdded:Connect(function()
		if active then
			active = false
			dropComing()
			dropBody()
		end
		dropMount()
	end)
end

return CarDrive
