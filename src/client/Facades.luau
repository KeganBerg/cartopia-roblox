--!strict
-- City windows up close (shared/Facades): real 3D glazing on the tower faces round the camera in
-- Velora City and Downtown Highvale, and the flat window picture everywhere else.
--
-- Facades.dress puts the window picture on a tower's sides, fitted to the same whole-window grid
-- the glazing uses, and tags the tower "Facade". Every tagged tower in the world (client/Horizon's
-- Velora towers, client/Farmland's Highvale ones while they're drawn) is watched here: a few
-- times a second the faces turned towards the camera and near it are cut into chunks of windows
-- (shared/Facades.chunk), the nearest MAX of them within REACH are built, nearest first and a
-- little each frame, and any that fall out of reach are dropped. So only the windows round
-- the player ever hold their detail, and a whole skyline costs no more than one street. Chunks
-- out of reach dissolve away (client/FadeIn) rather than vanishing.
--
-- A chunk that would stand inside another tower (where a podium or wing meets a face) isn't built.
-- While the camera or the player is inside a tower (its walk-in floors, shared/Floors), none of that
-- tower's chunks are drawn, so the view out is clear.
--
-- Each window opens on a real room (interior mapping: these towers can't be walked into), with its
-- walls, floor, ceiling and lamp in the wall's depth; the chunks nearest the player also get the
-- rooms' contents (shared/Facades.furnish: desks and cabinets, sofas, beds and TVs), built within
-- NEAR and dropped past NEAR_OUT, so only the rooms you could make out hold furniture.
--
-- After dark about half the rooms glow (Neon, warm or cool white, the web's lit windows), with
-- their blinds lit through; the same rooms every night, coming on one by one through the dusk.
-- They're the very windows the lit-window picture shows (shared/Facades.lit), and every face near
-- the camera wears that picture after dark (Facades.glowPicture; client/Horizon gives the
-- skyline's tall faces theirs from anywhere), so the windows built up close never change which
-- rooms are lit, and a building's lit windows don't stop where its real windows end. New chunks
-- come in with a short dissolve (client/FadeIn).

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Shape = require(Shared:WaitForChild("Facades")) :: any
local Pictures = require(Shared:WaitForChild("Pictures")) :: any
local Game = Shared:WaitForChild("Game")
local clock = require(Game:WaitForChild("clock")) :: any
local weather = require(Game:WaitForChild("weather")) :: any
local Catalog = require(Shared:WaitForChild("Models"):WaitForChild("Catalog")) :: any
local CityTextures = require(Shared:WaitForChild("CityTextures")) :: any
local ClockShift = require(script.Parent.ClockShift)
local Detail = require(script.Parent.Detail)
local FadeIn = require(script.Parent.FadeIn)

local Facades = {}

local TAG = "Facade"
-- Chunks are built within REACH studs of the camera and kept until OUT; at most MAX at once.
local REACH, OUT, MAX = 210, 245, 64
-- Phones and low graphics settings: fewer, closer.
local REACH_LOW, OUT_LOW, MAX_LOW = 140, 170, 26
-- The rooms' contents: built for chunks within NEAR of the camera's focus, kept until NEAR_OUT.
local NEAR, NEAR_OUT = 100, 120
local NEAR_LOW, NEAR_OUT_LOW = 70, 85
-- How often the wanted chunks are worked out (seconds), and how long of each frame may go on
-- building them.
local EVERY = 0.2
local FOCUS_FAR = 150 -- the camera's focus further than this from the camera isn't where it's looking
local BUDGET = 0.002

local SIDES = { Enum.NormalId.Front, Enum.NormalId.Back, Enum.NormalId.Left, Enum.NormalId.Right }

type Light = { part: BasePart, day: Color3, mat: Enum.Material, glow: Color3, on: number, lit: boolean }
type Chunk = { model: Model, lights: { Light } }
type FaceRec = {
	part: BasePart,
	face: Enum.NormalId,
	frame: CFrame, -- the face's foot in its middle, x across, y up, z out
	f: any, -- shared/Facades.Face
	built: { [number]: Chunk },
	rich: { [number]: Chunk }, -- the rooms' contents, for the chunks nearest
	hidden: { [number]: boolean }, plain: boolean?,
	glow: SurfaceGui?, -- its lit-window picture after dark, while near (none if client/Horizon draws it)
	far: boolean?, -- client/Horizon draws this face's lit windows itself
}
type Entry = { part: BasePart, faces: { FaceRec }, radius: number, body: any, ends: boolean?, blind: { { number } }? }
-- (body: its shape for shared/Facades.ends; ends: its faces' ends are worked out, setEnds.)

local entries: { [BasePart]: Entry } = {}
-- The faces wearing a near lit-window picture (nearGlows).
local glowed: { [any]: boolean } = {}
-- How dark it is (clock.nightAmount in FadeIn.level steps): which rooms are lit.
local night = 0
-- How strongly the lit-window pictures show (Facades.glowLevel).
local glowing = 0

-- The lit-window pictures' strength now, 0 by day .. 1 at night: as the web's emissive windows, with
-- the night and a little under heavy cloud. (client/Horizon's skyline uses it too.)
function Facades.glowLevel(): number
	local n = clock.nightAmount(clock.dayPhase(ClockShift.now()))
	local want = math.clamp(math.max(n, weather.weatherNow().cloud * 0.4) * 1.2, 0, 1)
	return math.floor(want * 50 + 0.5) / 50
end

-- The lit windows picture (Catalog.TEXTURES towerGlow) on one side of part: unlit, so it glows,
-- tiled to the face's windows (cu across, cv up, studs) and slid by the face's own shift
-- (shared/Facades.glowShift), so the rooms built up close light the same windows. Starts hidden:
-- set its strength with Facades.setGlow. pps: the canvas's pixels a stud. style: the building's
-- (shared/Facades.Style), for that style's own lit windows; none wears the plain ones.
local GLOW_PPS = 0.5
Facades.GLOW_PPS = GLOW_PPS
function Facades.glowPicture(part: BasePart, face: Enum.NormalId, cu: number, cv: number, faceSeed: number, pps: number?, style: any?): SurfaceGui?
	local own = style and CityTextures[style.name]
	local glow = if own and own.night.image ~= 0 then own.night else (Catalog.TEXTURES or {}).towerGlow
	if not glow or glow.image == 0 then
		return nil
	end
	local px = pps or GLOW_PPS
	local gui = Instance.new("SurfaceGui")
	gui.Name = "LitWindows"
	gui:SetAttribute("Image", glow.name)
	gui.Face = face
	gui.LightInfluence = 0
	gui.Brightness = 1.4
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = px
	gui.Enabled = false
	gui.Adornee = part
	gui.ClipsDescendants = true
	-- (The picture is slid past the canvas's top-left corner below, and Roblox drew the overhang:
	-- lit windows floated off the wall's edge and over the roof (Kegan's "Broken windows",
	-- 2026-12-14). A clipping frame the canvas's size keeps them on the wall whatever the gui does.)
	local clip = Instance.new("Frame")
	clip.Name = "Clip"
	clip.BackgroundTransparency = 1
	clip.BorderSizePixel = 0
	clip.Size = UDim2.fromScale(1, 1)
	clip.ClipsDescendants = true
	clip.Parent = gui
	local ox, oy = Shape.glowShift(faceSeed)
	local w, h = cu * px, cv * px
	local pic = Instance.new("ImageLabel")
	pic.Name = "Picture"
	pic.BackgroundTransparency = 1
	pic.ScaleType = Enum.ScaleType.Tile
	-- (A style's own tile is GLOW_U windows by GLOW_V floors, the plain picture's TILE_U by TILE_V.)
	local mine = own and glow == own.night
	pic.TileSize = UDim2.fromOffset(w * (if mine then Shape.GLOW_U else Shape.TILE_U), h * (if mine then Shape.GLOW_V else Shape.TILE_V))
	-- (Slid left and up by whole windows; made bigger by as much so it still covers the face.)
	pic.Position = UDim2.fromOffset(-ox * w, -oy * h)
	pic.Size = UDim2.new(1, ox * w, 1, oy * h)
	pic.ImageTransparency = 1
	Pictures.set(pic, "Image", glow.image)
	pic.Parent = clip
	gui.Parent = part
	return gui
end

function Facades.setGlow(gui: SurfaceGui, level: number)
	gui.Enabled = level > 0
	local pic = gui:FindFirstChild("Picture", true)
	if pic and pic:IsA("ImageLabel") then
		pic.ImageTransparency = 1 - level
	end
end

local materials: { [string]: Enum.Material } = {}
local function material(name: string?): Enum.Material
	if not name then
		return Enum.Material.SmoothPlastic
	end
	local m = materials[name]
	if not m then
		m = (Enum.Material :: any)[name]
		materials[name] = m
	end
	return m
end

-- ---- The window picture -------------------------------------------------------------------------

export type Dressed = { face: Enum.NormalId, texture: Texture?, across: number, cu: number, cv: number, seed: number, style: any, own: boolean }

-- The way out of each side, in the part's frame (x, z).
local SIDE: { [string]: { number } } = { Front = { 0, -1 }, Back = { 0, 1 }, Left = { -1, 0 }, Right = { 1, 0 } }

-- Dresses part as a building: what its walls are made of, and on its four sides its style's window
-- picture (shared/CityTextures: clear where the wall is, so the brick or stone under it shows, its
-- own colour and roughness), tiled to whole windows Facades.CELL or so a side; and tags it for the
-- windows up close. Its style goes by its colour (shared/Facades.style); seed tells the building
-- apart. picture (Catalog.TEXTURES tower: { image, name }): the plain windows worn instead, tinted
-- colour, until the style's own are uploaded. Returns each side's grid (and texture), for lit-window
-- pictures.
-- hidden: a side inside the building behind it (a bay's back): no picture on it.
-- blind: sides left as plain wall, with no windows far or near ({ x, z } out of each, in part's frame).
function Facades.dress(part: BasePart, picture: any, colour: Color3, seed: number, hidden: Enum.NormalId?, blind: { { number } }?): { Dressed }
	local out: { Dressed } = {}
	local style = Shape.style(seed, "#" .. colour:ToHex())
	local own = CityTextures[style.name]
	if own and own.day.image ~= 0 then
		picture = own.day
		part.Material = material(style.wall)
	else
		own = nil
	end
	local has = picture and picture.image ~= 0
	for k, face in SIDES do
		local across = if face == Enum.NormalId.Left or face == Enum.NormalId.Right then part.Size.Z else part.Size.X
		local _, cu = Shape.fit(across)
		local _, cv = Shape.fit(part.Size.Y)
		local tex: Texture? = nil
		local n = SIDE[face.Name]
		local plain = false
		for _, b in blind or {} do
			plain = plain or (n[1] == b[1] and n[2] == b[2])
		end
		if has and face ~= hidden and not plain then
			local t = Instance.new("Texture")
			t.Face = face
			Pictures.set(t, "Texture", picture.image)
			-- (Whole windows across and floors up: the tile starts at a corner and ends at the other.)
			t.StudsPerTileU = cu * Shape.TILE_U
			t.StudsPerTileV = cv * Shape.TILE_V
			t.Color3 = if own then Color3.new(1, 1, 1) else colour
			t:SetAttribute("Image", picture.name)
			t.Parent = part
			tex = t
		end
		-- (seed: the face's own, as the windows up close number it: see add.)
		table.insert(out, { face = face, texture = tex, across = across, cu = cu, cv = cv, seed = seed * 4 + k, style = style, own = own ~= nil })
	end
	part:SetAttribute("FacadeSeed", seed)
	part:SetAttribute("FacadeWall", colour:ToHex())
	if blind and #blind > 0 then
		local list = {}
		for _, b in blind do
			table.insert(list, `{b[1]},{b[2]}`)
		end
		part:SetAttribute("FacadeBlind", table.concat(list, ";"))
	end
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

-- (soft: out of reach, so it dissolves away; a face turned from the camera or a tower being
-- walked in clears at once.)
local function dropFace(fr: FaceRec, key: number?, soft: boolean?)
	local function drop(c: any)
		if soft then
			FadeIn.out(c.model)
		else
			FadeIn.stop(c.model)
			c.model:Destroy()
		end
	end
	if key then
		local c = fr.built[key]
		if c then
			drop(c)
			fr.built[key] = nil
		end
		local r = fr.rich[key]
		if r then
			drop(r)
			fr.rich[key] = nil
		end
		return
	end
	for k, c in fr.built do
		drop(c)
		fr.built[k] = nil
	end
	for k, r in fr.rich do
		drop(r)
		fr.rich[k] = nil
	end
end

-- A tower as shared/Facades.ends wants it.
local function body(part: BasePart, seed: number): any
	local p, s, r = part.Position, part.Size, part.CFrame.RightVector
	return { x = p.X, z = p.Z, y0 = p.Y - s.Y / 2, y1 = p.Y + s.Y / 2, w = s.X, d = s.Z, yaw = math.atan2(-r.Z, r.X), seed = seed }
end

-- Works out where a tower's corners may be wrapped and which of its floors show, against the towers
-- there are now; windows already up are built again where that moved them.
local function setEnds(e: Entry)
	local b = e.body
	local mx, my, mz = b.x, (b.y0 + b.y1) / 2, b.z
	local others = {}
	for _, o in entries do
		local q = o.body
		local dx, dz = q.x - mx, q.z - mz
		local far = dx * dx + dz * dz
		-- (One in the very same place is this one, about to be taken away: client/Farmland swaps a
		-- building's near and far copies.)
		if far < (o.radius + e.radius + 2 * Shape.PROUD) ^ 2 and (far > 0.25 or math.abs((q.y0 + q.y1) / 2 - my) > 0.5) then
			table.insert(others, q)
		end
	end
	for _, fr in e.faces do
		local at, x = fr.frame.Position, fr.frame.XVector
		if Shape.ends(fr.f, { x = at.X, y = b.y0, z = at.Z, ax = x.X, az = x.Z }, others, e.blind) then
			table.clear(fr.hidden)
			dropFace(fr)
		end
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
	local style = Shape.style(seed, wall)
	local e: Entry = { part = part, faces = {}, radius = part.Size.Magnitude / 2, body = body(part, seed) }
	local blind = part:GetAttribute("FacadeBlind")
	if type(blind) == "string" then
		local list = {}
		for bx, bz in string.gmatch(blind, "(%-?%d+),(%-?%d+)") do
			local n = part.CFrame:VectorToWorldSpace(Vector3.new(tonumber(bx) :: number, 0, tonumber(bz) :: number))
			table.insert(list, { n.X, n.Z })
		end
		e.blind = list
	end
	for k, face in SIDES do
		local frame, across = faceFrame(part, face)
		frame *= CFrame.new(0, -Shape.DROP[k], 0)
		local f = Shape.face(across, part.Size.Y, wall, seed * 4 + k, style)
		local plain = false
		if type(blind) == "string" then
			for side in string.gmatch(blind, "[^;]+") do
				plain = plain or side == `{SIDE[face.Name][1]},{SIDE[face.Name][2]}`
			end
		end
		table.insert(e.faces, { part = part, face = face, frame = frame, f = f, built = {}, rich = {}, hidden = {}, plain = plain })
	end
	entries[part] = e
	-- (The buildings beside it look at their ends again: wanted.)
	for _, o in entries do
		local dx, dz = o.body.x - e.body.x, o.body.z - e.body.z
		if o ~= e and o.ends and dx * dx + dz * dz < (o.radius + e.radius + 2 * Shape.PROUD) ^ 2 then
			o.ends = false
		end
	end
end

local function remove(inst: Instance)
	local e = entries[inst :: any]
	if not e then
		return
	end
	for _, fr in e.faces do
		dropFace(fr)
		if fr.glow then
			fr.glow:Destroy()
			fr.glow = nil
		end
		glowed[fr] = nil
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

local function light(l: Light, on: boolean)
	if on == l.lit then
		return
	end
	l.lit = on
	if on then
		l.part.Color = l.glow
		l.part.Material = Enum.Material.Neon
	else
		l.part.Color = l.day
		l.part.Material = l.mat
	end
end

local function lowGraphics(): boolean
	return Detail.low()
end

local folder: Folder? = nil

local function build(fr: FaceRec, ci: number, cj: number, contents: boolean?): Chunk
	local model = Instance.new("Model")
	model.Name = if contents then "Rooms" else "Windows"
	local lights = {}
	local low = lowGraphics()
	local pieces = if contents then Shape.furnish(fr.f, ci, cj, low) else Shape.chunk(fr.f, ci, cj, low, cj > 0 and fr.hidden[ci * 4096 + cj - 1] == true)
	if contents and not low then
		-- (What's out on the sills: flower boxes, air-conditioners.)
		for _, p in Shape.sills(fr.f, ci, cj, Catalog.SEASON == "winter") do
			table.insert(pieces, p)
		end
	end
	for _, p in pieces do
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
		if p.s == "Ball" then
			part.Shape = Enum.PartType.Ball
		end
		if p.lit then
			local l: Light = { part = part :: BasePart, day = part.Color, mat = part.Material, glow = colour(p.lit), on = p.on or 0.5, lit = false }
			table.insert(lights, l)
			light(l, FadeIn.lit(l.on, night))
		end
		part.Parent = model
	end
	model.Parent = folder
	-- (In with a short dissolve over the picture it replaces.)
	FadeIn.show(model)
	return { model = model, lights = lights }
end

local function inside(part: BasePart, at: Vector3, margin: number): boolean
	local q = part.CFrame:PointToObjectSpace(at)
	local s = part.Size
	return math.abs(q.X) < s.X / 2 + margin and math.abs(q.Y) < s.Y / 2 + margin and math.abs(q.Z) < s.Z / 2 + margin
end


type Want = { fr: FaceRec, key: number, ci: number, cj: number, d: number, rich: boolean? }

-- What should be built now, nearest first (at most max of them), measured from `from`: the
-- camera's focus (the player or their car), not the camera itself, which swings round them when
-- it's turned. Measured from the camera, a turn changed which windows were nearest and which faces
-- it stood in front of, and ~2,000 parts of windows were built and dropped on every look round.
-- (Whether the camera is inside a tower still goes by the camera: eye.)
local function wanted(eye: Vector3, from: Vector3, body: Vector3?, reach: number, out: number, max: number): { Want }
	local list: { Want } = {}
	local near: { BasePart } = {}
	for part, e in entries do
		if (part.Position - from).Magnitude - e.radius < out then
			table.insert(near, part)
		else
			for _, fr in e.faces do
				if next(fr.built) then
					dropFace(fr, nil, true)
				end
			end
		end
	end
	local C = Shape.CHUNK
	for _, part in near do
		local e = entries[part]
		-- (Someone in its walk-in floors: the view out must be clear.)
		-- (Or opened up as homes, client/HomeView: its storeys are built in its place.)
		-- (Or hidden over a flat being furnished, client/HomeFurnish.)
		local within = part:GetAttribute("HomesOpen") == true or part:GetAttribute("FurnishHidden") == true or inside(part, eye, 0.5) or (body ~= nil and inside(part, body, 0.5))
		if not e.ends then
			-- (New, or a building has come up beside it.)
			e.ends = true
			setEnds(e)
		end
		for _, fr in e.faces do
			local f = fr.f
			local p = fr.frame:PointToObjectSpace(from)
			if within or p.Z < -1 then
				if next(fr.built) then
					dropFace(fr)
				end
				-- (Its lit windows too, when it's been opened up or walked into: they'd glow in midair.)
				if within and fr.glow then
					fr.glow:Destroy()
					fr.glow = nil
					glowed[fr] = nil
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
						-- (Halfway up what shows of it over any building it stands behind, at each of its windows'
						-- two sides and middle: a strip of one beside the wall it meets is wall to build too:
						-- with one look at its middle, a bay over most of it left the rest a bare wall.)
						local foot = math.max(y0, (f.first or 0) * f.cv)
						hid = true
						if foot < y1 then
							for x = x0 + f.cu / 8, x1, f.cu * 3 / 8 do
								local probe = fr.frame * Vector3.new(x, (foot + y1) / 2, 2.5)
								local within = false
								for _, other in near do
									if other ~= part and inside(other, probe, 0) then
										within = true
										break
									end
								end
								if not within then
									hid = false
									break
								end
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

-- The lit-window pictures on the faces near the camera (those client/Horizon doesn't light), after
-- dark: made as the camera comes within GLOW_NEAR of a tower, dropped past GLOW_OUT.
local GLOW_NEAR, GLOW_OUT = 900, 1000
local GLOW_NEAR_LOW, GLOW_OUT_LOW = 550, 650
local GLOW_EVERY = 1
local glowTick = 0
local function nearGlows(eye: Vector3)
	local low = lowGraphics()
	local near, out = if low then GLOW_NEAR_LOW else GLOW_NEAR, if low then GLOW_OUT_LOW else GLOW_OUT
	if glowing <= 0 then
		-- (Daytime: none needed.)
		near, out = -1, -1
	end
	for part, e in entries do
		if part.Parent == nil then
			-- (A tower destroyed or taken out of the world whose tag-removed signal hasn't reached
			-- remove yet: a destroyed part's Parent is locked, so hanging a picture on it threw
			-- "Parent property of LitWindows is locked". Forget it; it comes back through add if
			-- it returns to the world.)
			remove(part)
			continue
		end
		local d = (part.Position - eye).Magnitude - e.radius
		for _, fr in e.faces do
			if fr.far == nil then
				-- (Already lit from anywhere by client/Horizon?)
				fr.far = false
				for _, g in part:GetChildren() do
					if g:IsA("SurfaceGui") and g:GetAttribute("Skyline") and g.Face == fr.face then
						fr.far = true
					end
				end
			end
			if fr.far then
				continue
			end
			if fr.plain then
				continue -- (a side wall with no windows)
			end
			if fr.glow then
				if d > out then
					fr.glow:Destroy()
					fr.glow = nil
					glowed[fr] = nil
				end
			elseif d < near then
				local g = Facades.glowPicture(part, fr.face, fr.f.cu, fr.f.cv, fr.f.seed, nil, fr.f.style)
				if g then
					Facades.setGlow(g, glowing)
					fr.glow = g
					glowed[fr] = true
				end
			end
		end
	end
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
			-- Night: half the rooms lit, each coming on at its own moment of the dusk.
			local now = FadeIn.level(clock.nightAmount(clock.dayPhase(ClockShift.now())))
			if now ~= night then
				night = now
				for _, e in entries do
					for _, fr in e.faces do
						for _, c in fr.built do
							for _, l in c.lights do
								light(l, FadeIn.lit(l.on, night))
							end
						end
						for _, c in fr.rich do
							for _, l in c.lights do
								light(l, FadeIn.lit(l.on, night))
							end
						end
					end
				end
			end
			local level = Facades.glowLevel()
			if level ~= glowing then
				glowing = level
				for fr in glowed do
					if fr.glow then
						Facades.setGlow(fr.glow, glowing)
					end
				end
			end
			glowTick -= EVERY
			if glowTick <= 0 then
				glowTick = GLOW_EVERY
				nearGlows(cam.CFrame.Position)
			end
			local character = Players.LocalPlayer and Players.LocalPlayer.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local low = lowGraphics()
			-- (A scene camera that never sets its focus: measure from the camera after all.)
			local from = cam.Focus.Position
			if (from - cam.CFrame.Position).Magnitude > FOCUS_FAR then
				from = cam.CFrame.Position
			end
			local want = wanted(cam.CFrame.Position, from, if root then root.Position else nil, if low then REACH_LOW else REACH, if low then OUT_LOW else OUT, if low then MAX_LOW else MAX)
			local near, nearOut = if low then NEAR_LOW else NEAR, if low then NEAR_OUT_LOW else NEAR_OUT
			-- Drop what's no longer wanted; queue what's missing, nearest first (the rooms'
			-- contents after every wall that's wanted).
			local keep: { [FaceRec]: { [number]: boolean } } = {}
			table.clear(queue)
			local fill: { Want } = {}
			for _, w in want do
				keep[w.fr] = keep[w.fr] or {}
				keep[w.fr][w.key] = true
				if not w.fr.built[w.key] then
					table.insert(queue, w)
				end
				local r = w.fr.rich[w.key]
				if r and w.d > nearOut then
					-- (Walked away from: its walls stay, its contents dissolve.)
					FadeIn.out(r.model)
					w.fr.rich[w.key] = nil
				elseif not r and w.d < near then
					table.insert(fill, { fr = w.fr, key = w.key, ci = w.ci, cj = w.cj, d = w.d, rich = true })
				end
			end
			for _, w in fill do
				table.insert(queue, w)
			end
			for _, e in entries do
				for _, fr in e.faces do
					if next(fr.built) then
						local k = keep[fr]
						for key in fr.built do
							if not (k and k[key]) then
								dropFace(fr, key, true)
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
			if e and table.find(e.faces, w.fr) then
				if w.rich then
					-- (Only once its walls stand.)
					if w.fr.built[w.key] and not w.fr.rich[w.key] then
						w.fr.rich[w.key] = build(w.fr, w.ci, w.cj, true)
					end
				elseif not w.fr.built[w.key] then
					w.fr.built[w.key] = build(w.fr, w.ci, w.cj)
				end
			end
		end
	end)
end

return Facades
