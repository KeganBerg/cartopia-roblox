--!strict
-- What moves about Blackgull when nobody touches it (client/PrisonLife draws and moves it): smoke from
-- its chimneys, steam, dust in the light, the foghorn's turning lamp, clocks that tell the time, screens,
-- a load swaying on its crane, rats. In the island's own frame: u, y, v. Plain arithmetic, for the tests
-- and previews too.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Gull = shared("Blackgull")
local Kit = shared("PrisonKit")

local Life = {}

type Piece = { [string]: any }
type Out = { Piece }

local box, post, rod = Kit.box, Kit.post, Kit.rod
local IRON, STEEL = Kit.IRON, Kit.STEEL
local TOP: number = Gull.TOP
local FLOOR = TOP + 0.35 -- the halls' own floor

-- What comes out of where, and how far off it's seen: "chimney" (a thick slow plume), "flue" (a thin
-- one), "steam", and "dust" hanging in the light over w by d studs.
Life.AIR = {
	{ kind = "chimney", u = 110, y = 129.4, v = -12, near = 520 },
	{ kind = "chimney", u = -10, y = 75.8, v = -296, near = 420 },
	{ kind = "chimney", u = 288, y = 90.4, v = 66, near = 520 },
	{ kind = "chimney", u = -170, y = 81, v = -10, near = 520 },
	{ kind = "flue", u = -228.2, y = 116.8, v = 208.6, near = 380 },
	{ kind = "flue", u = 228.2, y = 116.8, v = 208.6, near = 380 },
	{ kind = "steam", u = -181.4, y = 47.6, v = 2, near = 90 },
	{ kind = "steam", u = -10.1, y = 47.2, v = -298.5, near = 90 },
	{ kind = "dust", u = -140, y = FLOOR + 10, v = 14, w = 70, d = 50, near = 110 },
	{ kind = "dust", u = -132, y = FLOOR + 10, v = -116, w = 100, d = 44, near = 110 },
	{ kind = "dust", u = 48, y = FLOOR + 12, v = -124, w = 84, d = 40, near = 110 },
	{ kind = "dust", u = 62, y = FLOOR + 20, v = -8, w = 150, d = 16, near = 150 },
} :: { { [string]: any } }

-- The clocks: where each one's hands turn, which way it faces, and how long its hands are.
Life.CLOCKS = {
	{ u = -140, y = FLOOR + 19.4, v = 52.5, turn = math.pi, k = 1 },
	{ u = 166, y = FLOOR + 16.4, v = -93.5, turn = math.pi, k = 1 },
	{ u = -20, y = 52.9, v = -302.7, turn = 0, k = 1 },
	{ u = 298, y = FLOOR + 9.3, v = 56.44, turn = 0, k = 0.64 },
} :: { { [string]: any } }
-- A clock's hand pointing up from its middle, its face behind it: "hour", "minute" or "second".
function Life.hand(which: string, k: number): Out
	local list: Out = {}
	local long = (if which == "hour" then 0.8 elseif which == "minute" then 1.15 else 1.25) * k
	local wide = (if which == "hour" then 0.2 elseif which == "minute" then 0.13 else 0.06) * k
	local out = if which == "hour" then 0.35 elseif which == "minute" then 0.39 else 0.43
	local c = if which == "second" then "#c43f3a" else "#1d2530"
	box(list, "ClockHand", "Block", 0, long / 2 - 0.12 * k, out * k, wide, long + 0.24 * k, 0.04, c, "SmoothPlastic")
	if which == "second" then
		box(list, "ClockHub", "Cylinder", 0, 0, (out + 0.01) * k, 0.08, 0.22 * k, 0.22 * k, c, "SmoothPlastic", { ry = math.pi / 2 })
	end
	return list
end
-- How far round each hand is (radians, clockwise from 12) at h, m, s.
function Life.hands(h: number, m: number, s: number): (number, number, number)
	local turn = math.pi * 2
	return ((h % 12) + m / 60) / 12 * turn, (m + s / 60) / 60 * turn, s / 60 * turn
end

