--!strict
-- Repaving worn stretches of the player's town roads (shared/RoadCare has how they wear, server/RoadCare
-- keeps it). From above, one bubble over a worn stretch, "🚧 Repave"; tapping it, or any worn stretch,
-- opens the menu (Panels/Repave). REPAVE sends a road crew over that stretch, REPAVE ALL over every
-- worn one (three crews nearest the middle of the view; further ones are simply done). It's free.
--
-- The crew: cones at the corners, a yellow roller in each lane rolling fresh black asphalt out behind
-- it, steam coming off; then the paint is bright again. Traffic waits at both ends meanwhile. All of
-- it on this player's screen only. A stretch keeps its old wear till the crew has been over it: its
-- model holds the old words in TileWas (client/TownDetail draws those while they're there).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local store = require(Shared:WaitForChild("Game").store) :: any
local data = require(Shared.Game.data) :: any
local Rules = require(Shared:WaitForChild("RoadCare")) :: any
local FlatPaint = require(Shared:WaitForChild("FlatPaint")) :: any
local RoadDetail = require(Shared:WaitForChild("RoadDetail")) :: any
local Tutorial = require(Shared:WaitForChild("Tutorial")) :: any
local BubbleRow = require(script.Parent.BubbleRow)
local HudClear = require(script.Parent.HudClear)
local Placement = require(script.Parent.Placement) :: any
local Sfx = require(script.Parent.Sounds.Sfx) :: any
local TapPop = require(script.Parent.TapPop)
local Town = require(script.Parent.Town)
local TownCamera = require(script.Parent.TownCamera) :: any
local TownDetail = require(script.Parent.TownDetail) :: any
local TownLife = require(script.Parent.TownLife) :: any
local Ui = require(script.Parent.Ui) :: any

local RoadCare = {}

local CREWS = 3
local ROLL = 2.8 -- seconds from end to end
local H = 26

-- ---- Which stretches ---------------------------------------------------------------------------

type Stretch = { key: string, model: Model, tile: any, road: BasePart }

-- The town's worn stretches, or only the one at `key`. Ones a crew is on don't count.
function RoadCare.worn(key: string?): { Stretch }
	local out = {}
	local f = Town.folder()
	local roads = f and f:FindFirstChild("Roads")
	for _, m in if roads then roads:GetChildren() else {} do
		local words, k, road = m:GetAttribute("Tile"), m:GetAttribute("Key"), m:FindFirstChild("Asphalt")
		if type(words) ~= "string" or type(k) ~= "string" or not road or (key and k ~= key) or m:GetAttribute("TileWas") then
			continue
		end
		local tile = RoadDetail.read(words)
		if tile and tile.look == Rules.WORN then
			table.insert(out, { key = k, model = m :: Model, tile = tile, road = road :: BasePart })
		end
	end
	return out
end

-- The one the bubble goes over: the one with the most room round it, so it isn't among the buildings'
-- own bubbles. The same one each time.
local function clearest(list: { Stretch }, buildings: { any }): Stretch?
	local best: Stretch?, room: number = nil, -1
	for _, s in list do
		local near = math.huge
		for _, b in buildings do
			if b.x and b.z then
				near = math.min(near, math.max(math.abs(b.x - s.tile.x), math.abs(b.z - s.tile.z)))
			end
		end
		near = math.min(near, 4)
		if near > room or (near == room and best and s.key < best.key) then
			best, room = s, near
		end
	end
	return best
end

-- ---- The crew ----------------------------------------------------------------------------------

type Bit = { part: BasePart, at: CFrame, size: Vector3 }

local YELLOW, DARK, STEEL = "#f5b31a", "#262b30", "#98a2a9"

local function bit(list: { Bit }, parent: Instance, name: string, shape: Enum.PartType?, at: CFrame, size: Vector3, colour: string, material: Enum.Material?)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Shape = shape or Enum.PartType.Block
	p.Size, p.Color, p.Material = size, Color3.fromHex(colour), material or Enum.Material.SmoothPlastic
	p.Parent = parent
	table.insert(list, { part = p, at = at, size = size })
end

local function at(x: number, y: number, z: number): CFrame
	return CFrame.new(x, y, z)
end
local CYL = Enum.PartType.Cylinder
local ACROSS, UP = CFrame.Angles(0, math.pi / 2, 0), CFrame.Angles(0, 0, math.pi / 2)

-- A tandem roller, driving towards +x, on the ground at 0: two polished drums in yellow forks, a
-- rounded bonnet with louvres, and a glazed cab with its seat and wheel inside.
local function roller(parent: Instance): { Bit }
	local b: { Bit } = {}
	local GOLD, SHADE, GLASS = YELLOW, "#d3930f", "#9cc4d6"
	for _, e in { -1, 1 } do
		local x = e * 2.35
		bit(b, parent, "RollerDrum", CYL, at(x, 1.15, 0) * ACROSS, Vector3.new(3.9, 2.3, 2.3), STEEL, Enum.Material.Metal)
		bit(b, parent, "RollerRim", CYL, at(x, 1.15, 0) * ACROSS, Vector3.new(3.94, 1.96, 1.96), "#59636b", Enum.Material.Metal)
		bit(b, parent, "RollerDish", CYL, at(x, 1.15, 0) * ACROSS, Vector3.new(3.98, 1.1, 1.1), "#7d8890", Enum.Material.Metal)
		for _, s in { -1, 1 } do
			-- (The fork: a round boss on the axle and an arm up to the crosspiece.)
			bit(b, parent, "RollerBoss", CYL, at(x, 1.15, s * 2.1) * ACROSS, Vector3.new(0.26, 0.8, 0.8), GOLD)
			bit(b, parent, "RollerArm", nil, at(x - e * 0.1, 1.85, s * 2.1), Vector3.new(0.62, 1.4, 0.24), GOLD)
			bit(b, parent, "RollerBolt", CYL, at(x, 1.15, s * 2.25) * ACROSS, Vector3.new(0.08, 0.36, 0.36), DARK, Enum.Material.Metal)
		end
		bit(b, parent, "RollerBar", nil, at(x - e * 0.1, 2.48, 0), Vector3.new(1.5, 0.22, 4.44), SHADE)
		-- (The scraper that keeps the drum clean.)
		bit(b, parent, "RollerScraper", nil, at(x - e * 1.22, 1.5, 0), Vector3.new(0.1, 0.5, 3.7), DARK)
	end
	bit(b, parent, "RollerFrame", nil, at(0, 1.8, 0), Vector3.new(2.1, 1.1, 2.7), DARK)
	for _, s in { -1, 1 } do
		bit(b, parent, "RollerStep", nil, at(-0.3, 1.5, s * 1.6), Vector3.new(1.1, 0.12, 0.6), DARK, Enum.Material.DiamondPlate)
	end
	-- The bonnet: its nose and its top edge rounded.
	bit(b, parent, "RollerHood", nil, at(1.72, 2.95, 0), Vector3.new(2.24, 0.9, 3.2), GOLD)
	bit(b, parent, "RollerHoodTop", nil, at(1.5, 3.5, 0), Vector3.new(1.8, 0.56, 3.2), GOLD)
	bit(b, parent, "RollerNose", CYL, at(2.4, 3.28, 0) * ACROSS, Vector3.new(3.2, 1, 1), GOLD)
	bit(b, parent, "RollerChin", nil, at(2.86, 2.86, 0), Vector3.new(0.08, 0.72, 3.2), GOLD)
	bit(b, parent, "RollerGrille", nil, at(2.9, 2.84, 0), Vector3.new(0.06, 0.52, 1.7), DARK)
	for i = -1, 1 do
		bit(b, parent, "RollerSlat", nil, at(2.94, 2.84 + i * 0.16, 0), Vector3.new(0.04, 0.05, 1.6), "#4b545b")
	end
	for _, s in { -1, 1 } do
		bit(b, parent, "RollerLampRim", CYL, at(2.9, 2.88, s * 1.25), Vector3.new(0.12, 0.46, 0.46), DARK)
		bit(b, parent, "RollerLamp", CYL, at(2.95, 2.88, s * 1.25), Vector3.new(0.08, 0.34, 0.34), "#fdf6d8")
		for i = 0, 3 do
			bit(b, parent, "RollerLouvre", nil, at(1.1 + i * 0.3, 3.08, s * 1.61), Vector3.new(0.13, 0.7, 0.04), DARK)
		end
	end
	-- The tank behind the cab: its back, lamps and the black and yellow bar.
	bit(b, parent, "RollerDeck", nil, at(-2.1, 2.95, 0), Vector3.new(1.7, 0.9, 3.2), GOLD)
	bit(b, parent, "RollerDeckEdge", CYL, at(-2.72, 3.24, 0) * ACROSS, Vector3.new(3.2, 0.5, 0.5), GOLD)
	bit(b, parent, "RollerCap", CYL, at(-2.1, 3.46, 0.9) * UP, Vector3.new(0.14, 0.5, 0.5), DARK)
	for i = 0, 7 do
		bit(b, parent, "RollerStripe", nil, at(-2.98, 2.66, -1.4 + i * 0.4), Vector3.new(0.06, 0.24, 0.4), if i % 2 == 0 then DARK else GOLD)
	end
	for _, s in { -1, 1 } do
		bit(b, parent, "RollerTail", nil, at(-2.98, 2.98, s * 1.3), Vector3.new(0.08, 0.26, 0.42), "#c62828")
	end
	-- The cab.
	bit(b, parent, "RollerCabFloor", nil, at(-0.35, 2.7, 0), Vector3.new(2, 0.9, 2.9), GOLD)
	bit(b, parent, "RollerSeat", nil, at(-0.75, 3.3, 0), Vector3.new(0.8, 0.3, 0.9), DARK)
	bit(b, parent, "RollerSeatBack", nil, at(-1.1, 3.85, 0), Vector3.new(0.2, 1, 0.9), DARK)
	bit(b, parent, "RollerColumn", nil, at(0.3, 3.45, 0), Vector3.new(0.14, 0.7, 0.14), DARK)
	bit(b, parent, "RollerWheel", CYL, at(0.25, 3.85, 0) * CFrame.Angles(0, 0, math.rad(65)), Vector3.new(0.08, 0.7, 0.7), DARK)
	local glass = #b + 1
	bit(b, parent, "RollerCab", nil, at(-0.35, 4.1, 0), Vector3.new(1.9, 1.96, 2.8), GLASS, Enum.Material.Glass)
	b[glass].part.Transparency = 0.55
	for _, x in { -1.28, 0.58 } do
		for _, z in { -1.38, 1.38 } do
			bit(b, parent, "RollerPost", nil, at(x, 4.1, z), Vector3.new(0.16, 2, 0.16), DARK)
		end
	end
	bit(b, parent, "RollerRoof", nil, at(-0.35, 5.18, 0), Vector3.new(2.5, 0.2, 3.3), GOLD)
	bit(b, parent, "RollerRoofTop", nil, at(-0.35, 5.33, 0), Vector3.new(2.1, 0.14, 2.9), GOLD)
	for _, s in { -1, 1 } do
		bit(b, parent, "RollerWorkLamp", nil, at(0.94, 5.02, s * 1.1), Vector3.new(0.16, 0.2, 0.4), "#fdf6d8")
	end
	bit(b, parent, "RollerBeaconFoot", CYL, at(-0.9, 5.44, 0.9) * UP, Vector3.new(0.1, 0.5, 0.5), DARK)
	bit(b, parent, "RollerBeacon", CYL, at(-0.9, 5.62, 0.9) * UP, Vector3.new(0.3, 0.38, 0.38), "#ff9800")
	bit(b, parent, "RollerPipe", CYL, at(1.2, 4.1, 1.15) * UP, Vector3.new(0.8, 0.22, 0.22), DARK, Enum.Material.Metal)
	return b
end

local function cone(parent: Instance): { Bit }
	local b: { Bit } = {}
	bit(b, parent, "ConeBase", nil, at(0, 0.07, 0), Vector3.new(1.2, 0.14, 1.2), DARK)
	for i = 0, 7 do
		local w = 0.86 - i * 0.082
		bit(b, parent, "ConeBody" .. i, CYL, at(0, 0.24 + i * 0.2, 0) * UP, Vector3.new(0.2, w, w), if i == 3 or i == 4 then "#ffffff" else "#ff6d00")
	end
	return b
end

local function pose(list: { Bit }, cf: CFrame, k: number)
	for _, b in list do
		b.part.Size = b.size * math.max(k, 0.02)
		b.part.CFrame = cf * CFrame.new(b.at.Position * k) * b.at.Rotation
	end
end

-- Grows in with a little spring, 0 to 1.
local function grow(t: number): number
	local x = math.clamp(t, 0, 1) - 1
	return 1 + 2.7 * x ^ 3 + 1.7 * x ^ 2
end

local steam = Instance.new("ParticleEmitter")
steam.Name = "Steam"
steam.Texture = "rbxasset://textures/particles/smoke_main.dds"
steam.Color = ColorSequence.new(Color3.fromHex("#e9edf0"))
steam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.78), NumberSequenceKeypoint.new(1, 1) })
steam.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 4) })
steam.Lifetime = NumberRange.new(1, 1.6)
steam.Rate = 14
steam.Speed = NumberRange.new(1.2, 2.2)
steam.SpreadAngle = Vector2.new(12, 12)
steam.EmissionDirection = Enum.NormalId.Top
steam.Rotation = NumberRange.new(0, 360)
steam.LightInfluence = 1

