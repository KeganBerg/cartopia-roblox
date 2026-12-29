--!strict
-- How much detail this device should get: one answer for every module that draws less on phones
-- and on low graphics settings (the city's people, traffic, props, shop insides, windows and
-- street detail), so they all agree on what a phone is.
--
--   Detail.phone()  a phone-sized screen (shortest side under 700 px), or touch with no keyboard
--   Detail.low()    a phone, Roblox's own graphics set by hand to 4 bars or fewer, or the game's
--                   Menu > Settings > Graphics on Saver
--
-- In Studio only, workspace attribute DetailTest = "phone" | "low" | "high" forces the answer,
-- so the phone caps can be measured on a PC (tools/perf/citymeasure.luau).

local Players = game:GetService("Players")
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

-- How tall the picture is, in pixels, for judging how big something is on screen (a phone's when a
-- Studio test asks for phone detail in a big window).
function Detail.height(): number
	local cam = workspace.CurrentCamera
	local h = if cam then cam.ViewportSize.Y else 800
	return if forced() == "phone" then math.min(h, 400) else h
end

-- A venue's scenery (big merged shapes) throws no shadows on a phone or at low settings: they were
-- ten times the shadow triangles of everything else on a strip (Studio, 2026-12-29).
function Detail.lightScenery(m: Instance)
	if not Detail.low() then
		return
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.CastShadow = false
		end
	end
end

function Detail.low(): boolean
	local f = forced()
	if f then
		return f ~= "high"
	end
	if Detail.phone() then
		return true
	end
	-- (client/Prefs keeps the pick in this attribute.)
	local me = Players.LocalPlayer
	if me and me:GetAttribute("Graphics") == "saver" then
		return true
	end
	local ok, level = pcall(function()
		return UserSettings():GetService("UserGameSettings").SavedQualityLevel
	end)
	return ok and level ~= Enum.SavedQualitySetting.Automatic and level.Value <= 4
end

-- How far something at `at` counts as from a viewer at `eye`, for choosing what to draw: the
-- distance along the ground, or half the height between them if that's more. Seen from a tower's
-- roof the street far below counts as only half its height off, so the city round the tower keeps
-- its trees, cars and stadium (a straight line from the roof would drop them all and leave bare
-- streets); and the same rule as client/Farmland's city blocks, so they all thin out together.
function Detail.distance(at: Vector3, eye: Vector3): number
	local dx, dz = at.X - eye.X, at.Z - eye.Z
	return math.max(math.sqrt(dx * dx + dz * dz), math.abs(at.Y - eye.Y) * 0.5)
end

return Detail
