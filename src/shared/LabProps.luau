--!strict
-- What moves in the cliff lab (client/CliffLab): the rock that hides its mouth, and the slate truck
-- that drives into it at night. Pieces in shared/IslandKit's shape. The rock's are in the hall's own
-- frame (shared/CliffHall); the truck's round (0, 0, 0) on the road under its middle, nose to -v.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Kit = shared("IslandKit")
local Hall = shared("CliffHall")

local Props = {}

type Out = { { [string]: any } }
local PI = math.pi
local HALF_PI = PI / 2
local box: (...any) -> any, rod: (...any) -> any = Kit.box, Kit.rod

Props.SINK = 46 -- how far down the rock goes to let you by

-- The rock over the mouth: craggy slabs, wider and taller than the way in behind them.
function Props.rock(): Out
	local out: Out = {}
	Hall.rockWall(out, "u", -7, -26, 26, -2, 40, 1, 131)
	-- Crags on its face and rubble at its foot, so it reads as cliff and not as a door.
	local crags = { { -15, 9, 9, 12 }, { -4, 25, 12, 9 }, { 11, 15, 10, 14 }, { 17, 31, 9, 10 }, { -18, 30, 8, 11 }, { 3, 7, 11, 8 } }
	for i, c in crags do
		local h1, h2 = Kit.hash(i, 5), Kit.hash(i, 9)
		local p = box(out, "Crag", "Block", c[1], c[2], -7.5, c[3], c[4], 4 + 2 * h1, ({ "#6f7079", "#64666f", "#7b7b83", "#5d5f69" })[i % 4 + 1], "Slate", { solid = true })
		p.ry, p.rz = (h1 - 0.5) * 0.6, (h2 - 0.5) * 0.7
	end
	return out
end
-- What stays put in front of it: tyre tracks that run straight into the cliff, and fallen stones.
function Props.tracks(): Out
	local out: Out = {}
	for _, q in { -3.4, 3.4 } do
		for i = 0, 9 do
			local p = box(out, "TyreTrack", "Block", q + 0.25 * math.sin(i * 1.7), 0.04, -10 - i * 6, 1.5, 0.14, 6.1, "#3a332b", "Ground")
			p.ry = 0.03 * math.sin(i * 2.3)
			for k = -1, 1 do
				box(out, "TyreTread", "Block", q + 0.25 * math.sin(i * 1.7), 0.09, -10 - i * 6 + k * 2, 1.4, 0.1, 0.35, "#2a241e", "Ground", { lod = "fine" })
			end
		end
	end
	for i, s in { { -24, -13, 3.4 }, { -28, -18, 2.2 }, { 24, -12, 3.9 }, { 29, -17, 2.4 }, { 21, -19, 1.4 }, { -20, -20, 1.6 } } do
		local p = box(out, "FallenStone", "Block", s[1], s[3] * 0.32, s[2], s[3] * 1.2, s[3], s[3], ({ "#6f7079", "#7b7b83", "#64666f" })[i % 3 + 1], "Slate", { solid = true })
		p.ry, p.rz = i * 1.1, 0.25 * math.sin(i * 2)
	end
	return out
end

