--!nocheck
-- Lays out a ScreenGui the way Roblox does (sizes and positions from UDim2 and AnchorPoint, list
-- and grid layouts, padding, size limits, automatic sizes) and returns plain tables for render.mjs
-- to draw. Covers what Cartopia's screens use, not all of Roblox's layout rules. Text widths for
-- AutomaticSize are estimated from the font, since there's no text engine here.

local Roblox = require("@lune/roblox")
local Gui = {}

local function rect(x, y, w, h)
	return { x = x, y = y, w = w, h = h }
end

local function udim2(u, r)
	return u.X.Scale * r.w + u.X.Offset, u.Y.Scale * r.h + u.Y.Offset
end

local function child(inst, cls)
	return inst:FindFirstChildOfClass(cls)
end

local function hex(c)
	return c:ToHex()
end

local function enumName(e)
	return tostring(e):match("%.(%w+)$")
end

local function isText(g)
	return g:IsA("TextLabel") or g:IsA("TextButton") or g:IsA("TextBox")
end

local function fontOf(g)
	local ok, f = pcall(function()
		return g.FontFace
	end)
	if not ok or not f then
		return "FredokaOne", 400
	end
	local family = f.Family:match("families/(%w+)%.json") or "FredokaOne"
	local weights = { Thin = 100, ExtraLight = 200, Light = 300, Regular = 400, Medium = 500, SemiBold = 600, Bold = 700, ExtraBold = 800, Heavy = 900 }
	return family, weights[enumName(f.Weight)] or 400
end

-- Advance widths from Roblox's own fonts (tools/check/fontmetrics.json, measured from Studio's
-- content/fonts by tools/check/fontmetrics.mjs), so text measured in a preview (TextService,
-- AutomaticSize, the dumps) is as wide as in the game. Faces: "LuckiestGuy", "FredokaOne",
-- "BuilderSans" (weight 400/500/700/800). Emoji are about 1.15 of the size; anything the table
-- doesn't have, as wide as an M.
local METRICS = (function()
	local ok, faces = pcall(function()
		local fs = require("@lune/fs")
		local serde = require("@lune/serde")
		return serde.decode("json", fs.readFile("tools/check/fontmetrics.json")).faces
	end)
	return if ok then faces else {}
end)()

local function faceOf(family, weight)
	if family == "BuilderSans" or family == nil then
		local w = weight or 700
		local best = 400
		for _, c in { 500, 700, 800 } do
			if math.abs(c - w) < math.abs(best - w) then
				best = c
			end
		end
		return METRICS["BuilderSans-" .. best]
	end
	return METRICS[family] or METRICS["BuilderSans-700"]
end

local function charWidth(ch, face)
	local cp = utf8.codepoint(ch)
	if cp == 0xA0 then
		ch = " " -- (a no-break space: client/FuelPic)
	end
	if cp == 0xFE0F or cp == 0x200D or (cp >= 0x1F3FB and cp <= 0x1F3FF) then
		return 0
	end
	local adv = face and face.widths[ch]
	if adv then
		return adv / face.upm
	end
	if cp >= 0x1F000 or (cp >= 0x2600 and cp < 0x2800) then
		return 1.15 -- emoji
	end
	return if face then (face.widths.M or face.upm * 0.8) / face.upm else 0.6
end

local function textWidth(text, size, family, weight)
	local face = faceOf(family, weight)
	local w = 0
	for _, cp in utf8.codes(text) do
		w += charWidth(utf8.char(cp), face) * size
	end
	return w
end

Gui.textWidth = textWidth

local function guiKids(inst)
	local out = {}
	for _, c in inst:GetChildren() do
		if c:IsA("GuiObject") then
			table.insert(out, c)
		end
	end
	table.sort(out, function(a, b)
		return a.LayoutOrder < b.LayoutOrder
	end)
	return out
end

local function padOf(g)
	local pad = child(g, "UIPadding")
	if not pad then
		return 0, 0, 0, 0
	end
	return pad.PaddingLeft.Offset, pad.PaddingRight.Offset, pad.PaddingTop.Offset, pad.PaddingBottom.Offset
end

