-- Views for the Build Wall check: run in the CLIENT context after buildshow.luau (SERVER context).
--   _G.BuildCam.go(name)   name = "wall", "wallnear", "card1", "podium", "podiumnear", "meet",
--                          "road" (the wall from the road, where players first see it)
--                          Camera + Focus move (lamps only light near Focus); wait ~3 s, screenshot.
--   _G.BuildCam.list       the names in order
--   _G.BuildCam.done()     the camera back to the player
-- Use it at laptop size and again under the phone emulator (set the emulator BEFORE Play).
local RS = game:GetService("ReplicatedStorage")
local Sparkplug = require(RS:WaitForChild("Shared").Sparkplug)
local cam = workspace.CurrentCamera
local function w(x, y, z)
	local wx, wz = Sparkplug.toWorld(x, z)
	return Vector3.new(wx, Sparkplug.TOP + y, wz)
end
local function bay1(): Vector3
	local lot = workspace:FindFirstChild("MeetLot", true)
	for _, post in (if lot then lot:GetChildren() else {}) do
		if post:GetAttribute("Bay") == 1 then
			return post.Position
		end
	end
	error("no Car Meet bay 1")
end
local VIEWS = {
	{ "road", function() return w(10, 9, -150), w(63, 5, -58), 60 end },
	{ "wall", function() return w(60, 9, -104), w(63, 5, -52), 60 end },
	{ "wallnear", function() return w(70, 7, -84), w(81, 5, -58), 60 end },
	{ "card1", function() return w(81, 9, -78), w(81, 9, -58), 60 end },
	{ "podium", function() return w(-70, 7, -96), w(-78, 6, -56), 60 end },
	{ "podiumnear", function() return w(-78, 7, -82), w(-78, 6, -58), 60 end },
	{ "meet", function()
		local p = bay1()
		return p + Vector3.new(-30, 14, -30), p + Vector3.new(0, 10, 0), 60
	end },
}
local BuildCam = { list = {} }
for _, v in VIEWS do
	table.insert(BuildCam.list, v[1])
end
function BuildCam.go(name: string)
	for _, v in VIEWS do
		if v[1] == name then
			local from, at, fov = v[2]()
			cam.CameraType = Enum.CameraType.Scriptable
			cam.FieldOfView = fov
			cam.CFrame = CFrame.lookAt(from, at)
			cam.Focus = CFrame.new(at)
			return
		end
	end
	error("no view " .. name)
end
function BuildCam.done()
	cam.CameraType = Enum.CameraType.Custom
end
_G.BuildCam = BuildCam
print("[buildshow-cam] views: " .. table.concat(BuildCam.list, ", "))
