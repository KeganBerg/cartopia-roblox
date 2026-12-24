--!strict
-- Mango Key's races on this player's screen (shared/IslandRaces lays them out, server/IslandRaces
-- keeps the clock):
--   - at each start arch a prompt (F from a car, E on foot) opens the race's start menu
--     (Panels/IslandRace: medal times, prizes, RACE!);
--   - the race itself is drawn by client/Trials (countdown, rings, arrows, timer: its events are fed
--     in here, as client/Phantom does), with LEAVE RACE in place of EXIT;
--   - the result card and prize cards (Popups/IslandRace);
--   - each best-time board's rows (the top five and the medal times) on its dark face.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Races = require(Shared:WaitForChild("IslandRaces")) :: any
local Ui = require(script.Parent.Ui)
local Motion = require(script.Parent.Motion) :: any

local Client = {}

local player = Players.LocalPlayer

local function toast(text: string)
	local pg = player:FindFirstChild("PlayerGui")
	local hud = pg and pg:FindFirstChild("Cartopia")
	local root = hud and hud:FindFirstChild("Root")
	local list = root and root:FindFirstChild("Toasts")
	if not list then
		return
	end
	local t = Ui.toast(list, text, math.floor(os.clock() * 10) % 100000)
	task.delay(4, function()
		Motion.out(t)
	end)
end

local function sfx(name: string)
	pcall(function()
		local Sfx = require(script.Parent.Sounds.Sfx) :: any
		local f = Sfx[name]
		if type(f) == "function" then
			f()
		end
	end)
end

local function trials(e: { [string]: any })
	local ok, err = pcall(function()
		local T = require(script.Parent.Trials) :: any
		T._event(e)
	end)
	if not ok then
		warn("IslandRaces:", err)
	end
end

local WHY_NO = {
	far = "🏁 Drive up to the start arch",
	race = "🏁 Finish your race first",
	car = "🏁 Can't start the race here",
}
local WHY_CANCEL = {
	["false"] = "🏁 Wait for GO!",
	car = "🏁 Race off: you left your car",
	lost = "🏁 Race off: follow the rings",
	warp = "🏁 Race off",
	quit = "🏁 You left the race",
}

local remote: RemoteEvent? = nil
local run: { id: string, goAt: number, went: boolean }? = nil
local lastId: string? = nil

local function start(id: string)
	if remote then
		remote:FireServer("start", id)
	end
end

local function quit()
	if remote then
		remote:FireServer("quit")
	end
end

