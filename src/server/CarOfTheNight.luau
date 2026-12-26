--!strict
-- Car of the Night on the server (shared/CarOfTheNight; client/CarOfTheNight puts your car on show
-- and draws the 🔥 card, client/Popups/CarOfTheNight the prize card). It keeps each player's record
-- in the "CarOfNight_v1" DataStore (their wins, the last night a show was paid, the last night they
-- won, wins still to pay), runs the turntable (one car at a time), counts tonight's 🔥 on this
-- server and, at dawn, crowns the Car of the Night and pays it (Kegan's prizes, 2026-12-25).
--
-- Remote (ReplicatedStorage.Cartopia.CarOfTheNight, a RemoteEvent):
--   client -> server: ("show")            put the car you're driving on show (stopped on the stand)
--                     ("vote", uid)       a 🔥 for a car on show tonight
--   server -> client: { op = "go", ends, x, z, y }   your show's on till ends (server time); the
--                                                    turntable's middle and top
--                     { op = "no", why }             "closed", "car", "stand", "moving", "busy",
--                                                    "again", "own", "voted", "shown"
--                     { op = "paid", coins, xp }     the night's first show paid
--                     { op = "voted", uid }          your 🔥 went to uid's car
--                     { op = "won", coins, xp, gems, wins, stopper, model, color }  you're the Car of
--                                                    the Night (stopper: SHOWSTOPPER came with it)
-- Workspace attribute CarOfNight: JSON { night, rows = { { uid, name, model, color, fire } },
-- showing = { uid, name, ends }?, last = { uid, name, model, color, night }? } for every client.
-- Player attributes: NightTitle (CAR OF THE NIGHT while it's theirs, also over their head as
-- shared/HeadTitles' "NightTitle"), CarOfNightVoted (whose car they gave tonight's 🔥).

local env = (getfenv(1) :: any)
local COTN = (if env.game
	then require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("CarOfTheNight"))
	else (require :: any)("../shared/CarOfTheNight")) :: any
local AD = (if env.game
	then require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("AfterDark"))
	else (require :: any)("../shared/AfterDark")) :: any

local Server = {}
Server.__index = Server

Server.STORE = "CarOfNight_v1"

export type Deps = {
	-- DataStore by name, or nil (tests: kept in memory).
	plain: ((name: string) -> any)?,
	-- Pays coins, XP and gems into the town; false if it's not open (tried again later).
	pay: (userId: number, p: { coins: number, xp: number, gems: number }) -> boolean,
	-- Gives an events title (SHOWSTOPPER); false: try again later.
	title: (userId: number, name: string) -> boolean,
}

export type Car = { x: number, z: number, speed: number, driving: boolean, model: string?, color: string? }

function Server.new(deps: Deps)
	return setmetatable({
		deps = deps,
		records = {} :: { [number]: any },
		owed = {} :: { [number]: { any } },
		t = COTN.night(-1),
		showing = nil :: { uid: number, ends: number }?,
		lastShow = {} :: { [number]: number },
		last = nil :: any,
	}, Server)
end

local function key(userId: number): string
	return `u_{userId}`
end

function Server.record(self: any, userId: number): any
	local r = self.records[userId]
	if r then
		return r
	end
	local raw = nil
	local plain = self.deps.plain
	if plain then
		pcall(function()
			raw = plain(Server.STORE):GetAsync(key(userId))
		end)
	end
	r = COTN.clean(raw)
	r.owe = if type(raw) == "table" and type(raw.owe) == "number" then math.max(0, math.floor(raw.owe)) else 0
	r.stopper = type(raw) == "table" and raw.stopper == true
	self.records[userId] = r
	return r
end

