--!strict
-- The Cartopia Dragway's banner and races (client/Dragway), once the HUD is up.

return {
	start = function(ctx: any)
		require(script.Parent.Parent.Dragway).start(ctx)
	end,
}
