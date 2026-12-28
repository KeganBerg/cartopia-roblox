--!strict
-- Guide.goalDot(tracker): after the tutorial, for a new town's first levels, a small red dot on the
-- corner of the HUD's goal tracker while there's a next goal they haven't looked at.
-- (The tutorial's own cue is the bounce of whatever to tap: client/TapCue. The gold arrow and light
-- that stood over the town for it went on 2026-12-28, Kegan: "overlapping, looks busy".)

local Ui = require(script.Parent.Ui)

local Guide = {}

-- ── The HUD's goal tracker ─────────────────────────────────────────────────────────────────────

-- Shown for a new town's first levels; gone for good (this session) after this many goals looked at.
Guide.GOAL_LEVELS = 4
Guide.GOAL_LOOKS = 3
local DOT = 12

-- A small red dot on the goal tracker's top-right corner: there's a new next goal to look at. It
-- goes when Goals opens and is back with the next goal. (Kegan, 2026-12-26: "just a red dot",
-- instead of the NEXT GOAL tag and the gold ring.)
-- show(s, goal): the store's state and the words the tracker shows now. seen(): Goals was opened.
function Guide.goalDot(tracker: GuiObject): { show: (s: any, goal: string?) -> (), seen: () -> () }
	local dot = Ui.badge(tracker, nil, nil, "GoalDot")
	dot.Size = UDim2.fromOffset(DOT, DOT)
	-- (Its middle on the pill's rounded edge: the face rides 3px over the tracker's own frame.)
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Position = UDim2.new(1, -4, 0, -1)
	local now: string? = nil
	local looked: { [string]: boolean } = {}
	local looks = 0
	return {
		show = function(s: any, goal: string?)
			now = goal
			dot.Visible = goal ~= nil
				and not looked[goal]
				and looks < Guide.GOAL_LOOKS
				and (s.tutorial or 99) >= 99
				and (s.level or 1) <= Guide.GOAL_LEVELS
		end,
		seen = function()
			if dot.Visible then
				looks += 1
			end
			if now then
				looked[now] = true
			end
			dot.Visible = false
		end,
	}
end

return Guide
