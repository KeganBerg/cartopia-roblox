--!strict
-- The story, "Meridian Nights", in the world on this player's screen (shared/Story; the missions
-- move on and pay through server/SideQuests like any Side Quest):
--   - the cast where they stand (Maya at Cruz Customs, Jett by his race's start box while that
--     race is next), drawn like the Side Quests' townsfolk (client/QuestFolk) with their name over
--     their head and a gold star over whoever has the next mission for you (a grey ? while one of
--     theirs is under way). E: they say their line on the talk card (client/StoryTalk).
--   - the violet GPS line (client/CityGps) to wherever the mission under way wants you next, and
--     to the next mission's giver once Story.guide() is asked (the STORY card's GO).
--   - "Shake the Tail": two Chrome Kings cars on your tail while its clock runs.
-- The race against a rival is client/StoryRace; the talk card client/StoryTalk; the STORY card and
-- the chapter prize card client/Popups/Story.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local StoryData = require(Shared:WaitForChild("Story")) :: any
local SR = require(Shared:WaitForChild("StoryRace")) :: any
local Quests = require(Shared:WaitForChild("SideQuests")) :: any
local Jobs = require(Shared:WaitForChild("Jobs")) :: any
local CityStreets = require(Shared:WaitForChild("CityStreets")) :: any
local Ui = require(script.Parent.Ui) :: any

local Story = {}

local DRAW = 700 -- the cast are built within this of the camera
local POSE = 160 -- and pose every frame within this
local CHASE_GAP = { 2.2, 3.4 } -- seconds behind you, each Kings car on your tail

local player = Players.LocalPlayer

local function progressNow(): { [string]: number }
	return Quests.decode(player:GetAttribute("SideQuests") :: string?)
end

-- A timed step's clock still going (server/SideQuests "QuestLeg": "id=step:ends,...").
local function legOn(id: string): boolean
	local raw = player:GetAttribute("QuestLeg")
	if type(raw) ~= "string" then
		return false
	end
	for qid, _s, ends in string.gmatch(raw, "([%w_]+)=(%d+):([%d%.%-]+)") do
		if qid == id then
			return (tonumber(ends) :: number) > workspace:GetServerTimeNow()
		end
	end
	return false
end

-- ---- Who stands where --------------------------------------------------------------------------

-- The mission a cast member is part of now, for their sign and their line: the first mission not
-- done that they give, if it's offered (or under way); nil when they've nothing for you.
local function missionOf(who: string, progress: { [string]: number }): any
	for _, q in StoryData.quests() do
		local s = progress[q.id] or 0
		if s < Quests.DONE then
			if q.giver.cast == who and (s > 0 or Quests.offered(q, progress)) then
				return q
			end
			if s == 0 and not Quests.offered(q, progress) then
				return nil
			end
		end
	end
	return nil
end

-- Where each cast member stands, and whether they're there now.
type Spot = { who: string, x: number, y: number, z: number, yaw: number, shows: (progress: { [string]: number }) -> boolean }
local function spots(): { Spot }
	local out: { Spot } = {}
	local m = StoryData.maya()
	table.insert(out, { who = "maya", x = m.x, y = m.y, z = m.z, yaw = m.yaw, shows = function()
		return true
	end })
	for _, r in SR.LIST do
		local g = r.giver
		table.insert(out, { who = r.rival, x = g.x, y = g.y, z = g.z, yaw = g.yaw, shows = function(progress)
			-- (By their start box while their race is the next thing, or under way.)
			local q = Quests.byId[r.quest]
			local s = progress[r.quest] or 0
			return q ~= nil and s < Quests.DONE and (s > 0 or Quests.offered(q, progress))
		end })
	end
	return out
end

