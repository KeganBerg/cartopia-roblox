--!strict
-- The Old Town park in today's Velora (shared/OldTown draws its pieces through client/Farmland):
-- keeps this player's own version of it (shared/PastMarks) as their "PastMarks" attribute changes,
-- and draws what isn't made of those pieces: Nana June on her bench, who tells them about 1955 and
-- gives them the photograph of Route 55, and, once it's solved, Dottie Quill and the Tomorrow cast in
-- bronze on the base that stood empty.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Case = require(Shared:WaitForChild("PastCase")) :: any
local Marks = require(Shared:WaitForChild("PastMarks")) :: any
local Metro = require(Shared:WaitForChild("Metro")) :: any
local Park = require(Shared:WaitForChild("OldTown")) :: any
local Past = require(Shared:WaitForChild("Past")) :: any
local Trip = require(Shared:WaitForChild("PastTrip")) :: any
local Farmland = require(script.Parent:WaitForChild("Farmland")) :: any
local QuestFolk = require(script.Parent:WaitForChild("QuestFolk")) :: any
local SandKit = require(script.Parent:WaitForChild("SandKit")) :: any
local TownLife = require(script.Parent:WaitForChild("TownLife")) :: any
local WorldLife = require(script.Parent:WaitForChild("WorldLife")) :: any

local Client = {}
Client._model = Trip.TOMORROW.model :: string -- (tools/emulate stands another car in)

local player = Players.LocalPlayer
local NEAR, OUT = 420, 480 -- studs off the park's middle that June and the bronze are drawn within
local BRONZE = { Color3.fromHex("#8f6d3e"), Color3.fromHex("#7a5b33"), Color3.fromHex("#a88350") }
local SEAT = 1.75 -- the bench's seat over its foot

local folder: Model? = nil
local june: any = nil
local bronzed = "" -- what the bronze was made for
local event: RemoteEvent? = nil

-- Every part of a model as if it were cast: one metal, its light and dark kept by how light or dark
-- the part was.
local function cast(m: Instance, solid: boolean)
	for _, d in m:GetDescendants() do
		if d:IsA("Decal") or d:IsA("Texture") or d:IsA("SurfaceGui") or d:IsA("Light") or d:IsA("ParticleEmitter") or d:IsA("SurfaceAppearance") then
			d:Destroy()
		elseif d:IsA("BasePart") and d.Transparency < 0.95 then
			local c = d.Color
			local light = c.R * 0.3 + c.G * 0.55 + c.B * 0.15
			d.Color = if light < 0.2 then BRONZE[2] elseif light > 0.75 then BRONZE[3] else BRONZE[1]
			d.Material = Enum.Material.Metal
			d.Transparency = 0
			d.Reflectance = 0.04
			if d:IsA("MeshPart") then
				(d :: any).TextureID = ""
			end
			d.Anchored = true
			d.CanCollide, d.CanTouch, d.CanQuery = false, false, false
			d.CastShadow = solid
		end
	end
end

