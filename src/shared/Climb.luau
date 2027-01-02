--!strict
-- Getting in over the side: the cars with no door to open (a dune buggy, a gun truck, a racer, a boat, a
-- longship) and the ones under a glass dome that lifts (Catalog.CLIMBS, tools/models/doors.mjs). They stand by
-- the car, spring up, bring their knees over its side and drop into the seat; out again, the same backwards.
-- client/CarDrive moves the player's own driver with it, client/OtherBoarding everyone else's.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local DriverPose = require(Shared:WaitForChild("DriverPose"))

local Climb = {}

Climb.IN = 0.62 -- seconds
Climb.OUT = 0.5
Climb.OFF = 7 -- where they stand once they're out (server/GetIn)
local GAP = 1.3 -- how far off the car's side they stand (studs)
local OVER = 0.15 -- and how much air there is under their shoes as they go over it

export type Side = { side: number, out: number, up: number }

local all: any = nil
-- How one gets in this car (nil: it has a door, or nothing to climb over).
function Climb.of(id: any): Side?
	if all == nil then
		all = (require(Shared:WaitForChild("Models"):WaitForChild("Catalog")) :: any).CLIMBS or false
	end
	return if all and type(id) == "string" then all[id] else nil
end

local function ease(t: number): number
	return t * t * (3 - 2 * t)
end

-- A driver's drawn smaller than the player on foot, to fit the cabin (server/Driver). Getting in over the side
-- there's nothing to hide that, so they're their own size on the ground and come down to the seat's on the way:
-- how many times the driver's size they are `u` of the way in (`tall`: on foot).
function Climb.growth(u: number, tall: number?): number
	return 1 + ((tall or 1) - 1) * (1 - ease(math.clamp((u - 0.15) / 0.7, 0, 1)))
end

-- How many times the driver's size `character`, the same person on foot, is.
function Climb.tall(driver: Instance, character: Instance?): number
	local a, b = driver:FindFirstChild("UpperTorso"), character and character:FindFirstChild("UpperTorso")
	if a and b and a:IsA("BasePart") and b:IsA("BasePart") then
		return math.clamp(b.Size.Y / a.Size.Y, 1, 3)
	end
	return 1
end

-- Draws them `growth` times the driver's size. (Their parts have to be put in place again after.)
local sizes: { [Model]: { own: number, now: number } } = setmetatable({}, { __mode = "k" }) :: any
function Climb.size(driver: Model, growth: number)
	local was = sizes[driver]
	if not was then
		if growth == 1 then
			return
		end
		was = { own = driver:GetScale(), now = 1 }
		sizes[driver] = was
	end
	if math.abs(was.now - growth) > 1e-3 or (growth == 1 and was.now ~= 1) then
		was.now = growth
		driver:ScaleTo(was.own * growth)
	end
end

-- Something worn, held at `off` from a body part, at that size.
function Climb.worn(off: CFrame, growth: number): CFrame
	return if growth == 1 then off else off + off.Position * (growth - 1)
end

-- A rig's measurements, all lengths, `k` times as big.
local function bigger(v: any, k: number): any
	if type(v) == "number" or typeof(v) == "Vector3" then
		return v * k
	elseif type(v) == "table" then
		local t = {}
		for key, x in v do
			t[key] = if key == "sx" then x else bigger(x, k)
		end
		return t
	end
	return v
end

