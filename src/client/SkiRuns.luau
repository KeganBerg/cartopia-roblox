--!strict
-- Snowcrest Peaks' timed ski runs on this player's screen (shared/SkiRaces has the medals and
-- prizes, server/SkiRuns keeps the clock, client/Skiing skis):
--   - at each run's start gate a prompt opens its menu (Panels/SkiRun: medal times, prizes, SKIS or
--     SNOWBOARD);
--   - the run itself is drawn by client/Trials (countdown, the next gate lit, timer, map), with LEAVE
--     RACE in place of SKIS OFF; a missed gate puts two seconds on the clock;
--   - the result and prize cards (Popups/IslandRace, with this run's own race and prizes); AGAIN goes
--     back up to the start;
--   - each run's best-time board by its gate.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Races = require(Shared:WaitForChild("SkiRaces")) :: any
local Runs = require(Shared:WaitForChild("SnowRuns")) :: any
local Slopes = require(Shared:WaitForChild("SnowSlopes")) :: any
local Snow = require(Shared:WaitForChild("Snowcrest")) :: any
local Ui = require(script.Parent.Ui)
local Skiing = require(script.Parent.Skiing) :: any

local Client = {}

local player = Players.LocalPlayer
local remote: RemoteEvent? = nil
local run: { id: string, goAt: number, went: boolean }? = nil
local lastGear = "ski"

local function hint(text: string, secs: number?)
	pcall(function()
		(require(script.Parent.GetIn) :: any).hint(text, secs)
	end)
end

local function sfx(name: string)
	pcall(function()
		local Sfx = require(script.Parent.Sounds.Sfx) :: any
		Sfx[name]()
	end)
end

local function trials(e: { [string]: any })
	local ok, err = pcall(function()
		(require(script.Parent.Trials) :: any)._event(e)
	end)
	if not ok then
		warn("SkiRuns:", err)
	end
end

local WHY_NO = {
	far = "⛷ Go up to the start gate",
	race = "⛷ Finish your race first",
	car = "⛷ Can't start the run here",
}
local WHY_CANCEL = {
	["false"] = "⛷ Wait for GO!",
	off = "⛷ Run over: skis off",
	lost = "⛷ Run over: follow the gates",
	warp = "⛷ Run over",
	quit = "⛷ You left the run",
}

local function start(id: string, gear: string)
	lastGear = gear
	if remote then
		Skiing.starting = true
		remote:FireServer("start", id, gear)
	end
end

local function quit()
	if remote then
		remote:FireServer("quit")
	end
end

-- Behind a soft fade, back up at a run's start gate (AGAIN), then off again.
local function again(id: string)
	local x, y, z, dx, dz = Races.start(id)
	local gui = Ui.new("ScreenGui", { Name = "SkiFade", IgnoreGuiInset = true, DisplayOrder = 60, ResetOnSpawn = false, Parent = player:WaitForChild("PlayerGui") })
	local f = Ui.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromHex("#f4f9ff"), BackgroundTransparency = 1, BorderSizePixel = 0, Parent = gui })
	local TweenService = game:GetService("TweenService")
	TweenService:Create(f, TweenInfo.new(0.3), { BackgroundTransparency = 0 }):Play()
	task.wait(0.35)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if character and root then
		local hum = character:FindFirstChildOfClass("Humanoid")
		local lift = (if hum then hum.HipHeight else 2) + root.Size.Y / 2 + 0.5
		local at = Vector3.new(x, y + lift, z)
		local Warp = require(script.Parent.CheckpointWarp) :: any
		Warp.place(character, CFrame.lookAt(at, at + Vector3.new(dx, 0, dz)))
		task.wait(0.15) -- (the server sees them there)
		start(id, lastGear)
	end
	task.wait(0.2)
	local out = TweenService:Create(f, TweenInfo.new(0.45), { BackgroundTransparency = 1 })
	out:Play()
	out.Completed:Wait()
	gui:Destroy()
end

local function onEvent(e: any)
	if type(e) ~= "table" then
		return
	end
	if e.op == "count" then
		local race = Races.get(e.id)
		if not race then
			return
		end
		run = { id = race.id, goAt = e.goAt, went = false }
		Skiing.starting = false
		-- The screen is the run's: the town's buttons and tips step aside (client/Exploring), and an
		-- arrival title or a card that was up goes.
		player:SetAttribute("SkiRacing", true)
		pcall(function()
			(require(script.Parent.PlaceBanner) :: any).drop();
			(require(script.Parent.Notices) :: any).dropCard()
		end)
		-- Onto the start line, held there till GO.
		Skiing.wait = true
		local x, y, z, dx, dz = Races.start(race.id)
		local at = Vector3.new(x, y, z)
		Skiing.place(CFrame.lookAt(at, at + Vector3.new(dx, 0, dz)))
		local points = {}
		for _, m in Races.marks(race.id) do
			-- (Which way through it, in the world.)
			local wx, wz = Snow.toWorld(m.u + m.du, m.v + m.dv)
			table.insert(points, { m.x, m.y, m.z, wx - m.x, wz - m.z, math.min(m.half, 14) })
		end
		local outline = {}
		local len = Runs.line(race.id).len
		for i = 0, 40 do
			local u, v = Runs.at(race.id, Slopes.START + (len - Slopes.START - Slopes.FINISH) * i / 40)
			local wx, wz = Snow.toWorld(u, v)
			table.insert(outline, Vector3.new(wx, 0, wz))
		end
		trials({ op = "count", route = `ski{race.id}`, info = { name = race.name, color = race.glow, quit = quit, gates = true, outline = outline, hint = Skiing.firstHint() }, points = points, goAt = e.goAt })
	elseif e.op == "gate" then
		trials({ op = "cp", i = e.i, late = if e.made then nil else Races.MISS })
	elseif e.op == "done" then
		run = nil
		Skiing.wait = false
		player:SetAttribute("SkiRacing", nil)
		trials({ op = "stop" })
		sfx(if e.medal then "win" else "coin")
		pcall(function()
			if e.medal then
				local Juice = require(script.Parent.Juice) :: any
				Juice.confetti(nil, { count = if e.medal == "gold" then 40 else 24 })
			end
		end)
		e.races = Races
		pcall(function()
			local Popup = require(script.Parent.Popups.IslandRace) :: any
			Popup.result(e, function()
				task.spawn(again, e.id)
			end)
		end)
	elseif e.op == "cancel" then
		run = nil
		Skiing.wait = false
		player:SetAttribute("SkiRacing", nil)
		trials({ op = "stop" })
		hint(WHY_CANCEL[e.why] or WHY_CANCEL.warp, 3)
	elseif e.op == "no" then
		Skiing.starting = false
		hint(WHY_NO[e.why] or WHY_NO.car, 3)
		sfx("error")
	end
