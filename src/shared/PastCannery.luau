--!strict
-- Inside the shut Silver Fin Cannery, 1955 (shared/PastCase; its outside is shared/PastPlaces'): the
-- second shed, where Steele's men have hidden the Tomorrow among the old canning line, and its big
-- sliding doors, which client/PastRun draws and slides itself, shut until the player has the key.
-- In the cannery's own frame: u across the front, v in from the yard, y up from the road.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local Kit = shared("PastKit")
local Props = shared("IslandKit")

local Cannery = {}

type Piece = { [string]: any }
type Out = { Piece }
type Extra = { [string]: any }

local HALF_PI = math.pi / 2
local box, post, rod = Props.box, Props.post, Props.rod
local IRON, CHROME = Kit.IRON, Kit.CHROME

-- The shed: its middle, width, depth and walls' height; the doorway's width and height.
Cannery.SHED = { u = 24, w = 56, v0 = 2, v1 = 78, h = 26 }
Cannery.DOOR = { w = 22, h = 14 }
Cannery.SPOTS = {
	gate = { 24, 0.2, -6 }, -- before its doors
	tomorrow = { 24, 0.2, 40 }, -- the car, nose to the doors
}

local function lod(name: string, e: Extra?): Extra
	local x: Extra = e or {}
	x.lod = name
	return x
end
local function NEAR(e: Extra?): Extra
	return lod("near", e)
end
local function FINE(e: Extra?): Extra
	return lod("fine", e)
end
local function SOLID(e: Extra?): Extra
	local x = lod("near", e)
	x.solid = true
	return x
end
local function BOTH(): Extra
	return { lod = "both", solid = true }
end
local function words(e: Extra): Extra
	e.noFrame, e.dressed = true, true
	e.ts = "none"
	e.font = e.font or "LuckiestGuy"
	e.lod = e.lod or "near"
	return e
end
local function maker(out: Out): (string, number, number, number, number, number, number, string, string?, Extra?) -> Piece
	return function(n, u, y, v, w, h, d, c, m, e)
		return box(out, n, "Block", u, y, v, w, h, d, c, m, e)
	end
end

-- The two leaves of the sliding door (tag "left" and "right"), hung across the doorway.
function Cannery.door(): Out
	local out: Out = {}
	local put = maker(out)
	local S, D = Cannery.SHED, Cannery.DOOR
	for _, s in { -1, 1 } do
		local tag = if s < 0 then "left" else "right"
		local u = S.u + s * D.w / 4
		put("ShedDoor", u, D.h / 2, S.v0 - 1.5, D.w / 2, D.h, 0.7, "#4f6b66", "WoodPlanks", SOLID({ tag = tag }))
		for _, e in { -1, 1 } do
			put("ShedDoorEdge", u + e * (D.w / 4 - 0.5), D.h / 2, S.v0 - 1.95, 1, D.h, 0.25, "#3f5652", "Wood", NEAR({ tag = tag }))
			put("ShedDoorEdge", u, D.h / 2 + e * (D.h / 2 - 0.5), S.v0 - 1.95, D.w / 2 - 2, 1, 0.25, "#3f5652", "Wood", NEAR({ tag = tag }))
		end
		local x = put("ShedDoorBrace", u, D.h / 2, S.v0 - 1.93, 0.9, 14.6, 0.2, "#3f5652", "Wood", NEAR({ tag = tag }))
		x.rz = s * 0.62
		for _, e in { -1, 1 } do
			box(out, "ShedDoorWheel", "Cylinder", u + e * 3.6, D.h + 0.5, S.v0 - 1.6, 0.3, 1.1, 1.1, IRON, "Metal", NEAR({ tag = tag })).ry = HALF_PI
			put("ShedDoorStrap", u + e * 3.6, D.h - 0.4, S.v0 - 1.98, 0.4, 1.8, 0.16, IRON, "Metal", FINE({ tag = tag }))
		end
	end
	-- (The padlock and its chain hang on the right leaf.)
	put("ShedChain", S.u, 5.6, S.v0 - 2.1, 3.4, 0.3, 0.3, "#8b949a", "Metal", NEAR({ tag = "lock" }))
	put("ShedLock", S.u, 4.9, S.v0 - 2.2, 1.1, 1.2, 0.5, "#d9a520", "Metal", NEAR({ tag = "lock" }))
	return out
end

-- The shed's walls (in place of one solid block) and all that's in it.
function Cannery.shed(out: Out, brick: string, trim: string)
	local put = maker(out)
	local S, D = Cannery.SHED, Cannery.DOOR
	local deep, mid = S.v1 - S.v0, (S.v0 + S.v1) / 2
	local HALF = S.w / 2
	for _, s in { -1, 1 } do
		put("ShedWall", S.u + s * (HALF - 0.5), S.h / 2, mid, 1, S.h, deep, brick, "Brick", BOTH())
		put("ShedWall", S.u + s * (D.w / 2 + HALF) / 2, S.h / 2, S.v0 + 0.5, HALF - D.w / 2, S.h, 1, brick, "Brick", BOTH())
		put("ShedDoorJamb", S.u + s * (D.w / 2 + 0.4), D.h / 2, S.v0 - 0.1, 0.8, D.h, 0.5, trim, "Limestone", { lod = "both" })
	end
	put("ShedWall", S.u, S.h / 2, S.v1 - 0.5, S.w, S.h, 1, brick, "Brick", BOTH())
	put("ShedWall", S.u, (D.h + S.h) / 2, S.v0 + 0.5, D.w, S.h - D.h, 1, brick, "Brick", BOTH())
	put("ShedDoorHead", S.u, D.h + 0.9, S.v0 - 0.1, D.w + 2.6, 1.2, 0.5, trim, "Limestone", { lod = "both" })
	put("ShedDoorTrack", S.u, D.h + 1.3, S.v0 - 1.6, D.w * 2 + 1, 0.5, 0.5, IRON, "Metal", NEAR())
	for _, e in { -20, -7, 7, 20 } do
		put("DoorTrackArm", S.u + e, D.h + 1.4, S.v0 - 0.7, 0.4, 0.4, 1.7, IRON, "Metal", NEAR())
	end
	-- The floor, oil stained, and two rails of an old trolley line.
	put("ShedFloor", S.u, 0, mid, S.w - 2, 0.3, deep - 1, "#7d7a74", "Concrete", SOLID())
	for i, q in { { 24, 40, 9 }, { 19, 22, 4 }, { 33, 58, 6 }, { 12, 50, 5 } } do
		post(out, "OilStain", q[1], 0.12 + i * 0.004, q[2], 0.06, q[3], "#5f5b56", "Concrete", NEAR())
	end
	for _, u in { 1.6, 6.4 } do
		put("TrolleyRail", u, 0.22, mid, 0.3, 0.2, deep - 4, "#8b949a", "Metal", NEAR())
	end
	-- Timber trusses under the roof, posts down both sides.
	for k = 0, 4 do
		local v = 9 + k * 15
		for _, s in { -1, 1 } do
			post(out, "ShedPost", S.u + s * 24, 0.1, v, 24.4, 1.2, "#5a4a3a", "Wood", SOLID())
			rod(out, "ShedRafter", { S.u + s * 27, 25.4, v }, { S.u, 35.4, v }, 0.9, "#5a4a3a", "Wood", NEAR())
			rod(out, "ShedStrut", { S.u + s * 14, 25, v }, { S.u + s * 9, 32, v }, 0.6, "#5a4a3a", "Wood", FINE())
		end
		put("ShedTie", S.u, 24.8, v, 54, 1, 0.9, "#5a4a3a", "Wood", NEAR())
		post(out, "ShedKing", S.u, 25, v, 10, 0.7, "#5a4a3a", "Wood", FINE())
	end
	-- The old canning line down the west side: a belt on rollers, tins still on it, a press.
	put("BeltFrame", 10, 2.6, 46, 3.6, 0.5, 44, "#4f5f66", "Metal", SOLID())
	put("Belt", 10, 2.92, 46, 3, 0.12, 44, "#2b2b2b", "Rubber", NEAR())
	for k = 0, 8 do
		for _, e in { -1.5, 1.5 } do
			post(out, "BeltLeg", 10 + e, 0.1, 25.4 + k * 5.15, 2.3, 0.3, "#4f5f66", "Metal", NEAR())
		end
		box(out, "BeltRoller", "Cylinder", 10, 2.6, 25.4 + k * 5.15, 3.9, 0.5, 0.5, CHROME, "Metal", FINE())
	end
	for k = 0, 25 do
		if (k * 7) % 5 ~= 1 then
			local e = if k % 2 == 0 then -0.6 else 0.6
			post(out, "FishTin", 10 + e, 2.98, 26 + k * 1.55, 0.7, 1, if k % 3 == 0 then "#cfd6da" else "#6fa3b8", "Metal", FINE())
		end
	end
	for _, v in { 34, 54 } do
		put("PressBody", 10, 7.4, v, 5, 2.6, 4, "#5f7a6a", "Metal", NEAR())
		for _, s in { -1, 1 } do
			put("PressSide", 10 + s * 2.3, 3.6, v, 0.6, 7.2, 3.4, "#5f7a6a", "Metal", SOLID())
		end
		post(out, "PressRam", 10, 3.9, v, 2.4, 1.2, CHROME, "Metal", NEAR())
		local wheel = box(out, "PressWheel", "Cylinder", 13, 7.4, v, 0.5, 3.4, 3.4, "#c8372d", "Metal", NEAR())
		wheel.rx = 0
		box(out, "PressHub", "Cylinder", 13.3, 7.4, v, 0.4, 0.8, 0.8, IRON, "Metal", FINE())
	end
	-- Crates of tins stacked along the east wall and the back, a net hung to dry.
	for k, q in { { 44.6, 13, 6 }, { 45, 33, 5 }, { 44.4, 64, 6 }, { 36, 72.6, 6 }, { 28, 73, 4 }, { 14, 72.8, 5 } } do
		Props.crates(out, q[1], 0.15, q[2], q[3], 20 + k)
	end
	for k = 0, 3 do
		Props.barrel(out, 46 - (k % 2) * 2.7, 0.15, 46 + k * 2.3, "#5f6f6a")
	end
	put("BrandBoard", S.u, 17, S.v1 - 1.2, 26, 6.4, 0.3, "#24506b", "WoodPlanks", words({ text = "SILVER FIN SARDINES", tc = "#f1e6c8", pad = 0.12 }))
	put("BrandBoardRim", S.u, 20.5, S.v1 - 1.3, 27, 0.6, 0.5, "#d9b45a", "Wood", NEAR())
	put("BrandBoardRim", S.u, 13.5, S.v1 - 1.3, 27, 0.6, 0.5, "#d9b45a", "Wood", NEAR())
	-- Where they've been keeping her: chalk round the wheels, dust sheets pulled off, tools out, a
	-- card table with a game left on it, and three lamps burning.
	for _, s in { -1, 1 } do
		put("SheetHeap", S.u + s * 9.4, 0.5, 47 + s, 4, 0.8, 3, "#d9d2c0", "Fabric", NEAR()).ry = s * 0.4
		put("SheetFold", S.u + s * 9, 1.05, 47.4 + s, 2.6, 0.5, 2, "#e6dfcd", "Fabric", FINE()).ry = s * 0.9
	end
	put("ToolTrolley", 35, 2, 36, 3, 0.3, 5, "#c8372d", "Metal", SOLID())
	put("ToolTrolley", 35, 3.4, 36, 3, 0.3, 5, "#c8372d", "Metal", NEAR())
	for _, a in { -1.3, 1.3 } do
		for _, b in { -2.2, 2.2 } do
			post(out, "TrolleyLeg", 35 + a, 0.3, 36 + b, 3.1, 0.2, IRON, "Metal", FINE())
		end
	end
	for k = 0, 4 do
		put("Spanner", 35, 3.6, 34.2 + k * 0.9, 1.9 - k * 0.2, 0.1, 0.3, CHROME, "Metal", FINE()).ry = 0.2 * (k % 3 - 1)
	end
	post(out, "CardTable", 38, 0.2, 24, 2.8, 0.5, "#5a4a3a", "Wood", NEAR())
	post(out, "CardTableTop", 38, 3, 24, 0.25, 4.6, "#2f5a4a", "Fabric", SOLID())
	for i = 0, 2 do
		local an = i * math.pi * 2 / 3 + 0.4
		local cu, cv = 38 + math.sin(an) * 4.2, 24 + math.cos(an) * 4.2
		put("StoolCrate", cu, 1, cv, 2.3, 1.7, 2.3, "#b08a5a", "WoodPlanks", SOLID()).ry = an
		for _, h in { 0.34, 1.66 } do
			put("StoolBatten", cu, h, cv, 2.42, 0.3, 2.42, "#8a6a40", "Wood", FINE()).ry = an
		end
		for c = 0, 2 do
			put("PlayingCard", 38 + math.sin(an) * 1.3 + c * 0.24, 3.28 + c * 0.01, 24 + math.cos(an) * 1.3, 0.45, 0.02, 0.65, "#f7f7f2", "SmoothPlastic", FINE()).ry = an + c * 0.2
		end
	end
	post(out, "CardMug", 37, 3.25, 24.4, 0.6, 0.5, "#c8372d", "SmoothPlastic", FINE())
	for i, q in { { 24, 24 }, { 13, 54 }, { 38, 24 } } do
		post(out, "ShedLampCord", q[1], 15.2, q[2], 9.8, 0.14, "#1d1d1f", "Fabric", NEAR())
		post(out, "ShedLampShade", q[1], 14.4, q[2], 0.9, 3.6, "#2f5a4a", "Metal", NEAR())
		box(out, "ShedLampBulb", "Ball", q[1], 14.3, q[2], 1.1, 1.1, 1.1, "#fff1cf", "Neon", NEAR({ lamp = "#ffdf9e", light = { range = 32, brightness = if i < 3 then 1.1 else 0.7, colour = "#ffdca0" } }))
	end
end

return Cannery