local function statue(parent: Instance)
	local x, y, z = Park.world(Park.BASE.u, Park.BASE.v)
	local base = CFrame.new(x, y + Park.TOP, z) * CFrame.Angles(0, Metro.YAW, 0)
	-- (nil until the model's been through its first publish.)
	local car = WorldLife.trafficCar(Client._model, nil)
	if car then
		car.Name = "BronzeTomorrow"
		cast(car, true)
		car:PivotTo(base * CFrame.new(Park.CAR.u, 0, Park.CAR.v) * CFrame.Angles(0, math.pi / 2, 0))
		car.Parent = parent
	end
	local d = Park.DOTTIE
	local at = base * CFrame.new(d.u, 0, d.v) * CFrame.Angles(0, math.pi + 0.25, 0)
	local folk = QuestFolk.build("dottie", Park.LOOKS.dottie, at, parent)
	folk.waving = true
	-- (Struck once, mid wave, looking down the path.)
	QuestFolk.update(folk, 1.3, (at * CFrame.new(0, 3, 30)).Position)
	-- (Her face, modelled in the metal: a painted one wouldn't show.)
	local head = folk.head.CFrame * CFrame.new(0, -0.1 * TownLife._K, 0) -- (its middle)
	for _, q in { { "Eye", 0.23, 0.1, 0.6, 0.17, 0.24, 0.08 }, { "Eye", -0.23, 0.1, 0.6, 0.17, 0.24, 0.08 }, { "Nose", 0, -0.06, 0.62, 0.15, 0.2, 0.16 }, { "Smile", 0, -0.29, 0.58, 0.26, 0.07, 0.1 }, { "Smile", 0.17, -0.25, 0.58, 0.14, 0.07, 0.1, 0.55 }, { "Smile", -0.17, -0.25, 0.58, 0.14, 0.07, 0.1, -0.55 } } :: { any } do
		local p = Farmland.make({ n = `Bronze{q[1]}`, s = "Egg", u = q[2], y = q[3], v = q[4], w = q[5], h = q[6], d = q[7], rz = q[8] or 0, c = if q[1] == "Nose" then "#a88350" else "#2a2016" }, head)
		p.Parent = folk.model
	end
	cast(folk.model, true)
end

local function popup(show: (any, any) -> ())
	local popups = script.Parent:FindFirstChild("Popups")
	local m = popups and popups:FindFirstChild("PastCase")
	local c = if m then (require(m :: any) :: any) else nil
	local ctx = c and c.open()
	if ctx then
		SandKit.sfx("click")
		show(c, ctx)
	end
end

local function talk()
	local mine = Marks.mine
	local been = Case.decode(player:GetAttribute("PastCase") :: string?).met
	local lines = if mine.home then Case.JUNE.after elseif been then Case.JUNE.during else Case.JUNE.before
	popup(function(c, ctx)
		c.talkCard(ctx, "Nana June", lines, function()
			if event then
				event:FireServer("june")
			end
			if lines == Case.JUNE.before then
				task.delay(0.3, popup, function(c2, ctx2)
					c2.photoCard(ctx2)
				end)
			end
		end)
	end)
end

function Client._draw(parent: Instance): Model
	local m = Instance.new("Model")
	m.Name = "OldTownPark"
	m.Parent = parent
	local x, y, z, yaw = Park.june()
	june = QuestFolk.build("june", Park.LOOKS.june, CFrame.new(x, y, z) * CFrame.Angles(0, yaw, 0) * CFrame.new(0, SEAT + 0.2 - TownLife.SIT_HIP * TownLife._K, 0.1), m)
	QuestFolk.update(june, 0, nil)
	SandKit.nameTag(m, june.head, "Nana June")
	SandKit.prompt(june.head, "Talk", "Nana June", 11).Triggered:Connect(talk)
	if Marks.mine.home then
		statue(m)
	end
	bronzed = tostring(Marks.mine.home)
	return m
end

local function clear()
	if folder then
		folder:Destroy()
		folder = nil
	end
	june = nil
end

function Client.start()
	if not Past.OPEN then
		return
	end
	local function read()
		Marks.set(player:GetAttribute("PastMarks") :: string?, player.DisplayName)
		if folder and bronzed ~= tostring(Marks.mine.home) then
			clear()
		end
	end
	read()
	player:GetAttributeChangedSignal("PastMarks"):Connect(read)
	task.spawn(function()
		event = ReplicatedStorage:WaitForChild("Cartopia"):WaitForChild("PastCase", 30) :: RemoteEvent?
	end)
	local mx, my, mz = Park.world(0, 0)
	local middle = Vector3.new(mx, my, mz)
	local slow = 0
	RunService.Heartbeat:Connect(function(dt: number)
		slow -= dt
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end
		local eye = cam.CFrame.Position
		if slow <= 0 then
			slow = 0.5
			local d = (eye - middle).Magnitude
			if not folder and d < NEAR then
				folder = Client._draw(workspace)
			elseif folder and d > OUT then
				clear()
			end
		end
		if june and (june.head.Position - eye).Magnitude < 160 then
			QuestFolk.update(june, os.clock(), eye)
		end
	end)
end

return Client
