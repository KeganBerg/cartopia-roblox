--!strict
-- An event trophy's animated picture (the weekly and monthly events, shared/EventDefs, and the
-- campaign chapters' trophies, shared/RaceUnlocks). Each
-- trophy is a baked sheet of 25 frames (tools/trophies, ids in shared/TrophyArt) played in a loop
-- on one ImageLabel, every copy on screen in step. Shown large (the reveal), a sharper version takes
-- over once it has loaded: 27 bigger frames over three sheets. Until CI has uploaded a sheet (id 0) a plain
-- cup in the trophy's colours stands in.
-- Used by the Events menu, the Social Events board, the reveal pop-up and the over-head badge.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ui = require(script.Parent.Ui)
local Motion = require(script.Parent.Motion)
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Defs = require(Shared:WaitForChild("EventDefs")) :: any
local Pictures = require(Shared:WaitForChild("Pictures")) :: any
local Art = require(Shared:WaitForChild("TrophyArt")) :: any
local RaceUnlocks = require(Shared:WaitForChild("RaceUnlocks")) :: any

local TrophyPic = {}

-- The preview harness sets this to draw the baked sheets before they're uploaded.
TrophyPic.preview = false

-- The trophy's element colours (light, dark): the week's theme, or the month's Void Crown.
function TrophyPic.colors(kind: string): (string, string)
	-- A campaign chapter's trophy (shared/RaceUnlocks): the chapter's colour.
	local ci = RaceUnlocks.chapterOf(kind)
	if ci then
		local b = RaceUnlocks.BOSSES[ci]
		return b.color, b.dark
	end
	local th = Defs.theme(kind)
	if th then
		return th.color, th.dark
	end
	local sp = Defs.SPECIAL[kind]
	if sp then
		return sp.color, sp.dark
	end
	return Defs.MONTH.color, Defs.MONTH.dark
end

-- "inferno:4" -> "inferno", 4.
function TrophyPic.parse(id: any): (string?, number?)
	if type(id) ~= "string" then
		return nil, nil
	end
	local kind, grade = string.match(id, "^(%w+):(%d)$")
	return kind, tonumber(grade)
end

-- Which frame every trophy shows now (all in step).
local function frameAt(now: number): number
	return math.floor(now * Art.fps) % Art.frames
end

