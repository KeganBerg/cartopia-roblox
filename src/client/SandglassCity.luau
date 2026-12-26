--!strict
-- Sandglass City on the player's screen (shared/SandglassCity has the rooms and the rules,
-- server/Sandglass checks and keeps each one done; client/Sandglass has the desert half and brings
-- you in at the gate). Built only while you're in it, the room you're in and the ones either side,
-- and let go when you leave:
--
--   street  the carved signs to remember
--   hall    stones that sink under you; into the sand puts you back on the last solid floor
--   court   sixteen mirrors to turn (E), the sunbeam running where they send it
--   rings   three turning stones (E), a ring each; the right signs bring out a stair
--   vault   the Dune Wraith on its plinth; taking it turns the hourglass
--   run     90 seconds up the way out, the sand coming on behind you

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Sand = require(Shared:WaitForChild("Sandglass")) :: any
local City = require(Shared:WaitForChild("SandglassCity")) :: any
local DayNight = require(script.Parent.DayNight) :: any
local Kit = require(script.Parent.SandKit) :: any
local Ui = require(script.Parent.Ui) :: any
local Motion = require(script.Parent.Motion) :: any

local Client = {}

local player = Players.LocalPlayer
local toast, sfx = Kit.toast, Kit.sfx
local BUDGET = 90 -- pieces built between breaths

-- Each room's light: warm and dim, its lamps, braziers and beams doing the rest. (No shine off the
-- gold, hardly any sky in the stone: pale sandstone burns out easily.)
local function look(ambient: string, exposure: number, fog: string, near: number, far: number): any
	return { ambient = Color3.fromHex(ambient), brightness = 0, exposure = exposure, bloom = 0.15, threshold = 1.9, saturation = 0, contrast = 0.12, diffuse = 0.2, specular = 0.1, fog = Color3.fromHex(fog), fogStart = near, fogEnd = far }
end
local LIGHTS = {
	street = look("#5f574f", 0, "#1d1610", 90, 330),
	hall = look("#645a50", -0.05, "#241b12", 90, 320),
	court = look("#6b6157", -0.05, "#231c14", 100, 360),
	rings = look("#625950", -0.05, "#1d1610", 90, 320),
	vault = look("#675c50", -0.1, "#2a2014", 110, 380),
	run = look("#665849", 0, "#2b1f13", 60, 230),
}
local ICONS = { street = "⏳", hall = "⌛", court = "🪞", rings = "🌙", vault = "👑", run = "🏃" }

