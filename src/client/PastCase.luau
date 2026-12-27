--!strict
-- The 1955 mystery on this player's client (shared/PastCase, server/PastCase): while they're there,
-- what to press at Dottie, the dozen trucks, the diner's slips and jukebox, the Bijou's projector,
-- the Herald's darkroom, the empty seat at the Exchange, VLRA's aerial and tape machine, and
-- Steele's safe (the ice truck, the race and the stage are client/PastRun's); a glowing column over the next place to
-- go; and what's said once a clue's found. The cards are client/Popups/PastCase's; the next step
-- shows in the quest tracker (client/SideQuests).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Case = require(Shared:WaitForChild("PastCase")) :: any
local Life = require(Shared:WaitForChild("PastLife")) :: any
local Marks = require(Shared:WaitForChild("PastMarks")) :: any
local Past = require(Shared:WaitForChild("Past")) :: any
local Places = require(Shared:WaitForChild("PastPlaces")) :: any
local Guards = require(script.Parent:WaitForChild("PastGuards")) :: any
local PastRun = require(script.Parent:WaitForChild("PastRun")) :: any
local Mast = require(script.Parent:WaitForChild("PastMast")) :: any
local SandKit = require(script.Parent:WaitForChild("SandKit")) :: any

local Client = {}

local player = Players.LocalPlayer
local REACH = 9 -- studs a prompt shows within
local COLUMN_FROM = 40 -- studs from the next place that its column fades out within

-- Which place each step is at, and who has the word once it's done.
local WHERE = { met = "dottie", diner = "slips", film = "reel", photos = "darkroom", calls = "switchboard", mast = "aerial", radio = "tape", safe = "safe" }
local SAYS = { works = "The Ice Truck", diner = "The Cook", film = "The Newsreel", photos = "The Photos", calls = "A Low Voice", mast = "Lou, the Night Man", radio = "Lou's Phone", safe = "Steele's Safe", tail = "The Cannery", race = "Dottie Quill", stage = "Dottie Quill" }

local event: RemoteEvent? = nil
local folder: Folder? = nil
local prompts: { { step: string, prompt: ProximityPrompt } } = {}
local column: Part? = nil
local columnAt: Vector3? = nil

local function cards(): any
	local popups = script.Parent:FindFirstChild("Popups")
	local m = popups and popups:FindFirstChild("PastCase")
	return if m then (require(m :: any) :: any) else nil
end
-- Shows one of the cards, if none is up: show(cards, ctx).
local function open(show: (any, any) -> ()): boolean
	local c = cards()
	local ctx = c and c.open()
	if not ctx then
		return false
	end
	SandKit.sfx("click")
	show(c, ctx)
	return true
end

local function have(): { [string]: boolean }
	return Case.decode(player:GetAttribute("PastCase") :: string?)
end
-- The step they're on: "met", or a clue's id; nil once all are found.
function Client.step(h: { [string]: boolean }): string?
	for _, id in Case.KEYS do
		if not h[id] then
			return id
		end
	end
	return nil
end

local function clueAt(what: string, up: number): Vector3
	local a, b, y = Places.clue(what)
	local x, z = Past.toWorld(a, b)
	return Vector3.new(x, Past.Y + y + up, z)
end

local function talkToDottie()
	local h = have()
	open(function(c, ctx)
		if not h.met then
			c.talkCard(ctx, "Dottie Quill", Case.SAYS.met, function()
				if event then
					event:FireServer("met")
				end
			end)
		else
			local line = Case.nextLine(h)
			c.talkCard(ctx, "Dottie Quill", { if not h.works then Case.SAYS.met[3] elseif line then `{line}, would you? I can't leave the shop.` else "You've done more in one evening than the police will in a month." })
		end
	end)
end

