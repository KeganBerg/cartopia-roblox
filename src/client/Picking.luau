--!strict
-- Is the plot picker (Popups/Claim) still on screen? True from joining until the new town has
-- reached this device and the picker has gone: the server clears NeedsPlot the moment a plot is
-- claimed, but the picker stays up for up to ARRIVE seconds while the town streams in ("Building
-- your town… 99%"). Pop-ups that open by themselves (Daily Spin, Daily Rewards, the welcome
-- cards, mail) and the HUD wait for this, not for NeedsPlot alone: on 2026-12-21 the Daily Spin's
-- dark tyre shop opened over the still-building picker 1.5 s after the claim.

local Players = game:GetService("Players")

local Picking = {}

local me = Players.LocalPlayer

-- Set by Popups/Claim while its screens are shown or a claim is still arriving.
function Picking.set(on: boolean)
	me:SetAttribute("PickingPlot", if on then true else nil)
end

function Picking.active(): boolean
	return me:GetAttribute("NeedsPlot") == true or me:GetAttribute("PickingPlot") == true
end

-- Calls fn whenever active() may have changed.
function Picking.changed(fn: () -> ())
	me:GetAttributeChangedSignal("NeedsPlot"):Connect(fn)
	me:GetAttributeChangedSignal("PickingPlot"):Connect(fn)
end

return Picking
