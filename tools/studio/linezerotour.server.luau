--!nocheck
-- The Citywide Mystery's Studio check, server side (tools/studio/linezerobuild.py puts it in a
-- throwaway build): workspace attribute "LzGo" picks a stop; this moves the calendar and stands the
-- player there, then linezerotour.client.luau points the camera and opens the cards.
if not game:GetService("RunService"):IsStudio() then
	return
end
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Rules = require(RS:WaitForChild("Shared"):WaitForChild("LineZero"))
local DAY = 86400
local P = Rules.places()
local ev = Instance.new("RemoteEvent")
ev.Name = "LzTour"
ev.Parent = RS

local function at(s, x, y, z)
	local cf = CFrame.new(s.x, s.y, s.z) * CFrame.Angles(0, s.yaw, 0)
	return CFrame.lookAt(cf * Vector3.new(x, y, z), cf * Vector3.new(0, y, 0))
end
local function when(days)
	workspace:SetAttribute("LineZeroShift", math.floor(Rules.START + days * DAY - os.time()))
end
local function put(cf)
	for _, p in Players:GetPlayers() do
		local c = p.Character
		if c then
			p:RequestStreamAroundAsync(cf.Position, 5)
			c:PivotTo(cf)
		end
	end
end
-- Each stop: days after the first Monday, and where the player stands.
local STOPS = {
	before = { -1.5, at(P.board, 1, 4, -13) },
	board = { 4.2, at(P.board, 1, 4, -13) },
	nora = { 4.2, at(P.nora, 0, 4, -7) },
	station = { 4.2, at(P.maps[6], 0, -2, -5) },
	board2 = { 11.2, at(P.board, 1, 4, -13) },
	field = { 11.2, at(P.carriage, 0, 5, -60) },
	carriage = { 11.2, at(P.carriage, 6, 5, -26) },
	inside = { 11.2, at(P.carriage, -8, 7, 0) },
	hatch = { 11.2, at(P.hatch, -4.5, 3, 0) },
	phone = { 15.2, at(P.phones[1], 0, 3, -6) },
	phoneday = { 15.2, at(P.phones[1], 0, 3, -6), true },
	last = { 15.2, at(P.phones[5], 0, 3, -6) },
	signal = { 22.2, at(P.signal, 10, 4, -34) },
	signalday = { 22.2, at(P.signal, 10, 4, -34), true },
	steps = { 22.2, at(P.signal, 12.3, 4, -20) },
	levers = { 22.2, at(P.levers, 0, 3.4, -4) },
	-- (Station 13: two days before it opens, twenty seconds before, and an hour after.)
	soon = { (Rules.OPENING - Rules.START) / DAY - 2, at(P.board, 1, 4, -13) },
	opening = { (Rules.OPENING - Rules.START - 20) / DAY, at(P.maps[6], 0, -2, -5) },
	open = { (Rules.OPENING - Rules.START) / DAY + 0.04, at(P.maps[6], 0, -2, -5) },
}
workspace:GetAttributeChangedSignal("LzGo"):Connect(function()
	local s = STOPS[workspace:GetAttribute("LzGo")]
	if s then
		when(s[1])
		workspace:SetAttribute("LineZeroNight", if s[1] > 14 then s[3] ~= true else nil)
		put(s[2])
	end
end)
-- Clues 1 and 3 ask to stand at every station and phone: the client says which.
ev.OnServerEvent:Connect(function(_, k, n)
	if k == "phone" then
		put(at(P.phones[n], 0, 3, -6))
	elseif k == "board" then
		put(at(P.board, 1, 4, -13))
	elseif P.maps[k] then
		put(at(P.maps[k], 0, -2, -5))
	end
end)
print("LZTOUR server ready")
