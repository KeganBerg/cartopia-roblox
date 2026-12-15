--!strict
-- The Financial District's stock tickers (shared/Storefront's granite fronts: the lit band on each
-- bronze canopy): the market's prices run along them, right to left, as on a real exchange.
-- client/Farmland builds each band's lettering as two copies side by side in a clipped SurfaceGui
-- (TickA, TickB) and tags the part "Ticker"; this slides them along, only for bands near the camera.

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local Tickers = {}

Tickers.SPEED = 5 -- studs a second
Tickers.REACH = 260 -- only bands this near the camera move
local STEP = 1 / 30 -- (no need to move them every frame)

function Tickers.start()
	local parts: { [BasePart]: boolean } = {}
	local ok = pcall(function()
		for _, p in CollectionService:GetTagged("Ticker") do
			if p:IsA("BasePart") then
				parts[p] = true
			end
		end
		CollectionService:GetInstanceAddedSignal("Ticker"):Connect(function(p: Instance)
			if p:IsA("BasePart") then
				parts[p] = true
			end
		end)
		CollectionService:GetInstanceRemovedSignal("Ticker"):Connect(function(p: Instance)
			parts[p :: BasePart] = nil
		end)
	end)
	if not ok then
		return
	end
	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc < STEP then
			return
		end
		acc = 0
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end
		local at = cam.CFrame.Position
		local t = os.clock()
		for part in parts do
			if not part.Parent then
				parts[part] = nil
				continue
			end
			if (part.Position - at).Magnitude > Tickers.REACH then
				continue
			end
			local span = (part:GetAttribute("TickerSpan") :: number?) or 3
			-- How far along it has run, in band widths, round and round.
			local shift = (t * Tickers.SPEED / math.max(part.Size.X, 1)) % span
			for _, gui in part:GetChildren() do
				if gui:IsA("SurfaceGui") then
					local a = gui:FindFirstChild("TickA") :: GuiObject?
					local b = gui:FindFirstChild("TickB") :: GuiObject?
					if a and b then
						a.Position = UDim2.fromScale(-shift, 0)
						b.Position = UDim2.fromScale(span - shift, 0)
					end
				end
			end
		end
	end)
end

return Tickers
