--!strict
-- Where the phone speed check's readings go (Admin/SpeedTour sends them one stop at a time, so a
-- phone that closes the game half way has still told us how far it got): one row a stop to the web
-- game's database (rpc roblox_speed_report), and the whole run to this game's own "SpeedCheck_v1"
-- store. Frame times, memory and the screen's size only: never who, or which account.

local WebLink = require("../WebLink")
local SpeedCheck = require("./SpeedCheck")

local SpeedReports = {}
SpeedReports.__index = SpeedReports

SpeedReports.URL = "https://pagxmjtkatpofidqkdto.supabase.co/rest/v1/rpc/roblox_speed_report"
SpeedReports.STORE = "SpeedCheck_v1"

export type Mods = {
	-- This game's store (nil in Studio: nothing is kept).
	store: any?,
	http: WebLink.Http?,
	uid: () -> string,
	version: number,
	-- (Tests, which have no task library, pass their own.)
	spawn: ((() -> ()) -> ())?,
}
type Run = { id: string, rows: { any } }

export type Reports = typeof(setmetatable({} :: { mods: Mods, runs: { [number]: Run } }, SpeedReports))

function SpeedReports.new(mods: Mods): Reports
	return setmetatable({ mods = mods, runs = {} }, SpeedReports)
end

local function doneKey(userId: number): string
	return `done:{userId}`
end

-- Whether this admin still has this round's check to do.
function SpeedReports.due(self: Reports, userId: number): boolean
	local store = self.mods.store
	if not store then
		return false
	end
	local ok, round = pcall(store.GetAsync, store, doneKey(userId))
	return ok and round ~= SpeedCheck.ROUND
end

function SpeedReports.begin(self: Reports, userId: number)
	self.runs[userId] = { id = self.mods.uid(), rows = {} }
end

-- One reading of the running check. Returns whether it reached the database.
function SpeedReports.row(self: Reports, userId: number, raw: any): boolean
	local run = self.runs[userId]
	local row = SpeedCheck.clean(raw)
	if not run or not row or #run.rows >= SpeedCheck.MAX_ROWS then
		return false
	end
	row.version = self.mods.version
	row.round = SpeedCheck.ROUND
	table.insert(run.rows, row)
	local n = #run.rows
	self:_keep(run)
	local http = self.mods.http
	if not http then
		return false
	end
	local ok, res = pcall(function()
		return http:RequestAsync({
			Url = SpeedReports.URL,
			Method = "POST",
			Headers = { ["Content-Type"] = "application/json", apikey = WebLink.KEY },
			Body = http:JSONEncode({ p_run = run.id, p_seq = n, p_row = row }),
		})
	end)
	return ok and type(res) == "table" and res.Success == true
end

function SpeedReports._keep(self: Reports, run: Run)
	local store = self.mods.store
	if store then
		(self.mods.spawn or task.spawn)(function()
			local ok, err = pcall(store.SetAsync, store, `run:{run.id}`, run.rows)
			if not ok then
				warn(`[Cartopia] a speed check wasn't kept: {err}`)
			end
		end)
	end
end

-- The tour got to its end: this round isn't asked for again.
function SpeedReports.finish(self: Reports, userId: number)
	self.runs[userId] = nil
	local store = self.mods.store
	if store then
		(self.mods.spawn or task.spawn)(function()
			pcall(store.SetAsync, store, doneKey(userId), SpeedCheck.ROUND)
		end)
	end
end

function SpeedReports.forget(self: Reports, userId: number)
	self.runs[userId] = nil
end

return SpeedReports
