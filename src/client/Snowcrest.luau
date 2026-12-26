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

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Snowcrest = require(Shared:WaitForChild("Snowcrest")) :: any
local DayNight = require(script.Parent.DayNight) :: any

local SnowcrestClient = {}

local player = Players.LocalPlayer

-- The crisp mountain grade: a whisper of blue, a little brighter, a touch less colour.
SnowcrestClient.TINT = Color3.new(0.975, 0.99, 1)
SnowcrestClient.BRIGHTNESS = 0.02
SnowcrestClient.SATURATION = -0.03
local EASE = TweenInfo.new(2.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)

local lookOn = false
local grade: ColorCorrectionEffect? = nil
local tween: Tween? = nil

local function setLook(on: boolean)
	if on == lookOn then
		return
	end
	lookOn = on
	local g = grade
	if not g then
		local made = Instance.new("ColorCorrectionEffect")
		made.Name = "SnowcrestCrisp"
		made.TintColor = Color3.new(1, 1, 1)
		made.Saturation = 0
		made.Brightness = 0
		made.Parent = Lighting
		grade = made
		g = made
	end
	if tween then
		tween:Cancel()
	end
	local t = TweenService:Create(g :: ColorCorrectionEffect, EASE, {
		TintColor = if on then SnowcrestClient.TINT else Color3.new(1, 1, 1),
		Saturation = if on then SnowcrestClient.SATURATION else 0,
		Brightness = if on then SnowcrestClient.BRIGHTNESS else 0,
	})
	tween = t
	t:Play()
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
