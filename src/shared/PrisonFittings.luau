--!strict
-- What Blackgull's rooms are fitted out with (shared/PrisonInsides, shared/PrisonDeep): windows seen
-- from inside, boards and clocks on the walls, desks, cabinets, a wheelchair, tyres. Each is built
-- about its own middle, its front to +v, and placed in the room's frame by `turn`. Plain arithmetic.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Kit = shared("PrisonKit")

local Fit = {}

type Piece = { [string]: any }
type Out = { Piece }

local box, post, rod = Kit.box, Kit.post, Kit.rod
local HALF_PI = math.pi / 2
local IRON, STEEL = Kit.IRON, Kit.STEEL
local PAPER = "#c4b793"
local WOOD, WOOD_D = "#8a6440", "#5f452e"
local BRASS = "#c9a24a"

-- A shell's ground-floor windows as they're seen from indoors, on the inner face of its walls: the
-- night outside, bars, a stone reveal and sill. keep(side, u, v) says which are wanted; curtains: their
-- cloth's colour, if they have any.
function Fit.windows(out: Out, b: any, sides: { string }, keep: ((string, number, number) -> boolean)?, curtains: string?)
	for _, side in sides do
		local put = Kit.face(out, b.u, b.v, b.w / 2 - 2, b.d / 2 - 2, side)
		for _, q in Kit.windowSpots(b, side) do
			if q.floor > 0 then
				continue
			end
			local w, h, a, y = b.win[1], b.win[2], q.a, q.y
			local at = put("InnerReveal", "Block", a, y, -0.34, w + 1, h + 1, 0.24, "#8f8b7c", "Concrete")
			if keep and not keep(side, at.u, at.v) then
				table.remove(out)
				continue
			end
			put("InnerPane", "Block", a, y, -0.44, w, h, 0.2, "#4f7088", "Neon", { t = 0.1 })
			for k = 1, 3 do
				put("InnerBar", "Block", a - w / 2 + w * k / 4, y, -0.62, 0.3, h, 0.24, IRON, "Metal")
			end
			put("InnerRail", "Block", a, y + h * 0.18, -0.64, w, 0.26, 0.2, IRON, "Metal")
			put("InnerSill", "Block", a, y - h / 2 - 0.5, -0.75, w + 1.8, 0.5, 1, Kit.CAP, "Concrete")
			if curtains then
				put("CurtainPole", "Block", a, y + h / 2 + 1, -1, w + 1.2, 0.3, 0.3, BRASS, "Metal")
				for _, s in { -1, 1 } do
					for k = 0, 1 do
						put("Drape", "Block", a + s * (w / 2 - 0.2 + k * 0.55), y - 0.3, -0.9 - (k % 2) * 0.2, 0.6, h + 2.4, 0.4, curtains, "Fabric")
					end
					put("DrapeTie", "Block", a + s * (w / 2 + 0.08), y - 1.6, -0.95, 1.24, 0.4, 0.75, BRASS, "Fabric")
				end
			end
		end
	end
end

-- A round clock on a wall, its hands at (hour, minute).
function Fit.clock(out: Out, u: number, y: number, v: number, turn: number, hour: number, minute: number)
	local list: Out = {}
	box(list, "ClockRim", "Cylinder", 0, y, 0, 0.5, 3.6, 3.6, IRON, "Metal", { ry = HALF_PI })
	box(list, "ClockFace", "Cylinder", 0, y, 0.16, 0.3, 3.1, 3.1, PAPER, "SmoothPlastic", { ry = HALF_PI })
	for k = 0, 11 do
		local a = k / 12 * math.pi * 2
		box(list, "ClockHour", "Block", math.sin(a) * 1.26, y + math.cos(a) * 1.26, 0.33, 0.14, if k % 3 == 0 then 0.42 else 0.24, 0.05, "#1d2530", "SmoothPlastic", { lod = "fine", rz = -a })
	end
	for _, q in { { (hour + minute / 60) / 12, 0.8, 0.2 }, { minute / 60, 1.15, 0.13 } } do
		local a = q[1] * math.pi * 2
		box(list, "ClockHand", "Block", math.sin(a) * q[2] / 2, y + math.cos(a) * q[2] / 2, 0.37, q[3], q[2], 0.06, "#1d2530", "SmoothPlastic", { rz = -a })
	end
	Kit.place(out, list, u, v, turn)
end

