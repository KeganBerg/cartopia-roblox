--!nocheck
-- The crews' Studio check, on each player's screen (see crewtour.server.luau). Set on the player:
--   CtAsk   JSON { op, arg, n } : asks the server as a menu would; the answer goes back in CtSaid
--   CtDrive true : holds W; nil lets go
if not game:GetService("RunService"):IsStudio() then
	return
end
local HttpService = game:GetService("HttpService")
local RS = game:GetService("ReplicatedStorage")
local player = game:GetService("Players").LocalPlayer
local social = RS:WaitForChild("Cartopia"):WaitForChild("Social")
local said = RS:WaitForChild("CrewTourSaid", 60)
player:GetAttributeChangedSignal("CtAsk"):Connect(function()
	local raw = player:GetAttribute("CtAsk")
	if raw then
		local q = HttpService:JSONDecode(raw)
		local ok, res, why = pcall(social.InvokeServer, social, q.op, q.arg)
		said:FireServer(q.n, ok and res == true, tostring(why))
	end
end)
player:GetAttributeChangedSignal("CtDrive"):Connect(function()
	_G.CtMove = if player:GetAttribute("CtDrive") then Vector3.new(0, 0, -1) else nil
end)
