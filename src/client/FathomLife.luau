--!strict
-- What moves in Fathom while this player's down there (InFathom): the fish, jellyfish, rays and the
-- turtle (shared/FathomLife says where each is), the bubbles over every vent, the light coming down
-- through the water, specks drifting by, the big wheel and the carousel still turning, the film at
-- the Royal, and Odessa in her dome. Built when they arrive, gone when they leave; a phone gets
-- fewer fish and only what's near moves.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Fathom = require(Shared:WaitForChild("Fathom")) :: any
local Life = require(Shared:WaitForChild("FathomLife")) :: any
local Places = require(Shared:WaitForChild("FathomPlaces")) :: any
local CliffLab = require(script.Parent:WaitForChild("CliffLab")) :: any
local Detail = require(script.Parent:WaitForChild("Detail")) :: any
local Farmland = require(script.Parent:WaitForChild("Farmland")) :: any
local FathomGears = require(script.Parent:WaitForChild("FathomGears")) :: any
local FathomClient = require(script.Parent:WaitForChild("Fathom")) :: any
local PastFilm = require(script.Parent:WaitForChild("PastFilm")) :: any
local QuestFolk = require(script.Parent:WaitForChild("QuestFolk")) :: any
local SandKit = require(script.Parent:WaitForChild("SandKit")) :: any

local FathomLife = {}

local player = Players.LocalPlayer
local PI = math.pi
local SEEN = 420 -- studs from the camera anything here is moved within
local BED = -0.3

type Built = { any }
type Fish = { k: number, i: number, body: Built, away: boolean }
type Set = {
	folder: Folder,
	fish: { Fish },
	jellies: { Built },
	rays: { { body: Built, wings: { { e: number, near: Built, tip: Built } } } },
	turtle: { body: Built, flippers: { { e: number, parts: Built } } }?,
	vents: { { at: Vector3, e: ParticleEmitter } },
	wheel: { rim: Built, cabins: { Built } }?,
	carousel: Built?,
	motes: Part?,
	odessa: any,
	boards: any,
	said: number,
	gone: boolean,
}
local set: Set? = nil

local function town(a: number, y: number, b: number): Vector3
	local x, z = Fathom.toWorld(a, b)
	return Vector3.new(x, Fathom.Y + y, z)
end
local function frameOf(p: any): CFrame
	return CFrame.new(town(p.a, p.y, p.b)) * CFrame.Angles(0, p.yaw, p.roll)
end
FathomLife.frameOf = frameOf

local function odessa(s: Set)
	local D, O = Fathom.DOME, Places.ODESSA
	local at = town(D.a + O.u, 0, D.b + O.v)
	-- (face: turned from +v, as the pieces are.)
	local to = Vector3.new(math.sin(O.face), 0, math.cos(O.face))
	local folk = QuestFolk.build("odessa", Fathom.ODESSA_LOOK, CFrame.lookAt(at, at + to), s.folder)
	local anchor = SandKit.anchor(s.folder, "OdessaSpot", at.X, at.Y + 3, at.Z)
	SandKit.nameTag(s.folder, folk.head, "Odessa Marlow")
	SandKit.prompt(anchor, "Talk", "Odessa Marlow", 14).Triggered:Connect(function()
		s.said += 1
		local root = SandKit.hud()
		if root then
			CliffLab.speech(root, "Odessa Marlow", Fathom.odessa(Fathom.decode(player:GetAttribute("FathomState")), s.said), "#ffd48a")
		end
		SandKit.sfx("message")
	end)
	s.odessa = folk
end

