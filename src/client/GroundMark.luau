--!strict
-- A parking bay painted on the road where to pull up (a fare's stops, client/Taxi; the next leg of
-- a test drive, client/BizDealer): four corner brackets round it and a chevron pointing in from
-- each end. (Glowing discs and rings until 2026-12-28.)
--
--   GroundMark.bay(parent, cf, colour, long?, wide?): { BasePart }
--     cf: the bay's middle on the road, its x along the road. long, wide: its size in studs.

local FlatPaint = require(game:GetService("ReplicatedStorage").Shared.FlatPaint)

local GroundMark = {}

function GroundMark.bay(parent: Instance, cf: CFrame, colour: Color3, long: number?, wide: number?): { BasePart }
	local L, W = (long or 24) / 2, (wide or 11) / 2
	local ARM, T = 4.2, 0.6
	local list: { BasePart } = {}
	local function line(x: number, z: number, w: number, d: number, turn: number?)
		local p = Instance.new("Part")
		p.Name = "BayLine"
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Material = Enum.Material.SmoothPlastic
		p.Color = colour
		p.Size = Vector3.new(w, 0.1, d)
		p.CFrame = cf * CFrame.new(x, 0.12, z) * CFrame.Angles(0, turn or 0, 0)
		p.Parent = parent
		FlatPaint.mark(p, 0.17, 0.05)
		table.insert(list, p)
	end
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			line(sx * (L - ARM / 2), sz * W, ARM, T)
			line(sx * (L - T / 2), sz * (W - (ARM * 0.7 + T) / 2), T, ARM * 0.7 - T)
			-- (Half of the chevron at this end: its point toward the middle.)
			line(sx * 5.6, sz * 1.15, 3.2, T, sx * sz * math.rad(-42))
		end
	end
	return list
end

return GroundMark
