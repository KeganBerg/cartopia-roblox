--!strict
-- The gravity wheel's desk in Halloran's Lab (shared/CliffLab; server/CliffLab checks): the five
-- power cores and the wheel's five sockets. Tap a core to set it in the next one. They go in the
-- way they came out in 1986, the first clock to stop first; out of turn and the wheel throws them
-- all on the floor and needs a minute. client/CliffLab opens this (LabWheel.open).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Lab = require(Shared:WaitForChild("CliffLab")) :: any
local Hall = require(Shared:WaitForChild("CliffHall")) :: any

local Ui = require(script.Parent.Parent.Ui)
local Kit = require(script.Parent.Kit)
local Puzzle = require(script.Parent.StarCircle) :: any
local Sfx = require(script.Parent.Parent.Sounds.Sfx) :: any

local LabWheel = {}

local W, H = 620, 446
local INK = Puzzle.INK
local CORE, GAP = 80, 26
local GREEN = Color3.fromHex("#2e7d32")
local RED = Color3.fromHex("#c62828")

local saved: any = nil
local showing = false

-- A core as it looks in its chamber: a glowing ball in a steel cage, its gate's number on it.
local function drawCore(parent: Instance, g: any, x: number, y: number)
	local ring = Ui.new("Frame", { Name = "Core", ZIndex = 2, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(CORE, CORE), BackgroundColor3 = Color3.new(1, 1, 1), Parent = parent }, {
		Ui.round(),
		Ui.stroke(2.5, INK),
		Ui.gradient("#9aa5b4", "#4b5563"),
	})
	local ball = Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.8, 0.8), BackgroundColor3 = Color3.fromHex(g.c), Parent = ring }, { Ui.round(), Ui.stroke(1.5, INK) })
	Ui.new("Frame", { Name = "Shine", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.36, 0.3), Size = UDim2.fromScale(0.34, 0.24), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.45, Parent = ball }, { Ui.round() })
	Ui.text({ Text = g.n, TextSize = 36, Size = UDim2.fromScale(1, 1), Stroke = 2.5, Parent = ball })
end

-- (sent: the cores in so far, for previews; remote nil there.)
function LabWheel.wheel(ctx: any, remote: RemoteEvent?, sent: { string }?, done: (() -> ())?)
	local overlay, face = Puzzle.card(ctx, W, H)
	Kit.title(face, "The Gravity Wheel", 16, 28)
	local set: { string } = table.clone(sent or {})
	local line = Ui.text({ Text = "Tap the cores in, one by one. Which was pulled first?", Body = true, TextSize = 19, TextColor3 = INK, Position = UDim2.fromOffset(20, 54), Size = UDim2.new(1, -40, 0, 24), Parent = face })
	local x0 = (W - (CORE * 5 + GAP * 4)) / 2
	local board = Ui.new("Frame", { Position = UDim2.fromOffset(x0 - 16, 90), Size = UDim2.fromOffset(CORE * 5 + GAP * 4 + 32, 112), BackgroundColor3 = Color3.new(1, 1, 1), Parent = face }, { Ui.corner(14), Ui.stroke(2.5, INK), Ui.gradient("#4a5160", "#262c38") })
	local slots = Ui.new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = board })
	local tray = Ui.new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 222), Size = UDim2.new(1, 0, 0, 130), Parent = face })
	local closed, waitTo = false, 0
	local reply: RBXScriptConnection? = nil
	local function close()
		if closed then
			return
		end
		closed = true
		if reply then
			reply:Disconnect()
		end
		if remote then
			remote:FireServer("clear", "")
		end
		Kit.dismiss(overlay)
		if done then
			done()
		end
	end
	local function say(text: string, colour: Color3?)
		line.Text = text
		line.TextColor3 = colour or INK
	end
	local function draw()
		slots:ClearAllChildren()
		tray:ClearAllChildren()
		for k = 1, 5 do
			local x = 16 + (k - 1) * (CORE + GAP)
			local id = set[k]
			Ui.new("Frame", { Name = "Socket", Position = UDim2.fromOffset(x, 16), Size = UDim2.fromOffset(CORE, CORE), BackgroundColor3 = Color3.fromHex("#10151d"), Parent = slots }, { Ui.round(), Ui.stroke(3, Color3.fromHex("#b06bff")) })
			for _, g in Hall.GATES do
				if g.id == id then
					drawCore(slots, g, x, 16)
				end
			end
		end
		for k, g in Hall.GATES do
			if not table.find(set, g.id) then
				local x = x0 + (k - 1) * (CORE + GAP)
				local b = Ui.new("TextButton", { Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Position = UDim2.fromOffset(x - GAP / 2, 0), Size = UDim2.fromOffset(CORE + GAP, 130), Parent = tray }) :: TextButton
				drawCore(b, g, GAP / 2, 2)
				Ui.text({ Text = string.gsub(g.name, " ", "\n"), TextSize = 17, TextColor3 = INK, Position = UDim2.fromOffset(0, CORE + 8), Size = UDim2.new(1, 0, 0, 40), Parent = b })
				b.Activated:Connect(function()
					if remote and not closed and os.clock() >= waitTo then
						pcall(Sfx.click)
						remote:FireServer("set", g.id)
					end
				end)
			end
		end
	end
	if remote then
		-- (Any left from last time drop out: they start again.)
		remote:FireServer("clear", "")
		reply = remote.OnClientEvent:Connect(function(action: string, _id: string, result: string, more: any)
			if action ~= "set" then
				return
			end
			if result == "set" then
				set = string.split(more, ",")
				say("It holds. The wheel hums a little louder.")
			elseif result == "open" then
				table.clear(set)
				for _, id in Lab.wheelOrder(Players.LocalPlayer.UserId) do
					table.insert(set, id)
				end
				waitTo = math.huge
				say("The gravity wheel is awake!", GREEN)
				pcall(Sfx.unlock)
				task.delay(1.8, close)
			elseif result == "wrong" or result == "wait" then
				table.clear(set)
				if result == "wrong" then
					pcall(Sfx.error)
				end
				local secs = math.ceil(tonumber(more) or Lab.WHEEL_WAIT)
				waitTo = os.clock() + secs
				-- (Counts down while the card's open.)
				task.spawn(function()
					for left = secs, 1, -1 do
						if closed then
							return
						end
						say(`Clang! All five hit the floor. The wheel settles in {left}`, RED)
						task.wait(1)
					end
					if not closed then
						say("The wheel is still again. Which clock stopped first?")
					end
				end)
			elseif result == "far" then
				say("Step right up to the desk.", RED)
			end
			draw()
		end)
	end
	Kit.buttons(face, H - 62, { { text = "Close", kind = "grey", go = close } })
	draw()
end

-- Opened from client/CliffLab's prompt at the desk.
function LabWheel.open(remote: RemoteEvent?)
	if not saved or showing then
		return
	end
	showing = true
	LabWheel.wheel(saved, remote, nil, function()
		showing = false
	end)
end

function LabWheel.start(ctx: any)
	saved = ctx
end

return LabWheel
