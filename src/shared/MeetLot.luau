--!nonstrict
-- The Meet Lot's furniture (shared/HubEvents.buildLot lays the lot out: its paving, bays, stage and
-- gates, and where a car parks): each bay's kerbs, pad and number post, the trophy, the lamps, and
-- the life round the far side of the lot: a burger truck, the pit crew's tent, a stand to watch
-- from, flags, planters and tyre stacks. Everything here is still, one model on the server.

-- (Roblox's `game`, looked up so plain Luau (the tests) can load this too.)
local FlatPaint = (function(): any
	local env = (getfenv(1) :: any)
	return if env.game
		then require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("FlatPaint")) :: any
		else (require :: any)("./FlatPaint")
end)()

local MeetLot = {}

local M = Enum.Material
local INK, GOLD, RED, BLUE, CREAM = "#14213d", "#ffc531", "#e53950", "#1c3f94", "#f6ecd6"
local STEEL, DARK = "#8d99a6", "#2b3238"

-- Set by HubEvents: its own makers of a part, an upright cylinder and lettering.
export type Kit = {
	part: (Instance, string, Vector3, CFrame, string, { [string]: any }?) -> Part,
	cyl: (Instance, string, number, number, Vector3, string, { [string]: any }?) -> Part,
	words: (BasePart, string, string, number?) -> TextLabel,
}

local SOFT = { CanCollide = false, CanQuery = false }
local function soft(more: { [string]: any }?): { [string]: any }
	local o = table.clone(SOFT)
	for k, v in more or {} do
		o[k] = v
	end
	return o
end

-- An upright cylinder set by a frame rather than a point.
local function drum(k: Kit, m: Instance, name: string, d: number, h: number, cf: CFrame, color: string, opts: { [string]: any }?): Part
	local p = k.part(m, name, Vector3.new(h, d, d), cf * CFrame.Angles(0, 0, math.pi / 2), color, opts)
	p.Shape = Enum.PartType.Cylinder
	return p
end
local function ball(k: Kit, m: Instance, name: string, d: number, cf: CFrame, color: string, opts: { [string]: any }?): Part
	local p = k.part(m, name, Vector3.new(d, d, d), cf, color, soft(opts))
	p.Shape = Enum.PartType.Ball
	return p
end
-- A straight bar from a to b.
local function bar(k: Kit, m: Instance, name: string, a: Vector3, b: Vector3, thick: number, color: string, opts: { [string]: any }?): Part
	return k.part(m, name, Vector3.new(thick, thick, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), color, soft(opts))
end

-- The divider between two bays: a low dark kerb with a strip of light set in its top, and a
-- bollard at the end cars come in by. cf: its middle on the paving, +Z out.
function MeetLot.kerb(k: Kit, m: Instance, cf: CFrame, long: number, color: string)
	k.part(m, "Kerb", Vector3.new(1.8, 0.7, long), cf * CFrame.new(0, 0.35, 0), DARK, { Material = M.Concrete })
	k.part(m, "KerbGlow", Vector3.new(0.7, 0.3, long - 1.2), cf * CFrame.new(0, 0.72, 0), color, soft({ Material = M.Neon }))
	drum(k, m, "Bollard", 1.7, 3.2, cf * CFrame.new(0, 1.6, long / 2 + 0.4), DARK, { Material = M.Metal })
	drum(k, m, "BollardBand", 1.85, 0.5, cf * CFrame.new(0, 2.4, long / 2 + 0.4), color, soft({ Material = M.Neon }))
	drum(k, m, "BollardCap", 1.95, 0.3, cf * CFrame.new(0, 3.3, long / 2 + 0.4), GOLD, soft({ Material = M.Metal }))
end

