--!strict
-- The maps' search (Kegan, 2027-01-02: "Make any shop or location searchable and navigatible within the
-- M map menu", then "Make the search menu seperate and the main map view always the default"): a menu of
-- its own, behind the 🔍 Search button in the title bar of the world map (client/Popups/Warp) and Velora's
-- own (client/Popups/CityMap). Type part of a name, or what you're after ("flowers"), or press a quick
-- button, and the places it finds are listed, nearest first (shared/MapSearch). Picking one opens the map
-- with a pin on it and its card (client/Popups/ClueCard): a warp close by, and GUIDE ME to its door. Its X
-- goes back to the map.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Ui = require(script.Parent.Parent.Ui)
local Sfx = require(script.Parent.Parent.Sounds.Sfx) :: any

local Find = {}

Find.PREFIX = "find:" -- what its spots' ids start with (client/GuideMe)
local H = 48 -- the box's height
local WIDE, TALL = 900, 780 -- the menu at its biggest
local ROW, GAP = 66, 13 -- (8 to see between their outlines, as on the map)
local EDGE, TOP = 8, 12 -- the same room round the box at the top and both sides: in from the body's sides (the right one has the scroll bar)
local CHIP = 42 -- a quick button's height
local PURPLE = Color3.fromHex("#5e35b1")
local BODY = Color3.fromHex("#37506a")

local function shared(name: string): any
	return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild(name)) :: any
end

-- A find as the maps' cards, pins and GUIDE ME take it (shared/MapHints' shape). mx, mz: where its pin
-- stands, when that isn't where the way there ends.
export type Spot = { id: string, icon: string, name: string, text: string, x: number, z: number, mx: number, mz: number, region: string }

-- A line of the search's own in the player's language.
local function tr(en: string): string
	local own = shared("I18nExtra").find[(require(script.Parent.Parent.Lang) :: any).current()]
	return own and own[en] or Ui.translate(en)
end

-- A find's line: what it is, and the part of the world it's in.
-- (A place out in another land says which.)
local function line(e: any): string
	local land = shared("MapRegions").byId[e.region]
	local where = e.area
	if not where and land and land.place and e.id ~= `place:{land.place}` then
		where = land.name
	end
	return tr(e.what) .. (if where then `, {tr(where)}` else "")
end
Find.line = line

-- open: the lands whose map the player can open (client/Popups/Warp): one in a land they haven't been to
-- is pinned at the way there, on the main map.
function Find.spot(e: any, open: { [string]: boolean }?): Spot
	local Regions = shared("MapRegions")
	local h: Spot = { id = Find.PREFIX .. e.id, icon = e.icon, name = e.name, text = line(e), x = e.x, z = e.z, mx = e.mx or e.x, mz = e.mz or e.z, region = e.region }
	if open and not open[e.region] then
		local land = Regions.byId[e.region]
		local p = if land.place then shared("Places").get(land.place) else nil
		if p then
			h.region, h.mx, h.mz = "main", p.pinX or p.x, p.pinZ or p.z
			if p.id ~= string.match(e.id, "^place:(.+)$") then
				h.text = `{h.text}. {Ui.translate("The way there starts here.")}`
			end
		end
	end
	return h
end

-- What the search may show: not a secret the player hasn't found.
local function allowed(e: any): boolean
	return e.secret == nil or (require(script.Parent.Warp) :: any).found(e.secret)
end

local function me(): { x: number, z: number }?
	local c = Players.LocalPlayer.Character
	local r = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	local at = r and r.CFrame.Position
	return if at then { x = at.X, z = at.Z } else nil
end

-- The list's made the first time it's wanted, 3 ms a frame (and again in a new language).
local lang: any = nil
local function ready(): boolean
	local Search = shared("MapSearch")
	local now = (require(script.Parent.Parent.Lang) :: any).current()
	if lang ~= now then
		lang = now
		Search.forget()
	end
	if not Search.ready() then
		local from = os.clock()
		Search.build(function()
			if os.clock() - from > 0.003 then
				task.wait()
				from = os.clock()
			end
		end, tr)
	end
	return Search.ready()
