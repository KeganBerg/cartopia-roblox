--!strict
-- Meridian City's services: City Hall, the fire station, the police station, the hospital, the
-- post office and the bus depot, on the civic blocks by the city's square (shared/Metro.CIVIC,
-- which keeps towers off them). They're the town's own buildings at their top level, made big
-- enough to stand among the city's towers (client/CityServices builds them near).
--
-- Plain arithmetic, so the tests and preview tools can use it:
--   CityServices.buildings()  { name, model, x, y, z, yaw, scale, w, d } in world space, w/d the
--                             footprint along the building's own x/z once scaled

local env = (getfenv(1) :: any)
local function shared(name: string): any
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local Metro = shared("Metro")

local CityServices = {}

CityServices.SCALE = 2.5 -- town buildings (20 studs a tile) made city sized
CityServices.LEVEL = 10
CityServices.TILE = 20
-- The sidewalk's top over the street's (shared/Metro furniture's curb).
local CURB = 0.4
local HALF_PI = math.pi / 2

-- The way a building's front faces, as a turn in the city's frame: a town model's door faces its
-- own +z.
local FACE: { [string]: number } = { ["+v"] = 0, ["-u"] = -HALF_PI, ["-v"] = math.pi, ["+u"] = HALF_PI }

-- Each civic block's buildings: { id, w tiles, d tiles, du, dv (its middle off the block's), face }.
-- Blocks are STEP (380) square, their lots inside 163 of the middle.
local LAYOUT: { [string]: { { any } } } = {
	-- Across the highway from the square, first thing on the way in: City Hall, facing the square.
	["-380,1"] = { { "cityhall", 2, 2, 20, 0, "+u" } },
	-- Behind it: the hospital on the avenue, the police station beside it.
	["-380,2"] = { { "hospital", 2, 2, 50, -55, "+u" }, { "police", 2, 1, 80, 95, "+u" } },
	-- Behind that, on the same avenue: the fire station and the post office, the bus depot out back.
	-- (Behind the square is the Cartopia Raceway's arena, shared/Raceway.)
	["-380,3"] = { { "firehouse", 2, 1, 80, -85, "+u" }, { "postoffice", 2, 1, 80, 85, "+u" }, { "busdepot", 2, 2, -60, 0, "-u" } },
}
CityServices.LAYOUT = LAYOUT

export type Building = { name: string, id: string, x: number, y: number, z: number, yaw: number, scale: number, w: number, d: number, u: number, v: number, face: string }

function CityServices.buildings(): { Building }
	local out: { Building } = {}
	local U, V = Metro.U_LINES, Metro.V_LINES
	for i = 1, #U - 1 do
		for j = 1, #V - 1 do
			local list = LAYOUT[`{U[i]},{j}`]
			if not list then
				continue
			end
			local bu, bv = (U[i] + U[i + 1]) / 2, (V[j] + V[j + 1]) / 2
			for _, e in list do
				local id, w, d, du, dv, face = e[1], e[2], e[3], e[4], e[5], e[6]
				local u, v = bu + du, bv + dv
				local x, z = Metro.toWorld(u, v)
				table.insert(out, {
					name = `{id}@{CityServices.LEVEL}`,
					id = id,
					x = x,
					y = Metro.Y + CURB,
					z = z,
					yaw = Metro.YAW + FACE[face],
					scale = CityServices.SCALE,
					w = w * CityServices.TILE * CityServices.SCALE,
					d = d * CityServices.TILE * CityServices.SCALE,
					u = u,
					v = v,
					face = face,
				})
			end
		end
	end
	return out
end

return CityServices