-- A bay: its pad and corner marks, a striped wheel stop, and its number on a post with a hooded
-- lamp. face: at the bay's head on the paving, its front (-Z) down the bay; long, wide: the bay's.
function MeetLot.bay(k: Kit, m: Instance, i: number, face: CFrame, long: number, wide: number)
	local w, l = wide - 5, long - 3
	local mid = face * CFrame.new(0, 0, -l / 2 - 1)
	k.part(m, "BayPad", Vector3.new(w, 0.3, l), mid, "#626a7a", soft({ Material = M.Concrete }))
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			FlatPaint.mark(k.part(m, "BayMark", Vector3.new(4, 0.3, 0.6), mid * CFrame.new(sx * (w / 2 - 2.6), 0.14, sz * (l / 2 - 0.9)), "#ffffff", soft()), 0.14)
			FlatPaint.mark(k.part(m, "BayMark", Vector3.new(0.6, 0.3, 4), mid * CFrame.new(sx * (w / 2 - 0.9), 0.14, sz * (l / 2 - 3.2)), "#ffffff", soft()), 0.14)
		end
	end
	for s = 0, 5 do
		k.part(m, "Stop", Vector3.new(2.4, 1, 1.4), face * CFrame.new(-6 + s * 2.4, 0.5, -1), if s % 2 == 0 then GOLD else DARK, { Material = M.Concrete })
	end
	local post = face * CFrame.new(0, 0, 3)
	k.part(m, "PostFoot", Vector3.new(3.4, 0.7, 3), post * CFrame.new(0, 0.35, 0), DARK, { Material = M.Concrete })
	local pole = k.part(m, "BayPost", Vector3.new(1.3, 9, 1.3), post * CFrame.new(0, 4.5, 0), DARK, { Material = M.Metal })
	pole:SetAttribute("Bay", i)
	k.part(m, "PostBand", Vector3.new(1.6, 0.5, 1.6), post * CFrame.new(0, 6.6, 0), GOLD, soft({ Material = M.Metal }))
	k.part(m, "PlateFrame", Vector3.new(7.6, 5.6, 0.7), post * CFrame.new(0, 10.6, 0), GOLD, { Material = M.Metal })
	local plate = k.part(m, "BayPlate", Vector3.new(6.8, 4.8, 0.7), post * CFrame.new(0, 10.6, -0.15) * CFrame.Angles(0, math.pi, 0), INK)
	k.words(plate, tostring(i), "#ffffff", 24)
	-- The lamp's hood leans out over the plate, its light underneath.
	k.part(m, "BayHood", Vector3.new(7.6, 0.4, 2.6), post * CFrame.new(0, 13.9, -0.8) * CFrame.Angles(math.rad(-8), 0, 0), DARK, soft({ Material = M.Metal }))
	for _, x in { -2.6, 2.6 } do
		k.part(m, "HoodArm", Vector3.new(0.4, 0.9, 0.4), post * CFrame.new(x, 13.6, 0.1), DARK, soft({ Material = M.Metal }))
	end
	k.part(m, "BayLamp", Vector3.new(6.4, 0.25, 0.7), post * CFrame.new(0, 13.55, -1.2), "#ffd98a", soft({ Material = M.Neon }))
end

-- The gold cup on the turntable: a turned bowl on a stem, a laurel handle each side, and a star.
-- cf: its middle on the turntable, its front toward -Z.
function MeetLot.trophy(k: Kit, m: Instance, cf: CFrame)
	local metal = { Material = M.Metal }
	drum(k, m, "TrophyBase", 11, 1.4, cf * CFrame.new(0, 0.7, 0), DARK, { Material = M.Marble })
	drum(k, m, "TrophyBase", 9, 1.2, cf * CFrame.new(0, 2, 0), "#3b444d", { Material = M.Marble })
	-- { its diameter, its height } from the foot up.
	local y = 2.6
	for _, s in { { 6.4, 0.5 }, { 5, 0.5 }, { 3.4, 0.6 }, { 2, 2.2 }, { 3, 0.6 }, { 2, 0.7 }, { 4.2, 0.7 }, { 6, 0.8 }, { 7.4, 0.9 }, { 8.4, 1.2 }, { 9, 1.6 }, { 9.3, 1.6 }, { 10.2, 0.5 } } do
		drum(k, m, "TrophyCup", s[1], s[2] + 0.02, cf * CFrame.new(0, y + s[2] / 2, 0), if s[1] == 10.2 then "#ffe066" else GOLD, metal)
		y += s[2]
	end
	drum(k, m, "TrophyWell", 9.2, 0.12, cf * CFrame.new(0, y + 0.02, 0), "#c98f1c", soft(metal))
	for _, sx in { -1, 1 } do
		-- Each handle is an arc from the rim out and back in to the bowl.
		local last: Vector3? = nil
		for s = 0, 7 do
			local a = math.rad(75 - s * 24)
			local at = (cf * CFrame.new(sx * (4.4 + math.cos(a) * 2.7), y - 3 + math.sin(a) * 2.4, 0)).Position
			if last then
				bar(k, m, "TrophyHandle", last, at, 0.8, "#ffd54f", metal)
			end
			last = at
		end
	end
	-- The star: five points round a middle, standing on a peg.
	local star = cf * CFrame.new(0, y + 3, 0)
	drum(k, m, "TrophyPeg", 0.6, 1.6, cf * CFrame.new(0, y + 0.8, 0), GOLD, soft(metal))
	for p = 0, 4 do
		k.part(m, "TrophyStar", Vector3.new(1.05, 2.2, 0.8), star * CFrame.Angles(0, 0, p * math.rad(72)) * CFrame.new(0, 1, 0), "#fff3b0", soft({ Material = M.Neon }))
	end
