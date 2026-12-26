--!strict
-- How long a new server's first players wait for its 3D shapes (shared/Models/Builder.loadMeshes).
-- Plain Luau, so tests/shapeswait can run it.

local ShapesWait = {}

ShapesWait.SHARE = 0.9 -- of the shapes in...
ShapesWait.QUIET = 3 -- ...and none landing for this many seconds: the rest are slow
ShapesWait.HALF = 0.5 -- of them in is the least a town is drawn with...
ShapesWait.LONG = 15 -- ...after this many seconds (a town of nothing but stand-in boxes is worse
-- than a longer loading screen)...
ShapesWait.MOST = 30 -- ...until this many, when it's drawn with whatever there is

-- Whether players needn't wait any longer: they're all in, nearly all are and the rest are slow
-- (one slow file held a new server's first players for up to 45 s), or it has taken too long.
function ShapesWait.enough(done: number, total: number, waited: number, quiet: number): boolean
	return done >= total
		or waited >= ShapesWait.MOST
		or (waited >= ShapesWait.LONG and done >= total * ShapesWait.HALF)
		or (done >= total * ShapesWait.SHARE and quiet >= ShapesWait.QUIET)
end

return ShapesWait
