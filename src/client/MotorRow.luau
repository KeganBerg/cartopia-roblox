--!strict
-- Motor Row's walk-in shops (shared/MotorRow builds them, server/World): each shop's desk gets an
-- E prompt and a click that open its menu, and this draws the moving bits that need the cars'
-- meshes or the frame clock:
--   - Starline Motors: three cars for sale turning on the showroom's turntables, with their names
--     on the plates, and a hot car on the ramp out front (a new pick each day). The desk, the
--     turntables and the ramp open the Cars menu's For Sale tab.
--   - Bubble Bay: the brushes spin and foam, and a car rolls through the wash and out again. The
--     kiosk opens the garage's Trim tab on your car.
--   - Splash Paint Co.: a car on the booth's stand changes colour every few seconds. The counter
--     and the stand open the garage's Paint tab on your car.
-- Only menus open here: nothing is bought or paid without the menu's own buttons.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MotorRow = require(Shared:WaitForChild("MotorRow")) :: any
local Game = Shared:WaitForChild("Game")
local Models = Shared:WaitForChild("Models")
local Builder = require(Models:WaitForChild("Builder")) :: any
local Paint = require(Models:WaitForChild("Paint")) :: any

local MotorRow_ = {}
MotorRow_.step = nil :: ((dt: number, eye: Vector3) -> ())?

local NEAR = 500 -- things move only with the camera this near
local SPIN = math.rad(18) -- the turntables, per second
local BRUSH = math.rad(240) -- the wash's brushes, per second
local WASH_SPEED = 9 -- the car through the wash, studs a second
local PAINT_EVERY = 2.4 -- seconds between the paint booth's colours
local SCALE = 1.5 -- the show cars against their town size
local BOOTH = { "#e8323c", "#ff7a1a", "#ffc531", "#8fd14f", "#19b5a5", "#2f6fe4", "#b06cff", "#ff6fb5", "#fafafa", "#212121" }
local FINISHES = { "gloss", "chrome", "gloss", "matte", "gold", "gloss", "diamond", "gloss", "galaxy", "gloss" }

-- The cars for sale (as the Cars menu's For Sale tab lists them), cheapest first.
local function forSale(): { any }
	local data = require(Game:WaitForChild("data")) :: any
	local list = {}
	for _, c in data.CARS do
		if not c.rescueOnly and not c.season and not c.secret and not c.pack then
			table.insert(list, c)
		end
	end
	table.sort(list, function(a, b)
		return (a.price or 0) < (b.price or 0)
	end)
	return list
end

-- Today's picks: one cheap, one mid-price and one dear for the turntables, and the dearest of a
-- top few for the ramp. The same for everyone on a day (UTC).
function MotorRow_.picks(list: { any }, day: number): { any }
	local n = #list
	if n == 0 then
		return {}
	end
	local function from(lo: number, hi: number, k: number): any
		local a = math.clamp(math.floor(lo * n) + 1, 1, n)
		local b = math.clamp(math.floor(hi * n), a, n)
		return list[a + (day * k) % (b - a + 1)]
	end
	return { from(0, 0.34, 1), from(0.34, 0.67, 3), from(0.67, 0.9, 7), from(0.9, 1, 5) }
end

-- The player's own car for the garage tabs: the one picked in the garage, else the race car.
local function myCar(): string?
	local ok, uid = pcall(function()
		local store = require(Game:WaitForChild("store")) :: any
		local raceCar = require(Game:WaitForChild("raceCar")) :: any
		local s = store.useGame.getState()
		for _, c in s.cars do
			if c.uid == s.selectedCar then
				return c.uid
			end
		end
		local rc = raceCar.raceCarOf(s.cars, s.raceCar)
		return rc and rc.uid or (s.cars[1] and s.cars[1].uid)
	end)
	return if ok then uid else nil
end

local function open(shop: string)
	-- (Required here, not at the top: the HUD needs the server's remotes, the previews don't.)
	local Hud = require(script.Parent:WaitForChild("Hud")) :: any
	if not Hud.open then
		return
	end
	-- The shop's door bell, and the wash's jets or the paint can's hiss (Sounds/Sfx).
	pcall(function()
		local Sfx = require(script.Parent:WaitForChild("Sounds"):WaitForChild("Sfx")) :: any
		Sfx.shop.bell()
		if shop == "wash" then
			task.delay(0.3, Sfx.shop.wash)
		elseif shop == "paint" then
			task.delay(0.3, Sfx.shop.spray)
		end
	end)
	if shop == "showroom" then
		Hud.open("showroom")
	else
		local uid = myCar()
		if uid then
			Hud.open("cars", { car = uid, tab = if shop == "paint" then "paint" else "trim" })
		else
			Hud.open("garage")
		end
	end
end

local ACTIONS = { showroom = "Browse cars", wash = "Detail my car", paint = "Paint my car" }

-- An E prompt (on the desks) and a click (on everything marked with a Shop) to open the shop.
local function wire(p: BasePart)
	local shop = p:GetAttribute("Shop")
	if type(shop) ~= "string" or not ACTIONS[shop] then
		return
	end
	if p.Name == "Desk" then
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = ACTIONS[shop]
		prompt.ObjectText = MotorRow.SHOPS[shop]
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 16
		prompt.RequiresLineOfSight = false
		prompt.Parent = p
		prompt.Triggered:Connect(function()
			open(shop)
		end)
	end
	local click = Instance.new("ClickDetector")
	click.MaxActivationDistance = 120
	click.Parent = p
	click.MouseClick:Connect(function()
		open(shop)
	end)
end

-- A plain copy of car `id` in a paint job, anchored and not in the way; nil until the library has
-- it.
local function carOf(id: string, job: any): Model?
	local ok, car = pcall(Builder.build, id)
	if not ok or not car then
		return nil
	end
	pcall(Paint.apply, car, job)
	for _, d in car:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			d.CastShadow = false
		end
	end
	car:ScaleTo(car:GetScale() * SCALE)
	return car
end

-- Sets car on a surface, centred on it: `at` is the surface's middle (where the wheels touch),
-- facing at's front. Centred by the car's real bounds, not its pivot: a car's pivot is often near
-- one axle, so a car pivoted on a turntable's middle sat off to one side and swung round in a
-- circle. Returns the pivot's place relative to `at`; put the car at `at * off` (or turn `at`
-- first, to spin the car about its own middle).
function MotorRow_.centre(car: Model, at: CFrame): CFrame
	car:PivotTo(at)
	-- The bounds of the parts you can see, measured in at's own frame (exact on a tilted ramp too).
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, d in car:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 then
			local h = d.Size / 2
			for _, sx in { -1, 1 } do
				for _, sy in { -1, 1 } do
					for _, sz in { -1, 1 } do
						local q = at:PointToObjectSpace(d.CFrame:PointToWorldSpace(h * Vector3.new(sx, sy, sz)))
						lo, hi = lo:Min(q), hi:Max(q)
					end
				end
			end
		end
	end
	if lo.X > hi.X then
		return CFrame.new()
	end
	local mid = (lo + hi) / 2
	local off = CFrame.new(-mid.X, -lo.Y, -mid.Z)
	car:PivotTo(at * off)
	return off
