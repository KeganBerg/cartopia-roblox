--!strict
-- Votes for Sparkplug Customs builds on the server (rules in shared/BuildVotes; Kegan approved the
-- plan 2026-12-25): the Car Meet's ❤ (server/HubEvents, counted when the meet ends) and Car of
-- the Night's 🔥 (server/CarOfTheNight, as each is given) for a custom build go to that build.
--
--   Build Wall          this server's three most voted builds this week, drawn on the turntables
--                       in front of the parts counter, each with a card (name, number, builder,
--                       votes). An empty turntable says how to get a car onto it.
--   Build of the Week   last week's most voted build across every server ("BuildVotes_v1", one
--                       record a week, at least MIN votes), on the podium out front all week.
--
-- BuildVotes.add(model, n, owner, by) from the events; BuildVotes.start() once the world is built.

-- (In Roblox the shared modules; in the tests, beside this file: tests/workshop.)
local env = (getfenv(1) :: any)
local Shared: any = if env.game then env.game:GetService("ReplicatedStorage"):WaitForChild("Shared") else nil
local function shared(name: string): any
	return if Shared then require(Shared:WaitForChild(name)) else (require :: any)(`../shared/{name}`)
end
local BV = shared("BuildVotes")
local W = shared("Workshop")
local CustomCars = shared("CustomCars")
local Sparkplug = shared("Sparkplug")

local BuildVotes = {}

local here: any = { week = -1, cars = {} } -- this server's votes this week
local pending: { [string]: any } = {} -- votes not yet in the DataStore: model -> { n, owner, by, build }
local store: DataStore? = nil
local changed = true
local reread = false -- read last week's record again now (BuildVotes.reread)

local function now(): number
	return os.time()
end

-- `n` votes for build `model`, owned by `owner` (their name `by`). Not a custom build: nothing.
function BuildVotes.add(model: any, n: number, owner: number, by: string)
	if not W.isCustom(model) or type(n) ~= "number" or n <= 0 or owner <= 0 then
		return
	end
	local build = CustomCars.build(model)
	local week = BV.week(now())
	if here.week ~= week then
		here = { week = week, cars = {} }
	end
	BV.add(here, model, n, owner, by, build)
	local p = pending[model]
	if p then
		p.n += n
		p.build = build or p.build
	else
		pending[model] = { n = n, owner = owner, by = by, build = build }
	end
	changed = true
end

-- This server's wall: its three most voted builds this week.
function BuildVotes.wall(): { any }
	if here.week ~= BV.week(now()) then
		here = { week = BV.week(now()), cars = {} }
	end
	local rows = BV.rank(here.cars)
	local out = {}
	for i = 1, BV.WALL do
		out[i] = rows[i]
	end
	return out
end

-- Read last week's record (Build of the Week) again at the next redraw, not in 10 minutes.
function BuildVotes.reread()
	reread = true
end

-- Votes not yet in the DataStore, into this week's record (every minute).
local function flush()
	if not store or next(pending) == nil then
		return
	end
	local batch = pending
	pending = {}
	local key = `w_{BV.week(now())}`
	local ok = pcall(function()
		(store :: DataStore):UpdateAsync(key, function(rec: any)
			for model, p in batch do
				rec = BV.add(rec, model, p.n, p.owner, p.by, p.build)
			end
			return rec
		end)
	end)
	if not ok then
		-- (Tried again with the next batch.)
		for model, p in batch do
			local q = pending[model]
			if q then
				q.n += p.n
			else
				pending[model] = p
			end
		end
	end
end

-- ---------- Drawing ----------
local Builder: any = nil
local Paint: any = nil

local function upper(s: any): string
	return string.upper(tostring(s or ""))
end