-- A steel filing cabinet of four drawers.
function Fit.cabinet(out: Out, u: number, y: number, v: number, turn: number, c: string)
	local list: Out = {}
	box(list, "FileCabinet", "Block", 0, y + 3.6, 0, 3.4, 7.2, 3.6, c, "Metal", { solid = true })
	for k = 0, 3 do
		box(list, "FileDrawer", "Block", 0, y + 0.95 + k * 1.76, 1.84, 3, 1.56, 0.16, c, "Metal")
		box(list, "FileLabel", "Block", 0, y + 1.28 + k * 1.76, 1.95, 1, 0.42, 0.08, PAPER, "SmoothPlastic", { lod = "fine" })
		box(list, "FileHandle", "Block", 0, y + 0.72 + k * 1.76, 2, 1.1, 0.2, 0.24, STEEL, "Metal")
	end
	Kit.place(out, list, u, v, turn)
end

-- A steel desk with drawers either side and an apron; its chair is apart. `top` its colour.
function Fit.desk(out: Out, u: number, y: number, v: number, turn: number, w: number, c: string, top: string)
	local list: Out = {}
	box(list, "DeskTop", "Block", 0, y + 3.3, 0, w, 0.45, 5, top, "Wood", { solid = true })
	box(list, "DeskEdge", "Block", 0, y + 3.05, 0, w + 0.24, 0.3, 5.24, IRON, "Metal")
	for _, s in { -1, 1 } do
		box(list, "DeskPedestal", "Block", s * (w / 2 - 1.5), y + 1.5, 0, 2.7, 3, 4.4, c, "Metal", { solid = true })
		for k = 0, 2 do
			box(list, "DeskDrawer", "Block", s * (w / 2 - 1.5), y + 0.55 + k * 0.95, -2.25, 2.4, 0.82, 0.14, c, "Metal")
			box(list, "DeskPull", "Block", s * (w / 2 - 1.5), y + 0.65 + k * 0.95, -2.38, 0.8, 0.16, 0.16, STEEL, "Metal", { lod = "fine" })
		end
	end
	box(list, "DeskApron", "Block", 0, y + 1.8, 1.9, w - 5.6, 2.2, 0.2, c, "Metal")
	Kit.place(out, list, u, v, turn)
end

-- A tyre lying flat (or standing on its tread, `up`), its middle at (u, y, v): tread, rounded
-- shoulders and the hole through it.
function Fit.tyre(out: Out, u: number, y: number, v: number, dia: number, w: number, up: number?, lod: string?)
	local ry, rz = up or 0, if up then 0 else HALF_PI
	for _, q in { { "TyreTread", w * 0.62, dia, "#262a2d" }, { "TyreShoulder", w * 0.86, dia * 0.95, "#1f2326" }, { "TyreWall", w, dia * 0.86, "#2c3134" }, { "TyreBead", w + 0.04, dia * 0.6, "#1a1d20" }, { "TyreHole", w + 0.08, dia * 0.52, "#0d0f11" } } do
		box(out, q[1] :: string, "Cylinder", u, y, v, q[2] :: number, q[3] :: number, q[3] :: number, q[4] :: string, "SmoothPlastic", { lod = if lod == "near" and q[1] == "TyreTread" then "both" else lod, ry = ry, rz = rz })
	end
end

-- A folding screen of three cloth panels in steel frames.
function Fit.screen(out: Out, u: number, y: number, v: number, turn: number)
	local list: Out = {}
	for k = -1, 1 do
		local a = k * 3.5
		local ry = if k == 0 then 0 else -k * 0.35
		local o = if k == 0 then 0 else 0.62
		box(list, "ScreenCloth", "Block", a, y + 4.1, o, 3.2, 5.8, 0.12, "#bfe0d8", "Fabric", { ry = ry })
		for _, h in { 1.1, 7.1 } do
			box(list, "ScreenRail", "Block", a, y + h, o, 3.4, 0.24, 0.24, "#dfe6e6", "Metal", { ry = ry })
		end
	end
	for _, q in { { -5.2, 1.2 }, { -1.75, 0 }, { 1.75, 0 }, { 5.2, 1.2 } } do
		post(list, "ScreenPost", q[1], y + 0.3, q[2], 7, 0.26, "#dfe6e6", "Metal")
		box(list, "ScreenCastor", "Ball", q[1], y + 0.25, q[2], 0.5, 0.5, 0.5, IRON, "SmoothPlastic", { lod = "fine" })
	end
	Kit.place(out, list, u, v, turn)
end

