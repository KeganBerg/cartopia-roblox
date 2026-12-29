--!strict
-- Gem Rush on this player's client (shared/GemRush has the rules, server/GemRush counts it again): the
-- board at the quarry with the week's gallery and its top riders, the loose gems along the rails, the
-- score and the streak while riding, and what it all came to. client/Mine runs the ride itself and calls
-- in here on the way.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rush = require(Shared:WaitForChild("GemRush")) :: any
local Mine = require(Shared:WaitForChild("Mine")) :: any
local Kit = require(Shared:WaitForChild("MineKit")) :: any
local Gate = require(Shared:WaitForChild("MineGate")) :: any
local HeadTitles = require(Shared:WaitForChild("HeadTitles")) :: any
local Motion = require(script.Parent.Motion) :: any
local SandKit = require(script.Parent.SandKit) :: any
local Sfx = require(script.Parent.Sounds.Sfx) :: any
local Ui = require(script.Parent.Ui) :: any

local Client = {}
Client.TITLE = Rush.TITLE

local player = Players.LocalPlayer
local api: any = nil -- client/Mine
local Cart: any, Cards: any = nil, nil
function Client.wire(mine: any)
	api = mine
	Cart = require(script.Parent.MineCart)
	Cards = require(script.Parent:WaitForChild("Popups"):WaitForChild("MineCards"))
end

function Client.week(): number
	return Rush.week(workspace:GetServerTimeNow())
end
-- This player's own: this week's medal, their best ever.
function Client.kept(): any
	return Rush.decode(player:GetAttribute(Rush.ATTR), Client.week())
end
function Client.best(): number
	local b = player:GetAttribute("RushBest")
	return if type(b) == "number" then b else 0
end

-- ---- The gems -------------------------------------------------------------------------------------------------

-- What each gallery's lie in: the colour on the rails, the one in the air.
local HUES = { violet = { "pink", "amber" }, mill = { "blue", "amber" }, sump = { "amber", "pink" }, black = { "green", "amber" } }
-- One loose gem about (0, 0, 0): a cut stone turned on its corner, lit from inside.
function Client.pieces(kind: string, gallery: string): { any }
	local out = {}
	local h = Kit.HUES[HUES[gallery][if kind == "low" then 1 else 2]]
	local k = if kind == "big" then 1.75 elseif kind == "high" then 1.15 else 1
	Kit.box(out, "LooseGem", "Block", 0, 0, 0, 1.15 * k, 1.15 * k, 1.15 * k, h.c, "Glass", { lod = "both", t = 0.12, rz = 0.785, rx = 0.615 })
	Kit.box(out, "LooseGem", "Block", 0, 0, 0, 1.05 * k, 1.05 * k, 1.05 * k, h.edge, "Glass", { lod = "both", t = 0.25, rz = 0.785, rx = 0.615, ry = 1.047 })
	Kit.box(out, "GemHeart", "Block", 0, 0, 0, 0.6 * k, 0.6 * k, 0.6 * k, h.glow, "Neon", { lod = "both", rz = 0.785, rx = 0.615, light = if kind == "big" then { range = 16, brightness = 1.4, colour = h.glow } else nil })
	return out
end

type Loose = { list: { any }, at: CFrame, k: string, t: number? }
type State = {
	l: any, run: any, gems: { [string]: { [number]: Loose } }, last: { edge: string, s: number }?,
	marks: { string }, closing: boolean, at: number, watch: boolean, said: number, spin: number, hinted: boolean,
}
local on: State? = nil

function Client.active(): boolean
	return on ~= nil
end
function Client.gallery(): string?
	return if on then on.l.gallery else nil
end
function Client.stop()
	on = nil
end

-- Off on a run of `week`'s layout. watch: in somebody's back seat, only looking on.
function Client.begin(week: number, watch: boolean)
	local l = Rush.layout(week)
	on = { l = l, run = Rush.run(l), gems = {}, last = nil, marks = {}, closing = false, at = os.clock(), watch = watch, said = 1, spin = 0, hinted = false }
