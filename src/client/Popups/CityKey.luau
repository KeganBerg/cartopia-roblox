--!strict
-- The Founder's Key's vault (shared/CityKey; server/CityKey checks): at the hatch by Highvale
-- Square's fountain, on that step of the City Key's chain, E (or a tap) opens its four plain brass
-- dials. The bench plaque's riddle gives their order; each number is read off its clue's object.
-- A wrong code jams the hatch for a couple of minutes (server/CityKey keeps the clock).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Key = require(Shared:WaitForChild("CityKey")) :: any
local Quests = require(Shared:WaitForChild("SideQuests")) :: any

local Ui = require(script.Parent.Parent.Ui)
local Kit = require(script.Parent.Kit)
local Puzzle = require(script.Parent.StarCircle) :: any
local Sfx = require(script.Parent.Parent.Sounds.Sfx) :: any

local CityKey = {}

local W, H = 560, 380
local BRASS = Color3.fromHex("#c9a227")

-- (preset: the dials to start at, for previews.)
function CityKey.vault(ctx: any, remote: RemoteEvent?, done: (() -> ())?, preset: { number }?)
	local digits = table.clone(preset or { 0, 0, 0, 0 })
	local opened = false
	local overlay, face = Puzzle.card(ctx, W, H)
	Kit.title(face, "🗝️ The founder's vault", 16, 28)
	-- (No numbers written down: the player found them.)
	Ui.text({ Text = `A wrong code jams it for {math.floor(Key.JAM / 60)} minutes.`, Body = true, TextSize = 19, TextColor3 = Puzzle.INK, Position = UDim2.fromOffset(20, 54), Size = UDim2.new(1, -40, 0, 24), Parent = face })
	local ROMAN = { "I", "II", "III", "IV" }
	local DW, GAP = 100, 22
	local x0 = (W - (DW * 4 + GAP * 3)) / 2
	local shown: { TextLabel } = {}
	local function show()
		for i, l in shown do
			l.Text = tostring(digits[i])
		end
	end
	for i, d in Key.DIALS do
		local x = x0 + (i - 1) * (DW + GAP)
		Ui.text({ Text = ROMAN[i], TextSize = 30, TextColor3 = Puzzle.INK, Position = UDim2.fromOffset(x, 88), Size = UDim2.fromOffset(DW, 40), Parent = face })
		Puzzle.holdButton(face, "▲", x + 18, 134, DW - 36, 36, function()
			if not opened then
				digits[i] = (digits[i] + 1) % 10
				pcall(Sfx.wheel.tick)
				show()
			end
		end)
		local wheel = Ui.new("Frame", { Position = UDim2.fromOffset(x + 10, 176), Size = UDim2.fromOffset(DW - 20, 70), BackgroundColor3 = BRASS, Parent = face }, {
			Ui.corner(14),
			Ui.stroke(3, Puzzle.INK),
			Ui.gradient("#e8c65a", "#9c7a17"),
		})
		local digit = Ui.text({ Text = "0", TextSize = 46, TextColor3 = Color3.fromHex("#fff6dc"), Size = UDim2.fromScale(1, 1), Parent = wheel })
		Ui.new("UIStroke", { Thickness = 3, Color = Color3.fromHex("#3a2a10"), Parent = digit })
		table.insert(shown, digit)
		Puzzle.holdButton(face, "▼", x + 18, 254, DW - 36, 36, function()
			if not opened then
				digits[i] = (digits[i] + 9) % 10
				pcall(Sfx.wheel.tick)
				show()
			end
		end)
	end
	local line = Ui.text({ Text = "", Body = true, TextSize = 19, TextColor3 = Puzzle.INK, Position = UDim2.fromOffset(20, 296), Size = UDim2.new(1, -40, 0, 22), Parent = face })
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
				line.Text = "Click! The hatch swings open."
				line.TextColor3 = Color3.fromHex("#2e7d32")
				pcall(Sfx.key)
				task.delay(1.6, close)
			elseif jam then
				-- Jammed: count down till the dials turn again.
				line.TextColor3 = Color3.fromHex("#c62828")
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
				line.Text = "The key won't turn."
				line.TextColor3 = Color3.fromHex("#c62828")
				pcall(Sfx.error)
			end
		end)
	end
	Kit.buttons(face, H - 60, {
		{
			text = "Turn the key",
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

function CityKey.start(ctx: any)
	local remotes = ReplicatedStorage:WaitForChild("Cartopia", 30)
	local remote = remotes and remotes:WaitForChild("CityKey", 30) :: RemoteEvent?
	local q = Quests.byId.cityKey
	local step, spot = 0, nil
	for i, s in q.steps do
		if s.needs == Key.VAULT_KEY then
			step, spot = i, s
		end
	end
	if not spot then
		return
	end
	local a = Instance.new("Part")
	a.Name = "CityKeyVault"
	a.Anchored = true
	a.CanCollide = false
	a.CanQuery = false
	a.CanTouch = false
	a.Transparency = 1
	a.Size = Vector3.new(1, 1, 1)
	a.Position = Vector3.new(spot.x, spot.y + 3, spot.z)
	a.Parent = workspace
	local p = Instance.new("ProximityPrompt")
	p.ActionText = "Turn the dials"
	p.ObjectText = "Iron hatch"
	p.KeyboardKeyCode = Enum.KeyCode.E
	p.GamepadKeyCode = Enum.KeyCode.ButtonX
	p.HoldDuration = 0
	p.MaxActivationDistance = Key.NEAR
	p.RequiresLineOfSight = false
	p.Enabled = false
	p.Parent = a
	local open = false
	p.Triggered:Connect(function()
		if open then
			return
		end
		open = true
		CityKey.vault(ctx, remote, function()
			open = false
		end)
	end)
	local function update()
		local prog = Quests.decode(Players.LocalPlayer:GetAttribute("SideQuests") :: string?)
		p.Enabled = (prog.cityKey or 0) == step
	end
	Players.LocalPlayer:GetAttributeChangedSignal("SideQuests"):Connect(update)
	update()
end

return CityKey
