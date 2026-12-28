--!strict
-- Bunker 9's three puzzle cards (shared/Bunker; server/Bunker checks each):
--   - the hatch's code dials, on a post by the boathouse hatch: the three masts' codes, three
--     figures each, with the codes the player has heard written in;
--   - the junction board on Level 2: tap a cable tile to turn it a quarter; join the power coming in
--     on the left to the lamp on the right and it goes off by itself;
--   - the command door's keypad on Level 3: four figures (the officers' notes say which).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Bk = require(Shared:WaitForChild("Bunker")) :: any
local Quests = require(Shared:WaitForChild("SideQuests")) :: any

local Ui = require(script.Parent.Parent.Ui)
local Kit = require(script.Parent.Kit)
local Puzzle = require(script.Parent.StarCircle) :: any
local Sfx = require(script.Parent.Parent.Sounds.Sfx) :: any

local Bunker = {}

local OLIVE = Color3.fromHex("#4b5a3a")
local GREEN = Color3.fromHex("#2e7d32")
local RED = Color3.fromHex("#c62828")
local PHOSPHOR = Color3.fromHex("#5dff9a")

-- A reply line on a card, and a way to set it.
local function replyLine(face: Instance, y: number, w: number): (text: string, color: Color3?) -> ()
	local line = Ui.text({ Text = "", Body = true, TextSize = 19, TextColor3 = Puzzle.INK, Position = UDim2.fromOffset(20, y), Size = UDim2.fromOffset(w - 40, 24), Parent = face })
	return function(text: string, color: Color3?)
		line.Text = text
		line.TextColor3 = color or Puzzle.INK
	end
end

-- Listens for the server's answer to one action while a card is up.
local function listen(remote: RemoteEvent?, action: string, go: (ok: boolean, extra: any) -> ()): RBXScriptConnection?
	if not remote then
		return nil
	end
	return remote.OnClientEvent:Connect(function(a: string, ok: boolean, extra: any)
		if a == action then
			go(ok, extra)
		end
	end)
end

-- ---------------------------------------------------------------------------------------------
-- The hatch: three codes of three figures.

local HW, HH = 640, 390

