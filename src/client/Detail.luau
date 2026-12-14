--!strict
-- How much detail this device should get: one answer for every module that draws less on phones
-- and on low graphics settings (the city's people, traffic, props, shop insides, windows and
-- street detail), so they all agree on what a phone is.
--
--   Detail.phone()  a phone-sized screen (shortest side under 700 px), or touch with no keyboard
--   Detail.low()    a phone, or Settings > Graphics set by hand to 4 bars or fewer
--
-- In Studio only, workspace attribute DetailTest = "phone" | "low" | "high" forces the answer,
-- so the phone caps can be measured on a PC (tools/perf/citymeasure.luau).

local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Detail = {}

local okStudio, inStudio = pcall(function()
	return RunService:IsStudio()
end)
local studio = okStudio and inStudio == true

local function forced(): string?
	if not studio then
		return nil
	end
	local v = workspace:GetAttribute("DetailTest")
	return if v == "phone" or v == "low" or v == "high" then v else nil
end

function Detail.phone(): boolean
	local f = forced()
	if f then
		return f == "phone"
	end
	local cam = workspace.CurrentCamera
	local v = if cam then cam.ViewportSize else Vector2.new(1280, 800)
	-- (A viewport of 1 x 1 is a camera that hasn't been laid out yet, not a tiny screen.)
	if math.min(v.X, v.Y) > 2 and math.min(v.X, v.Y) < 700 then
		return true
	end
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

function Detail.low(): boolean
	local f = forced()
	if f then
		return f ~= "high"
	end
	if Detail.phone() then
		return true
	end
	local ok, level = pcall(function()
		return UserSettings():GetService("UserGameSettings").SavedQualityLevel
	end)
	return ok and level ~= Enum.SavedQualitySetting.Automatic and level.Value <= 4
end

return Detail
