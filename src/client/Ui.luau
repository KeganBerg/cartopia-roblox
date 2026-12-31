--!strict
-- Building blocks for Cartopia's screens, in the web game's glossy cartoon style (theme.css):
-- navy pills and bevelled colour buttons with dark outlines and a drop shadow under them, white
-- display lettering outlined in navy, and light blue sheets with a blue title bar.
--
-- Sizes are the web game's CSS pixels at 1280x800; the HUD scales the whole screen down on
-- smaller displays (Hud.luau), so these stay as they are on the web.

local OneQueue = require(game:GetService("ReplicatedStorage").Shared.OneQueue)
local Icons = require(script.Parent.Icons)
local Motion = require(script.Parent.Motion)
local Sfx = require(script.Parent.Sounds.Sfx)

local Ui = {}

Ui.INK = Color3.fromHex("#1b2a4a")
Ui.LINE = Color3.fromHex("#14213d")
Ui.SHEET = Color3.fromHex("#e8f1fc")
Ui.SEG = Color3.fromHex("#d3e2f5")
Ui.EDGE = Color3.fromHex("#c6d7ee")
Ui.TAB_EDGE = Color3.fromHex("#b9cde8")
Ui.MUTED = Color3.fromHex("#4a6283")
Ui.BLUE = Color3.fromHex("#2f6fd6")
-- Marked cards and rows: yours or picked (soft blue), won or ready to claim (clear gold). Never cream,
-- ivory or beige (Kegan, 2026-12-28; tools/check/cream.mjs).
Ui.PICK = Color3.fromHex("#d6e8ff")
Ui.GILT = Color3.fromHex("#ffe07a")
Ui.WHITE = Color3.new(1, 1, 1)
Ui.BLACK = Color3.new(0, 0, 0)

