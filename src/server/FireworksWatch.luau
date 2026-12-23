--!strict
-- New Year's Eve fireworks prize (shared/Fireworks; Kegan's pick 2026-12-23): watching a show from
-- the Hub for WATCH_FOR seconds gives the "Class of 2027" head title and the Fireworks 2027 aura,
-- once (both are kept in their own saves, so a second show, or another server, gives nothing new).
-- The player's "FireworksPrize" attribute then tells their screen to show the prize card.
-- Admin test shows (LiveEvents kind "fireworks") give it to admins only, so Kegan can see the card.
-- Also runs the launch pad (shared/Fireworks.buildPad): E on its post sends a rocket in the
-- player's car colour (player attribute "CarColor", set by server/GetIn) to every screen.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ProximityPromptService = game:GetService("ProximityPromptService")

local Fw = require(ReplicatedStorage.Shared:WaitForChild("Fireworks")) :: any

local FireworksWatch = {}

FireworksWatch.TITLE = "Class of 2027"
FireworksWatch.AURA = "ev_fireworks"
-- Seconds of a show a player must spend near the Hub.
FireworksWatch.WATCH_FOR = 30
local TICK = 2

export type Mods = {
	hasTitle: (userId: number, title: string) -> boolean?, -- nil: not loaded yet
	giveTitle: (userId: number, title: string) -> boolean,
	hasAura: (userId: number, id: string) -> boolean?, -- nil: not loaded yet
	giveAura: (userId: number, id: string) -> boolean,
	admin: (userId: number) -> boolean,
}

-- The admin test show's midnight (server clock), if one is on.
local function testAt(now: number): number?
	local json = workspace:GetAttribute("LiveEvents")
	if type(json) ~= "string" then
		return nil
	end
	local ok, list = pcall(HttpService.JSONDecode, HttpService, json)
	if not ok or type(list) ~= "table" then
		return nil
	end
	for _, e in list do
		if type(e) == "table" and e.kind == "fireworks" and type(e.from) == "number" and type(e.to) == "number" then
			local at = e.from / 1000 + Fw.TEST_LEAD
			if e.to / 1000 > now and now < at + Fw.SHOW then
				return at
			end
		end
	end
	return nil
end

-- Near enough the Hub to watch (flat distance from the square's middle).
function FireworksWatch.near(pos: Vector3): boolean
	local dx, dz = pos.X - Fw.HUB.x, pos.Z - Fw.HUB.z
	return dx * dx + dz * dz <= Fw.WATCH * Fw.WATCH
end

-- One check of every player: seconds watched this show, and the prize once enough.
-- watched[userId] = { at = show, s = seconds }. Returns the user ids given the prize.
function FireworksWatch.tick(mods: Mods, watched: { [number]: any }, now: number, players: { { userId: number, pos: Vector3? } }): { number }
	local given = {}
	local test = testAt(now)
	local s = Fw.state(now, test)
	if s.phase ~= "show" then
		return given
	end
	for _, p in players do
		local uid = p.userId
		if p.pos and FireworksWatch.near(p.pos) and (not s.test or mods.admin(uid)) then
			local w = watched[uid]
			if not w or w.at ~= s.at then
				w = { at = s.at, s = 0, done = false }
				watched[uid] = w
			end
			w.s += TICK
			if w.s >= FireworksWatch.WATCH_FOR and not w.done then
				local hasT = mods.hasTitle(uid, FireworksWatch.TITLE)
				local hasA = mods.hasAura(uid, FireworksWatch.AURA)
				if hasT ~= nil and hasA ~= nil then
					local new = false
					if not hasT and mods.giveTitle(uid, FireworksWatch.TITLE) then
						new = true
					end
					if not hasA and mods.giveAura(uid, FireworksWatch.AURA) then
						new = true
					end
					w.done = true
					if new then
						table.insert(given, uid)
					end
				end
			end
		end
	end
	return given
end

-- The launch pad: one rocket per player every LAUNCH_WAIT seconds, and no more than one every
-- GAP seconds from the whole server (a crowd mashing E stays a nice rhythm, not a wall of shells).
local GAP = 0.5
local function launchPad()
	local remote = Instance.new("RemoteEvent")
	remote.Name = Fw.LAUNCH_REMOTE
	remote.Parent = ReplicatedStorage
	local last: { [number]: number } = {}
	local lastAny = 0
	Players.PlayerRemoving:Connect(function(p: Player)
		last[p.UserId] = nil
	end)
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, player: Player)
		if prompt.Name ~= Fw.LAUNCH_PROMPT then
			return
		end
		local at = prompt:GetAttribute("LaunchAt")
		if typeof(at) ~= "Vector3" then
			return
		end
		local now = os.clock()
		local since = now - (last[player.UserId] or -math.huge)
		if since < Fw.LAUNCH_WAIT then
			remote:FireClient(player, "wait", Fw.LAUNCH_WAIT - since)
			return
		end
		if now - lastAny < GAP then
			return
		end
		last[player.UserId] = now
		lastAny = now
		local color = player:GetAttribute("CarColor")
		if type(color) ~= "string" or not string.match(color, "^#%x%x%x%x%x%x$") then
			color = Fw.COLORS[math.random(1, #Fw.COLORS)]
		end
		remote:FireAllClients("launch", at, color, math.random(1, 2 ^ 30))
	end)
end

function FireworksWatch.start(mods: Mods)
	if os.time() > Fw.DRESS_TO then
		return
	end
	launchPad()
	local watched: { [number]: any } = {}
	Players.PlayerRemoving:Connect(function(p: Player)
		watched[p.UserId] = nil
	end)
	task.spawn(function()
		while os.time() <= Fw.DRESS_TO do
			task.wait(TICK)
			local list = {}
			for _, p in Players:GetPlayers() do
				local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				table.insert(list, { userId = p.UserId, pos = if root then root.Position else nil })
			end
			local ok, given = pcall(FireworksWatch.tick, mods, watched, workspace:GetServerTimeNow(), list)
			if not ok then
				warn("[Cartopia] fireworks prize:", given)
			else
				for _, uid in given do
					local p = Players:GetPlayerByUserId(uid)
					if p then
						p:SetAttribute("FireworksPrize", os.time())
					end
				end
			end
		end
	end)
end

return FireworksWatch