local function build(s: Set)
	local f = s.folder
	local low = Detail.low()
	local function parts(list: any, tag: string?): Built
		return SandKit.parts(list, CFrame.new(0, -5000, 0), f, 60)
	end
	for _, v in Fathom.VENTS do
		local at = town(v.a, 0.4, v.b)
		local a = SandKit.anchor(f, "VentBubbles", at.X, at.Y, at.Z)
		a.Size = Vector3.new(8, 0.4, 8)
		local e = FathomClient.bubbles(a, if low then 16 else 34, 34, 6)
		e.Enabled = false
		table.insert(s.vents, { at = at, e = e })
	end
	pcall(odessa, s)
	s.boards = FathomGears.boards(f)
	-- Light coming down.
	for _, q in Life.SHAFTS do
		local p = Instance.new("Part")
		p.Name = "LightShaft"
		p.Anchored = true
		p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
		p.Transparency = 1
		p.Size = Vector3.one
		p.CFrame = CFrame.new(town(q.a, 118, q.b)) * CFrame.Angles(0, q.yaw, q.lean)
		local top, foot = Instance.new("Attachment"), Instance.new("Attachment")
		top.Position, foot.Position = Vector3.new(0, 125, 0), Vector3.new(0, -122, 0)
		top.Parent, foot.Parent = p, p
		-- (Three ribbons of light, each narrower than the last, so its sides are soft; and gone
		-- before it reaches the ground.)
		for k = 1, 3 do
			local e = Instance.new("Beam")
			e.Attachment0, e.Attachment1 = top, foot
			e.Width0, e.Width1 = q.w * (0.35 + 0.25 * k), q.w * (0.5 + 0.35 * k)
			e.Color = ColorSequence.new(Color3.fromHex(Fathom.SURFACE))
			e.LightEmission, e.LightInfluence = 0.6, 0
			e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.93), NumberSequenceKeypoint.new(0.6, 0.96), NumberSequenceKeypoint.new(1, 1) })
			e.FaceCamera = true
			e.Segments = 1
			e.Parent = p
		end
		p.Parent = f
	end
	-- Specks adrift round the camera.
	local motes = SandKit.anchor(f, "Motes", 0, -5000, 0)
	motes.Size = Vector3.new(90, 40, 90)
	local e = Instance.new("ParticleEmitter")
	e.Name = "Specks"
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(Color3.fromHex("#d8f6fa"))
	e.LightEmission = 0.3
	e.Size = NumberSequence.new(0.16)
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.45), NumberSequenceKeypoint.new(0.7, 0.45), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(5, 8)
	e.Rate = if low then 10 else 26
	e.Speed = NumberRange.new(0.3, 1.2)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Parent = motes
	s.motes = motes
	-- The wheel, the carousel; then everything that swims, a few at a time.
	local rim = parts(Places.wheelRim())
	local cabins = {}
	for i = 0, Places.CABINS - 1 do
		cabins[i + 1] = parts(Places.cabin(i))
	end
	s.wheel = { rim = rim, cabins = cabins }
	local _, turn = Places.carousel()
	s.carousel = parts(turn)
	for k, q in Life.SHOALS do
		for i = 1, if low then math.ceil(q.n / 2) else q.n do
			if s.gone then
				return
			end
			table.insert(s.fish, { k = k, i = i, body = parts(Life.fish(k)), away = true })
		end
		task.wait()
	end
	for k in Life.JELLIES do
		s.jellies[k] = parts(Life.jelly(k))
	end
	for k = 1, Life.RAYS do
		local wings = {}
		for e2 = -1, 1, 2 do
			table.insert(wings, { e = e2, near = parts(Life.rayWing(e2, false)), tip = parts(Life.rayWing(e2, true)) })
		end
		s.rays[k] = { body = parts(Life.rayBody()), wings = wings }
	end
	local flippers = {}
	for e2 = -1, 1, 2 do
		table.insert(flippers, { e = e2, parts = parts(Life.flipper(e2)) })
	end
	s.turtle = { body = parts(Life.turtle()), flippers = flippers }
end

-- Where the wheel's rim, a cabin, the carousel's deck are at t (the previews use these too).
function FathomLife.wheelFrame(t: number): CFrame
	local W = Fathom.WHEEL
	return CFrame.new(town(W.a, Places.HUB + BED, W.b)) * CFrame.Angles(0, 0, -Life.wheel(t))
end
function FathomLife.cabinFrame(i: number, t: number): CFrame
	local W = Fathom.WHEEL
	local an = i * 2 * PI / Places.CABINS + Life.wheel(t)
	return CFrame.new(town(W.a + math.sin(an) * W.r, Places.HUB + BED + math.cos(an) * W.r, W.b)) * CFrame.Angles(0, 0, math.sin(t * 0.7 + i) * 0.03)
end
function FathomLife.carouselFrame(t: number): CFrame
	local K = Fathom.CAROUSEL
	return CFrame.new(town(K.a, BED, K.b)) * CFrame.Angles(0, Life.carousel(t), 0)
end
function FathomLife.wingFrames(body: CFrame, e: number, beat: number): (CFrame, CFrame)
	local up = beat * 0.34
	local wing = body * CFrame.new(e * Life.WING, 0, 0) * CFrame.Angles(0, 0, e * up)
	return wing, wing * CFrame.new(e * Life.TIP, 0, 0) * CFrame.Angles(0, 0, e * (up * 0.9 - 0.1))
end
function FathomLife.flipperFrame(body: CFrame, e: number, beat: number): CFrame
	return body * CFrame.new(e * 2.2, 0.1, -2.4) * CFrame.Angles(0, 0, e * beat * 0.45)
end

