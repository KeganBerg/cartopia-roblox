--!strict
-- The Cartopia Raceway and the Hub Circuit on the HUD (server/Raceway, server/HubCircuit):
--   - free laps: once you cross the line driving, a lap timer at the top (the same card as a
--     time trial's), your best lap under it; each lap done flashes its time big, green for a new
--     best, with confetti, and where it puts you on the Best Lap board;
--   - the Raceway Grand Prix's GO card: while it's on and you're not at the raceway, a banner
--     at the top says so, with a big GO button that puts your car on a free grid slot (and an X
--     to put it away till the next one);
--   - a word on arriving (the grid or the pit lane), so you know what to do next.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local R = require(Shared:WaitForChild("Raceway")) :: any
local Ev = require(Shared:WaitForChild("HubEvents")) :: any
local TrialRoutes = require(Shared:WaitForChild("TrialRoutes")) :: any
local Ui = require(script.Parent.Ui)
local Motion = require(script.Parent.Motion)
local Sfx = require(script.Parent.Sounds.Sfx) :: any
local Juice = require(script.Parent.Juice)
local Trials = require(script.Parent.Trials) :: any
local Exploring = require(script.Parent.Exploring)
local RaceLock = require(script.Parent.RaceLock)
local Notices = require(script.Parent.Notices) :: any

local RacewayHud = {}

local player = Players.LocalPlayer
local lapAt: number? = nil
local best: number? = nil
local card: Frame? = nil
local timeLabel: TextLabel? = nil
local bestLabel: TextLabel? = nil
local goCard: Frame? = nil
local dismissed: number? = nil -- the Grand Prix (its start) whose GO card was put away
local remote: RemoteEvent? = nil -- the track whose lap is running (its LEAVE RACE goes there)
-- Each track's free laps come over its own remote, the same events (server/Raceway, server/HubCircuit).
local TRACKS: { { remote: string, lap: string, name: string, best: number? } } = {
	{ remote = "Raceway", lap = "🏁 RACEWAY LAP", name = "the Cartopia Raceway" },
	{ remote = "HubCircuit", lap = "🏁 HUB CIRCUIT LAP", name = "the Hub Circuit" },
}
local track = TRACKS[1]

local function root(): Instance?
	local pg = player:FindFirstChild("PlayerGui")
	local hud = pg and pg:FindFirstChild("Cartopia")
	return hud and hud:FindFirstChild("Root")
end

local function safe(fn: () -> ())
	local ok, err = pcall(fn)
	if not ok then
		warn("RacewayHud:", err)
	end
end

local function toast(text: string)
	local r = root()
	local list = r and r:FindFirstChild("Toasts")
	if not list then
		return
	end
	local t = Ui.toast(list, text, math.floor(os.clock() * 10) % 100000)
	task.delay(5, function()
		Motion.out(t)
	end)
end

-- ---------- The top-centre stack ----------
-- Under the HUD's centre column (level pill, goal tracker), top to bottom: a Side Quest's banner or
-- tracker (client/SideQuests; never in a race), the lap card, then the Grand Prix banner
-- (client/HubEvents' RaceHint) or the GO card, then a lap's flash. Each one starts GAP below the one
-- above, so none ever covers another, on a phone or a laptop. The HUD's toasts start under the
-- stack (Root's StackBottom attribute, client/Hud).

local GAP = 14
local EDGE = 10 -- what you see: the gap from the screen's top to the first card, and between cards
local TOAST_RISE = 5.5 -- a toast's face and outline over its frame (Ui.toast: drop 3, outline 2.5)
local FLASH_Y = 240 -- the flash's spot when no banner is up
local flashHolder: Frame? = nil

-- Where the HUD's centre column (town name, MY CARS, goal tracker; client/Hud's Center) ends
-- just now: the stack starts GAP under it, so a card sits right under the last pill shown and
-- moves up when that pill goes (Kegan, 2026-12-14: the Grand Prix banner sat too low under
-- "Paint a car"). Watches the column so the stack follows it.
local watched: Instance? = nil
local function centreBottom(r: Instance): number
	local c = r:FindFirstChild("Center")
	if not (c and c:IsA("GuiObject")) then
		return 110
	end
	if watched ~= c then
		watched = c
		local function watch(k: Instance)
			if k:IsA("GuiObject") then
				k:GetPropertyChangedSignal("Visible"):Connect(function()
					RacewayHud.layout()
				end)
			end
		end
		for _, k in c:GetChildren() do
			watch(k)
		end
		c.ChildAdded:Connect(watch)
		-- (The whole column put away or back: a card laid out without it stayed up on its spot when
		-- it came back, over the goal: 2026-12-26.)
		c:GetPropertyChangedSignal("Visible"):Connect(function()
			RacewayHud.layout()
		end)
		-- (client/Hud moves the column to keep its first block on the top line.)
		c:GetPropertyChangedSignal("Position"):Connect(function()
			RacewayHud.layout()
		end)
	end
	-- (One an open menu holds away comes back as it closes: its room is kept.)
	if not c.Visible and c:GetAttribute("MenuHidden") ~= true then
		return 0, true
	end
	local pad = 0
	local list = c:FindFirstChildOfClass("UIListLayout")
	if list then
		pad = list.Padding.Offset
	end
	local h, n = 0, 0
	local last: GuiObject? = nil
	for _, k in c:GetChildren() do
		if k:IsA("GuiObject") and k.Visible then
			h += k.Size.Y.Offset
			n += 1
			if not last or k.LayoutOrder >= last.LayoutOrder then
				last = k
			end
		end
	end
	-- (What you see ends below the last block's frame by its outline: Ui.edges.)
	local under = 0
	if last then
		local _, b = Ui.edges(last)
		under = b
	end
	return c.Position.Y.Offset + h + math.max(0, n - 1) * pad + under, n == 0
end

-- The HUD's corner blocks (level dial, counters, hub event pill, STORE; fuel and the top-right
-- keys), in Root's units: a wide card in the stack starts under any it would reach across (a
-- small phone's Grand Prix banner is wider than the gap between them). Any other piece on Root
-- that sits up in a corner joins them with the attribute CornerBlock = true, set by its own code
-- while it shows (the city minimap, client/Popups/CityMap), with RacewayHud.layout() called after.
-- (Corner pieces whose showing/hiding lays the stack out again: one now counts only while shown.)
local cornerWatch: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local function corners(r: Instance): { { number } }
	local out = {}
	local scale = r:FindFirstChildOfClass("UIScale")
	local s = if scale then scale.Scale else 1
	local at = (r :: GuiObject).AbsolutePosition
	local function add(k: GuiObject)
		local p = (k.AbsolutePosition - at) / s
		local z = k.AbsoluteSize / s
		table.insert(out, { p.X, p.X + z.X, p.Y + z.Y })
	end
	for _, side in { "Left", "Right" } do
		local f = r:FindFirstChild(side)
		if f and f:IsA("GuiObject") and f.Visible then
			for _, k in f:GetChildren() do
				-- (Hidden ones too while an open menu hides them for a moment, client/Hud: MenuHidden.
				-- Not the ones a phone's drive or race mode puts away for the whole drive, nor ones
				-- hidden by their own code, like the phone's folded second row of keys: the stack
				-- used to leave room for those and float a gap down from the top.)
				if k:IsA("GuiObject") and not cornerWatch[k] then
					cornerWatch[k] = true
					k:GetPropertyChangedSignal("Visible"):Connect(function()
						task.defer(RacewayHud.layout)
					end)
				end
				local away = k:IsA("GuiObject") and not k.Visible and k:GetAttribute("MenuHidden") ~= true
				if k:IsA("GuiObject") and k.AbsoluteSize.X > 0 and k:GetAttribute("DriveHidden") ~= true and not away then
					add(k)
				end
			end
		end
	end
	-- (These from where they rest, in Root's units: not mid pop-in.)
	local W, H = (r :: GuiObject).Size.X.Offset, (r :: GuiObject).Size.Y.Offset
	for _, k in r:GetChildren() do
		if k:IsA("GuiObject") and k:GetAttribute("CornerBlock") == true then
			local w = W * k.Size.X.Scale + k.Size.X.Offset
			local h = H * k.Size.Y.Scale + k.Size.Y.Offset
			local x = W * k.Position.X.Scale + k.Position.X.Offset - k.AnchorPoint.X * w
			local y = H * k.Position.Y.Scale + k.Position.Y.Offset - k.AnchorPoint.Y * h
			table.insert(out, { x, x + w, y + h })
		end
	end
	return out
end

-- Where a centred card's top can go, at or below y, clear of the corner blocks.
local function clearTop(r: Instance, g: GuiObject, y: number, blocks: { { number } }): number
	local W = (r :: GuiObject).Size.X.Offset
	local w = W * g.Size.X.Scale + g.Size.X.Offset
	local cap = g:FindFirstChildOfClass("UISizeConstraint")
	if cap then
		w = math.clamp(w, cap.MinSize.X, cap.MaxSize.X)
	end
	local x0, x1 = W / 2 - w / 2, W / 2 + w / 2
	for _, b in blocks do
		if b[1] < x1 and b[2] > x0 then
			y = math.max(y, b[3] + GAP)
		end
	end
	return y
end

-- A wide card that says how narrow it may go (attribute FitMin, Root units) narrows to the room
-- between the corner blocks beside its top, so it sits snug under the card above instead of being
-- pushed down under them (Kegan, 2026-12-21: "only when nothing else is in the way"); only when
-- even FitMin doesn't fit does it keep its full width and go down (clearTop), coming back up and
-- out again once they're gone. Its UISizeConstraint's widest is kept in attribute FitFull.
local function fit(r: Instance, g: GuiObject, y: number, blocks: { { number } })
	local least = g:GetAttribute("FitMin")
	local cap = g:FindFirstChildOfClass("UISizeConstraint")
	if type(least) ~= "number" or not cap then
		return
	end
	local full = g:GetAttribute("FitFull")
	if type(full) ~= "number" then
		full = cap.MaxSize.X
		g:SetAttribute("FitFull", full)
	end
	local W = (r :: GuiObject).Size.X.Offset
	local mid = W / 2
	local half = mid
	for _, b in blocks do
		if b[3] + GAP > y then
			if b[2] <= mid then
				half = math.min(half, mid - b[2] - GAP)
			elseif b[1] >= mid then
				half = math.min(half, b[1] - mid - GAP)
			else
				half = 0
			end
		end
	end
	local room = math.floor(2 * half)
	local want = if room >= least then math.min(full, room) else full
	if cap.MaxSize.X ~= want then
		cap.MaxSize = Vector2.new(want, cap.MaxSize.Y)
	end
end

-- Top and bottom edges whatever the anchor (Motion.pop centres a pop-up's anchor while it grows).
local function topOf(g: GuiObject): number
	return g.Position.Y.Offset - g.AnchorPoint.Y * g.Size.Y.Offset
end

local function bottomOf(g: GuiObject): number
	return topOf(g) + g.Size.Y.Offset
end

local function setTop(g: GuiObject, y: number)
	Motion.place(g, UDim2.new(0.5, 0, 0, y + g.AnchorPoint.Y * g.Size.Y.Offset))
end

-- Two small cards share a row: `b` goes beside `a` (already placed), the pair centred, when no corner
-- block is in the way. Whether they did. (The desert's bone finder and its nugget counter: one under
-- the other, with the goal and a quest's card over them, reached halfway down a phone.)
local function pair(r: Instance, a: GuiObject, b: GuiObject, blocks: { { number } }): boolean
	local W = (r :: GuiObject).Size.X.Offset
	local wa, wb, gap = a.Size.X.Offset, b.Size.X.Offset, 8
	local half = (wa + gap + wb) / 2
	local top = topOf(a)
	if half > W / 2 - EDGE then
		return false
	end
	for _, k in blocks do
		if k[1] < W / 2 + half + GAP and k[2] > W / 2 - half - GAP and k[3] + GAP > top then
			return false
		end
	end
	local function place(g: GuiObject, x: number, y: number)
		Motion.place(g, UDim2.new(0.5, x, 0, y + g.AnchorPoint.Y * g.Size.Y.Offset))
	end
	place(a, wa / 2 - half, top)
	place(b, half - wb / 2, top + (a.Size.Y.Offset - b.Size.Y.Offset) / 2)
	return true
end

-- Down in the sewer (client/Sewer sets it): the Grand Prix banner hides till you're back up.
RacewayHud.underground = false
function RacewayHud.setUnderground(on: boolean)
	if RacewayHud.underground ~= on then
		RacewayHud.underground = on
		RacewayHud.layout()
	end
end

local watchingDrive: Instance? = nil
-- Pieces under each other inside one card's see-through frame (the WANTED stars, bounty and meter):
-- EDGE between what you see of each (outline and drop counted), as between the stack's own cards.
-- Returns the frame's height, from the first one's visible top to the last one's visible bottom.
function RacewayHud.column(pieces: { GuiObject }): number
	local y = 0
	for i, g in pieces do
		local above, below = Ui.edges(g)
		local top = y + (if i > 1 then EDGE else 0) + above
		setTop(g, top)
		y = top + g.Size.Y.Offset + below
	end
	return y
end

function RacewayHud.layout()
	local r = root()
	if not r then
		return
	end
	if watchingDrive ~= r then
		watchingDrive = r
		r:GetAttributeChangedSignal("DriveTop"):Connect(RacewayHud.layout)
		r:GetAttributeChangedSignal("DriveMode"):Connect(RacewayHud.layout)
		-- (A race's podium up or gone: the lap card below.)
		r.ChildAdded:Connect(function(k: Instance)
			if k.Name == "PodiumSkip" then
				task.defer(RacewayHud.layout)
				k.Destroying:Connect(function()
					task.defer(RacewayHud.layout)
				end)
			end
		end)
	end
	-- With nothing in the centre column (a phone's race mode puts it away), the first card snaps
	-- up to the HUD's top line, level with the corner pieces, instead of floating a gap below it.
	-- Spacing by what you see (Ui.edges): the first card's top sits EDGE under the centre column,
	-- or on the HUD's top line (EDGE from the top, level with the corner pieces) when the column is
	-- empty, and every card after it EDGE under the one above: the same gap over and between them
	-- all (Kegan, 2026-12-21). y below is where the next card's visible top goes.
	local bottom, empty = centreBottom(r)
	local top = if empty then EDGE else bottom + EDGE
	local blocks = corners(r)
	local y = top
	local stackBottom = 0
	local qy = top
	-- Puts a card's visible top at `at` (or lower, clear of the corner blocks); returns where the
	-- next card's visible top goes.
	local function put(g: GuiObject, at: number): number
		local above, below = Ui.edges(g)
		fit(r, g, at + above, blocks)
		local frameTop = clearTop(r, g, at + above, blocks)
		setTop(g, frameTop)
		stackBottom = math.max(stackBottom, bottomOf(g) + below)
		return bottomOf(g) + below + EDGE
	end
	for _, name in { "BreakawayBar", "BreakawayWord", "BreakawayLink", "TrialTimer", "TrialWait", "LabTimer", "LabSignal", "WantedBar", "CopBar", "JobCard", "HeistCard", "KnockCard", "DepthsCard", "RatJoeBar", "SideQuestBanner", "StoryTalk", "StoryCard", "StoryDrift", "AfterDarkCard", "AfterDarkDrift", "StormCard", "EmberCard", "SupplyCard", "CaseCard", "DerbyCard", "DerbyHud", "BookPageCard", "SideQuestTracker", "ArenaScore", "SandTimer", "LavaPill", "BoneFinder", "PloughCard", "ShellPill", "StashPill", "MinePill", "NuggetPill", "GlobePill", "PostcardPill", "SandPill", "SpeedCard", "FathomAir", "FathomGear", "MotorBook", "MotorWord", "ShowdownPill", "CrewHangPill", "CrewGuestPill", "GuidePill" } do
		local q = r:FindFirstChild(name) :: GuiObject?
		if q and q:IsA("GuiObject") and q.Visible then
			local beside = if name == "NuggetPill" then "BoneFinder" elseif name == "GlobePill" then "PloughCard" else nil
			local finder = if beside then r:FindFirstChild(beside) :: GuiObject? else nil
			-- (The desert's two pills side by side, when the bone finder hasn't taken the nuggets'.)
			if name == "SandPill" and not r:FindFirstChild("BoneFinder") then
				local nuggets = r:FindFirstChild("NuggetPill") :: GuiObject?
				finder = if nuggets and nuggets.Visible then nuggets else nil
			end
			if finder and pair(r, finder, q, blocks) then
				continue
			end
			qy = put(q, qy)
			y = math.max(y, qy)
		end
	end
	-- The lap card, and a racing licence test's card (client/LicenceRun) under it.
	for _, name in { "RacewayLap", "LicenceTest", "CoastTop", "LapRaceCard", "TrackTestCard" } do
		local lap = r:FindFirstChild(name) :: GuiObject?
		-- (Off while a race's podium is on screen, client/Podium: the car rolling on over the line
		-- started a free lap, and its clock covered the stage: 2026-12-26.)
		if lap and name == "RacewayLap" then
			lap.Visible = r:FindFirstChild("PodiumSkip") == nil
		end
		if lap and lap.Visible then
			y = put(lap, y)
		end
	end
	local flashY = FLASH_Y
	-- The lowest a card may reach: above a phone's BOOST and DRIFT buttons while they're up
	-- (client/GetIn sets DriveTop, in screen pixels up from the bottom).
	local floor = math.huge
	local driveTop = r:GetAttribute("DriveTop")
	if type(driveTop) == "number" and driveTop > 0 then
		local scale = r:FindFirstChildOfClass("UIScale")
		floor = (r :: GuiObject).Size.Y.Offset - driveTop / (if scale then scale.Scale else 1) - GAP
	end
	for _, name in { "RaceHint", "DragwayHint", "RacewayGo" } do
		local b = r:FindFirstChild(name) :: GuiObject?
		-- (Down in the sewer under Velora, the Grand Prix banner keeps out of the way; so it does
		-- when the stack above it leaves it no room over the drive buttons. The hub event pill in
		-- the corner still shows the Grand Prix.)
		local room = true
		local above = if b and b:IsA("GuiObject") then (Ui.edges(b)) else 0
		-- (Not while an open menu holds it away: client/Hud brings it back as it wants on close.)
		local held = b ~= nil and b:GetAttribute("MenuHidden") == true
		if b and b:IsA("GuiObject") then
			fit(r, b, y + above, blocks)
		end
		if b and b:IsA("GuiObject") and name == "RaceHint" and not held then
			room = clearTop(r, b, y + above, blocks) + b.Size.Y.Offset <= floor
			b.Visible = not RacewayHud.underground and room
		elseif b and b:IsA("GuiObject") and name == "DragwayHint" and not held then
			-- (The Dragway's banner, client/Dragway: the same rule over the drive buttons.)
			b.Visible = clearTop(r, b, y + above, blocks) + b.Size.Y.Offset <= floor
		end
		if b and b:IsA("GuiObject") and b.Visible then
			y = put(b, y)
			flashY = math.max(flashY, bottomOf(b) + GAP)
		end
	end
	if flashHolder and flashHolder.Parent then
		setTop(flashHolder, flashY)
	end
	-- (With no cards up, the toasts still start under the centre column: at a fixed 120 the first
	-- drive's "W A S D to drive" toast could sit over it.)
	-- (Toasts run up to their list's full width: under a corner block they'd reach, e.g. the
	-- top-right keys when they've dropped under the goal tracker on a narrower screen.)
	-- (StackBottom is where the toasts' list starts: a toast draws TOAST_RISE over its frame.)
	local toastsTop = top + TOAST_RISE
	local toasts = r:FindFirstChild("Toasts")
	if toasts and toasts:IsA("GuiObject") then
		toastsTop = clearTop(r, toasts, toastsTop, blocks)
	end
	r:SetAttribute("StackBottom", math.max(toastsTop, if stackBottom > 0 then stackBottom + EDGE + TOAST_RISE else 0))
end

-- ---------- The lap timer ----------

local function hideCard()
	if card then
		card:Destroy()
		card, timeLabel, bestLabel = nil, nil, nil
		RacewayHud.layout()
	end
end

local function showCard()
	if card then
		return
	end
	local parent = root()
	if not parent then
		return
	end
	local shadow, face = Ui.shadowed({
		Name = "RacewayLap",
		ZIndex = 22, -- (under the pop-ups, Kit.overlay's 40: it sat over a Level Up card's badge)
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 136),
		Size = UDim2.fromOffset(280, 92),
		Parent = parent,
	}, { radius = 16, stroke = 2.5, drop = 4, dark = 0.3, color = Ui.WHITE })
	Ui.gradient("#24345c", "#14213d").Parent = face
	Ui.text({ Text = track.lap, TextSize = 15, Position = UDim2.fromOffset(0, 6), Size = UDim2.new(1, 0, 0, 18), TextColor3 = Color3.fromHex("#ff3b5c"), Parent = face })
	timeLabel = Ui.text({ Text = "0.00", TextSize = 40, Position = UDim2.fromOffset(0, 22), Size = UDim2.new(1, 0, 0, 42), Stroke = 2, Shadow = 3, Parent = face })
	bestLabel = Ui.text({ Text = "", TextSize = 16, Body = true, Weight = "heavy", TextColor3 = Color3.fromHex("#ffd23f"), Position = UDim2.fromOffset(8, 64), Size = UDim2.new(1, -16, 0, 20), Parent = face })
	card = shadow
	Motion.pop(shadow)
	RacewayHud.layout()
end

-- No lap running: the card goes, and with it the race lock (EXIT is back, client/GetIn).
local function lapOff()
	lapAt = nil
	hideCard()
	RaceLock.set("laps", nil)
end

-- LEAVE RACE on free laps: the server stops timing them till they leave the track or the car.
local function leaveLaps()
	if remote then
		remote:FireServer("leave")
	end
	lapOff()
	toast("🏁 Lap timing stopped. Drive off the track or press EXIT.")
end

local function setBest()
	if bestLabel then
		Ui.setText(bestLabel, if best then `Best lap {TrialRoutes.format(best)}` else "Cross the line to set a time")
	end
end

-- A lap's time, big under the lap card (and any banner) for a moment, never over them.
local function flash(text: string, sub: string, color: Color3)
	local parent = root()
	if not parent then
		return
	end
	local holder = Ui.new("Frame", { Name = "RacewayFlash", ZIndex = 24, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 240), Size = UDim2.fromOffset(600, 128), BackgroundTransparency = 1, Parent = parent })
	Ui.text({ Text = text, TextSize = 80, ZIndex = 24, Size = UDim2.new(1, 0, 0, 86), TextColor3 = color, Stroke = 4, Shadow = 6, Parent = holder })
	Ui.text({ Text = sub, TextSize = 28, ZIndex = 24, Position = UDim2.fromOffset(0, 88), Size = UDim2.new(1, 0, 0, 36), TextColor3 = Ui.WHITE, Stroke = 2.5, Shadow = 3, Parent = holder })
	flashHolder = holder
	RacewayHud.layout()
	Motion.pop(holder)
	task.delay(2.6, function()
		holder:Destroy()
	end)
end

local function onEvent(e: any, from: any?)
	if type(e) ~= "table" then
		return
	end
	local t = from or TRACKS[1]
	if e.op == "start" then
		-- (Another track's lap card up: this one takes over, with its own best.)
		if t ~= track then
			hideCard()
			track.best = best
			track = t
			best = t.best
		end
		local cartopia = ReplicatedStorage:FindFirstChild("Cartopia")
		local r = cartopia and cartopia:FindFirstChild(t.remote)
		remote = if r and r:IsA("RemoteEvent") then r else remote
		lapAt = e.at
		showCard()
		setBest()
		-- A lap's clock running counts as a race: no EXIT, LEAVE RACE instead.
		-- (Nothing's lost by leaving a free lap, so it doesn't ask first: "Leave the race?" came up
		-- after a race was over, its car rolling on round the track.)
		RaceLock.set("laps", leaveLaps, true)
	elseif e.op == "off" then
		if t == track then
			lapOff()
		end
	elseif e.op == "lap" then
		if t ~= track then
			return
		end
		local prev = best
		best = e.best or e.ms
		setBest()
		local sub: string
		if e.pb then
			sub = if e.first then "Your first lap time!" else "NEW BEST LAP!"
		else
			sub = `Best {TrialRoutes.format(prev or e.best)}`
		end
		if e.place then
			sub ..= `   #{e.place} on the board`
		end
		flash(TrialRoutes.format(e.ms), sub, if e.pb then Color3.fromHex("#7CFC6A") else Color3.fromHex("#ffd23f"))
		safe(function()
			if e.pb then
				Sfx.win()
				Juice.confetti(nil, { count = 30 })
			else
				Sfx.coin()
			end
		end)
	elseif e.op == "arrive" then
		if e.grid then
			toast("🏁 You're on the grid! Wait here: the lights go green when the race starts.")
		else
			toast(`🏁 Welcome to {t.name}! Drive out of the pit lane and cross the line to time a lap.`)
		end
	end
end
RacewayHud._event = onEvent
RacewayHud._tracks = TRACKS

-- ---------- The Grand Prix's GO card ----------

RacewayHud.GO_FOR = 9

local function hideGo()
	if goCard then
		goCard:Destroy()
		goCard = nil
	end
end

local function showGo(from: number)
	if goCard then
		return
	end
	local parent = root()
	if not parent then
		return
	end
	local shadow, face = Ui.shadowed({
		Name = "RacewayGo",
		ZIndex = 38,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 192),
		Size = UDim2.new(0.9, 0, 0, 84),
		Parent = parent,
	}, { radius = 18, stroke = 2.5, drop = 4, dark = 0.3, color = Ui.WHITE })
	local cap = Instance.new("UISizeConstraint")
	cap.MaxSize = Vector2.new(620, 84)
	cap.Parent = shadow
	-- (Narrower beside the corner pieces rather than pushed down under them: layout's fit.)
	shadow:SetAttribute("FitMin", 480)
	Ui.gradient("#ff5c76", "#c81e3c").Parent = face
	-- (Set sizes, not TextScaled, which can't lift Luckiest Guy's high capitals to the middle. 280:
	-- the words' room when the card is at its narrowest.)
	Ui.text({ Text = "🏁 GRAND PRIX: LIVE!", TextSize = Ui.fitSize("🏁 GRAND PRIX: LIVE!", 24, 280, 16), TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(18, 10), Size = UDim2.new(1, -200, 0, 34), Stroke = 2, Shadow = 2, ZIndex = 39, Parent = face })
	Ui.text({ Text = "Win the Grand Prix Winner title!", TextSize = Ui.fitSize("Win the Grand Prix Winner title!", 16, 280, 10, Ui.HEAVY_ENUM), Body = true, Weight = "heavy", TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(18, 46), Size = UDim2.new(1, -200, 0, 24), Stroke = 1.5, ZIndex = 39, Parent = face })
	Ui.buy({ Name = "Go", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -50, 0.5, 0), Size = UDim2.fromOffset(120, 54), ZIndex = 39, Parent = face }, "GO!", "green", function()
		-- Pick a track first (client/GpPick sends "go" with it).
		local pg = player:FindFirstChild("PlayerGui")
		local hud = pg and pg:FindFirstChild("Cartopia")
		local r = hud and hud:FindFirstChild("Root")
		if r then
			require(script.Parent.GpPick).open(r)
		end
		dismissed = from
		hideGo()
	end, 26)
	-- (Inside the card's corner: sat half over it, it was cut off by the screen's edge once the
	-- card snapped up to the top line. Kegan, 2026-12-21.)
	Ui.closeButton({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 8), Size = UDim2.fromOffset(30, 30), ZIndex = 41, Parent = face }, function()
		dismissed = from
		hideGo()
	end)
	goCard = shadow
	Motion.pop(shadow)
	RacewayHud.layout()
	-- A moment, then it makes way: the Grand Prix lives on in the event tag under the top-left
	-- corner (client/HubEvents' pill: tap it to pick a track) for the rest of its 10 minutes.
	-- Kegan, 2026-12-26: it "takes up the entire" screen.
	task.delay(RacewayHud.GO_FOR, function()
		if goCard == shadow then
			dismissed = from
			hideGo()
		end
	end)
end

-- The GO card's wish now: the Grand Prix's start time while it should show, else nil.
local function goWanted(): number?
	local raw = workspace:GetAttribute("HubEvent")
	local info: any = nil
	if type(raw) == "string" then
		local ok, v = pcall(function()
			return HttpService:JSONDecode(raw)
		end)
		info = if ok then v else nil
	end
	local live = type(info) == "table" and info.id == "race" and info.phase == "live" and type(info.from) == "number"
	-- (Not underground either: client/Exploring. Nor over a prize card (Popups' Kit.overlay), whose
	-- dark sheet sits under the banner's ✕, nor beside a story talk card: play-test, 2026-12-24.)
	local r = root()
	local busy = false
	if r then
		-- (Nor under a quest's done card: play-test 3.)
		local talk = r:FindFirstChild("StoryTalk")
		local done = r:FindFirstChild("SideQuestBanner")
		busy = r:FindFirstChild("Popup") ~= nil or (talk ~= nil and talk:IsA("GuiObject") and talk.Visible) or (done ~= nil and done:IsA("GuiObject") and done.Visible)
	end
	if not live or busy or Trials.active() or Exploring.active() then
		return nil
	end
	if dismissed == info.from then
		return nil
	end
	-- Not at the raceway (there the grid's own banner says what to do).
	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if hrp then
		local p = hrp.CFrame.Position
		local _, d = Ev.nearestVenue(p.X, p.Z)
		if d < Ev.NEAR then
			return nil
		end
	end
	-- Not over a menu or the town view: only on the HUD out in the world.
	if player:GetAttribute("NeedsPlot") == true then
		return nil
	end
	return info.from
end

-- Once per Grand Prix, in its turn in the main screen's one spot (client/Notices), for GO_FOR
-- seconds.
local goQueued: number? = nil
local function updateGo()
	local from = goWanted()
	if not from then
		hideGo()
		return
	end
	if goCard or goQueued == from then
		return
	end
	goQueued = from
	Notices.card("gpgo", function(): GuiObject?
		local now = goWanted()
		if now then
			showGo(now)
		end
		return goCard
	end, { rank = 2 })
end
RacewayHud._updateGo = updateGo

-- For previews (tools/emulate/clicks.luau): the GO card on or off.
function RacewayHud._previewGo(on: boolean)
	if on then
		showGo(0)
	else
		hideGo()
	end
end

function RacewayHud.start()
	-- Lay the stack out once the HUD is up, so StackBottom (where toasts start) follows the centre
	-- column from the first toast on (layout watches the column from its first run).
	task.spawn(function()
		local pg = player:WaitForChild("PlayerGui")
		local hud = pg:WaitForChild("Cartopia", 120)
		local r = hud and hud:WaitForChild("Root", 60)
		if r and r:WaitForChild("Center", 60) then
			RacewayHud.layout()
			r:GetAttributeChangedSignal("KeysY"):Connect(RacewayHud.layout)
		end
	end)
	for _, t in TRACKS do
		task.spawn(function()
			local remotes = ReplicatedStorage:WaitForChild("Cartopia")
			local r = remotes:WaitForChild(t.remote, 60) :: RemoteEvent?
			if not r then
				return
			end
			if t == TRACKS[1] then
				remote = r
			end
			r.OnClientEvent:Connect(function(e: any)
				safe(function()
					onEvent(e, t)
				end)
			end)
		end)
	end
	local acc = 0
	RunService.RenderStepped:Connect(function(dt: number)
		if lapAt and timeLabel then
			if Trials.active() then
				lapOff()
			else
				Ui.setText(timeLabel, TrialRoutes.format((workspace:GetServerTimeNow() - lapAt) * 1000))
			end
		end
		acc += dt
		if acc >= 0.5 then
			acc = 0
			safe(updateGo)
		end
	end)
end

return RacewayHud