end

-- A gate's post: a plinth, a banded shaft and a cap with a glowing ball. cf: its foot, tall: how high.
function MeetLot.gatePost(k: Kit, m: Instance, cf: CFrame, tall: number)
	k.part(m, "GateFoot", Vector3.new(5.6, 1.6, 5.6), cf * CFrame.new(0, 0.8, 0), DARK, { Material = M.Concrete })
	k.part(m, "GatePost", Vector3.new(3.8, tall, 3.8), cf * CFrame.new(0, tall / 2, 0), BLUE, { Material = M.Metal, CastShadow = true })
	for _, y in { 2.2, 8, 14 } do
		k.part(m, "GateBand", Vector3.new(4.3, 0.7, 4.3), cf * CFrame.new(0, y, 0), GOLD, soft({ Material = M.Metal }))
	end
	-- A panel of light down the outside and the inside.
	for _, s in { -1, 1 } do
		k.part(m, "GatePanel", Vector3.new(1.3, 4.4, 0.3), cf * CFrame.new(0, 11, s * 1.9), "#ffd98a", soft({ Material = M.Neon }))
	end
	k.part(m, "GateCap", Vector3.new(5, 0.8, 5), cf * CFrame.new(0, tall + 0.3, 0), GOLD, { Material = M.Metal })
	k.part(m, "GateCap", Vector3.new(3.4, 0.8, 3.4), cf * CFrame.new(0, tall + 1.1, 0), GOLD, { Material = M.Metal })
	ball(k, m, "GateOrb", 2.8, cf * CFrame.new(0, tall + 2.7, 0), "#ffd98a", { Material = M.Neon })
end

-- A gold frame and a row of bulbs round a gate's beam. cf: the beam's middle; w, h: its size.
function MeetLot.marquee(k: Kit, m: Instance, cf: CFrame, w: number, h: number)
	for _, s in { -1, 1 } do
		k.part(m, "BeamTrim", Vector3.new(w, 0.5, 2.6), cf * CFrame.new(0, s * (h / 2 + 0.2), 0), GOLD, soft({ Material = M.Metal }))
	end
	local n = math.floor(w / 3)
	for _, front in { -1, 1 } do
		for i = 1, n do
			ball(k, m, "Bulb", 0.7, cf * CFrame.new((i - (n + 1) / 2) * (w - 2) / n, h / 2 + 0.75, front * 0.9), "#fff3c4", { Material = M.Neon })
		end
	end
end

-- A lamp post: a turned foot, a shaft, an arm in over the lot and a coloured lantern. cf: its foot,
-- -Z toward the lot. Returns the lantern.
function MeetLot.lamp(k: Kit, m: Instance, cf: CFrame, color: string): Part
	local metal = { Material = M.Metal }
	drum(k, m, "LampFoot", 3, 1, cf * CFrame.new(0, 0.5, 0), DARK, metal)
	drum(k, m, "LampFoot", 2.2, 1, cf * CFrame.new(0, 1.4, 0), DARK, soft(metal))
	drum(k, m, "LampPost", 1.1, 20, cf * CFrame.new(0, 10, 0), DARK, metal)
	drum(k, m, "LampRing", 1.6, 0.4, cf * CFrame.new(0, 16, 0), GOLD, soft(metal))
	drum(k, m, "LampCollar", 2.4, 0.4, cf * CFrame.new(0, 20, 0), GOLD, soft(metal))
	local lantern = ball(k, m, "Lantern", 3, cf * CFrame.new(0, 21.5, 0), color, { Material = M.Neon })
	drum(k, m, "LampCap", 2.4, 0.5, cf * CFrame.new(0, 22.95, 0), DARK, soft(metal))
	return lantern
