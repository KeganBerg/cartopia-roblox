--!strict
-- What the pop-ups share: the queue that shows them one at a time, and the web's splash pieces
-- (index.css .lvl-overlay, .lvl, .lvl-chip, .prize).
--
-- The queue waits while the race screen is up (it turns the HUD's ScreenGui off) and shows the
-- next pop-up once the town is back. A pop-up is pushed under a key (one of each at a time) with a
-- rank (lower shows first: the level-up splash before prize cards, as the web stacks them) and a
-- show function that builds it and calls done when it closes.

local TweenService = game:GetService("TweenService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ui = require(script.Parent.Parent.Ui)
local Motion = require(script.Parent.Parent.Motion)
local Icons = require(script.Parent.Parent.Icons)
local Remote = require(script.Parent.Parent.Remote)
local Picking = require(script.Parent.Parent.Picking)
local Behind = require(script.Parent.Behind)
local Pictures = require(ReplicatedStorage.Shared:WaitForChild("Pictures")) :: any
local AuraTextures = require(ReplicatedStorage.Shared:WaitForChild("AuraTextures")) :: any

local Kit = {}

local LINE = Ui.LINE
Kit.PANEL = Ui.WHITE
Kit.ORANGE = Color3.fromHex("#ff8a00")
Kit.GOLD = Color3.fromHex("#ffca28")
Kit.SUB = Color3.fromHex("#546e7a")

type Item = { key: string, rank: number, n: number, show: (done: () -> ()) -> (), when: (() -> boolean)? }

local items: { Item } = {}
local showing: string? = nil
local ctxRef: any = nil
local pushes = 0
local watching = false
local derbyWatch: RBXScriptConnection? = nil

local function hudGui(): ScreenGui?
	local root = ctxRef and ctxRef.gui
	return root and root:FindFirstAncestorOfClass("ScreenGui")
end

-- The race screen hides the HUD; pop-ups wait for it to come back.
function Kit.hudUp(): boolean
	local g = hudGui()
	return g == nil or g.Enabled
end

-- (When the plot picker was last up, and how long after it the queue waits.)
local pickedAt: number? = nil
local SETTLE = 2.5

-- The first moments after joining, until the flashing-lights warning (Popups/FlashWarning) has been
-- answered or turns out not to be needed: the tutorial and every other pop-up wait for it, so it
-- never opens over one of them (it came up over the tutorial's first card, Studio run 2026-12-26).
-- LAUNCH_HOLD seconds at most once the town is up, in case the saved settings never arrive.
local LAUNCH_HOLD = 12
local bornAt = os.clock()
local launchDone = false
function Kit.launchHold(): boolean
	if launchDone or showing == "flashWarning" then
		return not launchDone
	end
	return os.clock() - (pickedAt or bornAt) < LAUNCH_HOLD
end
function Kit.launched()
	launchDone = true
end

-- The menu to go back to once every card a race left has been seen (Kit.backToMenu).
local back: { name: string, arg: any }? = nil
local function openBack(now: boolean?)
	local b = back
	back = nil
	if not b or not ctxRef then
		return
	end
	local function go()
		-- (Not over whatever they went to instead: a card's own button, another race.)
		if showing == nil and not Kit.menuOpen(ctxRef) and not Kit.racing() then
			ctxRef.open(b.name, b.arg)
		end
	end
	-- After a card: once it has faded, and its own button has had its say.
	if now then
		go()
	else
		task.delay(Motion.Timing.out + 0.05, go)
	end
end

local pump: () -> ()
pump = function()
	if Picking.active() then
		pickedAt = os.clock()
	end
	if showing or not ctxRef then
		return
	end
	if #items == 0 then
		openBack()
		return
	end
	-- Nothing pops up over the plot picker (Popups/Claim): the queue waits (looked at again every
	-- half second) until their town is built.
	-- And not in the town's first moments after: the claim's confetti and the view dropping over the
	-- new town come first (the flashing-lights warning opened under the confetti, 2026-12-21).
	if Picking.active() then
		return
	end
	-- Nor over a demolition derby match (client/Derby sets InDerby from joining to the end): the
	-- welcome cards, Daily Rewards and the Spin opened over the countdown and hid the derby's card
	-- (Studio play-test, 2026-12-25). They show once the match is over.
	local lp = Players.LocalPlayer
	if lp and lp:GetAttribute("InDerby") == true then
		if not derbyWatch then
			derbyWatch = lp:GetAttributeChangedSignal("InDerby"):Connect(function()
				if lp:GetAttribute("InDerby") ~= true then
					task.defer(pump)
				end
			end)
		end
		return
	end
	if pickedAt and os.clock() - pickedAt < SETTLE then
		return
	end
	local g = hudGui()
	if g and not g.Enabled then
		if not watching then
			watching = true
			local c: RBXScriptConnection
			c = g:GetPropertyChangedSignal("Enabled"):Connect(function()
				if g.Enabled then
					c:Disconnect()
					watching = false
					pump()
				end
			end)
		end
		return
	end
	-- Nor over Daily Rewards, which opens by itself as they join, often before the cards waiting for
	-- them (a level-up, a race prize) have loaded in: those come once it's closed.
	local root = ctxRef.gui
	if root:GetAttribute("MenuName") == "login" and Kit.menuOpen(ctxRef) then
		return
	end
	table.sort(items, function(a, b)
		if a.rank ~= b.rank then
			return a.rank < b.rank
		end
		return a.n < b.n
	end)
	local hold = Kit.launchHold()
	for i, it in items do
		if (not hold or it.key == "flashWarning") and (not Kit.chasing or it.rank < 1) and (it.when == nil or it.when()) then
			table.remove(items, i)
			showing = it.key
			local finished = false
			local ok, err = pcall(it.show, function()
				if finished then
					return
				end
				finished = true
				showing = nil
				task.defer(pump)
			end)
			if not ok then
				warn(`[Cartopia] pop-up {it.key}: {err}`)
				showing = nil
			end
			return
		end
	end
	openBack()
end

-- Back from a race: one thing at a time. Every card the race brought (a prize, a level-up) shows
-- on its own first, then the menu opens (the prize came up over the Race menu: Kegan, 2026-12-28).
-- With nothing to show the menu opens at once.
function Kit.backToMenu(ctx: any, name: string, arg: any?)
	ctxRef = ctxRef or ctx
	local mine = { name = name, arg = arg }
	back = nil
	pump()
	back = mine
	if not showing then
		openBack(true)
	end
end

-- Queues a pop-up. Returns false when one under that key is already queued or showing.
function Kit.push(ctx: any, key: string, rank: number, show: (done: () -> ()) -> (), when: (() -> boolean)?): boolean
	ctxRef = ctxRef or ctx
	if showing == key then
		return false
	end
	for _, it in items do
		if it.key == key then
			return false
		end
	end
	pushes += 1
	table.insert(items, { key = key, rank = rank, n = pushes, show = show, when = when })
	-- A moment later, so everything one snapshot brought is queued and the first in rank shows.
	task.delay(0, pump)
	return true
end

-- The key showing now, or nil.
function Kit.showing(): string?
	return showing
end

-- Try again (a pop-up whose `when` said not yet).
function Kit.pump()
	pump()
end

Remote.changed:Connect(function()
	task.delay(0, pump)
end)

-- Runs once with the HUD: keeps the HUD's ctx so the queue can find its ScreenGui, and looks
-- again every half second (the HUD coming back after a race, a menu closing).
function Kit.start(ctx: any)
	ctxRef = ctx
	pump()
	while true do
		task.wait(0.5)
		pump()
	end
end

-- A menu is open over the town (Ui.panel and the Cars page both name their overlay "Panel").
function Kit.menuOpen(ctx: any): boolean
	return ctx.gui:FindFirstChild("Panel") ~= nil
end

-- A race is on screen (client/DragStrip, client/KartRun draw it in their own "Race" ScreenGui):
-- when it ends the Race menu comes straight back, so a card shown under the race lands on it.
-- Kit.lap: a lap race out on a track (client/LapRun sets it), from the grid to its result card
-- closing: the level-up it brought came up under the result (phone play-through 2026-12-26).
-- Kit.starting: the server has been asked for the next race (a rematch): the race before it is off
-- the screen by then, and a card in that gap would be left under the new race.
Kit.lap = false
Kit.starting = false
-- The police are after them (client/Popups/Chase sets it): a card that comes by itself (a level-up,
-- a goal) waits for the chase to end instead of covering the road mid-chase. Rank 0 still shows:
-- BUSTED and ESCAPED, a heist's prize, something just bought.
Kit.chasing = false
function Kit.racing(): boolean
	if Kit.lap or Kit.starting then
		return true
	end
	local pg = Players.LocalPlayer:FindFirstChild("PlayerGui")
	local race = pg and pg:FindFirstChild("Race")
	return race ~= nil and race:FindFirstChild("RaceScreen") ~= nil
end

-- ── Pieces ──────────────────────────────────────────────────────────────────────────────────────

-- The dimmed screen behind a splash (.lvl-overlay): it takes taps so they don't reach the town.
-- rays: the slowly turning light rays behind the level-up.
function Kit.overlay(ctx: any, rays: boolean?, onTap: (() -> ())?): TextButton
	local o = Ui.new("TextButton", {
		Name = "Popup",
		Text = "",
		AutoButtonColor = false,
		ZIndex = 40,
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromHex("#0a1428"),
		BackgroundTransparency = 0.3,
		BorderSizePixel = 0,
		Parent = ctx.gui,
	})
	o.Selectable = false
	o:SetAttribute("NoMotion", true)
	-- The top-centre cards (the WANTED stars, the goal...) step aside while it's up.
	Behind.cover(ctx.gui, o)
	if onTap then
		-- Not in the first moment: the second click of a double click (or a tap still on its way
		-- from what opened it) closed the pop-up before it was seen (Ui.TAP_GUARD).
		local born = os.clock()
		o.Activated:Connect(function()
			if os.clock() - born >= Ui.TAP_GUARD then
				onTap()
			end
		end)
	end
	-- The dim fades in (as a menu's does) rather than the screen going dark in one frame.
	if Motion.live() then
		o.BackgroundTransparency = 1
		Motion.tween(o, Motion.Timing.overlayIn, { BackgroundTransparency = 0.3 })
	end
	if rays then
		-- One soft picture (tools/auratex "rays"): turning bars had hard, stepping edges.
		local spin = Ui.new("ImageLabel", { Name = "Rays", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.4), Size = UDim2.fromOffset(1100, 1100), BackgroundTransparency = 1, ImageColor3 = Color3.fromHex("#ffd54a"), ImageTransparency = 0.86, Parent = o })
		spin:SetAttribute("Key", "auratex:rays")
		Pictures.set(spin, "Image", AuraTextures.rays.id)
		pcall(function()
			TweenService:Create(spin, TweenInfo.new(24, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1), { Rotation = 360 }):Play()
		end)
	end
	return o
end

-- The splash card (.lvl / .prize): a white panel with a navy outline, a soft blue ring inside
-- it and a drop shadow. Centred in the overlay; size it with the returned shadow.
function Kit.card(overlay: Instance, w: number, h: number, yOffset: number?): (Frame, TextButton)
	local shadow, face = Ui.shadowed({
		Name = "Card",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, yOffset or 0),
		Size = UDim2.fromOffset(w, h),
		ZIndex = 2,
		Parent = overlay,
	}, { radius = 24, stroke = 4, drop = 8, dark = 0.35, color = Kit.PANEL, class = "TextButton" })
	face.Selectable = false
	Ui.new("Frame", {
		Name = "Ring",
		Position = UDim2.fromOffset(2, 2),
		Size = UDim2.new(1, -4, 1, -4),
		BackgroundTransparency = 1,
		Parent = face,
	}, { Ui.corner(22), Ui.stroke(4, Ui.EDGE) })
	Kit.popIn(shadow)
	return shadow, face
end

-- A pop-up's card coming up: from 85% with a little overshoot (a pop-up that moves its own card
-- in sets its own scale over this).
function Kit.popIn(card: GuiObject)
	if Motion.live() then
		local sc = Motion.scaleOf(card)
		sc.Scale = 0.85
		Motion.tween(sc, Motion.Timing.pop, { Scale = 1 }, "Back")
	end
end

-- Whether a pop-up's overlay is gone or on its way out (Kit.dismiss).
function Kit.closing(overlay: Instance?): boolean
	return overlay == nil or overlay.Parent == nil or overlay:GetAttribute("Closing") == true
end

-- A pop-up closing: taps stop at once, the dim fades and the card shrinks away quickly, then it's
-- destroyed. It stops being the "Popup" straight away, so the next one in the queue can come.
function Kit.dismiss(overlay: Instance?)
	if Kit.closing(overlay) then
		return
	end
	local o = overlay :: Instance
	o:SetAttribute("Closing", true)
	o.Name = "PopupClosing"
	if not o:IsA("GuiObject") or not Motion.live() then
		o:Destroy()
		return
	end
	local g = o :: GuiObject
	pcall(function()
		(g :: any).Interactable = false
	end)
	-- Under the next pop-up, if one comes up while this one fades.
	g.ZIndex = 39
	local T = Motion.Timing
	Motion.tween(g, T.out, { BackgroundTransparency = 1 }, "Quad", "In")
	local rays = g:FindFirstChild("Rays")
	if rays then
		(rays :: any).Visible = false
	end
	-- Everything on it (the card, a car riding on top) shrinks to the middle and fades together.
	local group = Instance.new("CanvasGroup")
	group.Name = "Leaving"
	group.BackgroundTransparency = 1
	group.Size = UDim2.fromScale(1, 1)
	group.ZIndex = 2
	for _, c in g:GetChildren() do
		if c:IsA("GuiObject") then
			c.Parent = group
		end
	end
	group.Parent = g
	Motion.tween(group, T.out, { GroupTransparency = 1 }, "Quad", "In")
	Motion.tween(Motion.scaleOf(group), T.out, { Scale = 0.9 }, "Quad", "In")
	task.delay(T.out + 0.02, function()
		if g.Parent then
			g:Destroy()
		end
	end)
end

-- The big orange title (.lvl-title, .prize h2), centred at y.
function Kit.title(parent: Instance, text: string, y: number, size: number?, color: Color3?): TextLabel
	return Ui.text({
		Name = "Title",
		Text = text,
		TextSize = size or 40,
		TextColor3 = color or Kit.ORANGE,
		Position = UDim2.fromOffset(10, y),
		Size = UDim2.new(1, -20, 0, (size or 40) + 6),
		TextWrapped = true,
		Stroke = 1.5,
		StrokeColor = LINE,
		Shadow = if (size or 40) >= 30 then 4 else 3,
		Parent = parent,
	})
end

-- A line of body text (.lvl-sub), centred at y.
function Kit.line(parent: Instance, text: string, y: number, size: number?, color: Color3?, display: boolean?): TextLabel
	return Ui.text({
		Text = text,
		Body = not display,
		Weight = "heavy",
		TextSize = size or 16,
		TextColor3 = color or Kit.SUB,
		Position = UDim2.fromOffset(10, y),
		Size = UDim2.new(1, -20, 0, (size or 16) + 6),
		TextWrapped = true,
		Parent = parent,
	})
end

export type Chip = { text: string, coin: boolean?, color: string? }

-- A row of navy reward chips (.lvl-chip), centred at y. Returns the row's height.
function Kit.chips(parent: Instance, y: number, chips: { Chip }, size: number?): number
	local ts = size or 15
	local h = ts + 13
	local widths = {}
	local total = 0
	for i, c in chips do
		local w = Ui.textWidth(c.text, ts) + 20 + (if c.coin then h - 4 else 0)
		widths[i] = w
		total += w + (if i > 1 then 6 else 0)
	end
	local row = Ui.new("Frame", { Name = "Chips", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, y), Size = UDim2.fromOffset(total, h), BackgroundTransparency = 1, Parent = parent })
	local x = 0
	for i, c in chips do
		local w = widths[i]
		local chip = Ui.new("Frame", { Name = "Chip", Position = UDim2.fromOffset(x, 0), Size = UDim2.fromOffset(w, h), BackgroundColor3 = Ui.WHITE, Parent = row }, {
			Ui.round(),
			Ui.stroke(2, LINE),
			if c.color then Ui.gradient(c.color, c.color) else Ui.gradient(Ui.COLORS.navy[1], Ui.COLORS.navy[2]),
		})
		local tx = 10
		if c.coin then
			Icons.draw("coin", chip, h - 6, nil, nil, UDim2.fromOffset(3, 3))
			tx = h
		end
		Ui.text({ Text = c.text, TextSize = ts, Position = UDim2.fromOffset(tx, 0), Size = UDim2.new(1, -tx - 10, 1, 0), Shadow = 1.5, ShadowColor = Ui.BLACK, ShadowTransparency = 0.6, Parent = chip })
		x += w + 6
	end
	return h
end

-- The web's .buy button, centred at y. kind: "green" or "garage" (the blue .alt).
-- The words are capitals (Ui.caps). The button keeps the written words as its name, and for the
-- shine on Collect/Claim.
function Kit.button(parent: Instance, text: string, x: number, y: number, w: number, h: number, kind: string?, onClick: () -> (), size: number?): Frame
	local shadow, face = Ui.buy({ Name = text, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, x, 0, y), Size = UDim2.fromOffset(w, h), Parent = parent }, text, kind, onClick, size or 20)
	Ui.caps(face, text)
	return shadow
