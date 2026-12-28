--!strict
-- The story, "Velora Nights", in the world on this player's screen (shared/Story; the missions
-- move on and pay through server/SideQuests like any Side Quest):
--   - the cast where they stand (Maya at Cruz Customs, Jett by his race's start box while that
--     race is next), drawn like the Side Quests' townsfolk (client/QuestFolk) with their name over
--     their head and a gold star over whoever has the next mission for you (a grey ? while one of
--     theirs is under way). E: they say their line on the talk card (client/StoryTalk).
--   - the violet GPS line (client/CityGps) to wherever the mission under way wants you next, and
--     to the next mission's giver once Story.guide() is asked (the STORY card's GO).
--   - The Chrome Kings on your tail (a step with chase: "Shake the Tail", "Tow It Home") while its
--     clock runs; Mei's van (found in a car park, then towed behind your car); the Kings'
--     roadblocks on Sal's fares (the GPS goes round them: shared/Chase's blocked stretches); the
--     Kings' truck to follow; the clues, the ledger's pages, Gus's lamp and the flood in the
--     tunnels (shared/Story's chapters 2 and 3).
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
local Metro = require(Shared:WaitForChild("Metro")) :: any
local Wheels = require(Shared:WaitForChild("Models"):WaitForChild("Wheels"))
local Sewer = require(Shared:WaitForChild("Sewer")) :: any
local Ui = require(script.Parent.Ui) :: any

local Story = {}

local DRAW = 700 -- the cast are built within this of the camera
local POSE = 160 -- and pose every frame within this
local CHASE_GAP = { 2.2, 3.4 } -- seconds behind you, each Kings car on your tail
local CHASE_ROOM = { 26, 42 } -- and never nearer than this along your way (studs): stop and they stop behind

local player = Players.LocalPlayer

local function progressNow(): { [string]: number }
	return Quests.decode(player:GetAttribute("SideQuests") :: string?)
end

-- A timed step's clock (server/SideQuests "QuestLeg": "id=step:ends,..."): when it runs out, or nil.
local function legEnds(id: string): number?
	local raw = player:GetAttribute("QuestLeg")
	if type(raw) ~= "string" then
		return nil
	end
	for qid, _s, ends in string.gmatch(raw, "([%w_]+)=(%d+):([%d%.%-]+)") do
		if qid == id then
			return tonumber(ends)
		end
	end
	return nil
end
-- Whether it's still going.
local function legOn(id: string): boolean
	local ends = legEnds(id)
	return ends ~= nil and ends > workspace:GetServerTimeNow()
end

-- ---- Who stands where --------------------------------------------------------------------------

-- The story's mission under way or offered now (the first not done), and its step.
local function current(progress: { [string]: number }): (any, number)
	local q = StoryData.next(progress)
	if not q then
		return nil, 0
	end
	local s = progress[q.id] or 0
	if s == 0 and not Quests.offered(q, progress) then
		return nil, 0
	end
	return q, s
end

local function near(ax: number, az: number, bx: number, bz: number, r: number): boolean
	return (ax - bx) ^ 2 + (az - bz) ^ 2 < r * r
end

-- Where each cast member stands, and whether they're there now. Maya's always at Cruz Customs;
-- everyone else stands where a mission of theirs is given while it's the one to do (and where a
-- step goes to find them: Gus in the tunnels).
type Spot = { who: string, x: number, y: number, z: number, yaw: number, always: boolean }
local function spots(): { Spot }
	local out: { Spot } = {}
	local m = StoryData.maya()
	table.insert(out, { who = "maya", x = m.x, y = m.y, z = m.z, yaw = m.yaw, always = true })
	for _, q in StoryData.quests() do
		local g = q.giver
		local dup = false
		for _, o in out do
			if o.who == g.cast and near(o.x, o.z, g.x, g.z, 2) and math.abs(o.y - g.y) < 6 then
				dup = true
			end
		end
		if not dup then
			table.insert(out, { who = g.cast, x = g.x, y = g.y, z = g.z, yaw = g.yaw, always = false })
		end
		-- (Someone a step goes to meet who gives no mission: Steele on his roof.)
		for _, st in q.steps do
			if st.meet then
				table.insert(out, { who = st.meet, x = st.x, y = st.y, z = st.z, yaw = st.yaw or 0, always = false })
			end
		end
	end
	return out
end

-- The mission a spot's cast member gives now (offered or under way), or nil.
local function missionAt(sp: Spot, progress: { [string]: number }): any
	local q = current(progress)
	if q and q.giver.cast == sp.who and near(q.giver.x, q.giver.z, sp.x, sp.z, 2) and math.abs(q.giver.y - sp.y) < 6 then
		return q
	end
	return nil
end

