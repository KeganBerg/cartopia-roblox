--!strict
-- The prize itself, on the ride (Kegan, 2027-01-02: "make reveals more exciting in general"). The car
-- that was behind the door tears past the camera as a black shape with its lamps lit and leads the way
-- through the place, drifting into every bend. As the ride arrives it leaps, swings round in mid-air into
-- its own colours and hangs there, and then it's over your head and its card lands. Everything comes
-- from the time alone, as in the places.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Kit = require(script.Parent.Kit)
local Builder = require(Shared:WaitForChild("Models"):WaitForChild("Builder")) :: any
local Wheels = require(Shared:WaitForChild("Models"):WaitForChild("Wheels")) :: any
local Thumb = require(script.Parent.Parent.Thumb) :: any
local hash, seg, smooth = Kit.hash, Kit.seg, Kit.smooth

local Lead = {}

-- The car to show: its model, paint and finish (and a body skin it wears).
export type Car = { id: string, color: string?, finish: string?, skin: string? }

-- How long it hangs there before its card lands, by level: the rarer, the longer.
Lead.HERO = { 1, 1.1, 1.2, 1.35, 1.5, 1.7, 1.9, 2.3 }

local TRAIL = 7 -- pieces in each lamp's streak
local AWAY = CFrame.new(0, -940, 0)

export type Ridden = {
	path: Kit.Path,
	-- How far along the road it all is `t` seconds after the door went, and how fast.
	ride: (t: number) -> (number, number),
	sway: ((d: number) -> number)?,
	time: number,
	hero: number,
	height: number, -- the camera's, over the road
}

