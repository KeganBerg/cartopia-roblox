--!strict
-- Is the town out of sight altogether? The Lucky Roll's 3D places (client/RollWorld) take the game's
-- camera far over the map behind a picture that fills the screen. Until it comes back nothing down
-- there can be seen, so what only draws the town (its traffic, people and signals) waits.

local Away = { on = false }

-- A per-frame step that waits while the town is out of sight.
function Away.gate<T...>(step: (T...) -> ()): (T...) -> ()
	return function(...: T...)
		if not Away.on then
			step(...)
		end
	end
end

return Away
