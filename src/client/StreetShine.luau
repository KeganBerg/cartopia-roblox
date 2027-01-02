--!strict
-- The two things that move in a city's light at night (Kegan, 2027-01-02; shared/StreetLight has the sums).
--   - Traffic lights colour the street: red, amber or green falls on the road and the cars in front of
--     each lamp, and on a wet road it runs towards you in a long streak, changing as the light does.
--   - Street lamps slide over your car: each one you pass throws its shine on the bonnet, over the roof and
--     off the back. It's a small real light riding round the car on the side its lamp is, so the paint
--     and glass shine as they do anywhere; it's too short to reach the road.
-- Nothing by day, in races or indoors. Phones get the lights' colour on the road without real lights, and one
-- shine; Saver graphics no shine.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local StreetLight = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("StreetLight"))
local Detail = require(script.Parent.Detail) :: any
local Reflections = require(script.Parent.Reflections)
local StreetGlow = require(script.Parent.StreetGlow)

local StreetShine = {}

-- pools, streaks: on the road; lights: real ones; sweeps: lamps shining on your car at once.
StreetShine.BUDGET = {
	high = { pools = 8, streaks = 6, lights = 3, sweeps = 2 },
	phone = { pools = 3, streaks = 2, lights = 0, sweeps = 1 },
	low = { pools = 3, streaks = 2, lights = 0, sweeps = 0 },
}
StreetShine.SIGNAL = { reach = 300, pool = 0.24, wide = 30, out = 17, streak = 1, thick = 4.4, range = 52, angle = 120, brightness = 0.55 }
-- The shine: how far round the car it rides (to the side, up, to the front), its reach and strength.
StreetShine.SWEEP = { side = 5.5, up = 6, front = 8.5, range = 14, brightness = 1.25 }

-- ---------- Traffic lights ----------
type Face = { part: BasePart, out: Vector3, aim: Vector3, road: number, color: Color3, want: boolean, level: number, d: number, pool: any, streak: any }
local faces: { [BasePart]: Face } = {}
local idle: { any } = {}
local function put(f: any)
	if f then
		StreetGlow.show(f, 0)
		table.insert(idle, f)
	end
end

-- The cities' traffic light lamps near enough to be lit (client/CityLife makes them).
function StreetShine.lamps(): { Instance }
	local folder = workspace:FindFirstChild("CityLights")
	return if folder then folder:GetChildren() else {}
end