-- An old wheelchair.
function Fit.wheelchair(out: Out, u: number, y: number, v: number, turn: number)
	local list: Out = {}
	box(list, "ChairSling", "Block", 0, y + 2.2, 0, 2.5, 0.24, 2.4, "#3f6a58", "Leather")
	box(list, "ChairSling", "Block", 0, y + 3.7, -1.25, 2.5, 2.4, 0.22, "#3f6a58", "Leather", { rx = -0.12 })
	for _, s in { -1, 1 } do
		box(list, "WheelTyre", "Cylinder", s * 1.6, y + 1.7, -0.6, 0.26, 3.4, 3.4, "#22262a", "SmoothPlastic")
		box(list, "WheelDisc", "Cylinder", s * 1.6, y + 1.7, -0.6, 0.3, 2.9, 2.9, "#aab4ba", "Metal")
		box(list, "WheelHub", "Cylinder", s * 1.66, y + 1.7, -0.6, 0.4, 0.6, 0.6, IRON, "Metal", { lod = "fine" })
		for k = 0, 2 do
			box(list, "WheelSpoke", "Block", s * 1.78, y + 1.7, -0.6, 0.06, 2.8, 0.12, "#5b656d", "Metal", { lod = "fine", rx = k * math.pi / 3 })
		end
		box(list, "WheelTyre", "Cylinder", s * 1.2, y + 0.5, 1.6, 0.24, 1, 1, "#22262a", "SmoothPlastic")
		rod(list, "ChairFrame", { s * 1.3, y + 1, 1.6 }, { s * 1.3, y + 3.2, 1 }, 0.2, STEEL, "Metal")
		rod(list, "ChairFrame", { s * 1.3, y + 3.2, 1 }, { s * 1.3, y + 3.2, -1.2 }, 0.2, STEEL, "Metal")
		rod(list, "ChairFrame", { s * 1.3, y + 1.4, -1 }, { s * 1.3, y + 5, -1.5 }, 0.2, STEEL, "Metal")
		rod(list, "ChairHandle", { s * 1.3, y + 5, -1.5 }, { s * 1.3, y + 5, -2.3 }, 0.3, "#22262a", "SmoothPlastic")
		box(list, "ChairArm", "Block", s * 1.3, y + 3.4, -0.1, 0.4, 0.2, 2, "#22262a", "Leather")
		box(list, "FootPlate", "Block", s * 0.7, y + 0.5, 2.3, 1, 0.14, 0.8, STEEL, "Metal", { rx = 0.2 })
		rod(list, "ChairFrame", { s * 1.2, y + 2.2, 1.2 }, { s * 0.9, y + 0.6, 2.2 }, 0.18, STEEL, "Metal")
	end
	Kit.place(out, list, u, v, turn)
end

