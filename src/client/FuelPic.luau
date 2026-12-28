--!strict
-- The game's own fuel pump picture (tools/icons/build.mjs, "fuel") in place of the ⛽ emoji inside a
-- line of words ("RACE 💰500 ⛽ 5"), so fuel looks the same there as on the HUD's fuel bar and over
-- the shops (Kegan, 2026-12-28: "audit fuel icon design"; the HUD had a red can and the menus the
-- emoji's pump). Roblox can't put a picture in text, so the emoji is swapped for blank space as wide
-- as itself, which moves nothing else, and the picture laid over it.
--
-- client/Lang calls FuelPic.words on every text as it's drawn. Words it can't place a picture in (a
-- line that wraps or scales, rich text, two pumps in one line) keep the emoji, a red pump too.

local TextService = game:GetService("TextService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local IconImages = require(Shared:WaitForChild("IconImages")) :: any
local Icons = require(script.Parent.Icons)
local Ui = require(script.Parent.Ui)

local FuelPic = {}

local PUMP = "⛽"
local BLANK = "\xC2\xA0" -- a no-break space: never trimmed at a line's end, never wrapped at
local BIG = Vector2.new(10000, 1000)
-- The picture beside its words, and the least room between it and a number right after it ("⛽15"):
-- shares of the words' size. (Its art runs to the edge of its box, where the emoji's leaves a margin.)
local SIZE, ROOM = 1.08, 0.14

type State = { text: string, before: string, gap: string, pic: ImageLabel }
local states: { [Instance]: State } = setmetatable({}, { __mode = "k" }) :: any

-- The game's own faces, as the font numbers GetTextSize takes (nil: some other face).
local function faceOf(t: TextLabel): Enum.Font?
	local f = t.FontFace
	if f.Family == Ui.TITLE.Family then
		return Ui.TITLE_ENUM
	elseif f.Family == Ui.BODY.Family then
		return if f.Weight == Ui.HEAVY.Weight then Ui.HEAVY_ENUM elseif f.Weight == Ui.BODY.Weight then Ui.BODY_ENUM else nil
	end
	return nil
end

local function width(t: TextLabel, text: string): number
	return TextService:GetTextSize(text, t.TextSize, faceOf(t) or Ui.TITLE_ENUM, BIG).X
end

-- Whether the words run on one line in their box (nil: it has no size yet).
local function fits(t: TextLabel, text: string): boolean?
	if t.AutomaticSize ~= Enum.AutomaticSize.None or not (t.TextWrapped or t.TextTruncate ~= Enum.TextTruncate.None) then
		return true
	end
	local box = t.AbsoluteSize.X / Ui.scaleOf(t)
	return if box < 1 then nil else width(t, text) <= box + 1
end

-- The padding that lifts the capitals to the middle (Ui.centreText), on the label or, for a shadowed
-- label's letters, on the shadow they sit in.
local function liftOf(t: TextLabel): (UIPadding?, number)
	local shadow = if t.Name == "Face" then t.Parent else nil
	if shadow and shadow:IsA("TextLabel") then
		return shadow:FindFirstChild("Lift") :: UIPadding?, t.Position.Y.Offset
	end
	return t:FindFirstChild("Lift") :: UIPadding?, 0
end

-- How far that moved the box the picture sits in off the letters' middle.
local function lift(t: TextLabel): number
	local pad, drop = liftOf(t)
	return if pad then pad.PaddingTop.Offset + drop else 0
end

local function place(t: TextLabel, st: State)
	local size = math.floor(t.TextSize * SIZE + 0.5)
	local gap = width(t, st.gap)
	-- (At the blank's start, so the room it has left over is before the words; alone, in the middle.)
	local x = width(t, st.before) + (if st.text == st.gap then gap / 2 else size / 2)
	local all = width(t, st.text)
	local align = t.TextXAlignment
	local pic = st.pic
	pic.Size = UDim2.fromOffset(size, size)
	pic.AnchorPoint = Vector2.new(0.5, 0.5)
	pic.Position = if align == Enum.TextXAlignment.Left
		then UDim2.new(0, x, 0.5, -lift(t))
		elseif align == Enum.TextXAlignment.Right then UDim2.new(1, x - all, 0.5, -lift(t))
		else UDim2.new(0.5, x - all / 2, 0.5, -lift(t))
	pic.ZIndex = t.ZIndex
	pic.ImageTransparency = t.TextTransparency
end

local function blankFor(t: TextLabel): string
	local want, one = width(t, PUMP), width(t, BLANK)
	return string.rep(BLANK, math.clamp(math.ceil(math.max(want, t.TextSize * (SIZE + ROOM)) / math.max(one, 1)), 1, 12))
end

local function again(t: TextLabel)
	local st = states[t]
	if st and st.pic.Visible then
		place(t, st)
	end
end

local function clear(t: Instance)
	local st = states[t]
	if st then
		st.pic.Visible = false
	end
end

-- The words to show in `t` for `text`: with a blank where the pump goes, and the picture put there.
-- `redo` is called if the label must be done again (it had no size yet).
function FuelPic.words(t: Instance, text: string, redo: () -> ()): string
	local st = states[t]
	if st and st.text == text then
		return text -- (already done: a shadowed label's letters copy its words)
	end
	local a, b = string.find(text, PUMP, 1, true)
	if not a or not b or not t:IsA("TextLabel") then
		clear(t)
		return text
	end
	local ok = IconImages.sheet ~= 0
		and not t.TextScaled
		and not t.RichText
		and faceOf(t) ~= nil
		and not string.find(text, PUMP, b + 1, true)
		and not string.find(text, "\n", 1, true)
	local room = ok and fits(t, text)
	if ok and room == nil then
		t:GetPropertyChangedSignal("AbsoluteSize"):Once(redo)
	end
	if not room then
		clear(t)
		return text
	end
	-- (U+FE0F, the "draw me as an emoji" mark, goes with it.)
	local rest = string.gsub(string.sub(text, b + 1), "^\xEF\xB8\x8F", "")
	local before, gap = string.sub(text, 1, a - 1), blankFor(t)
	local out = before .. gap .. rest
	-- A shadowed label is the shadow: its letters (Face) take the picture, the shadow just the blank.
	local face = t:FindFirstChild("Face")
	if face and face:IsA("TextLabel") then
		face.Text = FuelPic.words(face, text, redo)
		return out
	end
	if not st then
		-- (A preview hands out a new object for the same label each time: find its picture by name.)
		local pic = (t:FindFirstChild("Fuel") or Icons.picture("fuel", t, 16)) :: ImageLabel
		pic.Name = "Fuel"
		st = { text = out, before = before, gap = gap, pic = pic }
		states[t] = st
		for _, prop in { "TextSize", "FontFace", "TextXAlignment", "TextTransparency", "Position", "ZIndex" } do
			t:GetPropertyChangedSignal(prop):Connect(function()
				again(t)
			end)
		end
		local pad = liftOf(t)
		if pad then
			pad:GetPropertyChangedSignal("PaddingTop"):Connect(function()
				again(t)
			end)
		end
	end
	local s = st :: State
	s.text, s.before, s.gap = out, before, gap
	s.pic.Visible = true
	place(t, s)
	-- (Once more when Ui.centreText has settled the new words' lift, which it may only now have made.)
	task.defer(again, t)
	return out
end

return FuelPic
