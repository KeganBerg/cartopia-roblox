--!strict
-- Showing new players where to go next, in the first minutes:
--
-- - Guide.point(spot): a glowing gold beacon in the town over the tutorial's next tap (the building
--   whose bubble to tap, the lot for Rusty's): a soft column of light from the ground, rings
--   pulsing out on the ground, sparkles drifting up, and a big double chevron bobbing over it.
--   Popups/Tutorial calls it every frame with the spot (or nil); it only rebuilds when needed.
-- - Guide.goalArrow(ctx, tracker, button): after the tutorial, for a new town's first levels, a
--   soft gold ring ripples out of the HUD's goal tracker (client/TapCue, the tutorial's pulse) and
--   a "NEXT GOAL" tag bobs under it whenever the player has been idle a few seconds, until they
--   tap it a few times.
--
-- Client-only parts (nobody else sees them), no collisions, no shadows, a handful of parts, and
-- nothing runs while there's nothing to point at.

local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ui = require(script.Parent.Ui)
local Town = require(script.Parent.Town)
local Juice = require(script.Parent.Juice)
local HudClear = require(script.Parent.HudClear)
local TapCue = require(script.Parent.TapCue)

local Guide = {}

local GOLD = Color3.fromHex("#ffca28")
local LIGHT = Color3.fromHex("#fff3c4")
local SPARKLE_TEX = "rbxasset://textures/particles/sparkles_main.dds"
local RING_TEX = "rbxasset://textures/particles/explosion01_shockwave_main.dds"

-- The chevron's bars: length and thickness in studs, and how far each leans out.
local BAR_L, BAR_T, LEAN = 15, 3.4, math.rad(42)
-- How far over the spot the arrow floats, and how tall the light column is.
local ARROW_UP = 18
local COLUMN = 95

-- ── The beacon ─────────────────────────────────────────────────────────────────────────────────

type Beacon = {
	folder: Folder,
	base: BasePart,
	top: Attachment,
	chevrons: { { parts: { BasePart }, offset: number } },
}

local beacon: Beacon? = nil
local spotNow: Vector3? = nil -- where the beacon is (glides to the wanted spot)
local wanted: Vector3? = nil
local conn: RBXScriptConnection? = nil
local t0 = os.clock()

local function bare(p: BasePart, parent: Instance)
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = parent
end

local function build(): Beacon
	local folder = Instance.new("Folder")
	folder.Name = "Guide"
	-- An invisible holder for the light's attachments and emitters.
	local base = Instance.new("Part")
	base.Name = "Base"
	base.Transparency = 1
	base.Size = Vector3.new(1, 1, 1)
	bare(base, folder)
	local foot = Instance.new("Attachment")
	foot.Name = "Foot"
	foot.Position = Vector3.new(0, 0.6, 0)
	foot.Parent = base
	local top = Instance.new("Attachment")
	top.Name = "Top"
	top.Position = Vector3.new(0, COLUMN, 0)
	top.Parent = base
	-- The column: a wide soft gold band and a bright core, both fading upward.
	local function column(width0: number, width1: number, color: Color3, from: number)
		local b = Instance.new("Beam")
		b.Attachment0 = foot
		b.Attachment1 = top
		b.FaceCamera = true
		b.Segments = 1
		b.LightEmission = 1
		b.LightInfluence = 0
		b.Color = ColorSequence.new(color)
		b.Width0 = width0
		b.Width1 = width1
		b.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, from), NumberSequenceKeypoint.new(0.55, math.min(1, from + 0.35)), NumberSequenceKeypoint.new(1, 1) })
		b.Parent = base
	end
	column(16, 9, GOLD, 0.45)
	column(3.2, 1.6, LIGHT, 0.2)
	-- Rings rippling out over the ground, and sparkles drifting up the light.
	local rings = Instance.new("ParticleEmitter")
	rings.Name = "Rings"
	rings.Texture = RING_TEX
	rings.Color = ColorSequence.new(GOLD)
	rings.LightEmission = 1
	rings.LightInfluence = 0
	rings.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	rings.EmissionDirection = Enum.NormalId.Top
	rings.Speed = NumberRange.new(0.01)
	rings.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3), NumberSequenceKeypoint.new(1, 20) })
	rings.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 1) })
	rings.Lifetime = NumberRange.new(1.3)
	rings.Rate = 1.2
	rings.Parent = foot
	local motes = Instance.new("ParticleEmitter")
	motes.Name = "Motes"
	motes.Texture = SPARKLE_TEX
	motes.Color = ColorSequence.new(LIGHT, GOLD)
	motes.LightEmission = 1
	motes.LightInfluence = 0
	motes.EmissionDirection = Enum.NormalId.Top
	motes.Shape = Enum.ParticleEmitterShape.Disc
	motes.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	motes.Speed = NumberRange.new(8, 16)
	motes.SpreadAngle = Vector2.new(8, 8)
	motes.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.2, 1.6), NumberSequenceKeypoint.new(1, 0) })
	motes.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	motes.Lifetime = NumberRange.new(1.4, 2.4)
	motes.Rotation = NumberRange.new(0, 360)
	motes.RotSpeed = NumberRange.new(-90, 90)
	motes.Rate = 7
	motes.Parent = foot
	-- Two chevrons pointing down (the lower one brighter), each two neon bars meeting at a tip.
	local chevrons = {}
	for i = 1, 2 do
		local parts = {}
		for side = -1, 1, 2 do
			local bar = Instance.new("Part")
			bar.Name = "Chevron"
			bar.Material = Enum.Material.Neon
			bar.Color = GOLD
			bar.Size = Vector3.new(BAR_T, BAR_L, BAR_T)
			bare(bar, folder)
			bar:SetAttribute("Side", side)
			table.insert(parts, bar)
		end
		-- A dark backing bar behind each, so the gold reads against a bright lawn.
		for side = -1, 1, 2 do
			local back = Instance.new("Part")
			back.Name = "ChevronBack"
			back.Material = Enum.Material.SmoothPlastic
			back.Color = Color3.fromHex("#5c3d00")
			back.Size = Vector3.new(BAR_T + 1, BAR_L + 1, BAR_T * 0.5)
			bare(back, folder)
			back:SetAttribute("Side", side)
			back:SetAttribute("Back", true)
			table.insert(parts, back)
		end
		table.insert(chevrons, { parts = parts, offset = (i - 1) * 8.5 })
	end
	return { folder = folder, base = base, top = top, chevrons = chevrons }
