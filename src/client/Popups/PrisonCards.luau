--!strict
-- Blackgull Prison's cards (shared/Prison): the record cards found in Cell Block C, all on one page, and
-- the letters scratched on Vane's wall, tapped to spell what the pipes are knocking (client/PrisonBlock
-- opens them); the Plate Shop's press line and the Lockdown gates' dials (client/PrisonDeep).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Prison = require(Shared:WaitForChild("Prison")) :: any

local Ui = require(script.Parent.Parent.Ui)
local Kit = require(script.Parent.Kit)
local Puzzle = require(script.Parent.StarCircle) :: any
local Sfx = require(script.Parent.Parent.Sounds.Sfx) :: any

local PrisonCards = {}

local INK = Puzzle.INK
local PAPER, LINE = Color3.fromHex("#fbf1d6"), Color3.fromHex("#c9b27a")
local saved: any = nil
local showing: (() -> ())? = nil -- shuts the card that's up

local function shut(overlay: Instance): () -> ()
	local closed = false
	local function close()
		if not closed then
			closed = true
			showing = nil
			Kit.dismiss(overlay :: any)
		end
	end
	showing = close
	return close
end

-- found: which of the three have been picked up. userId: for previews.
function PrisonCards.records(ctx: any, found: { [number]: boolean }, userId: number)
	local W, H = 580, 446
	local overlay, face = Puzzle.card(ctx, W, H)
	Kit.title(face, "Inmate 313", 14, 30)
	local n = 0
	for i, c in Prison.cards(userId) do
		local y = 64 + (i - 1) * 104
		local got = found[i] == true
		n += if got then 1 else 0
		local p = Ui.new("Frame", { Name = `Card{i}`, Position = UDim2.fromOffset(28, y), Size = UDim2.new(1, -56, 0, 92), BackgroundColor3 = if got then PAPER else Color3.fromHex("#e4d6b2"), Parent = face }, { Ui.corner(12), Ui.stroke(2, LINE) })
		Ui.new("Frame", { Name = "Tab", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 16, 0.5, 0), Size = UDim2.fromOffset(52, 52), BackgroundColor3 = if got then Color3.fromHex("#c43f3a") else Color3.fromHex("#b5a47c"), Parent = p }, { Ui.corner(10), Ui.stroke(2, INK) })
		Ui.text({ Text = tostring(i), TextSize = 30, Position = UDim2.new(0, 16, 0.5, -26), Size = UDim2.fromOffset(52, 52), ZIndex = 3, Parent = p })
		Ui.text({ Text = if got then c.text else "Still to find", Body = true, TextSize = 21, TextColor3 = if got then INK else Color3.fromHex("#7d7050"), TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(84, 8), Size = UDim2.new(1, -100, 1, -16), Parent = p })
	end
	local close = shut(overlay)
	Kit.buttons(face, H - 62, { { text = if n == 3 then "Find the cell!" else "Got it", kind = "green", go = close } })
end

