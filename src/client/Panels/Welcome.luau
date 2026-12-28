--!strict
-- Welcome back (ui/WelcomeBack.tsx, panel "welcome"): how long you were away and what finished
-- meanwhile (jobs, obstacles cleared, cars the Gas Station filled, a car Rusty restored), with
-- Collect all. Opened by Popups/Welcome; arg: how long they were away, in ms.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Game = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Game")
local store = require(Game.store) :: any
local data = require(Game.data) :: any
local Ui = require(script.Parent.Parent.Ui)
local Thumb = require(script.Parent.Parent.Thumb)
local Remote = require(script.Parent.Parent.Remote)
local Picking = require(script.Parent.Parent.Picking)

local Welcome = {}
Welcome.id = "welcome"

local INK = Ui.INK

function Welcome.awayText(ms: number): string
	local m = math.floor(ms / 60000)
	if m < 60 then
		return `{m}m`
	end
	local h = m // 60
	if h < 24 then
		return if m % 60 > 0 then `{h}h {m % 60}m` else `{h}h`
	end
	local d = h // 24
	return if h % 24 > 0 then `{d}d {h % 24}h` else `{d}d`
end

local function now(): number
	return workspace:GetServerTimeNow() * 1000
end

-- Whether a menu "daily" exists on Roblox yet (client/Panels), to hand over to after this.
local function hasPanel(id: string): boolean
	for _, m in script.Parent:GetChildren() do
		if m:IsA("ModuleScript") and m ~= script then
			local ok, mod = pcall(require, m)
			if ok and type(mod) == "table" and (mod :: any).id == id then
				return true
			end
		end
	end
	return false
end

-- Something waiting is what makes a welcome worth showing.
function Welcome.hasNews(s: any, t: number): boolean
	local r = store.readyRewards(s, t)
	return r.collected + r.cleared + r.filled > 0 or (s.restoring ~= nil and t >= s.restoring.endsAt) or (s.restoring2 ~= nil and t >= s.restoring2.endsAt)
end