end
local seat = MotorRow_.centre

-- The middle of a part's top face, turned as the part is. The top is the face that points most
-- up: a turntable is a cylinder turned on its side (its end faces up, along its X), so its own
-- +Y points sideways and a car set "on top" of that sat half the turntable's width off it.
function MotorRow_.topOf(p: BasePart): CFrame
	local cf = p.CFrame
	local best, half = cf.UpVector, p.Size.Y / 2
	for _, a in { { cf.RightVector, p.Size.X / 2 }, { cf.LookVector, p.Size.Z / 2 } } do
		if math.abs(a[1].Y) > math.abs(best.Y) then
			best, half = a[1], a[2]
		end
	end
	if best.Y < 0 then
		best = -best
	end
	return cf + best * half
end
local topOf = MotorRow_.topOf

function MotorRow_.start()
	task.spawn(function()
		local world = workspace:WaitForChild("World", 120)
		local row = world and world:WaitForChild("MotorRow", 60)
		if not row then
			return
		end
		for _, d in row:GetDescendants() do
			if d:IsA("BasePart") then
				wire(d)
			end
		end
		local showroom = row:WaitForChild("Showroom", 30)
		local wash = row:WaitForChild("CarWash", 30)
		local paint = row:WaitForChild("PaintShop", 30)
		if not showroom or not wash or not paint then
			return
		end
		local F = MotorRow.frame()
		local toHub = CFrame.Angles(0, math.pi, 0) -- a car facing the frame's -z, out at the hub (cars face +z)
		local W = MotorRow.WASH

		-- The brushes, each with its rest place and a foam puff.
		local brushes: { { p: BasePart, rest: CFrame, dir: number, upright: boolean } } = {}
		for _, d in wash:GetChildren() do
			if d:IsA("BasePart") and (d.Name == "Roller" or d.Name == "RollerTop") then
				table.insert(brushes, { p = d, rest = d.CFrame, dir = tonumber(d:GetAttribute("Spin")) or 1, upright = d.Name == "Roller" })
				local a = Instance.new("Attachment")
				a.Parent = d
				local foam = Instance.new("ParticleEmitter")
				foam.Name = "Foam"
				foam.Texture = "rbxasset://textures/particles/sparkles_main.dds"
				foam.Color = ColorSequence.new(Color3.fromHex("#ffffff"), Color3.fromHex("#bfefff"))
				foam.LightEmission = 0.3
				foam.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 2.8) })
				foam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
				foam.Lifetime = NumberRange.new(0.8, 1.6)
				foam.Rate = 6
				foam.Speed = NumberRange.new(2, 5)
				foam.SpreadAngle = Vector2.new(180, 180)
				foam.Acceleration = Vector3.new(0, -4, 0)
				foam.Parent = a
			end
		end

		-- The cars: the showroom's three and the ramp's, the wash's and the booth's.
		local shown: { { car: Model, at: CFrame, off: CFrame, spin: boolean } } = {}
		local washCar: Model? = nil
		local washOff = CFrame.new() -- its pivot against its middle, on the floor
		local booth: { car: Model }? = nil
		local function clear()
			for _, s in shown do
				s.car:Destroy()
			end
			table.clear(shown)
			if washCar then
				washCar:Destroy()
				washCar = nil
			end
			if booth then
				booth.car:Destroy()
				booth = nil
			end
		end
		local drawnDay = -1
		local function draw()
			local day = math.floor(os.time() / 86400)
			drawnDay = day
			clear()
			local picks = MotorRow_.picks(forSale(), day)
			for i = 1, 3 do
				local c = picks[i]
				local table_ = showroom:FindFirstChild(`Turntable{i}`) :: BasePart?
				local plate = showroom:FindFirstChild(`Plate{i}`)
				local gui = plate and plate:FindFirstChildWhichIsA("SurfaceGui")
				local label = gui and gui:FindFirstChild("Text") :: TextLabel?
				if c and label then
					label.Text = c.name
				end
				local car = c and table_ and carOf(c.id, { color = (c.colors and c.colors[1]) or "#c62828", finish = "gloss" })
				if car and table_ then
					local at = CFrame.new(topOf(table_).Position) * (F - F.Position) * toHub
					local off = seat(car, at)
					car.Name = "ShowCar"
					car.Parent = showroom
					table.insert(shown, { car = car, at = at, off = off, spin = true })
				end
			end
			local podium = showroom:FindFirstChild("Podium") :: BasePart?
			local hot = picks[4]
			local car = hot and podium and carOf(hot.id, { color = (hot.colors and hot.colors[1]) or "#ffc531", finish = "chrome" })
			if car and podium then
				-- Nose up the ramp, toward the hub.
				local at = topOf(podium) * toHub
				local off = seat(car, at)
				car.Name = "HotCar"
				car.Parent = showroom
				table.insert(shown, { car = car, at = at, off = off, spin = false })
			end
			local mid = picks[2] or picks[1]
			if mid then
				washCar = carOf(mid.id, { color = (mid.colors and mid.colors[2]) or "#1e88e5", finish = "gloss" })
				if washCar then
					local at = F * CFrame.new(W.x, MotorRow.TOP, W.z0)
					washOff = seat(washCar, at)
					washCar.Name = "WashCar"
					washCar.Parent = wash
				end
			end
			local stand = paint:FindFirstChild("PaintStand") :: BasePart?
			local top = picks[3] or picks[1]
			local bcar = top and stand and carOf(top.id, { color = BOOTH[1], finish = FINISHES[1] })
			if bcar and stand then
				seat(bcar, topOf(stand) * toHub)
				bcar.Name = "BoothCar"
				bcar.Parent = paint
				booth = { car = bcar }
			end
		end
		draw()
		-- The cars' looks come with the model library: draw them again once it's here.
		task.spawn(function()
			local lib = ReplicatedStorage:WaitForChild("ModelLibrary", 120)
			if lib then
				lib:WaitForChild("Cars", 120)
				if lib:GetAttribute("Ready") ~= true then
					lib:GetAttributeChangedSignal("Ready"):Wait()
				end
				draw()
			end
		end)

		local angle, brush, washZ, paintT, paintK = 0, 0, W.z0, 0, 1
		local middle = F.Position + Vector3.new(0, 10, 0)
		local function step(dt: number, eye: Vector3)
			if (eye - middle).Magnitude > NEAR + MotorRow.HALF then
				return
			end
			if math.floor(os.time() / 86400) ~= drawnDay then
				draw()
			end
			angle = (angle + SPIN * dt) % (2 * math.pi)
			for _, s in shown do
				if s.spin then
					s.car:PivotTo(s.at * CFrame.Angles(0, angle, 0) * s.off)
				end
			end
			brush = (brush + BRUSH * dt) % (2 * math.pi)
			for _, b in brushes do
				-- Upright brushes turn about the world's up, the ones over the lane about their length.
				b.p.CFrame = if b.upright then CFrame.new(b.rest.Position) * CFrame.Angles(0, brush * b.dir, 0) * (b.rest - b.rest.Position) else b.rest * CFrame.Angles(brush * b.dir, 0, 0)
			end
			if washCar then
				washZ += WASH_SPEED * dt
				if washZ > W.z1 then
					washZ = W.z0
				end
				-- Toward the frame's +z (in at the hub's side, out at the back).
				washCar:PivotTo(F * CFrame.new(W.x, MotorRow.TOP, washZ) * washOff)
			end
			if booth then
				paintT += dt
				if paintT > PAINT_EVERY then
					paintT = 0
					paintK = paintK % #BOOTH + 1
					pcall(Paint.apply, booth.car, { color = BOOTH[paintK], finish = FINISHES[paintK] })
				end
			end
		end
		MotorRow_.step = step -- (for tools/emulate/hub.luau)
		RunService.Heartbeat:Connect(function(dt: number)
			local cam = workspace.CurrentCamera
			if cam then
				step(dt, cam.CFrame.Position)
			end
		end)
	end)
end

return MotorRow_
