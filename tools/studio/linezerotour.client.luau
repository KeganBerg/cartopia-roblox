--!nocheck
-- The Citywide Mystery's Studio check, on the player's screen (see linezerotour.server.luau).
-- workspace "LzGo" (set on the SERVER): before, board, nora, station, board2, field, carriage,
-- inside, hatch, phone, phoneday, last, signal, signalday, steps, levers, soon, opening, open. Player attribute "LzCard" (set on the CLIENT): board, map, word, photo, hatch, new,
-- photo3, photo4, track, tape, key, station, ride13, none; "solve1" to "solve4" play the clues through the real server; "look" frees the camera.
local RunService = game:GetService("RunService")
if not RunService:IsStudio() then
	return
end
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local player = Players.LocalPlayer
local Shared = RS:WaitForChild("Shared")
local Client = player:WaitForChild("PlayerScripts"):WaitForChild("Client")
local Rules = require(Shared:WaitForChild("LineZero"))
local ev = RS:WaitForChild("LzTour")
local P = Rules.places()
local Cases
task.delay(20, function()
	Cases = require(Client:WaitForChild("Popups"):WaitForChild("LineZero"))
	print("LZTOUR client ready")
end)

local function from(s, x, y, z)
	return CFrame.new(s.x, s.y, s.z) * CFrame.Angles(0, s.yaw, 0) * Vector3.new(x, y, z)
end
local VIEW = {
	before = { from(P.board, 6, 7, -24), from(P.board, 1, 5.5, 0) },
	board = { from(P.board, 0, 6, -13), from(P.board, 0, 5.7, 0) },
	nora = { from(P.nora, -1, 6, -11), from(P.nora, 0, 5, 0) },
	station = { from(P.maps[6], 0.5, 0.5, -8), from(P.maps[6], 0, 0, 0) },
	board2 = { from(P.board, 6, 7, -24), from(P.board, 1, 5.5, 0) },
	field = { from(P.carriage, 34, 16, -62), from(P.carriage, 0, 6, 0) },
	carriage = { from(P.carriage, 24, 11, -32), from(P.carriage, 2, 6, 0) },
	inside = { from(P.carriage, -19, 9.8, 0), from(P.carriage, 6, 6.4, 0.4) },
	hatch = { from(P.carriage, 10, 10.5, 2), from(P.carriage, 17.6, 4, 0) },
	phone = { from(P.phones[1], 4, 6.5, -12), from(P.phones[1], 0, 5, 0) },
	phoneday = { from(P.phones[1], 4, 6.5, -12), from(P.phones[1], 0, 5, 0) },
	last = { from(P.phones[5], 4, 6.5, -12), from(P.phones[5], 0, 5, 0) },
	signal = { from(P.signal, 22, 11, -44), from(P.signal, 0, 9, 0) },
	signalday = { from(P.signal, 22, 11, -44), from(P.signal, 0, 9, 0) },
	steps = { from(P.signal, 34, 13, -16), from(P.signal, 5, 8, 0) },
	levers = { from(P.levers, 1.5, 5.4, -8.4), from(P.levers, 0, 3.6, 1) },
}
RunService:BindToRenderStep("LzTour", 5000, function()
	local v = VIEW[workspace:GetAttribute("LzGo")]
	if v and player:GetAttribute("LzCard") ~= "look" then
		workspace.CurrentCamera.CFrame = CFrame.lookAt(v[1], v[2])
	end
end)

local function lz()
	return game:GetService("HttpService"):JSONDecode(player:GetAttribute("LineZero") or "{}")
end
local function minutes(s)
	local h, m = string.match(s, "(%d+):(%d+)")
	return tonumber(h) % 12 * 60 + tonumber(m)
end
local DO = {
	board = function()
		Cases.board()
	end,
	map = function()
		Cases.map(6)
	end,
	word = function()
		Cases.word()
	end,
	photo = function()
		Cases.photo(2)
	end,
	photo3 = function()
		Cases.photo(3)
	end,
	photo4 = function()
		Cases.photo(4)
	end,
	track = function()
		Cases.track()
	end,
	tape = function()
		Cases.evidence(3)
	end,
	key = function()
		Cases.evidence(4)
	end,
	station = function()
		Cases.station()
	end,
	ride13 = function()
		require(Client:WaitForChild("StationThirteen")).ride()
	end,
	hatch = function()
		Cases.hatch()
	end,
	solve1 = function()
		local remote = RS:WaitForChild("LineZero")
		for k = 1, Rules.STATIONS do
			ev:FireServer(k)
			task.wait(1.6)
			remote:FireServer("look", k)
			task.wait(0.8)
		end
		ev:FireServer("board")
		task.wait(1.6)
		local v = lz()
		print("LZTOUR letters", table.concat(v.letters or {}, "|"), table.concat(v.times or {}, "|"))
		-- (As a player would: from 12:00 on, by time.)
		local order = {}
		for k, t in v.times do
			if minutes(t) < 600 then
				table.insert(order, k)
			end
		end
		table.sort(order, function(a, b)
			return minutes(v.times[a]) < minutes(v.times[b])
		end)
		-- (A wrong one first: it should say to wait.)
		if player:GetAttribute("LzWrong") then
			order[2], order[3] = order[3], order[2]
		end
		remote:FireServer("word", order)
		task.wait(2)
		print("LZTOUR solved 1:", lz().solved[1])
	end,
	solve2 = function()
		local l = lz().luggage
		local code = {}
		for i, mark in l.marks do
			code[i] = table.find(l.seats, l.owners[mark])
		end
		RS:WaitForChild("LineZero"):FireServer("hatch", code)
		task.wait(2)
		print("LZTOUR code", table.concat(code, ""), "solved 2:", lz().solved[2])
	end,
	-- (Stands at each phone in turn and picks up; then plays the tune.)
	solve3 = function()
		local remote = RS:WaitForChild("LineZero")
		for n = 1, #Rules.PHONES do
			ev:FireServer("phone", n)
			task.wait(2.5)
			remote:FireServer("call", n)
			task.wait(4)
		end
		local tune = lz().tune
		print("LZTOUR tune", tune and table.concat(tune, ""))
		task.wait(8)
		remote:FireServer("tune", tune)
		task.wait(2)
		print("LZTOUR solved 3:", lz().solved[3])
	end,
	solve4 = function()
		local remote = RS:WaitForChild("LineZero")
		for n = 1, #Rules.BOARDS do
			local t = lz().track
			local a, pulled = Rules.answers(t)[1], {}
			for i = 1, t.levers do
				pulled[i] = a // 2 ^ (i - 1) % 2 == 1
			end
			remote:FireServer("track", { n, pulled })
			task.wait(4)
			print("LZTOUR boards", lz().boards)
		end
		print("LZTOUR solved 4:", lz().solved[4])
	end,
}
player:GetAttributeChangedSignal("LzCard"):Connect(function()
	local f = DO[player:GetAttribute("LzCard")]
	if f then
		local ok, err = pcall(f)
		print("LZTOUR", player:GetAttribute("LzCard"), ok, err or "")
	end
end)
RS:WaitForChild("LineZero").OnClientEvent:Connect(function(...)
	print("LZTOUR heard", ...)
end)
