--!strict
-- The Daily Treasure Hunt's map card (shared/TreasureHunt; Kegan's approved plan, 2026-12-23).
-- No HUD key of its own (Kegan, 2026-12-23: the HUD has too many): it opens from Daily Rewards'
-- TODAY row (client/Panels/Login) and from the map table at Captain Ivy's stand in the Hub
-- (client/TreasureHunt).
--
-- TODAY'S MAP: the world map's own picture (Shared.WorldMapArt, turned as the Warp map is, with
--   its compass) round today's red circle, places named, your dot; beside it the three clues
--   (where, closer once you're in the circle, how to dig), how far and which way, the countdown
--   to the next map, your hunt streak and chests found. Once today's chest is dug it says so.
-- PRIZES: the four chests (each the real chest model) with their chances and the exact things
--   in them, the 7-day streak rule, and the three milestones with your progress.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Ui = require(script.Parent.Parent.Ui)
local Motion = require(script.Parent.Parent.Motion) :: any
local RewardPic = require(script.Parent.Parent.RewardPic) :: any
local TreasureHunt = require(script.Parent.Parent.TreasureHunt) :: any
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Hunt = require(Shared:WaitForChild("TreasureHunt")) :: any
local Places = require(Shared:WaitForChild("Places")) :: any
local Advent = require(Shared:WaitForChild("Advent")) :: any

local Panel = {}
Panel.id = "hunt"

-- The world map's frame (client/Popups/Warp's: studs across the whole picture, its aspect, the
-- "across" value at its middle).
local MAP_EXT_X = 23400
local MAP_ASPECT = 1.25
local MAP_EXT_Y = MAP_EXT_X / MAP_ASPECT
local MAP_CX = 2550
-- Studs across the map card's square round the circle (a bigger circle shows more).
Panel.VIEW = 1900
Panel.VIEW_SMALL = 900

local RED = Color3.fromHex("#e53935")
local GOLD = Color3.fromHex("#ffb300")
local PAPER = Color3.fromHex("#fff8e7")

local me = Players.LocalPlayer

local function worldMapArt(): any
	local ok, art = pcall(function()
		local m = Shared:FindFirstChild("WorldMapArt")
		return if m then require(m) :: any else nil
	end)
	return if ok and type(art) == "table" and type(art.id) == "number" and art.id ~= 0 then art else nil
end

-- "2h 05m", "14m 09s" till the next map.
local function countdown(s: number): string
	s = math.max(0, math.floor(s))
	local h, m = s // 3600, (s % 3600) // 60
	if h > 0 then
		return string.format("%dh %02dm", h, m)
	end
	return string.format("%dm %02ds", m, s % 60)
end

local function feet(): Vector3?
	local c = me.Character
	local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	return if root then root.CFrame.Position else nil
end

-- ---- The map square -----------------------------------------------------------------------------

