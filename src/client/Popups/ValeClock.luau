--!strict
-- The altitude clock in Hollowmere Lodge's lobby (shared/Vale; server/Vale checks): its five sockets
-- up the mountain, and the ski pins the player holds, each with its height stamped on it. Tap one to
-- set it in the next socket, lowest first; out of turn and they all drop back out. It takes them
-- once all five are held. client/Vale opens this (ValeClock.open).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Vale = require(Shared:WaitForChild("Vale")) :: any

local Ui = require(script.Parent.Parent.Ui)
local Kit = require(script.Parent.Kit)
local Puzzle = require(script.Parent.StarCircle) :: any
local Sfx = require(script.Parent.Parent.Sounds.Sfx) :: any

local ValeClock = {}

local W, H = 620, 452
local INK = Puzzle.INK
local PIN = 80
local GREEN = Color3.fromHex("#2e7d32")
local RED = Color3.fromHex("#c62828")
-- (Not in height order: that's the puzzle.)
local TRAY = { "drop", "lake", "ridge", "steam", "line" }

local saved: any = nil
local showing = false

-- A pin as it looks out on the mountain (shared/ValeProps): enamel in a gold rim, its height on brass.
local function drawPin(parent: Instance, id: string, x: number, y: number, size: number)
	local q = Vale.PINS[id]
	local rim = Ui.new("Frame", { Name = "Pin", Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(size, size), BackgroundColor3 = Color3.fromHex("#ffc62e"), Parent = parent }, {
		Ui.round(),
		Ui.stroke(2.5, INK),
		Ui.gradient("#ffe28a", "#c98a12"),
	})
	local face = Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.82, 0.82), BackgroundColor3 = Color3.fromHex(q.colour), Parent = rim }, { Ui.round(), Ui.stroke(1.5, Color3.fromHex("#8a5f10")) })
	Ui.text({ Text = q.icon, TextSize = math.floor(size * 0.42), Size = UDim2.fromScale(1, 1), Parent = face })
	local plate = Ui.new("Frame", { Name = "Plate", ZIndex = 2, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, -8), Size = UDim2.fromOffset(size, 26), BackgroundColor3 = Color3.new(1, 1, 1), Parent = rim }, { Ui.corner(6), Ui.stroke(2, INK), Ui.gradient("#f0d27a", "#b98f2c") })
	Ui.text({ Text = `{q.height} m`, TextSize = 18, TextColor3 = Color3.fromHex("#2a1c10"), Size = UDim2.fromScale(1, 1), Stroke = 0, Parent = plate })
end

-- (state: the player's, for previews; remote nil in previews.)
function ValeClock.clock(ctx: any, remote: RemoteEvent?, state: any?, done: (() -> ())?)
	local player = Players.LocalPlayer
	local function now(): any
		return state or Vale.decode(player:GetAttribute("Vale") :: string?)
	end
	local overlay, face = Puzzle.card(ctx, W, H)
	Kit.title(face, "The Altitude Clock", 16, 28)
	Ui.text({ Text = "Set the pins the way you'd climb: lowest first.", Body = true, TextSize = 19, TextColor3 = INK, Position = UDim2.fromOffset(20, 54), Size = UDim2.new(1, -40, 0, 24), Parent = face })
	-- The five sockets, on the clock's own dark walnut.
	local GAP = 26
	local x0 = (W - (PIN * 5 + GAP * 4)) / 2
	local board = Ui.new("Frame", { Position = UDim2.fromOffset(x0 - 16, 90), Size = UDim2.fromOffset(PIN * 5 + GAP * 4 + 32, 124), BackgroundColor3 = Color3.new(1, 1, 1), Parent = face }, { Ui.corner(14), Ui.stroke(2.5, INK), Ui.gradient("#6a452a", "#3a2314") })
	local slots = Ui.new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = board })
	local tray = Ui.new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 230), Size = UDim2.new(1, 0, 0, 104), Parent = face })
	local line = Ui.text({ Text = "", Body = true, TextSize = 19, TextColor3 = INK, Position = UDim2.fromOffset(20, 350), Size = UDim2.new(1, -40, 0, 24), Parent = face })
	local closed = false
	local reply: RBXScriptConnection? = nil
	local watch: RBXScriptConnection? = nil
	local function close()
		if closed then
			return
		end
		closed = true
		for _, c in { reply, watch } do
			if c then
				c:Disconnect()
			end
		end
		Kit.dismiss(overlay)
		if done then
			done()
		end
	end
	local function draw()
		local s = now()
		slots:ClearAllChildren()
		tray:ClearAllChildren()
		for k = 1, 5 do
			local x = 16 + (k - 1) * (PIN + GAP)
			local id = s.set[k]
			if id then
				drawPin(slots, id, x, 12, PIN)
			else
				Ui.new("Frame", { Name = "Socket", Position = UDim2.fromOffset(x, 12), Size = UDim2.fromOffset(PIN, PIN), BackgroundColor3 = Color3.fromHex("#1f120a"), Parent = slots }, { Ui.round(), Ui.stroke(3, Color3.fromHex("#c9a227")) })
				-- (Its brass plate, still blank.)
				Ui.new("Frame", { Name = "Blank", ZIndex = 2, Position = UDim2.fromOffset(x, 12 + PIN - 8), Size = UDim2.fromOffset(PIN, 26), BackgroundColor3 = Color3.new(1, 1, 1), Parent = slots }, { Ui.corner(6), Ui.stroke(2, Color3.fromHex("#2a180c")), Ui.gradient("#a8842f", "#7a5c1a") })
			end
		end
		for k, id in TRAY do
			local x = x0 + (k - 1) * (PIN + GAP)
			if s.have[id] and not table.find(s.set, id) then
				local b = Ui.new("TextButton", { Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Position = UDim2.fromOffset(x, 0), Size = UDim2.fromOffset(PIN, 100), Parent = tray }) :: TextButton
				drawPin(b, id, 0, 0, PIN)
				b.Activated:Connect(function()
					if remote and not closed then
						pcall(Sfx.click)
						remote:FireServer("place", id)
					end
				end)
			end
		end
		local n = Vale.count(s)
		if n < 5 then
			line.Text = `{n} of 5 pins. It wants them all before it will turn.`
			line.TextColor3 = INK
		end
	end
	if remote then
		reply = remote.OnClientEvent:Connect(function(action: string, _id: string, result: string)
			if action ~= "place" then
				return
			end
			line.TextColor3 = INK
			if result == "open" then
				line.Text = "The hands spin to midnight... chains fall in the east wing!"
				line.TextColor3 = GREEN
				pcall(Sfx.key)
				task.delay(2, close)
			elseif result == "wrong" then
				line.Text = "Clunk! Too high, too soon. The pins drop back out."
				line.TextColor3 = RED
				pcall(Sfx.error)
			elseif result == "set" then
				line.Text = "Tick. It holds, and a hand moves up the mountain."
			elseif result == "far" then
				line.Text = "Step right up to the clock."
				line.TextColor3 = RED
			end
			task.defer(draw)
		end)
		watch = player:GetAttributeChangedSignal("Vale"):Connect(draw)
	end
	Kit.buttons(face, H - 62, { { text = "Close", kind = "grey", go = close } })
	draw()
end

-- Opened from client/Vale's prompt at the clock.
function ValeClock.open(remote: RemoteEvent?)
	if not saved or showing then
		return
	end
	showing = true
	ValeClock.clock(saved, remote, nil, function()
		showing = false
	end)
end

function ValeClock.start(ctx: any)
	saved = ctx
end

return ValeClock