local function refresh()
	local h = have()
	local step = Client.step(h)
	local mine = Marks.decode(player:GetAttribute("PastMarks") :: string?)
	for _, p in prompts do
		if p.step == "mark" then
			p.prompt.Enabled = h.met == true
		elseif p.step == "oak" or p.step == "name" then
			p.prompt.Enabled = h.met == true and not (mine :: any)[p.step]
		else
			p.prompt.Enabled = p.step == "" or p.step == step
		end
	end
	PastRun.at(step)
	local what = step and (WHERE :: any)[step]
	columnAt = if what then clueAt(what, 0) else nil
end

local function build()
	if folder then
		return
	end
	local f = Instance.new("Folder")
	f.Name = "PastCase"
	table.clear(prompts)
	local function add(step: string, at: Vector3, action: string, object: string, go: () -> ()): Part
		local anchor = SandKit.anchor(f, "CaseSpot", at.X, at.Y, at.Z)
		local p = SandKit.prompt(anchor, action, object, REACH)
		p.Triggered:Connect(go)
		table.insert(prompts, { step = step, prompt = p })
		return anchor
	end
	local dottie = add("", clueAt("dottie", 5), "Talk", "Dottie Quill", talkToDottie)
	SandKit.nameTag(f, dottie, "Dottie Quill")
	for _, t in Life.parked() do
		if t.truck then
			local truck = Case.TRUCKS[t.truck]
			local x, z = Past.toWorld(t.a, t.b)
			add("works", Vector3.new(x, Past.Y + 3, z), "Check the tires", string.upper(string.sub(truck.name, 1, 1)) .. string.sub(truck.name, 2), function()
				open(function(c, ctx)
					c.tireCard(ctx, event, t.truck)
				end)
			end)
		end
	end
	add("diner", clueAt("slips", 4), "Read the slips", "Order spike", function()
		open(function(c, ctx)
			c.slipsCard(ctx, player.UserId)
		end)
	end)
	add("diner", clueAt("jukebox", 4), "Pick songs", "Jukebox", function()
		open(function(c, ctx)
			c.jukeCard(ctx, event)
		end)
	end)
	add("film", clueAt("reel", 4), "Splice the film", "Cut newsreel", function()
		open(function(c, ctx)
			c.reelCard(ctx, event, player.UserId)
		end)
	end)
	add("photos", clueAt("darkroom", 4), "Develop photos", "Darkroom", function()
		open(function(c, ctx)
			c.printsCard(ctx, event, player.UserId)
		end)
	end)
	add("calls", clueAt("switchboard", 4), "Take the calls", "Switchboard", function()
		open(function(c, ctx)
			c.boardCard(ctx, event)
		end)
	end)
	local mend: Part
	mend = add("mast", clueAt("aerial", 3), "Plug the aerial in", "Loose cable", function()
		if event then
			event:FireServer("mend")
			SandKit.sfx("unlock")
			SandKit.sparkle(mend, "#ffe07a")
		end
	end)
	add("radio", clueAt("tape", 3), "Cut the tape", "Tape machine", function()
		open(function(c, ctx)
			c.tapeCard(ctx, event)
		end)
	end)
	local lou = add("", clueAt("lou", 5), "Talk", "Lou", function()
		local h = have()
		open(function(c, ctx)
			c.talkCard(ctx, "Lou, the Night Man", {
				if h.radio
					then "Best show I ever put out, and I didn't say a word of it."
					elseif h.mast then Case.SAYS.mast[2]
					elseif h.calls then "Dead air, friend. The wind shook my aerial loose. It's four ladders up, and I don't care for heights."
					else "You're listening to nothing at all, on VLRA. The wind shook my aerial loose.",
			})
		end)
	end)
	SandKit.nameTag(f, lou, "Lou")
	add("safe", clueAt("safe", 4), "Crack the safe", "Steele's safe", function()
		open(function(c, ctx)
			c.safeCard(ctx, event, player.UserId)
		end)
	end)
	-- What they leave behind them (shared/PastMarks): what today's Velora is changed by.
	add("mark", clueAt("neon", 4), "Pick the neon", "Starlight Diner", function()
		open(function(c, ctx)
			c.neonCard(ctx, event)
		end)
	end)
	add("oak", clueAt("sapling", 3), "Plant the tree", "Young oak", function()
		if event then
			event:FireServer("plant")
			SandKit.sfx("sparkle")
			SandKit.toast("Planted! It has a long time to grow 🌱")
		end
	end)
	add("name", clueAt("cement", 3), "Write your name", "Wet cement", function()
		if event then
			event:FireServer("sign")
			SandKit.sfx("sparkle")
			SandKit.toast("Your name's in the cement. That'll last ✍️")
		end
	end)
	Mast.build(f)
	Guards.build(f)
	PastRun.build(f, {
		event = event,
		open = open,
		send = function(action: string, a: any?)
			if event then
				event:FireServer(action, a)
			end
		end,
	})
	local p = Instance.new("Part")
	p.Name = "CaseColumn"
	p.Shape = Enum.PartType.Cylinder
	p.Material = Enum.Material.Neon
	p.Color = Color3.fromHex("#ffd23f")
	p.Size = Vector3.new(160, 10, 10)
	p.Transparency = 1
	p.Anchored = true
	p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
	p.CastShadow = false
	p.Parent = f
	column = p
	f.Parent = workspace
	folder = f
	refresh()