local function nearArch(id: string): boolean
	local race = Races.get(id)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not race or not root then
		return false
	end
	local x, _, z = Races.arch(race)
	local p = root.Position
	return (p.X - x) ^ 2 + (p.Z - z) ^ 2 < (Races.REACH + 10) ^ 2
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
		lastId = race.id
		-- Onto the start line, facing along the route, camera behind (client/CarDrive keeps its own
		-- heading, so the server's move alone would leave the car as it came: play-test 1).
		pcall(function()
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not root then
				return
			end
			local params = RaycastParams.new()
			params.FilterDescendantsInstances = { character }
			params.FilterType = Enum.RaycastFilterType.Exclude
			local hit = workspace:Raycast(root.Position, Vector3.new(0, -40, 0), params)
			local lift = if hit then root.Position.Y - hit.Position.Y else 3
			local x, y, z, dx, dz = Races.startSpot(race)
			local at = Vector3.new(x, y + lift + 0.3, z)
			require(script.Parent.CarDrive).place(CFrame.lookAt(at, at + Vector3.new(dx, 0, dz)))
		end)
		local points = {}
		for _, c in Races.checkpoints(race) do
			table.insert(points, { c[1], c[2], c[3] })
		end
		trials({ op = "count", route = `island{race.id}`, info = { name = race.name, color = race.color, quit = quit }, points = points, goAt = e.goAt })
	elseif e.op == "cp" then
		trials({ op = "cp", i = e.i })
	elseif e.op == "done" then
		run = nil
		trials({ op = "stop" })
		sfx(if e.medal then "win" else "coin")
		pcall(function()
			if e.medal then
				local Juice = require(script.Parent.Juice) :: any
				Juice.confetti(nil, { count = if e.medal == "gold" then 40 else 24 })
			end
		end)
		local id = e.id
		pcall(function()
			local Popup = require(script.Parent.Popups.IslandRace) :: any
			-- (AGAIN only where it starts again: the loops end at their own start line.)
			Popup.result(e, if id ~= "ember" then function()
				if nearArch(id) then
					start(id)
				else
					toast(WHY_NO.far)
				end
			end else nil)
		end)
	elseif e.op == "cancel" then
		run = nil
		trials({ op = "stop" })
		toast(WHY_CANCEL[e.why] or WHY_CANCEL.warp)
		if e.why == "false" then
			sfx("error")
		end
	elseif e.op == "no" then
		toast(WHY_NO[e.why] or WHY_NO.car)
		sfx("error")
	end
end

local function openMenu(id: string)
	if run then
		return
	end
	local ok, err = pcall(function()
		local Hud = require(script.Parent:WaitForChild("Hud")) :: any
		Hud.open("islandRace", {
			id = id,
			medals = Races.decode(player:GetAttribute("IslandMedals")),
			go = function()
				start(id)
			end,
		})
	end)
	if not ok then
		warn("IslandRaces:", err)
	end
end

local function promptAt(folder: Instance, race: any, at: Vector3, key: Enum.KeyCode, reach: number, car: boolean): ProximityPrompt
	local p = Instance.new("Part")
	p.Name = "RacePrompt"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.new(1, 1, 1)
	p.CFrame = CFrame.new(at)
	p.Parent = folder
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Race"
	prompt.ObjectText = race.name
	prompt.KeyboardKeyCode = key
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = reach
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("InCar", car)
	prompt.Triggered:Connect(function()
		openMenu(race.id)
	end)
	prompt.Parent = p
	return prompt
end

-- ---- The boards -----------------------------------------------------------------------------------

local ROWS = 5
local PPS = 40 -- the face's pixels a stud

local function boardFace(folder: Instance, race: any): Frame
	local B = Races.BOARD
	local x, y, z, yaw = Races.board(race)
	-- (Its spot stands 0.6 up and Farmland sinks it 0.6: the face is at Races.board's height.)
	local part = Instance.new("Part")
	part.Name = `RaceBoard{race.id}`
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.new(B.w - 0.2, B.h - 0.2, 0.1)
	part.CFrame = CFrame.new(x, y, z) * CFrame.Angles(0, yaw, 0) * CFrame.new(0, 0, -0.08)
	part.Parent = folder
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = PPS
	gui.LightInfluence = 0
	gui.Brightness = 1.6
	gui.MaxDistance = 260
	gui.Parent = part
	local root = Ui.new("Frame", { Name = "Face", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = gui })
	return root
end

local function drawBoard(face: Frame, race: any, rows: { any })
	face:ClearAllChildren()
	local Medal = require(script.Parent.Popups.IslandRace) :: any
	local list = Ui.new("Frame", { Name = "Rows", Position = UDim2.fromOffset(18, 14), Size = UDim2.new(1, -36, 0, ROWS * 46), BackgroundTransparency = 1, Parent = face })
	for i = 1, ROWS do
		local r = rows[i]
		local y = (i - 1) * 46
		local c = if i == 1 then Color3.fromHex(Races.MEDAL_COLOR.gold) elseif i == 2 then Color3.fromHex(Races.MEDAL_COLOR.silver) elseif i == 3 then Color3.fromHex(Races.MEDAL_COLOR.bronze) else Ui.WHITE
		Ui.text({ Text = `{i}`, TextSize = 30, TextColor3 = c, Stroke = 2.5, Position = UDim2.fromOffset(0, y), Size = UDim2.fromOffset(40, 42), Parent = list })
		Ui.text({
			Text = if r then string.upper(tostring(r.name)) else "---",
			TextSize = 28,
			TextColor3 = if r then Ui.WHITE else Color3.fromHex("#5f7387"),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Stroke = 2.5,
			Position = UDim2.fromOffset(52, y),
			Size = UDim2.new(1, -200, 0, 42),
			Parent = list,
		})
		if r then
			Ui.text({ Text = Races.clock(r.ms), TextSize = 28, TextColor3 = c, TextXAlignment = Enum.TextXAlignment.Right, Stroke = 2.5, Position = UDim2.new(1, -150, 0, y), Size = UDim2.fromOffset(150, 42), Parent = list })
		end
	end
	-- The medal times along the bottom.
	local strip = Ui.new("Frame", {
		Name = "Medals",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -10),
		Size = UDim2.new(1, -24, 0, 72),
		BackgroundColor3 = Color3.fromHex("#0b1a29"),
		Parent = face,
	}, { Ui.corner(14) })
	for i, m in { "gold", "silver", "bronze" } do
		local cell = Ui.new("Frame", { Position = UDim2.new((i - 1) / 3, 0, 0, 0), Size = UDim2.new(1 / 3, 0, 1, 0), BackgroundTransparency = 1, Parent = strip })
		Medal.medal(cell, m, 36, UDim2.new(0.5, -36, 0.5, 0))
		Ui.text({
			Text = (Races.clock((race.times :: any)[m] * 1000):gsub("%.00$", "")),
			TextSize = 30,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = Color3.fromHex(Races.MEDAL_COLOR[m]),
			Stroke = 2.5,
			Position = UDim2.new(0.5, -10, 0, 0),
			Size = UDim2.new(0.5, 10, 1, 0),
			Parent = cell,
		})
	end
end

local function watchBoard(folder: Instance, race: any)
	local face = boardFace(folder, race)
	local boards = ReplicatedStorage:WaitForChild("IslandRaceBoards", 30)
	local value = boards and boards:WaitForChild(race.id, 30) :: StringValue?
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
		local ok, err = pcall(drawBoard, face, race, rows)
		if not ok then
			warn("IslandRaces board:", err)
		end
	end
	draw()
	if value then
		value.Changed:Connect(draw)
	end
end

-- ---- Start ----------------------------------------------------------------------------------------

function Client.start()
	task.spawn(function()
		-- Only in the shared world (server/World sets its Reach).
		local world = workspace:WaitForChild("World", math.huge)
		while type(world:GetAttribute("Reach")) ~= "number" do
			task.wait(1)
		end
		local remotes = ReplicatedStorage:WaitForChild("Cartopia")
		remote = remotes:WaitForChild("IslandRace", 60) :: RemoteEvent?
		if remote then
			remote.OnClientEvent:Connect(onEvent)
		end
		local folder = Instance.new("Folder")
		folder.Name = "IslandRaces"
		folder.Parent = workspace
		local prompts = {}
		for _, race in Races.LIST do
			local x, y, z = Races.arch(race)
			local sx, sy, sz = Races.startSpot(race)
			-- (From a car: over the start line's middle; on foot: there too, closer.)
			table.insert(prompts, promptAt(folder, race, Vector3.new((x + sx) / 2, (y + sy) / 2 + 4, (z + sz) / 2), Enum.KeyCode.F, Races.REACH, true))
			table.insert(prompts, promptAt(folder, race, Vector3.new(x, y + 4, z), Enum.KeyCode.E, 14, false))
			task.spawn(watchBoard, folder, race)
		end
		local function fit()
			local driving = player:GetAttribute("Driving") == true
			for _, p in prompts do
				p.Enabled = p:GetAttribute("InCar") == driving and run == nil
			end
		end
		player:GetAttributeChangedSignal("Driving"):Connect(fit)
		fit()
		-- GO on the server's clock (its countdown is drawn by client/Trials).
		RunService.Heartbeat:Connect(function()
			local r = run
			if r and not r.went and workspace:GetServerTimeNow() >= r.goAt then
				r.went = true
				trials({ op = "go", startAt = r.goAt })
			end
			local want = run == nil
			for _, p in prompts do
				local on = p:GetAttribute("InCar") == (player:GetAttribute("Driving") == true) and want
				if p.Enabled ~= on then
					p.Enabled = on
				end
			end
		end)
	end)
end

-- (Previews and tests.)
Client._event = onEvent
Client._draw = drawBoard
Client._last = function(): string?
	return lastId
end

return Client
