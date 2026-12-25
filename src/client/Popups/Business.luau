--!strict
-- Run your own business (client/Business): starts the carts, hoops, queues and the shift panel
-- once the HUD is up, and opens the BUSINESSES menu (client/Panels/Business) from a FOR LEASE hoop.

local Business = require(script.Parent.Parent.Business) :: any

local Popup = {}

function Popup.start(ctx: any)
	Business.start(ctx, {
		menu = function(kind: string?)
			ctx.open("business", { kind = kind })
		end,
	})
end

return Popup
