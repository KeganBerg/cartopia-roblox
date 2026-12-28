--!strict
-- Draws the Cartopia Raceway (shared/Raceway) in its arena downtown in Velora City, by distance.
-- Everything is laid out in the raceway's own flat frame (track space) and put into the city by
-- shared/Raceway.PLACE as each piece is built.
--
--   floor (kept for good, like the city's ground, client/Metro): the arena's mown lawn, which is
--        what cars drive on inside the wall.
--   far  (within FAR): the stadium's bulk from across the city: its wall, the grandstand's roof, the track as a plain ribbon,
--        the control tower, the corner masts.
--   base (within BASE): the track itself (asphalt, edge lines, kerbs, gravel traps, the start
--        line's chequers), the pit lane and its wall, the pit building and control tower, the
--        main grandstand's shell, the footbridge, the stadium wall, its sidewalk and gate.
--   mid  (within MID): the smaller stands, floodlight towers, trees, the team transporters, the
--        podium.
--   near (within NEAR): barriers and tyre walls, catch fences, sponsor and braking boards,
--        marshal posts, the grid's slots, the crowd, the garages' insides (race cars, tools),
--        pit crews, the transporters' details and the paddock's things.
--   fine (within FINE): the small things up close: the crowd's arms and hair, the crews' hands,
--        lug nuts, handles, mirrors, cables.
--
-- The painted pieces (asphalt, lines, kerbs, gravel, paving) lie 0.2 over the lawn, side by side,
-- never stacked (no z-fighting). The start lights, the Best Lap board and the podium's names are
-- the server's (server/Raceway): it lights them and writes them.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SignText = require(Shared:WaitForChild("SignText")) :: any
local R = require(Shared:WaitForChild("Raceway")) :: any
local Builder = require(Shared:WaitForChild("Models"):WaitForChild("Builder")) :: any
local Paint = require(Shared:WaitForChild("Models"):WaitForChild("Paint")) :: any
local Catalog = require(Shared:WaitForChild("Models"):WaitForChild("Catalog")) :: any
local TrialScenery = require(script.Parent:WaitForChild("TrialScenery")) :: any
local TownLife = require(script.Parent:WaitForChild("TownLife")) :: any
local AvatarFaces = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("AvatarFaces")) :: any
local Pictures = require(ReplicatedStorage.Shared:WaitForChild("Pictures")) :: any
local HubEv = require(Shared:WaitForChild("HubEvents")) :: any
local data = require(Shared:WaitForChild("Game"):WaitForChild("data")) :: any
local Detail = require(script.Parent:WaitForChild("Detail"))
local FadeIn = require(script.Parent:WaitForChild("FadeIn"))

local Raceway = {}

local CELL = 200
local FAR, BASE, MID, NEAR, FINE = 6000, 1500, 950, 560, 180
local KEEP = 1.15 -- built cells are cleared past this times their reach
-- Above this (studs over the track) only the far tier is drawn: higher than any roof in Velora,
-- so the view from a tower's top keeps the stadium (the town view and claim map are far off).
local TOP_Y = 2400
local PER_STEP = 8 -- cells queued a step at most, nearest first (pump does the work over frames)
Raceway.PUMP_SECONDS = 0.002 -- a frame's time for building queued cells (tools/perf/racelap.luau sets more: Lune is slower)
-- ... and while the camera's (nearly) still with cells waiting: waiting on the grid for GO, or just
-- arrived. Nobody's driving, so a few more milliseconds a frame go on getting the stadium ready.
local PUMP_STILL, PUMP_STILL_LOW = 0.005, 0.003
local STILL = 8 -- studs a second
local STEP_EVERY = 0.25 -- seconds between looks at what's wanted
local LEAD = 1 -- seconds ahead, at the camera's focus's speed, that cells count as near (built before they're reached)
local EASE_BACK = 0.25 -- (slowing: the look-ahead eases back by this much of the gap a step)
local CAR_SCALE = 0.8 -- the size cars are driven at (server/Drive.SCALE)

local TOP = R.TOP :: number
local GROUND = R.GROUND :: number
local THICK = 1 -- painted surface parts reach this far down (into the lawn)
-- The kerbs stand a little proud of the track and the gravel, as real ones do: the gravel's
-- straight edges cut a little into a bend's kerbs, and at one height they flickered there.
local KERB_TOP = TOP + 0.15
local FAR_PIECE = 24 -- studs along a bend per piece of the far tier's track ribbon
local WINTER = Catalog.SEASON == "winter"

-- Track space into the city.
local PLACE = (function(): CFrame
	local P = R.PLACE
	return CFrame.new(P.x, P.y, P.z) * CFrame.Angles(0, P.yaw, 0)
end)()

local ASPHALT = Color3.fromHex("#474c54")
local PIT_ASPHALT = Color3.fromHex("#555b63")
local WHITE = Color3.fromHex("#f5f5f0")
local RED = Color3.fromHex("#e0262f")
local BLACK = Color3.fromHex("#16181c")
local CONCRETE = Color3.fromHex("#d9d5cc")
local CONCRETE_DARK = Color3.fromHex("#a9a49a")
local STEEL = Color3.fromHex("#8e98a3")
local STEEL_DARK = Color3.fromHex("#4b555f")
local CHROME = Color3.fromHex("#dfe6ec")
local GLASS = Color3.fromHex("#9fd3ff")
local NAVY = Color3.fromHex("#14213d")
local ORANGE = Color3.fromHex("#ff8a00")
local SEAT = Color3.fromHex("#1e63c6")
local TYRE = Color3.fromHex("#1c1c1c")
-- (The stadium's turf is heated: green all year, a touch frosted in winter.)
local LAWN = if WINTER then Color3.fromHex("#6d9658") else Color3.fromHex("#5f9a3c")
local LAWN2 = if WINTER then Color3.fromHex("#79a363") else Color3.fromHex("#6aa845")
local GRAVEL = if WINTER then Color3.fromHex("#d8d2c4") else Color3.fromHex("#d8c48e")
local PAVING = if WINTER then Color3.fromHex("#cbc3b4") else Color3.fromHex("#c6c1b8")
local FANS = { "#e53935", "#1e88e5", "#fdd835", "#43a047", "#8e24aa", "#fb8c00", "#ffffff", "#00acc1", "#f06292", "#212121" }
local SKIN = { "#f1c27d", "#e0ac69", "#c68642", "#8d5524", "#ffdbac" }
local HAIR = { "#2b1d14", "#4a3020", "#7a4a26", "#d9b26a", "#1a1a1a", "#a0522d" }
local PANTS = { "#2c3e5c", "#37474f", "#1a237e", "#3e2723", "#212121" }

-- The ten teams (invented), one a garage: name, colour, second colour, the car they race.
local TEAMS = {
	{ "BOLT RACING", "#ffd400", "#14213d", "monoposto" },
	{ "REDLINE ROCKETS", "#e53935", "#ffffff", "lemans" },
	{ "COMET MOTORSPORT", "#1e88e5", "#ffffff", "monoposto" },
	{ "PISTON PIZZA GP", "#43a047", "#ff5252", "gtr" },
	{ "APEX FOXES", "#ff6d00", "#14213d", "monoposto" },
	{ "SKIDDY SODA SPEED", "#3949ab", "#ffeb3b", "raiden" },
	{ "NITRO NOODLES", "#fdd835", "#c62828", "monoposto" },
	{ "BLUE FLAME", "#00acc1", "#ffffff", "ringmeister" },
	{ "GEARHEAD GP", "#8e24aa", "#b2ff59", "monoposto" },
	{ "VOLT RACING", "#212121", "#00e676", "cottonmouth" },
}

local function family(name: string, weight: Enum.FontWeight?): Font
	return Font.new(`rbxasset://fonts/families/{name}.json`, weight or Enum.FontWeight.Regular)
end

-- ---------------------------------------------------------------------------------------------
-- Pieces

local function part(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, collide: boolean?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = collide == true
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Parent = parent
	return p
end

-- A wheel or anything round on its side: a cylinder `d` across and `w` thick, its axis along cf's X.
local function disc(parent: Instance, d: number, w: number, cf: CFrame, color: Color3, material: Enum.Material?): Part
	return part(parent, Vector3.new(w, d, d), cf, color, material, false, Enum.PartType.Cylinder)
end

-- A post or pipe standing up: a cylinder `d` across and `h` tall.
local function post(parent: Instance, d: number, h: number, cf: CFrame, color: Color3, material: Enum.Material?, collide: boolean?): Part
	return part(parent, Vector3.new(h, d, d), cf * CFrame.Angles(0, 0, math.pi / 2), color, material, collide, Enum.PartType.Cylinder)
end

-- A heading (dx, dz) as a turn about Y: a part's +Z then points that way.
local function yaw(dx: number, dz: number): number
	return math.atan2(dx, dz)
end

-- A flat painted piece: its middle (x, z), the way it runs (dx, dz), its length along that and
-- width across, top at `top` (TOP).
local function slab(parent: Instance, x: number, z: number, dx: number, dz: number, len: number, wid: number, color: Color3, top: number?, material: Enum.Material?): Part
	local t = top or TOP
	return part(parent, Vector3.new(wid, THICK, len), CFrame.new(x, t - THICK / 2, z) * CFrame.Angles(0, yaw(dx, dz), 0), color, material)
end

-- A flat right-angled triangle (one WedgePart on its side): the right angle at (px, pz), one leg
-- l1 long along (ux, uz), the other l2 long along (vx, vz).
local function corner(parent: Instance, px: number, pz: number, ux: number, uz: number, l1: number, vx: number, vz: number, l2: number, color: Color3, material: Enum.Material?)
	if l1 < 0.05 or l2 < 0.05 then
		return
	end
	local u = Vector3.new(ux, 0, uz)
	local v = Vector3.new(vx, 0, vz)
	local xAxis = u:Cross(v).Unit
	-- WedgePart: right angle at local (y = -h/2, z = +l/2); legs along local -Z and +Y.
	local centre = Vector3.new(px, TOP - THICK / 2, pz) + v * (l2 / 2) + u * (l1 / 2)
	local w = Instance.new("WedgePart")
	w.Anchored = true
	w.CanCollide = false
	w.CanTouch = false
	w.CanQuery = false
	w.CastShadow = false
	w.TopSurface = Enum.SurfaceType.Smooth
	w.BottomSurface = Enum.SurfaceType.Smooth
	w.Material = material or Enum.Material.SmoothPlastic
	w.Color = color
	w.Size = Vector3.new(THICK, l2, l1)
	w.CFrame = CFrame.fromMatrix(centre, xAxis, v, -u)
	w.Parent = parent
end

-- A ring's piece between angles a and b round (cx, cz), from radius r0 out to r1, as a
-- trapezoid: a block between the two chords, and a triangle at each end (`full`), or the block
-- alone (thin strips, where the ends' slivers don't show).
local function band(parent: Instance, cx: number, cz: number, a: number, b: number, r0: number, r1: number, color: Color3, full: boolean, material: Enum.Material?, top: number?)
	local h = math.abs(b - a) / 2
	local m = (a + b) / 2
	local mx, mz = math.cos(m), math.sin(m)
	-- Along the chord, from a's end to b's.
	local sgn = if b >= a then 1 else -1
	local tx, tz = -mz * sgn, mx * sgn
	local cosH, sinH = math.cos(h), math.sin(h)
	local d0, d1 = r0 * cosH, r1 * cosH
	local inner = 2 * r0 * sinH
	local mid = (d0 + d1) / 2
	slab(parent, cx + mx * mid, cz + mz * mid, tx, tz, inner, d1 - d0, color, top, material)
	if full then
		local wide = (r1 - r0) * sinH
		for _, e in { -1, 1 } do
			-- The end's right angle: on the outer chord's line, at the block's end.
			local px, pz = cx + mx * d1 + tx * e * r0 * sinH, cz + mz * d1 + tz * e * r0 * sinH
			corner(parent, px, pz, tx * e, tz * e, wide, -mx, -mz, d1 - d0, color, material)
		end
	end
end

-- Words on a part's face (a SurfaceGui with a label filling it).
local function words(p: BasePart, text: string, color: Color3, face: Enum.NormalId?, stroke: Color3?, font: Font?, ppu: number?, maxDistance: number?)
	local g = Instance.new("SurfaceGui")
	g.Face = face or Enum.NormalId.Front
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = ppu or 20
	g.LightInfluence = 0
	g.MaxDistance = maxDistance or 900
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromScale(1, 1)
	l.Text = text
	l.TextScaled = true
	l.TextColor3 = color
	l.FontFace = font or family("LuckiestGuy")
	if stroke then
		local st = Instance.new("UIStroke")
		st.Thickness = 3
		st.Color = stroke
		st.LineJoinMode = Enum.LineJoinMode.Round
		st.Parent = l
	end
	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0.08, 0), UDim.new(0.08, 0)
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0.02, 0), UDim.new(0.02, 0)
	pad.Parent = l
	SignText.mark(l)
	l.Parent = g
	g.Parent = p
end

-- A sponsor's logo board face (TrialScenery's sponsors), on a part's face.
local function logo(p: BasePart, k: number, face: Enum.NormalId?, maxDistance: number?)
	local s = TrialScenery.SPONSORS[(k - 1) % #TrialScenery.SPONSORS + 1]
	local g = Instance.new("SurfaceGui")
	g.Face = face or Enum.NormalId.Front
	g.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	-- The canvas takes the face's own shape (never stretched): the 960 x 280 logo in its middle,
	-- the rest of the board in the sponsor's colour.
	local f = g.Face
	local size = p.Size
	local w, h = size.X, size.Y
	if f == Enum.NormalId.Left or f == Enum.NormalId.Right then
		w = size.Z
	elseif f == Enum.NormalId.Top or f == Enum.NormalId.Bottom then
		h = size.Z
	end
	local aspect = math.max(w, 0.01) / math.max(h, 0.01)
	local cw, ch = 960, 280
	if aspect > cw / ch then
		cw = math.floor(ch * aspect + 0.5)
	else
		ch = math.floor(cw / aspect + 0.5)
	end
	g.CanvasSize = Vector2.new(cw, ch)
	g.LightInfluence = 0
	g.MaxDistance = maxDistance or 500
	local back = Instance.new("Frame")
	back.Size = UDim2.fromScale(1, 1)
	back.BorderSizePixel = 0
	back.BackgroundColor3 = Color3.fromHex(s.bottom)
	back.Parent = g
	local holder = Instance.new("Frame")
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.5)
	holder.Size = UDim2.fromOffset(960, 280)
	holder.BackgroundTransparency = 1
	holder.Parent = back
	TrialScenery.logo(holder :: any, s)
	g.Parent = p
end

local lamps: { BasePart } = {}
-- A lamp that glows at night (client: Neon from dusk to dawn).
local function lamp(p: BasePart): BasePart
	p:SetAttribute("Lamp", true)
	table.insert(lamps, p)
	return p
end

-- ---------------------------------------------------------------------------------------------
-- What goes where: each piece is a builder in a cell, in a tier. `needs`: the game's models it
-- uses (built only once their meshes are in, never as stand-in boxes).

type Cell = { key: string, x: number, z: number, tiers: { [string]: { (Instance) -> () } }, needs: { [string]: { string } }, of: { [string]: string } }
local cells: { [string]: Cell } = {}
local REACH = { far = FAR, base = BASE, mid = MID, near = NEAR, fine = FINE }
-- Each tier's reach on phones and low graphics settings, as a share of the above.
local LOW: { [string]: number } = { far = 1, base = 0.55, mid = 0.45, near = 0.4, fine = 0.6 }

-- Pieces that need car models loaded (needs: Builder ids) go in a tier of their own for those
-- ids, so the rest of their cell never waits on them.
local function add(tier: string, x: number, z: number, fn: (Instance) -> (), needs: { string }?)
	local cx, cz = math.floor(x / CELL), math.floor(z / CELL)
	local key = `{cx}:{cz}`
	local c = cells[key]
	if not c then
		c = { key = key, x = (cx + 0.5) * CELL, z = (cz + 0.5) * CELL, tiers = { far = {}, base = {}, mid = {}, near = {}, fine = {} }, needs = {}, of = {} }
		cells[key] = c
	end
	local slot = tier
	if needs and #needs > 0 then
		slot = tier .. "+" .. table.concat(needs, ",")
		if not c.tiers[slot] then
			c.tiers[slot] = {}
			c.needs[slot] = table.clone(needs)
			c.of[slot] = tier
		end
	end
	table.insert(c.tiers[slot], fn)
end

-- ---------------------------------------------------------------------------------------------
-- People: fans in the stands, crews in the garages, guests in the paddock. Blocky like the game's
-- own players (a torso, head, arms, legs, hair or a cap), in a few poses. Each is planned once
-- (pure, seeded) so the near tier (torso, head) and the fine tier (arms, hair, flags) agree.

type Person = { cf: CFrame, shirt: Color3, skin: Color3, hair: Color3, pants: Color3, pose: number, cap: Color3?, flag: Color3? }

local function personOf(rng: Random, cf: CFrame, shirt: Color3?): Person
	local pose = rng:NextNumber()
	return {
		cf = cf,
		shirt = shirt or Color3.fromHex(FANS[rng:NextInteger(1, #FANS)]),
		skin = Color3.fromHex(SKIN[rng:NextInteger(1, #SKIN)]),
		hair = Color3.fromHex(HAIR[rng:NextInteger(1, #HAIR)]),
		pants = Color3.fromHex(PANTS[rng:NextInteger(1, #PANTS)]),
		-- 0 arms down, 1 both up (cheering), 2 one up (waving a flag)
		pose = if pose < 0.55 then 0 elseif pose < 0.82 then 1 else 2,
		cap = if rng:NextNumber() < 0.35 then Color3.fromHex(FANS[rng:NextInteger(1, #FANS)]) else nil,
		flag = if rng:NextNumber() < 0.6 then Color3.fromHex(FANS[rng:NextInteger(1, #FANS)]) else nil,
	}
end

-- A rounded head, like an avatar's.
local function plainHead(m: Instance, cf: CFrame, size: Vector3, color: Color3): BasePart
	local x = part(m, size, cf, color)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Head
	mesh.Parent = x
	return x
end

-- The near part of a seated person (cf: the seat's top, facing the way they look): the size of the
-- townspeople who take their place up close.
local function seatedNear(m: Instance, p: Person): BasePart
	part(m, Vector3.new(1.54, 2.43, 1), p.cf * CFrame.new(0, 1.21, 0.1), p.shirt)
	return plainHead(m, p.cf * CFrame.new(0, 2.98, -0.05), Vector3.one * 1.19, p.skin)
end

-- Their lap, and a face (fine).
local FACE_KEYS = { "smile", "grin", "joy", "smile", "cool", "freckle", "wink" }
local function lap(m: Instance, p: Person)
	part(m, Vector3.new(1.52, 0.76, 1.3), p.cf * CFrame.new(0, 0.38, -0.95), p.pants)
end
local function faceOn(head: BasePart, p: Person)
	local at = p.cf.Position
	local id = AvatarFaces.faces[FACE_KEYS[math.floor(math.abs(at.X * 7 + at.Z * 13)) % #FACE_KEYS + 1]] or 0
	if id ~= 0 then
		local x = Instance.new("Decal")
		x.Face = Enum.NormalId.Front
		Pictures.set(x, "Texture", id)
		x.Parent = head
	end
end

-- Arms, hair or a cap, and what they hold (fine).
local function upperFine(m: Instance, p: Person, base: CFrame)
	-- base: the shoulders' middle (the torso's top).
	local ARM = 0.65
	local out = (1.54 + ARM) / 2
	if p.pose == 0 then
		for _, s in { -1, 1 } do
			part(m, Vector3.new(ARM, 1.7, ARM), base * CFrame.new(s * out, -0.88, -0.2) * CFrame.Angles(math.rad(18), 0, 0), p.shirt)
		end
	elseif p.pose == 1 then
		for _, s in { -1, 1 } do
			part(m, Vector3.new(ARM, 1.5, ARM), base * CFrame.new(s * out, 0.55, 0), p.shirt)
			part(m, Vector3.new(ARM, 0.5, ARM), base * CFrame.new(s * out, 1.55, 0), p.skin)
		end
	else
		part(m, Vector3.new(ARM, 1.7, ARM), base * CFrame.new(-out, -0.88, -0.2) * CFrame.Angles(math.rad(18), 0, 0), p.shirt)
		part(m, Vector3.new(ARM, 1.5, ARM), base * CFrame.new(out, 0.55, 0), p.shirt)
		part(m, Vector3.new(ARM, 0.5, ARM), base * CFrame.new(out, 1.55, 0), p.skin)
		if p.flag then
			part(m, Vector3.new(0.12, 3.4, 0.12), base * CFrame.new(out, 2.6, -0.4), STEEL_DARK)
			part(m, Vector3.new(0.08, 1.3, 2.1), base * CFrame.new(out, 3.6, 0.65), p.flag)
		end
	end
	local head = base * CFrame.new(0, 0.6, 0)
	plainHead(m, head * CFrame.new(0, 0.44, 0.07) * CFrame.Angles(0.26, 0, 0), Vector3.new(1.3, 0.62, 1.3), p.cap or p.hair)
	if p.cap then
		part(m, Vector3.new(1.0, 0.12, 0.7), head * CFrame.new(0, 0.28, -0.85), p.cap)
	end
end

-- ---- Townspeople ----------------------------------------------------------------------------
-- Up close everyone here is one of the game's own townspeople (client/TownLife's figures: legs
-- that bend, a rounded body in a tee, polo, jacket or hoodie, a face, hair or a hat), posed for
-- what they're doing. Further off (NEAR) they're a few plain parts in the same colours, which is
-- all that reads at that size.

local K = TownLife._K :: number -- studs per figure unit
local LEG = TownLife.LEG :: number
local SIT = TownLife.SIT_HIP :: number
local THIGH, SHIN = TownLife.THIGH :: number, TownLife.SHIN :: number
local HAND = 0.205 -- shoulder to hand (figure units)
local ARM_R = 9 -- the right arm's bone in TownLife.pose's bones

local function hex(c: Color3): string
	return "#" .. c:ToHex()
end

-- An arm's turn at the shoulder: out to the side (roll; + raises the right arm, - the left) and
-- forward (pitch; - lifts it in front).
local function arm(roll: number, pitch: number): CFrame
	return CFrame.Angles(pitch, 0, 0) * CFrame.Angles(0, 0, roll)
end

-- Knees bent so the hips sit `dip` (figure units) lower.
local function bend(dip: number): { { number } }
	local a = math.acos(math.clamp(1 - dip / (THIGH + SHIN), -1, 1))
	return { { -a, 2 * a }, { -a, 2 * a } }
end

-- A townsperson for a Person (its seed in `id`): their own look, in the Person's shirt where
-- `dressed` (fans in colours, crews in overalls).
local function townsperson(id: string, p: Person, dressed: boolean?): any
	local t = TownLife.person(id, "", { 0, 0 })
	t.type = "walker"
	if dressed then
		t.colors.shirt = hex(p.shirt)
		t.colors.pants = hex(p.pants)
		t.look.skirt = nil
		if t.look.top == "jacket" or t.look.top == "hoodie" then
			t.look.coat = hex(p.shirt)
		end
	end
	if p.cap then
		t.look.hair = "cap"
		t.look.hat = hex(p.cap)
	end
	return t
end

-- A pose by name, at time `t` (seconds; 0 for a still one), for a figure (its seed `k`):
--   stand   arms easy at the sides, looking about
--   cheer   both arms up, pumping, a little hop
--   fist    one fist pumping in the air
--   wave    one arm waving over the head (a flag if they hold one)
--   clap    hands together in front
--   sit / sitclap   seated, hands on knees or clapping
--   crouch  down on the haunches, hands forward (at a car's wheel)
--   kneel   one knee down, working low
--   point   one arm out in front
--   phone   looking down at a tablet held in both hands
local function poseOf(kind: string, t: number, k: number, headT: number?): any
	local ph = t * 1 + k * 1.7
	local legs = { { 0, 0 }, { 0, 0 } }
	local hip, lean, nod, look = LEG, 0, 0, math.sin((headT or t) * 0.4 + k) * 0.25
	local arms = { arm(-0.08, 0.05), arm(0.08, 0.05) }
	if kind == "cheer" then
		local pump = math.sin(ph * 7) * 0.14
		hip = LEG + math.max(0, math.sin(ph * 7)) * 0.03
		-- (Near straight up, each a little more or less forward: fans sit shoulder to shoulder, and
		-- wider arms go through the next one's.)
		local fwd = -0.08 - (k * 0.37) % 1 * 0.34
		arms = { arm(-2.98 - pump, fwd), arm(2.98 + pump, fwd) }
		nod = -0.25
	elseif kind == "fist" then
		arms = { arm(-0.1, 0.05), arm(2.95 + math.sin(ph * 6) * 0.14, -0.5) }
		nod = -0.15
	elseif kind == "wave" then
		arms = { arm(-0.1, 0.05), arm(2.9 + math.sin(ph * 4) * 0.2, -0.1) }
		nod = -0.2
	elseif kind == "clap" then
		local c = 0.32 + math.sin(ph * 9) * 0.14
		arms = { arm(c, -1.15), arm(-c, -1.15) }
	elseif kind == "sit" or kind == "sitclap" then
		hip = SIT
		legs = { { -math.pi / 2, math.pi / 2 }, { -math.pi / 2, math.pi / 2 } }
		if kind == "sitclap" then
			local c = 0.32 + math.sin(ph * 9) * 0.14
			arms = { arm(c, -1.1), arm(-c, -1.1) }
		else
			arms = { arm(0.15, -0.75), arm(-0.15, -0.75) }
		end
	elseif kind == "crouch" then
		hip = LEG - 0.13
		legs = bend(0.13)
		lean = 0.45
		nod = 0.3
		arms = { arm(0.2, -1.25 + math.sin(ph * 3) * 0.1), arm(-0.2, -1.3) }
	elseif kind == "kneel" then
		hip = LEG - 0.1
		legs = { { -1.4, 1.45 }, { 0.25, 1.4 } }
		lean = 0.35
		nod = 0.25
		arms = { arm(0.15, -1.0), arm(-0.15, -1.1 + math.sin(ph * 2.5) * 0.15) }
	elseif kind == "point" then
		arms = { arm(-0.1, 0.05), arm(0.05, -1.5) }
	elseif kind == "phone" then
		nod = 0.45
		arms = { arm(0.35, -1.0), arm(-0.35, -1.0) }
	end
	return { hip = hip, lean = lean, twist = 0, nod = nod, look = look, legs = legs, arms = arms }
end

-- Poses figure `fig` at `base` (its feet, facing base's +Z), now; returns its bones.
local function placeFigure(fig: any, base: CFrame, pose: any): { CFrame }
	local list: { BasePart } = {}
	local cfs: { CFrame } = {}
	local bones = TownLife.pose(fig, base, pose, nil, list, cfs)
	for i, x in list do
		x.CFrame = cfs[i]
	end
	return bones
end

-- Where a seated figure's base goes from its seat's top: thighs on the seat, not in it, and far
-- enough forward for its shins to hang clear of the seat's front with its shoes on the floor.
local function onSeat(human: boolean?): CFrame
	return CFrame.new(0, (if human then 0.36 else 0.28) - SIT * K, 0.05)
end

-- A flag on a pole in a figure's right hand (two parts, placed from its bones).
local function flagAt(bones: { CFrame }): (CFrame, CFrame)
	local hand = bones[ARM_R] * CFrame.new(0, -HAND * K, 0)
	return hand * CFrame.new(0, -1.5, 0), hand * CFrame.new(0, -2.55, 1.05)
end
local FLAG_POLE, FLAG_CLOTH = Vector3.new(0.12, 3.4, 0.12), Vector3.new(0.08, 1.3, 2.1)

-- What a standing Person does, from its pose number (0 arms down, 1 cheering, 2 waving).
local function standKind(p: Person): string
	return if p.pose == 1 then "cheer" elseif p.pose == 2 then "wave" else "stand"
end

-- A standing person as a few plain parts (from afar), `low` studs lower when crouched.
local function plainStanding(b: Instance, p: Person, low: number): BasePart
	part(b, Vector3.new(1.54, 1.75, 1), p.cf * CFrame.new(0, 2.9 - low, 0), p.shirt)
	part(b, Vector3.new(1.54, 2.05 - low, 0.8), p.cf * CFrame.new(0, 1.02 - low / 2, 0), p.pants)
	local head = plainHead(b, p.cf * CFrame.new(0, 4.37 - low, 0), Vector3.one * 1.19, p.skin)
	plainHead(b, p.cf * CFrame.new(0, 4.8 - low, 0.07) * CFrame.Angles(0.26, 0, 0), Vector3.new(1.3, 0.62, 1.3), p.cap or p.hair)
	return head
end

-- The townspeople each cell's people are, built only within FINE (client/Raceway.attach keeps
-- them): keyed by the cell's model, the Person and what they're doing.
local FOLK: { [Instance]: { { p: Person, kind: string, dressed: boolean } } } = {}

-- A person in a cell (its near tier): `p.cf` between their feet (or their seat's top, for "sit"
-- kinds), facing its -Z. Plain parts in the cell's Band (shown from further off than FINE), and
-- the townsperson up close (attach builds it). `kind`: what they're doing (poseOf); by default
-- from p.pose. `tier` "fine" is left over from when the fine parts were drawn here: nothing.
local function standing(m: Instance, p: Person, tier: string, kind: string?, plain: boolean?)
	if tier ~= "near" then
		return
	end
	local what = kind or standKind(p)
	local band = m:FindFirstChild("Band")
	if not band then
		band = Instance.new("Model")
		band.Name = "Band"
		band.Parent = m
	end
	local b = band :: Instance
	if what == "sit" or what == "sitclap" then
		seatedNear(b, p)
	else
		plainStanding(b, p, if what == "crouch" or what == "kneel" then 1.4 else 0)
	end
	local list = FOLK[m]
	if not list then
		list = {}
		FOLK[m] = list
	end
	table.insert(list, { p = p, kind = what, dressed = plain ~= true })
end

-- Builds a cell's townspeople (FOLK) into `into`, in track space.
local function buildFolk(into: Instance, specs: { { p: Person, kind: string, dressed: boolean } })
	for _, f in specs do
		local p = f.p
		local x, z = p.cf.Position.X, p.cf.Position.Z
		local fig = TownLife.figure(townsperson(`rw{math.floor(x * 7)}:{math.floor(z * 13)}`, p, f.dressed), into)
		local turned = p.cf * CFrame.Angles(0, math.pi, 0)
		local base = if f.kind == "sit" or f.kind == "sitclap" then turned * onSeat(fig.human) else turned
		local bones = placeFigure(fig, base, poseOf(f.kind, 0, x + z))
		if f.kind == "wave" and p.flag then
			local a, b = flagAt(bones)
			part(into, FLAG_POLE, a, STEEL_DARK)
			part(into, FLAG_CLOTH, b, p.flag)
		end
	end
end

-- ---- The crowd in the stands --------------------------------------------------------------------
-- Every seat's fan, in runs of up to 12 along a row (a segment). Within LIVE of the camera (the
-- nearest LIVE_MAX runs) they're townspeople, moving: clapping in their seats, on their feet
-- cheering as cars come by, and a wave that goes round the stands now and then. Further off, the
-- plain fans (seatedNear, and upperFine within FINE).

type Segment = { x: number, z: number, fans: { Person }, state: string, model: Model?, figs: { any }?, flags: { { BasePart } }?, excite: number, stand: boolean?, calm: boolean?, job: any?, want: string? }
local SEGMENTS: { Segment } = {}
local LIVE = 170
local LIVE_MAX, LIVE_MAX_PHONE = 18, 6
local FAST = 70 -- camera studs a second past which the crowd is drawn for racing (stepCrowd)

local function rowOf(base: CFrame, len: number, seed: number, every: number): { Person }
	local rng = Random.new(seed)
	local out = {}
	local x = -len / 2 + 1.6
	while x < len / 2 - 1 do
		if rng:NextNumber() < 0.78 then
			table.insert(out, personOf(rng, base * CFrame.new(x + rng:NextNumber(-0.15, 0.15), 0, 0)))
		end
		x += every
	end
	return out
end

local function crowdRow(base: CFrame, len: number, seed: number, every: number)
	local fans = rowOf(base, len, seed, every)
	local i = 1
	while i <= #fans do
		local seg: { Person } = {}
		for j = i, math.min(#fans, i + 11) do
			table.insert(seg, fans[j])
		end
		local mid = seg[(#seg + 1) // 2].cf.Position
		table.insert(SEGMENTS, { x = mid.X, z = mid.Z, fans = seg, state = "none", excite = 0.3 })
		i += 12
	end
end

-- A standing crowd (at the podium, by the fences): fans at `spots` (each between their feet,
-- facing its -Z), always on their feet and cheering, in runs of 12.
local function crowdStanding(spots: { CFrame }, seed: number, calm: boolean?)
	local rng = Random.new(seed)
	local i = 1
	while i <= #spots do
		local seg: { Person } = {}
		for j = i, math.min(#spots, i + 11) do
			table.insert(seg, personOf(rng, spots[j]))
		end
		local mid = seg[(#seg + 1) // 2].cf.Position
		table.insert(SEGMENTS, { x = mid.X, z = mid.Z, fans = seg, state = "none", excite = 1, stand = true, calm = calm })
		i += 12
	end
end

-- ---------------------------------------------------------------------------------------------
-- The floor: the arena's lawn, mown in stripes, kept for good.

local function floor(folder: Instance)
	local I = R.INSIDE
	local W = 40
	local n = math.ceil((I.z1 - I.z0) / W)
	local step = (I.z1 - I.z0) / n
	local m = Instance.new("Model")
	m.Name = "Floor"
	for k = 0, n - 1 do
		local z0 = I.z0 + k * step
		local p = part(m, Vector3.new(I.x1 - I.x0, 1, step), CFrame.new((I.x0 + I.x1) / 2, GROUND - 0.5, z0 + step / 2), if k % 2 == 0 then LAWN else LAWN2, Enum.Material.Grass, true)
		p.Name = "Lawn"
		p.CanQuery = true
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.CFrame = PLACE * d.CFrame
		end
	end
	m.Parent = folder
end

-- ---------------------------------------------------------------------------------------------
-- The track

local function trackSurface()
	local HALF, EDGE, KERB = R.HALF, R.EDGE, R.KERB
	for idx, p in R.PIECES do
		if p.kind == "arc" then
			local ro = p.r + EDGE + KERB
			local n = math.max(2, math.ceil(math.abs(p.da) * (p.r + HALF) / 10))
			for k = 0, n - 1 do
				local a = p.a0 + p.da * k / n
				local b = p.a0 + p.da * (k + 1) / n
				local mx, mz = p.cx + math.cos((a + b) / 2) * p.r, p.cz + math.sin((a + b) / 2) * p.r
				add("base", mx, mz, function(m)
					band(m, p.cx, p.cz, a, b, p.r - HALF, p.r + HALF, ASPHALT, true)
					band(m, p.cx, p.cz, a, b, p.r - EDGE, p.r - HALF, WHITE, false)
					band(m, p.cx, p.cz, a, b, p.r + HALF, p.r + EDGE, WHITE, false)
				end)
			end
			-- The same bend for the far tier, in longer pieces (asphalt and its white edges): past
			-- the base tier's reach (much closer on phones and low settings) the track stays a
			-- ribbon round the lawn instead of breaking into separate curves. (Same colours at
			-- the same height as the near track, so the two never show a seam while they swap.)
			local fn = math.max(2, math.ceil(math.abs(p.da) * (p.r + HALF) / FAR_PIECE))
			for k = 0, fn - 1 do
				local a = p.a0 + p.da * k / fn
				local b = p.a0 + p.da * (k + 1) / fn
				local mx, mz = p.cx + math.cos((a + b) / 2) * p.r, p.cz + math.sin((a + b) / 2) * p.r
				add("far", mx, mz, function(m)
					band(m, p.cx, p.cz, a, b, p.r - HALF, p.r + HALF, ASPHALT, true)
					band(m, p.cx, p.cz, a, b, p.r - EDGE, p.r - HALF, WHITE, false)
					band(m, p.cx, p.cz, a, b, p.r + HALF, p.r + EDGE, WHITE, false)
				end)
			end
			-- Kerbs both sides, in 4-stud blocks of red and white.
			local kn = math.max(2, math.ceil(math.abs(p.da) * ro / 4))
			for k = 0, kn - 1 do
				local a = p.a0 + p.da * k / kn
				local b = p.a0 + p.da * (k + 1) / kn
				local mx, mz = p.cx + math.cos((a + b) / 2) * p.r, p.cz + math.sin((a + b) / 2) * p.r
				local c = if k % 2 == 0 then RED else WHITE
				add("base", mx, mz, function(m)
					band(m, p.cx, p.cz, a, b, p.r - EDGE - KERB, p.r - EDGE, c, false, nil, KERB_TOP)
					band(m, p.cx, p.cz, a, b, p.r + EDGE, p.r + EDGE + KERB, c, false, nil, KERB_TOP)
				end)
			end
			-- The gravel trap round the outside, out to GRAVEL.
			local gn = math.max(2, math.ceil(math.abs(p.da) * (p.r + R.GRAVEL) / 24))
			local side = -p.turn
			for k = 0, gn - 1 do
				local a = p.a0 + p.da * k / gn
				local b = p.a0 + p.da * (k + 1) / gn
				local r0 = if side > 0 then p.r + EDGE + KERB else p.r - R.GRAVEL
				local r1 = if side > 0 then p.r + R.GRAVEL else p.r - EDGE - KERB
				-- (Outside of a bend is away from its middle: the outer radii.)
				r0, r1 = p.r + EDGE + KERB, p.r + R.GRAVEL
				local mx, mz = p.cx + math.cos((a + b) / 2) * (r0 + r1) / 2, p.cz + math.sin((a + b) / 2) * (r0 + r1) / 2
				add("base", mx, mz, function(m)
					band(m, p.cx, p.cz, a, b, r0, r1, GRAVEL, true, Enum.Material.Sand)
				end)
			end
		else
			local dx, dz = p.bx - p.ax, p.bz - p.az
			local len = math.sqrt(dx * dx + dz * dz)
			dx, dz = dx / len, dz / len
			local rx, rz = -dz, dx
			-- Split where the start line crosses (the main straight) and into pieces of at most 180.
			local cuts = { 0, len }
			if idx == 2 then
				local s = R.START.z - p.az
				cuts = { 0, s - 2, s + 2, len }
			end
			for ci = 1, #cuts - 1 do
				local from, to = cuts[ci], cuts[ci + 1]
				local chequer = idx == 2 and ci == 2
				local pieces = math.max(1, math.ceil((to - from) / 180))
				for q = 0, pieces - 1 do
					local s0 = from + (to - from) * q / pieces
					local s1 = from + (to - from) * (q + 1) / pieces
					local sm = (s0 + s1) / 2
					local x, z = p.ax + dx * sm, p.az + dz * sm
					add("base", x, z, function(m)
						if chequer then
							-- The start/finish line: two rows of black and white squares.
							for row = 0, 1 do
								for col = 0, 19 do
									local off = -HALF + 1 + col * 2
									local along = s0 + 1 + row * 2
									local white = (row + col) % 2 == 0
									slab(m, p.ax + dx * along + rx * off, p.az + dz * along + rz * off, dx, dz, 2, 2, if white then WHITE else BLACK)
								end
							end
						else
							slab(m, x, z, dx, dz, s1 - s0, HALF * 2, ASPHALT)
						end
						for _, side in { -1, 1 } do
							local o = side * (HALF + R.LINE / 2)
							slab(m, x + rx * o, z + rz * o, dx, dz, s1 - s0, R.LINE, WHITE)
						end
					end)
				end
			end
			-- The far tier's copy of the straight (see the bends'): asphalt and white edges.
			local fpieces = math.max(1, math.ceil(len / 180))
			for q = 0, fpieces - 1 do
				local s0, s1 = len * q / fpieces, len * (q + 1) / fpieces
				local sm = (s0 + s1) / 2
				local x, z = p.ax + dx * sm, p.az + dz * sm
				add("far", x, z, function(m)
					slab(m, x, z, dx, dz, s1 - s0, HALF * 2, ASPHALT)
					for _, side in { -1, 1 } do
						local o = side * (HALF + R.LINE / 2)
						slab(m, x + rx * o, z + rz * o, dx, dz, s1 - s0, R.LINE, WHITE)
					end
				end)
			end
			-- Kerbs running on 12 studs past the bends either end.
			for _, e in { { 0, 12 }, { len - 12, len } } do
				local n = 3
				for k = 0, n - 1 do
					local s0 = e[1] + (e[2] - e[1]) * k / n
					local s1 = e[1] + (e[2] - e[1]) * (k + 1) / n
					local sm = (s0 + s1) / 2
					local c = if k % 2 == 0 then WHITE else RED
					add("base", p.ax + dx * sm, p.az + dz * sm, function(m)
						for _, side in { -1, 1 } do
							-- (Not on the pit lane's side of the main straight.)
							if idx == 2 and side > 0 then
								continue
							end
							local o = side * (R.EDGE + R.KERB / 2)
							slab(m, p.ax + dx * sm + rx * o, p.az + dz * sm + rz * o, dx, dz, s1 - s0, R.KERB, c, KERB_TOP)
						end
					end)
				end
			end
			-- The gravel traps carried on along the straight past a bend (60 after, 20 before), on
			-- the side the bend's outside is (shared/Raceway.trap).
			local prev = R.PIECES[(idx - 2) % #R.PIECES + 1]
			local nextP = R.PIECES[idx % #R.PIECES + 1]
			for _, run in { { 0, math.min(60, len), -prev.turn }, { math.max(0, len - 20), len, -nextP.turn } } do
				local s0, s1, side = run[1], run[2], run[3]
				if s1 - s0 > 1 and not (idx == 2 and side > 0) then
					local off = side * (R.EDGE + R.KERB + (R.GRAVEL - R.EDGE - R.KERB) / 2)
					local sm = (s0 + s1) / 2
					-- (After the kerb's 12 studs the gravel starts at the line, so no lawn shows.)
					add("base", p.ax + dx * sm, p.az + dz * sm, function(m)
						slab(m, p.ax + dx * sm + rx * off, p.az + dz * sm + rz * off, dx, dz, s1 - s0, R.GRAVEL - R.EDGE - R.KERB, GRAVEL, nil, Enum.Material.Sand)
					end)
				end
			end
		end
	end
end

-- The grid's slots: an open white box for each car, a number on the asphalt beside it, near.
local function gridSlots()
	for i, g in R.GRID do
		add("near", g.x, g.z, function(m)
			local y = TOP + 0.1
			local w, d, t = 12, 16, 0.6
			-- (0.4 thick, its top 0.3 over the asphalt: well clear of it up close.)
			part(m, Vector3.new(w, 0.4, t), CFrame.new(g.x, y, g.z + d / 2), WHITE)
			part(m, Vector3.new(t, 0.4, d * 0.6), CFrame.new(g.x - w / 2 + t / 2, y, g.z + d / 2 - d * 0.3), WHITE)
			part(m, Vector3.new(t, 0.4, d * 0.6), CFrame.new(g.x + w / 2 - t / 2, y, g.z + d / 2 - d * 0.3), WHITE)
			local num = part(m, Vector3.new(5, 0.4, 5), CFrame.new(g.x + (if g.x < R.START.x then -9.5 else 9.5), y, g.z + d / 2 - 3), WHITE)
			num.Transparency = 1
			local gui = Instance.new("SurfaceGui")
			gui.Face = Enum.NormalId.Top
			gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			gui.PixelsPerStud = 24
			gui.LightInfluence = 1
			gui.MaxDistance = 220
			local l = Instance.new("TextLabel")
			l.BackgroundTransparency = 1
			l.Size = UDim2.fromScale(1, 1)
			l.Text = tostring(i)
			l.TextScaled = true
			l.TextColor3 = WHITE
			l.FontFace = family("LuckiestGuy")
			l.Rotation = 180
			SignText.mark(l)
			l.Parent = gui
			gui.Parent = num
		end)
	end
end

-- ---------------------------------------------------------------------------------------------
-- The pit lane: its asphalt, each team's box painted in front of its garage, the pit wall with
-- its catch fence and the teams' stands on it, and a gantry at each end (PIT IN / PIT OUT, the
-- speed limit and the exit light).

-- A run of catch fence from a to b (y: its foot): steel posts leaning in at the top, mesh panels
-- between them, cables along the top (near), the mesh's frame (fine).
local function catchFence(m: Instance, a: Vector3, b: Vector3, h: number, tier: string, inward: number?)
	local len = (b - a).Magnitude
	if len < 2 then
		return
	end
	local mid = (a + b) / 2
	local cf = CFrame.lookAt(mid, mid + (b - a))
	local lean = math.rad(14) * (inward or 0)
	local n = math.max(1, math.ceil(len / 12))
	if tier == "near" then
		for k = 0, n do
			local p = a:Lerp(b, k / n)
			local base = CFrame.new(p) * cf.Rotation
			part(m, Vector3.new(0.7, h, 0.7), base * CFrame.new(0, h / 2, 0), STEEL_DARK, Enum.Material.Metal)
			if inward then
				part(m, Vector3.new(0.5, 3.2, 0.5), base * CFrame.new(0, h, 0) * CFrame.Angles(0, 0, lean) * CFrame.new(0, 1.6, 0), STEEL_DARK, Enum.Material.Metal)
			end
		end
		local mesh = part(m, Vector3.new(0.12, h - 1, len), cf * CFrame.new(0, h / 2 + 0.3, 0), STEEL, Enum.Material.DiamondPlate)
		mesh.Transparency = 0.7
		part(m, Vector3.new(0.3, 0.3, len), cf * CFrame.new(0, h - 0.2, 0), STEEL_DARK, Enum.Material.Metal)
		part(m, Vector3.new(0.3, 0.3, len), cf * CFrame.new(0, 0.6, 0), STEEL_DARK, Enum.Material.Metal)
	else
		-- Three cables along the top, a mid rail, the panels' joins.
		for _, y in { h * 0.35, h * 0.68 } do
			part(m, Vector3.new(0.18, 0.18, len), cf * CFrame.new(0.15, y, 0), STEEL_DARK, Enum.Material.Metal)
		end
		if inward then
			for k = 1, 3 do
				local up = CFrame.new(0, h, 0) * CFrame.Angles(0, 0, lean) * CFrame.new(0, k * 0.9, 0)
				part(m, Vector3.new(0.12, 0.12, len), cf * up, STEEL_DARK, Enum.Material.Metal)
			end
		end
	end
end

local function pitLane()
	local P = R.PIT
	local step = 160
	local z = P.z0
	while z < P.z1 - 1 do
		local z1 = math.min(P.z1, z + step)
		local zm = (z + z1) / 2
		local za, zb = z, z1
		add("base", (P.laneX0 + P.x1) / 2, zm, function(m)
			slab(m, (P.laneX0 + 1 + P.laneX1) / 2, zm, 0, 1, zb - za, P.laneX1 - P.laneX0 - 1, PIT_ASPHALT)
			slab(m, P.laneX0 + 0.5, zm, 0, 1, zb - za, 1, WHITE)
			-- The wall's strip: concrete under the wall, painted stripes where it's open.
			local wx = (P.laneX1 + P.x1) / 2
			local zz = za
			while zz < zb - 0.01 do
				local inWall = zz >= P.wz0 and zz < P.wz1
				local nextZ = if inWall then math.min(zb, P.wz1) else math.min(zb, zz + 4, if zz < P.wz0 then P.wz0 else zb)
				local k = math.floor((zz - P.z0) / 4)
				local c = if inWall then CONCRETE_DARK elseif k % 2 == 0 then WHITE else PIT_ASPHALT
				slab(m, wx, (zz + nextZ) / 2, 0, 1, nextZ - zz, P.wall, c)
				zz = nextZ
			end
			-- The wall itself: a concrete barrier on a dark plinth with the raceway's red along its
			-- top, sponsor panels along its track side.
			local w0, w1 = math.max(za, P.wz0), math.min(zb, P.wz1)
			if w1 > w0 then
				local h = 3.6
				part(m, Vector3.new(P.wall - 1, h, w1 - w0), CFrame.new(wx, TOP + h / 2, (w0 + w1) / 2), CONCRETE, Enum.Material.Concrete, true)
				part(m, Vector3.new(P.wall - 0.6, 0.5, w1 - w0), CFrame.new(wx, TOP + h + 0.25, (w0 + w1) / 2), RED)
				part(m, Vector3.new(P.wall - 0.6, 0.8, w1 - w0), CFrame.new(wx, TOP + 0.4, (w0 + w1) / 2), NAVY)
			end
		end)
		add("near", (P.laneX0 + P.x1) / 2, zm, function(m)
			local w0, w1 = math.max(za, P.wz0), math.min(zb, P.wz1)
			if w1 <= w0 then
				return
			end
			local wx = (P.laneX1 + P.x1) / 2
			catchFence(m, Vector3.new(wx + 1, TOP + 3.6, w0), Vector3.new(wx + 1, TOP + 3.6, w1), 10, "near", -1)
			-- Sponsor panels along the wall's track side, every 32 studs.
			local k = math.floor(w0 / 32)
			local zz = (k + 0.5) * 32
			while zz < w1 - 14 do
				if zz > w0 + 14 then
					-- (Above the navy foot, whose face is in the same plane.)
					local b = part(m, Vector3.new(0.2, 2.4, 28), CFrame.new(P.x1 - 0.4, TOP + 2.05, zz), WHITE)
					logo(b, k, Enum.NormalId.Right, 300)
				end
				k += 1
				zz += 32
			end
		end)
		add("fine", (P.laneX0 + P.x1) / 2, zm, function(m)
			local w0, w1 = math.max(za, P.wz0), math.min(zb, P.wz1)
			if w1 > w0 then
				local wx = (P.laneX1 + P.x1) / 2
				catchFence(m, Vector3.new(wx + 1, TOP + 3.6, w0), Vector3.new(wx + 1, TOP + 3.6, w1), 10, "fine", -1)
			end
		end)
		z = z1
	end
	-- Each team's box in front of its garage: a frame in its colour, its number, the spots the
	-- car stops on (raised 0.3, as the grid's).
	local G = R.GARAGE
	for i, t in TEAMS do
		local gz = R.garageZ(i)
		local col = Color3.fromHex(t[2])
		add("near", P.laneX0, gz, function(m)
			local y = TOP + 0.1
			local x0, x1 = P.laneX0 + 1.5, P.laneX0 + 11
			part(m, Vector3.new(x1 - x0, 0.4, 0.8), CFrame.new((x0 + x1) / 2, y, gz - 13), col)
			part(m, Vector3.new(x1 - x0, 0.4, 0.8), CFrame.new((x0 + x1) / 2, y, gz + 13), col)
			part(m, Vector3.new(0.8, 0.4, 26), CFrame.new(x1, y, gz), col)
			-- Where the wheels stop: four white bars.
			for _, dz in { -5.5, 5.5 } do
				for _, dx in { -3, 3 } do
					part(m, Vector3.new(2.2, 0.4, 0.6), CFrame.new((x0 + x1) / 2 + dx, y, gz + dz), WHITE)
				end
			end
		end)
		add("near", P.laneX1, gz, function(m)
			-- The team's stand on the pit wall: a steel desk under a roof, screens, stools.
			local wx = (P.laneX1 + P.x1) / 2
			local col, col2 = Color3.fromHex(t[2]), Color3.fromHex(t[3])
			local base = CFrame.new(wx - 3.5, TOP, gz)
			part(m, Vector3.new(3, 4.2, 10), base * CFrame.new(0, 2.1, 0), STEEL_DARK, Enum.Material.Metal)
			part(m, Vector3.new(3.4, 0.4, 11), base * CFrame.new(0, 4.4, 0), col)
			for _, dz in { -2.6, 2.6 } do
				part(m, Vector3.new(0.3, 2.2, 3), base * CFrame.new(0.9, 5.7, dz), BLACK)
				lamp(part(m, Vector3.new(0.1, 1.8, 2.6), base * CFrame.new(1.1, 5.7, dz), Color3.fromHex("#2a7fff"), Enum.Material.Neon))
			end
			for _, dz in { -5, 5 } do
				part(m, Vector3.new(0.4, 5, 0.4), base * CFrame.new(-1.2, 6.9, dz), STEEL_DARK, Enum.Material.Metal)
			end
			local roof = part(m, Vector3.new(5, 0.5, 12), base * CFrame.new(-0.5, 9.6, 0), col2)
			local board = part(m, Vector3.new(0.3, 1.6, 11.6), base * CFrame.new(1.95, 8.8, 0), col)
			words(board, t[1], col2, Enum.NormalId.Right, NAVY, nil, 24, 260)
			local _ = roof
			-- Two of the crew on stools at the desk, facing the track.
			local rng = Random.new(i * 97)
			for _, dz in { -2.6, 2.6 } do
				part(m, Vector3.new(0.4, 2.4, 0.4), base * CFrame.new(-2.2, 1.2, dz), STEEL, Enum.Material.Metal)
				part(m, Vector3.new(1.4, 0.3, 1.4), base * CFrame.new(-2.2, 2.55, dz), BLACK)
				local who = personOf(rng, base * CFrame.new(-2.2, 2.7, dz) * CFrame.Angles(0, -math.pi / 2, 0), col)
				who.pose = 0
				who.cap = col2
				standing(m, who, "near", "sit")
			end
		end)
		add("fine", P.laneX1, gz, function(m)
			local wx = (P.laneX1 + P.x1) / 2
			local base = CFrame.new(wx - 3.5, TOP, gz)
			-- The desk's keyboards and the roof's cable.
			for _, dz in { -2.6, 2.6 } do
				part(m, Vector3.new(0.8, 0.12, 1.8), base * CFrame.new(0.4, 4.66, dz), BLACK)
			end
			local _ = G
		end)
	end
	-- The gantries over the lane at each end: PIT IN at the start, PIT OUT with its light at the
	-- end, the speed limit on both.
	for k, gz in { P.z0 + 30, P.z1 - 30 } do
		local inSide = k == 1
		add("base", (P.laneX0 + P.laneX1) / 2, gz, function(m)
			local x0, x1 = P.laneX0 - 2, P.laneX1 + 1
			local H = 16
			for _, x in { x0, x1 } do
				part(m, Vector3.new(1.4, H, 1.4), CFrame.new(x, TOP + H / 2, gz), STEEL_DARK, Enum.Material.Metal, true)
				part(m, Vector3.new(2.6, 0.6, 2.6), CFrame.new(x, TOP + 0.3, gz), CONCRETE, Enum.Material.Concrete)
			end
			part(m, Vector3.new(x1 - x0 + 2, 1.2, 1.2), CFrame.new((x0 + x1) / 2, TOP + H, gz), STEEL_DARK, Enum.Material.Metal)
			local sign = part(m, Vector3.new(x1 - x0 - 4, 4.2, 0.6), CFrame.new((x0 + x1) / 2, TOP + H - 2.8, gz), if inSide then Color3.fromHex("#1e63c6") else Color3.fromHex("#2e7d32"))
			words(sign, if inSide then "PIT IN" else "PIT OUT", WHITE, Enum.NormalId.Front, NAVY, nil, 20, 600)
			words(sign, if inSide then "PIT IN" else "PIT OUT", WHITE, Enum.NormalId.Back, NAVY, nil, 20, 600)
			-- The speed limit: a white disc ringed in red, on the front of the wall side's post, square
			-- to the cars coming down the lane.
			local round = CFrame.Angles(0, math.pi / 2, 0)
			disc(m, 5, 0.3, CFrame.new(x0, TOP + 9, gz - 0.85) * round, RED)
			disc(m, 4, 0.3, CFrame.new(x0, TOP + 9, gz - 0.93) * round, WHITE)
			local face = part(m, Vector3.new(3.2, 3.2, 0.1), CFrame.new(x0, TOP + 9, gz - 1.15), WHITE)
			face.Transparency = 1
			words(face, "50", BLACK, Enum.NormalId.Front, nil, family("Oswald", Enum.FontWeight.Bold), 24, 300)
			if not inSide then
				-- The exit light, on the wall end: red over green, the green lit.
				local lx = x1 + 1.6
				part(m, Vector3.new(1.2, 5, 1.6), CFrame.new(lx, TOP + 9, gz + 2), BLACK)
				part(m, Vector3.new(0.3, 1.2, 1.2), CFrame.new(lx, TOP + 10.2, gz + 2.85), Color3.fromHex("#3a0d12"), Enum.Material.Neon).Shape = Enum.PartType.Block
				part(m, Vector3.new(0.3, 1.2, 1.2), CFrame.new(lx, TOP + 7.8, gz + 2.85), Color3.fromHex("#3dff6a"), Enum.Material.Neon)
			end
		end)
	end
end

-- ---------------------------------------------------------------------------------------------
-- The pit building: ten garages and the control tower between the two rows of five. Concrete
-- piers between the garages carry a glazed hospitality floor (people at its balcony rail), a
-- red fascia with each team's name and number over its door; inside each garage the team's
-- race car on its stands with tyre warmers on, its crew, tool chests, a tyre rack, a wheel gun
-- and the engineers' screens. Out the back on the paddock side: closed roller doors, the teams'
-- logos, windows and the stairs.

local function garages()
	local G = R.GARAGE
	local x0, x1 = G.x0, G.x1
	local H = 15 -- the garages' roof
	local UP = 10 -- the hospitality floor's height over it
	local fx = (x0 + x1) / 2
	local zFirst = R.garageZ(1) - G.width / 2 - G.gap
	local zLast = R.garageZ(G.count) + G.width / 2 + G.gap
	-- The building's floor and roof, in two halves round the tower (pieces of at most 180).
	local spans = { { zFirst, R.towerZ() - G.tower / 2 }, { R.towerZ() + G.tower / 2, zLast } }
	for _, sp in spans do
		local zm = (sp[1] + sp[2]) / 2
		local za, zb = sp[1], sp[2]
		add("base", fx, zm, function(m)
			slab(m, fx, zm, 0, 1, zb - za, x1 - x0, Color3.fromHex("#c9ced3"))
			-- Back wall, the roof slab, and the hospitality floor: glass all along the front.
			part(m, Vector3.new(1.2, H, zb - za), CFrame.new(x0 + 0.6, TOP + H / 2, zm), CONCRETE, Enum.Material.Concrete, true)
			part(m, Vector3.new(x1 - x0 + 2, 1.4, zb - za), CFrame.new(fx + 1, TOP + H + 0.7, zm), Color3.fromHex("#eceff1"), Enum.Material.SmoothPlastic, true)
			part(m, Vector3.new(x1 - x0 - 8, UP, zb - za - 2), CFrame.new(fx - 4, TOP + H + 1.4 + UP / 2, zm), Color3.fromHex("#eceff1"), Enum.Material.SmoothPlastic, true)
			local glass = part(m, Vector3.new(0.6, UP - 1.6, zb - za - 3), CFrame.new(x1 - 7.7, TOP + H + 1.4 + UP / 2, zm), GLASS, Enum.Material.Glass)
			glass.Transparency = 0.35
			-- The roof over it, sticking out over the balcony, and its parapet.
			part(m, Vector3.new(x1 - x0 + 2, 1, zb - za), CFrame.new(fx + 1, TOP + H + 1.4 + UP + 0.5, zm), NAVY, Enum.Material.SmoothPlastic, true)
			part(m, Vector3.new(x1 - x0 + 2.4, 1.6, 0.8), CFrame.new(fx + 1, TOP + H + 1.4 + UP + 1.8, za + 0.4), NAVY)
			part(m, Vector3.new(x1 - x0 + 2.4, 1.6, 0.8), CFrame.new(fx + 1, TOP + H + 1.4 + UP + 1.8, zb - 0.4), NAVY)
			-- The fascia along the lane, in the raceway's red.
			-- (Its face 0.2 proud of the roof slab's, never flush: they flickered.)
			part(m, Vector3.new(0.8, 2.4, zb - za + 0.4), CFrame.new(x1 + 1.8, TOP + H + 0.4, zm), RED)
			-- The back: a dark plinth along it and a band of the raceway's red under the roof.
			part(m, Vector3.new(0.6, 1.4, zb - za), CFrame.new(x0 - 0.2, TOP + 0.7, zm), STEEL_DARK)
			part(m, Vector3.new(0.6, 1.6, zb - za), CFrame.new(x0 - 0.2, TOP + H - 0.8, zm), RED)
			-- The upper floor's back: windows in a row.
			part(m, Vector3.new(0.4, 3.2, zb - za - 4), CFrame.new(x0 + 3.9, TOP + H + 1.4 + UP / 2 + 0.6, zm), GLASS:Lerp(NAVY, 0.35), Enum.Material.Glass)
		end)
		add("near", fx, zm, function(m)
			-- Mullions down the glass front, the balcony's rail and its glass panes.
			local n = math.floor((zb - za) / 6)
			for k = 0, n do
				local z = za + 1.5 + (zb - za - 3) * k / n
				part(m, Vector3.new(0.5, UP - 1.4, 0.4), CFrame.new(x1 - 7.6, TOP + H + 1.4 + UP / 2, z), STEEL_DARK, Enum.Material.Metal)
				part(m, Vector3.new(0.25, 3.6, 0.25), CFrame.new(x1 + 0.3, TOP + H + 3.2, z), STEEL, Enum.Material.Metal)
				-- The back's windows, split.
				part(m, Vector3.new(0.5, 3.4, 0.5), CFrame.new(x0 + 3.7, TOP + H + 1.4 + UP / 2 + 0.6, z), STEEL_DARK, Enum.Material.Metal)
			end
			part(m, Vector3.new(0.35, 0.35, zb - za), CFrame.new(x1 + 0.3, TOP + H + 5, zm), STEEL, Enum.Material.Metal)
			local pane = part(m, Vector3.new(0.15, 3.2, zb - za), CFrame.new(x1 + 0.3, TOP + H + 3.1, zm), GLASS, Enum.Material.Glass)
			pane.Transparency = 0.6
			-- Air conditioners and vents on the roof.
			local k = 0
			local z = za + 14
			while z < zb - 10 do
				k += 1
				local ux = x0 + 6 + (k % 2) * 6
				part(m, Vector3.new(4.4, 2.6, 6), CFrame.new(ux, TOP + H + 1.4 + UP + 2.3, z), Color3.fromHex("#cfd8dc"), Enum.Material.Metal)
				disc(m, 3.4, 0.3, CFrame.new(ux, TOP + H + 1.4 + UP + 3.65, z) * CFrame.Angles(0, 0, math.pi / 2), STEEL_DARK, Enum.Material.Metal)
				z += 34
			end
			-- People along the balcony rail, watching the lane.
			local rng = Random.new(math.floor(zm))
			local zz = za + 4
			while zz < zb - 4 do
				if rng:NextNumber() < 0.35 then
					local who = personOf(rng, CFrame.new(x1 - 1.6, TOP + H + 1.4, zz) * CFrame.Angles(0, -math.pi / 2, 0))
					standing(m, who, "near")
				end
				zz += rng:NextNumber(3.5, 6)
			end
		end)
		add("fine", fx, zm, function(m)
			local rng = Random.new(math.floor(zm))
			local zz = za + 4
			while zz < zb - 4 do
				if rng:NextNumber() < 0.35 then
					local who = personOf(rng, CFrame.new(x1 - 1.6, TOP + H + 1.4, zz) * CFrame.Angles(0, -math.pi / 2, 0))
					standing(m, who, "fine")
				end
				zz += rng:NextNumber(3.5, 6)
			end
			-- Downpipes on the back wall.
			local z = za + 8
			while z < zb - 4 do
				post(m, 0.5, H + UP, CFrame.new(x0 - 0.5, TOP + (H + UP) / 2 + 0.6, z), STEEL, Enum.Material.Metal)
				z += 52
			end
		end)
	end
	-- Each garage.
	for i, t in TEAMS do
		local gz = R.garageZ(i)
		local col, col2 = Color3.fromHex(t[2]), Color3.fromHex(t[3])
		add("base", fx, gz, function(m)
			-- The piers either side, standing a little proud of the front, capped in the team's colour.
			for _, s in { -1, 1 } do
				local pz = gz + s * (G.width / 2 + G.gap / 2)
				part(m, Vector3.new(x1 - x0 + 1, H, G.gap + 1), CFrame.new(fx + 0.5, TOP + H / 2, pz), CONCRETE, Enum.Material.Concrete, true)
				part(m, Vector3.new(1.2, 2, G.gap + 1.4), CFrame.new(x1 + 0.6, TOP + 1, pz), STEEL_DARK)
			end
			-- Over the door: the roller door's drum housing, the team's name and number.
			part(m, Vector3.new(2.6, 2.6, G.width), CFrame.new(x1 - 1.3, TOP + H - 1.3, gz), Color3.fromHex("#b0bec5"), Enum.Material.Metal)
			-- (Under the fascia, touching it: their faces in one plane must not overlap.)
			local header = part(m, Vector3.new(1, 3.4, G.width - 10), CFrame.new(x1 + 1.5, TOP + H - 2.5, gz - 4), col)
			words(header, t[1], col2, Enum.NormalId.Right, NAVY, nil, 16, 600)
			local num = part(m, Vector3.new(1, 3.4, 8), CFrame.new(x1 + 1.5, TOP + H - 2.5, gz + G.width / 2 - 5), NAVY)
			words(num, tostring(i), WHITE, Enum.NormalId.Right, nil, nil, 16, 600)
			-- The door, half up (two garages have it lower, the car being worked on).
			local down = if i % 4 == 2 then 6 else 3
			local door = part(m, Vector3.new(0.3, down, G.width - 1), CFrame.new(x1 - 2.8, TOP + H - 2.6 - down / 2, gz), Color3.fromHex("#cfd8dc"), Enum.Material.CorrodedMetal)
			local _ = door
			-- Inside: the back wall in the team's colour, the floor painted grey with its stripe.
			part(m, Vector3.new(0.4, H - 1, G.width - 0.4), CFrame.new(x0 + 1.4, TOP + (H - 1) / 2, gz), col:Lerp(Color3.new(1, 1, 1), 0.15))
			-- The rear roller door (closed), on the paddock side.
			part(m, Vector3.new(0.3, 11, 16), CFrame.new(x0 - 0.3, TOP + 5.5, gz), Color3.fromHex("#b0bec5"), Enum.Material.CorrodedMetal)
			part(m, Vector3.new(0.5, 1.2, 17), CFrame.new(x0 - 0.4, TOP + 11.6, gz), STEEL_DARK)
			local logoBoard = part(m, Vector3.new(0.4, 5, 22), CFrame.new(x0 - 0.4, TOP + H + 1.4 + UP / 2 - 1.8, gz + 0.5), col)
			words(logoBoard, t[1], col2, Enum.NormalId.Left, NAVY, nil, 14, 500)
		end)
		add("near", fx, gz, function(m)
			local back = x0 + 1.6
			local zl, zr = gz - G.width / 2 + 0.6, gz + G.width / 2 - 0.6 -- the side walls' faces
			local cx = fx - 1 -- the car's middle
			local white = Color3.fromHex("#f4f6f8")
			local epoxy = Color3.fromHex("#353b42")
			local function at(x: number, y: number, z: number): CFrame
				return CFrame.new(x, TOP + y, z)
			end
			-- Someone at (x, z) facing (fx_, fz_): personOf's frame faces -Z.
			local rng = Random.new(i * 131)
			local function crew(x: number, z: number, lx: number, lz: number, kind: string, sit: boolean?)
				local pos = Vector3.new(x, TOP + (if sit then 2.7 else 0), z)
				local who = personOf(rng, CFrame.lookAt(pos, pos + Vector3.new(lx, 0, lz)), col)
				who.pants = col2:Lerp(col, 0.35)
				who.cap = if kind ~= "sit" then col2 else nil
				who.flag = nil
				standing(m, who, "near", kind)
			end
			-- The door's slats.
			local down = if i % 4 == 2 then 6 else 3
			for k = 1, math.floor(down / 0.75) - 1 do
				part(m, Vector3.new(0.1, 0.12, G.width - 1.2), CFrame.new(x1 - 2.6, TOP + H - 2.6 - k * 0.75, gz), STEEL, Enum.Material.Metal)
			end
			-- The floor: dark epoxy, the team's colour round the car's box and across the door,
			-- the team's name painted in front of the car.
			part(m, Vector3.new(x1 - x0 - 2.2, 0.1, G.width - 1.2), at(fx - 0.3, 0.05, gz), epoxy, Enum.Material.SmoothPlastic)
			for _, e in { -1, 1 } do
				part(m, Vector3.new(24, 0.06, 0.6), at(cx, 0.13, gz + e * 7.5), col)
				part(m, Vector3.new(0.6, 0.06, 15.6), at(cx + e * 12, 0.13, gz), col)
			end
			part(m, Vector3.new(1.2, 0.06, G.width - 1.6), at(x1 - 1.4, 0.13, gz), col)
			local floorName = part(m, Vector3.new(4.2, 0.06, 13), at(cx + 15.5, 0.13, gz), epoxy)
			words(floorName, t[1], col, Enum.NormalId.Top, NAVY, nil, 14, 160)
			-- White walls, a band of the team's colour along them, a white ceiling with lights.
			for _, wz in { zl, zr } do
				part(m, Vector3.new(x1 - x0 - 4.4, H - 1.4, 0.3), at(fx - 1.2, (H - 1.4) / 2 + 0.1, wz), white)
				part(m, Vector3.new(x1 - x0 - 4.4, 0.9, 0.34), at(fx - 1.2, 3.4, wz), col)
				part(m, Vector3.new(x1 - x0 - 4.4, 0.3, 0.36), at(fx - 1.2, 2.8, wz), col2)
			end
			part(m, Vector3.new(x1 - x0 - 4, 0.3, G.width - 1.2), at(fx - 1, H - 0.35, gz), white)
			for _, lx in { cx - 8, cx + 2, cx + 12 } do
				for _, dz in { -9, 9 } do
					lamp(part(m, Vector3.new(6, 0.2, 3), at(lx, H - 0.55, gz + dz), Color3.fromHex("#fffdf2"), Enum.Material.Neon))
				end
				lamp(part(m, Vector3.new(6, 0.2, 2), at(lx, H - 0.55, gz), Color3.fromHex("#fffdf2"), Enum.Material.Neon))
			end
			-- The back wall: the team's colour, its name big, a bank of timing screens.
			part(m, Vector3.new(0.4, H - 1, G.width - 1.2), at(back - 0.1, (H - 1) / 2, gz), col:Lerp(Color3.new(1, 1, 1), 0.1))
			local banner = part(m, Vector3.new(0.3, 3.2, 26), at(back + 0.15, H - 3.2, gz), col2)
			words(banner, t[1], col, Enum.NormalId.Right, NAVY, nil, 16, 260)
			-- Timing screens on a frame over the engineers' desks (right of the car).
			local sz = gz + 13
			part(m, Vector3.new(0.5, 0.5, 15), at(back + 0.6, 9.6, sz), STEEL_DARK, Enum.Material.Metal)
			for r = 0, 1 do
				for c = 0, 2 do
					local z = sz - 4.8 + c * 4.8
					part(m, Vector3.new(0.35, 2.7, 4.4), at(back + 0.7, 7.8 - r * 3, z), BLACK)
					lamp(part(m, Vector3.new(0.1, 2.3, 4), at(back + 0.92, 7.8 - r * 3, z), if (r + c) % 2 == 0 then Color3.fromHex("#29b6f6") else Color3.fromHex("#26a69a"), Enum.Material.Neon))
				end
			end
			-- The engineers' desk: a long top on legs, two laptops, two stools and the engineers.
			part(m, Vector3.new(3.2, 0.3, 14), at(back + 2.4, 3.3, sz), Color3.fromHex("#263238"), Enum.Material.Metal, true)
			for _, dz in { -6.6, 6.6 } do
				part(m, Vector3.new(2.8, 3.2, 0.3), at(back + 2.4, 1.6, sz + dz), STEEL_DARK, Enum.Material.Metal)
			end
			for _, dz in { -3, 3 } do
				part(m, Vector3.new(1.4, 0.1, 2), at(back + 2.6, 3.5, sz + dz), Color3.fromHex("#cfd8dc"), Enum.Material.Metal)
				local lid = part(m, Vector3.new(0.1, 1.3, 2), at(back + 1.95, 4.1, sz + dz) * CFrame.Angles(0, 0, math.rad(-12)), Color3.fromHex("#cfd8dc"), Enum.Material.Metal)
				local _ = lid
				lamp(part(m, Vector3.new(0.05, 1.1, 1.8), at(back + 2.03, 4.1, sz + dz) * CFrame.Angles(0, 0, math.rad(-12)), Color3.fromHex("#4fc3f7"), Enum.Material.Neon))
				post(m, 0.4, 2.2, at(back + 5.4, 1.1, sz + dz), STEEL, Enum.Material.Metal)
				disc(m, 1.6, 0.3, at(back + 5.4, 2.35, sz + dz) * CFrame.Angles(0, 0, math.pi / 2), BLACK)
				crew(back + 5.4, sz + dz, -1, 0, "sit", true)
			end
			-- Tool chests along the left wall: roll cabinets in red with a top box, a laptop.
			for k, dz in { 0, 6 } do
				local z = zl + 2.2 + dz
				local x = back + 4 + k * 0
				part(m, Vector3.new(5, 4.2, 3.6), at(x + 2, 2.4, z + 0.6), Color3.fromHex("#c62828"), Enum.Material.SmoothPlastic, true)
				part(m, Vector3.new(5.2, 0.3, 3.8), at(x + 2, 4.65, z + 0.6), STEEL_DARK, Enum.Material.Metal)
				part(m, Vector3.new(4.6, 1.8, 3.2), at(x + 2, 5.7, z + 0.4), Color3.fromHex("#b71c1c"))
				for _, wx in { -1.8, 1.8 } do
					disc(m, 0.6, 0.4, at(x + 2 + wx, 0.3, z + 1.8) * CFrame.Angles(0, math.pi / 2, 0), BLACK)
				end
			end
			-- A pegboard of tools on the left wall, cabinets over it.
			local pz = zl + 0.35
			part(m, Vector3.new(12, 5, 0.2), at(cx + 4, 6.6, pz), Color3.fromHex("#90a4ae"))
			for k = 0, 9 do
				local tx = cx - 1 + k * 1.1
				part(m, Vector3.new(0.28, 1.6 + (k % 3) * 0.5, 0.15), at(tx, 6.8 - (k % 3) * 0.2, pz + 0.18) * CFrame.Angles(0, 0, math.rad(if k % 2 == 0 then 8 else -8)), if k % 4 == 0 then Color3.fromHex("#ef5350") else CHROME, Enum.Material.Metal)
			end
			for k = 0, 3 do
				part(m, Vector3.new(2.4, 0.5, 0.15), at(cx + 0.5 + k * 2.7, 4.8, pz + 0.18), Color3.fromHex("#ffb300"))
			end
			for k = 0, 2 do
				part(m, Vector3.new(4, 2.6, 1.6), at(cx + 0 + k * 4.2, 11, zl + 1), col2:Lerp(col, 0.15))
			end
			-- Tyres: a rack of sets on the right wall, in the team's coloured warmers.
			local rz = zr - 1.6
			for _, ux in { cx - 4, cx + 4 } do
				post(m, 0.35, 9, at(ux - 3.2, 4.5, rz), STEEL_DARK, Enum.Material.Metal)
				post(m, 0.35, 9, at(ux + 3.2, 4.5, rz), STEEL_DARK, Enum.Material.Metal)
				for r = 0, 2 do
					part(m, Vector3.new(6.8, 0.2, 2.6), at(ux, 0.6 + r * 3, rz), STEEL, Enum.Material.Metal)
					for q = -1, 1 do
						local c = at(ux + q * 2.2, 1.95 + r * 3, rz)
						disc(m, 2.6, 1.6, c * CFrame.Angles(0, math.pi / 2, 0), TYRE)
						disc(m, 2.7, 1.1, c * CFrame.Angles(0, math.pi / 2, 0), if r == 0 then col else col2)
					end
				end
			end
			-- A set of wheels in warmers on a trolley by the car, ready for the stop.
			local tz = gz - 10.5
			part(m, Vector3.new(7, 0.3, 3), at(cx - 2, 1.1, tz), STEEL, Enum.Material.Metal)
			for _, wx in { -3, 3 } do
				disc(m, 0.7, 0.3, at(cx - 2 + wx, 0.35, tz) * CFrame.Angles(0, math.pi / 2, 0), BLACK)
			end
			for q = 0, 3 do
				local c = at(cx - 5 + q * 2, 2.6, tz)
				disc(m, 2.5, 1.5, c, col)
				disc(m, 1.2, 1.55, c, col2)
			end
			-- The front jack in front of the nose, a spare front wing on its trolley.
			part(m, Vector3.new(1.4, 0.8, 4), at(cx + 10.5, 0.55, gz), col2)
			part(m, Vector3.new(6, 0.3, 0.3), at(cx + 13, 1.7, gz) * CFrame.Angles(0, 0, math.rad(24)), STEEL_DARK, Enum.Material.Metal)
			local wz = gz + 11
			part(m, Vector3.new(3.4, 3.4, 0.3), at(cx + 6, 2.2, wz), STEEL_DARK, Enum.Material.Metal)
			part(m, Vector3.new(2.6, 0.5, 9), at(cx + 6, 4.1, wz) * CFrame.Angles(math.pi / 2, 0, math.rad(8)), col)
			for _, e in { -1, 1 } do
				part(m, Vector3.new(2.6, 2.2, 0.25), at(cx + 6, 4.1, wz + e * 4.5) * CFrame.Angles(math.pi / 2, 0, 0) * CFrame.Angles(0, 0, 0), col2)
			end
			-- A big fan on a stand cooling the car's side pod.
			post(m, 0.4, 3.6, at(cx - 9, 1.8, gz + 8.5), STEEL_DARK, Enum.Material.Metal)
			disc(m, 3.6, 0.9, at(cx - 9, 4.4, gz + 8.5) * CFrame.Angles(0, math.rad(60), 0), Color3.fromHex("#37474f"), Enum.Material.Metal)
			-- The overhead air line along the ceiling, its hoses hanging down to the wheel guns.
			part(m, Vector3.new(26, 0.4, 0.4), at(cx, H - 1.4, gz), Color3.fromHex("#ffb300"))
			for _, e in { -1, 1 } do
				part(m, Vector3.new(0.3, H - 4.5, 0.3), at(cx + 4.5, (H - 1.4 + 3) / 2, gz + e * 3.5) * CFrame.Angles(e * 0.45, 0, 0), Color3.fromHex("#ffb300"))
			end
			-- A fire extinguisher and first aid box by the door, the team's flag over the car.
			post(m, 0.9, 2.2, at(x1 - 4, 1.1, zr - 0.8), RED)
			part(m, Vector3.new(1.6, 1.2, 0.4), at(x1 - 7, 5, zr - 0.4), Color3.fromHex("#2e7d32"))
			part(m, Vector3.new(0.1, 4, 7), at(cx - 6, H - 3.2, gz), col, Enum.Material.Fabric)
			-- The crew: two down at the front wheels, one at a rear wheel, one on a tablet at the
			-- nose, one by the back of the car pointing.
			crew(cx + 5, gz - 5.3, 0, 1, "crouch")
			crew(cx + 5, gz + 5.3, 0, -1, "crouch")
			crew(cx - 5, gz - 5.6, 0, 1, "kneel")
			crew(cx + 9, gz + 3.5, -1, -0.4, "phone")
			crew(cx - 10, gz - 3, 1, 0.3, "point")
		end)
		add("near", fx, gz, function(m)
			-- The race car on its stands, in the team's colours, nose to the lane.
			local cm = Builder.build(t[4])
			if not cm then
				return
			end
			if Builder.boxed(cm) then
				cm:Destroy()
				return
			end
			Paint.apply(cm, { color = t[2], finish = "gloss", stripe = false })
			if math.abs(cm:GetScale() - CAR_SCALE) > 1e-3 then
				cm:ScaleTo(CAR_SCALE)
			end
			for _, d in cm:GetDescendants() do
				if d:IsA("BasePart") then
					d.Anchored = true
					d.CanTouch = false
					d.CanCollide = false
					d.CanQuery = false
					d.CastShadow = false
				end
			end
			cm:PivotTo(CFrame.new(fx - 1, TOP, gz) * CFrame.Angles(0, math.pi / 2, 0))
			cm.Parent = m
		end, { t[4] })
		add("fine", fx, gz, function(m)
			local back = x0 + 1.6
			local zl = gz - G.width / 2 + 0.6
			-- Drawer handles on the roll cabinets, wheel nuts glinting on the warmers' trolley.
			for _, dz in { 0, 6 } do
				local z = zl + 2.2 + dz
				for k = 0, 4 do
					part(m, Vector3.new(4.2, 0.15, 0.15), CFrame.new(back + 6, TOP + 0.9 + k * 0.75, z + 2.45), STEEL, Enum.Material.Metal)
				end
			end
			local _ = i
		end)
	end
	-- The control tower between the two rows: three floors, a glass race control room on top with
	-- the raceway's name, and a clock.
	local tz = R.towerZ()
	add("base", fx, tz, function(m)
		local w = G.tower
		slab(m, fx, tz, 0, 1, w, x1 - x0, Color3.fromHex("#c9ced3"))
		part(m, Vector3.new(x1 - x0 - 4, 34, w - 4), CFrame.new(fx - 2, TOP + 17, tz), Color3.fromHex("#eceff1"), Enum.Material.SmoothPlastic, true)
		for k = 0, 2 do
			local glass = part(m, Vector3.new(0.6, 7, w - 8), CFrame.new(x1 - 3.7, TOP + 6 + k * 10, tz), GLASS, Enum.Material.Glass)
			glass.Transparency = 0.3
			part(m, Vector3.new(1.2, 1, w - 4), CFrame.new(x1 - 3.4, TOP + 10.5 + k * 10, tz), RED)
			local backGlass = part(m, Vector3.new(0.6, 6, w - 12), CFrame.new(x0 - 0.3 + 2, TOP + 6 + k * 10, tz), GLASS:Lerp(NAVY, 0.35), Enum.Material.Glass)
			local _ = backGlass
		end
		-- Race control: a wider glass box, its roof sticking out.
		part(m, Vector3.new(x1 - x0 + 4, 1.4, w + 6), CFrame.new(fx + 1, TOP + 34.7, tz), NAVY, Enum.Material.SmoothPlastic, true)
		local rc = part(m, Vector3.new(x1 - x0, 10, w), CFrame.new(fx, TOP + 40.4, tz), GLASS, Enum.Material.Glass)
		rc.Transparency = 0.25
		part(m, Vector3.new(x1 - x0 + 6, 1.6, w + 8), CFrame.new(fx + 1, TOP + 46.2, tz), NAVY, Enum.Material.SmoothPlastic, true)
		local sign = part(m, Vector3.new(1, 9, w + 6), CFrame.new(x1 + 3.6, TOP + 52, tz), RED)
		words(sign, "CARTOPIA RACEWAY", WHITE, Enum.NormalId.Right, NAVY, nil, 16, 1500)
		local signBack = part(m, Vector3.new(1, 9, w + 6), CFrame.new(x0 - 1.6, TOP + 52, tz), RED)
		words(signBack, "CARTOPIA RACEWAY", WHITE, Enum.NormalId.Left, NAVY, nil, 16, 1500)
		for _, s in { -1, 1 } do
			part(m, Vector3.new(0.8, 6, 0.8), CFrame.new(fx + 1, TOP + 47.5 + 0, tz + s * (w / 2 + 2)), STEEL_DARK, Enum.Material.Metal)
		end
		-- The clock, toward the track.
		local clock = part(m, Vector3.new(0.6, 8, 8), CFrame.new(x1 - 1.4, TOP + 28.5, tz), WHITE, nil, false, Enum.PartType.Cylinder)
		clock.CFrame = CFrame.new(x1 - 1.4, TOP + 28.5, tz)
		part(m, Vector3.new(0.7, 3.2, 0.4), CFrame.new(x1 - 1.1, TOP + 29.6, tz), NAVY)
		part(m, Vector3.new(0.7, 0.4, 2.6), CFrame.new(x1 - 1.1, TOP + 28.5, tz + 1), NAVY)
		-- Flags on the roof.
		for k, c in { RED, WHITE, Color3.fromHex("#1e63c6") } do
			local zf = tz - 16 + k * 8
			part(m, Vector3.new(0.4, 12, 0.4), CFrame.new(x0 + 4, TOP + 53, zf), STEEL_DARK, Enum.Material.Metal)
			part(m, Vector3.new(0.2, 3.6, 6), CFrame.new(x0 + 4, TOP + 57, zf + 3.2), c, Enum.Material.Fabric)
		end
		-- Stairs up the tower's back to the paddock, in a steel frame.
		for k = 0, 9 do
			part(m, Vector3.new(4, 0.6, 2), CFrame.new(x0 - 3, TOP + 1.5 + k * 1.4, tz - 12 + k * 2), STEEL_DARK, Enum.Material.Metal, true)
		end
		part(m, Vector3.new(4, 0.6, 6), CFrame.new(x0 - 3, TOP + 15.2, tz + 9), STEEL_DARK, Enum.Material.Metal, true)
	end)
	add("near", fx, tz, function(m)
		-- Race control's people and screens, the tower's mullions, the stair rail.
		local w = G.tower
		for k = -3, 3 do
			part(m, Vector3.new(0.5, 10, 0.5), CFrame.new(x1 - 0.2, TOP + 40.4, tz + k * (w / 6.6)), STEEL_DARK, Enum.Material.Metal)
		end
		part(m, Vector3.new(2, 1, w - 6), CFrame.new(x1 - 3, TOP + 36.9, tz), Color3.fromHex("#37474f"))
		for k = -2, 2 do
			lamp(part(m, Vector3.new(0.2, 2.2, 3.6), CFrame.new(x1 - 2.4, TOP + 38.6, tz + k * 9), Color3.fromHex("#4fc3f7"), Enum.Material.Neon))
		end
		local rng = Random.new(5151)
		for k = -2, 2 do
			if k ~= 0 then
				local who = personOf(rng, CFrame.new(x1 - 7, TOP + 35.4, tz + k * 9 + 2) * CFrame.Angles(0, -math.pi / 2, 0), WHITE)
				standing(m, who, "near")
			end
		end
		part(m, Vector3.new(0.3, 0.3, 21), CFrame.new(x0 - 4.8, TOP + 9.5, tz - 2) * CFrame.Angles(math.atan2(14, 20), 0, 0), STEEL, Enum.Material.Metal)
	end)
	-- The far tier: the building's and tower's bulk.
	add("far", fx, (zFirst + zLast) / 2, function(m)
		part(m, Vector3.new(x1 - x0, H + UP + 2.4, zLast - zFirst), CFrame.new(fx, TOP + (H + UP + 2.4) / 2, (zFirst + zLast) / 2), Color3.fromHex("#e3e7ea"))
		part(m, Vector3.new(x1 - x0, 48, G.tower), CFrame.new(fx, TOP + 24, tz), Color3.fromHex("#eceff1"))
		part(m, Vector3.new(1, 9, G.tower + 6), CFrame.new(x1 + 3.6, TOP + 52, tz), RED)
	end)
end

-- ---------------------------------------------------------------------------------------------
-- The grandstands

-- Fans along a row of seats: front edge middle at `base` (facing the way they look), `len` long.

-- The main grandstand along the main straight: eight rows of blue seats on concrete steps, in
-- three blocks with stairs between, under a cantilevered roof on steel trusses with the
-- raceway's name along its front; a big screen on its roof. A catch fence in front of it, and its
-- back is the stadium's face on the main avenue.
local function grandstand()
	local GS = R.GRANDSTAND
	local ROWS, STEP_D, STEP_H = 8, 5, 2.6
	local front = GS.x0 -- facing -x (the track)
	local blocks = 3
	local gap = 8
	local total = GS.z1 - GS.z0
	local blockLen = (total - (blocks - 1) * gap) / blocks
	local backX = front + ROWS * STEP_D
	local backH = 4 + ROWS * STEP_H + 16
	local roofY = TOP + backH + 1
	for b = 0, blocks - 1 do
		local za = GS.z0 + b * (blockLen + gap)
		local zb = za + blockLen
		-- Each block in two halves (at most ~110 studs a piece, a cell each).
		for half = 0, 1 do
			local z0 = za + blockLen * half / 2
			local z1 = za + blockLen * (half + 1) / 2
			local zm = (z0 + z1) / 2
			local len = z1 - z0
			add("base", front + 20, zm, function(m)
				-- Front wall, with an advertising band.
				part(m, Vector3.new(1.2, 4, len), CFrame.new(front - 0.6, TOP + 2, zm), CONCRETE, Enum.Material.Concrete, true)
				local bandP = part(m, Vector3.new(0.3, 2.4, len - 2), CFrame.new(front - 1.3, TOP + 2.2, zm), RED)
				words(bandP, "CARTOPIA RACEWAY", WHITE, Enum.NormalId.Left, nil, family("Bangers"), 10, 400)
				for r = 0, ROWS - 1 do
					local h = 4 + r * STEP_H
					local x = front + r * STEP_D + STEP_D / 2
					part(m, Vector3.new(STEP_D, h, len), CFrame.new(x, TOP + h / 2, zm), CONCRETE, Enum.Material.Concrete, true)
					-- The seats: a blue bench along the step, its back.
					part(m, Vector3.new(1.5, 0.9, len - 1), CFrame.new(x + 0.95, TOP + h + 0.45, zm), SEAT)
					part(m, Vector3.new(0.5, 1.6, len - 1), CFrame.new(x + 1.9, TOP + h + 0.8, zm), SEAT:Lerp(NAVY, 0.25))
				end
				-- The back wall (the stadium's face on the avenue) and the roof over it all.
				part(m, Vector3.new(1.4, backH, len), CFrame.new(backX + 0.7, TOP + backH / 2, zm), Color3.fromHex("#2c3e5c"), Enum.Material.SmoothPlastic, true)
				part(m, Vector3.new(ROWS * STEP_D + 14, 1.6, len + 0.2), CFrame.new(front + (ROWS * STEP_D) / 2, roofY, zm) * CFrame.Angles(0, 0, math.rad(-5)), Color3.fromHex("#eceff1"), Enum.Material.Metal)
				-- Columns at the back carrying it.
				local n = math.max(1, math.floor(len / 24))
				for k = 0, n do
					local zc = z0 + len * k / n
					part(m, Vector3.new(1.4, backH + 1, 1.4), CFrame.new(backX + 2, TOP + (backH + 1) / 2, zc), STEEL_DARK, Enum.Material.Metal, true)
				end
				-- The roof's front fascia.
				local fascia = part(m, Vector3.new(0.6, 3.6, len), CFrame.new(front - 7.6, roofY - 0.4, zm), NAVY)
				words(fascia, if half == 0 then "🏁 CARTOPIA RACEWAY" else "GRANDSTAND " .. string.char(65 + b), WHITE, Enum.NormalId.Left, nil, family("LuckiestGuy"), 8, 900)
				-- The back's face on the avenue: the raceway's name in big letters, every block.
				local face = part(m, Vector3.new(0.4, 12, len - 12), CFrame.new(backX + 1.65, TOP + backH - 12, zm), RED)
				words(face, if half == 0 then "CARTOPIA" else "RACEWAY", WHITE, Enum.NormalId.Right, NAVY, nil, 10, 1500)
			end)
			-- Its fans (the crowd, below).
			for r = 0, ROWS - 1 do
				local h = 4 + r * STEP_H
				local x = front + r * STEP_D + STEP_D / 2
				crowdRow(CFrame.new(x + 0.6, TOP + h + 0.9, zm) * CFrame.Angles(0, math.pi / 2, 0), len - 2, math.floor(zm) * 13 + b * 7 + r, 3.3)
			end
			add("near", front + 20, zm, function(m)
				-- Roof trusses: a strut from each column out under the roof, lights under it.
				local n = math.max(1, math.floor(len / 24))
				for k = 0, n do
					local zc = z0 + len * k / n
					part(m, Vector3.new(0.6, 0.6, ROWS * STEP_D + 8), CFrame.new(front + ROWS * STEP_D / 2 - 2, roofY - 1.6, zc) * CFrame.Angles(0, math.pi / 2, 0) * CFrame.Angles(math.rad(-5), 0, 0), STEEL, Enum.Material.Metal)
					part(m, Vector3.new(0.5, 0.5, 18), CFrame.new(backX - 6, roofY - 6, zc) * CFrame.Angles(0, math.pi / 2, 0) * CFrame.Angles(math.rad(-28), 0, 0), STEEL, Enum.Material.Metal)
				end
				for k = 0, math.floor(len / 12) - 1 do
					lamp(part(m, Vector3.new(1.2, 0.3, 4), CFrame.new(front + 14, roofY - 1.6, z0 + 6 + k * 12), Color3.fromHex("#fff6d8"), Enum.Material.SmoothPlastic))
				end
				-- Standing seams along the metal roof (you see the roof from the far stands and the
				-- tower), on top of the slab and tilted with it.
				local roofCF = CFrame.new(front + (ROWS * STEP_D) / 2, roofY, zm) * CFrame.Angles(0, 0, math.rad(-5))
				for k = 1, math.floor(len / 8) - 1 do
					part(m, Vector3.new(ROWS * STEP_D + 13.6, 0.3, 0.35), roofCF * CFrame.new(0, 0.95, -len / 2 + k * len / math.floor(len / 8)), Color3.fromHex("#cfd6db"), Enum.Material.Metal)
				end
				-- The gutter along its back edge.
				part(m, Vector3.new(0.9, 0.7, len), roofCF * CFrame.new((ROWS * STEP_D + 14) / 2 - 0.2, 0.9, 0), STEEL, Enum.Material.Metal)
				-- The catch fence in front of it, on its front wall.
				catchFence(m, Vector3.new(front - 2.2, TOP + 4, z0), Vector3.new(front - 2.2, TOP + 4, z1), 9, "near", 1)
			end)
			add("fine", front + 20, zm, function(m)
				catchFence(m, Vector3.new(front - 2.2, TOP + 4, z0), Vector3.new(front - 2.2, TOP + 4, z1), 9, "fine", 1)
			end)
		end
		-- Stairs between the blocks.
		if b < blocks - 1 then
			local zs = zb + gap / 2
			add("base", front + 20, zs, function(m)
				for r = 0, ROWS * 2 - 1 do
					local h = 1.3 * (r + 1)
					part(m, Vector3.new(STEP_D / 2, h, gap), CFrame.new(front + r * STEP_D / 2 + STEP_D / 4, TOP + h / 2, zs), CONCRETE_DARK, Enum.Material.Concrete, true)
				end
				for _, s in { -1, 1 } do
					part(m, Vector3.new(ROWS * STEP_D, 0.3, 0.3), CFrame.new(front + ROWS * STEP_D / 2, TOP + 4 + ROWS * STEP_H / 2 + 3, zs + s * (gap / 2 - 0.4)) * CFrame.Angles(0, 0, math.atan2(ROWS * STEP_H, ROWS * STEP_D)), STEEL, Enum.Material.Metal)
				end
			end)
		end
	end
	-- Side walls at the ends.
	for _, zEnd in { GS.z0, GS.z1 } do
		add("base", front + 20, zEnd, function(m)
			local d = ROWS * STEP_D
			local h = backH
			part(m, Vector3.new(d, h, 1.4), CFrame.new(front + d / 2, TOP + h / 2, zEnd), CONCRETE, Enum.Material.Concrete, true)
			local out = if zEnd == GS.z0 then -1 else 1
			part(m, Vector3.new(d + 0.4, 4, 1.8), CFrame.new(front + d / 2, TOP + 2, zEnd), NAVY)
			-- (A cap a little over the wall's top and the back wall's: their tops flickered.)
			part(m, Vector3.new(d + 0.4, 3.2, 1.8), CFrame.new(front + d / 2, TOP + h - 1.4, zEnd), RED)
			local sign = part(m, Vector3.new(d - 8, 9, 0.4), CFrame.new(front + d / 2, TOP + h * 0.55, zEnd + out * 0.9), RED)
			words(sign, R.NAME, WHITE, if out < 0 then Enum.NormalId.Front else Enum.NormalId.Back, NAVY, nil, 12, 900)
		end)
	end
	-- The big screen on a frame by the grandstand's middle, facing the track: the server writes
	-- the Best Lap board on it (server/Raceway). Here only its frame and legs.
	local zc = (GS.z0 + GS.z1) / 2
	add("base", front, zc, function(m)
		for _, s in { -1, 1 } do
			part(m, Vector3.new(1.3, 18, 1.3), CFrame.new(backX + 3, TOP + backH + 9, zc + s * 22), STEEL_DARK, Enum.Material.Metal)
		end
		part(m, Vector3.new(1.2, 1.2, 46), CFrame.new(backX + 3, TOP + backH + 4, zc), STEEL_DARK, Enum.Material.Metal)
	end)
	add("far", front + 20, zc, function(m)
		part(m, Vector3.new(ROWS * STEP_D + 14, 1.6, total), CFrame.new(front + (ROWS * STEP_D) / 2, roofY, zc) * CFrame.Angles(0, 0, math.rad(-5)), Color3.fromHex("#eceff1"))
		part(m, Vector3.new(1.4, backH, total), CFrame.new(backX + 0.7, TOP + backH / 2, zc), Color3.fromHex("#2c3e5c"))
		part(m, Vector3.new(ROWS * STEP_D, 4 + ROWS * STEP_H, total), CFrame.new(front + ROWS * STEP_D / 2, TOP + (4 + ROWS * STEP_H) / 2, zc), SEAT)
	end)
end

-- A smaller stand round a corner: three rows of seats on concrete steps, side walls, a striped
-- canopy on steel legs with the raceway's name along its front, full of fans. `at` the middle of
-- its front edge, facing (fx, fz), w wide.
local function smallStand(i: number, at: Vector3, fxz: Vector3, w: number, rows: number?)
	local cf = CFrame.lookAt(at, at + fxz)
	local D, Hs = 6, 3.2
	local R_ = rows or 3
	local back = R_ * D
	local wallH = 1.6 + R_ * Hs + 6
	local roofY = wallH + 5.3 -- the canopy
	add("mid", at.X, at.Z, function(m)
		part(m, Vector3.new(w + 2, 1.6, 3), cf * CFrame.new(0, 0.8, -1.5), CONCRETE, Enum.Material.Concrete, true)
		for r = 0, R_ - 1 do
			local h = 1.6 + (r + 1) * Hs
			local z = r * D + D / 2
			part(m, Vector3.new(w, h, D), cf * CFrame.new(0, h / 2, z), CONCRETE, Enum.Material.Concrete, true)
			part(m, Vector3.new(w - 1, 0.9, 1.5), cf * CFrame.new(0, h + 0.45, z + 1.55), SEAT)
			part(m, Vector3.new(w - 1, 1.4, 0.5), cf * CFrame.new(0, h + 0.7, z + 2.5), SEAT:Lerp(NAVY, 0.25))
		end
		part(m, Vector3.new(w, wallH, 1), cf * CFrame.new(0, wallH / 2, back + 0.5), Color3.fromHex("#2c3e5c"), nil, true)
		for _, side in { -1, 1 } do
			part(m, Vector3.new(1, wallH, back + 1), cf * CFrame.new(side * (w / 2 + 0.5), wallH / 2, back / 2), Color3.fromHex("#2c3e5c"), nil, true)
			part(m, Vector3.new(0.9, roofY - 0.5, 0.9), cf * CFrame.new(side * (w / 2 - 1), (roofY - 0.5) / 2, -0.8), STEEL_DARK, Enum.Material.Metal)
		end
		local stripes = math.max(4, math.floor(w / 8))
		for k = 0, stripes - 1 do
			local x = -w / 2 - 2 + (w + 4) * (k + 0.5) / stripes
			part(m, Vector3.new((w + 4) / stripes, 0.8, back + 5), cf * CFrame.new(x, roofY, back / 2 - 1) * CFrame.Angles(math.rad(-8), 0, 0), if k % 2 == 0 then RED else WHITE)
		end
		local fascia = part(m, Vector3.new(w + 4, 3, 0.6), cf * CFrame.new(0, roofY - 1.3, -3.6), NAVY)
		words(fascia, `🏁  {string.upper(R.NAME)}  🏁`, WHITE, Enum.NormalId.Front, nil, family("Bangers"), 12, 600)
	end)
	for r = 0, R_ - 1 do
		local h = 1.6 + (r + 1) * Hs
		local z = r * D + D / 2
		crowdRow(cf * CFrame.new(0, h + 0.9, z + 0.8) * CFrame.Angles(0, math.pi, 0), w - 2, i * 71 + r, 3.2)
	end
	add("near", at.X, at.Z, function(m)
		-- Its catch fence along the front.
		catchFence(m, (cf * CFrame.new(-w / 2, 0, -2.8)).Position, (cf * CFrame.new(w / 2, 0, -2.8)).Position, 9, "near", 1)
		-- Struts under the canopy.
		local struts: { number } = if w > 120 then { -3 * w / 8, -w / 8, w / 8, 3 * w / 8 } else { -w / 4, w / 4 }
		for _, x in struts do
			part(m, Vector3.new(0.6, 0.6, back + 4), cf * CFrame.new(x, roofY - 0.9, back / 2 - 1) * CFrame.Angles(math.rad(-8), 0, 0), STEEL_DARK, Enum.Material.Metal)
			part(m, Vector3.new(0.7, roofY, 0.7), cf * CFrame.new(x, roofY / 2, back - 0.5), STEEL_DARK, Enum.Material.Metal)
		end
	end)
end

local function stands()
	for i, s in R.STANDS do
		smallStand(i, Vector3.new(s.x, TOP, s.z), Vector3.new(s.fx, 0, s.fz), s.w, s.rows)
	end
end

-- ---------------------------------------------------------------------------------------------
-- Round the lap: barriers, tyre walls, sponsor boards, braking boards, corner numbers, marshal
-- posts, floodlight towers

local function tyreWall(m: Instance, a: Vector3, b: Vector3, k: number)
	local len = (b - a).Magnitude
	if len < 1 then
		return
	end
	local mid = (a + b) / 2
	local cf = CFrame.lookAt(mid, mid + (b - a))
	-- The belt over the front (red and white panels) and the tyres stacked behind it.
	part(m, Vector3.new(0.5, 3.8, len), cf * CFrame.new(0, 1.9, 0), if k % 2 == 0 then RED else WHITE, nil, true)
	part(m, Vector3.new(3.6, 3.4, len), cf * CFrame.new(2.05, 1.7, 0), TYRE, nil, true)
	local tyres = math.max(1, math.floor(len / 3.6))
	for q = 0, tyres - 1 do
		local f = (q + 0.5) / tyres - 0.5
		disc(m, 3.4, 1.4, cf * CFrame.new(2, 4.1, f * len) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromHex("#222222"))
	end
	-- The belt's straps.
	for q = 0, tyres - 1 do
		local f = (q + 0.5) / tyres - 0.5
		part(m, Vector3.new(0.6, 3.9, 0.4), cf * CFrame.new(-0.05, 1.95, f * len), STEEL_DARK)
	end
end

local function marshal(m: Instance, at: Vector3, face: Vector3, n: number)
	local cf = CFrame.lookAt(at, at + face)
	part(m, Vector3.new(8, 1, 7), cf * CFrame.new(0, 0.5, 0), CONCRETE, Enum.Material.Concrete, true)
	part(m, Vector3.new(7, 6, 6), cf * CFrame.new(0, 4, 0.5), ORANGE, nil, true)
	local win = part(m, Vector3.new(5.6, 2.4, 0.3), cf * CFrame.new(0, 5, -2.6), GLASS, Enum.Material.Glass)
	win.Transparency = 0.3
	part(m, Vector3.new(8.4, 0.6, 7.4), cf * CFrame.new(0, 7.3, 0.3), WHITE, nil, true)
	local num = part(m, Vector3.new(4, 1.6, 0.2), cf * CFrame.new(0, 6.2, -2.8), WHITE)
	words(num, `POST {n}`, NAVY, Enum.NormalId.Front, nil, family("Oswald", Enum.FontWeight.Bold), 20, 200)
	part(m, Vector3.new(0.3, 9, 0.3), cf * CFrame.new(4.2, 4.5, -2.5), STEEL_DARK, Enum.Material.Metal)
	part(m, Vector3.new(0.1, 2, 3), cf * CFrame.new(4.2, 8, -1), Color3.fromHex("#ffd400"), Enum.Material.Fabric)
	-- The marshal in orange, a fire extinguisher by the door.
	local who = personOf(Random.new(n * 17), cf * CFrame.new(-2, 1, -4.6), ORANGE)
	who.pose = if n % 2 == 0 then 2 else 0
	who.flag = Color3.fromHex("#ffd400")
	who.cap = WHITE
	standing(m, who, "near")
	standing(m, who, "fine")
	post(m, 0.9, 2, cf * CFrame.new(3, 2, -3.4), RED)
	-- The corner's number, on a board by the post.
	local board = part(m, Vector3.new(4.4, 4.4, 0.4), cf * CFrame.new(5.6, 9.4, -2.5), NAVY)
	words(board, `T{n}`, WHITE, Enum.NormalId.Front, nil, nil, 24, 600)
	part(m, Vector3.new(0.5, 7.2, 0.5), cf * CFrame.new(5.6, 3.6, -2.4), STEEL_DARK, Enum.Material.Metal)
end

-- A floodlight tower: a steel lattice mast on a concrete foot, a platform with a rail near the
-- top, and a bank of lamps in two rows, tipped toward the track (face). Mid: the mast's legs, the
-- bank and the platform; near: the lattice's braces, the ladder and the rail.
local function floodlight(m: Instance, at: Vector3, face: Vector3, tier: string, H: number?)
	local h = H or 56
	local cf = CFrame.lookAt(at, at + face)
	local w = 3.2 -- the mast's width at the foot
	local top = 1.6 -- and at the top
	local function leg(sx: number, sz: number): (Vector3, Vector3)
		local a = (cf * CFrame.new(sx * w / 2, 1.2, sz * w / 2)).Position
		local b = (cf * CFrame.new(sx * top / 2, h, sz * top / 2)).Position
		return a, b
	end
	if tier == "mid" then
		part(m, Vector3.new(w + 2.4, 1.2, w + 2.4), cf * CFrame.new(0, 0.6, 0), CONCRETE, Enum.Material.Concrete, true)
		for _, c in { { -1, -1 }, { -1, 1 }, { 1, -1 }, { 1, 1 } } do
			local a, b = leg(c[1], c[2])
			local mid = (a + b) / 2
			part(m, Vector3.new(0.5, 0.5, (b - a).Magnitude), CFrame.lookAt(mid, b), STEEL, Enum.Material.Metal)
		end
		-- The platform, and the lamp bank over it on its frame.
		part(m, Vector3.new(10, 0.5, 4.6), cf * CFrame.new(0, h, 0.6), STEEL_DARK, Enum.Material.DiamondPlate)
		part(m, Vector3.new(14, 7.2, 0.8), cf * CFrame.new(0, h + 5.2, -0.6) * CFrame.Angles(math.rad(-18), 0, 0), STEEL_DARK, Enum.Material.Metal)
		for row = 0, 1 do
			for k = -2, 2 do
				lamp(part(m, Vector3.new(2.2, 2.2, 0.5), cf * CFrame.new(0, h + 5.2, -0.6) * CFrame.Angles(math.rad(-18), 0, 0) * CFrame.new(k * 2.6, (row - 0.5) * 3.2, -0.6), Color3.fromHex("#fff6d8")))
			end
		end
	else
		-- Braces up each face, every 5 studs, criss-crossing.
		local n = math.floor((h - 2) / 5)
		for _, f in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
			for k = 0, n - 1 do
				local t0, t1 = k / n, (k + 1) / n
				local function at(t: number, s: number): Vector3
					local half = (w + (top - w) * t) / 2
					local local_ = if f[1] ~= 0 then Vector3.new(f[1] * half, 1.2 + (h - 1.2) * t, s * half) else Vector3.new(s * half, 1.2 + (h - 1.2) * t, f[2] * half)
					return (cf * CFrame.new(local_)).Position
				end
				local s0 = if k % 2 == 0 then -1 else 1
				local a, b = at(t0, s0), at(t1, -s0)
				local mid = (a + b) / 2
				part(m, Vector3.new(0.22, 0.22, (b - a).Magnitude), CFrame.lookAt(mid, b), STEEL, Enum.Material.Metal)
				local c0, c1 = at(t1, -1), at(t1, 1)
				part(m, Vector3.new(0.22, 0.22, (c1 - c0).Magnitude), CFrame.lookAt((c0 + c1) / 2, c1), STEEL, Enum.Material.Metal)
			end
		end
		-- The platform's rail, the lamps' backs, a cable down.
		for _, x in { -5, 5 } do
			part(m, Vector3.new(0.25, 3, 0.25), cf * CFrame.new(x, h + 1.5, 2.8), STEEL_DARK, Enum.Material.Metal)
		end
		part(m, Vector3.new(10, 0.25, 0.25), cf * CFrame.new(0, h + 3, 2.8), STEEL_DARK, Enum.Material.Metal)
		part(m, Vector3.new(0.4, h - 2, 0.4), cf * CFrame.new(0.6, h / 2, 0.6), BLACK)
	end
end

-- A braking board by the track before a big stop: "3", "2", "1" stripes on a white board.
local function brakeBoard(m: Instance, at: Vector3, face: Vector3, n: number)
	local cf = CFrame.lookAt(at, at + face)
	for _, s in { -1, 1 } do
		part(m, Vector3.new(0.5, 7, 0.5), cf * CFrame.new(s * 2.2, 3.5, 0.3), STEEL_DARK, Enum.Material.Metal)
	end
	part(m, Vector3.new(6, 6, 0.4), cf * CFrame.new(0, 7, 0), WHITE)
	for k = 1, n do
		part(m, Vector3.new(5.2, 0.8, 0.2), cf * CFrame.new(0, 4.8 + k * 1.3, -0.25), Color3.fromHex("#1e63c6"))
	end
end

local function roundTheLap()
	local rail, board = TrialScenery.kit.rail, TrialScenery.kit.board
	local P = R.PIT
	local ground = TOP - 0.2
	local L = R.LENGTH
	-- Every ~12 studs along the lap, each side: a barrier piece (armco where it's straight or on
	-- the inside of a bend, a tyre wall out past the gravel on the outside of one).
	local STEP = 12
	local n = math.ceil(L / STEP)
	local runs: { [number]: { any } } = { [-1] = {}, [1] = {} }
	local gs = R.GRANDSTAND
	for i = 0, n - 1 do
		local s0, s1 = L * i / n, L * (i + 1) / n
		for _, side in { -1, 1 } do
			local trap = R.trap((s0 + s1) / 2, side)
			local off = if trap then R.BARRIER else R.BARRIER_STRAIGHT
			local x0, z0, dx0, dz0 = R.at(s0)
			local x1, z1, dx1, dz1 = R.at(s1)
			local ax, az = x0 + -dz0 * side * off, z0 + dx0 * side * off
			local bx, bz = x1 + -dz1 * side * off, z1 + dx1 * side * off
			local mx, mz = (ax + bx) / 2, (az + bz) / 2
			-- Gaps: the pit lane (right of the main straight), the gate in from the city, the
			-- grandstand's front (its own catch fence stands there).
			local skip = false
			if side > 0 and math.abs(mx - R.START.x) < 60 and mz > P.z0 - 30 and mz < P.z1 + 30 then
				skip = true
			end
			if math.abs(mx - R.GATE.x) < R.GATE.w / 2 + 4 and mz < 4900 then
				skip = true
			end
			if side < 0 and mx > gs.x0 - 20 and mz > gs.z0 - 4 and mz < gs.z1 + 4 then
				skip = true
			end
			table.insert(runs[side], { a = Vector3.new(ax, ground, az), b = Vector3.new(bx, ground, bz), trap = trap, skip = skip, i = i, s = (s0 + s1) / 2 })
		end
	end
	for _, side in { -1, 1 } do
		local list = runs[side]
		for k, r in list do
			if r.skip then
				continue
			end
			local prev = list[(k - 2) % #list + 1]
			add("near", (r.a.X + r.b.X) / 2, (r.a.Z + r.b.Z) / 2, function(m)
				if r.trap then
					tyreWall(m, r.a, r.b, r.i)
				else
					rail(m, r.a, r.b)
				end
				-- Where a tyre wall meets a rail (or a gap starts), a stack of tyres closes it off.
				if prev.trap ~= r.trap or prev.skip then
					TrialScenery.kit.tyres(m, r.a, if side > 0 then RED else WHITE)
				end
			end)
			-- Catch fencing over the barriers where people stand near: by the stands.
			local near = false
			for _, a in R.AREAS do
				if R.boxDistance((r.a.X + r.b.X) / 2, (r.a.Z + r.b.Z) / 2, a) < 70 then
					near = true
				end
			end
			if near then
				local lift = if r.trap then 5.6 else 2.8
				local inward = -side
				local a2 = r.a + Vector3.new(0, lift, 0)
				local b2 = r.b + Vector3.new(0, lift, 0)
				add("near", (r.a.X + r.b.X) / 2, (r.a.Z + r.b.Z) / 2, function(m)
					catchFence(m, a2, b2, 9, "near", inward)
				end)
				add("fine", (r.a.X + r.b.X) / 2, (r.a.Z + r.b.Z) / 2, function(m)
					catchFence(m, a2, b2, 9, "fine", inward)
				end)
			end
		end
	end
	-- Sponsor boards behind the barriers, every ~140 studs, turned to the cars coming; marshal
	-- posts out past the tyre walls at each bend; floodlights round the outside.
	local rng = Random.new(77)
	local s = 40
	while s < L - 20 do
		local x, z, dx, dz = R.at(s)
		for _, side in { -1, 1 } do
			local trap = R.trap(s, side)
			local off = (if trap then R.BARRIER else R.BARRIER_STRAIGHT) + 8
			local bx, bz = x + -dz * side * off, z + dx * side * off
			local d = R.nearest(bx, bz)
			local onStand = bx > gs.x0 - 12 and bz > gs.z0 - 10 and bz < gs.z1 + 10
			local inPits = side > 0 and math.abs(bx - R.START.x) < 90 and bz > R.PIT.z0 - 40 and bz < R.PIT.z1 + 40
			if d > off - 4 and not onStand and not inPits and R.inArena(bx, bz, 8) and rng:NextNumber() < 0.8 then
				local seed = rng:NextInteger(1, 1e6)
				add("near", bx, bz, function(m)
					-- Turned toward the cars coming: back along the lap and in toward it.
					board(m, Vector3.new(bx, ground, bz), Vector3.new(-dx * 0.7 + dz * side * 0.7, 0, -dz * 0.7 - dx * side * 0.7), Random.new(seed))
				end)
			end
		end
		s += 140
	end
	local post_ = 0
	for _, p in R.PIECES do
		if p.kind ~= "arc" then
			continue
		end
		post_ += 1
		local num = post_
		local a = p.a0 + p.da * 0.5
		local out = p.r + R.BARRIER + 14
		local x, z = p.cx + math.cos(a) * out, p.cz + math.sin(a) * out
		local d = R.nearest(x, z)
		if d > R.BARRIER + 6 and R.inArena(x, z, 8) then
			add("near", x, z, function(m)
				marshal(m, Vector3.new(x, ground, z), Vector3.new(-math.cos(a), 0, -math.sin(a)), num)
			end)
		end
		-- Braking boards before the bigger stops (the hairpin, turn 1, turn 3): 150, 100, 50 short
		-- of the bend, on the outside.
		if p.r <= 70 or p.r >= 150 then
			local start = (p.s0 - R.START_S) % L
			for k, back in { 50, 100, 150 } do
				local bs = (start - back) % L
				local bx0, bz0, bdx, bdz = R.at(bs)
				local side = -p.turn
				local off = R.BARRIER_STRAIGHT + 5
				local px, pz = bx0 + -bdz * side * off, bz0 + bdx * side * off
				if R.nearest(px, pz) > R.BARRIER_STRAIGHT and R.inArena(px, pz, 6) then
					add("near", px, pz, function(m)
						brakeBoard(m, Vector3.new(px, ground, pz), Vector3.new(-bdx, 0, -bdz), k)
					end)
				end
			end
		end
	end
	local fs = 100
	while fs < L do
		local x, z, dx, dz = R.at(fs)
		for _, side in { -1, 1 } do
			local trap = R.trap(fs, side)
			local off = (if trap then R.BARRIER else R.BARRIER_STRAIGHT) + 22
			local fx, fz = x + -dz * side * off, z + dx * side * off
			local d = R.nearest(fx, fz)
			local blocked = (fx > gs.x0 - 20 and fz > gs.z0 - 20 and fz < gs.z1 + 20)
				or (side > 0 and math.abs(fx - R.START.x) < 120 and fz > R.PIT.z0 - 40 and fz < R.PIT.z1 + 40)
				or R.distance(fx, fz) <= 0 and R.material(fx, fz) == "Pavement"
			if d > off - 6 and not blocked and R.inArena(fx, fz, 10) and (math.floor(fs / 100) + side) % 3 == 0 then
				local face = Vector3.new(dz * side, 0, -dx * side)
				add("mid", fx, fz, function(m)
					floodlight(m, Vector3.new(fx, ground, fz), face, "mid")
				end)
				add("near", fx, fz, function(m)
					floodlight(m, Vector3.new(fx, ground, fz), face, "near")
				end)
			end
		end
		fs += 260
	end
end

-- ---------------------------------------------------------------------------------------------
-- The footbridge over the back straight

local function bridge()
	local s = R.BRIDGE_S
	local x, z, dx, dz = R.at(s)
	local rx, rz = -dz, dx
	add("base", x, z, function(m)
		local span = (R.BARRIER_STRAIGHT + 6) * 2
		local H = 22
		local cf = CFrame.lookAt(Vector3.new(x, TOP, z), Vector3.new(x + rx, TOP, z + rz))
		-- Towers either side, a deck across under a roof, and a sponsor's name on both faces.
		local TOPY = H + 3 -- the deck's floor
		local TOWER = TOPY - 0.1 -- (the deck's floor runs over the towers' tops)
		local ROOF = TOPY + 7.6 -- (clear of a standing player's head)
		local FORM = Color3.fromHex("#bcb7ad") -- the lines the concrete was cast in
		local function bar(a: Vector3, b: Vector3, w: number, h: number, c: Color3, mat: Enum.Material?)
			part(m, Vector3.new(w, h, (b - a).Magnitude), cf * CFrame.lookAt(a, b) * CFrame.new(0, 0, -(b - a).Magnitude / 2), c, mat or Enum.Material.Metal)
		end
		for _, e in { -1, 1 } do
			local t = cf * CFrame.new(0, 0, e * span / 2)
			if e < 0 then
				part(m, Vector3.new(10.4, TOWER + 0.4, 8), t * CFrame.new(0, TOWER / 2 - 0.2, 0), CONCRETE, Enum.Material.Concrete, true)
				part(m, Vector3.new(11, 2.4, 8.6), t * CFrame.new(0, 1.2, 0), CONCRETE_DARK, Enum.Material.Concrete, true)
			else
				-- By the stand there's no room outside: a way in on both faces, its steps
				-- turning up inside.
				part(m, Vector3.new(3.6, TOWER + 0.6, 8), t * CFrame.new(0, TOWER / 2 - 0.3, 0), CONCRETE_DARK, Enum.Material.Concrete, true)
				for _, f in { -1, 1 } do
					for _, u in { -1, 1 } do
						part(m, Vector3.new(3.4, TOWER + 0.4, 1.9), t * CFrame.new(f * 3.5, TOWER / 2 - 0.2, u * 3.05), CONCRETE, Enum.Material.Concrete, true)
					end
					part(m, Vector3.new(3.4, TOWER - 8, 4.2), t * CFrame.new(f * 3.5, 8 + (TOWER - 8) / 2, 0), CONCRETE, Enum.Material.Concrete, true)
					part(m, Vector3.new(0.3, 0.7, 5.2), t * CFrame.new(f * 5.3, 8.3, 0), RED)
					for k = 1, 3 do
						part(m, Vector3.new(1.1, k + 0.3, 4.2), t * CFrame.new(f * (5 - k * 1.05), k / 2 - 0.15, 0), CONCRETE_DARK, Enum.Material.Concrete, true)
					end
					local glow = part(m, Vector3.new(1.6, 0.15, 1), t * CFrame.new(f * 3.4, 7.9, 0), WHITE, Enum.Material.Neon)
					glow.Name = "StairLamp"
				end
			end
			for _, y in { 9.4, 16.8 } do
				part(m, Vector3.new(10.5, 0.14, 8.1), t * CFrame.new(0, y, 0), FORM, Enum.Material.Concrete)
			end
			part(m, Vector3.new(10.9, 0.9, 8.5), t * CFrame.new(0, TOPY - 0.5, 0), RED, nil, true)
			-- The top is open: four posts under the roof, a parapet round the sides nobody
			-- walks through.
			for _, sx in { -1, 1 } do
				for _, sz in { -1, 1 } do
					part(m, Vector3.new(0.7, ROOF - TOPY, 0.7), t * CFrame.new(sx * 4.8, (ROOF + TOPY) / 2, sz * 3.6), STEEL_DARK, Enum.Material.Metal, true)
				end
				if e > 0 or sx > 0 then
					part(m, Vector3.new(0.4, 3.4, 6.5), t * CFrame.new(sx * 4.9, TOPY + 1.7, 0), NAVY, nil, true)
				end
			end
			part(m, Vector3.new(9, 3.4, 0.4), t * CFrame.new(0, TOPY + 1.7, e * 3.7), NAVY, nil, true)
			part(m, Vector3.new(12, 0.9, 9.6), t * CFrame.new(0, ROOF + 0.45, 0), RED)
		end
		-- The stairs up the paddock's side: two flights with a landing between, on steel legs.
		do
			local z0 = -span / 2 -- the tower's middle; `u` studs out from it is z0 - u
			local HALF = TOPY / 2
			local RUN, N, OUT = 18, 12, 1.5
			local X1, X2 = -7.4, -11.8 -- the upper and the lower flight
			local function at(px: number, y: number, u: number): Vector3
				return Vector3.new(px, y, z0 - u)
			end
			local function box(px: number, y: number, u: number, w: number, h: number, d: number, c: Color3, mat: Enum.Material?, solid: boolean?)
				part(m, Vector3.new(w, h, d), cf * CFrame.new(at(px, y, u)), c, mat, solid)
			end
			-- The top landing beside the deck, and the one halfway.
			box(X1, TOPY - 0.3, -2, 4.2, 0.6, 4.4, CONCRETE_DARK, Enum.Material.Concrete, true)
			box((X1 + X2) / 2, HALF - 0.3, RUN + 2.1, 8.5, 0.6, 4.4, CONCRETE_DARK, Enum.Material.Concrete, true)
			box(X2, 0.1, -1.6, 5, 0.4, 3.6, CONCRETE_DARK, Enum.Material.Concrete, true)
			for _, px in { X1 - 1.9, X1 + 1.9 } do
				box(px, (TOPY - 0.8) / 2, -3.85, 0.5, TOPY - 0.4, 0.5, STEEL_DARK, Enum.Material.Metal)
			end
			for _, px in { X2 - 1.9, X1 + 1.9 } do
				for _, u in { RUN + 0.3, RUN + 3.9 } do
					box(px, (HALF - 0.8) / 2, u, 0.5, HALF - 0.4, 0.5, STEEL_DARK, Enum.Material.Metal)
				end
			end
			for _, fl in { { X1, TOPY, HALF }, { X2, 0, HALF } } do
				local px, y0, y1 = fl[1], fl[2], fl[3]
				local rise = (y1 - y0) / N
				for k = 1, N - 1 do
					box(px, y0 + rise * k - 0.18, (k - 0.5) * RUN / N, 3.8, 0.36, OUT + 0.25, CONCRETE_DARK, Enum.Material.Concrete, true)
				end
				for _, sx in { -1.95, 1.95 } do
					bar(at(px + sx, y0 - 0.7, 0), at(px + sx, y1 - 0.7, RUN), 0.3, 1.3, STEEL_DARK)
					bar(at(px + sx, y0 + 3.2, 0), at(px + sx, y1 + 3.2, RUN), 0.24, 0.24, STEEL)
					for k = 0, 3 do
						box(px + sx, y0 + (y1 - y0) * k / 3 + 1.4, RUN * k / 3, 0.2, 3.6, 0.2, STEEL)
					end
				end
			end
			-- Rails round the two landings.
			for i, r in {
				{ at(X1 - 1.95, 0, 0), at(X1 - 1.95, 0, -4.16), TOPY },
				{ at(X1 - 1.95, 0, -4.16), at(X1 + 1.95, 0, -4.16), TOPY },
				{ at(X2 - 1.95, 0, RUN), at(X2 - 1.95, 0, RUN + 4.1), HALF },
				{ at(X2 - 1.95, 0, RUN + 4.1), at(X1 + 1.95, 0, RUN + 4.1), HALF },
				{ at(X1 + 1.95, 0, RUN + 4.1), at(X1 + 1.95, 0, RUN), HALF },
			} do
				for _, h in { 1.7, 3.15 } do
					local up = Vector3.new(0, r[3] + h, 0)
					bar(r[1] + up, r[2] + up, 0.24 - i % 2 * 0.03, 0.24 - i % 2 * 0.03, STEEL)
				end
				part(m, Vector3.new(0.2, 3.2, 0.2), cf * CFrame.new(r[2] + Vector3.new(0, r[3] + 1.6, 0)), STEEL, Enum.Material.Metal)
			end
		end
		local deck = part(m, Vector3.new(10, 3, span + 7.6), cf * CFrame.new(0, H + 1.5, 0), Color3.fromHex("#eceff1"), Enum.Material.SmoothPlastic, true)
		deck.Name = "Deck"
		-- The sponsor's name along both sides, high enough to be the parapet; posts from it to a
		-- roof with lamps under it.
		local long = span - 8
		for _, e in { -1, 1 } do
			local face = part(m, Vector3.new(0.4, 6, long), cf * CFrame.new(e * 5.2, H + 3.4, 0), NAVY, nil, true)
			words(face, "🏁 ZOOMBERRY BRIDGE 🍓", Color3.fromHex("#ff4d8d"), if e < 0 then Enum.NormalId.Left else Enum.NormalId.Right, WHITE, family("Bangers"), 10, 900)
			part(m, Vector3.new(0.6, 0.3, long), cf * CFrame.new(e * 5.2, H + 6.55, 0), STEEL, Enum.Material.Metal)
			part(m, Vector3.new(1, 1.4, long), cf * CFrame.new(e * 3, H - 0.7, 0), STEEL_DARK, Enum.Material.Metal)
			for k = -2, 2 do
				part(m, Vector3.new(0.5, ROOF - H - 6.7, 0.5), cf * CFrame.new(e * 5.1, (ROOF + H + 6.7) / 2, k * long / 6), STEEL_DARK, Enum.Material.Metal)
			end
		end
		part(m, Vector3.new(11.4, 0.7, long), cf * CFrame.new(0, ROOF + 0.35, 0), RED)
		for k = -2, 2 do
			part(m, Vector3.new(1, 0.2, 5), cf * CFrame.new(0, ROOF - 0.1, k * long / 6 + long / 12), WHITE, Enum.Material.Neon)
		end
	end)
	add("near", x, z, function(m)
		local span = (R.BARRIER_STRAIGHT + 6) * 2
		local H = 22
		local cf = CFrame.lookAt(Vector3.new(x, TOP, z), Vector3.new(x + rx, TOP, z + rz))
		-- Fans crossing and leaning on the rail.
		local rng = Random.new(808)
		for k = -4, 4 do
			if rng:NextNumber() < 0.6 then
				local who = personOf(rng, cf * CFrame.new((if k % 2 == 0 then -1 else 1) * 3.4, H + 3, k * 5) * CFrame.Angles(0, (if k % 2 == 0 then 1 else -1) * math.pi / 2, 0))
				standing(m, who, "near")
			end
		end
	end)
end

-- ---------------------------------------------------------------------------------------------
-- The stadium: the city's sidewalk round it, its wall (concrete piers, sponsor panels between,
-- the raceway's name along the top), a mast at each corner, and the gate in at the far end.

local function stadium()
	local I = R.INSIDE
	local SW = R.SIDEWALK
	local WALL = R.WALL
	local H = 18
	-- The street middles round it (track space).
	local ox0, ox1, oz0, oz1 = I.x0 - SW - WALL, I.x1 + SW + WALL, I.z0 - SW - WALL, I.z1 + SW + WALL
	local curbTop = TOP -- (the city's sidewalk top: 0.4 over its streets)
	-- The four sides: { from, to (along the side), the side's fixed coordinate (wall's inner
	-- face), outward (+1/-1), along x? }.
	local sides = {
		{ I.x0, I.x1, I.z0, -1, true },
		{ I.x0, I.x1, I.z1, 1, true },
		{ I.z0, I.z1, I.x0, -1, false },
		{ I.z0, I.z1, I.x1, 1, false },
	}
	local function at(alongX: boolean, a: number, c: number): (number, number)
		if alongX then
			return a, c
		end
		return c, a
	end
	local gate = R.GATE
	for si, sd in sides do
		local a0, a1, c, out, alongX = sd[1], sd[2], sd[3], sd[4], sd[5]
		-- The sidewalk's strips (granite kerb, bricks, paving), from the street out to the wall,
		-- running the side's whole length past the corners to the cross streets' kerbs.
		-- (The sides along x own the corners: the others stop at their strips, so no corner is
		-- laid twice and flickers.)
		local ea0, ea1 = a0 - WALL - SW + 14, a1 + WALL + SW - 14
		if not alongX then
			ea0, ea1 = a0 - WALL, a1 + WALL
		end
		local strips = { { 14, 15.2, "#b8b4ac", Enum.Material.Granite }, { 15.2, 21.5, "#9c5c46", Enum.Material.Brick }, { 21.5, SW, "#c6c1b8", Enum.Material.Pavement } }
		if WINTER then
			strips = { { 14, 15.2, "#c2c5c7", Enum.Material.Granite }, { 15.2, 21.5, "#8e6a60", Enum.Material.Brick }, { 21.5, SW, "#b7bbbe", Enum.Material.Pavement } }
		end
		local pieces = math.ceil((ea1 - ea0) / 180)
		local streetC = c + out * (WALL + SW)
		for q = 0, pieces - 1 do
			local qa, qb = ea0 + (ea1 - ea0) * q / pieces, ea0 + (ea1 - ea0) * (q + 1) / pieces
			local qm = (qa + qb) / 2
			local wx, wz = at(alongX, qm, c)
			add("base", wx, wz, function(m)
				for _, st in strips do
					local mid = streetC - out * (st[1] + st[2]) / 2
					local w = st[2] - st[1]
					local x, z = at(alongX, qm, mid)
					local size = if alongX then Vector3.new(qb - qa, 0.4, w) else Vector3.new(w, 0.4, qb - qa)
					part(m, size, CFrame.new(x, curbTop - 0.2, z), Color3.fromHex(st[3]), st[4], true)
				end
				-- The wall: plinth, concrete, a red band and coping along its top; open at the gate.
				local function wallRun(ra: number, rb: number)
					if rb - ra < 0.5 then
						return
					end
					local rm = (ra + rb) / 2
					local x, z = at(alongX, rm, c + out * WALL / 2)
					local size = function(w: number, h: number, t: number): Vector3
						return if alongX then Vector3.new(w, h, t) else Vector3.new(t, h, w)
					end
					part(m, size(rb - ra, H, WALL), CFrame.new(x, TOP + H / 2, z), CONCRETE, Enum.Material.Concrete, true)
					local ox, oz = at(alongX, rm, c + out * (WALL + 0.3))
					part(m, size(rb - ra, 2, 0.6), CFrame.new(ox, TOP + 1, oz), NAVY)
					part(m, size(rb - ra, 2.6, 0.6), CFrame.new(ox, TOP + H - 2.2, oz), RED)
					-- The inside face: the same navy foot and red band, and a white board band
					-- between them where the sponsors' hoardings go (near).
					local ix, iz = at(alongX, rm, c - out * 0.3)
					part(m, size(rb - ra, 2, 0.6), CFrame.new(ix, TOP + 1, iz), NAVY)
					part(m, size(rb - ra, 2.6, 0.6), CFrame.new(ix, TOP + H - 2.2, iz), RED)
					part(m, size(rb - ra + 0.6, 0.8, WALL + 1.2), CFrame.new(x, TOP + H + 0.4, z), CONCRETE_DARK, Enum.Material.Concrete)
				end
				local ga, gb = math.huge, -math.huge
				if si == 1 then
					ga, gb = gate.x - gate.w / 2, gate.x + gate.w / 2
				end
				local ra, rb = math.max(qa, a0 - WALL), math.min(qb, a1 + WALL)
				if gb < ra or ga > rb then
					wallRun(ra, rb)
				else
					wallRun(ra, math.min(rb, ga))
					wallRun(math.max(ra, gb), rb)
				end
			end)
		end
		-- Piers along the outside every 40 studs, sponsor panels between them, the raceway's name
		-- along the top every other bay (near); floodlit from below at night.
		local bays = math.floor((a1 - a0) / 40)
		for k = 0, bays - 1 do
			local ba, bb = a0 + (a1 - a0) * k / bays, a0 + (a1 - a0) * (k + 1) / bays
			local bm = (ba + bb) / 2
			local inGate = si == 1 and bm > gate.x - gate.w / 2 - 22 and bm < gate.x + gate.w / 2 + 22
			if inGate then
				continue
			end
			local px, pz = at(alongX, ba, c + out * (WALL + 0.9))
			local mx, mz = at(alongX, bm, c + out * (WALL + 0.35))
			local seed = si * 100 + k
			add("near", mx, mz, function(m)
				local pier = if alongX then Vector3.new(2.4, H + 1.6, 1.8) else Vector3.new(1.8, H + 1.6, 2.4)
				part(m, pier, CFrame.new(px, TOP + (H + 1.6) / 2, pz), CONCRETE_DARK, Enum.Material.Concrete, true)
				local panel = part(m, if alongX then Vector3.new(bb - ba - 6, 6.4, 0.3) else Vector3.new(0.3, 6.4, bb - ba - 6), CFrame.new(mx, TOP + 6.6, mz), WHITE)
				local face = if alongX then (if out > 0 then Enum.NormalId.Back else Enum.NormalId.Front) else (if out > 0 then Enum.NormalId.Right else Enum.NormalId.Left)
				logo(panel, seed, face, 420)
				if k % 2 == 0 then
					local name = part(m, if alongX then Vector3.new(bb - ba - 4, 2.4, 0.2) else Vector3.new(0.2, 2.4, bb - ba - 4), CFrame.new(mx, TOP + H - 2.2, mz) + (if alongX then Vector3.new(0, 0, out * 0.2) else Vector3.new(out * 0.2, 0, 0)), RED)
					words(name, "CARTOPIA RACEWAY", WHITE, face, nil, family("Bangers"), 14, 600)
				end
				-- An uplight at the pier's foot.
				local lx, lz = at(alongX, ba, c + out * (WALL + 2.4))
				lamp(part(m, Vector3.new(1, 0.6, 1), CFrame.new(lx, TOP + 0.3, lz), Color3.fromHex("#fff6d8")))
				-- The inside: a pilaster at the bay's end, a sponsor hoarding along the bay, and on
				-- every third bay a long banner hung from the coping in a team's colours; a flag
				-- on a pole over every other pier.
				local inFace = if alongX then (if out > 0 then Enum.NormalId.Front else Enum.NormalId.Back) else (if out > 0 then Enum.NormalId.Left else Enum.NormalId.Right)
				local qx, qz = at(alongX, ba, c - out * 0.6)
				part(m, if alongX then Vector3.new(2, H, 1.2) else Vector3.new(1.2, H, 2), CFrame.new(qx, TOP + H / 2, qz), CONCRETE_DARK, Enum.Material.Concrete)
				local hx, hz = at(alongX, bm, c - out * 0.35)
				local hoard = part(m, if alongX then Vector3.new(bb - ba - 4, 5.6, 0.3) else Vector3.new(0.3, 5.6, bb - ba - 4), CFrame.new(hx, TOP + 4.8, hz), WHITE)
				logo(hoard, seed + 5, inFace, 420)
				if k % 3 == 1 then
					local t = TEAMS[(seed % #TEAMS) + 1]
					local bx_, bz_ = at(alongX, bm, c - out * 0.45)
					local ban = part(m, if alongX then Vector3.new(12, 8.4, 0.2) else Vector3.new(0.2, 8.4, 12), CFrame.new(bx_, TOP + H - 8.4, bz_), Color3.fromHex(t[2]), Enum.Material.Fabric)
					words(ban, t[1], Color3.fromHex(t[3]), inFace, NAVY, family("Bangers"), 10, 420)
				elseif k % 3 == 2 then
					local nx, nz = at(alongX, bm, c - out * 0.45)
					local name = part(m, if alongX then Vector3.new(bb - ba - 8, 2.2, 0.2) else Vector3.new(0.2, 2.2, bb - ba - 8), CFrame.new(nx, TOP + H - 5, nz), NAVY)
					words(name, "CARTOPIA RACEWAY", WHITE, inFace, nil, family("Bangers"), 14, 420)
				end
				if k % 2 == 0 then
					local fx_, fz_ = at(alongX, ba, c + out * WALL / 2)
					post(m, 0.3, 10, CFrame.new(fx_, TOP + H + 5.8, fz_), STEEL, Enum.Material.Metal)
					local flagC = Color3.fromHex(FANS[(seed * 7) % #FANS + 1])
					local fl = Vector3.new(fx_, TOP + H + 9.2, fz_) + (if alongX then Vector3.new(2.2, 0, 0) else Vector3.new(0, 0, 2.2))
					part(m, if alongX then Vector3.new(4.2, 2.6, 0.12) else Vector3.new(0.12, 2.6, 4.2), CFrame.new(fl), flagC, Enum.Material.Fabric)
				end
			end)
		end
		-- Far: the wall as one long block.
		local fx, fz = at(alongX, (a0 + a1) / 2, c + out * WALL / 2)
		add("far", fx, fz, function(m)
			local len = a1 - a0 + WALL * 2
			part(m, if alongX then Vector3.new(len, H + 0.8, WALL) else Vector3.new(WALL, H + 0.8, len), CFrame.new(fx, TOP + (H + 0.8) / 2, fz), CONCRETE)
		end)
	end
	-- A mast at each corner of the wall, its lamps over the arena.
	for _, cxz in { { I.x0, I.z0 }, { I.x0, I.z1 }, { I.x1, I.z0 }, { I.x1, I.z1 } } do
		local x, z = cxz[1] + (if cxz[1] < 6000 then 12 else -12), cxz[2] + (if cxz[2] < 5500 then 12 else -12)
		local mid = Vector3.new((I.x0 + I.x1) / 2, 0, (I.z0 + I.z1) / 2)
		local face = Vector3.new(mid.X - x, 0, mid.Z - z).Unit
		add("mid", x, z, function(m)
			floodlight(m, Vector3.new(x, TOP - 0.2, z), face, "mid", 84)
		end)
		add("near", x, z, function(m)
			floodlight(m, Vector3.new(x, TOP - 0.2, z), face, "near", 84)
		end)
		add("far", x, z, function(m)
			part(m, Vector3.new(3, 84, 3), CFrame.new(x, TOP + 42, z), STEEL)
			part(m, Vector3.new(14, 7, 1), CFrame.lookAt(Vector3.new(x, TOP + 89, z), Vector3.new(x, TOP + 89, z) + face), STEEL_DARK)
		end)
	end
	-- The gate: an arch over the way in on the street side, its name on both faces, and a lane
	-- across to the bottom straight.
	local gx = gate.x
	local gz = I.z0
	add("base", gx, gz, function(m)
		local laneTo = 4900 - R.EDGE
		slab(m, gx, (gz + laneTo) / 2, 0, 1, laneTo - gz, gate.w, PIT_ASPHALT)
		local span, Hh = gate.w + 10, 30
		local cf = CFrame.new(gx, TOP, gz - WALL / 2)
		for _, e in { -1, 1 } do
			for k = 0, 6 do
				for c2 = 0, 1 do
					local white = (k + c2) % 2 == 0
					part(m, Vector3.new(3, 4, 3.4), cf * CFrame.new(e * span / 2 + (c2 - 0.5) * 3, 2 + k * 4, 0), if white then WHITE else NAVY, nil, true)
				end
			end
			part(m, Vector3.new(8, 2, 8), cf * CFrame.new(e * span / 2, Hh, 0), RED)
		end
		local beam = part(m, Vector3.new(span + 8, 9, 2.4), cf * CFrame.new(0, Hh - 2, 0), RED)
		words(beam, "🏁 CARTOPIA RACEWAY", WHITE, Enum.NormalId.Front, NAVY, nil, 16, 1200)
		words(beam, "VELORA CITY", WHITE, Enum.NormalId.Back, NAVY, nil, 16, 900)
		-- (The gate stands in the city's sidewalk: its kerb dips there, a ramp each side.)
	end)
	add("near", gx, gz, function(m)
		-- Flags either side of the gate and a ticket booth.
		for _, e in { -1, 1 } do
			for k = 0, 2 do
				local x = gx + e * (gate.w / 2 + 14 + k * 9)
				part(m, Vector3.new(0.5, 26, 0.5), CFrame.new(x, TOP + 13, gz - WALL - 8), STEEL_DARK, Enum.Material.Metal)
				part(m, Vector3.new(0.2, 4, 7), CFrame.new(x, TOP + 23.5, gz - WALL - 8 + 3.6) * CFrame.Angles(0, math.pi / 2, 0), if k % 2 == 0 then RED else WHITE, Enum.Material.Fabric)
			end
		end
	end)
end

-- ---------------------------------------------------------------------------------------------
-- The paddock: the teams' transporters behind the garages, awnings out for the guests, and the
-- podium.

-- A team transporter: a three-axle tractor with a sleeper cab hauling a long box trailer in team
-- livery. cf: on the ground at the middle of its length, facing the way the cab points (-Z, as
-- CFrame.lookAt). Tiers: mid (the bulk, the wheels, the name), near (lights, glass, grille,
-- tanks, stacks, skirts, mirrors, doors, the awning and its guests), fine (handles, wipers,
-- lug nuts, steps, the awning's tables).
-- The truck itself is a real model (tools/servicecars, geo/transporter.ts) once its shapes are in;
-- until then, blocks. Which one each truck got, by its seed, so its nearer tiers match.
local RIG = "svc:transporter"
local RIG_SECOND = Color3.fromHex("#12a0d8") -- its second colour as modelled
local realRig: { [number]: boolean } = {}
local function rig(m: Instance, cf: CFrame, col: Color3, col2: Color3): boolean
	if not Builder.has(RIG) or not (Builder.previewMeshes or Builder.complete(RIG)) then
		return false
	end
	local truck = Builder.build(RIG, col)
	if not truck then
		return false
	end
	truck.Name = "Transporter"
	for _, d in truck:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored, d.CanCollide, d.CanTouch, d.CanQuery, d.CastShadow = true, false, false, false, false
			if not d:GetAttribute("Paint") and d.Color:ToHex() == RIG_SECOND:ToHex() then
				d.Color = col2
			end
		end
	end
	-- (Its nose is +Z, ours -Z.)
	truck:PivotTo(cf * CFrame.Angles(0, math.pi, 0))
	truck.Parent = m
	return true
end
local function transporter(m: Instance, cf: CFrame, t: { string }, tier: string, seed: number)
	local col, col2 = Color3.fromHex(t[2]), Color3.fromHex(t[3])
	local W = 8.6
	-- Lengths along the truck, from its back (z = +27) to its nose (z = -27).
	local TR0, TR1 = 27, -14 -- the trailer
	local CAB0, CAB1 = -14, -27 -- the tractor
	local BOX_Y0, BOX_Y1 = 4.4, 14 -- the trailer's box, bottom and top
	local CAB_Y0, CAB_Y1 = 2.6, 11.2
	local function at(x: number, y: number, z: number): CFrame
		return cf * CFrame.new(x, y, z)
	end
	local trailerWheels = { 22, 17.6, 13.2 }
	local tractorWheels = { -9, -12.8, -23.2 }
	if tier == "mid" then
		realRig[seed] = rig(m, cf, col, col2)
		if realRig[seed] then
			-- What it's solid with, and the team's name on both sides of the box.
			local box = part(m, Vector3.new(W, 14, TR0 - TR1), at(0, 7, (TR0 + TR1) / 2), col, nil, true)
			box.Transparency = 1
			local cab = part(m, Vector3.new(W - 0.6, 11, 12), at(0, 5.5, -20.6), col, nil, true)
			cab.Transparency = 1
			local name = part(m, Vector3.new(W + 0.3, 6.6, 28), at(0, 10.2, 1.4), col)
			name.Transparency = 1
			words(name, t[1], col2, Enum.NormalId.Right, NAVY, nil, 10, 600)
			words(name, t[1], col2, Enum.NormalId.Left, NAVY, nil, 10, 600)
			return
		end
		-- The trailer's box, its chassis rails under it, the skirt.
		local box = part(m, Vector3.new(W, BOX_Y1 - BOX_Y0, TR0 - TR1), at(0, (BOX_Y0 + BOX_Y1) / 2, (TR0 + TR1) / 2), col, nil, true)
		words(box, t[1], col2, Enum.NormalId.Right, NAVY, nil, 10, 600)
		words(box, t[1], col2, Enum.NormalId.Left, NAVY, nil, 10, 600)
		part(m, Vector3.new(W - 0.6, 1.2, TR0 - TR1 - 0.4), at(0, BOX_Y0 - 0.6, (TR0 + TR1) / 2), STEEL_DARK, Enum.Material.Metal)
		-- The second colour in a sweep along the box: a band and a wedge at the front.
		part(m, Vector3.new(W + 0.1, 1.6, TR0 - TR1 - 0.6), at(0, BOX_Y0 + 1.6, (TR0 + TR1) / 2), col2)
		-- The cab: the box behind the doors, the sleeper's roof fairing, the bonnet.
		part(m, Vector3.new(W - 0.2, CAB_Y1 - CAB_Y0, 8), at(0, (CAB_Y0 + CAB_Y1) / 2, -19.5), col, nil, true)
		part(m, Vector3.new(W - 0.4, 3.2, 6.2), at(0, CAB_Y1 + 1.4, -18.4), col)
		local fairing = Instance.new("WedgePart")
		fairing.Anchored, fairing.CanCollide, fairing.CanTouch, fairing.CanQuery, fairing.CastShadow = true, false, false, false, false
		fairing.Size = Vector3.new(W - 0.4, 3.2, 2.2)
		fairing.CFrame = at(0, CAB_Y1 + 1.4, -22.6) * CFrame.Angles(0, math.pi, 0)
		fairing.Color = col
		fairing.Material = Enum.Material.SmoothPlastic
		fairing.Parent = m
		part(m, Vector3.new(W - 0.6, 4.4, 3.4), at(0, 4.6, -25.3), col, nil, true)
		-- The tractor's chassis.
		part(m, Vector3.new(4, 1.2, 13.6), at(0, 2.4, -16.3), STEEL_DARK, Enum.Material.Metal)
		-- Wheels: twins on the trailer's three axles and the tractor's drive axles, singles at the
		-- front.
		for _, wz in trailerWheels do
			for _, e in { -1, 1 } do
				disc(m, 3.8, 1.9, at(e * (W / 2 - 1.1), 1.9, wz), TYRE)
			end
		end
		for _, wz in tractorWheels do
			for _, e in { -1, 1 } do
				disc(m, 3.8, if wz == -23.2 then 1.2 else 1.9, at(e * (W / 2 - (if wz == -23.2 then 0.6 else 1.1)), 1.9, wz), TYRE)
			end
		end
		return
	end
	if tier == "near" then
		if not realRig[seed] then
			-- Rims (chrome, the team's colour at the hub).
			for _, list in { trailerWheels, tractorWheels } do
				for _, wz in list do
					for _, e in { -1, 1 } do
						local single = wz == -23.2
						local x = e * (W / 2 - (if single then 0.6 else 1.1) + (if single then 0.62 else 0.97))
						disc(m, 2.5, 0.1, at(x, 1.9, wz), CHROME, Enum.Material.Metal)
						disc(m, 0.9, 0.16, at(x + e * 0.04, 1.9, wz), col2)
					end
				end
				-- The axle between.
			end
			-- Mud flaps behind the wheel sets, the trailer's side skirts between its axles and the tractor.
			for _, e in { -1, 1 } do
				for _, z in { 24.6, -6.6 } do
					part(m, Vector3.new(1.9, 2.6, 0.2), at(e * (W / 2 - 1.1), 1.6, z), BLACK)
				end
				part(m, Vector3.new(0.2, 2.2, 18), at(e * (W / 2 - 0.15), BOX_Y0 - 1.2, 1.6), col2:Lerp(BLACK, 0.2))
			end
			-- The trailer's back: two doors with their seam, bars and handles, tail lights, a bumper.
			part(m, Vector3.new(W - 0.4, BOX_Y1 - BOX_Y0 - 0.6, 0.2), at(0, (BOX_Y0 + BOX_Y1) / 2, TR0 + 0.05), col:Lerp(Color3.new(1, 1, 1), 0.12))
			part(m, Vector3.new(0.15, BOX_Y1 - BOX_Y0 - 0.6, 0.25), at(0, (BOX_Y0 + BOX_Y1) / 2, TR0 + 0.1), STEEL_DARK)
			for _, e in { -1, 1 } do
				for _, dx in { 0.9, 2.8 } do
					part(m, Vector3.new(0.22, BOX_Y1 - BOX_Y0 - 1.2, 0.22), at(e * dx, (BOX_Y0 + BOX_Y1) / 2, TR0 + 0.2), CHROME, Enum.Material.Metal)
				end
				lamp(part(m, Vector3.new(1.2, 0.8, 0.2), at(e * (W / 2 - 1), BOX_Y0 - 0.6, TR0 + 0.15), Color3.fromHex("#ff2a3a"), Enum.Material.Neon))
				part(m, Vector3.new(0.8, 0.8, 0.2), at(e * (W / 2 - 2.2), BOX_Y0 - 0.6, TR0 + 0.15), Color3.fromHex("#ffb020"), Enum.Material.Neon)
			end
			part(m, Vector3.new(W - 1, 0.6, 0.6), at(0, 2, TR0 - 0.2), STEEL_DARK, Enum.Material.Metal)
			-- The box's roof: a white cap with a rim, marker lights along its top edge.
			part(m, Vector3.new(W + 0.2, 0.4, TR0 - TR1 + 0.2), at(0, BOX_Y1 + 0.2, (TR0 + TR1) / 2), WHITE)
			for _, e in { -1, 1 } do
				for k = 0, 4 do
					part(m, Vector3.new(0.2, 0.4, 0.6), at(e * (W / 2 + 0.12), BOX_Y1 - 0.4, TR1 + 2 + k * 9.5), Color3.fromHex("#ffb020"), Enum.Material.Neon)
				end
			end
			-- The landing legs, and the coupling over the tractor's fifth wheel.
			for _, e in { -1, 1 } do
				part(m, Vector3.new(0.6, BOX_Y0 - 0.2, 0.6), at(e * 2.6, (BOX_Y0 - 0.2) / 2, -8.5), STEEL_DARK, Enum.Material.Metal)
				part(m, Vector3.new(1.2, 0.3, 1.2), at(e * 2.6, 0.15, -8.5), STEEL_DARK, Enum.Material.Metal)
			end
			part(m, Vector3.new(3.6, 0.5, 3.6), at(0, 3.3, -11), BLACK)
			-- The cab: windscreen (split), side windows, the doors' lines, the grille, the bumper,
			-- headlamps, the sun visor, mirrors, steps, fuel tanks, the exhaust stacks.
			local nose = -27
			local ws = part(m, Vector3.new(W - 1.2, 3.4, 0.2), at(0, 9, -23.55) * CFrame.Angles(math.rad(-8), 0, 0), GLASS:Lerp(NAVY, 0.45), Enum.Material.Glass)
			ws.Transparency = 0.15
			part(m, Vector3.new(0.3, 3.4, 0.3), at(0, 9, -23.7) * CFrame.Angles(math.rad(-8), 0, 0), BLACK)
			for _, e in { -1, 1 } do
				local side = part(m, Vector3.new(0.2, 2.6, 3.4), at(e * (W / 2 - 0.05), 9, -21.5), GLASS:Lerp(NAVY, 0.45), Enum.Material.Glass)
				side.Transparency = 0.15
				part(m, Vector3.new(0.12, 6.4, 0.15), at(e * (W / 2), 6.4, -19.6), col:Lerp(BLACK, 0.4))
				-- Mirror on its arm.
				part(m, Vector3.new(1.6, 0.25, 0.25), at(e * (W / 2 + 0.7), 9.6, -23.4), BLACK)
				part(m, Vector3.new(0.4, 2.2, 1.1), at(e * (W / 2 + 1.5), 9.2, -23.4), BLACK)
				-- Fuel tank (chrome) and the step over it.
				disc(m, 2.2, 4.6, at(e * (W / 2 - 1.4), 2.6, -14.8) * CFrame.Angles(0, math.pi / 2, 0), CHROME, Enum.Material.Metal)
				-- Stacks behind the cab.
				post(m, 0.8, 9, at(e * (W / 2 - 0.9), 9.4, -14.9), CHROME, Enum.Material.Metal)
				part(m, Vector3.new(0.5, 0.3, 0.5), at(e * (W / 2 - 0.9), 14, -14.9), BLACK)
				-- Headlamps.
				lamp(part(m, Vector3.new(1.6, 0.9, 0.2), at(e * 2.9, 4.6, nose - 0.02), Color3.fromHex("#fffbe6")))
			end
			part(m, Vector3.new(W - 1.2, 0.5, 1.4), at(0, 11.3, -23.9), col2)
			-- The grille: a chrome frame, bars across it.
			part(m, Vector3.new(4, 3.6, 0.2), at(0, 4.9, nose - 0.05), CHROME, Enum.Material.Metal)
			for k = 0, 4 do
				part(m, Vector3.new(3.4, 0.25, 0.15), at(0, 3.5 + k * 0.7, nose - 0.17), BLACK)
			end
			part(m, Vector3.new(W, 1.2, 1), at(0, 1.9, nose - 0.3), CHROME, Enum.Material.Metal)
			-- Licence plate and the team's name over the windscreen.
			part(m, Vector3.new(2, 0.7, 0.12), at(0, 1.9, nose - 0.86), WHITE)
			local plate = part(m, Vector3.new(W - 1.6, 1.1, 0.2), at(0, 12.6, -24.1), NAVY)
			words(plate, t[1], WHITE, Enum.NormalId.Front, nil, nil, 20, 200)
		end
		-- The awning out the trailer's right side, guests under it at tall tables, a flag.
		local AW = 10
		part(m, Vector3.new(AW, 0.3, 22), at(W / 2 + AW / 2, BOX_Y1 - 1.6, 6) * CFrame.Angles(0, 0, math.rad(-6)), col2)
		part(m, Vector3.new(0.3, 1.2, 22), at(W / 2 + AW + 0.1, BOX_Y1 - 2.8, 6), col)
		for _, z in { -4.6, 6, 16.6 } do
			part(m, Vector3.new(0.4, BOX_Y1 - 2.4, 0.4), at(W / 2 + AW - 0.2, (BOX_Y1 - 2.4) / 2, z), STEEL, Enum.Material.Metal)
		end
		local rng = Random.new(seed)
		for k, z in { 0, 8, 13 } do
			local tx = W / 2 + 4.6
			post(m, 0.4, 3.6, at(tx, 1.8, z), STEEL, Enum.Material.Metal)
			disc(m, 2.2, 0.2, at(tx, 3.7, z) * CFrame.Angles(0, 0, math.pi / 2), WHITE)
			for _, e in { -1, 1 } do
				if rng:NextNumber() < 0.75 then
					local who = personOf(rng, at(tx, 0, z + e * 1.7) * CFrame.Angles(0, if e > 0 then 0 else math.pi, 0), if k == 1 then col else nil)
					standing(m, who, "near")
				end
			end
		end
		part(m, Vector3.new(0.3, 18, 0.3), at(W / 2 + AW + 1.4, 9, -6.2), STEEL_DARK, Enum.Material.Metal)
		local flag = part(m, Vector3.new(0.15, 7, 3), at(W / 2 + AW + 1.4, 14, -4.6), col, Enum.Material.Fabric)
		local _ = flag
		-- A TV on the trailer's side under the awning.
		part(m, Vector3.new(0.3, 3.2, 5.4), at(W / 2 + 0.2, 8, 6), BLACK)
		lamp(part(m, Vector3.new(0.1, 2.8, 5), at(W / 2 + 0.4, 8, 6), Color3.fromHex("#4fc3f7"), Enum.Material.Neon))
		return
	end
	-- fine
	if not realRig[seed] then
		for _, e in { -1, 1 } do
			-- Door handles, steps, wipers.
			part(m, Vector3.new(0.15, 0.25, 0.9), at(e * (W / 2 + 0.05), 7.2, -20.8), CHROME, Enum.Material.Metal)
			for k = 0, 1 do
				part(m, Vector3.new(1.4, 0.25, 1.4), at(e * (W / 2 - 0.4), 3.2 + k * 1.3 - 0.8, -18.6), STEEL, Enum.Material.DiamondPlate)
			end
			part(m, Vector3.new(2.6, 0.15, 0.15), at(e * 1.6, 7.5, -23.85) * CFrame.Angles(0, 0, e * math.rad(20)), BLACK)
			-- Lug nuts on each hub.
			for _, list in { trailerWheels, tractorWheels } do
				for _, wz in list do
					local single = wz == -23.2
					local x = e * (W / 2 - (if single then 0.6 else 1.1) + (if single then 0.62 else 0.97) + 0.08)
					for k = 0, 5 do
						local a = k * math.pi / 3
						part(m, Vector3.new(0.12, 0.2, 0.2), at(x, 1.9 + math.sin(a) * 0.75, wz + math.cos(a) * 0.75), CHROME, Enum.Material.Metal)
					end
				end
			end
			-- The air horns on the roof.
			post(m, 0.35, 1.6, at(e * 1.2, CAB_Y1 + 3.2, -21) * CFrame.Angles(math.pi / 2, 0, 0), CHROME, Enum.Material.Metal)
		end
	end
	-- Glasses and plates on the awning's tables.
	for _, z in { 0, 8, 13 } do
		local tx = W / 2 + 4.6
		for k = 0, 2 do
			local a = k * 2.1
			part(m, Vector3.new(0.25, 0.5, 0.25), at(tx + math.cos(a) * 0.6, 4.05, z + math.sin(a) * 0.6), GLASS, Enum.Material.Glass)
		end
	end
end

local function paddock()
	local P = R.PADDOCK
	local G = R.GARAGE
	-- The paddock's paving and its painted bays (base / near).
	local px0, px1 = P.x0, G.x0
	local pzm = (P.z0 + P.z1) / 2
	add("base", (px0 + px1) / 2, pzm, function(m)
		slab(m, (px0 + px1) / 2, pzm, 0, 1, P.z1 - P.z0, px1 - px0, PAVING, nil, Enum.Material.Pavement)
	end)
	-- The transporters: in a row behind the garages, backs to them (doors toward the garages),
	-- awnings out to the side.
	for i, t in TEAMS do
		if i > 6 then
			break
		end
		local z = P.z0 + 22 + (i - 1) * 40
		if z > P.z1 - 18 then
			break
		end
		local x = G.x0 - 38
		local cf = CFrame.lookAt(Vector3.new(x, TOP, z), Vector3.new(x - 1, TOP, z))
		for _, tier in { "mid", "near", "fine" } do
			add(tier, x, z, function(m)
				transporter(m, cf, t, tier, i * 313)
			end)
		end
	end
	-- The podium: the winners' stage. 2, 1, 3 steps lit round their edges on a stage with a red
	-- carpet out to the fans, under a truss arch with WINNERS and the raceway's name, a sponsor wall
	-- behind; the three drivers up on the steps with their trophies held high, photographers and a
	-- TV camera in front, a giant golden Grand Prix trophy beside it, sparks and confetti, and a
	-- crowd of fans cheering at the barrier. The winners' names over the steps are the server's
	-- (server/Raceway: plates Podium1..3).
	local qx, qz = R.PODIUM.x, R.PODIUM.z
	local cf = CFrame.lookAt(Vector3.new(qx, TOP, qz), Vector3.new(qx + 1, TOP, qz))
	local GOLD = Color3.fromHex("#ffcc33")
	local SILVER = Color3.fromHex("#d9dee3")
	local BRONZE = Color3.fromHex("#d7955b")
	local STEPS: { { any } } = { { -14, 8, "2", SILVER }, { 0, 12, "1", GOLD }, { 14, 5, "3", BRONZE } }
	-- A square truss (four chords, rungs between), from a to b in cf's space, w across.
	local function truss(m: Instance, a: Vector3, b: Vector3, w: number, tier: string)
		local mid = (a + b) / 2
		local len = (b - a).Magnitude
		local frame = cf * CFrame.lookAt(mid, b)
		for _, c in { { -1, -1 }, { -1, 1 }, { 1, -1 }, { 1, 1 } } do
			part(m, Vector3.new(0.35, 0.35, len), frame * CFrame.new(c[1] * w / 2, c[2] * w / 2, 0), CHROME, Enum.Material.Metal)
		end
		if tier == "near" then
			local n = math.floor(len / w)
			for k = 0, n do
				local z = -len / 2 + len * k / n
				for _, side in { 1, -1 } do
					part(m, Vector3.new(0.18, w * 1.4, 0.18), frame * CFrame.new(side * w / 2, 0, z) * CFrame.Angles(math.rad(45), 0, 0), CHROME, Enum.Material.Metal)
					part(m, Vector3.new(w * 1.4, 0.18, 0.18), frame * CFrame.new(0, side * w / 2, z) * CFrame.Angles(0, math.rad(45), 0), CHROME, Enum.Material.Metal)
				end
			end
		end
	end
	-- A trophy cup on a base: `h` tall, metal `c`.
	local function cup(m: Instance, base: CFrame, h: number, c: Color3)
		local u = h / 7
		part(m, Vector3.new(2.6 * u, 0.8 * u, 2.6 * u), base * CFrame.new(0, 0.4 * u, 0), NAVY)
		part(m, Vector3.new(2.2 * u, 0.5 * u, 2.2 * u), base * CFrame.new(0, 1.05 * u, 0), Color3.fromHex("#1b2a4a"))
		post(m, 1.6 * u, 0.4 * u, base * CFrame.new(0, 1.5 * u, 0), c, Enum.Material.Metal)
		post(m, 0.55 * u, 1.8 * u, base * CFrame.new(0, 2.5 * u, 0), c, Enum.Material.Metal)
		part(m, Vector3.new(0.9 * u, 0.9 * u, 0.9 * u), base * CFrame.new(0, 3.2 * u, 0), c, Enum.Material.Metal, false, Enum.PartType.Ball)
		part(m, Vector3.new(2.6 * u, 2.6 * u, 2.6 * u), base * CFrame.new(0, 4.6 * u, 0), c, Enum.Material.Metal, false, Enum.PartType.Ball)
		post(m, 2.7 * u, 1.4 * u, base * CFrame.new(0, 5.6 * u, 0), c, Enum.Material.Metal)
		disc(m, 2.9 * u, 0.25 * u, base * CFrame.new(0, 6.3 * u, 0) * CFrame.Angles(0, 0, math.pi / 2), c, Enum.Material.Metal)
		for _, e in { -1, 1 } do
			disc(m, 1.5 * u, 0.25 * u, base * CFrame.new(e * 1.55 * u, 5 * u, 0) * CFrame.Angles(0, math.pi / 2, 0), c, Enum.Material.Metal)
		end
		part(m, Vector3.new(1.6 * u, 0.5 * u, 0.12), base * CFrame.new(0, 1.05 * u, -1.12 * u), c, Enum.Material.Metal)
	end
	add("mid", qx, qz, function(m)
		-- The stage, its skirt and the red carpet out over the paddock to the barrier.
		part(m, Vector3.new(64, 1.2, 30), cf * CFrame.new(0, 0.6, 1), NAVY, nil, true)
		part(m, Vector3.new(64.4, 0.4, 30.4), cf * CFrame.new(0, 1.3, 1), Color3.fromHex("#1b2a4a"))
		part(m, Vector3.new(14, 0.2, 22), cf * CFrame.new(0, 0.1, -25), Color3.fromHex("#b71c1c"), Enum.Material.Fabric)
		part(m, Vector3.new(14, 0.2, 12), cf * CFrame.new(0, 1.55, -8), Color3.fromHex("#b71c1c"), Enum.Material.Fabric)
		for k = 0, 1 do
			part(m, Vector3.new(14, 0.6, 2), cf * CFrame.new(0, 0.3 + k * 0.6 - 0.3, -14.4 - (1 - k) * 2), Color3.fromHex("#b71c1c"), Enum.Material.Fabric, true)
		end
		-- The steps, in their metals, a number on each.
		for _, st in STEPS do
			local block = part(m, Vector3.new(13, st[2] :: number, 10), cf * CFrame.new(st[1] :: number, 1.5 + (st[2] :: number) / 2, 2), Color3.fromHex("#f5f5f5"), nil, true)
			part(m, Vector3.new(13.3, 1.2, 10.3), cf * CFrame.new(st[1] :: number, 1.5 + (st[2] :: number) - 0.5, 2), st[4] :: Color3, Enum.Material.Metal)
			local face = part(m, Vector3.new(7, 6, 0.2), cf * CFrame.new(st[1] :: number, 1.5 + (st[2] :: number) / 2 - 0.4, -3.1), st[4] :: Color3, Enum.Material.Metal)
			words(face, st[3] :: string, NAVY, Enum.NormalId.Front, WHITE, nil, 12, 500)
			local _ = block
		end
		-- The sponsor wall behind (navy) and the truss arch over it all.
		part(m, Vector3.new(58, 22, 1), cf * CFrame.new(0, 12.5, 9.5), NAVY)
		for _, e in { -1, 1 } do
			truss(m, Vector3.new(e * 31, 1.4, 0), Vector3.new(e * 31, 34, 0), 2.4, "mid")
			part(m, Vector3.new(4, 1.4, 4), cf * CFrame.new(e * 31, 0.7, 0), STEEL_DARK, Enum.Material.Metal, true)
		end
		truss(m, Vector3.new(-32, 34, 0), Vector3.new(32, 34, 0), 2.4, "mid")
		local arch = part(m, Vector3.new(44, 6, 0.6), cf * CFrame.new(0, 30, -1.6), RED)
		words(arch, "🏆 WINNERS 🏆", WHITE, Enum.NormalId.Front, NAVY, nil, 12, 900)
		local name = part(m, Vector3.new(40, 4, 0.4), cf * CFrame.new(0, 25, 8.8), RED)
		words(name, string.upper(R.NAME) .. " GRAND PRIX", WHITE, Enum.NormalId.Front, NAVY, nil, 12, 700)
		-- The giant golden Grand Prix trophy on its plinth beside the stage.
		local gt = cf * CFrame.new(-44, 0, 4)
		part(m, Vector3.new(10, 6, 10), gt * CFrame.new(0, 3, 0), NAVY, nil, true)
		part(m, Vector3.new(10.6, 0.8, 10.6), gt * CFrame.new(0, 6.2, 0), GOLD, Enum.Material.Metal)
		local plaque = part(m, Vector3.new(8, 2.4, 0.2), gt * CFrame.new(0, 3.2, -5.1), GOLD, Enum.Material.Metal)
		words(plaque, "GRAND PRIX", NAVY, Enum.NormalId.Front, nil, nil, 16, 400)
		cup(m, gt * CFrame.new(0, 6.6, 0), 22, GOLD)
	end)
	add("near", qx, qz, function(m)
		-- Lights round each step's edges, gold, silver, bronze.
		for _, st in STEPS do
			local top = 1.5 + (st[2] :: number)
			for _, e in { -1, 1 } do
				lamp(part(m, Vector3.new(0.3, st[2] :: number, 0.3), cf * CFrame.new((st[1] :: number) + e * 6.6, 1.5 + (st[2] :: number) / 2, -3.2), st[4] :: Color3, Enum.Material.Neon))
			end
			lamp(part(m, Vector3.new(13.4, 0.3, 0.3), cf * CFrame.new(st[1] :: number, top - 1.3, -3.25), st[4] :: Color3, Enum.Material.Neon))
		end
		-- The sponsor wall's tiles, step and repeat.
		for row = 0, 2 do
			for col = 0, 5 do
				if row == 0 and col >= 1 and col <= 4 then
					continue
				end
				local tile = part(m, Vector3.new(8.4, 4, 0.2), cf * CFrame.new(-23.5 + col * 9.4, 6 + row * 5.6, 8.9), WHITE)
				logo(tile, row * 6 + col + 1, Enum.NormalId.Front, 300)
			end
		end
		-- The trophies on the steps.
		for _, st in STEPS do
			cup(m, cf * CFrame.new(st[1] :: number, 1.5 + (st[2] :: number), 5.2), 4.2, st[4] :: Color3)
		end
		-- Gold rope posts along the carpet.
		for k = 0, 4 do
			for _, e in { -1, 1 } do
				local at = cf * CFrame.new(e * 8, 0, -16 - k * 5)
				post(m, 0.35, 3, at * CFrame.new(0, 1.5, 0), GOLD, Enum.Material.Metal)
				part(m, Vector3.new(0.7, 0.7, 0.7), at * CFrame.new(0, 3.1, 0), GOLD, Enum.Material.Metal, false, Enum.PartType.Ball)
				if k < 4 then
					part(m, Vector3.new(0.25, 0.25, 5), at * CFrame.new(0, 2.5, -2.5), Color3.fromHex("#b71c1c"), Enum.Material.Fabric)
				end
			end
		end
		-- Lights hanging from the arch, a TV camera on its tripod, photographers.
		for k = -3, 3 do
			local l = part(m, Vector3.new(1.4, 1.8, 1.4), cf * CFrame.new(k * 8, 32, -1) * CFrame.Angles(math.rad(-35), 0, 0), BLACK, Enum.Material.Metal)
			local _ = l
			lamp(part(m, Vector3.new(1.1, 0.2, 1.1), cf * CFrame.new(k * 8, 31.2, -1.6) * CFrame.Angles(math.rad(-35), 0, 0), Color3.fromHex("#fff6d8"), Enum.Material.Neon))
		end
		local tv = cf * CFrame.new(16, 0, -26)
		for q = 0, 2 do
			local a = q * math.pi * 2 / 3
			part(m, Vector3.new(0.25, 5.6, 0.25), tv * CFrame.new(math.cos(a) * 1, 2.6, math.sin(a) * 1) * CFrame.Angles(math.sin(a) * 0.35, 0, -math.cos(a) * 0.35), BLACK, Enum.Material.Metal)
		end
		part(m, Vector3.new(1.6, 1.6, 3.4), tv * CFrame.new(0, 5.8, 0), Color3.fromHex("#263238"), Enum.Material.Metal)
		disc(m, 1.2, 1.4, tv * CFrame.new(0, 5.8, 2.2) * CFrame.Angles(0, math.pi / 2, 0), BLACK, Enum.Material.Glass)
		local rng = Random.new(77)
		-- The three drivers on their steps (team suits), trophies held high.
		for k, st in STEPS do
			local t = TEAMS[k * 3 - 1]
			local pos = cf * CFrame.new((st[1] :: number) - 2.5, 1.5 + (st[2] :: number), 1) * CFrame.Angles(0, math.pi, 0)
			local who = personOf(rng, pos * CFrame.Angles(0, math.pi, 0), Color3.fromHex(t[2]))
			who.pants = Color3.fromHex(t[2])
			who.cap = nil
			standing(m, who, "near", if k == 2 then "cheer" else "fist")
		end
		for k, px in { -12, -4, 6 } do
			local pos = cf * CFrame.new(px, 0, -19 - (k % 2) * 3)
			local who = personOf(rng, pos * CFrame.Angles(0, math.pi, 0))
			standing(m, who, "near", "phone")
			part(m, Vector3.new(1, 0.9, 0.8), pos * CFrame.new(0, 4.1, -0.9), BLACK, Enum.Material.Metal)
		end
		-- Sparks from the stage's front corners and confetti falling from the arch, all the time.
		for _, e in { -1, 1 } do
			local holder = part(m, Vector3.new(1.4, 0.6, 1.4), cf * CFrame.new(e * 29, 1.8, -12), BLACK, Enum.Material.Metal)
			local sp = Instance.new("ParticleEmitter")
			sp.Color = ColorSequence.new(Color3.fromHex("#fff3b0"), Color3.fromHex("#ffb300"))
			sp.LightEmission = 1
			sp.Size = NumberSequence.new(0.35, 0)
			sp.Lifetime = NumberRange.new(0.6, 1.1)
			sp.Rate = 40
			sp.Speed = NumberRange.new(14, 22)
			sp.SpreadAngle = Vector2.new(12, 12)
			sp.Acceleration = Vector3.new(0, -30, 0)
			sp.EmissionDirection = Enum.NormalId.Top
			sp.Parent = holder
		end
		local sky = part(m, Vector3.new(50, 0.2, 18), cf * CFrame.new(0, 33, -2), WHITE)
		sky.Transparency = 1
		local conf = Instance.new("ParticleEmitter")
		conf.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromHex("#e53935")),
			ColorSequenceKeypoint.new(0.25, Color3.fromHex("#fdd835")),
			ColorSequenceKeypoint.new(0.5, Color3.fromHex("#1e88e5")),
			ColorSequenceKeypoint.new(0.75, Color3.fromHex("#43a047")),
			ColorSequenceKeypoint.new(1, Color3.fromHex("#f06292")),
		})
		conf.Size = NumberSequence.new(0.35)
		conf.Lifetime = NumberRange.new(5, 7)
		conf.Rate = 30
		conf.Speed = NumberRange.new(1, 3)
		conf.SpreadAngle = Vector2.new(40, 40)
		conf.Acceleration = Vector3.new(0, -4, 0)
		conf.Drag = 0.6
		conf.RotSpeed = NumberRange.new(-180, 180)
		conf.Rotation = NumberRange.new(0, 360)
		conf.EmissionDirection = Enum.NormalId.Bottom
		conf.Parent = sky
		-- Confetti that's landed on the stage.
		local crng = Random.new(2024)
		for _ = 1, 80 do
			part(m, Vector3.new(0.5, 0.1, 0.3), cf * CFrame.new(crng:NextNumber(-30, 30), 1.55, crng:NextNumber(-13, 14)) * CFrame.Angles(0, crng:NextNumber(0, math.pi), 0), Color3.fromHex(FANS[crng:NextInteger(1, #FANS)]))
		end
		-- The barrier the fans lean on.
		for k = -5, 5 do
			local at = cf * CFrame.new(k * 4, 0, -38)
			part(m, Vector3.new(4, 3.4, 0.3), at * CFrame.new(0, 1.9, 0), Color3.fromHex("#cfd8dc"), Enum.Material.Metal)
			for _, e in { -1, 1 } do
				part(m, Vector3.new(0.25, 0.25, 1.8), at * CFrame.new(e * 1.9, 0.12, 0), Color3.fromHex("#cfd8dc"), Enum.Material.Metal)
			end
		end
	end)
	-- The fans at the podium's barrier: rows of them on their feet, cheering.
	do
		local spots = {}
		local frng = Random.new(919)
		for row = 0, 3 do
			for k = -7, 7 do
				if frng:NextNumber() < 0.85 then
					local at = cf * CFrame.new(k * 3.1 + frng:NextNumber(-0.12, 0.12) + (row % 2) * 1.5, 0, -40 - row * 2.6)
					table.insert(spots, at)
				end
			end
		end
		crowdStanding(spots, 404)
	end
	-- Guests and crews about the paddock; barriers keeping them off the lanes; flags.
	add("near", (px0 + px1) / 2, pzm, function(m)
		local rng = Random.new(4040)
		for _ = 1, 26 do
			local x = rng:NextNumber(px0 + 8, px1 - 60)
			local z = rng:NextNumber(P.z0 + 8, P.z1 - 8)
			if math.abs(x - qx) < 40 and math.abs(z - qz) < 24 then
				continue
			end
			local who = personOf(rng, CFrame.new(x, TOP, z) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0))
			standing(m, who, "near")
		end
		-- Team flags along the paddock's back edge.
		for k = 0, 9 do
			local z = P.z0 + 10 + k * (P.z1 - P.z0 - 20) / 9
			local t = TEAMS[k + 1]
			part(m, Vector3.new(0.4, 20, 0.4), CFrame.new(px0 + 4, TOP + 10, z), STEEL_DARK, Enum.Material.Metal)
			part(m, Vector3.new(0.15, 9, 2.6), CFrame.new(px0 + 4, TOP + 14.5, z + 1.4), Color3.fromHex(t[2]), Enum.Material.Fabric)
		end
	end)
	add("fine", (px0 + px1) / 2, pzm, function(m)
		local rng = Random.new(4040)
		for _ = 1, 26 do
			local x = rng:NextNumber(px0 + 8, px1 - 60)
			local z = rng:NextNumber(P.z0 + 8, P.z1 - 8)
			if math.abs(x - qx) < 40 and math.abs(z - qz) < 24 then
				continue
			end
			local who = personOf(rng, CFrame.new(x, TOP, z) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0))
			standing(m, who, "fine")
		end
	end)
	-- The concourse behind the grandstand (between its back and the wall): food stalls, fans
	-- queuing, bins and benches.
	local GS = R.GRANDSTAND
	local I = R.INSIDE
	local cx0 = GS.x0 + 8 * 5 + 4
	local cx1 = I.x1
	add("base", (cx0 + cx1) / 2, (GS.z0 + GS.z1) / 2, function(m)
		local zs, ze = GS.z0 - 16, GS.z1 + 16
		local pieces = math.ceil((ze - zs) / 180)
		for q = 0, pieces - 1 do
			local a, b = zs + (ze - zs) * q / pieces, zs + (ze - zs) * (q + 1) / pieces
			slab(m, (cx0 + cx1) / 2, (a + b) / 2, 0, 1, b - a, cx1 - cx0, PAVING, nil, Enum.Material.Pavement)
		end
	end)
	local stalls = { { "🍔 BURGERS", "#e53935" }, { "🌭 HOT DOGS", "#fb8c00" }, { "🍦 ICE CREAM", "#f06292" }, { "🥤 SODA", "#1e88e5" }, { "🍕 PIZZA", "#43a047" }, { "🏁 SHOP", "#14213d" } }
	for k, st in stalls do
		local z = GS.z0 + 40 + (k - 1) * (GS.z1 - GS.z0 - 80) / (#stalls - 1)
		local x = cx1 - 14
		add("mid", x, z, function(m)
			local c = Color3.fromHex(st[2])
			part(m, Vector3.new(10, 8, 14), CFrame.new(x + 2, TOP + 4, z), WHITE, nil, true)
			part(m, Vector3.new(12, 0.6, 16), CFrame.new(x + 1, TOP + 8.3, z), c)
			local sign = part(m, Vector3.new(0.4, 2.6, 13), CFrame.new(x - 4.4, TOP + 9.9, z), c)
			words(sign, st[1], WHITE, Enum.NormalId.Left, NAVY, nil, 18, 400)
			-- The counter's window and awning in stripes.
			for q = 0, 5 do
				part(m, Vector3.new(3.4, 0.3, 2.3), CFrame.new(x - 4.4, TOP + 7, z - 6 + q * 2.4) * CFrame.Angles(0, 0, math.rad(-20)), if q % 2 == 0 then c else WHITE)
			end
			part(m, Vector3.new(0.3, 3, 10), CFrame.new(x - 3.1, TOP + 5, z), BLACK)
		end)
		add("near", x, z, function(m)
			local rng = Random.new(k * 59)
			for q = 0, 3 do
				local who = personOf(rng, CFrame.new(x - 8 - q * 2.6, TOP, z + rng:NextNumber(-2, 2)) * CFrame.Angles(0, -math.pi / 2, 0))
				standing(m, who, "near")
			end
		end)
	end
end

-- ---------------------------------------------------------------------------------------------
-- The fan zone in the arena's west end (R.FANZONE): a paved plaza with the Cartopia Eye (a big
-- wheel that turns), the big screen (the next Grand Prix's time on this player's clock), a row
-- of food trucks, the teams' merch tents, picnic tables under umbrellas, festoon lights over it
-- all, and crowds of townspeople (live and cheering up close). And the fans' car parks
-- (R.PARKS): rows of the game's own cars, lamp posts between.

-- The big wheels turning (client: Raceway.start spins them): its hub part, the parts that turn
-- with it and the cabins that hang level.
type Wheel = { hub: BasePart, spin: { BasePart }, cabins: { { pin: Vector3, parts: { BasePart }, off: { CFrame } } }, rel: { CFrame }?, base: CFrame? }
local WHEELS: { Wheel } = {}

-- The everyday cars fans drive in and park (no buses, vans, trucks, bikes or boats), cheapest
-- first. (The Dragway's car park takes them too, client/DragwayLife.)
local poolCache: { any }? = nil
local function parkPool(): { any }
	if poolCache then
		return poolCache
	end
	local BODIES = { compact = true, sedan = true, roadster = true, muscle = true, rally = true, hatch = true, suv = true, coupe = true, bubble = true, wagon = true, classic = true, offroad = true, super = true, wedge = true, lowrider = true }
	local pool = {}
	for _, c in data.CARS do
		if not c.bucks and (c.price or 0) > 0 and c.price <= 30000 and c.colors and #c.colors > 0 and BODIES[c.body] then
			table.insert(pool, c)
		end
	end
	table.sort(pool, function(a, b)
		return a.price < b.price
	end)
	poolCache = pool
	return pool
end

local function fanZone()
	local Z = R.FANZONE
	local PLAZA = Color3.fromHex("#d8c7a6")
	local PLAZA2 = Color3.fromHex("#c7b08a")
	local WOOD = Color3.fromHex("#8d6e4f")
	local GOLDEN = Color3.fromHex("#ffcf40")

	-- The plaza's paving: big squares in two tones, a granite edge.
	local S = 40
	local nx, nz = math.ceil((Z.x1 - Z.x0) / S), math.ceil((Z.z1 - Z.z0) / S)
	local sx, sz = (Z.x1 - Z.x0) / nx, (Z.z1 - Z.z0) / nz
	for a = 0, nx - 1 do
		local x = Z.x0 + (a + 0.5) * sx
		add("base", x, (Z.z0 + Z.z1) / 2, function(m)
			for b = 0, nz - 1 do
				local z = Z.z0 + (b + 0.5) * sz
				part(m, Vector3.new(sx, 0.3, sz), CFrame.new(x, TOP - 0.05, z), if (a + b) % 2 == 0 then PLAZA else PLAZA2, Enum.Material.Pavement, true)
			end
		end)
	end
	add("mid", (Z.x0 + Z.x1) / 2, (Z.z0 + Z.z1) / 2, function(m)
		local w, d = Z.x1 - Z.x0, Z.z1 - Z.z0
		local cx, cz = (Z.x0 + Z.x1) / 2, (Z.z0 + Z.z1) / 2
		for _, e in { -1, 1 } do
			part(m, Vector3.new(w + 2, 0.45, 1.2), CFrame.new(cx, TOP + 0.05, cz + e * (d / 2 + 0.6)), CONCRETE_DARK, Enum.Material.Granite)
			part(m, Vector3.new(1.2, 0.45, d + 2), CFrame.new(cx + e * (w / 2 + 0.6), TOP + 0.05, cz), CONCRETE_DARK, Enum.Material.Granite)
		end
	end)

	-- ---- The Cartopia Eye ----
	local C = Vector3.new(Z.x0 + 78, TOP, Z.z0 + 120) -- its foot, middle
	local RAD, HUB = 44, 56
	local N = 16 -- cabins (and spokes a side)
	local SEG = 32 -- rim pieces a side
	local HALF = 4.5 -- the two rims either side of the middle
	add("mid", C.X, C.Z, function(m)
		local wheelM = Instance.new("Model")
		wheelM.Name = "CartopiaEye"
		local hubC = CFrame.new(C.X, TOP + HUB, C.Z) -- the axle along x
		-- The legs: an A-frame each side down to concrete feet, braced across.
		for _, e in { -1, 1 } do
			local top = Vector3.new(C.X + e * (HALF + 3), TOP + HUB, C.Z)
			for _, f in { -1, 1 } do
				local foot = Vector3.new(C.X + e * (HALF + 9), TOP + 0.5, C.Z + f * 30)
				local mid = (top + foot) / 2
				part(wheelM, Vector3.new(1.6, 1.6, (top - foot).Magnitude), CFrame.lookAt(mid, top), WHITE, Enum.Material.Metal)
				part(wheelM, Vector3.new(4, 1.2, 4), CFrame.new(foot.X, TOP + 0.6, foot.Z), CONCRETE, Enum.Material.Concrete, true)
				-- A tie from leg to leg two-thirds of the way down.
			end
			local lo = TOP + HUB * 0.35
			part(wheelM, Vector3.new(1, 1, 30 * 1.3), CFrame.new(C.X + e * (HALF + 3 + 6 * 0.65), lo, C.Z), WHITE, Enum.Material.Metal)
			-- The axle's bearing.
			part(wheelM, Vector3.new(3, 4, 4), CFrame.new(top.X, top.Y, top.Z), STEEL_DARK, Enum.Material.Metal)
		end
		local hub = part(wheelM, Vector3.new(2 * HALF + 8, 5, 5), hubC, STEEL, Enum.Material.Metal, false, Enum.PartType.Cylinder)
		hub.Name = "Hub"
		local wheel: Wheel = { hub = hub, spin = {}, cabins = {} }
		local function spin(p: BasePart): BasePart
			table.insert(wheel.spin, p)
			return p
		end
		-- The hub's cap: the raceway's chequer on a disc each side.
		for _, e in { -1, 1 } do
			spin(disc(wheelM, 11, 0.6, hubC * CFrame.new(e * (HALF + 1.2), 0, 0), RED, Enum.Material.SmoothPlastic))
			spin(disc(wheelM, 7, 0.7, hubC * CFrame.new(e * (HALF + 1.3), 0, 0), WHITE, Enum.Material.SmoothPlastic))
		end
		-- The rims: chords round a circle, each side; bulbs along them.
		local function ring(a: number): Vector3
			return Vector3.new(0, math.sin(a) * RAD, math.cos(a) * RAD)
		end
		for _, e in { -1, 1 } do
			for k = 0, SEG - 1 do
				local a0, a1 = k / SEG * math.pi * 2, (k + 1) / SEG * math.pi * 2
				local p0 = hubC * (ring(a0) + Vector3.new(e * HALF, 0, 0))
				local p1 = hubC * (ring(a1) + Vector3.new(e * HALF, 0, 0))
				spin(part(wheelM, Vector3.new(1.2, 1.2, (p1 - p0).Magnitude + 0.6), CFrame.lookAt((p0 + p1) / 2, p1), WHITE, Enum.Material.Metal))
				-- An inner rim too, a lattice between them.
				local q0 = hubC * (ring(a0) * 0.86 + Vector3.new(e * HALF, 0, 0))
				local q1 = hubC * (ring(a1) * 0.86 + Vector3.new(e * HALF, 0, 0))
				spin(part(wheelM, Vector3.new(0.7, 0.7, (q1 - q0).Magnitude + 0.4), CFrame.lookAt((q0 + q1) / 2, q1), WHITE, Enum.Material.Metal))
				spin(part(wheelM, Vector3.new(0.5, 0.5, (q1 - p0).Magnitude), CFrame.lookAt((p0 + q1) / 2, q1), WHITE, Enum.Material.Metal))
				-- The bulbs: warm white, every other one the raceway's red.
				local b = hubC * (ring((a0 + a1) / 2) * 1.0 + Vector3.new(e * (HALF + 0.75), 0, 0))
				spin(lamp(part(wheelM, Vector3.new(0.9, 0.9, 0.9), CFrame.new(b), if k % 2 == 0 then Color3.fromHex("#fff1c2") else Color3.fromHex("#ff5a5a"), Enum.Material.SmoothPlastic, false, Enum.PartType.Ball)))
			end
			-- The spokes.
			for k = 0, N - 1 do
				local a = k / N * math.pi * 2
				local p0 = hubC * Vector3.new(e * (HALF + 0.5), 0, 0)
				local p1 = hubC * (ring(a) + Vector3.new(e * HALF, 0, 0))
				spin(part(wheelM, Vector3.new(0.6, 0.6, (p1 - p0).Magnitude), CFrame.lookAt((p0 + p1) / 2, p1), STEEL, Enum.Material.Metal))
			end
		end
		-- The cabins: on a bar across the rims at each spoke's end, hanging level, in the teams'
		-- colours, glazed all round under a domed roof.
		for k = 0, N - 1 do
			local a = (k + 0.5) / N * math.pi * 2
			local pin = hubC * ring(a)
			spin(part(wheelM, Vector3.new(2 * HALF, 0.8, 0.8), CFrame.new(pin), STEEL_DARK, Enum.Material.Metal))
			local t = TEAMS[k % #TEAMS + 1]
			local col = Color3.fromHex(t[2])
			local cab = CFrame.new(pin) * CFrame.new(0, -5.2, 0)
			local parts = {
				part(wheelM, Vector3.new(0.4, 2.4, 0.4), CFrame.new(pin) * CFrame.new(0, -1.4, 0), STEEL_DARK, Enum.Material.Metal),
				part(wheelM, Vector3.new(6.4, 1, 6.4), cab * CFrame.new(0, -2.6, 0), col),
				part(wheelM, Vector3.new(6.4, 1.2, 6.4), cab * CFrame.new(0, -1.5, 0), col:Lerp(Color3.new(1, 1, 1), 0.2)),
				part(wheelM, Vector3.new(6, 3, 6), cab * CFrame.new(0, 0.6, 0), GLASS, Enum.Material.Glass),
				part(wheelM, Vector3.new(6.6, 0.8, 6.6), cab * CFrame.new(0, 2.5, 0), col),
				part(wheelM, Vector3.new(4.6, 1.4, 4.6), cab * CFrame.new(0, 3.3, 0), WHITE),
			}
			parts[4].Transparency = 0.45
			for _, c in { { -1, -1 }, { -1, 1 }, { 1, -1 }, { 1, 1 } } do
				table.insert(parts, part(wheelM, Vector3.new(0.4, 3, 0.4), cab * CFrame.new(c[1] * 2.95, 0.6, c[2] * 2.95), col, Enum.Material.Metal))
			end
			local off = {}
			for i, p in parts do
				off[i] = CFrame.new(pin):ToObjectSpace(p.CFrame)
			end
			table.insert(wheel.cabins, { pin = hubC:PointToObjectSpace(pin), parts = parts, off = off })
		end
		-- The loading deck under it, its steps, and the ticket kiosk with its name.
		part(wheelM, Vector3.new(18, 3.4, 16), CFrame.new(C.X, TOP + 1.7, C.Z), CONCRETE, Enum.Material.Concrete, true)
		for k = 1, 4 do
			part(wheelM, Vector3.new(12, 0.85 * k, 1.6), CFrame.new(C.X, TOP + 0.425 * k, C.Z - 8 - (5 - k) * 1.6 + 0.8), CONCRETE_DARK, Enum.Material.Concrete, true)
		end
		-- Its rail round the deck's edge.
		for _, e in { -1, 1 } do
			part(wheelM, Vector3.new(0.3, 0.3, 16), CFrame.new(C.X + e * 8.8, TOP + 6.4, C.Z), CHROME, Enum.Material.Metal)
		end
		local kiosk = CFrame.new(C.X + 16, TOP, C.Z - 16)
		part(wheelM, Vector3.new(8, 8, 6), kiosk * CFrame.new(0, 4, 0), RED)
		part(wheelM, Vector3.new(9, 0.8, 7), kiosk * CFrame.new(0, 8.4, 0), WHITE)
		local win = part(wheelM, Vector3.new(5, 3, 0.2), kiosk * CFrame.new(0, 4.6, -3.05), GLASS, Enum.Material.Glass)
		win.Transparency = 0.3
		local sign = part(wheelM, Vector3.new(12, 3, 0.4), kiosk * CFrame.new(0, 10.6, 0), NAVY)
		words(sign, "🎡 CARTOPIA EYE", GOLDEN, Enum.NormalId.Front, nil, family("LuckiestGuy"), 14, 500)
		words(sign, "🎡 CARTOPIA EYE", GOLDEN, Enum.NormalId.Back, nil, family("LuckiestGuy"), 14, 500)
		-- A queue between rails.
		for k = 0, 4 do
			post(wheelM, 0.3, 3, CFrame.new(C.X - 7 + k * 3.5, TOP + 1.5, C.Z - 22), CHROME, Enum.Material.Metal)
			post(wheelM, 0.3, 3, CFrame.new(C.X - 7 + k * 3.5, TOP + 1.5, C.Z - 26), CHROME, Enum.Material.Metal)
		end
		part(wheelM, Vector3.new(14, 0.25, 0.25), CFrame.new(C.X, TOP + 2.8, C.Z - 22), RED)
		part(wheelM, Vector3.new(14, 0.25, 0.25), CFrame.new(C.X, TOP + 2.8, C.Z - 26), RED)
		wheelM.Parent = m
		table.insert(WHEELS, wheel)
	end)
	-- The queue for it.
	do
		local spots = {}
		for k = 0, 6 do
			local p = Vector3.new(C.X - 8 + k * 2.4, TOP, C.Z - 24 + (k % 2) * 0.6)
			table.insert(spots, CFrame.lookAt(p, p + Vector3.new(1, 0, 0.5)))
		end
		crowdStanding(spots, 5101, true)
	end

	-- ---- The big screen ----
	local SC = Vector3.new(Z.x0 + 22, TOP, Z.z0 + 330) -- facing +x, over the plaza
	add("mid", SC.X, SC.Z, function(m)
		local cf = CFrame.lookAt(SC, SC + Vector3.new(1, 0, 0))
		local W, Hh, LIFT = 48, 27, 14
		-- Two truss towers, the frame, the screen.
		for _, e in { -1, 1 } do
			for _, c in { { -1, -1 }, { -1, 1 }, { 1, -1 }, { 1, 1 } } do
				part(m, Vector3.new(0.5, LIFT + Hh + 2, 0.5), cf * CFrame.new(e * (W / 2 + 2) + c[1] * 1.2, (LIFT + Hh + 2) / 2, 2 + c[2] * 1.2), STEEL, Enum.Material.Metal)
			end
			for k = 1, math.floor((LIFT + Hh) / 4) do
				part(m, Vector3.new(2.6, 0.25, 0.25), cf * CFrame.new(e * (W / 2 + 2), k * 4, 0.8), STEEL, Enum.Material.Metal)
				part(m, Vector3.new(2.6, 0.25, 0.25), cf * CFrame.new(e * (W / 2 + 2), k * 4, 3.2), STEEL, Enum.Material.Metal)
			end
			part(m, Vector3.new(5, 1.2, 5), cf * CFrame.new(e * (W / 2 + 2), 0.6, 2), CONCRETE, Enum.Material.Concrete, true)
		end
		part(m, Vector3.new(W + 8, 1.4, 3), cf * CFrame.new(0, LIFT + Hh + 2, 2), STEEL_DARK, Enum.Material.Metal)
		part(m, Vector3.new(W + 2, Hh + 2, 1.6), cf * CFrame.new(0, LIFT + Hh / 2, 1.6), BLACK)
		local screen = part(m, Vector3.new(W, Hh, 0.3), cf * CFrame.new(0, LIFT + Hh / 2, 0.7), Color3.fromHex("#0b1020"))
		local g = Instance.new("SurfaceGui")
		g.Face = Enum.NormalId.Front
		g.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		g.CanvasSize = Vector2.new(960, 540)
		g.LightInfluence = 0
		g.Brightness = 1.6
		g.MaxDistance = 900
		local bg = Instance.new("Frame")
		bg.Size = UDim2.fromScale(1, 1)
		bg.BackgroundColor3 = Color3.new(1, 1, 1)
		bg.BorderSizePixel = 0
		local grad = Instance.new("UIGradient")
		grad.Rotation = 90
		grad.Color = ColorSequence.new(Color3.fromHex("#1b2a5c"), Color3.fromHex("#0b1020"))
		grad.Parent = bg
		bg.Parent = g
		local function line(text: string, y: number, h: number, color: Color3): TextLabel
			local l = Instance.new("TextLabel")
			l.BackgroundTransparency = 1
			l.Position = UDim2.fromScale(0.05, y)
			l.Size = UDim2.fromScale(0.9, h)
			l.Text = text
			l.TextScaled = true
			l.FontFace = family("LuckiestGuy")
			l.TextColor3 = color
			local st = Instance.new("UIStroke")
			st.Thickness = 5
			st.Color = Color3.fromHex("#05070f")
			st.Parent = l
			SignText.mark(l)
			l.Parent = bg
			return l
		end
		line("🏁 CARTOPIA RACEWAY 🏁", 0.07, 0.2, WHITE)
		line("GRAND PRIX", 0.33, 0.28, GOLDEN)
		local when = line(HubEv.SIGN_DEFAULT, 0.67, 0.2, Color3.fromHex("#7cf5ff"))
		when:SetAttribute("EventId", "race")
		pcall(function()
			game:GetService("CollectionService"):AddTag(when, HubEv.TIME_TAG)
		end)
		g.Parent = screen
		-- Speakers either side and a camera platform.
		for _, e in { -1, 1 } do
			part(m, Vector3.new(4, 8, 4), cf * CFrame.new(e * (W / 2 + 2), LIFT + Hh - 6, -1.4), BLACK)
			disc(m, 2.6, 0.2, cf * CFrame.new(e * (W / 2 + 2), LIFT + Hh - 4.5, -3.45) * CFrame.Angles(0, math.pi / 2, 0), STEEL_DARK)
			disc(m, 2.6, 0.2, cf * CFrame.new(e * (W / 2 + 2), LIFT + Hh - 7.5, -3.45) * CFrame.Angles(0, math.pi / 2, 0), STEEL_DARK)
		end
	end)
	-- A crowd watching it.
	do
		local spots = {}
		local rng = Random.new(77)
		for row = 0, 4 do
			for k = 0, 9 do
				local p = Vector3.new(SC.X + 34 + row * 3.2 + rng:NextNumber(-0.6, 0.6), TOP, SC.Z - 20 + k * 4.4 + (row % 2) * 2 + rng:NextNumber(-0.5, 0.5))
				table.insert(spots, CFrame.lookAt(p, Vector3.new(SC.X, TOP, SC.Z + rng:NextNumber(-10, 10))))
			end
		end
		crowdStanding(spots, 5202)
	end

	-- ---- Food trucks, along the plaza's track side, hatches to the plaza ----
	local FOOD = {
		{ "TURBO TACOS", "🌮", "#ff7043", "#ffeb3b" },
		{ "PIT STOP PIZZA", "🍕", "#e53935", "#ffffff" },
		{ "BURNOUT BURGERS", "🍔", "#fdd835", "#c62828" },
		{ "FROSTY LAPS", "🍦", "#4fc3f7", "#ffffff" },
		{ "HOT LAP DOGS", "🌭", "#8e24aa", "#ffd54f" },
		{ "NITRO NOODLES", "🍜", "#43a047", "#ffffff" },
	}
	local TX = Z.x1 - 14
	for k, f in FOOD do
		local tz = Z.z0 + 70 + (k - 1) * 66
		local body, trim = Color3.fromHex(f[3]), Color3.fromHex(f[4])
		add("mid", TX, tz, function(m)
			-- (In the truck's frame: +X along it (cab at +X), -Z the hatch side.)
			local t = CFrame.new(TX, TOP, tz) * CFrame.Angles(0, math.pi / 2, 0)
			part(m, Vector3.new(19, 1, 7), t * CFrame.new(1, 1.6, 0), BLACK)
			part(m, Vector3.new(14, 7, 7.4), t * CFrame.new(-1.5, 5.6, 0), body, Enum.Material.SmoothPlastic, true)
			part(m, Vector3.new(4.6, 5, 7.2), t * CFrame.new(8.2, 4.6, 0), body:Lerp(Color3.new(1, 1, 1), 0.15), Enum.Material.SmoothPlastic, true)
			part(m, Vector3.new(14.2, 1.2, 7.6), t * CFrame.new(-1.5, 2.9, 0), trim)
			local roofSign = part(m, Vector3.new(11, 2.6, 0.4), t * CFrame.new(-1.5, 10.6, 0), WHITE)
			for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
				words(roofSign, `{f[2]} {f[1]}`, body, face, NAVY, family("LuckiestGuy"), 14, 600)
			end
			for _, wx in { -6.2, 3.6, 7.6 } do
				for _, wz in { -1, 1 } do
					disc(m, 2.6, 1, t * CFrame.new(wx, 1.3, wz * 3.4) * CFrame.Angles(0, math.pi / 2, 0), TYRE)
				end
			end
		end)
		add("near", TX, tz, function(m)
			local t = CFrame.new(TX, TOP, tz) * CFrame.Angles(0, math.pi / 2, 0)
			-- The hatch: an opening, a counter, the awning flap propped up, a menu board.
			part(m, Vector3.new(8, 3.4, 0.2), t * CFrame.new(-2, 6.4, -3.75), Color3.fromHex("#2a2f36"))
			part(m, Vector3.new(8.6, 0.35, 1.6), t * CFrame.new(-2, 4.65, -4.3), CHROME, Enum.Material.Metal)
			part(m, Vector3.new(8.6, 0.25, 3), t * CFrame.new(-2, 8.6, -5) * CFrame.Angles(math.rad(-25), 0, 0), trim)
			for _, e in { -1, 1 } do
				part(m, Vector3.new(0.2, 3.2, 0.2), t * CFrame.new(-2 + e * 4.1, 7.6, -5.9) * CFrame.Angles(math.rad(-25), 0, 0), CHROME, Enum.Material.Metal)
			end
			local menu = part(m, Vector3.new(3.8, 4.6, 0.25), t * CFrame.new(-8.1, 6.2, -3.6), Color3.fromHex("#1d1f24"))
			words(menu, `{f[2]}\nMENU`, Color3.fromHex("#ffe082"), Enum.NormalId.Front, nil, family("LuckiestGuy"), 14, 160)
			-- The cab's glass, lights and grille.
			local ws = part(m, Vector3.new(0.2, 2.2, 6.6), t * CFrame.new(10.55, 5.6, 0), GLASS, Enum.Material.Glass)
			ws.Transparency = 0.3
			for _, e in { -1, 1 } do
				part(m, Vector3.new(0.2, 1.4, 1.6), t * CFrame.new(9.8, 5.4, e * 3.65), GLASS, Enum.Material.Glass)
				lamp(part(m, Vector3.new(0.3, 0.8, 1.2), t * CFrame.new(10.6, 3.2, e * 2.7), Color3.fromHex("#fff6d8")))
			end
			part(m, Vector3.new(0.2, 1.2, 3.6), t * CFrame.new(10.6, 3.2, 0), STEEL_DARK, Enum.Material.DiamondPlate)
			-- A string of bulbs along the awning, stools and a bin by the counter.
			for k2 = 0, 5 do
				lamp(part(m, Vector3.new(0.5, 0.5, 0.5), t * CFrame.new(-5.6 + k2 * 1.4, 9.4, -6.2), Color3.fromHex("#ffe9a8"), Enum.Material.SmoothPlastic, false, Enum.PartType.Ball))
			end
			for _, e in { -1, 1 } do
				post(m, 0.2, 2.6, t * CFrame.new(-2 + e * 2.2, 1.3, -7), STEEL_DARK, Enum.Material.Metal)
				disc(m, 1.4, 0.3, t * CFrame.new(-2 + e * 2.2, 2.7, -7) * CFrame.Angles(0, 0, math.pi / 2), trim)
			end
			post(m, 1.6, 2.6, t * CFrame.new(-9, 1.3, -6), Color3.fromHex("#2e7d32"))
			-- The cook in the hatch.
			local rng = Random.new(k * 31)
			local cook = personOf(rng, t * CFrame.new(-2, 2.2, -2.6), WHITE)
			cook.cap = trim
			cook.flag = nil
			standing(m, cook, "near", "stand")
		end)
		-- Its queue.
		local spots = {}
		local rng = Random.new(k * 97)
		for q = 0, 3 + k % 3 do
			local p = Vector3.new(TX - 10 - q * 2.2, TOP, tz + 2 + rng:NextNumber(-0.6, 0.6))
			table.insert(spots, CFrame.lookAt(p, Vector3.new(TX, TOP, tz + 2)))
		end
		crowdStanding(spots, 5300 + k, true)
	end

	-- ---- The teams' merch tents, along the plaza's far side ----
	for k = 1, 5 do
		local t = TEAMS[(k * 2 - 1) % #TEAMS + 1]
		local col, col2 = Color3.fromHex(t[2]), Color3.fromHex(t[3])
		local x = Z.x0 + 150 + (k - 1) * 34
		local z = Z.z1 - 16
		local cf = CFrame.lookAt(Vector3.new(x, TOP, z), Vector3.new(x, TOP, z - 10)) -- open toward -z
		add("mid", x, z, function(m)
			for _, c in { { -1, -1 }, { -1, 1 }, { 1, -1 }, { 1, 1 } } do
				post(m, 0.4, 9, cf * CFrame.new(c[1] * 6.5, 4.5, c[2] * 6.5), WHITE, Enum.Material.Metal)
			end
			-- The peaked roof: four sloping panels.
			for q = 0, 3 do
				local r = cf * CFrame.Angles(0, q * math.pi / 2, 0)
				local w = part(m, Vector3.new(14, 0.3, 7.6), r * CFrame.new(0, 10.4, 3.4) * CFrame.Angles(math.rad(22), 0, 0), if q % 2 == 0 then col else col2, Enum.Material.Fabric)
				local _ = w
			end
			local val = part(m, Vector3.new(13.6, 1.6, 0.2), cf * CFrame.new(0, 8.2, -6.8), col)
			words(val, t[1], col2, Enum.NormalId.Front, NAVY, family("Bangers"), 12, 300)
		end)
		add("near", x, z, function(m)
			-- The table and the kit on it: caps, folded shirts, a model car; a rail of shirts behind.
			part(m, Vector3.new(11, 0.4, 3), cf * CFrame.new(0, 3, -3.6), WHITE)
			part(m, Vector3.new(11, 2.8, 0.2), cf * CFrame.new(0, 1.5, -5.05), col)
			for q = -2, 2 do
				part(m, Vector3.new(1.4, 0.5, 1.4), cf * CFrame.new(q * 2, 3.45, -3.2), if q % 2 == 0 then col else col2)
				part(m, Vector3.new(1.2, 0.3, 0.8), cf * CFrame.new(q * 2, 3.35, -4.4), if q % 2 == 0 then col2 else col, Enum.Material.Fabric)
			end
			part(m, Vector3.new(10, 0.2, 0.2), cf * CFrame.new(0, 7, 3.5), CHROME, Enum.Material.Metal)
			for q = -4, 4 do
				part(m, Vector3.new(0.9, 2.4, 0.12), cf * CFrame.new(q * 1.1, 5.6, 3.5), if q % 2 == 0 then col else col2, Enum.Material.Fabric)
			end
			local flag = part(m, Vector3.new(0.12, 4, 2.6), cf * CFrame.new(7.4, 7, -6.5), col, Enum.Material.Fabric)
			local _ = flag
			post(m, 0.25, 10, cf * CFrame.new(7.4, 5, -7.9), STEEL, Enum.Material.Metal)
			-- The seller.
			local rng = Random.new(k * 53)
			local who = personOf(rng, cf * CFrame.new(1.5, 0, -1.2), col)
			who.cap = col2
			who.flag = nil
			standing(m, who, "near", "wave")
		end)
		local spots = {}
		local rng = Random.new(k * 41)
		for q = 0, 4 do
			local p = Vector3.new(x - 5 + q * 2.6 + rng:NextNumber(-0.4, 0.4), TOP, z - 12 - rng:NextNumber(0, 3))
			table.insert(spots, CFrame.lookAt(p, Vector3.new(x, TOP, z)))
		end
		crowdStanding(spots, 5400 + k, true)
	end

	-- ---- Picnic tables under umbrellas, in the plaza's middle ----
	local TABLES: { Vector3 } = {}
	local UMB = { "#e53935", "#1e88e5", "#fdd835", "#43a047", "#ff6d00", "#8e24aa" }
	local rngT = Random.new(606)
	for a = 0, 2 do
		for b = 0, 3 do
			local x = Z.x0 + 190 + a * 34 + rngT:NextNumber(-3, 3)
			local z = Z.z0 + 70 + b * 40 + rngT:NextNumber(-3, 3)
			local cf = CFrame.new(x, TOP, z) * CFrame.Angles(0, rngT:NextNumber(-0.3, 0.3), 0)
			table.insert(TABLES, Vector3.new(x, TOP, z))
			local uc = Color3.fromHex(UMB[(a * 4 + b) % #UMB + 1])
			add("mid", x, z, function(m)
				part(m, Vector3.new(8, 0.4, 3), cf * CFrame.new(0, 2.6, 0), WOOD, Enum.Material.WoodPlanks)
				for _, e in { -1, 1 } do
					part(m, Vector3.new(8, 0.35, 1.1), cf * CFrame.new(0, 1.5, e * 2.6), WOOD, Enum.Material.WoodPlanks)
					part(m, Vector3.new(0.4, 2.6, 5.6), cf * CFrame.new(e * 3.2, 1.3, 0), WOOD:Lerp(BLACK, 0.3), Enum.Material.Wood)
				end
				post(m, 0.25, 7.5, cf * CFrame.new(0, 3.75, 0), WHITE, Enum.Material.Metal)
				-- The umbrella: eight panels round a point.
				for q = 0, 7 do
					local r = cf * CFrame.Angles(0, q * math.pi / 4, 0)
					part(m, Vector3.new(3.4, 0.15, 4.4), r * CFrame.new(0, 7.2, 2.1) * CFrame.Angles(math.rad(16), 0, 0), if q % 2 == 0 then uc else WHITE, Enum.Material.Fabric)
				end
			end)
			-- Fans at it, sitting.
			local rng = Random.new(a * 10 + b)
			add("near", x, z, function(m)
				for _, e in { -1, 1 } do
					for q = -1, 1, 2 do
						if rng:NextNumber() < 0.6 then
							local who = personOf(rng, cf * CFrame.new(q * 2, 1.7, e * 2.6) * CFrame.Angles(0, if e > 0 then 0 else math.pi, 0))
							who.flag = nil
							standing(m, who, "near", "sit")
						end
					end
				end
				-- Food on the table.
				part(m, Vector3.new(1, 0.3, 1), cf * CFrame.new(-1, 2.95, 0.3), Color3.fromHex("#ffcc80"))
				post(m, 0.5, 0.9, cf * CFrame.new(1.4, 3.25, -0.4), Color3.fromHex("#e53935"))
			end)
		end
	end

	-- ---- Festoon lights over the plaza: poles round it, strings across, sagging ----
	local poles = {}
	for k = 0, 5 do
		table.insert(poles, Vector3.new(Z.x0 + 170, TOP, Z.z0 + 40 + k * 60))
		table.insert(poles, Vector3.new(Z.x0 + 290, TOP, Z.z0 + 40 + k * 60))
	end
	for i2, p in poles do
		add("mid", p.X, p.Z, function(m)
			post(m, 0.5, 16, CFrame.new(p.X, TOP + 8, p.Z), STEEL_DARK, Enum.Material.Metal, true)
			part(m, Vector3.new(1.4, 0.6, 1.4), CFrame.new(p.X, TOP + 0.3, p.Z), CONCRETE, Enum.Material.Concrete, true)
		end)
		-- (Strings: across to the pole opposite, and along to the next one on the same side.)
		local links = {}
		if i2 % 2 == 1 then
			table.insert(links, poles[i2 + 1])
		end
		if poles[i2 + 2] then
			table.insert(links, poles[i2 + 2])
		end
		if i2 % 2 == 1 and poles[i2 + 3] then
			table.insert(links, poles[i2 + 3])
		end
		for _, q in links do
			local a, b = p + Vector3.new(0, 15.6, 0), q + Vector3.new(0, 15.6, 0)
			local mid = (a + b) / 2
			add("near", mid.X, mid.Z, function(m)
				local len = (b - a).Magnitude
				local n = math.max(4, math.floor(len / 7))
				local sag = len * 0.05
				local prev = a
				for k = 1, n do
					local t = k / n
					local pt = a:Lerp(b, t) - Vector3.new(0, 4 * sag * t * (1 - t), 0)
					part(m, Vector3.new(0.12, 0.12, (pt - prev).Magnitude), CFrame.lookAt((prev + pt) / 2, pt), BLACK)
					if k < n then
						lamp(part(m, Vector3.new(0.6, 0.6, 0.6), CFrame.new(pt - Vector3.new(0, 0.4, 0)), if k % 3 == 0 then Color3.fromHex("#ff8a80") elseif k % 3 == 1 then Color3.fromHex("#fff1c2") else Color3.fromHex("#80d8ff"), Enum.Material.SmoothPlastic, false, Enum.PartType.Ball))
					end
					prev = pt
				end
			end)
		end
	end

	-- ---- Fans milling about the plaza ----
	do
		local rng = Random.new(909)
		local spots = {}
		for _ = 1, 130 do
			local p = Vector3.new(rng:NextNumber(Z.x0 + 140, Z.x1 - 40), TOP, rng:NextNumber(Z.z0 + 30, Z.z1 - 40))
			local clear = (p - C).Magnitude > 40
			for _, q in TABLES do
				if (p - q).Magnitude < 7 then
					clear = false
				end
			end
			for _, q in poles do
				if (p - q).Magnitude < 2 then
					clear = false
				end
			end
			if clear then
				local look = p + Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1))
				table.insert(spots, CFrame.lookAt(p, look))
			end
		end
		crowdStanding(spots, 5500, true)
	end

	-- ---- The car parks ----
	local pool = parkPool()
	local LINE = Color3.fromHex("#f2f2ee")
	for pi, P in R.PARKS do
		local rng = Random.new(700 + pi)
		local w, d = P.x1 - P.x0, P.z1 - P.z0
		local cx = (P.x0 + P.x1) / 2
		local pieces = math.ceil(d / 120)
		for q = 0, pieces - 1 do
			local z0, z1 = P.z0 + d * q / pieces, P.z0 + d * (q + 1) / pieces
			add("base", cx, (z0 + z1) / 2, function(m)
				part(m, Vector3.new(w, 0.3, z1 - z0), CFrame.new(cx, TOP - 0.05, (z0 + z1) / 2), PIT_ASPHALT, Enum.Material.Asphalt, true)
			end)
		end
		-- Double rows of bays (back to back, 14 deep, 8 wide) running along z, a lane between.
		local x = P.x0 + 4
		while x + 28 <= P.x1 do
			for side = 0, 1 do
				local bx = x + side * 14 + 7 -- the bay's middle
				local facing = if side == 0 then -1 else 1 -- noses to the lane
				-- The row's white lines, at once.
				local za, zb = P.z0 + 8, P.z1 - 4
				add("near", bx, (za + zb) / 2, function(m)
					local z = za
					while z <= zb do
						part(m, Vector3.new(14, 0.1, 0.35), CFrame.new(bx, TOP + 0.17, z), LINE)
						z += 8
					end
				end)
				local z = za
				while z + 8 <= zb do
					local bz = z + 4
					if rng:NextNumber() < 0.24 and #pool > 0 then
						local def = pool[rng:NextInteger(1, #pool)]
						local colour = def.colors[rng:NextInteger(1, #def.colors)]
						-- (The game's cars face +Z: noses to the lane.)
						local turn = if facing < 0 then -math.pi / 2 else math.pi / 2
						local jitter = rng:NextNumber(-0.06, 0.06)
						add("near", bx, bz, function(m)
							local cm = Builder.build(def.id)
							if not cm then
								return
							end
							if Builder.boxed(cm) then
								cm:Destroy()
								return
							end
							Paint.apply(cm, Paint.jobOf({ color = colour }))
							if math.abs(cm:GetScale() - CAR_SCALE) > 1e-3 then
								cm:ScaleTo(CAR_SCALE)
							end
							-- Solid, as the city's kerbside cars are: hit, it's shoved and stays where it
							-- stops (client/Crashes).
							for _, dd in cm:GetDescendants() do
								if dd:IsA("BasePart") then
									dd.Anchored = true
									dd.CanTouch = false
									dd.CanCollide = true
									dd.CanQuery = true
									dd.CastShadow = false
								end
							end
							cm:PivotTo(CFrame.new(bx, TOP, bz) * CFrame.Angles(0, turn + jitter, 0))
							cm:SetAttribute("Parked", true)
							cm.Parent = m
						end, { def.id })
					end
					z += 8
				end
			end
			-- Lamp posts down the lane past this double row.
			local lx = x + 28 + 8
			if lx < P.x1 - 6 then
				local z = P.z0 + 30
				while z < P.z1 - 10 do
					local lz = z
					add("mid", lx, lz, function(m)
						post(m, 0.6, 22, CFrame.new(lx, TOP + 11, lz), STEEL_DARK, Enum.Material.Metal, true)
						part(m, Vector3.new(1.6, 1, 1.6), CFrame.new(lx, TOP + 0.5, lz), CONCRETE, Enum.Material.Concrete, true)
						for _, e in { -1, 1 } do
							part(m, Vector3.new(4.4, 0.35, 0.35), CFrame.new(lx + e * 2.2, TOP + 21.6, lz), STEEL_DARK, Enum.Material.Metal)
							part(m, Vector3.new(2.2, 0.5, 1.2), CFrame.new(lx + e * 4.3, TOP + 21.3, lz), STEEL_DARK, Enum.Material.Metal)
							lamp(part(m, Vector3.new(1.8, 0.2, 0.9), CFrame.new(lx + e * 4.3, TOP + 21, lz), Color3.fromHex("#fff6d8")))
						end
					end)
					z += 60
				end
			end
			x += 28 + 16
		end
		-- The park's sign at its lane end.
		add("mid", cx, P.z0 + 3, function(m)
			post(m, 0.4, 10, CFrame.new(cx - 5, TOP + 5, P.z0 + 3), STEEL, Enum.Material.Metal, true)
			post(m, 0.4, 10, CFrame.new(cx + 5, TOP + 5, P.z0 + 3), STEEL, Enum.Material.Metal, true)
			local sign = part(m, Vector3.new(12, 3.6, 0.3), CFrame.new(cx, TOP + 9, P.z0 + 3), Color3.fromHex("#1565c0"))
			for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
				words(sign, `🅿️ FAN PARKING {string.char(64 + pi)}`, WHITE, face, nil, family("LuckiestGuy"), 14, 400)
			end
		end)
	end
end

-- Turns the big wheels (a full turn in about 90 s), keeping their cabins level.
local function spinWheels(t: number, list: { BasePart }, cfs: { CFrame })
	local a = t * (math.pi * 2 / 90)
	local k = 1
	while k <= #WHEELS do
		local w = WHEELS[k]
		if not w.hub.Parent then
			table.remove(WHEELS, k)
			continue
		end
		k += 1
		if not w.rel then
			-- (First time: what each turning part is, relative to the hub, as built.)
			w.base = w.hub.CFrame
			local rel = {}
			for i, p in w.spin do
				rel[i] = w.hub.CFrame:ToObjectSpace(p.CFrame)
			end
			w.rel = rel
			for _, c in w.cabins do
				local pin = w.hub.CFrame * c.pin
				for i, p in c.parts do
					c.off[i] = CFrame.new(pin):ToObjectSpace(p.CFrame)
				end
			end
		end
		local base = w.base :: CFrame
		-- (The axle is the hub cylinder's length: its X.)
		local turn = base * CFrame.Angles(a, 0, 0)
		local rel = w.rel :: { CFrame }
		for i, p in w.spin do
			table.insert(list, p)
			table.insert(cfs, turn * rel[i])
		end
		for _, c in w.cabins do
			local pin = turn * c.pin
			local at = CFrame.new(pin)
			for i, p in c.parts do
				table.insert(list, p)
				table.insert(cfs, at * c.off[i])
			end
		end
	end
end

-- Trees inside the arena: along the wall and in the infield's corners, off the track's run-off,
-- the stands, the paddock and the buildings (real models, by distance).
local function trees()
	local I = R.INSIDE
	local rng = Random.new(4242)
	local spacing = 40
	local x = I.x0 + 16
	while x < I.x1 - 10 do
		local z = I.z0 + 16
		while z < I.z1 - 10 do
			local px, pz = x + rng:NextNumber(-12, 12), z + rng:NextNumber(-12, 12)
			local d = R.nearest(px, pz)
			local ok = d > R.BARRIER + 24 and R.inArena(px, pz, 14) and R.material(px, pz) == "Grass"
			if ok then
				for _, b in R.AREAS do
					if R.boxDistance(px, pz, b) < 22 then
						ok = false
					end
				end
				local P = R.PADDOCK
				if px > P.x0 - 24 and px < R.PIT.x1 + 10 and pz > P.z0 - 24 and pz < R.PIT.z1 + 30 then
					ok = false
				end
				if math.abs(px - R.GATE.x) < 40 and pz < 4900 then
					ok = false
				end
				if px > R.GRANDSTAND.x0 - 20 then
					ok = false
				end
			end
			if ok and rng:NextNumber() < 0.55 then
				local pine = rng:NextNumber() < 0.45
				local scale = rng:NextNumber(3.4, 5.2)
				local turn = rng:NextNumber(0, math.pi * 2)
				local tx, tz = px, pz
				add("mid", tx, tz, function(m)
					local tm = TrialScenery.kit.plant(m, if pine then "pine@1" else "tree@1", Vector3.new(tx, GROUND, tz), turn, scale)
					-- (The web tree's flat ground disc, a white snow circle in winter, sat on the
					-- turf like a sticker: dropped, as the city's trees do.)
					if tm then
						local foot = tm:GetPivot()
						for _, d in tm:GetDescendants() do
							if d:IsA("Part") and d.Shape == Enum.PartType.Cylinder and d.Size.X < 0.3 * scale and math.abs(foot:PointToObjectSpace(d.CFrame.Position).Y) < scale then
								d:Destroy()
							end
						end
					end
				end, { "tree@1", "pine@1" })
			end
			z += spacing
		end
		x += spacing
	end
end

-- ---------------------------------------------------------------------------------------------

local planned = false
local function plan()
	if planned then
		return
	end
	planned = true
	trackSurface()
	gridSlots()
	pitLane()
	garages()
	grandstand()
	stands()
	roundTheLap()
	bridge()
	stadium()
	paddock()
	fanZone()
	trees()
end
Raceway.plan = plan
Raceway.cells = cells

-- The night: lamps glow from dusk to dawn.
local function night(): boolean
	local t = Lighting.ClockTime
	return t < 6.6 or t > 17.8
end

local function needsMet(list: { string }?): boolean
	if not list then
		return true
	end
	for _, n in list do
		if not Builder.complete(n) then
			return false
		end
	end
	return true
end

-- ---- The crowd, moving -------------------------------------------------------------------------

local Players = game:GetService("Players")

-- Where the cars are (every player's character, in track space): the fans by them get up.
local function carsNow(): { Vector2 }
	local out = {}
	for _, pl in Players:GetPlayers() do
		local c = pl.Character
		local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			local x, z = R.toLocal(root.Position.X, root.Position.Z)
			table.insert(out, Vector2.new(x, z))
		end
	end
	return out
end

-- A fan's figure: seated at their seat, or on their feet in front of it.
local function fanBase(p: Person, up: boolean, stand: boolean?, human: boolean?): CFrame
	local turned = p.cf * CFrame.Angles(0, math.pi, 0)
	if stand then
		return PLACE * turned
	end
	if up then
		return PLACE * turned * CFrame.new(0, -0.9, 1.9)
	end
	return PLACE * turned * onSeat(human)
end

local STYLES = { "cheer", "fist", "wave", "clap", "cheer", "fist" }
-- Out in the fan zone (queues, tents, strolling): mostly at ease.
local CALM = { "stand", "phone", "stand", "clap", "point", "stand", "wave" }

-- Moves the live fans on to time `t`: `eye` the camera (small features only near it).
-- Fans further than HEAD_NEAR from the camera keep their heads still (looking their own way):
-- a turning head is too small to see from there, and a still one isn't moved at all.
local HEAD_NEAR = 80
local HEAD_RATE = 5
local HALF_NEAR = 60
local beat = 0
local function animateCrowd(t: number, dt: number, eye: Vector3?, cars: { Vector2 }, list: { BasePart }, cfs: { CFrame })
	local ex, ez
	if eye then
		ex, ez = R.toLocal(eye.X, eye.Z)
	end
	beat += 1
	for si, seg in SEGMENTS do
		if seg.state ~= "live" or not seg.figs then
			continue
		end
		local d2 = if ex then (seg.x - ex) ^ 2 + (seg.z - ez) ^ 2 else 0
		local farHead = d2 > HEAD_NEAR * HEAD_NEAR
		-- (Runs past HALF_NEAR move every other time, half on each beat: 15 times a second.)
		if d2 > HALF_NEAR * HALF_NEAR and (beat + si) % 2 == 0 then
			continue
		end
		-- How worked up this run is: a car near, and the stands always clap a bit.
		local best = math.huge
		for _, c in cars do
			best = math.min(best, (c - Vector2.new(seg.x, seg.z)).Magnitude)
		end
		local want = if seg.stand then 1 else 0.22 + 0.78 * math.clamp(1 - (best - 40) / 170, 0, 1)
		seg.excite += (want - seg.excite) * math.min(1, dt * 1.2)
		local e = seg.excite
		for i, fig in seg.figs :: { any } do
			local p = seg.fans[i]
			local pos = p.cf.Position
			local k = pos.X * 0.37 + pos.Z * 0.61
			local thr = 0.3 + ((i * 37 + math.floor(k)) % 60) / 100
			-- The wave: a band of fans on their feet, arms up, sweeping along the stands.
			local wave = math.sin(t * 0.8 - (pos.X + pos.Z) / 26) > 0.94 and math.sin(t * 0.05) > -0.2
			local up = seg.stand == true or wave or e > thr
			local kind
			if seg.calm then
				kind = CALM[(i + math.floor(k)) % #CALM + 1]
			elseif wave then
				kind = "cheer"
			elseif up then
				kind = STYLES[(i + math.floor(k)) % #STYLES + 1]
			else
				kind = if e > 0.18 and (i + math.floor(k)) % 3 ~= 0 then "sitclap" else "sit"
			end
			-- (A head turns slowly, so it's moved HEAD_RATE times a second, each fan on its own beat:
			-- most frames a seated fan's head stays put and isn't moved at all.)
			local headT = if farHead then 0 else math.floor((t + (i % 7) / 7 / HEAD_RATE) * HEAD_RATE) / HEAD_RATE
			local bones = TownLife.pose(fig, fanBase(p, up, seg.stand, fig.human), poseOf(kind, t, k, headT), eye, list, cfs)
			local fl = seg.flags and (seg.flags :: any)[i]
			if fl then
				local a, b = flagAt(bones)
				local show = kind == "wave" or kind == "fist" or kind == "sit" or kind == "sitclap"
				table.insert(list, fl[1])
				table.insert(cfs, if show then a else CFrame.new(0, -10000, 0))
				table.insert(list, fl[2])
				table.insert(cfs, if show then b else CFrame.new(0, -10000, 0))
			end
		end
	end
end

-- Sorts each run of fans into how it's drawn from (ex, ez) (track space) and builds what's
-- changed: live townspeople for the nearest, plain fans further off, nothing past NEAR.
-- `fast`: the camera is going by at race speed (a lap, the Grand Prix): fewer moving fans and no
-- held-pose townspeople, since a run is only in reach for a second or two (race lag, 2026-12-15).
-- Each step first takes detail away (furthest first), then adds it (nearest first), each with a
-- budget; a live run that can't be swapped yet is held in its pose, so no more than the cap ever
-- move (they used to pile up past the cap on a lap: 49 runs, 16k parts moving 30 times a second).
local RANK = { none = 0, near = 1, fine = 2, still = 2.5, live = 3 }
local DOWN_BUDGET, UP_BUDGET = 6, 6 -- a step's work: plain runs cost 1, townspeople 3
local LIVE_FAST, LIVE_FAST_PHONE = 8, 4
local function stepCrowd(folder: Instance, ex: number, ez: number, scale: number, phone: boolean, all: boolean?, high: boolean, fast: boolean?, queue: any?)
	local order = {}
	for _, seg in SEGMENTS do
		local d = math.sqrt((seg.x - ex) ^ 2 + (seg.z - ez) ^ 2)
		table.insert(order, { seg = seg, d = d })
	end
	table.sort(order, function(a, b)
		return a.d < b.d
	end)
	-- (tools/emulate may set Raceway.previewCap to see the held poses past the moving ones.)
	local cap = if all then ((Raceway :: any).previewCap or math.huge)
		elseif fast then (if phone then LIVE_FAST_PHONE else LIVE_FAST)
		elseif phone then LIVE_MAX_PHONE
		else LIVE_MAX
	local live = 0
	for _, o in order do
		local seg, d = o.seg, o.d
		local want = "none"
		if not high then
			if d < LIVE * scale and live < cap then
				want = "live"
				live += 1
			elseif d < LIVE * scale and not phone and not fast then
				-- (Past the moving ones but as near: townspeople too, holding a pose.)
				want = "still"
			elseif d < FINE * scale then
				want = "fine"
			elseif d < NEAR * scale then
				want = "near"
			end
		end
		-- (Keep what's there a little past its reach, so the edge doesn't flicker.)
		if seg.state == "near" and want == "none" and d < NEAR * scale * KEEP then
			want = "near"
		end
		o.want = want
		seg.want = want
	end

	local function retire(m: Instance)
		if queue then
			queue.retire(m, all)
		else
			m:Destroy()
		end
	end
	local function cancel(seg: Segment)
		if seg.job then
			seg.job.gone = true
			seg.job = nil
		end
	end
	local function clear(seg: Segment)
		cancel(seg)
		if seg.model then
			retire(seg.model)
			seg.model = nil
		end
		seg.figs = nil
		seg.flags = nil
	end
	-- Townspeople for a run (live: moving; still: holding a pose), a few at a time in the
	-- raceway's build queue; what the run showed before stays until they're all in.
	local function buildRun(seg: Segment, want: string)
		if seg.job and seg.job.want == want then
			return
		end
		cancel(seg)
		local figs, flags = {}, {}
		local fns = {}
		for i0 = 1, #seg.fans, 3 do
			table.insert(fns, function(m: Instance)
				for i = i0, math.min(#seg.fans, i0 + 2) do
					local p = seg.fans[i]
					local pos = p.cf.Position
					local id = `fan{math.floor(pos.X * 7)}:{math.floor(pos.Z * 13)}`
					-- Most wear a colour of the stands' teams; the rest come as they are.
					local dressed = (i + math.floor(pos.X)) % 5 < 3
					local fig = TownLife.figure(townsperson(id, p, dressed), m)
					-- (Each pose moves only the pieces whose bone moved: TownLife.pose.)
					fig.still = true
					figs[i] = fig
					if want == "live" and p.flag then
						flags[i] = {
							part(m, FLAG_POLE, CFrame.new(0, -10000, 0), STEEL_DARK),
							part(m, FLAG_CLOTH, CFrame.new(0, -10000, 0), p.flag),
						}
					end
					-- (Held where they stand, or tucked away until the first move puts them in place.)
					local k = pos.X * 0.37 + pos.Z * 0.61
					local up = seg.stand == true
					local kind = if seg.calm then CALM[(i + math.floor(k)) % #CALM + 1] elseif up then STYLES[(i + math.floor(k)) % #STYLES + 1] else (if i % 3 == 0 then "sitclap" else "sit")
					placeFigure(fig, fanBase(p, up, seg.stand, fig.human), poseOf(kind, 1.3, k))
				end
			end)
		end
		local function done(owner: Model)
			seg.job = nil
			if seg.model then
				retire(seg.model)
			end
			seg.model = owner
			seg.figs = figs
			seg.flags = flags
			-- (It may have been asked to hold still, or move, while it was being built.)
			seg.state = if seg.want == "still" or seg.want == "live" then seg.want else want
			seg.excite = if seg.stand then 1 else 0.3
		end
		if queue then
			seg.job = queue.add(fns, done, 0, all)
			if seg.job then
				seg.job.want = want
			end
		else
			local m = Instance.new("Model")
			m.Name = "Fans"
			for _, fn in fns do
				fn(m)
			end
			m.Parent = folder
			done(m)
		end
	end
	local function build(seg: Segment, want: string)
		if want == "live" or want == "still" then
			buildRun(seg, want)
			return
		end
		clear(seg)
		seg.state = want
		if want == "none" then
			return
		end
		local m = Instance.new("Model")
		m.Name = "Fans"
		for _, p in seg.fans do
			if seg.stand then
				local head = plainStanding(m, p, 0)
				if want == "fine" then
					faceOn(head, p)
					upperFine(m, p, p.cf * CFrame.new(0, 3.77, 0))
				end
			else
				local head = seatedNear(m, p)
				if want == "fine" then
					faceOn(head, p)
					lap(m, p)
					upperFine(m, p, p.cf * CFrame.new(0, 2.38, -0.05))
				end
			end
		end
		for _, x in m:GetDescendants() do
			if x:IsA("BasePart") then
				x.CFrame = PLACE * x.CFrame
			end
		end
		m.Parent = folder
		seg.model = m
	end
	local function cost(want: string): number
		return if want == "live" or want == "still" then 3 elseif want == "none" then 0 else 1
	end

	-- (Townspeople still being built for a run that now wants its plain fans again: stop.)
	for _, o in order do
		local seg = o.seg
		if seg.job and o.want ~= "live" and o.want ~= "still" and o.want == seg.state then
			cancel(seg)
		end
	end
	-- Less detail, furthest first.
	local down = if all then math.huge else DOWN_BUDGET
	for i = #order, 1, -1 do
		local o = order[i]
		local seg, want = o.seg, o.want
		if all or want == seg.state or RANK[want] > RANK[seg.state] then
			continue
		end
		if seg.state == "live" and want == "still" and seg.figs then
			-- (Same townspeople, just holding where they are.)
			seg.state = "still"
			continue
		end
		local c = cost(want)
		if c > down then
			-- (No time to swap it this step: a live run stops moving until it can be.)
			if seg.state == "live" then
				seg.state = "still"
			end
			continue
		end
		down -= c
		build(seg, want)
	end
	-- More detail, nearest first.
	local up = if all then math.huge elseif fast then 3 else UP_BUDGET
	for _, o in order do
		local seg, want = o.seg, o.want
		if want == seg.state or RANK[want] < RANK[seg.state] then
			continue
		end
		if want == "live" and seg.state == "still" and seg.figs then
			-- (Held townspeople start moving again: nothing to build.)
			seg.state = "live"
			continue
		end
		if seg.job and (want == "live" or want == "still") then
			-- (Already on their way.)
			continue
		end
		local c = cost(want)
		if c > up then
			continue
		end
		up -= c
		build(seg, want)
	end
end

-- Starts drawing near the camera. Returns the step (for tools/emulate): (eye, all?) -> (); all
-- builds every cell in reach at once and keeps what it built (so several eyes fill a whole
-- picture). eye is in the world.
function Raceway.attach(): (eye: Vector3, all: boolean?, dt: number?, ahead: Vector3?) -> ()
	plan()
	local folder = Instance.new("Folder")
	folder.Name = "Raceway"
	folder.Parent = workspace
	floor(folder)
	local fans = Instance.new("Folder")
	fans.Name = "Crowd"
	fans.Parent = folder
	local built: { [string]: Model } = {}
	local folks: { [string]: { band: Model?, owner: Model, d: number, specs: { any }?, folk: Model?, ready: boolean? } } = {}
	-- Cells being built, and cells being taken down, a little each frame (pump), so a lap at race
	-- speed never builds a whole stand in one frame (race lag, 2026-12-15).
	local jobs: { any } = {}
	local jobOf: { [string]: any } = {} -- a cell's job while it's being built, by its key
	local dying: { Instance } = {}
	local goingList: { [Instance]: { at: number, kids: { Instance } } } = {}
	-- Does some of `job` (a cell's model: its pieces in track space into `m`, then into the city,
	-- then over into `owner` in the workspace); `left` units of work. Returns true once done.
	local function work(job: any, left: number): (boolean, number)
		local m: Model = job.m
		while left > 0 do
			if job.phase == "build" then
				local fn = job.fns[job.i]
				if not fn then
					-- (Jobs that place their own pieces, the crowd's, skip the move into the city.)
					job.phase = if job.placed then "move" else "place"
					job.list = if job.placed then m:GetChildren() else m:GetDescendants()
					job.j = 1
					if job.into then
						-- (A run of fans goes into the world a couple of people a unit, not all at once.)
						job.owner.Parent = job.into
					end
					continue
				end
				fn(m)
				job.i += 1
				left -= 1
			elseif job.phase == "place" then
				local list = job.list
				local last = math.min(#list, job.j + 199)
				for j = job.j, last do
					local p = list[j]
					if p:IsA("BasePart") then
						p.CFrame = PLACE * p.CFrame
					end
				end
				job.j = last + 1
				left -= 1
				if job.j > #list then
					job.phase = "move"
					job.list = m:GetChildren()
					job.j = 1
				end
			else
				local list = job.list
				local last = math.min(#list, job.j + (if job.into then 1 else 99))
				for j = job.j, last do
					list[j].Parent = job.owner
				end
				job.j = last + 1
				left -= 1
				if job.j > #list then
					local owner: Model = job.owner
					owner:SetAttribute("Building", nil)
					if job.hidden then
						-- (Put in the world only now it's whole, with a short dissolve: client/FadeIn;
						-- a run of fans just appears in place of the plainer one it replaces.)
						if not job.into then
							owner.Parent = folder
							FadeIn.show(owner)
						end
					end
					if job.done then
						m:Destroy()
						job.done(owner)
						return true, left
					end
					local band = owner:FindFirstChild("Band")
					local specs = FOLK[m]
					FOLK[m] = nil
					m:Destroy()
					if (band and band:IsA("Model")) or specs then
						folks[job.k] = { band = band :: Model?, owner = owner, d = job.d, specs = specs }
					end
					return true, left
				end
			end
		end
		return false, left
	end
	-- Spends up to `limit` seconds on the queued cells (from RunService.Heartbeat).
	local function pump(limit: number)
		local t0 = os.clock()
		local turn = false
		while os.clock() - t0 < limit do
			-- (Building and taking down take turns: what's coming in shows soon, and what's
			-- gone doesn't pile up.)
			turn = not turn
			local going = dying[1]
			if going and (turn or #jobs == 0) then
				local list = goingList[going]
				if not list then
					list = { at = 1, kids = going:GetChildren() }
					goingList[going] = list
				end
				local last = math.min(#list.kids, list.at + 59)
				for i = list.at, last do
					list.kids[i]:Destroy()
				end
				list.at = last + 1
				if list.at > #list.kids then
					going:Destroy()
					goingList[going] = nil
					table.remove(dying, 1)
				end
				continue
			end
			local job = jobs[1]
			if not job then
				if #dying == 0 then
					return
				end
				continue
			end
			if job.gone or (not job.hidden and not job.owner.Parent) then
				-- (Taken away before it was finished.)
				FOLK[job.m] = nil
				job.m:Destroy()
				if job.into then
					-- (A run of fans goes into the world as it's moved in: take it out too.)
					job.owner:Destroy()
				end
				table.remove(jobs, 1)
				if jobOf[job.k] == job then
					jobOf[job.k] = nil
				end
				continue
			end
			local done = work(job, 1)
			if done then
				table.remove(jobs, 1)
				if jobOf[job.k] == job then
					jobOf[job.k] = nil
				end
			end
		end
	end
	Raceway._pump = pump
	-- The crowd's runs of townspeople are built here too, a few people a unit (stepCrowd): a
	-- whole run of a dozen is ~600 parts, a hitch in one frame. Old runs are taken down here too.
	local crowdQueue = {
		add = function(fns: { (Instance) -> () }, done: (Model) -> (), d: number, now: boolean?): any
			local owner = Instance.new("Model")
			owner.Name = "Fans"
			local job = { k = "crowd", owner = owner, m = Instance.new("Model"), fns = fns, i = 1, phase = "build", d = d, hidden = true, into = fans, placed = true, done = done }
			if now then
				work(job, math.huge)
			else
				table.insert(jobs, job)
			end
			return job
		end,
		retire = function(m: Instance, now: boolean?)
			if now then
				m:Destroy()
			else
				m.Name = "Going"
				m.Parent = nil
				table.insert(dying, m)
			end
		end,
	}
	Raceway._backlog = function(): number
		return #jobs + #dying, #jobs, #dying
	end
	-- How fast the camera goes (studs a second, eased): a lap at race speed draws less crowd.
	local lastEye: Vector3? = nil
	local speed = 0
	local fast = false
	Raceway._still = function(): boolean
		return speed < STILL
	end
	return function(eye: Vector3, all: boolean?, dt: number?, ahead: Vector3?)
		if dt and dt > 0 and lastEye then
			local v = Vector3.new(eye.X - lastEye.X, 0, eye.Z - lastEye.Z).Magnitude / dt
			speed += (math.min(v, 400) - speed) * 0.6
		end
		lastEye = eye
		-- (A little lower to drop back, so slowing for a corner doesn't swap the crowd.)
		fast = if fast then speed > FAST * 0.65 else speed > FAST
		-- Phones and low graphics settings (client/Detail): each tier closer in (the stadium's
		-- bulk, the far tier, still from anywhere).
		local low = Detail.low()
		local baseScale = if low then LOW.base else 1
		-- (The people's reaches: fewer live crowds and closer on phones.)
		local phone = low
		local scale = if low then LOW.fine else 1
		-- (In track space.)
		local ex, ez = R.toLocal(eye.X, eye.Z)
		local up = eye.Y - R.LIFT
		local high = up > TOP_Y
		-- (Where the camera will be LEAD seconds on, in track space: a cell counts as near as the
		-- nearer of now and then.)
		local ax, az = ex, ez
		if ahead then
			ax, az = R.toLocal(ahead.X, ahead.Z)
		end
		-- Cells to build, gathered first and then started nearest first (a table's own order
		-- built the far side of the stadium before the stand next to the player).
		local toBuild: { { c: any, slot: string, k: string, fns: { any }, d: number } } = {}
		for key, c in cells do
			-- (Seen from high up, half the height counts as distance too: client/Detail.distance.)
			local flat = math.min(math.sqrt((c.x - ex) ^ 2 + (c.z - ez) ^ 2), math.sqrt((c.x - ax) ^ 2 + (c.z - az) ^ 2))
			local d = math.max(flat, math.abs(up) * 0.5)
			for slot, fns in c.tiers do
				if #fns == 0 then
					continue
				end
				local tier = c.of[slot] or slot
				local k = key .. "/" .. slot
				local reach = REACH[tier] * (if low then LOW[tier] else 1)
				local have = built[k]
				if have then
					if not all and ((high and tier ~= "far") or d > reach * KEEP or (tier == "far" and d < BASE * baseScale * 0.9)) then
						built[k] = nil
						local f = folks[k]
						if f and f.band and f.band.Parent ~= have then
							f.band:Destroy()
						end
						folks[k] = nil
						if jobOf[k] then
							jobOf[k].gone = true
						end
						jobOf[k] = nil
						if not have:GetAttribute("Building") then
							-- (Dissolved away, then taken down a few pieces a frame: a whole stand at
							-- once is a hitch.)
							have.Name = "Going"
							local going = have
							FadeIn.hide(going, nil, function()
								table.insert(dying, going)
							end)
						else
							have:Destroy()
						end
					elseif jobOf[k] then
						-- (Still being built: how near it is now, for the order below.)
						jobOf[k].d = d
					end
				elseif (not high or tier == "far") and d < reach and (tier ~= "far" or d > BASE * baseScale) and needsMet(c.needs[slot]) then
					table.insert(toBuild, { c = c, slot = slot, k = k, fns = fns, d = d })
				end
				if folks[k] then
					folks[k].d = d
				end
			end
		end
		table.sort(toBuild, function(a, b)
			return a.d < b.d
		end)
		for i, w in toBuild do
			if not all and i > PER_STEP then
				break
			end
			local owner = Instance.new("Model")
			owner.Name = w.k
			built[w.k] = owner
			-- (Kept out of the world until it's whole: hidden.)
			local job = { k = w.k, owner = owner, m = Instance.new("Model"), fns = w.fns, i = 1, phase = "build", d = w.d, hidden = true }
			if all then
				work(job, math.huge)
			else
				-- (Built over the next frames, a piece at a time: pump.)
				owner:SetAttribute("Building", true)
				table.insert(jobs, job)
				jobOf[w.k] = job
			end
		end
		-- The queue nearest first too (the one under way keeps going: it's partly built).
		if #jobs > 2 then
			local first = table.remove(jobs, 1)
			table.sort(jobs, function(a, b)
				return a.d < b.d
			end)
			table.insert(jobs, 1, first)
		end
		-- A cell's people: townspeople within FINE (a couple of cells' worth a step), the plain
		-- far-off ones (its Band) otherwise.
		local folkBudget = if all then math.huge else 2
		for k, f in folks do
			if not f.owner.Parent then
				if f.band then
					f.band:Destroy()
				end
				folks[k] = nil
				continue
			end
			local close = all or f.d < FINE * scale
			-- (At race speed the plain ones stay: a cell's townspeople are only near for a moment.)
			if close and not f.folk and f.specs and folkBudget > 0 and not fast then
				folkBudget -= 1
				local fm = Instance.new("Model")
				fm.Name = "Folk"
				fm.Parent = f.owner
				f.folk = fm
				-- (Built a few people at a time, in pump; the plain ones show until they're all in.)
				local specs = f.specs :: { any }
				local fns = {}
				for i = 1, #specs, 4 do
					table.insert(fns, function(into: Instance)
						buildFolk(into, table.move(specs, i, math.min(#specs, i + 3), 1, {}))
					end)
				end
				local job = { k = k, owner = fm, m = Instance.new("Model"), fns = fns, i = 1, phase = "build", d = f.d }
				job.done = function()
					f.ready = true
				end
				if all then
					work(job, math.huge)
				else
					fm:SetAttribute("Building", true)
					table.insert(jobs, job)
				end
			elseif f.folk and not all and f.d > FINE * scale * KEEP then
				local fm = f.folk :: Model
				f.folk = nil
				f.ready = nil
				if fm:GetAttribute("Building") then
					fm:Destroy()
				else
					fm.Name = "Going"
					table.insert(dying, fm)
				end
			end
			if f.band then
				local want = if f.folk and f.ready then nil else f.owner
				if f.band.Parent ~= want then
					f.band.Parent = want
				end
			end
		end
		stepCrowd(fans, ex, ez, scale, phone == true, all, high, fast, crowdQueue)
		if all then
			local list: { BasePart } = {}
			local cfs: { CFrame } = {}
			animateCrowd(3.1, 10, nil, {}, list, cfs)
			workspace:BulkMoveTo(list, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		end
		-- Lamps on at night (only those still here).
		local on = night()
		local keep = {}
		for _, l in lamps do
			if l.Parent then
				table.insert(keep, l)
				local want = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
				if l.Material ~= want and l.Color ~= Color3.fromHex("#2a7fff") then
					l.Material = want
				end
			end
		end
		lamps = keep
	end
end

function Raceway.start()
	task.spawn(function()
		local step = Raceway.attach()
		local pump = (Raceway :: any)._pump
		local backlog = (Raceway :: any)._backlog
		local still = (Raceway :: any)._still
		local wait, since = 0, 0
		local lastFocus: Vector3? = nil
		local pace = Vector3.zero
		RunService.Heartbeat:Connect(function(dt: number)
			-- (Queued cells: about 2 ms a frame, more while the camera's still and cells wait.)
			local limit = Raceway.PUMP_SECONDS
			if still() and backlog() > 0 then
				limit = if Detail.low() then PUMP_STILL_LOW else PUMP_STILL
			end
			pump(limit)
			wait -= dt
			since += dt
			if wait > 0 then
				return
			end
			wait = STEP_EVERY
			local cam = workspace.CurrentCamera
			if cam then
				-- The look-ahead follows the camera's focus (the player's car), not the camera, which
				-- swings round it when turned; it eases back when slowing (client/Farmland does the same).
				local focus = cam.Focus.Position
				if (focus - cam.CFrame.Position).Magnitude > 150 then
					focus = cam.CFrame.Position
				end
				local v = if lastFocus then (focus - lastFocus) / math.max(since, 1 / 60) else Vector3.zero
				lastFocus = focus
				v = Vector3.new(v.X, 0, v.Z)
				if v.Magnitude > 400 then -- (a warp, not driving)
					pace = Vector3.zero
				elseif v.Magnitude >= pace.Magnitude then
					pace = v
				else
					pace = pace:Lerp(v, EASE_BACK)
				end
				step(cam.CFrame.Position, nil, since, cam.CFrame.Position + pace * LEAD)
			end
			since = 0
		end)
		-- The live fans move about 30 times a second.
		local acc, t, cars, carsAt = 0, 0, {}, 0
		RunService.Heartbeat:Connect(function(dt: number)
			acc += dt
			t += dt
			if acc < 1 / 30 then
				return
			end
			local cam = workspace.CurrentCamera
			if t - carsAt > 0.5 then
				carsAt = t
				cars = carsNow()
			end
			local list: { BasePart } = {}
			local cfs: { CFrame } = {}
			animateCrowd(t, acc, if cam then cam.CFrame.Position else nil, cars, list, cfs)
			spinWheels(t, list, cfs)
			acc = 0
			if #list > 0 then
				workspace:BulkMoveTo(list, cfs, Enum.BulkMoveMode.FireCFrameChanged)
			end
		end)
	end)
end

-- The raceway's people for the Hub Circuit's crowd (client/HubCircuit): a fan planned from a
-- seed (personOf), their plain parts from afar (seatedNear) and the townspeople up close (build).
Raceway.folk = { personOf = personOf, seatedNear = seatedNear, build = buildFolk }
-- The team transporter (tiers "mid", "near", "fine", each adding to the one before) and the
-- fans' cars, for the other tracks' paddocks and car parks (client/HubCircuit, client/DragwayLife).
Raceway.transporter = transporter
Raceway.parkPool = parkPool

return Raceway
