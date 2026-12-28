--!strict
-- Paint on the ground that looks painted on. Two flat surfaces a few hundredths of a stud apart
-- blend and flicker into each other from far off (a town from above, a road seen low from 300
-- studs), so road paint is built standing well proud of what it lies on: 0.2 to 0.5 studs. Up
-- close that's a raised plank with an edge to it (Kegan 2026-12-28: "Should be painted").
--
-- So a piece marked here is built at the height that's right from far off, and client/FlatPaint
-- sinks it toward the ground as the camera comes near, till only LOW of it stands proud.
--
--   FlatPaint.mark(part, proud, low?)  -- proud: how far its top stands over the surface it's
--     painted on; low: how far it should up close (LOW; more for paint lying on other paint).
--
-- Only for thin pieces nobody stands on or bumps into (CanCollide off), and once they're in place:
-- the client moves them from where they stood when they reached it.
local FlatPaint = {}

FlatPaint.TAG = "FlatPaint"
FlatPaint.LOW = 0.04
-- Sunk all the way within NEAR studs of the camera, not at all from FAR on.
FlatPaint.NEAR, FlatPaint.FAR = 100, 260
-- In this many steps between, so a piece moves a few times on the way, each under a pixel or so.
FlatPaint.STEPS = 8

function FlatPaint.mark(p: BasePart, proud: number, low: number?)
	local sink = proud - (low or FlatPaint.LOW)
	if sink > 0.005 then
		p:SetAttribute("Sink", sink)
		p:AddTag(FlatPaint.TAG)
	end
end

-- How much of its sink a piece `d` studs from the camera has: 1 near, 0 far, in steps.
function FlatPaint.share(d: number): number
	local t = math.clamp((FlatPaint.FAR - d) / (FlatPaint.FAR - FlatPaint.NEAR), 0, 1)
	return math.ceil(t * FlatPaint.STEPS) / FlatPaint.STEPS
end

return FlatPaint