end

-- A feather flag: a sprung pole and a tall curved sail in three widths.
local function feather(k: Kit, m: Instance, cf: CFrame, color: string, trim: string)
	drum(k, m, "FlagFoot", 2.2, 0.6, cf * CFrame.new(0, 0.3, 0), DARK, { Material = M.Metal })
	drum(k, m, "FlagPole", 0.35, 15, cf * CFrame.new(0, 7.5, 0), STEEL, soft({ Material = M.Metal }))
	-- A band at the foot, the sail, a stripe down its free edge, and a top that slopes to the pole.
	local cloth = soft({ Material = M.Fabric })
	k.part(m, "FlagSail", Vector3.new(3, 1.6, 0.14), cf * CFrame.new(1.65, 3.2, 0), trim, cloth)
	k.part(m, "FlagSail", Vector3.new(2.5, 8, 0.14), cf * CFrame.new(1.4, 8, 0), color, cloth)
	k.part(m, "FlagSail", Vector3.new(0.5, 8, 0.14), cf * CFrame.new(2.9, 8, 0), trim, cloth)
	local top = Instance.new("WedgePart")
	top.Name = "FlagSail"
	top.Anchored, top.CanCollide, top.CanQuery, top.CanTouch, top.CastShadow = true, false, false, false, false
	top.Size = Vector3.new(0.14, 2.6, 3)
	top.CFrame = cf * CFrame.new(1.65, 13.3, 0) * CFrame.Angles(0, -math.pi / 2, 0)
	top.Color = Color3.fromHex(color)
	top.Material = M.Fabric
	top.Parent = m
end

local function planter(k: Kit, m: Instance, cf: CFrame, winter: boolean)
	k.part(m, "Planter", Vector3.new(8, 1.8, 3), cf * CFrame.new(0, 0.9, 0), "#8a5a3a", { Material = M.WoodPlanks })
	for _, y in { 0.2, 1.75 } do
		k.part(m, "PlanterRim", Vector3.new(8.4, 0.35, 3.4), cf * CFrame.new(0, y, 0), "#5f3d27", soft({ Material = M.Wood }))
	end
	for s = -1, 1 do
		ball(k, m, "Shrub", 2.7 - math.abs(s) * 0.3, cf * CFrame.new(s * 2.5, 2.7, 0), if winter then "#3e6b4a" else "#4f9a3e", { Material = M.Grass })
		ball(k, m, "ShrubTop", 1.9 - math.abs(s) * 0.2, cf * CFrame.new(s * 2.5, 3.4, 0.1), if winter then "#f4f8fb" else "#69b552", { Material = if winter then M.Snow else M.Grass })
	end
end

local function tyres(k: Kit, m: Instance, cf: CFrame, high: number, band: string)
	for t = 0, high - 1 do
		local at = cf * CFrame.new(math.sin(t * 2.3) * 0.12, 0.6 + t * 1.16, math.cos(t * 1.7) * 0.12)
		drum(k, m, "Tyre", 3.4, 1.12, at, "#23262b", { Material = M.Rubber })
		drum(k, m, "TyreBand", 3.5, 0.3, at, band, soft())
		drum(k, m, "TyreRim", 1.9, 1.2, at, "#aab4bd", soft({ Material = M.Metal }))
	end
end

