--!strict
-- Joe's Cistern and the fight with Rat Joe, on this player's screen (shared/RatJoe has his model and
-- the fight's numbers, shared/Sewer where everything is; client/Sewer builds this when you're down
-- there and calls build/enter/leave).
--
-- The cistern: a round brick hall under the maze, pillars and lamps round it, water pouring from
-- big pipes, a yellow drift ring painted round Joe's junk heap, six bomb pads on the ring, the
-- cargo lift you come down on (and back up), and Joe's vault behind a gate across from it.
--
-- The fight (Kegan's rules): get in your car (it's called down for you), drift through a bomb and
-- it flies at Joe. HITS hits and he runs off down his drain and the vault opens; its chest is the
-- last step of "Down the Drain" (server/SideQuests pays it). He throws garbage bags at your car;
-- a red ring shows where each lands and one that lands on you spins you out. Every two hits he
-- throws faster and more. It's all here on your client: your own Joe, your own bombs.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ModelShelf = require(script.Parent.ModelShelf)
local Layout = require(Shared:WaitForChild("Sewer")) :: any
local Joe = require(Shared:WaitForChild("RatJoe")) :: any
local Quests = require(Shared:WaitForChild("SideQuests")) :: any
local RollOdds = require(Shared:WaitForChild("RollOdds")) :: any
local Metro = require(Shared:WaitForChild("Metro")) :: any
local Ui = require(script.Parent.Ui) :: any
local SignText = require(Shared:WaitForChild("SignText")) :: any
local CarDrive = require(script.Parent.CarDrive) :: any
local Sfx = require(script.Parent.Sounds.Sfx) :: any
local RacewayHud = require(script.Parent.RacewayHud) :: any

local RatJoe = {}

local HALF_PI = math.pi / 2
local R = Layout.ARENA_R
local H = Layout.ARENA_H

local env: any = nil -- client/Sewer's helpers (part, make, sign, prompt, travel, say, step)
local root: Folder? = nil
local frame = CFrame.identity -- the arena's middle on its floor, +z city +v, +x city +u
local beaten = false -- beaten since you joined (the vault stays open)
local fighting = false
local hits = 0
local nextThrow = 0
local barHome: Instance? = nil
local bar: Frame? = nil
local fill: Frame? = nil
local conn: RBXScriptConnection? = nil

-- Joe's model: parts by group, each with its offset from its group's pivot.
type Bit = { part: BasePart, group: string, off: CFrame }
local bits: { Bit } = {}
local joeAt = CFrame.identity -- his feet
local joeYaw = 0
local flash: Highlight? = nil
local fleeing = -1 -- seconds into running off (-1: not)

type Pad = { at: Vector3, bomb: { BasePart }, ring: BasePart, back: number }
local pads: { Pad } = {}
type Flying = { parts: { BasePart }, from: Vector3, to: Vector3, t: number, len: number, kind: string, ring: BasePart? }
local flying: { Flying } = {}
local throwing = 0 -- seconds left in the throw swing

local vaultBars: { { part: BasePart, home: CFrame } } = {}
local vaultOpen = false
-- The rematch (shared/RatJoe.REMATCH): round 2 once Gus's pages are found; the King's Crown room
-- behind the vault, its own gate; the flood rising while you fight.
local round = 1
local beaten2 = false -- beaten in the rematch since you joined
local crownBars: { { part: BasePart, home: CFrame } } = {}
local crownOpen = false
local water: BasePart? = nil
local floodT = 0
local floodWarn = 0
local drained = true
local waterBack: Frame? = nil
local waterFill: Frame? = nil
local lid: { part: BasePart, home: CFrame }? = nil
local hintAt = 0

local crownRoom: (Instance, CFrame) -> ()

local function arena(x: number, y: number, z: number): CFrame
	return frame * CFrame.new(x, y, z)
end

local function local_(a: number, r: number): (number, number)
	-- shared/Sewer's arena angles (city frame) in this frame: +x = city +u, +z = city +v.
	return math.cos(a) * r, math.sin(a) * r
end

-- ---- Building -----------------------------------------------------------------------------------

