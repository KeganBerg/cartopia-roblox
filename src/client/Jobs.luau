--!strict
-- The badges over the player's businesses, as the web game's JobBadge (ui/Badges.tsx): a grey
-- fuel pump and "n" to start a job, a dark timer with a progress bar while it runs, and a round gold coin
-- to collect when it's done, each with a little tail pointing down at the building. Tapping one
-- taps the building. Values come from the shared store's copy of the town, by building uid.
--
-- Each badge is built once with its three looks and only switches between them, so the update
-- loop creates nothing; badges are capped and fade out past MaxDistance.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Game = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game")
local store = require(Game.store) :: any
local data = require(Game.data) :: any
local merge = require(Game.merge) :: any
local clock = require(Game.clock) :: any
local wildLand = require(Game.wildLand) :: any
local Remote = require(script.Parent.Remote)
local Icons = require(script.Parent.Icons)
local Town = require(script.Parent.Town)
local Ui = require(script.Parent.Ui)
local Placement = require(script.Parent.Placement)
local TapPop = require(script.Parent.TapPop)
local ShotMode = require(script.Parent.ShotMode)
local HudClear = require(script.Parent.HudClear)
local Rules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Tutorial")) :: any
local BubbleSpread = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("BubbleSpread"))

local Jobs = {}

local MAX_BADGES = 60
-- The town camera stands up to 900 studs from the middle of the view (client/TownCamera), so 900
-- hid the far half of the town's bubbles at full zoom-out; past this they'd be specks anyway.
local MAX_DISTANCE = 1400

-- Bubbles are drawn in screen pixels, so on a phone (the HUD itself shrunk to 0.66) a busy town's
-- timers covered the whole view (Kegan, 2026-12-26). They shrink with the screen as the HUD does,
-- down to FIT_MIN (words stay 10 px or more), and never grow past their size on the web's 1280x800.
local REF_W, REF_H = 1280, 800
local FIT_MIN = 0.75
local GUI_W, GUI_H = 170, 52
local function fitScale(): number
	local cam = workspace.CurrentCamera
	local v = cam and cam.ViewportSize
	if not v or v.X < 2 or v.Y < 2 then
		return 1
	end
	return math.clamp(math.min(v.X / REF_W, v.Y / REF_H), FIT_MIN, 1)
end
-- The running timer: ⏱, a short bar and the time left, hugging its words.
local WORK_BAR_X, WORK_BAR_W, WORK_TIME_X, WORK_MIN_W = 24, 30, 60, 92
-- The idle badge: the pump's size, its room at the end, and the gap before the number.
local PUMP, IDLE_PAD, PUMP_GAP = 20, 9, 4

type Badge = {
	gui: BillboardGui,
	tap: TextButton,
	idle: Frame,
	idleText: TextLabel,
	pump: GuiObject,
	working: Frame,
	fill: Frame,
	time: TextLabel,
	ready: Frame,
	coin: GuiObject,
	check: GuiObject,
	lvl: Frame,
	lvlText: TextLabel,
	driver: TextLabel,
	merged: TextLabel,
	flash: Frame,
	fit: UIScale,
	k: number,
	look: string,
	-- Over the roof (Town.overRoof), and how far it's nudged off that to clear the bubbles in
	-- front of it (Jobs.spread), in studs.
	base: number,
	lift: Vector3,
	target: Vector3,
	-- Clear of the HUD's top-centre pills (update, 4 a second), and whether there was no room
	-- for it at all over a crowded street (spread).
	clear: boolean,
	crowded: boolean,
}
local badges: { [string]: Badge } = {}
-- The businesses whose bubbles flash after a "Show me", until when (os.clock).
local highlight: { defs: { [string]: boolean }, untilT: number }? = nil

local function now(): number
	return workspace:GetServerTimeNow() * 1000
end