-- The burger truck, its hatch open toward -Z.
local function truck(k: Kit, m: Instance, cf: CFrame)
	local metal = { Material = M.Metal }
	k.part(m, "TruckPad", Vector3.new(26, 0.5, 18), cf * CFrame.new(0, 0, -3), "#8b929b", { Material = M.Concrete })
	local at = cf * CFrame.new(0, 0.25, 0)
	k.part(m, "TruckChassis", Vector3.new(20, 1, 7), at * CFrame.new(0, 1.7, 0), DARK, metal)
	-- The box: a sill, the wall under the hatch, the ends, the back and the roof, open at the hatch.
	k.part(m, "TruckBody", Vector3.new(15, 3.4, 7.6), at * CFrame.new(-2.2, 3.9, 0), RED, { CastShadow = true })
	k.part(m, "TruckBody", Vector3.new(15, 4.2, 0.5), at * CFrame.new(-2.2, 7.7, 3.55), RED)
	for _, x in { -9.1, 4.7 } do
		k.part(m, "TruckBody", Vector3.new(1.2, 4.2, 7.6), at * CFrame.new(x, 7.7, 0), RED)
	end
	k.part(m, "TruckRoof", Vector3.new(15.6, 0.7, 8.2), at * CFrame.new(-2.2, 10.1, 0), CREAM, { CastShadow = true })
	k.part(m, "TruckStripe", Vector3.new(15.1, 0.7, 7.75), at * CFrame.new(-2.2, 3.1, 0), GOLD, soft())
	-- Inside: a lit back wall, the grill with its hood, a shelf of buns and sauces.
	k.part(m, "TruckInside", Vector3.new(12.4, 4, 0.3), at * CFrame.new(-2.2, 7.6, 3.1), "#ffe3b0", soft())
	k.part(m, "Grill", Vector3.new(4.4, 0.8, 2.6), at * CFrame.new(-5, 6, 1.4), STEEL, soft(metal))
	k.part(m, "GrillHood", Vector3.new(4.8, 1, 2.4), at * CFrame.new(-5, 9, 1.8), STEEL, soft(metal))
	for b = 0, 3 do
		drum(k, m, "Patty", 0.8, 0.25, at * CFrame.new(-6.4 + b * 0.95, 6.5, 1), "#6b3d22", soft())
	end
	k.part(m, "Shelf", Vector3.new(6, 0.2, 1.2), at * CFrame.new(0.4, 7.6, 2.4), "#c9d1d8", soft(metal))
	for b = 0, 4 do
		if b % 2 == 0 then
			ball(k, m, "Bun", 0.95, at * CFrame.new(-1.8 + b * 1.1, 8.1, 2.4), "#d9963f")
		else
			drum(k, m, "Sauce", 0.5, 1.1, at * CFrame.new(-1.8 + b * 1.1, 8.25, 2.4), if b == 1 then "#d32f2f" else "#fbc02d", soft())
		end
	end
	k.part(m, "TruckLight", Vector3.new(11, 0.25, 0.5), at * CFrame.new(-2.2, 9.65, -2.6), "#fff0c9", soft({ Material = M.Neon }))
	-- The counter, and the awning over it in stripes.
	k.part(m, "Counter", Vector3.new(13, 0.35, 1.9), at * CFrame.new(-2.2, 5.7, -4.4), "#e8edf1", metal)
	for s = 0, 7 do
		k.part(m, "Awning", Vector3.new(1.64, 0.25, 4.6), at * CFrame.new(-7.9 + s * 1.63, 9.7, -5.7) * CFrame.Angles(math.rad(-14), 0, 0), if s % 2 == 0 then RED else "#ffffff", soft({ Material = M.Fabric }))
	end
	for _, x in { -8.4, 4 } do
		bar(k, m, "AwningArm", (at * CFrame.new(x, 7.4, -3.8)).Position, (at * CFrame.new(x, 9.1, -7.6)).Position, 0.2, STEEL, metal)
	end
	-- The cab: its nose, screen, lamps and bumper.
	k.part(m, "Cab", Vector3.new(4.6, 3.2, 7.4), at * CFrame.new(7.6, 3.8, 0), CREAM, { CastShadow = true })
	k.part(m, "Cab", Vector3.new(3, 3.4, 7), at * CFrame.new(6.8, 7, 0), CREAM)
	k.part(m, "CabGlass", Vector3.new(0.3, 2.5, 6.2), at * CFrame.new(8.35, 7, 0), "#2f4a5e", soft({ Material = M.Glass }))
	for _, z in { -1, 1 } do
		k.part(m, "CabGlass", Vector3.new(2, 2.2, 0.3), at * CFrame.new(6.8, 7, z * 3.45), "#2f4a5e", soft({ Material = M.Glass }))
		drum(k, m, "Headlamp", 1.1, 0.4, at * CFrame.new(9.95, 3.8, z * 2.6) * CFrame.Angles(0, 0, math.pi / 2), "#fff6d8", soft({ Material = M.Neon }))
		for _, x in { -6.6, 7 } do
			local wheel = at * CFrame.new(x, 1.55, z * 3.4) * CFrame.Angles(math.pi / 2, 0, 0)
			drum(k, m, "Wheel", 3.2, 1.2, wheel, "#23262b", { Material = M.Rubber })
			drum(k, m, "Hub", 1.7, 1.3, wheel, "#c9d1d8", soft(metal))
		end
	end
	k.part(m, "Bumper", Vector3.new(0.8, 0.9, 7.8), at * CFrame.new(10.1, 2, 0), STEEL, metal)
	k.part(m, "CabGrille", Vector3.new(0.3, 1.1, 3.4), at * CFrame.new(9.95, 3.8, 0), DARK, soft(metal))
	-- The sign on the roof, a giant burger beside it, and the menu board by the counter.
	local sign = k.part(m, "TruckSign", Vector3.new(10.5, 2.6, 0.6), at * CFrame.new(-3.6, 11.9, -3.2) * CFrame.Angles(0, math.pi, 0), INK)
	k.words(sign, "BURNOUT BURGERS", "#ffd23f", 24)
	k.part(m, "SignTrim", Vector3.new(11.1, 3.2, 0.4), at * CFrame.new(-3.6, 11.9, -3), GOLD, soft(metal))
	for _, l in { { 3.6, 0.8, "#d9963f", 10.9 }, { 3.9, 0.35, "#6fbf4a", 11.5 }, { 3.6, 0.6, "#6b3d22", 11.95 }, { 3.8, 0.25, "#fbc02d", 12.4 }, { 3.7, 0.3, "#d84a3a", 12.65 } } do
		drum(k, m, "BigBurger", l[1], l[2], at * CFrame.new(3.4, l[4], -1), l[3], soft())
	end
	local bun = k.part(m, "BigBurger", Vector3.new(3.8, 2.6, 3.8), at * CFrame.new(3.4, 12.8, -1), "#d9963f", soft())
	local dome = Instance.new("SpecialMesh")
	dome.MeshType = Enum.MeshType.Sphere
	dome.Parent = bun
	local menu = k.part(m, "MenuBoard", Vector3.new(3.4, 4.6, 0.4), cf * CFrame.new(8.6, 3, -7.6) * CFrame.Angles(math.rad(8), math.pi + 0.35, 0), "#27313b", { Material = M.Wood })
	k.words(menu, "BURGERS\nFRIES\nSHAKES", "#ffffff", 20)
	-- Two tall tables to stand and eat at.
	for _, t in { { -8.6, -8.4 }, { 1.6, -9.6 } } do
		local tab = cf * CFrame.new(t[1], 0.25, t[2])
		drum(k, m, "TableFoot", 2, 0.3, tab * CFrame.new(0, 0.15, 0), DARK, metal)
		drum(k, m, "TablePole", 0.4, 3.4, tab * CFrame.new(0, 1.8, 0), STEEL, metal)
		drum(k, m, "TableTop", 3.4, 0.3, tab * CFrame.new(0, 3.6, 0), RED, metal)
		drum(k, m, "Shake", 0.6, 1.1, tab * CFrame.new(0.7, 4.3, 0.3), "#ffb3c7", soft())
		ball(k, m, "Bun", 1, tab * CFrame.new(-0.6, 4, -0.3), "#d9963f")
	end
