--!strict
-- The salt flats' Speed Trap on the server (shared/DesertSpeed has the lane, the gates and the
-- rules; client/DesertSpeed times and shows the driver's own run). The server watches every car on
-- the lane itself: a speed a client sends counts only if the server saw that car go through both
-- gates at about it, and the car could reach it. The week's best of each player goes on the board
-- (server/Stunts keeps it, in "SaltSpeed_<week>", tenths of a mile an hour), and the top three
-- have the title Salt Flat Legend over their head for as long as they're up there. No coins.
--
--   SpeedTrap  RemoteEvent  client -> server: ("run", studs a second) at the second gate
--                           server -> client: (score, best this week, beat it?, place or nil)
-- ReplicatedStorage.SpeedTrapBoard (StringValue): JSON rows { name, score }, best first; its Last
-- attribute: JSON { name, score }, the newest run (the gate's screen).
-- Player attributes: SpeedBest (this week's best score), SpeedTitle (the title, while it's theirs).

local env = (getfenv(1) :: any)
local Trap = (if env.game
	then require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("DesertSpeed"))
	else (require :: any)("../shared/DesertSpeed")) :: any
local Stunts = (if env.game then require(env.script.Parent.Stunts) else (require :: any)("./Stunts")) :: any

local Server = {}
Server.__index = Server

Server.ROWS = 8 -- on the board
local EVERY = 45 -- seconds between looks at the week's list
local KEEP = 4 -- seconds a pass the server saw waits for the driver's reading

-- backend, clock, week: as server/Stunts.new.
function Server.new(backend: any, clock: () -> number, week: () -> string): any
	return setmetatable({
		stunts = Stunts.new(backend, clock, week, Trap.MAX, "SaltSpeed"),
		clock = clock,
		timers = {} :: { [number]: any },
		seen = {} :: { [number]: { speed: number, at: number } },
	}, Server)
end

-- One look at a car on the flats.
function Server.look(self: any, uid: number, x: number, z: number, now: number)
	local s, o = Trap.lane(x, z)
	if math.abs(o) > 120 or s < -200 or s > Trap.LENGTH + 100 then
		self.timers[uid] = nil
		return
	end
	local m = self.timers[uid]
	if not m then
		m = Trap.timer()
		self.timers[uid] = m
	end
	local v = Trap.step(m, s, o, now)
	if v then
		self.seen[uid] = { speed = v, at = now }
	end
end

-- The pass the server saw, if it's fresh.
function Server.saw(self: any, uid: number, now: number): number?
	local p = self.seen[uid]
	return if p and now - p.at < KEEP then p.speed else nil
end

-- A driver's reading, against the pass seen: the result to send back, or nil if it doesn't count.
-- (Each pass counts once.)
function Server.run(self: any, uid: number, name: string, claimed: any, pi: number?, now: number): { score: number, best: number, beat: boolean, place: number? }?
	local v = Trap.judge(claimed, self:saw(uid, now), pi)
	if not v then
		return nil
	end
	self.seen[uid] = nil
	local score = math.min(Trap.score(v), Trap.MAX)
	local best, beat = self.stunts:submit(uid, name, score)
	return { score = score, best = best, beat = beat, place = self.stunts:placeOf(uid) }
end

-- Whether this player wears the title now.
function Server.legend(self: any, uid: number): boolean
	local place = self.stunts:placeOf(uid)
	return place ~= nil and place <= Trap.TOP
end

function Server.leave(self: any, uid: number)
	self.timers[uid] = nil
	self.seen[uid] = nil
	self.stunts.bests[uid] = nil
	self.stunts.lastRun[uid] = nil
end

-- ---- Roblox -------------------------------------------------------------------------------------

