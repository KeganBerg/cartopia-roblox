--!strict
-- The outside of a venue's grandstand: the long wall its seats turn their backs on, which is what
-- everyone driving past or walking in sees first. Until 2026-12-28 these were bare concrete, up to
-- 480 studs of it (the drag strip, the derby bowl, the Hub Circuit, the soccer pitch).
--
-- StandBack.dress lays over such a wall: a plinth, piers every bay with a cap and a rain pipe down
-- some, the venue's colours in a painted band, louvred vents to the walk behind the seats, numbered
-- gates with their shutters down and a lamp over each, a cornice, and the venue's name on lit
-- boards. Nothing here is solid enough to matter: it all sits within 1.2 studs of the wall.

local SignText = require(script.Parent:WaitForChild("SignText")) :: any

local StandBack = {}

local M = Enum.Material
local BAY = 28 -- the piers' spacing, about
local GATE_W, GATE_H = 10, 9

export type Options = {
	colour: Color3, -- the painted band, the cornice and the gates' heads
	trim: Color3, -- the thin line under the band, the boards' frames
	wall: Color3, -- the plinth and piers
	names: { { a: number, w: number, text: string } }?, -- boards: middle along the wall, width, words
	skip: { { number } }?, -- { from, to } along the wall kept clear (stairs, posts)
	nameY: number?, -- the boards' middle (default: a little over the gates' lamps)
}

local STEEL = Color3.fromHex("#5b6570")
local SHUTTER = Color3.fromHex("#8c97a1")
local DARK = Color3.fromHex("#15191e")
local LAMP = Color3.fromHex("#ffe9b8")

local function words(board: BasePart, text: string, colour: Color3)
	local PPS = 20
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = PPS
	gui.LightInfluence = 0.4
	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Text = text
	label.TextScaled = true
	label.Font = Enum.Font.LuckiestGuy
	label.TextColor3 = colour
	SignText.pad(label, board.Size.X * PPS, board.Size.Y * PPS, 0.14)
	SignText.mark(label, "LuckiestGuy")
	label.Parent = gui
	gui.Parent = board
end