-- What to do in each, said once as you first walk in (until it's done).
local HINTS = {
	street = { "gate", "Three signs are carved in this city. Remember them! 👀" },
	hall = { "hall", "The stones sink under you. Keep moving! ⌛" },
	court = { "court", "Climb to the top mirror and send the sunbeam down to the gate 🪞" },
	rings = { "rings", "Turn each ring until its carved sign is at the top 🌙" },
	vault = { "out", "Take the prize, then run for your life! 👑" },
}

local S = Sand.decode(nil)
local event: RemoteEvent? = nil
local function ask(action: string, a: any?)
	if event then
		event:FireServer(action, a)
	end
end
local function now(): number
	return workspace:GetServerTimeNow()
end
local function origin(): CFrame
	return CFrame.new(City.AT.x, City.AT.y, City.AT.z)
end
local function at(u: number, y: number, v: number): CFrame
	return CFrame.new(City.AT.x + u, City.AT.y + y, City.AT.z + v)
end
local function v3(s: any): Vector3
	return Vector3.new(s.x, s.y, s.z)
end
local function prompt(parent: Instance, name: string, cf: CFrame, action: string, object: string, reach: number): ProximityPrompt
	return Kit.prompt(Kit.anchor(parent, name, cf.X, cf.Y, cf.Z), action, object, reach)
end

function Client.here(): boolean
	local _, root = Kit.body()
	local p = root and root.Position
	return p ~= nil and City.inside(p.X, p.Y, p.Z)
end

-- ---- Rooms --------------------------------------------------------------------------------------------

type Room = { id: string, model: Model, parts: { any }, ready: boolean, d: any }
local rooms: { [string]: Room } = {}
local shell: Model? = nil
local states: { number } = City.startStates() -- the mirrors, as you've left them
local ringAt: { number } = { 1, 1, 1 } -- the sign each ring shows at the top
local running = false -- the escape's on
local runFrom = 0

local function leave(words: string?)
	Kit.move(Sand.GATE_OUT, { colour = "#f0d6a4", words = words })
end

-- A rope ladder down from the light above, at each room's way in: back up to the desert.
local function ladder(m: Model, u: number, v: number)
	local list = {}
	for _, sx in { -1, 1 } do
		table.insert(list, { n = "RopeSide", s = "Cylinder", u = sx * 0.9, y = 12, v = 0, w = 24, h = 0.22, d = 0.22, c = "#cdb07a", m = "Fabric", rz = math.pi / 2 })
	end
	for k = 0, 13 do
		table.insert(list, { n = "RopeRung", s = "Cylinder", u = 0, y = 1 + k * 1.7, v = 0, w = 2, h = 0.28, d = 0.28, c = "#8b6a44", m = "Wood" })
	end
	table.insert(list, { n = "RopeLight", s = "Cylinder", u = 0, y = 12, v = 0, w = 24, h = 4.6, d = 4.6, c = "#fff0c9", m = "Neon", rz = math.pi / 2, t = 0.93 })
	table.insert(list, { n = "RopeRing", s = "Cylinder", u = 0, y = 0.12, v = 0, w = 0.2, h = 5, d = 5, c = Sand.C.gold, m = "Metal", rz = math.pi / 2 })
	table.insert(list, { n = "RopeRingIn", s = "Cylinder", u = 0, y = 0.16, v = 0, w = 0.2, h = 4.4, d = 4.4, c = Sand.C.stone, m = "Sandstone", rz = math.pi / 2, light = { range = 20, brightness = 0.4, colour = "#fff0c9" } })
	Kit.parts(list, at(u, 0, v), m)
	prompt(m, "RopeUp", at(u, 3, v), "Climb out", "Rope Ladder", 8).Triggered:Connect(function()
		sfx("click")
		leave()
	end)
end

local function tagged(list: { any }, tag: string): { any }
	local out = {}
	for _, b in list do
		if b.tag == tag then
			table.insert(out, b)
		end
	end
	return out
end

-- Grains running down a sand stream.
local function stream(b: any)
	local p = b.part :: BasePart
	local e = Instance.new("ParticleEmitter")
	e.Name = "Grains"
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(Color3.fromHex("#f0d3a0"))
	e.Size = NumberSequence.new(1.6, 2.6)
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(0.9, 1.4)
	e.Speed = NumberRange.new(0, 0.5)
	e.Acceleration = Vector3.new(0, -26, 0)
	e.Rate = 9
	e.LightInfluence = 0.7
	e.Parent = p
end

local BUILD: { [string]: (r: Room) -> () } = {}

function BUILD.street(r)
	local L = City.LEAVE
	prompt(r.model, "StairUp", CFrame.new(L.x, L.y + 2, L.z), "Climb out", "The Gate", 12).Triggered:Connect(function()
		sfx("click")
		leave()
	end)
end

function BUILD.hall(r)
	r.d.tiles = {}
	for i, t in City.TILES do
		local f = at(t.u, 0, t.v)
		local list = Kit.parts(City.tilePieces(t), f, r.model)
		table.insert(r.d.tiles, { pad = { x = f.X, y = f.Y, z = f.Z, yaw = 0, w = t.w, d = t.d }, loose = Kit.loose(list, f, t.hold, City.BACK, 14) })
		if i % 6 == 0 then
			task.wait()
		end
	end
	ladder(r.model, 12, 157)
end

-- The court's beam: one bright bar a stretch, with a wide soft one round it.
local function drawBeam(r: Room)
	local d = r.d
	local segs, through = City.trace(states)
	d.beams = d.beams or {}
	for i = 1, math.max(#segs, #d.beams) do
		local pair = d.beams[i]
		local s = segs[i]
		if s and not pair then
			pair = {}
			for k = 1, 2 do
				local p = Kit.anchor(r.model, "SunBeam", 0, 0, 0)
				p.Shape = Enum.PartType.Cylinder
				p.Material = Enum.Material.Neon
				p.Color = Color3.fromHex(if k == 1 then "#fff3cf" else "#ffc96b")
				p.Transparency = if k == 1 then 0.05 else 0.78
				pair[k] = p
			end
			pair[3] = Kit.glow(pair[1], "#ffd98f", 22, 0.5)
			d.beams[i] = pair
		end
		if s then
			local a, b = at(s[1][1], s[1][2], s[1][3]).Position, at(s[2][1], s[2][2], s[2][3]).Position
			local len = (b - a).Magnitude
			local cf = CFrame.lookAt((a + b) / 2, b, if math.abs((b - a).Unit.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis) * CFrame.Angles(0, math.pi / 2, 0)
			for k = 1, 2 do
				pair[k].Size = Vector3.new(len, if k == 1 then 0.5 else 1.5, if k == 1 then 0.5 else 1.5)
				pair[k].CFrame = cf
				pair[k].Parent = r.model
			end
		elseif pair then
			pair[1].Parent, pair[2].Parent = nil, nil
		end
	end
	for _, b in d.eye or {} do
		b.part.Material = if through then Enum.Material.Neon else Enum.Material.Glass
		b.part.Color = Color3.fromHex(if through then "#ffd36b" else "#5a4630")
	end
	return through
end

function BUILD.court(r)
	local d = r.d
	d.eye = tagged(r.parts, "eye")
	d.gate = Kit.parts(City.gateLeaves(382), origin(), r.model)
	d.gateK = if S.have.court then 1 else 0
	if S.have.court and not select(2, City.trace(states)) then
		states = City.readStates(City.SOLVED) :: { number }
	end
	d.mirrors = {}
	for k, m in City.MIRRORS do
		local u, y, v = City.node(m.floor, m.col, m.row)
		local f = at(u, y - 4.2, v)
		local list = Kit.parts(City.mirrorPieces(), f, r.model)
		local p = prompt(r.model, "Mirror", f * CFrame.new(0, 3.2, 0), "Turn", "Sun Mirror", 9)
		local e = { frame = f, turn = tagged(list, "turn"), yaw = (states[k] - 1) * math.pi / 2, prompt = p }
		p.Triggered:Connect(function()
			if S.have.court then
				return
			end
			states[k] = states[k] % 4 + 1
			Kit.play("equip", 0.8, 0.35)
			d.turning = os.clock()
			if drawBeam(r) then
				ask("court", City.packStates(states))
			end
		end)
		table.insert(d.mirrors, e)
		if k % 3 == 0 then
			task.wait()
		end
	end
	drawBeam(r)
	ladder(r.model, 12, 302)
end

function BUILD.rings(r)
	local d = r.d
	local R = City.RING_AT
	if S.have.rings then
		ringAt = City.answer(player.UserId)
	end
	d.rings = {}
	for k = 1, 3 do
		local f = at(R.u, R.y, R.v)
		local a = (ringAt[k] - 1) * math.pi / 4
		d.rings[k] = { frame = f, angle = a, want = a, list = Kit.parts(City.ringPieces(k), f * CFrame.Angles(0, 0, a), r.model) }
		for _, b in d.rings[k].list do
			-- (Built already turned: its places are kept as they are at rest.)
			b.rest = f:ToObjectSpace(b.part.CFrame)
			b.rest = CFrame.Angles(0, 0, -a) * b.rest
		end
		task.wait()
		local q = City.RING_PEDESTAL[k]
		local p = prompt(r.model, "Turnstone", at(q[1], 4, q[2]), "Turn", `{({ "Outer", "Middle", "Inner" })[k]} Ring`, 8)
		p.Triggered:Connect(function()
			if S.have.rings then
				return
			end
			ringAt[k] = ringAt[k] % #City.SIGNS + 1
			d.rings[k].want += math.pi / 4
			Kit.play("bulldoze", 0.7, 0.25)
			if City.ringsRight(player.UserId, table.concat(ringAt, "")) then
				task.delay(0.9, function()
					ask("rings", table.concat(ringAt, ""))
				end)
			end
		end)
	end
	d.door = Kit.parts(City.ringDoor(), at(0, 0, R.v), r.model)
	d.stair = Kit.parts(City.ringStair(), origin(), r.model)
	d.open = if S.have.rings then 1 else 0
	local W = City.RING_WAY
	local p = prompt(r.model, "RingWay", CFrame.new(W.x, W.y + 3, W.z), "Step through", "Hourglass Vault", 9)
	p.Triggered:Connect(function()
		sfx("click")
		Kit.move(City.START.vault, { colour = "#2a1a0c", ensure = function()
			Client._ensure("vault")
		end })
	end)
	d.way = p
	ladder(r.model, 12, 391)
end

-- The prize on its plinth.
local function showCar(r: Room)
	local ok, err = pcall(function()
		local Arcade = require(script.Parent.ArcadeKit) :: any
		local m = Arcade.car({ model = "dunewraith", color = "#c9995a" }, 13, nil, r.model)
		-- (Until its model is in the game, ArcadeKit draws a plain box: show nothing instead.)
		local n = 0
		for _, q in m:GetDescendants() do
			if q:IsA("BasePart") then
				n += 1
				q.CastShadow = false
			end
		end
		if n < 3 then
			m:Destroy()
			return
		end
		m:PivotTo(Kit.frame(City.CAR))
		r.d.car = m
	end)
	if not ok then
		warn("Sandglass City: the Dune Wraith on show:", err)
	end
end

function BUILD.vault(r)
	local d = r.d
	local H = City.HOURGLASS
	d.glassAt = at(H.u, H.y, H.v)
	d.glass = Kit.parts(City.glassPieces(), d.glassAt, r.model)
	d.turn = if running or S.have.out then 1 else 0
	for _, b in d.glass do
		if b.tag == "lower" then
			d.oldSand = b
		end
	end
	-- (The new heap, growing in the bottom bulb once it's turned.)
	local heap = Instance.new("Part")
	heap.Name = "GlassHeap"
	heap.Anchored, heap.CanCollide, heap.CanTouch, heap.CanQuery = true, false, false, false
	heap.CastShadow = false
	heap.Material = Enum.Material.Sand
	heap.Color = Color3.fromHex(Sand.C.sand)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = heap
	heap.Size = Vector3.new(0.1, 0.1, 0.1)
	heap.Transparency = 1
	heap.Parent = r.model
	d.heap = heap
	-- The side door: a slab of carved stone, down once the way out's yours.
	local door: { any } = {
		{ n = "WayDoor", s = "Block", u = 0, y = 7.4, v = 0, w = 1.4, h = 14.8, d = 13.8, c = Sand.C.stoneDark, m = "Sandstone", solid = true },
		{ n = "WayDoorIn", s = "Block", u = -0.2, y = 7.4, v = 0, w = 1.4, h = 13, d = 12, c = Sand.C.stone, m = "Sandstone" },
		{ n = "WayDoorSun", s = "Cylinder", u = -0.9, y = 8.4, v = 0, w = 0.4, h = 4.6, d = 4.6, c = Sand.C.gold, m = "Metal" },
		{ n = "WayDoorSunIn", s = "Cylinder", u = -1.1, y = 8.4, v = 0, w = 0.3, h = 3, d = 3, c = Sand.C.sun, m = "Neon" },
	}
	for k = 0, 7 do
		local a = k * math.pi / 4
		table.insert(door, { n = "WayDoorRay", s = "Block", u = -0.95, y = 8.4 + math.cos(a) * 3.5, v = math.sin(a) * 3.5, w = 0.3, h = 1.6, d = 0.6, c = Sand.C.gold, m = "Metal", rx = a })
	end
	for _, y in { 2, 3.1, 13.4 } do
		table.insert(door, { n = "WayDoorBand", s = "Block", u = -0.95, y = y, v = 0, w = 0.2, h = 0.4, d = 11, c = if y == 3.1 then Sand.C.teal else Sand.C.gold, m = if y == 3.1 then "SmoothPlastic" else "Metal" })
	end
	d.doorAt = at(39.6, 0, 522)
	d.door = Kit.parts(door, d.doorAt, r.model)
	d.doorK = if running or S.have.out then 1 else 0
	-- The sand coming up through the floor once it's begun.
	local flood = Instance.new("Part")
	flood.Name = "VaultSand"
	flood.Anchored, flood.CanCollide, flood.CanTouch, flood.CanQuery = true, false, false, false
	flood.CastShadow = false
	flood.Material = Enum.Material.Sand
	flood.Color = Color3.fromHex(Sand.C.sand)
	flood.Size = Vector3.new(80, 12, 84)
	flood.CFrame = at(0, -9, 498)
	flood.Parent = r.model
	d.flood = flood
	-- (Heaps riding on it, so it comes up as drifts and not a sheet.)
	d.drifts = {}
	for k = 1, 9 do
		local a = k * 2.4
		local h = heap:Clone()
		h.Name = "VaultDrift"
		h.Transparency = 0
		h.Color = Color3.fromHex(if k % 2 == 0 then "#d4a96b" else "#edcd9b")
		h.Size = Vector3.new(22 + k % 3 * 6, 4 + k % 3, 18 + k % 2 * 8)
		h.CFrame = at(0, -30, 498)
		h.Parent = r.model
		table.insert(d.drifts, { part = h, cf = CFrame.new(math.sin(a) * (10 + k * 2.4), 0, math.cos(a) * (12 + k * 2.6)) * CFrame.Angles(0, a, 0) })
	end
	if not S.have.out then
		showCar(r)
	end
	local p = prompt(r.model, "Prize", at(0, 5, 497), "Take it", "Dune Wraith", 19)
	p.Triggered:Connect(function()
		if not running then
			ask("prize")
		end
	end)
	d.prize = p
	ladder(r.model, 13, 463)
end

function BUILD.run(r)
	local d = r.d
	-- The front of the sand: a tumbling slope of it, low at its toe and up to the roof behind, dust
	-- thrown up before it. Each lump { part, side, up, back (studs behind the toe), turn }.
	d.front = {}
	for row = 0, 8 do
		for k = 0, 1 do
			local p = Instance.new("Part")
			p.Name = "SandFront"
			p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
			p.CastShadow = false
			p.Material = Enum.Material.Sand
			p.Color = Color3.fromHex(if (row + k) % 2 == 0 then "#e3bd84" else "#dfb77c")
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = p
			p.Size = Vector3.new(15 + (row + k) % 3, 4.6 + row * 0.5, 13 + row * 0.6)
			p.Transparency = 1
			p.CFrame = at(56, -40, 480)
			p.Parent = r.model
			table.insert(d.front, { part = p, side = (k - 0.5) * 6 + math.sin(row * 2.3) * 1.2, up = row * 1.55 + k * 0.5 - 0.6, back = 4 + row * 2.9 + k * 1.3, turn = row * 0.9 + k * 2.1 })
		end
	end
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(Color3.fromHex("#dcb47a"))
	e.Size = NumberSequence.new(6, 12)
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(0.8, 1.4)
	e.Speed = NumberRange.new(6, 14)
	e.EmissionDirection = Enum.NormalId.Back
	e.SpreadAngle = Vector2.new(40, 40)
	e.Rate = 30
	e.Enabled = false
	e.Parent = d.front[2].part
	d.dust = e
	-- The stones the roof lets go.
	d.falls = {}
	for k, f in City.FALLS do
		local u, y, v, yaw = City.pointAt(f.s)
		local side = Vector3.new(math.cos(yaw), 0, -math.sin(yaw))
		local spot = at(u, y, v).Position + side * f.off
		local list = Kit.parts({
			{ n = "RoofStone", s = "Block", u = 0, y = 0, v = 0, w = 4.2, h = 3.4, d = 3.8, c = Sand.C.stoneDark, m = "Sandstone", rz = 0.3, ry = k },
			{ n = "RoofStone", s = "Block", u = 0.8, y = 1, v = -0.5, w = 2.8, h = 2.6, d = 3, c = Sand.C.stone, m = "Sandstone", rx = 0.5, ry = k * 2 },
		}, CFrame.new(spot + Vector3.new(0, 15, 0)), r.model)
		local mark = Kit.parts({ { n = "RoofShadow", s = "Cylinder", u = 0, y = 0.2, v = 0, w = 0.06, h = 6, d = 6, c = "#2a190c", m = "SmoothPlastic", rz = math.pi / 2, t = 0.45 } }, CFrame.new(spot), r.model)
		table.insert(d.falls, { spot = spot, list = list, mark = mark, def = f, hit = 0 })
	end
	local O = City.OUT
	local p = prompt(r.model, "Daylight", CFrame.new(O.x, O.y + 3, O.z), "Climb out", "Daylight", 12)
	p.Triggered:Connect(function()
		sfx("click")
		leave()
	end)
	d.outP = p
end

-- Shows a room as the player's progress stands.
local function refreshRoom(r: Room)
	local d = r.d
	if r.id == "court" then
		for _, m in d.mirrors or {} do
			m.prompt.Enabled = not S.have.court
		end
	elseif r.id == "rings" then
		if d.way then
			d.way.Enabled = S.have.rings == true
		end
	elseif r.id == "vault" then
		if d.prize then
			d.prize.Enabled = not running and not S.have.out
		end
		if d.car then
			d.car.Parent = if running or S.have.out then nil else r.model
		end
	elseif r.id == "run" then
		if d.outP then
			d.outP.Enabled = S.have.out == true and not running
		end
	end
end
local function refresh()
	for _, r in rooms do
		if r.ready then
			refreshRoom(r)
		end
	end
end

local function buildRoom(id: string)
	if rooms[id] then
		-- (Someone else is on it: wait for it.)
		while rooms[id] and not rooms[id].ready do
			task.wait()
		end
		return
	end
	if not shell then
		local m = Instance.new("Model")
		m.Name = "SandglassCity"
		m.Parent = workspace
		shell = m
	end
	local m = Instance.new("Model")
	m.Name = id
	m.Parent = shell
	local r: Room = { id = id, model = m, parts = {}, ready = false, d = {} }
	rooms[id] = r
	local ok, err = pcall(function()
		r.parts = Kit.parts(City.PIECES[id](), origin(), m, BUDGET)
		for _, b in tagged(r.parts, "fall") do
			stream(b)
		end
		local signs = City.answer(player.UserId)
		for k, c in City.CARVINGS do
			if c.room == id then
				Kit.parts(City.carvingPieces(k, City.SIGNS[signs[k]]), at(c.u, c.y, c.v) * CFrame.Angles(0, c.ry, 0), m)
			end
		end
		if m.Parent then
			BUILD[id](r)
		end
	end)
	if not ok then
		warn(`Sandglass City {id}: {err}`)
	end
	-- (Only the parts that change are kept.)
	r.parts = {}
	r.ready = true
	refreshRoom(r)
end
local function drop(id: string)
	local r = rooms[id]
	if r and r.ready then
		rooms[id] = nil
		r.model:Destroy()
	end
end
local filling = false
function Client._ensure(id: string)
	buildRoom(id)
end
-- The room you're in, then those either side; the rest are let go.
local function fill(id: string)
	if filling then
		return
	end
	filling = true
	task.spawn(function()
		local want = {}
		for _, k in City.shown(id) do
			want[k] = true
		end
		for k in table.clone(rooms) do
			if not want[k] then
				drop(k)
			end
		end
		for _, k in City.shown(id) do
			if Client.here() or Kit.moving then
				buildRoom(k)
			end
		end
		filling = false
	end)
end
local function clear()
	for id in table.clone(rooms) do
		drop(id)
	end
	if shell and next(rooms) == nil then
		shell:Destroy()
		shell = nil
	end
end

-- ---- The countdown --------------------------------------------------------------------------------------

-- The time left, and a bar of the way out: you on it, and the sand behind you.
local card: any = nil
local function showCard(left: number, me: number, sand: number)
	local c = card
	if not c then
		local parent = Kit.hud()
		if not parent then
			return
		end
		local W, H = 330, 74
		local shadow, face = Ui.shadowed({ Name = "SandTimer", ZIndex = 20, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 124), Size = UDim2.fromOffset(W, H), Parent = parent }, { radius = 16, stroke = 2.5, drop = 3, colors = "navy" })
		Ui.emojiIcon({ Text = "⏳", TextSize = 28, Position = UDim2.fromOffset(12, 4), Size = UDim2.fromOffset(40, 38), ZIndex = 21, Parent = face })
		local time = Ui.text({ Name = "Time", Text = "", TextSize = 32, Position = UDim2.fromOffset(56, 4), Size = UDim2.new(1, -112, 0, 38), Stroke = 2, ZIndex = 21, Parent = face })
		local bar = Ui.new("Frame", { Name = "Way", Position = UDim2.fromOffset(16, 47), Size = UDim2.new(1, -32, 0, 14), BackgroundColor3 = Color3.fromHex("#22315c"), ClipsDescendants = true, ZIndex = 21, Parent = face }, { Ui.round() })
		local fill = Ui.new("Frame", { Name = "Sand", Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.fromHex("#e0a050"), BorderSizePixel = 0, ZIndex = 22, Parent = bar }, { Ui.round() })
		local dot = Ui.new("Frame", { Name = "You", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(10, 10), BackgroundColor3 = Color3.fromHex("#7be08a"), BorderSizePixel = 0, ZIndex = 23, Parent = bar }, { Ui.round(), Ui.stroke(2, Color3.new(1, 1, 1)) })
		c = { holder = shadow, time = time, fill = fill, dot = dot }
		card = c
		pcall(Motion.pop, shadow);
		(require(script.Parent.RacewayHud) :: any).layout()
	end
	local s = math.max(0, math.ceil(left))
	Ui.setText(c.time, string.format("%d:%02d", s // 60, s % 60))
	Ui.setColor(c.time, if s <= 15 then Color3.fromHex("#ff8a6b") else Ui.WHITE)
	c.fill.Size = UDim2.fromScale(math.clamp(sand / City.PATH_LEN, 0, 1), 1)
	c.dot.Position = UDim2.new(0.02 + 0.96 * math.clamp(me / City.PATH_LEN, 0, 1), 0, 0.5, 0)
end
local function hideCard()
	if card then
		card.holder:Destroy()
		card = nil;
		(require(script.Parent.RacewayHud) :: any).layout()
	end
end
Client._card, Client._hideCard = showCard, hideCard

-- ---- The escape --------------------------------------------------------------------------------------------

local function endRun()
	running = false
	hideCard()
	refresh()
end
local function caught(words: string)
	if not running then
		return
	end
	endRun()
	ask("stop")
	sfx("error")
	-- (The vault as it was: the glass turned back, the car on its plinth.)
	Kit.move(City.START.vault, { colour = "#c4935a", fade = 0.3, words = words, ensure = function()
		buildRoom("vault")
	end })
end
local askedOut = 0
local function finishedRun()
	endRun()
	toast("Out! You made it! ⏳")
	sfx("win")
	-- (The quest's last step is paid where you stand; then up into the light.)
	task.spawn(function()
		local Quests = require(Shared:WaitForChild("SideQuests")) :: any
		local t0 = os.clock()
		while os.clock() - t0 < 8 do
			local step = Quests.decode(player:GetAttribute("SideQuests") :: string?)[Sand.QUEST] or 0
			if step >= Quests.DONE then
				break
			end
			task.wait(0.2)
		end
		task.wait(1)
		if Client.here() then
			leave()
		end
	end)
end

local function stepRun(dt: number, p: Vector3, root: BasePart)
	local t = now() - runFrom
	local u, y, v = City.toLocal(p.X, p.Y, p.Z)
	local room = City.roomAt(p.X, p.Y, p.Z)
	local front = City.front(t)
	local s = if room == "run" then (City.along(u, y - 3, v)) else 0
	showCard(City.ESCAPE - t, s, front)
	-- A low rumble all the way, closer as the sand is.
	local r = rooms.run
	if r and r.ready then
		local d = r.d
		d.dust.Enabled = front > 0
		local clock = os.clock()
		for _, q in d.front do
			local fu, fy, fv, yaw = City.pointAt(math.max(0, front - q.back))
			q.part.Transparency = if front > q.back then 0 else 1
			-- (Rolling over itself: each lump heaves up and slumps forward in turn.)
			local w = clock * 3.4 + q.turn
			q.part.CFrame = at(fu, fy, fv) * CFrame.Angles(0, yaw, 0) * CFrame.new(q.side, q.up + math.sin(w) * 0.55, math.cos(w) * 1.1) * CFrame.Angles(0.42 + math.sin(w) * 0.12, math.sin(q.turn) * 0.25, math.cos(w * 0.7) * 0.1)
		end
		for _, f in d.falls do
			local near = (f.spot - p).Magnitude < 130
			local ph = (t + f.def.at) % f.def.every
			-- (A shadow for a second, then the stone, then it breaks up.)
			local drop = math.clamp((ph - 1) / 0.32, 0, 1)
			local gone = math.clamp((ph - 1.7) / 0.4, 0, 1)
			local on = near and ph < 2.1
			for _, b in f.mark do
				b.part.Transparency = if on and ph < 1.4 then 0.35 + 0.4 * (1 - math.min(1, ph)) else 1
			end
			for _, b in f.list do
				b.part.Transparency = if on and ph > 0.9 then gone else 1
			end
			if on then
				Kit.shift(f.list, CFrame.new(f.spot + Vector3.new(0, 15 - 13.4 * drop * drop, 0)))
			end
			if on and drop > 0.7 and ph < 1.6 and os.clock() - f.hit > 2 and (Vector3.new(f.spot.X, p.Y, f.spot.Z) - p).Magnitude < 3.4 and math.abs(p.Y - f.spot.Y) < 8 then
				f.hit = os.clock()
				local _, _, _, yaw = City.pointAt(f.def.s)
				root.AssemblyLinearVelocity = Vector3.new(-math.sin(yaw) * 46, 22, -math.cos(yaw) * 46)
				Kit.play("putt", 0.5, 0.5)
			end
		end
	end
	if Kit.moving then
		return
	end
	if t > City.ESCAPE + 1 then
		caught("The hourglass ran out! Take the prize and run again ⏳")
	elseif room == "vault" and t > 17 then
		caught("The vault filled with sand! Get out by the side door ⏳")
	elseif room == "run" then
		if s < front - 3 then
			caught("The sand caught you! Take the prize and run again ⏳")
			return
		end
		local _, fy = City.pointAt(s)
		if y < fy - 7 then
			-- Down a gap: back up a little way before it.
			local bu, by, bv, yaw = City.pointAt(math.max(4, s - 14))
			local c = at(bu, by, bv)
			sfx("error")
			Kit.move({ x = c.X, y = c.Y, z = c.Z, yaw = yaw + math.pi }, { fade = 0.15, colour = "#c4935a" })
		end
		local O = City.OUT
		if (Vector3.new(O.x, p.Y, O.z) - p).Magnitude < 11 and os.clock() - askedOut > 0.7 then
			askedOut = os.clock()
			ask("out")
		end
	elseif room ~= "vault" then
		-- (Back through the city some other way: it's over.)
		endRun()
		ask("stop")
	end
	local _ = dt
end

-- ---- Each frame ----------------------------------------------------------------------------------------------

local isle = 1
local function stepHall(r: Room, dt: number, p: Vector3)
	local _, y, v = City.toLocal(p.X, p.Y, p.Z)
	for _, t in r.d.tiles or {} do
		if t.loose.t then
			Kit.stepLoose(t.loose, dt)
		elseif Kit.over(t.pad, p, 0.6) then
			t.loose.t = 0
			Kit.play("step", 0.55, 0.3)
		end
	end
	if y > 0 and y < 8 then
		for i, q in City.ISLES do
			if v >= q.v0 and v <= q.v1 then
				if isle ~= i then
					isle = i
					if i > 1 and i < #City.ISLES then
						toast("Solid floor! ✓")
						sfx("sparkle")
					end
				end
			end
		end
	elseif y < City.SAND_Y + 4 and not Kit.moving then
		local q = City.ISLES[isle]
		local c = at(0, 0.4, (q.v0 + q.v1) / 2)
		sfx("error")
		Kit.move({ x = c.X, y = c.Y, z = c.Z, yaw = math.pi }, { colour = "#c4935a", fade = 0.25, words = "Into the sand! Keep moving ⌛" })
	end
end

local function stepCourt(r: Room, dt: number)
	local d = r.d
	for k, m in d.mirrors or {} do
		local want = (states[k] - 1) * math.pi / 2
		-- (Always on round the same way.)
		while want < m.yaw - 0.01 do
			want += math.pi * 2
		end
		if want - m.yaw > 0.004 then
			m.yaw += (want - m.yaw) * (1 - math.exp(-dt * 9))
			Kit.shift(m.turn, m.frame * CFrame.Angles(0, m.yaw, 0))
		elseif m.yaw >= math.pi * 2 then
			m.yaw -= math.pi * 2
		end
	end
	local want = if S.have.court then 1 else 0
	if d.gate and d.gateK ~= want then
		d.gateK = math.clamp(d.gateK + math.sign(want - d.gateK) * dt / 3.5, 0, 1)
		local e = d.gateK * d.gateK * (3 - 2 * d.gateK)
		Kit.shift(d.gate, origin() * CFrame.new(0, -16 * e, 0))
	end
end
-- (Set once when it's built already open.)
local function settle(r: Room)
	local d = r.d
	if d.settled then
		return
	end
	d.settled = true
	if r.id == "court" then
		if d.gateK == 1 then
			Kit.shift(d.gate, origin() * CFrame.new(0, -16, 0))
		end
		for _, m in d.mirrors or {} do
			Kit.shift(m.turn, m.frame * CFrame.Angles(0, m.yaw, 0))
		end
	end
end

local function stepRings(r: Room, dt: number)
	local d = r.d
	for _, q in d.rings or {} do
		if math.abs(q.want - q.angle) > 0.0015 then
			q.angle += (q.want - q.angle) * (1 - math.exp(-dt * 4))
			Kit.shift(q.list, q.frame * CFrame.Angles(0, 0, q.angle))
		end
	end
	if not d.door then
		return
	end
	local want = if S.have.rings then 1 else 0
	if d.open ~= want or not d.drawn then
		d.drawn = true
		d.open = math.clamp(d.open + math.sign(want - d.open) * dt / 3, 0, 1)
		local e = d.open * d.open * (3 - 2 * d.open)
		-- The door rolls off to the side, turning; the stair comes up out of the floor.
		Kit.shift(d.door, at(0, City.RING_AT.y, City.RING_AT.v) * CFrame.new(11.5 * e, 0, 0.9 * e) * CFrame.Angles(0, 0, -2.2 * e) * CFrame.new(0, -City.RING_AT.y, 0))
		for _, b in d.door do
			b.part.Transparency = if e > 0.98 then 1 else b.t
		end
		Kit.shift(d.stair, origin() * CFrame.new(0, -16.5 * (1 - e), 0))
	end
end

local function stepVault(r: Room, dt: number)
	local d = r.d
	if not d.glass or not d.door then
		return
	end
	local want = if running or S.have.out then 1 else 0
	if d.turn ~= want or not d.drawn then
		d.drawn = true
		d.turn = math.clamp(d.turn + math.sign(want - d.turn) * dt / 2.6, 0, 1)
		local e = d.turn * d.turn * (3 - 2 * d.turn)
		Kit.shift(d.glass, d.glassAt * CFrame.Angles(math.pi * e, 0, 0))
	end
	if d.doorK ~= want or not d.doorDrawn then
		d.doorDrawn = true
		d.doorK = math.clamp(d.doorK + math.sign(want - d.doorK) * dt / 2, 0, 1)
		Kit.shift(d.door, d.doorAt * CFrame.new(0, -15.2 * d.doorK, 0))
	end
	-- The sand running through: the old heap shrinking up top, a new one growing below.
	local t = if running then now() - runFrom else if S.have.out then City.ESCAPE else 0
	local k = math.clamp((t - 2.6) / (City.ESCAPE - 2.6), 0, 1)
	if d.oldSand and math.abs((d.k or -1) - k) > 0.004 then
		d.k = k
		local left = (1 - k) ^ (1 / 3)
		d.oldSand.part.Size = Vector3.new(11.4, 8.4, 11.4) * math.max(0.02, left)
		d.oldSand.part.Transparency = if k >= 1 then 1 else 0
		local grown = k ^ (1 / 3)
		d.heap.Transparency = if k > 0 then 0 else 1
		d.heap.Size = Vector3.new(11.4, 8.4, 11.4) * math.max(0.02, grown)
		d.heap.CFrame = d.glassAt * CFrame.new(0, -13.4 + 4 * grown, 0)
	end
	-- And up through the floor.
	local up = if running then math.clamp((t - 3) / 14, 0, 1) else 0
	if d.up ~= up then
		d.up = up
		d.flood.CFrame = at(0, -9 + 8 * up, 498)
		for _, q in d.drifts do
			q.part.CFrame = at(0, -4.6 + 8.6 * up, 498) * q.cf
		end
	end
end

-- The carved signs: read out once you're near, so you know which ring each is for.
local read: { [number]: boolean } = {}
local function stepSigns(p: Vector3)
	for k, c in City.CARVINGS do
		if not read[k] and (at(c.u, c.y, c.v).Position - p).Magnitude < 24 then
			read[k] = true
			local sign = City.answer(player.UserId)[k]
			toast(`Carved for the {string.lower(c.ring)} ring: {City.SIGNS[sign]} {City.SIGN_NAMES[sign]}`)
			sfx("notify")
		end
	end
end

-- ---- In and out ----------------------------------------------------------------------------------------------------

local started = false
local where: string? = nil
local greeted: { [string]: boolean } = {}
local function begin()
	if started then
		return
	end
	started = true
	pcall(function()
		local PlaceSounds = require(script.Parent.PlaceSounds) :: any
		PlaceSounds.place("sandglass", function(p: Vector3): number
			return if City.inside(p.X, p.Y, p.Z) then 1 else 0
		end)
	end)
	local banner: any = nil
	pcall(function()
		banner = require(script.Parent.PlaceBanner) :: any
	end)
	local slow = 0
	RunService.Heartbeat:Connect(function(dt: number)
		local _, root = Kit.body()
		local p = root and root.Position
		local inside = p ~= nil and City.inside(p.X, p.Y, p.Z)
		if not inside or not p or not root then
			if where then
				where = nil
				DayNight.setIndoor(nil)
			end
			if running then
				endRun()
				ask("stop")
			end
			if shell and not Kit.moving and not filling then
				clear()
			end
			return
		end
		slow -= dt
		if slow <= 0 then
			slow = 0.3
			local id = City.roomAt(p.X, p.Y, p.Z)
			if id then
				fill(id)
				if id ~= where then
					where = id
					DayNight.setIndoor(LIGHTS[id])
					if not greeted[id] and banner and id ~= "run" then
						greeted[id] = true
						pcall(banner.show, City.ROOM[id].name, Sand.NAME, ICONS[id], true)
						local hint = HINTS[id]
						if hint and (id == "street" or not S.have[hint[1]]) then
							-- (After the title has gone.)
							task.delay(4.5, function()
								if where == id and not running then
									toast(hint[2])
								end
							end)
						end
					end
				end
			end
			stepSigns(p)
			if id == "hall" and not S.have.hall then
				local E = City.HALL_END
				if (Vector3.new(E.x, p.Y, E.z) - p).Magnitude < 11 and p.Y < E.y + 9 then
					ask("hall")
				end
			end
		end
		for _, r in rooms do
			if r.ready then
				settle(r)
				if r.id == "hall" and where == "hall" then
					stepHall(r, dt, p)
				elseif r.id == "court" then
					stepCourt(r, dt)
				elseif r.id == "rings" then
					stepRings(r, dt)
				elseif r.id == "vault" then
					stepVault(r, dt)
				end
			end
		end
		if running then
			stepRun(dt, p, root)
		end
		-- (Right through a floor somehow: back to the room's way in.)
		local _, y = City.toLocal(p.X, p.Y, p.Z)
		if y < -40 and not Kit.moving and not running then
			Kit.move(City.START[City.reached(S.have)])
		end
	end)
end

-- In at the gate, to the furthest room you've reached.
function Client.enter(remote: RemoteEvent?)
	event = remote or event
	S = Sand.decode(player:GetAttribute("Sandglass") :: string?)
	begin()
	local id = City.reached(S.have)
	isle = 1
	Kit.move(City.START[id], {
		colour = "#2a1a0c",
		fade = 0.6,
		ensure = function()
			buildRoom(id)
		end,
	})
end

function Client.changed(state: any)
	S = state
	refresh()
end

function Client.answer(action: string, _a: any, result: string, state: any)
	S = state
	if action == "hall" and result == "done" then
		toast("You crossed the Hall of Falling Sand! ✓")
		sfx("reward")
	elseif action == "court" and result == "done" then
		toast("The sunbeam wakes the gate! It sinks into the floor ☀️")
		sfx("unlock")
	elseif action == "rings" and result == "done" then
		toast("Stone grinds on stone. A stair slides out of the wall! 🌙")
		sfx("unlock")
	elseif action == "prize" and result == "run" then
		running = true
		runFrom = if S.run > 0 then S.run else now()
		toast("The hourglass is turning! Run for the side door! 🏃")
		sfx("challenge")
	elseif action == "out" then
		if result == "done" then
			finishedRun()
		elseif result == "late" then
			caught("A moment too late! Take the prize and run again ⏳")
		end
	end
	refresh()
end

-- For the previews and the tests.
Client._rooms = rooms
function Client._states(): { number }
	return states
end

return Client