-- An old slate-grey box truck. tag: "wheel", "beam" (its headlamps' glass), "tail".
Props.TRUCK_LONG = 23
function Props.truck(): Out
	local out: Out = {}
	local SLATE, SLATE_D, SLATE_L, DARK, CHROME = "#5b6573", "#434b57", "#737e8d", "#20252c", "#b9c0c8"
	-- Its frame and cargo box, ribbed, with a pale stripe and doors at the back.
	box(out, "Frame", "Block", 0, 1.9, 0.6, 5.4, 0.8, 21, DARK, "Metal")
	box(out, "Box", "Block", 0, 6.7, 4.2, 8, 8.6, 14, SLATE, "Metal")
	box(out, "BoxRoof", "Block", 0, 11.1, 4.2, 8.3, 0.3, 14.3, SLATE_D, "Metal")
	box(out, "BoxSill", "Block", 0, 2.45, 4.2, 8.3, 0.4, 14.3, SLATE_D, "Metal")
	for _, q in { -1, 1 } do
		for i = 0, 6 do
			box(out, "BoxRib", "Block", q * 4.04, 6.7, -1.9 + i * 2.05, 0.16, 8.2, 0.35, SLATE_L, "Metal")
		end
		box(out, "Stripe", "Block", q * 4.1, 4.2, 4.2, 0.14, 0.8, 13.9, "#d8c9a4", "SmoothPlastic")
		box(out, "CornerPost", "Block", q * 3.9, 6.7, 11.15, 0.4, 8.6, 0.3, SLATE_D, "Metal")
		-- Back doors with their bars and hinges, and the lamps under them.
		box(out, "BackDoor", "Block", q * 1.95, 6.6, 11.26, 3.7, 8, 0.2, SLATE_L, "Metal")
		rod(out, "DoorBar", { q * 0.6, 3, 11.5 }, { q * 0.6, 10.2, 11.5 }, 0.18, CHROME, "Metal")
		for _, y in { 4, 6.6, 9.2 } do
			box(out, "Hinge", "Block", q * 3.6, y, 11.42, 0.6, 0.3, 0.2, CHROME, "Metal")
		end
		box(out, "TailLamp", "Block", q * 3.1, 2.1, 11.2, 1.1, 0.5, 0.3, "#ff3b2f", "Neon", { tag = "tail" })
		box(out, "TailRim", "Block", q * 3.1, 2.1, 11.1, 1.4, 0.8, 0.3, DARK, "Metal")
		-- Mudflaps, a step, a tank.
		box(out, "Mudflap", "Block", q * 3, 1.5, 9.7, 1.9, 1.9, 0.12, "#15181c", "Rubber")
		box(out, "Step", "Block", q * 3.7, 1.5, -5.1, 0.9, 0.25, 2, CHROME, "DiamondPlate")
		local tank = box(out, "Tank", "Cylinder", q * 3.3, 1.7, -1.4, 3, 1.6, 1.6, CHROME, "Metal")
		tank.ry = HALF_PI
	end
	-- The cab: rounded brow, split windscreen, bonnet.
	box(out, "Cab", "Block", 0, 4, -5.6, 7.4, 3.6, 4.4, SLATE_L, "Metal")
	box(out, "CabTop", "Block", 0, 7.1, -5.2, 7, 2.9, 3.4, SLATE_L, "Metal")
	box(out, "CabRoof", "Block", 0, 8.7, -5.2, 7.2, 0.4, 3.8, SLATE_D, "Metal")
	local visor = box(out, "Visor", "Block", 0, 8.45, -7.2, 6.8, 0.2, 1, SLATE_D, "Metal")
	visor.rx = 0.35
	for _, q in { -1, 1 } do
		local g = box(out, "Windscreen", "Block", q * 1.65, 7.05, -6.98, 3, 2.1, 0.14, "#0f1720", "Glass", { t = 0.1 })
		g.rx = 0.08
		box(out, "SideGlass", "Block", q * 3.53, 7.05, -5.2, 0.1, 1.9, 2.4, "#0f1720", "Glass", { t = 0.1 })
		box(out, "DoorLine", "Block", q * 3.73, 4.6, -4.1, 0.06, 4, 0.1, SLATE_D, "Metal")
		box(out, "DoorHandle", "Block", q * 3.8, 5, -4.7, 0.14, 0.2, 0.7, CHROME, "Metal")
		rod(out, "MirrorArm", { q * 3.6, 7.6, -6.6 }, { q * 4.6, 7.4, -7 }, 0.14, CHROME, "Metal")
		box(out, "Mirror", "Block", q * 4.7, 6.8, -7.05, 0.3, 1.5, 0.9, DARK, "Metal")
		-- Wings over the front wheels, round lamps on them.
		box(out, "Wing", "Block", q * 3.05, 3.5, -8.7, 1.9, 1.3, 3.6, SLATE, "Metal")
		local rim = box(out, "LampRim", "Cylinder", q * 3.05, 3.7, -10.5, 0.4, 1.5, 1.5, CHROME, "Metal")
		rim.ry = HALF_PI
		local glass = box(out, "LampGlass", "Cylinder", q * 3.05, 3.7, -10.68, 0.24, 1.15, 1.15, "#fff1c4", "Neon", { tag = "beam" })
		glass.ry = HALF_PI
	end
	box(out, "Bonnet", "Block", 0, 4.4, -8.9, 4.4, 2.6, 3.2, SLATE_L, "Metal")
	box(out, "BonnetRidge", "Block", 0, 5.75, -8.9, 0.5, 0.2, 3.1, CHROME, "Metal")
	box(out, "Grille", "Block", 0, 4.1, -10.55, 3.8, 2.4, 0.2, DARK, "Metal")
	for i = 0, 5 do
		box(out, "GrilleBar", "Block", -1.5 + i * 0.6, 4.1, -10.68, 0.2, 2.2, 0.14, CHROME, "Metal")
	end
	box(out, "Bumper", "Block", 0, 2, -11, 7.8, 0.9, 0.6, CHROME, "Metal")
	box(out, "RearBumper", "Block", 0, 1.5, 11.4, 7.6, 0.5, 0.5, DARK, "Metal")
	rod(out, "Stack", { 3.9, 2.5, -3.2 }, { 3.9, 11.6, -3.2 }, 0.5, CHROME, "Metal")
	-- Wheels: single in front, doubled behind.
	for _, q in { -1, 1 } do
		for _, w in { { -8.4, 3.2, 1.1 }, { 6.6, 2.9, 1.9 } } do
			box(out, "Tyre", "Cylinder", q * w[2], 1.55, w[1], w[3], 3.1, 3.1, "#17191c", "Rubber", { tag = "wheel" })
			box(out, "Hub", "Cylinder", q * (w[2] + w[3] / 2 + 0.03), 1.55, w[1], 0.1, 1.7, 1.7, CHROME, "Metal", { tag = "wheel" })
			box(out, "HubBolt", "Block", q * (w[2] + w[3] / 2 + 0.08), 1.55, w[1], 0.1, 1.4, 0.3, DARK, "Metal", { tag = "wheel" })
		end
	end
	return out
end

-- The best-times board, out on the hall's floor across from the gates: its frame (the client writes
-- the rows on "BoardFace", which looks back at the gates).
Props.BOARD = { u = 56, y = 17, v = 124, w = 34, h = 19 }
function Props.board(): Out
	local out: Out = {}
	local B = Props.BOARD
	local function at(n: string, a: number, b: number, off: number, w: number, h: number, d: number, col: string, m: string, extra: { [string]: any }?): any
		local e: { [string]: any } = extra or {}
		e.ry = HALF_PI
		return box(out, n, "Block", B.u - off, B.y + b, B.v + a, w, h, d, col, m, e)
	end
	at("BoardBack", 0, 0, -0.5, B.w + 1.6, B.h + 1.6, 0.8, "#414955", "Metal", { solid = true })
	at("BoardFace", 0, 0, 0.05, B.w, B.h, 0.3, "#16202b", "SmoothPlastic", { tag = "times" })
	for _, q in { -1, 1 } do
		at("BoardEdge", 0, q * (B.h / 2 + 0.4), 0.15, B.w + 1.6, 0.8, 0.5, "#f2c230", "Metal")
		at("BoardEdge", q * (B.w / 2 + 0.4), 0, 0.15, 0.8, B.h, 0.5, "#f2c230", "Metal")
		at("BoardLeg", q * (B.w / 2 - 4), -B.h / 2 - 3.9, -0.6, 1.6, 8.4, 1.2, "#414955", "Metal", { solid = true })
		at("BoardFoot", q * (B.w / 2 - 4), -B.h / 2 - 7.2, -0.4, 3, 0.6, 6, "#2a3039", "Metal", { solid = true })
	end
	return out
end

return Props
