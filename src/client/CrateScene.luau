--!strict
-- The Crate Depot in 3D, as the web game's CrateScene (scene/CrateScene.tsx): a warehouse loading
-- bay at night where crates are opened. The crate sits on a hazard-striped lift under a work lamp,
-- racking full of stock either side, a forklift parked up, the roller door half open to the street
-- and the depot's neon sign on the back wall.
--
-- The depot is built once, far above the town, and the camera is taken there while the Crates tab
-- is up (CrateScene.enter / leave). Every crate drops onto the lift, shakes while the server rolls,
-- strains and bursts its own way (Street pops its lid off, Garage's sides roll down like shutters,
-- Gold swings its lid back like a chest and Diamond shatters), throws confetti and a shower of
-- coins or gems, and its prize rises out of it on a beam while the camera pushes in. The numbers
-- (timings, sizes, how each crate bursts) are the web's; one web metre is K studs here.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SignText = require(Shared:WaitForChild("SignText")) :: any
local Game = Shared:WaitForChild("Game")
local data = require(Game.data) :: any
local crates = require(Game.crates) :: any
local Thumb = require(script.Parent.Thumb)
local Kit = require(script.Parent.CrateKit)
local CrateModel = require(script.Parent.CrateModel)
local CrateShow = require(script.Parent.CrateShow)
local TownCamera = require(script.Parent.TownCamera)
local DayNight = require(script.Parent.DayNight)
local Sfx = require(script.Parent.Sounds.Sfx)
local Motion = require(Shared:WaitForChild("CrateMotion"))
local Settings = require(script.Parent.Motion)
local Remote = require(script.Parent.Remote)
local Builder = require(Shared:WaitForChild("Models"):WaitForChild("Builder")) :: any
local Pictures = require(Shared:WaitForChild("Pictures"))
local AuraTextures = require(Shared:WaitForChild("AuraTextures")) :: any

local CrateScene = {}

-- Studs per web metre, where the depot stands (high over the town, out of its view and its lights)
-- and where hidden parts go.
local K, ORIGIN, HIDE = Kit.K, Kit.ORIGIN, Kit.HIDE

-- Crate size (metres) and where its floor sits on the lift.
local S = CrateModel.S
local LIFT = 0.14
-- Opening timeline (seconds from the tap): `drop` is how long the crate takes to land, `charge` how
-- long it strains before it bursts, `rise` when the prize starts up out of it after the burst and
-- `lift` how long it takes to come up, `settle` when the prize is shown (from the tap) and `hops`
-- when it jumps as it strains. A single open takes its time; the ×10 run opens the first nine
-- quickly and the last one in full.
export type Pace = "full" | "quick" | "show"
local PACE = {
	full = { drop = 0.55, charge = 1.15, rise = 0.25, lift = 0.9, settle = 2.35, hops = { 0.35, 0.68, 0.95 } },
	quick = { drop = 0.28, charge = 0.36, rise = 0.04, lift = 0.5, settle = 0.86, hops = {} :: { number } },
}
-- How long the crate's bounce lasts once it lands on the lift.
local BOUNCE = 0.35

-- How exciting a prize is, as a glow colour: coins, a part or jackpot, a gem part, a car.
CrateScene.TIER_GLOW = { "#4fc3f7", "#b388ff", "#ff4fd8", "#ffb300" }

-- How each crate bursts open (see the top), which sides end up lying open on the floor (front,
-- back, left, right: coins land on those) and how big each style's moment is.
local OPEN_STYLE = { street = "pop", garage = "roll", gold = "chest", diamond = "shatter" }
local ALL_FLAPS = { true, true, true, true }
local NO_FLAPS = { false, false, false, false }
local FLAPS = { pop = ALL_FLAPS, roll = NO_FLAPS, chest = ALL_FLAPS, shatter = NO_FLAPS }
local DRAMA = {
	pop = { confetti = 0.45, flash = 35, kick = 0.06, push = 0.25, orbit = 0, beam = 0.85 },
	roll = { confetti = 0.65, flash = 45, kick = 0.07, push = 0.3, orbit = 0, beam = 1 },
	chest = { confetti = 1, flash = 90, kick = 0.09, push = 0.35, orbit = 0, beam = 1.3 },
	shatter = { confetti = 1, flash = 120, kick = 0.14, push = 0.45, orbit = 0.25, beam = 1.4 },
}
-- The turntable the prize lands on: a steel plate that rises out of the lift under the open crate.
local PLATE_R, PLATE_Y = 1.3, LIFT + 0.3
-- A blown-off lid: how fast it's thrown up, and where it comes down (metres, behind the lift).
local THROWN = { pop = { vy = 5.5, x = 2.15, z = -2.1 }, roll = { vy = 6.4, x = 2.3, z = -2.2 } }
-- When the turntable starts up once the crate bursts: as its sides reach the floor, not through them.
local PLATE_UP: { [string]: number } = { pop = 0.38, roll = 0.36, chest = 0.56, shatter = 0.12 }
-- How long after the rest a chest's back goes over, taking the lid with it.
local BACK_LAG = 0.2
-- How much faster the sides fall in a quick opening.
local QUICKER = 1.8
-- Where a lock or a latch that flies off the front lands (metres), and how fast it's thrown up. (A
-- lock goes left, wide of the prize's name and the cone on the right.)
local LOOSE = { vy = 3.4, x = 1.75, lockX = 2.15, z = 1.25 }
type Look = Kit.Look
type Node = Kit.Node
type CrateParts = CrateModel.CrateParts
local hex, P, CF, UPRIGHT, rng = Kit.hex, Kit.P, Kit.CF, Kit.UPRIGHT, Kit.rng
local part, moveAll, node, put = Kit.part, Kit.moveAll, Kit.node, Kit.put
local cyl, place, light, sign = Kit.cyl, Kit.place, Kit.light, Kit.sign

