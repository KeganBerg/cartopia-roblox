-- workspace attribute StormCmd: "storm <EF 0-5> <seconds after touchdown, may be negative>", "near <studs from the
-- funnel's edge>", "in" (put the player in the funnel's middle). Answers in attribute StormSays.
local Players = game:GetService("Players")
local R = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Storms"))
local Land = require(game:GetService("ReplicatedStorage").Shared.Landscape)
local function now() return workspace:GetServerTimeNow() + (workspace:GetAttribute("StormShift") or 0) end
local function put(x, z, tx, tz)
	local c = Players:GetPlayers()[1] and Players:GetPlayers()[1].Character
	if not c then return "no character" end
	local y = Land.sample(x, z).h + 5
	pcall(function() Players:GetPlayers()[1]:RequestStreamAroundAsync(Vector3.new(x, y, z), 5) end)
	local hum = c:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	local model = seat and seat:FindFirstAncestorOfClass("Model") or c
	model:PivotTo(CFrame.lookAt(Vector3.new(x, y, z), Vector3.new(tx, y, tz)))
	return "ok"
end
workspace:GetAttributeChangedSignal("StormCmd"):Connect(function()
	local w = string.split(workspace:GetAttribute("StormCmd") or "", " ")
	local say = "?"
	if w[1] == "storm" then
		local i = R.index(now()) + 1
		while table.find(R.RATINGS, R.storm(i).rating) ~= tonumber(w[2]) + 1 do i += 1 end
		workspace:SetAttribute("StormShift", R.storm(i).touch + tonumber(w[3]) - workspace:GetServerTimeNow())
		local st = R.at(now())
		say = `storm {i} EF{w[2]} {st.phase} at {st.x // 1}, {st.z // 1}`
	elseif w[1] == "hit" then
		local s = R.at(now()).storm
		local t = s.touch + 100
		for _, h in R.farmHits(s.i) do if h.t > s.touch + 20 and h.t < s.lift - 20 then t = h.t break end end
		t += tonumber(w[2] or "0")
		workspace:SetAttribute("StormShift", t - workspace:GetServerTimeNow())
		local st = R.at(t)
		say = put(st.x - s.dx * (st.width / 2 + 160), st.z - s.dz * (st.width / 2 + 160), st.x, st.z) .. ` farm hit {math.floor(t - s.touch)} s after touchdown`
	elseif w[1] == "near" then
		local st = R.at(now())
		local d = Vector3.new(-st.storm.dx, 0, -st.storm.dz) * (st.width / 2 + tonumber(w[2]))
		say = put(st.x + d.X, st.z + d.Z, st.x, st.z)
	elseif w[1] == "in" then
		local st = R.at(now())
		say = put(st.x, st.z, st.x + 1, st.z)
	end
	workspace:SetAttribute("StormSays", say)
end)
