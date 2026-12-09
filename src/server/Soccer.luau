--!strict
-- Car Soccer's ball, goals and scoreboard (the pitch is shared/SoccerField, built by server/World).
-- Every player near the ball, in their car or on foot, knocks it the way they're going
-- (SoccerField.kick); a ball over a goal line scores for the other side, sets off the confetti and
-- goes back to the middle. First to SoccerField.WIN wins the match, and the score starts again.
-- Just for fun: no rewards.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local SoccerField = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("SoccerField")) :: any

local QuestHooks = require(script.Parent.QuestHooks) :: any

local Soccer = {}

local KICK_GAP = 0.25 -- seconds between one player's kicks
local RESET_AFTER = 2.5 -- seconds after a goal
local IDLE_RESET = 90 -- a ball left lying off the middle this long goes back

function Soccer.start(world: Instance)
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
	local score = { blue = 0, orange = 0 }
	local lastKicker: Player? = nil
	local lastKick: { [Player]: number } = {}
	local frozenUntil = 0
	local idleSince = os.clock()

	local function show(line: string?)
		if not gui then
			return
		end
		local blue, orange, text = gui:FindFirstChild("Blue"), gui:FindFirstChild("Orange"), gui:FindFirstChild("Line")
		if blue then
			(blue :: TextLabel).Text = tostring(score.blue)
		end
		if orange then
			(orange :: TextLabel).Text = tostring(score.orange)
		end
		if text then
			(text :: TextLabel).Text = line or `Drive into the ball! First to {SoccerField.WIN} wins`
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

	show()
	Players.PlayerRemoving:Connect(function(player)
		lastKick[player] = nil
		if lastKicker == player then
			lastKicker = nil
		end
	end)

	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		if now < frozenUntil then
			return
		end
		local p = ball.Position
		-- Knocks: anyone close enough, moving into the ball.
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not root or (lastKick[player] or 0) > now - KICK_GAP then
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
			score[side] += 1
			cheer(side)
			ball:SetAttribute("Goals", ((ball:GetAttribute("Goals") or 0) :: number) + 1)
			local who = if lastKicker then lastKicker.DisplayName else nil
			-- The last to touch it scored (world quests, shared/WorldQuests).
			if lastKicker then
				QuestHooks.count(lastKicker.UserId, "soccerGoals", 1)
			end
			local name = if side == "blue" then "BLUE" else "ORANGE"
			if score[side] >= SoccerField.WIN then
				show(`🏆 {name} WINS THE MATCH!` .. (if who then ` Winner by {who}` else ""))
				ball:SetAttribute("Wins", ((ball:GetAttribute("Wins") or 0) :: number) + 1)
				frozenUntil = now + 6
				task.delay(6, function()
					score.blue, score.orange = 0, 0
					reset()
					show()
				end)
			else
				show(`⚽ GOAL for {name}!` .. (if who then ` ({who})` else ""))
				frozenUntil = now + RESET_AFTER
				task.delay(RESET_AFTER, function()
					reset()
					show()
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
