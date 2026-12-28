--!strict
-- What people wore in the Velora of 1955 (shared/Past): grey flannel suits and fedoras, full skirts,
-- bobby socks and letter sweaters, leather jackets, a sailor on leave, the filling station's man in
-- his whites. The figures are the townspeople's own (client/TownLife), dressed in the colours of
-- the time, with hats, ties, cuffs and handbags of their own added on.
--
--   PastWear.figure(who, seed, parent, size)   someone dressed as `who` (shared/PastLife's kinds)
--   PastWear.guest(seed)                       a kind for someone sat in a shop (client/InsidePeople)
--   PastWear.staff(shop)                       ... or serving in one, by the sort of shop
--
-- Call it once AvatarMeshes.ready(): a figure that has had pieces added isn't rebuilt when they come.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Faces = require(Shared:WaitForChild("AvatarFaces")) :: any
local Pictures = require(Shared:WaitForChild("Pictures")) :: any
local TownLife = require(script.Parent:WaitForChild("TownLife")) :: any

local PastWear = {}

local TORSO, HEAD, SHIN_L, SHIN_R, ARM_L, ARM_R = 2, 3, 6, 7, 8, 9
local UP = CFrame.Angles(0, 0, math.pi / 2) -- a cylinder stood on end
local LIMB, CHEST_W = TownLife.LIMB :: number, TownLife.CHEST_W :: number
local SHIN = TownLife.SHIN :: number
local TIGHTS = Color3.fromHex("#23262b") -- (TownLife's winter ones: nobody here wears them)

local SKIN = { "#f3cfae", "#e6b58c", "#c98d62", "#8d5a3b", "#f7dcc4", "#6f432a", "#d9a47a" }
local HAIR = { "#2a1d16", "#4a2f1f", "#7a4a26", "#b9803f", "#15110f", "#6e3c20", "#d8b56a" }
local GREY = { "#8d8a86", "#c9c6c0" }

-- Each kind: the look TownLife's figures take, its colours to pick from, and what's added to it.
type Kind = {
	body: string,
	woman: boolean?,
	top: string,
	skirt: string?,
	shorts: boolean?,
	hair: { string },
	shirt: { string },
	pants: { string },
	coat: { string }?,
	trim: string?,
	shoes: { string },
	old: boolean?,
	suit: boolean?, -- the trousers match the coat
	wears: { string }, -- (see `on` below)
}

local KINDS: { [string]: Kind } = {
	suit = { body = "blocky", top = "jacket", hair = { "short", "short", "buzz" }, shirt = { "#f4efe4", "#e8edf2", "#f1e6d0" }, pants = { "#3b3f46" }, coat = { "#5a5f66", "#6b5847", "#39455a", "#7c7567", "#4a4038" }, shoes = { "#2a1c14", "#17130f" }, suit = true, wears = { "fedora", "tie" } },
	dress = { body = "human", woman = true, top = "tee", skirt = "dress", hair = { "curly", "bun", "long", "short" }, shirt = { "#c0405a", "#2f7f86", "#e3b23c", "#6a86b8", "#d9778f", "#5b8a5a" }, pants = { "#c0405a" }, shoes = { "#c0392b", "#f4efe4", "#2a1c14" }, wears = { "pearls", "belt", "bag" } },
	teen = { body = "blocky", top = "stripe", hair = { "short", "curly" }, shirt = { "#d8483c", "#3c7fb8", "#e0a92e" }, pants = { "#34506e" }, trim = "#f7f1e3", shoes = { "#f4efe4" }, wears = { "cuffs" } },
	coat = { body = "blocky", top = "jacket", hair = { "short" }, shirt = { "#f1e6d0" }, pants = { "#4b4640", "#3b3f46" }, coat = { "#b89b6d", "#9b8159", "#8a7f6c" }, shoes = { "#2a1c14" }, wears = { "fedora", "tie", "sash" } },
	work = { body = "blocky", top = "polo", hair = { "short", "buzz" }, shirt = { "#b8483a", "#7d97ad", "#d8cdb4" }, pants = { "#3f5876" }, shoes = { "#5a3b22" }, wears = { "flatcap", "bib", "cuffs" } },
	bobby = { body = "blocky", woman = true, top = "polo", skirt = "skirt", hair = { "ponytail" }, shirt = { "#f7f1e3", "#f3c6cf", "#bfe0dc" }, pants = { "#d9577a", "#2f8f8a", "#3f5fa0", "#e0a92e" }, shoes = { "#f4efe4", "#2a1c14" }, wears = { "socks", "bow", "belt" } },
	greaser = { body = "blocky", top = "jacket", hair = { "spiky", "short" }, shirt = { "#f7f7f2" }, pants = { "#2d4560" }, coat = { "#1e1c1d", "#2a211e" }, shoes = { "#17130f" }, wears = { "cuffs" } },
	matron = { body = "blocky", woman = true, top = "jacket", skirt = "skirt", hair = { "bun", "curly" }, shirt = { "#f4efe4" }, pants = { "#6d4a63", "#4d6472", "#7a5a3e" }, coat = { "#6d4a63", "#4d6472", "#7a5a3e" }, shoes = { "#2a1c14" }, old = true, suit = true, wears = { "pillbox", "bag", "brooch" } },
	sailor = { body = "blocky", top = "tee", hair = { "buzz" }, shirt = { "#f7f7f2" }, pants = { "#f7f7f2" }, shoes = { "#17130f" }, wears = { "dixie", "scarf" } },
	boy = { body = "blocky", top = "stripe", shorts = true, hair = { "cap", "short", "buzz" }, shirt = { "#3c7fb8", "#d8483c" }, pants = { "#6b5847" }, trim = "#f7f1e3", shoes = { "#f4efe4" }, wears = { "socks" } },
	girl = { body = "blocky", woman = true, top = "tee", skirt = "dress", hair = { "braids", "ponytail" }, shirt = { "#e0a92e", "#d9778f", "#5f93c0" }, pants = { "#e0a92e" }, shoes = { "#2a1c14" }, wears = { "socks", "belt" } },
	paperboy = { body = "blocky", top = "polo", shorts = true, hair = { "short" }, shirt = { "#e8dcc0" }, pants = { "#6b5847" }, shoes = { "#5a3b22" }, wears = { "flatcap", "vest", "satchel", "socks" } },
	pump = { body = "blocky", top = "polo", hair = { "buzz" }, shirt = { "#f7f7f2" }, pants = { "#f7f7f2" }, shoes = { "#17130f" }, wears = { "peaked", "bowtie", "patch" } },
	officer = { body = "blocky", top = "polo", hair = { "buzz" }, shirt = { "#26364f" }, pants = { "#26364f" }, shoes = { "#17130f" }, wears = { "peaked", "tie", "badge", "sash" } },
	-- Today's Velora police (client/PoliceOfficers).
	cop = { body = "blocky", top = "polo", hair = { "buzz" }, shirt = { "#23407a" }, pants = { "#1b2a4a" }, shoes = { "#17130f" }, wears = { "peaked", "tie", "badge", "sash" } },
	-- Steele's night guards.
	guard = { body = "blocky", top = "jacket", hair = { "buzz" }, shirt = { "#d8dde2" }, pants = { "#2b2f38" }, coat = { "#2b2f38" }, shoes = { "#17130f" }, suit = true, wears = { "peaked", "tie" } },
	-- (Blackgull's last guard, Officer Hargreave: client/PrisonBlock.)
	hargreave = { body = "blocky", woman = true, top = "jacket", hair = { "bun" }, shirt = { "#d8dde2" }, pants = { "#26313d" }, coat = { "#26313d" }, shoes = { "#17130f" }, suit = true, wears = { "peaked", "tie", "badge", "belt" } },
	-- Behind a counter: the diner's waitress, the soda jerk and the grocer.
	-- Dottie Quill: overalls, sleeves rolled, a red kerchief over her curls.
	dottie = { body = "blocky", woman = true, top = "polo", hair = { "curly" }, shirt = { "#e9dcbf" }, pants = { "#3f5876" }, shoes = { "#5a3b22" }, wears = { "kerchief", "bib", "cuffs" } },
	-- The Telephone Exchange's operators.
	operator = { body = "blocky", woman = true, top = "polo", skirt = "skirt", hair = { "bun", "curly", "ponytail" }, shirt = { "#f4efe4", "#bfe0dc", "#f3c6cf" }, pants = { "#2f4f3f", "#4d6472" }, shoes = { "#2a1c14" }, wears = { "headset", "belt" } },
	waitress = { body = "blocky", woman = true, top = "polo", skirt = "dress", hair = { "bun", "ponytail" }, shirt = { "#e58ba0" }, pants = { "#e58ba0" }, shoes = { "#f4efe4" }, wears = { "apron", "tiara", "socks" } },
	clerk = { body = "blocky", top = "polo", hair = { "short", "buzz" }, shirt = { "#f7f1e3" }, pants = { "#4b4640" }, shoes = { "#2a1c14" }, wears = { "apron", "bowtie" } },
}

local function part(parent: Instance, size: Vector3, colour: string, shape: Enum.PartType?, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = "Wear"
	p.Anchored = true
	p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
	p.CastShadow = false
	p.Size = size
	p.Color = Color3.fromHex(colour)
	p.Material = material or Enum.Material.Fabric
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

local function egg(parent: Instance, size: Vector3, colour: string, material: Enum.Material?): Part
	local p = part(parent, size, colour, nil, material)
	local m = Instance.new("SpecialMesh")
	m.MeshType = Enum.MeshType.Sphere
	m.Parent = p
	return p
end

local CYL = Enum.PartType.Cylinder
local SATIN, METAL, LEATHER = Enum.Material.SmoothPlastic, Enum.Material.Metal, Enum.Material.Leather

-- The pieces themselves, by name: `add(part, bone, x, y, z, turn, near)` hangs one on a bone, in
-- figure units (TownLife's); near: only drawn close to the camera.
type Add = (p: BasePart, bone: number, x: number, y: number, z: number, turn: CFrame?, near: boolean?) -> ()
local WEAR: { [string]: (add: Add, m: Instance, K: number, F: number, colour: { [string]: string }, h: number) -> () } = {}

function WEAR.fedora(add, m, K, _F, c)
	local felt = c.hat
	-- The brim (dipped at the front), a straight crown, and a top with a long crease down it.
	add(egg(m, Vector3.new(0.252, 0.018, 0.286) * K, felt), HEAD, 0, 0.056, 0.004, CFrame.Angles(0.06, 0, 0))
	add(part(m, Vector3.new(0.084, 0.172, 0.172) * K, felt, CYL), HEAD, 0, 0.096, -0.004, UP * CFrame.Angles(0, -0.06, 0))
	add(egg(m, Vector3.new(0.17, 0.036, 0.172) * K, felt), HEAD, 0, 0.137, -0.006, CFrame.Angles(0.06, 0, 0))
	add(egg(m, Vector3.new(0.05, 0.03, 0.142) * K, c.crease), HEAD, 0, 0.142, -0.002, CFrame.Angles(0.06, 0, 0), true)
	add(part(m, Vector3.new(0.022, 0.181, 0.181) * K, c.band, CYL, SATIN), HEAD, 0, 0.07, -0.004, UP)
	add(part(m, Vector3.new(0.01, 0.026, 0.036) * K, c.band, nil, SATIN), HEAD, 0.091, 0.07, -0.004, nil, true)
end

function WEAR.flatcap(add, m, K, _F, c)
	add(egg(m, Vector3.new(0.2, 0.078, 0.214) * K, c.hat), HEAD, 0, 0.066, 0.002, CFrame.Angles(0.08, 0, 0))
	add(egg(m, Vector3.new(0.14, 0.018, 0.08) * K, c.hat), HEAD, 0, 0.052, 0.09, CFrame.Angles(0.18, 0, 0))
	add(egg(m, Vector3.new(0.018, 0.012, 0.018) * K, c.hat), HEAD, 0, 0.105, 0, nil, true)
end

function WEAR.peaked(add, m, K, _F, c)
	add(part(m, Vector3.new(0.04, 0.166, 0.176) * K, c.hat, CYL), HEAD, 0, 0.076, -0.004, UP)
	add(egg(m, Vector3.new(0.222, 0.044, 0.226) * K, c.hat), HEAD, 0, 0.108, -0.002, CFrame.Angles(-0.1, 0, 0))
	add(egg(m, Vector3.new(0.146, 0.014, 0.082) * K, "#17130f", SATIN), HEAD, 0, 0.056, 0.088, CFrame.Angles(0.26, 0, 0))
	add(egg(m, Vector3.new(0.03, 0.032, 0.012) * K, "#e3b23c", METAL), HEAD, 0, 0.09, 0.088, nil, true)
end

function WEAR.dixie(add, m, K)
	add(part(m, Vector3.new(0.05, 0.15, 0.15) * K, "#fbfbf6", CYL), HEAD, 0.006, 0.098, -0.006, UP * CFrame.Angles(0, 0.1, 0))
	add(egg(m, Vector3.new(0.146, 0.034, 0.146) * K, "#fbfbf6"), HEAD, 0.006, 0.122, -0.006)
	add(part(m, Vector3.new(0.03, 0.178, 0.178) * K, "#f1f1ea", CYL), HEAD, 0.004, 0.082, -0.006, UP * CFrame.Angles(0, 0.1, 0))
end

function WEAR.pillbox(add, m, K, _F, c)
	add(part(m, Vector3.new(0.036, 0.124, 0.124) * K, c.hat, CYL), HEAD, 0, 0.1, -0.016, UP * CFrame.Angles(0, -0.12, 0))
	add(egg(m, Vector3.new(0.122, 0.014, 0.122) * K, c.hat), HEAD, 0, 0.119, -0.018, CFrame.Angles(-0.12, 0, 0))
	add(egg(m, Vector3.new(0.03, 0.03, 0.016) * K, "#f4efe4", SATIN), HEAD, 0.048, 0.104, 0.028, nil, true)
end

-- The waitress's little white cap: a fold of starched cloth across the hair.
function WEAR.tiara(add, m, K)
	add(egg(m, Vector3.new(0.12, 0.05, 0.018) * K, "#fbfbf6"), HEAD, 0, 0.092, 0.05, CFrame.Angles(-0.25, 0, 0))
end

function WEAR.bow(add, m, K, _F, c)
	for _, s in { -1, 1 } do
		add(egg(m, Vector3.new(0.05, 0.03, 0.016) * K, c.accent, SATIN), HEAD, s * 0.026, 0.066, -0.092, CFrame.Angles(0, 0, s * 0.35), true)
	end
	add(egg(m, Vector3.new(0.018, 0.02, 0.018) * K, c.accent, SATIN), HEAD, 0, 0.064, -0.093, nil, true)
end

-- Dottie's red kerchief, over her hair and knotted at the front.
function WEAR.kerchief(add, m, K)
	add(egg(m, Vector3.new(0.206, 0.05, 0.2) * K, "#c8322b"), HEAD, 0, 0.078, 0.004, CFrame.Angles(-0.32, 0, 0))
	for _, s in { -1, 1 } do
		add(egg(m, Vector3.new(0.048, 0.03, 0.02) * K, "#c8322b"), HEAD, s * 0.024, 0.122, 0.074, CFrame.Angles(0, 0, s * 0.5))
	end
	add(egg(m, Vector3.new(0.022, 0.022, 0.022) * K, "#a3231d"), HEAD, 0, 0.114, 0.08, nil, true)
	for i = 0, 4 do
		add(egg(m, Vector3.new(0.012, 0.006, 0.012) * K, "#fbfbf6"), HEAD, (i - 2) * 0.036, 0.106 - math.abs(i - 2) * 0.006, 0.03, CFrame.Angles(-0.32, 0, 0), true)
	end
end

-- An operator's headset: a band over the hair, a pad on one ear, the mouthpiece.
function WEAR.headset(add, m, K)
	for k = -2, 2 do
		local an = k * 0.5
		add(part(m, Vector3.new(0.056, 0.01, 0.016) * K, "#c9d2d7", nil, METAL), HEAD, math.sin(an) * 0.108, 0.004 + math.cos(an) * 0.108, 0, CFrame.Angles(0, 0, -an))
	end
	for _, s in { -1, 1 } do
		add(part(m, Vector3.new(0.024, 0.056, 0.056) * K, "#1d1d1f", CYL, SATIN), HEAD, s * 0.098, 0, 0.004)
	end
	add(part(m, Vector3.new(0.008, 0.008, 0.09) * K, "#c9d2d7", nil, METAL), HEAD, 0.092, -0.034, 0.05, CFrame.Angles(0.3, -0.35, 0), true)
	add(egg(m, Vector3.new(0.02, 0.02, 0.02) * K, "#1d1d1f", SATIN), HEAD, 0.074, -0.05, 0.096, nil, true)
end

function WEAR.tie(add, m, K, F, c)
	add(part(m, Vector3.new(0.024, 0.02, 0.012) * K, c.accent, nil, SATIN), TORSO, 0, 0.262, F + 0.003)
	add(part(m, Vector3.new(0.028, 0.13, 0.006) * K, c.accent, nil, SATIN), TORSO, 0, 0.19, F + 0.003)
end

function WEAR.bowtie(add, m, K, F)
	for _, s in { -1, 1 } do
		add(egg(m, Vector3.new(0.034, 0.026, 0.014) * K, "#17130f", SATIN), TORSO, s * 0.017, 0.262, F + 0.004, CFrame.Angles(0, 0, s * 0.18))
	end
end

function WEAR.scarf(add, m, K, F)
	-- The sailor's square collar down his back and the black kerchief knotted at the front.
	add(part(m, Vector3.new(0.17, 0.1, 0.006) * K, "#26364f"), TORSO, 0, 0.23, -F - 0.003)
	for _, s in { -1, 1 } do
		add(part(m, Vector3.new(0.022, 0.13, 0.008) * K, "#26364f"), TORSO, s * 0.03, 0.225, F + 0.003, CFrame.Angles(0, 0, -s * 0.42))
	end
	add(part(m, Vector3.new(0.024, 0.07, 0.012) * K, "#17130f", nil, SATIN), TORSO, 0, 0.15, F + 0.005)
end

function WEAR.pearls(add, m, K, F)
	for k = -2, 2 do
		add(egg(m, Vector3.new(0.011, 0.011, 0.011) * K, "#fffaf0", SATIN), TORSO, k * 0.012, 0.222 + math.abs(k) * 0.006, F - 0.002, nil, true)
	end
end

function WEAR.belt(add, m, K, F, c)
	if F > 0.06 then
		add(part(m, Vector3.new(CHEST_W + 0.012, 0.018, F * 2 + 0.014) * K, c.belt, nil, SATIN), TORSO, 0, 0.09, 0, nil, true)
	else
		-- (A slim waist is oval: a flattened egg, since a cylinder is always round.)
		add(egg(m, Vector3.new(0.15, 0.034, F * 2 + 0.016) * K, c.belt, SATIN), TORSO, 0, 0.078, 0, nil, true)
	end
end

-- A trench coat's or an officer's belt, buckled.
function WEAR.sash(add, m, K, F, c)
	add(part(m, Vector3.new(CHEST_W + 0.02, 0.022, F * 2 + 0.024) * K, c.belt, nil, LEATHER), TORSO, 0, 0.078, 0)
	add(part(m, Vector3.new(0.026, 0.026, 0.006) * K, "#d4a72c", nil, METAL), TORSO, 0, 0.078, F + 0.014, nil, true)
end

function WEAR.badge(add, m, K, F)
	add(egg(m, Vector3.new(0.034, 0.038, 0.01) * K, "#e3b23c", METAL), TORSO, 0.056, 0.21, F + 0.003)
end

function WEAR.patch(add, m, K, F)
	add(egg(m, Vector3.new(0.05, 0.026, 0.008) * K, "#c0392b"), TORSO, 0.05, 0.2, F + 0.002, nil, true)
	add(egg(m, Vector3.new(0.032, 0.012, 0.01) * K, "#fbfbf6"), TORSO, 0.05, 0.2, F + 0.003, nil, true)
end

function WEAR.brooch(add, m, K, F)
	add(egg(m, Vector3.new(0.022, 0.022, 0.012) * K, "#e3b23c", METAL), TORSO, -0.058, 0.225, F + 0.012, nil, true)
end

function WEAR.bib(add, m, K, F, c)
	add(part(m, Vector3.new(0.13, 0.12, 0.008) * K, c.pants), TORSO, 0, 0.135, F + 0.004)
	add(part(m, Vector3.new(0.05, 0.034, 0.006) * K, c.pants), TORSO, 0, 0.155, F + 0.01, nil, true)
	for _, s in { -1, 1 } do
		add(part(m, Vector3.new(0.022, 0.1, 0.008) * K, c.pants), TORSO, s * 0.054, 0.236, F + 0.003)
		add(part(m, Vector3.new(0.022, 0.21, 0.008) * K, c.pants), TORSO, s * 0.05, 0.178, -F - 0.004)
		add(part(m, Vector3.new(0.022, 0.008, F * 2 + 0.012) * K, c.pants), TORSO, s * 0.053, 0.284, 0)
		add(egg(m, Vector3.new(0.014, 0.014, 0.008) * K, "#d4a72c", METAL), TORSO, s * 0.054, 0.188, F + 0.009, nil, true)
	end
end

function WEAR.vest(add, m, K, F)
	for _, s in { -1, 1 } do
		add(part(m, Vector3.new(0.07, 0.19, 0.008) * K, "#6b4a33"), TORSO, s * 0.062, 0.175, F + 0.004)
	end
	add(part(m, Vector3.new(CHEST_W, 0.19, 0.008) * K, "#6b4a33"), TORSO, 0, 0.175, -F - 0.004)
end

function WEAR.satchel(add, m, K, F)
	add(part(m, Vector3.new(0.024, 0.34, 0.01) * K, "#c9b48a"), TORSO, 0, 0.17, F + 0.012, CFrame.Angles(0, 0, -0.62))
	add(part(m, Vector3.new(0.024, 0.34, 0.01) * K, "#c9b48a"), TORSO, 0, 0.17, -F - 0.012, CFrame.Angles(0, 0, 0.62))
	add(part(m, Vector3.new(0.05, 0.12, 0.15) * K, "#c9b48a"), TORSO, -0.215, 0.05, 0)
	for k = -1, 1 do
		add(part(m, Vector3.new(0.012, 0.1, 0.13) * K, "#efe9da", nil, SATIN), TORSO, -0.215 + k * 0.014, 0.085, 0, nil, k ~= 0)
	end
end

function WEAR.apron(add, m, K, F)
	add(part(m, Vector3.new(0.15, 0.13, 0.01) * K, "#fbfbf6"), TORSO, 0, 0.17, F + 0.005)
	add(part(m, Vector3.new(0.17, 0.11, 0.01) * K, "#fbfbf6"), TORSO, 0, 0.04, F + 0.03, CFrame.Angles(-0.22, 0, 0))
	add(part(m, Vector3.new(CHEST_W + 0.012, 0.018, F * 2 + 0.014) * K, "#fbfbf6"), TORSO, 0, 0.098, 0)
end

function WEAR.cuffs(add, m, K)
	for _, bone in { SHIN_L, SHIN_R } do
		add(part(m, Vector3.new(LIMB * 1.08, 0.022, LIMB * 1.08) * K, "#9db4c8"), bone, 0, -SHIN + 0.026, 0)
	end
end

function WEAR.socks(add, m, K)
	for _, bone in { SHIN_L, SHIN_R } do
		add(part(m, Vector3.new(LIMB * 1.05, 0.032, LIMB * 1.05) * K, "#fbfbf6"), bone, 0, -SHIN + 0.03, 0)
	end
end

function WEAR.bag(add, m, K, _F, c)
	local far = 0.262
	add(part(m, Vector3.new(0.032, 0.066, 0.096) * K, c.bag, nil, LEATHER), ARM_L, -0.004, -far - 0.034, 0)
	add(part(m, Vector3.new(0.036, 0.022, 0.1) * K, c.bag, nil, LEATHER), ARM_L, -0.004, -far - 0.008, 0)
	for _, s in { -1, 1 } do
		add(part(m, Vector3.new(0.008, 0.062, 0.008) * K, c.bag, nil, LEATHER), ARM_L, -0.004, -far + 0.022, s * 0.022, CFrame.Angles(s * 0.22, 0, 0), true)
	end
	add(egg(m, Vector3.new(0.04, 0.012, 0.014) * K, "#e3b23c", METAL), ARM_L, -0.004, -far - 0.018, 0, nil, true)
end

-- What someone standing about holds (shared/PastLife's `holds`): a newspaper open before a reader,
-- or folded and held up by the boy who sells it.
local function paper(add: Add, m: Instance, K: number, open: boolean)
	if open then
		for _, s in { -1, 1 } do
			add(part(m, Vector3.new(0.12, 0.17, 0.004) * K, "#efe9da", nil, SATIN), TORSO, s * 0.058, 0.17, 0.225, CFrame.Angles(-0.3, s * 0.3, 0))
			for k = 0, 3 do
				add(part(m, Vector3.new(0.09, if k == 0 then 0.02 else 0.006, 0.002) * K, if k == 0 then "#4a4640" else "#a39c8d", nil, SATIN), TORSO, s * 0.058, 0.225 - k * 0.028, 0.243 - k * 0.009, CFrame.Angles(-0.3, s * 0.3, 0), true)
			end
		end
	else
		add(part(m, Vector3.new(0.1, 0.13, 0.014) * K, "#efe9da", nil, SATIN), ARM_R, 0, -0.262, 0.01)
		add(part(m, Vector3.new(0.08, 0.02, 0.016) * K, "#4a4640", nil, SATIN), ARM_R, 0, -0.226, 0.01, nil, true)
		add(part(m, Vector3.new(0.08, 0.05, 0.016) * K, "#b5ad9c", nil, SATIN), ARM_R, 0, -0.278, 0.01, nil, true)
	end
end

-- A flashlight in the right hand, pointing the way the arm does.
local function torch(add: Add, m: Instance, K: number)
	local along = CFrame.Angles(0, 0, math.pi / 2)
	add(part(m, Vector3.new(0.13, 0.034, 0.034) * K, "#3a3d42", Enum.PartType.Cylinder, SATIN), ARM_R, 0, -0.27, 0.012, along)
	add(part(m, Vector3.new(0.035, 0.056, 0.056) * K, "#c9d0d4", Enum.PartType.Cylinder, SATIN), ARM_R, 0, -0.35, 0.012, along)
	add(part(m, Vector3.new(0.008, 0.046, 0.046) * K, "#ffe9b8", Enum.PartType.Cylinder, Enum.Material.Neon), ARM_R, 0, -0.37, 0.012, along)
end

-- (Under a hat the hair is close cut, as the townspeople's own caps have it, so none pokes through.)
local HATTED = { fedora = true, flatcap = true, peaked = true, dixie = true }

local HATS = { "#4a4038", "#5f5a52", "#3b3f46", "#7a6449", "#2f2a27" }
local ACCENT = { "#a83232", "#2f5f8f", "#c98a2b", "#3f7a55", "#7a3f6d" }

-- A steady roll from a seed: 1 to n.
local function roll(seed: number, salt: number, n: number): number
	local h = bit32.bxor((seed * 73856093 + salt * 19349663) % 4294967296, 0x5bd1e995)
	h = bit32.bxor(h, bit32.rshift(h, 13)) * 1103515 % 4294967296
	h = bit32.bxor(h, bit32.rshift(h, 16))
	return h % n + 1
end

PastWear.KINDS = KINDS

-- Someone dressed as `who`: their TownLife figure, everything they wear riding its bones.
function PastWear.figure(who: string, seed: number, parent: Instance, size: number?, holds: string?, sitting: boolean?): any
	local kind = KINDS[who] or KINDS.suit
	local function pick(list: { string }, salt: number): string
		return list[roll(seed, salt, #list)]
	end
	local p = TownLife.person(`{seed}:{who}:1955`, "", { 0, 0 })
	p.type = "walker"
	p.size = size
	local coat = pick(kind.coat or { "#5a5f66" }, 1)
	local shirt = pick(kind.shirt, 2)
	local pants = if kind.suit then coat else pick(kind.pants, 3)
	p.colors = { shirt = shirt, pants = pants, skin = pick(SKIN, 4), hair = if kind.old then pick(GREY, 5) else pick(HAIR, 5) }
	p.look = {
		top = kind.top,
		hair = if HATTED[kind.wears[1]] then "buzz" else pick(kind.hair, 6),
		shorts = kind.shorts == true,
		coat = coat,
		trim = kind.trim or "#f7f1e3",
		shoes = pick(kind.shoes, 7),
		hat = pick(ACCENT, 8),
		body = kind.body,
		woman = kind.woman == true,
		skirt = kind.skirt,
		plain = true, -- (no printed tees)
	}
	local fig = TownLife.figure(p, parent)
	local m, K, F = fig.model, fig.k, fig.front
	-- (Bare legs or stockings under a skirt whatever today's season; no sunglasses after dark.)
	for _, b in fig.bits do
		if b.part.Color == TIGHTS then
			b.part.Color = Color3.fromHex(p.colors.skin)
		end
	end
	for _, x in m:GetDescendants() do
		if x:IsA("Decal") and who == "cop" and Faces.faces[x.Name] then
			-- (No winking while they arrest someone.)
			Pictures.set(x, "Texture", Faces.faces.chill or 0)
		elseif x:IsA("Decal") and x.Name == "cool" then
			Pictures.set(x, "Texture", Faces.faces.chill or 0)
		end
	end
	local function add(x: BasePart, bone: number, u: number, y: number, v: number, turn: CFrame?, near: boolean?)
		table.insert(fig.bits, { part = x, bone = bone, off = CFrame.new(u * K, y * K, v * K) * (turn or CFrame.identity), near = near == true })
	end
	local colour = {
		hat = if who == "officer" then "#26364f" elseif who == "cop" then "#1b2a4a" elseif who == "guard" then "#2b2f38" elseif who == "hargreave" then "#26313d" elseif who == "pump" then "#f7f7f2" elseif who == "matron" then coat else pick(HATS, 9),
		band = "#1d1916",
		accent = if who == "officer" or who == "cop" then "#17130f" else pick(ACCENT, 10),
		belt = if who == "coat" then "#8a6f45" elseif kind.skirt then "#f4efe4" else "#2a1c14",
		bag = if who == "matron" then "#3a2618" else p.look.shoes,
		pants = pants,
	}
	colour.crease = Color3.fromHex(colour.hat):Lerp(Color3.new(), 0.3):ToHex()
	for i, w in kind.wears do
		-- (Half the men go bareheaded of an evening; hatless ladies too.)
		if (w == "fedora" and who == "suit" or w == "bag" and who == "dress") and roll(seed, 20 + i, 3) == 1 then
			continue
		end
		WEAR[w](add, m, K, F, colour, seed)
	end
	if holds == "paper" then
		paper(add, m, K, sitting == true)
	elseif holds == "torch" then
		torch(add, m, K)
	end
	for _, x in m:GetDescendants() do
		if x:IsA("BasePart") then
			x.Anchored = true
			x.CanCollide, x.CanTouch, x.CanQuery = false, false, false
			x.CastShadow = false
		end
	end
	return fig
end

local GUESTS = { "suit", "dress", "teen", "bobby", "coat", "matron", "work", "dress", "sailor" }
function PastWear.guest(seed: number): string
	return GUESTS[roll(seed, 31, #GUESTS)]
end

-- Who serves in a shop of this kind (shared/PastRooms' and the diner).
function PastWear.staff(shop: string): string
	if shop == "diner" or shop == "55starlight" or shop == "55soda" or shop == "55lunch" or shop == "55cones" then
		return "waitress"
	elseif shop == "55bank" or shop == "55hotel" or shop == "55gowns" or shop == "55tailor" or shop == "55optics" then
		return "suit"
	elseif string.sub(shop, 1, 2) == "55" then
		return "clerk"
	end
	return "work"
end

return PastWear
