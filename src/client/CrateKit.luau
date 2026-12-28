--!strict
-- What the Crate Depot's things are built from (client/CrateScene, client/CrateModel): parts sized
-- in the web game's metres (K studs each), and a little scene graph for the ones that move together.

local SignText = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("SignText")) :: any

local CrateKit = {}

-- Studs per web metre, and where the depot stands: high over the town, so nothing of the town is
-- in view and the town's own lights don't reach it.
local K = 4
local ORIGIN = Vector3.new(0, 2600, 0)
-- Where parts go while they're hidden: under the depot's floor.
local HIDE = CFrame.new(ORIGIN - Vector3.new(0, 60, 0))
CrateKit.K, CrateKit.ORIGIN, CrateKit.HIDE = K, ORIGIN, HIDE

function CrateKit.hex(c: string): Color3
	return Color3.fromHex(c)
end
function CrateKit.P(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z) * K
end
function CrateKit.CF(x: number, y: number, z: number): CFrame
	return CFrame.new(x * K, y * K, z * K)
end
-- Roblox's cylinders lie along X; the web's stand along Y.
local UPRIGHT = CFrame.Angles(0, 0, math.pi / 2)
CrateKit.UPRIGHT = UPRIGHT

function CrateKit.rng(seed: number): () -> number
	local s = seed % 2147483647
	if s == 0 then
		s = 1
	end
	return function()
		s = (s * 16807) % 2147483647
		return s / 2147483647
	end
end

-- ── Parts ────────────────────────────────────────────────────────────────────────────────────────

export type Look = { color: string?, material: Enum.Material?, transparency: number?, shadow: boolean?, shape: string?, reflect: number? }

-- A part of size `size` (metres) at `cf` (studs), anchored and out of the way of everything else.
function CrateKit.part(parent: Instance, size: Vector3, cf: CFrame, look: Look): BasePart
	local p: BasePart
	if look.shape == "Wedge" then
		p = Instance.new("WedgePart")
	else
		local q = Instance.new("Part")
		if look.shape == "Cylinder" then
			q.Shape = Enum.PartType.Cylinder
		elseif look.shape == "Ball" then
			q.Shape = Enum.PartType.Ball
		end
		p = q
	end
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = look.shadow ~= false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = Vector3.new(math.max(0.05, size.X * K), math.max(0.05, size.Y * K), math.max(0.05, size.Z * K))
	p.CFrame = cf
	p.Color = CrateKit.hex(look.color or "#ffffff")
	p.Material = look.material or Enum.Material.SmoothPlastic
	p.Transparency = look.transparency or 0
	p.Reflectance = look.reflect or 0
	p.Parent = parent
	return p
end

-- Moves many parts at once (BulkMoveTo where there is one).
function CrateKit.moveAll(parts: { BasePart }, cfs: { CFrame })
	if #parts == 0 then
		return
	end
	local ok = pcall(function()
		workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end)
	if not ok then
		for i, p in parts do
			p.CFrame = cfs[i]
		end
	end
end

-- A little scene graph for the parts that move together (the crate, its panels and lid, the
-- prize): each node has a frame (studs, relative to its parent) and a scale its parts grow and
-- shrink by, as the web's three.js groups do.
export type Item = { part: BasePart, off: CFrame, size: Vector3, shown: Vector3? }
export type Node = { cf: CFrame, scale: Vector3, visible: boolean, items: { Item }, kids: { Node } }

function CrateKit.node(parent: Node?, cf: CFrame?): Node
	local n: Node = { cf = cf or CFrame.identity, scale = Vector3.one, visible = true, items = {}, kids = {} }
	if parent then
		table.insert(parent.kids, n)
	end
	return n
end

-- Adds a part to a node at `off` (studs, in the node's frame).
function CrateKit.put(n: Node, p: BasePart, off: CFrame): BasePart
	table.insert(n.items, { part = p, off = off, size = p.Size })
	return p
end

-- A block on a node: size and position in metres, an optional turn about Z (the web's rotation-z).
function CrateKit.block(folder: Instance, n: Node, w: number, h: number, d: number, x: number, y: number, z: number, look: Look, rot: CFrame?): BasePart
	local off = CrateKit.CF(x, y, z) * (rot or CFrame.identity)
	return CrateKit.put(n, CrateKit.part(folder, Vector3.new(w, h, d), off, look), off)
end

-- An upright cylinder (radius r, height h) on a node.
function CrateKit.cyl(folder: Instance, n: Node, r: number, h: number, x: number, y: number, z: number, look: Look, rot: CFrame?): BasePart
	local off = CrateKit.CF(x, y, z) * (rot or CFrame.identity) * UPRIGHT
	local l = table.clone(look)
	l.shape = "Cylinder"
	return CrateKit.put(n, CrateKit.part(folder, Vector3.new(h, r * 2, r * 2), off, l), off)
end

-- Where every part of a node (and its children) goes, given the node's parent frame and scale.
function CrateKit.flush(n: Node, at: CFrame, scale: Vector3, show: boolean, parts: { BasePart }, cfs: { CFrame })
	local here = at * CFrame.new(n.cf.Position * scale) * n.cf.Rotation
	local sc = scale * n.scale
	local vis = show and n.visible
	for _, it in n.items do
		table.insert(parts, it.part)
		if not vis then
			table.insert(cfs, HIDE)
			continue
		end
		local off = CFrame.new(it.off.Position * sc) * it.off.Rotation
		table.insert(cfs, here * off)
		local want = if sc == Vector3.one then it.size else Vector3.new(math.max(0.05, it.size.X * sc.X), math.max(0.05, it.size.Y * sc.Y), math.max(0.05, it.size.Z * sc.Z))
		if it.shown ~= want then
			it.shown = want
			it.part.Size = want
		end
	end
	for _, k in n.kids do
		CrateKit.flush(k, here, sc, vis, parts, cfs)
	end
end

function CrateKit.place(root: Node, at: CFrame)
	local parts, cfs = {}, {}
	CrateKit.flush(root, at, Vector3.one, true, parts, cfs)
	CrateKit.moveAll(parts, cfs)
end

function CrateKit.light(class: string, parent: BasePart, props: { [string]: any }): Light
	local l = Instance.new(class) :: Light
	for k, v in props do
		(l :: any)[k] = v
	end
	l.Parent = parent
	return l
end

-- A sign on the side of a part that faces the camera: text in a colour on a background. The
-- camera looks down -Z, so that's the part's Back face (+Z); on Front (-Z) the words faced the
-- wall and the signs showed up blank.
function CrateKit.sign(p: BasePart, text: string, fg: string, bg: string, font: Enum.Font, face: Enum.NormalId?)
	local g = Instance.new("SurfaceGui")
	g.Face = face or Enum.NormalId.Back
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 40
	g.LightInfluence = 0
	g.Brightness = 1.4
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundColor3 = CrateKit.hex(bg)
	t.BackgroundTransparency = 0
	t.BorderSizePixel = 0
	t.Text = text
	t.TextColor3 = CrateKit.hex(fg)
	t.TextScaled = true
	t.Font = font
	SignText.mark(t, font.Name)
	t.Parent = g
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0.14, 0)
	pad.PaddingBottom = UDim.new(0.14, 0)
	pad.PaddingLeft = UDim.new(0.05, 0)
	pad.PaddingRight = UDim.new(0.05, 0)
	pad.Parent = t
	g.Parent = p
end


return CrateKit
