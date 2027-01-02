--!strict
-- The air in Canary Deep's rooms (client/Mine builds them): dust hanging in the lamplight, cinders in the
-- mill, sparkles off the crystals, drips from a wet roof, and the Lamp Room's lanterns swinging a little.
-- It goes along with the camera, so a few dozen specks fill a cavern. Less of it on a phone, and none
-- drifting with Reduce motion on.

local RunService = game:GetService("RunService")
local Detail = require(script.Parent.Detail) :: any
local Motion = require(script.Parent.Motion) :: any
local SandKit = require(script.Parent.SandKit) :: any

local Air = {}

-- (Not forcefield_glow_main.dds: Roblox draws nothing with it; Studio, 2026-12-28.)
local MOTE = "rbxasset://textures/particles/smoke_main.dds"
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
-- For each room: { picture, colour, how many a second, size, seconds, the way it drifts (up is +), glow }
type Look = { tex: string, c: string, rate: number, size: number, life: number, up: number, glow: number }
local DUST: Look = { tex = MOTE, c = "#ffdca6", rate = 14, size = 0.3, life = 6, up = 0.25, glow = 0.35 }
local function drip(c: string): Look
	return { tex = MOTE, c = c, rate = 9, size = 0.32, life = 0.9, up = -34, glow = 0.3 }
end
Air.LOOKS = {
	lamp = { DUST },
	violet = { { tex = SPARK, c = "#e2b3ff", rate = 12, size = 0.5, life = 3.4, up = 0.4, glow = 0.8 } },
	mill = { { tex = MOTE, c = "#ff9a3c", rate = 22, size = 0.36, life = 4, up = 3.4, glow = 1 }, { tex = MOTE, c = "#b89a84", rate = 6, size = 0.34, life = 6, up = 0.6, glow = 0.1 } },
	sump = { drip("#bff5e2"), { tex = MOTE, c = "#8ff0cc", rate = 9, size = 0.28, life = 6, up = 0.3, glow = 0.5 } },
	black = { drip("#a9c8f0"), { tex = MOTE, c = "#8fb4e8", rate = 8, size = 0.28, life = 6, up = 0.15, glow = 0.25 } },
	deep = { DUST },
	car = { { tex = SPARK, c = "#ffb3ec", rate = 13, size = 0.5, life = 3.4, up = 0.4, glow = 0.8 } },
	-- (Frostfall Cavern, client/IceCave: fine frost sinking through the light, a glint here and there.)
	frost = { { tex = MOTE, c = "#dff4ff", rate = 16, size = 0.24, life = 7, up = -0.7, glow = 0.45 }, { tex = SPARK, c = "#c8efff", rate = 5, size = 0.34, life = 3, up = -0.3, glow = 0.8 } },
	-- (Under Velora, client/Sewer: dust and damp hanging in the lamplight.)
	sewer = { { tex = MOTE, c = "#e8c48c", rate = 9, size = 0.22, life = 7, up = 0.2, glow = 0.25 } },
	climb = { { tex = MOTE, c = "#d8bea0", rate = 18, size = 0.34, life = 3, up = -3, glow = 0.15 } },
} :: { [string]: { Look } }

type Swing = { list: { any }, at: CFrame, ph: number }
local part: BasePart? = nil
local link: RBXScriptConnection? = nil

function Air.stop()
	if link then
		link:Disconnect()
		link = nil
	end
	if part then
		part:Destroy()
		part = nil
	end
end

local function emitter(l: Look, few: number): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	local falling = l.up < -20
	e.Texture = l.tex
	e.Color = ColorSequence.new(Color3.fromHex(l.c))
	e.LightEmission = l.glow
	e.LightInfluence = 1 - l.glow
	-- (In and out softly: nothing pops.)
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, 0.12), NumberSequenceKeypoint.new(0.7, 0.2), NumberSequenceKeypoint.new(1, 1) })
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, l.size, l.size * 0.4), NumberSequenceKeypoint.new(1, l.size * 0.8, l.size * 0.3) })
	e.Squash = NumberSequence.new(if falling then 1.6 else 0)
	e.Lifetime = NumberRange.new(l.life * 0.7, l.life)
	e.Rate = l.rate * few
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.EmissionDirection = if l.up < 0 then Enum.NormalId.Bottom else Enum.NormalId.Top
	e.Speed = NumberRange.new(math.abs(l.up) * 0.6, math.abs(l.up))
	e.SpreadAngle = if falling then Vector2.zero else Vector2.new(50, 50)
	e.Rotation = NumberRange.new(0, if falling then 0 else 360)
	return e
end

-- tags: the room's tagged pieces (client/Mine); the hanging lanterns are "sway:<where they hang>".
function Air.start(id: string, frame: CFrame, tags: { [string]: { any } })
	Air.stop()
	local looks = Air.LOOKS[id]
	if not looks or Motion.reduced() then
		return
	end
	local p = Instance.new("Part")
	p.Name = "MineAir"
	p.Anchored, p.Transparency = true, 1
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	p.Size = Vector3.new(58, 26, 58)
	p.CFrame = frame
	for _, l in looks do
		emitter(l, if Detail.low() then 0.4 else 1).Parent = p
	end
	p.Parent = workspace
	part = p
	local swings: { Swing } = {}
	for tag, list in tags do
		local a, b, c = string.match(tag, "^sway:(%-?[%d%.]+),(%-?[%d%.]+),(%-?[%d%.]+)$")
		if a then
			table.insert(swings, { list = list, at = CFrame.new(tonumber(a) :: number, tonumber(b) :: number, tonumber(c) :: number), ph = #swings * 1.7 })
		end
	end
	local t = 0
	link = RunService.Heartbeat:Connect(function(dt: number)
		t += dt
		local cam = workspace.CurrentCamera
		if cam then
			p.CFrame = CFrame.new(cam.CFrame.Position + cam.CFrame.LookVector * 27)
		end
		for _, s in swings do
			local swing = CFrame.Angles(math.sin(t * 1.3 + s.ph) * 0.045, 0, math.sin(t * 0.9 + s.ph * 2) * 0.03)
			SandKit.shift(s.list, frame * s.at * swing * s.at:Inverse())
		end
	end)
end

return Air