local function hall(f: Instance)
	local part = env.part
	-- Floor, ceiling, round wall (open at the vault), ribs.
	part(f, "Floor", Vector3.new(2.4, R * 2 + 4, R * 2 + 4), arena(0, -1.2, 0) * CFrame.Angles(0, 0, HALF_PI), "#4a5250", "Cobblestone", Enum.PartType.Cylinder, true)
	local ceil = part(f, "Ceiling", Vector3.new(2, R * 2 + 4, R * 2 + 4), arena(0, H + 1, 0) * CFrame.Angles(0, 0, HALF_PI), "#3e332b", "Brick", Enum.PartType.Cylinder, true)
	ceil.CanQuery = true
	local n = 48
	local panel = 2 * (R + 0.8) * math.tan(math.pi / n) + 0.3
	local vx, vz = local_(Layout.VAULT_A, 1)
	for k = 0, n - 1 do
		local a = (k + 0.5) / n * math.pi * 2
		local dx, dz = math.cos(a), math.sin(a)
		local w: Part? = nil
		if dx * vx + dz * vz > math.cos(math.rad(8)) then
			-- The vault's doorway: narrowed to the gate's width either side.
			continue
		end
		w = part(f, "Wall", Vector3.new(1.6, H + 2.4, panel), arena(dx * (R + 0.8), H / 2 - 1.2, dz * (R + 0.8)) * CFrame.Angles(0, -a, 0), if k % 2 == 0 then "#6e5a48" else "#67533f", "Brick", nil, true)
		;(w :: Part).CanQuery = true
		-- A damp tide line low on the wall, where the water stood before the valves drained it.
		part(f, "Tide", Vector3.new(0.2, 2.2, panel), arena(dx * R, 5.5, dz * R) * CFrame.Angles(0, -a, 0), "#3b4a3c", "Brick")
		part(f, "Moss", Vector3.new(0.2, 0.8, panel), arena(dx * (R - 0.02), 6.9, dz * (R - 0.02)) * CFrame.Angles(0, -a, 0), "#4f6a3a", "Grass")
	end
	-- The doorway's sides and the wall over it.
	local va = Layout.VAULT_A
	local door = arena(vx * (R + 0.8), 0, vz * (R + 0.8)) * CFrame.Angles(0, -va, 0)
	for _, s in { -1, 1 } do
		local side = part(f, "DoorFill", Vector3.new(1.6, H + 2.4, 7), door * CFrame.new(0, H / 2 - 1.2, s * 11.5), "#6e5a48", "Brick", nil, true)
		side.CanQuery = true
		part(f, "DoorPost", Vector3.new(2.4, 20, 2.4), door * CFrame.new(-0.6, 9, s * 8.4), "#4b5557", "Slate", nil, true)
	end
	local over = part(f, "OverDoor", Vector3.new(1.6, H - 18, 16), door * CFrame.new(0, 18 + (H - 18) / 2, 0), "#6e5a48", "Brick", nil, true)
	over.CanQuery = true
	local lintel = part(f, "Lintel", Vector3.new(2.6, 2.4, 19.2), door * CFrame.new(-0.6, 19.2, 0), "#4b5557", "Slate")
	env.sign(lintel, "JOE'S VAULT", "#ffd23f", Enum.NormalId.Left)
	-- Pillars round the hall, each with a lamp, ribs across the ceiling to the middle.
	for k = 0, 11 do
		local a = k / 12 * math.pi * 2 + math.pi / 12
		local x, z = math.cos(a) * 96, math.sin(a) * 96
		part(f, "Pillar", Vector3.new(H, 6, 6), arena(x, H / 2, z) * CFrame.Angles(0, 0, HALF_PI), "#59615f", "Slate", Enum.PartType.Cylinder, true).CanQuery = true
		part(f, "Plinth", Vector3.new(8.4, 2.4, 8.4), arena(x, 1.2, z) * CFrame.Angles(0, -a, 0), "#4b5557", "Slate", nil, true)
		part(f, "Capital", Vector3.new(8.0, 2.0, 8.0), arena(x, H - 1, z) * CFrame.Angles(0, -a, 0), "#4b5557", "Slate")
		part(f, "Rib", Vector3.new(96, 2.4, 2.6), arena(x / 2, H - 0.4, z / 2) * CFrame.Angles(0, -a, 0), "#4b5557", "Slate")
		local bx, bz = math.cos(a) * 91.4, math.sin(a) * 91.4
		-- A caged lamp on an arm out of the pillar (client/Sewer cagedLamp): it was a bare neon ball
		-- that blew out into a glaring disc (Kegan, 2026-12-21). Its +Z points back to the pillar.
		local bulb = env.cagedLamp(f, arena(bx, 15, bz) * CFrame.Angles(0, math.pi / 2 - a, 0), if k % 2 == 0 then "#ffc070" else "#9cf5d0", 96 - 91.4 - 2.6, 1.8)
		local light = Instance.new("PointLight")
		light.Color = bulb.Color
		light.Range = 60
		light.Brightness = 2
		light.Shadows = false
		light.Parent = bulb
	end
	-- A big lamp hanging over Joe.
	-- (A frosted globe round a smaller bulb: the bare 3-stud neon ball blew out, 2026-12-21.)
	-- (Hung 6 higher than it was: Joe's hat top reaches about 35 and poked into the globe.)
	part(f, "BigGlobe", Vector3.new(3, 3, 3), arena(0, H - 6, 0), "#f3e6c4", "Glass", Enum.PartType.Ball).Transparency = 0.45
	local over2 = part(f, "BigLamp", Vector3.new(1.2, 1.2, 1.2), arena(0, H - 6, 0), "#fff1c8", "Neon", Enum.PartType.Ball)
	part(f, "BigChain", Vector3.new(0.4, 5, 0.4), arena(0, H - 2.5, 0), "#2f3436", "Metal")
	part(f, "BigShade", Vector3.new(1.2, 7, 7), arena(0, H - 4.6, 0) * CFrame.Angles(0, 0, HALF_PI), "#2f3436", "Metal", Enum.PartType.Cylinder)
	local spot = Instance.new("PointLight")
	spot.Color = Color3.fromHex("#ffe2b0")
	spot.Range = 60
	spot.Brightness = 2.2
	spot.Parent = over2
	-- Outflow pipes high on the wall, water pouring out into the channel round the floor's edge.
	for _, a in { 0.5, 2.0, 3.6, 5.6 } do
		local x, z = math.cos(a), math.sin(a)
		part(f, "Outflow", Vector3.new(12, 9, 9), arena(x * (R - 4), 30, z * (R - 4)) * CFrame.Angles(0, -a, 0), "#7a4a2a", "CorrodedMetal", Enum.PartType.Cylinder)
		part(f, "OutflowLip", Vector3.new(1.2, 10.4, 10.4), arena(x * (R - 10), 30, z * (R - 10)) * CFrame.Angles(0, -a, 0), "#5a3328", "Metal", Enum.PartType.Cylinder)
		-- The water: a round column out of the pipe's mouth, white streaks rushing down it. (A flat
		-- pale green slab before; Studio walk, 2026-12-21.)
		local fall = part(f, "Fall", Vector3.new(26, 5.8, 5.8), arena(x * (R - 11.5), 15.5, z * (R - 11.5)) * CFrame.Angles(0, -a, HALF_PI), "#3f7d6c", "Glass", Enum.PartType.Cylinder)
		fall.Transparency = 0.3
		local rush = Instance.new("ParticleEmitter")
		rush.Name = "Rush"
		rush.Texture = "rbxasset://textures/particles/smoke_main.dds"
		pcall(function()
			rush.Shape = Enum.ParticleEmitterShape.Box
		end)
		rush.EmissionDirection = Enum.NormalId.Left -- (the column's local -x: down, as it's turned)
		rush.Rate = 14
		rush.Lifetime = NumberRange.new(0.9, 1.2)
		rush.Speed = NumberRange.new(22, 26)
		rush.SpreadAngle = Vector2.new(2, 2)
		rush.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.6), NumberSequenceKeypoint.new(1, 2.6) })
		rush.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, 0.55), NumberSequenceKeypoint.new(0.85, 0.6), NumberSequenceKeypoint.new(1, 1) })
		rush.Color = ColorSequence.new(Color3.fromHex("#e4f7ef"))
		rush.LightInfluence = 0.6
		rush.Parent = fall
		local foam = part(f, "Foam", Vector3.new(0.6, 9, 9), arena(x * (R - 11.5), 0.2, z * (R - 11.5)) * CFrame.Angles(0, 0, HALF_PI), "#d8f5ea", "SmoothPlastic", Enum.PartType.Cylinder)
		foam.Transparency = 0.35
		local mist = Instance.new("ParticleEmitter")
		mist.Rate = 10
		mist.Lifetime = NumberRange.new(1.2, 2)
		mist.Speed = NumberRange.new(3, 6)
		mist.SpreadAngle = Vector2.new(50, 50)
		mist.EmissionDirection = Enum.NormalId.Top
		mist.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 6) })
		mist.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 1) })
		mist.Color = ColorSequence.new(Color3.fromHex("#e8fff6"))
		mist.Parent = foam
	end
	-- The water channel round the edge of the floor (its grate the cars drive over).
	for k = 0, 47 do
		local a = (k + 0.5) / 48 * math.pi * 2
		local x, z = math.cos(a), math.sin(a)
		local wlen = 2 * (R - 3) * math.tan(math.pi / 48) + 0.2
		part(f, "Gutter", Vector3.new(4.4, 0.12, wlen), arena(x * (R - 3), 0.06, z * (R - 3)) * CFrame.Angles(0, -a, 0), "#2a6a5a", "Glass")
		part(f, "GutterGrate", Vector3.new(4.4, 0.1, 0.3), arena(x * (R - 3), 0.14, z * (R - 3)) * CFrame.Angles(0, -a, 0), "#2f3436", "Metal")
	end
	-- The drift ring: a painted yellow ring round the heap, and dashes inside it.
	for k = 0, 63 do
		local a = (k + 0.5) / 64 * math.pi * 2
		local x, z = math.cos(a), math.sin(a)
		local len = 2 * (Layout.RING + 6) * math.tan(math.pi / 64) + 0.15
		part(f, "Ring", Vector3.new(1.6, 0.08, len), arena(x * (Layout.RING + 6), 0.04, z * (Layout.RING + 6)) * CFrame.Angles(0, -a, 0), "#ffd23f", "SmoothPlastic")
		part(f, "Ring", Vector3.new(1.6, 0.08, len), arena(x * (Layout.RING - 6), 0.04, z * (Layout.RING - 6)) * CFrame.Angles(0, -a, 0), "#ffd23f", "SmoothPlastic")
		if k % 2 == 0 then
			part(f, "Dash", Vector3.new(0.6, 0.08, len * 0.8), arena(x * Layout.RING, 0.04, z * Layout.RING) * CFrame.Angles(0, -a, 0), "#f5f1e6", "SmoothPlastic")
		end
	end
	-- Puddles and dark stains on the floor (off the ring and the deck).
	for k = 1, 16 do
		local a = Layout.hash(k, 3) * math.pi * 2
		local d = 24 + Layout.hash(k, 4) * 70
		if math.abs(d - Layout.RING) < 10 then
			d += 16
		end
		local x, z = math.cos(a) * d, math.sin(a) * d
		local size = 5 + Layout.hash(k, 5) * 9
		part(f, "Puddle", Vector3.new(0.06, size, size * (0.6 + Layout.hash(k, 6) * 0.4)), arena(x, 0.03, z) * CFrame.Angles(0, a, HALF_PI), "#1c2a25", "SmoothPlastic", Enum.PartType.Cylinder).Transparency = 0.1 -- (Glass with reflectance read as flat white ovals; Studio walk 2026-12-21.)
	end
	-- Joe's heap and the drain behind it.
	for _, p in Joe.heap(Layout.HEAP) do
		local cf = arena(p.x, p.y, p.z) * CFrame.Angles(p.rx or 0, p.ry or 0, p.rz or 0)
		local q = part(f, "Junk", Vector3.new(p.w, p.h, p.d), cf, p.c, p.m, if p.s == "Cylinder" then Enum.PartType.Cylinder else nil, p.solid)
		if p.s == "Egg" then
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = q
		end
		-- (A Studio walk, 2026-12-21: plain white boxes and bare drums in the heap.)
		if p.detail == "fridge" then
			-- An old fridge: two doors (freezer over), the seam between, long handles, a rusty
			-- kick plate, grime streaks.
			part(f, "JunkSeam", Vector3.new(2.24, 0.08, 0.06), cf * CFrame.new(0, 0.9, -1.12), "#5b5f5c", "Metal")
			for _, hy in { 1.55, -0.3 } do
				part(f, "JunkHandle", Vector3.new(0.12, if hy > 0 then 0.8 else 1.6, 0.16), cf * CFrame.new(0.85, hy, -1.16), "#8e948f", "Metal")
			end
			part(f, "JunkKick", Vector3.new(2.24, 0.35, 0.06), cf * CFrame.new(0, -1.9, -1.12), "#6b4a2e", "CorrodedMetal")
			part(f, "JunkGrime", Vector3.new(0.5, 2.2, 0.04), cf * CFrame.new(-0.5, -0.6, -1.12), "#8a8a6e", "SmoothPlastic")
		elseif p.detail == "drum" then
			-- An oil drum: two rolling hoops and the lid's rim.
			for _, hx in { -0.6, 0.6 } do
				part(f, "JunkHoop", Vector3.new(0.18, p.h + 0.12, p.d + 0.12), cf * CFrame.new(hx, 0, 0), "#3b3631", "CorrodedMetal", Enum.PartType.Cylinder)
			end
			part(f, "JunkRim", Vector3.new(0.1, p.h - 0.3, p.d - 0.3), cf * CFrame.new(p.w / 2 + 0.03, 0, 0), "#2a2622", "Metal", Enum.PartType.Cylinder)
		end
	end
	local hole = part(f, "JoeDrain", Vector3.new(0.3, 10, 10), arena(0, 6.2, -6) * CFrame.Angles(0, 0, HALF_PI), "#050707", "SmoothPlastic", Enum.PartType.Cylinder)
	hole.CastShadow = false
	part(f, "JoeDrainRim", Vector3.new(0.4, 11.2, 11.2), arena(0, 6.15, -6) * CFrame.Angles(0, 0, HALF_PI), "#3b3631", "CorrodedMetal", Enum.PartType.Cylinder)
end

