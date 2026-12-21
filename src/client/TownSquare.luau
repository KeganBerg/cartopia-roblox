--!strict
-- The Crate Carousel in the hub (moved there from every town square on 2026-12-10, Kegan's call;
-- shared/TownSquare.hubCrates says where): the Crate
-- Depot's own crates (client/CrateScene.showpiece) hovering over a slowly turning carousel, each
-- spinning on its pedestal, with chasing marquee lights round the rim, a striped mast with the
-- CRATES sign on top and, every few seconds, one crate peeking its lid open in a puff of sparkles.
-- Walk up and press E (or tap it, from anywhere near) and the Crates menu opens, the very menu the
-- HUD opens: same crates, prices and odds.
--
-- Drawn here on the client, only near the camera (the crates are many small parts), and only
-- the crates this player's Roblox rules let them buy (shared/Policy: no gem crates where paid
-- random items are restricted). Nothing here changes the game.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Game = Shared:WaitForChild("Game")
local crates = require(Game:WaitForChild("crates")) :: any
local store = require(Game:WaitForChild("store")) :: any
local Policy = require(Shared:WaitForChild("Policy"))
local Square = require(Shared:WaitForChild("TownSquare"))
local SeasonDress = require(Shared:WaitForChild("SeasonDress"))
local Catalog = require(Shared:WaitForChild("Models"):WaitForChild("Catalog")) :: any
local CrateScene = require(script.Parent.CrateScene)
local TownCamera = require(script.Parent.TownCamera) :: any

local TownSquare = {}

local NEAR = 1100 -- studs from the camera a carousel is built within...
local NEAR_PHONE = 800
local FAR = 1400 -- ...and taken down past
local MOVING = 450 -- and moves within (further off, it stands still)
local DAIS_R = 24
local DAIS_H = 1
local TABLE_R = 20
local TABLE_TOP = DAIS_H + 0.6
local ARM = 12.5 -- the pedestals' distance from the middle
local PEDESTAL_H = 2.6
local SCALE = 1.4 -- the crates' size against the depot's (6 studs a side there)
local HOVER = 2.8 -- how high a crate floats over its pedestal, on a beam of its glow
local TURN = 0.18 -- the carousel's turn, radians a second
local SPIN = 0.6 -- each crate's own
local PEEK_EVERY = 3.5 -- seconds between peeks, the crates taking turns
local PEEK = 1.6 -- how long a peek lasts
local MAST_H = 30
local HIT_H = 20 -- the pressable box's height: over the dais and the crates floating on it
local BULBS = 36

local CREAM = Color3.fromHex("#fff4e0")
local CANDY = Color3.fromHex("#e53935")
local TABLE = Color3.fromHex("#2c3557")
local GOLD = Color3.fromHex("#ffcf40")
local FLAGS = { CANDY, GOLD, Color3.fromHex("#4fc3f7"), Color3.fromHex("#69f0ae"), Color3.fromHex("#b388ff") }

type Carousel = {
	folder: Folder,
	at: CFrame, -- the carousel's middle on the paving
	spin: Model, -- the turning table and pedestals
	spinParts: { BasePart },
	spinRest: { CFrame }, -- each part's place relative to `at`, at turn 0
	crates: { CrateScene.Showpiece },
	glows: { Color3 },
	bulbs: { BasePart },
	sparkles: { ParticleEmitter }, -- one in each crate, puffed as its lid peeks
	label: TextLabel,
	t: number,
	still: boolean,
}

local function phone(): boolean
	local v = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 800)
	return math.min(v.X, v.Y) < 700
end

local function rules(): Policy.Rules
	local me = Players.LocalPlayer
	return Policy.fromAttributes(function(name)
		return me:GetAttribute(name)
	end)
end

-- The crates on show: all four, less the gem ones this player can't buy.
local function shown(): { any }
	local r = rules()
	local out = {}
	for _, def in crates.CRATES do
		if Policy.canBuyCrate(r, def.pay) then
			table.insert(out, def)
		end
	end
	return out
end

