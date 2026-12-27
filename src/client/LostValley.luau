--!strict
-- The Lost Valley on this player's client (shared/LostValley has its shape, shared/ValleyPlaces what
-- stands in it; client/Farmland builds those):
--
--   - the Vine Gate: a curtain of vines over the tunnel's mouth that draws aside as you come up to
--     it, on foot or driving, and closes again behind you;
--   - the valley's own look from halfway through the tunnel: always summer (DayNight.tropic: no snow
--     and no season's tint, as on Mango Key), its own greens for the Terrain and jade river water, a
--     soft warm grade eased in and out;
--   - warm mist drifting at the gate, off the falls' pool and the hot springs, and parrots and
--     toucans on the wing (two of them over the gate: the only sign of it from outside).
--
-- Nothing at all while the valley's closed (Valley.OPEN).

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Valley = require(Shared:WaitForChild("LostValley")) :: any
local Folk = require(Shared:WaitForChild("IslandFolk")) :: any
local AnimalMeshes = require(script.Parent.AnimalMeshes) :: any
local DayNight = require(script.Parent.DayNight) :: any
local Detail = require(script.Parent.Detail) :: any
local clock = require(Shared:WaitForChild("Game"):WaitForChild("clock")) :: any
local Farmland = require(script.Parent.Farmland) :: any

local LostValleyClient = {}

local player = Players.LocalPlayer
local HIDDEN = CFrame.new(0, -10000, 0)

-- ---- The look ----------------------------------------------------------------------------------------

LostValleyClient.TINT = Color3.new(1, 0.985, 0.94)
LostValleyClient.SATURATION = 0.07
local EASE = TweenInfo.new(2.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)

local lookOn = false
local kept: { [Enum.Material]: Color3 } = {}
local keptWater: { any }? = nil
local grade: ColorCorrectionEffect? = nil
local tween: Tween? = nil

local function setLook(on: boolean)
	if on == lookOn then
		return
	end
	lookOn = on
	local terrain = workspace.Terrain
	if on then
		for name, hex in Valley.GROUND do
			local m = (Enum.Material :: any)[name]
			kept[m] = terrain:GetMaterialColor(m)
			terrain:SetMaterialColor(m, Color3.fromHex(hex))
		end
		keptWater = { terrain.WaterColor, terrain.WaterTransparency, terrain.WaterReflectance }
		terrain.WaterColor = Color3.fromHex(Valley.WATER.color)
		terrain.WaterTransparency = Valley.WATER.transparency
		terrain.WaterReflectance = Valley.WATER.reflectance
	else
		for m, c in kept do
			terrain:SetMaterialColor(m, c)
		end
		kept = {}
		local w = keptWater
		if w then
			terrain.WaterColor, terrain.WaterTransparency, terrain.WaterReflectance = w[1], w[2], w[3]
		end
		keptWater = nil
	end
	local g = grade
	if not g then
		local made = Instance.new("ColorCorrectionEffect")
		made.Name = "LostValleyWarmth"
		made.TintColor = Color3.new(1, 1, 1)
		made.Saturation = 0
		made.Parent = Lighting
		grade = made
		g = made
	end
	if tween then
		tween:Cancel()
	end
	local t = TweenService:Create(g :: ColorCorrectionEffect, EASE, {
		TintColor = if on then LostValleyClient.TINT else Color3.new(1, 1, 1),
		Saturation = if on then LostValleyClient.SATURATION else 0,
	})
	tween = t
	t:Play()
	DayNight.tropic = on
	player:SetAttribute("InLostValley", if on then true else nil)
end
LostValleyClient.setLook = setLook

-- Whether p is in the valley: over its ground, or this far along the tunnel (studs).
local INSIDE_FROM = 300
local RIVER_HEARD = 340 -- how far off the river can be heard
function LostValleyClient.inside(p: Vector3): boolean
	if not Valley.near(p.X, p.Z) then
		return false
	end
	local d, s = Valley.off(Valley.TUNNEL, p.X, p.Z, 24)
	if d < 24 and Valley.inTunnel(p.X, p.Y, p.Z, 6) then
		return s > INSIDE_FROM
	end
	return Valley.reachable(p.X, p.Z)
end

-- ---- The Vine Gate -----------------------------------------------------------------------------------

local CURTAIN_NEAR = 420 -- studs away the curtain is built
local OPEN_AT = 62 -- it draws aside for someone this near (further for a fast car)
local GATHER = 0.17 -- drawn aside, the strands bunch into this much of their half's width

type Strand = { side: number, u: number, seed: number, parts: { BasePart }, rests: { CFrame } }
local strands: { Strand } = {}
local curtain: Model? = nil
local open, shownOpen = 0, -1