-- Writes a record. Wins only ever grow, and a win still to pay is paid once: owe is this server's
-- count (it pays, then writes 0) unless another server's write is newer (more wins).
function Server.write(self: any, userId: number)
	local r = self.records[userId]
	local plain = self.deps.plain
	if not r or not plain then
		return
	end
	local spawn = if env.task then env.task.spawn else function(f: any, ...: any)
		f(...)
	end
	local mine = { wins = r.wins, shown = r.shown, won = r.won, owe = r.owe, stopper = r.stopper }
	spawn(pcall, function()
		plain(Server.STORE):UpdateAsync(key(userId), function(old: any): any
			local o = COTN.clean(old)
			local oOwe = if type(old) == "table" and type(old.owe) == "number" then old.owe else 0
			return {
				wins = math.max(o.wins, mine.wins),
				shown = math.max(o.shown, mine.shown),
				won = math.max(o.won, mine.won),
				owe = if o.wins > mine.wins then oOwe else mine.owe,
				stopper = mine.stopper or (type(old) == "table" and old.stopper == true),
			}
		end)
	end)
end

-- Tonight's list (a new night: the old one's winner crowned first, by Server.dawn).
function Server.tonight(self: any, night: number): any
	if self.t.night ~= night then
		self.t = COTN.night(night)
		self.showing = nil
	end
	return self.t
end

