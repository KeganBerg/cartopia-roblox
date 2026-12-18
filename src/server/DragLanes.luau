--!strict
-- Racing on the Cartopia Dragway (shared/Dragway): drive into a lane's stopping box at the start
-- line and stop, and the strip starts a race for you.
--   - Two players, one in each lane: a live drag race between them (server/Duels.start, the race
--     mode "live"), the same race and prize as a live race from the Race menu.
--   - One player alone: after SOLO_WAIT seconds with the other lane still empty, this week's Time
--     Trial (the race mode "trial", run on the strip), the same run, board and prizes as the Race
--     menu's.
-- Each game then draws the race on the strip itself (client/DragStrip, extra.dragway) and moves its
-- real car down its lane, so everyone watching from the grandstand sees it. After a race a car has
-- to leave the box before it can start another, so nobody is thrown into a second race by sitting
-- still.
--
-- step is pure (plain Luau tests drive it); start hooks it up in the game.

local Dragway = (if (getfenv(1) :: any).game
	then require((game :: any):GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Dragway"))
	else (require :: any)("../shared/Dragway")) :: any

local DragLanes = {}
DragLanes.__index = DragLanes

DragLanes.SETTLE = 0.6 -- seconds stopped in a box before the car counts as in it
DragLanes.SOLO_WAIT = 5 -- seconds a lone car waits for someone to pull up beside it
DragLanes.STOPPED = 3 -- studs a second: slower than this is stopped

export type Car = { id: number, x: number, z: number, speed: number, driving: boolean, busy: boolean }
-- One event for one player's game: "wait" (left: seconds to the solo run), "solo" (start the
-- trial in `lane`), "duel" (a live race was started; Duels' own "go" follows), "used" (drive out
-- and back in to race again), "clear" (out of the box).
export type Event = { op: string, lane: number?, left: number? }

type Seat = { lane: number, since: number, used: boolean, told: string }

export type DragLanes = typeof(setmetatable({} :: { seats: { [number]: Seat } }, DragLanes))

function DragLanes.new(): DragLanes
	return setmetatable({ seats = {} }, DragLanes)
end

-- One tick: where every car is. duel(a, b, lanes) starts a live race and says whether it did.
-- Returns the events to send, by player.
function DragLanes.step(self: DragLanes, cars: { Car }, now: number, duel: (a: number, b: number, lanes: { [number]: number }) -> boolean): { [number]: { Event } }
	local out: { [number]: { Event } } = {}
	local function send(id: number, e: Event)
		local list = out[id]
		if not list then
			list = {}
			out[id] = list
		end
		table.insert(list, e)
	end
	local seen: { [number]: boolean } = {}
	-- Who is ready in each lane: in the box, stopped long enough, not used, not racing.
	local ready: { [number]: number } = {}
	for _, c in cars do
		local lane = if c.driving then Dragway.boxAt(c.x, c.z) else nil
		local seat = self.seats[c.id]
		if not lane then
			continue
		end
		seen[c.id] = true
		if not seat or seat.lane ~= lane then
			-- Into a box (or across into the other one): a fresh seat, unless it was spent here.
			seat = { lane = lane, since = now, used = seat ~= nil and seat.used, told = "" }
			self.seats[c.id] = seat
		end
		local s = seat :: Seat
		if c.speed > DragLanes.STOPPED or c.busy then
			-- Rolling (or in another race): the wait starts again once stopped.
			s.since = now
			continue
		end
		if s.used then
			if s.told ~= "used" then
				s.told = "used"
				send(c.id, { op = "used", lane = lane })
			end
			continue
		end
		if now - s.since >= DragLanes.SETTLE and ready[lane] == nil then
			ready[lane] = c.id
		end
	end
	-- Out of the box: the seat goes, so the next stop can race again.
	for id, s in self.seats do
		if not seen[id] then
			self.seats[id] = nil
			if s.told ~= "" then
				send(id, { op = "clear" })
			end
		end
	end
	local a, b = ready[1], ready[2]
	if a and b and a ~= b then
		if duel(a, b, { [a] = 1, [b] = 2 }) then
			for _, id in { a, b } do
				local s = self.seats[id]
				s.used, s.told = true, "duel"
				send(id, { op = "duel", lane = s.lane })
			end
			return out
		end
	end
	-- A lone car: count down to its solo run.
	for lane = 1, 2 do
		local id = ready[lane]
		if not id then
			continue
		end
		local s = self.seats[id]
		local left = DragLanes.SOLO_WAIT - (now - s.since - DragLanes.SETTLE)
		if left <= 0 then
			s.used, s.told = true, "solo"
			send(id, { op = "solo", lane = lane })
		else
			local n = math.ceil(left)
			local key = `wait{n}`
			if s.told ~= key then
				s.told = key
				send(id, { op = "wait", lane = lane, left = n })
			end
		end
	end
	return out