-- Whether a spot's cast member is there now: always (Maya at her garage), giving a mission, or
-- the place the mission under way's step goes to find them.
local function shows(sp: Spot, progress: { [string]: number }): boolean
	if sp.always or missionAt(sp, progress) then
		return true
	end
	local q, s = current(progress)
	local st = q and q.steps[s]
	return st ~= nil and near(st.x, st.z, sp.x, sp.z, 4) and math.abs(st.y - sp.y) < 6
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
		-- (Out of the city's roads, the Old Road: no line; the STORY card's GO takes you there.)
		if Jobs.cityAt(x :: number, z :: number) == nil then
			if ours then
				CityGps.setWay(nil)
			end
			return
		end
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
-- (After Dark's GPS line to tonight's meet: client/Popups/AfterDark.)
Story.kerbStop = kerbStop

-- Under the city (the tunnels: shared/Sewer), the GPS shows the way to the drain on the square.
local function surface(x: number, y: number, z: number, name: string): (number, number, string)
	if y < Metro.Y - 20 then
		return Sewer.GRATE.x, Sewer.GRATE.z, "the drain in Velora Square"
	end
	return x, z, name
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
				local rx, ry, rz = Quests.restartAt(q, s)
				if rx then
					local sx, sz, sname = surface(rx, ry :: number, rz :: number, q.giver.name)
					return `story:{q.id}:{s}:again`, sx, sz, sname, "⭐"
				end
			end
			-- (The truck to follow, a page to search for: no line to it.)
			if st and st.hidden then
				return nil
			end
			-- (Already down in the tunnels: no line.)
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root and root.Position.Y < Metro.Y - 20 then
				return nil
			end
			local x, y, z = Quests.target(q, s)
			if x then
				local name = if st then (st.name or q.name) else q.giver.name
				local sx, sz, sname = surface(x, y :: number, z :: number, name)
				return `story:{q.id}:{s}`, sx, sz, sname, if s > #q.steps then "⭐" else "📍"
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
	local gx, gz, gname = surface(q.giver.x, q.giver.y, q.giver.z, q.giver.name)
	setGps(`story:{q.id}:giver`, gx, gz, gname, "⭐")
	return true
end

-- ---- The Chrome Kings on your tail -------------------------------------------------------------

-- The root's frame moved down to the road under it (the car's wheels: its middle is the root's
-- half height and the humanoid's hip height up).
-- A car of the story's behind yours: see-through while it's close to the camera, so it never
-- hides the road (Studio play-test: the towed van and the nearer chaser filled the view).
local function fadeNearCamera(m: Instance)
	local cam = workspace.CurrentCamera
	local pivot = if m:IsA("Model") then m:GetPivot().Position else nil
	if not cam or not pivot then
		return
	end
	local d = (cam.CFrame.Position - pivot).Magnitude
	local f = math.clamp((16 - d) / 8, 0, 1) * 0.7
	for _, d2 in m:GetDescendants() do
		if d2:IsA("BasePart") then
			d2.LocalTransparencyModifier = f
		end
	end
end

local function onRoad(root: BasePart): CFrame
	local character = root.Parent
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local drop = root.Size.Y / 2 + (if humanoid then humanoid.HipHeight else 0)
	return root.CFrame - Vector3.new(0, drop, 0)
end