end

-- Buttons side by side, centred at y (.prize .row).
function Kit.buttons(parent: Instance, y: number, list: { { text: string, kind: string?, go: () -> () } }, h: number?)
	local bh = h or 44
	local widths = {}
	local total = 0
	for i, b in list do
		widths[i] = math.max(110, Ui.textWidth(string.upper(Ui.translate(b.text)), 19) + 40)
		total += widths[i] + (if i > 1 then 10 else 0)
	end
	local x = -total / 2
	for i, b in list do
		Kit.button(parent, b.text, x + widths[i] / 2, y, widths[i], bh, b.kind, b.go, 19)
		x += widths[i] + 10
	end
end

-- A white card for a shop item (.card.lvl-item) at x, y.
function Kit.itemCard(parent: Instance, x: number, y: number, w: number, h: number, button: boolean): (Frame, any)
	local shadow, face = Ui.shadowed({ Name = "Item", Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), Parent = parent }, {
		radius = 12,
		stroke = 1.5,
		drop = 2,
		dark = 1,
		color = Ui.WHITE,
		strokeColor = Ui.EDGE,
		class = if button then "TextButton" else "Frame",
	})
	shadow.BackgroundColor3 = Ui.EDGE
	shadow.BackgroundTransparency = 0
	return shadow, face
end

-- A car picture as the web's CarThumb: the car in a colour (and its look, when it's theirs).
function Kit.carThumb(model: string, size: UDim2, color: string, car: any?, look: any?): GuiObject
	local Thumb = require(script.Parent.Parent.Thumb) :: any
	local l = look or {}
	return Thumb.car(model, size, { color = color, finish = l.finish or (car and car.finish), stripe = car and car.stripe }, nil, car and car.mods, l.panels, nil, nil, nil, Thumb.centre)
end

return Kit