-- Timers as the web's fmt: 45s, 3m 20s.
local function fmt(sec: number): string
	if sec >= 60 then
		return string.format("%dm %02ds", sec // 60, sec % 60)
	end
	return `{sec}s`
end

-- A rounded badge with the navy outline and drop shadow, and the tail under it.
local function shell(parent: Instance, name: string, color: Color3, w: number, h: number, round: boolean): Frame
	local shadow, face = Ui.shadowed({ Name = name, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 3), Size = UDim2.fromOffset(w, h), Visible = false, Parent = parent }, {
		radius = if round then h // 2 else 16,
		stroke = 2.5,
		-- (The lip under it is the outline's own navy and tucks under it: a paler one drew a
		-- thin light line along the bottom and across the pointer.)
		drop = 2,
		baseColor = Ui.LINE,
		dark = 0.3,
		color = color,
	})
	-- The tail: a turned square, half hidden behind the badge (a sibling under the face, since
	-- a child would draw over it).
	Ui.new("Frame", { Name = "Tail", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 1, -3), Size = UDim2.fromOffset(11, 11), Rotation = 45, BackgroundColor3 = color, BorderSizePixel = 0, ZIndex = 0, Parent = shadow }, {
		Ui.corner(2),
		Ui.stroke(2.5),
	})
	local _ = face
	return shadow
end

local function make(uid: string, model: Model, parent: Instance): Badge
	local gui = Ui.new("BillboardGui", {
		Name = "Job",
		Adornee = model.PrimaryPart or model,
		AlwaysOnTop = true,
		Active = true,
		LightInfluence = 0,
		Size = UDim2.fromOffset(GUI_W, GUI_H),
		StudsOffsetWorldSpace = Vector3.new(0, Town.overRoof(model, 4), 0),
		Enabled = false,
		MaxDistance = MAX_DISTANCE,
		ResetOnSpawn = false,
		Parent = parent,
	})
	local tap = Ui.new("TextButton", { Text = "", AutoButtonColor = false, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.new(0, 60, 1, 0), ZIndex = 5, Parent = gui })
	tap.Activated:Connect(function()
		Remote.act("tapBuilding", uid)
	end)

	-- Every look is plain white (Kegan, 2026-12-29: "make them all white backgrounds").
	-- Idle: the game's fuel pump (as on the HUD's fuel bar) and "3".
	local idle = shell(gui, "Idle", Ui.WHITE, 60, 26, false)
	local idleText = Ui.text({ Text = "", TextSize = 14, TextColor3 = Ui.INK, Size = UDim2.fromScale(1, 1), Parent = (idle :: any).Face })
	local pump = Icons.picture("fuel", (idle :: any).Face, PUMP)
	pump.Name = "Pump"
	pump.AnchorPoint = Vector2.new(0, 0.5)
	pump.Position = UDim2.new(0, IDLE_PAD, 0.5, 0)
	pump.Visible = false

	-- Working: ⏱, a progress bar and the time left.
	local working = shell(gui, "Working", Ui.WHITE, WORK_MIN_W, 26, false)
	local wf = (working :: any).Face
	Ui.text({ Text = "⏱", TextSize = 14, TextColor3 = Ui.INK, Position = UDim2.fromOffset(6, 0), Size = UDim2.fromOffset(18, 26), Parent = wf })
	local track = Ui.new("Frame", { Position = UDim2.fromOffset(WORK_BAR_X, 9), Size = UDim2.fromOffset(WORK_BAR_W, 8), BackgroundColor3 = Color3.fromHex("#a3b8d8"), BorderSizePixel = 0, ClipsDescendants = true, Parent = wf }, { Ui.corner(4) })
	local fill = Ui.new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.fromHex("#2fae35"), BorderSizePixel = 0, Parent = track }, { Ui.corner(4) })
	local time = Ui.text({ Text = "", TextSize = 14, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(WORK_TIME_X, 0), Size = UDim2.new(1, -WORK_TIME_X - 4, 1, 0), Parent = wf })

	-- Ready: a gold coin in a round white badge.
	local ready = shell(gui, "Ready", Ui.WHITE, 44, 44, true)
	local rf = (ready :: any).Face
	-- The baked coin and tick (tools/icons): a "$" typed in Luckiest Guy sat high and left of the
	-- coin's middle (Kegan, 2026-12-11). Obstacles cleared show the tick instead.
	local coinBox = Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(34, 34), BackgroundTransparency = 1, Parent = rf })
	local coin = Icons.picture("coin", coinBox, 34)
	local check = Icons.picture("check", coinBox, 32)
	check.AnchorPoint = Vector2.new(0.5, 0.5)
	check.Position = UDim2.fromScale(0.5, 0.5)
	check.Visible = false

	-- The building's level, top right, and its driver, top left (badge-lvl, badge-driver).
	local lvl = Ui.new("Frame", { Name = "Level", AnchorPoint = Vector2.new(0, 0), Size = UDim2.fromOffset(18, 18), BackgroundColor3 = Color3.fromHex("#ff8f00"), Visible = false, ZIndex = 4, Parent = gui }, {
		Ui.round(),
		Ui.stroke(2, Ui.WHITE),
	})
	local lvlText = Ui.text({ Text = "", TextSize = 11, Size = UDim2.fromScale(1, 1), ZIndex = 4, Parent = lvl })
	local driver = Ui.text({ Name = "Driver", Text = "", TextSize = 11, BackgroundTransparency = 0, BackgroundColor3 = Ui.WHITE, Size = UDim2.fromOffset(20, 20), Visible = false, ZIndex = 4, Parent = gui })
	Ui.round().Parent = driver
	Ui.stroke(2, Color3.fromHex("#ec407a")).Parent = driver
	-- A merged block's bonus, top left (badge-merge): "+25%".
	local merged = Ui.text({ Name = "Merged", Text = "", TextSize = 11, TextColor3 = Color3.fromHex("#3e2723"), BackgroundTransparency = 0, BackgroundColor3 = Color3.fromHex("#ffb300"), Size = UDim2.fromOffset(36, 18), Visible = false, ZIndex = 4, Parent = gui })
	Ui.round().Parent = merged
	Ui.stroke(2, Ui.WHITE).Parent = merged
	-- The flashing ring "Show me" puts round the bubble.
	local flash = Ui.new("Frame", { Name = "ShowMe", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -3), Size = UDim2.fromOffset(72, 38), BackgroundTransparency = 1, Visible = false, ZIndex = 6, Parent = gui }, {
		Ui.corner(19),
	})
	local ring = Ui.new("UIStroke", { Thickness = 4, Color = Color3.fromHex("#ffca28"), Parent = flash })
	pcall(function()
		TweenService:Create(ring, TweenInfo.new(0.45, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Transparency = 0.85 }):Play()
	end)
	-- Squishes when pressed and springs back (client/TapPop), chips and all.
	local body = TapPop.wrap(gui, { tap })
	-- Shrunk to the screen (fitScale) as one: the billboard takes the scaled size and this frame,
	-- at full size, is scaled down to fill it, so every position inside stays as laid out.
	local fitFrame = Ui.new("Frame", { Name = "Fit", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(GUI_W, GUI_H), Parent = gui })
	local fit = Ui.new("UIScale", { Name = "FitScale", Scale = 1, Parent = fitFrame })
	body.Parent = fitFrame
	return {
		fit = fit,
		k = 1,
		flash = flash,
		gui = gui,
		tap = tap,
		idle = idle,
		idleText = idleText,
		pump = pump,
		working = working,
		fill = fill,
		time = time,
		ready = ready,
		coin = coin,
		check = check,
		lvl = lvl,
		lvlText = lvlText,
		driver = driver,
		merged = merged,
		look = "",
		base = Town.overRoof(model, 4),
		lift = Vector3.zero,
		target = Vector3.zero,
		clear = false,
		crowded = false,
	}