end
-- The gallery's up: its gems laid out, and the ride told where to hop.
function Client.lay(ride: any, place: (any, number, number) -> CFrame)
	local o = on
	if not o then
		return
	end
	ride.glints = {}
	for name, gems in o.l.gems do
		local e = o.l.g.edges[name]
		o.gems[name] = {}
		ride.glints[name] = {}
		for i, gem in gems do
			local up = if gem.k == "low" then Rush.LOW else Rush.HIGH
			-- (The three of a hop lie along its curve.)
			if gem.k == "high" and (gems[i + 1] == nil or gems[i + 1].k == "low" or gems[i + 1].s - gem.s > 9 or gems[i - 1] == nil or gems[i - 1].k == "low" or gem.s - gems[i - 1].s > 9) then
				up -= 0.9
			end
			local at = place(e, gem.s, up + 0.97)
			o.gems[name][i] = { list = api.add(Client.pieces(gem.k, o.l.gallery), at), at = at, k = gem.k, t = nil }
			if gem.k ~= "low" and (gems[i - 1] == nil or gems[i - 1].k == "low" or gem.s - gems[i - 1].s > 9) then
				table.insert(ride.glints[name], gem.s - 4)
			end
		end
	end
end

local function away(g: Loose)
	for _, b in g.list do
		b.part:Destroy()
	end
	g.list = {}
end
-- Got: it jumps into the cart.
local function grab(g: Loose, worth: number, times: number)
	pcall(Sfx.play, "mine-gems", { speed = 0.92 + 0.07 * times, volume = if g.k == "big" then 0.34 else 0.15, length = if g.k == "big" then nil else 0.4 })
	if g.k == "big" then
		Cart.say(`+{worth}`, "#ffe05a", 1)
	end
	if Motion.reduced() then
		away(g)
	else
		g.t = 0
	end
end

local function tell(o: State, edge: string, how: string)
	if not o.watch then
		api.ask("gems", `{edge}|{table.concat(o.marks)}|{how}`)
	end
	o.marks = {}
end

-- Every frame, after the ride's moved.
function Client.step(ride: any)
	local o = on
	if not o or o.closing then
		return
	end
	local run = o.run
	local last = o.last
	if last and (last.edge ~= ride.edge or last.s ~= ride.s or ride.mode ~= "ride") then
		local steps = Rush.times(run.streak)
		local missed = false
		for _, q in Rush.pass(run, ride, last.edge, last.s) do
			if q.edge == last.edge then
				table.insert(o.marks, if q.got then "1" else "0")
			end
			local g = o.gems[q.edge][q.i]
			if q.got then
				grab(g, q.worth, Rush.times(run.streak))
			else
				missed = true
			end
		end
		local now = Rush.times(run.streak)
		if now > steps then
			Cart.say(`x{now}!`, "#ffe05a", 1.1)
			SandKit.sfx("sparkle")
		elseif missed and now < steps then
			Cart.say(`Missed! Back to x{now}`, "#ffb08a", 1.2)
		end
		if ride.mode == "stop" then
			local e = o.l.g.edges[last.edge]
			local ended = last.edge == ride.edge and ride.s >= e.len
			if ended and e.stop == "done" then
				tell(o, last.edge, "f")
				o.closing = true
			elseif ended and e.stop == "dead" then
				tell(o, last.edge, "d")
			else
				Rush.crash(run)
				tell(o, last.edge, "x")
			end
			o.last = nil
			return
		elseif ride.edge ~= last.edge then
			tell(o, last.edge, "o")
		end
	end
	if ride.mode == "ride" then
		if not last or last.edge ~= ride.edge then
			-- (The way not taken: its gems go dark.)
			local other = Rush.onto(run, ride.edge)
			if other then
				for _, g in o.gems[other] do
					away(g)
				end
			end
		end
		o.last = { edge = ride.edge, s = ride.s }
	else
		o.last = nil
	end
	if not o.hinted and ride.t > 1.6 then
		o.hinted = true
		Cart.say("Grab them in a row!", "#ffe05a", 2.2)
	end
