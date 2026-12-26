--!strict
-- Augustin Vale's piano in the shut ballroom (shared/Vale; server/Vale checks each note): eight ivory
-- keys and six places for his song. The six old posters in the village each hold a year and a note;
-- oldest first. A wrong note and the song starts again. client/Vale opens this (ValePiano.open).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Vale = require(Shared:WaitForChild("Vale")) :: any

local Ui = require(script.Parent.Parent.Ui)
local Kit = require(script.Parent.Kit)
local Puzzle = require(script.Parent.StarCircle) :: any
local Sfx = require(script.Parent.Parent.Sounds.Sfx) :: any

local ValePiano = {}

local W, H = 620, 464
local INK = Puzzle.INK
local GREEN = Color3.fromHex("#2e7d32")
local RED = Color3.fromHex("#c62828")
local SONG = Vale.SONG

local saved: any = nil
local showing = false

local function play(pitch: number)
	-- (The soft bell the manor's music box and organ play too, client/Mansion.)
	pcall(function()
		Sfx.play("arcade-ding", { speed = 0.7 * pitch, volume = 0.45 })
	end)
end

-- (state: the player's, for previews; remote nil in previews.)
function ValePiano.piano(ctx: any, remote: RemoteEvent?, state: any?, done: (() -> ())?)
	local player = Players.LocalPlayer
	local function now(): any
		return state or Vale.decode(player:GetAttribute("Vale") :: string?)
	end
	local overlay, face = Puzzle.card(ctx, W, H)
	Kit.title(face, "Vale's Piano", 16, 28)
	Ui.text({ Text = "Six winters, six posters in the village. Play them oldest first.", Body = true, TextSize = 19, TextColor3 = INK, Position = UDim2.fromOffset(20, 54), Size = UDim2.new(1, -40, 0, 24), Parent = face })
	-- The song so far.
	local SL, SG = 48, 12
	local x0 = (W - (SL * #SONG + SG * (#SONG - 1))) / 2
	local slots: { { box: Frame, label: TextLabel } } = {}
	for k = 1, #SONG do
		local f = Ui.new("Frame", { Name = "Note", Position = UDim2.fromOffset(x0 + (k - 1) * (SL + SG), 90), Size = UDim2.fromOffset(SL, SL), BackgroundColor3 = Color3.fromHex("#efe6d2"), Parent = face }, { Ui.corner(12), Ui.stroke(2.5, INK) }) :: Frame
		slots[k] = { box = f, label = Ui.text({ Text = "", TextSize = 26, Size = UDim2.fromScale(1, 1), Parent = f }) }
	end
	local line = Ui.text({ Text = "", Body = true, TextSize = 19, TextColor3 = INK, Position = UDim2.fromOffset(20, 148), Size = UDim2.new(1, -40, 0, 24), Parent = face })
	local function draw()
		local n = now().notes or 0
		for k, q in slots do
			local on = k <= n
			q.label.Text = if on then SONG[k] else ""
			q.box.BackgroundColor3 = Color3.fromHex(if on then "#ffc62e" else "#efe6d2")
		end
	end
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
	-- Eight white keys, C up to the high C, their black ones between, in the piano's black lacquer.
	local KW, KH = 68, 184
	local bx = (W - KW * 8) / 2
	local bed = Ui.new("Frame", { Name = "Keys", Position = UDim2.fromOffset(bx - 12, 178), Size = UDim2.fromOffset(KW * 8 + 24, KH + 20), BackgroundColor3 = Color3.new(1, 1, 1), Parent = face }, { Ui.corner(12), Ui.stroke(2.5, INK), Ui.gradient("#3a3c45", "#121317") })
	for i, k in Vale.KEYS do
		local key = Ui.new("TextButton", {
			Name = "Key",
			Text = "",
			AutoButtonColor = true,
			Position = UDim2.fromOffset(12 + (i - 1) * KW + 2, 8),
			Size = UDim2.fromOffset(KW - 4, KH),
			BackgroundColor3 = Color3.fromHex("#f6efdc"),
			Parent = bed,
		}, { Ui.corner(8), Ui.gradient("#ffffff", "#d8cdb0") }) :: TextButton
		Ui.text({ Text = k.name, TextSize = 28, TextColor3 = Color3.fromHex("#3a2a1a"), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -10), Size = UDim2.fromOffset(KW - 8, 34), Stroke = 0, Parent = key })
		key.Activated:Connect(function()
			if closed then
				return
			end
			play(k.pitch)
			if remote then
				remote:FireServer("press", k.id)
			end
		end)
	end
	for _, i in { 1, 2, 4, 5, 6 } do
		Ui.new("Frame", { Name = "Sharp", Active = true, Position = UDim2.fromOffset(12 + i * KW - 19, 8), Size = UDim2.fromOffset(38, 104), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 3, Parent = bed }, { Ui.corner(7), Ui.stroke(1.5, Color3.fromHex("#000000")), Ui.gradient("#4a4d58", "#0d0e11") })
	end
	if remote then
		reply = remote.OnClientEvent:Connect(function(action: string, _id: string, result: string)
			if action ~= "press" then
				return
			end
			line.TextColor3 = INK
			if result == "open" then
				line.Text = "The last note rings on... and the cellar door swings open!"
				line.TextColor3 = GREEN
				pcall(Sfx.key)
				task.delay(2.2, close)
			elseif result == "wrong" then
				line.Text = "A sour note. The song starts again."
				line.TextColor3 = RED
			elseif result == "note" then
				line.Text = "Yes... the strings hum along."
			elseif result == "far" then
				line.Text = "Sit down at the piano first."
				line.TextColor3 = RED
			end
			task.defer(draw)
		end)
		watch = player:GetAttributeChangedSignal("Vale"):Connect(draw)
	end
	Kit.buttons(face, H - 62, { { text = "Close", kind = "grey", go = close } })
	draw()
end

-- Opened from client/Vale's prompt at the piano.
function ValePiano.open(remote: RemoteEvent?)
	if not saved or showing then
		return
	end
	showing = true
	ValePiano.piano(saved, remote, nil, function()
		showing = false
	end)
end

function ValePiano.start(ctx: any)
	saved = ctx
end

return ValePiano
