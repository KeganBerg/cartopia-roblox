--!strict
-- The Lucky Roll's new-best celebration (Kegan, 2026-12-28: "the less likely the item, the crazier
-- the animation should be"; and no rings): something big is behind a garage door and wants out. It
-- hits the door once for every rarity colour it climbs through, harder each time; then the door
-- goes and the camera flies out through it into a real 3D place (client/RollWorld; Kegan: "a really
-- cool environment not just static ... intense and exciting the more rare"), faster and faster while
-- the number climbs, and the prize's card lands as it arrives. Eight levels, set by the roll's
-- "1 in X", each door keeping what the one below has:
--
--   1  under 1 in 100     one knock, and the door runs up
--   2  1 in 100           two knocks, sparks off the steel, bolts popping
--   3  1 in 1,000         the door dents and bursts out of its frame in smoke and torn metal
--   4  1 in 10,000        night falls round the garage, the screen shakes
--   5  1 in 100,000       lightning on the steel, searchlights, fireworks
--   6  1 in 1,000,000     the wall cracks with light, storm clouds roll in, sparks never stop
--   7  1 in 10,000,000    the lights go out and everything goes quiet, then it blows, in rainbow
--   8  1 in 100,000,000   burning wreckage rains down, and the fireworks go on for a long while
--
-- Every piece is placed from t alone (PackOpen's timeline), so any moment can be drawn and checked:
-- CASES=level5 lune run tools/emulate/packopen.luau. The pictures are tools/auratex/garage.mjs's.
-- Reduced Motion shows the settled card, with no ride; Reduce flashing keeps the lightning slow and faint.

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Ui = require(script.Parent.Parent.Ui)
local Motion = require(script.Parent.Parent.Motion)
local Juice = require(script.Parent.Parent.Juice)
local RollWorld = require(script.Parent.Parent.RollWorld) :: any
local Detail = require(script.Parent.Parent.Detail)
local Sfx = require(script.Parent.Parent.Sounds.Sfx) :: any
local RollOdds = require(Shared:WaitForChild("RollOdds")) :: any
local Pictures = require(Shared:WaitForChild("Pictures")) :: any
local Tex = require(Shared:WaitForChild("AuraTextures")) :: any

local RollShow = {}

-- A phone held upright has room for the number higher up, over the sky rather than the road signs.
local function upright(): boolean
	local cam = workspace.CurrentCamera
	return cam ~= nil and cam.ViewportSize.Y > cam.ViewportSize.X
end

local FROM = { 0, 100, 1e3, 1e4, 1e5, 1e6, 1e7, 1e8 }
local HEADS = { "New best roll!", "New best roll!", "Great roll!", "Incredible roll!", "Insane roll!", "Unreal roll!", "Impossible roll!", "Beyond impossible!" }
-- The colours behind the door on the way to the prize's own.
local CLIMB = { "#b8c2cc", "#3cc85a", "#2f8bff", "#a64dff", "#ffb300", "#ff3d7f", "#7df9ff" }
local RANKS = { "uncommon", "rare", "epic", "legendary", "mythic", "celestial", "divine", "divine" }

-- By level: sparks off each knock, bolts each knock shakes loose, scraps and smoke when the door
-- goes, storm clouds, searchlights, shake (HUD units), lightning arcs, fireworks.
local SPARKS = { 4, 8, 12, 14, 18, 22, 26, 30 }
local BOLTS = { 0, 2, 2, 3, 3, 4, 4, 5 }
local SCRAPS = { 0, 0, 8, 12, 16, 20, 26, 32 }
local SMOKE = { 4, 6, 9, 11, 13, 15, 17, 18 }
local CLOUDS = { 0, 0, 0, 0, 0, 4, 6, 8 }
local BEAMS = { 0, 0, 0, 0, 2, 3, 4, 6 }
local SHAKE = { 0, 2, 5, 8, 11, 15, 19, 24 }
local ARCS = { 0, 0, 0, 0, 2, 3, 4, 5 }
local FIREWORKS = { 0, 0, 0, 0, 3, 6, 10, 16 }
local WRECKAGE = 9 -- level 8: burning pieces coming down

-- The doorway (as drawn in garagewall), and the door's sections.
local DOOR_W, DOOR_H = 640, 420
local SECTIONS = 5
local SECTION_H = DOOR_H / SECTIONS
local ROWS = { 0, 1, 2, 1, 3 } -- its windows on top, the handle at the bottom
local STEEL = Color3.fromHex("#b4bdd2")
local SHADE = { 1, 0.96, 0.9, 0.83, 0.76 } -- the lamps are over the door: each section down is a little darker
local LAMP_X, LAMP_Y = 418, -112 -- the lamps' glass, from the doorway's middle
local SIGN_Y = -272.6 -- the sign board over the door
local FAN_X, FAN_Y = 544, -108 -- the fan in the wall
local G = 1500 -- how hard loose things fall

local WHITE = Color3.new(1, 1, 1)
local SHAKE_AT = 0.42 -- PackOpen's T.shake: the garage is there
local HUSH = 0.55 -- levels 7 and 8: the quiet before the burst

-- 1 to 8 for a roll of 1 in x.
function RollShow.level(x: number): number
	local n = 1
	for i, from in FROM do
		if x >= from then
			n = i
		end
	end
	return n
end

function RollShow.head(level: number): string
	return HEADS[level]
end

function RollShow.rank(level: number): string
	return RANKS[level]
end

-- How long until the door goes: a knock for each colour, each a little further apart.
local function stepAt(i: number): number -- when knock i lands, after SHAKE_AT
	return (i - 1) * 0.36 + (i - 1) * (i - 2) * 0.02
end
-- How many times it hits the door before that goes; the rest of the colours come on the ride.
local KNOCKS = { 1, 2, 2, 3, 3, 3, 4, 4 }
local function doorTime(level: number): number
	return stepAt(KNOCKS[level] + 1) + (if level >= 7 then HUSH else 0) + 0.1
end
-- From the garage being there to the prize landing: the door, then the ride (client/RollWorld).
-- car: the car that was won (RollWorlds/Lead); it's seen whole at the end of the ride first.
function RollShow.charge(level: number, car: any?): number
	return doorTime(level) + RollWorld.set(level, car).time + RollWorld.hero(level, car)
end

local function clamp01(x: number): number
	return math.clamp(x, 0, 1)
end
local function seg(t: number, a: number, b: number): number
	return clamp01((t - a) / (b - a))
end
local function smooth(x: number): number
	return x * x * (3 - 2 * x)
end
local function out(x: number): number
	return 1 - (1 - x) ^ 4
end
-- The door running up, faster and faster.
local function runUp(x: number): number
	return x * x * (1.3 - 0.3 * x)
end
-- A steady scatter, the same every time: 0..1 for piece i.
local function scatter(i: number, k: number): number
	return (math.sin(i * 12.9898 + k * 78.233) * 43758.5453) % 1
end

-- Fetches the show's pictures ahead of time (the Lucky Roll menu opening), so the garage is there
-- whole on a player's first big roll instead of coming in piece by piece.
local PICTURES = { "garagewall", "garageright", "garagetall", "garagebulbs", "garagefan", "garageguard", "garagecage", "garagerays", "garagepanel", "garagetorn", "garageroom", "garagerails", "garagewreck", "garagespill", "garagemark", "garagedent", "garagebits", "garagecrack", "stormpuff", "glow", "spark", "bolt", "arc", "towerbeam" }
local fetched = false
function RollShow.preload()
	if fetched or not Pictures.onClient then
		return
	end
	fetched = true
	task.spawn(function()
		local held = {}
		for _, key in PICTURES do
			local tex = Tex[key]
			if tex and tex.id ~= 0 then
				local img = Instance.new("ImageLabel")
				Pictures.set(img, "Image", tex.id)
				table.insert(held, img)
			end
		end
		pcall(ContentProvider.PreloadAsync, ContentProvider, held)
		for _, img in held do
			img:Destroy()
		end
	end)
end

-- For the previews (tools/emulate/packopen.luau): the place built at once, the camera left alone.
RollShow.preview = false
RollShow.world, RollShow.look = nil :: any, nil :: any

export type Stage = {
	back: Frame, -- the whole screen, behind everything on the card's stage
	holder: Frame, -- W x H, the stage itself (its Position is the scene's to shake)
	W: number,
	H: number,
	mid: number, -- the doorway's (and the card's) centre line
	reach: number, -- from the doorway's middle to the screen's furthest corner, in the stage's units
	burst: number, -- when the ride arrives and the prize lands
	title: number, -- when the title lands
}

-- Builds level `level` for a prize of 1 in x in `color`. Returns PackOpen's scene, which draws the
-- moment t.
function RollShow.scene(level: number, x: number, color: Color3, rainbow: boolean?, car: any?): (Stage) -> (number, boolean) -> ()
	return function(s: Stage)
		local cx, cy = s.W / 2, s.mid
		local R = s.reach
		local K = KNOCKS[level]
		local gate = SHAKE_AT + doorTime(level) -- when the door goes
		local arrive = s.burst - RollWorld.hero(level, car) -- when the ride gets there
		local ride = arrive - gate
		local quietAt = gate - (if level >= 7 then HUSH else 0)
		-- The place it all comes out of (Popups/RollShow.preview: drawn by hand, for the previews).
		local world = RollWorld.open(level, s.back.Parent and s.back.Parent.Parent, s.back.Parent, RollShow.preview, car)
		RollShow.world, RollShow.look = world, RollWorld.set(level, car).look
		s.back.Destroying:Connect(world.close)
		local through: boolean? = nil -- settled as the door goes: is the place there to go to?
		local gone = 0 -- how far the garage has been left behind
		local calm = Motion.calmFlash()
		local cycling = level >= 7 or rainbow == true
		local blast = level >= 3 -- (below that the door just runs up)
		-- (A phone gets fewer of the small things; the show is the same.)
		local share = if Detail.low() then 0.65 else 1
		local function some(n: number): number
			return math.ceil(n * share)
		end

		-- The garage (behind the card) and what flies past it (in front), each moved in and jolted
		-- as one. Only pictures in here: the words stay out, so they're never resized as it moves.
		local function layer(name: string, z: number): (Frame, UIScale)
			local f = Ui.new("Frame", { Name = name, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(cx, cy), Size = UDim2.fromOffset(DOOR_W, DOOR_H), BackgroundTransparency = 1, ZIndex = z, Parent = s.holder }) :: Frame
			return f, Ui.new("UIScale", { Scale = 1, Parent = f }) :: UIScale
		end
		local garage, garageScale = layer("Garage", 1)
		local front, frontScale = layer("Flying", 9)

		-- Everything below is placed from the doorway's middle.
		local function pic(key: string, parent: Instance, z: number, cell: Vector2?): ImageLabel
			local img = Ui.new("ImageLabel", { Name = "Show_" .. key, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BackgroundTransparency = 1, ImageColor3 = WHITE, ImageTransparency = 1, Visible = false, ZIndex = z, Parent = parent }) :: ImageLabel
			if cell then
				img.ImageRectSize = cell
			end
			local tex = Tex[key]
			if tex and tex.id ~= 0 then
				Pictures.set(img, "Image", tex.id)
			end
			return img
		end
		local function pics(key: string, n: number, parent: Instance, z: number, cell: Vector2?): { ImageLabel }
			local list = {}
			for i = 1, n do
				list[i] = pic(key, parent, z, cell)
			end
			return list
		end
		-- Places a picture: centre, size, turn, strength (0 hides it).
		local function put(img: ImageLabel, px: number, py: number, w: number, h: number, rot: number, a: number, tint: Color3)
			a *= 1 - gone
			local on = a > 0.015
			if img.Visible ~= on then
				img.Visible = on
			end
			if on then
				img.Position = UDim2.new(0.5, px, 0.5, py)
				img.Size = UDim2.fromOffset(w, h)
				img.Rotation = rot
				img.ImageTransparency = 1 - math.min(a, 1)
				img.ImageColor3 = tint
			end
		end

		-- ── The garage ──
		local sky = Ui.new("Frame", { Name = "Sky", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromHex("#070914"), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 1, Parent = s.back }) :: Frame
		local room = pic("garageroom", garage, 1)
		local roomGlow = pic("glow", garage, 1)
		-- The light behind the door: it shows through the windows and wherever the door doesn't cover.
		local light = Ui.new("Frame", { Name = "Light", Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BorderSizePixel = 0, Visible = false, ZIndex = 2, Parent = garage }) :: Frame
		-- The door's sections (garagepanel: a row each, 1024 x 136), and the same torn in halves, flying.
		local door: { ImageLabel } = {}
		local flying: { ImageLabel } = {}
		for j = 1, SECTIONS do
			local row = ROWS[j] * 136
			door[j] = pic("garagepanel", garage, 3, Vector2.new(1024, 134))
			door[j].ImageRectOffset = Vector2.new(0, row)
			for side = 0, if blast then 1 else -1 do
				local f = pic("garagetorn", front, 2, Vector2.new(512, 134))
				f.ImageRectOffset = Vector2.new(side * 512, row)
				table.insert(flying, f)
			end
		end
		-- Light leaking out of the joints between them.
		local leaks = pics("glow", SECTIONS - 1, garage, 4)
		-- The rails it ran on and its roller; wrenched off the wall once it has burst.
		local rails = pic("garagerails", garage, 2)
		local wrecked = if blast then pic("garagewreck", garage, 4) else nil
		-- A dent for each knock after the first, on the section it hit.
		local dents = pics("garagedent", K - 1, garage, 4)
		-- Light through the windows, and whatever is in there going past them.
		local shadow = pic("glow", garage, 2)
		local rays = pic("garagerays", garage, 6)
		-- (The front is drawn in two halves: a picture can only be 1024 across.)
		local wall, wallRight = pic("garagewall", garage, 5), pic("garageright", garage, 5)
		-- (More of it above and below, on a phone held upright.)
		local tall = pics("garagetall", if upright() then 2 else 0, garage, 5, Vector2.new(1024, 512))
		for i, p in tall do
			p.ImageRectOffset = Vector2.new(0, (i - 1) * 512)
		end
		-- The dark round the edges of the screen, whatever its shape.
		local dusk: { Frame } = {}
		for i = 1, 4 do
			local across = i <= 2
			dusk[i] = Ui.new("Frame", { Name = "Dusk", BackgroundColor3 = Color3.fromHex("#070914"), BorderSizePixel = 0, ZIndex = 3, AnchorPoint = Vector2.new(if i == 4 then 1 else 0, if i == 2 then 1 else 0), Position = UDim2.fromScale(if i == 4 then 1 else 0, if i == 2 then 1 else 0), Size = if across then UDim2.fromScale(1, 0.26) else UDim2.fromScale(0.2, 1), Parent = s.back.Parent }, {
				Ui.new("UIGradient", { Rotation = if across then 90 else 0, Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, if i == 1 then 0.4 elseif i == 3 then 0.12 else 1),
					NumberSequenceKeypoint.new(if i % 2 == 1 then 0.4 else 0.6, if i == 1 then 0.78 else 0.66),
					NumberSequenceKeypoint.new(1, if i % 2 == 1 then 1 else 0.12),
				}) }),
			}) :: Frame
		end
		-- The sign's bulbs, in two sets that take turns, and the fan.
		local bulbs = pics("garagebulbs", 2, garage, 6)
		local fan, guard = pic("garagefan", garage, 6), pic("garageguard", garage, 7)
		local cages = pics("garagecage", 2, garage, 7)
		local cracks = pics("garagecrack", if level >= 6 then 2 else 0, garage, 6)
		local lamps: { Frame } = {}
		for i = 1, 2 do
			lamps[i] = Ui.new("Frame", { Name = "Lamp", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, (if i == 1 then -1 else 1) * LAMP_X, 0.5, LAMP_Y), Size = UDim2.fromOffset(24, 76), BackgroundColor3 = WHITE, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 6, Parent = garage }, { Ui.new("UICorner", { CornerRadius = UDim.new(0, 6) }) }) :: Frame
		end
		local lampGlow = pics("glow", 2, garage, 6)
		local spill = pic("garagespill", garage, 6) -- the light on the drive outside
		local beams = pics("towerbeam", BEAMS[level], garage, 6)
		local clouds = pics("stormpuff", CLOUDS[level], garage, 7)
		local smoke = pics("stormpuff", some(SMOKE[level]), garage, 8)
		local dust = pics("stormpuff", 6, garage, 8)
		local arcs = pics("arc", ARCS[level], garage, 9, Vector2.new(256, 256))
		-- Two sets of sparks and bolts, so one knock's are still falling as the next one lands.
		local nSparks, nBolts = some(SPARKS[level]), BOLTS[level]
		local sparks = pics("spark", nSparks * 2, garage, 10)
		local bolts = pics("bolt", nBolts * 2, front, 3)
		local scraps = pics("garagebits", some(SCRAPS[level]), front, 3, Vector2.new(256, 256))
		for i, b in scraps do
			b.ImageRectOffset = Vector2.new(i % 2 * 256, i // 2 % 2 * 256)
		end
		local wreck = pics("spark", if level >= 8 then WRECKAGE else 0, garage, 7)

		-- The odds climbing on the sign over the door: "1 in 10" ... "1 in 25K".
		local odds: TextLabel? = nil
		if x >= 2 then
			odds = Ui.text({ Name = "ShowOdds", Text = "", TextSize = 50, TextColor3 = WHITE, Stroke = 4, StrokeColor = Ui.LINE, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(cx, cy + SIGN_Y), Size = UDim2.fromOffset(DOOR_W, 64), Visible = false, ZIndex = 11, Parent = s.holder })
		end

		local function colorOf(step: number, t: number): Color3
			if step < level then
				return Color3.fromHex(CLIMB[step])
			end
			return if cycling then Color3.fromHSV((t * 0.16) % 1, 0.62, 1) else color
		end
		local function knockAt(i: number): number
			if i > K then
				return gate + ride * 0.86 * (i - K) / (level - K)
			end
			return SHAKE_AT + stepAt(i)
		end
		-- Where knock i lands on the door: which section, and how far along.
		local function knock(i: number): (number, number)
			local section = ({ 3, 4, 2, 3, 5, 2, 4, 3 })[i]
			return section, ({ -40, 150, -170, 90, -90, 200, -210, 0 })[i]
		end
		local function sectionY(j: number): number
			return (j - (SECTIONS + 1) / 2) * SECTION_H
		end

		local fired, knocked = 0, 0
		local went, boomed, papered, landed, fireworks = false, false, false, false, 0
		local sucked = false
		local shownOdds = ""
		-- How far in it can go with the sign still whole: the screen above the doorway's middle.
		local cam = workspace.CurrentCamera
		local shape = if cam then cam.ViewportSize else Vector2.new(1280, 720)
		local roomy = math.max(0.8, (R * shape.Y / shape.Magnitude + s.mid - s.H / 2) / 318)
		return function(t: number, live: boolean)
			local since = t - gate -- after the door goes (negative before it)
			local landing = t - s.burst -- after the prize lands
			local arrived = t - arrive -- after the ride gets there
			local shut = since < 0
			local charge = seg(t, SHAKE_AT, quietAt)
			local hush = if level >= 7 and shut then smooth(seg(t, quietAt, quietAt + 0.16)) else 0
			local step = 1
			for i = 2, level do
				if t >= knockAt(i) then
					step = i
				end
			end
			local tint = colorOf(step, t)
			if not shut and through == nil then
				through = world.ready()
				if not through then
					world.close() -- (too late: the still room has it, and the game's camera goes home behind it)
				end
			end
			-- (Only once the garage covers the screen: the view changes behind it, unseen.)
			if t >= 0.34 then
				world.pose(since, tint)
			end
			local away = through == true and not shut
			local final = colorOf(level, t)
			local pale = tint:Lerp(WHITE, 0.3)
			local here = smooth(seg(t, 0, 0.34))
			local settle = out(seg(since, 0, 1.1))
			-- (The breath before it bursts.)
			local gasp = if blast and level < 7 and shut then smooth(seg(since, -0.13, -0.02)) else 0
			-- How far the last knock still rings through the door: 1 as it lands, gone in 0.32 s.
			local last = math.max(0, t - knockAt(step))
			local jolt = if shut and t >= SHAKE_AT then (1 - clamp01(last / 0.32)) ^ 2 * (0.45 + 0.55 * step / 8) else 0

			-- ── Closing in on the door, kicked back as it goes ──
			-- (A phone on its side is short: there it stays back enough to keep the whole sign in sight.)
			local close = math.min(1.07, roomy) -- where it has got to as the door goes
			local zoom = if away then close + 2.6 * seg(since, 0, 0.5) ^ 1.6 elseif shut then math.min(1.12 - 0.12 * out(seg(t, 0, 0.42)) + 0.07 * smooth(charge), roomy) + 0.02 * jolt else close + 0.12 * (1 - settle)
			garageScale.Scale = zoom
			frontScale.Scale = zoom
			-- (Out through the doorway: the garage goes by on every side.)
			gone = if away then smooth(seg(since, 0.16, 0.5)) else 0
			local left = gone >= 1
			garage.Visible = not left
			front.Visible = not left
			if through then
				(s.back.Parent :: GuiObject).BackgroundTransparency = 1
			end

			sky.BackgroundTransparency = if away then smooth(seg(since, 0, 0.22)) else 1 - here
			-- (The whole front takes a little of each colour as it's knocked, and goes dark in the hush.)
			local wash = WHITE:Lerp(pale, 0.16 * charge + 0.2 * jolt):Lerp(Color3.fromHex("#5a6284"), 0.75 * hush)
			put(wall, -430, 0, 900, 900, 0, here, wash)
			put(wallRight, 429.6, 0, 900, 900, 0, here, wash)
			for i, p in tall do
				put(p, 0, if i == 1 then -674.5 else 674.5, 900, 450, 0, here, wash)
			end
			for _, d in dusk do
				d.BackgroundTransparency = 1 - here * (1 - gone) * (if away then 1 - seg(since, 0, 0.3) else 1)
				d.Visible = not left
			end
			put(room, 0, 0, DOOR_W + 4, DOOR_H + 4, 0, if shut or away then 0 else 1, final:Lerp(WHITE, 0.42))
			put(rails, 0, 0, DOOR_W, DOOR_H, 0, if shut or wrecked then 0 else 1, final:Lerp(WHITE, 0.6))
			if wrecked then
				-- (What's left of it swings on the rails a moment.)
				put(wrecked, 0, 0, DOOR_W, DOOR_H, if shut then 0 else math.sin(since * 13) * 1.6 * (1 - seg(since, 0, 1.3)) ^ 2, if shut then 0 else 1, final:Lerp(WHITE, 0.6))
			end
			put(roomGlow, 0, 30, 1000, 760, 0, if shut then 0 elseif away then 0.7 * (1 - seg(since, 0, 0.25)) else 0.62 - 0.17 * settle, final:Lerp(WHITE, 0.2))
			local lit = (1 - hush) * smooth(seg(t, SHAKE_AT - 0.05, SHAKE_AT + 0.1))
			light.Visible = shut and here > 0.5
			light.BackgroundColor3 = Color3.fromHex("#0b0e1c"):Lerp(tint:Lerp(WHITE, 0.45), lit)

			-- Something in there: it goes to and fro behind the windows, and up to each spot it hits.
			local _, towards = knock(math.min(step + (if t - knockAt(step) > 0.14 then 1 else 0), K))
			local prowl = towards + 150 * math.sin(t * 3.1 + level)
			put(shadow, prowl, sectionY(1) + 6, 300 + 60 * jolt, 190, 0, if shut then lit * 0.95 else 0, Color3.fromHex("#05070f"))
			put(rays, 0, sectionY(1) + 8 + 205, DOOR_W * 1.5, 410, 0, if shut then lit * (0.3 + 0.32 * charge + 0.38 * jolt) * (1 - gasp) else 0, pale)
			-- The sign's bulbs chase round it, faster as it builds, and all flare with a knock.
			local turn = (t * 2.2 + 5 * charge * charge) % 1
			local first = smooth(clamp01(0.5 + 1.6 * math.sin(turn * math.pi * 2)))
			for i, b in bulbs do
				local on = if i == 1 then first else 1 - first
				local a = (if shut then lit else 1) * here * math.max(0.22 + 0.78 * on, jolt)
				put(b, 0, SIGN_Y, 768, 144, if i == 1 then 0 else 180, a, pale:Lerp(WHITE, 0.45))
			end
			-- The fan: idling, then racing, then running down as it all goes quiet.
			put(fan, FAN_X, FAN_Y, 98, 98, t * 150 + 900 * charge * charge * (gate - SHAKE_AT), here, WHITE:Lerp(tint, 0.15 + 0.25 * jolt))
			put(guard, FAN_X, FAN_Y, 118, 118, 0, here, wash)

			-- The lamps either side take each colour as it comes, flaring with the knock.
			local lampOn = if shut then lit * (0.72 + 0.28 * jolt) else 1
			for i, lamp in lamps do
				lamp.BackgroundTransparency = 1 - lampOn * here
				lamp.BackgroundColor3 = tint:Lerp(WHITE, 0.45)
				put(cages[i], (if i == 1 then -1 else 1) * LAMP_X, LAMP_Y, 32, 84, 0, here, wash)
				put(lampGlow[i], (if i == 1 then -1 else 1) * LAMP_X, LAMP_Y + 10, 330, 380, 0, lampOn * here * (0.42 + 0.3 * jolt), tint)
			end
			-- (A thin line under the door while it's shut; the whole doorway's light once it's open.)
			local open = if shut then 0 else out(seg(since, 0, if blast then 0.16 else 0.3))
			local reach = 46 + 40 * charge + 30 * jolt + 184 * open
			put(spill, 0, DOOR_H / 2 + 2 + reach / 2, 1280, reach, 0, if shut then lit * (0.3 + 0.35 * charge + 0.2 * jolt) * (1 - gasp) else 0.95 - 0.25 * settle, pale)

			-- ── The door: sections working loose, each knock leaving them further out of line ──
			local up = if blast then 0 else runUp(seg(since, -0.04, 0.2))
			for j = 1, SECTIONS do
				local tilt, slip = 0, 0
				for i = 2, step do
					local hit = knock(i)
					local near = 1 - math.abs(hit - j) / 3
					if near > 0 then
						local on = out(seg(t, knockAt(i), knockAt(i) + 0.12)) * near
						tilt += (scatter(i, 3) - 0.5) * 2.2 * on
						slip += (scatter(i + j, 5) - 0.5) * 7 * on
					end
				end
				local buzz = if shut then (charge ^ 2 * 2.2 + jolt * 5) * (1 - hush) else 0
				local px = slip * 0.6 + math.sin(t * 61 + j * 1.9) * buzz * 0.5
				-- (The gaps open from the middle as the whole door bulges.)
				local py = sectionY(j) + (j - 3) * (1.5 * charge + 3 * jolt) + slip * 0.5 + math.sin(t * 53 + j * 2.6) * buzz * 0.5 - up * (DOOR_H + 30)
				local grow = 1 + (if (knock(step)) == j then 0.03 * jolt else 0)
				local shown = if shut or not blast then here else 0
				if py < -DOOR_H / 2 - 60 then
					shown = 0
				end
				-- (Just before it bursts the whole door is sucked in: a breath, then the bang.)
				local size = grow * (1 - 0.035 * gasp)
				put(door[j], px, py * (1 - 0.035 * gasp), DOOR_W * size, (SECTION_H + 0.5) * size, tilt, shown, STEEL:Lerp(tint, 0.1 + 0.2 * jolt):Lerp(Color3.new(0, 0, 0), 1 - (1 - 0.5 * hush - 0.25 * gasp) * SHADE[j]))
				if leaks[j] then
					put(leaks[j], 0, py + SECTION_H / 2, DOOR_W * 1.08, 26 + 40 * jolt, tilt, if shut then lit * here * (0.16 + 0.5 * charge) * (0.45 + 0.55 * jolt) * (1 - gasp) else 0, pale)
				end
			end
			for i, d in dents do
				local section, along = knock(i + 1)
				local k = seg(t, knockAt(i + 1), knockAt(i + 1) + 0.12)
				local size = (128 + i * 12) * (0.7 + 0.3 * out(k))
				put(d, along, sectionY(section) + 4, size * 1.25, size * 0.86, scatter(i, 2) * 360, if shut and k > 0 then k * (1 - 0.4 * hush) else 0, WHITE:Lerp(tint, 0.35))
			end
			-- It goes: the halves come at you, turning, out past the edges of the screen.
			for i, f in flying do
				local k = if shut then 0 else math.clamp(since / (0.62 + 0.25 * scatter(i, 3)), 0.002, 1)
				local side = if i % 2 == 1 then -1 else 1
				local y0 = sectionY((i + 1) // 2) -- (left half, right half, section by section)
				local far = k * (0.55 + 0.45 * k)
				local size = 1 + 1.5 * k
				put(f, side * (DOOR_W / 4 + (R * 1.15 + 260) * far), y0 + (y0 * 2.4 + (scatter(i, 5) - 0.6) * 420) * far + 260 * k * k, DOOR_W / 2 * size, SECTION_H * size, side * (30 + 150 * scatter(i, 7)) * k, if k > 0 and k < 1 then 1 - smooth(seg(k, 0.72, 1)) else 0, STEEL:Lerp(final, 0.25))
			end

			-- ── What each knock shakes loose; when the door goes, all of it at once ──
			for set = 0, 1 do
				-- (Odd knocks throw one set, even ones the other; the burst is the one after the last.)
				local n = if shut then step else K + 1
				if n % 2 ~= set then
					n -= 1
				end
				local going = n == K + 1
				local at = if going then gate else knockAt(math.max(1, n))
				local age = if n < 1 then -1 else t - at
				local section, along = 3, 0
				if n >= 1 and not going then
					section, along = knock(n)
				end
				local hot = colorOf(math.clamp(n, 1, level), t):Lerp(WHITE, 0.5)
				for i = 1, nSparks do
					local img = sparks[set * nSparks + i]
					local seed = i + n * 17
					local life = (if going then 0.9 else 0.42) + 0.35 * scatter(seed, 2)
					local a, px, py, vx, vy = 0, 0, 0, 0, 1
					if age >= 0 and age < life then
						local ang = scatter(seed, 1) * math.pi * 2
						local v = (if going then 700 + level * 60 else 330 + n * 40) * (0.45 + 0.75 * scatter(seed, 3))
						vx, vy = math.cos(ang) * v, math.sin(ang) * v * 0.8 - 180
						px, py = along + vx * age, sectionY(section) + vy * age + G / 2 * age * age * 0.7
						vy += G * 0.7 * age
						a = 1 - (age / life) ^ 2
					elseif level >= 6 and not shut and age >= life then
						-- (6 and up: they keep rising out of the garage.)
						local k = (t * (0.16 + 0.12 * scatter(i + set * 40, 2)) + scatter(i + set * 40, 5)) % 1
						px = (scatter(i + set * 40, 1) - 0.5) * (DOOR_W + 500 * k) + math.sin(t * 1.3 + i) * 14
						py = 230 - k * 620
						vx, vy = math.sin(t * 1.3 + i) * 60, -260
						a = math.sin(k * math.pi) * 0.8 * smooth(seg(since, 0.7, 1.5))
						hot = if cycling then Color3.fromHSV((scatter(i, 7) + t * 0.08) % 1, 0.45, 1) else final:Lerp(WHITE, 0.4)
					end
					local long = math.clamp(math.sqrt(vx * vx + vy * vy) / 260, 1, 4)
					local size = 20 + 18 * scatter(seed, 4) + level
					put(img, px, py, size * long, size * 0.75, math.deg(math.atan2(vy, vx)), a, hot)
				end
				for i = 1, nBolts do
					local seed = i + n * 13
					local side = if (i + n) % 2 == 0 then -1 else 1
					local on = age >= 0 and age < 1.1 and n >= 2
					local v = if going then 1.7 else 1
					local size = 34 + 12 * scatter(seed, 4)
					put(bolts[set * nBolts + i], side * (DOOR_W / 2 - 16) + side * (120 + 260 * scatter(seed, 1)) * v * age, (scatter(seed, 3) - 0.5) * 320 - (330 + 200 * scatter(seed, 2)) * v * age + G / 2 * age * age, size, size, scatter(seed, 5) * 360 + side * 620 * age, if on then 1 - smooth(seg(age, 0.8, 1.1)) else 0, Color3.fromHex("#d5dcf0"))
				end
			end
			for i, b in scraps do
				local age = since
				local ang = scatter(i, 1) * math.pi * 2
				local v = 260 + 1300 * scatter(i, 3)
				local from = 250 - 210 * scatter(i, 3) -- (the slow ones start further out, clear of the card)
				local size = (54 + 76 * scatter(i, 4)) * (1 + 0.9 * math.max(0, age))
				put(b, math.cos(ang) * (from + v * age), math.sin(ang) * (from * 0.7 + v * 0.62 * age) - 260 * age + G / 2 * age * age * 0.8, size, size, scatter(i, 5) * 360 + (scatter(i, 6) - 0.5) * 1000 * age, if age > 0 and age < 1.05 then 1 - smooth(seg(age, 0.6, 1.05)) else 0, STEEL:Lerp(final, 0.2 + 0.3 * scatter(i, 7)))
			end

			-- Dust off the lintel at each knock.
			for i, d in dust do
				local k = if shut and t >= SHAKE_AT then clamp01(last / 0.62) else 0
				local size = 90 + 110 * k + step * 6
				put(d, (scatter(i + step * 7, 1) - 0.5) * DOOR_W, -DOOR_H / 2 + 14 + 120 * k * k, size, size, i * 67 + 40 * k, if k > 0 and k < 1 then (1 - k) * 0.6 else 0, Color3.fromHex("#9aa3bd"))
			end
			-- Smoke: rolls out of the doorway as it opens, then hangs low over the drive.
			for i, p in smoke do
				local seed = scatter(i, 1)
				local side = if i % 2 == 0 then -1 else 1
				local k = seg(since, 0.02 * (i % 4), 1.5)
				local drift = (t * 0.045 * (0.7 + 0.6 * scatter(i, 4)) + scatter(i, 5)) % 1
				local push = out(k)
				local size = (220 + 220 * scatter(i, 3)) * (0.5 + 1.1 * push) * (1 + level * 0.05)
				local px = side * (60 + (180 + 330 * seed) * push) + (drift - 0.5) * 120
				local py = 150 * scatter(i, 2) - 40 + 110 * push
				local a = if since > 0 then smooth(math.min(1, since / 0.08)) * (0.8 - 0.55 * smooth(seg(since, 0.4, 2))) * (0.75 + 0.25 * math.sin(drift * math.pi)) else 0
				if i % 2 == 1 and i > 4 then
					a *= 1 - smooth(seg(since, 1, 2.4)) -- (half of it clears away: less to draw while you look)
				end
				put(p, px, py, size, size * 0.85, i * 97 + side * t * 6, a, Color3.fromHex("#aab3cc"):Lerp(final, 0.45))
			end

			-- ── The rarer ones ──
			for i, c in cracks do
				local side = if i % 2 == 1 then -1 else 1
				local from = knockAt(math.min(K, 2 + (i + 1) // 2))
				local k = out(seg(t, from, from + 0.3))
				local size = (250 + 20 * i) * (0.75 + 0.25 * k)
				put(c, side * (DOOR_W / 2 + 196), -236, size, size, i * 83, k * (if shut then (1 - hush * 0.85) * (0.6 + 0.4 * jolt) else 0.85 - 0.4 * settle), pale)
			end
			for i, c in clouds do
				local ang = (i - 0.5) / #clouds * math.pi * 2 + math.sin(t * 0.2 + i) * 0.12
				local size = R * (0.85 + 0.25 * scatter(i, 2))
				local a = if shut then 0.45 * smooth(charge) * (1 - 0.6 * hush) else 0.42 + 0.2 * (1 - settle)
				put(c, math.cos(ang) * R * (0.86 + 0.12 * (1 - charge)), math.sin(ang) * R * 0.56, size, size * 0.8, i * 71 + t * (if i % 2 == 0 then 3 else -3), a, final:Lerp(Color3.fromHex("#6d7aa6"), 0.35))
			end
			-- Searchlights from behind the garage, swinging slowly.
			for i, b in beams do
				local lean = math.rad((i - (#beams + 1) / 2) * (92 / #beams) + math.sin(t * 0.7 + i * 1.7) * 9)
				local long = R * 1.5
				put(b, math.sin(lean) * long / 2, 250 - math.cos(lean) * long / 2, 150, long, math.deg(lean), if shut then 0 else 0.26 * smooth(seg(since, 0.15, 0.9)), final:Lerp(WHITE, 0.35))
			end
			for i, w in wreck do
				local k = (t * (0.32 + 0.2 * scatter(i, 2)) + scatter(i, 3)) % 1
				put(w, (scatter(i, 1) - 0.35) * R * 1.9 - k * R * 0.5, -R * 0.75 + k * R * 1.45, 210, 26, 109, if shut then 0 else math.sin(k * math.pi) * 0.85 * smooth(seg(since, 0.6, 1.3)), Color3.fromHSV((scatter(i, 7) + t * 0.06) % 1, 0.4, 1))
			end
			-- Lightning crawling over the frame as it nears the top, and once more as it blows.
			local beat = if calm then 0.3 else 0.09
			for i, arc in arcs do
				local r = Random.new(math.floor(t / beat + i * 0.37) * 31 + i * 977)
				local strength = if shut then seg(charge, 0.45, 1) * (1 - hush) else 1 - seg(since, 0.1, 0.9)
				local struck = strength > 0 and r:NextNumber() < 0.35 + 0.45 * strength
				if struck then
					arc.ImageRectOffset = Vector2.new(r:NextInteger(0, 3) * 256, r:NextInteger(0, 3) * 256)
				end
				local side = if i % 2 == 0 then -1 else 1
				local size = (170 + level * 16) * r:NextNumber(0.85, 1.25)
				put(arc, side * (DOOR_W / 2 + r:NextNumber(-40, 60)), r:NextNumber(-190, 190), size, size, r:NextNumber(0, 360), if struck then (if calm then 0.4 else 0.95) * math.min(1, strength + 0.3) else 0, final:Lerp(WHITE, 0.55))
			end

			-- ── The sign: the odds, climbing ──
			if odds then
				local on = t >= SHAKE_AT and landing < 0
				if odds.Visible ~= on then
					odds.Visible = on
				end
				if on then
					-- (On the sign, which moves as we close in; then over the road, bigger, jolted on by each
					-- colour. It changes size once, as the door goes, and never slides between sizes.)
					-- (It leaves the sign once that has gone by.)
					local free = away and since > 0.2
					local size = if free then 72 else 50
					if odds.TextSize ~= size then
						odds.TextSize = size
						local line = odds:FindFirstChildOfClass("UIStroke")
						if line then
							line.Thickness = if free then 6 else 4
						end
					end
					odds.Position = UDim2.fromOffset(cx, cy + (if not free then (SIGN_Y + 2) * math.min(zoom, 1.25) elseif upright() then -406 else -250))
					-- (On a log scale, so each colour adds as much as the last; there a moment before
					-- the door goes, so the last number can be read. The words are set only when they
					-- change, and at most 15 times a second: drawing new words is the dear part.)
					local k = math.min(1, math.floor((t - SHAKE_AT) * 15) / 15 / (arrive - SHAKE_AT) / 0.92)
					local v = math.max(2, x ^ (0.12 + 0.88 * smooth(clamp01(k))))
					local words = `1 in {RollOdds.short(if k >= 1 then x else math.floor(v))}`
					if words ~= shownOdds then
						shownOdds = words
						odds.Text = words
					end
					local shade = colorOf(step, SHAKE_AT):Lerp(WHITE, if free then 0.8 else 0.35) -- (nearly white over a sky of any colour)
					if odds.TextColor3 ~= shade then
						odds.TextColor3 = shade
					end
				end
			end

			-- The screen: a thud with every knock, and the big one.
			local thud = SHAKE[level] * (if shut then jolt * 0.45 + charge ^ 2 * 0.12 * (1 - hush) elseif arrived < 0 then (1 - seg(since, 0, 0.3)) ^ 2 + 0.3 * seg(since, 0, ride) ^ 2 else math.max((1 - seg(arrived, 0, 0.35 + level * 0.08)) ^ 2, if landing >= 0 then 0.6 * (1 - seg(landing, 0, 0.3)) ^ 2 else 0))
			s.holder.Position = UDim2.new(0.5, math.sin(t * 47) * thud, 0.5, math.cos(t * 59) * thud)

			-- Sounds and paper, once each.
			if not live then
				return
			end
			if shut and t >= SHAKE_AT and step > knocked then -- (each knock)
				knocked = step
				pcall(Sfx.rescue.clunk)
			end
			if shut and step > fired and t >= SHAKE_AT + 0.05 then
				fired = step
				-- (The glockenspiel climbs with it.)
				pcall(Sfx.rescue.tick, step * 1.6)
			end
			if hush > 0 and not sucked then
				sucked = true
				pcall(Sfx.roll.riser, HUSH)
			end
			if not shut and not went then
				went = true
				pcall(Sfx.rescue.clunk)
				pcall(Sfx.crate.open, "garage")
				pcall(Sfx.roll.riser, ride)
			end
			if arrived >= 0 and not boomed then
				boomed = true
				pcall(Sfx.roll.reveal, RANKS[level])
				if level >= 5 then
					pcall(Sfx.play, "firework-boom", { volume = 0.7 })
				end
			end
			if landing >= 0 and not papered then
				papered = true
				local c = Juice.centerOf(s.holder)
				if c then
					Juice.confetti(c, { count = 14 + level * 10, power = 0.8 + level * 0.08, spread = 4.2, quiet = level >= 5 })
				end
			end
			if t >= s.title + 0.12 and not landed then
				landed = true
				pcall(Sfx.rescue.fanfare, level >= 3)
				if level >= 2 then
					Juice.celebrate(if level >= 6 then 3 elseif level >= 4 then 2 else 1)
				end
			end
			if fireworks < FIREWORKS[level] and t >= s.title + 0.7 + fireworks * 0.5 then
				fireworks += 1
				-- To either side of the card, never over it.
				local view = if workspace.CurrentCamera then workspace.CurrentCamera.ViewportSize else Vector2.new(1280, 720)
				local side = if fireworks % 2 == 0 then 0.16 else 0.84
				local at = Vector2.new(view.X * (side + (scatter(fireworks, 3) - 0.5) * 0.16), view.Y * (0.2 + 0.4 * scatter(fireworks, 5)))
				local hue = scatter(fireworks, 1)
				local paper = { Color3.fromHSV(hue, 0.65, 1):ToHex(), Color3.fromHSV((hue + 0.08) % 1, 0.4, 1):ToHex(), "ffffff" }
				Juice.confetti(at, { count = 26, power = 0.55, spread = 4.2, colors = paper, quiet = true })
				Juice.sparkles(at, { count = 6, spread = 2, quiet = true })
				pcall(Sfx.play, "firework-boom", { volume = 0.3, speed = 0.9 + 0.3 * hue })
			end
		end
	end
end

return RollShow
