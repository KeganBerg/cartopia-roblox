--!strict
-- The Ember Forge out on the mountain (shared/Forge has the rules, shared/ForgeRooms its rooms): the
-- iron door in the lowest lava tube's mouth, and the leap at the end: out of the hillside, over the
-- Coast Road, into the sea off Mango Key's south shore.

local function shared(name: string): any
	local env = (getfenv(1) :: any)
	if env.game then
		return require(env.game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild(name)) :: any
	end
	return (require :: any)(`./{name}`)
end
local Island = shared("Island")
local Ember = shared("IslandEmber")
local Kit = shared("IslandKit")
local Rooms = shared("ForgeRooms")

local Places = {}
local box, hash = Kit.box, Kit.hash
local IRON, IRON_L, RUST, BRASS = "#3c4046", "#5a6068", "#7a3a22", "#c79a45"

local TUBE_Y = 0 -- the tube's floor over the door's sill
-- Where the road's bank is split under that tube: x, y, z on the sill, level with the road, and the way it
-- faces (out over the road).
do
	local t = Ember.tubes()[1]
	local fx, fz = math.sin(t.face), math.cos(t.face)
	local x, z = t.x + fx * 3.6, t.z + fz * 3.6
	local y = Island.ember(x, z, 40)[1].y
	Places.DOOR = { x = x, y = y, z = z, face = t.face }
	TUBE_Y = t.y - y
	-- (Outside it, their back to it: a character faces -z.)
	Places.DOOR_OUT = { x = x + fx * 8, y = y + 0.2, z = z + fz * 8, yaw = t.face + math.pi }
end

