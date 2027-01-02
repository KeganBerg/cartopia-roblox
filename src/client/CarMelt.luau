--!strict
-- A car melting in lava, drawn for its own player (shared/CarMelt works it all out): a copy of it whose big
-- pieces are bent point by point and coloured by their heat, its small ones carried along, its glass gone with
-- the hit, and the splash, flames, sparks and smoke round it. client/CraterJump calls it.

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Melt = require(Shared:WaitForChild("CarMelt")) :: any
local Detail = require(script.Parent.Detail) :: any
local EruptionShow = require(script.Parent.EruptionShow) :: any

local CarMelt = {}

local BANDS, SHADES = 16, 3 -- a bent piece's colours: by height, each in a few shades for its unevenness
local low = false

type Soft = { mesh: any, part: BasePart, ids: { any }, held: { any }, out: { Vector3 }, back: CFrame, scale: Vector3, colours: { any }, next: number, normals: number }
type Piece = { part: BasePart, rel: CFrame, held: any, colour: Color3, up: number, n: number, wheel: number?, glass: boolean, soft: Soft?, size: Vector3 }
export type Kit = { model: Model, pieces: { Piece }, wide: number, tall: number, long: number, weight: number, gone: boolean, queue: number, anchors: { Instance }, hit: any?, glowing: PointLight? }

local function noise(x: number, z: number): number
	return math.clamp(math.noise(x * 0.31 + 7.7, z * 0.31, 3.1) * 1.8, -1, 1)
end

-- Car space (x across, y up from under the wheels, z toward the nose) to the frame it stands in, whose -Z is ahead.
local function toFrame(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, -z)
end

-- Roblox's part in it (tools/emulate/craterjump.luau stands in for these). It makes no meshes that can be bent
-- unless the game's "Enable Mesh / Image APIs" setting is on: then the car burns and sinks in stiff pieces.
CarMelt._edit = function(part: any): any
	return (AssetService :: any):CreateEditableMeshAsync((Content :: any).fromUri(part.MeshId), { FixedSize = false })
end
CarMelt._part = function(mesh: any): any
	return (AssetService :: any):CreateMeshPartAsync((Content :: any).fromObject(mesh), { CollisionFidelity = Enum.CollisionFidelity.Box, RenderFidelity = Enum.RenderFidelity.Precise })
end
CarMelt._size = function(part: any): Vector3
	return part.MeshSize
end

