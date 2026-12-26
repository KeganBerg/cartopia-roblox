--!strict
-- The Advent Calendar on the server (gifts and dates in shared/Advent; the menu is
-- client/Panels/Advent). Which doors a player opened this December is kept in the "Advent_v1"
-- DataStore under "u_<user id>_<year>" ({ [day] = when }), marked with UpdateAsync BEFORE the gift
-- is paid, so two servers (or two quick taps) can never pay the same door twice. The doors are
-- shown to the player's client in their "Advent" attribute ("1,2,9"; set once loaded), and opening
-- Advent.CHAMPION doors sets "AdventChampion" and a "🎄 Advent Champion" title over their head.
-- Without DataStores (tests, the emulator) it all lives in memory.

local roblox: any = (getfenv(1) :: any).game
local Shared = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Advent"))
		else (require :: any)("../shared/Advent")
) :: any

local Advent = {}
Advent.__index = Advent

Advent.STORE = "Advent_v1"
-- Seconds between two opens by one player.
Advent.GAP = 1

export type Mods = {
	now: () -> number, -- seconds (os.time)
	read: (key: string) -> any, -- the stored value, nil for none, or false if the store failed
	update: (key: string, fn: (old: any) -> any) -> boolean, -- false if the store failed
	ready: (userId: number) -> boolean, -- their town is open (so the gift can be paid)
	level: (userId: number) -> number,
	-- quiet: one of several doors opened together (Open All): no toast or save per door, the
	-- caller saves and tells the player once.
	pay: (userId: number, gift: any, day: number, year: number, quiet: boolean?) -> boolean,
	changed: ((userId: number) -> ())?, -- their doors changed (attributes, title)
}

export type Advent = typeof(setmetatable(
	{} :: {
		mods: Mods,
		doors: { [number]: { year: number, days: { [number]: number } } },
		last: { [number]: number },
	},
	Advent
))

function Advent.new(mods: Mods): Advent
	return setmetatable({ mods = mods, doors = {}, last = {} }, Advent)
end

local function keyOf(userId: number, year: number): string
	return `u_{userId}_{year}`
end

-- Only real days, each with a number (when it was opened).
local function clean(raw: any): { [number]: number }
	local out: { [number]: number } = {}
	if type(raw) == "table" then
		for k, at in raw do
			local d = tonumber(k)
			if d and Shared.GIFTS[d] then
				out[d] = if type(at) == "number" then at else 0
			end
		end
	end
	return out
end

-- DataStores keep string keys for sparse tables: store days as "1", "2"...
local function stored(days: { [number]: number }): { [string]: number }
	local out: { [string]: number } = {}
	for d, at in days do
		out[tostring(d)] = at
	end
	return out
end

-- Reads this December's doors (again when the year turned). Returns false if the store failed.
function Advent.load(self: Advent, userId: number): boolean
	local year = Shared.today(self.mods.now())
	local have = self.doors[userId]
	if have and have.year == year then
		return true
	end
	local raw = self.mods.read(keyOf(userId, year))
	if raw == false then
		return false
	end
	self.doors[userId] = { year = year, days = clean(raw) }
	return true
end

function Advent.forget(self: Advent, userId: number)
	self.doors[userId] = nil
	self.last[userId] = nil
end

-- This December's opened doors ({} when not loaded).
function Advent.days(self: Advent, userId: number): { [number]: number }
	local have = self.doors[userId]
	local year = Shared.today(self.mods.now())
	return if have and have.year == year then have.days else {}
end

function Advent.loaded(self: Advent, userId: number): boolean
	local have = self.doors[userId]
	return have ~= nil and have.year == Shared.today(self.mods.now())
end

function Advent.champion(self: Advent, userId: number): boolean
	return Shared.count(self:days(userId)) >= Shared.CHAMPION
end

-- Opens a door: pays its gift and returns it, or nil and why ("slow down", "busy", "locked",
-- "missed", "opened", "town not loaded").
function Advent.open(self: Advent, userId: number, day: any): (any, string?)
	local d = tonumber(day)
	if not d or d ~= math.floor(d) or not Shared.GIFTS[d] then
		return nil, "locked"
	end
	local t = self.mods.now()
	if self.last[userId] and t - self.last[userId] < Advent.GAP then
		return nil, "slow down"
	end
	self.last[userId] = t
	if not self:load(userId) then
		return nil, "busy"
	end
	local have = self.doors[userId]
	local year, today = Shared.today(t)
	local state = Shared.state(d, year, today, have.days)
	if state == "claimed" then
		return nil, "opened"
	elseif state == "missed" or state == "locked" then
		return nil, state
	end
	if not self.mods.ready(userId) then
		return nil, "town not loaded"
	end
	-- Mark it first: if another server already did, nothing is paid here.
	local already = false
	local ok = self.mods.update(keyOf(userId, year), function(old: any): any
		local days = clean(old)
		if days[d] then
			already = true
			return nil
		end
		days[d] = t
		return stored(days)
	end)
	if already then
		have.days[d] = have.days[d] or t
		return nil, "opened"
	end
	if not ok then
		return nil, "busy"
	end
	have.days[d] = t
	local gift = Shared.GIFTS[d]
	self.mods.pay(userId, gift, d, year)
	if self.mods.changed then
		self.mods.changed(userId)
	end
	return gift, nil
end

