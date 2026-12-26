--!strict
-- Starts listening for crew invites (client/CrewInvites) once the HUD is up.

return {
	start = function(ctx: any)
		require(script.Parent.Parent.CrewInvites).start(ctx)
	end,
}
