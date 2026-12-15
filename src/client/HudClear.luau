--!strict
-- Things drawn in the world (building bubbles, the tutorial's gold arrow) that would show behind
-- the HUD's top-centre column (town name, MY CARS, goal tracker): from the town view they sat
-- right under the pills and read as a card stuck behind them (Kegan, 2026-12-14, "overlapping").
-- HudClear.behind says when a world point, drawn this many pixels round it, falls there.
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
	for _, k in centre:GetChildren() do
		if k:IsA("GuiObject") and k.Visible and k.AbsoluteSize.X > 2 then
			local p, z = k.AbsolutePosition, k.AbsoluteSize
			table.insert(out, { p.X, p.Y, p.X + z.X, p.Y + z.Y })
			-- (A new town's hand and NEXT GOAL tag hang under the goal tracker: client/Guide.)
			local hand = k:FindFirstChild("GoalHand")
			if hand and hand:IsA("GuiObject") and hand.Visible then
				local hp, hz = hand.AbsolutePosition, hand.AbsoluteSize
				table.insert(out, { hp.X, hp.Y, hp.X + hz.X, hp.Y + hz.Y })
			end
		end
	end
	return out
end

-- Whether `at` in the world, drawn `halfW` x `halfH` pixels each way round its point on screen,
-- reaches under any of the column's pieces. (The HUD ignores the top bar's inset, so its
-- points are the viewport's, as the camera's are.)
function HudClear.behind(at: Vector3, halfW: number, halfH: number, pieces: { { number } }?): boolean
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
		if p.X + halfW > r[1] and p.X - halfW < r[3] and p.Y + halfH > r[2] and p.Y - halfH < r[4] then
			return true
		end
	end
	return false
end

-- The column's pieces once, for checking many points in one go.
HudClear.column = column

return HudClear
