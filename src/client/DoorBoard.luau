--!strict
-- What marks a door you can step up to in the city (a flat to rent, client/HomeRings; a business to
-- lease, client/Business): a doormat to step on and a painted sandwich board beside it, and over a
-- shop a board hung off the wall by the flat's window. Real street furniture: these were glowing
-- pads under turning gold hoops until 2026-12-28 (Kegan: no glow rings anywhere).
--
--   DoorBoard.stand(parent, cf, words)   the mat and the board. cf: the mat's middle on the ground,
--                                        +z out to the street, everything within 2.8 studs of it.
--   DoorBoard.blade(parent, cf, words)   the hung board. cf: 3 studs out from the wall, +z outward.
--   DoorBoard.write(board, words)        new words on either (someone moved in or out).
--
-- words: { title, under it, last line }, the last two may be "".

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SignText = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SignText")) :: any

local DoorBoard = {}

export type Board = { { TextLabel } } -- each lettered face's three lines

local WOOD, WOOD_D = Color3.fromHex("#6d4a31"), Color3.fromHex("#4a3122")
local NAVY, GOLD, WHITE = Color3.fromHex("#17264a"), Color3.fromHex("#ffd54f"), Color3.new(1, 1, 1)
local IRON, MAT, MAT_EDGE = Color3.fromHex("#2b2f36"), Color3.fromHex("#8c3b32"), Color3.fromHex("#33251f")
local PX = 100 -- the lettering's pixels a stud

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, colour: Color3, material: Enum.Material): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = material
	p.Color = colour
	p.Size = size
	p.CFrame = cf
	p.Parent = parent
	return p
end

-- One lettered face: the title big over the two smaller lines.
local function letter(on: BasePart, w: number, h: number): { TextLabel }
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Words"
	gui.Face = Enum.NormalId.Front
	gui.CanvasSize = Vector2.new(w * PX, h * PX)
	gui.LightInfluence = 0.25
	gui.MaxDistance = 160
	gui.Parent = on
	local out = {}
	for i, row in { { 0.08, 0.42, "LuckiestGuy" }, { 0.52, 0.2, "BuilderSans" }, { 0.73, 0.19, "BuilderSans" } } do
		local l = Instance.new("TextLabel")
		l.Name = `Line{i}`
		l.BackgroundTransparency = 1
		l.AnchorPoint = Vector2.new(0.5, 0)
		l.Position = UDim2.fromScale(0.5, row[1] :: number)
		l.Size = UDim2.fromScale(0.86, row[2] :: number)
		l.Font = if i == 1 then Enum.Font.LuckiestGuy else Enum.Font.BuilderSansExtraBold
		l.TextScaled = true
		l.TextWrapped = i == 1
		l.Text = ""
		l.TextColor3 = if i == 1 then GOLD else WHITE
		l.Parent = gui
		SignText.centre(l, row[3])
		table.insert(out, l)
	end
	return out
end

function DoorBoard.write(board: Board, words: { string })
	for _, face in board do
		for i, l in face do
			l.Text = words[i] or ""
		end
	end
end

function DoorBoard.stand(parent: Instance, cf: CFrame, words: { string }): Board
	-- The mat: a dark rubber edge round woven red, two paler stripes.
	local mat = cf * CFrame.new(-0.95, 0, 0)
	part(parent, "DoorMat", Vector3.new(3.4, 0.12, 2.4), mat * CFrame.new(0, 0.06, 0), MAT_EDGE, Enum.Material.Rubber)
	part(parent, "DoorMat", Vector3.new(3, 0.08, 2), mat * CFrame.new(0, 0.12, 0), MAT, Enum.Material.Fabric)
	for _, s in { -1, 1 } do
		part(parent, "DoorMat", Vector3.new(2.6, 0.05, 0.14), mat * CFrame.new(0, 0.155, s * 0.72), GOLD, Enum.Material.Fabric)
	end
	-- The board: two framed leaves leaning on each other, turned a little to the walkers.
	local W, H, LEAN = 2.3, 3.5, math.rad(11)
	local at = cf * CFrame.new(1.95, 0, 0) * CFrame.Angles(0, math.rad(-14), 0)
	local board: Board = {}
	for _, turn in { 0, math.pi } do
		-- (Its foot out, its head in to the other's; -z is the lettered side.)
		local leaf = at * CFrame.Angles(0, math.pi + turn, 0) * CFrame.new(0, 0, -H * math.sin(LEAN) - 0.12) * CFrame.Angles(LEAN, 0, 0)
		part(parent, "BoardFrame", Vector3.new(W, H - 0.35, 0.14), leaf * CFrame.new(0, H / 2 + 0.17, 0), WOOD, Enum.Material.Wood)
		for _, s in { -1, 1 } do
			part(parent, "BoardLeg", Vector3.new(0.2, 0.5, 0.18), leaf * CFrame.new(s * (W / 2 - 0.14), 0.24, 0), WOOD_D, Enum.Material.Wood)
		end
		local face = part(parent, "BoardFace", Vector3.new(W - 0.3, H - 0.65, 0.08), leaf * CFrame.new(0, H / 2 + 0.17, -0.06), NAVY, Enum.Material.SmoothPlastic)
		table.insert(board, letter(face, W - 0.3, H - 0.65))
	end
	part(parent, "BoardHinge", Vector3.new(W - 0.5, 0.16, 0.34), at * CFrame.new(0, H - 0.06, 0), IRON, Enum.Material.Metal)
	DoorBoard.write(board, words)
	return board
end

function DoorBoard.blade(parent: Instance, cf: CFrame, words: { string }): Board
	local W, H = 2.5, 3
	-- The iron: a plate on the wall, an arm out from it with a stay under, two hangers.
	part(parent, "BladePlate", Vector3.new(0.5, 1.3, 0.12), cf * CFrame.new(0, 1.7, -2.94), IRON, Enum.Material.Metal)
	part(parent, "BladeArm", Vector3.new(0.16, 0.16, 3), cf * CFrame.new(0, 2, -1.5), IRON, Enum.Material.Metal)
	for _, z in { -2.2, -0.4 } do
		part(parent, "BladeHook", Vector3.new(0.08, 0.36, 0.08), cf * CFrame.new(0, 1.76, z), IRON, Enum.Material.Metal)
	end
	local mid = cf * CFrame.new(0, 1.6 - H / 2, -1.3)
	part(parent, "BladeFrame", Vector3.new(0.22, H, W), mid, WOOD, Enum.Material.Wood)
	local board: Board = {}
	for _, s in { -1, 1 } do
		local face = part(parent, "BladeFace", Vector3.new(W - 0.26, H - 0.26, 0.06), mid * CFrame.Angles(0, s * math.pi / 2, 0) * CFrame.new(0, 0, -0.1), NAVY, Enum.Material.SmoothPlastic)
		table.insert(board, letter(face, W - 0.26, H - 0.26))
	end
	DoorBoard.write(board, words)
	return board
end

return DoorBoard
