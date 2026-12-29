--!strict
-- What the stops of the night at the Velora Motor Museum all use (client/MotorNight and its Motor…
-- files): pieces built in the block's frame and moved by their tags, a face for the talk card, where the
-- player is in the block, a word over the screen's foot.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local M = require(Shared:WaitForChild("MotorMuseum")) :: any
local Halls = require(Shared:WaitForChild("MotorHalls")) :: any
local AnimalMeshes = require(script.Parent.AnimalMeshes) :: any
local Farmland = require(script.Parent.Farmland) :: any
local MotorMuseum = require(script.Parent.MotorMuseum) :: any
local RacewayHud = require(script.Parent.RacewayHud) :: any
local SandKit = require(script.Parent.SandKit) :: any
local StoryTalk = nil :: any
local Ui = require(script.Parent.Ui) :: any

local MotorKit = {}

export type Tagged = { part: BasePart, rest: CFrame, p: any }
export type Set = { model: Model, tags: { [string]: { Tagged } } }

function MotorKit.frame(): CFrame
	return MotorMuseum.frame or CFrame.identity
end

-- Pieces (shared/MotorHalls' shape) as a model, their parts by tag. at: where their own frame is in the
-- block's (nil: they're in the block's).
function MotorKit.build(name: string, list: { any }, at: CFrame?): Set
	local m = Instance.new("Model")
	m.Name = name
	local frame = MotorKit.frame() * (at or CFrame.identity)
	local set: Set = { model = m, tags = {} }
	for _, p in list do
		local part: BasePart, cf: CFrame = Farmland.make(p, frame)
		if p.tag then
			local tag = set.tags[p.tag] or {}
			set.tags[p.tag] = tag
			table.insert(tag, { part = part, rest = frame:ToObjectSpace(cf), p = p })
		end
		part.Parent = m
	end
	m.Parent = MotorMuseum.root or workspace
	return set
end

-- What's to be moved this frame, all together at the end of it.
local parts: { BasePart }, cfs: { CFrame } = {}, {}
-- Every part of a tag, as if its frame stood at `at` in the block.
function MotorKit.put(tag: { Tagged }?, at: CFrame)
	if not tag then
		return
	end
	local frame = MotorKit.frame() * at
	for _, x in tag do
		table.insert(parts, x.part)
		table.insert(cfs, frame * x.rest * AnimalMeshes.turnOf(x.p))
	end
end
function MotorKit.putPart(part: BasePart, cf: CFrame)
	table.insert(parts, part)
	table.insert(cfs, cf)
end
function MotorKit.flush()
	if #parts > 0 then
		workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		parts, cfs = {}, {}
	end
end
-- A tag's look: its colour, how see-through, whether it's solid.
function MotorKit.paint(tag: { Tagged }?, colour: Color3?, t: number?, solid: boolean?)
	for _, x in tag or {} do
		if colour and x.part.Color ~= colour then
			x.part.Color = colour
		end
		if t and x.part.Transparency ~= t then
			x.part.Transparency = t
		end
		if solid ~= nil and x.part.CanCollide ~= solid then
			x.part.CanCollide = solid
		end
	end
end
-- One of the museum's own parts' tags ("inside/pip"), hidden (and walked through) or as it was.
function MotorKit.hide(tag: string, hidden: boolean)
	for _, x in MotorMuseum.tagged[tag] or {} do
		x.part.Transparency = if hidden then 1 else x.p.t or 0
		x.part.CanCollide = not hidden and x.p.solid == true
		for _, c in x.part:GetChildren() do
			if c:IsA("SurfaceGui") then
				c.Enabled = not hidden
			end
		end
	end
end

-- Where a world point is in the block: a, y over the halls' floor, l.
function MotorKit.at(p: Vector3): Vector3
	local q = MotorKit.frame():PointToObjectSpace(p)
	return Vector3.new(q.X, q.Y - M.F, q.Z)
end
-- A spot to put the player: block (a, l), y over the halls' floor, looking (da, dl).
function MotorKit.spot(a: number, y: number, l: number, da: number, dl: number): any
	local x, z = M.toWorld(a, l)
	local fx, fz = M.toWorld(a + da, l + dl)
	return { x = x, y = M.worldY(M.F + y) + 0.1, z = z, yaw = math.atan2(-(fx - x), -(fz - z)) }
end
function MotorKit.prompt(set: Set, name: string, a: number, y: number, l: number, action: string, object: string, reach: number?, hold: number?): ProximityPrompt
	local p = (MotorKit.frame() * CFrame.new(a, M.F + y, l)).Position
	return SandKit.prompt(SandKit.anchor(set.model, name, p.X, p.Y, p.Z), action, object, reach or 10, hold)
end

function MotorKit.say(who: string, line: string, done: (() -> ())?)
	-- (The talk card draws its faces with this file: asked for only once somebody talks.)
	StoryTalk = StoryTalk or require(script.Parent.StoryTalk)
	StoryTalk.play({ { who = who, line = line } }, done)
end

-- One of them for the talk card (client/StoryTalk.portrait), its parts in a WorldModel, and for
-- a big one a block the size of the part to show (cast.box: x, y, z, w, h, d), not in the picture.
function MotorKit.face(cast: any): (WorldModel, Model?)
	local world = Instance.new("WorldModel")
	local list: { any } = {}
	Halls.model(list, cast.model, 0, 0, 0, { groups = cast.groups, shadow = false })
	for _, p in list do
		(Farmland.make(p, CFrame.identity) :: BasePart).Parent = world
	end
	local b = cast.box
	if b then
		local m = Instance.new("Model")
		local part = Instance.new("Part")
		part.Size = Vector3.new(b[4], b[5], b[6])
		part.CFrame = CFrame.new(b[1], b[2], b[3])
		part.Parent = m
		return world, m
	end
	return world, nil
end

-- ---- A line over the screen's foot --------------------------------------------------------------------

-- What to do now, and how it's going, in one short line (32 letters fit; a longer language's takes two);
-- nil takes it away.
local word: TextLabel? = nil
local tint = ""
function MotorKit.word(text: string?, colour: string?)
	if not text then
		if word then
			word:Destroy()
			word = nil
			RacewayHud.layout()
		end
		return
	end
	local fresh = not word or not word.Parent
	if fresh then
		local hud = SandKit.hud()
		if not hud then
			return
		end
		word = Ui.text({ Name = "MotorWord", Text = "", TextSize = 28, Stroke = 3, TextWrapped = true, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 118), Size = UDim2.fromOffset(560, 40), AutomaticSize = Enum.AutomaticSize.Y, Parent = hud })
		RacewayHud.layout()
	end
	local w = word :: TextLabel
	if w.Text ~= text then
		Ui.setText(w, text)
	end
	local c = colour or "#ffffff"
	if tint ~= c or fresh then
		tint = c
		Ui.setColor(w, Color3.fromHex(c))
	end
end

-- Eases x towards `to`: k of the way each second's worth.
function MotorKit.ease(x: number, to: number, k: number, dt: number): number
	return x + (to - x) * (1 - math.exp(-k * dt))
end
function MotorKit.smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

return MotorKit
