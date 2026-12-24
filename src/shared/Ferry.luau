--!strict
-- The Sunbird car ferry between Meridian's Seaport and Port Sol on Mango Key (shared/Island): where
-- you buy a ticket at each end (the Seaport terminal's window, shared/Harbour; Port Sol's booth on
-- the pier's T-head, shared/IslandTown), where you come off at each end, in your car, and the way
-- the Sunbird sails in and out of Port Sol for the ride's pictures (client/Island).
--
-- The ride (free, no ticket to pay for): press E at a ticket window (F in your car, from the street
-- or the pier), the screen fades, the server puts you in your car on the island (server/Island),
-- and the Sunbird sails in to Port Sol (Ferry.RIDE seconds, SKIP to land at once); you drive off the
-- pier's end. Back the same way from Port Sol's booth: the Sunbird sails out and you come off on the
-- street by the Seaport terminal.
--
-- Plain arithmetic, so the server, the client and the tests share it.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Metro = shared("Metro")
local Harbour = shared("Harbour")
local Island = shared("Island")
local Town = shared("IslandTown")

local Ferry = {}

Ferry.NAME = "Sunbird"
Ferry.RIDE = 22 -- seconds the Sunbird takes to sail in to Port Sol (the ride out)
Ferry.LEAVE = 14 -- seconds of it sailing away from Port Sol (the ride home)
Ferry.REACH = 60 -- studs from a ticket window the server still sells you a ride (a car on the street)
Ferry.FOOT = 12 -- the ticket window's E prompt reaches this far (on foot)
Ferry.CAR = 40 -- the F prompt in your car reaches this far (the ferry sets you down ~31 from it)
Ferry.HOLD_DOWN = 120 -- while the ship sails in, you wait this far under Port Sol (out of sight)
Ferry.COOLDOWN = 4 -- seconds between rides

-- Meridian's harbour block: a point in its frame (shared/Harbour u, v) in the world, on the quays'
-- top (Metro.Y is the street's top; the block's frame sits SINK under it).
local function harbourWorld(u: number, v: number): (number, number, number)
	local hu, hv = Metro.harbourBlock()
	local x, z = Metro.toWorld(hu + u, hv + v)
	return x, Metro.Y - 0.6 + Harbour.G, z
end
Ferry.harbourWorld = harbourWorld

-- The Seaport terminal's ticket window: where its prompt stands (x, y, z: the hatch's sill).
export type Point = { x: number, y: number, z: number }
function Ferry.meridianTicket(): Point
	local T = Harbour.TICKETS
	local x, y, z = harbourWorld(T.u + 0.6, T.v)
	return { x = x, y = y + 3.6, z = z }
end

-- Where you come off the ferry in Meridian: in your car on the street by the terminal, in the
-- lane nearest it, heading along the street (+v: the right-hand lane is the one nearer the block).
function Ferry.meridianArrive(): { x: number, y: number, z: number, dx: number, dz: number }
	local A = Harbour.ARRIVE
	local hu, hv = Metro.harbourBlock()
	local x, z = Metro.toWorld(hu + A.u, hv + A.v)
	local x2, z2 = Metro.toWorld(hu + A.u, hv + A.v + 10)
	return { x = x, y = Metro.Y, z = z, dx = (x2 - x) / 10, dz = (z2 - z) / 10 }
end

-- Port Sol's ticket booth window (the E prompt) and the T-head's middle by the gangway (the F prompt).
function Ferry.portTicket(): Point
	local x, z = Town.pierWorld(Town.TICKET.u, Town.TICKET.v)
	return { x = x, y = Town.FLOOR + 3.6, z = z }
end
function Ferry.portGangway(): Point
	local x, z = Town.pierWorld(Town.GANGWAY.u, Town.GANGWAY.v)
	return { x = x, y = Town.FLOOR + 3.6, z = z }
end

-- Where you come off at Port Sol: in your car on the pier, facing the town.
function Ferry.islandArrive(): { x: number, y: number, z: number, dx: number, dz: number }
	return Town.arrival()
end

-- Where you wait, out of sight, while the Sunbird sails in: under the pier's landward end.
function Ferry.hold(): Point
	local a = Town.arrival()
	return { x = a.x, y = Island.WATER - Ferry.HOLD_DOWN, z = a.z }
end

