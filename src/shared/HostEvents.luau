--!strict
-- The owner's extra events, started from the admin panel in every server at once (server/LiveEvents
-- kinds "storm" and "hubevent"): reads Workspace's LiveEvents list and hands each to the timetable
-- it adds to, shared/Storms or shared/HubEvents. The server and every client run it, so all of them
-- agree on what's on. HostEvents.apply is plain Luau for the tests.

local HostEvents = {}

function HostEvents.apply(list: any, Storms: any, HubEvents: any)
	if type(list) ~= "table" then
		return
	end
	-- (The newest Hub event is the one that counts.)
	local latest: any = nil
	for _, e in list do
		if type(e) ~= "table" or type(e.from) ~= "number" or type(e.to) ~= "number" or type(e.payload) ~= "table" then
			continue
		end
		if e.kind == "storm" and type(e.payload.ef) == "number" then
			Storms.addExtra(e.from / 1000, e.payload.ef)
		elseif e.kind == "hubevent" and type(e.payload.id) == "string" and (latest == nil or e.from >= latest.from) then
			latest = e
		end
	end
	if latest then
		HubEvents.setExtra(latest.payload.id, latest.from / 1000, latest.to / 1000)
	end
end

function HostEvents.start()
	local HttpService = game:GetService("HttpService")
	local Storms = require(script.Parent:WaitForChild("Storms")) :: any
	local Hub = require(script.Parent:WaitForChild("HubEvents")) :: any
	local function read()
		local json = workspace:GetAttribute("LiveEvents")
		if type(json) ~= "string" then
			return
		end
		local ok, list = pcall(HttpService.JSONDecode, HttpService, json)
		if ok then
			HostEvents.apply(list, Storms, Hub)
		end
	end
	workspace:GetAttributeChangedSignal("LiveEvents"):Connect(read)
	read()
end

return HostEvents