local function buildCurtain(Places: any)
	local G = Places.GATE
	local m = Instance.new("Model")
	m.Name = "VineCurtain"
	for i, s in Places.curtain() do
		local one: Strand = { side = s.side, u = s.u, seed = i * 1.7, parts = {}, rests = {} }
		for _, p in s.pieces do
			local part, cf = Farmland.makePart(p, CFrame.identity)
			part.CanCollide = false
			part.CanTouch = false
			part.CanQuery = false
			part.Parent = m
			table.insert(one.parts, part)
			table.insert(one.rests, cf)
		end
		table.insert(strands, one)
	end
	shownOpen = -1
	m:SetAttribute("Half", G.half)
	m.Parent = workspace
	curtain = m
end

local function dropCurtain()
	if curtain then
		curtain:Destroy()
		curtain = nil
	end
	strands = {}
end

-- The strands at `k` drawn aside (0 shut .. 1 open), stirring a little at time t: each half slides out
-- to its own side of the arch, its strands bunching up, swung over by the pull while they move.
local function poseCurtain(G: any, k: number, pull: number, t: number)
	local frame = CFrame.new(G.x, G.y, G.z) * CFrame.Angles(0, G.yaw, 0)
	local parts, cfs = {}, {}
	for _, s in strands do
		local to = s.side * (G.half + 1.5 - (G.half - math.abs(s.u)) * GATHER)
		-- (The ones nearest the middle set off first.)
		local own = math.clamp(k * 1.35 - 0.35 * math.abs(s.u) / G.half, 0, 1)
		own = own * own * (3 - 2 * own)
		local du = (to - s.u) * own
		local swing = math.sin(t * 1.1 + s.seed) * 0.018 + s.side * pull * 0.16
		local at = frame * CFrame.new(s.u + du, G.high, 0) * CFrame.Angles(math.sin(t * 0.8 + s.seed * 2) * 0.012, 0, -swing) * CFrame.new(-s.u, -G.high, 0)
		for i, part in s.parts do
			table.insert(parts, part)
			table.insert(cfs, at * s.rests[i])
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end
LostValleyClient._pose = poseCurtain

-- ---- Mist and birds ----------------------------------------------------------------------------------

local MIST_NEAR = 700
type Mist = { at: Vector3, emitter: ParticleEmitter }
local mists: { Mist } = {}

local function buildMist(Places: any, parent: Instance)
	local thin = if Detail.low() then 0.5 else 1
	for _, c in Places.mist() do
		local wide = c[4]
		local p = Instance.new("Part")
		p.Name = "ValleyMist"
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.CastShadow = false
		p.Transparency = 1
		p.Size = Vector3.new(wide, 0.2, wide * 0.8)
		p.CFrame = CFrame.new(c[1], c[2], c[3])
		p.Parent = parent
		local e = Instance.new("ParticleEmitter")
		e.Name = "ValleyMist"
		e.Texture = "rbxasset://textures/particles/smoke_main.dds"
		e.EmissionDirection = Enum.NormalId.Top
		e.Rotation = NumberRange.new(0, 360)
		e.RotSpeed = NumberRange.new(-8, 8)
		e.LightInfluence = 1
		e.Color = ColorSequence.new(Color3.fromHex("#f3faf3"))
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.86), NumberSequenceKeypoint.new(0.65, 0.91), NumberSequenceKeypoint.new(1, 1) })
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 6 + wide * 0.08), NumberSequenceKeypoint.new(1, 13 + wide * 0.16) })
		e.Lifetime = NumberRange.new(6, 9)
		e.Rate = 4.5 * c[5] * thin
		e.Speed = NumberRange.new(0.8, 1.8)
		e.SpreadAngle = Vector2.new(24, 24)
		e.Acceleration = Vector3.new(0.15, 0.05, -0.1)
		e.Enabled = false
		e.Parent = p
		table.insert(mists, { at = p.Position, emitter = e })
	end
end

local BIRD_NEAR = 620
type Bird = { a: any, parts: { BasePart }, rests: { CFrame }, pieces: { any }, model: string, shown: boolean }
local birds: { Bird } = {}

local function buildBirds(Places: any, parent: Instance)
	local low = Detail.low()
	for i, a in Places.birds() do
		if low and not a.gate and i % 2 == 0 then
			continue
		end
		local pieces = Folk.pieces(a.look)
		local parts: { BasePart }, rests: { CFrame } = {}, {}
		for _, p in pieces do
			local part, cf = Farmland.makePart(p, CFrame.identity)
			part.CanCollide = false
			part.CanTouch = false
			part.CanQuery = false
			part.CastShadow = false
			part.CFrame = HIDDEN
			part.Parent = parent
			table.insert(parts, part)
			table.insert(rests, cf)
		end
		table.insert(birds, { a = a, parts = parts, rests = rests, pieces = pieces, model = Folk.model(a.look), shown = false })
	end
end

