--!strict
-- What moves about Blackgull on its own (shared/PrisonLife says what and where): smoke, steam, dust in
-- the light, the foghorn's turning lamp, weathervanes, clocks telling the player's own time, screens, the
-- crane's load, rats. client/Prison builds it when they come to the island, steps it and lets it go.
-- Each thing only runs near enough to be seen.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Gull = require(Shared:WaitForChild("Blackgull")) :: any
local Plan = require(Shared:WaitForChild("PrisonLife")) :: any
local Detail = require(script.Parent.Detail)
local Rats = require(script.Parent.Rats) :: any
local Beams = require(script.Parent.Blackgull) :: any -- (its searchlights' soft light)
local SandKit = require(script.Parent.SandKit) :: any

local Life = {}

local TURN = math.pi * 2

local model: Model? = nil
local airs: { { at: Vector3, near: number, emitter: ParticleEmitter } } = {}
local clocks: { { at: Vector3, frame: CFrame, hour: any, minute: any, second: any, shown: number } } = {}
local vanes: { { at: Vector3, built: any } } = {}
local screens: { { at: Vector3, frame: CFrame, w: number, h: number, show: string, line: BasePart, blip: BasePart, seed: number } } = {}
local rats: { any } = {}
local trolley: any, load: any, craneAt: Vector3 = nil, nil, Vector3.zero
local shutters: any, lamp: BasePart?, lensAt: Vector3 = nil, nil, Vector3.zero
local mast: BasePart?, mastLight: PointLight?, mastAt: Vector3 = nil, nil, Vector3.zero

local function world(u: number, y: number, v: number): Vector3
	local x, z = Gull.fromIsland(u, v)
	return Vector3.new(x, y, z)
end
local function plain(name: string, size: Vector3, cf: CFrame, colour: string): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = Color3.fromHex(colour)
	p.Size = size
	p.CFrame = cf
	p.Parent = model
	return p
end
local function ramp(...: number): NumberSequence
	local list, q = {}, { ... }
	for i = 1, #q, 2 do
		table.insert(list, NumberSequenceKeypoint.new(q[i], q[i + 1]))
	end
	return NumberSequence.new(list)
end

-- ---- Smoke, steam and dust ---------------------------------------------------------------------------------

local function air(a: any)
	local dust = a.kind == "dust"
	local p = plain("Air", if dust then Vector3.new(a.w, 8, a.d) else Vector3.new(0.6, 0.2, 0.6), CFrame.new(world(a.u, a.y, a.v)), "#ffffff")
	p.Transparency = 1
	local e = Instance.new("ParticleEmitter")
	e.Name = a.kind
	e.EmissionDirection = Enum.NormalId.Top
	e.LightInfluence = 1
	e.Rotation = NumberRange.new(0, 360)
	if dust then
		e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		e.Color = ColorSequence.new(Color3.fromHex("#ffe9c4"))
		e.LightEmission = 0.4
		e.LightInfluence = 0.4
		e.Transparency = ramp(0, 1, 0.25, 0.55, 0.75, 0.6, 1, 1)
		e.Size = NumberSequence.new(0.13)
		e.Lifetime = NumberRange.new(7, 11)
		e.Rate = 7
		e.Speed = NumberRange.new(0.1, 0.4)
		e.SpreadAngle = Vector2.new(180, 180)
	else
		e.Texture = "rbxasset://textures/particles/smoke_main.dds"
		e.RotSpeed = NumberRange.new(-14, 14)
		e.SpreadAngle = Vector2.new(9, 9)
		-- (The wind that carries the mist, client/Blackgull.)
		if a.kind == "steam" then
			e.Color = ColorSequence.new(Color3.fromHex("#f4f7f8"))
			e.Transparency = ramp(0, 1, 0.2, 0.72, 0.6, 0.86, 1, 1)
			e.Size = ramp(0, 0.3, 1, 1.7)
			e.Lifetime = NumberRange.new(1.6, 2.4)
			e.Rate = 5
			e.Speed = NumberRange.new(1, 1.6)
		else
			local thick = if a.kind == "chimney" then 1 else 0.5
			e.Color = ColorSequence.new(Color3.fromHex("#a9b0b4"), Color3.fromHex("#d3dadd"))
			e.Transparency = ramp(0, 1, 0.08, 0.5, 0.5, 0.78, 1, 1)
			e.Size = ramp(0, 1.8 * thick, 0.4, 5.5 * thick, 1, 12 * thick)
			e.Lifetime = NumberRange.new(5, 7.5)
			e.Rate = 3.4
			e.Speed = NumberRange.new(3.2, 4.6)
			e.Drag = 0.25
			e.Acceleration = Vector3.new(0.75, 0.1, 0.5)
		end
	end
	if Detail.low() then
		e.Rate *= 0.5
	end
	e.Enabled = false
	e.Parent = p
	table.insert(airs, { at = p.CFrame.Position, near = a.near, emitter = e })
end

-- ---- Built and let go ----------------------------------------------------------------------------------------

function Life.build(parent: Instance)
	Life.clear()
	local m = Instance.new("Model")
	m.Name = "PrisonLife"
	m.Parent = parent
	model = m
	for _, a in Plan.AIR do
		air(a)
	end
	for _, c in Plan.CLOCKS do
		local at = world(c.u, c.y, c.v)
		local frame = CFrame.new(at) * CFrame.Angles(0, c.turn, 0)
		table.insert(clocks, {
			at = at,
			frame = frame,
			hour = SandKit.parts(Plan.hand("hour", c.k), frame, m),
			minute = SandKit.parts(Plan.hand("minute", c.k), frame, m),
			second = SandKit.parts(Plan.hand("second", c.k), frame, m),
			shown = -1,
		})
	end
	for _, q in Plan.VANES do
		local at = world(q.u, q.y, q.v)
		table.insert(vanes, { at = at, built = SandKit.parts(Plan.vane(), CFrame.new(at), m) })
	end
	local C = Plan.CRANE
	craneAt = world(C.u, C.y, C.v)
	trolley = SandKit.parts(Plan.trolley(), CFrame.new(craneAt), m)
	load = SandKit.parts(Plan.load(), CFrame.new(craneAt), m)
	-- The foghorn's lamp: two soft beams from its lens, either way.
	local L = Plan.LENS
	lensAt = world(L.u, L.y, L.v)
	shutters = SandKit.parts(Plan.shutters(), CFrame.new(lensAt), m)
	local core = plain("LensCore", Vector3.new(1, 1, 1), CFrame.new(lensAt), "#ffffff")
	core.Transparency = 1
	local mid = Instance.new("Attachment")
	mid.Parent = core
	for _, s in { -1, 1 } do
		local tip = Instance.new("Attachment")
		tip.Position = Vector3.new(0, -6, s * L.reach)
		tip.Parent = core
		local b = Instance.new("Beam")
		b.Name = "LensBeam"
		b.Attachment0, b.Attachment1 = mid, tip
		b.Width0, b.Width1 = 5, 34
		b.FaceCamera = true
		b.LightEmission = 0.8
		b.LightInfluence = 0
		b.Color = ColorSequence.new(Color3.fromHex("#ffe9bd"))
		b.Transparency = ramp(0, 0.62, 0.35, 0.84, 1, 1)
		b.Segments = 4
		Beams.soften(b)
		b.Parent = core
	end
	lamp = core
	local M = Plan.MAST
	local red = plain("MastGlow", Vector3.new(2, 2, 2), CFrame.new(world(M.u, M.y, M.v)), "#ff5a3c")
	red.Shape = Enum.PartType.Ball
	mast, mastAt = red, red.CFrame.Position
	mastLight = SandKit.glow(red, "#ff5a3c", 24, 1.4)
	for i, s in Plan.SCREENS do
		local at = world(s.u, s.y, s.v)
		local frame = CFrame.new(at) * CFrame.Angles(0, s.turn, 0)
		local line = plain("ScreenLine", Vector3.new(s.w, 0.14, 0.04), frame, "#dff7f0")
		line.Transparency = 0.55
		local blip = plain("ScreenBlip", if s.show == "sea" then Vector3.new(0.5, 0.12, 0.05) else Vector3.new(0.26, 0.8, 0.05), frame, "#f4fff9")
		table.insert(screens, { at = at, frame = frame, w = s.w, h = s.h, show = s.show, line = line, blip = blip, seed = i * 1.7 })
	end
	for i, r in Plan.RATS do
		table.insert(rats, Rats.new(m, world(r[1], r[2], r[3]), world(r[4], r[2], r[5]), i))
	end
end

function Life.clear()
	if model then
		model:Destroy()
	end
	model = nil
	airs, clocks, vanes, screens, rats = {}, {}, {}, {}, {}
	trolley, load, shutters, lamp, mast, mastLight = nil, nil, nil, nil, nil, nil
end

-- ---- Each frame ------------------------------------------------------------------------------------------------

local slow = 0
function Life.step(dt: number, now: number, p: Vector3)
	if not model then
		return
	end
	local function near(at: Vector3, r: number): boolean
		return (at - p).Magnitude < r
	end
	slow -= dt
	if slow <= 0 then
		slow = 0.5
		for _, a in airs do
			local on = near(a.at, a.near)
			if a.emitter.Enabled ~= on then
				a.emitter.Enabled = on
			end
		end
	end
	-- Clocks tick once a second.
	for _, c in clocks do
		if near(c.at, 120) then
			local t = os.date("*t") :: any
			if t.sec ~= c.shown then
				c.shown = t.sec
				local h, mi, s = Plan.hands(t.hour, t.min, t.sec)
				SandKit.shift(c.hour, c.frame * CFrame.Angles(0, 0, -h))
				SandKit.shift(c.minute, c.frame * CFrame.Angles(0, 0, -mi))
				SandKit.shift(c.second, c.frame * CFrame.Angles(0, 0, -s))
			end
		end
	end
	-- The vanes hunt about in the wind off the sea.
	for i, q in vanes do
		if near(q.at, 420) then
			local a = 0.5 + math.sin(now * 0.31 + i) * 0.42 + math.sin(now * 0.83 + i * 2) * 0.16
			SandKit.shift(q.built, CFrame.new(q.at) * CFrame.Angles(0, a, 0))
		end
	end
	if near(craneAt, 130) then
		-- The trolley creeps along and back; the load hangs a little behind it and sways.
		local w = 0.16
		local at = craneAt + Vector3.new(math.sin(now * w) * Plan.CRANE.along, 0, 0)
		SandKit.shift(trolley, CFrame.new(at))
		SandKit.shift(load, CFrame.new(at) * CFrame.Angles(math.sin(now * 0.9) * 0.02, math.sin(now * 0.23) * 0.16, math.sin(now * 1.27) * 0.035))
	end
	local core = lamp
	if core and near(lensAt, 1100) then
		local cf = CFrame.new(lensAt) * CFrame.Angles(0, (now * Plan.LENS.turn) % TURN, 0)
		core.CFrame = cf
		if near(lensAt, 320) then
			SandKit.shift(shutters, cf)
		end
	end
	if mast and mastLight and near(mastAt, 700) then
		-- A slow red wink: up, held, down.
		local k = math.clamp(math.sin(now * 2.1) * 1.6 + 0.4, 0, 1)
		mast.Transparency = 1 - k
		mastLight.Brightness = 1.4 * k
	end
	local parts, cfs = {}, {}
	for _, s in screens do
		if near(s.at, 90) then
			local down = (now * 0.32 + s.seed) % 1
			table.insert(parts, s.line)
			table.insert(cfs, s.frame * CFrame.new(0, (0.5 - down) * s.h, 0.01))
			-- (Someone on their round, back and forth; a gull over the sea.)
			local q = (now * 0.07 + s.seed) % 2
			local x = (math.abs(q - 1) - 0.5) * (s.w - 0.6)
			local y = if s.show == "sea" then 0.9 + math.sin(now * 1.4 + s.seed) * 0.25 elseif s.show == "yard" then 0.05 + math.abs(math.sin(now * 5)) * 0.05 else -0.9 + math.abs(math.sin(now * 5)) * 0.05
			table.insert(parts, s.blip)
			table.insert(cfs, s.frame * CFrame.new(x, y, 0.02))
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
	for _, r in rats do
		if near(r.a:Lerp(r.b, 0.5), 90) then
			Rats.step(r, math.min(dt, 0.1), now % 1000, p)
		end
	end
end

return Life
