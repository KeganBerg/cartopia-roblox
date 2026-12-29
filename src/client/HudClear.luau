--!strict
-- Things drawn in the world (building bubbles, the tutorial's gold arrow) that would show behind
-- the HUD's top-centre column (town name, MY CARS, goal tracker): from the town view they sat
-- right under the pills and read as a card stuck behind them (Kegan, 2026-12-14, "overlapping").
-- The town's bubbles keep out from under the rest of the HUD too (HudClear.hud): the coin and gem
-- pills, the keys, the tip card, Roblox's own buttons. HudClear.behind says when a world point, drawn this many pixels round it, falls there.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")

local Ui = require(script.Parent.Ui)

local HudClear = {}

local function rootOf(): GuiObject?
	local pg = Players.LocalPlayer and Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local gui = pg and pg:FindFirstChild("Cartopia")
	return (gui and gui:FindFirstChild("Root")) :: GuiObject?
end

-- (GUI positions count from under Roblox's top bar, even on the HUD, but the camera's points from
-- the screen's top: without this the goal pill counted 58 px higher than it's drawn, and a
-- bubble under its lower edge stayed up, 2026-12-29.)
local function insetNow(): Vector2
	local ok, inset = pcall(function()
		return GuiService:GetGuiInset()
	end)
	return if ok and inset then inset else Vector2.zero
end

local function rect(g: GuiObject, bar: Vector2): { number }
	local p, z = g.AbsolutePosition, g.AbsoluteSize
	return { p.X + bar.X, p.Y + bar.Y, p.X + z.X + bar.X, p.Y + z.Y + bar.Y }
end

-- The column's pieces on screen just now (only what's showing: the frame itself is taller).
local function column(): { { number } }
	local out = {}
	local root = rootOf()
	local centre = root and root:FindFirstChild("Center")
	if not (centre and centre:IsA("GuiObject") and centre.Visible) then
		return out
	end
	local bar = insetNow()
	for _, k in centre:GetChildren() do
		if k:IsA("GuiObject") and k.Visible and k.AbsoluteSize.X > 2 then
			table.insert(out, rect(k, bar))
		end
	end
	return out
end

-- Root's layers that aren't the HUD: menus and pop-ups (they cover the town anyway), passing rewards,
-- and the tutorial's card (it points at a bubble, which must stay).
local SKIP: { [string]: boolean } = { Panel = true, Popup = true, Toasts = true, Tutorial = true, Fly = true, Sparkle = true, Gain = true }

-- Every drawn piece under `g` (a see-through holder counts by what's in it).
local GAP = 6 -- clear pixels round each, so two outlines never merge
local function pieces(g: GuiObject, bar: Vector2, wide: number, out: { { number } }, depth: number)
	local z = g.AbsoluteSize
	if not g.Visible or z.X > wide then
		return
	end
	local picture = g:IsA("ImageLabel") and g.Image ~= "" and g.ImageTransparency < 0.95
	local words = (g:IsA("TextLabel") or g:IsA("TextButton")) and g.Text ~= "" and g.TextTransparency < 0.95
	if g.BackgroundTransparency < 0.95 or picture or words then
		if z.X > 2 and z.Y > 2 then
			local r = rect(g, bar)
			table.insert(out, { r[1] - GAP, r[2] - GAP, r[3] + GAP, r[4] + GAP })
		end
	elseif depth > 0 then
		for _, c in g:GetChildren() do
			if c:IsA("GuiObject") then
				pieces(c, bar, wide, out, depth - 1)
			end
		end
	end
end

-- The whole HUD's pieces and Roblox's own buttons, read at most ten times a second.
local kept: { { number } } = {}
local keptAt = -1
function HudClear.hud(): { { number } }
	local t = os.clock()
	if t - keptAt < 0.1 then
		return kept
	end
	keptAt = t
	local out = {}
	local bar = insetNow()
	local root = rootOf()
	local cam = workspace.CurrentCamera
	if root and cam then
		-- (A screen-wide tint or vignette isn't something a bubble hides behind.)
		local wide = cam.ViewportSize.X * 0.7
		for _, c in root:GetChildren() do
			if c:IsA("GuiObject") and not SKIP[c.Name] then
				pieces(c, bar, wide, out, 5)
			end
		end
	end
	if cam then
		-- (A bubble half off the bottom would poke up between the tiles' labels.)
		table.insert(out, { -1e6, cam.ViewportSize.Y, 1e6, 1e6 })
	end
	local left, height = Ui.topbarInset()
	if left > 0 and height > 0 then
		table.insert(out, { 0, 0, left + GAP, height + GAP })
	end
	kept = out
	return out
end

-- Whether `at` in the world, drawn `halfW` x `halfH` pixels each way round its point on screen,
-- reaches under any of the column's pieces. `over`: pixels more it reaches up.
function HudClear.behind(at: Vector3, halfW: number, halfH: number, pieces: { { number } }?, over: number?): boolean
	local list = pieces or column()
	local cam = workspace.CurrentCamera
	if not cam or #list == 0 then
		return false
	end
	-- (Its point can be off the screen with the bubble still poking in.)
	local ok, p = pcall(function()
		return cam:WorldToViewportPoint(at)
	end)
	if not ok or p.Z <= 0 then
		return false
	end
	for _, r in list do
		if p.X + halfW > r[1] and p.X - halfW < r[3] and p.Y + halfH > r[2] and p.Y - halfH - (over or 0) < r[4] then
			return true
		end
	end
	return false
end

-- The same for a bubble's billboard, pinned over a part with its bubble at the top of it.
function HudClear.hides(gui: BillboardGui, halfW: number): boolean
	local on = gui.Adornee
	if not (on and on:IsA("BasePart")) then
		return false
	end
	return HudClear.behind(on.Position + gui.StudsOffsetWorldSpace, halfW, gui.Size.Y.Offset / 2, HudClear.hud())
end

-- The column's pieces once, for checking many points in one go.
HudClear.column = column

return HudClear
