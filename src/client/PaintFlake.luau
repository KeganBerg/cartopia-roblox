--!strict
-- The flakes in gloss car paint on this device. Models/Paint (shared, also run by the server) names
-- a MaterialVariant for each depth of colour; MaterialService holds them (src/materials, pictures
-- from tools/paintflake, attribute Flakes). Phones and low graphics settings draw the same pictures
-- larger, so a small screen shows fewer, softer flakes instead of glitter noise: only StudsPerTile
-- changes, on this client only. Checked again when the screen turns or the graphics setting changes.
-- The pictures are fetched at the start, so a car never waits for them.

local ContentProvider = game:GetService("ContentProvider")
local MaterialService = game:GetService("MaterialService")

local Detail = require(script.Parent.Detail)

local PaintFlake = {}

-- How much larger a phone draws the pictures.
PaintFlake.PHONE = 1.6

local function variants(): { MaterialVariant }
	local list = {}
	for _, v in MaterialService:GetChildren() do
		if v:IsA("MaterialVariant") and v:GetAttribute("Flakes") == true and v:GetAttribute("Ready") == true then
			table.insert(list, v)
		end
	end
	return list
end

function PaintFlake.refresh()
	local scale = if Detail.low() then PaintFlake.PHONE else 1
	for _, v in variants() do
		local own = v:GetAttribute("Studs")
		if type(own) ~= "number" then
			own = v.StudsPerTile
			v:SetAttribute("Studs", own)
		end
		local want = (own :: number) * scale
		if math.abs(v.StudsPerTile - want) > 0.001 then
			v.StudsPerTile = want
		end
	end
end

local function fetch(v: Instance)
	task.spawn(function()
		pcall(ContentProvider.PreloadAsync, ContentProvider, { v })
	end)
end

function PaintFlake.start()
	PaintFlake.refresh()
	for _, v in variants() do
		fetch(v)
	end
	-- (The variants can reach this client after this runs.)
	MaterialService.ChildAdded:Connect(function(v)
		task.defer(PaintFlake.refresh)
		if v:GetAttribute("Flakes") == true and v:GetAttribute("Ready") == true then
			fetch(v)
		end
	end)
	local cam = workspace.CurrentCamera
	if cam then
		cam:GetPropertyChangedSignal("ViewportSize"):Connect(PaintFlake.refresh)
	end
	pcall(function()
		local settings = UserSettings():GetService("UserGameSettings")
		settings:GetPropertyChangedSignal("SavedQualityLevel"):Connect(PaintFlake.refresh)
	end)
end

return PaintFlake
