--!strict
-- The tuning garage business on Auto Row (shared/AutoRow, shared/Business "garage"), for
-- client/Business.
--
-- In the world: a two-bay workshop under one flat roof, its doors rolled up to the street, an office
-- with a glass front at its right end and a pylon sign out on the forecourt (the business's name on
-- its boards, FOR LEASE while nobody has it). The left bay is the job bay: its two-post lift, a
-- parts rack beside it (the four parts the jobs ask for), and the owner works between them. The
-- right bay has a car up on its lift for good. Tool wall, tyre stacks, a red tool chest, a bench
-- with a vice, oil drums, the compressor, strip lights.
--
-- While its owner's shift is open: a customer's car drives in off the street onto the lift for each
-- order, the lift raises it while it's worked on, and once it's served the part goes on (the real
-- car mod, shared/Models/Mods) and the car comes down and backs out. Closed, the bay stands empty.
--
-- The job itself (pick the part, tighten its bolts) is on the shift panel: client/Business.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rules = require(Shared:WaitForChild("Business")) :: any
local BizSpots = require(Shared:WaitForChild("BizSpots")) :: any
local SignText = require(Shared:WaitForChild("SignText")) :: any
local Models = Shared:WaitForChild("Models")
local Builder = require(Models:WaitForChild("Builder")) :: any
local Paint = require(Models:WaitForChild("Paint")) :: any
local ModFit = require(Models:WaitForChild("Mods")) :: any

local CarDetail = require(script.Parent:WaitForChild("CarDetail")) :: any
local Kit = require(script.Parent:WaitForChild("Centres"):WaitForChild("Kit")) :: any

local BizGarage = {}

-- The shell, in the lot's frame (studs; +z to the street): x from -W to W, z from BACK to FRONT.
local W, BACK, FRONT, H = 32, -18.5, 5, 17
local DOOR_H = 12.5
-- The bays' openings (x from, x to) and the office's glass front.
local BAY_A = { -22.5, -3.5 }
local BAY_B = { -0.5, 16.5 }
local OFFICE = { 19.5, W }
local LIFT_UP = 4.2 -- studs the job bay's lift raises a car
local CAR_Z = BizSpots.GARAGE_CAR[2]
local CAR_X = BizSpots.GARAGE_CAR[1]

local GREY = "#d7dde2"
local DARK = "#37474f"
local STEEL = "#90a4ae"
local ORANGE = "#ff7043"
local YELLOW = "#ffca28"
local RED = "#d32f2f"
local FLOOR = "#9ea7ad"

-- ---- Parts -----------------------------------------------------------------------------------------

type Ctx = { frame: CFrame, parent: Instance, small: boolean }

