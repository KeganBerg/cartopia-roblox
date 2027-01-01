--!strict
-- The Bottled Ember lamp at home (shared/HomeFurniture "bottled-ember", won with the first Gold in the
-- Lava Run): its coal glows brighter as Mount Ember's next eruption nears, and flickers while it blows.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Eruption = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Eruption")) :: any

local EmberLamp = {}

local DIM, BRIGHT = Color3.fromHex("#c23a10"), Color3.fromHex("#ffb63a")

-- How bright, 0 to 1, at `unix`.
function EmberLamp.glow(unix: number): number
	local st = Eruption.state(unix)
	if st.phase == "on" then
		return 0.88 + 0.12 * math.sin(unix * 3.1) * math.sin(unix * 1.3)
	end
	-- (Through the week a slow climb; at the weekend up again before each one.)
	local near = 1 - math.clamp(-st.t / 1200, 0, 1)
	return math.clamp(math.max(0.7 * Eruption.level(unix), 0.45 * near + 0.4), 0.12, 0.9) * (0.96 + 0.04 * math.sin(unix * 1.1))
end

function EmberLamp.on(core: BasePart)
	task.spawn(function()
		while core.Parent do
			local k = EmberLamp.glow(workspace:GetServerTimeNow())
			core.Color = DIM:Lerp(BRIGHT, k)
			local l = core:FindFirstChildOfClass("PointLight")
			if l then
				l.Brightness = 0.35 + 1.5 * k
				l.Range = 9 + 8 * k
			end
			task.wait(if k > 0.8 then 0.1 else 1)
		end
	end)
end

return EmberLamp
