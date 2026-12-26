--!strict
-- How long a new server's first players wait for its 3D shapes (shared/Models/Builder.loadMeshes).
-- Plain Luau, so tests/shapeswait can run it.

local ShapesWait = {}

ShapesWait.SHARE = 0.9 -- of the shapes in...
ShapesWait.QUIET = 3 -- ...and none landing for this many seconds: the rest are slow
ShapesWait.MOST = 15 -- seconds they're waited for at all

-- Whether players needn't wait any longer: they're all in, nearly all are and the rest are slow
-- (one slow file held a new server's first players for up to 45 s), or it has taken too long.
function ShapesWait.enough(done: number, total: number, waited: number, quiet: number): boolean
	return done >= total or waited >= ShapesWait.MOST or (done >= total * ShapesWait.SHARE and quiet >= ShapesWait.QUIET)
end

return ShapesWait