-- The gull weathervanes on the roofs, about the rod each turns on.
Life.VANES = { { u = -8, y = 130.65, v = -12 }, { u = -10, y = 77.05, v = -296 }, { u = 312, y = 91.65, v = 66 } }
function Life.vane(): Out
	local list: Out = {}
	box(list, "VaneArrow", "Block", 0, 2.95, 0, 5, 0.3, 0.3, IRON, "Metal")
	box(list, "VaneTip", "Wedge", 2.9, 2.95, 0, 0.3, 0.9, 1, IRON, "Metal", { ry = -math.pi / 2 })
	box(list, "VaneTail", "Block", -2.4, 2.95, 0, 1.1, 1.1, 0.12, IRON, "Metal")
	box(list, "VaneGull", "Egg", 0, 4.65, 0, 3, 1.1, 0.8, IRON, "Metal")
	box(list, "VaneHead", "Ball", 1.5, 5.05, 0, 0.8, 0.8, 0.8, IRON, "Metal")
	box(list, "VaneBeak", "Block", 2.05, 5, 0, 0.7, 0.2, 0.2, IRON, "Metal")
	for _, s in { -1, 1 } do
		box(list, "VaneWing", "Block", -0.2, 5.3, s * 0.9, 1.1, 0.14, 1.8, IRON, "Metal", { rx = -s * 0.5 })
	end
	return list
end

-- The plate shop's crane: its trolley on the rail, and what hangs from it, about the trolley's foot.
Life.CRANE = { u = 62, y = FLOOR + 20.4, v = -124, along = 9 }
function Life.trolley(): Out
	local list: Out = {}
	box(list, "CraneTrolley", "Block", 0, 0.9, 0, 4, 1.8, 2.6, "#c43f3a", "Metal")
	for _, s in { -1, 1 } do
		box(list, "CraneWheel", "Cylinder", s * 1.3, 1.7, 0.85, 0.4, 1, 1, IRON, "Metal", { ry = math.pi / 2 })
	end
	return list
end
-- (Hung high: from the floor it never covers the presses' names or the sign behind them.)
function Life.load(): Out
	local list: Out = {}
	for _, s in { -1, 1 } do
		rod(list, "CraneChain", { s * 0.4, 0, 0 }, { s * 0.4, -1, 0 }, 0.18, STEEL, "Metal")
		rod(list, "CraneSling", { 0, -2.2, 0 }, { s * 3, -4.6, 0 }, 0.16, STEEL, "Metal")
	end
	box(list, "CraneHook", "Block", 0, -1.6, 0, 1.4, 1.4, 0.8, IRON, "Metal")
	box(list, "CraneSheet", "Block", 0, -4.8, 0, 8, 0.4, 5, "#aab4ba", "Metal", { ry = 0.12 })
	return list
end

-- The foghorn's lamp: its brass shutters round the lens, about the middle of the lens.
Life.LENS = { u = -60, y = 141, v = -292, reach = 190, turn = 0.42 }
function Life.shutters(): Out
	local list: Out = {}
	for k = 0, 3 do
		local a = math.pi / 4 + k * math.pi / 2
		post(list, "LensPost", math.sin(a) * 3.5, -3.4, math.cos(a) * 3.5, 6.8, 0.36, "#c9a24a", "Metal")
	end
	for _, s in { -1, 1 } do
		box(list, "LensShutter", "Block", s * 3.5, 0, 0, 0.2, 6.6, 3.6, "#c9a24a", "Metal")
	end
	return list
end
Life.MAST = { u = 186, y = 113, v = -138 }

-- The screens: each one's middle, which way it faces, its size and what's on it (nil: only its line).
Life.SCREENS = {} :: { { [string]: any } }
for k = -2, 2 do
	local a = k * 0.3
	for h = 0, 1 do
		local o = 0.9
		table.insert(Life.SCREENS, {
			u = 152 + math.sin(a) * (26 - o),
			y = FLOOR + 6.4 + h * 4.4,
			v = -118 - math.cos(a) * (26 - o),
			turn = -a,
			w = 5.6,
			h = 3,
			show = ({ "yard", "sea", "cells" })[(k + 2 + h * 2) % 3 + 1],
		})
	end
end

-- Where rats run: from here to there along the foot of a wall.
Life.RATS = {
	{ 20, FLOOR, -17.5, 72, -17.5 },
	{ 80, FLOOR, -1.5, 132, -1.5 },
	{ -170, FLOOR, 45.5, -112, 45.5 },
	{ 12, FLOOR, -106.5, 70, -106.5 },
	{ -224, TOP, 104, -160, 104 },
	{ 68, TOP + 0.37, 104, 128, 104 },
} :: { { number } }

return Life