end

-- The pit crew's tent: a peaked canopy on four legs over a tool chest, tyre rack and workbench.
local function tent(k: Kit, m: Instance, cf: CFrame)
	local metal = { Material = M.Metal }
	k.part(m, "TentPad", Vector3.new(22, 0.5, 16), cf, "#8b929b", { Material = M.Concrete })
	local at = cf * CFrame.new(0, 0.25, 0)
	for _, x in { -9.4, 9.4 } do
		for _, z in { -6.4, 6.4 } do
			drum(k, m, "TentLeg", 0.6, 9, at * CFrame.new(x, 4.5, z), "#e8edf1", metal)
			k.part(m, "TentFoot", Vector3.new(1.6, 0.4, 1.6), at * CFrame.new(x, 0.2, z), DARK, metal)
		end
	end
	-- The roof: two slopes in stripes, a valance of flaps along each eave, and a gable at each end.
	local rise, half = 3.4, 7.4
	local slope = math.sqrt(rise * rise + half * half)
	for _, s in { -1, 1 } do
		for b = 0, 7 do
			local color = if b % 2 == 0 then BLUE else "#ffffff"
			k.part(m, "TentRoof", Vector3.new(2.6, 0.3, slope), at * CFrame.new(-9.1 + b * 2.6, 9 + rise / 2, s * half / 2) * CFrame.Angles(s * math.atan2(rise, half), 0, 0), color, soft({ Material = M.Fabric, CastShadow = true }))
			k.part(m, "TentFlap", Vector3.new(2.6, 1.3, 0.2), at * CFrame.new(-9.1 + b * 2.6, 8.45, s * (half + 0.05)), color, soft({ Material = M.Fabric }))
		end
	end
	bar(k, m, "TentRidge", (at * CFrame.new(-10.5, 12.45, 0)).Position, (at * CFrame.new(10.5, 12.45, 0)).Position, 0.5, GOLD, metal)
	local sign = k.part(m, "TentSign", Vector3.new(12, 2.4, 0.5), at * CFrame.new(0, 10.4, -8) * CFrame.Angles(0, math.pi, 0), INK)
	k.words(sign, "PIT CREW", "#ffd23f", 24)
	-- The tool chest: drawers with handles, on castors, a vice and a toolbox on top.
	local chest = at * CFrame.new(-5.6, 0, 4)
	k.part(m, "Chest", Vector3.new(6, 4.4, 2.4), chest * CFrame.new(0, 2.7, 0), RED, metal)
	for d = 0, 3 do
		k.part(m, "Drawer", Vector3.new(5.5, 0.85, 0.2), chest * CFrame.new(0, 1.15 + d * 1.02, -1.25), "#c92a40", soft(metal))
		k.part(m, "DrawerPull", Vector3.new(4.4, 0.16, 0.2), chest * CFrame.new(0, 1.4 + d * 1.02, -1.4), "#e8edf1", soft(metal))
	end
	k.part(m, "ChestTop", Vector3.new(6.3, 0.3, 2.7), chest * CFrame.new(0, 5.05, 0), DARK, soft({ Material = M.Rubber }))
	k.part(m, "Toolbox", Vector3.new(2.4, 1.1, 1.3), chest * CFrame.new(-1.4, 5.75, 0), GOLD, soft(metal))
	k.part(m, "ToolboxGrip", Vector3.new(1.3, 0.2, 0.25), chest * CFrame.new(-1.4, 6.45, 0), DARK, soft(metal))
	-- The workbench with a wheel lying on it.
	local bench = at * CFrame.new(5.2, 0, 4)
	k.part(m, "Bench", Vector3.new(7, 0.5, 2.8), bench * CFrame.new(0, 3.4, 0), "#9c6b3f", { Material = M.WoodPlanks })
	for _, x in { -3, 3 } do
		k.part(m, "BenchLeg", Vector3.new(0.5, 3.2, 2.4), bench * CFrame.new(x, 1.6, 0), STEEL, metal)
	end
	drum(k, m, "Tyre", 2.8, 1, bench * CFrame.new(1.4, 4.15, 0), "#23262b", soft({ Material = M.Rubber }))
	drum(k, m, "TyreRim", 1.7, 1.1, bench * CFrame.new(1.4, 4.15, 0), GOLD, soft(metal))
	for c, color in { RED, "#2f6fe4", "#4caf50" } do
		drum(k, m, "SprayCan", 0.5, 1.1, bench * CFrame.new(-3 + c * 0.7, 4.2, 0.4), color, soft(metal))
	end
	tyres(k, m, at * CFrame.new(-1.2, 0, 4.6), 3, "#ffffff")
	tyres(k, m, at * CFrame.new(-7.6, 0, -4), 2, RED)
