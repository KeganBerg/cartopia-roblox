--!strict
-- What stands on Blackgull (shared/Blackgull) and on the way out to it: the prison bus and the barred
-- gate in the cliffs, the old road tunnel, the landing with its tide clock, the low tide road, and the
-- prison: its wall and towers, gatehouse, cell block, canteen, library, plate shop, control room,
-- yard, coal store, the foghorn, the warden's house and garden, the car park, the water tower and the
-- gull rocks. As spots for client/Farmland, their pieces from shared/PrisonKit carrying their real
-- heights. What moves (the gate, the sea, the tide clock's hand, the searchlights) is
-- client/Blackgull's. Plain arithmetic, so the tests and the preview tools can use it.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end

local Gull = shared("Blackgull")
local Kit = shared("PrisonKit")
local Island = shared("IslandKit")
local Fit = shared("PrisonFittings")
local Windows = shared("PrisonWindows")
local SHELLS = shared("PrisonInsides").SHELLS
local Landscape = shared("Landscape")

local Places = {}

type Piece = { [string]: any }
type Out = { Piece }

local box, post, rod, span, hash = Kit.box, Kit.post, Kit.rod, Kit.span, Kit.hash
local face, place = Kit.face, Kit.place
local HALF_PI = math.pi / 2
local SINK = 0.6
local TOP = Gull.TOP
local IRON, STEEL, CAP, STONE, RUST = Kit.IRON, Kit.STEEL, Kit.CAP, Kit.STONE, Kit.RUST
local WOOD, WOOD_DARK = "#8a6440", "#5f452e"
local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function ground(x: number, z: number): number
	if z > -Landscape.REACH then
		return Landscape.sample(x, z).h
	end
	return Gull.sample(x, z).h
end
local function groundAt(u: number, v: number): number
	return ground(Gull.fromIsland(u, v))
end

-- A spot whose make() works in the world's own (x, z), or with `isle` in the island's frame.
local function spot(kind: string, x: number, z: number, make: (Out) -> (), extra: { [string]: any }?): { [string]: any }
	local isle = extra and extra.isle
	local wx, wz = x, z
	if isle then
		wx, wz = Gull.fromIsland(x, z)
	end
	local s: { [string]: any } = {
		x = wx,
		y = SINK,
		z = wz,
		yaw = 0,
		kind = kind,
		make = function()
			local out: Out = {}
			make(out)
			for _, p in out do
				p.u -= x
				p.v -= z
				if p.text and p.t == 1 then
					-- (Painted straight on: no board or frame of its own, shared/IslandKit.dressSigns.)
					p.dressed, p.noFrame = true, true
				end
			end
			return out
		end,
	}
	for k, q in extra or {} do
		if k ~= "isle" then
			s[k] = q
		end
	end
	return s
end

local function local_(out: Out, u: number, v: number, turn: number, make: (Out) -> ())
	local list: Out = {}
	make(list)
	place(out, list, u, v, turn)
end

local function barrel(out: Out, u: number, y: number, v: number, c: string)
	post(out, "OilDrum", u, y, v, 4, 2.8, c, "Metal", { lod = "both", solid = true })
	for _, h in { 0.1, 1.3, 2.6, 3.8 } do
		post(out, "DrumRib", u, y + h, v, 0.22, 2.98, Kit.IRON, "Metal", { lod = "near" })
	end
	post(out, "DrumCap", u + 0.7, y + 4, v, 0.16, 0.5, STEEL, "Metal", { lod = "fine" })
end

-- ---- The gate in the cliffs ------------------------------------------------------------------------------

local gx, gz, gtx, gtz = Gull.at(Gull.TUNNEL, Gull.TUNNEL_IN)
-- The gate stands at (x, z) facing out of the cliffs (yaw: its +v side); the bus lies across the way in.
Places.GATE = { x = gx, y = Gull.GATE_Y, z = gz, yaw = math.atan2(-gtx, -gtz), w = 30, h = 20 }
do
	local x, z = Gull.at(Gull.TUNNEL, 52)
	x += 27
	local yaw = 0.62
	local c, q = math.cos(yaw), math.sin(yaw)
	local function g(u: number, v: number): number
		return ground(x + u * c + v * q, z - u * q + v * c)
	end
	-- (It stands as the ground slopes, on its four wheels.)
	local a, b = g(13, 0), g(-13, 0)
	local l, r = g(0, 4.4), g(0, -4.4)
	Places.BUS = { x = x, y = (a + b + l + r) / 4 - 0.3, z = z, yaw = yaw, pitch = math.atan2(a - b, 26), roll = math.atan2(r - l, 8.8) }
end
-- Where the gate's key hangs: on a hook inside the bus, by the driver's seat (its own frame).
Places.HOOK = { u = 14.9, y = 6.6, v = -3 }

-- A point of the bus's own frame in the world.
function Places.busPoint(u: number, y: number, v: number): (number, number, number)
	local B = Places.BUS
	local p: { [string]: any } = { u = u, y = y + B.y, v = v }
	Kit.tip({ p }, B.y, B.pitch, B.roll)
	local c, s = math.cos(B.yaw), math.sin(B.yaw)
	return B.x + p.u * c + p.v * s, p.y, B.z - p.u * s + p.v * c
end

-- The prison bus: 40 long along u (its nose at +u), its door on the +v side hanging open. Rust, flat
-- tyres, barred windows, ferns growing out of it.
local function busPieces(out: Out)
	local B = Places.BUS
	local list: Out = {}
	local OLD, TRIM = "#8f8a72", "#4b5a5c"
	local L, W = 20, 4.6 -- half sizes
	box(list, "BusFloor", "Block", 0, 2.6, 0, L * 2, 0.7, W * 2, TRIM, "CorrodedMetal", { lod = "both", solid = true })
	for _, s in { -1, 1 } do
		if s == 1 then
			-- (Its doorway, near the nose, and the step up.)
			box(list, "BusSide", "Block", -3.4, 4.4, W, L * 2 - 6.8, 3, 0.5, OLD, "CorrodedMetal", { lod = "both", solid = true })
			box(list, "BusSide", "Block", 18.6, 4.4, W, 2.8, 3, 0.5, OLD, "CorrodedMetal", { lod = "both", solid = true })
			box(list, "BusStep", "Block", 15.1, 1.3, W + 0.6, 4, 0.5, 2.2, IRON, "DiamondPlate", { lod = "near", solid = true })
			local d = box(list, "BusDoor", "Block", 13.2, 6.4, W + 1.7, 0.3, 7, 3.4, OLD, "CorrodedMetal", { lod = "both" })
			d.ry = 0.35
		else
			box(list, "BusSide", "Block", 0, 4.4, -W, L * 2, 3, 0.5, OLD, "CorrodedMetal", { lod = "both", solid = true })
		end
		box(list, "BusStripe", "Block", if s == 1 then -3.4 else 0, 4.9, s * (W + 0.28), if s == 1 then L * 2 - 6.9 else L * 2 - 0.2, 0.6, 0.1, "#2e4a6b", "CorrodedMetal", { lod = "both" })
		box(list, "BusRoofRail", "Block", 0, 10.3, s * W, L * 2, 1.1, 0.5, OLD, "CorrodedMetal", { lod = "both" })
		for k = 0, 8 do
			local u = -L + 0.4 + k * (if s == 1 then 4.1 else 4.9)
			box(list, "BusPillar", "Block", u, 7.8, s * W, 0.6, 4, 0.5, OLD, "CorrodedMetal", { lod = "both" })
			if k < 8 then
				local w = if s == 1 then 4.1 else 4.9
				if hash(k, s + 5) > 0.3 then
					box(list, "BusGlass", "Block", u + w / 2, 7.8, s * W, w - 0.6, 3.8, 0.12, "#9fb6b8", "SmoothPlastic", { lod = "both", t = 0.62 })
				end
				for q = 1, 3 do
					box(list, "BusBar", "Block", u + w * q / 4, 7.8, s * (W + 0.25), 0.18, 4, 0.18, IRON, "Metal", { lod = "near" })
				end
			end
		end
		for _, u in { -13, 12.5 } do
			-- (Flat tyres: sunk in, wider at the bottom.)
			local w = box(list, "BusTyre", "Cylinder", if s == 1 and u > 0 then 9.6 else u, 1.5, s * (W - 0.2), 1.6, 4.2, 4.2, "#202427", "Rubber", { lod = "both", ry = HALF_PI, solid = true })
			w.m = "SmoothPlastic"
			box(list, "BusHub", "Cylinder", if s == 1 and u > 0 then 9.6 else u, 1.5, s * (W + 0.62), 0.2, 2.1, 2.1, RUST, "CorrodedMetal", { lod = "near", ry = HALF_PI })
			for q = 0, 4 do
				local a = q / 5 * math.pi * 2
				box(list, "BusNut", "Ball", (if s == 1 and u > 0 then 9.6 else u) + math.cos(a) * 0.65, 1.5 + math.sin(a) * 0.65, s * (W + 0.74), 0.22, 0.22, 0.22, IRON, "Metal", { lod = "fine" })
			end
		end
		box(list, "BusLamp", "Cylinder", L + 2.2, 3.7, s * 3.3, 0.5, 1.5, 1.5, "#d8d2b8", "SmoothPlastic", { lod = "both" })
		box(list, "BusLampRing", "Cylinder", L + 2.05, 3.7, s * 3.3, 0.5, 1.9, 1.9, STEEL, "CorrodedMetal", { lod = "near" })
		box(list, "BusTail", "Block", -L - 0.35, 4.6, s * 3.6, 0.3, 1, 1.2, "#8c3a32", "SmoothPlastic", { lod = "near" })
		rod(list, "BusMirror", { L - 0.4, 8.6, s * (W - 0.3) }, { L + 1.2, 8, s * (W + 1.8) }, 0.25, IRON, "Metal", { lod = "near" })
		box(list, "BusMirrorGlass", "Block", L + 1.2, 7.6, s * (W + 1.8), 0.3, 2, 1.1, IRON, "Metal", { lod = "near" })
	end
	-- (Its back, round a rear window you can see in by.)
	for _, r in Kit.cut(-W, W, 2.8, 10, { { -2.5, 2.5, 6.7, 9.3 } }) do
		box(list, "BusBack", "Block", -L, (r[3] + r[4]) / 2, (r[1] + r[2]) / 2, 0.5, r[4] - r[3], r[2] - r[1], OLD, "CorrodedMetal", { lod = "both", solid = true })
	end
	box(list, "BusBackGlass", "Block", -L, 8, 0, 0.12, 2.6, 5, "#9fb6b8", "SmoothPlastic", { lod = "both", t = 0.62 })
	box(list, "BusFront", "Block", L, 4.4, 0, 0.5, 3.4, W * 2, OLD, "CorrodedMetal", { lod = "both", solid = true })
	box(list, "BusScreen", "Block", L, 7.9, 0, 0.12, 3.8, W * 2 - 1, "#9fb6b8", "SmoothPlastic", { lod = "both", t = 0.6 })
	box(list, "BusScreenPost", "Block", L, 7.9, 0, 0.4, 3.9, 0.4, OLD, "CorrodedMetal", { lod = "near" })
	box(list, "BusNose", "Block", L + 1, 3.6, 0, 2, 2.8, W * 2 - 1, OLD, "CorrodedMetal", { lod = "both", solid = true })
	for q = 0, 5 do
		box(list, "BusGrille", "Block", L + 2.05, 2.7 + q * 0.36, 0, 0.2, 0.16, 4, IRON, "Metal", { lod = "near" })
	end
	box(list, "BusBumper", "Block", L + 2.3, 1.9, 0.4, 0.6, 1, W * 2, STEEL, "CorrodedMetal", { lod = "both", rx = 0.05 })
	box(list, "BusRoof", "Block", 0, 11, 0, L * 2 + 0.4, 0.6, W * 2 - 0.4, OLD, "CorrodedMetal", { lod = "both", solid = true })
	box(list, "BusRoofCrown", "Block", 0, 11.5, 0, L * 2 - 1.4, 0.5, W * 2 - 3, OLD, "CorrodedMetal", { lod = "both" })
	for _, q in { { -11, "#6d8a4f", 6.4, 5 }, { 3, "#5b7a45", 8, 5.6 }, { 14, "#77925a", 4.4, 4 } } do
		box(list, "BusMoss", "Egg", q[1] :: number, 11.7, (hash(q[1] :: number, 3) - 0.5) * 3, q[3] :: number, 0.7, q[4] :: number, q[2] :: string, "Grass", { lod = "near" })
	end
	-- Its destination blind and the name along its side.
	box(list, "BusBlind", "Block", L + 0.3, 10.3, 0, 0.2, 1.3, 6.6, "#141a1e", "Metal", { lod = "both", ry = 0 })
	box(list, "BusBlindWords", "Block", L + 0.45, 10.3, 0, 6.2, 1.1, 0.1, "#141a1e", "SmoothPlastic", { lod = "near", t = 1, text = "NOT IN SERVICE", tc = "#e9c874", ts = "none", ry = -HALF_PI, px = 40 })
	box(list, "BusName", "Block", -4, 3.8, W + 0.32, 24, 1.5, 0.1, OLD, "SmoothPlastic", { lod = "near", t = 1, text = "BLACKGULL PRISON TRANSPORT", tc = "#2b3b46", ts = "none", ry = math.pi, px = 30 })
	box(list, "BusName", "Block", 0, 3.8, -W - 0.32, 26, 1.5, 0.1, OLD, "SmoothPlastic", { lod = "near", t = 1, text = "BLACKGULL PRISON TRANSPORT", tc = "#2b3b46", ts = "none", px = 30 })
	-- Inside: benches with chain rings, the cage behind the driver, his seat, wheel and key hook.
	for k = 0, 4 do
		for _, s in { -1, 1 } do
			local u = -17 + k * 5
			box(list, "BusSeat", "Block", u, 4.2, s * 2.8, 2, 0.6, 3, "#5b4a3b", "Fabric", { lod = "near", solid = true })
			box(list, "BusSeatBack", "Block", u - 1, 5.7, s * 2.8, 0.5, 2.8, 3, "#5b4a3b", "Fabric", { lod = "near" })
		end
	end
	for q = -4, 4 do
		if math.abs(q) > 1 then
			box(list, "BusCage", "Block", 8.4, 6.9, q, 0.18, 7.4, 0.18, IRON, "Metal", { lod = "near" })
		end
	end
	box(list, "BusCageRail", "Block", 8.4, 7.4, 0, 0.25, 0.3, 8.8, IRON, "Metal", { lod = "near" })
	box(list, "DriverSeat", "Block", 12.6, 4.4, -2.6, 2.4, 0.7, 2.6, "#3d3630", "Fabric", { lod = "near", solid = true })
	post(list, "DriverSeatPost", 12.6, 2.9, -2.6, 1.3, 0.8, IRON, "Metal", { lod = "near" })
	box(list, "DriverSeatBack", "Block", 11.4, 6.2, -2.6, 0.6, 3.2, 2.6, "#3d3630", "Fabric", { lod = "near" })
	box(list, "BusDash", "Block", 18.4, 5.2, 0, 2.2, 1.6, 8.4, TRIM, "CorrodedMetal", { lod = "near" })
	rod(list, "BusColumn", { 17.6, 5.2, -2.6 }, { 16.2, 6.6, -2.6 }, 0.35, IRON, "Metal", { lod = "near" })
	for q = 0, 7 do
		local a, b = q / 8 * math.pi * 2, (q + 1) / 8 * math.pi * 2
		local function at(t: number): { number }
			return { 16.2 - math.cos(t) * 0.7, 6.6 + math.cos(t) * 0.8, -2.6 + math.sin(t) * 1.15 }
		end
		rod(list, "BusWheel", at(a), at(b), 0.24, "#1f2326", "SmoothPlastic", { lod = "near" })
	end
	local H = Places.HOOK
	box(list, "KeyBoard", "Block", H.u, H.y + 0.3, -W + 0.45, 3, 2, 0.25, WOOD_DARK, "Wood", { lod = "near" })
	for q = -1, 1 do
		rod(list, "KeyHook", { H.u + q * 0.9, H.y + 0.6, -W + 0.5 }, { H.u + q * 0.9, H.y + 0.6, -W + 0.95 }, 0.14, STEEL, "Metal", { lod = "near" })
	end
	-- Grass and ferns grown up round it.
	for i = 0, 15 do
		local a = i / 16 * math.pi * 2
		local u, v = math.cos(a) * 21.6, math.sin(a) * 6.4
		if not (v > 2 and u > 8 and u < 21) then
			for q = 0, 3 do
				local t = a + q * 1.6
				Island.blade(list, "Weed", { u, -0.2, v }, { u + math.cos(t) * 1.1, 1.8 + hash(i, q) * 1.4, v + math.sin(t) * 1.1 }, 0.5, 0.2, 0, if q % 2 == 0 then "#6f8a4d" else "#5a7842", "Grass", { lod = "fine" })
			end
		end
	end
	for _, p in list do
		p.y += B.y
		if p.m == "CorrodedMetal" and p.lod == nil then
			p.lod = "both"
		end
	end
	Kit.tip(list, B.y, B.pitch, B.roll)
	place(out, list, B.x, B.z, B.yaw)
end

local function gatePieces(out: Out)
	local G = Places.GATE
	local list: Out = {}
	local w, h = G.w, G.h
	-- The portal: a coursed stone front set against the cliff, an arch of
	-- wedge stones round the way in, a name board over it.
	local half, spring, rise = w / 2, 11, 9.4
	local GREYS = { "#767d82", "#6a7277", "#70787d", "#7c8388" }
	for k = 0, 11 do
		local y = -1 + k * 3
		local far = 22
		-- (How far out the arch is at this course.)
		local t = math.clamp((y + 1.5 - spring) / (rise + 3), 0, 1)
		local near = if y + 1.5 < spring then half + 1.4 elseif t < 1 then (half + 2.4) * math.sqrt(1 - t * t) else 0
		for _, s in { -1, 1 } do
			local from, n = near, 0
			while from < far - 0.2 do
				local long = math.min(far - from, if (k + n) % 2 == 0 then 6.6 else 5)
				box(list, "PortalStone", "Block", s * (from + long / 2), y + 1.5, -0.4 + ((k + n) % 3) * 0.14, long - 0.12, 2.9, 5, GREYS[(k * 3 + n * 5) % 4 + 1], "Slate", { lod = "both", solid = true })
				from += long
				n += 1
			end
		end
	end
	for k = 0, 12 do
		local a = math.pi * (k + 0.5) / 13
		local p = box(list, "PortalArch", "Block", math.cos(a) * (half + 1), spring + math.sin(a) * (rise + 1), 0.7, 4.4, if k == 6 then 5.4 else 4.2, if k % 2 == 0 then 5.28 else 5.16, if k % 2 == 0 then "#8b9297" else "#80878c", "Slate", { lod = "both", solid = true })
		p.rz = math.atan2(math.sin(a) * (half + 1), math.cos(a) * (rise + 1)) - HALF_PI
	end
	for _, s in { -1, 1 } do
		for k = 0, 3 do
			box(list, "PortalJamb", "Block", s * (half + 1), 1.4 + k * 2.9, 0.7, if k % 2 == 0 then 4.4 else 3.6, 2.8, 5.4, if k % 2 == 0 then "#8b9297" else "#80878c", "Slate", { lod = "both", solid = true })
		end
	end
	box(list, "PortalCap", "Block", 0, 35.6, 0, 41, 1.4, 6.8, CAP, "Concrete", { lod = "both" })
	local put = face(list, 0, 0, w / 2, 2.6, "s")
	Kit.board(put, "TUNNEL CLOSED", 0, 29.4, 0.6, 20, 3.6, "#c8b98a", "#2b3036")
	-- (Ivy hung over its front, rocks come down at its feet.)
	for i = 0, 11 do
		local u = -20 + i * 3.6 + hash(i, 1) * 2
		if math.abs(u) > 11.5 then
			local long = 5 + hash(i, 2) * 9
			for q = 0, math.floor(long / 1.6) do
				box(list, "Ivy", "Egg", u + (hash(i, q + 3) - 0.5) * 1.6, 35 - q * 1.6, 2.6 + hash(q, i) * 0.4, 2.2 - q * 0.08, 1.9, 0.7, if (q + i) % 2 == 0 then "#4e6f3c" else "#5d7f48", "Grass", { lod = "near" })
			end
		end
	end
	for i, q in { { -25, 5 }, { 26, 6 }, { -31, 7 }, { 32, 6 }, { -28, 3 } } do
		Kit.rock(list, q[1], 0, if i == 5 then 7 else 2, q[2], i, true)
	end
	-- Its lintel rail, which the barred gates slide behind.
	box(list, "GateRail", "Block", 0, 17.6, -1.6, w + 1, 1.2, 1, IRON, "CorrodedMetal", { lod = "both" })
	for _, q in { { -11, 0, 0.5 }, { 12, 1, 0.8 } } do
		Kit.crate(list, q[1], 0, 6 + q[2], 3.4, q[3])
	end
	barrel(list, 8.4, 0, 7.4, RUST)
	for _, p in list do
		p.y += G.y
	end
	place(out, list, G.x, G.z, G.yaw)
end

-- One of the two barred leaves (side -1 or 1), hung from its outer edge at (0, 0): client/Blackgull
-- swings them open.
function Places.gateLeaf(side: number): Out
	local list: Out = {}
	local w, h = Places.GATE.w / 2 - 0.3, 17
	local function at(k: number): number
		return -side * k -- (from its hinge toward the middle)
	end
	for _, y in { 0.7, 5.6, 11, h - 0.4 } do
		box(list, "GateBar", "Block", at(w / 2), y, 0, w, 0.9, 0.7, "#5b3a2c", "CorrodedMetal", { solid = y < 6 })
	end
	for k = 0, 8 do
		box(list, "GateBar", "Block", at(0.4 + k * (w - 0.8) / 8), h / 2, 0, 0.55, h, 0.55, if k % 3 == 1 then "#6b4634" else "#54372b", "CorrodedMetal", { solid = true })
		if k > 0 and k < 8 then
			box(list, "GateSpike", "Egg", at(0.4 + k * (w - 0.8) / 8), h + 0.6, 0, 0.7, 1.8, 0.7, "#6b4634", "CorrodedMetal")
		end
	end
	rod(list, "GateBrace", { at(0.6), 1, 0.2 }, { at(w - 0.6), 10.8, 0.2 }, 0.5, "#6b4634", "CorrodedMetal")
	-- (Unseen, so nothing slips through between the bars.)
	box(list, "GateBlock", "Block", at(w / 2), h / 2 + 2, 0, w, h + 4, 0.8, "#54372b", "Metal", { t = 1, solid = true })
	return list
end
-- The chain and its padlock across the middle, about the gate's middle.
function Places.gateChain(): Out
	local list: Out = {}
	for k = 0, 8 do
		local u = -2.4 + k * 0.6
		box(list, "ChainLink", "Egg", u, 6.4 - math.sin(k / 8 * math.pi) * 0.9, 0.7, 0.85, 0.5, 0.4, STEEL, "Metal", { rz = if k % 2 == 0 then 0.5 else -0.5 })
	end
	box(list, "Padlock", "Block", 0, 4.6, 0.9, 1.7, 1.6, 0.7, "#b58a3c", "Metal")
	for k = 0, 5 do
		local a, b = k / 6 * math.pi, (k + 1) / 6 * math.pi
		rod(list, "PadlockShackle", { math.cos(a) * 0.55, 5.4 + math.sin(a) * 0.7, 0.9 }, { math.cos(b) * 0.55, 5.4 + math.sin(b) * 0.7, 0.9 }, 0.24, STEEL, "Metal")
	end
	box(list, "Keyhole", "Block", 0, 4.5, 1.28, 0.24, 0.6, 0.06, "#1d2530", "SmoothPlastic")
	return list
end
-- The key on its hook, about the hook: a big iron key with a brass tag.
function Places.gateKey(): Out
	local list: Out = {}
	for k = 0, 7 do
		local a, b = k / 8 * math.pi * 2, (k + 1) / 8 * math.pi * 2
		rod(list, "KeyBow", { math.cos(a) * 0.36, math.sin(a) * 0.36, 0 }, { math.cos(b) * 0.36, math.sin(b) * 0.36, 0 }, 0.16, "#d9b23a", "Metal")
	end
	box(list, "KeyShaft", "Block", 0, -1.05, 0, 0.18, 1.5, 0.18, "#d9b23a", "Metal")
	box(list, "KeyTooth", "Block", 0.2, -1.6, 0, 0.36, 0.16, 0.16, "#d9b23a", "Metal")
	box(list, "KeyTooth", "Block", 0.2, -1.3, 0, 0.28, 0.16, 0.16, "#d9b23a", "Metal")
	box(list, "KeyTag", "Block", -0.5, -0.7, 0, 0.5, 0.8, 0.08, "#c43f3a", "Metal", { rz = 0.2 })
	return list
end
-- A tide clock's hand, pointing up from the dial's middle.
function Places.clockHand(): Out
	local list: Out = {}
	box(list, "ClockHand", "Block", 0, 1.7, 0, 0.44, 4, 0.16, "#1d2530", "Metal")
	box(list, "ClockHandTip", "Block", 0, 3.7, 0, 0.9, 0.9, 0.16, "#c43f3a", "Metal", { rz = math.pi / 4 })
	box(list, "ClockHub", "Ball", 0, 0, 0, 0.9, 0.9, 0.9, "#c9a24a", "Metal")
	return list
end

-- Gulls on the wing, for client/Blackgull: each wheels round (x, z) at height y, r out. The first
-- three are over the cliffs at the gate: the only sign of the place from outside.
function Places.birds(): { { [string]: any } }
	local out = {}
	local function add(x: number, y: number, z: number, r: number)
		local n = #out + 1
		table.insert(out, { x = x, y = y, z = z, r = r, look = "gull", speed = (if n % 2 == 0 then 1 else -1) * (0.28 + hash(n, 41) * 0.16), phase = hash(n, 42) * 40, gate = n <= 3 })
	end
	local G = Places.GATE
	add(G.x + 6, G.y + 52, G.z + 18, 26)
	add(G.x - 14, G.y + 44, G.z + 26, 20)
	add(G.x + 22, G.y + 62, G.z + 14, 32)
	for i = 1, 9 do
		local r = Gull.GULLS
		add(Gull.X + r.x + (hash(i, 50) - 0.5) * 60, 34 + hash(i, 51) * 40, Gull.Z + r.z + (hash(i, 52) - 0.5) * 60, 16 + hash(i, 53) * 26)
	end
	for i, q in { { 0, 330 }, { -240, 220 }, { 250, 190 }, { -60, -292 }, { 60, 0 }, { 300, -60 } } do
		add(Gull.X + q[1], 104 + hash(i, 61) * 30, Gull.Z + q[2], 30 + hash(i, 62) * 24)
	end
	add(Gull.LANDING.x, 60, Gull.LANDING.z - 60, 30)
	add(Gull.LANDING.x + 30, 50, Gull.LANDING.z - 90, 22)
	return out
end

-- Where sea mist drifts: { x, y, z, how wide, how thick }.
function Places.mist(): { { number } }
	local G = Places.GATE
	local out = {
		{ G.x, G.y + 1, G.z + 6, 34, 1.2 },
		{ G.x + 24, G.y + 5, G.z + 34, 30, 0.7 },
		{ Gull.LANDING.x, Gull.LAND_Y + 1, Gull.LANDING.z - 20, 60, 0.7 },
	}
	for s = 300, Gull.ASHORE - 100, 420 do
		local x, z = Gull.at(Gull.ROAD, s)
		table.insert(out, { x + (if #out % 2 == 0 then 40 else -40), 8, z, 80, 0.9 })
	end
	for i, q in { { -60, 130 }, { 120, 90 }, { -180, -40 }, { 0, 300 }, { -300, 40 }, { 300, 0 } } do
		table.insert(out, { Gull.X + q[1], TOP + 1, Gull.Z + q[2], 70, 0.5 + (i % 2) * 0.2 })
	end
	return out
end

-- ---- The tunnel --------------------------------------------------------------------------------------------

local function tunnelPieces(out: Out, s0: number, s1: number)
	local T = Gull.TUNNEL
	for s = s0, s1 - 1, 18 do
		local x, z, tx, tz = Gull.at(T, s)
		local floor = Gull.bore(x, z)
		if floor then
			local yaw = math.atan2(-tx, -tz)
			local k = math.floor(s / 18)
			local_(out, x, z, yaw, function(list: Out)
				-- A concrete rib round the bore.
				for _, e in { -1, 1 } do
					box(list, "TunnelRib", "Block", e * 16, floor + 6, 0, 1.6, 15, 2, "#6d747a", "Concrete", { lod = "both" })
					box(list, "RibFoot", "Block", e * 15.6, floor + 0.7, 0, 2.6, 2, 3, "#5c6369", "Concrete", { lod = "near" })
				end
				for q = 0, 6 do
					local a, b = math.pi * q / 7, math.pi * (q + 1) / 7
					span(list, "TunnelRib", "Block", { math.cos(a) * 16, floor + 13 + math.sin(a) * 9.4, 0 }, { math.cos(b) * 16, floor + 13 + math.sin(b) * 9.4, 0 }, 2, 1.6, "#6d747a", "Concrete", { lod = "both" })
				end
				-- Cables along one side, a caged lamp on every other rib (one in three still works).
				for q = 0, 2 do
					box(list, "TunnelCable", "Block", -14.9, floor + 9 + q * 0.7, 9, 0.35, 0.35, 18.2, if q == 1 then "#7a3b30" else "#262c31", "SmoothPlastic", { lod = "near" })
				end
				if k % 2 == 0 then
					local lit = k % 6 == 0
					box(list, "TunnelLampBase", "Block", 14.9, floor + 12, 0, 0.6, 2.4, 2, IRON, "Metal", { lod = "near" })
					box(list, "TunnelLamp", "Egg", 14.2, floor + 12, 0, 1.4, 1.8, 1.5, if lit then "#ffd592" else "#5b5f5c", if lit then "Neon" else "SmoothPlastic", { lod = "both", light = if lit then { range = 46, brightness = 1.3, colour = "#ffbf74" } else nil })
					for q = -1, 1 do
						box(list, "LampCage", "Block", 13.5, floor + 12, q * 0.5, 0.14, 2, 0.14, IRON, "Metal", { lod = "fine" })
					end
				end
				-- The white line down the middle, broken; a kerb at each side; a drip pool.
				box(list, "TunnelLine", "Block", 0, floor + 0.12, 4, 0.7, 0.25, 7, "#b9b6a4", "Concrete", { lod = "near" })
				for _, e in { -1, 1 } do
					box(list, "TunnelKerb", "Block", e * 12.4, floor + 0.35, 9, 1.4, 1.1, 17.6, if k % 2 == 0 then "#7b8287" else "#70777c", "Concrete", { lod = "both" })
				end
				if k % 3 == 1 then
					box(list, "Puddle", "Cylinder", 5 * (if k % 2 == 0 then 1 else -1), floor + 0.1, -2, 0.16, 7, 5, "#2b3d47", "SmoothPlastic", { lod = "near", rz = HALF_PI })
				end
				if k % 4 == 2 then
					barrel(list, -11, floor, 2, if k % 8 == 2 then "#3a6c8a" else "#8a4a38")
				end
				if k % 5 == 3 then
					Kit.crate(list, 10.4, floor, -3, 3.4, 0.4)
				end
			end)
		end
	end
end

-- ---- The landing ------------------------------------------------------------------------------------------

local L = Gull.LANDING
-- The tide clocks: by the tunnel's mouth, and its twin outside the prison's gate. (x, z the world's.)
Places.CLOCKS = {
	{ x = L.x + 25, y = Gull.LAND_Y, z = L.z - 20, yaw = math.atan2(-25, 26), dial = 13.4 },
	{ x = Gull.X + 30, y = TOP, z = Gull.Z + 246, yaw = -0.5, dial = 13.4 },
}
-- Where a player stands who was caught by the sea (or fell), facing the road.
Places.LANDING = { x = L.x - 10, y = Gull.LAND_Y + 0.4, z = L.z - 6, yaw = 0 }

-- A tide clock: an iron clock on two legs, green for the road up, blue for under water. Its hand and
-- the count on its board are client/Blackgull's.
local function clockPieces(out: Out, C: any)
	local y = C.y
	local_(out, C.x, C.z, C.yaw, function(list: Out)
		box(list, "ClockPlinth", "Block", 0, y + 0.8, 0, 7, 2, 5, "#6d757a", "Slate", { lod = "both", solid = true })
		box(list, "ClockPlinth", "Block", 0, y + 2.1, 0, 5.6, 0.8, 3.8, CAP, "Concrete", { lod = "near" })
		for _, s in { -1, 1 } do
			post(list, "ClockLeg", s * 2, y + 2.4, 0, 6.6, 0.8, "#2f5f50", "Metal", { lod = "both", solid = true })
			post(list, "ClockLegRing", s * 2, y + 5.4, 0, 0.6, 1.2, "#c9a24a", "Metal", { lod = "near" })
		end
		box(list, "ClockCase", "Cylinder", 0, y + C.dial, 0, 2, 11.4, 11.4, "#2f5f50", "Metal", { lod = "both", ry = HALF_PI })
		box(list, "ClockRim", "Cylinder", 0, y + C.dial, 0.2, 2, 10.6, 10.6, "#c9a24a", "Metal", { lod = "near", ry = HALF_PI })
		box(list, "ClockFace", "Cylinder", 0, y + C.dial, 0.3, 2, 9.8, 9.8, "#f4ead0", "SmoothPlastic", { lod = "both", ry = HALF_PI })
		-- (Round its face: three of the eight minutes green, the rest blue.)
		for k = 0, 31 do
			local a = (k + 0.5) / 32 * math.pi * 2
			local p = box(list, "ClockBand", "Block", math.sin(a) * 4, y + C.dial + math.cos(a) * 4, 1.36, 0.86, 1.2, 0.12, if k < 12 then "#45b06a" else "#2f6fa8", "SmoothPlastic", { lod = "near" })
			p.rz = -a
		end
		for k = 0, 7 do
			local a = k / 8 * math.pi * 2
			local p = box(list, "ClockTick", "Block", math.sin(a) * 4.1, y + C.dial + math.cos(a) * 4.1, 1.46, 0.26, 1.5, 0.12, "#1d2530", "SmoothPlastic", { lod = "near" })
			p.rz = -a
		end
		box(list, "ClockCrest", "Egg", 0, y + C.dial + 6.2, 0, 3, 2, 1.2, "#c9a24a", "Metal", { lod = "near" })
		-- (The board under it, on which the count shows.)
		box(list, "ClockBoardFrame", "Block", 0, y + 6, 0.5, 11.4, 3.4, 0.7, "#c9a24a", "Metal", { lod = "both" })
		box(list, "ClockBoard", "Block", 0, y + 6, 0.8, 10.8, 2.8, 0.4, "#152029", "Metal", { lod = "both" })
	end)
end

local function landingPieces(out: Out)
	local y = Gull.LAND_Y
	clockPieces(out, Places.CLOCKS[1])
	-- The barrier across the road, its arm up; a board; the keeper's hut, a lifebuoy, coils of rope.
	local_(out, L.x - 16, L.z - 34, 0, function(list: Out)
		box(list, "BarrierPost", "Block", 0, y + 2.6, 0, 2, 5.6, 2, "#d9b23a", "Metal", { lod = "both", solid = true })
		box(list, "BarrierWeight", "Block", -1.8, y + 3.4, 0, 1.6, 2.6, 1.8, IRON, "Metal", { lod = "near" })
		for k = 0, 6 do
			local a = 1.22
			local p = box(list, "BarrierArm", "Block", math.cos(a) * (2 + k * 3), y + 4.6 + math.sin(a) * (2 + k * 3), 0, 3, 0.8, 0.5, if k % 2 == 0 then "#f1ead8" else "#c43f3a", "Metal", { lod = "both" })
			p.rz = a
		end
	end)
	local_(out, L.x - 27, L.z - 22, 0.75, function(list: Out)
		for _, s in { -1, 1 } do
			post(list, "SignPost", s * 6.4, y - 0.4, 0, 10.6, 0.7, WOOD_DARK, "Wood", { lod = "both", solid = true })
		end
		local put = face(list, 0, 0, 7, 0.4, "s")
		Kit.board(put, "ROAD ONLY AT LOW TIDE", 0, y + 7.6, 0.2, 14.6, 3, "#2e4a6b", "#f4ead0")
	end)
	local_(out, L.x - 33, L.z + 8, 1.35, function(list: Out)
		-- (A real room behind its window: ropes, a lantern, the tide tables.)
		Kit.hollow(list, 0, 0, 12, 9, y - 0.3, y + 9, "#7d8c84", { { y0 = y + 0.4, y1 = y + 8.6, wins = { s = { { a = 2.8, y = y + 5, floor = 0, k = 1, w = 3.2, h = 2.8 } } } } }, 91, true, "WoodPlanks")
		Windows.shed(list, y + 0.4, y + 8.6)
		for _, s in { -1, 1 } do
			local r = box(list, "HutRoof", "Block", 0, y + 10.7, s * 2.7, 14, 0.7, 6.7, Kit.SLATE, "Slate", { lod = "both" })
			r.rx = s * 0.5
			for _, e in { -1, 1 } do
				box(list, "HutCorner", "Block", e * 6, y + 4.4, s * 4.5, 0.8, 9.4, 0.8, CAP, "Wood", { lod = "near" })
			end
		end
		box(list, "HutRidge", "Block", 0, y + 12.4, 0, 14.2, 0.5, 1, IRON, "Metal", { lod = "near" })
		local put = face(list, 0, 0, 6, 4.5, "s")
		put("HutDoor", "Block", -2.4, y + 3.7, 0.15, 3.8, 7.2, 0.4, "#4b2f22", "WoodPlanks", { lod = "both" })
		put("HutKnob", "Ball", -1, y + 3.6, 0.5, 0.4, 0.4, 0.4, "#c9a24a", "Metal", { lod = "fine" })
		for _, s in { -1, 1 } do
			put("HutWindowFrame", "Block", 2.8 + s * 1.74, y + 5, 0.1, 0.4, 3.5, 0.3, CAP, "Wood", { lod = "near" })
			put("HutWindowFrame", "Block", 2.8, y + 5 + s * 1.54, 0.1, 3.86, 0.4, 0.3, CAP, "Wood", { lod = "near" })
		end
		put("HutWindowBar", "Block", 2.8, y + 5, 0.4, 0.25, 2.8, 0.2, CAP, "Wood", { lod = "near" })
		Kit.wallLamp(put, -2.4, y + 8.3)
		-- (The lifebuoy on its wall.)
		local side = face(list, 0, 0, 6, 4.5, "e")
		for k = 0, 11 do
			local a, b = k / 12 * math.pi * 2, (k + 1) / 12 * math.pi * 2
			side("Lifebuoy", "Egg", math.sin((a + b) / 2) * 1.5, y + 5 + math.cos((a + b) / 2) * 1.5, 0.4, 1.1, 0.75, 0.7, if k % 3 == 0 then "#c43f3a" else "#f1ead8", "SmoothPlastic", { lod = "near", rz = -(a + b) / 2 })
		end
	end)
	-- Bollards with a chain between them round the landing's edge.
	local last: { number }? = nil
	for k = 0, 16 do
		local a = -0.35 + k / 16 * (math.pi + 0.7)
		local x, z = L.x + math.cos(a) * (L.r - 6), L.z - math.sin(a) * (L.r - 6)
		if math.abs(x - L.x) > 16 and z < L.z + 14 then
			post(out, "Bollard", x, y - 0.6, z, 3.6, 1.6, IRON, "Metal", { lod = "both", solid = true })
			box(out, "BollardCap", "Egg", x, y + 3, z, 2, 1, 2, IRON, "Metal", { lod = "near" })
			local q = last
			if q and math.abs(q[1] - x) < 24 then
				local mx, mz = (q[1] + x) / 2, (q[2] + z) / 2
				rod(out, "Chain", { q[1], y + 2.4, q[2] }, { mx, y + 1.3, mz }, 0.3, STEEL, "Metal", { lod = "near" })
				rod(out, "Chain", { mx, y + 1.3, mz }, { x, y + 2.4, z }, 0.3, STEEL, "Metal", { lod = "near" })
			end
			last = { x, z }
		else
			last = nil
		end
	end
	for i = 0, 2 do
		-- (The west one stands clear of the low tide sign, seen from where the sea puts you back.)
		Kit.lamp(out, L.x + (if i == 1 then -19 else 19), y, L.z - 44 + i * 29 + (if i == 1 then 14 else 0), if i == 1 then HALF_PI else -HALF_PI)
	end
	barrel(out, L.x + 34, y, L.z + 2, "#3a6c8a")
	barrel(out, L.x + 36.6, y, L.z - 1, "#8a4a38")
	Kit.crate(out, L.x + 30, y, L.z + 6, 4, 0.3)
	for i = 0, 13 do
		local a = i / 14 * math.pi * 2 + 0.2
		local x, z = L.x + math.cos(a) * (L.r + 7), L.z - math.sin(a) * (L.r + 7)
		if z < L.z + 4 and math.abs(x - L.x) > 24 then
			Kit.rock(out, x, ground(x, z), z, 5 + hash(i, 5) * 5, i + 3, false, true)
		end
	end
end

-- ---- The low tide road ---------------------------------------------------------------------------------

local DECK = 0.42 -- the deck's top over the ground's
Places.DECK = DECK
local PARK_SIDE = 1 -- which side of the road the car park is on

local function roadPieces(out: Out, s0: number, s1: number, n: number)
	local R = Gull.ROAD
	local function p3(s: number, off: number, up: number): { number }
		local x, z, tx, tz = Gull.at(R, s)
		return { x - tz * off, Gull.roadY(s) + up, z + tx * off }
	end
	local climb = s1 > Gull.ASHORE - 20
	local step = if climb then 8 else 16
	-- The deck, in short lengths where it turns: each runs on far enough to close the wedge between it
	-- and the next at the outside of the bend, and they lie a hair apart so no two tops fight.
	do
		local function heading(s: number): number
			local a, b = p3(math.max(s0 - 4, s - 4), 0, 0), p3(math.min(s1 + 4, s + 4), 0, 0)
			return math.atan2(b[1] - a[1], b[3] - a[3])
		end
		local s, n_ = s0, 0
		while s < s1 - 0.1 do
			local bend = math.abs((heading(math.min(s + 8, s1)) - heading(s) + math.pi) % (math.pi * 2) - math.pi)
			local long = if bend > 0.06 then 4 else step
			local e = math.min(s + long, s1)
			local over = 0.3 + 10.7 * math.tan(math.min(0.5, bend * long / 8) / 2)
			local up = DECK - 1 - (n_ % 2) * 0.03
			span(out, "RoadDeck", "Block", p3(s, 0, up), p3(e, 0, up), 21.4, 2, "#4c545c", "Asphalt", { lod = "both", solid = true })
			out[#out].d += over * 2
			s = e
			n_ += 1
		end
	end
	for s = s0, s1 - 1, step do
		local k = math.floor(s / step + 0.5)
		for _, side in { -1, 1 } do
			-- Kerb stones, a few knocked askew or gone.
			for q = 0, (if climb then 0 else 1) do
				local a = s + q * step / (if climb then 1 else 2)
				local seed = math.floor(a) * 2 + side
				local kx, kz = Gull.toIsland(Gull.at(R, a))
				-- (None across the car park's mouth or in the gateway.)
				local open = kz < 236 or (side == PARK_SIDE and kz < 290 and kx < -34 and kx > -106)
				if not open and hash(seed, 1) > 0.09 then
					local b = a + step / (if climb then 1 else 2)
					local st = span(out, "KerbStone", "Block", p3(a + 0.3, side * 11.6, 0.35), p3(b - 0.3, side * 11.6, 0.35), 2.2, 2.4 + hash(seed, 2) * 0.7, ({ "#6c757e", "#626b74", "#747d86" })[math.floor(hash(seed, 3) * 3) + 1], "Slate", { lod = "both" })
					if hash(seed, 4) > 0.8 then
						st.ry += 0.12
						st.rz = 0.1
					end
					if not climb and hash(seed, 5) > 0.62 then
						local w = p3((a + b) / 2, side * 10.6, DECK + 0.12)
						box(out, "RoadWeed", "Egg", w[1], w[2], w[3], 2, 0.5, 4 + hash(seed, 6) * 3, "#3f7d62", "Grass", { lod = "near", ry = hash(seed, 7) })
					end
				end
			end
		end
		if (if climb then k % 2 == 0 else true) then
			span(out, "RoadDash", "Block", p3(s + 1, 0, DECK + 0.02), p3(s + 7, 0, DECK + 0.02), 0.8, 0.14, "#d8b866", "SmoothPlastic", { lod = "near" })
		end
	end
	-- Marker posts with a lamp, one side then the other, standing clear of the highest tide.
	local first = math.ceil(s0 / 96) * 96
	for s = first, s1 - 1, 96 do
		if s > 40 and s < Gull.ASHORE then
			local side = if (s / 96) % 2 == 0 then 1 else -1
			local f = p3(s, side * 14.2, -3)
			post(out, "MarkerPost", f[1], f[2], f[3], 21, 1.2, WOOD_DARK, "Wood", { lod = "both", solid = true })
			for q = 0, 2 do
				post(out, "MarkerBand", f[1], f[2] + 8 + q * 3.6, f[3], 1.4, 1.36, if q % 2 == 0 then "#c43f3a" else "#f1ead8", "SmoothPlastic", { lod = "near" })
			end
			post(out, "MarkerWeed", f[1], f[2] + 3, f[3], 4, 1.5, "#35604c", "Grass", { lod = "near" })
			box(out, "MarkerLamp", "Block", f[1], f[2] + 22, f[3], 1.7, 2.2, 1.7, "#ffcf7a", "Neon", { lod = "both", light = { range = 34, brightness = 1.2, colour = "#ffc873" } })
			box(out, "MarkerLampCap", "Block", f[1], f[2] + 23.4, f[3], 2.4, 0.5, 2.4, IRON, "Metal", { lod = "near" })
			for _, a in { -1, 1 } do
				for _, b in { -1, 1 } do
					box(out, "MarkerLampBar", "Block", f[1] + a * 0.9, f[2] + 22, f[3] + b * 0.9, 0.2, 2.4, 0.2, IRON, "Metal", { lod = "near" })
				end
			end
		end
	end
	-- Boulders along its foot.
	if not climb then
		for s = s0 + 11, s1 - 1, 27 do
			local seed = math.floor(s)
			local side = if hash(seed, 8) > 0.5 then 1 else -1
			local far = 19 + hash(seed, 9) * 6
			local q = p3(s, side * far, 0)
			Kit.rock(out, q[1], math.max(-3, ground(q[1], q[3])) + 0.4, q[3], 3 + hash(seed, 10) * 3, seed, false, true)
		end
	end
end

-- The prison van the sea caught, nose down over the road's edge.
Places.VAN_S = 1650
local function vanPieces(out: Out)
	local x, z, tx, tz = Gull.at(Gull.ROAD, Places.VAN_S)
	local yaw = math.atan2(tx, tz) - HALF_PI + 0.5
	local list: Out = {}
	local BODY, DARK, PALE = "#5d6f7d", "#3f4c57", "#6d7f8d"
	box(list, "VanBody", "Block", -3, 5.2, 0, 13, 7, 7.4, BODY, "CorrodedMetal", { lod = "both", solid = true })
	box(list, "VanRoof", "Block", -3, 8.9, 0, 12.6, 0.6, 6.8, PALE, "CorrodedMetal", { lod = "both" })
	box(list, "VanCab", "Block", 5.2, 4.2, 0, 4, 5, 7, BODY, "CorrodedMetal", { lod = "both", solid = true })
	box(list, "VanCabRoof", "Block", 5, 6.86, 0, 4, 0.4, 6.7, PALE, "CorrodedMetal", { lod = "near" })
	box(list, "VanScreen", "Block", 7.25, 5.4, 0, 0.2, 2.2, 6, "#1b262e", "SmoothPlastic", { lod = "both" })
	box(list, "VanScreenPost", "Block", 7.3, 5.4, 0, 0.24, 2.3, 0.3, BODY, "CorrodedMetal", { lod = "near" })
	box(list, "VanScreenRim", "Block", 7.3, 6.6, 0, 0.3, 0.26, 6.4, DARK, "CorrodedMetal", { lod = "near" })
	for _, a in { -1.6, 1.5 } do
		box(list, "VanWiper", "Block", 7.4, 4.9, a, 0.1, 0.12, 2.2, "#101417", "SmoothPlastic", { lod = "fine", rx = 0.5 })
	end
	box(list, "VanBonnet", "Block", 8.6, 2.9, 0, 3, 2.4, 6.6, BODY, "CorrodedMetal", { lod = "both" })
	box(list, "VanBonnetRidge", "Block", 8.6, 4.2, 0, 2.9, 0.24, 1.6, PALE, "CorrodedMetal", { lod = "near" })
	box(list, "VanGrille", "Block", 10.12, 3, 0, 0.14, 1.5, 3, "#161c21", "SmoothPlastic", { lod = "near" })
	for k = -3, 3 do
		box(list, "VanGrilleBar", "Block", 10.22, 3, k * 0.42, 0.14, 1.5, 0.14, STEEL, "CorrodedMetal", { lod = "near" })
	end
	box(list, "VanBumper", "Block", 10.4, 1.7, 0, 0.6, 0.8, 7.6, STEEL, "CorrodedMetal", { lod = "near" })
	box(list, "VanFrontPlate", "Block", 10.76, 1.7, 0, 2.2, 0.7, 0.1, "#c4b793", "Metal", { lod = "near", text = "BG 7", tc = "#1d2530", ts = "none", ry = -HALF_PI, pad = 0.08, noFrame = true, dressed = true })
	box(list, "VanSill", "Block", 0, 1.8, 0, 18, 0.8, 7.6, DARK, "CorrodedMetal", { lod = "near" })
	for _, s in { -1, 1 } do
		for _, u in { -6, 6.4 } do
			box(list, "VanTyre", "Cylinder", u, 1.4, s * 3.4, 1.3, 3.6, 3.6, "#1e2225", "SmoothPlastic", { lod = "both", ry = HALF_PI })
			box(list, "VanTyreWall", "Cylinder", u, 1.4, s * 3.42, 1.4, 3.1, 3.1, "#2a2f33", "SmoothPlastic", { lod = "near", ry = HALF_PI })
			box(list, "VanHub", "Cylinder", u, 1.4, s * 4.1, 0.2, 1.8, 1.8, RUST, "CorrodedMetal", { lod = "near", ry = HALF_PI })
			box(list, "VanHubCap", "Cylinder", u, 1.4, s * 4.16, 0.24, 0.7, 0.7, STEEL, "CorrodedMetal", { lod = "near", ry = HALF_PI })
			-- (An arch over each wheel, in five short lengths.)
			for k = 0, 4 do
				local t0, t1 = math.pi * k / 5, math.pi * (k + 1) / 5
				span(list, "VanArch", "Block", { u + math.cos(t0) * 2.1, 1.5 + math.sin(t0) * 2.1, s * 3.85 }, { u + math.cos(t1) * 2.1, 1.5 + math.sin(t1) * 2.1, s * 3.85 }, 0.7, 0.3, DARK, "CorrodedMetal", { lod = "near" })
			end
		end
		for q = 0, 1 do
			box(list, "VanVent", "Block", -6 + q * 5, 7, s * 3.72, 2.8, 1.4, 0.2, "#12181d", "SmoothPlastic", { lod = "near" })
			for _, h in { 6.2, 7.8 } do
				box(list, "VanVentRim", "Block", -6 + q * 5, h, s * 3.78, 3.2, 0.24, 0.26, DARK, "CorrodedMetal", { lod = "near" })
			end
			for b_ = -1, 1 do
				box(list, "VanBar", "Block", -6 + q * 5 + b_ * 0.7, 7, s * 3.86, 0.2, 1.5, 0.2, STEEL, "Metal", { lod = "near" })
			end
		end
		box(list, "VanStripe", "Block", -3, 5.3, s * 3.74, 13, 0.5, 0.12, "#d9b23a", "SmoothPlastic", { lod = "near" })
		box(list, "VanName", "Block", -3.5, 4.3, s * 3.76, 9.4, 1.4, 0.1, BODY, "CorrodedMetal", { lod = "near", t = 1, text = "BLACKGULL PRISON", tc = Kit.CREAM, ts = "none", ry = if s == 1 then math.pi else 0, pad = 0.04 })
		-- The cab's door: its window, handle, step and mirror.
		box(list, "VanDoorWindow", "Block", 5.5, 5.5, s * 3.54, 2.4, 1.8, 0.14, "#12181d", "SmoothPlastic", { lod = "near" })
		for _, a in { 3.6, 7 } do
			box(list, "VanDoorSeam", "Block", a, 4.4, s * 3.53, 0.12, 4.2, 0.1, DARK, "CorrodedMetal", { lod = "near" })
		end
		box(list, "VanDoorHandle", "Block", 4.2, 4.1, s * 3.62, 0.7, 0.2, 0.2, STEEL, "Metal", { lod = "near" })
		box(list, "VanStep", "Block", 2.6, 1.3, s * 3.9, 2.4, 0.24, 0.9, IRON, "DiamondPlate", { lod = "near" })
		rod(list, "VanMirrorArm", { 7, 5, s * 3.5 }, { 7.4, 5.4, s * 4.4 }, 0.16, IRON, "Metal", { lod = "near" })
		box(list, "VanMirror", "Block", 7.4, 5.6, s * 4.5, 0.24, 1.3, 0.8, IRON, "Metal", { lod = "near" })
		box(list, "VanLampRim", "Cylinder", 10.1, 3, s * 2.45, 0.4, 1.5, 1.5, DARK, "CorrodedMetal", { lod = "near" })
		box(list, "VanLamp", "Cylinder", 10.2, 3, s * 2.45, 0.4, 1.15, 1.15, "#a9a690", "SmoothPlastic", { lod = "near" })
		-- Its back doors, one left ajar: windows, bars, hinges.
		local open = if s == 1 then 0.35 else 0
		local cu, cv = -9.6 - math.sin(open) * 1.7, s * (3.5 - math.cos(open) * 1.7)
		box(list, "VanBackDoor", "Block", cu, 5.1, cv, 0.24, 6, 3.4, PALE, "CorrodedMetal", { lod = "near", ry = s * open })
		box(list, "VanBackWindow", "Block", cu - 0.12, 6.9, cv, 0.1, 1.3, 1.8, "#12181d", "SmoothPlastic", { lod = "near", ry = s * open })
		for k = -1, 1 do
			box(list, "VanBackBar", "Block", cu - 0.22 + k * 0.5 * s * math.sin(open), 6.9, cv + k * 0.5 * math.cos(open), 0.12, 1.3, 0.14, STEEL, "Metal", { lod = "fine", ry = s * open })
		end
		box(list, "VanBackHandle", "Block", cu - 0.24 - 1.1 * math.sin(open), 4.7, cv - s * 1.1 * math.cos(open), 0.2, 1.1, 0.2, IRON, "Metal", { lod = "near", ry = s * open })
		box(list, "VanTailLamp", "Block", -9.56, 2.5, s * 3.3, 0.2, 0.8, 0.5, "#8a2f2a", "SmoothPlastic", { lod = "near" })
		-- What the sea's left on it: weed hung from the roof and the sill, barnacles in clumps.
		for k = 0, 3 do
			local a = -8 + k * 2.9 + s * 0.6
			local hang = 1.4 + hash(k, 5 + s) * 1.2
			box(list, "VanWeed", "Block", a, 9.1 - hang / 2, s * 3.8, 0.5 + hash(k, 3) * 0.5, hang, 0.12, if k % 2 == 0 then "#35604c" else "#43705a", "Grass", { lod = "near", rz = (hash(k, 9) - 0.5) * 0.3 })
			box(list, "VanWeed", "Block", -3.9 + k * 1.9, 1.5, s * 3.86, 0.7, 1.4 + hash(k, 6 + s), 0.12, "#35604c", "Grass", { lod = "near", rz = (hash(k, 8) - 0.5) * 0.4 })
		end
		for k = 0, 8 do
			local at = if k < 5 then -2.4 else 2.6
			box(list, "Barnacle", "Egg", at + (hash(k, 11 + s) - 0.5) * 2, 2.3 + hash(k, 12) * 0.9, s * 3.74, 0.34 + hash(k, 13) * 0.2, 0.34 + hash(k, 14) * 0.2, 0.3, if k % 2 == 0 then "#6f756f" else "#7f8278", "Slate", { lod = "fine" })
		end
	end
	box(list, "VanBeaconBase", "Block", 4.6, 7.16, 0, 1.4, 0.24, 3.8, IRON, "Metal", { lod = "near" })
	for _, s in { -1, 1 } do
		box(list, "VanBeacon", "Egg", 4.6, 7.6, s * 1.1, 1, 0.9, 1.2, "#3f6da8", "SmoothPlastic", { lod = "near" })
	end
	for _, a in { -8, -5, -2, 1 } do
		box(list, "VanRoofRib", "Block", a, 9.24, 0, 0.4, 0.2, 6.6, DARK, "CorrodedMetal", { lod = "near" })
	end
	-- Up close all but its name and what the sea left on it is the real van (tools/servicecars), rusted.
	for _, p in list do
		if p.n == "VanName" then
			p.v += if p.v > 0 then 0.1 else -0.1
			p.y -= 0.45
		elseif p.n ~= "VanWeed" and p.n ~= "Barnacle" then
			p.instead = "svc:prisonvan"
		end
	end
	box(list, "PrisonVan", "Car", 0.4, -0.4, 0, 1, 1, 1, BODY, "CorrodedMetal", { lod = "near", car = "svc:prisonvan", sc = 1, rust = RUST, ry = HALF_PI })
	-- (Its front wheels on the road, the back ones hung up on the kerb.)
	Kit.tip(list, 1, -0.1, 0.07)
	for _, p in list do
		p.y += Gull.ROAD_Y + DECK + 1.05
	end
	place(out, list, x - tz * 11, z + tx * 11, yaw)
end

-- ---- The wall, its towers and the gatehouse --------------------------------------------------------------

local P = Gull.PRISON
local WALL_H, WALL_T = 28, 7
Places.TOWERS = { { P.x0, P.z1, "n", 1 }, { P.x1, P.z1, "n", 2 }, { P.x0, P.z0, "s", 3 }, { P.x1, P.z0, "s", 4 } }

-- A length of the wall from (u0, v0) to (u1, v1).
local function wallPieces(out: Out, u0: number, v0: number, u1: number, v1: number)
	local along = math.abs(u1 - u0) > math.abs(v1 - v0)
	local len = math.max(math.abs(u1 - u0), math.abs(v1 - v0))
	local mu, mv = (u0 + u1) / 2, (v0 + v1) / 2
	local list: Out = {}
	box(list, "PrisonWall", "Block", 0, TOP + WALL_H / 2 - 2, 0, len, WALL_H + 4, WALL_T, STONE, "Brick", { lod = "both", solid = true })
	box(list, "WallCap", "Block", 0, TOP + WALL_H + 0.6, 0, len, 1.6, WALL_T + 2, CAP, "Concrete", { lod = "both", solid = true })
	box(list, "WallFoot", "Block", 0, TOP + 0.8, 0, len, 5, WALL_T + 1.6, "#737b82", "Concrete", { lod = "both", solid = true })
	for _, s in { -1, 1 } do
		box(list, "WallCourse", "Block", 0, TOP + 19, s * (WALL_T / 2 + 0.1), len, 0.9, 0.6, CAP, "Concrete", { lod = "near" })
		local n = math.max(1, math.floor(len / 24))
		for k = 0, n - 1 do
			local a = (k + 0.5 - n / 2) * len / n
			box(list, "WallPier", "Block", a, TOP + 11.5, s * (WALL_T / 2 + 0.5), 4, 23, 1.6, "#7e868d", "Brick", { lod = "both" })
			box(list, "PierCap", "Block", a, TOP + 23.3, s * (WALL_T / 2 + 0.6), 4.8, 0.9, 2, CAP, "Concrete", { lod = "near" })
			local seed = math.floor(u0 + v0 * 3) + k * 7 + s
			if hash(seed, 1) > 0.45 then
				-- (Patches where the face has gone, damp and moss.)
				box(list, "WallPatch", "Block", a + 10, TOP + 7 + hash(seed, 2) * 12, s * (WALL_T / 2 + 0.03), 3 + hash(seed, 3) * 5, 2 + hash(seed, 4) * 3, 0.14, if hash(seed, 5) > 0.5 then "#737b82" else "#99a0a5", "Brick", { lod = "near" })
			end
			if hash(seed, 6) > 0.5 then
				box(list, "WallMoss", "Egg", a + 7, TOP + 3.4, s * (WALL_T / 2 + 0.6), 7, 2, 1.4, "#4f6b4a", "Grass", { lod = "near" })
			end
		end
	end
	Kit.wire(list, { -len / 2, TOP + WALL_H + 1.4, 0 }, { len / 2, TOP + WALL_H + 1.4, 0 })
	place(out, list, mu, mv, if along then 0 else HALF_PI)
end

local GATE_V = P.z1
Places.GATEHOUSE = { half = 17, door = 26 }
-- The windows of the solid parts with rooms in them: each tower's two over the gate, the covered ways'.
local function one(a: number, y: number, w: number, h: number, k: number): any
	return { a = a, y = y, w = w, h = h, floor = 0, k = k }
end
local GATE_WINDOW = { one(0, TOP + 26, 5, 8, 1) }
local function gatehouseWalls(out: Out)
	local rooms = { { y0 = TOP + 20.4, y1 = TOP + 32.6, wins = { s = GATE_WINDOW, n = GATE_WINDOW } } }
	for _, q in { -1, 1 } do
		local list = table.clone(rooms)
		if q == 1 then
			-- (The visitors' booth, behind its hatch.)
			table.insert(list, 1, { y0 = TOP + 0.6, y1 = TOP + 14, wins = { s = { one(-5.4, TOP + 6.8, 3.6, 3.8, 1) } } })
			Windows.booth(out, 27 - 4.4, GATE_V + 11, TOP + 0.6, TOP + 14, 7)
		end
		Kit.hollow(out, q * 27, GATE_V, 20, 26, TOP - 4, TOP + 42, "#858d95", list, 40 + q, true)
		Windows.guardRoom(out, q * 27, GATE_V, 20, 26, TOP + 20.4, TOP + 32.6)
	end
end
local LINKS = {
	{ u = 117, v = -124, w = 26, d = 14, c = Kit.GREYBRICK, wins = { s = { one(0, TOP + 8, 7, 6, 1) } } },
	{ u = 138, v = -67.5, w = 14, d = 47, c = "#8f7e72", wins = {
		e = { one(-14, TOP + 8, 6, 6, 1), one(0, TOP + 8, 6, 6, 2), one(14, TOP + 8, 6, 6, 3) },
		w = { one(-14, TOP + 8, 6, 6, 1), one(0, TOP + 8, 6, 6, 2), one(14, TOP + 8, 6, 6, 3) },
	} },
}
local function linkWalls(out: Out, i: number)
	local L = LINKS[i]
	Kit.hollow(out, L.u, L.v, L.w, L.d, TOP - 2, TOP + 14, L.c, { { y0 = TOP + 0.4, y1 = TOP + 13, wins = L.wins } }, 70 + i, true)
	local along = L.w > L.d
	Windows.passage(out, L.u, L.v, math.max(L.w, L.d) - 4, math.min(L.w, L.d) - 4, TOP + 0.4, TOP + 13, along, if along then 1 else 2)
end
-- The foghorn keeper's hut, standing on the ground at y.
local HUT_U, HUT_V = -20, -292
local function hutShell(y: number): any
	return { u = HUT_U, v = HUT_V, w = 34, d = 26, y = y, h = 14, c = "#cfcabd", m = "Concrete", floors = 1, first = 7, step = 14, win = { 4, 5 }, lit = 0.7, seed = 7, bay = 13, plain = true, doors = { { side = "s", a = 0, w = 6, h = 9 } } }
end
local function gatehousePieces(out: Out)
	local H = 42
	for _, q in { -1, 1 } do
		local u = q * 27
		box(out, "GateTowerFoot", "Block", u, TOP + 1.4, GATE_V, 21.4, 6, 27.4, "#6f777e", "Concrete", { lod = "both", solid = true })
		box(out, "GateTowerHead", "Block", u, TOP + H, GATE_V, 23, 3, 29, CAP, "Concrete", { lod = "both" })
		box(out, "GateTowerBand", "Block", u, TOP + 18, GATE_V, 20.8, 1, 26.8, CAP, "Concrete", { lod = "near" })
		for _, side in { "s", "n", "e", "w" } do
			local put, wide = face(out, u, GATE_V, 11.5, 14.5, side)
			for k = 0, 3 do
				put("Battlement", "Block", (k - 1.5) * (wide - 3.4) / 3, TOP + H + 3.7, -1, 3.4, 4.4, 2, STONE, "Brick", { lod = "both" })
				put("BattlementCap", "Block", (k - 1.5) * (wide - 3.4) / 3, TOP + H + 6, -1, 4, 0.5, 2.6, CAP, "Concrete", { lod = "near" })
			end
			local wall = face(out, u, GATE_V, 10, 13, side)
			for k = 0, 6 do
				for _, e in { -1, 1 } do
					local half = if side == "s" or side == "n" then 10 else 13
					wall("CornerStone", "Block", e * (half - 1.2), TOP + 6.6 + k * 5, 0.12, if k % 2 == 0 then 3 else 2.2, 2.6, 0.4, CAP, "Concrete", { lod = "near" })
				end
			end
			if side == "s" or side == "n" then
				Kit.window(wall, 0, TOP + 26, 5, 8, 40 + q)
				wall("ArrowSlit", "Block", 0, TOP + 10, 0.08, 1.4, 7, 0.3, Kit.GLASS, "SmoothPlastic", { lod = "near" })
				Kit.wallLamp(wall, 0, TOP + 16.5)
			end
		end
	end
	-- The bridge over the gateway, its name and the raised portcullis.
	box(out, "GateBridge", "Block", 0, TOP + 34, GATE_V, 34, 13, 20, "#858d95", "Brick", { lod = "both", solid = true })
	box(out, "GateBridgeCap", "Block", 0, TOP + 41, GATE_V, 34.4, 1.6, 22, CAP, "Concrete", { lod = "both" })
	for _, side in { "s", "n" } do
		local put = face(out, 0, GATE_V, 17, 10, side)
		for k = 0, 8 do
			-- (A shallow arch of voussoirs under it.)
			local a = (k - 4) * 3.8
			local st = put("GateArch", "Block", a, TOP + 27.4 - (a / 17) ^ 2 * 3.4, 0.3, 4, 3, if k % 2 == 0 then 1.02 else 0.9, if k % 2 == 0 then CAP else "#868e95", "Concrete", { lod = "near" })
			st.rz = (if side == "s" then -1 else 1) * 0
		end
		put("NameStone", "Block", 0, TOP + 34.8, 0.5, 33, 6.6, 0.9, "#39434d", "Slate", { lod = "both" })
		put("NameStoneRim", "Block", 0, TOP + 38.4, 0.7, 34, 0.7, 1.4, CAP, "Concrete", { lod = "near" })
		put("NameStoneRim", "Block", 0, TOP + 31.2, 0.7, 34, 0.7, 1.4, CAP, "Concrete", { lod = "near" })
		Kit.words(put, if side == "s" then "BLACKGULL PRISON" else "NO WAY OUT", 0, TOP + 34.8, 1.02, 31, 5.4)
		for k = -1, 2 do
			put("BridgeBattlement", "Block", (k - 0.5) * 8.6, TOP + 43.6, -1.6, 4, 4, 2.4, STONE, "Brick", { lod = "both" })
		end
	end
	for k = -7, 7 do
		box(out, "Portcullis", "Block", k * 2.2, TOP + 26.6, GATE_V + 5, 0.6, 8, 0.6, IRON, "Metal", { lod = "near" })
		box(out, "PortcullisTip", "Block", k * 2.2, TOP + 22.4, GATE_V + 5, 0.4, 1, 0.4, STEEL, "Metal", { lod = "near" })
	end
	for k = 0, 1 do
		box(out, "PortcullisBar", "Block", 0, TOP + 24.4 + k * 3, GATE_V + 5, 33.6, 0.6, 0.8, IRON, "Metal", { lod = "near" })
	end
	do
		-- (The tide clock's twin: worked in the world's own frame, as the landing's is.)
		local list: Out = {}
		clockPieces(list, Places.CLOCKS[2])
		for _, p in list do
			p.u -= Gull.X
			p.v -= Gull.Z
			table.insert(out, p)
		end
	end
	-- The visitors' window with its book, and a sentry box outside.
	local put = face(out, 27, GATE_V, 10, 13, "s")
	put("BookShelf", "Block", -5.6, TOP + 4, 1.4, 5, 0.5, 3, WOOD, "Wood", { lod = "near", solid = true })
	put("ShelfLip", "Block", -5.6, TOP + 4, 2.96, 5.2, 0.7, 0.2, WOOD_DARK, "Wood", { lod = "near" })
	for _, s in { -1, 1 } do
		local prop = put("ShelfProp", "Block", -5.6 + s * 1.9, TOP + 2.7, 1.1, 0.4, 0.4, 3.1, IRON, "Metal", { lod = "near" })
		prop.rx = -0.85
	end
	for _, s in { -1, 1 } do
		put("HatchReveal", "Block", -5.4 + s * 1.95, TOP + 6.8, 0.06, 0.4, 4.4, 0.3, CAP, "Concrete", { lod = "near" })
		put("HatchReveal", "Block", -5.4, TOP + 6.8 + s * 2.05, 0.06, 4.3, 0.4, 0.3, CAP, "Concrete", { lod = "near" })
	end
	for k = -1, 1 do
		put("HatchBar", "Block", -5.4 + k * 0.9, TOP + 6.8, 0.4, 0.24, 3.8, 0.24, IRON, "Metal", { lod = "fine" })
	end
	Kit.board(put, "VISITORS", -5.2, TOP + 10.4, 0.3, 5.4, 1.4, "#234a3c", Kit.CREAM)
	local_(out, -42, GATE_V + 24, 0.2, function(list: Out)
		box(list, "SentryBack", "Block", 0, TOP + 5, -2.4, 6, 10, 0.6, "#2e4a6b", "WoodPlanks", { lod = "both", solid = true })
		for _, s in { -1, 1 } do
			box(list, "SentrySide", "Block", s * 2.8, TOP + 5, 0, 0.6, 10, 5.4, "#2e4a6b", "WoodPlanks", { lod = "both", solid = true })
			box(list, "SentryStripe", "Block", s * 3.1, TOP + 5, 2, 0.2, 10, 1.2, "#f1ead8", "WoodPlanks", { lod = "near" })
		end
		box(list, "SentryRoof", "Block", 0, TOP + 10.6, 0, 7.6, 1, 7, Kit.SLATE, "Slate", { lod = "both" })
		box(list, "SentryRoof", "Block", 0, TOP + 11.5, 0, 4.6, 1, 4.2, Kit.SLATE, "Slate", { lod = "near" })
	end)
end

-- ---- The buildings -------------------------------------------------------------------------------------------

Places.BLOCKC = { u = 62, v = -8, w = 204, d = 72, h = 58, door = 12 }
Places.CANTEEN = { u = -140, v = 14, w = 96, d = 82, h = 26 }
Places.LIBRARY = { u = -132, v = -116, w = 134, d = 62, h = 40 }
Places.PLATES = { u = 48, v = -124, w = 112, d = 62, h = 26 }
Places.CONTROL = { u = 166, v = -124, w = 72, d = 66, h = 36 }

-- (A building's four walls and its roof with what's on them, one spot.)
local function blockPieces(out: Out)
	local B = Places.BLOCKC
	local a = B.door - B.u -- (the main door, along the +v side)
	Kit.shell(out, shared("PrisonRooms").SHELL)
	Kit.gable(out, B.u, B.v, B.w, B.d, TOP + B.h, 20, Kit.BRICK, 7, { -70, 48 })
	local put = face(out, B.u, B.v, B.w / 2, B.d / 2, "s")
	-- The porch round the main door (its leaves are client/Blackgull's: they roll open), the light
	-- sensor's hood over it, the block's name.
	for _, s in { -1, 1 } do
		put("PorchPier", "Block", a + s * 13.4, TOP + 13, 1.4, 5.6, 26, 3.6, "#858d95", "Brick", { lod = "both", solid = true })
		put("PorchPierCap", "Block", a + s * 13.4, TOP + 26.4, 1.5, 6.8, 1.2, 4.6, CAP, "Concrete", { lod = "both" })
		put("PorchPierFoot", "Block", a + s * 13.4, TOP + 1.2, 1.5, 6.6, 3, 4.4, "#6f777e", "Concrete", { lod = "near" })
	end
	put("PorchLintel", "Block", a, TOP + 22.6, 1.2, 21.4, 5.2, 3.2, CAP, "Concrete", { lod = "both" })
	put("PorchHood", "Block", a, TOP + 34.4, 2, 12, 1.2, 5, CAP, "Concrete", { lod = "both" })
	for _, s in { -1, 1 } do
		put("HoodBracket", "Block", a + s * 4.6, TOP + 33, 1.4, 0.9, 2, 3, IRON, "Metal", { lod = "near" })
	end
	put("SensorPlate", "Block", a, TOP + 29.4, 0.4, 8, 7.4, 0.9, IRON, "Metal", { lod = "both" })
	put("SensorRing", "Cylinder", a, TOP + 29.4, 1, 1, 6, 6, STEEL, "Metal", { lod = "both", ry = HALF_PI })
	put("SensorCable", "Block", a + 5, TOP + 26.6, 0.5, 2.6, 0.5, 0.5, "#c43f3a", "SmoothPlastic", { lod = "near" })
	put("NameStone", "Block", 0, TOP + 53.4, 0.5, 52, 6.4, 0.9, "#39434d", "Slate", { lod = "both" })
	Kit.words(put, "CELL BLOCK C", 0, TOP + 53.4, 1.02, 50, 5.4)
	local pier = face(out, B.u, B.v, B.w / 2, B.d / 2 + 3.1, "s")
	Kit.wallLamp(pier, a - 13.4, TOP + 20)
	Kit.wallLamp(pier, a + 13.4, TOP + 20)
	-- A fire escape down its far end.
	local east = face(out, B.u, B.v, B.w / 2, B.d / 2, "e")
	for f = 1, 2 do
		local y = TOP + 1 + f * 17
		east("EscapeDeck", "Block", 0, y, 3, 26, 0.6, 6, IRON, "DiamondPlate", { lod = "near" })
		for _, h in { 1.8, 3.6 } do
			east("EscapeRail", "Block", 0, y + h, 5.8, 26, 0.3, 0.3, STEEL, "Metal", { lod = "near" })
		end
		for k = 0, 6 do
			east("EscapePost", "Block", -12.8 + k * 4.27, y + 1.8, 5.8, 0.3, 3.8, 0.3, STEEL, "Metal", { lod = "near" })
		end
		-- (Its stair, between two strings.)
		local way = if f == 1 then -1 else 1
		for _, o in { 1.1, 4.9 } do
			local string_ = east("EscapeString", "Block", way * 1.55, y - 8.83, o, 26.6, 0.9, 0.3, IRON, "Metal", { lod = "near" })
			string_.rz = way * math.atan2(1.65, 2.1)
		end
		for k = 0, 9 do
			east("EscapeStep", "Block", (if f == 1 then -1 else 1) * (11 - k * 2.1), y - 1.4 - k * 1.65, 3, 2, 0.4, 4, IRON, "DiamondPlate", { lod = "near" })
		end
	end
end

local function canteenPieces(out: Out)
	local B = Places.CANTEEN
	Kit.shell(out, SHELLS.canteen)
	Kit.flatRoof(out, B.u, B.v, B.w, B.d, TOP + B.h, 21)
	local put = face(out, B.u, B.v, B.w / 2, B.d / 2, "s")
	Kit.doors(put, -26, TOP, 12, 13, "#4b5f52", "CanteenDoor", true)
	Kit.board(put, "CANTEEN", 16, TOP + 21.4, 0.5, 30, 4.4, "#39434d", Kit.CREAM)
	Kit.wallLamp(put, -26, TOP + 18.4)
	-- The kitchen's chimney and extractor, bins at its side.
	box(out, "KitchenFlue", "Block", B.u - 30, TOP + B.h + 7, B.v - 24, 6, 14, 6, "#6f7a73", "Brick", { lod = "both" })
	box(out, "FlueCap", "Block", B.u - 30, TOP + B.h + 14.4, B.v - 24, 7.4, 0.9, 7.4, CAP, "Concrete", { lod = "near" })
	for k = 0, 2 do
		local u, v = B.u - 51 - 3, B.v + 10 - k * 6
		box(out, "Bin", "Block", u, TOP + 2.6, v, 4.4, 5, 5, "#3d5547", "Metal", { lod = "both", solid = true })
		box(out, "BinLid", "Block", u + 0.2, TOP + 5.3, v, 5, 0.5, 5.4, "#2c4036", "Metal", { lod = "near", rz = if k == 1 then 0.25 else 0 })
		box(out, "BinRim", "Block", u, TOP + 4.6, v, 4.7, 0.3, 5.3, IRON, "Metal", { lod = "near" })
	end
end

local function libraryPieces(out: Out)
	local B = Places.LIBRARY
	Kit.shell(out, SHELLS.library)
	Kit.flatRoof(out, B.u, B.v, B.w, B.d, TOP + B.h, 31)
	local put = face(out, B.u, B.v, B.w / 2, B.d / 2, "s")
	Kit.doors(put, -36, TOP, 11, 13, "#5b3a2a", "LibraryDoor", true)
	Kit.doors(put, 36, TOP, 11, 13, "#d9d5c6", "InfirmaryDoor", true)
	Kit.board(put, "LIBRARY", -36, TOP + 18.2, 0.5, 19, 3.4, "#39434d", Kit.CREAM)
	Kit.board(put, "INFIRMARY", 36, TOP + 18.2, 0.5, 21, 3.4, "#a83a38", Kit.CREAM)
	-- (A water butt between them, and a bench.)
	post(out, "WaterButt", B.u, TOP, B.v + 34, 6, 4.4, WOOD, "WoodPlanks", { lod = "both", solid = true })
	for _, h in { 0.8, 3, 5.2 } do
		post(out, "ButtHoop", B.u, TOP + h, B.v + 34, 0.4, 4.6, IRON, "Metal", { lod = "near" })
	end
end

local function platesPieces(out: Out)
	local B = Places.PLATES
	Kit.shell(out, SHELLS.plates)
	-- A saw-tooth roof, its glass facing west and lit from inside.
	local n = 6
	local w = B.w / n
	for k = 0, n - 1 do
		local u = B.u - B.w / 2 + k * w
		box(out, "SawBase", "Block", u + w / 2, TOP + B.h - 0.4, B.v, w, 1, B.d - 1, "#46525f", "Slate", { lod = "both", solid = true })
		local slope = math.atan2(9, w)
		local p = box(out, "SawSlope", "Block", u + w / 2, TOP + B.h + 4.7, B.v, math.sqrt(w * w + 81) + 0.8, 0.8, B.d + 1.6, "#46525f", "Slate", { lod = "both" })
		p.rz = -slope
		box(out, "SawGlass", "Block", u + 0.3, TOP + B.h + 4.4, B.v, 0.4, 7.4, B.d - 3, "#ffd08a", "Neon", { lod = "both", t = 0.1 })
		for q = 0, 6 do
			box(out, "SawGlassBar", "Block", u + 0.05, TOP + B.h + 4.4, B.v - B.d / 2 + 2 + q * (B.d - 4) / 6, 0.4, 7.8, 0.5, IRON, "Metal", { lod = "near" })
		end
		for _, s in { -1, 1 } do
			-- (Its ends, closed in three steps under the slope.)
			for q = 0, 3 do
				local h = 9 * (1 - (q + 0.5) / 4)
				box(out, "SawEnd", "Block", u + w * (q + 0.5) / 4, TOP + B.h + h / 2, B.v + s * (B.d / 2 - 0.8), w / 4, h, 1.4, Kit.GREYBRICK, "Brick", { lod = "both" })
			end
		end
	end
	local put = face(out, B.u, B.v, B.w / 2, B.d / 2, "s")
	Kit.doors(put, 0, TOP, 16, 15, "#46606e", "PlateShopDoor", true)
	Kit.board(put, "PLATE SHOP", 0, TOP + 21.8, 0.5, 32, 4.2, "#39434d", Kit.CREAM)
	Kit.wallLamp(put, -11, TOP + 14)
	Kit.wallLamp(put, 11, TOP + 14)
	-- Old number plates nailed up by its door.
	for i, t in { "BG 1021", "HI 4 NOW", "GULL 7" } do
		put("OldPlate", "Block", 15.4, TOP + 1.6 + i * 3, 0.2, 5, 2.3, 0.2, if i % 2 == 0 then "#d9b23a" else "#e8e4d6", "Metal", { lod = "near", text = t, tc = "#1d2530", ts = "none", ry = math.pi, pad = 0.14, px = 30, noFrame = true, dressed = true })
	end
	-- The covered way across to the control room.
	box(out, "LinkRoof", "Block", 117, TOP + 14.6, -124, 26, 1.2, 16, Kit.SLATE, "Slate", { lod = "both" })
	local link = face(out, 117, -124, 13, 7, "s")
	Kit.window(link, 0, TOP + 8, 7, 6, 77)
end

local function controlPieces(out: Out)
	local B = Places.CONTROL
	Kit.shell(out, SHELLS.control)
	Kit.flatRoof(out, B.u, B.v, B.w, B.d, TOP + B.h, 51)
	-- A long lit window round its upper floor, and the mast on its roof.
	for _, side in { "s", "e", "n", "w" } do
		local put, wide = face(out, B.u, B.v, B.w / 2, B.d / 2, side)
		for _, s in { -1, 1 } do
			put("ControlFrame", "Block", 0, TOP + 26 + s * 4.3, 0.1, wide - 7.98, 0.7, 0.6, IRON, "Metal", { lod = "both" })
			put("ControlFrame", "Block", s * (wide / 2 - 4.4), TOP + 26, 0.1, 0.7, 7.9, 0.6, IRON, "Metal", { lod = "both" })
		end
		local n = 6
		for k = 1, n - 1 do
			put("ControlMullion", "Block", (k / n - 0.5) * (wide - 9.4), TOP + 26, 0.55, 0.6, 8.4, 0.5, IRON, "Metal", { lod = "near" })
		end
		put("ControlSill", "Block", 0, TOP + 21, 0.7, wide - 6, 1, 1.8, CAP, "Concrete", { lod = "near" })
	end
	local put = face(out, B.u, B.v, B.w / 2, B.d / 2, "s")
	Kit.doors(put, -14, TOP, 10, 12, "#46606e", "ControlDoor", true)
	Kit.board(put, "CONTROL ROOM", 14, TOP + 16.6, 0.5, 26, 3.4, "#39434d", Kit.CREAM)
	local mu, mv = B.u + 20, B.v - 14
	local my = TOP + B.h
	for k = 0, 5 do
		local w = 5 - k * 0.7
		for _, q in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
			local x = 5 - (k + 1) * 0.7
			rod(out, "MastLeg", { mu + q[1] * w / 2, my + k * 6, mv + q[2] * w / 2 }, { mu + q[1] * x / 2, my + (k + 1) * 6, mv + q[2] * x / 2 }, 0.4, "#c43f3a", "Metal", { lod = "both" })
		end
		for _, s in { -1, 1 } do
			rod(out, "MastBrace", { mu - w / 2, my + k * 6, mv + s * w / 2 }, { mu + w / 2, my + (k + 1) * 6, mv + s * w / 2 }, 0.22, "#f1ead8", "Metal", { lod = "near" })
			rod(out, "MastBrace", { mu + s * w / 2, my + k * 6, mv + w / 2 }, { mu + s * w / 2, my + (k + 1) * 6, mv - w / 2 }, 0.22, "#f1ead8", "Metal", { lod = "near" })
		end
	end
	box(out, "MastLamp", "Ball", mu, my + 37, mv, 1.6, 1.6, 1.6, "#ff5a3c", "Neon", { lod = "both" })
	-- The corridor down to the cell block.
	box(out, "LinkRoof", "Block", 138, TOP + 14.6, -67.5, 16, 1.2, 47, Kit.SLATE, "Slate", { lod = "both" })
	for _, side in { "e", "w" } do
		local link = face(out, 138, -67.5, 7, 23.5, side)
		for k = -1, 1 do
			Kit.window(link, k * 14, TOP + 8, 6, 6, 80 + k)
		end
	end
end

-- ---- The yard ----------------------------------------------------------------------------------------------

Places.LAMP = { u = -60, y = TOP + 34, v = 168 } -- the third searchlight, the one you turn
Places.COURT = { u = 110, v = 122, w = 92, d = 56 }
Places.COAL = { u = -190, v = 130 }

local function platformPieces(out: Out)
	-- The searchlight platform: a steel frame with stairs up it, by the front wall.
	local u, v, H = -68, 176, 29
	for _, a in { -1, 1 } do
		for _, b in { -1, 1 } do
			box(out, "PlatformLeg", "Block", u + a * 8, TOP + H / 2, v + b * 8, 1.4, H, 1.4, IRON, "Metal", { lod = "both", solid = true })
			box(out, "PlatformFoot", "Block", u + a * 8, TOP + 0.5, v + b * 8, 3, 1.4, 3, CAP, "Concrete", { lod = "near" })
		end
		for k = 0, 1 do
			rod(out, "PlatformBrace", { u + a * 8, TOP + 1 + k * 14, v - 8 }, { u + a * 8, TOP + 15 + k * 14, v + 8 }, 0.5, STEEL, "Metal", { lod = "near" })
			rod(out, "PlatformBrace", { u + a * 8, TOP + 1 + k * 14, v + 8 }, { u + a * 8, TOP + 15 + k * 14, v - 8 }, 0.5, STEEL, "Metal", { lod = "near" })
		end
	end
	box(out, "PlatformDeck", "Block", u, TOP + H, v, 20, 0.8, 20, IRON, "DiamondPlate", { lod = "both", solid = true })
	for _, side in { "s", "n", "e", "w" } do
		local put = face(out, u, v, 10, 10, side)
		-- (Open where the stairs come up, on the west side.)
		local w = if side == "w" then 13 else 20
		local a = if side == "w" then -3.5 else 0
		put("RailTop", "Block", a, TOP + H + 4, -0.3, w, 0.45, 0.45, "#d9b23a", "Metal", { lod = "both", solid = true })
		put("RailMid", "Block", a, TOP + H + 2.3, -0.3, w, 0.3, 0.3, "#d9b23a", "Metal", { lod = "near" })
		for k = 0, 4 do
			put("RailPost", "Block", a - w / 2 + 0.25 + k * (w - 0.5) / 4, TOP + H + 2.2, -0.3, 0.4, 4, 0.4, "#d9b23a", "Metal", { lod = "near" })
		end
	end
	-- Stairs from the yard: one flight along the front wall, then up to the deck's west side.
	local n = 26
	for k = 0, n do
		local t = k / n
		box(out, "PlatformStep", "Block", u - 46 + t * 34, TOP + 0.4 + t * (H - 0.4), v + 6.6, 34 / n + 0.7, 0.5, 5.4, STEEL, "DiamondPlate", { lod = "both", solid = true })
	end
	for _, s in { -1, 1 } do
		span(out, "StairBeam", "Block", { u - 46, TOP - 0.2, v + 6.6 + s * 2.8 }, { u - 11, TOP + H - 0.6, v + 6.6 + s * 2.8 }, 0.5, 1.4, IRON, "Metal", { lod = "both" })
		span(out, "StairRail", "Block", { u - 46, TOP + 4.2, v + 6.6 + s * 2.8 }, { u - 11, TOP + H + 4, v + 6.6 + s * 2.8 }, 0.4, 0.4, "#d9b23a", "Metal", { lod = "near" })
		for k = 0, 6 do
			local t = k / 6
			box(out, "StairPost", "Block", u - 46 + t * 34, TOP + 2.4 + t * (H - 0.4), v + 6.6 + s * 2.8, 0.35, 4, 0.35, "#d9b23a", "Metal", { lod = "near" })
		end
	end
	for _, k in { 0.35, 0.7 } do
		box(out, "StairLeg", "Block", u - 46 + k * 34, TOP + k * H / 2 - 0.4, v + 6.6, 0.9, k * H, 0.9, IRON, "Metal", { lod = "both" })
	end
end

local function bench(out: Out, u: number, v: number, turn: number)
	local_(out, u, v, turn, function(list: Out)
		for k = -1, 1 do
			box(list, "YardBench", "Block", 0, TOP + 2.8, k * 1.2, 15, 0.5, 1, if k == 0 then WOOD else "#7d5a39", "Wood", { lod = "both", solid = true })
		end
		for k = 0, 1 do
			box(list, "BenchBack", "Block", 0, TOP + 4.4 + k * 1.4, -2.1 - k * 0.2, 15, 1, 0.4, WOOD, "Wood", { lod = "near" })
		end
		for _, s in { -1, 1 } do
			box(list, "BenchLeg", "Block", s * 5.8, TOP + 1.3, 0, 1, 2.6, 3.4, IRON, "Metal", { lod = "near" })
			box(list, "BenchArm", "Block", s * 5.8, TOP + 3.9, -2, 0.7, 4, 0.5, IRON, "Metal", { lod = "near" })
		end
	end)
end

local function courtPieces(out: Out)
	local C = Places.COURT
	box(out, "Court", "Block", C.u, TOP + 0.02, C.v, C.w, 0.7, C.d, "#8f5a48", "Concrete", { lod = "both", solid = true })
	local function line(u: number, v: number, w: number, d: number)
		box(out, "CourtLine", "Block", u, TOP + 0.4, v, w, 0.12, d, "#e2dccb", "SmoothPlastic", { lod = "near" })
	end
	line(C.u, C.v - 26, 88, 0.7)
	line(C.u, C.v + 26, 88, 0.7)
	line(C.u, C.v, 0.7, 52)
	for _, s in { -1, 1 } do
		line(C.u + s * 44, C.v, 0.7, 52.7)
		line(C.u + s * 26, C.v, 0.7, 20)
		line(C.u + s * 35, C.v - 10, 18, 0.7)
		line(C.u + s * 35, C.v + 10, 18, 0.7)
		local_(out, C.u + s * 47, C.v, -s * HALF_PI, function(list: Out)
			post(list, "HoopPost", 0, TOP, 0, 15, 1.1, IRON, "Metal", { lod = "both", solid = true })
			post(list, "HoopPad", 0, TOP + 0.6, 0, 6, 1.9, "#2e4a6b", "Fabric", { lod = "near" })
			rod(list, "HoopArm", { 0, TOP + 14.6, 0 }, { 0, TOP + 14.6, 2.6 }, 0.6, IRON, "Metal", { lod = "near" })
			box(list, "Backboard", "Block", 0, TOP + 15.4, 2.8, 10, 7, 0.5, "#e8e4d6", "Wood", { lod = "both" })
			box(list, "BackboardRim", "Block", 0, TOP + 18.8, 2.9, 10.4, 0.4, 0.6, IRON, "Metal", { lod = "near" })
			box(list, "BackboardRim", "Block", 0, TOP + 12, 2.9, 10.4, 0.4, 0.6, IRON, "Metal", { lod = "near" })
			box(list, "BackboardMark", "Block", 0, TOP + 14.8, 3.1, 3.6, 0.3, 0.1, "#c43f3a", "SmoothPlastic", { lod = "near" })
			for k = 0, 9 do
				local a, b = k / 10 * math.pi * 2, (k + 1) / 10 * math.pi * 2
				rod(list, "HoopRing", { math.sin(a) * 1.7, TOP + 13, 5 + math.cos(a) * 1.7 }, { math.sin(b) * 1.7, TOP + 13, 5 + math.cos(b) * 1.7 }, 0.26, "#ff7a2a", "Metal", { lod = "near" })
				if k % 2 == 0 then
					rod(list, "HoopNet", { math.sin(a) * 1.6, TOP + 13, 5 + math.cos(a) * 1.6 }, { math.sin(b + 0.3) * 0.9, TOP + 10.6, 5 + math.cos(b + 0.3) * 0.9 }, 0.12, "#e8e4d6", "Fabric", { lod = "fine" })
				end
			end
		end)
	end
	for k = 0, 23 do
		local a, b = k / 24 * math.pi * 2, (k + 1) / 24 * math.pi * 2
		span(out, "CourtLine", "Block", { C.u + math.sin(a) * 8, TOP + 0.4, C.v + math.cos(a) * 8 }, { C.u + math.sin(b) * 8, TOP + 0.4, C.v + math.cos(b) * 8 }, 0.7, 0.13, "#e2dccb", "SmoothPlastic", { lod = "near" })
	end
	bench(out, 176, 108, -HALF_PI)
	bench(out, 176, 132, -HALF_PI)
	for _, q in { { 40, 160, 7 }, { 48, 163, 6 }, { 176, 74, 7 }, { 44, 161, 5.4, 7 } } do
		Kit.crate(out, q[1], TOP + (q[4] or 0), q[2], q[3], Kit.towards(q[1], q[2], q[1] * 0.37, 110, 122), if q[3] == 7 then "COAL" else nil)
	end
	for _, q in { { 55, 158 }, { 183, 80 }, { 187, 75 } } do
		barrel(out, q[1], TOP, q[2], if q[1] == 183 then "#3a6c8a" else "#8a4a38")
	end
	Kit.lamp(out, 60, TOP, 190, 0.3)
	Kit.lamp(out, 206, TOP, 40, -HALF_PI)
end

local function yardPieces(out: Out)
	for _, q in { { -120, 104, 0.1 }, { -92, 104, -0.1 }, { -120, 196, math.pi } } do
		bench(out, q[1], q[2], q[3])
	end
	for _, q in { { -30, 120, 7 }, { -22, 124, 6 }, { -28, 112, 5 }, { -30, 120.4, 5.2, 7 }, { -150, 160, 7 }, { -70, 92, 7 }, { 14, 84, 7 }, { 22, 88, 5 }, { -4, 156, 7 }, { 4, 158, 5 } } do
		Kit.crate(out, q[1], TOP + (q[4] or 0), q[2], q[3], Kit.towards(q[1], q[2], q[1] * 0.41, -70, 140), if q[3] == 7 then "BLACKGULL" else nil)
	end
	for _, q in { { -18, 116 }, { -151, 167.4 }, { -63, 95 }, { 28, 85 } } do
		barrel(out, q[1], TOP, q[2], if q[1] == -18 then "#3a6c8a" else "#8a4a38")
	end
	-- The laundry cart: somewhere to hide.
	local_(out, -100, 140, 0.4, function(list: Out)
		box(list, "LaundryCart", "Block", 0, TOP + 3.4, 0, 8, 4.4, 5, "#c9c3b0", "Fabric", { lod = "both", solid = true })
		box(list, "CartRim", "Block", 0, TOP + 5.7, 0, 8.6, 0.5, 5.6, IRON, "Metal", { lod = "near" })
		for i = 0, 3 do
			box(list, "Laundry", "Egg", -2.6 + i * 1.8, TOP + 6, (i % 2) * 1.4 - 0.7, 3, 1.8, 2.8, if i % 2 == 0 then "#e8e4d6" else "#b9c4cb", "Fabric", { lod = "near" })
		end
		for _, a in { -1, 1 } do
			for _, b in { -1, 1 } do
				box(list, "CartWheel", "Cylinder", a * 3.2, TOP + 0.6, b * 2, 0.5, 1.2, 1.2, "#202427", "SmoothPlastic", { lod = "near", ry = HALF_PI })
			end
		end
	end)
	-- Weights by the wall: a bar on its stand.
	local_(out, -196, 60, HALF_PI, function(list: Out)
		box(list, "WeightBench", "Block", 0, TOP + 2.4, 0, 2.6, 0.7, 8, "#7a2f2c", "Fabric", { lod = "both", solid = true })
		for _, s in { -1, 1 } do
			box(list, "WeightStand", "Block", s * 2.4, TOP + 2.6, -3, 0.5, 5.4, 0.5, IRON, "Metal", { lod = "near" })
			box(list, "BenchLeg", "Block", 0, TOP + 1, s * 3, 2, 2.2, 0.5, IRON, "Metal", { lod = "near" })
			for k = 0, 1 do
				box(list, "WeightPlate", "Cylinder", s * (4 + k * 0.8), TOP + 5.4, -3, 0.6, 3.4 - k, 3.4 - k, "#23292e", "Metal", { lod = "near" })
			end
		end
		rod(list, "WeightBar", { -5.6, TOP + 5.4, -3 }, { 5.6, TOP + 5.4, -3 }, 0.3, STEEL, "Metal", { lod = "near" })
	end)
	Kit.lamp(out, -60, TOP, 200, math.pi)
	Kit.lamp(out, -206, TOP, 92, HALF_PI)
	Kit.lamp(out, -52, TOP, 60, 0)
	Kit.lamp(out, -56, TOP, -62, HALF_PI)
	Kit.lamp(out, 208, TOP, -70, -HALF_PI)
	-- Painted lines: the walking circle the inmates went round.
	for k = 0, 39 do
		if k % 2 == 0 then
			local a, b = k / 40 * math.pi * 2, (k + 1) / 40 * math.pi * 2
			span(out, "YardLine", "Block", { -84 + math.sin(a) * 34, TOP + 0.1, 146 + math.cos(a) * 24 }, { -84 + math.sin(b) * 34, TOP + 0.1, 146 + math.cos(b) * 24 }, 1, 0.2, "#c9b45f", "SmoothPlastic", { lod = "near" })
		end
	end
end

local function coalPieces(out: Out)
	local C = Places.COAL
	local u, v = C.u, C.v
	-- A brick store sunk by the west wall: a wide ramp's mouth with a slate roof, heaps of coal.
	for _, s in { -1, 1 } do
		box(out, "CoalWall", "Block", u + s * 17, TOP + 5, v + 8, 3, 14, 44, "#6d6058", "Brick", { lod = "both", solid = true })
		box(out, "CoalWallCap", "Block", u + s * 17, TOP + 12.4, v + 8, 4, 0.8, 45, CAP, "Concrete", { lod = "near" })
	end
	box(out, "CoalBack", "Block", u, TOP + 5, v - 13.4, 37, 14, 3, "#6d6058", "Brick", { lod = "both", solid = true })
	box(out, "CoalRoof", "Block", u, TOP + 13.4, v + 4, 39, 1.6, 38, Kit.SLATE, "Slate", { lod = "both", solid = true })
	for k = 0, 5 do
		box(out, "CoalRoofRow", "Block", u, TOP + 14.3, v - 12 + k * 6.4, 39.2, 0.3, 0.5, "#2f3a45", "Slate", { lod = "near" })
	end
	-- (Its steel shutter, down.)
	box(out, "CoalShutter", "Block", u, TOP + 5.8, v + 20, 31, 13.4, 1, "#4b5863", "CorrugatedMetal", { lod = "both", solid = true })
	for k = 0, 7 do
		box(out, "ShutterRib", "Block", u, TOP + 0.8 + k * 1.6, v + 20.6, 31, 0.4, 0.3, "#5d6b77", "Metal", { lod = "near" })
	end
	local put = face(out, u, v + 4, 18, 19.5, "s")
	Kit.board(put, "COAL STORE", 0, TOP + 15.95, -1, 22, 3, "#39434d", Kit.CREAM)
	for i = 0, 17 do
		local a = hash(i, 1) * 6.28
		local r = hash(i, 2) * 7
		local s = 1.4 + hash(i, 3) * 2
		box(out, "Coal", "Block", u + 27 + math.cos(a) * r * 0.6, TOP + 0.4 + (7 - r) * 0.42, v + 20 + math.sin(a) * r, s, s * 0.8, s, if i % 3 == 0 then "#23272c" else "#191c20", "Slate", { lod = "near", ry = a, rz = a * 0.4 })
	end
	box(out, "CoalHeap", "Egg", u + 27, TOP, v + 20, 11, 6, 15, "#1c2024", "Slate", { lod = "both", solid = true })
	rod(out, "Shovel", { u + 33, TOP + 0.4, v + 27 }, { u + 30.6, TOP + 6.4, v + 25 }, 0.3, WOOD, "Wood", { lod = "near" })
end

-- ---- Outside the wall ---------------------------------------------------------------------------------------

Places.FOGHORN = { u = -60, v = -292, h = 98 }
do
	-- (Its doors, at the foot and up on the deck: known before it's drawn.)
	local F = Places.FOGHORN
	F.y = groundAt(F.u, F.v) - 1
	Places.FOGDOOR = { u = F.u, y = F.y + 1, v = F.v + 20 }
	Places.FOGDECK = { u = F.u, y = F.y + 97.6, v = F.v + 9.4 }
end
local function hutGround(): number
	return math.min(groundAt(HUT_U - 16, HUT_V), groundAt(HUT_U + 16, HUT_V), groundAt(HUT_U, HUT_V - 12), groundAt(HUT_U, HUT_V + 12))
end
local function foghornPieces(out: Out)
	local F = Places.FOGHORN
	local u, v = F.u, F.v
	local y = F.y
	post(out, "FoghornBase", u, y - 4, v, 9, 30, "#6d757a", "Slate", { lod = "both", solid = true })
	for i = 0, 6 do
		-- (Each band in two steps, so it tapers smoothly.)
		for k = 0, 1 do
			post(out, "FoghornBand", u, y + 5 + i * 13 + k * 6.5, v, 6.5, 25.4 - (i * 2 + k) * 0.75, if i % 2 == 0 then "#e8ecee" else "#b8434a", "Concrete", { lod = "both", solid = true })
		end
		if i > 0 and i % 2 == 0 then
			for q = 0, 2 do
				local a = q / 3 * math.pi * 2 + i
				local r = 12.7 - i * 0.75
				local w = box(out, "FoghornWindow", "Block", u + math.sin(a) * r, y + 9 + i * 13, v + math.cos(a) * r, 2.6, 4.4, 0.8, Kit.LIT, "Neon", { lod = "mid" })
				w.ry = a
				Windows.bay(out, u + math.sin(a) * r, y + 9 + i * 13, v + math.cos(a) * r, a)
				local f = box(out, "FoghornSill", "Block", u + math.sin(a) * (r + 0.2), y + 6.4 + i * 13, v + math.cos(a) * (r + 0.2), 3.6, 0.6, 1.2, CAP, "Concrete", { lod = "mid" })
				f.ry = a
			end
		end
	end
	-- Its door, in a porch at the foot.
	box(out, "FogPorch", "Block", u, y + 5, v + 13, 9, 12, 6, "#e8ecee", "Concrete", { lod = "both", solid = true })
	box(out, "FogPorchRoof", "Block", u, y + 11.4, v + 14.2, 10.4, 0.9, 9.2, "#36424f", "Metal", { lod = "both" })
	box(out, "FogPorchStep", "Block", u, y + 0.7, v + 17.4, 9.3, 1.2, 4, "#6d757a", "Slate", { lod = "near", solid = true })
	Kit.doors(face(out, u, v + 13, 4.5, 4, "s"), 0, y + 1.3, 5, 8, "#2e4a6b", "FogDoor")
	local t = y + 96
	post(out, "FoghornDeck", u, t, v, 1.6, 25, IRON, "Metal", { lod = "both", solid = true })
	for k = 0, 15 do
		local a, b = k / 16 * math.pi * 2, (k + 1) / 16 * math.pi * 2
		post(out, "DeckPost", u + math.sin(a) * 12, t + 1.6, v + math.cos(a) * 12, 4, 0.35, STEEL, "Metal", { lod = "near" })
		rod(out, "DeckRail", { u + math.sin(a) * 12, t + 5.4, v + math.cos(a) * 12 }, { u + math.sin(b) * 12, t + 5.4, v + math.cos(b) * 12 }, 0.4, STEEL, "Metal", { lod = "both" })
	end
	post(out, "FoghornLantern", u, t + 1.6, v, 11, 12, "#ffe2a0", "Neon", { lod = "mid", t = 0.1 })
	post(out, "FoghornLantern", u, t + 1.6, v, 11, 12, "#ffeec4", "SmoothPlastic", { lod = "near", t = 0.78 })
	Windows.lens(out, u, t + 1.6, v)
	for k = 0, 7 do
		local a = k / 8 * math.pi * 2
		post(out, "LanternBar", u + math.sin(a) * 6.1, t + 1.6, v + math.cos(a) * 6.1, 11, 0.5, IRON, "Metal", { lod = "near" })
	end
	for k = 0, 4 do
		post(out, "FoghornRoof", u, t + 12.6 + k * 1.5, v, 1.6, 17 * (1 - k / 5.4), "#36424f", "Metal", { lod = "both" })
	end
	box(out, "FoghornBall", "Ball", u, t + 21, v, 2, 2, 2, "#c9a24a", "Metal", { lod = "near" })
	-- The horn itself: brass, out over the sea to the south so it's seen from the prison.
	local hy = y + 86
	for k = 0, 6 do
		box(out, "Horn", "Cylinder", u, hy, v + 10 + k * 2.2, 2.4, 2.4 + (k / 6) ^ 2 * 9, 2.4 + (k / 6) ^ 2 * 9, if k % 2 == 0 then "#c9a24a" else "#b8923f", "Metal", { lod = "both", ry = HALF_PI })
	end
	box(out, "HornMouth", "Cylinder", u, hy, v + 24.4, 0.4, 9.6, 9.6, "#3a2f18", "SmoothPlastic", { lod = "near", ry = HALF_PI })
	rod(out, "HornStay", { u - 3, t, v + 11 }, { u - 2, hy + 3, v + 21 }, 0.5, IRON, "Metal", { lod = "near" })
	rod(out, "HornStay", { u + 3, t, v + 11 }, { u + 2, hy + 3, v + 21 }, 0.5, IRON, "Metal", { lod = "near" })
	-- Its keeper's hut.
	local hu, hv = HUT_U, HUT_V
	local gy = hutGround()
	box(out, "HutBase", "Block", hu, gy, hv, 37, 3, 29, "#6d757a", "Slate", { lod = "both", solid = true })
	local yy = gy + 1.4
	Kit.shell(out, hutShell(yy))
	Kit.gable(out, hu, hv, 34, 26, yy + 14, 9, "#cfcabd", 0, { 10 })
	local put = face(out, hu, hv, 17, 13, "s")
	Kit.doors(put, 0, yy, 6, 9, "#2e4a6b", "FoghutDoor")
end

Places.HOUSE = { u = 300, v = 70, w = 44, d = 36, h = 24 }
local function housePieces(out: Out)
	local H = Places.HOUSE
	Kit.shell(out, SHELLS.house)
	Kit.gable(out, H.u, H.v, H.w, H.d, TOP + H.h, 15, "#a08a76", 0, { 12, -12 })
	local put = face(out, H.u, H.v, H.w / 2, H.d / 2, "w")
	Kit.doors(put, 0, TOP, 7, 11, "#234a3c", "HouseDoor", true)
	-- (A porch on two white columns, steps and a lamp.)
	for _, s in { -1, 1 } do
		post(out, "PorchColumn", H.u - 28, TOP + 1, H.v + s * 5.6, 12, 1.4, "#e8e4d6", "Concrete", { lod = "both", solid = true })
		post(out, "PorchBase", H.u - 28, TOP + 0.6, H.v + s * 5.6, 1, 2.2, CAP, "Concrete", { lod = "near" })
	end
	box(out, "PorchRoof", "Block", H.u - 25.6, TOP + 13.6, H.v, 7.6, 1.4, 15, "#e8e4d6", "Concrete", { lod = "both" })
	box(out, "PorchFloor", "Block", H.u - 25.6, TOP + 0.4, H.v, 7.6, 1, 15, CAP, "Concrete", { lod = "both", solid = true })
	Kit.wallLamp(put, 0, TOP + 12.6)
	Kit.board(put, "WARDEN", 0, TOP + 17.4, 0.5, 12, 2.6, "#234a3c", Kit.CREAM)
	-- Its fence.
	for k = 0, 17 do
		local q = -26 + k * 3.1
		if math.abs(q) > 4 then
			box(out, "Picket", "Block", H.u - 36, TOP + 2, H.v + q, 0.5, 4.4, 1.4, "#d9d5c6", "Wood", { lod = "near" })
		end
	end
	for _, s in { -1, 1 } do
		box(out, "FenceRail", "Block", H.u - 35.7, TOP + 2.6, H.v + s * 15.4, 0.4, 0.5, 22, "#d9d5c6", "Wood", { lod = "both" })
	end
end

Places.GARDEN = { u = 292, v = -70, greenhouse = { u = 292, v = -24 }, stash = { u = 300, v = -69.5 } }
local function gardenPieces(out: Out)
	local u, v = 292, -70
	box(out, "GardenBed", "Block", u, TOP - 0.2, v, 70, 0.9, 56, "#4a3a2a", "Ground", { lod = "both" })
	local GREENS = { "#5f9a4a", "#7fb35a", "#4b8a5a", "#8aa84f" }
	for i = 0, 5 do
		local rv = v - 22 + i * 9
		box(out, "GardenRow", "Block", u, TOP + 0.7, rv, 60, 1.3, 4, "#5b4632", "Ground", { lod = "both" })
		for _, s in { -1, 1 } do
			box(out, "RowBoard", "Block", u, TOP + 0.8, rv + s * 2.2, 60.6, 1.6, 0.4, WOOD, "Wood", { lod = "near" })
		end
		for k = 0, 11 do
			local pu = u - 27 + k * 4.9
			local c = GREENS[(i + k) % 4 + 1]
			local s = 2 + hash(i * 13 + k, 2)
			box(out, "Crop", "Egg", pu, TOP + 1.9, rv, s, s * 0.8, s, c, "Grass", { lod = "both" })
			if i % 3 == 0 then
				-- (A cabbage: its outer leaves laid open round the heart.)
				for q = 0, 4 do
					local t = q / 5 * math.pi * 2 + k
					box(out, "CabbageLeaf", "Egg", pu + math.cos(t) * s * 0.44, TOP + 1.75, rv + math.sin(t) * s * 0.44, s * 0.24, s * 0.62, s * 0.72, GREENS[(i + k + 1) % 4 + 1], "Grass", { lod = "fine", ry = -t, rz = -0.75 })
				end
			elseif i % 3 == 1 then
				post(out, "TomatoCane", pu, TOP + 1.2, rv, 3.8, 0.2, "#b89a62", "Wood", { lod = "fine" })
				for q = 0, 4 do
					local t = q * 1.3 + k
					Island.blade(out, "CropLeaf", { pu, TOP + 2.3 + (q % 3) * 0.7, rv }, { pu + math.cos(t) * 1.3, TOP + 2.1 + (q % 3) * 0.7, rv + math.sin(t) * 1.3 }, 0.7, 0.2, 0, GREENS[(i + k + q) % 4 + 1], "Grass", { lod = "fine" })
				end
				for q = 0, 2 do
					local t = q * 2.1 + k
					box(out, "Tomato", "Ball", pu + math.cos(t) * s * 0.42, TOP + 1.8 + q * 0.4, rv + math.sin(t) * s * 0.42, 0.66, 0.66, 0.66, "#d0452e", "SmoothPlastic", { lod = "fine" })
				end
			elseif i % 3 == 2 then
				for q = 0, 2 do
					Island.blade(out, "CropLeaf", { pu, TOP + 1.6, rv }, { pu + math.cos(q * 2.1) * 1.2, TOP + 3.8, rv + math.sin(q * 2.1) * 1.2 }, 0.7, 0.3, 0, c, "Grass", { lod = "fine" })
				end
			end
		end
	end
	-- The greenhouse: white iron and glass.
	local g = Places.GARDEN.greenhouse
	box(out, "GreenhouseBase", "Block", g.u, TOP + 0.6, g.v, 25, 1.8, 15, "#8a7a6c", "Brick", { lod = "both", solid = true })
	for k = 0, 6 do
		local a = g.u - 12 + k * 4
		for _, s in { -1, 1 } do
			box(out, "GreenhouseBar", "Block", a, TOP + 5.6, g.v + s * 7, 0.45, 8.6, 0.45, "#e8ecee", "Metal", { lod = "both" })
			span(out, "GreenhouseRafter", "Block", { a, TOP + 9.8, g.v + s * 7 }, { a, TOP + 14, g.v }, 0.45, 0.45, "#e8ecee", "Metal", { lod = "both" })
		end
	end
	for _, s in { -1, 1 } do
		box(out, "GreenhouseGlass", "Block", g.u, TOP + 5.6, g.v + s * 7, 24, 8.4, 0.2, "#bfe3e6", "SmoothPlastic", { lod = "both", t = 0.62 })
		span(out, "GreenhouseGlass", "Block", { g.u, TOP + 9.9, g.v + s * 7 }, { g.u, TOP + 14.1, g.v }, 24, 0.2, "#bfe3e6", "SmoothPlastic", { lod = "both", t = 0.6 })
		box(out, "GreenhouseEave", "Block", g.u, TOP + 9.9, g.v + s * 7, 25, 0.6, 0.7, "#e8ecee", "Metal", { lod = "both" })
	end
	box(out, "GreenhouseRidge", "Block", g.u, TOP + 14.2, g.v, 25, 0.7, 0.8, "#e8ecee", "Metal", { lod = "both" })
	-- (Its two ends glazed, a doorway in each and the garden end's door standing open.)
	for _, e in { -1, 1 } do
		local a = g.u + e * 12
		for _, s in { -1, 1 } do
			box(out, "GreenhouseGlass", "Block", a, TOP + 5.6, g.v + s * 4.5, 0.2, 8.4, 5, "#bfe3e6", "SmoothPlastic", { lod = "both", t = 0.62 })
			box(out, "GreenhouseGlass", "Wedge", a, TOP + 11.9, g.v + s * 3.5, 0.2, 4.1, 7, "#bfe3e6", "SmoothPlastic", { lod = "both", t = 0.62, ry = if s > 0 then math.pi else 0 })
			box(out, "GreenhouseDoorPost", "Block", a, TOP + 5.6, g.v + s * 2, 0.45, 8.6, 0.45, "#e8ecee", "Metal", { lod = "both" })
		end
		box(out, "GreenhouseTie", "Block", a, TOP + 9.8, g.v, 0.45, 0.45, 14, "#e8ecee", "Metal", { lod = "both" })
		box(out, "GreenhouseStep", "Block", a + e * 1.4, TOP + 0.4, g.v, 2, 0.8, 4.4, "#a9a69a", "Concrete", { lod = "near", solid = true })
	end
	for _, q in { -1.55, 1.55 } do
		box(out, "GreenhouseDoor", "Block", g.u + 12.2 + 1.75 + q, TOP + 5.5, g.v - 2.1, 0.3, 7.8, 0.3, "#e8ecee", "Metal", { lod = "near" })
	end
	for _, y in { 1.75, 5, 9.25 } do
		box(out, "GreenhouseDoor", "Block", g.u + 13.95, TOP + y, g.v - 2.1, 3.4, 0.3, 0.3, "#e8ecee", "Metal", { lod = "near" })
	end
	box(out, "GreenhouseGlass", "Block", g.u + 13.95, TOP + 5.5, g.v - 2.1, 2.9, 7.4, 0.14, "#bfe3e6", "SmoothPlastic", { lod = "near", t = 0.62 })
	for i = 0, 7 do
		local pu, pv = g.u - 9 + (i % 4) * 6, g.v + (if i < 4 then -4 else 4)
		post(out, "PlantPot", pu, TOP + 1.4, pv, 1.8, 1.9, "#a4583c", "Concrete", { lod = "near" })
		post(out, "PotRim", pu, TOP + 2.9, pv, 0.4, 2.2, "#b5674a", "Concrete", { lod = "near" })
		post(out, "PotSoil", pu, TOP + 3.22, pv, 0.1, 1.8, "#4a3a2a", "Ground", { lod = "fine" })
		local c = GREENS[i % 4 + 1]
		if i % 2 == 0 then
			-- (A tomato vine up its cane.)
			post(out, "VineCane", pu, TOP + 3.2, pv, 4.6, 0.18, "#b89a62", "Wood", { lod = "near" })
			for q = 0, 7 do
				local t, h = q * 2.4 + i, TOP + 4 + q * 0.44
				Island.blade(out, "VineLeaf", { pu, h, pv }, { pu + math.cos(t) * 1.5, h - 0.35, pv + math.sin(t) * 1.5 }, 0.9, 0.2, 0, if q % 2 == 0 then c else GREENS[(i + 1) % 4 + 1], "Grass", { lod = "near" })
				if q % 2 == 1 then
					box(out, "VineTomato", "Ball", pu + math.cos(t + 1) * 0.6, h - 0.3, pv + math.sin(t + 1) * 0.6, 0.6, 0.6, 0.6, if q == 7 then "#e0a03a" else "#d0452e", "SmoothPlastic", { lod = "fine" })
				end
			end
		else
			-- (A fern, its fronds arching over the rim.)
			for q = 0, 8 do
				local t, r = q / 9 * math.pi * 2 + i, if q % 2 == 0 then 1 else 0.7
				local mx, mz, my = pu + math.cos(t) * r, pv + math.sin(t) * r, TOP + 3.2 + 2.9 - r
				Island.blade(out, "FernStem", { pu, TOP + 3.2, pv }, { mx, my, mz }, 0.5, 0, 0, c, "Grass", { lod = "near" })
				Island.blade(out, "FernFrond", { mx, my, mz }, { pu + math.cos(t) * r * 2.1, my - 0.9, pv + math.sin(t) * r * 2.1 }, 0.6, 0, 0, GREENS[(i + q) % 4 + 1], "Grass", { lod = "near" })
			end
		end
	end
	-- Its scarecrow in an old guard's cap, a barrow.
	box(out, "ScarecrowPole", "Block", u + 38, TOP + 4.6, v + 10, 0.6, 10, 0.6, WOOD_DARK, "Wood", { lod = "both" })
	box(out, "ScarecrowArms", "Block", u + 38, TOP + 6.6, v + 10, 0.5, 0.5, 7, WOOD_DARK, "Wood", { lod = "near" })
	box(out, "ScarecrowCoat", "Block", u + 38, TOP + 5.8, v + 10, 1.6, 3.6, 3, "#39495a", "Fabric", { lod = "both" })
	box(out, "ScarecrowHead", "Ball", u + 38, TOP + 9, v + 10, 2, 2, 2, "#cbb587", "Fabric", { lod = "both" })
	post(out, "ScarecrowCap", u + 38, TOP + 9.8, v + 10, 0.8, 2.3, "#22303d", "Fabric", { lod = "near" })
	box(out, "ScarecrowPeak", "Block", u + 36.9, TOP + 9.8, v + 10, 1, 0.2, 1.8, "#131a21", "SmoothPlastic", { lod = "near" })
end

local function carParkPieces(out: Out)
	local u, v = -70, 282
	box(out, "CarPark", "Block", u, TOP - 0.15, v, 70, 0.9, 34, "#525a62", "Asphalt", { lod = "both", solid = true })
	for i = 0, 5 do
		box(out, "BayLine", "Block", u - 30 + i * 12, TOP + 0.36, v + 6, 0.7, 0.12, 18, "#d9d5c6", "SmoothPlastic", { lod = "near" })
	end
	-- (Its kerb, stopping where the road's own takes over.)
	for _, q in { { u - 35.4, v - 17.4, u - 35.4, v + 17.4 }, { u + 35.4, v - 17.4, u + 35.4, v + 17.4 }, { u - 35.9, v + 17.4, u + 35.9, v + 17.4 } } do
		local n = 12
		local from: number? = nil
		for k = 0, n do
			local a, c = lerp(q[1], q[3], (k + 0.5) / n), lerp(q[2], q[4], (k + 0.5) / n)
			local clear = k < n and Gull.off(Gull.ROAD, Gull.X + a, Gull.Z + c, 40) > 16
			if clear and not from then
				from = k / n
			elseif not clear and from then
				span(out, "ParkKerb", "Block", { lerp(q[1], q[3], from), TOP + 0.3, lerp(q[2], q[4], from) }, { lerp(q[1], q[3], k / n), TOP + 0.3, lerp(q[2], q[4], k / n) }, 1, 1.4, "#747d86", "Slate", { lod = "both" })
				from = nil
			end
		end
	end
	local_(out, u + 31, v - 13, 0, function(list: Out)
		for _, s in { -1, 1 } do
			post(list, "SignPost", s * 4, TOP - 0.4, 0, 8.6, 0.6, IRON, "Metal", { lod = "both" })
		end
		local put = face(list, 0, 0, 5, 0.3, "n")
		Kit.board(put, "STAFF ONLY", 0, TOP + 6.6, 0.2, 9.6, 2.4, "#c43f3a", Kit.CREAM)
		local back = face(list, 0, 0, 5, 0.3, "s")
		Kit.board(back, "STAFF ONLY", 0, TOP + 6.6, 0.2, 9.6, 2.4, "#c43f3a", Kit.CREAM)
	end)
	-- An old car under a tarpaulin, and a stack of tyres.
	local_(out, u - 24, v + 6, 0, function(list: Out)
		-- (Its shape under the cloth: bonnet and boot sloping off the cabin, then the skirt in soft folds
		-- down to its tyres, two ropes over the lot.)
		local C1, C2, C3 = "#5b6d62", "#64766b", "#52645a"
		box(list, "TarpCar", "Block", 0, TOP + 2.7, 0, 7, 2.2, 16.6, C1, "Fabric", { lod = "both", solid = true })
		box(list, "TarpCabin", "Block", 0, TOP + 4.8, -0.8, 5.8, 2.1, 5, C2, "Fabric", { lod = "both", solid = true })
		box(list, "TarpRoof", "Block", 0, TOP + 5.95, -0.8, 5.2, 0.3, 4.6, C2, "Fabric", { lod = "near" })
		for _, e in { -1, 1 } do
			local w = box(list, "TarpScreen", "Wedge", 0, TOP + 4.8, -0.8 + e * 4, 5.8, 2.1, 3, C2, "Fabric", { lod = "both" })
			w.ry = if e == 1 then math.pi else 0
			local nose = box(list, "TarpNose", "Wedge", 0, TOP + 4.05, if e == 1 then 6.1 else -6.8, 6.6, 0.5, if e == 1 then 4.2 else 3, C1, "Fabric", { lod = "near" })
			nose.ry = if e == 1 then math.pi else 0
			for k = 0, 9 do
				box(list, "TarpSkirt", "Block", e * (3.62 + (k % 2) * 0.16), TOP + 2, -7.6 + k * 1.69, 0.34, 2.9 - (k % 3) * 0.2, 1.74, if k % 2 == 0 then C3 else C1, "Fabric", { lod = "near", rz = e * 0.1 })
			end
			for k = 0, 3 do
				box(list, "TarpSkirt", "Block", -2.7 + k * 1.8, TOP + 2, e * (8.42 + (k % 2) * 0.16), 1.86, 2.9 - (k % 3) * 0.2, 0.34, if k % 2 == 0 then C3 else C1, "Fabric", { lod = "near", rx = -e * 0.1 })
			end
			for _, q in { -5, 5 } do
				box(list, "TarpTyre", "Cylinder", e * 3, TOP + 1.2, q, 1.2, 2.4, 2.4, "#202427", "SmoothPlastic", { lod = "near" })
			end
		end
		for _, q in { { -6, 4.4 }, { 5.6, 4.4 } } do
			span(list, "TarpRope", "Block", { -3.7, TOP + q[2], q[1] }, { 3.7, TOP + q[2], q[1] }, 0.24, 0.24, "#c8a878", "Fabric", { lod = "near" })
			for _, e in { -1, 1 } do
				span(list, "TarpRope", "Block", { e * 3.7, TOP + q[2], q[1] }, { e * 4.2, TOP + 0.7, q[1] }, 0.24, 0.24, "#c8a878", "Fabric", { lod = "near" })
			end
		end
	end)
	for k = 0, 3 do
		Fit.tyre(out, u + 26 + (hash(k, 3) - 0.5) * 0.7, TOP + 0.9 + k * 1.24, v + 10 + (hash(k, 4) - 0.5) * 0.7, 4, 1.2, nil, "near")
	end
	post(out, "TyreStackSolid", u + 26, TOP + 0.3, v + 10, 4.9, 3.6, "#1f2326", "SmoothPlastic", { lod = "near", t = 1, solid = true })
	Fit.tyre(out, u + 23, TOP + 2.2, v + 12.6, 4, 1.2, 0.5, "near")
	Kit.lamp(out, u - 4, TOP, v + 15, math.pi)
end

Places.WATERTOWER = { u = -292, v = -30 }
local function waterPieces(out: Out)
	local u, v = -292, -30
	local y = groundAt(u, v)
	for _, a in { -1, 1 } do
		for _, b in { -1, 1 } do
			rod(out, "TankLeg", { u + a * 11.4, y - 2, v + b * 11.4 }, { u + a * 8.6, y + 41, v + b * 8.6 }, 1.5, IRON, "Metal", { lod = "both", solid = true })
			post(out, "TankFoot", u + a * 11.4, y - 1, v + b * 11.4, 2, 4, CAP, "Concrete", { lod = "near" })
		end
	end
	for k = 0, 2 do
		local r0, r1 = 11.2 - k * 0.9, 10.3 - k * 0.9
		for _, s in { -1, 1 } do
			for _, e in { -1, 1 } do
				rod(out, "TankBrace", { u + e * r0, y + 1 + k * 13, v + s * r0 }, { u - e * r1, y + 14 + k * 13, v + s * r1 }, 0.4, STEEL, "Metal", { lod = "near" })
				rod(out, "TankBrace", { u + s * r0, y + 1 + k * 13, v + e * r0 }, { u + s * r1, y + 14 + k * 13, v - e * r1 }, 0.4, STEEL, "Metal", { lod = "near" })
			end
			box(out, "TankBelt", "Block", u, y + 14 + k * 13, v + s * r1, r1 * 2, 0.7, 0.7, IRON, "Metal", { lod = "both" })
			box(out, "TankBelt", "Block", u + s * r1, y + 14 + k * 13, v, 0.7, 0.7, r1 * 2, IRON, "Metal", { lod = "both" })
		end
	end
	post(out, "TankWalk", u, y + 40.4, v, 1, 32, IRON, "DiamondPlate", { lod = "both", solid = true })
	for k = 0, 19 do
		local a, b = k / 20 * math.pi * 2, (k + 1) / 20 * math.pi * 2
		if k ~= 4 then
			rod(out, "WalkRail", { u + math.sin(a) * 15.6, y + 45, v + math.cos(a) * 15.6 }, { u + math.sin(b) * 15.6, y + 45, v + math.cos(b) * 15.6 }, 0.35, STEEL, "Metal", { lod = "both" })
		end
		post(out, "WalkPost", u + math.sin(a) * 15.6, y + 41.4, v + math.cos(a) * 15.6, 3.8, 0.3, STEEL, "Metal", { lod = "near" })
	end
	post(out, "Tank", u, y + 41.4, v, 17, 26, "#80573f", "WoodPlanks", { lod = "both", solid = true })
	for _, h in { 42.4, 46.4, 50.4, 54.4, 57.4 } do
		post(out, "TankHoop", u, y + h, v, 0.6, 26.4, IRON, "Metal", { lod = "near" })
	end
	for k = 0, 5 do
		post(out, "TankRoof", u, y + 58.4 + k * 1.3, v, 1.4, 29 * (1 - k / 6.4), if k % 2 == 0 then "#36424f" else "#3e4b58", "Slate", { lod = "both" })
	end
	post(out, "TankPipe", u, y - 1, v, 42, 2, STEEL, "Metal", { lod = "both" })
	-- 313, painted on it by hand, on the side the prison sees and the side the sea does.
	for _, a in { HALF_PI, 0 } do
		local p = box(out, "TankNumber", "Block", u + math.sin(a) * 13.3, y + 50, v + math.cos(a) * 13.3, 14, 8, 0.1, "#80573f", "SmoothPlastic", { lod = "both", t = 1, text = "313", tc = "#f1ead8", ts = "none", ry = a + math.pi })
		p.n = "TankNumber"
	end
	-- Its ladder: a climbable truss, unseen, with the rungs drawn on it.
	local lu = u + 16.4
	box(out, "TankLadder", "Truss", lu, y + 22, v + 2, 2, 44, 2, IRON, "Metal", { lod = "near", t = 1, solid = true })
	for _, s in { -1, 1 } do
		box(out, "LadderRail", "Block", lu, y + 22.4, v + 2 + s * 1.1, 0.35, 45, 0.35, STEEL, "Metal", { lod = "both" })
	end
	for k = 0, 21 do
		box(out, "LadderRung", "Block", lu, y + 1 + k * 2, v + 2, 0.28, 0.28, 2.2, STEEL, "Metal", { lod = "near" })
	end
end

local function gullPieces(out: Out)
	local G = Gull.GULLS
	for i = 0, 15 do
		local a = i / 16 * math.pi * 2
		local r = G.r * (0.55 + hash(i, 1) * 0.6)
		local u, v = G.x + math.cos(a) * r, G.z + math.sin(a) * r
		if not (u > G.x + 8 and math.abs(v - G.z) < 16) then
			Kit.rock(out, u, groundAt(u, v), v, 4 + hash(i, 2) * 6, i + 9, true, i % 3 == 0)
		end
	end
	-- Nests of twigs, eggs, and the white the gulls leave.
	for i, q in { { 2, -4 }, { -9, 6 }, { 8, 9 }, { -5, -13 } } do
		local u, v = G.x + q[1], G.z + q[2]
		local y = groundAt(u, v)
		for k = 0, 10 do
			local a = k / 11 * math.pi * 2
			rod(out, "NestTwig", { u + math.cos(a) * 1.7, y + 0.3 + (k % 2) * 0.3, v + math.sin(a) * 1.7 }, { u + math.cos(a + 1) * 1.9, y + 0.7, v + math.sin(a + 1) * 1.9 }, 0.3, if k % 2 == 0 then "#8a7350" else "#6f5b3d", "Wood", { lod = "near" })
		end
		box(out, "NestMoss", "Egg", u, y + 0.2, v, 3, 0.7, 3, "#6b6a45", "Grass", { lod = "near" })
		for k = 0, (i % 3) do
			box(out, "GullEgg", "Egg", u + (k - 0.5) * 0.8, y + 0.8, v + (k % 2) * 0.5, 0.7, 0.9, 0.7, "#c5cfc0", "SmoothPlastic", { lod = "near" })
		end
		box(out, "Guano", "Cylinder", u + 3, y + 0.12, v + 1, 0.1, 2.6, 1.8, "#e2e4de", "SmoothPlastic", { lod = "near", rz = HALF_PI })
	end
end

-- Rocks round the shore.
local function shorePieces(out: Out, k: number, n: number)
	for i = 0, 10 do
		local seed = k * 31 + i
		local a = (k + (i + hash(seed, 1) * 0.8) / 11) / n * math.pi * 2
		local r = Gull.shore(a) * (0.9 + hash(seed, 2) * 0.16)
		local u, v = math.cos(a) * r, math.sin(a) * r
		local wide = 4 + hash(seed, 3) * 8
		-- (Clear of the way in, and of the road where it climbs round the shore.)
		if Gull.off(Gull.ROAD, Gull.X + u, Gull.Z + v, 60) > 14 + wide * 1.3 and not ((v > 300 and math.abs(u) < 60) or (u < -300 and math.abs(v - Gull.GULLS.z) < 30)) then
			Kit.rock(out, u, math.max(groundAt(u, v), -3), v, wide, seed, true, groundAt(u, v) < 12)
		end
	end
	-- Shrubs, heather and grass on the top outside the wall.
	for i = 0, 15 do
		local seed = k * 47 + i + 500
		local a = (k + hash(seed, 1)) / n * math.pi * 2
		local r = Gull.shore(a) * (0.5 + hash(seed, 2) * 0.32)
		local u, v = math.cos(a) * r, math.sin(a) * r
		local clear = Gull.inPrison(u, v) < -9
		for _, q in { { 296, 70, 46 }, { 292, -58, 58 }, { -60, -292, 24 }, { -20, -292, 30 }, { -70, 280, 48 }, { -292, -30, 24 }, { -120, 292, 26 }, { -40, 340, 40 }, { -90, 322, 40 }, { 0, 262, 30 }, { -46, 256, 30 } } do
			if (u - q[1]) ^ 2 + (v - q[2]) ^ 2 < q[3] * q[3] then
				clear = false
			end
		end
		if clear and (Gull.off(Gull.ROAD, Gull.X + u, Gull.Z + v, 40)) > 22 then
			local y = groundAt(u, v)
			if i % 3 == 0 then
				for q = 0, 6 do
					local t = q * 0.9 + seed
					Island.blade(out, "SeaGrass", { u + math.cos(t) * 0.5, y - 0.2, v + math.sin(t) * 0.5 }, { u + math.cos(t) * 1.8, y + 3 + hash(seed, q) * 1.6, v + math.sin(t) * 1.8 }, 0.5, 0.2, 0, if q % 2 == 0 then "#8a9a5a" else "#6f8a4d", "Grass", { lod = "near" })
				end
			else
				local s = 3.6 + hash(seed, 4) * 3.4
				local c = ({ "#4e7a48", "#5f7d48", "#6d7544", "#3f6a4a" })[seed % 4 + 1]
				box(out, "Shrub", "Egg", u, y + s * 0.28, v, s * 1.3, s * 0.9, s * 1.15, c, "Grass", { lod = "both", ry = seed })
				box(out, "Shrub", "Egg", u + s * 0.5, y + s * 0.2, v + s * 0.3, s * 0.9, s * 0.7, s * 0.8, c, "Grass", { lod = "near", ry = seed + 1 })
				if i % 3 == 1 then
					for q = 0, 5 do
						box(out, "Heather", "Ball", u + (hash(seed, q) - 0.5) * s, y + s * 0.66 + hash(q, seed) * 0.4, v + (hash(seed, q + 9) - 0.5) * s * 0.8, 0.8, 0.8, 0.8, "#a87aa8", "Grass", { lod = "fine" })
					end
				end
			end
		end
	end
end

-- ---- All of it --------------------------------------------------------------------------------------------

function Places.spots(): { { [string]: any } }
	local out: { { [string]: any } } = {}
	local function add(kind: string, x: number, z: number, make: (Out) -> (), extra: { [string]: any }?)
		table.insert(out, spot(kind, x, z, make, extra))
	end
	local function isle(kind: string, u: number, v: number, make: (Out) -> (), extra: { [string]: any }?)
		local e: { [string]: any } = { isle = true, gull = true }
		for k, q in extra or {} do
			e[k] = q
		end
		add(kind, u, v, make, e)
	end
	add("prisonbus", Places.BUS.x, Places.BUS.z, busPieces)
	add("prisongate", Places.GATE.x, Places.GATE.z, gatePieces)
	for s = Gull.TUNNEL_IN + 14, Gull.TUNNEL.len - 60, 108 do
		local s1 = math.min(s + 108, Gull.TUNNEL.len - 46)
		local x, z = Gull.at(Gull.TUNNEL, (s + s1) / 2)
		add("prisontunnel", x, z, function(list: Out)
			tunnelPieces(list, s, s1)
		end)
	end
	add("tidelanding", L.x, L.z, landingPieces, { gull = true, far = true })
	local from, to = 34, Gull.ROAD.len - 22
	local n = math.ceil((to - from) / 192)
	for k = 0, n - 1 do
		local a, b = from + k * 192, math.min(to, from + (k + 1) * 192)
		local x, z = Gull.at(Gull.ROAD, (a + b) / 2)
		add("tideroad", x, z, function(list: Out)
			roadPieces(list, a, b, k)
		end, { gull = true, far = true })
	end
	local vx, vz = Gull.at(Gull.ROAD, Places.VAN_S)
	add("drownedvan", vx, vz, vanPieces, { gull = true })
	-- The wall, tower to tower, in lengths.
	local function wall(u0: number, v0: number, u1: number, v1: number, parts: number)
		for k = 0, parts - 1 do
			local a, b = k / parts, (k + 1) / parts
			local p, q, r, s = u0 + (u1 - u0) * a, v0 + (v1 - v0) * a, u0 + (u1 - u0) * b, v0 + (v1 - v0) * b
			isle("prisonwall", (p + r) / 2, (q + s) / 2, function(list: Out)
				wallPieces(list, p, q, r, s)
			end, { far = true })
		end
	end
	wall(P.x0 + 8, P.z1, -37, P.z1, 2)
	wall(37, P.z1, P.x1 - 8, P.z1, 2)
	wall(P.x0 + 8, P.z0, P.x1 - 8, P.z0, 4)
	wall(P.x0, P.z0 + 8, P.x0, P.z1 - 8, 4)
	wall(P.x1, P.z0 + 8, P.x1, P.z1 - 8, 4)
	for _, t in Places.TOWERS do
		isle("guardtower", t[1], t[2], function(list: Out)
			Kit.tower(list, t[1], TOP, t[2], t[3], t[4])
		end, { far = true })
	end
	isle("gatehouse", 0, GATE_V, gatehousePieces, { far = true })
	isle("cellblock", Places.BLOCKC.u, Places.BLOCKC.v, blockPieces, { far = true })
	do
		-- (Its insides, shared/PrisonRooms: only from close by.)
		local Rooms = shared("PrisonRooms")
		local U, V = 62, -8
		isle("blockhall", U, V, function(list: Out)
			local hall = Rooms.blockPieces()
			table.move(hall, 1, #hall, 1, list)
		end, { close = 190 })
		for floor = 1, 3 do
			for side = 1, 2 do
				isle("blockrow", U, V, function(list: Out)
					local row = Rooms.rowPieces(floor, side)
					table.move(row, 1, #row, 1, list)
				end, { close = 170 })
			end
		end
	end
	do
		-- (The other buildings' insides, shared/PrisonInsides.)
		local Insides = shared("PrisonInsides")
		for _, r in Insides.ROOMS do
			isle(r.kind, r.u, r.v, function(list: Out)
				local room = r.make()
				-- (Built close by. A piece with no lod is never drawn, client/Farmland: the canteen had
				-- trays and no tables, Studio 2026-12-28.)
				for _, p in room do
					p.lod = p.lod or "near"
				end
				table.move(room, 1, #room, 1, list)
			end, { close = 150 })
		end
		-- The walls of those that have rooms in them, each a spot of its own: whole from afar, cut through
		-- at the windows once the room behind is there to be seen (so a little closer than the rooms).
		local function walls(kind: string, u: number, v: number, close: number, make: (Out) -> ())
			isle(kind, u, v, function(list: Out)
				make(list)
				for _, p in list do
					p.lod = p.lod or "near"
				end
			end, { far = true, close = close })
		end
		for name, b in Insides.SHELLS do
			walls(name .. "walls", b.u, b.v, 144, function(list: Out)
				Kit.walls(list, b)
			end)
		end
		local block = shared("PrisonRooms").SHELL
		walls("cellblockwalls", block.u, block.v, 164, function(list: Out)
			Kit.walls(list, block)
		end)
		walls("gatehousewalls", 0, GATE_V, 200, gatehouseWalls)
		for i, L in LINKS do
			walls("linkwalls", L.u, L.v, 150, function(list: Out)
				linkWalls(list, i)
			end)
		end
		walls("foghutwalls", HUT_U, HUT_V, 150, function(list: Out)
			local b = hutShell(hutGround() + 1.4)
			Kit.walls(list, b)
			local room = Windows.hut(b)
			table.move(room, 1, #room, #list + 1, list)
		end)
	end
	isle("canteen", Places.CANTEEN.u, Places.CANTEEN.v, canteenPieces, { far = true })
	isle("prisonlibrary", Places.LIBRARY.u, Places.LIBRARY.v, libraryPieces, { far = true })
	isle("plateshop", Places.PLATES.u, Places.PLATES.v, platesPieces, { far = true })
	isle("controlroom", Places.CONTROL.u, Places.CONTROL.v, controlPieces, { far = true })
	isle("searchplatform", -80, 176, platformPieces)
	isle("prisoncourt", Places.COURT.u, Places.COURT.v, courtPieces)
	isle("prisonyard", -80, 130, yardPieces)
	isle("coalstore", Places.COAL.u, Places.COAL.v, coalPieces)
	isle("foghorn", Places.FOGHORN.u, Places.FOGHORN.v, foghornPieces, { far = true })
	isle("wardenhouse", Places.HOUSE.u, Places.HOUSE.v, housePieces, { far = true })
	isle("prisongarden", 292, -58, gardenPieces)
	isle("prisoncarpark", -70, 282, carParkPieces)
	isle("watertower", Places.WATERTOWER.u, Places.WATERTOWER.v, waterPieces, { far = true })
	isle("gullrocks", Gull.GULLS.x, Gull.GULLS.z, gullPieces)
	for k = 0, 15 do
		local a = (k + 0.5) / 16 * math.pi * 2
		local r = Gull.shore(a) * 0.85
		isle("prisonshore", math.cos(a) * r, math.sin(a) * r, function(list: Out)
			shorePieces(list, k, 16)
		end, { far = true })
	end
	return Island.dressSpots(out)
end

return Places
