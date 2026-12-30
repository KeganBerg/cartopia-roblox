--!strict
-- The big title as you arrive somewhere new (shared/Places): drive into Velora City and
-- "VELORA CITY" rises in the middle of the screen over a soft dark glow, its picture above and
-- one line under it, then drifts away after a few seconds. The way open-world games name a place.
--
-- A secret's own code calls PlaceBanner.show(title, sub, icon, true) as someone first gets in
-- (client/Sewer, the ice cave): the same banner in gold, under a "SECRET FOUND!" line.
--
-- Not while racing (a race's own cards own the screen), on the plot picker, from the town view,
-- or underground (Places.underground: the sewer, Catacombs, caves, tunnels).
-- The same place again within a minute (driving along its edge) stays quiet. Never over a pop-up,
-- a menu or a question box: it waits for them to close.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Ui = require(script.Parent.Ui)
local HeadTitles = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("HeadTitles")) :: any
local NOWHERE = 0.1 -- a head title's MaxDistance that shows it to nobody (0 would be everybody)
local Prefs = require(script.Parent.Prefs) :: any
local RaceLock = require(script.Parent.RaceLock) :: any
local Sfx = require(script.Parent.Sounds.Sfx) :: any

local PlaceBanner = {}

local player = Players.LocalPlayer
PlaceBanner.Y = 0.34 -- the banner's middle, down the screen (clear of the HUD's top column)
PlaceBanner.PHONE_Y = 0.44 -- ... on a phone, where that column takes more of the height
PlaceBanner.LOW = 0.6 -- ... and while the Raceway's cards are up there
PlaceBanner.HOLD = 3.2 -- seconds on screen before it drifts away
PlaceBanner.AGAIN = 60 -- seconds before the same place gets its banner again
PlaceBanner.LEAVE = 40 -- studs past a place's edge before you've left it

local gui: ScreenGui? = nil
local current: Frame? = nil
local serial = 0

local function screen(): ScreenGui
	if gui and gui.Parent then
		return gui
	end
	local g = Instance.new("ScreenGui")
	g.Name = "PlaceBanner"
	g.ResetOnSpawn = false
	g.IgnoreGuiInset = true
	g.DisplayOrder = 40 -- over the HUD, under pop-ups and the warp swirl
	g.Parent = player:WaitForChild("PlayerGui")
	gui = g
	return g
end

-- The top-centre cards that own that spot while they're up (client/RacewayHud, HubEvents' Grand
-- Prix hint): the banner goes lower then, under them.
local BUSY = { RacewayLap = true, RacewayGo = true, RaceHint = true, RacewayFlash = true }
local function topBusy(): boolean
	local pg = player:FindFirstChild("PlayerGui")
	local hud = pg and pg:FindFirstChild("Cartopia")
	if not hud then
		return false
	end
	for _, d in hud:GetDescendants() do
		if BUSY[d.Name] and d:IsA("GuiObject") and d.Visible then
			return true
		end
	end
	return false
end

local function small(): boolean
	local cam = workspace.CurrentCamera
	return cam ~= nil and cam.ViewportSize.Y < 520
end