end

-- The gems turn, the near ones; those got fly into the cart.
function Client.shine(dt: number)
	local o = on
	local at = Cart and Cart.at()
	if not o or not at then
		return
	end
	o.spin += dt
	local still = Motion.reduced()
	for _, list in o.gems do
		for i, g in list do
			if #g.list == 0 then
				continue
			end
			if g.t then
				g.t += dt / 0.22
				if g.t >= 1 then
					away(g)
				else
					local p = g.at.Position:Lerp((at * CFrame.new(0, 3.2, -1)).Position, g.t)
					SandKit.shift(g.list, CFrame.new(p) * CFrame.Angles(0, o.spin * 9, 0))
				end
			elseif not still and (g.at.Position - at.Position).Magnitude < 130 then
				SandKit.shift(g.list, g.at * CFrame.new(0, math.sin(o.spin * 2.4 + i) * 0.18, 0) * CFrame.Angles(0, o.spin * 1.7 + i * 0.6, 0))
			end
		end
	end
end

-- What the plate at the top says.
function Client.pill(): any
	local o = on
	if not o then
		return nil
	elseif o.watch then
		return { name = Rush.NAME }
	end
	local streak = o.run.streak
	local times = Rush.times(streak)
	return { name = `x{times}`, bar = if times >= Rush.TIMES then 1 else streak % Rush.STEP / Rush.STEP, right = Ui.commas(o.run.score) }
end

-- ---- Its end -------------------------------------------------------------------------------------------------------

export type Result = { score: number, medal: number, coins: number, gems: number, first: boolean, best: number, beat: boolean, place: number }
function Client.read(text: string): Result?
	local n = {}
	for q in string.gmatch(string.match(text, "^end|(.+)$") or "", "[^|]+") do
		table.insert(n, tonumber(q) or 0)
	end
	if #n < 8 then
		return nil
	end
	return { score = n[1], medal = n[2], coins = n[3], gems = n[4], first = n[5] == 1, best = n[6], beat = n[7] == 1, place = n[8] }
end

-- ---- The board at the quarry ------------------------------------------------------------------------------------------

