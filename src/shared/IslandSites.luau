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

function Sites.spots(): { { [string]: any } }
	local out = {}
	local S = stripSite()
	table.insert(out, { x = S.x, y = SINK, z = S.z, yaw = S.yaw, kind = "airstrip", make = airstripPieces })
	local J = Sites.JETTY
	local T = site(Island.AIRSTRIP_FRAME, J.u, J.v0)
	table.insert(out, { x = T.x, y = SINK, z = T.z, yaw = T.yaw, kind = "seaplane", make = jettyPieces })
	return Kit.dressSpots(out)
end

return Sites
