--!strict
-- Side Quests on the server (the quests are shared/SideQuests; client/SideQuests draws them): every
-- quarter second it checks where each player's character is and moves their quests on. The server
-- decides, so a spot can't be reached from far away, and it pays each quest once.
--
-- Progress is kept in the "SideQuests_v1" DataStore under "u_<user id>" ({ p = { [id] = step } }),
-- merged with UpdateAsync (the furthest step wins, so two servers never undo one), and shown to the
-- client in the player's "SideQuests" attribute ("cows=2,pie=99"; nil until loaded). Each change
-- also sets "SideQuestNote" ("<n>|<quest id>|<event>|<text>") for the client's banner. A finished
-- secret quest's title shows over the player's head (the last one they found).
-- Without DataStores (tests, the emulator) it all lives in memory.

local roblox: any = (getfenv(1) :: any).game
local Quests = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("SideQuests"))
		else (require :: any)("../shared/SideQuests")
) :: any

-- Crew credit for a finished quest (server/QuestHooks; does nothing in tests).
local QuestHooks = (if roblox then require(script.Parent.QuestHooks) else (require :: any)("./QuestHooks")) :: any
local IceCave = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("IceCave"))
		else (require :: any)("../shared/IceCave")
) :: any

local Catacombs = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Catacombs"))
		else (require :: any)("../shared/Catacombs")
) :: any

local ThemePark = (
	if roblox
		then require(roblox:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("ThemePark"))
		else (require :: any)("../shared/ThemePark")
) :: any

local warn: (...any) -> () = (warn :: any) or print

local SideQuests = {}
SideQuests.__index = SideQuests

SideQuests.STORE = "SideQuests_v1"
SideQuests.EVERY = 0.25

export type Store = {
	GetAsync: (self: any, key: string) -> any,
	UpdateAsync: (self: any, key: string, fn: (old: any) -> any) -> any,
}

-- pay(userId, quest, bundleOnly): gives the quest's reward (its pay and its prize), true if it went
-- in (the town must be open). bundleOnly: only its prize bundle (shared/SideQuests prize with an
-- aura), for a player who finished the quest before the bundle was added.
export type Pay = (userId: number, quest: any, bundleOnly: boolean?) -> boolean

