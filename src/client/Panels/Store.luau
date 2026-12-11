--!strict
-- The Robux Store (client/Bank) on its Featured tab: what the HUD's STORE button opens.
local Bank = require(script.Parent.Parent.Bank)

return {
	id = "store",
	open = function(ctx: any, arg: any?): Instance
		return Bank.open(ctx, if type(arg) == "string" then arg else "featured")
	end,
}
