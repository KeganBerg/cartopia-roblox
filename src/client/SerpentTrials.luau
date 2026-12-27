--!strict
-- What moves in the last three rooms of the Temple of the Stone Serpent: the watchers and the blocks to
-- hide behind, the halls that slide, the heart's turning stones and its water. The same shape as
-- client/SerpentTraps (which says what a room is given); client/Serpent calls both.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Serpent = require(Shared:WaitForChild("Serpent")) :: any
local Rooms = require(Shared:WaitForChild("SerpentRooms")) :: any
local SandKit = require(script.Parent.SandKit) :: any

local Trials = {}

type Api = { model: Model, frame: CFrame, uid: number, ask: (string, string?) -> (), back: (any, string) -> (), open: (string?) -> (), busy: () -> boolean }

local function ease(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end
local function named(list: { any }, name: string): { BasePart }
	local out = {}
	for _, b in list do
		if b.part.Name == name then
			table.insert(out, b.part)
		end
	end
	return out
end
local function plain(parent: Instance, name: string, class: string, colour: Color3): BasePart
	local p = Instance.new(class :: any) :: BasePart
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Color = colour
	p.Material = Enum.Material.Neon
	p.Parent = parent
	return p
end

-- ---- 5. The Watchers -------------------------------------------------------------------------------

do
	local W = Serpent.WATCH
	local FAN = 8 -- slices to a watcher's sight
	local CALM, ANGRY = Color3.fromHex("#ffc24a"), Color3.fromHex("#ff4a3a")
	type Head = { list: { any }, eyes: { BasePart }, fan: { { a: BasePart, b: BasePart } }, colour: Color3? }
	type Block = { list: { any }, rail: any, notch: number, v: number, prompt: ProximityPrompt, spot: Part }
	local api: Api
	local list: { any } = {}
	local heads: { Head } = {}
	local blocks: { Block } = {}
	local covers: { { u: number, v: number } } = {}
	local reached, held, grace, asked = 0, 0, 0, 0

	local function put(b: Block)
		SandKit.shift(b.list, api.frame * CFrame.new(b.rail.u, 0, b.v))
		b.spot.CFrame = api.frame * CFrame.new(b.rail.u, 3.4, b.v - W.deep / 2 - 1.4)
	end
	-- One slice of sight, a flat triangle on the floor: two wedges back to back.
	local function slice(s: { a: BasePart, b: BasePart }, u: number, v: number, angle: number, half: number, far: number)
		local w = math.max(0.05, math.tan(half) * far)
		local mid = api.frame * CFrame.new(u, 0.36, v) * CFrame.Angles(0, angle, 0) * CFrame.new(0, 0, far / 2)
		s.a.Size = Vector3.new(0.05, w, far)
		s.b.Size = Vector3.new(0.05, w, far)
		-- (A wedge's upright end is at its +z: tipped on its side, that's the slice's wide end.)
		s.a.CFrame = mid * CFrame.new(w / 2, 0, 0) * CFrame.Angles(0, 0, -math.pi / 2)
		s.b.CFrame = mid * CFrame.new(-w / 2, 0, 0) * CFrame.Angles(0, 0, math.pi / 2)
	end
	Trials.watchers = {
		dress = function(a: Api)
			api = a
			reached, held, grace, asked = 0, 0, 0, 0
			list = Serpent.watchers(a.uid)
			for k, w in list do
				local at = a.frame * CFrame.new(w.u, 0, w.v)
				SandKit.parts(Rooms.watcherBody(), at, a.model)
				local head = SandKit.parts(Rooms.watcherHead(), at * CFrame.new(0, Rooms.WATCHER_Y, 0), a.model)
				local fan = {}
				for i = 1, FAN do
					fan[i] = { a = plain(a.model, "WatcherSight", "WedgePart", CALM), b = plain(a.model, "WatcherSight", "WedgePart", CALM) }
					fan[i].a.Transparency = 0.72
					fan[i].b.Transparency = 0.72
				end
				heads[k] = { list = head, eyes = named(head, "WatcherEye"), fan = fan, colour = nil }
			end
			for k, r in Serpent.rails(a.uid) do
				local at = a.frame * CFrame.new(r.u, 0, r.v)
				SandKit.parts(Rooms.rail(r.notches), at, a.model)
				local built = SandKit.parts(Rooms.cover(), at, a.model)
				local spot = SandKit.anchor(a.model, "PushSpot", at.X, at.Y + 3.4, at.Z)
				local prompt = SandKit.prompt(spot, "Push", "Stone Shield", 8)
				local b: Block = { list = built, rail = r, notch = 0, v = r.v, prompt = prompt, spot = spot }
				blocks[k] = b
				covers[k] = { u = r.u, v = r.v }
				put(b)
				prompt.Triggered:Connect(function()
					if b.notch < r.notches and b.v == r.v + b.notch * W.notch then
						b.notch += 1
						prompt.Enabled = false
						SandKit.play("sweep", 0.5, 0.35)
					end
				end)
			end
		end,
		step = function(dt: number, u: number, _y: number, v: number, now: number)
			for k, b in blocks do
				local to = b.rail.v + b.notch * W.notch
				if b.v < to then
					b.v = math.min(to, b.v + dt * W.notch / W.push)
					covers[k].v = b.v
					put(b)
					if b.v == to then
						b.prompt.Enabled = b.notch < b.rail.notches
						SandKit.play("step", 0.6, 0.35)
					end
				end
				if k > reached and math.abs(u - b.rail.u) < W.wide / 2 + 1 and v < b.v and b.v - v < 9 then
					reached = k
				end
			end
			grace = math.max(0, grace - dt)
			local who = if grace > 0 or api.busy() then nil else Serpent.spotted(api.uid, u, v, now, covers)
			held = if who then held + dt else math.max(0, held - dt * 2)
			for k, h in heads do
				local w = list[k]
				local gaze = Serpent.gazeAt(api.uid, k, now)
				SandKit.shift(h.list, api.frame * CFrame.new(w.u, Rooms.WATCHER_Y, w.v) * CFrame.Angles(0, gaze, 0))
				local step = w.half * 2 / FAN
				for i, s in h.fan do
					local a = gaze - w.half + (i - 0.5) * step
					slice(s, w.u, w.v, a, step / 2, Serpent.sight(w.u, w.v, a, w.range, covers))
				end
				local colour = if who == k then ANGRY else CALM
				if colour ~= h.colour then
					h.colour = colour
					for _, s in h.fan do
						s.a.Color, s.b.Color = colour, colour
					end
					for _, e in h.eyes do
						e.Color = colour
					end
					if who == k then
						SandKit.play("step", 1.8, 0.4)
					end
				end
			end
			if held > Serpent.SEEN then
				held, grace = 0, 3
				local b = blocks[reached]
				api.back(if b then { u = b.rail.u, y = 0, v = b.v - W.deep / 2 - 4 } else Rooms.IN.watchers, "Seen! Stay in the shadow of a stone shield")
			end
			if v > W.len - 14 and now - asked > 1.5 then
				asked = now
				api.ask("done", "watchers")
			end
		end,
		answer = function(action: string, _arg: string, result: string)
			if action == "done" and result == "open" then
				asked = math.huge
				api.open("Not one of them saw a thing. The way is open 🐍")
			end
		end,
		clear = function()
			table.clear(heads)
			table.clear(blocks)
			table.clear(covers)
		end,
	}
end

-- ---- 6. The Shifting Halls -------------------------------------------------------------------------

do
	local HA = Rooms.HALL
	local SLOTS = Serpent.HALL_SLOTS
	type Table = { r: number, i: number, list: { any }, lever: { any }, spot: Part, prompt: ProximityPrompt, which: number, pull: number }
	local api: Api
	local halls: any = nil
	local at: { number } = {}
	local shown: { number } = {} -- where each row is as it slides
	local strips: { { any } } = {}
	local minis: { { any } } = {}
	local tables: { Table } = {}
	local you: BasePart? = nil
	local goal: BasePart? = nil
	local slide: { r: number, from: number, to: number, t: number, long: number, carry: boolean }? = nil
	local asked = 0
	local LOBBY = 15 -- the first table, before the halls

	local function rowFrame(r: number): CFrame
		return api.frame * CFrame.new(Rooms.hallU(1, shown[r]), 0, Rooms.hallRowV(r))
	end
	local function putTable(q: Table)
		local f = rowFrame(q.r) * CFrame.new((q.i - 1) * HA.cell, 0, 0)
		SandKit.shift(q.list, f)
		local L = Rooms.LEVER
		SandKit.shift(q.lever, f * CFrame.new(L.u, L.y, L.v) * CFrame.Angles(0.5 - math.sin(math.clamp(q.pull, 0, 1) * math.pi) * 1.1, 0, 0))
		q.spot.CFrame = f * CFrame.new(L.u, 4, L.v)
	end
	local function putRow(r: number)
		SandKit.shift(strips[r], rowFrame(r))
		for _, q in tables do
			if q.r == r then
				putTable(q)
			end
		end
	end
	-- The model lies on the table of the hall they're in (the lobby's, outside the halls).
	local function model(u: number, v: number)
		local r, i = Rooms.hallAt(u, v, shown)
		local tu, tv = 0, LOBBY
		if r and i then
			tu, tv = Rooms.hallU(i, shown[r]), Rooms.hallRowV(r)
		end
		local M = Rooms.MINI
		local top = api.frame * CFrame.new(tu, Rooms.TABLE_TOP, tv)
		local k = M / HA.cell
		local function on(x: number, z: number): CFrame
			return top * CFrame.new(x * k, 0, (z - Rooms.hallRowV(1)) * k - 1.5 * M * (HA.cell + HA.gap) / HA.cell)
		end
		for n, list in minis do
			SandKit.shift(list, on(Rooms.hallU(1, shown[n]), Rooms.hallRowV(n)))
		end
		if you then
			you.CFrame = on(math.clamp(u, -HA.half, HA.half), math.clamp(v, HA.v0 - 9, Rooms.hallRowV(4) + 22)) * CFrame.new(0, 0.34, 0)
		end
		if goal then
			goal.CFrame = on((halls.goal - 3) * HA.cell, Rooms.hallRowV(4) + HA.cell * 0.78) * CFrame.new(0, 0.2, 0)
		end
	end
	Trials.halls = {
		dress = function(a: Api)
			api = a
			asked, slide = 0, nil
			halls = Serpent.halls(a.uid)
			at = table.clone(halls.at)
			shown = table.clone(at)
			for r, cells in halls.rows do
				strips[r] = SandKit.parts(Rooms.hallStrip(r, cells), rowFrame(r), a.model, 700)
				minis[r] = SandKit.parts(Rooms.miniStrip(r, cells), a.frame, a.model)
				for i, cell in cells do
					if cell.lever then
						local f = rowFrame(r) * CFrame.new((i - 1) * HA.cell, 0, 0)
						local spot = SandKit.anchor(a.model, "LeverSpot", f.X, f.Y + 4, f.Z)
						local prompt = SandKit.prompt(spot, "Pull", "Stone Lever", 9)
						local q: Table = { r = r, i = i, list = SandKit.parts(Rooms.hallTable(cell.lever), f, a.model), lever = SandKit.parts(Rooms.hallLever(cell.lever), f, a.model), spot = spot, prompt = prompt, which = cell.lever, pull = 1 }
						table.insert(tables, q)
						putTable(q)
						prompt.Triggered:Connect(function()
							if slide or api.busy() then
								return
							end
							local from = at[q.which]
							at[q.which] = (from + 1) % SLOTS
							q.pull = 0
							local _, root = SandKit.body()
							local p = if root then a.frame:PointToObjectSpace(root.Position) else Vector3.zero
							local mine = Rooms.hallAt(p.X, p.Z, shown)
							slide = { r = q.which, from = from, to = at[q.which], t = 0, long = if at[q.which] > from then 1.5 else 2.3, carry = mine == q.which }
							for _, o in tables do
								o.prompt.Enabled = false
							end
							SandKit.sfx("rescue.rumble")
						end)
					end
				end
			end
			SandKit.parts(Rooms.hallTable(), a.frame * CFrame.new(0, 0, LOBBY), a.model)
			local y = plain(a.model, "ModelYou", "Part", Color3.new(1, 1, 1)) :: Part
			y.Shape = Enum.PartType.Ball
			y.Size = Vector3.one * 0.3
			you = y
			local g = plain(a.model, "ModelGoal", "Part", Color3.fromHex("#6fffc0")) :: Part
			g.Shape = Enum.PartType.Ball
			g.Size = Vector3.one * 0.36
			goal = g
			model(0, LOBBY)
			SandKit.toast("The white bead on the model is you. Get it to the green one")
		end,
		step = function(dt: number, u: number, _y: number, v: number, now: number)
			for _, q in tables do
				if q.pull < 1 then
					q.pull = math.min(1, q.pull + dt * 1.6)
					putTable(q)
				end
			end
			local s = slide
			if s then
				local before = shown[s.r]
				s.t = math.min(1, s.t + dt / s.long)
				shown[s.r] = s.from + (s.to - s.from) * ease(s.t)
				if s.carry then
					-- (Whoever's in the row goes with it, drawn in from its doorways so nothing shears them.)
					local _, root = SandKit.body()
					if root then
						local mid = Rooms.hallRowV(s.r)
						local keep = HA.cell / 2 - 3
						local dv = math.clamp(v, mid - keep, mid + keep) - v
						root.CFrame += api.frame:VectorToWorldSpace(Vector3.new((shown[s.r] - before) * HA.cell, 0, dv))
					end
				end
				putRow(s.r)
				if s.t >= 1 then
					slide = nil
					SandKit.play("step", 0.45, 0.6)
					for _, o in tables do
						o.prompt.Enabled = true
					end
				end
			end
			model(u, v)
			if v > HA.len - 14 and now - asked > 1.5 then
				asked = now
				api.ask("done", "halls")
			end
		end,
		answer = function(action: string, _arg: string, result: string)
			if action == "done" and result == "open" then
				asked = math.huge
				api.open("Out the other side. One room left 🐍")
			end
		end,
		clear = function()
			table.clear(strips)
			table.clear(minis)
			table.clear(tables)
			you, goal, slide = nil, nil, nil
		end,
	}
end

-- ---- 7. The Serpent's Heart ------------------------------------------------------------------------

do
	local HE = Rooms.HEART
	local N = Serpent.HEART
	local GEMS = Rooms.HEART_GEMS
	local LIT, OFF = Color3.fromHex("#6fe0a2"), Color3.fromHex("#33413a")
	type Stone = { list: { any }, water: { BasePart }, base: CFrame, shown: number, turn: number, dip: number, wetAt: number? }
	type Link = { water: { BasePart }, a: number, b: number, d: number }
	local api: Api
	local heart: any = nil
	local first: { number } = {}
	local stones: { Stone } = {}
	local links: { Link } = {}
	local seal: { BasePart } = {}
	local gems: { BasePart } = {}
	local on: number? = nil -- the stone they're standing on
	local left: number? = nil -- seconds to go (nil: not started)
	local lit = -1
	local won, warned, sealAt = false, false, nil :: number?
	local clock = 0

	local function show(list: { BasePart }, yes: boolean)
		for _, p in list do
			p.Transparency = if yes then 0 else 1
		end
	end
	-- Works out where the water runs now: what's newly reached fills a little after what's before it.
	local function flow()
		local order, through = Serpent.flow(heart)
		local rank: { [number]: number } = {}
		for n, i in order do
			rank[i] = n
		end
		for i, s in stones do
			if not rank[i] then
				s.wetAt = nil
			elseif not s.wetAt then
				s.wetAt = clock + 0.28 + rank[i] * 0.05
			end
		end
		return through
	end
	local function digits(): string
		local out = {}
		for i, s in heart.stones do
			out[i] = tostring(s.turn)
		end
		return table.concat(out)
	end
	local function gemsAt(n: number)
		if n == lit then
			return
		end
		lit = n
		for k, g in gems do
			g.Color = if k <= n then LIT else OFF
			g.Material = if k <= n then Enum.Material.Neon else Enum.Material.Slate
		end
	end
	local function startAgain()
		for i, s in stones do
			local want = first[i]
			-- (On round to where it began, never backwards.)
			while s.turn % 4 ~= want do
				s.turn += 1
			end
			heart.stones[i].turn = want
			s.wetAt = nil
		end
		left, warned = nil, false
		gemsAt(GEMS)
		flow()
	end
	Trials.heart = {
		dress = function(a: Api)
			api = a
			won, warned, left, on, lit, sealAt, clock = false, false, nil, nil, -1, nil, 0
			local made = Serpent.heart(a.uid)
			heart = made
			for i, q in made.stones do
				local col, row = (i - 1) % N + 1, (i - 1) // N + 1
				local u, v = Rooms.heartAt(col, row)
				local base = a.frame * CFrame.new(u, 0, v)
				local list = SandKit.parts(Rooms.heartStone(q.kind, i), base * CFrame.Angles(0, q.turn * math.pi / 2, 0), a.model)
				first[i] = q.turn
				stones[i] = { list = list, water = named(list, "HeartWater"), base = base, shown = q.turn, turn = q.turn, dip = 0, wetAt = nil }
				show(stones[i].water, false)
			end
			for col = 1, N do
				for row = 1, N do
					local u, v = Rooms.heartAt(col, row)
					if row < N then
						local list = SandKit.parts(Rooms.heartLink(), a.frame * CFrame.new(u, 0, v + HE.pitch / 2), a.model)
						table.insert(links, { water = named(list, "HeartWater"), a = Serpent.stoneAt(col, row), b = Serpent.stoneAt(col, row + 1), d = 1 })
					end
					if col < N then
						local list = SandKit.parts(Rooms.heartLink(), a.frame * CFrame.new(u + HE.pitch / 2, 0, v) * CFrame.Angles(0, math.pi / 2, 0), a.model)
						table.insert(links, { water = named(list, "HeartWater"), a = Serpent.stoneAt(col, row), b = Serpent.stoneAt(col + 1, row), d = 2 })
					end
				end
			end
			for _, l in links do
				show(l.water, false)
			end
			SandKit.parts(Rooms.heartMouth(made.from), a.frame, a.model)
			seal = named(SandKit.parts(Rooms.sealRun(made.to), a.frame, a.model), "SealWater")
			show(seal, false)
			for k = 1, GEMS do
				local g = plain(a.model, "TimeGem", "Part", OFF) :: Part
				g.Shape = Enum.PartType.Ball
				g.Size = Vector3.one * 2
				local u, y, v = Rooms.heartGem(k)
				g.CFrame = a.frame * CFrame.new(u, y, v - 1)
				gems[k] = g
			end
			gemsAt(GEMS)
			flow()
		end,
		step = function(dt: number, u: number, y: number, v: number, _now: number)
			clock += dt
			-- Which stone's underfoot: its middle, so the walks between are safe to cross.
			local col = math.floor(u / HE.pitch + (N + 1) / 2 + 0.5)
			local row = math.floor((v - HE.v0) / HE.pitch + 1)
			local under: number? = nil
			if col >= 1 and col <= N and row >= 1 and row <= N and y < 6 then
				local cu, cv = Rooms.heartAt(col, row)
				local d = math.max(math.abs(u - cu), math.abs(v - cv))
				local i = Serpent.stoneAt(col, row)
				if d < (if on == i then 5.2 else HE.step) then
					under = i
				end
			end
			if under ~= on then
				on = under
				if under and not won and not api.busy() then
					left = left or Serpent.HEART_TIME
					Serpent.turn(heart, under)
					local s = stones[under]
					s.turn += 1
					s.dip = 1
					SandKit.sfx("step")
					if flow() then
						won = true
						sealAt = clock + 1.1
						SandKit.play("sweep", 0.7, 0.5)
						api.ask("heart", digits())
					end
				end
			end
			for _, s in stones do
				if s.shown ~= s.turn or s.dip > 0 then
					s.shown = math.min(s.turn, s.shown + dt / 0.28)
					s.dip = math.max(0, s.dip - dt * 3)
					SandKit.shift(s.list, s.base * CFrame.new(0, -0.16 * math.sin(s.dip * math.pi), 0) * CFrame.Angles(0, s.shown * math.pi / 2, 0))
				end
				local wet = s.wetAt ~= nil and clock >= (s.wetAt :: number)
				if s.water[1] and (s.water[1].Transparency == 0) ~= wet then
					show(s.water, wet)
				end
			end
			for _, l in links do
				local a, b = stones[l.a], stones[l.b]
				local wet = a.wetAt ~= nil and b.wetAt ~= nil and clock >= math.max(a.wetAt :: number, b.wetAt :: number) and Serpent.sides(heart.stones[l.a])[l.d] == true and Serpent.sides(heart.stones[l.b])[(l.d + 1) % 4 + 1] == true
				if (l.water[1].Transparency == 0) ~= wet then
					show(l.water, wet)
				end
			end
			if sealAt and clock >= sealAt then
				sealAt = nil
				show(seal, true)
				SandKit.sfx("sparkle")
			end
			if left and not won then
				left = (left :: number) - dt
				gemsAt(math.max(0, math.ceil((left :: number) / Serpent.HEART_TIME * GEMS)))
				if left < 15 and not warned then
					warned = true
					SandKit.toast("15 seconds before the stones turn back!")
				end
				if left <= 0 then
					SandKit.sfx("rescue.rumble")
					SandKit.toast("The stones turn back. Try again from the serpent's mouth")
					startAgain()
				end
			end
		end,
		answer = function(action: string, _arg: string, result: string)
			if action == "heart" and result == "open" then
				api.open("The heart is beating! Something behind that door just woke up 🐍")
			end
		end,
		clear = function()
			table.clear(stones)
			table.clear(links)
			table.clear(gems)
			table.clear(seal)
		end,
	}
end

return Trials
