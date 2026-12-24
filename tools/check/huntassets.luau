--!nocheck
-- The Daily Treasure Hunt's models held to the game's detail (Kegan, 2026-12-23: "make sure
-- everything works properly and assets are detailed to expectations"): each of the four chests
-- (shared/TreasureStand.chest) and Captain Ivy's stand (TreasureStand.build) built in the
-- emulator and checked:
--   chests  enough pieces, materials and colours to read as a detailed model (planks, bands,
--           rivets, lock, handles, heap), every tier its own colours, the lid shut flush on the
--           body and swinging up and back (never into the body) when it opens;
--   stand   the map table, its prompt ("Read today's map"), the TREASURE HUNT sign, the Fastest
--           Finders board, the open chest, the lanterns lit, plenty of detail, all on the deck;
--   Ivy     Captain Ivy (client/QuestFolk) builds, holding her map, standing on the deck.
-- (Floating, flickering and hidden pieces are tools/check/assetfit.mjs's, area "world".)
--
--   rojo build -o build/place.rbxl && lune run tools/check/huntassets.luau build/place.rbxl
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Emu = require("../emulate/roblox")
local Vector3, CFrame = roblox.Vector3, roblox.CFrame

local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local Stand = emu.require(RS.Shared.TreasureStand)
local Hunt = emu.require(RS.Shared.TreasureHunt)

local problems = {}
local function check(ok, what)
	if not ok then
		table.insert(problems, what)
	end
end

local function partsOf(m)
	local out = {}
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 then
			table.insert(out, d)
		end
	end
	return out
end
local function count(list, key)
	local seen, n = {}, 0
	for _, p in list do
		local k = key(p)
		if not seen[k] then
			seen[k] = true
			n += 1
		end
	end
	return n
end

-- ---- The chests ----
local looks = {}
for _, tier in Hunt.TIERS do
	local folder = roblox.Instance.new("Folder")
	folder.Parent = game.Workspace
	local base = CFrame.new(0, 0, 0)
	local model, setLid = Stand.chest(tier.id, base, folder, 1)
	local parts = partsOf(model)
	check(#parts >= 90, `{tier.id} chest: {#parts} pieces (want 90+)`)
	check(count(parts, function(p)
		return tostring(p.Material)
	end) >= 4, `{tier.id} chest: too few materials`)
	check(count(parts, function(p)
		return p.Color:ToHex()
	end) >= 6, `{tier.id} chest: too few colours`)
	for _, name in { "Body", "LockPlate", "Keyhole", "Strap", "Corner", "Rivet", "Handle", "Plinth", "Rim", "Heap", "Coin", "Gem", "Slat", "LidBand", "Hasp" } do
		check(model:FindFirstChild(name, true) ~= nil, `{tier.id} chest: no {name}`)
	end
	local body = model:FindFirstChild("Body")
	local top = body.CFrame.Position.Y + body.Size.Y / 2
	local lid = model:FindFirstChild("Lid")
	-- Shut: every lid piece sits on or above the body's top (the hasp hangs over the lock).
	setLid(0)
	for _, p in lid:GetDescendants() do
		if p:IsA("BasePart") and p.Name ~= "Hasp" and p.Name ~= "HaspRing" then
			check(p.CFrame.Position.Y >= top - 0.25, `{tier.id} chest: shut lid's {p.Name} sinks into the body`)
		end
	end
	local crestShut = (lid:FindFirstChild("Crest") or lid:FindFirstChild("Crystal")).CFrame.Position
	-- Open: the lid swings up and back (+Z, behind the hinge), never down through the body.
	setLid(1)
	local hasp = lid:FindFirstChild("Hasp").CFrame.Position
	check(hasp.Y > top + 1, `{tier.id} chest: the open lid's front edge didn't lift ({hasp.Y} vs {top})`)
	check(hasp.Z > crestShut.Z, `{tier.id} chest: the lid opened forwards`)
	for _, p in lid:GetDescendants() do
		if p:IsA("BasePart") then
			check(p.CFrame.Position.Y >= top - 0.3, `{tier.id} chest: open lid's {p.Name} under the rim`)
		end
	end
	looks[tier.id] = lid:FindFirstChild("LidBand").Color:ToHex() .. body.Color:ToHex()
	folder:Destroy()
end
check(count({ "wooden", "silver", "gold", "diamond" }, function(t)
	return looks[t]
end) == 4, "two chest tiers look the same")

-- ---- The stand ----
local m = Stand.build(game.Workspace, 0)
local parts = partsOf(m)
check(#parts >= 250, `stand: {#parts} pieces (want 250+)`)
check(count(parts, function(p)
	return tostring(p.Material)
end) >= 7, "stand: too few materials")
local prompt = m:FindFirstChild(Stand.PROMPT, true)
check(prompt and prompt:IsA("ProximityPrompt") and prompt.ActionText == "Read today's map" and prompt.KeyboardKeyCode == roblox.Enum.KeyCode.E, "stand: the map prompt")
local board = m:FindFirstChild(Stand.BOARD)
check(board and board:FindFirstChild("Words"), "stand: the Fastest Finders board")
local sign = m:FindFirstChild("HuntSign")
check(sign and sign:FindFirstChild("Words") and sign.Words:FindFirstChild("Text").Text == "TREASURE HUNT", "stand: the TREASURE HUNT sign")
check(m:FindFirstChild("Chest_gold") ~= nil, "stand: the open gold chest")
local lights = 0
for _, d in m:GetDescendants() do
	if d:IsA("PointLight") and d.Brightness > 0 then
		lights += 1
	end
end
check(lights >= 3, `stand: {lights} lights (lanterns, candle, chest)`)
for _, name in { "Map", "Compass", "Spyglass", "Quill", "Candle", "Scroll", "ShovelBlade", "Barrel", "Crate", "LanternGlass", "Rope" } do
	check(m:FindFirstChild(name, true) ~= nil, `stand: no {name}`)
end
-- Everything on the deck stands within the stand's ground (shared/TreasureHunt.STAND).
local deck = m:FindFirstChild("Deck")
local deckTop = deck.CFrame.Position.Y + deck.Size.Y / 2
for _, p in parts do
	local at = p.CFrame.Position
	check(Hunt.standCovers(at.X, at.Z, 0.6), `stand: {p.Name} out past its ground at {at}`)
end

-- ---- Captain Ivy ----
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local QuestFolk = emu.require(Client.QuestFolk)
local TH = emu.require(Client.TreasureHunt)
local s = Hunt.STAND
local at = CFrame.new(s.x, deckTop, s.z) * CFrame.Angles(0, s.yaw, 0) * CFrame.new(Stand.IVY.u, 0, Stand.IVY.v)
local ok, f = pcall(QuestFolk.build, "CaptainIvy", TH.IVY, at * CFrame.Angles(0, math.pi, 0), m)
check(ok, `Captain Ivy didn't build: {f}`)
if ok then
	QuestFolk.setHold(f, "map")
	QuestFolk.update(f, 1, Vector3.new(s.x, 5, s.z - 30))
	local ivy = partsOf(f.model)
	check(#ivy >= 30, `Captain Ivy: {#ivy} pieces`)
	check(#f.held > 0, "Captain Ivy holds no map")
	local low = math.huge
	for _, p in ivy do
		low = math.min(low, p.CFrame.Position.Y - p.Size.Y / 2)
	end
	check(math.abs(low - deckTop) < 0.6, `Captain Ivy's feet at {low}, the deck at {deckTop}`)
	-- Clear of the table (she stands beside it, not in it).
	local tabletop = m:FindFirstChild("TableTop")
	local rel = tabletop.CFrame:PointToObjectSpace(at.Position)
	check(math.abs(rel.X) > tabletop.Size.X / 2 + 0.5 or math.abs(rel.Z) > tabletop.Size.Z / 2 + 0.5, "Captain Ivy stands inside the map table")
end

if #problems > 0 then
	for _, p in problems do
		print("  " .. p)
	end
	error(`huntassets: {#problems} problem(s)`, 0)
end
print("huntassets: 4 chests, the stand and Captain Ivy all detailed and in place")
