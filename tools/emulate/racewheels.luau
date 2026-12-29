--!nocheck
-- Every kart in a race turns its wheels (Kegan, 2026-12-28: "Wheels aren't spinning"): the player's
-- and the rivals', at the speed they're going, in every mode that draws karts, the arcade's cars, and the ones pulling into the town's shops.
--
--   rojo build -o build/place.rbxl && lune run tools/emulate/racewheels.luau build/place.rbxl
--
-- Each car is driven 40 studs along a bend, a frame at a time, the way its mode moves it, and its
-- wheels must have rolled that far round their own rims.

local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Vector3, CFrame, Instance = roblox.Vector3, roblox.CFrame, roblox.Instance

local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local steps = {}
Emu.onBind = function(_, name, _, fn)
	steps[name] = fn
end
Emu.onUnbind = function(_, name)
	steps[name] = nil
end
game.Workspace.CurrentCamera.ViewportSize = roblox.Vector2.new(1280, 800)
local player = Instance.new("Player")
player.Name = "Player1"
player.UserId = 1
Instance.new("PlayerGui").Parent = player
local players = game:GetService("Players")
players.LocalPlayer = player
player.Parent = players
Emu.fakeMeshPacks(emu)
local Builder = emu.require(RS.Shared.Models.Builder)
Builder.loadMeshes(1)
pcall(Builder.useLibrary, 1)
local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local Wheels = emu.require(RS.Shared.Models.Wheels)
local data = emu.require(RS.Shared.Game.data)
local Catalog = emu.require(RS.Shared.Models.Catalog)

-- The library the scenes copy their cars from.
local library = Instance.new("Folder")
library.Name = "ModelLibrary"
local cars = Instance.new("Folder")
cars.Name = "Cars"
cars.Parent = library
library:SetAttribute("Ready", true)
library.Parent = RS
local remotes = Instance.new("Folder")
remotes.Name = "Cartopia"
for name, class in { Act = "RemoteFunction", Race = "RemoteFunction", Crate = "RemoteFunction", Meshes = "RemoteFunction", Social = "RemoteFunction", WebLink = "RemoteFunction", Town = "RemoteEvent", LevelPicture = "RemoteEvent", Kart = "RemoteEvent" } do
	local r = Instance.new(class)
	r.Name = name
	r.Parent = remotes
end
remotes.Parent = RS
local ids = {}
for _, def in data.CARS do
	if (Catalog.WHEELS or {})[def.id] and #ids < 40 then
		local m = Builder.build(def.id)
		if m then
			m.Name = def.id
			m.Parent = cars
			table.insert(ids, def.id)
		end
	end