local function drawBirds(t: number, eye: Vector3)
	local parts, cfs = {}, {}
	for _, b in birds do
		local a = b.a
		-- (The ones in the valley only while the player's in there: its cliffs hide them.)
		local seen = (a.gate or lookOn) and (Vector3.new(a.x, a.y, a.z) - eye).Magnitude < BIRD_NEAR
		if seen then
			b.shown = true
			local k = a.phase + t
			local th = k * a.speed
			local s = if a.speed < 0 then -1 else 1
			local at = CFrame.new(a.x + math.cos(th) * a.r, a.y + math.sin(k * 0.7) * 1.5, a.z + math.sin(th) * a.r) * CFrame.Angles(0, math.atan2(-math.sin(th) * s, math.cos(th) * s), 0)
			local bones = AnimalMeshes.bones(b.model, 1, AnimalMeshes.flap(t, a.phase, 1.6))
			for i, part in b.parts do
				table.insert(parts, part)
				table.insert(cfs, at * AnimalMeshes.moved(b.pieces[i], b.rests[i], bones) * AnimalMeshes.turnOf(b.pieces[i]))
			end
		elseif b.shown then
			b.shown = false
			for _, part in b.parts do
				table.insert(parts, part)
				table.insert(cfs, HIDDEN)
			end
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- ---- Each frame --------------------------------------------------------------------------------------

function LostValleyClient.start()
	if not Valley.OPEN then
		return
	end
	local Places: any = nil
	local folder: Folder? = nil
	local last = -math.huge
	local near, gateNear = false, false
	local lastPos: Vector3? = nil
	local pull = 0
	-- Its sounds in place of the season's outside: birds by day, and the river, softer the further off.
	local riverNear, dayNow = 0, 1
	pcall(function()
		local PlaceSounds = require(script.Parent:WaitForChild("PlaceSounds")) :: any
		local function here(share: () -> number): () -> number
			return function(): number
				return if lookOn and player:GetAttribute("ExploringTemple") ~= true then share() else 0
			end
		end
		PlaceSounds.place("valley", here(function()
			return 1
		end))
		PlaceSounds.place("valleyBirds", here(function()
			return dayNow
		end))
		PlaceSounds.place("valleyRiver", here(function()
			return riverNear
		end))
	end)
	RunService.Heartbeat:Connect(function(dt)
		local now = os.clock()
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local cam = workspace.CurrentCamera
		local p = if root then root.Position elseif cam then cam.Focus.Position else nil
		if not p then
			return
		end
		if now - last >= 0.5 then
			last = now
			near = Valley.near(p.X, p.Z, 700)
			setLook(LostValleyClient.inside(p))
			if lookOn then
				local d = Valley.off(Valley.RIVER, p.X, p.Z, RIVER_HEARD)
				riverNear = math.clamp((RIVER_HEARD - d) / (RIVER_HEARD - 40), 0, 1)
				dayNow = 1 - clock.nightAmount(clock.dayPhase())
			end
			Farmland.valley = lookOn or (near and Valley.inTunnel(p.X, p.Y, p.Z, 6) and (select(2, Valley.off(Valley.TUNNEL, p.X, p.Z, 24)) :: any) > INSIDE_FROM - 140)
			if near and not Places then
				Places = require(Shared:WaitForChild("ValleyPlaces")) :: any
				local f = Instance.new("Folder")
				f.Name = "LostValley"
				f.Parent = workspace
				folder = f
				buildMist(Places, f)
				buildBirds(Places, f)
			end
			if Places then
				local eye = if cam then cam.CFrame.Position else p
				for _, m in mists do
					m.emitter.Enabled = near and (m.at - eye).Magnitude < MIST_NEAR
				end
				local G = Places.GATE
				gateNear = (Vector3.new(G.x, G.y, G.z) - p).Magnitude < CURTAIN_NEAR
				if gateNear and not curtain then
					buildCurtain(Places)
				elseif not gateNear and curtain then
					dropCurtain()
				end
			end
		end
		if not near or not folder then
			return
		end
		drawBirds(now, if cam then cam.CFrame.Position else p)
		if curtain then
			local G = Places.GATE
			local speed = if lastPos then math.min((p - lastPos).Magnitude / math.max(dt, 1 / 240), 400) else 0
			local d = (Vector3.new(G.x, G.y + 4, G.z) - p).Magnitude
			local want = if d < OPEN_AT + speed * 0.7 then 1 else 0
			local was = open
			open += (want - open) * (1 - math.exp(-dt * (if want > open then 5 else 1.8)))
			if math.abs(open - want) < 0.002 then
				open = want
			end
			pull += (math.clamp((open - was) / math.max(dt, 1 / 240) * 0.6, -1, 1) - pull) * (1 - math.exp(-dt * 8))
			-- (Standing still they only stir while you're close enough to see it.)
			if open ~= shownOpen or (d < 170 and not Detail.low()) then
				shownOpen = open
				poseCurtain(G, open, pull, now)
			end
		end
		lastPos = p
	end)
end

return LostValleyClient
