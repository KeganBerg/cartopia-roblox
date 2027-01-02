--!strict
-- Starts listening for squads (client/Squads) and crew showdowns (client/Showdown) once the HUD is up.

return {
	start = function(ctx: any)
		require(script.Parent.Parent.Squads).start(ctx)
		require(script.Parent.Parent.Showdown).start(ctx)
	end,
}
