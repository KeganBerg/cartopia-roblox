--!strict
-- The Lantern Trail's field lamps on the server (shared/Lantern; client/Popups/Lantern draws them
-- and asks). From midnight till dawn, on the trail's last step, a player at a lamp lights it. The
-- server keeps how many burn tonight, in the diary's order: the right one lights, a wrong one puts
-- them all out (and no more tries till the next night), dawn puts them out too. All five lit marks
-- the quest's state (server/SideQuests mark: saved with their quests), which lets the last step
-- finish the secret.
--
--   Lantern  RemoteEvent  client -> server: ("light", lamp id)
--                         server -> client: ("lit", how many burn) or ("out")
--   Player attribute LanternLit: "<night id>:<how many burn>" (-1: put out that night)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Lantern = require(Shared:WaitForChild("Lantern")) :: any
local Quests = require(Shared:WaitForChild("SideQuests")) :: any
local clock = require(Shared:WaitForChild("Game"):WaitForChild("clock")) :: any

local Server = {}

function Server.start(remotes: Instance, sideQuests: any)
	local event = Instance.new("RemoteEvent")
	event.Name = "Lantern"
	event.Parent = remotes
	local q = Quests.byId.lantern
	local step = 0
	for i, s in q.steps do
		if s.needs == Lantern.LIT_KEY then
			step = i
		end
	end
	local tonight: { [number]: { night: number, lit: number } } = {}
	local last: { [number]: number } = {}

	local function show(player: Player, night: number, lit: number)
		player:SetAttribute("LanternLit", `{night}:{lit}`)
	end

	event.OnServerEvent:Connect(function(player: Player, action: any, id: any)
		if action ~= "light" or type(id) ~= "string" then
			return
		end
		local t = os.clock()
		if t - (last[player.UserId] or 0) < 0.4 then
			return
		end
		last[player.UserId] = t
		local uid = player.UserId
		local p = sideQuests.progress[uid]
		local st = sideQuests.state[uid]
		local now = DateTime.now().UnixTimestampMillis
		local night = Quests.nightId(now)
		if not p or not st or (p.lantern or 0) ~= step or not clock.isNight(now) or not Lantern.midnight(clock.dayPhase(now)) then
			return
		end
		-- (Put out already tonight: till tomorrow night.)
		if (st[Lantern.OUT_KEY] or -1) >= night then
			return
		end
		local i = Lantern.lampIndex(id)
		local layout = Lantern.current()
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not i or not layout or not root then
			return
		end
		local spot = layout.lamps[i]
		local r = Lantern.NEAR + 4
		if (root.Position.X - spot.x) ^ 2 + (root.Position.Z - spot.z) ^ 2 > r * r then
			return
		end
		local mine = tonight[uid]
		if not mine or mine.night ~= night then
			mine = { night = night, lit = 0 }
			tonight[uid] = mine
		end
		local what = Lantern.decide(mine.lit, id)
		if what == "lit" then
			mine.lit += 1
			show(player, night, mine.lit)
			event:FireClient(player, "lit", mine.lit)
			if mine.lit >= #Lantern.LAMPS then
				sideQuests:mark(uid, Lantern.LIT_KEY, 1)
			end
		elseif what == "out" then
			mine.lit = 0
			sideQuests:mark(uid, Lantern.OUT_KEY, night)
			show(player, night, -1)
			event:FireClient(player, "out")
		end
	end)

	-- Dawn puts tonight's lamps out (unless all five burn: then the trail's done).
	task.spawn(function()
		while true do
			task.wait(5)
			local now = DateTime.now().UnixTimestampMillis
			if clock.isNight(now) and Lantern.midnight(clock.dayPhase(now)) then
				-- (Put out tonight before they rejoined: still out.)
				local night = Quests.nightId(now)
				for _, player in Players:GetPlayers() do
					local st = sideQuests.state[player.UserId]
					if st and (st[Lantern.OUT_KEY] or -1) >= night and player:GetAttribute("LanternLit") ~= `{night}:-1` then
						show(player, night, -1)
					end
				end
				continue
			end
			for uid, mine in tonight do
				local player = Players:GetPlayerByUserId(uid)
				tonight[uid] = nil
				if player and mine.lit < #Lantern.LAMPS then
					player:SetAttribute("LanternLit", nil)
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		tonight[player.UserId] = nil
		last[player.UserId] = nil
	end)
end

return Server
