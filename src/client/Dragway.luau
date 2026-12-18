--!strict
-- The Cartopia Dragway on this player's screen (shared/Dragway, server/DragLanes): a banner at the
-- top saying what to do there, and the races the strip starts.
--   - On foot by the start line: get in your car and stop in a lane's box.
--   - Driving up the staging lanes: stop in the yellow box; alone it's this week's Time Trial, with
--     a car in the other lane it's a live race (both cost the usual fuel).
--   - Stopped in a box: the count to the solo run, or the live race starting (client/LiveDuels
--     runs that one when the server's "go" comes), and "drive out and back in" after a race.
-- The races themselves are the race screen's (client/DragStrip), drawn on the strip itself.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Dragway = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Dragway")) :: any
local Game = ReplicatedStorage.Shared:WaitForChild("Game")
local data = require(Game:WaitForChild("data")) :: any
local Ui = require(script.Parent.Ui)
local Motion = require(script.Parent.Motion)
local Remote = require(script.Parent.Remote)
local DragStrip = require(script.Parent.DragStrip)
local RacewayHud = require(script.Parent.RacewayHud) :: any
local LiveDuels = require(script.Parent.LiveDuels) :: any

local DragwayHud = {}

local player = Players.LocalPlayer

local banner: Frame? = nil
local line: TextLabel? = nil
local sub: TextLabel? = nil
local shownKey = ""

-- What the server last said about this player's box: { op, lane, left }, nil once out of it.
local seat: any = nil
local racing = false

local function root(): Instance?
	local pg = player:FindFirstChild("PlayerGui")
	local hud = pg and pg:FindFirstChild("Cartopia")
	return hud and hud:FindFirstChild("Root")
end

local function busy(): boolean
	local gui = player:FindFirstChildOfClass("PlayerGui")
	return racing or LiveDuels.racing or (gui ~= nil and gui:FindFirstChild("Race") ~= nil)
end

-- The banner (as the Grand Prix's, client/HubEvents), in the top-centre stack (RacewayHud.layout).
local function setBanner(text: string?, subText: string?)
	if not text then
		if banner then
			banner:Destroy()
			banner, line, sub, shownKey = nil, nil, nil, ""
			RacewayHud.layout()
		end
		return
	end
	local key = `{text}|{subText or ""}`
	if key == shownKey then
		return
	end
	shownKey = key
	if not banner then
		local r = root()
		if not r then
			return
		end
		local shadow, face = Ui.shadowed({
			Name = "DragwayHint",
			ZIndex = 38,
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 192),
			Size = UDim2.new(0.9, 0, 0, 84),
			Parent = r,
		}, { radius = 18, stroke = 2.5, drop = 4, dark = 0.3, color = Ui.WHITE })
		local cap = Instance.new("UISizeConstraint")
		cap.MaxSize = Vector2.new(680, 84)
		cap.Parent = shadow
		Ui.gradient("#ffb43c", "#e8590c").Parent = face
		line = Ui.text({ Text = "", TextSize = 24, TextScaled = true, Position = UDim2.fromOffset(14, 10), Size = UDim2.new(1, -28, 0, 34), Stroke = 2, Shadow = 2, ZIndex = 39, Parent = face })
		sub = Ui.text({ Text = "", TextSize = 17, TextScaled = true, Body = true, Weight = "heavy", Position = UDim2.fromOffset(14, 46), Size = UDim2.new(1, -28, 0, 26), Stroke = 1.5, ZIndex = 39, Parent = face })
		-- Scaled down to fit a phone, never past their sizes on a big screen.
		for _, pair in { { line, 24 }, { sub, 17 } } do
			local l = pair[1] :: TextLabel
			for _, t in { l, l:FindFirstChild("Face") } do
				if t then
					Ui.new("UITextSizeConstraint", { MaxTextSize = pair[2], MinTextSize = 10, Parent = t })
				end
			end
		end
		banner = shadow
		RacewayHud.layout()
		Motion.pop(shadow)
	end
	if line then
		Ui.setText(line, text)
	end
	if sub then
		Ui.setText(sub, subText or "")
	end
end

-- What the banner says for where the player is, or nil for no banner.
function DragwayHud.hint(x: number, z: number, driving: boolean, at: any?): (string?, string?)
	local u, s = Dragway.toLocal(x, z)
	local fuel = `⛽{data.RACE_FUEL}`
	if at then
		if at.op == "wait" then
			return `Time Trial in {at.left}...`, "A car pulling up in the other lane makes it a live race"
		elseif at.op == "duel" then
			return "Live race starting!", "Your car against the one beside you"
		elseif at.op == "solo" then
			return "Time Trial starting!", "Beat this week's best times"
		elseif at.op == "used" then
			return "Drive out and back in to race again", "Then stop in the yellow box"
		end
	end
	-- By the start line: the staging lanes, the box and the first stretch of the strip.
	local near = math.abs(u) < Dragway.WALL + 30 and s > Dragway.STAGE.s0 - 20 and s < 60
	if not near then
		return nil
	end
	if not driving then
		return "🏁 Cartopia Dragway", "Get in your car, drive into a lane and stop in the yellow box"
	end
	if math.abs(u) < Dragway.HALF + 4 and s < Dragway.BOX.s1 then
		return `Stop in the yellow box to race   {fuel}`, "Alone: this week's Time Trial   With a car beside you: a live race"
	end
	return nil
end

-- The server said to run this week's Time Trial on the strip, in `lane`.
local function solo(ctx: any, lane: number)
	if busy() then
		return
	end
	local s = require(Game.store).useGame.getState() :: any
	local car = require(ReplicatedStorage.Shared.Licence).raceCarOf(data, require(Game.raceCar), s.cars or {}, s.raceCar, s.level)
	if not car then
		ctx.toast("You need a car to race")
		return
	end
	racing = true
	local ok, started = Remote.race("start", { mode = "trial", which = { dragway = lane } })
	if not ok then
		racing = false
		-- (No fuel opens the fuel popup from the server.)
		if started ~= "need fuel" then
			ctx.toast("The strip couldn't start that run. Drive out and try again.")
		end
		return
	end
	ctx.close()
	local Trial = require(script.Parent.RacePages.Trial) :: any
	local ex = Trial.extras(ctx, nil, started, function()
		return function() end
	end)
	-- Back to driving at the end of the strip: the turn-off onto the return road is just there.
	ex.buttons = function(): { DragStrip.Button }?
		return { { text = "Done" } }
	end
	ex.title = "⏱️ Time Trial   Cartopia Dragway"
	DragStrip.run(ctx, started, started.car or car, function()
		racing = false
	end, ex)
end

-- (tools/emulate/dragway.luau: the banner for a spot, without the loop.)
function DragwayHud._preview(x: number, z: number, driving: boolean, at: any?)
	setBanner(DragwayHud.hint(x, z, driving, at))
end

function DragwayHud.start(ctx: any)
	local remote = ReplicatedStorage:WaitForChild("Cartopia"):WaitForChild("Dragway", 30) :: RemoteEvent?
	if not remote then
		return
	end
	remote.OnClientEvent:Connect(function(e: any)
		if type(e) ~= "table" then
			return
		end
		if e.op == "clear" then
			seat = nil
		else
			seat = e
		end
		if e.op == "solo" and type(e.lane) == "number" then
			task.spawn(solo, ctx, e.lane)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(0.25)
			local ok, err = pcall(function()
				local character = player.Character
				local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if not hrp or busy() then
					setBanner(nil)
					return
				end
				local p = hrp.Position
				local driving = player:GetAttribute("Driving") == true
				-- (Out of the box, whatever the server last said is over.)
				local at = if seat and driving and Dragway.boxAt(p.X, p.Z) then seat else nil
				setBanner(DragwayHud.hint(p.X, p.Z, driving, at))
			end)
			if not ok then
				warn("Dragway:", err)
			end
		end
	end)
end

return DragwayHud
