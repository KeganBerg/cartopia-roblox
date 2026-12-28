--!strict
-- The four crates (the Crate Depot, the Hub's Crate Carousel, the menu's tiles and every reward
-- picture that shows a crate). Each is its own thing, so it's known at a glance, small or far off:
--
--   Street   a pine shipping crate: planks of mixed tones, a braced frame, nails, steel straps,
--            rope handles and a paper label.
--   Garage   a green steel locker: ribbed shutter sides that roll down, steel posts with corner
--            castings, a hazard kick plate and two latches.
--   Gold     a treasure chest: gold plates in raised frames, dark wood straps, a barrel lid and a
--            big lock.
--   Diamond  a crystal vault: iridescent panes in an ice-silver frame, a cut diamond on each side
--            and crystals on the lid.
--
-- All four share the same skeleton (client/CrateScene opens it): `panels` are the front, back, left
-- and right sides, each hinged at its bottom outside edge, `loose` what flies off the front as it
-- bursts (a lock, a pair of latches), `lid` sits on top and `core` is the light inside, seen through the gaps.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SignText = require(Shared:WaitForChild("SignText")) :: any
local data = require(Shared:WaitForChild("Game"):WaitForChild("data")) :: any
local Skins = require(Shared:WaitForChild("Models"):WaitForChild("Skins"))
local Kit = require(script.Parent.CrateKit)

type Look = Kit.Look
type Node = Kit.Node
local node, block, cyl, hex, P = Kit.node, Kit.block, Kit.cyl, Kit.hex, Kit.P

local CrateModel = {}

-- Crate size (metres).
local S = 1.5
local H = S / 2
CrateModel.S = S

-- A piece that flies off the front: it hangs on the front's hinge, `at` its middle there (metres).
export type Loose = { node: Node, at: Vector3 }

export type CrateParts = {
	root: Node,
	base: Node,
	lid: Node,
	panels: { Node },
	loose: { Loose },
	core: BasePart,
	coreLight: PointLight,
	glows: { BasePart },
}

local M = Enum.Material
local FLAT = CFrame.Angles(math.pi / 2, 0, 0) -- a cylinder's round end facing out of a side
local TILT = CFrame.Angles(0, 0, math.pi / 4) -- a square stood on its corner

-- Words on the outside of a side: on a see-through plate, or (with `bg`) on a card.
local function words(folder: Instance, n: Node, w: number, h: number, x: number, y: number, z: number, text: string, ink: string, bg: string?)
	local p = block(folder, n, w, h, 0.012, x, y, z, { color = bg or ink, transparency = if bg then 0 else 1, shadow = false })
	local g = Instance.new("SurfaceGui")
	-- The side facing out of the crate (+Z, as the camera looks down -Z).
	g.Face = Enum.NormalId.Back
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 60
	g.LightInfluence = 1
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundColor3 = hex(bg or ink)
	t.BackgroundTransparency = if bg then 0 else 1
	t.BorderSizePixel = 0
	t.Text = text
	t.TextColor3 = hex(ink)
	t.TextScaled = true
	t.Font = Enum.Font.LuckiestGuy
	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0.12, 0), UDim.new(0.12, 0)
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0.06, 0), UDim.new(0.06, 0)
	pad.Parent = t
	SignText.mark(t, "LuckiestGuy")
	t.Parent = g
	g.Parent = p
end