-- Roblox-hit fonts (Kegan, 2026-12-09): Luckiest Guy for titles and big numbers, Builder Sans
-- (Roblox's own face) for everything smaller. Display text picks its face by size: from TITLE_MIN
-- up it's Luckiest Guy, below that Builder Sans ExtraBold, which stays readable on a phone.
local BUILDER = "rbxasset://fonts/families/BuilderSans.json"
Ui.TITLE = Font.fromEnum(Enum.Font.LuckiestGuy)
Ui.BODY = Font.new(BUILDER, Enum.FontWeight.Bold)
Ui.HEAVY = Font.new(BUILDER, Enum.FontWeight.ExtraBold)
Ui.DISPLAY = Ui.TITLE
Ui.TITLE_MIN = 16

-- The face for display text this big (TextScaled labels count as big).
function Ui.displayFont(size: number): Font
	return if size >= Ui.TITLE_MIN then Ui.TITLE else Ui.HEAVY
end

-- Old Enum.Font of the same faces, for TextService:GetTextSize and Instance.Font (a missing enum
-- item falls back to Fredoka One rather than erroring).
local function enumFont(name: string): Enum.Font
	local ok, v = pcall(function()
		return (Enum.Font :: any)[name]
	end)
	return if ok and v then v else Enum.Font.FredokaOne
end
Ui.TITLE_ENUM = enumFont("LuckiestGuy")
Ui.HEAVY_ENUM = enumFont("BuilderSansExtraBold")
Ui.BODY_ENUM = enumFont("BuilderSansBold")
function Ui.displayEnum(size: number): Enum.Font
	return if size >= Ui.TITLE_MIN then Ui.TITLE_ENUM else Ui.HEAVY_ENUM
end

-- Gradients from theme.css (top, bottom).
Ui.COLORS = {
	shop = { "#ffb547", "#f07b0e" },
	crates = { "#4fd1c5", "#1b8f86" },
	showroom = { "#ff6b6b", "#d6283b" },
	garage = { "#5aa9ff", "#2263d6" },
	edit = { "#ffd84a", "#f0a400" },
	friends = { "#b48cff", "#7444d9" },
	chat = { "#ff8ad1", "#d63f9a" },
	green = { "#8ef05c", "#2fae35" },
	navy = { "#34507f", "#1f3358" },
	head = { "#5aa9ff", "#2263d6" },
	red = { "#ff6b6b", "#d6283b" },
	tab = { "#ffd84a", "#ffa41a" },
	plus = { "#7ee05a", "#2fa52f" },
	menu = { "#ffd43b", "#ff9f1a" },
	broke = { "#ff8a8a", "#d6283b" },
	white = { "#ffffff", "#e3ecf7" },
	grey = { "#eceff1", "#eceff1" },
	gold = { "#ffe066", "#f0a400" },
	-- The Robux Store button and price buttons: Roblox's own buy green, brighter at the top.
	robux = { "#62f27a", "#0f9e3a" },
	-- The Crate Depot's open buttons (crates.css .crate-open.gem, .crate-open.ten).
	gem = { "#4fc3f7", "#1565c0" },
	ten = { "#ab47bc", "#6a1b9a" },
}

function Ui.new(class: string, props: { [string]: any }, children: { any }?): any
	local inst = Instance.new(class)
	-- A text left unset would read Roblox's "Label" / "Button" in the game.
	if inst:IsA("TextLabel") or inst:IsA("TextButton") then
		(inst :: any).Text = ""
	end
	for k, v in props do
		if k ~= "Parent" then
			(inst :: any)[k] = v
		end
	end
	for _, c in (children or {}) :: { any } do
		c.Parent = inst
	end
	if props.Parent then
		inst.Parent = props.Parent
	end
	return inst
end

function Ui.corner(r: number): any
	return Ui.new("UICorner", { CornerRadius = UDim.new(0, r) })
end

function Ui.round(): any
	return Ui.new("UICorner", { CornerRadius = UDim.new(0.5, 0) })
end

-- An outline round the box (CSS border); Roblox draws it outside the box.
function Ui.stroke(thickness: number, color: Color3?, transparency: number?): any
	return Ui.new("UIStroke", { Thickness = thickness, Color = color or Ui.LINE, Transparency = transparency or 0, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
end

-- An outline round the letters (-webkit-text-stroke with paint-order: stroke).
function Ui.textStroke(thickness: number, color: Color3?, transparency: number?): any
	return Ui.new("UIStroke", { Thickness = thickness, Color = color or Ui.LINE, Transparency = transparency or 0, ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual })
end

-- A two-colour sequence from hex strings, with explicit keypoints (the two-argument constructor
-- isn't in every runtime the previews use).
function Ui.seq(top: string, bottom: string): ColorSequence
	return ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromHex(top)), ColorSequenceKeypoint.new(1, Color3.fromHex(bottom)) })
end

-- Top-to-bottom gradient. `at` makes it a hard split there (the fuel bar, the white buttons).
function Ui.gradient(top: string, bottom: string, at: number?): any
	local a, b = Color3.fromHex(top), Color3.fromHex(bottom)
	local seq = if at
		then ColorSequence.new({ ColorSequenceKeypoint.new(0, a), ColorSequenceKeypoint.new(at, a), ColorSequenceKeypoint.new(at + 0.001, b), ColorSequenceKeypoint.new(1, b) })
		else ColorSequence.new({ ColorSequenceKeypoint.new(0, a), ColorSequenceKeypoint.new(1, b) })
	return Ui.new("UIGradient", { Rotation = 90, Color = seq })
end

function Ui.colors(name: string): { string }
	return Ui.COLORS[name] or Ui.COLORS.green
end

-- Crisp words on a phone (Kegan, 2026-12-21: "Why is text blurry on mobile"). The HUD is drawn at
-- the web's 1280x800 and scaled down (0.66 on a phone): a 12 there is an 8 px word, too small to
-- draw sharp, and a 1.5 shadow is a 1 px smear under the letters, which reads as blur. Under a
-- scaled root: every word grows to at least MIN_PX on screen where it still fits its box (else
-- the largest size that fits), and every drop shadow is at least SHADOW_PX down.
Ui.CRISP_MIN_PX = 10
Ui.CRISP_SHADOW_PX = 2
-- The most a shadow under words with no outline grows to, of their text size.
Ui.CRISP_BARE = 0.08
function Ui.crisp(root: GuiObject, scale: UIScale)
	local TextService = game:GetService("TextService")
	local seen: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any
	local function shadow(face: TextLabel)
		local base = face:GetAttribute("CrispShadow")
		if type(base) ~= "number" then
			base = -face.Position.Y.Offset
			face:SetAttribute("CrispShadow", base)
		end
		if (base :: number) <= 0 then
			return
		end
		local want = math.max(base :: number, Ui.CRISP_SHADOW_PX / math.max(scale.Scale, 0.1))
		-- (Words with no outline: the shadow stays close under them. Pushed the full way down it came
		-- out from under the letters and read as the word printed twice: MY CARS and the Race menu's
		-- title chip on Kegan's phone, 2026-12-28.)
		if not face:FindFirstChildOfClass("UIStroke") then
			want = math.max(base :: number, math.min(want, face.TextSize * Ui.CRISP_BARE))
		end
		if face.Position.Y.Offset ~= -want then
			face.Position = UDim2.new(face.Position.X.Scale, face.Position.X.Offset, face.Position.Y.Scale, -want)
		end
	end
	local busy: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any
	local mine: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any -- sizes set here
	local bounds: { [string]: Vector2 } = {} -- measured words, by text, face, size and wrap width
	local boundsN = 0
	local again: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any -- asked for while busy
	local queue: (TextLabel) -> ()
	local function grow(l: TextLabel)
		if busy[l] then
			again[l] = true
			return
		end
		-- (Not labels that size themselves to their words: growing them would push their row.)
		if l.TextScaled or l.Text == "" or l.AutomaticSize ~= Enum.AutomaticSize.None then
			return
		end
		local base = l:GetAttribute("CrispSize")
		if type(base) ~= "number" then
			base = l.TextSize
			l:SetAttribute("CrispSize", base)
		end
		local target = math.ceil(Ui.CRISP_MIN_PX / math.max(scale.Scale, 0.1))
		-- (A label in a row that must all match can set its own limit.)
		local most = l:GetAttribute("CrispMax")
		if type(most) == "number" then
			target = math.min(target, most)
		end
		if (base :: number) >= target then
			if l.TextSize ~= base then
				mine[l] = base :: number
				l.TextSize = base :: number
			end
			return
		end
		busy[l] = true
		task.spawn(function()
			-- The biggest size up to target that still fits the label's box (in its own units).
			local box = l.AbsoluteSize / math.max(scale.Scale, 0.1)
			local best = base :: number
			if box.X > 1 and box.Y > 1 then
				for size = target, (base :: number) + 1, -1 do
					if size <= box.Y + 1 then
						local width = if l.TextWrapped then math.floor(box.X) else 100000
						local key = `{l.Text}|{l.FontFace.Family}|{l.FontFace.Weight.Name}|{size}|{width}`
						local ok, b = true, bounds[key]
						if not b then
							ok, b = pcall(function()
								local p = Instance.new("GetTextBoundsParams")
								p.Text = l.Text
								p.Font = l.FontFace
								p.Size = size
								p.Width = width
								return TextService:GetTextBoundsAsync(p)
							end)
							if ok then
								-- (Countdowns make a new line every second: start over now and then.)
								boundsN += 1
								if boundsN > 2000 then
									table.clear(bounds)
									boundsN = 0
								end
								bounds[key] = b
							end
						end
						if ok and b.X <= box.X + 0.5 and b.Y <= box.Y + 1 then
							best = size
							break
						end
					end
				end
			end
			-- (Not if code gave the words a new size while they were being measured.)
			if l.Parent and l.TextSize ~= best and l:GetAttribute("CrispSize") == base then
				mine[l] = best
				l.TextSize = best
			end
			busy[l] = nil
			if again[l] then
				again[l] = nil
				queue(l)
			end
		end)
	end
	queue = OneQueue.new(grow, function(flush)
		task.defer(flush)
	end, function(flush)
		task.delay(0, flush)
	end)
	local function look(d: Instance)
		if not d:IsA("TextLabel") and not d:IsA("TextButton") then
			return
		end
		local l = d :: TextLabel
		local isFace = l.Name == "Face" and l.Parent ~= nil and (l.Parent:IsA("TextLabel") or l.Parent:IsA("TextButton"))
		if isFace then
			shadow(l)
			return
		end
		if not seen[l] then
			seen[l] = true
			l:GetPropertyChangedSignal("Text"):Connect(function()
				grow(l)
			end)
			-- (And once it has a box: hidden ones have none yet.)
			l:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
				queue(l)
			end)
			-- Code that resizes the words later sets a new starting size.
			l:GetPropertyChangedSignal("TextSize"):Connect(function()
				if mine[l] == l.TextSize then
					return
				end
				mine[l] = nil
				l:SetAttribute("CrispSize", l.TextSize)
				queue(l)
			end)
		end
		queue(l)
	end
	local function all()
		for _, d in root:GetDescendants() do
			look(d)
		end
	end
	root.DescendantAdded:Connect(look)
	scale:GetPropertyChangedSignal("Scale"):Connect(all)
	all()
end

-- Text. Extra props: Body (Builder Sans Bold instead of the display face), Weight ("heavy"), Stroke (outline
-- thickness), StrokeColor, StrokeTransparency, Shadow (a drop shadow that many px down, in the
-- outline colour: the web's text-shadow 0 Npx 0). A shadowed label is the shadow, with the letters
-- in a child named Face on top; change its text with Ui.setText.
local OWN = { Body = true, Weight = true, Stroke = true, StrokeColor = true, StrokeTransparency = true, Shadow = true, ShadowColor = true, ShadowTransparency = true, Parent = true }
function Ui.text(props: { [string]: any }): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Text = "" -- never Roblox's default "Label"
	l.FontFace = if props.Body then (if props.Weight == "heavy" then Ui.HEAVY else Ui.BODY) else Ui.DISPLAY
	l.TextColor3 = Ui.WHITE
	l.TextSize = 16
	for k, v in props do
		if not OWN[k] then
			(l :: any)[k] = v
		end
	end
	-- Display text takes its face from its size, and again when code resizes it later.
	local auto = not props.Body and props.FontFace == nil and props.Font == nil
	if auto then
		-- (Marked for the preview harness, tools/emulate/gui.luau, which gets no property signals.)
		l:SetAttribute("AutoText", true)
		local function pick()
			-- (By its designed size: Ui.crisp grows small words on phones, and that used to tip
			-- them into Luckiest Guy, so a phone and a laptop drew the same HUD line in different
			-- faces. Studio check 2026-12-25.)
			local base = l:GetAttribute("CrispSize")
			-- (TitleFace: a title that shrinks to fit keeps Luckiest Guy at any size, so one long
			-- name in a row of cards doesn't drop into the small body face.)
			l.FontFace = if l:GetAttribute("TitleFace") then Ui.TITLE else Ui.displayFont(if l.TextScaled then 99 elseif type(base) == "number" then base else l.TextSize)
		end
		pick()
		l:GetPropertyChangedSignal("TextSize"):Connect(pick)
		l:GetPropertyChangedSignal("TextScaled"):Connect(pick)
		l:GetAttributeChangedSignal("CrispSize"):Connect(pick)
		l:GetAttributeChangedSignal("TitleFace"):Connect(pick)
	end
	local face: TextLabel? = nil
	if props.Shadow then
		local f = l:Clone()
		f.Name = "Face"
		f.AnchorPoint = Vector2.zero
		f.Position = UDim2.fromOffset(0, -props.Shadow)
		f.Size = UDim2.fromScale(1, 1)
		f.AutomaticSize = Enum.AutomaticSize.None
		f.LayoutOrder = 0
		-- (A label made hidden and shown later: the letters show with it. They used to stay hidden,
		-- so only the dark shadow showed, as on the drag race's "Wheelspin" and boost notes.)
		f.Visible = true
		f.Parent = l
		face = f
		l.TextColor3 = props.ShadowColor or props.StrokeColor or Ui.LINE
		l.TextTransparency = props.ShadowTransparency or 0
		-- The letters follow their shadow when code resizes or rewrites it later: a shadow that
		-- grew on its own drew a second, bigger word behind the first (the Daily Spin's title).
		for _, prop in { "TextSize", "Text", "TextXAlignment", "TextYAlignment", "TextWrapped", "TextScaled", "TextTruncate", "FontFace" } do
			l:GetPropertyChangedSignal(prop):Connect(function()
				(f :: any)[prop] = (l :: any)[prop]
			end)
		end
		-- A size limit put on a shadowed label holds its letters too. Only the shadow had it, so the
		-- letters grew to fill the box and a second, smaller copy showed behind them (Kegan,
		-- 2026-12-28: "Why two moons", the After Dark card's 🌙).
		l.ChildAdded:Connect(function(c)
			if c:IsA("UITextSizeConstraint") and not f:FindFirstChildOfClass("UITextSizeConstraint") then
				c:Clone().Parent = f
			end
		end)
	end
	if auto then
		Ui.centreText(l)
		for _, prop in { "TextSize", "TextScaled", "Text", "TextYAlignment" } do
			l:GetPropertyChangedSignal(prop):Connect(function()
				Ui.centreText(l)
			end)
		end
		if face then
			-- (Ui.crisp drops the shadow further on a phone.)
			face:GetPropertyChangedSignal("Position"):Connect(function()
				Ui.centreText(l)
			end)
		end
		for _, name in { "CrispSize", "TitleFace" } do
			l:GetAttributeChangedSignal(name):Connect(function()
				Ui.centreText(l)
			end)
		end
	end
	if props.Stroke then
		Ui.textStroke(props.Stroke, props.StrokeColor, props.StrokeTransparency).Parent = l
		if face then
			Ui.textStroke(props.Stroke, props.StrokeColor, props.StrokeTransparency).Parent = face
		end
	end
	l.Parent = props.Parent
	return l
end

-- Luckiest Guy's letters sit high in their box on Roblox: its line box (ascent 1440, descent 608
-- of 2048) is centred 416 units over the baseline, its capitals and "$" around 710, so centred
-- words and the coin's "$" drew 0.14 of their size above the middle (Kegan, 2026-12-11: "this is
-- not centered"). A "Lift" UIPadding moves them back down (top +k, bottom -k: the box keeps its
-- size). Emoji-only labels fall back to the emoji font, so they're left alone. To pad a label made
-- by Ui.text, use Ui.pad, which adds to this padding rather than a second UIPadding.
Ui.LIFT = 0.14
local function liftOne(l: Instance, k: number)
	local pad = l:FindFirstChild("Lift") :: UIPadding?
	if not pad then
		if k == 0 then
			return
		end
		local p = Instance.new("UIPadding")
		p.Name = "Lift"
		p.Parent = l
		pad = p
	end
	local p = pad :: UIPadding
	p.PaddingTop = UDim.new(0, k)
	p.PaddingBottom = UDim.new(0, -k)
end
function Ui.centreText(l: TextLabel)
	local k = 0
	-- Words (letters or digits, or plain punctuation such as "?" or "!") get the capitals' lift; an
	-- emoji with only a sign beside it ("+ 👫") is drawn as an emoji and gets the emoji's.
	local words = string.find(l.Text, "%w") ~= nil or (string.find(l.Text, "%p") ~= nil and not string.find(l.Text, "[\128-\255]"))
	-- (Its designed size picks the face, as in Ui.text: small words Ui.crisp grew to 16 on a phone
	-- stay in Builder Sans, which sits level already. Lifted too, every one drew 2 low.)
	local base = l:GetAttribute("CrispSize")
	local size = if type(base) == "number" then base else l.TextSize
	if not l.TextScaled and (size >= Ui.TITLE_MIN or l:GetAttribute("TitleFace")) and l.TextYAlignment == Enum.TextYAlignment.Center and words then
		k = math.floor(l.TextSize * Ui.LIFT + 0.5)
	elseif not words then
		-- An emoji on its own (a tile's icon, an icon-only button): Roblox draws its glyph a little
		-- above the middle of the box, so it's moved down (Ui.emojiIcon can set its own amount).
		k = l:GetAttribute("EmojiLift") or (if string.find(l.Text, "%S") then math.floor(l.TextSize * Ui.EMOJI_LIFT + 0.5) else 0)
	end
	-- A shadowed label's letters (its Face) sit inside this padding, so they move with it: padded
	-- too, they were lifted twice, and the shadow showed over their tops instead of under them.
	-- The letters are what's centred (level with an icon beside them); the shadow hangs below.
	local face = l:FindFirstChild("Face")
	if face and face:IsA("TextLabel") and l.TextYAlignment == Enum.TextYAlignment.Center then
		k += -face.Position.Y.Offset
	end
	liftOne(l, k)
end

-- Padding on a label made by Ui.text, kept with the lift (a shadowed label's letters are inside it).
function Ui.pad(l: TextLabel, left: number?, right: number?)
	local p = l:FindFirstChild("Lift") :: UIPadding?
	if not p then
		local n = Instance.new("UIPadding")
		n.Name = "Lift"
		n.Parent = l
		p = n
	end
	(p :: UIPadding).PaddingLeft = UDim.new(0, left or 0);
	(p :: UIPadding).PaddingRight = UDim.new(0, right or 0)
end

-- An emoji drawn as a tile's icon, centred in the tile. Roblox draws emoji glyphs above the middle
-- of their box: measured on the live game (2026-12-14, Kegan: "make sure icons are centered"), the
-- top-right keys' 24px emoji sat 1.5px high and Warp's 32px 🌀 3.5px. A "Lift" padding moves the
-- glyph down by `lift` pixels (default: Ui.EMOJI_LIFT of its size), and the box stays put, so a
-- label that turns (Warp's swirl) still turns round the glyph's middle.
Ui.EMOJI_LIFT = 0.06
function Ui.emojiIcon(props: { [string]: any }, lift: number?): TextLabel
	local l = Ui.text(props)
	l:SetAttribute("EmojiLift", lift or math.floor(l.TextSize * Ui.EMOJI_LIFT + 0.5))
	Ui.centreText(l)
	return l
end

-- An emoji in the middle of a disc or a tile, by what's drawn (Kegan, 2026-12-28: "Icons not centered
-- properly"). How far above its box's middle Roblox draws one goes by how big it ends up on the screen,
-- measured in Studio that day (and 32 on 2026-12-14): next to nothing small, where emojiIcon's one amount
-- for every size pushed it below the middle. Moved by a share of the box, so half a pixel counts too.
-- parent: the disc, sized in offsets and in the HUD already. at: its middle in it (the disc's own).
local HIGH = { { 12, 0 }, { 13, 0.4 }, { 15, 1 }, { 18, 1.6 }, { 24, 1.8 }, { 32, 3.5 } }
function Ui.glyphLift(px: number): number
	for k = 2, #HIGH do
		local a, b = HIGH[k - 1], HIGH[k]
		if px <= b[1] then
			return a[2] + (b[2] - a[2]) * math.clamp((px - a[1]) / (b[1] - a[1]), 0, 1)
		end
	end
	return px * 0.11
end
function Ui.glyph(parent: GuiObject, text: string, size: number, z: number?, at: UDim2?): TextLabel
	-- (The HUD's own scale, not a pop-up's as it grows in.)
	local k = 1
	local p = parent :: Instance?
	while p and p.Parent do
		if p.Parent:IsA("LayerCollector") then
			local s = p:FindFirstChildOfClass("UIScale")
			k = if s then s.Scale else 1
			break
		end
		p = p.Parent
	end
	local box = math.ceil(size * 1.5)
	local l = Ui.emojiIcon({ Name = "Icon", Text = text, TextSize = size, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(box, box), ZIndex = z or 1 }, 0)
	l.Position = (at or UDim2.fromScale(0.5, 0.5)) + UDim2.fromScale(0, Ui.glyphLift(size * k) / k / math.max(1, parent.Size.Y.Offset))
	l.Parent = parent
	return l
end

-- Sets a label's text, and its letters' too when it's shadowed. Skips unchanged text so the
-- refresh loop never touches labels that didn't change.
function Ui.setText(l: TextLabel, text: string)
	if l.Text == text then
		return
	end
	l.Text = text
	local face = l:FindFirstChild("Face")
	if face and face:IsA("TextLabel") then
		face.Text = text
	end
end

-- Sets a label's text size, and its letters' too when it's shadowed.
function Ui.setTextSize(l: TextLabel, size: number)
	l.TextSize = size
	local face = l:FindFirstChild("Face")
	if face and face:IsA("TextLabel") then
		face.TextSize = size
	end
end

function Ui.setColor(l: TextLabel, color: Color3)
	local face = l:FindFirstChild("Face")
	if face and face:IsA("TextLabel") then
		face.TextColor3 = color
	else
		l.TextColor3 = color
	end
end

-- A raised block: a face standing on a solid base of its own darker colour (the side of a chunky
-- 3D key it presses down onto), as the plot picker's cards. The base is the frame that's laid out;
-- the face sits on it, `drop` px higher. Returns base, face.
-- opts: radius, stroke (outline px), drop, dark (shadow opacity, for softShadow), class
-- ("TextButton" for a button face), colors (a gradient name) or color, strokeColor, baseColor (the
-- side's colour), soft (px: a see-through drop shadow under the block too, for menus and the big
-- HUD buttons), softShadow (the old see-through black shadow instead of a solid side).
local SIDE = Color3.fromHex("#22365e")
-- How far a raised block (Ui.shadowed, Ui.pill) draws above and below its own frame, in its own
-- units: the face rides `drop` up with its outline, the frame's outline sticks out round it. The
-- top-centre stack (client/RacewayHud) and the HUD's centre column space blocks by what you SEE,
-- so the gap over the first and between each pair is the same (Kegan, 2026-12-21).
function Ui.edges(g: Instance): (number, number)
	local above, below = 0, 0
	local function strokeOf(x: Instance): number
		local st = x:FindFirstChildOfClass("UIStroke")
		return if st and st.Enabled and st.Transparency < 1 then st.Thickness else 0
	end
	local th = strokeOf(g)
	above, below = th, th
	for _, k in g:GetChildren() do
		if k:IsA("GuiObject") and k.Visible and k.Size.Y.Scale == 1 and k.Size.Y.Offset == 0 and (k.Name == "Face" or k.Name == "SoftDrop" or k.Name == "Base") then
			local dy = k.Position.Y.Offset
			local kt = strokeOf(k)
			above = math.max(above, -dy + kt)
			below = math.max(below, dy + kt)
		end
	end
	return above, below
end

function Ui.shadowed(props: { [string]: any }, opts: { [string]: any }): (Frame, any)
	local r = opts.radius or 12
	local th = opts.stroke or 0
	local drop = opts.drop or 3
	local soft = opts.soft
	local shadow = Ui.new("Frame", {
		BackgroundColor3 = Ui.BLACK,
		BackgroundTransparency = if soft then 1 else 1 - (opts.dark or 0.35),
		BorderSizePixel = 0,
	}, { Ui.new("UICorner", { CornerRadius = UDim.new(0, r) }) })
	-- With a soft drop, the laid-out frame only holds the layers: the see-through drop, then the
	-- solid side, then the face (explicit ZIndex, as same-ZIndex siblings have no set order).
	local base: Frame = shadow
	if soft then
		Ui.new("Frame", { Name = "SoftDrop", ZIndex = -1, Position = UDim2.fromOffset(math.floor(soft * 0.6), soft), Size = UDim2.fromScale(1, 1), BackgroundColor3 = Ui.BLACK, BackgroundTransparency = 1 - (opts.dark or 0.3), BorderSizePixel = 0, Parent = shadow }, { Ui.new("UICorner", { CornerRadius = UDim.new(0, r) }) })
		base = Ui.new("Frame", { Name = "Base", ZIndex = 0, Size = UDim2.fromScale(1, 1), BackgroundColor3 = SIDE, BorderSizePixel = 0, Parent = shadow }, { Ui.new("UICorner", { CornerRadius = UDim.new(0, r) }) })
	end
	if th > 0 then
		Ui.stroke(th, Ui.BLACK, 1 - (opts.dark or 0.35)).Parent = base
	end
	for k, v in props do
		if k ~= "Parent" then
			(shadow :: any)[k] = v
		end
	end
	local face = Ui.new(opts.class or "Frame", {
		Name = "Face",
		Size = UDim2.fromScale(1, 1),
		Position = UDim2.fromOffset(0, -drop),
		BorderSizePixel = 0,
		ZIndex = if soft then 1 else nil,
		BackgroundColor3 = if opts.colors then Ui.WHITE else (opts.color or Ui.WHITE),
	}, { Ui.new("UICorner", { CornerRadius = UDim.new(0, r) }) })
	if face:IsA("TextButton") then
		face.Text = ""
		face.AutoButtonColor = false
	end
	if opts.colors then
		local c = Ui.colors(opts.colors)
		Ui.gradient(c[1], c[2], opts.split).Parent = face
	end
	-- Every raised block stands on a solid side of its own darker colour (a chunky 3D key it
	-- presses down onto), not a see-through black shadow that greys whatever is behind it.
	if not opts.softShadow and (drop >= 2 or soft) then
		base.BackgroundTransparency = 0
		local ss = base:FindFirstChildOfClass("UIStroke")
		if ss then
			-- The side keeps the dark outline: a coloured edge (a tagged card's gold) drawn on the
			-- side too showed as a second, offset outline under the card (Kegan, 2026-12-11).
			ss.Color = opts.sideStroke or Ui.LINE
			ss.Transparency = opts.strokeTransparency or 0
		end
		-- Screens recolour a block by changing (or swapping) its face's gradient or colour; the
		-- side follows, so a greyed-out button never stands on a green base.
		local function follow()
			if opts.baseColor then
				base.BackgroundColor3 = opts.baseColor
				return
			end
			local g = face:FindFirstChildOfClass("UIGradient")
			if g then
				local keys = g.Color.Keypoints
				base.BackgroundColor3 = keys[#keys].Value:Lerp(Ui.BLACK, 0.38)
			else
				base.BackgroundColor3 = face.BackgroundColor3:Lerp(SIDE, 0.42)
			end
		end
		local watched: UIGradient? = nil
		local function watch()
			local g = face:FindFirstChildOfClass("UIGradient")
			if g and g ~= watched then
				watched = g
				g:GetPropertyChangedSignal("Color"):Connect(follow)
			end
			follow()
		end
		watch()
		face.ChildAdded:Connect(function(ch)
			if ch:IsA("UIGradient") then
				task.defer(watch)
			end
		end)
		if not opts.colors then
			face:GetPropertyChangedSignal("BackgroundColor3"):Connect(follow)
		end
	end
	if th > 0 then
		Ui.stroke(th, opts.strokeColor or Ui.LINE, opts.strokeTransparency).Parent = face
	end
	face.Parent = shadow
	shadow.Parent = props.Parent
	return shadow, face
end

-- Raises a card that's already built (a plain Frame or button with a background): its fill moves
-- into a child, and a solid side of a darker shade shows `px` below it, so it reads as a block
-- standing on the sheet (the plot picker's look). Its own children stay on top. Cards that clip
-- what's in them are left flat (the side would be cut off).
function Ui.lift(card: GuiObject, px: number?, side: Color3?): GuiObject
	local d = px or 3
	if card.ClipsDescendants or card.BackgroundTransparency >= 1 or card:FindFirstChild("Fill") then
		return card
	end
	local corner = card:FindFirstChildOfClass("UICorner")
	local radius = if corner then corner.CornerRadius else UDim.new(0, 0)
	local stroke: UIStroke? = nil
	for _, c in card:GetChildren() do
		if c:IsA("UIStroke") and c.ApplyStrokeMode == Enum.ApplyStrokeMode.Border then
			stroke = c
		end
	end
	local function sideColor(): Color3
		return side or card.BackgroundColor3:Lerp(SIDE, 0.38)
	end
	local sideFrame = Ui.new("Frame", { Name = "Side", ZIndex = -10, BorderSizePixel = 0, Position = UDim2.fromOffset(0, d), Size = UDim2.fromScale(1, 1), BackgroundColor3 = sideColor(), BackgroundTransparency = card.BackgroundTransparency }, { Ui.new("UICorner", { CornerRadius = radius }) })
	local fill = Ui.new("Frame", { Name = "Fill", ZIndex = -9, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), BackgroundColor3 = card.BackgroundColor3, BackgroundTransparency = card.BackgroundTransparency }, { Ui.new("UICorner", { CornerRadius = radius }) })
	if stroke then
		local s2 = stroke:Clone()
		s2.Parent = sideFrame
		stroke.Parent = fill
	end
	local g = card:FindFirstChildOfClass("UIGradient")
	if g then
		g.Parent = fill
	end
	sideFrame.Parent = card
	fill.Parent = card
	card.BackgroundTransparency = 1
	-- A screen that recolours the card later recolours its fill and side.
	card:GetPropertyChangedSignal("BackgroundColor3"):Connect(function()
		fill.BackgroundColor3 = card.BackgroundColor3
		sideFrame.BackgroundColor3 = sideColor()
	end)
	card:GetPropertyChangedSignal("BackgroundTransparency"):Connect(function()
		local t = card.BackgroundTransparency
		if t < 1 then
			fill.BackgroundTransparency = t
			sideFrame.BackgroundTransparency = t
			card.BackgroundTransparency = 1
		end
	end)
	return card
end

-- Raises every card in a menu as it's drawn (Ui.lift): a light, rounded, outlined box in a list
-- or grid, at least card-sized. Attribute Flat on a box keeps it flat.
local function liftable(g: Instance): boolean
	if not (g:IsA("Frame") or (g:IsA("TextButton") and g.Text == "")) then
		return false
	end
	local f = g :: GuiObject
	if f.Name == "Face" or f.Name == "Fill" or f.Name == "Side" or f:GetAttribute("Flat") or f.ClipsDescendants then
		return false
	end
	if f.BackgroundTransparency > 0.3 or not f:FindFirstChildOfClass("UICorner") or f:FindFirstChild("Face") then
		return false
	end
	local c = f.BackgroundColor3
	if c.R + c.G + c.B < 2.4 then
		return false
	end
	local hasStroke = false
	for _, ch in f:GetChildren() do
		if ch:IsA("UIStroke") and ch.ApplyStrokeMode == Enum.ApplyStrokeMode.Border then
			hasStroke = true
		end
	end
	local parent = f.Parent
	local inList = parent ~= nil and (parent:FindFirstChildOfClass("UIListLayout") ~= nil or parent:FindFirstChildOfClass("UIGridLayout") ~= nil)
	local sz = f.Size
	-- (A grid sets its cells' size itself.)
	local tall = sz.Y.Scale > 0 or sz.Y.Offset >= 36 or (parent ~= nil and parent:FindFirstChildOfClass("UIGridLayout") ~= nil)
	return hasStroke and inList and tall
end
-- Raised cards stacked in a column get room between them (crowded menus read as one block). Their
-- outline is drawn outside the box and the raised side hangs 3px below it, so a gap under 14 left
-- the cards touching (Codes & Gifts' like goals were 2px apart).
local ROOMY = 14
local function roomy(d: Instance)
	local list = d.Parent and d.Parent:FindFirstChildOfClass("UIListLayout")
	if list and list.FillDirection == Enum.FillDirection.Vertical and list.Padding.Scale == 0 and list.Padding.Offset < ROOMY then
		list.Padding = UDim.new(0, ROOMY)
	end
end
-- A card, tile or row worth popping in when its menu opens: a sizeable box in a list or grid, or
-- a raised tile (Ui.shadowed), not inside another one that pops.
local function poppable(g: Instance): boolean
	if not g:IsA("GuiObject") or g:IsA("TextLabel") or g:IsA("TextBox") or g:IsA("ScrollingFrame") or g:GetAttribute("Flat") then
		return false
	end
	local f = g :: GuiObject
	if f.Name == "Face" or f.Name == "Fill" or f.Name == "Side" or f.Name == "SoftDrop" or f.Name == "Base" then
		return false
	end
	local parent = f.Parent
	if not parent then
		return false
	end
	local inList = parent:FindFirstChildOfClass("UIListLayout") ~= nil or parent:FindFirstChildOfClass("UIGridLayout") ~= nil
	local raised = f:FindFirstChild("Face") ~= nil
	if not (inList and (f.BackgroundTransparency < 1 or raised)) and not raised then
		return false
	end
	local sz = f.Size
	if not (sz.Y.Scale > 0 or sz.Y.Offset >= 30 or parent:FindFirstChildOfClass("UIGridLayout") ~= nil) then
		return false
	end
	local p: Instance? = parent
	while p do
		if p:GetAttribute("Popped") then
			return false
		end
		if p.Name == "Body" then
			break
		end
		p = p.Parent
	end
	return true
end
-- Cards grow in one after another as a menu opens (the first moment only: a list redrawn later
-- just appears, so a menu that updates itself never jiggles). They ease out like the sheet
-- (Quint, from 88%) and finish with it: a Back bounce from 55% on every card on top of the
-- sheet's own grow read as jiggly, and the last cards landed well after the menu had. A menu
-- taking another's place (Motion.swapping) is just there, cards and all.
local POP_WINDOW = 0.4
-- Moves an object's anchor to its middle without moving it, so a UIScale on it grows and shrinks
-- in place (UIMotion.centre). Motion.scaleOf already does this for its own scales.
Ui.centre = Motion.centre

function Ui.autoLift(root: Instance)
	local born = os.clock()
	local popped = 0
	local still = Motion.swapping
	local T = Motion.Timing
	local function pop(d: Instance)
		if still or not Motion.live() or os.clock() - born > POP_WINDOW or not poppable(d) then
			return
		end
		local g = d :: GuiObject
		g:SetAttribute("Popped", true)
		local sc = Motion.scaleOf(g)
		sc.Scale = 0.88
		local delay = math.min(popped * T.cardStep, T.cardMax)
		popped += 1
		task.delay(delay, function()
			if g.Parent then
				Motion.tween(sc, T.card, { Scale = 1 }, "Quint")
			else
				sc.Scale = 1
			end
		end)
	end
	local function try(d: Instance)
		if d.Parent and liftable(d) then
			Ui.lift(d :: GuiObject, 3)
			roomy(d)
		end
	end
	-- At once (Ui.new parents a box after its children), and again a moment later for a box whose
	-- outline or list comes after it.
	local function check(d: Instance)
		try(d)
		task.defer(try, d)
		task.defer(pop, d)
	end
	for _, d in root:GetDescendants() do
		check(d)
	end
	root.DescendantAdded:Connect(check)
end
-- Lifts what's there now (the previews, whose stand-in engine never fires DescendantAdded).
function Ui.liftAll(root: Instance)
	for _, d in root:GetDescendants() do
		if d.Parent and d:IsDescendantOf(root) and liftable(d) and d:FindFirstAncestor("Body") then
			Ui.lift(d :: GuiObject, 3)
			roomy(d)
		end
	end
end

-- The glossy bevel inside a button: a light line along the top and a darker band along the bottom
-- (the web's inset box-shadows).
function Ui.bevel(face: GuiObject, radius: number, top: number?, bottom: number?)
	local t = top or 0.55
	local b = bottom or 0.82
	Ui.new("Frame", {
		Name = "Gloss",
		ZIndex = 0,
		BorderSizePixel = 0,
		BackgroundColor3 = Ui.WHITE,
		BackgroundTransparency = t,
		Position = UDim2.fromOffset(math.floor(radius * 0.6), 1),
		Size = UDim2.new(1, -math.floor(radius * 1.2), 0, 3),
		Parent = face,
	}, { Ui.round() })
	Ui.new("Frame", {
		Name = "Shade",
		ZIndex = 0,
		BorderSizePixel = 0,
		BackgroundColor3 = Ui.BLACK,
		BackgroundTransparency = b,
		Position = UDim2.new(0, math.floor(radius * 0.6), 1, -5),
		Size = UDim2.new(1, -math.floor(radius * 1.2), 0, 4),
		Parent = face,
	}, { Ui.round() })
end

-- Presses a button down onto its shadow while it's held (the web's :active translateY), springs
-- it back up, and taps (UIMotion).
local function press(face: GuiButton, _drop: number)
	Motion.bindButton(face)
end

-- A bevelled colour button. colors: a gradient name. Returns the laid-out frame and the face (a
-- TextButton whose Activated runs onClick); put its icon and words in the face.
-- ── One tap is enough (Kegan, 2026-12-14: "took about 3 clicks to open this advent calendar") ──
-- A menu's dim backdrop closes the menu when tapped. Two things made a tap do nothing useful:
-- - a quick second click (a double click, or an impatient tap while the menu was still building)
--   landed on the backdrop the first click had just opened, and closed the menu again;
-- - with a menu open, a HUD key sat under the backdrop, so tapping it only closed the menu and it
--   took another tap to do what the key does.
-- So a backdrop ignores taps for TAP_GUARD seconds after it appears, and a tap on it over a HUD key
-- runs that key's action (Ui.keyUnder). Buttons made with Ui.button, or wired with Ui.onTap,
-- are found that way.
Ui.TAP_GUARD = 0.35
local tapActions: { [Instance]: () -> () } = setmetatable({}, { __mode = "k" }) :: any
-- Connects a button's tap and remembers it, so a backdrop over it can pass the tap on.
function Ui.onTap(button: GuiButton, fn: () -> ()): RBXScriptConnection
	tapActions[button] = fn
	return button.Activated:Connect(fn)
end
-- The action a button was wired to with Ui.onTap (tools/studio/MenuAudit taps tabs with it).
function Ui.actionOf(button: Instance): (() -> ())?
	return tapActions[button]
end
-- The screen point of a tap, in the same terms as AbsolutePosition on a ScreenGui that ignores the
-- GUI inset (the HUD's): an InputObject's Position starts under Roblox's top bar.
function Ui.tapPoint(input: any, gui: Instance): Vector2?
	if typeof(input) ~= "Instance" or not input:IsA("InputObject") then
		return nil
	end
	local p = Vector2.new(input.Position.X, input.Position.Y)
	local sg = gui:FindFirstAncestorOfClass("ScreenGui") or (if gui:IsA("ScreenGui") then gui else nil)
	if sg and (sg :: ScreenGui).IgnoreGuiInset then
		local ok, inset = pcall(function(): Vector2
			return (game:GetService("GuiService"):GetGuiInset())
		end)
		if ok then
			p += inset :: Vector2
		end
	end
	return p
end
-- The HUD key (a button under `root` that isn't on a menu or pop-up) at screen point p, and its action.
function Ui.keyUnder(root: Instance, p: Vector2): (GuiButton?, (() -> ())?)
	for b, fn in tapActions do
		if b.Parent and b:IsDescendantOf(root) and b:IsA("GuiButton") then
			-- Shown all the way up, and not inside another button (a menu's or pop-up's backdrop).
			local ok = b.Visible
			local a = b.Parent
			while ok and a and a ~= root do
				if a:IsA("GuiButton") or (a:IsA("GuiObject") and not a.Visible) then
					ok = false
				end
				a = a.Parent
			end
			if ok then
				local at, size = b.AbsolutePosition, b.AbsoluteSize
				if p.X >= at.X and p.X <= at.X + size.X and p.Y >= at.Y and p.Y <= at.Y + size.Y then
					return b, fn
				end
			end
		end
	end
	return nil, nil
end
-- Set while a backdrop passes a tap on to a HUD key: the backdrop (Hud reads it so tapping the open
-- menu's own key closes it).
Ui.tapThrough = nil :: Instance?

function Ui.button(props: { [string]: any }, colors: string, onClick: (() -> ())?, opts: { [string]: any }?): (Frame, TextButton)
	local o: { [string]: any } = opts or {}
	local r = o.radius or 14
	local drop = o.drop or 3
	local shadow, face = Ui.shadowed(props, { radius = r, stroke = o.stroke or 2.5, drop = drop, dark = o.dark or 0.3, class = "TextButton", colors = colors, split = o.split, strokeColor = o.strokeColor, soft = o.soft })
	if not o.flat then
		Ui.bevel(face, r, o.gloss, o.shade)
	end
	if o.text then
		local want = o.textSize or 18
		local fitting = false
		local label = Ui.text({ Name = "Label", Text = o.text, TextSize = want, Size = UDim2.fromScale(1, 1), TextColor3 = o.textColor or Ui.WHITE, Stroke = o.textStroke, Shadow = o.textShadow, StrokeColor = o.textStrokeColor, Parent = face })
		-- The words never spill past the button's sides: on a narrow button (a phone, a long
		-- translation, "MY CARS" between two arrows) they step down until they fit with room on
		-- both sides. Measured in UI units (Ui.scaleOf), not screen pixels.
		local function fit()
			local w = face.AbsoluteSize.X / Ui.scaleOf(face)
			if w <= 1 or label.Text == "" then
				return
			end
			local size = Ui.fitSize(label.Text, want, w - 16, math.min(12, want))
			if size ~= label.TextSize then
				fitting = true
				Ui.setTextSize(label, size)
				fitting = false
			end
		end
		-- (A size another script sets later is the new size to aim for.)
		label:GetPropertyChangedSignal("TextSize"):Connect(function()
			if not fitting then
				want = label.TextSize
				fit()
			end
		end)
		face:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
		label:GetPropertyChangedSignal("Text"):Connect(fit)
		task.defer(fit)
	end
	press(face, drop)
	if onClick then
		Ui.onTap(face, onClick)
	end
	return shadow, face
end

-- The web's green "buy" button (theme.css .buy): a green bevel with a dark green outline and white
-- lettering. kind: "green", "garage" (the blue .alt), "broke" or "grey" (locked).
local BUY_EDGE = { green = "#1d6b22", garage = "#123d8a", broke = "#8a1020", grey = "#b0bec5" }
local function plainBuy(props: { [string]: any }, text: string, kind: string?, onClick: (() -> ())?, textSize: number?): (Frame, TextButton)
	local k = kind or "green"
	local grey = k == "grey"
	return Ui.button(props, k, onClick, {
		radius = 12,
		stroke = 2,
		drop = 3,
		dark = 0.2,
		strokeColor = Color3.fromHex(BUY_EDGE[k] or BUY_EDGE.green),
		flat = grey,
		text = text,
		textSize = textSize or 17,
		textColor = if grey then Color3.fromHex("#546e7a") else Ui.WHITE,
		textShadow = if grey then nil else 1.5,
		textStrokeColor = Color3.fromHex("#0f2a12"),
	})
end
-- (Ready-to-take buttons shine: see Ui.buy's wrapper below.)
local READY = { "Collect", "Claim", "Redeem", "Open" }
function Ui.buy(props: { [string]: any }, text: string, kind: string?, onClick: (() -> ())?, textSize: number?): (Frame, TextButton)
	local shadow, face = plainBuy(props, text, kind, onClick, textSize)
	if (kind or "green") == "green" then
		for _, w in READY do
			if string.find(text, w, 1, true) then
				Ui.shine(face)
				break
			end
		end
	end
	return shadow, face
end

-- How much the UIScales over a GUI object shrink or grow it: AbsoluteSize, AbsolutePosition and
-- TextBounds are screen pixels, so divide by this to lay things out in UI units (a laptop's HUD
-- runs below 1, and a screen-pixel width read as UI units drew things off centre, 2026-12-26).
function Ui.scaleOf(g: Instance): number
	local k = 1
	local p: Instance? = g
	while p and not p:IsA("LayerCollector") do
		local us = p:FindFirstChildOfClass("UIScale")
		if us and us.Scale > 0 then
			k *= us.Scale
		end
		p = p.Parent
	end
	return k
end

-- A button's words in capitals (on a pop-up's prize card): Luckiest Guy's lowercase letters are
-- smaller capitals of their own, so "Collect!" drew a short "e" among tall letters (Kegan's Mac,
-- 2026-12-26). Translated first, since the dictionaries hold the written words, not capitals; a
-- card lives seconds, so its button isn't swapped again on a language change.
function Ui.caps(face: GuiObject, text: string)
	local label = face:FindFirstChild("Label") :: TextLabel?
	if label then
		label:SetAttribute("NoI18n", true)
		-- (The written words, for the test harness that presses buttons by what they say.)
		label:SetAttribute("Words", text)
		label.Text = string.upper(Ui.translate(text))
		-- (Its letters over the shadow follow on Roblox; the preview emulator fires no signals.)
		local face2 = label:FindFirstChild("Face") :: TextLabel?
		if face2 then
			face2.Text = label.Text
		end
	end
end

-- A light that sweeps across a button now and then: something is ready to take (Collect, Claim, a
-- free roll). The words hold still: pulsing them jumped from one whole pixel size to the next,
-- which looked choppy (Kegan, 2026-12-28). Off with Reduced Motion.
-- (`phase`: seconds into the cycle it starts, so a row of shines sweeps one after another.)
-- (One light to a button: a second call, with its own timing, takes the first one's place. Ui.buy
-- adds one to "Collect!" by itself, and a pop-up adding its own had two sweeping out of step.)
function Ui.shine(face: GuiObject, every: number?, phase: number?)
	local before = face:FindFirstChild("Shine")
	if before then
		before:Destroy()
	end
	local r = face:FindFirstChildOfClass("UICorner")
	local shine = Ui.new("Frame", { Name = "Shine", ZIndex = 5, BorderSizePixel = 0, BackgroundColor3 = Ui.WHITE, BackgroundTransparency = 0.35, Size = UDim2.fromScale(1, 1), Active = false, Parent = face }, {
		Ui.new("UICorner", { CornerRadius = if r then r.CornerRadius else UDim.new(0, 12) }),
	})
	local grad = Ui.new("UIGradient", { Rotation = 20, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.4, 1), NumberSequenceKeypoint.new(0.5, 0.2), NumberSequenceKeypoint.new(0.6, 1), NumberSequenceKeypoint.new(1, 1) }), Offset = Vector2.new(-1, 0), Parent = shine })
	local period = every or 2.4
	Motion.loop(shine, function(t: number)
		local k = ((t + (phase or 0)) % period) / 0.7
		grad.Offset = Vector2.new(if k < 1 then -1 + 2 * k else 1, 0)
	end)
	return shine
end

-- The red close button with a white X (theme.css .close).
function Ui.closeButton(props: { [string]: any }, onClick: () -> ()): Frame
	local shadow, face = Ui.button(props, "red", onClick, { radius = 12, stroke = 3, drop = 3, dark = 0.35 })
	Icons.draw("close", face, 16, Ui.WHITE, nil, UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
	-- The tutorial points a new player who wanders into another menu at its X (client/Popups/Tutorial).
	face:SetAttribute("Tut", "close")
	return shadow
end

-- A navy counter pill (theme.css .pill / .my-cars): navy gradient, outline, drop shadow.
function Ui.pill(props: { [string]: any }, radius: number?): (Frame, Frame)
	-- A touch softer than the web's 2.5px near-black outline: on Roblox that edge reads hard and
	-- jagged at HUD sizes, so it's a little thinner, a little see-through, with a lighter drop.
	local shadow, face = Ui.shadowed(props, { radius = radius or 20, stroke = 2, strokeTransparency = 0.25, drop = 3, dark = 0.25, colors = "navy" })
	Ui.new("Frame", {
		Name = "Gloss",
		ZIndex = 0,
		BorderSizePixel = 0,
		BackgroundColor3 = Ui.WHITE,
		BackgroundTransparency = 0.78,
		Position = UDim2.fromOffset(10, 1),
		Size = UDim2.new(1, -20, 0, 2),
		Parent = face,
	}, { Ui.round() })
	return shadow, face
end

-- A toast, as the web's .toast: navy with an outline.
-- Toast words: 20px (at 16 a phone, with the HUD shrunk to two thirds, drew 10px words), and
-- wrapped past 540 so a long one never runs off an upright phone (591 of the HUD's units across).
Ui.TOAST_TEXT = 20
Ui.TOAST_MAX = 540
-- A card's coloured top strip with its top corners rounded like the card's (radius), the bottom
-- ones square: a card's ClipsDescendants doesn't clip to its round corners, so a plain strip's
-- square corners stuck out of it (Kegan, 2026-12-21: "Why are these edges not round").
-- from/to: the strip's own gradient (Ui.gradient), carried on by the square filler under its middle.
function Ui.roundTop(head: GuiObject, radius: number, from: string, to: string)
	Ui.corner(radius).Parent = head
	local fill = Ui.new("Frame", { Name = "Square", Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromScale(1, 0.5), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, ZIndex = head.ZIndex - 1, Parent = head })
	-- (The strip's gradient runs top to bottom: the filler carries its lower half.)
	local a, b = Color3.fromHex(from), Color3.fromHex(to)
	Ui.new("UIGradient", { Rotation = 90, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, a:Lerp(b, 0.5)), ColorSequenceKeypoint.new(1, b) }), Parent = fill })
end

-- The filled part of a rounded progress bar `height` tall. Never narrower than the bar is tall:
-- a thin sliver of a fill has nearly square ends, so it stuck out of the bar's round one.
function Ui.barFill(fill: GuiObject, height: number): any
	local least = Ui.new("UISizeConstraint", { Parent = fill })
	local function fit()
		local some = fill.Size.X.Scale > 0 or fill.Size.X.Offset > 0
		least.MinSize = Vector2.new(if some then height else 0, 0)
	end
	fit()
	fill:GetPropertyChangedSignal("Size"):Connect(fit)
	return fill
end

-- Set by client/Hud: where news toasts go that other modules drop straight into the HUD's Toasts
-- list (a tourist bus, the Hub's events). Hud holds them while a menu or pop-up covers the screen:
-- one sat over Daily Rewards' CLAIM and Lucky Roll's meter (Studio check 2026-12-25). Hud's own
-- toasts (menu feedback) come through with Ui.inHud set and are drawn here as before.
Ui.newsToast = nil :: ((text: string) -> boolean)?
Ui.inHud = false

function Ui.toast(parent: Instance, text: string, order: number): Frame
	if not Ui.inHud and Ui.newsToast and parent.Name == "Toasts" and (Ui.newsToast :: any)(text) then
		-- (Held for later: callers get a frame that's never shown, for their Motion.out.)
		return Instance.new("Frame")
	end
	-- A ✓ in the words is drawn as the game's own tick after them, centred on the line: the
	-- title font has no ✓, so Roblox drew a fallback one off the line ("Checkpoint ✓", Kegan
	-- 2026-12-21: "Check mark is misaligned").
	local tick = string.find(text, "✓", 1, true) ~= nil
	if tick then
		text = string.gsub(string.gsub(string.gsub(text, "%s*✓%s*", " "), "^%s+", ""), "%s+$", "")
	end
	local TICK, TICK_GAP = 22, 3
	local extra = if tick then TICK + TICK_GAP else 0
	-- Sized from the measured words, not AutomaticSize: padding on both the base and the face
	-- pushed the face 16px in from each end, so a dark slab stuck out both sides of every toast.
	local fit = game:GetService("TextService"):GetTextSize(Ui.translate(text), Ui.TOAST_TEXT, Ui.displayEnum(Ui.TOAST_TEXT), Vector2.new(Ui.TOAST_MAX, 1000))
	-- (A measure that didn't wrap still counts its lines.)
	local lines = math.ceil(fit.X / Ui.TOAST_MAX - 0.001)
	-- (A little slack: drawn letters can run wider than the measure, and a word went missing off the
	-- end of a hint on a phone.)
	local w = math.min(math.ceil(fit.X * 1.05), Ui.TOAST_MAX) + 4
	local h = math.max(44, math.ceil(math.ceil(fit.Y) * math.max(1, lines) * 1.18) + 16)
	local shadow, face = Ui.shadowed({ Size = UDim2.fromOffset(w + 36 + extra, h), LayoutOrder = order, Parent = parent }, { radius = 14, stroke = 2.5, drop = 3, colors = "navy" })
	local words = Ui.text({ Text = text, TextSize = Ui.TOAST_TEXT, TextWrapped = true, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, -extra / 2, 0.5, 1), Size = UDim2.fromOffset(w, h - 8), Shadow = 2, Parent = face })
	-- (Two lines with room between: at Roblox's own spacing one's outline ran into the next's.)
	words.LineHeight = 1.18
	if tick then
		local Icons = require(script.Parent.Icons) :: any
		Icons.draw("check", face, TICK, Color3.fromHex("#6ee06a"), nil, UDim2.new(0.5, w / 2 - extra / 2 + TICK_GAP, 0.5, 0), Vector2.new(0, 0.5))
	end
	-- It pops in (the web's .toast animation: pop). Motion.out sends it away.
	Motion.pop(shadow, 0.22, 0.8)
	return shadow
end

-- The web's Panel (Menus.tsx): the town dims behind a light blue sheet with a thick outline, a
-- blue title bar with the outlined title, and a red X. A tap beside the sheet closes it too.
-- opts: wide (the 860px sheets), width, height, onClose, bodyPadding. Returns the overlay (destroy
-- it to close), the sheet, the body to fill and the title bar (for extra bits before the X).
-- What a panel's title bar and edges take of its height: the rest is its body.
Ui.PANEL_CHROME = 85
-- Fits a panel to its contents once they're known: its body `bodyH` tall, up to its `most` (the
-- height it opened with), so a short list doesn't leave half the card empty.
function Ui.fitPanel(sheet: Instance, bodyH: number, most: number)
	local shadow = sheet.Parent :: Instance
	local limit = shadow:FindFirstChildOfClass("UISizeConstraint")
	if limit then
		limit.MaxSize = Vector2.new(limit.MaxSize.X, math.min(most, bodyH + Ui.PANEL_CHROME))
	end
end
-- How wide a panel asked to be `w` wide comes out: on a phone (the HUD shrunk under 0.8) a narrow
-- menu used under half the screen, with tiny words in a thin column, so it takes at least 700 of the
-- HUD's units (about 460 px) there.
function Ui.panelWidth(gui: Instance, w: number): number
	local scale = gui:FindFirstChildOfClass("UIScale")
	return if scale and scale.Scale < 0.8 then math.max(w, 700) else w
end
function Ui.panel(gui: Instance, title: string, opts: { [string]: any }): (TextButton, Frame, Frame, Frame)
	local overlay = Ui.new("TextButton", {
		Name = "Panel",
		Text = "",
		AutoButtonColor = false,
		ZIndex = 20,
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromHex("#0a1630"),
		-- A light dim (was 0.45, which read as the whole screen going dark).
		BackgroundTransparency = 0.6,
		BorderSizePixel = 0,
		Parent = gui,
	})
	-- Tapping the backdrop closes the menu, but not in the first moment (the second click of a
	-- double click closed the menu it had just opened); over a HUD key it does that key's job.
	local born = os.clock()
	overlay.Activated:Connect(function(input: any)
		if os.clock() - born < Ui.TAP_GUARD then
			return
		end
		local p = Ui.tapPoint(input, gui)
		local action: (() -> ())? = nil
		if p then
			action = select(2, Ui.keyUnder(gui, p))
		end
		if action then
			Ui.tapThrough = overlay
			local ok, err = pcall(action :: any)
			Ui.tapThrough = nil
			if not ok then
				warn(err)
			end
			return
		end
		opts.onClose()
	end)
	-- The backdrop doesn't press or grow under the mouse like a button.
	overlay:SetAttribute("NoMotion", true)
	local w = if opts.wide then 860 else (opts.width or 460)
	local h = if opts.wide then 900 else (opts.height or 600)
	-- (keepWidth: a menu laid out to its own fixed width, as the Menu's.)
	local scale = gui:FindFirstChildOfClass("UIScale")
	if not opts.keepWidth then
		w = Ui.panelWidth(gui, w)
	end
	local shadow, sheet = Ui.shadowed({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 4),
		Size = UDim2.new(1, -200, 1, -40),
		Parent = overlay,
	}, { radius = 24, stroke = 4, drop = 8, soft = 10, dark = 0.4, color = Ui.WHITE, baseColor = Color3.fromHex("#2b5cb5"), class = "TextButton" })
	-- A soft light from the top, as the plot picker's card.
	Ui.gradient("#f4f8fe", "#dbe7f7").Parent = sheet
	-- The sheet takes taps so they don't fall through to the overlay and close it.
	sheet.Selectable = false
	sheet:SetAttribute("SinkTaps", true)
	shadow:SetAttribute("MotionSheet", true)
	Ui.new("UISizeConstraint", { MaxSize = Vector2.new(w, h), Parent = shadow })
	-- Keep the sheet clear of Roblox's own buttons in the top bar, and of the HUD's side columns
	-- (Robux STORE on the left, the button column and RACE on the right, ~94 of the HUD's units
	-- each): on a small phone a wide menu ran over them. (Hud hides the counters, bottom buttons
	-- and top keys a menu still covers.)
	-- (The top bar's height is in screen pixels and the sheet's offsets in the HUD's scaled units:
	-- on a phone, where the HUD is drawn at ~0.66, the raw pixels left the sheet's top, and the
	-- Race menu's back arrow on it, under Roblox's menu button. Kegan's phone, 2026-12-26.)
	local function clearTopbar()
		local _, top = Ui.topbarInset()
		local k = Ui.scaleOf(overlay)
		local units = if top > 0 then top / k + 4 else 0
		shadow.Position = UDim2.new(0.5, 0, 0.5, 4 + units / 2)
		shadow.Size = UDim2.new(1, -200, 1, -40 - units)
	end
	clearTopbar()
	pcall(function()
		game:GetService("GuiService"):GetPropertyChangedSignal("TopbarInset"):Connect(clearTopbar)
	end)
	if scale then
		scale:GetPropertyChangedSignal("Scale"):Connect(clearTopbar)
	end
	local head = Ui.new("Frame", { Name = "Head", Size = UDim2.new(1, 0, 0, 61), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, Parent = sheet }, {
		Ui.corner(21),
		Ui.gradient(Ui.COLORS.head[1], Ui.COLORS.head[2]),
	})
	-- Square off the bar's bottom corners, then its navy bottom edge. (The square piece carries on
	-- the bar's own colours from where it starts, and is white under them like the bar: on a blue
	-- one the two blues multiplied, and the bar changed colour in a hard line half way down.)
	local top, foot = Color3.fromHex(Ui.COLORS.head[1]), Color3.fromHex(Ui.COLORS.head[2])
	Ui.new("Frame", { Name = "HeadFoot", Size = UDim2.new(1, 0, 0, 24), Position = UDim2.new(0, 0, 1, -24), BorderSizePixel = 0, BackgroundColor3 = Ui.WHITE, ZIndex = 0, Parent = head }, {
		Ui.new("UIGradient", { Rotation = 90, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, top:Lerp(foot, 37 / 61)), ColorSequenceKeypoint.new(1, foot) }) }),
	})
	Ui.new("Frame", { Size = UDim2.new(1, 0, 0, 3), Position = UDim2.new(0, 0, 1, -3), BorderSizePixel = 0, BackgroundColor3 = Ui.LINE, ZIndex = 2, Parent = head })
	Ui.new("Frame", { Name = "Gloss", ZIndex = 0, BorderSizePixel = 0, BackgroundColor3 = Ui.WHITE, BackgroundTransparency = 0.55, Position = UDim2.fromOffset(18, 5), Size = UDim2.new(1, -36, 0, 5), Parent = head }, {
		Ui.round(),
		-- (The whole width, fading at both ends: it used to stop short of the X in a hard end.)
		Ui.new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.12, 0), NumberSequenceKeypoint.new(0.88, 0), NumberSequenceKeypoint.new(1, 1) }) }),
	})
	local long = #title > 14
	-- Anchored 60% down its height, where the web's title grows from when it pops in.
	local titleLabel = Ui.text({
		Name = "Title",
		Text = title,
		TextSize = if long then 25 else 32,
		TextXAlignment = Enum.TextXAlignment.Left,
		AnchorPoint = Vector2.new(0, 0.6),
		Position = UDim2.new(0, 18, 0.6, -1.2),
		Size = UDim2.new(1, -170, 1, -12),
		Stroke = if long then 2.5 else 3,
		Shadow = 4,
		Parent = head,
	})
	Ui.closeButton({ Name = "Close", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(42, 42), Parent = head }, opts.onClose)
	local extras = Ui.new("Frame", {
		Name = "Extras",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -62, 0.5, -1),
		Size = UDim2.fromOffset(0, 40),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		Parent = head,
	}, { Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }) })
	local pad = opts.bodyPadding or 14
	local body = Ui.new("Frame", {
		Name = "Body",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(pad, 61 + (opts.bodyTop or 10)),
		Size = UDim2.new(1, -pad * 2, 1, -61 - (opts.bodyTop or 10) - 14),
		Parent = sheet,
	})
	-- Its cards stand up off the sheet as raised blocks.
	Ui.autoLift(body)
	-- It rises in with the menu sound (Motion, UIMotion).
	Motion.panelIn(overlay, shadow, titleLabel)
	return overlay, sheet, body, extras
end

-- How wide a line of text in the display face (Fredoka One) is, in pixels.
local TextService = game:GetService("TextService")
-- (Measured in the language it will show in: client/Lang sets Ui.translate.)
Ui.translate = function(text: string): string
	return text
end
-- The count badge on a HUD key's top-right corner (Goals, Codes, Deals, mail...): one size, one
-- spot, a white ring, and as wide as its number needs (20 px round for one digit). Returns the
-- badge and its label; Ui.setText on the label resizes it.
function Ui.badge(face: GuiObject, color: Color3?, textColor: Color3?, name: string?): (Frame, TextLabel)
	local b = Ui.new("Frame", { Name = name or "Badge", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 7, 0, -7), Size = UDim2.fromOffset(20, 20), BackgroundColor3 = color or Color3.fromHex("#e53935"), Visible = false, ZIndex = 5, Parent = face }, { Ui.corner(10), Ui.stroke(2, Ui.WHITE) })
	local l = Ui.text({ Text = "", TextSize = 12, TextColor3 = textColor or Ui.WHITE, Size = UDim2.fromScale(1, 1), ZIndex = 5, Parent = b })
	local function fit()
		b.Size = UDim2.fromOffset(math.max(20, math.ceil(Ui.textWidth(l.Text, 12)) + 10), 20)
	end
	l:GetPropertyChangedSignal("Text"):Connect(fit)
	fit()
	return b, l
end

-- A key in the top-right HUD row. Every key there is this one tile: white, HUD_TILE square, the
-- same corner, outline and drop, a 24px full-colour icon in the middle, and its count on Ui.badge
-- at the same corner. The slot is HUD_TILE + 8 tall so the faces share one centre line with the
-- trophy pill (Hud.luau).
Ui.HUD_TILE = 38
function Ui.hudTile(row: Instance, name: string, order: number, icon: string?, onClick: (() -> ())?): (Frame, TextButton, TextLabel?)
	local t = Ui.HUD_TILE
	local slot = Ui.new("Frame", { Name = name, Size = UDim2.fromOffset(t + 5, t + 8), BackgroundTransparency = 1, LayoutOrder = order, Parent = row })
	local _, face = Ui.button({ Name = `{name}Button`, Position = UDim2.fromOffset(2.5, 5.5), Size = UDim2.fromOffset(t, t), Parent = slot }, "white", onClick, { radius = 12, stroke = 2.5, drop = 3, split = 0.5, flat = true })
	local label: TextLabel? = nil
	if icon then
		label = Ui.emojiIcon({ Name = "Icon", Text = icon, TextSize = 24, Size = UDim2.fromScale(1, 1), Parent = face })
	end
	return slot, face :: TextButton, label
end

-- Roblox's own buttons (menu, chat) at the top bar's left end: how far right they reach and how
-- tall the bar is, in screen pixels (0, 0 where there's no bar). The emulator sets Ui.topbar.
Ui.topbar = nil :: { left: number, height: number }?
function Ui.topbarInset(): (number, number)
	if Ui.topbar then
		return Ui.topbar.left, Ui.topbar.height
	end
	local ok, inset = pcall(function()
		return game:GetService("GuiService").TopbarInset
	end)
	if ok and inset and inset.Height > 0 then
		return inset.Min.X, inset.Height
	end
	return 0, 0
end

-- Keeps a full-screen page's top-left item (a title, a back button) clear of Roblox's own buttons:
-- on a screen that ignores the GUI inset it starts right of them, `pad` past their end. `scale`
-- is the item's UIScale (its offsets are in scaled units).
function Ui.clearTopLeft(g: GuiObject, x: number, pad: number?, scale: number?)
	-- (A stretched item gives up the width it moved by, so its right end stays put.)
	local w0 = g.Size.X.Offset
	local function fit()
		local left = Ui.topbarInset()
		local s = scale or 1
		local want = if left > 0 then math.max(x, (left + (pad or 8)) / s) else x
		g.Position = UDim2.new(g.Position.X.Scale, want, g.Position.Y.Scale, g.Position.Y.Offset)
		if g.Size.X.Scale > 0 then
			g.Size = UDim2.new(g.Size.X.Scale, w0 - (want - x), g.Size.Y.Scale, g.Size.Y.Offset)
		end
	end
	fit()
	pcall(function()
		local c = game:GetService("GuiService"):GetPropertyChangedSignal("TopbarInset"):Connect(fit)
		g.Destroying:Connect(function()
			c:Disconnect()
		end)
	end)
end

function Ui.textWidth(text: string, size: number, font: Enum.Font?): number
	return TextService:GetTextSize(Ui.translate(text), size, font or Ui.displayEnum(size), Vector2.new(10000, 1000)).X
end

-- The biggest whole text size, from `size` down to `minSize` (default 8), at which `text` is no wider
-- than `width` (each line, when it has \n). `font` (an Enum.Font) measures another face; by default
-- the display face Ui.text gives that size. For labels that must fit a fixed box without TextScaled
-- (which can't lift Luckiest Guy's high capitals, and which previews can't show).
function Ui.fitSize(text: string, size: number, width: number, minSize: number?, font: Enum.Font?): number
	local low = minSize or 8
	local s = math.floor(size)
	while s > low do
		local widest = 0
		for _, line in string.split(Ui.translate(text), "\n") do
			widest = math.max(widest, TextService:GetTextSize(line, s, font or Ui.displayEnum(s), Vector2.new(10000, 1000)).X)
		end
		if widest <= width then
			return s
		end
		s -= 1
	end
	return low
end

-- One sizing scale for menu controls, so buttons stay in proportion across menus (phone first):
-- seg: a segmented picker's height; sm: a small row button; md: a normal action; lg: a menu's one
-- main button (Buy, Race). Text sizes go with them.
Ui.SIZE = { seg = 34, sm = 32, md = 40, lg = 48 }
Ui.TEXT = { seg = 14, sm = 14, md = 16, lg = 18 }

-- The web's segmented picker (.seg): one rounded blue-grey track, the picked choice a raised white
-- pill on it. Compact filter switches (Leaderboards, Settings) instead of rows of big buttons.
-- props: Position/Size/LayoutOrder/Name for the track (height defaults to Ui.SIZE.seg).
function Ui.seg(parent: Instance, props: { [string]: any }, items: { { id: string, label: string } }, value: string, onPick: (string) -> ()): Frame
	local box = Ui.new("Frame", { Name = "Seg", Size = UDim2.new(1, 0, 0, Ui.SIZE.seg), BackgroundColor3 = Ui.SEG, Parent = parent }, { Ui.corner(12) })
	-- Sunk into the sheet: a shade along the track's top edge.
	Ui.new("Frame", { Name = "Inset", ZIndex = 0, BorderSizePixel = 0, BackgroundColor3 = Ui.BLACK, BackgroundTransparency = 0.9, Position = UDim2.fromOffset(6, 1), Size = UDim2.new(1, -12, 0, 3), Parent = box }, { Ui.round() })
	for k, v in props do
		if k ~= "TextSize" then
			(box :: any)[k] = v
		end
	end
	local n = #items
	local textSize = props.TextSize or Ui.TEXT.seg
	for i, it in items do
		local sel = it.id == value
		-- The picked pill is a little raised block: a blue-grey side under its face.
		if sel then
			Ui.new("Frame", { Name = "Side", ZIndex = 1, BorderSizePixel = 0, BackgroundColor3 = Ui.TAB_EDGE, Position = UDim2.new((i - 1) / n, 3, 0, 5), Size = UDim2.new(1 / n, -6, 1, -7), Parent = box }, { Ui.corner(9) })
		end
		local b = Ui.new("TextButton", {
			ZIndex = 2,
			Name = it.id,
			Text = "",
			AutoButtonColor = false,
			Position = UDim2.new((i - 1) / n, 3, 0, if sel then 2 else 3),
			Size = UDim2.new(1 / n, -6, 1, -7),
			BackgroundColor3 = Ui.WHITE,
			BackgroundTransparency = if sel then 0 else 1,
			Parent = box,
		}, { Ui.corner(9) })
		-- A pill, not a game button: no hover grow or press bounce.
		b:SetAttribute("NoMotion", true)
		if sel then
			Ui.stroke(1, Ui.BLACK, 0.85).Parent = b
		end
		Ui.text({ Text = it.label, TextSize = textSize, TextColor3 = if sel then Ui.INK else Color3.fromHex("#546e7a"), TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(4, 0), Size = UDim2.new(1, -8, 1, 0), Parent = b })
		Ui.onTap(b, function()
			if not sel then
				onPick(it.id)
			end
		end)
	end
	return box
end

-- The web's SheetTabs: a row of tabs, each as wide as its label (flex: 1 0 auto), sharing out the
-- room left so they reach the row's ends; when they don't fit, the row scrolls sideways and a ›
-- button at its edge shows there are more. The picked one is yellow with a navy outline, the rest
-- white. items: { id, label }. Returns the row and a function to pick a tab (which recolours them;
-- onChange runs on taps). dark: the Cars page's dark strip.
local TAB_GAP = 6
local TAB_PAD = 12
-- On a phone held sideways a menu's tabs stand in a rail down the sheet's left side, under its
-- title bar, instead of a row across its top (Kegan picked it 2026-12-20): a short screen gets
-- that row's height back for the menu's own rows. Only for tabs across the top of a Ui.panel's
-- body; the body moves over and up to fill the room, and the sheet widens by the rail.
-- opts.rail: the rail on every screen (the Social menu; Kegan, 2026-12-26).
Ui.RAIL_W = 172
local function railHost(parent: Instance, o: { [string]: any }): Frame?
	if o.dark or o.noRail then
		return nil
	end
	local sheet = parent.Parent
	if parent.Name ~= "Body" or not sheet or not sheet:FindFirstChild("Head") then
		return nil
	end
	local p = o.position or UDim2.new()
	if p.Y.Scale ~= 0 or p.Y.Offset ~= 0 then
		return nil
	end
	if o.rail then
		return sheet :: Frame
	end
	-- (The HUD's own scale, the outermost one: a menu's pop-in has a UIScale of its own.)
	local scale: UIScale? = nil
	local a: Instance? = sheet
	while a do
		scale = a:FindFirstChildOfClass("UIScale") or scale
		a = a.Parent
	end
	if not scale or scale.Scale >= 0.8 then
		return nil
	end
	return sheet :: Frame
end

function Ui.tabs(parent: Instance, items: { { id: string, label: string } }, value: string, onChange: (string) -> (), opts: { [string]: any }?): (ScrollingFrame, (string) -> ())
	local o: { [string]: any } = opts or {}
	local railSheet = railHost(parent, o)
	if railSheet then
		return Ui.railTabs(railSheet, parent :: Frame, items, value, onChange, o)
	end
	local textSize = o.textSize or 16
	local bg = if o.dark then Color3.fromHex("#0f141d") else Ui.SHEET
	local holder = Ui.new("Frame", {
		Name = "Tabs",
		Size = o.size or UDim2.new(1, 0, 0, 52),
		Position = o.position or UDim2.new(),
		BackgroundColor3 = bg,
		BackgroundTransparency = if o.dark then 0.28 else 0,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Parent = parent,
	})
	-- Widths are worked out from the labels, not left to AutomaticSize: an automatic width inside
	-- a flex row is laid out at one size and drawn at another, so the tabs overlapped.
	local widths: { number } = {}
	local natural = 0
	for i, it in items do
		widths[i] = math.ceil(Ui.textWidth(it.label, textSize, Ui.TITLE_ENUM)) + TAB_PAD * 2
		natural += widths[i] + (if i > 1 then TAB_GAP else 0)
	end
	local row = Ui.new("ScrollingFrame", {
		Name = "Row",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 0,
		ScrollingDirection = Enum.ScrollingDirection.X,
		ElasticBehavior = Enum.ElasticBehavior.Never,
		CanvasSize = UDim2.fromOffset(natural + 28, 0),
		Parent = holder,
	}, {
		Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14), PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 10) }),
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalFlex = Enum.UIFlexAlignment.Fill, Padding = UDim.new(0, TAB_GAP), SortOrder = Enum.SortOrder.LayoutOrder, VerticalAlignment = Enum.VerticalAlignment.Center }),
	})
	-- The line under the tabs sits beside the row, not in it.
	if not o.dark then
		Ui.new("Frame", { Name = "TabsEdge", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 2), BorderSizePixel = 0, BackgroundColor3 = Ui.EDGE, ZIndex = 2, Parent = holder })
	end
	-- The › button, on a strip of the row's colour that the next tab fades out behind.
	local more = Ui.new("Frame", { Name = "More", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0, 64, 1, -2), BackgroundColor3 = bg, BorderSizePixel = 0, Visible = false, ZIndex = 4, Parent = holder }, {
		Ui.new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.4, 0), NumberSequenceKeypoint.new(1, 0) }) }),
	})
	local arrow = Ui.new("TextButton", {
		Name = "Arrow",
		Text = "›",
		FontFace = Ui.DISPLAY,
		TextSize = 26,
		TextColor3 = Ui.WHITE,
		AutoButtonColor = false,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -8, 0.5, -1),
		Size = UDim2.fromOffset(36, 36),
		BackgroundColor3 = Ui.WHITE,
		ZIndex = 5,
		Parent = holder,
	}, { Ui.round(), Ui.stroke(2.5, Ui.LINE), Ui.gradient("#4f9bff", "#2263d6") })
	arrow.Visible = false
	-- opts.fit: when the labels don't fit the row, their words shrink (down to 4 smaller, never
	-- under 13) so every tab shows, before the row falls back to scrolling behind the › button.
	local fitSize = textSize
	local function fit(w: number)
		if not o.fit or w <= 0 then
			return
		end
		local gaps = TAB_GAP * (#items - 1) + 28
		local size = textSize
		local function total(ts: number): number
			local t = gaps
			for _, it in items do
				t += math.ceil(Ui.textWidth(it.label, ts, Ui.TITLE_ENUM)) + TAB_PAD * 2
			end
			return t
		end
		while size > math.max(13, textSize - 4) and total(size) > w do
			size -= 1
		end
		if size == fitSize then
			return
		end
		fitSize = size
		natural = 0
		for i, it in items do
			widths[i] = math.ceil(Ui.textWidth(it.label, size, Ui.TITLE_ENUM)) + TAB_PAD * 2
			natural += widths[i] + (if i > 1 then TAB_GAP else 0)
			local shadow = row:FindFirstChild(it.id) :: Frame?
			if shadow then
				shadow.Size = UDim2.fromOffset(widths[i], 34)
				local label = shadow:FindFirstChild("Label", true) :: TextLabel?
				if label then
					label.TextSize = size
				end
			end
		end
	end
	local function check()
		local w = row.AbsoluteSize.X / Ui.scaleOf(row)
		fit(w)
		-- The canvas is never narrower than the row, so the tabs can stretch across it.
		if w > 0 and row.CanvasSize.X.Offset ~= math.max(natural + 28, w) then
			row.CanvasSize = UDim2.fromOffset(math.max(natural + 28, w), 0)
		end
		local over = w > 0 and row.CanvasPosition.X + w < natural + 28 - 4
		more.Visible = over
		arrow.Visible = over
	end
	arrow.Activated:Connect(function()
		local w = row.AbsoluteSize.X / Ui.scaleOf(row)
		row.CanvasPosition = Vector2.new(math.min(row.CanvasPosition.X + w * 0.7, math.max(0, natural + 28 - w)), 0)
		check()
	end)
	row:GetPropertyChangedSignal("CanvasPosition"):Connect(check)
	row:GetPropertyChangedSignal("AbsoluteSize"):Connect(check)
	local faces: { [string]: TextButton } = {}
	local function pick(id: string)
		for tid, face in faces do
			local on = tid == id
			local g = face:FindFirstChildOfClass("UIGradient")
			local c = if on then Ui.COLORS.tab else Ui.COLORS.white
			if g then
				g.Color = Ui.seq(c[1], if on then c[2] else c[1])
			end
			if not on and o.dark then
				face.BackgroundTransparency = 0.12
			else
				face.BackgroundTransparency = 0
			end
			local s = face:FindFirstChildOfClass("UIStroke")
			if s then
				s.Color = if on then Ui.LINE else Ui.TAB_EDGE
			end
			local label = face:FindFirstChild("Label") :: TextLabel?
			if label then
				label.TextColor3 = if on then Ui.LINE else Ui.MUTED
			end
			local shadow = face.Parent :: Frame
			-- Every tab stands on a solid base: amber under the picked one, blue-grey under the rest
			-- (never a see-through black slab, which read as a dark smear on the dark rows).
			shadow.BackgroundColor3 = if on then Color3.fromHex("#c97a00") else Ui.TAB_EDGE
			shadow.BackgroundTransparency = 0
			local ss = shadow:FindFirstChildOfClass("UIStroke")
			if ss then
				ss.Color = if on then Ui.LINE else shadow.BackgroundColor3
				ss.Transparency = 0
			end
			local gloss = face:FindFirstChild("Gloss") :: Frame?
			if gloss then
				gloss.Visible = on
			end
		end
		-- Bring the picked tab into view, clear of the › strip.
		local w = row.AbsoluteSize.X / Ui.scaleOf(row)
		if w > 0 then
			local left = 14
			for i, it in items do
				if it.id == id then
					local right = left + widths[i]
					if left < row.CanvasPosition.X then
						row.CanvasPosition = Vector2.new(left - 14, 0)
					elseif right > row.CanvasPosition.X + w - 56 then
						row.CanvasPosition = Vector2.new(math.min(right - w + 56, math.max(0, natural + 28 - w)), 0)
					end
					break
				end
				left += widths[i] + TAB_GAP
			end
		end
		check()
	end
	for i, it in items do
		local shadow, face = Ui.shadowed({ Name = it.id, Size = UDim2.fromOffset(widths[i], 34), LayoutOrder = i, Parent = row }, {
			radius = 12,
			stroke = 2,
			drop = 2,
			class = "TextButton",
			colors = "white",
		})
		-- Tabs grow into spare room but never shrink below their label.
		Ui.new("UIFlexItem", { FlexMode = Enum.UIFlexMode.Grow, Parent = shadow })
		local gloss = Ui.new("Frame", { Name = "Gloss", ZIndex = 0, BorderSizePixel = 0, BackgroundColor3 = Ui.WHITE, BackgroundTransparency = 0.5, Position = UDim2.fromOffset(8, 1), Size = UDim2.new(1, -16, 0, 2), Parent = face }, { Ui.round() })
		gloss.Visible = false
		local label = Ui.text({ Name = "Label", Text = it.label, TextSize = fitSize, Size = UDim2.fromScale(1, 1), TextColor3 = Ui.MUTED, Parent = face })
		label:SetAttribute("TitleFace", true) -- (the same face when a full row shrinks its words)
		faces[it.id] = face
		Ui.onTap(face, function()
			Sfx.tab()
			pick(it.id)
			onChange(it.id)
		end)
	end
	pick(value)
	return row, pick
end

-- The phone's rail of tabs (see railHost): one tab under another, as wide as the rail, the picked
-- one gold, on the title bar's blue. Same look and sounds as the row's tabs.
function Ui.railTabs(sheet: Frame, body: Frame, items: { { id: string, label: string } }, value: string, onChange: (string) -> (), o: { [string]: any }): (ScrollingFrame, (string) -> ())
	local W = Ui.RAIL_W
	local rowH = (o.size or UDim2.new(1, 0, 0, 52)).Y.Offset
	local head = sheet:FindFirstChild("Head") :: Frame
	local headH = if head then head.Size.Y.Offset else 61
	local holder = Ui.new("Frame", {
		Name = "Tabs",
		Position = UDim2.fromOffset(0, headH),
		Size = UDim2.new(0, W, 1, -headH),
		BackgroundColor3 = Ui.WHITE,
		BorderSizePixel = 0,
		Parent = sheet,
	}, { Ui.corner(21), Ui.gradient("#3a86ea", Ui.COLORS.head[2]) })
	-- Square corners where it meets the title bar and the sheet (only the sheet's own bottom-left
	-- corner stays round).
	for _, f in { { UDim2.fromOffset(0, 0), UDim2.new(1, 0, 0, 24) }, { UDim2.new(1, -24, 0, 0), UDim2.new(0, 24, 1, 0) } } do
		Ui.new("Frame", { Position = f[1], Size = f[2], BorderSizePixel = 0, BackgroundColor3 = Ui.WHITE, ZIndex = 0, Parent = holder }, { Ui.gradient("#3a86ea", Ui.COLORS.head[2]) })
	end
	Ui.new("Frame", { Name = "RailEdge", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0, 3, 1, 0), BorderSizePixel = 0, BackgroundColor3 = Ui.LINE, ZIndex = 2, Parent = holder })
	local row = Ui.new("ScrollingFrame", {
		Name = "Row",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 0,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ElasticBehavior = Enum.ElasticBehavior.Never,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		ZIndex = 3,
		Parent = holder,
	}, {
		Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 15), PaddingTop = UDim.new(0, 12), PaddingBottom = UDim.new(0, 14) }),
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Vertical, Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	-- The body takes the room the row of tabs had, and the sheet grows by the rail.
	body.Position = UDim2.new(body.Position.X.Scale, body.Position.X.Offset + W, body.Position.Y.Scale, body.Position.Y.Offset - rowH)
	body.Size = UDim2.new(body.Size.X.Scale, body.Size.X.Offset - W, body.Size.Y.Scale, body.Size.Y.Offset + rowH)
	local limit = sheet.Parent and sheet.Parent:FindFirstChildOfClass("UISizeConstraint")
	if limit then
		-- (Kept wider when the menu sets its own width again later.)
		local set = limit.MaxSize.X + W
		limit.MaxSize = Vector2.new(set, limit.MaxSize.Y)
		limit:GetPropertyChangedSignal("MaxSize"):Connect(function()
			if limit.MaxSize.X ~= set then
				set = limit.MaxSize.X + W
				limit.MaxSize = Vector2.new(set, limit.MaxSize.Y)
			end
		end)
	end
	local textSize = 20
	local faces: { [string]: TextButton } = {}
	local function pick(id: string)
		for tid, face in faces do
			local on = tid == id
			local g = face:FindFirstChildOfClass("UIGradient")
			local c = if on then Ui.COLORS.tab else Ui.COLORS.white
			if g then
				g.Color = Ui.seq(c[1], if on then c[2] else c[1])
			end
			local label = face:FindFirstChild("Label") :: TextLabel?
			if label then
				label.TextColor3 = if on then Ui.LINE else Ui.MUTED
			end
			local shadow = face.Parent :: Frame
			shadow.BackgroundColor3 = if on then Color3.fromHex("#c97a00") else Ui.TAB_EDGE
			local gloss = face:FindFirstChild("Gloss") :: Frame?
			if gloss then
				gloss.Visible = on
			end
		end
	end
	for i, it in items do
		local shadow, face = Ui.shadowed({ Name = it.id, Size = UDim2.new(1, 0, 0, 52), LayoutOrder = i, Parent = row }, {
			radius = 12,
			stroke = 2.5,
			drop = 3,
			class = "TextButton",
			colors = "white",
		})
		local gloss = Ui.new("Frame", { Name = "Gloss", ZIndex = 0, BorderSizePixel = 0, BackgroundColor3 = Ui.WHITE, BackgroundTransparency = 0.5, Position = UDim2.fromOffset(8, 2), Size = UDim2.new(1, -16, 0, 3), Parent = face }, { Ui.round() })
		gloss.Visible = false
		local label = Ui.text({ Name = "Label", Text = it.label, TextSize = textSize, TextWrapped = true, Position = UDim2.fromOffset(6, 0), Size = UDim2.new(1, -12, 1, 0), TextColor3 = Ui.MUTED, Parent = face })
		-- (A long label steps down a size or two rather than spill out of its tab.)
		local tw = W - 27 - 12
		-- (Still in the title face, like the tabs above and below it.)
		label:SetAttribute("TitleFace", true)
		Ui.setTextSize(label, Ui.fitSize(it.label, textSize, tw, 13, Ui.TITLE_ENUM))
		faces[it.id] = face
		Ui.onTap(face, function()
			Sfx.tab()
			pick(it.id)
			onChange(it.id)
		end)
	end
	pick(value)
	return row, pick
