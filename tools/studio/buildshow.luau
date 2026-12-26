-- Build Wall + Build of the Week check (server/BuildVotes, Sparkplug Customs). Run in the SERVER
-- context of a Studio Play Solo on a local build with the fake DataStore swap, once the town has
-- loaded. It registers four builds (serials 9901-9904), gives three of them votes the way the Car
-- Meet and Car of the Night do (BuildVotes.add), writes last week's record with the fourth one on
-- 6 votes so it wins Build of the Week, and fills Car Meet bay 1's card the way a custom build's
-- card reads (HubEvents.showBays) so it can be seen outside the :00 meet. Then wait ~6 s and run
-- buildshow-cam.luau in the CLIENT context for the views. Close Studio without saving.
local SSS = game:GetService("ServerScriptService")
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Shared = RS:WaitForChild("Shared")
local W = require(Shared.Workshop)
local BV = require(Shared.BuildVotes)
local CustomCars = require(Shared.CustomCars)
local server = SSS:FindFirstChild("BuildVotes", true)
assert(server, "no server/BuildVotes (is this the part 2 build?)")
local BuildVotes = require(server)

local builds = {
	{ body = "wedge", roof = "f", front = "hidden", back = "wing", color = "#d7263d", name = "Red Comet", serial = 9901, n = 7 },
	{ body = "super", roof = "l", front = "quad", back = "ducktail", color = "#ffd23f", name = "Yellow Jacket", serial = 9902, n = 4 },
	{ body = "muscle", roof = "n", front = "round", back = "clean", color = "#1b98e0", name = "Blue Thunder 18", serial = 9903, n = 2 },
	{ body = "rally", roof = "f", front = "quad", back = "lightbar", color = "#2ec4b6", name = "Gravel Ghost", serial = 9904, n = 0 },
}
local owner = Players:GetPlayers()[1]
local uid = if owner and owner.UserId > 0 then owner.UserId else 1
local by = if owner then owner.DisplayName else "Tester"
local report = {}
for _, b in builds do
	b.engine, b.tyres, b.panels = "v8", "race", "alloy"
	local why = W.check(b)
	if why then
		-- A piece the body doesn't take: use the body's first of each instead.
		local body = W.body(b.body)
		b.front = body.fronts[1]
		b.back = "clean"
		why = W.check(b)
	end
	local model = CustomCars.register(b)
	table.insert(report, `{b.name}: {model or ("NOT REGISTERED " .. tostring(why))}`)
	b.model = model
	if model and b.n > 0 then
		BuildVotes.add(model, b.n, uid, by)
	end
end

-- Last week's record: Gravel Ghost on 6 votes (at least BV.MIN), so it stands on the podium.
local gg = builds[4]
local rec = BV.add(nil, gg.model, 6, uid, by, CustomCars.build(gg.model))
local store = game:GetService("DataStoreService"):GetDataStore(BV.STORE)
local ok, err = pcall(function()
	store:SetAsync(`w_{BV.week(os.time()) - 1}`, rec)
end)
table.insert(report, `last week's record written: {ok} {err or ""}`)
BuildVotes.reread()

-- Car Meet bay 1, as a custom build parked there reads.
local lot = workspace:FindFirstChild("MeetLot", true)
for _, post in (if lot then lot:GetChildren() else {}) do
	if post:GetAttribute("Bay") == 1 then
		local gui = post:FindFirstChild("BayCard")
		if gui then
			gui.Enabled = true
			gui.Size = UDim2.fromOffset(230, 66)
			local b = builds[1]
			gui:FindFirstChildOfClass("TextLabel").Text = `{string.upper(b.name)} {W.number(b.serial)}\nby {by}  ❤ 3`
			table.insert(report, "meet bay 1 card filled")
		end
	end
end
task.wait(6)
local show = workspace:FindFirstChild("BuildShow")
for _, a in (if show then show:GetChildren() else {}) do
	local card = a:FindFirstChild("BuildCard")
	local car = a:FindFirstChildOfClass("Model")
	table.insert(report, `{a.Name}: car {car and car.Name or "none"}, "{card and card:FindFirstChild("Name").Text}" / "{card and card:FindFirstChild("By").Text}" / "{card and card:FindFirstChild("Votes").Text}"`)
end
print("[buildshow]\n" .. table.concat(report, "\n"))
