--!nocheck
-- Every aura's trail behind a car (client/Auras): there on the ground at the car's tail while its owner
-- drives, on the part their own car is drawn with, gone when they get out, and never left as a streak
-- after a warp.
--
--   lune run tools/emulate/auratrail.luau build/place.rbxl

local process = require("@lune/process")
local Emu = require("./roblox")
local roblox = require("@lune/roblox")
local Instance, Vector3, CFrame = roblox.Instance, roblox.Vector3, roblox.CFrame

local emu = Emu.load(process.args[1] or "build/place.rbxl")
local game = emu.game
local cleared = 0
pcall(roblox.implementMethod, "Trail", "Clear", function()
	cleared += 1
end)
local Shared = game:GetService("ReplicatedStorage").Shared
local Players = game:GetService("Players")
local me = Instance.new("Player")
Players.LocalPlayer = me
me.Parent = Players
local Auras = emu.require(game:GetService("StarterPlayer").StarterPlayerScripts.Client.Auras)
local HeadTitles = emu.require(Shared.HeadTitles)

local function block(name, size, at, parent)
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Position, p.Parent = name, size, at, at.Position, parent
	return p
end
local function trails(of)
	local n, low, back = 0, math.huge, math.huge
	for _, d in of:GetDescendants() do
		if d:IsA("Trail") and d.Name == "AuraTrail" then
			n += 1
			low, back = math.min(low, d.Attachment0.Position.Y), math.min(back, d.Attachment0.Position.Z)
			assert(d.Attachment0.Parent == of and d.Attachment1.Parent == of, "both its ends ride the same part")
			assert(d.Attachment1.Position.X > d.Attachment0.Position.X, "it has a width")
		end
	end
	return n, low, back
end

local seen = 0
for id, look in Auras.LOOKS do
	if not look.trail then
		continue
	end
	seen += 1
	for _, mine in { true, false } do
		local p = me
		if not mine then
			p = Instance.new("Player")
			p.Parent = Players
		end
		local char = Instance.new("Model")
		char.Parent = game.Workspace
		local root = block("HumanoidRootPart", Vector3.new(2, 2, 1), CFrame.new(40, 3, 10) * CFrame.Angles(0, 0.7, 0), char)
		block("Head", Vector3.new(1, 1, 1), root.CFrame, char)
		Instance.new("Humanoid").Parent = char
		p.Character = char
		p:SetAttribute("Aura", id)
		Auras.update(p, root.CFrame.Position)
		assert(trails(root) == 0, `{id}: none on foot`)

		local car = Instance.new("Model")
		car.Name = "Car"
		block("Body", Vector3.new(9, 4, 17), root.CFrame * CFrame.new(0, -1, 0), car)
		car.Parent = char
		local mount = root
		if mine then
			mount = block("TitleMount", Vector3.new(0.2, 0.2, 0.2), root.CFrame, game.Workspace)
			HeadTitles.setMount(char, mount)
		end
		Auras.update(p, root.CFrame.Position)
		local n, low, back = trails(mount)
		assert(n >= 2, `{id}: a trail while driving`)
		assert(low > -3 and low < -2, `{id}: just over the road, not {low}`)
		assert(back > 6 and back < 8.6, `{id}: from the car's tail, not {back}`)
		Auras.update(p, root.CFrame.Position)
		assert(trails(mount) == n, `{id}: made once`)

		-- Driving on keeps it; a warp starts it afresh.
		cleared = 0
		Auras.noStreak(p)
		mount.CFrame += Vector3.new(4, 0, 0)
		Auras.noStreak(p)
		assert(cleared == 0, `{id}: driving doesn't cut it`)
		mount.CFrame += Vector3.new(900, 0, 0)
		Auras.noStreak(p)
		assert(cleared == n, `{id}: no streak after a warp`)

		car.Parent = nil
		Auras.update(p, root.CFrame.Position)
		assert(trails(mount) == 0 and trails(root) == 0, `{id}: gone when they get out`)
		HeadTitles.setMount(char, nil)
		p:SetAttribute("Aura", nil)
		Auras.update(p, root.CFrame.Position)
		char:Destroy()
	end
end
assert(seen > 50, "every aura looked at")
print(`auratrail: {seen} auras, each with its trail behind your car and other players'`)
