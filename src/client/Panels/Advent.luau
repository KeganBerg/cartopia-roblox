--!strict
-- The December Advent Calendar (Roblox only; gifts and dates in shared/Advent, doors kept by
-- server/Advent). 25 doors in a 5 x 5 grid: today's door glows and wiggles until it's opened, the
-- door swings open and the gift pops out with confetti. Earlier days show their gift (OPENED or
-- MISSED), later days stay wrapped with a countdown. The 🎄 button in the HUD's top-right row opens
-- it, only in December, with a badge while a door is waiting.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ui = require(script.Parent.Parent.Ui)
local Remote = require(script.Parent.Parent.Remote)
local Motion = require(script.Parent.Parent.Motion)
local UIMotion = require(script.Parent.Parent.UIMotion) :: any
local Juice = require(script.Parent.Parent.Juice) :: any
local RewardPic = require(script.Parent.Parent.RewardPic)
local Shared = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Advent")) :: any

local Advent = {}
Advent.id = "advent"
Advent.hudOrder = 0

local me = Players.LocalPlayer
-- The player's level (for coin amounts), kept from the HUD's refresh.
local level = 1

local WHY = {
	["slow down"] = "One moment…",
	busy = "Couldn't open it right now. Try again.",
	locked = "Not yet! Come back that day.",
	missed = "That day has passed.",
	opened = "Already opened",
	["town not loaded"] = "Your town is still loading",
}

-- Door looks by state: gradient, edge, ribbon colour and words.
local LOOK = {
	open = { colors = "red", edge = "#7a0f1c", ribbon = "#ffd23f", ribbonInk = "#5a2a00", word = "OPEN ME!" },
	catchup = { colors = "friends", edge = "#3d1f80", ribbon = "#ffd23f", ribbonInk = "#5a2a00", word = "CATCH UP" },
	claimed = { colors = "green", edge = "#1d6b22", ribbon = "#1d6b22", ribbonInk = "#ffffff", word = "OPENED" },
	missed = { colors = "missed", edge = "#3b2a33", ribbon = "#5a4853", ribbonInk = "#d9cdd3", word = "MISSED" },
	locked = { colors = "navy", edge = "#0e1d38", ribbon = "#34507f", ribbonInk = "#cfe0ff", word = "LOCKED" },
}
Ui.COLORS.missed = Ui.COLORS.missed or { "#6d5a66", "#463844" }
Ui.COLORS.xmas = Ui.COLORS.xmas or { "#e8453c", "#a3121f" }

-- The server's clock in seconds (the preview harness sets Advent.now to a December day).
Advent.now = function(): number
	return workspace:GetServerTimeNow()
end
local function serverNow(): number
	return Advent.now()
end

local function claimed(): { [number]: boolean }
	return Shared.decode(me:GetAttribute("Advent"))
end