-- One big piece as a mesh that can be bent. Yields now and then, so the drive up to the jump never hitches.
local function soften(kit: Kit, p: Piece)
	local part = p.part :: any
	local ok, mesh = pcall(CarMelt._edit, part)
	if not ok or not mesh then
		return
	end
	local made: any = nil
	ok = pcall(function()
		local scale = part.Size / CarMelt._size(part)
		local ids = mesh:GetVertices()
		local held, where = table.create(#ids), {}
		local began = os.clock()
		local function rest()
			if os.clock() - began > 0.002 then
				task.wait()
				began = os.clock()
			end
		end
		for i, id in ids do
			local q = p.rel * (mesh:GetPosition(id) * scale)
			held[i] = Melt.hold(q.X, q.Y, -q.Z, kit.wide, kit.tall, kit.long)
			local band = math.clamp(math.floor(q.Y / kit.tall * BANDS), 0, BANDS - 1)
			local shade = math.clamp(math.floor((noise(q.X, q.Z) + 1) / 2 * SHADES), 0, SHADES - 1)
			where[id] = band * SHADES + shade + 1
			if i % 200 == 0 then
				rest()
			end
		end
		local colours = {}
		for i = 1, BANDS * SHADES do
			colours[i] = mesh:AddColor(part.Color, 1)
		end
		for i, face in mesh:GetFaces() do
			local c = {}
			for k, v in mesh:GetFaceVertices(face) do
				c[k] = colours[where[v]]
			end
			mesh:SetFaceColors(face, c)
			if i % 200 == 0 then
				rest()
			end
		end
		made = CarMelt._part(mesh)
		made.Name = part.Name
		made.Size = part.Size
		made.Material, made.Reflectance = part.Material, part.Reflectance
		made.Color = Color3.new(1, 1, 1)
		made.TextureID = part.TextureID
		made.Anchored = true
		made.CanCollide, made.CanQuery, made.CanTouch = false, false, false
		p.soft = { mesh = mesh, part = made, ids = ids, held = held, out = table.create(#ids, Vector3.zero), back = p.rel:Inverse(), scale = Vector3.one / scale, colours = colours, next = 0, normals = 0 }
	end)
	if not ok or not made or kit.gone then
		p.soft = nil
		if made then
			made:Destroy()
		end
		pcall(mesh.Destroy, mesh)
		return
	end
	kit.queue += 1
end

-- Gets a copy of the car ready to melt: `drawn` as it stands, `stand` under its wheels facing its way.
function CarMelt.ready(drawn: Model, stand: CFrame): Kit?
	low = Detail.low()
	local model = drawn:Clone()
	model.Name = "MeltingCar"
	local lo, hi = Vector3.one * math.huge, Vector3.one * -math.huge
	local pieces: { Piece } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide, d.CanQuery, d.CanTouch = false, false, false
			d.LocalTransparencyModifier = 0
			if d.Transparency < 0.98 then
				local rel = stand:ToObjectSpace(d.CFrame)
				local x, y, z = rel.Position.X, rel.Position.Y, -rel.Position.Z
				local r, u, l = rel.RightVector, rel.UpVector, rel.LookVector
				local half = Vector3.new(
					math.abs(r.X) * d.Size.X + math.abs(u.X) * d.Size.Y + math.abs(l.X) * d.Size.Z,
					math.abs(r.Y) * d.Size.X + math.abs(u.Y) * d.Size.Y + math.abs(l.Y) * d.Size.Z,
					math.abs(r.Z) * d.Size.X + math.abs(u.Z) * d.Size.Y + math.abs(l.Z) * d.Size.Z
				) / 2
				local c = Vector3.new(x, y, z)
				lo, hi = lo:Min(c - half), hi:Max(c + half)
				table.insert(pieces, { part = d, rel = rel, held = nil, colour = d.Color, up = 0, n = noise(x, z), glass = d.Transparency > 0.05 or d.Material == Enum.Material.Glass, size = d.Size, wheel = if y + half.Y < 4.6 and half.Z * 2 < 5 and half.Y * 2 > 1 and y - half.Y < 0.9 then math.sign(x) else nil })
			end
		elseif d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("Beam") then
			d:Destroy()
		end
	end
	if #pieces == 0 then
		model:Destroy()
		return nil
	end
	local size = hi - lo
	local kit: Kit = { model = model, pieces = pieces, wide = size.X, tall = size.Y, long = size.Z, weight = Melt.weight(size.X, size.Y, size.Z), gone = false, queue = 0, anchors = {} }
	for _, p in pieces do
		p.held = Melt.hold(p.rel.Position.X, p.rel.Position.Y, -p.rel.Position.Z, kit.wide, kit.tall, kit.long)
		p.up = p.rel.Position.Y / kit.tall
	end
	task.spawn(function()
		for _, p in pieces do
			local d = p.part
			if kit.gone then
				return
			end
			if d:IsA("MeshPart") and not p.glass and not p.wheel and math.max(d.Size.X, d.Size.Y, d.Size.Z) > (if low then 9 else 4) then
				soften(kit, p)
			end
		end
	end)
	return kit
end

local function emit(kit: Kit, name: string, at: CFrame, size: Vector3, opts: any): ParticleEmitter
	local a = Instance.new("Part")
	a.Name = name
	a.Anchored = true
	a.CanCollide, a.CanQuery, a.CanTouch, a.CastShadow = false, false, false, false
	a.Transparency = 1
	a.Size = size
	a.CFrame = at
	a.Parent = workspace
	table.insert(kit.anchors, a)
	return EruptionShow.emitter(a, name, opts)
end

local fx: { [string]: ParticleEmitter } = {}

-- Into the lava: `at` where its surface meets the car, facing its way.
function CarMelt.begin(kit: Kit, at: CFrame, ahead: number, down: number): any
	local h = Melt.hit(kit.weight, kit.wide, kit.long, ahead, down)
	kit.hit = h
	kit.model.Parent = workspace
	for _, p in kit.pieces do
		if p.glass then
			p.part.Transparency = 1
			for _, d in p.part:GetChildren() do
				if d:IsA("Decal") then
					d.Transparency = 1
				end
			end
		end
	end
	local b = h.big
	local box = Vector3.new(kit.wide, 0.4, kit.long * 0.9)
	local many = if low then 0.45 else 1
	table.clear(fx)
	-- The splash: sheets of melt up off the nose, drops thrown further, the glass, then sparks.
	local nose = at * CFrame.new(0, 0.2, -kit.long * 0.4)
	local sheet = emit(kit, "MeltSheet", nose, Vector3.new(kit.wide * 1.1, 0.4, 3), { texture = "smoke", from = "#ffd76a", to = "#ff4a0c", light = 1, size = { 3.5 * b, 6.5 * b }, clear = { 0.02, 0.5 }, life = { 0.5, 0.95 }, rate = 0, speed = { 16 * b, 38 * b }, spread = 34, pull = Vector3.new(0, -66, 0), turn = 80 })
	sheet:Emit(math.floor(34 * many * b))
	local drops = emit(kit, "MeltDrops", at, box, { texture = "sparkles", from = "#ffe08a", to = "#ff5a14", light = 1, size = { 2.6, 0.6 }, clear = { 0, 0.1 }, life = { 0.8, 1.7 }, rate = 0, speed = { 22 * b, 62 * b }, spread = 46, pull = Vector3.new(0, -66, 0), turn = 90 })
	drops:Emit(math.floor(70 * many * b))
	local glass = emit(kit, "MeltGlass", at * CFrame.new(0, kit.tall * 0.8, 0), Vector3.new(kit.wide * 0.7, 1, kit.long * 0.4), { texture = "sparkles", from = "#e8f6ff", to = "#a8cfe0", light = 0.3, size = { 0.9, 0.5 }, clear = { 0.1, 0.6 }, life = { 0.6, 1.1 }, rate = 0, speed = { 10, 26 }, spread = 70, pull = Vector3.new(0, -60, 0), turn = 200 })
	glass:Emit(math.floor(40 * many))
	-- What goes on: flames off the burning paint and tyres, black smoke, sparks as it boils.
	fx.fire = emit(kit, "MeltFire", at, box, { texture = "fire", from = "#ffc65a", to = "#ff3d08", light = 0.85, size = { 4.6, 1.4 }, clear = { 0.1, 0.5 }, life = { 0.45, 0.95 }, rate = 46 * many, speed = { 6, 13 }, spread = 14, turn = 50 })
	fx.smoke = emit(kit, "MeltSmoke", at, box, { texture = "smoke", from = "#1a1513", to = "#3a322e", light = 0, size = { 4, 17 }, clear = { 0.25, 0.7 }, life = { 2.2, 3.6 }, rate = 16 * many, speed = { 11, 18 }, spread = 10, pull = Vector3.new(2, 1, 0), turn = 30 })
	fx.sparks = emit(kit, "MeltSparks", at, box, { texture = "sparkles", from = "#ffd070", to = "#ff5a14", light = 1, size = { 1.1, 0.3 }, clear = { 0, 0.3 }, life = { 0.9, 1.9 }, rate = 26 * many, speed = { 10, 26 }, spread = 40, pull = Vector3.new(0, -12, 0), turn = 90 })
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Shadows = Color3.fromHex("#ff7a2f"), 34, 3, false
	l.Parent = (fx.fire :: any).Parent
	kit.glowing = l
	CarMelt.step(kit, at, 0, 1)
	return h
end

-- As it is t seconds after the hit. share: of the points it may bend this frame (1: all).
function CarMelt.step(kit: Kit, at: CFrame, t: number, share: number?): CFrame
	local h = kit.hit
	local z, y, p = Melt.at(h, t)
	local wide, tall, long = kit.wide, kit.tall, kit.long
	local roll = -0.07 * Melt.smooth(1.5, 6, t) + 0.03 * math.sin(t * 9) * math.exp(-t * 4)
	local stand = at * CFrame.new(0, y, -z) * CFrame.Angles(-p, 0, roll)
	local crush = Melt.crush(h, t)
	local sag = Melt.sag(t, wide, tall, long)
	local budget = math.floor((if low then 1400 else 5200) * (share or 1))
	for i, q in kit.pieces do
		local s = q.soft
		if s and s.part.Parent == nil and not kit.gone then
			s.part.Parent = kit.model
			q.part.Transparency = 1
			q.part:ClearAllChildren()
			s.next = 0
			-- (All of it at once the first time: it may be joining a wreck already bent.)
			budget = math.max(budget, #s.ids)
		end
		if s then
			s.part.CFrame = stand * q.rel
			-- Bent a stretch at a time, round and round, and handed over whole.
			local n = #s.ids
			local held, out, back, scale = s.held, s.out, s.back, s.scale
			while budget > 0 and s.next < n do
				s.next += 1
				budget -= 1
				local X, Y, Z = Melt.move(held[s.next], sag, crush, wide, tall, long)
				out[s.next] = (back * toFrame(X, Y, Z)) * scale
			end
			if s.next >= n then
				s.next = 0
				s.mesh:BatchSetValues(s.ids, out)
				local c = {}
				for band = 0, BANDS - 1 do
					for shade = 0, SHADES - 1 do
						local hot = Melt.heat(t, (band + 0.5) / BANDS, (shade - (SHADES - 1) / 2) * 0.9)
						c[band * SHADES + shade + 1] = Color3.new(Melt.colour(hot, q.colour.R, q.colour.G, q.colour.B))
					end
				end
				s.mesh:BatchSetValues(s.colours, c)
				if t > 1.6 and (s.part :: any).TextureID ~= "" then
					(s.part :: any).TextureID = ""
				end
				-- (Its creases catch the light: worked out again a few times as it folds.)
				local due = if t > 5 then 3 elseif t > 3 then 2 elseif t > 0.25 then 1 else 0
				if due > s.normals and not low then
					s.normals = due
					for _, id in s.mesh:GetNormals() do
						s.mesh:ResetNormal(id)
					end
				end
			end
			continue
		end
		if q.glass then
			continue
		end
		local X, Y, Z = Melt.move(q.held, sag, crush, wide, tall, long)
		local hot = Melt.heat(t, q.up, q.n)
		q.part.Color = Color3.new(Melt.colour(hot, q.colour.R, q.colour.G, q.colour.B))
		if t > 1.6 and i % 4 == math.floor(t * 30) % 4 then
			for _, d in q.part:GetChildren() do
				if d:IsA("Decal") then
					d.Transparency = math.max(d.Transparency, math.clamp((t - 1.6) / 1.2, 0, 1))
				end
			end
		end
		local turn = CFrame.identity
		if q.wheel then
			-- (The tyres go first: off their hubs, over on their sides and under.)
			local a = Melt.smooth(1.2 + (if q.rel.Position.Z > 0 then 0 else 0.35) + (if q.wheel > 0 then 0.15 else 0), 4.5, t)
			turn = CFrame.Angles(0, 0, -q.wheel * a * 0.75)
			X = q.held.x + q.wheel * a * 0.9
			Y = q.held.y - a * 1.9
			Z = q.held.z - (if q.held.z > 0 then crush * 0.75 else 0)
		end
		q.part.CFrame = stand * CFrame.new(toFrame(X, Y, Z)) * turn * q.rel.Rotation
	end
	-- Its fire goes with it, lower as it sinks, and out as it's gone.
	local live = t < 6.4
	for name, e in fx do
		local a = e.Parent :: BasePart
		if a and a.Parent then
			a.CFrame = at * CFrame.new(0, math.max(0.3, (y + tall * 0.55) * (1 - Melt.smooth(1.6, 6, t) * 0.7)), -z)
			local on = live and t > (if name == "sparks" then 0 else 0.3)
			if e.Enabled ~= on then
				e.Enabled = on
			end
		end
	end
	if kit.glowing then
		kit.glowing.Brightness = 2 + 6 * math.exp(-t * 3) + 1.6 * Melt.smooth(1, 4, t) * (1 - Melt.smooth(6, 8, t))
	end
	return stand
end

function CarMelt.finish(kit: Kit)
	kit.gone = true
	for _, q in kit.pieces do
		if q.soft then
			q.soft.part:Destroy()
			pcall(q.soft.mesh.Destroy, q.soft.mesh)
			q.soft = nil
		end
	end
	kit.model:Destroy()
	local old = kit.anchors
	task.delay(4, function()
		for _, a in old do
			a:Destroy()
		end
	end)
	for _, a in old do
		for _, d in a:GetChildren() do
			if d:IsA("ParticleEmitter") then
				d.Enabled = false
			end
		end
	end
end

return CarMelt