-- A part as render.mjs draws it: shape, place (CFrame components), size and look. Road paint is
-- drawn as it lies near the camera (client/FlatPaint), or as built, as from far off, with _G.emuFar.
function Gui.partOf(d)
	local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = d.CFrame:GetComponents()
	local sink = if _G.emuFar then nil else d:GetAttribute("Sink")
	if sink then
		x, y, z = x - r01 * sink, y - r11 * sink, z - r21 * sink
	end
	local shape = if d:IsA("MeshPart") then "mesh" elseif d:IsA("WedgePart") then "Wedge" elseif d:IsA("CornerWedgePart") then "CornerWedge" elseif d:FindFirstChildOfClass("SpecialMesh") then (if d:FindFirstChildOfClass("SpecialMesh").MeshType.Name == "Head" then "head" else "ellipsoid") elseif d:IsA("TrussPart") then "Block" else enumName(d.Shape)
	local surface = d:FindFirstChildOfClass("SurfaceGui")
	if surface and surface.Enabled == false then
		surface = nil
	end
	local label = surface and surface:FindFirstChildOfClass("TextLabel")
	return {
		shape = shape,
		-- (Where it came from: for audits such as tools/emulate/zfight.mjs.)
		name = if _G.emuPartNames then d:GetFullName() else nil,
		mesh = d:GetAttribute("Mesh"),
		imported = if d:IsA("MeshPart") then d:GetAttribute("Imported") == true else nil,
		texture = (function()
			for _, t in d:GetChildren() do
				if t:IsA("Texture") and t:GetAttribute("Image") then
					return { image = t:GetAttribute("Image"), span = { t.StudsPerTileU, t.StudsPerTileV }, offset = { t.OffsetStudsU, t.OffsetStudsV }, transparency = t.Transparency, color = t.Color3:ToHex() }
				end
			end
			return nil
		end)(),
		-- Custom paint patterns (Models/Panels) and skins (Models/Skins): a tile on each of some
		-- faces, tinted and stacked by ZIndex.
		patterns = (function()
			local list = {}
			for _, t in d:GetChildren() do
				if t:IsA("Texture") and t:GetAttribute("Pattern") then
					table.insert(list, { image = t:GetAttribute("Pattern"), span = t.StudsPerTileU, spanV = t.StudsPerTileV, face = enumName(t.Face), color = t.Color3:ToHex(), z = t.ZIndex, offset = { t.OffsetStudsU, t.OffsetStudsV }, transparency = t.Transparency })
				end
			end
			return if #list > 0 then list else nil
		end)(),
		-- Decals (townspeople's faces and tee prints): picture id, face and tint.
		decals = (function()
			local list = {}
			for _, t in d:GetChildren() do
				if t:IsA("Decal") then
					table.insert(list, { texture = t.Texture, face = enumName(t.Face), color = t.Color3:ToHex(), transparency = t.Transparency })
				end
			end
			return if #list > 0 then list else nil
		end)(),
		cf = { x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 },
		size = { d.Size.X, d.Size.Y, d.Size.Z },
		color = d.Color:ToHex(),
		transparency = d.Transparency,
		material = enumName(d.Material),
		-- A strip: labels or plain frames side by side across the face (kart sponsor boards, crowds).
		text = if surface and surface:GetAttribute("Strip") ~= nil then (function()
				local list = {}
				for _, c in surface:GetChildren() do
					if c:IsA("GuiObject") then
						local round = c:FindFirstChildOfClass("UICorner")
						table.insert(list, { x = c.Position.X.Scale - c.AnchorPoint.X * c.Size.X.Scale, w = c.Size.X.Scale, y = c.Position.Y.Scale - c.AnchorPoint.Y * c.Size.Y.Scale, h = c.Size.Y.Scale, round = round and round.CornerRadius.Scale, bg = c.BackgroundColor3:ToHex(), text = if c:IsA("TextLabel") then c.Text else nil, fg = if c:IsA("TextLabel") then c.TextColor3:ToHex() else nil })
					end
				end
				return { strip = list, face = enumName(surface.Face) }
			end)()
			elseif label then {
				text = label.Text,
				fg = label.TextColor3:ToHex(),
				bg = label.BackgroundColor3:ToHex(),
				clear = label.BackgroundTransparency >= 1 or nil,
				stroke = if label.TextStrokeTransparency < 1 then label.TextStrokeColor3:ToHex() else nil,
				face = enumName(surface.Face),
				-- (In Lune setting Font leaves FontFace at its default; in the game it sets both.)
				font = if fontOf(label) == "LegacyArial" then enumName(label.Font) else (fontOf(label)),
				-- A UIStroke round the letters: its colour and thickness in studs.
				ustroke = (function()
					local st = label:FindFirstChildOfClass("UIStroke")
					if not st then
						return nil
					end
					local ppu = if surface:IsA("SurfaceGui") then surface.PixelsPerStud else 50
					-- (A sign laid out on a fixed canvas: its pixels per stud from the canvas's height.)
					if surface:IsA("SurfaceGui") and enumName(surface.SizingMode) == "FixedSize" then
						local up = if enumName(surface.Face) == "Top" or enumName(surface.Face) == "Bottom" then d.Size.Z else d.Size.Y
						ppu = surface.CanvasSize.Y / math.max(up, 0.01)
					end
					return { st.Color:ToHex(), st.Thickness / ppu }
				end)(),
				-- A UIGradient on the letters: its first and last colours (top to bottom at 90).
				grad = (function()
					local g = label:FindFirstChildOfClass("UIGradient")
					if not g then
						return nil
					end
					local k = g.Color.Keypoints
					return { k[1].Value:ToHex(), k[#k].Value:ToHex(), g.Rotation }
				end)(),
				-- A drop shadow: a sibling label named Shadow, its colour and offset (share of the canvas).
				shadow = (function()
					local sh = surface:FindFirstChild("Shadow")
					if not (sh and sh:IsA("TextLabel")) then
						return nil
					end
					local cy = if enumName(surface.SizingMode) == "FixedSize" then surface.CanvasSize.Y else 100
					return { sh.TextColor3:ToHex(), (sh.Position.Y.Offset - label.Position.Y.Offset) / math.max(cy, 1) }
				end)(),
				rot = if label.Rotation ~= 0 then label.Rotation else nil,
			}
			elseif surface and surface:GetAttribute("Checker") then (function()
				local back = surface:FindFirstChildOfClass("Frame")
				local cell = back and back:FindFirstChildOfClass("Frame")
				return { checker = surface:GetAttribute("Checker"), fg = cell and cell.BackgroundColor3:ToHex() or "111111", bg = back and back.BackgroundColor3:ToHex() or "ffffff" }
			end)()
			else nil,
	}
end

local sizeOf

-- What a label shows: rich text's tags aren't drawn.
local function shownText(g): string
	if g.RichText then
		return (g.Text:gsub("<[^>]->", ""))
	end
	return g.Text
end

-- The size an AutomaticSize object grows to hold its text or its laid-out children. ownW/ownH:
-- its size before growing; children sized by scale follow it along an axis that doesn't grow.
local function contentSize(g, ownW, ownH)
	local l, r, t, b = padOf(g)
	-- A text object sizes to its text; a TextButton with no text (a tappable row) to its children.
	if isText(g) and g.Text ~= "" then
		local family, weight = fontOf(g)
		local lines, widest = 0, 0
		for line in (shownText(g) .. "\n"):gmatch("(.-)\n") do
			lines += 1
			widest = math.max(widest, textWidth(line, g.TextSize, family, weight))
		end
		return widest + l + r, lines * g.TextSize * 1.2 + t + b
	end
	local list = child(g, "UIListLayout")
	local kids = guiKids(g)
	local w, h = 0, 0
	-- As in Roblox, children sized by scale don't push an automatic size out (they'd follow it):
	-- only their offsets and their own automatic sizes count.
	local auto = enumName(g.AutomaticSize)
	local area = rect(0, 0, if auto == "Y" then math.max(0, ownW - l - r) else 0, if auto == "X" then math.max(0, ownH - t - b) else 0)
	local grid = child(g, "UIGridLayout")
	if grid then
		local cw = grid.CellSize.X.Offset + grid.CellSize.X.Scale * area.w
		local ch = grid.CellSize.Y.Offset + grid.CellSize.Y.Scale * area.h
		local px, py = grid.CellPadding.X.Offset, grid.CellPadding.Y.Offset
		local n = 0
		for _, k in kids do
			if k.Visible then
				n += 1
			end
		end
		local per = math.max(1, math.floor((area.w + px) / (cw + px)))
		local rows = math.ceil(n / per)
		return math.min(n, per) * (cw + px) - px + l + r, math.max(0, rows * (ch + py) - py) + t + b
	end
	if list then
		local horizontal = enumName(list.FillDirection) == "Horizontal"
		local gap = list.Padding.Offset
		for i, k in kids do
			if k.Visible then
				local kw, kh = sizeOf(k, area)
				if horizontal then
					w += kw + (if i > 1 then gap else 0)
					h = math.max(h, kh)
				else
					h += kh + (if i > 1 then gap else 0)
					w = math.max(w, kw)
				end
			end
		end
	else
		for _, k in kids do
			local kw, kh = sizeOf(k, area)
			local x, y = udim2(k.Position, area)
			w = math.max(w, x + kw)
			h = math.max(h, y + kh)
		end
	end
	return w + l + r, h + t + b
end

sizeOf = function(g, parent)
	local w, h = udim2(g.Size, parent)
	local auto = enumName(g.AutomaticSize)
	if auto and auto ~= "None" then
		local cw, ch = contentSize(g, w, h)
		if auto == "X" or auto == "XY" then
			w = math.max(w, cw)
		end
		if auto == "Y" or auto == "XY" then
			h = math.max(h, ch)
		end
	end
	local lim = child(g, "UISizeConstraint")
	if lim then
		w = math.clamp(w, lim.MinSize.X, lim.MaxSize.X)
		h = math.clamp(h, lim.MinSize.Y, lim.MaxSize.Y)
	end
	local ratio = child(g, "UIAspectRatioConstraint")
	if ratio then
		-- (Roblox's default, FitWithinMaxSize: as big as fits inside its size; ScaleWithParentSize
		-- goes by the dominant axis.)
		local fit = tostring(ratio.AspectType) == "Enum.AspectType.FitWithinMaxSize"
		if fit and h > 0 and w / h > ratio.AspectRatio then
			w = h * ratio.AspectRatio
		else
			h = w / ratio.AspectRatio
		end
	end
	return w, h
end

local function inner(g, r)
	local pad = child(g, "UIPadding")
	if not pad then
		return r
	end
	local l = pad.PaddingLeft.Scale * r.w + pad.PaddingLeft.Offset
	local rr = pad.PaddingRight.Scale * r.w + pad.PaddingRight.Offset
	local t = pad.PaddingTop.Scale * r.h + pad.PaddingTop.Offset
	local b = pad.PaddingBottom.Scale * r.h + pad.PaddingBottom.Offset
	return rect(r.x + l, r.y + t, r.w - l - rr, r.h - t - b)
end

-- A Ui.text display label's "Lift" padding as client/Ui.luau's centreText leaves it live, where
-- property signals keep it up to date when code changes the text or size later (Lune fires none).
-- Set before the label is laid out: its shadowed letters (its Face) are placed inside it.
local function settleLift(g)
	if not (g:IsA("TextLabel") and g:GetAttribute("AutoText")) then
		return
	end
	local k = 0
	local up = g.Parent
	if not (g.Name == "Face" and up and up:IsA("TextLabel") and up:GetAttribute("AutoText")) then
		local text = shownText(g)
		local size = g:GetAttribute("CrispSize") or g.TextSize
		local centred = enumName(g.TextYAlignment) == "Center"
		local words = string.find(text, "%w") ~= nil or (string.find(text, "%p") ~= nil and not string.find(text, "[\128-\255]"))
		if not g.TextScaled and (size >= 16 or g:GetAttribute("TitleFace") == true) and centred and words then
			k = math.floor(g.TextSize * 0.14 + 0.5)
		elseif not words then
			k = g:GetAttribute("EmojiLift") or (if string.find(text, "%S") then math.floor(g.TextSize * 0.06 + 0.5) else 0)
		end
		local face = g:FindFirstChild("Face")
		if face and face:IsA("TextLabel") and centred then
			k += -face.Position.Y.Offset
		end
	end
	local pad = child(g, "UIPadding")
	if not pad then
		if k == 0 then
			return
		end
		pad = Roblox.Instance.new("UIPadding")
		pad.Name = "Lift"
		pad.Parent = g
	end
	pad.PaddingTop = Roblox.UDim.new(0, k)
	pad.PaddingBottom = Roblox.UDim.new(0, -k)
end

local function node(g, r)
	settleLift(g)
	local n = { abs = { r.x, r.y, r.w, r.h }, visible = g.Visible, children = {}, z = g.ZIndex, rot = g.Rotation, name = g.Name }
	-- How a list/grid inside lines its children up (tools/check/alignfit.mjs reads the intent).
	local lay = child(g, "UIListLayout") or child(g, "UIGridLayout")
	if lay then
		n.lay = {
			kind = if lay:IsA("UIGridLayout") then "Grid" else enumName(lay.FillDirection),
			h = enumName(lay.HorizontalAlignment),
			v = enumName(lay.VerticalAlignment),
		}
	end
	-- A harness can ask where each object ends up (the tutorial's pointing hand, in clicks.luau).
	if Gui.onNode then
		Gui.onNode(g, n)
	end
	n.bg = hex(g.BackgroundColor3)
	n.bgT = g.BackgroundTransparency
	local corner = child(g, "UICorner")
	if corner then
		n.corner = corner.CornerRadius.Offset + corner.CornerRadius.Scale * math.min(r.w, r.h)
	end
	local grad = child(g, "UIGradient")
	if grad and grad.Enabled then
		local stops = {}
		for _, k in grad.Color.Keypoints do
			table.insert(stops, { k.Time, hex(k.Value) })
		end
		local tk = grad.Transparency.Keypoints
		n.grad = { stops = stops, rot = grad.Rotation, t0 = tk[1].Value, t1 = tk[#tk].Value }
		if #tk > 2 then
			-- See-through by more than its two ends (a sweep of light, a band soft at both sides).
			n.grad.ts = {}
			-- (How far along the gradient it has slid: UIGradient.Offset.)
			local r = math.rad(grad.Rotation)
			n.grad.slide = grad.Offset.X * math.cos(r) + grad.Offset.Y * math.sin(r)
			for i, k in tk do
				n.grad.ts[i] = { k.Time, k.Value }
			end
		end
	end
	for _, s in g:GetChildren() do
		if s:IsA("UIStroke") and s.Enabled then
			local info = { s.Thickness, hex(s.Color), s.Transparency }
			if enumName(s.ApplyStrokeMode) == "Border" then
				n.stroke = info
				-- An outline cut or faded by its own UIGradient (client/Arc's rings).
				local g2 = child(s, "UIGradient")
				if g2 and g2.Enabled then
					local ts = {}
					for i, k in g2.Transparency.Keypoints do
						ts[i] = { k.Time, k.Value }
					end
					info[4] = { rot = g2.Rotation, ts = ts }
				end
			else
				n.textStroke = info
			end
		end
	end
	if isText(g) then
		n.text = shownText(g)
		n.textColor = hex(g.TextColor3)
		n.textT = g.TextTransparency
		n.textSize = g.TextSize
		n.xAlign = enumName(g.TextXAlignment)
		n.yAlign = enumName(g.TextYAlignment)
		n.wrapped = g.TextWrapped
		local okT, tr = pcall(function()
			return enumName(g.TextTruncate)
		end)
		if okT and tr ~= "None" and tr ~= nil then
			n.trunc = true -- (a name too long for its box loses its end: textfit's TEXT SHORTENED)
		end
		n.font, n.weight = fontOf(g)
		-- TextScaled and its UITextSizeConstraint (Roblox picks the size; tools/check/textfit.mjs
		-- works it out, the emulator doesn't).
		if g.TextScaled then
			n.scaled = true
			local lim = child(g, "UITextSizeConstraint")
			-- (A shadowed label's letters share its limit: client/Ui.luau does it on ChildAdded,
			-- which Lune never fires.)
			if not lim and g.Name == "Face" and g.Parent and g.Parent:IsA("TextLabel") then
				lim = child(g.Parent, "UITextSizeConstraint")
			end
			if lim then
				n.textMax, n.textMin = lim.MaxTextSize, lim.MinTextSize
			end
		end
		-- A UIPadding moves the letters inside the box (Ui.lift's, for one).
		local tp = child(g, "UIPadding")
		if tp then
			n.textPad = { tp.PaddingLeft.Offset, tp.PaddingRight.Offset, tp.PaddingTop.Offset, tp.PaddingBottom.Offset }
		end
		-- A Ui.text display label (attribute AutoText) picks its face by size and lifts Luckiest
		-- Guy's high capitals when code changes its text or size later, through property signals
		-- Lune never fires: done here as client/Ui.luau's displayFont and centreText do live
		-- (16px and up: Luckiest Guy lifted 0.14 of its size; under: Builder Sans Extra Bold).
		if g:GetAttribute("AutoText") then
			local size = g:GetAttribute("CrispSize") or g.TextSize -- (its designed size: Ui.crisp grows small words)
			local big = g.TextScaled or size >= 16 or g:GetAttribute("TitleFace") == true
			n.font, n.weight = if big then "LuckiestGuy" else "BuilderSans", if big then 400 else 800
		end
		if g:IsA("TextBox") and g.Text == "" then
			n.text = g.PlaceholderText
			n.textColor = hex(g.PlaceholderColor3)
		end
	end
	-- (Any picture, keyed or not: tools/check/textfit.mjs counts it as something beside a label.)
	-- (Lune has no default for Image on a picture whose Image was never set.)
	if (g:IsA("ImageLabel") or g:IsA("ImageButton")) and g.ImageTransparency < 1 then
		local ok, image = pcall(function()
			return g.Image
		end)
		if ok and image ~= "" then
			n.picture = true
		end
	end
	if (g:IsA("ImageLabel") or g:IsA("ImageButton")) and g:GetAttribute("Key") then
		-- Which picture (render.mjs finds it in build/splash), its tint and how it's fitted.
		n.image = { key = g:GetAttribute("Key"), color = hex(g.ImageColor3), t = g.ImageTransparency, scale = enumName(g.ScaleType) }
		-- A piece of a sheet (ImageRectOffset/Size), as the Call Cards use.
		if g.ImageRectSize.X > 0 then
			n.image.rect = { g.ImageRectOffset.X, g.ImageRectOffset.Y, g.ImageRectSize.X, g.ImageRectSize.Y }
		end
		-- 9-sliced (client/TapCue's rings): the middle cut and how big the corners draw, in pixels.
		if enumName(g.ScaleType) == "Slice" then
			local c = g.SliceCenter
			n.image.slice = { c.Min.X, c.Min.Y, c.Max.X, c.Max.Y, g.SliceScale }
		end
	end
	if g:IsA("ViewportFrame") then
		-- What it shows: its parts and camera, which render.mjs draws as a little picture.
		local parts = {}
		for _, d in g:GetDescendants() do
			if d:IsA("BasePart") and d.Transparency < 1 then
				table.insert(parts, Gui.partOf(d))
			end
		end
		-- (A moving picture, client/RaceFilm: render.mjs FILMS puts its drawn frames here.)
		n.film = g:GetAttribute("Film")
		local cam = g:FindFirstChildOfClass("Camera")
		-- (An empty one would encode as an object, not a list.)
		n.viewport = if #parts == 0 then nil else {
			parts = parts,
			cam = cam and { cf = { cam.CFrame:GetComponents() }, fov = cam.FieldOfView } or nil,
			ambient = hex(g.Ambient),
			light = hex(g.LightColor),
			lightDir = { g.LightDirection.X, g.LightDirection.Y, g.LightDirection.Z },
			scene = g.BackgroundTransparency < 1,
			tint = hex(g.ImageColor3),
			t = g.ImageTransparency,
		}
	end
	if g.ClipsDescendants or g:IsA("ScrollingFrame") or g:IsA("CanvasGroup") then
		n.clip = true
		n.group = g:IsA("CanvasGroup") or nil -- (the one box Roblox clips to its round corners)
		n.scroll = g:IsA("ScrollingFrame") or nil
	end
	return n
end

-- Set while Gui.dump runs for rects only (noBoards): hidden branches are skipped, not laid out.
local lean = false

local function layout(g, r, barW)
	local n = node(g, r)
	if lean and not g.Visible then
		return n
	end
	-- (barW: a scrolling list's canvas is narrower by its scroll bar's lane, VerticalScrollBarInset.)
	local area = inner(g, if barW then rect(r.x, r.y, r.w - barW, r.h) else r)
	local kids = guiKids(g)
	local list = child(g, "UIListLayout")
	local grid = child(g, "UIGridLayout")
	if list then
		local horizontal = enumName(list.FillDirection) == "Horizontal"
		local gap = list.Padding.Offset + list.Padding.Scale * (if horizontal then area.w else area.h)
		local sizes, total, shown = {}, 0, 0
		for i, k in kids do
			local w, h = sizeOf(k, area)
			sizes[i] = { w, h }
			if k.Visible then
				total += (if horizontal then w else h) + (if shown > 0 then gap else 0)
				shown += 1
			end
		end
		-- Flex fill: what's left of the row is shared out, so the items stretch to its ends.
		if horizontal and enumName(list.HorizontalFlex) == "Fill" and shown > 0 and total < area.w then
			local extra = (area.w - total) / shown
			for i, k in kids do
				if k.Visible then
					sizes[i][1] += extra
				end
			end
			total = area.w
		end
		local ha = enumName(list.HorizontalAlignment)
		local va = enumName(list.VerticalAlignment)
		local start = 0
		if horizontal and ha == "Center" then
			start = (area.w - total) / 2
		elseif horizontal and ha == "Right" then
			start = area.w - total
		elseif not horizontal and va == "Center" then
			start = (area.h - total) / 2
		elseif not horizontal and va == "Bottom" then
			start = area.h - total
		end
		local at = start
		for i, k in kids do
			local w, h = sizes[i][1], sizes[i][2]
			local x, y
			if horizontal then
				x = area.x + at
				y = area.y + (if va == "Center" then (area.h - h) / 2 elseif va == "Bottom" then area.h - h else 0)
				if k.Visible then
					at += w + gap
				end
			else
				x = area.x + (if ha == "Center" then (area.w - w) / 2 elseif ha == "Right" then area.w - w else 0)
				y = area.y + at
				if k.Visible then
					at += h + gap
				end
			end
			table.insert(n.children, layout(k, rect(x, y, w, h)))
		end
	elseif grid then
		local cw, ch = udim2(grid.CellSize, area)
		local px, py = udim2(grid.CellPadding, area)
		local per = math.max(1, math.floor((area.w + px) / (cw + px)))
		-- (A centred grid shares the row's spare width out on both sides, as Roblox does.)
		local ox = 0
		local ha = enumName(grid.HorizontalAlignment)
		if ha ~= "Left" then
			local spare = area.w - (per * cw + (per - 1) * px)
			ox = if ha == "Center" then spare / 2 else spare
		end
		local i = 0
		for _, k in kids do
			if k.Visible then
				local col, row = i % per, i // per
				table.insert(n.children, layout(k, rect(area.x + ox + col * (cw + px), area.y + row * (ch + py), cw, ch)))
				i += 1
			end
		end
	else
		for _, k in kids do
			local w, h = sizeOf(k, area)
			local x, y = udim2(k.Position, area)
			x -= k.AnchorPoint.X * w
			y -= k.AnchorPoint.Y * h
			table.insert(n.children, layout(k, rect(area.x + x, area.y + y, w, h)))
		end
	end
	-- A scrolled list shows from where it's scrolled to.
	if g:IsA("ScrollingFrame") then
		-- (CanvasPosition is in screen pixels, after every UIScale above; this layout is in the
		-- units before them.)
		local k = 1
		local p = g
		while p do
			local sc = p:FindFirstChildOfClass("UIScale")
			if sc and sc.Scale > 0 then
				k *= sc.Scale
			end
			p = p.Parent
		end
		-- The vertical scroll bar, as Roblox draws it: on the right edge while the content is taller
		-- than the frame, over the content unless VerticalScrollBarInset gives it its own lane.
		local thick = g.ScrollBarThickness / k
		local bar = nil
		local dir = enumName(g.ScrollingDirection)
		if thick > 0 and dir ~= "X" then
			local bottom = r.y + g.CanvasSize.Y.Offset + g.CanvasSize.Y.Scale * r.h
			local function deepest(c)
				if c.visible then
					bottom = math.max(bottom, c.abs[2] + c.abs[4])
				end
			end
			for _, c in n.children do
				deepest(c)
			end
			local pad = child(g, "UIPadding")
			if pad then
				bottom += pad.PaddingBottom.Offset
			end
			local over = bottom > r.y + r.h + 0.5
			local inset = enumName(g.VerticalScrollBarInset)
			if not barW and (inset == "Always" or (inset == "ScrollBar" and over)) then
				return layout(g, r, thick)
			end
			if over and g.ScrollBarImageTransparency < 1 then
				local total = bottom - r.y
				local barH = math.max(thick * 2, r.h * r.h / total)
				local barY = r.y + (r.h - barH) * math.clamp((g.CanvasPosition.Y / k) / math.max(1, total - r.h), 0, 1)
				bar = { abs = { r.x + r.w - thick, barY, thick, barH }, bg = hex(g.ScrollBarImageColor3), bgT = g.ScrollBarImageTransparency, corner = thick / 2, z = 1e6, rot = 0, visible = true, children = {} }
			end
		end
		local dx, dy = g.CanvasPosition.X / k, g.CanvasPosition.Y / k
		if dx ~= 0 or dy ~= 0 then
			local function shift(c)
				c.abs[1] -= dx
				c.abs[2] -= dy
				for _, cc in c.children do
					shift(cc)
				end
			end
			for _, c in n.children do
				shift(c)
			end
		end
		if bar then
			table.insert(n.children, bar)
		end
	end
	-- A UIScale grows or shrinks the object and everything in it about its anchor point (the HUD's
	-- root on a phone).
	local scale = child(g, "UIScale")
	if scale and scale.Scale ~= 1 then
		local s = scale.Scale
		local ax, ay = r.x + g.AnchorPoint.X * r.w, r.y + g.AnchorPoint.Y * r.h
		local function shrink(c)
			c.abs = { ax + (c.abs[1] - ax) * s, ay + (c.abs[2] - ay) * s, c.abs[3] * s, c.abs[4] * s }
			c.textSize = c.textSize and c.textSize * s
			c.k = (c.k or 1) * s
			c.textPad = c.textPad and { c.textPad[1] * s, c.textPad[2] * s, c.textPad[3] * s, c.textPad[4] * s }
			c.textMax = c.textMax and c.textMax * s
			c.textMin = c.textMin and c.textMin * s
			c.corner = c.corner and c.corner * s
			c.stroke = c.stroke and { c.stroke[1] * s, c.stroke[2], c.stroke[3], c.stroke[4] }
			c.textStroke = c.textStroke and { c.textStroke[1] * s, c.textStroke[2], c.textStroke[3] }
			for _, cc in c.children do
				shrink(cc)
			end
		end
		shrink(n)
	end
	return n
end

-- screen: { w, h }. Returns a list of top-level nodes (one per ScreenGui child), then one node per
-- BillboardGui beside the ScreenGui (job bubbles) with `at`, its spot in the world.
-- lean: only where things sit on screen (the tutorial walk calls this twice a frame): no boards and
-- nothing under a hidden frame. Laying all of those out made the tutorial's race take hours.
function Gui.dump(screenGui, w: number, h: number, leanDump: boolean?)
	lean = leanDump == true
	local out = {}
	local screen = rect(0, 0, w, h)
	for _, k in guiKids(screenGui) do
		local kw, kh = sizeOf(k, screen)
		local x, y = udim2(k.Position, screen)
		table.insert(out, layout(k, rect(x - k.AnchorPoint.X * kw, y - k.AnchorPoint.Y * kh, kw, kh)))
	end
	if screenGui.Parent and not lean then
		for _, b in screenGui.Parent:GetDescendants() do
			if b:IsA("BillboardGui") and b.Adornee then
				local bw, bh = b.Size.X.Offset, b.Size.Y.Offset
				local a = b.Adornee
				-- As Roblox draws it: StudsOffsetWorldSpace turns with the adornee (a board on a part laid
				-- on its side goes sideways: the plot picker's tag, 2026-12-09); StudsOffset is added
				-- after, here taken as straight up.
				local at = (if a:IsA("Model") then a:GetPivot() else a.CFrame):PointToWorldSpace(b.StudsOffsetWorldSpace) + require("@lune/roblox").Vector3.new(0, b.StudsOffset.Y, 0)
				-- A size in studs (Scale) shrinks with distance: pixels per stud at that spot.
				if b.Size.X.Scale ~= 0 or b.Size.Y.Scale ~= 0 then
					local root0 = b
					while root0.Parent do
						root0 = root0.Parent
					end
					local cam0 = root0:IsA("DataModel") and root0:GetService("Workspace").CurrentCamera
					if cam0 then
						local dist = math.max(1, math.abs((cam0.CFrame:PointToObjectSpace(at)).Z)) -- (depth; Lune flips its sign)
						local px = h / (2 * dist * math.tan(math.rad(cam0.FieldOfView) / 2))
						bw += b.Size.X.Scale * px
						bh += b.Size.Y.Scale * px
					end
				end
				local box = rect(0, 0, bw, bh)
				local kids = {}
				for _, k in guiKids(b) do
					local kw, kh = sizeOf(k, box)
					local x, y = udim2(k.Position, box)
					table.insert(kids, layout(k, rect(x - k.AnchorPoint.X * kw, y - k.AnchorPoint.Y * kh, kw, kh)))
				end
				-- A switched-off board (badges hidden in edit mode) is kept, hidden; so is one further
				-- from the camera than its MaxDistance, which Roblox doesn't draw.
				local root = b
				while root.Parent do
					root = root.Parent
				end
				local cam = root:IsA("DataModel") and root:GetService("Workspace").CurrentCamera
				local far = cam and b.MaxDistance > 0 and (at - cam.CFrame.Position).Magnitude > b.MaxDistance
				table.insert(out, { billboard = true, visible = b.Enabled and not far, at = { at.X, at.Y, at.Z }, abs = { 0, 0, bw, bh }, bgT = 1, children = kids, z = 0, rot = 0 })
			end
		end
	end
	lean = false
	return out
end

return Gui