local function drawMap(box: Frame, st: any): () -> ()
	local view = if st.small or st.spot.city then Panel.VIEW_SMALL else Panel.VIEW
	local clip = Ui.new("Frame", { Name = "Clip", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromHex("#cfe3b4"), ClipsDescendants = true, Parent = box }, { Ui.corner(14) })
	local ca, cu = Places.mapXY(st.cx, st.cz)
	-- Where a world point sits in the square (fractions of it).
	local function at(x: number, z: number): (number, number)
		local a, u = Places.mapXY(x, z)
		return 0.5 + (a - ca) / view, 0.5 - (u - cu) / view
	end
	-- The whole map's picture, scaled so the square shows `view` studs, the circle in the middle.
	local fx, fy = 0.5 + (ca - MAP_CX) / MAP_EXT_X, 0.5 - cu / MAP_EXT_Y
	local world = Ui.new("Frame", { Name = "World", AnchorPoint = Vector2.new(fx, fy), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(MAP_EXT_X / view, MAP_EXT_Y / view), BackgroundTransparency = 1, Parent = clip })
	local art = worldMapArt()
	if art then
		local Pictures: any = nil
		pcall(function()
			Pictures = require(Shared:WaitForChild("Pictures"))
		end)
		local tiles, cols, rows = art.tiles, art.cols or 2, art.rows or 2
		local tiled = type(tiles) == "table" and #tiles == cols * rows
		if tiled then
			for _, id in tiles do
				if type(id) ~= "number" or id == 0 then
					tiled = false
				end
			end
		end
		local function picture(name: string, key: string, id: number, pos: UDim2, size: UDim2): ImageLabel
			local img = Ui.new("ImageLabel", { Name = name, BackgroundTransparency = 1, Position = pos, Size = size, ScaleType = Enum.ScaleType.Stretch, ZIndex = 1, Parent = world }) :: ImageLabel
			img:SetAttribute("Key", key) -- (previews: tools/emulate/render.mjs draws build/worldmap/<key>.png)
			img:SetAttribute("PicId", id)
			if Pictures then
				pcall(Pictures.set, img, "Image", id)
			end
			return img
		end
		if tiled then
			local bleed = art.bleed or 0
			local tw, th = art.tileW or 1024, art.tileH or 820
			for i, id in tiles do
				local col, row = (i - 1) % cols, (i - 1) // cols
				local img = picture(`Land{i}`, `worldmap:tile{i}`, id, UDim2.fromScale(col / cols, row / rows), UDim2.fromScale(1 / cols, 1 / rows))
				if bleed > 0 then
					img.ImageRectOffset = Vector2.new(bleed, bleed)
					img.ImageRectSize = Vector2.new(tw - bleed * 2, th - bleed * 2)
				end
			end
		else
			picture("Land", "worldmap:map", art.id, UDim2.new(), UDim2.fromScale(1, 1))
		end
	end
	-- Places in view, named (the Hub, towns' cities, camps, farms), so you know where it is.
	local named = { { name = "The Hub", icon = "⛲", x = 0, z = 0 } }
	for _, p in Places.LIST do
		table.insert(named, p)
	end
	local rr = st.r / view -- the circle's radius (fractions of the square)
	-- Names never cover each other, the circle, or the compass's corner: each one's box (in
	-- fractions of a ~400 px square) is kept clear of those already placed; the nearest first.
	local taken: { { number } } = { { 0, 0.78, 0.22, 1 }, { 0.5 - rr, 0.5 - rr, 0.5 + rr, 0.5 + rr } }
	local function clear(b: { number }): boolean
		for _, o in taken do
			if b[1] < o[3] and b[3] > o[1] and b[2] < o[4] and b[4] > o[2] then
				return false
			end
		end
		return true
	end
	table.sort(named, function(a: any, b: any): boolean
		local ax, ay = at(a.x, a.z)
		local bx, by = at(b.x, b.z)
		return (ax - 0.5) ^ 2 + (ay - 0.5) ^ 2 < (bx - 0.5) ^ 2 + (by - 0.5) ^ 2
	end)
	for _, p in named do
		local px, py = at(p.x, p.z)
		local hw = (Ui.textWidth(`{p.icon} {p.name}`, 14) + 22) / 400 / 2
		local hh = 30 / 400 / 2
		-- A place under the circle is named just below it (or above), never over its middle.
		local dx, dy = px - 0.5, py - 0.5
		if dx * dx + dy * dy < (rr + 0.05) ^ 2 then
			px, py = 0.5, 0.5 + rr + hh + 0.02
			if not clear({ px - hw, py - hh, px + hw, py + hh }) then
				py = 0.5 - rr - hh - 0.02
			end
		end
		local box = { px - hw, py - hh, px + hw, py + hh }
		if box[1] > 0.02 and box[3] < 0.98 and box[2] > 0.02 and box[4] < 0.98 and clear(box) then
			table.insert(taken, box)
			local chip = Ui.new("Frame", { Name = "Place", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(px, py), Size = UDim2.fromOffset(0, 26), AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = Ui.WHITE, BackgroundTransparency = 0.1, ZIndex = 4, Parent = clip }, {
				Ui.round(),
				Ui.stroke(2, Ui.LINE),
				Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }),
			})
			Ui.text({ Text = `{p.icon} {p.name}`, Body = true, Weight = "heavy", TextSize = 14, TextColor3 = Ui.INK, Size = UDim2.fromOffset(0, 26), AutomaticSize = Enum.AutomaticSize.X, ZIndex = 5, Parent = chip })
		end
	end
	-- Today's circle: soft red inside, a bold red ring, a dashed-look inner ring.
	local d = 2 * st.r / view
	local ring = Ui.new("Frame", { Name = "Circle", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(d, d), BackgroundColor3 = RED, BackgroundTransparency = 0.78, ZIndex = 3, Parent = clip }, {
		Ui.round(),
		Ui.stroke(4, RED),
	})
	Ui.new("Frame", { Name = "Inner", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.86, 0.86), BackgroundTransparency = 1, ZIndex = 3, Parent = ring }, {
		Ui.round(),
		Ui.stroke(2, Ui.WHITE, 0.3),
	})
	Ui.text({ Name = "Mark", Text = "?", TextSize = 34, TextColor3 = Ui.WHITE, Stroke = 3, StrokeColor = Color3.fromHex("#8e1b1b"), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(40, 40), ZIndex = 4, Parent = ring })
	if not Motion.reduced() then
		Motion.loop(ring, function(t: number)
			ring.BackgroundTransparency = 0.74 + 0.08 * math.sin(t * 2.4)
		end)
	end
	-- The compass (north is -z: the map is turned as the Warp map is).
	local R = 32
	local rose = Ui.new("Frame", { Name = "Compass", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 10, 1, -10), Size = UDim2.fromOffset(R * 2, R * 2), BackgroundColor3 = Ui.WHITE, BackgroundTransparency = 0.05, ZIndex = 8, Parent = clip }, {
		Ui.round(),
		Ui.stroke(3, Color3.fromHex("#5e35b1")),
	})
	local na, nu = Places.mapXY(0, -1)
	local bearing = math.deg(math.atan2(na, nu)) -- north's way on the square, clockwise from up
	for _, half in { { 0, "#e53935", "NeedleN" }, { 180, "#f5f5f5", "NeedleS" } } do
		local turn = Ui.new("Frame", { Name = half[3], AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), Rotation = bearing + half[1], BackgroundTransparency = 1, ZIndex = 9, Parent = rose })
		Ui.new("Frame", { Name = "Half", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(7, R - 16), BackgroundColor3 = Color3.fromHex(half[2]), BorderSizePixel = 0, ZIndex = 9, Parent = turn }, {
			Ui.new("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
			Ui.stroke(1.5, Color3.fromHex("#37474f")),
		})
	end
	Ui.new("Frame", { Name = "Pin", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(8, 8), BackgroundColor3 = Color3.fromHex("#5e35b1"), ZIndex = 10, Parent = rose }, { Ui.round() })
	local nr = math.rad(bearing)
	Ui.text({ Name = "N", Text = "N", TextSize = 18, TextColor3 = RED, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, math.sin(nr) * (R - 9), 0.5, -math.cos(nr) * (R - 9)), Size = UDim2.fromOffset(18, 18), ZIndex = 10, Parent = rose })

	-- You: a dot where you are, held at the square's edge (an arrow toward you) when off it.
	local you = Ui.new("Frame", { Name = "You", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(22, 22), BackgroundColor3 = Color3.fromHex("#2f6fd6"), ZIndex = 6, Visible = false, Parent = clip }, {
		Ui.round(),
		Ui.stroke(3, Ui.WHITE),
	})
	local youTag = Ui.new("Frame", { Name = "YouTag", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, -4), Size = UDim2.fromOffset(44, 20), BackgroundColor3 = Color3.fromHex("#2f6fd6"), ZIndex = 6, Parent = you }, {
		Ui.round(),
		Ui.stroke(2, Ui.WHITE),
	})
	Ui.text({ Text = "YOU", TextSize = 14, Size = UDim2.fromScale(1, 1), ZIndex = 7, Parent = youTag })
	return function()
		local p = feet()
		if not p then
			you.Visible = false
			return
		end
		local px, py = at(p.X, p.Z)
		local edge = 0.06
		local cx, cy = math.clamp(px, edge, 1 - edge), math.clamp(py, edge + 0.04, 1 - edge)
		if cx < 0.22 and cy > 0.74 then
			cy = 0.74 -- (clear of the compass)
		end
		you.Visible = true
		you.Position = UDim2.fromScale(cx, cy)
		youTag.Position = if cy < 0.15 then UDim2.new(0.5, 0, 1, 24) else UDim2.new(0.5, 0, 0, -4)
	end