-- The ⭐ (or ?) over their head, and their name.
local function signs(m: Model, head: BasePart, name: string): TextLabel
	local sign = Instance.new("BillboardGui")
	sign.Name = "Sign"
	sign.Size = UDim2.fromScale(4, 4)
	sign.StudsOffsetWorldSpace = Vector3.new(0, 4.2, 0)
	sign.LightInfluence = 0
	sign.MaxDistance = DRAW
	sign.Adornee = head
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Size = UDim2.fromScale(1, 1)
	text.FontFace = Ui.TITLE
	text.TextScaled = true
	text.Text = "⭐"
	text.TextColor3 = Color3.fromHex(StoryData.STAR)
	text.Parent = sign
	sign.Parent = m
	local tag = Instance.new("BillboardGui")
	tag.Name = "Name"
	tag.Size = UDim2.fromScale(10, 1.2)
	tag.StudsOffsetWorldSpace = Vector3.new(0, 1.6, 0)
	tag.LightInfluence = 0
	tag.MaxDistance = 90
	tag.Adornee = head
	local words = Instance.new("TextLabel")
	words.BackgroundTransparency = 1
	words.Size = UDim2.fromScale(1, 1)
	words.FontFace = Ui.HEAVY
	words.TextScaled = true
	words.Text = name
	words.TextColor3 = Color3.new(1, 1, 1)
	local s2 = Instance.new("UIStroke")
	s2.Thickness = 2
	s2.Parent = words
	words.Parent = tag
	tag.Parent = m
	return text
end

-- ---- The GPS -----------------------------------------------------------------------------------

-- A stop for client/CityGps's way (shared/Jobs.way: along the streets from anywhere on the roads,
-- the highway included): the kerb of the street nearest world (x, z), on its side.
local function kerbStop(x: number, z: number, name: string): any
	local d = CityStreets.MERIDIAN
	local lx, lz = CityStreets.toLocal(d, x, z)
	local bx, bdx = d.xs[1], math.huge
	for _, l in d.xs do
		if math.abs(l - lx) < bdx then
			bx, bdx = l, math.abs(l - lx)
		end
	end
	local bz, bdz = d.zs[1], math.huge
	for _, l in d.zs do
		if math.abs(l - lz) < bdz then
			bz, bdz = l, math.abs(l - lz)
		end
	end
	local kx, kz
	if bdx <= bdz then
		local side = if lx >= bx then 1 else -1
		local half = CityStreets.halfAt(d, "z", bx, lz)
		kx, kz = bx + side * math.max(0, math.min(bdx, half - Jobs.KERB_IN)), lz
	else
		local side = if lz >= bz then 1 else -1
		local half = CityStreets.halfAt(d, "x", bz, lx)
		kx, kz = lx, bz + side * math.max(0, math.min(bdz, half - Jobs.KERB_IN))
	end
	local cx, cz = CityStreets.toWorld(d, kx, kz)
	return { key = `story:{name}`, name = name, kind = "story", city = "meridian", x = x, y = d.y, z = z, yaw = 0, cx = cx, cy = d.y, cz = cz, lx = kx, lz = kz }
end

local gpsKey: string? = nil
local function setGps(key: string?, x: number?, z: number?, name: string?, icon: string?)
	if key == gpsKey then
		return
	end
	local ok, err = pcall(function()
		local CityGps = require(script.Parent.CityGps) :: any
		local cur = CityGps.target()
		local ours = cur ~= nil and type(cur.id) == "string" and string.sub(cur.id, 1, 6) == "story:"
		if not key then
			if ours then
				CityGps.setWay(nil)
			end
			gpsKey = nil
			return
		end
		-- (The player's own map pin, or a fare's line: theirs stays.)
		if cur ~= nil and not ours then
			return
		end
		gpsKey = key
		local stop = kerbStop(x :: number, z :: number, name :: string)
		CityGps.setWay({
			id = key,
			name = name,
			icon = icon or "⭐",
			kind = "story",
			x = stop.cx,
			y = stop.cy,
			z = stop.cz,
			way = function(px: number, pz: number): { { number } }
				return Jobs.way(px, pz, stop)
			end,
			near = function(at: Vector3): boolean
				return Jobs.cityAt(at.X, at.Z) ~= nil
			end,
		})
	end)
	if not ok then
		warn("Story: GPS:", err)
	end
end