-- The cargo lift: a big deck with hazard chevrons, a cage frame up to the roof, a control post.
local function deck(f: Instance)
	local part = env.part
	local d = Layout.DECK
	local lx, lz = local_(Layout.LIFT_A, R - d / 2 - 3)
	-- (The deck's +z points into the hall.)
	local cf = arena(lx, 0, lz) * CFrame.Angles(0, -(Layout.LIFT_A) - HALF_PI, 0)
	part(f, "Deck", Vector3.new(d, 0.8, d), cf * CFrame.new(0, 0.4, 0), "#3b4246", "DiamondPlate", nil, true)
	for _, s in { -1, 1 } do
		for k = -4, 4 do
			part(f, "Chevron", Vector3.new(2.6, 0.06, 1.2), cf * CFrame.new(k * 2.9, 0.82, s * (d / 2 - 1)) * CFrame.Angles(0, 0.6, 0), if k % 2 == 0 then "#ffd23f" else "#1b1b1b", "SmoothPlastic")
		end
		part(f, "Beam", Vector3.new(1.6, H, 1.6), cf * CFrame.new(s * (d / 2 + 0.8), H / 2, -d / 2 + 0.8), "#c9a23a", "Metal", nil, true)
		part(f, "Beam", Vector3.new(1.6, H, 1.6), cf * CFrame.new(s * (d / 2 + 0.8), H / 2, d / 2 - 0.8), "#c9a23a", "Metal", nil, true)
		for h = 1, 4 do
			-- (Ends inside the posts: ending flush with their faces, they flickered as dark squares.)
			part(f, "Brace", Vector3.new(0.6, 0.6, d - 1.6), cf * CFrame.new(s * (d / 2 + 0.8), h * 10, 0), "#a8872f", "Metal")
		end
	end
	-- The crosshead between the side braces, over your head, and the cable up from its hitch.
	part(f, "Crosshead", Vector3.new(d + 1.6, 1, 1.4), cf * CFrame.new(0, 10, 0), "#c9a23a", "Metal")
	part(f, "Hitch", Vector3.new(1.8, 2, 2), cf * CFrame.new(0, 11.2, 0) * CFrame.Angles(0, 0, HALF_PI), "#2f3436", "Metal", Enum.PartType.Cylinder)
	for _, s in { -1, 1 } do
		-- (Stays from the hitch down to the crosshead's ends.)
		local dx, dy = d / 2 - 1.4, -1.6
		part(f, "Stay", Vector3.new(math.sqrt(dx * dx + dy * dy), 0.3, 0.3), cf * CFrame.new(s * (dx / 2 + 0.6), 11.2, 0) * CFrame.Angles(0, 0, s * math.atan2(dy, dx)), "#2f3436", "Metal")
	end
	part(f, "Cable", Vector3.new(0.5, H - 12, 0.5), cf * CFrame.new(0, H / 2 + 6, 0), "#2f3436", "Metal")
	part(f, "Pulley", Vector3.new(1.2, 5, 5), cf * CFrame.new(0, H - 2, 0), "#2f3436", "Metal", Enum.PartType.Cylinder)
	local post = part(f, "Post", Vector3.new(1.6, 4.4, 1.6), cf * CFrame.new(d / 2 - 3, 2.6, -d / 2 + 3), "#2f3436", "Metal", nil, true)
	local board = part(f, "Board", Vector3.new(7.4, 2.4, 0.3), cf * CFrame.new(d / 2 - 3, 6, -d / 2 + 3), "#1b2a3a", "Metal")
	env.sign(board, "LIFT UP", "#7dff9a", Enum.NormalId.Back)
	env.prompt(post, "Ride up", "Lift", function()
		local c = Layout.LIFT
		env.travel(CFrame.new(c.x, Layout.FLOOR + 0.8, c.z) * CFrame.Angles(0, Metro.YAW + math.pi, 0) * CFrame.new(0, 0, -3), "rescue-rumble")
	end)
end

-- Joe's gold (the vault and the Crown room). Studio checks (2026-12-21): bright gold (#e8b33a,
-- and Foil even more) glows flat yellow under the torches and spotlight; about 60% of it reads as
-- gold with its shape. Metal, a deep mound under dense coins (the gaps read as shadow between
-- them), and a slow twinkle on each heap for the shine.
local GOLD = "#8f6a22"
local GOLD_MAT = "Metal"
local COIN = { "#9a7224", "#86621e", "#a8812c" }
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"

-- How tall a heap at (x, z) may be (shrunk off each { x, z, r } in `keep`), or nil if under 1.8.
local function fit(x: number, z: number, sz: number, keep: { { number } }): number?
	for _, o in keep do
		-- (Its loose coins lie up to 1.4 past the mound.)
		local room = math.sqrt((x - o[1]) ^ 2 + (z - o[2]) ^ 2) - o[3] - 1.4
		if room < sz * 0.8 then
			sz = room / 0.8
		end
	end
	return if sz >= 1.8 then sz else nil
end

-- Deep blue and purple (Studio check 2026-12-21: lighter ones read pastel).
local GEM_BLUE = Color3.fromHex("#1c63a8")
local GEM_PURPLE = Color3.fromHex("#4b2a96")

-- A cut gem: a short crown and a long point, each four corner wedges round its axis (g's Y),
-- every other facet a little lighter. sc scales it (1 = 1.6 across, 1.7 tall).
local function cutGem(f: Instance, g: CFrame, colour: Color3, sc: number)
	local half = 0.4 * sc
	for side = 0, 1 do
		local h = (if side == 0 then 0.55 else 1.15) * sc
		for q = 0, 3 do
			local w = Instance.new("CornerWedgePart")
			w.Name = "Gem"
			w.Anchored = true
			w.CanCollide = false
			w.CanQuery = false
			w.CanTouch = false
			w.CastShadow = false
			w.Size = Vector3.new(half * 2, h, half * 2)
			w.CFrame = g * CFrame.Angles(side * math.pi, 0, 0) * CFrame.Angles(0, q * math.pi / 2, 0) * CFrame.new(-half, h / 2, half)
			w.Material = Enum.Material.Glass
			w.Transparency = 0
			w.Color = if q % 2 == 0 then colour else colour:Lerp(Color3.new(1, 1, 1), 0.15)
			w.Parent = f
		end
	end
end

-- A heap of gold coins `sz` high at `at` (its foot): a deep mound under four rings of coins (foot
-- to top), a few coins lying flat round it, and a slow twinkle.
-- A loose coin is left out where it would land within `clear.r` of `clear.at` (a dais).
local function heap(f: Instance, at: CFrame, sz: number, seed: number, clear: { at: Vector3, r: number }?)
	local part = env.part
	local pile = part(f, "Gold", Vector3.new(sz * 1.6, sz, sz * 1.6), at * CFrame.new(0, sz * 0.22, 0), "#5e4413", GOLD_MAT)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = pile
	local R = sz * 0.8
	local rings = { { r = 0.98, n = 12 + math.floor(sz * 2.5) }, { r = 0.82, n = 10 + math.floor(sz * 2) }, { r = 0.6, n = 8 + math.floor(sz * 1.5) }, { r = 0.32, n = 5 }, { r = 0.06, n = 1 } }
	for ri, ring in rings do
		for q = 1, ring.n do
			local a = q / ring.n * math.pi * 2 + seed + ri * 0.7
			local cx, cz = math.cos(a) * R * ring.r, math.sin(a) * R * ring.r
			-- (On the mound's surface: an ellipsoid sz/2 high, its middle sz*0.22 up.)
			local cy = sz * 0.22 + sz * 0.5 * math.sqrt(math.max(0, 1 - ring.r * ring.r))
			local tilt = ring.r * 1.0
			part(f, "Coin", Vector3.new(0.2, 1.15, 1.15), at * CFrame.new(cx, math.max(0.15, cy), cz) * CFrame.Angles(0, -a, HALF_PI - tilt + (Layout.hash(seed, q + ri * 31) - 0.5) * 0.5), COIN[(q + ri) % 3 + 1], GOLD_MAT, Enum.PartType.Cylinder)
		end
	end
	for q = 1, 4 do
		local a = Layout.hash(seed, q + 90) * math.pi * 2
		local d = R + 0.5 + Layout.hash(seed, q + 95) * 0.9
		local spot = at * Vector3.new(math.cos(a) * d, 0, math.sin(a) * d)
		if clear and Vector3.new(spot.X - clear.at.X, 0, spot.Z - clear.at.Z).Magnitude < clear.r then
			continue
		end
		part(f, "Coin", Vector3.new(0.2, 1.15, 1.15), at * CFrame.new(math.cos(a) * d, 0.1 + q * 0.03, math.sin(a) * d) * CFrame.Angles(0, a, HALF_PI + (q - 2.5) * 0.05), COIN[q % 3 + 1], GOLD_MAT, Enum.PartType.Cylinder)
	end
	local glint = Instance.new("ParticleEmitter")
	glint.Name = "Glint"
	glint.Texture = SPARK
	glint.Color = ColorSequence.new(Color3.fromHex("#ffe7a3"))
	glint.LightEmission = 1
	glint.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, 0.55), NumberSequenceKeypoint.new(1, 0) })
	glint.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 0.6) })
	glint.Lifetime = NumberRange.new(0.5, 0.9)
	glint.Rate = 0.6 + sz * 0.25
	glint.Speed = NumberRange.new(0)
	glint.Rotation = NumberRange.new(0, 360)
	glint.Shape = Enum.ParticleEmitterShape.Sphere
	glint.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	glint.Parent = pile
end

