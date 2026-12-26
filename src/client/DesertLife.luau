--!strict
-- The Sundown Badlands' wildlife (shared/DesertFolk): vultures and hawks wheeling overhead,
-- roadrunners dashing beside the roads, jackrabbits hopping, lizards on their rocks, tumbleweeds
-- rolling before the wind. Built once, the first time you come near the desert (nothing before),
-- drawn only while you're there (the player's InDesert attribute, client/Desert) and only the
-- ones near the camera; phones get about half of the ones on the ground. Also the desert's soft
-- wind (client/PlaceSounds' "desert").

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Folk = require(Shared:WaitForChild("DesertFolk")) :: any
local Farmland = require(script.Parent.Farmland) :: any
local Detail = require(script.Parent.Detail) :: any

local DesertLife = {}

local player = Players.LocalPlayer
local HIDDEN = CFrame.new(0, -10000, 0)
-- How near the camera each kind is drawn.
local NEAR = { soar = 900, dash = 220, hop = 200, bask = 150, roll = 320 }

type Beast = {
	a: any,
	parts: { BasePart },
	rests: { CFrame },
	-- Per piece: how it moves (nil: with the body).
	moves: { { kind: string, side: number, pivot: CFrame }? },
	trans: { number }, -- each part's own see-through-ness (a tumbleweed fades)
	shown: boolean,
	fade: number,
}

local beasts: { Beast } = {}
local folder: Folder? = nil

local function build()
	local f = Instance.new("Folder")
	f.Name = "DesertLife"
	f.Parent = workspace
	folder = f
	local phone = Detail.low()
	for _, a in Folk.animals() do
		if phone and a.kind ~= "soar" and a.id % 2 == 0 then
			continue
		end
		local pieces = Folk.pieces(a.look, a.size)
		local parts, rests, moves, trans = {}, {}, {}, {}
		-- (The wings' shoulders: the inner wing pieces' inner edges.)
		local shoulder = 0.5
		for _, p in pieces do
			if p.n == "WingIn" then
				shoulder = math.abs(p.u) - p.w / 2
			end
		end
		for k, p in pieces do
			local part, cf = Farmland.make(p, CFrame.identity)
			part.Anchored = true
			part.CanCollide = false
			part.CanTouch = false
			part.CanQuery = false
			part.CastShadow = a.kind ~= "soar"
			part.Parent = f
			parts[k], rests[k], trans[k] = part, cf, part.Transparency
			local n = p.n :: string
			if string.match(n, "^Wing") then
				-- (A wing turns about its shoulder, at the body's side.)
				local side = p.side or 1
				moves[k] = { kind = "wing", side = side, pivot = CFrame.new(side * shoulder, p.y, 0) }
			elseif string.match(n, "^Leg") then
				-- (A foot or toes swing with the leg nearest them, about that leg's top.)
				local leg = p
				if string.match(n, "Foot$") or string.match(n, "Toes$") then
					local best = math.huge
					for _, q in pieces do
						local qn = q.n :: string
						if string.match(qn, "^Leg") and not string.match(qn, "Foot$") and not string.match(qn, "Toes$") then
							local d = math.abs(q.u - p.u) + math.abs(q.v - p.v)
							if d < best then
								best, leg = d, q
							end
						end
					end
				end
				moves[k] = { kind = "leg", side = leg.side or 1, pivot = CFrame.new(leg.u, leg.y + leg.h / 2, leg.v) }
			elseif string.match(n, "^Head") then
				moves[k] = { kind = "head", side = 1, pivot = CFrame.new(0, p.y - 0.3, p.v - 0.3) }
			elseif string.match(n, "^Rock") then
				moves[k] = { kind = "still", side = 1, pivot = CFrame.identity }
			end
		end
		table.insert(beasts, { a = a, parts = parts, rests = rests, moves = moves, trans = trans, shown = true, fade = 1 })
	end
end

local function hide(b: Beast, list: { BasePart }, cfs: { CFrame })
	if b.shown then
		b.shown = false
		for _, part in b.parts do
			table.insert(list, part)
			table.insert(cfs, HIDDEN)
		end
	end
end

local function draw(b: Beast, t: number, eye: Vector3, list: { BasePart }, cfs: { CFrame })
	local a = b.a
	local reach = NEAR[a.kind] or 200
	if (Vector3.new(a.x, a.y, a.z) - eye).Magnitude > reach + a.r + (a.len or 0) then
		hide(b, list, cfs)
		return
	end
	local x, y, z, fx, fz, pitch, beat, roll, show = Folk.pose(a, t)
	if show <= 0 or (Vector3.new(x, y, z) - eye).Magnitude > reach then
		hide(b, list, cfs)
		return
	end
	b.shown = true
	if math.abs(show - b.fade) > 0.04 or (show == 1 and b.fade ~= 1) then
		b.fade = show
		for k, part in b.parts do
			part.Transparency = 1 - (1 - b.trans[k]) * show
		end
	end
	local yaw = math.atan2(fx, fz)
	local cf = CFrame.new(x, y, z) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(-pitch, 0, -roll)
	local still = CFrame.new(a.x, a.y, a.z) * CFrame.Angles(0, a.face, 0)
	local swing = math.sin(beat * 2 * math.pi)
	for k, part in b.parts do
		local rest = b.rests[k]
		local m = b.moves[k]
		local at = cf
		if m then
			if m.kind == "still" then
				at = still
			elseif m.kind == "wing" then
				rest = m.pivot * CFrame.Angles(0, 0, m.side * swing * 0.55) * m.pivot:Inverse() * rest
			elseif m.kind == "leg" then
				rest = m.pivot * CFrame.Angles(m.side * swing * 0.6, 0, 0) * m.pivot:Inverse() * rest
			elseif m.kind == "head" then
				-- (Bobbing as it stands; a lizard's push-ups lift its front instead.)
				local nod = if a.kind == "bask" then 0 elseif a.kind == "dash" then swing * 0.12 else math.sin(t * 2 + a.id) * 0.08
				rest = m.pivot * CFrame.Angles(nod, 0, 0) * m.pivot:Inverse() * rest
			end
		end
		if a.kind == "bask" and not (m and m.kind == "still") then
			-- Push-ups: the lizard's front rises off the rock.
			rest = CFrame.new(0, 0.12 * beat, 0) * CFrame.Angles(-0.25 * beat, 0, 0) * rest
		end
		table.insert(list, part)
		table.insert(cfs, at * rest)
	end
end

-- One frame (for client/DesertLife.start and the emulator); `eye` the camera's position.
function DesertLife.attach(): (rawDt: number, eye: Vector3?) -> ()
	local away = true
	local t = 0
	return function(rawDt: number, eyeAt: Vector3?)
		t += rawDt
		local on = player:GetAttribute("InDesert") == true
		local list, cfs = {}, {}
		if not on then
			if not away then
				away = true
				for _, b in beasts do
					hide(b, list, cfs)
				end
			end
		else
			if not folder then
				build()
			end
			away = false
			local cam = workspace.CurrentCamera
			local eye = eyeAt or (cam and cam.CFrame.Position) or Vector3.zero
			for _, b in beasts do
				draw(b, t, eye, list, cfs)
			end
		end
		if #list > 0 then
			workspace:BulkMoveTo(list, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end
end

function DesertLife._beasts(): { Beast }
	return beasts
end

function DesertLife.start()
	local step = DesertLife.attach()
	-- The desert's soft wind while you're in it (client/PlaceSounds' "desert").
	pcall(function()
		local PlaceSounds = require(script.Parent:WaitForChild("PlaceSounds")) :: any
		PlaceSounds.place("desert", function(_p: Vector3): number
			-- (Not down in the mine or Sandglass City, under it.)
			return if player:GetAttribute("InDesert") == true and not player:GetAttribute("ExploringSandglass") then 1 else 0
		end)
	end)
	RunService.Heartbeat:Connect(function(dt: number)
		step(dt)
	end)
end

return DesertLife
