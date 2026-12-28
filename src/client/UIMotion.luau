-- UIMotion: Cartopia's menu and button motion, ported from the web game (src/index.css,
-- src/theme.css, src/ui/Menus.tsx, src/game/store.ts, src/lib/sound.ts). Client-only
-- (a LocalScript or a ModuleScript required by one). Copied into the kit by scripts/roblox/export.mjs.
--
--   local UIMotion = require(ReplicatedStorage.CartopiaData.UIMotion)
--   UIMotion.init(require(ReplicatedStorage.CartopiaData.Audio))  -- once, for the sounds
--   UIMotion.open(shopPanel)            -- rise in (a sheet from the bottom on phones) + menu sound
--   UIMotion.close(shopPanel)           -- drop away + menu sound, then Visible = false
--   UIMotion.swap(shopPanel, carsPanel) -- one menu taking another's place: instant + tab tick
--   UIMotion.bindAll(playerGui)         -- every button presses, hovers and taps, now and later
--   UIMotion.pop(rewardIcon)            -- a reward or unlock popping in
--   UIMotion.bump(coinLabel)            -- a number that just changed
--   UIMotion.shake(buyButton)           -- "can't do that" (plays the error sound)
--
-- A panel fades as a whole when it is a CanvasGroup (recommended for every menu); any other
-- GuiObject still slides and scales. Give a panel a dim Frame behind it named "Overlay"
-- (a sibling, same parent) and it fades in and out with the panel, the way the web overlay does.
--
-- In this game (the only changes from the kit's copy): sounds go through client/Sounds/Sfx rather
-- than the kit's Audio map, set with UIMotion.useSounds(play, lastPlayed) (client/Motion does), and
-- a button's tap sound is looked up as it's tapped, as the tap may close its menu.

local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local SoundService = game:GetService("SoundService")

local UIMotion = {}

-- Timings and easing. One family everywhere (2026-12-09 polish pass): things that move or
-- grow in ease out on Quint (a fast start and a soft landing, the web's cubic-bezier(.2,1,.3,1)),
-- things that leave ease in on Quad and are quicker than they came, and only small things (a
-- reward, a toast, a title) overshoot with Back. Big sheets never bounce: a full-screen slide with
-- Back overshot by ~40px on phones and read as a wobble.
UIMotion.Timing = {
	overlayIn = 0.18, -- the dim behind a menu fades in
	overlayOut = 0.15, -- and out
	panelIn = 0.26, -- rises 16px and grows from 92%, fading in (Quint Out)
	panelOut = 0.15, -- drops 12px and shrinks to 96%, fading out (Quad In)
	sheetIn = 0.3, -- phones: slides up from below the screen (Quint Out, no bounce)
	sheetOut = 0.18, -- and back down (Quad In)
	stillWindow = 0.25, -- a menu opening within this of another closing is just there (Menus.tsx `still`)
	press = 0.07, -- .big-btn:active: pushed 2px down while held
	release = 0.14,
	hover = 0.15, -- a light under the mouse, in and out
	pop = 0.3, -- unlockPop: 0 -> overshoot -> 100%
	bump = 0.45, -- a changed number's light, back to its own colour
	shake = 0.3, -- pitShake: 5px left and right
	title = 0.26, -- a menu's title pops in from 80% (Back)
	card = 0.22, -- a menu's cards grow in from 88%, one after another (Quint Out)
	cardStep = 0.025, -- between one card and the next
	cardMax = 0.15, -- the last card starts by then
	out = 0.12, -- a toast or pop-up card leaving
}
UIMotion.Panel = { rise = 16, drop = 12, scaleIn = 0.92, scaleOut = 0.96 }
-- (light, shade: how see-through a hovered button's light and a held one's shade are.)
UIMotion.Button = { pressDown = 2, light = 0.84, paleLight = 0.88, shade = 0.88, squeeze = 0.96 }
-- Phones get the bottom sheet: narrow screens, or touch screens short enough to be a phone.
UIMotion.SheetWidth = 700
UIMotion.SheetHeight = 500

local WHITE, PALE = Color3.new(1, 1, 1), Color3.fromHex("#1e88e5")
local QUINT_OUT = Enum.EasingStyle.Quint
local OUT, IN = Enum.EasingDirection.Out, Enum.EasingDirection.In

local audio = nil
local lastClosedAt = -math.huge
local openCount = 0
local playedAt = -math.huge
-- This game's own sound player (useSounds), and when it last played anything.
local soundPlay: ((string) -> ())? = nil
local soundLast: (() -> number)? = nil

local function reducedMotion()
	-- Settings > Reduce motion (client/Prefs), else Roblox's own setting.
	local me = game:GetService("Players").LocalPlayer
	local pick = me and me:GetAttribute("ReduceMotion")
	if type(pick) == "boolean" then
		return pick
	end
	local ok, on = pcall(function()
		return GuiService.ReducedMotionEnabled
	end)
	return ok and on == true
end

local function isPhone()
	local cam = workspace.CurrentCamera
	if not cam then
		return false
	end
	local size = cam.ViewportSize
	return size.X < UIMotion.SheetWidth or (UserInputService.TouchEnabled and size.Y < UIMotion.SheetHeight)
end

-- Until when UIMotion itself is moving an object (its Position tweens), and the last Position it
-- set, so centre() can tell its own moves from another script placing or resizing the object.
local movingUntil: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any
local placedAt: { [Instance]: UDim2 } = setmetatable({}, { __mode = "k" }) :: any

local function tween(inst, time, style, dir, goal)
	if goal.Position ~= nil then
		movingUntil[inst] = math.max(movingUntil[inst] or 0, os.clock() + time + 0.1)
	end
	local t = TweenService:Create(inst, TweenInfo.new(time, style, dir), goal)
	t:Play()
	return t
end

-- Sets a Position UIMotion owns (not another script's placing).
local function place(gui, pos)
	placedAt[gui] = pos
	gui.Position = pos
end

-- For screens that slide an object they also scale (Motion.scaleOf): a Position set here, or a
-- Position tween marked here, is in the centred object's own terms, so centre() keeps it centred.
-- Without this, a pop-up that set a start spot and slid home un-centred the object halfway
-- through and left it shifted right and down by half its size (Level Up, 2026-12-13).
UIMotion.place = place
function UIMotion.moving(gui: Instance, time: number)
	movingUntil[gui] = math.max(movingUntil[gui] or 0, os.clock() + time + 0.1)
end

-- A UIScale grows and shrinks an object round its AnchorPoint, so a button anchored at its top
-- left (most of them) grew to the right and down: a pulse looked like the button sliding right,
-- swelling, then sliding back (Kegan, 2026-12-12, Collect all). centre() moves the anchor to the
-- middle and shifts Position by the same amount, so the object sits exactly where it did and
-- every scale after that is round its centre. Left alone: objects a layout places (the layout
-- owns their spot), ones sized by AutomaticSize or a size/aspect constraint (Size isn't their
-- real size), and anything already centred. If another script later places or resizes it (in
-- its own terms, the old anchor), the old anchor comes back with the box where that script
-- meant it, so nothing is moved off its spot; it just scales from the corner again, as before.
local CENTRE = Vector2.new(0.5, 0.5)
local function shiftOf(size: UDim2, d: Vector2): UDim2
	return UDim2.new(size.X.Scale * d.X, size.X.Offset * d.X, size.Y.Scale * d.Y, size.Y.Offset * d.Y)
end
function UIMotion.centre(gui: GuiObject): boolean
	local done = gui:GetAttribute("UIMotionCentred")
	if done ~= nil then
		return done == true and gui.AnchorPoint == CENTRE
	end
	local parent = gui.Parent
	if not parent then
		return false -- not placed yet: nothing to keep still
	end
	local placedByLayout = parent ~= nil and parent:FindFirstChildWhichIsA("UIGridStyleLayout") ~= nil
	local sized = gui.AutomaticSize ~= Enum.AutomaticSize.None
		or gui:FindFirstChildWhichIsA("UISizeConstraint") ~= nil
		or gui:FindFirstChildWhichIsA("UIAspectRatioConstraint") ~= nil
	local was = gui.AnchorPoint
	if placedByLayout or sized or was == CENTRE then
		gui:SetAttribute("UIMotionCentred", was == CENTRE)
		return was == CENTRE
	end
	local d = CENTRE - was
	local size = gui.Size
	local shift = shiftOf(size, d)
	gui:SetAttribute("UIMotionCentred", true)
	gui.AnchorPoint = CENTRE
	place(gui, gui.Position + shift)
	local home = gui:GetAttribute("UIMotionHome")
	if typeof(home) == "UDim2" then
		gui:SetAttribute("UIMotionHome", home + shift)
	end
	local conns: { RBXScriptConnection } = {}
	local function restore()
		if gui:GetAttribute("UIMotionCentred") ~= true then
			return
		end
		for _, c in conns do
			c:Disconnect()
		end
		gui:SetAttribute("UIMotionCentred", false)
		local moving = os.clock() <= (movingUntil[gui] or 0)
		-- A Position UIMotion didn't set is the other script's, already in the old anchor's terms;
		-- otherwise only the size changed, so take the shift back off.
		local theirs = not moving and gui.Position ~= placedAt[gui]
		gui.AnchorPoint = was
		if not theirs then
			gui.Position -= shift
		end
		local h = gui:GetAttribute("UIMotionHome")
		if typeof(h) == "UDim2" then
			gui:SetAttribute("UIMotionHome", h - shift)
			if moving then
				-- A press or slide still running was aimed at the centred spot: land it at home.
				task.delay(math.max(0, (movingUntil[gui] or 0) - os.clock()), function()
					if gui.Parent and gui:GetAttribute("UIMotionCentred") == false then
						gui.Position = gui:GetAttribute("UIMotionHome") :: UDim2
					end
				end)
			end
		end
	end
	table.insert(conns, gui:GetPropertyChangedSignal("Size"):Connect(function()
		if gui.Size ~= size then
			restore()
		end
	end))
	table.insert(conns, gui:GetPropertyChangedSignal("AnchorPoint"):Connect(function()
		if gui.AnchorPoint ~= CENTRE then
			-- Another script set its own anchor: hands off (and it places the object itself).
			for _, c in conns do
				c:Disconnect()
			end
			gui:SetAttribute("UIMotionCentred", false)
		end
	end))
	table.insert(conns, gui:GetPropertyChangedSignal("Position"):Connect(function()
		if os.clock() <= (movingUntil[gui] or 0) or gui.Position == placedAt[gui] then
			return
		end
		restore()
	end))
	return true
end

-- Every animated object gets its own UIScale, so scaling never fights a layout's own UIScale,
-- and is centred first so it grows and shrinks in place.
local function scaleOf(gui)
	local s = gui:FindFirstChild("UIMotionScale")
	if not s then
		UIMotion.centre(gui)
		s = Instance.new("UIScale")
		s.Name = "UIMotionScale"
		s.Parent = gui
	end
	return s
end
UIMotion.scaleOf = scaleOf

-- Where the object sits at rest: remembered the first time, so repeated animations never drift.
local function homeOf(gui)
	local home = gui:GetAttribute("UIMotionHome")
	if typeof(home) ~= "UDim2" then
		home = gui.Position
		gui:SetAttribute("UIMotionHome", home)
	end
	return home
end
UIMotion.homeOf = homeOf

local function overlayOf(panel)
	local parent = panel.Parent
	local o = parent and parent:FindFirstChild("Overlay")
	if o and o ~= panel and o:IsA("GuiObject") then
		return o
	end
	return nil
end

local function setFade(gui, amount)
	if gui:IsA("CanvasGroup") then
		gui.GroupTransparency = amount
	end
end

local function fadeTo(gui, time, dir, amount)
	if gui:IsA("CanvasGroup") then
		tween(gui, time, Enum.EasingStyle.Quad, dir, { GroupTransparency = amount })
	end
end

-- Sounds ------------------------------------------------------------------------------------

-- `audioMap` is Data/Audio.luau. Effects play as regions of the uploaded sound sprite; until its
-- assetId is filled in, nothing plays and nothing errors.
function UIMotion.init(audioMap)
	audio = audioMap
end

-- This game: play(name) plays a sound by its Audio.Sfx name, lastPlayed() says when (os.clock)
-- any sound last played, so a button whose own handler made a sound doesn't click as well.
function UIMotion.useSounds(play: (string) -> (), lastPlayed: () -> number)
	soundPlay = play
	soundLast = lastPlayed
end

local function lastPlayed(): number
	return if soundLast then math.max(playedAt, soundLast()) else playedAt
end

function UIMotion.playSfx(name)
	if soundPlay then
		playedAt = os.clock()
		soundPlay(name)
		return
	end
	if not audio or not audio.Sfx or not audio.SfxSprite then
		return
	end
	local fx = audio.Sfx[name]
	local id = audio.SfxSprite.assetId
	if not fx or not fx.sprite or id == nil or id == "" then
		return
	end
	playedAt = os.clock()
	local s = Instance.new("Sound")
	s.SoundId = "rbxassetid://" .. tostring(id)
	s.Volume = (audio.Volume and audio.Volume.sfx) or 0.7
	s.PlaybackRegionsEnabled = true
	s.PlaybackRegion = NumberRange.new(fx.sprite.start, fx.sprite.stop)
	s.Parent = SoundService
	s.Ended:Once(function()
		s:Destroy()
	end)
	s:Play()
	task.delay(fx.sprite.stop - fx.sprite.start + 1, function()
		if s.Parent then
			s:Destroy()
		end
	end)
end

-- Panels ------------------------------------------------------------------------------------

-- Rise in, or slide up as a sheet on phones. A menu opening right after another closed (or
-- while another is up) is just there, so moving between menus never stutters.
function UIMotion.open(panel, opts)
	opts = opts or {}
	-- Its UIScale first: that centres it, which moves where it rests.
	local scale = scaleOf(panel)
	local home = homeOf(panel)
	local overlay = overlayOf(panel)
	local still = opts.still or openCount > 0 or os.clock() - lastClosedAt < UIMotion.Timing.stillWindow
	openCount += 1
	panel:SetAttribute("UIMotionOpen", true)
	panel.Visible = true
	if overlay then
		overlay.Visible = true
	end
	if opts.sound ~= false then
		UIMotion.playSfx("menu-open")
	end
	if still or reducedMotion() then
		place(panel, home)
		scale.Scale = 1
		setFade(panel, 0)
		if overlay then
			overlay.BackgroundTransparency = overlay:GetAttribute("UIMotionDim") or overlay.BackgroundTransparency
		end
		return
	end
	local T = UIMotion.Timing
	if overlay then
		local dim = overlay:GetAttribute("UIMotionDim")
		if typeof(dim) ~= "number" then
			dim = overlay.BackgroundTransparency
			overlay:SetAttribute("UIMotionDim", dim)
		end
		overlay.BackgroundTransparency = 1
		tween(overlay, T.overlayIn, Enum.EasingStyle.Quad, OUT, { BackgroundTransparency = dim })
	end
	if isPhone() then
		-- From just below the bottom of the screen.
		place(panel, UDim2.new(home.X.Scale, home.X.Offset, home.Y.Scale + 1, home.Y.Offset))
		scale.Scale = 1
		setFade(panel, 0)
		tween(panel, T.sheetIn, QUINT_OUT, OUT, { Position = home })
	else
		local P = UIMotion.Panel
		place(panel, home + UDim2.fromOffset(0, P.rise))
		scale.Scale = P.scaleIn
		setFade(panel, 1)
		tween(panel, T.panelIn, QUINT_OUT, OUT, { Position = home })
		tween(scale, T.panelIn, QUINT_OUT, OUT, { Scale = 1 })
		fadeTo(panel, T.panelIn * 0.6, OUT, 0)
	end
end

-- Drop away, then hide. `onDone` runs once it is hidden.
function UIMotion.close(panel, onDone, opts)
	opts = opts or {}
	if panel:GetAttribute("UIMotionOpen") then
		openCount = math.max(0, openCount - 1)
	end
	panel:SetAttribute("UIMotionOpen", false)
	lastClosedAt = os.clock()
	if opts.sound ~= false then
		UIMotion.playSfx("menu-close")
	end
	local home = homeOf(panel)
	local overlay = overlayOf(panel)
	local T = UIMotion.Timing
	local function finish()
		panel.Visible = false
		place(panel, home)
		scaleOf(panel).Scale = 1
		setFade(panel, 0)
		if overlay then
			overlay.Visible = false
		end
		if onDone then
			onDone()
		end
	end
	if reducedMotion() or opts.still then
		finish()
		return
	end
	if overlay then
		tween(overlay, T.overlayOut, Enum.EasingStyle.Quad, IN, { BackgroundTransparency = 1 })
	end
	local t
	if isPhone() then
		t = tween(panel, T.sheetOut, Enum.EasingStyle.Quad, IN, { Position = UDim2.new(home.X.Scale, home.X.Offset, home.Y.Scale + 1, home.Y.Offset) })
	else
		local P = UIMotion.Panel
		t = tween(panel, T.panelOut, Enum.EasingStyle.Quad, IN, { Position = home + UDim2.fromOffset(0, P.drop) })
		tween(scaleOf(panel), T.panelOut, Enum.EasingStyle.Quad, IN, { Scale = P.scaleOut })
		fadeTo(panel, T.panelOut, IN, 1)
	end
	t.Completed:Once(finish)
end

-- One menu taking another's place (store.ts swapPanel): no slide, just the tab tick.
function UIMotion.swap(from, to)
	if from then
		UIMotion.close(from, nil, { sound = false, still = true })
	end
	UIMotion.playSfx("tab")
	UIMotion.open(to, { sound = false, still = true })
end

-- Buttons -----------------------------------------------------------------------------------

-- Buttons held down now, and how each springs back: let go anywhere and they all come up.
local pressedNow: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local pressedRelease: { [Instance]: () -> () } = setmetatable({}, { __mode = "k" }) :: any
UserInputService.InputEnded:Connect(function(input: InputObject)
	local t = input.UserInputType
	if t ~= Enum.UserInputType.Touch and t ~= Enum.UserInputType.MouseButton1 then
		return
	end
	for b in pressedNow do
		local f = pressedRelease[b]
		if f then
			-- After the button's own MouseButton1Up (which fires first when let go over it).
			task.defer(function()
				if pressedNow[b] then
					f()
				end
			end)
		end
	end
end)

-- Whether a finger or the mouse is holding this button down now (client/TapCue waits for it).
function UIMotion.held(button: Instance): boolean
	return pressedNow[button] == true
end

-- A soft light (or shade) over a button's own shape, for the hover and press below: a see-through frame that only ever fades, so it has no edges to step. nil where one can't
-- go: a button with no body of its own, or whose insides a layout or padding places.
function UIMotion.light(gui: GuiObject, name: string, color: Color3): Frame?
	if gui.BackgroundTransparency >= 0.95 then
		-- A see-through button round a card that fills it: light the card.
		local card: GuiObject? = nil
		for _, c in gui:GetChildren() do
			if c:IsA("Frame") and c.Size == UDim2.fromScale(1, 1) and c.BackgroundTransparency < 0.5 then
				card = c
				break
			end
		end
		return if card then UIMotion.light(card, name, color) else nil
	end
	local f = gui:FindFirstChild(name)
	if f then
		return f :: Frame
	end
	if gui.AutomaticSize ~= Enum.AutomaticSize.None or gui:FindFirstChildWhichIsA("UIGridStyleLayout") or gui:FindFirstChildOfClass("UIPadding") then
		return nil
	end
	local l = Instance.new("Frame")
	l.Name = name
	l.Size = UDim2.fromScale(1, 1)
	l.BackgroundColor3 = color
	l.BackgroundTransparency = 1
	l.BorderSizePixel = 0
	l.Active = false
	l.ZIndex = 5
	local r = gui:FindFirstChildOfClass("UICorner")
	if r then
		r:Clone().Parent = l
	end
	l.Parent = gui
	return l
end

-- White light on a coloured button; on a white or pale one it wouldn't show, so a soft blue.
local function glowOf(gui: GuiObject): Color3
	local grad = gui:FindFirstChildOfClass("UIGradient")
	local c = if grad then grad.Color.Keypoints[1].Value else gui.BackgroundColor3
	return if math.min(c.R, c.G, c.B) > 0.8 then PALE else WHITE
end

-- Pushed down while held, comes back up on release, lights up under a mouse, and taps.
-- `sfxName` overrides the tap sound; a button whose own handler plays a sound within a
-- moment of the press stays with that one (sound.ts: "no press feels dead").
--
-- Never by size (Kegan, 2026-12-28: "Button animations should [be] buttery smooth 60 fps").
-- Measured in Studio: Roblox draws a button's body at whole pixels only, and rounds its words'
-- size DOWN to a whole number, so growing 3px or shrinking to 96% moved in jumps and dropped the
-- words a size at once. The hover is a light that fades in, the press a straight slide with a
-- shade that fades in: body and words move together and nothing changes size.
function UIMotion.bindButton(button, sfxName)
	if not button:IsA("GuiButton") or button:GetAttribute("UIMotionBound") then
		return
	end
	button:SetAttribute("UIMotionBound", true)
	local B, T = UIMotion.Button, UIMotion.Timing
	-- A raised face on its own base (Ui.shadowed: a "Face" sitting `drop` px up inside the frame
	-- that's its shadow) presses straight down onto the base, the chunky 3D key press.
	local base = button.Parent
	local raised = button.Name == "Face"
		and base ~= nil
		and base:IsA("GuiObject")
		and button.Position.Y.Scale == 0
		and button.Position.Y.Offset < 0
		and button.Size == UDim2.fromScale(1, 1)
	local hovering = false
	local pressedAt = 0
	local squeezed = false
	local function fade(name: string, color: Color3, time: number, to: number)
		-- (Nothing to fade out: don't make one just for that.)
		local l = if to >= 1 then button:FindFirstChild(name, true) else UIMotion.light(button, name, color)
		if l then
			l.BackgroundColor3 = color
			tween(l, time, Enum.EasingStyle.Quad, OUT, { BackgroundTransparency = to })
		end
	end
	-- Never a page or backdrop: anything covering most of its screen stays still.
	local function huge(): boolean
		local screen = button:FindFirstAncestorWhichIsA("LayerCollector")
		if not screen then
			return false
		end
		local a, b = button.AbsoluteSize, (screen :: any).AbsoluteSize
		return b.X > 0 and b.Y > 0 and a.X >= b.X * 0.6 and a.Y >= b.Y * 0.6
	end
	button.MouseButton1Down:Connect(function()
		if not button.Active or reducedMotion() or huge() then
			return
		end
		local home = homeOf(button)
		pressedNow[button] = true
		pressedAt = os.clock()
		fade("PressShade", Color3.new(0, 0, 0), T.press, B.shade)
		-- Its layout keeps it where it is and there's nothing to shade: a small squeeze, so it isn't dead.
		if not raised and base and (base :: Instance):FindFirstChildWhichIsA("UIGridStyleLayout") and not button:FindFirstChild("PressShade", true) then
			squeezed = true
			tween(scaleOf(button), T.press, Enum.EasingStyle.Quad, OUT, { Scale = B.squeeze })
		end
		local down = if raised then UDim2.new(home.X.Scale, home.X.Offset, 0, 0) else home + UDim2.fromOffset(0, B.pressDown)
		tween(button, T.press, Enum.EasingStyle.Quad, OUT, { Position = down })
	end)
	local function release()
		if not pressedNow[button] then
			return
		end
		pressedNow[button] = nil
		-- A quick tap still goes all the way down before it comes back up.
		local mine = pressedAt
		task.delay(math.max(0, T.press - (os.clock() - mine)), function()
			if pressedAt ~= mine or pressedNow[button] or not button.Parent then
				return
			end
			tween(button, T.release, Enum.EasingStyle.Quad, OUT, { Position = homeOf(button) })
			fade("PressShade", Color3.new(0, 0, 0), T.release, 1)
			if squeezed then
				squeezed = false
				tween(scaleOf(button), T.release, Enum.EasingStyle.Quad, OUT, { Scale = 1 })
			end
		end)
	end
	button.MouseButton1Up:Connect(release)
	-- A finger (or the mouse) let go somewhere off the button: MouseButton1Up only fires over it,
	-- and touch screens don't always send MouseLeave, so the key stayed pushed in.
	local function leave()
		if hovering then
			hovering = false
			fade("HoverLight", glowOf(button), T.hover, 1)
		end
		release()
	end
	pressedRelease[button] = leave
	button.Destroying:Connect(function()
		pressedRelease[button] = nil
	end)
	button.MouseLeave:Connect(leave)
	button.MouseEnter:Connect(function()
		if UserInputService.TouchEnabled and not UserInputService.MouseEnabled then
			return
		end
		if not hovering and not huge() then
			hovering = true
			local glow = glowOf(button)
			fade("HoverLight", glow, T.hover, if glow == WHITE then B.light else B.paleLight)
		end
	end)
	button.Activated:Connect(function()
		local at = os.clock()
		-- Read now: the tap may close the menu the button is on.
		local name = sfxName or button:GetAttribute("Sfx") or "click"
		task.delay(0.04, function()
			if lastPlayed() < at - 0.25 then
				UIMotion.playSfx(name)
			end
		end)
	end)
end

-- Every button under `root`, and every one added later. A button can name its own tap sound
-- with a string attribute "Sfx" (an Audio.Sfx name such as "buy" or "equip"), or opt out of
-- motion with the attribute "NoMotion" = true.
function UIMotion.bindAll(root)
	local function try(d)
		if d:IsA("GuiButton") and not d:GetAttribute("NoMotion") then
			UIMotion.bindButton(d)
		end
	end
	for _, d in root:GetDescendants() do
		try(d)
	end
	return root.DescendantAdded:Connect(try)
end

-- Little moments --------------------------------------------------------------------------

-- A reward, badge or unlock popping in: from nothing, overshoot, settle (unlockPop).
function UIMotion.pop(gui, sfxName)
	local s = scaleOf(gui)
	gui.Visible = true
	if sfxName then
		UIMotion.playSfx(sfxName)
	end
	if reducedMotion() then
		s.Scale = 1
		return
	end
	s.Scale = 0
	tween(s, UIMotion.Timing.pop, Enum.EasingStyle.Back, OUT, { Scale = 1 })
end

-- A number that just changed (coins, gems, fuel): it lights up and settles back to its own colour.
-- (It used to swell to 135%: Roblox draws words at whole sizes only, so it shrank back in steps.)
-- Anything else hops up and back.
local LIT, LIT_PALE = Color3.new(1, 1, 1), Color3.fromHex("#ffd54f")
local litAt: { [any]: number } = {}
function UIMotion.bump(gui)
	if reducedMotion() then
		return
	end
	local time = UIMotion.Timing.bump
	if gui:IsA("TextLabel") or gui:IsA("TextButton") then
		local face = gui:FindFirstChild("Face")
		local words = if face and face:IsA("TextLabel") then face else gui
		local own = words:GetAttribute("UIMotionLit")
		if typeof(own) ~= "Color3" then
			own = words.TextColor3
			words:SetAttribute("UIMotionLit", own)
		end
		words.TextColor3 = if math.min(own.R, own.G, own.B) > 0.8 then LIT_PALE else LIT
		local t = os.clock()
		litAt[words] = t
		tween(words, time, Enum.EasingStyle.Sine, OUT, { TextColor3 = own })
		-- (Lit again before it settled: its own colour is still the one remembered.)
		task.delay(time + 0.05, function()
			if litAt[words] == t then
				litAt[words] = nil
				words:SetAttribute("UIMotionLit", nil)
			end
		end)
		return
	end
	local parent = gui.Parent
	if not parent or parent:FindFirstChildWhichIsA("UIGridStyleLayout") then
		return
	end
	local home = homeOf(gui)
	task.spawn(function()
		tween(gui, time * 0.35, Enum.EasingStyle.Sine, OUT, { Position = home - UDim2.fromOffset(0, 6) }).Completed:Wait()
		tween(gui, time * 0.45, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, { Position = home })
	end)
end

-- "Can't do that": a short side-to-side shake with the error sound (pitShake).
function UIMotion.shake(gui)
	UIMotion.playSfx("error")
	if reducedMotion() then
		return
	end
	local home = homeOf(gui)
	local step = UIMotion.Timing.shake / 4
	task.spawn(function()
		for _, dx in { -5, 5, -3, 0 } do
			local t = tween(gui, step, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, { Position = home + UDim2.fromOffset(dx, 0) })
			t.Completed:Wait()
		end
		place(gui, home)
	end)
end

return UIMotion
