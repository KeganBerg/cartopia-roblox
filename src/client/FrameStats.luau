--!strict
-- Measures how smoothly the game really runs on this device and sends the server one sample a
-- minute (server/FrameStats logs it to Roblox's analytics): average frames a second, the
-- 95th-percentile frame time, the device (phone / tablet / pc / console), where the player is
-- (a place from shared/Places, the shared world, or their town) and the graphics setting.
-- The first minute after joining isn't sent (everything is still loading in). A minute the game
-- spent in the background (frames over half a second apart) isn't sent either.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Places = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Places")) :: any
local FrameSample = require(ReplicatedStorage.Shared:WaitForChild("FrameSample")) :: any

local FrameStats = {}

local WINDOW = 60 -- seconds a sample covers
local SETTLE = 60 -- seconds after joining before the first one starts
local IDLE = 0.5 -- a frame gap this long is the app in the background, not a slow frame

function FrameStats.device(): string
	local ok, tv = pcall(function()
		return GuiService:IsTenFootInterface()
	end)
	if ok and tv then
		return "console"
	end
	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		local cam = workspace.CurrentCamera
		local v = if cam then cam.ViewportSize else Vector2.new(1280, 800)
		return if math.min(v.X, v.Y) < 700 then "phone" else "tablet"
	end
	return "pc"
end

local function graphics(): string
	local ok, level = pcall(function()
		return UserSettings():GetService("UserGameSettings").SavedQualityLevel
	end)
	if not ok or level == Enum.SavedQualitySetting.Automatic then
		return "auto"
	end
	return tostring(level.Value)
end

local function where(): string
	local TownCamera = require(script.Parent:WaitForChild("TownCamera")) :: any
	if not TownCamera.isWalking() then
		return "town"
	end
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return "world"
	end
	local p = Places.at(root.Position.X, root.Position.Z)
	return if p then p.id else "world"
end

function FrameStats.start()
	task.spawn(function()
		task.wait(SETTLE)
		local event = ReplicatedStorage:WaitForChild("Cartopia"):WaitForChild("FrameStats", 120) :: RemoteEvent?
		if not event then
			return
		end
		local send = event :: RemoteEvent
		local times: { number } = {}
		local spent, idle = 0, false
		local last = os.clock()
		-- (Where the player spent most of the minute: sampled every few seconds.)
		local places: { [string]: number } = {}
		local look = 0
		RunService.RenderStepped:Connect(function()
			local t = os.clock()
			local gap = t - last
			last = t
			if gap > IDLE then
				idle = true
				return
			end
			table.insert(times, gap)
			spent += gap
			look -= gap
			if look <= 0 then
				look = 5
				local ok, here = pcall(where)
				if ok then
					places[here] = (places[here] or 0) + 1
				end
			end
			if spent >= WINDOW then
				if not idle and #times > 0 then
					local best, place = -1, "world"
					for k, n in places do
						if n > best then
							best, place = n, k
						end
					end
					send:FireServer({ fps = #times / spent, slow = FrameSample.slow(times), device = FrameStats.device(), place = place, graphics = graphics() })
				end
				table.clear(times)
				table.clear(places)
				spent, idle = 0, false
			end
		end)
	end)
end

return FrameStats
