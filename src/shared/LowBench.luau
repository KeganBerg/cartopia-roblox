--!strict
-- The park bench, set down lower. The web's bench stands as tall as a person, its seat at their waist, so
-- the townspeople's feet hung in the air as they sat on it. Its legs go down into the ground by LOW; the
-- bench itself keeps its size and place, and so does the bin beside it.
--
-- Not in the Sky Climb, where one's a step to stand on: client/SkyRun puts it back up.

local LowBench = {}

LowBench.NAME = "bench@1"
LowBench.LOW = 1.95 -- studs
local BIN = 5.5 -- the bin stands this far along from the bench's middle, or further

-- Whether the piece whose middle is `x` along is the bench's (or the bin's).
function LowBench.moves(x: number): boolean
	return math.abs(x) < BIN
end

-- Moves the bench of `model` by `up` studs, its bin staying where it is. For a model as
-- shared/Models/Builder makes it: not yet moved, turned or scaled.
function LowBench.set(model: Model, up: number)
	for _, d in model:GetChildren() do
		if d:IsA("BasePart") and LowBench.moves(d.CFrame.Position.X) then
			d.CFrame += Vector3.new(0, up, 0)
		end
	end
end

return LowBench
