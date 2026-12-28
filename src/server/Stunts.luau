--!strict
-- The stunt park's top runs (shared/StuntPark, scored by client/StuntPark, shared/StuntScore):
-- each player's best run this week, ranked, shown on the big board by the park's corner facing
-- the hub. Points are score only: no coins, gems or XP come from them.
--
-- In Roblox each week is an OrderedDataStore ("StuntRuns_<week>", value = the run's points), with
-- the names to show in "StuntNames_v1". Without DataStores (tests, the emulator) the boards live in
-- memory. A player's best is written only when they beat it, and the board is read at most every
-- FRESH seconds, so a busy park doesn't use up the DataStore budget.
--
-- Remote (ReplicatedStorage.Cartopia.Stunt, a RemoteEvent):
--   client -> server: ("run", points, tricks) when a chain of tricks ends;
--   server -> client: ("best", best this week, beat it?, place on the board or nil) after each
--     run that counted.

local Stunts = {}
Stunts.__index = Stunts

local FRESH = 30
local TOP = 10
local GAP = 1.5 -- seconds between runs a player can send
local MAX_TRICKS = 60

export type Row = { id: number, name: string, points: number, place: number }
export type Backend = {
	ordered: (name: string) -> any,
	plain: (name: string) -> any,
}

export type Stunts = typeof(setmetatable(
	{} :: {
		backend: Backend?,
		clock: () -> number,
		week: () -> string,
		mem: { [string]: { [number]: number } },
		names: { [number]: string },
		bests: { [number]: { week: string, points: number } },
		cache: { at: number, week: string, rows: { Row } }?,
		lastRun: { [number]: number },
		maxRun: number,
		store: string,
	},
	Stunts
))

-- backend: DataStores, or nil for memory; clock: seconds; week: this week's key; maxRun: the most
-- a run can score (shared/StuntScore.MAX_RUN); store: the week's boards' name (the salt flats'
-- Speed Trap keeps its own, server/DesertSpeed).
function Stunts.new(backend: Backend?, clock: () -> number, week: () -> string, maxRun: number, store: string?): Stunts
	return setmetatable({ backend = backend, clock = clock, week = week, mem = {}, names = {}, bests = {}, cache = nil, lastRun = {}, maxRun = maxRun, store = store or "StuntRuns" }, Stunts)
end

local function boardName(self: Stunts, week: string): string
	return `{self.store}_{week}`
end

-- A player's best this week (read once from the store, then kept).
function Stunts.best(self: Stunts, userId: number): number
	local week = self.week()
	local b = self.bests[userId]
	if b and b.week == week then
		return b.points
	end
	local points = 0
	if self.backend then
		local ok, v = pcall(function()
			return self.backend.ordered(boardName(self, week)):GetAsync(tostring(userId))
		end)
		if ok and type(v) == "number" then
			points = v
		end
	else
		points = (self.mem[week] or {})[userId] or 0
	end
	self.bests[userId] = { week = week, points = points }
	return points
end

-- Checks a run a client sent. Returns the points to count, or nil and why not.
function Stunts.check(self: Stunts, userId: number, points: any, tricks: any): (number?, string?)
	if type(points) ~= "number" or points ~= points or points <= 0 or points > self.maxRun or points ~= math.floor(points) then
		return nil, "bad points"
	end
	if type(tricks) ~= "number" or tricks < 1 or tricks > MAX_TRICKS then
		return nil, "bad tricks"
	end
	local now = self.clock()
	local last = self.lastRun[userId]
	if last and now - last < GAP then
		return nil, "too quick"
	end
	self.lastRun[userId] = now
	return points, nil
end

-- Records a run. Returns this week's best (after it) and whether the run beat it.
function Stunts.submit(self: Stunts, userId: number, name: string, points: number): (number, boolean)
	local best = self:best(userId)
	if points <= best then
		return best, false
	end
	local week = self.week()
	self.bests[userId] = { week = week, points = points }
	self.names[userId] = name
	if self.backend then
		pcall(function()
			self.backend.ordered(boardName(self, week)):UpdateAsync(tostring(userId), function(old: any)
				if type(old) == "number" and old >= points then
					return nil
				end
				return points
			end)
		end)
		pcall(function()
			self.backend.plain("StuntNames_v1"):SetAsync(tostring(userId), name)
		end)
	else
		self.mem[week] = self.mem[week] or {}
		self.mem[week][userId] = points
	end
	-- The board shows the new run next time it's read, straight away.
	self.cache = nil
	return points, true
end

-- This week's top runs, best first.
function Stunts.top(self: Stunts): { Row }
	local week = self.week()
	local c = self.cache
	if c and c.week == week and self.clock() - c.at < FRESH then
		return c.rows
	end
	local pairsList: { { id: number, points: number } } = {}
	if self.backend then
		local ok, page = pcall(function()
			return self.backend.ordered(boardName(self, week)):GetSortedAsync(false, TOP):GetCurrentPage()
		end)
		if ok and type(page) == "table" then
			for _, e in page do
				local id = tonumber(e.key)
				if id and type(e.value) == "number" then
					table.insert(pairsList, { id = id, points = e.value })
				end
			end
		end
	else
		for id, points in self.mem[week] or {} do
			table.insert(pairsList, { id = id, points = points })
		end
		table.sort(pairsList, function(a, b)
			if a.points ~= b.points then
				return a.points > b.points
			end
			return a.id < b.id
		end)
	end
	local rows: { Row } = {}
	for i, e in pairsList do
		if i > TOP then
			break
		end
		local name = self.names[e.id]
		if not name and self.backend then
			local ok, v = pcall(function()
				return self.backend.plain("StuntNames_v1"):GetAsync(tostring(e.id))
			end)
			if ok and type(v) == "string" then
				name = v
				self.names[e.id] = v
			end
		end
		table.insert(rows, { id = e.id, name = name or "Driver", points = e.points, place = i })
	end
	self.cache = { at = self.clock(), week = week, rows = rows }
	return rows
end

-- A player's place on this week's top runs, or nil if they're not on it.
function Stunts.placeOf(self: Stunts, userId: number): number?
	for _, r in self:top() do
		if r.id == userId then
			return r.place
		end
	end
	return nil
end

-- Thousands with commas: 12345 -> "12,345".
function Stunts.format(n: number): string
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if out:sub(1, 1) == "," then
		out = out:sub(2)
	end
	return out
end

---------------------------------------------------------------------------------------------------
-- Roblox only: the remote and the board.

-- Draws the rows onto the board part (a SurfaceGui on its Back face, which faces the hub).
local function drawBoard(board: BasePart, rows: { Row })
	local gui = board:FindFirstChild("Runs") :: SurfaceGui?
	if not gui then
		local g = Instance.new("SurfaceGui")
		g.Name = "Runs"
		g.Face = Enum.NormalId.Back
		g.CanvasSize = Vector2.new(560, 300)
		g.LightInfluence = 0
		g.MaxDistance = 900
		g.Parent = board
		local title = Instance.new("TextLabel")
		title.Name = "Title"
		title.BackgroundTransparency = 1
		title.Position = UDim2.fromOffset(0, 6)
		title.Size = UDim2.new(1, 0, 0, 50)
		title.Font = Enum.Font.LuckiestGuy
		title.TextScaled = true
		title.TextColor3 = Color3.fromHex("#ffc531")
		title.Text = "STUNT PARK"
		local SignText = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("SignText")) :: any
		SignText.mark(title, "LuckiestGuy")
		title.Parent = g
		local sub = Instance.new("TextLabel")
		sub.Name = "Sub"
		sub.BackgroundTransparency = 1
		sub.Position = UDim2.fromOffset(0, 54)
		sub.Size = UDim2.new(1, 0, 0, 22)
		sub.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
		sub.TextScaled = true
		sub.TextColor3 = Color3.fromHex("#dfe8ff")
		sub.Text = "Top runs this week: ramps, flips, the loop and drifts"
		sub.Parent = g
		for i = 1, TOP do
			local row = Instance.new("TextLabel")
			row.Name = `Row{i}`
			row.BackgroundColor3 = if i % 2 == 0 then Color3.fromHex("#24489e") else Color3.fromHex("#2c56b8")
			row.BackgroundTransparency = 0
			row.BorderSizePixel = 0
			local col = (i - 1) // 5
			local line = (i - 1) % 5
			row.Position = UDim2.fromOffset(14 + col * 272, 84 + line * 42)
			row.Size = UDim2.fromOffset(260, 38)
			row.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
			row.TextScaled = true
			row.TextXAlignment = Enum.TextXAlignment.Left
			row.TextColor3 = Color3.new(1, 1, 1)
			row.Text = ""
			local pad = Instance.new("UIPadding")
			pad.PaddingLeft = UDim.new(0, 8)
			pad.PaddingRight = UDim.new(0, 8)
			pad.PaddingTop = UDim.new(0, 5)
			pad.PaddingBottom = UDim.new(0, 5)
			pad.Parent = row
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0, 8)
			corner.Parent = row
			row.Parent = g
		end
		gui = g
	end
	local medals = { "🥇", "🥈", "🥉" }
	for i = 1, TOP do
		local row = (gui :: SurfaceGui):FindFirstChild(`Row{i}`) :: TextLabel?
		if row then
			local r = rows[i]
			if r then
				local name = if #r.name > 16 then r.name:sub(1, 15) .. "…" else r.name
				row.Text = `{medals[i] or `{i}.`}  {name}   {Stunts.format(r.points)}`
				row.TextColor3 = if i == 1 then Color3.fromHex("#ffe17a") else Color3.new(1, 1, 1)
			elseif i == 1 then
				row.Text = "Be the first! Hit a ramp 🚗"
				row.TextColor3 = Color3.fromHex("#ffe17a")
			else
				row.Text = `{i}.  —`
				row.TextColor3 = Color3.fromHex("#9fb4e8")
			end
		end
	end