function FathomLife.step(_dt: number)
	local s = set
	local cam = workspace.CurrentCamera
	if not s or not cam then
		return
	end
	local t = workspace:GetServerTimeNow() % 86400
	local eye = cam.CFrame.Position
	local parts, cfs = {}, {}
	local function put(list: Built, frame: CFrame)
		for _, b in list do
			table.insert(parts, b.part)
			table.insert(cfs, frame * b.rest)
		end
	end
	local function near(at: Vector3, more: number?): boolean
		return (at - eye).Magnitude < SEEN + (more or 0)
	end
	local shoals: { [number]: boolean } = {}
	for k, q in Life.SHOALS do
		shoals[k] = near(town(q.a, q.y, q.b), math.max(q.ra, q.rb))
	end
	for _, fish in s.fish do
		if shoals[fish.k] then
			fish.away = false
			local frame = frameOf(Life.fishAt(fish.k, fish.i, t))
			local swing = math.sin(t * 9 + fish.i * 1.3) * 0.4
			for _, b in fish.body do
				table.insert(parts, b.part)
				-- (The tail wags from where it joins.)
				table.insert(cfs, if b.tag == "tail" then frame * CFrame.new(0, 0, b.rest.Z * 0.75) * CFrame.Angles(0, swing, 0) * CFrame.new(0, 0, -b.rest.Z * 0.75) * b.rest else frame * b.rest)
			end
		elseif not fish.away then
			fish.away = true
			put(fish.body, CFrame.new(0, -5000, 0))
		end
	end
	for k, j in s.jellies do
		local p, beat = Life.jellyAt(k, t)
		local frame = frameOf(p)
		if near(frame.Position) then
			for _, b in j do
				table.insert(parts, b.part)
				table.insert(cfs, frame * CFrame.new(0, if b.tag == "bell" then beat * 0.35 else 0, 0) * b.rest)
			end
		end
	end
	for k, r in s.rays do
		local p, beat = Life.rayAt(k, t)
		local frame = frameOf(p)
		put(r.body, frame)
		for _, w in r.wings do
			local wing, tip = FathomLife.wingFrames(frame, w.e, beat)
			put(w.near, wing)
			put(w.tip, tip)
		end
	end
	if s.turtle then
		local p, beat = Life.turtleAt(t)
		local frame = frameOf(p)
		if near(frame.Position) then
			put(s.turtle.body, frame)
			for _, fl in s.turtle.flippers do
				put(fl.parts, FathomLife.flipperFrame(frame, fl.e, beat))
			end
		end
	end
	if s.wheel and near(town(Fathom.WHEEL.a, 40, Fathom.WHEEL.b)) then
		put(s.wheel.rim, FathomLife.wheelFrame(t))
		for i, c in s.wheel.cabins do
			put(c, FathomLife.cabinFrame(i - 1, t))
		end
	end
	if s.carousel and near(town(Fathom.CAROUSEL.a, 0, Fathom.CAROUSEL.b)) then
		put(s.carousel, FathomLife.carouselFrame(t))
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
	for _, v in s.vents do
		local on = (v.at - eye).Magnitude < 320
		if v.e.Enabled ~= on then
			v.e.Enabled = on
		end
	end
	if s.motes then
		s.motes.CFrame = CFrame.new(eye + cam.CFrame.LookVector * 30)
	end
	if s.odessa then
		pcall(QuestFolk.update, s.odessa, os.clock(), eye)
	end
	PastFilm.step(t)
end

function FathomLife.start()
	if not Fathom.OPEN then
		return
	end
	Farmland.onBuilt(function(tag: string, _lod: string, model: Model)
		local screen = if tag == "fathom:cinema" then model:FindFirstChild("ScreenFace", true) else nil
		if screen and screen:IsA("BasePart") then
			PastFilm.attach(screen)
		end
	end)
	local function moved()
		local now = player:GetAttribute("InFathom") == true
		if now and not set then
			local f = Instance.new("Folder")
			f.Name = "FathomLife"
			f.Parent = workspace
			local s: Set = { folder = f, fish = {}, jellies = {}, rays = {}, turtle = nil, vents = {}, wheel = nil, carousel = nil, motes = nil, odessa = nil, boards = nil, said = 0, gone = false }
			set = s
			task.spawn(build, s)
		elseif not now and set then
			set.gone = true
			set.folder:Destroy()
			set = nil
		end
	end
	player:GetAttributeChangedSignal("InFathom"):Connect(moved)
	player:GetAttributeChangedSignal("FathomState"):Connect(function()
		if set and set.boards then
			FathomGears.fill(set.boards)
		end
	end)
	moved()
	RunService.Heartbeat:Connect(FathomLife.step)
end

return FathomLife
