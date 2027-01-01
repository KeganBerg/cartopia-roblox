--!strict
-- What moves in the Ember Forge's three rooms (shared/Forge has the rules, shared/ForgeRooms the pieces):
-- the Cooling Hall's valves and the rock they set, the furnaces' levers, gates and bellows, and the pot that's
-- poured. client/Forge builds a room and hands it over:
--
--   dress(api)              as it's built: api = { model, frame, uid, ask(action, arg), back(at, words),
--                           open(words), busy() }
--   step(dt, u, y, v, now)  every frame they're in it, with where they are in its frame
--   answer(action, arg, r)  what server/Forge says
--   clear()                 as it goes

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Forge = require(Shared:WaitForChild("Forge")) :: any
local Rooms = require(Shared:WaitForChild("ForgeRooms")) :: any
local Eruption = require(Shared:WaitForChild("Eruption")) :: any
local SandKit = require(script.Parent.SandKit) :: any
local Icons = require(script.Parent.Icons) :: any
local Ui = require(script.Parent.Ui) :: any

local Works = {}

type Api = { model: Model, frame: CFrame, uid: number, ask: (string, string?) -> (), back: (any, string) -> (), open: (string?) -> (), busy: () -> boolean }

local player = Players.LocalPlayer

local function ease(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

type Puff = { from: string, to: string, light: number, size: number, count: number?, rate: number?, speed: number?, life: number?, up: number?, texture: string? }
-- Steam, smoke or sparks from a spot: `count` at once, or `rate` a second (the emitter back, off at first).
local function puff(parent: Instance, at: Vector3, o: Puff): ParticleEmitter
	local a = SandKit.anchor(parent, "ForgePuff", at.X, at.Y, at.Z)
	local e = Instance.new("ParticleEmitter")
	e.Texture = `rbxasset://textures/particles/{o.texture or "smoke"}_main.dds`
	e.Color = ColorSequence.new(Color3.fromHex(o.from), Color3.fromHex(o.to))
	e.LightEmission = o.light
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(0.15, 0.45), NumberSequenceKeypoint.new(1, 1) })
	e.Size = NumberSequence.new(o.size * 0.4, o.size)
	local life = o.life or 1.4
	e.Lifetime = NumberRange.new(life * 0.7, life)
	e.Rate = o.rate or 0
	e.Enabled = false
	local s = o.speed or 6
	e.Speed = NumberRange.new(s * 0.5, s)
	e.SpreadAngle = Vector2.new(50, 50)
	e.Acceleration = Vector3.new(0, o.up or 5, 0)
	e.Drag = 1.6
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-50, 50)
	e.Parent = a
	if o.count then
		e:Emit(o.count)
		task.delay(life + 0.3, function()
			a:Destroy()
		end)
	end
	return e
end
local STEAM: Puff = { from = "#f2f6f8", to = "#cfd6da", light = 0.35, size = 8, life = 1.7, up = 8 }
local SPARKS: Puff = { from = "#ffd27a", to = "#ff5a1a", light = 1, size = 0.7, life = 0.9, speed = 20, up = -22, texture = "sparkles" }
local function burst(parent: Instance, at: Vector3, base: Puff, count: number)
	local o = table.clone(base)
	o.count = count
	puff(parent, at, o)
end

-- ---- 1. The Cooling Hall -----------------------------------------------------------------------------------