end

local function openMenu(id: string)
	if run then
		return
	end
	local ok, err = pcall(function()
		(require(script.Parent:WaitForChild("Hud")) :: any).open("skiRun", {
			id = id,
			medals = Races.decode(player:GetAttribute("SkiMedals")),
			go = function(gear: string)
				start(id, gear)
			end,
		})
	end)
	if not ok then
		warn("SkiRuns:", err)
	end
end

-- ---- The boards ----------------------------------------------------------------------------------

local PPS = 40 -- the face's pixels a stud

local function watchBoard(folder: Instance, race: any)
	local B = Slopes.BOARD
	local f = Slopes.boardFrame(race.id)
	local part = Instance.new("Part")
	part.Name = `RunBoard{race.id}`
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.new(B.w - 0.4, B.h - 0.2, 0.1)
	-- (Its dark panel's front is at z 0.)
	part.CFrame = CFrame.new(f.x, f.y, f.z) * CFrame.Angles(0, f.yaw, 0) * CFrame.new(0, B.up, -0.1)
	part.Parent = folder
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = PPS
	gui.LightInfluence = 0
	gui.Brightness = 1.6
	gui.MaxDistance = 260
	gui.Parent = part
	local face = Ui.new("Frame", { Name = "Face", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = gui })
	local boards = ReplicatedStorage:WaitForChild("SkiRunBoards", 30)
	local value = boards and boards:WaitForChild(race.id, 30) :: StringValue?
	local Island = require(script.Parent.IslandRaces) :: any
	local function draw()
		local rows = {}
		if value then
			local ok, got = pcall(function()
				return HttpService:JSONDecode(value.Value)
			end)
			if ok and type(got) == "table" then
				rows = got
			end
		end
		local ok, err = pcall(Island._draw, face, race, rows)
		if not ok then
			warn("SkiRuns board:", err)
		end
	end
	draw()
	if value then
		value.Changed:Connect(draw)
	end
end

-- ---- Start ---------------------------------------------------------------------------------------

function Client.start()
	task.spawn(function()
		-- Only in the shared world (server/World sets its Reach).
		local world = workspace:WaitForChild("World", math.huge)
		while type(world:GetAttribute("Reach")) ~= "number" do
			task.wait(1)
		end
		remote = ReplicatedStorage:WaitForChild("Cartopia"):WaitForChild("SkiRun", 60) :: RemoteEvent?
		if remote then
			remote.OnClientEvent:Connect(onEvent)
		end
		local folder = Instance.new("Folder")
		folder.Name = "SkiRuns"
		folder.Parent = workspace
		local prompts: { ProximityPrompt } = {}
		for _, race in Races.LIST do
			local x, y, z = Races.start(race.id)
			local p = Instance.new("Part")
			p.Name = "RunPrompt"
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.Transparency = 1
			p.Size = Vector3.new(1, 1, 1)
			p.CFrame = CFrame.new(x, y + 3.5, z)
			p.Parent = folder
			local prompt = Instance.new("ProximityPrompt")
			prompt.ActionText = "Ski run"
			prompt.ObjectText = race.name
			prompt.KeyboardKeyCode = Enum.KeyCode.E
			prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
			prompt.HoldDuration = 0
			prompt.MaxActivationDistance = 16
			prompt.RequiresLineOfSight = false
			prompt.Triggered:Connect(function()
				openMenu(race.id)
			end)
			prompt.Parent = p
			table.insert(prompts, prompt)
			task.spawn(watchBoard, folder, race)
		end
		RunService.Heartbeat:Connect(function()
			-- GO on the server's clock (its countdown is drawn by client/Trials).
			local r = run
			if r and not r.went and workspace:GetServerTimeNow() >= r.goAt then
				r.went = true
				Skiing.wait = false
				trials({ op = "go", startAt = r.goAt })
			end
			local want = run == nil and player:GetAttribute("Driving") ~= true
			for _, p in prompts do
				if p.Enabled ~= want then
					p.Enabled = want
				end
			end
		end)
	end)
end

-- (Previews and tests.)
Client._event = onEvent

return Client
