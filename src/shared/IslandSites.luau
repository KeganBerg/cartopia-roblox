--!strict
-- Mango Key's places off the Coast Road (step 2c of the island plan). This part: the airstrip inland
-- of the north coast (shared/Island.AIRSTRIP: a mown grass runway, its hangar and apron, the control
-- hut, windsock, runway markings and edge lights, a bush plane on the apron) and the seaplane jetty
-- on the beach opposite with the seaplane moored at it. As spots for client/Farmland { x, y, z, yaw,
-- make }: each spot's yaw lines its frame up with the road (x along the road, z inland), pieces
-- carry their real heights (spots sit at y = SINK). Plain arithmetic, so the tests and the preview
-- tools can use it.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Island = shared("Island")
local Kit = shared("IslandKit")

local Sites = {}

type Piece = { [string]: any }
type Out = { Piece }

local SINK = 0.6
local HALF_PI = math.pi / 2
local hash = Kit.hash
local box, post, span, rod = Kit.box, Kit.post, Kit.span, Kit.rod

local WHITE = "#f4f4f0"
local ORANGE = "#f07a2a"
local TEAL = "#1f8a9a"
local WOOD = "#8a6a48"
local WOOD_DARK = "#5a4330"
local STEEL = "#b8bec4"
local DARK = "#2b2f33"
local COCONUT_SHELL = "#5a3f22"