-- The title over the player's head (shared/HeadTitles "SpeedTitle") while it's theirs.
local function showTitle(player: Player, on: boolean)
	player:SetAttribute("SpeedTitle", if on then Trap.TITLE else nil)
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	if not head then
		return
	end
	local gui = head:FindFirstChild("SpeedTitle") :: BillboardGui?
	if not on then
		if gui then
			gui:Destroy()
		end
		return
	end
	if not gui then
		local g = Instance.new("BillboardGui")
		g.Name = "SpeedTitle"
		-- (Size, height and distance: HeadTitles.stack below.)
		g.LightInfluence = 0
		local label = Instance.new("TextLabel")
		label.Name = "Text"
		label.Text = `💨 {string.upper(Trap.TITLE)}`
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.Font = Enum.Font.LuckiestGuy
		label.TextScaled = true
		label.TextColor3 = Color3.fromHex("#8fe9ff")
		label.TextStrokeColor3 = Color3.fromHex("#0b2c4a")
		label.TextStrokeTransparency = 0
		label.Parent = g
		g.Parent = head
	end
	pcall(function()
		(require(game:GetService("ReplicatedStorage").Shared:WaitForChild("HeadTitles")) :: any).stack(head)
	end)
end

function Server.start(remotes: Instance, backend: any, week: () -> string): any
	local Players = game:GetService("Players")
	local RunService = game:GetService("RunService")
	local HttpService = game:GetService("HttpService")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")

	local self = Server.new(backend, os.clock, week)
	local event = Instance.new("RemoteEvent")
	event.Name = "SpeedTrap"
	event.Parent = remotes
	local board = Instance.new("StringValue")
	board.Name = "SpeedTrapBoard"
	board.Value = "[]"
	board.Parent = ReplicatedStorage

	-- The board, and who has the title, from the week's list.
	local function refresh()
		local rows = {}
		for i, r in self.stunts:top() do
			if i <= Server.ROWS then
				table.insert(rows, { name = r.name, score = r.points })
			end
		end
		board.Value = HttpService:JSONEncode(rows)
		for _, player in Players:GetPlayers() do
			local on = self:legend(player.UserId)
			if on ~= (player:GetAttribute("SpeedTitle") ~= nil) then
				showTitle(player, on)
			end
			-- (A new week starts everyone's best over.)
			player:SetAttribute("SpeedBest", self.stunts:best(player.UserId))
		end
	end

	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		for _, player in Players:GetPlayers() do
			if player:GetAttribute("Driving") ~= true then
				self.timers[player.UserId] = nil
				continue
			end
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				self:look(player.UserId, root.Position.X, root.Position.Z, now)
			end
		end
	end)

	local last: { [number]: number } = {}
	event.OnServerEvent:Connect(function(player: Player, op: any, speed: any)
		local uid = player.UserId
		local now = os.clock()
		if op ~= "run" or now - (last[uid] or -math.huge) < 2 then
			return
		end
		last[uid] = now
		-- (The driver's own car is ahead of where the server sees it: give the pass a moment.)
		while not self:saw(uid, os.clock()) and os.clock() - now < 1.5 do
			task.wait(0.05)
		end
		local character = player.Character
		local car = character and character:FindFirstChild("Car")
		local pi = car and car:GetAttribute("PI")
		local e = self:run(uid, player.DisplayName, speed, if type(pi) == "number" then pi else nil, os.clock())
		if not e or not player.Parent then
			return
		end
		board:SetAttribute("Last", HttpService:JSONEncode({ name = player.DisplayName, score = e.score }))
		event:FireClient(player, e.score, e.best, e.beat, e.place)
		if e.beat then
			refresh()
		end
	end)

	local function welcome(player: Player)
		player.CharacterAdded:Connect(function()
			-- (A new head: the title goes back on it.)
			if player:GetAttribute("SpeedTitle") then
				task.defer(showTitle, player, true)
			end
		end)
	end
	Players.PlayerAdded:Connect(welcome)
	for _, player in Players:GetPlayers() do
		welcome(player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		last[player.UserId] = nil
		self:leave(player.UserId)
	end)
	task.spawn(function()
		while true do
			local ok, err = pcall(refresh)
			if not ok then
				warn("Speed Trap board:", err)
			end
			task.wait(EVERY)
		end
	end)
	return self
end

return Server
