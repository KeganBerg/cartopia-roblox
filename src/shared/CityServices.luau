--!strict
-- Meridian City's services: City Hall, the fire station, the police station, the hospital, the
-- post office and the bus depot, on the civic blocks by the city's square (shared/Metro.CIVIC,
-- which keeps towers off them). They're the town's own buildings at their top level (server/
-- CityServices builds them), drawn at the city's scale for the towns' models (SCALE): their doors
-- about 8 studs tall for a 5-stud player, a fire station's bays roomy for the city's fire engine.
-- Each two-tile one is its wide design (the towns' merged "2x1x1" block: more bays and windows,
-- not bigger ones), so it still fills its place on the block at the right size.
--
-- Plain arithmetic, so the tests and preview tools can use it:
--   CityServices.buildings()  { name, x, y, z, yaw, scale, w, d, front, ... } in world space: x/z
--                             the model's pivot, w/d its footprint along its own x/z once scaled,
--                             front how far its front (its own +z) is past the pivot

local env = (getfenv(1) :: any)
local function shared(name: string): any
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local Metro = shared("Metro")

local CityServices = {}

-- The towns' models in the city: their doors (6 to 7.4 studs in the models) about 8 tall, 1.6 times
-- a 5-stud player, the same as the suburbs' homes and shops (shared/MetroEdge.scaleOf). Up to
-- 2026-12-18 they were drawn at 2.5: 18-stud doors, a police car the size of a bus.
CityServices.SCALE = 1.25
CityServices.LEVEL = 10
-- The sidewalk's top over the street's (shared/Metro furniture's curb).
local CURB = 0.4
local HALF_PI = math.pi / 2

-- The way a building's front faces, as a turn in the city's frame: a town model's door faces its
-- own +z.
local FACE: { [string]: number } = { ["+v"] = 0, ["-u"] = -HALF_PI, ["-v"] = math.pi, ["+u"] = HALF_PI }

-- Each model's footprint in its own frame { x0, x1, z0, z1 } (server/Levels; +z its front).
-- tests/cityservices.luau checks these against the models.
local FOOT: { [string]: { number } } = {
	["cityhall@10"] = { -19.0, 19.5, -19.0, 19.0 },
	["hospital@10/1x1x2"] = { -32.54, 32.54, -39.0, 39.0 },
	["police@10/2x1x1"] = { -36.6, 36.6, -10.05, 14.09 },
	["firehouse@10/2x1x1"] = { -37.22, 37.22, -9.9, 10.0 },
	["postoffice@10/2x1x1"] = { -40.22, 38.4, -9.5, 9.5 },
	["busdepot@10/2x1x1"] = { -38.22, 38.22, -19.6, 21.3 },
}
CityServices.FOOT = FOOT

-- Each civic block's buildings: { id, model, du, dv (its front's middle off the block's), face }.
-- Blocks are STEP (380) square, their lots inside 163 of the middle: the fronts stand 13 back from
-- the sidewalk, room for a fire engine or ambulance to pull out (City Hall behind its own plaza).
local LAYOUT: { [string]: { { any } } } = {
	-- Across the highway from the square, first thing on the way in: City Hall, facing the square.
	["-380,1"] = { { "cityhall", "cityhall@10", 125, 0, "+u" } },
	-- Behind it: the hospital on the avenue, the police station beside it.
	["-380,2"] = { { "hospital", "hospital@10/1x1x2", 150, -55, "+u" }, { "police", "police@10/2x1x1", 150, 95, "+u" } },
	-- Behind that, on the same avenue: the fire station and the post office, the bus depot out back.
	-- (Behind the square is the Cartopia Raceway's arena, shared/Raceway.)
	["-380,3"] = {
		{ "firehouse", "firehouse@10/2x1x1", 150, -85, "+u" },
		{ "postoffice", "postoffice@10/2x1x1", 150, 85, "+u" },
		{ "busdepot", "busdepot@10/2x1x1", -150, 0, "-u" },
	},
}
CityServices.LAYOUT = LAYOUT

export type Building = {
	name: string,
	id: string,
	x: number,
	y: number,
	z: number,
	yaw: number,
	scale: number,
	w: number,
	d: number,
	front: number,
	u: number,
	v: number,
	face: string,
}

-- A face's direction in the city's frame (u, v).
local DIR: { [string]: { number } } = { ["+u"] = { 1, 0 }, ["-u"] = { -1, 0 }, ["+v"] = { 0, 1 }, ["-v"] = { 0, -1 } }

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
				local id, model, du, dv, face = e[1], e[2], e[3], e[4], e[5]
				local f, s = FOOT[model], CityServices.SCALE
				-- The pivot: back from the front's middle by the model's own front, and across by its
				-- footprint's own offset (the model's x turned with its face).
				local dir = DIR[face]
				local mid = (f[1] + f[2]) / 2 * s
				local u = bu + du - dir[1] * f[4] * s + dir[2] * mid
				local v = bv + dv - dir[2] * f[4] * s - dir[1] * mid
				local x, z = Metro.toWorld(u, v)
				table.insert(out, {
					name = model,
					id = id,
					x = x,
					y = Metro.Y + CURB,
					z = z,
					yaw = Metro.YAW + FACE[face],
					scale = s,
					w = (f[2] - f[1]) * s,
					d = (f[4] - f[3]) * s,
					front = f[4] * s,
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
