--!strict
-- The Meridian Reserve heist on this player's screen (shared/Heists has the guards' routes and the
-- cameras' sweeps; server/Heists publishes the heist as the world's "ReserveHeist" attribute):
--
--   - the two security cameras in the back rooms, always sweeping (their red sight cone on the
--     floor while a heist is on and they aren't looped);
--   - while a heist is on: the two guards walking their routes (legs swinging, a torch in hand),
--     each with its red sight cone on the floor, so a crew can see where not to be;
--   - the dock's roll-up door rolled up once the alarm panel's hacked;
--   - the big round vault door swung open on its hinge once it's drilled;
--   - the sirens flashing once the alarm's gone.
--
-- Built on this client only (the Reserve itself is client/Reserve's), and only near the bank.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Re = require(Shared:WaitForChild("Reserve")) :: any
local Heists = require(Shared:WaitForChild("Heists")) :: any

local ReserveHeist = {}

local NEAR = 420 -- studs from the bank's middle: the cameras and guards are built within this
local CONE_Y = 0.12 -- the sight cones over the back rooms' floors
local CONE_RED = Color3.fromHex("#ff3b3b")
local HALF_PI = math.pi / 2

local function part(parent: Instance, name: string, shape: string, size: Vector3, cf: CFrame, color: string, material: Enum.Material?): BasePart
	local p: BasePart
	if shape == "Wedge" then
		p = Instance.new("WedgePart")
	else
		local q = Instance.new("Part")
		if shape == "Cylinder" then
			q.Shape = Enum.PartType.Cylinder
		elseif shape == "Ball" then
			q.Shape = Enum.PartType.Ball
		end
		p = q
	end
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = cf
	p.Color = Color3.fromHex(color)
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- A flat triangle (a, b, c in the cone's own space) out of its two wedges.
local function triangle(w1: BasePart, w2: BasePart, a: Vector3, b: Vector3, c: Vector3)
	local ab, ac, bc = b - a, c - a, c - b
	local abd, acd, bcd = ab:Dot(ab), ac:Dot(ac), bc:Dot(bc)
	if abd > acd and abd > bcd then
		c, a = a, c
	elseif acd > bcd and acd > abd then
		a, b = b, a
	end
	ab, ac, bc = b - a, c - a, c - b
	if bc.Magnitude < 0.05 or ab.Magnitude < 0.05 or ac.Magnitude < 0.05 then
		w1.Size, w2.Size = Vector3.new(0.05, 0.05, 0.05), Vector3.new(0.05, 0.05, 0.05)
		return
	end
	local right = ac:Cross(ab).Unit
	local up = bc:Cross(right).Unit
	local back = bc.Unit
	local height = math.max(0.05, math.abs(ab:Dot(up)))
	w1.Size = Vector3.new(0.05, height, math.max(0.05, math.abs(ab:Dot(back))))
	w1.CFrame = CFrame.fromMatrix((a + b) / 2, right, up, back)
	w2.Size = Vector3.new(0.05, height, math.max(0.05, math.abs(ac:Dot(back))))
	w2.CFrame = CFrame.fromMatrix((a + c) / 2, -right, up, -back)
end

-- A sight cone on the floor: a fan of RAYS triangles from its apex, `half` each way of ahead, each
-- ray as long as sight reaches (cut off at the room's walls, as shared/Heists.sees is).
local RAYS = 8
type Cone = { model: Model, wedges: { BasePart }, half: number, range: number }
local function cone(parent: Instance, range: number, half: number): Cone
	local m = Instance.new("Model")
	m.Name = "SightCone"
	local wedges = {}
	for i = 1, RAYS * 2 do
		local w = part(m, `Cone{i}`, "Wedge", Vector3.new(0.05, 0.05, 0.05), CFrame.new(), "#ff3b3b", Enum.Material.Neon)
		w.Color = CONE_RED
		w.Transparency = 0.78
		table.insert(wedges, w)
	end
	m.Parent = parent
	return { model = m, wedges = wedges, half = half, range = range }
end

-- The cone at block (a, l) looking along `face`, shown or not, `lift` over the floor's cone height.
local function aim(k: Cone, frame: CFrame, a: number, l: number, face: number, on: boolean, lift: number)
	local origin = frame * CFrame.new(a, Re.P + CONE_Y + lift, l)
	local pts = {}
	for i = 0, RAYS do
		local t = -k.half + 2 * k.half * i / RAYS
		local dir = face + t
		local r = Heists.reach(a, l, dir, k.range)
		-- (In the block's frame: a along X, l along Z.)
		table.insert(pts, (origin * CFrame.new(math.cos(dir) * r, 0, math.sin(dir) * r)).Position)
	end
	local apex = origin.Position
	for i = 1, RAYS do
		local w1, w2 = k.wedges[i * 2 - 1], k.wedges[i * 2]
		triangle(w1, w2, apex, pts[i], pts[i + 1])
		w1.Transparency = if on then 0.78 else 1
		w2.Transparency = w1.Transparency
	end
end

-- A security guard (scaled to a player): navy trousers and shirt, a belt with a gold badge, a cap,
-- a torch in the right hand. Parts kept with their offsets from the guard's root (at its feet).
type Figure = { model: Model, parts: { { p: BasePart, at: CFrame, swing: number?, pivot: Vector3? } } }
local function guard(parent: Instance): Figure
	local m = Instance.new("Model")
	m.Name = "Guard"
	local parts = {}
	local function add(name: string, shape: string, size: Vector3, at: CFrame, color: string, material: Enum.Material?, swing: number?, pivot: Vector3?)
		local p = part(m, name, shape, size, at, color, material)
		table.insert(parts, { p = p, at = at, swing = swing, pivot = pivot })
	end
	local NAVY, SHIRT, SKIN, BLACK = "#1d2b4a", "#2f4778", "#d9a66c", "#16181c"
	for _, side in { -1, 1 } do
		local hip = Vector3.new(side * 0.5, 2.4, 0)
		add("Leg", "Block", Vector3.new(0.85, 2.2, 0.95), CFrame.new(side * 0.5, 1.3, 0), NAVY, Enum.Material.Fabric, side, hip)
		add("Shoe", "Block", Vector3.new(0.9, 0.45, 1.25), CFrame.new(side * 0.5, 0.22, -0.15), BLACK, Enum.Material.Plastic, side, hip)
		local shoulder = Vector3.new(side * 1.4, 4.4, 0)
		add("Arm", "Block", Vector3.new(0.7, 2.1, 0.8), CFrame.new(side * 1.4, 3.4, 0), SHIRT, Enum.Material.Fabric, -side, shoulder)
		add("Hand", "Block", Vector3.new(0.6, 0.55, 0.65), CFrame.new(side * 1.4, 2.1, 0), SKIN, Enum.Material.SmoothPlastic, -side, shoulder)
	end
	-- The torch in the right hand, pointing ahead, its lens lit.
	local shoulder = Vector3.new(1.4, 4.4, 0)
	add("Torch", "Cylinder", Vector3.new(1.3, 0.38, 0.38), CFrame.new(1.4, 2.0, -0.55) * CFrame.Angles(0, HALF_PI, 0), BLACK, Enum.Material.Metal, -1, shoulder)
	add("TorchLens", "Cylinder", Vector3.new(0.08, 0.42, 0.42), CFrame.new(1.4, 2.0, -1.22) * CFrame.Angles(0, HALF_PI, 0), "#fff2b0", Enum.Material.Neon, -1, shoulder)
	add("Torso", "Block", Vector3.new(2.0, 2.1, 1.05), CFrame.new(0, 3.45, 0), SHIRT, Enum.Material.Fabric)
	add("Belt", "Block", Vector3.new(2.06, 0.35, 1.11), CFrame.new(0, 2.5, 0), BLACK, Enum.Material.Leather)
	add("Buckle", "Block", Vector3.new(0.4, 0.28, 0.06), CFrame.new(0, 2.5, -0.57), "#c9a43a", Enum.Material.Metal)
	add("Badge", "Block", Vector3.new(0.36, 0.42, 0.06), CFrame.new(-0.5, 3.95, -0.55), "#e3b341", Enum.Material.Metal)
	add("Radio", "Block", Vector3.new(0.3, 0.5, 0.2), CFrame.new(0.55, 4.0, -0.6), BLACK, Enum.Material.Plastic)
	add("Collar", "Block", Vector3.new(1.1, 0.25, 0.9), CFrame.new(0, 4.55, 0), SHIRT, Enum.Material.Fabric)
	add("Head", "Ball", Vector3.new(1.25, 1.3, 1.2), CFrame.new(0, 5.25, 0), SKIN, Enum.Material.SmoothPlastic)
	add("CapCrown", "Cylinder", Vector3.new(0.55, 1.35, 1.35), CFrame.new(0, 5.82, 0.02) * CFrame.Angles(0, 0, HALF_PI), NAVY, Enum.Material.Fabric)
	add("CapBrim", "Block", Vector3.new(1.1, 0.1, 0.6), CFrame.new(0, 5.6, -0.75), BLACK, Enum.Material.Plastic)
	add("CapBadge", "Block", Vector3.new(0.3, 0.26, 0.05), CFrame.new(0, 5.84, -0.68), "#e3b341", Enum.Material.Metal)
	m.Parent = parent
	return { model = m, parts = parts }
end

-- The guard at `root` (feet, facing its -Z), `phase` through its stride (legs and arms swing).
local function pose(f: Figure, root: CFrame, phase: number, walking: boolean)
	local swing = if walking then math.sin(phase) * 0.55 else 0
	for _, e in f.parts do
		local cf = e.at
		if e.swing and e.pivot then
			local pv = CFrame.new(e.pivot)
			cf = pv * CFrame.Angles(swing * e.swing, 0, 0) * pv:Inverse() * cf
		end
		e.p.CFrame = root * cf
	end
end

-- A ceiling camera: a rod down from the ceiling, its swivel, the white body, a hood and the lens.
type Cam = { model: Model, head: { { p: BasePart, at: CFrame } }, at: Vector3 }
local function camera(parent: Instance, at: CFrame): Cam
	local m = Instance.new("Model")
	m.Name = "SecurityCamera"
	part(m, "CamRod", "Block", Vector3.new(0.25, 2.1, 0.25), at * CFrame.new(0, 1.05, 0), "#5b646b", Enum.Material.Metal)
	part(m, "CamPlate", "Cylinder", Vector3.new(0.15, 1, 1), at * CFrame.new(0, 2.05, 0) * CFrame.Angles(0, 0, HALF_PI), "#5b646b", Enum.Material.Metal)
	part(m, "CamSwivel", "Ball", Vector3.new(0.55, 0.55, 0.55), at, "#3a3f46", Enum.Material.Metal)
	local head = {}
	local function add(name: string, shape: string, size: Vector3, off: CFrame, color: string, material: Enum.Material)
		local p = part(m, name, shape, size, off, color, material)
		table.insert(head, { p = p, at = off })
	end
	add("CamBody", "Block", Vector3.new(0.85, 0.8, 1.9), CFrame.new(0, -0.35, -0.75), "#eceff1", Enum.Material.Plastic)
	add("CamHood", "Block", Vector3.new(1.05, 0.12, 2.1), CFrame.new(0, 0.12, -0.85), "#cfd8dc", Enum.Material.Plastic)
	add("CamLens", "Cylinder", Vector3.new(0.12, 0.55, 0.55), CFrame.new(0, -0.35, -1.72) * CFrame.Angles(0, HALF_PI, 0), "#111316", Enum.Material.Glass)
	add("CamLed", "Ball", Vector3.new(0.14, 0.14, 0.14), CFrame.new(0.3, -0.05, -1.68), "#ff3b30", Enum.Material.Neon)
	m.Parent = parent
	return { model = m, head = head, at = at.Position }
end

local VAULT_NAMES = { VaultDoor = true, VaultRim = true, VaultFace = true, VaultHub = true, VaultSpoke = true, VaultWheel = true, VaultBolt = true, VaultDial = true, VaultBack = true }
local VAULT_OPEN = -1.75 -- radians about the hinge: out into the offices
local SWING = 2.4 -- seconds to swing open

-- The block's frame and a spot in it facing `face` (its -Z along (cos, sin) in (a, l)).
local function blockFrame(): CFrame
	local ox, oz = Re.toWorld(0, 0)
	return CFrame.new(ox, Re.STREET_Y, oz) * CFrame.Angles(0, Re.YAW, 0)
end
local function facing(frame: CFrame, a: number, y: number, l: number, face: number): CFrame
	return frame * CFrame.lookAt(Vector3.new(a, y, l), Vector3.new(a + math.cos(face), y, l + math.sin(face)))
end

-- The cameras (always) and guards (while a heist's on) in `parent`, posed by update(state, now).
-- `state` is the world's "ReserveHeist" attribute decoded, or nil.
function ReserveHeist.scene(parent: Instance): { update: (any, number) -> (), destroy: () -> () }
	local frame = blockFrame()
	local P = Re.P
	local m = Instance.new("Model")
	m.Name = "ReserveHeist"
	m.Parent = parent
	local cams: { Cam } = {}
	local camCones: { Cone } = {}
	for _, c in Heists.CAMERAS do
		table.insert(cams, camera(m, facing(frame, c.a, P + 13, c.l, c.aim)))
		table.insert(camCones, cone(m, c.range, c.half))
	end
	local guards: { Figure } = {}
	local guardCones: { Cone } = {}
	local function clearGuards()
		for _, g in guards do
			g.model:Destroy()
		end
		for _, k in guardCones do
			k.model:Destroy()
		end
		guards, guardCones = {}, {}
	end
	local function update(state: any, now: number)
		local on = state ~= nil
		local t = if on then now - (tonumber(state.t0) or now) else now
		local looped = on and (tonumber(state.loop) or 0) > now
		local watching = on and not state.alarm
		-- The cameras sweep; their cones while a heist's on, not looped, before the alarm.
		for i, c in Heists.CAMERAS do
			local face = Heists.cameraAt(c, t)
			local at = facing(frame, c.a, P + 13, c.l, face) * CFrame.Angles(-0.35, 0, 0)
			for _, e in cams[i].head do
				e.p.CFrame = at * e.at
			end
			aim(camCones[i], frame, c.a, c.l, face, watching and not looped, 0)
		end
		-- The guards on their rounds while a heist's on.
		if on and #guards == 0 then
			for _, g in Heists.GUARDS do
				table.insert(guards, guard(m))
				table.insert(guardCones, cone(m, g.range, g.half))
			end
		elseif not on and #guards > 0 then
			clearGuards()
		end
		for i, g in Heists.GUARDS do
			local f = guards[i]
			if f then
				local a, l, face = Heists.guardAt(g, t)
				local a2, l2 = Heists.guardAt(g, t + 0.1)
				local walking = math.abs(a2 - a) + math.abs(l2 - l) > 0.05
				pose(f, facing(frame, a, P, l, face), t * g.speed * 1.6, walking)
				aim(guardCones[i], frame, a, l, face, watching, 0.03) -- (over a camera's)
			end
		end
	end
	return {
		update = update,
		destroy = function()
			m:Destroy()
		end,
	}
end

-- The building's own moving parts in `bank` (client/Reserve's model): the roll-up door up once
-- hacked, the vault door `swing` radians open on its hinge, the sirens lit or not. `home` keeps
-- each vault part's shut place (a tier rebuilt comes back shut, so this runs again every tick).
function ReserveHeist.building(bank: Instance, state: any, swing: number, lit: boolean, home: { [BasePart]: CFrame })
	local frame = blockFrame()
	local hinge = frame * CFrame.new(Re.VAULT_DOOR.hinge, 0, Re.VAULT_DOOR.l + 1.6)
	local turn = hinge * CFrame.Angles(0, swing, 0) * hinge:Inverse()
	local hacked = state ~= nil and state.hacked == true
	local alarm = state ~= nil and state.alarm == true
	for _, d in bank:GetDescendants() do
		if not d:IsA("BasePart") then
			continue
		end
		local n = d.Name
		if n == "Rollup" then
			d.LocalTransparencyModifier = if hacked then 1 else 0
			d.CanCollide = not hacked
		elseif VAULT_NAMES[n] then
			local h = home[d]
			if not h then
				h = d.CFrame
				home[d] = h
			end
			local want = if swing ~= 0 then turn * h else h
			if d.CFrame ~= want then
				d.CFrame = want
			end
		elseif n == "Siren" then
			local glow = alarm and lit
			d.Material = if glow then Enum.Material.Neon else Enum.Material.Glass
			d.Color = Color3.fromHex(if glow then "#ff2a3a" else "#7a1712")
		end
	end
end

-- The vault door's swing `since` seconds after it opened (eased off the hinge and to a stop).
function ReserveHeist.swing(since: number?): number
	if not since then
		return 0
	end
	local f = math.clamp(since / SWING, 0, 1)
	return VAULT_OPEN * (1 - math.cos(math.pi * f)) / 2
end

function ReserveHeist.start()
	task.spawn(function()
		local world = workspace:WaitForChild("World", math.huge)
		local mid = blockFrame().Position
		local state: any = nil
		local rawSeen: any = false
		local function read()
			local raw = world:GetAttribute("ReserveHeist")
			if raw == rawSeen then
				return
			end
			rawSeen = raw
			local ok, v = pcall(HttpService.JSONDecode, HttpService, raw :: any)
			state = if type(raw) == "string" and ok and type(v) == "table" then v else nil
		end
		world:GetAttributeChangedSignal("ReserveHeist"):Connect(read)
		read()

		local scene: any = nil
		local home: { [BasePart]: CFrame } = setmetatable({}, { __mode = "k" }) :: any
		local openedAt: number? = nil
		local lit = false
		local tick = 0
		RunService.RenderStepped:Connect(function(dt: number)
			local cam = workspace.CurrentCamera
			local away = if cam then (cam.CFrame.Position - mid).Magnitude else math.huge
			-- (The building's own parts as far as it's drawn whole; guards and cameras closer.)
			if away > Re.NEAR then
				if scene then
					scene.destroy()
					scene = nil
				end
				return
			end
			local now = workspace:GetServerTimeNow()
			if away < NEAR then
				scene = scene or ReserveHeist.scene(workspace)
				scene.update(state, now)
			elseif scene then
				scene.destroy()
				scene = nil
			end
			local open = state ~= nil and state.vault == "open"
			if open and not openedAt then
				openedAt = now
			elseif not open then
				openedAt = nil
			end
			tick += dt
			if tick >= 0.25 or (openedAt and now - openedAt < SWING + 0.3) then
				if tick >= 0.25 then
					tick = 0
					lit = not lit
				end
				local bank = workspace:FindFirstChild("MeridianReserve")
				if bank then
					pcall(ReserveHeist.building, bank, state, ReserveHeist.swing(if openedAt then now - openedAt else nil), lit, home)
				end
			end
		end)
	end)
end

return ReserveHeist