-- A site's local frame: its origin at road frame point (u0, v0), x along the road, z across it;
-- `inland` is +1 when z points inland (away from the sea), -1 when it points out to sea.
export type Site = { F: any, u0: number, v0: number, x: number, z: number, yaw: number, inland: number }
local function site(F: any, u0: number, v0: number): Site
	local x, z = Island.frameWorld(F, u0, v0)
	local yaw = math.atan2(-F.tz, F.tx)
	-- (The spot's z axis, (sin yaw, cos yaw) = (-tz, tx): toward the sea or away from it.)
	local towardSea = -F.tz * F.nx + F.tx * F.nz
	return { F = F, u0 = u0, v0 = v0, x = x, z = z, yaw = yaw, inland = if towardSea > 0 then -1 else 1 }
end
-- The ground's height at site-local (x, z).
local function groundAt(S: Site, x: number, z: number): number
	local wx, wz = Island.frameWorld(S.F, S.u0 + x, S.v0 - z * S.inland)
	return Island.sample(wx, wz).h
end
Sites.site, Sites.groundAt = site, groundAt

-- ---- Aircraft ------------------------------------------------------------------------------------

-- A high-wing bush plane (or, floats = true, the seaplane) with its nose toward +x from (x, y, z):
-- y the bottom of its wheels (or floats). White with a coloured stripe, a two-blade propeller, glass
-- cabin, struts, tail fin and its name along the side.
local FAR = { PlaneBody = true, PlaneRear = true, PlaneTail = true, PlaneWing = true, PlaneFin = true, PlaneFloat = true }
local function plane(out: Out, x: number, y: number, z: number, stripe: string, name: string, floats: boolean)
	local L: Out = {}
	local base = if floats then y + 3.2 else y + 2.6 -- the fuselage's underside
	local cy = base + 1.7
	-- Fuselage: cabin, a narrower rear, a thin tail cone; the engine cowl, spinner and propeller.
	box(L, "PlaneBody", "Block", 0, cy, 0, 8, 3.4, 3.2, WHITE, "SmoothPlastic")
	box(L, "PlaneRear", "Block", -6, cy + 0.2, 0, 4, 2.8, 2.4, WHITE, "SmoothPlastic")
	box(L, "PlaneTail", "Block", -9.6, cy + 0.5, 0, 3.4, 1.8, 1.4, WHITE, "SmoothPlastic")
	box(L, "PlaneStripe", "Block", -1.5, cy - 0.5, 0, 14, 0.5, 3.3, stripe, "SmoothPlastic")
	box(L, "PlaneStripe", "Block", -9, cy + 0.1, 0, 4, 0.35, 1.5, stripe, "SmoothPlastic")
	box(L, "PlaneCowl", "Cylinder", 5, cy, 0, 2.2, 3.0, 3.0, "#d8dcdf", "Metal")
	box(L, "PlaneSpinner", "Ball", 6.3, cy, 0, 1.1, 1.1, 1.1, stripe, "SmoothPlastic")
	box(L, "PlaneProp", "Block", 6.6, cy, 0, 0.25, 6.2, 0.55, DARK, "Metal")
	box(L, "PlaneExhaust", "Cylinder", 4.6, cy - 1.4, 1.2, 1.2, 0.3, 0.3, DARK, "Metal")
	-- Glass: the windscreen sloping back from the cowl, side windows, a door outline.
	box(L, "PlaneScreen", "Wedge", 4.5, cy + 1.55, 0, 2.95, 0.8, 1.0, "#3b5f78", "Glass", { ry = -HALF_PI, t = 0.25 })
	for _, sd in { -1, 1 } do
		box(L, "PlaneWindow", "Block", 1.4, cy + 0.9, sd * 1.66, 2.4, 1.2, 0.06, "#3b5f78", "Glass", { t = 0.25 })
		box(L, "PlaneWindow", "Block", -1.4, cy + 0.6, sd * 1.62, 2.2, 1.1, 0.06, "#3b5f78", "Glass", { t = 0.25 })
		box(L, "PlaneDoor", "Block", 1.4, cy - 0.2, sd * 1.63, 2.8, 2.8, 0.05, "#d0d4d6", "SmoothPlastic")
	end
	-- The name along both sides of the rear (painted on).
	for _, sd in { -1, 1 } do
		box(L, "PlaneName", "Block", -5.6, cy + 0.4, sd * 1.25, 3.6, 1, 0.05, "#000000", "SmoothPlastic", {
			t = 1,
			text = name,
			font = "LuckiestGuy",
			tc = stripe,
			ts = "#ffffff",
			tw = 3,
			noFrame = true,
			ry = if sd > 0 then math.pi else 0,
		})
	end
	-- Wing on top of the cabin, its tips coloured, struts down to the fuselage's foot.
	local wy = cy + 1.9
	box(L, "PlaneWing", "Block", 0.6, wy, 0, 3.6, 0.45, 24, WHITE, "SmoothPlastic", { solid = true })
	for _, sd in { -1, 1 } do
		box(L, "PlaneWingTip", "Block", 0.6, wy, sd * 12.6, 3.6, 0.45, 1.2, stripe, "SmoothPlastic")
		rod(L, "PlaneStrut", { 1.2, base + 0.3, sd * 1.5 }, { 1.0, wy - 0.25, sd * 7.5 }, 0.3, "#9aa0a6", "Metal")
		rod(L, "PlaneStrut", { -0.2, base + 0.3, sd * 1.5 }, { -0.2, wy - 0.25, sd * 7.5 }, 0.3, "#9aa0a6", "Metal")
	end
	-- Tail: fin and rudder, tailplane.
	box(L, "PlaneFin", "Wedge", -10.4, cy + 2.7, 0, 0.3, 3.4, 3.2, WHITE, "SmoothPlastic", { ry = -HALF_PI })
	box(L, "PlaneRudder", "Block", -11.9, cy + 2.4, 0, 0.6, 2.8, 0.32, stripe, "SmoothPlastic")
	box(L, "PlaneTailplane", "Block", -10.6, cy + 0.6, 0, 2.2, 0.25, 8, WHITE, "SmoothPlastic")
	if floats then
		-- Two long floats with upturned noses, each on a pair of struts.
		for _, sd in { -1, 1 } do
			box(L, "PlaneFloat", "Block", -0.5, y + 0.6, sd * 3.2, 12, 1.2, 1.4, "#e0e3e6", "SmoothPlastic", { solid = true })
			box(L, "PlaneFloatNose", "Wedge", 6.4, y + 0.6, sd * 3.2, 1.4, 1.2, 1.6, "#e0e3e6", "SmoothPlastic", { ry = HALF_PI })
			box(L, "PlaneFloatStripe", "Block", -0.5, y + 1.25, sd * 3.2, 12, 0.12, 1.42, stripe, "SmoothPlastic")
			for _, fx in { 2.2, -2.2 } do
				rod(L, "PlaneFloatStrut", { fx, y + 1.2, sd * 3.2 }, { fx, base + 0.2, sd * 1.3 }, 0.28, "#9aa0a6", "Metal")
			end
		end
	else
		-- Main wheels on sprung legs, a tail wheel.
		for _, sd in { -1, 1 } do
			rod(L, "PlaneLeg", { 1.6, base + 0.2, sd * 1.2 }, { 1.6, y + 1.1, sd * 3.0 }, 0.35, "#9aa0a6", "Metal")
			box(L, "PlaneWheel", "Cylinder", 1.6, y + 1.1, sd * 3.2, 0.7, 2.2, 2.2, DARK, "Fabric", { ry = HALF_PI, solid = true })
			box(L, "PlaneHub", "Cylinder", 1.6, y + 1.1, sd * 3.58, 0.08, 0.8, 0.8, "#d8dcdf", "Metal", { ry = HALF_PI })
		end
		rod(L, "PlaneLeg", { -10.6, cy - 0.4, 0 }, { -11, y + 0.45, 0 }, 0.2, "#9aa0a6", "Metal")
		box(L, "PlaneTailWheel", "Cylinder", -11, y + 0.45, 0, 0.3, 0.9, 0.9, DARK, "Fabric", { ry = HALF_PI })
	end
	for _, p in L do
		p.u += x
		p.v += z
		p.lod = p.lod or (if FAR[p.n] then "both" else "near")
		table.insert(out, p)
	end
end
Sites.plane = plane

-- ---- The airstrip --------------------------------------------------------------------------------

local A = Island.AIRSTRIP

-- The spot's frame: the runway's middle. (x along the runway, z = inland * (how far inland).)
local function stripSite(): Site
	return site(Island.AIRSTRIP_FRAME, 0, A.v)
end

local function airstripPieces(): Out
	local S = stripSite()
	local inl = S.inland
	local out: Out = {}
	local y = A.y
	local function Z(inward: number): number
		return inward * inl
	end
	-- Markings: piano-key bars at each threshold, dashes down the middle, all white paint on the turf.
	for _, e in { -1, 1 } do
		for k = 0, 7 do
			local z = (k - 3.5) * 4
			box(out, "RunwayBar", "Block", e * (A.len / 2 - 9), y + 0.06, z, 12, 0.12, 2.4, WHITE, "SmoothPlastic", { lod = "near" })
		end
		box(out, "RunwayEnd", "Block", e * (A.len / 2 - 2.2), y + 0.06, 0, 1.6, 0.12, A.wide - 2, WHITE, "SmoothPlastic", { lod = "near" })
	end
	-- Edge markers down both sides: white cones with orange tops, a little lamp on each (lit at night).
	for k = -6, 6 do
		for _, sd in { -1, 1 } do
			local x, z = k * 29, sd * (A.wide / 2 + 1.5)
			box(out, "EdgeMarker", "Cylinder", x, y + 0.45, z, 0.9, 1.1, 1.1, WHITE, "SmoothPlastic", { lod = "near", rz = HALF_PI })
			box(out, "EdgeMarkerTop", "Cylinder", x, y + 1.05, z, 0.3, 0.8, 0.8, ORANGE, "SmoothPlastic", { lod = "near", rz = HALF_PI })
			box(out, "EdgeLamp", "Ball", x, y + 1.4, z, 0.45, 0.45, 0.45, "#fff2c4", "SmoothPlastic", { lod = "fine", lamp = "#ffd88a" })
		end
	end
	-- The windsock by the runway's far side: a striped pole, its swivel, the sock blowing out in
	-- five tapering bands, orange and white, drooping a little.
	do
		local x, z = A.len / 2 - 40, Z(-(A.wide / 2 + 10))
		local g = groundAt(S, x, z)
		box(out, "SockBase", "Cylinder", x, g + 0.2, z, 0.6, 2.4, 2.4, "#c9c4b8", "Concrete", { lod = "near", rz = HALF_PI })
		for i = 0, 3 do
			post(out, "SockPole", x, g + 0.4 + i * 2.4, z, 2.4, 0.4, if i % 2 == 0 then "#d23c2c" else WHITE, "Metal", { lod = "near" })
		end
		local top = g + 10.2
		box(out, "SockSwivel", "Ball", x, top, z, 0.7, 0.7, 0.7, DARK, "Metal", { lod = "near" })
		rod(out, "SockRing", { x, top, z }, { x + 0.9, top - 0.1, z }, 0.15, DARK, "Metal", { lod = "near" })
		for b = 0, 4 do
			local x0 = x + 1.0 + b * 1.25
			local dia = 1.6 - b * 0.22
			box(out, "Sock", "Cylinder", x0 + 0.62, top - 0.15 - b * 0.12, z + b * 0.08, 1.25, dia, dia, if b % 2 == 0 then ORANGE else WHITE, "Fabric", { lod = "near", rz = -0.1 })
		end
	end
	-- The hangar on its apron: a round-roofed tin shed, its big doors slid open toward the runway.
	local P = A.apron
	local hx = P.u -- (the frame's u is the spot's x)
	local front = (A.v - P.v) - P.d / 2 + 10 -- (how far inland of the runway's middle its doors stand)
	local R, DEEP = 20, 30
	local hz0 = Z(front) -- the doors' line
	local hzc = Z(front + DEEP / 2)
	box(out, "HangarFloor", "Block", hx, y + 0.2, hzc, 2 * R + 2, 0.4, DEEP + 2, "#a9a59c", "Concrete", { lod = "near" })
	local N = 12
	for i = 0, N - 1 do
		local a = (i + 0.5) / N * math.pi
		local chord = 2 * R * math.sin(math.pi / (2 * N)) + 0.15
		box(out, "HangarRoof", "Block", hx + math.cos(a) * R, y + 0.4 + math.sin(a) * R, hzc, chord, 0.6, DEEP, STEEL, "CorrugatedPlate", { lod = "both", rz = a + HALF_PI, solid = true })
		-- Ribs over the roof at its ends.
		for _, e in { -1, 1 } do
			box(out, "HangarRib", "Block", hx + math.cos(a) * (R + 0.48), y + 0.4 + math.sin(a) * (R + 0.48), hzc + e * (DEEP / 2 - 0.4), chord, 0.3, 0.8, "#8f969c", "Metal", { lod = "near", rz = a + HALF_PI })
		end
	end
	-- The back wall (strips under the arch) and the front round the door opening.
	local DOOR_W, DOOR_H = 26, 15
	for i = 0, 9 do
		local x0 = -R + (i + 0.5) * (2 * R / 10)
		local tall = math.sqrt(math.max(0, R * R - math.max(0, math.abs(x0) - R / 10) ^ 2)) + 0.2
		box(out, "HangarBack", "Block", hx + x0, y + 0.4 + tall / 2, hzc + Z(DEEP / 2 - 0.3), 2 * R / 10 + 0.05, tall, 0.4, "#c9ccd0", "CorrugatedPlate", { lod = "near" })
		if math.abs(x0) > DOOR_W / 2 then
			box(out, "HangarFront", "Block", hx + x0, y + 0.4 + tall / 2, hz0 + Z(0.3), 2 * R / 10 + 0.05, tall, 0.4, "#c9ccd0", "CorrugatedPlate", { lod = "near" })
		elseif tall > DOOR_H + 0.6 then
			box(out, "HangarFront", "Block", hx + x0, y + 0.4 + DOOR_H + (tall - DOOR_H) / 2, hz0 + Z(0.3), 2 * R / 10 + 0.05, tall - DOOR_H, 0.4, "#c9ccd0", "CorrugatedPlate", { lod = "near" })
		end
	end
	box(out, "HangarDoorTrack", "Block", hx, y + 0.4 + DOOR_H + 0.4, hz0 - Z(0.3), 2 * R - 4, 0.5, 0.4, DARK, "Metal", { lod = "near" })
	for _, sd in { -1, 1 } do
		-- The doors, slid aside in front of the walls.
		box(out, "HangarDoor", "Block", hx + sd * (DOOR_W / 2 + 3.2), y + 0.4 + DOOR_H / 2, hz0 - Z(0.6), 6.4, DOOR_H, 0.35, TEAL, "CorrugatedPlate", { lod = "near" })
		box(out, "HangarDoorStripe", "Block", hx + sd * (DOOR_W / 2 + 3.2), y + 0.4 + 3, hz0 - Z(0.82), 6.42, 0.6, 0.1, WHITE, "SmoothPlastic", { lod = "fine" })
		box(out, "HangarWindow", "Block", hx + sd * (R - 0.25), y + 6, hzc, 0.1, 2.4, 6, "#3b5f78", "Glass", { lod = "near", t = 0.2 })
	end
	-- Its name over the doors.
	box(out, "HangarSign", "Block", hx, y + 0.4 + DOOR_H + 2.6, hz0 - Z(0.45), 18, 2.8, 0.3, "#1f4f6b", "Wood", {
		lod = "both",
		text = "MANGO KEY AIR",
		font = "LuckiestGuy",
		tc = "#ffd54f",
		ts = "none",
		ry = if inl > 0 then 0 else math.pi,
	})
	-- Inside: the workbench along a wall, fuel drums, a tool chest, a spare propeller on the wall.
	box(out, "Workbench", "Block", hx - R + 5, y + 2.0, hzc + Z(6), 3, 0.3, 10, WOOD, "WoodPlanks", { lod = "near" })
	for _, e in { -4.4, 4.4 } do
		box(out, "WorkbenchLeg", "Block", hx - R + 5, y + 1.2, hzc + Z(6 + e), 2.6, 1.6, 0.3, WOOD_DARK, "Wood", { lod = "fine" })
	end
	box(out, "ToolChest", "Block", hx - R + 5, y + 2.85, hzc + Z(8), 1.6, 1.4, 2.4, "#c62828", "Metal", { lod = "fine" })
	for k = 0, 2 do
		box(out, "FuelDrum", "Cylinder", hx + R - 4 - (k % 2) * 2.4, y + 2.1, hzc + Z(4 + k * 2.2), 3.4, 2.2, 2.2, if k == 1 then "#2e7d32" else "#c62828", "Metal", { lod = "near", rz = HALF_PI })
		box(out, "FuelDrumBand", "Cylinder", hx + R - 4 - (k % 2) * 2.4, y + 2.1, hzc + Z(4 + k * 2.2), 0.2, 2.3, 2.3, DARK, "Metal", { lod = "fine", rz = HALF_PI })
	end
	box(out, "SpareProp", "Block", hx, y + 9, hzc + Z(DEEP / 2 - 0.9), 6.4, 0.6, 0.3, "#6b4a2a", "Wood", { lod = "fine", rz = 0.3 })
	-- The bush plane out on the apron in front, nose toward the runway's east end.
	plane(out, hx + 2, y, hz0 - Z(14), ORANGE, "SUNNY", false)
	-- The control hut beside the apron: a timber hut, a glass cab on top up an outside ladder, a radio
	-- mast with a red lamp, a bench and crates by its door.
	do
		local cx, cz = hx + R + 10, hz0 + Z(4)
		local g = y
		box(out, "TowerHut", "Block", cx, g + 4.2, cz, 9, 8, 9, "#e9dcc0", "WoodPlanks", { lod = "both", solid = true })
		box(out, "TowerTrim", "Block", cx, g + 0.6, cz, 9.3, 1.2, 9.3, TEAL, "WoodPlanks", { lod = "near" })
		box(out, "TowerDoor", "Block", cx, g + 3.6, cz - Z(4.62), 2.6, 5.6, 0.2, TEAL, "Wood", { lod = "near" })
		box(out, "TowerFloor", "Block", cx, g + 8.4, cz, 10.4, 0.5, 10.4, WOOD_DARK, "WoodPlanks", { lod = "near" })
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				box(out, "TowerCabPost", "Block", cx + sx * 3.6, g + 11.1, cz + sz * 3.6, 0.4, 4.9, 0.4, WHITE, "Wood", { lod = "near" })
			end
			box(out, "TowerGlass", "Block", cx + sx * 3.6, g + 11.3, cz, 0.12, 3.4, 6.8, "#4a7a94", "Glass", { lod = "near", t = 0.25 })
			box(out, "TowerGlass", "Block", cx, g + 11.3, cz + sx * 3.6, 6.8, 3.4, 0.12, "#4a7a94", "Glass", { lod = "near", t = 0.25 })
		end
		box(out, "TowerCabWall", "Block", cx, g + 9.3, cz, 7.6, 1.3, 7.6, "#e9dcc0", "WoodPlanks", { lod = "near" })
		box(out, "TowerRoof", "Block", cx, g + 13.8, cz, 9.6, 0.6, 9.6, TEAL, "Metal", { lod = "both" })
		box(out, "TowerRoofCap", "Block", cx, g + 14.3, cz, 4, 0.4, 4, TEAL, "Metal", { lod = "near" })
		post(out, "RadioMast", cx + 2.5, g + 14.1, cz + 2.5, 8, 0.25, "#c8ccd0", "Metal", { lod = "near" })
		box(out, "MastLamp", "Ball", cx + 2.5, g + 22.3, cz + 2.5, 0.6, 0.6, 0.6, "#ff4a3a", "Neon", { lod = "near", lamp = "#ff3a2a" })
		box(out, "Ladder", "Truss", cx + 4.9, g + 4.4, cz + 2, 1.6, 8.4, 1.6, WHITE, "Metal", { lod = "near" })
		Kit.bench(out, cx - 2.5, g, cz - Z(6.5), if inl > 0 then math.pi else 0)
		Kit.crates(out, cx + 3, g, cz - Z(6), 3, 41)
		box(out, "TowerSign", "Block", cx, g + 7, cz - Z(4.7), 6.4, 1.4, 0.2, "#1f4f6b", "Wood", { lod = "near", text = "TOWER", font = "LuckiestGuy", tc = "#ffffff", ts = "none", ry = if inl > 0 then 0 else math.pi })
	end
	-- The airfield's sign where the lane leaves the Coast Road.
	do
		local x, z = A.lane - 16, Z(A.v + 36)
		local g = groundAt(S, x, z)
		for _, e in { -4.7, 4.7 } do
			post(out, "FieldSignPost", x + e, g - 0.5, z, 7, 0.6, WOOD_DARK, "Wood", { lod = "near" })
		end
		box(out, "FieldSign", "Block", x, g + 5, z, 8.4, 2.6, 0.35, "#1f4f6b", "Wood", { lod = "both", text = "AIRFIELD", font = "LuckiestGuy", tc = "#ffffff", ts = "none", ry = if inl > 0 then 0 else math.pi })
		box(out, "FieldSignPlane", "Block", x, g + 7, z, 3.2, 1.4, 0.3, ORANGE, "Wood", { lod = "near", text = "✈", font = "LuckiestGuy", tc = "#ffffff", ts = "none", ry = if inl > 0 then 0 else math.pi })
	end
	return out
end

-- ---- The seaplane jetty --------------------------------------------------------------------------

Sites.JETTY = { u = 70, v0 = 95, v1 = 215, wide = 5, y = Island.WATER + 2.2 }

local function jettyPieces(): Out
	local J = Sites.JETTY
	local S = site(Island.AIRSTRIP_FRAME, J.u, J.v0)
	local inl = S.inland
	local out: Out = {}
	local len = J.v1 - J.v0
	local function Z(seaward: number): number
		return -seaward * inl
	end
	-- The walk out over the sand and water: planks on posts.
	local y = J.y
	local start = groundAt(S, 0, 0)
	for k = 0, math.floor(len / 2) - 1 do
		local s = k * 2 + 1
		local top = math.max(y, start + 0.2 - s * 0.02)
		box(out, "JettyPlank", "Block", 0, top - 0.15, Z(s), J.wide, 0.3, 2.0, if k % 3 == 0 then "#9a7a56" else "#a8875f", "WoodPlanks", { lod = if k % 2 == 0 then "both" else "near", solid = true })
	end
	for k = 0, math.floor(len / 8) do
		local s = k * 8
		local g = groundAt(S, 0, Z(s))
		for _, sd in { -1, 1 } do
			local x = sd * (J.wide / 2 + 0.2)
			local bottom = math.min(g, Island.WATER) - 1.2
			post(out, "JettyPost", x, bottom, Z(s), y + 1.4 - bottom, 0.7, WOOD_DARK, "Wood", { lod = "near" })
			if k > 0 then
				rod(out, "JettyRope", { x, y + 1.1, Z(s - 8) }, { x, y + 1.1, Z(s) }, 0.18, "#c8a878", "Fabric", { lod = "fine" })
			end
		end
	end
	-- The landing at the end: wider, with bollards, a life ring and steps down to the floats.
	box(out, "JettyHead", "Block", 0, y - 0.15, Z(len + 4), 12, 0.3, 8, "#9a7a56", "WoodPlanks", { lod = "both", solid = true })
	for _, sx in { -1, 1 } do
		for _, sz in { 0, 8 } do
			post(out, "JettyPost", sx * 5.6, Island.WATER - 3, Z(len + sz), y + 1.4 - (Island.WATER - 3), 0.8, WOOD_DARK, "Wood", { lod = "near" })
		end
		box(out, "Bollard", "Cylinder", sx * 4.2, y + 0.45, Z(len + 6.5), 0.9, 0.8, 0.8, DARK, "Metal", { lod = "fine", rz = HALF_PI })
	end
	post(out, "RingPost", -5, y, Z(len + 1.5), 4, 0.3, WHITE, "Wood", { lod = "near" })
	for k = 0, 7 do
		local a = k / 8 * math.pi * 2
		box(out, "LifeRing", "Block", -5 + math.cos(a) * 0.8, y + 3 + math.sin(a) * 0.8, Z(len + 1.3), 0.5, 0.7, 0.35, if k % 2 == 0 then "#e53935" else WHITE, "SmoothPlastic", { lod = "fine", rz = a + HALF_PI })
	end
	-- The seaplane moored beside the landing, side-on, ropes to the bollards.
	local px = 19
	plane(out, px, Island.WATER - 0.2, Z(len + 4), TEAL, "SUNBIRD AIR", true)
	-- The ticket hut at the jetty's foot on the sand, its sign and a board of tour times.
	do
		local x, z = -7, Z(-2)
		local g = groundAt(S, x, z)
		box(out, "SeaHut", "Block", x, g + 3.4, z, 6, 6.8, 5, "#ffe3a3", "WoodPlanks", { lod = "both", solid = true })
		box(out, "SeaHutRoof", "Wedge", x, g + 7.6, z, 6.8, 1.6, 5.8, TEAL, "Metal", { lod = "near", ry = HALF_PI })
		box(out, "SeaHutHatch", "Block", x, g + 3.6, z + Z(-2.55), 3.4, 2.2, 0.1, "#3b2a1e", "SmoothPlastic", { lod = "near" })
		box(out, "SeaHutAwning", "Block", x, g + 5.2, z + Z(-3.2), 4.4, 0.25, 1.8, ORANGE, "Fabric", { lod = "near", rx = -0.25 * inl })
		box(out, "SeaHutCounter", "Block", x, g + 2.4, z + Z(-2.9), 3.8, 0.25, 0.8, WOOD, "WoodPlanks", { lod = "near" })
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				box(out, "SeaHutCorner", "Block", x + sx * 3.05, g + 3.4, z + sz * 2.55, 0.35, 6.8, 0.35, WHITE, "Wood", { lod = "near" })
			end
			box(out, "SeaHutWindow", "Block", x + sx * 3.03, g + 4, z, 0.1, 1.8, 2.2, "#3b5f78", "Glass", { lod = "near", t = 0.2 })
		end
		box(out, "SeaHutBase", "Block", x, g + 0.3, z, 6.4, 0.6, 5.4, WOOD_DARK, "WoodPlanks", { lod = "near" })
		post(out, "SeaFlagPole", x + 4.2, g, z + Z(-2.6), 11, 0.25, WHITE, "Metal", { lod = "near" })
		box(out, "SeaFlag", "Block", x + 5.4, g + 10, z + Z(-2.6), 2.2, 1.3, 0.08, TEAL, "Fabric", { lod = "near" })
		box(out, "SeaFlagStripe", "Block", x + 5.4, g + 10, z + Z(-2.6), 2.2, 0.35, 0.1, ORANGE, "Fabric", { lod = "fine" })
		box(out, "SeaHutSign", "Block", x, g + 6.2, z + Z(-2.65), 5.2, 1.3, 0.2, "#1f4f6b", "Wood", { lod = "near", text = "SEAPLANE", font = "LuckiestGuy", tc = "#ffffff", ts = "none", ry = if inl > 0 then math.pi else 0 })
	end
	return out
end

-- ---- The coconut plantation --------------------------------------------------------------------

local PL = Island.PLANTATION
local function plantSite(u0: number, v0: number): Site
	return site(Island.PLANTATION_FRAME, u0, v0)
end

-- A pickup truck with its nose toward +x from (x, y, z) (y the ground): a two-door cab, a load bed
-- heaped with coconuts, chunky tyres, chrome bumpers, lamps, mirrors.
local function pickup(out: Out, x: number, y: number, z: number, paint: string)
	local L: Out = {}
	local by = y + 2.0 -- the chassis' underside
	-- Chassis rails and the wheels at each corner.
	box(L, "TruckChassis", "Block", 0, by + 0.3, 0, 15, 0.6, 4.4, DARK, "Metal")
	for _, ax in { 4.6, -4.2 } do
		for _, sd in { -1, 1 } do
			box(L, "TruckTyre", "Cylinder", ax, y + 1.35, sd * 2.75, 1.1, 2.7, 2.7, "#1f1f1f", "Fabric", { ry = HALF_PI, solid = true })
			box(L, "TruckRim", "Cylinder", ax, y + 1.35, sd * 3.32, 0.08, 1.5, 1.5, "#d7d9db", "Metal", { ry = HALF_PI })
			box(L, "TruckArch", "Block", ax, by + 1.5, sd * 2.75, 3.6, 0.35, 1.3, DARK, "SmoothPlastic")
		end
	end
	-- Bonnet and grille, the cab with its glass, the bed's floor and sides.
	box(L, "TruckBonnet", "Block", 5.3, by + 1.65, 0, 4.4, 1.9, 5.2, paint, "SmoothPlastic", { solid = true })
	box(L, "TruckGrille", "Block", 7.55, by + 1.55, 0, 0.12, 1.2, 3.6, "#2b2b2b", "Metal")
	box(L, "TruckBumper", "Block", 7.75, by + 0.65, 0, 0.5, 0.6, 5.4, "#d7d9db", "Metal")
	for _, sd in { -1, 1 } do
		box(L, "TruckLamp", "Block", 7.6, by + 1.85, sd * 2.05, 0.12, 0.6, 0.9, "#fff6d0", "Neon")
		box(L, "TruckTail", "Block", -7.55, by + 2.2, sd * 2.45, 0.12, 0.8, 0.35, "#d0312d", "Neon")
		box(L, "TruckMirror", "Block", 2.9, by + 3.3, sd * 2.9, 0.5, 0.5, 0.6, DARK, "SmoothPlastic")
		box(L, "TruckDoorLine", "Block", 1.6, by + 2.0, sd * 2.61, 0.08, 2.4, 0.04, DARK, "SmoothPlastic")
		box(L, "TruckHandle", "Block", 0.9, by + 2.5, sd * 2.63, 0.5, 0.15, 0.06, "#d7d9db", "Metal")
		box(L, "TruckSideGlass", "Block", 1.1, by + 3.7, sd * 2.56, 2.6, 1.3, 0.06, "#3b5f78", "Glass", { t = 0.25 })
		box(L, "TruckBedSide", "Block", -4.6, by + 2.0, sd * 2.45, 6, 1.9, 0.3, paint, "SmoothPlastic")
	end
	box(L, "TruckCab", "Block", 1.1, by + 2.4, 0, 4.4, 3.2, 5.2, paint, "SmoothPlastic", { solid = true })
	box(L, "TruckCabRoof", "Block", 0.9, by + 4.55, 0, 3.6, 1.1, 5.0, paint, "SmoothPlastic")
	box(L, "TruckScreen", "Block", 2.75, by + 4.5, 0, 0.1, 1.0, 4.4, "#3b5f78", "Glass", { t = 0.25 })
	box(L, "TruckBedFloor", "Block", -4.6, by + 0.75, 0, 6, 0.3, 4.6, "#4a4a4a", "Metal")
	box(L, "TruckTailgate", "Block", -7.5, by + 2.0, 0, 0.3, 1.9, 4.6, paint, "SmoothPlastic")
	-- The load: coconuts heaped in the bed, higher in the middle.
	local n = 0
	for i = 0, 4 do
		for j = 0, 3 do
			local h1 = 1.6 + (if i > 0 and i < 4 and j > 0 and j < 3 then 1.0 else 0)
			for k = 0, (if h1 > 2 then 1 else 0) do
				n += 1
				local jit = (hash(n, 71) - 0.5) * 0.3
				box(L, "TruckCoconut", "Ball", -6.9 + i * 1.15 + jit, by + h1 + k * 0.9, -1.65 + j * 1.1 + jit, 1.15, 1.15, 1.15, if n % 4 == 0 then "#6b4a28" else COCONUT_SHELL, "SmoothPlastic", { lod = if k == 0 then "near" else "fine" })
			end
		end
	end
	for _, p in L do
		p.u += x
		p.y = p.y
		p.v += z
		p.lod = p.lod or (if p.n == "TruckCab" or p.n == "TruckBonnet" or p.n == "TruckBedSide" then "both" else "near")
		table.insert(out, p)
	end
end
Sites.pickup = pickup

-- The farmhouse with its front toward -z at (x, g, z): a timber house up on short piles, a veranda
-- across the front with rails, steps and a hammock, a tin roof, shuttered windows, a rain tank.
local function farmhouse(out: Out, x: number, g: number, z: number, face: number)
	local W, D, FL = 18, 13, 2.4 -- its width, depth and floor height
	local L: Out = {}
	for _, px in { -W / 2 + 0.6, 0, W / 2 - 0.6 } do
		for _, pz in { -D / 2 + 0.6, D / 2 - 0.6, -D / 2 - 4.4 } do
			post(L, "HousePile", px, -1, pz, FL + 1, 0.8, WOOD_DARK, "Wood")
		end
	end
	box(L, "HouseFloor", "Block", 0, FL + 0.2, -2, W + 0.4, 0.4, D + 4.4, "#9a7a56", "WoodPlanks", { solid = true })
	box(L, "HouseWalls", "Block", 0, FL + 4.4, 0, W, 8, D, "#f3e3c2", "WoodPlanks", { solid = true, lod = "both" })
	box(L, "HouseSkirt", "Block", 0, FL + 0.9, 0, W + 0.1, 1, D + 0.1, "#5f8f6e", "WoodPlanks")
	-- The roof: two tin slopes, its ridge along the house, overhanging the veranda.
	for _, sd in { -1, 1 } do
		box(L, "HouseRoofSlope", "Block", 0, FL + 10.1, sd * 4.5 - 1, W + 2, 0.4, 11.4, "#b74a35", "CorrugatedPlate", { rx = sd * 0.42, lod = "both" })
		box(L, "HouseGable", "Wedge", sd * W / 2, FL + 10.2, 0, 0.3, 3.6, D, "#f3e3c2", "WoodPlanks", { ry = if sd > 0 then 0 else math.pi })
	end
	box(L, "HouseRidge", "Block", 0, FL + 12.25, -1, W + 2.1, 0.4, 0.8, "#8f3a2a", "Metal")
	box(L, "HouseChimney", "Block", W / 2 - 3, FL + 12.6, 2.5, 1.6, 3.6, 1.6, "#a35d4a", "Brick")
	-- Front: door, two shuttered windows; side windows.
	box(L, "HouseDoor", "Block", 0, FL + 3.8, -D / 2 - 0.08, 3, 6.6, 0.2, "#2f6f8f", "Wood")
	box(L, "HouseKnob", "Ball", 1.0, FL + 3.6, -D / 2 - 0.25, 0.3, 0.3, 0.3, "#d4b25a", "Metal")
	for _, sx in { -1, 1 } do
		local wx = sx * 5.4
		box(L, "HouseWindow", "Block", wx, FL + 4.8, -D / 2 - 0.05, 3, 3, 0.12, "#3b5f78", "Glass", { t = 0.2 })
		box(L, "HouseSill", "Block", wx, FL + 3.15, -D / 2 - 0.22, 3.6, 0.3, 0.5, WHITE, "Wood")
		for _, e in { -1, 1 } do
			box(L, "HouseShutter", "Block", wx + e * 2.2, FL + 4.8, -D / 2 - 0.16, 1.3, 3.2, 0.2, "#2e8b57", "Wood")
		end
		box(L, "HouseWindow", "Block", sx * (W / 2 + 0.05), FL + 4.8, 1, 0.12, 3, 3, "#3b5f78", "Glass", { t = 0.2 })
	end
	-- The veranda: rails between posts holding the roof's front edge, steps down, a hammock.
	local vz = -D / 2 - 4.4
	for _, px in { -W / 2 + 0.6, -3, 3, W / 2 - 0.6 } do
		post(L, "VerandaPost", px, FL + 0.4, vz, 6.4, 0.5, WHITE, "Wood")
	end
	for _, seg in { { -W / 2 + 0.6, -3 }, { 3, W / 2 - 0.6 } } do
		local mid, len = (seg[1] + seg[2]) / 2, seg[2] - seg[1] - 0.5
		box(L, "VerandaRail", "Block", mid, FL + 3.2, vz, len, 0.3, 0.3, WHITE, "Wood")
		for k = 1, 5 do
			box(L, "VerandaBaluster", "Block", seg[1] + (seg[2] - seg[1]) * k / 6, FL + 1.8, vz, 0.2, 2.6, 0.2, WHITE, "Wood")
		end
	end
	for k = 0, 2 do
		box(L, "HouseStep", "Block", 0, FL - 0.4 - k * 0.8, vz - 1.1 - k * 1.0, 5, 0.4, 1.2, "#9a7a56", "WoodPlanks")
	end
	rod(L, "HammockRope", { -W / 2 + 0.9, FL + 5, vz + 0.1 }, { -6, FL + 3, vz + 0.6 }, 0.12, "#c8a878", "Fabric")
	rod(L, "HammockRope", { -3.3, FL + 5, vz + 0.1 }, { -4.4, FL + 3, vz + 0.6 }, 0.12, "#c8a878", "Fabric")
	box(L, "Hammock", "Block", -5.2, FL + 2.8, vz + 0.6, 2.4, 0.3, 1.4, "#e0663a", "Fabric")
	-- The rain tank on its stand at the back corner.
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			post(L, "TankLeg", W / 2 + 3 + sx * 1.4, -0.5, D / 2 - 2 + sz * 1.4, 4.5, 0.4, WOOD_DARK, "Wood")
		end
	end
	box(L, "TankStand", "Block", W / 2 + 3, 4.2, D / 2 - 2, 3.6, 0.4, 3.6, WOOD, "WoodPlanks")
	box(L, "RainTank", "Cylinder", W / 2 + 3, 6.4, D / 2 - 2, 4, 3.4, 3.4, "#6f8f9a", "CorrugatedPlate", { rz = HALF_PI })
	rod(L, "TankPipe", { W / 2 + 1.4, FL + 7.6, D / 2 - 2 }, { W / 2 + 2.6, 8.2, D / 2 - 2 }, 0.3, "#8a9096", "Metal")
	-- Turn by `face` and set down at (x, g, z).
	local c, s = math.cos(face), math.sin(face)
	for _, p in L do
		local u, v = p.u, p.v
		p.u, p.v = x + u * c + v * s, z - u * s + v * c
		p.y += g
		p.ry = (p.ry or 0) + face
		p.lod = p.lod or "near"
		table.insert(out, p)
	end
end

-- The drying shed: an open-sided timber frame under a tin roof, racks of split coconuts drying in
-- trays, sacks of copra stacked, a weighing scale. Long side toward -z at (x, g, z).
local function dryingShed(out: Out, x: number, g: number, z: number)
	local W, D, H = 24, 12, 7
	for _, px in { -W / 2, -W / 6, W / 6, W / 2 } do
		for _, pz in { -D / 2, D / 2 } do
			post(out, "ShedPost", x + px, g - 0.5, z + pz, H + 0.6 + (if pz > 0 then 1.4 else 0), 0.7, WOOD_DARK, "Wood", { lod = "near" })
		end
	end
	box(out, "ShedFloor", "Block", x, g + 0.2, z, W + 1, 0.4, D + 1, "#a9a59c", "Concrete", { lod = "near" })
	box(out, "ShedRoofTin", "Block", x, g + H + 1.5, z, W + 3, 0.35, D + 3, "#b8bec4", "CorrugatedPlate", { lod = "both", rx = -0.12 })
	for _, pz in { -D / 2, D / 2 } do
		box(out, "ShedBeam", "Block", x, g + H + 0.4 + (if pz > 0 then 1.4 else 0), z + pz, W + 0.7, 0.6, 0.6, WOOD, "Wood", { lod = "near" })
	end
	-- Racks: three tiers of trays on legs, each tray full of split coconut halves (white inside).
	for r = 0, 2 do
		local rx = x - W / 3 + r * (W / 3)
		for _, e in { -2.6, 2.6 } do
			for _, f in { -1.4, 1.4 } do
				post(out, "RackLeg", rx + e, g + 0.4, z + f, 4.2, 0.3, WOOD_DARK, "Wood", { lod = "near" })
			end
		end
		for t = 0, 1 do
			local ty = g + 1.6 + t * 1.8
			box(out, "RackTray", "Block", rx, ty, z, 5.6, 0.2, 3.2, WOOD, "WoodPlanks", { lod = "near" })
			for i = 0, 3 do
				for j = 0, 1 do
					box(out, "CopraHalf", "Cylinder", rx - 1.8 + i * 1.2, ty + 0.2, z - 0.6 + j * 1.2, 0.25, 0.95, 0.95, if (i + j + t) % 2 == 0 then "#f2ead6" else "#e8dcc0", "SmoothPlastic", { lod = "fine", rz = HALF_PI })
				end
			end
		end
	end
	-- Sacks at the back, a scale by the front.
	for i = 0, 5 do
		local sx, sy = x - W / 2 + 2.4 + (i % 3) * 2.2, g + 1.3 + math.floor(i / 3) * 1.6
		box(out, "CopraSack", "Ball", sx, sy, z + D / 2 - 1.6, 2.1, 1.7, 1.5, if i % 2 == 0 then "#c9b48a" else "#bfa67a", "Fabric", { lod = "near" })
	end
	box(out, "ScaleBase", "Block", x + W / 2 - 2.5, g + 0.6, z - D / 2 + 2, 1.8, 0.4, 1.8, "#3a3a3a", "Metal", { lod = "near" })
	post(out, "ScalePost", x + W / 2 - 2.5, g + 0.8, z - D / 2 + 2, 3.6, 0.25, "#3a3a3a", "Metal", { lod = "near" })
	box(out, "ScaleDial", "Cylinder", x + W / 2 - 2.5, g + 4.6, z - D / 2 + 2, 0.25, 1.4, 1.4, WHITE, "SmoothPlastic", { lod = "fine", ry = HALF_PI })
	box(out, "ScalePan", "Cylinder", x + W / 2 - 2.5, g + 1.25, z - D / 2 + 2, 0.15, 1.6, 1.6, "#b8bec4", "Metal", { lod = "fine", rz = HALF_PI })
end

-- The yard: farmhouse, drying shed, the pickup loaded up, coconut piles, a wheelbarrow, the farm's
-- sign by the road and a post-and-rail fence along the field's front.
local function yardPieces(): Out
	local Y = PL.yard
	local S = plantSite(Y.u, Y.v)
	local inl = S.inland
	local out: Out = {}
	local y = PL.y
	local function Z(inward: number): number
		return inward * inl
	end
	local faceRoad = if inl > 0 then 0 else math.pi -- (turns a thing's -z front toward the road)
	farmhouse(out, -46, y, Z(6), faceRoad)
	-- The shed: dryingShed builds along its own frame's x; its front (-z) faces the road when inl > 0.
	dryingShed(out, 42, y, Z(6))
	pickup(out, 6, y, Z(-6), "#3f7fbf")
	-- Coconut piles by the shed, a wheelbarrow of them, baskets.
	for pile = 0, 1 do
		local px, pz = 22 + pile * 6, Z(-10 + pile * 3)
		local n = 0
		for layer = 0, 2 do
			local r = 2.4 - layer * 0.8
			local m = math.max(1, math.floor(r * 3))
			for k = 0, m - 1 do
				n += 1
				local a = k / m * math.pi * 2 + layer
				box(out, "CoconutPile", "Ball", px + math.cos(a) * r, y + 0.55 + layer * 0.85, pz + math.sin(a) * r, 1.15, 1.15, 1.15, if n % 3 == 0 then "#6b4a28" else COCONUT_SHELL, "SmoothPlastic", { lod = if layer == 0 then "near" else "fine" })
			end
		end
		box(out, "CoconutPile", "Ball", px, y + 0.55 + 3 * 0.85, pz, 1.15, 1.15, 1.15, COCONUT_SHELL, "SmoothPlastic", { lod = "fine" })
	end
	do
		local wx, wz = 14, Z(-14)
		box(out, "BarrowTray", "Block", wx, y + 2.1, wz, 3.4, 1.0, 2.4, "#2f7d4f", "Metal", { lod = "near" })
		box(out, "BarrowWheel", "Cylinder", wx + 2.0, y + 0.8, wz, 0.4, 1.6, 1.6, "#1f1f1f", "Fabric", { lod = "near", ry = HALF_PI })
		for _, sd in { -1, 1 } do
			rod(out, "BarrowHandle", { wx + 1.9, y + 1.0, wz }, { wx - 3.2, y + 2.0, wz + sd * 1.0 }, 0.2, WOOD, "Wood", { lod = "near" })
			post(out, "BarrowLeg", wx - 1.2, y, wz + sd * 0.9, 1.8, 0.2, "#2f7d4f", "Metal", { lod = "near" })
		end
		for k = 0, 2 do
			box(out, "BarrowCoconut", "Ball", wx - 0.8 + k * 0.85, y + 2.85, wz + (k - 1) * 0.5, 1.0, 1.0, 1.0, COCONUT_SHELL, "SmoothPlastic", { lod = "fine" })
		end
	end
	-- The fence along the field's front edge, with a gap for the track in.
	local fz = Z(Y.d / 2 + 1) -- (the yard's back edge, toward the field)
	for k = -7, 7 do
		if math.abs(k) <= 1 then
			continue
		end
		local fx = k * 10
		post(out, "FencePost", fx, y - 0.5, fz, 4.4, 0.5, WOOD_DARK, "Wood", { lod = "near" })
		if k ~= -7 and k ~= 2 then
			for _, ry0 in { 1.4, 3.0 } do
				box(out, "FenceRail", "Block", fx - 5, y + ry0, fz, 10.3, 0.35, 0.25, WOOD, "Wood", { lod = "near" })
			end
		end
	end
	-- The farm's sign by the lane where it leaves the road.
	do
		local sx, sz = PL.lane - 12, Z(Y.v + 30)
		local g = groundAt(S, sx, sz)
		for _, e in { -4.9, 4.9 } do
			post(out, "FarmSignPost", sx + e, g - 0.5, sz, 7.5, 0.6, WOOD_DARK, "Wood", { lod = "near" })
		end
		box(out, "FarmSign", "Block", sx, g + 5.2, sz, 8.8, 2.8, 0.35, "#2e6b3a", "Wood", { lod = "both", text = "COCONUT FARM", font = "LuckiestGuy", tc = "#ffffff", ts = "none", ry = faceRoad })
		box(out, "FarmSignTop", "Block", sx, g + 7.3, sz, 2.4, 1.4, 0.3, "#f3e3c2", "Wood", { lod = "near", text = "🥥", font = "LuckiestGuy", tc = "#ffffff", ts = "none", ry = faceRoad })
	end
	return out
end

-- One row of palms: upright and evenly spaced, a ladder against one, fallen coconuts under some.
local function rowPieces(rv: number): () -> Out
	return function(): Out
		local S = plantSite(0, rv)
		local out: Out = {}
		local F = PL.field
		local n = 0
		for u = -F.w / 2 + 10, F.w / 2 - 10, 19 do
			n += 1
			local seed = math.floor(rv * 7 + u * 3)
			Kit.palm(out, u, PL.y - 0.2, 0, seed, nil, 0.95 + 0.1 * hash(seed, 9), 0.04 + 0.05 * hash(seed, 3))
			if hash(seed, 21) < 0.45 then
				for k = 0, 1 do
					box(out, "Coconut", "Ball", u + 1.6 + k * 0.9, PL.y + 0.5, (hash(seed, 22 + k) - 0.5) * 3, 1.05, 1.05, 1.05, COCONUT_SHELL, "SmoothPlastic", { lod = "fine" })
				end
			end
			if n == 4 and rv == PL.rows[2] then
				-- A ladder up to the crown for picking.
				rod(out, "LadderSide", { u + 3.4, PL.y, -0.8 }, { u + 0.9, PL.y + 20, -0.8 }, 0.3, WOOD, "Wood", { lod = "near" })
				rod(out, "LadderSide", { u + 3.4, PL.y, 0.8 }, { u + 0.9, PL.y + 20, 0.8 }, 0.3, WOOD, "Wood", { lod = "near" })
				for r = 1, 9 do
					local t = r / 10
					box(out, "LadderRung", "Block", u + 3.4 - 2.5 * t, PL.y + 20 * t, 0, 0.25, 0.25, 1.6, WOOD, "Wood", { lod = "fine" })
				end
			end
		end
		return out
	end
end

-- ---- Buggy Dunes ------------------------------------------------------------------------------

local DU = Island.DUNES
local RED, BLUE, YELLOW = "#e53935", "#1e63c8", "#ffc928"

-- A dunes frame's helpers: local (x, z) from frame (u, v), and the sand's height there.
local function duneSpace(u0: number, v0: number)
	local S = site(Island.DUNES_FRAME, u0, v0)
	local function L(u: number, v: number): (number, number)
		return u - u0, -(v - v0) * S.inland
	end
	local function G(u: number, v: number): number
		local x, z = Island.frameWorld(Island.DUNES_FRAME, u, v)
		return Island.sample(x, z).h
	end
	return S, L, G
end

-- A stack of three tyres at local (x, z) on ground g, the top one painted.
local function tyreStack(out: Out, x: number, g: number, z: number, top: string)
	for k = 0, 2 do
		box(out, "Tyre", "Cylinder", x, g + 0.45 + k * 0.85, z, 0.9, 2.6, 2.6, if k == 2 then top else "#1c1c1c", if k == 2 then "SmoothPlastic" else "Fabric", { lod = "near", rz = HALF_PI, solid = k == 0 })
	end
	box(out, "TyreHole", "Cylinder", x, g + 2.62, z, 0.05, 1.2, 1.2, "#0e0e0e", "SmoothPlastic", { lod = "fine", rz = HALF_PI })
end

-- The loop's flags, tyre walls and jump cones, in quarters so each streams on its own.
local function loopPieces(a0: number, a1: number): () -> Out
	return function(): Out
		local mu, mv = Island.duneLoopAt((a0 + a1) / 2)
		local S, L, G = duneSpace(mu, mv)
		local out: Out = {}
		local half = DU.loop.half
		-- Flags on whippy poles both sides of the loop, every so often.
		local n = 0
		for a = a0, a1 - 0.01, 0.16 do
			local u, v, tu, tv = Island.duneLoopAt(a)
			n += 1
			for _, sd in { -1, 1 } do
				-- (sd = +1: the outside, round the loop's middle line.)
				local fu, fv = u + tv * sd * (half + 2.5), v - tu * sd * (half + 2.5)
				local x, z = L(fu, fv)
				local g = G(fu, fv)
				if (n + (if sd > 0 then 0 else 1)) % 2 == 0 then
					local col = if sd > 0 then ORANGE else BLUE
					post(out, "FlagPole", x, g - 0.6, z, 9, 0.22, WHITE, "Metal", { lod = "near" })
					box(out, "Flag", "Block", x + 1.3, g + 7.2, z, 2.4, 1.6, 0.1, col, "Fabric", { lod = "near" })
					box(out, "FlagStripe", "Block", x + 1.3, g + 7.2, z, 2.4, 0.4, 0.14, WHITE, "Fabric", { lod = "fine" })
					box(out, "FlagTop", "Ball", x, g + 8.5, z, 0.45, 0.45, 0.45, col, "SmoothPlastic", { lod = "fine" })
					box(out, "FlagBase", "Cylinder", x, g + 0.1, z, 0.5, 1.4, 1.4, "#2b2b2b", "SmoothPlastic", { lod = "fine", rz = HALF_PI })
				end
			end
		end
		-- Tyre walls round the outside of the two tight ends.
		for _, mid in { 0, math.pi } do
			local a, k = mid - 0.75, 0
			while a <= mid + 0.75 do
				-- (Steps of about 2.2 studs round the outside edge, so the stacks touch.)
				local speed = math.sqrt((DU.loop.ru * math.sin(a)) ^ 2 + (DU.loop.rv * math.cos(a)) ^ 2)
				local step = 2.2 / (speed * 1.35)
				a += step
				k += 1
				if a < a0 or a >= a1 then
					continue
				end
				local u, v, tu, tv = Island.duneLoopAt(a)
				local fu, fv = u + tv * (half + 4.2), v - tu * (half + 4.2)
				local x, z = L(fu, fv)
				tyreStack(out, x, G(fu, fv) - 0.2, z, if k % 2 == 0 then RED else WHITE)
			end
		end
		-- Cones at each kicker's lip, and a chevron board before it.
		for _, ja in DU.jumps do
			if ja < a0 or ja >= a1 then
				continue
			end
			local u, v, tu, tv = Island.duneLoopAt(ja)
			for _, sd in { -1, 1 } do
				local cu, cv = u + tv * sd * (half + 1), v - tu * sd * (half + 1)
				local x, z = L(cu, cv)
				local g = G(cu, cv)
				box(out, "JumpCone", "Cylinder", x, g + 0.1, z, 0.25, 1.8, 1.8, ORANGE, "SmoothPlastic", { lod = "near", rz = HALF_PI })
				box(out, "JumpCone", "Cylinder", x, g + 0.9, z, 1.4, 1.0, 1.0, ORANGE, "SmoothPlastic", { lod = "near", rz = HALF_PI })
				box(out, "JumpConeBand", "Cylinder", x, g + 1.0, z, 0.35, 1.05, 1.05, WHITE, "SmoothPlastic", { lod = "fine", rz = HALF_PI })
			end
			-- The board beside the run-up, facing the buggies coming.
			local bu, bv = u - tu * 26 + tv * (half + 4), v - tv * 26 - tu * (half + 4)
			local x, z = L(bu, bv)
			local g = G(bu, bv)
			-- (Its front faces back along the loop, toward the buggies coming.)
			local face = math.atan2(tu, -tv * S.inland)
			for _, e in { -1.8, 1.8 } do
				post(out, "JumpSignPost", x + e * math.cos(face), g - 0.5, z - e * math.sin(face), 4.6, 0.3, WOOD_DARK, "Wood", { lod = "near" })
			end
			box(out, "JumpSign", "Block", x, g + 3.4, z, 4.4, 1.8, 0.25, YELLOW, "Wood", { lod = "near", text = "JUMP", font = "LuckiestGuy", tc = "#1c1c1c", ts = "none", ry = face })
		end
		return out
	end
end

-- The gate, grandstand and start gantry by the road.
local function dunesFront(): Out
	local S, L, G = duneSpace(DU.gate, 40)
	local inl = S.inland
	local faceRoad = if inl > 0 then math.pi else 0 -- (a -z front toward the road)
	local faceSea = faceRoad + math.pi
	local out: Out = {}
	local Lp = DU.loop
	-- The gate: two posts of stacked tyres, a beam and the name across it, facing the road.
	do
		local gv = 26
		for _, sd in { -1, 1 } do
			local x, z = L(DU.gate + sd * 9, gv)
			local g = G(DU.gate + sd * 9, gv)
			for k = 0, 5 do
				box(out, "GateTyre", "Cylinder", x, g + 0.45 + k * 0.85, z, 0.9, 3.0, 3.0, if k % 2 == 0 then "#1c1c1c" else YELLOW, if k % 2 == 0 then "Fabric" else "SmoothPlastic", { lod = "near", rz = HALF_PI, solid = k == 0 })
			end
			post(out, "GatePost", x, g, z, 12.5, 0.8, "#6b6f73", "Metal", { lod = "both" })
		end
		local x, z = L(DU.gate, gv)
		local g = G(DU.gate, gv)
		box(out, "GateBeam", "Block", x, g + 12.6, z, 19.6, 0.8, 0.8, "#6b6f73", "Metal", { lod = "both", ry = faceRoad })
		box(out, "GateSign", "Block", x, g + 10.6, z, 16, 3.2, 0.4, ORANGE, "Wood", { lod = "both", text = "BUGGY DUNES", font = "LuckiestGuy", tc = "#ffffff", ts = "none", ry = faceRoad, both = true })
	end
	-- The start gantry across the loop where the lane meets it: poles, a chequered banner overhead.
	do
		local u, v = Island.duneLoopAt(-math.pi / 2)
		-- (The loop runs along u here, so the gantry spans it along v.)
		local g = math.max(G(u, v - Lp.half - 2), G(u, v + Lp.half + 2))
		for _, sd in { -1, 1 } do
			local x, z = L(u, v + sd * (Lp.half + 2))
			local gp = G(u, v + sd * (Lp.half + 2))
			post(out, "GantryPole", x, gp - 0.6, z, g - gp + 12, 0.7, "#d7d9db", "Metal", { lod = "both" })
		end
		local x, z = L(u, v)
		local span = 2 * Lp.half + 4
		for i = 0, 11 do
			for j = 0, 1 do
				local _, cz = L(u, v - span / 2 + (i + 0.5) * span / 12)
				box(out, "Chequer", "Block", x, g + 10.4 - j * 1.1, cz, 0.3, 1.1, span / 12, if (i + j) % 2 == 0 then "#111111" else WHITE, "SmoothPlastic", { lod = "near" })
			end
		end
		box(out, "GantryBeam", "Block", x, g + 11.25, z, 0.6, 0.6, span + 1.4, "#d7d9db", "Metal", { lod = "both" })
	end
	-- The grandstand beside the lane, looking out over the loop: five rows of benches on a steel
	-- frame, steps up the side, a rail round the top, a canopy and the name on its front.
	do
		local cu, cv = DU.gate + 40, 44
		local x0, z0 = L(cu, cv)
		local g = math.max(G(cu - 18, cv - 6), G(cu + 18, cv - 6), G(cu - 18, cv + 6), G(cu + 18, cv + 6), G(cu, cv))
		local W, ROWS = 32, 5
		-- (Rows rise toward the road; "toward the sea" is local -z when inl > 0... use the frame.)
		local function at(du: number, dv: number): (number, number)
			local lx, lz = L(cu + du, cv + dv)
			return lx, lz
		end
		box(out, "StandPad", "Block", x0, g - 0.5, z0, W + 3, 1.2, 15, "#a9a59c", "Concrete", { lod = "near" })
		for r = 0, ROWS - 1 do
			local dv = 5 - r * 2.2
			local bx, bz = at(0, dv)
			local top = g + (r + 1) * 1.3
			box(out, "StandRiser", "Block", bx, (top + g - 0.3) / 2, bz, W, top - g + 0.3, 2.2, if r % 2 == 0 then "#b0b4b8" else "#c9ccd0", "Concrete", { lod = if r == 0 then "both" else "near", solid = true })
			box(out, "StandBench", "Block", bx, top + 0.75, bz, W - 1, 0.3, 1.0, if r % 2 == 0 then BLUE else ORANGE, "SmoothPlastic", { lod = "near" })
			for _, lu in { -W / 2 + 2, -W / 6, W / 6, W / 2 - 2 } do
				local lx, lz = at(lu, dv)
				box(out, "StandBenchLeg", "Block", lx, top + 0.3, lz, 0.3, 0.6, 0.6, "#6b6f73", "Metal", { lod = "fine" })
			end
		end
		-- Uprights and the canopy over the back rows.
		for _, du in { -W / 2, 0, W / 2 } do
			local px, pz = at(du, 5 - (ROWS - 1) * 2.2 - 1.4)
			post(out, "StandPost", px, g - 0.3, pz, 13.6, 0.6, "#6b6f73", "Metal", { lod = "near" })
			local fx, fz = at(du, 6.4)
			post(out, "StandPost", fx, g - 0.3, fz, 13.6, 0.5, "#6b6f73", "Metal", { lod = "near" })
		end
		local mx, mz = at(0, -1)
		box(out, "StandCanopy", "Block", mx, g + 13.4, mz, W + 3, 0.4, 16, WHITE, "Fabric", { lod = "both" })
		local tx, tz = at(0, 5 - (ROWS - 1) * 2.2 - 1.6)
		box(out, "StandRail", "Block", tx, g + 1.3 * ROWS + 1.8, tz, W, 0.25, 0.25, "#d7d9db", "Metal", { lod = "near" })
		local sx, sz = at(0, 6.9)
		box(out, "StandSign", "Block", sx, g + 11.95, sz, 16, 2.6, 0.35, ORANGE, "Wood", { lod = "both", text = "BUGGY DUNES", font = "LuckiestGuy", tc = "#ffffff", ts = "none", ry = faceSea })
	end
	return out
end

-- Marram grass in tufts over the dunes (not on the loop or the lane).
local function duneGrass(cu: number, cv: number): () -> Out
	return function(): Out
		local _, L, G = duneSpace(cu, cv)
		local out: Out = {}
		for i = 1, 7 do
			local u = cu + (hash(i, cu * 3 + 1) - 0.5) * 110
			local v = cv + (hash(i, cv * 5 + 2) - 0.5) * 80
			local dl = Island.duneLoop(u, v)
			if math.abs(dl) < DU.loop.half + 6 or math.abs(u - DU.gate) < 16 or u < DU.u0 + 6 or u > DU.u1 - 6 or v < DU.v0 + 8 or v > DU.v1 - 6 then
				continue
			end
			local x0, z0 = L(u, v)
			local g0 = G(u, v)
			-- A low mound of wind-blown sand, three tussocks on it.
			box(out, "DuneGrassMound", "Cylinder", x0, g0 - 0.1, z0, 0.5, 4.4, 4.4, "#dccfa6", "Sand", { lod = "near", rz = HALF_PI })
			for t = 0, 2 do
				local ta = t * 2.1 + hash(i, 40 + t)
				local x, z = x0 + math.cos(ta) * 1.1, z0 + math.sin(ta) * 0.9
				local g = g0 + 0.1
				for b = 0, 7 do
					local a = b / 8 * math.pi * 2 + hash(i * 3 + t, b) * 0.8
					local len = 2.0 + hash(i * 3 + t, b + 9) * 1.6
					Kit.blade(out, "DuneGrass", { x, g - 0.2, z }, { x + math.cos(a) * 0.9, g + len, z + math.sin(a) * 0.9 }, 0.35, 0.3, 0.1, if b % 2 == 0 then "#b8b46a" else "#9aa55a", "Grass", { lod = "near" })
				end
			end
		end
		return out
	end
end

function Sites.spots(): { { [string]: any } }
	local out = {}
	local S = stripSite()
	table.insert(out, { x = S.x, y = SINK, z = S.z, yaw = S.yaw, kind = "airstrip", make = airstripPieces })
	local J = Sites.JETTY
	local T = site(Island.AIRSTRIP_FRAME, J.u, J.v0)
	table.insert(out, { x = T.x, y = SINK, z = T.z, yaw = T.yaw, kind = "seaplane", make = jettyPieces })
	local Y = PL.yard
	local P = plantSite(Y.u, Y.v)
	table.insert(out, { x = P.x, y = SINK, z = P.z, yaw = P.yaw, kind = "plantation", make = yardPieces })
	for _, rv in PL.rows do
		local R = plantSite(0, rv)
		table.insert(out, { x = R.x, y = SINK, z = R.z, yaw = R.yaw, kind = "palmrow", make = rowPieces(rv) })
	end
	local D = site(Island.DUNES_FRAME, DU.gate, 40)
	table.insert(out, { x = D.x, y = SINK, z = D.z, yaw = D.yaw, kind = "dunes", make = dunesFront })
	for q = 0, 3 do
		local a0, a1 = -math.pi / 2 + q * math.pi / 2, -math.pi / 2 + (q + 1) * math.pi / 2
		local mu, mv = Island.duneLoopAt((a0 + a1) / 2)
		local Q = site(Island.DUNES_FRAME, mu, mv)
		table.insert(out, { x = Q.x, y = SINK, z = Q.z, yaw = Q.yaw, kind = "duneloop", make = loopPieces(a0, a1) })
	end
	for cu = DU.u0 + 55, DU.u1 - 55, 110 do
		for cv = DU.v0 + 40, DU.v1 - 40, 80 do
			local T = site(Island.DUNES_FRAME, cu, cv)
			table.insert(out, { x = T.x, y = SINK, z = T.z, yaw = T.yaw, kind = "dunegrass", make = duneGrass(cu, cv) })
		end
	end
	return Kit.dressSpots(out)
end

return Sites