end

-- ---- TODAY'S MAP --------------------------------------------------------------------------------

local function numberBadge(parent: Instance, n: string, color: string)
	local b = Ui.new("Frame", { Name = "Num", Position = UDim2.fromOffset(10, 10), Size = UDim2.fromOffset(34, 34), BackgroundColor3 = Color3.fromHex(color), ZIndex = 3, Parent = parent }, {
		Ui.round(),
		Ui.stroke(2.5, Ui.LINE),
	})
	Ui.text({ Text = n, TextSize = 20, Stroke = 2, StrokeColor = Ui.LINE, Size = UDim2.fromScale(1, 1), ZIndex = 4, Parent = b })
end

-- A clue card: its number badge on the left, a heading and its words beside it.
local function clueCard(list: Instance, order: number, n: string, color: string, head: string, words: string, dim: boolean?): Frame
	local card = Ui.new("Frame", { Name = `Clue{n}`, LayoutOrder = order, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = if dim then Color3.fromHex("#eef3fa") else Ui.WHITE, Parent = list }, {
		Ui.corner(14),
		Ui.stroke(2.5, Ui.EDGE),
	})
	numberBadge(card, n, color)
	local text = Ui.new("Frame", { Name = "Text", Position = UDim2.fromOffset(54, 0), Size = UDim2.new(1, -66, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Parent = card }, {
		Ui.new("UIPadding", { PaddingTop = UDim.new(0, 9), PaddingBottom = UDim.new(0, 11) }),
		Ui.new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	Ui.text({ Name = "Head", LayoutOrder = 1, Text = head, TextSize = 20, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, 0, 0, 26), Parent = text })
	Ui.text({ Name = "Words", LayoutOrder = 2, Text = words, Body = true, Weight = "heavy", TextSize = 17, TextColor3 = if dim then Color3.fromHex("#5b6f8c") else Ui.INK, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = text })
	return card
end

local function mapView(content: Frame): () -> ()
	local st = TreasureHunt.state()
	-- The map: a square on the left, as tall as the content.
	local box = Ui.new("Frame", { Name = "Map", Size = UDim2.fromScale(0.48, 1), BackgroundColor3 = Ui.WHITE, Parent = content }, {
		Ui.corner(16),
		Ui.stroke(3, Ui.LINE),
		Ui.new("UIAspectRatioConstraint", { AspectRatio = 1, AspectType = Enum.AspectType.FitWithinMaxSize }),
	})
	local inner = Ui.new("Frame", { Name = "Inner", Position = UDim2.fromOffset(4, 4), Size = UDim2.new(1, -8, 1, -8), BackgroundTransparency = 1, Parent = box })
	local stepYou = drawMap(inner, st)

	-- The right column: clues, how far, the countdown, streak and chests found.
	local col = Ui.scroller({ Name = "Side", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(1, 0, 1, 0), Parent = content })
	local function fitCol()
		local w = box.AbsoluteSize.X
		local cw = content.AbsoluteSize.X
		if cw > 0 and w > 0 then
			col.Size = UDim2.new(1 - w / cw, -14, 1, 0)
		else
			col.Size = UDim2.new(0.52, -14, 1, 0)
		end
	end
	fitCol()
	box:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitCol)
	content:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitCol)
	Ui.new("UIPadding", { PaddingRight = UDim.new(0, 6), PaddingBottom = UDim.new(0, 8), PaddingTop = UDim.new(0, 2), Parent = col })
	Ui.new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = col })

	local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local status: TextLabel
	local clock: TextLabel
	if st.dug then
		local done = Ui.new("Frame", { Name = "Found", LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 104), BackgroundColor3 = Color3.fromHex("#fff8e1"), Parent = col }, {
			Ui.corner(14),
			Ui.stroke(3, GOLD),
		})
		Ui.text({ Text = "✅", TextSize = 40, Position = UDim2.fromOffset(10, 0), Size = UDim2.fromOffset(56, 104), Parent = done })
		Ui.text({ Text = "TODAY'S CHEST FOUND!", TextSize = 24, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(72, 14), Size = UDim2.new(1, -80, 0, 30), Parent = done })
		clock = Ui.text({ Name = "Clock", Text = "", Body = true, Weight = "heavy", TextSize = 18, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true, Position = UDim2.fromOffset(72, 48), Size = UDim2.new(1, -80, 0, 44), Parent = done })
		status = clock
	else
		clueCard(col, 1, "1", "#ffb300", "Where", st.spot.clue1)
		local inCircle = st.seenClue2
		local p = feet()
		if p and Hunt.inArea(st.day, p.X, p.Z, st.small) then
			inCircle = true
		end
		local two = if inCircle then st.spot.clue2 else "Drive into the red circle and this clue shows up."
		if st.small then
			two ..= " Captain Ivy drew you a smaller circle!"
		end
		clueCard(col, 2, "2", "#e53935", "Closer", two, not inCircle)
		clueCard(col, 3, "3", "#43a047", "Dig", if touch then "Get out of your car, find the golden glint in the ground and hold DIG." else "Get out of your car, find the golden glint in the ground and hold E to dig.")
		local info = Ui.new("Frame", { Name = "Info", LayoutOrder = 4, Size = UDim2.new(1, 0, 0, 74), BackgroundColor3 = Color3.fromHex("#e3f0ff"), Parent = col }, {
			Ui.corner(14),
			Ui.stroke(2.5, Color3.fromHex("#9cc2f0")),
		})
		status = Ui.text({ Name = "Far", Text = "", Body = true, Weight = "heavy", TextSize = 17, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(14, 6), Size = UDim2.new(1, -28, 0, 30), Parent = info })
		clock = Ui.text({ Name = "Clock", Text = "", Body = true, Weight = "heavy", TextSize = 17, TextColor3 = Color3.fromHex("#33507a"), TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(14, 38), Size = UDim2.new(1, -28, 0, 28), Parent = info })
	end
	-- Streak and chests found.
	local stats = Ui.new("Frame", { Name = "Stats", LayoutOrder = 5, Size = UDim2.new(1, 0, 0, 44), BackgroundTransparency = 1, Parent = col })
	local rec = st.rec
	local run = if rec.day == st.day or rec.day == st.day - 1 then rec.run else 0
	for i, chip in { { "🔥", `{run} day streak`, "#ff7043" }, { "💰", `{rec.total} found`, "#ffb300" } } do
		local c = Ui.new("Frame", { Name = `Stat{i}`, Position = UDim2.new((i - 1) * 0.5, if i == 1 then 0 else 4, 0, 0), Size = UDim2.new(0.5, -4, 1, 0), BackgroundColor3 = Ui.WHITE, Parent = stats }, {
			Ui.round(),
			Ui.stroke(2.5, Color3.fromHex(chip[3])),
		})
		Ui.text({ Text = `{chip[1]} {chip[2]}`, TextSize = 19, TextColor3 = Ui.INK, Size = UDim2.new(1, -12, 1, 0), Position = UDim2.fromOffset(6, 0), Parent = c })
	end

	-- The next once-ever prize and how close it is.
	local nextM: any = nil
	for _, m in Hunt.MILESTONES do
		if rec.total < m.at then
			nextM = m
			break
		end
	end
	local goal = Ui.new("Frame", { Name = "NextPrize", LayoutOrder = 6, Size = UDim2.new(1, 0, 0, 50), BackgroundColor3 = Color3.fromHex("#f3ecff"), Parent = col }, {
		Ui.corner(14),
		Ui.stroke(2.5, Color3.fromHex("#9d7bea")),
	})
	local goalText = if nextM
		then `🏆 Next: {if nextM.car then `the {Hunt.CAR_NAME} car` elseif nextM.aura then `the {Hunt.AURA_NAME} aura` else `the {nextM.title} title`} at {nextM.at} chests ({rec.total}/{nextM.at})`
		else "🏆 You've won every hunt prize!"
	Ui.text({ Text = goalText, Body = true, Weight = "heavy", TextSize = 17, TextColor3 = Ui.INK, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(14, 0), Size = UDim2.new(1, -28, 1, 0), Parent = goal })

	return function()
		stepYou()
		local now = TreasureHunt.state()
		if st.dug then
			Ui.setText(clock, `Come back for a new map in {countdown(now.untilNext)}.`)
			return
		end
		local p = feet()
		if p then
			if Hunt.inArea(now.day, p.X, p.Z, now.small) then
				Ui.setText(status, "🎯 You're in the circle!")
			else
				local dx, dz = now.cx - p.X, now.cz - p.Z
				local dist = math.max(0, math.sqrt(dx * dx + dz * dz) - now.r)
				Ui.setText(status, `🧭 {Ui.commas(math.floor(dist / 10 + 0.5) * 10)} studs {Hunt.compass(dx, dz)} of you`)
			end
		end
		Ui.setText(clock, `⏰ New map in {countdown(now.untilNext)}`)
	end
