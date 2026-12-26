--!strict
-- The salt flats' Speed Trap on this player's screen (shared/DesertSpeed, server/DesertSpeed): it
-- times the player's own car between the two gates, shows the speed on a card at the top of the
-- screen, draws the week's board by the start, and runs the second gate's screen: your speed live
-- as you come at it down the lane, otherwise the newest run.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")

local Trap = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("DesertSpeed")) :: any
local Ui = require(script.Parent.Ui) :: any

local Client = {}

local player = Players.LocalPlayer

local GOLD, SILVER, BRONZE = Color3.fromHex("#ffd23f"), Color3.fromHex("#dfe7ee"), Color3.fromHex("#f0a05a")
local CYAN = Color3.fromHex("#7fe6ff")
local PLACE = { "1ST", "2ND", "3RD" }
local SHOW = 6 -- seconds the card stays

local function placeColor(i: number): Color3
	return if i == 1 then GOLD elseif i == 2 then SILVER elseif i == 3 then BRONZE else Ui.WHITE
end

local function hudRoot(): Instance?
	local gui = player:FindFirstChildOfClass("PlayerGui")
	local hud = gui and gui:FindFirstChild("Cartopia")
	return hud and hud:FindFirstChild("Root")
end

-- ---- The card --------------------------------------------------------------------------------------

Client.CARD_W, Client.CARD_H = 350, 96

-- (Eagle Leap's cards and boards too, client/SnowLeap: how a score reads, the title and its places.)
export type Look = { say: (score: number) -> string, title: string, top: number, none: string? }
local LOOK: Look = {
	say = function(score: number): string
		return `{Trap.words(score)} MPH`
	end,
	title = Trap.TITLE,
	top = Trap.TOP,
}

-- The speed, and a line under it: { text, color }.
function Client.card(root: Instance, score: number, line: string, color: Color3, look: Look?): Frame
	local shadow, face = Ui.shadowed({ Name = "SpeedCard", ZIndex = 20, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 124), Size = UDim2.fromOffset(Client.CARD_W, Client.CARD_H), Parent = root }, { radius = 18, stroke = 2.5, drop = 4, colors = "navy" })
	Ui.text({ Name = "Speed", Text = (look or LOOK).say(score), TextSize = 44, TextColor3 = Ui.WHITE, Position = UDim2.fromOffset(12, 8), Size = UDim2.new(1, -24, 0, 48), Stroke = 3, Shadow = 4, ZIndex = 21, Parent = face })
	Ui.text({ Name = "Line", Text = line, TextSize = 22, TextColor3 = color, Position = UDim2.fromOffset(12, 58), Size = UDim2.new(1, -24, 0, 28), Stroke = 2, Shadow = 2, ZIndex = 21, Parent = face })
	return shadow
end

-- What the card says under the speed.
function Client.line(score: number, best: number, beat: boolean, place: number?, look: Look?): (string, Color3)
	local L = look or LOOK
	if beat and place and place <= L.top then
		return `{PLACE[place]}! {string.upper(L.title)}`, placeColor(place)
	elseif beat and place then
		return `NEW BEST! {place}TH THIS WEEK`, CYAN
	elseif beat then
		return "NEW BEST THIS WEEK!", CYAN
	end
	return `YOUR BEST: {L.say(best)}`, CYAN
end

local card: Frame? = nil
local shown = 0
local function closeCard()
	local c = card
	card = nil
	if c then
		if c.Name == "SpeedCard" then
			c.Name = "SpeedCardOut"
			local ok = pcall(function()
				(require(script.Parent.Motion) :: any).out(c)
			end)
			if not ok then
				c:Destroy()
			end
		end
		pcall(function()
			(require(script.Parent.RacewayHud) :: any).layout()
		end)
	end
end

function Client.show(score: number, best: number, beat: boolean, place: number?, look: Look?)
	closeCard()
	local root = hudRoot()
	if not root then
		return
	end
	local line, color = Client.line(score, best, beat, place, look)
	local c = Client.card(root, score, line, color, look)
	card = c
	shown += 1
	local mine = shown
	pcall(function()
		(require(script.Parent.RacewayHud) :: any).layout();
		(require(script.Parent.Motion) :: any).pop(c)
	end)
	pcall(function()
		local Sfx = require(script.Parent.Sounds.Sfx) :: any
		if beat then
			Sfx.win()
		else
			Sfx.notify()
		end
	end)
	if beat and place and place <= (look or LOOK).top then
		pcall(function()
			(require(script.Parent.Juice) :: any).confetti(nil, { count = 30 })
		end)
	end
	task.delay(SHOW, function()
		if shown == mine then
			closeCard()
		end
	end)