-- A card over a car (or an empty turntable): a big line and two smaller ones, in the game's sign look.
local CARD_H = 4 -- studs
local function card(anchor: BasePart): (BillboardGui, TextLabel, TextLabel, TextLabel)
	local gui = Instance.new("BillboardGui")
	gui.Name = "BuildCard"
	-- Sized in studs, so it shrinks with distance like a sign and three cards side by side never
	-- run into each other from the road (from the side, client/BuildWall keeps the nearest).
	gui.Size = UDim2.fromScale(13, CARD_H)
	gui.MaxDistance = 160
	gui.LightInfluence = 0
	gui.Parent = anchor
	local function line(name: string, y: number, h: number, font: Font, color: Color3): TextLabel
		local t = Instance.new("TextLabel")
		t.Name = name
		t.BackgroundTransparency = 1
		t.Text = "" -- (filled in below: never Roblox's "Label")
		t.TextScaled = true
		t.FontFace = font
		t.TextColor3 = color
		-- (A thick navy outline, so the white lines read against snow too.)
		local edge = Instance.new("UIStroke")
		edge.Color = Color3.fromHex("#14213d")
		edge.Thickness = 2.5
		edge.Parent = t
		t.Position = UDim2.new(0, 0, y, 0)
		t.Size = UDim2.new(1, 0, h, 0)
		t.Parent = gui
		return t
	end
	local big = line("Name", 0, 0.37, Font.new("rbxasset://fonts/families/LuckiestGuy.json"), Color3.fromHex("#ffd23f"))
	local bold = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
	local small = line("By", 0.37, 0.32, bold, Color3.new(1, 1, 1))
	local votes = line("Votes", 0.69, 0.31, bold, Color3.new(1, 1, 1))
	return gui, big, small, votes
end

-- A build's car drawn on the server at `spot` (nose to the road), painted, anchored. nil: no drawing.
local function drawCar(model: string, build: any, spot: CFrame, parent: Instance): Model?
	if type(build) ~= "table" then
		return nil
	end
	if not CustomCars.build(model) then
		CustomCars.register(build)
	end
	local ok, m = pcall(function()
		Builder.loadCar(model, 20)
		Builder.loadFor(W.base(build), 20)
		return Builder.build(model)
	end)
	if not ok or not m then
		return nil
	end
	pcall(Paint.apply, m, Paint.jobOf({ color = build.color }), nil)
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = true
			p.CanCollide = false
			p.CanTouch = false
		end
	end
	m:PivotTo(spot)
	m.Parent = parent
	return m
end

-- One place a car stands: its car (if any), its card, and what it shows now.
type Spot = { cf: CFrame, anchor: BasePart, gui: BillboardGui, big: TextLabel, small: TextLabel, votes: TextLabel, car: Model?, model: string?, n: number? }

local function newSpot(folder: Instance, cf: CFrame, name: string): Spot
	local anchor = Instance.new("Part")
	anchor.Name = name
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanTouch = false
	anchor.CanQuery = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(1, 1, 1)
	anchor.CFrame = cf
	anchor.Parent = folder
	local gui, big, small, votes = card(anchor)
	local s: Spot = { cf = cf, anchor = anchor, gui = gui, big = big, small = small, votes = votes }
	return s
end

-- The cards float just clear above the cars, so no roof covers one and none reaches the name board
-- behind: a row's cards all stand at the height its tallest car needs.
local function lift(spots: { Spot })
	local top = 4.2
	for _, s in spots do
		if not s.car then
			continue
		end
		for _, p in s.car:GetDescendants() do
			if p:IsA("BasePart") and p.Transparency < 1 then
				local cf, half = p.CFrame, p.Size / 2
				local up = math.abs(cf.RightVector.Y) * half.X + math.abs(cf.UpVector.Y) * half.Y + math.abs(cf.LookVector.Y) * half.Z
				top = math.max(top, cf.Position.Y + up - s.cf.Position.Y)
			end
		end
	end
	for _, s in spots do
		s.gui.StudsOffsetWorldSpace = Vector3.new(0, math.min(top, 7) + 0.4 + CARD_H / 2, 0)
	end
end

local function show(s: Spot, row: any?, empty: { string })
	local model = row and row.model or nil
	if model ~= s.model then
		if s.car then
			s.car:Destroy()
			s.car = nil
		end
		s.model = model
		if row then
			s.car = drawCar(row.model, row.build, s.cf, s.anchor)
		end
		-- (The spinning turntables turn the car: client/BuildWall, by the anchor's "Spin".)
	end
	if row and s.car then
		local b = row.build or {}
		s.big.Text = upper(b.name or "")
		s.small.Text = `{W.number(tonumber(b.serial) or 0)} by {row.by}`
		s.votes.Text = `❤🔥 {row.n}`
	else
		s.big.Text = empty[1]
		s.small.Text = empty[2]
		s.votes.Text = empty[3]
	end
	s.anchor:SetAttribute("Model", s.model)
end

function BuildVotes.start()
	Builder = require(Shared.Models.Builder) :: any
	Paint = require(Shared.Models.Paint) :: any
	local DataStoreService = (require(game:GetService("ReplicatedStorage"):WaitForChild("StormFakeStore")) :: any)
	pcall(function()
		store = DataStoreService:GetDataStore(BV.STORE)
	end)
	local folder = Instance.new("Model")
	folder.Name = "BuildShow"
	folder.Parent = workspace
	local wall: { Spot } = {}
	for i, cf in Sparkplug.wallSpots() do
		local s = newSpot(folder, cf, `Wall{i}`)
		s.anchor:SetAttribute("Spin", true)
		wall[i] = s
	end
	local podium = newSpot(folder, Sparkplug.podiumSpot(), "Podium")
	podium.anchor:SetAttribute("Spin", true)
	local EMPTY_WALL = { "YOUR BUILD HERE", "Get the most votes", "❤🔥 this week" }
	local EMPTY_PODIUM = { "BUILD OF THE WEEK", "Last week's top build", "5+ votes ❤🔥" }

	-- Build of the Week: last week's record, read again every 10 minutes.
	local best: any = nil
	local bestWeek = -1
	local readAt = -math.huge
	local function readBest()
		local week = BV.week(now()) - 1
		if week == bestWeek and os.clock() - readAt < 600 and not reread then
			return
		end
		readAt = os.clock()
		reread = false
		if not store then
			return
		end
		local ok, rec = pcall(function()
			return (store :: DataStore):GetAsync(`w_{week}`)
		end)
		if ok then
			bestWeek = week
			best = BV.winner(rec)
			changed = true
		end
	end

	task.spawn(function()
		local lastFlush = os.clock()
		while true do
			readBest()
			if changed then
				changed = false
				local rows = BuildVotes.wall()
				for i, s in wall do
					local ok, err = pcall(show, s, rows[i], EMPTY_WALL)
					if not ok then
						warn("[BuildVotes] wall", err)
					end
				end
				lift(wall)
				local ok, err = pcall(show, podium, best, EMPTY_PODIUM)
				lift({ podium })
				if not ok then
					warn("[BuildVotes] podium", err)
				end
			end
			if os.clock() - lastFlush >= 60 then
				lastFlush = os.clock()
				flush()
			end
			task.wait(5)
		end
	end)
	game:BindToClose(function()
		flush()
	end)
end

return BuildVotes
