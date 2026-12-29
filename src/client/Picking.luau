--!strict
-- Is the plot picker (Popups/Claim) or the loading screen still on screen? True from joining until the new town has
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

-- Since everyone's plot is picked for them as they join (server/AutoPlot), there's no picker to
-- wait for: what these pop-ups wait for now is the loading screen lifting (ReplicatedFirst/Loading
-- sets CoverLifted), so a new player's first welcome opens over their town, not under the cover.
-- (At most COVER_WAIT seconds from the client's start, in case the loading screen never says.)
local COVER_WAIT = 90
local startedAt = os.clock()
local function covered(): boolean
	return me:GetAttribute("CoverLifted") ~= true and os.clock() - startedAt < COVER_WAIT
end

-- No town on the screen yet: what the HUD waits for.
function Picking.townless(): boolean
	return me:GetAttribute("NeedsPlot") == true or me:GetAttribute("PickingPlot") == true or covered()
end

-- What pop-ups wait for: that, and the admins' phone speed check (server/Admin/SpeedTour), which
-- times the game with the HUD on and nothing over it.
function Picking.active(): boolean
	return Picking.townless() or me:GetAttribute("SpeedTour") == true
end

-- Calls fn whenever active() may have changed.
function Picking.changed(fn: () -> ())
	me:GetAttributeChangedSignal("NeedsPlot"):Connect(fn)
	me:GetAttributeChangedSignal("PickingPlot"):Connect(fn)
	me:GetAttributeChangedSignal("CoverLifted"):Connect(fn)
	me:GetAttributeChangedSignal("SpeedTour"):Connect(fn)
	task.delay(COVER_WAIT, fn)
end

return Picking