-- A ring of short blocks lying on the floor (the web's ring and hazard-ring textures):
-- `n` pieces between radii r1 and r2 at height y, alternating colours when two are given.
local function ring(folder: Instance, n: Node, r1: number, r2: number, y: number, count: number, colors: { string }, look: Look?)
	local r = (r1 + r2) / 2
	local seg = 2 * math.pi * r / count
	for i = 0, count - 1 do
		local a = (i + 0.5) / count * math.pi * 2
		local l: Look = table.clone(look or {})
		l.color = colors[(i % #colors) + 1]
		l.shadow = false
		local off = CFrame.new(P(math.cos(a) * r, y, math.sin(a) * r)) * CFrame.Angles(0, -a, 0)
		put(n, part(folder, Vector3.new(r2 - r1, 0.012, seg * 1.04), off, l), off)
	end
end

-- ── The depot ────────────────────────────────────────────────────────────────────────────────────

local function Racking(folder: Instance, x: number, flip: boolean, seed: number)
	local r = rng(seed)
	local at = CFrame.new(ORIGIN)
	local function box(size: Vector3, pos: Vector3, look: Look)
		part(folder, size, at * CFrame.new(pos * K), look)
	end
	-- Orange uprights and blue beams, like real pallet racking.
	for _, z in { -5.8, -3.6, -1.4, 0.8 } do
		for _, dx in { -0.55, 0.55 } do
			box(Vector3.new(0.09, 4.8, 0.09), Vector3.new(x + dx, 2.4, z), { color = "#ff6d00", material = Enum.Material.Metal })
		end
	end
	for _, y in { 0.12, 1.67, 3.22 } do
		for _, dx in { -0.55, 0.55 } do
			box(Vector3.new(0.07, 0.14, 6.7), Vector3.new(x + dx, y, -2.5), { color = "#1565c0", material = Enum.Material.Metal })
		end
		box(Vector3.new(1.1, 0.03, 6.6), Vector3.new(x, y + 0.08, -2.5), { color = "#8d6e63", material = Enum.Material.WoodPlanks })
	end
	for level = 0, 2 do
		for bay = 0, 2 do
			local z = -5.8 + bay * 2.2 + 0.1
			while z < -5.8 + bay * 2.2 + 1.9 do
				local w = 0.5 + r() * 0.5
				local h = 0.4 + r() * 0.55
				local wood = r() > 0.45
				local c = if wood then ({ "#b7844f", "#a1703f", "#c79a64" })[math.floor(r() * 3) + 1] else ({ "#c9a46b", "#b8915a", "#d7b98a", "#2e7d4f" })[math.floor(r() * 4) + 1]
				local px = x + (if flip then -1 else 1) * (0.1 + r() * 0.1)
				local d = 0.8 + r() * 0.2
				local mid = Vector3.new(px, 0.18 + level * 1.55 + h / 2, z + w / 2)
				box(Vector3.new(d, h, w), mid, { color = c, material = if wood then Enum.Material.Wood else Enum.Material.Cardboard })
				if wood then
					-- Two battens round a wooden box.
					for _, s in { -1, 1 } do
						box(Vector3.new(d + 0.03, h + 0.02, 0.07), mid + Vector3.new(0, 0, s * w * 0.32), { color = "#8a5c33", material = Enum.Material.Wood, shadow = false })
					end
				else
					-- A strip of tape over a cardboard one, and its label on the aisle side.
					box(Vector3.new(d + 0.01, h + 0.01, 0.09), mid, { color = "#e6d3a8", shadow = false })
					box(Vector3.new(d + 0.02, 0.13, 0.17), mid + Vector3.new(0, h * 0.16, w * 0.26), { color = "#f5f2ea", shadow = false })
				end
				z += w + 0.06
			end
		end
	end
end

local function Forklift(folder: Instance, x: number, z: number, ry: number)
	local at = CFrame.new(ORIGIN + P(x, 0, z)) * CFrame.Angles(0, ry, 0)
	local function box(w: number, h: number, d: number, px: number, py: number, pz: number, look: Look)
		part(folder, Vector3.new(w, h, d), at * CF(px, py, pz), look)
	end
	local yellow: Look = { color = "#ffb300", material = Enum.Material.SmoothPlastic }
	box(1.1, 0.7, 1.6, 0, 0.55, 0, yellow)
	box(1.05, 0.62, 0.4, 0, 0.62, -0.75, { color = "#37474f" })
	box(0.55, 0.12, 0.5, 0, 1.02, -0.05, { color = "#212121" })
	box(0.55, 0.5, 0.1, 0, 1.3, -0.3, { color = "#212121" })
	-- Overhead guard.
	for _, dx in { -0.48, 0.48 } do
		for _, dz in { -0.55, 0.4 } do
			box(0.06, 1.3, 0.06, dx, 1.55, dz, { color = "#263238" })
		end
	end
	box(1.02, 0.05, 1.05, 0, 2.2, -0.08, { color = "#263238" })
	-- Mast and forks.
	for _, dx in { -0.32, 0.32 } do
		box(0.1, 2.5, 0.1, dx, 1.35, 0.88, { color = "#455a64", material = Enum.Material.Metal })
	end
	box(0.8, 0.4, 0.06, 0, 0.35, 0.95, { color = "#455a64", material = Enum.Material.Metal })
	for _, dx in { -0.25, 0.25 } do
		box(0.12, 0.05, 1.0, dx, 0.17, 1.45, { color = "#546e7a", material = Enum.Material.Metal })
	end
	for _, w in { { -0.5, 0.5 }, { 0.5, 0.5 }, { -0.5, -0.55 }, { 0.5, -0.55 } } do
		part(folder, Vector3.new(0.2, 0.48, 0.48), at * CF(w[1], 0.24, w[2]), { color = "#1c1c1c", shape = "Cylinder" })
	end
	part(folder, Vector3.new(0.08, 0.14, 0.14), at * CF(0.3, 2.28, -0.4) * UPRIGHT, { color = "#ff9100", material = Enum.Material.Neon, shape = "Cylinder", shadow = false })
end

local function Drum(folder: Instance, x: number, z: number, color: string)
	local at = CFrame.new(ORIGIN + P(x, 0, z))
	part(folder, Vector3.new(0.9, 0.6, 0.6), at * CF(0, 0.45, 0) * UPRIGHT, { color = color, shape = "Cylinder", material = Enum.Material.Metal })
	for _, y in { 0.15, 0.45, 0.75 } do
		part(folder, Vector3.new(0.03, 0.63, 0.63), at * CF(0, y, 0) * UPRIGHT, { color = color, shape = "Cylinder", material = Enum.Material.Metal })
	end
	part(folder, Vector3.new(0.02, 0.08, 0.08), at * CF(0.12, 0.905, 0.05) * UPRIGHT, { color = "#9e9e9e", shape = "Cylinder", material = Enum.Material.Metal })
end

local function Pallet(folder: Instance, x: number, z: number, ry: number, stack: number)
	local at = CFrame.new(ORIGIN + P(x, 0, z)) * CFrame.Angles(0, ry, 0)
	for k = 0, stack - 1 do
		for _, dz in { -0.45, 0, 0.45 } do
			part(folder, Vector3.new(1.2, 0.09, 0.1), at * CF(0, 0.05 + k * 0.15, dz), { color = "#9c7344", material = Enum.Material.Wood })
		end
		for _, dx in { -0.5, -0.25, 0, 0.25, 0.5 } do
			part(folder, Vector3.new(0.18, 0.025, 1.0), at * CF(dx, 0.12 + k * 0.15, 0), { color = "#c39a63", material = Enum.Material.Wood })
		end
	end
end

local function TyreStack(folder: Instance, x: number, z: number, count: number, band: string)
	for i = 0, count - 1 do
		local at = CFrame.new(ORIGIN + P(x, i * 0.235 + 0.11, z))
		part(folder, Vector3.new(0.22, 0.6, 0.6), at * UPRIGHT, { color = "#1c1c1c", shape = "Cylinder" })
		part(folder, Vector3.new(0.23, 0.33, 0.33), at * UPRIGHT, { color = "#9e9e9e", shape = "Cylinder", material = Enum.Material.Metal })
		part(folder, Vector3.new(0.225, 0.47, 0.47), at * UPRIGHT, { color = band, shape = "Cylinder", transparency = 0.6, shadow = false })
	end
end

local function ToolChest(folder: Instance, x: number, z: number, ry: number)
	local at = CFrame.new(ORIGIN + P(x, 0, z)) * CFrame.Angles(0, ry, 0)
	part(folder, Vector3.new(0.9, 0.85, 0.45), at * CF(0, 0.5, 0), { color = "#c62828", material = Enum.Material.Metal })
	for i = 0, 4 do
		part(folder, Vector3.new(0.8, 0.02, 0.02), at * CF(0, 0.2 + i * 0.15, 0.235), { color = "#eceff1", material = Enum.Material.Metal })
	end
	for _, dx in { -0.35, 0.35 } do
		part(folder, Vector3.new(0.06, 0.1, 0.1), at * CF(dx, 0.05, 0.12) * UPRIGHT, { color = "#212121", shape = "Cylinder" })
	end
end

-- An industrial lamp hanging on a chain: a dark shade and a hot bulb, lighting what's under it.
local function HangingLamp(folder: Instance, x: number, z: number, y: number)
	local at = CFrame.new(ORIGIN + P(x, y, z))
	part(folder, Vector3.new(0.024, 2.8, 0.024), at * CF(0, 1.4, 0), { color = "#263238" })
	part(folder, Vector3.new(0.32, 0.84, 0.84), at * UPRIGHT, { color = "#2e3b43", shape = "Cylinder", material = Enum.Material.Metal })
	part(folder, Vector3.new(0.2, 0.2, 0.2), at * CF(0, -0.18, 0), { color = "#fff8e1", material = Enum.Material.Neon, shape = "Ball", shadow = false })
end

-- The building: concrete floor with its walkways, the lift and its hazard ring, the corrugated
-- walls, the roller door, the neon sign and the stock.
local function Depot(folder: Instance)
	local at = CFrame.new(ORIGIN)
	local function box(w: number, h: number, d: number, x: number, y: number, z: number, look: Look): BasePart
		return part(folder, Vector3.new(w, h, d), at * CF(x, y, z), look)
	end
	-- Floor (a thick slab, so nothing under it shows) and the yellow walkway lines.
	box(36, 2, 26, 0, -1, 5.5, { color = "#9aa3a8", material = Enum.Material.Concrete })
	for _, x in { -2.6, 2.6 } do
		box(0.12, 0.01, 22, x, 0.005, 0, { color = "#ffd600", shadow = false })
	end
	local floor = node(nil)
	ring(folder, floor, 1.75, 1.95, 0.007, 48, { "#ffc400", "#1b1b1b" })
	-- The lift the crate stands on.
	cyl(folder, floor, 1.5, LIFT, 0, LIFT / 2, 0, { color = "#455a64", material = Enum.Material.Metal })
	cyl(folder, floor, 1.42, 0.004, 0, LIFT + 0.002, 0, { color = "#5b6a73", material = Enum.Material.DiamondPlate, shadow = false })
	-- Its striped rim: yellow and black round the edge.
	for i = 0, 39 do
		local a = (i + 0.5) / 40 * math.pi * 2
		local off = CFrame.new(P(math.cos(a) * 1.505, LIFT / 2, math.sin(a) * 1.505)) * CFrame.Angles(0, -a, 0)
		put(floor, part(folder, Vector3.new(0.02, LIFT * 0.6, 2 * math.pi * 1.505 / 40 * 1.04), off, { color = if i % 2 == 0 then "#ffc400" else "#1b1b1b", shadow = false }), off)
	end
	place(floor, CFrame.new(ORIGIN))

	-- Back wall (corrugated: ribs every 0.6 m), the baseboard, the roller door and the neon sign.
	box(30, 8, 0.2, 0, 4, -7, { color = "#6f7f8a", material = Enum.Material.Metal })
	for i = 0, 49 do
		box(0.08, 8, 0.06, -14.7 + i * 0.6, 4, -6.88, { color = "#5d6b75", material = Enum.Material.Metal, shadow = false })
	end
	box(30, 0.9, 0.12, 0, 0.45, -6.8, { color = "#37474f" })
	do
		-- The roller door, half up, the street's blue glow under it, hazard posts either side.
		box(3.4, 2.1, 0.08, -6.2, 2.95, -6.76, { color = "#b0bec5", material = Enum.Material.Metal })
		for i = 0, 9 do
			box(3.4, 0.03, 0.02, -6.2, 2.0 + i * 0.2, -6.71, { color = "#8a9aa3", shadow = false })
		end
		box(3.2, 1.9, 0.05, -6.2, 1.0, -7.06, { color = "#1a2a4a", material = Enum.Material.Neon, shadow = false })
		box(3.0, 0.6, 0.02, -6.2, 0.9, -7.0, { color = "#7aa7ff", material = Enum.Material.Neon, transparency = 0.6, shadow = false })
		for _, dx in { -1.75, 1.75 } do
			box(0.14, 4, 0.14, -6.2 + dx, 2, -6.82, { color = "#ffc400" })
			for i = 0, 7 do
				box(0.145, 0.12, 0.145, -6.2 + dx, 0.25 + i * 0.5, -6.82, { color = "#1b1b1b", shadow = false })
			end
		end
	end
	do
		-- CRATE DEPOT in pink neon on a dark board, framed in cyan tubes.
		box(5.4, 1.5, 0.12, 0, 3.3, -6.84, { color = "#120a1e" })
		local face = box(5.1, 1.25, 0.02, 0, 3.3, -6.77, { color = "#140c22", shadow = false })
		sign(face, "CRATE DEPOT", "#ff4fd8", "#140c22", Enum.Font.LuckiestGuy)
		for _, t in { { 0, 0.7, 5.3, 0.05 }, { 0, -0.7, 5.3, 0.05 }, { -2.65, 0, 0.05, 1.4 }, { 2.65, 0, 0.05, 1.4 } } do
			box(t[3], t[4], 0.05, t[1], 3.3 + t[2], -6.74, { color = "#00e5ff", material = Enum.Material.Neon, shadow = false })
		end
		local sub = box(2.2, 0.55, 0.04, 5.9, 3.0, -6.82, { color = "#263238", shadow = false })
		sign(sub, "LOADING BAY 3", "#ffc400", "#263238", Enum.Font.LuckiestGuy)
	end
	-- Side walls, a front wall behind the camera and the roof, so the depot is closed in.
	for _, x in { -13, 13 } do
		box(0.2, 8, 25, x, 4, 5.5, { color = "#55626b", material = Enum.Material.Metal })
		for i = 0, 40 do
			box(0.06, 8, 0.08, x - math.sign(x) * 0.12, 4, -6.6 + i * 0.6, { color = "#4a565e", material = Enum.Material.Metal, shadow = false })
		end
	end
	box(30, 8, 0.2, 0, 4, 18, { color = "#2d3338", material = Enum.Material.Metal })
	box(30, 0.2, 25, 0, 8.1, 5.5, { color = "#1d2226", material = Enum.Material.Metal })
	-- Roof trusses.
	for _, z in { -4, 0, 4 } do
		box(26, 0.2, 0.2, 0, 7.4, z - 2, { color = "#37474f", material = Enum.Material.Metal })
		for i = 0, 11 do
			part(folder, Vector3.new(0.06, 0.9, 0.06), at * CF(-11 + i * 2, 7.05, z - 2) * CFrame.Angles(0, 0, if i % 2 == 1 then 0.6 else -0.6), { color = "#37474f", shadow = false })
		end
	end
	Racking(folder, -8, false, 7)
	Racking(folder, 8, true, 23)
	-- (Its forks point clear of where a crate's lid comes down.)
	Forklift(folder, 4.6, -3.2, -0.35)
	Pallet(folder, -4.4, -4.6, 0.2, 4)
	Pallet(folder, 3.2, 1.8, -0.3, 1)
	Drum(folder, -4.2, -2.2, "#1565c0")
	Drum(folder, -3.6, -2.6, "#c62828")
	Drum(folder, -4.6, -2.9, "#2e7d32")
	TyreStack(folder, 4.2, -5.6, 5, "#ffc400")
	ToolChest(folder, -5.8, -5.9, 0.15)
	-- A traffic cone by the lift.
	box(0.36, 0.04, 0.36, 2.4, 0.02, 1.4, { color = "#212121" })
	for i = 0, 11 do
		-- (Tapered, in thin rounds, with two white bands.)
		local wide = 0.27 - i * 0.0185
		part(folder, Vector3.new(0.047, wide, wide), at * CF(2.4, 0.06 + i * 0.045, 1.4) * UPRIGHT, { color = if i == 4 or i == 5 or i == 8 then "#fafafa" else "#ff6d00", shape = "Cylinder" })
	end
	HangingLamp(folder, -6, -3, 5.4)
	HangingLamp(folder, 6, -3, 5.4)
	-- No lamps light the room: Roblox (Lighting.Technology ShadowMap) builds a lamp's light into a
	-- grid round the camera over a second or two after the camera jumps up here, so the depot
	-- opened dim and then brightened (Kegan, 2026-12-11 and 2026-12-14). The indoor ambient lights
	-- it all from the very first frame, as the Daily Spin room; the bulbs and neon still glow.
	-- Specks of dust turning slowly in the work lamp's beam.
	local dust = part(folder, Vector3.new(3.4, 4.6, 3.4), at * CF(0, 2.8, 0), { transparency = 1, shadow = false })
	local e = Instance.new("ParticleEmitter")
	e.Rate = 14
	e.Lifetime = NumberRange.new(5, 8)
	e.Speed = NumberRange.new(0.15, 0.4)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Size = NumberSequence.new(0.08)
	e.LightEmission = 1
	e.Color = ColorSequence.new(hex("#fff3d6"))
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.45), NumberSequenceKeypoint.new(0.8, 0.45), NumberSequenceKeypoint.new(1, 1) })
	e.Shape = Enum.ParticleEmitterShape.Box
	e.Parent = dust
end

-- ── Showers: coins, confetti and shards ──────────────────────────────────────────────────────────

-- Coins thrown out of the crate by a coin prize: each one tumbles through the air, bounces once or twice, then slides to a stop lying flat on the floor.
local COINS = 110
local COIN_R, COIN_H = 0.11, 0.028
type Launch = { vx: number, vy: number, vz: number, delay: number }
local BURSTS: { [string]: { n: number, launch: (number, number, () -> number) -> Launch } } = {
	-- Up and out in a loose spray, tipped toward the camera.
	fountain = { n = 70, launch = function(i, n, r)
		local a, sp = r() * math.pi * 2, 1.2 + r() * 2.6
		return { vx = math.cos(a) * sp, vy = 4.5 + r() * 2.5, vz = math.sin(a) * sp * 0.7 + 0.5, delay = (i / n) * 0.3 }
	end },
	-- One after another round a turning arm that reaches further each time.
	spiral = { n = 70, launch = function(i, n, r)
		local k = i / n
		local a, sp = k * math.pi * 3.2, 0.9 + k * 2.8
		return { vx = math.cos(a) * sp, vy = 5.2 + r() * 0.6, vz = math.sin(a) * sp * 0.8 + 0.2, delay = k * 0.5 }
	end },
	-- All at once, evenly round two rings, so they land as a splash of two circles.
	ring = { n = 72, launch = function(i, n)
		local inner = i % 2 == 0
		local a, sp = (i / n) * math.pi * 2 + (if inner then 0.09 else 0), if inner then 1.65 else 2.6
		return { vx = math.cos(a) * sp, vy = 5, vz = math.sin(a) * sp * 0.85 + 0.15, delay = if inner then 0.07 else 0 }
	end },
	-- Shot high out of sight, then raining down scattered over a second and a bit.
	rain = { n = 70, launch = function(i, n, r)
		local a, sp = r() * math.pi * 2, 1 + r() * 1.5
		return { vx = math.cos(a) * sp, vy = 8 + r() * 1.5, vz = math.sin(a) * sp * 0.75 + 0.35, delay = (i / n) * 0.5 + r() * 0.1 }
	end },
	-- A big win: a heavy, low heave in two waves that heaps up round the crate.
	pile = { n = 110, launch = function(i, n, r)
		local a, sp = r() * math.pi * 2, 0.75 + r() * r() * 1.9
		return { vx = math.cos(a) * sp, vy = 3.6 + r() * 2.2, vz = math.sin(a) * sp * 0.85 + 0.12, delay = (i % 2) * 0.12 + (i / n) * 0.16 }
	end },
}
local BURST_PATTERNS = { "fountain", "spiral", "ring", "rain" }
-- Snap an angle to the nearest face-up/face-down orientation.
local function flatOf(a: number): number
	return math.round(a / math.pi) * math.pi
end
-- What a thrown coin lands on at (x, z): the turntable, one of the four sides lying open around it
-- (hinged 0.15 up, tipped just past flat), the lift or the depot floor.
local CRATE_FLOOR = LIFT + 0.15
local function groundAt(x: number, z: number, flaps: { boolean }): number
	local ax, az = math.abs(x), math.abs(z)
	local h = S / 2
	if x * x + z * z < PLATE_R * PLATE_R then
		return PLATE_Y
	end
	local side = if ax >= h and az < h then (if x < 0 then 3 else 4) elseif az >= h and ax < h then (if z > 0 then 1 else 2) else -1
	local out = if side >= 3 then ax - h else az - h
	if side >= 1 and flaps[side] and out < S then
		return CRATE_FLOOR + 0.03 - out * 0.06
	end
	return if math.sqrt(x * x + z * z) < 1.5 then LIFT else 0
end

type Coin = {
	vx: number, vy: number, vz: number, delay: number, flip: number, wob: number, yaw: number,
	x: number, y: number, z: number, sx: number, sy: number, sz: number, rx: number, rz: number,
	wx: number, wz: number, bounces: number, rest: boolean, fl: number, live: boolean, lift: number, settled: number,
}
type Shower = { parts: { BasePart }, step: (t: number, dt: number) -> () }

-- The big coin of a coin prize stands on the turntable: thrown coins glance off its faces instead of
-- going through it (half its width and half its depth, with a coin's own).
local BIG_W, BIG_OFF = 0.66, 0.24
-- (`car`: a car stands on the turntable, so what lands on it bounces off.)
local function CoinBurst(folder: Instance, car: boolean, big: boolean, style: string): Shower
	local flaps = FLAPS[style]
	local R, H = COIN_R, COIN_H
	local r = rng(41)
	local coins: { Coin } = {}
	local parts: { BasePart } = {}
	for i = 1, COINS do
		coins[i] = {
			vx = 0, vy = 0, vz = 0, delay = 0,
			-- Flip rate (end over end) and a slower wobble, both in radians/second.
			flip = (8 + r() * 10) * (if r() < 0.5 then -1 else 1), wob = (r() - 0.5) * 6, yaw = r() * math.pi * 2,
			x = 0, y = 0, z = 0, sx = 0, sy = 0, sz = 0, rx = r() * 6, rz = 0, wx = 0, wz = 0, bounces = 0, rest = false, fl = 0, live = false,
			lift = 0, settled = -1,
		}
		parts[i] = part(folder, Vector3.new(H, R * 2, R * 2), HIDE, { shape = "Cylinder", color = if i % 3 == 0 then "#ffd75e" else "#ffbe1a", reflect = 0.12 })
	end
	-- A big win always heaps up a pile; otherwise the shower's pattern is picked at random.
	local pattern = if big then "pile" else BURST_PATTERNS[math.random(1, #BURST_PATTERNS)]
	local b = BURSTS[pattern]
	local lr = rng(math.random(1, 1e6))
	local shown = b.n
	for i, c in coins do
		if i <= shown then
			local l = b.launch(i - 1, shown, lr)
			c.vx, c.vy, c.vz, c.delay = l.vx, l.vy, l.vz, l.delay
		end
	end
	local function reach(c: Coin): number
		return R * math.min(1, math.sqrt(math.sin(c.rx) ^ 2 + math.sin(c.rz) ^ 2)) + H / 2
	end
	local function step(t: number, dt: number)
		local cfs = {}
		for i, c in coins do
			if i > shown or t < c.delay then
				cfs[i] = HIDE
				continue
			end
			if not c.live then
				c.live = true
				c.x, c.y, c.z, c.sx, c.sy, c.sz, c.wx, c.wz, c.bounces, c.rest = 0, S * 0.8, 0, c.vx, c.vy, c.vz, c.flip, c.wob, 0, false
			end
			local floor = groundAt(c.x, c.z, flaps)
			if not c.rest then
				c.sy -= 14 * dt
				c.x += c.sx * dt
				c.y += c.sy * dt
				c.z += c.sz * dt
				c.rx += c.wx * dt
				c.rz += c.wz * dt
				if not car and math.abs(c.x) < BIG_W and math.abs(c.z) < BIG_OFF then
					local s = if c.z < 0 then -1 else 1
					c.z = s * BIG_OFF
					c.sz = s * math.max(0.7, math.abs(c.sz))
				end
				local rch = reach(c)
				if c.y < floor + rch and c.sy < 0 then
					c.y = floor + rch
					c.bounces += 1
					-- Each hit loses most of the spin and height; after a couple it lies down.
					c.sy = math.abs(c.sy) * (if c.bounces == 1 then 0.38 else 0.22)
					c.sx *= 0.55
					c.sz *= 0.55
					c.wx *= 0.4
					c.wz *= 0.3
					local far = math.sqrt(c.x * c.x + c.z * c.z)
					if car and far < 1.2 then
						-- Off the car's roof or bonnet and away over the turntable's edge.
						local a = if far > 0.05 then math.atan2(c.z, c.x) else i
						c.sx, c.sz = math.cos(a) * 1.9, math.sin(a) * 1.9
						c.sy, c.bounces = 2.2, 1
					elseif c.bounces >= 3 or c.sy < 0.8 then
						c.rest, c.fl, c.settled = true, floor, t
					end
				end
			else
				-- Slide to a stop and settle flat: no more spinning on the floor.
				local k = 1 - math.exp(-12 * dt)
				c.sx *= 1 - math.min(1, 6 * dt)
				c.sz *= 1 - math.min(1, 6 * dt)
				local nx, nz = c.x + c.sx * dt, c.z + c.sz * dt
				local under = groundAt(nx, nz, flaps)
				-- It follows a gentle slope, stops against a step up and drops off an edge again.
				if under > c.fl + 0.04 then
					c.sx, c.sz = 0, 0
				else
					c.x, c.z = nx, nz
					if under < c.fl - 0.04 then
						c.rest, c.sy, c.bounces, c.lift, c.settled = false, 0, 2, 0, -1
					else
						c.fl = under
					end
				end
				c.rx += (flatOf(c.rx) - c.rx) * k
				c.rz += (flatOf(c.rz) - c.rz) * k
				-- Lie on top of any piece that settled here first, so a heap stacks up.
				if math.abs(c.sx) + math.abs(c.sz) > 0.02 or t - c.settled < 0.3 then
					local top = 0
					for j = 1, shown do
						local o = coins[j]
						if o == c or not o.rest or o.settled < 0 or o.settled > c.settled or (o.settled == c.settled and j > i) then
							continue
						end
						if math.abs(o.fl - c.fl) < 0.04 and math.sqrt((o.x - c.x) ^ 2 + (o.z - c.z) ^ 2) < R * 1.5 then
							top = math.max(top, o.lift + H * 0.95)
						end
					end
					c.lift += (top - c.lift) * math.min(1, 20 * dt)
				end
				if c.rest then
					c.y = c.fl + c.lift + reach(c)
				end
			end
			cfs[i] = CFrame.new(ORIGIN + P(c.x, c.y, c.z)) * CFrame.fromEulerAnglesYXZ(c.rx, c.yaw, c.rz) * UPRIGHT
		end
		moveAll(parts, cfs)
	end
	return { parts = parts, step = step }
end

-- Confetti and sparks thrown up when the lid blows.
local BITS = 140
local function Burst(folder: Instance, glow: string, amount: number): Shower
	local r = rng(77)
	local palette = { glow, "#ffffff", "#ffd54f", glow, "#ff4081", "#69f0ae" }
	local count = math.round(BITS * amount)
	local bits, parts = {}, {}
	for i = 1, count do
		local a, sp = r() * math.pi * 2, 0.8 + r() * 3
		bits[i] = { vx = math.cos(a) * sp, vy = 5 + r() * 6, vz = math.sin(a) * sp, rx = r() * 6, ry = r() * 6, w = 0.5 + r() }
		parts[i] = part(folder, Vector3.new(0.09, 0.05, 0.012), HIDE, { color = palette[(i - 1) % #palette + 1], material = Enum.Material.Neon, shadow = false })
	end
	local function step(t: number)
		local cfs = {}
		for i, b in bits do
			if t < 0 or t >= 4 then
				cfs[i] = HIDE
				continue
			end
			-- Fall slows like paper once it's past the top of its throw.
			local drag = math.min(t, 0.6) + math.max(0, t - 0.6) * 0.25
			local y = S + b.vy * drag - 9 * drag * drag
			local fade = math.max(0.05, 1 - t / 4)
			cfs[i] = CFrame.new(ORIGIN + P(b.vx * drag * 1.2, math.max(0.03, y), b.vz * drag * 1.2)) * CFrame.Angles(b.rx + t * 7 * b.w, b.ry + t * 5, t * 3)
			-- Shrinks away: put it through the floor's surface once it's tiny.
			if fade < 0.15 then
				cfs[i] = HIDE
			end
		end
		moveAll(parts, cfs)
	end
	return { parts = parts, step = function(t, _)
		step(t)
	end }
end

-- Diamond's crystal shards: the sides and lid break into pieces that fly out, spin, land on the
-- floor, lie there glinting and then shrink away.
local SHARDS = 72
local function Shards(folder: Instance, glow: string): Shower
	local r = rng(29)
	local h = S / 2
	local palette = { "#8fd6ff", glow, "#b9a2ff", "#d6f3ff", "#ff9fe6" }
	local list, parts = {}, {}
	for i = 0, SHARDS - 1 do
		-- Where on the crate it breaks from: one of the four sides, or the lid.
		-- (Spread evenly over it, so no two start in a clump.)
		local side, k = i % 5, math.floor(i / 5)
		local u, v = ((k * 0.618 + side * 0.21) % 1 - 0.5) * S, 0.15 + ((k * 0.35 + 0.1) % 1) * S
		local x, y, z, nx, nz
		if side == 0 then
			x, y, z, nx, nz = u, v, h, 0, 1
		elseif side == 1 then
			x, y, z, nx, nz = u, v, -h, 0, -1
		elseif side == 2 then
			x, y, z, nx, nz = -h, v, u, -1, 0
		elseif side == 3 then
			x, y, z, nx, nz = h, v, u, 1, 0
		else
			x, y, z, nx, nz = u, S + 0.15, (r() - 0.5) * S, u, 0
		end
		local out = 1.6 + r() * 3
		local size = Vector3.new(0.05 + r() * 0.1, 0.012 + r() * 0.018, 0.04 + r() * 0.08) * 2
		list[i + 1] = {
			x = x, y = y + LIFT, z = z,
			vx = nx * out + (r() - 0.5) * 1.5, vy = 2 + r() * 4 + (if side == 4 then 2 else 0), vz = nz * out * 0.9 + (r() - 0.5) * 1.5 + 0.3,
			w = { (r() - 0.5) * 16, (r() - 0.5) * 10, (r() - 0.5) * 16 },
			rx = r() * 6, ry = r() * 6, rz = r() * 6, rest = false, bounces = 0, hy = size.Y / 2,
		}
		parts[i + 1] = part(folder, size, HIDE, { color = palette[i % #palette + 1], material = Enum.Material.SmoothPlastic, reflect = 0.3, transparency = 0.25, shape = "Wedge" }) -- (Not Glass: 72 see-through pieces drawn Roblox's glass way slow the opening down.)
	end
	local age = 0
	local function step(_t: number, dt: number)
		age += dt
		local cfs = {}
		-- They lie there glinting for a moment, then go.
		for i, c in list do
			-- (One after another, down through the floor: all at once, they blinked out.)
			local going = math.max(0, age - 3.2 - i / SHARDS * 1.2)
			if going > 0.35 then
				cfs[i] = HIDE
				continue
			end
			local floor = groundAt(c.x, c.z, NO_FLAPS) + c.hy
			if not c.rest then
				c.vy -= 13 * dt
				c.x += c.vx * dt
				c.y += c.vy * dt
				c.z += c.vz * dt
				c.rx += c.w[1] * dt
				c.ry += c.w[2] * dt
				c.rz += c.w[3] * dt
				if c.y < floor and c.vy < 0 then
					c.y = floor
					c.bounces += 1
					c.vy = math.abs(c.vy) * 0.25
					c.vx *= 0.5
					c.vz *= 0.5
					if c.bounces >= 2 or c.vy < 0.6 then
						c.rest = true
					end
				end
			else
				local k = 1 - math.exp(-10 * dt)
				c.vx *= 1 - math.min(1, 5 * dt)
				c.vz *= 1 - math.min(1, 5 * dt)
				c.x += c.vx * dt
				c.z += c.vz * dt
				c.rx += (flatOf(c.rx) - c.rx) * k
				c.rz += (flatOf(c.rz) - c.rz) * k
				c.y = groundAt(c.x, c.z, NO_FLAPS) + c.hy
			end
			cfs[i] = CFrame.new(ORIGIN + P(c.x, c.y - 2 * going * going, c.z)) * CFrame.Angles(c.rx, c.ry, c.rz)
		end
		moveAll(parts, cfs)
	end
	return { parts = parts, step = step }
end

-- A stack of gold coins with a big coin standing on top (a coin prize).
local function CoinPile(folder: Instance, n: Node)
	local coin: Look = { color = "#ffbe1a", reflect = 0.12 }
	for k = 0, 3 do
		for i = 0, 5 - k do
			local a = (i / (6 - k)) * math.pi * 2 + k
			local rr = 0.42 - k * 0.1
			cyl(folder, n, 0.16, 0.05, math.cos(a) * rr, 0.03 + k * 0.05, math.sin(a) * rr, coin, CFrame.Angles(0.1 * math.sin(i), a, 0.1))
		end
	end
	-- The big coin stands on top facing the camera, a $ stamped on it.
	-- (A raised rim round a paler face.)
	local out = CFrame.Angles(math.pi / 2, 0, 0)
	cyl(folder, n, 0.44, 0.1, 0, 0.62, 0, { color = "#f29a00", reflect = 0.12 }, out)
	cyl(folder, n, 0.4, 0.13, 0, 0.62, 0, { color = "#ffc93c", reflect = 0.12 }, out)
	cyl(folder, n, 0.33, 0.14, 0, 0.62, 0, { color = "#ffdc6b", reflect = 0.06 }, out)
	for _, f in { 1, -1 } do
		local off = CF(0, 0.61, f * 0.076) * CFrame.Angles(0, if f < 0 then math.pi else 0, 0)
		local face = put(n, part(folder, Vector3.new(0.5, 0.5, 0.012), off, { transparency = 1, shadow = false }), off)
		local g = Instance.new("SurfaceGui")
		g.Face = Enum.NormalId.Back
		g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		g.PixelsPerStud = 50
		g.LightInfluence = 1
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(1, 1)
		t.Text = "$"
		t.TextScaled = true
		t.Font = Enum.Font.LuckiestGuy
		t.TextColor3 = hex("#c86a00")
		SignText.mark(t, "LuckiestGuy")
		t.Parent = g
		g.Parent = face
	end
end

-- What the prize lands on: a round steel plate on a dark skirt, with a bright bevelled rim, tread
-- on top and studs round the edge, so it can be seen to turn. Its top is at the node's y 0.
local function Turntable(folder: Instance, n: Node)
	local chrome: Look = { color = "#d5dde2", reflect = 0.15 }
	cyl(folder, n, PLATE_R - 0.06, 0.16, 0, -0.1, 0, { color = "#2b343a", material = Enum.Material.Metal })
	cyl(folder, n, PLATE_R, 0.05, 0, -0.045, 0, chrome)
	cyl(folder, n, PLATE_R - 0.05, 0.05, 0, -0.034, 0, { color = "#8a979f", reflect = 0.1 })
	cyl(folder, n, PLATE_R - 0.17, 0.05, 0, -0.025, 0, { color = "#6a7880", material = Enum.Material.DiamondPlate })
	for i = 0, 11 do
		local a = i / 12 * math.pi * 2
		cyl(folder, n, 0.035, 0.03, math.cos(a) * (PLATE_R - 0.11), -0.005, math.sin(a) * (PLATE_R - 0.11), chrome)
	end
end

-- ── The prize ────────────────────────────────────────────────────────────────────────────────────

-- How a car prize looks: its model and whole paint job, parts, skins and hat.
export type CarLook = { model: string, color: string, finish: string?, stripe: any?, mods: { string }?, skin: string?, modSkin: any?, hat: any? }

local function fitted(mods: { string }, body: string): { string }
	local out = {}
	for _, id in data.fittedMods(mods, body) do
		table.insert(out, id)
	end
	table.sort(out)
	return out
end

-- The showiest part for a slot on this body: the dearest one that fits.
local function bestPart(slot: string, body: string): string?
	local best, worth = nil, -1
	for _, m in data.MODS do
		if m.slot == slot and data.modFits(m, body) then
			local w = m.coins + (m.bucks or 0) * data.GEM_BUILD_COINS
			if w > worth then
				best, worth = m.id, w
			end
		end
	end
	return best
end

local function ownedCars(cars: { any }): { any }
	local out = {}
	for _, c in cars do
		if not data.carDef(c.model).parked then
			table.insert(out, c)
		end
	end
	return out
end

local function mineOf(cars: { any }, mine: string?): any
	local owned = ownedCars(cars)
	for _, c in owned do
		if c.uid == mine then
			return c
		end
	end
	return owned[1] or { model = "civic", color = "#eceff1" }
end

-- A skin prize, on one of the player's cars (the web's skinLook): a car paint covers the bare body
-- with no parts on; a mod paint goes on a fully kitted car and only those parts change.
local function skinLook(id: string, isPart: boolean, cars: { any }, mine: string?): CarLook
	local car = mineOf(cars, mine)
	local d = data.carDef(car.model)
	local look: CarLook = { model = car.model, color = car.color, finish = car.finish, stripe = car.stripe }
	if not isPart and id == data.CUSTOM_PAINT.id then
		look.mods, look.color = {}, data.CUSTOM_PAINT_SHOW
		return look
	end
	if not isPart then
		look.mods, look.skin = {}, id
		return look
	end
	local have = data.fittedMods(car.mods or {}, d.body)
	local kit = {}
	for _, sl in data.SKINNED_SLOTS do
		local m = have[sl] or bestPart(sl, d.body)
		if m then
			table.insert(kit, m)
		end
	end
	local fit = data.fittedMods(kit, d.body)
	local modSkin = {}
	for _, sl in data.SKINNED_SLOTS do
		if fit[sl] then
			modSkin[sl] = id
		end
	end
	look.mods, look.modSkin = fitted(kit, d.body), modSkin
	return look
end

-- The car a prize shows (the web's prizeLook): a new car in its colour, your car wearing the part,
-- paint or hat it won. `mine` is the car to show a paint on: the selected one, or your race car.
function CrateScene.prizeLook(drop: any, cars: { any }, mine: string?): CarLook?
	if not drop then
		return nil
	end
	local k = drop.kind
	if k == "skin" or k == "skindupe" then
		return skinLook(drop.skin, drop.part == true, cars, mine)
	elseif k == "car" then
		return { model = drop.model, color = drop.color }
	elseif k == "piece" then
		-- A resto-mod piece shows its secret car as a dark shadow; the fourth piece shows it built.
		return { model = drop.model, color = if drop.uid and drop.color then drop.color else "#263238" }
	elseif k == "hat" then
		local car = mineOf(cars, mine)
		return { model = car.model, color = car.color, finish = car.finish, skin = car.skin, modSkin = car.modSkin, stripe = car.stripe, mods = car.mods, hat = { id = drop.hat } }
	elseif k == "dupe" then
		local d = data.carDef(drop.model)
		return { model = d.id, color = d.colors[1] }
	elseif k == "mod" then
		local car = nil
		for _, c in cars do
			if c.uid == drop.car then
				car = c
			end
		end
		if not car then
			return nil
		end
		local d = data.carDef(car.model)
		-- The new part goes first so it wins its slot; the rest of the car's fitted parts stay on.
		local mods = { drop.mod }
		for _, m in car.mods or {} do
			table.insert(mods, m)
		end
		return { model = car.model, color = car.color, finish = car.finish, skin = car.skin, modSkin = car.modSkin, stripe = car.stripe, mods = fitted(mods, d.body) }
	end
	return nil
end

-- ── The scene ────────────────────────────────────────────────────────────────────────────────────

export type Phase = "idle" | "wait" | "open"

type Stage = {
	def: any,
	phase: Phase,
	drop: any?,
	look: CarLook?,
	onReveal: (() -> ())?,
	pace: Pace,
	folder: Folder,
	crate: CrateParts,
	glow: string,
	st: any,
	prize: Model?,
	prizeNode: Node,
	prizeSize: number,
	prizeFoot: number,
	prizeAlongX: boolean,
	plate: Node,
	beam: Beam,
	dust: ParticleEmitter,
	paint: Color3,
	flash: PointLight,
	key: PointLight,
	rim: PointLight,
	lamps: BasePart,
	showers: { Shower },
	ready: { burst: Shower?, shards: Shower? }, -- built while the crate shakes, for when it bursts
	burstAt: number?,
	coinAt: number?,
}

local depot: Folder? = nil
local stage: Stage? = nil
-- A won car on its way out: the stage it was won on, how it's going (client/CrateShow) and since when.
-- (`clear`: when the next crate starts to fall, in seconds; `fold`: how long the opened one takes to
-- fold away; `car`: the car driving off, or nil when the prize goes down with the turntable.)
local leaving: { s: Stage, car: CrateShow.Leaving?, at: number, cam: CFrame, turn: number, clear: number, fold: number, len: number, coins: { CFrame }? }? = nil
-- The cars on show behind the crate, and what they were picked for.
local shown: { key: string, show: CrateShow.Shown }? = nil
local active = false
local clock = 0
-- The camera's resting place (fitted to the screen), and what it looked at.
local base = CFrame.new()
-- The fitted view before it's moved over (metres from the depot's middle), and how far over to
-- move whatever the camera looks at, in screen pixels (the web's view offset), on a screen
-- `viewH` pixels tall; `raise` is how much further up the prize stands once it's shown, over its
-- name and buttons.
local raw = { pos = Vector3.new(0, 5, 8), aim = Vector3.new(0, 1.5, -0.6), cx = 0, cy = 0, viewH = 800, raise = 0 }
-- How much of that raise to use (CrateScene.raise): more for the ×10 results. It eases over.
local lifted, liftTo = 1, 1
local hidden: { [GuiObject]: boolean } = {}
local hudRoot: Instance? = nil
local hudKeep: Instance? = nil
local oldFov = 70
-- The depot's exposure. (Toned down 2026-12-13: Kegan saw the Diamond Crate blown to white and a
-- pink haze over the floor; the crates keep their own colours.)
local EXPOSURE = 0.1
local frame: { x: number, y: number, w: number, h: number } = { x = 0, y = 0, w = 1, h = 1 }

local function tierOf(drop: any): number
	return crates.dropTier(drop) + 1
end

local function isCoins(drop: any): boolean
	local k = drop and drop.kind
	return k == "coins" or k == "dupe" or k == "skindupe" or k == "piecedupe"
end

-- Where the camera rests: the web's useFitCamera([0, 0.42, 1], [0, 1.5, -0.6], ...) fitted to the
-- depot's part of the screen (under the Cars page's header), then moved so the crate sits left of
-- centre on a wide screen (the picker docks on the right) and high on a tall one (it docks along
-- the bottom), as the web's view offset does.
local function fit()
	local cam = workspace.CurrentCamera
	local view = cam.ViewportSize
	if view.X < 2 or view.Y < 2 then
		view = Vector2.new(1280, 800)
	end
	local fw, fh = frame.w * view.X, frame.h * view.Y
	local wide = CrateScene.wide()
	local halfW, halfH = if wide then 5 else 2.5, if wide then 3 else 2.9
	-- The web's camera sees 42 degrees top to bottom of the scene's own area (under the menu's
	-- header); Roblox's covers the whole screen, so open it up to match.
	cam.FieldOfView = 2 * math.deg(math.atan(math.tan(math.rad(21)) * view.Y / fh))
	local t = math.tan(math.rad(cam.FieldOfView / 2))
	-- The half-height (metres) the whole screen shows at that distance has to cover the frame's part.
	local dist = math.max(halfH * view.Y / (t * fh), halfW * view.Y / (t * fw))
	local target = Vector3.new(0, 1.5, -0.6)
	local dir = Vector3.new(0, 0.42, 1).Unit
	-- Where on screen the target should be: the frame's middle, then the web's 13% offset.
	raw = {
		pos = target + dir * dist,
		aim = target,
		cx = (frame.x + frame.w / 2) * view.X - view.X / 2 - (if wide then 0.13 * fw else 0),
		cy = (frame.y + frame.h / 2) * view.Y - view.Y / 2 - (if wide then 0 else 0.13 * fh),
		viewH = view.Y,
		raise = if wide then math.max(84, view.Y * 0.115) else 0,
	}
	base = CrateScene.shoot(raw.pos, raw.aim)
end

-- The camera at `pos` looking at `aim` (metres from the depot's middle), turned a little so what
-- it looks at lands where the fitted view puts it on screen (the web shifts its picture with a
-- view offset; Roblox has none, and turning keeps near and far things in step where sliding the
-- camera over wouldn't).
function CrateScene.shoot(pos: Vector3, aim: Vector3, raise: number?): CFrame
	local cam = workspace.CurrentCamera
	local look = CFrame.lookAt(pos, aim)
	local f = (raw.viewH / 2) / math.tan(math.rad(cam.FieldOfView / 2))
	-- Turn left/right about the world's up and tilt about the camera's own sideways axis, so the
	-- view stays level: turning about the camera's (tilted-down) up rolled the whole depot.
	local yaw = CFrame.Angles(0, math.atan(raw.cx / f), 0)
	local pitch = CFrame.Angles(math.atan((raw.cy - (raise or 0)) / f), 0, 0)
	return CFrame.new(ORIGIN + pos * K) * yaw * look.Rotation * pitch
end

-- Whether the depot is laid out wide (picker on the right): a screen at least 900 wide and wider
-- than 5:4, in the HUD's own units (the web's 1280x800 layout).
function CrateScene.wide(): boolean
	local cam = workspace.CurrentCamera
	local view = cam.ViewportSize
	if view.X < 2 or view.Y < 2 then
		view = Vector2.new(1280, 800)
	end
	local s = math.clamp(math.min(view.X / 1280, view.Y / 800), 0.55, 1)
	local w, h = view.X / s * frame.w, view.Y / s * frame.h
	return w >= 900 and w > h * 1.25
end

local function endLeaving()
	local l = leaving
	if l then
		leaving = nil
		l.s.folder:Destroy()
	end
end

-- The next crate, kept back a moment while a won car pulls away: rigging the car, building a crate
-- and drawing the menu all in one frame held the picture up.
local coming: { def: any, pace: Pace?, phase: Phase?, from: number }? = nil
local COMING_AFTER = 0.2

local function clearStage()
	coming = nil
	local s = stage
	if s then
		stage = nil
		s.folder:Destroy()
	end
end

local poseOpen: (s: Stage, style: string, after: number, fold: number?) -> ()
local handOver: (s: Stage, quick: boolean) -> () -- (below, with the leaving itself)

-- One crate on the lift, from dropping in to its prize: made fresh for every crate. An opened one
-- hands over to it: what was won leaves as the new one falls in.
function CrateScene.run(def: any, pace: Pace?, now: boolean?)
	local before = stage
	if before and before.st.landed and pace ~= "show" then
		handOver(before, pace == "quick")
	end
	clearStage()
	if pace == "show" then
		endLeaving()
	end
	if not depot then
		return
	end
	if leaving and leaving.at == clock and not now then
		coming = { def = def, pace = pace, phase = nil, from = clock + COMING_AFTER }
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "Stage"
	folder.Parent = depot
	local glow = def.look.glow
	local crate = CrateModel.new(folder, def, glow)
	local prizeNode = node(nil)
	local plate = node(nil)
	Turntable(folder, plate)
	-- The light that shoots up out of the crate as it bursts: a soft shaft, gone in a second.
	local beamPart = part(folder, Vector3.new(0.1, 0.1, 0.1), CFrame.new(ORIGIN + P(0, LIFT + 0.1, 0)), { transparency = 1, shadow = false })
	local foot, top = Instance.new("Attachment"), Instance.new("Attachment")
	top.Position = P(0, 6.5, 0)
	foot.Parent, top.Parent = beamPart, beamPart
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = top, foot
	beam.FaceCamera = true
	beam.LightEmission = 0.7
	beam.LightInfluence = 0
	beam.Segments = 1
	beam.TextureMode = Enum.TextureMode.Stretch
	beam.TextureSpeed = 0
	if AuraTextures.towerbeam and AuraTextures.towerbeam.id ~= 0 then
		Pictures.set(beam, "Texture", AuraTextures.towerbeam.id)
	end
	beam.Color = ColorSequence.new(hex(glow))
	beam.Enabled = false
	beam.Parent = beamPart
	-- Dust puffed out from under the prize as it lands.
	local dustPart = part(folder, Vector3.new(PLATE_R * 1.5, 0.05, PLATE_R * 1.5), CFrame.new(ORIGIN + P(0, PLATE_Y + 0.05, 0)), { transparency = 1, shadow = false })
	local dust = Instance.new("ParticleEmitter")
	if AuraTextures.smokehaze and AuraTextures.smokehaze.id ~= 0 then
		Pictures.set(dust, "Texture", AuraTextures.smokehaze.id)
	else
		dust.Texture = "rbxasset://textures/particles/smoke_main.dds"
	end
	dust.Rate = 0
	dust.Shape = Enum.ParticleEmitterShape.Cylinder
	dust.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	dust.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	dust.Speed = NumberRange.new(3, 6)
	dust.Drag = 3.5
	dust.Acceleration = Vector3.new(0, 1, 0)
	dust.Lifetime = NumberRange.new(0.6, 1.1)
	dust.Rotation = NumberRange.new(0, 360)
	dust.RotSpeed = NumberRange.new(-30, 30)
	dust.Color = ColorSequence.new(hex("#cfc7ba"))
	dust.LightInfluence = 0.6
	dust.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 2.6) })
	dust.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.12, 0.6), NumberSequenceKeypoint.new(1, 1) })
	dust.Parent = dustPart
	local flashPart = part(folder, Vector3.new(0.1, 0.1, 0.1), CFrame.new(ORIGIN + P(0, 2.2, 0.6)), { transparency = 1, shadow = false })
	local lamps = part(folder, Vector3.new(0.1, 0.1, 0.1), HIDE, { transparency = 1, shadow = false })
	local keyPart = part(folder, Vector3.new(0.1, 0.1, 0.1), HIDE, { transparency = 1, shadow = false })
	local rimPart = part(folder, Vector3.new(0.1, 0.1, 0.1), HIDE, { transparency = 1, shadow = false })
	local s: Stage = {
		def = def,
		phase = "idle",
		drop = nil,
		look = nil,
		onReveal = nil,
		pace = pace or "full",
		folder = folder,
		crate = crate,
		glow = glow,
		st = {
			born = if leaving then math.max(clock, leaving.at + leaving.clear) else -1, openAt = -1, charged = false, revealed = false, landed = false, skip = false,
			vary = { lag = { 0, 0, 0, 0 }, side = 1 },
		},
		prize = nil,
		prizeNode = prizeNode,
		prizeSize = 1,
		prizeFoot = 0,
		prizeAlongX = false,
		plate = plate,
		beam = beam,
		dust = dust,
		paint = hex(glow),
		flash = light("PointLight", flashPart, { Color = hex(glow), Brightness = 0, Range = 48 }) :: PointLight,
		key = light("PointLight", keyPart, { Color = hex("#fff4e0"), Brightness = 0, Range = 36 }) :: PointLight,
		rim = light("PointLight", rimPart, { Color = hex(glow), Brightness = 0, Range = 28 }) :: PointLight,
		lamps = lamps,
		showers = {},
		ready = {},
		burstAt = nil,
		coinAt = nil,
	}
	;(s :: any).keyPart, (s :: any).rimPart = keyPart, rimPart
	stage = s
end

-- Builds the crate that was kept back.
local function bringIn()
	local c = coming
	if c then
		coming = nil
		CrateScene.run(c.def, c.pace, true)
		if stage and c.phase then
			stage.phase = c.phase
		end
	end
end

-- Whether the shapes of every part the car wears have reached this player.
function CrateScene.partsHere(look: CarLook): boolean
	for _, id in look.mods or {} do
		local name = `mod:{look.model}:{id}`
		if Builder.has(name) and not Builder.complete(name) then
			return false
		end
	end
	return true
end

-- Asks for the shapes of a look's car parts and waits for them (at once if they're here): they only
-- load when something asks, so a part or a part's paint was won on a car without a single part.
function CrateScene.fetchParts(look: CarLook?): boolean
	if not look or CrateScene.partsHere(look) then
		return true
	end
	Remote.meshesFor(look.model)
	-- (They reach this player one by one after the server has them.)
	local start = os.clock()
	while not CrateScene.partsHere(look) and os.clock() - start < 6 do
		task.wait(0.1)
	end
	return CrateScene.partsHere(look)
end

-- The prize to show (once the roll is back) in the crate's glow: its car (or coin pile).
local function dressPrize(s: Stage)
	local drop = s.drop
	if not drop then
		return
	end
	s.glow = CrateScene.TIER_GLOW[tierOf(drop)]
	local showCar = (drop.kind == "car" or drop.kind == "dupe" or drop.kind == "skin" or drop.kind == "skindupe" or drop.kind == "hat" or drop.kind == "piece" or drop.kind == "mod") and s.look ~= nil
	if showCar and s.look and not s.prize then
		local l = s.look
		local m = Thumb.carModel(l.model, { color = l.color, finish = l.finish, stripe = l.stripe }, l.hat, l.mods, l.skin, l.modSkin)
		if m then
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") then
					d.Anchored = true
					d.CanCollide = false
					d.CanQuery = false
					d.CanTouch = false
				end
			end
			local _, size = m:GetBoundingBox()
			-- 2.3 m long, as the web's prizeScale, but never more than 1.15 m tall: a bike with its
			-- rider scaled up to car length stood over the depot's sign.
			s.prizeSize = math.min(2.3 * K / math.max(size.X, size.Z, 0.1), 1.15 * K / math.max(size.Y, 0.1))
			m:PivotTo(CFrame.new(ORIGIN))
			local box, dims = m:GetBoundingBox()
			-- How high its pivot is over its wheels' bottom (library pivots aren't at the middle), at full size.
			s.prizeFoot = (m:GetPivot().Position.Y - (box.Position.Y - dims.Y / 2)) * s.prizeSize
			s.prizeAlongX = size.X > size.Z
			m:PivotTo(HIDE)
			m.Parent = s.folder
			s.prize = m
			-- Drawn again with its parts on once they're in.
			local look = s.look
			if not CrateScene.partsHere(look) then
				task.spawn(function()
					if CrateScene.fetchParts(look) and stage == s and s.prize == m then
						s.prize = nil
						m:Destroy()
						dressPrize(s)
					end
				end)
			end
		end
	elseif isCoins(drop) and not showCar and #s.prizeNode.items == 0 then
		CoinPile(s.folder, s.prizeNode)
	end
end

-- What the crate on the lift is doing: idle, waiting on the roll (it shakes) or opening, with the
-- prize it holds (and the car to show it on), and what to do once it's shown.
function CrateScene.update(phase: Phase, drop: any?, look: CarLook?, onReveal: (() -> ())?)
	if coming then
		if not drop then
			coming.phase = phase
			return
		end
		bringIn()
	end
	local s = stage
	if not s then
		return
	end
	s.phase = phase
	if drop ~= s.drop then
		s.drop = drop
		s.look = look
		dressPrize(s)
	end
	s.onReveal = onReveal
end

-- How long after a prize that doesn't drive off starts to go down the next crate falls in.
local SINK_CLEAR = 0.15

-- Done with an opened crate: it folds away into the lift and what it held leaves. A car drives off
-- (your own in its new paint, hat or part too); coins and the rest go down with the turntable.
function handOver(s: Stage, quick: boolean)
	local drop, m = s.drop, s.prize
	if Settings.reduced() or not drop then
		return
	end
	endLeaving()
	local turn = s.st.turn or 0
	local drives = m ~= nil and not quick and not s.prizeAlongX and not (drop.kind == "piece" and not drop.uid)
	s.beam.Enabled = false
	s.flash.Brightness = 0
	local car: CrateShow.Leaving? = nil
	if m and drives then
		-- (Finish any rocking first: it's measured standing level on its wheels.)
		m:PivotTo(CFrame.new(ORIGIN + P(0, PLATE_Y, 0)) * CFrame.Angles(0, turn, 0) * CFrame.new(0, s.prizeFoot, 0))
		local function floor(t: number, r: number): number
			local plate = PLATE_Y + (LIFT + 0.02 - PLATE_Y) * Motion.away(t, turn).sink
			-- (Off the lift's edge over a tyre's length, not a step.)
			local k = math.clamp((r - 1.42) / 0.34, 0, 1)
			return plate * (1 - k * k * (3 - 2 * k))
		end
		car = CrateShow.leave(m, (s.look :: CarLook).model, turn, s.prizeFoot, floor, s.dust, s.folder)
		Sfx.play("arcade-rev", { length = 1.7, volume = 0.45 })
	end
	local clear = if drives then Motion.AWAY_CLEAR elseif quick then 0.05 else SINK_CLEAR
	leaving = {
		s = s, car = car, at = clock, cam = workspace.CurrentCamera.CFrame, turn = turn, clear = clear,
		fold = if quick then 0.26 elseif drives then 0.62 else 0.5,
		len = clear + (if quick then PACE.quick.drop else PACE.full.drop), -- (the camera's back as it lands)
	}
	stage = nil
end

-- When the next crate starts to fall, on the scene's clock, while one's being handed over to.
function CrateScene.nextAt(): number?
	return if leaving then leaving.at + leaving.clear else nil
end

-- One frame of an opened crate leaving: its sides draw in to the lift and its lid and lock shrink
-- away, and the turntable sinks back into the lift as the car pulls off it (or takes the prize down).
local function stepLeaving(dt: number)
	local l = leaving
	if not l then
		return
	end
	local s, t = l.s, clock - l.at
	local x = math.clamp(t / l.fold, 0, 1)
	local fold = x * x * (3 - 2 * x)
	if s.burstAt then
		poseOpen(s, OPEN_STYLE[s.def.id] or "pop", clock - s.burstAt, fold)
	end
	s.crate.root.visible = x < 1 and s.pace ~= "show"
	place(s.crate.root, CFrame.new(ORIGIN))
	if l.car then
		local a = Motion.away(t, l.turn)
		s.plate.visible = t < l.len - 0.05
		place(s.plate, CFrame.new(ORIGIN + P(0, PLATE_Y + (LIFT - 0.03 - PLATE_Y) * a.sink, 0)) * CFrame.Angles(0, if a.gone > 0 then Motion.away(0.59, l.turn).heading else a.heading, 0))
	else
		local at = CFrame.new(ORIGIN + P(0, PLATE_Y - 2.1 * fold, 0)) * CFrame.Angles(0, l.turn, 0)
		s.plate.visible = x < 1
		place(s.plate, at)
		s.prizeNode.visible = s.prizeNode.visible and x < 1
		place(s.prizeNode, at)
		if s.prize then
			s.prize:PivotTo(if x < 1 then at * CFrame.new(0, s.prizeFoot, 0) else HIDE)
		end
	end
	local dim = math.max(0, 1 - t / l.len)
	s.key.Brightness = math.min(s.key.Brightness, dim)
	s.rim.Brightness = math.min(s.rim.Brightness, dim)
	for _, sh in s.showers do
		if (sh :: any).coin then
			-- (Coins on the floor go down through it, one after another.)
			local lie = l.coins
			if not lie then
				lie = {}
				for i, p in sh.parts do
					lie[i] = p.CFrame
				end
				l.coins = lie
			end
			local cfs = {}
			for i, at in lie do
				local k = math.clamp((t / l.fold - (i % 9) / 9 * 0.6) / 0.4, 0, 1)
				cfs[i] = if k < 1 then at - Vector3.new(0, (at.Y - ORIGIN.Y + 0.4 * K) * k * k, 0) else HIDE
			end
			moveAll(sh.parts, cfs)
		elseif s.burstAt then
			sh.step(clock - s.burstAt, math.min(dt, 1 / 30))
		end
	end
	-- (What still flutters down does so round the next crate.)
	local settled = s.burstAt == nil or clock - s.burstAt > 4.8
	if l.car then
		if l.car.step(t) and settled then
			endLeaving()
		end
	elseif t > l.len and (settled or t > 3) then
		endLeaving()
	end
end

-- The prizes on show stand under the floor while a crate opens and its prize leaves, and come up as
-- the next one falls in.
local function tucked(): boolean
	local l = leaving
	return ((stage and stage.phase) or (coming and coming.phase) or "idle") ~= "idle" or (l ~= nil and clock < l.at + l.clear)
end

-- The best cars the picked crate holds, on show behind it (best first).
function CrateScene.showPrizes(cars: { CrateShow.Car })
	local key = tostring(CrateScene.wide())
	for _, c in cars do
		key ..= `,{c.model}/{if c.hat then c.hat.id else c.skin or ""}`
	end
	if not depot or (shown and shown.key == key) then
		return
	end
	if shown then
		shown.show.folder:Destroy()
	end
	shown = { key = key, show = CrateShow.prizes(depot, cars, CrateScene.wide(), clock, Settings.reduced(), tucked()) }
end

-- How far up the prize stands once it's shown: 1 clears a name and buttons under it.
function CrateScene.raise(k: number)
	liftTo = k
end

-- Called at the end of every frame with the seconds since the prize landed (below 0: still to come;
-- nil: not burst yet) and the scene's own clock, so what's written over the depot keeps step with it.
CrateScene.onFrame = nil :: ((landed: number?, now: number) -> ())?
local function landedFor(s: Stage?): number?
	if not s or not s.burstAt then
		return nil
	end
	local Pc = if s.pace == "quick" then PACE.quick else PACE.full
	return clock - s.burstAt - Pc.rise - Pc.lift
end
function CrateScene.times(): (number?, number)
	return landedFor(stage), clock
end

-- A tap to skip: lands the crate at once and jumps to the burst.
function CrateScene.skip()
	local s = stage
	if s then
		s.st.skip = true
	end
end

local PIVOT = Vector3.new(0, 1, 0)
local LOOK_AT = Vector3.new(0, 1.5, -0.6)
local PRIZE_AT = Vector3.new(0, 1, 0)

local function rotateAbout(v: Vector3, pivot: Vector3, a: number): Vector3
	return pivot + CFrame.Angles(0, a, 0):VectorToWorldSpace(v - pivot)
end

-- The angle an unopened crate stands at, showing its front and one side.
local STAND = -0.3
-- The jump the prize makes out of the crate at each pace: how long (its `lift`) and how high.
local APEX = { full = 1.3, quick = 0.5 }

-- Paints the crate's glow (its core, jewels and lights) in a colour.
local function paintGlow(s: Stage, c: Color3)
	if c == s.paint then
		return
	end
	s.paint = c
	for _, g in s.crate.glows do
		g.Color = c
	end
	s.crate.coreLight.Color = c
	s.flash.Color = c
	s.rim.Color = c
	s.beam.Color = ColorSequence.new(c)
end

-- The crate before it bursts: dropping in, standing with something knocking about inside, rattling
-- harder and harder, and jumping as it strains.
local function poseShut(s: Stage, now: number, dt: number, t: number, charge: number, hops: { number }, drop: number)
	local st = s.st
	local age = now - st.born
	local fall = math.min(1, age / drop)
	local y = LIFT + (1 - fall * fall) * 5
	local k = (age - drop) / BOUNCE
	if fall >= 1 and k < 1 then
		y = LIFT + math.sin(k * math.pi) * 0.12 * (1 - k)
	end
	local rx, rz, lid = 0, 0, 0
	if s.phase == "idle" then
		if k > 1 then
			local n = Motion.knock(age)
			y += n.hop
			rz, lid = n.rz, n.lid
		end
	elseif t >= 0 or s.phase == "wait" then
		local n = Motion.rattle(now, charge)
		rx, rz, lid = n.rx, n.rz, n.lid
		for i, h in hops do
			if t >= h and t < h + 0.18 then
				local x = (t - h) / 0.18
				y += 4 * x * (1 - x) * (0.07 + (i - 1) * 0.05)
			end
		end
	end
	-- It stands at an angle and squares up to the camera before it opens.
	if s.phase == "idle" then
		st.ry = STAND
	else
		st.ry = (st.ry or 0) * math.exp(-7 * dt)
	end
	-- Rocking lifts it on to an edge.
	y += (math.abs(math.sin(rx)) + math.abs(math.sin(rz))) * S / 2
	local c = s.crate
	c.root.cf = CFrame.new(P(0, y, 0)) * CFrame.Angles(rx, st.ry, rz)
	c.lid.cf = CFrame.new(P(0, S + 0.15 + lid, 0)) * CFrame.Angles(-lid * 0.7, 0, lid * 0.5)
	-- The sides strain outward as it fills with light.
	local bulge = charge * charge * (0.035 + 0.02 * math.sin(now * 33))
	for _, g in c.panels do
		g.cf = CFrame.Angles(bulge, 0, 0)
	end
	for _, l in c.loose do
		l.node.cf = CFrame.Angles(bulge, 0, 0)
	end
	-- Light: a peep under the lid with each knock, then more and more.
	c.core.Transparency = 1 - math.max(charge * 0.8, lid * 5 * (if s.phase == "idle" then 1 else 0))
	c.coreLight.Brightness = math.max(charge, lid * 4)
end

-- The crate once it has burst, `after` seconds on: each kind comes apart its own way.
-- (`fold`: 0 to 1 as it's put away again: the sides draw in to the lift like shutters, and what was
-- thrown off shrinks away where it lies.)
function poseOpen(s: Stage, style: string, after: number, fold: number?)
	local out = 1 - (fold or 0)
	local falling = if s.pace == "quick" then after * QUICKER else after
	local st, c = s.st, s.crate
	c.root.cf = CFrame.new(P(0, LIFT - 0.3 * (1 - out), 0))
	local lid = c.lid
	lid.scale = Vector3.one * math.max(0.01, out)
	if style == "chest" then
		-- The lid swings back on its hinge, then goes over with the back as that falls.
		local a = Motion.chestLid(falling)
		local b = Motion.side(falling - BACK_LAG)
		local hinge = Vector3.new(0, 0.15 + S * out * math.cos(b), -S / 2 - S * out * math.sin(b))
		lid.cf = CFrame.new(hinge * K) * CFrame.Angles(-a, 0, 0) * CF(0, 0, S / 2 * out)
	elseif style == "shatter" then
		lid.visible = false
	else
		-- Blown off: over and over, down on the floor behind, a bounce and still.
		local g = THROWN[style]
		local d = Motion.thrown(after, S + 0.15 + LIFT, g.vy, g.x * st.vary.side, g.z)
		local lie = if d.y < 0.005 and d.turn >= 2 * math.pi then 0 else d.tip
		-- (It turns about its own middle, heading the way it's thrown.)
		local axis = Vector3.new(g.z, 0, -g.x * st.vary.side).Unit
		lid.cf = CFrame.new(P(d.x, d.y - LIFT + 0.03 + math.abs(math.sin(lie)) * S / 2, d.z)) * CFrame.fromAxisAngle(axis, d.turn + lie) * CFrame.Angles(0, st.vary.side * math.min(1, after) * 0.35, 0)
	end
	for i, g in c.panels do
		-- Each side goes a moment after the last, in a different order every time.
		local at = falling - st.vary.lag[i]
		if style == "shatter" then
			g.visible = false
		elseif style == "roll" then
			-- Shutters drop into the base under the turntable.
			local x = math.clamp((at - 0.03) / 0.32, 0, 1)
			g.visible = x < 1
			g.scale = Vector3.new(1, 1 - 0.93 * x * x, 1)
			g.cf = CFrame.identity
		else
			g.cf = CFrame.Angles(Motion.side(if style == "chest" and i == 2 then falling - BACK_LAG else at), 0, 0)
			g.scale = Vector3.new(1, math.max(0.01, out), 1)
		end
	end
	-- The lock or latches: snapped off, over and over, down flat on the floor in front.
	for i, l in c.loose do
		local side, far = if l.at.X > 0 then 1 else -1, if #c.loose == 1 then LOOSE.lockX else LOOSE.x
		local from = 0.15 + LIFT + l.at.Y
		local d = Motion.thrown(after, from, LOOSE.vy + i * 0.3, far * side - l.at.X, LOOSE.z - S / 2 - l.at.Z)
		local flat = math.min(1, d.turn / (2 * math.pi))
		-- (Heights here are from the front's hinge.)
		local mid = Vector3.new(l.at.X + d.x, d.y - 0.15 - LIFT + 0.07 * flat, l.at.Z + d.z)
		l.node.scale = Vector3.one * math.max(0.01, out)
		l.node.cf = CFrame.new(mid * K) * CFrame.Angles(d.turn - math.pi / 2 * flat, 0, side * 0.6 * flat) * CFrame.new(-l.at * K * out)
	end
	c.core.Transparency = 1 - math.max(0, 1 - after * 4) * 0.85
	c.coreLight.Brightness = math.max(0.12, 1.9 * (1 - after * 1.5))
end

-- The camera at the crate's view, or on its way back there from the prize as a won car goes.
local function aimBack(cam: Camera)
	local l = leaving
	if l then
		local x = math.clamp((clock - l.at) / l.len, 0, 1)
		cam.CFrame = l.cam:Lerp(base, x * x * (3 - 2 * x))
	else
		cam.CFrame = base
	end
end

local function tick(dt: number)
	local s = stage
	local cam = workspace.CurrentCamera
	clock += dt
	if shown then
		shown.show.step(clock, dt, tucked())
	end
	stepLeaving(dt)
	if coming and clock >= coming.from then
		bringIn()
		s = stage
	end
	if not s then
		aimBack(cam)
		if leaving and CrateScene.onFrame then
			CrateScene.onFrame(nil, clock)
		end
		return
	end
	lifted += (liftTo - lifted) * (1 - math.exp(-7 * dt))
	local now = clock
	local st = s.st
	local show = s.pace == "show"
	local quick = s.pace == "quick"
	local Pc = if quick then PACE.quick else PACE.full
	local style = OPEN_STYLE[s.def.id] or "pop"
	local drama = DRAMA[style]
	local drop = s.drop
	local coins = isCoins(drop)
	local tier = if drop then tierOf(drop) else 1
	if st.born < 0 then
		st.born = now
		-- A prize already won goes straight back on the turntable: no crate.
		if show then
			st.openAt = now - 10
			s.burstAt = now - 10
			st.revealed, st.charged, st.landed = true, true, true
		end
	end
	-- A quick open bursts as its landing bounce ends; a full one starts straining once it has
	-- landed and bounced.
	if s.phase == "open" and st.openAt < 0 then
		st.openAt = math.max(now, st.born + Pc.drop + (if quick then 0 else BOUNCE))
	end
	if st.skip then
		st.skip = false
		st.born = math.min(st.born, now - Pc.drop - BOUNCE)
		if st.openAt > 0 then
			st.openAt = math.min(st.openAt, now - Pc.settle)
		end
	end
	local t = if st.openAt > 0 then now - st.openAt else -1
	local charge = math.clamp(t / Pc.charge, 0, 1)
	if t >= 0 and not st.charged then
		st.charged = true
		Sfx.crate.charge(Pc.charge)
	end
	-- What flies out is made while it shakes, a kind a frame, not in the very frame it bursts.
	local function confetti(): Shower
		return Burst(s.folder, s.glow, math.min(1.3, drama.confetti * (if tier >= 4 then 1.5 elseif tier == 3 then 1.2 else 0.8)))
	end
	if t >= 0 and s.burstAt == nil and drop then
		if not s.ready.burst then
			s.ready.burst = confetti()
		elseif style == "shatter" and not s.ready.shards then
			s.ready.shards = Shards(s.folder, s.def.look.glow)
		end
	end
	if t >= Pc.charge and s.burstAt == nil then
		-- Burst. Which side the lid goes and which side falls first change every time, so no two
		-- openings look the same.
		s.burstAt = now
		st.vary = {
			lag = { math.random() * 0.06, math.random() * 0.06, math.random() * 0.06, math.random() * 0.06 },
			side = if math.random() < 0.5 then -1 else 1,
		}
		Sfx.crate.open(s.def.id)
		if s.def.id ~= "street" then
			Sfx.boost()
		end
		if drop then
			Sfx.crate.reveal(tier - 1, coins)
		end
		-- The rarer the prize, the more is thrown up with it.
		table.insert(s.showers, s.ready.burst or confetti())
		if style == "shatter" then
			table.insert(s.showers, s.ready.shards or Shards(s.folder, s.def.look.glow))
		end
		if coins and drop then
			s.coinAt = now + 0.1
			local c = CoinBurst(s.folder, s.prize ~= nil, drop.kind == "coins" and drop.jackpot == true, style)
			;(c :: any).coin = true
			table.insert(s.showers, c)
		end
	end
	local after = if s.burstAt then now - s.burstAt else -1

	-- The glow: the crate's own colour while it waits, then up through the tiers as it strains.
	local want = if s.phase == "idle" or not drop then s.def.look.glow else CrateScene.TIER_GLOW[if after >= 0 then tier else Motion.tease(t, Pc.hops, tier)]
	paintGlow(s, if after >= 0 then hex(want) else s.paint:Lerp(hex(want), 1 - math.exp(-14 * dt)))

	s.crate.root.visible = not show and now >= st.born
	if after < 0 then
		poseShut(s, now, dt, t, charge, Pc.hops, Pc.drop)
	else
		poseOpen(s, style, after)
	end
	place(s.crate.root, CFrame.new(ORIGIN))
	-- (Softer in a ×10 run, where ten come one after the other, and with Settings > Reduce flashing.)
	local burst = drama.flash * (if Settings.calmFlash() then 0.2 elseif quick then 0.4 else 1)
	s.flash.Brightness = if after >= 0 then math.max(0, burst * (1 - after * 3)) / 20 else 0

	-- The shaft of light: up at once, then fading. (It stops clear of the turntable: a beam that meets
	-- the plate draws a straight line across it.)
	local shaft = if after >= 0 and not show then math.min(1, after * 9) * math.exp(-after * 2.6) * (if quick then 0.6 else 1) else 0
	s.beam.Enabled = shaft > 0.02
	if s.beam.Enabled then
		local w = 3.4 * K * drama.beam * (0.7 + 0.3 * math.min(1, after * 3))
		s.beam.Width0, s.beam.Width1 = w * 1.15, w
		s.beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.45, 1 - shaft * 0.45), NumberSequenceKeypoint.new(0.8, 1 - shaft * 0.75), NumberSequenceKeypoint.new(0.93, 1), NumberSequenceKeypoint.new(1, 1) })
	end

	-- The turntable comes up out of the lift as the sides fall away.
	local up = math.clamp(((if quick then after * QUICKER else after) - PLATE_UP[style]) / 0.28, 0, 1)
	up = up * up * (3 - 2 * up)
	-- The prize jumps out of the crate, spinning, and comes down on it.
	local L = Motion.leap(after - Pc.rise, Pc.lift, if quick then APEX.quick else APEX.full)
	local own = coins and s.prize == nil
	-- A car goes on turning slowly on the plate; a heap of coins stops facing the camera.
	local turn = if own then (1 - L.turned) * math.pi * 2 else -1 + math.max(0, after - Pc.rise) * 0.28 - (1 - L.turned) * 2.6
	st.turn = turn
	s.plate.visible = up > 0
	s.plate.scale = Vector3.one * (0.5 + 0.5 * up)
	place(s.plate, CFrame.new(ORIGIN + P(0, LIFT + 0.12 + (PLATE_Y - LIFT - 0.12) * up, 0)) * CFrame.Angles(0, turn, 0))
	local at = CFrame.new(ORIGIN + P(0, PLATE_Y + L.y, 0)) * CFrame.Angles(0, turn, 0)
	local nose = if s.prizeAlongX then CFrame.Angles(0, 0, L.pitch) else CFrame.Angles(L.pitch, 0, 0)
	local pn = s.prizeNode
	pn.visible = L.size > 0
	pn.scale = Vector3.one * math.max(0.01, L.size * 1.25)
	place(pn, at * CF(0, math.abs(math.sin(L.pitch)) * 0.45, 0) * nose)
	local m = s.prize
	if m then
		if L.size > 0 then
			local size = s.prizeSize * L.size
			pcall(function()
				if math.abs(m:GetScale() - size) > 0.0005 * size then
					m:ScaleTo(size)
				end
			end)
			-- It stands on its wheels; tipping its nose lifts it on to the other axle.
			m:PivotTo(at * CFrame.new(0, math.abs(math.sin(L.pitch)) * 0.75 * K, 0) * nose * CFrame.new(0, s.prizeFoot * L.size, 0))
		else
			m:PivotTo(HIDE)
		end
	end
	if L.landed >= 0 and not st.landed then
		st.landed = true
		if L.landed < 0.3 then
			s.dust:Emit(if own then 10 else 16)
			if not quick then
				Sfx.play(if own then "rescue-land" else "rescue-land-car", { volume = 0.5 })
			end
		end
	end

	if after >= 0 then
		-- The prize's own lights: a soft white key from the camera's side and a rim in its tier's colour.
		local keyPart, rimPart = (s :: any).keyPart :: BasePart, (s :: any).rimPart :: BasePart
		local still = CFrame.new(at.Position)
		keyPart.CFrame = still * CF(0.8, 2.6, 3.2)
		rimPart.CFrame = still * CF(0, 2.4, -2.4)
		-- Pale paint (white, pink, yellow) took the full key and rim and burned to pure white in
		-- the live game's bloom: dim both the paler the prize.
		local lum = 0.5
		if s.look and s.look.color then
			local ok, c = pcall(Color3.fromHex, s.look.color)
			if ok then
				lum = 0.3 * c.R + 0.59 * c.G + 0.11 * c.B
			end
		end
		s.key.Brightness = L.size * (0.75 - 0.45 * lum)
		s.rim.Brightness = L.size * (0.5 - 0.25 * lum)
		if not st.revealed and after > Pc.settle - Pc.charge then
			st.revealed = true
			if s.onReveal then
				task.spawn(s.onReveal)
			end
		end
		-- Camera: a knock at the burst and a smaller one as the prize lands, a slow push in, then
		-- down and in to a showroom view of the prize. Diamond also swings part way round the crate.
		local jar = if show then 0 else Motion.jar(after, drama.kick) - (if L.landed >= 0 and not quick then Motion.jar(L.landed, 0.05) else 0)
		local b = raw.pos
		local push = math.min(after, 2) * drama.push
		local pos = Vector3.new(b.X, b.Y + jar - push * 0.34, b.Z - push)
		local hk = math.clamp((after - (Pc.settle - Pc.charge) + 0.55) / 1.2, 0, 1)
		local h = hk * hk * (3 - 2 * hk)
		local hero = Vector3.new(PRIZE_AT.X + (b.X - PRIZE_AT.X) * 0.8, PRIZE_AT.Y + (b.Y - PRIZE_AT.Y) * 0.45 + jar, PRIZE_AT.Z + (b.Z - PRIZE_AT.Z) * 0.8)
		pos = pos:Lerp(hero, h)
		local aim = LOOK_AT:Lerp(PRIZE_AT, h) + Vector3.new(0, jar * 0.5, 0)
		if drama.orbit > 0 then
			local o = math.min(1, after / 1.8)
			local a = drama.orbit * st.vary.side * o * o * (3 - 2 * o)
			pos = rotateAbout(pos, PIVOT, a)
			aim = rotateAbout(aim, PIVOT, a)
		end
		cam.CFrame = CrateScene.shoot(pos, aim, raw.raise * lifted * h)
	else
		aimBack(cam)
		s.key.Brightness = 0
		s.rim.Brightness = 0
	end
	for _, sh in s.showers do
		local t0 = if (sh :: any).coin then s.coinAt else s.burstAt
		if t0 then
			sh.step(now - t0, math.min(dt, 1 / 30))
		end
	end
	if CrateScene.onFrame then
		CrateScene.onFrame(landedFor(s), now)
	end
end

-- Hides the HUD's buttons around the menu (the HUD shows its own again as it updates, so this
-- runs every frame while the depot is up). Pop-ups stay: the ×10 prize cards and their Continue
-- button are one, and so is "you need more coins" (Kit.overlay; hidden, a ×10 opening had no way on).
local function hideHud()
	local hud, keep = hudRoot, hudKeep
	if not hud then
		return
	end
	if keep and not keep.Parent then
		keep = nil
	end
	for _, c in hud:GetChildren() do
		if c:IsA("GuiObject") and c.Name ~= "Popup" and c.Name ~= "PopupClosing" and c ~= keep and c.Visible and not (keep and keep:IsDescendantOf(c)) then
			c.Visible = false
			hidden[c] = true
		end
	end
end

-- Takes the camera to the depot (built the first time). `area` is the part of the screen the depot
-- shows in, as fractions of the screen; `hud` is the HUD's root, whose other screens step aside
-- while the depot is up (`keep` stays: the menu the depot is drawn in).
function CrateScene.enter(area: { x: number, y: number, w: number, h: number }, hud: Instance?, keep: Instance?)
	frame = area
	if not depot then
		local f = Instance.new("Folder")
		f.Name = "CrateDepot"
		Depot(f)
		depot = f
	end
	(depot :: Folder).Parent = workspace
	hudRoot, hudKeep = hud, keep
	if active then
		fit()
		return
	end
	active = true
	hidden = {}
	hideHud()
	TownCamera.setPaused(true)
	-- Brighter than the web's room fill (#3d4060, exposure -0.1): the ambient is all that lights the
	-- room (no lamps, see Depot), so the first frame is the final frame.
	local look = {
		ambient = hex("#c2bcd8"),
		brightness = 0,
		exposure = EXPOSURE,
		bloom = 0.3,
		threshold = 2,
		saturation = 0.22,
		contrast = 0.1,
		fog = hex("#120c1c"),
		fogStart = 12 * K,
		fogEnd = 30 * K,
	}
	DayNight.setIndoor(look)
	local cam = workspace.CurrentCamera
	cam.CameraType = Enum.CameraType.Scriptable
	oldFov = cam.FieldOfView
	fit()
	cam.CFrame = base
	RunService:BindToRenderStep("CrateDepot", Enum.RenderPriority.Camera.Value + 2, function(dt: number)
		hideHud()
		tick(math.min(dt, 1 / 20))
	end)
end

-- The depot's part of the screen changed (the window was resized).
function CrateScene.refit(area: { x: number, y: number, w: number, h: number })
	frame = area
	if active then
		fit()
	end
end

-- Gives the camera back to the town.
function CrateScene.leave()
	if not active then
		return
	end
	active = false
	RunService:UnbindFromRenderStep("CrateDepot")
	clearStage()
	endLeaving()
	if shown then
		shown.show.folder:Destroy()
		shown = nil
	end
	if depot then
		depot.Parent = nil
	end
	for g in hidden do
		g.Visible = true
	end
	hidden = {}
	hudRoot, hudKeep = nil, nil
	DayNight.setIndoor(nil)
	local cam = workspace.CurrentCamera
	cam.FieldOfView = oldFov
	TownCamera.setPaused(false)
end

-- One of the depot's crates on show somewhere else (the town squares' Crate Carousel,
-- client/TownSquare): built into `folder`, then posed with pose(at, scale, open), where `at` is
-- where the crate's floor sits, `scale` its size against the depot's and `open` (0 to 1) how far
-- its lid lifts and tips back for a peek, with the glow inside showing through.
export type Showpiece = { pose: (at: CFrame, scale: number, open: number) -> (), core: BasePart, light: PointLight }
function CrateScene.showpiece(folder: Instance, def: any): Showpiece
	local glow = def.look.glow
	local c = CrateModel.new(folder, def, glow)
	local rest = c.lid.cf
	local half = S / 2 * K
	return {
		pose = function(at: CFrame, scale: number, open: number)
			-- Hinged along the lid's back edge: its front comes up.
			c.lid.cf = rest * CFrame.new(0, open * 0.12 * K, -half) * CFrame.Angles(-open * 0.6, 0, 0) * CFrame.new(0, 0, half)
			c.core.Transparency = 1 - open * 0.75
			c.coreLight.Brightness = open * 3
			local parts, cfs = {}, {}
			Kit.flush(c.root, at, Vector3.one * scale, true, parts, cfs)
			moveAll(parts, cfs)
		end,
		core = c.core,
		light = c.coreLight,
	}
end

-- Moves the scene on by `dt` seconds (the previews step it by hand).
CrateScene.step = tick

-- What stands behind the crate (tools/emulate/depot, SHOWN=1).
function CrateScene.debugShown(): string
	return if shown then shown.key else ""
end

function CrateScene.active(): boolean
	return active
end

return CrateScene
