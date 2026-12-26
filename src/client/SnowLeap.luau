--!strict
-- Eagle Leap on this player's screen (shared/SnowLeap, server/SnowLeap): throws the player's own car
-- off the take-off and floats it down the hill, with the distance climbing on a pill as it flies;
-- measures where it lands and shows the jump on the Speed Trap's card (client/DesertSpeed); draws the
-- week's boards; and the car lift's prompt at the bottom, back up to the start.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Leap = require(Shared:WaitForChild("SnowLeap")) :: any
local Snow = require(Shared:WaitForChild("Snowcrest")) :: any
local DesertSpeed = require(script.Parent.DesertSpeed) :: any
local Ui = require(script.Parent.Ui) :: any

local Client = {}

local player = Players.LocalPlayer
local GOLD = Color3.fromHex("#ffd23f")

Client.LOOK = {
	say = function(score: number): string
		return `{Leap.words(score)} M`
	end,
	title = Leap.TITLE,
	top = Leap.TOP_PLACES,
	none = "NO JUMP YET",
}

local function parts(): (Humanoid?, BasePart?)
	local character = player.Character
	if not character then
		return nil, nil
	end
	return character:FindFirstChildOfClass("Humanoid"), character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- ---- The pill that climbs while you fly ----------------------------------------------------------------

Client.PILL_W, Client.PILL_H = 230, 62
function Client.pill(root: Instance): (Frame, TextLabel)
	local shadow, face = Ui.shadowed({ Name = "SpeedCard", ZIndex = 20, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 124), Size = UDim2.fromOffset(Client.PILL_W, Client.PILL_H), Parent = root }, { radius = 18, stroke = 2.5, drop = 4, colors = "navy" })
	local label = Ui.text({ Name = "Metres", Text = "0.0 M", TextSize = 40, TextColor3 = GOLD, Position = UDim2.fromOffset(12, 8), Size = UDim2.new(1, -24, 1, -16), Stroke = 3, Shadow = 4, ZIndex = 21, Parent = face })
	return shadow, label
end

local pill: Frame?, metres: TextLabel? = nil, nil
local function showPill(studs: number?)
	if not studs then
		if pill then
			pill:Destroy()
		end
		pill, metres = nil, nil
		return
	end
	if not pill then
		local gui = player:FindFirstChildOfClass("PlayerGui")
		local hud = gui and gui:FindFirstChild("Cartopia")
		local root = hud and hud:FindFirstChild("Root")
		if not root then
			return
		end
		pill, metres = Client.pill(root)
		pcall(function()
			(require(script.Parent.RacewayHud) :: any).layout()
		end)
	end
	if metres then
		Ui.setText(metres, Client.LOOK.say(Leap.score(studs)))
	end
end

-- ---- The flight ------------------------------------------------------------------------------------------

local CarDrive: any = nil
local remote: RemoteEvent? = nil
local flying: { t: number, from: number }? = nil
local lastAt = 0
local nose, noseWant = 0, 0

local function sfx(kind: string)
	pcall(function()
		(require(script.Parent.Sounds.Sfx) :: any).arcade[kind]()
	end)
end

local function finish(studs: number?)
	flying = nil
	showPill(nil)
	if studs and remote then
		sfx("land")
		remote:FireServer("jump", studs)
	end
end

local function where(root: BasePart): (number, number)
	return Leap.lane(root.Position.X, root.Position.Z)
end

-- Off the lip this step: the speed it left with is kept, and up it goes.
local function launch(root: BasePart)
	local v = root.AssemblyLinearVelocity
	local flat = Vector3.new(v.X, 0, v.Z)
	local speed = flat.Magnitude
	if speed < Leap.SLOWEST then
		return
	end
	local s = where(root)
	root.AssemblyLinearVelocity = flat + Vector3.new(0, Leap.LIFT + Leap.KICK * speed, 0)
	CarDrive.setSpeed(speed)
	flying = { t = 0, from = s }
	sfx("air")
end

local hooks = {
	ride = function(): boolean
		return false
	end,
	air = function(dt: number, _throttle: number, steer: number): number
		local _, root = parts()
		if not root then
			return 0
		end
		local s, o = where(root)
		if not flying and s >= Leap.LIP - 3 and s < Leap.LIP + 16 and math.abs(o) < Leap.HALF + 4 and os.clock() - lastAt < 0.4 then
			launch(root)
		end
		local f = flying
		if f then
			f.t += dt
			root.AssemblyLinearVelocity += Vector3.new(0, workspace.Gravity * Leap.FLOAT * dt, 0)
			showPill(math.max(s - Leap.LIP, 0))
			-- The nose rides up off the lip, then follows the hill down.
			noseWant = math.clamp(root.AssemblyLinearVelocity.Y / math.max(CarDrive.speed(), 40), -0.42, 0.3)
			if f.t > 8 then
				finish(nil)
			end
		end
		return -steer * 0.6 * dt
	end,
	ground = function(_dt: number, _throttle: number, _steer: number, _speed: number): number
		local _, root = parts()
		if root then
			local s, o = where(root)
			local f = flying
			if f and f.t > 0.12 then
				-- (Down: its middle is about where its wheels touch.)
				finish(if s > Leap.LIP + 14 then s - Leap.LIP else nil)
			elseif s > Leap.LIP - Leap.RAMP and s < Leap.LIP + 2 and math.abs(o) < Leap.HALF + 4 then
				lastAt = os.clock() -- (rolling up the take-off)
			end
			-- On the slope the body lies along it.
			local y0, y1 = Leap.floor(s - 5), Leap.floor(s + 5)
			local facing = root.CFrame.LookVector:Dot(Vector3.new(math.sin(Leap.YAW), 0, math.cos(Leap.YAW)))
			noseWant = if math.abs(o) < Leap.half(s) then math.atan2(y1 - y0, 10) * facing else 0
		end
		return 0
	end,
	pose = function(): CFrame?
		return if math.abs(nose) < 1e-3 then nil else CFrame.Angles(nose, 0, 0)
	end,
}

