--!strict
-- Runs the hub's hourly events (shared/HubEvents has the timetable and the layout): the Car Meet
-- at the Meet Lot, the Grand Prix at the Cartopia Raceway (server/HubRace), and the Snowball
-- Fight in the hub's square. Every server keeps the same clock (UTC), so the same event is on
-- everywhere at once. Score and titles only: nothing pays money, gems or XP.
--
-- Players see what's on through Workspace's HubEvent attribute (JSON: id, phase, from, to,
-- nextId, nextAt, name, scores, votes, heat), and these through the HubEvent RemoteEvent
-- (ReplicatedStorage.Cartopia):
--   server -> client  { op = "toast", text }                   an announcement
--                     { op = "ball", id, p, v, t0, by, snow }  a ball thrown (p, v: { x, y, z })
--                     { op = "pop", id, at }                   a ball hit something
--                     { op = "splat", by }                     you were hit (by: their name)
--                     { op = "hit", name, score }              your ball hit someone
--   client -> server  ("throw", direction: Vector3)  ("go")   go to the event
-- The race itself talks through the time trials' Trial remote (client/Trials draws it).

local HubEvents = {}

-- raceway: server/Raceway.start's handle (to put a car on the raceway's grid, the podium);
-- circuit: server/HubCircuit.start's (the same at the Hub Circuit).
function HubEvents.start(remotes: Instance, world: Instance, pitch: number, season: string?, busy: (userId: number) -> boolean, raceway: any?, circuit: any?)
	local Players = game:GetService("Players")
	local RunService = game:GetService("RunService")
	local HttpService = game:GetService("HttpService")
	local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
	local QuestHooks = require(script.Parent.QuestHooks) :: any
	local BuildVotes = require(script.Parent.BuildVotes) :: any
	local CustomCars = require(Shared:WaitForChild("CustomCars")) :: any
	local W = require(Shared:WaitForChild("Workshop")) :: any
	local RacewayShared = require(Shared:WaitForChild("Raceway")) :: any
	-- Taking part in an event counts once per event per hour for the world quests
	-- (shared/WorldQuests "Join # hourly Hub events").
	local joinedAt: { [string]: boolean } = {}
	local function joined(player: Player, kind: string)
		local key = `{player.UserId}:{kind}:{math.floor(os.time() / 3600)}`
		if joinedAt[key] then
			return
		end
		joinedAt[key] = true
		QuestHooks.count(player.UserId, "hubEvents", 1)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		local prefix = `{player.UserId}:`
		for k in joinedAt do
			if string.sub(k, 1, #prefix) == prefix then
				joinedAt[k] = nil
			end
		end
	end)
	local Ev = require(Shared:WaitForChild("HubEvents")) :: any
	local HubRace = require(script.Parent.HubRace) :: any

	local remote = Instance.new("RemoteEvent")
	remote.Name = "HubEvent"
	remote.Parent = remotes
	local trial = remotes:WaitForChild("Trial", 30) :: RemoteEvent?

	local roadTop = world:GetAttribute("RoadTop")
	local road = if type(roadTop) == "number" then roadTop else -0.5
	local LAWN_TOP = 0.5 -- server/World's lawn (GROUND_TOP + 1.4)
	local fightName, fightIcon = Ev.fight(season)
	local snowy = season == "winter"

	local function now(): number
		return workspace:GetServerTimeNow()
	end
	-- nextOf: an event id; each client adds its next start on the player's own clock.
	local function toastAll(text: string, nextOf: string?)
		remote:FireAllClients({ op = "toast", text = text, nextOf = nextOf })
	end

	-- ---------- Titles over the winners' heads ----------
	local titles: { [number]: { text: string, kind: string } } = {}
	local function showTitle(player: Player)
		local character = player.Character
		local head = character and character:FindFirstChild("Head")
		if not head then
			return
		end
		local old = head:FindFirstChild("HubTitle")
		if old then
			old:Destroy()
		end
		local t = titles[player.UserId]
		player:SetAttribute("HubTitle", if t then t.text else nil)
		if not t then
			return
		end
		local gui = Instance.new("BillboardGui")
		gui.Name = "HubTitle"
		-- Size, height and distance come from HeadTitles.stack below.
		gui.LightInfluence = 0
		local label = Instance.new("TextLabel") -- signtext: floats (no board to sit in)
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.Font = Enum.Font.LuckiestGuy
		label.TextScaled = true
		label.Text = t.text
		label.TextColor3 = Color3.fromHex("#ff7ad9")
		label.TextStrokeColor3 = Color3.fromHex("#3a0d2e")
		label.TextStrokeTransparency = 0
		label.Parent = gui
		gui.Parent = head
		local ok, HeadTitles = pcall(function()
			return require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("HeadTitles")) :: any
		end)
		if ok then
			HeadTitles.stack(head)
		end
	end
	local function setTitle(player: Player, kind: string, text: string)
		titles[player.UserId] = { text = text, kind = kind }
		showTitle(player)
	end
	local function clearTitles(kind: string)
		for id, t in titles do
			if t.kind == kind then
				titles[id] = nil
				local p = Players:GetPlayerByUserId(id)
				if p then
					showTitle(p)
				end
			end
		end
	end
	local function watch(player: Player)
		player.CharacterAdded:Connect(function(character)
			character:WaitForChild("Head", 10)
			showTitle(player)
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, p in Players:GetPlayers() do
		watch(p)
	end

	-- ---------- Where each player is ----------
	local function rootOf(player: Player): BasePart?
		local character = player.Character
		return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	end
	local function driving(player: Player): boolean
		return player:GetAttribute("Driving") == true
	end
	local function flatSpeed(root: BasePart): number
		local v = root.AssemblyLinearVelocity
		return Vector3.new(v.X, 0, v.Z).Magnitude
	end

	-- ---------- The Car Meet ----------
	local lot = world:FindFirstChild("MeetLot")
	local bays: { [number]: { owner: number?, name: string?, at: number, post: BasePart?, prompt: ProximityPrompt?, label: TextLabel?, model: string? } } = {}
	local votes: { [number]: number } = {} -- voter -> the owner they voted for
	local meetOn = false
	for i = 1, Ev.BAYS do
		bays[i] = { at = 0 }
	end
	if lot then
		for _, post in lot:GetChildren() do
			local i = post:GetAttribute("Bay")
			if post:IsA("BasePart") and type(i) == "number" and bays[i] then
				local b = bays[i]
				b.post = post
				local gui = Instance.new("BillboardGui")
				gui.Name = "BayCard"
				gui.Size = UDim2.fromOffset(170, 46)
				gui.StudsOffset = Vector3.new(0, 13, 0)
				gui.MaxDistance = 220
				gui.LightInfluence = 0
				gui.Enabled = false
				local label = Instance.new("TextLabel") -- signtext: floats (no board to sit in)
				label.BackgroundTransparency = 1
				label.Text = "" -- filled in when a car parks here (never Roblox's "Label")
				label.Size = UDim2.fromScale(1, 1)
				label.Font = Enum.Font.LuckiestGuy
				label.TextScaled = true
				label.TextColor3 = Color3.new(1, 1, 1)
				label.TextStrokeColor3 = Color3.fromHex("#14213d")
				label.TextStrokeTransparency = 0
				label.Parent = gui
				gui.Parent = post
				b.label = label
				local prompt = Instance.new("ProximityPrompt")
				prompt.Name = "Vote"
				prompt.ActionText = "Vote ❤"
				prompt.ObjectText = `Bay {i}`
				prompt.KeyboardKeyCode = Enum.KeyCode.E
				prompt.HoldDuration = 0
				prompt.MaxActivationDistance = 16
				prompt.RequiresLineOfSight = false
				prompt.Enabled = false
				prompt.Parent = post
				b.prompt = prompt
				prompt.Triggered:Connect(function(voter: Player)
					if not meetOn or not b.owner or b.owner == voter.UserId then
						return
					end
					if votes[voter.UserId] ~= b.owner then
						QuestHooks.count(voter.UserId, "meetVotes", 1)
					end
					votes[voter.UserId] = b.owner
					remote:FireClient(voter, { op = "toast", text = `❤ You voted for {b.name}'s car!` })
				end)
			end
		end
	end
	local function tally(): { [number]: number }
		local n: { [number]: number } = {}
		for voter, owner in votes do
			if Players:GetPlayerByUserId(voter) then
				n[owner] = (n[owner] or 0) + 1
			end
		end
		return n
	end
	local function showBays()
		local n = tally()
		for i, b in bays do
			if b.label then
				b.label.Parent.Enabled = meetOn
				-- A car built at Sparkplug Customs shows its own name and number, and who built it.
				local built = if b.owner and b.model then CustomCars.build(b.model) else nil
				;(b.label.Parent :: BillboardGui).Size = if built then UDim2.fromOffset(230, 66) else UDim2.fromOffset(170, 46)
				b.label.Text = if built then `{string.upper(built.name)} {W.number(built.serial)}\nby {b.name}  ❤ {n[b.owner :: number] or 0}`
					elseif b.owner then `{b.name}  ❤ {n[b.owner] or 0}`
					else `Bay {i}: park here!`
			end
			if b.prompt then
				b.prompt.Enabled = meetOn and b.owner ~= nil
				b.prompt.ObjectText = if b.owner then `{b.name}'s car` else `Bay {i}`
			end
		end
	end
	local function bayOf(userId: number): number?
		for i, b in bays do
			if b.owner == userId then
				return i
			end
		end
		return nil
	end
	local function meetTick()
		for _, player in Players:GetPlayers() do
			local root = rootOf(player)
			local mine = bayOf(player.UserId)
			if not root then
				continue
			end
			local p = root.Position
			local here = Ev.bayAt(p.X, p.Z)
			if driving(player) then
				if mine and here ~= mine then
					bays[mine].owner = nil
					mine = nil
				end
				if not mine and here and not bays[here].owner and flatSpeed(root) < 4 then
					bays[here].owner, bays[here].name, bays[here].at = player.UserId, player.DisplayName, now()
					local car = player.Character and player.Character:FindFirstChild("Car")
					local model = car and car:GetAttribute("Model")
					bays[here].model = if type(model) == "string" then model else nil
					joined(player, "meet")
					remote:FireClient(player, { op = "toast", text = `🚗 You're in bay {here}! Hop out and vote for the other cars.` })
				end
			elseif mine then
				local bx, bz = Ev.bay(mine)
				if (p.X - bx) ^ 2 + (p.Z - bz) ^ 2 > 160 ^ 2 then
					bays[mine].owner = nil
				end
			end
		end
		for _, b in bays do
			if b.owner and not Players:GetPlayerByUserId(b.owner) then
				b.owner = nil
			end
		end
		showBays()
	end
	local plinthText: TextLabel? = nil
	if lot then
		local plinth = lot:FindFirstChild("BestPlinth")
		local g = plinth and plinth:FindFirstChildOfClass("SurfaceGui")
		plinthText = g and g:FindFirstChild("Text") :: TextLabel?
	end
	local function meetStart()
		meetOn = true
		votes = {}
		clearTitles("meet")
		for _, b in bays do
			b.owner = nil
		end
		showBays()
	end
	local function meetEnd()
		local n = tally()
		local scores: { [number]: number } = {}
		local order: { [number]: number } = {}
		for _, b in bays do
			if b.owner then
				scores[b.owner] = n[b.owner] or 0
				order[b.owner] = b.at
			end
		end
		-- Each custom build's ❤ count toward the Build Wall and Build of the Week (server/BuildVotes).
		for _, b in bays do
			if b.owner and b.model and (n[b.owner] or 0) > 0 then
				pcall(BuildVotes.add, b.model, n[b.owner], b.owner, b.name or "")
			end
		end
		local rows = Ev.rank(scores, order)
		local top = rows[1]
		local winner = top and top.score > 0 and Players:GetPlayerByUserId(top.id)
		if winner then
			setTitle(winner, "meet", "🚗 Best in Show")
			toastAll(`🏆 Best in Show: {winner.DisplayName}'s car with {top.score} ❤!`)
			if plinthText then
				plinthText.Text = `BEST IN SHOW: {string.upper(winner.DisplayName)}`
			end
		else
			toastAll("🚗 The Car Meet is over.", "meet")
		end
		meetOn = false
		for _, b in bays do
			b.owner = nil
		end
		showBays()
	end

	-- ---------- The Grand Prix (at the Cartopia Raceway and the Hub Circuit) ----------
	-- Each track has its own grid, heats and start lights (Ev.VENUES); both open while the event's
	-- on and players pick one (client/GpPick). Same title for either winner.
	local OFF, RED, GREEN, AMBER = Color3.fromHex("#3a0d12"), Color3.fromHex("#ff2a3a"), Color3.fromHex("#3dff6a"), Color3.fromHex("#ffb020")
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { world, workspace.Terrain }
	type Venue = { key: string, name: string, race: any, lights: { { part: BasePart, i: number } }, api: any?, announced: boolean, counted: number? }
	local venues: { Venue } = {}
	for _, v in Ev.VENUES do
		local r = HubRace.new(v.route, pitch, v.onGrid)
		local key = v.key
		r:setHeights(function(x: number, z: number): number
			-- (At the raceway, downtown: its floor, the client's own ground there.)
			if key == "raceway" then
				return RacewayShared.FLOOR_Y
			end
			local hit = workspace:Raycast(Vector3.new(x, 600, z), Vector3.new(0, -1200, 0), params)
			return if hit then hit.Position.Y else road
		end)
		-- The track's start gantry (server/Raceway.build, shared/HubCircuit.build): Light1..5 face
		-- the grid, LightB1..5 the other way. (Two lamps to a light.)
		local folder = if key == "raceway" then world:FindFirstChild("Raceway") else world:FindFirstChild("HubCircuit", true)
		local arch = folder and folder:FindFirstChild("Gantry")
		local lights: { { part: BasePart, i: number } } = {}
		if arch then
			for _, l in arch:GetChildren() do
				local i = tonumber(string.match(l.Name, "^LightB?(%d)$"))
				if i and l:IsA("BasePart") then
					table.insert(lights, { part = l, i = i })
				end
			end
		end
		table.insert(venues, { key = key, name = v.name, race = r, lights = lights, api = if key == "raceway" then raceway else circuit, announced = false, counted = nil })
	end
	local function venueOf(key: any): Venue
		for _, v in venues do
			if v.key == key then
				return v
			end
		end
		return venues[1]
	end
	-- Whether a player is racing in either Grand Prix.
	local function racingAny(userId: number): boolean
		for _, v in venues do
			if v.race:running(userId) then
				return true
			end
		end
		return false
	end
	-- Waiting for a car: amber lights sweep slowly along, so the arch reads as "on". Counting
	-- down: steady amber, then red one by one over the last five seconds. GO: green.
	local function setLights(v: Venue, t: number)
		local race = v.race
		local heat = race.heat
		for _, l in v.lights do
			local c = OFF
			if heat then
				local goAt = heat.goAt
				if not goAt then
					if race:gridOpen(t) then
						c = if math.floor(t * 2) % 5 + 1 == l.i then AMBER else OFF
					end
				else
					local left = goAt - t
					if left <= 0 and left > -4 then
						c = GREEN
					elseif left > 5 then
						c = AMBER
					elseif left > 0 then
						c = if l.i <= 5 - math.floor(left) then RED else OFF
					end
				end
			end
			if l.part.Color ~= c then
				l.part.Color = c
			end
		end
	end
	local function sendRace(player: Player, events: { any })
		if not trial then
			return
		end
		for _, e in events do
			if e.op == "count" then
				joined(player, "gp")
			elseif e.op == "done" and e.race then
				-- A Grand Prix finished (shared/EventDefs, Inferno Rush).
				QuestHooks.count(player.UserId, "hubGP", 1)
			end
			trial:FireClient(player, e)
		end
	end
	local function sendRaceAll(out: { [number]: { any } })
		for id, events in out do
			local p = Players:GetPlayerByUserId(id)
			if p then
				sendRace(p, events)
			end
		end
	end
	local raceTo: number? = nil -- while the event's on: when it ends
	local function heatOver(v: Venue)
		local race = v.race
		local first = race.finished[1]
		if first and not v.announced then
			v.announced = true
			-- Everyone who finished counts it for their crew as a race; the winner as a race won.
			for i, f in race.finished do
				QuestHooks.crewAct(f.id, "gp", i == 1)
			end
			QuestHooks.crewNews(first.id, "🏁", "won the Grand Prix")
			local p = Players:GetPlayerByUserId(first.id)
			if p then
				setTitle(p, "race", "🏁 Grand Prix Winner")
			end
			toastAll(`🏁 {first.name} wins the Grand Prix at the {v.name}!`)
			local folder = v.api and v.api.folder
			if folder then
				local names = {}
				for i = 1, 3 do
					local f = race.finished[i]
					names[i] = if f then string.upper(f.name) else ""
				end
				pcall(function()
					(require(script.Parent.Raceway) :: any).showPodium(folder, names)
				end)
			end
		end
	end
	-- A fresh grid, waiting for its first car (while the event's on).
	local function openGrid(v: Venue, t: number)
		v.announced = false
		if raceTo and t < raceTo then
			sendRaceAll(v.race:open({ start = t, closeAt = raceTo }))
		else
			sendRaceAll(v.race:close("time"))
		end
	end
	local function raceStart(from: number, to: number)
		clearTitles("race")
		raceTo = to
		for _, v in venues do
			openGrid(v, from)
		end
		toastAll("🏁 The Grand Prix is on at the Cartopia Raceway and the Hub Circuit! Tap the event to pick a track.")
	end
	local function raceTick(v: Venue, t: number)
		local race = v.race
		local heat = race.heat
		if not heat then
			return
		end
		-- A race that's run its time, or that everyone's finished or left: the grid opens again.
		if heat.stop and t >= heat.stop then
			heatOver(v)
			openGrid(v, t)
			return
		end
		if heat.goAt and t > heat.goAt and next(race.racers) == nil then
			heatOver(v)
			openGrid(v, t)
			return
		end
		-- Past the event's end, no car on the grid: done.
		if not heat.goAt and not race:gridOpen(t) then
			race:close("time")
			return
		end
		local day = tostring(math.floor(t / 86400))
		for _, player in Players:GetPlayers() do
			local root = rootOf(player)
			if not root then
				if race:running(player.UserId) then
					sendRace(player, race:tick(player.UserId, player.DisplayName, 0, 0, 0, false, t, day))
				end
				continue
			end
			if not race:running(player.UserId) and (busy(player.UserId) or racingAny(player.UserId)) then
				continue
			end
			local p = root.Position
			sendRace(player, race:tick(player.UserId, player.DisplayName, p.X, p.Z, flatSpeed(root), driving(player), t, day))
		end
		-- The first car's started a countdown: everyone hears so they can join.
		local h = race.heat
		if h and h.goAt and v.counted ~= h.start then
			v.counted = h.start
			toastAll(`🏁 The Grand Prix at the {v.name} starts in {HubRace.COUNT} seconds! Tap the event to get on a grid.`)
		end
	end
	-- The event's over: no new races, but one already off finishes (raceTick runs it out).
	local function raceEnd()
		raceTo = nil
		for _, v in venues do
			if not v.race:racing(now()) then
				heatOver(v)
				sendRaceAll(v.race:close("time"))
			end
		end
	end
	if trial then
		trial.OnServerEvent:Connect(function(player: Player, op: any, i: any, at: any)
			if op == "pass" then
				for _, v in venues do
					v.race:pass(player.UserId, i, at, now()) -- (server/RacePasses; nothing if they're not in it)
				end
			elseif op == "quit" then
				for _, v in venues do
					if v.race:running(player.UserId) then
						sendRace(player, v.race:quit(player.UserId))
					end
				end
			end
		end)
	end

	-- ---------- The snowball fight ----------
	local forts: Instance? = nil
	local fightOn = false
	local hits: { [number]: number } = {}
	local firstHit: { [number]: number } = {}
	local lastThrow: { [number]: number } = {}
	type Ball = { id: number, by: Player, p0: { number }, v: { number }, t0: number, last: Vector3 }
	local balls: { Ball } = {}
	local seq = 0
	local function fightStart()
		fightOn = true
		hits, firstHit = {}, {}
		clearTitles("snow")
		if forts then
			forts:Destroy()
		end
		local hub = world:FindFirstChild("Hub")
		local ok, m = pcall(Ev.buildForts, hub or world, LAWN_TOP, season)
		forts = if ok then m else nil
	end
	local function fightEnd()
		fightOn = false
		balls = {}
		if forts then
			forts:Destroy()
			forts = nil
		end
		local rows = Ev.rank(hits, firstHit)
		local top = rows[1]
		local winner = top and Players:GetPlayerByUserId(top.id)
		if winner then
			setTitle(winner, "snow", if snowy then "❄️ Snow Champ" else "🎈 Splash Champ")
			toastAll(`{fightIcon} {winner.DisplayName} wins the {fightName} with {top.score} hits!`)
		else
			toastAll(`{fightIcon} The {fightName} is over.`, "snow")
		end
	end
	local function canFight(player: Player): BasePart?
		local root = rootOf(player)
		if not root or driving(player) or not Ev.inArena(root.Position.X, root.Position.Z) then
			return nil
		end
		return root
	end
	local ballParams = RaycastParams.new()
	ballParams.FilterType = Enum.RaycastFilterType.Exclude
	local function stepBalls(t: number)
		local keep = {}
		for _, b in balls do
			local age = t - b.t0
			local x, y, z = Ev.ballAt(b.p0, b.v, age)
			local pos = Vector3.new(x, y, z)
			local done = age > Ev.THROW.life or y < -20
			if not done then
				ballParams.FilterDescendantsInstances = { b.by.Character :: any }
				local hit = workspace:Raycast(b.last, pos - b.last, ballParams)
				if hit then
					done = true
					local model = hit.Instance:FindFirstAncestorOfClass("Model")
					local target = model and Players:GetPlayerFromCharacter(model)
					if target and target ~= b.by and canFight(target) and b.by.Parent then
						hits[b.by.UserId] = (hits[b.by.UserId] or 0) + 1
						QuestHooks.count(b.by.UserId, "snowHits", 1)
						firstHit[b.by.UserId] = firstHit[b.by.UserId] or t
						remote:FireClient(target, { op = "splat", by = b.by.DisplayName })
						remote:FireClient(b.by, { op = "hit", name = target.DisplayName, score = hits[b.by.UserId] })
					end
					remote:FireAllClients({ op = "pop", id = b.id, at = { hit.Position.X, hit.Position.Y, hit.Position.Z } })
				end
			end
			b.last = pos
			if not done then
				table.insert(keep, b)
			end
		end
		balls = keep
	end

	-- ---------- Requests ----------
	remote.OnServerEvent:Connect(function(player: Player, op: any, arg: any)
		if op == "throw" then
			if not fightOn or typeof(arg) ~= "Vector3" then
				return
			end
			local root = canFight(player)
			local t = now()
			if not root or t - (lastThrow[player.UserId] or 0) < Ev.THROW.every then
				return
			end
			lastThrow[player.UserId] = t
			joined(player, "snow")
			local dir = arg :: Vector3
			if dir.Magnitude < 1e-3 or dir.Magnitude ~= dir.Magnitude then
				return
			end
			dir = dir.Unit
			local head = player.Character and player.Character:FindFirstChild("Head") :: BasePart?
			local from = (if head then head.Position else root.Position + Vector3.new(0, 1.5, 0)) + Vector3.new(dir.X, 0, dir.Z) * 2.5
			local vx, vy, vz = Ev.throwVelocity(dir.X, dir.Y, dir.Z)
			seq += 1
			local b = { id = seq, by = player, p0 = { from.X, from.Y, from.Z }, v = { vx, vy, vz }, t0 = t, last = from }
			table.insert(balls, b)
			remote:FireAllClients({ op = "ball", id = b.id, p = b.p0, v = b.v, t0 = t, by = player.UserId, snow = snowy })
		elseif op == "go" then
			local s = Ev.state(now())
			local root = rootOf(player)
			if not s.id or not root then
				return
			end
			local cf: CFrame
			if s.id == "meet" then
				local L = Ev.LOT
				local at = Vector3.new(L.x, 0, L.z) + Vector3.new(-1, 0, -1).Unit * (L.r + 40)
				cf = CFrame.lookAt(at + Vector3.new(0, 5, 0), Vector3.new(L.x, 5, L.z))
			elseif s.id == "race" then
				-- Onto a free slot on the grid of the track they picked (client/GpPick: "raceway"
				-- or "hub"), in their car (its pit lane before it's on).
				local api = venueOf(arg).api
				if api then
					if s.phase == "live" then
						api.grid(player)
					else
						api.travel(player)
					end
				end
				return
			else
				cf = CFrame.lookAt(Vector3.new(0, 5, 110), Vector3.new(0, 5, 0))
			end
			player.Character:PivotTo(cf)
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		for _, v in venues do
			v.race:leave(player.UserId)
		end
		votes[player.UserId] = nil
		lastThrow[player.UserId] = nil
		titles[player.UserId] = nil
	end)

	-- ---------- The clock ----------
	local current: string? = nil -- the event running here
	local shown = ""
	local acc, slow = 0, 0
	RunService.Heartbeat:Connect(function(dt: number)
		local t = now()
		if fightOn and #balls > 0 then
			stepBalls(t)
		end
		acc += dt
		if acc < 0.1 then
			return
		end
		acc = 0
		local s = Ev.state(t)
		local live = if s.phase == "live" then s.id else nil
		if live ~= current then
			-- The old one ends, the new one starts.
			if current == "meet" then
				meetEnd()
			elseif current == "race" then
				raceEnd()
			elseif current == "snow" then
				fightEnd()
			end
			current = live
			if live == "meet" then
				meetStart()
				toastAll("🚗 The Car Meet is on! Park in a bay at the Meet Lot and vote for the best car.")
			elseif live == "race" then
				raceStart(s.from, s.to)
			elseif live == "snow" then
				fightStart()
				toastAll(`{fightIcon} The {fightName} is on in the Hub! Click, tap or press F to throw.`)
			end
		end
		for _, v in venues do
			if v.race.heat then
				raceTick(v, t)
			end
			setLights(v, t)
		end
		slow += 0.1
		if slow < 0.5 then
			return
		end
		slow = 0
		if current == "meet" then
			meetTick()
		end
		-- What the clients show.
		local info: { [string]: any } = { id = s.id, phase = s.phase, from = s.from, to = s.to, nextId = s.nextId, nextAt = s.nextAt, fight = fightName, icon = fightIcon }
		if current == "snow" then
			local rows = Ev.rank(hits, firstHit)
			local top = {}
			for i, r in rows do
				if i > 3 then
					break
				end
				local p = Players:GetPlayerByUserId(r.id)
				table.insert(top, { n = if p then p.DisplayName else "?", s = r.score })
			end
			info.scores = top
		elseif current == "race" then
			-- Each track's heat (goAt/stop are missing while its grid waits for its first car); the
			-- raceway's is also info.heat.
			local heats = {}
			for _, v in venues do
				local race = v.race
				if race.heat then
					heats[v.key] = { goAt = race.heat.goAt, stop = race.heat.stop, n = race:count(), open = race:gridOpen(t) }
				end
			end
			info.heats = heats
			info.heat = heats.raceway
		elseif current == "meet" then
			local n = 0
			for _, b in bays do
				if b.owner then
					n += 1
				end
			end
			info.cars = n
		end
		local json = HttpService:JSONEncode(info)
		if json ~= shown then
			shown = json
			workspace:SetAttribute("HubEvent", json)
		end
	end)
	-- Whether a player is in a Grand Prix race now (server/Raceway leaves their lap timing off).
	return {
		running = function(userId: number): boolean
			return racingAny(userId)
		end,
	}
end

return HubEvents
