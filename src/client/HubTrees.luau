--!strict
-- The Hub square's corner trees and the rows round Motor Row, as the towns' own detailed pine and
-- oak (client/TownTrees). The server builds each as a "HubTree" model of plain balls on a trunk
-- (shared/HubPlaza, shared/MotorRow) with where its foot stands, its kind and how tall it is; once
-- the tree meshes are down, this swaps the balls for the real tree. Until then (or if the meshes
-- never come) the plain one stays, so there's never a bare spot.

local Workspace = game:GetService("Workspace")

local TownTrees = require(script.Parent:WaitForChild("TownTrees")) :: any
local Detail = require(script.Parent:WaitForChild("Detail")) :: any

local HubTrees = {}

local LOOK_EVERY = 1.5 -- seconds between tries while the meshes are on their way
local PER_STEP = 2 -- trees swapped at once, so the swap never stalls a frame

-- Swaps one plain tree for the real one. Returns whether it did.
function HubTrees.swap(holder: Model, index: number): boolean
	local foot, kind, height = holder:GetAttribute("Foot"), holder:GetAttribute("Kind"), holder:GetAttribute("Height")
	if typeof(foot) ~= "Vector3" or type(kind) ~= "string" or type(height) ~= "number" then
		return false
	end
	local real = TownTrees.build(kind, height / TownTrees.HEIGHT[kind], { solid = true, shadow = not Detail.low() })
	if not real then
		return false
	end
	-- (Turned by the golden angle, so no two neighbours show the same side.)
	real:PivotTo(CFrame.new(foot) * CFrame.Angles(0, (index * 2.399) % (2 * math.pi), 0))
	real.Name = "HubTreeReal"
	local parent = holder.Parent
	holder:Destroy()
	real.Parent = parent
	return true
end

-- Every plain tree still standing under the shared world.
function HubTrees.waiting(world: Instance): { Model }
	local out: { Model } = {}
	for _, d in world:GetDescendants() do
		if d:IsA("Model") and d.Name == "HubTree" then
			table.insert(out, d)
		end
	end
	return out
end

function HubTrees.start()
	task.spawn(function()
		local world = Workspace:WaitForChild("World", 120)
		if not world then
			return
		end
		while not TownTrees.ready() do
			task.wait(LOOK_EVERY)
		end
		-- (The Hub and Motor Row are persistent, but may still be arriving: look a few times.)
		local index = 0
		for _ = 1, 20 do
			for _, holder in HubTrees.waiting(world) do
				index += 1
				HubTrees.swap(holder, index)
				if index % PER_STEP == 0 then
					task.wait()
				end
			end
			task.wait(LOOK_EVERY * 2)
		end
	end)
end

return HubTrees
