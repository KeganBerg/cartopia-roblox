--!strict
-- Fishing's 3D pieces (shared/Fishing): every fish and bit of junk, the four rods and the bobber,
-- built from plain parts the way the rest of the game's props are (rounded bodies are Parts with a
-- Sphere SpecialMesh, so they can be stretched; fins are thin stretched petals half sunk into the
-- body, so every edge is soft). Used on the catch card (a ViewportFrame), hanging off the line when
-- a fish comes out of the water, in the player's hands (the rod) and on the water (the bobber).
--
--   FishModels.fish(id, cf, parent, scale?)   the fish (or junk) `id` with its middle at cf, head
--       toward cf's -Z (the way a Roblox model faces). scale 1 = card size (look.len studs long).
--       Returns the model; its "Body" part is the PrimaryPart.
--   FishModels.rod(id, grip, parent)         rod `id` (shared/Fishing.RODS) with its handle's grip
--       at `grip`, the blank running up the grip's +Y. Returns the model and the tip's offset from
--       the grip (a CFrame), where the line comes off.
--   FishModels.bobber(cf, parent, scale?)     a red and white float, its waterline at cf.
--
-- Preview: tools/emulate/fishcards.luau (every fish on its card) and fishdeck.luau.

local Fishing = (function(): any
	local roblox: any = (getfenv(1) :: any).game
	if roblox then
		return require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Fishing"))
	end
	return (require :: any)("./Fishing")
end)()

local FishModels = {}

local M = Enum.Material
local HALF_PI = math.pi / 2
local ALONG_Z = CFrame.Angles(0, HALF_PI, 0) -- a cylinder (along X) turned to run along Z
local UP = CFrame.Angles(0, 0, HALF_PI) -- a cylinder standing up (along Y)

local function hex(s: string): Color3
	return Color3.fromHex(s)
end

local function mix(a: string, b: string, t: number): Color3
	return hex(a):Lerp(hex(b), t)
end

