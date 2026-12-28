--!strict
-- The nightclub's life, as the web game's scene/ClubLife.tsx draws it, shown only while the club
-- is open (at night): people dancing on the rooftop floor (5 at level 1, more as it levels up, up
-- to 15), the bouncer by his podium at the velvet rope, and two searchlights sweeping the sky.
--
-- The dancers and the bouncer are townspeople (client/TownLife's figures, faces and all). The
-- dancers bob on the beat, turn about and throw their arms up, some waving, some pumping low, some
-- clapping on the backbeat. The bouncer watches the line TownLife's townspeople form along the
-- rope (TownLife.clubDoor), squares up to whoever's at the front and waves them in with his right
-- arm when it's their turn; with no one waiting he keeps an eye up and down the street.
--
-- And the club's lights, as scene/clubLeds.ts and NewBuildings.tsx draw them after dark: every
-- window and the big LED front window show the same colour of the rainbow, all moving on to the
-- next colour together on every kick of the club's track and flashing with the music, each track
-- its own way (client/ClubBeat follows the recording you hear note by note); the rooftop dance
-- floor is a grid of glowing coloured tiles; the neon tubes light up; the front window's colour
-- washes the pavement. Dark glass and dim tiles by day. Under Rave Mode they take the rave's
-- colour and kick (client/Rave), as the web's TechnoLights.
--
-- Like SpeedwayLife it runs on this player's client only: parts are made once and moved each frame
-- with one BulkMoveTo, and not at all from further off than FAR studs or in the daytime.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Game = Shared:WaitForChild("Game")
local Catalog = require(Shared:WaitForChild("Models"):WaitForChild("Catalog")) :: any
local data = require(Game:WaitForChild("data")) :: any
local clock = require(Game:WaitForChild("clock")) :: any
local TownLife = require(script.Parent:WaitForChild("TownLife")) :: any
local ClubBeat = require(script.Parent:WaitForChild("ClubBeat")) :: any
local WindowLights = require(script.Parent:WaitForChild("WindowLights")) :: any

local ClubLife = {}

local S = Catalog.SCALE -- studs per web unit
local FAR = 1600
local HIDDEN = CFrame.new(0, -10000, 0)

-- ClubLife.tsx: the dancers' neon shirts and dark trousers.
local SHIRTS = { "#ff2bd6", "#00e5ff", "#ffea00", "#76ff03", "#ff6d00", "#fafafa", "#7c4dff", "#ff1744", "#18ffff", "#f50057" }
local PANTS = { "#212121", "#263238", "#3949ab", "#1a237e", "#4e342e", "#37474f" }
-- The club's shape (NewBuildings.tsx 'club'): 3.4 by 1.3 web units, its front at z0 + d/2, and the
-- rooftop dance floor over it.
local W, D, Z0 = 3.4, 1.3, -0.29
-- The bouncer: by his podium on the near side of the red carpet (lot units, clubLayout.ts),
-- across from the head of the line, a size bigger than everyone else.
local BOUNCER = { x = -1.44, z = 0.74, scale = 1.15 }
local QUEUE = { x = -0.5, z = 0.82 } -- the head of the line
local LAMP = { x = 1.45, z = -0.43 } -- the searchlights, on the roof's back corners
-- Where he faces: down the street toward the line, square on to whoever's at the front of the
-- rope, and his head turned to the door as he waves them in.
local FACE = { idle = 0.75, line = math.atan2(QUEUE.x - BOUNCER.x, QUEUE.z - BOUNCER.z), door = 0.65 }
-- Seconds his "go on in" wave takes: arm out, hold, back to his hands.
local WAVE = { up = 0.35, hold = 1.4, down = 0.5 }
-- The LED panels' dark backing (textures.ts ledGridTex/danceFloorTex), how the model draws them.
local LED_DARK = Color3.fromHex("#0d0618")
-- A town window's glass by day (shared/Models/Grand GLASS).
local WINDOW_GLASS = Color3.fromHex("#2a4a63")
-- The dance floor's tiles (textures.ts danceFloorTex), and the cells of each panel: the floor
-- shows its 4 x 4 tile picture twice across (2.9 x 0.94 web units), the front window one 4 x 4
-- grid of LED cells (1.9 x 0.4). Each cell fills 28 of every 32 pixels.
local DANCE = { "#ff2bd6", "#00e5ff", "#ffea00", "#7c4dff", "#76ff03", "#ff6d00" }
local DANCE_C: { Color3 } = {}
for i, hex in DANCE do
	DANCE_C[i] = Color3.fromHex(hex)
end
local FLOOR_CELL = { 2.9 / 8 * S, 0.94 / 4 * S }
local FRONT_CELL = { 1.9 / 4 * S, 0.4 / 4 * S }
local FILL = 28 / 32

-- Rave Mode's light (client/Rave.light), when it's on: set by ClubLife.start.
local raveNow: (() -> any)? = nil

-- Reduce flashing's colour, gliding round the colour wheel toward the one the music asks for
-- once a bar. (With flashing on, each kick's colour fades over around the kick itself,
-- ClubBeat.blend: a glide that only starts on the kick and runs over most of the beat lands
-- the colour well after the bass, which Kegan saw as out of sync.) The brightness flash rises
-- over a frame or two instead of in one.
local shown: { h: number, s: number, v: number }? = nil
local function glide(target: Color3, dt: number, beatMs: number): Color3
	local th, ts, tv = target:ToHSV()
	local c = shown
	if not c then
		shown = { h = th, s = ts, v = tv }
		return target
	end
	-- About a third of a beat to close most of the gap: still moving for most of the beat, and
	-- there by the next kick at any tempo.
	local tau = math.clamp(beatMs / 1000 * 0.3, 0.1, 0.24)
	local k = 1 - math.exp(-dt / tau)
	local dh = (th - c.h + 0.5) % 1 - 0.5
	c.h = (c.h + dh * k) % 1
	c.s += (ts - c.s) * k
	c.v += (tv - c.v) * k
	return Color3.fromHSV(c.h, c.s, c.v)
end
-- Flash strengths, rising over a few frames (a quick ease in) and settling back a little slower,
-- so a new note never drops the light in one frame.
local flashes = { w = 0, f = 0, floor = 0 }
local function ease(which: string, want: number, dt: number): number
	local was = flashes[which]
	local v = was + (want - was) * (1 - math.exp(-dt / (if want > was then 0.02 else 0.09)))
	flashes[which] = v
	return v
end

local function smooth(t: number): number
	return if t <= 0 then 0 elseif t >= 1 then 1 else t * t * (3 - 2 * t)
end

-- An arm's turn at the shoulder that points its hand along (x, y, z) in the figure's own frame
-- (facing +z): ClubLife.tsx aim(), as roll (out to the side) then pitch (forward is negative).
local function aim(x: number, y: number, z: number): (number, number)
	local l = math.sqrt(x * x + y * y + z * z)
	return math.asin(x / l), math.atan2(-z / l, -y / l)
end
local CLASP_R, CLASP_P = aim(-0.11, -0.18, 0.14)
local POINT_R, POINT_P = aim(0.7, 0.1, 0.7)
local function arm(roll: number, pitch: number): CFrame
	return CFrame.Angles(pitch, 0, 0) * CFrame.Angles(0, 0, roll)
end

-- Knees bent so the hips sit `dip` (figure units) lower: thighs forward, shins back.
local function bend(dip: number): { { number } }
	local reach = TownLife.THIGH + TownLife.SHIN
	local a = math.acos(math.clamp(1 - dip / reach, -1, 1))
	return { { -a, 2 * a }, { -a, 2 * a } }
end

local function part(parent: Instance, size: Vector3, color: Color3, transparency: number?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = HIDDEN
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.Transparency = transparency or 0
	p.Parent = parent
	return p
end

type Figure = any
-- The club's lights: the model's own neon tubes and windows (day look kept), and the LED cells
-- and dance floor tiles laid over its dark LED panels.
type Leds = {
	tubes: { { part: BasePart, day: Color3, night: Color3 } },
	windows: { { part: BasePart, color: Color3, material: Enum.Material, reflect: number, transparency: number } },
	front: { BasePart },
	floor: { { part: BasePart, color: Color3, tile: number } },
	wash: { SurfaceLight },
	key: string, -- what was last drawn, so an unchanged frame writes nothing
}
type Life = {
	model: Model,
	frame: CFrame,
	floor: { y: number, z: number, w: number, d: number },
	roofY: number,
	dancers: { Figure },
	spots: { { number } },
	bouncer: Figure,
	beams: { { holder: Part, beam: Beam } },
	closed: { SurfaceGui },
	leds: Leds,
	shown: boolean,
	heading: number,
	look: number,
	waved: number,
	wave: number,
}

-- A flat cell laid over a panel: `at` its middle, facing out along `out`.
local function cell(parent: Instance, at: CFrame, w: number, h: number, color: Color3): Part
	local p = part(parent, Vector3.new(w, h, 0.05), color)
	p.CFrame = at
	p:SetAttribute("ClubLit", true)
	return p
end

-- Finds the club model's lights and lays LED cells over its dark panels (the front window and
-- the dance floor: the model draws them as plain dark planes). Works for a merged club too: it
-- goes by each panel's own place and size.
local function buildLeds(m: Model, folder: Instance): Leds
	local leds: Leds = { tubes = {}, windows = {}, front = {}, floor = {}, wash = {}, key = "" }
	local hit = m:FindFirstChild("Hit") :: BasePart?
	local middle = if hit then hit.CFrame.Position else m:GetPivot().Position
	for _, d in m:GetDescendants() do
		if not d:IsA("BasePart") or d.Name == "Hit" then
			continue
		end
		-- Its daytime look, kept on it the first time it's seen (the club is looked through again
		-- whenever it's upgraded or moved, maybe after dark with its lights on).
		local kind = d:GetAttribute("ClubLit")
		if kind == nil then
			local h, sat, v = d.Color:ToHSV()
			if d.Material == Enum.Material.Neon and v < 0.5 and sat > 0.5 and d:FindFirstChildWhichIsA("SurfaceGui") == nil then
				kind = "tube"
			elseif d:HasTag("Window") then
				kind = "window"
			end
			if kind then
				-- A window the night lights (client/WindowLights) already lit warm: its glass is
				-- shared/Models/Grand's.
				local warm = kind == "window" and d.Material == Enum.Material.Neon
				d:SetAttribute("ClubLit", kind)
				d:SetAttribute("ClubColor", if warm then WINDOW_GLASS else d.Color)
				d:SetAttribute("ClubMaterial", if warm then "SmoothPlastic" else d.Material.Name)
				d:SetAttribute("ClubReflect", if warm then 0.4 else d.Reflectance)
				d:SetAttribute("ClubSeeThrough", d.Transparency)
			end
		end
		if kind == "tube" then
			-- A neon tube, drawn at its dim daytime glow (glowMats neon*): full colour after dark.
			local day = d:GetAttribute("ClubColor") :: Color3
			local h, sat = day:ToHSV()
			table.insert(leds.tubes, { part = d, day = day, night = Color3.fromHSV(h, math.min(1, sat * 0.9 + 0.1), 1) })
		elseif kind == "window" then
			-- The club's windows are LED panes (clubLeds.ts ledWindow), not someone's lamp
			-- (client/WindowLights leaves them be).
			local material = (Enum.Material :: any)[d:GetAttribute("ClubMaterial")] or Enum.Material.SmoothPlastic
			table.insert(leds.windows, { part = d, color = d:GetAttribute("ClubColor") :: Color3, material = material, reflect = d:GetAttribute("ClubReflect") :: number, transparency = d:GetAttribute("ClubSeeThrough") :: number })
		elseif d.Material == Enum.Material.SmoothPlastic and d:FindFirstChildWhichIsA("SurfaceGui") == nil then
			local c = d.Color
			local off = math.abs(c.R - LED_DARK.R) + math.abs(c.G - LED_DARK.G) + math.abs(c.B - LED_DARK.B)
			local size = d.Size
			-- The panel's thin side, and the two it spreads along.
			local axes = { { Vector3.xAxis, size.X }, { Vector3.yAxis, size.Y }, { Vector3.zAxis, size.Z } }
			table.sort(axes, function(a, b)
				return a[2] < b[2]
			end)
			if off > 0.012 or axes[2][2] < 2 then
				continue
			end
			local normal = d.CFrame:VectorToWorldSpace(axes[1][1])
			local floor = math.abs(normal.Y) > 0.7
			if floor then
				normal = if normal.Y < 0 then -normal else normal
			elseif normal:Dot(d.CFrame.Position - middle) < 0 then
				normal = -normal
			end
			local along = d.CFrame:VectorToWorldSpace(axes[3][1])
			local across = normal:Cross(along)
			local la, lb = axes[3][2], axes[2][2]
			local cellA = if floor then FLOOR_CELL[1] else FRONT_CELL[1]
			local cellB = if floor then FLOOR_CELL[2] else FRONT_CELL[2]
			local na, nb = math.max(1, math.floor(la / cellA + 0.5)), math.max(1, math.floor(lb / cellB + 0.5))
			local face = d.CFrame.Position + normal * (axes[1][2] / 2 + 0.04)
			local rot = CFrame.fromMatrix(Vector3.zero, along, across, normal)
			for i = 0, na - 1 do
				for j = 0, nb - 1 do
					local at = CFrame.new(face + along * ((i + 0.5) / na - 0.5) * la + across * ((j + 0.5) / nb - 0.5) * lb) * rot
					if floor then
						-- danceFloorTex: tile (i, j) of its 4 x 4 picture.
						local tile = ((i % 4) * 3 + (j % 4) * 2) % #DANCE
						local col = DANCE_C[tile + 1]
						table.insert(leds.floor, { part = cell(folder, at, la / na * FILL, lb / nb * FILL, LED_DARK:Lerp(col, 0.32)), color = col, tile = tile })
					else
						table.insert(leds.front, cell(folder, at, la / na * FILL, lb / nb * FILL, LED_DARK:Lerp(Color3.new(1, 1, 1), 0.32)))
					end
				end
			end
			if not floor then
				-- The window's light on the pavement (NewBuildings.tsx Wash washLed): its colour,
				-- thrown out from the wall and down onto the street.
				local holder = part(folder, Vector3.new(0.2, 0.2, 0.2), Color3.new(1, 1, 1), 1)
				holder.CFrame = CFrame.lookAt(face, face + normal - Vector3.yAxis * 0.6)
				local light = Instance.new("SurfaceLight")
				light.Face = Enum.NormalId.Front
				light.Range = math.max(12, la * 0.8)
				light.Angle = 80
				light.Brightness = 0
				light.Shadows = false
				light.Enabled = false
				light.Parent = holder
				table.insert(leds.wash, light)
			end
		end
	end
	return leds
end

local function newLife(m: Model, frame: CFrame, lvl: number, parent: Instance): Life
	local folder = Instance.new("Model")
	folder.Name = m.Name
	folder.Parent = parent
	local h = 1.3 + data.levelLift(lvl)
	local floor = { y = h + 0.15, z = Z0 + 0.06, w = W - 0.5, d = D - 0.36 }
	-- More dancers as the club levels up: 5 at level 1, 10 at level 10.
	local n = math.min(5 + math.floor(lvl / 2), 15)
	local dancers = {}
	local spots = {}
	-- Spots spread over the floor in a loose grid, the same every load.
	local cols = math.ceil(math.sqrt(n * (floor.w / floor.d)))
	local rows = math.ceil(n / cols)
	for i = 1, n do
		local c, r = (i - 1) % cols, (i - 1) // cols
		local jx, jz = math.sin((i - 1) * 12.9898) * 0.12, math.cos((i - 1) * 78.233) * 0.08
		spots[i] = { ((c + 0.5) / cols - 0.5) * floor.w * 0.8 + jx, floor.z + ((r + 0.5) / rows - 0.5) * floor.d * 0.6 + jz }
		-- The number first, so each dancer's look differs (a last letter apart hashes alike).
		local p = TownLife.person(`dancer{i}:{m.Name}`, "", { 0, 0 })
		p.type = "walker"
		p.colors.shirt = SHIRTS[(i - 1) % #SHIRTS + 1]
		p.colors.pants = PANTS[(i - 1) % #PANTS + 1]
		p.look.top = if p.look.top == "jacket" or p.look.top == "hoodie" then "tee" else p.look.top
		p.look.shorts = false
		dancers[i] = TownLife.figure(p, folder)
	end
	local b = TownLife.person(`{m.Name}:bouncer`, "", { 0, 0 })
	b.type = "walker"
	b.colors.shirt = "#4a4f5e"
	b.colors.pants = "#2e3039"
	b.look.top, b.look.hair, b.look.shorts, b.look.coat, b.look.shoes = "jacket", "buzz", false, "#212121", "#111111"
	local bouncer = TownLife.figure(b, folder, BOUNCER.scale)
	-- The searchlights: a cone of light from each lamp up into the sky (a Beam, widening from the
	-- lamp and fading out at the top), on a hidden part that turns to sweep it.
	local beams = {}
	for k = 1, 2 do
		local holder = part(folder, Vector3.new(0.2, 0.2, 0.2), Color3.new(1, 1, 1), 1)
		local a0 = Instance.new("Attachment")
		a0.Parent = holder
		local a1 = Instance.new("Attachment")
		a1.Position = Vector3.new(0, 7 * S, 0)
		a1.Parent = holder
		local beam = Instance.new("Beam")
		beam.Attachment0 = a0
		beam.Attachment1 = a1
		beam.Width0 = 0.1 * S
		beam.Width1 = 1 * S
		beam.FaceCamera = true
		beam.LightEmission = 1
		beam.LightInfluence = 0
		beam.Color = ColorSequence.new(Color3.fromHex("#d9c8ff"))
		beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 1) })
		beam.Segments = 1
		beam.Enabled = false
		beam.Parent = holder
		beams[k] = { holder = holder, beam = beam }
	end
	-- The CLOSED plaque on the door: only shown by day (NewBuildings.tsx clubSignMats).
	local closed = {}
	for _, d in m:GetDescendants() do
		if d:IsA("TextLabel") and d.Text == "CLOSED" then
			local gui = d:FindFirstAncestorWhichIsA("SurfaceGui")
			if gui then
				table.insert(closed, gui)
			end
		end
	end
	local leds = buildLeds(m, folder)
	return {
		model = folder,
		frame = frame,
		floor = floor,
		roofY = h + 0.135,
		dancers = dancers,
		spots = spots,
		bouncer = bouncer,
		beams = beams,
		closed = closed,
		leds = leds,
		shown = true,
		heading = FACE.idle,
		look = 0,
		waved = 0,
		wave = -99,
	}