end

-- Places one chevron with its tip at `tip`, turned to face `facing` (a flat direction).
local function placeChevron(c: { parts: { BasePart }, offset: number }, tip: Vector3, facing: CFrame, alpha: number)
	for _, bar in c.parts do
		local side = bar:GetAttribute("Side") :: number
		local back = bar:GetAttribute("Back") == true
		local lean = -side * LEAN
		-- The bar's middle sits up and out from the tip along its lean.
		local mid = Vector3.new(side * math.sin(LEAN) * BAR_L / 2, math.cos(LEAN) * BAR_L / 2, if back then BAR_T * 0.6 else 0)
		bar.CFrame = CFrame.new(tip) * facing * CFrame.new(mid) * CFrame.Angles(0, 0, lean)
		if not back then
			bar.Transparency = alpha
		else
			bar.Transparency = math.min(1, alpha + 0.15)
		end
	end
end

local function groundY(at: Vector3): number
	local f = Town.folder()
	local o = f and f:GetAttribute("Origin")
	return if typeof(o) == "Vector3" then o.Y else at.Y
end

-- From the town view the arrow can sit right under the HUD's top-centre pills, where a gold
-- slab round them read as a card stuck behind them (client/HudClear): there it fades out.
local hidden = 0 -- 0 shown .. 1 faded out under the HUD

local function frame()
	local b = beacon
	local want = wanted
	if not b or not want then
		return
	end
	local now = spotNow or want
	-- A short glide to a new spot (one step to the next), unless it's far (a jump).
	if (now - want).Magnitude > 400 or Juice.reduced() then
		now = want
	else
		now = now:Lerp(want, 0.18)
	end
	spotNow = now
	local ground = groundY(now)
	b.base.CFrame = CFrame.new(now.X, ground, now.Z)
	local tipBase = math.max(now.Y, ground) + ARROW_UP
	-- The light rises past the arrow, so it reads from across the town as a beacon.
	b.top.Position = Vector3.new(0, math.max(COLUMN, tipBase - ground + 40), 0)
	local cam = workspace.CurrentCamera
	local look = if cam then cam.CFrame.Position - now else Vector3.new(1, 0, 1)
	local flat = Vector3.new(look.X, 0, look.Z)
	local facing = if flat.Magnitude > 0.01 then CFrame.lookAt(Vector3.zero, flat.Unit) else CFrame.identity
	local t = os.clock() - t0
	local bob = if Juice.reduced() then 0 else math.sin(t * 3.2) * 2.4
	-- An eased fade (never a pop) while the arrow is behind the HUD's top-centre pills.
	local under = HudClear.behind(Vector3.new(now.X, tipBase + 6, now.Z), 40, 40)
	hidden = math.clamp(hidden + (if under then 0.12 else -0.12), 0, 1)
	for i, c in b.chevrons do
		-- The pair flows downward: each brightens in turn.
		local pulse = if Juice.reduced() then 0 else (math.sin(t * 5 - i * 1.4) + 1) / 2
		local alpha = if i == 1 then 0.05 + 0.15 * pulse else 0.25 + 0.4 * pulse
		alpha = alpha + (1 - alpha) * hidden
		placeChevron(c, Vector3.new(now.X, tipBase + bob + c.offset, now.Z), facing, alpha)
	end
end

