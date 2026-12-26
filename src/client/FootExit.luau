--!strict
-- Whether the player is somewhere on foot with a way out, and what taking it does: the Rooftop Run
-- and the Sky Climb (client/SkyRun) set it while you're up on the course. client/GetIn shows an EXIT
-- button for it (asks first, client/Confirm), in the spot a car's EXIT takes, and calls leave().
-- Kegan 2026-12-18: "make exit button for parkour". No requires, so any module can use it.

local FootExit = {}

-- text: what the button says in place of EXIT. quick: taken straight away, no asking (skis off).
type Way = { leave: () -> (), title: string, body: string, icon: string, text: string?, quick: boolean? }
local on: { [string]: Way } = {}
local listeners: { () -> () } = {}

local function changed()
	for _, fn in listeners do
		task.spawn(fn)
	end
end

-- The way out `key` is open (way: what EXIT asks and does), or closed (way = nil).
function FootExit.set(key: string, way: Way?)
	if on[key] == way then
		return
	end
	on[key] = way
	changed()
end

-- The open way out, if any.
function FootExit.current(): Way?
	local _, way = next(on)
	return way
end

function FootExit.onChange(fn: () -> ())
	table.insert(listeners, fn)
end

return FootExit
