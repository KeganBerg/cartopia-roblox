--!strict
-- Snowcrest Peaks on this player's client (shared/Snowcrest has its shape): the resort's own look
-- while you're up Whitepine Pass or in the valley.
--
--   - always winter there (DayNight.snowcrest: the town's weather turns to a gentle snowfall, the
--     light takes winter's cool nudge, no leaves or petals in the air), whatever the season back on
--     the farms;
--   - a soft cool, crisp grade over the light, eased in and out (no hard switch).
--
-- Alpenglow Village's buildings and the pinewoods are client/Farmland's (shared/SnowTown,
-- shared/SnowWoods); the shops' insides client/Interiors'.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Snowcrest = require(Shared:WaitForChild("Snowcrest")) :: any
local DayNight = require(script.Parent.DayNight) :: any

local SnowcrestClient = {}

local player = Players.LocalPlayer

-- The crisp mountain grade: a whisper of blue, a touch less colour, and less glare off the snow by day.
SnowcrestClient.TINT = Color3.new(0.975, 0.99, 1)
SnowcrestClient.BRIGHTNESS = 0
-- (Studio 2026-12-28: by day the snow read 244 of 255 and the far hills vanished into the sky.)
SnowcrestClient.EXPOSURE = -0.25
SnowcrestClient.SATURATION = -0.03

local lookOn = false

local function setLook(on: boolean)
	if on == lookOn then
		return
	end
	lookOn = on
	DayNight.setPlace("snowcrest", if on then { tint = SnowcrestClient.TINT, saturation = SnowcrestClient.SATURATION, brightness = SnowcrestClient.BRIGHTNESS, exposure = SnowcrestClient.EXPOSURE } else nil)
	DayNight.snowcrest = on
	player:SetAttribute("InSnowcrest", if on then true else nil)
end
SnowcrestClient.setLook = setLook

function SnowcrestClient.start()
	local last = -math.huge
	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		if now - last < 0.5 then
			return
		end
		last = now
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local cam = workspace.CurrentCamera
		local p = if root then root.Position elseif cam then cam.Focus.Position else nil
		if p then
			setLook(Snowcrest.near(p.X, p.Z, 0))
		end
	end)
end

return SnowcrestClient
