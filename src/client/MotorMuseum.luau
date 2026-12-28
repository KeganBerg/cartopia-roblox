--!strict
-- The Velora Motor Museum on this player's screen (shared/MotorMuseum is its plan, shared/MotorHalls its
-- pieces). Built on this client only:
--
--   - from across the city: its shape; within a few hundred studs what's on its walls, then what's in its
--     halls, a few hundred parts a frame; the small stuff only close, and not on phones or low graphics;
--   - the sixteen exhibits where they stand today (they move about every midnight, UTC), a seat to sit in
--     in each open one;
--   - Marge on the ticket desk (Talk), visitors by day, the clock over the doors keeping the city's time,
--     the Hall of Lights' shadow pieces turning on their tables.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local M = require(Shared:WaitForChild("MotorMuseum")) :: any
local Halls = require(Shared:WaitForChild("MotorHalls")) :: any
local Quests = require(Shared:WaitForChild("SideQuests")) :: any
local clock = require(Shared:WaitForChild("Game"):WaitForChild("clock")) :: any
local AnimalMeshes = require(script.Parent.AnimalMeshes) :: any
local Detail = require(script.Parent.Detail) :: any
local Farmland = require(script.Parent.Farmland) :: any
local InsidePeople = require(script.Parent.InsidePeople) :: any
local QuestFolk = require(script.Parent.QuestFolk) :: any
local SandKit = require(script.Parent.SandKit) :: any
local StoryTalk = require(script.Parent.StoryTalk) :: any
local StreetClocks = require(script.Parent.StreetClocks) :: any

local MotorMuseum = {}

local BUDGET = 220 -- parts built a frame
local FAR = 2600 -- its shape within this of the block's middle
local TURN = 0.12 -- the shadow pieces' turning (radians a second)
local TALK = 46 -- Marge moves while the camera's this near her

local player = Players.LocalPlayer

-- A part this (or client/MotorNight) moves: its piece, and its place at rest in the block's frame. Moved
-- to `rest * AnimalMeshes.turnOf(p)`: a mesh lies its own way round in its piece's box.
export type Tagged = { part: BasePart, rest: CFrame, p: any }

-- For client/MotorNight: the block's frame and the museum's model (nil until they're made), the parts
-- with a tag by "<lot>/<tag>", and two switches: `night`, it's night for this player (no visitors, no
-- Marge at her desk, whatever the hour), and `held`, something else is moving the shadow pieces.
MotorMuseum.frame = nil :: CFrame?
MotorMuseum.root = nil :: Model?
MotorMuseum.tagged = {} :: { [string]: { Tagged } }
MotorMuseum.night = false
MotorMuseum.held = false