-- Where every part of them is (in the car's own frame, as DriverPose.pose) `u` of the way in: 0 standing by the
-- car, 1 in the seat, hands on the wheel. `off`: how far from the car's middle they stand, level with it (as
-- they get out: where server/GetIn puts them). `tall`: Climb.tall.
function Climb.pose(rig: DriverPose.Rig, cab: DriverPose.Cabin, scale: number, lean: number, how: Side, u: number, off: number?, tall: number?): { [string]: CFrame }
	u = math.clamp(u, 0, 1)
	local growth = Climb.growth(u, tall)
	if growth ~= 1 then
		rig = bigger(rig, growth)
	end
	local s1 = rig.sides[1]
	local leg, arm = s1.ta + s1.tb, s1.a + s1.b1 + s1.b2
	local hip = cab.hip * scale
	-- Standing: hips a leg's length up. In between: the shoes clear of the car's side, knees up.
	local stand = leg * 0.98 + s1.footY - rig.seat
	local tuck = leg * 0.42 + s1.footY
	local top = math.max(how.up * scale + OVER + tuck, hip.Y + 0.35, stand + 0.3)
	local away = (off or how.out * scale + GAP) - how.side * hip.X
	-- Across the car's side in the middle of it, while they're at the highest.
	local across = ease(math.clamp((u - 0.12) / 0.8, 0, 1))
	local y = if u < 0.5 then stand + (top - stand) * math.sin(u * math.pi) else hip.Y + (top - hip.Y) * math.sin(u * math.pi)
	local at = Vector3.new(hip.X + how.side * away * (1 - across), y, if off then hip.Z * across else hip.Z)
	-- The legs: straight down, up in front of them over the side, then down to the pedals.
	local pedals = cab.pedals * scale - hip
	local down = Vector3.new(0, -leg * 0.98 - s1.footY + rig.seat, s1.footZ * 0.25)
	local up = Vector3.new(0, -tuck + rig.seat, leg * 0.55)
	local feet = if u < 0.45 then down:Lerp(up, ease(u / 0.45)) else up:Lerp(pedals, ease(math.clamp((u - 0.55) / 0.45, 0, 1)))
	-- The hands: by their sides, out for balance, then to the wheel.
	local wheel = cab.wheel * scale - hip
	local low = Vector3.new(0, rig.seat + arm * 0.25, arm * 0.45)
	local hands = low:Lerp(wheel, ease(math.clamp((u - 0.4) / 0.6, 0, 1)))
	local rim = cab.rim * (1 + 0.7 * (1 - ease(math.clamp((u - 0.45) / 0.5, 0, 1))))
	local over = math.sin(u * math.pi)
	return DriverPose.pose(rig, {
		hip = at / scale,
		back = cab.back,
		wheel = (at + hands) / scale,
		tilt = cab.tilt,
		rim = rim,
		pedals = (at + feet) / scale,
		roof = cab.roof,
	}, scale, lean * ease(u), {
		wheel = 0,
		-- (Leaning in over the side as they go, and looking where they're about to sit.)
		lean = -how.side * 0.22 * over,
		nod = 0.3 * over,
		look = -how.side * 0.4 * (1 - u) * math.min(1, u * 4),
	})
end

export type Figure = { rig: DriverPose.Rig, cab: DriverPose.Cabin, scale: number, lean: number, how: Side, seat: CFrame, torso: BasePart, model: Model, tall: number, parts: { BasePart }, on: { { name: string, off: CFrame? } } }

-- A driver as they sit (server/Driver's copy of the player, or a copy of that), ready to be moved. nil: that car
-- isn't climbed into, or they can't be posed. `character`: the player on foot.
function Climb.figure(driver: Instance, id: any, scale: number, character: Instance?): Figure?
	local how = Climb.of(id)
	local cab = how and ((require(Shared:WaitForChild("Models"):WaitForChild("Catalog")) :: any).CABINS or {})[id]
	local lean = driver:GetAttribute("Lean")
	if not (how and cab and driver:IsA("Model") and type(lean) == "number" and DriverPose.isRig(driver)) then
		return nil
	end
	local rig = DriverPose.measure(driver)
	local f: Figure = {
		rig = rig, cab = cab, scale = scale, lean = lean, how = how, parts = {}, on = {}, model = driver, tall = Climb.tall(driver, character),
		seat = Climb.pose(rig, cab, scale, lean, how, 1).LowerTorso, torso = driver:FindFirstChild("LowerTorso") :: BasePart,
	}
	for _, p in driver:GetDescendants() do
		if p:IsA("BasePart") then
			if p.Parent == driver then
				table.insert(f.parts, p)
				table.insert(f.on, { name = p.Name })
			else
				local on = DriverPose.mount(driver, p)
				if on then
					table.insert(f.parts, p)
					table.insert(f.on, { name = on.Name, off = on.CFrame:ToObjectSpace(p.CFrame) })
				end
			end
		end
	end
	return f
end

-- Where their car stands, by them sitting in it.
function Climb.base(f: Figure): CFrame
	return f.torso.CFrame * f.seat:Inverse()
end

-- Moves them `u` of the way in, the car standing at `base` (its nose along +Z).
function Climb.move(f: Figure, base: CFrame, u: number, off: number?)
	local growth = Climb.growth(u, f.tall)
	Climb.size(f.model, growth)
	local pose = Climb.pose(f.rig, f.cab, f.scale, f.lean, f.how, u, off, f.tall)
	local parts: { BasePart }, cfs: { CFrame } = {}, {}
	for i, on in f.on do
		local at = pose[on.name]
		if at then
			table.insert(parts, f.parts[i])
			table.insert(cfs, base * (if on.off then at * Climb.worn(on.off, growth) else at))
		end
	end
	workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
end

return Climb