-- Put a car on show. Returns { op = "go", ends } or { op = "no", why }, and whether this show
-- pays (the night's first for this player).
function Server.show(self: any, userId: number, name: string, car: Car?, now: number, open: boolean, spot: any, night: number): ({ [string]: any }, boolean)
	if not open or not spot then
		return { op = "no", why = "closed" }, false
	end
	if not car or not car.driving then
		return { op = "no", why = "car" }, false
	end
	local lay = AD.layout(spot)
	if not COTN.onStand(spot, lay, car.x, car.z) then
		return { op = "no", why = "stand" }, false
	end
	if car.speed > COTN.STOPPED then
		return { op = "no", why = "moving" }, false
	end
	local t = self:tonight(night)
	if self.showing and self.showing.ends > now and self.showing.uid ~= userId then
		return { op = "no", why = "busy" }, false
	end
	if now - (self.lastShow[userId] or -math.huge) < COTN.SPIN + COTN.AGAIN then
		return { op = "no", why = "again" }, false
	end
	self.lastShow[userId] = now
	local ends = now + COTN.SPIN
	self.showing = { uid = userId, ends = ends }
	local s = t.shows[userId]
	if s then
		-- (Shown again: the car it shows now.)
		s.model, s.color, s.name = car.model or s.model, car.color or s.color, name
	else
		t.shows[userId] = { name = name, model = car.model, color = car.color, at = now }
	end
	local r = self:record(userId)
	local pays = r.shown ~= night
	if pays then
		r.shown = night
		self.owed[userId] = self.owed[userId] or {}
		table.insert(self.owed[userId], { coins = COTN.SHOW.coins, xp = COTN.SHOW.xp, gems = 0 })
		self:write(userId)
	end
	local x, z, y = COTN.standAt(spot, lay)
	return { op = "go", ends = ends, x = x, z = z, y = y }, pays
end

-- A 🔥 from voter to target's car tonight.
function Server.vote(self: any, voter: number, target: any, night: number): { [string]: any }
	local t = self:tonight(night)
	if type(target) ~= "number" then
		return { op = "no", why = "shown" }
	end
	local ok, why = COTN.canVote(t, voter, target)
	if not ok then
		return { op = "no", why = why }
	end
	t.votes[voter] = target
	return { op = "voted", uid = target }
end

-- Dawn of night `ended` (or a server seeing the night change): the Car of the Night crowned.
-- Returns its owner's uid (nil: no car had a 🔥). The win's paid by settle (now, or when they're
-- next in a server).
function Server.dawn(self: any, ended: number): number?
	local t = self.t
	if t.night ~= ended then
		return nil
	end
	local uid = COTN.winner(t)
	if uid then
		local s = t.shows[uid]
		self.last = { uid = uid, name = s.name, model = s.model, color = s.color, night = ended }
		local r = self:record(uid)
		r.wins += 1
		r.won = math.max(r.won, ended)
		r.owe += 1
		self:write(uid)
	end
	self.t = COTN.night(ended + 1)
	self.showing = nil
	return uid
end

-- Pays what's owed: show pay, then each unpaid win (with SHOWSTOPPER on reaching it). Returns the
-- wins paid now: { { wins, stopper } }.
function Server.settle(self: any, userId: number): { { any } }
	local list = self.owed[userId]
	if list then
		while #list > 0 do
			local p = list[1]
			if not self.deps.pay(userId, p) then
				break
			end
			table.remove(list, 1)
		end
		if #list == 0 then
			self.owed[userId] = nil
		end
	end
	local done = {}
	local r = self.records[userId]
	if not r then
		return done
	end
	while r.owe > 0 do
		local stopper = false
		if r.wins >= COTN.SHOWSTOPPER_AT and not r.stopper then
			if not self.deps.title(userId, COTN.SHOWSTOPPER) then
				break
			end
			r.stopper = true
			stopper = true
		end
		if not self.deps.pay(userId, { coins = COTN.WIN.coins, xp = COTN.WIN.xp, gems = COTN.WIN.gems }) then
			break
		end
		r.owe -= 1
		table.insert(done, { r.wins, stopper })
		self:write(userId)
	end
	return done
end

-- Whether the CAR OF THE NIGHT title is theirs now: they won the night before this one.
function Server.titled(self: any, userId: number, night: number): boolean
	local r = self.records[userId]
	return r ~= nil and r.won > 0 and r.won == night - 1
end

-- What every client sees: tonight's cars on show and their 🔥, the car on show now, last night's
-- winner.
function Server.board(self: any, night: number, now: number): { [string]: any }
	local t = self:tonight(night)
	local showing = nil
	if self.showing and self.showing.ends > now then
		local s = t.shows[self.showing.uid]
		showing = { uid = self.showing.uid, name = s and s.name or "?", ends = self.showing.ends }
	end
	return { night = night, rows = COTN.rows(t), showing = showing, last = self.last }
end

-- ---- Roblox -------------------------------------------------------------------------------------

-- The title over the player's head (shared/HeadTitles "NightTitle") while it's theirs.
local function showTitle(player: Player, on: boolean)
	player:SetAttribute("NightTitle", if on then COTN.TITLE else nil)
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	if not head then
		return
	end
	local gui = head:FindFirstChild("NightTitle") :: BillboardGui?
	if not on then
		if gui then
			gui:Destroy()
		end
		return
	end
	if not gui then
		local g = Instance.new("BillboardGui")
		g.Name = "NightTitle"
		-- (Size, height and distance: HeadTitles.stack below.)
		g.LightInfluence = 0
		local label = Instance.new("TextLabel")
		label.Name = "Text"
		label.Text = COTN.TITLE
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.Font = Enum.Font.LuckiestGuy
		label.TextScaled = true
		label.TextColor3 = Color3.fromHex(AD.PINK)
		label.TextStrokeColor3 = Color3.fromHex("#2a0632")
		label.TextStrokeTransparency = 0
		label.Parent = g
		g.Parent = head
	end
	pcall(function()
		(require(game:GetService("ReplicatedStorage").Shared:WaitForChild("HeadTitles")) :: any).stack(head)
	end)
end

function Server.start(remotes: Instance, deps: Deps, carInfo: (player: Player) -> (string?, string?))
	local Players = game:GetService("Players")
	local RunService = game:GetService("RunService")
	local HttpService = game:GetService("HttpService")
	local clock = require(game:GetService("ReplicatedStorage").Shared.Game.clock) :: any

	local self = Server.new(deps)
	local event = Instance.new("RemoteEvent")
	event.Name = "CarOfTheNight"
	event.Parent = remotes
	local last: { [number]: number } = {}

	local function meet(): (boolean, any, number)
		local now = DateTime.now().UnixTimestampMillis
		local dawn = clock.nextPhaseAt(0.7, now)
		local open, spot = AD.now(now, clock.isNight(now) == true, dawn)
		return open, spot, AD.nightOf(dawn)
	end

	local function publish()
		local _, _, night = meet()
		workspace:SetAttribute("CarOfNight", HttpService:JSONEncode(self:board(night, workspace:GetServerTimeNow())))
	end

	local function flag(player: Player)
		local _, _, night = meet()
		showTitle(player, self:titled(player.UserId, night))
		local voted = self.t.night == night and self.t.votes[player.UserId] or nil
		player:SetAttribute("CarOfNightVoted", voted)
	end

	local function settle(player: Player)
		local ok, wins = pcall(self.settle, self, player.UserId)
		if ok then
			for _, w in wins do
				local model, color = nil, nil
				if self.last and self.last.uid == player.UserId then
					model, color = self.last.model, self.last.color
				else
					model, color = carInfo(player)
				end
				event:FireClient(player, { op = "won", coins = COTN.WIN.coins, xp = COTN.WIN.xp, gems = COTN.WIN.gems, wins = w[1], stopper = w[2], model = model, color = color })
			end
		end
		flag(player)
	end

	local function carOf(player: Player): Car?
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			return nil
		end
		local p = root.Position
		local v = root.AssemblyLinearVelocity
		local model, color = carInfo(player)
		return { x = p.X, z = p.Z, speed = Vector3.new(v.X, 0, v.Z).Magnitude, driving = player:GetAttribute("Driving") == true, model = model, color = color }
	end

	local function join(player: Player)
		task.spawn(function()
			-- (Read afresh: a win may have been paid in another server since.)
			self.records[player.UserId] = nil
			self:record(player.UserId)
			flag(player)
			-- (A character comes after: its head title then.)
			player.CharacterAdded:Connect(function()
				task.wait(1)
				flag(player)
			end)
		end)
	end
	Players.PlayerAdded:Connect(join)
	for _, player in Players:GetPlayers() do
		join(player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		last[player.UserId] = nil
		self.records[player.UserId] = nil
		if self.showing and self.showing.uid == player.UserId then
			self.showing = nil
			publish()
		end
	end)

	event.OnServerEvent:Connect(function(player: Player, op: any, arg: any)
		local uid = player.UserId
		local t = os.clock()
		if t - (last[uid] or 0) < 0.4 then
			return
		end
		last[uid] = t
		local open, spot, night = meet()
		if op == "show" then
			local e, pays = self:show(uid, player.DisplayName, carOf(player), workspace:GetServerTimeNow(), open, spot, night)
			event:FireClient(player, e)
			if pays then
				event:FireClient(player, { op = "paid", coins = COTN.SHOW.coins, xp = COTN.SHOW.xp })
				settle(player)
			end
			publish()
		elseif op == "vote" then
			if not open then
				event:FireClient(player, { op = "no", why = "closed" })
				return
			end
			local e = self:vote(uid, arg, night)
			event:FireClient(player, e)
			if e.op == "voted" then
				player:SetAttribute("CarOfNightVoted", e.uid)
				publish()
				-- A 🔥 for a custom build counts toward the Build Wall and Build of the Week.
				local shown = self.t.shows[e.uid]
				if shown and shown.model then
					pcall(function()
						(require(script.Parent.BuildVotes) :: any).add(shown.model, 1, e.uid, shown.name or "")
					end)
				end
			end
		end
	end)

	local slow = 0
	local seenNight: number? = nil
	local wasShowing = false
	RunService.Heartbeat:Connect(function(dt: number)
		slow += dt
		if slow < 2 then
			return
		end
		slow = 0
		local _, _, night = meet()
		if seenNight == nil then
			seenNight = night
			self:tonight(night)
			publish()
		elseif night ~= seenNight then
			-- Dawn: last night's Car of the Night (its owner paid now if they're here, else when
			-- they're next in a server: their record keeps the win owed).
			local ended = seenNight :: number
			seenNight = night
			local ok, uid = pcall(self.dawn, self, ended)
			self:tonight(night)
			publish()
			for _, player in Players:GetPlayers() do
				if ok and uid == player.UserId then
					settle(player)
				else
					flag(player)
				end
			end
		end
		-- The show ending: everyone's board without it.
		local showingNow = self.showing ~= nil and self.showing.ends > workspace:GetServerTimeNow()
		if wasShowing and not showingNow then
			publish()
		end
		wasShowing = showingNow
		-- Owed pay (a town that wasn't open yet, or a win from a night they'd left before dawn).
		for uid, r in self.records do
			local player = Players:GetPlayerByUserId(uid)
			if player and (self.owed[uid] or r.owe > 0) then
				settle(player)
			end
		end
	end)
	return self
end

return Server
