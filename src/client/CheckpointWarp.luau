--!strict
-- Putting the player back on a checkpoint (or a course's start) after a fall or a trap, the same
-- way in every secret area (SkyRun, Catacombs, IceCave, Skyframe, ThemePark, Cove), behind the
-- area's own black fade. Kegan 2026-12-21: "make sure they are actually being teleported properly
-- to their last checkpoint".
-- What can go wrong with a bare PivotTo, and what this does about it:
--   - the floor at the checkpoint isn't there yet (the Bone Halls take down chunks behind you, the
--     Rooftop Run builds its cells round you, Roblox streams the city's roofs and the land): the
--     player would drop straight through and be caught again, over and over. So the player is
--     held still (root anchored) at the spot, the place is asked to stream in round it, the
--     area's own builder is run (`ensure`), and they're let go once there's solid floor under
--     their feet (or after `hold` seconds at most);
--   - the fall's speed carries on after the move: it's zeroed, and again on letting go.
-- No requires of the game's modules at load (PlaceBanner is looked up when used), so any area can use it.

local Players = game:GetService("Players")

local CheckpointWarp = {}

-- The arrival title (client/PlaceBanner) waits while the "Back to the checkpoint" card is up
-- (Kegan 2026-12-21: the checkpoint card first, then "SECRET FOUND!").
-- (PlaceBanner also waits for the card itself to go: each area keeps its toast a different time.)
CheckpointWarp.CARD = 0.6 -- seconds after the move before the toast is up for PlaceBanner to see
local function bannerWait(seconds: number, exact: boolean?)
	local mod = script.Parent:FindFirstChild("PlaceBanner")
	if mod and mod:IsA("ModuleScript") then
		pcall(function()
			((require :: any)(mod) :: any).yieldFor(seconds, exact)
		end)
	end
end

CheckpointWarp.HOLD = 3 -- the longest the player is held waiting for the floor (seconds)
CheckpointWarp.FLOOR = 8 -- solid floor this far under the root counts as there

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.RespectCanCollide = true

-- Whether there's solid floor under the root at `at` (not counting the character).
function CheckpointWarp.floorUnder(character: Model, at: Vector3): boolean
	params.FilterDescendantsInstances = { character }
	return workspace:Raycast(at, Vector3.new(0, -CheckpointWarp.FLOOR, 0), params) ~= nil
end

-- Puts `character` at `cf` (the root's frame), held still until the floor under it is there.
-- Yields (call it behind the fade). ensure: builds the area round the spot first (may yield).
function CheckpointWarp.place(character: Model, cf: CFrame, ensure: (() -> ())?, hold: number?)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (root and character.Parent) then
		return
	end
	bannerWait((hold or CheckpointWarp.HOLD) + CheckpointWarp.CARD)
	root.Anchored = true
	character:PivotTo(cf)
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	local player = Players.LocalPlayer
	if player then
		pcall(function()
			player:RequestStreamAroundAsync(cf.Position, 2)
		end)
	end
	if ensure then
		local ok, err = pcall(ensure :: any)
		if not ok then
			warn("[CheckpointWarp] building round the checkpoint: " .. tostring(err))
		end
	end
	local t0 = os.clock()
	while character.Parent and os.clock() - t0 < (hold or CheckpointWarp.HOLD) do
		if CheckpointWarp.floorUnder(character, cf.Position) then
			break
		end
		task.wait(0.05)
	end
	if character.Parent and root.Parent then
		-- (Exactly on the spot still: nothing nudged it while it waited.)
		character:PivotTo(cf)
		root.Anchored = false
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
	end
	bannerWait(CheckpointWarp.CARD, true)
end

return CheckpointWarp
