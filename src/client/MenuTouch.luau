--!strict
-- Roblox's own touch controls (the thumbstick and the jump button) step aside while a menu or a
-- pop-up is open, on every screen of the game: they stayed on top of open menus and the jump
-- button covered part of a BUY button in HOMES (2026-12-21, part of Kegan's phone audit).
--
-- A menu here is what every menu and pop-up in the game is built on: a button layer that covers
-- the whole screen (Ui.panel's backdrop, Kit.overlay, Confirm, the Cars page, the plot picker,
-- full-screen pages and prize cards), and any menu the HUD has open (its OpenMenu value). Only
-- buttons sized to their parent's whole box are watched (Size scale 1 x 1), and one counts while
-- it shows and really covers most of the screen, so a row's own tap area never does.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local MenuTouch = {}

local COVER = 0.9 -- of the screen's width and height
local watched: { [GuiButton]: boolean } = {}
local off = false -- whether this module turned the controls off
local covers: { GuiObject } = {} -- the layers dimming the screen MenuTouch.open() last found, a menu's first

local function full(g: GuiObject): boolean
	return g.Size.X.Scale >= 1 and g.Size.Y.Scale >= 1
end

-- Shows on screen: it and every GuiObject above it visible, its ScreenGui on.
local function shows(g: GuiObject): boolean
	local p: Instance? = g
	while p do
		if p:IsA("GuiObject") then
			if not p.Visible then
				return false
			end
		elseif p:IsA("LayerCollector") then
			return p.Enabled
		end
		p = p.Parent
	end
	return false
end

-- The layer that dims the screen under a menu: the menu itself, or (a menu drawn on a clear
-- full-screen holder, like Rusty's, whose Ui.panel backdrop sits inside it) the first full-size
-- layer in it that has a colour. Without this the edge strips copied a clear holder and stayed off.
local function dimOf(g: GuiObject): GuiObject
	if g.BackgroundTransparency < 0.98 then
		return g
	end
	local level: { Instance } = { g }
	for _ = 1, 3 do
		local nextLevel: { Instance } = {}
		for _, p in level do
			for _, c in p:GetChildren() do
				if c:IsA("GuiObject") and c.Visible and full(c) then
					if c.BackgroundTransparency < 0.98 then
						return c
					end
					table.insert(nextLevel, c)
				end
			end
		end
		level = nextLevel
	end
	return g
end

-- Adds the layer that dims under `g` to the list, once (a menu and its own backdrop find the same).
local function addCover(g: GuiObject)
	local d = dimOf(g)
	if d.BackgroundTransparency < 0.98 and not table.find(covers, d) then
		table.insert(covers, d)
	end
end

function MenuTouch.open(): boolean
	covers = {}
	local found = false
	-- Any HUD menu (client/Hud's open menu: the Daily Spin, Rusty's and the Arcade draw their own
	-- full screens, with no backdrop button).
	local pg = Players.LocalPlayer and Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local hud = pg and pg:FindFirstChild("Cartopia")
	local ref = hud and hud:FindFirstChild("OpenMenu")
	if ref and ref:IsA("ObjectValue") and ref.Value and ref.Value.Parent then
		found = true
		if ref.Value:IsA("GuiObject") then
			addCover(ref.Value)
		end
	end
	local camera = workspace.CurrentCamera
	local view = if camera then camera.ViewportSize else Vector2.new(1, 1)
	for b in watched do
		local ok, over = pcall(function()
			if not b:IsDescendantOf(game) then
				return nil
			end
			local s = b.AbsoluteSize
			-- Against its own screen, not the camera's: on a notched phone the game's screens stop
			-- at the safe area, ~14% narrower than the camera's view, so a menu's backdrop never
			-- counted as covering (no edge strips, touch controls left on: 2026-12-21).
			local sg = b:FindFirstAncestorWhichIsA("LayerCollector")
			local room = if sg and sg.AbsoluteSize.X > 1 then sg.AbsoluteSize else view
			return shows(b) and s.X >= room.X * COVER and s.Y >= room.Y * COVER
		end)
		if not ok or over == nil then
			watched[b] = nil
		elseif over then
			-- (Every one that shows: a Level Up over an open menu dims the screen twice, and strips
			-- that copied only the menu stayed lighter than the picture beside them, 2026-12-26.)
			found = true
			addCover(b)
		end
	end
	return found
end

-- A menu's dim reaches the screen's edges: the game's screens stop at the phone's safe area, so
-- on an iPhone on its side bright strips were left beside the notch and the far edge under an
-- open menu (Studio check, 2026-12-21). Strips on a screen that ignores the safe area (Edges)
-- fill what lies outside the covering layer's screen, in its colour and dim, as it fades.
local edges: ScreenGui? = nil
local strips: { Frame } = {}
local painted: { GuiObject } = {}
local paintConns: { RBXScriptConnection } = {}
-- Roblox stretches the colour of anything covering the whole safe area out to the edges by itself
-- (ScreenGui.SafeAreaCompatibility), but not the HUD's menus every time: with the strips as well,
-- a pop-up's dim was laid twice there, dark bands either side (Studio replay, 2026-12-26). So the
-- stretching is off on a screen while the strips stand in for its see-through dim, and back on
-- after. (Not for a solid page: its picture or colour stretches over the strips.)
local stretchOff: { [ScreenGui]: boolean } = {}
local function stretch(off: { [ScreenGui]: boolean })
	for sg in stretchOff do
		if not off[sg] then
			sg.SafeAreaCompatibility = Enum.SafeAreaCompatibility.FullscreenExtension
		end
	end
	for sg in off do
		if not stretchOff[sg] then
			sg.SafeAreaCompatibility = Enum.SafeAreaCompatibility.None
		end
	end
	stretchOff = off
end

-- Several see-through layers over one another as one: its colour and transparency.
function MenuTouch.blend(layers: { { color: Color3, clear: number } }): (Color3, number)
	local r, g, b, clear = 0, 0, 0, 1
	for _, l in layers do
		local solid = 1 - l.clear
		r = l.color.R * solid + r * l.clear
		g = l.color.G * solid + g * l.clear
		b = l.color.B * solid + b * l.clear
		clear *= l.clear
	end
	local solid = math.max(1 - clear, 0.001)
	return Color3.new(r / solid, g / solid, b / solid), clear
end

local function paintEdges()
	local screen: ScreenGui? = nil
	local layers: { { color: Color3, clear: number } } = {}
	local off: { [ScreenGui]: boolean } = {}
	for _, g in painted do
		local sg = g:FindFirstAncestorWhichIsA("ScreenGui")
		if sg and g.BackgroundTransparency < 0.98 and shows(g) then
			screen = screen or sg
			table.insert(layers, { color = g.BackgroundColor3, clear = g.BackgroundTransparency })
			if g.BackgroundTransparency > 0.02 then
				off[sg] = true
			end
		end
	end
	stretch(off)
	if not (edges and screen) then
		for _, f in strips do
			f.Visible = false
		end
		return
	end
	local color, clear = MenuTouch.blend(layers)
	local full = edges.AbsoluteSize
	local at, size = screen.AbsolutePosition - edges.AbsolutePosition, screen.AbsoluteSize
	-- left, right, top, bottom
	local rects = {
		{ 0, 0, at.X, full.Y },
		{ at.X + size.X, 0, full.X - at.X - size.X, full.Y },
		{ at.X, 0, size.X, at.Y },
		{ at.X, at.Y + size.Y, size.X, full.Y - at.Y - size.Y },
	}
	for i, r in rects do
		local f = strips[i]
		f.Position = UDim2.fromOffset(r[1], r[2])
		f.Size = UDim2.fromOffset(math.max(0, r[3]), math.max(0, r[4]))
		f.BackgroundColor3 = color
		f.BackgroundTransparency = clear
		f.Visible = r[3] >= 1 and r[4] >= 1
	end
end
local function follow(list: { GuiObject })
	local same = #list == #painted
	for _, g in list do
		same = same and table.find(painted, g) ~= nil
	end
	if same then
		paintEdges()
		return
	end
	for _, c in paintConns do
		c:Disconnect()
	end
	paintConns = {}
	painted = list
	for _, g in list do
		for _, prop in { "BackgroundTransparency", "BackgroundColor3", "Visible" } do
			table.insert(paintConns, g:GetPropertyChangedSignal(prop):Connect(paintEdges))
		end
	end
	paintEdges()
end

-- The tutorial's dim round what to tap next (Popups/Tutorial's four panes): not a menu, so the
-- controls stay, but its dim reaches the edges too.
local panes: { [GuiObject]: boolean } = {}
local function tutorialDim(): { GuiObject }
	for p in panes do
		if not p:IsDescendantOf(game) then
			panes[p] = nil
		elseif shows(p) then
			return { p }
		end
	end
	return {}
end

local function update()
	local want = MenuTouch.open()
	follow(if want then covers else tutorialDim())
	if want and not off then
		off = true
		GuiService.TouchControlsEnabled = false
	elseif not want and off then
		off = false
		GuiService.TouchControlsEnabled = true
	end
end

-- (Ui.new sets a layer's size before parenting it, so it's known when it's added.)
local function consider(d: Instance)
	if d:IsA("GuiButton") and full(d) then
		watched[d] = true
	elseif d:IsA("Frame") and string.match(d.Name, "^Dim[1-4]$") then
		panes[d] = true
	end
end

-- Watches the layers already under `root` (start does it for PlayerGui; previews call it).
function MenuTouch.watch(root: Instance)
	for _, d in root:GetDescendants() do
		consider(d)
	end
end

local waiting = false
function MenuTouch.start()
	-- (Touch can turn on after the game has loaded: a laptop's touch screen, Studio's phone view.
	-- Giving up here left bright strips beside every menu: 2026-12-26.)
	if not UserInputService.TouchEnabled then
		if not waiting then
			waiting = true
			local conns: { RBXScriptConnection } = {}
			local function look()
				if UserInputService.TouchEnabled then
					for _, c in conns do
						c:Disconnect()
					end
					MenuTouch.start()
				end
			end
			table.insert(conns, UserInputService:GetPropertyChangedSignal("TouchEnabled"):Connect(look))
			table.insert(conns, UserInputService.LastInputTypeChanged:Connect(look))
		end
		return
	end
	local pg = Players.LocalPlayer:WaitForChild("PlayerGui")
	-- One set of strips only: a second set left over on the screen dims the notch edges twice,
	-- darker than the menu's own dim (Kegan's phone, 2026-12-26: dark bands either side).
	if edges then
		return
	end
	for _, old in pg:GetChildren() do
		if old.Name == "Edges" and old:IsA("ScreenGui") then
			old:Destroy()
		end
	end
	local e = Instance.new("ScreenGui")
	e.Name = "Edges"
	e.ResetOnSpawn = false
	e.IgnoreGuiInset = true
	e.ScreenInsets = Enum.ScreenInsets.None
	e.DisplayOrder = -1
	for i = 1, 4 do
		local f = Instance.new("Frame")
		f.Name = `Strip{i}`
		f.BorderSizePixel = 0
		f.Visible = false
		f.Parent = e
		strips[i] = f
	end
	e.Parent = pg
	edges = e
	MenuTouch.watch(pg)
	pg.DescendantAdded:Connect(consider)
	-- (Menus open and close from many places: a light look four times a second.)
	task.spawn(function()
		while true do
			update()
			task.wait(0.25)
		end
	end)
end

return MenuTouch