end

-- A player left the server.
function DragLanes.leave(self: DragLanes, userId: number)
	self.seats[userId] = nil
end

-- ---------------------------------------------------------------------------------------------
-- In the game.

local function board(world: Instance, lane: number): Instance?
	local dragway = world:FindFirstChild("Dragway")
	local gantry = dragway and dragway:FindFirstChild("FinishGantry")
	local b = gantry and gantry:FindFirstChild(`Board{lane}`)
	return b and b:FindFirstChild("Times")
end

local function setText(gui: Instance?, name: string, text: string)
	local t = gui and gui:FindFirstChild(name)
	if t and t:IsA("TextLabel") then
		t.Text = text
	end
end

-- The gantry over the finish: a lane's run, as the race server timed it.
function DragLanes.showTime(world: Instance, lane: number, seconds: number, kmh: number?)
	local gui = board(world, lane)
	if seconds >= math.huge then
		setText(gui, "Time", "NO TIME")
		setText(gui, "Speed", "--- KM/H")
		return
	end
	setText(gui, "Time", string.format("%.3f", seconds))
	setText(gui, "Speed", if kmh then `{math.round(kmh)} KM/H` else "--- KM/H")
end

-- The fan zone's board: this week's fastest Time Trial runs (rows: { name, t }).
function DragLanes.showBest(world: Instance, rows: { any })
	local dragway = world:FindFirstChild("Dragway")
	local detail = world:FindFirstChild("DragwayDetail") or dragway
	local boardPart = detail and detail:FindFirstChild("BestBoard", true)
	local gui = boardPart and boardPart:FindFirstChild("Best")
	for r = 1, 5 do
		local row = rows[r]
		local text = if row then string.format("%d  %s  %.3f", r, string.upper(tostring(row.name)), row.t) elseif r == 1 then "RACE TO GET ON THE BOARD" else ""
		setText(gui, `Row{r}`, text)
	end
end

-- Hooks the strip up: the "Dragway" remote, the tick, and the boards.
-- duels: server/Duels; busy(userId): already in a race of any kind; best(): this week's top five
-- Time Trial runs ({ name, t }), refreshed now and then.
function DragLanes.start(remotes: Instance, world: Instance, duels: any, busy: (userId: number) -> boolean, best: () -> { any }): DragLanes
	local Players = game:GetService("Players")
	local RunService = game:GetService("RunService")
	local self = DragLanes.new()
	local remote = Instance.new("RemoteEvent")
	remote.Name = "Dragway"
	remote.Parent = remotes
	Players.PlayerRemoving:Connect(function(player: Player)
		self:leave(player.UserId)
	end)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc < 0.2 then
			return
		end
		acc = 0
		local cars: { Car } = {}
		local byId: { [number]: Player } = {}
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not root then
				continue
			end
			byId[player.UserId] = player
			local p, v = root.Position, root.AssemblyLinearVelocity
			table.insert(cars, {
				id = player.UserId,
				x = p.X,
				z = p.Z,
				speed = Vector3.new(v.X, 0, v.Z).Magnitude,
				driving = player:GetAttribute("Driving") == true,
				busy = busy(player.UserId),
			})
		end
		local events = self:step(cars, os.clock(), function(a: number, b: number, lanes: { [number]: number }): boolean
			return duels:start(a, b, lanes) ~= nil
		end)
		for id, list in events do
			local player = byId[id]
			if player then
				for _, e in list do
					remote:FireClient(player, e)
				end
			end
		end
	end)
	-- This week's fastest on the fan zone's board, every couple of minutes.
	task.spawn(function()
		while true do
			local ok, rows = pcall(best)
			if ok and type(rows) == "table" then
				DragLanes.showBest(world, rows)
			end
			task.wait(120)
		end
	end)
	return self
end

return DragLanes
