--!strict
-- The old toolbox in Mango Key Airfield's hangar, 313 on its front: whoever helped Ferris Vane kept the
-- map in it. Opening it shows the way to Blackgull Prison (client/PrisonClue, Popups/PrisonCards) and
-- puts a circle round the old tunnel on the world map (shared/MapHints) until its gate's open. Pieces in
-- shared/FarmProps' shape about the crate's foot, the box's front to -z. Plain arithmetic, so the tests can use it.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Island = shared("Island")
local Kit = shared("IslandKit")
local Sites = shared("IslandSites")

local Clue = {}

type Piece = { [string]: any }
type Out = { Piece }

local box, rod, span = Kit.box, Kit.rod, Kit.span
local HALF_PI = math.pi / 2
local RED, RED_D, RUST = "#a8322b", "#86261f", "#6e4430"
local STEEL, IRON, WOOD, WOOD_D = "#9aa4ac", "#2b2f33", "#8a6a48", "#5a4330"

Clue.REACH = 22 -- studs from it the server still believes they opened it

-- Where it stands: inside the hangar's open doors, on their left, facing out (its feet on the floor).
local AT = { side = -10, deep = 7.5 }
local place: { x: number, y: number, z: number, yaw: number }? = nil
function Clue.where(): { x: number, y: number, z: number, yaw: number }
	local p = place
	if not p then
		local A = Island.AIRSTRIP
		local S = Sites.site(Island.AIRSTRIP_FRAME, 0, A.v)
		local P = A.apron
		local front = (A.v - P.v) - P.d / 2 + 10 -- (as shared/IslandSites stands its doors)
		local x, z = P.u + AT.side, S.inland * (front + AT.deep)
		local c, s = math.cos(S.yaw), math.sin(S.yaw)
		p = { x = S.x + x * c + z * s, y = A.y + 0.4, z = S.z - x * s + z * c, yaw = S.yaw + (if S.inland > 0 then 0 else math.pi) + 0.18 }
		place = p
	end
	return p :: any
end

-- The box's size, its foot (on the crate) and its lid's hinge (at the back of its top).
Clue.SIZE = { w = 4, h = 1.7, d = 2 }
Clue.FOOT = 2.45
local B = Clue.SIZE
Clue.HINGE = { x = 0, y = Clue.FOOT + B.h, z = B.d / 2 - 0.08 }
Clue.MIDDLE = Clue.FOOT + 1

-- The crate it sits on, a rag over the edge and a wrench left against it.
function Clue.stand(): Out
	local out: Out = {}
	box(out, "ClueCrate", "Block", 0, 1.2, 0, 4.8, 2.4, 3, WOOD, "WoodPlanks", { solid = true })
	for _, s in { -1, 1 } do
		box(out, "ClueCrateBatten", "Block", s * 2.2, 1.2, -1.55, 0.5, 2.4, 0.14, WOOD_D, "Wood")
		box(out, "ClueCrateBatten", "Block", s * 2.45, 1.2, 0, 0.14, 0.5, 3, WOOD_D, "Wood")
		box(out, "ClueCrateBatten", "Block", 0, 1.2 + s * 0.98, -1.55, 3.9, 0.42, 0.12, WOOD_D, "Wood")
	end
	box(out, "ClueRag", "Block", 1.6, 2.43, -1.36, 0.9, 0.06, 0.62, "#c9b79a", "Fabric")
	box(out, "ClueRagHang", "Block", 1.6, 2.06, -1.65, 0.9, 0.8, 0.06, "#c9b79a", "Fabric")
	rod(out, "ClueWrench", { -2.9, 0.12, -1.3 }, { -2.62, 2.2, -0.7 }, 0.26, STEEL, "Metal")
	box(out, "ClueWrenchHead", "Block", -2.6, 2.3, -0.67, 0.66, 0.26, 0.24, STEEL, "Metal", { rz = -0.12 })
	for _, s in { -1, 1 } do
		box(out, "ClueWrenchJaw", "Block", -2.56 + s * 0.23, 2.56 - s * 0.03, -0.62, 0.2, 0.4, 0.24, STEEL, "Metal", { rz = -0.12 })
	end
	return out
end