end

-- A scrolling list or grid, with the web's thin scroll bar.
-- The bar gets its own lane: while the list scrolls, its canvas is that much narrower, so cards end
-- before the bar instead of running under it (Roblox's default lays the bar over the content, and
-- on a scaled-down menu the bar's pixels outgrow the list's few units of right-hand room; Kegan's
-- Collect All list, 2026-12-12). A list that doesn't scroll keeps its full width.
function Ui.scroller(props: { [string]: any }): ScrollingFrame
	local s = Ui.new("ScrollingFrame", {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		ScrollBarImageColor3 = Color3.fromHex("#90a4ae"),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		ScrollingDirection = Enum.ScrollingDirection.Y,
		VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar,
		HorizontalScrollBarInset = Enum.ScrollBarInset.ScrollBar,
	})
	for k, v in props do
		if k ~= "Parent" then
			(s :: any)[k] = v
		end
	end
	s.Parent = props.Parent
	return s
end

-- Keeps a list's scroll across a redraw: a menu drawn again at once (a try-on tapped in it) opens
-- where the one it replaces was scrolled to, as the web's page stays put. `key` names the list
-- (and what's in it); a list drawn later, or for another key, starts at the top.
local scrolls: { [string]: { y: number, gone: number } } = {}
function Ui.keepScroll(s: ScrollingFrame, key: string)
	local was = scrolls[key]
	local mem = { y = 0, gone = math.huge }
	scrolls[key] = mem
	s:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
		mem.y = s.CanvasPosition.Y
	end)
	s.Destroying:Connect(function()
		mem.gone = os.clock()
	end)
	if was and os.clock() - was.gone < 0.5 and was.y > 0 then
		local y = was.y
		mem.y = y
		-- Once the list has laid out and sized its canvas.
		task.defer(function()
			task.wait()
			if s.Parent then
				s.CanvasPosition = Vector2.new(0, y)
			end
		end)
	end