-- Where the mission under way wants you (its next spot, or back to its giver), for the GPS.
local function wantNow(progress: { [string]: number }): (string?, number?, number?, string?, string?)
	for _, q in StoryData.quests() do
		local s = progress[q.id] or 0
		if s > 0 and s < Quests.DONE then
			local st = q.steps[s]
			if st and st.anywhere then
				-- (A race: its start box.)
				return `story:{q.id}:{s}`, st.x, st.z, q.name, "🏁"
			end
			if st and st.timed and not legOn(q.id) then
				-- (Its clock's run out: back to where it starts again.)
				local rx, _ry, rz = Quests.restartAt(q, s)
				if rx then
					return `story:{q.id}:{s}:again`, rx, rz, q.giver.name, "⭐"
				end
			end
			local x, _y, z = Quests.target(q, s)
			if x then
				return `story:{q.id}:{s}`, x, z, if st then (st.name or q.name) else q.giver.name, if s > #q.steps then "⭐" else "📍"
			end
			return nil
		end
	end
	return nil
end

local guideTo: string? = nil
-- Shows the way to the next mission's giver (the STORY card's GO). Whether there's one.
function Story.guide(): boolean
	local q = StoryData.next(progressNow())
	if not q then
		return false
	end
	guideTo = q.id
	setGps(`story:{q.id}:giver`, q.giver.x, q.giver.z, q.giver.name, "⭐")
	return true
end

-- ---- The Chrome Kings on your tail -------------------------------------------------------------

local trail: { { t: number, cf: CFrame } } = {}
local chasers: { Model } = {}
local function chase(on: boolean, root: BasePart?)
	if not on or not root then
		for _, c in chasers do
			c:Destroy()
		end
		chasers = {}
		trail = {}
		return
	end
	local now = os.clock()
	table.insert(trail, { t = now, cf = root.CFrame })
	while #trail > 2 and now - trail[1].t > CHASE_GAP[#CHASE_GAP] + 1 do
		table.remove(trail, 1)
	end
	if #chasers == 0 then
		local StoryRace = require(script.Parent.StoryRace) :: any
		local folder = workspace:FindFirstChild("StoryRace") or Instance.new("Folder")
		folder.Name = "StoryRace"
		folder.Parent = workspace
		for _ = 1, #CHASE_GAP do
			local m = StoryRace.makeCar(folder, "kitsune", StoryData.KINGS)
			if m then
				table.insert(chasers, m)
			end
		end
	end
	for k, m in chasers do
		local at = now - CHASE_GAP[k]
		local cf: CFrame? = nil
		for i = #trail, 1, -1 do
			if trail[i].t <= at then
				local a, b = trail[i], trail[i + 1]
				if b then
					cf = a.cf:Lerp(b.cf, math.clamp((at - a.t) / math.max(1e-3, b.t - a.t), 0, 1))
				else
					cf = a.cf
				end
				break
			end
		end
		if cf then
			-- (A car's own frame faces -z like the player's root; the Kit model faces +z.)
			local p = cf.Position
			local fwd = cf.LookVector
			local side = if k % 2 == 0 then 3 else -3
			local right = cf.RightVector
			m:PivotTo(CFrame.lookAt(p + right * side, p + right * side + Vector3.new(fwd.X, 0, fwd.Z)) * CFrame.Angles(0, math.pi, 0))
		else
			m:PivotTo(CFrame.new(0, -1000, 0))
		end
	end
end

-- ---- Start -------------------------------------------------------------------------------------