local function part(c: Ctx, name: string, size: Vector3, at: CFrame, hex: string, mat: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	if shape then
		p.Shape = shape
	end
	p.Size = size
	p.CFrame = c.frame * at
	p.Color = Color3.fromHex(hex)
	p.Material = mat or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = c.parent
	return p
end

-- A box from its middle (x, y, z) and size, in the lot's frame.
local function box(c: Ctx, name: string, x: number, y: number, z: number, w: number, h: number, d: number, hex: string, mat: Enum.Material?): Part
	return part(c, name, Vector3.new(w, h, d), CFrame.new(x, y, z), hex, mat)
end

-- A wall a player bumps into (and that casts a shadow).
local function wall(c: Ctx, name: string, x: number, y: number, z: number, w: number, h: number, d: number, hex: string, mat: Enum.Material?): Part
	local p = box(c, name, x, y, z, w, h, d, hex, mat)
	p.CanCollide = true
	p.CastShadow = true
	return p
end

-- An upright cylinder (Roblox's run along x).
local function drum(c: Ctx, name: string, x: number, y: number, z: number, dia: number, h: number, hex: string, mat: Enum.Material?): Part
	return part(c, name, Vector3.new(h, dia, dia), CFrame.new(x, y, z) * Kit.UPRIGHT, hex, mat, Enum.PartType.Cylinder)
end

-- A cylinder lying along the lot's x or z.
local function rod(c: Ctx, name: string, a: Vector3, b: Vector3, dia: number, hex: string, mat: Enum.Material?): Part
	local mid = (a + b) / 2
	local len = (b - a).Magnitude
	return part(c, name, Vector3.new(len, dia, dia), CFrame.lookAt(mid, b) * CFrame.Angles(0, math.pi / 2, 0), hex, mat, Enum.PartType.Cylinder)
end

-- The words on a framed board facing the street (+z): Luckiest Guy, centred, a round outline.
-- (opts.back: facing back from the street (-z) instead; opts.pps: sharper words on a small board.)
local function board(c: Ctx, name: string, x: number, y: number, z: number, w: number, h: number, text: string, bg: string, fg: string, edge: string, opts: { back: boolean?, pps: number? }?)
	local o = opts or {}
	local pps = o.pps or 40
	local rim = math.min(w, h) * 0.08
	box(c, name .. "Frame", x, y, if o.back then z + 0.18 else z - 0.18, w + rim * 2, h + rim * 2, 0.3, edge, Enum.Material.Metal)
	local p = box(c, name, x, y, z, w, h, 0.12, bg)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = pps
	gui.LightInfluence = 0
	-- (Front is the part's own -z: turn it to face the street.)
	p.CFrame = c.frame * CFrame.new(x, y, z) * (if o.back then CFrame.identity else CFrame.Angles(0, math.pi, 0))
	local wPx, hPx = w * pps, h * pps
	local stroke = SignText.outline(hPx, 6)
	local label = Instance.new("TextLabel")
	label.Name = "Words"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextColor3 = Color3.fromHex(fg)
	label.Text = text
	label.FontFace = Font.fromEnum(Enum.Font.LuckiestGuy)
	label.TextScaled = true
	local line = Instance.new("UIStroke")
	line.Color = Color3.fromHex(edge)
	line.Thickness = stroke
	line.LineJoinMode = Enum.LineJoinMode.Round
	line.Parent = label
	SignText.pad(label, wPx, hPx, nil, stroke)
	label.Parent = gui
	gui.Parent = p
	SignText.centre(label, "LuckiestGuy")
end

-- The signs' words and colours: the business's name in its sign colours, or FOR LEASE.
local function nameOf(info: any): { text: string, bg: string, fg: string, edge: string }
	if info then
		local col = Rules.COLORS[info.color] or Rules.COLORS[1]
		return { text = string.upper(info.name), bg = col.bg, fg = col.tc, edge = col.ts }
	end
	return { text = "FOR LEASE", bg = "#c62828", fg = "#ffd54f", edge = "#5a0f0f" }
end

-- ---- The building ------------------------------------------------------------------------------

local function shell(c: Ctx, name: any)
	-- Floor: an epoxy slab with the bays' yellow lines, a ramp lip at the doors.
	box(c, "ShopFloor", 0, 0.12, (BACK + FRONT) / 2, W * 2 - 1, 0.24, FRONT - BACK - 0.6, FLOOR, Enum.Material.SmoothPlastic)
	for _, bay in { BAY_A, BAY_B } do
		for _, x in { bay[1] + 1.2, bay[2] - 1.2 } do
			box(c, "BayLine", x, 0.26, (BACK + FRONT) / 2 + 1, 0.4, 0.04, FRONT - BACK - 4, YELLOW)
		end
	end
	box(c, "DoorLip", 0, 0.2, FRONT + 0.6, W * 2 - 1, 0.4, 1.2, "#b0b8bd", Enum.Material.Concrete)
	-- Back and side walls: cladding over a brick plinth, a dark band and an orange stripe high up.
	wall(c, "BackWall", 0, H / 2, BACK, W * 2, H, 1, GREY, Enum.Material.DiamondPlate)
	for _, sd in { -1, 1 } do
		wall(c, "SideWall", sd * W, H / 2, (BACK + FRONT) / 2, 1, H, FRONT - BACK, GREY, Enum.Material.DiamondPlate)
		box(c, "SidePlinth", sd * (W + 0.15), 1.25, (BACK + FRONT) / 2, 1.1, 2.5, FRONT - BACK + 0.2, "#8d4b3a", Enum.Material.Brick)
		box(c, "SideStripe", sd * (W + 0.12), H - 3.2, (BACK + FRONT) / 2, 1.1, 0.8, FRONT - BACK + 0.2, ORANGE)
	end
	box(c, "BackPlinth", 0, 1.25, BACK - 0.15, W * 2 + 0.2, 2.5, 1.1, "#8d4b3a", Enum.Material.Brick)
	box(c, "BackStripe", 0, H - 3.2, BACK - 0.12, W * 2 + 0.2, 0.8, 1.1, ORANGE)
	-- Roof: a flat slab with a parapet and a couple of vents.
	box(c, "Roof", 0, H + 0.3, (BACK + FRONT) / 2, W * 2 + 1, 0.6, FRONT - BACK + 1, "#5d6870", Enum.Material.Concrete)
	for _, sd in { -1, 1 } do
		box(c, "Parapet", sd * (W + 0.3), H + 1.3, (BACK + FRONT) / 2, 0.8, 1.6, FRONT - BACK + 1.6, DARK)
	end
	box(c, "Parapet", 0, H + 1.3, BACK - 0.3, W * 2 + 1.6, 1.6, 0.8, DARK)
	for _, x in { -18, 4 } do
		box(c, "RoofVent", x, H + 1.2, -8, 3, 1.4, 3, STEEL, Enum.Material.Metal)
		box(c, "VentCap", x, H + 2.1, -8, 3.6, 0.3, 3.6, DARK, Enum.Material.Metal)
	end
	-- The front: piers between the openings, a header over them carrying the name board, and the
	-- rolled-up doors in their drums.
	local piers = { { -W, BAY_A[1] }, { BAY_A[2], BAY_B[1] }, { BAY_B[2], OFFICE[1] } }
	for _, pr in piers do
		local w = pr[2] - pr[1]
		wall(c, "Pier", (pr[1] + pr[2]) / 2, H / 2, FRONT, w, H, 1, DARK, Enum.Material.Metal)
		box(c, "PierPlinth", (pr[1] + pr[2]) / 2, 1.25, FRONT + 0.15, w + 0.2, 2.5, 1.1, "#8d4b3a", Enum.Material.Brick)
		-- Yellow-and-black guard posts at each door's edges.
		for _, x in { pr[1] + 0.6, pr[2] - 0.6 } do
			if x > -W + 1 then
				drum(c, "Bollard", x, 1.6, FRONT + 1.2, 0.9, 3.2, YELLOW)
				drum(c, "BollardBand", x, 2.2, FRONT + 1.2, 0.95, 0.5, "#212121")
			end
		end
	end
	box(c, "Header", (-W + OFFICE[1]) / 2, (DOOR_H + H) / 2, FRONT, OFFICE[1] + W, H - DOOR_H, 1, DARK, Enum.Material.Metal)
	box(c, "HeaderStripe", (-W + OFFICE[1]) / 2, DOOR_H + 0.35, FRONT + 0.55, OFFICE[1] + W, 0.7, 0.2, ORANGE)
	for _, bay in { BAY_A, BAY_B } do
		local w = bay[2] - bay[1]
		local x = (bay[1] + bay[2]) / 2
		rod(c, "DoorDrum", Vector3.new(bay[1] + 0.3, DOOR_H - 0.9, FRONT - 1.2), Vector3.new(bay[2] - 0.3, DOOR_H - 0.9, FRONT - 1.2), 1.8, "#cfd8dc", Enum.Material.Metal)
		box(c, "DoorEdge", x, DOOR_H - 1.85, FRONT - 0.9, w - 0.4, 0.25, 0.3, "#263238", Enum.Material.Metal)
		for _, sd in { 0, 1 } do
			box(c, "DoorRail", if sd == 0 then bay[1] + 0.2 else bay[2] - 0.2, DOOR_H / 2, FRONT - 0.7, 0.3, DOOR_H, 0.4, "#78909c", Enum.Material.Metal)
		end
	end
	-- The name board across the header over the bays, lamps under it.
	board(c, "BizSign", (BAY_A[1] + BAY_B[2]) / 2, (DOOR_H + H) / 2 + 0.25, FRONT + 0.7, BAY_B[2] - BAY_A[1] - 2, H - DOOR_H - 1.8, name.text, name.bg, name.fg, name.edge)
	for _, x in { -18, -6, 6 } do
		box(c, "SignLampArm", x, H - 0.3, FRONT + 1.6, 0.25, 0.25, 1.8, "#263238", Enum.Material.Metal)
		local lamp = box(c, "SignLamp", x, H - 0.45, FRONT + 2.5, 1.4, 0.4, 0.6, "#fff3c4", Enum.Material.Neon)
		local light = Instance.new("SpotLight")
		light.Face = Enum.NormalId.Bottom
		light.Range = 10
		light.Angle = 80
		light.Brightness = 1.4
		light.Color = Color3.fromHex("#fff1d0")
		light.Shadows = false
		light.Parent = lamp
	end
	-- The office: a glass front over a low wall, a door, a counter and a chair inside, its own sign.
	local ox = (OFFICE[1] + OFFICE[2]) / 2
	local ow = OFFICE[2] - OFFICE[1]
	wall(c, "OfficeSill", ox, 1.25, FRONT, ow, 2.5, 1, "#8d4b3a", Enum.Material.Brick)
	local glass = box(c, "OfficeGlass", ox + 2, 6.8, FRONT, ow - 4, 8.6, 0.3, "#9fd4ef", Enum.Material.Glass)
	glass.Transparency = 0.55
	glass.CanCollide = true
	wall(c, "OfficeDoorFrame", OFFICE[1] + 1.6, DOOR_H / 2 + 0.6, FRONT, 0.4, DOOR_H - 1.2, 1, DARK, Enum.Material.Metal)
	local door = box(c, "OfficeDoor", OFFICE[1] + 0.9, 5.2, FRONT + 0.05, 1.2, 10.4 - 2.6, 0.2, "#b3e5fc", Enum.Material.Glass)
	door.Transparency = 0.5
	for x = OFFICE[1] + 4, OFFICE[2] - 1, 4 do
		box(c, "Mullion", x, 6.8, FRONT + 0.05, 0.25, 8.6, 0.4, DARK, Enum.Material.Metal)
	end
	box(c, "OfficeTop", ox, (11.1 + H) / 2, FRONT, ow, H - 11.1, 1, DARK, Enum.Material.Metal)
	board(c, "SubSign", ox, 13.9, FRONT + 0.7, ow - 2.4, 3, "TUNING", "#263238", "#ffca28", "#0d1418")
	box(c, "OfficeWall", OFFICE[1] - 0.25, H / 2, (BACK + FRONT) / 2, 0.5, H, FRONT - BACK - 1, GREY, Enum.Material.DiamondPlate).CanCollide = true
	box(c, "Counter", ox + 1, 2, FRONT - 5, ow - 6, 4, 2, "#455a64", Enum.Material.Wood)
	box(c, "CounterTop", ox + 1, 4.1, FRONT - 5, ow - 5.6, 0.25, 2.4, "#eceff1")
	box(c, "Register", ox + 3, 4.7, FRONT - 5, 1.4, 1, 1, "#212121")
	box(c, "Poster", ox, 9, BACK + 0.6, 5, 3.4, 0.1, ORANGE)
	box(c, "PosterCar", ox, 8.8, BACK + 0.66, 3.4, 1.2, 0.05, "#263238")
	box(c, "Chair", ox - 3, 1.5, FRONT - 9, 2, 0.4, 2, "#212121")
	box(c, "ChairBack", ox - 3, 3, FRONT - 9.9, 2, 2.6, 0.3, "#212121")
	-- Strip lights under the roof over each bay and the office.
	for _, x in { -13, 8, ox } do
		for _, z in { -12, -3 } do
			box(c, "StripHousing", x, H - 1.1, z, 1.2, 0.3, 7, "#eceff1", Enum.Material.Metal)
			local tube = box(c, "StripLight", x, H - 1.32, z, 0.6, 0.12, 6.6, "#ffffff", Enum.Material.Neon)
			if not c.small then
				local light = Instance.new("SurfaceLight")
				light.Face = Enum.NormalId.Bottom
				light.Range = 16
				light.Brightness = 1.2
				light.Angle = 110
				light.Shadows = false
				light.Parent = tube
			end
		end
	end
end

-- A two-post lift at bay middle x: its posts, the arms (returned, to raise) and its control box.
local function lift(c: Ctx, x: number, z: number, up: number): { Part }
	for _, sd in { -1, 1 } do
		local px = x + sd * 7.4
		box(c, "LiftFoot", px, 0.4, z, 2.4, 0.5, 2.4, "#263238", Enum.Material.Metal)
		box(c, "LiftPost", px, 6.4, z, 1.3, 12, 1.6, RED, Enum.Material.Metal)
		box(c, "LiftPostEdge", px - sd * 0.7, 6.4, z, 0.12, 11.6, 0.4, YELLOW)
	end
	box(c, "LiftBeam", x, 12.6, z, 16.2, 0.8, 1.2, RED, Enum.Material.Metal)
	box(c, "LiftControl", x + 8.4, 4.6, z + 1.4, 0.8, 1.6, 1, "#eceff1")
	box(c, "LiftButton", x + 8.82, 4.9, z + 1.4, 0.06, 0.4, 0.4, "#43a047", Enum.Material.Neon)
	local arms = {}
	for _, sd in { -1, 1 } do
		for _, dz in { -1, 1 } do
			local a = box(c, "LiftArm", x + sd * 4.6, 1.15 + up, z + dz * 2.6, 5.6, 0.4, 0.6, "#455a64", Enum.Material.Metal)
			a.CFrame = c.frame * CFrame.new(x + sd * 4.6, 1.15 + up, z + dz * 2.6) * CFrame.Angles(0, dz * sd * 0.5, 0)
			table.insert(arms, a)
			local pad = drum(c, "LiftPad", x + sd * 2.4, 1.5 + up, z + dz * 3.7, 0.9, 0.3, "#212121", Enum.Material.Rubber)
			table.insert(arms, pad)
		end
	end
	return arms
end

-- Tools, tyres, the chest, the bench, the parts rack: the shop's insides.
local function insides(c: Ctx)
	-- Tool wall: a pegboard on the back wall of the job bay with the tools' shapes hung on it.
	local tz = BACK + 0.6
	box(c, "Pegboard", -13, 7.5, tz, 14, 6, 0.2, "#c49a6c", Enum.Material.WoodPlanks)
	local tools = { { -18.4, 8.6, 0.25, 3.4 }, { -17.4, 8.4, 0.25, 3 }, { -16.4, 8.2, 0.25, 2.6 }, { -15.4, 8, 0.25, 2.2 }, { -14.4, 7.8, 0.25, 1.8 } }
	for _, t in tools do
		box(c, "Spanner", t[1], t[2], tz + 0.2, t[3], t[4], 0.12, "#b0bec5", Enum.Material.Metal)
		box(c, "SpannerHead", t[1], t[2] + t[4] / 2, tz + 0.2, 0.7, 0.45, 0.12, "#b0bec5", Enum.Material.Metal)
	end
	for k = 0, 2 do
		box(c, "Hammer", -11.6 + k * 1.6, 8.4, tz + 0.2, 0.25, 2.6, 0.12, "#8d6e63", Enum.Material.Wood)
		box(c, "HammerHead", -11.6 + k * 1.6, 9.7, tz + 0.25, 1.1, 0.5, 0.3, DARK, Enum.Material.Metal)
	end
	for k = 0, 3 do
		box(c, "Driver", -6.9 + k * 0.6, 6.6, tz + 0.2, 0.22, 1.8, 0.12, if k % 2 == 0 then RED else YELLOW)
	end
	box(c, "Shelf", -13, 10.9, tz + 0.6, 14, 0.25, 1.2, DARK, Enum.Material.Metal)
	for k = 0, 5 do
		box(c, "PartsBox", -18.8 + k * 2.3, 11.6, tz + 0.6, 1.8, 1.2, 1, if k % 3 == 0 then ORANGE elseif k % 3 == 1 then "#1e88e5" else "#43a047")
	end
	-- The red tool chest on castors and a workbench with a vice, by the job bay.
	box(c, "ToolChest", -27.5, 2.9, BACK + 2.4, 5, 4.8, 2.6, RED, Enum.Material.Metal)
	for k = 0, 4 do
		box(c, "Drawer", -27.5, 1.2 + k * 0.85, BACK + 3.72, 4.6, 0.08, 0.05, "#7f1515")
		box(c, "Handle", -27.5, 1.4 + k * 0.85, BACK + 3.76, 2.4, 0.14, 0.08, "#eceff1", Enum.Material.Metal)
	end
	box(c, "ChestTop", -27.5, 5.4, BACK + 2.4, 5.2, 0.2, 2.8, "#212121")
	for _, dx in { -2.2, 2.2 } do
		drum(c, "Castor", -27.5 + dx, 0.45, BACK + 2.4, 0.6, 0.4, "#212121")
	end
	box(c, "Bench", 22 - 3, 3.3, BACK + 2, 6, 0.4, 2.6, "#8d6e63", Enum.Material.WoodPlanks)
	for _, dx in { -2.6, 2.6 } do
		box(c, "BenchLeg", 19 + dx, 1.55, BACK + 2, 0.3, 3.1, 2.2, DARK, Enum.Material.Metal)
	end
	box(c, "Vice", 17.2, 3.9, BACK + 2.9, 1, 0.8, 0.9, "#1565c0", Enum.Material.Metal)
	-- Tyre stacks, oil drums and the compressor round the walls.
	for _, s in { { -29.5, BACK + 6, 4 }, { -29.5, BACK + 9, 3 }, { 15.5, BACK + 1.8, 5 }, { 13, BACK + 1.8, 3 } } do
		for k = 1, s[3] do
			drum(c, "Tyre", s[1], 0.6 + (k - 1) * 1.05, s[2], 2.4, 1, "#1b1b1b", Enum.Material.Rubber)
			drum(c, "TyreRim", s[1], 0.6 + (k - 1) * 1.05, s[2], 1.3, 1.02, "#5f6a70", Enum.Material.Metal)
		end
	end
	for k, col in { "#1e88e5", ORANGE, "#43a047" } do
		local x = -29.6 + (k - 1) * 0.1
		drum(c, "OilDrum", x, 1.9, FRONT - 3 - (k - 1) * 2.3, 2, 3.4, col, Enum.Material.Metal)
		drum(c, "DrumRing", x, 1.3, FRONT - 3 - (k - 1) * 2.3, 2.06, 0.15, "#263238")
		drum(c, "DrumRing", x, 2.6, FRONT - 3 - (k - 1) * 2.3, 2.06, 0.15, "#263238")
	end
	rod(c, "Compressor", Vector3.new(-1.5, 1.4, BACK + 1.6), Vector3.new(1.5, 1.4, BACK + 1.6), 2, "#1565c0", Enum.Material.Metal)
	box(c, "CompressorMotor", 0, 3, BACK + 1.6, 1.8, 1.2, 1.4, "#263238", Enum.Material.Metal)
	-- The hose reel coiled on the pier between the bays.
	drum(c, "HoseReel", -2, 6, FRONT - 1, 1.8, 0.6, YELLOW)
	-- The parts rack beside the job bay's lift (left side): the four parts on its shelves.
	local rx = -27.6
	local rz = CAR_Z + 0.5
	for _, dz in { -2.4, 2.4 } do
		box(c, "RackPost", rx, 4.2, rz + dz, 0.3, 8.4, 0.3, "#1565c0", Enum.Material.Metal)
		box(c, "RackPost", rx + 2.6, 4.2, rz + dz, 0.3, 8.4, 0.3, "#1565c0", Enum.Material.Metal)
	end
	for k = 0, 3 do
		box(c, "RackShelf", rx + 1.3, 1 + k * 2.2, rz, 2.9, 0.18, 5, ORANGE, Enum.Material.Metal)
	end
	-- (On the shelves, bottom up: the rims, the twin pipes, the fog lamps, the wing.)
	drum(c, "RackRim", rx + 1.3, 2.1, rz - 1.2, 1.8, 0.4, "#ffca28", Enum.Material.Metal).CFrame = c.frame * CFrame.new(rx + 1.3, 2.1, rz - 1.2) * CFrame.Angles(0, math.pi / 2, 0)
	drum(c, "RackRim", rx + 1.3, 2.1, rz + 1.1, 1.8, 0.4, "#ffca28", Enum.Material.Metal).CFrame = c.frame * CFrame.new(rx + 1.3, 2.1, rz + 1.1) * CFrame.Angles(0, math.pi / 2, 0)
	for _, dz in { -0.4, 0.4 } do
		rod(c, "RackPipe", Vector3.new(rx + 1.3, 3.55, rz - 2 + dz), Vector3.new(rx + 1.3, 3.55, rz + 1.8 + dz), 0.5, "#cfd8dc", Enum.Material.Metal)
	end
	for _, dz in { -1, 1 } do
		box(c, "RackLampBody", rx + 1.3, 5.6, rz + dz, 1.2, 1.2, 0.7, "#263238", Enum.Material.Metal)
		box(c, "RackLampLens", rx + 1.95, 5.6, rz + dz, 0.08, 0.9, 0.5, "#fff3b0", Enum.Material.Neon)
	end
	box(c, "RackWing", rx + 1.3, 8.05, rz, 1.2, 0.2, 4.4, "#212121", Enum.Material.Metal)
	for _, dz in { -1.4, 1.4 } do
		box(c, "RackWingStand", rx + 1.3, 7.6, rz + dz, 0.2, 0.8, 0.2, "#212121")
	end
end

-- A planter from (x0, z0) to (x1, z1) along the lot's x or z: kerb, soil, hedge, blooms.
local function planterOf(c: Ctx, rng: Random, x0: number, z0: number, x1: number, z1: number)
	local len = math.max(math.abs(x1 - x0), math.abs(z1 - z0))
	local alongX = math.abs(x1 - x0) > math.abs(z1 - z0)
	local mx, mz = (x0 + x1) / 2, (z0 + z1) / 2
	local w, d = if alongX then len else 2.4, if alongX then 2.4 else len
	local kerb = box(c, "PlanterKerb", mx, 0.6, mz, w, 1.2, d, "#bdbdbd", Enum.Material.Concrete)
	kerb.CanCollide = true
	box(c, "PlanterSoil", mx, 1.25, mz, w - 0.4, 0.1, d - 0.4, "#4e342e", Enum.Material.Ground)
	local n = math.floor(len / 3)
	for k = 0, n - 1 do
		local t = (k + 0.5) / n
		local x, z = x0 + (x1 - x0) * t, z0 + (z1 - z0) * t
		local hh = 1.4 + rng:NextNumber() * 0.5
		local hedge = box(c, "Hedge", x, 1.3 + hh / 2, z, if alongX then 2.6 else 1.8, hh, if alongX then 1.8 else 2.6, "#2f6b2a", Enum.Material.Grass)
		hedge.Color = Color3.fromHex(({ "#2f6b2a", "#367a2f", "#2b6226" })[k % 3 + 1])
		if k % 2 == 0 then
			part(c, "Bloom", Vector3.new(0.6, 0.6, 0.6), CFrame.new(x + rng:NextNumber() - 0.5, 1.3 + hh + 0.2, z + rng:NextNumber() - 0.5), ({ "#f06292", "#ffd54f", "#fafafa" })[k % 3 + 1], Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		end
	end
end

-- The forecourt: the pylon sign at the street corner and planters along the lot's edges.
local function forecourt(c: Ctx, name: any)
	local px, pz = -33, 16.5
	box(c, "PylonFoot", px, 0.5, pz, 3.2, 1, 3.2, "#9e9e9e", Enum.Material.Concrete)
	box(c, "PylonPole", px, 8.5, pz, 1.2, 15, 1.2, DARK, Enum.Material.Metal)
	for _, y in { 1.6, 4.5 } do
		box(c, "PylonCollar", px, y, pz, 1.6, 0.4, 1.6, "#263238", Enum.Material.Metal)
	end
	board(c, "PylonName", px, 18.5, pz + 0.5, 9, 3.6, name.text, name.bg, name.fg, name.edge)
	board(c, "PylonSub", px, 14.2, pz + 0.5, 8, 2.4, "TUNING GARAGE", "#263238", "#ffca28", "#0d1418")
	for _, sd in { -1, 1 } do
		box(c, "PylonLampArm", px + sd * 3, 21.2, pz + 1.3, 0.2, 0.2, 1.4, "#263238", Enum.Material.Metal)
		local lamp = box(c, "PylonLamp", px + sd * 3, 21, pz + 2, 1.2, 0.35, 0.5, "#fff3c4", Enum.Material.Neon)
		local light = Instance.new("SpotLight")
		light.Face = Enum.NormalId.Bottom
		light.Range = 8
		light.Angle = 70
		light.Brightness = 1.2
		light.Shadows = false
		light.Parent = lamp
	end
	-- Planters along the back and sides (kerb, soil, hedge, blooms), clear of the way in.
	local rng = Random.new(4417)
	local function planter(x0: number, z0: number, x1: number, z1: number)
		planterOf(c, rng, x0, z0, x1, z1)
	end
	planter(-38.5, -19.2, 38.5, -19.2)
	planter(-38.6, -16, -38.6, 8)
	planter(38.6, -16, 38.6, 8)
end

-- ---- Cars ------------------------------------------------------------------------------------------

local function prepare(m: Model)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			d.CastShadow = false
		end
	end
end

-- The customer car's job: which mod goes on (its order's part).
local function modOf(order: { string }?): string?
	if not order or #order == 0 then
		return nil
	end
	local kind = Rules.kind("garage")
	for _, it in kind.items do
		if it.id == order[1] then
			return it.mod
		end
	end
	return nil
end

-- The car on the lift, rebuilt with its new part on.
local function fitMod(g: any, mod: string)
	local car = g.car
	if not car then
		return
	end
	local ok, m = pcall(function(): Model?
		local fresh = Builder.build(car.id)
		if not fresh then
			return nil
		end
		Paint.apply(fresh, Paint.jobOf({ color = car.color }))
		ModFit.fit(fresh, car.id, { mod }, Builder.build)
		prepare(fresh)
		fresh:SetAttribute("Model", car.id)
		if math.abs(fresh:GetScale() - car.k) > 1e-3 then
			fresh:ScaleTo(car.k)
		end
		return fresh
	end)
	if ok and m then
		m:PivotTo(car.model:GetPivot())
		m.Parent = car.model.Parent
		car.model:Destroy()
		car.model = m
		car.detail = CarDetail.track(m)
		Kit.capture(car)
	end
end

-- ---- What client/Business calls --------------------------------------------------------------------

-- The building blocks, shared with the dealership next door (client/BizDealer).
BizGarage.kit = { part = part, box = box, wall = wall, drum = drum, rod = rod, board = board, nameOf = nameOf, planter = planterOf, prepare = prepare }

function BizGarage.build(pl: any, info: any, parent: Instance, small: boolean)
	local c: Ctx = { frame = pl.frame, parent = parent, small = small }
	local name = nameOf(info)
	local ok, err = pcall(function()
		shell(c, name)
		insides(c)
		forecourt(c, name)
	end)
	if not ok then
		warn("[BizGarage] " .. tostring(err))
	end
	local g: any = { arms = {}, armAt = {}, up = 0, phase = "none", t = 0, n = 0, parent = parent }
	local ok2, arms = pcall(lift, c, CAR_X, CAR_Z, 0)
	if ok2 then
		g.arms = arms
		for _, a in arms do
			table.insert(g.armAt, (pl.frame :: CFrame):ToObjectSpace(a.CFrame))
		end
	end
	-- The right bay: a car up on its lift for good, a tyre off under it.
	pcall(lift, c, (BAY_B[1] + BAY_B[2]) / 2, CAR_Z, LIFT_UP + 1)
	local parked = Kit.car(parent, (pl.spot.seed or 1) + 3)
	if parked then
		Kit.park(parked, (pl.frame :: CFrame) * CFrame.new((BAY_B[1] + BAY_B[2]) / 2, LIFT_UP + 1.75, CAR_Z) * CFrame.Angles(0, math.pi, 0))
		g.parked = parked
	end
	pcall(drum, c, "LooseTyre", (BAY_B[1] + BAY_B[2]) / 2 + 3, 1.3, CAR_Z + 5, 2.4, 1, "#1b1b1b", Enum.Material.Rubber)
	pl.garage = g
end

-- The shift's state onto the bay: call a car in for an order; when it's served, fit its part and
-- send it off.
function BizGarage.update(pl: any, info: any)
	local g = pl.garage
	if not g then
		return
	end
	local open = info ~= nil and info.open
	local want = open and info.order and #info.order > 0
	local waiting = if open then info.waiting else 0
	if g.phase == "wait" or g.phase == "in" then
		-- (Served: the queue got shorter, or the order went.)
		if not want or waiting < (g.waiting or 0) then
			g.phase, g.t = "done", 0
		end
	end
	if want and g.phase == "none" then
		g.n += 1
		local car = Kit.car(g.parent, (pl.spot.seed or 1) * 31 + g.n * 7)
		if car then
			g.car = car
			g.phase, g.t = "in", 0
		end
	end
	if want then
		g.mod = modOf(info.order)
	end
	g.waiting = waiting
end

local function place(pl: any, g: any, z: number, lift: number, show: number)
	local car = g.car
	if not car then
		return
	end
	local cf = (pl.frame :: CFrame) * CFrame.new(CAR_X, 0.24 + lift, z) * CFrame.Angles(0, math.pi, 0)
	show = math.clamp(show, 0.05, 1)
	if math.abs(car.model:GetScale() - car.k * show) > 1e-3 then
		car.model:ScaleTo(car.k * show)
	end
	car.model:PivotTo(cf)
	Kit.roll(car, cf, show)
end

local function raise(pl: any, g: any, up: number)
	if math.abs(up - g.up) < 1e-3 then
		return
	end
	g.up = up
	for i, a in g.arms do
		a.CFrame = (pl.frame :: CFrame) * CFrame.new(0, up, 0) * g.armAt[i]
	end
end

local IN_TIME, OUT_TIME, LIFT_TIME = 3.2, 3, 1.4
local START_Z = 26

function BizGarage.step(pl: any, _time: number, dt: number)
	local g = pl.garage
	if not g then
		return
	end
	g.t += dt
	local ease = function(x: number): number
		x = math.clamp(x, 0, 1)
		return x * x * (3 - 2 * x)
	end
	if g.phase == "in" then
		local k = ease(g.t / IN_TIME)
		place(pl, g, START_Z + (CAR_Z - START_Z) * k, 0, g.t / 0.6)
		raise(pl, g, 0)
		if g.t >= IN_TIME then
			g.phase, g.t = "wait", 0
		end
	elseif g.phase == "wait" then
		local up = LIFT_UP * ease(g.t / LIFT_TIME)
		place(pl, g, CAR_Z, up, 1)
		raise(pl, g, up)
	elseif g.phase == "done" then
		-- The part goes on, the lift comes down, the car backs out to the street.
		if g.mod and not g.fitted then
			g.fitted = true
			fitMod(g, g.mod)
		end
		local down = LIFT_UP * (1 - ease(g.t / LIFT_TIME)) * math.min(1, g.up / LIFT_UP + 0.001)
		if g.t < LIFT_TIME then
			place(pl, g, CAR_Z, down, 1)
			raise(pl, g, down)
		else
			local k = ease((g.t - LIFT_TIME) / OUT_TIME)
			raise(pl, g, 0)
			place(pl, g, CAR_Z + (START_Z - CAR_Z) * k, 0, (LIFT_TIME + OUT_TIME - g.t) / 0.6)
			if g.t >= LIFT_TIME + OUT_TIME then
				if g.car then
					g.car.model:Destroy()
				end
				g.car, g.fitted, g.mod = nil, nil, nil
				g.phase, g.t = "none", 0
			end
		end
	end
end

-- The car on the lift: its model, once it's there.
function BizGarage.car(pl: any): Model?
	local g = pl and pl.garage
	return if g and g.car and (g.phase == "wait" or g.phase == "in") then g.car.model else nil
end

return BizGarage
