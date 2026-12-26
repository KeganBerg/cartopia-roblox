--!strict
-- Whether the camera could see something this frame, for the modules that move people and cars
-- about: what nobody can see isn't moved, and what's only a few pixels tall is moved as often as
-- the eye could tell, so the picture stays the same and the frame is shorter. It never changes
-- what's drawn or how detailed it is.
--
--   local see = InView.now()            -- once a frame
--   if see(position, radius) then ...   -- a ball of that radius touches the screen
--   InView.every(distance, speed)       -- seconds between moves nobody could tell from every frame
--
-- RULE for anything skipped while out of view: check where it was last drawn as well as where it
-- is now (it's still standing at the first until it's moved again), and allow for its shadow, which
-- falls into view before it does (SHADOW).

local InView = {}

-- Studs a person's or car's shadow can reach past it (a low sun), and a little for the camera
-- turning within the frame.
InView.SHADOW = 45

-- Always in view: no camera yet.
local function always(_p: Vector3, _r: number): boolean
	return true
end

function InView.of(cf: CFrame, fov: number, size: Vector2): (p: Vector3, r: number) -> boolean
	local at, right, up, look = cf.Position, cf.RightVector, cf.UpVector, cf.LookVector
	local ty = math.tan(math.rad(fov) / 2)
	local tx = ty * size.X / math.max(size.Y, 1)
	-- (How much further out a ball's edge reaches across a slanted side of the view.)
	local sx, sy = math.sqrt(1 + tx * tx), math.sqrt(1 + ty * ty)
	return function(p: Vector3, r: number): boolean
		local d = p - at
		local ahead = d:Dot(look)
		if ahead < -r then
			return false
		end
		return math.abs(d:Dot(right)) <= ahead * tx + r * sx and math.abs(d:Dot(up)) <= ahead * ty + r * sy
	end
end

function InView.now(): (p: Vector3, r: number) -> boolean
	local cam = workspace.CurrentCamera
	if not cam or cam.ViewportSize.Y < 2 then
		return always
	end
	return InView.of(cam.CFrame, cam.FieldOfView, cam.ViewportSize)
end

-- The furthest anything moves on screen between two moves, in pixels: too little to see.
local STEP = 0.7
local SLOWEST = 1 / 12

-- Seconds between moves for something `distance` studs off whose quickest part goes `speed` studs a
-- second: as long as it moves under STEP pixels in between. 0 (every frame) for anything near.
function InView.every(distance: number, speed: number): number
	local cam = workspace.CurrentCamera
	if not cam or cam.ViewportSize.Y < 2 then
		return 0
	end
	local perStud = cam.ViewportSize.Y / (2 * math.max(distance, 1) * math.tan(math.rad(cam.FieldOfView) / 2))
	local every = STEP / (perStud * speed)
	return if every < 1 / 60 then 0 else math.min(every, SLOWEST)
end

return InView
