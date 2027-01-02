--!strict
-- Getting in any car on foot (client/GetIn): the player's own (by uid, drawn as they've done it
-- up) or one of the townsfolk's everyday cars (client/TownLife), and out again. The driving is
-- the shared world's (server/Drive): the car is welded round the hidden avatar.
--
-- Everyone else sees the door open and the car left standing (server/LeftCars, client/OtherBoarding):
-- ("opening") as you go to get out, ("stay") if you didn't after all, ("gone") when the car you left isn't
-- yours any more.
--
-- Remote Cartopia.GetIn (RemoteFunction): ("enter", { uid, model, color, cf }) -> ok or why not;
-- ("exit", { cf }) (cf: how the car stands on the driver's own screen) -> ok, where the car was left (CFrame, nose along +Z), and the uid it was got in by;
-- ("spawn", { uid, spots }) -> ok or why not (and seconds to wait): one of the player's own cars
-- brought to them (shared/CarCall), at the first of the spots (nearest road first) with room for
-- it, the player sat in it. Already in a car, the new one takes its place. Not mid-race.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Game = Shared:WaitForChild("Game")
local data = require(Game.data) :: any
local Builder = require(Shared.Models.Builder) :: any
local Paint = require(Shared.Models.Paint) :: any
local Catalog = require(Shared.Models.Catalog) :: any
local Mods = require(Shared.Models.Mods) :: any
local Panels = require(Shared.Models.Panels) :: any
local Trim = require(Shared.Models.Trim) :: any
local Skins = require(Shared.Models.Skins) :: any
local Climb = require(Shared.Climb) :: any
local Drive = require(script.Parent.Drive) :: any
local LeftCars = require(script.Parent.LeftCars)
local Guard = require(script.Parent.Guard)
local CarCall = require(Shared.CarCall) :: any
local Metro = require(Shared.Metro) :: any
local Landscape = require(Shared.Landscape) :: any

local GetIn = {}

-- Whether the player is in a race (a time trial or the Grand Prix; init.server sets it): no getting
-- out then (client/GetIn shows LEAVE RACE instead of EXIT).
GetIn.racing = function(_player: Player): boolean
	return false
end

-- How far from the car the avatar can be when it gets in (studs).
local REACH = 24
-- The townsfolk's cars: everyday cars only (no gem or special cars).
local EVERYDAY_MAX = 22000
-- No upgrades (the townsfolk's cars, or a save from before upgrades).
local STOCK = { engine = 0, turbo = 0, tires = 0, weight = 0 }

-- The uid of the car each player got in on foot.
local riding: { [Player]: string } = {}
-- When each player last called a car to them (os.clock()).
local called: { [Player]: number } = {}

local function everyday(id: string): boolean
	local c = data.carDef(id)
	return c ~= nil and c.id == id and not c.bucks and not c.parked and (c.price or 0) > 0 and c.price <= EVERYDAY_MAX
end

-- Whether a car wears mods or custom paint, whose shapes are in the car's own lazy mod pack.
local function hasExtras(car: any): boolean
	return car.uid ~= nil and ((type(car.mods) == "table" and #car.mods > 0) or Panels.key(car.panels) ~= "")
end

-- After Dark's Owl Violet (shared/AfterDark.GLOW, a rank's prize, server/AfterDark sets the
-- player's AfterDarkGlow): their underglow mod glows in it.
local function owlGlow(m: Model)
	local mod = m:FindFirstChild("Mod underglow")
	if not mod then
		return
	end
	local AD = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("AfterDark")) :: any
	local c = Color3.fromHex(AD.GLOW.color)
	-- (The glowing parts, whatever their material: bright, strong colours, not the dark housings;
	-- play-test 2026-12-24, the mod's glow comes as SmoothPlastic. Its lights too.)
	for _, d in mod:GetDescendants() do
		if d:IsA("BasePart") then
			local _, sat, val = d.Color:ToHSV()
			if d.Material == Enum.Material.Neon or (sat > 0.45 and val > 0.6) then
				d.Color = c
			end
		elseif d:IsA("Light") then
			(d :: any).Color = c
		end
	end
end

-- The car as the player sees it in town: theirs with paint, mods and all, or a plain painted one.
-- (player: whose it is, for their own touches: After Dark's underglow colour.)
local function build(car: any, player: Player?): Model?
	-- Its own shapes first (a pack that failed or is still queued would leave it a pile of boxes),
	-- and its mods' and custom paint's (otherwise a car called from the garage before the town
	-- drew it would wear its spoiler as a grey box).
	Builder.loadCar(car.model, 8)
	if hasExtras(car) then
		Builder.loadFor(car.model, 8)
	end
	local m = Builder.build(car.model)
	if not m then
		return nil
	end
	-- (And its door's, for getting out of it.)
	Builder.loadDoor(car.model)
	-- Which car it is, for the driver's own view of it (client/CarDrive turns its wheels).
	m:SetAttribute("Model", car.model)
	-- (Which of the player's cars it is, however it was handed over: GetIn.driven.)
	if type(car.uid) == "string" then
		m:SetAttribute("CarUid", car.uid)
	end
	-- Its PI (upgrades and mods included), which sets its top speed and pull (shared/CarFeel.tune).
	pcall(function()
		local def = data.carDef(car.model)
		if def then
			local up = if type(car.upgrades) == "table" then car.upgrades else {}
			local ups = {}
			for k in STOCK do
				ups[k] = if type(up[k]) == "number" then up[k] else 0
			end
			m:SetAttribute("PI", data.performance(def, ups, car.mods))
		end
	end)
	local job = Paint.jobOf(car)
	Paint.apply(m, job, if type(job.stripe) == "string" then Builder.build(`stripe:{car.model}`) else nil)
	if car.uid then
		pcall(function()
			Panels.apply(m, car.model, car.panels, job.finish, Builder.build)
			Trim.apply(m, car.model, car.trim, job.color)
			Paint.wearHat(m, car.model, car.hat, Builder.build)
			Mods.fit(m, car.model, car.mods, Builder.build)
			Skins.apply(m, car.skin, car.modSkin)
			if player and player:GetAttribute("AfterDarkGlow") == true then
				owlGlow(m)
			end
		end)
	end
	return m
end

-- A car still missing some shapes is swapped for the real one as soon as they're in.
local function whenBuilt(player: Player, character: Model, car: any, m: Model)
	if not Builder.boxed(m) then
		return
	end
	task.spawn(function()
		local deadline = os.clock() + 120
		while os.clock() < deadline and not (Builder.loadCar(car.model, 10) and (not hasExtras(car) or Builder.modsReady(car.model))) do
			if hasExtras(car) then
				Builder.loadFor(car.model, 10)
			end
			task.wait(5)
		end
		local now = character:FindFirstChild("Car")
		if now == m and Builder.complete(car.model) and (not hasExtras(car) or Builder.modsReady(car.model)) then
			local fresh = build(car, player)
			if fresh then
				Drive.set(player, fresh)
			end
		end
	end)
end

-- The uid of the player's own car they're driving now, if any.
function GetIn.riding(player: Player): string?
	return riding[player]
end

-- They're no longer in a car they got in by uid (an island rental took its place: server/
-- IslandRentals), so getting out parks nothing.
function GetIn.forget(player: Player)
	riding[player] = nil
end

-- The uid of the player's own car they're driving now, however they got it: got in on foot,
-- called, or handed over by DRIVE or a warp (init.server carFor, which doesn't mark riding).
function GetIn.driven(player: Player): string?
	if riding[player] then
		return riding[player]
	end
	local character = player.Character
	local m = character and character:FindFirstChild("Car")
	local uid = m and m:GetAttribute("CarUid")
	return if type(uid) == "string" then uid else nil
end

-- The car they're driving built again (a new paint job from a prize: shared/Story's Cruz Orange),
-- when it's still that car.
function GetIn.rebuild(player: Player, car: any)
	local character = player.Character
	if not character or GetIn.driven(player) ~= car.uid or not character:FindFirstChild("Car") then
		return
	end
	local ok, fresh = pcall(build, car, player)
	if ok and fresh then
		Drive.set(player, fresh)
	end
end

-- The same build for the DRIVE button's race car (init.server carFor): without its Model and PI
-- attributes the driver's view never turned its wheels and it drove at the stock speed.
GetIn.build = build

function GetIn.enter(player: Player, towns: any, spec: any): (boolean, string?)
	if type(spec) ~= "table" or typeof(spec.cf) ~= "CFrame" or type(spec.model) ~= "string" then
		return false, "bad car"
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (character and humanoid and root) or humanoid.Health <= 0 then
		return false, "no avatar"
	end
	if Drive.isDriving(player) then
		return false, "already driving"
	end
	local cf = spec.cf :: CFrame
	if (cf.Position - root.CFrame.Position).Magnitude > REACH then
		return false, "too far"
	end
	-- Which car: one of the player's own by uid, or a townsfolk car.
	local car: any = nil
	if type(spec.uid) == "string" and not string.find(spec.uid, "^visitor:") then
		local ok, save = pcall(function()
			return towns:save(player.UserId)
		end)
		for _, c in (ok and save and save.cars) or {} do
			if c.uid == spec.uid then
				car = c
			end
		end
		if not car then
			return false, "not your car"
		end
	else
		if not everyday(spec.model) then
			return false, "not a town car"
		end
		local color = if type(spec.color) == "string" and string.match(spec.color, "^#%x%x%x%x%x%x$") then spec.color else "#9e9e9e"
		car = { model = spec.model, color = color }
	end
	local m = build(car, player)
	if not m then
		return false, "no model"
	end
	-- (Its colour, for the fireworks launch pad's rocket: server/FireworksWatch.)
	if type(car.color) == "string" then
		player:SetAttribute("CarColor", car.color)
	end
	-- Stand the avatar where the car is, facing its nose (cars face +Z, avatars -Z), and drive off.
	local turn = select(2, cf:ToEulerAnglesYXZ())
	local up = humanoid.HipHeight + root.Size.Y / 2
	character:PivotTo(CFrame.new(cf.Position + Vector3.new(0, up + 0.1, 0)) * CFrame.Angles(0, turn + math.pi, 0))
	m:SetAttribute("Door", "in")
	-- (Where they sit in it: word of that reaches the others' screens later than the car does, client/OtherCars.)
	m:SetAttribute("At", root.CFrame)
	Drive.set(player, m)
	riding[player] = if type(spec.uid) == "string" then spec.uid else nil
	whenBuilt(player, character, car, m)
	return true, nil
end

-- The solid ground at (x, z) near the level `feet` (within CarCall.STEP), measured here on the
-- server, where the whole world is loaded. The ray starts STEP + 2 over the feet, never from the
-- height the client sent: a client spot measured before a road tile streamed in sits on whatever
-- lies under the road, and a ray from just over that would start inside the asphalt and miss it
-- (the car, and the player in it, ended up sunk in the road). nil: no ground at about that level.
-- `rise`: how far over the feet the ground may be (STEP when not given).
local function groundAt(x: number, z: number, feet: number, character: Model, rise: number?): number?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	params.RespectCanCollide = true
	local up = rise or CarCall.STEP
	local top = feet + up + 2
	local hit = workspace:Raycast(Vector3.new(x, top, z), Vector3.new(0, -(up + CarCall.STEP + 4), 0), params)
	if not hit or hit.Position.Y - feet > up or feet - hit.Position.Y > CarCall.STEP then
		return nil
	end
	return hit.Position.Y
end

-- Where a car at `cf` (nose along +Z) would stand: on the server's own ground there, with nothing
-- solid (a wall, a building, another player) in the box it would fill from just above the ground.
-- nil: no ground at the player's level, or no room.
local function roomAt(cf: CFrame, character: Model, feet: number, client: boolean?): CFrame?
	local p = cf.Position
	local y = groundAt(p.X, p.Z, feet, character)
	if not y then
		-- Velora City and the far land past the world's edge are built on each player's own
		-- client (client/Metro, Farmland, Horizon): the server has no ground or props there at all.
		-- So a spot the client sent from there (client: true) stands at the height it measured,
		-- about the player's level, and the client already checked the room (client/GetIn spotsNear).
		if client and (Metro.inside(p.X, p.Z) or math.max(math.abs(p.X), math.abs(p.Z)) > Landscape.REACH) and math.abs(p.Y - feet) <= CarCall.STEP then
			return CFrame.new(p) * cf.Rotation
		end
		return nil
	end
	local room = Vector3.new(CarCall.ROOM[1], CarCall.ROOM[2], CarCall.ROOM[3])
	local flat = CFrame.new(p.X, y, p.Z) * cf.Rotation
	local box = flat * CFrame.new(0, 1 + room.Y / 2, 0)
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = { character }
	overlap.RespectCanCollide = true
	if #workspace:GetPartBoundsInBox(box, room, overlap) > 0 then
		return nil
	end
	return flat
end

-- A clear spot for a car at `cf` (on the ground, nose along +Z) at about the level `feet`: the
-- spot on the server's own ground, or nil (no ground there, or something solid in the way).
function GetIn.clearSpot(cf: CFrame, character: Model, feet: number): CFrame?
	return roomAt(cf, character, feet)
end

-- Sits the player at `spot` (on the ground, nose along +Z), facing its nose, ready for a car.
function GetIn.standAt(character: Model, spot: CFrame)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (humanoid and root) then
		return
	end
	local turn = select(2, spot:ToEulerAnglesYXZ())
	local up = humanoid.HipHeight + root.Size.Y / 2
	root.AssemblyLinearVelocity = Vector3.zero
	character:PivotTo(CFrame.new(spot.Position + Vector3.new(0, up + 0.1, 0)) * CFrame.Angles(0, turn + math.pi, 0))
end

-- One of the player's own cars (by uid) brought to them on foot, at the first spot with room, with
-- them in it. Returns ok, or why not and (for "wait") the seconds left.
function GetIn.spawn(player: Player, towns: any, spec: any): (boolean, string?, number?)
	if type(spec) ~= "table" or type(spec.uid) ~= "string" or string.find(spec.uid, "^visitor:") then
		return false, "bad car", nil
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (character and humanoid and root) or humanoid.Health <= 0 then
		return false, "no avatar", nil
	end
	-- (Not mid-race: a car swapped in would leave the race car behind.)
	if GetIn.racing(player) then
		return false, "racing", nil
	end
	local now = os.clock()
	local left = CarCall.wait(called[player], now)
	if left > 0 then
		return false, "wait", left
	end
	local car: any = nil
	local ok, save = pcall(function()
		return towns:save(player.UserId)
	end)
	for _, c in (ok and save and save.cars) or {} do
		if c.uid == spec.uid then
			car = c
		end
	end
	if not car then
		return false, "not your car", nil
	end
	local here = root.Position
	local feet = here.Y - root.Size.Y / 2 - humanoid.HipHeight
	-- The spot as it stands on the server's own ground (the client's height is only a hint).
	local spot: CFrame? = nil
	CarCall.pick(spec.spots, function(cf: any): boolean
		if typeof(cf) ~= "CFrame" then
			return false
		end
		local p = (cf :: CFrame).Position
		-- Near the player, at about their level (not up on a roof).
		return p == p and (p - here).Magnitude <= CarCall.RANGE and math.abs(p.Y - feet) <= CarCall.STEP
	end, function(cf: CFrame): boolean
		spot = roomAt(cf, character :: Model, feet, true)
		return spot ~= nil
	end)
	if not spot then
		return false, "no room", nil
	end
	local m = build(car, player)
	if not m then
		return false, "no model", nil
	end
	if type(car.color) == "string" then
		player:SetAttribute("CarColor", car.color)
	end
	called[player] = now
	-- Sat in it where it pulled up, facing its nose (cars face +Z, avatars -Z).
	local turn = select(2, spot:ToEulerAnglesYXZ())
	local up = humanoid.HipHeight + root.Size.Y / 2
	root.AssemblyLinearVelocity = Vector3.zero
	character:PivotTo(CFrame.new(spot.Position + Vector3.new(0, up + 0.1, 0)) * CFrame.Angles(0, turn + math.pi, 0))
	Drive.set(player, m)
	riding[player] = spec.uid
	whenBuilt(player, character :: Model, car, m)
	return true, nil, nil
end

-- Out of the car on foot, beside it. Returns where the car was (nose along +Z) and its uid.
function GetIn.exit(player: Player, spec: any): (CFrame?, string?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (character and humanoid and root) or not Drive.isDriving(player) or GetIn.racing(player) then
		return nil, nil
	end
	local uid = riding[player]
	riding[player] = nil
	local up = humanoid.HipHeight + root.Size.Y / 2
	local here = root.CFrame
	local look = here.LookVector
	local feet = Vector3.new(here.Position.X, here.Position.Y - up, here.Position.Z)
	-- On the real ground (a car that ever ended up sunk in a road is parked, and you step out, on
	-- top of it; a road is about 2 studs deep, so no more than 3 up: never onto an awning).
	local carY = groundAt(feet.X, feet.Z, feet.Y, character, 3)
	if carY then
		feet = Vector3.new(feet.X, carY, feet.Z)
	end
	-- The car's nose is the way the avatar faced.
	local at = CFrame.lookAt(feet, feet - Vector3.new(look.X, 0, look.Z))
	local drove = character:FindFirstChild("Car")
	local id = drove and drove:GetAttribute("Model")
	if drove and drove:IsA("Model") and uid then
		LeftCars.keep(player, drove, here * CFrame.new(0, -up, 0) * CFrame.Angles(0, math.pi, 0), LeftCars.lie(at, type(spec) == "table" and spec.cf))
	end
	Drive.set(player, false)
	-- Out on the driver's side: by its door (Catalog.DOORS; a car faces +Z, so 1 is its left).
	local door = if type(id) == "string" and type(Catalog.DOORS) == "table" then Catalog.DOORS[id] else nil
	door = door or Climb.of(id) -- (or over its side)
	local side = Vector3.new(-look.Z, 0, look.X).Unit * (if door then -door.side else 1)
	local spot = feet + side * 7
	local outY = groundAt(spot.X, spot.Z, feet.Y, character, 3)
	if outY then
		spot = Vector3.new(spot.X, outY, spot.Z)
	end
	character:PivotTo(CFrame.lookAt(spot + Vector3.new(0, up + 0.1, 0), spot + Vector3.new(look.X, up + 0.1, look.Z)))
	return at, uid
end

function GetIn.start(towns: any)
	local remotes = ReplicatedStorage:WaitForChild("Cartopia")
	local remote = Instance.new("RemoteFunction")
	remote.Name = "GetIn"
	remote.Parent = remotes
	-- Every get in builds a car model here, so a script spamming enter/exit could lag the whole
	-- server: a few a second at most (far more than a player pressing E ever needs).
	local calls = Guard.bucket(3, 6)
	remote.OnServerInvoke = function(player: Player, op: any, spec: any)
		if not calls.allow(player, os.clock()) then
			return false, "slow down"
		end
		if op == "enter" then
			return GetIn.enter(player, towns, spec)
		elseif op == "exit" then
			local at, uid = GetIn.exit(player, spec)
			return at ~= nil, at, uid
		elseif op == "door" then
			-- Walked up to a car: its door's shapes (client/CarDoor), ready for when they get in.
			local id = type(spec) == "table" and spec.model
			if type(id) == "string" and (data.carDef(id) or (type(Catalog.DOORS) == "table" and Catalog.DOORS[id])) then
				Builder.loadDoor(id)
			end
			return true
		elseif op == "opening" or op == "stay" then
			local character = player.Character
			local car = character and character:FindFirstChild("Car")
			if car then
				car:SetAttribute("Door", if op == "opening" then "out" else nil)
			end
			return true
		elseif op == "gone" then
			LeftCars.drop(player)
			return true
		elseif op == "spawn" then
			return GetIn.spawn(player, towns, spec)
		end
		return false, "bad op"
	end
	Players.PlayerRemoving:Connect(function(player)
		riding[player] = nil
		called[player] = nil
		calls.forget(player)
	end)
end

return GetIn
