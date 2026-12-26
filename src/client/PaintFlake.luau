--!strict
-- Phones and low graphics settings get the softer flakes in gloss car paint. Paint.apply (shared,
-- also run by the server) always names the MaterialVariant "CarPaint"; MaterialService holds two
-- (src/materials, pictures from tools/paintflake): "CarPaint" (fine, bright flakes) and
-- "CarPaintLite" (fewer, flatter ones, which read as a soft shimmer on a small screen instead of
-- glitter noise). On such a device this swaps their names on this client only, so every coated
-- car here draws the lite flakes with nothing else changing. Checked again when the screen turns
-- or the graphics setting changes.

local MaterialService = game:GetService("MaterialService")

local Detail = require(script.Parent.Detail)

local PaintFlake = {}

local FULL, LITE = "CarPaint", "CarPaintLite"

-- The two variants, found by their Role attribute (their names move).
local function variants(): (MaterialVariant?, MaterialVariant?)
	local full, lite
	for _, v in MaterialService:GetChildren() do
		if v:IsA("MaterialVariant") then
			local role = v:GetAttribute("Role")
			if role == "full" then
				full = v
			elseif role == "lite" then
				lite = v
			end
		end
	end
	return full, lite
end

-- Which set this device should draw under the name "CarPaint".
function PaintFlake.wantLite(): boolean
	return Detail.low()
end

local lastLite: boolean? = nil
function PaintFlake.refresh()
	local full, lite = variants()
	if not full or not lite or full:GetAttribute("Ready") ~= true or lite:GetAttribute("Ready") ~= true then
		return
	end
	local want = PaintFlake.wantLite()
	if want == lastLite then
		return
	end
	lastLite = want
	if want then
		full.Name = LITE
		lite.Name = FULL
	else
		full.Name = FULL
		lite.Name = LITE
	end
end

function PaintFlake.start()
	PaintFlake.refresh()
	-- (The variants can reach this client after this runs.)
	MaterialService.ChildAdded:Connect(function()
		task.defer(PaintFlake.refresh)
	end)
	local cam = workspace.CurrentCamera
	if cam then
		cam:GetPropertyChangedSignal("ViewportSize"):Connect(PaintFlake.refresh)
	end
	-- (Settings > Graphics: Saver counts as low.)
	local me = game:GetService("Players").LocalPlayer
	if me then
		me:GetAttributeChangedSignal("Graphics"):Connect(PaintFlake.refresh)
	end
	pcall(function()
		local settings = UserSettings():GetService("UserGameSettings")
		settings:GetPropertyChangedSignal("SavedQualityLevel"):Connect(PaintFlake.refresh)
	end)
end

return PaintFlake