end

-- Shows one look; the level and driver chips sit on its top corners.
local function setLook(b: Badge, look: string)
	if b.look == look then
		return
	end
	b.look = look
	b.idle.Visible = look == "idle"
	b.working.Visible = look == "working"
	b.ready.Visible = look == "ready"
	local shown = if look == "ready" then b.ready elseif look == "working" then b.working else b.idle
	local w = shown.Size.X.Offset
	b.lvl.Position = UDim2.new(0.5, w / 2 - 10, 0, -5)
	b.driver.Position = UDim2.new(0.5, -w / 2 - 10, 0, -6)
	-- The merge chip takes the corner; the driver sits just right of it.
	b.merged.Position = UDim2.new(0.5, -w / 2 - 10, 0, -5)
	if b.merged.Visible then
		b.driver.Position = UDim2.new(0.5, -w / 2 - 10 + b.merged.Size.X.Offset + 2, 0, -6)
	end
end

local function modelsByUid(): { [string]: Model }
	local out = {}
	local f = Town.folder()
	local list = f and f:FindFirstChild("Buildings")
	if list then
		for _, m in list:GetChildren() do
			local uid = m:GetAttribute("Uid")
			if type(uid) == "string" and m:IsA("Model") then
				out[uid] = m
			end
		end
	end
	return out
