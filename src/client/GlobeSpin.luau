--!strict
-- Turns the Globe Tower's globe (shared/Models/GlobeCrown) slowly about its tilted axis, as the web
-- game's GlobeTower.tsx does: the globe, its land, the lit band and its spokes together. Each
-- turning part keeps where it sits in the globe's frame (attribute GlobeAt); the frame is the
-- unturning GlobeAxis part. Only globes near the camera turn.

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local GlobeSpin = {}

GlobeSpin.SPEED = 0.3 -- radians a second (the web's)
GlobeSpin.REACH = 900 -- studs from the camera
local STEP = 1 / 30

function GlobeSpin.start()
	local globes: { [Model]: boolean } = {}
	local ok = pcall(function()
		for _, m in CollectionService:GetTagged("GlobeSpin") do
			if m:IsA("Model") then
				globes[m] = true
			end
		end
		CollectionService:GetInstanceAddedSignal("GlobeSpin"):Connect(function(m: Instance)
			if m:IsA("Model") then
				globes[m] = true
			end
		end)
		CollectionService:GetInstanceRemovedSignal("GlobeSpin"):Connect(function(m: Instance)
			globes[m :: Model] = nil
		end)
	end)
	if not ok then
		return
	end
	local acc = 0
	local parts: { BasePart } = {}
	local frames: { CFrame } = {}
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
		local turn = CFrame.Angles(0, (os.clock() * GlobeSpin.SPEED) % (2 * math.pi), 0)
		table.clear(parts)
		table.clear(frames)
		for m in globes do
			if not m.Parent then
				globes[m] = nil
				continue
			end
			local axis = m:FindFirstChild("GlobeAxis") :: BasePart?
			if not axis or not m:IsDescendantOf(workspace) or (axis.Position - at).Magnitude > GlobeSpin.REACH then
				continue
			end
			local frame = axis.CFrame * turn
			for _, p in m:GetChildren() do
				local offset = p:GetAttribute("GlobeAt")
				if typeof(offset) == "CFrame" and p:IsA("BasePart") then
					table.insert(parts, p)
					table.insert(frames, frame * offset)
				end
			end
		end
		if #parts > 0 then
			workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end)
end

return GlobeSpin
