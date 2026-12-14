--!strict
-- Tricks in the hub's stunt park (shared/StuntPark), for the player's own car (client/CarDrive):
--   - ramps with a Kick throw the car up, and it floats down slower than a normal fall;
--   - in the air the stick flips the car (up/down, W/S) and spins it (left/right, A/D); land near
--     upright or it's a wipeout and the run is lost;
--   - driving into the Loop fast enough carries the car round it;
--   - sliding round the Drift Ring (fast, steering hard) drifts, tail out, with tyre smoke.
-- Each trick lands in a chain (shared/StuntScore); when the chain runs out the run goes to the
-- server (server/Stunts) for the board. Points are score only.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local StuntPark = require(Shared:WaitForChild("StuntPark")) :: any
local StuntScore = require(Shared:WaitForChild("StuntScore")) :: any
local CarDrive = require(script.Parent:WaitForChild("CarDrive")) :: any
local Ui = require(script.Parent:WaitForChild("Ui")) :: any
local Sfx = require(script.Parent:WaitForChild("Sounds"):WaitForChild("Sfx")) :: any
local Juice = require(script.Parent:WaitForChild("Juice")) :: any

local StuntPark_ = {}

local player = Players.LocalPlayer

local FLOAT = StuntPark.FLOAT
local MAX_UP = StuntPark.MAX_UP
local FLIP_RATE = 6.2 -- radians a second with the stick held
local SPIN_RATE = 4.6
local TRICKS_AFTER = 0.2 -- seconds in the air before the stick flips and spins (not on bumps)
local TAU = 2 * math.pi
local PUSH = 0.3 -- how far the stick goes before it flips the car
local FINISH_RATE = 5 -- radians a second a let-go flip carries on round to the nearest landing
local LOOP_SPEED = 62 -- the least speed round the loop
local DRIFT_SPEED = 28
local DRIFT_STEER = 0.5
local DRIFT_TURN = 0.6 -- extra turn while drifting, radians a second at full lock
local DRIFT_SLIP = 0.5 -- how far the tail swings out, radians at full lock

-- armed: the up/down stick flips the car only once it has been let go in the air, so holding the
-- throttle over a ramp flies it straight instead of tumbling it into a wipeout. dir: the way the
-- last flip went (+1 back, -1 front, 0 none), so a let-go flip finishes the way it was going.
type Air = { t: number, spin: number, flip: number, launched: boolean, armed: boolean, dir: number }

local chain = StuntScore.new()
local air: Air? = nil
local settle = 0 -- the flip left to ease out after a landing
local lastKick = { at = -1, kick = 0, min = 0, max = math.huge }
-- The ground's slope under the car, as the body's tilt (radians: nose up, right side up), so it
-- sits on a ramp instead of poking its nose into it.
local tiltPitch, tiltRoll = 0, 0
local wantPitch, wantRoll = 0, 0
local riding: { t: number, speed: number }? = nil
local drift = { secs = 0, pts = 0, idle = 0, on = false }
local slip = 0
local loopHintAt = 0
local remote: RemoteEvent? = nil
local inPark = false

---------------------------------------------------------------------------------------------------
-- The HUD: the chain so far, tricks popping up, and a chip with the best run and how to play.

local gui: ScreenGui
local chip: TextLabel
local chipShownAt = 0
local chainLabel: TextLabel
local listLabel: TextLabel

local function label(parent: Instance, name: string, size: UDim2, pos: UDim2, textSize: number?, color: Color3?): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.Size = size
	l.Position = pos
	l.BackgroundTransparency = 1
	l.FontFace = Ui.DISPLAY
	l.TextColor3 = color or Color3.new(1, 1, 1)
	-- Empty until there's something to say: a new TextLabel reads "Label" (the stunt chain's two
	-- lines showed LABEL / LABEL on driving into the park, Kegan 2026-12-11).
	l.Text = ""
	if textSize then
		l.TextSize = textSize
	else
		l.TextScaled = true
	end
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = Color3.fromHex("#1c1f2e")
	stroke.Parent = l
	l.Parent = parent
	return l
end