do
	local COLD, WARM = Color3.fromHex("#241c1a"), Color3.fromHex(Rooms.LAVA)
	type Crust = { list: { any }, u: number, v: number, wet: number, solid: boolean, shown: number, glow: number }
	type Valve = { wheel: { any }, at: CFrame, pads: { Crust }, spin: number, jets: { ParticleEmitter }, prompt: ProximityPrompt, wet: number }
	local api: Api
	local channels: { any } = {}
	local crusts: { { Crust } } = {} -- by channel
	local valves: { Valve } = {}
	local clock, asked = 0, 0

	Works.cooling = {
		dress = function(a: Api)
			api = a
			clock, asked = 0, 0
			channels = Forge.channels(a.uid)
			for n, c in channels do
				SandKit.parts(Rooms.pipes(c), a.frame, a.model)
				local here: { [string]: Crust } = {}
				crusts[n] = {}
				for k, pads in c.valves do
					local vu, vv = Rooms.valveAt(c, k)
					local hue = Rooms.VALVES[if #c.valves == 1 then 2 else k]
					SandKit.parts(Rooms.valveStand(hue), a.frame * CFrame.new(vu, 0, vv), a.model)
					local at = a.frame * CFrame.new(vu, 3.9, vv - 1)
					local q: Valve = { wheel = SandKit.parts(Rooms.valveWheel(hue), at, a.model), at = at, pads = {}, spin = 1, jets = {}, prompt = nil :: any, wet = -100 }
					for i, p in pads do
						local key = `{p.row}.{p.lane}`
						local pu, pv = Forge.pad(c, p)
						local had = here[key]
						if not had then
							local list = SandKit.parts(Rooms.crust(i + k * 7 + n * 31), a.frame * CFrame.new(pu, -5, pv), a.model)
							for _, b in list do
								b.part.CanCollide = false
								b.part.Transparency = 1
							end
							had = { list = list, u = pu, v = pv, wet = -100, solid = false, shown = -1, glow = -1 }
							here[key] = had
							table.insert(crusts[n], had)
						end
						table.insert(q.pads, had)
						local w = a.frame * Vector3.new(pu, 15.6, pv)
						local e = puff(a.model, w, { from = "#bfe6f5", to = "#e8f6fb", light = 0.4, size = 1.6, rate = 46, speed = 26, life = 0.75, up = -40 })
						e.EmissionDirection = Enum.NormalId.Bottom
						e.SpreadAngle = Vector2.new(9, 9)
						e.Drag = 0
						q.jets[i] = e
					end
					local spot = a.frame * CFrame.new(vu, 3.9, vv - 1.6)
					q.prompt = SandKit.prompt(SandKit.anchor(a.model, "ValveSpot", spot.X, spot.Y, spot.Z), "Turn on the water", "Valve", 7)
					q.prompt.Triggered:Connect(function()
						if a.busy() or clock - q.wet < 2 then
							return
						end
						q.wet, q.spin = clock, 0
						SandKit.play("sweep", 1.4, 0.3)
						for _, p in q.pads do
							p.wet = clock
							burst(a.model, a.frame * Vector3.new(p.u, 0.4, p.v), STEAM, 7)
						end
					end)
					table.insert(valves, q)
				end
			end
		end,
		step = function(dt: number, u: number, y: number, v: number, now: number)
			clock += dt
			for _, q in valves do
				if q.spin < 1 then
					q.spin = math.min(1, q.spin + dt / 0.8)
					SandKit.shift(q.wheel, q.at * CFrame.Angles(0, 0, -ease(q.spin) * math.pi * 1.5))
				end
				local on = clock - q.wet < 1.3
				if on ~= q.jets[1].Enabled then
					for _, e in q.jets do
						e.Enabled = on
					end
				end
				q.prompt.Enabled = clock - q.wet > 2
			end
			for _, list in crusts do
				for _, c in list do
					local set, glow = Forge.set(clock - c.wet)
					if set ~= c.shown then
						-- (Rising out of the lava as it sets; sinking back all at once as it melts through.)
						c.shown = set
						SandKit.shift(c.list, api.frame * CFrame.new(c.u, if set <= 0 then -5 else -2.2 * (1 - ease(set)), c.v))
						for _, b in c.list do
							b.part.Transparency = if set <= 0 then 1 else b.t
						end
					end
					local solid = set > 0.35
					if solid ~= c.solid then
						c.solid = solid
						for _, b in c.list do
							b.part.CanCollide = solid and b.solid
						end
					end
					if set > 0 then
						-- (Its cracks glow again as it warms, faster and faster.)
						local g = if set < 1 then 1 - set * 0.8 else glow * (0.65 + 0.35 * math.sin(clock * (6 + glow * 16)))
						g = math.floor(math.max(g, 0.12) * 12) / 12
						if g ~= c.glow then
							c.glow = g
							for _, b in c.list do
								if b.tag == "crack" then
									b.part.Color = COLD:Lerp(WARM, g)
								end
							end
						end
					end
				end
			end
			if y < 1.1 and not api.busy() then
				for _, c in channels do
					if v > c.v - 1 and v < c.v + c.rows * Forge.PAD.d + 1 then
						burst(api.model, api.frame * Vector3.new(u, 0, v), SPARKS, 14)
						api.back({ u = 0, y = 0, v = c.v - 8 }, "Hot! Cross while the rock is black")
						break
					end
				end
			end
			if v > Forge.HALL - 14 and now - asked > 1.5 then
				asked = now
				api.ask("done", "cooling")
			end
		end,
		answer = function(action: string, _arg: string, result: string)
			if action == "done" and result == "open" then
				asked = math.huge
				api.open("You're across! The way is open 🌋")
			end
		end,
		clear = function()
			table.clear(channels)
			table.clear(crusts)
			table.clear(valves)
		end,
	}
end

-- ---- 2. The Furnaces ---------------------------------------------------------------------------------------

do
	local FU = Rooms.FURNACE
	type Moving = { list: { any }, k: number, to: number, put: (number) -> () }
	local api: Api
	local works: any = nil
	local pulled: { [number]: string } = {} -- (kept while they're about: a trip up to the needle doesn't undo it)
	local moving: { Moving } = {}
	local flows: { { part: BasePart, light: Light?, on: () -> boolean, clear: number, k: number } } = {}
	local open: { boolean }, hot: { boolean } = {}, {}
	local mouths: { [number]: { any } } = {}
	local bulbs: { BasePart } = {}
	local pumps: { { prompt: ProximityPrompt, t: number, list: { any }, at: CFrame, jet: Vector3 } } = {}
	local levers: { ProximityPrompt } = {}
	local typed, lit, done, sent = "", false, false, false
	local side = 1

	local function work()
		open = Forge.gates(works, pulled[api.uid])
		hot = Forge.runs(open)
	end
	local function lamps()
		for k, b in bulbs do
			local on = k <= #typed
			b.Color = Color3.fromHex(if on then "#ffb040" else "#3a1c12")
			b.Material = if on then Enum.Material.Neon else Enum.Material.Glass
		end
	end
	local function fit()
		for _, p in levers do
			p.Enabled = not lit
		end
		for _, q in pumps do
			q.prompt.Enabled = lit and not done
		end
	end
	Works.furnaces = {
		dress = function(a: Api)
			api = a
			works = Forge.works(a.uid)
			pulled[a.uid] = pulled[a.uid] or string.rep("0", Forge.LEVERS)
			typed, lit, done, sent = "", false, false, false
			side = if works.drain == 1 then -1 else 1
			work()
			local function mover(list: { any }, k: number, put: (number) -> ()): Moving
				local m: Moving = { list = list, k = k, to = k, put = put }
				put(k)
				table.insert(moving, m)
				return m
			end
			-- The gates.
			local gates: { [number]: Moving } = {}
			for g = 1, Forge.GATES do
				if g ~= works.jam then
					local u, y, v = Rooms.gateAt(g)
					local list = SandKit.parts(Rooms.gate(a.uid, g), a.frame * CFrame.new(u, y, v), a.model)
					local up = if g <= Forge.COLS then 4.4 else 4.6
					gates[g] = mover(list, if open[g] then 1 else 0, function(k: number)
						SandKit.shift(list, a.frame * CFrame.new(u, y + up * ease(k), v))
					end)
				end
			end
			-- The lava, each stretch by what it takes to run.
			for _, b in SandKit.parts(Rooms.works(a.uid), a.frame, a.model) do
				local kind, c = string.match(b.tag or "", "^(%a+)%.?(%d*)")
				local n = tonumber(c) or 0
				local on: () -> boolean
				if kind == "top" then
					on = function()
						return true
					end
				elseif kind == "own" then
					on = function()
						return open[n]
					end
				elseif kind == "low" or kind == "left" then
					on = function()
						return hot[n]
					end
				elseif kind == "right" then
					on = function()
						return hot[n + 1]
					end
				elseif kind == "gap" then
					on = function()
						return open[Forge.COLS + n] and hot[n]
					end
				else
					on = function()
						return hot[works.drain]
					end
				end
				table.insert(flows, { part = b.part, light = b.part:FindFirstChildWhichIsA("Light"), on = on, clear = b.t, k = -1 })
			end
			for c, u in FU.cols do
				if c ~= works.drain then
					local at = a.frame * CFrame.new(u, 3.6, FU.back - 12.7)
					mouths[c] = SandKit.parts(Rooms.furnaceMouth(), at, a.model)
					for _, b in mouths[c] do
						table.insert(flows, { part = b.part, light = nil, on = function()
							return hot[c]
						end, clear = b.t, k = -1 })
					end
					local l = SandKit.glow(mouths[c][1].part, "#ff8a3a", 26, 2)
					table.insert(flows, { part = SandKit.anchor(a.model, "MouthLight", at.X, at.Y, at.Z), light = l, on = function()
						return hot[c]
					end, clear = 1, k = -1 })
				end
			end
			-- The levers.
			for k = 1, Forge.LEVERS do
				local u = Rooms.leverAt(k)
				local at = a.frame * CFrame.new(u, 2.4, Rooms.LEVER_V)
				SandKit.parts(Rooms.leverStand(k), a.frame * CFrame.new(u, 0, Rooms.LEVER_V), a.model)
				local list = SandKit.parts(Rooms.leverArm(), at, a.model)
				local arm = mover(list, if string.sub(pulled[a.uid], k, k) == "1" then 1 else 0, function(t: number)
					SandKit.shift(list, at * CFrame.Angles(-0.55 + ease(t) * 1.1, 0, 0))
				end)
				local spot = at * CFrame.new(0, 1.6, -1)
				local p = SandKit.prompt(SandKit.anchor(a.model, "LeverSpot", spot.X, spot.Y, spot.Z), "Pull", `Lever {k}`, 6)
				levers[k] = p
				p.Triggered:Connect(function()
					if lit or a.busy() then
						return
					end
					local s = pulled[a.uid]
					local on = string.sub(s, k, k) ~= "1"
					pulled[a.uid] = string.sub(s, 1, k - 1) .. (if on then "1" else "0") .. string.sub(s, k + 1)
					arm.to = if on then 1 else 0
					work()
					for g, m in gates do
						m.to = if open[g] then 1 else 0
					end
					SandKit.play("step", 0.6, 0.45)
					task.delay(0.25, SandKit.play, "sweep", 0.55, 0.3)
					sent = false
				end)
			end
			-- The bellows, and a lamp for each pump of the beat.
			for k = 1, Eruption.BEATS do
				local u, y, v = Rooms.beatAt(side, k)
				for _, b in SandKit.parts(Rooms.beatLamp(), a.frame * CFrame.new(u, y, v) * CFrame.Angles(0, if side > 0 then math.pi else 0, 0), a.model) do
					if b.tag == "bulb" then
						bulbs[k] = b.part
					end
				end
			end
			for n = 1, 3 do
				local u, v = Rooms.bellowsAt(side, n)
				local turn = a.frame * CFrame.new(u, 0, v) * CFrame.Angles(0, side * math.pi / 2, 0)
				local size = Rooms.bellowsSize(n)
				SandKit.parts(Rooms.bellows(n), turn, a.model)
				local at = turn * CFrame.new(0, 3 * size, 0)
				local handle = turn * CFrame.new(0, 4.4 * size, -9.6 * size)
				local prompt = SandKit.prompt(SandKit.anchor(a.model, "BellowsSpot", handle.X, handle.Y, handle.Z), "Pump", ({ "Small Bellows", "Middle Bellows", "Big Bellows" })[n], 7)
				local q = { prompt = prompt, t = 1, list = SandKit.parts(Rooms.bellowsTop(n), at, a.model), at = at, jet = (turn * CFrame.new(0, 3, 5)).Position }
				pumps[n] = q
				prompt.Triggered:Connect(function()
					if done or not lit or q.t < 0.7 or a.busy() then
						return
					end
					q.t = 0
					SandKit.play("sweep", 1.25 - n * 0.25, 0.3 + n * 0.06)
					burst(a.model, q.jet, SPARKS, 5 + n * 4)
					local want = Forge.beat(a.uid, Eruption.week(workspace:GetServerTimeNow()))
					local now = typed .. tostring(n)
					if string.sub(want, 1, #now) == now then
						typed = now
						SandKit.play("step", 1 + #typed * 0.12, 0.35)
						if typed == want then
							done = true
							fit()
							a.ask("pump", typed)
						end
					else
						typed = ""
						SandKit.sfx("error")
						SandKit.toast("The fire died down. Pump the beat that the needle draws at the Observatory")
					end
					lamps()
				end)
			end
			lamps()
			fit()
		end,
		step = function(dt: number, u: number, y: number, v: number, _now: number)
			for _, m in moving do
				if m.k ~= m.to then
					m.k = if m.k < m.to then math.min(m.to, m.k + dt / 0.6) else math.max(m.to, m.k - dt / 0.6)
					m.put(m.k)
				end
			end
			for _, f in flows do
				local to = if f.on() then 1 else 0
				if f.k ~= to then
					f.k = if f.k < 0 then to elseif f.k < to then math.min(to, f.k + dt / 0.7) else math.max(to, f.k - dt / 0.5)
					f.part.Transparency = 1 + (f.clear - 1) * f.k
					if f.light then
						f.light.Enabled = f.k > 0.5
					end
				end
			end
			for n, q in pumps do
				if q.t < 1 then
					q.t = math.min(1, q.t + dt / 0.75)
					-- (Down fast, up slowly.)
					local d = if q.t < 0.3 then ease(q.t / 0.3) else 1 - ease((q.t - 0.3) / 0.7)
					SandKit.shift(q.list, q.at * CFrame.Angles(-d * (0.16 + n * 0.02), 0, 0))
				end
			end
			if not lit and not sent and Forge.lit(works, pulled[api.uid]) then
				sent = true
				api.ask("gates", pulled[api.uid])
			end
			local G = FU.gutter
			if hot[works.drain] and y < 2.7 and v > G.v0 and v < G.v1 and u * side > G.inner and not api.busy() then
				burst(api.model, api.frame * Vector3.new(u, 0, v), SPARKS, 14)
				api.back({ u = side * 31, y = 0, v = G.v0 - 7 }, "Lava is running over the walk. Shut it off with the levers")
			end
		end,
		answer = function(action: string, _arg: string, result: string)
			if action == "gates" and result == "lit" then
				lit = true
				fit()
				SandKit.sfx("rescue.rumble")
				SandKit.sfx("sparkle")
				SandKit.toast("All three are lit! Now pump the bellows to the mountain's beat")
			elseif action == "pump" then
				if result == "open" then
					SandKit.sfx("rescue.rumble")
					for c in mouths do
						burst(api.model, api.frame * Vector3.new(FU.cols[c], 4, FU.back - 14), SPARKS, 30)
					end
					api.open("The furnaces are roaring. The way is open 🌋")
				else
					done, typed = false, ""
					lamps()
					fit()
					SandKit.sfx("error")
				end
			end
		end,
		clear = function()
			for _, t in { moving, flows, mouths, bulbs, pumps, levers } :: { any } do
				table.clear(t)
			end
		end,
	}
end

-- ---- 3. The Pour ---------------------------------------------------------------------------------------------

do
	local PO = Rooms.POUR
	local TIP = 1.12 -- how far over the pot goes, in radians
	local SEGMENTS = 9
	local api: Api
	local pot: { any }, metal: { any }, wheel: { any } = {}, {}, {}
	local stream: { Part } = {}
	local splash: ParticleEmitter? = nil
	local smoke: ParticleEmitter? = nil
	local pour: any = nil -- shared/Forge's, while they've got the wheel
	local ending = 0 -- (a moment to look at it before the view goes back)
	local full = false
	local holding = false
	local prompt: ProximityPrompt? = nil
	local ui: any = nil
	local controls: any = nil
	local shownTilt = 0

	local function getControls(): any
		if not controls then
			pcall(function()
				local m = player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule", 5)
				controls = m and (require(m :: ModuleScript) :: any):GetControls()
			end)
		end
		return controls
	end

	-- The pot tipped `tilt` of the way, its stream `flow` strong, the mould `fill` full.
	local function draw(tilt: number, flow: number, fill: number)
		local a = api
		local at = a.frame * CFrame.new(PO.pot.u, PO.pot.y, PO.pot.v) * CFrame.Angles(0, 0, -tilt * TIP)
		SandKit.shift(pot, at)
		SandKit.shift(wheel, a.frame * CFrame.new(PO.wheel.u, 4.4, PO.wheel.v) * CFrame.Angles(0, 0, -tilt * math.pi * 2))
		SandKit.shift(metal, a.frame * CFrame.new(PO.mould.u, -1.1 + fill * Rooms.MOULD_DEEP, PO.mould.v))
		local lip = a.frame:PointToObjectSpace(at * Vector3.new(Rooms.POT_LIP.u, Rooms.POT_LIP.y, 0))
		-- (Too little falls short of the mould's middle, too much over its far side.)
		local low, high = Forge.band(a.uid, fill)
		local ground = 1.2 + fill * Rooms.MOULD_DEEP
		local far = PO.mould.u + math.clamp((flow - (low + high) / 2) * 11, -3.6, 9)
		local over = flow > high
		local wide = 0.5 + flow * 2.1
		local last = lip
		for k, p in stream do
			if flow <= 0.01 then
				p.Transparency = 1
				continue
			end
			local t = k / SEGMENTS
			local here = Vector3.new(lip.X + (far - lip.X) * t, lip.Y - (lip.Y - ground) * t * t, lip.Z)
			local mid = (last + here) / 2
			p.Transparency = 0
			p.Size = Vector3.new(wide * (1 - t * 0.3), wide * (1 - t * 0.45), (here - last).Magnitude + 0.5)
			p.CFrame = CFrame.lookAt(a.frame * mid, a.frame * here)
			last = here
		end
		if splash and splash.Parent then
			(splash.Parent :: BasePart).CFrame = a.frame * CFrame.new(far, ground + 0.4, PO.pot.v)
			splash.Enabled = flow > 0.02
			splash.Rate = if over then 70 else 16
		end
		if smoke then
			smoke.Enabled = flow > 0.02
		end
	end

	local function letGo()
		pour = nil
		holding = false
		local c = getControls()
		if c then
			pcall(c.Enable, c)
		end
		local cam = workspace.CurrentCamera
		cam.CameraType = Enum.CameraType.Custom
		local _, _, humanoid = SandKit.body()
		if humanoid then
			cam.CameraSubject = humanoid
		end
		if ui then
			ui.frame:Destroy()
			ui = nil
		end
		player:SetAttribute("ForgePouring", nil)
		if prompt then
			prompt.Enabled = not full
		end
	end
	local function press(on: boolean)
		holding = on
		if ui then
			ui.label.Text = if on then "LET GO TO EASE" else "HOLD TO POUR"
		end
	end

	-- The panel: the flow with its band to keep in, how full the mould is, one big button.
	local function panel()
		local root = SandKit.hud()
		if not root then
			return
		end
		local frame = Ui.new("Frame", { Name = "PourPanel", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -18), Size = UDim2.fromOffset(560, 196), BackgroundTransparency = 1, ZIndex = 5, Parent = root })
		local words = Ui.text({ Name = "Words", Text = "Keep it in the green", TextSize = 32, Stroke = 3, StrokeColor = Ui.LINE, Size = UDim2.new(1, 0, 0, 38), Parent = frame })
		local bar = Ui.new("Frame", { Name = "Flow", Position = UDim2.fromOffset(30, 44), Size = UDim2.new(1, -60, 0, 34), BackgroundColor3 = Color3.fromHex("#2a1a16"), ClipsDescendants = true, Parent = frame }, { Ui.round(), Ui.stroke(3, Ui.WHITE) })
		local band = Ui.new("Frame", { Name = "Band", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0.36, 0, 1, -6), BackgroundColor3 = Color3.fromHex("#6ee05a"), Parent = bar }, { Ui.corner(10) })
		local mark = Ui.new("Frame", { Name = "Mark", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.new(0, 12, 1, -4), BackgroundColor3 = Color3.fromHex("#ff7a1c"), Parent = bar }, { Ui.corner(6), Ui.stroke(2.5, Ui.WHITE) })
		local fill = Ui.new("Frame", { Name = "Mould", Position = UDim2.fromOffset(30, 88), Size = UDim2.new(1, -60, 0, 14), BackgroundColor3 = Color3.fromHex("#2a1a16"), Parent = frame }, { Ui.round(), Ui.stroke(2, Ui.WHITE) })
		local full_ = Ui.new("Frame", { Name = "Fill", Size = UDim2.fromScale(0.02, 1), BackgroundColor3 = Ui.WHITE, Parent = fill }, { Ui.round(), Ui.gradient("#ffd84a", "#ff7a1c") })
		local shadow, face = Ui.button({ Name = "Action", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 0), Size = UDim2.fromOffset(300, 78) }, "green", nil, { radius = 22, stroke = 3, drop = 5, strokeColor = Color3.fromHex("#1d6b22") })
		shadow.Parent = frame
		local label = Ui.text({ Name = "Label", Text = "HOLD TO POUR", TextSize = 30, Stroke = 3, StrokeColor = Color3.fromHex("#0f2a12"), Size = UDim2.fromScale(1, 1), Parent = face })
		local exitS, exitF = Ui.button({ Name = "Leave", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0.5, 168, 1, -9), Size = UDim2.fromOffset(60, 60) }, "red", function()
			letGo()
		end, { radius = 30, stroke = 3, drop = 4, strokeColor = Color3.fromHex("#8a1020") })
		exitS.Parent = frame
		Icons.draw("close", exitF, 26, Ui.WHITE, nil, UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
		face.InputBegan:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
				press(true)
			end
		end)
		face.InputEnded:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
				press(false)
			end
		end)
		ui = { frame = frame, words = words, band = band, mark = mark, fill = full_, label = label, said = "" }
	end
	local function say(text: string, hex: string)
		if ui and ui.said ~= text then
			ui.said = text
			ui.words.Text = text
			ui.words.TextColor3 = Color3.fromHex(hex)
		end
	end
	Works._panel = panel -- (tools/emulate/lavacards draws it)
	local KEYS = { Space = true, E = true, ButtonR2 = true, ButtonA = true }
	UserInputService.InputBegan:Connect(function(input: InputObject)
		if pour and KEYS[input.KeyCode.Name] and not UserInputService:GetFocusedTextBox() then
			press(true)
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if pour and (KEYS[input.KeyCode.Name] or input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1) then
			press(false)
		end
	end)

	local function begin()
		pour, ending, shownTilt = Forge.pot(), 0, 0
		player:SetAttribute("ForgePouring", true)
		if prompt then
			prompt.Enabled = false
		end
		local c = getControls()
		if c then
			pcall(c.Disable, c)
		end
		if not ui then
			panel()
		end
		press(false)
		say("Keep it in the green", "#ffffff")
	end

	Works.pour = {
		dress = function(a: Api)
			api = a
			pour, full, holding, ending, shownTilt = nil, false, false, 0, 0
			pot = SandKit.parts(Rooms.pot(), a.frame, a.model)
			metal = {}
			for _, b in SandKit.parts(Rooms.mould(), a.frame * CFrame.new(PO.mould.u, -1.1, PO.mould.v), a.model) do
				if b.tag == "metal" then
					table.insert(metal, b)
				end
			end
			SandKit.parts(Rooms.tipStand(), a.frame * CFrame.new(PO.wheel.u, 0, PO.wheel.v), a.model)
			wheel = SandKit.parts(Rooms.tipWheel(), a.frame, a.model)
			for k = 1, SEGMENTS do
				local p = Instance.new("Part")
				p.Name = "PourStream"
				p.Anchored = true
				p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
				p.Color = Color3.fromHex(if k % 2 == 0 then Rooms.HOT else "#ffa030")
				p.Material = Enum.Material.Neon
				p.Transparency = 1
				p.Parent = a.model
				stream[k] = p
			end
			local at = a.frame * Vector3.new(PO.mould.u, 3, PO.pot.v)
			splash = puff(a.model, at, { from = "#ffd27a", to = "#ff5a1a", light = 1, size = 0.9, rate = 16, speed = 24, life = 0.8, up = -46, texture = "sparkles" })
			smoke = puff(a.model, at + Vector3.new(0, 1, 0), { from = "#6a5a52", to = "#3a302c", light = 0.1, size = 9, rate = 5, speed = 5, life = 2.4, up = 6 })
			local w = a.frame * CFrame.new(PO.wheel.u, 4, PO.wheel.v - 2)
			local p = SandKit.prompt(SandKit.anchor(a.model, "TipSpot", w.X, w.Y, w.Z), "Take the wheel", "Melting Pot", 9)
			p.Triggered:Connect(function()
				if not pour and not full and not a.busy() and SandKit.afoot() then
					p.Enabled = false
					a.ask("tip")
					task.delay(2, function()
						if prompt == p and not pour and not full then
							p.Enabled = true
						end
					end)
				end
			end)
			prompt = p
			draw(0, 0, 0)
		end,
		step = function(dt: number, _u: number, _y: number, v: number, _now: number)
			local q = pour
			if not q then
				return
			end
			local _, root, humanoid = SandKit.body()
			if not root or not humanoid or v > PO.wheel.v + 14 then
				letGo()
				return
			end
			-- (At the wheel, facing the pot; the view from beside it.)
			root.CFrame = api.frame * CFrame.new(PO.wheel.u, 0.6 + humanoid.HipHeight + root.Size.Y / 2, PO.wheel.v - 2.4) * CFrame.Angles(0, math.pi, 0)
			root.AssemblyLinearVelocity = Vector3.zero
			local cam = workspace.CurrentCamera
			cam.CameraType = Enum.CameraType.Scriptable
			local eye = api.frame * Vector3.new(36, 20, 47)
			local to = CFrame.lookAt(eye, api.frame * Vector3.new(1, 8, PO.pot.v))
			cam.CFrame = cam.CFrame:Lerp(to, 1 - math.exp(-dt * 6))
			local result: string? = nil
			if ending > 0 then
				-- The pot swings back up by itself.
				ending -= dt
				q.tilt = math.max(0, q.tilt - dt * 0.9)
				if ending <= 0 then
					if full then
						letGo()
					else
						draw(0, 0, 0)
						api.ask("tip")
						begin()
						return
					end
				end
			else
				result = Forge.step(api.uid, q, holding, math.min(dt, 0.1))
			end
			local flow = if ending > 0 and not full then 0 else Forge.flow(q)
			shownTilt = q.tilt
			draw(shownTilt, flow, q.fill)
			local low, high = Forge.band(api.uid, q.fill)
			if ui then
				ui.band.Position = UDim2.fromScale((low + high) / 2, 0.5)
				ui.band.Size = UDim2.new(high - low, 0, 1, -6)
				ui.mark.Position = UDim2.fromScale(math.clamp(flow, 0.02, 0.98), 0.5)
				ui.fill.Size = UDim2.fromScale(math.clamp(q.fill, 0.03, 1), 1)
				if ending <= 0 then
					if flow > high then
						say("Too much! Let go", "#ff8a80")
					elseif flow >= low then
						say("Hold it there", "#a6f59a")
					else
						say("Keep it in the green", "#ffffff")
					end
				end
			end
			if result == "spilt" then
				ending = 2.2
				press(false)
				say("Too much on the floor. Pour it again", "#ff8a80")
				SandKit.sfx("error")
			elseif result == "full" then
				full, ending = true, 1.8
				press(false)
				say("The mould is full!", "#ffd84a")
				SandKit.sfx("sparkle")
				api.ask("poured")
			end
		end,
		answer = function(action: string, _arg: string, result: string)
			if action == "tip" and result == "go" then
				if not pour and not full then
					begin()
				end
			elseif action == "poured" and result == "open" then
				task.delay(1.9, function()
					if api then
						api.open("The Caldera is cast! It's waiting through the door 🌋")
					end
				end)
			end
		end,
		clear = function()
			if pour then
				letGo()
			end
			table.clear(stream)
			prompt, splash, smoke = nil, nil, nil
		end,
	}
end

return Works