end

-- Pins a try-on bar to the top of its list (the web's .try-bar.on, position: sticky): it sits over
-- the list's frame rather than in it, with a gap of its size kept at its place in the list, so it
-- stays in sight while the list is scrolled down to a picker.
function Ui.sticky(bar: GuiObject, list: ScrollingFrame)
	Ui.new("Frame", { Name = bar.Name .. "Space", LayoutOrder = bar.LayoutOrder, Size = bar.Size, BackgroundTransparency = 1, Parent = list })
	bar.Position = list.Position
	bar.Parent = list.Parent
end

-- Counters as the web game's format.ts: 2,500 / 52.6K / 1.2M.
local UNITS = { "", "K", "M", "B", "T", "Q" }
function Ui.commas(v: number): string
	local s = tostring(math.floor(math.abs(v)))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if out:sub(1, 1) == "," then
		out = out:sub(2)
	end
	return (if v < 0 then "-" else "") .. out
end

function Ui.compact(v: number): string
	local sign = if v < 0 then "-" else ""
	local a = math.abs(math.floor(v))
	if a < 10000 then
		return sign .. Ui.commas(a)
	end
	local i = 1
	while a >= 1000 and i < #UNITS do
		a /= 1000
		i += 1
	end
	local d = if a < 100 then 1 else 0
	local f = 10 ^ d
	local r = math.floor(a * f) / f
	local text = string.format(`%.{d}f`, r):gsub("%.0$", "")
	return sign .. text .. UNITS[i]
end

-- Job timers, as the web's badges (Badges.tsx fmt): 45s, 3m 20s, 75m 00s.
function Ui.clock(seconds: number): string
	local s = math.max(0, math.ceil(seconds))
	if s >= 60 then
		return string.format("%dm %02ds", s // 60, s % 60)
	end
	return `{s}s`
end

-- Short job times for cards: 30s, 4m, 4.5m, 2h.
function Ui.every(seconds: number): string
	if seconds >= 60 then
		local m = seconds / 60
		return (if m == math.floor(m) then tostring(m) else string.format("%.1f", m)) .. "m"
	end
	return `{seconds}s`
end

return Ui
