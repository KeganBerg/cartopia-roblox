--!strict
-- What's inside a bubble over the town (client/Jobs, RescueBadge, VisitorCar, Popups/FlatBadge,
-- ArcadeBadge, Visit): an icon, then a bar or a picture if it has one, then words, as one group in
-- the middle of the white. The icon and the words are separate pieces, each placed by what's drawn:
-- written in one line ("🔍 Find cars") Roblox sets the words about a pixel lower than the icon, and
-- the timer's stopwatch sat low against its bar (Kegan, 2026-12-29: "Alignment audit").

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Icons = require(script.Parent.Icons)
local Translate = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Translate")) :: any
local Ui = require(script.Parent.Ui)

local BubbleRow = {}

-- Clear white at each end, and between the pieces.
BubbleRow.PAD, BubbleRow.GAP = 11, 5
-- How far under the middle Roblox draws Builder Sans' capitals and numbers, as a share of their size
-- (measured in Studio: 1 px at 14).
local LOW = 0.07

-- Where each picture sits in its 36 x 36 square in Roblox's emoji font: how wide it is, and how far
-- its middle is right of and below the square's (a car fills only the bottom half). Ones that fill
-- it aren't listed. ART is the square's side, as a share of the text size (measured: 14 px at 15).
local ART = 14 / 15
local SEAT: { [string]: { number } } = {
	["🚗"] = { 36, 0, 6.5 },
	["🚙"] = { 36, 0, 5 },
	["🚜"] = { 35, 0.5, 2 },
	["⏱"] = { 28, 0, 0 },
	["❓"] = { 21, 0.5, 0.5 },
	["🏁"] = { 30, 0, 0.5 },
	["📸"] = { 36, 0, -2 },
	["🕹️"] = { 32, 0, 1 },
	["🧽"] = { 36, 0, 1 },
	["🛏️"] = { 36, 0, 6 },
	["🚌"] = { 36, 0, 4.5 },
	["📋"] = { 28, 0, 0 },
}
local FULL = { 36, 0, 0 }

export type Row = { frame: Frame, set: (text: string) -> number, words: TextLabel }
type Opts = {
	h: number, -- the bubble's height
	size: number, -- the words'
	color: Color3?,
	icon: number?, -- the icon's own size (the words' and a bit)
	bar: GuiObject?, -- after the icon (the timer's bar)
	after: GuiObject?, -- after the words (the tourists' coin)
}

-- A row in `face`. set("🔍 Find cars") puts the icon and the (translated) words in and gives back how
-- wide the bubble should be; an icon alone gives a bubble with only that.
function BubbleRow.new(face: Instance, o: Opts): Row
	local iconSize = o.icon or o.size + 1
	local frame = Ui.new("Frame", { Name = "Row", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(iconSize, o.h), Parent = face })
	local words = Ui.text({ Name = "Label", Text = "", TextSize = o.size, TextColor3 = o.color or Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.fromOffset(0, o.h), Parent = frame })
	-- (Translated here, icon and all, as the dictionaries have them.)
	words:SetAttribute("NoI18n", true)
	local icon: GuiObject? = nil
	local iconText, was, width = "", "", 0

	local function place(p: GuiObject, x: number): number
		local w = p.Size.X.Offset
		p.AnchorPoint = Vector2.new(0, 0.5)
		p.Position = UDim2.new(0, x, 0.5, 0)
		p.Parent = frame
		return x + w + BubbleRow.GAP
	end

	local function set(raw: string): number
		-- (Newer emoji Roblox can't draw become the ones it can, as client/Lang does.)
		local text = Translate.emoji(Ui.translate(raw))
		if text == was then
			return width
		end
		was = text
		local at = string.find(text, " ", 1, true)
		local i, say = if at then string.sub(text, 1, at - 1) else text, if at then string.sub(text, at + 1) else ""
		if i ~= iconText then
			iconText = i
			if icon then
				icon:Destroy()
			end
			-- The game's own pump, never the emoji (client/FuelPic).
			if i == "⛽" then
				local pump = Icons.picture("fuel", frame, iconSize + 5)
				pump.Name = "Pump"
				icon = pump
			else
				local g = Ui.glyph(frame, i, iconSize)
				g.TextColor3 = Ui.INK
				icon = g
			end
		end
		local pump = i == "⛽"
		local seat = SEAT[i] or FULL
		local art = iconSize * ART / 36
		local slot = if pump then iconSize + 5 else math.ceil(seat[1] * art)
		local x = slot + BubbleRow.GAP
		if o.bar then
			x = place(o.bar, x)
		end
		if say ~= "" then
			-- A clock's seconds get room by the widest digits, so running down doesn't twitch the bubble.
			local room = string.gsub(say, "%d+s$", function(sec)
				return (string.gsub(sec, "%d", "0"))
			end)
			local w = math.ceil(Ui.textWidth(room, o.size))
			words.Position = UDim2.fromOffset(x, -o.size * LOW)
			words.Size = UDim2.fromOffset(w, o.h)
			x += w + BubbleRow.GAP
		end
		words.Visible = say ~= ""
		Ui.setText(words, say)
		if o.after then
			x = place(o.after, x)
		end
		x -= BubbleRow.GAP
		frame.Size = UDim2.fromOffset(x, o.h)
		local ic = icon :: GuiObject
		if pump then
			ic.AnchorPoint = Vector2.new(0.5, 0.5)
			ic.Position = UDim2.new(0, slot / 2, 0.5, 0)
		else
			-- (Half a pixel up: level with the words, measured in Studio.)
			ic.Position = UDim2.new(0, slot / 2 - seat[2] * art, ic.Position.Y.Scale, -seat[3] * art - 0.5)
		end
		width = x + 2 * BubbleRow.PAD
		return width
	end
	return { frame = frame, set = set, words = words }
end

return BubbleRow
