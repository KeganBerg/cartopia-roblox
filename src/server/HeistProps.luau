--!strict
-- The heist props the server puts in the world (server/Heists runs the heist): the planning table's
-- prompt in The Hideout, and for each crew at its bank the alarm panel by the vault, the vault door
-- (it swings open when the drill's done; client/Heist hides the shop's own vault door meanwhile),
-- the drill on its tripod, the cash bags on the floor (and on a crew member's back), the shelves of
-- gold and cash inside the open vault, the red alarm beacons over the bank's door and the getaway
-- van at the kerb. Every prompt: E on a keyboard, a tap on phones, X on a pad.

local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Heists = require(Shared:WaitForChild("Heists")) :: any
local Reserve = require(Shared:WaitForChild("Reserve")) :: any
local SignText = require(Shared:WaitForChild("SignText")) :: any

local Props = {}

local HALF_PI = math.pi / 2
local STEEL = "#8d99a1"
local STEEL_D = "#4d575e"
local GOLD = "#e3b341"

local function part(parent: Instance, name: string, shape: string, size: Vector3, cf: CFrame, color: string, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = true
	if shape == "Cylinder" then
		p.Shape = Enum.PartType.Cylinder
	elseif shape == "Ball" then
		p.Shape = Enum.PartType.Ball
	end
	p.Size = size
	p.CFrame = cf
	p.Color = Color3.fromHex(color)
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function prompt(parent: Instance, name: string, action: string, object: string, hold: number, range: number): ProximityPrompt
	local pr = Instance.new("ProximityPrompt")
	pr.Name = name
	pr.ActionText = action
	pr.ObjectText = object
	pr.HoldDuration = hold
	pr.MaxActivationDistance = range
	pr.RequiresLineOfSight = false
	pr.Parent = parent
	return pr
end

-- A ring of `n` blocks (radius r, `thick` across, `depth` deep) round the local Z axis of `cf`.
local function ring(parent: Instance, name: string, cf: CFrame, r: number, thick: number, depth: number, n: number, color: string, material: Enum.Material)
	local seg = 2 * math.pi * r / n + 0.08
	for k = 0, n - 1 do
		local a = k * 2 * math.pi / n
		part(parent, name, "Block", Vector3.new(seg, thick, depth), cf * CFrame.Angles(0, 0, a) * CFrame.new(0, r, 0), color, material)
	end
end

-- A label on one face of a part (w x h studs): Luckiest Guy with a clear margin round it, its
-- capitals in the middle (SignText.pad, SignText.mark), as client/Farmland letters signs.
local function label(p: BasePart, text: string, color: string, face: Enum.NormalId?, w: number, h: number)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face or Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0.6
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.Text = text
	t.TextScaled = true
	t.TextColor3 = Color3.fromHex(color)
	t.FontFace = Font.new("rbxasset://fonts/families/LuckiestGuy.json")
	SignText.pad(t, w * 40, h * 40, 0.2)
	SignText.mark(t, "LuckiestGuy")
	t.Parent = gui
	gui.Parent = p
end

---------------------------------------------------------------------------------------------------
-- The planning table in The Hideout.

function Props.table(parent: Instance): ProximityPrompt
	local T = Reserve.TABLE
	local x, z = Reserve.toWorld(T.a, T.l)
	local spot = part(parent, "HeistTable", "Block", Vector3.new(2, 1, 2), CFrame.new(x, Reserve.worldY(Reserve.G + 4.2), z), "#ffffff")
	spot.Transparency = 1
	spot.CastShadow = false
	return prompt(spot, "Plan", "Plan a heist", "Planning table", 0, 12)
end

---------------------------------------------------------------------------------------------------
-- This week's BIGGEST SCORE board on The Hideout's side wall (between the side door and the front
-- corner, facing into the garage): a dark green board in a gold frame, a gold bag on a plaque over
-- it, two brass lamps lighting it. Returns its face (server/Heists draws the rows on it).

Props.BOARD = { l = -138, w = 13, h = 7.4, y = 8.9 } -- along the wall, size, middle over the floor

function Props.board(parent: Instance): BasePart
	local B = Props.BOARD
	local a = Reserve.GARAGE.a1 - 1.2
	local x, z = Reserve.toWorld(a, B.l)
	local ix, iz = Reserve.toWorld(a - 1, B.l)
	local y = Reserve.worldY(Reserve.G + B.y)
	-- (Its front, -Z, toward the garage's middle.)
	local base = CFrame.lookAt(Vector3.new(x, y, z), Vector3.new(ix, y, iz))
	local m = Instance.new("Model")
	m.Name = "BiggestScore"
	local face = part(m, "Board", "Block", Vector3.new(B.w, B.h, 0.2), base * CFrame.new(0, 0, -0.1), "#12321f", Enum.Material.SmoothPlastic)
	part(m, "Backing", "Block", Vector3.new(B.w + 0.4, B.h + 0.4, 0.2), base * CFrame.new(0, 0, 0.1), "#0b1f14", Enum.Material.Wood)
	-- The gold frame: four bars proud of the face, round knobs at the corners.
	for _, e in { -1, 1 } do
		part(m, "Frame", "Block", Vector3.new(B.w + 0.9, 0.45, 0.4), base * CFrame.new(0, e * (B.h / 2 + 0.22), -0.15), GOLD, Enum.Material.Metal)
		part(m, "Frame", "Block", Vector3.new(0.45, B.h + 0.9, 0.4), base * CFrame.new(e * (B.w / 2 + 0.22), 0, -0.15), GOLD, Enum.Material.Metal)
		for _, f in { -1, 1 } do
			part(m, "FrameKnob", "Ball", Vector3.new(0.7, 0.7, 0.7), base * CFrame.new(e * (B.w / 2 + 0.22), f * (B.h / 2 + 0.22), -0.2), "#c99a2e", Enum.Material.Metal)
		end
	end
	-- A round trophy mount over it (dark wood in a gold rim, no lettering) with a gold bag on it.
	local top = B.h / 2 + 1.3
	part(m, "Mount", "Cylinder", Vector3.new(0.3, 2.3, 2.3), base * CFrame.new(0, top, -0.1) * CFrame.Angles(0, HALF_PI, 0), "#2b1d0e", Enum.Material.Wood)
	part(m, "MountRim", "Cylinder", Vector3.new(0.24, 2.6, 2.6), base * CFrame.new(0, top, -0.05) * CFrame.Angles(0, HALF_PI, 0), GOLD, Enum.Material.Metal)
	part(m, "MountShelf", "Block", Vector3.new(1.9, 0.18, 0.7), base * CFrame.new(0, top - 0.6, -0.5), GOLD, Enum.Material.Metal)
	local sack = part(m, "GoldBag", "Ball", Vector3.new(1.5, 1.3, 0.9), base * CFrame.new(0, top + 0.15, -0.6), GOLD, Enum.Material.Metal)
	part(m, "GoldBagNeck", "Cylinder", Vector3.new(0.45, 0.6, 0.6), sack.CFrame * CFrame.new(0, 0.75, 0) * CFrame.Angles(0, 0, HALF_PI), "#c99a2e", Enum.Material.Metal)
	part(m, "GoldBagTie", "Cylinder", Vector3.new(0.12, 0.68, 0.68), sack.CFrame * CFrame.new(0, 0.7, 0) * CFrame.Angles(0, 0, HALF_PI), "#7a4f12", Enum.Material.Fabric)
	-- Two brass picture lamps on arms over the frame.
	for _, e in { -1, 1 } do
		local at = base * CFrame.new(e * B.w * 0.3, B.h / 2 + 0.6, -0.2)
		part(m, "LampArm", "Block", Vector3.new(0.18, 0.18, 1.4), at * CFrame.new(0, 0.2, -0.6), "#b8862b", Enum.Material.Metal)
		local shade = part(m, "LampShade", "Cylinder", Vector3.new(1.6, 0.55, 0.55), at * CFrame.new(0, 0.2, -1.35), "#b8862b", Enum.Material.Metal)
		local glow = part(m, "LampGlow", "Block", Vector3.new(1.3, 0.1, 0.3), at * CFrame.new(0, -0.1, -1.35), "#fff1c4", Enum.Material.Neon)
		local light = Instance.new("SpotLight")
		light.Face = Enum.NormalId.Bottom
		light.Range = 9
		light.Angle = 80
		light.Brightness = 1.2
		light.Color = Color3.fromHex("#ffe2a8")
		light.Parent = glow
		local _ = shade
	end
	m.PrimaryPart = face
	m.Parent = parent
	return face
end

-- The board's rows: rank, the planner's name, the crew size and the take.
function Props.drawBoard(face: BasePart, rows: { any })
	local BOLD = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
	local gui = face:FindFirstChild("Rows") :: SurfaceGui?
	local TOP = 8
	if not gui then
		local g = Instance.new("SurfaceGui")
		g.Name = "Rows"
		g.Face = Enum.NormalId.Front
		g.CanvasSize = Vector2.new(520, 296)
		g.LightInfluence = 0
		g.MaxDistance = 200
		g.Parent = face
		local title = Instance.new("TextLabel")
		title.Name = "Title"
		title.BackgroundTransparency = 1
		title.Position = UDim2.fromOffset(0, 6)
		title.Size = UDim2.new(1, 0, 0, 48)
		title.Font = Enum.Font.LuckiestGuy
		title.TextScaled = true
		title.TextColor3 = Color3.fromHex("#ffd54a")
		title.Text = "💰 BIGGEST SCORE"
		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 3
		stroke.Color = Color3.fromHex("#2a1600")
		stroke.Parent = title
		SignText.mark(title, "LuckiestGuy")
		title.Parent = g
		for i = 1, TOP do
			local row = Instance.new("Frame")
			row.Name = `Row{i}`
			row.BackgroundColor3 = if i % 2 == 0 then Color3.fromHex("#1a4a2e") else Color3.fromHex("#215a38")
			row.BorderSizePixel = 0
			local col = (i - 1) // 4
			local line = (i - 1) % 4
			row.Position = UDim2.fromOffset(12 + col * 254, 62 + line * 56)
			row.Size = UDim2.fromOffset(242, 48)
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0, 10)
			corner.Parent = row
			local name = Instance.new("TextLabel")
			name.Name = "Name"
			name.BackgroundTransparency = 1
			name.Position = UDim2.fromOffset(8, 2)
			name.Size = UDim2.new(1, -16, 0, 24)
			name.FontFace = BOLD
			name.TextScaled = true
			name.TextXAlignment = Enum.TextXAlignment.Left -- signtext: a leaderboard's names line up on the left
			name.TextColor3 = Color3.new(1, 1, 1)
			name.Text = ""
			SignText.mark(name)
			name.Parent = row
			local take = Instance.new("TextLabel")
			take.Name = "Take"
			take.BackgroundTransparency = 1
			take.Position = UDim2.fromOffset(8, 25)
			take.Size = UDim2.new(1, -16, 0, 21)
			take.Font = Enum.Font.LuckiestGuy
			take.TextScaled = true
			take.TextXAlignment = Enum.TextXAlignment.Left -- signtext: a leaderboard's takes line up under the names
			SignText.mark(take, "LuckiestGuy")
			take.TextColor3 = Color3.fromHex("#ffd54a")
			take.Text = ""
			take.Parent = row
			row.Parent = g
		end
		gui = g
	end
	for i = 1, TOP do
		local row = (gui :: any):FindFirstChild(`Row{i}`) :: Frame?
		local r = rows[i]
		if row then
			local name = row:FindFirstChild("Name") :: TextLabel
			local take = row:FindFirstChild("Take") :: TextLabel
			row.Visible = r ~= nil or i == 1
			if r then
				local medal = if i == 1 then "🥇" elseif i == 2 then "🥈" elseif i == 3 then "🥉" else `{i}.`
				name.Text = `{medal} {r.name}`
				take.Text = `💰 {Heists.commas(r.coins)}  👥 {r.crew}`
			else
				name.Text = "🏦 Be the first!"
				take.Text = ""
			end
		end
	end
end

---------------------------------------------------------------------------------------------------
-- A crew's props at its bank.

local function frameOf(bank: any): CFrame
	return CFrame.new(bank.x, bank.y, bank.z) * CFrame.Angles(0, bank.yaw, 0)
end

-- A cash bag: a fat canvas sack, its neck tied with rope, a gold $ patch.
local function bag(parent: Instance, at: CFrame): Model
	local m = Instance.new("Model")
	m.Name = "CashBag"
	local body = part(m, "Body", "Ball", Vector3.new(2.3, 1.9, 2.1), at, "#40513c", Enum.Material.Fabric)
	part(m, "Base", "Cylinder", Vector3.new(0.5, 2, 2), at * CFrame.new(0, -0.7, 0) * CFrame.Angles(0, 0, HALF_PI), "#364532", Enum.Material.Fabric)
	part(m, "Neck", "Cylinder", Vector3.new(0.7, 0.8, 0.8), at * CFrame.new(0, 1.05, 0) * CFrame.Angles(0, 0, HALF_PI), "#40513c", Enum.Material.Fabric)
	part(m, "Tie", "Cylinder", Vector3.new(0.18, 0.92, 0.92), at * CFrame.new(0, 1.0, 0) * CFrame.Angles(0, 0, HALF_PI), "#c9a46a", Enum.Material.Fabric)
	part(m, "Top", "Ball", Vector3.new(0.9, 0.5, 0.9), at * CFrame.new(0, 1.45, 0), "#40513c", Enum.Material.Fabric)
	local patch = part(m, "Patch", "Cylinder", Vector3.new(0.06, 0.95, 0.95), at * CFrame.new(0, 0.05, -1.02) * CFrame.Angles(0, HALF_PI, 0), GOLD, Enum.Material.Metal)
	label(patch, "$", "#3a2a00", Enum.NormalId.Right, 0.95, 0.95)
	m.PrimaryPart = body
	m.Parent = parent
	return m
end

-- The vault door: a thick steel disc with a raised rim, a ring of bolts, the dial and the spoked
-- wheel. Built round its own middle (+Z toward the room), in a model pivoted at its hinge.
local function vaultDoor(parent: Instance, mid: CFrame, r: number, hx: number): Model
	local m = Instance.new("Model")
	m.Name = "VaultDoor"
	local disc = CFrame.Angles(0, HALF_PI, 0)
	part(m, "Disc", "Cylinder", Vector3.new(1.1, r * 2, r * 2), mid * disc, STEEL, Enum.Material.DiamondPlate)
	part(m, "Face", "Cylinder", Vector3.new(0.12, r * 2 - 1.2, r * 2 - 1.2), mid * CFrame.new(0, 0, 0.6) * disc, "#a7b3ba", Enum.Material.Metal)
	ring(m, "Rim", mid * CFrame.new(0, 0, 0.62), r - 0.3, 0.55, 0.3, 24, STEEL_D, Enum.Material.Metal)
	for k = 0, 11 do
		local a = k * math.pi / 6
		part(m, "Bolt", "Cylinder", Vector3.new(0.35, 0.42, 0.42), mid * CFrame.Angles(0, 0, a) * CFrame.new(0, r - 0.95, 0.75) * disc, GOLD, Enum.Material.Metal)
	end
	part(m, "Hub", "Cylinder", Vector3.new(0.7, 1.7, 1.7), mid * CFrame.new(0, 0, 0.95) * disc, "#cfd8dc", Enum.Material.Metal)
	for k = 0, 2 do
		part(m, "Spoke", "Block", Vector3.new(0.3, 4.6, 0.3), mid * CFrame.new(0, 0, 1.25) * CFrame.Angles(0, 0, k * math.pi / 3), "#cfd8dc", Enum.Material.Metal)
	end
	ring(m, "Wheel", mid * CFrame.new(0, 0, 1.25), 2.3, 0.3, 0.3, 14, "#cfd8dc", Enum.Material.Metal)
	for k = 0, 5 do
		part(m, "Knob", "Ball", Vector3.new(0.45, 0.45, 0.45), mid * CFrame.Angles(0, 0, k * math.pi / 3) * CFrame.new(0, 2.3, 1.25), GOLD, Enum.Material.Metal)
	end
	local dial = part(m, "Dial", "Cylinder", Vector3.new(0.3, 1.1, 1.1), mid * CFrame.new(r * 0.5, r * 0.45, 0.72) * disc, "#263238", Enum.Material.Metal)
	part(m, "DialMark", "Block", Vector3.new(0.08, 0.4, 0.06), dial.CFrame * CFrame.Angles(0, -HALF_PI, 0) * CFrame.new(0, 0.3, -0.16), GOLD, Enum.Material.Metal)
	-- Its inside, seen once it swings open: the gearbox in the middle and the locking bars out to
	-- the bolts round the rim, over a dark plate.
	part(m, "BackPlate", "Cylinder", Vector3.new(0.1, r * 2 - 0.9, r * 2 - 0.9), mid * CFrame.new(0, 0, -0.58) * disc, STEEL_D, Enum.Material.Metal)
	for k = 0, 7 do
		local arm = mid * CFrame.Angles(0, 0, k * math.pi / 4)
		part(m, "LockBar", "Block", Vector3.new(0.42, r - 1.5, 0.3), arm * CFrame.new(0, (r - 1.5) / 2 + 0.7, -0.76), "#cfd8dc", Enum.Material.Metal)
		part(m, "LockGuide", "Block", Vector3.new(0.9, 0.4, 0.42), arm * CFrame.new(0, r * 0.68, -0.8), "#90a0a8", Enum.Material.Metal)
	end
	part(m, "Gearbox", "Cylinder", Vector3.new(0.5, 2.6, 2.6), mid * CFrame.new(0, 0, -0.9) * disc, "#90a0a8", Enum.Material.Metal)
	part(m, "GearCap", "Cylinder", Vector3.new(0.3, 1.2, 1.2), mid * CFrame.new(0, 0, -1.2) * disc, GOLD, Enum.Material.Metal)
	-- The hinge: two barrels on the door's edge, on a plate.
	for _, dy in { -2.2, 2.2 } do
		part(m, "HingeBarrel", "Cylinder", Vector3.new(1.4, 0.7, 0.7), mid * CFrame.new(hx, dy, 0.2) * CFrame.Angles(0, 0, HALF_PI), STEEL_D, Enum.Material.Metal)
	end
	local edge = math.sign(hx) * (r - 0.9)
	part(m, "HingePlate", "Block", Vector3.new(math.abs(hx - edge) + 0.6, 5.6, 0.5), mid * CFrame.new((hx + edge) / 2, 0, 0.1), STEEL_D, Enum.Material.Metal)
	local pivot = part(m, "Hinge", "Block", Vector3.new(0.2, 0.2, 0.2), mid * CFrame.new(hx, 0, 0.2), STEEL_D)
	pivot.Transparency = 1
	m.PrimaryPart = pivot
	m.Parent = parent
	return m
end

export type Built = {
	crew: any,
	folder: Folder,
	frame: CFrame,
	panel: { screen: BasePart, prompt: ProximityPrompt },
	door: Model?, -- (the Reserve's own round door swings on each screen: client/ReserveHeist)
	doorPrompt: ProximityPrompt,
	keyPrompts: { ProximityPrompt }?, -- (the Diamond Exchange's two keys)
	shut: CFrame?,
	drill: Model,
	sparks: ParticleEmitter?,
	body: BasePart,
	bags: { Model? },
	bagPrompts: { ProximityPrompt },
	beacons: { BasePart },
	van: Model?,
	vanAt: CFrame,
	cbs: any,
	alarmOn: boolean,
	blink: boolean,
}


-- The drill: a tripod on the floor, its body and long bit against the vault door's face (put up
-- once the drill's set up). `at(a, y, b)` is the bank's frame.
local function drillModel(at: (number, number, number) -> CFrame, spots: any): (Model, BasePart, ParticleEmitter)
	local V = spots.vault
	local drill = Instance.new("Model")
	drill.Name = "Drill"
	local D0 = spots.drill
	local fl = spots.floor or 0
	-- (Its bit along its own -Z, toward the door: the door's deeper in (+b) in a bank shop, and
	-- out toward the offices (-b) from the Reserve's.)
	local turn = if V.b > D0.b then CFrame.Angles(0, math.pi, 0) else CFrame.new()
	local face = spots.face or (V.b - 0.67)
	local base = at(D0.a, fl + 0.08, D0.b) * turn
	local bodyCf = at(D0.a, D0.y, D0.b) * turn
	for k = 0, 2 do
		local ang = k * 2 * math.pi / 3
		local foot = base * CFrame.new(math.cos(ang) * 1.6, 0, math.sin(ang) * 1.6 - 0.4)
		local top = bodyCf * CFrame.new(0, -0.6, -0.4)
		local a, b = foot.Position, top.Position
		part(drill, "Leg", "Block", Vector3.new(0.22, 0.22, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), "#2b2f33", Enum.Material.Metal)
		part(drill, "Foot", "Block", Vector3.new(0.5, 0.12, 0.5), foot * CFrame.new(0, 0.06, 0), "#1b1d20", Enum.Material.Rubber)
	end
	local body = part(drill, "Body", "Cylinder", Vector3.new(2.6, 1.3, 1.3), bodyCf * CFrame.Angles(0, HALF_PI, 0), "#f2f2f2", Enum.Material.Metal)
	part(drill, "Motor", "Block", Vector3.new(1.1, 1.0, 1.4), bodyCf * CFrame.new(0, 0.85, -0.3), "#e0a526", Enum.Material.Metal)
	-- The motor's cooling fins, its dark end caps, a red switch and the power lead off its back.
	for k = -2, 2 do
		part(drill, "MotorFin", "Block", Vector3.new(1.2, 0.12, 0.1), bodyCf * CFrame.new(0, 1.38, -0.3 + k * 0.28), "#2b2f33", Enum.Material.Metal)
	end
	for _, z in { -1.02, 0.42 } do
		part(drill, "MotorCap", "Block", Vector3.new(1.18, 1.08, 0.1), bodyCf * CFrame.new(0, 0.85, z), "#2b2f33", Enum.Material.Metal)
	end
	part(drill, "Switch", "Block", Vector3.new(0.3, 0.22, 0.3), bodyCf * CFrame.new(-0.6, 0.95, -0.6), "#d32f2f", Enum.Material.SmoothPlastic)
	part(drill, "Lead", "Cylinder", Vector3.new(1.4, 0.16, 0.16), bodyCf * CFrame.new(0, 0.6, 1.1) * CFrame.Angles(0, HALF_PI, 0.5), "#1b1d20", Enum.Material.Rubber)
	for _, z in { -1.1, 1.1 } do
		part(drill, "BodyBand", "Cylinder", Vector3.new(0.16, 1.38, 1.38), bodyCf * CFrame.new(0, 0, z) * CFrame.Angles(0, HALF_PI, 0), "#2b2f33", Enum.Material.Metal)
	end
	part(drill, "Handle", "Block", Vector3.new(0.3, 0.9, 0.3), bodyCf * CFrame.new(0.9, 0.2, -0.9), "#212121", Enum.Material.Rubber)
	-- (From the body's front to the door's face.)
	local bitLen = math.max(0.5, math.abs(face - D0.b) - 1.3)
	local bit = part(drill, "Bit", "Cylinder", Vector3.new(bitLen, 0.28, 0.28), bodyCf * CFrame.new(0, 0, -(1.3 + bitLen / 2)) * CFrame.Angles(0, HALF_PI, 0), "#9aa4ab", Enum.Material.Metal)
	local sparks = Instance.new("ParticleEmitter")
	sparks.Color = ColorSequence.new(Color3.fromHex("#ffd27a"), Color3.fromHex("#ff7a2a"))
	sparks.LightEmission = 1
	sparks.Size = NumberSequence.new(0.18, 0)
	sparks.Lifetime = NumberRange.new(0.2, 0.45)
	sparks.Speed = NumberRange.new(6, 12)
	sparks.SpreadAngle = Vector2.new(60, 60)
	sparks.Acceleration = Vector3.new(0, -30, 0)
	sparks.Rate = 0
	sparks.Parent = bit
	drill.Parent = nil
	return drill, body, sparks
end

-- The Velora Reserve's props (part 2): the building has its own alarm panel, round vault door
-- and sirens (shared/Reserve; client/ReserveHeist moves them on every screen), so here there are
-- only the prompts on them, the LOOP prompt at the security room's screens, the drill, the bags
-- and the van backed up to the loading dock.
local function buildReserve(c: any, parent: Instance, cbs: any): Built
	local bank = c.bank
	local d = Heists.BY_ID[c.heist]
	local spots = Heists.spotsAt(bank, d.bags)
	local frame = frameOf(bank)
	local function at(a: number, y: number, b: number): CFrame
		return frame * CFrame.new(a, y, b)
	end
	local folder = Instance.new("Folder")
	folder.Name = `Heist_{c.id}`
	folder:SetAttribute("BankSeed", bank.seed)
	folder.Parent = parent
	local function spot(name: string, cf: CFrame): BasePart
		local p = part(folder, name, "Block", Vector3.new(1, 1, 1), cf, "#ffffff")
		p.Transparency = 1
		p.CastShadow = false
		return p
	end
	local P = spots.panel
	local screen = spot("PanelSpot", at(P.a, P.y, P.b))
	local panelPrompt = prompt(screen, "Hack", "Hack panel", "Alarm panel", 0.3, Heists.NEAR)
	panelPrompt.Triggered:Connect(function(player: Player)
		cbs.panel(player)
	end)
	local V = spots.vault
	local doorPrompt: ProximityPrompt
	local keyPrompts: { ProximityPrompt } = {}
	if spots.keys then
		-- The Diamond Exchange: a key switch either side of its cage, no drill (two of the crew
		-- turn them together).
		for k, K in spots.keys do
			local keySpot = spot(`KeySpot{k}`, at(K.a, K.y, K.b + 1.4))
			local kp = prompt(keySpot, "Key", if k == 1 then "Turn key A" else "Turn key B", "Key switch", 0.8, Heists.NEAR)
			kp.Triggered:Connect(function(player: Player)
				cbs.key(player, k)
			end)
			table.insert(keyPrompts, kp)
		end
		doorPrompt = keyPrompts[1]
	else
		local hub = spot("VaultSpot", at(V.a, P.y, (spots.face or V.b) + 0.6))
		doorPrompt = prompt(hub, "Vault", "Drill vault", "Vault", 0.5, Heists.NEAR)
		doorPrompt.Triggered:Connect(function(player: Player)
			cbs.drill(player)
		end)
	end
	local M = spots.monitors :: any
	if M then
		local screens = spot("MonitorSpot", at(M.a, M.y, M.b))
		local loopPrompt = prompt(screens, "Loop", "Loop cameras", "Security screens", 0.6, Heists.NEAR)
		loopPrompt.Triggered:Connect(function(player: Player)
			cbs.loop(player)
		end)
	end
	local drill, body, sparks = drillModel(at, spots)
	local self: Built = {
		crew = c,
		folder = folder,
		frame = frame,
		panel = { screen = screen, prompt = panelPrompt },
		door = nil,
		doorPrompt = doorPrompt,
		keyPrompts = keyPrompts,
		shut = nil,
		drill = drill,
		sparks = sparks,
		body = body,
		bags = {},
		bagPrompts = {},
		beacons = {},
		van = nil,
		-- (Its back to the dock, its nose out across the yard.)
		vanAt = CFrame.new(bank.cx, bank.cy, bank.cz) * CFrame.Angles(0, bank.yaw + math.pi, 0),
		cbs = cbs,
		alarmOn = false,
		blink = false,
	}
	Props.parkVan(self)
	return self
end

function Props.build(c: any, parent: Instance, cbs: any): Built
	if c.bank.site == "reserve" or c.bank.site == "exchange" then
		return buildReserve(c, parent, cbs)
	end
	local bank = c.bank
	local d = Heists.BY_ID[c.heist]
	local spots = Heists.spots(bank.w, d.bags)
	local frame = frameOf(bank)
	local function at(a: number, y: number, b: number): CFrame
		return frame * CFrame.new(a, y, b)
	end
	local folder = Instance.new("Folder")
	folder.Name = `Heist_{c.id}`
	folder:SetAttribute("BankSeed", bank.seed)
	folder.Parent = parent
	-- The alarm panel on the back wall: a steel box, its screen (red until it's cut), a keypad, the
	-- bundle of four wires down into it, a conduit up to the ceiling.
	local P = spots.panel
	local face = at(P.a, P.y, P.b) -- (its front, -Z, toward the room)
	part(folder, "PanelBox", "Block", Vector3.new(2.2, 3, 0.5), face, "#3a4148", Enum.Material.Metal)
	part(folder, "PanelRim", "Block", Vector3.new(2.4, 3.2, 0.3), face * CFrame.new(0, 0, 0.12), "#262b30", Enum.Material.Metal)
	local screen = part(folder, "PanelScreen", "Block", Vector3.new(1.6, 0.8, 0.05), face * CFrame.new(0, 0.8, -0.27), "#ff3b4e", Enum.Material.Neon)
	for row = 0, 2 do
		for col = 0, 2 do
			part(folder, "Key", "Block", Vector3.new(0.38, 0.3, 0.08), face * CFrame.new(-0.45 + col * 0.45, -0.1 - row * 0.38, -0.27), "#cfd8dc", Enum.Material.Metal)
		end
	end
	for k, colour in Heists.WIRES do
		part(folder, "Wire", "Cylinder", Vector3.new(2.2, 0.12, 0.12), face * CFrame.new(-0.5 + (k - 1) * 0.33, -2.6, -0.1) * CFrame.Angles(0, 0, HALF_PI), colour, Enum.Material.Plastic)
	end
	part(folder, "Conduit", "Cylinder", Vector3.new(8, 0.35, 0.35), face * CFrame.new(0.7, 5.5, 0.05) * CFrame.Angles(0, 0, HALF_PI), "#9e9e9e", Enum.Material.Metal)
	-- A yellow warning sticker on the box, and the crew's laptop on a tool case under it, its cable
	-- run up into the panel.
	part(folder, "Sticker", "Block", Vector3.new(0.9, 0.35, 0.04), face * CFrame.new(0, -1.25, -0.27), "#f2c12e", Enum.Material.SmoothPlastic)
	local floor = at(P.a - 0.4, 0, P.b - 1.6)
	part(folder, "ToolCase", "Block", Vector3.new(1.8, 0.9, 1.2), floor * CFrame.new(0, 0.45, 0), "#2b2f33", Enum.Material.Plastic)
	part(folder, "CaseLatch", "Block", Vector3.new(0.3, 0.2, 0.06), floor * CFrame.new(0, 0.6, -0.62), "#9e9e9e", Enum.Material.Metal)
	part(folder, "LaptopBase", "Block", Vector3.new(1.4, 0.08, 1), floor * CFrame.new(0, 0.94, 0), "#37474f", Enum.Material.Metal)
	local lid = part(folder, "LaptopLid", "Block", Vector3.new(1.4, 0.95, 0.06), floor * CFrame.new(0, 1.38, 0.5) * CFrame.Angles(0.3, 0, 0), "#37474f", Enum.Material.Metal)
	part(folder, "LaptopScreen", "Block", Vector3.new(1.25, 0.8, 0.02), lid.CFrame * CFrame.new(0, 0, -0.04), "#26c6da", Enum.Material.Neon)
	local plug, socket = (floor * CFrame.new(0.7, 0.98, 0.3)).Position, (face * CFrame.new(0.9, -1.4, -0.2)).Position
	part(folder, "LaptopCable", "Block", Vector3.new(0.08, 0.08, (socket - plug).Magnitude), CFrame.lookAt((plug + socket) / 2, socket), "#1b1b1b", Enum.Material.Rubber)
	local panelPrompt = prompt(screen, "Hack", "Hack panel", "Alarm panel", 0.3, Heists.NEAR)
	panelPrompt.Triggered:Connect(function(player: Player)
		cbs.panel(player)
	end)
	-- The vault door (with a frame round it on the wall that stays put).
	local V = spots.vault
	local mid = at(V.a, V.y, V.b) * CFrame.Angles(0, math.pi, 0) -- (+Z toward the room)
	ring(folder, "VaultFrame", mid * CFrame.new(0, 0, -0.3), V.r + 0.45, 0.7, 0.9, 28, STEEL_D, Enum.Material.Metal)
	local hingeOff = V.a - spots.hinge
	-- (In the turned frame +X is the bank's -a: the hinge on the -a side is at local +X.)
	local door = vaultDoor(folder, mid, V.r + 0.1, hingeOff)
	local doorPrompt = prompt(door:FindFirstChild("Hub") :: BasePart, "Vault", "Drill vault", "Vault", 0.5, Heists.NEAR)
	doorPrompt.Triggered:Connect(function(player: Player)
		cbs.drill(player)
	end)
	local drill, body, sparks = drillModel(at, spots)
	-- Two red alarm beacons on the ceiling inside the glass, dark till the alarm.
	local beacons = {}
	local ceil = 15.6 -- (shared/Interiors.HEIGHT)
	for _, sa in { -1, 1 } do
		part(folder, "BeaconBase", "Cylinder", Vector3.new(0.3, 1.4, 1.4), at(sa * bank.w / 4, ceil - 0.15, 4) * CFrame.Angles(0, 0, HALF_PI), "#263238", Enum.Material.Metal)
		local b = part(folder, "Beacon", "Cylinder", Vector3.new(1.0, 1.1, 1.1), at(sa * bank.w / 4, ceil - 0.8, 4) * CFrame.Angles(0, 0, HALF_PI), "#5a1016", Enum.Material.Glass)
		local light = Instance.new("PointLight")
		light.Color = Color3.fromHex("#ff2a3a")
		light.Range = 24
		light.Brightness = 0
		light.Parent = b
		table.insert(beacons, b)
	end
	-- The getaway van at the kerb outside, nose along the street.
	local vanAt = CFrame.new(bank.cx, bank.cy, bank.cz) * CFrame.Angles(0, bank.yaw + HALF_PI, 0)
	local self: Built = {
		crew = c,
		folder = folder,
		frame = frame,
		panel = { screen = screen, prompt = panelPrompt },
		door = door,
		doorPrompt = doorPrompt,
		shut = door:GetPivot(),
		drill = drill,
		sparks = sparks,
		body = body,
		bags = {},
		bagPrompts = {},
		beacons = beacons,
		van = nil,
		vanAt = vanAt,
		cbs = cbs,
		alarmOn = false,
		blink = false,
	}
	Props.parkVan(self)
	return self
end

-- The van parked at the kerb: GET IN at its door, LOAD BAG at its back.
function Props.parkVan(self: Built)
	local GetIn = require(script.Parent:WaitForChild("GetIn")) :: any
	local Drive = require(script.Parent:WaitForChild("Drive")) :: any
	local ok, m = pcall(GetIn.build, { model = "courier", color = "#17191e" })
	if not ok or not m then
		m = Instance.new("Model")
		part(m, "Body", "Block", Vector3.new(14, 9, 30), CFrame.new(0, 4.5, 0), "#17191e", Enum.Material.Metal)
	end
	local van = m :: Model
	van.Name = "GetawayVan"
	if math.abs(van:GetScale() - Drive.SCALE) > 1e-3 then
		pcall(function()
			van:ScaleTo(Drive.SCALE)
		end)
	end
	van:PivotTo(self.vanAt)
	for _, d in van:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanTouch = false
		end
	end
	local _, size = van:GetBoundingBox()
	local len = math.max(size.X, size.Z)
	local door = part(van, "GetInSpot", "Block", Vector3.new(1, 1, 1), self.vanAt * CFrame.new(0, 4, len * 0.12), "#ffffff")
	door.Transparency = 1
	local getIn = prompt(door, "GetIn", "Get in", "Getaway van", 0, 14)
	getIn.KeyboardKeyCode = Enum.KeyCode.F
	getIn.GamepadKeyCode = Enum.KeyCode.ButtonY
	getIn.Triggered:Connect(function(player: Player)
		self.cbs.getIn(player)
	end)
	local back = part(van, "LoadSpot", "Block", Vector3.new(1, 1, 1), self.vanAt * CFrame.new(0, 4, -len / 2 - 1), "#ffffff")
	back.Transparency = 1
	local load = prompt(back, "Load", "Load bag", "Getaway van", 0, 16)
	load.Triggered:Connect(function(player: Player)
		self.cbs.load(player)
	end)
	van.Parent = self.folder
	self.van = van
end

-- A crew member takes the wheel: the parked van goes, they drive one (as quick as their best car).
function Props.getIn(self: Built, player: Player, bestPI: ((number) -> number)?)
	local GetIn = require(script.Parent:WaitForChild("GetIn")) :: any
	local Drive = require(script.Parent:WaitForChild("Drive")) :: any
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not self.van or not character or not humanoid or not root or Drive.isDriving(player) then
		return
	end
	local ok, m = pcall(GetIn.build, { model = "courier", color = "#17191e" })
	if not ok or not m then
		return
	end
	local Chase = require(Shared:WaitForChild("Chase")) :: any
	m:SetAttribute("PI", math.max(Chase.COP_PI, if bestPI then bestPI(player.UserId) else 0))
	self.van:Destroy()
	self.van = nil
	local up = humanoid.HipHeight + root.Size.Y / 2
	root.AssemblyLinearVelocity = Vector3.zero
	local p = self.vanAt.Position
	local fwd = self.vanAt.LookVector * -1 -- (the van's nose is its +Z)
	character:PivotTo(CFrame.lookAt(p + Vector3.new(0, up + 0.1, 0), p + Vector3.new(fwd.X, up + 0.1, fwd.Z)))
	Drive.set(player, m)
end

-- The crew arrives at the bank's door (i: their place in the crew), facing in.
function Props.arrive(c: any, player: Player, i: number)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not character or not humanoid or not root then
		return
	end
	local Drive = require(script.Parent:WaitForChild("Drive")) :: any
	if Drive.isDriving(player) then
		local GetIn = require(script.Parent:WaitForChild("GetIn")) :: any
		pcall(GetIn.exit, player)
	end
	local frame = frameOf(c.bank)
	local up = humanoid.HipHeight + root.Size.Y / 2
	local door = Heists.spotsAt(c.bank, Heists.BY_ID[c.heist].bags).door
	local a, y, b = door.a + (i - 2.5) * 3.2, (door.y or 0) + up + 0.2, door.b - 1
	root.AssemblyLinearVelocity = Vector3.zero
	character:PivotTo(CFrame.lookAt((frame * CFrame.new(a, y, b)).Position, (frame * CFrame.new(a, y, b + 17)).Position))
end

-- The panel cut: its screen goes green, its prompt goes, the vault's says DRILL.
function Props.hacked(self: Built)
	self.panel.screen.Color = Color3.fromHex("#3df08a")
	self.panel.prompt.Enabled = false
end

-- The drill on (set up on its tripod, sparks flying) or put away.
function Props.setDrill(self: Built, on: boolean)
	self.drill.Parent = if on then self.folder else nil
	if self.sparks then
		self.sparks.Rate = if on then 40 else 0
	end
	if on then
		self.doorPrompt.ActionText = "Cool drill"
		self.doorPrompt.Enabled = false
	end
end

-- The vault: shut, or swung open on its hinge with the gold and cash inside and the bags out.
function Props.setVault(self: Built, state: string)
	local door, shut = self.door, self.shut
	if not door or not shut then
		-- (The Reserve: its own door swings on every screen; the bags go down inside it.)
		if state == "open" then
			self.doorPrompt.Enabled = false
			for _, kp in self.keyPrompts or {} do
				kp.Enabled = false
			end
			local c = self.crew
			for k, b in Heists.spotsAt(c.bank, Heists.BY_ID[c.heist].bags).bags do
				Props.putBack(self, k, b)
			end
		end
		return
	end
	if state ~= "open" then
		door:PivotTo(shut)
		return
	end
	self.doorPrompt.Enabled = false
	local v = Instance.new("CFrameValue")
	v.Value = shut
	v.Changed:Connect(function(cf: CFrame)
		door:PivotTo(cf)
	end)
	-- (Toward the room: about the hinge, a quarter turn and a bit.)
	local tween = TweenService:Create(v, TweenInfo.new(2.4, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut), { Value = shut * CFrame.Angles(0, 1.75, 0) })
	tween:Play()
	tween.Completed:Connect(function()
		v:Destroy()
	end)
	-- Inside: the dark back of the vault, three shelves of gold bars and cash bricks.
	local c = self.crew
	local d = Heists.BY_ID[c.heist]
	local spots = Heists.spots(c.bank.w, d.bags)
	local V = spots.vault
	local back = self.frame * CFrame.new(V.a, V.y, Heists.DEPTH - 0.36) * CFrame.Angles(0, math.pi, 0)
	part(self.folder, "VaultBack", "Cylinder", Vector3.new(0.1, V.r * 2 - 0.2, V.r * 2 - 0.2), back * CFrame.Angles(0, HALF_PI, 0), "#22272d", Enum.Material.Metal)
	for k, dy in { -2.4, 0, 2.4 } do
		local w = math.sqrt(math.max(1, (V.r - 0.4) ^ 2 - dy ^ 2)) * 2 - 0.6
		local shelf = back * CFrame.new(0, dy - 0.6, 0.6)
		part(self.folder, "VaultShelf", "Block", Vector3.new(w, 0.2, 1.2), shelf, "#5b646b", Enum.Material.Metal)
		local n = math.floor((w - 0.4) / 0.95)
		for i = 0, n - 1 do
			local x = -w / 2 + 0.6 + i * 0.95
			if (i + k) % 3 == 0 then
				part(self.folder, "CashBrick", "Block", Vector3.new(0.8, 0.45, 0.9), shelf * CFrame.new(x, 0.33, 0), "#5f9e5a", Enum.Material.SmoothPlastic)
				part(self.folder, "CashBand", "Block", Vector3.new(0.18, 0.47, 0.92), shelf * CFrame.new(x, 0.33, 0), "#f1e3b5", Enum.Material.SmoothPlastic)
			else
				part(self.folder, "GoldBar", "Block", Vector3.new(0.8, 0.32, 0.5), shelf * CFrame.new(x, 0.26, -0.2), GOLD, Enum.Material.Metal)
				part(self.folder, "GoldBar", "Block", Vector3.new(0.8, 0.32, 0.5), shelf * CFrame.new(x, 0.26, 0.32), GOLD, Enum.Material.Metal)
			end
		end
	end
	-- The bags on the floor in front of it.
	for k, b in spots.bags do
		Props.putBack(self, k, b)
	end
end

-- Bag k on the floor in front of the vault (again), its GRAB prompt on.
function Props.putBack(self: Built, k: number, spot: any?)
	local c = self.crew
	local all = Heists.spotsAt(c.bank, Heists.BY_ID[c.heist].bags)
	local s = spot or all.bags[k]
	if not s then
		return
	end
	local old = self.bags[k]
	if old then
		old:Destroy()
	end
	local m = bag(self.folder, self.frame * CFrame.new(s.a, (all.floor or 0) + 0.08 + 0.95, s.b) * CFrame.Angles(0, (k * 1.3) % (2 * math.pi), 0))
	self.bags[k] = m
	local body = m.PrimaryPart :: BasePart
	local pr = prompt(body, "Grab", "Grab bag", "Cash bag", 0.3, Heists.BAG_NEAR)
	pr.Triggered:Connect(function(player: Player)
		self.cbs.grab(player, k)
	end)
end

-- Bag k on a crew member's back.
function Props.carry(self: Built, k: number, player: Player)
	local m = self.bags[k]
	local character = player.Character
	local torso = character and (character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")) :: BasePart?
	if not m or not torso or not character then
		return
	end
	self.bags[k] = nil
	local grab = m:FindFirstChild("Grab", true)
	if grab then
		grab:Destroy()
	end
	m:PivotTo(torso.CFrame * CFrame.new(0, 0.2, 1.25))
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = false
			d.Massless = true
			d.CanCollide = false
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = torso
			weld.Part1 = d
			weld.Parent = d
		end
	end
	m.Name = "HeistBag"
	m.Parent = character
end

-- The bag on their back thrown in the van.
function Props.loaded(_self: Built, _k: number, player: Player)
	Props.dropBag(player)
end

-- Takes the bag off a player's back (it's in the van, back on the pile, or they're gone).
function Props.dropBag(player: Player)
	local character = player.Character
	local m = character and character:FindFirstChild("HeistBag")
	if m then
		m:Destroy()
	end
end

function Props.alarm(self: Built)
	self.alarmOn = true
end

-- Every 0.4 s: the drill's body reddens with its heat (COOL on its prompt once it's red), the
-- beacons flash once the alarm's on.
function Props.tick(self: Built, c: any)
	if c.drillOn then
		local h = math.clamp(c.heat, 0, 1)
		self.body.Color = Color3.fromHex("#f2f2f2"):Lerp(Color3.fromHex("#ff3b2a"), h)
		if self.sparks then
			self.sparks.Rate = if h >= 1 then 0 else 40
		end
		self.doorPrompt.Enabled = Heists.canCool(c.heat)
	end
	if self.alarmOn then
		self.blink = not self.blink
		for _, b in self.beacons do
			b.Color = Color3.fromHex(if self.blink then "#ff2a3a" else "#5a1016")
			b.Material = if self.blink then Enum.Material.Neon else Enum.Material.Glass
			local light = b:FindFirstChildOfClass("PointLight")
			if light then
				light.Brightness = if self.blink then 2 else 0
			end
		end
	end
end

function Props.destroy(self: Built)
	self.drill:Destroy()
	self.folder:Destroy()
end

return Props