local function makeHud()
	gui = Instance.new("ScreenGui")
	gui.Name = "StuntHud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 2
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")
	-- Under the HUD's top-centre block (Hud "Center", 10 to 130 px), and only for a few seconds
	-- after driving in (showChip), so it never sits over the HUD.
	chip = label(gui, "Chip", UDim2.new(0.6, 0, 0, 26), UDim2.new(0.5, 0, 0.19, 0), nil, Color3.fromHex("#ffe17a"))
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = 24
	c.Parent = chip
	chainLabel = label(gui, "Chain", UDim2.new(0.7, 0, 0, 46), UDim2.new(0.5, 0, 0.24, 0), nil, Color3.fromHex("#ffc531"))
	local c2 = Instance.new("UITextSizeConstraint")
	c2.MaxTextSize = 44
	c2.Parent = chainLabel
	listLabel = label(gui, "List", UDim2.new(0.7, 0, 0, 24), UDim2.new(0.5, 0, 0.24, 36), nil)
	local c3 = Instance.new("UITextSizeConstraint")
	c3.MaxTextSize = 22
	c3.Parent = listLabel
end

local function fmt(n: number): string
	local s = tostring(math.floor(n)):reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return if s:sub(1, 1) == "," then s:sub(2) else s
end

-- A word or two that pops up in the middle and floats away.
local function pop(text: string, color: Color3?, big: boolean?)
	if not gui then
		return
	end
	local l = label(gui, "Pop", UDim2.new(0.8, 0, 0, if big then 64 else 44), UDim2.new(0.5, 0, 0.36, 0), nil, color)
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = if big then 60 else 40
	c.Parent = l
	l.Text = Ui.translate(text)
	local scale = Instance.new("UIScale")
	scale.Scale = 0.4
	scale.Parent = l
	TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	local up = TweenService:Create(l, TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 0.5), { Position = UDim2.new(0.5, 0, 0.29, 0), TextTransparency = 1 })
	up:Play()
	local stroke = l:FindFirstChildOfClass("UIStroke")
	if stroke then
		TweenService:Create(stroke, TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 0.5), { Transparency = 1 }):Play()
	end
	up.Completed:Connect(function()
		l:Destroy()
	end)
end

