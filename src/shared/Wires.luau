--!strict
-- Hanging wires (telephone lines, power lines) drawn as Roblox Beams: one smooth curve that sags
-- between its ends. Thin parts in straight bits read as a jagged chain from any distance (each bit
-- a 0.12-stud block flickering in and out of a pixel, kinks at every joint); a Beam faces the
-- camera and bends smoothly, so a line reads as a line near and far.
--
-- A piece list (shared/OldRoad, shared/FarmProps) carries a wire as one invisible anchor piece
-- with a `wire` field: { x, y, z } its far end in the same frame as the piece's own place, sag (studs
-- down at the middle) and width. Wires.hang turns that into the Beam on the built part.

local Wires = {}

Wires.WIDTH = 0.16 -- a telephone wire's drawn width
Wires.COLOUR = "#24282b"

-- A cubic Bezier whose two handles both point straight down CurveSize studs from each end sags
-- 3/4 of that at its middle.
local HANDLE = 4 / 3

-- Hangs a wire on `part` (its anchor: invisible, anchored, built at the wire's near end) from
-- world point a to world point b, sagging `sag` studs at the middle.
function Wires.hang(part: BasePart, a: Vector3, b: Vector3, sag: number, width: number?, colour: string?)
	local down = Vector3.new(0, -1, 0)
	local along = b - a
	local flat = Vector3.new(along.X, 0, along.Z)
	local side = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.new(1, 0, 0)
	-- (An attachment's axis is its X: here straight down, so both handles hang below the ends.)
	local a0 = Instance.new("Attachment")
	a0.Name = "WireA"
	a0.Parent = part
	a0.WorldCFrame = CFrame.fromMatrix(a, down, side)
	local a1 = Instance.new("Attachment")
	a1.Name = "WireB"
	a1.Parent = part
	a1.WorldCFrame = CFrame.fromMatrix(b, down, side)
	local beam = Instance.new("Beam")
	beam.Name = "Wire"
	beam.Attachment0 = a0
	beam.Attachment1 = a1
	-- (Handle 1 runs back from its end along its axis: negative to hang it down too.)
	beam.CurveSize0 = sag * HANDLE
	beam.CurveSize1 = -sag * HANDLE
	beam.Segments = 16
	beam.Width0 = width or Wires.WIDTH
	beam.Width1 = width or Wires.WIDTH
	beam.FaceCamera = true
	beam.Color = ColorSequence.new(Color3.fromHex(colour or Wires.COLOUR))
	beam.Transparency = NumberSequence.new(0)
	beam.LightInfluence = 1
	beam.LightEmission = 0
	beam.Parent = part
	return beam
end

-- Where a hanging wire from a to b ({ x, y, z }) is at t (0..1) along it: the same curve the Beam
-- draws (tests and tools use it to check what a wire passes over).
function Wires.at(a: { number }, b: { number }, sag: number, t: number): (number, number, number)
	local u = 1 - t
	local h = sag * HANDLE
	-- Bezier: a, a - h up, b - h up, b.
	local function c(i: number, drop: boolean): number
		local p0, p3 = a[i], b[i]
		local p1, p2 = p0 - (if drop then h else 0), p3 - (if drop then h else 0)
		return u * u * u * p0 + 3 * u * u * t * p1 + 3 * u * t * t * p2 + t * t * t * p3
	end
	return c(1, false), c(2, true), c(3, false)
end

return Wires
