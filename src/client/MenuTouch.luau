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

function MenuTouch.open(): boolean
	-- Any HUD menu (client/Hud's open menu: the Daily Spin, Rusty's and the Arcade draw their own
	-- full screens, with no backdrop button).
	local pg = Players.LocalPlayer and Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local hud = pg and pg:FindFirstChild("Cartopia")
	local ref = hud and hud:FindFirstChild("OpenMenu")
	if ref and ref:IsA("ObjectValue") and ref.Value and ref.Value.Parent then
		return true
	end
	local camera = workspace.CurrentCamera
	local view = if camera then camera.ViewportSize else Vector2.new(1, 1)
	local found = false
	for b in watched do
		local ok, covers = pcall(function()
			if not b:IsDescendantOf(game) then
				return nil
			end
			local s = b.AbsoluteSize
			return shows(b) and s.X >= view.X * COVER and s.Y >= view.Y * COVER
		end)
		if not ok or covers == nil then
			watched[b] = nil
		elseif covers then
			found = true
			break
		end
	end
	return found
end

local function update()
	local want = MenuTouch.open()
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
	end
end

-- Watches the layers already under `root` (start does it for PlayerGui; previews call it).
function MenuTouch.watch(root: Instance)
	for _, d in root:GetDescendants() do
		consider(d)
	end
end

function MenuTouch.start()
	if not UserInputService.TouchEnabled then
		return
	end
	local pg = Players.LocalPlayer:WaitForChild("PlayerGui")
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
