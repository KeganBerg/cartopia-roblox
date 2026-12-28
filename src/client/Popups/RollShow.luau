--!strict
-- The Lucky Roll's new-best celebration (Kegan, 2026-12-28: "the less likely the item, the crazier
-- the animation should be"): what plays round Popups/PackOpen's orb and card, in eight levels set
-- by the roll's "1 in X". Each level keeps everything the one below has and adds to it:
--
--   1  under 1 in 100     the orb cracks open at once
--   2  1 in 100           sparks drawn into the orb, a shockwave
--   3  1 in 1,000         the orb climbs through the rarity colours, a pulse and a higher note at each
--   4  1 in 10,000        the sky goes dark, a star ring turns round the orb, the screen shakes
--   5  1 in 100,000       lightning, a pillar of light, fireworks
--   6  1 in 1,000,000     a galaxy forms behind it, stars streaking past
--   7  1 in 10,000,000    everything is sucked in and goes quiet, then blows, in rainbow
--   8  1 in 100,000,000   comets circle the card, and the fireworks don't stop for a long while
--
-- Every piece is placed from t alone (PackOpen's timeline), so any moment can be drawn and checked:
-- CASES=level5 lune run tools/emulate/packopen.luau. Every picture is soft (tools/auratex). Reduced
-- Motion shows the settled card; Reduce flashing keeps the lightning slow and faint.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Ui = require(script.Parent.Parent.Ui)
local Motion = require(script.Parent.Parent.Motion)
local Juice = require(script.Parent.Parent.Juice)
local Sfx = require(script.Parent.Parent.Sounds.Sfx) :: any
local RollOdds = require(Shared:WaitForChild("RollOdds")) :: any
local Pictures = require(Shared:WaitForChild("Pictures")) :: any
local Tex = require(Shared:WaitForChild("AuraTextures")) :: any

local RollShow = {}

local FROM = { 0, 100, 1e3, 1e4, 1e5, 1e6, 1e7, 1e8 }
local HEADS = { "New best roll!", "New best roll!", "Great roll!", "Incredible roll!", "Insane roll!", "Unreal roll!", "Impossible roll!", "Beyond impossible!" }
-- The colours the orb climbs through on its way to the prize's own.
local CLIMB = { "#b8c2cc", "#3cc85a", "#2f8bff", "#a64dff", "#ffb300", "#ff3d7f", "#7df9ff" }
local RANKS = { "uncommon", "rare", "epic", "legendary", "mythic", "celestial", "divine", "divine" }

-- By level: sparks drawn in (and streaming out after), shockwaves, shake (HUD units), lightning
-- arcs, fireworks.
local MOTES = { 0, 10, 14, 18, 24, 32, 40, 46 }
local WAVES = { 1, 1, 2, 2, 3, 4, 5, 6 }
local SHAKE = { 0, 0, 4, 7, 10, 14, 18, 22 }
local ARCS = { 0, 0, 0, 0, 3, 5, 6, 8 }
local FIREWORKS = { 0, 0, 0, 0, 3, 6, 10, 16 }

local WHITE = Color3.new(1, 1, 1)
local SHAKE_AT = 0.42 -- PackOpen's T.shake: the orb has landed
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

-- How long the orb charges, landing to burst: a step for each colour, each a little longer.
local function stepAt(i: number): number -- when step i starts, after the landing
	return (i - 1) * 0.36 + (i - 1) * (i - 2) * 0.02
end
function RollShow.charge(level: number): number
	return stepAt(level + 1) + (if level >= 7 then HUSH else 0) + 0.1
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
-- A steady scatter, the same every time: 0..1 for piece i.
local function scatter(i: number, k: number): number
	return (i * 0.61803398875 * k + k * 0.37) % 1
end

export type Stage = {
	back: Frame, -- the whole screen, behind everything on the card's stage
	holder: Frame, -- W x H, the stage itself (its Position is the scene's to shake)
	W: number,
	H: number,
	mid: number, -- the orb's centre line
	reach: number, -- from the orb to the screen's furthest corner, in the stage's units
	burst: number, -- when the orb cracks
	title: number, -- when the title lands
	paint: (Color3) -> (), -- the orb's (and its glow's) colour
}

-- Builds level `level` for a prize of 1 in x in `color`. Returns PackOpen's scene: it draws the
-- moment t and gives back the orb's extra scale.
function RollShow.scene(level: number, x: number, color: Color3, rainbow: boolean?): (Stage) -> (number, boolean) -> number
	return function(s: Stage)
		local holder = s.holder
		local cx, cy = s.W / 2, s.mid
		local R = s.reach
		local quietAt = s.burst - (if level >= 7 then HUSH else 0)
		local calm = Motion.calmFlash()
		local cycling = level >= 7 or rainbow == true

		local function pic(key: string, z: number, tint: Color3?): ImageLabel
			local img = Ui.new("ImageLabel", { Name = "Show_" .. key, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(cx, cy), BackgroundTransparency = 1, ImageColor3 = tint or WHITE, ImageTransparency = 1, Visible = false, ZIndex = z, Parent = holder }) :: ImageLabel
			local tex = Tex[key]
			if tex and tex.id ~= 0 then
				Pictures.set(img, "Image", tex.id)
			end
			return img
		end
		-- Places a picture: centre, size, turn, strength (0 hides it).
		local function put(img: ImageLabel, px: number, py: number, w: number, h: number, rot: number, a: number, tint: Color3)
			img.Visible = a > 0.01
			if a > 0.01 then
				img.Position = UDim2.fromOffset(px, py)
				img.Size = UDim2.fromOffset(w, h)
				img.Rotation = rot
				img.ImageTransparency = 1 - math.min(a, 1)
				img.ImageColor3 = tint
			end
		end

		-- The night behind it (level 4 up), over the HUD and the town.
		-- (A plain dark with a wide round glow in the prize's colour: no bands across the screen.)
		local sky: Frame? = nil
		local halo: ImageLabel? = nil
		if level >= 4 then
			sky = Ui.new("Frame", { Name = "Sky", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromHex("#05060f"):Lerp(color, 0.05), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 1, Parent = s.back })
			halo = pic("glow", 0)
		end
		local nebulas: { ImageLabel } = {}
		local wisps: { ImageLabel } = {}
		if level >= 6 then
			nebulas = { pic("nebula", 0), pic("nebula", 0) }
			for i = 1, if level >= 8 then 6 elseif level == 7 then 5 else 4 do
				wisps[i] = pic("wisp", 0)
			end
		end
		local pillar = if level >= 5 then pic("pillar", 0) else nil
		local sigil = if level >= 4 then pic("ringstar", 2) else nil
		local boltRing = if level >= 6 then pic("ringbolt", 2) else nil
		local motes: { ImageLabel } = {}
		for i = 1, MOTES[level] do
			motes[i] = pic("spark", 3)
		end
		local pulses: { ImageLabel } = {}
		for i = 1, level do
			pulses[i] = pic("ring", 3)
		end
		local waves: { ImageLabel } = {}
		for i = 1, WAVES[level] do
			waves[i] = pic("shock", 4)
		end
		local arcs: { ImageLabel } = {}
		for i = 1, ARCS[level] do
			arcs[i] = pic("arc", 10)
			arcs[i].ImageRectSize = Vector2.new(256, 256)
		end
		-- Comets round the card: a bright head and a tail of fading sparks.
		local comets: { { ImageLabel } } = {}
		if level >= 8 then
			for i = 1, 3 do
				local tail = {}
				for k = 1, 9 do
					tail[k] = pic(if k == 1 then "star" else "glow", 5)
				end
				comets[i] = tail
			end
		end

		-- The odds climbing under the orb: "1 in 10" ... "1 in 25K".
		local oddsSize = 34 + level * 3
		local odds: TextLabel? = nil
		if x >= 2 then
			odds = Ui.text({ Name = "ShowOdds", Text = "", TextSize = oddsSize, TextColor3 = WHITE, Stroke = 4, StrokeColor = Ui.LINE, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(cx, cy + 196), Size = UDim2.fromOffset(s.W - 20, oddsSize + 14), Visible = false, ZIndex = 11, Parent = holder })
		end

		local function colorOf(step: number, t: number): Color3
			if step < level then
				return Color3.fromHex(CLIMB[step])
			end
			return if cycling then Color3.fromHSV((t * 0.22) % 1, 0.5, 1) else color
		end

		local fired = 0
		local boomed, landed, fireworks = false, false, 0
		local sucked = false
		return function(t: number, live: boolean): number
			local since = t - s.burst -- after the burst (negative before it)
			local charge = seg(t, SHAKE_AT, quietAt)
			local hush = if level >= 7 and since < 0 then smooth(seg(t, quietAt, s.burst - 0.08)) else 0
			local step = 1
			for i = 2, level do
				if t >= SHAKE_AT + stepAt(i) then
					step = i
				end
			end
			local tint = colorOf(step, t)
			local final = colorOf(level, t)
			local kick = 1

			-- ── The climb: each colour lands with a pulse, a note and a jolt ──
			s.paint(tint)
			for i, ring in pulses do
				local k = seg(t, SHAKE_AT + stepAt(i), SHAKE_AT + stepAt(i) + 0.55)
				local on = k > 0 and k < 1 and since < 0.2
				local size = 240 + (320 + i * 60) * out(k)
				put(ring, cx, cy, size, size, 0, if on then (1 - k) ^ 1.5 * 0.9 else 0, colorOf(i, t))
				if on and since < 0 then
					kick = math.max(kick, 1 + (0.08 + i * 0.012) * (1 - k) ^ 2)
				end
			end
			if live and since < 0 and step > fired and t >= SHAKE_AT then
				fired = step
				-- (The glockenspiel climbs with it.)
				pcall(Sfx.rescue.tick, step * 1.6)
			end
			-- Levels 7 and 8: it all collapses into a point before it blows.
			kick *= 1 + charge * 0.02 * level - hush * 0.8
			if live and hush > 0 and not sucked then
				sucked = true
				pcall(Sfx.roll.riser, HUSH)
			end

			if odds then
				odds.Visible = t >= SHAKE_AT and since < 0
				if odds.Visible then
					-- (On a log scale, so each colour adds as much as the last.)
					-- (There a moment before the burst, so the last number can be read.)
					local up = math.min(1, charge / 0.86)
					local v = math.max(2, x ^ (0.12 + 0.88 * smooth(up)))
					odds.Text = `1 in {RollOdds.short(if up >= 1 then x else math.floor(v))}`
					odds.TextColor3 = tint:Lerp(WHITE, 0.35)
					odds.TextTransparency = hush
					local st = odds:FindFirstChildOfClass("UIStroke")
					if st then
						st.Transparency = hush
					end
				end
			end

			-- ── Behind it ──
			if sky then
				sky.BackgroundTransparency = 1 - (0.35 + 0.5 * smooth(charge) + 0.12 * hush) * smooth(seg(t, 0, 0.5))
			end
			local settle = out(seg(since, 0, 1.1))
			if halo then
				local size = R * (1.5 + 0.7 * settle)
				put(halo, cx, cy, size, size, 0, 0.32 * charge * (1 - hush) + 0.08 * settle, if since < 0 then tint else final)
			end
			for i, n in nebulas do
				local size = R * (1.5 + 0.15 * math.sin(t * 0.3 + i))
				local a = if since < 0 then 0.35 * charge * (1 - hush) else 0.35 + 0.25 * settle
				put(n, cx + math.cos(t * 0.13 + i * 3) * R * 0.18, cy + math.sin(t * 0.11 + i * 3) * R * 0.1, size, size, t * (if i == 1 then 5 else -4) + i * 130, a, if i == 1 then final:Lerp(WHITE, 0.2) else Color3.fromHSV((select(1, final:ToHSV()) + 0.14) % 1, 0.55, 1))
			end
			-- The galaxy's arms wind in as it charges, then swing out wide.
			for i, w in wisps do
				local size = if since < 0 then R * (1.5 - 1.05 * charge) * (1 - hush * 0.9) else R * (0.5 + 0.95 * settle)
				local turn = if since < 0 then t * 60 + charge * charge * 420 else s.burst * 60 + 420 + since * 26 + settle * 120
				put(w, cx, cy, size, size, turn + i * 360 / #wisps, if since < 0 then charge * 0.55 else 0.55 - 0.37 * settle, final:Lerp(WHITE, 0.25))
			end
			if pillar then
				local k = seg(since, 0, 0.35)
				local fade = 1 - smooth(seg(since, 0.5, 1.9))
				put(pillar, cx, cy, (160 + level * 70) * out(k) * (0.75 + 0.25 * fade), R * 2.2, 0, if since > 0 then 0.85 * k * (0.25 + 0.75 * fade) else 0, final:Lerp(WHITE, 0.45))
			end
			if sigil then
				local grow = if since < 0 then 330 + 90 * charge - 320 * hush else 420 + 420 * settle
				local a = if since < 0 then smooth(seg(t, SHAKE_AT, SHAKE_AT + 0.6)) * 0.85 else 0.85 - 0.45 * settle
				put(sigil, cx, cy, grow, grow, t * (18 + 40 * charge), a, (if since < 0 then tint else final):Lerp(WHITE, 0.3))
			end
			if boltRing then
				local grow = if since < 0 then 460 + 100 * charge - 440 * hush else 560 + 560 * settle
				put(boltRing, cx, cy, grow, grow, -t * (24 + 50 * charge), if since < 0 then charge * 0.8 else 0.75 - 0.45 * settle, (if since < 0 then tint else final):Lerp(WHITE, 0.2))
			end

			-- Sparks: drawn into the orb, faster and faster; after the burst, streaking out past the card.
			for i, m in motes do
				local ang = scatter(i, 1) * math.pi * 2
				local speed = 0.55 + scatter(i, 2) * 0.5
				local ph = scatter(i, 3)
				local dist, a, long
				if since < 0 then
					local k = (t * speed * (0.8 + level * 0.06) + ph) % 1
					dist = 110 + (R * 0.75) * (1 - k) ^ 1.6
					a = math.sin(k * math.pi) * smooth(seg(t, SHAKE_AT * 0.6, SHAKE_AT + 0.4)) * (1 - hush)
					long = 1.4 + k * 1.6
				else
					-- (Levels 2 to 5 throw them out once; 6 up keep streaming, slower once settled.)
					local rate = speed * (1.5 - 0.95 * settle)
					local k = if level >= 6 then (since * rate + ph * 0.6) % 1 else clamp01(since * speed * 0.9)
					dist = 60 + R * 1.05 * (if level >= 6 then k ^ 1.4 else out(k))
					a = math.sin(clamp01(k * 0.94 + 0.06) * math.pi) * (if level >= 6 then 0.9 - 0.35 * settle else 1)
					long = 2 + 3 * (1 - settle * 0.6)
				end
				local size = 22 + scatter(i, 5) * 22 + level * 2
				put(m, cx + math.cos(ang) * dist, cy + math.sin(ang) * dist, size * long, size, math.deg(ang), a, (if cycling and since > 0 then Color3.fromHSV((scatter(i, 7) + t * 0.1) % 1, 0.45, 1) else (if since < 0 then tint else final):Lerp(WHITE, 0.45)))
			end

			-- Lightning round the orb as it nears the top, and once more as it blows.
			local beat = if calm then 0.3 else 0.09
			for i, arc in arcs do
				local tick = math.floor(t / beat + i * 0.37)
				local r = Random.new(tick * 31 + i * 977)
				local strength = if since < 0 then seg(charge, 0.45, 1) * (1 - hush) else 1 - seg(since, 0.1, 0.9)
				local lit = strength > 0 and r:NextNumber() < 0.35 + 0.45 * strength
				if lit then
					arc.ImageRectOffset = Vector2.new(r:NextInteger(0, 3) * 256, r:NextInteger(0, 3) * 256)
				end
				local ang = (i + r:NextNumber(-0.3, 0.3)) / #arcs * math.pi * 2
				local dist = if since < 0 then 150 else 190 + 260 * out(seg(since, 0, 0.6))
				local size = (190 + level * 22) * r:NextNumber(0.85, 1.25)
				put(arc, cx + math.cos(ang) * dist, cy + math.sin(ang) * dist, size, size, math.deg(ang) + r:NextNumber(-30, 30), if lit then (if calm then 0.4 else 0.95) * math.min(1, strength + 0.3) else 0, final:Lerp(WHITE, 0.55))
			end

			-- ── The burst ──
			for i, w in waves do
				local k = seg(since, (i - 1) * 0.13, (i - 1) * 0.13 + 0.85)
				local size = 160 + R * (1.5 + level * 0.1) * out(k)
				put(w, cx, cy, size, size, i * 47, if k > 0 and k < 1 then (1 - k) ^ 1.3 else 0, if i % 2 == 0 then WHITE else final)
			end
			for i, tail in comets do
				local a = smooth(seg(since, 0.5, 1.4))
				for k, c in tail do
					local at = t * 1.5 + i * math.pi * 2 / 3 - (k - 1) * 0.075
					local size = if k == 1 then 110 else 58 * (1 - k / 11)
					put(c, cx + math.cos(at) * 390, cy + math.sin(at) * 215 + math.cos(at) * 40 * (i - 2), size, size, t * 60, a * (if k == 1 then 1 else 0.75 * (1 - k / 10)), Color3.fromHSV((i / 3 + t * 0.08) % 1, if k == 1 then 0.12 else 0.5, 1))
				end
			end
			local shake = SHAKE[level] * (if since < 0 then charge ^ 2 * 0.3 * (1 - hush) else (1 - seg(since, 0, 0.35 + level * 0.08)) ^ 2)
			holder.Position = UDim2.new(0.5, math.sin(t * 71) * shake, 0.5, math.cos(t * 83) * shake)

			-- Sounds and paper, once each.
			if not live then
				return kick
			end
			if since >= 0 and not boomed then
				boomed = true
				pcall(Sfx.roll.reveal, RANKS[level])
				if level >= 5 then
					pcall(Sfx.play, "firework-boom", { volume = 0.7 })
				end
				local c = Juice.centerOf(holder)
				if c then
					Juice.confetti(c, { count = 20 + level * 14, power = 0.8 + level * 0.08, spread = 4.2, quiet = level >= 5 })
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
			return kick
		end
	end
end

return RollShow
