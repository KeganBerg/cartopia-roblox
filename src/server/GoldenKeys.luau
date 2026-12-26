--!strict
-- Golden Keys on the server (the keys are shared/GoldenKeys; client/GoldenKeys draws them): every
-- quarter second it checks where each player's character is, and a key they reach is theirs. The
-- server decides, so a key can't be claimed from far away.
--
-- What a player has found is kept in the "GoldenKeys_v1" DataStore under "u_<user id>"
-- ({ found = { [key id] = when } }), merged in with UpdateAsync so two servers never lose one,
-- and shown to their client in the player's "GoldenKeys" attribute ("pass,summit,..."; set once
-- loaded, so a client that sees nil is still waiting). Finding every key sets the "KeyMaster"
-- attribute and a gold "🔑 Key Master" title over the player's head. Cosmetic only: no coins, gems
-- or XP. Without DataStores (tests, the emulator) it all lives in memory.

local roblox: any = (getfenv(1) :: any).game
local Keys = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("GoldenKeys"))
		else (require :: any)("../shared/GoldenKeys")
) :: any

local warn: (...any) -> () = (warn :: any) or print

local GoldenKeys = {}
GoldenKeys.__index = GoldenKeys

GoldenKeys.STORE = "GoldenKeys_v1"
GoldenKeys.EVERY = 0.25

export type Store = {
	GetAsync: (self: any, key: string) -> any,
	UpdateAsync: (self: any, key: string, fn: (old: any) -> any) -> any,
}

export type GoldenKeys = typeof(setmetatable(
	{} :: {
		store: Store?,
		now: () -> number,
		found: { [number]: { [string]: number } },
		loaded: { [number]: boolean },
	},
	GoldenKeys
))

-- store: a DataStore, or nil to keep everything in memory; now: seconds since the epoch.
function GoldenKeys.new(store: Store?, now: () -> number): GoldenKeys
	return setmetatable({ store = store, now = now, found = {}, loaded = {} }, GoldenKeys)
end

local function keyOf(userId: number): string
	return `u_{userId}`
end

-- Only the real keys' ids, each with a number (when it was found).
local function clean(found: any): { [string]: number }
	local out: { [string]: number } = {}
	if type(found) == "table" then
		for id, at in found do
			if type(id) == "string" and Keys.byId[id] then
				out[id] = if type(at) == "number" then at else 0
			end
		end
	end
	return out
end

-- Reads what a player has found (once, when they join). A failed read still lets them play: what
-- they find is merged into the stored set when it's written.
function GoldenKeys.load(self: GoldenKeys, userId: number): { [string]: number }
	local found = self.found[userId] or {}
	if self.store then
		local ok, got = pcall(function()
			return (self.store :: Store):GetAsync(keyOf(userId))
		end)
		if ok then
			for id, at in clean(type(got) == "table" and got.found) do
				found[id] = found[id] or at
			end
		else
			warn("GoldenKeys: couldn't load", userId, got)
		end
	end
	self.found[userId] = found
	self.loaded[userId] = true
	return found
end