local trail: { { t: number, cf: CFrame } } = {}
local chasers: { Model } = {}
local function chase(on: boolean, root: BasePart?, dt: number)
	if not on or not root then
		for _, c in chasers do
			c:Destroy()
		end
		chasers = {}
		trail = {}
		return
	end
	local now = os.clock()
	-- (A new point only once you've moved: standing still keeps the way you came.)
	local here = onRoad(root)
	local last = trail[#trail]
	if not last or (last.cf.Position - here.Position).Magnitude > 0.5 then
		table.insert(trail, { t = now, cf = here })
	end
	local function lengthFrom(i: number): number
		local d = 0
		for n = i, #trail - 1 do
			d += (trail[n + 1].cf.Position - trail[n].cf.Position).Magnitude
		end
		return d + (here.Position - trail[#trail].cf.Position).Magnitude
	end
	while #trail > 2 and now - trail[2].t > CHASE_GAP[#CHASE_GAP] + 1 and lengthFrom(2) > CHASE_ROOM[#CHASE_ROOM] + 8 do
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
		local ti: number? = nil -- (the trail stretch it's on: i..i+1)
		for i = #trail, 1, -1 do
			if trail[i].t <= at then
				local a, b = trail[i], trail[i + 1]
				if b then
					cf = a.cf:Lerp(b.cf, math.clamp((at - a.t) / math.max(1e-3, b.t - a.t), 0, 1))
				else
					cf = a.cf
				end
				ti = i
				break
			end
		end
		-- (Not nearer than its room along the way back: where you stop, it stops behind you.)
		local back = (here.Position - trail[#trail].cf.Position).Magnitude
		local found = false
		for i = #trail, 2, -1 do
			local step = (trail[i].cf.Position - trail[i - 1].cf.Position).Magnitude
			if back + step >= CHASE_ROOM[k] then
				if not ti or ti >= i - 1 then
					local f = math.clamp((CHASE_ROOM[k] - back) / math.max(1e-3, step), 0, 1)
					local roomCf = trail[i].cf:Lerp(trail[i - 1].cf, f)
					-- (Whichever's further back: the time behind when you're quick, the room when slow.)
					if not ti or ti > i - 1 or (ti == i - 1 and cf and (cf.Position - trail[i].cf.Position).Magnitude < (roomCf.Position - trail[i].cf.Position).Magnitude) then
						cf = roomCf
					end
				end
				found = true
				break
			end
			back += step
		end
		if not found then
			-- (The way you've come is shorter than its room: further back past its start, the way
			-- you were facing there; a root's frame faces -z, so behind is +z.)
			cf = trail[1].cf * CFrame.new(0, 0, CHASE_ROOM[k] - back)
		end
		if cf then
			-- (A car's own frame faces -z like the player's root; the Kit model faces +z.)
			local p = cf.Position
			local fwd = cf.LookVector
			local side = if k % 2 == 0 then 3 else -3
			local right = cf.RightVector
			local stand = CFrame.lookAt(p + right * side, p + right * side + Vector3.new(fwd.X, 0, fwd.Z)) * CFrame.Angles(0, math.pi, 0)
			m:PivotTo(stand)
			Wheels.roll(m, nil, stand, dt)
			fadeNearCamera(m)
		else
			m:PivotTo(CFrame.new(0, -1000, 0))
		end
	end
end

-- ---- The things in the world -------------------------------------------------------------------
-- Built for the mission step under way, gone when it moves on (client-side only: nothing collides
-- but the roadblocks).

local KINGS = Color3.fromHex(StoryData.KINGS)

local function part(parent: Instance, props: { [string]: any }): BasePart
	local p = Instance.new(props.shape == "Cylinder" and "Part" or (props.class or "Part")) :: BasePart
	p.Anchored = true
	p.CanCollide = props.collide == true
	p.CanQuery = props.collide == true
	p.CanTouch = false
	p.CastShadow = props.shadow ~= false
	p.Material = props.material or Enum.Material.SmoothPlastic
	p.Color = props.color or Color3.new(1, 1, 1)
	p.Transparency = props.transparency or 0
	p.Size = props.size
	if props.shape == "Cylinder" then
		(p :: Part).Shape = Enum.PartType.Cylinder
	end
	p.CFrame = props.cf
	p.Parent = parent
	return p
end

local function glowAt(parent: Instance, cf: CFrame, color: Color3, range: number, brightness: number): BasePart
	local holder = part(parent, { size = Vector3.new(0.4, 0.4, 0.4), cf = cf, transparency = 1, shadow = false })
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = brightness
	l.Shadows = false
	l.Parent = holder
	return holder
end

-- A Kings car or truck (client/StoryRace's: their purple, a soft glow under it).
local function kingsCar(parent: Instance, model: string, color: string): Model?
	local StoryRace = require(script.Parent.StoryRace) :: any
	return StoryRace.makeCar(parent, model, color)
end

-- A car's frame on the road at (x, y, z) facing (dx, dz) (the Kit models face +z).
local function carCf(x: number, y: number, z: number, dx: number, dz: number): CFrame
	local p = Vector3.new(x, y, z)
	return CFrame.lookAt(p, p + Vector3.new(dx, 0, dz)) * CFrame.Angles(0, math.pi, 0)
end

-- A clue: purple tyre marks swerving onto the road (1), a Kings bandana on the sidewalk (2).
local function clue(parent: Instance, k: number, st: any)
	local base = CFrame.new(st.x, st.y, st.z) * CFrame.Angles(0, st.yaw, 0)
	if k == 1 then
		-- (Out on the road in front of the shop: two long swerving marks.)
		for side = -1, 1, 2 do
			for n = 0, 5 do
				local a = math.rad(8 * math.sin(n * 0.9))
				part(parent, { size = Vector3.new(0.9, 0.04, 3.4), cf = base * CFrame.new(side * 2.6 + n * 0.7, Metro.Y - st.y + 0.03, 9 + n * 3.1) * CFrame.Angles(0, a, 0), color = Color3.fromHex("#4a2a6e"), material = Enum.Material.SmoothPlastic, shadow = false, transparency = 0.15 })
			end
		end
		glowAt(parent, base * CFrame.new(0, 1, 11), KINGS, 12, 1.2)
	elseif k == 2 then
		-- (A purple bandana dropped by the door, a soft glow on it.)
		local at = base * CFrame.new(1.5, 0.06, 2.5) * CFrame.Angles(0, 0.6, 0)
		part(parent, { size = Vector3.new(1.6, 0.06, 1.6), cf = at, color = KINGS, material = Enum.Material.Fabric })
		part(parent, { size = Vector3.new(0.5, 0.05, 1.3), cf = at * CFrame.new(1.0, 0, 0.6) * CFrame.Angles(0, 0.5, 0), color = KINGS, material = Enum.Material.Fabric })
		part(parent, { size = Vector3.new(0.5, 0.05, 1.1), cf = at * CFrame.new(1.1, 0, -0.3) * CFrame.Angles(0, -0.4, 0), color = KINGS, material = Enum.Material.Fabric })
		-- (The Kings' crown, stitched on in white.)
		part(parent, { size = Vector3.new(0.7, 0.07, 0.35), cf = at * CFrame.new(0, 0.01, 0), color = Color3.fromHex("#f2f2f2"), material = Enum.Material.Fabric })
		glowAt(parent, at * CFrame.new(0, 1.2, 0), KINGS, 8, 1)
	end
end

-- A torn page of Steele's ledger on the tunnel floor: paper, its purple wax seal, a soft glow.
local function ledgerPage(parent: Instance, at: any)
	local cf = CFrame.new(at.x, at.y + 0.05, at.z) * CFrame.Angles(0, at.yaw + 0.4, 0)
	-- (On an old crate, so it's off the wet floor and easy to spot.)
	part(parent, { size = Vector3.new(2.4, 1.6, 2.4), cf = cf * CFrame.new(0, 0.8, 0), color = Color3.fromHex("#6b4a2b"), material = Enum.Material.WoodPlanks })
	part(parent, { size = Vector3.new(2.5, 0.12, 0.2), cf = cf * CFrame.new(0, 1.45, 1.1), color = Color3.fromHex("#4a3220"), material = Enum.Material.Wood })
	part(parent, { size = Vector3.new(2.5, 0.12, 0.2), cf = cf * CFrame.new(0, 1.45, -1.1), color = Color3.fromHex("#4a3220"), material = Enum.Material.Wood })
	local page = part(parent, { size = Vector3.new(1.3, 0.04, 1.7), cf = cf * CFrame.new(0, 1.63, 0) * CFrame.Angles(0, 0.2, 0), color = Color3.fromHex("#efe6cf"), material = Enum.Material.Fabric })
	-- (Lines of Steele's figures, and the torn edge.)
	for n = 0, 4 do
		part(parent, { size = Vector3.new(0.95, 0.01, 0.06), cf = page.CFrame * CFrame.new(-0.05, 0.025, -0.55 + n * 0.26), color = Color3.fromHex("#5a5a6e"), shadow = false })
	end
	part(parent, { size = Vector3.new(0.32, 0.05, 0.32), shape = "Cylinder", cf = page.CFrame * CFrame.new(0.38, 0.03, 0.62) * CFrame.Angles(0, 0, math.pi / 2), color = KINGS, material = Enum.Material.SmoothPlastic })
	glowAt(parent, cf * CFrame.new(0, 3, 0), Color3.fromHex("#ffe7a8"), 14, 1.4)
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(60, 60)
	bb.StudsOffsetWorldSpace = Vector3.new(0, 3.4, 0)
	bb.MaxDistance = 60
	bb.LightInfluence = 0
	bb.Adornee = page
	Ui.text({ Text = "📜", TextSize = 40, Size = UDim2.fromScale(1, 1), Parent = bb })
	bb.Parent = page
end

-- A Chrome Kings roadblock across a street: a purple car turned across each half of the road with
-- a striped barrier between and cones out front. Solid (you go round it).
local function roadblock(parent: Instance, b: any)
	local l = math.sqrt(b.dx * b.dx + b.dz * b.dz)
	local dx, dz = b.dx / l, b.dz / l
	local y = Metro.Y
	local mid = Vector3.new(b.x, y, b.z)
	local across = Vector3.new(-dz, 0, dx)
	local face = CFrame.lookAt(mid, mid + Vector3.new(dx, 0, dz))
	local w = b.half * 2
	-- The barrier: kerb to kerb, striped purple and white, on legs.
	local bar = part(parent, { size = Vector3.new(w - 1, 1.1, 0.5), cf = face * CFrame.new(0, 2.4, 0), color = Color3.fromHex("#f2f2f2"), collide = true })
	local stripes = math.floor((w - 1) / 3)
	for n = 0, stripes - 1 do
		part(parent, { size = Vector3.new(1.4, 1.12, 0.52), cf = bar.CFrame * CFrame.new(-(w - 1) / 2 + 1.5 + n * 3, 0, 0) * CFrame.Angles(0, 0, 0.5), color = KINGS, shadow = false })
	end
	for _, sx in { -(w - 2) / 2, -(w - 2) / 6, (w - 2) / 6, (w - 2) / 2 } do
		part(parent, { size = Vector3.new(0.35, 2.4, 0.35), cf = face * CFrame.new(sx, 1.2, 0), color = Color3.fromHex("#3a3f4a"), material = Enum.Material.Metal, collide = true })
		part(parent, { size = Vector3.new(1.6, 0.2, 1.2), cf = face * CFrame.new(sx, 0.1, 0), color = Color3.fromHex("#2b2f38"), material = Enum.Material.Metal })
	end
	-- (A solid wall you can't see, the barrier's whole height, so nobody jumps it.)
	part(parent, { size = Vector3.new(w, 8, 1.2), cf = face * CFrame.new(0, 4, 0), transparency = 1, collide = true, shadow = false })
	-- Two Kings cars nosed in either side behind it, and cones in front.
	for _, side in { -1, 1 } do
		local m = kingsCar(parent, "kitsune", StoryData.KINGS)
		if m then
			-- (Each in its own lane behind the barrier, nosed in at a slant toward the middle.)
			local p = mid + across * side * (w / 4 + 1.5) - Vector3.new(dx, 0, dz) * 18
			local a = math.rad(6)
			m:PivotTo(carCf(p.X, y, p.Z, dx * math.cos(a) - across.X * side * math.sin(a), dz * math.cos(a) - across.Z * side * math.sin(a)))
		end
	end
	for n = -2, 2 do
		local p = mid + across * n * (w / 5) + Vector3.new(dx, 0, dz) * 3
		part(parent, { size = Vector3.new(0.9, 1.6, 0.9), cf = CFrame.new(p + Vector3.new(0, 0.8, 0)), color = Color3.fromHex("#ff7a1a"), material = Enum.Material.SmoothPlastic })
		part(parent, { size = Vector3.new(0.92, 0.3, 0.92), cf = CFrame.new(p + Vector3.new(0, 1.0, 0)), color = Color3.fromHex("#f2f2f2"), shadow = false })
		part(parent, { size = Vector3.new(1.4, 0.15, 1.4), cf = CFrame.new(p + Vector3.new(0, 0.08, 0)), color = Color3.fromHex("#ff7a1a") })
	end
	glowAt(parent, face * CFrame.new(0, 5, 0), KINGS, 22, 1.2)
end

-- A point on a business's front (shared/CityQuests.atShop's frame): `out` studs out from its
-- front, `side` along it, `up` over the sidewalk.
local function onFront(b: any, out: number, side: number, up: number): Vector3
	local ox, oz = -math.sin(b.yaw), -math.cos(b.yaw)
	local sx, sz = oz, -ox
	return Vector3.new(b.x + ox * out + sx * side, b.y + up, b.z + oz * out + sz * side)
end

-- The fire at the Grand Rivoli Hotel (Chapter 4): flames in its front windows and smoke rolling up
-- its face, a warm flickering glow on the street; `out`: just smoke, the flames put out.
local function hotelFire(parent: Instance, b: any, out: boolean): { PointLight }
	local lights = {}
	for _, side in { -22, -9, 5, 19 } do
		for _, up in { 13, 25 } do
			local at = onFront(b, -0.6, side, up)
			local holder = part(parent, { size = Vector3.new(6, 4, 1), cf = CFrame.new(at), transparency = 1, shadow = false })
			if not out then
				local fire = Instance.new("Fire")
				fire.Size = 7
				fire.Heat = 12
				fire.Color = Color3.fromHex("#ff7a1a")
				fire.SecondaryColor = Color3.fromHex("#ffd23f")
				fire.Parent = holder
				local l = Instance.new("PointLight")
				l.Color = Color3.fromHex("#ff8a3a")
				l.Range = 26
				l.Brightness = 1.6
				l.Shadows = false
				l.Parent = holder
				table.insert(lights, l)
			end
			local smoke = Instance.new("Smoke")
			smoke.Color = Color3.fromHex(if out then "#8a8f96" else "#3b3f45")
			smoke.Opacity = if out then 0.12 else 0.22
			smoke.RiseVelocity = 7
			smoke.Size = 6
			smoke.Parent = holder
		end
	end
	return lights
end

-- The flood in the tunnels: water over the whole maze, rising from the floor while the clock runs.
local function floodWater(parent: Instance): BasePart
	local u, v = Sewer.cellCity((Sewer.N - 1) / 2, (Sewer.N - 1) / 2)
	local x, z = Metro.toWorld(u, v)
	local size = Sewer.N * Sewer.CELL + 20
	return part(parent, { size = Vector3.new(size, 0.4, size), cf = CFrame.new(x, Sewer.FLOOR - 1, z) * CFrame.Angles(0, Metro.YAW, 0), color = Color3.fromHex("#3d6b4f"), material = Enum.Material.Glass, transparency = 0.35, shadow = false })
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
		local things = Instance.new("Folder")
		things.Name = "StoryThings"
		things.Parent = workspace
		type Placed = { spot: Spot, model: Model?, folk: any?, mark: TextLabel?, at: Vector3 }
		local placed: { Placed } = {}
		for _, sp in spots() do
			table.insert(placed, { spot = sp, at = Vector3.new(sp.x, sp.y, sp.z) })
		end
		local progress = progressNow()
		local c2 = StoryData.chapter2()
		local c3 = StoryData.chapter3()
		local c4 = StoryData.chapter4()

		local function talk(pl: Placed)
			local sp = pl.spot
			local who = sp.who
			local q = missionAt(sp, progress)
			local s = q and progress[q.id] or 0
			local line
			if not q then
				local cq, cs = current(progress)
				local st = cq and cq.steps[cs]
				if who == "gus" and st and near(st.x, st.z, sp.x, sp.z, 4) then
					line = "Over here! Mind the water."
				else
					line = if who == "maya" then "Need a hand? You know where to find me." else "Not now."
				end
			elseif s == 0 and q.driving and player:GetAttribute("Driving") ~= true then
				-- (Its clock runs from the start: it starts once you pull up in your car.)
				line = "Get in your car first, then pull up by me!"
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
			local sp = pl.spot
			local look = Quests.LOOKS[StoryData.CAST[sp.who].look]
			local m = Instance.new("Model")
			m.Name = `story:{sp.who}`
			local frame = CFrame.new(sp.x, sp.y, sp.z) * CFrame.Angles(0, sp.yaw, 0)
			local f = QuestFolk.build(`story:{sp.who}`, look, frame, m)
			pl.folk = f
			pl.mark = signs(m, f.head, StoryData.CAST[sp.who].name)
			local p = Instance.new("ProximityPrompt")
			p.ActionText = "Talk"
			p.ObjectText = StoryData.CAST[sp.who].name
			p.KeyboardKeyCode = Enum.KeyCode.E
			p.GamepadKeyCode = Enum.KeyCode.ButtonX
			p.HoldDuration = 0
			p.MaxActivationDistance = 12
			p.RequiresLineOfSight = false
			p.Triggered:Connect(function()
				talk(pl)
			end)
			p.Parent = f.head
			-- Gus's keeper's lamp: a warm light round him in the dark tunnels (you follow it).
			if sp.who == "gus" then
				local l = Instance.new("PointLight")
				l.Color = Color3.fromHex("#ffc070")
				l.Range = 22
				l.Brightness = 1.6
				l.Shadows = false
				l.Parent = f.head
			end
			QuestFolk.setHold(f, look.hold)
			QuestFolk.update(f, os.clock(), nil)
			m.Parent = folder
			pl.model = m
		end

		-- ---- The step's things ----
		local sceneKey: string? = nil
		local scene: Folder? = nil
		local van: Model? = nil
		local towBar: BasePart? = nil
		local truck: Model? = nil
		local water: BasePart? = nil
		local flames: { PointLight } = {}
		local guests: { any } = {}
		local towTrail: { { t: number, cf: CFrame } } = {}
		local function clearScene()
			if scene then
				scene:Destroy()
			end
			scene, van, towBar, truck, water = nil, nil, nil, nil, nil
			flames, guests = {}, {}
			towTrail = {}
			CityStreets.MERIDIAN.blocked = nil
		end
		-- What the step under way (or the mission offered) wants in the world, as a key: rebuilt
		-- when it changes.
		local function sceneNow(): string
			local q, s = current(progress)
			if not q then
				return ""
			end
			local on = q.steps[s] ~= nil and q.steps[s].timed ~= nil and legOn(q.id)
			return `{q.id}:{s}:{if on then "on" else "off"}`
		end
		local function buildScene()
			clearScene()
			local q, s = current(progress)
			if not q then
				return
			end
			local f = Instance.new("Folder")
			f.Name = "Scene"
			f.Parent = things
			scene = f
			local st = q.steps[s]
			local on = st ~= nil and st.timed ~= nil and legOn(q.id)
			-- Chapter 2: the clues, Mei's van (where the Kings left it, or towed), the roadblocks.
			if q.id == "story2a" and st and st.clue then
				clue(f, st.clue, c2.clues[st.clue])
			end
			local vanParked = (q.id == "story2a" and st ~= nil and st.van) or (q.id == "story2b" and not on and s <= 1)
			if vanParked or (q.id == "story2b" and on) then
				local m = kingsCar(f, "camper", "#c62828")
				if m then
					-- (No Kings glow under Mei's own van.)
					for _, d in m:GetDescendants() do
						if d:IsA("PointLight") or d:IsA("SurfaceLight") or d:IsA("SpotLight") then
							d.Enabled = false
						end
						if d:IsA("BasePart") and d.Name == "Underglow" then
							d.Transparency = 1
						end
					end
					local v = c2.van
					local fx, fz = math.sin(v.yaw), math.cos(v.yaw)
					m:PivotTo(carCf(v.x, Metro.Y, v.z, fx, fz))
					van = m
				end
				if q.id == "story2b" and on then
					towBar = part(f, { size = Vector3.new(0.3, 0.3, 4), cf = CFrame.new(0, -1000, 0), color = Color3.fromHex("#2b2f38"), material = Enum.Material.Metal, shadow = false })
				end
			end
			if q.id == "story2c" and st and st.roadblocks then
				local fare = c2.fares[st.roadblocks]
				local set: { [string]: boolean } = {}
				for _, b in fare.blocks do
					set[b.key] = true
					roadblock(f, b)
				end
				CityStreets.MERIDIAN.blocked = set
			end
			-- A car the step drives off down the streets (Chapter 3's truck to follow, Chapter 4's fire
			-- truck to beat and getaway car to chase): waiting where it starts, then off on the clock.
			local first = q.steps[1]
			if first and first.driver and s <= 1 then
				local D = StoryData.DRIVERS[first.driver]
				truck = kingsCar(f, D.car, D.color)
				if truck then
					if not D.kings then
						-- (Reyes's own fire truck: no Kings glow under it.)
						for _, d in truck:GetDescendants() do
							if d:IsA("PointLight") or d:IsA("SurfaceLight") or d:IsA("SpotLight") then
								d.Enabled = false
							end
							if d:IsA("BasePart") and d.Name == "Underglow" then
								d.Transparency = 1
							end
						end
					end
					local x, y, z, dx, dz = StoryData.driverAt(first.driver, 0)
					truck:PivotTo(carCf(x, y, z, dx, dz))
				end
			end
			-- Chapter 4: the hotel on fire (smoke once the getaway's begun), the three in the smoke.
			if q.id == "story4a" or q.id == "story4b" or q.id == "story4c" then
				flames = hotelFire(f, c4.hotel, q.id == "story4c")
			end
			if q.id == "story4b" and s >= 1 and s <= #q.steps then
				local QuestFolk = require(script.Parent.QuestFolk) :: any
				for k = s, #c4.people do
					local p = c4.people[k]
					local look = Quests.LOOKS[`guest{k}`]
					if look then
						local m = Instance.new("Model")
						m.Name = `guest{k}`
						m.Parent = f
						local fk = QuestFolk.build(`story:guest{k}`, look, CFrame.new(p.x, p.y, p.z) * CFrame.Angles(0, p.yaw, 0), m)
						fk.waving = true
						table.insert(guests, fk)
						-- (Smoke round their feet.)
						local puff = part(f, { size = Vector3.new(2, 1, 2), cf = CFrame.new(p.x, p.y + 0.5, p.z), transparency = 1, shadow = false })
						local sm = Instance.new("Smoke")
						sm.Color = Color3.fromHex("#5a5f66")
						sm.Opacity = 0.15
						sm.RiseVelocity = 3
						sm.Size = 4
						sm.Parent = puff
					end
				end
			end
			if q.id == "story3c" and st and st.page then
				ledgerPage(f, c3.pages[st.page].at)
			end
			if q.id == "story3d" and on then
				water = floodWater(f)
			end
		end

		local wasOn = false -- (a mission was under way at the last read)
		local function read()
			progress = progressNow()
			for _, pl in placed do
				if pl.mark and pl.folk then
					local q = missionAt(pl.spot, progress)
					local s = q and progress[q.id] or 0
					local give = q ~= nil and (s == 0 or s > #q.steps)
					-- (No "?" over a rival you're racing: they're beside you in the box, play-test 3.)
					pl.mark.Text = if give then "⭐" elseif q and not q.race then "?" else ""
					pl.mark.TextColor3 = Color3.fromHex(if give then StoryData.STAR else "#cfd8dc")
					pl.folk.waving = give
				end
			end
			-- The things in the world first (the roadblocks shut streets the GPS then goes round).
			local key = sceneNow()
			if key ~= sceneKey then
				sceneKey = key
				local ok, err = pcall(buildScene)
				if not ok then
					warn("Story: scene:", err)
				end
				gpsKey = "(again)"
			end
			-- The GPS: the mission under way, or the giver GO asked for (till they're reached).
			local gk, x, z, name, icon = wantNow(progress)
			-- (A mission just finished: straight on to the next one's giver, as its last line says.)
			if not gk and wasOn and not guideTo then
				local nq = StoryData.next(progress)
				guideTo = nq and nq.id
			end
			wasOn = gk ~= nil
			if gk then
				guideTo = nil
				setGps(gk, x, z, name, icon)
			elseif guideTo then
				local q = Quests.byId[guideTo]
				if q and (progress[q.id] or 0) == 0 then
					local gx, gz, gname = surface(q.giver.x, q.giver.y, q.giver.z, q.giver.name)
					setGps(`story:{q.id}:giver`, gx, gz, gname, "⭐")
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
		local wasUnder = false
		-- The lift's floor list stars the floor a step wants you on (Steele's roof): client/Lifts.
		pcall(function()
			(require(script.Parent.Lifts) :: any).wantAt = function(x: number, y: number, z: number): boolean
				local q, s = current(progress)
				local st = q and q.steps[s]
				return st ~= nil and st.band ~= nil and y >= st.band[1] - 2 and y <= st.band[2] and near(x, z, st.x, st.z, 80)
			end
		end)
		-- On foot by the giver of a mission that starts in your car: they say so, once each visit.
		local told = false
		task.spawn(function()
			while true do
				task.wait(0.5)
				local q = StoryData.next(progress)
				local character = player.Character
				local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
				local by = q ~= nil and q.driving and (progress[q.id] or 0) == 0 and hrp ~= nil and near(hrp.Position.X, hrp.Position.Z, q.giver.x, q.giver.z, (q.giver.reach or Quests.REACH) + 4)
				if by and not told and player:GetAttribute("Driving") ~= true then
					told = true
					StoryTalk.play({ { who = q.giver.cast, line = "Get in your car first, then pull up by me!" } })
				elseif not by then
					told = false
				end
			end
		end)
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
			local q, s = current(progress)
			local st = q and q.steps[s]
			local now = workspace:GetServerTimeNow()
			-- The Kings on your tail while a chase step's clock runs (in your car).
			local tail = st ~= nil and st.chase == true and legOn(q.id) and player:GetAttribute("Driving") == true
			chase(tail, if tail then hrp else nil, dt)
			-- Mei's van on its tow bar, following your car's path a car's length behind.
			if van and towBar and hrp then
				local t = os.clock()
				local road = onRoad(hrp)
				table.insert(towTrail, { t = t, cf = road })
				while #towTrail > 2 and t - towTrail[1].t > 3 do
					table.remove(towTrail, 1)
				end
				-- (The point on your path 13 studs back.)
				local back, prev = 0, road.Position
				local at = road
				for i = #towTrail, 1, -1 do
					local p = towTrail[i].cf.Position
					back += (p - prev).Magnitude
					prev = p
					at = towTrail[i].cf
					if back >= 13 then
						break
					end
				end
				if back < 13 then
					at = road * CFrame.new(0, 0, 13)
				end
				local fwd = (road.Position - at.Position) * Vector3.new(1, 0, 1)
				if fwd.Magnitude < 0.5 then
					fwd = at.LookVector * Vector3.new(1, 0, 1)
				end
				local p = at.Position
				local stand = carCf(p.X, p.Y, p.Z, fwd.Unit.X, fwd.Unit.Z)
				van:PivotTo(stand)
				Wheels.roll(van, nil, stand, dt)
				fadeNearCamera(van)
				local a = road.Position + Vector3.new(0, 1.2, 0) - fwd.Unit * 5
				local b = p + Vector3.new(0, 1.2, 0) + fwd.Unit * 6
				towBar.Size = Vector3.new(0.3, 0.3, math.max(0.5, (a - b).Magnitude))
				towBar.CFrame = CFrame.lookAt((a + b) / 2, a)
			end
			-- The step's car off down the streets on its clock.
			if truck and q and st and st.driver and s == 1 then
				local ends = legEnds(q.id)
				if ends and ends > now then
					local t = st.timed - (ends - now)
					local x, y, z, dx, dz = StoryData.driverAt(st.driver, t)
					local stand = carCf(x, y, z, dx, dz)
					truck:PivotTo(stand)
					Wheels.roll(truck, nil, stand, dt)
				end
			end
			-- The fire's glow flickering; the three in the smoke waving.
			for k, l in flames do
				l.Brightness = 1.3 + 0.5 * math.sin(now * 9 + k * 1.7) * math.sin(now * 3.1 + k)
			end
			if #guests > 0 then
				local QuestFolk = require(script.Parent.QuestFolk) :: any
				local character = player.Character
				local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
				for _, g in guests do
					QuestFolk.update(g, now, if hrp then hrp.Position else nil)
				end
			end
			-- The water rising in the tunnels while the flood's clock runs.
			if water and q and st and st.timed then
				local ends = legEnds(q.id)
				if ends then
					local f = math.clamp(1 - (ends - now) / st.timed, 0, 1)
					local y = Sewer.FLOOR - 1 + f * 4.2
					local c = water.CFrame
					water.CFrame = CFrame.new(c.Position.X, y, c.Position.Z) * c.Rotation
				end
			end
			wait -= dt
			if wait > 0 or not eye then
				return
			end
			wait = 0.5
			-- (Down into the tunnels, or back up: the GPS changes.)
			local under = hrp ~= nil and hrp.Position.Y < Metro.Y - 20
			if under ~= wasUnder then
				wasUnder = under
				gpsKey = "(again)"
				read()
			end
			local built = false
			for _, pl in placed do
				local want = shows(pl.spot, progress) and Vector2.new(pl.at.X - eye.X, pl.at.Z - eye.Z).Magnitude < DRAW
				if want and not pl.model then
					build(pl)
					built = true
				elseif not want and pl.model then
					pl.model:Destroy()
					pl.model, pl.folk, pl.mark = nil, nil, nil
				end
			end
			-- (A timed step whose clock ran out: its things go back.)
			if sceneNow() ~= sceneKey then
				built = true
			end
			if built then
				read()
			end
		end)
	end)
end

-- (tools/emulate/story.luau, storyscene.luau.)
Story._kerbStop = kerbStop
Story._scene = { clue = clue, ledgerPage = ledgerPage, roadblock = roadblock, floodWater = floodWater, carCf = carCf, kingsCar = kingsCar, hotelFire = hotelFire }

return Story