function MotorMuseum.start()
	task.spawn(function()
		-- Only in the shared world (server/World sets its Reach).
		local world = workspace:WaitForChild("World", math.huge)
		while type(world:GetAttribute("Reach")) ~= "number" do
			task.wait(1)
		end
		local low = Detail.low()
		-- The block's frame: (a, y, l) in it is a piece's (u, y, v).
		local ox, oz = M.toWorld(0, 0)
		local frame = CFrame.new(ox, M.STREET_Y, oz) * CFrame.Angles(0, M.YAW, 0)
		local root = Instance.new("Model")
		root.Name = "VeloraMotorMuseum"
		root.Parent = workspace
		MotorMuseum.frame, MotorMuseum.root = frame, root

		-- Its pieces by tier, only while you're in reach of it (a few thousand of them to keep otherwise).
		local lists: { [string]: { any } }? = nil
		local function plan(): { [string]: { any } }
			local made: { [string]: { any } } = { far = {}, near = {}, inside = {}, fine = {} }
			for _, p in Halls.building() do
				if not (low and p.tier == "fine") then
					table.insert(made[p.tier], p)
				end
			end
			return made
		end

		-- The parts this moves, by their piece's tag, each with its place at rest in the block.
		local tagged = MotorMuseum.tagged
		local models: { [string]: Model } = {}
		local function build(name: string, list: { any })
			local m = Instance.new("Model")
			m.Name = name
			m.Parent = root
			models[name] = m
			task.spawn(function()
				for i, p in list do
					if models[name] ~= m then
						return
					end
					local part: BasePart, cf: CFrame = Farmland.make(p, frame)
					if p.tag then
						local tag = `{name}/{p.tag}`
						tagged[tag] = tagged[tag] or {}
						table.insert(tagged[tag], { part = part, rest = frame:ToObjectSpace(cf), p = p })
					end
					if p.sit then
						InsidePeople.seat(m, cf * CFrame.new(p.sit[1], p.sit[2], p.sit[3]), 13)
					end
					part.Parent = m
					if i % BUDGET == 0 then
						task.wait()
					end
				end
			end)
		end
		local function drop(name: string)
			local m = models[name]
			if m then
				models[name] = nil
				for tag in tagged do
					if string.sub(tag, 1, #name + 1) == name .. "/" then
						tagged[tag] = nil
					end
				end
				m:Destroy()
			end
		end

		-- Marge, and what she says next.
		local marge: any = nil
		local said = 0
		local function hire()
			local m = Instance.new("Model")
			m.Name = "Marge"
			m.Parent = root
			models.marge = m
			local at = frame * CFrame.new(M.MARGE.a, M.P + M.MARGE.y, M.MARGE.l)
			marge = QuestFolk.build("marge", Quests.LOOKS.marge, at, m)
			SandKit.nameTag(m, marge.head, "Marge")
			local desk = at * CFrame.new(0, 4, 5)
			SandKit.prompt(SandKit.anchor(m, "Talk", desk.X, desk.Y, desk.Z), "Talk", "Marge", 10).Triggered:Connect(function()
				if StoryTalk.showing() then
					return
				end
				said = said % #M.SAY + 1
				StoryTalk.play({ { who = "marge", line = M.SAY[said] } })
			end)
		end
		-- The visitors, who go home at dusk.
		local function open()
			local m = Instance.new("Model")
			m.Name = "Visitors"
			m.Parent = root
			models.visitors = m
			for i, r in M.visitors() do
				InsidePeople.fill(m, frame * CFrame.new(r.a, 0, r.l), r.spots, 1700 + i)
			end
		end

		local day: number? = nil
		local wait = 0
		RunService.Heartbeat:Connect(function(dt: number)
			local cam = workspace.CurrentCamera
			if not cam then
				return
			end
			local eye = cam.CFrame.Position
			wait -= dt
			if wait <= 0 then
				wait = 0.5
				local d = (eye - frame.Position).Magnitude
				local function show(name: string, on: boolean, make: () -> ())
					if on and not models[name] then
						make()
					elseif not on then
						drop(name)
					end
				end
				lists = if d < FAR then lists or plan() else nil
				for tier, reach in { far = FAR, near = M.NEAR, inside = M.INSIDE, fine = M.FINE } do
					local list = if lists then lists[tier] else {}
					show(tier, d < reach and #list > 0, function()
						build(tier, list)
					end)
				end
				local within = d < M.INSIDE
				local today = M.today(DateTime.now().UnixTimestampMillis / 1000)
				if day ~= today then
					drop("exhibits")
					day = today
				end
				show("exhibits", within, function()
					build("exhibits", Halls.exhibits(today))
				end)
				show("marge", within and not MotorMuseum.night, hire)
				if not models.marge then
					marge = nil
				end
				show("visitors", within and not MotorMuseum.night and not clock.isNight(DateTime.now().UnixTimestampMillis), open)
			end
			if not models.inside then
				return
			end
			-- Marge, the clock's hands and the shadow pieces, while someone's near enough to see them.
			local t = os.clock()
			local here = frame:PointToObjectSpace(eye)
			local desk = Vector3.new(M.MARGE.a, 4, M.MARGE.l)
			if marge and (here - desk).Magnitude < TALK then
				local character = player.Character
				local body = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
				QuestFolk.update(marge, t, if body then body.Position else eye)
			end
			local parts: { BasePart }, cfs: { CFrame } = {}, {}
			if here.Z > 60 and math.abs(here.X) < 60 then
				local h, m = StreetClocks.angles(Lighting.ClockTime)
				local middle = CFrame.new(M.CLOCK.a, M.CLOCK.y, M.CLOCK.l)
				for tag, angle in { hourhand = h, minutehand = m } do
					for _, x in tagged["inside/" .. tag] or {} do
						table.insert(parts, x.part)
						-- (Seen from inside, facing the doors, clockwise is the block's own way round.)
						local depth = x.rest.Z - M.CLOCK.l
						table.insert(cfs, frame * middle * CFrame.Angles(0, 0, math.rad(angle)) * CFrame.new(0, x.part.Size.Y * 0.42, depth))
					end
				end
			end
			if not MotorMuseum.held and M.hallAt(here.X, here.Z) == "lights" then
				for i, s in Halls.SCULPTURES do
					local spin = CFrame.new(s.a, 0, s.l) * CFrame.Angles(0, t * TURN * (if i == 2 then -1 else 1), 0) * CFrame.new(-s.a, 0, -s.l)
					for _, x in tagged[`inside/sculpture{i}`] or {} do
						table.insert(parts, x.part)
						table.insert(cfs, frame * spin * x.rest * AnimalMeshes.turnOf(x.p))
					end
				end
			end
			if #parts > 0 then
				workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
			end
		end)
	end)
end

return MotorMuseum
