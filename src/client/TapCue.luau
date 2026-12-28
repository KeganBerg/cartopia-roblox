--!strict
-- "Press this next": the cue the tutorial puts on whatever to tap (client/Popups/Tutorial).
--
-- Kegan (2026-12-18) didn't like the pointing hand and picked a soft pulse, the cue most popular
-- Roblox games use: the button itself gently breathes (a light swells over it, then settles) and,
-- at the top of each breath, a soft gold glow ring ripples out from it and fades away. Between ripples a
-- calm glow ring stays round the button, so the target always reads.
--
-- No hard lines: every ring is the aura's soft glowing ring picture (tools/auratex "ring", a
-- feathered band with a faint glow either side) drawn 9-sliced, so it hugs a button's rounded
-- shape at any size with smooth edges and no seams. Before that picture is uploaded the rings
-- stay hidden and only the breathing shows. Reduce Motion: the calm ring alone, nothing moves.
--
-- One clock for everything (os.clock()), so the breath and the ripples always stay in step.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Pictures = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Pictures")) :: any
local Tex = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("AuraTextures")) :: any
local Ui = require(script.Parent.Ui)
local Motion = require(script.Parent.Motion)
local UIMotion = require(script.Parent.UIMotion) :: any

local TapCue = {}

-- One breath, in seconds; how bright the button's light is at the top of it; the ripple's reach
-- past the calm ring, its life.
TapCue.PERIOD = 1.6
TapCue.LIGHT = 0.26
TapCue.REACH = 12
TapCue.LIFE = 1.1
-- The calm ring's gap round the button, and the biggest corner it rounds to (cards, panels).
TapCue.GAP = 5
TapCue.CORNER = 18

local GOLD = Color3.fromHex("#ffca28")
local LIGHT = Color3.fromHex("#fff3c4")

-- The ring picture is 256 square: its band runs round the middle at 0.74 of the half-width (94.7
-- of 128 pixels), 33.3 pixels in from the picture's edge. Sliced through the middle, each corner
-- is a quarter of the ring and the sides stretch its band straight.
local HALF = 128
local BAND = 0.74 * HALF
local EDGE = HALF - BAND

-- 0 at rest, 1 at the top of the breath: eased in and out, no corners.
function TapCue.breath(t: number): number
	return 0.5 - 0.5 * math.cos(t * 2 * math.pi / TapCue.PERIOD)
end

-- Sliced corners are measured in screen pixels: the HUD's UIScale (0.55 on a phone) moves and
-- sizes the ring's box but not its corners, so SliceScale is turned into pixels from the box's
-- real size on screen.
TapCue.SLICE_IN_PIXELS = true

local function ring(parent: Instance, name: string, z: number): ImageLabel
	local img = Ui.new("ImageLabel", {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		BackgroundTransparency = 1,
		ScaleType = Enum.ScaleType.Slice,
		SliceCenter = Rect.new(HALF - 1, HALF - 1, HALF + 1, HALF + 1),
		ImageColor3 = GOLD,
		ImageTransparency = 1,
		-- (A tilt too small to see: Roblox then draws the picture between pixels, not at whole ones.)
		Rotation = 0.01,
		Active = false,
		ZIndex = z,
		Parent = parent,
	}) :: ImageLabel
	-- (What the previews draw it from: tools/emulate/render.mjs.)
	img:SetAttribute("Key", "auratex:ring")
	local id = Tex.ring and Tex.ring.id or 0
	if id ~= 0 then
		Pictures.set(img, "Image", id)
	else
		-- Not uploaded yet (a fresh build before its first publish): no ring, never a blank square.
		img.Visible = false
	end
	return img
end

export type Cue = { frame: Frame, calm: ImageLabel, ripple: ImageLabel, reach: number }

-- A cue in `parent`: its frame is the button's box (place() it, or size it yourself), the rings
-- draw round that box. `reach`: how far the ripple spreads (less where other HUD sits close by).
function TapCue.new(parent: Instance?, z: number, name: string?, reach: number?): Cue
	local frame = Ui.new("Frame", { Name = name or "TapCue", BackgroundTransparency = 1, Active = false, Visible = false, ZIndex = z, Parent = parent }) :: Frame
	return { frame = frame, calm = ring(frame, "Calm", z), ripple = ring(frame, "Ripple", z), reach = reach or TapCue.REACH }