local PPS = 50
local GOLD = Color3.fromHex("#ffd35c")
local ROWS = 5
-- w, h: the sheet's, in studs. rows: { name, score }, best first.
function Client.board(face: Instance, week: number, left: number, kept: any, best: number, rows: { any })
	face:ClearAllChildren()
	local l = Rush.layout(week)
	local R = Mine.ROOMS[l.gallery]
	local W, H = Gate.SHEET.w * PPS, Gate.SHEET.h * PPS
	local half = W / 2
	local function words(name: string, text: string, x: number, y: number, w: number, h: number, size: number, c: Color3?, side: Enum.TextXAlignment?): TextLabel
		return Ui.text({ Name = name, Text = text, TextSize = Ui.fitSize(text, size, w), TextColor3 = c or Ui.WHITE, TextXAlignment = side or Enum.TextXAlignment.Center, Stroke = 2.5, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), Parent = face })
	end
	words("Now", "THIS WEEK", 12, 6, half - 24, 30, 26, GOLD)
	words("Gallery", R.name, 12, 36, half - 24, 46, 42, Color3.fromHex(R.colour))
	local medal = (require(script.Parent.Popups.IslandRace) :: any).medal
	for i = 3, 1, -1 do
		local y = 92 + (3 - i) * 62
		local row = Ui.new("Frame", { Name = Rush.MEDALS[i], Position = UDim2.fromOffset(18, y), Size = UDim2.fromOffset(half - 36, 56), BackgroundColor3 = Color3.fromHex("#5a3f2c"), Parent = face }, { Ui.corner(12) })
		medal(row, string.lower(Rush.MEDALS[i]), 38, UDim2.new(0, 34, 0.5, 2))
		Ui.text({ Name = "Goal", Text = Ui.commas(l.goals[i]), TextSize = 30, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromHex(Rush.HUES[i]), Stroke = 2.5, Position = UDim2.fromOffset(68, 0), Size = UDim2.new(0, 96, 1, 0), Parent = row })
		if kept.medal < i then
			(require(script.Parent.RewardPic) :: any).draw("coin", "💰", row, 30, UDim2.new(1, -12 - Ui.textWidth(Ui.commas(Rush.PAY[i].coins), 24) - 22, 0.5, 0), 5)
		end
		Ui.text({ Name = "Won", Text = if kept.medal >= i then "WON" else Ui.commas(Rush.PAY[i].coins), TextSize = 24, TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = if kept.medal >= i then Color3.fromHex("#7dea8f") else Ui.WHITE, Stroke = 2.5, Position = UDim2.new(1, -130, 0, 0), Size = UDim2.new(0, 118, 1, 0), Parent = row })
	end
	Ui.new("Frame", { Name = "Rule", Position = UDim2.fromOffset(half - 1, 14), Size = UDim2.fromOffset(3, H - 76), BackgroundColor3 = Color3.fromHex("#8a6a48"), Parent = face }, { Ui.round() })
	words("Top", "TOP RIDERS", half + 12, 6, half - 24, 40, 34, GOLD)
	for i = 1, ROWS do
		local r = rows[i]
		local row = Ui.new("Frame", { Name = `Row{i}`, Position = UDim2.fromOffset(half + 16, 52 + (i - 1) * 45), Size = UDim2.fromOffset(half - 34, 40), BackgroundColor3 = Color3.fromHex(if i % 2 == 1 then "#5a3f2c" else "#4b3323"), Parent = face }, { Ui.corner(10) })
		Ui.text({ Name = "Place", Text = if i == 1 then "👑" else `{i}`, TextSize = 26, TextColor3 = GOLD, Stroke = 2, Size = UDim2.new(0, 44, 1, 0), Parent = row })
		local who = if r then tostring(r.name) elseif i == 1 then "Be the first!" else ""
		Ui.text({ Name = "Who", Text = who, TextSize = Ui.fitSize(who, 25, half - 34 - 146, 11), TextTruncate = Enum.TextTruncate.AtEnd, TextXAlignment = Enum.TextXAlignment.Left, Stroke = 2, Position = UDim2.fromOffset(48, 0), Size = UDim2.new(1, -142, 1, 0), Parent = row })
		if r then
			Ui.text({ Name = "Score", Text = Ui.commas(r.score), TextSize = 25, TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Right, Stroke = 2, Position = UDim2.new(1, -94, 0, 0), Size = UDim2.new(0, 84, 1, 0), Parent = row })
		end
	end
	local foot = Ui.new("Frame", { Name = "Foot", Position = UDim2.new(0, 14, 1, -58), Size = UDim2.new(1, -28, 0, 48), BackgroundColor3 = Color3.fromHex("#4a2350"), Parent = face }, { Ui.corner(12) })
	local days = math.ceil(left / 86400)
	Ui.text({ Name = "Left", Text = if days <= 1 then "New gems tomorrow" else `New gems in {days} days`, TextSize = 27, TextXAlignment = Enum.TextXAlignment.Left, Stroke = 2.5, Position = UDim2.fromOffset(16, 0), Size = UDim2.new(0.5, -16, 1, 0), Parent = foot })
	Ui.text({ Name = "Best", Text = if best > 0 then `Your best {Ui.commas(best)}` else "No ride yet", TextSize = 27, TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Right, Stroke = 2.5, Position = UDim2.fromScale(0.5, 0), Size = UDim2.new(0.5, -16, 1, 0), Parent = foot })
end

local function rowsNow(): { any }
	local value = ReplicatedStorage:FindFirstChild("GemRushBoard") :: StringValue?
	local ok, rows = pcall(function()
		return HttpService:JSONDecode((value :: StringValue).Value)
	end)
	return if ok and type(rows) == "table" then rows else {}
end

-- Where it stands, and where you're put down in front of it.
function Client.frame(camp: CFrame): CFrame
	return camp * CFrame.new(Gate.RUSH.u, 0, Gate.RUSH.v) * CFrame.Angles(0, Gate.RUSH.yaw, 0)
