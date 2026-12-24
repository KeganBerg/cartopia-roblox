--!strict
-- The Sun Altar on Mount Ember's rim (shared/IslandTemple; server/IslandTemple checks): E (or a tap)
-- at the altar opens its four pedestals and the masks the player holds, each with its sun (dawn,
-- noon, dusk, the moon). Tap one to set it on the next pedestal. The smugglers' carving gives the
-- order; set one out of turn and every mask set so far drops back out. client/IslandTemple opens
-- this (TempleAltar.open).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Temple = require(Shared:WaitForChild("IslandTemple")) :: any

local Ui = require(script.Parent.Parent.Ui)
local Kit = require(script.Parent.Kit)
local Puzzle = require(script.Parent.StarCircle) :: any
local Sfx = require(script.Parent.Parent.Sounds.Sfx) :: any

local TempleAltar = {}

local W, H = 560, 420
local GOLD = Color3.fromHex("#e8b830")
local DARK = Color3.fromHex("#3a2a18")
local STONE = Color3.fromHex("#d9c9a3")
local GREEN = Color3.fromHex("#2e7d32")
local RED = Color3.fromHex("#c62828")

local saved: any = nil
local showing = false

-- (state: the player's temple state, for previews; remote nil in previews.)
function TempleAltar.altar(ctx: any, remote: RemoteEvent?, state: any?, done: (() -> ())?)
	local player = Players.LocalPlayer
	local function now(): any
		return state or Temple.decode(player:GetAttribute("Temple") :: string?)
	end
	local overlay, face = Puzzle.card(ctx, W, H)
	Kit.title(face, "The Sun Altar", 16, 28)
	Ui.text({ Text = "Set the masks as the carving says.", Body = true, TextSize = 19, TextColor3 = Puzzle.INK, Position = UDim2.fromOffset(20, 54), Size = UDim2.new(1, -40, 0, 24), Parent = face })
	-- The four pedestals.
	local SL, SG = 70, 22
	local sx0 = (W - (SL * 4 + SG * 3)) / 2
	local slots: { TextLabel } = {}
	for k = 1, 4 do
		local f = Ui.new("Frame", { Position = UDim2.fromOffset(sx0 + (k - 1) * (SL + SG), 92), Size = UDim2.fromOffset(SL, SL), BackgroundColor3 = STONE, Parent = face }, {
			Ui.round(),
			Ui.stroke(3, Puzzle.INK),
		})
		table.insert(slots, Ui.text({ Text = "", TextSize = 36, Size = UDim2.fromScale(1, 1), Parent = f }))
	end
	-- The masks they hold (not set yet).
	local tray = Ui.new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 180), Size = UDim2.new(1, 0, 0, 120), Parent = face })
	local line = Ui.text({ Text = "", Body = true, TextSize = 19, TextColor3 = Puzzle.INK, Position = UDim2.fromOffset(20, 306), Size = UDim2.new(1, -40, 0, 24), Parent = face })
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
		local set = s.set or {}
		for k, l in slots do
			local id = set[k]
			l.Text = if id then Temple.MASKS[id].icon else ""
			local f = l.Parent :: Frame
			-- (A set mask glows on a dark socket, gold round it; an empty one is bare stone.)
			f.BackgroundColor3 = if id then DARK else STONE
			local st = f:FindFirstChildOfClass("UIStroke")
			if st then
				st.Color = if id then GOLD else Puzzle.INK
			end
		end
		for _, c in tray:GetChildren() do
			c:Destroy()
		end
		local list = {}
		-- (Not in the carving's order: that's the puzzle.)
		for _, id in { "moon", "dusk", "dawn", "noon" } do
			if s.have[id] and not table.find(set, id) then
				table.insert(list, id)
			end
		end
		if #list == 0 and #set < 4 then
			line.Text = `Masks {Temple.count(s)}/4: find the rest.`
		end
		local TW, TG = 112, 14
		local x0 = (W - (TW * #list + TG * math.max(0, #list - 1))) / 2
		for i, id in list do
			local mask = Temple.MASKS[id]
			local b = Ui.new("TextButton", {
				Text = "",
				AutoButtonColor = false,
				BackgroundTransparency = 1,
				Position = UDim2.fromOffset(x0 + (i - 1) * (TW + TG), 0),
				Size = UDim2.fromOffset(TW, 120),
				Parent = tray,
			}) :: TextButton
			local disc = Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 0), Size = UDim2.fromOffset(80, 80), BackgroundColor3 = Color3.fromHex("#b89a6a"), Parent = b }, {
				Ui.round(),
				Ui.stroke(3, Color3.fromHex("#5a4424")),
				Ui.gradient("#d9be8a", "#8f7446"),
			})
			Ui.text({ Text = mask.icon, TextSize = 40, Size = UDim2.fromScale(1, 1), Parent = disc })
			Ui.text({ Text = mask.name, Body = true, TextSize = 16, TextColor3 = Puzzle.INK, Position = UDim2.fromOffset(0, 86), Size = UDim2.new(1, 0, 0, 30), TextWrapped = true, Parent = b })
			b.Activated:Connect(function()
				if remote and not closed then
					pcall(Sfx.click)
					remote:FireServer("place", id)
				end
			end)
		end
	end
	if remote then
		reply = remote.OnClientEvent:Connect(function(action: string, _id: string, result: string)
			if action ~= "place" then
				return
			end
			if result == "open" then
				line.Text = "The sun blazes... the Sun Door below rumbles open!"
				line.TextColor3 = GREEN
				pcall(Sfx.key)
				task.delay(1.8, close)
			elseif result == "wrong" then
				line.Text = "Crack! Wrong order: the masks drop back out."
				line.TextColor3 = RED
				pcall(Sfx.error)
			elseif result == "set" then
				line.Text = "Its eyes light up. It holds."
				line.TextColor3 = Puzzle.INK
			elseif result == "far" then
				line.Text = "Step right up to the altar."
				line.TextColor3 = RED
			end
			task.defer(draw)
		end)
		watch = player:GetAttributeChangedSignal("Temple"):Connect(draw)
	end
	Kit.buttons(face, H - 62, { { text = "Close", kind = "grey", go = close } })
	draw()
end

-- Opened from client/IslandTemple's prompt at the altar.
function TempleAltar.open(remote: RemoteEvent?)
	if not saved or showing then
		return
	end
	showing = true
	TempleAltar.altar(saved, remote, nil, function()
		showing = false
	end)
end

function TempleAltar.start(ctx: any)
	saved = ctx
end

return TempleAltar
