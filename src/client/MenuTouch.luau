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
local cover: GuiObject? = nil -- the layer MenuTouch.open() last found covering the screen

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

function MenuTouch.open(): boolean
	-- Any HUD menu (client/Hud's open menu: the Daily Spin, Rusty's and the Arcade draw their own
	-- full screens, with no backdrop button).
	local pg = Players.LocalPlayer and Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local hud = pg and pg:FindFirstChild("Cartopia")
	local ref = hud and hud:FindFirstChild("OpenMenu")
	if ref and ref:IsA("ObjectValue") and ref.Value and ref.Value.Parent then
		cover = if ref.Value:IsA("GuiObject") then dimOf(ref.Value) else nil
		return true
	end
	cover = nil
	local camera = workspace.CurrentCamera
	local view = if camera then camera.ViewportSize else Vector2.new(1, 1)
	local found = false
	for b in watched do
		local ok, covers = pcall(function()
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
		if not ok or covers == nil then
			watched[b] = nil
		elseif covers then
			-- (The one with a colour, when several cover the screen: a clear full-screen button found
			-- first left the strips beside a Level Up or a Leave Race unpainted, 2026-12-26.)
			found = true
			cover = dimOf(b)
			if (cover :: GuiObject).BackgroundTransparency < 0.98 then
				break
			end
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
local painted: GuiObject? = nil
local paintConns: { RBXScriptConnection } = {}
-- Roblox stretches the colour of anything covering the whole safe area out to the edges by itself
-- (ScreenGui.SafeAreaCompatibility), but not the HUD's menus every time: with the strips as well,
-- a pop-up's dim was laid twice there, dark bands either side (Studio replay, 2026-12-26). So the
-- stretching is off on a screen while the strips stand in for its see-through dim, and back on
-- after. (Not for a solid page: its picture or colour stretches over the strips.)
local stretchOff: ScreenGui? = nil
local function stretch(sg: ScreenGui?)
	if stretchOff == sg then
		return
	end
	if stretchOff then
		stretchOff.SafeAreaCompatibility = Enum.SafeAreaCompatibility.FullscreenExtension
	end
	stretchOff = sg
	if sg then
		sg.SafeAreaCompatibility = Enum.SafeAreaCompatibility.None
	end
end
local function paintEdges()
	local g = painted
	local sg = g and g:FindFirstAncestorWhichIsA("ScreenGui")
	local on = edges ~= nil and g ~= nil and sg ~= nil and g.BackgroundTransparency < 0.98 and shows(g)
	stretch(if on and g and g.BackgroundTransparency > 0.02 then sg else nil)
	if not on or not (edges and g and sg) then
		for _, f in strips do
			f.Visible = false
		end
		return
	end
	local full = edges.AbsoluteSize
	local at, size = sg.AbsolutePosition - edges.AbsolutePosition, sg.AbsoluteSize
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
		f.BackgroundColor3 = g.BackgroundColor3
		f.BackgroundTransparency = g.BackgroundTransparency
		f.Visible = r[3] >= 1 and r[4] >= 1
	end
end
local function follow(g: GuiObject?)
	if g == painted then
		paintEdges()
		return
	end
	for _, c in paintConns do
		c:Disconnect()
	end
	paintConns = {}
	painted = g
	if g then
		for _, prop in { "BackgroundTransparency", "BackgroundColor3", "Visible" } do
			table.insert(paintConns, g:GetPropertyChangedSignal(prop):Connect(paintEdges))
		end
	end
	paintEdges()
end

-- The tutorial's dim round what to tap next (Popups/Tutorial's four panes): not a menu, so the
-- controls stay, but its dim reaches the edges too.
local panes: { [GuiObject]: boolean } = {}
local function tutorialDim(): GuiObject?
	for p in panes do
		if not p:IsDescendantOf(game) then
			panes[p] = nil
		elseif shows(p) then
			return p
		end
	end
	return nil
end

local function update()
	local want = MenuTouch.open()
	follow(if want then cover else tutorialDim())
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