function Client.start()
	task.spawn(function()
		-- Only in the shared world (server/World sets its Reach).
		local world = workspace:WaitForChild("World", math.huge)
		while type(world:GetAttribute("Reach")) ~= "number" do
			task.wait(1)
		end
		CarDrive = require(script.Parent.CarDrive) :: any
		local remotes = ReplicatedStorage:WaitForChild("Cartopia")
		remote = remotes:WaitForChild("EagleLeap", 60) :: RemoteEvent?
		local value = ReplicatedStorage:WaitForChild("EagleLeapBoard", 60) :: StringValue?
		local event = remote
		if not event or not value then
			return
		end

		-- The boards.
		local faces = {}
		local function ground(x: number, z: number): number
			return Snow.sample(x, z).h
		end
		for i = 1, #Leap.BOARDS do
			local bx, by, bz, yaw = Leap.board(i, ground)
			local _, face = DesertSpeed.sheet("EagleLeapBoardFace", CFrame.new(bx, by, bz) * CFrame.Angles(0, yaw, 0) * CFrame.new(0, 0, -0.12), Leap.BOARD.w, Leap.BOARD.h, 420)
			table.insert(faces, face)
		end
		local function drawBoards()
			local ok, rows = pcall(function()
				return HttpService:JSONDecode(value.Value)
			end)
			local best = player:GetAttribute("LeapBest")
			for _, face in faces do
				DesertSpeed.drawBoard(face, if ok and type(rows) == "table" then rows else {}, if type(best) == "number" then best else 0, Client.LOOK)
			end
		end
		drawBoards()
		value.Changed:Connect(drawBoards)
		player:GetAttributeChangedSignal("LeapBest"):Connect(drawBoards)

		-- The car lift.
		local lx, lz = Leap.world(Leap.LIFT_PAD.s, Leap.LIFT_PAD.o)
		local pad = Instance.new("Part")
		pad.Name = "EagleLeapLift"
		pad.Anchored = true
		pad.CanCollide = false
		pad.CanQuery = false
		pad.CanTouch = false
		pad.Transparency = 1
		pad.Size = Vector3.new(1, 1, 1)
		pad.CFrame = CFrame.new(lx, ground(lx, lz) + 4, lz)
		pad.Parent = workspace
		for _, car in { true, false } do
			local prompt = Instance.new("ProximityPrompt")
			prompt.ActionText = "Ride to the top"
			prompt.ObjectText = "Eagle Leap"
			prompt.KeyboardKeyCode = if car then Enum.KeyCode.F else Enum.KeyCode.E
			prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
			prompt.HoldDuration = 0
			prompt.MaxActivationDistance = if car then Leap.REACH_LIFT else 14
			prompt.RequiresLineOfSight = false
			prompt.Triggered:Connect(function()
				event:FireServer("up")
			end)
			local function fit()
				prompt.Enabled = (player:GetAttribute("Driving") == true) == car
			end
			player:GetAttributeChangedSignal("Driving"):Connect(fit)
			fit()
			prompt.Parent = pad
		end

		-- The hill takes over how the car flies only while it's on it.
		RunService.Heartbeat:Connect(function(dt: number)
			nose += (noseWant - nose) * (1 - math.exp(-7 * dt))
			local _, root = parts()
			local here = false
			if root and CarDrive.isActive() and player:GetAttribute("InSnowcrest") == true then
				local s, o = where(root)
				here = s > -60 and s < Leap.END and math.abs(o) < Leap.LAND + 40
			end
			if here and CarDrive.hooks == nil then
				CarDrive.hooks = hooks
			elseif not here and CarDrive.hooks == hooks then
				CarDrive.hooks = nil
				noseWant = 0
				if flying then
					finish(nil)
				end
			end
		end)
		event.OnClientEvent:Connect(function(score: any, best: any, beat: any, place: any)
			if type(score) == "number" and type(best) == "number" then
				DesertSpeed.show(score, best, beat == true, if type(place) == "number" then place else nil, Client.LOOK)
			end
		end)
	end)
end

return Client