end

-- A stand of four benches to watch the show from, rails and steps, its people's side toward -Z.
local function stand(k: Kit, m: Instance, cf: CFrame, winter: boolean)
	local wide = 30
	k.part(m, "StandPad", Vector3.new(wide + 4, 0.5, 15), cf, "#8b929b", { Material = M.Concrete })
	for r = 0, 3 do
		local z, y = -4.6 + r * 3, 0.25 + r * 1.7
		k.part(m, "StandStep", Vector3.new(wide, 0.35, 3), cf * CFrame.new(0, y + 0.5, z), "#a9b3bc", { Material = M.DiamondPlate })
		k.part(m, "StandRiser", Vector3.new(wide, y + 0.4, 0.3), cf * CFrame.new(0, (y + 0.4) / 2, z - 1.4), BLUE, { Material = M.Metal })
		for s = -1, 1 do
			k.part(m, "StandSeat", Vector3.new(wide / 3 - 0.8, 0.4, 1.4), cf * CFrame.new(s * wide / 3, y + 2.1, z + 0.5), if (r + s) % 2 == 0 then RED else GOLD, { Material = M.SmoothPlastic })
			for _, x in { -3.4, 3.4 } do
				k.part(m, "SeatLeg", Vector3.new(0.4, 1.3, 1), cf * CFrame.new(s * wide / 3 + x, y + 1.3, z + 0.5), DARK, soft({ Material = M.Metal }))
			end
		end
	end
	-- The rail round the back and down the sides.
	local top = 0.25 + 3 * 1.7 + 4.4
	for i = 0, 6 do
		k.part(m, "RailPost", Vector3.new(0.35, top, 0.35), cf * CFrame.new(-wide / 2 + i * wide / 6, top / 2, 6), STEEL, { Material = M.Metal })
	end
	for _, d in { 0, 1.6 } do
		k.part(m, "Rail", Vector3.new(wide, 0.3, 0.3), cf * CFrame.new(0, top - d, 6), STEEL, { Material = M.Metal })
		for _, s in { -1, 1 } do
			bar(k, m, "Rail", (cf * CFrame.new(s * wide / 2, top - d, 6)).Position, (cf * CFrame.new(s * wide / 2, 4.4 - d, -5.6)).Position, 0.3, STEEL, { Material = M.Metal })
		end
	end
	for _, s in { -1, 1 } do
		k.part(m, "RailPost", Vector3.new(0.35, 4.4, 0.35), cf * CFrame.new(s * wide / 2, 2.2, -5.6), STEEL, { Material = M.Metal })
	end
	if winter then
		k.part(m, "StandSnow", Vector3.new(wide - 1, 0.25, 0.7), cf * CFrame.new(0, 0.25 + 3 * 1.7 + 0.78, 5.4), "#f4f8fb", soft({ Material = M.Snow }))
	end