end

-- ---- PRIZES -------------------------------------------------------------------------------------

local function prizesView(content: Frame)
	local list = Ui.scroller({ Name = "Prizes", Size = UDim2.fromScale(1, 1), Parent = content })
	Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 8), PaddingBottom = UDim.new(0, 10), PaddingTop = UDim.new(0, 2), Parent = list })
	Ui.new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = list })
	local level = 1
	pcall(function()
		local store = require(Shared:WaitForChild("Game"):WaitForChild("store")) :: any
		level = store.useGame.getState().level or 1
	end)
	for i, t in Hunt.TIERS do
		local row = Ui.new("Frame", { Name = t.id, LayoutOrder = i, Size = UDim2.new(1, 0, 0, 92), BackgroundColor3 = Ui.WHITE, Parent = list }, {
			Ui.corner(14),
			Ui.stroke(3, Color3.fromHex(t.colors[2])),
		})
		local pic = Ui.new("Frame", { Name = "Chest", Position = UDim2.fromOffset(6, 2), Size = UDim2.fromOffset(110, 88), BackgroundTransparency = 1, Parent = row })
		TreasureHunt.chestView(pic, t.id, 2, 0.75, false)
		Ui.text({ Name = "Name", Text = string.upper(t.name), TextSize = 22, TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(124, 10), Size = UDim2.fromOffset(200, 28), Parent = row })
		local odds = Ui.new("Frame", { Name = "Chance", Position = UDim2.fromOffset(124, 48), Size = UDim2.fromOffset(78, 30), BackgroundColor3 = Color3.fromHex(t.colors[1]), Parent = row }, {
			Ui.round(),
			Ui.stroke(2, Color3.fromHex(t.colors[2])),
		})
		Ui.text({ Text = `{t.chance}%`, TextSize = 19, TextColor3 = Ui.INK, Size = UDim2.fromScale(1, 1), Parent = odds })
		-- The exact things in it: a tile each, its picture and amount.
		local items = Ui.new("Frame", { Name = "Items", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.new(1, -340, 0, 76), BackgroundTransparency = 1, Parent = row }, {
			Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
		})
		for j, it in Advent.items(t.gift, level) do
			local tile = Ui.new("Frame", { Name = it.kind, LayoutOrder = j, Size = UDim2.fromOffset(92, 76), BackgroundColor3 = Color3.fromHex("#f1f6fd"), Parent = items }, {
				Ui.corner(12),
				Ui.stroke(2, Ui.EDGE),
			})
			RewardPic.draw(it.kind, it.icon, tile, 40, UDim2.new(0.5, 0, 0, 26), 3)
			local amount = if it.kind == "coin" or it.kind == "bigcoin" then Ui.commas(Advent.coinsFor(t.gift.coins, level)) elseif it.kind == "bucks" then `{t.gift.bucks}` elseif it.kind == "rolls" then `x{t.gift.rolls}` else "x1"
			Ui.text({ Text = amount, TextSize = 18, TextColor3 = Ui.INK, Position = UDim2.fromOffset(0, 50), Size = UDim2.new(1, 0, 0, 22), Parent = tile })
		end
	end
	-- The streak rule.
	local streak = Ui.new("Frame", { Name = "Streak", LayoutOrder = 10, Size = UDim2.new(1, 0, 0, 56), BackgroundColor3 = Color3.fromHex("#fff3e0"), Parent = list }, {
		Ui.corner(14),
		Ui.stroke(2.5, Color3.fromHex("#ff7043")),
	})
	Ui.text({ Text = `🔥 Find it {Hunt.STREAK} days in a row: that day's chest is Gold or better!`, Body = true, Weight = "heavy", TextSize = 18, TextColor3 = Ui.INK, TextWrapped = true, Position = UDim2.fromOffset(14, 0), Size = UDim2.new(1, -28, 1, 0), Parent = streak })
	-- The milestones, with progress.
	local rec = TreasureHunt.record()
	local miles = Ui.new("Frame", { Name = "Milestones", LayoutOrder = 11, Size = UDim2.new(1, 0, 0, 150), BackgroundTransparency = 1, Parent = list })
	for i, m in Hunt.MILESTONES do
		local got = rec.total >= m.at
		local card = Ui.new("Frame", { Name = `Mile{m.at}`, Position = UDim2.new((i - 1) / 3, if i == 1 then 0 else 4, 0, 0), Size = UDim2.new(1 / 3, -6, 1, 0), BackgroundColor3 = if got then Color3.fromHex("#fff8e1") else Ui.WHITE, Parent = miles }, {
			Ui.corner(14),
			Ui.stroke(3, if got then GOLD else Ui.EDGE),
		})
		Ui.text({ Text = `{m.at} CHESTS`, TextSize = 18, TextColor3 = Ui.INK, Position = UDim2.fromOffset(0, 6), Size = UDim2.new(1, 0, 0, 24), Parent = card })
		local pic = if m.car then `🚗` elseif m.aura then "✨" else "🏷️"
		local kind = if m.car then "car" elseif m.aura then `aura:{m.aura}` else "title"
		if m.aura then
			RewardPic.draw(kind, pic, card, 48, UDim2.new(0.5, 0, 0, 60), 3)
		else
			Ui.text({ Text = pic, TextSize = 36, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 60), Size = UDim2.fromOffset(48, 48), Parent = card })
		end
		local what = if m.car then `{Hunt.CAR_NAME} car + {m.title}` elseif m.aura then `{Hunt.AURA_NAME} aura` else `{m.title} title`
		Ui.text({ Text = what, Body = true, Weight = "heavy", TextSize = 15, TextColor3 = Ui.INK, TextWrapped = true, Position = UDim2.fromOffset(6, 86), Size = UDim2.new(1, -12, 0, 36), Parent = card })
		Ui.text({ Text = if got then "✅ Yours!" else `{math.min(rec.total, m.at)} / {m.at}`, TextSize = 17, TextColor3 = if got then Color3.fromHex("#2e7d32") else Color3.fromHex("#33507a"), Position = UDim2.fromOffset(0, 122), Size = UDim2.new(1, 0, 0, 22), Parent = card })
	end