-- The King's Crown room (in a frame at its doorway on its floor, +z into the room, x across):
-- Joe's throne at the back under his name, the crown on a velvet cushion on a pedestal in a
-- spotlight (the quest's last step), gold heaped along the walls, open chests, gems, red banners,
-- torches, and two gold rats guarding the door.
crownRoom = function(f: Instance, c: CFrame)
	local part = env.part
	local CW, CD, CH = 26, Layout.CROWN_DEPTH, 20
	part(f, "CrownFloor", Vector3.new(CW, 2.4, CD + 1), c * CFrame.new(0, -1.2, CD / 2), "#2e2438", "Marble", nil, true)
	part(f, "CrownCeiling", Vector3.new(CW + 2.8, 1.4, CD + 2), c * CFrame.new(0, CH + 0.7, CD / 2), "#3a2a20", "Brick", nil, true).CanQuery = true
	for _, s in { -1, 1 } do
		part(f, "CrownWall", Vector3.new(1.4, CH + 2.4, CD + 1), c * CFrame.new(s * (CW / 2 + 0.7), CH / 2 - 1.2, CD / 2), "#5a3b28", "Brick", nil, true).CanQuery = true
	end
	part(f, "CrownBack", Vector3.new(CW + 2.8, CH + 2.4, 1.4), c * CFrame.new(0, CH / 2 - 1.2, CD + 0.7), "#5a3b28", "Brick", nil, true).CanQuery = true
	-- A red carpet from the door to the throne, gold edged.
	part(f, "Carpet", Vector3.new(6, 0.1, CD - 3), c * CFrame.new(0, 0.05, CD / 2 - 0.5), "#8e1b2b", "Fabric")
	for _, s in { -1, 1 } do
		part(f, "CarpetEdge", Vector3.new(0.35, 0.12, CD - 3), c * CFrame.new(s * 3.1, 0.06, CD / 2 - 0.5), GOLD, GOLD_MAT)
	end
	-- The throne.
	local th = c * CFrame.new(0, 0, CD - 4)
	part(f, "ThroneStep", Vector3.new(11, 1, 7), th * CFrame.new(0, 0.5, 0.5), "#4b3a55", "Marble", nil, true)
	part(f, "ThroneSeat", Vector3.new(6.4, 2.6, 4.4), th * CFrame.new(0, 2.3, 0.6), GOLD, GOLD_MAT, nil, true)
	part(f, "ThroneCushion", Vector3.new(5.6, 0.7, 3.8), th * CFrame.new(0, 3.9, 0.4), "#a3192c", "Fabric")
	part(f, "ThroneBack", Vector3.new(6.4, 10, 1.2), th * CFrame.new(0, 6.6, 2.6), GOLD, GOLD_MAT, nil, true)
	part(f, "ThroneVelvet", Vector3.new(4.6, 7.4, 0.2), th * CFrame.new(0, 6.6, 1.95), "#a3192c", "Fabric")
	for _, s in { -1, 1 } do
		part(f, "ThroneArm", Vector3.new(0.9, 1.4, 4.4), th * CFrame.new(s * 3.4, 4.2, 0.6), GOLD, GOLD_MAT)
		part(f, "Finial", Vector3.new(1.2, 1.2, 1.2), th * CFrame.new(s * 2.9, 12.1, 2.6), GOLD, GOLD_MAT, Enum.PartType.Ball)
		part(f, "ThroneGem", Vector3.new(0.7, 0.7, 0.7), th * CFrame.new(s * 3.4, 5, -1.6), "#e53935", "Neon", Enum.PartType.Ball)
	end
	part(f, "ThroneTop", Vector3.new(2, 2, 2), th * CFrame.new(0, 12.4, 2.6) * CFrame.Angles(0, math.pi / 4, math.pi / 4), GOLD, GOLD_MAT)
	local name = part(f, "KingSign", Vector3.new(12, 2.2, 0.3), c * CFrame.new(0, 16.4, CD - 0.2), "#3b2a1c", "WoodPlanks")
	env.sign(name, "KING JOE", "#ffd23f", Enum.NormalId.Front)
	-- The crown on Joe's throne, on its cushion.
	local crown = th * CFrame.new(0, 5.25, 0.1)
	part(f, "KingCrown", Vector3.new(1.9, 3.4, 3.4), crown * CFrame.Angles(0, 0, HALF_PI), GOLD, GOLD_MAT, Enum.PartType.Cylinder)
	part(f, "CrownVelvet", Vector3.new(2.9, 1.4, 2.9), crown * CFrame.new(0, 0.6, 0), "#a3192c", "Fabric", Enum.PartType.Ball)
	for k = 0, 7 do
		local a = k / 8 * math.pi * 2
		part(f, "CrownPoint", Vector3.new(0.55, 1.3, 0.55), crown * CFrame.new(math.cos(a) * 1.5, 1.4, math.sin(a) * 1.5), GOLD, GOLD_MAT)
		part(f, "CrownPearl", Vector3.new(0.4, 0.4, 0.4), crown * CFrame.new(math.cos(a) * 1.5, 2.2, math.sin(a) * 1.5), "#f5f1e6", "SmoothPlastic", Enum.PartType.Ball)
		part(f, "CrownJewel", Vector3.new(0.45, 0.45, 0.45), crown * CFrame.new(math.cos(a) * 1.75, 0.1, math.sin(a) * 1.75), if k % 2 == 0 then "#e53935" else "#2f80ed", "Neon", Enum.PartType.Ball)
	end
	-- The prize itself, in the spotlight on a turntable dais in the middle of the room: the
	-- quest's car (shared/SideQuests prize.car), so players see exactly what they win, through the
	-- bars before the rematch and up close after it. A ring in its aura's colour round the dais.
	local quest = Quests.byId.sewer
	local carId = quest and quest.prize and quest.prize.car or "sludgecat"
	local auraColour = "#7cff3a"
	for _, t in RollOdds.SECRET_AURAS do
		if quest and quest.prize and t.id == quest.prize.aura then
			auraColour = t.color
		end
	end
	local mid = c * CFrame.new(0, 0, Layout.CROWN_SHOW_Z)
	local DR = Layout.CROWN_SHOW_R
	part(f, "DaisBase", Vector3.new(0.5, DR * 2, DR * 2), mid * CFrame.new(0, 0.25, 0) * CFrame.Angles(0, 0, HALF_PI), "#2b2230", "Marble", Enum.PartType.Cylinder, true)
	part(f, "DaisTrim", Vector3.new(0.18, DR * 2 + 0.3, DR * 2 + 0.3), mid * CFrame.new(0, 0.5, 0) * CFrame.Angles(0, 0, HALF_PI), GOLD, GOLD_MAT, Enum.PartType.Cylinder)
	part(f, "DaisTop", Vector3.new(0.4, DR * 2 - 0.8, DR * 2 - 0.8), mid * CFrame.new(0, 0.7, 0) * CFrame.Angles(0, 0, HALF_PI), "#3a2f42", "Marble", Enum.PartType.Cylinder, true)
	local glow = part(f, "DaisGlow", Vector3.new(0.06, DR * 2 - 1.2, DR * 2 - 1.2), mid * CFrame.new(0, 0.93, 0) * CFrame.Angles(0, 0, HALF_PI), auraColour, "Neon", Enum.PartType.Cylinder)
	glow.Transparency = 0.82
	part(f, "DaisInner", Vector3.new(0.12, DR * 2 - 2.6, DR * 2 - 2.6), mid * CFrame.new(0, 0.97, 0) * CFrame.Angles(0, 0, HALF_PI), "#3a2f42", "Marble", Enum.PartType.Cylinder)
	-- Its name on a gold plate at the dais's front, facing the door.
	local plateAt = mid * CFrame.new(0, 0, -DR - 0.9)
	part(f, "PlatePost", Vector3.new(0.5, 2.4, 0.5), plateAt * CFrame.new(0, 1.2, 0.2), GOLD, GOLD_MAT)
	local plate = part(f, "NamePlate", Vector3.new(6.4, 1.6, 0.3), plateAt * CFrame.new(0, 2.6, 0) * CFrame.Angles(0.35, 0, 0), "#2a1f14", "Metal")
	part(f, "PlateFrame", Vector3.new(6.8, 2, 0.2), plateAt * CFrame.new(0, 2.6, 0.12) * CFrame.Angles(0.35, 0, 0), GOLD, GOLD_MAT)
	local okName, Data = pcall(function()
		return require(Shared:WaitForChild("Game"):WaitForChild("data")) :: any
	end)
	local def = okName and Data and Data.carDef and Data.carDef(carId)
	local carName = if def and def.name and def.name ~= "Coming soon" then def.name else "Sludgecat"
	env.sign(plate, string.upper(carName), auraColour, Enum.NormalId.Front)
	task.spawn(function()
		-- (Once the shared car library has arrived: right after joining it may not have, and the
		-- car would be a plain box till the next visit.)
		local lib = ReplicatedStorage:WaitForChild("ModelLibrary", 120)
		local cars = lib and lib:WaitForChild("Cars", 60)
		if cars then
			ModelShelf.want("Cars", carId)
			cars:WaitForChild(carId, 30)
		end
		if not f.Parent then
			return
		end
		local ok, err = pcall(function()
			local Kit = require(script.Parent.ArcadeKit) :: any
			local col = if def and def.colors and def.colors[1] then def.colors[1] else "#3fbf3a"
			local m = Kit.car({ model = carId, color = col }, Layout.CROWN_SHOW_LEN, Layout.CROWN_SHOW_LEN * 0.58, f)
			m.Name = "PrizeCar"
			m:PivotTo(mid * CFrame.new(0, 1.03, 0) * CFrame.Angles(0, math.pi + 0.25, 0))
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") then
					d.Anchored = true
					d.CanTouch = false
				end
			end
		end)
		if not ok then
			warn("RatJoe: prize car:", err)
		end
	end)
	local beam = part(f, "Spot", Vector3.new(1.4, 0.4, 1.4), mid * CFrame.new(0, CH - 0.3, 0), "#fff3c4", "Neon")
	local spot = Instance.new("SpotLight")
	spot.Face = Enum.NormalId.Bottom
	spot.Angle = 50
	spot.Range = 24
	spot.Brightness = 1.6
	spot.Color = Color3.fromHex("#fff0c8")
	spot.Parent = beam
	-- Gold along the walls, coins on top; two open chests spilling gold; gem clusters.
	for k = 1, 10 do
		local side = if k % 2 == 0 then 1 else -1
		local z = 4 + (math.floor((k - 1) / 2)) * 4.4 + Layout.hash(k, 61) * 1.5
		local sz = 2.6 + Layout.hash(k, 62) * 2.4
		local x = side * (CW / 2 - 2.4 - Layout.hash(k, 63) * 1.2)
		-- (Kept off the prize car's dais: pushed to the wall, then made smaller if it still reaches.)
		local clear = Layout.CROWN_SHOW_R + 0.4
		if math.sqrt(x * x + (z - Layout.CROWN_SHOW_Z) ^ 2) - sz * 0.8 < clear then
			x = side * (CW / 2 - 2)
			local room = math.sqrt(x * x + (z - Layout.CROWN_SHOW_Z) ^ 2) - clear
			sz = math.max(1.8, math.min(sz, room / 0.8))
		end
		-- (And off the gold rats' plinths by the door and the open chests: smaller, or left out.)
		local fitted = fit(x, z, sz, { { -8.5, 3.4, 2.7 }, { 8.5, 3.4, 2.7 }, { -7.5, CD - 7, 3 }, { 7.5, CD - 7, 3 }, { 0, Layout.CROWN_SHOW_Z, Layout.CROWN_SHOW_R - 1.2 } })
		if not fitted then
			continue
		end
		sz = fitted
		heap(f, c * CFrame.new(x, 0, z), sz, k, { at = (c * CFrame.new(0, 0, Layout.CROWN_SHOW_Z)).Position, r = Layout.CROWN_SHOW_R + 0.8 })
	end
	for _, s in { -1, 1 } do
		local ch = c * CFrame.new(s * 7.5, 0, CD - 7) * CFrame.Angles(0, -s * 0.5, 0)
		part(f, "TreasureChest", Vector3.new(4.2, 2.4, 2.8), ch * CFrame.new(0, 1.2, 0), "#7a4a24", "WoodPlanks", nil, true)
		part(f, "ChestLid", Vector3.new(4.2, 0.5, 2.8), ch * CFrame.new(0, 3, 1.6) * CFrame.Angles(-1.3, 0, 0), "#7a4a24", "WoodPlanks")
		part(f, "ChestGold", Vector3.new(3.8, 0.9, 2.4), ch * CFrame.new(0, 2.55, 0), GOLD, GOLD_MAT)
		for _, x in { -1.6, 1.6 } do
			part(f, "ChestBand", Vector3.new(0.3, 2.5, 2.9), ch * CFrame.new(x, 1.2, 0), GOLD, GOLD_MAT)
		end
		for g = 1, 3 do
			cutGem(f, ch * CFrame.new(-1 + g * 0.6, 3.3, -0.4 + g * 0.2) * CFrame.Angles(0, g * 1.3, 0) * CFrame.Angles(math.rad(50 + g * 8), 0, 0), if g == 2 then GEM_BLUE else GEM_PURPLE, 0.75)
		end
	end
	-- Banners and torches on the side walls.
	for _, s in { -1, 1 } do
		for _, z in { 7, CD - 12 } do
			local wall = c * CFrame.new(s * (CW / 2 - 0.2), 0, z)
			part(f, "Banner", Vector3.new(0.15, 8, 3.4), wall * CFrame.new(0, 12, 0), "#8e1b2b", "Fabric")
			part(f, "BannerStripe", Vector3.new(0.18, 8, 0.5), wall * CFrame.new(0, 12, 0), GOLD, "Fabric")
			part(f, "BannerTip", Vector3.new(0.15, 1.6, 2.4), wall * CFrame.new(0, 7.5, 0) * CFrame.Angles(math.pi / 4, 0, 0), "#8e1b2b", "Fabric")
			part(f, "BannerRod", Vector3.new(4, 0.3, 0.3), wall * CFrame.new(-s * 0.2, 16.1, 0) * CFrame.Angles(0, HALF_PI, 0), GOLD, GOLD_MAT)
			local tz = z + 5
			local torch = part(f, "Torch", Vector3.new(0.8, 0.8, 0.8), c * CFrame.new(s * (CW / 2 - 0.9), 9.6, tz), "#ff9f43", "Neon", Enum.PartType.Ball)
			part(f, "Sconce", Vector3.new(0.6, 1.6, 1), c * CFrame.new(s * (CW / 2 - 0.4), 8.8, tz), "#2f3436", "Metal")
			local tl = Instance.new("PointLight")
			tl.Color = Color3.fromHex("#ffb347")
			tl.Range = 22
			tl.Brightness = 1.4
			tl.Shadows = false
			tl.Parent = torch
		end
	end
	-- Two gold rats on plinths either side of the door.
	for _, s in { -1, 1 } do
		local r = c * CFrame.new(s * 8.5, 0, 3.4) * CFrame.Angles(0, if s > 0 then -0.35 else 0.35, 0)
		part(f, "RatPlinth", Vector3.new(3.4, 2.4, 3.4), r * CFrame.new(0, 1.2, 0), "#59615f", "Marble", nil, true)
		-- The rat sits up on its haunches, forepaws raised, snout up, tail curled round its feet:
		-- rounded forms (sphere meshes) for haunch, chest, head and snout, with ears, whiskers,
		-- paws and a three-length tail. (A Studio walk, 2026-12-21: two plain gold balls.)
		local function egg(name: string, size: Vector3, at: CFrame, colour: string?, mat: string?)
			local q = part(f, name, size, at, colour or GOLD, mat or GOLD_MAT)
			local m = Instance.new("SpecialMesh")
			m.MeshType = Enum.MeshType.Sphere
			m.Parent = q
			return q
		end
		egg("RatHaunch", Vector3.new(2.6, 2.2, 3.0), r * CFrame.new(0, 3.45, 0.5))
		egg("RatBody", Vector3.new(2.0, 3.0, 2.2), r * CFrame.new(0, 4.7, -0.25) * CFrame.Angles(-0.3, 0, 0))
		egg("RatHead", Vector3.new(1.5, 1.4, 1.8), r * CFrame.new(0, 6.35, -0.85) * CFrame.Angles(0.2, 0, 0))
		egg("RatSnout", Vector3.new(0.8, 0.7, 1.3), r * CFrame.new(0, 6.25, -1.75) * CFrame.Angles(0.3, 0, 0))
		egg("RatNose", Vector3.new(0.32, 0.28, 0.3), r * CFrame.new(0, 6.42, -2.38), "#4a3510")
		for _, e in { -1, 1 } do
			part(f, "RatEar", Vector3.new(0.18, 1, 1), r * CFrame.new(e * 0.6, 7.05, -0.55) * CFrame.Angles(0, HALF_PI - e * 0.35, 0), GOLD, GOLD_MAT, Enum.PartType.Cylinder)
			part(f, "RatEye", Vector3.new(0.25, 0.25, 0.25), r * CFrame.new(e * 0.42, 6.6, -1.45), "#e53935", "Neon", Enum.PartType.Ball)
			egg("RatPaw", Vector3.new(0.45, 0.85, 0.5), r * CFrame.new(e * 0.42, 5.15, -1.25) * CFrame.Angles(0.5, 0, 0))
			egg("RatFoot", Vector3.new(0.7, 0.35, 1.4), r * CFrame.new(e * 0.85, 2.58, -0.45))
			for k = -1, 1, 2 do
				part(f, "RatWhisker", Vector3.new(1.3, 0.05, 0.05), r * CFrame.new(e * 0.75, 6.2 + k * 0.1, -2.0) * CFrame.Angles(0, e * 0.25, k * 0.12), "#8a6a1c", "Metal")
			end
		end
		-- The tail: from under the haunch round the front of its feet, thinning.
		local tail = { { 1.0, 1.8, 0.32 }, { 1.6, 0.2, 0.26 }, { 1.1, -1.4, 0.2 } }
		for k = 1, #tail - 1 do
			local p0, p1 = tail[k], tail[k + 1]
			local dx, dz = p1[1] - p0[1], p1[2] - p0[2]
			local len = math.sqrt(dx * dx + dz * dz)
			part(f, "RatTail", Vector3.new(len + 0.2, p0[3], p0[3]), r * CFrame.new((p0[1] + p1[1]) / 2, 2.55, (p0[2] + p1[2]) / 2) * CFrame.Angles(0, -math.atan2(dz, dx), 0), GOLD, GOLD_MAT, Enum.PartType.Cylinder)
		end
	end
end

-- Joe's vault: a brick room through the doorway, a gate across it, his hoard and the chest.
local function vault(f: Instance)
	local part = env.part
	local va = Layout.VAULT_A
	local vx, vz = local_(va, 1)
	-- (This frame's +z runs from the hall into the vault; x across it.)
	local base = arena(vx * (R + 1), 0, vz * (R + 1)) * CFrame.Angles(0, HALF_PI - va, 0)
	local D = Layout.VAULT_DEPTH
	local W = 30
	local VH = 20
	part(f, "VaultFloor", Vector3.new(W, 2.4, D + 2), base * CFrame.new(0, -1.2, D / 2), "#5b4a3a", "WoodPlanks", nil, true)
	part(f, "VaultCeiling", Vector3.new(W + 2, 1.4, D + 2), base * CFrame.new(0, VH + 0.7, D / 2), "#3e332b", "Brick", nil, true).CanQuery = true
	for _, s in { -1, 1 } do
		part(f, "VaultWall", Vector3.new(1.4, VH + 2.4, D + 2), base * CFrame.new(s * (W / 2 + 0.7), VH / 2 - 1.2, D / 2), "#7a4a2b", "Brick", nil, true).CanQuery = true
	end
	-- Its back wall: a doorway (12 across, 12 high) to the King's Crown room, barred till Joe's
	-- beaten in the rematch.
	local BW = W + 2.8
	for _, s in { -1, 1 } do
		part(f, "VaultBack", Vector3.new(BW / 2 - 6, VH + 2.4, 1.4), base * CFrame.new(s * (6 + (BW / 2 - 6) / 2), VH / 2 - 1.2, D + 0.7), "#7a4a2b", "Brick", nil, true).CanQuery = true
		part(f, "CrownPost", Vector3.new(1.6, 13, 1.8), base * CFrame.new(s * 6.4, 5.3, D + 0.2), "#b8892c", "Metal", nil, true)
	end
	part(f, "VaultBack", Vector3.new(12, VH - 12 + 1.2, 1.4), base * CFrame.new(0, 12 + (VH - 12 + 1.2) / 2, D + 0.7), "#7a4a2b", "Brick", nil, true).CanQuery = true
	part(f, "CrownLintel", Vector3.new(14.6, 1.4, 1.8), base * CFrame.new(0, 12.4, D + 0.2), "#b8892c", "Metal")
	table.clear(crownBars)
	for k = -5, 5 do
		local cf = base * CFrame.new(k * 1.05, 6, D + 0.7)
		table.insert(crownBars, { part = part(f, "CrownBar", Vector3.new(0.5, 12, 0.5), cf, "#c9a227", "Metal", nil, true), home = cf })
	end
	for _, h in { 2, 10 } do
		local cf = base * CFrame.new(0, h, D + 0.7)
		table.insert(crownBars, { part = part(f, "CrownRail", Vector3.new(12, 0.6, 0.6), cf, "#9c7a17", "Metal", nil, true), home = cf })
	end
	crownRoom(f, base * CFrame.new(0, 0, D + 1.4))
	-- Its front wall either side of the gate.
	for _, s in { -1, 1 } do
		part(f, "VaultFront", Vector3.new(W / 2 - 8, VH + 2.4, 1.4), base * CFrame.new(s * (8 + (W / 2 - 8) / 2), VH / 2 - 1.2, 0.7), "#7a4a2b", "Brick", nil, true).CanQuery = true
	end
	part(f, "VaultFront", Vector3.new(16, VH - 18 + 1.2, 1.4), base * CFrame.new(0, 18 + (VH - 18 + 1.2) / 2, 0.7), "#7a4a2b", "Brick", nil, true).CanQuery = true
	-- The gate: thick bars across the doorway (rise when Joe's beaten).
	table.clear(vaultBars)
	for k = -7, 7 do
		local cf = base * CFrame.new(k * 1.05, 9, 0.2)
		table.insert(vaultBars, { part = part(f, "VaultBar", Vector3.new(0.5, 18, 0.5), cf, "#5b6266", "Metal", nil, true), home = cf })
	end
	for _, h in { 3, 15 } do
		local cf = base * CFrame.new(0, h, 0.2)
		table.insert(vaultBars, { part = part(f, "VaultRail", Vector3.new(16, 0.7, 0.7), cf, "#3b4246", "Metal", nil, true), home = cf })
	end
	-- Inside: gold everywhere, gems, the chest on a plinth, a crown on a cushion, torches.
	local mid = base * CFrame.new(0, 0, D / 2 + 2)
	part(f, "Rug", Vector3.new(14, 0.1, 20), mid * CFrame.new(0, 0.05, 0), "#7a1f2a", "Fabric")
	part(f, "Plinth", Vector3.new(8, 1.6, 6), mid * CFrame.new(0, 0.8, 4), "#4b5557", "Slate", nil, true)
	local wood = "#7a4a24"
	local chest = mid * CFrame.new(0, 1.6, 4)
	part(f, "Chest", Vector3.new(5.2, 3, 3.4), chest * CFrame.new(0, 1.5, 0), wood, "WoodPlanks", nil, true)
	for _, x in { -2.2, 0, 2.2 } do
		part(f, "Band", Vector3.new(0.34, 3.1, 3.5), chest * CFrame.new(x, 1.5, 0), GOLD, GOLD_MAT)
	end
	part(f, "Lock", Vector3.new(0.9, 1.1, 0.3), chest * CFrame.new(0, 2.4, -1.8), GOLD, GOLD_MAT)
	-- The lid (hinged at the back edge): opens when the quest's done.
	local hinge = chest * CFrame.new(0, 3, 1.7)
	local lidPart = part(f, "Lid", Vector3.new(5.2, 1.6, 3.4), hinge * CFrame.new(0, 0.8, -1.7), wood, "WoodPlanks")
	part(f, "LidBand", Vector3.new(0.34, 0.1, 3.5), hinge * CFrame.new(0, 1.62, -1.7), GOLD, GOLD_MAT).Parent = lidPart
	lid = { part = lidPart, home = hinge }
	-- Glow from inside the chest.
	local glow = part(f, "ChestGlow", Vector3.new(4.6, 0.2, 2.8), chest * CFrame.new(0, 3.05, 0), "#ffd54f", "Neon")
	glow.Transparency = 0.2
	local gl = Instance.new("PointLight")
	gl.Color = Color3.fromHex("#ffd27a")
	gl.Range = 22
	gl.Brightness = 1.8
	gl.Parent = glow
	-- Coin piles along the side walls, off the rug (and so the chest's plinth and the gems on it),
	-- the crown's stand and Gus's stool.
	local keep = { { 0, 4, 5 }, { -8, 6, 1.6 }, { -9, 12, 1.8 }, { -7.4, 12.4, 1 } }
	for k = 1, 6 do
		table.insert(keep, { (k - 3.5) * 3.4, -6.5, 1.1 })
	end
	for k = 1, 10 do
		local side = if k % 2 == 0 then 1 else -1
		local z = -14 + math.floor((k - 1) / 2) * 6 + (Layout.hash(k, 22) - 0.5) * 1.6
		local x = side * (11.6 + Layout.hash(k, 21) * 0.8)
		local s0 = fit(x, z, 2.4 + Layout.hash(k, 23) * 1.4, keep)
		if s0 and math.abs(x) - s0 * 0.8 >= 7.6 then
			heap(f, mid * CFrame.new(x, 0, z), s0, k + 40)
		end
	end
	for k = 1, 6 do
		local x = (k - 3.5) * 3.4
		local yaw = ({ 0.9, 1.8, 1.25, 5, 4.5, 5.4 })[k]
		local g = mid * CFrame.new(x, 0.75, -6.5) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(math.rad(62), 0, 0)
		cutGem(f, g, if k % 2 == 0 then GEM_BLUE else GEM_PURPLE, 1)
	end
	part(f, "Cushion", Vector3.new(3.2, 0.9, 3.2), mid * CFrame.new(-8, 2.6, 6), "#7a1f2a", "Fabric")
	part(f, "Stand", Vector3.new(1.2, 2.2, 1.2), mid * CFrame.new(-8, 1.1, 6), "#4b5557", "Slate", nil, true)
	local crown = mid * CFrame.new(-8, 3.7, 6)
	part(f, "Crown", Vector3.new(1.4, 2.6, 2.6), crown * CFrame.Angles(0, 0, HALF_PI), GOLD, GOLD_MAT, Enum.PartType.Cylinder)
	for c = 0, 5 do
		local a = c / 6 * math.pi * 2
		part(f, "CrownPoint", Vector3.new(0.5, 0.9, 0.5), crown * CFrame.new(math.cos(a) * 1.15, 1.05, math.sin(a) * 1.15), GOLD, GOLD_MAT)
		part(f, "CrownGem", Vector3.new(0.35, 0.35, 0.35), crown * CFrame.new(math.cos(a) * 1.35, 0.2, math.sin(a) * 1.35), "#e53935", "Neon", Enum.PartType.Ball)
	end
	-- Gus's last page (shared/Sewer's lore: the keeper who fed Joe), pinned by the stool he sat on.
	local page = part(f, "GusPage", Vector3.new(3.4, 2.5, 0.05), base * CFrame.new(-9, 5.2, D - 0.05) * CFrame.Angles(0, 0, 0.04), "#e6d8b4", "Fabric")
	do
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Front
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 40
		-- (The paper drawn on the sign, evenly lit, so the writing reads in the vault's shade.)
		gui.LightInfluence = 0
		local paper = Instance.new("Frame")
		paper.BackgroundColor3 = Color3.fromHex("#e6d8b4")
		paper.BorderSizePixel = 0
		paper.Size = UDim2.fromScale(1, 1)
		paper.Parent = gui
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.ZIndex = 2
		label.Size = UDim2.fromScale(1, 1)
		label.Text = "If you're reading this, you beat Joe. Don't be hard on him. He was only ever hungry. Gus"
		label.TextScaled = true
		label.TextWrapped = true
		label.TextColor3 = Color3.fromHex("#2a1d10")
		label.FontFace = Font.fromEnum(Enum.Font.PermanentMarker)
		-- (A clear margin round the writing, as every sign: shared/SignText.)
		SignText.pad(label, page.Size.X * gui.PixelsPerStud, page.Size.Y * gui.PixelsPerStud)
		label.Parent = gui
		gui.Parent = page
		SignText.centre(label)
	end
	part(f, "Pin", Vector3.new(0.18, 0.18, 0.18), base * CFrame.new(-9, 6.3, D - 0.12), "#c0392b", "SmoothPlastic", Enum.PartType.Ball)
	local stool = base * CFrame.new(-9, 0, D - 3)
	part(f, "StoolSeat", Vector3.new(0.3, 1.8, 1.8), stool * CFrame.new(0, 2.1, 0) * CFrame.Angles(0, 0, HALF_PI), "#6b4426", "Wood", Enum.PartType.Cylinder)
	for k = 0, 2 do
		local a = k / 3 * math.pi * 2
		part(f, "StoolLeg", Vector3.new(0.22, 2.1, 0.22), stool * CFrame.new(math.cos(a) * 0.6, 1, math.sin(a) * 0.6) * CFrame.Angles(math.sin(a) * 0.12, 0, -math.cos(a) * 0.12), "#5a3820", "Wood")
	end
	local lamp = part(f, "GusLantern", Vector3.new(0.7, 0.9, 0.7), stool * CFrame.new(1.6, 0.45, 0.4), "#ffcf6b", "Neon")
	part(f, "LanternCap", Vector3.new(0.9, 0.2, 0.9), stool * CFrame.new(1.6, 1, 0.4), "#2f3436", "Metal")
	local ll = Instance.new("PointLight")
	ll.Color = Color3.fromHex("#ffb04a")
	ll.Range = 10
	ll.Brightness = 0.8
	ll.Parent = lamp
	local sign = part(f, "VaultSign", Vector3.new(12, 2.2, 0.3), base * CFrame.new(0, 14.5, D - 0.2), "#3b2a1c", "WoodPlanks")
	env.sign(sign, "SEWER KING", "#ffd23f", Enum.NormalId.Front)
	for _, s in { -1, 1 } do
		local torch = part(f, "Torch", Vector3.new(0.8, 0.8, 0.8), base * CFrame.new(s * (W / 2 - 0.8), 10, D / 2), "#ff9f43", "Neon", Enum.PartType.Ball)
		part(f, "Sconce", Vector3.new(1, 1.6, 0.6), base * CFrame.new(s * (W / 2 - 0.4), 9.2, D / 2), "#2f3436", "Metal")
		local tl = Instance.new("PointLight")
		tl.Color = Color3.fromHex("#ff9f43")
		tl.Range = 26
		tl.Brightness = 1.6
		tl.Parent = torch
	end
end

local function showVault(open: boolean, now: boolean?)
	if vaultOpen == open then
		return
	end
	vaultOpen = open
	local info = if now then TweenInfo.new(0) else TweenInfo.new(2.2, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
	for _, b in vaultBars do
		TweenService:Create(b.part, info, { CFrame = b.home * (if open then CFrame.new(0, 16.5, 0) else CFrame.identity) }):Play()
		b.part.CanCollide = not open
	end
end

local function showCrown(open: boolean, now: boolean?)
	if crownOpen == open then
		return
	end
	crownOpen = open
	local info = if now then TweenInfo.new(0) else TweenInfo.new(2.4, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
	for _, b in crownBars do
		TweenService:Create(b.part, info, { CFrame = b.home * (if open then CFrame.new(0, 11.2, 0) else CFrame.identity) }):Play()
		b.part.CanCollide = not open
	end
end

-- Which part of "Down the Drain" this player's on: "first" (the valves, then Joe's first fight),
-- "pages" (Gus's lost pages: Joe's gone), "rematch" (back for the King's Crown room) or "done".
local LOG_STEP = 0
for i, s in Quests.byId.sewer.steps do
	if s.needs == Layout.LOG_KEY then
		LOG_STEP = i
	end
end
local function mode(): string
	local st = env.step()
	if st >= Quests.DONE then
		return "done"
	elseif st > LOG_STEP then
		return "rematch"
	elseif st >= LOG_STEP then
		return "pages"
	end
	return "first"
end
local function maxHits(): number
	return if round == 2 then Joe.REMATCH.hits else Joe.HITS
end

local function showLid(open: boolean)
	local l = lid
	if not l then
		return
	end
	local cf = l.home * (if open then CFrame.Angles(1.9, 0, 0) else CFrame.identity) * CFrame.new(0, 0.8, -1.7)
	TweenService:Create(l.part, TweenInfo.new(0.9, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { CFrame = cf }):Play()
end

-- Joe himself, at the heap's top.
local function joe(f: Instance)
	table.clear(bits)
	local m = Instance.new("Model")
	m.Name = "RatJoe"
	for _, p in Joe.model() do
		local pivot = Joe.PIVOTS[p.g]
		local off = CFrame.new(p.x - pivot[1], p.y - pivot[2], p.z - pivot[3]) * CFrame.Angles(p.rx or 0, p.ry or 0, p.rz or 0)
		local q: BasePart
		if p.s == "Wedge" then
			q = Instance.new("WedgePart")
		else
			local b = Instance.new("Part")
			if p.s == "Cylinder" then
				b.Shape = Enum.PartType.Cylinder
			elseif p.s == "Ball" then
				b.Shape = Enum.PartType.Ball
			end
			q = b
		end
		q.Name = p.g
		q.Anchored = true
		q.CanCollide = false
		q.CanQuery = false
		q.CanTouch = false
		q.CastShadow = true
		q.Size = Vector3.new(p.w, p.h, p.d)
		q.Color = Color3.fromHex(p.c)
		q.Material = (Enum.Material :: any)[p.m] or Enum.Material.SmoothPlastic
		q.TopSurface = Enum.SurfaceType.Smooth
		q.BottomSurface = Enum.SurfaceType.Smooth
		if p.s == "Egg" then
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = q
		end
		q.Parent = m
		table.insert(bits, { part = q, group = p.g, off = off })
	end
	-- A solid body for the cars to hit (a cylinder round his middle).
	local body = Instance.new("Part")
	body.Name = "Bulk"
	body.Shape = Enum.PartType.Cylinder
	body.Size = Vector3.new(26, 13, 13)
	body.Transparency = 1
	body.Anchored = true
	body.CanQuery = false
	body.CanTouch = false
	body.Parent = m
	table.insert(bits, { part = body, group = "bulk", off = CFrame.new(0, 13, 0) * CFrame.Angles(0, 0, HALF_PI) })
	local hl = Instance.new("Highlight")
	hl.FillColor = Color3.fromHex("#ff3b30")
	hl.FillTransparency = 1
	hl.OutlineTransparency = 1
	hl.DepthMode = Enum.HighlightDepthMode.Occluded
	hl.Parent = m
	flash = hl
	-- A name over his head.
	local tag = Instance.new("BillboardGui")
	tag.Size = UDim2.fromOffset(220, 40)
	tag.StudsOffsetWorldSpace = Vector3.new(0, 33, 0)
	tag.LightInfluence = 0
	tag.MaxDistance = 400
	tag.Adornee = body
	local label = Ui.text({ Text = Joe.NAME, TextSize = 30, TextColor3 = Color3.fromHex("#ffd23f"), Size = UDim2.fromScale(1, 1), Parent = tag })
	label.FontFace = Ui.TITLE
	tag.Parent = m
	m.Parent = f
	joeAt = CFrame.new(arena(0, 6.1, 0).Position) -- world-aligned: joeYaw is a world heading
end

-- Poses Joe: his body turned to `yaw`, bobbing, his head, arms, legs and tail moving.
local function pose(t: number, sink: number)
	local base = joeAt * CFrame.new(0, -sink, 0) * CFrame.Angles(0, joeYaw, 0)
	local breathe = math.sin(t * 2.2) * 0.25
	local swing = if throwing > 0 then throwing else 0
	local P = Joe.PIVOTS
	local poses: { [string]: CFrame } = {
		body = CFrame.new(P.body[1], P.body[2] + breathe, P.body[3]),
		head = CFrame.new(P.head[1], P.head[2] + breathe, P.head[3]) * CFrame.Angles(math.sin(t * 1.3) * 0.08, math.sin(t * 0.9) * 0.2, math.sin(t * 1.7) * 0.05),
		hat = CFrame.new(P.hat[1], P.hat[2] + breathe, P.hat[3]) * CFrame.Angles(math.sin(t * 1.3) * 0.08, math.sin(t * 0.9) * 0.2, math.sin(t * 1.7) * 0.05),
		armL = CFrame.new(P.armL[1], P.armL[2] + breathe, P.armL[3]) * CFrame.Angles(math.sin(t * 2) * 0.15, 0, math.sin(t * 1.4) * 0.1),
		-- The throwing arm: back over his shoulder, then over and down.
		armR = CFrame.new(P.armR[1], P.armR[2] + breathe, P.armR[3]) * CFrame.Angles(if swing > 0 then (-2.6 * math.sin((1 - swing / 0.8) * math.pi)) else math.sin(t * 2 + 1) * 0.15, 0, -0.1),
		legL = CFrame.new(P.legL[1], P.legL[2], P.legL[3]),
		legR = CFrame.new(P.legR[1], P.legR[2], P.legR[3]),
		tail = CFrame.new(P.tail[1], P.tail[2], P.tail[3]) * CFrame.Angles(0, math.sin(t * 1.6) * 0.35, 0),
		bulk = CFrame.identity,
	}
	for _, b in bits do
		b.part.CFrame = base * poses[b.group] * b.off
	end
end

-- ---- Bombs and bags ------------------------------------------------------------------------------

local function bomb(f: Instance, at: CFrame): { BasePart }
	local part = env.part
	local list = {}
	table.insert(list, part(f, "Bomb", Vector3.new(3.6, 3.6, 3.6), at * CFrame.new(0, 2.6, 0), "#1c1c1f", "SmoothPlastic", Enum.PartType.Ball))
	table.insert(list, part(f, "BombCap", Vector3.new(0.6, 1.4, 1.4), at * CFrame.new(0, 4.5, 0) * CFrame.Angles(0, 0, HALF_PI), "#5b6266", "Metal", Enum.PartType.Cylinder))
	table.insert(list, part(f, "Fuse", Vector3.new(0.25, 1.4, 0.25), at * CFrame.new(0.3, 5.3, 0) * CFrame.Angles(0, 0, -0.4), "#a1887f", "Fabric"))
	local spark = part(f, "Spark", Vector3.new(0.6, 0.6, 0.6), at * CFrame.new(0.6, 6.0, 0), "#ffcf5a", "Neon", Enum.PartType.Ball)
	local e = Instance.new("ParticleEmitter")
	e.Rate = 30
	e.Lifetime = NumberRange.new(0.2, 0.5)
	e.Speed = NumberRange.new(3, 7)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0) })
	e.Color = ColorSequence.new(Color3.fromHex("#ffcf5a"), Color3.fromHex("#ff6a00"))
	e.LightEmission = 1
	e.Parent = spark
	table.insert(list, spark)
	-- A white skull-and-crossbones-free warning stripe: a bright band round the middle.
	table.insert(list, part(f, "Band", Vector3.new(0.5, 3.75, 3.75), at * CFrame.new(0, 2.6, 0), "#ff9f1a", "Neon", Enum.PartType.Cylinder))
	return list
end

local function padAt(k: number): CFrame
	local a = Layout.LIFT_A + math.pi / 6 + (k - 1) * math.pi / 3
	local x, z = local_(a, Layout.RING)
	return arena(x, 0, z)
end

local function pads_(f: Instance)
	table.clear(pads)
	for k = 1, 6 do
		local at = padAt(k)
		local ring = env.part(f, "Pad", Vector3.new(0.12, 11, 11), at * CFrame.new(0, 0.06, 0) * CFrame.Angles(0, 0, HALF_PI), "#ff9f1a", "Neon", Enum.PartType.Cylinder)
		ring.Transparency = 0.35
		env.part(f, "PadInner", Vector3.new(0.14, 8.6, 8.6), at * CFrame.new(0, 0.07, 0) * CFrame.Angles(0, 0, HALF_PI), "#3a2a1a", "SmoothPlastic", Enum.PartType.Cylinder)
		local light = Instance.new("PointLight")
		light.Color = Color3.fromHex("#ffb347")
		light.Range = 14
		light.Brightness = 1.2
		light.Parent = ring
		table.insert(pads, { at = at.Position, bomb = bomb(f, at), ring = ring, back = 0 })
	end
end

local function bag(f: Instance): { BasePart }
	local part = env.part
	local list = {}
	local b = part(f, "Bag", Vector3.new(3.4, 3, 3.4), CFrame.identity, "#1f2421", "SmoothPlastic")
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = b
	b.Reflectance = 0.08
	table.insert(list, b)
	table.insert(list, part(f, "Knot", Vector3.new(1.0, 1.0, 1.0), CFrame.identity, "#2c332f", "SmoothPlastic", Enum.PartType.Ball))
	return list
end

-- ---- The screen: Joe's health ------------------------------------------------------------------

-- Joe's health: a card at the top of the HUD's top-centre stack (client/RacewayHud.layout puts the
-- Side Quest cards and the Grand Prix banner under it, so nothing up there overlaps).
local function screen()
	local hud = Players.LocalPlayer:WaitForChild("PlayerGui"):WaitForChild("Cartopia")
	local hudRoot = hud:WaitForChild("Root") :: Frame
	local shadow, face = Ui.shadowed({ Name = "RatJoeBar", ZIndex = 20, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 124), Size = UDim2.fromOffset(360, 74) }, { radius = 14, stroke = 2.5, drop = 3, colors = "navy" })
	Ui.text({ Text = Joe.NAME, TextSize = 24, Position = UDim2.fromOffset(14, 6), Size = UDim2.new(1, -28, 0, 28), TextColor3 = Color3.fromHex("#ffd23f"), Stroke = 2, Shadow = 2, ZIndex = 21, Parent = face })
	local back = Ui.new("Frame", { Position = UDim2.fromOffset(16, 40), Size = UDim2.new(1, -32, 0, 20), BackgroundColor3 = Color3.fromHex("#1b1b24"), BorderSizePixel = 0, ZIndex = 21, Parent = face }, { Ui.corner(10), Ui.stroke(3, Color3.fromHex("#0d0d12")) })
	local f = Ui.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 22, Parent = back }, { Ui.corner(10) })
	Ui.new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromHex("#ff6b5a"), Color3.fromHex("#c62828")), Parent = f })
	-- The flood (the rematch only): a thin water gauge under his health.
	local wb = Ui.new("Frame", { Name = "Flood", Visible = false, Position = UDim2.fromOffset(46, 68), Size = UDim2.new(1, -62, 0, 12), BackgroundColor3 = Color3.fromHex("#1b1b24"), BorderSizePixel = 0, ZIndex = 21, Parent = face }, { Ui.corner(6), Ui.stroke(2, Color3.fromHex("#0d0d12")) })
	local wf = Ui.new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 22, Parent = wb }, { Ui.corner(6) })
	Ui.new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromHex("#6fd3ff"), Color3.fromHex("#1f7fbf")), Parent = wf })
	Ui.text({ Name = "FloodIcon", Text = "💧", TextSize = 18, Position = UDim2.fromOffset(-30, -5), Size = UDim2.fromOffset(24, 22), ZIndex = 22, Parent = wb })
	barHome = hudRoot
	bar = shadow
	fill = f
	waterBack = wb
	waterFill = wf
