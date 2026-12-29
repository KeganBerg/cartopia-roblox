--!strict
-- Two of the Crate Depot's moments round the crate itself (client/CrateScene):
--   prizes: the best cars the picked crate holds, on hazard-edged plinths along the back wall;
--   leave: a car you've won drives away when you're done with it: the turntable sinks and swings it
--   round, its lamps come on, and it pulls off the lift and out past the camera (shared/CrateMotion
--   `away`, posed from the time alone).

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Kit = require(script.Parent.CrateKit)
local Thumb = require(script.Parent.Thumb)
local CrateMotion = require(Shared:WaitForChild("CrateMotion"))
local Wheels = require(Shared:WaitForChild("Models"):WaitForChild("Wheels")) :: any

local CrateShow = {}

local K, ORIGIN = Kit.K, Kit.ORIGIN
local P, CF, part = Kit.P, Kit.CF, Kit.part

local function still(m: Model)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
end

-- ── Prizes on show ───────────────────────────────────────────────────────────────────────────────

-- Where the three stand (metres): the best in the middle and highest, the others either side. A
-- tall screen sees less of the room to the sides, so they stand closer in.
type Stand = { x: number, z: number, h: number, w: number, d: number, yaw: number, sign: number }
local function stands(wide: boolean): { Stand }
	local x = if wide then 2.75 else 1.62
	-- (There the crate would hide half of a side one's words, so they're at its outer end.)
	local side = if wide then 0 else 0.5
	return {
		{ x = 0, z = -5.35, h = if wide then 1.5 else 1.3, w = 2.5, d = 1.7, yaw = -0.95, sign = 0 },
		{ x = -x, z = if wide then -4.55 else -4.3, h = 0.5, w = 2.35, d = 1.6, yaw = 0.8, sign = -side },
		{ x = x, z = if wide then -4.55 else -4.3, h = 0.5, w = 2.35, d = 1.6, yaw = -0.8, sign = side },
	}
end

-- A car on show: a new one, or yours in a paint the crate holds.
export type Car = { model: string, color: string, finish: string?, stripe: any?, mods: { string }?, skin: string?, modSkin: string?, hat: any? }
export type Shown = { folder: Folder, step: (now: number, dt: number, stowed: boolean) -> () }