-- A crew's whole visit, worked out from the time alone. `done` once the stretch is fresh underneath.
type Crew = { key: string, folder: Folder, step: (t: number) -> (), swap: () -> (), ends: number, swapAt: number, t: number, swapped: boolean, centre: Vector3, began: boolean }

local HALF = 10 -- studs from a stretch's middle to its end

function RoadCare.crew(s: Stretch, parent: Instance): Crew
	local folder = Instance.new("Folder")
	folder.Name = "RoadCrew"
	folder.Parent = parent
	local arms = s.tile.arms
	local straightZ = (arms[3] or arms[4]) and not arms[1] and not arms[2]
	local p = s.road.CFrame.Position
	local top = p.Y + s.road.Size.Y / 2
	local base = CFrame.new(p.X, top, p.Z) * (if straightZ then CFrame.Angles(0, math.pi / 2, 0) else CFrame.identity)
	local cones = {}
	for _, x in { -8.9, 8.9 } do
		for _, z in { -4.9, 4.9 } do
			table.insert(cones, { bits = cone(folder), cf = base * CFrame.new(x, 0, z) })
		end
	end
	-- One roller a lane, each going its lane's way, the second a little behind.
	local lanes = {}
	for i, side in { 1, -1 } do
		local strip = Instance.new("Part")
		strip.Name = "FreshAsphalt"
		strip.Anchored, strip.CanCollide, strip.CanQuery, strip.CanTouch, strip.CastShadow = true, false, false, false, false
		strip.Material = s.road.Material
		-- (As dark as tools/auratex/road.mjs's `roadfresh` comes out over this road.)
		strip.Color = Color3.new(s.road.Color.R * 0.34, s.road.Color.G * 0.34, s.road.Color.B * 0.35)
		strip.Transparency = 1
		strip.Parent = folder
		local machine = roller(folder)
		local puff = steam:Clone()
		puff.Enabled = false
		puff.Parent = strip
		table.insert(lanes, { strip = strip, machine = machine, puff = puff, side = side, late = (i - 1) * 0.35 })
	end
	-- (A strip reaches from the middle to the kerb; its top is over the paint and the wear.)
	local WIDE = 5.68
	local IN, GO = 0.3, 0.35
	local finish = GO + 0.35 + ROLL
	local FROM, TO = -HALF + 3.4, HALF - 3.4
	local function step(t: number)
		for i, c in cones do
			local k = if t < finish then grow((t - (i - 1) * 0.05) / IN) else 1 - math.clamp((t - finish - 0.15) / 0.2, 0, 1)
			pose(c.bits, c.cf, k)
		end
		-- (Over the paint, which stands prouder the further off it is: shared/FlatPaint.)
		local near = FlatPaint.share((workspace.CurrentCamera.CFrame.Position - p).Magnitude)
		local up = 0.055 * (near + TownDetail.LIFT * (1 - near))
		for _, l in lanes do
			local u = math.clamp((t - GO - l.late) / ROLL, 0, 1)
			local e = if u < 0.5 then 2 * u * u else 1 - 2 * (1 - u) ^ 2
			e = e * 0.35 + u * 0.65
			local x = FROM + (TO - FROM) * e
			local k = if t < finish then grow((t - l.late) / IN) else 1 - math.clamp((t - finish) / 0.22, 0, 1)
			local cf = base * CFrame.Angles(0, if l.side > 0 then 0 else math.pi, 0)
			pose(l.machine, cf * CFrame.new(x, 0.05, WIDE / 2), k)
			-- Laid from this end to under the front drum (all of it, once it's across).
			local head = x + 2.3 + 1.1 * e
			local len = math.max(head + HALF, 0.05)
			local laid = grow((t - l.late) / IN)
			if u <= 0 then
				len *= math.clamp(laid, 0.01, 1)
			end
			l.strip.Size = Vector3.new(len, 0.02, WIDE)
			l.strip.CFrame = cf * CFrame.new(-HALF + len / 2, up, WIDE / 2)
			l.strip.Transparency = if t <= l.late then 1 else math.clamp((t - finish - 0.5) / 0.35, 0, 1)
			l.puff.Enabled = u > 0 and u < 1
		end
	end
	return { key = s.key, folder = folder, step = step, swapAt = finish + 0.05, ends = finish + 2, t = 0, swapped = false, centre = p, began = false, swap = function()
		if s.model.Parent then
			s.model:SetAttribute("TileWas", nil)
		end
		TownDetail.refresh()
	end }
end

local crews: { Crew } = {}

-- Traffic stops short of a stretch being rolled; cars already on it drive off first.
local function watchTraffic()
	local traffic = TownLife._traffic
	local real = traffic.drive
	traffic.drive = function(self: any, a: any, dt: number)
		if #crews > 0 and a.x and a.hx and not a.stalled then
			local f = Town.folder()
			local origin = f and f:GetAttribute("Origin")
			if typeof(origin) == "Vector3" then
				local unit = Town.tileSize() / data.TILE
				for _, c in crews do
					if c.swapped then
						continue
					end
					local dx, dz = (c.centre.X - origin.X) / unit - a.x, (c.centre.Z - origin.Z) / unit - a.z
					local ahead = (dx * a.hx + dz * a.hz) / data.TILE
					local off = math.abs(dx * a.hz - dz * a.hx) / data.TILE
					local nose = (a.len or 1) / 2 / data.TILE
					if off < 0.45 and ahead - nose > 0.5 then
						dt *= math.clamp((ahead - nose - 0.55) / 0.6, 0, 1)
					end
				end
			end
		end
		return real(self, a, dt)
	end
end

local function busy(c: Crew): boolean
	local f = Town.folder()
	local origin = f and f:GetAttribute("Origin")
	if typeof(origin) ~= "Vector3" then
		return false
	end
	local unit = Town.tileSize() / data.TILE
	local hit = false
	TownLife._traffic.agents:forEach(function(_: any, a: any)
		if a.x and not a.stalled and math.max(math.abs((c.centre.X - origin.X) / unit - a.x), math.abs((c.centre.Z - origin.Z) / unit - a.z)) < data.TILE * 0.5 + (a.len or 1) / 2 then
			hit = true
		end
	end)
	return hit
end

local function step(dt: number)
	for i = #crews, 1, -1 do
		local c = crews[i]
		c.t += dt
		if not c.began then
			-- (Not for ever: a car that's stuck there is rolled past.)
			if c.t < 2.5 and busy(c) then
				continue
			end
			c.began, c.t = true, 0
			Sfx.play("paint-spray", { volume = 0.3, speed = 0.75 })
		end
		c.step(c.t)
		if not c.swapped and c.t >= c.swapAt then
			c.swapped = true
			c.swap()
			Sfx.sparkle()
		end
		if c.t >= c.ends then
			c.folder:Destroy()
			table.remove(crews, i)
		end
	end
end

-- Repaves `key`, or every worn stretch.
function RoadCare.repave(key: string?)
	local list = RoadCare.worn(key)
	if #list == 0 then
		return
	end
	for _, s in list do
		s.model:SetAttribute("TileWas", s.model:GetAttribute("Tile"))
	end
	task.spawn(function()
		local remotes = ReplicatedStorage:FindFirstChild("Cartopia")
		local remote = remotes and remotes:FindFirstChild("RoadCare") :: RemoteFunction?
		local ok, done = pcall(function()
			return (remote :: any):InvokeServer(key)
		end)
		local yes = {}
		for _, k in if ok and type(done) == "table" then done else {} do
			yes[k] = true
		end
		local cam = workspace.CurrentCamera
		local middle = Town.groundAt(cam.ViewportSize / 2) or Vector3.zero
		table.sort(list, function(a, b)
			return (a.road.CFrame.Position - middle).Magnitude < (b.road.CFrame.Position - middle).Magnitude
		end)
		local out = 0
		for _, s in list do
			if yes[s.key] and out < CREWS and s.model.Parent then
				out += 1
				table.insert(crews, RoadCare.crew(s, workspace))
			else
				s.model:SetAttribute("TileWas", nil)
			end
		end
		TownDetail.refresh()
	end)
end

-- ---- The bubble, and tapping a stretch ----------------------------------------------------------

local function viewing(): boolean
	local s = store.useGame.getState()
	return s.buildings ~= nil
		and (s.tutorial or Tutorial.DONE) >= Tutorial.DONE
		and not Placement.active()
		and not TownCamera.isWalking()
		and not TownCamera.isPaused()
		and TownCamera.focus() == nil
end

local function open(key: string)
	local Hud = require(script.Parent.Hud) :: any
	if Hud.open then
		Hud.open("repave", key)
	end
end

local gui: BillboardGui? = nil
local shadow: Frame? = nil
local over: Stretch? = nil

local function bubble(parent: Instance): BillboardGui
	local g = Ui.new("BillboardGui", {
		Name = "Repave",
		AlwaysOnTop = true,
		Active = true,
		LightInfluence = 0,
		Size = UDim2.fromOffset(150, 40),
		StudsOffsetWorldSpace = Vector3.new(0, 5, 0),
		MaxDistance = 900,
		ResetOnSpawn = false,
		Enabled = false,
		Parent = parent,
	})
	local sh, face = Ui.shadowed({ Name = "Badge", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 3), Size = UDim2.fromOffset(100, H), Parent = g }, {
		radius = 16,
		stroke = 2.5,
		drop = 2,
		baseColor = Ui.LINE,
		dark = 0.3,
		color = Ui.WHITE,
		class = "TextButton",
	})
	Ui.new("Frame", { Name = "Tail", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 1, -3), Size = UDim2.fromOffset(11, 11), Rotation = 45, BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, ZIndex = 0, Parent = sh }, {
		Ui.corner(2),
		Ui.stroke(2.5),
	})
	local row = BubbleRow.new(face, { h = H, size = 14 })
	sh.Size = UDim2.fromOffset(row.set("🚧 Repave"), H)
	face.Activated:Connect(function()
		if over then
			open(over.key)
		end
	end)
	TapPop.wrap(g, { face })
	shadow = sh
	return g
end

function RoadCare.update(parent: Instance)
	local best: Stretch? = nil
	if #crews == 0 and viewing() then
		best = clearest(RoadCare.worn(), store.useGame.getState().buildings)
	end
	over = best
	if not best then
		if gui then
			gui.Enabled = false
		end
		return
	end
	local g = gui or bubble(parent)
	gui = g
	g.Adornee = best.road
	g.Enabled = not HudClear.hides(g, (shadow :: Frame).Size.X.Offset / 2)
end

local function tapped(screen: Vector2)
	if not viewing() or #crews > 0 then
		return
	end
	local p = Town.groundAt(screen)
	local x, z = nil, nil
	if p then
		x, z = Town.worldToTile(p)
	end
	if not x then
		return
	end
	local key = `{x},{z}`
	if #RoadCare.worn(key) == 0 then
		return
	end
	-- (Not through a building standing in front of it.)
	local ray = workspace.CurrentCamera:ScreenPointToRay(screen.X, screen.Y)
	local hit = workspace:Raycast(ray.Origin, ray.Direction * 2500)
	if hit and hit.Position.Y > 2.5 then
		return
	end
	open(key)
end

local started = false
function RoadCare.start(parent: Instance?)
	if started then
		return
	end
	started = true
	local where = parent or Players.LocalPlayer:WaitForChild("PlayerGui")
	local holder = Ui.new("Folder", { Name = "RepaveBubble", Parent = where })
	watchTraffic()
	RunService.Heartbeat:Connect(step)
	task.spawn(function()
		while true do
			RoadCare.update(holder)
			task.wait(0.5)
		end
	end)
	local down: { [InputObject]: Vector2 } = {}
	local function isTap(input: InputObject): boolean
		return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
	end
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if isTap(input) and not processed then
			down[input] = Vector2.new(input.Position.X, input.Position.Y)
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		local from = down[input]
		down[input] = nil
		local now = Vector2.new(input.Position.X, input.Position.Y)
		if from and (now - from).Magnitude <= 6 then
			tapped(now)
		end
	end)
end

return RoadCare
