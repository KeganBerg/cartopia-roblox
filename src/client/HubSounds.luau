--!strict
-- Sounds in the Hub that nothing else plays:
--   - the crowd: a bed of people talking far off (tools/audio/synth.mjs hub-crowd-loop), loudest
--     round the plaza and gone a little way down the roads out, quieter at night. It's in the
--     Town group, so the Menu's Town sounds switch and slider rule it, and quiet in races (held);
--   - Car Soccer: the ball's thump when someone knocks it, and a goal's horn and roar, or the
--     whistle for a match won, from the ball itself (server/Soccer counts them in its attributes).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local clock = require(Shared:WaitForChild("Game"):WaitForChild("clock")) :: any
local Mixer = require(script.Parent:WaitForChild("Sounds"):WaitForChild("Mixer")) :: any
local Sfx = require(script.Parent:WaitForChild("Sounds"):WaitForChild("Sfx")) :: any

local HubSounds = {}

-- The hub's square is 320 across round the origin (server/World): full inside FULL, none past NONE.
HubSounds.FULL = 140
HubSounds.NONE = 320
HubSounds.VOLUME = 0.32 -- soft, in the background (Kegan, 2026-12-14)

-- How much of the crowd to hear at (x, z), 0..1.
function HubSounds.crowdAt(x: number, z: number): number
	local d = math.max(math.abs(x), math.abs(z))
	if d <= HubSounds.FULL then
		return 1
	end
	return math.clamp(1 - (d - HubSounds.FULL) / (HubSounds.NONE - HubSounds.FULL), 0, 1)
end

local function where(): Vector3?
	local cam = workspace.CurrentCamera
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		return root.Position
	end
	return cam and cam.CFrame.Position
end

local function crowd()
	local sp, part = Sfx.find("hub-crowd-loop")
	if not part or not sp or sp.id == 0 then
		return
	end
	local s = Mixer.sound(sp.id, Mixer.town, "HubCrowd")
	if not s then
		return
	end
	Mixer.region(s, part.start, part.length, true)
	local level = 0
	local playing = false
	RunService.Heartbeat:Connect(function(dt)
		local p = where()
		local on = Mixer.settings().town.on and not Mixer.muted() and not Mixer.held()
		local night = clock.nightAmount(clock.dayPhase())
		local want = if on and p then HubSounds.crowdAt(p.X, p.Z) * (1 - 0.6 * night) * (1 - Mixer.under()) else 0
		level += (want - level) * (1 - math.exp(-dt / 1.2))
		if level < 0.002 then
			if playing then
				s:Pause()
				playing = false
			end
			return
		end
		if not playing then
			playing = true
			if s.IsPaused then
				s:Resume()
			else
				s:Play()
			end
		end
		s.Volume = HubSounds.VOLUME * level
	end)
end

local function soccer()
	local ball: BasePart? = nil
	local kicks, goals, wins = 0, 0, 0
	local function watch(b: BasePart)
		ball = b
		kicks = b:GetAttribute("Kicks") or 0
		goals = b:GetAttribute("Goals") or 0
		wins = b:GetAttribute("Wins") or 0
		b:GetAttributeChangedSignal("Kicks"):Connect(function()
			local n = b:GetAttribute("Kicks") or 0
			if n ~= kicks then
				kicks = n
				pcall(Sfx.soccer.kick, b, b:GetAttribute("KickPower"))
			end
		end)
		b:GetAttributeChangedSignal("Goals"):Connect(function()
			local n = b:GetAttribute("Goals") or 0
			if n > goals then
				pcall(Sfx.soccer.goal, b)
			end
			goals = n
		end)
		b:GetAttributeChangedSignal("Wins"):Connect(function()
			local n = b:GetAttribute("Wins") or 0
			if n > wins then
				task.delay(0.6, function()
					pcall(Sfx.soccer.whistle, b)
				end)
			end
			wins = n
		end)
	end
	-- The ball streams in with the world (server/Soccer keeps it in a persistent model).
	task.spawn(function()
		while not ball do
			local world = workspace:FindFirstChild("World")
			local holder = world and world:FindFirstChild("SoccerBall")
			local b = holder and holder:FindFirstChild("SoccerBall")
			if b and b:IsA("BasePart") then
				watch(b)
				return
			end
			task.wait(3)
		end
	end)
end

function HubSounds.start()
	task.spawn(crowd)
	task.spawn(soccer)
end

return HubSounds
