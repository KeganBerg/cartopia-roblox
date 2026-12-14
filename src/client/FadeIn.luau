--!strict
-- Things that stream in round the player (city windows up close, shop insides, street props)
-- arrive as a short dissolve instead of popping in, and lights inside them come up from dark,
-- so nothing flashes on. Also: the one rule for when each lamp or window lights at dusk, so a
-- city's lights come on one by one as the evening darkens instead of all in the same instant.
--
-- The dissolve uses each part's LocalTransparencyModifier (this player's view only; a part keeps
-- its own Transparency), eased from fully faded to none over TIME seconds. If something else
-- changes a part's modifier mid-fade (client/Lifts hides a tower's body while you're up in it),
-- that part is left as it was set. Lights (Point/Spot/SurfaceLight) inside come up from 0 to
-- their brightness over LIGHT_TIME, which also hides Roblox's local-light warm-up (with
-- Lighting.Technology ShadowMap a new lamp's light builds up over a second or so).
--
-- Leaving: FadeIn.out(model) fades it away and then destroys it.

local RunService = game:GetService("RunService")

local Detail = require(script.Parent:WaitForChild("Detail"))

local FadeIn = {}

FadeIn.TIME = 0.45
FadeIn.LIGHT_TIME = 1.1
-- Parts fading at once: past this, new ones just appear (a teleport into the city builds a lot
-- in one go, and a dissolve nobody can see isn't worth the frame time).
local MOST = 2500
-- ... on phones and low graphics settings (client/Detail): every fading part is drawn as
-- see-through each frame, which costs a phone far more than a PC.
local MOST_LOW = 600

type Fade = {
	parts: { BasePart },
	wrote: { number },
	lights: { Light },
	bright: { number },
	from: number, -- modifier at the start (1 = faded)
	to: number,
	t: number,
	time: number,
	done: (() -> ())?,
}

local fades: { Fade } = {}
local fading = 0
local running = false

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

local function step(dt: number)
	for i = #fades, 1, -1 do
		local f = fades[i]
		f.t += dt
		local k = smooth(f.t / f.time)
		local m = f.from + (f.to - f.from) * k
		for j, p in f.parts do
			local was = f.wrote[j]
			if was < 0 then
				continue
			end
			-- (Someone else set it since: leave it theirs.)
			if math.abs(p.LocalTransparencyModifier - was) > 1e-3 then
				f.wrote[j] = -1
				continue
			end
			p.LocalTransparencyModifier = m
			f.wrote[j] = m
		end
		local kl = smooth(f.t / math.max(f.time, FadeIn.LIGHT_TIME))
		if f.to < f.from then
			kl = 1
		end
		for j, l in f.lights do
			l.Brightness = f.bright[j] * (if f.to < f.from then 1 - k else kl)
		end
		if f.t >= math.max(f.time, if f.to < f.from then 0 else FadeIn.LIGHT_TIME) then
			table.remove(fades, i)
			fading -= #f.parts
			if f.done then
				f.done()
			end
		end
	end
	if #fades == 0 then
		running = false
	end
end

local connection: RBXScriptConnection? = nil
local function start()
	if not connection then
		connection = RunService.RenderStepped:Connect(function(dt)
			if running then
				step(dt)
			end
		end)
	end
	running = true
end

local function collect(root: Instance): ({ BasePart }, { Light })
	local parts: { BasePart } = {}
	local lights: { Light } = {}
	if root:IsA("BasePart") then
		table.insert(parts, root)
	end
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(parts, d)
		elseif d:IsA("Light") then
			table.insert(lights, d)
		end
	end
	return parts, lights
end

local function begin(root: Instance, from: number, to: number, time: number, done: (() -> ())?)
	local parts, lights = collect(root)
	local most = if Detail.low() then MOST_LOW else MOST
	if fading + #parts > most and #lights == 0 then
		for _, p in parts do
			p.LocalTransparencyModifier = to
		end
		if done then
			done()
		end
		return
	end
	local bright = {}
	for j, l in lights do
		bright[j] = l.Brightness
		if to < from then
			continue
		end
		l.Brightness = 0
	end
	local big = fading + #parts > most
	local wrote = {}
	for j, p in parts do
		local m = if big then to else from
		p.LocalTransparencyModifier = m
		wrote[j] = if big then -1 else m
	end
	fading += #parts
	table.insert(fades, { parts = parts, wrote = wrote, lights = lights, bright = bright, from = from, to = to, t = 0, time = time, done = done })
	start()
end

-- Dissolves root (a model or a part, with everything in it) in. Call it right after parenting.
function FadeIn.show(root: Instance, time: number?)
	begin(root, 1, 0, time or FadeIn.TIME, nil)
end

-- Fades root away, then destroys it.
function FadeIn.out(root: Instance, time: number?)
	-- (Already on its way out.)
	if root:GetAttribute("FadingOut") then
		return
	end
	root:SetAttribute("FadingOut", true)
	begin(root, 0, 1, time or FadeIn.TIME, function()
		root:Destroy()
	end)
end

-- ---- Lights coming on at dusk -------------------------------------------------------------------

-- How dark it is (clock.nightAmount, 0 day .. 1 night) when the light whose steady 0-1 number is h
-- comes on: spread over FROM..TO, so each lamp and window has its own moment in the evening.
-- (The dusk is about four minutes of the town clock: the city's lights come on over about three.)
FadeIn.FROM, FadeIn.TO = 0.12, 0.78
function FadeIn.lit(h: number, night: number, from: number?, to: number?): boolean
	local a, b = from or FadeIn.FROM, to or FadeIn.TO
	return night >= a + (b - a) * h
end

-- The night amount in steps of 1/STEPS: a light's on/off is worked out again only when this
-- changes, so the whole city isn't gone over every frame.
FadeIn.STEPS = 40
function FadeIn.level(night: number): number
	return math.floor(night * FadeIn.STEPS + 0.5) / FadeIn.STEPS
end

return FadeIn