-- `foot`: the wall's foot at its middle, +X along it, +Z out of it (away from the seats). `len`,
-- `top`: the wall's length and height.
function StandBack.dress(parent: Instance, foot: CFrame, len: number, top: number, o: Options): Model
	local m = Instance.new("Model")
	m.Name = "StandBack"
	-- (a0..a1 along, y0..y1 up, `out` proud of the wall.)
	local function box(name: string, a0: number, a1: number, y0: number, y1: number, out: number, colour: Color3, mat: Enum.Material?): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.CastShadow = false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		-- (Set a little into the wall, so no face lies level with it.)
		p.Size = Vector3.new(a1 - a0, y1 - y0, out + 0.2)
		p.CFrame = foot * CFrame.new((a0 + a1) / 2, (y0 + y1) / 2, (out - 0.2) / 2)
		p.Color = colour
		p.Material = mat or M.SmoothPlastic
		p.Parent = m
		return p
	end
	local function clear(a0: number, a1: number): boolean
		for _, s in (o.skip or {}) :: { any } do
			if a1 > s[1] and a0 < s[2] then
				return false
			end
		end
		return true
	end
	-- A strip along the whole wall, broken where it's kept clear.
	local function run(name: string, y0: number, y1: number, out: number, colour: Color3, mat: Enum.Material?)
		local cuts = table.clone(o.skip or {})
		table.sort(cuts, function(a, b)
			return a[1] < b[1]
		end)
		local last = len / 2 - 0.3 -- (just short of the corners, so no end lies level with the wall's)
		local a = -last
		for _, s in cuts do
			if s[1] > a + 0.5 then
				box(name, a, math.min(s[1], last), y0, y1, out, colour, mat)
			end
			a = math.max(a, s[2])
		end
		if last > a + 0.5 then
			box(name, a, last, y0, y1, out, colour, mat)
		end
	end

	local wall = o.wall
	local bays = math.max(2, math.floor(len / BAY + 0.5))
	local bay = len / bays
	-- The band sits over the gates' heads on a tall wall, under the cornice on a low one.
	local bandY = math.min(GATE_H + 3.4, top - 4.2)
	run("Plinth", -0.4, 1.5, 0.5, wall:Lerp(DARK, 0.3), M.Concrete)
	run("Band", bandY, bandY + 2, 0.14, o.colour)
	run("BandLine", bandY - 0.45, bandY, 0.2, o.trim)
	run("Cornice", top - 1.3, top + 0.2, 0.75, o.colour)
	run("CorniceLine", top - 1.65, top - 1.3, 0.5, o.trim)
	for k = 0, bays do
		local a = -len / 2 + k * bay
		local a0, a1 = math.max(-len / 2 + 0.12, a - 1.1), math.min(len / 2 - 0.12, a + 1.1)
		if clear(a0, a1) then
			box("Pier", a0, a1, 0, top - 1.65, 0.8, wall, M.Concrete)
			box("PierFoot", a0 - 0.2, a1 + 0.2, -0.4, 2, 1, wall:Lerp(DARK, 0.3), M.Concrete)
			if k % 3 == 1 then
				-- A rain pipe beside the pier, with its hopper under the cornice.
				box("RainPipe", a1 + 0.3, a1 + 0.8, 0.4, top - 3, 0.6, STEEL, M.Metal)
				box("RainHopper", a1 + 0.05, a1 + 1.05, top - 3, top - 1.7, 0.7, STEEL, M.Metal)
			end
		end
	end
	local function named(a0: number, a1: number): boolean
		for _, n in (o.names or {}) :: { any } do
			if a1 > n.a - n.w / 2 - 0.6 and a0 < n.a + n.w / 2 + 0.6 then
				return true
			end
		end
		return false
	end
	local nameY = o.nameY or math.min(top - 5.4, bandY + 6)
	local low = nameY - 3.4 < GATE_H + 3.4 -- (a low wall: the boards take the gates' place)
	local gate = 0
	for k = 0, bays - 1 do
		local c = -len / 2 + (k + 0.5) * bay
		if low and named(c - bay * 0.35, c + bay * 0.35) then
			continue
		end
		if k % 3 == 1 and clear(c - GATE_W / 2 - 1, c + GATE_W / 2 + 1) then
			-- A gate: a dark opening round a ribbed shutter, its frame, its number under a lamp.
			gate += 1
			local h = GATE_W / 2
			box("GateFrame", c - h - 0.6, c + h + 0.6, 0, GATE_H + 0.5, 0.55, STEEL, M.Metal)
			box("GateShutter", c - h, c + h, 0.1, GATE_H, 0.62, SHUTTER, M.Metal)
			for r = 1, 7 do
				local y = r * GATE_H / 8
				box("GateRib", c - h, c + h, y - 0.07, y + 0.07, 0.72, STEEL, M.Metal)
			end
			box("GateBar", c - h, c + h, 0.1, 0.6, 0.8, DARK, M.Metal)
			local head = box("GateSign", c - 3.6, c + 3.6, GATE_H + 0.7, GATE_H + 2.7, 0.7, o.colour)
			words(head, `GATE {gate}`, Color3.new(1, 1, 1))
			box("GateLampArm", c - 0.12, c + 0.12, GATE_H + 3.1, GATE_H + 3.3, 1.5, STEEL, M.Metal)
			local lamp = box("GateLamp", c - 1.6, c + 1.6, GATE_H + 2.85, GATE_H + 3.1, 1.6, LAMP, M.Neon)
			lamp.Size = Vector3.new(3.2, 0.25, 0.8)
			lamp.CFrame = foot * CFrame.new(c, GATE_H + 2.97, 1.2)
		else
			-- Louvres to the walk behind the seats: a dark opening, a frame and slats.
			for _, s in { -1, 1 } do
				local v = c + s * bay * 0.2
				local w = bay * 0.13
				if clear(v - w - 0.5, v + w + 0.5) then
					local y0, y1 = 4, math.min(8.4, bandY - 1.2)
					box("VentFrame", v - w - 0.4, v + w + 0.4, y0 - 0.4, y1 + 0.4, 0.3, STEEL, M.Metal)
					box("VentHole", v - w, v + w, y0, y1, 0.36, DARK)
					for r = 0, 3 do
						local slat = box("VentSlat", v - w, v + w, y0, y0 + 0.2, 0.6, SHUTTER, M.Metal)
						slat.Size = Vector3.new(w * 2, 0.14, 0.75)
						slat.CFrame = foot * CFrame.new(v, y0 + (r + 0.5) * (y1 - y0) / 4, 0.42) * CFrame.Angles(math.rad(38), 0, 0)
					end
				end
			end
		end
	end
	for _, n in (o.names or {}) :: { any } do
		local y = nameY
		local a0, a1 = n.a - n.w / 2, n.a + n.w / 2
		box("NameFrame", a0 - 0.45, a1 + 0.45, y - 3.05, y + 3.05, 0.95, o.trim, M.Metal)
		words(box("NameBoard", a0, a1, y - 2.6, y + 2.6, 1.05, DARK:Lerp(o.colour, 0.35)), n.text, Color3.new(1, 1, 1))
		for s = -1, 1 do
			local a = n.a + s * n.w * 0.34
			box("NameLampArm", a - 0.14, a + 0.14, y + 3.3, y + 3.55, 2.1, STEEL, M.Metal)
			local lamp = box("NameLamp", a - 1.4, a + 1.4, y + 3.05, y + 3.3, 2.2, LAMP, M.Neon)
			lamp.Size = Vector3.new(2.8, 0.25, 0.7)
			lamp.CFrame = foot * CFrame.new(a, y + 3.2, 1.9)
		end
	end
	m.Parent = parent
	return m
end

return StandBack