end

-- ── One bubble at a time for a new player ──────────────────────────────────────────────────────

-- While the tutorial runs, only the bubble to tap shows (client/TapCue bounces it): three at once,
-- two of them side by side, read as busy (Kegan, 2026-12-28). The rest come back if the player is
-- short of coins for the step, and for good after the tutorial. Every building still takes taps.
-- Of a step's businesses, the one whose bubble covers the least of the other buildings.
local guided: string? = nil

local function short(s: any): boolean
	local step = s.tutorial
	if step == 3 and not Rules.hasRescue(s) then
		return s.coins < data.buildingDef("rescue").price
	elseif step == 4 then
		return s.coins < data.RESCUE_SPOTS[1].cost
	elseif step == 5 then
		for _, c in s.junkyard or {} do
			if s.coins >= data.restoreCost(data.carDef(c.model)) then
				return false
			end
		end
		return #(s.junkyard or {}) > 0
	end
	return false
end

-- How much of the other buildings (in pixels squared) a bubble over `m` covers on screen.
local function covers(m: Model, models: { [string]: Model }): number
	local cam = workspace.CurrentCamera
	if not cam then
		return 0
	end
	local at = cam:WorldToViewportPoint((m.PrimaryPart or m):GetPivot().Position + Vector3.new(0, Town.overRoof(m, 4), 0))
	local k = fitScale()
	local x0, x1, y0, y1 = at.X - 40 * k, at.X + 40 * k, at.Y - 30 * k, at.Y + 12 * k
	local sum = 0
	for _, o in models do
		if o ~= m then
			local cf, size = o:GetBoundingBox()
			local a0, a1, b0, b1 = math.huge, -math.huge, math.huge, -math.huge
			for i = 0, 7 do
				local corner = Vector3.new(if i % 2 == 0 then -0.5 else 0.5, if i // 2 % 2 == 0 then -0.5 else 0.5, if i // 4 == 0 then -0.5 else 0.5)
				local p = cam:WorldToViewportPoint(cf * (corner * size))
				a0, a1, b0, b1 = math.min(a0, p.X), math.max(a1, p.X), math.min(b0, p.Y), math.max(b1, p.Y)
			end
			sum += math.max(0, math.min(x1, a1) - math.max(x0, a0)) * math.max(0, math.min(y1, b1) - math.max(y0, b0))
		end
	end
	return sum
end

-- Whether the tutorial has the town to itself now, and the business it's on (nil: none of them).
local function guide(s: any, models: { [string]: Model }): (boolean, string?)
	local step = s.tutorial or Rules.DONE
	if step >= Rules.DONE or s.visiting or short(s) then
		guided = nil
		return false, nil
	end
	if step ~= 1 and step ~= 2 then
		guided = nil
		return true, nil
	end
	-- Step 1 sends one out; step 2 waits for that one to come back.
	local best: string?, bestCost = nil, math.huge
	for _, b in s.buildings do
		local d = data.buildingDef(b.def)
		local m = models[b.uid]
		if m and d and d.jobSeconds and d.kind ~= "obstacle" and (b.jobEndsAt ~= nil) == (step == 2) then
			if b.uid == guided then
				return true, guided
			end
			local cost = covers(m, models) + (if b.def == "pizza" then 0 else 1e9)
			if cost < bestCost then
				best, bestCost = b.uid, cost
			end
		end
	end
	guided = best
	return true, best
end

-- Where the business the tutorial is on stands, if it's on one.
function Jobs.guideSpot(): Vector3?
	local b = if guided then badges[guided] else nil
	local a = b and b.gui.Adornee
	return if a and a:IsA("BasePart") then a.CFrame.Position elseif a and a:IsA("Model") then a:GetPivot().Position else nil
end

local function update(holder: Instance)
	local s = store.useGame.getState()
	if not s.buildings then
		return
	end
	local t = now()
	local models = modelsByUid()
	local merges = merge.mergeGroups(s.buildings)
	local jobsDone = (s.stats and s.stats.jobs) or 0
	local seen: { [string]: boolean } = {}
	local count = 0
	-- (The HUD pills bubbles keep out from under, read once for all of them.)
	local column = HudClear.column()
	-- Edit mode clears the town of badges, as on the web, and so does screenshot mode.
	local shown = not Placement.active() and not ShotMode.hiding()
	local lit = if highlight and os.clock() < highlight.untilT then highlight.defs else nil
	local k = fitScale()
	local alone, only = guide(s, models)
	for _, b in s.buildings do
		local d = data.buildingDef(b.def)
		if not d or not d.jobSeconds or count >= MAX_BADGES then
			continue
		end
		-- A merged block gets one badge, on its anchor.
		if merges.owner:has(b.uid) and not merges.groups:has(b.uid) then
			continue
		end
		local m = models[b.uid]
		if not m then
			continue
		end
		count += 1
		seen[b.uid] = true
		local badge = badges[b.uid]
		if not badge then
			badge = make(b.uid, m, holder)
			badges[b.uid] = badge
		end
		if badge.k ~= k then
			badge.k = k
			badge.fit.Scale = k
			badge.gui.Size = UDim2.fromOffset(GUI_W * k, GUI_H * k)
		end
		-- The building was drawn again (an upgrade, a merge, a turn): follow the new model.
		local spot = m.PrimaryPart or m
		if badge.gui.Adornee ~= spot then
			badge.gui.Adornee = spot
			badge.base = Town.overRoof(m, 4)
			badge.gui.StudsOffsetWorldSpace = Vector3.new(0, badge.base, 0) + badge.lift
		end
		-- Not while it's behind the HUD's top-centre pills (client/HudClear): its bubble showed
		-- round them like a card stuck behind. (Where it sits over its own roof: one nudged under
		-- the pills is spread's to hide, so it doesn't blink on and off.)
		badge.clear = shown and (not alone or b.uid == only) and not HudClear.behind(spot:GetPivot().Position + Vector3.new(0, badge.base, 0), 70 * k, 26 * k, column)
		local vis = badge.clear and not badge.crowded
		if badge.gui.Enabled ~= vis then
			badge.gui.Enabled = vis
		end
		local g = merges.groups:get(b.uid)
		local members = if g then g.members else { b }
		local ready, idle, finish = false, 0, 0
		for _, o in members do
			if o.jobEndsAt == nil then
				idle += 1
			else
				if t >= o.jobEndsAt then
					ready = true
				end
				finish = math.max(finish, o.jobEndsAt)
			end
		end
		if ready then
			setLook(badge, "ready")
			badge.coin.Visible = d.kind ~= "obstacle"
			badge.check.Visible = d.kind == "obstacle"
		elseif idle == 0 then
			setLook(badge, "working")
			local left = math.ceil((finish - t) / 1000)
			local total = data.jobSeconds(d, data.jobLevel(b), jobsDone)
			local pct = math.clamp(1 - left / math.max(1, total), 0, 1)
			badge.fill.Size = UDim2.fromScale(pct, 1)
			local tt = fmt(left)
			-- Long times ("12m 30s") widen the badge instead of running past its end.
			local ww = if badge.time.Text == tt then badge.working.Size.X.Offset else math.max(WORK_MIN_W, WORK_TIME_X + Ui.textWidth(tt, 14) + 10)
			Ui.setText(badge.time, tt)
			if badge.working.Size.X.Offset ~= ww then
				badge.working.Size = UDim2.fromOffset(ww, 26)
				badge.look = ""
				setLook(badge, "working")
			end
		else
			setLook(badge, "idle")
			local text
			local pump = false
			if not data.isOpen(d, t) then
				text = `🌙 {fmt(math.max(1, math.ceil(clock.msUntilNight(t) / 1000)))}`
			elseif d.kind == "obstacle" then
				text = `🚜 {Ui.commas(wildLand.clearCost(d, s.level))}`
			else
				text = tostring((d.fuelCost or 0) * idle)
				pump = true
			end
			-- The badge hugs its text. (Measured: counting bytes made emoji like 🌙 and 🚜
			-- three or four letters wide.)
			if badge.pump.Visible ~= pump then
				badge.pump.Visible = pump
				local x = if pump then IDLE_PAD + PUMP + PUMP_GAP else 0
				badge.idleText.Position = UDim2.fromOffset(x, 0)
				badge.idleText.Size = UDim2.new(1, if pump then -x - IDLE_PAD else 0, 1, 0)
				Ui.setText(badge.idleText, "") -- (so it's measured again)
			end
			local w = if badge.idleText.Text == text then badge.idle.Size.X.Offset else if pump then math.ceil(Ui.textWidth(text, 14)) + PUMP + PUMP_GAP + 2 * IDLE_PAD else math.max(48, Ui.textWidth(text, 14) + 20)
			Ui.setText(badge.idleText, text)
			if badge.idle.Size.X.Offset ~= w then
				badge.idle.Size = UDim2.fromOffset(w, 26)
				badge.look = ""
				setLook(badge, "idle")
			end
		end
		-- What the tutorial bounces (client/Popups/Tutorial).
		local tut = if b.uid == only then `pizza-{badge.look}` else nil
		if badge.tap:GetAttribute("Tut") ~= tut then
			badge.tap:SetAttribute("Tut", tut)
		end
		local n = #members
		if n > 1 then
			local text = `+{math.round(data.mergeBonus(n) * 100)}%`
			if badge.merged.Text ~= text then
				Ui.setText(badge.merged, text)
				badge.merged.Size = UDim2.fromOffset(Ui.textWidth(text, 11) + 10, 18)
			end
		end
		if badge.merged.Visible ~= (n > 1) then
			badge.merged.Visible = n > 1
			badge.look = ""
			setLook(badge, if ready then "ready" elseif idle == 0 then "working" else "idle")
		end
		-- "Show me" (the web's showMe): the bubbles of the businesses asked about flash for a while.
		local on = lit ~= nil and lit[b.def] == true
		if on then
			local f = if badge.look == "ready" then badge.ready elseif badge.look == "working" then badge.working else badge.idle
			badge.flash.Size = UDim2.fromOffset(f.Size.X.Offset + 12, f.Size.Y.Offset + 12)
		end
		if badge.flash.Visible ~= on then
			badge.flash.Visible = on
		end
		local lvl = data.buildingLevel(b)
		badge.lvl.Visible = lvl > 1
		Ui.setText(badge.lvlText, tostring(lvl))
		local car: any = nil
		if b.car then
			for _, c in s.cars do
				if c.uid == b.car then
					car = c
				end
			end
		end
		badge.driver.Visible = car ~= nil
		if car then
			local off = car.flat or car.lowFuel
			Ui.setText(badge.driver, if off then "🔧" elseif data.loves(data.carDef(car.model), d.id) then "❤️" else "🚗")
		end
	end
	for uid, badge in badges do
		if not seen[uid] then
			badge.gui:Destroy()
			badges[uid] = nil
		end
	end
end

-- Bubbles over neighbouring buildings drew over each other (a row of towers seen from the town
-- camera stacked four bubbles into one heap). Each frame, nearest first, a bubble that would
-- overlap one already placed takes the smallest nudge (up, or a little to the side) that clears
-- every one placed; one with no room within reach waits hidden until the camera comes closer (its
-- building still takes taps). Ready coins are placed first, so a crowd never hides one of those.
-- What a bubble covers round its point: the gui is centred on it, its shell starts 23 px over
-- it; the level and driver chips stick out 10 px each side and 6 over the top, the tail 6 under.
local CHIPS_W, CHIPS_UP, TAIL = 20, 6, 6
local placedAt: CFrame? = nil
local placedT = 0

local function shownFrame(b: Badge): Frame
	return if b.look == "ready" then b.ready elseif b.look == "working" then b.working else b.idle
end

-- Works out where every bubble goes (when the camera moved, or 4 times a second for new looks
-- and widths) and eases them there. `snap` puts them there at once (the emulator's pictures).
function Jobs.spread(dt: number, snap: boolean?)
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local t = os.clock()
	if snap or placedAt ~= cam.CFrame or t - placedT > 0.25 then
		placedAt, placedT = cam.CFrame, t
		local rects: { BubbleSpread.Rect } = {}
		local list = {}
		local camAt = cam.CFrame.Position
		local right = cam.CFrame.RightVector
		right = Vector3.new(right.X, 0, right.Z)
		right = if right.Magnitude > 1e-3 then right.Unit else Vector3.new(1, 0, 0)
		for _, b in badges do
			b.target = Vector3.zero
			local spot = b.gui.Adornee
			if not b.clear or not spot or not spot:IsA("BasePart") then
				b.crowded = false
				continue
			end
			local at = spot.CFrame.Position + Vector3.new(0, b.base, 0)
			if (at - camAt).Magnitude > MAX_DISTANCE then
				b.crowded = false
				continue
			end
			local p, onScreen = cam:WorldToViewportPoint(at)
			if not onScreen or p.Z <= 0 then
				b.crowded = false
				continue
			end
			-- Pixels a stud moves it up the screen (fewer the more the camera looks down), and
			-- across it.
			local up = cam:WorldToViewportPoint(at + Vector3.new(0, 1, 0))
			local side = cam:WorldToViewportPoint(at + right)
			local perUp, perSide = p.Y - up.Y, side.X - p.X
			if perUp < 0.05 or perSide < 0.05 then
				b.crowded = false
				continue
			end
			local f = shownFrame(b)
			-- (Laid out at full size, drawn at b.k: see fitScale.)
			local k = b.k
			local h = f.Size.Y.Offset * k
			table.insert(list, { b = b, perUp = perUp, perSide = perSide, at = at })
			table.insert(rects, {
				x = p.X,
				top = p.Y - (23 + CHIPS_UP) * k,
				bottom = p.Y - 23 * k + h + TAIL * k,
				w = (f.Size.X.Offset + CHIPS_W) * k,
				-- Ready coins first, then nearest first.
				order = (if b.look == "ready" then 0 else 1e6) + p.Z,
			})
		end
		local moves = BubbleSpread.place(rects)
		local column = if #list > 0 then HudClear.column() else {}
		for i, it in list do
			local m = moves[i]
			local b = it.b
			if m == false then
				b.crowded = true
			else
				local off = right * (m[1] / it.perSide) + Vector3.new(0, -m[2] / it.perUp, 0)
				-- (Nudged up under the HUD's pills: no room for it either.)
				b.crowded = off.Magnitude > 0 and HudClear.behind(it.at + off, 70 * b.k, 26 * b.k, column)
				b.target = if b.crowded then Vector3.zero else off
			end
		end
	end
	local k = if snap then 1 else math.min(1, dt * 10)
	for _, b in badges do
		local on = b.clear and not b.crowded
		if b.gui.Enabled ~= on then
			b.gui.Enabled = on
			-- Shown again: straight to its place rather than sliding over from the roof.
			if on then
				b.lift = b.target
			end
		end
		local lift = b.lift:Lerp(b.target, k)
		if (lift - b.target).Magnitude < 0.01 then
			lift = b.target
		end
		local want = Vector3.new(0, b.base, 0) + lift
		b.lift = lift
		if b.gui.StudsOffsetWorldSpace ~= want then
			b.gui.StudsOffsetWorldSpace = want
		end
	end
end

local holder: Folder? = nil

function Jobs.start(gui: ScreenGui)
	holder = Ui.new("Folder", { Name = "JobBadges", Parent = gui.Parent })
	update(holder :: Folder)
	task.spawn(function()
		while true do
			task.wait(0.25)
			update(holder :: Folder)
		end
	end)
	RunService.RenderStepped:Connect(function(dt)
		if next(badges) ~= nil then
			Jobs.spread(dt)
		end
	end)
end

-- Brings the badges up to date now (entering or leaving edit mode) rather than on the next tick.
function Jobs.refresh()
	if holder then
		update(holder)
	end
end

-- The web store's showMe: the bubbles over these businesses flash for six seconds.
function Jobs.showMe(defs: { string })
	local set = {}
	for _, d in defs do
		set[d] = true
	end
	highlight = { defs = set, untilT = os.clock() + 6 }
	Jobs.refresh()
	task.delay(6.1, Jobs.refresh)
end

-- Whether a business's bubble is flashing now (the emulator checks it).
function Jobs.flashing(def: string): boolean
	return highlight ~= nil and os.clock() < highlight.untilT and highlight.defs[def] == true
end

-- How many jobs are done and waiting to be collected.
function Jobs.ready(): number
	local s = store.useGame.getState()
	local t = now()
	local n = 0
	for _, b in (s.buildings or {}) do
		if b.jobEndsAt ~= nil and t >= b.jobEndsAt then
			n += 1
		end
	end
	return n
end

return Jobs
