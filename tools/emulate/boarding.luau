--!nocheck
-- Another player getting in and out of a car, seen from your screen frame by frame (server/LeftCars,
-- client/OtherBoarding, client/CarDoor): the car's never missing nor drawn twice, the player's never
-- nowhere, the door swings and shuts, and the car stays where it was left.
--
--   rojo build -o build/place.rbxl && lune run tools/emulate/boarding.luau build/place.rbxl [car,...]
local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Instance, Vector3, CFrame = roblox.Instance, roblox.Vector3, roblox.CFrame

local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS, SSS = game:GetService("ReplicatedStorage"), game:GetService("ServerScriptService")
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
-- (Roblox lets a script touch a part that's been destroyed; Lune stops there.)
for _, name in { "CarDoor", "OtherBoarding", "CarDrive" } do
	Client[name].Source = string.gsub(Client[name].Source, ":Destroy%(%)", ".Parent = nil")
end
local Server = SSS.Server
Server.LeftCars.Source = string.gsub(string.gsub(Server.LeftCars.Source, "car%.PrimaryPart = nil", ""), ":Destroy%(%)", ".Parent = nil")
-- (Delays run at once in the emulator: the old car's going is timed below.)
local later = nil
_G.later = function(secs, fn)
	later = { t = secs, fn = fn }
end
Server.LeftCars.Source = string.gsub(Server.LeftCars.Source, "task%.delay", "_G.later")
Server.Drive.Source = string.gsub(Server.Drive.Source, "Driver%.seat, character, car, Drive%.SCALE", "_G.seat, character, car")
local seated = nil
_G.seat = function(character, car)
	seated = car
end
Emu.fakeMeshPacks(emu)
for _, m in emu.require(RS.Shared.Models.Meshes).MESHES do
	m.asset = if m.asset == 0 then 1 else m.asset
end
local Builder = emu.require(RS.Shared.Models.Builder)
Builder.loadMeshes(1)
Builder.previewMeshes = true

local Js = emu.require(RS.Shared.Game.__js)
Js.setClock(function()
	return 1760000000000
end)
local store = emu.require(RS.Shared.Game.store)
local towns = emu.require(Server.Towns).new(store, function()
	return 1760000000000
end)
towns:open(1, nil)
local remotes = Instance.new("Folder")
remotes.Name = "Cartopia"
remotes.Parent = RS
local GetIn = emu.require(Server.GetIn)
local LeftCars = emu.require(Server.LeftCars)
local Catalog = emu.require(RS.Shared.Models.Catalog)

local Players = game:GetService("Players")
local me = Instance.new("Player")
me.UserId = 3
me.Parent = Players
Players.LocalPlayer = me
local player = Instance.new("Player")
player.Name, player.UserId = "Other", 7
player.Parent = Players
local character, root = Instance.new("Model"), Instance.new("Part")
root.Name, root.Size, root.Transparency = "HumanoidRootPart", Vector3.new(2, 2, 1), 1
root.Parent = character
local torso = Instance.new("Part")
torso.Name, torso.Size = "UpperTorso", Vector3.new(2, 2, 1)
torso.Parent = character
local humanoid = Instance.new("Humanoid")
humanoid.Health, humanoid.HipHeight = 100, 2
humanoid.Parent = character
character.Parent, character.PrimaryPart = game.Workspace, root
player.Character = character
table.insert(Emu.players, player)
roblox.implementMethod("Workspace", "Raycast", function(_, origin, dir)
	return if dir.Y < 0 then { Position = Vector3.new(origin.X, 0, origin.Z), Normal = Vector3.yAxis or Vector3.new(0, 1, 0), Instance = game.Workspace } else nil
end)

local OtherCars, Boarding, CarDoor = emu.require(Client.OtherCars), emu.require(Client.OtherBoarding), emu.require(Client.CarDoor)
local Climb = emu.require(RS.Shared.Climb)
local Seat = emu.require(Server.Driver)
local person = require("./r15")
local rare = { tomahawk = true, masquerade = true }
local DT = 1 / 60
local function dim(d)
	local ok, v = pcall(function()
		return d.LocalTransparencyModifier
	end)
	return if ok and type(v) == "number" then v else 0
end
local function seen(m)
	local n = 0
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 0.9 and dim(d) < 0.5 and d.Name ~= "Hit" then
			n += 1
		end
	end
	return n
end
-- Where its windows are, on the whole.
local function glass(m)
	local s, n = Vector3.new(0, 0, 0), 0
	for _, d in m:GetChildren() do
		if d:IsA("BasePart") and d.Transparency > 0.05 and d.Transparency < 1 and d.Name ~= "Hit" then
			s += d.CFrame.Position
			n += 1
		end
	end
	return if n > 0 then s / n else nil
end
local function left()
	local f = game.Workspace:FindFirstChild("LeftCars")
	return f and f:GetChildren()[1]
end
local function middle(m)
	local s, n = Vector3.zero or Vector3.new(0, 0, 0), 0
	for _, d in m:GetChildren() do
		if tonumber(d.Name) and d:IsA("BasePart") then
			s += d.CFrame.Position
			n += 1
		end
	end
	return s / n
end
local problems = 0
local function check(ok, msg)
	if not ok then
		problems += 1
		print("  PROBLEM " .. msg)
	end
end

for _, id in string.split(process.args[2] or "civic,miata", ",") do
	print(id)
	local function stand(cf)
		character:SetAttribute("EmuPivoted", nil) -- (its pivot is its root's again)
		root.CFrame = cf
		torso.CFrame = cf
	end
	local cam = game.Workspace.CurrentCamera
	cam.CFrame = CFrame.lookAt(Vector3.new(14, 12, 30), Vector3.new(14, 0, 0))
	local spot = CFrame.new(14, 0, 0) * CFrame.Angles(0, math.pi / 2, 0)
	stand(CFrame.new(14, 3, 7))
	-- What the welds would do.
	local rel, car
	local function hold()
		for d, r in rel or {} do
			if not d.Anchored then
				d.CFrame = root.CFrame * r
			end
		end
	end
	local clock = 0
	local function frame(slow)
		local DT = slow or DT
		hold()
		OtherCars.step(DT)
		CarDoor._step(DT)
		clock += DT
		if later then
			later.t -= DT
			if later.t <= 0 then
				later.fn()
				later = nil
			end
		end
	end
	local entered = nil -- where they stood before
	local hasDoor, climb = Catalog.DOORS[id] ~= nil, Climb.of(id)
	if hasDoor then
		CarDoor.ready(id)
		for _ = 1, 5 do
			CarDoor.ready(id)
		end
		check(CarDoor.ready(id), "its door's shapes aren't in")
	end
	-- (A rare car: only its owner gets in it.)
	towns.save = function()
		return { cars = { { uid = "own", model = id, color = "#1e88e5", upgrades = {}, mods = {} } } }
	end
	-- `early`: the move of their avatar gets here this many frames before the car. `late`: or only after it.
	local late, place = 0, nil
	local function enter(early, after)
		local from = root.CFrame
		for f = 1, early or 0 do
			stand(CFrame.new(spot.Position + Vector3.new(0, 3, 0)) * CFrame.Angles(0, math.pi * 1.5, 0))
			frame()
			local copy = game.Workspace:FindFirstChild("GettingIn")
			check(dim(torso) > 0.5, `they stand inside the car {f} frames before they're in it`)
			check(copy and (copy.UpperTorso.CFrame.Position - from.Position).Magnitude < 0.1, `{f} frames before they're in it, they're not where they stood`)
		end
		local ok, why = GetIn.enter(player, towns, { uid = if climb or rare[id] then "own" else "visitor:local:1", model = id, color = "#1e88e5", cf = spot })
		assert(ok, why)
		car = character:FindFirstChild("Car")
		rel = {}
		for _, d in car:GetDescendants() do
			if d:IsA("WeldConstraint") then
				d.Enabled = true
			end
		end
		for _, d in car:GetDescendants() do
			if d:IsA("BasePart") then
				rel[d] = root.CFrame:ToObjectSpace(d.CFrame)
			end
		end
		torso.CFrame = root.CFrame
		entered = from
		place, late = middle(car), after or 0
		if late > 0 then
			-- (The car's put round them where they are for now.)
			place = { at = place, root = root.CFrame }
			stand(from)
			hold()
		else
			place = { at = place, root = root.CFrame }
		end
	end
	-- How far a person at the wheel is to the door's own side of the seat (studs), told by where its hinge is
	-- in the world. (They once slid out through the passenger's side: Studio 2026-12-29.)
	local seat, car0 = nil, nil
	local function doorward(m)
		local head = m and m:FindFirstChild("Head")
		local d = Catalog.DOORS[id]
		if climb and head then
			return (car0:PointToObjectSpace(head.CFrame.Position).X - Catalog.CABINS[id].hip.X * 0.8) * climb.side
		end
		if not head or not d or not seat then
			return 0
		end
		local frame = car:FindFirstChild("1").CFrame
		local hinge = nil
		for _, p in Catalog.MODELS[id] do
			local rest = CFrame.new(p[2] * 0.8, p[3] * 0.8, p[4] * 0.8, p[5], p[6], p[7], p[8]) * CFrame.Angles(0, if p[1] == "m" then math.pi else 0, 0)
			hinge = frame * rest:Inverse() * (d.hinge * 0.8)
			break
		end
		local to = (hinge - seat) * Vector3.new(1, 0, 1)
		local ahead = car0.LookVector
		to -= ahead * to:Dot(ahead)
		return (head.CFrame.Position - seat):Dot(to.Unit)
	end
	-- (Their driver arrives a little after the car, as in the game.)
	local function driver()
		if climb then
			local cab, at = Catalog.CABINS[id], root.CFrame * CFrame.new(0, -3, 0) * CFrame.Angles(0, math.pi, 0)
			local s, lean = Seat.scaleFor(person(1), cab, car:GetScale())
			local rig = person(s)
			Seat.place(rig, cab, car:GetScale(), at, lean)
			rig.Name = "Driver"
			rig:SetAttribute("Lean", lean)
			rig.Parent = car
			for _, d in rig:GetDescendants() do
				if d:IsA("BasePart") then
					rel[d] = root.CFrame:ToObjectSpace(d.CFrame)
					local w = Instance.new("WeldConstraint")
					w.Enabled = true
					w.Parent = d
				end
			end
			return rig
		end
		local rig, p = Instance.new("Model"), Instance.new("Part")
		rig.Name = "Driver"
		p.Name, p.Size, p.CFrame = "Head", Vector3.new(1, 1, 1), root.CFrame
		local w = Instance.new("WeldConstraint")
		w.Enabled = true
		w.Parent = p
		p.Parent = rig
		-- (Glasses: an accessory holds its part, and comes before or after the others as it likes.)
		local glasses, handle = Instance.new("Accessory"), Instance.new("Part")
		handle.Name, handle.Size, handle.CFrame = "Handle", Vector3.new(1, 0.3, 0.3), root.CFrame
		handle.Parent = glasses
		glasses.Parent = rig
		local w2 = Instance.new("WeldConstraint")
		w2.Enabled = true
		w2.Parent = handle
		rig.Parent = car
		rel[p], rel[handle] = CFrame.new(), CFrame.new()
		-- (No event fires in Lune: measured again as when more of a car comes.)
		return rig
	end
	local function run(what, old, driverAt, away)
		local windows = old and glass(old)
		local rig, opened, sat, most, wide = nil, 0, nil, 0, nil
		clock = 0
		for f = 1, 170 do
			if f == driverAt then
				rig = driver()
				OtherCars._again(player)
			end
			if away and f > away then
				stand(root.CFrame * CFrame.new(0, 0, -30 * DT))
			end
			if late > 0 and f == late then
				stand(place.root)
			end
			frame()
			if not away then
				local off = (middle(car) - place.at).Magnitude
				check(off < 0.5, string.format("%s: the car's %.1f studs from where it stands", what, off))
			end
			local figure = game.Workspace:FindFirstChild("GettingIn")
			if figure then
				check((figure.UpperTorso.CFrame.Position - entered.Position).Magnitude < 0.1, `{what}: their copy isn't where they stood at frame {f}`)
			end
			local pieces = 0
			for _, m in game.Workspace:GetChildren() do
				if m.Name == "CarDoor" then
					pieces = math.max(pieces, seen(m))
				end
			end
			if old and old.Parent and old == game.Workspace.LeftCars:GetChildren()[1] then
				-- (Glass hides the glass behind it, however faint: the new one's isn't to lie on the parked one's.)
				local new, was = glass(car), glass(old)
				if new and was and seen(old) > 3 then
					check(was.Y - new.Y > 1, string.format("%s: its windows hide the parked car's at frame %d (%.1f)", what, f, was.Y - new.Y))
				elseif new and seen(car) > 3 then
					windows = windows or new
					check((new - windows).Magnitude < 0.3, `{what}: its windows aren't back up at frame {f}`)
				end
			end
			local new, was = seen(car), if old and old.Parent then seen(old) else 0
			if old then
				check(new + was + pieces > 3, `{what}: no car to be seen at frame {f}`)
			end
			check(not (new > 3 and was > 3), `{what}: two cars at frame {f}`)
			check(not (figure and rig and seen(rig) > 0), `{what}: the player's there twice at frame {f}`)
			if rig and not figure then
				sat = sat or clock
				check(seen(rig) > 0, `{what}: nobody to be seen at frame {f}`)
			end
			opened += if pieces > 0 then 1 else 0
			if hasDoor and rig and not figure and not away and not wide then
				wide = Boarding._ajar(player)
				check(wide and wide >= 0.6, string.format("%s: they went through a door only %.2f open", what, wide or -1))
			end
			if rig and not away then
				seat, car0 = place.root.Position, place.root * CFrame.Angles(0, math.pi, 0)
				local by = doorward(rig)
				most = math.max(most, by)
				check(by > (if climb then -0.35 else -0.05), `{what}: they climb in from the wrong side at frame {f}`)
			end
		end
		check(not (hasDoor or climb) or away ~= nil or most > (if climb then climb.out * 0.8 - 1 else 1), `{what}: they never climbed in`)
		check(game.Workspace:FindFirstChild("GettingIn") == nil, `{what}: their copy's left behind`)
		-- (Sat a while, it's put up again, unseen, for when they get out.)
		local rest = game.Workspace:FindFirstChild("CarDoor")
		check(rest == nil or seen(rest) == 0, `{what}: the door's still up`)
		check(not hasDoor or away ~= nil or opened > 20, `{what}: the door never opened`)
		for _, d in car:GetDescendants() do
			if d:IsA("BasePart") and math.abs(dim(d)) > 0.01 then
				check(false, `{what}: {d.Name} is still out of sight`)
				break
			end
		end
		print(string.format("  %s: door seen %.2f s, in the seat at %.2f s", what, opened * DT, sat or -1))
	end
	-- (`none`: its door can't be put up. `soon`: out the moment they've stopped.)
	local function out(what, none, soon)
		car:SetAttribute("Door", "out")
		for _ = 1, if soon then 3 else 12 do
			frame()
		end
		local before = middle(car)
		-- (Word that they're standing beside it comes before word that they're out of it.)
		local here = root.CFrame
		-- (At once; a bit at a time, as Roblox smooths it; and on a slow computer: Studio, 2027-01-02.)
		for n, way in { { 1 }, { 0.2, 0.4, 0.6, 0.8, 1 }, { 1, slow = 0.09 } } do
			for f = 1, 5 do
				root.CFrame = here * CFrame.new(-7 * (way[f] or 1), 0, 0)
				frame(way.slow)
				local off = (middle(car) - before).Magnitude
				check(off < 0.35, string.format("%s: it went %.1f studs with them (%d)", what, off, n))
			end
			root.CFrame = here
			frame()
		end
		root.CFrame = place.root -- (Where the server has them, whatever got here.)
		seat, car0 = root.CFrame.Position, root.CFrame * CFrame.Angles(0, math.pi, 0)
		local at = GetIn.exit(player, {})
		if climb then
			check(car0:PointToObjectSpace(root.CFrame.Position).X * climb.side > 3, `{what}: stood on the wrong side of it`)
		end
		rel = nil
		torso.CFrame = root.CFrame
		check(left() == car, `{what}: the car didn't stay`)
		local opened, slid, far, big = 0, 0, 0, nil
		for f = 1, 110 do
			frame()
			if f == 1 then
				Boarding._came(car)
			end
			local twin = game.Workspace:FindFirstChild("LeavingCar")
			local n = seen(car)
			-- (Roblox draws it anew, taken off them: not to be counted on yet.)
			check(f > 20 or n == 0, `{what}: the car itself is to be seen already at frame {f}`)
			check(not (twin and seen(twin) > 0 and n > 0), `{what}: two cars at frame {f}`)
			n += if twin then seen(twin) else 0
			if f == 109 then
				check(twin == nil, `{what}: the copy of it is left behind`)
			end
			local up = game.Workspace:FindFirstChild("CarDoor")
			check(n + (if up then seen(up) else 0) > 3, `{what}: no car at frame {f}`)
			local ghost = game.Workspace:FindFirstChild("GettingOut")
			local a, b = ghost ~= nil and seen(ghost) > 0, torso.Transparency < 0.5 and dim(torso) < 0.5
			check(a or b, `{what}: nobody at frame {f}`)
			check(not (a and b), `{what}: they're there twice at frame {f}`)
			slid += if a then 1 else 0
			check(not (none and a), `{what}: they come out through it, shut, at frame {f}`)
			if a and hasDoor and up and doorward(ghost) > 0.3 then
				check(CarDoor._ajar(up) > 0.5, `{what}: they come out through a shut door at frame {f}`)
			end
			if a and climb then
				big = ghost.UpperTorso.Size.Y / torso.Size.Y
			end
			if a then
				local by = doorward(ghost)
				far = math.max(far, by)
				check(by > (if climb then -0.35 else -0.05), `{what}: they slide out of the wrong side at frame {f}`)
			end
			check((middle(car) - before).Magnitude < 0.35, string.format("%s: it moved %.2f studs at frame %d", what, (middle(car) - before).Magnitude, f))
			opened += if up then 1 else 0
		end
		check(none or not hasDoor or opened > 20, `{what}: the door never shut behind them`)
		check(none or not (hasDoor or climb) or far > (if climb then 4 else 1), `{what}: they never slid out`)
		check(none or not climb or big and math.abs(big - 1) < 0.06, string.format("%s: %.2f of their own size as they land", what, big or -1))
		check(none or slid > 10 and slid < (if hasDoor then 90 else 36), `{what}: getting out for {slid} frames`)
		check(game.Workspace:FindFirstChild("GettingOut") == nil, `{what}: their copy's left behind`)
		check(game.Workspace:FindFirstChild("CarDoor") == nil, `{what}: the door's still up`)
		check(car.Hit.CanCollide, `{what}: you'd walk through it`)
		print(string.format("  %s: door seen %.2f s more, car %.2f studs from where it was", what, opened * DT, (middle(car) - before).Magnitude))
		return at
	end
	for _ = 1, 5 do
		frame()
	end
	enter()
	run("in", nil, 10)
	out("out")
	local old = car
	stand(CFrame.new(14, 3, 7))
	for _ = 1, 15 do
		frame()
	end
	enter(4)
	run("in again", old, 10)
	LeftCars.drop(player)
	out("out again")
	old = car
	enter()
	run("in, straight off", old, 10, 14)
	GetIn.exit(player, {})
	LeftCars.drop(player)
	frame()
	-- (Their own move only gets here well after the car does, or not at all.)
	for _, n in { 3, 40, 1000 } do
		rel = nil
		stand(CFrame.new(14, 3, 7))
		for _ = 1, 50 do
			frame()
		end
		enter(0, n)
		run(`in, their move {n} frames later`, nil, 10)
		if n < 1000 then
			root.CFrame = place.root
			frame()
		end
		out(`out after that ({n})`)
		LeftCars.drop(player)
		frame()
	end
	check(left() == nil, "the car's still there")
	if hasDoor then
		-- (Out again the moment they've stopped, before its door's been put up; and with no room for one.)
		for _, how in { "soon", "none" } do
			stand(CFrame.new(14, 3, 7))
			rel = nil
			for _ = 1, 50 do
				frame()
			end
			enter()
			local others, other = CarDoor.others, CarDoor.other
			CarDoor.others = function()
				return 9
			end
			run("in once more", nil, 10)
			if how == "none" then
				CarDoor.other = function()
					return nil
				end
			end
			out(if how == "none" then "out, no door to open" else "out at once", how == "none", how == "soon")
			CarDoor.others, CarDoor.other = others, other
			LeftCars.drop(player)
			frame()
		end
		-- (Its door's shapes only come once the car's there.)
		stand(CFrame.new(14, 3, 7))
		rel = nil
		for _ = 1, 50 do
			frame()
		end
		local real = CarDoor.ready
		CarDoor.ready = function(x)
			return clock > 0.7 and real(x)
		end
		clock = 0
		enter()
		run("in, door late", nil, 10)
		CarDoor.ready = real
		GetIn.exit(player, {})
		LeftCars.drop(player)
		frame()
	end
end
if problems > 0 then
	error(`boarding: {problems} problems`)
end
print("boarding: ok")
