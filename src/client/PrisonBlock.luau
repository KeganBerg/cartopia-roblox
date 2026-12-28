--!strict
-- Inside Blackgull's Cell Block C on this player's client: challenges 2 and 3 (shared/Prison has the
-- rules, shared/PrisonRooms the hall and what's drawn here). What's this player's own: whose keepsake
-- is in which cell, the ten gates and the four levers that move them, the three record cards, Vane's
-- door; then the knocks on Vane's pipes. And Officer Hargreave on their round, who walks anyone they
-- catch to a cell with a loose bar, nothing lost. client/Prison builds, steps and clears it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Gull = require(Shared:WaitForChild("Blackgull")) :: any
local Prison = require(Shared:WaitForChild("Prison")) :: any
local Rooms = require(Shared:WaitForChild("PrisonRooms")) :: any
local PastWear = require(script.Parent.PastWear) :: any
local SandKit = require(script.Parent.SandKit) :: any
local TownLife = require(script.Parent.TownLife) :: any
local Ui = require(script.Parent.Ui) :: any

local Block = {}

local player = Players.LocalPlayer
local RED, GREEN = Color3.fromHex("#ff5a4a"), Color3.fromHex("#57d16b")

local ask: (string, string?) -> () = function() end
local state: () -> any = function() end
local model: Model? = nil
local mine: any = nil -- shared/Prison block
local levers: { boolean } = { false, false, false, false }
local gates: { { list: { any }, at: CFrame, k: number, lamp: Part, plan: Part, open: boolean, bridge: boolean } } = {}
local arms: { { list: { any }, at: CFrame, k: number } } = {}
local doors: { [number]: { list: { any }, at: CFrame, k: number, open: boolean, slide: number, prompt: ProximityPrompt? } } = {}
local cards: { [number]: boolean } = {}

local function world(u: number, y: number, v: number): Vector3
	local x, z = Gull.fromIsland(u, v)
	return Vector3.new(x, y, z)
end
local function popup(): any
	local folder = script.Parent:FindFirstChild("Popups")
	local card = folder and folder:FindFirstChild("PrisonCards")
	return if card then (require(card :: any) :: any) else nil
end
local function plain(parent: Instance, name: string, size: Vector3, cf: CFrame, colour: Color3, neon: boolean): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
	p.CastShadow = false
	p.Size = size
	p.CFrame = cf
	p.Color = colour
	p.Material = if neon then Enum.Material.Neon else Enum.Material.Metal
	p.Parent = parent
	return p
end

-- ---- Gates and levers ---------------------------------------------------------------------------------------

local function gateAt(g: any): CFrame
	-- (Up into the walkway overhead: only its foot shows.)
	local e = g.k * g.k * (3 - 2 * g.k)
	return g.at * CFrame.new(0, 14.2 * e, 0)
end
local function setGates(quick: boolean?)
	local open = Prison.gates(mine, levers)
	for i, g in gates do
		g.open = open[i]
		if quick then
			g.k = if open[i] then 1 else 0
			SandKit.shift(g.list, gateAt(g))
		end
		local c = if open[i] then GREEN else RED
		g.lamp.Color, g.plan.Color = c, c
	end
end
local function armAt(a: any): CFrame
	return a.at * CFrame.Angles((a.k - 0.5) * 1.1, 0, 0)
end

-- ---- Cells ----------------------------------------------------------------------------------------------------

local function doorAt(d: any): CFrame
	-- (Slides along behind the bars beside it.)
	local e = d.k * d.k * (3 - 2 * d.k)
	return d.at * CFrame.new(5.3 * e * d.slide, 0, 0)
end
local function bits(): string
	local s = ""
	for _, on in levers do
		s ..= if on then "1" else "0"
	end
	return s
end

-- ---- Cell 313 -----------------------------------------------------------------------------------------------

local pipes: { BasePart } = {}
local pipeRest: { CFrame } = {}
local stand: { any } = {}
local standAt = CFrame.identity
local standK = 0
local knockT = 0
local knockRound = 0
local knockList: { any } = {}
local knockLong = 0
local knockN = 0
local shake = 0
local wordPrompt: ProximityPrompt? = nil
local holePrompt: ProximityPrompt? = nil
local into: () -> () = function() end -- through the hole (client/Prison's)

-- A knock on the pipe: the sound of it, and the pipe jumps.
local function knock()
	shake = 1
	local s = pipes[1]
	pcall(function()
		local Sfx = (require(script.Parent.Sounds.Sfx) :: any)
		if not Sfx.play("pipe-knock", { volume = 1.8, at = s }) then
			Sfx.play("rescue-clunk", { speed = 1.7, volume = 0.35, at = s })
		end
	end)
end
local function restart()
	knockT, knockN = 0, 0
	knockList, knockLong = Prison.knocks(Prison.word(player.UserId), knockRound)
end
Block.restart = function()
	knockRound = 0
	restart()
end

local function buildVane(m: Model)
	local C = Rooms.cell(mine.cell)
	local s = C.out
	local base = CFrame.new(world(C.u, C.y, C.v)) * CFrame.Angles(0, if s > 0 then 0 else math.pi, 0)
	-- (In the cell's own frame: out toward the walkway is +z.)
	-- (Its bunk's against one side wall; the pipes and letters are on the other, `side` of the middle.)
	local side = (if mine.cell % 2 == 0 then -1 else 1) * s
	table.clear(pipes)
	table.clear(pipeRest)
	for i, q in { { 0, 5.9, 0.9 }, { 0.5, 5.9, 0.6 } } do
		local cf = base * CFrame.new(8.9 * side, 8, 2 + q[1] * 2) * CFrame.Angles(0, 0, math.pi / 2)
		local p = plain(m, "KnockPipe", Vector3.new(16, q[3], q[3]), cf, Color3.fromHex(if i == 1 then "#b0563a" else "#8f9aa6"), false)
		p.Shape = Enum.PartType.Cylinder
		pipes[i], pipeRest[i] = p, cf
	end
	-- The letters scratched on the wall, rows and columns numbered.
	local board = plain(m, "ScratchedLetters", Vector3.new(6.4, 6.4, 0.12), base * CFrame.new(8.96 * side, 6.4, -1.8) * CFrame.Angles(0, math.pi / 2 * side, 0), Color3.fromHex("#8f8a78"), false)
	board.Material = Enum.Material.Concrete
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0.4
	gui.Parent = board
	for row = 0, 5 do
		for col = 0, 5 do
			local text = if row == 0 and col == 0 then nil elseif row == 0 then tostring(col) elseif col == 0 then tostring(row) else string.sub(Prison.GRID[row], col, col)
			if text then
				Ui.text({ Name = "Scratch", Text = text, TextScaled = true, TextColor3 = Color3.fromHex(if row == 0 or col == 0 then "#ffd37a" else "#fbf6e6"), Position = UDim2.fromScale((col + 0.12) / 6, (row + 0.12) / 6), Size = UDim2.fromScale(0.76 / 6, 0.76 / 6), Parent = gui })
			end
		end
	end
	SandKit.glow(board, "#ffe2a8", 14, 0.8)
	-- Vane's washstand, against the back wall, in front of the hole.
	local hole = plain(m, "Hole", Vector3.new(3.8, 5.2, 0.2), base * CFrame.new(-2.6 * side, 2.8, -7.9), Color3.fromHex("#07090b"), false)
	hole.Material = Enum.Material.SmoothPlastic
	for k = 0, 9 do
		local a = k / 10 * math.pi * 2
		local r = plain(m, "BrokenBrick", Vector3.new(1.1, 0.8, 0.8), base * CFrame.new(-2.6 * side + math.cos(a) * 1.9, 2.9 + math.sin(a) * 2.7, -7.6) * CFrame.Angles(0, 0, a + 0.4), Color3.fromHex(if k % 2 == 0 then "#8b7468" else "#7a6459"), false)
		r.Material = Enum.Material.Brick
	end
	standAt = base * CFrame.new(-4.9, 0, -6.3)
	if side < 0 then
		standAt = base * CFrame.new(0.3, 0, -6.3)
	end
	standK = if state().done >= 3 then 1 else 0
	local list: { any } = {}
	local function bit(n: string, u: number, y: number, v: number, w: number, h: number, d: number, c: string, mat: string?)
		table.insert(list, { n = n, s = "Block", u = u, y = y, v = v, w = w, h = h, d = d, c = c, m = mat or "Wood", solid = n == "StandBody" })
	end
	bit("StandBody", 2.3, 3, 0, 4.4, 6, 2.4, "#7a5636")
	bit("StandTop", 2.3, 6.2, 0, 4.8, 0.4, 2.8, "#e6e4da", "Marble")
	bit("StandBowl", 2.3, 6.6, 0.1, 2.4, 0.5, 1.8, "#cfd8da", "SmoothPlastic")
	bit("StandDoor", 1.25, 3, 1.25, 1.9, 4.8, 0.16, "#8f683f")
	bit("StandDoor", 3.35, 3, 1.25, 1.9, 4.8, 0.16, "#8f683f")
	bit("StandKnob", 2, 3.2, 1.4, 0.3, 0.3, 0.3, "#d9b23a", "Metal")
	bit("StandKnob", 2.6, 3.2, 1.4, 0.3, 0.3, 0.3, "#d9b23a", "Metal")
	bit("StandMirrorFrame", 2.3, 8.7, -1.1, 3.3, 4.3, 0.2, "#7a5636")
	bit("StandMirror", 2.3, 8.7, -1, 2.8, 3.8, 0.2, "#bfe0ea", "SmoothPlastic")
	stand = SandKit.parts(list, standAt * CFrame.Angles(0, -standK * 1.5, 0), m)
	local spot = base * CFrame.new(6 * side, 5, -1)
	local w = SandKit.prompt(SandKit.anchor(m, "WordSpot", spot.X, spot.Y, spot.Z), "Spell the word", "Scratched Letters", 9)
	w.Triggered:Connect(function()
		local pop = popup()
		if pop then
			pop.word(Prison.word(player.UserId), ask)
		end
	end)
	wordPrompt = w
	local at = base * CFrame.new(-2.6 * side, 3, -5.6)
	local h = SandKit.prompt(SandKit.anchor(m, "HoleSpot", at.X, at.Y, at.Z), "Climb in", "Vane's Hole", 9)
	h.Triggered:Connect(function()
		if SandKit.afoot() then
			into()
		end
	end)
	holePrompt = h
	restart()
end

-- ---- Officer Hargreave ------------------------------------------------------------------------------------------

local officer: any = nil
local torch: Part? = nil
local notice = 0
local warning: TextLabel? = nil
local hidden: { cf: CFrame }? = nil
local jailed = false
local free = 0 -- seconds left to get clear, just out of the cell: she looks the other way
local listening = false -- in Cell 313 while the pipe is still to be read
local LEG = TownLife.LEG :: number
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.RespectCanCollide = true

local function say(on: boolean)
	if on == (warning ~= nil) then
		return
	end
	if warning then
		warning:Destroy()
		warning = nil
		return
	end
	local root = SandKit.hud()
	if root then
		warning = Ui.text({ Name = "OfficerWarning", Text = "Hargreave sees you!", TextSize = 40, TextColor3 = Color3.fromHex("#ff7a5a"), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.34), Size = UDim2.fromOffset(460, 56), Parent = root })
	end
end

local JAIL = 5 -- the cell they're walked to, on the ground floor
local function jail()
	if jailed or SandKit.moving then
		return
	end
	local C = Rooms.cell(JAIL)
	local at = world(C.u + 3, C.y, C.v)
	if SandKit.move({ x = at.X, y = at.Y, z = at.Z, yaw = math.pi }, {
		colour = "#0d0f16",
		words = "Officer Hargreave: \"In you go! And don't touch that loose bar.\"",
	}) then
		jailed = true
		SandKit.sfx("error")
	end
end

local function out()
	local h = hidden
	hidden = nil
	local _, root = SandKit.body()
	if root then
		root.Anchored = false
		if h then
			root.CFrame = h.cf * CFrame.new(0, 3.2, 3.4)
		end
	end
end

local function stepOfficer(dt: number, now: number, u: number, feet: number, v: number, inside: boolean)
	local f = officer
	local lamp = torch
	local cam = workspace.CurrentCamera
	if not f or not lamp or not cam then
		return
	end
	local a, h, b, yaw, walking = Rooms.officer(now)
	local base = world(a, Gull.TOP + Rooms.LIP + h, b)
	local k = now % 10000
	local swing = if walking then math.sin(k * Rooms.PACE * 0.85) * 0.45 else 0
	local lift = if walking then math.cos(k * Rooms.PACE * 0.85) else 0
	local function arm(side: number, up: number, away: number): CFrame
		return CFrame.Angles(-up, 0, 0) * CFrame.Angles(0, 0, side * away)
	end
	local list: { BasePart }, cfs: { CFrame } = {}, {}
	TownLife.pose(f, CFrame.new(base) * CFrame.Angles(0, yaw, 0), {
		hip = LEG + math.abs(lift) * 0.02,
		lean = if walking then 0.03 else 0,
		twist = 0,
		nod = 0.04,
		look = math.sin(k * 0.7) * 0.12,
		legs = { { -swing, math.max(0, -lift) * 0.5 }, { swing, math.max(0, lift) * 0.5 } },
		arms = { arm(-1, -swing * 0.6, 0.09), arm(1, 1.25 + math.sin(k * 1.6) * 0.02, 0.04) },
	}, cam.CFrame.Position, list, cfs)
	if #list > 0 then
		workspace:BulkMoveTo(list, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
	local from = base + Vector3.new(0, 4.4, 0)
	local dir = Vector3.new(math.sin(yaw), 0, math.cos(yaw))
	lamp.CFrame = CFrame.lookAt(from + dir * 1.4, from + dir * 12 - Vector3.new(0, 2.4, 0))
	-- Seen? (Not in a locker, nor in the cell they were put in.)
	local seen = false
	local character, root = SandKit.body()
	free = math.max(0, free - dt)
	local pop = popup()
	local reading = pop ~= nil and pop.up()
	if inside and character and root and not hidden and not jailed and free == 0 and not reading and not SandKit.moving and Rooms.lit(now, u, feet - Gull.TOP - Rooms.LIP, v) then
		local ignore: { Instance } = {}
		for _, q in Players:GetPlayers() do
			if q.Character then
				table.insert(ignore, q.Character)
			end
		end
		params.FilterDescendantsInstances = ignore
		-- (Unseen blockers in the bars don't hide anyone: only what's drawn does.)
		local start, to = from, root.Position + Vector3.new(0, 0.6, 0)
		seen = true
		for _ = 1, 6 do
			local hit = workspace:Raycast(start, to - start, params)
			if not hit then
				break
			elseif hit.Instance.Transparency < 0.5 then
				seen = false
				break
			end
			table.insert(ignore, hit.Instance)
			params.FilterDescendantsInstances = ignore
		end
	end
	notice = if seen then notice + dt else math.max(0, notice - dt * 1.5)
	say(seen)
	if notice > 0.9 then
		notice = 0
		say(false)
		jail()
	end
end

-- ---- Building it --------------------------------------------------------------------------------------------------

function Block.build(parent: Instance, api: any)
	ask, state, into = api.ask, api.state, api.into
	mine = Prison.block(player.UserId)
	local m = Instance.new("Model")
	m.Name = "PrisonBlock"
	m.Parent = parent
	model = m
	local done = state().done
	-- The gates, their lamps and the board's.
	gates = {}
	for i = 1, #Prison.GATES do
		local g = Rooms.gate(i)
		local at = CFrame.new(world(g.u, g.y, g.v)) * CFrame.Angles(0, if g.bridge then math.pi / 2 else 0, 0)
		local lamp = plain(m, "GateLamp", Vector3.new(1.3, 1.3, 1.3), at * CFrame.new(0.9, 15.4, 0), RED, true)
		lamp.Shape = Enum.PartType.Ball
		local a, b, c = Rooms.planLamp(i)
		local plan = plain(m, "PlanLamp", Vector3.new(0.3, 1.3, 1.3), CFrame.new(world(a, b, c)) * CFrame.Angles(0, math.pi / 2, 0), RED, true)
		plan.Shape = Enum.PartType.Cylinder
		gates[i] = { list = SandKit.parts(Rooms.gateLeaf(g.w), at, m), at = at, k = 0, lamp = lamp, plan = plan, open = false, bridge = g.bridge }
	end
	if done >= 2 then
		-- (Solved: the way to Vane's cell stays as it was opened.)
		for i = 0, 2 ^ Prison.LEVERS - 1 do
			local on = Prison.combo(i)
			if Prison.reaches(Prison.gates(mine, on), mine.cell) then
				levers = on
				break
			end
		end
	end
	arms = {}
	for i, L in Rooms.LEVERS do
		local at = CFrame.new(world(L.u, L.y + 0.4, L.v))
		local a = { list = {}, at = at, k = if levers[i] then 1 else 0 }
		a.list = SandKit.parts(Rooms.lever(), armAt(a), m)
		arms[i] = a
		local spot = world(L.u, L.y + 1.4, L.v - 1.6)
		SandKit.prompt(SandKit.anchor(m, "LeverSpot", spot.X, spot.Y, spot.Z), "Pull", `Lever {i}`, 7).Triggered:Connect(function()
			levers[i] = not levers[i]
			SandKit.play("rescue-clunk", if levers[i] then 0.9 else 1.05, 0.55)
			setGates()
		end)
	end
	setGates(true)
	-- The record cards still to be picked up.
	if done < 2 then
		for i, c in Rooms.CARDS do
			if cards[i] then
				continue
			end
			local cm = Instance.new("Model")
			cm.Name = "RecordCard"
			cm.Parent = m
			local at = world(c.u, c.y + 0.12, c.v)
			local list = SandKit.parts(Rooms.card(), CFrame.new(at) * CFrame.Angles(0, 0.4 + i, 0), cm)
			if i == 3 then
				-- (On the landing: on an upturned crate.)
				SandKit.parts({ { n = "CardCrate", s = "Block", u = 0, y = -2.25, v = 0, w = 3.8, h = 4.2, d = 3.8, c = "#8a6440", m = "WoodPlanks", solid = true } }, CFrame.new(at), cm)
			end
			if list[1] then
				SandKit.sparkle(list[1].part, "#ffe2a8", 4)
				SandKit.glow(list[1].part, "#ffe2a8", 9, 0.9)
			end
			SandKit.prompt(SandKit.anchor(cm, "CardSpot", at.X, at.Y, at.Z), "Read", `Record Card {i} of 3`, 9).Triggered:Connect(function()
				if cards[i] then
					return
				end
				cards[i] = true
				for _, q in list do
					q.part:Destroy()
				end
				local spot = cm:FindFirstChild("CardSpot")
				if spot then
					spot:Destroy()
				end
				SandKit.sfx("sparkle")
				local pop = popup()
				if pop then
					pop.cards(cards)
				end
			end)
		end
	end
	-- Every cell's door and keepsake, a few at a time.
	doors = {}
	for n = 1, 54 do
		if model ~= m then
			return
		end
		local floor, side, k = Prison.cellOf(n)
		local D = Rooms.door(n)
		local at = CFrame.new(world(D.u, D.y, D.v)) * CFrame.Angles(0, if D.out > 0 then 0 else math.pi, 0)
		local open = n == mine.cell and done >= 2
		local d: any = { list = {}, at = at, k = if open then 1 else 0, open = open, prompt = nil }
		-- (Beside each door, away from its row's near wall, there's room for it to slide.)
		d.slide = if D.out > 0 then -1 else 1
		d.list = SandKit.parts(Rooms.cellDoor(), at, m)
		if open then
			SandKit.shift(d.list, doorAt(d))
		end
		doors[n] = d
		if floor > 1 and done < 2 then
			local s = world(D.u, D.y + 4.4, D.v + D.out * 1.4)
			local p = SandKit.prompt(SandKit.anchor(m, "DoorSpot", s.X, s.Y, s.Z), "Open", `Cell {n}`, 6)
			p.Triggered:Connect(function()
				ask("cell", `{n}|{bits()}`)
			end)
			d.prompt = p
		end
		if n ~= mine.cell then
			local K = Rooms.keepsakeAt(n)
			local row = floor * 2 + side - 2
			SandKit.parts(Rooms.keepsake(mine.things[row][k]), CFrame.new(world(K.u, K.y, K.v)) * CFrame.Angles(0, K.yaw, 0), m)
		end
		if n % 3 == 0 then
			task.wait()
		end
	end
	if model ~= m then
		return
	end
	buildVane(m)
	-- The officer, the lockers to hide in, and the loose bar.
	pcall(function()
		officer = PastWear.figure("hargreave", 4, m, 1.06, "torch")
	end)
	local lamp = SandKit.anchor(m, "OfficerTorch", 0, -10000, 0)
	lamp.Size = Vector3.new(0.2, 0.2, 0.2)
	local light = Instance.new("SpotLight")
	light.Face = Enum.NormalId.Front
	light.Angle = math.deg(Rooms.SPREAD) * 2
	light.Range = Rooms.SIGHT + 8
	light.Brightness = 3
	light.Color = Color3.fromHex("#ffe9b8")
	light.Shadows = false
	light.Parent = lamp
	torch = lamp
	for _, L in Rooms.LOCKERS do
		local y = Gull.TOP + Rooms.LIP + (L[2] - 1) * Rooms.STEP
		local at = CFrame.new(world(L[1], y, L[3])) * CFrame.Angles(0, L[4], 0)
		local s = at * CFrame.new(0, 4, 2)
		local p = SandKit.prompt(SandKit.anchor(m, "LockerSpot", s.X, s.Y, s.Z), "Hide", "Locker", 7)
		p.Triggered:Connect(function()
			if hidden then
				out()
				p.ActionText = "Hide"
				return
			end
			local _, root = SandKit.body()
			if not root or not SandKit.afoot() or SandKit.moving then
				return
			end
			hidden = { cf = at }
			root.Anchored = true
			root.CFrame = at * CFrame.new(0, 3.2, 0) * CFrame.Angles(0, math.pi, 0)
			SandKit.play("step", 0.9, 0.5)
			p.ActionText = "Step out"
		end)
	end
	local J = Rooms.door(JAIL)
	local s = world(J.u, J.y + 4, J.v - J.out * 1.4)
	SandKit.prompt(SandKit.anchor(m, "LooseBar", s.X, s.Y, s.Z), "Wiggle the loose bar", "Cell Door", 9, 2).Triggered:Connect(function()
		if not jailed then
			return
		end
		local at = world(J.u, J.y, J.v + J.out * 4)
		if SandKit.move({ x = at.X, y = at.Y, z = at.Z, yaw = math.pi }, { colour = "#0d0f16", fade = 0.2, words = "You slip out between the bars. Mind the lantern!" }) then
			SandKit.sfx("unlock")
			jailed, free = false, 8
		end
	end)
end

function Block.clear()
	out()
	say(false)
	if model then
		model:Destroy()
	end
	model, officer, torch, wordPrompt, holePrompt = nil, nil, nil, nil, nil
	gates, arms, doors, stand = {}, {}, {}, {}
	table.clear(pipes)
	jailed, notice, free, listening = false, 0, 0, false
end

-- The server's answer to a door or a word.
function Block.answer(action: string, arg: string, result: string)
	if action == "cell" then
		local n = tonumber(string.match(arg, "^%d+")) or 0
		local d = doors[n]
		if result == "wrong" then
			SandKit.sfx("error")
			SandKit.toast(`Cell {n} wasn't Vane's. Read the cards again`)
			-- (It rattles.)
			if d then
				task.spawn(function()
					for i = 1, 6 do
						SandKit.shift(d.list, d.at * CFrame.new(if i % 2 == 0 then 0.18 else -0.18, 0, 0))
						task.wait(0.05)
					end
					SandKit.shift(d.list, d.at)
				end)
			end
		elseif result == "open" and d then
			d.open = true
			for _, q in doors do
				if q.prompt then
					q.prompt:Destroy()
					q.prompt = nil
				end
			end
			SandKit.sfx("unlock")
			Block.restart()
		end
	elseif action == "word" then
		local pop = popup()
		if pop then
			pop.answer(result)
		end
		if result == "open" then
			SandKit.play("rescue.rumble", 1, 0.5)
			SandKit.sfx("unlock")
		end
	end
end

-- u, v: where they are in the island's frame; feet: their feet's height.
function Block.step(dt: number, now: number, u: number, feet: number, v: number)
	if not model then
		return
	end
	local inside = Rooms.inBlock(u, feet + 1, v)
	for _, g in gates do
		local want = if g.open then 1 else 0
		if g.k ~= want then
			g.k = if want > g.k then math.min(1, g.k + dt / 0.9) else math.max(0, g.k - dt / 0.9)
			SandKit.shift(g.list, gateAt(g))
		end
	end
	for i, a in arms do
		local want = if levers[i] then 1 else 0
		if a.k ~= want then
			a.k = if want > a.k then math.min(1, a.k + dt / 0.22) else math.max(0, a.k - dt / 0.22)
			SandKit.shift(a.list, armAt(a))
		end
	end
	for _, d in doors do
		if d.open and d.k < 1 then
			d.k = math.min(1, d.k + dt / 1.4)
			SandKit.shift(d.list, doorAt(d))
		end
	end
	stepOfficer(dt, now, u, feet, v, inside)
	-- Vane's cell: the knocks, while they're in there and it isn't solved.
	local s = state()
	local C = Rooms.cell(mine.cell)
	local there = inside and math.abs(u - C.u) < 12 and math.abs(v - C.v) < 14 and math.abs(feet - C.y) < 6
	if wordPrompt then
		wordPrompt.Enabled = s.done == 2
	end
	if holePrompt then
		holePrompt.Enabled = s.done >= 3
	end
	listening = s.done == 2 and there
	if listening then
		knockT += dt
		while knockN < #knockList and knockList[knockN + 1].at <= knockT do
			knockN += 1
			knock()
		end
		if knockT >= knockLong then
			knockRound += 1
			restart()
		end
	elseif not there and (knockN > 0 or knockRound > 0) then
		Block.restart()
	end
	if shake > 0 then
		shake = math.max(0, shake - dt * 6)
		for i, p in pipes do
			p.CFrame = pipeRest[i] * CFrame.new(0, math.sin(shake * 20) * 0.16 * shake, math.cos(shake * 23) * 0.16 * shake)
		end
	end
	if s.done >= 3 and standK < 1 then
		standK = math.min(1, standK + dt / 1.6)
		SandKit.shift(stand, standAt * CFrame.Angles(0, -standK * standK * (3 - 2 * standK) * 1.5, 0))
	end
end

-- In Cell 313 with the knocks still to count: the music hushes (client/Prison).
function Block.listening(): boolean
	return listening
end
function Block.busy(): boolean
	return hidden ~= nil or jailed
end

return Block
