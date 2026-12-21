--!strict
-- The Saltwind Vault's round door (shared/Cove; server/Cove checks): E (or a tap) at the door opens
-- its three slots and the doubloons the player holds, each with its mark (the anchor, the star, the
-- lantern). Tap one to set it in the next slot. The captain's log only hints at the order; set one
-- out of turn and every one set so far clatters back out. client/Cove opens this (CoveVault.open).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Cove = require(Shared:WaitForChild("Cove")) :: any

local Ui = require(script.Parent.Parent.Ui)
local Kit = require(script.Parent.Kit)
local Puzzle = require(script.Parent.StarCircle) :: any
local Sfx = require(script.Parent.Parent.Sounds.Sfx) :: any

local CoveVault = {}

local W, H = 520, 410
local GOLD = Color3.fromHex("#e8b830")
local DARK = Color3.fromHex("#2a2420")
local GREEN = Color3.fromHex("#2e7d32")
local RED = Color3.fromHex("#c62828")

local saved: any = nil
local showing = false

-- (state: the player's cove state, for previews; remote nil in previews.)
function CoveVault.door(ctx: any, remote: RemoteEvent?, state: any?, done: (() -> ())?)
	local player = Players.LocalPlayer
	local function now(): any
		return state or Cove.decode(player:GetAttribute("Cove") :: string?)
	end
	local overlay, face = Puzzle.card(ctx, W, H)
	Kit.title(face, "The Saltwind Vault", 16, 28)
	Ui.text({ Text = "Set the doubloons as the captain sailed.", Body = true, TextSize = 19, TextColor3 = Puzzle.INK, Position = UDim2.fromOffset(20, 54), Size = UDim2.new(1, -40, 0, 24), Parent = face })
	-- The door's three slots.
	local SL, SG = 66, 26
	local sx0 = (W - (SL * 3 + SG * 2)) / 2
	local slots: { TextLabel } = {}
	for k = 1, 3 do
		local f = Ui.new("Frame", { Position = UDim2.fromOffset(sx0 + (k - 1) * (SL + SG), 92), Size = UDim2.fromOffset(SL, SL), BackgroundColor3 = DARK, Parent = face }, {
			Ui.round(),
			Ui.stroke(3, Puzzle.INK),
		})
		table.insert(slots, Ui.text({ Text = "", TextSize = 34, Size = UDim2.fromScale(1, 1), Parent = f }))
	end
	-- The doubloons they hold (not set yet).
	local tray = Ui.new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 176), Size = UDim2.new(1, 0, 0, 118), Parent = face })
	local line = Ui.text({ Text = "", Body = true, TextSize = 19, TextColor3 = Puzzle.INK, Position = UDim2.fromOffset(20, 300), Size = UDim2.new(1, -40, 0, 24), Parent = face })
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
			l.Text = if id then Cove.ITEMS[id].face else ""
			local f = l.Parent :: Frame
			f.BackgroundColor3 = if id then GOLD else DARK
		end
		for _, c in tray:GetChildren() do
			c:Destroy()
		end
		local list = {}
		for _, id in Cove.COINS do
			if s.have[id] and not table.find(set, id) then
				table.insert(list, id)
			end
		end
		if #list == 0 and #set < 3 then
			line.Text = `Doubloons {Cove.coins(s)}/3: find the rest.`
		end
		local TW, TG = 120, 20
		local x0 = (W - (TW * #list + TG * math.max(0, #list - 1))) / 2
		for i, id in list do
			local item = Cove.ITEMS[id]
			local b = Ui.new("TextButton", {
				Text = "",
				AutoButtonColor = false,
				BackgroundTransparency = 1,
				Position = UDim2.fromOffset(x0 + (i - 1) * (TW + TG), 0),
				Size = UDim2.fromOffset(TW, 118),
				Parent = tray,
			}) :: TextButton
			local coin = Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 0), Size = UDim2.fromOffset(80, 80), BackgroundColor3 = GOLD, Parent = b }, {
				Ui.round(),
				Ui.stroke(3, Color3.fromHex("#7a5410")),
				Ui.gradient("#ffe27a", "#c9921a"),
			})
			Ui.text({ Text = item.face, TextSize = 40, Size = UDim2.fromScale(1, 1), Parent = coin })
			Ui.text({ Text = item.name, Body = true, TextSize = 16, TextColor3 = Puzzle.INK, Position = UDim2.fromOffset(0, 86), Size = UDim2.new(1, 0, 0, 30), TextWrapped = true, Parent = b })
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
				line.Text = "Clunk... clunk... CLUNK! The door rolls aside."
				line.TextColor3 = GREEN
				pcall(Sfx.key)
				task.delay(1.6, close)
			elseif result == "wrong" then
				line.Text = "Clatter! Wrong order: the doubloons drop back out."
				line.TextColor3 = RED
				pcall(Sfx.error)
			elseif result == "set" then
				line.Text = "Clunk. It turns and holds."
				line.TextColor3 = Puzzle.INK
			elseif result == "far" then
				line.Text = "Step right up to the door."
				line.TextColor3 = RED
			end
			task.defer(draw)
		end)
		watch = player:GetAttributeChangedSignal("Cove"):Connect(draw)
	end
	Kit.buttons(face, H - 62, { { text = "Close", kind = "grey", go = close } })
	draw()
end

-- Opened from client/Cove's prompt at the door.
function CoveVault.open(remote: RemoteEvent?)
	if not saved or showing then
		return
	end
	showing = true
	CoveVault.door(saved, remote, nil, function()
		showing = false
	end)
end

function CoveVault.start(ctx: any)
	saved = ctx
end

return CoveVault