-- Builds it. Returns pose(m, lens), or nil when its model isn't here.
function Lead.new(b: Kit.Build, folder: Instance, origin: CFrame, car: Car, level: number, r: Ridden): ((m: Kit.Moment, lens: number) -> ())?
	local ok, model = pcall(Thumb.carModel, car.id, { color = car.color or "#e53935", finish = car.finish or "gloss" }, nil, nil, car.skin)
	if not ok or not model or Builder.boxed(model) then
		return nil
	end
	local parts: { BasePart } = {}
	local pivot = model:GetPivot()
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(parts, d)
		end
	end
	local _, size = model:GetBoundingBox()
	local rok, rig = pcall(Wheels.rig, model, car.id, pivot, parts)
	rig = if rok then rig else nil
	local rel, own, lit = table.create(#parts), table.create(#parts), table.create(#parts)
	for i, p in parts do
		rel[i] = pivot:ToObjectSpace(p.CFrame)
		own[i] = p.Color
		lit[i] = p.Material == Enum.Material.Neon
		p.Anchored = true
		p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
		p.CFrame = origin * AWAY
		p.Parent = folder
	end
	model:Destroy()
	-- (Cars face +Z; the road runs down -Z. The pivot can be off the ground: its wheels go on it.)
	local long, wide = size.Z, size.X
	local low = math.huge
	for i, p in parts do
		low = math.min(low, rel[i].Position.Y - p.Size.Y / 2)
	end
	low = math.max(low, -size.Y)

	-- Its lamps' streaks, hanging on the road behind it, and the flames and smoke off it.
	local trail: { { BasePart } } = {}
	for e = 1, 2 do
		trail[e] = {}
		for j = 1, if b.low then 4 else TRAIL do
			trail[e][j] = b.glows(b.part("Block", Vector3.new(0.5, 0.35, 1), AWAY, "#ffffff", "neon", 0.1 + 0.75 * (j - 1) / TRAIL))
		end
	end
	local flames: { BasePart } = {}
	for i = 1, 4 do
		flames[i] = b.part("Wedge", Vector3.new(0.9, 0.9, 3), AWAY, if i <= 2 then "#fff1c2" else "#ff8a2a", "neon", if i <= 2 then 0 else 0.25)
	end
	local smoke: { Kit.Picture } = {}
	for i = 1, if b.low then 4 else 9 do
		smoke[i] = b.puff("stormpuff", AWAY, 9, 7, Color3.fromHex("#e8ebf5"), 1)
	end

	-- Where it is on the road at time t: out from beside the camera, then on ahead, never still.
	local function ahead(t: number): number
		local k = seg(t, 0.1, 1.05)
		return -16 + (long * 1.1 + 22) * (1 - (1 - k) ^ 3) + 5 * math.sin(t * 2.1) * k
	end
	local function across(t: number): number
		return (9.5 * math.sin(t * 2.3 + 0.9) + 2.5 * math.sin(t * 4.1)) * (1 - 0.6 * seg(t, r.time - 0.5, r.time)) + 5 * (1 - seg(t, 0, 0.9))
	end
	local function spot(t: number): CFrame
		local d = r.ride(t) + ahead(t)
		local x = across(t) + (if r.sway then r.sway(math.max(0, d)) else 0)
		-- (Its tail hangs out the way it's going: a drift, not a lane change.)
		local dx = (across(t + 0.05) - across(t - 0.05)) / 0.1
		local slide = math.clamp(dx * 0.021, -0.75, 0.75)
		local hop = math.abs(math.sin(t * 9)) * 0.12
		return r.path.at(math.max(0, d)) * CFrame.new(x, hop, if d < 0 then -d else 0) * CFrame.Angles(0, -slide, slide * 0.14)
	end

	local cfs = table.create(#parts)
	local shown = -1
	local angle, lastT = 0, 0
	return function(m: Kit.Moment, lens: number)
		local t, since = m.t, m.since
		if t < 0.02 or since > r.hero + 0.1 then
			for i, p in parts do
				m.move(p, AWAY)
			end
			for _, list in trail do
				for _, p in list do
					m.move(p, AWAY)
				end
			end
			for _, p in flames do
				m.move(p, AWAY)
			end
			for _, q in smoke do
				q.img.ImageTransparency = 1
			end
			return
		end
		local at = spot(math.min(t, r.time))
		if since > 0 then
			-- Off the end and up: it swings round to face you, near enough to fill the view.
			local cam = workspace.CurrentCamera
			local view = if cam then cam.ViewportSize else Vector2.new(1280, 720)
			local shape = view.X / math.max(1, view.Y)
			local fill = if shape > 1 then 0.56 else 0.9
			local near = (long * 0.78 + wide * 0.5) / (fill * 2 * math.tan(math.rad(lens) / 2) * shape)
			local k = 1 - (1 - seg(since, 0, 0.62)) ^ 3
			local spins = if level >= 6 then 1 else 0
			local yaw = (math.pi * 0.74 + math.pi * 2 * spins) * (1 - (1 - seg(since, 0, 0.55 + 0.35 * spins)) ^ 3) + since * 0.16
			local hang = m.cam * CFrame.new(0, near * (-0.27 + 0.09 * math.sin(math.min(1, since / r.hero) * math.pi)), -near)
			local pose = hang * CFrame.Angles(0.1 - 0.05 * since, yaw, 0.1 * math.sin(since * 1.7) * k)
			-- (Then over your head, and the card's there.)
			local go = seg(since, r.hero - 0.26, r.hero + 0.06) ^ 2.4
			pose = pose:Lerp(m.cam * CFrame.new(near * 0.2, near * 0.75, near * 0.5) * CFrame.Angles(-0.5, yaw, -0.5), go)
			-- (From where it was ahead of the camera, which glides on after it: never through it.)
			at = (m.cam * CFrame.new(across(r.time), -r.height, -ahead(r.time))):Lerp(pose, k)
		end
		-- Black, with its lamps on; its own colours as it leaps.
		local show = math.floor(seg(since, 0, 0.16) * 6 + 0.01) / 6
		if show ~= shown then
			shown = show
			local dark = Color3.fromHex("#10162a")
			for i, p in parts do
				if not lit[i] then
					p.Color = dark:Lerp(own[i], show)
				end
			end
		end
		local base = at * CFrame.new(0, -low, 0) * CFrame.Angles(0, math.pi, 0)
		for i in parts do
			cfs[i] = base * rel[i]
		end
		if rig then
			-- (Not Wheels.into: that tells client/MotionBlur, which smears cars out in the world.)
			angle += (if since < 0 then math.min(m.speed, 150) else 60) * math.clamp(t - lastT, 0, 0.1) / rig.radius
			lastT = t
			local steer = math.clamp((across(t + 0.1) - across(t - 0.1)) * -0.06, -Wheels.MAX_LOCK, Wheels.MAX_LOCK)
			for _, c in rig.corners do
				local spin = CFrame.new(c.centre) * (if c.front then CFrame.Angles(0, -steer, 0) else CFrame.identity) * CFrame.Angles(angle, 0, 0) * CFrame.new(-c.centre)
				for k, i in c.index do
					cfs[i] = base * spin * c.rel[k]
				end
			end
		end
		for i, p in parts do
			m.move(p, cfs[i])
		end
		-- The streaks: where each tail lamp was a moment ago.
		for e, list in trail do
			local side = (if e == 1 then -1 else 1) * wide * 0.36
			local was: Vector3? = nil
			for j = 0, #list do
				local back = t - j * 0.035
				local on = back > 0.12 and since < 0.3
				local p = if back < r.time then (spot(back) * CFrame.new(side, size.Y * 0.42, long * 0.47)).Position else nil
				if j > 0 then
					local q = list[j]
					if on and p and was and (p - was).Magnitude > 0.05 then
						q.Size = Vector3.new(0.55, 0.35, (p - was).Magnitude + 0.1)
						m.move(q, CFrame.lookAt((p + was) / 2, was))
					else
						m.move(q, AWAY)
					end
				end
				was = p
			end
		end
		-- Flames out of the back as it shifts, and all the way through its leap.
		local burst = if since >= 0 then 1 - seg(since, 0.5, 0.9) else math.max(0, math.sin(t * 7.5)) ^ 3
		for i, p in flames do
			if burst < 0.08 then
				m.move(p, AWAY)
				continue
			end
			local side = if i % 2 == 0 then 1 else -1
			local reach = (if i <= 2 then 4 else 7.5) * burst * (0.8 + 0.4 * hash(math.floor(t * 30) + i, 7))
			p.Size = Vector3.new(if i <= 2 then 0.4 else 0.75, if i <= 2 then 0.35 else 0.6, reach)
			m.move(p, at * CFrame.new(side * wide * 0.2, size.Y * 0.16, long * 0.45 + reach / 2) * CFrame.Angles(0, math.pi, 0))
		end
		-- Tyre smoke where it slides, left behind on the road.
		for i, q in smoke do
			local life = 0.55
			local age = (t + i * life / #smoke) % life
			local born = t - age
			if born < 0.5 or born > r.time - 0.05 or since > 0.5 then
				q.img.ImageTransparency = 1
			else
				local k = age / life
				local slide = math.abs(across(born + 0.05) - across(born - 0.05)) / 0.1
				m.move(q.part, spot(born) * CFrame.new((if i % 2 == 0 then 1 else -1) * wide * 0.4, 1.4 + 3 * k, long * 0.36))
				q.img.ImageTransparency = 1 - math.clamp(slide / 24, 0, 1) * 0.55 * (1 - smooth(k)) * seg(age, 0, 0.06)
			end
		end
	end
end

return Lead