-- A teaching skeleton on its stand, who's been waiting a while (a prisoner's cap on).
function Fit.skeleton(out: Out, u: number, y: number, v: number, turn: number)
	local list: Out = {}
	local BONE = "#d8cfb0"
	post(list, "SkeletonFoot", 0, y, -0.6, 0.3, 2.6, IRON, "Metal")
	post(list, "SkeletonStand", 0, y + 0.3, -0.6, 8, 0.24, IRON, "Metal")
	box(list, "SkeletonSkull", "Egg", 0, y + 7.9, 0, 1.3, 1.5, 1.5, BONE, "SmoothPlastic")
	box(list, "SkeletonJaw", "Block", 0, y + 7.15, 0.25, 0.8, 0.4, 0.8, BONE, "SmoothPlastic")
	box(list, "SkeletonNose", "Block", 0, y + 7.65, 0.73, 0.16, 0.2, 0.1, "#2a2620", "SmoothPlastic", { lod = "fine" })
	box(list, "SkeletonCap", "Cylinder", 0, y + 8.6, -0.05, 0.7, 1.5, 1.5, "#ece8dc", "Fabric", { rz = HALF_PI })
	box(list, "SkeletonCapBand", "Cylinder", 0, y + 8.5, -0.05, 0.24, 1.54, 1.54, "#22262b", "Fabric", { rz = HALF_PI })
	post(list, "SkeletonSpine", 0, y + 3.9, 0, 3, 0.34, BONE, "SmoothPlastic")
	for k = 0, 3 do
		box(list, "SkeletonRib", "Block", 0, y + 5 + k * 0.42, 0.12, 1.9 - math.abs(k - 1.6) * 0.24, 0.18, 1.1, BONE, "SmoothPlastic")
	end
	box(list, "SkeletonShoulder", "Block", 0, y + 6.66, 0, 2.5, 0.24, 0.4, BONE, "SmoothPlastic")
	box(list, "SkeletonHip", "Block", 0, y + 3.9, 0, 1.6, 0.6, 0.8, BONE, "SmoothPlastic")
	for _, s in { -1, 1 } do
		box(list, "SkeletonEye", "Ball", s * 0.3, y + 8, 0.62, 0.36, 0.36, 0.36, "#2a2620", "SmoothPlastic")
		rod(list, "SkeletonArm", { s * 1.2, y + 6.6, 0 }, { s * 1.5, y + 4.9, 0 }, 0.26, BONE, "SmoothPlastic")
		rod(list, "SkeletonArm", { s * 1.5, y + 4.9, 0 }, { s * 1.4, y + 3.4, 0.5 }, 0.22, BONE, "SmoothPlastic")
		box(list, "SkeletonHand", "Block", s * 1.4, y + 3.1, 0.55, 0.36, 0.6, 0.2, BONE, "SmoothPlastic", { lod = "fine" })
		rod(list, "SkeletonLeg", { s * 0.55, y + 3.8, 0 }, { s * 0.6, y + 2.1, 0.1 }, 0.3, BONE, "SmoothPlastic")
		rod(list, "SkeletonLeg", { s * 0.6, y + 2.1, 0.1 }, { s * 0.6, y + 0.6, 0 }, 0.26, BONE, "SmoothPlastic")
		box(list, "SkeletonFootBone", "Block", s * 0.6, y + 0.5, 0.35, 0.4, 0.2, 1, BONE, "SmoothPlastic", { lod = "fine" })
	end
	Kit.place(out, list, u, v, turn)
end

-- A washbasin on a wall, with a mirror over it.
function Fit.basin(out: Out, u: number, y: number, v: number, turn: number)
	local list: Out = {}
	box(list, "BasinBowl", "Block", 0, y + 3.3, 1.3, 3.4, 1.1, 2.6, "#e2e4de", "SmoothPlastic")
	box(list, "BasinWater", "Block", 0, y + 3.82, 1.4, 2.6, 0.1, 1.7, "#8fa9b0", "SmoothPlastic")
	box(list, "BasinPedestal", "Block", 0, y + 1.4, 0.8, 1, 2.8, 1, "#e2e4de", "SmoothPlastic")
	for _, s in { -1, 1 } do
		box(list, "BasinTap", "Block", s * 0.7, y + 4.2, 0.4, 0.24, 0.7, 0.6, STEEL, "Metal")
	end
	box(list, "MirrorFrame", "Block", 0, y + 7.6, 0.14, 3.6, 4.6, 0.28, STEEL, "Metal")
	box(list, "Mirror", "Block", 0, y + 7.6, 0.24, 3.1, 4.1, 0.2, "#a9c4cc", "SmoothPlastic")
	box(list, "MirrorShine", "Block", -0.5, y + 7.9, 0.36, 0.3, 3, 0.04, "#d6e6ea", "SmoothPlastic", { lod = "fine", rz = -0.5 })
	Kit.place(out, list, u, v, turn)
end

-- A bucket on wheels with a mop in it.
function Fit.mop(out: Out, u: number, y: number, v: number, turn: number)
	local list: Out = {}
	box(list, "MopBucket", "Block", 0, y + 1.3, 0, 2.4, 1.8, 1.7, "#d9b23a", "SmoothPlastic")
	box(list, "MopWater", "Block", 0, y + 2.12, 0, 2, 0.24, 1.4, "#6f8f98", "SmoothPlastic")
	box(list, "MopWringer", "Block", 0.7, y + 2.5, 0, 0.9, 0.9, 1.5, "#b8922a", "SmoothPlastic")
	for _, a in { -1, 1 } do
		for _, b in { -1, 1 } do
			box(list, "MopCastor", "Ball", a * 0.95, y + 0.25, b * 0.65, 0.5, 0.5, 0.5, IRON, "SmoothPlastic", { lod = "fine" })
		end
	end
	rod(list, "MopPole", { -0.5, y + 1.8, 0 }, { -2, y + 8.6, -0.7 }, 0.24, WOOD, "Wood")
	box(list, "MopHead", "Egg", -0.5, y + 2.3, 0, 1.1, 1, 1.1, "#c9c3ae", "Fabric")
	Kit.place(out, list, u, v, turn)
end