end

-- The dancers' own beat count (scene/danceClock.ts): it runs at the track's tempo and eases onto
-- the music's steady beat grid, so a kick off the grid or a late cue never snaps every figure
-- into a new pose at once; hands go up on the claps quickly but not in one frame.
local phase, clap, ready = 0, 0, false
local function stepDance(dt: number, grid: number, bpm: number, clapNow: number)
	if not ready then
		phase = grid
		ready = true
		return
	end
	local adv = math.min(dt, 0.1) * bpm / 60
	local err = grid - (phase - math.floor(phase))
	err -= math.floor(err + 0.5)
	local fix = math.clamp(err * math.min(1, dt * 4), -adv * 0.5, adv * 0.5)
	phase += adv + fix
	clap += (clapNow - clap) * math.min(1, dt * 16)
end

-- One frame of a club's lights. `look`: the colour, how brightly the windows (w) and the front
-- window (f) flash, the dance floor's strength, and the night (0 by day). The dance floor's tiles
-- move one colour along their palette on every kick (floorStep), fading over with the windows'
-- colour (floorMix 0..1 from the step before), and glow brighter on the kick and the bass.
type Look = { colour: Color3, w: number, f: number, floor: number, floorStep: number, floorMix: number, night: number, rave: boolean }
local function lightLife(L: Life, look: Look)
	local leds = L.leds
	local n = look.night
	-- Neon's own glow is its colour: a flash of 1.6 or more is the brightest it gets.
	local function lit(c: Color3, g: number): Color3
		local k = math.clamp(g / 1.6, 0.35, 1) * n
		return Color3.new(c.R * k, c.G * k, c.B * k)
	end
	local q = function(x: number): number
		return math.floor(x * 40 + 0.5)
	end
	local key = `{look.colour:ToHex()}|{q(look.w * n)}|{q(look.f * n)}|{q(look.floor * n)}|{q(n)}|{look.floorStep}|{q(look.floorMix)}`
	if key == leds.key then
		return
	end
	leds.key = key
	local on = n > 0.02
	for _, t in leds.tubes do
		-- Under Rave Mode they hit with the kick too (TechnoLights.tsx).
		t.part.Color = if look.rave then lit(t.night, 0.9 + look.w) else t.day:Lerp(t.night, n)
	end
	for _, w in leds.windows do
		local p = w.part
		if on then
			p.Material = Enum.Material.Neon
			p.Reflectance = 0
			p.Transparency = 0
			p.Color = lit(look.colour, 0.75 + look.w)
		elseif p.Material ~= w.material then
			p.Material, p.Color, p.Reflectance, p.Transparency = w.material, w.color, w.reflect, w.transparency
		end
	end
	local frontColour = lit(look.colour, 0.9 + look.f)
	for _, c in leds.front do
		if on then
			c.Material = Enum.Material.Neon
			c.Color = frontColour
		else
			c.Material = Enum.Material.SmoothPlastic
			c.Color = LED_DARK:Lerp(Color3.new(1, 1, 1), 0.32)
		end
	end
	local nd = #DANCE_C
	local k = math.clamp(look.floor, 0.35, 1) * n
	for _, t in leds.floor do
		if on then
			t.part.Material = Enum.Material.Neon
			local c = DANCE_C[(t.tile + look.floorStep) % nd + 1]
			if look.floorMix < 1 then
				c = ClubBeat.hueLerp(DANCE_C[(t.tile + look.floorStep - 1) % nd + 1], c, look.floorMix)
			end
			t.part.Color = Color3.new(c.R * k, c.G * k, c.B * k)
		else
			t.part.Material = Enum.Material.SmoothPlastic
			t.part.Color = LED_DARK:Lerp(t.color, 0.32)
		end
	end
	for _, light in leds.wash do
		light.Enabled = on
		light.Color = look.colour
		light.Brightness = n * (0.85 + 0.35 * math.min(1.5, look.f))
	end
