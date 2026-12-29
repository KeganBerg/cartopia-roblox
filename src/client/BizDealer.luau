--!strict
-- The car dealership on Auto Row (shared/AutoRow, shared/Business "dealer"), for client/Business.
--
-- In the world: a glass showroom under a flat roof with a deep canopy over its front, its name board
-- on the canopy's fascia and on a pylon out on the forecourt (FOR LEASE while nobody has it). On the
-- white floor the four cars a buyer can ask for, each on its own plinth with its price on a stand in
-- front (the turntable's car turns slowly); the sales desk at the right end, where the owner stands
-- and the buyer waits. Out front, a row of everyday cars for sale under bunting, and the TEST DRIVE
-- bay at the forecourt's right edge, where the drive starts and ends.
--
-- While its owner's shift is open and a buyer waits: each floor car has a "Test drive" prompt (E).
-- The drive itself (out to the flag down the street and back) is the server's (server/Business);
-- here are its flag and ring, the GPS line, and whether the car came back without a scratch.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SignText = require(Shared:WaitForChild("SignText")) :: any
local Rules = require(Shared:WaitForChild("Business")) :: any
local BizSpots = require(Shared:WaitForChild("BizSpots")) :: any
local Models = Shared:WaitForChild("Models")
local Builder = require(Models:WaitForChild("Builder")) :: any
local Paint = require(Models:WaitForChild("Paint")) :: any

local BizGarage = require(script.Parent:WaitForChild("BizGarage")) :: any
local Kit = require(script.Parent:WaitForChild("Centres"):WaitForChild("Kit")) :: any

local K = BizGarage.kit
local part, box, wall, drum, board, planter, prepare = K.part, K.box, K.wall, K.drum, K.board, K.planter, K.prepare

local GroundMark = require(script.Parent.GroundMark) :: any

local BizDealer = {}

BizDealer.DRIVE_PROMPT = "BizTestDrive"
BizDealer.SCALE = 0.8 -- the size cars are driven at (server/Drive.SCALE)

-- The shell, in the lot's frame (studs; +z to the street): x from -W to W, z from BACK to FRONT.
local W, BACK, FRONT, H = 32, -18.5, 5, 15
local CANOPY = 4.5 -- how far the canopy reaches out over the forecourt
local DOOR = { 15, 21 } -- the doorway's x from and to

local WHITE = "#f5f7f8"
local NAVY = "#1c2a3a"
local STEEL = "#b0bec5"
local GOLD = "#ffc94a"
local FLOOR = "#eef1f3"

type Ctx = { frame: CFrame, parent: Instance, small: boolean }

-- ---- The building ------------------------------------------------------------------------------

local function shell(c: Ctx, name: any)
	-- Floor: big pale tiles with dark joints, a granite step at the front.
	box(c, "ShowFloor", 0, 0.15, (BACK + FRONT) / 2, W * 2 - 1, 0.3, FRONT - BACK - 0.6, FLOOR, Enum.Material.Marble)
	for x = -W + 6, W - 6, 6 do
		box(c, "TileJoint", x, 0.31, (BACK + FRONT) / 2, 0.08, 0.02, FRONT - BACK - 1, "#cfd6db")
	end
	for z = BACK + 5, FRONT - 1, 6 do
		box(c, "TileJoint", 0, 0.31, z, W * 2 - 1.5, 0.02, 0.08, "#cfd6db")
	end
	box(c, "Step", 0, 0.2, FRONT + 0.7, W * 2 + 1, 0.4, 1.4, "#5f6b73", Enum.Material.Granite)
	-- Back wall: white with a navy feature band and a gold line; solid sides with glass to the front.
	wall(c, "BackWall", 0, H / 2, BACK, W * 2, H, 1, WHITE, Enum.Material.SmoothPlastic)
	box(c, "FeatureBand", -8, 6.5, BACK + 0.55, 40, 5, 0.1, NAVY)
	box(c, "FeatureLine", -8, 3.85, BACK + 0.62, 40, 0.3, 0.05, GOLD, Enum.Material.Neon)
	for _, sd in { -1, 1 } do
		wall(c, "SideWall", sd * W, H / 2, BACK + 6, 1, H, 12, WHITE)
		local g = box(c, "SideGlass", sd * W, 7, (BACK + 12 + FRONT) / 2, 0.3, 12, FRONT - BACK - 12, "#a9d8f0", Enum.Material.SmoothPlastic)
		g.Transparency = 0.62
		g.Reflectance = 0.12
		g.CanCollide = true
		box(c, "SideTop", sd * W, H - 1, (BACK + 12 + FRONT) / 2, 1, 2, FRONT - BACK - 12, NAVY, Enum.Material.Metal)
		box(c, "SideSill", sd * W, 0.6, (BACK + 12 + FRONT) / 2, 1, 1.2, FRONT - BACK - 12, NAVY, Enum.Material.Metal)
	end
	-- The front: floor-to-ceiling glass between slim white columns, the doorway open on the right.
	local cols = { -W, -20, -8, 4, DOOR[1], DOOR[2], W }
	for _, x in cols do
		wall(c, "Column", x, H / 2, FRONT, 1.2, H, 1.2, WHITE)
	end
	for k = 1, #cols - 1 do
		local a, b = cols[k], cols[k + 1]
		if a == DOOR[1] then
			-- The doorway: sliding glass leaves drawn back to each side, a mat on the floor.
			for _, sd in { -1, 1 } do
				local leaf = box(c, "DoorLeaf", (a + b) / 2 + sd * 2.6, 5.6, FRONT - 0.5, 1.6, 10.6, 0.2, "#bfe6f7", Enum.Material.SmoothPlastic)
				leaf.Transparency = 0.5
				leaf.Reflectance = 0.12
			end
			box(c, "DoorTrack", (a + b) / 2, 11.1, FRONT, b - a, 0.5, 0.9, STEEL, Enum.Material.Metal)
			box(c, "DoorMat", (a + b) / 2, 0.33, FRONT - 1.6, b - a - 1.2, 0.04, 2.4, "#37474f", Enum.Material.Fabric)
		else
			-- (SmoothPlastic, not Glass: Roblox draws no sign words behind Glass, so the price tags
			-- read blank from the forecourt. Studio play-test 2026-12-25.)
			local g = box(c, "FrontGlass", (a + b) / 2, 6.3, FRONT, b - a - 1.2, 11.4, 0.3, "#a9d8f0", Enum.Material.SmoothPlastic)
			g.Transparency = 0.62
			g.Reflectance = 0.12
			g.CanCollide = true
			box(c, "Transom", (a + b) / 2, 12.2, FRONT, b - a - 1.2, 0.35, 0.5, STEEL, Enum.Material.Metal)
			box(c, "GlassFoot", (a + b) / 2, 0.55, FRONT, b - a - 1.2, 0.5, 0.5, STEEL, Enum.Material.Metal)
		end
	end
	-- Roof and canopy: a slab over it all, reaching out over the forecourt on slim posts, its navy
	-- fascia carrying the name board, downlights under it.
	box(c, "Roof", 0, H + 0.3, (BACK + FRONT + CANOPY) / 2, W * 2 + 1.5, 0.6, FRONT - BACK + CANOPY + 0.6, "#eceff1", Enum.Material.Concrete)
	box(c, "Fascia", 0, H - 0.8, FRONT + CANOPY, W * 2 + 1.5, 2.8, 0.8, NAVY, Enum.Material.Metal)
	box(c, "FasciaLine", 0, H - 2.25, FRONT + CANOPY + 0.42, W * 2 + 1.5, 0.18, 0.06, GOLD, Enum.Material.Neon)
	for _, sd in { -1, 1 } do
		box(c, "Parapet", sd * (W + 0.5), H + 1.1, (BACK + FRONT) / 2, 0.6, 1.2, FRONT - BACK, NAVY)
	end
	box(c, "Parapet", 0, H + 1.1, BACK - 0.2, W * 2 + 1.6, 1.2, 0.6, NAVY)
	for _, x in { -W + 1, W - 1 } do
		drum(c, "CanopyPost", x, (H - 2.2) / 2, FRONT + CANOPY - 0.6, 0.7, H - 2.2, WHITE, Enum.Material.Metal)
	end
	board(c, "BizSign", -6, H + 2.6, FRONT + CANOPY + 0.1, 34, 4.2, name.text, name.bg, name.fg, name.edge)
	for _, x in { -24, -12, 0, 12, 24 } do
		local lamp = box(c, "Downlight", x, H - 0.05, FRONT + CANOPY / 2, 1, 0.1, 1, "#fffbe8", Enum.Material.Neon)
		if not c.small then
			local light = Instance.new("SpotLight")
			light.Face = Enum.NormalId.Bottom
			light.Range = 14
			light.Angle = 70
			light.Brightness = 1
			light.Color = Color3.fromHex("#fff4dc")
			light.Shadows = false
			light.Parent = lamp
		end
	end
	-- Inside: rows of panel lights in the ceiling.
	for _, x in { -24, -12, 0, 12, 24 } do
		for _, z in { -13, -4 } do
			local panel = box(c, "CeilingLight", x, H - 0.1, z, 3, 0.1, 3, "#ffffff", Enum.Material.Neon)
			if not c.small and z == -4 then
				local light = Instance.new("SurfaceLight")
				light.Face = Enum.NormalId.Bottom
				light.Range = 16
				light.Brightness = 1
				light.Angle = 120
				light.Shadows = false
				light.Parent = panel
			end
		end
	end
end

-- The sales desk at the right end: a curved-front counter with a monitor, the chairs, a plant and
-- the keys board behind.
local function desk(c: Ctx)
	local sx, sz = BizSpots.DEALER_STAND[1], BizSpots.DEALER_STAND[2]
	local dz = (sz + BizSpots.DEALER_BUYER[2]) / 2
	box(c, "Desk", sx, 1.8, dz, 7, 3.6, 1.6, NAVY, Enum.Material.SmoothPlastic)
	box(c, "DeskTop", sx, 3.7, dz, 7.6, 0.2, 2.2, WHITE, Enum.Material.Marble)
	box(c, "DeskStripe", sx, 2.6, dz + 0.82, 7, 0.2, 0.05, GOLD, Enum.Material.Neon)
	box(c, "Monitor", sx - 1.6, 4.8, dz - 0.4, 2, 1.3, 0.12, "#111111")
	box(c, "MonitorStand", sx - 1.6, 4.05, dz - 0.4, 0.3, 0.5, 0.3, "#555555")
	box(c, "KeyTray", sx + 2, 3.85, dz, 1.4, 0.1, 0.9, "#9e9e9e", Enum.Material.Metal)
	for k = 0, 2 do
		box(c, "CarKey", sx + 1.6 + k * 0.4, 3.95, dz, 0.2, 0.06, 0.5, ({ "#d32f2f", "#1e5bd8", "#212121" })[k + 1])
	end
	-- (Buyer's chairs in front, the owner's behind.)
	for _, x in { sx - 2, sx + 2 } do
		box(c, "Chair", x, 1.5, dz + 2.6, 1.6, 0.35, 1.6, "#eceff1")
		box(c, "ChairBack", x, 2.6, dz + 3.35, 1.6, 1.8, 0.25, "#eceff1")
		box(c, "ChairLeg", x, 0.75, dz + 2.6, 0.25, 1.2, 0.25, STEEL, Enum.Material.Metal)
	end
	-- The keys board and a plant against the back wall.
	box(c, "KeyBoard", sx, 7, BACK + 0.6, 6, 3.4, 0.15, "#263238")
	for k = 0, 9 do
		local x = sx - 2.4 + (k % 5) * 1.2
		local y = 7.8 - math.floor(k / 5) * 1.5
		box(c, "Hook", x, y, BACK + 0.72, 0.12, 0.12, 0.2, STEEL, Enum.Material.Metal)
		box(c, "Fob", x, y - 0.4, BACK + 0.75, 0.3, 0.5, 0.1, ({ "#d32f2f", "#1e5bd8", "#2e7d32", "#ffc107", "#fafafa" })[k % 5 + 1])
	end
	for _, x in { W - 2.5, DOOR[1] - 3 } do
		box(c, "PlantPot", x, 1.2, BACK + 2.5, 2, 2.4, 2, "#fafafa", Enum.Material.SmoothPlastic)
		part(c, "Plant", Vector3.new(2.6, 3.4, 2.6), CFrame.new(x, 4, BACK + 2.5), "#3f7d3a", Enum.Material.Grass, Enum.PartType.Ball)
	end
	-- Low glass screen between the desk and the showroom floor.
	local screen = box(c, "Screen", DOOR[1] - 4, 2, -9, 0.2, 3.6, 10, "#cfeaf7", Enum.Material.Glass)
	screen.Transparency = 0.55
	box(c, "ScreenCap", DOOR[1] - 4, 3.85, -9, 0.3, 0.15, 10, STEEL, Enum.Material.Metal)
end

-- A plinth under a floor car, turned with it (the turntable is round and turns), its price on a
-- stand in front.
local function plinth(c: Ctx, x: number, z: number, yaw: number, turn: boolean, price: number)
	if turn then
		drum(c, "Turntable", x, 0.45, z, 13, 0.3, "#263238", Enum.Material.Metal)
		drum(c, "TurntableRim", x, 0.4, z, 13.6, 0.2, GOLD, Enum.Material.Metal)
	else
		local at = CFrame.new(x, 0.45, z) * CFrame.Angles(0, yaw, 0)
		part(c, "Plinth", Vector3.new(8.4, 0.3, 14), at, "#263238", Enum.Material.Metal)
		part(c, "PlinthEdge", Vector3.new(8.8, 0.1, 14.4), at * CFrame.new(0, -0.13, 0), GOLD, Enum.Material.Neon)
	end
	local text = if price >= 1000 then `💰 {math.floor(price / 1000)}K` else `💰 {price}`
	local sx = if turn then x + 8 else x + 3.6
	local sz = if turn then z + 2.2 else z + 6.6
	box(c, "TagPost", sx, 1.6, sz, 0.25, 3.2, 0.25, STEEL, Enum.Material.Metal)
	board(c, "PriceTag", sx, 3.6, sz + 0.2, 3.2, 1.3, text, WHITE, NAVY, "#0e1620", { pps = 90 })
end

-- The forecourt: everyday cars for sale under bunting, the TEST DRIVE bay, the pylon, planters.
local function forecourt(c: Ctx, name: any, seed: number)
	-- The forecourt's cars in a row facing the street, clear of the way to the door.
	local cars = {}
	for k = 0, 2 do
		local x = -27 + k * 10
		box(c, "LotBay", x - 4.6, 0.06, 13.2, 0.3, 0.04, 9, "#fafafa")
		local car = Kit.car(c.parent, seed * 13 + k * 5 + 1)
		if car then
			Kit.park(car, c.frame * CFrame.new(x, 0.1, 13.2))
			table.insert(cars, car)
		end
	end
	box(c, "LotBay", 2.4, 0.06, 13.2, 0.3, 0.04, 9, "#fafafa")
	-- (Feather flags at the forecourt's corners, in the sign's colours with a gold edge.)
	for _, x in { -33, 9 } do
		drum(c, "FlagPole", x, 6, 21.5, 0.3, 12, STEEL, Enum.Material.Metal)
		box(c, "FlagFoot", x, 0.25, 21.5, 1.6, 0.5, 1.6, "#455a64", Enum.Material.Metal)
		local banner = box(c, "Feather", x + 1, 7.6, 21.5, 1.8, 8, 0.08, name.bg, Enum.Material.Fabric)
		banner.Color = Color3.fromHex(name.bg)
		box(c, "FeatherEdge", x + 1.95, 7.6, 21.5, 0.2, 8, 0.1, GOLD, Enum.Material.Fabric)
		box(c, "FeatherTop", x + 1, 11.7, 21.5, 1.8, 0.2, 0.1, GOLD, Enum.Material.Fabric)
		-- (Printed both sides: SALE down the flag in gold.)
		for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
			local g = Instance.new("SurfaceGui")
			g.Face = face
			g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			g.PixelsPerStud = 40
			g.LightInfluence = 0.3
			local l = Instance.new("TextLabel")
			l.Name = "Words"
			l.AnchorPoint = Vector2.new(0.5, 0.5)
			l.Position = UDim2.fromScale(0.5, 0.5)
			l.Size = UDim2.fromOffset(290, 64)
			l.Rotation = -90
			l.BackgroundTransparency = 1
			l.Text = "SALE"
			l.TextScaled = true
			l.FontFace = Font.fromEnum(Enum.Font.LuckiestGuy)
			l.TextColor3 = Color3.fromHex(GOLD)
			local st = Instance.new("UIStroke")
			st.Color = Color3.fromHex("#0e1620")
			st.Thickness = 3
			st.LineJoinMode = Enum.LineJoinMode.Round
			st.Parent = l
			SignText.mark(l)
			l.Parent = g
			g.Parent = banner
		end
	end
	-- The TEST DRIVE bay: a chequered start line, yellow lines and its sign.
	local tx, tz = BizSpots.DEALER_DRIVE[1], BizSpots.DEALER_DRIVE[2]
	for _, sd in { -1, 1 } do
		box(c, "DriveLine", tx + sd * 4.2, 0.06, tz, 0.4, 0.04, 12, "#ffca28")
	end
	for k = 0, 7 do
		for row = 0, 1 do
			if (k + row) % 2 == 0 then
				box(c, "Chequer", tx - 3.5 + k, 0.07, tz + 5.4 + row, 1, 0.04, 1, "#111111")
			else
				box(c, "Chequer", tx - 3.5 + k, 0.07, tz + 5.4 + row, 1, 0.04, 1, "#fafafa")
			end
		end
	end
	-- (Its sign reads both ways: to the street, and to the driver sitting in the bay.)
	box(c, "DrivePost", tx + 5.6, 3, tz - 3, 0.3, 6, 0.3, NAVY, Enum.Material.Metal)
	board(c, "DriveSign", tx + 5.6, 6.6, tz - 2.65, 5.6, 1.8, "TEST DRIVE", "#111111", "#ffffff", "#000000")
	board(c, "DriveSignBack", tx + 5.6, 6.6, tz - 3.35, 5.6, 1.8, "TEST DRIVE", "#111111", "#ffffff", "#000000", { back = true })
	-- The pylon at the street corner: the name over CAR DEALERSHIP.
	local px, pz = -36, 17
	box(c, "PylonFoot", px, 0.6, pz, 3.6, 1.2, 3.6, "#8d9599", Enum.Material.Granite)
	box(c, "PylonPole", px, 9, pz, 1.4, 16, 1.4, NAVY, Enum.Material.Metal)
	for _, y in { 1.8, 5 } do
		box(c, "PylonCollar", px, y, pz, 1.8, 0.4, 1.8, "#0e1620", Enum.Material.Metal)
	end
	-- (In front of the pole, its frame's back clear of the pole's face: the pole cut through the
	-- words at 0.5. Studio play-test 2026-12-25.)
	board(c, "PylonName", px, 19.5, pz + 1.1, 9.4, 3.8, name.text, name.bg, name.fg, name.edge)
	board(c, "PylonSub", px, 15, pz + 1.1, 8.6, 2.4, "CAR DEALERSHIP", NAVY, GOLD, "#0e1620")
	for _, sd in { -1, 1 } do
		box(c, "PylonLampArm", px + sd * 3.2, 22.3, pz + 1.9, 0.2, 0.2, 1.4, "#263238", Enum.Material.Metal)
		local lamp = box(c, "PylonLamp", px + sd * 3.2, 22.1, pz + 2.6, 1.2, 0.35, 0.5, "#fff3c4", Enum.Material.Neon)
		local light = Instance.new("SpotLight")
		light.Face = Enum.NormalId.Bottom
		light.Range = 8
		light.Angle = 70
		light.Brightness = 1.2
		light.Shadows = false
		light.Parent = lamp
	end
	local rng = Random.new(5527)
	planter(c, rng, -38.5, -19.2, 38.5, -19.2)
	planter(c, rng, -38.6, -16, -38.6, 8)
	planter(c, rng, 38.6, -16, 38.6, 2)
	return cars
end

-- ---- The floor cars ----------------------------------------------------------------------------

local function floorCar(c: Ctx, it: any, x: number, z: number, yaw: number): Model?
	local ok, m = pcall(function(): Model?
		local fresh = Builder.build(it.car)
		if not fresh then
			return nil
		end
		Paint.apply(fresh, Paint.jobOf({ color = it.paint }))
		prepare(fresh)
		if math.abs(fresh:GetScale() - BizDealer.SCALE) > 1e-3 then
			fresh:ScaleTo(BizDealer.SCALE)
		end
		fresh:PivotTo(c.frame * CFrame.new(x, 0.6, z) * CFrame.Angles(0, yaw, 0))
		fresh:SetAttribute("Model", it.car)
		fresh.Parent = c.parent
		return fresh
	end)
	return if ok then m else nil
end

-- ---- What client/Business calls --------------------------------------------------------------------

function BizDealer.build(pl: any, info: any, parent: Instance, small: boolean)
	local c: Ctx = { frame = pl.frame, parent = parent, small = small }
	local name = BizGarage.kit.nameOf(info)
	local kind = Rules.kind("dealer")
	local d: any = { cars = {}, prompts = {}, turn = nil, parent = parent }
	local ok, err = pcall(function()
		shell(c, name)
		desk(c)
		d.lot = forecourt(c, name, pl.spot.seed or 1)
		for k, it in kind.items do
			local at = BizSpots.DEALER_CARS[k]
			local turn = k == #kind.items
			plinth(c, at[1], at[2], at[3], turn, it.price or 0)
			local m = floorCar(c, it, at[1], at[2], at[3])
			if m then
				d.cars[it.id] = m
				if turn then
					d.turn = { model = m, x = at[1], z = at[2], yaw = at[3] }
				end
			end
			-- Its prompt, at the car's side: "Test drive" (E), only while there's a buyer.
			local anchor = part(c, "DriveAnchor", Vector3.new(0.2, 0.2, 0.2), CFrame.new(at[1], 3, at[2]), WHITE)
			anchor.Transparency = 1
			local prompt = Instance.new("ProximityPrompt")
			prompt.Name = BizDealer.DRIVE_PROMPT
			prompt.ActionText = "Test drive"
			prompt.ObjectText = it.name
			prompt.KeyboardKeyCode = Enum.KeyCode.E
			prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
			prompt.HoldDuration = 0
			prompt.MaxActivationDistance = 9
			prompt.RequiresLineOfSight = false
			prompt.Enabled = false
			prompt:SetAttribute("Kind", "dealer")
			prompt:SetAttribute("Car", it.id)
			prompt.Parent = anchor
			d.prompts[it.id] = prompt
		end
	end)
	if not ok then
		warn("[BizDealer] " .. tostring(err))
	end
	pl.dealer = d
end

-- The shift's state onto the floor: the prompts on while it's yours, open, a buyer waiting and no
-- drive under way; the car out on its drive gone from its plinth.
function BizDealer.update(pl: any, info: any, mine: boolean, drive: any)
	local d = pl.dealer
	if not d then
		return
	end
	local open = info ~= nil and info.open
	local want = open and mine and info.order and #info.order > 0 and drive == nil
	for _, p in d.prompts do
		p.Enabled = want == true
	end
	local out = if drive and not drive.done then drive.car else nil
	for id, m in d.cars do
		local hidden = out == id and mine
		for _, x in m:GetDescendants() do
			if x:IsA("BasePart") then
				x.LocalTransparencyModifier = if hidden then 1 else 0
			end
		end
	end
end

-- The turntable's car turns slowly.
function BizDealer.step(pl: any, t: number, _dt: number)
	local d = pl.dealer
	local tt = d and d.turn
	if not tt or not tt.model.Parent then
		return
	end
	tt.model:PivotTo((pl.frame :: CFrame) * CFrame.new(tt.x, 0.6, tt.z) * CFrame.Angles(0, tt.yaw + t * 0.25, 0))
end

-- ---- The drive: its markers and whether the car came back clean -----------------------------------

local marker: Model? = nil
local markerAt: Vector3? = nil

local function dropMarker()
	if marker then
		marker:Destroy()
	end
	marker, markerAt = nil, nil
end

-- A chequered flag on a tall pole and a gold bay painted on the road where the drive's next leg ends.
local function showMarker(x: number, z: number, flag: boolean)
	local at = Vector3.new(x, 0, z)
	if markerAt and (markerAt - at).Magnitude < 1 then
		return
	end
	dropMarker()
	local ray = workspace:Raycast(Vector3.new(x, 400, z), Vector3.new(0, -800, 0))
	local y = if ray then ray.Position.Y else 0
	local m = Instance.new("Model")
	m.Name = "TestDriveMarker"
	local function piece(name: string, size: Vector3, cf: CFrame, hex: string, mat: Enum.Material, shape: Enum.PartType?): BasePart
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		if shape then
			p.Shape = shape
		end
		p.Size = size
		p.CFrame = cf
		p.Color = Color3.fromHex(hex)
		p.Material = mat
		p.Parent = m
		return p
	end
	local base = CFrame.new(x, y, z)
	-- (The bay, square to the way there.)
	local me = game:GetService("Players").LocalPlayer.Character
	local from = if me then me:GetPivot().Position else at
	local way = Vector3.new(x - from.X, 0, z - from.Z)
	local turn = if way.Magnitude > 1 then math.atan2(-way.Z, way.X) else 0
	GroundMark.bay(m, base * CFrame.Angles(0, turn, 0), Color3.fromHex(GOLD), 30, 14)
	if flag then
		piece("Pole", Vector3.new(0.5, 22, 0.5), base * CFrame.new(0, 11, 0), "#eceff1", Enum.Material.Metal)
		for i = 0, 5 do
			for j = 0, 3 do
				piece("Flag", Vector3.new(1.2, 1.2, 0.1), base * CFrame.new(0.85 + i * 1.2, 21 - j * 1.2, 0), if (i + j) % 2 == 0 then "#111111" else "#fafafa", Enum.Material.SmoothPlastic)
			end
		end
	end
	local beam = piece("Beam", Vector3.new(4, 60, 4), base * CFrame.new(0, 30, 0), GOLD, Enum.Material.Neon)
	beam.Transparency = 0.88
	m.Parent = workspace
	marker, markerAt = m, at
end

local watch: any = nil -- the drive being watched: { car, speed, dented }

-- Each frame while a test drive is under way: the marker for its leg, and a hard knock (the speed
-- falling off a cliff) counts as a dent.
function BizDealer.track(drive: any, car: BasePart?)
	if not drive or drive.done then
		dropMarker()
		watch = if drive and drive.done then watch else nil
		return
	end
	if not watch or watch.car ~= drive.car then
		watch = { car = drive.car, speed = 0, dented = false }
	end
	local w = watch :: any
	if drive.leg == 1 and drive.far then
		showMarker(drive.far[1], drive.far[2], true)
	elseif drive.back then
		showMarker(drive.back[1], drive.back[2], false)
	end
	if car then
		local v = car.AssemblyLinearVelocity
		local speed = Vector3.new(v.X, 0, v.Z).Magnitude
		if w.speed > 45 and speed < w.speed * 0.4 then
			w.dented = true
		end
		w.speed = w.speed + (speed - w.speed) * 0.5
	end
end

-- Whether the drive that just ended came back without a knock (then forgets it).
function BizDealer.clean(): boolean
	local ok = watch == nil or not watch.dented
	watch = nil
	return ok
end

function BizDealer.dented(): boolean
	return watch ~= nil and watch.dented
end


return BizDealer
