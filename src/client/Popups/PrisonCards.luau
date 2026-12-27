--!strict
-- Blackgull Prison's cards (shared/Prison): the record cards found in Cell Block C, all on one page, and
-- the letters scratched on Vane's wall, tapped to spell what the pipes are knocking. client/PrisonBlock
-- opens them.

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
	local W, H = 560, 552
	local overlay, face = Puzzle.card(ctx, W, H)
	Kit.title(face, "What are they knocking?", 14, 28)
	local got = typed or ""
	local waiting = false
	local line: any
	local slots = Ui.new("Frame", { Name = "Slots", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 58), Size = UDim2.new(1, 0, 0, 54), Parent = face })
	local function draw()
		slots:ClearAllChildren()
		local size, gap = 48, 8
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
	local x0, y0 = (W - (KEY * 5 + GAP * 4)) / 2, 142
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
	line = Ui.text({ Name = "Line", Text = "", Body = true, TextSize = 20, TextColor3 = INK, Position = UDim2.fromOffset(20, 458), Size = UDim2.new(1, -40, 0, 26), Parent = face })
	Kit.buttons(face, H - 62, { { text = "Close", kind = "grey", go = close }, { text = "Clear", kind = "red", go = function()
		if not waiting then
			got = ""
			draw()
		end
	end } })
	draw()
end

-- ---- For client/PrisonBlock ----------------------------------------------------------------------------------

function PrisonCards.cards(found: { [number]: boolean })
	if saved and not showing then
		PrisonCards.records(saved, found, Players.LocalPlayer.UserId)
	end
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

function PrisonCards.start(ctx: any)
	saved = ctx
end

return PrisonCards