end

-- Shows or hides the card (in the stack only while it's up).
local function showBar(on: boolean)
	local b = bar
	if not b then
		return
	end
	local want = if on then barHome else nil
	local tall = round == 2
	local wb = waterBack
	if wb then
		wb.Visible = tall
	end
	local h = if tall then 90 else 74
	if b.Parent ~= want or b.Size.Y.Offset ~= h then
		b.Size = UDim2.fromOffset(360, h)
		b.Parent = want
		RacewayHud.layout()
	end
end

local function showHealth()
	local f = fill
	if f then
		TweenService:Create(f, TweenInfo.new(0.35, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Size = UDim2.fromScale(math.max(0, 1 - hits / maxHits()), 1) }):Play()
	end
end

-- ---- The fight ----------------------------------------------------------------------------------

local function carPos(): (Vector3?, Vector3)
	local character = Players.LocalPlayer.Character
	local r = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not r then
		return nil, Vector3.zero
	end
	return r.Position, r.AssemblyLinearVelocity
end

local function boom(at: Vector3, big: boolean)
	local e = Instance.new("Explosion")
	e.BlastPressure = 0
	e.BlastRadius = 0
	e.DestroyJointRadiusPercent = 0
	e.ExplosionType = Enum.ExplosionType.NoCraters
	e.Position = at
	e.Visible = true
	e.Parent = workspace
	Sfx.play(if big then "arcade-crash" else "arcade-bump", { volume = 1 })
end

local function hitJoe()
	hits += 1
	showHealth()
	CarDrive.shake(0.4)
	local hl = flash
	if hl then
		hl.FillTransparency = 0.35
		task.delay(0.25, function()
			if flash == hl then
				hl.FillTransparency = 1
			end
		end)
	end
	if hits >= maxHits() then
		fighting = false
		fleeing = 0
		Sfx.play("rescue-fanfare-big", { volume = 0.9 })
		if round == 2 then
			beaten2 = true
			env.say("Rat Joe's beaten for good! The King's Crown room is open", 6)
			showCrown(true)
		else
			beaten = true
			env.say("Rat Joe ran off! His vault is open", 6)
			showVault(true)
		end
	else
		local left = maxHits() - hits
		env.say(if left == 1 then "One more hit!" else `{left} more hits!`, 2.5)
	end
end

-- How high the flood stands over the floor now (0 out of the rematch).
local function waterTop(): number
	return math.clamp(floodT / Joe.REMATCH.flood, 0, 1) * Joe.REMATCH.floodH
end

local function throwBags(now: number)
	local p, v = carPos()
	if not p then
		return
	end
	local ph = if round == 2 then Joe.rematchPhase(hits) else Joe.phase(hits)
	throwing = 0.8
	Sfx.play("snow-throw", { volume = 0.8, speed = 0.7 })
	for k = 1, ph.bags do
		local tx, tz = Joe.aim(p.X, p.Z, v.X, v.Z, ph.flight, k, ph.bags)
		-- Keep it on the floor inside the hall.
		local c = frame.Position
		local off = Vector3.new(tx - c.X, 0, tz - c.Z)
		if off.Magnitude > R - 10 then
			off = off.Unit * (R - 10)
		end
		local to = Vector3.new(c.X + off.X, Layout.ARENA_Y + 1.4, c.Z + off.Z)
		local from = (joeAt * CFrame.Angles(0, joeYaw, 0) * CFrame.new(-8, 20, 3)).Position
		local f = root :: Folder
		local wy = waterTop()
		local ring = env.part(f, "Landing", Vector3.new(0.1, Joe.BAG_HIT * 2, Joe.BAG_HIT * 2), CFrame.new(to.X, Layout.ARENA_Y + 0.08 + wy, to.Z) * CFrame.Angles(0, 0, HALF_PI), "#ff3b30", "Neon", Enum.PartType.Cylinder)
		ring.Transparency = 0.55
		local inner = env.part(ring, "LandingInner", Vector3.new(0.12, Joe.BAG_HIT * 2 - 1.6, Joe.BAG_HIT * 2 - 1.6), CFrame.new(to.X, Layout.ARENA_Y + 0.09 + wy, to.Z) * CFrame.Angles(0, 0, HALF_PI), "#2a0e0e", "SmoothPlastic", Enum.PartType.Cylinder)
		inner.Transparency = 0.5
		task.delay((k - 1) * 0.12, function()
			if root then
				table.insert(flying, { parts = bag(f), from = from, to = to, t = 0, len = ph.flight, kind = "bag", ring = ring })
			end
		end)
	end
	nextThrow = now + ph.every
end

-- The cistern filled before Joe was beaten (the rematch): he heals, the bags in the air drop, the
-- water drains and he comes again.
local function flooded()
	fighting = false
	hits = 0
	floodWarn = 0
	showHealth()
	for k = #flying, 1, -1 do
		local fl = flying[k]
		if fl.kind == "bag" then
			for _, part in fl.parts do
				part:Destroy()
			end
			if fl.ring then
				fl.ring:Destroy()
			end
			table.remove(flying, k)
		end
	end
	Sfx.play("arcade-bump", { volume = 0.6, speed = 0.6 })
	env.say("Flooded out! Joe's healed up. The water drains, and here he comes again...", 5)
	task.delay(6, function()
		if root and round == 2 and not beaten2 and not fighting then
			fighting = true
			nextThrow = os.clock() + 3
			env.say("RAT JOE! Drift through the bombs, quick!", 3)
		end
	end)
end

-- Joe back on his heap (the rematch, after he ran off down his drain).
local function wake()
	for _, b in bits do
		b.part.Transparency = if b.group == "bulk" then 1 else 0
		b.part.CanCollide = b.group == "bulk"
	end
	fleeing = -1
	pose(os.clock(), 0)
end

local function step(dt: number)
	local now = os.clock()
	local t = now
	-- Joe turns to face your car.
	local p = carPos()
	if p and fleeing < 0 then
		local d = p - joeAt.Position
		local want = math.atan2(d.X, d.Z)
		local diff = (want - joeYaw + math.pi) % (2 * math.pi) - math.pi
		joeYaw += diff * math.min(1, dt * 3)
	end
	if throwing > 0 then
		throwing = math.max(0, throwing - dt)
	end
	local sink = 0
	if fleeing >= 0 then
		fleeing += dt
		joeYaw += dt * 9 * math.max(0, 1 - fleeing / 2)
		sink = math.max(0, fleeing - 0.8) ^ 2 * 14
		if sink > 40 then
			for _, b in bits do
				b.part.Transparency = 1
				-- (His solid middle goes with him: no invisible wall where he stood.)
				b.part.CanCollide = false
			end
		end
	end
	if sink <= 40 then
		pose(t, sink)
	end
	-- The fight runs while you're in your car, in the hall.
	local driving = CarDrive.isActive()
	showBar(fighting or (fleeing >= 0 and fleeing < 3) or (round == 2 and not drained and not beaten2))
	-- The flood (the rematch): rises while you fight; full before he's beaten, he heals and it drains.
	local wpart = water
	if wpart then
		if round == 2 and fighting then
			floodT += dt
			drained = false
		elseif not drained then
			floodT = math.max(0, floodT - dt * Joe.REMATCH.flood / 4)
			if floodT <= 0 then
				drained = true
			end
		end
		local level = math.clamp(floodT / Joe.REMATCH.flood, 0, 1)
		wpart.CFrame = arena(0, -0.3 + level * Joe.REMATCH.floodH, 0) * CFrame.Angles(0, 0, HALF_PI)
		wpart.Transparency = if level <= 0.002 then 1 else 0.3
		local wf = waterFill
		if wf then
			wf.Size = UDim2.fromScale(level, 1)
		end
		if round == 2 and fighting then
			if level >= 0.8 and floodWarn < 2 then
				floodWarn = 2
				env.say("Nearly flooded! Hurry!", 3)
			elseif level >= 0.5 and floodWarn < 1 then
				floodWarn = 1
				env.say("The water's rising! Hit him faster", 3)
			end
			if level >= 1 then
				flooded()
			end
		end
	end
	if fighting and driving and p then
		if now >= nextThrow then
			throwBags(now)
		end
		-- Bombs: drift through a pad's bomb and it flies at Joe.
		for _, pad in pads do
			if pad.back > 0 then
				pad.back -= dt
				if pad.back <= 0 then
					for _, b in pad.bomb do
						b.Transparency = 0
						local sparks = b:FindFirstChildOfClass("ParticleEmitter")
						if sparks then
							sparks.Enabled = true
						end
					end
					pad.ring.Transparency = 0.35
				end
				continue
			end
			local near = (Vector2.new(p.X - pad.at.X, p.Z - pad.at.Z)).Magnitude < Joe.PAD_REACH
			if near then
				if CarDrive.drifting() then
					pad.back = Joe.PAD_BACK
					pad.ring.Transparency = 0.85
					for _, b in pad.bomb do
						b.Transparency = 1
						local sparks = b:FindFirstChildOfClass("ParticleEmitter")
						if sparks then
							sparks.Enabled = false
						end
					end
					local list = bomb(root :: Folder, CFrame.new(pad.at))
					table.insert(flying, { parts = list, from = pad.at + Vector3.new(0, 3, 0), to = (joeAt * CFrame.new(0, 13, 0)).Position, t = 0, len = Joe.BOMB_FLIGHT, kind = "bomb" })
					Sfx.play("stunt-trick", { volume = 0.9 })
				elseif now - hintAt > 3 then
					hintAt = now
					env.say("Drift through the bomb! Hold Space (DRIFT on a phone)", 3)
				end
			end
		end
	elseif fighting and not driving and p and now - hintAt > 5 and Layout.inArena(p.X, p.Y, p.Z) then
		hintAt = now
		env.say("Get in your car! Press V (or the car button)", 4)
	end
	-- Things in the air.
	for k = #flying, 1, -1 do
		local fl = flying[k]
		fl.t += dt / fl.len
		local u = math.min(1, fl.t)
		local span = (fl.to - fl.from).Magnitude
		local pos = fl.from:Lerp(fl.to, u) + Vector3.new(0, Joe.lob(u, span), 0)
		local spin = CFrame.Angles(u * 6, u * 4, 0)
		for i, part in fl.parts do
			local off = if fl.kind == "bag" and i == 2 then CFrame.new(0, 1.6, 0) else CFrame.identity
			if fl.kind == "bomb" then
				off = (if i == 1 or i == 5 then CFrame.identity elseif i == 2 then CFrame.new(0, 1.9, 0) elseif i == 3 then CFrame.new(0.3, 2.7, 0) else CFrame.new(0.6, 3.4, 0))
			end
			part.CFrame = CFrame.new(pos) * spin * off
		end
		if fl.t >= 1 then
			table.remove(flying, k)
			for _, part in fl.parts do
				part:Destroy()
			end
			if fl.ring then
				fl.ring:Destroy()
			end
			if fl.kind == "bomb" then
				boom(fl.to, true)
				if fighting then
					hitJoe()
				end
			else
				boom(fl.to, false)
				-- A splat left on the floor for a while.
				local splat = env.part(root :: Folder, "Splat", Vector3.new(0.08, 9, 7), CFrame.new(fl.to.X, Layout.ARENA_Y + 0.05 + waterTop(), fl.to.Z) * CFrame.Angles(0, math.random() * 6, HALF_PI), "#3a4a2a", "Glass", Enum.PartType.Cylinder)
				splat.Transparency = 0.2
				task.delay(4, function()
					splat:Destroy()
				end)
				local cp = carPos()
				if cp and driving and Joe.caught(cp.X, cp.Z, fl.to.X, fl.to.Z) then
					local away = Vector3.new(cp.X - fl.to.X, 0, cp.Z - fl.to.Z)
					away = if away.Magnitude > 0.1 then away.Unit else Vector3.new(1, 0, 0)
					CarDrive.knock(away.X * 34, away.Z * 34)
					CarDrive.setSpeed(CarDrive.speed() * 0.25)
					CarDrive.shake(1)
					env.say("Splat! Watch the red rings", 2.5)
				end
			end
		end
	end
	-- Pads glow and their bombs bob.
	for k, pad in pads do
		if pad.back <= 0 then
			local bob = math.sin(t * 3 + k) * 0.35
			local at = CFrame.new(pad.at) * CFrame.Angles(0, t * 0.8 + k, 0)
			local offs = { CFrame.new(0, 2.6 + bob, 0), CFrame.new(0, 4.5 + bob, 0) * CFrame.Angles(0, 0, HALF_PI), CFrame.new(0.3, 5.3 + bob, 0) * CFrame.Angles(0, 0, -0.4), CFrame.new(0.6, 6.0 + bob, 0), CFrame.new(0, 2.6 + bob, 0) }
			for i, b in pad.bomb do
				b.CFrame = at * offs[i]
			end
		end
	end
end

-- ---- Entry points (client/Sewer) ---------------------------------------------------------------

-- Builds the cistern into `f` (env: client/Sewer's helpers).
function RatJoe.build(f: Folder, helpers: any)
	env = helpers
	root = f
	local c = Layout.ARENA
	frame = CFrame.new(c.x, c.y, c.z) * CFrame.Angles(0, Metro.YAW, 0)
	-- (Angles(0, YAW) turns +x to city +u and +z to city +v. shared/Sewer's arena angle a is
	-- measured from +u toward +v, so its point is (cos a, sin a) here.)
	hall(f)
	deck(f)
	vault(f)
	pads_(f)
	joe(f)
	hits = 0
	fleeing = -1
	vaultOpen = false
	crownOpen = false
	floodT = 0
	drained = true
	-- The flood's water: a sheet across the hall's floor, hidden till it rises.
	local w = env.part(f, "Flood", Vector3.new(0.4, R * 2 - 1, R * 2 - 1), arena(0, -0.3, 0) * CFrame.Angles(0, 0, HALF_PI), "#3d6a5a", "Glass", Enum.PartType.Cylinder)
	w.Transparency = 1
	water = w
	local m = mode()
	round = if m == "rematch" then 2 else 1
	local done = m == "done"
	showVault(beaten or m ~= "first", true)
	showCrown(beaten2 or done, true)
	if done then
		task.defer(showLid, true)
	end
	local present = (m == "first" and not beaten) or (m == "rematch" and not beaten2)
	if not present then
		for _, b in bits do
			b.part.Transparency = 1
			b.part.CanCollide = false
		end
		fleeing = 99
	else
		-- Stood on his heap at once (the parts start at the world's middle until posed).
		pose(os.clock(), 0)
	end
	if not bar then
		screen()
	end
	if conn then
		conn:Disconnect()
	end
	conn = RunService.Heartbeat:Connect(step)
	env.onStep(function(before: number, now: number)
		if before < Quests.DONE and now >= Quests.DONE and root == f then
			showLid(true)
		end
	end)
end

-- You've come down into the hall: Joe wakes, your car is called down.
function RatJoe.enter()
	if not root then
		return
	end
	local m = mode()
	local want = if m == "first" and not beaten then 1 elseif m == "rematch" and not beaten2 then 2 else 0
	if want == 0 then
		return
	end
	if not fighting then
		round = want
		if want == 2 and fleeing >= 0 then
			wake()
		end
		fighting = true
		hits = 0
		floodT = 0
		floodWarn = 0
		showHealth()
		nextThrow = os.clock() + 4
		env.say(if want == 2 then "RAT JOE IS BACK! Beat him before the cistern floods" else "RAT JOE! Drift through the bombs to hit him", 4)
		Sfx.play("event-bell", { volume = 0.8 })
		-- Your car comes down the cargo lift with you.
		task.delay(1.2, function()
			if not CarDrive.isActive() then
				local ok, GetIn = pcall(function()
					return require(script.Parent.GetIn) :: any
				end)
				if ok and GetIn.canCall() then
					GetIn.call()
				end
			end
		end)
	end
end

function RatJoe.leave()
	if conn then
		conn:Disconnect()
		conn = nil
	end
	fighting = false
	for _, fl in flying do
		for _, part in fl.parts do
			part:Destroy()
		end
	end
	table.clear(flying)
	table.clear(bits)
	table.clear(pads)
	table.clear(vaultBars)
	table.clear(crownBars)
	water = nil
	floodT = 0
	drained = true
	lid = nil
	flash = nil
	root = nil
	showBar(false)
end

return RatJoe