-- What a design fills in: the crate's floor, each side (i: 1 front, 2 back, 3 left, 4 right), the
-- lid (its underside at y 0, its middle over the crate's) and the pieces that fly off the front.
type Design = {
	base: (f: Instance, n: Node) -> (),
	panel: (f: Instance, n: Node, i: number, glows: { BasePart }) -> (),
	lid: (f: Instance, n: Node, glows: { BasePart }) -> (),
	loose: { { at: Vector3, build: (f: Instance, n: Node) -> () } }?,
}
local DESIGN: { [string]: (def: any) -> Design } = {}

-- The corner posts stand on the front and back sides, closing the crate's corners.
local function posts(f: Instance, n: Node, i: number, w: number, look: Look)
	if i <= 2 then
		for _, s in { -1, 1 } do
			block(f, n, w, S, w, s * (H + 0.02), S / 2, -w / 2 + 0.1, look)
		end
	end
end

-- ── Street ───────────────────────────────────────────────────────────────────────────────────────

function DESIGN.street(def: any): Design
	local TONES = { "#c08a52", "#ad7843", "#c99762", "#b58049", "#a3703d" }
	local frame: Look = { color = "#8f5f33", material = M.Wood }
	local steel: Look = { color = "#6b7680", material = M.Metal }
	local nail: Look = { color = "#4b4f55", material = M.Metal, shadow = false }
	local rope: Look = { color = "#d8b57c", material = M.Fabric }
	return {
		base = function(f, n)
			for _, x in { -0.55, 0, 0.55 } do
				block(f, n, 0.18, 0.12, S + 0.1, x, 0.06, 0, frame)
			end
			block(f, n, S, 0.04, S, 0, 0.13, 0, { color = TONES[2], material = M.WoodPlanks })
		end,
		panel = function(f, n, i, _)
			-- Five planks with gaps (the glow shows through), each its own tone.
			local bh = (S - 0.02) / 5
			for b = 0, 4 do
				block(f, n, S - 0.04, bh - 0.03, 0.05, 0, 0.01 + bh * (b + 0.5), 0, { color = TONES[(b * 2 + i) % 5 + 1], material = M.Wood })
			end
			-- The frame: rails top and bottom, stiles or corner posts, and one brace across.
			for _, y in { 0.09, S - 0.09 } do
				block(f, n, S - 0.1, 0.18, 0.06, 0, y, 0.055, frame)
			end
			if i <= 2 then
				posts(f, n, i, 0.17, frame)
			else
				for _, s in { -1, 1 } do
					block(f, n, 0.16, S - 0.36, 0.058, s * 0.6, S / 2, 0.055, frame)
				end
			end
			-- Two steel straps down it.
			for _, x in { -0.36, 0.36 } do
				block(f, n, 0.075, S + 0.02, 0.02, x, S / 2, 0.097, steel)
			end
			local lean = if i % 2 == 1 then 1 else -1
			block(f, n, 0.15, 1.66, 0.045, 0, S / 2, 0.05, frame, CFrame.Angles(0, 0, lean * 0.79))
			for _, s in { -1, 1 } do
				for _, y in { 0.09, S - 0.09 } do
					cyl(f, n, 0.024, 0.02, s * 0.6, y, 0.09, nail, FLAT)
				end
			end
			if i == 1 then
				block(f, n, 0.78, 0.4, 0.03, 0, S * 0.5, 0.105, { color = "#c9b896", shadow = false })
				words(f, n, 0.74, 0.36, 0, S * 0.5, 0.127, string.upper(def.name):gsub(" ", "\n"), "#4a2f1a", "#f3e9d2")
			elseif i >= 3 then
				-- A rope handle, knotted at both ends.
				block(f, n, 0.42, 0.055, 0.055, 0, 0.86, 0.15, rope)
				for _, s in { -1, 1 } do
					block(f, n, 0.055, 0.16, 0.055, s * 0.2, 0.94, 0.13, rope, CFrame.Angles(0, 0, s * 0.2))
					cyl(f, n, 0.05, 0.07, s * 0.19, 1.02, 0.1, rope, FLAT)
				end
			else
				-- (A red sticker, on over the straps like the label in front.)
				block(f, n, 0.84, 0.3, 0.03, 0, 1.06, 0.105, { color = "#f3e9d2", shadow = false })
				words(f, n, 0.8, 0.26, 0, 1.06, 0.127, "FRAGILE", "#fff4e0", "#c0392b")
			end
		end,
		lid = function(f, n, _)
			for i = 0, 4 do
				block(f, n, S + 0.14, 0.06, (S + 0.14) / 5 - 0.025, 0, 0.03, -H - 0.07 + ((S + 0.14) / 5) * (i + 0.5), { color = TONES[(i * 3) % 5 + 1], material = M.Wood })
			end
			-- Two battens hold its planks together underneath, seen as it goes over.
			for _, z in { -0.42, 0.42 } do
				block(f, n, S - 0.24, 0.05, 0.16, 0, -0.02, z, frame)
			end
			for _, s in { -1, 1 } do
				block(f, n, 0.17, 0.06, S + 0.16, s * 0.66, 0.09, 0, frame)
				block(f, n, 0.075, 0.02, S + 0.17, s * 0.36, 0.07, 0, steel)
				for _, z in { -0.62, 0, 0.62 } do
					cyl(f, n, 0.024, 0.02, s * 0.66, 0.126, z, nail)
				end
				-- Steel corners.
				for _, z in { -1, 1 } do
					block(f, n, 0.2, 0.13, 0.2, s * (H + 0.01), 0.05, z * (H + 0.01), steel)
				end
			end
		end,
	}
end

-- ── Garage ───────────────────────────────────────────────────────────────────────────────────────

function DESIGN.garage(def: any): Design
	local dark: Look = { color = "#1d5c37", material = M.Metal }
	local rib: Look = { color = "#2f8f56", material = M.SmoothPlastic }
	local steel: Look = { color = "#aeb9c0", material = M.Metal }
	local cast: Look = { color = "#59646c", material = M.Metal }
	local black: Look = { color = "#23282c", material = M.SmoothPlastic }
	-- The two spring latches holding the lid.
	local loose = {}
	for _, s in { -1, 1 } do
		table.insert(loose, { at = Vector3.new(s * 0.42, S - 0.1, 0.12), build = function(f: Instance, n: Node)
			block(f, n, 0.15, 0.26, 0.05, s * 0.42, S - 0.09, 0.11, { color = "#eceff1", material = M.Metal })
			block(f, n, 0.09, 0.12, 0.04, s * 0.42, S - 0.13, 0.15, { color = "#ffc400", material = M.SmoothPlastic })
		end })
	end
	return {
		loose = loose,
		base = function(f, n)
			block(f, n, S + 0.04, 0.07, S + 0.04, 0, 0.115, 0, cast)
			for _, x in { -1, 1 } do
				for _, z in { -1, 1 } do
					block(f, n, 0.26, 0.1, 0.26, x * 0.6, 0.05, z * 0.6, black)
				end
			end
		end,
		panel = function(f, n, i, _)
			block(f, n, S - 0.06, S - 0.04, 0.04, 0, S / 2, 0, dark)
			-- The shutter's slats, with the light showing between them.
			for k = 0, 7 do
				block(f, n, S - 0.2, 0.105, 0.05, 0, 0.29 + k * 0.142, 0.035, rib)
			end
			block(f, n, S - 0.1, 0.12, 0.09, 0, S - 0.06, 0.045, steel)
			-- The kick plate's hazard stripes.
			for k = 0, 7 do
				block(f, n, 0.166, 0.17, 0.085, -0.581 + k * 0.166, 0.1, 0.045, { color = if k % 2 == 0 then "#ffc400" else "#23282c", material = M.SmoothPlastic })
			end
			posts(f, n, i, 0.18, steel)
			if i <= 2 then
				for _, s in { -1, 1 } do
					for _, y in { 0.1, S - 0.1 } do
						block(f, n, 0.23, 0.2, 0.23, s * (H + 0.02), y, 0.01, cast)
					end
				end
			end
			if i <= 2 then
				words(f, n, 0.86, 0.34, 0, 0.74, 0.075, if i == 1 then "GARAGE" else "PARTS", "#f4fff8", "#143d26")
			else
				-- A pull bar on a dark plate.
				block(f, n, 0.56, 0.24, 0.02, 0, 0.92, 0.07, black)
				block(f, n, 0.42, 0.05, 0.05, 0, 0.92, 0.14, steel)
				for _, s in { -1, 1 } do
					block(f, n, 0.05, 0.05, 0.08, s * 0.185, 0.92, 0.1, steel)
				end
			end
		end,
		lid = function(f, n, _)
			block(f, n, S + 0.16, 0.12, S + 0.16, 0, 0.06, 0, steel)
			-- Its underside: a sunk dark panel with stiffening ribs.
			block(f, n, S - 0.16, 0.03, S - 0.16, 0, -0.01, 0, dark)
			for k = -1, 1 do
				block(f, n, S - 0.24, 0.04, 0.12, 0, -0.03, k * 0.4, steel)
			end
			block(f, n, S - 0.04, 0.05, S - 0.04, 0, 0.14, 0, dark)
			for k = 0, 5 do
				block(f, n, S - 0.2, 0.05, 0.13, 0, 0.18, -0.55 + k * 0.22, rib)
			end
			for _, s in { -1, 1 } do
				for _, z in { -1, 1 } do
					block(f, n, 0.25, 0.17, 0.25, s * H, 0.08, z * H, cast)
				end
			end
		end,
	}
end

-- ── Gold ─────────────────────────────────────────────────────────────────────────────────────────

function DESIGN.gold(_def: any): Design
	local plate: Look = { color = "#f3a712", material = M.SmoothPlastic, reflect = 0.08 }
	local rail: Look = { color = "#ffcf45", material = M.SmoothPlastic, reflect = 0.14 }
	local deep: Look = { color = "#b46d0a", material = M.SmoothPlastic, reflect = 0.05 }
	local wood: Look = { color = "#6b2f14", material = M.Wood }
	local rivet: Look = { color = "#fff0b0", material = M.SmoothPlastic, reflect = 0.2, shadow = false }
	local velvet: Look = { color = "#8e1538", material = M.Fabric }
	local function gem(f: Instance, n: Node, r: number, y: number, z: number, glows: { BasePart })
		block(f, n, r * 1.7, r * 1.7, 0.05, 0, y, z, deep, TILT)
		table.insert(glows, block(f, n, r, r, 0.1, 0, y, z + 0.03, { color = "#ffd54f", material = M.Neon, shadow = false }, TILT))
	end
	return {
		-- The lock: a plate with a dark keyhole.
		loose = { { at = Vector3.new(0, 1.12, 0.1), build = function(f, n)
			block(f, n, 0.5, 0.52, 0.09, 0, 1.12, 0.09, rail)
			block(f, n, 0.38, 0.4, 0.05, 0, 1.12, 0.13, deep)
			cyl(f, n, 0.075, 0.03, 0, 1.17, 0.16, { color = "#2b1405" }, FLAT)
			block(f, n, 0.07, 0.17, 0.03, 0, 1.07, 0.16, { color = "#2b1405" })
		end } },
		base = function(f, n)
			block(f, n, S + 0.12, 0.1, S + 0.12, 0, 0.1, 0, rail)
			for _, x in { -1, 1 } do
				for _, z in { -1, 1 } do
					block(f, n, 0.24, 0.08, 0.24, x * 0.62, 0.04, z * 0.62, deep)
				end
			end
		end,
		panel = function(f, n, i, glows)
			-- Two plates with a gap for the light, sunk in a raised frame.
			block(f, n, S - 0.1, 0.66, 0.05, 0, 0.39, 0, plate)
			block(f, n, S - 0.1, 0.66, 0.05, 0, 1.1, 0, plate)
			for _, y in { 0.09, S - 0.08 } do
				block(f, n, S - 0.1, 0.17, 0.09, 0, y, 0.045, rail)
			end
			if i <= 2 then
				posts(f, n, i, 0.2, rail)
				for _, s in { -1, 1 } do
					for _, y in { 0.2, 0.56, 0.94, 1.3 } do
						cyl(f, n, 0.036, 0.03, s * (H + 0.02), y, 0.112, rivet, FLAT)
					end
				end
			else
				for _, s in { -1, 1 } do
					block(f, n, 0.15, S - 0.34, 0.088, s * 0.6, S / 2, 0.045, rail)
				end
			end
			-- Dark wood straps down it, and red velvet lining the inside.
			for _, x in { -0.4, 0.4 } do
				block(f, n, 0.15, S - 0.34, 0.03, x, S / 2, 0.045, wood)
			end
			for _, y in { 0.41, 1.09 } do
				block(f, n, S - 0.22, 0.58, 0.03, 0, y, -0.03, velvet)
			end
			if i ~= 1 then
				-- A raised diamond with a jewel in it.
				block(f, n, 0.5, 0.5, 0.05, 0, S / 2, 0.05, rail, TILT)
				gem(f, n, 0.18, S / 2, 0.08, glows)
			end
			if i >= 3 then
				-- A ring handle hung either side of it.
				block(f, n, 0.62, 0.06, 0.05, 0, 0.36, 0.13, rail)
				for _, s in { -1, 1 } do
					block(f, n, 0.06, 0.2, 0.05, s * 0.28, 0.44, 0.13, rail)
				end
			end
		end,
		lid = function(f, n, _)
			-- A barrel lid: slats round an arch (R deep, RISE high), arch-shaped ends and two straps.
			local R, RISE, N = H + 0.06, 0.46, 7
			block(f, n, S + 0.18, 0.1, S + 0.18, 0, 0.05, 0, rail)
			-- Lined with the same velvet, buttoned down in rows with gold studs.
			block(f, n, S - 0.14, 0.04, S - 0.14, 0, -0.01, 0, velvet)
			for ix = -1, 1 do
				for iz = -1, 1 do
					cyl(f, n, 0.05, 0.03, ix * 0.42, -0.035, iz * 0.42, rivet)
				end
			end
			local function at(a: number, k: number): (number, number)
				return -math.cos(a) * R * k, 0.09 + math.sin(a) * RISE * k
			end
			local function slats(w: number, x: number, k: number, thick: number, look: Look)
				for i = 1, N do
					local z0, y0 = at((i - 1) / N * math.pi, k)
					local z1, y1 = at(i / N * math.pi, k)
					local len = math.sqrt((z1 - z0) ^ 2 + (y1 - y0) ^ 2)
					block(f, n, w, thick, len + 0.03, x, (y0 + y1) / 2, (z0 + z1) / 2, look, CFrame.Angles(-math.atan2(y1 - y0, z1 - z0), 0, 0))
				end
			end
			slats(S + 0.02, 0, 0.93, 0.05, plate)
			for _, s in { -1, 1 } do
				slats(0.17, s * (H - 0.02), 1, 0.08, rail)
				slats(0.13, s * 0.4, 0.97, 0.05, wood)
				-- The end, filled with steps that follow the arch from inside.
				for k = 0, 3 do
					local y0 = k / 4
					local w = math.sqrt(1 - ((k + 0.9) / 4) ^ 2) * R * 1.86
					block(f, n, 0.05, RISE * 0.93 / 4 + 0.004, w, s * (H - 0.05), 0.09 + (y0 + 0.125) * RISE * 0.93, 0, plate)
				end
			end
			-- The hasp that comes down over the lock.
			block(f, n, 0.2, 0.2, 0.06, 0, 0.02, H + 0.12, rail)
		end,
	}
end

-- ── Diamond ──────────────────────────────────────────────────────────────────────────────────────

function DESIGN.diamond(_def: any): Design
	local pane: Look = { color = "#6ec6f5", material = M.Glass, reflect = 0.1, transparency = 0.08 }
	local ice: Look = { color = "#dcefff", material = M.SmoothPlastic, reflect = 0.12 }
	local blue: Look = { color = "#7fb8e6", material = M.SmoothPlastic, reflect = 0.12 }
	local crystal: Look = { color = "#9fdcff", material = M.Glass, reflect = 0.2, transparency = 0.12 }
	local skin = data.skinNumber("prismatic")
	return {
		base = function(f, n)
			block(f, n, S + 0.12, 0.1, S + 0.12, 0, 0.1, 0, blue)
			block(f, n, S - 0.1, 0.06, S - 0.1, 0, 0.03, 0, ice)
		end,
		panel = function(f, n, i, glows)
			-- One iridescent pane in a chamfered frame.
			local p = block(f, n, S - 0.2, S - 0.2, 0.05, 0, S / 2, 0, pane)
			if skin > 0 then
				Skins.lay(p, skin)
			end
			for _, y in { 0.08, S - 0.08 } do
				block(f, n, S - 0.1, 0.16, 0.09, 0, y, 0.04, ice)
				block(f, n, S - 0.24, 0.06, 0.06, 0, y + (if y < 1 then 0.1 else -0.1), 0.04, blue)
			end
			posts(f, n, i, 0.2, ice)
			if i <= 2 then
				-- Ice-blue caps on the posts' feet and tops.
				for _, s in { -1, 1 } do
					for _, y in { 0.11, S - 0.11 } do
						block(f, n, 0.25, 0.2, 0.25, s * (H + 0.02), y, 0.01, blue)
					end
				end
			end
			for _, s in { -1, 1 } do
				if i >= 3 then
					block(f, n, 0.12, S - 0.32, 0.088, s * 0.61, S / 2, 0.04, ice)
				end
				block(f, n, 0.06, S - 0.4, 0.06, s * (if i >= 3 then 0.53 else 0.6), S / 2, 0.04, blue)
			end
			-- The cut diamond: a square on its corner, stepped up to a bright table.
			block(f, n, 0.6, 0.6, 0.05, 0, S / 2, 0.05, ice, TILT)
			block(f, n, 0.5, 0.5, 0.06, 0, S / 2, 0.075, { color = "#58b4f0", material = M.Glass, reflect = 0.2 }, TILT)
			block(f, n, 0.36, 0.36, 0.06, 0, S / 2, 0.1, { color = "#a5dcff", material = M.Glass, reflect = 0.25 }, TILT)
			table.insert(glows, block(f, n, 0.2, 0.2, 0.06, 0, S / 2, 0.12, { color = "#b388ff", material = M.Neon, shadow = false }, TILT))
		end,
		lid = function(f, n, glows)
			block(f, n, S + 0.18, 0.1, S + 0.18, 0, 0.05, 0, ice)
			local top = block(f, n, S - 0.06, 0.07, S - 0.06, 0, 0.13, 0, pane)
			if skin > 0 then
				Skins.lay(top, skin)
			end
			-- A crystal standing at each corner and a big one in a silver seat in the middle.
			local up = CFrame.Angles(0, math.pi / 4, 0) * CFrame.Angles(math.rad(54.7), 0, 0) * CFrame.Angles(0, 0, math.pi / 4)
			for _, s in { -1, 1 } do
				for _, z in { -1, 1 } do
					block(f, n, 0.28, 0.13, 0.28, s * (H - 0.03), 0.09, z * (H - 0.03), blue)
					block(f, n, 0.15, 0.15, 0.15, s * (H - 0.03), 0.2, z * (H - 0.03), crystal, up)
				end
			end
			block(f, n, 0.5, 0.06, 0.5, 0, 0.18, 0, ice, CFrame.Angles(0, math.pi / 4, 0))
			block(f, n, 0.27, 0.27, 0.27, 0, 0.32, 0, crystal, up)
			table.insert(glows, block(f, n, 0.16, 0.16, 0.16, 0, 0.32, 0, { color = "#b388ff", material = M.Neon, shadow = false }, up))
		end,
	}
end

-- Builds a crate's parts into `folder` (posed by CrateKit.place), lit in the colour `glow`.
function CrateModel.new(folder: Instance, def: any, glow: string): CrateParts
	local design = (DESIGN[def.id] or DESIGN.street)(def)
	local root = node(nil)
	local base = node(root)
	design.base(folder, base)
	-- The glow inside: a bright core that lights up through the gaps, and its light.
	local core = block(folder, root, S * 0.86, S * 0.86, S * 0.86, 0, S / 2 + 0.1, 0, { color = glow, material = M.Neon, transparency = 1, shadow = false })
	local coreLight = Kit.light("PointLight", core, { Color = hex(glow), Brightness = 0, Range = 7 * Kit.K * 0.8, Shadows = false }) :: PointLight
	local glows = { core }
	-- Panels: front (+z), back, left, right; each hinged at its bottom outside edge.
	local sides = { { 0, H, 0 }, { 0, -H, math.pi }, { -H, 0, -math.pi / 2 }, { H, 0, math.pi / 2 } }
	local panels, loose = {}, {}
	for i, sd in sides do
		local hinge = node(root, CFrame.new(P(sd[1], 0.15, sd[2])) * CFrame.Angles(0, sd[3], 0))
		panels[i] = node(hinge)
		design.panel(folder, panels[i], i, glows)
		if i == 1 then
			for _, l in design.loose or {} do
				local n = node(hinge)
				l.build(folder, n)
				table.insert(loose, { node = n, at = l.at })
			end
		end
	end
	local lid = node(root, CFrame.new(P(0, S + 0.15, 0)))
	design.lid(folder, lid, glows)
	return { root = root, base = base, lid = lid, panels = panels, loose = loose, core = core, coreLight = coreLight, glows = glows }
end

return CrateModel
