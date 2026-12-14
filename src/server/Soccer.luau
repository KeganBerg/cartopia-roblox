--!strict
-- Car Soccer's ball, goals, scoreboard and 1 v 1 matches (the pitch is shared/SoccerField, built
-- by server/World; the match rules are shared/SoccerMatch).
-- With no match on, anyone near the ball, in their car or on foot, knocks it the way they're going
-- (SoccerField.kick) for practice. Two players in their cars on the two join pads start a match:
-- their cars go to kick-off, the gates shut and everyone else on the pitch is moved off (cars to
-- the car park, people on foot to the home stand). Only the two can touch the ball until it's over.
-- Just for fun: no rewards.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local SoccerField = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("SoccerField")) :: any

local SoccerMatch = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("SoccerMatch")) :: any
local QuestHooks = require(script.Parent.QuestHooks) :: any

local Soccer = {}

local KICK_GAP = 0.25 -- seconds between one player's kicks
local RESET_AFTER = 2.5 -- seconds after a goal
local IDLE_RESET = 90 -- a ball left lying off the middle this long goes back

local TICK = 0.2 -- seconds between match checks

-- remotes: ReplicatedStorage's remotes folder (announcements go out on server/HubEvents' remote).
function Soccer.start(world: Instance, remotes: Instance?)
	local pitch = world:FindFirstChild("Soccer")
	if not pitch then
		return
	end
	local holder = Instance.new("Model")
	holder.Name = "SoccerBall"
	holder.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	holder.Parent = world
	local ball = SoccerField.ball(holder)
	pcall(function()
		ball:SetNetworkOwner(nil)
	end)
	local home = ball.CFrame
	local board = pitch:FindFirstChild("Scoreboard")
	local gui = board and board:FindFirstChild("Score")
	local match = SoccerMatch.new()
	local names: { [number]: string } = {}
	local lastKicker: Player? = nil
	local lastKick: { [Player]: number } = {}
	local frozenUntil = 0
	local idleSince = os.clock()

	-- Announcements to players near the stadium (client/HubEvents shows them as toasts).
	local remote: RemoteEvent? = nil
	local function toast(player: Player, text: string)
		if not remote and remotes then
			remote = remotes:FindFirstChild("HubEvent") :: RemoteEvent?
		end
		if remote then
			remote:FireClient(player, { op = "toast", text = text })
		end
	end
	local function rootOf(player: Player): BasePart?
		local character = player.Character
		return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	end
	local function toastNear(text: string)
		for _, player in Players:GetPlayers() do
			local root = rootOf(player)
			if root and SoccerField.covers(root.Position.X, root.Position.Z, 250) then
				toast(player, text)
			end
		end
	end
	local function nameOf(id: number?): string
		return if id then names[id] or "?" else "?"
	end

	local function show(line: string?)
		if not gui then
			return
		end
		local blue, orange, text = gui:FindFirstChild("Blue"), gui:FindFirstChild("Orange"), gui:FindFirstChild("Line")
		if blue then
			(blue :: TextLabel).Text = tostring(match.score.blue)
		end
		if orange then
			(orange :: TextLabel).Text = tostring(match.score.orange)
		end
		if text then
			(text :: TextLabel).Text = line or "Stop on BLUE and ORANGE to play 1 v 1!"
		end
	end
	-- The signs over the join pads.
	local function signs()
		for _, side in { "blue", "orange" } do
			local anchor = pitch:FindFirstChild(if side == "blue" then "PadBlue" else "PadOrange")
			local label = anchor and anchor:FindFirstChild("Sign") and (anchor :: any).Sign:FindFirstChild("Text")
			if label then
				local id = match[side]
				local SIDE = string.upper(side)
				label.Text = if SoccerMatch.locked(match) or match.phase == "over" then `{SIDE}: {nameOf(id)}` elseif id then `{SIDE}: {nameOf(id)}  WAITING...` else `STOP HERE TO PLAY {SIDE}`
			end
		end
	end
	-- The bars across the gates: shut (solid, glowing) while a match is on.
	local function gates(shut: boolean)
		for _, p in pitch:GetChildren() do
			if p.Name == "GateBar" and p:IsA("BasePart") then
				p.Transparency = if shut then 0.45 else 1
				p.CanCollide = shut
			end
		end
	end

	local function reset()
		ball.AssemblyLinearVelocity = Vector3.zero
		ball.AssemblyAngularVelocity = Vector3.zero
		ball.CFrame = home + Vector3.new(0, 6, 0)
		idleSince = os.clock()
	end

	local function cheer(side: string)
		for _, p in pitch:GetChildren() do
			if p.Name == "Confetti" and p:IsA("BasePart") then
				-- The goal the ball went into: the scoring side's opponent's end.
				local west = p.Position.X < SoccerField.CX
				if (side == "orange") == west then
					local e = p:FindFirstChildOfClass("ParticleEmitter")
					if e then
						e.Enabled = true
						task.delay(0.7, function()
							e.Enabled = false
						end)
					end
				end
			end
		end
	end

	-- Puts a player (and their car, which is part of their character) at `at`, facing `look`.
	local function move(player: Player, at: Vector3, look: Vector3)
		local character = player.Character
		local root = rootOf(player)
		if not character or not root then
			return
		end
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
		character:PivotTo(CFrame.lookAt(at, at + look))
	end
	-- The two players to their kick-off spots, facing the ball.
	local function kickoff()
		for _, side in { "blue", "orange" } do
			local id = match[side]
			local player = id and Players:GetPlayerByUserId(id)
			if player then
				local x, z, dx = SoccerField.kickoff(side)
				move(player, Vector3.new(x, SoccerField.TOP + 5, z), Vector3.new(dx, 0, 0))
			end
		end
	end
	-- Everyone else on the pitch while a match is on: cars to the car park, people on foot up to
	-- the home stand.
	local function clearPitch()
		local cars, walkers = 0, 0
		for _, player in Players:GetPlayers() do
			local root = rootOf(player)
			if not root or SoccerMatch.allowed(match, player.UserId) then
				continue
			end
			local at = root.Position
			if not SoccerField.onPitch(at.X, at.Z) then
				continue
			end
			if (player.Character :: Model):FindFirstChild("Car") then
				cars += 1
				local x, z = SoccerField.parkOut(cars)
				move(player, Vector3.new(x, SoccerField.PARK.top + 5, z), Vector3.new(0, 0, 1))
			else
				walkers += 1
				local x, y, z = SoccerField.seatOut(walkers)
				move(player, Vector3.new(x, y + 3, z), Vector3.new(0, 0, -1))
			end
			toast(player, "⚽ A match is on! Watch it from the stands.")
		end
	end

	local function onEvents(events: { any })
		for _, e in events do
			if e.kind == "join" then
				local player = Players:GetPlayerByUserId(e.id)
				if player then
					names[e.id] = player.DisplayName
					local SIDE = string.upper(e.side)
					toast(player, if match[SoccerMatch.other(e.side)] then `⚽ You're {SIDE}! Get ready...` else `⚽ You're {SIDE}! Waiting for someone to stop on {string.upper(SoccerMatch.other(e.side))}.`)
				end
			elseif e.kind == "countdown" then
				reset()
				kickoff()
				gates(true)
				clearPitch()
				frozenUntil = math.huge
				show(`{nameOf(match.blue)} vs {nameOf(match.orange)}`)
				toastNear(`⚽ Car Soccer: {nameOf(match.blue)} vs {nameOf(match.orange)}! Kick-off in {SoccerMatch.COUNTDOWN}...`)
			elseif e.kind == "cancel" then
				gates(false)
				frozenUntil = 0
				show("Match called off")
			elseif e.kind == "start" then
				frozenUntil = 0
				idleSince = os.clock()
				show("GO! First to " .. SoccerField.WIN .. " wins")
			elseif e.kind == "finish" then
				frozenUntil = math.huge
				gates(false)
				local winner = if e.winner then match[e.winner] else nil
				-- A match played counts for both players' crews as a race, a win as a race won.
				for _, side in { "blue", "orange" } do
					local id = match[side]
					if type(id) == "number" then
						QuestHooks.crewAct(id, "soccer", e.winner == side)
					end
				end
				if type(winner) == "number" then
					QuestHooks.crewNews(winner, "⚽", "won a Car Soccer match")
				end
				if e.winner then
					local SIDE = string.upper(e.winner)
					show(`🏆 {SIDE} WINS! {nameOf(winner)}`)
					toastNear(`🏆 {nameOf(winner)} won Car Soccer {match.score[e.winner]}-{match.score[SoccerMatch.other(e.winner)]}!`)
					ball:SetAttribute("Wins", ((ball:GetAttribute("Wins") or 0) :: number) + 1)
				else
					show("It's a draw!")
					toastNear("⚽ Car Soccer ended in a draw!")
				end
			elseif e.kind == "reset" then
				frozenUntil = 0
				reset()
				show()
			end
		end
		signs()
	end

	show()
	signs()
	Players.PlayerRemoving:Connect(function(player)
		lastKick[player] = nil
		if lastKicker == player then
			lastKicker = nil
		end
	end)

	local acc = 0
	local shownClock = -1
	RunService.Heartbeat:Connect(function(dt: number)
		local now = os.clock()
		-- The match: every TICK seconds, where everyone is.
		acc += dt
		if acc >= TICK then
			acc = 0
			local people = {}
			for _, player in Players:GetPlayers() do
				local root = rootOf(player)
				if root then
					people[player.UserId] = { car = (player.Character :: Model):FindFirstChild("Car") ~= nil, x = root.Position.X, z = root.Position.Z }
				end
			end
			onEvents(SoccerMatch.tick(match, now, people))
			if SoccerMatch.locked(match) then
				clearPitch()
			end
			if match.phase == "live" then
				local left = math.ceil(SoccerMatch.left(match, now))
				if left ~= shownClock and now >= frozenUntil then
					shownClock = left
					show(`{nameOf(match.blue)} vs {nameOf(match.orange)}  {left // 60}:{string.format("%02d", left % 60)}`)
				end
			end
		end
		if now < frozenUntil then
			return
		end
		local p = ball.Position
		-- Knocks: anyone allowed and close enough, moving into the ball.
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not root or (lastKick[player] or 0) > now - KICK_GAP or not SoccerMatch.canKick(match, player.UserId) then
				continue
			end
			local at = root.Position
			if math.abs(at.X - p.X) > 40 or math.abs(at.Z - p.Z) > 40 then
				continue
			end
			local driving = character:FindFirstChild("Car") ~= nil
			local v = root.AssemblyLinearVelocity
			local out = SoccerField.kick({ x = at.X, y = at.Y, z = at.Z }, { x = v.X, y = v.Y, z = v.Z }, { x = p.X, y = p.Y, z = p.Z }, if driving then 10 else 3)
			if out then
				ball.AssemblyLinearVelocity = Vector3.new(out.x, out.y, out.z)
				ball.AssemblyAngularVelocity = Vector3.new(out.z, 0, -out.x) / (SoccerField.BALL / 2)
				lastKick[player] = now
				lastKicker = player
				-- For the clients' sounds (client/HubSounds): a count of knocks and how hard (0..1).
				ball:SetAttribute("KickPower", math.clamp(math.round(Vector3.new(out.x, out.y, out.z).Magnitude / 160 * 100) / 100, 0, 1))
				ball:SetAttribute("Kicks", ((ball:GetAttribute("Kicks") or 0) :: number) + 1)
				idleSince = now
			end
		end
		-- Goals.
		local side = SoccerField.goalAt(p.X, p.Y, p.Z)
		if side then
			cheer(side)
			ball:SetAttribute("Goals", ((ball:GetAttribute("Goals") or 0) :: number) + 1)
			local who = if lastKicker then lastKicker.DisplayName else nil
			-- The last to touch it scored (world quests, shared/WorldQuests).
			if lastKicker then
				QuestHooks.count(lastKicker.UserId, "soccerGoals", 1)
			end
			local name = if side == "blue" then "BLUE" else "ORANGE"
			local events = SoccerMatch.goal(match, side, now)
			local won = false
			for _, e in events do
				won = won or e.kind == "finish"
			end
			if won then
				onEvents(events)
			else
				show(`⚽ GOAL for {name}!` .. (if who then ` ({who})` else ""))
				frozenUntil = now + RESET_AFTER
				task.delay(RESET_AFTER, function()
					if match.phase == "open" or match.phase == "live" then
						frozenUntil = 0
						reset()
						shownClock = -1
						if match.phase == "open" then
							show()
						end
					end
				end)
			end
			lastKicker = nil
			return
		end
		-- A ball out of the pitch, fallen through, or left lying about goes back to the middle.
		if not SoccerField.inside(p.X, p.Z, 30) or p.Y < -30 then
			reset()
		elseif now - idleSince > IDLE_RESET and (Vector3.new(p.X, 0, p.Z) - Vector3.new(home.X, 0, home.Z)).Magnitude > 20 then
			reset()
		end
	end)
end

return Soccer
