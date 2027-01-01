--!strict
-- Mango Key's races on this player's screen (shared/IslandRaces lays them out, server/IslandRaces
-- keeps the clock):
--   - at each start arch a prompt (F from a car, E on foot) opens the race's start menu
--     (Panels/IslandRace: medal times, prizes, RACE!);
--   - the race itself is drawn by client/Trials (countdown, rings, arrows, timer: its events are fed
--     in here, as client/Phantom does), with LEAVE RACE in place of EXIT;
--   - the result card and prize cards (Popups/IslandRace);
--   - each best-time board's rows (the top five and the medal times) on its dark face.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Ui = require(script.Parent.Ui)
local Motion = require(script.Parent.Motion) :: any
local RivalDriver = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RivalDriver"))
local Wheels = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Models"):WaitForChild("Wheels"))

local player = Players.LocalPlayer

-- The Sundown Badlands' canyon rally runs on this too (client/DesertRally: IslandRaces.build with
-- shared/DesertRally and its names). cfg: the remote, boards folder, medals attribute, the Trials
-- route prefix, and which races offer AGAIN at their finish (they end at their own start line).
-- (Snowcrest Peaks' ice races, client/IceRaces: score counts a race scored in points, step(dt) each
-- frame from GO, returning the points so far; start and stop as a run goes on the line and ends.)
export type Score = { step: (dt: number) -> number, stop: () -> () }
export type Cfg = { remote: string, boards: string, attr: string, folder: string, route: string, label: string, again: ((id: string) -> boolean)?, score: ((race: any) -> Score)?, start: ((race: any) -> ())?, stop: (() -> ())? }
local ISLAND: Cfg = {
	remote = "IslandRace",
	boards = "IslandRaceBoards",
	attr = "IslandMedals",
	folder = "IslandRaces",
	route = "island",
	label = "IslandRaces",
	again = function(id: string): boolean
		return id ~= "ember"
	end,
}

-- The ghost rivals (a course with Races.ghostAt: the rally): one see-through car for each medal's
-- pace, tinted its colour, its driver's name over it, driving the stage with you from GO.
local GHOST_LEN, GHOST_WID = 1.12, 0.8 -- the Dust Devil's size in web units (ArcadeKit: 10 studs each)