-- Open All: opens every door that can be opened now (today's and any catch-up doors), marking
-- them all in ONE UpdateAsync before anything is paid, so a door marked by another server (or an
-- earlier tap) is never paid twice. Returns the opened { day, gift } list (day order), or nil and
-- why ("slow down", "busy", "none", "town not loaded").
function Advent.openAll(self: Advent, userId: number): ({ { day: number, gift: any } }?, string?)
	local t = self.mods.now()
	if self.last[userId] and t - self.last[userId] < Advent.GAP then
		return nil, "slow down"
	end
	self.last[userId] = t
	if not self:load(userId) then
		return nil, "busy"
	end
	local have = self.doors[userId]
	local year, today = Shared.today(t)
	local want: { number } = {}
	for d = Shared.FIRST, Shared.LAST do
		if Shared.canOpen(d, year, today, have.days) then
			table.insert(want, d)
		end
	end
	if #want == 0 then
		return nil, "none"
	end
	if not self.mods.ready(userId) then
		return nil, "town not loaded"
	end
	-- Mark them first; only the doors this call marked get paid.
	local mine: { number } = {}
	local ok = self.mods.update(keyOf(userId, year), function(old: any): any
		local days = clean(old)
		table.clear(mine)
		for _, d in want do
			if days[d] then
				have.days[d] = have.days[d] or days[d]
			else
				days[d] = t
				table.insert(mine, d)
			end
		end
		if #mine == 0 then
			return nil
		end
		return stored(days)
	end)
	if not ok then
		return nil, "busy"
	end
	if #mine == 0 then
		if self.mods.changed then
			self.mods.changed(userId)
		end
		return nil, "opened"
	end
	local out = {}
	for _, d in mine do
		have.days[d] = t
		local gift = Shared.GIFTS[d]
		self.mods.pay(userId, gift, d, year, true)
		table.insert(out, { day = d, gift = gift })
	end
	if self.mods.changed then
		self.mods.changed(userId)
	end
	return out, nil
end

-- ---------------------------------------------------------------------------------------------
-- Roblox

-- The festive title over an Advent Champion's head (above a Key Master's, if both).
local function title(character: Model)
	local head = character:FindFirstChild("Head") or character:WaitForChild("Head", 10)
	if not head or head:FindFirstChild("AdventTitle") then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "AdventTitle"
	-- Size, height and distance come from HeadTitles.stack below.
	gui.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.LuckiestGuy
	label.TextScaled = true
	label.Text = "🎄 " .. Shared.TITLE
	label.TextColor3 = Color3.fromHex("#7dff9a")
	label.TextStrokeColor3 = Color3.fromHex("#0d4a1f")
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

-- pay/ready/level: the server's town hooks (init.server).
function Advent.roblox(pay: (userId: number, gift: any, day: number, year: number, quiet: boolean?) -> boolean, ready: (userId: number) -> boolean, level: (userId: number) -> number): Advent
	local Players = game:GetService("Players")
	local DataStoreService = (require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("FakeDataStore")) :: any)
	local store: any = nil
	pcall(function()
		store = DataStoreService:GetDataStore(Advent.STORE)
	end)
	local memory: { [string]: any } = {}
	local self: Advent
	local function show(player: Player)
		if not self:loaded(player.UserId) then
			return
		end
		player:SetAttribute("Advent", Shared.encode(self:days(player.UserId)))
		local champ = self:champion(player.UserId)
		player:SetAttribute("AdventChampion", champ)
		if champ and player.Character then
			task.spawn(title, player.Character)
		end
	end
	self = Advent.new({
		now = os.time,
		read = function(key: string): any
			if not store then
				return memory[key]
			end
			local ok, v = pcall(function()
				return store:GetAsync(key)
			end)
			if not ok then
				return false
			end
			return v
		end,
		update = function(key: string, fn: (any) -> any): boolean
			if not store then
				local v = fn(memory[key])
				if v ~= nil then
					memory[key] = v
				end
				return true
			end
			return (pcall(function()
				store:UpdateAsync(key, fn)
			end))
		end,
		ready = ready,
		level = level,
		pay = pay,
		changed = function(userId: number)
			local player = Players:GetPlayerByUserId(userId)
			if player then
				show(player)
			end
		end,
	})
	local function join(player: Player)
		player.CharacterAdded:Connect(function(character: Model)
			if player:GetAttribute("AdventChampion") then
				title(character)
			end
		end)
		task.spawn(function()
			-- Only in December (the calendar is hidden otherwise).
			if not Shared.on(os.time()) then
				return
			end
			for _ = 1, 3 do
				if self:load(player.UserId) then
					break
				end
				task.wait(5)
			end
			if player.Parent then
				show(player)
			end
		end)
	end
	Players.PlayerAdded:Connect(join)
	for _, p in Players:GetPlayers() do
		join(p)
	end
	Players.PlayerRemoving:Connect(function(player)
		self:forget(player.UserId)
	end)
	-- A player who stays past midnight sees the new door (and the year turning).
	task.spawn(function()
		local lastDay = select(2, Shared.today(os.time()))
		while true do
			task.wait(30)
			local _, d = Shared.today(os.time())
			if d ~= lastDay then
				lastDay = d
				for _, p in Players:GetPlayers() do
					task.spawn(function()
						if Shared.on(os.time()) and self:load(p.UserId) and p.Parent then
							show(p)
						end
					end)
				end
			end
		end
	end)
	return self
end

return Advent
