--!strict
-- Every town's far copy (server/TownView._farCopy: each building's biggest pieces, persistent) is
-- shown only while that building itself isn't here: instance streaming sends a player the real
-- buildings within about 1,024 studs, and the copy stands in for one further off. Once the real
-- building streams in, its copy is hidden (the two sit in the same place and would flicker), and
-- shown again when it streams out. The swap in is a short crossfade (client/FadeIn).

local FadeIn = require(script.Parent.FadeIn)
local BuildLand = require(script.Parent.BuildLand) :: any

local TownFar = {}

-- A building arriving further than this from the camera has streamed in (Workspace's
-- StreamingMinRadius is 256): nearer, it's been built or upgraded where the player can see.
local STREAMED = 400

local function watchTown(town: Instance)
	local far = town:WaitForChild("Far", 30)
	local buildings = town:WaitForChild("Buildings", 30)
	if not far or not buildings then
		return
	end
	-- Which buildings are here now.
	local here: { [string]: boolean } = {}
	local function show(part: Instance)
		if part:IsA("BasePart") then
			local uid = part:GetAttribute("Uid")
			part.LocalTransparencyModifier = if type(uid) == "string" and here[uid] then 1 else 0
		end
	end
	local function arrive(m: Instance)
		here[m.Name] = true
		-- (The real building dissolves in over its copy, and the copy dissolves away a little
		-- slower, so there's never a gap: client/FadeIn.)
		-- Only one streaming in from afar: a building put up or upgraded in front of the player
		-- keeps its own build animation.
		local camera = workspace.CurrentCamera
		local soft = m:IsA("Model") and camera ~= nil and (m:GetPivot().Position - camera.CFrame.Position).Magnitude > STREAMED and not BuildLand.expecting(m)
		if soft then
			FadeIn.show(m)
		end
		for _, p in far:GetChildren() do
			if p:GetAttribute("Uid") == m.Name then
				if soft then
					FadeIn.hide(p, FadeIn.TIME * 1.6)
				else
					show(p)
				end
			end
		end
	end
	local function leave(m: Instance)
		here[m.Name] = nil
		-- (The real one has gone already: its copy is back at once.)
		for _, p in far:GetChildren() do
			if p:GetAttribute("Uid") == m.Name then
				FadeIn.stop(p)
				show(p)
			end
		end
	end
	for _, m in buildings:GetChildren() do
		here[m.Name] = true
	end
	buildings.ChildAdded:Connect(arrive)
	buildings.ChildRemoved:Connect(leave)
	for _, p in far:GetChildren() do
		show(p)
	end
	far.ChildAdded:Connect(show)
end

function TownFar.start()
	task.spawn(function()
		local towns = workspace:WaitForChild("Towns", math.huge)
		for _, t in towns:GetChildren() do
			task.spawn(watchTown, t)
		end
		towns.ChildAdded:Connect(function(t)
			watchTown(t)
		end)
	end)
end

return TownFar
