--!nocheck
-- Lines up townspeople (client TownLife's figures) on a patch of pavement, a few mid-stride, one
-- seated and one with a dog, and writes their parts for tools/emulate/render.mjs to picture close up.
--
--   lune run tools/emulate/people.luau build/place.rbxl build/people.json
--   node tools/emulate/render.mjs <web repo> build/people.json build/people.png - '{"at":[0,3,0],"from":[0,5,26],"fov":40}'

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Instance, Vector3, CFrame = roblox.Instance, roblox.Vector3, roblox.CFrame

local place, out = process.args[1] or "build/place.rbxl", process.args[2] or "build/people.json"
local emu = Emu.load(place)
local game = emu.game
require("./faces")(emu)
local TownLife = emu.require(game:GetService("StarterPlayer").StarterPlayerScripts.Client.TownLife)
local Gui = require("./gui")

local folder = Instance.new("Folder")
folder.Name = "Townspeople"
folder.Parent = game.Workspace
-- One row, both body styles by turns: top, hair, woman, skirt, shorts, what they're doing.
-- (ONLY=3 draws just the third; NAT=1 draws whoever the game's own dice make instead.)
local LOOKS = {
	{ "human", "jacket", "short", false, nil, false, "walk" },
	{ "blocky", "hoodie", "spiky", false, nil, false, "walk" },
	{ "human", "tee", "long", true, "dress", false, "linger" },
	{ "blocky", "jacket", "ponytail", true, nil, false, "walk" },
	{ "human", "hoodie", "curly", true, nil, false, "linger" },
	{ "blocky", "tee", "braids", true, "skirt", false, "linger" },
	{ "human", "stripe", "beanie", false, nil, false, "walk" },
	{ "blocky", "polo", "cap", false, nil, true, "walk" },
	{ "human", "tee", "bun", true, nil, true, "jog" },
	{ "blocky", "stripe", "long", true, nil, false, "dog" },
	{ "human", "polo", "buzz", false, nil, false, "sit" },
	{ "human", "tee", "ponytail", true, "dress", false, "sit" },
	{ "human", "jacket", "long", true, "skirt", false, "walk" },
	{ "blocky", "hoodie", "bun", true, "skirt", false, "sit" },
	{ "blocky", "tee", "curly", false, nil, false, "sit" },
}
local NAT = process.env.NAT == "1"
local ONLY = tonumber(process.env.ONLY or "")
local n = tonumber(process.env.COUNT or "") or #LOOKS
local SPACING = tonumber(process.env.SPACING or "") or 3.2
local PER_ROW = tonumber(process.env.PER_ROW or "") or n
local parts = {}
local tally = { human = 0, blocky = 0 }
for i = 1, n do
	if ONLY and i ~= ONLY then
		continue
	end
	local l = LOOKS[(i - 1) % #LOOKS + 1]
	local p = TownLife._person(`p{i * 7919}`, "1", { 0, 0 })
	if not NAT then
		p.look.body, p.look.top, p.look.hair, p.look.woman, p.look.skirt, p.look.shorts = l[1], l[2], l[3], l[4], l[5], l[6]
		local HAIR = { "#3e2723", "#212121", "#6d4c41", "#fbc02d", "#bf360c", "#5d4037" }
		p.colors.hair = if l[3] == "beanie" then "#d32f2f" else HAIR[i % #HAIR + 1]
		p.type = if l[7] == "dog" then "dog" elseif l[7] == "jog" then "jogger" else "walker"
	end
	tally[p.look.body] += 1
	local doing = if NAT then (if i % 3 == 0 then "linger" else "walk") else l[7]
	local col, row = (i - 1) % PER_ROW, (i - 1) // PER_ROW
	p.pos = { if ONLY then 0 else (col - (PER_ROW - 1) / 2) * SPACING / 10, -row * 0.4 }
	p.dogPos = { p.pos[1] + 0.25, p.pos[2] + 0.25 }
	p.heading = tonumber(process.env.HEADING or "") or 0
	p.state = if doing == "linger" or doing == "sit" then "linger" else "walk"
	p.sit = doing == "sit"
	p.stride = i * 0.9
	if p.sit then
		-- (The seat they sit on: its top is where the web's bench has it.)
		local seat = Instance.new("Part")
		seat.Size = Vector3.new(2.4, 0.3, 1.1)
		seat.CFrame = CFrame.new(p.pos[1] * 10, 2.88, p.pos[2] * 10 - 0.3)
		seat.Color = roblox.Color3.fromRGB(140, 94, 58)
		seat.Parent = folder
	end
	p.fig = TownLife._figure(p, folder)
	local list, cfs = {}, {}
	TownLife._draw(Vector3.new(0, 0, 0), p, 1.3, nil, list, cfs)
	for j, x in list do
		x.CFrame = cfs[j]
	end
end
local ground = Instance.new("Part")
ground.Size = Vector3.new(80, 1, 60)
ground.CFrame = CFrame.new(0, -0.5, 0)
ground.Color = roblox.Color3.fromRGB(176, 160, 150)
ground.Parent = game.Workspace
table.insert(parts, Gui.partOf(ground))
-- A Roblox character's height, for scale: a thin post 5.3 studs tall at the end of the line.
local post = Instance.new("Part")
post.Size = Vector3.new(0.2, 5.3, 0.2)
post.CFrame = CFrame.new((PER_ROW + 1) / 2 * SPACING, 2.65, 0)
post.Color = roblox.Color3.fromRGB(30, 30, 30)
post.Parent = game.Workspace
table.insert(parts, Gui.partOf(post))
local count = 0
for _, d in folder:GetDescendants() do
	if d:IsA("BasePart") and d.Transparency < 1 and d.CFrame.Position.Y > -100 then
		table.insert(parts, Gui.partOf(d))
		count += 1
	end
end
fs.writeFile(out, serde.encode("json", { parts = parts }))
print(`drew {n} townspeople ({tally.human} human, {tally.blocky} blocky) in {count} parts`)
