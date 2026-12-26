--!strict
-- Daily reminders (Roblox Experience Notifications). When a player claims a Daily Rewards day,
-- the server schedules ONE notification for the next day, so a player who opted in gets
-- "your gift is ready" on their phone/app before their streak runs out. Coming back early
-- cancels the pending one (so nobody is told to come back after they already did). Roblox itself only
-- delivers to players who are 13+ and opted in (client/Popups/LoginRewards asks once after a
-- claim), at most one a day per experience.
--
-- Off until both are set up in Creator Dashboard (Kegan's steps, 2026-12-22):
--   * MESSAGE_ID: the notification string's asset id (Engagement > Notifications).
--   * the experience secret SECRET: an Open Cloud API key with user.user-notification:write,
--     limited to apis.roblox.com.
-- Scheduled ids are kept in the "Reminders_v1" DataStore under "u_<user id>".

local Reminders = {}

Reminders.MESSAGE_ID = ""
Reminders.SECRET = "notify_key"
Reminders.STORE = "Reminders_v1"
Reminders.UNIVERSE = 10771588518
Reminders.DAY = 86400

-- When to remind someone who claimed at `now` (UTC seconds): about a day later (an hour before
-- the same clock time tomorrow), and never before tomorrow's gift unlocks (UTC midnight + 30 min).
-- Always before the streak would break (the midnight after tomorrow).
function Reminders.when(now: number): number
	local DAY = Reminders.DAY
	local nextMidnight = (now // DAY + 1) * DAY
	return math.max(now + 23 * 3600, nextMidnight + 1800)
end

function Reminders.iso(t: number): string
	return os.date("!%Y-%m-%dT%H:%M:%SZ", t) :: string
end

-- The create request's body (Open Cloud CreateUserNotification).
function Reminders.body(t: number, run: number): { [string]: any }
	return {
		source = { universe = `universes/{Reminders.UNIVERSE}` },
		payload = {
			messageId = Reminders.MESSAGE_ID,
			type = "MOMENT",
			parameters = { days = { stringValue = tostring(run) } },
			joinExperience = { launchData = "daily" },
			analyticsData = { category = "daily_reward" },
			scheduleTime = Reminders.iso(t),
		},
	}
end

function Reminders.roblox(): { claimed: (userId: number, run: number) -> (), on: boolean }
	local HttpService = game:GetService("HttpService")
	local DataStoreService = (require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("FakeDataStore")) :: any)
	local key: any = nil
	if Reminders.MESSAGE_ID ~= "" then
		pcall(function()
			key = HttpService:GetSecret(Reminders.SECRET)
		end)
	end
	local store: any = nil
	pcall(function()
		store = DataStoreService:GetDataStore(Reminders.STORE)
	end)
	local on = key ~= nil and store ~= nil
	-- The client only asks players to opt in once reminders can actually be sent.
	workspace:SetAttribute("RemindersOn", on)

	local function call(method: string, path: string, body: any?): (boolean, any)
		local ok, res = pcall(function()
			return HttpService:RequestAsync({
				Url = `https://apis.roblox.com/cloud/v2/{path}`,
				Method = method,
				Headers = { ["x-api-key"] = key, ["Content-Type"] = "application/json" },
				Body = if body then HttpService:JSONEncode(body) else nil,
			})
		end)
		if not ok or not res.Success then
			if not ok or (res.StatusCode ~= 400 and res.StatusCode ~= 404) then
				warn("[Reminders]", method, path, if ok then res.StatusCode else res)
			end
			return false, nil
		end
		local okj, data = pcall(HttpService.JSONDecode, HttpService, res.Body)
		return true, if okj then data else nil
	end

	-- The reminder from yesterday's claim goes once they've claimed today (it hasn't fired yet if
	-- they came back early), so a player is never told to come back after they already did.
	local function cancel(userId: number)
		local ok, id = pcall(function()
			return store:GetAsync(`u_{userId}`)
		end)
		if ok and type(id) == "string" and id ~= "" then
			call("POST", `notifications/{id}:cancel`)
			pcall(function()
				store:RemoveAsync(`u_{userId}`)
			end)
		end
	end

	return {
		on = on,
		claimed = function(userId: number, run: number)
			if not on then
				return
			end
			task.spawn(function()
				cancel(userId)
				local ok, data = call("POST", `users/{userId}/notifications`, Reminders.body(Reminders.when(os.time()), run))
				local path = ok and type(data) == "table" and data.path
				local id = if type(path) == "string" then string.match(path, "notifications/([^/]+)$") else nil
				id = id or (ok and type(data) == "table" and type(data.id) == "string" and data.id) or nil
				if id then
					pcall(function()
						store:SetAsync(`u_{userId}`, id)
					end)
				end
			end)
		end,
	}
end

return Reminders