local function build(Races: any, cfg: Cfg): any
	local Client = {}

	local function toast(text: string)
		local pg = player:FindFirstChild("PlayerGui")
		local hud = pg and pg:FindFirstChild("Cartopia")
		local root = hud and hud:FindFirstChild("Root")
		local list = root and root:FindFirstChild("Toasts")
		if not list then
			return
		end
		local t = Ui.toast(list, text, math.floor(os.clock() * 10) % 100000)
		task.delay(4, function()
			Motion.out(t)
		end)
	end

	local function sfx(name: string)
		pcall(function()
			local Sfx = require(script.Parent.Sounds.Sfx) :: any
			local f = Sfx[name]
			if type(f) == "function" then
				f()
			end
		end)
	end

	local function trials(e: { [string]: any })
		local ok, err = pcall(function()
			local T = require(script.Parent.Trials) :: any
			T._event(e)
		end)
		if not ok then
			warn(`{cfg.label}:`, err)
		end
	end

	local WHY_NO = {
		far = "🏁 Drive up to the start arch",
		race = "🏁 Finish your race first",
		car = "🏁 Can't start the race here",
		lava = "🌋 Closed while Mount Ember erupts",
		locked = if Races.LOCK_WORDS then `🏁 Win {string.lower(Races.LOCK_WORDS)} first` else "🏁 Win Silver on every stage first",
	}
	local WHY_CANCEL = {
		["false"] = "🏁 Wait for GO!",
		car = "🏁 Race off: you left your car",
		lost = "🏁 Race off: go through the gates",
		warp = "🏁 Race off",
		quit = "🏁 You left the race",
	}

	local remote: RemoteEvent? = nil
	local run: { id: string, goAt: number, went: boolean, ended: boolean?, flow: ((number, number) -> number)? }? = nil
	local score: Score? = nil -- a race scored in points, counting
	local points = 0
	local lastId: string? = nil

	local function start(id: string)
		if remote then
			remote:FireServer("start", id)
		end
	end

	-- (Driven through checkpoint i, as this device saw it: server/RacePasses.)
	local function pass(i: number, at: number)
		if remote then
			remote:FireServer("pass", i, at)
		end
	end

	local function quit()
		if remote then
			remote:FireServer("quit")
		end
	end

	local function nearArch(id: string): boolean
		local race = Races.get(id)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not race or not root then
			return false
		end
		local x, _, z = Races.arch(race)
		local p = root.Position
		return (p.X - x) ^ 2 + (p.Z - z) ^ 2 < (Races.REACH + 10) ^ 2
	end

	-- ---- The co-driver's calls ----------------------------------------------------------------------

	-- (A race with pace notes, shared/DesertRally.calls: client/PaceNotes stands each call's big
	-- arrow over the track before its bend.)
	local notes: any = nil
	local function clearNotes()
		if notes then
			notes.stop()
			notes = nil
		end
	end
	local function startNotes(race: any)
		clearNotes()
		if Races.calls then
			local ok, made = pcall(function()
				return (require(script.Parent.PaceNotes) :: any).new(Races.calls(race), Races.path(race))
			end)
			if ok then
				notes = made
			else
				warn(`{cfg.label} notes:`, made)
			end
		end
	end

	-- ---- The ghost rivals ------------------------------------------------------------------------------

	-- (A course with Races.rivals says who races each of its races: { key, name, color, secs, lane,
	-- solid }, solid ones being real drivers in painted cars, as on the Ice Oval. Else the three medals'.)
	local ghosts: { { model: Model, medal: any, secs: number, side: number, tag: BillboardGui?, speed: number?, body: any } } = {}
	local ghostRace: any = nil
	local GHOST_SIDE = { gold = -1, silver = 0, bronze = 1 } -- across the track, times ghostApart

	local function clearGhosts()
		clearNotes()
		for _, g in ghosts do
			g.model:Destroy()
		end
		table.clear(ghosts)
		ghostRace = nil
	end

	local function rivalsOf(race: any): { any }
		if Races.rivals then
			return Races.rivals(race)
		end
		-- (As wide apart as the track holds, a car's half width in from its edges.)
		local apart = if Races.half then math.clamp(Races.half(race) - 4, 4.5, 8) else 4.5
		local out = {}
		for _, medal in { "bronze", "silver", "gold" } do
			table.insert(out, { key = medal, name = Races.RIVALS[medal], color = Races.MEDAL_COLOR[medal], secs = race.times[medal], lane = GHOST_SIDE[medal] * apart })
		end
		return out
	end

	local function makeGhost(parent: Instance, who: any): Model?
		local made: Model? = nil
		local ok, err = pcall(function()
			local Kit = require(script.Parent.ArcadeKit) :: any
			local id = Races.ALL_GOLD.car
			local probe = Kit.library("Cars", id)
			if probe then
				probe:Destroy()
			end
			-- (The rivals drive the prize car; until its model is in the game, the Wraith stands in.)
			local glow = Color3.fromHex(who.color)
			local m = Kit.car({ model = if probe then id else "wraith", color = if who.solid then who.color else "#f4f4f0" }, GHOST_LEN, GHOST_WID, parent)
			local body: BasePart? = nil
			local biggest = 0
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") then
					d.Anchored = true
					d.CanCollide = false
					d.CanQuery = false
					d.CanTouch = false
					d.CastShadow = who.solid == true
					local size = d.Size.X * d.Size.Y * d.Size.Z
					if size > biggest then
						body, biggest = d, size
					end
					if who.solid then
						continue
					end
					if d:IsA("MeshPart") then
						d.TextureID = ""
					end
					-- (Not ForceField: a Highlight doesn't draw on it, and all that showed was faint lines.)
					d.Material = Enum.Material.SmoothPlastic
					d.MaterialVariant = ""
					d.Color = glow
					if d.Transparency < 1 then
						d.Transparency = 0
					end
				elseif not who.solid and ( d:IsA("Decal") or d:IsA("Texture") or d:IsA("SurfaceAppearance")) then
					d:Destroy()
				end
			end
			-- (No PrimaryPart: it would move the model's pivot from under the wheels to the body's middle,
			-- and the car drove half sunk in the track, Studio 2026-12-26.)
			if not who.solid then
				local hl = Instance.new("Highlight")
				hl.FillColor = glow
				hl.FillTransparency = 0.4
				hl.OutlineColor = glow
				hl.OutlineTransparency = 0
				hl.DepthMode = Enum.HighlightDepthMode.Occluded
				hl.Parent = m
			end
			-- Its driver's name over it, in the medal's colour.
			local _, size = m:GetBoundingBox()
			local tag = Instance.new("BillboardGui")
			tag.Name = "Rival"
			tag.Size = UDim2.fromOffset(220, 34)
			tag.StudsOffsetWorldSpace = Vector3.new(0, size.Y + 3, 0)
			tag.MaxDistance = 220
			tag.LightInfluence = 0
			tag.AlwaysOnTop = true -- (Or the start arch and its boards cut into the names.)
			tag.Adornee = body
			tag.Enabled = false -- (Till GO: on the line the names sat behind the countdown.)
			tag.Parent = m
			Ui.text({ Name = "Name", Text = string.upper(who.name), TextSize = 22, TextColor3 = glow, Stroke = 2.5, Size = UDim2.fromScale(1, 1), Parent = tag })
			m:PivotTo(CFrame.new(0, -1000, 0))
			made = m
		end)
		if not ok then
			warn(`{cfg.label} ghost:`, err)
		end
		return made
	end

	local function startGhosts(race: any)
		clearGhosts()
		if not Races.ghostAt then
			return
		end
		local folder = workspace:FindFirstChild(`{cfg.folder}Ghosts`) or Instance.new("Folder")
		folder.Name = `{cfg.folder}Ghosts`
		folder.Parent = workspace
		for _, who in rivalsOf(race) do
			local m = makeGhost(folder, who)
			if m then
				table.insert(ghosts, { model = m, medal = who.key, secs = who.secs, side = who.lane, tag = m:FindFirstChild("Rival") :: any, body = { pitch = 0, roll = 0 } })
			end
		end
		ghostRace = race
	end

	-- The rivals' names never over each other: seen in a line, each one that would cover another
	-- stands on top of it instead (SizeOffset counts in the tag's own height).
	local NAME_GAP = 200 -- how wide a name is, pixels
	local function spreadNames()
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end
		local taken: { Vector2 } = {}
		for _, g in ghosts do
			local tag = g.tag
			if not tag or not tag.Enabled or not tag.Adornee then
				continue
			end
			local over = (tag.Adornee :: BasePart).CFrame.Position + tag.StudsOffsetWorldSpace
			local at, seen = cam:WorldToScreenPoint(over)
			if not seen then
				continue
			end
			local tall = tag.Size.Y.Offset
			local y = at.Y
			local clear = false
			while not clear do
				clear = true
				for _, t in taken do
					if math.abs(t.X - at.X) < NAME_GAP and math.abs(t.Y - y) < tall then
						y = t.Y - tall
						clear = false
					end
				end
			end
			table.insert(taken, Vector2.new(at.X, y))
			tag.SizeOffset = Vector2.new(0, (at.Y - y) / tall)
		end
	end

	-- ---- The start lights ------------------------------------------------------------------------------

	-- The start arch's lamps (a rally's: DesertRally "StartLamp", four red and a green), left to
	-- right, found once the race is on: they light red one by one to GO, then only the green is lit,
	-- and a few seconds on they're all back as they stand.
	local LAMP_RED, LAMP_GREEN = Color3.fromHex("#ff3b2f"), Color3.fromHex("#3dff6a")
	local LAMP_OFF_RED, LAMP_OFF_GREEN = Color3.fromHex("#3d1512"), Color3.fromHex("#143d1f")
	local LAMPS_BACK = 4 -- seconds after GO
	local lamps: { BasePart } = {}
	local lampsLook: string? = nil -- what they show now
	local lampsLooked = 0 -- when they were last looked for

	local function findLamps(race: any)
		local world = workspace:FindFirstChild("Farmland")
		if not world then
			return
		end
		local x, y, z, yaw = Races.arch(race)
		local at = Vector3.new(x, y, z)
		local across = CFrame.Angles(0, yaw, 0).RightVector
		for _, m in world:GetChildren() do
			local one = m:FindFirstChild("StartLamp")
			if one and one:IsA("BasePart") and (one.CFrame.Position - at).Magnitude < 60 then
				for _, d in m:GetChildren() do
					if d.Name == "StartLamp" and d:IsA("BasePart") then
						table.insert(lamps, d)
					end
				end
			end
		end
		-- (The green one, last on the box, says which end is which.)
		table.sort(lamps, function(a, b)
			return a.CFrame.Position:Dot(across) < b.CFrame.Position:Dot(across)
		end)
		if lamps[1] and lamps[1].Color.G > lamps[1].Color.R then
			local n = #lamps
			for i = 1, n // 2 do
				lamps[i], lamps[n + 1 - i] = lamps[n + 1 - i], lamps[i]
			end
		end
	end

	-- secs: since GO, below 0 while it counts down; nil: as they stand.
	local function startLamps(race: any, secs: number?)
		if secs and race and #lamps == 0 and os.clock() - lampsLooked > 1 and secs < LAMPS_BACK then
			lampsLooked = os.clock()
			findLamps(race)
		end
		if #lamps == 0 then
			return
		end
		local reds = #lamps - 1
		local back = secs == nil or secs >= LAMPS_BACK
		local go = secs ~= nil and secs >= 0
		-- (One more red each second, all of them lit in the last.)
		local lit = if secs and secs < 0 then math.clamp(reds + 1 - math.ceil(-secs), 0, reds) else 0
		local look = if back then "back" elseif go then "go" else `{lit}`
		if look ~= lampsLook then
			lampsLook = look
			for i, l in lamps do
				if i > reds then
					l.Color = if back or go then LAMP_GREEN else LAMP_OFF_GREEN
				else
					l.Color = if back or i <= lit then LAMP_RED else LAMP_OFF_RED
				end
			end
		end
		if back then
			table.clear(lamps)
			lampsLook = nil
		end
	end

	-- Each ghost where its pace has it, secs after GO (at the start line before), pitched with the
	-- track, standing a little apart across it; gone a moment after it crosses the finish.
	local function moveGhosts(secs: number, dt: number)
		local race = ghostRace
		if not race then
			return
		end
		for _, g in ghosts do
			if g.tag then
				g.tag.Enabled = secs > 0.8
			end
			local x, y, z, dx, dz, done = Races.ghostAt(race, g.medal, secs)
			if done and secs > g.secs + 0.8 then
				g.model:PivotTo(CFrame.new(0, -1000, 0))
				continue
			end
			local x2, y2, z2
			if done then
				-- (Over the line: straight on, slowing, till it's gone.)
				local ex, ey, ez = Races.ghostAt(race, g.medal, g.secs - 0.1)
				local u = secs - g.secs
				local on = (u - u * u * 0.3) * 10
				local fx, fy, fz = x - ex, y - ey, z - ez
				x, y, z = x + fx * on, y + fy * on, z + fz * on
				x2, y2, z2 = x + fx, y + fy, z + fz
			else
				x2, y2, z2 = Races.ghostAt(race, g.medal, secs + 0.12)
			end
			local ax, ay, az = x2 - x, y2 - y, z2 - z
			if ax * ax + az * az < 0.04 then
				ax, ay, az = dx, 0, dz
			end
			-- (Across: the track's right-hand side, (dz, -dx).)
			local p = Vector3.new(x + dz * g.side, y, z - dx * g.side)
			-- (The body tips as it drives; its pull is how its speed has changed since the last frame.)
			local speed = if done then g.speed or 0 else math.sqrt(ax * ax + az * az) / 0.12
			local pull = if g.speed and dt > 0 and secs > 0.2 then (speed - g.speed) / dt else 0
			g.speed = speed
			RivalDriver.lean(g.body, math.atan2(az, ax), speed, pull, dt)
			local stand = CFrame.lookAt(p, p + Vector3.new(ax, ay, az)) * CFrame.Angles(g.body.pitch, 0, g.body.roll) * CFrame.Angles(0, math.pi, 0)
			g.model:PivotTo(stand)
			Wheels.roll(g.model, nil, stand, dt)
		end
		spreadNames()
	end

	local MEDAL_EMOJI = { gold = "🥇", silver = "🥈", bronze = "🥉" }

	-- The race run after `id` in a race of legs.
	local function nextLeg(id: string): string
		for _, r in Races.LIST do
			for i, leg in r.legs or {} do
				if leg == id and r.legs[i + 1] then
					return r.legs[i + 1]
				end
			end
		end
		return id
	end

	-- Your place among a loop's drivers and the lap you're on ("LAP 2/3   1ST"), from how far round each
	-- of you is (yours followed along the path, near where it last was: it passes itself every lap).
	local along = 1
	local ORDER = { "1ST", "2ND", "3RD", "4TH", "5TH", "6TH" }
	local function placeLine(race: any): string?
		local r = run
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not r or not root then
			return nil
		end
		local path = Races.path(race)
		local p = root.CFrame.Position
		local best, to = math.huge, along
		for i = math.max(1, along - 4), math.min(#path, along + 16) do
			local d = (path[i][1] - p.X) ^ 2 + (path[i][3] - p.Z) ^ 2
			if d < best then
				best, to = d, i
			end
		end
		along = to
		local s = path[to][6]
		local secs = workspace:GetServerTimeNow() - r.goAt
		local place = 1
		for _, g in ghosts do
			local _, _, _, _, _, done, at = Races.ghostAt(race, g.medal, secs)
			if done or at > s then
				place += 1
			end
		end
		local lap = math.clamp(math.floor(s / (path[#path][6] / race.laps)) + 1, 1, race.laps)
		return `{if lap == race.laps then "FINAL LAP" else `LAP {lap}/{race.laps}`}   {ORDER[place]}`
	end

	local function ended()
		run = nil
		along = 1
		if score then
			score.stop()
			score = nil
		end
		trials({ op = "stop" })
		clearGhosts()
		if cfg.stop then
			cfg.stop()
		end
	end

	local function onEvent(e: any)
		if type(e) ~= "table" then
			return
		end
		if e.op == "count" then
			local race = Races.get(e.id)
			if not race then
				return
			end
			run = { id = race.id, goAt = e.goAt, went = false }
			lastId = race.id
			points = 0
			-- Onto the start line, facing along the route, camera behind (client/CarDrive keeps its own
			-- heading, so the server's move alone would leave the car as it came: play-test 1).
			pcall(function()
				local character = player.Character
				local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if not root then
					return
				end
				local params = RaycastParams.new()
				params.FilterDescendantsInstances = { character }
				params.FilterType = Enum.RaycastFilterType.Exclude
				local hit = workspace:Raycast(root.Position, Vector3.new(0, -40, 0), params)
				local lift = if hit then root.Position.Y - hit.Position.Y else 3
				local x, y, z, dx, dz = Races.startSpot(race)
				local at = Vector3.new(x, y + lift + 0.3, z)
				require(script.Parent.CarDrive).place(CFrame.lookAt(at, at + Vector3.new(dx, 0, dz)))
			end)
			local marks = {}
			for _, c in Races.checkpoints(race) do
				table.insert(marks, { c[1], c[2], c[3], c[4], c[5] })
			end
			local called = Races.calls ~= nil and (Races.CALLED == nil or Races.CALLED[race.id] == true)
			local info: { [string]: any } = { name = race.name, color = race.color, quit = quit, notes = called, radius = race.radius, pass = pass, arched = true, half = if Races.half then Races.half(race) + 2.5 else nil }
			if race.points then
				-- (No rings to follow: the seconds left, and the points so far where the gates are counted.)
				info.secs = race.secs
				info.line = function(): string
					return `{Races.words(race, points)} POINTS`
				end
			elseif Races.rivals and race.laps > 1 then
				info.loop = race.laps
				-- (The map draws one lap, smooth.)
				local path = Races.path(race)
				info.outline = {}
				for i = 1, (#path - 1) // race.laps + 1, 4 do
					table.insert(info.outline, Vector3.new(path[i][1], 0, path[i][3]))
				end
				table.insert(info.outline, info.outline[1])
				info.line = function(): string?
					return placeLine(race)
				end
			elseif Races.rivals then
				-- (A winding track: the map draws its real line, and its poles show the way.)
				info.outline = {}
				local path = Races.path(race)
				for i = 1, #path, 3 do
					table.insert(info.outline, Vector3.new(path[i][1], 0, path[i][3]))
				end
				table.insert(info.outline, Vector3.new(path[#path][1], 0, path[#path][3]))
			end
			if e.leg then
				info.leg = `{e.leg}/{e.of}`
			end
			trials({ op = "count", route = `{cfg.route}{race.id}`, info = info, points = marks, goAt = e.goAt })
			if cfg.start then
				cfg.start(race)
			end
			startGhosts(race)
			startNotes(race)
			moveGhosts(0, 0)
		elseif e.op == "cp" then
			trials({ op = "cp", i = e.i })
		elseif e.op == "leg" then
			-- One of the Championship's races done: its medal, then the next one's line.
			local race = Races.get(e.id)
			ended()
			if race and e.medal and e.i < e.of then
				toast(`{MEDAL_EMOJI[e.medal]} {race.name}: {Races.MEDAL_NAME[e.medal]}! Next: {Races.get(nextLeg(e.id)).name}`)
				sfx("win")
			elseif race and not e.medal then
				toast(`🏁 {race.name}: no medal. The Championship needs one in every race!`)
			end
		elseif e.op == "done" then
			ended()
			sfx(if e.medal then "win" else "coin")
			pcall(function()
				if e.medal then
					local Juice = require(script.Parent.Juice) :: any
					Juice.confetti(nil, { count = if e.medal == "gold" then 40 else 24 })
				end
			end)
			local id = e.id
			pcall(function()
				local Popup = require(script.Parent.Popups.IslandRace) :: any
				-- (AGAIN only where it starts again: the loops end at their own start line.)
				e.races = Races
				Popup.result(e, if cfg.again and cfg.again(id) then function()
					if nearArch(id) then
						start(id)
					else
						toast(WHY_NO.far)
					end
				end else nil)
			end)
		elseif e.op == "cancel" then
			ended()
			toast(WHY_CANCEL[e.why] or WHY_CANCEL.warp)
			if e.why == "false" then
				sfx("error")
			end
		elseif e.op == "no" then
			toast(WHY_NO[e.why] or WHY_NO.car)
			sfx("error")
		end
	end

	local function openMenu(id: string)
		if run then
			return
		end
		local ok, err = pcall(function()
			local Hud = require(script.Parent:WaitForChild("Hud")) :: any
			Hud.open("islandRace", {
				id = id,
				medals = Races.decode(player:GetAttribute(cfg.attr)),
				races = Races,
				go = function()
					start(id)
				end,
			})
		end)
		if not ok then
			warn(`{cfg.label}:`, err)
		end
	end

	local function promptAt(folder: Instance, race: any, at: Vector3, key: Enum.KeyCode, reach: number, car: boolean): ProximityPrompt
		local p = Instance.new("Part")
		p.Name = "RacePrompt"
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Transparency = 1
		p.Size = Vector3.new(1, 1, 1)
		p.CFrame = CFrame.new(at)
		p.Parent = folder
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Race"
		prompt.ObjectText = race.name
		prompt.KeyboardKeyCode = key
		prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = reach
		prompt.RequiresLineOfSight = false
		prompt:SetAttribute("InCar", car)
		prompt.Triggered:Connect(function()
			openMenu(race.id)
		end)
		prompt.Parent = p
		return prompt
	end

	-- ---- The boards -----------------------------------------------------------------------------------

	local ROWS = 5
	local PPS = 40 -- the face's pixels a stud

	local function boardFace(folder: Instance, race: any): Frame
		local B = Races.BOARD
		local x, y, z, yaw = Races.board(race)
		-- (Its spot stands 0.6 up and Farmland sinks it 0.6: the face is at Races.board's height.)
		local part = Instance.new("Part")
		part.Name = `RaceBoard{race.id}`
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Transparency = 1
		part.Size = Vector3.new(B.w - 0.2, B.h - 0.2, 0.1)
		part.CFrame = CFrame.new(x, y, z) * CFrame.Angles(0, yaw, 0) * CFrame.new(0, 0, -0.08)
		part.Parent = folder
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Front
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = PPS
		gui.LightInfluence = 0
		gui.Brightness = 1.6
		gui.MaxDistance = 260
		gui.Parent = part
		local root = Ui.new("Frame", { Name = "Face", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = gui })
		return root
	end

	local function drawBoard(face: Frame, race: any, rows: { any })
		face:ClearAllChildren()
		local Medal = require(script.Parent.Popups.IslandRace) :: any
		local list = Ui.new("Frame", { Name = "Rows", Position = UDim2.fromOffset(18, 14), Size = UDim2.new(1, -36, 0, ROWS * 46), BackgroundTransparency = 1, Parent = face })
		for i = 1, ROWS do
			local r = rows[i]
			local y = (i - 1) * 46
			local c = if i == 1 then Color3.fromHex(Races.MEDAL_COLOR.gold) elseif i == 2 then Color3.fromHex(Races.MEDAL_COLOR.silver) elseif i == 3 then Color3.fromHex(Races.MEDAL_COLOR.bronze) else Ui.WHITE
			Ui.text({ Text = `{i}`, TextSize = 30, TextColor3 = c, Stroke = 2.5, Position = UDim2.fromOffset(0, y), Size = UDim2.fromOffset(40, 42), Parent = list })
			Ui.text({
				Text = if r then string.upper(tostring(r.name)) else "---",
				TextSize = 28,
				TextColor3 = if r then Ui.WHITE else Color3.fromHex("#a9bccd"),
				TextXAlignment = Enum.TextXAlignment.Left,
				TextTruncate = Enum.TextTruncate.AtEnd,
				Stroke = 2.5,
				Position = UDim2.fromOffset(52, y),
				Size = UDim2.new(1, -200, 0, 42),
				Parent = list,
			})
			if r then
				Ui.text({ Text = if Races.words then Races.words(race, r.ms) else Races.clock(r.ms), TextSize = 28, TextColor3 = c, TextXAlignment = Enum.TextXAlignment.Right, Stroke = 2.5, Position = UDim2.new(1, -150, 0, y), Size = UDim2.fromOffset(150, 42), Parent = list })
			end
		end
		-- The medal times along the bottom.
		local strip = Ui.new("Frame", {
			Name = "Medals",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -10),
			Size = UDim2.new(1, -24, 0, 72),
			BackgroundColor3 = Color3.fromHex("#0b1a29"),
			Parent = face,
		}, { Ui.corner(14) })
		for i, m in { "gold", "silver", "bronze" } do
			local cell = Ui.new("Frame", { Position = UDim2.new((i - 1) / 3, 0, 0, 0), Size = UDim2.new(1 / 3, 0, 1, 0), BackgroundTransparency = 1, Parent = strip })
			Medal.medal(cell, m, 36, UDim2.new(0.5, -36, 0.5, 0))
			Ui.text({
				Text = if Races.goal then Races.goal(race, m) else (Races.clock((race.times :: any)[m] * 1000):gsub("%.00$", "")),
				TextSize = 30,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextColor3 = Color3.fromHex(Races.MEDAL_COLOR[m]),
				Stroke = 2.5,
				Position = UDim2.new(0.5, -10, 0, 0),
				Size = UDim2.new(0.5, 10, 1, 0),
				Parent = cell,
			})
		end
	end

	local function watchBoard(folder: Instance, race: any)
		local face = boardFace(folder, race)
		local boards = ReplicatedStorage:WaitForChild(cfg.boards, 30)
		local value = boards and boards:WaitForChild(race.id, 30) :: StringValue?
		local function draw()
			local rows = {}
			if value then
				local ok, got = pcall(function()
					return HttpService:JSONDecode(value.Value)
				end)
				if ok and type(got) == "table" then
					rows = got
				end
			end
			local ok, err = pcall(drawBoard, face, race, rows)
			if not ok then
				warn(`{cfg.label} board:`, err)
			end
		end
		draw()
		if value then
			value.Changed:Connect(draw)
		end
	end

	-- ---- Start ----------------------------------------------------------------------------------------

	function Client.start()
		task.spawn(function()
			-- Only in the shared world (server/World sets its Reach).
			local world = workspace:WaitForChild("World", math.huge)
			while type(world:GetAttribute("Reach")) ~= "number" do
				task.wait(1)
			end
			local remotes = ReplicatedStorage:WaitForChild("Cartopia")
			remote = remotes:WaitForChild(cfg.remote, 60) :: RemoteEvent?
			if remote then
				remote.OnClientEvent:Connect(onEvent)
			end
			local folder = Instance.new("Folder")
			folder.Name = cfg.folder
			folder.Parent = workspace
			local prompts = {}
			for _, race in Races.LIST do
				local x, y, z = Races.arch(race)
				local sx, sy, sz = Races.startSpot(race)
				-- (From a car: over the start line's middle; on foot: there too, closer.)
				table.insert(prompts, promptAt(folder, race, Vector3.new((x + sx) / 2, (y + sy) / 2 + 4, (z + sz) / 2), Enum.KeyCode.F, Races.REACH, true))
				table.insert(prompts, promptAt(folder, race, Vector3.new(x, y + 4, z), Enum.KeyCode.E, 14, false))
				if Races.desk then
					-- (Somewhere else it can be entered from: the Glacier Rally's desk on the lake.)
					local dx, dy, dz = Races.desk(race)
					if dx then
						table.insert(prompts, promptAt(folder, race, Vector3.new(dx, dy + 4, dz), Enum.KeyCode.F, 26, true))
						table.insert(prompts, promptAt(folder, race, Vector3.new(dx, dy + 4, dz), Enum.KeyCode.E, 14, false))
					end
				end
				task.spawn(watchBoard, folder, race)
			end
			local function fit()
				local driving = player:GetAttribute("Driving") == true
				for _, p in prompts do
					p.Enabled = p:GetAttribute("InCar") == driving and run == nil
				end
			end
			player:GetAttributeChangedSignal("Driving"):Connect(fit)
			fit()
			-- GO on the server's clock (its countdown is drawn by client/Trials).
			RunService.Heartbeat:Connect(function(dt: number)
				local r = run
				if r and not r.went and workspace:GetServerTimeNow() >= r.goAt then
					r.went = true
					along = 1
					trials({ op = "go", startAt = r.goAt })
					local race = Races.get(r.id)
					if race and race.points and cfg.score then
						score = cfg.score(race)
					end
				end
				if r and r.went and score and not r.ended then
					local race = Races.get(r.id)
					if workspace:GetServerTimeNow() < r.goAt + race.secs then
						points = score.step(dt)
					else
						r.ended = true
						if remote then
							remote:FireServer("score", math.floor(points))
						end
					end
				end
				if r then
					startLamps(Races.get(r.id), workspace:GetServerTimeNow() - r.goAt)
				elseif #lamps > 0 then
					startLamps(nil, nil)
				end
				if r and ghostRace then
					local flow = r.flow or RivalDriver.clock()
					r.flow = flow
					moveGhosts(math.max(0, flow(workspace:GetServerTimeNow() - r.goAt, dt)), dt)
				end
				if r and notes then
					local character = player.Character
					local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
					if root then
						notes.step(root.Position)
					end
				end
				local want = run == nil
				for _, p in prompts do
					local on = p:GetAttribute("InCar") == (player:GetAttribute("Driving") == true) and want
					if p.Enabled ~= on then
						p.Enabled = on
					end
				end
			end)
		end)
	end

	-- (Previews and tests.)
	Client._event = onEvent
	Client._draw = drawBoard
	Client._last = function(): string?
		return lastId
	end
	Client._ghosts = function(): { any }
		return ghosts
	end
	Client._moveGhosts = moveGhosts
	Client._startLamps = startLamps
	Client._points = function(n: number)
		points = n
	end

	return Client
end

local Island = build(require(Shared:WaitForChild("IslandRaces")) :: any, ISLAND)
Island.build = build
return Island