local function basic(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = Vector3.new(math.max(size.X, 0.02), math.max(size.Y, 0.02), math.max(size.Z, 0.02))
	p.CFrame = cf
	p.Color = color
	p.Material = material or M.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- A stretched sphere: size along x, y, z.
local function egg(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = basic(parent, name, size, cf, color, material)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return p
end

local function ball(parent: Instance, name: string, d: number, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = basic(parent, name, Vector3.new(d, d, d), cf, color, material)
	p.Shape = Enum.PartType.Ball
	return p
end

local function cyl(parent: Instance, name: string, d: number, len: number, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = basic(parent, name, Vector3.new(len, d, d), cf, color, material)
	p.Shape = Enum.PartType.Cylinder
	return p
end

-- A rod between two points (a cylinder), d across.
local function stick(parent: Instance, name: string, a: Vector3, b: Vector3, d: number, color: Color3, material: Enum.Material?): Part
	local len = (b - a).Magnitude
	local cf = CFrame.lookAt((a + b) / 2, b) * ALONG_Z
	return cyl(parent, name, d, len, cf, color, material)
end

-- ---- Fish -----------------------------------------------------------------------------------------
-- Built in the fish's own frame: head toward +z, back up +y, length L. Then turned so the head
-- faces the model's -Z (Roblox's front).

type Ctx = { m: Model, base: CFrame, L: number, look: any, ghost: boolean }

local function at(c: Ctx, x: number, y: number, z: number, turn: CFrame?): CFrame
	-- (Own frame +z = head; the model's front is -Z, so z flips.)
	return c.base * CFrame.Angles(0, math.pi, 0) * CFrame.new(x * c.L, y * c.L, z * c.L) * (turn or CFrame.identity)
end

local function look(c: Ctx, part: BasePart, fin: boolean?)
	if c.ghost then
		part.Transparency = if fin then 0.4 else 0.2
		part.Material = M.Glass
	elseif c.look.crystal then
		part.Material = M.Glass
		part.Transparency = if fin then 0.3 else 0.12
		part.Reflectance = 0.1
	end
end

local function petal(c: Ctx, name: string, w: number, h: number, l: number, x: number, y: number, z: number, turn: CFrame, color: Color3)
	local p = egg(c.m, name, Vector3.new(w * c.L, h * c.L, l * c.L), at(c, x, y, z, turn), color)
	look(c, p, true)
	return p
end

-- The point on the body's side at height y, place z (body: half sizes hw, hh, hl about z0).
local function onSide(hw: number, hh: number, hl: number, z0: number, y: number, z: number): number
	local q = 1 - (y / hh) ^ 2 - ((z - z0) / hl) ^ 2
	return hw * math.sqrt(math.max(0, q))
end

local function eyes(c: Ctx, x: number, y: number, z: number, d: number)
	local lk = c.look
	for _, s in { -1, 1 } do
		local white = ball(c.m, "Eye", d * c.L, at(c, s * x, y, z), hex(if lk.ghost then "#e8fbff" else "#f4f1e8"))
		white.Material = M.SmoothPlastic
		local ring = egg(c.m, "Iris", Vector3.new(0.02, 0.72 * d, 0.72 * d) * c.L, at(c, s * (x + d * 0.44), y, z + d * 0.04), hex(lk.iris or (if lk.ghost then "#5fd0ff" else "#d4a017")))
		if lk.ghost or lk.crystal then
			ring.Material = M.Neon
		end
		egg(c.m, "Pupil", Vector3.new(0.024, 0.46 * d, 0.46 * d) * c.L, at(c, s * (x + d * 0.47), y, z + d * 0.05), hex("#0d1014"))
		ball(c.m, "Glint", 0.14 * d * c.L, at(c, s * (x + d * 0.5), y + d * 0.14, z + d * 0.14), Color3.new(1, 1, 1))
	end
end

-- A fin as a fan of rays (thin stretched petals side by side, each a little shorter or longer),
-- so its edge is softly scalloped like a real fin's. base0..base1: where the rays start (a line
-- along the body, own frame); n: the fin's flat side; each ray i of count runs from its base in
-- direction dir(t) (t 0..1 along the fan) for len(t).
local function fan(c: Ctx, name: string, base0: Vector3, base1: Vector3, n: Vector3, count: number, dir: (t: number) -> Vector3, len: (t: number) -> number, width: number, color: Color3)
	local frame = c.base * CFrame.Angles(0, math.pi, 0)
	for i = 0, count - 1 do
		local t = if count > 1 then i / (count - 1) else 0.5
		local b = base0:Lerp(base1, t)
		local d = dir(t).Unit
		local l = len(t)
		local mid = b + d * l * 0.5
		local x = n.Unit
		local y = d:Cross(x).Unit
		local cf = frame * CFrame.fromMatrix(mid * c.L, x, y, d)
		local p = egg(c.m, name, Vector3.new(0.012, width, l) * c.L, cf, color)
		look(c, p, true)
	end
end
local X = Vector3.new(1, 0, 0)
local function vYZ(up: number, back: number): Vector3
	return Vector3.new(0, up, -back)
end

local function tail(c: Ctx, z: number, h: number, kind: string, color: Color3)
	local root = Vector3.new(0, 0, z + 0.04)
	local root0, root1 = root + Vector3.new(0, h * 0.16, 0), root - Vector3.new(0, h * 0.16, 0)
	if kind == "round" then
		fan(c, "Tail", root0, root1, X, 7, function(t)
			local a = 0.75 - t * 1.5
			return vYZ(math.sin(a), math.cos(a))
		end, function(t)
			return 0.2 - math.abs(t - 0.5) * 0.08
		end, h * 0.32, color)
	elseif kind == "moon" then
		for _, s in { 1, -1 } do
			fan(c, "Tail", root, root + Vector3.new(0, s * h * 0.12, 0), X, 4, function(t)
				local a = 0.55 + t * 0.4
				return vYZ(s * math.sin(a), math.cos(a))
			end, function(t)
				return 0.12 + t * 0.18
			end, h * 0.2, color)
		end
	elseif kind == "veil" then
		fan(c, "Tail", root0, root1, X, 9, function(t)
			local a = 0.9 - t * 1.8
			return vYZ(math.sin(a), math.cos(a))
		end, function(t)
			return 0.3 + math.abs(t - 0.5) * 0.12
		end, h * 0.3, color)
	else -- fork
		for _, s in { 1, -1 } do
			fan(c, "Tail", root, root + Vector3.new(0, s * h * 0.16, 0), X, 4, function(t)
				local a = 0.2 + t * 0.55
				return vYZ(s * math.sin(a), math.cos(a))
			end, function(t)
				return 0.12 + t * 0.12
			end, h * 0.24, color)
		end
	end
end

-- The usual fish shape (and its kin: flat, pike, carp, mahi, bill, monk).
local function body(c: Ctx)
	local lk = c.look
	local kind = lk.kind
	local h, w = lk.h, lk.w
	local top, side, belly, fin = hex(lk.top), hex(lk.side), hex(lk.belly), hex(lk.fin)
	local bodyLen = if kind == "pike" or kind == "bill" then 0.6 elseif kind == "flat" then 0.66 elseif kind == "monk" then 0.5 else 0.62
	local z0 = if kind == "monk" then 0.08 else 0.02
	-- The body: the side, the darker back over it, the pale belly under it.
	local main = egg(c.m, "Body", Vector3.new(w, h, bodyLen) * c.L, at(c, 0, 0, z0), side)
	look(c, main)
	c.m.PrimaryPart = main
	local back = egg(c.m, "Back", Vector3.new(w * 0.84, h * 0.62, bodyLen * 0.94) * c.L, at(c, 0, h * 0.2, z0), top)
	look(c, back)
	local bel = egg(c.m, "Belly", Vector3.new(w * 0.86, h * 0.58, bodyLen * 0.86) * c.L, at(c, 0, -h * 0.2, z0 + 0.02), belly)
	look(c, bel)
	-- Head and snout.
	local headZ = z0 + bodyLen * 0.36
	local headLen = if kind == "pike" then 0.34 elseif kind == "bill" then 0.26 elseif kind == "monk" then 0.3 else 0.3
	local headH = if kind == "pike" then h * 0.62 elseif kind == "mahi" then h * 1.0 elseif kind == "monk" then h * 0.8 else h * 0.84
	local headW = if kind == "monk" then w * 1.0 else w * 0.9
	local head = egg(c.m, "Head", Vector3.new(headW, headH, headLen) * c.L, at(c, 0, if kind == "mahi" then h * 0.06 else 0, headZ), side)
	look(c, head)
	egg(c.m, "HeadTop", Vector3.new(headW * 0.8, headH * 0.55, headLen * 0.9) * c.L, at(c, 0, headH * 0.2, headZ), top)
	-- The gill covers: a slightly darker crescent behind each eye.
	local gill = mix(lk.side, lk.top, 0.35)
	egg(c.m, "Gill", Vector3.new(headW * 1.04, headH * 0.7, headLen * 0.34) * c.L, at(c, 0, -headH * 0.04, headZ - headLen * 0.26), gill)
	if lk.ear then
		for _, s in { -1, 1 } do
			egg(c.m, "EarSpot", Vector3.new(0.015, h * 0.22, 0.07) * c.L, at(c, s * headW * 0.51, h * 0.02, headZ - headLen * 0.3), hex(lk.ear))
		end
	end
	-- The mouth: a dark line at the snout's front, a pale lip under it.
	local snoutZ = headZ + headLen * 0.47
	if kind == "monk" then
		-- A wide frowning mouth full of little teeth, and the lure on its forehead.
		egg(c.m, "Mouth", Vector3.new(headW * 0.92, h * 0.16, 0.05) * c.L, at(c, 0, -headH * 0.1, snoutZ - 0.01), hex("#2a1a14"))
		for k = -4, 4 do
			basic(c.m, "Tooth", Vector3.new(0.012, 0.035, 0.012) * c.L, at(c, k * headW * 0.095, -headH * 0.04, snoutZ + 0.005), hex("#f4efe2"))
		end
		local a = Vector3.new(0, headH * 0.42, headZ + headLen * 0.2) * c.L
		local b = Vector3.new(0, headH * 0.42 + 0.16, headZ + headLen * 0.2 + 0.12) * c.L
		stick(c.m, "Lure", (at(c, 0, 0, 0) * CFrame.new(a)).Position, (at(c, 0, 0, 0) * CFrame.new(b)).Position, 0.012 * c.L, hex(lk.top))
		local bulb = ball(c.m, "LureLight", 0.05 * c.L, at(c, 0, headH * 0.42 + 0.17, headZ + headLen * 0.2 + 0.13), hex("#bfffef"), M.Neon)
		local light = Instance.new("PointLight")
		light.Color = hex("#9fffe0")
		light.Range = 3 * c.L
		light.Brightness = 1.2
		light.Shadows = false
		light.Parent = bulb
	else
		egg(c.m, "Mouth", Vector3.new(headW * 0.5, 0.012, 0.06) * c.L, at(c, 0, -headH * 0.12, snoutZ - 0.02), hex("#2a1e1a"))
		egg(c.m, "Lip", Vector3.new(headW * 0.42, headH * 0.14, 0.06) * c.L, at(c, 0, -headH * 0.2, snoutZ - 0.025), mix(lk.belly, lk.side, 0.3))
	end
	if kind == "pike" then
		-- The duck-bill snout.
		egg(c.m, "Snout", Vector3.new(headW * 0.8, headH * 0.6, 0.14) * c.L, at(c, 0, -headH * 0.1, snoutZ), side)
		egg(c.m, "SnoutTop", Vector3.new(headW * 0.68, headH * 0.3, 0.13) * c.L, at(c, 0, headH * 0.04, snoutZ), top)
	elseif kind == "bill" then
		-- The long bill.
		local tip = Vector3.new(0, -headH * 0.02, snoutZ + 0.22)
		local root = Vector3.new(0, -headH * 0.02, snoutZ - 0.04)
		local cfA, cfB = at(c, root.X, root.Y, root.Z), at(c, tip.X, tip.Y, tip.Z)
		stick(c.m, "Bill", cfA.Position, cfA:Lerp(cfB, 0.6).Position, 0.042 * c.L, mix(lk.top, "#1a1a1a", 0.3))
		stick(c.m, "BillTip", cfA:Lerp(cfB, 0.5).Position, cfB.Position, 0.026 * c.L, mix(lk.top, "#1a1a1a", 0.4))
	elseif kind == "carp" or lk.barbel then
		-- Whiskers at the corners of the mouth.
		for _, s in { -1, 1 } do
			local a = at(c, s * headW * 0.22, -headH * 0.16, snoutZ - 0.03).Position
			local b = at(c, s * headW * 0.38, -headH * 0.5, snoutZ - 0.08).Position
			stick(c.m, "Barbel", a, b, 0.012 * c.L, mix(lk.side, lk.belly, 0.4))
		end
	end
	if lk.beak then
		egg(c.m, "Beak", Vector3.new(headW * 0.48, headH * 0.3, 0.08) * c.L, at(c, 0, -headH * 0.05, snoutZ), hex(lk.beak))
	end
	-- Eyes.
	local eyeD = if kind == "flat" then 0.085 elseif kind == "monk" then 0.06 else 0.075
	eyes(c, headW * 0.4, headH * (if kind == "monk" then 0.3 else 0.16), headZ + headLen * 0.12, eyeD)
	-- The tail's root (the narrow wrist before the tail).
	local wristZ = z0 - bodyLen * 0.46
	local wrist = egg(c.m, "Wrist", Vector3.new(w * 0.5, h * 0.42, 0.26) * c.L, at(c, 0, 0, wristZ + 0.03), side)
	look(c, wrist)
	egg(c.m, "WristTop", Vector3.new(w * 0.42, h * 0.24, 0.24) * c.L, at(c, 0, h * 0.08, wristZ + 0.03), top)
	tail(c, wristZ - 0.1, if kind == "flat" then h * 0.8 else h, lk.tail or "fork", fin)
	-- Fins along the back: one long one (mahi, flat), a sail (marlins), or two (the spiny one in
	-- front, the soft one behind), each a fan of rays rising from the back; one under the tail.
	local hw0, hh0, hl0 = w / 2, h / 2, bodyLen / 2
	local function topAt(z: number): number
		return hh0 * math.sqrt(math.max(0, 1 - ((z - z0) / hl0) ^ 2)) * 0.96
	end
	-- A fin on the back (s = 1) or underneath (s = -1) from z a (front) to b (back), its tallest ray
	-- tall, leaning back by lean (0 upright, 1 flat).
	local function ridge(name: string, s: number, za: number, zb: number, count: number, tall: number, lean: number, shape: string?)
		fan(c, name, Vector3.new(0, s * topAt(za), za), Vector3.new(0, s * topAt(zb), zb), X, count, function(t: number): Vector3
			local a = lean * (0.6 + t * 0.6)
			return vYZ(s * math.cos(a * HALF_PI), math.sin(a * HALF_PI))
		end, function(t: number): number
			if shape == "even" then
				return tall * (0.85 + 0.15 * math.sin(t * math.pi))
			elseif shape == "sail" then
				return tall * (0.55 + 0.45 * math.sin(math.min(1, t * 1.4) * math.pi * 0.5)) * (1 - t * 0.35)
			end
			return tall * (1 - t * 0.55)
		end, math.max(0.07, math.abs(za - zb) / count * 2.2), fin)
	end
	if kind == "mahi" then
		ridge("Dorsal", 1, headZ - headLen * 0.1, wristZ + 0.06, 12, h * 0.4, 0.45, "even")
		ridge("Anal", -1, z0 - 0.04, wristZ + 0.06, 6, h * 0.3, 0.5, "even")
	elseif kind == "bill" then
		if lk.sail then
			ridge("Sail", 1, headZ - headLen * 0.25, z0 - bodyLen * 0.22, 10, h * 1.05, 0.3, "sail")
		else
			ridge("Dorsal", 1, z0 + bodyLen * 0.3, z0 + bodyLen * 0.12, 5, h * 0.85, 0.35)
		end
		ridge("Dorsal2", 1, wristZ + 0.12, wristZ + 0.06, 3, h * 0.25, 0.5)
		ridge("Anal", -1, wristZ + 0.14, wristZ + 0.06, 3, h * 0.25, 0.5)
	elseif kind == "flat" then
		ridge("Dorsal", 1, z0 + bodyLen * 0.3, z0 - bodyLen * 0.36, 10, h * 0.26, 0.45, "even")
		ridge("Anal", -1, z0 - bodyLen * 0.02, z0 - bodyLen * 0.36, 6, h * 0.22, 0.5, "even")
	elseif kind == "monk" then
		ridge("Dorsal", 1, z0 - 0.06, z0 - 0.16, 4, h * 0.4, 0.35)
	else
		ridge("Dorsal", 1, z0 + bodyLen * 0.26, z0 + bodyLen * 0.02, 6, h * 0.46, 0.35)
		ridge("Dorsal2", 1, z0 - bodyLen * 0.06, z0 - bodyLen * 0.3, 5, h * 0.32, 0.45, "even")
		ridge("Anal", -1, z0 - bodyLen * 0.14, z0 - bodyLen * 0.32, 4, h * 0.26, 0.5)
	end
	-- Fins on the sides behind the gills (swept back and out), and two under the belly.
	local pecLen = if kind == "bill" then 0.2 elseif kind == "monk" then 0.16 else 0.13
	for _, s in { -1, 1 } do
		local pz = headZ - headLen * 0.42
		local px = onSide(hw0, hh0, hl0, z0, -h * 0.1, pz) * 0.95
		local nrm = Vector3.new(0.35, s * 0.9, 0.2)
		fan(c, "Pectoral", Vector3.new(s * px, -h * 0.06, pz), Vector3.new(s * px, -h * 0.16, pz - 0.02), nrm, 4, function(t: number): Vector3
			return Vector3.new(s * 0.45, -0.25 - t * 0.35, -1)
		end, function(t: number): number
			return pecLen * (1 - math.abs(t - 0.3) * 0.5)
		end, 0.04, fin)
		if kind ~= "monk" then
			local vz = z0 + bodyLen * 0.08
			local vx = onSide(hw0, hh0, hl0, z0, -h * 0.4, vz) * 0.8
			fan(c, "Pelvic", Vector3.new(s * vx, -h * 0.42, vz), Vector3.new(s * vx, -h * 0.44, vz - 0.02), Vector3.new(s * 0.2, 0.3, 0.1), 3, function(t: number): Vector3
				return Vector3.new(s * 0.25, -0.7, -1)
			end, function(t: number): number
				return 0.09 - t * 0.02
			end, 0.035, fin)
		end
	end
	if lk.marks == "finlets" then
		for k = 0, 4 do
			local z = wristZ + 0.06 + k * 0.045
			basic(c.m, "Finlet", Vector3.new(0.012, 0.03, 0.025) * c.L, at(c, 0, h * 0.2 - k * 0.006, z), hex(lk.markColor))
			basic(c.m, "Finlet", Vector3.new(0.012, 0.03, 0.025) * c.L, at(c, 0, -h * 0.19 + k * 0.006, z), hex(lk.markColor))
		end
	end
	-- Markings on both sides, pressed to the body's skin.
	local hw, hh, hl = w / 2, h / 2, bodyLen / 2
	local mk = lk.marks
	local mc = if lk.markColor then hex(lk.markColor) else top
	if mk == "bars" then
		-- Bands over the back and down the sides (a ring just proud of the body, stopping short of
		-- the belly).
		local n = 6
		for k = 1, n do
			local z = z0 - hl * 0.62 + (k - 1) * (hl * 1.3 / (n - 1))
			local q = math.sqrt(math.max(0, 1 - ((z - z0) / hl) ^ 2))
			local p = egg(c.m, "Bar", Vector3.new(2 * hw * q * 1.05, 2 * hh * q * 0.78, 0.085) * c.L, at(c, 0, hh * q * 0.24, z), mc)
			look(c, p, true)
		end
	elseif mk == "spots" or mk == "scales" then
		local rows = if mk == "scales" then 4 else 3
		local per = if mk == "scales" then 7 else 6
		local d = if mk == "scales" then 0.07 else 0.04
		for j = 0, rows - 1 do
			local y = hh * (0.5 - j * (1.05 / math.max(1, rows - 1)))
			for k = 0, per - 1 do
				local z = z0 - hl * 0.78 + k * (hl * 1.5 / (per - 1)) + (j % 2) * hl * 0.1
				for _, s in { -1, 1 } do
					local x = onSide(hw, hh, hl, z0, y, z)
					if x > 0.012 then
						local p = egg(c.m, if mk == "scales" then "Scale" else "Spot", Vector3.new(0.01, d, d * (if mk == "scales" then 0.9 else 1)) * c.L, at(c, s * (x + 0.001), y, z), mc)
						if mk == "scales" then
							p.Transparency = 0.35
						end
						look(c, p, true)
					end
				end
			end
		end
	elseif mk == "waves" then
		for k = 0, 6 do
			local z = z0 - hl * 0.7 + k * hl * 0.24
			for _, s in { -1, 1 } do
				local y = hh * 0.42
				local x = onSide(hw, hh, hl, z0, y, z)
				egg(c.m, "Wave", Vector3.new(0.012, hh * 0.5, 0.03) * c.L, at(c, s * (x + 0.002), y, z, CFrame.Angles((k % 2 - 0.5) * 0.9, 0, 0)), mc)
			end
		end
	elseif mk == "stripes" then
		for j = 0, 2 do
			local y = hh * (0.4 - j * 0.32)
			egg(c.m, "Stripe", Vector3.new(w * 1.01, 0.014, bodyLen * 0.82) * c.L, at(c, 0, y, z0), mc)
		end
	end
	if lk.stripe then
		egg(c.m, "SideStripe", Vector3.new(w * 1.015, h * 0.14, bodyLen * 0.86) * c.L, at(c, 0, h * 0.02, z0), hex(lk.stripe))
	end
end

-- An eel: segments along a gentle wave, a ribbon fin along its back and belly, a pointed tail.
local function eel(c: Ctx)
	local lk = c.look
	local h, w = lk.h, lk.w
	local top, side, belly, fin = hex(lk.top), hex(lk.side), hex(lk.belly), hex(lk.fin)
	local N = 17
	local first: Part? = nil
	for i = 0, N - 1 do
		local t = i / (N - 1) -- 0 head .. 1 tail
		local z = 0.46 - t * 0.92
		local x = math.sin(t * math.pi * 1.6) * 0.05
		local taper = if t < 0.15 then 0.85 + t else 1 - math.max(0, t - 0.55) * 1.6
		local seg = egg(c.m, if i == 0 then "Body" else "Seg", Vector3.new(w * taper, h * taper, 0.13) * c.L, at(c, x, 0, z), side)
		look(c, seg)
		egg(c.m, "SegTop", Vector3.new(w * taper * 0.8, h * taper * 0.55, 0.12) * c.L, at(c, x, h * taper * 0.2, z), top)
		egg(c.m, "SegBelly", Vector3.new(w * taper * 0.8, h * taper * 0.5, 0.11) * c.L, at(c, x, -h * taper * 0.22, z), belly)
		if i > 1 then
			petal(c, "Ribbon", 0.012, h * 0.5 * taper, 0.15, x, h * taper * 0.5, z, CFrame.identity, fin)
			petal(c, "Ribbon", 0.012, h * 0.4 * taper, 0.15, x, -h * taper * 0.5, z, CFrame.identity, fin)
		end
		if lk.marks == "spines" and i > 0 and i < N - 1 and i % 2 == 0 then
			local sp = basic(c.m, "Spine", Vector3.new(0.012, h * 0.7 * taper, 0.03) * c.L, at(c, x, h * taper * 0.62, z, CFrame.Angles(-0.4, 0, 0)), hex(lk.markColor))
			sp.Material = M.Neon
		end
		if i == 0 then
			first = seg
		end
	end
	c.m.PrimaryPart = first
	-- The head: a rounded snout, a jaw line and eyes.
	egg(c.m, "Head", Vector3.new(w * 0.95, h * 0.9, 0.14) * c.L, at(c, 0, 0, 0.53), side)
	egg(c.m, "HeadTop", Vector3.new(w * 0.8, h * 0.5, 0.13) * c.L, at(c, 0, h * 0.18, 0.53), top)
	egg(c.m, "Mouth", Vector3.new(w * 0.5, 0.01, 0.08) * c.L, at(c, 0, -h * 0.12, 0.57), hex("#1a2a33"))
	eyes(c, w * 0.36, h * 0.14, 0.55, 0.045)
	for _, s in { -1, 1 } do
		petal(c, "Pectoral", 0.012, h * 0.4, 0.06, s * w * 0.5, -h * 0.05, 0.42, CFrame.Angles(0.3, s * 0.6, 0), fin)
	end
	petal(c, "Tail", 0.014, h * 0.9, 0.16, math.sin(1.6 * math.pi) * 0.05, 0, -0.52, CFrame.identity, fin)
end

-- A squid: the long mantle with its two fins, the head and eyes, eight arms and two long tentacles.
local function squid(c: Ctx)
	local lk = c.look
	local h, w = lk.h, lk.w
	local top, side, belly, fin = hex(lk.top), hex(lk.side), hex(lk.belly), hex(lk.fin)
	-- (The mantle points back: the arms are the "head" end, toward +z.)
	local mantle = egg(c.m, "Body", Vector3.new(w, h, 0.52) * c.L, at(c, 0, 0, -0.16), side)
	c.m.PrimaryPart = mantle
	egg(c.m, "MantleTop", Vector3.new(w * 0.86, h * 0.6, 0.5) * c.L, at(c, 0, h * 0.18, -0.17), top)
	egg(c.m, "MantleTip", Vector3.new(w * 0.5, h * 0.5, 0.2) * c.L, at(c, 0, 0, -0.43), top)
	for _, s in { -1, 1 } do
		petal(c, "Fin", 0.02, h * 0.42, 0.26, s * w * 0.55, 0, -0.32, CFrame.Angles(0, s * 0.2, s * HALF_PI * 0.8), fin)
	end
	-- Spots down the mantle.
	for k = 0, 5 do
		for _, s in { -1, 1 } do
			egg(c.m, "Spot", Vector3.new(0.01, 0.05, 0.05) * c.L, at(c, s * w * 0.47, h * (0.1 - (k % 2) * 0.2), -0.36 + k * 0.08), hex(lk.markColor))
		end
	end
	egg(c.m, "Head", Vector3.new(w * 0.86, h * 0.84, 0.18) * c.L, at(c, 0, 0, 0.12), mix(lk.side, lk.belly, 0.2))
	eyes(c, w * 0.42, h * 0.08, 0.13, 0.11)
	-- Arms: each a few short pieces curling outward and back.
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		local dx, dy = math.cos(a), math.sin(a)
		local prev = at(c, dx * w * 0.24, dy * h * 0.24, 0.2).Position
		for k = 1, 4 do
			local t = k / 4
			local p = at(c, dx * w * (0.24 + t * 0.32), dy * h * (0.24 + t * 0.32), 0.2 + t * 0.34 - t * t * 0.08).Position
			stick(c.m, "Arm", prev, p, (0.07 - t * 0.04) * c.L, if k % 2 == 0 then side else mix(lk.side, lk.belly, 0.35))
			prev = p
		end
		ball(c.m, "ArmTip", 0.03 * c.L, CFrame.new(prev), side)
	end
	for _, s in { -1, 1 } do
		local prev = at(c, s * w * 0.1, -h * 0.1, 0.2).Position
		for k = 1, 6 do
			local t = k / 6
			local p = at(c, s * w * (0.1 + t * 0.12), -h * (0.1 + math.sin(t * math.pi) * 0.25), 0.2 + t * 0.62).Position
			stick(c.m, "Tentacle", prev, p, 0.03 * c.L, side)
			prev = p
		end
		egg(c.m, "Club", Vector3.new(0.06, 0.05, 0.14) * c.L, CFrame.lookAt(prev, prev + (prev - at(c, 0, 0, 0).Position).Unit), belly)
	end
end

-- Junk.
local function junk(c: Ctx)
	local kind = c.look.kind
	if kind == "boot" then
		-- A worn leather work boot: round shaft and ankle, capped toe, stitched welt, laces through
		-- brass eyelets, a pull tab, weed caught on it.
		local leather, dark, sole = hex("#5d4030"), hex("#3e2a1f"), hex("#2b211b")
		local brass, lace = hex("#b8913a"), hex("#c8b89a")
		local b = cyl(c.m, "Body", 0.3 * c.L, 0.44 * c.L, at(c, 0, 0.15, -0.13, UP), leather, M.Leather)
		c.m.PrimaryPart = b
		egg(c.m, "Ankle", Vector3.new(0.3, 0.3, 0.36) * c.L, at(c, 0, -0.06, -0.09), leather, M.Leather)
		egg(c.m, "Heel", Vector3.new(0.29, 0.26, 0.24) * c.L, at(c, 0, -0.12, -0.17), leather, M.Leather)
		egg(c.m, "Toe", Vector3.new(0.3, 0.24, 0.42) * c.L, at(c, 0, -0.11, 0.12), leather, M.Leather)
		egg(c.m, "ToeCap", Vector3.new(0.31, 0.2, 0.24) * c.L, at(c, 0, -0.13, 0.23), dark, M.Leather)
		basic(c.m, "Welt", Vector3.new(0.33, 0.03, 0.56) * c.L, at(c, 0, -0.205, 0.0), hex("#7a5a40"), M.Leather)
		egg(c.m, "WeltToe", Vector3.new(0.33, 0.03, 0.2) * c.L, at(c, 0, -0.205, 0.27), hex("#7a5a40"), M.Leather)
		basic(c.m, "Sole", Vector3.new(0.32, 0.06, 0.56) * c.L, at(c, 0, -0.245, -0.01), sole, M.Rubber)
		egg(c.m, "SoleToe", Vector3.new(0.32, 0.06, 0.22) * c.L, at(c, 0, -0.245, 0.27), sole, M.Rubber)
		basic(c.m, "HeelBlock", Vector3.new(0.3, 0.1, 0.15) * c.L, at(c, 0, -0.3, -0.2), sole, M.Rubber)
		for k = 0, 3 do
			basic(c.m, "Tread", Vector3.new(0.3, 0.02, 0.025) * c.L, at(c, 0, -0.28, 0.12 - k * 0.07), hex("#1c1612"), M.Rubber)
		end
		-- The tongue and the lacing up the front.
		basic(c.m, "Tongue", Vector3.new(0.13, 0.36, 0.03) * c.L, at(c, 0, 0.12, 0.025, CFrame.Angles(-0.12, 0, 0)), hex("#6b4a37"), M.Leather)
		for k = 0, 4 do
			local y, z = -0.02 + k * 0.08, 0.04 - k * 0.012
			for _, sx in { -1, 1 } do
				cyl(c.m, "Eyelet", 0.035 * c.L, 0.015 * c.L, at(c, sx * 0.085, y, z, CFrame.Angles(0, math.pi / 2, 0) * CFrame.Angles(0, 0, 0)), brass, M.Metal)
			end
			basic(c.m, "Lace", Vector3.new(0.19, 0.012, 0.02) * c.L, at(c, 0, y + 0.02, z + 0.012, CFrame.Angles(0, 0, if k % 2 == 0 then 0.35 else -0.35)), lace)
		end
		egg(c.m, "Bow", Vector3.new(0.12, 0.04, 0.05) * c.L, at(c, 0, 0.36, 0.0), lace)
		-- The top: a padded collar and a pull tab at the back.
		cyl(c.m, "Cuff", 0.32 * c.L, 0.06 * c.L, at(c, 0, 0.38, -0.13, UP), dark, M.Leather)
		basic(c.m, "PullTab", Vector3.new(0.06, 0.12, 0.02) * c.L, at(c, 0, 0.42, -0.29), dark, M.Leather)
		-- A stitched seam down the side, and a worn scuff.
		for _, sx in { -1, 1 } do
			basic(c.m, "Seam", Vector3.new(0.012, 0.34, 0.012) * c.L, at(c, sx * 0.152, 0.12, -0.13), hex("#d8c7a6"))
		end
		egg(c.m, "Scuff", Vector3.new(0.02, 0.08, 0.12) * c.L, at(c, 0.148, -0.08, 0.1), hex("#8a6a50"), M.Leather)
		egg(c.m, "Weed", Vector3.new(0.05, 0.3, 0.12) * c.L, at(c, 0.14, 0.3, -0.18, CFrame.Angles(0.3, 0, 0.4)), hex("#4f8a3a"))
		egg(c.m, "Weed", Vector3.new(0.04, 0.2, 0.09) * c.L, at(c, -0.12, 0.05, 0.1, CFrame.Angles(-0.2, 0, -0.5)), hex("#5f9a45"))
	elseif kind == "can" then
		local b = cyl(c.m, "Body", 0.3 * c.L, 0.5 * c.L, at(c, 0, 0, 0, UP), hex("#c0c6cc"), M.Metal)
		c.m.PrimaryPart = b
		cyl(c.m, "Label", 0.305 * c.L, 0.32 * c.L, at(c, 0, 0, 0, UP), hex("#d84a3a"))
		cyl(c.m, "LabelBand", 0.31 * c.L, 0.08 * c.L, at(c, 0, 0.02, 0, UP), hex("#f4e6c8"))
		cyl(c.m, "Rim", 0.31 * c.L, 0.03 * c.L, at(c, 0, 0.25, 0, UP), hex("#9aa2aa"), M.Metal)
		cyl(c.m, "Rim", 0.31 * c.L, 0.03 * c.L, at(c, 0, -0.25, 0, UP), hex("#9aa2aa"), M.Metal)
		basic(c.m, "Dent", Vector3.new(0.02, 0.1, 0.08) * c.L, at(c, 0.15, 0.08, 0.03), hex("#8f969d"), M.Metal)
	elseif kind == "weed" then
		local b = egg(c.m, "Body", Vector3.new(0.3, 0.2, 0.3) * c.L, at(c, 0, -0.1, 0), hex("#3f6f2f"))
		c.m.PrimaryPart = b
		for k = 0, 9 do
			local a = k * 0.63
			egg(c.m, "Frond", Vector3.new(0.05, 0.5 + (k % 3) * 0.12, 0.12) * c.L, at(c, math.cos(a) * 0.1, 0.12, math.sin(a) * 0.1, CFrame.Angles(math.sin(a) * 0.5, a, math.cos(a) * 0.5)), mix("#4f8a3a", "#7ab648", (k % 4) / 4))
		end
	else -- bottle
		local glass = basic(c.m, "Body", Vector3.new(0.6, 0.26, 0.26) * c.L, at(c, 0, 0, 0, ALONG_Z), hex("#7fc4a8"), M.Glass)
		glass.Shape = Enum.PartType.Cylinder
		glass.Transparency = 0.45
		c.m.PrimaryPart = glass
		cyl(c.m, "Neck", 0.11 * c.L, 0.22 * c.L, at(c, 0, 0, 0.38, ALONG_Z), hex("#7fc4a8"), M.Glass).Transparency = 0.4
		cyl(c.m, "Cork", 0.1 * c.L, 0.1 * c.L, at(c, 0, 0, 0.52, ALONG_Z), hex("#b98a55"), M.Wood)
		cyl(c.m, "Scroll", 0.12 * c.L, 0.42 * c.L, at(c, 0, -0.02, -0.02, ALONG_Z), hex("#f1e2b8"), M.Fabric)
		basic(c.m, "Ribbon", Vector3.new(0.13, 0.13, 0.03) * c.L, at(c, 0, -0.02, 0), hex("#c62828"), M.Fabric)
	end
end

function FishModels.fish(id: string, cf: CFrame, parent: Instance, scale: number?): Model
	local f = Fishing.fish(id) or Fishing.FISH[1]
	local lk = f.look
	local m = Instance.new("Model")
	m.Name = "Fish_" .. f.id
	local L = (lk.len or (if f.rarity == "junk" then 2.4 else 3.4)) * (scale or 1)
	local c: Ctx = { m = m, base = cf, L = L, look = lk, ghost = lk.ghost == true }
	if f.rarity == "junk" then
		junk(c)
	elseif lk.kind == "eel" then
		eel(c)
	elseif lk.kind == "squid" then
		squid(c)
	else
		body(c)
	end
	if lk.glow and m.PrimaryPart then
		local light = Instance.new("PointLight")
		light.Name = "Glow"
		light.Color = hex(lk.glow)
		light.Range = L * 1.6
		light.Brightness = 1.1
		light.Shadows = false
		light.Parent = m.PrimaryPart
	end
	m.Parent = parent
	return m
end

-- ---- The rod --------------------------------------------------------------------------------------

FishModels.ROD_LEN = 7.2

function FishModels.rod(id: string, grip: CFrame, parent: Instance): (Model, CFrame)
	local r = Fishing.rod(id)
	local blank, accent, wrap = hex(r.colors[1]), hex(r.colors[2]), hex(r.colors[3])
	local metal = if id == "golden" then hex("#ffd54a") else hex("#b8c0c8")
	local m = Instance.new("Model")
	m.Name = "FishingRod"
	local function along(y: number): CFrame
		return grip * CFrame.new(0, y, 0)
	end
	-- The handle: a cork grip, the butt cap, the reel seat with its winding check.
	local handle = cyl(m, "Handle", 0.36, 1.5, along(-0.2) * UP, accent, if id == "starter" then M.Wood else M.Fabric)
	m.PrimaryPart = handle
	cyl(m, "Butt", 0.42, 0.22, along(-1.02) * UP, hex("#262626"), M.Rubber)
	cyl(m, "Seat", 0.3, 0.7, along(0.88) * UP, metal, M.Metal)
	cyl(m, "Check", 0.34, 0.1, along(1.25) * UP, wrap, M.Metal)
	-- The reel under the seat: its foot, the spool with line on it, the handle and its knob.
	basic(m, "ReelFoot", Vector3.new(0.12, 0.42, 0.14), along(0.86) * CFrame.new(0, 0, -0.25), metal, M.Metal)
	local spoolAt = along(0.86) * CFrame.new(0, 0, -0.52)
	cyl(m, "Spool", 0.56, 0.36, spoolAt, wrap, M.Metal)
	cyl(m, "SpoolLine", 0.44, 0.26, spoolAt, hex("#e8f4ff"))
	cyl(m, "SpoolRim", 0.6, 0.06, spoolAt * CFrame.new(-0.17, 0, 0), metal, M.Metal)
	cyl(m, "SpoolRim", 0.6, 0.06, spoolAt * CFrame.new(0.17, 0, 0), metal, M.Metal)
	basic(m, "ReelArm", Vector3.new(0.06, 0.08, 0.42), spoolAt * CFrame.new(0.24, 0, -0.12), metal, M.Metal)
	cyl(m, "ReelKnob", 0.14, 0.18, spoolAt * CFrame.new(0.3, 0, -0.3) * CFrame.Angles(0, HALF_PI, 0) * ALONG_Z, hex("#1a1a1a"))
	-- The blank: four tapering lengths, a coloured wrap at each joint, guides along its top.
	local y = 1.3
	local LEN = FishModels.ROD_LEN
	local pieces = { { 0.22, 1.9 }, { 0.17, 1.8 }, { 0.12, 1.6 }, { 0.08, LEN - 1.3 - 5.3 } }
	for i, pc in pieces do
		local d, l = pc[1], pc[2]
		cyl(m, "Blank", d, l, along(y + l / 2) * UP, blank, if id == "starter" then M.Wood else M.SmoothPlastic)
		cyl(m, "Wrap", d + 0.05, 0.12, along(y + 0.06) * UP, wrap)
		-- A guide: a little ring on a foot, line side (-Z).
		local gy = y + l * 0.7
		basic(m, "GuideFoot", Vector3.new(0.05, 0.1, 0.12 + i * 0.01), along(gy) * CFrame.new(0, 0, -d / 2 - 0.05), metal, M.Metal)
		local ring = cyl(m, "Guide", 0.2 - i * 0.025, 0.035, along(gy) * CFrame.new(0, 0, -d / 2 - 0.16) * UP, metal, M.Metal)
		ring.Transparency = 0
		y += l
	end
	ball(m, "TipTop", 0.09, along(LEN), metal, M.Metal)
	if id == "golden" then
		for _, p in m:GetChildren() do
			if p:IsA("BasePart") and (p.Name == "Blank") then
				p.Material = M.Foil
			end
		end
	end
	m.Parent = parent
	return m, CFrame.new(0, LEN + 0.05, 0)
end

-- ---- The bobber -----------------------------------------------------------------------------------

function FishModels.bobber(cf: CFrame, parent: Instance, scale: number?): Model
	local s = scale or 1
	local m = Instance.new("Model")
	m.Name = "Bobber"
	local top = egg(m, "Top", Vector3.new(0.62, 0.5, 0.62) * s, cf * CFrame.new(0, 0.12 * s, 0), hex("#e53935"))
	m.PrimaryPart = top
	egg(m, "Bottom", Vector3.new(0.6, 0.46, 0.6) * s, cf * CFrame.new(0, -0.08 * s, 0), hex("#fafafa"))
	cyl(m, "Band", 0.63 * s, 0.05 * s, cf * CFrame.new(0, 0.02 * s, 0) * UP, hex("#212121"))
	cyl(m, "Stem", 0.07 * s, 0.4 * s, cf * CFrame.new(0, 0.5 * s, 0) * UP, hex("#fafafa"))
	ball(m, "StemTip", 0.1 * s, cf * CFrame.new(0, 0.72 * s, 0), hex("#ffd23f"))
	cyl(m, "Keel", 0.06 * s, 0.25 * s, cf * CFrame.new(0, -0.38 * s, 0) * UP, hex("#9e9e9e"), M.Metal)
	m.Parent = parent
	return m
end

return FishModels