end

-- How the i-th dancer holds themselves: phase in beats, clap 1 on a clap and dying away, time in seconds.
local function dance(i: number, phase: number, clap: number, time: number): any
	local beat = phase * math.pi
	local dip = (1 - math.sin((phase - math.floor(phase)) * math.pi)) * 0.03
	local lift = if i % 3 == 0 then 2.6 - clap * 0.5 elseif i % 3 == 1 then 2.2 + math.sin(beat) * 0.5 else 1.1 + math.sin(beat * 2) * 0.4 + clap * 1.2
	local wave = math.sin(beat * 0.5 + i * 1.7) * 0.25
	local pump = if i % 3 == 2 then -0.5 - math.sin(beat * 2) * 0.3 else -0.15
	return {
		-- (Weight from foot to foot on the beat, the shoulders working against the hips, the head
		-- nodding along.)
		hip = TownLife.LEG - dip,
		sway = math.sin(beat + i) * 0.012,
		lean = dip * 1.2,
		twist = math.sin(beat + i) * 0.16,
		roll = -math.sin(beat + i) * 0.05,
		nod = dip * 4,
		look = math.sin(time * 0.9 + i * 2.1) * 0.35,
		legs = bend(dip),
		arms = { arm(-(lift - wave), pump), arm(lift + wave, pump) },
		elbows = { 0.35 + math.sin(beat * 2 + i) * 0.2, 0.35 - math.sin(beat * 2 + i) * 0.2 },
	}