local function show(img: ImageLabel, f: number)
	local cell = Art.cell
	img.ImageRectOffset = Vector2.new((f % Art.grid) * cell, (f // Art.grid) * cell)
end

-- From this many pixels across, the small sheet's 204-pixel frames would look soft.
local LARGE = 150
-- A sheet waiting its turn: all but invisible, so Roblox still loads it.
local WAITING = 0.999

-- The large version: its three sheets lie on top of each other and only the one holding the
-- current frame shows. Nothing shows until all three are in; then ready() is called once.
local function large(holder: Instance, key: string, scale: number, z: number, seen: number, tint: Color3?, ready: () -> ()): (() -> ())?
	local big = Art.big
	local ids = big and big.ids[key]
	if not ids then
		return nil
	end
	for _, id in ids do
		if id == 0 and not TrophyPic.preview then
			return nil
		end
	end
	local sheets: { ImageLabel } = {}
	for i, id in ids do
		local img = Ui.new("ImageLabel", {
			Name = `Large{i}`,
			ImageRectSize = Vector2.new(big.cell, big.cell),
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(scale, scale),
			ImageTransparency = WAITING,
			ZIndex = z,
			Parent = holder,
		}) :: ImageLabel
		if tint then
			img.ImageColor3 = tint
		end
		if id ~= 0 then
			Pictures.set(img, "Image", id)
		end
		img:SetAttribute("Key", `trophy:{string.gsub(key, ":", "-")}-big{i}`)
		sheets[i] = img
	end
	local per = big.grid * big.grid
	local going = false
	return function()
		if not going then
			if Pictures.onClient then
				for i, img in sheets do
					if Pictures.missing(ids[i]) or not img.IsLoaded then
						return
					end
				end
			end
			going = true
			ready()
		end
		local f = math.floor(os.clock() * big.fps) % big.frames
		local on, cell = f // per + 1, f % per
		for i, img in sheets do
			img.ImageTransparency = if i == on then seen else WAITING
		end
		sheets[on].ImageRectOffset = Vector2.new((cell % big.grid) * big.cell, (cell // big.grid) * big.cell)
	end
end

local function plainCup(holder: Instance, size: number, z: number, dim: boolean?): TextLabel
	return Ui.text({ Name = "Cup", Text = "🏆", TextSize = math.floor(size * 0.7), TextTransparency = if dim then 0.6 else 0, Size = UDim2.fromScale(1, 1), ZIndex = z + 1, Parent = holder })
end

-- Draws the trophy into parent, `size` pixels square at `at` (centre). opts.tile: on a dark
-- rounded tile in its element's colours (lists and rows); opts.z: ZIndex; opts.dim: its dark shape
-- (a trophy still to win); opts.still: no animation. Returns the holder.
function TrophyPic.draw(parent: Instance, kind: string, grade: number, size: number, at: UDim2?, opts: { [string]: any }?): Frame
	local o: { [string]: any } = opts or {}
	local z = o.z or 3
	local light, dark = TrophyPic.colors(kind)
	local holder = Ui.new("Frame", { Name = "Trophy", AnchorPoint = Vector2.new(0.5, 0.5), Position = at or UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1, ZIndex = z, Parent = parent })
	if o.tile then
		holder.BackgroundTransparency = 0
		holder.BackgroundColor3 = Ui.WHITE
		Ui.corner(math.floor(size * 0.22)).Parent = holder
		-- Soft glow from the middle (no hard edges): the element's colour fading into its dark.
		local g = Ui.new("UIGradient", { Color = ColorSequence.new(Color3.fromHex(dark):Lerp(Color3.fromHex(light), 0.35), Color3.fromHex(dark)), Rotation = 90 })
		g.Parent = holder
		Ui.stroke(2.5, Color3.fromHex("#14213d")).Parent = holder
	end
	local id = Art.ids[`{kind}:{grade}`] or 0
	if id ~= 0 or TrophyPic.preview then
		local img = Ui.new("ImageLabel", {
			Name = "Sheet",
			ImageRectSize = Vector2.new(Art.cell, Art.cell),
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(if o.tile then 1.12 else 1, if o.tile then 1.12 else 1),
			ZIndex = z + 1,
			Parent = holder,
		}) :: ImageLabel
		if id ~= 0 then
			-- (The upload's id is a decal's: the image inside it comes from the server.) Until the
			-- picture itself is in, the plain cup holds its place: never an empty square.
			Pictures.set(img, "Image", id)
			if Pictures.onClient then
				local cup = plainCup(holder, size, z, o.dim)
				task.spawn(function()
					while cup.Parent and (Pictures.missing(id) or not img.IsLoaded) do
						task.wait(0.1)
					end
					cup:Destroy()
				end)
			end
		end
		-- (The preview harness draws the sheet from build/trophies by this key.)
		img:SetAttribute("Key", `trophy:{kind}-{grade}`)
		if o.dim then
			img.ImageColor3 = Color3.fromHex("#1b2340")
			img.ImageTransparency = 0.25
		end
		show(img, frameAt(os.clock()))
		local big = if size >= LARGE
			then large(holder, `{kind}:{grade}`, img.Size.X.Scale, z + 1, if o.dim then 0.25 else 0, if o.dim then img.ImageColor3 else nil, function()
				img.ImageTransparency = 1
			end)
			else nil
		if big and TrophyPic.preview then
			big()
		end
		if not o.still or big then
			local settled = false
			Motion.loop(img, function()
				if o.still and settled then
					return
				end
				show(img, frameAt(os.clock()))
				if big then
					big()
					settled = img.ImageTransparency == 1
				end
			end)
		end
	else
		plainCup(holder, size, z, o.dim)
	end
	return holder
end

-- The same from an id ("inferno:4"); nil for none.
function TrophyPic.fromId(parent: Instance, id: any, size: number, at: UDim2?, opts: { [string]: any }?): Frame?
	local kind, grade = TrophyPic.parse(id)
	if not kind or not grade then
		return nil
	end
	return TrophyPic.draw(parent, kind, grade, size, at, opts)
end

return TrophyPic
