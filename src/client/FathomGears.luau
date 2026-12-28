--!strict
-- Fathom's four brass gears on this player's client: the one turning on its stand at the end of each
-- challenge until they've had it, picking it up, and the ones they have in their seats on Odessa's
-- board and on the Sea Gate (shared/Fathom.GEARS says which, server/Fathom keeps them).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Fathom = require(Shared:WaitForChild("Fathom")) :: any
local Places = require(Shared:WaitForChild("FathomPlaces")) :: any
local FathomClient = require(script.Parent:WaitForChild("Fathom")) :: any
local SandKit = require(script.Parent:WaitForChild("SandKit")) :: any

local FathomGears = {}
local player = Players.LocalPlayer
local REACH = 15 -- (from the middle of a long car, its nose against the stand)
local SIZE = 1.25 -- how big one is on its stand

local function state(): any
	return Fathom.decode(player:GetAttribute("FathomState"))
end

-- The gear at the end of challenge `id`, over `at`; `home`: where they're lifted to with it.
export type Stand = { id: string, at: Vector3, parts: { any }, spot: BasePart, glow: PointLight, sparkle: any, asked: number, home: any, had: boolean? }
function FathomGears.stand(parent: Instance, id: string, at: Vector3, home: any): Stand
	local spot = SandKit.anchor(parent, "GearSpot", at.X, at.Y, at.Z)
	return {
		id = id,
		at = at,
		parts = SandKit.parts(Places.gear(SIZE), CFrame.new(at), parent),
		spot = spot,
		glow = SandKit.glow(spot, "#ffd48a", 30, 2),
		sparkle = SandKit.sparkle(spot, "#ffe9b0", 8),
		asked = 0,
		home = home,
		had = nil,
	}
end
function FathomGears.step(s: Stand, t: number)
	local had = state().gears[s.id] == true
	if had ~= s.had then
		s.had = had
		for _, b in s.parts do
			b.part.Transparency = if had then 1 else b.t
		end
		s.glow.Enabled = not had
		s.sparkle.Enabled = not had
	end
	if had then
		return
	end
	SandKit.shift(s.parts, CFrame.new(s.at + Vector3.new(0, math.sin(t * 1.6) * 0.3, 0)) * CFrame.Angles(0, t * 1.1 % (2 * math.pi), 0))
	local c = player.Character
	local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root and not FathomClient.busy() and os.clock() - s.asked > 1.5 and (root.Position - s.at).Magnitude < REACH then
		s.asked = os.clock()
		FathomClient.take(s.id, s.home)
	end
end

-- Their gears in the board's seats by Odessa's bench, and on the Sea Gate's door.
export type Boards = { [string]: { { any } } }
function FathomGears.boards(parent: Instance): Boards
	local out: Boards = {}
	local D, S, G = Fathom.DOME, Places.SLOTS, Fathom.GATE
	local function town(a: number, y: number, b: number): CFrame
		local x, z = Fathom.toWorld(a, b)
		return CFrame.new(x, Fathom.Y + y, z)
	end
	for i, id in Fathom.GEARS do
		local an, a2 = (i - 1) * math.pi / 2, (i - 1) * math.pi / 2 + math.pi / 4
		out[id] = {
			SandKit.parts(Places.gear(0.88), town(D.a + S.u + math.sin(an) * 4.7, S.y + math.cos(an) * 4.7, D.b + S.v - 0.45), parent),
			SandKit.parts(Places.gear(1.3), town(G.a, Places.GATE_Y, G.b) * CFrame.Angles(0, math.pi / 2, 0) * CFrame.new(math.sin(a2) * Places.GATE_SEATS, math.cos(a2) * Places.GATE_SEATS, -2.9), parent),
		}
	end
	FathomGears.fill(out)
	return out
end
function FathomGears.fill(boards: Boards)
	local s = state()
	local gears = s.gears
	for id, sets in boards do
		for i, list in sets do
			for _, b in list do
				-- (The gate's own go with it when it rolls aside.)
				b.part.Transparency = if gears[id] and not (i == 2 and s.open) then b.t else 1
			end
		end
	end
end

return FathomGears