end
ClubLife._dance = dance

local function stepLife(L: Life, time: number, dt: number, eye: Vector3?, night: number, open: boolean, list: { BasePart }, cfs: { CFrame })
	-- Searchlights sweep up and away from the club (out to the side and back), never across the roof.
	for k, b in L.beams do
		local on = night > 0.05
		if b.beam.Enabled ~= on then
			b.beam.Enabled = on
		end
		if on then
			local sd = if k == 1 then -1 else 1
			local rz = -sd * (0.3 + math.sin(time * 0.5 + (k - 1) * 2.2) * 0.25)
			local rx = -0.1 + math.cos(time * 0.37 + (k - 1)) * 0.15
			local at = L.frame * CFrame.new(sd * LAMP.x * S, (L.roofY + 0.24) * S, (Z0 + LAMP.z) * S)
			table.insert(list, b.holder)
			table.insert(cfs, at * CFrame.Angles(rx, 0, rz))
		end
	end
	if not open then
		if L.shown then
			L.shown = false
			for _, f in L.dancers do
				TownLife.hideFigure(f, list, cfs)
			end
			TownLife.hideFigure(L.bouncer, list, cfs)
		end
		return
	end
	L.shown = true
	-- The bouncer hears from the line at his rope (TownLife's bouncers()).
	local wall = os.clock()
	local door = TownLife.clubDoor(L.frame.Position)
	if door and door.admitted ~= L.waved then
		L.waved = door.admitted
		L.wave = wall
	end
	local since = wall - L.wave
	local waving = since < WAVE.up + WAVE.hold + WAVE.down
	local raise = smooth(since / WAVE.up) * (1 - smooth((since - WAVE.up - WAVE.hold) / WAVE.down))
	local waiting = door ~= nil and door.waiting
	local faceTo = if waving or waiting then FACE.line else FACE.idle
	local lookTo = if waving then FACE.door * raise
		elseif waiting then math.sin(time * 0.35) * 0.15
		else math.sin(time * 0.3) * 0.7 + math.sin(time * 0.71) * 0.2
	L.heading += (faceTo - L.heading) * math.min(1, dt * 3)
	L.look += (lookTo - L.look) * math.min(1, dt * 4)
	-- Left hand stays at the belt; the right sweeps out toward the door and back.
	local base = L.frame * CFrame.new(BOUNCER.x * S, 0, BOUNCER.z * S) * CFrame.Angles(0, L.heading, 0)
	TownLife.pose(L.bouncer, base, {
		hip = TownLife.LEG,
		lean = 0,
		twist = 0,
		nod = 0,
		look = L.look,
		legs = { { 0, 0 }, { 0, 0 } },
		arms = { arm(-CLASP_R, CLASP_P), arm(CLASP_R + (POINT_R - CLASP_R) * raise, CLASP_P + (POINT_P - CLASP_P) * raise) },
	}, eye, list, cfs)
	-- The dancers: knees bend on the beat; some wave their arms in the air, some keep them low and
	-- pump, and some throw their hands up on the claps.
	local floorY = L.floor.y * S
	for i, f in L.dancers do
		local spot = L.spots[i]
		local x = spot[1] + math.sin(time * 0.7 + i) * 0.05
		local z = spot[2] + math.cos(time * 0.6 + i * 2) * 0.04
		local heading = i * 1.3 + math.sin(time * 1.4 + i) * 0.9
		local at = L.frame * CFrame.new(x * S, floorY, z * S) * CFrame.Angles(0, heading, 0)
		TownLife.pose(f, at, dance(i, phase, clap, time), eye, list, cfs)
	end
end

---------------------------------------------------------------------------------------------------

-- Bars the dance floor has stepped on through breakdowns (ClubBeat.inBreak), and when it last did.
local breakSteps, breakBar, breakAt = 0, nil :: number?, -99
-- One frame of the club's light, the same for every club in every town (call once a frame): the
-- music's (the club's own track, or Rave Mode's from client/Rave while it's on).
function ClubLife.look(dt: number): Look
	local open = clock.isNight()
	local night = clock.nightAmount(clock.dayPhase())
	local wall = DateTime.now().UnixTimestampMillis
	local calm = Players.LocalPlayer ~= nil and Players.LocalPlayer:GetAttribute("CalmFlashing") == true
	local rave = raveNow and raveNow()
	if rave then
		stepDance(dt, rave.grid, rave.bpm, 0)
		local hit = if calm then 0.25 else rave.hit
		-- Rave Mode's colour already fades over on its beat (RaveTime.hue), as every light in town.
		shown = nil
		return { colour = rave.colour, w = ease("w", 1.6 * hit, dt), f = ease("f", 1.4 * hit, dt), floor = (0.8 + 1.6 * hit) / 2.4, floorStep = 0, floorMix = 1, night = night, rave = true }
	end
	local p = ClubBeat.pulse(wall)
	stepDance(dt, p.grid, p.bpm, p.env.clap)
	-- On the kick: the colour fades over in the few frames around each kick you hear
	-- (ClubBeat.fade), the windows and the dance floor's tiles together, and the floor pumps with
	-- the kick and the bass. Reduce flashing moves on once a bar: a slow glide over to it, and the
	-- floor holds a steady glow.
	if calm then
		local colour = glide(ClubBeat.colour(p, true), dt, p.beatMs * 4)
		return { colour = colour, w = ease("w", ClubBeat.glow(p, "w", true), dt), f = ease("f", ClubBeat.glow(p, "f", true), dt), floor = 1.3 / 1.6, floorStep = 0, floorMix = 1, night = if open then night else 0, rave = false }
	end
	shown = nil
	local floorStep, floorMix = ClubBeat.fade(p)
	-- Breakdowns: no kick to count, so the floor steps on once a bar (on the beat grid) instead,
	-- and keeps those bars so it never jumps back when the kick returns.
	local bar = p.beat // 4
	if ClubBeat.inBreak(p) then
		if breakBar ~= nil and bar ~= breakBar then
			breakSteps += 1
			breakAt = os.clock()
		end
		breakBar = bar
	else
		breakBar = nil
	end
	floorStep += breakSteps
	local since = os.clock() - breakAt
	if since < ClubBeat.BREAK_FADE then
		local f = since / ClubBeat.BREAK_FADE
		floorMix = math.min(floorMix, f * f * (3 - 2 * f))
	end
	return {
		colour = ClubBeat.blend(p),
		w = ease("w", ClubBeat.glow(p, "w", false), dt),
		f = ease("f", ClubBeat.glow(p, "f", false), dt),
		floor = ease("floor", ClubBeat.floor(p), dt),
		floorStep = floorStep,
		floorMix = floorMix,
		night = if open then night else 0,
		rave = false,
	}
