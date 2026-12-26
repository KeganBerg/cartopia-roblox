--!strict
-- The Sundown Badlands on this player's client (shared/Desert has its shape): the desert's own look
-- while you're down the Sundown Gap or out on the sand.
--
--   - always summer there (DayNight.desert: no snow falling, no season's tint, the town's weather
--     stands down, as on Mango Key), whatever the season back on the farms;
--   - its own warm sand (Terrain's Sand drawn a desert tan while you're there, put back after);
--   - a soft warm grade over the light, eased in and out (no hard switch).
--
-- Cactus Junction's buildings are client/Farmland's (shared/DesertTown); the shops' insides
-- client/Interiors'.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Desert = require(Shared:WaitForChild("Desert")) :: any
local DayNight = require(script.Parent.DayNight) :: any

local DesertClient = {}

local player = Players.LocalPlayer

-- The desert's sand while you're there (the farms' beaches keep theirs).
DesertClient.SAND = "#dcae74"
-- The warm grade: a gentle sun-baked tint, a touch more colour.
DesertClient.TINT = Color3.new(1, 0.965, 0.915)
DesertClient.SATURATION = 0.06
local EASE = TweenInfo.new(2.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)

local lookOn = false
local keptSand: Color3? = nil
local grade: ColorCorrectionEffect? = nil
local tween: Tween? = nil

local function setLook(on: boolean)
	if on == lookOn then
		return
	end
	lookOn = on
	local terrain = workspace.Terrain
	if on then
		keptSand = terrain:GetMaterialColor(Enum.Material.Sand)
		terrain:SetMaterialColor(Enum.Material.Sand, Color3.fromHex(DesertClient.SAND))
	elseif keptSand then
		terrain:SetMaterialColor(Enum.Material.Sand, keptSand)
		keptSand = nil
	end
	local g = grade
	if not g then
		local made = Instance.new("ColorCorrectionEffect")
		made.Name = "DesertWarmth"
		made.TintColor = Color3.new(1, 1, 1)
		made.Saturation = 0
		made.Parent = Lighting
		grade = made
		g = made
	end
	if tween then
		tween:Cancel()
	end
	local t = TweenService:Create(g :: ColorCorrectionEffect, EASE, {
		TintColor = if on then DesertClient.TINT else Color3.new(1, 1, 1),
		Saturation = if on then DesertClient.SATURATION else 0,
	})
	tween = t
	t:Play()
	DayNight.desert = on
	player:SetAttribute("InDesert", if on then true else nil)
end
DesertClient.setLook = setLook

function DesertClient.start()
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
			-- (Down in Sandglass City or the mine's deep level it's neither warm nor the desert's HUD.)
			setLook(Desert.near(p.X, p.Z, 0) and player:GetAttribute("ExploringSandglass") ~= true)
		end
	end)
end

return DesertClient