local function showChain()
	if not gui then
		return
	end
	if chain.count == 0 then
		chainLabel.Text = ""
		listLabel.Text = ""
		return
	end
	local mult = StuntScore.mult(chain.count)
	chainLabel.Text = `{fmt(StuntScore.total(chain))}` .. (if mult > 1 then `  ×{mult}` else "")
	local names = {}
	for i = math.max(1, #chain.tricks - 3), #chain.tricks do
		table.insert(names, Ui.translate(chain.tricks[i].name))
	end
	listLabel.Text = table.concat(names, " + ")
end

local function showChip()
	if not gui then
		return
	end
	local best = player:GetAttribute("StuntBest")
	local head = Ui.translate("Stunt Park")
	local tip = Ui.translate("In the air: up/down flips, left/right spins")
	chip.Text = if type(best) == "number" and best > 0 then `🏁 {head}    {Ui.translate("Best")} {fmt(best)}    {tip}` else `🏁 {head}    {tip}`
	chip.Visible = true
	chipShownAt = os.clock()
	local shownAt = chipShownAt
	task.delay(7, function()
		if chipShownAt == shownAt and chip then
			chip.Visible = false
		end
	end)
end

---------------------------------------------------------------------------------------------------

local function parts(): (Humanoid?, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return humanoid, root
end

local function lift(root: BasePart, humanoid: Humanoid): number
	return root.Size.Y / 2 + humanoid.HipHeight
end

local function addTrick(trick: any, pitch: number?)
	StuntScore.add(chain, trick, os.clock())
	pop(`{trick.name} +{fmt(trick.points)}`, Color3.fromHex("#ffffff"))
	Sfx.arcade.ding(pitch or (1 + math.min(chain.count, 8) * 0.06))
	showChain()
end

local function bank()
	if chain.count == 0 then
		return
	end
	local total = StuntScore.total(chain)
	local count = chain.count
	chain = StuntScore.new()
	showChain()
	if total > 0 then
		pop(`{Ui.translate("Run")} {fmt(total)}!`, Color3.fromHex("#ffc531"), true)
		if remote then
			remote:FireServer("run", math.min(total, StuntScore.MAX_RUN), math.min(count, StuntScore.MAX_TRICKS))
		end
	end
end

local function wipeout()
	chain = StuntScore.new()
	showChain()
	pop("WIPEOUT!", Color3.fromHex("#ff5a4e"), true)
	Sfx.arcade.crash()
	CarDrive.setSpeed(CarDrive.speed() * 0.3)
end

-- Tyre smoke while drifting: one little emitter that follows the back of the car.
local smoke: Part? = nil
local function smokeAt(cf: CFrame?)
	if not smoke then
		local p = Instance.new("Part")
		p.Name = "DriftSmoke"
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Transparency = 1
		p.Size = Vector3.new(8, 1, 2)
		local e = Instance.new("ParticleEmitter")
		e.Texture = "rbxasset://textures/particles/smoke_main.dds"
		e.Color = ColorSequence.new(Color3.fromHex("#e9edf2"))
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.5), NumberSequenceKeypoint.new(1, 9) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime = NumberRange.new(0.7, 1.2)
		e.Speed = NumberRange.new(2, 5)
		e.SpreadAngle = Vector2.new(40, 40)
		e.Rate = 0
		e.LightInfluence = 0.6
		e.Parent = p
		p.Parent = workspace
		smoke = p
	end
	local p = smoke :: Part
	local e = p:FindFirstChildOfClass("ParticleEmitter")
	if cf then
		p.CFrame = cf
		if e then
			e.Rate = 45
		end
	elseif e then
		e.Rate = 0
	end
end

-- What's under the car (ramps carry a Kick).
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
local function under(root: BasePart, humanoid: Humanoid): RaycastResult?
	local character = player.Character
	local driven = workspace:FindFirstChild("DrivenCar")
	rayParams.FilterDescendantsInstances = if driven then { character :: any, driven } else { character :: any }
	return workspace:Raycast(root.Position, Vector3.new(0, -(lift(root, humanoid) + 3), 0), rayParams)
end

---------------------------------------------------------------------------------------------------
-- CarDrive's hooks.

local function ride(dt: number, root: BasePart, humanoid: Humanoid): boolean
	local L = StuntPark.LOOP
	local up = lift(root, humanoid)
	local r = riding
	if r then
		r.t += r.speed / L.r * dt
		if r.t >= 2 * math.pi then
			-- Out the far side, level, heading on at the same speed.
			local feet = StuntPark.loopAt(2 * math.pi)
			local fwd = Vector3.new(L.dirX, 0, L.dirZ)
			root.CFrame = CFrame.lookAt(feet + Vector3.new(0, up, 0), feet + Vector3.new(0, up, 0) + fwd)
			root.AssemblyLinearVelocity = fwd * r.speed
			humanoid.PlatformStand = false
			CarDrive.setSpeed(r.speed)
			riding = nil
			addTrick(StuntScore.loop(), 1.5)
			Sfx.stunt.perfect()
			return false
		end
		local feet, tangent, inward = StuntPark.loopAt(r.t)
		local at = feet + inward * up
		root.CFrame = CFrame.lookAt(at, at + tangent, inward)
		root.AssemblyLinearVelocity = tangent * r.speed
		root.AssemblyAngularVelocity = Vector3.zero
		chain.last = os.clock()
		return true
	end
	if air or humanoid.FloorMaterial == Enum.Material.Air then
		return false
	end
	-- Into the loop: wheels at its foot, nose the way in.
	local feet = root.Position - Vector3.new(0, up, 0)
	local into = Vector3.new(L.dirX, 0, L.dirZ)
	local back = (feet - Vector3.new(L.x, feet.Y, L.z)):Dot(-into)
	local sideways = math.abs((feet - Vector3.new(L.x, feet.Y, L.z)):Dot(Vector3.new(-L.dirZ, 0, L.dirX)))
	if back < -1 or back > 6 or sideways > 8 or root.CFrame.LookVector:Dot(into) < 0.8 then
		return false
	end
	local speed = CarDrive.speed()
	if speed < L.minSpeed then
		if speed > 8 and os.clock() - loopHintAt > 3 then
			loopHintAt = os.clock()
			pop("Faster for the loop!", Color3.fromHex("#9fd8ff"))
		end
		return false
	end
	Sfx.stunt.trick()
	riding = { t = 0, speed = math.max(speed, LOOP_SPEED) }
	tiltPitch, tiltRoll, wantPitch, wantRoll = 0, 0, 0, 0
	humanoid.PlatformStand = true
	Sfx.arcade.air()
	return ride(dt, root, humanoid)
end

local function inAir(dt: number, throttle: number, steer: number): number
	local humanoid, root = parts()
	if not (humanoid and root) then
		return 0
	end
	local a = air
	if not a then
		a = { t = 0, spin = 0, flip = 0, launched = false, armed = math.abs(throttle) < PUSH, dir = 0 }
		air = a
		-- Off a ramp: thrown up, harder the faster the car goes.
		if os.clock() - lastKick.at < 0.3 then
			-- Off the lip at the ramp's speed (shared/StuntPark.LAUNCH): fast enough to clear the
			-- gap even from a slow run-up, never so fast it overshoots the landing.
			local v = root.AssemblyLinearVelocity
			local flatV = Vector3.new(v.X, 0, v.Z)
			local speed = math.clamp(flatV.Magnitude, lastKick.min, lastKick.max)
			local way = if flatV.Magnitude > 1 then flatV.Unit else root.CFrame.LookVector * Vector3.new(1, 0, 1)
			local upward = math.min(StuntPark.LIFT + lastKick.kick * speed, MAX_UP)
			root.AssemblyLinearVelocity = way * speed + Vector3.new(0, math.max(v.Y, upward), 0)
			CarDrive.setSpeed(speed)
			a.launched = true
			lastKick.at = -1
			Sfx.arcade.air()
		end
	end
	a.t += dt
	if a.launched then
		root.AssemblyLinearVelocity += Vector3.new(0, workspace.Gravity * FLOAT * dt, 0)
	end
	if not a.armed and math.abs(throttle) < PUSH then
		a.armed = true
	end
	if a.t < TRICKS_AFTER then
		return 0
	end
	local push = if a.armed then throttle else 0
	if math.abs(push) >= PUSH then
		a.flip += -push * FLIP_RATE * dt
		a.dir = -math.sign(push)
	else
		-- Let go: past a quarter turn the flip carries on round to land on the wheels, short of
		-- it the car tips back level, smoothly either way.
		local d = StuntScore.restFlip(a.flip, a.dir) - a.flip
		a.flip += math.clamp(d, -FINISH_RATE * dt, FINISH_RATE * dt)
	end
	local turn = -steer * SPIN_RATE * dt
	a.spin += turn
	chain.last = os.clock()
	return turn
end

local function ground(dt: number, throttle: number, steer: number, speed: number): number
	local humanoid, root = parts()
	if not (humanoid and root) then
		return 0
	end
	-- Just landed.
	local a = air
	if a then
		air = nil
		if a.launched or a.t >= StuntScore.AIR_MIN then
			-- Rolling on along the way it flew: a car landing turned round rolls backwards (W brakes
			-- and drives it off), one landing sideways scrubs off its speed.
			local v = root.AssemblyLinearVelocity
			CarDrive.setSpeed(Vector3.new(v.X, 0, v.Z):Dot(root.CFrame.LookVector))
			local tricks = StuntScore.jump(a.t, a.spin, a.flip)
			if not tricks then
				-- The body rolls back onto its wheels instead of snapping upright.
				settle = a.flip - math.floor(a.flip / TAU + 0.5) * TAU
				wipeout()
			else
				local whole = StuntScore.flips(a.flip)
				settle = a.flip - math.sign(a.flip) * whole * 2 * math.pi
				Sfx.arcade.land()
				-- A spin or a flip swishes; a landing worth three tricks or more rings out.
				if math.abs(a.spin) > math.pi or whole > 0 then
					Sfx.stunt.trick()
				end
				if #tricks >= 3 or whole > 0 then
					task.delay(0.08, Sfx.stunt.perfect)
				end
				for _, t in tricks do
					addTrick(t)
				end
			end
		else
			settle = 0
		end
	end
	local hit = under(root, humanoid)
	local floor = hit and hit.Instance
	local kick = floor and floor:GetAttribute("Kick")
	if type(kick) == "number" and floor then
		lastKick.at = os.clock()
		lastKick.kick = kick
		local lo, hi = floor:GetAttribute("LaunchMin"), floor:GetAttribute("LaunchMax")
		lastKick.min = if type(lo) == "number" then lo else 0
		lastKick.max = if type(hi) == "number" then hi else math.huge
	end
	-- Sit the body on the slope (ramps and landings).
	if hit and hit.Normal.Y > 0.5 then
		local n = hit.Normal
		wantPitch = math.asin(math.clamp(-root.CFrame.LookVector:Dot(n), -1, 1))
		wantRoll = math.asin(math.clamp(-root.CFrame.RightVector:Dot(n), -1, 1))
	else
		wantPitch, wantRoll = 0, 0
	end
	-- Drifting round the ring.
	local D = StuntPark.DRIFT
	local off = Vector3.new(root.Position.X - D.x, 0, root.Position.Z - D.z).Magnitude
	-- A real drift (Space / DRIFT, client/CarDrive) scores too, and then the park adds no slide
	-- of its own.
	local real = CarDrive.drifting() and math.abs(CarDrive.slip()) > 0.15
	local inRing = off > D.inner and off < D.outer + 6 and speed > DRIFT_SPEED
	local drifting = inRing and (real or (math.abs(steer) > DRIFT_STEER and throttle > 0.1))
	local extra = 0
	if drifting then
		if not drift.on then
			Sfx.arcade.squeal()
		end
		drift.on = true
		drift.secs += dt
		drift.pts += StuntScore.driftPoints(dt, speed)
		drift.idle = 0
		chain.last = os.clock()
		extra = if real then 0 else -steer * DRIFT_TURN * dt
	else
		drift.on = false
		drift.idle += dt
		if drift.secs > 0 and drift.idle > 0.4 then
			local t = StuntScore.drift(drift.secs, drift.pts)
			if t then
				addTrick(t)
			end
			drift.secs, drift.pts = 0, 0
		end
	end
	local want = if drifting and not real then -steer * DRIFT_SLIP else 0
	slip += (want - slip) * (1 - math.exp(-8 * dt))
	return extra
end

local function pose(): CFrame?
	local a = air
	local flip = if a then a.flip else settle
	if math.abs(flip) < 1e-3 and math.abs(slip) < 1e-3 and math.abs(tiltPitch) < 1e-3 and math.abs(tiltRoll) < 1e-3 then
		return nil
	end
	return CFrame.Angles(flip + tiltPitch, 0, tiltRoll) * CFrame.Angles(0, slip, 0)
end

local hooks = { ride = ride, air = inAir, ground = ground, pose = pose }

---------------------------------------------------------------------------------------------------

local function step(dt: number)
	settle *= math.exp(-14 * dt)
	local ease = if air then 1 - math.exp(-2.5 * dt) else 1 - math.exp(-12 * dt)
	if air then
		wantPitch, wantRoll = 0, 0
	end
	tiltPitch += (wantPitch - tiltPitch) * ease
	tiltRoll += (wantRoll - tiltRoll) * ease
	local humanoid, root = parts()
	local driving = CarDrive.isActive() and player:GetAttribute("Driving") == true and humanoid ~= nil and root ~= nil
	local here = driving and root and StuntPark.inside(root.Position.X, root.Position.Z, 20)
	if riding and not driving then
		riding = nil
		if humanoid then
			humanoid.PlatformStand = false
			-- Got out (or lost the car) part way round: stand up on the ground at the loop's way
			-- out, not upside down in the air.
			if root and humanoid.Health > 0 then
				local L = StuntPark.LOOP
				local feet = StuntPark.loopAt(TAU) + Vector3.new(L.dirX, 0, L.dirZ) * 10
				local at = feet + Vector3.new(0, lift(root, humanoid), 0)
				root.CFrame = CFrame.lookAt(at, at + Vector3.new(L.dirX, 0, L.dirZ))
				root.AssemblyLinearVelocity = Vector3.zero
			end
		end
	end
	local now = here or riding ~= nil
	if now ~= inPark then
		inPark = now and true or false
		CarDrive.hooks = if inPark then hooks else nil
		if gui then
			gui.Enabled = inPark
		end
		if not inPark then
			-- Leaving the park banks the run so far; anything mid-air is dropped.
			air, settle, slip = nil, 0, 0
			tiltPitch, tiltRoll, wantPitch, wantRoll = 0, 0, 0, 0
			drift.secs, drift.pts, drift.on = 0, 0, false
			bank()
		else
			showChip()
		end
	end
	if inPark and root then
		if drift.on and not CarDrive.drifting() then
			local back = root.CFrame * CFrame.new(0, -lift(root, humanoid :: Humanoid) + 0.5, 9)
			smokeAt(back)
		else
			smokeAt(nil)
		end
		if StuntScore.done(chain, os.clock()) and not air and not riding and not drift.on then
			bank()
		end
	else
		smokeAt(nil)
	end
end

function StuntPark_.start()
	task.spawn(makeHud)
	RunService.Heartbeat:Connect(step)
	player:GetAttributeChangedSignal("StuntBest"):Connect(function()
		if inPark then
			showChip()
		end
	end)
	task.spawn(function()
		local remotes = ReplicatedStorage:WaitForChild("Cartopia")
		local r = remotes:WaitForChild("Stunt", 60) :: RemoteEvent?
		if not r then
			return
		end
		remote = r
		r.OnClientEvent:Connect(function(op: any, _best: any, beat: any, place: any)
			if op == "best" and beat == true then
				local text = Ui.translate("New best!")
				pop(if type(place) == "number" then `{text} #{place}` else text, Color3.fromHex("#7dff8a"), true)
				Sfx.win()
				Juice.confetti(nil, { count = 30 })
			end
		end)
	end)
end

return StuntPark_
