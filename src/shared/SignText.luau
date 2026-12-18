--!strict
-- Words on signs sit in the middle of the sign, up and down as well as across.
--
-- Roblox centres a line of text by its line box: the font's ascent over its baseline plus its
-- descent under it (hhea). Signs are written in capitals, which only fill from the baseline up to
-- the cap height, so in a font with a deep descent the letters ride high. Luckiest Guy (the
-- game's sign font) puts its capitals 15% of the line above the middle: on Meridian's street-name
-- blades the names hugged the top edge (Kegan, 2026-12-18: "Words on signs on streets always need
-- to be center").
--
-- METRICS holds each sign font's measured line box and capitals (font units, from the font files:
-- hhea ascent/descent/lineGap, and the mean top and foot of H E I T). SignText.centre moves a label
-- down (or up) by just enough to put the capitals' middle on the label's middle, whatever size
-- TextScaled picks. tools/check/signtext.mjs fails if a sign uses a font with no metrics here, or
-- if any font's capitals would still sit off the middle.

local SignText = {}

export type Metrics = { upm: number, asc: number, desc: number, gap: number, capTop: number, capFoot: number }

-- Keyed by the name client/Farmland takes (Enum.Font names) and by the font family file's name
-- (rbxasset://fonts/families/<name>.json). Fonts with ordinary metrics (their capitals already
-- within a few % of the middle) are listed too, so every sign font is accounted for.
SignText.METRICS = {
	LuckiestGuy = { upm = 2048, asc = 1440, desc = 608, gap = 0, capTop = 1430, capFoot = 6 },
	SpecialElite = { upm = 2048, asc = 1440, desc = 608, gap = 0, capTop = 1432, capFoot = -29 },
	Kalam = { upm = 1000, asc = 1063, desc = 531, gap = 0, capTop = 716, capFoot = 18 },
	Arcade = { upm = 1000, asc = 1000, desc = 0, gap = 0, capTop = 1000, capFoot = 125 },
	PressStart2P = { upm = 1000, asc = 1000, desc = 0, gap = 0, capTop = 1000, capFoot = 125 },
	Fondamento = { upm = 2048, asc = 2060, desc = 774, gap = 0, capTop = 1439, capFoot = 0 },
	Bangers = { upm = 1000, asc = 883, desc = 181, gap = 0, capTop = 733, capFoot = -1 },
	Merriweather = { upm = 2000, asc = 1968, desc = 546, gap = 0, capTop = 1486, capFoot = 0 },
	DenkOne = { upm = 2048, asc = 2118, desc = 442, gap = 0, capTop = 1690, capFoot = 0 },
	-- (Fredoka One measured from Fredoka, its redrawn successor on Google Fonts: both keep their
	-- capitals within 3% of the middle.)
	FredokaOne = { upm = 1000, asc = 974, desc = 236, gap = 0, capTop = 687, capFoot = -11 },
	Oswald = { upm = 1000, asc = 1193, desc = 289, gap = 0, capTop = 810, capFoot = 0 },
	PermanentMarker = { upm = 1024, asc = 1136, desc = 325, gap = 31, capTop = 748, capFoot = -14 },
	Michroma = { upm = 2048, asc = 2368, desc = 544, gap = 0, capTop = 1536, capFoot = 0 },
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

-- Keeps a (single-line, centred) sign label's capitals in its middle: moves it by the font's
-- shift times the line height TextScaled chose, again whenever that changes.
function SignText.centre(label: TextLabel, font: any?)
	local k = SignText.shift(SignText.key(font or label.FontFace))
	if math.abs(k) < 0.005 then
		return
	end
	local base = label.Position
	local function place()
		local ok, bounds = pcall(function()
			return label.TextBounds
		end)
		if not ok or typeof(bounds) ~= "Vector2" or bounds.Y <= 0 then
			return
		end
		label.Position = base + UDim2.fromOffset(0, math.floor(k * bounds.Y + 0.5))
	end
	place()
	pcall(function()
		label:GetPropertyChangedSignal("TextBounds"):Connect(place)
	end)
end

-- For signs a server script builds (where no text is laid out): tags the label so every player's
-- client centres it (SignText.watch, started by client/init).
SignText.TAG = "SignText"
function SignText.mark(label: TextLabel, font: any?)
	if font then
		label:SetAttribute("SignFont", SignText.key(font))
	end
	label:AddTag(SignText.TAG)
end

function SignText.watch()
	local CollectionService = game:GetService("CollectionService")
	local function centre(label: Instance)
		if label:IsA("TextLabel") and not label:GetAttribute("SignCentred") then
			label:SetAttribute("SignCentred", true)
			SignText.centre(label, label:GetAttribute("SignFont") :: any)
		end
	end
	CollectionService:GetInstanceAddedSignal(SignText.TAG):Connect(centre)
	for _, label in CollectionService:GetTagged(SignText.TAG) do
		centre(label)
	end
end

return SignText