local ROCK = { "#3d3734", "#2f2a28", "#4a4440" }
-- The rock either side and over it, back into the bank (r: a seed; both the sealed one and the open).
local function bank(out: { any })
	for _, e in { -1, 1 } do
		box(out, "BankRock", "Block", e * 6.4, 4.4, -0.6, 4, 10.4, 6.4, ROCK[2], "Basalt", { lod = "near", solid = true, rz = e * 0.05 })
		for k = 0, 5 do
			local z, r = hash(k, 620 + e), hash(k, 630 + e)
			box(out, "SplitRock", "Block", e * (6 + z * 2.6), 0.6 + k * 1.9, 0.6 + r * 1.8 - k * 0.5, 2.8 + z * 1.6, 2.4 + r * 1.4, 2.8, ROCK[k % 3 + 1], "Basalt", { lod = "near", ry = z * 3, rz = (r - 0.5) * 0.9 })
		end
	end
	for k = 0, 6 do
		local z, r = hash(k, 640), hash(k, 641)
		box(out, "SplitRock", "Block", -6 + k * 2, 11 + z, -0.6 + r, 3.2 + z, 2.6 + r, 5, ROCK[k % 3 + 1], "Basalt", { lod = "near", ry = (z - 0.5) * 0.9, rz = (r - 0.5) * 0.5 })
	end
	-- The tube's own mouth over the door, choked with fallen rock (left open it was a black hole).
	for k = 0, 11 do
		local z, r = hash(k, 660), hash(k, 661)
		box(out, "ChokeRock", "Block", (k % 4 - 1.5) * 2.9 + (z - 0.5), TUBE_Y + 1.2 + (k // 4) * 2.7 + (r - 0.5), -2.1 - (k // 4) * 0.5 + r * 0.7, 3.4 + z * 0.9, 3.1 + r * 0.8, 3, ROCK[(k + k // 4) % 3 + 1], "Basalt", { lod = "near", ry = (z - 0.5) * 0.9, rz = (r - 0.5) * 0.7 })
	end
end
-- Before: warm rock with light in its cracks.
function Places.sealed(): { any }
	local out: { any } = {}
	bank(out)
	for k = 0, 8 do
		local z, r = hash(k, 650), hash(k, 651)
		box(out, "SealRock", "Block", (k % 3 - 1) * 3, 1.4 + (k // 3) * 3.3, 0.9 + z * 0.6, 2.5 + r * 0.7, 2.8 + z * 0.6, 2.6, ROCK[k % 3 + 1], "Basalt", { lod = "near", solid = true, ry = (z - 0.5) * 0.4, rz = (r - 0.5) * 0.24 })
	end
	box(out, "SealGlow", "Block", 0, 4.9, 0.9, 7.8, 9, 0.4, "#ff6a1f", "Neon", { lod = "near", light = { range = 14, brightness = 1.2, colour = "#ff7a2a" } })
	return out
end

-- The door as it stands once the rock's cracked open, round the mouth's sill, its front at +v.
function Places.door(): { any }
	local out: { any } = {}
	box(out, "ForgeGlow", "Block", 0, 4, 1.7, 6.2, 8, 0.3, "#ff7a24", "Neon", { lod = "near", light = { range = 26, brightness = 2, colour = "#ff8a3a" } })
	for _, e in { -1, 1 } do
		box(out, "ForgePost", "Block", e * 3.9, 4, 2.6, 1.3, 9, 1.8, IRON, "Metal", { lod = "near", solid = true })
		for k = 0, 4 do
			box(out, "ForgeRivet", "Ball", e * 3.9, 0.8 + k * 1.7, 3.55, 0.42, 0.42, 0.3, IRON_L, "Metal", { lod = "fine" })
		end
		-- Its two leaves, forced apart by the split rock and hanging crooked.
		local turn = e * 1.05
		local c, s = math.cos(turn), math.sin(turn)
		local function on(n: string, a: number, y: number, w: number, h: number, d: number, colour: string, m: string, f: number?)
			-- (a: out along the leaf from its hinge.)
			local p = box(out, n, "Block", e * 3.2 - e * a * math.abs(c) + s * (f or 0), y, 3.4 + a * math.abs(s) + math.abs(c) * (f or 0), w, h, d, colour, m, { lod = "near" })
			p.ry = turn
			p.rz = e * 0.035
		end
		on("ForgeLeaf", 1.6, 4, 3.1, 8, 0.5, RUST, "CorrodedMetal")
		for _, y in { 1.2, 4, 6.8 } do
			on("ForgeStrap", 1.6, y, 3.2, 0.6, 0.7, IRON, "Metal")
		end
		on("ForgeRing", 2.6, 4.9, 0.7, 0.7, 0.9, BRASS, "Metal")
	end
	box(out, "ForgeLintel", "Block", 0, 8.9, 2.6, 9.4, 1.5, 2, IRON, "Metal", { lod = "near" })
	box(out, "ForgePlate", "Block", 0, 8.9, 3.72, 7.2, 1.3, 0.25, "#4a1c10", "Metal", { lod = "near", ry = math.pi, text = "EMBER FORGE", tc = "#ffc46a", ts = "#1d0a05", tw = 3, font = "LuckiestGuy", pad = 0.08 })
	bank(out)
	return out
end

-- ---- The leap -------------------------------------------------------------------------------------------

do
	local x = Places.DOOR.x - 5
	local z = -11990
	Places.LAUNCH = { x = x, y = Island.sample(x, z).h + 5, z = z, yaw = math.pi } -- (a character faces -z: this is +z, out to sea)
	Places.LANDING = { x = x, y = 0, z = -11478, yaw = math.pi }
	Places.LEAP = { time = 4.2, high = 62 }
	-- Where they're set down after, on the sand looking out at the water.
	local bz = -11622
	Places.SHORE = { x = x, y = Island.sample(x, bz).h + 0.2, z = bz, yaw = math.pi }
end
-- Where they are `t` of the way over (0 to 1): feet, and how steeply they're climbing (radians).
function Places.leapAt(t: number): (number, number, number, number)
	local A, B, L = Places.LAUNCH, Places.LANDING, Places.LEAP
	local x, z = A.x + (B.x - A.x) * t, A.z + (B.z - A.z) * t
	local y = A.y + (B.y - A.y) * t + 4 * L.high * t * (1 - t)
	local flat = math.sqrt((B.x - A.x) ^ 2 + (B.z - A.z) ^ 2)
	return x, y, z, math.atan2(B.y - A.y + 4 * L.high * (1 - 2 * t), flat)
end
-- For the Warp map: on the road by the door, facing it.
function Places.warpSpot(): any
	local D = Places.DOOR
	local x, z = D.x + math.sin(D.face) * 13, D.z + math.cos(D.face) * 13
	return { x = x, y = D.y, z = z, lx = D.x, lz = D.z }
end
Places.Rooms = Rooms

return Places
