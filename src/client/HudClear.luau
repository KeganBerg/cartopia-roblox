--!strict
-- Things drawn in the world (building bubbles, the tutorial's gold arrow) that would show behind
-- the HUD's top-centre column (town name, MY CARS, goal tracker): from the town view they sat
-- right under the pills and read as a card stuck behind them (Kegan, 2026-12-14, "overlapping").
-- HudClear.behind says when a world point, drawn this many pixels round it, falls there.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")

local HudClear = {}

-- The column's pieces on screen just now (only what's showing: the frame itself is taller).
local function column(): { { number } }
	local out = {}
	local pg = Players.LocalPlayer and Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local gui = pg and pg:FindFirstChild("Cartopia")
	local root = gui and gui:FindFirstChild("Root")
	local centre = root and root:FindFirstChild("Center")
	if not (centre and centre:IsA("GuiObject") and centre.Visible) then
		return out
	end
	-- (GUI positions count from under Roblox's top bar, even on the HUD, but the camera's points from
	-- the screen's top: without this the goal pill counted 58 px higher than it's drawn, and a
	-- bubble under its lower edge stayed up, 2026-12-29.)
	local ok, inset = pcall(function()
		return GuiService:GetGuiInset()
	end)
	local bar = if ok and inset then inset else Vector2.zero
	for _, k in centre:GetChildren() do
		if k:IsA("GuiObject") and k.Visible and k.AbsoluteSize.X > 2 then
			local p, z = k.AbsolutePosition, k.AbsoluteSize
			table.insert(out, { p.X + bar.X, p.Y + bar.Y, p.X + z.X + bar.X, p.Y + z.Y + bar.Y })
		end
	end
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
	local ok, p, onScreen = pcall(cam.WorldToViewportPoint, cam, at)
	if not ok or not onScreen then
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
	return HudClear.behind(on.Position + gui.StudsOffsetWorldSpace, halfW, gui.Size.Y.Offset / 2)
end

-- The column's pieces once, for checking many points in one go.
HudClear.column = column

return HudClear
