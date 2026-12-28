--!strict
-- Words on signs sit in the middle of the sign, up and down as well as across.
--
-- Roblox centres a line of text by its line box: the font's ascent over its baseline plus its
-- descent under it (hhea). Signs are written in capitals, which only fill from the baseline up to
-- the cap height, so in a font with a deep descent the letters ride high. Luckiest Guy (the
-- game's sign font) puts its capitals 15% of the line above the middle: on Velora's street-name
-- blades the names hugged the top edge (Kegan, 2026-12-18: "Words on signs on streets always need
-- to be center").
--
-- METRICS holds each sign font's measured line box and capitals (font units, from the font files:
-- hhea ascent/descent/lineGap, and the mean top and foot of H E I T), and its mean advance per
-- capital, small letter and space (in ems), which tools/check/signtext.mjs lays text out with. SignText.centre moves a label
-- down (or up) by just enough to put the capitals' middle on the label's middle, whatever size
-- TextScaled picks. tools/check/signtext.mjs fails if a sign uses a font with no metrics here, or
-- if any font's capitals would still sit off the middle.

local SignText = {}

export type Metrics = { upm: number, asc: number, desc: number, gap: number, capTop: number, capFoot: number, upper: number, lower: number, space: number }

-- Keyed by the name client/Farmland takes (Enum.Font names) and by the font family file's name
-- (rbxasset://fonts/families/<name>.json). Fonts with ordinary metrics (their capitals already
-- within a few % of the middle) are listed too, so every sign font is accounted for.
SignText.METRICS = {
	LuckiestGuy = { upm = 2048, asc = 1440, desc = 608, gap = 0, capTop = 1430, capFoot = 6, upper = 0.590, lower = 0.595, space = 0.195 },
	SpecialElite = { upm = 2048, asc = 1440, desc = 608, gap = 0, capTop = 1432, capFoot = -29, upper = 0.601, lower = 0.577, space = 0.293 },
	Kalam = { upm = 1000, asc = 1063, desc = 531, gap = 0, capTop = 716, capFoot = 18, upper = 0.594, lower = 0.453, space = 0.401 },
	Arcade = { upm = 1000, asc = 1000, desc = 0, gap = 0, capTop = 1000, capFoot = 125, upper = 1.000, lower = 1.000, space = 1.000 },
	PressStart2P = { upm = 1000, asc = 1000, desc = 0, gap = 0, capTop = 1000, capFoot = 125, upper = 1.000, lower = 1.000, space = 1.000 },
	Fondamento = { upm = 2048, asc = 2060, desc = 774, gap = 0, capTop = 1439, capFoot = 0, upper = 0.703, lower = 0.489, space = 0.244 },
	Bangers = { upm = 1000, asc = 883, desc = 181, gap = 0, capTop = 733, capFoot = -1, upper = 0.420, lower = 0.420, space = 0.195 },
	Merriweather = { upm = 2000, asc = 1968, desc = 546, gap = 0, capTop = 1486, capFoot = 0, upper = 0.678, lower = 0.549, space = 0.237 },
	DenkOne = { upm = 2048, asc = 2118, desc = 442, gap = 0, capTop = 1690, capFoot = 0, upper = 0.550, lower = 0.485, space = 0.244 },
	-- (Fredoka One measured from Fredoka, its redrawn successor on Google Fonts: both keep their
	-- capitals within 3% of the middle.)
	FredokaOne = { upm = 1000, asc = 974, desc = 236, gap = 0, capTop = 687, capFoot = -11, upper = 0.661, lower = 0.506, space = 0.260 },
	Oswald = { upm = 1000, asc = 1193, desc = 289, gap = 0, capTop = 810, capFoot = 0, upper = 0.489, lower = 0.400, space = 0.229 },
	PermanentMarker = { upm = 1024, asc = 1136, desc = 325, gap = 31, capTop = 748, capFoot = -14, upper = 0.675, lower = 0.554, space = 0.370 },
	Michroma = { upm = 2048, asc = 2368, desc = 544, gap = 0, capTop = 1536, capFoot = 0, upper = 1.013, lower = 0.719, space = 0.284 },
	-- Roblox's own faces (Builder Sans, Gotham) and its serif stand-ins (Bodoni, Garamond) aren't
	-- published font files; they keep text-face metrics with the capitals about the middle.
	BuilderSans = "plain",
	GothamBlack = "plain",
	GothamSSm = "plain",
	Gotham = "plain",
	Bodoni = "plain",
	Garamond = "plain",
} :: { [string]: Metrics | string }

-- How far to move a line down so its capitals' middle sits on the line box's middle, as a share
-- of the line's height (negative = up). 0 for a "plain" or unknown font.
function SignText.shift(font: string): number
	local m = SignText.METRICS[font]
	if type(m) ~= "table" then
		return 0
	end
	local line = m.asc + m.desc + m.gap
	-- Measured from the line box's top: the baseline is gap/2 + asc down, the capitals' middle
	-- half their height above it.
	local capMid = m.gap / 2 + m.asc - (m.capTop + m.capFoot) / 2
	return (line / 2 - capMid) / line
end

-- The key SignText.METRICS knows a font by: an Enum.Font name as is, or a Font's family file.
function SignText.key(font: any): string
	if type(font) == "string" then
		return font
	end
	local family = font and (font :: any).Family
	if type(family) == "string" then
		return string.match(family, "([%w]+)%.json$") or family
	end
	return ""
end

-- The clear margin round a sign's words, as a share of the sign's height, when the sign doesn't
-- ask for its own (Kegan, 2026-12-18: "scale text correctly on all signage": the Old Granite
-- Quarry's name ran into its board's edges).
SignText.MARGIN = 0.12

-- A sign label's padding in pixels, (across, up and down), on a face `w` x `h` pixels, its words
-- outlined `stroke` thick: up and down `pad` of the height (SignText.MARGIN if nil); across at
-- least that, a tenth of the face's shorter side and 4% of its width; the outline's thickness on
-- top of each, so the outline never reaches the edge either.
function SignText.inset(w: number, h: number, pad: number?, stroke: number?): (number, number)
	local line = math.ceil(stroke or 0)
	local y = math.floor(h * (pad or SignText.MARGIN) + 0.5)
	local x = math.max(y, math.ceil(math.min(w, h) * 0.1), math.floor(w * 0.04 + 0.5))
	return x + line, y + line
end

-- An outline `want` px thick at most, thinner on a small sign (6% of its height, 1 px at least):
-- a 6 px outline on a 12 px clock label left no room for the letters.
function SignText.outline(h: number, want: number): number
	return math.max(1, math.min(want, math.floor(h * 0.06)))
end

-- The width and height (studs) of the face of a `w` x `h` x `d` part a SurfaceGui is on.
function SignText.face(w: number, h: number, d: number, face: string?): (number, number)
	if face == "Left" or face == "Right" then
		return d, h
	elseif face == "Top" or face == "Bottom" then
		return w, d
	end
	return w, h
end

-- Gives a sign label filling its face (Size 1 x 1) the clear margin round its words that
-- SignText.inset works out, for a face `w` x `h` pixels: the sewer's GOING DOWN board had its
-- words wrapped onto two lines touching its top and bottom edges (Kegan, 2026-12-21: "some of
-- the text needs to be scaled properly for the signed height and width").
-- On a face taller than it is wide (a letter, a calendar) the margin is a share of its width, so
-- a page's writing isn't squeezed by margins sized for its height.
function SignText.boardInset(w: number, h: number, pad: number?, stroke: number?): (number, number)
	return SignText.inset(w, h, pad or (if h > w then SignText.MARGIN * w / h else nil), stroke)
end
function SignText.pad(label: TextLabel, w: number, h: number, pad: number?, stroke: number?)
	local px, py = SignText.boardInset(w, h, pad, stroke)
	local p = Instance.new("UIPadding")
	p.PaddingTop, p.PaddingBottom = UDim.new(0, py), UDim.new(0, py)
	p.PaddingLeft, p.PaddingRight = UDim.new(0, px), UDim.new(0, px)
	p.Parent = label
end

-- Clear room at both ends of a label that fills its face, when it has no padding of its own: a long
-- name ran right to the board's two sides (the towns' FREE PLOT). Above and below, TextScaled's
-- line already leaves room round the capitals once they're centred.
function SignText.sides(label: TextLabel)
	if label:FindFirstChildOfClass("UIPadding") then
		return
	end
	local p = Instance.new("UIPadding")
	p.PaddingLeft, p.PaddingRight = UDim.new(0.06, 0), UDim.new(0.06, 0)
	p.Parent = label
end

-- How many lines TextScaled laid a label's words on (wrapped, or broken with "\n"), from its
-- TextBounds: for n lines each line is TextBounds.Y / n high, which fixes the size; the words laid
-- out at that size no wider than TextBounds.X come out TextBounds.Y high only for the right n.
local function lineCount(label: TextLabel, font: string, bounds: Vector2): number
	if not string.find(label.Text, "%s") then
		return 1 -- (one word never wraps)
	end
	local ok, n = pcall(function()
		local enum = (Enum.Font :: any)[font]
		local TextService = game:GetService("TextService")
		local line100 = TextService:GetTextSize("M", 100, enum, Vector2.new(1e5, 1e5)).Y
		if line100 <= 0 then
			return 1
		end
		local best, bestErr = 1, math.huge
		for k = 1, 4 do
			local size = 100 * bounds.Y / k / line100
			local y = TextService:GetTextSize(label.Text, size, enum, Vector2.new(bounds.X + 1, 1e5)).Y
			local err = math.abs(y - bounds.Y)
			if err < bestErr then
				best, bestErr = k, err
			end
		end
		return best
	end)
	return if ok and type(n) == "number" then n else 1
end

-- Whether a label has any letters, digits or marks of the sign font's own, not only emoji.
function SignText.lettered(text: string): boolean
	return string.find(text, "[%w%p]") ~= nil
end

-- Where a label was put before SignText.centre moved it (an attribute, so a copy of a label that was
-- already moved starts from the same place).
local BASE = "SignBase"

-- Keeps a centred sign label's capitals in its middle: moves it by the font's shift times the
-- height of one of its lines (TextScaled's choice), again whenever that changes. A label with a
-- background of its own (a painted board) stays put and its words move inside it, by its padding:
-- moving the whole label left a bare strip of the part behind it along the top. (Give such a label
-- some padding, top and bottom alike.)
function SignText.centre(label: TextLabel, font: any?)
	local key = SignText.key(font or label.FontFace)
	local k = SignText.shift(key)
	if math.abs(k) < 0.005 then
		return
	end
	if label:GetAttribute(BASE) == nil then
		label:SetAttribute(BASE, label.Position)
	end
	local function place()
		local ok, bounds = pcall(function()
			return label.TextBounds
		end)
		if not ok or typeof(bounds) ~= "Vector2" or bounds.Y <= 0 then
			return
		end
		-- (A lone emoji comes from the emoji font, already in the middle of its line: shifting it
		-- for the sign font's capitals dropped the Lucky Roll's car 16% low.)
		local d = if SignText.lettered(label.Text) then math.floor(k * bounds.Y / lineCount(label, key, bounds) + 0.5) else 0
		if label.BackgroundTransparency < 1 then
			local pad = label:FindFirstChildOfClass("UIPadding")
			if not pad then
				pad = Instance.new("UIPadding")
				pad.Parent = label
			end
			local p = pad :: UIPadding
			local top, bottom = p:GetAttribute("Top"), p:GetAttribute("Bottom")
			if typeof(top) ~= "UDim" or typeof(bottom) ~= "UDim" then
				top, bottom = p.PaddingTop, p.PaddingBottom
				p:SetAttribute("Top", top)
				p:SetAttribute("Bottom", bottom)
			end
			p.PaddingTop = (top :: UDim) + UDim.new(0, d)
			p.PaddingBottom = (bottom :: UDim) - UDim.new(0, d)
			return
		end
		-- (Down the words' own way, for a label that's turned.)
		local a = math.rad(label.Rotation)
		label.Position = (label:GetAttribute(BASE) :: any) + UDim2.fromOffset(math.floor(-math.sin(a) * d + 0.5), math.floor(math.cos(a) * d + 0.5))
	end
	place()
	pcall(function()
		label:GetPropertyChangedSignal("TextBounds"):Connect(place)
		label:GetAttributeChangedSignal(BASE):Connect(place)
	end)
end

-- Moves a centred label somewhere else (setting its Position outright would lose the shift).
function SignText.move(label: TextLabel, to: UDim2)
	label.Position = to
	label:SetAttribute(BASE, to)
end

-- For signs a server script builds (where no text is laid out), or a model that's copied: tags the
-- label so every player's client centres it (SignText.watch, started by client/init). Copies carry
-- the tag, so each is centred too.
SignText.TAG = "SignText"
function SignText.mark(label: TextLabel, font: any?)
	if font then
		label:SetAttribute("SignFont", SignText.key(font))
	end
	label:AddTag(SignText.TAG)
end

function SignText.watch()
	local CollectionService = game:GetService("CollectionService")
	local done: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any
	local function centre(label: Instance)
		if label:IsA("TextLabel") and not done[label] then
			done[label] = true
			SignText.centre(label, label:GetAttribute("SignFont") :: any)
		end
	end
	CollectionService:GetInstanceAddedSignal(SignText.TAG):Connect(centre)
	for _, label in CollectionService:GetTagged(SignText.TAG) do
		centre(label)
	end
end

return SignText