-- Is (x, z) close enough to a ticket window for a ride from it? "sail": the Seaport's; "home":
-- Port Sol's (its booth or the T-head).
function Ferry.near(op: string, x: number, z: number): boolean
	local function within(p: Point): boolean
		return (p.x - x) ^ 2 + (p.z - z) ^ 2 <= Ferry.REACH * Ferry.REACH
	end
	if op == "sail" then
		return within(Ferry.meridianTicket())
	elseif op == "home" then
		return within(Ferry.portTicket()) or within(Ferry.portGangway())
	end
	return false
end

-- ---- The Sunbird's way in and out of Port Sol (the ride's pictures) -------------------------------

-- A cubic Bezier through four (x, z) points: the point at t and its direction.
local function bezier(p: { { number } }, t: number): (number, number, number, number)
	local u = 1 - t
	local a, b, c, d = u * u * u, 3 * u * u * t, 3 * u * t * t, t * t * t
	local x = a * p[1][1] + b * p[2][1] + c * p[3][1] + d * p[4][1]
	local z = a * p[1][2] + b * p[2][2] + c * p[3][2] + d * p[4][2]
	local da, db, dc, dd = -3 * u * u, 3 * u * u - 6 * u * t, 6 * u * t - 3 * t * t, 3 * t * t
	local dx = da * p[1][1] + db * p[2][1] + dc * p[3][1] + dd * p[4][1]
	local dz = da * p[1][2] + db * p[2][2] + dc * p[3][2] + dd * p[4][2]
	return x, z, dx, dz
end

-- The way in: from far out at sea (OUT studs off the berth, ALONG back along the coast) round
-- into the berth, the last stretch straight along the T-head's front, so it comes in alongside it.
-- The way out is the same curve the other way on.
local OUT, ALONG = 900, 520
local function course(): { { number } }
	local b = Town.berth()
	local hx, hz = math.sin(b.yaw), math.cos(b.yaw) -- the ship's heading at the berth
	local ox, oz = math.sin(b.outYaw), math.cos(b.outYaw) -- out to sea
	return {
		{ b.x + ox * OUT - hx * ALONG, b.z + oz * OUT - hz * ALONG },
		{ b.x + ox * OUT * 0.55 - hx * ALONG * 0.6, b.z + oz * OUT * 0.55 - hz * ALONG * 0.6 },
		{ b.x - hx * 380, b.z - hz * 380 },
		{ b.x, b.z },
	}
end
local function wayOut(): { { number } }
	local b = Town.berth()
	local hx, hz = math.sin(b.yaw), math.cos(b.yaw)
	local ox, oz = math.sin(b.outYaw), math.cos(b.outYaw)
	return {
		{ b.x, b.z },
		{ b.x + hx * 380, b.z + hz * 380 },
		{ b.x + ox * OUT * 0.55 + hx * ALONG * 0.6, b.z + oz * OUT * 0.55 + hz * ALONG * 0.6 },
		{ b.x + ox * OUT + hx * ALONG, b.z + oz * OUT + hz * ALONG },
	}
end

-- Where the Sunbird is f (0..1) of the way through its ride in ("in": slowing into the berth) or
-- out ("out": pulling away and speeding up): { x, z, yaw } for its frame (its +z the bow). It comes
-- in along the T-head's front PUSH studs out and eases in sideways onto the berth as it slows (and
-- pushes off sideways the same way as it leaves), so its long hull never swings across the T-head.
local PUSH = 24
local function smoothstep(e0: number, e1: number, x: number): number
	local t = math.clamp((x - e0) / (e1 - e0), 0, 1)
	return t * t * (3 - 2 * t)
end
function Ferry.shipAt(dir: string, f: number): { x: number, z: number, yaw: number }
	f = math.clamp(f, 0, 1)
	local b = Town.berth()
	local ox, oz = math.sin(b.outYaw), math.cos(b.outYaw)
	local pts, t, off
	if dir == "in" then
		pts, t = course(), 1 - (1 - f) * (1 - f)
		off = PUSH * (1 - smoothstep(0.55, 1, f))
	else
		pts, t = wayOut(), f * f
		off = PUSH * smoothstep(0, 0.45, f)
	end
	local x, z, dx, dz = bezier(pts, t)
	local yaw
	if dx * dx + dz * dz < 1e-6 then
		yaw = b.yaw
	else
		yaw = math.atan2(dx, dz)
	end
	return { x = x + ox * off, z = z + oz * off, yaw = yaw }
end

return Ferry