end

-- Everything round the far half of the lot (away from the hub and the road in), and on its ring.
-- centre: the lot's middle on its paving; r: its radius; toHub: the way to the hub.
function MeetLot.dress(k: Kit, m: Instance, centre: Vector3, r: number, toHub: Vector3, winter: boolean)
	local away = math.atan2(-toHub.Z, -toHub.X)
	-- A frame at angle a (from straight away from the hub) and d studs out, its front to the stage.
	local function at(a: number, d: number): CFrame
		local g = away + math.rad(a)
		local p = centre + Vector3.new(math.cos(g) * d, 0, math.sin(g) * d)
		return CFrame.lookAt(p, centre)
	end
	truck(k, m, at(-46, r + 12))
	stand(k, m, at(0, r + 11), winter)
	tent(k, m, at(46, r + 11))
	local colors = { { RED, "#ffffff" }, { "#2fb5ff", "#ffffff" }, { GOLD, INK }, { "#ff3b8d", "#ffffff" } }
	for i, a in { -92, -70, -24, 24, 70, 92 } do
		feather(k, m, at(a, r + 3), colors[i % 4 + 1][1], colors[i % 4 + 1][2])
	end
	for _, a in { -81, -62, 62, 81 } do
		planter(k, m, at(a, r + 4), winter)
	end
	for i, a in { -30, 30, -100, 100 } do
		tyres(k, m, at(a, r + 3), if i > 2 then 2 else 3, if i % 2 == 0 then RED else "#ffffff")
		tyres(k, m, at(a + 2, r + 3.4), if i > 2 then 1 else 2, "#ffffff")
	end
end

return MeetLot
