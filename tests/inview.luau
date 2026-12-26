--!nocheck
-- What's worth moving this frame (client/InView): nothing that reaches the screen may ever be
-- called out of view, or it would stand still in front of the player.
local file = "../src/client/InView"

-- Just enough of a Vector3 for it (plain Luau has none).
local V = {}
V.__index = V
local function v(x, y, z)
	return setmetatable({ X = x, Y = y, Z = z }, V)
end
V.__sub = function(a, b)
	return v(a.X - b.X, a.Y - b.Y, a.Z - b.Z)
end
function V:Dot(b)
	return self.X * b.X + self.Y * b.Y + self.Z * b.Z
end

return function(test)
	local InView = require(file)
	-- A camera at (10, 20, 30) turned `yaw` round and `pitch` down.
	local function camera(yaw, pitch)
		local cy, sy, cp, sp = math.cos(yaw), math.sin(yaw), math.cos(pitch), math.sin(pitch)
		return { Position = v(10, 20, 30), RightVector = v(cy, 0, sy), LookVector = v(sy * cp, -sp, -cy * cp), UpVector = v(sy * sp, cp, -cy * sp) }
	end
	local function at(cf, x, y, z)
		local r, u, l, p = cf.RightVector, cf.UpVector, cf.LookVector, cf.Position
		return v(p.X + r.X * x + u.X * y + l.X * z, p.Y + r.Y * x + u.Y * y + l.Y * z, p.Z + r.Z * x + u.Z * y + l.Z * z)
	end
	local W, H, FOV = 1600, 800, 60
	local ty = math.tan(math.rad(FOV) / 2)
	local tx = ty * W / H
	test("inview: anything with a point on the screen is in view, whichever way the camera's turned", function()
		local rng = 7
		local function rand()
			rng = (rng * 16807) % 2147483647
			return rng / 2147483647
		end
		for _ = 1, 4000 do
			local cf = camera(rand() * 6.28, rand() * 1.4 - 0.3)
			local see = InView.of(cf, FOV, { X = W, Y = H })
			-- A point on the screen, and a ball that has it somewhere on its edge.
			local z = 1 + rand() * 900
			local px, py = (rand() * 2 - 1) * tx * z, (rand() * 2 - 1) * ty * z
			local r = rand() * 60
			local a, b = rand() * 6.28, math.acos(rand() * 2 - 1)
			local c = at(cf, px + r * math.cos(a) * math.sin(b), py + r * math.sin(a) * math.sin(b), z + r * math.cos(b))
			assert(see(c, r + 1e-3), "a ball on the screen was called out of view")
		end
	end)
	test("inview: what's behind the camera or well off to the side is not", function()
		local cf = camera(0.7, 0.2)
		local see = InView.of(cf, FOV, { X = W, Y = H })
		assert(not see(at(cf, 0, 0, -50), 20))
		assert(not see(at(cf, 500, 0, 100), 45))
		assert(not see(at(cf, 0, -300, 100), 45))
		assert(see(at(cf, 0, 0, 100), 0))
	end)
end
