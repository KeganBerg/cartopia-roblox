--!strict
-- Lava that runs: one smooth ribbon laid along a path, the melt sliding down it with its crust breaking up
-- and riding slower on top (pictures: tools/auratex/lava.mjs). Roblox has no flow maps of its own, so the
-- pictures themselves move, each stretch's starting where the one before it ends: no seam, no lap.
--   LavaFlow.ribbon   a path of points, moved and cooled by whoever made it (client/EruptionShow)
--   LavaFlow.sheet    a straight run over one part, going by itself (the forge: parts with a `flow`)
--   LavaFlow.shade    the soft dark where a wall meets a floor (a part with a `shade`)
-- Phones get melt and crust in one picture. Until the pictures are uploaded nothing's laid and the lava
-- stays as it was: see LavaFlow.ready.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ContentProvider = game:GetService("ContentProvider")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AuraTextures = require(Shared:WaitForChild("AuraTextures")) :: { [string]: { id: number } }
local Pictures = require(Shared:WaitForChild("Pictures")) :: any
local Detail = require(script.Parent:WaitForChild("Detail")) :: any

local LavaFlow = {}

LavaFlow.TILE = 30 -- studs of it a picture covers
LavaFlow.REACH = 420 -- how near a ribbon's stretches run (further off it's too small to see them move)

function LavaFlow.ready(): boolean
	for _, key in { "lavamelt", "lavaplates", "lavastream", "lavalake" } do
		local pic = AuraTextures[key]
		if not pic or pic.id == 0 then
			return false
		end
	end
	return true
end