end

function Panel.open(ctx: any, arg: any?): Instance
	local overlay, _sheet, body = Ui.panel(ctx.gui, "Treasure Hunt", { width = 960, height = 580, onClose = ctx.close })
	TreasureHunt.opened()
	local tab = if arg == "prizes" then "prizes" else "map"
	local content = Ui.new("Frame", { Name = "Content", Position = UDim2.fromOffset(0, 46), Size = UDim2.new(1, 0, 1, -46), BackgroundTransparency = 1, Parent = body })
	local step: (() -> ())? = nil
	local seg: Frame? = nil
	local function show(which: string)
		tab = which
		if seg then
			seg:Destroy()
		end
		seg = Ui.seg(body, { Name = "Tabs", Size = UDim2.new(1, 0, 0, 36), TextSize = 17 }, { { id = "map", label = "🗺️ TODAY'S MAP" }, { id = "prizes", label = "💰 PRIZES" } }, which, show)
		for _, c in content:GetChildren() do
			c:Destroy()
		end
		step = nil
		if which == "map" then
			step = mapView(content)
		else
			prizesView(content)
		end
		if step then
			step()
		end
	end
	show(tab)
	local conn = TreasureHunt.changed:Connect(function()
		if overlay.Parent then
			show(tab)
		end
	end)
	task.spawn(function()
		while overlay.Parent do
			if step then
				step()
			end
			task.wait(0.5)
		end
		conn:Disconnect()
	end)
	return overlay
end

return Panel