end

-- The cue's box, in its parent's units.
function TapCue.place(cue: Cue, x: number, y: number, w: number, h: number)
	cue.frame.Position = UDim2.fromOffset(x, y)
	cue.frame.Size = UDim2.fromOffset(w, h)
end

-- A ring `gap` units outside a w x h box: rounded like the button (half its height for a pill,
-- at most CORNER), the band right on that line. `px`: screen pixels per unit.
local function fit(img: ImageLabel, w: number, h: number, gap: number, px: number)
	local r = math.min(math.min(w, h) / 2, TapCue.CORNER) + gap
	local s = r / BAND * 0.97
	img.SliceScale = if TapCue.SLICE_IN_PIXELS then s * px else s
	local m = 2 * (gap + EDGE * s)
	-- (By scale, as offsets are rounded to whole pixels: the ripple spreads smoothly.)
	img.Size = UDim2.fromScale((w + m) / math.max(1, w), (h + m) / math.max(1, h))
end

-- Draws the cue at time t round a w x h box (the box in its parent's units).
function TapCue.step(cue: Cue, t: number, w: number, h: number)
	local still = Motion.reduced()
	local b = if still then 0.5 else TapCue.breath(t)
	-- The calm ring: glows a little brighter as the button swells.
	-- Screen pixels per unit (the HUD is laid out at 1280x800 and scaled to the screen).
	local px = if h > 0 and cue.frame.AbsoluteSize.Y > 0 then cue.frame.AbsoluteSize.Y / h else 1
	fit(cue.calm, w, h, TapCue.GAP, px)
	cue.calm.ImageTransparency = 0.42 - 0.22 * b
	cue.calm.ImageColor3 = GOLD:Lerp(LIGHT, 0.45 * b)
	-- The ripple leaves at the top of each breath, slows as it spreads, and fades out to nothing.
	local u = ((t - TapCue.PERIOD / 2) % TapCue.PERIOD) / TapCue.LIFE
	if still or u >= 1 then
		cue.ripple.ImageTransparency = 1
	else
		local out = 1 - (1 - u) ^ 3
		fit(cue.ripple, w, h, TapCue.GAP + cue.reach * out, px)
		cue.ripple.ImageTransparency = 0.3 + 0.7 * u * u
		cue.ripple.ImageColor3 = LIGHT:Lerp(GOLD, math.min(1, u * 1.6))
	end
end

-- ── The breathing button ───────────────────────────────────────────────────────────────────────

-- What lights up: the button itself, or the raised face of a card that holds one. Left alone:
-- bubbles over the town (the ring is enough), and anything UIMotion.light can't cover.
local function faceOf(el: GuiObject): GuiObject?
	if el:FindFirstAncestorOfClass("BillboardGui") then
		return nil
	end
	if el:IsA("GuiButton") then
		return el
	end
	return el:FindFirstChildWhichIsA("GuiButton", true)
end

-- A breather keeps one button breathing: call it every frame with the target (nil for none). A
-- new target eases in from rest; the old one fades back. It breathes with light, not size: grown
-- a few pixels over most of a second, the button crept a whole pixel at a time (UIMotion.bindButton).
function TapCue.breather(): (el: GuiObject?, t: number) -> ()
	local from: GuiObject? = nil
	local face: GuiObject? = nil
	local light: Frame? = nil
	local since = 0

	return function(el: GuiObject?, t: number)
		-- (Looked up again only for a new target, or while its button isn't there.)
		local want = face
		if el ~= from or not (face and face.Parent) then
			from = el
			want = if el and el.Parent then faceOf(el) else nil
		end
		if want ~= face then
			local l = light
			if l and l.Parent then
				TweenService:Create(l, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 }):Play()
			end
			face, since = want, t
			light = if want then UIMotion.light(want, "BreathLight", UIMotion.glow(want)) else nil
		end
		local l = light
		if not (l and l.Parent) or Motion.reduced() then
			return
		end
		-- Eases in over its first breath, so nothing jumps.
		local ramp = math.clamp((t - since) / TapCue.PERIOD, 0, 1)
		l.BackgroundTransparency = 1 - TapCue.LIGHT * TapCue.breath(t) * ramp * ramp * (3 - 2 * ramp)
	end
end

return TapCue
