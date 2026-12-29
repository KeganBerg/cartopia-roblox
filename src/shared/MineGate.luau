--!strict
-- The Old Granite Quarry's mine as a player finds it once Canary Deep is open (shared/Mine): the ore
-- cart that's stood up, loaded with cut stone and pushed through the boards, and the air shaft high
-- on the second bench that the ride out bursts from. In the camp's frame, as shared/FarmProps'
-- quarry (u along the cliff, v into it); client/Mine draws it, each player's own way.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local Kit = shared("MineKit")
local Mine = shared("Mine")

local Gate = {}
type Out = { { [string]: any } }
local box, post, rod, hash = Kit.box, Kit.post, Kit.rod, Kit.hash
local HALF_PI = math.pi / 2

Gate.YAW = -HALF_PI -- the camp's frame, as CFrame.Angles(0, YAW, 0) at Mine.CAMP
Gate.RAIL = 0.73 -- the rails' top there, as the cart's own y 0
Gate.TIPPED = { u = 5.6, y = 2.3, v = 24, yaw = 0.5, roll = 1.25 } -- how the cart lies to begin with
Gate.FROM = Mine.CART.from
Gate.FACE = 57 -- the mouth's front
Gate.PILE = { u = -14.8, v = 28 } -- the cut stone's stacks (shared/FarmProps), where you pick one up
Gate.STONE = 3 -- how wide one is, in the stacks and in the cart

-- The boards nailed over the mouth, one by one, and the sign on them. About their own middles.
Gate.BOARDS = {
	{ u = 0, y = 2.2, v = 55.7, turn = 0.05 },
	{ u = 0.3, y = 4.5, v = 55.5, turn = -0.09 },
	{ u = -0.2, y = 6.9, v = 55.7, turn = 0.07 },
	{ u = 0, y = 9.4, v = 55.5, turn = -0.05 },
	{ u = 0.4, y = 11.6, v = 55.7, turn = 0.1 },
	{ u = 0, y = 7, v = 55, turn = 0.62 },
}
function Gate.board(i: number): Out
	local out: Out = {}
	local long = if i == 6 then 15.6 else 12.6 - (i % 2) * 0.7
	box(out, "MineBoard", "Block", 0, 0, 0, long, 1.55, 0.4, if i % 2 == 0 then "#a1764a" else "#8d6748", "WoodPlanks", { lod = "both", solid = true })
	for _, a in { -1, 1 } do
		box(out, "BoardNail", "Ball", a * (long / 2 - 0.7), 0.3, -0.22, 0.32, 0.32, 0.32, Kit.IRON, "Metal", { lod = "near" })
		box(out, "BoardNail", "Ball", a * (long / 2 - 1), -0.35, -0.22, 0.32, 0.32, 0.32, Kit.IRON, "Metal", { lod = "near" })
	end
	return out
end
-- A cut stone, as it's carried and as it sits in the cart.
function Gate.stone(i: number): Out
	local out: Out = {}
	box(out, "CutStone", "Block", 0, 0, 0, Gate.STONE - 0.9, 1.5, 1.9, if i % 2 == 0 then "#9e9890" else "#8a8580", "Slate", { lod = "both" })
	return out
end
function Gate.stoneAt(i: number): (number, number, number)
	return if i % 2 == 0 then 0.95 else -0.95, 2.75 + math.floor((i - 1) / 2) * 1.5, if i <= 2 then -1.1 else 1.2
end