local function block(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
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

-- An upright disc (Roblox's cylinders lie along X).
local UP = CFrame.Angles(0, 0, math.pi / 2)
local function disc(parent: Instance, name: string, r: number, h: number, cf: CFrame, color: Color3, material: Enum.Material?): Part
	return block(parent, name, Vector3.new(h, r * 2, r * 2), cf * UP, color, material, Enum.PartType.Cylinder)
end

-- The words over the mast: CRATES, and what to do (or how many free crates are waiting).
local function sign(parent: BasePart): TextLabel
	local board = Instance.new("BillboardGui")
	board.Name = "Sign"
	board.Size = UDim2.fromScale(34, 13)
	board.StudsOffsetWorldSpace = Vector3.new(0, 6, 0)
	board.MaxDistance = 520
	board.LightInfluence = 0
	board.Parent = parent
	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.BackgroundTransparency = 1
	title.Size = UDim2.fromScale(1, 0.62)
	title.Text = "📦 CRATES"
	title.TextScaled = true
	title.FontFace = Font.fromEnum(Enum.Font.LuckiestGuy)
	title.TextColor3 = Color3.new(1, 1, 1)
	title.Parent = board
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new(Color3.fromHex("#ffe082"), Color3.fromHex("#ff9f1c"))
	grad.Rotation = 90
	grad.Parent = title
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = Color3.fromHex("#3b1f00")
	stroke.Parent = title
	local pill = Instance.new("Frame")
	pill.Name = "Pill"
	pill.AnchorPoint = Vector2.new(0.5, 0)
	pill.Position = UDim2.fromScale(0.5, 0.66)
	pill.Size = UDim2.fromScale(0.8, 0.3)
	pill.BackgroundColor3 = Color3.fromHex("#1b2a4a")
	pill.BackgroundTransparency = 0.15
	pill.Parent = board
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = pill
	local label = Instance.new("TextLabel")
	label.Name = "Hint"
	label.BackgroundTransparency = 1
	label.Position = UDim2.fromScale(0.06, 0.12)
	label.Size = UDim2.fromScale(0.88, 0.76)
	label.Text = "Walk up to open!"
	label.TextScaled = true
	label.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.ExtraBold)
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Parent = pill
	return label
end

local function openCrates()
	-- (Required here, not at the top: the HUD needs the server's remotes, the previews don't.)
	local Hud = require(script.Parent.Hud) :: any
	if Hud.open then
		Hud.open("crates")
	end
end

-- A town square's dressing round where its carousel used to stand (`at`): planters, lamp posts,
-- benches and hedges. The carousel itself moved to the hub (2026-12-10); the square keeps these.
local function dress(folder: Instance, at: CFrame)
	-- Planters at the square's corners: a wooden box, a mound of green and flowers on top.
	local square = at * CFrame.new(-Square.CRATES, 0, 0)
	local half = Vector2.new(Square.WIDTH / 2 - 12, (Square.FAR - Square.NEAR) / 2 - 12)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local c = square * CFrame.new(sx * half.X, 0, sz * half.Y)
			local box = block(folder, "Planter", Vector3.new(10, 3, 10), c * CFrame.new(0, 1.5, 0), Color3.fromHex("#8d6e63"), Enum.Material.WoodPlanks)
			box.CanCollide = true
			block(folder, "Green", Vector3.new(8, 8, 8), c * CFrame.new(0, 2.2, 0), Color3.fromHex("#5a9e3a"), Enum.Material.Grass, Enum.PartType.Ball)
			for f = 0, 4 do
				local a = f / 5 * math.pi * 2 + sx + sz
				block(folder, "Flower", Vector3.new(1.4, 1.4, 1.4), c * CFrame.new(math.cos(a) * 2.6, 5.4, math.sin(a) * 2.6), FLAGS[f % #FLAGS + 1], nil, Enum.PartType.Ball)
			end
		end
	end
	-- The rest of the square (polish pass, 2026-12-08): lamp posts along both long edges, benches
	-- facing the carousel and the teleport pad, and low hedges with flowers down the short sides.
	-- Nothing solid but the benches' seats, so cars and players never snag.
	local POST = Color3.fromHex("#1f4d4a")
	local WOOD = Color3.fromHex("#b5764a")
	local HEDGE = Color3.fromHex("#4f8f34")
	for _, lx in { -88, 0, 88 } do
		for _, sz in { -1, 1 } do
			local c = square * CFrame.new(lx, 0, sz * (half.Y + 4))
			if math.abs(lx) == 88 then
				-- Beside the corner planters, not on them.
				c = square * CFrame.new(lx - math.sign(lx) * 12, 0, sz * (half.Y + 6))
			end
			block(folder, "LampFoot", Vector3.new(3, 1.2, 3), c * CFrame.new(0, 0.6, 0), POST)
			disc(folder, "LampPost", 0.6, 15, c * CFrame.new(0, 8, 0), POST)
			block(folder, "LampBand", Vector3.new(1.8, 0.6, 1.8), c * CFrame.new(0, 4, 0), GOLD)
			block(folder, "LampCap", Vector3.new(3.2, 0.8, 3.2), c * CFrame.new(0, 17.6, 0), POST)
			block(folder, "Lantern", Vector3.new(2.2, 2.4, 2.2), c * CFrame.new(0, 16, 0), CREAM, Enum.Material.Neon)
			block(folder, "LampTop", Vector3.new(1.4, 1.4, 1.4), c * CFrame.new(0, 18.6, 0), GOLD, nil, Enum.PartType.Ball)
			-- A little pennant on the post, in the bunting's colours.
			block(folder, "Pennant", Vector3.new(0.15, 2.2, 3), c * CFrame.new(0, 12.5, 1.8), FLAGS[(lx // 88 + sz + 3) % #FLAGS + 1], Enum.Material.Fabric)
		end
	end
	local function bench(c: CFrame)
		local seat = block(folder, "BenchSeat", Vector3.new(8, 0.6, 2.4), c * CFrame.new(0, 1.9, 0), WOOD, Enum.Material.WoodPlanks)
		seat.CanCollide = true
		block(folder, "BenchBack", Vector3.new(8, 1.8, 0.4), c * CFrame.new(0, 3.3, 1.1), WOOD, Enum.Material.WoodPlanks)
		for _, s in { -1, 1 } do
			block(folder, "BenchLeg", Vector3.new(0.6, 1.8, 2.2), c * CFrame.new(s * 3.4, 0.9, 0.1), POST)
		end
	end
	-- `at` is the carousel; the pad stands Square.PAD - Square.CRATES further along.
	for _, x in { 0, Square.PAD - Square.CRATES } do
		for _, sz in { -1, 1 } do
			for _, dx in { -7, 7 } do
				-- Facing the middle line of the square (each bench's back away from it).
				bench(at * CFrame.new(x + dx, 0, sz * 36) * CFrame.Angles(0, if sz > 0 then 0 else math.pi, 0))
			end
		end
	end
	for _, sx in { -1, 1 } do
		local c = square * CFrame.new(sx * (half.X + 1), 0, 0)
		local run = half.Y * 2 - 16
		block(folder, "HedgeBox", Vector3.new(5, 1.6, run), c * CFrame.new(0, 0.8, 0), Color3.fromHex("#8d6e63"), Enum.Material.WoodPlanks)
		block(folder, "Hedge", Vector3.new(4.2, 3, run - 1), c * CFrame.new(0, 2.6, 0), HEDGE, Enum.Material.Grass)
		for f = 0, 5 do
			local z = (f + 0.5) / 6 * (run - 4) - (run - 4) / 2
			block(folder, "Flower", Vector3.new(1.3, 1.3, 1.3), c * CFrame.new(0, 4.3, z), FLAGS[(f + (sx + 1)) % #FLAGS + 1], nil, Enum.PartType.Ball)
		end
	end
	-- The season on the planters and hedges (snow and no flowers in winter, turned leaves in the fall).
	SeasonDress.apply(folder, Catalog.SEASON)
end

-- Builds the carousel standing at `at` (its middle, on the paving), into a new folder.
local function build(at: CFrame, parent: Instance): Carousel
	local folder = Instance.new("Folder")
	folder.Name = "CrateCarousel"
	-- The dais: a cream drum you step up onto, ringed with marquee bulbs.
	local dais = disc(folder, "Dais", DAIS_R, DAIS_H, at * CFrame.new(0, DAIS_H / 2, 0), CREAM)
	dais.CanCollide = true
	disc(folder, "Skirt", DAIS_R + 0.6, 0.5, at * CFrame.new(0, 0.25, 0), CANDY)
	local bulbs = {}
	for i = 0, BULBS - 1 do
		local a = i / BULBS * math.pi * 2
		local b = block(folder, "Bulb", Vector3.new(0.9, 0.9, 0.9), at * CFrame.new(math.cos(a) * (DAIS_R + 0.15), DAIS_H * 0.55, math.sin(a) * (DAIS_R + 0.15)), CREAM, Enum.Material.Neon, Enum.PartType.Ball)
		table.insert(bulbs, b)
	end
	-- The turning table, its pedestals and the striped mast in the middle.
	local spin = Instance.new("Model")
	spin.Name = "Spin"
	spin.Parent = folder
	local base = at * CFrame.new(0, TABLE_TOP, 0)
	disc(spin, "Table", TABLE_R, 0.6, base * CFrame.new(0, -0.3, 0), TABLE, Enum.Material.SmoothPlastic).CanCollide = true
	disc(spin, "Inlay", TABLE_R - 2, 0.6, base, Color3.fromHex("#3a4570"))
	local list = shown()
	local glows = {}
	for i, def in list do
		local a = (i - 1) / #list * math.pi * 2
		local p = base * CFrame.new(math.cos(a) * ARM, 0, math.sin(a) * ARM)
		disc(spin, "Pedestal", 3.6, PEDESTAL_H, p * CFrame.new(0, PEDESTAL_H / 2, 0), CREAM).CanCollide = true
		local glow = Color3.fromHex(def.look.glow)
		disc(spin, "Ring", 3.9, 0.5, p * CFrame.new(0, PEDESTAL_H - 0.15, 0), glow, Enum.Material.Neon)
		disc(spin, "Puddle", 4.6, 0.1, p * CFrame.new(0, 0.5, 0), glow, Enum.Material.Neon).Transparency = 0.6
		disc(spin, "Beam", 2.8, HOVER + 0.6, p * CFrame.new(0, PEDESTAL_H + (HOVER + 0.6) / 2, 0), glow, Enum.Material.Neon).Transparency = 0.55
		glows[i] = glow
	end
	-- The mast: candy stripes up to a gold ball, the sign over it.
	local STRIPES = 6
	for k = 0, STRIPES - 1 do
		local h = (MAST_H - 2) / STRIPES
		disc(spin, "Mast", 1.1, h, base * CFrame.new(0, h * (k + 0.5), 0), if k % 2 == 0 then CANDY else CREAM)
	end
	local top = block(folder, "Top", Vector3.new(4, 4, 4), base * CFrame.new(0, MAST_H, 0), GOLD, Enum.Material.Neon, Enum.PartType.Ball)
	local label = sign(top)
	local light = Instance.new("PointLight")
	light.Color = GOLD
	light.Range = 30
	light.Brightness = 1.2
	light.Shadows = false
	light.Parent = top
	-- Bunting: strings of flags from the mast's top down to four poles round the dais, like a
	-- fairground ride's.
	local from = (base * CFrame.new(0, MAST_H - 1.5, 0)).Position
	for k = 0, 3 do
		local a = math.pi / 4 + k * math.pi / 2
		local foot = at * CFrame.new(math.cos(a) * (DAIS_R + 3), 0, math.sin(a) * (DAIS_R + 3))
		local POLE = 11
		disc(folder, "Pole", 0.45, POLE, foot * CFrame.new(0, POLE / 2, 0), CREAM)
		block(folder, "Knob", Vector3.new(1.3, 1.3, 1.3), foot * CFrame.new(0, POLE, 0), CANDY, nil, Enum.PartType.Ball)
		local to = (foot * CFrame.new(0, POLE - 0.5, 0)).Position
		local line = to - from
		local rope = block(folder, "Rope", Vector3.new(0.15, 0.15, line.Magnitude), CFrame.lookAt(from + line / 2, to), CREAM)
		rope.Material = Enum.Material.Fabric
		local N = 9
		for f = 1, N do
			local p = from + line * (f / (N + 1))
			-- A diamond hanging under the string, facing across it.
			local flat = CFrame.lookAt(p, p + Vector3.new(line.X, 0, line.Z)) * CFrame.Angles(0, math.pi / 2, 0)
			block(folder, "Flag", Vector3.new(1.5, 1.5, 0.12), flat * CFrame.new(0, -1.05, 0) * CFrame.Angles(0, 0, math.pi / 4), FLAGS[(f + k) % #FLAGS + 1], Enum.Material.Fabric)
		end
	end
	-- The crates, from the depot, each with a puff of sparkles in its colour for its peek.
	local shows, sparkles = {}, {}
	for i, def in list do
		local show = CrateScene.showpiece(folder, def)
		table.insert(shows, show)
		local sparkle = Instance.new("ParticleEmitter")
		sparkle.Name = "Sparkle"
		sparkle.Rate = 0
		sparkle.Color = ColorSequence.new(glows[i])
		sparkle.Lifetime = NumberRange.new(0.6, 1.2)
		sparkle.Speed = NumberRange.new(8, 16)
		sparkle.EmissionDirection = Enum.NormalId.Top
		sparkle.SpreadAngle = Vector2.new(35, 35)
		sparkle.Acceleration = Vector3.new(0, -20, 0)
		sparkle.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(1, 0) })
		sparkle.LightEmission = 1
		sparkle.Parent = show.core
		table.insert(sparkles, sparkle)
	end
	-- What you press: a box over the dais up past the floating crates (a click on a crate's top
	-- used to miss it and do nothing), for the E prompt and a tap from further off.
	local hit = block(folder, "Hit", Vector3.new(DAIS_R * 2, HIT_H, DAIS_R * 2), at * CFrame.new(0, HIT_H / 2, 0), CREAM)
	hit.Transparency = 1
	hit.CanQuery = true
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Open crates"
	prompt.ObjectText = "Crate Carousel"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = DAIS_R + 16
	prompt.RequiresLineOfSight = false
	-- Shown even with a bench's or bin's E prompt closer by (one prompt per key would hide it).
	prompt.Exclusivity = Enum.ProximityPromptExclusivity.AlwaysShow
	prompt.Parent = hit
	prompt.Triggered:Connect(openCrates)
	local click = Instance.new("ClickDetector")
	click.MaxActivationDistance = 1200
	click.Parent = hit
	click.MouseClick:Connect(openCrates)
	local spinParts, spinRest = {}, {}
	for _, d in spin:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(spinParts, d)
			table.insert(spinRest, at:ToObjectSpace(d.CFrame))
		end
	end
	folder.Parent = parent
	return {
		folder = folder,
		at = at,
		spin = spin,
		spinParts = spinParts,
		spinRest = spinRest,
		crates = shows,
		glows = glows,
		bulbs = bulbs,
		sparkles = sparkles,
		label = label,
		t = 0,
		still = false,
	}
end

-- How far into its peek crate i is at time t (0 shut, up to 1 at the top).
local function peekOf(t: number, i: number, n: number): number
	local cycle = PEEK_EVERY * n
	local start = (i - 1) * PEEK_EVERY
	local into = (t - start) % cycle
	if into > PEEK then
		return 0
	end
	return math.sin(into / PEEK * math.pi) ^ 0.6
end

-- Poses everything for time t.
local function pose(c: Carousel, t: number, prompt: string?)
	local turn = CFrame.Angles(0, t * TURN, 0)
	local spun = c.at * turn
	local cfs = table.create(#c.spinParts)
	for k, rest in c.spinRest do
		cfs[k] = spun * rest
	end
	workspace:BulkMoveTo(c.spinParts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	local n = #c.crates
	for i, show in c.crates do
		local a = (i - 1) / n * math.pi * 2
		local open = peekOf(t, i, n)
		local bob = math.sin(t * 2 + i * 1.7) * 0.5 + open * 1.2
		local at = spun * CFrame.new(math.cos(a) * ARM, TABLE_TOP + PEDESTAL_H + HOVER + bob, math.sin(a) * ARM) * CFrame.Angles(0, -t * TURN + t * SPIN + i, 0)
		show.pose(at, SCALE, open)
	end
	-- Marquee: a run of bulbs chases round the rim in the crates' colours.
	local head = t * 9
	for k, b in c.bulbs do
		local d = (head - (k - 1)) % 6
		local col = c.glows[1 + math.floor(((k - 1) / 6) % math.max(1, #c.glows))] or GOLD
		b.Color = if d < 1.2 then Color3.new(1, 1, 1) elseif d < 3 then col else CREAM:Lerp(col, 0.25)
	end
	if prompt then
		c.label.Text = prompt
	end
end

-- The sign's line: free crates waiting, or how to open.
local function hint(): string
	local s = store.useGame.getState()
	local free = if s and s.freeCrates then #s.freeCrates else 0
	if free > 0 then
		return if free == 1 then "🎁 1 FREE crate waiting!" else `🎁 {free} FREE crates waiting!`
	end
	return if phone() then "Tap to open crates!" else "Walk up & press E!"
end

-- A carousel at `at`, posed at time t, for the previews (tools/emulate/square.luau).
function TownSquare.preview(at: CFrame, parent: Instance, t: number): Folder
	local c = build(at, parent)
	pose(c, t, hint())
	return c.folder
end

-- Starts drawing the hub's carousel and the town squares' dressing near the camera, once the
-- world (server/World) is in.
function TownSquare.start()
	task.spawn(function()
		local world = workspace:WaitForChild("World", 120)
		local plots = world and world:WaitForChild("Plots", 60)
		if not plots then
			return
		end
		local root = Instance.new("Folder")
		root.Name = "TownSquares"
		root.Parent = workspace
		local dressed: { [number]: Folder } = {}
		local hub: Carousel? = nil
		local hubAt = Square.hubCrates()
		local clock = 0
		local nextCheck = 0
		local nextHint = 0
		local line = hint()
		-- The crates on show follow the player's rules, which arrive after they join.
		for _, name in { Policy.ATTR.ready, Policy.ATTR.paidRandomRestricted } do
			Players.LocalPlayer:GetAttributeChangedSignal(name):Connect(function()
				if hub then
					hub.folder:Destroy()
					hub = nil
				end
			end)
		end
		RunService.RenderStepped:Connect(function(dt: number)
			clock += dt
			local cam = workspace.CurrentCamera
			if not cam then
				return
			end
			local eye = cam.CFrame.Position
			nextHint -= dt
			if nextHint <= 0 then
				nextHint = 1
				line = hint()
			end
			nextCheck -= dt
			if nextCheck <= 0 then
				nextCheck = 0.5
				local near = if phone() then NEAR_PHONE else NEAR
				-- The one carousel, in the hub.
				local d = (hubAt.Position - eye).Magnitude
				if hub and d > FAR then
					hub.folder:Destroy()
					hub = nil
				elseif not hub and d < near then
					hub = build(hubAt, root)
					pose(hub, clock, line)
					return
				end
				-- Each town square's planters, lamps, benches and hedges.
				for _, plot in plots:GetChildren() do
					local i = plot:GetAttribute("Index")
					local origin = plot:GetAttribute("Origin")
					if type(i) ~= "number" or typeof(origin) ~= "Vector3" then
						continue
					end
					local at = Square.slots(origin).crates
					local dd = (at.Position - eye).Magnitude
					if dressed[i] and dd > FAR then
						dressed[i]:Destroy()
						dressed[i] = nil
					elseif not dressed[i] and dd < near then
						-- One a check, so a hitch never stacks up.
						local f = Instance.new("Folder")
						f.Name = "SquareDressing"
						dress(f, at)
						f.Parent = root
						dressed[i] = f
						break
					end
				end
			end
			local c = hub
			if c then
				-- Far off it stands still; a menu over the screen (the Crate Depot) freezes it too.
				local moving = (c.at.Position - eye).Magnitude < MOVING and not TownCamera.isPaused()
				if moving then
					pose(c, clock, line)
					-- Sparkles as each peek starts.
					local n = #c.crates
					if n > 0 and clock % PEEK_EVERY < dt then
						c.sparkles[1 + math.floor(clock / PEEK_EVERY) % n]:Emit(16)
					end
				elseif c.label.Text ~= line then
					c.label.Text = line
				end
			end
		end)
	end)
end

return TownSquare