export type SideQuests = typeof(setmetatable(
	{} :: {
		store: Store?,
		pay: Pay,
		progress: { [number]: { [string]: number } },
		-- The prize bundles paid ({ [quest id] = true }; saved as "b" beside "p").
		bundles: { [number]: { [string]: boolean } },
		-- Other things a quest keeps ({ ["<quest>.night"] = the night its last step was reached,
		-- ["star.ranger"] = 1 once that radio's tuned... }; saved as "s"; the bigger number wins).
		state: { [number]: { [string]: number } },
		-- The night it is now (shared/SideQuests nightId), stamped on the nightly quests' steps.
		nightNow: number?,
		loaded: { [number]: boolean },
		woken: { [number]: boolean }, -- just marked: looked at once wherever they are
		busy: { [number]: boolean },
		-- A timed step's clock ({ [quest id] = { step, the time it runs out } }; not saved: a run
		-- left part way starts again from where it starts, shared/SideQuests.restartAt).
		legs: { [number]: { [string]: { step: number, ends: number } } },
		-- The time now, for the legs (the server's clock; tests set their own).
		now: () -> number,
	},
	SideQuests
))

function SideQuests.new(store: Store?, pay: Pay): SideQuests
	return setmetatable({ store = store, pay = pay, progress = {}, bundles = {}, state = {}, loaded = {}, woken = {}, busy = {}, legs = {}, now = os.clock }, SideQuests)
end

local function keyOf(userId: number): string
	return `u_{userId}`
end

local function clean(p: any): { [string]: number }
	local out: { [string]: number } = {}
	if type(p) == "table" then
		for id, s in p do
			if type(id) == "string" and Quests.byId[id] and type(s) == "number" then
				out[id] = math.clamp(math.floor(s), 0, Quests.DONE)
			end
		end
	end
	return out
end

local function cleanBundles(b: any): { [string]: boolean }
	local out: { [string]: boolean } = {}
	if type(b) == "table" then
		for id, v in b do
			if type(id) == "string" and Quests.byId[id] and v == true then
				out[id] = true
			end
		end
	end
	return out
end

local function cleanState(t: any): { [string]: number }
	local out: { [string]: number } = {}
	if type(t) == "table" then
		for k, v in t do
			if type(k) == "string" and #k <= 40 and string.match(k, "^[%w_]+%.[%w_]+$") and type(v) == "number" and v == v and math.abs(v) < 1e12 then
				out[k] = math.floor(v)
			end
		end
	end
	return out
end

-- A quest with a prize bundle (an aura in its prize).
function SideQuests.hasBundle(q: any): boolean
	return q ~= nil and q.prize ~= nil and q.prize.aura ~= nil
end

function SideQuests.load(self: SideQuests, userId: number): { [string]: number }
	local p = self.progress[userId] or {}
	local b = self.bundles[userId] or {}
	local st = self.state[userId] or {}
	if self.store then
		local ok, got = pcall(function()
			return (self.store :: Store):GetAsync(keyOf(userId))
		end)
		if ok then
			for id, s in clean(type(got) == "table" and got.p) do
				p[id] = math.max(p[id] or 0, s)
			end
			for id in cleanBundles(type(got) == "table" and got.b) do
				b[id] = true
			end
			for k, v in cleanState(type(got) == "table" and got.s) do
				st[k] = math.max(st[k] or v, v)
			end
		else
			warn("SideQuests: couldn't load", userId, got)
		end
	end
	self.progress[userId] = p
	self.bundles[userId] = b
	self.state[userId] = st
	self.loaded[userId] = true
	return p
end

function SideQuests.write(self: SideQuests, userId: number): boolean
	local p = self.progress[userId]
	if not self.store or not p then
		return true
	end
	local ok, err = pcall(function()
		(self.store :: Store):UpdateAsync(keyOf(userId), function(old: any): any
			local merged = clean(type(old) == "table" and old.p)
			for id, s in p do
				merged[id] = math.max(merged[id] or 0, s)
			end
			local paid = cleanBundles(type(old) == "table" and old.b)
			for id in self.bundles[userId] or {} do
				paid[id] = true
			end
			local kept = cleanState(type(old) == "table" and old.s)
			for k, v in self.state[userId] or {} do
				kept[k] = math.max(kept[k] or v, v)
			end
			return { p = merged, b = paid, s = kept }
		end)
	end)
	if not ok then
		warn("SideQuests: couldn't save", userId, err)
	end
	return ok
end

-- A player at (x, z), their middle at height y: moves their quests on. Returns the changes made ({ id, step, event }). A
-- quest that finishes is written and paid before it's marked done for good; if the pay can't go in
-- (their town isn't open yet) it stays one step short, to finish next time they're there.
function SideQuests.touch(self: SideQuests, userId: number, x: number, z: number, y: number?, flags: { [string]: boolean }?): { any }
	local p = self.progress[userId]
	if not p or not self.loaded[userId] or self.busy[userId] then
		return {}
	end
	local made = {}
	for _, c in Quests.move(p, x, z, y, flags) do
		if c.event == "finish" then
			local before = p[c.id] or 0
			local q = Quests.byId[c.id]
			self.busy[userId] = true
			-- Paid first, then saved: a save that kept DONE before the pay went in (their town not
			-- open yet) would leave the quest done for good and never paid. If this save fails,
			-- DONE stays here and goes in with the next save (dirty in start), so it can't pay twice.
			local paid = self.pay(userId, q)
			if paid then
				p[c.id] = Quests.DONE
				-- (Its prize bundle went in with the pay.)
				if SideQuests.hasBundle(q) then
					local b = self.bundles[userId] or {}
					b[c.id] = true
					self.bundles[userId] = b
				end
				self:write(userId)
			end
			self.busy[userId] = nil
			if not paid then
				p[c.id] = before
				continue
			end
			-- A side quest done counts for the player's crew as a race.
			QuestHooks.crewAct(userId, "side")
			QuestHooks.crewNews(userId, "🗺️", "finished a side quest")
		else
			p[c.id] = c.step
			-- (A timed step next: its clock starts now.)
			local st = Quests.byId[c.id].steps[c.step]
			if st and st.timed then
				self:startLeg(userId, c.id, c.step, st.timed)
			end
		end
		-- (A nightly quest's step: the night it was reached, so the next needs a new one.)
		if self.nightNow and table.find(Quests.NIGHTLY, c.id) then
			local st = self.state[userId]
			if st then
				st[`{c.id}.night`] = math.max(st[`{c.id}.night`] or self.nightNow, self.nightNow)
			end
		end
		table.insert(made, c)
	end
	return made
end

-- Starts a timed step's clock (shared/SideQuests Step.timed).
function SideQuests.startLeg(self: SideQuests, userId: number, id: string, step: number, secs: number)
	local l = self.legs[userId] or {}
	l[id] = { step = step, ends = self.now() + secs }
	self.legs[userId] = l
end

-- Whether a timed step's clock is still going.
function SideQuests.legOn(self: SideQuests, userId: number, id: string, step: number): boolean
	local l = self.legs[userId]
	local leg = l and l[id]
	return leg ~= nil and leg.step == step and self.now() <= leg.ends
end

-- A player whose timed step's time has run out (or who's lost it: a new server) starts its run
-- again by going back to where it starts (shared/SideQuests.restartAt). Returns the runs started
-- again: { id, step, event = "retry" }.
function SideQuests.retry(self: SideQuests, userId: number, x: number, z: number, y: number?, driving: boolean?): { any }
	local p = self.progress[userId]
	local out = {}
	if not p or not self.loaded[userId] then
		return out
	end
	for id, step in p do
		local q = Quests.byId[id]
		local st = q and q.steps[step]
		if not st or not st.timed or self:legOn(userId, id, step) then
			continue
		end
		-- (One that starts in your car starts again in it too: shared/SideQuests Quest.driving.)
		if q.driving and step == 1 and not driving then
			continue
		end
		local rx, _, rz = Quests.restartAt(q, step)
		if rx == nil or (x - rx) ^ 2 + (z - (rz :: number)) ^ 2 > Quests.REACH ^ 2 then
			continue
		end
		if st.band and (y == nil or y < st.band[1] or y > st.band[2]) then
			continue
		end
		self:startLeg(userId, id, step, st.timed)
		table.insert(out, { id = id, step = step, event = "retry" })
	end
	return out
end

-- The player's timed steps' clocks, for their "QuestLeg" attribute: "fares=3:1234.5,..." (the
-- quest, its step and when it runs out on the server's clock), "" for none.
function SideQuests.legText(self: SideQuests, userId: number): string
	local parts = {}
	local p = self.progress[userId] or {}
	for id, leg in self.legs[userId] or {} do
		if p[id] == leg.step then
			table.insert(parts, `{id}={leg.step}:{string.format("%.1f", leg.ends)}`)
		end
	end
	table.sort(parts)
	return table.concat(parts, ",")
end

-- The flags steps can need (Step.needs): the ice cave's vault open (set by client/IceCave's puzzle on
-- the server), each Catacombs level done (the next level's quest needs the one before), and the
-- Rooftop Run done (the Sky Climb starts at its crow's nest), Hollow Pines Funland's power on, and the
-- shipwreck cove's Brass Key taken and vault opened (server/Cove).
-- state: the player's quest state (SideQuests.mark: each key above 0 is a flag of its own name);
-- night: whether it's night now and which (shared/SideQuests nightId): "Night", "Midnight" (from
-- midnight till dawn, night.mid) and "NewNight:<id>"
-- for a nightly quest whose last step was reached on an earlier night.
-- legs: the timed steps whose clock is still going ({ [quest id] = true }): "Leg:<id>".
function SideQuests.flags(p: { [string]: number }, iceVault: boolean, parkPower: boolean?, coveKey: boolean?, coveVault: boolean?, state: { [string]: number }?, night: { on: boolean, id: number, mid: boolean? }?, legs: { [string]: boolean }?): { [string]: boolean }
	local f: { [string]: boolean } = {
		IceVault = iceVault,
		ParkPower = parkPower == true,
		CoveKey = coveKey == true,
		CoveVault = coveVault == true,
		Cata1 = (p.cata1 or 0) >= Quests.DONE,
		Cata2 = (p.cata2 or 0) >= Quests.DONE,
		Cata3 = (p.cata3 or 0) >= Quests.DONE,
		Rooftop = (p.rooftop or 0) >= Quests.DONE,
	}
	for k, v in state or {} do
		if v > 0 then
			f[k] = true
		end
	end
	if night then
		f.Night = night.on
		-- (From midnight till dawn: the Lantern Trail's miller walks, shared/Lantern.)
		f.Midnight = night.on and night.mid == true
		for _, id in Quests.NIGHTLY do
			local last = (state or {})[`{id}.night`]
			f[`NewNight:{id}`] = night.on and (last == nil or night.id > last)
		end
	end
	for id, on in legs or {} do
		f[`Leg:{id}`] = on
	end
	return f
end

-- Whether the server checks quest spots for a player at (x, z): out past the mountains, where most
-- quests are, and at the ice cave in the pass, the Catacombs' shack in the south-east woods, the theme
-- park, the Star Circle's crater and the inland quest spots (tests/walkthrough: every spot is watched).
function SideQuests.watched(x: number, z: number): boolean
	return math.max(math.abs(x), math.abs(z)) >= 4600 or IceCave.near(x, z) or Catacombs.nearShack(x, z) or ThemePark.near(x, z) or Quests.nearCrater(x, z) or Quests.nearInland(x, z)
end

-- Whether one of their quests is on a step that's done wherever they are (a story race won, then
-- driven on out of the watched places: play-test 3, the highway race finishing toward Highvale).
function SideQuests.awaitsAnywhere(p: { [string]: number }?): boolean
	for id, step in p or {} do
		local q = Quests.byId[id]
		local st = q and q.steps[step]
		if st and st.anywhere then
			return true
		end
	end
	return false
end

-- Sets a player's quest state key (kept, the bigger number wins) and saves it. Whether it changed.
function SideQuests.mark(self: SideQuests, userId: number, key: string, value: number): boolean
	local st = self.state[userId]
	if not st or not self.loaded[userId] or (st[key] or -math.huge) >= value then
		return false
	end
	st[key] = value
	self.woken[userId] = true
	self:write(userId)
	return true
end

function SideQuests.text(self: SideQuests, userId: number): string
	return Quests.encode(self.progress[userId] or {})
end

-- The title of the last secret quest they finished (in the list's order), or nil.
function SideQuests.title(self: SideQuests, userId: number): string?
	local p = self.progress[userId] or {}
	local got: string? = nil
	for _, q in Quests.LIST do
		if q.title and (p[q.id] or 0) >= Quests.DONE then
			got = q.title
		end
	end
	return got
end

-- Pays the prize bundles of secrets this player finished before the bundles were added (each once,
-- saved before it's marked). Returns the quest ids paid now.
function SideQuests.catchUp(self: SideQuests, userId: number): { string }
	local p = self.progress[userId]
	local b = self.bundles[userId]
	local made = {}
	if not p or not b or not self.loaded[userId] or self.busy[userId] then
		return made
	end
	for _, q in Quests.LIST do
		if not SideQuests.hasBundle(q) or b[q.id] or (p[q.id] or 0) < Quests.DONE then
			continue
		end
		self.busy[userId] = true
		local ok, paid = pcall(self.pay, userId, q, true)
		if ok and paid then
			b[q.id] = true
			self:write(userId)
			table.insert(made, q.id)
		end
		self.busy[userId] = nil
		if not (ok and paid) then
			break -- (their town or rolls aren't ready yet: next time)
		end
	end
	return made
end

-- Whether a prize bundle is still owed to this player.
function SideQuests.owed(self: SideQuests, userId: number): boolean
	local p = self.progress[userId]
	local b = self.bundles[userId]
	if not p or not b then
		return false
	end
	for _, q in Quests.LIST do
		if SideQuests.hasBundle(q) and not b[q.id] and (p[q.id] or 0) >= Quests.DONE then
			return true
		end
	end
	return false
end

function SideQuests.leave(self: SideQuests, userId: number)
	self.progress[userId] = nil
	self.bundles[userId] = nil
	self.state[userId] = nil
	self.loaded[userId] = nil
	self.busy[userId] = nil
	self.woken[userId] = nil
	self.legs[userId] = nil
end

-- ---------------------------------------------------------------------------------------------
-- Roblox

local function showTitle(character: Model, text: string?)
	local head = character:FindFirstChild("Head") or character:WaitForChild("Head", 10)
	if not head then
		return
	end
	local old = head:FindFirstChild("SideQuestTitle")
	if old then
		old:Destroy()
	end
	if not text then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "SideQuestTitle"
	gui.LightInfluence = 0
	gui.AlwaysOnTop = false
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.LuckiestGuy
	label.TextScaled = true
	label.Text = "🔍 " .. text
	label.TextColor3 = Color3.fromHex("#9be7ff")
	label.TextStrokeColor3 = Color3.fromHex("#0b3954")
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

function SideQuests.start(pay: Pay)
	local Players = game:GetService("Players")
	local DataStoreService = game:GetService("DataStoreService")
	local RunService = game:GetService("RunService")
	local clock = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Game"):WaitForChild("clock")) :: any
	local Lantern = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Lantern")) :: any

	local store: Store? = nil
	local ok, ds = pcall(function()
		return DataStoreService:GetDataStore(SideQuests.STORE)
	end)
	if ok then
		store = ds :: any
	end
	local self = SideQuests.new(store, pay)
	local dirty: { [number]: boolean } = {}
	local notes = 0

	local function show(player: Player)
		player:SetAttribute("SideQuests", self:text(player.UserId))
		local t = self:title(player.UserId)
		player:SetAttribute("SideQuestTitle", t)
		if player.Character then
			task.spawn(showTitle, player.Character, t)
		end
	end

	local function join(player: Player)
		player.CharacterAdded:Connect(function(character: Model)
			showTitle(character, player:GetAttribute("SideQuestTitle") :: string?)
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

	-- Owed prize bundles (see catchUp): tried every 10 seconds until they go in, with the prize
	-- card's note ("<n>|<quest id>|bundle|").
	task.spawn(function()
		while true do
			task.wait(10)
			for _, player in Players:GetPlayers() do
				local id = player.UserId
				if not self:owed(id) then
					continue
				end
				task.spawn(function()
					for _, qid in self:catchUp(id) do
						if player.Parent then
							notes += 1
							player:SetAttribute("SideQuestNote", `{notes}|{qid}|bundle|`)
							task.wait(1)
						end
					end
				end)
			end
		end
	end)

	-- (The legs' clock: the server's, which each client reads too.)
	self.now = function(): number
		return workspace:GetServerTimeNow()
	end
	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc < SideQuests.EVERY then
			return
		end
		acc = 0
		-- (The town clock's night: game/clock, the same for everyone.)
		local now = DateTime.now().UnixTimestampMillis
		local night = { on = clock.isNight(now), id = Quests.nightId(now), mid = Lantern.midnight(clock.dayPhase(now)) }
		self.nightNow = night.id
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not root then
				continue
			end
			local pos = root.Position
			-- Only out past the mountains, where every quest is (and at the ice cave in the pass,
			-- the Catacombs' shack in the south-east woods, the theme park and the Star Circle's crater).
			-- (Or just after something marked their state: a secret begun by its flag alone, wherever they
			-- are, the Breakaway seen on the Country Loop.)
			if not SideQuests.watched(pos.X, pos.Z) and not SideQuests.awaitsAnywhere(self.progress[player.UserId]) and not self.woken[player.UserId] then
				continue
			end
			-- (Nor down in the Endless Depths, far under the city: a giver overhead isn't near.)
			if player:GetAttribute("DepthsRun") ~= nil then
				continue
			end
			local id = player.UserId
			if self.busy[id] then
				continue
			end
			self.woken[id] = nil
			-- (touch yields while a finished quest is written and paid: off the Heartbeat.)
			task.spawn(function()
				-- (A timed step's run, started again where it starts once its time's run out.)
				local driving = player:GetAttribute("Driving") == true
				local made = self:retry(id, pos.X, pos.Z, pos.Y, driving)
				local legs: { [string]: boolean } = {}
				for qid, step in self.progress[id] or {} do
					legs[qid] = self:legOn(id, qid, step)
				end
				local flags = SideQuests.flags(self.progress[id] or {}, player:GetAttribute("IceVault") == true, player:GetAttribute("ParkPower") == true, player:GetAttribute("CoveKey") == true, player:GetAttribute("CoveVault") == true, self.state[id], night, legs)
				flags.Driving = driving
				-- (Mango Key's Turtle Night: after dark and on foot, no car lights on the sand.)
				flags.NightWalk = night.on and not driving
				-- (Snowcrest Peaks' Plough the Pass: at the wheel of the depot's snowcat, server/SnowQuests.)
				flags.Snowcat = driving and player:GetAttribute("Rental") == "snowcat"
				for _, c in self:touch(id, pos.X, pos.Z, pos.Y, flags) do
					table.insert(made, c)
				end
				local legText = self:legText(id)
				if player:GetAttribute("QuestLeg") ~= legText then
					player:SetAttribute("QuestLeg", legText)
				end
				if #made == 0 or not player.Parent then
					return
				end
				for _, c in made do
					local q = Quests.byId[c.id]
					local text = if c.event == "start" then (q.giver and q.giver.say or "") else (Quests.hint(q, c.step) or "")
					if c.event == "finish" then
						-- (A secret quest's last spot has its own words first.)
						text = if q.secret then q.steps[#q.steps].text .. "\n" .. q.finish else q.finish
					end
					notes += 1
					player:SetAttribute("SideQuestNote", `{notes}|{c.id}|{c.event}|{text}`)
				end
				show(player)
				if not dirty[id] then
					dirty[id] = true
					task.delay(4, function()
						if dirty[id] then
							dirty[id] = nil
							self:write(id)
						end
					end)
				end
			end)
		end
	end)
	return self
end

return SideQuests
