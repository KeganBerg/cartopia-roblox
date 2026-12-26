--!strict
-- Snowcrest Peaks' chairlift and gondola on this player's screen (shared/SnowLifts lays them out and
-- says where every chair is from the server's clock alone, so everyone sees the same ones):
--   - the chairs and cabins, drawn while you're in the resort, the ones near you in full;
--   - at each station E rides: you sit on the next one, skis on or off, and it sets you down at the
--     far end by itself. Up or down, free. Jump hops off;
--   - the Summit Cafe's two telescopes: look out over the resort.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Lifts = require(Shared:WaitForChild("SnowLifts")) :: any
local Slopes = require(Shared:WaitForChild("SnowSlopes")) :: any
local Detail = require(script.Parent.Detail) :: any
local Skiing = require(script.Parent.Skiing) :: any
local TownCamera = require(script.Parent.TownCamera) :: any
local Skiers = require(Shared:WaitForChild("SnowSkiers")) :: any
local FootExit = require(script.Parent.FootExit)
local Mixer = require(script.Parent.Sounds.Mixer) :: any
local Sfx = require(script.Parent.Sounds.Sfx) :: any

local SnowLifts = {}

local player = Players.LocalPlayer
local HIDDEN = CFrame.new(0, -10000, 0)
local FULL = 190 -- every piece of a chair this close to the camera
local FAR, FAR_LOW = 1500, 800 -- its outline this close

type Car = { key: string, k: number, far: { BasePart }, farRest: { CFrame }, near: { BasePart }, nearRest: { CFrame }, shown: number }
local cars: { Car } = {}
local folder: Folder? = nil

local function hint(text: string, secs: number?)
	local GetIn = require(script.Parent.GetIn) :: any
	GetIn.hint(text, secs)
end

local function parts(): (Model?, Humanoid?, BasePart?)
	local character = player.Character
	if not character then
		return nil, nil, nil
	end
	return character, character:FindFirstChildOfClass("Humanoid"), character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- ---- The chairs and cabins -----------------------------------------------------------------------

local function build(parent: Instance)
	local Farmland = require(script.Parent.Farmland) :: any
	local low = Detail.low()
	for _, l in Lifts.LIST do
		local g = Lifts.shape(l.key)
		for k = 1, g.cars do
			local car: Car = { key = l.key, k = k, far = {}, farRest = {}, near = {}, nearRest = {}, shown = 0 }
			for _, p in Lifts.carPieces(l.key, k) do
				if p.lod == "fine" and low then
					continue
				end
				local part, rest = Farmland.makePart(p, CFrame.identity)
				part.CanCollide = false
				part.CanQuery = false
				part.CastShadow = false
				part.CFrame = HIDDEN
				part.Parent = parent
				if p.lod == "both" then
					table.insert(car.far, part)
					table.insert(car.farRest, rest)
				else
					table.insert(car.near, part)
					table.insert(car.nearRest, rest)
				end
			end
			table.insert(cars, car)
		end
		task.wait()
	end
end

local function carFrame(key: string, k: number, now: number): CFrame
	local x, y, z, yaw = Lifts.car(key, k, now)
	return CFrame.new(x, y, z) * CFrame.Angles(0, yaw, 0)
end

local function drawCars(now: number)
	local cam = workspace.CurrentCamera
	local eye = cam.CFrame.Position
	local far = if Detail.low() then FAR_LOW else FAR
	local list: { BasePart } = {}
	local cfs: { CFrame } = {}
	for _, c in cars do
		local cf = carFrame(c.key, c.k, now)
		local d = (cf.Position - eye).Magnitude
		local show = if d < FULL then 2 elseif d < far then 1 else 0
		if show >= 1 then
			for i, p in c.far do
				table.insert(list, p)
				table.insert(cfs, cf * c.farRest[i])
			end
		elseif c.shown >= 1 then
			for _, p in c.far do
				table.insert(list, p)
				table.insert(cfs, HIDDEN)
			end
		end
		if show == 2 then
			for i, p in c.near do
				table.insert(list, p)
				table.insert(cfs, cf * c.nearRest[i])
			end
		elseif c.shown == 2 then
			for _, p in c.near do
				table.insert(list, p)
				table.insert(cfs, HIDDEN)
			end
		end
		c.shown = show
	end
	if #list > 0 then
		workspace:BulkMoveTo(list, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

local function hideCars()
	for _, c in cars do
		if c.shown > 0 then
			for _, p in c.far do
				p.CFrame = HIDDEN
			end
			if c.shown == 2 then
				for _, p in c.near do
					p.CFrame = HIDDEN
				end
			end
			c.shown = 0
		end
	end
end

-- ---- Riding --------------------------------------------------------------------------------------

type Ride = { key: string, from: string, to: string, k: number, on: number, off: number, seat: Seat?, place: { number }?, conns: { RBXScriptConnection }, spot: Vector3 }
local ride: Ride? = nil
local wind: Sound? = nil

local function seatFrame(r: Ride, now: number): CFrame
	local s = r.place or Lifts.SEATS[r.key][1]
	-- (A character looks along its -Z: turned round to face the way the seat does.)
	return carFrame(r.key, r.k, now) * CFrame.new(s[1], s[2], s[3]) * CFrame.Angles(0, s[4] + math.pi, 0)
end

-- A seat nobody's in: the one furthest from everyone else already aboard.
local function freeSeat(r: Ride, now: number): { number }
	local cf = carFrame(r.key, r.k, now)
	local seats = Lifts.SEATS[r.key]
	local order = if r.key == "chair" then { 2, 3, 1, 4 } else { 2, 5, 1, 3, 4, 6 }
	for _, i in order do
		local s = seats[i]
		local at = (cf * CFrame.new(s[1], s[2] + 2, s[3])).Position
		local taken = false
		for _, p in Players:GetPlayers() do
			local root = p ~= player and p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root and (root.Position - at).Magnitude < 1.8 then
				taken = true
			end
		end
		-- (Nor in the lap of one of the resort's own skiers.)
		if not taken and not Skiers.sits(r.key, r.k, i, now) then
			return s
		end
	end
	return seats[order[1]]
end

local function setDown(r: Ride)
	local _, hum, root = parts()
	if not (hum and root) then
		return
	end
	local s, w, turn = Lifts.stand(r.key, r.to, true)
	local x, z = Lifts.toWorld(r.key, s, w)
	local yaw = Lifts.yaw(r.key) + turn
	local at = Vector3.new(x, Lifts.floor(r.key, r.to), z)
	local look = Vector3.new(math.sin(yaw), 0, math.cos(yaw))
	root.CFrame = CFrame.lookAt(at, at + look) + Vector3.new(0, hum.HipHeight + root.Size.Y / 2 + 0.3, 0)
	root.AssemblyLinearVelocity = Vector3.zero
end

local function finish(arrived: boolean)
	local r = ride
	if not r then
		return
	end
	ride = nil
	for _, c in r.conns do
		c:Disconnect()
	end
	local _, hum = parts()
	local seat = r.seat
	if seat then
		local weld = seat:FindFirstChild("SeatWeld")
		if weld then
			weld:Destroy()
		end
		if hum then
			hum.Sit = false
		end
		task.wait()
		if arrived then
			setDown(r)
		end
		seat:Destroy()
	end
	FootExit.set("lift", nil)
	task.wait(0.1)
	Skiing.held = false
	if arrived then
		pcall(Sfx.play, "arcade-ding", { volume = 0.18, speed = 0.9 })
	end
end

local function sit(r: Ride, now: number)
	local _, hum, root = parts()
	if not (hum and root) then
		ride = nil
		Skiing.held = false
		return
	end
	r.place = freeSeat(r, now)
	local seat = Instance.new("Seat")
	seat.Name = "LiftSeat"
	seat.Anchored = true
	seat.CanCollide = false
	seat.CanQuery = false
	seat.CanTouch = false
	seat.Transparency = 1
	seat.Size = Vector3.new(1.6, 0.2, 1.6)
	seat.CFrame = seatFrame(r, now)
	seat.Parent = folder
	r.seat = seat
	pcall(function()
		seat:Sit(hum)
	end)
	task.delay(0.15, function()
		if ride ~= r or not seat.Parent then
			return
		end
		if hum.SeatPart ~= seat then
			-- (As client/ThemePark: Roblox won't always sit you from a script, so hold them there.)
			root.CFrame = seat.CFrame * CFrame.new(0, 1.5, 0)
			local weld = Instance.new("Weld")
			weld.Name = "SeatWeld"
			weld.Part0 = seat
			weld.Part1 = root
			weld.C0 = CFrame.new(0, 0.1 + root.Size.Y / 2, 0)
			weld.Parent = seat
			hum.Sit = true
		end
		table.insert(r.conns, hum:GetPropertyChangedSignal("Sit"):Connect(function()
			if not hum.Sit and ride == r then
				task.spawn(finish, false)
			end
		end))
		table.insert(r.conns, hum.Died:Connect(function()
			finish(false)
		end))
	end)
	local l = Lifts.BY_KEY[r.key]
	hint(`🚡 Next stop: {if r.to == "top" then l.top else l.bottom}`, 4)
end

local function board(key: string, from: string)
	if ride or player:GetAttribute("Driving") == true or Skiing.wait then
		return
	end
	local _, hum, root = parts()
	if not (hum and root) or hum.Sit then
		return
	end
	local now = workspace:GetServerTimeNow()
	local k, wait = Lifts.nextCar(key, from, now)
	-- (One right here and going: the one behind it.)
	if wait < 0.4 then
		k, wait = Lifts.nextCar(key, from, now + 0.8)
		wait += 0.8
	end
	local on = now + wait
	ride = { key = key, from = from, to = if from == "bottom" then "top" else "bottom", k = k, on = on, off = on + Lifts.ride(key, from), conns = {}, spot = root.Position }
	-- Skis stop where they are.
	Skiing.held = true
	pcall(Sfx.play, "arcade-ding", { volume = 0.18 })
	if wait > 1.5 then
		hint(`🚡 Here it comes, in {math.ceil(wait)}`, wait)
	end
end

local function stepRide(now: number, dt: number)
	local r = ride
	local s = wind
	if r and r.seat and not s then
		s = Mixer.sound(9114057104, Mixer.town, "LiftWind")
		if s then
			s.Looped = true
			local eq = Instance.new("EqualizerSoundEffect")
			eq.HighGain, eq.MidGain, eq.LowGain = -20, -6, 0
			eq.Parent = s
			s.PlaybackSpeed = 0.7
			s:Play()
			wind = s
		end
	end
	if s then
		Mixer.ease(s, if r and r.seat then (if r.key == "chair" then 0.1 else 0.05) else 0, 0.8, dt)
		if not (r and r.seat) and s.Volume < 0.003 then
			s:Destroy()
			wind = nil
		end
	end
	if not r then
		return
	end
	local _, hum, root = parts()
	if not (hum and root) or hum.Health <= 0 then
		task.spawn(finish, false)
		return
	end
	if not r.seat then
		if (root.Position - r.spot).Magnitude > 9 then
			-- (Walked off.)
			ride = nil
			Skiing.held = false
		elseif now >= r.on then
			sit(r, now)
		end
		return
	end
	if now >= r.off then
		task.spawn(finish, true)
		return
	end
	(r.seat :: Seat).CFrame = seatFrame(r, now)
end

-- ---- The telescopes ------------------------------------------------------------------------------

local scope: { eye: Vector3, yaw: number, turn: number, tilt: number, from: Vector3 }? = nil

local function stopLooking()
	if not scope then
		return
	end
	scope = nil
	FootExit.set("scope", nil)
	Skiing.held = false
	local _, hum = parts()
	if hum then
		hum.WalkSpeed = 16
	end
	local GetIn = require(script.Parent.GetIn) :: any
	GetIn.applySpeed()
	TownCamera.follow()
end

local function look(eye: Vector3, yaw: number)
	local _, hum, root = parts()
	if scope or ride or not (hum and root) then
		return
	end
	Skiing.held = true
	scope = { eye = eye, yaw = yaw, turn = 0, tilt = -0.32, from = root.Position }
	FootExit.set("scope", {
		leave = stopLooking,
		title = "",
		body = "",
		icon = "",
		text = "DONE",
		quick = true,
	})
	hint(if UserInputService.TouchEnabled then "🔭 Look round with the stick" else "🔭 Look round with W A S D", 4)
end

local function stepScope(dt: number)
	local s = scope
	if not s then
		return
	end
	local _, hum, root = parts()
	if not (hum and root) or not TownCamera.isWalking() or (root.Position - s.from).Magnitude > 6 then
		stopLooking()
		return
	end
	hum.WalkSpeed = 0
	local controls = TownCamera.controls()
	local move: Vector3 = if controls then controls:GetMoveVector() else Vector3.zero
	s.turn = math.clamp(s.turn - move.X * 0.45 * dt, -1.15, 1.15)
	s.tilt = math.clamp(s.tilt - move.Z * 0.3 * dt, -0.75, 0.2)
	local cam = workspace.CurrentCamera
	cam.CameraType = Enum.CameraType.Scriptable
	cam.FieldOfView += (24 - cam.FieldOfView) * (1 - math.exp(-5 * dt))
	cam.CFrame = CFrame.new(s.eye) * CFrame.Angles(0, s.yaw + s.turn, 0) * CFrame.Angles(s.tilt, 0, 0)
	cam.Focus = CFrame.new(s.eye)
end

-- ---- Start ---------------------------------------------------------------------------------------

local function promptAt(parent: Instance, name: string, at: Vector3, action: string, object: string, reach: number, fn: () -> ()): ProximityPrompt
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.new(1, 1, 1)
	p.CFrame = CFrame.new(at)
	p.Parent = parent
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = action
	prompt.ObjectText = object
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = reach
	prompt.RequiresLineOfSight = false
	prompt.Triggered:Connect(fn)
	prompt.Parent = p
	return prompt
end

function SnowLifts.riding(): boolean
	return ride ~= nil
end

function SnowLifts.start()
	task.spawn(function()
		-- Only in the shared world (server/World sets its Reach).
		local world = workspace:WaitForChild("World", math.huge)
		while type(world:GetAttribute("Reach")) ~= "number" do
			task.wait(1)
		end
		while player:GetAttribute("InSnowcrest") ~= true do
			player:GetAttributeChangedSignal("InSnowcrest"):Wait()
		end
		local f = Instance.new("Folder")
		f.Name = "SnowLifts"
		f.Parent = workspace
		folder = f
		build(f)
		local prompts: { ProximityPrompt } = {}
		for _, l in Lifts.LIST do
			for _, at in { "bottom", "top" } do
				local s, w = Lifts.stand(l.key, at)
				local x, z = Lifts.toWorld(l.key, s, w)
				local to = if at == "bottom" then l.top else l.bottom
				table.insert(prompts, promptAt(f, "LiftPrompt", Vector3.new(x, Lifts.floor(l.key, at) + 3.4, z), if at == "bottom" then "Ride up" else "Ride down", string.gsub(string.lower(to), "%f[%a]%a", string.upper), 10, function()
					board(l.key, at)
				end))
			end
		end
		local T = Slopes.FRAMES.summit
		local top = CFrame.new(T.x, T.y, T.z) * CFrame.Angles(0, T.yaw, 0)
		for _, s in Slopes.SCOPES do
			local eye = (top * CFrame.new(s[1], 5, s[2] - 2.4)).Position
			table.insert(prompts, promptAt(f, "ScopePrompt", (top * CFrame.new(s[1], 4.2, s[2] + 1.6)).Position, "Look", "Telescope", 8, function()
				-- (Out over the deck's rail: the way its tube points, -Z.)
				look(eye, T.yaw)
			end))
		end
		local wasIn = false
		RunService:BindToRenderStep("SnowLifts", Enum.RenderPriority.Camera.Value - 2, function(dt: number)
			local on = player:GetAttribute("InSnowcrest") == true
			if not on then
				if wasIn then
					hideCars()
					wasIn = false
				end
				if not ride and not wind then
					return
				end
			end
			wasIn = on
			local now = workspace:GetServerTimeNow()
			if on then
				drawCars(now)
			end
			stepRide(now, dt)
			local free = ride == nil and scope == nil and player:GetAttribute("Driving") ~= true and not Skiing.wait
			for _, p in prompts do
				if p.Enabled ~= free then
					p.Enabled = free
				end
			end
		end)
		RunService:BindToRenderStep("SnowScope", Enum.RenderPriority.Camera.Value + 2, stepScope)
	end)
end

return SnowLifts