function Story.start()
	task.spawn(function()
		local world = workspace:WaitForChild("World", math.huge)
		while type(world:GetAttribute("Reach")) ~= "number" do
			task.wait(1)
		end
		local QuestFolk = require(script.Parent.QuestFolk) :: any
		local StoryTalk = require(script.Parent.StoryTalk) :: any
		local folder = Instance.new("Folder")
		folder.Name = "StoryCast"
		folder.Parent = workspace
		type Placed = { spot: Spot, model: Model?, folk: any?, mark: TextLabel?, at: Vector3 }
		local placed: { Placed } = {}
		for _, s in spots() do
			table.insert(placed, { spot = s, at = Vector3.new(s.x, s.y, s.z) })
		end
		local progress = progressNow()

		local function talk(who: string)
			local q = missionOf(who, progress)
			local s = q and progress[q.id] or 0
			local line
			if not q then
				line = if who == "maya" then "Need a hand? You know where to find me." else "Not now."
			elseif s == 0 then
				line = q.giver.say
			elseif s > #q.steps then
				line = "You're back! Talk to me."
			else
				line = Quests.hint(q, s) or q.giver.say
			end
			StoryTalk.play({ { who = who, line = line } })
		end

		local function build(pl: Placed)
			local s = pl.spot
			local look = Quests.LOOKS[StoryData.CAST[s.who].look]
			local m = Instance.new("Model")
			m.Name = `story:{s.who}`
			local frame = CFrame.new(s.x, s.y, s.z) * CFrame.Angles(0, s.yaw, 0)
			local f = QuestFolk.build(`story:{s.who}`, look, frame, m)
			pl.folk = f
			pl.mark = signs(m, f.head, StoryData.CAST[s.who].name)
			local p = Instance.new("ProximityPrompt")
			p.ActionText = "Talk"
			p.ObjectText = StoryData.CAST[s.who].name
			p.KeyboardKeyCode = Enum.KeyCode.E
			p.GamepadKeyCode = Enum.KeyCode.ButtonX
			p.HoldDuration = 0
			p.MaxActivationDistance = 12
			p.RequiresLineOfSight = false
			p.Triggered:Connect(function()
				talk(s.who)
			end)
			p.Parent = f.head
			QuestFolk.setHold(f, look.hold)
			QuestFolk.update(f, os.clock(), nil)
			m.Parent = folder
			pl.model = m
		end

		local function read()
			progress = progressNow()
			for _, pl in placed do
				if pl.mark and pl.folk then
					local q = missionOf(pl.spot.who, progress)
					local s = q and progress[q.id] or 0
					local give = q ~= nil and (s == 0 or s > #q.steps)
					pl.mark.Text = if give then "⭐" elseif q then "?" else ""
					pl.mark.TextColor3 = Color3.fromHex(if give then StoryData.STAR else "#cfd8dc")
					pl.folk.waving = give
				end
			end
			-- The GPS: the mission under way, or the giver GO asked for (till they're reached).
			local key, x, z, name, icon = wantNow(progress)
			if key then
				guideTo = nil
				setGps(key, x, z, name, icon)
			elseif guideTo then
				local q = Quests.byId[guideTo]
				if q and (progress[q.id] or 0) == 0 then
					setGps(`story:{q.id}:giver`, q.giver.x, q.giver.z, q.giver.name, "⭐")
				else
					guideTo = nil
					setGps(nil)
				end
			else
				setGps(nil)
			end
		end
		player:GetAttributeChangedSignal("SideQuests"):Connect(read)
		player:GetAttributeChangedSignal("QuestLeg"):Connect(read)
		read()

		local wait = 0
		local spin = 0
		RunService.RenderStepped:Connect(function(dt: number)
			spin += dt
			local cam = workspace.CurrentCamera
			local eye = cam and cam.CFrame.Position
			local character = player.Character
			local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local me = if hrp then hrp.Position else eye
			for _, pl in placed do
				if pl.folk and eye and (pl.at - eye).Magnitude < POSE then
					QuestFolk.update(pl.folk, spin, me)
				end
			end
			-- The Kings on your tail while Shake the Tail's clock runs (in your car).
			local tail = (progress.story1c or 0) == 1 and legOn("story1c") and player:GetAttribute("Driving") == true
			chase(tail, if tail then hrp else nil)
			wait -= dt
			if wait > 0 or not eye then
				return
			end
			wait = 0.5
			local built = false
			for _, pl in placed do
				local want = pl.spot.shows(progress) and Vector2.new(pl.at.X - eye.X, pl.at.Z - eye.Z).Magnitude < DRAW
				if want and not pl.model then
					build(pl)
					built = true
				elseif not want and pl.model then
					pl.model:Destroy()
					pl.model, pl.folk, pl.mark = nil, nil, nil
				end
			end
			if built then
				read()
			end
		end)
	end)
end

-- (tools/emulate/story.luau.)
Story._kerbStop = kerbStop

return Story