-- Waiting its turn (Kegan 2026-12-21: the "SECRET FOUND!" title sat over the "Back to the
-- checkpoint" card; his pick: the checkpoint first, the title after). While PlaceBanner.yieldFor
-- holds the screen, a banner asked for waits (the newest one), then shows; one already up is taken
-- down and comes back after.
local waitUntil = 0
local pending: { any }? = nil
local shown: { any }? = nil -- what's up now: its arguments
local display: (string, string?, string?, boolean?, (() -> boolean)?) -> ()
-- Whether a toast (the checkpoint card) is still up in the HUD's top-centre list.
local function toastUp(): boolean
	local pg = player:FindFirstChild("PlayerGui")
	local hud = pg and pg:FindFirstChild("Cartopia")
	local root = hud and hud:FindFirstChild("Root")
	local list = root and root:FindFirstChild("Toasts")
	if not list then
		return false
	end
	for _, c in list:GetChildren() do
		if c:IsA("GuiObject") and c.Visible then
			return true
		end
	end
	return false
end
-- Whether a question box (client/Confirm, e.g. EXIT's "Leave the parkour?") is open: a title
-- never draws over one (Studio test 2026-12-21: FINANCIAL DISTRICT over its buttons).
local function askOpen(): boolean
	local pg = player:FindFirstChild("PlayerGui")
	if not pg then
		return false
	end
	for _, g in pg:GetChildren() do
		if g:IsA("ScreenGui") and g.Enabled then
			local c = g:FindFirstChild("Confirm", true)
			if c and c:IsA("GuiObject") and c.Visible then
				return true
			end
		end
	end
	return false
end
-- Whether a pop-up or menu covers the screen: the Flashing lights warning, a pop-up from the queue
-- (Daily Spin, a rank card, a prize: client/Popups/Kit), or a menu (Ui.panel's "Panel"). A title
-- never draws over one (Studio test 2026-12-24: TRACK LAB over the Flashing lights warning); it
-- waits for it to close.
local MODALS = { FlashWarning = true, Popup = true, Panel = true }
local function modalUp(): boolean
	local pg = player:FindFirstChild("PlayerGui")
	local hud = pg and pg:FindFirstChild("Cartopia")
	local root = hud and hud:FindFirstChild("Root")
	if not root or not (hud :: ScreenGui).Enabled then
		return false
	end
	for _, c in root:GetChildren() do
		if MODALS[c.Name] and c:IsA("GuiObject") and c.Visible then
			return true
		end
	end
	return false
end
-- Whether a notice holds the main screen's one spot (client/Notices: a quest banner, the storm
-- warning, a toast): titles take their turn after it, one thing at a time (Kegan, 2026-12-26).
local function noticeUp(): boolean
	local ok, up = pcall(function()
		return (require(script.Parent.Notices) :: any).onScreen()
	end)
	return ok and up == true
end
local function blocked(): boolean
	return askOpen() or modalUp() or noticeUp()
end
PlaceBanner.CARD_WAIT = 8 -- the longest a waiting title waits for the card to go, past waitUntil
PlaceBanner.ASK_WAIT = 30 -- ... and for a question box to close (then it's old news: dropped)
PlaceBanner.MODAL_WAIT = 90 -- ... and for pop-ups (the launch ones can follow each other)
PlaceBanner.REDO = 1.5 -- a title covered by a pop-up this soon comes back after it
local flushing = false
local function flush()
	if flushing then
		return
	end
	flushing = true
	-- After waitUntil, and once the card has gone (each area keeps its own a different time), and
	-- no question box is open.
	local t0 = os.clock()
	while pending and (os.clock() < waitUntil or (toastUp() and os.clock() < waitUntil + PlaceBanner.CARD_WAIT) or blocked()) do
		local limit = if modalUp() then PlaceBanner.MODAL_WAIT else PlaceBanner.ASK_WAIT
		if os.clock() - t0 > limit then
			pending = nil
			break
		end
		task.wait(0.2)
	end
	flushing = false
	if pending then
		local a = pending :: { any }
		pending = nil
		if a[5] and not a[5]() then
			return
		end
		display(a[1], a[2], a[3], a[4], a[5])
	end
end
-- exact: wait exactly this long from now (the checkpoint move is done), not the longer of the two.
function PlaceBanner.yieldFor(seconds: number, exact: boolean?)
	waitUntil = if exact then os.clock() + seconds else math.max(waitUntil, os.clock() + seconds)
	if current then
		serial += 1
		current:Destroy()
		current = nil
		if shown and not pending then
			pending = shown
		end
	end
	shown = nil
	task.spawn(flush)
end

-- Takes a banner off the screen, and any waiting: a race starts (client/SkiRuns).
function PlaceBanner.drop()
	pending, shown = nil, nil
	if current then
		serial += 1
		current:Destroy()
		current = nil
	end
end

-- "SECRET FOUND!" once per secret a session (Kegan 2026-12-21: "if they die before reaching the
-- secret why would it play?"). A secret's code asks again each time you walk back into it (the
-- Skyframe site, the Bunker, the Museum, a Catacombs level), so a fall and the checkpoint move
-- could bring the title up again: only the first time counts. (An interrupted one still comes back
-- after the checkpoint card: you did find it.)
local secretSeen: { [string]: boolean } = {}

-- Shows the banner now (replacing one already up), or after a yieldFor.
-- still: is it still news, asked once it's waited its turn (a pop-up was up)?
function PlaceBanner.show(title: string, sub: string?, icon: string?, secret: boolean?, still: (() -> boolean)?)
	if secret then
		if secretSeen[title] then
			return
		end
		secretSeen[title] = true
	end
	display(title, sub, icon, secret, still)
end
-- Where the banner's middle goes, down the screen: its usual height, or lower when the top-centre
-- cards (RacewayHud's stack, its StackBottom) reach down to it, so its words start under them.
local function middle(usual: number, wordsH: number): number
	local pg = player:FindFirstChild("PlayerGui")
	local hud = pg and pg:FindFirstChild("Cartopia")
	local root = hud and hud:FindFirstChild("Root") :: GuiObject?
	local bottom = root and root:GetAttribute("StackBottom")
	local cam = workspace.CurrentCamera
	if not root or type(bottom) ~= "number" or not cam then
		return usual
	end
	local scale = root:FindFirstChildOfClass("UIScale")
	local H = cam.ViewportSize.Y
	-- (Both guis measure from the same corner of the screen: the banner's covers the top bar too.)
	local top = root.AbsolutePosition.Y - screen().AbsolutePosition.Y + bottom * (if scale then scale.Scale else 1)
	return math.clamp((top + wordsH / 2) / H, usual, math.max(usual, 1 - (wordsH / 2 + 8) / H))
end

-- The player's own titles over their head, out of the way while the banner's up (it came up right
-- across "TIME TRAVELER", Studio test 2026-12-27); on their screen only, and back when it goes.
local function headTitles(from: (number) -> boolean, to: number)
	local head = player.Character and player.Character:FindFirstChild("Head")
	for _, g in if head then head:GetChildren() else {} do
		if g:IsA("BillboardGui") and (table.find(HeadTitles.ORDER, g.Name) or g.Name == HeadTitles.TOP) and from(g.MaxDistance) then
			g.MaxDistance = to
		end
	end
end
local function clearHead(holder: Instance)
	headTitles(function()
		return true
	end, NOWHERE)
	holder.Destroying:Once(function()
		-- (Unless another banner's taken its place: that one puts them back.)
		-- (Nor while they're put aside to read something: shared/HeadTitles.)
		local character = player.Character
		if (current == nil or current == holder) and not (character and character:GetAttribute(HeadTitles.ASIDE)) then
			headTitles(function(d)
				return math.abs(d - NOWHERE) < 0.01
			end, HeadTitles.MAX_DISTANCE)
		end
	end)
end

function display(title: string, sub: string?, icon: string?, secret: boolean?, still: (() -> boolean)?)
	if os.clock() < waitUntil or blocked() then
		pending = { title, sub, icon, secret, still } :: { any }
		task.spawn(flush)
		return
	end
	-- (A street's title that waited its turn while you went down into a secret place: old news.)
	if not secret and player:GetAttribute("ExploringStation") == true then
		return
	end
	shown = { title, sub, icon, secret, still } :: { any }
	serial += 1
	local mine = serial
	if current then
		current:Destroy()
		current = nil
	end
	local phone = small()
	local titleSize = if phone then 46 else 68
	local subSize = if phone then 18 else 24
	local iconSize = if phone then 38 else 54
	local kickSize = if phone then 16 else 20
	local gold = secret == true
	local wordsH = titleSize + 8 + (if icon and icon ~= "" then iconSize + 6 else 0) + (if sub and sub ~= "" then subSize + 10 else 0) + (if gold then kickSize + 8 else 0)
	local usual = if topBusy() then PlaceBanner.LOW elseif phone then PlaceBanner.PHONE_Y else PlaceBanner.Y
	local Y = middle(usual, wordsH)
	local holder = Ui.new("Frame", {
		Name = "Arrival",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, Y),
		Size = UDim2.new(1, 0, 0, titleSize + subSize + iconSize + (if gold then kickSize + 6 else 0) + 40),
		BackgroundTransparency = 1,
		Parent = screen(),
	})
	current = holder
	clearHead(holder)
	-- A soft dark glow behind the words, smooth both ways (Kegan, 2026-12-14: "Make grey smoother
	-- and less blocky"; no hard lines): 3-pixel strips from top to bottom, each fading out to its
	-- ends, darkest in the middle row and easing to nothing at the top and bottom, a touch narrower
	-- there so the glow is an oval. Strips sit edge to edge on whole pixels (no seams), and each
	-- one's darkness differs from its neighbour's by too little to see, so there are no bands.
	local vw = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize.X or 1280
	local glows: { Frame } = {}
	local weights: { number } = {}
	local DARK = 0.5 -- the middle's darkness (0 = none, 1 = solid)
	local STRIP = 3
	local glowH = math.floor(holder.Size.Y.Offset * 1.3 / STRIP + 0.5) * STRIP
	local strips = glowH // STRIP
	local wide = math.min(980, vw * 0.95)
	local fadeEnds = {}
	for k = 0, 19 do
		local x = k / 19
		-- Transparency along a strip: clear through the middle, easing (smoothstep) to nothing at
		-- both ends; 20 points (Roblox's most) so the straight runs between them don't show.
		local d = math.clamp((math.abs(x - 0.5) * 2 - 0.12) / 0.88, 0, 1)
		local e = d * d * (3 - 2 * d)
		table.insert(fadeEnds, NumberSequenceKeypoint.new(x, e))
	end
	local fade = NumberSequence.new(fadeEnds)
	for k = 0, strips - 1 do
		local t = ((k + 0.5) / strips) * 2 - 1 -- -1 at the top, 1 at the bottom
		local w = (1 - t * t)
		local weight = w ^ 1.5 -- eases to nothing at the top and bottom
		local strip = Ui.new("Frame", {
			Name = "Glow",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0.5, -glowH / 2 + k * STRIP),
			Size = UDim2.fromOffset(math.floor(wide * (0.62 + 0.38 * math.sqrt(w)) + 0.5), STRIP),
			BackgroundColor3 = Color3.fromHex("#0b1a33"),
			BackgroundTransparency = 1 - DARK * weight,
			BorderSizePixel = 0,
			Parent = holder,
		})
		Ui.new("UIGradient", { Transparency = fade, Parent = strip })
		strip:SetAttribute("Full", 1 - DARK * weight) -- (its look once faded in: previews)
		table.insert(glows, strip)
		table.insert(weights, weight)
	end
	local list = Ui.new("Frame", { Name = "Words", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = holder })
	Ui.new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 2), Parent = list })
	local faded: { TextLabel } = {}
	if icon and icon ~= "" then
		table.insert(faded, Ui.text({ Name = "Icon", Text = icon, TextSize = iconSize, LayoutOrder = 1, Size = UDim2.new(1, 0, 0, iconSize + 4), Parent = list }))
	end
	if gold then
		table.insert(faded, Ui.text({ Name = "Kicker", Text = "SECRET FOUND!", TextSize = kickSize, TextColor3 = Color3.fromHex("#ffe082"), Stroke = 2, StrokeColor = Color3.fromHex("#3a2300"), LayoutOrder = 2, Size = UDim2.new(1, 0, 0, kickSize + 6), Parent = list }))
	end
	local titleLabel = Ui.text({
		Name = "Title",
		Text = string.upper(title),
		TextSize = titleSize,
		TextColor3 = if gold then Color3.fromHex("#ffd54f") else Ui.WHITE,
		Stroke = if phone then 3 else 4,
		StrokeColor = if gold then Color3.fromHex("#3a2300") else Ui.LINE,
		LayoutOrder = 3,
		Size = UDim2.new(1, -24, 0, titleSize + 6),
		Parent = list,
	})
	if gold then
		Ui.new("UIGradient", { Rotation = 90, Color = Ui.seq("#ffe97a", "#ffb300"), Parent = titleLabel })
	end
	table.insert(faded, titleLabel)
	if sub and sub ~= "" then
		table.insert(faded, Ui.text({ Name = "Sub", Text = sub, Body = true, Weight = "heavy", TextSize = subSize, TextColor3 = Ui.WHITE, Stroke = 2, StrokeColor = Ui.LINE, LayoutOrder = 4, TextWrapped = true, Size = UDim2.new(1, -40, 0, subSize + 8), Parent = list }))
	end
	pcall(if gold then Sfx.key else Sfx.unlock)

	-- In: a rise and a fade; out: drift up and fade. Reduce Motion: fades only.
	local calm = Prefs.reduceMotion and Prefs.reduceMotion() == true
	local labels: { any } = {}
	for _, l in faded do
		table.insert(labels, l)
		for _, s in l:GetDescendants() do
			if s:IsA("TextLabel") or s:IsA("UIStroke") then
				table.insert(labels, s)
			end
		end
	end
	local function alpha(a: number)
		for _, l in labels do
			if l:IsA("TextLabel") then
				l.TextTransparency = a
			elseif l:IsA("UIStroke") then
				l.Transparency = a
			end
		end
		for k, g in glows do
			g.BackgroundTransparency = 1 - DARK * weights[k] * (1 - a)
		end
	end
	alpha(1)
	local fromY = Y + (if calm then 0 else 0.03)
	holder.Position = UDim2.fromScale(0.5, fromY)
	local inInfo = TweenInfo.new(0.55, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
	TweenService:Create(holder, inInfo, { Position = UDim2.fromScale(0.5, Y) }):Play()
	task.spawn(function()
		local t0 = os.clock()
		while holder.Parent and os.clock() - t0 < 0.45 do
			local f = (os.clock() - t0) / 0.45
			alpha(1 - (1 - (1 - f) ^ 3))
			task.wait()
		end
		if holder.Parent then
			alpha(0)
		end
		-- On screen for HOLD seconds; a pop-up or menu opening over it takes it down (it comes back
		-- once that closes if it had only just come up).
		local held = os.clock()
		while holder.Parent and mine == serial and os.clock() - held < PlaceBanner.HOLD do
			if blocked() then
				holder:Destroy()
				if current == holder then
					current = nil
					shown = nil
				end
				if os.clock() - t0 < PlaceBanner.REDO + 0.45 and not pending then
					pending = { title, sub, icon, secret, still } :: { any }
					task.spawn(flush)
				end
				return
			end
			-- (A quest's card coming up over it meanwhile: it makes room.)
			local y = middle(usual, wordsH)
			if y > Y + 0.005 then
				Y = y
				-- (At once: easing down, it lay under the card for a moment.)
				TweenService:Create(holder, TweenInfo.new(0.05, Enum.EasingStyle.Linear), { Position = UDim2.fromScale(0.5, Y) }):Play()
			end
			task.wait()
		end
		if mine ~= serial or not holder.Parent then
			return
		end
		if not calm then
			TweenService:Create(holder, TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.In), { Position = UDim2.fromScale(0.5, Y - 0.03) }):Play()
		end
		local t1 = os.clock()
		while holder.Parent and os.clock() - t1 < 0.7 do
			local f = (os.clock() - t1) / 0.7
			alpha(f * f)
			task.wait()
		end
		holder:Destroy()
		if current == holder then
			current = nil
			shown = nil
		end
	end)
end

function PlaceBanner.start()
	local Places = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Places")) :: any
	local TownCamera = require(script.Parent.TownCamera) :: any
	local here: string? = nil -- the place they're in now
	local shownAt: { [string]: number } = {}
	task.spawn(function()
		local outer: { [string]: string } = {}
		while true do
			task.wait(0.3)
			local ok, err = pcall(function()
				local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if not root or player:GetAttribute("NeedsPlot") == true or not TownCamera.isWalking() then
					return
				end
				local pos = root.Position
				-- Only above ground: under the city (the sewer, the Catacombs, any cave or tunnel)
				-- no city name comes up, whatever border is crossed overhead.
				if Places.underground(pos.X, pos.Y, pos.Z) then
					return
				end
				-- Still in the place they were in (a looser edge)?
				if here and Places.inside(here, pos.X, pos.Z, PlaceBanner.LEAVE) then
					-- A place inside it (the Raceway in Velora) still gets its banner.
					local inner = Places.at(pos.X, pos.Z)
					if not inner or inner.id == here then
						return
					end
				end
				local p = Places.at(pos.X, pos.Z)
				local was = here
				here = if p then p.id else nil
				if not p then
					return
				end
				-- (Into a place inside the one you're in, like Sal's Cabs in Velora: back out of
				-- it is still the same city, no banner for that again.)
				if was and outer[was] == p.id then
					outer[was] = nil
					return
				end
				if was and was ~= p.id and Places.inside(was, pos.X, pos.Z, PlaceBanner.LEAVE) then
					outer[p.id] = was
				end
				local t = os.clock()
				if shownAt[p.id] and t - shownAt[p.id] < PlaceBanner.AGAIN then
					return
				end
				if RaceLock.active() then
					return
				end
				shownAt[p.id] = t
				PlaceBanner.show(p.name, p.sub, p.icon, false)
			end)
			if not ok then
				warn("PlaceBanner:", err)
			end
		end
	end)
end

return PlaceBanner