-- The box itself, open at the top: scratched red tin, steel corners, its number, and what's inside.
function Clue.box(): Out
	local out: Out = {}
	local y = Clue.FOOT
	local w, h, d = B.w, B.h, B.d
	local T = 0.14
	box(out, "ToolboxFloor", "Block", 0, y + T / 2, 0, w, T, d, RED_D, "Metal")
	for _, s in { -1, 1 } do
		box(out, "ToolboxSide", "Block", 0, y + h / 2, s * (d / 2 - T / 2), w, h, T, RED, "Metal")
		box(out, "ToolboxEnd", "Block", s * (w / 2 - T / 2), y + h / 2, 0, T, h, d - T * 2, RED, "Metal")
		for _, q in { -1, 1 } do
			box(out, "ToolboxCorner", "Block", s * (w / 2 - 0.17), y + h / 2, q * (d / 2 - 0.17), 0.42, h + 0.04, 0.42, STEEL, "Metal")
		end
		-- A side handle each, and a latch either side of the number.
		rod(out, "ToolboxGrip", { s * (w / 2 + 0.2), y + 1.1, -0.45 }, { s * (w / 2 + 0.2), y + 1.1, 0.45 }, 0.14, IRON, "Metal")
		for _, q in { -1, 1 } do
			rod(out, "ToolboxGripArm", { s * (w / 2), y + 1.1, q * 0.45 }, { s * (w / 2 + 0.2), y + 1.1, q * 0.45 }, 0.14, IRON, "Metal")
		end
		box(out, "ToolboxLatch", "Block", s * 1.28, y + h - 0.3, -(d / 2 + 0.06), 0.34, 0.5, 0.12, STEEL, "Metal")
		box(out, "ToolboxLatchPin", "Block", s * 1.28, y + h - 0.42, -(d / 2 + 0.14), 0.2, 0.14, 0.08, IRON, "Metal")
	end
	-- Rust where the paint's gone.
	box(out, "ToolboxRust", "Block", -1.45, y + 0.16, -(d / 2 + 0.01), 0.5, 0.3, 0.04, RUST, "Metal")
	box(out, "ToolboxRust", "Block", 1.36, y + 0.62, -(d / 2 + 0.01), 0.42, 0.16, 0.04, RUST, "Metal", { rz = 0.4 })
	box(out, "ToolboxNumber", "Block", 0, y + h / 2 - 0.02, -(d / 2 + 0.03), 1.9, 1.05, 0.05, RED, "Metal", { t = 1, text = "313", tc = "#f4ead0", ts = "none", px = 60, pad = 0.02, noFrame = true, dressed = true })
	-- Inside: a steel tray with a wrench and a screwdriver, a prison cap's stripes, the map folded on top.
	box(out, "ToolTray", "Block", 0, y + 0.95, 0.42, w - 0.5, 0.1, 0.9, STEEL, "Metal")
	rod(out, "TrayWrench", { -1.4, y + 1.1, 0.5 }, { 0, y + 1.1, 0.36 }, 0.18, "#c9d2d8", "Metal")
	rod(out, "TrayScrewdriver", { 0.35, y + 1.1, 0.3 }, { 1, y + 1.1, 0.4 }, 0.1, "#c9d2d8", "Metal")
	rod(out, "TrayScrewdriverGrip", { 1, y + 1.12, 0.4 }, { 1.55, y + 1.12, 0.5 }, 0.24, "#e0a23a", "SmoothPlastic")
	for k = 0, 4 do
		box(out, "StripedCloth", "Block", -1.32 + k * 0.34, y + 0.62, -0.42, 0.34, 0.7, 0.86, if k % 2 == 0 then "#f0ead8" else "#2f3a44", "Fabric")
	end
	box(out, "FoldedMap", "Block", 0.95, y + 1.02, -0.42, 1.3, 0.1, 0.86, "#efe0b6", "SmoothPlastic", { ry = -0.12 })
	box(out, "FoldedMapFold", "Block", 0.95, y + 1.08, -0.42, 0.05, 0.03, 0.86, "#cdb98a", "SmoothPlastic", { ry = -0.12 })
	box(out, "FoldedMapMark", "Block", 1.28, y + 1.09, -0.5, 0.3, 0.03, 0.08, "#c43f3a", "SmoothPlastic", { ry = 0.7 })
	box(out, "FoldedMapMark", "Block", 1.28, y + 1.09, -0.5, 0.3, 0.03, 0.08, "#c43f3a", "SmoothPlastic", { ry = -0.87 })
	return out
end

-- Its lid, about the hinge, shut: a low ridged roof with a carrying handle.
function Clue.lid(): Out
	local out: Out = {}
	local w, d = B.w, B.d
	local z = -Clue.HINGE.z
	box(out, "ToolboxLid", "Block", 0, 0.12, z, w + 0.12, 0.24, d + 0.12, RED, "Metal")
	box(out, "ToolboxLidTop", "Block", 0, 0.34, z, w - 0.5, 0.22, d - 0.6, RED, "Metal")
	for _, s in { -1, 1 } do
		box(out, "ToolboxLidCap", "Block", s * (w / 2 - 0.1), 0.13, z, 0.36, 0.3, d + 0.18, STEEL, "Metal")
		box(out, "ToolboxHandlePost", "Block", s * 0.85, 0.6, z, 0.16, 0.34, 0.3, STEEL, "Metal")
		box(out, "ToolboxHinge", "Cylinder", s * 1.1, 0.02, 0.1, 0.7, 0.2, 0.2, STEEL, "Metal")
	end
	span(out, "ToolboxHandle", "Block", { -0.95, 0.82, z }, { 0.95, 0.82, z }, 0.22, 0.3, IRON, "SmoothPlastic")
	box(out, "ToolboxLidRust", "Block", 1, 0.46, z + 0.2, 0.6, 0.02, 0.3, RUST, "Metal", { ry = 0.5 })
	return out
end
Clue.OPEN_BY = HALF_PI * 1.15 -- how far back the lid goes

return Clue
