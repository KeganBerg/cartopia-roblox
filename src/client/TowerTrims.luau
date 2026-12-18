--!strict
-- A tower's close-up outside trim (shared/Metro's and shared/Downtown's "Ledge" bands and corner
-- "Pier"s, built by client/Farmland) inside a box. They aren't queryable (CanQuery off), so a box
-- query for what's in a floor's way never finds them; a ledge is a slab the tower's whole width,
-- and one at head height on a floor you're on is a ceiling you jump up through. client/Lifts and
-- client/HomeView hide them with the tower's body.

local TowerTrims = {}

local NAMES = { Ledge = true, Pier = true }

-- The trim parts whose middle is inside the box (frame: its middle; size: its full size), with a
-- little slack round the sides for the bands that stick out past the tower's faces.
function TowerTrims.find(frame: CFrame, size: Vector3): { BasePart }
	local out = {}
	local farm = workspace:FindFirstChild("Farmland")
	if not farm then
		return out
	end
	local hx, hy, hz = size.X / 2 + 3, size.Y / 2, size.Z / 2 + 3
	for _, part in farm:GetDescendants() do
		if part:IsA("BasePart") and NAMES[part.Name] then
			local p = frame:PointToObjectSpace(part.Position)
			-- (A pier runs the tower's whole height: it counts when the box is anywhere along it.)
			local ry = hy + part.Size.Y / 2
			if math.abs(p.X) <= hx and math.abs(p.Z) <= hz and math.abs(p.Y) <= ry then
				table.insert(out, part)
			end
		end
	end
	return out
end

return TowerTrims
