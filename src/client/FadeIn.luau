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
-- Leaving: FadeIn.out(model) fades it away and then destroys it; FadeIn.hide(model, t, done) fades
-- it away and calls done (a level of detail kept for later). A fade started on something already
-- fading carries on from where it is, so turning back never jumps.

local RunService = game:GetService("RunService")

local Detail = require(script.Parent:WaitForChild("Detail"))

local FadeIn = {}

FadeIn.TIME = 0.45
FadeIn.LIGHT_TIME = 1.1
-- Parts fading at once: past this, new ones just appear (a teleport into the city builds a lot
-- in one go, and a dissolve nobody can see isn't worth the frame time). Each fading part is
-- written every frame and drawn as see-through: Studio on a PC dipped to 25-40 FPS with ~1,900
-- fading on the way into Meridian (2026-12-18), so this is kept to about one city block's worth.
local MOST = 1000
-- ... on phones and low graphics settings (client/Detail): every fading part is drawn as
-- see-through each frame, which costs a phone far more than a PC.
local MOST_LOW = 300

type Fade = {
	parts: { BasePart },
	wrote: { number },
	lights: { Light },
	bright: { number },
	root: Instance,
	from: number, -- modifier at the start (1 = faded)
	to: number,
	m: number, -- the modifier written last
	t: number,
	time: number,
	done: ((number) -> ())?, -- called with how many parts were in it
}

local fades: { Fade } = {}
-- The fade each root is in now (a new fade on the same root takes over from where it is).
local fadeOf: { [Instance]: Fade } = setmetatable({}, { __mode = "k" }) :: any
-- Each light's own brightness (a light caught halfway through a fade isn't at it).
local brightOf: { [Light]: number } = setmetatable({}, { __mode = "k" }) :: any
local fading = 0
local running = false
-- What's faded away and waits to be destroyed: a few hundred parts a frame (DESTROY_PER_FRAME),
-- not a whole street's worth in the one frame their fades end together.
local doomed: { { root: Instance, n: number } } = {}
local DESTROY_PER_FRAME = 300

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
		f.m = m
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
		-- (The modifier going down = coming in. Its lights come up from where they were over
		-- LIGHT_TIME; going, they dim as the parts fade.)
		local coming = f.to < f.from
		local kl = smooth(f.t / math.max(f.time, FadeIn.LIGHT_TIME))
		local lit = if coming then (1 - f.from) + (f.from - f.to) * kl else 1 - m
		for j, l in f.lights do
			l.Brightness = f.bright[j] * lit
		end
		if f.t >= (if coming and #f.lights > 0 then math.max(f.time, FadeIn.LIGHT_TIME) else f.time) then
			table.remove(fades, i)
			fading -= #f.parts
			if fadeOf[f.root] == f then
				fadeOf[f.root] = nil
			end
			if f.done then
				f.done(#f.parts)
			end
		end
	end
	local budget = DESTROY_PER_FRAME
	while #doomed > 0 and budget > 0 do
		local d = table.remove(doomed, 1) :: { root: Instance, n: number }
		budget -= math.max(d.n, 1)
		d.root:Destroy()
	end
	if #fades == 0 and #doomed == 0 then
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

-- Stops root's fade where it is (without its done), giving back the modifier it had reached.
local function cancel(root: Instance): number?
	local f = fadeOf[root]
	if not f then
		return nil
	end
	fadeOf[root] = nil
	local i = table.find(fades, f)
	if i then
		table.remove(fades, i)
		fading -= #f.parts
	end
	return f.m
end

local function begin(root: Instance, from: number, to: number, time: number, done: ((number) -> ())?)
	-- (Already fading the other way, e.g. turning back to something on its way out: carry on from
	-- where it is, over the part of the time that's left.)
	local was = cancel(root)
	if was then
		local span = math.abs(to - from)
		time *= if span > 0 then math.abs(to - was) / span else 0
		from = was
	end
	local parts, lights = collect(root)
	local most = if Detail.low() then MOST_LOW else MOST
	if fading + #parts > most and #lights == 0 then
		for _, p in parts do
			p.LocalTransparencyModifier = to
		end
		if done then
			done(#parts)
		end
		return
	end
	local bright = {}
	for j, l in lights do
		local own = brightOf[l] or l.Brightness
		brightOf[l] = own
		bright[j] = own
		if to < from then
			l.Brightness = own * (1 - from)
		end
	end
	local big = fading + #parts > most
	local wrote = {}
	for j, p in parts do
		local m = if big then to else from
		p.LocalTransparencyModifier = m
		wrote[j] = if big then -1 else m
	end
	fading += #parts
	local f: Fade = { root = root, parts = parts, wrote = wrote, lights = lights, bright = bright, from = from, to = to, m = from, t = 0, time = math.max(time, 1e-3), done = done }
	table.insert(fades, f)
	fadeOf[root] = f
	start()
end

-- Dissolves root (a model or a part, with everything in it) in. Call it right after parenting.
-- (On something that's fading away, it turns back from where it is.)
function FadeIn.show(root: Instance, time: number?)
	if root:GetAttribute("FadingOut") then
		return
	end
	begin(root, 1, 0, time or FadeIn.TIME, nil)
end

-- Dissolves root away and keeps it, then calls done (to take it out of the workspace, say). A
-- FadeIn.show on it before then turns it back, and done is never called.
function FadeIn.hide(root: Instance, time: number?, done: (() -> ())?)
	begin(root, 0, 1, time or FadeIn.TIME, if done then function(_: number)
		done()
	end else nil)
end

-- Drops root's fade where it is, without its done (it's being destroyed or rebuilt anyway).
function FadeIn.stop(root: Instance)
	cancel(root)
end

-- Fades root away, then destroys it.
function FadeIn.out(root: Instance, time: number?)
	-- (Already on its way out.)
	if root:GetAttribute("FadingOut") then
		return
	end
	root:SetAttribute("FadingOut", true)
	begin(root, 0, 1, time or FadeIn.TIME, function(n: number)
		table.insert(doomed, { root = root, n = n })
		start()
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
