--!nocheck
-- The lighting's Studio check, on the player's screen (tools/studio/lightbuild.py puts it in a
-- throwaway build). Set on workspace, from the client or the server:
--   LightShot  "<place> <hour> <weather>", e.g. "raceway night clear" : goes there and looks. Places:
--              town (its own view from above) or any shared/Places id. Hours: noon, sunset, night, sunrise
--              Weathers: clear, snow, blizzard. It prints LIGHT ready when the view has settled.
--   LightOld   true : the light as it was before; false : the new one (a second to settle)
--   LightLift  exposure added on top, to try a brighter or darker night (0.15 is a small step)
--   LightTurn  degrees the camera turns to look round
-- LIGHTLOG prints every 3 s: the sun's real direction against the one asked for, and the frame rate.
if not game:GetService("RunService"):IsStudio() then
	return
end
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local player = game:GetService("Players").LocalPlayer
local Client = script.Parent:WaitForChild("Client")
local TownWeather = require(Client:WaitForChild("TownWeather"))
local clock = require(Shared:WaitForChild("Game"):WaitForChild("clock"))
local Places = require(Shared:WaitForChild("Places"))
local SunPath = require(Shared:WaitForChild("SunPath"))
local HOURS = { noon = 0, sunset = 0.25, night = 0.5, sunrise = 0.76 }

local view = nil
RunService:BindToRenderStep("LightCam", 5000, function()
	if view then
		local c = workspace.CurrentCamera
		local cf = CFrame.new(view.at) * CFrame.Angles(0, view.yaw + math.rad(workspace:GetAttribute("LightTurn") or 0), 0) * CFrame.Angles(view.pitch, 0, 0)
		c.CFrame = cf
		c.Focus = cf * CFrame.new(0, 0, -25) -- (lamps are drawn round the focus)
	end
end)
local shot = 0
workspace:GetAttributeChangedSignal("LightShot"):Connect(function()
	shot += 1
	local mine = shot
	local id, hour, sky = string.match(tostring(workspace:GetAttribute("LightShot")), "(%S+)%s+(%S+)%s+(%S+)")
	if not id or not HOURS[hour] then
		return warn("LIGHT? <place> <hour> <weather>")
	end
	workspace:SetAttribute("SeaPhase", HOURS[hour])
	TownWeather.pin(sky)
	if id == "town" then
		view = nil
	else
		local s = Places.spot(id)
		if not s then
			return warn("LIGHT no place " .. id)
		end
		local dir = Vector3.new(s.dx, 0, s.dz).Unit
		local at = Vector3.new(s.x, s.y, s.z)
		workspace:SetAttribute("SeaAt", nil)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root then
			root.Anchored = true
			root.CFrame = CFrame.lookAt(at + Vector3.new(0, 4, 0), at + Vector3.new(0, 4, 0) + dir)
		end
		pcall(player.RequestStreamAroundAsync, player, at)
		view = { at = at + Vector3.new(0, 10, 0) - dir * 22, yaw = math.atan2(-dir.X, -dir.Z), pitch = math.rad(-4) }
	end
	task.wait(9) -- (lamps take a while to warm up after a jump)
	if mine == shot then
		print("LIGHT ready", id, hour, sky, if workspace:GetAttribute("LightOld") then "OLD" else "NEW")
	end
end)
local frames, since = 0, os.clock()
RunService.RenderStepped:Connect(function()
	frames += 1
	local dt = os.clock() - since
	if dt < 3 then
		return
	end
	local phase = clock.dayPhase()
	local x, y, z = SunPath.towards(phase, clock.nightAmount(phase))
	local s = Lighting:GetSunDirection()
	print(string.format("LIGHTLOG phase %.2f sun %.2f,%.2f,%.2f (%.0f deg up) wanted %.2f,%.2f,%.2f latitude %.1f fps %.0f", phase, s.X, s.Y, s.Z, math.deg(math.asin(s.Y)), x, y, z, Lighting.GeographicLatitude, frames / dt))
	frames, since = 0, os.clock()
end)
print("LIGHT tour ready")
