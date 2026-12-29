--!strict
-- The canyon rally's pace notes (shared/DesertRally.calls): before each bend and jump a big arrow
-- pops up over the track where it starts, one at a time, so a driver who has never seen the stage
-- knows what's coming: more chevrons and a hotter colour for a tighter bend (three red ones for a
-- hairpin), two white ones pointing up for a jump, the call in a word or two under them. It stands
-- in the world, not on the screen, so it never covers a menu or the HUD's own cards.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Rally = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("DesertRally")) :: any
local Ui = require(script.Parent.Ui) :: any

local PaceNotes = {}

local AHEAD = 230 -- a call comes up this far before its bend (2 to 3 seconds)
local PAST = 6
local UP = 13 -- its middle over the track
local INK = Color3.fromHex("#14202c")

-- One chevron pointing along `turn` degrees (0 right, 180 left, -90 up): two rounded bars meeting
-- at its tip, on a dark edge.
local function chevron(parent: Instance, x: number, y: number, size: number, turn: number, color: Color3)
	local box = Ui.new("Frame", { Name = "Chevron", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, y), Size = UDim2.fromScale(1, size), Rotation = turn, Parent = parent }, { Ui.new("UIAspectRatioConstraint", { AspectRatio = 1 }) })
	for layer = 1, 2 do
		for _, e in { -1, 1 } do
			Ui.new("Frame", {
				Name = if layer == 1 then "Edge" else "Bar",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5 + e * 0.184),
				Size = if layer == 1 then UDim2.fromScale(0.86, 0.36) else UDim2.fromScale(0.74, 0.22),
				Rotation = -e * 45,
				BackgroundColor3 = if layer == 1 then INK else color,
				BorderSizePixel = 0,
				ZIndex = layer,
				Parent = box,
			}, { Ui.new("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
		end
	end
end

-- A call's face: its chevrons in a row, its words under them.
function PaceNotes.draw(parent: Instance, call: any)
	local jump = call.way == 0
	local color = if jump then Color3.new(1, 1, 1) else Color3.fromHex(Rally.GRADE_COLOR[call.grade])
	local n = if jump then 2 elseif call.grade == 1 then 3 elseif call.grade == 2 then 2 else 1
	for k = 1, n do
		if jump then
			chevron(parent, 0.5, 0.0 + k * 0.23, 0.46, -90, color)
		else
			chevron(parent, 0.5 + (k - (n + 1) / 2) * 0.24, 0.34, 0.62, if call.way > 0 then 0 else 180, color)
		end
	end
	Ui.text({ Name = "Call", Text = call.word, TextScaled = true, TextColor3 = color, Stroke = 3, StrokeColor = INK, Position = UDim2.fromScale(0, 0.7), Size = UDim2.fromScale(1, 0.28), Parent = parent })
end

-- For one run: step(position) every frame, stop() at its end.
-- ahead: how far before its bend a call comes up (a faster road: further).
function PaceNotes.new(calls: { any }, path: { { number } }, ahead: number?)
	local self = {}
	local anchor = Instance.new("Part")
	anchor.Name = "PaceNote"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.one
	anchor.Parent = workspace
	local gui = Instance.new("BillboardGui")
	gui.Name = "PaceNote"
	-- (Studs and pixels: big over the road close by, still readable on a phone from far off.)
	gui.Size = UDim2.new(7, 84, 4.4, 53)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	local before = ahead or AHEAD
	gui.MaxDistance = before * 1.6
	gui.ResetOnSpawn = false
	gui.Adornee = anchor
	gui.Enabled = false
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local at = 1 -- the path point the car is nearest, followed along
	local shown: any = nil

	local function show(call: any)
		shown = call
		gui:ClearAllChildren()
		gui.Enabled = call ~= nil
		if not call then
			return
		end
		anchor.Position = Vector3.new(call.x, call.y + UP, call.z)
		local face = Ui.new("Frame", { Name = "Face", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), Parent = gui })
		local scale = Ui.new("UIScale", { Scale = 0.4, Parent = face })
		PaceNotes.draw(face, call)
		TweenService:Create(scale, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end

	-- (known: how far along the car is, when whoever calls this follows it already.)
	function self.step(p: Vector3, known: number?)
		-- The nearest point a little either way of the last one (the track doubles back on itself).
		local s = known
		if not s then
			local best, to = math.huge, at
			for i = math.max(1, at - 4), math.min(#path, at + 14) do
				local d = (path[i][1] - p.X) ^ 2 + (path[i][3] - p.Z) ^ 2
				if d < best then
					best, to = d, i
				end
			end
			at = to
			s = path[at][6]
		end
		local nextCall = nil
		for _, c in calls do
			if c.s > (s :: number) - PAST then
				nextCall = if c.s < (s :: number) + before then c else nil
				break
			end
		end
		if nextCall ~= shown then
			show(nextCall)
		end
	end

	function self.stop()
		gui:Destroy()
		anchor:Destroy()
	end

	return self
end

return PaceNotes