-- The keys a player standing at (x, y, z) has just reached (none if they haven't loaded yet).
function GoldenKeys.touch(self: GoldenKeys, userId: number, x: number, y: number, z: number): { any }
	local found = self.found[userId]
	if not found or not self.loaded[userId] then
		return {}
	end
	local got = Keys.near(x, y, z, found)
	for _, k in got do
		found[k.id] = self.now()
	end
	return got
end

-- Writes a player's keys, merged with what's stored (another server may have added some).
function GoldenKeys.write(self: GoldenKeys, userId: number): boolean
	local found = self.found[userId]
	if not self.store or not found then
		return true
	end
	local ok, err = pcall(function()
		(self.store :: Store):UpdateAsync(keyOf(userId), function(old: any): any
			local merged = clean(type(old) == "table" and old.found)
			for id, at in found do
				merged[id] = merged[id] or at
			end
			return { found = merged }
		end)
	end)
	if not ok then
		warn("GoldenKeys: couldn't save", userId, err)
	end
	return ok
end

function GoldenKeys.text(self: GoldenKeys, userId: number): string
	return Keys.encode(self.found[userId] or {})
end

function GoldenKeys.complete(self: GoldenKeys, userId: number): boolean
	return Keys.count(self.found[userId] or {}) >= Keys.TOTAL
end

function GoldenKeys.leave(self: GoldenKeys, userId: number)
	self.found[userId] = nil
	self.loaded[userId] = nil
end

-- ---------------------------------------------------------------------------------------------
-- Roblox

-- The gold title over a Key Master's head.
local function title(character: Model)
	local head = character:FindFirstChild("Head") or character:WaitForChild("Head", 10)
	if not head or head:FindFirstChild("KeyMasterTitle") then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "KeyMasterTitle"
	-- Size, height and distance come from HeadTitles.stack below.
	gui.LightInfluence = 0
	gui.AlwaysOnTop = false
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.LuckiestGuy
	label.TextScaled = true
	label.Text = "🔑 " .. Keys.TITLE
	label.TextColor3 = Color3.fromHex("#ffd23f")
	label.TextStrokeColor3 = Color3.fromHex("#7a4a00")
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

function GoldenKeys.start()
	local QuestHooks = require(script.Parent.QuestHooks) :: any
	local Players = game:GetService("Players")
	local DataStoreService = (require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("FakeDataStore")) :: any)
	local RunService = game:GetService("RunService")

	local store: Store? = nil
	local ok, ds = pcall(function()
		return DataStoreService:GetDataStore(GoldenKeys.STORE)
	end)
	if ok then
		store = ds :: any
	end
	local self = GoldenKeys.new(store, os.time)
	-- Keys found since the last write, per player: written a few seconds later (several keys found
	-- close together make one write) and when they leave.
	local dirty: { [number]: boolean } = {}

	local function show(player: Player)
		player:SetAttribute("GoldenKeys", self:text(player.UserId))
		-- How many they've found, so the key quest is only drawn while keys are left.
		QuestHooks.set(player.UserId, "goldenKeysAll", Keys.count(self.found[player.UserId] or {}))
		local master = self:complete(player.UserId)
		player:SetAttribute("KeyMaster", master)
		if master and player.Character then
			task.spawn(title, player.Character)
		end
	end

	local function join(player: Player)
		player.CharacterAdded:Connect(function(character: Model)
			if player:GetAttribute("KeyMaster") then
				title(character)
			end
		end)
		task.spawn(function()
			self:load(player.UserId)
			if player.Parent then
				show(player)
			end
		end)
	end
	Players.PlayerAdded:Connect(join)
	for _, p in Players:GetPlayers() do
		join(p)
	end
	-- Writes still going (a server shutting down waits for them).
	local writing = 0
	Players.PlayerRemoving:Connect(function(player: Player)
		local id = player.UserId
		if dirty[id] then
			dirty[id] = nil
			writing += 1
			pcall(self.write, self, id)
			writing -= 1
		end
		self:leave(id)
	end)
	game:BindToClose(function()
		for id in dirty do
			dirty[id] = nil
			writing += 1
			task.spawn(function()
				pcall(self.write, self, id)
				writing -= 1
			end)
		end
		local waited = 0
		while writing > 0 and waited < 25 do
			waited += task.wait(0.2)
		end
	end)

	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc < GoldenKeys.EVERY then
			return
		end
		acc = 0
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				local p = root.Position
				local got = self:touch(player.UserId, p.X, p.Y, p.Z)
				if #got > 0 then
					QuestHooks.count(player.UserId, "goldenKeys", #got)
					QuestHooks.crewNews(player.UserId, "🔑", if #got > 1 then `found {#got} Golden Keys` else "found a Golden Key")
					show(player)
					local id = player.UserId
					if not dirty[id] then
						dirty[id] = true
						task.delay(4, function()
							if dirty[id] then
								dirty[id] = nil
								self:write(id)
							end
						end)
					end
				end
			end
		end
	end)
	return self
end

return GoldenKeys
