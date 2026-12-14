--!strict
-- City windows up close (shared/Facades): real 3D glazing on the tower faces round the camera in
-- Meridian City and Downtown Highvale, and the flat window picture everywhere else.
--
-- Facades.dress puts the window picture on a tower's sides, fitted to the same whole-window grid
-- the glazing uses, and tags the tower "Facade". Every tagged tower in the world (client/Horizon's
-- Meridian towers, client/Farmland's Highvale ones while they're drawn) is watched here: a few
-- times a second the faces turned towards the camera and near it are cut into chunks of windows
-- (shared/Facades.chunk), the nearest MAX of them within REACH are built, nearest first and a
-- little each frame, and any that fall out of reach are dropped at once. So only the windows round
-- the player ever hold their detail, and a whole skyline costs no more than one street.
--
-- A chunk that would stand inside another tower (where a podium or wing meets a face) isn't built.
-- While the camera or the player is inside a tower (its walk-in floors, shared/Floors), none of that
-- tower's chunks are drawn, so the view out is clear.
--
-- After dark about half the rooms glow (Neon, warm or cool white, the web's lit windows), with
-- their blinds lit through; the same rooms every night.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Shape = require(Shared:WaitForChild("Facades")) :: any
local Pictures = require(Shared:WaitForChild("Pictures")) :: any
local Game = Shared:WaitForChild("Game")
local clock = require(Game:WaitForChild("clock")) :: any
local ClockShift = require(script.Parent.ClockShift)

local Facades = {}

local TAG = "Facade"
-- Chunks are built within REACH studs of the camera and kept until OUT; at most MAX at once.
local REACH, OUT, MAX = 210, 245, 64
-- Phones and low graphics settings: fewer, closer.
local REACH_LOW, OUT_LOW, MAX_LOW = 140, 170, 26
-- How often the wanted chunks are worked out (seconds), and how long of each frame may go on
-- building them.
local EVERY = 0.2
local BUDGET = 0.002

local SIDES = { Enum.NormalId.Front, Enum.NormalId.Back, Enum.NormalId.Left, Enum.NormalId.Right }

type Chunk = { model: Model, lights: { { part: BasePart, day: Color3, mat: Enum.Material, glow: Color3 } } }
type FaceRec = {
	part: BasePart,
	frame: CFrame, -- the face's foot in its middle, x across, y up, z out
	f: any, -- shared/Facades.Face
	built: { [number]: Chunk },
	hidden: { [number]: boolean },
}
type Entry = { part: BasePart, faces: { FaceRec }, radius: number }

local entries: { [BasePart]: Entry } = {}
local night = false

-- ---- The window picture -------------------------------------------------------------------------

export type Dressed = { face: Enum.NormalId, texture: Texture?, across: number, cu: number, cv: number }

-- Puts `picture` (Catalog.TEXTURES tower: { image, name }) on part's four sides, tinted colour, tiled
-- to whole windows Facades.CELL or so a side, and tags it for the windows up close. seed tells its
-- building apart (its style). Returns each side's grid (and texture), for lit-window pictures.
function Facades.dress(part: BasePart, picture: any, colour: Color3, seed: number): { Dressed }
	local out: { Dressed } = {}
	local has = picture and picture.image ~= 0
	for _, face in SIDES do
		local across = if face == Enum.NormalId.Left or face == Enum.NormalId.Right then part.Size.Z else part.Size.X
		local _, cu = Shape.fit(across)
		local _, cv = Shape.fit(part.Size.Y)
		local tex: Texture? = nil
		if has then
			local t = Instance.new("Texture")
			t.Face = face
			Pictures.set(t, "Texture", picture.image)
			-- (Whole windows across and floors up: the tile starts at a corner and ends at the other.)
			t.StudsPerTileU = cu * Shape.TILE_U
			t.StudsPerTileV = cv * Shape.TILE_V
			t.Color3 = colour
			t:SetAttribute("Image", picture.name)
			t.Parent = part
			tex = t
		end
		table.insert(out, { face = face, texture = tex, across = across, cu = cu, cv = cv })
	end
	part:SetAttribute("FacadeSeed", seed)
	part:SetAttribute("FacadeWall", colour:ToHex())
	part:AddTag(TAG)
	return out
end

-- ---- Watching the towers ------------------------------------------------------------------------

local function faceFrame(part: BasePart, face: Enum.NormalId): (CFrame, number)
	local n = part.CFrame:VectorToWorldSpace(Vector3.fromNormalId(face))
	local s = part.Size
	local half = if face == Enum.NormalId.Left or face == Enum.NormalId.Right then s.X / 2 else s.Z / 2
	local across = if face == Enum.NormalId.Left or face == Enum.NormalId.Right then s.Z else s.X
	local foot = part.Position + n * half - Vector3.yAxis * s.Y / 2
	local up = Vector3.yAxis
	return CFrame.fromMatrix(foot, up:Cross(n), up, n), across
end

local function dropFace(fr: FaceRec, key: number?)
	if key then
		local c = fr.built[key]
		if c then
			c.model:Destroy()
			fr.built[key] = nil
		end
		return
	end
	for k, c in fr.built do
		c.model:Destroy()
		fr.built[k] = nil
	end
end

local function add(inst: Instance)
	if not inst:IsA("BasePart") or entries[inst] then
		return
	end
	local part = inst :: BasePart
	local seed = part:GetAttribute("FacadeSeed")
	local wall = part:GetAttribute("FacadeWall")
	seed = if type(seed) == "number" then seed else math.floor(part.Position.X + part.Position.Z * 3)
	wall = if type(wall) == "string" then "#" .. wall else "#" .. part.Color:ToHex()
	local style = Shape.style(seed)
	local e: Entry = { part = part, faces = {}, radius = part.Size.Magnitude / 2 }
	for k, face in SIDES do
		local frame, across = faceFrame(part, face)
		local f = Shape.face(across, part.Size.Y, wall, seed * 4 + k, style)
		table.insert(e.faces, { part = part, frame = frame, f = f, built = {}, hidden = {} })
	end
	entries[part] = e
end

local function remove(inst: Instance)
	local e = entries[inst :: any]
	if not e then
		return
	end
	for _, fr in e.faces do
		dropFace(fr)
	end
	entries[inst :: any] = nil
end

-- ---- Building ---------------------------------------------------------------------------------

local template = Instance.new("Part")
template.Anchored = true
template.CanCollide = false
template.CanQuery = false
template.CanTouch = false
template.CastShadow = false
template.TopSurface = Enum.SurfaceType.Smooth
template.BottomSurface = Enum.SurfaceType.Smooth
template.Material = Enum.Material.SmoothPlastic

local colours: { [string]: Color3 } = {}
local function colour(hex: string): Color3
	local c = colours[hex]
	if not c then
		c = Color3.fromHex(hex)
		colours[hex] = c
	end
	return c
end

local function material(name: string?): Enum.Material
	if name == "Metal" then
		return Enum.Material.Metal
	elseif name == "Concrete" then
		return Enum.Material.Concrete
	elseif name == "Fabric" then
		return Enum.Material.Fabric
	end
	return Enum.Material.SmoothPlastic
end

local function light(l: { part: BasePart, day: Color3, mat: Enum.Material, glow: Color3 }, on: boolean)
	if on then
		l.part.Color = l.glow
		l.part.Material = Enum.Material.Neon
	else
		l.part.Color = l.day
		l.part.Material = l.mat
	end
end

local folder: Folder? = nil

local function build(fr: FaceRec, ci: number, cj: number): Chunk
	local model = Instance.new("Model")
	model.Name = "Windows"
	local lights = {}
	for _, p in Shape.chunk(fr.f, ci, cj) do
		local part = template:Clone()
		part.Name = p.n
		part.Size = Vector3.new(p.w, p.h, p.d)
		part.CFrame = fr.frame * CFrame.new(p.x, p.y, p.z)
		part.Color = colour(p.c)
		part.Material = material(p.m)
		if p.t then
			part.Transparency = p.t
		end
		if p.r then
			part.Reflectance = p.r
		end
		if p.shadow then
			part.CastShadow = true
		end
		if p.lit then
			local l = { part = part :: BasePart, day = part.Color, mat = part.Material, glow = colour(p.lit) }
			table.insert(lights, l)
			if night then
				light(l, true)
			end
		end
		part.Parent = model
	end
	model.Parent = folder
	return { model = model, lights = lights }
end

local function inside(part: BasePart, at: Vector3, margin: number): boolean
	local q = part.CFrame:PointToObjectSpace(at)
	local s = part.Size
	return math.abs(q.X) < s.X / 2 + margin and math.abs(q.Y) < s.Y / 2 + margin and math.abs(q.Z) < s.Z / 2 + margin
end

local function lowGraphics(): boolean
	local ok, level = pcall(function()
		return UserSettings():GetService("UserGameSettings").SavedQualityLevel
	end)
	local low = ok and level ~= Enum.SavedQualitySetting.Automatic and level.Value <= 4
	return low or (UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled)
end

type Want = { fr: FaceRec, key: number, ci: number, cj: number, d: number }

-- What should be built now, nearest first (at most max of them).
local function wanted(eye: Vector3, body: Vector3?, reach: number, out: number, max: number): { Want }
	local list: { Want } = {}
	local near: { BasePart } = {}
	for part, e in entries do
		if (part.Position - eye).Magnitude - e.radius < out then
			table.insert(near, part)
		else
			for _, fr in e.faces do
				if next(fr.built) then
					dropFace(fr)
				end
			end
		end
	end
	local C = Shape.CHUNK
	for _, part in near do
		local e = entries[part]
		-- (Someone in its walk-in floors: the view out must be clear.)
		local within = inside(part, eye, 0.5) or (body ~= nil and inside(part, body, 0.5))
		for _, fr in e.faces do
			local f = fr.f
			local p = fr.frame:PointToObjectSpace(eye)
			if within or p.Z < -1 then
				if next(fr.built) then
					dropFace(fr)
				end
				continue
			end
			local cw, ch = C * f.cu, C * f.cv
			local nci, ncj = Shape.chunks(f)
			local ci0 = math.max(0, math.floor((p.X + f.w / 2 - out) / cw))
			local ci1 = math.min(nci - 1, math.floor((p.X + f.w / 2 + out) / cw))
			local cj0 = math.max(0, math.floor((p.Y - out) / ch))
			local cj1 = math.min(ncj - 1, math.floor((p.Y + out) / ch))
			for ci = ci0, ci1 do
				for cj = cj0, cj1 do
					local x0, x1, y0, y1 = Shape.rect(f, ci, cj)
					local dx = math.max(0, x0 - p.X, p.X - x1)
					local dy = math.max(0, y0 - p.Y, p.Y - y1)
					local d = math.sqrt(dx * dx + dy * dy + p.Z * p.Z)
					local key = ci * 4096 + cj
					local keep = if fr.built[key] then d < out else d < reach
					if not keep then
						continue
					end
					local hid = fr.hidden[key]
					if hid == nil then
						-- Inside another tower (a podium, a wing)? Then it'd never be seen.
						local probe = fr.frame * Vector3.new((x0 + x1) / 2, (y0 + y1) / 2, 2.5)
						hid = false
						for _, other in near do
							if other ~= part and inside(other, probe, 0) then
								hid = true
								break
							end
						end
						fr.hidden[key] = hid
					end
					if not hid then
						table.insert(list, { fr = fr, key = key, ci = ci, cj = cj, d = d })
					end
				end
			end
		end
	end
	table.sort(list, function(a, b)
		return a.d < b.d
	end)
	for i = #list, max + 1, -1 do
		list[i] = nil
	end
	return list
end

function Facades.start()
	for _, inst in CollectionService:GetTagged(TAG) do
		add(inst)
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(add)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(remove)
	local f = Instance.new("Folder")
	f.Name = "Facades"
	f.Parent = workspace
	folder = f

	local queue: { Want } = {}
	local wait = 0
	RunService.RenderStepped:Connect(function(dt)
		wait -= dt
		if wait <= 0 then
			wait = EVERY
			local cam = workspace.CurrentCamera
			if not cam then
				return
			end
			-- Night: half the rooms lit (as client/WindowLights does the town's windows).
			local now = clock.nightAmount(clock.dayPhase(ClockShift.now())) > 0.5
			if now ~= night then
				night = now
				for _, e in entries do
					for _, fr in e.faces do
						for _, c in fr.built do
							for _, l in c.lights do
								light(l, night)
							end
						end
					end
				end
			end
			local character = Players.LocalPlayer and Players.LocalPlayer.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local low = lowGraphics()
			local want = wanted(cam.CFrame.Position, if root then root.Position else nil, if low then REACH_LOW else REACH, if low then OUT_LOW else OUT, if low then MAX_LOW else MAX)
			-- Drop what's no longer wanted; queue what's missing, nearest first.
			local keep: { [FaceRec]: { [number]: boolean } } = {}
			table.clear(queue)
			for _, w in want do
				keep[w.fr] = keep[w.fr] or {}
				keep[w.fr][w.key] = true
				if not w.fr.built[w.key] then
					table.insert(queue, w)
				end
			end
			for _, e in entries do
				for _, fr in e.faces do
					if next(fr.built) then
						local k = keep[fr]
						for key in fr.built do
							if not (k and k[key]) then
								dropFace(fr, key)
							end
						end
					end
				end
			end
		end
		-- Build a little each frame.
		local start = os.clock()
		while #queue > 0 and os.clock() - start < BUDGET do
			local w = table.remove(queue, 1) :: Want
			local e = entries[w.fr.part]
			if e and table.find(e.faces, w.fr) and not w.fr.built[w.key] then
				w.fr.built[w.key] = build(w.fr, w.ci, w.cj)
			end
		end
	end)
end

return Facades