end

-- Hooks the park up in Roblox: the Stunt remote in `remotes`, and the board in the built park.
-- inPark(player): whether the player's car is in (or just by) the park.
function Stunts.attach(self: Stunts, remotes: Instance, park: Instance?, inPark: (Player) -> boolean)
	local QuestHooks = require(script.Parent.QuestHooks) :: any
	local WorldQuests = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("WorldQuests")) :: any
	local event = Instance.new("RemoteEvent")
	event.Name = "Stunt"
	event.Parent = remotes
	local board = park and park:FindFirstChild("Board") :: BasePart?
	local function refresh()
		if board then
			local ok, rows = pcall(function()
				return self:top()
			end)
			if ok then
				pcall(drawBoard, board, rows)
			end
		end
	end
	event.OnServerEvent:Connect(function(player: Player, op: any, points: any, tricks: any)
		if op ~= "run" or not inPark(player) then
			return
		end
		local ok, why = self:check(player.UserId, points, tricks)
		if not ok then
			local _ = why
			return
		end
		-- Every run counts for the events (Storm Surge); a big one for the world quests too.
		QuestHooks.count(player.UserId, "stuntRuns", 1)
		if ok >= WorldQuests.BIG_STUNT then
			QuestHooks.count(player.UserId, "bigStunts", 1)
			-- ...and for the player's crew, as a race.
			QuestHooks.crewAct(player.UserId, "stunt")
		end
		local best, beat = self:submit(player.UserId, player.DisplayName, ok)
		player:SetAttribute("StuntBest", best)
		if beat then
			refresh()
		end
		event:FireClient(player, "best", best, beat, if beat then self:placeOf(player.UserId) else nil)
	end)
	local Players = game:GetService("Players")
	Players.PlayerAdded:Connect(function(player: Player)
		task.defer(function()
			local ok, best = pcall(function()
				return self:best(player.UserId)
			end)
			if ok and player.Parent then
				player:SetAttribute("StuntBest", best)
			end
		end)
	end)
	task.spawn(function()
		while true do
			refresh()
			task.wait(FRESH + 1)
		end
	end)
	return event
end

return Stunts
