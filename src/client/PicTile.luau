--!strict
-- A big picture button (Kegan's pick, 2026-12-28: "Build all five" HUD ideas): a two-colour card
-- with a soft sunburst, a glossy picture from the icon sheet (tools/icons/build.mjs MENU) and one
-- outlined name, as the race cards look. The Rewards page (Panels/Rewards) and the map's side
-- buttons (Popups/Warp) are made of these.
--
-- opts: pic (an Icons.picture name), label, colors = { top-left hex, bottom-right hex },
--   picSize, textSize, beside (the picture on the left with the name right of it, for wide low
--   tiles on a phone; otherwise the name sits under the picture), width (the tile's width in the
--   HUD's units, for fitting the name), radius.
-- Returns the tile, its face, and status(kind, text): the pill in its corner.
--   "go" (green: something to do now, and the tile shines), "count" (red number), "info" (navy),
--   "done" (a green tick), "lock" (navy with a padlock), nil (nothing).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ui = require(script.Parent.Ui)
local Icons = require(script.Parent.Icons) :: any
local Shared = ReplicatedStorage:WaitForChild("Shared")
local AuraTextures = require(Shared:WaitForChild("AuraTextures")) :: any
local Pictures = require(Shared:WaitForChild("Pictures")) :: any

local PicTile = {}

export type Opts = {
	pic: string,
	label: string,
	colors: { string },
	picSize: number,
	textSize: number,
	width: number,
	beside: boolean?,
	radius: number?,
}

local PAD = 10

function PicTile.new(props: { [string]: any }, o: Opts, onTap: () -> ()): (Frame, TextButton, (kind: string?, text: string?) -> ())
	local r = o.radius or 18
	local shadow, face = Ui.button(props, "white", onTap, { radius = r, stroke = 3, drop = 5, soft = 4, dark = 0.3, flat = true })
	local old = face:FindFirstChildOfClass("UIGradient")
	if old then
		old:Destroy()
	end
	face.BackgroundColor3 = Ui.WHITE
	face.ClipsDescendants = true
	local c1, c2 = Color3.fromHex(o.colors[1]), Color3.fromHex(o.colors[2])
	Ui.new("UIGradient", { Name = "Colour", Rotation = 50, Color = ColorSequence.new(c1, c2), Parent = face })
	-- The side under the face takes the card's own deep colour, not black.
	local base = shadow:FindFirstChild("Base")
	if base and base:IsA("Frame") then
		base.BackgroundColor3 = c2:Lerp(Ui.BLACK, 0.5)
	end

	local mid = if o.beside then UDim2.new(0, PAD + o.picSize / 2, 0.5, 0) else UDim2.new(0.5, 0, 0.5, -o.textSize * 0.6)
	-- The sunburst behind the picture: it fades out before the card's corners.
	local rays = Ui.new("ImageLabel", { Name = "Rays", AnchorPoint = Vector2.new(0.5, 0.5), Position = mid, Size = UDim2.fromOffset(o.picSize * 2.5, o.picSize * 2.5), BackgroundTransparency = 1, ImageColor3 = Ui.WHITE, ImageTransparency = 0.62, ZIndex = 1, Parent = face })
	rays:SetAttribute("Key", "auratex:rays")
	if AuraTextures.rays and AuraTextures.rays.id ~= 0 then
		Pictures.set(rays, "Image", AuraTextures.rays.id)
	else
		rays.Visible = false
	end
	Ui.new("Frame", { Name = "Gloss", Position = UDim2.fromOffset(3, 3), Size = UDim2.new(1, -6, 0.42, 0), BorderSizePixel = 0, BackgroundColor3 = Ui.WHITE, ZIndex = 2, Parent = face }, {
		Ui.corner(math.max(4, r - 4)),
		Ui.new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0.74, 0.97) }),
	})

	local pic = Icons.picture(o.pic, face, o.picSize) :: GuiObject
	pic.Name = "Pic"
	pic.AnchorPoint = Vector2.new(0.5, 0.5)
	pic.Position = mid
	pic.ZIndex = 3

	local left = if o.beside then PAD + o.picSize + 8 else 6
	local room = o.width - left - (if o.beside then PAD else 6)
	local size = Ui.fitSize(o.label, o.textSize, room, 12)
	Ui.text({
		Name = "Label",
		Text = o.label,
		TextSize = size,
		Stroke = 2,
		StrokeColor = Ui.LINE,
		TextXAlignment = if o.beside then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center,
		AnchorPoint = if o.beside then Vector2.new(0, 0.5) else Vector2.new(0, 1),
		Position = if o.beside then UDim2.new(0, left, 0.5, 0) else UDim2.new(0, left, 1, -8),
		Size = UDim2.new(1, -left - (if o.beside then PAD else 6), 0, o.textSize + 8),
		ZIndex = 4,
		Parent = face,
	})

	local shown = ""
	local function status(kind: string?, text: string?)
		local key = `{kind or ""}|{text or ""}`
		if key == shown then
			return
		end
		shown = key
		for _, n in { "Status", "Shine" } do
			local was = face:FindFirstChild(n)
			if was then
				was:Destroy()
			end
		end
		if not kind then
			return
		end
		if kind == "go" then
			Ui.shine(face, 3.2)
		end
		local H = 26
		if kind == "done" then
			local tick = Icons.picture("check", face, H + 2) :: GuiObject
			tick.Name = "Status"
			tick.AnchorPoint = Vector2.new(1, 0)
			tick.Position = UDim2.new(1, -8, 0, 8)
			tick.ZIndex = 6
			return
		end
		local words = text or ""
		local icon = if kind == "lock" then 18 else 0
		local w = math.max(H, math.ceil(Ui.textWidth(words, 16)) + 18 + icon)
		local fill = if kind == "go" then "#2fb344" elseif kind == "count" then "#e53935" else "#1f3358"
		local pill = Ui.new("Frame", { Name = "Status", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -9, 0, 9), Size = UDim2.fromOffset(w, H), BackgroundColor3 = Color3.fromHex(fill), ZIndex = 6, Parent = face }, { Ui.round(), Ui.stroke(2.5, Ui.WHITE) })
		if kind == "lock" then
			local lock = Icons.picture("lock", pill, 17) :: GuiObject
			lock.AnchorPoint = Vector2.new(0, 0.5)
			lock.Position = UDim2.new(0, 7, 0.5, 0)
			lock.ZIndex = 7
		end
		Ui.text({ Name = "Words", Text = words, TextSize = 16, Position = UDim2.fromOffset(icon, 0), Size = UDim2.new(1, -icon, 1, 0), ZIndex = 7, Parent = pill })
	end
	return shadow, face, status
end

return PicTile