-- 19:10:42
local function hms(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	return string.format("%02d:%02d:%02d", s // 3600, (s // 60) % 60, s % 60)
end

-- The gift's main picture: its first part's icon.
local function iconOf(day: number): string
	local items = Shared.items(Shared.GIFTS[day], level)
	return if items[1] then items[1].icon else "🎁"
end

function Advent.open(ctx: any): Instance
	local overlay, sheet, body = Ui.panel(ctx.gui, "Advent Calendar", { width = 640, height = 700, onClose = ctx.close })

	-- ── Top strip: today, progress to the title, the countdown ───────────────────────────────
	local top, topFace = Ui.shadowed({ Name = "Top", Size = UDim2.new(1, -12, 0, 78), Position = UDim2.fromOffset(6, 2), Parent = body }, { radius = 16, stroke = 2.5, drop = 4, colors = "xmas", baseColor = Color3.fromHex("#6e0b14"), class = "Frame" })
	topFace.ClipsDescendants = true
	-- Snow drifting down behind the words.
	local flakes = {}
	for i = 1, 10 do
		local f = Ui.text({ Name = "Flake", Text = "❄", TextSize = 10 + (i % 3) * 4, TextTransparency = 0.45, Size = UDim2.fromOffset(20, 20), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(i / 11, 0.2), ZIndex = 1, Parent = topFace })
		table.insert(flakes, { g = f, x = i / 11, speed = 0.12 + (i % 4) * 0.05, phase = i * 1.7 })
	end
	Motion.loop(topFace, function(t: number)
		for _, fl in flakes do
			local y = ((t * fl.speed + fl.phase * 0.13) % 1.3) - 0.15
			fl.g.Position = UDim2.fromScale(fl.x + 0.02 * math.sin(t * 1.3 + fl.phase), y)
		end
	end)
	local dayText = Ui.text({ Name = "Today", Text = "", TextSize = 26, Stroke = 2.5, StrokeColor = Color3.fromHex("#5a0610"), Shadow = 2, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(16, 8), Size = UDim2.new(0.5, -16, 0, 32), ZIndex = 3, Parent = topFace })
	-- Progress to the title.
	local barBox = Ui.new("Frame", { Name = "Bar", Position = UDim2.fromOffset(16, 44), Size = UDim2.new(0.55, -16, 0, 24), BackgroundColor3 = Color3.fromHex("#5a0610"), ZIndex = 3, Parent = topFace }, {
		Ui.corner(10),
		Ui.stroke(2, Color3.fromHex("#3d040b")),
	})
	barBox.ClipsDescendants = true
	local barFill = Ui.barFill(Ui.new("Frame", { Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, ZIndex = 3, Parent = barBox }, {
		Ui.corner(10),
		Ui.gradient("#8ef05c", "#2fae35"),
	}), 20)
	local barText = Ui.text({ Name = "Count", Text = "", TextSize = 16, Shadow = 1.5, Size = UDim2.fromScale(1, 1), ZIndex = 4, Parent = barBox })
	-- The countdown pill.
	local clockPill = Ui.new("Frame", { Name = "Next", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.new(0.42, -12, 0, 52), BackgroundColor3 = Color3.fromHex("#fff4d6"), ZIndex = 3, Parent = topFace }, {
		Ui.corner(14),
		Ui.stroke(2.5, Color3.fromHex("#ffd23f")),
	})
	local clockText = Ui.text({ Name = "Clock", Text = "", TextSize = 28, TextColor3 = Color3.fromHex("#a3121f"), Position = UDim2.fromOffset(0, 0), Size = UDim2.fromScale(1, 1), ZIndex = 4, Parent = clockPill })

	-- ── Open All (shown while 2+ doors are waiting) ──────────────────────────────────────────
	local allRow = Ui.new("Frame", { Name = "OpenAllRow", Position = UDim2.fromOffset(0, 88), Size = UDim2.new(1, 0, 0, 56), BackgroundTransparency = 1, Visible = false, Parent = body })
	allRow:SetAttribute("Flat", true)
	local allText: TextLabel?

	-- ── The doors ────────────────────────────────────────────────────────────────────────────
	local list = Ui.scroller({ Name = "Doors", Position = UDim2.fromOffset(0, 92), Size = UDim2.new(1, 0, 1, -92), Parent = body })
	list:SetAttribute("Flat", true)
	-- Room round the grid for the glow on today's door and the scroll bar, so nothing is cut off.
	Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 16), PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 16), Parent = list })
	-- (The sheet is at most 640 wide in the HUD's units, so the doors are about 104 x 124, with
	-- 16px between them: 5 x (w/5 - 12.8) + 4 x 16 = w.)
	Ui.new("UIGridLayout", { CellSize = UDim2.new(0.2, -13, 0, 124), CellPadding = UDim2.fromOffset(16, 16), SortOrder = Enum.SortOrder.LayoutOrder, Parent = list })
	-- A 100-unit probe: AbsoluteSize / 100 is one HUD unit in pixels, for fitting the ribbon words.
	local probe = Ui.new("Frame", { Name = "Probe", Size = UDim2.fromOffset(100, 1), BackgroundTransparency = 1, Visible = true, Parent = body })
	probe:SetAttribute("Flat", true)
	-- The ribbon's word at the biggest size (16 down to 11) that fits across the door.
	local function fitWord(label: TextLabel, cell: GuiObject)
		local function fit()
			local unit = probe.AbsoluteSize.X / 100
			if unit <= 0 or cell.AbsoluteSize.X <= 0 then
				return
			end
			local room = cell.AbsoluteSize.X / unit - 22
			local size = 16
			while size > 11 and Ui.textWidth(label.Text, size) > room do
				size -= 1
			end
			Ui.setTextSize(label, size)
		end
		cell:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
		task.defer(fit)
	end

	local tiles: { [number]: Frame } = {}
	local busy = false
	local reveal: (days: { number }, got: any, froms: { GuiObject }) -> ()
	local redraw: (first: boolean?) -> ()

	local function drawDoor(day: number, state: string, today: number, first: boolean)
		local old = tiles[day]
		if old then
			old:Destroy()
		end
		local look = LOOK[state]
		local gift = Shared.GIFTS[day]
		local cell = Ui.new("Frame", { Name = `Day{day}`, LayoutOrder = day, BackgroundTransparency = 1, Parent = list })
		cell:SetAttribute("Flat", true)
		tiles[day] = cell
		local _, face = Ui.button({ Name = "Door", Position = UDim2.fromOffset(0, 0), Size = UDim2.new(1, 0, 1, -8), Parent = cell }, look.colors, nil, {
			radius = 14,
			stroke = 2.5,
			drop = 5,
			strokeColor = if gift.big and state ~= "missed" then Color3.fromHex("#ffd23f") else Color3.fromHex(look.edge),
			gloss = 0.5,
			shade = 0.85,
		})
		face:SetAttribute("Day", day)
		face:SetAttribute("State", state)
		-- DAY n
		Ui.text({ Name = "Day", Text = tostring(day), TextSize = 26, Stroke = 2.5, StrokeColor = Color3.fromHex(look.edge), Position = UDim2.fromOffset(0, 6), Size = UDim2.new(1, 0, 0, 28), ZIndex = 3, Parent = face })
		-- The picture: wrapped until it's been opened (or its day passed).
		local shown = state == "claimed" or state == "missed"
		local pic = Ui.text({ Name = "Pic", Text = if shown then iconOf(day) else "🎁", TextSize = 44, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 4), Size = UDim2.fromOffset(60, 54), ZIndex = 3, Parent = face })
		if state == "missed" then
			pic.TextTransparency = 0.45
		end
		-- A gold star on the big days, tucked inside the door's top corner (outside it, the list cut it off).
		if gift.big then
			Ui.text({ Name = "Star", Text = "⭐", TextSize = 18, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -13, 0, 15), Size = UDim2.fromOffset(22, 22), ZIndex = 4, Parent = face })
		end
		-- The ribbon across the bottom edge, inside the door's width so neighbours never touch.
		local ribbon = Ui.new("Frame", { Name = "Ribbon", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -2), Size = UDim2.new(1, -8, 0, 26), BackgroundColor3 = Color3.fromHex(look.ribbon), ZIndex = 5, Parent = cell }, {
			Ui.corner(8),
			Ui.stroke(2, Color3.fromHex(look.edge)),
		})
		local word = Ui.text({ Name = "Word", Text = look.word, TextSize = 16, TextColor3 = Color3.fromHex(look.ribbonInk), Size = UDim2.fromScale(1, 1), ZIndex = 6, Parent = ribbon })
		fitWord(word, cell)

		local canOpen = state == "open" or state == "catchup"
		if canOpen then
			-- Today's door: a glow behind it, a wiggle and a shine until it's opened. (No pulse in
			-- size: its number jumped between pixel sizes, see Ui.shine.)
			local glow = Ui.new("Frame", { Name = "Glow", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.47), Size = UDim2.new(1, 10, 1, 6), BackgroundColor3 = Color3.fromHex("#ffd23f"), BackgroundTransparency = 0.5, ZIndex = -12, Parent = cell }, { Ui.corner(20) })
			Ui.shine(face, 2)
			Motion.loop(face, function(t: number)
				local k = t % 2.2
				face.Rotation = if k < 0.5 then 6 * math.sin(k * 25) * (1 - k / 0.5) else 0
				glow.BackgroundTransparency = 0.45 + 0.25 * math.sin(t * 3)
				pic.Rotation = 8 * math.sin(t * 3.2)
			end)
		end

		face.Activated:Connect(function()
			if canOpen then
				if busy then
					return
				end
				busy = true
				local ok, got = Remote.social("advent", day, true)
				busy = false
				if not overlay.Parent then
					return
				end
				if ok and type(got) == "table" then
					reveal({ day }, got, { face })
				else
					UIMotion.shake(cell)
					ctx.toast(WHY[got] or "That didn't work. Try again.")
				end
			elseif state == "claimed" then
				UIMotion.bump(face)
				ctx.toast(`Day {day}: {Shared.describe(gift, level)}`)
			elseif state == "missed" then
				UIMotion.shake(cell)
				ctx.toast(`Day {day} has passed: it was {Shared.describe(gift, level)}`)
			else
				UIMotion.shake(cell)
				ctx.toast(if today <= 0 then "The calendar opens in December" else `Day {day} opens {if day - today == 1 then "tomorrow" else `in {day - today} days`}!`)
			end
		end)
		-- Doors pop in one after another when the menu opens.
		if first and Motion.live() then
			local s = Motion.scaleOf(face)
			s.Scale = 0.2
			ribbon.Visible = false
			task.delay(0.08 + 0.025 * day, function()
				if face.Parent then
					ribbon.Visible = true
					Motion.tween(s, 0.32, { Scale = 1 }, "Back")
				end
			end)
		end
	end

	redraw = function(first: boolean?)
		local year, today = Shared.today(serverNow())
		local have = claimed()
		local n = Shared.count(have)
		Ui.setText(dayText, if today <= 0 then "🎄 Coming in December" elseif today > Shared.LAST then "🎄 Merry Christmas!" else `🎄 Day {today} of {Shared.LAST}`)
		barFill.Size = UDim2.fromScale(math.clamp(n / Shared.CHAMPION, if n > 0 then 0.06 else 0, 1), 1)
		-- (Short, so it fits the bar on a phone held upright: the title shows once it's earned.)
		Ui.setText(barText, if n >= Shared.CHAMPION then `🏆 {Shared.TITLE}!` else `🏆 {n} / {Shared.CHAMPION}`)
		for day = Shared.FIRST, Shared.LAST do
			drawDoor(day, Shared.state(day, year, today, have), today, first == true)
		end
		local waiting = Shared.waiting(year, today, have)
		allRow.Visible = waiting >= 2
		if allRow.Visible and allText then
			Ui.setText(allText, `🎁 Open All ({waiting})`)
		end
		local top = if allRow.Visible then 146 else 92
		list.Position = UDim2.fromOffset(0, top)
		list.Size = UDim2.new(1, 0, 1, -top)
	end

	-- ── The gift popping out ─────────────────────────────────────────────────────────────────
	-- One door (days = { day }) or Open All (every door just opened, one card adding them up).
	reveal = function(days: { number }, got: any, froms: { GuiObject })
		local many = #days > 1
		local day = days[1]
		local gift = Shared.GIFTS[day]
		local isBig = false
		local gifts = {}
		for _, d in days do
			isBig = isBig or Shared.GIFTS[d].big == true
			table.insert(gifts, Shared.GIFTS[d])
		end
		local at = Juice.centerOf(froms[1])
		-- The doors swing open (squash flat on their hinges), then the card pops.
		-- Paper tearing, then sleigh bells (Sounds/Sfx advent-open).
		UIMotion.playSfx("advent-open")
		if Motion.live() then
			for _, from in froms do
				Motion.tween(Motion.scaleOf(from), 0.18, { Scale = 1.18 }, "Quad")
			end
			task.wait(0.16)
			for _, from in froms do
				if from.Parent then
					Motion.tween(from, 0.2, { Rotation = -14 }, "Back")
					Motion.tween(Motion.scaleOf(from), 0.2, { Scale = 0.05 }, "Back", "In")
				end
			end
			task.wait(0.2)
		end
		if not overlay.Parent then
			return
		end
		if many then
			for i, from in froms do
				if i <= 6 and from.Parent then
					Juice.confetti(Juice.centerOf(from), { count = 18, power = 0.6 })
				end
			end
		end
		Juice.confetti(if many then Juice.centerOf(sheet) else at, { count = if isBig or many then 60 else 36, power = 0.8 })
		if isBig then
			Juice.celebrate(if table.find(days, Shared.LAST) then 3 else 2)
			UIMotion.playSfx("reward")
		end

		local dim = Ui.new("TextButton", { Name = "Reveal", Text = "", AutoButtonColor = false, Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromHex("#0a1630"), BackgroundTransparency = 0.35, ZIndex = 40, Parent = sheet })
		dim:SetAttribute("NoMotion", true)
		dim:SetAttribute("SinkTaps", true)
		Ui.corner(24).Parent = dim
		-- Each part of the gift, with the exact thing it is (kind picks its picture: RewardPic). Worked
		-- out here from the days, so the pictures always match the words.
		local items = if many then Shared.itemsAll(gifts, level) else Shared.items(gift, level)
		local n = math.max(1, #items)
		-- The card, sized round its rows: the banner straddles its top edge, the main prize under it,
		-- one row per part, then Collect. Rows get shorter when Open All adds up many parts, so the
		-- whole card (banner included) always fits inside the menu, on a phone too.
		local W = 380
		local TOP = 140 -- first row's top (banner overhang + main picture)
		local GAP = 8
		local BOTTOM = 18 + 52 + 18 -- Collect and the margins round it
		local hudScale = 1
		local rootScale = ctx.gui:FindFirstChildOfClass("UIScale")
		if rootScale and rootScale.Scale > 0 then
			hudScale = rootScale.Scale
		end
		-- The menu's height in the HUD's units (the dim covers the sheet): measured, or worked out from
		-- the screen as Ui.panel sizes the sheet (40 round it, at most 700) where nothing is laid out yet.
		local root = ctx.gui :: any
		local room = if sheet.AbsoluteSize.Y > 1
			then sheet.AbsoluteSize.Y / hudScale
			else math.min(700, (if root.Size.Y.Offset > 0 then root.Size.Y.Offset else 800) - 40)
		local function rowFor(top: number): number
			-- (Above the card: the banner's half, the face's 6 lift and its outline, 31; below: the soft
			-- shadow, 8; and 16 clear of the menu's edge each way.)
			return math.floor((room - 31 - 8 - 32 - top - BOTTOM) / n) - GAP
		end
		-- (Tight, as Open All on a phone held sideways: a smaller main picture makes room for the rows.)
		local bigSize, bigY = 84, 82
		if rowFor(TOP) < 36 then
			TOP, bigSize, bigY = 116, 62, 70
		end
		local rowH = math.clamp(rowFor(TOP), 30, 46)
		local cardH = TOP + n * (rowH + GAP) - GAP + BOTTOM
		-- Light rays turning behind the gift, centred on the main picture.
		local rays = Ui.new("Frame", { Name = "Rays", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 12 - cardH / 2 + bigY - 6), Size = UDim2.fromOffset(340, 340), BackgroundTransparency = 1, ZIndex = 41, Parent = dim })
		for i = 0, 11 do
			Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0, 26, 1, 0), Rotation = i * 15, BackgroundColor3 = Color3.fromHex(if i % 2 == 0 then "#ffe066" else "#ffffff"), BackgroundTransparency = 0.72, BorderSizePixel = 0, ZIndex = 41, Parent = rays }, {
				Ui.new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) }) }),
			})
		end
		-- (Centred in the menu, nudged down by about half the banner's overhang so the pair sits in the middle.)
		local card, cardFace = Ui.shadowed({ Name = "Card", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 12), Size = UDim2.fromOffset(W, cardH), ZIndex = 42, Parent = dim }, { radius = 22, stroke = 3, drop = 6, soft = 8, colors = "white", baseColor = Color3.fromHex("#2b5cb5"), class = "Frame" })
		local banner = Ui.new("Frame", { Name = "Banner", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 0), Size = UDim2.new(1, -40, 0, 44), BackgroundColor3 = Ui.WHITE, ZIndex = 45, Parent = cardFace }, {
			Ui.corner(14),
			Ui.gradient("#e8453c", "#a3121f"),
			Ui.stroke(3, Color3.fromHex("#5a0610")),
		})
		Ui.text({ Name = "Title", Text = if many then `🎄 {#days} GIFTS! 🎄` elseif gift.big then `⭐ DAY {day} GIFT ⭐` else `DAY {day} GIFT`, TextSize = 24, Stroke = 2.5, StrokeColor = Color3.fromHex("#5a0610"), Shadow = 2, Size = UDim2.fromScale(1, 1), ZIndex = 46, Parent = banner })
		-- The main prize, big: the exact item (the crate itself, the potion, the gems), not a symbol.
		local first = items[1]
		local big = RewardPic.draw(if first then first.kind or "" else "", if first then first.icon else "🎁", cardFace, bigSize, UDim2.new(0.5, 0, 0, bigY), 44)
		big.Name = "Icon"
		local rows = {}
		for i, it in items do
			local row = Ui.new("Frame", { Name = `Item{i}`, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, TOP + (i - 1) * (rowH + GAP) + rowH / 2), Size = UDim2.new(1, -40, 0, rowH), BackgroundColor3 = Color3.fromHex("#fff8e1"), ZIndex = 43, Parent = cardFace }, {
				Ui.corner(12),
				Ui.stroke(2, Color3.fromHex("#ffd23f")),
			})
			-- Its picture and words side by side, the pair centred in the row.
			local textSize = if rowH < 40 then 19 else 21
			local picSize = rowH - 10
			local words = Ui.translate(it.text)
			local textW = math.min(W - 40 - 24 - picSize - 8, math.ceil(Ui.textWidth(words, textSize)) + 4)
			local groupW = picSize + 8 + textW
			RewardPic.draw(it.kind or "", it.icon, row, picSize, UDim2.new(0.5, -groupW / 2 + picSize / 2, 0.5, 0), 44)
			Ui.text({ Name = "Words", Text = it.text, TextSize = textSize, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0.5, -groupW / 2 + picSize + 8, 0.5, 0), Size = UDim2.fromOffset(textW, rowH), ZIndex = 44, Parent = row })
			table.insert(rows, row)
		end
		local shownAt = os.clock()
		local done = false
		local function finish()
			if done then
				return
			end
			done = true
			if Motion.live() then
				Motion.tween(Motion.scaleOf(card), 0.16, { Scale = 0.6 }, "Back", "In")
				task.wait(0.15)
			end
			dim:Destroy()
			redraw()
			-- Bring the new state's doors in with a pop.
			for _, d in days do
				local cell = tiles[d]
				local door = cell and cell:FindFirstChild("Door", true)
				if door and door:IsA("GuiObject") then
					Motion.pop(door, 0.35, 0.4)
					Juice.sparkles(door)
				end
			end
		end
		local _collect, collectFace = Ui.buy({ Name = "Collect", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -18), Size = UDim2.fromOffset(220, 52), ZIndex = 44, Parent = cardFace }, "Collect!", "green", finish, 24)
		Ui.caps(collectFace, "Collect!")
		-- Tapping round the card collects too, but not the second click of the one that opened the
		-- door (it skipped the card before it was seen).
		dim.Activated:Connect(function()
			if os.clock() - shownAt >= 0.6 then
				finish()
			end
		end)
		-- Motion: the card bounces in, the main prize drops in and bobs, the rows pop in one by one
		-- where they stand (nothing slides in from the side: on Kegan's Mac a row that slid in stayed
		-- stuck off-centre, 2026-12-14).
		if Motion.live() then
			Motion.pop(card, 0.42, 0.3)
			local bs = Motion.scaleOf(big)
			bs.Scale = 0
			task.delay(0.12, function()
				Motion.tween(bs, 0.45, { Scale = 1 }, "Back")
			end)
			for i, row in rows do
				local rs = Motion.scaleOf(row)
				rs.Scale = 0
				task.delay(0.22 + 0.09 * i, function()
					if row.Parent then
						Motion.tween(rs, 0.28, { Scale = 1 }, "Back")
						Juice.sparkles(row, { quiet = i > 1 })
					end
				end)
			end
			-- Whatever happens to a tween, every part is full size once the card has landed.
			task.delay(0.6 + 0.09 * #rows, function()
				for _, row in rows do
					if row.Parent then
						Motion.scaleOf(row).Scale = 1
					end
				end
				if big.Parent then
					bs.Scale = 1
				end
			end)
			Motion.loop(rays, function(t: number)
				rays.Rotation = t * 22
			end)
		end
	end

	-- Open All: one tap opens every waiting door (the server marks them all at once).
	local _, allFace = Ui.buy({ Name = "OpenAll", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(260, 46), Parent = allRow }, "🎁 Open All", "green", function()
		if busy then
			return
		end
		local year, today = Shared.today(serverNow())
		local have = claimed()
		local froms = {}
		for d = Shared.FIRST, Shared.LAST do
			if Shared.canOpen(d, year, today, have) then
				local door = tiles[d] and tiles[d]:FindFirstChild("Door", true)
				if door and door:IsA("GuiObject") then
					table.insert(froms, door)
				end
			end
		end
		busy = true
		local ok, got = Remote.social("adventAll", nil, true)
		busy = false
		if not overlay.Parent then
			return
		end
		if ok and type(got) == "table" and type(got.days) == "table" and #got.days > 0 then
			-- Only the doors the server actually opened swing open.
			local opened = {}
			for _, d in got.days do
				local door = tiles[d] and tiles[d]:FindFirstChild("Door", true)
				if door and door:IsA("GuiObject") then
					table.insert(opened, door)
				end
			end
			reveal(got.days, got, if #opened > 0 then opened else froms)
		else
			UIMotion.shake(allRow)
			ctx.toast(if got == "none" then "Nothing to open right now" else WHY[got] or "That didn't work. Try again.")
		end
	end, 22)
	allText = allFace:FindFirstChild("Label", true) :: any

	-- The doors pop in one by one as the menu opens.
	redraw(true)
	-- (For the preview harness: the gift card for a day, as if just opened.)
	Advent.preview = function(day: number)
		local cell = tiles[day]
		reveal({ day }, { items = Shared.items(Shared.GIFTS[day], level) }, { (cell and cell:FindFirstChild("Door", true) or cell) :: any })
	end
	-- (And the Open All card for these days.)
	Advent.previewAll = function(days: { number })
		local froms = {}
		for _, d in days do
			local cell = tiles[d]
			table.insert(froms, (cell and cell:FindFirstChild("Door", true) or cell) :: any)
		end
		reveal(days, {}, froms)
	end
	-- Scroll today's door into view on small screens.
	task.defer(pcall, function()
		local _, today = Shared.today(serverNow())
		local cell = tiles[math.clamp(today, Shared.FIRST, Shared.LAST)]
		if cell and list.AbsoluteWindowSize.Y > 0 then
			local y = cell.AbsolutePosition.Y - list.AbsolutePosition.Y + list.CanvasPosition.Y
			list.CanvasPosition = Vector2.new(0, math.max(0, y - list.AbsoluteWindowSize.Y / 2 + cell.AbsoluteSize.Y / 2))
		end
	end)

	-- The countdown, and a redraw when the day turns or the doors change (another server).
	local lastDay = select(2, Shared.today(serverNow()))
	Motion.loop(clockText, function()
		local t = serverNow()
		local _, today = Shared.today(t)
		Ui.setText(clockText, if today >= Shared.LAST then "That's all!" else hms(Shared.untilNext(t)))
		if today ~= lastDay then
			lastDay = today
			redraw()
		end
	end)
	local conn = me:GetAttributeChangedSignal("Advent"):Connect(function()
		if not busy and not overlay:FindFirstChild("Reveal", true) then
			redraw()
		end
	end)
	overlay.Destroying:Connect(function()
		conn:Disconnect()
	end)
	return overlay
end

-- The 🎄 button in the top-right row (December only), with a badge and a wiggle while a door waits.
function Advent.hudButton(row: Instance, ctx: any): (any) -> ()
	local slot, face, icon = Ui.hudTile(row, "Advent", Advent.hudOrder, "🎄", function()
		ctx.open("advent")
	end)
	slot.Visible = false
	local tree = icon :: TextLabel
	local badge, badgeText = Ui.badge(face)
	local waiting = 0
	Motion.loop(face, function(t: number)
		local k = t % 3
		tree.Rotation = if waiting > 0 and k < 0.6 then 14 * math.sin(k * 22) * (1 - k / 0.6) else 0
	end)
	return function(s: any)
		if type(s.level) == "number" then
			level = s.level
		end
		local t = serverNow()
		local year, today = Shared.today(t)
		local loaded = me:GetAttribute("Advent") ~= nil
		slot.Visible = today > 0 and loaded and (s.tutorial or 99) >= require(ReplicatedStorage.Shared.Tutorial).DONE
		waiting = if slot.Visible then Shared.waiting(year, today, claimed()) else 0
		badge.Visible = waiting > 0
		Ui.setText(badgeText, tostring(waiting))
	end
end

return Advent