-- Nothing flows till its pictures are really here: a Beam with its picture still on the way is drawn plain
-- white (Studio, 2027-01-01: the forge's channels, half a second as you walked in). The lava under it shows
-- as it always did meanwhile.
local loaded, loading = false, false
function LavaFlow.load()
	if loaded or loading or not LavaFlow.ready() then
		return
	end
	if not Pictures.onClient then
		loaded = true
		return
	end
	loading = true
	task.spawn(function()
		for try = 1, 20 do
			local left = 0
			for _, key in if Detail.low() then { "lavastream" } else { "lavamelt", "lavaplates", "lavastream" } do
				local id = AuraTextures[key].id
				local got = false
				if not Pictures.missing(id) then
					pcall(function()
						ContentProvider:PreloadAsync({ Pictures.content(id) } :: any, function(_: string, status: Enum.AssetFetchStatus)
							got = status == Enum.AssetFetchStatus.Success
						end)
					end)
				end
				left += if got then 0 else 1
			end
			if left == 0 then
				loaded = true
				return
			end
			task.wait(math.min(try, 5))
		end
		-- (They never came: the old lava stays, and the next place that flows asks again.)
		loading = false
	end)
end

type Layer = { key: string, pace: number, lift: number, glow: number, lit: number }
-- (The crust rides at three quarters of the melt's speed: the gap between them is what reads as flowing.)
local MELT: Layer = { key = "lavamelt", pace = 1, lift = 0, glow = 1.15, lit = 0 }
local PLATES: Layer = { key = "lavaplates", pace = 0.74, lift = 0.06, glow = 1, lit = 0.35 }
local BOTH: Layer = { key = "lavastream", pace = 0.85, lift = 0, glow = 1.1, lit = 0 }

local function beam(a: Attachment, b: Attachment, layer: Layer, width: number, tiles: number, parent: Instance): Beam
	local q = Instance.new("Beam")
	q.Name = "LavaFlow"
	q.Attachment0, q.Attachment1 = a, b
	q.FaceCamera = false
	q.Width0, q.Width1 = width, width
	q.TextureMode = Enum.TextureMode.Stretch
	q.TextureLength = tiles
	q.TextureSpeed = 0
	q.LightEmission = 0
	q.LightInfluence = layer.lit
	q.Brightness = layer.glow
	q.Color = ColorSequence.new(Color3.new(1, 1, 1))
	q.Transparency = NumberSequence.new(0)
	q.ZOffset = layer.lift
	Pictures.set(q, "Texture", AuraTextures[layer.key].id)
	q.Parent = parent
	return q
end

-- ---- A ribbon ------------------------------------------------------------------------------------------------

export type Point = { d: number, cf: CFrame } -- how far along, and where: looking the way it runs, its up up
export type Ribbon = { points: { Point }, ends: { Attachment }, beams: { { { beam: Beam, pace: number } } }, run: number, seen: { boolean }, tone: { number }, home: CFrame, part: number? }

-- An end of a stretch: along its X, wide along its Y (a Beam that doesn't face the camera; seen in Studio).
local LAY = CFrame.fromMatrix(Vector3.zero, Vector3.new(0, 0, -1), Vector3.new(1, 0, 0))

function LavaFlow.ribbon(points: { Point }, width: number, parent: BasePart, tile: number?): Ribbon
	local T = tile or LavaFlow.TILE
	local layers = if Detail.low() then { BOTH } else { MELT, PLATES }
	local ends, beams = {}, {}
	for i, p in points do
		local a = Instance.new("Attachment")
		a.Name = "LavaPoint"
		a.Parent = parent
		a.CFrame = parent.CFrame:ToObjectSpace(p.cf * LAY)
		ends[i] = a
	end
	for i = 1, #points - 1 do
		local a, b = points[i], points[i + 1]
		local chord = (b.cf.Position - a.cf.Position).Magnitude
		beams[i] = {}
		for n, layer in layers do
			local q = beam(ends[i], ends[i + 1], layer, width, (b.d - a.d) / T, parent)
			q.CurveSize0, q.CurveSize1 = chord / 3, chord / 3
			q.Segments = if a.cf.LookVector:Dot(b.cf.LookVector) > 0.999 then 3 else 10
			q.Enabled = false
			beams[i][n] = { beam = q, pace = layer.pace }
		end
	end
	return { points = points, ends = ends, beams = beams, run = 0, seen = {}, tone = {}, home = parent.CFrame, part = nil }
end

-- Moves it on by `by` studs, near `eye`.
function LavaFlow.run(r: Ribbon, by: number, eye: Vector3, tile: number?)
	local T = tile or LavaFlow.TILE
	r.run += by
	for i, row in r.beams do
		if r.seen[i] and (r.points[i].cf.Position - eye).Magnitude < LavaFlow.REACH then
			for _, q in row do
				q.beam:SetTextureOffset(((r.points[i].d - r.run * q.pace) / T) % 1)
			end
		end
	end
end

function LavaFlow.show(r: Ribbon, i: number, yes: boolean)
	local row = r.beams[i]
	yes = yes and loaded
	if row and r.seen[i] ~= yes then
		r.seen[i] = yes
		for _, q in row do
			q.beam.Enabled = yes
		end
	end
end

-- The stretch the front's on: only as far as `d`, at `cf` (nil: whole again).
function LavaFlow.grow(r: Ribbon, i: number, d: number?, cf: CFrame?, tile: number?)
	local row = r.beams[i]
	if not row or (d == nil and r.part ~= i) then
		return
	end
	local a, b = r.points[i], r.points[i + 1]
	local to, at = d or b.d, cf or b.cf
	r.part = if d then i else nil
	r.ends[i + 1].CFrame = r.home:ToObjectSpace(at * LAY)
	local chord = (at.Position - a.cf.Position).Magnitude
	for _, q in row do
		q.beam.TextureLength = (to - a.d) / (tile or LavaFlow.TILE)
		q.beam.CurveSize0, q.beam.CurveSize1 = chord / 3, chord / 3
	end
end

-- Cools a stretch: 0 as it comes, 1 black. (Its melt goes down to a dull red, then nothing but crust.)
local FRESH, DULL, DEAD = Color3.fromHex("#ffffff"), Color3.fromHex("#96645a"), Color3.fromHex("#241a19")
function LavaFlow.cool(r: Ribbon, i: number, cold: number)
	local k = math.floor(cold * 20 + 0.5) / 20
	local row = r.beams[i]
	if row and r.tone[i] ~= k then
		r.tone[i] = k
		local c = if k < 0.5 then FRESH:Lerp(DULL, k * 2) else DULL:Lerp(DEAD, k * 2 - 1)
		row[1].beam.Color = ColorSequence.new(c)
	end
end

-- ---- Runs over one part, by themselves ----------------------------------------------------------------------------

type Sheet = { on: boolean, clear: number, part: BasePart, beam: Beam, from: number, speed: number, tile: number }
local sheets: { Sheet } = {}
local going = false
local function go()
	if going then
		return
	end
	going = true
	local now = 0
	local c: RBXScriptConnection
	c = RunService.RenderStepped:Connect(function(dt: number)
		now += dt
		for i = #sheets, 1, -1 do
			local s = sheets[i]
			-- (Its room may have been cleared away since the last frame.)
			local ok, here = pcall(s.part.IsDescendantOf, s.part, workspace)
			if not (ok and here) then
				sheets[i] = sheets[#sheets]
				sheets[#sheets] = nil
			else
				-- (A fall that's shut off or let go: it comes and goes with its part.)
				local clear = s.part.Transparency
				if clear ~= s.clear then
					s.clear = clear
					s.beam.Transparency = NumberSequence.new(math.clamp((clear - 0.3) / 0.7, 0, 1))
				end
				local on = loaded and clear < 0.98
				if on ~= s.on then
					s.on = on
					s.beam.Enabled = on
				end
				s.beam:SetTextureOffset(((s.from - now * s.speed) / s.tile) % 1)
			end
		end
		if #sheets == 0 then
			c:Disconnect()
			going = false
		end
	end)
end

-- flow: { way: "u" | "v" | "down" (the part's own x, z or y), back: run the other way, from: how far along
-- it starts, speed, long: shorter than the part (where parts lap), wide }
export type Flow = { way: string, back: boolean?, from: number?, speed: number?, long: number?, wide: number? }
function LavaFlow.sheet(part: BasePart, f: Flow)
	if not LavaFlow.ready() then
		return
	end
	local z = part.Size
	local sign = if f.back then -1 else 1
	local long, wide, along, out, across
	if f.way == "u" then
		long, wide, along, out, across = z.X, z.Z, Vector3.xAxis * sign, Vector3.new(0, z.Y / 2, 0), Vector3.zAxis
	elseif f.way == "down" then
		-- (Down the face of a wall, on the room's side of it.)
		long, wide, along, out, across = z.Y, z.X, -Vector3.yAxis, Vector3.new(0, 0, -z.Z / 2), Vector3.xAxis
	else
		long, wide, along, out, across = z.Z, z.X, Vector3.zAxis * sign, Vector3.new(0, z.Y / 2, 0), Vector3.xAxis
	end
	long, wide = f.long or long, f.wide or wide
	out += out.Unit * 0.06
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.CFrame = CFrame.fromMatrix(out - along * long / 2, along, across)
	b.CFrame = CFrame.fromMatrix(out + along * long / 2, along, across)
	a.Name, b.Name = "FlowFrom", "FlowTo"
	a.Parent, b.Parent = part, part
	-- (A picture is as long as it's wide, within reason: a wide pit's plates aren't huge.)
	local tile = math.clamp(wide, 8, 34)
	local q = beam(a, b, BOTH, wide, long / tile, part)
	q.Segments = 2
	q.Enabled = false
	table.insert(sheets, { on = false, clear = -1, part = part, beam = q, from = f.from or 0, speed = f.speed or 3, tile = tile })
	LavaFlow.load()
	go()
end

-- The dark at the foot of a wall: along the part's own x, darkest down its middle, melting away at its ends.
function LavaFlow.shade(part: BasePart)
	local pic = AuraTextures.softshade
	if not pic or pic.id == 0 then
		return
	end
	local z = part.Size
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.CFrame = CFrame.fromMatrix(Vector3.new(-z.X / 2, 0, 0), Vector3.xAxis, Vector3.zAxis)
	b.CFrame = CFrame.fromMatrix(Vector3.new(z.X / 2, 0, 0), Vector3.xAxis, Vector3.zAxis)
	a.Name, b.Name = "ShadeFrom", "ShadeTo"
	a.Parent, b.Parent = part, part
	local q = Instance.new("Beam")
	q.Name = "SoftShade"
	q.Attachment0, q.Attachment1 = a, b
	q.FaceCamera = false
	q.Segments = 8
	q.Width0, q.Width1 = z.Z, z.Z
	q.LightInfluence, q.LightEmission = 0, 0
	q.TextureSpeed = 0
	q.Color = ColorSequence.new(Color3.new(1, 1, 1))
	q.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.14, 0), NumberSequenceKeypoint.new(0.86, 0), NumberSequenceKeypoint.new(1, 1) })
	Pictures.set(q, "Texture", pic.id)
	q.Parent = part
end

return LavaFlow