end
function Client.stand(): any
	local s, c = math.sin(Gate.RUSH.yaw), math.cos(Gate.RUSH.yaw)
	local x, y, z = Mine.camp(Gate.RUSH.u + s * 12, 0.4, Gate.RUSH.v + c * 12)
	local bx, _, bz = Mine.camp(Gate.RUSH.u, 0, Gate.RUSH.v)
	return { x = x, y = y, z = z, yaw = math.atan2(-(bx - x), -(bz - z)) }
end

-- Drawn with the camp (client/Mine's), once they've been out: the writing, and its two prompts.
function Client.camp(model: Model, camp: CFrame)
	local at = Client.frame(camp)
	local S = Gate.SHEET
	local part = Instance.new("Part")
	part.Name = "RushSheet"
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	part.Transparency = 1
	part.Size = Vector3.new(S.w, S.h, 0.05)
	part.CFrame = at * CFrame.new(0, S.y, S.v) * CFrame.Angles(0, math.pi, 0)
	part.Parent = model
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = PPS
	gui.LightInfluence = 0
	gui.MaxDistance = 220
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = part
	local face = Ui.new("Frame", { Name = "Face", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = gui })
	local function spot(name: string, u: number, y: number, v: number, action: string, object: string, reach: number): ProximityPrompt
		local p = (at * CFrame.new(u, y, v)).Position
		return SandKit.prompt(SandKit.anchor(model, name, p.X, p.Y, p.Z), action, object, reach)
	end
	spot("RushSpot", 0, 4, 2.5, "Look", Rush.NAME, 13).Triggered:Connect(function()
		if SandKit.afoot() then
			Client.open()
		end
	end)
	local C = Gate.RUSH_SEAT
	local seat = spot("RushSeat", C.u, 4, C.v, "Ride along", "Back Seat", 9)
	seat.Triggered:Connect(function()
		api.ask("seat", if player:GetAttribute("MineSeat") == true then "" else "2")
	end)
	task.spawn(function()
		local was = ""
		local bare: Instance? = nil
		-- (Their own titles would hang in front of the writing while they stand and read it.)
		local function titles(head: Instance?, far: number)
			for _, g in if head then head:GetChildren() else {} do
				if g:IsA("BillboardGui") and (table.find(HeadTitles.ORDER, g.Name) or g.Name == HeadTitles.TOP) then
					g.MaxDistance = far
				end
			end
		end
		while part.Parent do
			local head = player.Character and player.Character:FindFirstChild("Head") :: BasePart?
			local reading = head ~= nil and (head.Position - part.Position).Magnitude < 24
			if bare and (not reading or bare ~= head) then
				titles(bare, HeadTitles.MAX_DISTANCE)
				bare = nil
			end
			if reading then
				bare = head
				titles(head, 0.1)
			end
			local now = workspace:GetServerTimeNow()
			local value = ReplicatedStorage:FindFirstChild("GemRushBoard") :: StringValue?
			local key = `{Rush.week(now)}|{math.ceil(Rush.left(now) / 86400)}|{player:GetAttribute(Rush.ATTR)}|{Client.best()}|{if value then value.Value else ""}`
			if key ~= was then
				was = key
				Client.board(face, Rush.week(now), Rush.left(now), Client.kept(), Client.best(), rowsNow())
			end
			-- (A back seat, when there's anyone to drive.)
			local company = false
			for _, q in Players:GetPlayers() do
				local r = q ~= player and q.Character and q.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				company = company or (r ~= nil and r ~= false and ((r :: BasePart).Position - at.Position).Magnitude < 40)
			end
			seat.Enabled = company
			seat.ActionText = if player:GetAttribute("MineSeat") == true then "Get out" else "Ride along"
			task.wait(1)
		end
		titles(bare, HeadTitles.MAX_DISTANCE)
	end)
end
-- The board's card: what there is to win, and the way in.
function Client.open()
	Cards.rush(Client.week(), Client.kept(), Client.best(), function()
		api.ask("rush")
	end)
end

return Client
