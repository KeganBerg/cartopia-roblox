--!nocheck
-- The maps' Studio check, server side (tools/studio/mapbuild.py puts it in a throwaway build).
-- Set on the player from the SERVER (setting the same again? set it to nil first):
--   MpFound  "all" or an id        : that place or secret is found
--   MpAt     silas | shack | gate, or "x,y,z" : stood there, on foot
--   MpQuest  "id,step"             : that quest is at that step (cata1,1 = the rusty key in hand)
if not game:GetService("RunService"):IsStudio() then
	return
end
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Server = game:GetService("ServerScriptService"):WaitForChild("Server")
local Cata = require(Shared:WaitForChild("Catacombs"))
local Places = require(Shared:WaitForChild("Places"))
local Prefs = require(Server:WaitForChild("Prefs"))
local SPOTS = { silas = Cata.SILAS, shack = Cata.CHEST, gate = Cata.GATE_PROMPT }

local function watch(player)
	local function on(name, f)
		player:GetAttributeChangedSignal(name):Connect(function()
			local v = player:GetAttribute(name)
			if v ~= nil then
				player:SetAttribute(name, nil)
				print("MP", name, v, pcall(f, v))
			end
		end)
	end
	on("MpFound", function(v)
		for id in Places.FINDABLE do
			if v == "all" or v == id then
				Prefs.markFound(player, id)
			end
		end
	end)
	on("MpAt", function(v)
		local s = SPOTS[v]
		local x, y, z
		if s then
			-- (A few steps short of it, to walk the rest.)
			x, y, z = s.x + 3, s.y + 4, s.z
		else
			x, y, z = string.match(v, "(-?[%d%.]+),(-?[%d%.]+),(-?[%d%.]+)")
		end
		local at = Vector3.new(tonumber(x), tonumber(y), tonumber(z))
		player:RequestStreamAroundAsync(at, 6)
		pcall(require(Server.Landscape).prepare, at)
		player.Character:PivotTo(CFrame.new(at))
	end)
	on("MpQuest", function(v)
		local id, step = string.match(v, "([%w_]+),(%d+)")
		_G.MpServer.opts.sideQuests.progress[player.UserId][id] = tonumber(step)
	end)
end
Players.PlayerAdded:Connect(watch)
for _, p in Players:GetPlayers() do
	watch(p)
end
print("MP server ready")