end

export type Control = { close: () -> (), type: (text: string) -> () }

-- The button that opens it, in a map's title bar.
function Find.button(bar: Instance, order: number, onTap: () -> ()): GuiObject
	local words = tr("Search")
	local w = math.ceil(Ui.textWidth(words, 20)) + 4
	local b = Ui.new("TextButton", { Name = "Search", Text = "", AutoButtonColor = false, LayoutOrder = order, Size = UDim2.fromOffset(10 + 26 + 4 + w + 10, 40), BackgroundColor3 = Ui.WHITE, Parent = bar }, {
		Ui.corner(12),
		Ui.stroke(2.5, Ui.LINE),
	})
	local pic = Ui.new("Frame", { Name = "Pic", BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 0), Size = UDim2.fromOffset(26, 40), Parent = b })
	Ui.glyph(pic, "🔍", 20)
	Ui.text({ Name = "Name", Text = words, TextSize = 20, TextColor3 = Ui.INK, Position = UDim2.fromOffset(40, 0), Size = UDim2.fromOffset(w, 40), Parent = b })
	Ui.onTap(b :: any, function()
		pcall(Sfx.click)
		onTap()
	end)
	return b
end

local up: Control? = nil

-- Puts the menu away, if it's up (M goes straight to the map).
function Find.close()
	if up then
		up.close()
	end
end