-- Puts the first three of `cars` (best first: { model, color }) on their plinths in `parent`. They drop on to them one
-- after the other from `at` (the scene's clock) on.
function CrateShow.prizes(parent: Instance, cars: { Car }, wide: boolean, at: number, calm: boolean, under: boolean?): Shown
	local folder = Instance.new("Folder")
	folder.Name = "Prizes"
	local list: { { model: Model, rest: CFrame, from: number, done: boolean } } = {}
	local next = 1
	local places = stands(wide)
	if #cars == 2 then
		table.remove(places, 1) -- (Two stand one either side.)
	end
	-- (One a frame: three cars at once held the picture up.)
	local built = 0
	local function build()
		built += 1
		local i, s = built, places[built]
		-- (A car whose shapes aren't here gives its place to the next: never an empty plinth.)
		local m: Model? = nil
		while cars[next] and not m do
			local car = cars[next]
			m = Thumb.carModel(car.model, { color = car.color, finish = car.finish, stripe = car.stripe }, car.hat, car.mods, car.skin, car.modSkin)
			next += 1
		end
		if not m then
			built = #places
			return
		end
		local base = CFrame.new(ORIGIN + P(s.x, 0, s.z))
		part(folder, Vector3.new(s.w, s.h - 0.06, s.d), base * CF(0, (s.h - 0.06) / 2, 0), { color = "#2b343a", material = Enum.Material.Metal })
		part(folder, Vector3.new(s.w + 0.08, 0.06, s.d + 0.08), base * CF(0, s.h - 0.03, 0), { color = "#8a979f", material = Enum.Material.DiamondPlate })
		-- A yellow and black edge along the front, as on the lift.
		local n = 14
		for k = 0, n - 1 do
			part(folder, Vector3.new((s.w + 0.08) / n, 0.09, 0.02), base * CF(-(s.w + 0.08) / 2 + (k + 0.5) * (s.w + 0.08) / n, s.h - 0.075, s.d / 2 + 0.05), { color = if k % 2 == 0 then "#ffc400" else "#1b1b1b", shadow = false })
		end
		local face = part(folder, Vector3.new(1.2, 0.32, 0.03), base * CF(s.sign, s.h - 0.31, s.d / 2 + 0.01), { color = "#1a2126", shadow = false })
		Kit.sign(face, "WIN ME", "#ffc400", "#1a2126", Enum.Font.LuckiestGuy)
		still(m)
		local _, size = m:GetBoundingBox()
		-- (A hat's height doesn't count against the car under it.)
		m:ScaleTo(math.min(2.15 * K / math.max(size.X, size.Z, 0.1), (if cars[next - 1].hat then 1.7 else 1.15) * K / math.max(size.Y, 0.1)))
		m:PivotTo(CFrame.new(ORIGIN))
		local box, dims = m:GetBoundingBox()
		local foot = ORIGIN.Y - (box.Position.Y - dims.Y / 2)
		local yaw = if size.X > size.Z then s.yaw - math.pi / 2 else s.yaw
		local rest = base * CFrame.new(0, s.h * K + foot, 0) * CFrame.Angles(0, yaw, 0)
		m:PivotTo(if calm or under then rest else Kit.HIDE)
		m.Parent = folder
		table.insert(list, { model = m, rest = rest, from = at + 0.12 + (i - 1) * 0.1, done = calm or under == true })
	end
	local parts: { BasePart }, rests: { CFrame } = {}, {}
	local down = if under then 1 else 0
	if not under then
		folder.Parent = parent
		build()
	end
	-- Everything that moves, and where it stands.
	local function gather()
		for _, c in list do
			c.done = true
			c.model:PivotTo(c.rest)
		end
		for _, d in folder:GetDescendants() do
			if d:IsA("BasePart") then
				table.insert(parts, d)
				table.insert(rests, d.CFrame)
			end
		end
	end
	local function sink()
		local off = Vector3.new(0, -2.8 * K * down * down * (3 - 2 * down), 0)
		local cfs = table.create(#rests)
		for i, r in rests do
			cfs[i] = r + off
		end
		Kit.moveAll(parts, cfs)
	end
	return {
		folder = folder,
		-- `stowed`: they go down through the floor, out of the way of a prize, and come back up as the
		-- next crate falls in. (`under`: put together down there, so none of it shows till then.)
		step = function(now: number, dt: number, stowed: boolean)
			if built < #places then
				build()
				if under and built >= #places then
					folder.Parent = parent
					gather()
					sink()
				end
				return
			end
			local was = down
			down = math.clamp(down + (if stowed then dt else -dt) / 0.55, 0, 1)
			if down ~= was then
				if #parts == 0 then
					gather()
				end
				sink()
			end
			for _, c in list do
				if not c.done and now >= c.from then
					local y, rest = CrateMotion.setDown(now - c.from)
					c.done = rest
					c.model:PivotTo(c.rest + Vector3.new(0, y * K, 0))
				end
			end
		end,
	}
end

-- ── Driving away ─────────────────────────────────────────────────────────────────────────────────

export type Leaving = { step: (t: number) -> boolean }

-- Rigs the prize to drive off. `heading` is the way its nose points now (radians about Y, 0 towards
-- the camera), `foot` its pivot's height over its tyres (studs), `ground(r)` the floor's height
-- (metres) `r` metres from the lift's middle, and `dust` what the back tyres kick up.
function CrateShow.leave(m: Model, id: string, heading: number, foot: number, floor: (t: number, r: number) -> number, dust: ParticleEmitter?, carry: Instance): Leaving
	local parts: { BasePart } = {}
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(parts, d)
		end
	end
	local pivot = m:GetPivot()
	local rel: { CFrame } = {}
	for i, p in parts do
		rel[i] = pivot:ToObjectSpace(p.CFrame)
	end
	local rig = Wheels.rig(m, id, pivot, parts)
	local lamps: { BasePart } = {}
	for _, p in parts do
		if p:HasTag("CarLamp") then
			table.insert(lamps, p)
		end
	end
	local _, dims = m:GetBoundingBox()
	local reach = math.max(dims.X, dims.Z) * 0.32
	local nose = part(carry, Vector3.new(0.1, 0.1, 0.1), Kit.HIDE, { transparency = 1, shadow = false })
	local beam = Kit.light("SpotLight", nose, { Color = Color3.fromRGB(255, 246, 224), Brightness = 0, Range = 34, Angle = 75, Face = Enum.NormalId.Back, Shadows = false }) :: SpotLight
	local lit, puffed = false, 0
	local gone = 0
	return {
		-- Poses the car `t` seconds after it was sent off. True once it's out of the picture.
		step = function(t: number): boolean
			local a = CrateMotion.away(t, heading)
			local way = Vector3.new(math.sin(a.heading), 0, math.cos(a.heading))
			local at = Vector3.new(a.x, 0, a.z) * K
			-- (Each axle rides whatever's under it: the turntable, the lift's edge, the floor.)
			local function under(k: number): number
				local q = at + way * k * reach
				return floor(t, q.Magnitude / K) * K
			end
			local front, back = under(1), under(-1)
			local pitch = -math.atan((front - back) / (2 * reach)) - a.squat
			local body = CFrame.new(ORIGIN + at + Vector3.new(0, (front + back) / 2, 0)) * CFrame.Angles(0, a.heading, 0) * CFrame.Angles(pitch, 0, 0) * CFrame.new(0, foot, 0)
			local cfs = table.create(#parts)
			for i, r in rel do
				cfs[i] = body * r
			end
			if rig then
				rig.angle = (a.gone + a.spin) * K / rig.radius
				rig.steer = a.steer
				Wheels.into(rig, body, cfs)
			end
			Kit.moveAll(parts, cfs)
			nose.CFrame = body * CFrame.new(0, dims.Y * 0.1, math.max(dims.X, dims.Z) * 0.5)
			if a.lamps and not lit then
				lit = true
				for _, p in lamps do
					p.Material = Enum.Material.Neon
				end
			end
			beam.Brightness = if lit then 2 else 0
			gone = a.gone
			if dust and gone > 0.05 and gone < 2.4 and t - puffed > 0.05 then
				puffed = t;
				(dust.Parent :: BasePart).CFrame = CFrame.new((body * CFrame.new(0, 0.2 - foot, -reach)).Position)
				dust:Emit(3)
			end
			return gone > CrateMotion.AWAY_OUT
		end,
	}
end

return CrateShow
