--!strict
-- What moves in the first four rooms of the Temple of the Stone Serpent (shared/Serpent has the rules,
-- shared/SerpentRooms the pieces; client/Serpent builds a room, moves the player between them and
-- calls these): the breathing walls, the balance and its stones, the boulder, the cisterns.
--
-- A room here is { dress(api), step(dt, u, y, v, now), answer(action, arg, result), clear() }, with
--   api.model, api.frame   what it's built in, and the room's frame
--   api.uid                whose puzzle it is
--   api.ask(action, arg)   to server/Serpent
--   api.back(at, words)    behind a fade, back to { u, y, v } in the room
--   api.open(words)        its way out opens
--   api.busy()             being moved: nothing should catch them

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Serpent = require(Shared:WaitForChild("Serpent")) :: any
local Rooms = require(Shared:WaitForChild("SerpentRooms")) :: any
local SandKit = require(script.Parent.SandKit) :: any
local Ui = require(script.Parent.Ui) :: any

local Traps = {}

type Api = { model: Model, frame: CFrame, uid: number, ask: (string, string?) -> (), back: (any, string) -> (), open: (string?) -> (), busy: () -> boolean }

local function ease(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end
local function piece(list: { any }, frame: CFrame, parent: Instance): { any }
	return SandKit.parts(list, frame, parent)
end
-- A puff of dust.
local function dust(parent: Instance, at: Vector3, count: number, size: number)
	local a = SandKit.anchor(parent, "Dust", at.X, at.Y, at.Z)
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(Color3.fromHex("#b8a985"))
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
	e.Size = NumberSequence.new(size * 0.5, size)
	e.Lifetime = NumberRange.new(0.6, 1.1)
	e.Speed = NumberRange.new(3, 9)
	e.SpreadAngle = Vector2.new(80, 80)
	e.Drag = 2
	e.Rate = 0
	e.Parent = a
	e:Emit(count)
	task.delay(2, function()
		a:Destroy()
	end)
end
local function label(parent: Instance, adornee: BasePart, up: number, wide: number): TextLabel
	local gui = Instance.new("BillboardGui")
	gui.Name = "TempleLabel"
	gui.Size = UDim2.fromScale(wide, 2)
	gui.StudsOffsetWorldSpace = Vector3.new(0, up, 0)
	gui.LightInfluence = 0
	gui.MaxDistance = 90
	gui.Adornee = adornee
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.FontFace = Ui.HEAVY
	t.TextScaled = true
	t.TextColor3 = Color3.new(1, 1, 1)
	t.Text = ""
	local s = Instance.new("UIStroke")
	s.Thickness = 2.5
	s.Color = Color3.fromHex("#1c2a20")
	s.Parent = t
	t.Parent = gui
	gui.Parent = parent
	return t
end

-- ---- 1. The Breathing Walls ------------------------------------------------------------------------

do
	type Slab = { k: number, s: number, list: { any }, eyes: { BasePart }, base: CFrame, was: number, lit: boolean? }
	local slabs: { Slab } = {}
	local api: Api
	local check, asked = 0, 0
	local LIT, DIM = Color3.fromHex("#ffcf4a"), Color3.fromHex("#4a3c22")
	Traps.walls = {
		dress = function(a: Api)
			api = a
			check, asked = 0, 0
			local S = Rooms.SLAB
			for k, v in Rooms.SLABS do
				for _, s in { -1, 1 } do
					local base = a.frame * CFrame.new(s * S.half, 0, v) * CFrame.Angles(0, if s < 0 then 0 else math.pi, 0)
					local list = piece(Rooms.slab(), base, a.model)
					local eyes = {}
					for _, b in list do
						if b.part.Name == "SerpentEye" then
							table.insert(eyes, b.part)
						end
					end
					table.insert(slabs, { k = k, s = s, list = list, eyes = eyes, base = base, was = 0, lit = nil })
				end
			end
		end,
		step = function(_dt: number, u: number, y: number, v: number, now: number)
			local S = Rooms.SLAB
			for _, q in slabs do
				local l, r, eyes = Serpent.wallAt(api.uid, q.k, now)
				local out = if q.s < 0 then l else r
				if out ~= q.was then
					SandKit.shift(q.list, q.base * CFrame.new(S.travel * out, 0, 0))
					if out == 1 and math.abs(v - Rooms.SLABS[q.k]) < 34 then
						SandKit.play("step", 0.55, 0.5)
						local edge = q.base * Vector3.new(S.travel, 0.6, 0)
						dust(api.model, edge, 5, 3.5)
					end
					q.was = out
				end
				local lit = eyes == q.s
				if lit ~= q.lit then
					q.lit = lit
					for _, e in q.eyes do
						e.Color = if lit then LIT else DIM
						e.Material = if lit then Enum.Material.Neon else Enum.Material.Slate
					end
				end
				-- Caught by it: its face, and the serpent's snout ahead of the face.
				local dv = math.abs(v - Rooms.SLABS[q.k])
				if out > 0.04 and dv < S.deep / 2 + 0.7 and y < S.high and not api.busy() then
					local face = S.half - S.travel * out - (if dv < 3.4 then 6.6 else 0.8)
					if (q.s < 0 and u < -face) or (q.s > 0 and u > face) then
						api.back({ u = 0, y = 0, v = if check > 0 then Rooms.WALL_CHECK else Rooms.IN.walls.v }, "Knocked back! Stay by the serpent with dark eyes")
						return
					end
				end
			end
			if check == 0 and v > Rooms.WALL_CHECK - 4 then
				check = 1
				SandKit.toast("Checkpoint! ✓")
				SandKit.sfx("sparkle")
			end
			if v > Rooms.OUT.walls.v - 14 and now - asked > 1.5 then
				asked = now
				api.ask("done", "walls")
			end
		end,
		answer = function(action: string, _arg: string, result: string)
			if action == "done" and result == "open" then
				asked = math.huge
				api.open()
			end
		end,
		clear = function()
			table.clear(slabs)
		end,
	}
end

-- ---- 2. The Golden Idol ----------------------------------------------------------------------------

do
	local api: Api
	local beam: { any } = {}
	local pans: { [number]: { any } } = {}
	local stones: { [number]: { list: { any }, at: CFrame, from: CFrame, to: CFrame, t: number } } = {}
	local prompts: { [number]: ProximityPrompt } = {}
	local idol: { any } = {}
	local altar: ProximityPrompt? = nil
	local sides: { [number]: number } = {} -- the pan each stone's in: -1, 1
	local tilt, want = 0, 0
	local carrying: number? = nil
	local solved = false
	local darts: { { list: { any }, from: CFrame, t: number } } = {}
	local STONES = Serpent.STONES

	local function pivot(): CFrame
		local P = Rooms.PIVOT
		return api.frame * CFrame.new(P.u, P.y, P.v)
	end
	local function tip(s: number): CFrame
		return CFrame.new((pivot() * CFrame.Angles(0, 0, tilt) * CFrame.new(s * Rooms.ARM, 0, 0)).Position)
	end
	local function stand(k: number): CFrame
		local q = Rooms.STANDS[k]
		return api.frame * CFrame.new(q.u, q.y, q.v)
	end
	-- Where a stone in a pan sits: three to a layer.
	local function inPan(k: number): CFrame
		local s = sides[k]
		local n = 0
		for j = 1, k - 1 do
			if sides[j] == s then
				n += 1
			end
		end
		local a = n * 2.1
		return tip(s) * CFrame.new(math.sin(a) * 1.4, -5.7 + 1.7 * (n // 3), math.cos(a) * 1.4)
	end
	local function prompted()
		for k, p in prompts do
			p.Enabled = not solved and sides[k] == nil and carrying ~= k
			p.ActionText = if carrying then "Take this one instead" else "Pick up"
		end
		if altar then
			altar.Enabled = not solved and carrying ~= nil
		end
	end
	local function glide(k: number, to: CFrame)
		local q = stones[k]
		q.from, q.to, q.t = q.at, to, 0
	end
	local function shuffled()
		local card = script.Parent:FindFirstChild("Popups")
		card = card and card:FindFirstChild("SerpentScale")
		if card then
			(require(card :: any) :: any).reset()
		end
	end
	local function putDown()
		local k = carrying
		if k then
			carrying = nil
			glide(k, stand(k))
		end
		prompted()
	end
	-- The weighing card's choice: every stone's pan (nil: on its stand).
	local function load(choice: { [number]: number })
		putDown()
		want = 0
		sides = table.clone(choice)
		for k = 1, STONES do
			if not sides[k] then
				glide(k, stand(k))
			else
				glide(k, inPan(k))
			end
		end
		prompted()
	end
	Traps.idol = {
		dress = function(a: Api)
			api = a
			solved, carrying, tilt, want = false, nil, 0, 0
			sides = {}
			beam = piece(Rooms.beam(), pivot(), a.model)
			for _, s in { -1, 1 } do
				pans[s] = piece(Rooms.pan(), tip(s), a.model)
			end
			for k = 1, STONES do
				local at = stand(k)
				stones[k] = { list = piece(Rooms.stone(k), at, a.model), at = at, from = at, to = at, t = 1 }
				local spot = SandKit.anchor(a.model, "StoneSpot", at.X, at.Y + 1.4, at.Z)
				local p = SandKit.prompt(spot, "Pick up", `Stone {k}`, 8)
				p.Triggered:Connect(function()
					putDown()
					carrying = k
					SandKit.sfx("step")
					prompted()
				end)
				prompts[k] = p
			end
			local A = Rooms.ALTAR
			local top = a.frame * CFrame.new(A.u, A.y, A.v)
			idol = piece(Rooms.idol(), top, a.model)
			local spot = SandKit.anchor(a.model, "AltarSpot", top.X, top.Y + 2, top.Z - 3)
			local p = SandKit.prompt(spot, "Swap your stone for it", "The Golden Idol", 11)
			altar = p
			p.Triggered:Connect(function()
				if carrying and not solved then
					a.ask("swap", tostring(carrying))
				end
			end)
			local S = Rooms.SCALE
			local mid = a.frame * CFrame.new(S.u, 5, S.v - 3)
			local scale = SandKit.prompt(SandKit.anchor(a.model, "ScaleSpot", mid.X, mid.Y, mid.Z), "Weigh the stones", "The Balance", 11)
			scale.Triggered:Connect(function()
				if solved then
					return
				end
				local card = script.Parent:FindFirstChild("Popups")
				card = card and card:FindFirstChild("SerpentScale")
				if card then
					(require(card :: any) :: any).open(ReplicatedStorage:WaitForChild("Cartopia"):FindFirstChild("Serpent"), load)
				end
			end)
			prompted()
		end,
		step = function(dt: number, _u: number, _y: number, _v: number, now: number)
			-- (The beam leans, then settles with a little swing.)
			local before = tilt
			tilt += (want + math.sin(now * 2.1) * 0.012 - tilt) * math.min(1, dt * 3)
			if math.abs(tilt - before) > 1e-5 then
				SandKit.shift(beam, pivot() * CFrame.Angles(0, 0, tilt))
				for _, s in { -1, 1 } do
					SandKit.shift(pans[s], tip(s))
				end
			end
			local character = SandKit.body()
			for k, q in stones do
				local to = q.to
				if carrying == k and character then
					local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
					if root then
						to = root.CFrame * CFrame.new(0, -0.6, -2.3)
						q.t = math.max(q.t, 0.7)
						q.from = q.at
					end
				elseif sides[k] then
					to = inPan(k)
				end
				if q.t < 1 or carrying == k or sides[k] then
					q.t = math.min(1, q.t + dt * 1.8)
					local e = ease(q.t)
					local at = q.from:Lerp(to, e) + Vector3.new(0, if carrying == k then 0 else math.sin(e * math.pi) * 3, 0)
					if q.t >= 1 then
						at = to
					end
					if at ~= q.at then
						q.at = at
						SandKit.shift(q.list, at)
					end
				end
			end
			for i = #darts, 1, -1 do
				local d = darts[i]
				d.t += dt
				if d.t > 0.7 then
					for _, b in d.list do
						b.part:Destroy()
					end
					table.remove(darts, i)
				else
					SandKit.shift(d.list, d.from * CFrame.new(0, 0, d.t * 100))
				end
			end
		end,
		answer = function(action: string, _arg: string, result: string)
			if action == "weigh" then
				local lean = tonumber(string.split(result, ",")[1])
				if lean then
					-- (lean -1: the left pan sinks, so the beam turns up on the right.)
					want = -lean * 0.24
					SandKit.sfx("step")
				end
			elseif action == "swap" and result == "open" then
				solved = true
				shuffled()
				local k = carrying
				carrying = nil
				local A = Rooms.ALTAR
				if k then
					glide(k, api.frame * CFrame.new(A.u, A.y + 0.1, A.v))
				end
				-- The idol's lifted off, turning, and gone up the light.
				task.spawn(function()
					local top = api.frame * CFrame.new(A.u, A.y, A.v)
					local model = api.model
					local t = 0
					while t < 2.4 and model.Parent do
						t += task.wait()
						SandKit.shift(idol, top * CFrame.new(0, 26 * ease(t / 2.4), 0) * CFrame.Angles(0, t * 4, 0))
					end
					for _, b in idol do
						b.part:Destroy()
					end
					idol = {}
				end)
				prompted()
				SandKit.sfx("sparkle")
				api.open("The plate never moved. The idol is yours, and the way is open 🗿")
			elseif action == "swap" and result == "darts" then
				SandKit.play("boost", 1.4, 0.35)
				for s = -1, 1, 2 do
					for j = 0, 9 do
						local from = api.frame * CFrame.new(s * 34, 6.4 + (j % 3) * 1.1, 17 + j * 6.6) * CFrame.Angles(0, -s * math.pi / 2, 0)
						local list = piece({
							{ n = "Dart", s = "Cylinder", u = 0, y = 0, v = 0, w = 3, h = 0.22, d = 0.22, ry = math.pi / 2, c = "#6b4f33", m = "Wood", lod = "near" },
							{ n = "DartTuft", s = "Block", u = 0, y = 0, v = -1.4, w = 0.7, h = 0.7, d = 0.8, c = "#ff8f5a", m = "Fabric", lod = "near" },
						}, from, api.model)
						table.insert(darts, { list = list, from = from, t = -0.05 * (j % 4) })
					end
				end
				local lost = carrying
				shuffled()
				api.back(Rooms.IN.idol, "Too light! Darts, and the stones have all been switched")
				task.delay(0.5, function()
					if lost and stones[lost] then
						putDown()
					end
					load({})
				end)
			end
		end,
		clear = function()
			table.clear(beam)
			table.clear(pans)
			table.clear(stones)
			table.clear(prompts)
			table.clear(darts)
			altar = nil
			idol = {}
		end,
	}
end

-- ---- 3. The Boulder Run ----------------------------------------------------------------------------

do
	local api: Api
	local ball: { any } = {}
	local forks: { any } = {}
	local side: { [number]: number } = {} -- which branch they took, fork by fork
	local rolling: string = "still" -- still, falling, rolling, done
	local at, spin, fallen = 16, 0, 0
	local asked, thud = 0, 0
	local R = Rooms.BOULDER / 2
	local START = 16

	local function show(v: number, up: number)
		local k = Rooms.forkOf(v)
		local s = if k then side[k] or 1 else 1
		local u, u2 = Rooms.runU(v, s), Rooms.runU(v + 1, s)
		SandKit.shift(ball, api.frame * CFrame.new(u, Rooms.runY(v) + R + up, v) * CFrame.Angles(0, math.atan2(u2 - u, 1), 0) * CFrame.Angles(spin, 0, 0))
	end
	local function reset()
		rolling, at, spin, fallen = "still", START, 0, 0
		table.clear(side)
		show(START, Rooms.RUN.high + 2)
	end
	Traps.boulder = {
		-- (A long room: client/Serpent draws only what's near.)
		long = true,
		dress = function(a: Api)
			api = a
			asked = 0
			forks = Serpent.forks(a.uid, 0)
			local M = Rooms.MURAL
			piece(Rooms.mural(forks), a.frame * CFrame.new(M.u, M.y, M.v) * CFrame.Angles(0, M.yaw, 0), a.model)
			for k, f in forks do
				for _, s in { -1, 1 } do
					local q = Rooms.signAt(k, s)
					piece(Rooms.sign(if s == f.safe then f.sign else f.wrong), a.frame * CFrame.new(q.u, q.y, q.v), a.model)
				end
				local v = Rooms.forkAt(k) + Rooms.PLUG
				piece(Rooms.plug(), a.frame * CFrame.new(-f.safe * 22, Rooms.runY(v), v), a.model)
			end
			ball = piece(Rooms.boulder(), a.frame, a.model)
			reset()
		end,
		step = function(dt: number, u: number, _y: number, v: number, now: number)
			local k = Rooms.forkOf(v)
			if k and math.abs(u) > 5 then
				side[k] = if u < 0 then -1 else 1
			end
			if rolling == "still" then
				if v > 44 and not api.busy() then
					rolling = "falling"
					SandKit.sfx("rescue.rumble")
					SandKit.toast("Something's coming. RUN! ⛰️")
				end
			elseif rolling == "falling" then
				fallen += dt
				local t = math.min(1, fallen / 0.75)
				show(START, (Rooms.RUN.high + 2) * (1 - t * t))
				if t >= 1 then
					rolling = "rolling"
					SandKit.play("step", 0.4, 0.8)
					dust(api.model, (api.frame * CFrame.new(0, 0.5, START)).Position, 16, 8)
				end
			elseif rolling == "rolling" then
				-- As fast as it must be to stay close, never quite as fast as someone who keeps running.
				local gap = v - at
				local speed = if gap > 46 then 34 elseif gap > 26 then 21 else 14.2
				local kb = Rooms.forkOf(at)
				local sb = if kb then side[kb] or 1 else 1
				local bend = Rooms.runU(at + 1, sb) - Rooms.runU(at, sb)
				at += speed * dt / math.sqrt(1 + bend * bend)
				spin += speed * dt / R
				show(at, 0)
				thud += dt * speed
				if thud > 30 then
					thud = 0
					SandKit.play("step", 0.45, math.clamp(0.7 - gap / 90, 0.1, 0.6))
				end
				if v > Rooms.OUT.boulder.v - 22 then
					rolling = "done"
					dust(api.model, (api.frame * CFrame.new(0, Rooms.runY(at) + 2, at + 6)).Position, 14, 8)
				elseif gap < R + 1.4 and not api.busy() then
					local which = Rooms.forkOf(at)
					local dead = which and side[which] and side[which] ~= forks[which].safe
					api.back({ u = 0, y = 0, v = 20 }, if dead then "A dead end! Learn the signs on the mural first" else "Flattened! Keep running and don't look back")
					task.delay(0.6, reset)
					rolling = "wait"
				end
			end
			if v > Rooms.OUT.boulder.v - 14 and now - asked > 1.5 then
				asked = now
				api.ask("done", "boulder")
			end
		end,
		answer = function(action: string, _arg: string, result: string)
			if action == "done" and result == "open" then
				asked = math.huge
				api.open("Not a scratch on you. On you go 🐍")
			end
		end,
		clear = function()
			table.clear(ball)
		end,
	}
end

-- ---- 4. The Three Cisterns -------------------------------------------------------------------------

do
	type Tank = { which: number, water: BasePart, shown: number, prompt: ProximityPrompt, tag: TextLabel, u: number, v: number }
	local api: Api
	local tanks: { Tank } = {}
	local levels = Serpent.full()
	local picked: number? = nil
	local gems: { BasePart } = {}
	local raft: { any } = {}
	local flood: BasePart? = nil
	local rise: number? = nil
	local stream: { list: { BasePart }, t: number } = { list = {}, t = 1 }
	local WATER = Color3.fromHex(Rooms.WATER)
	local LIT, OFF = Color3.fromHex("#6fe0a2"), Color3.fromHex("#33413a")
	local T = Rooms.TANK
	local RAFT_V = 18
	local TIME = 9 -- seconds the flood takes to the top

	local function water(name: string, shape: Enum.PartType, parent: Instance): BasePart
		local p = Instance.new("Part")
		p.Name = name
		p.Shape = shape
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.CastShadow = false
		p.Color = WATER
		p.Material = Enum.Material.Glass
		p.Transparency = 0.25
		p.TopSurface = Enum.SurfaceType.Smooth
		p.Parent = parent
		return p
	end
	local function fill(q: Tank, level: number)
		q.shown = level
		local h = math.max(0.05, level * T.step)
		q.water.Transparency = if level < 0.02 then 1 else 0.25
		q.water.Size = Vector3.new(h, T.dia - 1.9, T.dia - 1.9)
		q.water.CFrame = api.frame * CFrame.new(q.u, T.floor + h / 2, q.v) * CFrame.Angles(0, 0, math.pi / 2)
	end
	local function words()
		for _, q in tanks do
			q.tag.Text = `{levels[q.which]} / {Serpent.TANKS[q.which]}`
			q.tag.TextColor3 = if levels[q.which] == 4 then Color3.fromHex("#8ff0b8") else Color3.new(1, 1, 1)
			q.prompt.Enabled = rise == nil
			q.prompt.ActionText = if picked == nil then "Pour from this one" elseif picked == q.which then "Never mind" else "Pour into this one"
		end
	end
	local function used(n: number)
		for i, g in gems do
			local on = i > n
			g.Color = if on then LIT else OFF
			g.Material = if on then Enum.Material.Neon else Enum.Material.Slate
		end
	end
	local function parse(text: string): { number }
		local out = {}
		for _, n in string.split(text, "/") do
			table.insert(out, tonumber(n) or 0)
		end
		return out
	end
	local function lift()
		-- Onto the raft, and up with the water.
		SandKit.move({ x = (api.frame * CFrame.new(0, 1.6, RAFT_V)).X, y = (api.frame * CFrame.new(0, 1.6, RAFT_V)).Y, z = (api.frame * CFrame.new(0, 1.6, RAFT_V)).Z, yaw = math.pi }, {
			colour = "#0d2a28",
			words = "Four and four! The room's flooding, hold on to the raft 🌊",
			after = function()
				rise = 0
				SandKit.sfx("rescue.rumble")
			end,
		})
	end
	Traps.cisterns = {
		dress = function(a: Api)
			api = a
			levels, picked, rise = Serpent.full(), nil, nil
			table.clear(tanks)
			for k, which in Serpent.places(a.uid) do
				local u, v = Rooms.tankAt(k)
				local size = Serpent.TANKS[which]
				piece(Rooms.tank(size), a.frame * CFrame.new(u, 0, v), a.model)
				local spot = a.frame * CFrame.new(u, 4, v - 9)
				local anchor = SandKit.anchor(a.model, "TankSpot", spot.X, spot.Y, spot.Z)
				local p = SandKit.prompt(anchor, "Pour from this one", "Cistern", 9)
				local top = a.frame * CFrame.new(u, T.floor + size * T.step + 2.4, v)
				local q: Tank = { which = which, water = water("CisternWater", Enum.PartType.Cylinder, a.model), shown = 0, prompt = p, tag = label(a.model, SandKit.anchor(a.model, "TankTop", top.X, top.Y, top.Z), 1.6, 8), u = u, v = v }
				table.insert(tanks, q)
				fill(q, levels[which])
				p.Triggered:Connect(function()
					if picked == nil then
						if levels[which] == 0 then
							SandKit.toast("That one's empty")
							return
						end
						picked = which
						SandKit.sfx("click")
					elseif picked == which then
						picked = nil
					else
						a.ask("pour", `{picked}>{which}`)
						picked = nil
					end
					words()
				end)
			end
			-- Twelve jade studs under the carving, one going out with every pour.
			table.clear(gems)
			for i = 1, Serpent.POURS do
				local g = Instance.new("Part")
				g.Name = "PourGem"
				g.Shape = Enum.PartType.Ball
				g.Size = Vector3.one * 1.3
				g.Anchored = true
				g.CanCollide = false
				g.CastShadow = false
				g.CFrame = a.frame * CFrame.new((i - (Serpent.POURS + 1) / 2) * 1.9, 19.4, Rooms.SHAFT.len - 1.4)
				g.Parent = a.model
				gems[i] = g
			end
			used(0)
			raft = piece(Rooms.raft(), a.frame * CFrame.new(0, 1.5, RAFT_V), a.model)
			local f = water("Flood", Enum.PartType.Block, a.model)
			f.Transparency = 1
			flood = f
			for i = 1, 9 do
				stream.list[i] = water("Stream", Enum.PartType.Cylinder, a.model)
				stream.list[i].Transparency = 1
			end
			stream.t = 1
			words()
			a.ask("look")
		end,
		step = function(dt: number, _u: number, _y: number, _v: number, now: number)
			for _, q in tanks do
				local want = levels[q.which]
				if q.shown ~= want then
					local d = want - q.shown
					fill(q, if math.abs(d) < 0.03 then want else q.shown + math.sign(d) * math.min(math.abs(d), dt * 3.2))
				end
			end
			if stream.t < 1 then
				stream.t += dt / 1.2
				for _, p in stream.list do
					p.Transparency = if stream.t >= 1 then 1 else 0.3 + 0.7 * math.max(0, stream.t * 4 - 3)
				end
			end
			local r, f = rise, flood
			if r and f and r >= 0 and r < 1 then
				local before = r
				r = math.min(1, r + dt / TIME)
				rise = r
				local L = Rooms.SHAFT
				local function top(t: number): number
					return 1.5 + (L.ledge - 1.5) * ease(t)
				end
				local function along(t: number): number
					-- (Over the cisterns only once it's higher than they are.)
					return RAFT_V + (L.ledgeV - 5.8 - RAFT_V) * ease((t - 0.55) / 0.45)
				end
				local h = top(r)
				f.Transparency = 0.35
				f.CanCollide = true
				f.Size = Vector3.new(L.half * 2 - 1.5, h - 0.9, L.len - 1)
				f.CFrame = api.frame * CFrame.new(0, (h - 0.9) / 2, L.len / 2)
				SandKit.shift(raft, api.frame * CFrame.new(0, h + math.sin(now * 2) * 0.12 * (1 - r), along(r)))
				local _, root = SandKit.body()
				if root then
					root.CFrame += Vector3.new(0, h - top(before), along(r) - along(before))
				end
				if r >= 1 then
					api.open("Up and out. Mind the wet steps 💧")
				end
			end
		end,
		answer = function(action: string, arg: string, result: string)
			if action == "look" then
				local parts = string.split(result, ",")
				levels = parse(parts[3] or "8/0/0")
				if Serpent.level(levels) then
					-- (Solved before: back to the start, for another go.)
					api.ask("drain")
					return
				end
				used(tonumber(parts[4]) or 0)
			elseif action == "drain" then
				levels = parse(result)
				used(0)
			elseif action == "pour" then
				if result == "no" then
					SandKit.toast("It won't take any more")
					SandKit.sfx("error")
					return
				end
				local parts = string.split(result, ",")
				levels = parse(parts[1])
				used(tonumber(parts[2]) or 0)
				SandKit.play("sweep", 0.8, 0.4)
				-- The water arcs from one to the other.
				local from, to = tonumber(string.sub(arg, 1, 1)), tonumber(string.sub(arg, 3, 3))
				local a, b: Tank? = nil, nil
				for _, q in tanks do
					if q.which == from then
						a = q
					elseif q.which == to then
						b = q
					end
				end
				if a and b then
					local ya, yb = T.floor + Serpent.TANKS[a.which] * T.step + 1.4, T.floor + Serpent.TANKS[b.which] * T.step + 1
					local au, av, bu, bv = a.u, a.v, b.u, b.v
					local n = #stream.list
					local function on(t: number): Vector3
						return (api.frame * CFrame.new(au + (bu - au) * t, ya + (yb - ya) * t + math.sin(t * math.pi) * 5, av + (bv - av) * t)).Position
					end
					for i, p in stream.list do
						local p0, p1 = on((i - 1) / n), on(i / n)
						p.Size = Vector3.new((p1 - p0).Magnitude + 0.3, 1.5, 1.5)
						p.CFrame = CFrame.lookAt((p0 + p1) / 2, p1) * CFrame.Angles(0, math.pi / 2, 0)
					end
					stream.t = 0
				end
				if parts[3] == "open" then
					rise = -1
					words()
					task.delay(1.4, function()
						if api.model.Parent then
							lift()
						end
					end)
				elseif parts[3] == "out" then
					SandKit.toast("Out of pours! It all drains back. Try again")
					SandKit.sfx("error")
					used(0)
				end
			end
			words()
		end,
		clear = function()
			table.clear(tanks)
			table.clear(gems)
			table.clear(stream.list)
			raft, flood, rise = {}, nil, nil
		end,
	}
end

return Traps
