--!strict
-- The one-minute wait between names a player types that others see (server/Guard.typed): how the
-- server says it ("name wait 42") and the words the player reads.

local NameWait = {}

function NameWait.why(secs: number): string
	return `name wait {secs}`
end

-- The words for a refusal, or nil when it's about something else.
function NameWait.words(why: any): string?
	local secs = if type(why) == "string" then string.match(why, "^name wait (%d+)$") else nil
	return if secs then `One change a minute. Try again in {secs}s.` else nil
end

return NameWait