end

local function clear()
	if folder then
		folder:Destroy()
		folder = nil
		Mast.clear()
		Guards.clear()
		PastRun.clear()
	end
	table.clear(prompts)
	column = nil
end

-- Once a clue's card has gone, what it told them.
local function told(id: string)
	task.spawn(function()
		local from = os.clock()
		while os.clock() - from < 6 do
			task.wait(0.2)
			local shown = open(function(c, ctx)
				c.talkCard(ctx, (SAYS :: any)[id], Case.SAYS[id])
			end)
			if shown then
				return
			end
		end
	end)
end
local FOUND = { truck = "works", songs = "diner", reel = "film", prints = "photos", board = "calls", mend = "mast", air = "radio", safe = "safe", trailed = "tail", raced = "race", accuse = "stage" }

function Client.start()
	if not Past.OPEN then
		return
	end
	local remotes = ReplicatedStorage:WaitForChild("Cartopia")
	local e = remotes:WaitForChild("PastCase", 30) :: RemoteEvent?
	if not e then
		return
	end
	event = e
	e.OnClientEvent:Connect(function(action: string, _a: any, result: string)
		local id = (FOUND :: any)[action]
		PastRun.told(action, result)
		if id and result == "right" then
			told(id)
		end
	end)
	local function moved()
		if player:GetAttribute("InPast") == true then
			build()
		else
			clear()
		end
	end
	player:GetAttributeChangedSignal("InPast"):Connect(moved)
	player:GetAttributeChangedSignal("PastCase"):Connect(refresh)
	player:GetAttributeChangedSignal("PastMarks"):Connect(refresh)
	moved()
	RunService.Heartbeat:Connect(function(dt: number)
		local p = column
		if not p then
			return
		end
		local now = workspace:GetServerTimeNow()
		Mast.step(dt, now)
		Guards.step(dt, now)
		PastRun.step(dt)
		local at = columnAt
		local its, there = PastRun.column()
		if its then
			at = there
		end
		local cam = workspace.CurrentCamera
		local away = if at and cam then Vector2.new(cam.CFrame.X - at.X, cam.CFrame.Z - at.Z).Magnitude else 0
		p.Transparency = 1 - 0.45 * math.clamp((away - COLUMN_FROM) / 40, 0, 1)
		if at then
			p.CFrame = CFrame.new(at.X, Past.Y + 80, at.Z) * CFrame.Angles(0, 0, math.pi / 2)
		end
	end)
end

return Client
