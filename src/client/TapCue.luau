--!strict
-- "Press this next": the cue the tutorial puts on whatever to tap (client/Popups/Tutorial) and the
-- NEXT GOAL hint under the goal tracker (client/Guide).
--
-- Kegan (2026-12-18) didn't like the pointing hand and picked a soft pulse, the cue most popular
-- Roblox games use: the button itself gently breathes (grows a touch, then settles) and, at the
-- top of each breath, a soft gold glow ring ripples out from it and fades away. Between ripples a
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

local TapCue = {}

-- One breath, in seconds; how much the button grows at the top of it (and at most how many pixels
-- wider, so a big card only swells a little); the ripple's reach past the calm ring, its life.
TapCue.PERIOD = 1.6
TapCue.GROW = 0.06
TapCue.GROW_PX = 8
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
	img.Size = UDim2.fromOffset(w + m, h + m)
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

-- What scales: a raised button (Ui.shadowed's "Face" on its base) breathes with its base, as its
-- press and hover do (UIMotion.bindButton). Left still: bubbles over the town (TapPop owns their
-- size), anything a layout places or sizes (it would grow from its corner, not in place), and
-- anything with a UIScale of its own.
local CENTRE = Vector2.new(0.5, 0.5)
local function hostOf(el: GuiObject): GuiObject?
	if el:FindFirstAncestorOfClass("BillboardGui") then
		return nil
	end
	local host: GuiObject = el
	local base = el.Parent
	if el:IsA("GuiButton") and el.Name == "Face" and base and base:IsA("GuiObject") and el.Size == UDim2.fromScale(1, 1) then
		host = base
	end
	local holder = host.Parent
	if not holder or holder:FindFirstChildWhichIsA("UIGridStyleLayout") then
		return nil
	end
	local own = host:FindFirstChildOfClass("UIScale")
	if own and own.Name ~= "UIMotionScale" then
		return nil
	end
	return host
end

-- Whether the player is pressing or hovering it now (UIMotion's own tweens own its size then).
local function busy(button: GuiButton?): boolean
	if not button then
		return false
	end
	local ok, state = pcall(function()
		return (button :: any).GuiState
	end)
	return ok and state ~= nil and state ~= Enum.GuiState.Idle and state ~= Enum.GuiState.NonInteractable
end

-- A breather keeps one button breathing: call it every frame with the target (nil for none). A
-- new target eases in from rest; the old one settles back to its size. While it's pressed or
-- hovered, and a moment after, the breath waits so the button's own press and hover play as usual.
function TapCue.breather(): (el: GuiObject?, t: number) -> ()
	local host: GuiObject? = nil
	local scale: UIScale? = nil
	local button: GuiButton? = nil
	local since = 0
	local quietFrom = 0
	local wrote = false

	local function settle()
		local s = scale
		if s and wrote and s.Parent and not busy(button) then
			TweenService:Create(s, TweenInfo.new(0.25, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		end
		host, scale, button, wrote = nil, nil, nil, false
	end

	return function(el: GuiObject?, t: number)
		local want = if el and el.Parent then hostOf(el) else nil
		if want ~= host then
			settle()
			if want then
				local s = Motion.scaleOf(want)
				-- (scaleOf centres it so it grows in place; if it couldn't, leave it be.)
				if want.AnchorPoint == CENTRE then
					host, scale, since, quietFrom = want, s, t, t
					local e = el :: GuiObject
					button = if e:IsA("GuiButton") then e else e:FindFirstChildWhichIsA("GuiButton", true)
				end
			end
		end
		local s = scale
		if not (s and host and s.Parent) then
			return
		end
		if busy(button) then
			quietFrom = t + 0.35
			return
		end
		if t < quietFrom or Motion.reduced() then
			return
		end
		local wide = math.max(1, (host :: GuiObject).AbsoluteSize.X / s.Scale)
		local grow = math.min(TapCue.GROW, TapCue.GROW_PX / wide)
		-- Eases in over its first breath, from wherever the button was, so nothing jumps.
		local ramp = math.clamp((t - math.max(since, quietFrom)) / TapCue.PERIOD, 0, 1)
		s.Scale = 1 + grow * TapCue.breath(t) * ramp * ramp * (3 - 2 * ramp)
		wrote = true
	end
end

return TapCue
