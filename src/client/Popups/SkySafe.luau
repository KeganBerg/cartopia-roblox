--!strict
-- Sal's safe on the Skyframe's Floor 12 (shared/Skyframe; server/Skyframe checks): on the step
-- the hoist switch needs it open, E (or a tap) at the safe under the core's F12 sign opens its
-- three plain brass dials. Sal's whiteboard says the code is the numbers boxed in orange paint on
-- Floors 4, 8 and 12. A wrong code jams the dials for a minute (the server keeps the clock).
-- client/Skyframe swings the door open once it's right.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Sky = require(Shared:WaitForChild("Skyframe")) :: any
local Quests = require(Shared:WaitForChild("SideQuests")) :: any

local Ui = require(script.Parent.Parent.Ui)
local Kit = require(script.Parent.Kit)
local Puzzle = require(script.Parent.StarCircle) :: any
local Sfx = require(script.Parent.Parent.Sounds.Sfx) :: any

local SkySafe = {}

local W, H = 480, 380
local BRASS = Color3.fromHex("#c9a227")
local GREEN = Color3.fromHex("#2e7d32")
local RED = Color3.fromHex("#c62828")

-- (preset: the dials to start at, for previews.)
function SkySafe.dials(ctx: any, remote: RemoteEvent?, done: (() -> ())?, preset: { number }?)
	local digits = table.clone(preset or { 0, 0, 0 })
	local opened = false
	local overlay, face = Puzzle.card(ctx, W, H)
	Kit.title(face, "🔒 Sal's safe", 16, 28)
	-- (No numbers written down: the player found them.)
	Ui.text({ Text = "A wrong code jams it for a minute.", Body = true, TextSize = 19, TextColor3 = Puzzle.INK, Position = UDim2.fromOffset(20, 54), Size = UDim2.new(1, -40, 0, 24), Parent = face })
	local DW, GAP = 100, 26
	local x0 = (W - (DW * 3 + GAP * 2)) / 2
	local shown: { TextLabel } = {}
	local function show()
		for i, l in shown do
			l.Text = tostring(digits[i])
		end
	end
	for i = 1, #Sky.CODE do
		local x = x0 + (i - 1) * (DW + GAP)
		Puzzle.holdButton(face, "▲", x + 18, 96, DW - 36, 36, function()
			if not opened then
				digits[i] = (digits[i] + 1) % 10
				pcall(Sfx.wheel.tick)
				show()
			end
		end)
		local wheel = Ui.new("Frame", { Position = UDim2.fromOffset(x + 10, 140), Size = UDim2.fromOffset(DW - 20, 80), BackgroundColor3 = BRASS, Parent = face }, {
			Ui.corner(40),
			Ui.stroke(3, Puzzle.INK),
			Ui.gradient("#e8c65a", "#9c7a17"),
		})
		local digit = Ui.text({ Text = "0", TextSize = 46, TextColor3 = Color3.fromHex("#fff6dc"), Size = UDim2.fromScale(1, 1), Parent = wheel })
		Ui.new("UIStroke", { Thickness = 3, Color = Color3.fromHex("#3a2a10"), Parent = digit })
		table.insert(shown, digit)
		Puzzle.holdButton(face, "▼", x + 18, 228, DW - 36, 36, function()
			if not opened then
				digits[i] = (digits[i] + 9) % 10
				pcall(Sfx.wheel.tick)
				show()
			end
		end)
	end
	local line = Ui.text({ Text = "", Body = true, TextSize = 19, TextColor3 = Puzzle.INK, Position = UDim2.fromOffset(20, 276), Size = UDim2.new(1, -40, 0, 22), Parent = face })
	local reply: RBXScriptConnection? = nil
	local jamUntil = 0
	local function close()
		opened = true -- (stops the jam countdown)
		if reply then
			reply:Disconnect()
		end
		Kit.dismiss(overlay)
		if done then
			done()
		end
	end
	if remote then
		reply = remote.OnClientEvent:Connect(function(action: string, ok: boolean, jam: number?)
			if action ~= "open" then
				return
			end
			if ok then
				opened = true
				line.Text = "Clunk! The door swings open: the hoist key!"
				line.TextColor3 = GREEN
				pcall(Sfx.key)
				task.delay(1.6, close)
			elseif jam then
				-- Jammed: count down till the dials turn again.
				line.TextColor3 = RED
				pcall(Sfx.error)
				local first = jamUntil <= os.clock()
				jamUntil = os.clock() + jam
				if first then
					task.spawn(function()
						while not opened and os.clock() < jamUntil do
							local left = math.ceil(jamUntil - os.clock())
							line.Text = string.format("The dials jam! Try again in %d:%02d", left // 60, left % 60)
							task.wait(0.25)
						end
						if not opened then
							line.Text = "The dials turn freely again."
							line.TextColor3 = Puzzle.INK
						end
					end)
				end
			else
				line.Text = "Step right up to the safe."
				line.TextColor3 = RED
				pcall(Sfx.error)
			end
		end)
	end
	Kit.buttons(face, H - 60, {
		{
			text = "Pull the handle",
			go = function()
				if remote and not opened then
					remote:FireServer("open", digits)
				end
			end,
		},
		{ text = "Close", kind = "grey", go = close },
	})
	show()
end

function SkySafe.start(ctx: any)
	local remotes = ReplicatedStorage:WaitForChild("Cartopia", 30)
	local remote = remotes and remotes:WaitForChild("SkySafe", 30) :: RemoteEvent?
	local step = 0
	for i, s in Quests.byId.skyframe.steps do
		if s.needs == Sky.SAFE_KEY then
			step = i
		end
	end
	if step == 0 then
		return
	end
	local S = Sky.SAFE
	local x, y, z = Sky.at(S.a, S.y + 2.4, S.l + S.d / 2 + 0.3)
	local a = Instance.new("Part")
	a.Name = "SkySafeDials"
	a.Anchored = true
	a.CanCollide = false
	a.CanQuery = false
	a.CanTouch = false
	a.Transparency = 1
	a.Size = Vector3.new(1, 1, 1)
	a.Position = Vector3.new(x, y, z)
	a.Parent = workspace
	local p = Instance.new("ProximityPrompt")
	p.ActionText = "Turn the dials"
	p.ObjectText = "Sal's safe"
	p.KeyboardKeyCode = Enum.KeyCode.E
	p.GamepadKeyCode = Enum.KeyCode.ButtonX
	p.HoldDuration = 0
	p.MaxActivationDistance = Sky.SAFE_NEAR
	p.RequiresLineOfSight = false
	p.Enabled = false
	p.Parent = a
	local open = false
	p.Triggered:Connect(function()
		if open then
			return
		end
		open = true
		SkySafe.dials(ctx, remote, function()
			open = false
		end)
	end)
	local player = Players.LocalPlayer
	local function update()
		local prog = Quests.decode(player:GetAttribute("SideQuests") :: string?)
		p.Enabled = (prog.skyframe or 0) == step and player:GetAttribute("SkySafe") ~= true
	end
	player:GetAttributeChangedSignal("SideQuests"):Connect(update)
	player:GetAttributeChangedSignal("SkySafe"):Connect(update)
	update()
end

return SkySafe