-- Points the beacon at a spot in the town (a building's top, or the ground for a lot), or hides it.
function Guide.point(spot: Vector3?)
	if spot == nil then
		if beacon then
			beacon.folder.Parent = nil
		end
		wanted = nil
		spotNow = nil
		if conn then
			conn:Disconnect()
			conn = nil
		end
		return
	end
	wanted = spot
	if not beacon then
		beacon = build()
	end
	local b = beacon :: Beacon
	if b.folder.Parent ~= workspace then
		b.folder.Parent = workspace
		-- A little burst where it lands, the first time it shows.
		Juice.world(spot, { size = 10 })
	end
	if not conn then
		conn = RunService.RenderStepped:Connect(frame)
		frame()
	end
end

-- ── The HUD's goal tracker ─────────────────────────────────────────────────────────────────────

-- Shown for a new town's first levels; gone for good (this session) after this many taps.
Guide.GOAL_LEVELS = 4
Guide.GOAL_TAPS = 3
local IDLE = 4 -- seconds without input before the hint comes back

function Guide.goalArrow(ctx: any, tracker: GuiObject, button: GuiButton?, open: (() -> ())?)
	local store = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game"):WaitForChild("store")) :: any
	-- The whole hint is a button: tapping it opens Goals, like the tracker above it.
	-- (Still named GoalHand: HudClear and RacewayHud keep clear of it by that name.)
	local holder = Ui.new("TextButton", { Name = "GoalHand", Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, 4), Size = UDim2.fromOffset(120, 40), BackgroundTransparency = 1, Visible = false, ZIndex = 8, Parent = tracker })
	-- The tag bobs in its own mover frame (eased, sub-pixel), clear of the ripple's reach.
	local mover = Ui.new("Frame", { Name = "Bob", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 8, Parent = holder })
	local tagShadow, tagFace = Ui.shadowed({ Name = "Tag", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 12), Size = UDim2.fromOffset(104, 24), ZIndex = 8, Parent = mover }, { radius = 12, stroke = 2.5, drop = 3, colors = "gold" })
	-- The pulse round the tracker itself: its frame is the tracker's own box. (The tracker sits in
	-- the HUD's centre column and sizes itself to its words, so it can't breathe in place; the ring
	-- ripples out of it alone, a short way: MY CARS sits just above it.)
	local cue = TapCue.new(tracker, 7, "GoalCue", 6)
	cue.frame.Size = UDim2.fromScale(1, 1)
	local _ = tagShadow
	Ui.text({ Text = "NEXT GOAL", TextSize = 14, TextColor3 = Color3.fromHex("#4a2f00"), Size = UDim2.fromScale(1, 1), ZIndex = 9, Parent = tagFace })
	local taps = 0
	local function tapped()
		taps += 1
		holder.Visible = false
	end
	if button then
		button.Activated:Connect(tapped)
	end
	holder.Activated:Connect(function()
		tapped()
		if open then
			open()
		elseif ctx.open then
			ctx.open("goals")
		end
	end)
	local lastInput = os.clock()
	UserInputService.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.MouseMovement then
			lastInput = os.clock()
		end
	end)
	-- (A press doesn't take the tag away till it's let go: the cards hung under it move up as it goes,
	-- and a GO button on one slid out from under the finger, so the first press did nothing.)
	local pressed, pressedAt, letGoAt = false, -math.huge, -math.huge
	local function isPress(input: InputObject): boolean
		return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
	end
	UserInputService.InputBegan:Connect(function(input)
		if isPress(input) then
			pressed, pressedAt = true, os.clock()
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if isPress(input) then
			pressed, letGoAt = false, os.clock()
		end
	end)
	local function pressing(): boolean
		local now = os.clock()
		return (pressed and now - pressedAt < 1.5) or now - letGoAt < 0.15
	end
	local shownAt = 0
	-- Every rendered frame, with sub-pixel positions: a gentle sine bob (no rounding to whole
	-- pixels and no bounce corner, which read as jitter).
	RunService.RenderStepped:Connect(function()
		local s = store.useGame.getState()
		local want = s.level ~= nil
			and (s.tutorial or 99) >= 99
			and (s.level or 1) <= Guide.GOAL_LEVELS
			and taps < Guide.GOAL_TAPS
			and tracker.Visible
			and not s.visiting
			and (ctx.panel == nil or ctx.panel() == nil)
			and (os.clock() - lastInput > IDLE or (holder.Visible and pressing()))
		if want ~= holder.Visible then
			holder.Visible = want
			cue.frame.Visible = want
			if want then
				shownAt = os.clock()
				Juice.sparkles(tracker, { count = 5 })
			end
		end
		if want then
			local now = os.clock()
			mover.Position = UDim2.fromOffset(0, Guide.bob(now - shownAt, Juice.reduced()))
			-- The tracker's box in its own units (the HUD is laid out at 1280x800 and scaled).
			local k = if tracker.Size.Y.Offset > 0 then tracker.AbsoluteSize.Y / tracker.Size.Y.Offset else 1
			k = if k > 0 then k else 1
			TapCue.step(cue, now - shownAt, tracker.AbsoluteSize.X / k, tracker.AbsoluteSize.Y / k)
		end
	end)
end

-- The hint's drop in pixels at t seconds: eases down and up once every BOB_PERIOD, starting at rest.
Guide.BOB_PERIOD = 1.2
Guide.BOB_PX = 7
function Guide.bob(t: number, still: boolean?): number
	if still then
		return 0
	end
	return Guide.BOB_PX * (0.5 - 0.5 * math.cos(t * 2 * math.pi / Guide.BOB_PERIOD))
end

return Guide
