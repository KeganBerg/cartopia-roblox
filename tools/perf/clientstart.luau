--!nocheck
-- What the client's start costs, module by module: runs client/init.client's list in order in the
-- emulator (tools/emulate/roblox.luau) and times each start and each module it loads for the first
-- time (its own time, without the modules it loads itself). game.Loaded waits for that list, so
-- the loading screen's first step is as long as it is. A ranking only: Lune isn't Roblox.
--
--   rojo build -o build/place.rbxl && lune run tools/perf/clientstart.luau build/place.rbxl [how many to list]
local process = require("@lune/process")
local fs = require("@lune/fs")
local Emu = require("../emulate/roblox")
local roblox = require("@lune/roblox")
local Instance, Vector2, CFrame = roblox.Instance, roblox.Vector2, roblox.CFrame

local place = process.args[1] or "build/place.rbxl"
local MOST = tonumber(process.args[2] or "40")

Emu.onBind = function() end
Emu.onUnbind = function() end
local emu = Emu.load(place)
local game = emu.game
local RS = game:GetService("ReplicatedStorage")
local Client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
local ws = game.Workspace

local player = Instance.new("Player")
player.Name = "Player1"
player.UserId = 1
local players = game:GetService("Players")
players.LocalPlayer = player
player.Parent = players
local pg = Instance.new("PlayerGui")
pg.Parent = player
local character = Instance.new("Model")
character.Name = "Player1"
local hrp = Instance.new("Part")
hrp.Name = "HumanoidRootPart"
hrp.Parent = character
character.Parent = ws
player.Character = character
ws.CurrentCamera.ViewportSize = Vector2.new(1280, 800)
ws.CurrentCamera.CFrame = CFrame.new(0, 60, 0)

-- (Most far places start once the server has set the world's Reach: here from the start, as on a
-- server that's been up a while.)
local world = Instance.new("Folder")
world.Name = "World"
world:SetAttribute("Pitch", 1400)
world:SetAttribute("Rings", 2)
world:SetAttribute("Reach", 4700)
world.Parent = ws
local remotes = Instance.new("Folder")
remotes.Name = "Cartopia"
remotes.Parent = RS

-- Every module's first load, its own time and with what it loads.
-- (Without compiling them: Roblox has that done.)
local function clock(): number
	return os.clock() - (Emu.compiling or 0)
end
local loads = {}
local stack = {}
Emu.onLoad = function(module, run)
	local rec = { name = module:GetFullName(), inner = 0 }
	table.insert(stack, rec)
	local t = clock()
	local out = table.pack(pcall(run))
	local s = clock() - t
	table.remove(stack)
	rec.all, rec.own = s, s - rec.inner
	if stack[#stack] then
		stack[#stack].inner += s
	end
	table.insert(loads, rec)
	if not out[1] then
		error(out[2], 0)
	end
	return out[2]
end

local steps, total = {}, 0
for line in string.gmatch(fs.readFile("src/client/init.client.luau"), "[^\n]+") do
	local name, call = string.match(line, "^require%(script%.(%w+)%)%.?(%w*)")
	if not name then
		local shared = string.match(line, '^require%(ReplicatedStorage%.Shared:WaitForChild%("(%w+)"%)%)')
		if shared == "SeasonAlign" then
			name, call = "@SeasonAlign", "align"
		end
	end
	if name then
		local t = clock()
		local ok, err = pcall(function()
			local mod = emu.require(if string.sub(name, 1, 1) == "@" then RS.Shared:FindFirstChild(string.sub(name, 2)) else Client:FindFirstChild(name))
			if call ~= "" then
				mod[call]()
			end
		end)
		local s = clock() - t
		total += s
		table.insert(steps, { name = name, s = s, err = if ok then nil else string.sub(tostring(err), 1, 140) })
	end
end
print(string.format("start %.2f s (and what init.client starts after game.Loaded, its LATE list, isn't in it)", total))
local function top(list, key)
	table.sort(list, function(a, b)
		return a[key] > b[key]
	end)
	for i = 1, math.min(MOST, #list) do
		local e = list[i]
		print(string.format("%7.3f  %s%s", e[key], e.name, if e.err then "   FAILED " .. e.err else ""))
	end
end
print("-- steps")
top(steps, "s")
print("-- modules, own time")
top(loads, "own")
process.exit(0)