-- Opens it over the HUD. onPick(e): show that one on the map; onBack: its X, back to the map.
function Find.open(gui: Instance, o: { onPick: (e: any) -> (), onBack: () -> () }): Control
	Find.close()
	local close: () -> ()
	local overlay, _, body = Ui.panel(gui, "🔍 Search", {
		width = WIDE,
		height = TALL,
		keepWidth = true,
		onClose = function()
			close()
			o.onBack()
		end,
	})
	-- (A map's name: the HUD clears away for it, and its keys close it, as they do the map.)
	overlay.Name = "WorldMap"
	pcall(Sfx.menuOpen)
	-- How big its body is before Roblox lays it out (as Ui.panel sizes the sheet).
	local root = gui :: any
	local wide = math.min(root.Size.X.Offset - 200, WIDE) - 28
	local across = wide - EDGE * 2
	local frame = Ui.new("Frame", { Name = "Find", Position = UDim2.fromOffset(EDGE, TOP), Size = UDim2.fromOffset(across, H), BackgroundColor3 = Ui.WHITE, Parent = body }, {
		Ui.corner(14),
		Ui.stroke(2.5, Ui.LINE),
	}) :: Frame
	local glass = Ui.new("Frame", { Name = "Glass", BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 0), Size = UDim2.fromOffset(30, H), Parent = frame })
	Ui.glyph(glass, "🔍", 22)
	local words = "Find any shop or place"
	local box = Ui.new("TextBox", {
		Name = "Input",
		Text = "",
		PlaceholderText = words,
		PlaceholderColor3 = Color3.fromHex("#6b7a90"),
		ClearTextOnFocus = false,
		FontFace = Ui.HEAVY,
		TextSize = Ui.fitSize(words, 21, across - 48 - H, 12, Ui.HEAVY_ENUM),
		TextColor3 = Ui.INK,
		TextXAlignment = Enum.TextXAlignment.Left,
		ClipsDescendants = true,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(48, 0),
		Size = UDim2.new(1, -48 - H, 1, 0),
		Parent = frame,
	}) :: TextBox

	-- (8 wider than the body: its scroll bar runs clear of the rows, in the menu's own margin.)
	local list = Ui.new("Frame", { Name = "FindList", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, TOP + H + GAP + CHIP + GAP - 6), Size = UDim2.new(1, 8, 1, -(TOP + H + GAP + CHIP + GAP - 6)), Parent = body })
	local clear: GuiObject
	local top: any = nil -- the best of what's listed: Enter goes there
	local asked = 0
	local chip: string? = nil -- the quick button that's down
	local chips: { [string]: GuiObject } = {}

	-- The quick button that's down is gold, like the lands' tabs.
	local function paint()
		for id, c in chips do
			c.BackgroundColor3 = if id == chip then Color3.fromHex("#ffd23f") else Ui.WHITE
		end
	end

	local control: Control
	function close()
		asked += 1
		if up == control then
			up = nil
		end
		pcall(function()
			box:ReleaseFocus()
		end)
		overlay:Destroy()
	end
	-- (A quiet one: the menu's own red X is right over it. It empties the box.)
	clear = Ui.new("TextButton", { Name = "Clear", Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(H, H), BackgroundTransparency = 1, Visible = false, ZIndex = 3, Parent = frame })
	local dot = Ui.new("Frame", { Name = "Dot", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(24, 24), BackgroundColor3 = Color3.fromHex("#8fa3c0"), ZIndex = 3, Parent = clear }, { Ui.round() })
	for _, turn in { 45, -45 } do
		Ui.new("Frame", { Name = "Bar", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(13, 3), Rotation = turn, BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, ZIndex = 4, Parent = dot }, { Ui.round() })
	end
	Ui.onTap(clear :: any, function()
		pcall(Sfx.click)
		box.Text = ""
	end)

	local function pick(e: any)
		pcall(Sfx.equip)
		close()
		o.onPick(e)
	end

	local function say(text: string)
		Ui.text({ Name = "Say", Text = text, TextSize = 22, TextColor3 = Ui.INK, TextWrapped = true, Position = UDim2.fromOffset(30, 24), Size = UDim2.new(1, -60, 0, 64), Parent = list })
	end

	-- The list for what's typed.
	local function draw()
		asked += 1
		local mine = asked
		if not list:FindFirstChild("Rows") then
			list:ClearAllChildren()
			say("Looking...")
		end
		while not ready() do
			task.wait(0.1) -- (the other map's still making it)
			if asked ~= mine then
				return
			end
		end
		if asked ~= mine then
			return
		end
		local text = box.Text
		local Search = shared("MapSearch")
		local found = if chip then Search.near(chip, me(), allowed) else Search.search(text, me(), allowed)
		top = if string.find(text, "%S") then found[1] else nil
		list:ClearAllChildren()
		if #found == 0 then
			say("Nothing by that name. Try part of it, or what they sell!")
			return
		end
		local cols = if wide >= 640 then 2 else 1
		local rows = Ui.scroller({ Name = "Rows", Position = UDim2.fromOffset(0, 0), Size = UDim2.fromScale(1, 1), VerticalScrollBarInset = Enum.ScrollBarInset.None, Parent = list })
		local w = (across - GAP * (cols - 1)) / cols
		local nameW = w - 12 - 46 - 12 - 12
		for i, e in found do
			local c, r = (i - 1) % cols, (i - 1) // cols
			local row = Ui.new("TextButton", { Name = `Row{i}`, Text = "", AutoButtonColor = false, Position = UDim2.fromOffset(math.floor(EDGE + c * (w + GAP)), 6 + r * (ROW + GAP)), Size = UDim2.fromOffset(math.floor(w), ROW), BackgroundColor3 = Ui.WHITE, Parent = rows }, {
				Ui.corner(14),
				Ui.stroke(2.5, if i == 1 and top then PURPLE else Color3.fromHex("#b9c9e2")),
			})
			row:SetAttribute("Find", e.id)
			local disc = Ui.new("Frame", { Name = "Disc", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 12, 0.5, 0), Size = UDim2.fromOffset(46, 46), BackgroundColor3 = Color3.fromHex("#ede7f6"), ZIndex = 2, Parent = row }, { Ui.round(), Ui.stroke(2, Color3.fromHex("#b39ddb")) })
			Ui.glyph(disc, e.icon, 25, 3)
			local about = line(e)
			-- (Too long for a phone: its last parts go until it fits. "Courier shifts: deliver ..." = "Courier shifts")
			while not e.shop and Ui.textWidth(about, 14, Ui.HEAVY_ENUM) > nameW do
				local shorter = string.match(about, "^(.+), ") or string.match(about, "^(.+): ")
				local joined = string.match(about, "^(.+) and ")
				if joined and #joined > #(shorter or "") then
					shorter = joined
				end
				if not shorter then
					break
				end
				about = shorter
			end
			Ui.text({ Name = "Name", Text = e.name, TextSize = Ui.fitSize(e.name, 20, nameW, 14), TextColor3 = Ui.INK, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(70, 10), Size = UDim2.fromOffset(nameW, 24), ZIndex = 2, Parent = row })
			Ui.text({ Name = "About", Text = about, Body = true, Weight = "heavy", TextSize = Ui.fitSize(about, 17, nameW, 14, Ui.HEAVY_ENUM), TextColor3 = BODY, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(70, 34), Size = UDim2.fromOffset(nameW, 21), ZIndex = 2, Parent = row })
			Ui.onTap(row :: any, function()
				pick(e)
			end)
		end
		-- (Room under the last row.)
		Ui.new("Frame", { Name = "Foot", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 6 + math.ceil(#found / cols) * (ROW + GAP) - GAP), Size = UDim2.fromOffset(1, 6), Parent = rows })
	end

	local function press(id: string?)
		chip = id
		box.Text = ""
		paint()
		draw()
	end

	-- The quick buttons, as wide as the rows under them.
	local groups = shared("MapSearch").GROUPS
	local cw = (across - GAP * (#groups - 1)) / #groups
	local size = 20
	for _, g in groups do
		size = math.min(size, Ui.fitSize(tr(g.name), 20, cw - 24 - 30, 12))
	end
	for i, g in groups do
		local x0, x1 = math.floor((i - 1) * (cw + GAP)), math.floor((i - 1) * (cw + GAP) + cw)
		local c = Ui.new("TextButton", { Name = `Chip{i}`, Text = "", AutoButtonColor = false, Position = UDim2.fromOffset(EDGE + x0, TOP + H + GAP), Size = UDim2.fromOffset(x1 - x0, CHIP), BackgroundColor3 = Ui.WHITE, ZIndex = 2, Parent = body }, {
			Ui.corner(14),
			Ui.stroke(2.5, PURPLE),
		})
		local name = tr(g.name)
		local nw = math.ceil(Ui.textWidth(name, size)) + 4
		local left = (x1 - x0 - (30 + nw)) / 2
		local pic = Ui.new("Frame", { Name = "Pic", BackgroundTransparency = 1, Position = UDim2.fromOffset(math.floor(left), 0), Size = UDim2.fromOffset(26, CHIP), ZIndex = 2, Parent = c })
		Ui.glyph(pic, g.icon, 21, 3)
		Ui.text({ Name = "Name", Text = name, TextSize = size, TextColor3 = Ui.INK, Position = UDim2.fromOffset(math.floor(left) + 30, 0), Size = UDim2.fromOffset(nw, CHIP), ZIndex = 2, Parent = c })
		chips[g.id] = c
		Ui.onTap(c :: any, function()
			pcall(Sfx.click)
			press(if chip == g.id then nil else g.id)
		end)
	end

	box:GetPropertyChangedSignal("Text"):Connect(function()
		clear.Visible = box.Text ~= ""
		if string.find(box.Text, "%S") then
			chip = nil
			paint()
		end
		-- (Fast typing draws once it pauses.)
		asked += 1
		local mine = asked
		task.delay(0.08, function()
			if asked == mine then
				draw()
			end
		end)
	end)
	box.FocusLost:Connect(function(enter: boolean)
		if not enter then
			return
		end
		-- (Enter goes to the best match for what's typed now, drawn yet or not.)
		draw()
		if top then
			pick(top)
		end
	end)
	control = {
		close = close,
		-- (For the previews: types it in, or "#gas" presses that quick button.)
		type = function(text: string)
			if string.sub(text, 1, 1) == "#" then
				press(string.sub(text, 2))
				return
			end
			box.Text = text
			draw()
		end,
	}
	up = control
	task.spawn(draw)
	-- (With a keyboard, ready to type in.)
	if UserInputService.KeyboardEnabled and not UserInputService.TouchEnabled then
		task.defer(function()
			pcall(function()
				box:CaptureFocus()
			end)
		end)
	end
	return control
end

return Find
