--!strict
-- Rising Roads on this player's client (shared/FathomPumps has the puzzle): their own six pieces of
-- the high road on their rams, the five pumps that lift them, the pressure that's left, and the
-- brass gear by the big wheel.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Fathom = require(Shared:WaitForChild("Fathom")) :: any
local Pumps = require(Shared:WaitForChild("FathomPumps")) :: any
local FathomGears = require(script.Parent:WaitForChild("FathomGears")) :: any
local SandKit = require(script.Parent:WaitForChild("SandKit")) :: any

local FathomPumps = {}
local player = Players.LocalPlayer
local RISE = 7 -- studs a second
local ON, OFF = Color3.fromHex("#6ff2c0"), Color3.fromHex("#ff7a5c")
local FULL, SPENT = Color3.fromHex("#7ff0ff"), Color3.fromHex("#21434c")

type Piece = { parts: { any }, lamps: { any }, y: number, shown: number }
type Pump = { handle: { any }, frame: CFrame, turn: number, want: number, prompt: ProximityPrompt }
type Set = {
	folder: Folder,
	first: { number },
	at: { number },
	used: number,
	done: boolean,
	settle: number, -- seconds till they sink back (0: not going to)
	pieces: { Piece },
	pumps: { Pump },
	bulbs: { BasePart },
	gear: any,
}
local set: Set? = nil

local function town(a: number, y: number, b: number): Vector3
	local x, z = Fathom.toWorld(a, b)
	return Vector3.new(x, Fathom.Y + y, z)
end
local function had(): boolean
	return Fathom.decode(player:GetAttribute("FathomState")).gears.rising == true
end

-- The lamps on the pieces and on the pressure board, as things stand.
local function show(s: Set)
	for i, p in s.pieces do
		for _, l in p.lamps do
			l.part.Color = if s.at[i] == Pumps.RIGHT then ON else OFF
		end
	end
	for i, b in s.bulbs do
		b.Color = if s.done or i <= Pumps.PRESSURE - s.used then FULL else SPENT
		b.Material = if s.done or i <= Pumps.PRESSURE - s.used then Enum.Material.Neon else Enum.Material.SmoothPlastic
	end
	for _, q in s.pumps do
		q.prompt.Enabled = not s.done and s.settle == 0
	end
end

local function work(s: Set, k: number)
	if s.done or s.settle > 0 then
		return
	end
	s.at = Pumps.press(s.at, k)
	s.used += 1
	s.pumps[k].want += math.pi * 2
	SandKit.play("arcade-splash", 0.6, 0.25)
	if Pumps.level(s.at) then
		s.done = true
		SandKit.sfx("unlock")
		SandKit.toast("The road's level! Up you go, to the big wheel")
	elseif s.used >= Pumps.PRESSURE then
		s.settle = 2.4
		SandKit.toast("Out of pressure. The roads are settling back")
	end
	show(s)
end

local function build(): Set
	local f = Instance.new("Folder")
	f.Name = "FathomPumps"
	f.Parent = workspace
	local first = Pumps.start(player.UserId)
	local done = had()
	if done then
		first = table.create(Pumps.PIECES, Pumps.RIGHT)
	end
	local s: Set = { folder = f, first = first, at = first, used = 0, done = done, settle = 0, pieces = {}, pumps = {}, bulbs = {}, gear = nil }
	for i = 1, Pumps.PIECES do
		local y = Pumps.Y[first[i]]
		local frame = CFrame.new(town(Pumps.pieceAt(i), y, Pumps.B))
		s.pieces[i] = { parts = SandKit.parts(Pumps.piece(i), frame, f), lamps = SandKit.parts(Pumps.lamp(), frame, f), y = y, shown = y }
	end
	for k = 1, #Pumps.LIFTS do
		local a, b = Pumps.pumpAt(k)
		local frame = CFrame.new(town(a, 3.2, b + 2.3))
		local spot = town(a, 3, b + 5)
		local prompt = SandKit.prompt(SandKit.anchor(f, "PumpSpot", spot.X, spot.Y, spot.Z), "Pump", `Lifts {table.concat(Pumps.LIFTS[k], ", ")}`, 12)
		prompt.Triggered:Connect(function()
			if set then
				work(set, k)
			end
		end)
		s.pumps[k] = { handle = SandKit.parts(Pumps.handle(), frame, f), frame = frame, turn = 0, want = 0, prompt = prompt }
	end
	local B = Pumps.BOARD
	for i = 1, Pumps.PRESSURE do
		local u, dy = Pumps.bulb(i)
		local p = Instance.new("Part")
		p.Name = "PressureLamp"
		p.Shape = Enum.PartType.Ball
		p.Anchored = true
		p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
		p.Size = Vector3.new(1.7, 1.7, 1.7)
		p.CFrame = CFrame.new(town(B.a + u, B.y + dy, B.b + 0.7))
		p.Parent = f
		s.bulbs[i] = p
	end
	s.gear = FathomGears.stand(f, "rising", town(Pumps.GEAR.a, Pumps.GEAR.y, Pumps.GEAR.b), Pumps.HOME)
	show(s)
	return s
end

local clock = 0
local function step(dt: number)
	clock += dt
	local s = set
	if not s then
		return
	end
	if s.settle > 0 then
		s.settle -= dt
		if s.settle <= 0 then
			s.settle, s.used = 0, 0
			s.at = s.first
			show(s)
		end
	end
	for i, p in s.pieces do
		local want = Pumps.Y[s.at[i]]
		if p.y ~= want then
			-- (Easing into its height, not stopping dead.)
			local gap = want - p.y
			local move = math.min(math.abs(gap), math.max(0.4, math.min(RISE, math.abs(gap) * 2.4)) * dt)
			p.y += if gap > 0 then move else -move
			local frame = CFrame.new(town(Pumps.pieceAt(i), p.y, Pumps.B))
			SandKit.shift(p.parts, frame)
			SandKit.shift(p.lamps, frame)
		end
	end
	for _, q in s.pumps do
		if q.want - q.turn > 1e-3 then
			q.turn += math.min(q.want - q.turn, math.max(0.6, (q.want - q.turn) * 3) * dt)
			SandKit.shift(q.handle, q.frame * CFrame.Angles(0, 0, -q.turn))
		end
	end
	FathomGears.step(s.gear, clock)
end

function FathomPumps.start()
	if not Fathom.OPEN then
		return
	end
	local function moved()
		local now = player:GetAttribute("InFathom") == true
		if now and not set then
			set = build()
		elseif not now and set then
			set.folder:Destroy()
			set = nil
		end
	end
	player:GetAttributeChangedSignal("InFathom"):Connect(moved)
	moved()
	RunService.Heartbeat:Connect(step)
end

return FathomPumps
