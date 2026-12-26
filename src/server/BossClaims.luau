--!strict
-- Who has beaten this week's boss (shared/Bosses), so the weekly prize is paid once per player per
-- week, across every server. Each player's weeks live in the "BossRace_v1" DataStore under
-- "u_<user id>" ({ [week] = when }), claimed with UpdateAsync so two servers can never both pay.
-- Without DataStores (tests, the emulator) it lives in memory.
--
-- A player who has beaten this week's boss gets the "BossSlayer" attribute (the week) and a red
-- "Boss Slayer" title over their head until the next boss arrives (start(): Roblox only).

local BossClaims = {}
BossClaims.__index = BossClaims

BossClaims.STORE = "BossRace_v1"
-- Weeks kept per player (older ones are dropped when a new one is claimed).
BossClaims.KEEP = 8

export type Store = {
	GetAsync: (self: any, key: string) -> any,
	UpdateAsync: (self: any, key: string, fn: (old: any) -> any) -> any,
}

export type BossClaims = typeof(setmetatable(
	{} :: {
		store: Store?,
		now: () -> number,
		mem: { [number]: { [string]: number } },
		-- Called after a claim (the title).
		onClaim: ((userId: number, week: string) -> ())?,
	},
	BossClaims
))

function BossClaims.new(store: Store?, now: () -> number): BossClaims
	return setmetatable({ store = store, now = now, mem = {}, onClaim = nil }, BossClaims)
end

local function key(userId: number): string
	return `u_{userId}`
end

-- Whether the player has beaten the boss of `week` (cached once read).
function BossClaims.has(self: BossClaims, userId: number, week: string): boolean
	local m = self.mem[userId]
	if m == nil and self.store then
		local store = self.store :: Store
		local ok, v = pcall(function()
			return store:GetAsync(key(userId))
		end)
		if ok then
			m = if type(v) == "table" then v else {}
			self.mem[userId] = m
		end
	end
	return m ~= nil and m[week] ~= nil
end

-- Claims `week` for the player: true only the first time (the prize is theirs to pay); false if
-- it was claimed before or the store couldn't be reached (no prize rather than two).
function BossClaims.claim(self: BossClaims, userId: number, week: string): boolean
	local first = false
	local at = self.now()
	if not self.store then
		local m = self.mem[userId] or {}
		self.mem[userId] = m
		if m[week] == nil then
			m[week] = at
			first = true
		end
	else
		local store = self.store :: Store
		local kept: any = nil
		local ok = pcall(function()
			store:UpdateAsync(key(userId), function(old: any): any
				local m: { [string]: number } = {}
				if type(old) == "table" then
					for w, at2 in old do
						m[w] = at2
					end
				end
				if m[week] ~= nil then
					first = false
					kept = m
					return nil
				end
				m[week] = at
				-- Only the newest weeks.
				local weeks = {}
				for w in m do
					table.insert(weeks, w)
				end
				table.sort(weeks)
				for i = 1, #weeks - BossClaims.KEEP do
					m[weeks[i]] = nil
				end
				first = true
				kept = m
				return m
			end)
		end)
		if not ok then
			return false
		end
		self.mem[userId] = kept
	end
	if first and self.onClaim then
		self.onClaim(userId, week)
	end
	return first
end

function BossClaims.forget(self: BossClaims, userId: number)
	self.mem[userId] = nil
end

-- The red title over a Boss Slayer's head, stacked above any other titles.
local function title(player: Player, text: string)
	local character = player.Character
	local head = character and (character:FindFirstChild("Head") or character:WaitForChild("Head", 10))
	if not head or head:FindFirstChild("BossTitle") then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "BossTitle"
	-- Size, height and distance come from HeadTitles.stack below.
	gui.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.LuckiestGuy
	label.TextScaled = true
	label.Text = text
	label.TextColor3 = Color3.fromHex("#ff5252")
	label.TextStrokeColor3 = Color3.fromHex("#3b0000")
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

-- Roblox: the DataStore, the attribute and title for this week's slayers, dropped when the week
-- turns. week(): this week's key (trial.trialWeek).
function BossClaims.start(week: () -> string, titleText: string): BossClaims
	local Players = game:GetService("Players")
	local DataStoreService = (require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("FakeDataStore")) :: any)
	local store: Store? = nil
	local ok, ds = pcall(function()
		return DataStoreService:GetDataStore(BossClaims.STORE)
	end)
	if ok then
		store = ds :: any
	end
	local self = BossClaims.new(store, os.time)
	local text = `👹 {titleText}`

	local function show(player: Player)
		local w = week()
		local slayer = self:has(player.UserId, w)
		player:SetAttribute("BossSlayer", if slayer then w else nil)
		local head = player.Character and player.Character:FindFirstChild("Head")
		local old = head and head:FindFirstChild("BossTitle")
		if old and not slayer then
			old:Destroy()
		elseif slayer then
			task.spawn(title, player, text)
		end
	end
	self.onClaim = function(userId: number, _week: string)
		local p = Players:GetPlayerByUserId(userId)
		if p then
			task.spawn(show, p)
		end
	end
	local function join(player: Player)
		player.CharacterAdded:Connect(function()
			if player:GetAttribute("BossSlayer") == week() then
				task.spawn(title, player, text)
			end
		end)
		task.spawn(show, player)
	end
	Players.PlayerAdded:Connect(join)
	for _, p in Players:GetPlayers() do
		join(p)
	end
	Players.PlayerRemoving:Connect(function(p: Player)
		self:forget(p.UserId)
	end)
	-- A new week: last week's slayers lose the title.
	task.spawn(function()
		local last = week()
		while true do
			task.wait(30)
			local w = week()
			if w ~= last then
				last = w
				for _, p in Players:GetPlayers() do
					task.spawn(show, p)
				end
			end
		end
	end)
	return self
end

return BossClaims