end

-- ---- The big board ----------------------------------------------------------------------------------

local ROWS = 8
local PPS = 30 -- pixels a stud
Client.BOARD_W, Client.BOARD_H = Trap.BOARD.w * PPS, Trap.BOARD.h * PPS

-- The week's rows { name, score }, and this player's own best under them.
function Client.drawBoard(face: Instance, rows: { any }, best: number, look: Look?)
	local L = look or LOOK
	face:ClearAllChildren()
	for i = 1, ROWS do
		local r = rows[i]
		local y = 12 + (i - 1) * 45
		local c = placeColor(i)
		local bar = Ui.new("Frame", { Name = `Row{i}`, Position = UDim2.fromOffset(18, y), Size = UDim2.new(1, -36, 0, 41), BackgroundColor3 = Color3.fromHex(if i % 2 == 1 then "#1c3350" else "#16293f"), Parent = face }, { Ui.corner(10) })
		Ui.text({ Text = `{i}`, TextSize = 30, TextColor3 = c, Stroke = 2.5, Position = UDim2.fromOffset(8, 0), Size = UDim2.new(0, 48, 1, 0), Parent = bar })
		Ui.text({
			Text = if r then string.upper(tostring(r.name)) elseif i == 1 and #rows == 0 then "BE THE FIRST!" else "---",
			TextSize = 29,
			TextColor3 = if r or (i == 1 and #rows == 0) then Ui.WHITE else Color3.fromHex("#5f7387"),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Stroke = 2.5,
			Position = UDim2.fromOffset(68, 0),
			Size = UDim2.new(1, -300, 1, 0),
			Parent = bar,
		})
		if r then
			Ui.text({ Text = L.say(r.score), TextSize = 29, TextColor3 = c, TextXAlignment = Enum.TextXAlignment.Right, Stroke = 2.5, Position = UDim2.new(1, -226, 0, 0), Size = UDim2.new(0, 210, 1, 0), Parent = bar })
		end
	end
	local mine = Ui.new("Frame", { Name = "Mine", Position = UDim2.fromOffset(18, 380), Size = UDim2.new(1, -36, 0, 54), BackgroundColor3 = Color3.fromHex("#1f63d6"), Parent = face }, { Ui.corner(12) })
	Ui.text({ Text = "YOUR BEST", TextSize = 34, TextColor3 = Ui.WHITE, TextXAlignment = Enum.TextXAlignment.Left, Stroke = 3, Position = UDim2.fromOffset(20, 0), Size = UDim2.new(0.5, -20, 1, 0), Parent = mine })
	Ui.text({ Text = if best > 0 then L.say(best) else L.none or "NO RUN YET", TextSize = 34, TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Right, Stroke = 3, Position = UDim2.fromScale(0.5, 0), Size = UDim2.new(0.5, -20, 1, 0), Parent = mine })
	Ui.text({ Name = "Prize", Text = `TOP {L.top} WEAR THE TITLE "{string.upper(L.title)}"`, TextSize = 28, TextColor3 = CYAN, Stroke = 2.5, Position = UDim2.fromOffset(18, 446), Size = UDim2.new(1, -36, 0, 48), Parent = face })
end

-- A see-through sheet in front of a built panel, to write on.
function Client.sheet(name: string, cf: CFrame, w: number, h: number, far: number): (SurfaceGui, Frame)
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.new(w, h, 0.05)
	part.CFrame = cf
	part.Parent = workspace
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = PPS
	gui.LightInfluence = 0
	gui.Brightness = 1.5
	gui.MaxDistance = far
	gui.Parent = part
	return gui, Ui.new("Frame", { Name = "Face", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = gui })
end

-- ---- The gate's screen --------------------------------------------------------------------------------

Client.SCREEN_W, Client.SCREEN_H = Trap.SCREEN.w * PPS, Trap.SCREEN.h * PPS

-- Two lines on the screen: a name (or what it's showing) and a speed.
function Client.drawScreen(face: Instance): (TextLabel, TextLabel)
	local top = Ui.text({ Name = "Who", Text = "SPEED TRAP", TextSize = 34, TextColor3 = CYAN, TextTruncate = Enum.TextTruncate.AtEnd, Stroke = 2.5, Position = UDim2.fromOffset(12, 6), Size = UDim2.new(1, -24, 0, 42), Parent = face })
	local big = Ui.text({ Name = "Speed", Text = "GO FOR IT!", TextSize = 82, TextColor3 = GOLD, Stroke = 4, Position = UDim2.fromOffset(12, 50), Size = UDim2.new(1, -24, 0, 92), Parent = face })
	return top, big
end

function Client.start()
	task.spawn(function()
		-- Only in the shared world (server/World sets its Reach).
		local world = workspace:WaitForChild("World", math.huge)
		while type(world:GetAttribute("Reach")) ~= "number" do
			task.wait(1)
		end
		local CarDrive = require(script.Parent.CarDrive) :: any
		local remotes = ReplicatedStorage:WaitForChild("Cartopia")
		local remote = remotes:WaitForChild("SpeedTrap", 60) :: RemoteEvent?
		local value = ReplicatedStorage:WaitForChild("SpeedTrapBoard", 60) :: StringValue?
		if not remote or not value then
			return
		end

		-- The board.
		local bx, by, bz, yaw = Trap.board()
		local _, face = Client.sheet("SpeedTrapBoardFace", CFrame.new(bx, by, bz) * CFrame.Angles(0, yaw, 0) * CFrame.new(0, 0, -0.12), Trap.BOARD.w, Trap.BOARD.h, 420)
		local function drawBoard()
			local ok, rows = pcall(function()
				return HttpService:JSONDecode(value.Value)
			end)
			local best = player:GetAttribute("SpeedBest")
			Client.drawBoard(face, if ok and type(rows) == "table" then rows else {}, if type(best) == "number" then best else 0)
		end
		drawBoard()
		value.Changed:Connect(drawBoard)
		player:GetAttributeChangedSignal("SpeedBest"):Connect(drawBoard)

		-- The screen, both sides.
		local sx, sy, sz = Trap.screen()
		local labels: { { TextLabel } } = {}
		for _, turn in { 0, math.pi } do
			local _, f = Client.sheet("SpeedTrapScreen", CFrame.new(sx, sy, sz) * CFrame.Angles(0, Trap.YAW + turn, 0) * CFrame.new(0, 0, -0.9), Trap.SCREEN.w, Trap.SCREEN.h, 700)
			local a, b = Client.drawScreen(f)
			table.insert(labels, { a, b })
		end
		local wroteA, wroteB = "", ""
		local function write(a: string, b: string)
			if a == wroteA and b == wroteB then
				return
			end
			wroteA, wroteB = a, b
			for _, l in labels do
				Ui.setText(l[1], a)
				Ui.setText(l[2], b)
			end
		end
		local function newest()
			local text = value:GetAttribute("Last")
			local ok, r = pcall(function()
				return HttpService:JSONDecode(text :: string)
			end)
			if ok and type(r) == "table" then
				write(string.upper(tostring(r.name)), `{Trap.words(r.score)} MPH`)
			else
				write("SPEED TRAP", "GO FOR IT!")
			end
		end
		newest()
		local live = false
		local hold = 0 -- the player's own speed stays up a moment after the gate
		value:GetAttributeChangedSignal("Last"):Connect(function()
			if not live and os.clock() > hold then
				newest()
			end
		end)

		-- The player's own run.
		local timer = Trap.timer()
		local tick = 0
		RunService.Heartbeat:Connect(function()
			local now = os.clock()
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local s, o = -math.huge, 0
			if root and CarDrive.isActive() then
				s, o = Trap.lane(root.Position.X, root.Position.Z)
			end
			local on = s > 0 and s < Trap.GATES[2] and math.abs(o) < Trap.HALF
			if s > -200 and s < Trap.LENGTH + 100 and math.abs(o) < 120 then
				local v = Trap.step(timer, s, o, now)
				if v then
					hold = now + 8
					live = false
					write("YOUR SPEED", `{Trap.words(Trap.score(v))} MPH`)
					remote:FireServer("run", v)
					return
				end
			elseif timer.s then
				timer = Trap.timer()
			end
			if on and CarDrive.speed() > 20 then
				live = true
				if now - tick > 0.1 then
					tick = now
					write("YOUR SPEED", `{math.floor(CarDrive.speed() * Trap.MPH + 0.5)} MPH`)
				end
			elseif (live or hold > 0) and now > hold then
				live, hold = false, 0
				newest()
			end
		end)
		remote.OnClientEvent:Connect(function(score: any, best: any, beat: any, place: any)
			if type(score) == "number" and type(best) == "number" then
				Client.show(score, best, beat == true, if type(place) == "number" then place else nil)
			end
		end)
	end)
end

return Client