-- (heard: which masts' codes the player has; preset: dials to start at, for previews.)
function Bunker.hatch(ctx: any, remote: RemoteEvent?, done: (() -> ())?, heard: { boolean }, preset: { { number } }?)
	local digits: { { number } } = {}
	for k = 1, 3 do
		digits[k] = table.clone(preset and preset[k] or { 0, 0, 0 })
	end
	local opened = false
	local overlay, face = Puzzle.card(ctx, HW, HH)
	Kit.title(face, "📻 The hatch's code dials", 16, 28)
	-- (The codes heard so far, written down.)
	local notes = {}
	for k, m in Bk.MASTS do
		table.insert(notes, if heard[k] then `{m.letter} {Bk.codeText(k)}` else `{m.letter} ???`)
	end
	Ui.text({ Text = "📝 " .. table.concat(notes, "     "), Body = true, TextSize = 20, TextColor3 = Puzzle.INK, Position = UDim2.fromOffset(20, 54), Size = UDim2.new(1, -40, 0, 24), Parent = face })
	local DW, GAP, GROUP = 48, 8, 36
	local gw = DW * 3 + GAP * 2
	local x0 = (HW - (gw * 3 + GROUP * 2)) / 2
	local shown: { { TextLabel } } = {}
	local function show()
		for k, row in shown do
			for i, l in row do
				l.Text = tostring(digits[k][i])
			end
		end
	end
	for k, m in Bk.MASTS do
		local gx = x0 + (k - 1) * (gw + GROUP)
		-- (The mast's letter plate over its three dials.)
		local plate = Ui.new("Frame", { Position = UDim2.fromOffset(gx, 90), Size = UDim2.fromOffset(gw, 34), BackgroundColor3 = OLIVE, Parent = face }, {
			Ui.corner(10),
			Ui.stroke(2.5, Puzzle.INK),
			Ui.gradient("#647553", "#3c4a2e"),
		})
		Ui.text({ Text = `{m.letter}  {string.upper(m.hour)}`, TextSize = 20, TextColor3 = Color3.fromHex("#f4f1de"), Size = UDim2.fromScale(1, 1), Parent = plate })
		shown[k] = {}
		for i = 1, 3 do
			local x = gx + (i - 1) * (DW + GAP)
			Puzzle.holdButton(face, "▲", x + 2, 134, DW - 4, 34, function()
				if not opened then
					digits[k][i] = (digits[k][i] + 1) % 10
					pcall(Sfx.wheel.tick)
					show()
				end
			end)
			local wheel = Ui.new("Frame", { Position = UDim2.fromOffset(x, 174), Size = UDim2.fromOffset(DW, 64), BackgroundColor3 = Color3.fromHex("#2b2f2a"), Parent = face }, {
				Ui.corner(12),
				Ui.stroke(3, Puzzle.INK),
				Ui.gradient("#4a5048", "#1d201c"),
			})
			local digit = Ui.text({ Text = "0", TextSize = 40, TextColor3 = Color3.fromHex("#f4f1de"), Size = UDim2.fromScale(1, 1), Parent = wheel })
			table.insert(shown[k], digit)
			Puzzle.holdButton(face, "▼", x + 2, 244, DW - 4, 34, function()
				if not opened then
					digits[k][i] = (digits[k][i] + 9) % 10
					pcall(Sfx.wheel.tick)
					show()
				end
			end)
		end
	end
	local say = replyLine(face, 292, HW)
	local reply: RBXScriptConnection? = nil
	local function close()
		if reply then
			reply:Disconnect()
		end
		Kit.dismiss(overlay)
		if done then
			done()
		end
	end
	reply = listen(remote, "hatch", function(ok: boolean, extra: any)
		if ok then
			opened = true
			say("Clunk! The bolts slide back and the hatch swings up.", GREEN)
			pcall(Sfx.key)
			task.delay(1.6, close)
		elseif extra == "wrong" then
			say("The bolts won't move. Check the codes.", RED)
			pcall(Sfx.error)
		else
			say("Locked tight. You need all three masts' codes first.", RED)
			pcall(Sfx.error)
		end
	end)
	Kit.buttons(face, HH - 60, {
		{
			text = "Pull the lever",
			go = function()
				if remote and not opened then
					remote:FireServer("hatch", digits)
				end
			end,
		},
		{ text = "Close", kind = "grey", go = close },
	})
	show()
end

-- ---------------------------------------------------------------------------------------------
-- The junction board: turn the cable tiles to carry the power across.

local TILE, TGAP = 66, 6
local WW = 40 + 36 + Bk.WIRE.cols * TILE + (Bk.WIRE.cols - 1) * TGAP + 36 + 40
local WH = 74 + Bk.WIRE.rows * TILE + (Bk.WIRE.rows - 1) * TGAP + 24 + 30 + 74

local ARMS = { { 1, 0, -1 }, { 2, 1, 0 }, { 4, 0, 1 }, { 8, -1, 0 } } -- bit, x, y

-- (preset: the turns to start at, for previews.)
function Bunker.wiring(ctx: any, remote: RemoteEvent?, done: (() -> ())?, preset: { { number } }?)
	local W = Bk.WIRE
	local turns: { { number } } = {}
	for r = 1, W.rows do
		turns[r] = table.clone((preset or W.start)[r])
	end
	local solved = false
	local overlay, face = Puzzle.card(ctx, WW, WH)
	Kit.title(face, "⚡ The junction board", 16, 28)
	Ui.text({ Text = "Tap a tile to turn it. Carry the power to the lamp.", Body = true, TextSize = 19, TextColor3 = Puzzle.INK, Position = UDim2.fromOffset(20, 50), Size = UDim2.new(1, -40, 0, 22), Parent = face })
	local bx = 40 + 36
	local by = 94 -- (the board's edge 10 above it, clear of the hint)
	local board = Ui.new("Frame", {
		Position = UDim2.fromOffset(bx - 10, by - 10),
		Size = UDim2.fromOffset(W.cols * TILE + (W.cols - 1) * TGAP + 20, W.rows * TILE + (W.rows - 1) * TGAP + 20),
		BackgroundColor3 = Color3.fromHex("#2a2f28"),
		Parent = face,
	}, { Ui.corner(14), Ui.stroke(3, Puzzle.INK), Ui.gradient("#3a4137", "#1c201b") })
	local function rowY(r: number): number
		return by + (r - 1) * (TILE + TGAP)
	end
	-- (The power coming in, and the lamp it must reach.)
	Ui.text({ Text = "⚡", TextSize = 30, Position = UDim2.fromOffset(bx - 44, rowY(W.inRow) + TILE / 2 - 18), Size = UDim2.fromOffset(32, 36), Parent = face })
	local lamp = Ui.text({ Text = "💡", TextSize = 30, TextTransparency = 0.55, Position = UDim2.fromOffset(bx + W.cols * TILE + (W.cols - 1) * TGAP + 12, rowY(W.outRow) + TILE / 2 - 18), Size = UDim2.fromOffset(32, 36), Parent = face })
	local cells: { { { hub: Frame, arms: { Frame }, box: TextButton } } } = {}
	local say = replyLine(face, by + W.rows * (TILE + TGAP) + 8, WW)
	local function draw()
		local lit, out = Bk.powered(turns)
		for r = 1, W.rows do
			for c = 1, W.cols do
				local cell = cells[r][c]
				local e = Bk.ends(W.tiles[r][c], turns[r][c])
				local colour = if lit[r][c] then PHOSPHOR else Color3.fromHex("#9aa39a")
				for i, a in ARMS do
					cell.arms[i].Visible = bit32.band(e, a[1]) ~= 0
					cell.arms[i].BackgroundColor3 = colour
				end
				cell.hub.BackgroundColor3 = colour
			end
		end
		lamp.TextTransparency = if out then 0 else 0.55
		return out
	end
	for r = 1, W.rows do
		cells[r] = {}
		for c = 1, W.cols do
			local x = (c - 1) * (TILE + TGAP) + 10
			local y = (r - 1) * (TILE + TGAP) + 10
			local box = Ui.new("TextButton", {
				Text = "",
				AutoButtonColor = false,
				Position = UDim2.fromOffset(x, y),
				Size = UDim2.fromOffset(TILE, TILE),
				BackgroundColor3 = Color3.fromHex("#454c42"),
				Parent = board,
			}, { Ui.corner(10), Ui.stroke(2, Color3.fromHex("#141713")) }) :: TextButton
			local arms = {}
			local thick = 12
			for _, a in ARMS do
				-- (An arm from the middle out to the tile's side.)
				local horizontal = a[2] ~= 0
				local arm = Ui.new("Frame", {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromOffset(TILE / 2 + a[2] * TILE / 4, TILE / 2 + a[3] * TILE / 4),
					Size = if horizontal then UDim2.fromOffset(TILE / 2 + 2, thick) else UDim2.fromOffset(thick, TILE / 2 + 2),
					BorderSizePixel = 0,
					Active = false,
					Parent = box,
				}, { Ui.corner(thick / 2) })
				table.insert(arms, arm)
			end
			local hub = Ui.new("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(TILE / 2, TILE / 2),
				Size = UDim2.fromOffset(20, 20),
				BorderSizePixel = 0,
				Active = false,
				Parent = box,
			}, { Ui.corner(10), Ui.stroke(2, Color3.fromHex("#141713")) })
			cells[r][c] = { hub = hub, arms = arms, box = box }
			box.Activated:Connect(function()
				if solved then
					return
				end
				turns[r][c] = (turns[r][c] + 1) % 4
				pcall(Sfx.wheel.tick)
				if draw() and remote then
					solved = true
					say("Power's through! Sending it down the line...", GREEN)
					remote:FireServer("wire", turns)
				end
			end)
		end
	end
	local reply: RBXScriptConnection? = nil
	local function close()
		if reply then
			reply:Disconnect()
		end
		Kit.dismiss(overlay)
		if done then
			done()
		end
	end
	reply = listen(remote, "wire", function(ok: boolean)
		if ok then
			say("The board hums. Level 3's hatch slides open!", GREEN)
			pcall(Sfx.key)
			task.delay(1.6, close)
		else
			solved = false
			say("Sparks! Something's not joined up. Try again.", RED)
			pcall(Sfx.error)
		end
	end)
	Kit.buttons(face, WH - 60, { { text = "Close", kind = "grey", go = close } })
	draw()
end

-- ---------------------------------------------------------------------------------------------
-- The command door's keypad: four figures.

local KW, KH = 380, 530

-- (preset: figures already typed, for previews.)
function Bunker.keypad(ctx: any, remote: RemoteEvent?, done: (() -> ())?, preset: { number }?)
	local typed: { number } = table.clone(preset or {})
	local busy = false
	local overlay, face = Puzzle.card(ctx, KW, KH)
	Kit.title(face, "🚪 Command room", 16, 28)
	local screen = Ui.new("Frame", { Position = UDim2.fromOffset(40, 56), Size = UDim2.fromOffset(KW - 80, 64), BackgroundColor3 = Color3.fromHex("#0d1a10"), Parent = face }, {
		Ui.corner(12),
		Ui.stroke(3, Puzzle.INK),
	})
	local readout = Ui.text({ Text = "", TextSize = 40, TextColor3 = PHOSPHOR, Size = UDim2.fromScale(1, 1), Parent = screen })
	local function show()
		local s = {}
		for i = 1, 4 do
			s[i] = if typed[i] then tostring(typed[i]) else "_"
		end
		readout.Text = table.concat(s, "  ")
	end
	local say = replyLine(face, KH - 98, KW)
	local function press(d: number)
		if busy or #typed >= 4 then
			return
		end
		table.insert(typed, d)
		pcall(Sfx.wheel.tick)
		show()
		if #typed == 4 and remote then
			busy = true
			remote:FireServer("cmd", typed)
		end
	end
	local BW, BH, G = 80, 56, 12
	local kx = (KW - (BW * 3 + G * 2)) / 2
	local keys = { "1", "2", "3", "4", "5", "6", "7", "8", "9", "✖", "0", "⌫" }
	for i, label in keys do
		local col, row = (i - 1) % 3, (i - 1) // 3
		local key = Ui.new("TextButton", {
			Text = "",
			AutoButtonColor = true,
			Position = UDim2.fromOffset(kx + col * (BW + G), 134 + row * (BH + G)),
			Size = UDim2.fromOffset(BW, BH),
			BackgroundColor3 = Color3.fromHex("#4a5048"),
			Parent = face,
		}, { Ui.corner(12), Ui.stroke(2.5, Puzzle.INK), Ui.gradient("#5c6359", "#30352e") }) :: TextButton
		Ui.text({ Text = label, TextSize = 30, TextColor3 = Color3.fromHex("#f4f1de"), Size = UDim2.fromScale(1, 1), Parent = key })
		key.Activated:Connect(function()
			if label == "✖" then
				if not busy then
					table.clear(typed)
					pcall(Sfx.wheel.tick)
					show()
				end
			elseif label == "⌫" then
				if not busy and #typed > 0 then
					table.remove(typed)
					pcall(Sfx.wheel.tick)
					show()
				end
			else
				press(tonumber(label) :: number)
			end
		end)
	end
	local reply: RBXScriptConnection? = nil
	local function close()
		if reply then
			reply:Disconnect()
		end
		Kit.dismiss(overlay)
		if done then
			done()
		end
	end
	reply = listen(remote, "cmd", function(ok: boolean)
		if ok then
			say("ACCESS GRANTED. The door rolls aside.", GREEN)
			readout.TextColor3 = PHOSPHOR
			pcall(Sfx.key)
			task.delay(1.6, close)
		else
			say("ACCESS DENIED. The officers' notes know the code.", RED)
			pcall(Sfx.error)
			task.delay(0.9, function()
				table.clear(typed)
				busy = false
				show()
			end)
		end
	end)
	Kit.buttons(face, KH - 60, { { text = "Close", kind = "grey", go = close } })
	show()
end

-- ---------------------------------------------------------------------------------------------
-- The prompts that open them.

local function prompt(name: string, at: Vector3, action: string, object: string, dist: number): ProximityPrompt
	local a = Instance.new("Part")
	a.Name = name
	a.Anchored = true
	a.CanCollide = false
	a.CanQuery = false
	a.CanTouch = false
	a.Transparency = 1
	a.Size = Vector3.new(1, 1, 1)
	a.Position = at
	a.Parent = workspace
	local p = Instance.new("ProximityPrompt")
	p.ActionText = action
	p.ObjectText = object
	p.KeyboardKeyCode = Enum.KeyCode.E
	p.GamepadKeyCode = Enum.KeyCode.ButtonX
	p.HoldDuration = 0
	p.MaxActivationDistance = dist
	p.RequiresLineOfSight = false
	p.Enabled = false
	p.Parent = a
	return p
end

function Bunker.start(ctx: any)
	local remotes = ReplicatedStorage:WaitForChild("Cartopia", 30)
	local remote = remotes and remotes:WaitForChild("Bunker", 30) :: RemoteEvent?
	local player = Players.LocalPlayer
	local function at(u: number, v: number, y: number): Vector3
		local x, z = Bk.toWorld(u, v)
		return Vector3.new(x, y, z)
	end
	local dials = prompt("BunkerDials", at(Bk.PANEL.u, Bk.PANEL.v, Bk.BOAT.y + 3), "Turn the dials", "Hatch lock", 8)
	local board = prompt("BunkerBoard", at(Bk.WIRE_AT.u + 1.5, Bk.WIRE_AT.v, Bk.Y2 + 4), "Fix the wiring", "Junction board", 8)
	local pad = prompt("BunkerKeypad", at(Bk.KEYPAD.u, Bk.KEYPAD.v, Bk.Y3 + 4), "Enter the code", "Keypad", 8)
	local open = false
	local function opener(go: (done: () -> ()) -> ())
		return function()
			if open then
				return
			end
			open = true
			go(function()
				open = false
			end)
		end
	end
	local function attr(): any
		return player:GetAttribute("Bunker")
	end
	dials.Triggered:Connect(opener(function(done)
		local heard = {}
		for k, key in Bk.HEARD do
			heard[k] = Bk.has(attr(), key)
		end
		Bunker.hatch(ctx, remote, done, heard)
	end))
	board.Triggered:Connect(opener(function(done)
		Bunker.wiring(ctx, remote, done)
	end))
	pad.Triggered:Connect(opener(function(done)
		Bunker.keypad(ctx, remote, done)
	end))
	local function update()
		local s = Quests.decode(player:GetAttribute("SideQuests") :: string?).bunker or 0
		dials.Enabled = s >= 2 and s <= 5 and not Bk.has(attr(), Bk.HATCH_KEY)
		board.Enabled = s == 7 and not Bk.has(attr(), Bk.WIRED_KEY)
		pad.Enabled = s == 8 and not Bk.has(attr(), Bk.CMD_KEY)
	end
	player:GetAttributeChangedSignal("SideQuests"):Connect(update)
	player:GetAttributeChangedSignal("Bunker"):Connect(update)
	update()
end

return Bunker