-- A workbench with a vice, a row of tins and an offcut or two.
function Fit.bench(out: Out, u: number, y: number, v: number, turn: number, w: number)
	local list: Out = {}
	box(list, "BenchTop", "Block", 0, y + 3.5, 0, w, 0.6, 4.6, WOOD, "WoodPlanks", { solid = true })
	box(list, "BenchShelf", "Block", 0, y + 1.1, 0, w - 1.4, 0.3, 3.8, WOOD_D, "Wood")
	for _, s in { -1, 1 } do
		for _, q in { -1, 1 } do
			box(list, "BenchLeg", "Block", s * (w / 2 - 0.7), y + 1.6, q * 1.8, 0.7, 3.2, 0.7, WOOD_D, "Wood")
		end
	end
	box(list, "ViceBody", "Block", w / 2 - 2.4, y + 4.6, 1, 1.4, 1.4, 2, "#3a6c8a", "Metal")
	box(list, "ViceJaw", "Block", w / 2 - 2.4, y + 4.8, 2.5, 1.7, 1, 0.5, "#3a6c8a", "Metal")
	rod(list, "ViceBar", { w / 2 - 3.4, y + 4.4, 2.95 }, { w / 2 - 1.4, y + 4.4, 2.95 }, 0.2, STEEL, "Metal")
	for k = 0, 2 do
		post(list, "BenchTin", -w / 2 + 1.4 + k * 1.5, y + 3.8, -1, 1.3, 1.2, ({ "#c43f3a", "#d9b23a", "#3f8fd0" })[k + 1], "Metal")
		post(list, "BenchTinLid", -w / 2 + 1.4 + k * 1.5, y + 5.1, -1, 0.12, 1.26, STEEL, "Metal", { lod = "fine" })
	end
	box(list, "BenchPlate", "Block", -1, y + 3.9, 0.8, 3.4, 0.1, 1.8, "#d9b23a", "Metal", { ry = 0.2 })
	box(list, "BenchCrate", "Block", -w / 2 + 3, y + 2, 0, 3.4, 1.5, 2.8, "#7a5a3a", "WoodPlanks")
	Kit.place(out, list, u, v, turn)
end

-- A machine shop's grinder on its pillar.
function Fit.grinder(out: Out, u: number, y: number, v: number, turn: number)
	local list: Out = {}
	box(list, "GrinderFoot", "Block", 0, y + 0.25, 0, 2.6, 0.5, 2.6, IRON, "Metal", { solid = true })
	post(list, "GrinderPillar", 0, y + 0.5, 0, 3.4, 1.1, "#4f7a66", "Metal")
	rod(list, "GrinderMotor", { -1.1, y + 4.7, 0 }, { 1.1, y + 4.7, 0 }, 1.7, "#4f7a66", "Metal")
	for _, s in { -1, 1 } do
		box(list, "GrinderGuard", "Cylinder", s * 1.7, y + 4.75, -0.1, 0.7, 2.3, 2.3, "#3d5f50", "Metal")
		box(list, "GrinderStone", "Cylinder", s * 1.7, y + 4.65, 0.24, 0.5, 2, 2, "#9a938a", "Slate")
		box(list, "GrinderRest", "Block", s * 1.7, y + 4, 1.4, 0.9, 0.2, 0.8, STEEL, "Metal")
	end
	Kit.place(out, list, u, v, turn)
end

-- A locker-room style steel cupboard, two doors with vents.
function Fit.cupboard(out: Out, u: number, y: number, v: number, turn: number, c: string)
	local list: Out = {}
	box(list, "Cupboard", "Block", 0, y + 5, 0, 6.4, 10, 3, c, "Metal", { solid = true })
	box(list, "CupboardPlinth", "Block", 0, y + 0.3, 0.1, 6.5, 0.6, 3.1, IRON, "Metal")
	for _, s in { -1, 1 } do
		box(list, "CupboardDoor", "Block", s * 1.58, y + 5.2, 1.56, 3, 9, 0.16, c, "Metal")
		for k = 0, 2 do
			box(list, "CupboardVent", "Block", s * 1.58, y + 8.2 + k * 0.45, 1.68, 1.8, 0.16, 0.06, IRON, "Metal", { lod = "fine" })
		end
		box(list, "CupboardHandle", "Block", s * 0.42, y + 5, 1.76, 0.2, 1.3, 0.26, STEEL, "Metal")
	end
	Kit.place(out, list, u, v, turn)
end

return Fit
