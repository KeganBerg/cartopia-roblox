--!strict
-- Never lets the player drop through the world's ground. Out past the ring road the ground is
-- Terrain (server/Landscape), written a slice at a time after the server starts and streamed to
-- each player as they near it, so a player who gets there first (or drives fast into land that
-- hasn't streamed in yet) could fall through. Inside it, the plots' ground is parts.
--
-- Twice a second: if this player's character is under the ground shared/Landscape says is there
-- (or, inside the ring road, well under the world's base), it's stood back on top, with a small
-- invisible floor of its own under it for a few seconds while the land comes in. Driving fast out
-- in the countryside, it also asks Roblox to stream in the land ahead.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Land = require(Shared:WaitForChild("Landscape")) :: any
local Metro = require(Shared:WaitForChild("Metro")) :: any

local LandCatch = {}

local FLOOR_LIFE = 6 -- seconds a catching floor stays

function LandCatch.start()
	local player = Players.LocalPlayer
	local floors: { { part: BasePart, gone: number } } = {}
	local wait, ahead = 0, 0
	RunService.Heartbeat:Connect(function(dt)
		wait -= dt
		ahead -= dt
		if wait > 0 then
			return
		end
		wait = 0.5
		local now = os.clock()
		for i = #floors, 1, -1 do
			if now > floors[i].gone then
				floors[i].part:Destroy()
				table.remove(floors, i)
			end
		end
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not (character and root and humanoid) or root.Anchored then
			return
		end
		local p = root.Position
		local feet = p.Y - root.Size.Y / 2 - humanoid.HipHeight
		local down, g = Land.fallen(p.X, feet, p.Z)
		-- Out in Meridian City (shared/Metro) or on its highway: back onto the nearest street.
		local cityDown, cy, cx, cz = Metro.fallen(p.X, feet, p.Z)
		if cityDown then
			down, g = true, cy
			p = Vector3.new(cx, p.Y, cz)
		end
		if down then
			local top = g
			if not top then
				-- Inside the ring road: back onto whatever is under this spot.
				local params = RaycastParams.new()
				params.FilterType = Enum.RaycastFilterType.Exclude
				params.FilterDescendantsInstances = { character }
				local hit = workspace:Raycast(Vector3.new(p.X, 400, p.Z), Vector3.new(0, -420, 0), params)
				top = if hit then hit.Position.Y else 0
			end
			local stand = (top :: number) + 0.5
			-- A floor of its own for a moment, in case the land here hasn't come in yet.
			local floor = Instance.new("Part")
			floor.Name = "LandCatch"
			floor.Anchored = true
			floor.Transparency = 1
			floor.CanTouch = false
			floor.CanQuery = false
			floor.CastShadow = false
			floor.Size = Vector3.new(60, 1, 60)
			floor.CFrame = CFrame.new(p.X, stand - 0.5, p.Z)
			floor.Parent = workspace
			table.insert(floors, { part = floor, gone = now + FLOOR_LIFE })
			character:PivotTo(CFrame.new(p.X, stand + humanoid.HipHeight + root.Size.Y / 2 + 0.2, p.Z) * root.CFrame.Rotation)
			root.AssemblyLinearVelocity = Vector3.zero
			return
		end
		-- Fast out in the countryside: ask for the land ahead to stream in.
		local v = root.AssemblyLinearVelocity
		local flat = Vector3.new(v.X, 0, v.Z)
		if ahead <= 0 and flat.Magnitude > 60 and math.max(math.abs(p.X), math.abs(p.Z)) > Land.INNER - 300 then
			ahead = 1
			local at = p + flat * 2.5
			task.spawn(function()
				pcall(function()
					player:RequestStreamAroundAsync(at, 2)
				end)
			end)
		end
	end)
end

return LandCatch