local function pickFaces(eye: Vector3, most: number, on: boolean)
	for _, f in faces do
		f.want = false
	end
	if not on then
		return
	end
	local near: { { p: BasePart, d: number } } = {}
	for _, c in StreetShine.lamps() do
		if c.Name == "SignalLit" then
			local p = c :: BasePart
			local to = eye - p.Position
			local d = to.Magnitude
			local out, road = p:GetAttribute("Out"), p:GetAttribute("Road")
			if d < StreetShine.SIGNAL.reach and out and road and StreetLight.facing(out :: Vector3, to) > 0 then
				table.insert(near, { p = p, d = d })
			end
		end
	end
	table.sort(near, function(a, b)
		return a.d < b.d
	end)
	for i = 1, math.min(#near, most) do
		local p = near[i].p
		local f = faces[p]
		if not f then
			local out, mid = p:GetAttribute("Out") :: Vector3, p:GetAttribute("Mid") :: Vector3
			-- (Its light lands on the road, not the sidewalk its pole stands on.)
			f = { part = p, out = out, aim = out * StreetShine.SIGNAL.out + mid * 0.7, road = p:GetAttribute("Road") :: any, color = p.Color, want = true, level = 0, d = near[i].d, pool = nil, streak = nil }
			faces[p] = f
		end
		f.want = true
	end
end

local lights: { { part: Part, light: SpotLight } } = {}
local function signals(eye: Vector3, budget: any, night: number, wet: number, dt: number)
	local S = StreetShine.SIGNAL
	local list: { Face } = {}
	local k, quick = 1 - math.exp(-dt / 0.4), 1 - math.exp(-dt / 0.07)
	for p, f in faces do
		-- (A light knocked over shines on nothing till it's back.)
		local up = p.Parent ~= nil and p.Position.Y - f.road > 9
		f.level += ((if f.want and up then 1 else 0) - f.level) * (if up then k else quick)
		if not p.Parent or (not f.want and f.level < 0.02) then
			put(f.pool)
			put(f.streak)
			faces[p] = nil
			continue
		end
		f.color = f.color:Lerp(p.Color, quick)
		f.d = (p.Position - eye).Magnitude
		table.insert(list, f)
	end
	table.sort(list, function(a, b)
		return a.d < b.d
	end)
	for i, f in list do
		local at = f.part.Position
		local to = Vector3.new(eye.X - at.X, 0, eye.Z - at.Z)
		local flat = to.Magnitude
		local seen = StreetLight.facing(f.out, to) * f.level * night * math.clamp((S.reach - f.d) / (S.reach * 0.4), 0, 1)
		f.pool = f.pool or table.remove(idle) or StreetGlow.flat("SignalPool")
		StreetGlow.lay(f.pool, Vector3.new(at.X, f.road + 0.2, at.Z) + f.aim, eye, S.wide, S.wide, f.color)
		StreetGlow.show(f.pool, S.pool * seen * math.clamp((flat - 24) / 30, 0, 1))
		if wet > 0.02 and i <= budget.streaks then
			f.streak = f.streak or table.remove(idle) or StreetGlow.flat("SignalStreak")
			-- From just past the point under the lamp towards the eye, as Reflections' streaks run; the last one
			-- picked has faded out by the distance of the next one waiting.
			local long = math.min(44 + flat * 0.4, flat * 0.9)
			local dir = if flat > 0.1 then to.Unit else f.out
			local nextOne = list[budget.streaks + 1]
			local cut = if nextOne then nextOne.d else S.reach
			StreetGlow.lay(f.streak, Vector3.new(at.X, f.road + 0.18, at.Z) + dir * long * 0.35, eye, long, S.thick, f.color)
			StreetGlow.show(f.streak, S.streak * wet * seen * math.clamp((cut - f.d) / (cut * 0.3), 0, 1) * math.clamp((flat - 10) / 24, 0, 1))
		elseif f.streak then
			StreetGlow.show(f.streak, 0)
		end
	end
	for i = 1, math.max(#lights, budget.lights) do
		local f = if i <= budget.lights then list[i] else nil
		local l = lights[i]
		if not l then
			if not f then
				continue
			end
			local part, light = StreetGlow.bare("SignalLight"), Instance.new("SpotLight")
			light.Face, light.Angle, light.Range, light.Shadows = Enum.NormalId.Front, S.angle, S.range, false
			light.Parent = part
			part.Parent = workspace -- (not beside its lamp: that folder goes when the city does)
			l = { part = part, light = light }
			lights[i] = l
		end
		local bright = 0
		if f then
			local at = f.part.Position + f.out * 0.4
			l.part.CFrame = CFrame.lookAt(at, at + f.aim - Vector3.new(0, 11, 0))
			l.light.Color = f.color
			local nextOne = list[budget.lights + 1]
			local cut = math.min(if nextOne then nextOne.d else 220, 220)
			bright = S.brightness * night * f.level * StreetLight.facing(f.out, eye - f.part.Position) * math.clamp((cut - f.d) / (cut * 0.3), 0, 1)
		end
		l.light.Brightness = bright
	end
end

-- ---------- Lamps over your car ----------
local glints: { { part: Part, light: PointLight } } = {}
local over: { BasePart } = {}
local sized: Model?, half = nil, Vector3.zero

-- Where round the car (its middle, sides, top and nose, half sizes `h`) a lamp's shine sits.
function StreetShine.place(car: CFrame, lamp: Vector3): Vector3
	local W = StreetShine.SWEEP
	local dir = car:PointToObjectSpace(lamp)
	dir = if dir.Magnitude > 0.1 then dir.Unit else Vector3.yAxis
	return car * Vector3.new(dir.X * W.side, math.max(dir.Y, 0.45) * W.up, dir.Z * W.front)
end

local function sweeps(budget: any, night: number)
	local W = StreetShine.SWEEP
	local char = Players.LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local car = char and char:FindFirstChild("Car") :: Model?
	local driving = root and car and night > 0.02 and Players.LocalPlayer:GetAttribute("Driving")
	local near: { { p: BasePart, k: number } } = {}
	local roof = CFrame.identity
	if driving and budget.sweeps > 0 then
		if sized ~= car then
			sized, half = car, (car :: Model):GetExtentsSize() / 2
		end
		local r = root :: BasePart
		roof = r.CFrame * CFrame.new(0, half.Y * 0.6, 0)
		for _, p in over do
			if p.Parent then
				local away = r.CFrame:PointToObjectSpace(p.Position)
				local s = StreetLight.sweep(away.Z, away.X)
				if s > 0 then
					table.insert(near, { p = p, k = s })
				end
			end
		end
		table.sort(near, function(a, b)
			return a.k > b.k
		end)
	end
	for i = 1, math.max(#glints, budget.sweeps) do
		local g = glints[i]
		local n = if i <= budget.sweeps then near[i] else nil
		if not g then
			if not n then
				continue
			end
			local part, light = StreetGlow.bare("LampShine"), Instance.new("PointLight")
			light.Range, light.Shadows = W.range, false
			light.Parent = part
			part.Parent = workspace
			g = { part = part, light = light }
			glints[i] = g
		end
		if n then
			g.part.CFrame = CFrame.new(StreetShine.place(roof, n.p.Position))
			g.light.Color = n.p.Color
			-- (Less whatever the next lamp waiting for a light has: two trade places without a jump.)
			local waiting = near[budget.sweeps + 1]
			g.light.Brightness = W.brightness * night * math.max(n.k - (if waiting then waiting.k else 0), 0)
		else
			g.light.Brightness = 0
		end
	end
end

-- ---------- Each step ----------
local looked = math.huge
function StreetShine.step(dt: number)
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local B = StreetShine.BUDGET
	local budget = if Detail.low() and not Detail.phone() then B.low elseif Detail.phone() then B.phone else B.high
	local night, wet = StreetGlow.now()
	local eye = cam.CFrame.Position
	looked += dt
	if looked >= 0.2 then
		looked = 0
		pickFaces(eye, budget.pools, night > 0.02)
		local char = Players.LocalPlayer.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		-- (Far enough ahead for the fastest car till the next look.)
		over = if root and night > 0.02 and Players.LocalPlayer:GetAttribute("Driving") then Reflections.street(root.Position, StreetLight.SWEEP * 2 + 60) else {}
	end
	signals(eye, budget, night, wet, dt)
	sweeps(budget, night)
end

-- What's on now, for the emulator's check and Studio.
function StreetShine.state(): any
	local out = { pools = 0, streaks = 0, lights = 0, sweeps = 0, shine = 0 }
	for _, f in faces do
		out.pools += if f.pool and f.pool.alpha > 0 then 1 else 0
		out.streaks += if f.streak and f.streak.alpha > 0 then 1 else 0
	end
	for _, l in lights do
		out.lights += if l.light.Brightness > 0.01 then 1 else 0
	end
	for _, g in glints do
		out.sweeps += if g.light.Brightness > 0.01 then 1 else 0
		out.shine += g.light.Brightness
	end
	return out
end

function StreetShine.start()
	RunService:BindToRenderStep("StreetShine", Enum.RenderPriority.Camera.Value + 5, function(dt: number)
		local ok, err = pcall(StreetShine.step, math.min(dt, 0.25))
		if not ok then
			warn(`StreetShine: {err}`)
			RunService:UnbindFromRenderStep("StreetShine")
			for _, l in lights do
				l.part:Destroy()
			end
			for _, g in glints do
				g.part:Destroy()
			end
		end
	end)
end

return StreetShine