end
assert(#ids >= 20, `only {#ids} cars with wheels to try`)

local bad = 0
local function check(name, model, id, at, move, stays)
	-- A wheel piece, where it sits in the car, before and after.
	local piece
	for _, n in Catalog.WHEELS[id] do
		piece = piece or model:FindFirstChild(tostring(n))
	end
	if not piece then
		print(`{name} {id}: no wheel piece`)
		bad += 1
		return
	end
	local DT, SPEED, TURN = 1 / 60, 60, 0.3
	local cf, rig = at, nil
	move(cf, DT)
	local from = cf:ToObjectSpace(piece.CFrame)
	local rolled = 0
	for _ = 1, 40 do
		if not stays then
			cf = cf * CFrame.new(0, 0, SPEED * DT) * CFrame.Angles(0, TURN * DT, 0)
		end
		rig = move(cf, DT)
		rolled += SPEED * DT
	end
	local to = cf:ToObjectSpace(piece.CFrame)
	local turned = math.acos(math.clamp(from.UpVector:Dot(to.UpVector), -1, 1))
	local want = rig and rolled / rig.radius
	-- Round its own hub: the wheel hasn't swung out of its arch.
	local out = Vector3.new(0, to.Y - from.Y, to.Z - from.Z).Magnitude
	if rig and out > rig.radius * 0.12 then
		print(`{name} {id}: its wheel moved {string.format("%.2f", out)} studs off its hub`)
		bad += 1
	end
	-- (Folded into half a turn, as an angle between two directions is.)
	local folded = want and math.abs((want + math.pi) % (2 * math.pi) - math.pi)
	if not rig or math.abs(turned - folded) > 0.25 then
		print(`{name} {id}: its wheels turned {string.format("%.2f", turned)} rad, not {folded and string.format("%.2f", folded) or "?"}`)
		bad += 1
	end
end

local KartWorld = emu.require(client.KartWorld)
local Kit = emu.require(client.ArcadeKit)
local StarKit = emu.require(client.ArcadeGames.StarKit)
local folder = Instance.new("Folder")
folder.Parent = game.Workspace
for _, id in ids do
	local v = KartWorld.kart({ model = id, color = "#1e6fd0" }, folder)
	check("kart", v.model, id, CFrame.new(0, 5, 0), function(cf, dt)
		v.model:PivotTo(cf)
		return Wheels.roll(v.model, nil, cf, dt)
	end)
	local m = Kit.car({ model = id, color = "#1e6fd0" }, 1.6, 0.9, folder)
	check("scene car", m, id, CFrame.new(0, 5, 0), function(cf, dt)
		m:PivotTo(cf)
		return Wheels.roll(m, nil, cf, dt)
	end)
	-- The road sliding past under a car that stays put.
	local still = Kit.car({ model = id, color = "#1e6fd0" }, 1.6, 0.9, folder)
	check("rolling road", still, id, CFrame.new(0, 5, 0), function(cf, dt)
		still:PivotTo(cf)
		return Wheels.rollAt(still, nil, cf, dt, 60)
	end, true)
	-- The pit stop's and the car wash's cars.
	local star = StarKit.car({ model = id, color = "#1e6fd0" }, 16, folder)
	check("pit car", star.model, id, CFrame.new(0, 5, 0), function(cf)
		StarKit.place(star, cf)
		return star
	end)
end

-- The town's shops (client/Centres/Kit): a car growing into view as it pulls in, then rolling at
-- full size, then backing out; then the garage's own customer, in to its lift and back out.
do
	local Shop = emu.require(client.Centres.Kit)
	local function pieceOf(model, id)
		for _, n in Catalog.WHEELS[id] or {} do
			local p = model:FindFirstChild(tostring(n))
			if p then
				return p
			end
		end
		return nil
	end
	-- How far the wheel turned (forwards is positive) between two of its places in the car.
	local function turn(a, b)
		local v = (b * a:Inverse()).UpVector
		return math.atan2(v.Z, v.Y)
	end
	local tried = 0
	for i = 1, 30 do
		local car = Shop.car(folder, i)
		local piece = car and pieceOf(car.model, car.id)
		if not piece then
			continue
		end
		tried += 1
		local z, was, rolled, want = 0, nil, 0, 0
		local hub
		for n = 1, 90 do
			local step = if n <= 60 then 0.1 else -0.1
			local show = math.min(1, n / 20)
			z += step
			local cf = CFrame.new(3, 5, z)
			local list, cfs = {}, {}
			Shop.place(car, cf, show, list, cfs)
			for j, p in list do
				p.CFrame = cfs[j]
			end
			local now = cf:ToObjectSpace(piece.CFrame)
			if was then
				rolled += turn(was, now)
				want += step / (car.rig.radius * show)
			end
			if n == 20 then
				hub = now.Position
			elseif n > 20 and (now.Position - hub).Magnitude > car.rig.radius * 0.24 then
				print(`shop car {car.id}: its wheel came off its hub`)
				bad += 1
				break
			end
			was = now
		end
		if math.abs(rolled - want) > 0.05 then
			print(`shop car {car.id}: its wheels turned {string.format("%.2f", rolled)} rad, not {string.format("%.2f", want)}`)
			bad += 1
		end
	end
	assert(tried >= 10, `only {tried} shop cars with wheels to try`)

	local BizGarage = emu.require(client.BizGarage)
	local seen = 0
	for seed = 1, 6 do
		local pl = { frame = CFrame.new(0, 0, 500), spot = { seed = seed } }
		BizGarage.build(pl, { name = "Torque Town" }, folder, true)
		BizGarage.update(pl, { open = true, order = { "wing" }, waiting = 1 })
		local g = pl.garage
		local function drive(seconds)
			local far, spun, was, at = 0, 0, nil, nil
			for _ = 1, seconds * 30 do
				BizGarage.step(pl, 0, 1 / 30)
				local piece = g.car and pieceOf(g.car.model, g.car.id)
				if not piece then
					was = nil
					continue
				end
				local cf = g.car.model:GetPivot()
				local now = cf:ToObjectSpace(piece.CFrame)
				if was then
					far += cf:ToObjectSpace(at).Position.Z * -1
					spun += turn(was, now)
				end
				was, at = now, cf
			end
			return far, spun
		end
		if pieceOf(g.car.model, g.car.id) then
			seen += 1
			local id = g.car.id
			local far, spun = drive(5)
			BizGarage.update(pl, { open = true, order = {}, waiting = 0 })
			local back, unspun = drive(6)
			if seen == 1 then
				print(`garage {id}: in {string.format("%.1f", far)} studs, wheels {string.format("%.1f", spun)} rad; out {string.format("%.1f", back)}, {string.format("%.1f", unspun)}`)
			end
			if far < 5 or spun < 1 or back > -5 or unspun > -1 then
				print(`garage {id}: its wheels don't turn with it`)
				bad += 1
			end
		end
	end
	assert(seen > 0, "no garage car with wheels to try")
end

-- A real kart race (client/KartRun), the player's kart on the AI's line: every kart in the field.
do
	local KartRun = emu.require(client.KartRun)
	local gui = Instance.new("ScreenGui")
	gui.Parent = player
	local root = Instance.new("Frame")
	root.Parent = gui
	local field = {}
	for i = 1, 6 do
		field[i] = { name = `Racer {i}`, model = ids[i * 3], color = "#1e6fd0", pi = 40, ai = i > 1 }
	end
	KartRun.autopilot = true
	KartRun.run({ gui = root, close = function() end }, { track = 2, reverse = false, field = field, seed = 7, rules = {}, title = "Test", laps = 3 }, function() end, function() end)
	local step = assert(steps.KartRun, "the kart race never started")
	local function wheels()
		local out = {}
		for _, d in game.Workspace.KartCircuit.KartRace:GetChildren() do
			local id = d:IsA("Model") and d:GetAttribute("WheelsOf")
			local w = id and d:FindFirstChild(tostring(Catalog.WHEELS[id][1]))
			if w then
				table.insert(out, { id = id, at = d:GetPivot().Position, up = d:GetPivot():ToObjectSpace(w.CFrame).UpVector })
			end
		end
		return out
	end
	for _ = 1, 420 do
		step(1 / 60)
	end
	local before = wheels()
	step(1 / 60)
	local after = wheels()
	assert(#before == #field, `{#before} karts with wheels, not {#field}`)
	for i, b in before do
		local moved = (after[i].at - b.at).Magnitude
		local turned = math.acos(math.clamp(b.up:Dot(after[i].up), -1, 1))
		print(`kart race {b.id}: moved {string.format("%.2f", moved)} studs in a frame, wheels turned {string.format("%.2f", turned)} rad`)
		if moved < 0.2 or turned < 0.05 then
			bad += 1
		end
	end
	if process.env.SHOT then
		local fs, serde, Gui = require("@lune/fs"), require("@lune/serde"), require("./gui")
		for n = 1, 3 do
			local parts = {}
			for _, d in game.Workspace.KartCircuit:GetDescendants() do
				if d:IsA("BasePart") and d.Transparency < 1 then
					table.insert(parts, Gui.partOf(d))
				end
			end
			local cf = game.Workspace.CurrentCamera.CFrame
			local at = cf.Position + cf.LookVector * 50
			fs.writeFile(`build/racewheels-{n}.json`, serde.encode("json", { parts = parts }))
			fs.writeFile(`build/racewheels-{n}-cam.json`, serde.encode("json", { from = { cf.X, cf.Y, cf.Z }, at = { at.X, at.Y, at.Z }, fov = 40 }))
			step(1 / 60)
		end
	end
end
-- A fast wheel's blur (client/MotionBlur) stays on its wheel: traffic is moved after the blur's own
-- step in a frame, and discs placed by that step stood a frame behind, beside the door.
do
	local Blur = emu.require(client.MotionBlur)
	Blur.start()
	for i = 1, 6 do
		local m = Kit.car({ model = ids[i], color = "#1e6fd0" }, 1.6, 0.9, folder)
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				d.LocalTransparencyModifier = 0
			end
		end
		local cf, rig = CFrame.new(0, 5, 400 * i), nil
		for _ = 1, 4 do
			Blur._step()
			cf = cf * CFrame.new(0, 0, 90 / 60)
			m:PivotTo(cf)
			rig = Wheels.roll(m, nil, cf, 1 / 60)
		end
		local e = rig and Blur._entries[rig]
		if not e or not e.discs or not e.discsOn then
			print(`blur {ids[i]}: no discs at 90 studs a second`)
			bad += 1
			continue
		end
		for _, d in e.discs do
			local off = (cf:ToObjectSpace(d.rim.CFrame).Position - d.centre) * Vector3.new(0, 1, 1)
			if off.Magnitude > 0.05 then
				print(`blur {ids[i]}: a disc is {string.format("%.2f", off.Magnitude)} studs off its wheel`)
				bad += 1
			end
		end
	end
end
print(`{#ids} cars, {bad} problem(s)`)
if bad > 0 then
	error("still wheels", 0)
end
