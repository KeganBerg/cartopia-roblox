--!strict
-- Pick a track for the Grand Prix (Kegan, 2026-12-18: "Grand Prix now has two options to choose
-- from"): both grids open each hour, and tapping the event's pill or GO on the Grand Prix card
-- opens this card. One big button per track (shared/HubEvents.VENUES): its name, where it is and
-- what its grid's doing now (open, cars waiting, the countdown, a race on). Tapping one asks the
-- server to put you on that grid (server/HubEvents "go"); the dark backdrop or X closes it.

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ui = require(script.Parent.Ui) :: any
local Motion = require(script.Parent.Motion) :: any
local Ev = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("HubEvents")) :: any

local GpPick = {}

local W = 380
local ROW = 88
local GAP = 12
local PAD = 14
local Z = 60

-- Each track's colours (top, bottom of its button).
local LOOK: { [string]: { string } } = {
	raceway = { "#ff6a8a", "#c2183f" },
	hub = { "#5ec8ff", "#1f6fd6" },
}

local open: Instance? = nil

local function info(): any
	local raw = workspace:GetAttribute("HubEvent")
	if type(raw) ~= "string" then
		return nil
	end
	local ok, v = pcall(function()
		return HttpService:JSONDecode(raw)
	end)
	return if ok then v else nil
end

-- What a track's grid is doing, in a few words.
function GpPick.status(i: any, key: string, t: number): string
	local heat = Ev.heatOf(i, key)
	if type(heat) ~= "table" then
		return "OPEN"
	end
	local goAt = heat.goAt
	if type(goAt) == "number" then
		if goAt > t then
			return `GO IN {math.ceil(goAt - t)}`
		end
		return "RACE ON"
	end
	local n = if type(heat.n) == "number" then heat.n else 0
	return if n > 0 then `{n} WAITING` else "OPEN"
end

function GpPick.close()
	if open then
		open:Destroy()
		open = nil
	end
end

-- Opens the card over `parent` (the HUD's Root). onPick(key) runs after a track is picked.
function GpPick.open(parent: Instance, onPick: ((string) -> ())?)
	GpPick.close()
	local h = 53 + PAD + #Ev.VENUES * ROW + (#Ev.VENUES - 1) * GAP + PAD
	local modal = Ui.new("TextButton", { Name = "GpPick", Text = "", AutoButtonColor = false, Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromHex("#080c1e"), BackgroundTransparency = 0.28, BorderSizePixel = 0, ZIndex = Z, Parent = parent })
	modal.Activated:Connect(GpPick.close)
	open = modal
	require(script.Parent.Popups.Behind).cover(parent, modal)
	local drop = Ui.new("Frame", { Name = "Drop", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 3), Size = UDim2.new(1, -24, 0, h), BackgroundColor3 = Ui.LINE, ZIndex = Z, Parent = modal }, {
		Ui.new("UISizeConstraint", { MaxSize = Vector2.new(W, h) }),
		Ui.corner(18),
	})
	local card = Ui.new("TextButton", { Name = "Card", Text = "", AutoButtonColor = false, Position = UDim2.fromOffset(0, -6), Size = UDim2.fromScale(1, 1), BackgroundColor3 = Ui.SHEET, ClipsDescendants = true, ZIndex = Z, Parent = drop }, {
		Ui.corner(18),
		Ui.stroke(3, Ui.LINE),
	})
	card:SetAttribute("SinkTaps", true)
	-- The strip: the flag in a navy disc and the title.
	local head = Ui.new("Frame", { Size = UDim2.new(1, 0, 0, 50), BackgroundColor3 = Ui.WHITE, BorderSizePixel = 0, ZIndex = Z, Parent = card }, {
		Ui.gradient("#ff5c76", "#c81e3c"),
	})
	Ui.roundTop(head, 18, "#ff5c76", "#c81e3c")
	Ui.new("Frame", { Position = UDim2.new(0, 0, 1, 0), Size = UDim2.new(1, 0, 0, 3), BackgroundColor3 = Ui.LINE, BorderSizePixel = 0, ZIndex = Z, Parent = head })
	local disc = Ui.new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 14, 0.5, 0), Size = UDim2.fromOffset(34, 34), BackgroundColor3 = Ui.LINE, ZIndex = Z, Parent = head }, { Ui.round() })
	Ui.text({ Text = "🏁", TextSize = 20, Size = UDim2.fromScale(1, 1), ZIndex = Z, Parent = disc })
	Ui.text({ Name = "Title", Text = "PICK A TRACK", TextSize = 24, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(56, 0), Size = UDim2.new(1, -110, 1, 0), Stroke = 1.5, Shadow = 3, ZIndex = Z, Parent = head })
	Ui.closeButton({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(32, 32), ZIndex = Z + 2, Parent = head }, GpPick.close)

	local now = workspace:GetServerTimeNow()
	local i = info()
	local pills: { [string]: Instance } = {}
	for k, v in Ev.VENUES do
		local look = LOOK[v.key] or LOOK.raceway
		local y = 53 + PAD + (k - 1) * (ROW + GAP)
		local shadow, face = Ui.shadowed({
			Name = `Track_{v.key}`,
			Position = UDim2.fromOffset(PAD, y),
			Size = UDim2.new(1, -PAD * 2, 0, ROW - 4),
			ZIndex = Z + 1,
			Parent = card,
		}, { radius = 16, stroke = 2.5, drop = 4, dark = 0.3, color = Ui.WHITE })
		Ui.gradient(look[1], look[2]).Parent = face
		Ui.text({ Name = "Name", Text = string.upper(v.name), TextSize = 26, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(16, 8), Size = UDim2.new(1, -32, 0, 34), Stroke = 2, Shadow = 2, ZIndex = Z + 2, Parent = face })
		Ui.text({ Name = "Where", Text = v.where, TextSize = 17, Body = true, Weight = "heavy", TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(16, 48), Size = UDim2.new(1, -150, 0, 24), Stroke = 1.5, ZIndex = Z + 2, Parent = face })
		-- The grid's state in a dark pill, bottom right under the name (never beside it).
		local pill = Ui.new("Frame", { Name = "Status", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -12, 1, -9), Size = UDim2.fromOffset(116, 30), BackgroundColor3 = Ui.LINE, BackgroundTransparency = 0.25, ZIndex = Z + 2, Parent = face }, { Ui.corner(14) })
		pills[v.key] = Ui.text({ Name = "Text", Text = GpPick.status(i, v.key, now), TextSize = 17, TextScaled = true, Position = UDim2.fromOffset(8, 4), Size = UDim2.new(1, -16, 1, -8), Stroke = 1.5, ZIndex = Z + 3, Parent = pill })
		local tap = Ui.new("TextButton", { Name = "Tap", Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = Z + 4, Parent = face })
		tap.Activated:Connect(function()
			local remotes = ReplicatedStorage:FindFirstChild("Cartopia")
			local r = remotes and remotes:FindFirstChild("HubEvent") :: RemoteEvent?
			if r then
				r:FireServer("go", v.key)
			end
			GpPick.close()
			if onPick then
				onPick(v.key)
			end
		end)
		local _ = shadow
	end
	-- The pills keep up while the card's open (the countdown ticks down, a grid fills).
	task.spawn(function()
		while open == modal and modal.Parent do
			task.wait(0.25)
			if open ~= modal then
				break
			end
			local t, cur = workspace:GetServerTimeNow(), info()
			for key, label in pills do
				Ui.setText(label, GpPick.status(cur, key, t))
			end
		end
	end)
	Motion.pop(drop)
	return modal
end

return GpPick