end

-- Where a building model TownView drew stands: its middle on the ground, turned as it was turned.
local function frameOf(model: Model): CFrame?
	local hit = model:FindFirstChild("Hit") :: BasePart?
	local turn = model:GetAttribute("Turn")
	if not hit or type(turn) ~= "number" then
		return nil
	end
	local p = hit.CFrame.Position
	return CFrame.new(p.X, p.Y - hit.Size.Y / 2, p.Z) * CFrame.Angles(0, turn * math.pi / 2, 0)
end

-- Keeps a Life for every club in `town` (its Buildings folder); returns a function that looks for
-- new, moved or upgraded ones, and one that moves them all on (each frame).
-- The Vanguard Tower's penthouse (Landmark.tsx SuiteLights): its three floors of glass (marked Club
-- by shared/Models/Builder, on the part and on the building's model) glow the club's colour after dark, flashing as the
-- club's upper windows do, through the panes the web lights (WindowLights' night picture), and
-- Rave Mode's colour and kick while it's on, by day too, as every other light in town does then.
-- Its daytime look is kept on it (Pent*), and ClubLit keeps client/Rave and WindowLights off it.
type Pent = { parts: { BasePart }, key: string, on: boolean? }
local function penthouse(buildings: Instance, pent: Pent)
	local parts = {}
	for _, m in buildings:GetChildren() do
		if m:GetAttribute("Club") == nil then
			continue
		end
		for _, p in m:GetDescendants() do
			if p:IsA("BasePart") and p:GetAttribute("Club") ~= nil then
				if p:GetAttribute("ClubLit") == nil then
					p:SetAttribute("ClubLit", "penthouse")
					p:SetAttribute("PentColor", p.Color)
					p:SetAttribute("PentMaterial", p.Material.Name)
					p:SetAttribute("PentReflect", p.Reflectance)
				end
				table.insert(parts, p)
			end
		end
	end
	if #parts ~= #pent.parts then
		pent.key, pent.on = "", nil
	end
	pent.parts = parts
