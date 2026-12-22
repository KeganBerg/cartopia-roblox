--!strict
-- The Cartopia Dragway's own moments in a race on this screen (client/DragStrip calls these on the
-- real strip; Kegan's "make race tracks feel alive" plan, 2026-12-22, part 3). Drawn on the
-- racer's screen only, in the strip's frame (DragStrip.dragwayFrame: +z up the strip, +x toward
-- lane 1, the grandstand's side):
--   - Two staging officials stand beside the lanes at the line, pointing the cars in; they fade
--     away a few seconds after GO.
--   - Fans line the wall by the line on the grandstand's side, behind the catch fence, cheering.
--   - A win: your lane's board over the finish flashes WINNER, confetti goes off from the finish
--     gantry and the crowd cheers (client/PlaceSounds "cheer").
-- Everything goes, and the board is put back, when the race screen closes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Dragway = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Dragway")) :: any
local Detail = require(script.Parent:WaitForChild("Detail")) :: any
local FadeIn = require(script.Parent:WaitForChild("FadeIn")) :: any

local DragMoments = {}

local OFFICIAL = Color3.fromHex("#ff6d00")
local GOLD = Color3.fromHex("#ffd23f")
local SHIRTS = { "#e53935", "#1e88e5", "#43a047", "#fdd835", "#8e24aa", "#fb8c00", "#00acc1", "#f5f5f5" }
local KINDS = { "cheer", "fist", "stand", "wave", "cheer", "phone", "fist", "cheer" }
DragMoments.OFFICIALS_GONE = 3 -- seconds after GO the staging officials have faded away
DragMoments.FANS = 20 -- fans by the line (phone: FANS_PHONE)
DragMoments.FANS_PHONE = 10
DragMoments.CONFETTI = 100
DragMoments.CONFETTI_PHONE = 40
DragMoments.FLASH_FOR = 6 -- seconds the board flashes WINNER

local function part(parent: Instance, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?): BasePart
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function ghostly(root: Instance)
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = false
		end
	end
end

export type Moments = {
	step: (started: boolean, launched: boolean, t: number) -> (),
	finish: (won: boolean) -> (),
	stop: () -> (),
}

-- frame: the strip's frame (DragStrip.dragwayFrame); lane: my lane (1 or 2).
function DragMoments.start(frame: CFrame, lane: number): Moments
	local Raceway = require(script.Parent:WaitForChild("Raceway")) :: any
	local folk = Raceway.folk
	local phone = Detail.phone() or Detail.low()
	local rng = Random.new(os.time())
	local folder = Instance.new("Folder")
	folder.Name = "DragMoments"
	folder.Parent = workspace
	local stopped = false

	-- A figure standing at (x, z) on the strip's frame, looking toward (lx, lz).
	local function figure(x: number, z: number, lx: number, lz: number, kind: string, shirt: Color3, cap: Color3?): Model
		local at = (frame * CFrame.new(x, 0, z)).Position
		local look = frame:VectorToWorldSpace(Vector3.new(lx, 0, lz))
		local p = folk.personOf(rng, CFrame.lookAt(at, at + look), shirt)
		p.cap = cap
		local m = Instance.new("Model")
		m.Name = "Person"
		folk.build(m, { { p = p, kind = kind, dressed = true } })
		ghostly(m)
		m.Parent = folder
		FadeIn.show(m)
		return m
	end

	-- ── The staging officials, one beside each lane at the line, facing the cars ──
	local officials: { Model } = {}
	for _, side in { 1, -1 } do
		if phone and side < 0 then
			continue
		end
		local x = side * (Dragway.HALF + 3.5)
		table.insert(officials, figure(x, -2, -side, -0.6, "point", OFFICIAL, Color3.new(1, 1, 1)))
	end

	-- ── Fans along the wall by the line, on the grandstand's side (behind the catch fence) ──
	local n = if phone then DragMoments.FANS_PHONE else DragMoments.FANS
	for k = 0, n - 1 do
		local row = k % 2
		local x = Dragway.WALL + 5.5 + row * 1.8
		local z = -12 + math.floor(k / 2) * (if phone then 7 else 3.6) + row * 1.6
		local shirt = Color3.fromHex(SHIRTS[rng:NextInteger(1, #SHIRTS)])
		figure(x, z, -1, rng:NextNumber(-0.25, 0.1), KINDS[(k % #KINDS) + 1], shirt)
	end

	-- ── My lane's board over the finish, and the finish gantry's confetti ──
	local strip = workspace:FindFirstChild("Dragway", true)
	local board = strip and strip:FindFirstChild(`Board{lane}`, true)
	local times = board and board:FindFirstChild("Times")
	local laneLabel = times and times:FindFirstChild("Lane")
	local saved: { text: string, color: Color3 }? = nil
	if laneLabel and laneLabel:IsA("TextLabel") then
		saved = { text = laneLabel.Text, color = laneLabel.TextColor3 }
	end
	local cannons: { ParticleEmitter } = {}
	local beam = strip and strip:FindFirstChild("GantryBeam", true)
	if beam and beam:IsA("BasePart") then
		for _, side in { 1, -1 } do
			local at = beam.CFrame * CFrame.new(side * (beam.Size.X / 2 - 1.5), beam.Size.Y / 2 + 1.2, 0)
			local inward = (beam.CFrame.Position - at.Position) * Vector3.new(1, 0, 1)
			inward = if inward.Magnitude > 0.1 then inward.Unit else Vector3.new(1, 0, 0)
			-- Up and in over the strip, leaning back toward the cars coming.
			local back = frame:VectorToWorldSpace(Vector3.new(0, 0, -0.4))
			local aim = (inward + back + Vector3.new(0, 0.7, 0)).Unit
			local cf = CFrame.lookAt(at.Position, at.Position + aim)
			local barrel = part(folder, Vector3.new(1.6, 1.6, 3), cf, Color3.fromHex("#2b2f36"), Enum.Material.Metal)
			part(folder, Vector3.new(1.9, 1.9, 0.5), cf * CFrame.new(0, 0, -1.4), Color3.fromHex("#ffd400"), Enum.Material.Metal)
			local mouth = Instance.new("Attachment")
			mouth.CFrame = CFrame.new(0, 0, -1.6)
			mouth.Parent = barrel
			local e = Instance.new("ParticleEmitter")
			e.Enabled = false
			e.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromHex("#ffd23f")),
				ColorSequenceKeypoint.new(0.5, Color3.fromHex("#fff3c4")),
				ColorSequenceKeypoint.new(1, Color3.fromHex("#ffb300")),
			})
			e.Size = NumberSequence.new(0.45)
			e.Lifetime = NumberRange.new(3, 3.8)
			e.Speed = NumberRange.new(22, 34)
			e.SpreadAngle = Vector2.new(30, 30)
			e.Acceleration = Vector3.new(0, -9, 0)
			e.Drag = 1.3
			e.Rotation = NumberRange.new(0, 360)
			e.RotSpeed = NumberRange.new(-260, 260)
			e.EmissionDirection = Enum.NormalId.Front
			e.Parent = mouth
			table.insert(cannons, e)
		end
	end

	local flashUntil = -math.huge
	local function restoreBoard()
		if saved and laneLabel and laneLabel:IsA("TextLabel") and laneLabel.Parent then
			laneLabel.Text = saved.text
			laneLabel.TextColor3 = saved.color
			laneLabel.Visible = true
		end
	end
	local conn = RunService.Heartbeat:Connect(function()
		if flashUntil > -math.huge and laneLabel and laneLabel:IsA("TextLabel") then
			local now = os.clock()
			if now > flashUntil then
				flashUntil = -math.huge
				restoreBoard()
			else
				laneLabel.Visible = math.floor(now * 4) % 2 == 0
			end
		end
	end)

	local officialsGone = false
	local moments: Moments = {} :: any
	-- Every frame from client/DragStrip: whether the countdown has begun, whether my car is off the
	-- line, seconds since GO (negative before).
	function moments.step(started: boolean, launched: boolean, t: number)
		if stopped then
			return
		end
		local _ = started
		if not officialsGone and launched and t > DragMoments.OFFICIALS_GONE then
			officialsGone = true
			for _, m in officials do
				FadeIn.out(m)
			end
		end
	end
	function moments.finish(won: boolean)
		if stopped or not won then
			return
		end
		if laneLabel and laneLabel:IsA("TextLabel") then
			laneLabel.Text = "WINNER!"
			laneLabel.TextColor3 = GOLD
			flashUntil = os.clock() + DragMoments.FLASH_FOR
		end
		local count = if phone then DragMoments.CONFETTI_PHONE else DragMoments.CONFETTI
		for _, e in cannons do
			pcall(function()
				e:Emit(count)
			end)
		end
		local ok, PlaceSounds = pcall(function()
			return require(script.Parent:WaitForChild("PlaceSounds")) :: any
		end)
		if ok and PlaceSounds and PlaceSounds.call then
			pcall(PlaceSounds.call, "cheer", nil, 0.8)
		end
	end
	function moments.stop()
		if stopped then
			return
		end
		stopped = true
		conn:Disconnect()
		restoreBoard()
		folder:Destroy()
	end
	return moments
end

return DragMoments
