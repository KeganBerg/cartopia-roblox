--!strict
-- Starts listening for squads (client/Squads) and crew showdowns (client/Showdown) once the HUD is up, and
-- looks after the war screen in your own crew's workshop (shared/CrewRow.SCREEN): up to it and press, and
-- the crew's WAR page opens with this week's race on it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

return {
	start = function(ctx: any)
		require(script.Parent.Parent.Squads).start(ctx)
		require(script.Parent.Parent.Showdown).start(ctx)
		local Row = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CrewRow")) :: any
		local CrewRow = require(script.Parent.Parent.CrewRow) :: any
		local part: Part? = nil
		local unit: any = nil
		task.spawn(function()
			while true do
				task.wait(1)
				local hq = CrewRow.mine()
				local want = if hq and (hq.look.level or 0) >= 2 then hq.u else nil
				if want == unit then
					continue
				end
				unit = want
				if part then
					part:Destroy()
					part = nil
				end
				if want then
					local S = Row.SCREEN
					local at = Row.spot(want, S.x, S.z - 3, Row.G + 5)
					local p = Instance.new("Part")
					p.Name = "CrewWarScreen"
					p.Size = Vector3.new(2, 1, 2)
					p.Transparency = 1
					p.Anchored = true
					p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
					p.CFrame = CFrame.new(at.x, at.y, at.z)
					local prompt = Instance.new("ProximityPrompt")
					prompt.Name = "War"
					prompt.ActionText = "Race for your crew"
					prompt.ObjectText = "War screen"
					prompt.MaxActivationDistance = 11
					prompt.RequiresLineOfSight = false
					prompt.Parent = p
					p.Parent = workspace
					prompt.Triggered:Connect(function()
						ctx.open("friends", "crewwar")
					end)
					part = p
				end
			end
		end)
	end,
}