-- Gem Rush's board (shared/GemRush), for whoever's been out: off the rails' right, turned to the track in.
-- Its own frame: +v is its front. The week's gallery and its riders are written over SHEET (client/GemRush).
Gate.RUSH = { u = 17.5, v = 17, yaw = -2.5 }
Gate.SHEET = { w = 12.6, h = 6.9, y = 5.55, v = 0.36 }
Gate.RUSH_SEAT = { u = -11.4, v = 2.6 } -- the cart by it, where a friend waits
function Gate.rush(): Out
	local out: Out = {}
	local S = Gate.SHEET
	for _, a in { -1, 1 } do
		box(out, "RushFoot", "Block", a * 7.3, 0.5, 0, 2.2, 1.3, 2, "#7a7672", "Slate", { lod = "both", solid = true, ry = a * 0.12 })
		box(out, "RushPost", "Block", a * 7.3, 7.45, 0, 1.1, 14.1, 1.1, Kit.WOOD, "Wood", { lod = "both", solid = true })
		box(out, "RushBand", "Block", a * 7.3, 2.2, 0, 1.3, 0.5, 1.3, Kit.IRON, "Metal", { lod = "near" })
		box(out, "RushBand", "Block", a * 7.3, 9.4, 0, 1.3, 0.5, 1.3, Kit.IRON, "Metal", { lod = "near" })
		box(out, "RushBrace", "Block", a * 6.2, 12.3, 0, 0.6, 3, 0.6, Kit.WOOD2, "Wood", { lod = "near", rz = -a * 0.8 })
		-- A lantern on an arm out from each post.
		box(out, "RushArm", "Block", a * 8.7, 10.6, 0.1, 2.4, 0.4, 0.4, Kit.WOOD2, "Wood", { lod = "near" })
		Kit.lantern(out, a * 9.5, 10.45, 0.1, true, { range = 20, brightness = 1.1, colour = Kit.FLAME }, 0.8)
		-- Crystals at its feet.
		Kit.crystals(out, a * 8.6, 0.2, 1.1, { a * 0.3, 1, 0.25 }, 3.4, if a > 0 then Kit.HUES.pink else Kit.HUES.violet, 60 + a, 5, nil, "#64615f")
	end
	-- The boards behind the writing, battened at the back.
	for k = 0, 4 do
		box(out, "RushPlank", "Block", 0, S.y - S.h / 2 + 0.72 + k * 1.44, 0, 13.5, 1.38, 0.5, if k % 2 == 0 then "#3b2a20" else "#352519", "WoodPlanks", { lod = "both", solid = true })
	end
	box(out, "RushBack", "Block", 0, S.y, -0.1, 13.4, 7, 0.34, "#2c1f17", "Wood", { lod = "both" })
	for _, a in { -1, 0, 1 } do
		box(out, "RushBatten", "Block", a * 4.8, S.y, -0.4, 0.8, 7.2, 0.35, Kit.WOOD2, "Wood", { lod = "near" })
	end
	box(out, "RushSill", "Block", 0, S.y - S.h / 2 - 0.35, 0.05, 13.5, 0.6, 1, Kit.WOOD3, "Wood", { lod = "near" })
	-- The name, and a little roof over it all.
	Kit.board(out, "GEM RUSH", 0, 10.85, 0.35, 10.6, 2.3, 0, "#4a2350", "#ffd35c")
	for _, a in { -1, 1 } do
		box(out, "RushRoof", "Block", 0, 14.1, a * 1.15, 18 + a * 0.1, 0.45, 2.9, if a > 0 then "#8a4b32" else "#7a412b", "WoodPlanks", { lod = "both", rx = a * 0.42 })
	end
	box(out, "RushRidge", "Block", 0, 14.75, 0, 18.4, 0.5, 0.6, Kit.WOOD2, "Wood", { lod = "near" })
	-- A cart of loose gems on a bit of old rail beside it: the back seat.
	local C = Gate.RUSH_SEAT
	local cart: Out = {}
	for _, p in Kit.cart("#7d4aa8") do
		p.y += 0.62
		table.insert(cart, p)
	end
	for _, a in { -1, 1 } do
		box(cart, "RushRail", "Block", a * 2, 0.42, 0, 0.35, 0.4, 13, "#78909c", "Metal", { lod = "near" })
	end
	for k = -2, 2 do
		box(cart, "RushSleeper", "Block", 0, 0.12, k * 2.8, 6, 0.4, 1.1, Kit.WOOD2, "Wood", { lod = "near", ry = hash(k + 5, 3) * 0.1 })
	end
	local heap = { Kit.HUES.pink, Kit.HUES.amber, Kit.HUES.green, Kit.HUES.blue, Kit.HUES.violet }
	for k = 0, 4 do
		Kit.crystals(cart, (hash(k, 21) - 0.5) * 2.6, 4.1, -2.6 + k * 0.42, { hash(k, 22) - 0.5, 1, hash(k, 23) - 0.5 }, 1.9 + hash(k, 24) * 0.7, heap[k + 1], 80 + k, 2, nil, nil)
	end
	Kit.place(out, cart, C.u, 0, C.v, 0.35)
	return out
end