end
local function lightPenthouse(pent: Pent, look: Look)
	if #pent.parts == 0 then
		return
	end
	local n = if look.rave then 1 else look.night
	local on = n > 0.02
	local k = math.clamp((0.75 + look.w) / 1.6, 0.35, 1) * n
	local c = look.colour
	local colour = Color3.new(c.R * k, c.G * k, c.B * k)
	local key = if on then `{colour:ToHex()}` else "day"
	if key == pent.key then
		return
	end
	pent.key = key
	local flip = pent.on ~= on
	pent.on = on
	for _, p in pent.parts do
		if on then
			p.Material = Enum.Material.Neon
			p.Reflectance = 0
			p.Color = colour
		else
			p.Material = (Enum.Material :: any)[p:GetAttribute("PentMaterial")] or Enum.Material.SmoothPlastic
			p.Color = p:GetAttribute("PentColor") :: Color3
			p.Reflectance = (p:GetAttribute("PentReflect") :: number?) or 0
		end
		if flip then
			WindowLights.pictures(p, on)
		end
	end
end

-- `lazy` (another player's town): its clubs' dancers and LEDs are only made while the camera is
-- within reach of them, and dropped again once it's well away.
function ClubLife.attach(town: Folder, parent: Instance?, lazy: boolean?): (() -> (), (dt: number, given: Look?) -> (), () -> ())
	local buildings = town:WaitForChild("Buildings")
	local holder = Instance.new("Folder")
	holder.Name = "Clubs"
	holder.Parent = parent or workspace
	local lives: { [string]: { life: Life, key: string } } = {}
	local pent: Pent = { parts = {}, key = "" }

	local function scan()
		penthouse(buildings, pent)
		local seen = {}
		for _, m in buildings:GetChildren() do
			if not m:IsA("Model") or m:GetAttribute("Def") ~= "club" then
				continue
			end
			local frame = frameOf(m)
			if not frame then
				continue
			end
			if lazy then
				local cam = workspace.CurrentCamera
				local d = if cam then (cam.CFrame.Position - frame.Position).Magnitude else 0
				if d > FAR + (if lives[m.Name] then 500 else 300) then
					continue
				end
			end
			local lvl = (m:GetAttribute("Level") :: number?) or 1
			local key = `{lvl}|{frame}`
			seen[m.Name] = true
			local have = lives[m.Name]
			if have and have.key ~= key then
				have.life.model:Destroy()
				have = nil
			end
			if not have then
				lives[m.Name] = { life = newLife(m, frame, lvl, holder), key = key }
			end
		end
		for uid, have in lives do
			if not seen[uid] then
				have.life.model:Destroy()
				lives[uid] = nil
			end
		end
	end

	local time = 0
	local function step(dt: number, given: Look?)
		time += dt
		local open = clock.isNight()
		local night = clock.nightAmount(clock.dayPhase())
		local look = given or ClubLife.look(dt)
		lightPenthouse(pent, look)
		local cam = workspace.CurrentCamera
		local eye = if cam then cam.CFrame.Position else nil
		local list: { BasePart } = {}
		local cfs: { CFrame } = {}
		for _, have in lives do
			local life = have.life
			-- The CLOSED plaque, near or far.
			for _, gui in life.closed do
				if gui.Enabled ~= (night < 0.5) then
					gui.Enabled = night < 0.5
				end
			end
			if eye and (eye - life.frame.Position).Magnitude > FAR and not life.shown then
				continue
			end
			lightLife(life, look)
			stepLife(life, time, dt, eye, night, open and (not eye or (eye - life.frame.Position).Magnitude <= FAR), list, cfs)
		end
		if #list > 0 then
			workspace:BulkMoveTo(list, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end
	local function drop()
		holder:Destroy()
		table.clear(lives)
	end
	return scan, step, drop
end

function ClubLife.start()
	local Town = require(script.Parent.Town) :: any
	local Remote = require(script.Parent.Remote) :: any
	local Rave = require(script.Parent.Rave) :: any
	raveNow = Rave.light
	-- The lights follow the club recording you hear (client/Sounds/Club).
	local ok, Sounds = pcall(require, script.Parent:FindFirstChild("Sounds") :: any)
	if ok and type(Sounds) == "table" and Sounds.Club and Sounds.Club.where then
		ClubBeat.follow(Sounds.Club.where)
	end
	-- Every town's clubs (yours, and the other players' towns you can see or visit): each town's
	-- buildings are drawn by the server (TownView) the same way.
	type Attached = { scan: () -> (), step: (number, Look?) -> (), drop: () -> () }
	local attached: { [Instance]: Attached } = {}
	local function refresh()
		local towns = workspace:FindFirstChild("Towns")
		local mine = Town.folder()
		local seen = {}
		for _, f in (if towns then towns:GetChildren() else {}) do
			if not f:IsA("Folder") or not f:FindFirstChild("Buildings") then
				continue
			end
			seen[f] = true
			local a = attached[f]
			if not a then
				local scan, step, drop = ClubLife.attach(f, nil, f ~= mine)
				a = { scan = scan, step = step, drop = drop }
				attached[f] = a
				if f == mine then
					Remote.changed:Connect(function()
						if attached[f] then
							task.defer(a.scan)
						end
					end)
				end
			end
			a.scan()
		end
		for f, a in attached do
			if not seen[f] then
				a.drop()
				attached[f] = nil
			end
		end
	end
	local wait = 0
	RunService.RenderStepped:Connect(function(dt)
		dt = math.min(dt, 0.1)
		wait -= dt
		if wait <= 0 then
			wait = 1
			refresh()
		end
		if next(attached) == nil then
			return
		end
		-- One look a frame, shared by every club (the music is the same everywhere).
		local look = ClubLife.look(dt)
		for _, a in attached do
			a.step(dt, look)
		end
	end)
end

return ClubLife