local reply: ((string) -> ())? = nil
-- typed: what's been tapped already, for previews.
function PrisonCards.letters(ctx: any, word: string, ask: ((string, string?) -> ())?, typed: string?)
	local W, H = 560, 568
	local overlay, face = Puzzle.card(ctx, W, H)
	Kit.title(face, "What are they knocking?", 14, 28)
	local got = typed or ""
	local waiting = false
	local line: any
	local slots = Ui.new("Frame", { Name = "Slots", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 54), Size = UDim2.new(1, 0, 0, 54), Parent = face })
	local function draw()
		slots:ClearAllChildren()
		-- (Over the grid's own columns.)
		local size, gap = 48, 16
		local x0 = (W - (#word * size + (#word - 1) * gap)) / 2
		for i = 1, #word do
			local c = string.sub(got, i, i)
			local s = Ui.new("Frame", { Name = `Slot{i}`, Position = UDim2.fromOffset(x0 + (i - 1) * (size + gap), 0), Size = UDim2.fromOffset(size, 52), BackgroundColor3 = if c ~= "" then Color3.new(1, 1, 1) else Color3.fromHex("#e4d6b2"), Parent = slots }, { Ui.corner(10), Ui.stroke(2.5, INK) })
			if c ~= "" then
				Ui.text({ Text = c, TextSize = 32, TextColor3 = INK, Stroke = 0, Size = UDim2.fromScale(1, 1), Parent = s })
			end
		end
	end
	local close = shut(overlay)
	reply = function(result: string)
		waiting = false
		if result == "open" then
			close()
		else
			got = ""
			draw()
			line.Text = "That's not it. Listen again!"
			pcall(Sfx.error)
		end
	end
	local KEY, GAP = 56, 8
	local x0, y0 = (W - (KEY * 5 + GAP * 4)) / 2, 154
	for row, letters in Prison.GRID do
		-- (Its number at the left, each column's over the top: the first count, then the second.)
		Ui.text({ Text = tostring(row), TextSize = 24, TextColor3 = Color3.fromHex("#c43f3a"), Stroke = 0, Position = UDim2.fromOffset(x0 - 44, y0 + (row - 1) * (KEY + GAP)), Size = UDim2.fromOffset(34, KEY), Parent = face })
		Ui.text({ Text = tostring(row), TextSize = 24, TextColor3 = Color3.fromHex("#2f6fa8"), Stroke = 0, Position = UDim2.fromOffset(x0 + (row - 1) * (KEY + GAP), y0 - 28), Size = UDim2.fromOffset(KEY, 26), Parent = face })
		for col = 1, 5 do
			local c = string.sub(letters, col, col)
			local b = Ui.new("TextButton", { Name = `Key{c}`, Text = "", AutoButtonColor = false, Position = UDim2.fromOffset(x0 + (col - 1) * (KEY + GAP), y0 + (row - 1) * (KEY + GAP)), Size = UDim2.fromOffset(KEY, KEY), BackgroundColor3 = PAPER, Parent = face }, { Ui.corner(12), Ui.stroke(2.5, INK) })
			Ui.text({ Text = c, TextSize = 30, TextColor3 = INK, Stroke = 0, Size = UDim2.fromScale(1, 1), Parent = b });
			(b :: TextButton).Activated:Connect(function()
				if waiting or #got >= #word then
					return
				end
				pcall(Sfx.click)
				got ..= c
				line.Text = ""
				draw()
				if #got == #word and ask then
					waiting = true
					ask("word", got)
					task.delay(2, function()
						waiting = false
					end)
				end
			end)
		end
	end
	line = Ui.text({ Name = "Line", Text = "", Body = true, TextSize = 20, TextColor3 = INK, Position = UDim2.fromOffset(20, 474), Size = UDim2.new(1, -40, 0, 26), Parent = face })
	Kit.buttons(face, H - 62, { { text = "Close", kind = "grey", go = close }, { text = "Clear", kind = "red", go = function()
		if not waiting then
			got = ""
			draw()
		end
	end } })
	draw()
end

-- ---- The press line ------------------------------------------------------------------------------------------

local plate: { reply: (string) -> () }? = nil
local STEEL = Color3.fromHex("#aebbc6")
-- A sheet of metal drawn in a frame: flat, folded double, stamped, and what's cut away.
local function drawSheet(into: GuiObject, sheet: { { number } }, size: number)
	into:ClearAllChildren()
	local h, w = #sheet, #sheet[1]
	local cell = math.floor(size / 4)
	local x0, y0 = math.floor((size - w * cell) / 2), math.floor((size - h * cell) / 2)
	for i, row in sheet do
		for j, c in row do
			local f = Ui.new("Frame", {
				Name = `Cell{i}{j}`,
				Position = UDim2.fromOffset(x0 + (j - 1) * cell + 2, y0 + (i - 1) * cell + 2),
				Size = UDim2.fromOffset(cell - 4, cell - 4),
				BackgroundColor3 = if c == 0 then Color3.fromHex("#e4d6b2") elseif c == 2 then Color3.fromHex("#5f7686") else STEEL,
				BackgroundTransparency = if c == 0 then 0.55 else 0,
				Parent = into,
			}, { Ui.corner(6) })
			if c > 0 then
				Ui.stroke(2, INK).Parent = f
			end
			if c == 2 then
				-- (A fold: a pale edge down the middle.)
				Ui.new("Frame", { Name = "Fold", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0, 4, 0.72, 0), BackgroundColor3 = Color3.fromHex("#dbe6ee"), Parent = f }, { Ui.corner(2) })
			elseif c == 3 then
				Ui.new("Frame", { Name = "Stamp", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.56, 0.56), BackgroundColor3 = Color3.fromHex("#58ad64"), Parent = f }, { Ui.corner(20), Ui.stroke(2, INK) })
			end
		end
	end
end

-- made: how many of Vane's three panels are pressed. order: the presses to begin with, for previews.
function PrisonCards.plates(ctx: any, userId: number, made: number, ask: ((string, string?) -> ())?, order: { number }?, ran: boolean?)
	local W, H = 660, 560
	local overlay, face = Puzzle.card(ctx, W, H)
	Kit.title(face, "Press Vane's panels", 12, 28)
	local panel = math.min(made + 1, #Prison.PANELS)
	local list = order or { 1, 2, 3, 4 }
	local picked: number? = nil
	local busy = false
	-- Which panel: three chips across the top.
	local chips = Ui.new("Frame", { Name = "Chips", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 56), Size = UDim2.new(1, 0, 0, 34), Parent = face })
	local SIDE = 180
	local function pane(name: string, x: number): Frame
		Ui.text({ Name = name .. "Name", Text = name, TextSize = 22, TextColor3 = INK, Stroke = 0, Position = UDim2.fromOffset(x, 100), Size = UDim2.fromOffset(SIDE, 26), Parent = face })
		local f = Ui.new("Frame", { Name = name, Position = UDim2.fromOffset(x, 130), Size = UDim2.fromOffset(SIDE, SIDE), BackgroundColor3 = PAPER, Parent = face }, { Ui.corner(14), Ui.stroke(2.5, INK) })
		return Ui.new("Frame", { Name = "In", BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 12), Size = UDim2.fromOffset(SIDE - 24, SIDE - 24), Parent = f }) :: Frame
	end
	local want = pane("Vane's sketch", 96)
	local have = pane("Your panel", W - 96 - SIDE)
	local presses = Ui.new("Frame", { Name = "Presses", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 330), Size = UDim2.new(1, 0, 0, 122), Parent = face })
	local line: any = nil
	local TILE, GAP = 138, 14
	local x0 = (W - TILE * 4 - GAP * 3) / 2
	local draw: () -> ()
	local function drawChips()
		chips:ClearAllChildren()
		for i, p in Prison.PANELS do
			local done, on = i <= made, i == panel and i > made
			local c = Ui.new("Frame", { Name = p.name, Position = UDim2.fromOffset(W / 2 + (i - 2) * 132 - 60, 0), Size = UDim2.fromOffset(120, 32), BackgroundColor3 = if done then Color3.fromHex("#58ad64") elseif on then Color3.fromHex("#e0a23a") else Color3.fromHex("#b5a47c"), Parent = chips }, { Ui.corner(16), Ui.stroke(2, INK) })
			Ui.text({ Text = p.name, TextSize = 19, Size = UDim2.fromScale(1, 1), Parent = c })
		end
	end
	function draw()
		presses:ClearAllChildren()
		for i, k in list do
			local P = Prison.PRESSES[k]
			local b = Ui.new("TextButton", { Name = `Press{i}`, Text = "", AutoButtonColor = false, Position = UDim2.fromOffset(x0 + (i - 1) * (TILE + GAP), if picked == i then 0 else 8), Size = UDim2.fromOffset(TILE, 108), BackgroundColor3 = Color3.fromHex(P.colour), Parent = presses }, { Ui.corner(14), Ui.stroke(if picked == i then 5 else 2.5, if picked == i then Color3.new(1, 1, 1) else INK) })
			Ui.text({ Name = "Name", Text = P.name, TextSize = 28, Position = UDim2.fromOffset(0, 8), Size = UDim2.new(1, 0, 0, 34), Parent = b })
			Ui.text({ Name = "Says", Text = P.says, Body = true, TextSize = 17, TextWrapped = true, Position = UDim2.fromOffset(8, 42), Size = UDim2.new(1, -16, 0, 60), Parent = b });
			(b :: TextButton).Activated:Connect(function()
				if busy then
					return
				end
				pcall(Sfx.click)
				if picked and picked ~= i then
					list[picked], list[i] = list[i], list[picked]
					picked = nil
				else
					picked = if picked == i then nil else i
				end
				line.Text = if picked then "Tap another press to swap them" else ""
				draw()
			end)
		end
	end
	local function fresh()
		drawChips()
		drawSheet(want, Prison.sketch(userId, panel), SIDE - 24)
		drawSheet(have, Prison.sheet(panel), SIDE - 24)
	end
	line = Ui.text({ Name = "Line", Text = "Swap the presses, then run the line", Body = true, TextSize = 20, TextColor3 = INK, Position = UDim2.fromOffset(20, 460), Size = UDim2.new(1, -40, 0, 26), Parent = face })
	local close0 = shut(overlay)
	local function close()
		plate = nil
		close0()
	end
	plate = {
		reply = function(result: string)
			busy = false
			if result == "open" then
				made = #Prison.PANELS
				drawChips()
				task.delay(0.9, close)
			elseif result == "made" then
				made += 1
				panel = math.min(made + 1, #Prison.PANELS)
				pcall(Sfx.sparkle)
				line.Text = "That's it! Now the next one"
				task.delay(0.9, function()
					if overlay.Parent and plate then
						fresh()
					end
				end)
			else
				pcall(Sfx.error)
				line.Text = "Not the shape on the sketch. Try another order"
			end
		end,
	}
	local function run()
		if busy or made >= #Prison.PANELS then
			return
		end
		busy, picked = true, nil
		draw()
		task.spawn(function()
			local sheet = Prison.sheet(panel)
			drawSheet(have, sheet, SIDE - 24)
			local text = ""
			for i, k in list do
				task.wait(0.55)
				if not overlay.Parent then
					return
				end
				sheet = Prison.work(sheet, Prison.PRESSES[k].id)
				drawSheet(have, sheet, SIDE - 24)
				line.Text = Prison.PRESSES[k].says
				pcall(Sfx.play, "rescue-clunk", { speed = 0.8 + i * 0.07, volume = 0.45 })
				text ..= tostring(k)
			end
			task.wait(0.35)
			if ask and overlay.Parent then
				ask("plate", `{panel}|{text}`)
			end
			task.delay(2.5, function()
				busy = false
			end)
		end)
	end
	Kit.buttons(face, H - 62, { { text = "Close", kind = "grey", go = close }, { text = "Run the line", kind = "green", go = run } })
	fresh()
	draw()
	if ran then
		drawSheet(have, Prison.pressed(panel, list), SIDE - 24)
	end
end

-- ---- The four gates' dials -----------------------------------------------------------------------------------

export type Dials = { dials: { number }, times: { number }?, practise: () -> (), changed: (() -> ())? }
function PrisonCards.gates(ctx: any, d: Dials)
	local W, H = 640, 410
	local overlay, face = Puzzle.card(ctx, W, H)
	Kit.title(face, "Set the gates", 12, 30)
	local close = shut(overlay)
	Ui.text({ Name = "Line", Text = if d.times then "Each gate opens at its time, for a moment only" else "Practice first to see how long your run takes", Body = true, TextSize = 20, TextColor3 = INK, Position = UDim2.fromOffset(16, 54), Size = UDim2.new(1, -32, 0, 26), Parent = face })
	local TILE, GAP = 136, 12
	local x0 = (W - TILE * 4 - GAP * 3) / 2
	for i = 1, Prison.LOCK.gates do
		local t = Ui.new("Frame", { Name = `Gate{i}`, Position = UDim2.fromOffset(x0 + (i - 1) * (TILE + GAP), 92), Size = UDim2.fromOffset(TILE, 236), BackgroundColor3 = PAPER, Parent = face }, { Ui.corner(16), Ui.stroke(2.5, INK) })
		Ui.text({ Text = `Gate {i}`, TextSize = 22, TextColor3 = INK, Stroke = 0, Position = UDim2.fromOffset(0, 8), Size = UDim2.new(1, 0, 0, 26), Parent = t })
		local lcd = Ui.new("Frame", { Name = "Dial", Position = UDim2.fromOffset(14, 40), Size = UDim2.new(1, -28, 0, 60), BackgroundColor3 = Color3.fromHex("#1d2a36"), Parent = t }, { Ui.corner(10), Ui.stroke(2, INK) })
		local value = Ui.text({ Name = "Value", Text = "", TextSize = 36, TextColor3 = Color3.fromHex("#ffd37a"), Stroke = 0, Size = UDim2.fromScale(1, 1), Parent = lcd })
		local function show()
			value.Text = string.format("%.1f", d.dials[i])
		end
		show()
		-- (Held down, it keeps turning, faster and faster.)
		for _, s in { -1, 1 } do
			local b = Ui.new("TextButton", { Name = if s < 0 then "Less" else "More", Text = "", AutoButtonColor = false, Position = UDim2.new(0.5, if s < 0 then -56 else 4, 0, 110), Size = UDim2.fromOffset(52, 52), BackgroundColor3 = Color3.fromHex(if s < 0 then "#e0574f" else "#58ad64"), Parent = t }, { Ui.corner(12), Ui.stroke(2.5, INK) }) :: TextButton
			Ui.text({ Text = if s < 0 then "-" else "+", TextSize = 36, Size = UDim2.fromScale(1, 1), Parent = b })
			local held = 0
			local function turn()
				d.dials[i] = Prison.dial(d.dials[i] + s * Prison.LOCK.step)
				show()
				if d.changed then
					d.changed()
				end
				pcall(Sfx.click)
			end
			b.MouseButton1Down:Connect(function()
				held += 1
				local mine = held
				turn()
				task.spawn(function()
					task.wait(0.4)
					local gap = 0.14
					while held == mine and overlay.Parent and not (showing == nil) do
						turn()
						task.wait(gap)
						gap = math.max(0.04, gap * 0.9)
					end
				end)
			end)
			local function up()
				held += 1
			end
			b.MouseButton1Up:Connect(up)
			b.MouseLeave:Connect(up)
		end
		local mine = d.times and d.times[i]
		Ui.text({ Name = "Yours", Text = "You got here", Body = true, TextSize = 18, TextColor3 = INK, TextTransparency = if mine then 0 else 0.5, Position = UDim2.fromOffset(2, 172), Size = UDim2.new(1, -4, 0, 20), Parent = t })
		Ui.text({ Name = "Time", Text = if mine then string.format("%.1f", mine) else "?", TextSize = 28, TextColor3 = Color3.fromHex(if mine then "#2f7d46" else "#a08d60"), Stroke = 0, Position = UDim2.fromOffset(0, 192), Size = UDim2.new(1, 0, 0, 34), Parent = t })
	end
	Kit.buttons(face, H - 62, { { text = "Practice", kind = "garage", go = function()
		close()
		d.practise()
	end }, { text = "Done", kind = "green", go = close } })
end

-- ---- For client/PrisonBlock and PrisonDeep ---------------------------------------------------------------------

function PrisonCards.cards(found: { [number]: boolean })
	if saved and not showing then
		PrisonCards.records(saved, found, Players.LocalPlayer.UserId)
	end
end
-- Is one of these cards up? (Officer Hargreave doesn't catch anyone reading.)
function PrisonCards.up(): boolean
	return showing ~= nil
end
function PrisonCards.word(word: string, ask: (string, string?) -> ())
	if saved and not showing then
		PrisonCards.letters(saved, word, ask)
	end
end
function PrisonCards.answer(result: string)
	if showing and reply then
		reply(result)
	end
end

function PrisonCards.press(made: number, ask: (string, string?) -> ())
	if saved and not showing then
		PrisonCards.plates(saved, Players.LocalPlayer.UserId, made, ask)
	end
end
function PrisonCards.pressed(result: string)
	if showing and plate then
		plate.reply(result)
	end
end
function PrisonCards.dials(d: Dials)
	if saved and not showing then
		PrisonCards.gates(saved, d)
	end
end

function PrisonCards.start(ctx: any)
	saved = ctx
end

return PrisonCards
