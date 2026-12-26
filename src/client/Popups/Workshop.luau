--!strict
-- Sparkplug Customs' lifts (shared/Sparkplug; the builder is client/Panels/Workshop): a BUILD
-- prompt (G, or its tap button on a phone) over each of the three lifts. Drive onto one (or walk
-- up) and press it: the builder opens, on the car you're sat in if it's one you built, else on a
-- new build. A soft glow on the lift's pad shows where to stop.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Sparkplug = require(Shared:WaitForChild("Sparkplug")) :: any

local Popup = {}

local player = Players.LocalPlayer

-- The car you're sat in, by uid, if it's one of your own (client/GetIn).
local function ridingUid(): string?
	local ok, uid = pcall(function()
		return (require(script.Parent.Parent.GetIn) :: any).riding()
	end)
	return if ok then uid else nil
end

function Popup.start(ctx: any)
	local folder = Instance.new("Folder")
	folder.Name = "SparkplugLifts"
	folder.Parent = workspace
	for i, at in Sparkplug.lifts() do
		local anchor = Instance.new("Part")
		anchor.Name = `Lift{i}`
		anchor.Anchored = true
		anchor.CanCollide = false
		anchor.CanQuery = false
		anchor.CanTouch = false
		anchor.Transparency = 1
		anchor.Size = Vector3.new(1, 1, 1)
		anchor.CFrame = CFrame.new(at[1], Sparkplug.TOP + 4, at[2])
		anchor.Parent = folder
		local p = Instance.new("ProximityPrompt")
		p.ObjectText = Sparkplug.NAME
		p.ActionText = "Build"
		p.KeyboardKeyCode = Enum.KeyCode.G
		p.GamepadKeyCode = Enum.KeyCode.DPadUp
		p.HoldDuration = 0
		-- (From anywhere on the lift's pad, sat in a car or on foot beside it.)
		p.MaxActivationDistance = 15
		p.RequiresLineOfSight = false
		p.Parent = anchor
		p.Triggered:Connect(function()
			if ctx.panel and ctx.panel() ~= nil then
				return
			end
			ctx.open("workshop", { lift = i, uid = ridingUid() })
		end)
	end
	local _ = player
end

return Popup
