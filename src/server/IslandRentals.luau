--!strict
-- Island Rentals on the server (shared/IslandRentals has the rides and where they're rented;
-- client/IslandRentals the stand's and desk's prompts and the picture menu).
--
--   Rent  RemoteFunction  client -> server: (id) one of shared/IslandRentals.RIDES' ids
--         returns true, or nil and why not ("far", "race", "soon", "ride", "car")
--
-- A rental is built like any car the player drives (server/Drive: welded round the hidden avatar)
-- with the Rental attribute on the model, and the player's own Rental attribute says which one it
-- is (client/IslandRentals and client/IslandRaces read it). It's handed back (the player's own car
-- built for them instead) when they drive or sail off the island; a car of their own taking its
-- place, getting out, or a new avatar just clears the attribute.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rentals = require(Shared:WaitForChild("IslandRentals")) :: any
local SunCloth = require(Shared:WaitForChild("SunCloth")) :: any
local Catalog = require(Shared:WaitForChild("Models"):WaitForChild("Catalog")) :: any

local Server = {}

export type Opts = {
	build: (car: any) -> Model?, -- a car record { model, color } built to drive (server/GetIn.build)
	ownCar: (player: Player) -> Model?, -- the player's own car, built to drive
	racing: (player: Player) -> boolean,
	forget: (player: Player) -> (), -- the player no longer drives a car of their own (GetIn)
	drive: (player: Player, model: Model | false | nil) -> (), -- server/Drive.set
}

local function material(name: string?): Enum.Material
	if name then
		local ok, m = pcall(function()
			return (Enum.Material :: any)[name]
		end)
		if ok and m then
			return m
		end
	end
	return Enum.Material.SmoothPlastic
end

-- One of shared/FarmProps' pieces as a part (as client/Farmland.make draws them).
local function partOf(p: any): BasePart
	local part: BasePart
	if p.s == "Wedge" then
		part = Instance.new("WedgePart")
	else
		local q = Instance.new("Part")
		if p.s == "Cylinder" then
			q.Shape = Enum.PartType.Cylinder
		elseif p.s == "Ball" then
			q.Shape = Enum.PartType.Ball
		elseif p.s == "Egg" then
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = q
		end
		part = q
	end
	part.Name = p.n
	part.Anchored = true
	part.Size = Vector3.new(p.w, p.h, p.d)
	local cf = CFrame.new(p.u, p.y, p.v) * CFrame.Angles(0, p.ry or 0, 0) * CFrame.Angles(0, 0, p.rz or 0)
	if p.su or p.sy then
		cf *= CFrame.new(p.su or 0, p.sy or 0, 0)
	end
	if p.rx then
		cf *= CFrame.Angles(p.rx, 0, 0)
	end
	part.CFrame = cf
	part.Color = Color3.fromHex(p.c)
	part.Material = material(p.m)
	part.MaterialVariant = SunCloth.of(p.n, p.m, p.shade) or ""
	if p.t then
		part.Transparency = p.t
	end
	part.CastShadow = (p.w * p.h * p.d) > 0.4
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	return part
end

Server.partOf = partOf -- (server/SnowQuests builds the snowcat from them.)

-- The tuk-tuk built to drive: its pieces round a pivot on the ground under its middle.
function Server.tuktuk(color: string): Model
	local m = Instance.new("Model")
	m.Name = "Car"
	for _, p in Rentals.tuktukPieces(color) do
		partOf(p).Parent = m
	end
	m.WorldPivot = CFrame.new()
	return m
end

-- A ride built to drive, tagged as a rental.
function Server.build(ride: any, opts: Opts): Model?
	local m: Model? = nil
	if ride.make then
		-- (Another place's ride, built its own way: server/SnowQuests' snowcat.)
		m = ride.make()
		if m then
			m:SetAttribute("Model", ride.model)
		end
	elseif ride.model == "tuktuk" then
		m = Server.tuktuk(ride.color)
		if m then
			m:SetAttribute("Model", "tuktuk")
		end
	else
		m = opts.build({ model = ride.model, color = ride.color })
	end
	if not m then
		return nil
	end
	if ride.pi then
		m:SetAttribute("PI", ride.pi)
	end
	m:SetAttribute("Rental", ride.id)
	return m
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- The rental the player is driving now (the Car model on their avatar), if it's one.
local function driven(player: Player): string?
	local character = player.Character
	local car = character and character:FindFirstChild("Car")
	local id = car and car:GetAttribute("Rental")
	return if type(id) == "string" then id else nil
end
Server.driven = driven
Server.ride = Rentals.get

-- Puts the player in a ride at cf (nose along cf's look) and marks them. Returns whether it worked.
function Server.give(player: Player, ride: any, cf: CFrame, opts: Opts): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = rootOf(player)
	if not (character and humanoid and root) then
		return false
	end
	local m = Server.build(ride, opts)
	if not m then
		return false
	end
	-- (Sat in it facing its nose: server/Drive turns the car to face the way the avatar does.)
	local up = humanoid.HipHeight + root.Size.Y / 2
	root.AssemblyLinearVelocity = Vector3.zero
	local look = cf.LookVector
	local at = cf.Position + Vector3.new(0, up + 0.3, 0)
	character:PivotTo(CFrame.lookAt(at, at + Vector3.new(look.X, 0, look.Z)))
	opts.forget(player)
	opts.drive(player, m)
	player:SetAttribute("Rental", ride.id)
	return true
end

-- Hands a rental back: their own car built for them where they are (still driving), or on foot.
function Server.giveBack(player: Player, opts: Opts)
	player:SetAttribute("Rental", nil)
	if driven(player) then
		opts.drive(player, opts.ownCar(player))
	end
end

function Server.start(remotes: Instance, opts: Opts)
	Rentals.register(Catalog)
	local fn = Instance.new("RemoteFunction")
	fn.Name = "Rent"
	fn.Parent = remotes
	local last: { [number]: number } = {}
	Players.PlayerRemoving:Connect(function(player: Player)
		last[player.UserId] = nil
	end)
	fn.OnServerInvoke = function(player: Player, id: any): (boolean?, string?)
		local ride = Rentals.get(id)
		if not ride then
			return nil, "ride"
		end
		local root = rootOf(player)
		if not root then
			return nil, "car"
		end
		if opts.racing(player) then
			return nil, "race"
		end
		if not Rentals.near(root.Position.X, root.Position.Z) then
			return nil, "far"
		end
		local now = os.clock()
		if now - (last[player.UserId] or -math.huge) < Rentals.COOLDOWN then
			return nil, "soon"
		end
		last[player.UserId] = now
		local x, y, z, tx, tz = Rentals.spawn()
		local at = Vector3.new(x, y, z)
		if not Server.give(player, ride, CFrame.lookAt(at, at + Vector3.new(tx, 0, tz)), opts) then
			return nil, "car"
		end
		return true, nil
	end
	-- Off the island in a rental: it's handed back. A car of their own in its place, getting out,
	-- or a new avatar: the mark goes.
	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc < 1 then
			return
		end
		acc = 0
		for _, player in Players:GetPlayers() do
			if player:GetAttribute("Rental") == nil then
				continue
			end
			if not driven(player) then
				player:SetAttribute("Rental", nil)
				continue
			end
			if not Rentals.get(player:GetAttribute("Rental")) then
				continue -- (the resort's snowcat: server/SnowQuests takes it back)
			end
			local root = rootOf(player)
			if root and not Rentals.onIsland(root.Position.X, root.Position.Z) then
				pcall(Server.giveBack, player, opts)
			end
		end
	end)
end

return Server
