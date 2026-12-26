--!strict
-- What the owner's hosting tools (server/Admin, server/LiveEvents) do on every player's screen:
--   - extra tornadoes and Hub events join this client's timetables (shared/HostEvents);
--   - a "confetti" live event showers the screen once, as it starts;
--   - the player's HostMove attribute ("foot:<who>:<n>" or "home:<name>:<n>") says the server just
--     moved them to the owner, or back to their own town, so the camera and controls follow.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Juice = require(script.Parent.Juice) :: any
local Notices = require(script.Parent.Notices) :: any
local TownCamera = require(script.Parent.TownCamera) :: any

local Host = {}

-- Seconds after its start that a confetti event still showers (a player who joins later missed it).
Host.FRESH = 8

local seen: { [number]: boolean } = {}
-- The confetti in the live list (JSON) that hasn't shown here yet and has only just started.
function Host.fresh(json: any, now: number): boolean
	if type(json) ~= "string" then
		return false
	end
	local ok, list = pcall(HttpService.JSONDecode, HttpService, json)
	if not ok or type(list) ~= "table" then
		return false
	end
	local any = false
	for _, e in list do
		if type(e) == "table" and e.kind == "confetti" and type(e.id) == "number" and type(e.from) == "number" and not seen[e.id] then
			seen[e.id] = true
			any = any or now - e.from / 1000 < Host.FRESH
		end
	end
	return any
end

local function moved(value: any)
	if type(value) ~= "string" then
		return
	end
	if string.sub(value, 1, 5) == "foot:" then
		if not TownCamera.isWalking() then
			TownCamera.setWalking(true, true)
		end
		local who = string.match(value, "^foot:(.*):[^:]*$") or ""
		Notices.toast(`👋 {who} brought you over!`, "news", "host")
	elseif string.sub(value, 1, 5) == "home:" then
		if TownCamera.isWalking() then
			TownCamera.setWalking(false)
		end
		Notices.toast("🏡 You're back in your town", "news", "host")
	end
end

function Host.start()
	(require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("HostEvents")) :: any).start()
	local function party()
		if Host.fresh(workspace:GetAttribute("LiveEvents"), workspace:GetServerTimeNow()) then
			task.spawn(function()
				for i = 1, 3 do
					Juice.celebrate(2)
					if i < 3 then
						task.wait(1.2)
					end
				end
			end)
		end
	end
	workspace:GetAttributeChangedSignal("LiveEvents"):Connect(party)
	party()
	local player = Players.LocalPlayer
	player:GetAttributeChangedSignal("HostMove"):Connect(function()
		moved(player:GetAttribute("HostMove"))
	end)
end

return Host
