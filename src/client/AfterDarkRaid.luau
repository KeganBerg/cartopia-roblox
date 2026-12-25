--!strict
-- After Dark's dawn raid (Kegan's approved plan, 2026-12-24): in the meet's last minute before
-- dawn (shared/AfterDark.RAID), sirens. Players at the meet hear them coming, the meet's lamps turn
-- police red and blue, and a toast says to leave. Still at the meet in your car when dawn comes,
-- the cops arrive: a one-star chase starts (client/Police.raid: the existing wanted stars, cops,
-- escapes and bounty, no new rules). Nothing at all with Police chases off in Settings.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AD = require(Shared:WaitForChild("AfterDark")) :: any
local Ui = require(script.Parent.Ui) :: any
local Motion = require(script.Parent.Motion) :: any
local Sfx = require(script.Parent.Sounds.Sfx) :: any

local Raid = {}

Raid.MARGIN = 60 -- studs past the meet's reach (or round its drift box) that count as at the meet
Raid.SIREN_EVERY = 5 -- seconds between the far sirens
Raid.WARN = { 60, 20 } -- toasts this many seconds before dawn

local player = Players.LocalPlayer

local function hudRoot(): Instance?
	local pg = player:FindFirstChild("PlayerGui")
	local hud = pg and pg:FindFirstChild("Cartopia")
	return hud and hud:FindFirstChild("Root")
end

local function toast(text: string)
	local root = hudRoot()
	local list = root and root:FindFirstChild("Toasts")
	if not list then
		return
	end
	local t = Ui.toast(list, text, math.floor(os.clock() * 10) % 100000)
	task.delay(5, function()
		Motion.out(t)
	end)
end

local function police(): any
	return require(script.Parent.Police) :: any
end

-- Whether you're at tonight's meet (the deck, the yard or the car park, or its drift box).
function Raid.at(spot: any, p: Vector3): boolean
	if AD.at(spot, p.X, p.Z, Raid.MARGIN) and math.abs(p.Y - spot.y) < 40 then
		return true
	end
	local b = spot.box
	return b ~= nil and (p.X - b.x) ^ 2 + (p.Z - b.z) ^ 2 < Raid.MARGIN * Raid.MARGIN
end

-- Whether the raid's on now for the meet (client/AfterDark tints its lamps).
local raiding = false
function Raid.on(): boolean
	return raiding
end

-- The words before dawn (the previews show them).
function Raid.words(left: number): string
	if left > 30 then
		return "🚨 Sirens! The cops raid the meet at dawn. Leave now!"
	end
	return "🚨 The cops are almost here! Get out of the meet!"
end

function Raid.start()
	local warned: { [string]: boolean } = {}
	local lastSpot: any = nil
	local wasAt = false
	local wasRaid = false
	local sirenAt = 0
	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc < 0.25 then
			return
		end
		acc = 0
		local ok, err = pcall(function()
			local open, spot, raid, left = (require(script.Parent.AfterDark) :: any).state()
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local here = root ~= nil and Raid.at(spot, root.Position)
			local can = police().allowedHere()
			raiding = open and raid and can
			if raiding and here then
				local night = AD.nightOf(workspace:GetServerTimeNow() * 1000 + left * 1000)
				for _, w in Raid.WARN do
					local key = `{night}:{w}`
					if left <= w and left > w - 15 and not warned[key] then
						warned[key] = true
						toast(Raid.words(left))
					end
				end
				-- Far sirens, nearer (louder) as dawn comes: soft, never the main sound.
				local now = os.clock()
				if now >= sirenAt then
					sirenAt = now + Raid.SIREN_EVERY
					local k = math.clamp(1 - left / AD.RAID, 0, 1)
					pcall(Sfx.play, "arcade-siren", { volume = 0.08 + 0.14 * k })
				end
			end
			-- Dawn: still here in your car, the cops arrive.
			if wasRaid and not open and wasAt and lastSpot then
				if police().raid() then
					toast("🚨 Raid! Lose the cops or hide in a car park")
				end
			end
			wasRaid = open and raid and can
			wasAt = here
			lastSpot = spot
		end)
		if not ok then
			warn("AfterDark raid:", err)
		end
	end)
end

return Raid
