--!strict
-- Finds the player's own town in the world (Workspace.Towns, drawn by the server's TownView) and
-- converts between world positions and the web game's tile grid.

local Players = game:GetService("Players")

local Town = {}

function Town.folder(): Folder?
	local towns = workspace:FindFirstChild("Towns")
	if not towns then
		return nil
	end
	for _, f in towns:GetChildren() do
		if f:GetAttribute("Owner") == Players.LocalPlayer.UserId then
			return f :: Folder
		end
	end
	return nil
end

-- Tile (x, z) to a world position on the ground at its centre (x, z may be fractional).
function Town.tileToWorld(x: number, z: number): Vector3?
	local f = Town.folder()
	if not f then
		return nil
	end
	local origin: Vector3 = f:GetAttribute("Origin") :: any
	local tile: number = f:GetAttribute("TileSize") :: any
	local grid: number = f:GetAttribute("Grid") :: any
	return origin + Vector3.new((x - (grid - 1) / 2) * tile, 0, (z - (grid - 1) / 2) * tile)
end

-- The tile under a world position.
function Town.worldToTile(p: Vector3): (number?, number?)
	local f = Town.folder()
	if not f then
		return nil, nil
	end
	local origin: Vector3 = f:GetAttribute("Origin") :: any
	local tile: number = f:GetAttribute("TileSize") :: any
	local grid: number = f:GetAttribute("Grid") :: any
	local d = p - origin
	return math.round(d.X / tile + (grid - 1) / 2), math.round(d.Z / tile + (grid - 1) / 2)
end

function Town.tileSize(): number
	local f = Town.folder()
	return if f then f:GetAttribute("TileSize") :: any else 20
end

-- How far over a building's tap box (its PrimaryPart, the "Hit" TownView puts round the whole
-- model, centred half way up) a bubble pinned to that box sits: `gap` studs over the roof. The
-- box's middle is half the building's height up, so adding the whole Height floated bubbles half a
-- building over the roof (50 studs over a tall tower).
function Town.overRoof(model: Model, gap: number): number
	local hit = model.PrimaryPart
	if hit then
		return hit.Size.Y / 2 + gap
	end
	return ((model:GetAttribute("Height") :: number?) or 10) + gap
end

-- Where a screen point (mouse or finger, as InputObject.Position gives it: below Roblox's top
-- bar) meets the ground.
function Town.groundAt(screen: Vector2): Vector3?
	local cam = workspace.CurrentCamera
	local ray = cam:ScreenPointToRay(screen.X, screen.Y)
	if math.abs(ray.Direction.Y) < 1e-4 then
		return nil
	end
	local t = -ray.Origin.Y / ray.Direction.Y
	if t < 0 then
		return nil
	end
	return ray.Origin + ray.Direction * t
end

return Town