-- What stands there whatever's been done: the name over the mouth, Birdie's chalk mark, buffers at the
-- end of the rails, and the air shaft.
-- door: the way in's clear; opened: the air shaft too.
function Gate.pieces(door: boolean, opened: boolean): Out
	local out: Out = {}
	-- The mine's own name, burnt into the lintel's board.
	Kit.board(out, "CANARY DEEP", 0, 17.3, 56, 11.4, 2.5, math.pi, Kit.WOOD2, "#ffe7b0")
	for _, a in { -1, 1 } do
		box(out, "SignStrap", "Block", a * 4.8, 16, 56.1, 0.4, 3.4, 0.3, Kit.IRON, "Metal", { lod = "near" })
	end
	-- (Out in front of the rock: Roblox draws it 2 studs out of where it is.)
	Kit.board(out, "DANGER\nKEEP OUT", 9.6, 5.2, 52.6, 5, 3.4, math.pi, "#d9a92e", "#2a1d12")
	post(out, "DangerPost", 9.6, 0, 52.9, 6.8, 0.6, Kit.WOOD2, "Wood", { lod = "near" })
	-- (A little bird in chalk, on an old plank by the boards.)
	post(out, "ChalkPost", -9.6, 0, 52.9, 7, 0.6, Kit.WOOD2, "Wood", { lod = "near" })
	box(out, "ChalkPlank", "Block", -9.6, 5.4, 52.45, 5.6, 3.4, 0.3, Kit.WOOD, "WoodPlanks", { lod = "near", rz = 0.04 })
	Kit.chalk(out, -9.8, 5.2, 52.25, math.pi, 1.5)
	for _, a in { -1, 1 } do
		post(out, "RailStop", a * 2, 0, Gate.FROM - 7.4, 3, 0.9, Kit.WOOD2, "Wood", { lod = "near", solid = true })
	end
	box(out, "RailStopBar", "Block", 0, 2.4, Gate.FROM - 7.2, 6.2, 1.1, 0.9, Kit.WOOD, "Wood", { lod = "near", solid = true })
	if door then
		-- Lit, with the way in clear.
		for _, a in { -1, 1 } do
			Kit.lantern(out, a * 4.6, 11.4, 58.5, true, if a > 0 then { range = 26, brightness = 1.6, colour = Kit.FLAME } else nil, 1.1)
		end
		for k = 0, 4 do
			box(out, "SplitBoard", "Block", -9 + k * 4.4 + (if k > 1 then 2.4 else 0), 0.35, (if k % 4 == 0 then 44.5 else 51) + hash(k, 3) * 3, 4.6 + hash(k, 1) * 2, 0.4, 1.4, if k % 2 == 0 then "#a1764a" else "#8d6748", "WoodPlanks", { lod = "near", ry = hash(k, 2) * 3, rz = 0.05 })
		end
	end
	-- The air shaft: a timbered hole in the second bench's face, two rails run out of it to the edge.
	local S = Mine.SHAFT
	local y, v = S.y - 0.4, 73.6
	box(out, "ShaftDark", "Block", S.u, y + 6.9, v + 0.75, 12.6, 13.7, 0.9, "#050505", "SmoothPlastic", { lod = "both" })
	for _, a in { -1, 1 } do
		box(out, "ShaftPost", "Block", S.u + a * 6, y + 7, v, 1.7, 14, 1.9, Kit.WOOD, "Wood", { lod = "both", solid = true })
		box(out, "ShaftBrace", "Block", S.u + a * 4.2, y + 12, v - 0.1, 1, 5, 1, Kit.WOOD2, "Wood", { lod = "near", rz = -a * 0.78 })
		box(out, "ShaftBand", "Block", S.u + a * 6, y + 12.6, v, 1.95, 0.6, 2.15, Kit.IRON, "Metal", { lod = "near" })
		-- (Rock either side, so it's cut into the face and not set against it.)
		for k = 0, 2 do
			box(out, "ShaftRock", "Block", S.u + a * (9.4 + hash(k, 5) * 1.4), y + 2 + k * 5.2, v + 2.6, 6, 6.2, 6, if (k + a) % 2 == 0 then "#7a7672" else "#64615f", "Slate", { lod = "both", solid = true, ry = (hash(k, 7 + a) - 0.5) * 0.3 })
		end
		rod(out, "ShaftRail", { S.u + a * 2, y + 0.5, v + 0.6 }, { S.u + a * 2, y + 0.5, 67.6 }, 0.42, Kit.RUST, "Metal", { lod = "near" })
	end
	box(out, "ShaftRock", "Block", S.u, y + 18.2, v + 2.8, 20, 6, 6, "#6e6b68", "Slate", { lod = "both", solid = true, rz = 0.03 })
	box(out, "ShaftCap", "Block", S.u, y + 14.6, v, 15.4, 1.8, 2.1, Kit.shade(Kit.WOOD, 1.06), "Wood", { lod = "both", solid = true })
	for k = 0, 2 do
		box(out, "Sleeper", "Block", S.u, y + 0.2, 67.8 + k * 2.2, 6.6, 0.4, 1.2, Kit.WOOD2, "Wood", { lod = "near", ry = (hash(k, 11) - 0.5) * 0.12 })
	end
	Kit.board(out, "AIR SHAFT", S.u, y + 14.7, v - 1.2, 9, 1.5, math.pi, Kit.WOOD2, "#ffe7b0")
	-- (Boarded, till someone drives out through it.)
	if not opened then
		for k = 0, 3 do
			box(out, "ShaftBoard", "Block", S.u + (k % 2 - 0.5) * 0.6, y + 2.2 + k * 3, v - 1, 12.4, 1.6, 0.4, if k % 2 == 0 then "#8d6748" else "#a1764a", "WoodPlanks", { lod = "both", rz = (hash(k, 13) - 0.5) * 0.16 })
		end
	else
		Kit.place(out, Gate.rush(), Gate.RUSH.u, 0, Gate.RUSH.v, Gate.RUSH.yaw)
	end
	return out
end

return Gate
