-- workspace attribute StormCam: "<studs from the funnel> <height> <look height>" holds the camera there; "" lets go.
local R = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Storms"))
local Land = require(game:GetService("ReplicatedStorage").Shared.Landscape)
game:GetService("RunService"):BindToRenderStep("StormCam", Enum.RenderPriority.Last.Value + 5, function()
	local w = string.split(workspace:GetAttribute("StormCam") or "", " ")
	if #w < 3 then return end
	local st = R.at(workspace:GetServerTimeNow() + (workspace:GetAttribute("StormShift") or 0))
	local x, z = st.x - st.storm.dx * tonumber(w[1]), st.z - st.storm.dz * tonumber(w[1])
	local g = Land.sample(x, z).h
	workspace.CurrentCamera.CFrame = CFrame.lookAt(Vector3.new(x, g + tonumber(w[2]), z), Vector3.new(st.x, g + tonumber(w[3]), st.z))
end)