function Welcome.open(ctx: any, away: any?): Instance?
	local s = store.useGame.getState()
	local t = now()
	local r = store.readyRewards(s, t)
	-- The cars Rusty finished (he has two bays).
	local done: { any } = {}
	for _, bay in { s.restoring or false, s.restoring2 or false } :: { any } do
		local def = bay and t >= bay.endsAt and data.carDef(bay.model)
		if def then
			table.insert(done, def)
		end
	end
	local restored = #done > 0
	local some = r.collected + r.cleared + r.filled > 0
	-- Closing hands over to the daily bonus if it hasn't been claimed yet.
	-- Not while the plot picker is up (Popups/Claim): the spin's dark tyre shop over the picker's
	-- camera turned the whole screen black (2026-12-11). Popups/DailySpin opens it once the town is built.
	local function close()
		local picking = Picking.active()
		if s.lastDaily ~= store.today() and hasPanel("daily") and not picking then
			ctx.open("daily")
		else
			ctx.close()
		end
	end
	-- A save can load with nothing waiting: step aside instead of showing an empty welcome.
	if not some and not restored then
		task.defer(close)
		return nil
	end

	-- One bold line per thing that finished, with a big picture: no grey second lines (Kegan,
	-- 2026-12-09: simple, bold, minimal, like other Roblox games).
	local rows: { { thumb: string?, car: any?, icon: string?, name: string, price: string? } } = {}
	-- The welcome-back boost, said in full (as a "×2 10" pill nobody could tell what the 10 was).
	local boosted = (s.boosts and s.boosts.welcome) or 0
	if boosted > 0 then
		table.insert(rows, { icon = "🏁", name = if boosted > 1 then `×2 prizes, next {boosted} races` else "×2 prizes, next race" })
	end
	for _, j in r.jobs do
		local d = data.buildingDef(j.def)
		table.insert(rows, { thumb = d.id, name = if j.n > 1 then `{d.name} ×{j.n}` else d.name, price = `🪙 {Ui.commas(j.coins)}` })
	end
	if r.cleared > 0 then
		table.insert(rows, { icon = "🪓", name = `{r.cleared} obstacle{if r.cleared > 1 then "s" else ""} cleared` })
	end
	if r.filled > 0 then
		table.insert(rows, { icon = "⛽", name = `{r.filled} car{if r.filled > 1 then "s" else ""} refuelled` })
	end
	for _, def in done do
		table.insert(rows, { car = def, name = `{def.name} restored!` })
	end
	if s.fuel >= store.fuelCap(s) then
		table.insert(rows, { icon = "⛽", name = "Fuel tank full!" })
	end
	local chips: { string } = {}
	local coinChip = r.coins > 0
	if r.parts > 0 then
		table.insert(chips, `⚙ +{Ui.commas(r.parts)}`)
	end
	if r.xp > 0 then
		table.insert(chips, `⭐ +{Ui.commas(r.xp)} XP`)
	end
	local hasChips = coinChip or #chips > 0

	local ROW, GAP = 64, 8
	local CHIP = 44
	-- The room above the rows and under them (the Collect button), and what the list's frame adds over
	-- and under its rows for their outlines and raised faces, which it would cut off at its own edge
	-- (under them only the outline: any more showed a sliver of the next row).
	local TOP = 4 + (if hasChips then CHIP + 14 else 0)
	local UNDER, EDGE, FOOT = 74, 6, 2
	local MOST = 640
	-- How tall the list is with n whole rows showing, and the menu's body with it.
	local function listFor(n: number): number
		return EDGE + FOOT + n * ROW + (n - 1) * GAP
	end
	local function bodyFor(n: number): number
		return TOP + listFor(n) + UNDER
	end
	local overlay, sheet, body = Ui.panel(ctx.gui, "Welcome back!", { width = 460, height = math.min(MOST, bodyFor(#rows) + Ui.PANEL_CHROME), onClose = close })
	local y = 4
	if hasChips then
		-- The rewards, big and centred, a size smaller at a time until the row fits the menu.
		local items: { { text: string, coin: boolean } } = {}
		if coinChip then
			table.insert(items, { text = `+{Ui.commas(r.coins)}`, coin = true })
		end
		for _, c in chips do
			table.insert(items, { text = c, coin = false })
		end
		local COIN, SIDE, BETWEEN = 32, 14, 8
		-- (The coin's round side sits closer to the pill's round end than words do.)
		local function lead(it: { text: string, coin: boolean }): number
			return if it.coin then 10 + COIN + 6 else SIDE
		end
		local room = Ui.panelWidth(ctx.gui, 460) - 28 - 5
		local size = 24
		local widths: { number }, total = {}, 0
		while true do
			total = (#items - 1) * BETWEEN
			for i, it in items do
				widths[i] = lead(it) + math.ceil(Ui.textWidth(it.text, size)) + 2 + SIDE
				total += widths[i]
			end
			if total <= room or size <= 14 then
				break
			end
			size -= 1
		end
		local row = Ui.new("Frame", { Name = "Chips", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, y), Size = UDim2.fromOffset(total, CHIP), BackgroundTransparency = 1, Parent = body })
		local x = 0
		for i, it in items do
			local chip = Ui.new("Frame", { Name = `Chip{i}`, Position = UDim2.fromOffset(x, 0), Size = UDim2.fromOffset(widths[i], CHIP), BackgroundColor3 = Ui.WHITE, Parent = row }, {
				Ui.round(),
				Ui.stroke(2.5, Ui.LINE),
				Ui.gradient(Ui.COLORS.navy[1], Ui.COLORS.navy[2]),
			})
			if it.coin then
				local Icons = require(script.Parent.Parent.Icons) :: any
				Icons.draw("coin", chip, COIN, nil, nil, UDim2.fromOffset(10, 6))
			end
			local words = Ui.text({ Text = it.text, TextSize = size, Position = UDim2.fromOffset(lead(it), 2), Size = UDim2.new(1, -lead(it) - SIDE, 1, 0), Shadow = 2, ShadowColor = Ui.BLACK, ShadowTransparency = 0.5, Parent = chip })
			words:SetAttribute("TitleFace", true)
			x += widths[i] + BETWEEN
		end
	end
	-- The list reaches past its rows on every side (EDGE), into the body's own margin.
	local LEFT = 8
	local list = Ui.scroller({ Name = "List", Position = UDim2.fromOffset(-LEFT, TOP - 2), Size = UDim2.new(1, LEFT * 2, 0, listFor(#rows)), Parent = body })
	list.AutomaticCanvasSize = Enum.AutomaticSize.None
	list.CanvasSize = UDim2.fromOffset(0, listFor(#rows))
	-- As many whole rows as the screen has room for: a row cut in two over the button looked broken.
	local function fit()
		local screen = ctx.gui.Size.Y.Offset
		local tall = if screen > 0 then screen + (sheet.Parent :: Frame).Size.Y.Offset else MOST
		local room = math.min(MOST, tall) - Ui.PANEL_CHROME
		local n = #rows
		while n > 1 and bodyFor(n) > room do
			n -= 1
		end
		list.Size = UDim2.new(1, LEFT * 2, 0, listFor(n))
		Ui.fitPanel(sheet, bodyFor(n), MOST)
	end
	fit()
	local resized = ctx.gui:GetPropertyChangedSignal("Size"):Connect(fit)
	overlay.Destroying:Connect(function()
		resized:Disconnect()
	end)
	for i, row in rows do
		local shadow, card = Ui.shadowed({ Name = "Row", Position = UDim2.fromOffset(LEFT + 2, EDGE + (i - 1) * (ROW + GAP)), Size = UDim2.new(1, -LEFT * 2 - 4, 0, ROW), Parent = list }, {
			radius = 14,
			stroke = 2,
			drop = 3,
			dark = 1,
			color = Ui.WHITE,
			strokeColor = Ui.EDGE,
		})
		shadow.BackgroundColor3 = Ui.EDGE
		if row.thumb then
			local v = Thumb.new("Buildings", row.thumb, UDim2.fromOffset(72, ROW - 6))
			v.Position = UDim2.fromOffset(4, 1)
			v.Parent = card
		elseif row.car then
			-- The car itself.
			local v = Thumb.car(row.car.id, UDim2.fromOffset(72, ROW - 6), { color = (row.car.colors or { "#1a1a1a" })[1] }, nil, nil, nil, nil, nil, nil, Thumb.centre)
			v.Position = UDim2.fromOffset(4, 1)
			v.Parent = card
		else
			Ui.text({ Text = row.icon or "", TextSize = 38, Position = UDim2.fromOffset(4, 0), Size = UDim2.fromOffset(72, ROW - 2), Parent = card })
		end
		local priceW = if row.price then Ui.textWidth(row.price, 22) + 16 else 0
		Ui.text({ Text = row.name, Body = true, Weight = "heavy", TextSize = Ui.fitSize(row.name, 20, Ui.panelWidth(ctx.gui, 460) - 28 - 4 - 90 - priceW - 10, 14, Ui.HEAVY_ENUM), TextColor3 = INK, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(82, 0), Size = UDim2.new(1, -90 - priceW, 1, -2), Parent = card })
		if row.price then
			Ui.text({ Text = row.price, TextSize = 22, TextColor3 = Color3.fromHex("#8d5a00"), TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 1), Size = UDim2.fromOffset(priceW, 26), Parent = card })
		end
	end
	local label = if some then "Collect all" else "Go to Rusty's"
	Ui.buy({ Name = "Collect", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -4), Size = UDim2.fromOffset(math.max(220, Ui.textWidth(label, 26) + 72), 54), Parent = body }, label, "green", function()
		if some then
			Remote.act("collectAll", true)
		end
		-- A car Rusty finished still needs its plate, so go there next.
		if restored then
			ctx.open("rescue")
		else
			close()
		end
	end, 26)
	return overlay
end

return Welcome
